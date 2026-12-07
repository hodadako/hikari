import AppKit
import ImageIO
import HikariCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel
    let onShowSettings: () -> Void
    let onShowUpdates: () -> Void
    @State private var showingImporter = false

    private var wantsPlayback: Bool {
        model.settings.playbackPreference == .playing && model.selectedContent != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            currentContentHeader
                .padding(8)
            Divider()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)

            if model.hasUpdateAvailable, let release = model.latestRelease {
                Button(action: onShowUpdates) {
                    Label(
                        String(
                            format: NSLocalizedString(
                                "Version %@ is available.", comment: "Menu update available"
                            ),
                            release.displayVersion
                        ),
                        systemImage: "arrow.down.circle"
                    )
                }
                .foregroundStyle(.tint)
                .modifier(MenuRowHover())
            }

            Button {
                model.togglePlayback()
            } label: {
                Label(
                    localized(
                        wantsPlayback ? "Pause Wallpaper" : "Play Wallpaper"
                    ),
                    systemImage: wantsPlayback ? "pause" : "play"
                )
            }
            .modifier(MenuRowHover())
            .disabled(model.selectedContent == nil)
            .keyboardShortcut(.space, modifiers: [])

            Menu {
                ForEach(model.contents) { content in
                    Button {
                        model.select(content)
                    } label: {
                        if content.id == model.selectedContent?.id {
                            Label(content.title, systemImage: "checkmark")
                        } else if model.isFavorite(content) {
                            Label(content.title, systemImage: "star.fill")
                        } else {
                            Text(content.title)
                        }
                    }
                }
                if !model.contents.isEmpty {
                    Divider()
                }
                StarterWallpaperButton(model: model)
                Button("Import Video…") {
                    chooseVideo()
                }
            } label: {
                Label("Change Content", systemImage: "photo.on.rectangle.angled")
            }
            .modifier(MenuRowHover())

            Button {
                showSettings()
            } label: {
                Label("Settings…", systemImage: "gearshape")
            }
            .modifier(MenuRowHover())

            Divider()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            Button {
                model.shutdown()
                NSApplication.shared.terminate(nil)
            } label: {
                Label("Quit \(model.appDisplayName)", systemImage: "power")
            }
            .modifier(MenuRowHover())
            .keyboardShortcut("q")
        }
        .buttonStyle(.plain)
        .labelStyle(MenuRowLabelStyle())
        .padding(8)
        .frame(width: 300)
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
    private var currentContentHeader: some View {
        if let content = model.selectedContent {
            HStack(spacing: 12) {
                ThumbnailView(url: model.thumbnailURL(for: content))
                    .frame(width: 72, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(content.title)
                        .font(.headline)
                        .lineLimit(1)
                    Text(model.isPlaying ? localized("Playing") : pauseStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            HStack(spacing: 12) {
                Image(systemName: "film")
                    .foregroundStyle(.secondary)
                    .frame(width: 72, height: 44)
                    .background(
                        Color.primary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text("No video yet")
                        .font(.headline)
                    Text("Import a video to begin")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var pauseStatus: String {
        if model.pauseReasons.contains(.user) { return localized("Paused") }
        if model.pauseReasons.contains(.battery) {
            return localized("Paused on battery")
        }
        if model.pauseReasons.contains(.screenSaver) {
            return localized("Screen saver active")
        }
        if model.pauseReasons.contains(.screenLock) {
            return localized("Screen locked")
        }
        if model.pauseReasons.contains(.sleep) {
            return localized("Display asleep")
        }
        return localized("Ready")
    }

    private func chooseVideo() {
        guard let url = VideoPicker.chooseVideo(
            startingAt: model.videoPickerDirectoryURL,
            message: localized("Choose a video for your Hikari wallpaper.")
        ) else {
            return
        }
        Task {
            await model.importVideo(from: url)
        }
    }

    private func showSettings() {
        onShowSettings()
    }

    private func localized(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }
}

struct StarterWallpaperButton: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Button {
            Task { await model.chooseStarterWallpaper() }
        } label: {
            Label("Use Midnight Window", systemImage: "cloud.rain")
        }
        .disabled(model.isImporting)
    }
}

/// Keeps every popover row's icon in one 16 pt column and gives the row a
/// full-width hit area, so labels start on the same line.
private struct MenuRowLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon
                .foregroundStyle(.secondary)
                .frame(width: 16)
            configuration.title
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// A static surface step under the pointer. It is applied before
/// `.disabled` so a disabled row does not highlight.
private struct MenuRowHover: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(
                Color.primary.opacity(isHovered && isEnabled ? 0.08 : 0),
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
            .onHover { isHovered = $0 }
    }
}

struct ThumbnailView: View {
    let url: URL?
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Color.black
            if let image {
                Image(nsImage: image)
                    .resizable()
                    // Library thumbnails must show the whole video frame.
                    // A portrait frame therefore uses the full thumbnail
                    // height with letterboxing at the sides instead of
                    // escaping its row or cropping its top and bottom.
                    .scaledToFit()
            } else {
                Color.secondary.opacity(0.12)
                Image(systemName: "film")
                    .foregroundStyle(.secondary)
            }
        }
        // The caller supplies the thumbnail's fixed size. Apply that proposed
        // size before clipping: clipping the image at its intrinsic size first
        // lets portrait thumbnails paint outside the enclosing settings row.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .compositingGroup()
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .accessibilityLabel("Current video thumbnail")
        .task(id: url) {
            image = nil
            guard let url else { return }

            // `NSImage(contentsOf:)` eagerly decodes every stored thumbnail
            // while SwiftUI constructs the initial library. Yielding first
            // lets the settings window draw, then ImageIO decodes only the
            // pixels this 72 x 44 pt view can display.
            await Task.yield()
            guard !Task.isCancelled else { return }
            image = ThumbnailImageCache.image(for: url)
        }
    }
}

@MainActor
private enum ThumbnailImageCache {
    private static let images = NSCache<NSURL, NSImage>()
    // The visible library thumbnail is 72 x 44 pt. Retain 2x source pixels
    // for Retina rendering without decoding the 1280 x 720 preview files.
    private static let maximumPixelSize = 160

    static func image(for url: URL) -> NSImage? {
        let key = url as NSURL
        if let cached = images.object(forKey: key) {
            return cached
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(
            source,
            0,
            options as CFDictionary
        ) else {
            return nil
        }
        let image = NSImage(cgImage: cgImage, size: .zero)
        images.setObject(image, forKey: key)
        return image
    }
}
