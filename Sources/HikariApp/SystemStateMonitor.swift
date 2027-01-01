import AppKit
import CoreGraphics
import IOKit.ps
import HikariCore

/// Normalizes noisy WindowServer, power, lock, and screen-saver notifications.
/// State flags are independent pause reasons; no event is allowed to infer an
/// unlock merely because the app became active.
@MainActor
final class SystemStateMonitor {
    var onStateChanged: (() -> Void)?
    /// Fires from the actual distributed unlock notification, before the
    /// debounced state callback. Consumers that must reset a process after an
    /// unlock cannot depend only on the latter: a fast lock/unlock transition
    /// can coalesce the intermediate locked state out of that callback.
    var onScreenUnlocked: (() -> Void)?
    /// Cancels pending process recovery before the debounced playback callback.
    var onScreenLocked: (() -> Void)?
    var onDisplaysChanged: (() -> Void)?
    var onDisplaysSettled: (() -> Void)?
    var onWakeSettled: (() -> Void)?
    var onActiveSpaceChanged: (() -> Void)?
    var onActiveSpaceSettled: (() -> Void)?

    private(set) var isSleeping = false
    private(set) var isScreenLocked = false
    private(set) var isScreenSaverRunning = false
    private(set) var isOnBattery = false

    private let sessionLockState: () -> Bool?
    private let lockNotificationCenter: NotificationCenter

    init(
        sessionLockState: @escaping () -> Bool? = SystemStateMonitor.currentSessionLockState,
        lockNotificationCenter: NotificationCenter = DistributedNotificationCenter.default()
    ) {
        self.sessionLockState = sessionLockState
        self.lockNotificationCenter = lockNotificationCenter
    }

    /// Recheck WindowServer immediately before process control. A notification
    /// queued behind file inspection may still describe the previous session.
    var permitsNativeMaintenance: Bool {
        !isSleeping && !isScreenLocked && sessionLockState() != true
    }

    private var notificationTokens: [NSObjectProtocol] = []
    private var stateTask: Task<Void, Never>?
    private var displayTask: Task<Void, Never>?
    private var spaceTask: Task<Void, Never>?
    private enum SurfaceRecovery { case wake, space }
    private var pendingSurfaceRecovery: SurfaceRecovery?
    private var canPresentDesktop: Bool {
        !isSleeping && !isScreenLocked && !isScreenSaverRunning
    }
    private var displaySpaceRecoveryState = DisplaySpaceRecoveryState()

    // WindowServer can publish the screen-parameter notification before the
    // newly attached display has a stable NSScreen/window surface. Recheck
    // the topology at increasing delays so one early snapshot cannot become
    // the permanent state for the app.
    private let displayRecoveryIntervals: [UInt64] = [
        0,
        250_000_000,
        650_000_000
    ]

    // WindowServer finishes a Spaces mutation asynchronously. A single
    // callback can run while the new desktop is still being materialized, so
    // use a short recovery sequence and collapse overlapping notifications.
    // The final pass is deliberately distinct. Independent Space transitions
    // recreate an AVPlayerLayer-backed desktop surface only after settling;
    // display-derived Space changes preserve the healthy existing surfaces.
    private let spaceRecoveryDelays: [UInt64] = [
        80_000_000,
        220_000_000,
        400_000_000
    ]

    func start() {
        guard notificationTokens.isEmpty else { return }

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        observe(workspaceCenter, name: NSWorkspace.willSleepNotification) { [weak self] in
            guard let self else { return }
            isSleeping = true
            scheduleStateChanged()
        }
        observe(workspaceCenter, name: NSWorkspace.didWakeNotification) { [weak self] in
            guard let self else { return }
            isSleeping = false
            refreshPowerState()
            refreshLockState()
            refreshScreenSaverState()
            // WindowServer may still be rebuilding display surfaces at wake.
            scheduleRecovery(after: 350_000_000)
        }
        observe(workspaceCenter, name: NSWorkspace.screensDidSleepNotification) { [weak self] in
            guard let self else { return }
            isSleeping = true
            scheduleStateChanged()
        }
        observe(workspaceCenter, name: NSWorkspace.screensDidWakeNotification) { [weak self] in
            guard let self else { return }
            isSleeping = false
            refreshPowerState()
            refreshLockState()
            refreshScreenSaverState()
            scheduleRecovery(after: 250_000_000)
        }
        observe(workspaceCenter, name: NSWorkspace.activeSpaceDidChangeNotification) { [weak self] in
            self?.scheduleActiveSpaceChanged()
        }

        let defaultCenter = NotificationCenter.default
        observe(defaultCenter, name: NSApplication.didChangeScreenParametersNotification) { [weak self] in
            guard let self else { return }
            displaySpaceRecoveryState.displayRecoveryDidStart()
            scheduleDisplaysChanged()
        }
        observe(defaultCenter, name: NSApplication.didBecomeActiveNotification) { [weak self] in
            guard let self else { return }
            // Becoming active is not proof of an unlock. Ask WindowServer for
            // the current lock state and let the normal policy decide.  An
            // ordinary app activation does not invalidate display surfaces;
            // rebuilding them here visibly flashes the desktop black before
            // AVFoundation has produced a new frame.
            refreshPowerState()
            refreshLockState()
            refreshScreenSaverState()
            scheduleStateChanged(after: 180_000_000)
        }
        observe(defaultCenter, name: .NSProcessInfoPowerStateDidChange) { [weak self] in
            guard let self else { return }
            refreshPowerState()
            scheduleStateChanged()
        }

        let distributed = lockNotificationCenter
        observe(distributed, name: Notification.Name("com.apple.screenIsLocked")) { [weak self] in
            guard let self else { return }
            isScreenLocked = true
            onScreenLocked?()
            scheduleStateChanged()
        }
        observe(distributed, name: Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in
            guard let self else { return }
            isScreenLocked = false
            // ScreenSaverEngine can exit before its bundle has an opportunity
            // to publish the stop signal.  Do not leave the wallpaper paused
            // behind a stale screen-saver reason after a successful unlock.
            isScreenSaverRunning = false
            // Schedule lock-video renderer recovery from the authoritative
            // unlock signal. `scheduleStateChanged()` below remains necessary
            // for playback policy, but its debouncing must not be allowed to
            // erase this one-shot recovery request.
            onScreenUnlocked?()
            // Use the normal short debounce for playback. A second schedule
            // here would cancel the first and stall playback until it fired.
            // Native renderer maintenance has its own two-second deadline.
            scheduleStateChanged()
        }
        observe(distributed, name: InterprocessSignal.screenSaverDidStart) { [weak self] in
            guard let self else { return }
            isScreenSaverRunning = true
            scheduleStateChanged()
        }
        observe(distributed, name: InterprocessSignal.screenSaverDidStop) { [weak self] in
            guard let self else { return }
            isScreenSaverRunning = false
            scheduleStateChanged()
        }

        refreshPowerState()
        refreshLockState()
    }

    func stop() {
        stateTask?.cancel()
        displayTask?.cancel()
        spaceTask?.cancel()
        stateTask = nil
        displayTask = nil
        spaceTask = nil
        pendingSurfaceRecovery = nil
        displaySpaceRecoveryState = DisplaySpaceRecoveryState()
        for token in notificationTokens {
            NotificationCenter.default.removeObserver(token)
            NSWorkspace.shared.notificationCenter.removeObserver(token)
            lockNotificationCenter.removeObserver(token)
        }
        notificationTokens.removeAll()
    }

    private func refreshPowerState() {
        guard
            let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let source = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue()
        else {
            isOnBattery = false
            return
        }
        isOnBattery = (source as String) == kIOPSBatteryPowerValue
    }

    private func refreshLockState() {
        if let locked = sessionLockState() { isScreenLocked = locked }
    }

    nonisolated static func currentSessionLockState() -> Bool? {
        // Missing keys retain notification state; absence is not proof of unlock.
        guard let values = CGSessionCopyCurrentDictionary() as? [String: Any],
              let value = values["CGSSessionScreenIsLocked"] else { return nil }
        if let locked = value as? Bool { return locked }
        return (value as? NSNumber)?.boolValue
    }

    private func refreshScreenSaverState() {
        // A lost stop notification must not leave playback paused forever. Do
        // not infer a start here; the screen saver bundle posts the positive
        // transition, while this check only clears stale state.
        guard isScreenSaverRunning else { return }
        let screenSaverIsRunning = NSWorkspace.shared.runningApplications.contains {
            let name = $0.executableURL?.lastPathComponent
                ?? $0.localizedName
                ?? ""
            return name == "ScreenSaverEngine" || name == "legacyScreenSaver"
        }
        if !screenSaverIsRunning {
            isScreenSaverRunning = false
        }
    }

    private func observe(
        _ center: NotificationCenter,
        name: Notification.Name,
        action: @escaping @MainActor () -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            Task { @MainActor in action() }
        }
        notificationTokens.append(token)
    }

    private func scheduleStateChanged(after delay: UInt64 = 120_000_000) {
        stateTask?.cancel()
        stateTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled else { return }
            self?.stateTask = nil
            self?.onStateChanged?()
            self?.finishSurfaceRecoveryIfReady()
        }
    }

    private func scheduleDisplaysChanged(after delay: UInt64 = 120_000_000) {
        displayTask?.cancel()
        let recoveryIntervals = displayRecoveryIntervals
        let recoveryPasses = DisplayRecoveryPolicy.passes(for: recoveryIntervals)
        displayTask = Task { [weak self] in
            for (index, interval) in recoveryIntervals.enumerated() {
                try? await Task.sleep(
                    nanoseconds: delay + interval
                )
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self else { return }
                    switch recoveryPasses[index] {
                    case .topology:
                        self.onDisplaysChanged?()
                    case .settled:
                        self.displaySpaceRecoveryState.displayRecoveryDidSettle()
                        self.displayTask = nil
                        self.onDisplaysSettled?()
                        self.finishSurfaceRecoveryIfReady()
                    }
                }
            }
        }
    }

    private func scheduleActiveSpaceChanged(after delay: UInt64 = 80_000_000) {
        let recoveryDelays = [delay] + Array(spaceRecoveryDelays.dropFirst())
        spaceTask?.cancel()
        displaySpaceRecoveryState.activeSpaceRecoveryDidStart()
        spaceTask = Task { [weak self] in
            for (index, recoveryDelay) in recoveryDelays.enumerated() {
                try? await Task.sleep(nanoseconds: recoveryDelay)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self else { return }
                    if index == recoveryDelays.indices.last {
                        let disposition = self.displaySpaceRecoveryState
                            .activeSpaceRecoveryDidSettle()
                        self.spaceTask = nil
                        if disposition == .rebuildSurfaces {
                            // A wake already covers this Space change.
                            if self.pendingSurfaceRecovery == nil {
                                self.pendingSurfaceRecovery = .space
                            }
                        } else if self.canPresentDesktop {
                            self.onActiveSpaceChanged?()
                        }
                        self.finishSurfaceRecoveryIfReady()
                    } else if self.canPresentDesktop {
                        self.onActiveSpaceChanged?()
                    }
                }
            }
        }
    }

    // A Space notification can arrive on either side of wake. Track physical
    // displays while locked, then replace surfaces once playback policy and
    // both WindowServer transitions have settled, in whichever order.
    private func finishSurfaceRecoveryIfReady() {
        guard let recovery = pendingSurfaceRecovery, canPresentDesktop,
              stateTask == nil, displayTask == nil, spaceTask == nil else { return }
        pendingSurfaceRecovery = nil
        switch recovery {
        case .wake: onWakeSettled?()
        case .space: onActiveSpaceSettled?()
        }
    }

    private func scheduleRecovery(after delay: UInt64) {
        // Retain the wake request across intervening display notifications,
        // which cancel and restart the topology task. A display attachment
        // alone does not request a surface replacement.
        pendingSurfaceRecovery = .wake
        scheduleDisplaysChanged(after: delay)
        scheduleStateChanged(after: delay)
    }

    deinit {
        for token in notificationTokens {
            NotificationCenter.default.removeObserver(token)
            NSWorkspace.shared.notificationCenter.removeObserver(token)
            lockNotificationCenter.removeObserver(token)
        }
    }
}
