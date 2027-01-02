import Foundation

/// Run only in a disposable CI home. The writer publishes a real managed
/// movie, the separately signed sandboxed reader checks only the export.
@main
enum SelectionSmoke {
    static func main() {
        do {
            try run()
        } catch {
            FileHandle.standardError.write(Data("Selection smoke failed: \(error as NSError)\n".utf8))
            exit(1)
        }
    }

    private static func run() throws {
        #if HIKARI_SYSTEM_WALLPAPER
        guard let directory = SelectionReader.directory else { throw CocoaError(.fileNoSuchFile) }
        let manifest = try Data(contentsOf: directory.appendingPathComponent(WallpaperSelection.manifest))
        guard try JSONDecoder().decode(WallpaperSelection.self, from: manifest) == SelectionReader.current(),
              let selected = SelectionReader.current(), selected.fit, !selected.paused,
              let movie = selected.video(in: directory), let image = selected.poster(in: directory),
              try Data(contentsOf: movie).count > 1_000_000, try Data(contentsOf: image).count > 1000 else {
            throw CocoaError(.fileReadUnknown)
        }
        guard let signal = selected.holdPlaybackSignal(in: directory),
              WallpaperSelection.isPresentingFrames(in: directory) else {
            throw CocoaError(.fileReadNoPermission)
        }
        try signal.close()
        guard !WallpaperSelection.isPresentingFrames(in: directory) else {
            throw CocoaError(.fileReadUnknown)
        }
        print("Sandboxed reader opened the movie and thumbnail and released its playback signal.")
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
