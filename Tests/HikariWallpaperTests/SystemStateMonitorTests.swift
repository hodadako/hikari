import AppKit
import XCTest
import HikariCore

@MainActor
final class SystemStateMonitorTests: XCTestCase {
    func testActivationClearsStaleScreenSaverStateAfterMissedStop() async throws {
        let center = NotificationCenter()
        let monitor = SystemStateMonitor(
            sessionLockState: { false }, lockNotificationCenter: center
        )
        monitor.start()
        defer { monitor.stop() }

        let started = expectation(description: "Monitor received the screen saver start signal")
        monitor.onStateChanged = {
            if monitor.isScreenSaverRunning { started.fulfill() }
        }
        defer { monitor.onStateChanged = nil }
        center.post(name: InterprocessSignal.screenSaverDidStart, object: nil)
        await fulfillment(of: [started], timeout: 3)
        XCTAssertTrue(monitor.isScreenSaverRunning)

        // A real screen saver must keep playback paused even after activation.
        let hasLiveEngine = NSWorkspace.shared.runningApplications.contains { app in
            let name = app.executableURL?.lastPathComponent ?? app.localizedName
            return name == "ScreenSaverEngine" || name == "legacyScreenSaver"
        }
        try XCTSkipIf(hasLiveEngine, "Recovery requires the screen saver process to have exited")

        // Simulate an engine exit without a stop signal or an unlock notification.
        let recovered = expectation(description: "Activation cleared the stale pause reason")
        monitor.onStateChanged = {
            if !monitor.isScreenSaverRunning { recovered.fulfill() }
        }
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        await fulfillment(of: [recovered], timeout: 3)
        XCTAssertFalse(monitor.isScreenSaverRunning)
    }

    func testRapidRelockCancelsOldRefreshBeforeDebouncedStateCallback() async throws {
        // Use a private center: never send real system lock notifications.
        let center = NotificationCenter()
        let monitor = SystemStateMonitor(
            sessionLockState: { nil }, lockNotificationCenter: center
        )
        var schedule = NativeLockMaintenanceSchedule()
        var uptime = 10.0
        var lockEvents = 0
        var unlockEvents = 0
        monitor.onScreenLocked = {
            lockEvents += 1
            schedule.cancel()
        }
        monitor.onScreenUnlocked = {
            unlockEvents += 1
            schedule.didUnlock(at: uptime)
        }
        monitor.start()
        defer { monitor.stop() }
        center.post(name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
        try await Task.sleep(for: .milliseconds(20))
        XCTAssertTrue(schedule.refreshRequested)
        center.post(name: Notification.Name("com.apple.screenIsLocked"), object: nil)
        try await Task.sleep(for: .milliseconds(20))
        XCTAssertEqual(lockEvents, 1)
        XCTAssertFalse(schedule.refreshRequested)
        XCTAssertFalse(monitor.permitsNativeMaintenance)
        uptime = 20
        center.post(name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
        try await Task.sleep(for: .milliseconds(20))
        XCTAssertEqual(unlockEvents, 2)
        XCTAssertFalse(schedule.permitsMaintenance(at: 20.65))
        XCTAssertTrue(schedule.permitsMaintenance(at: 22))
    }

    func testFreshSessionLockBlocksMaintenanceBeforeNotificationDelivery() {
        var locked: Bool? = false
        let monitor = SystemStateMonitor(sessionLockState: { locked })
        XCTAssertTrue(monitor.permitsNativeMaintenance)
        locked = true
        XCTAssertFalse(monitor.isScreenLocked) // No notification delivered yet.
        XCTAssertFalse(monitor.permitsNativeMaintenance)
        locked = false
        XCTAssertTrue(monitor.permitsNativeMaintenance)
    }

    func testMissingSessionSnapshotPreservesKnownLockedState() {
        var locked: Bool? = true
        let monitor = SystemStateMonitor(sessionLockState: { locked })
        monitor.start()
        defer { monitor.stop() }
        XCTAssertTrue(monitor.isScreenLocked)
        locked = nil
        XCTAssertFalse(monitor.permitsNativeMaintenance)
    }

    func testSleepBlocksMaintenanceWithUnlockedSnapshot() async throws {
        let monitor = SystemStateMonitor(sessionLockState: { false })
        monitor.start()
        defer { monitor.stop() }
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil)
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(monitor.permitsNativeMaintenance)
    }

    func testWakeSurfaceRecoverySurvivesDisplayTaskReplacement() async throws {
        let monitor = SystemStateMonitor(sessionLockState: { false })
        let recovered = expectation(description: "Wake surfaces recovered after topology settled")
        recovered.assertForOverFulfill = true
        var topologySettled = false
        monitor.onDisplaysSettled = { topologySettled = true }
        monitor.onWakeSettled = {
            XCTAssertTrue(topologySettled)
            recovered.fulfill()
        }
        monitor.start()
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
        workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        try await Task.sleep(for: .milliseconds(150))
        NotificationCenter.default.post(
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        await fulfillment(of: [recovered], timeout: 4)
        try await Task.sleep(for: .milliseconds(500))
    }

    func testLockedWakeDefersDesktopLayersUntilUnlockAndConsumesRequestOnce() async {
        let center = NotificationCenter()
        var locked = true
        let monitor = SystemStateMonitor(
            sessionLockState: { locked }, lockNotificationCenter: center
        )
        let settled = expectation(description: "Displays tracked while locked")
        let recovered = expectation(description: "Desktop recovered after unlock")
        let secondUnlock = expectation(description: "Ordinary unlock processed")
        var recoveryCount = 0
        monitor.onDisplaysSettled = { settled.fulfill() }
        monitor.onWakeSettled = {
            XCTAssertFalse(monitor.isScreenLocked)
            recoveryCount += 1
            recovered.fulfill()
        }
        monitor.start()
        defer { monitor.stop() }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
        workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        await fulfillment(of: [settled], timeout: 5)
        XCTAssertEqual(recoveryCount, 0)

        locked = false
        let unlock = Notification.Name("com.apple.screenIsUnlocked")
        center.post(name: unlock, object: nil)
        await fulfillment(of: [recovered], timeout: 3)
        monitor.onStateChanged = { secondUnlock.fulfill() }
        center.post(name: unlock, object: nil)
        await fulfillment(of: [secondUnlock], timeout: 3)
        XCTAssertEqual(recoveryCount, 1)
    }

    func testSpaceDuringLockedWakeWaitsForPlaybackAndSharesOneRecovery() async {
        let center = NotificationCenter()
        var locked = true
        let monitor = SystemStateMonitor(sessionLockState: { locked }, lockNotificationCenter: center)
        var events: [String] = []
        let settled = expectation(description: "Display topology settled")
        let recovered = expectation(description: "Wake and Space recovered together")
        monitor.onDisplaysSettled = { settled.fulfill() }
        monitor.onStateChanged = { [weak monitor] in
            if monitor?.isScreenLocked == false { events.append("playback") }
        }
        monitor.onActiveSpaceChanged = { events.append("space refresh") }
        monitor.onActiveSpaceSettled = { events.append("space rebuild") }
        monitor.onWakeSettled = {
            events.append("wake rebuild")
            recovered.fulfill()
        }
        monitor.start()
        defer { monitor.stop() }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspace.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        await fulfillment(of: [settled], timeout: 5)
        XCTAssertTrue(events.isEmpty)

        locked = false
        center.post(name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
        await fulfillment(of: [recovered], timeout: 3)
        XCTAssertEqual(events, ["playback", "wake rebuild"])
    }

    func testIndependentSpaceRecoveryWaitsForScreenSaverStop() async throws {
        let center = NotificationCenter()
        let monitor = SystemStateMonitor(sessionLockState: { false }, lockNotificationCenter: center)
        let recovered = expectation(description: "Independent Space recovered")
        var recoveries = 0
        monitor.onWakeSettled = { XCTFail("Space change must not become a wake") }
        monitor.onActiveSpaceSettled = {
            recoveries += 1
            recovered.fulfill()
        }
        monitor.start()
        defer { monitor.stop() }
        center.post(name: InterprocessSignal.screenSaverDidStart, object: nil)
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(recoveries, 0)
        center.post(name: InterprocessSignal.screenSaverDidStop, object: nil)
        await fulfillment(of: [recovered], timeout: 3)
        XCTAssertEqual(recoveries, 1)
    }

    func testDisplayChangeAloneDoesNotRequestWakeSurfaceRecovery() async {
        let monitor = SystemStateMonitor()
        let settled = expectation(description: "Display topology settled")
        let noWake = expectation(description: "No wake surface rebuild")
        noWake.isInverted = true
        monitor.onDisplaysSettled = { settled.fulfill() }
        monitor.onWakeSettled = { noWake.fulfill() }
        monitor.start()
        NotificationCenter.default.post(
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        await fulfillment(of: [settled, noWake], timeout: 2)
    }
}
