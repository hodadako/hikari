import Foundation

/// Run only in a disposable CI home. The writer publishes a real managed
/// movie, the separately signed sandboxed reader checks only the export.
@main
enum SelectionSmoke {
    static func main() throws {
        #if HIKARI_SYSTEM_WALLPAPER
        guard let directory = SelectionReader.directory,
              let selected = SelectionReader.current(), selected.fit, !selected.paused,
              let movie = selected.video(in: directory), let image = selected.poster(in: directory),
              try Data(contentsOf: movie).count > 1_000_000, try Data(contentsOf: image).count > 1000 else {
            throw CocoaError(.fileReadUnknown)
        }
        print("Sandboxed reader opened the selected movie and thumbnail.")
        #else
        let directory = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Hikari/WallpaperExtension")
        guard ProcessInfo.processInfo.environment["GITHUB_ACTIONS"] == "true",
              !FileManager.default.fileExists(atPath: directory.path) else {
            throw CocoaError(.fileWriteFileExists)
        }
        let selection = WallpaperSelection(id: UUID(), fileExtension: "mp4", paused: false, fit: true)
        try selection.publish(in: directory, media: URL(fileURLWithPath: "Resources/Wallpapers/MidnightWindow.mp4"),
                              thumbnail: URL(fileURLWithPath: "Resources/Wallpapers/MidnightWindow.jpg"))
        #endif
    }
}
