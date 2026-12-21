import QuartzCore

@MainActor
final class PreviewSurface {
    private static weak var sharedPlayback: WallpaperPlayback?
    let context: CAContext
    private let display: WallpaperDisplay
    private let playback: WallpaperPlayback
    var snapshotThumbnail: CGImage? { display.poster }

    init?(wallpaper: PreviewWallpaper, size: CGSize, displayID: UInt32?, isPreview: Bool) {
        let context = displayID.map { CAContext.remoteContext(options: ["displayId": $0]) }
            ?? CAContext.remoteContext()
        guard let context, context.contextId != 0 else { return nil }
        self.context = context
        display = WallpaperDisplay(isPreview: isPreview)
        display.layer.frame = CGRect(origin: .zero, size: size)
        context.layer = display.layer
        #if HIKARI_SYSTEM_WALLPAPER
        playback = Self.sharedPlayback ?? WallpaperPlayback(
            directory: SelectionReader.directory, fallback: wallpaper.thumbnail
        )
        #else
        playback = Self.sharedPlayback ?? WallpaperPlayback(video: wallpaper.video, thumbnail: wallpaper.thumbnail)
        #endif
        Self.sharedPlayback = playback
    }

    func setActive(_ active: Bool) {
        playback.setActive(active, display: display)
    }
}
