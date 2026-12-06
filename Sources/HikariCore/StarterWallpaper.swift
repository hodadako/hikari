import Foundation

/// Install a complete, ordinary library before SharedContainer creates the live root.
public enum StarterWallpaper {
    @discardableResult
    public static func installIfNeeded(
        root: URL, resources: URL, title: String
    ) throws -> Bool {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: root.path) else { return false }

        // Stage on the same filesystem so an interruption cannot publish half a
        // library. moveItem refuses to replace an existing destination.
        let staging = root.deletingLastPathComponent().appendingPathComponent(
            ".Hikari-Starter-\(UUID().uuidString)", isDirectory: true
        )
        defer { try? fm.removeItem(at: staging) }
        let container = try SharedContainer(rootURL: staging)
        let id = UUID()
        let video = "Media/\(id.uuidString).mp4"
        let thumbnail = "Thumbnails/\(id.uuidString).jpg"
        func copy(_ name: String, to path: String) throws -> Int64 {
            let source = resources.appendingPathComponent(name)
            let info = try source.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            guard info.isRegularFile == true, let size = info.fileSize, size > 0 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            try fm.copyItem(at: source, to: staging.appendingPathComponent(path))
            return Int64(size)
        }
        let size = try copy("MidnightWindow.mp4", to: video)
        _ = try copy("MidnightWindow.jpg", to: thumbnail)
        let content = LiveContent(
            id: id, title: title, relativePath: video, fileSize: size, duration: 16,
            width: 3840, height: 2160, codec: "hvc1", thumbnailRelativePath: thumbnail
        )
        try ContentStore(container: container).save([content])
        var settings = HikariSettings(selectedContentID: id)
        settings.desktopOnlyStarterID = id
        try SettingsStore(container: container).save(settings)
        do {
            try fm.moveItem(at: staging, to: root)
        } catch CocoaError.fileWriteFileExists {
            return false
        }
        return true
    }
}
