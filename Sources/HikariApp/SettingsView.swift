import AppKit
import HikariCore
import HikariNativeLock
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            settingsContent
            Divider()
            HStack {
                Spacer()
                Button(role: .destructive) {
                    model.shutdown()
                    NSApplication.shared.terminate(nil)
                } label: {
                    Label("Quit \(model.appDisplayName)", systemImage: "power")
                }
                .keyboardShortcut("q")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .alert(
            model.attentionTitle,
            isPresented: Binding(
                get: { model.presentedError != nil },
                set: { if !$0 { model.presentedError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.presentedError ?? "")
        }
    }

    @ViewBuilder
    private var settingsContent: some View {
        if model.showsLibrarySetup && model.settingsSection != .about {
            WelcomeView(model: model)
        } else {
            TabView(selection: $model.settingsSection) {
                GeneralSettingsView(model: model)
                    .tabItem { Label("General", systemImage: "gearshape") }
                    .tag(SettingsSection.general)
                AboutView(model: model)
                    .tabItem { Label("About", systemImage: "info.circle") }
                    .tag(SettingsSection.about)
            }
            .padding(20)
        }
    }
}

enum SettingsSection: Hashable {
    case general
    case about
}

private struct WelcomeView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            HikariIconPreview(image: model.appIconImage, size: 82)
            VStack(spacing: 8) {
                Text("Welcome to \(model.appDisplayName)")
                    .font(.largeTitle.weight(.semibold))
                Text(
                    "Choose a video and Hikari will copy it into a managed library,\n"
                        + "then play it quietly behind your desktop."
                )
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            }
            VStack(spacing: 8) {
                Label("Choose a video from anywhere on your Mac", systemImage: "folder")
                    .font(.headline)
                Text("You do not need to move it manually. Hikari stores its copy in:")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(model.managedMediaDirectoryDisplayPath)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
            }
            .padding(16)
            .frame(maxWidth: 460)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            Button {
                chooseVideo()
            } label: {
                Label(
                    model.isImporting ? "Importing…" : "Choose Video…",
                    systemImage: "plus"
                )
                .frame(minWidth: 150)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(model.isImporting)
            Text("Your original file is never modified")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .padding(36)
    }

    private func chooseVideo() {
        guard let url = VideoPicker.chooseVideo(
            startingAt: model.videoPickerDirectoryURL
        ) else {
            return
        }
        Task { await model.importVideo(from: url) }
    }
}

private struct GeneralSettingsView: View {
    @ObservedObject var model: AppModel
    @State private var pendingDeletion: LiveContent?
    @State private var pendingRename: LiveContent?
    @State private var renamedTitle = ""
    @State private var searchQuery = ""
    @State private var appliedQuery = ""
    @State private var favoritesOnly = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showSetupFirst: Bool {
        model.offersSystemWallpaper || (model.usesSystemWallpaper && !model.systemWallpaperTookOver)
    }

    private func openSystemSettings(_ pane: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.\(pane)-Settings.extension"),
              NSWorkspace.shared.open(url) else {
            model.presentedError = NSLocalizedString("Open Wallpaper or Screen Saver in System Settings.", comment: "")
            return
        }
    }

    private var systemWallpaperSection: some View {
        Section("System Wallpaper") {
            if model.offersSystemWallpaper {
                Text("Set up System Wallpaper (Beta)")
                    .font(.headline)
                Text("Share the selected video and thumbnail with the Hikari extension. Your desktop player will keep running until macOS starts playing the video silently.")
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Open Wallpaper Settings…") {
                        model.setSystemWallpaper(true)
                        if model.usesSystemWallpaper { openSystemSettings("Wallpaper") }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!model.canEnableSystemWallpaper || model.selectedContent == nil)
                    Button("Keep Desktop Player") { model.dismissSystemWallpaperOffer() }
                }
            } else {
                Toggle("Use Hikari Wallpaper Extension (Beta)", isOn: Binding(
                    get: { model.usesSystemWallpaper }, set: model.setSystemWallpaper
                ))
                .disabled(model.isApplyingUpdate || (!model.usesSystemWallpaper && !model.canEnableSystemWallpaper))
            }
            if model.usesSystemWallpaper {
                if !model.systemWallpaperTookOver {
                    Text("Waiting for macOS to play the selected video. The desktop player will stop automatically.")
                        .font(.callout)
                }
                Text("Choose Hikari → Current Hikari Video in System Settings for Wallpaper and Screen Saver. The selected video follows your library selection and plays silently. Choose a different system wallpaper before turning this off.")
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    Button("Open Wallpaper Settings…") { openSystemSettings("Wallpaper") }
                    Button("Open Screen Saver Settings…") { openSystemSettings("ScreenSaver") }
                }
            } else if model.updateRequiresNativeLockRestore {
                Text("Restore your previous wallpaper below before switching to the extension.")
            } else if !model.offersSystemWallpaper {
                Text("Let macOS display the selected video instead of the desktop player. Only the current movie and thumbnail are shared with the extension.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    var body: some View {
        Form {
            if showSetupFirst { systemWallpaperSection }
            Section("Library") {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        TextField("Search videos", text: $searchQuery, prompt: Text("Search videos"))
                            .labelsHidden()
                            .textFieldStyle(.plain)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button { searchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Clear Search")
                        .disabled(searchQuery.isEmpty)
                        .opacity(searchQuery.isEmpty ? 0 : 1)
                        .accessibilityHidden(searchQuery.isEmpty)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(.background, in: RoundedRectangle(cornerRadius: 6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(.quaternary)
                            .allowsHitTesting(false)
                    }
                    Toggle(isOn: $favoritesOnly) {
                        Label("Favorites only", systemImage: "star")
                    }
                    .toggleStyle(.button)
                    .controlSize(.small)
                }
                if filteredContents.isEmpty {
                    Text("No matching videos").foregroundStyle(.secondary)
                }
                ForEach(filteredContents) { content in
                    libraryRow(content)
                }
                Button { chooseVideo() } label: {
                    Label("Import Video…", systemImage: "plus")
                }
            }

            if !model.usesSystemWallpaper { preparationSection }

            Section("Playback") {
                Toggle(
                    "Launch Hikari at login",
                    isOn: Binding(
                        get: { model.settings.launchAtLogin },
                        set: model.setLaunchAtLogin
                    )
                )
                Toggle(
                    "Pause while on battery",
                    isOn: Binding(
                        get: { model.settings.pauseOnBattery },
                        set: model.setPauseOnBattery
                    )
                )
                Toggle(
                    "Mute video",
                    isOn: Binding(
                        get: { model.settings.isMuted },
                        set: model.setMuted
                    )
                )
                .disabled(model.systemWallpaperTookOver)
            }

            Section("App Icon") {
                HStack(spacing: 16) {
                    ForEach(AppIconStyle.allCases) { style in
                        let isSelected = model.settings.appIconStyle == style
                        if style == .custom {
                            CustomIconButton(
                                label: "Choose an image for your custom Hikari icon.",
                                isSelected: isSelected,
                                chooseImage: chooseCustomIcon
                            )
                        } else {
                            Button { model.setAppIconStyle(style) } label: {
                                IconPickerTile(title: appIconDisplayName(for: style), isSelected: isSelected) {
                                    HikariIconPreview(image: model.appIconImage(for: style), size: 64)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Section("Menu Bar Icon") {
                HStack(spacing: 16) {
                    ForEach(MenuBarIconStyle.allCases) { style in
                        let isSelected = model.settings.menuBarIconStyle == style
                        if style == .custom {
                            CustomIconButton(
                                label: "Choose an image for your custom menu bar icon.",
                                isSelected: isSelected,
                                chooseImage: chooseCustomMenuBarIcon
                            )
                        } else {
                            Button { model.setMenuBarIconStyle(style) } label: {
                                IconPickerTile(title: menuBarIconDisplayName(for: style), isSelected: isSelected) {
                                    MenuBarIconPreview(image: model.menuBarIconImage(for: style), size: 58, style: style)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Section("Scaling") {
                Picker(
                    "Video scaling",
                    selection: Binding(
                        get: { model.settings.scalingMode },
                        set: model.setScalingMode
                    )
                ) {
                    Text("Fill").tag(ScalingMode.fill)
                    Text("Fit").tag(ScalingMode.fit)
                }
                .pickerStyle(.segmented)
            }

            if model.supportsSystemWallpaper && !showSetupFirst { systemWallpaperSection }
            if !model.usesSystemWallpaper { NativeLockStatusSection(model: model) }
        }
        .formStyle(.grouped)
        .task(id: searchQuery) {
            let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            if !query.isEmpty {
                do {
                    try await Task.sleep(for: .milliseconds(200))
                } catch { return }
            }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
                appliedQuery = query
            }
        }
        .confirmationDialog(
            "Delete this video from Hikari?",
            isPresented: Binding(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let content = pendingDeletion { model.delete(content) }
                pendingDeletion = nil
            }
            Button("Cancel", role: .cancel) { pendingDeletion = nil }
        } message: {
            Text("The original video will not be changed.")
        }
        .alert("Rename Video", isPresented: Binding(
            get: { pendingRename != nil },
            set: { if !$0 { pendingRename = nil } }
        )) {
            TextField("Video title", text: $renamedTitle)
            Button("Save") {
                if let content = pendingRename { model.rename(content, to: renamedTitle) }
                pendingRename = nil
            }
            .disabled(renamedTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) { pendingRename = nil }
        } message: {
            Text("Only the library title changes. Your video file is not renamed.")
        }
    }

    private var filteredContents: [LiveContent] {
        model.contents.filter {
            (!favoritesOnly || model.isFavorite($0))
                && (appliedQuery.isEmpty || $0.title.localizedStandardContains(appliedQuery))
        }
    }

    private func libraryRow(_ content: LiveContent) -> some View {
        HStack(spacing: 8) {
            ThumbnailView(url: model.thumbnailURL(for: content))
                .frame(width: 72, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(content.title).lineLimit(2)
                Text("\(content.width) × \(content.height) · " + durationText(content.duration))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if content.id == model.selectedContent?.id {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.tint)
                    .accessibilityLabel("Selected")
            } else {
                Button("Use") { model.select(content) }
            }
            Button { model.toggleFavorite(content) } label: {
                Image(systemName: model.isFavorite(content) ? "star.fill" : "star")
                    .foregroundStyle(model.isFavorite(content) ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(localized(model.isFavorite(content) ? "Remove from Favorites" : "Add to Favorites")))
            .help(Text(localized(model.isFavorite(content) ? "Remove from Favorites" : "Add to Favorites")))
            Button {
                renamedTitle = content.title
                pendingRename = content
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Rename Video")
            .help("Rename Video")
            Button(role: .destructive) { pendingDeletion = content } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Delete \(content.title)")
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var preparationSection: some View {
        let preparing = model.contents.filter { model.videoPreparationStates[$0.id] != nil }
        if !preparing.isEmpty {
            Section("Lock Screen Video Preparation") {
                ForEach(preparing) { content in
                    if let state = model.videoPreparationStates[content.id] {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(content.title).lineLimit(2)
                            switch state.phase {
                            case .converting:
                                HStack(spacing: 8) {
                                    ProgressView(value: state.fractionCompleted, total: 1)
                                        .accessibilityLabel("Converting video")
                                    Text(state.fractionCompleted, format: .percent.precision(.fractionLength(0)))
                                        .monospacedDigit()
                                    Button("Cancel") { model.cancelVideoPreparation(content) }
                                }
                            case .cancelling:
                                HStack {
                                    ProgressView().controlSize(.small)
                                    Text("Cancelling conversion…")
                                }
                            case .cancelled, .failed:
                                HStack {
                                    Text(localized(state.phase == .cancelled ? "Conversion cancelled" : "Conversion failed"))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Retry Conversion") { model.retryVideoPreparation(content) }
                                        .disabled(model.isApplyingUpdate || model.isNativeLockWorking)
                                }
                            }
                        }
                    }
                }
                Text("Cancelling keeps desktop playback and the existing Lock Screen unchanged. Retry when you are ready.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func chooseVideo() {
        guard let url = VideoPicker.chooseVideo(
            startingAt: model.videoPickerDirectoryURL
        ) else {
            return
        }
        Task { await model.importVideo(from: url) }
    }

    private func chooseCustomIcon() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose an image for your custom Hikari icon."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.importCustomAppIcon(from: url)
    }

    private func chooseCustomMenuBarIcon() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose an image for your custom menu bar icon."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.importCustomMenuBarIcon(from: url)
    }

    private func durationText(_ duration: Double) -> String {
        let seconds = Int(duration.rounded())
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func appIconDisplayName(for style: AppIconStyle) -> String {
        style == .hikari ? model.appDisplayName : style.localizedName
    }

    private func menuBarIconDisplayName(for style: MenuBarIconStyle) -> String {
        style == .hikari ? model.appDisplayName : style.localizedName
    }
}

private struct CustomIconButton: View {
    let label: LocalizedStringKey
    let isSelected: Bool
    let chooseImage: () -> Void

    var body: some View {
        Button(action: chooseImage) {
            IconPickerTile(title: localized("Custom"), isSelected: isSelected) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 64, height: 64)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .help(Text(label))
    }
}

/// Both icon pickers share geometry while retaining their own preview rendering.
private struct IconPickerTile<Preview: View>: View {
    let title: String
    let isSelected: Bool
    let preview: Preview

    init(title: String, isSelected: Bool, @ViewBuilder preview: () -> Preview) {
        self.title = title
        self.isSelected = isSelected
        self.preview = preview()
    }

    var body: some View {
        VStack(spacing: 8) {
            preview
                .frame(width: 64, height: 64)
            Text(title)
                .font(.caption)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .frame(width: 76)
        .padding(8)
        .background(
            isSelected ? Color.accentColor.opacity(0.16) : Color.clear,
            in: RoundedRectangle(cornerRadius: 20)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
        }
    }
}

/// Native Lock is automatic on macOS 26: selecting a video from General
/// updates the Aerial transaction after a short debounce. This section is
/// deliberately not a separate settings tab; it exposes only the recovery
/// actions that must remain available while a transaction owns system state.
private struct NativeLockStatusSection: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let report = model.nativeLockSafetyReport
        let backend = NativeLockOperatingSystemPolicy.current.writeBackend
        Section {
            LabeledContent("Safety Status") {
                Label {
                    Text(localized(report.title))
                } icon: {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(
                            report.state == .active ? Color.green : Color.orange
                        )
                }
            }
            Text(localized(report.detail))
                .font(.callout)
                .foregroundStyle(.secondary)

            if backend?.isUserAerials == true,
               report.state != .recoveryRequired,
               report.state != .transactionPreserved {
                Text(
                    "Changing the selected video automatically updates the Lock Screen."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
            }

            if report.state != .transactionPreserved,
               NativeLockUpgradeGuard
                .requiresRestoreBeforeMajorOperatingSystemUpdate(
                    transactionPhase: model.nativeLockPhase
                ) {
                Label {
                    Text(
                        "Before installing a new macOS major version, restore Hikari from this screen. An unfinished Lock Screen change may not be recoverable after the update."
                    )
                    .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                .font(.callout)
                .padding(12)
                .background(
                    Color.orange.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
            }

            if model.isVerifyingAerialMapping {
                if let selected = model.selectedContent,
                   selected.id != model.nativeLockRecord?.request.sourceContentID,
                   !model.settings.cancelledNativeLockPreparationIDs.contains(selected.id) {
                    LabeledContent("Waiting for verification") {
                        Text(selected.title).lineLimit(1)
                    }
                }
                Text("Checking the Lock Screen change for about 30 seconds. The latest selection follows after verification.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if let title = model.nativeLockAppliedContentTitle,
               model.nativeLockPhase != .restored {
                LabeledContent {
                    Text(title).lineLimit(1)
                } label: {
                    Text(report.state == .transactionPreserved ? LocalizedStringKey("Saved video") : "Applied video")
                }
            }

            HStack {
                if backend == .systemCatalog, report.state != .transactionPreserved {
                    Button {
                        model.applySelectedVideoToNativeLock()
                    } label: {
                        if model.isNativeLockWorking {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("Apply Selected Video")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(report.state != .ready || model.isNativeLockWorking || model.isApplyingUpdate)
                }

                if model.canDiscardKnownNoopNativeLockPreflight {
                    Button("Clear Failed Preparation") {
                        model.discardKnownNoopNativeLockPreflight()
                    }
                    .disabled(model.isNativeLockWorking || model.isApplyingUpdate)
                } else if model.nativeLockPhase != nil,
                          model.nativeLockPhase != .restored {
                    Button("Restore Previous Wallpaper") {
                        model.restoreNativeLock()
                    }
                    .disabled(model.isNativeLockWorking || model.isApplyingUpdate || report.state == .transactionPreserved)
                }
            }
        } header: {
            Text("Lock Screen")
        } footer: {
            if backend != nil, report.state != .transactionPreserved,
               NativeLockUpgradeGuard.requiresRestoreBeforeMajorOperatingSystemUpdate(
                   transactionPhase: model.nativeLockPhase
               ) {
                Text(
                    "Hikari uses macOS's native Lock Screen path. Restore an unfinished transaction before updating the app or macOS."
                )
            }
        }
    }
}

private func localized(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

private struct AboutView: View {
    @ObservedObject var model: AppModel
    @State private var showingUpdateConfirmation = false

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            HikariIconPreview(image: model.appIconImage, size: 78)
            Text(model.appDisplayName).font(.title.weight(.semibold))
            Text("Version \(model.currentAppVersion)")
                .foregroundStyle(.secondary)
            Text("Native live wallpaper for macOS")
                .foregroundStyle(.secondary)
            Link(
                "GitHub Repository",
                destination: URL(string: "https://github.com/hodadako/hikari")!
            )
            Text("Released under the MIT License")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Text(
                "Release builds are ad-hoc signed. macOS may show a first-launch security warning, and these builds are not notarized."
            )
            .font(.caption)
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
            Divider()

            if let reason = model.updatePreparationBlockedReason {
                Label {
                    Text(reason)
                } icon: {
                    Image(systemName: "lock.shield")
                        .foregroundStyle(.orange)
                }
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            } else if model.updateRequiresNativeLockRestore {
                Text("Hikari will restore the previous wallpaper automatically before installing the update. If Restore fails, the update will stop.")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            updateControls
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .confirmationDialog(
            "Install Hikari update?",
            isPresented: $showingUpdateConfirmation,
            titleVisibility: .visible
        ) {
            Button("Update and Relaunch") { model.applyLatestUpdate() }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let release = model.latestRelease {
                Text(
                    String(
                        format: NSLocalizedString(
                            model.updateRequiresNativeLockRestore
                                ? "Hikari will download and verify %@, restore the previous wallpaper, then replace the app and relaunch. If Restore fails or is cancelled, the update will stop."
                                : "Hikari will download %@, replace the current app, and relaunch.",
                            comment: "App update confirmation message"
                        ),
                        release.displayVersion
                    )
                )
            }
        }
    }

    @ViewBuilder
    private var updateControls: some View {
        VStack(spacing: 8) {
            switch model.updateCheckState {
            case .checking:
                ProgressView("Checking for updates…")
            case .updateAvailable:
                if let release = model.latestRelease {
                    Text(
                        String(
                            format: NSLocalizedString(
                                "Version %@ is available.",
                                comment: "Available app update message"
                            ),
                            release.displayVersion
                        )
                    )
                    .foregroundStyle(.tint)
                    Button("Update and Relaunch") {
                        showingUpdateConfirmation = true
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.isApplyingUpdate || model.updatePreparationBlockedReason != nil)
                }
            case .upToDate:
                Text("Hikari is up to date").foregroundStyle(.secondary)
            case .failed:
                Text(model.updateErrorMessage ?? "Could not check for updates.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .idle:
                EmptyView()
            }

            Button(
                model.isApplyingUpdate ? "Preparing Update…" : "Check for Updates"
            ) {
                model.checkForUpdates()
            }
            .disabled(
                model.isApplyingUpdate || model.updateCheckState == .checking
            )
        }
    }
}
