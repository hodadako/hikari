import AppKit
import Combine
import CoreServices
import Darwin
import HikariCore
import HikariNativeLock
import ServiceManagement

struct VideoPreparationState {
    enum Phase { case converting, cancelling, cancelled, failed }
    let operationID: UUID
    var fractionCompleted = 0.0
    var phase: Phase = .converting
}

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var contents: [LiveContent]
    @Published private(set) var settings: HikariSettings
    @Published private(set) var pauseReasons: Set<PlaybackPauseReason> = []
    @Published private(set) var isImporting = false
    @Published private(set) var isApplyingUpdate = false
    @Published var settingsSection: SettingsSection = .general
    @Published private(set) var nativeLockRecord: NativeLockTransactionRecord? = nil
    @Published private(set) var isNativeLockWorking = false
    @Published private(set) var nativeStorageMigrationReport =
        NativeStorageMigrationReport.notNeeded
    @Published private(set) var storageMigrationErrorMessage: String?
    @Published var presentedError: String?
    @Published private(set) var videoPreparationStates: [UUID: VideoPreparationState] = [:]

    @Published private(set) var usesSystemWallpaper = false
    @Published private(set) var offersSystemWallpaper = false
    @Published private(set) var systemWallpaperTookOver = false
    @Published private var systemWallpaperPlaying = false
    private var systemWallpaperMonitor: Task<Void, Never>?
    private static let systemWallpaperKey = "hikari.systemWallpaper.enabled"

    var supportsSystemWallpaper: Bool {
        [26, 27].contains(ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
            && FileManager.default.fileExists(atPath: Bundle.main.bundleURL
                .appendingPathComponent("Contents/Extensions/HikariWallpaper.appex").path)
    }

    var canEnableSystemWallpaper: Bool {
        supportsSystemWallpaper && !isApplyingUpdate && !isNativeLockWorking
            && !nativeLockMaintenanceInProgress && !updateRequiresNativeLockRestore
            && nativeLockController.transactionReadError == nil
            && storageMigrationErrorMessage == nil && libraryReadError == nil
    }

    private var systemWallpaperDirectory: URL {
        container.rootURL.appendingPathComponent(WallpaperSelection.directoryName)
    }

    private func publishSystemWallpaper(enabled: Bool) throws -> Error? {
        let content = enabled ? selectedContent : nil
        let media = content.map(container.mediaURL(for:))
        let poster = content.flatMap(container.thumbnailURL(for:))
        // Never expose arbitrary paths from a damaged or edited library index.
        if let media, let content {
            guard media.standardizedFileURL.deletingLastPathComponent().path == container.mediaDirectoryURL.path,
                  media.deletingPathExtension().lastPathComponent == content.id.uuidString,
                  poster == nil || poster?.standardizedFileURL.path == container.thumbnailsDirectoryURL
                    .appendingPathComponent(content.id.uuidString + ".jpg").path else {
                throw CocoaError(.fileReadInvalidFileName)
            }
        }
        let selection = WallpaperSelection(
            id: content?.id, fileExtension: media?.pathExtension ?? "",
            paused: settings.playbackPreference != .playing || (settings.pauseOnBattery && stateMonitor.isOnBattery),
            fit: settings.scalingMode == .fit
        )
        return try selection.publish(in: systemWallpaperDirectory, media: media, thumbnail: poster)
    }

    func dismissSystemWallpaperOffer() {
        offersSystemWallpaper = false
    }

    func setSystemWallpaper(_ enabled: Bool) {
        guard enabled != usesSystemWallpaper, !isApplyingUpdate, !isShuttingDown else { return }
        if enabled {
            guard !isNativeLockWorking, !nativeLockMaintenanceInProgress else { return }
            nativeLockRecord = nativeLockController.currentRecord()
            guard canEnableSystemWallpaper else { return }
        }
        do {
            if let cleanupError = try publishSystemWallpaper(enabled: enabled) {
                presentedError = cleanupError.localizedDescription
            }
        } catch {
            presentedError = error.localizedDescription
            return
        }
        nativeLockAutoApplyTask?.cancel()
        nativeLockAutoApplyTask = nil
        nativeLockSelectionQueue.cancel()
        nativeLockPreparationTasks.values.forEach { $0.cancel() }
        nativeRendererRefreshTask?.cancel()
        offersSystemWallpaper = false
        systemWallpaperTookOver = false
        systemWallpaperPlaying = false
        usesSystemWallpaper = enabled
        UserDefaults.standard.set(enabled, forKey: Self.systemWallpaperKey)
        reconcilePlayback()
    }

    private func monitorSystemWallpaper(_ enabled: Bool) {
        guard enabled else {
            systemWallpaperMonitor?.cancel()
            systemWallpaperMonitor = nil
            if systemWallpaperPlaying { systemWallpaperPlaying = false }
            return
        }
        refreshSystemWallpaperPlayback()
        guard systemWallpaperMonitor == nil else { return }
        systemWallpaperMonitor = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1), tolerance: .milliseconds(200)) }
                catch { return }
                guard let self, !Task.isCancelled else { return }
                self.refreshSystemWallpaperPlayback()
            }
        }
    }

    private func refreshSystemWallpaperPlayback() {
        let playing = WallpaperSelection.isPresentingFrames(in: systemWallpaperDirectory)
        if systemWallpaperPlaying != playing { systemWallpaperPlaying = playing }
        // A screen saver can also produce live frames. Only hand off the
        // desktop once macOS has committed the desktop choice as well.
        guard playing, !systemWallpaperTookOver, !stateMonitor.isScreenLocked,
              !stateMonitor.isScreenSaverRunning, !stateMonitor.isSleeping else { return }
        let indexURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store/Index.plist")
        guard let index = try? Data(contentsOf: indexURL),
              WallpaperSelection.isDesktopSelected(
                in: index, provider: "com.hodadako.Hikari.NativeLocal.Wallpaper"
              ) else { return }
        systemWallpaperTookOver = true
        wallpaperController.closeWindows()
    }

    let variant = AppVariant.current
    let container: SharedContainer

    private let settingsStore: SettingsStore
    private let libraryReadError: String?
    private let contentStore: ContentStore
    private let importer: VideoImporter
    private let stateMonitor = SystemStateMonitor()
    private let notificationService = AppNotificationService()
    private lazy var customAppIconStore = CustomAppIconStore(container: container)
    private lazy var customMenuBarIconStore = CustomMenuBarIconStore(container: container)
    private let updateMonitor = AppUpdateMonitor(
        currentVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
            as? String ?? "Development"
    )
    private var updateObservation: AnyCancellable?
    private var playbackObservation: AnyCancellable?
    private let uiInvalidation = DeferredUIInvalidation()
    private lazy var appUpdateInstaller = AppUpdateInstaller()
    private lazy var wallpaperController = WallpaperController()
    private lazy var nativeLockController = NativeLockController(container: container)
    private var nativeLockMaintenanceTask: Task<Void, Never>?
    private var nativeLockAutoApplyTask: Task<Void, Never>?
    private var nativeLockSelectionQueue = NativeLockSelectionQueue()
    private var nativeRendererRefreshTask: Task<Void, Never>?
    private var nativeLockPreparationTasks: [UUID: Task<Void, Never>] = [:]
    private var nativeLockMaintenanceInProgress = false
    private var nativeMaintenanceSchedule = NativeLockMaintenanceSchedule()
    private var nativeRendererRefreshPendingFromUnlockNotification = false
    private var didPresentNativeMaintenanceError = false
    private var wasScreenLocked = false
    private var terminationToken: NSObjectProtocol?
    private var updateTask: Task<Void, Never>?
    private var normalizedMenuBarIconCache: [String: NSImage] = [:]
    private var hasStartedInitialPlayback = false
    private var isShuttingDown = false
    init() {
        var starterError: String?
        do {
            let canonicalURL = try SharedContainer.applicationSupportRootURL(
                directoryName: variant.applicationSupportDirectoryName
            )
            var migrationReport = NativeStorageMigrationReport.notNeeded
            var migrationError: Error?
            let predecessorURLs = NativeStorageMigration.predecessorRootURLs(
                in: canonicalURL.deletingLastPathComponent()
            )
            if !predecessorURLs.isEmpty {
                do {
                    migrationReport = try NativeStorageMigration.migrate(
                        canonicalRootURL: canonicalURL,
                        sourceRootURLs: predecessorURLs,
                        userID: UInt32(getuid())
                    )
                } catch {
                    // Keep the predecessor directory untouched on failure.
                    // Hikari can still open its canonical library, but updates
                    // stay blocked until the migration problem is resolved.
                    migrationError = error
                }
            }

            if migrationError == nil, let resources = Bundle.main.resourceURL {
                do {
                    try StarterWallpaper.installBundled(
                        root: canonicalURL,
                        resources: resources.appendingPathComponent("Wallpapers"),
                        midnightTitle: NSLocalizedString("Midnight Window", comment: "Starter wallpaper title"),
                        christmasTitle: NSLocalizedString("Christmas Window", comment: "Starter wallpaper title")
                    )
                } catch {
                    starterError = error.localizedDescription
                }
            }
            let container = try SharedContainer(rootURL: canonicalURL)
            self.container = container
            self.settingsStore = SettingsStore(container: container)
            self.contentStore = ContentStore(container: container)
            self.importer = VideoImporter(container: container)
            do {
                self.contents = try contentStore.load()
                self.libraryReadError = nil
            } catch {
                self.contents = []
                self.libraryReadError = String(format: NSLocalizedString(
                    "Hikari could not read its library at %@. Check or restore this file, then reopen Hikari. Your videos are preserved. %@",
                    comment: "Library index recovery guidance"
                ), container.contentsURL.path, error.localizedDescription)
            }
            self.settings = settingsStore.load()
            self.nativeStorageMigrationReport = migrationReport
            self.storageMigrationErrorMessage = migrationError?.localizedDescription
        } catch {
            fatalError(
                "\(variant.displayName) could not prepare its storage: "
                    + error.localizedDescription
            )
        }

        if NativeLockOperatingSystemPolicy.current.writeBackend?.isUserAerials == true {
            for content in contents where settings.cancelledNativeLockPreparationIDs.contains(content.id) {
                videoPreparationStates[content.id] = VideoPreparationState(operationID: UUID(), phase: .cancelled)
            }
        }

        stateMonitor.onStateChanged = { [weak self] in
            guard let self else { return }
            let didUnlock = self.wasScreenLocked && !self.stateMonitor.isScreenLocked
            self.wasScreenLocked = self.stateMonitor.isScreenLocked
            if self.stateMonitor.isScreenLocked {
                self.nativeRendererRefreshPendingFromUnlockNotification = false
            }
            if didUnlock {
                // Fallback for systems where the distributed unlock
                // notification is unavailable. The normal path below starts
                // the timer directly from that notification instead of this
                // debounced state callback.
                if !self.nativeRendererRefreshPendingFromUnlockNotification {
                    self.requestNativeRendererRefreshAfterUnlock()
                }
                self.nativeRendererRefreshPendingFromUnlockNotification = false
            }
            self.reconcilePlayback()
            self.resumeDeferredNativeLockSelection()
        }
        stateMonitor.onScreenLocked = { [weak self] in
            self?.cancelNativeRendererRefresh()
            self?.nativeRendererRefreshPendingFromUnlockNotification = false
        }
        stateMonitor.onScreenUnlocked = { [weak self] in
            // Do not wait for the state callback: it is intentionally
            // debounced and can lose an intermediate locked state during
            // quick successive lock cycles. The refresh itself still waits
            // two seconds and never runs while the screen is locked.
            self?.nativeRendererRefreshPendingFromUnlockNotification = true
            self?.requestNativeRendererRefreshAfterUnlock()
        }
        stateMonitor.onDisplaysChanged = { [weak self] in
            guard let self, self.hasPlayableContent else { return }
            // Early WindowServer snapshots only update display membership and
            // geometry. Recreating every AVPlayer here restarts all displays.
            self.wallpaperController.synchronizeDisplayTopology()
        }
        stateMonitor.onDisplaysSettled = { [weak self] in
            guard let self else { return }
            // The final snapshot confirms the topology, but does not tear
            // down healthy players on displays that were not changed.
            self.wallpaperController.finishDisplayTopologyTransitionIfContentAvailable(
                self.hasPlayableContent
            )
        }
        stateMonitor.onActiveSpaceChanged = { [weak self] in
            guard let self else { return }
            self.wallpaperController.refreshWindowsForActiveSpaceIfContentAvailable(
                self.hasPlayableContent
            )
            self.reconcilePlayback()
        }
        stateMonitor.onWakeSettled = { [weak self] in
            guard let self else { return }
            // Playback policy has already run. Repeating it here issues a
            // second play() on unlock.
            self.wallpaperController.rebuildWindowsIfContentAvailable(
                self.hasPlayableContent
            )
        }
        stateMonitor.onActiveSpaceSettled = { [weak self] in
            guard let self else { return }
            // A desktop-level window can remain alive while Mission Control
            // invalidates its AVPlayerLayer presentation surface.  The early
            // Space passes above keep membership current; this final settled
            // pass recreates the surface once, preserving playback state.
            self.wallpaperController.rebuildWindowsIfContentAvailable(
                self.hasPlayableContent
            )
            self.reconcilePlayback()
        }
        stateMonitor.start()
        // These settings belonged to the archived screen-saver/event-tap
        // product. Keep them readable, but never let them affect Hikari.
        settings.overrideSystemLockShortcut = false
        settings.lockScreenPlaybackEnabled = false
        settings.lastKnownScreenSaverInstalled = false
        nativeLockRecord = nativeLockController.currentRecord()
        let prefersSystemWallpaper = UserDefaults.standard.bool(forKey: Self.systemWallpaperKey)
        usesSystemWallpaper = prefersSystemWallpaper && canEnableSystemWallpaper
        offersSystemWallpaper = supportsSystemWallpaper && selectedContent != nil
            && UserDefaults.standard.object(forKey: Self.systemWallpaperKey) == nil
        if offersSystemWallpaper {
            // Closing the first-run guide without opting in keeps desktop playback.
            UserDefaults.standard.set(false, forKey: Self.systemWallpaperKey)
        }
        var withdrawalError: String?
        // A launch that cannot use the extension must not leave its old export
        // live. Withdrawal does not require a readable library or lock state.
        if !usesSystemWallpaper,
           prefersSystemWallpaper || FileManager.default.fileExists(atPath: systemWallpaperDirectory.path) {
            do {
                withdrawalError = try publishSystemWallpaper(enabled: false)?.localizedDescription
            } catch {
                withdrawalError = error.localizedDescription
            }
        }
        wasScreenLocked = stateMonitor.isScreenLocked
        updateNativeLockMaintenance()
        scheduleNativeLockAutoApply()
        settings.launchAtLogin = SMAppService.mainApp.status == .enabled
        try? settingsStore.save(settings)
        applyApplicationIcon()
        wallpaperController.setScalingMode(settings.scalingMode)
        terminationToken = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.shutdown()
            }
        }
        let startupErrors = [libraryReadError, storageMigrationErrorMessage, starterError, withdrawalError]
            .compactMap { $0 }
        if !startupErrors.isEmpty { presentedError = startupErrors.joined(separator: "\n\n") }
        updateObservation = updateMonitor.objectWillChange.sink { [weak self] in
            self?.scheduleUIInvalidation()
        }
        wallpaperController.onDisplayAvailabilityChanged = { [weak self] in
            self?.scheduleUIInvalidation()
        }
        // AVPlayer can start after reconcilePlayback has already refreshed the menu.
        playbackObservation = wallpaperController.rendererPlaybackChanges.sink { [weak self] _ in
            self?.scheduleUIInvalidation()
        }
    }

    /// Lets the settings window reach its first AppKit drawing pass before
    /// opening the selected movie and creating desktop-level wallpaper
    /// windows.  Loading a local 4K movie can synchronously allocate an
    /// AVPlayer item and WindowServer surfaces, neither of which is required
    /// to render Hikari's initial settings screen.
    func startInitialPlayback() {
        guard !hasStartedInitialPlayback else { return }
        hasStartedInitialPlayback = true
        reconcilePlayback()
    }

    var selectedContent: LiveContent? {
        contents.first { $0.id == settings.selectedContentID }
    }

    var selectedMediaURL: URL? {
        selectedContent.map(container.mediaURL(for:))
    }

    var videoPickerDirectoryURL: URL {
        guard let path = settings.lastVideoPickerDirectoryPath else {
            return FileManager.default.homeDirectoryForCurrentUser
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(
            atPath: path,
            isDirectory: &isDirectory
        ), isDirectory.boolValue else {
            return FileManager.default.homeDirectoryForCurrentUser
        }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    var isPlaying: Bool {
        systemWallpaperTookOver ? systemWallpaperPlaying : wallpaperController.isPlaying
    }

    var appDisplayName: String { variant.displayName }

    var attentionTitle: String {
        NSLocalizedString(
            "Hikari Needs Attention",
            comment: "App-specific error alert title"
        )
    }

    var supportsAutomaticUpdates: Bool { variant.supportsAutomaticUpdates }

    var managedMediaDirectoryDisplayPath: String {
        "~/Library/Application Support/\(variant.applicationSupportDirectoryName)/Media"
    }

    var nativeLockPhase: NativeLockTransactionPhase? {
        nativeLockRecord?.journal.phase
    }

    var showsLibrarySetup: Bool {
        libraryReadError == nil && contents.isEmpty && nativeLockRecord == nil
            && nativeLockController.transactionReadError == nil
    }

    var nativeLockSafetyReport: NativeLockSafetyReport {
        if let error = nativeLockController.transactionReadError {
            return NativeLockSafetyReport(
                state: .transactionPreserved,
                title: "Saved Lock Screen transaction could not be read",
                detail: error
            )
        }
        return NativeLockSafetyInspector.evaluate(
            hasSelectedMedia: selectedContent != nil,
            transactionPhase: nativeLockPhase,
            transactionBackend: nativeLockRecord?.journal.backend,
            transactionOperatingSystemMajorVersion: nativeLockRecord?.journal.operatingSystemMajorVersion
        )
    }

    private var canMaintainNativeLock: Bool {
        guard let journal = nativeLockRecord?.journal, journal.phase == .active else {
            return false
        }
        return NativeLockOperatingSystemPolicy.current.canModifyTransaction(
            backend: journal.backend,
            operatingSystemMajorVersion: journal.operatingSystemMajorVersion
        )
    }

    var isVerifyingAerialMapping: Bool { nativeMaintenanceSchedule.isVerifyingAerialMapping }

    var nativeLockAppliedContentTitle: String? {
        guard let sourceID = nativeLockRecord?.request.sourceContentID else {
            return nil
        }
        return contents.first { $0.id == sourceID }?.title
            ?? nativeLockRecord?.request.title
    }

    var updateRequiresNativeLockRestore: Bool {
        nativeLockPhase.map { $0 != .restored } ?? false
    }

    /// Failures that automatic Restore cannot safely resolve. A supported
    /// unfinished transaction is handled just before app replacement instead.
    var updatePreparationBlockedReason: String? {
        if isNativeLockWorking || nativeLockMaintenanceInProgress {
            return NSLocalizedString(
                "Wait for the current Lock Screen operation to finish before updating Hikari.",
                comment: "Native Lock busy update block"
            )
        }
        if let reason = updateStorageBlockedReason { return reason }
        if updateRequiresNativeLockRestore,
           nativeLockSafetyReport.state == .transactionPreserved {
            return NSLocalizedString(nativeLockSafetyReport.detail, comment: "Preserved Native Lock transaction")
        }
        if updateRequiresNativeLockRestore, !stateMonitor.permitsNativeMaintenance {
            return NSLocalizedString(
                "Unlock and wake this Mac before updating Hikari so the previous wallpaper can be restored safely.",
                comment: "Native Lock session update block"
            )
        }
        return nil
    }

    /// The installer still cannot replace the app until Restore has completed.
    var updateBlockedReason: String? {
        if let reason = updatePreparationBlockedReason { return reason }
        guard updateRequiresNativeLockRestore else { return nil }
        return NSLocalizedString(
            "Restore Native Lock before updating Hikari.",
            comment: "Native Lock update block"
        )
    }

    private var updateStorageBlockedReason: String? {
        if let storageMigrationErrorMessage {
            return String(
                format: NSLocalizedString(
                    "Hikari could not finish its storage migration: %@",
                    comment: "Storage migration update block"
                ),
                storageMigrationErrorMessage
            )
        }
        if nativeStorageMigrationReport.requiresRestore,
           nativeLockRecord == nil {
            return NSLocalizedString(
                "Restore the previous Native Lock transaction before updating Hikari.",
                comment: "Legacy Native Lock migration update block"
            )
        }
        if let error = nativeLockController.transactionReadError {
            return error
        }
        return nil
    }

    /// Prepares and applies the selected video, then refreshes the saved transaction
    /// and its maintenance task after either success or failure.
    func applySelectedVideoToNativeLock() {
        guard !usesSystemWallpaper, !isApplyingUpdate, !isNativeLockWorking, let content = selectedContent else { return }
        if settings.desktopOnlyStarterID == content.id {
            settings.desktopOnlyStarterID = nil
            do { try persistSettings() } catch {
                settings.desktopOnlyStarterID = content.id
                presentedError = error.localizedDescription
                return
            }
        }
        if NativeLockOperatingSystemPolicy.current.writeBackend?.isUserAerials == true,
           settings.cancelledNativeLockPreparationIDs.contains(content.id) { return }
        if NativeLockOperatingSystemPolicy.current.writeBackend?.isUserAerials == true,
           !nativeLockController.isCurrentSelectionApplied(content: content, record: nativeLockRecord),
           !nativeLockController.hasPreparedMediaForNativeLock(content: content) {
            prepareNativeLockMediaIfNeeded(for: content)
            return
        }
        isNativeLockWorking = true
        Task { [weak self] in
            guard let self else { return }
            do {
                self.nativeLockRecord = try await self.nativeLockController.apply(content: content) { active in
                    // Retire only requests for the previous mapping. An unlock
                    // during verification must keep its full settling deadline.
                    self.nativeRendererRefreshTask?.cancel()
                    self.nativeRendererRefreshTask = nil
                    self.nativeMaintenanceSchedule.beginAerialVerification()
                    self.nativeLockRecord = active
                }
                self.nativeMaintenanceSchedule.endAerialVerification()
                self.updateNativeLockMaintenance()
                self.isNativeLockWorking = false
                self.resumeDeferredNativeLockSelection()
            } catch {
                self.nativeMaintenanceSchedule.endAerialVerification()
                self.nativeLockRecord = self.nativeLockController.currentRecord()
                self.updateNativeLockMaintenance()
                self.presentedError = error.localizedDescription
                self.isNativeLockWorking = false
                self.nativeLockSelectionQueue.cancel()
            }
            self.scheduleUIInvalidation()
        }
    }

    func restoreNativeLock() {
        guard !isApplyingUpdate, !isNativeLockWorking else { return }
        nativeLockSelectionQueue.cancel()
        nativeLockAutoApplyTask?.cancel()
        nativeLockAutoApplyTask = nil
        isNativeLockWorking = true
        do {
            try restoreNativeLockTransaction()
        } catch {
            presentedError = error.localizedDescription
        }
        isNativeLockWorking = false
        scheduleUIInvalidation()
    }

    /// Shared throwing Restore path: update installation must never continue
    /// after the manual UI's error handler has consumed a Restore failure.
    private func restoreNativeLockTransaction() throws {
        defer {
            nativeLockRecord = nativeLockController.currentRecord()
            updateNativeLockMaintenance()
        }
        try nativeLockController.restore()
        cancelNativeRendererRefresh()
    }

    var canDiscardKnownNoopNativeLockPreflight: Bool {
        guard let nativeLockRecord else { return false }
        return NativeLockRecovery.canDiscardKnownNoopLegacyPreflight(
            nativeLockRecord.journal,
            operatingSystemMajorVersion: ProcessInfo.processInfo
                .operatingSystemVersion.majorVersion
        )
    }

    func discardKnownNoopNativeLockPreflight() {
        guard !isApplyingUpdate, !isNativeLockWorking else { return }
        isNativeLockWorking = true
        defer { isNativeLockWorking = false }
        do {
            try nativeLockController.discardKnownNoopLegacyPreflight()
            nativeLockRecord = nativeLockController.currentRecord()
            didPresentNativeMaintenanceError = false
        } catch {
            presentedError = error.localizedDescription
        }
        scheduleUIInvalidation()
    }

    var appIconImage: NSImage {
        appIconImage(for: settings.appIconStyle)
            ?? NSImage(named: "HikariIconDefault")
            ?? NSApplication.shared.applicationIconImage
    }

    var menuBarIconImage: NSImage {
        menuBarIconImage(for: settings.menuBarIconStyle)
            ?? NSImage(named: "MenuBarIconHikari")
            ?? NSImage(
                systemSymbolName: "sparkles.tv",
                accessibilityDescription: variant.displayName
            )
            ?? NSImage()
    }

    var currentAppVersion: String {
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "Development"
    }

    func importVideo(from url: URL) async {
        if let libraryReadError {
            presentedError = libraryReadError
            return
        }
        guard !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        rememberVideoPickerDirectory(for: url)
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }

        do {
            let content = try await importer.importVideo(
                from: url,
                existingContents: contents
            )
            let updated = contents + [content]
            do {
                try contentStore.save(updated)
            } catch {
                // This UUID belongs to this import and has never entered the index.
                try? FileManager.default.removeItem(at: container.mediaURL(for: content))
                if let thumbnail = container.thumbnailURL(for: content) {
                    try? FileManager.default.removeItem(at: thumbnail)
                }
                throw error
            }
            contents = updated
            settings.selectForPlayback(content.id)
            try persistSettings()
            reconcilePlayback()
            prepareNativeLockMediaIfNeeded(for: content)
            scheduleNativeLockAutoApply()
        } catch {
            if error as? HikariError == .duplicateContent {
                presentedError = NSLocalizedString(
                    "This video is already in your Hikari library.",
                    comment: "Native Local duplicate video error"
                )
            } else {
                presentedError = error.localizedDescription
            }
        }
    }

    func select(_ content: LiveContent) {
        settings.selectForPlayback(content.id)
        saveAndReconcile()
        prepareNativeLockMediaIfNeeded(for: content)
        scheduleNativeLockAutoApply()
    }

    func delete(_ content: LiveContent) {
        guard libraryReadError == nil else { return }
        do {
            if let cleanupError = try WallpaperSelection.withdrawIfSelected(content.id, in: systemWallpaperDirectory) {
                presentedError = cleanupError.localizedDescription
            }
            // Reconcile the committed library even if the preferences write
            // fails. If the index write fails, the item is still in the library.
            defer { reconcilePlayback() }
            contents = try contentStore.delete(content, from: contents)
            nativeLockPreparationTasks[content.id]?.cancel()
            videoPreparationStates.removeValue(forKey: content.id)
            settings.favoriteContentIDs.remove(content.id)
            if settings.desktopOnlyStarterID == content.id { settings.desktopOnlyStarterID = nil }
            settings.cancelledNativeLockPreparationIDs.remove(content.id)
            if settings.selectedContentID == content.id {
                settings.selectedContentID = contents.first?.id
            }
            try persistSettings()
        } catch {
            presentedError = error.localizedDescription
        }
    }

    func isFavorite(_ content: LiveContent) -> Bool {
        settings.favoriteContentIDs.contains(content.id)
    }

    func toggleFavorite(_ content: LiveContent) {
        guard contents.contains(where: { $0.id == content.id }) else { return }
        var updated = settings
        if !updated.favoriteContentIDs.insert(content.id).inserted {
            updated.favoriteContentIDs.remove(content.id)
        }
        do {
            try settingsStore.save(updated)
            settings = updated
        } catch { presentedError = error.localizedDescription }
    }

    func rename(_ content: LiveContent, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let index = contents.firstIndex(where: { $0.id == content.id }) else { return }
        var updated = contents
        updated[index].title = title
        do {
            try contentStore.save(updated)
            contents = updated
        } catch { presentedError = error.localizedDescription }
    }

    func cancelVideoPreparation(_ content: LiveContent) {
        guard nativeLockPreparationTasks[content.id] != nil,
              videoPreparationStates[content.id]?.phase == .converting else { return }
        settings.cancelledNativeLockPreparationIDs.insert(content.id)
        do { try persistSettings() } catch { presentedError = error.localizedDescription }
        videoPreparationStates[content.id]?.phase = .cancelling
        nativeLockPreparationTasks[content.id]?.cancel()
        if selectedContent?.id == content.id {
            nativeLockAutoApplyTask?.cancel()
            nativeLockAutoApplyTask = nil
        }
    }

    func retryVideoPreparation(_ content: LiveContent) {
        guard !isApplyingUpdate, !isShuttingDown,
              nativeLockPreparationTasks[content.id] == nil,
              contents.contains(where: { $0.id == content.id }) else { return }
        var updated = settings
        updated.cancelledNativeLockPreparationIDs.remove(content.id)
        do {
            try settingsStore.save(updated)
            settings = updated
        } catch {
            presentedError = error.localizedDescription
            return
        }
        videoPreparationStates.removeValue(forKey: content.id)
        prepareNativeLockMediaIfNeeded(for: content)
        if selectedContent?.id == content.id { scheduleNativeLockAutoApply() }
    }

    func togglePlayback() {
        settings.playbackPreference = settings.playbackPreference == .playing
            ? .paused
            : .playing
        saveAndReconcile()
    }

    func setScalingMode(_ mode: ScalingMode) {
        settings.scalingMode = mode
        wallpaperController.setScalingMode(mode)
        saveAndReconcile()
    }

    func setAppIconStyle(_ style: AppIconStyle) {
        guard style != .custom || customAppIconStore.image(
            relativePath: settings.customAppIconRelativePath
        ) != nil else {
            return
        }
        settings.appIconStyle = style
        applyApplicationIcon()
        do {
            try persistSettings()
        } catch {
            presentedError = error.localizedDescription
        }
        scheduleUIInvalidation()
    }

    func setMenuBarIconStyle(_ style: MenuBarIconStyle) {
        guard style != .custom || customMenuBarIconStore.image(
            relativePath: settings.customMenuBarIconRelativePath
        ) != nil else {
            return
        }
        settings.menuBarIconStyle = style
        do {
            try persistSettings()
        } catch {
            presentedError = error.localizedDescription
        }
        scheduleUIInvalidation()
    }

    func importCustomAppIcon(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }
        do {
            settings.customAppIconRelativePath = try customAppIconStore.importIcon(
                from: url
            )
            settings.appIconStyle = .custom
            try persistSettings()
            applyApplicationIcon()
            scheduleUIInvalidation()
        } catch {
            presentedError = error.localizedDescription
        }
    }

    func importCustomMenuBarIcon(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }
        do {
            settings.customMenuBarIconRelativePath = try customMenuBarIconStore.importIcon(
                from: url
            )
            settings.menuBarIconStyle = .custom
            normalizedMenuBarIconCache.removeAll()
            try persistSettings()
            scheduleUIInvalidation()
        } catch {
            presentedError = error.localizedDescription
        }
    }

    func appIconImage(for style: AppIconStyle) -> NSImage? {
        if style == .custom {
            return customAppIconStore.image(
                relativePath: settings.customAppIconRelativePath
            )
        }
        guard let assetName = style.assetName else { return nil }
        return NSImage(named: assetName)
    }

    func menuBarIconImage(for style: MenuBarIconStyle) -> NSImage? {
        let cacheKey = style == .custom
            ? "custom:\(settings.customMenuBarIconRelativePath ?? "")"
            : style.rawValue
        if let cachedImage = normalizedMenuBarIconCache[cacheKey] {
            return cachedImage
        }

        let sourceImage: NSImage?
        if style == .custom {
            sourceImage = customMenuBarIconStore.image(
                relativePath: settings.customMenuBarIconRelativePath
            )
        } else if let assetName = style.assetName {
            sourceImage = NSImage(named: assetName)
        } else {
            sourceImage = nil
        }
        guard let sourceImage else { return nil }

        let normalizedImage = MenuBarIconRenderer.normalizedImage(from: sourceImage)
        normalizedImage.isTemplate = style.isTemplate
        normalizedMenuBarIconCache[cacheKey] = normalizedImage
        return normalizedImage
    }

    func checkForUpdates() {
        guard variant.supportsAutomaticUpdates, !isApplyingUpdate else { return }
        updateMonitor.checkForUpdates()
    }

    var latestRelease: LatestRelease? { updateMonitor.latestRelease }
    var updateCheckState: UpdateCheckState { updateMonitor.state }
    var updateErrorMessage: String? { updateMonitor.errorMessage }
    var hasUpdateAvailable: Bool { updateMonitor.hasUpdateAvailable }

    func startUpdateMonitoring() {
        guard variant.supportsAutomaticUpdates, !isApplyingUpdate, !isShuttingDown else { return }
        updateMonitor.start()
    }

    func applyLatestUpdate() {
        guard variant.supportsAutomaticUpdates else { return }
        guard !isApplyingUpdate, !isShuttingDown else { return }
        nativeLockRecord = nativeLockController.currentRecord()
        if let reason = updatePreparationBlockedReason {
            presentedError = reason
            return
        }
        guard let release = latestRelease,
              updateCheckState == .updateAvailable else {
            checkForUpdates()
            return
        }
        isApplyingUpdate = true
        nativeLockSelectionQueue.cancel()
        updateMonitor.stop()
        nativeLockAutoApplyTask?.cancel()
        nativeLockAutoApplyTask = nil
        stopNativeLockMaintenance()
        let installer = appUpdateInstaller
        updateTask?.cancel()
        updateTask = Task { [weak self, installer] in
            do {
                try await installer.install(release) { [weak self] in
                    guard let self, !self.isShuttingDown else { throw CancellationError() }
                    self.nativeLockRecord = self.nativeLockController.currentRecord()
                    if let reason = self.updatePreparationBlockedReason {
                        throw AppUpdatePreparationError(message: reason)
                    }
                    if self.updateRequiresNativeLockRestore {
                        // The existing Restore validates backups, ownership and
                        // OS provenance. Its error must abort app replacement.
                        self.isNativeLockWorking = true
                        defer { self.isNativeLockWorking = false }
                        try self.restoreNativeLockTransaction()
                    }
                    if let reason = self.updateBlockedReason {
                        throw AppUpdatePreparationError(message: reason)
                    }
                }
            } catch is CancellationError {
                guard let self else { return }
                self.isApplyingUpdate = false
                self.updateNativeLockMaintenance()
                self.startUpdateMonitoring()
            } catch {
                guard let self else { return }
                self.isApplyingUpdate = false
                self.updateNativeLockMaintenance()
                self.startUpdateMonitoring()
                self.presentedError = error.localizedDescription
            }
        }
    }

    func setMuted(_ muted: Bool) {
        settings.isMuted = muted
        wallpaperController.setMuted(muted)
        saveAndReconcile()
    }

    func setPauseOnBattery(_ enabled: Bool) {
        settings.pauseOnBattery = enabled
        saveAndReconcile()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            settings.launchAtLogin = enabled
            try persistSettings()
        } catch {
            presentedError = String(
                format: NSLocalizedString(
                    "Login item could not be updated: %@",
                    comment: "Login item update error"
                ),
                error.localizedDescription
            )
        }
    }

    func thumbnailURL(for content: LiveContent) -> URL? {
        container.thumbnailURL(for: content)
    }

    func shutdown() {
        guard !isShuttingDown else { return }
        isShuttingDown = true
        systemWallpaperMonitor?.cancel()
        updateObservation?.cancel()
        playbackObservation?.cancel()
        stateMonitor.stop()
        updateTask?.cancel()
        updateMonitor.stop()
        nativeLockMaintenanceTask?.cancel()
        nativeLockMaintenanceTask = nil
        nativeLockAutoApplyTask?.cancel()
        nativeLockAutoApplyTask = nil
        nativeRendererRefreshTask?.cancel()
        nativeRendererRefreshTask = nil
        nativeLockPreparationTasks.values.forEach { $0.cancel() }
        nativeLockPreparationTasks.removeAll()
        wallpaperController.closeWindows()
    }

    deinit {
        if let terminationToken {
            NotificationCenter.default.removeObserver(terminationToken)
        }
    }

    // Forward computed/child-object changes only after the current UI update.
    // @Published properties retain their normal synchronous semantics.
    private func scheduleUIInvalidation() {
        guard !isShuttingDown else { return }
        uiInvalidation.request { [weak self] in
            guard let self, !self.isShuttingDown else { return }
            self.objectWillChange.send()
        }
    }

    private func reconcilePlayback() {
        // Publish first. The desktop player stays available until the extension
        // actually presents the selected movie, including across setup restarts.
        if usesSystemWallpaper {
            let policy = PlaybackPolicy(
                userWantsPlayback: settings.playbackPreference == .playing,
                pauseOnBattery: settings.pauseOnBattery,
                isOnBattery: stateMonitor.isOnBattery,
                hasContent: selectedContent != nil
            )
            do {
                if let cleanupError = try publishSystemWallpaper(enabled: true) {
                    presentedError = cleanupError.localizedDescription
                }
                monitorSystemWallpaper(policy.shouldPlay && !stateMonitor.isSleeping)
                if systemWallpaperTookOver {
                    if pauseReasons != policy.pauseReasons { pauseReasons = policy.pauseReasons }
                    return
                }
            } catch {
                monitorSystemWallpaper(false)
                systemWallpaperTookOver = false
                // Do not silently hide a failed withdrawal when an export
                // could still be active in System Settings.
                presentedError = WallpaperSelection.publicationFailureMessage(error) {
                    try publishSystemWallpaper(enabled: false)
                }
            }
        } else {
            monitorSystemWallpaper(false)
        }
        let mediaURL = selectedMediaURL
        let hasContent = hasPlayableContent
        let playableURL = hasContent ? mediaURL : nil

        wallpaperController.setContentAvailable(hasContent)

        let policy = PlaybackPolicy(
            userWantsPlayback: settings.playbackPreference == .playing,
            pauseOnBattery: settings.pauseOnBattery,
            isOnBattery: stateMonitor.isOnBattery,
            isScreenLocked: stateMonitor.isScreenLocked,
            isScreenSaverRunning: stateMonitor.isScreenSaverRunning,
            isSleeping: stateMonitor.isSleeping,
            hasContent: hasContent
        )
        if pauseReasons != policy.pauseReasons {
            pauseReasons = policy.pauseReasons
        }
        if policy.shouldPlay {
            wallpaperController.setContent(url: playableURL, muted: settings.isMuted)
            wallpaperController.play()
        } else {
            wallpaperController.setContent(url: playableURL, muted: settings.isMuted)
            wallpaperController.pause()
        }
        scheduleUIInvalidation()
    }

    private var autoApplyAvailable: Bool {
        !isNativeLockWorking && !nativeLockMaintenanceInProgress
            && !stateMonitor.isScreenSaverRunning && sessionAllowsNativeLockChanges
    }

    private func resumeDeferredNativeLockSelection() {
        if nativeLockSelectionQueue.takeIfReady(currentID: settings.selectedContentID, available: autoApplyAvailable) {
            scheduleNativeLockAutoApply()
        }
    }

    /// Retries a failed journal read when a video is selected or imported, then
    /// debounces automatic application on a supported user Aerial backend.
    /// A recovered active journal also resumes its eligible maintenance task.
    private func scheduleNativeLockAutoApply() {
        guard !usesSystemWallpaper, !isApplyingUpdate, !isShuttingDown, settings.permitsAutomaticLockSelection else { return }
        // The saved journal can still describe the previous selection until Apply completes.
        if !autoApplyAvailable,
           NativeLockOperatingSystemPolicy.current.writeBackend?.isUserAerials == true,
           let id = settings.selectedContentID {
            nativeLockSelectionQueue.deferSelection(id)
            return
        }
        if nativeLockController.transactionReadError != nil {
            nativeLockRecord = nativeLockController.currentRecord()
            updateNativeLockMaintenance()
        }
        guard NativeLockOperatingSystemPolicy.current.writeBackend?.isUserAerials == true,
              nativeLockController.transactionReadError == nil,
              nativeLockRecord == nil || canMaintainNativeLock,
              let content = selectedContent,
              !settings.cancelledNativeLockPreparationIDs.contains(content.id) else {
            return
        }
        let isCurrentSelectionAlreadyApplied = nativeLockController.isCurrentSelectionApplied(
            content: content, record: nativeLockRecord
        )
        guard !isCurrentSelectionAlreadyApplied else { return }
        guard nativeLockController.hasPreparedMediaForNativeLock(content: content) else {
            prepareNativeLockMediaIfNeeded(for: content)
            return
        }
        guard nativeLockAutoApplyTask == nil else { return }
        nativeLockAutoApplyTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, let self else { return }
            defer { self.nativeLockAutoApplyTask = nil }
            guard !self.isApplyingUpdate,
                  self.settings.permitsAutomaticLockSelection,
                  !self.isShuttingDown,
                  self.nativeLockController.transactionReadError == nil,
                  self.nativeLockRecord == nil || self.canMaintainNativeLock,
                  let content = self.selectedContent,
                  !self.settings.cancelledNativeLockPreparationIDs.contains(content.id) else {
                return
            }
            if !self.autoApplyAvailable {
                self.nativeLockSelectionQueue.deferSelection(content.id)
                return
            }
            self.applySelectedVideoToNativeLock()
        }
    }

    /// Prepares the macOS 26/27 Aerial derivative outside the selection
    /// transaction. The desktop selection stays immediate; the Lock Screen
    /// swap waits until this cache is atomically ready.
    private func prepareNativeLockMediaIfNeeded(for content: LiveContent) {
        guard !usesSystemWallpaper else { return }
        guard !isApplyingUpdate, !isShuttingDown,
              !settings.cancelledNativeLockPreparationIDs.contains(content.id),
              NativeLockOperatingSystemPolicy.current.writeBackend?.isUserAerials == true,
              !nativeLockController.hasPreparedMediaForNativeLock(content: content),
              nativeLockPreparationTasks[content.id] == nil else {
            return
        }
        let contentID = content.id
        let operationID = UUID()
        videoPreparationStates[contentID] = VideoPreparationState(operationID: operationID)
        let notificationService = self.notificationService
        Task {
            await notificationService.postNativeLockPreparationStarted(for: content)
        }
        nativeLockPreparationTasks[contentID] = Task(priority: .userInitiated) {
            [weak self] in
            guard let self else { return }
            defer { self.nativeLockPreparationTasks.removeValue(forKey: contentID) }
            do {
                try await self.nativeLockController.prepareMediaForNativeLock(
                    content: content
                ) { [weak self] fraction in
                    Task { @MainActor [weak self] in
                        guard let self,
                              self.videoPreparationStates[contentID]?.operationID == operationID,
                              self.videoPreparationStates[contentID]?.phase == .converting else { return }
                        let previous = self.videoPreparationStates[contentID]?.fractionCompleted ?? 0
                        self.videoPreparationStates[contentID]?.fractionCompleted = max(previous, fraction)
                    }
                }
                try Task.checkCancellation()
                self.videoPreparationStates.removeValue(forKey: contentID)
                guard let current = self.contents.first(where: { $0.id == contentID }) else { return }
                _ = await self.notificationService.postNativeLockPreparationReady(
                    for: current
                )
                if self.settings.selectedContentID == contentID {
                    self.scheduleNativeLockAutoApply()
                }
            } catch is CancellationError {
                if self.contents.contains(where: { $0.id == contentID }), !self.isShuttingDown {
                    self.videoPreparationStates[contentID]?.phase = .cancelled
                } else {
                    self.videoPreparationStates.removeValue(forKey: contentID)
                }
            } catch {
                if self.contents.contains(where: { $0.id == contentID }), !self.isShuttingDown {
                    self.videoPreparationStates[contentID]?.phase = .failed
                    self.presentedError = error.localizedDescription
                }
            }
        }
    }

    /// Starts one maintenance task for an active transaction on its supported backend.
    /// The suspending clock avoids accumulating work while the Mac sleeps.
    private func startNativeLockMaintenance() {
        guard !isApplyingUpdate,
              nativeLockMaintenanceTask == nil,
              canMaintainNativeLock else {
            return
        }
        nativeMaintenanceSchedule.requestRefresh()
        let clock = SuspendingClock()
        nativeLockMaintenanceTask = Task { [weak self] in
            await self?.performNativeLockMaintenance()
            while !Task.isCancelled {
                try? await clock.sleep(
                    until: clock.now.advanced(by: .seconds(5))
                )
                guard !Task.isCancelled else { return }
                await self?.performNativeLockMaintenance()
            }
        }
    }

    /// Reconciles the maintenance task with the current journal and backend policy.
    private func updateNativeLockMaintenance() {
        if canMaintainNativeLock {
            startNativeLockMaintenance()
        } else {
            stopNativeLockMaintenance()
        }
    }

    private func stopNativeLockMaintenance() {
        nativeLockMaintenanceTask?.cancel()
        nativeLockMaintenanceTask = nil
        cancelNativeRendererRefresh()
    }

    private func cancelNativeRendererRefresh() {
        nativeRendererRefreshTask?.cancel()
        nativeRendererRefreshTask = nil
        nativeMaintenanceSchedule.cancel()
    }

    /// Schedules one renderer refresh after the outgoing Lock Screen has settled.
    /// Transactions without a supported runtime backend cannot schedule a refresh.
    private func requestNativeRendererRefreshAfterUnlock() {
        guard !isApplyingUpdate, canMaintainNativeLock else { return }
        nativeRendererRefreshTask?.cancel()
        nativeMaintenanceSchedule.didUnlock(at: ProcessInfo.processInfo.systemUptime)
        nativeRendererRefreshTask = Task { [weak self] in
            // WallpaperAgent owns the outgoing Lock Screen surface briefly
            // after the unlock notification. Restarting it immediately tears
            // down that surface during the transition and visibly flashes the
            // desktop. Wait for the transition to settle, then refresh once
            // while the session is safely unlocked.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self else { return }
            self.nativeRendererRefreshTask = nil
            await self.performNativeLockMaintenance()
        }
    }

    /// Reconciles the active mapping while the session is awake and unlocked.
    /// Transient failures retain the renderer refresh request for the next pass.
    private func performNativeLockMaintenance() async {
        // Give the latest selection priority over refreshing the old asset.
        // A selection can arrive during the unlock delay or an async repair.
        resumeDeferredNativeLockSelection()
        guard nativeLockAutoApplyTask == nil, permitsNativeMaintenance,
              canMaintainNativeLock,
              !nativeLockMaintenanceInProgress,
              !isNativeLockWorking else { return }
        nativeLockMaintenanceInProgress = true
        let shouldRefreshRenderer = nativeMaintenanceSchedule.consumeRefresh()
        defer {
            nativeLockMaintenanceInProgress = false
            resumeDeferredNativeLockSelection()
        }
        do {
            nativeLockRecord = try await nativeLockController
                .maintainActiveTransaction(
                    refreshRenderer: shouldRefreshRenderer,
                    mayModifyRenderer: { [weak self] in
                        self?.permitsNativeMaintenance == true && !Task.isCancelled
                    }
                )
            didPresentNativeMaintenanceError = false
            scheduleUIInvalidation()
        } catch NativeLockMaintenanceDeferred.sessionTransition {
            // Re-locking is an expected deferral, not a damaged transaction.
            // The next unlock must start its own full settling interval.
            if shouldRefreshRenderer { nativeMaintenanceSchedule.requestRefresh() }
        } catch {
            // Keep a renderer refresh pending after a transient process-control
            // failure. Mapping reconciliation is idempotent and will be retried
            // by the next five-second maintenance tick.
            if shouldRefreshRenderer { nativeMaintenanceSchedule.requestRefresh() }
            nativeLockRecord = nativeLockController.currentRecord()
            if !didPresentNativeMaintenanceError {
                presentedError = error.localizedDescription
                didPresentNativeMaintenanceError = true
            }
        }
    }

    // A cancelled maintenance pass may finish after Restore and release
    // a newer selection. Only the maintenance operation inherits cancellation.
    private var permitsNativeMaintenance: Bool {
        !Task.isCancelled && sessionAllowsNativeLockChanges
    }

    private var sessionAllowsNativeLockChanges: Bool {
        !isApplyingUpdate && !isShuttingDown
            && stateMonitor.permitsNativeMaintenance
            && nativeMaintenanceSchedule.permitsMaintenance(
                at: ProcessInfo.processInfo.systemUptime
            )
    }

    private var hasPlayableContent: Bool {
        guard !systemWallpaperTookOver, let mediaURL = selectedMediaURL else { return false }
        return FileManager.default.fileExists(atPath: mediaURL.path)
    }

    private func saveAndReconcile() {
        do {
            try persistSettings()
        } catch {
            presentedError = error.localizedDescription
        }
        reconcilePlayback()
    }

    private func persistSettings() throws {
        try settingsStore.save(settings)
    }

    private func rememberVideoPickerDirectory(for url: URL) {
        let directoryURL = url.deletingLastPathComponent()
        settings.lastVideoPickerDirectoryPath = directoryURL.path
        do {
            try persistSettings()
        } catch {
            presentedError = error.localizedDescription
        }
    }

    private func applyApplicationIcon() {
        let image = appIconImage
        let appURL = Bundle.main.bundleURL
        let appPath = appURL.path
        image.isTemplate = false
        NSApplication.shared.applicationIconImage = image

        let finderIcon = settings.appIconStyle == .custom ? image : nil
        guard NSWorkspace.shared.setIcon(
            finderIcon,
            forFile: appPath,
            options: []
        ) else {
            presentedError = NSLocalizedString(
                "The Finder icon could not be updated.",
                comment: "Finder app icon update failure"
            )
            return
        }

        // Finder keeps a separate icon cache from Launch Services. The default
        // style clears any custom Finder override so AppIcon.icns remains the
        // canonical icon; the custom style writes its imported image instead.
        NSWorkspace.shared.noteFileSystemChanged(appPath)
        NSWorkspace.shared.noteFileSystemChanged(
            appURL.deletingLastPathComponent().path
        )
        DistributedNotificationCenter.default().post(
            name: Notification.Name("com.apple.FinderInfoChanged"),
            object: appPath,
            userInfo: nil
        )
        LSRegisterURL(appURL as CFURL, true)
    }
}

private struct AppUpdatePreparationError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
