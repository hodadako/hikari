import Foundation

public enum StarterWallpaper {
    private static let pending = ".midnight-window-pending"

    /// Claim a fresh root with a small, durable installation record before copying
    /// the movie. An interrupted copy can resume without treating an empty user
    /// library as a new installation.
    @discardableResult
    public static func installIfNeeded(root: URL, resources: URL, title: String) throws -> Bool {
        let fm = FileManager.default
        if !fm.fileExists(atPath: root.path) {
            try claimNewLibrary(at: root)
        }
        let marker = root.appendingPathComponent(pending)
        guard fm.fileExists(atPath: marker.path) else { return false }
        let container = try SharedContainer(rootURL: root)
        let token = try String(contentsOf: marker, encoding: .utf8)
        guard let id = UUID(uuidString: token) else { throw CocoaError(.fileReadCorruptFile) }
        let settings = SettingsStore(container: container).load()
        let video = "Media/\(id.uuidString).mp4"
        let thumbnail = "Thumbnails/\(id.uuidString).jpg"
        // A library saved by the user (including an empty one) takes precedence.
        guard !fm.fileExists(atPath: container.contentsURL.path),
              settings.selectedContentID == id, settings.desktopOnlyStarterID == id else {
            try? fm.removeItem(at: marker)
            return false
        }

        let staging = root.appendingPathComponent(".starter-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: staging) }
        let staged = try SharedContainer(rootURL: staging)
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
        try ContentStore(container: staged).save([content])
        for path in [video, thumbnail] {
            let source = staging.appendingPathComponent(path)
            let target = root.appendingPathComponent(path)
            do {
                try fm.moveItem(at: source, to: target)
            } catch CocoaError.fileWriteFileExists {
                // A preceding attempt may have already moved this complete file.
                guard fm.contentsEqual(atPath: source.path, andPath: target.path) else {
                    throw CocoaError(.fileWriteFileExists)
                }
            }
        }
        // Publish the index last, without overwriting any concurrent library save.
        do {
            try fm.moveItem(at: staged.contentsURL, to: container.contentsURL)
        } catch CocoaError.fileWriteFileExists {
            return false
        }
        try? fm.removeItem(at: marker)
        return true
    }

    private static func claimNewLibrary(at root: URL) throws {
        let fm = FileManager.default
        let staging = root.deletingLastPathComponent().appendingPathComponent(
            ".Hikari-Starter-\(UUID().uuidString)", isDirectory: true
        )
        defer { try? fm.removeItem(at: staging) }
        let container = try SharedContainer(rootURL: staging)
        let id = UUID()
        var settings = HikariSettings(selectedContentID: id)
        settings.desktopOnlyStarterID = id
        try SettingsStore(container: container).save(settings)
        try Data(id.uuidString.utf8).write(to: staging.appendingPathComponent(pending))
        do {
            try fm.moveItem(at: staging, to: root)
        } catch CocoaError.fileWriteFileExists {
            return
        }
    }
}
