import Foundation

public enum StarterWallpaper {
    private static let listed = ".midnight-window-listed"
    // Reuse the same managed paths if an upgrade stops before committing the index.
    private static let upgradeID = UUID(uuidString: "A98B7669-26C9-4102-922E-FFC811376633")!
    private static let pending = ".midnight-window-pending"

    /// Claim a fresh root with a small, durable installation record before copying
    /// the movie. An interrupted copy can resume without treating an empty user
    /// library as a new installation.
    @discardableResult
    public static func installIfNeeded(root: URL, resources: URL, title: String) throws -> Bool {
        let fm = FileManager.default
        let receipt = root.appendingPathComponent(listed)
        if fm.fileExists(atPath: receipt.path) { return false }
        if !fm.fileExists(atPath: root.path) {
            try claimNewLibrary(at: root)
        }
        let marker = root.appendingPathComponent(pending)
        let container = try SharedContainer(rootURL: root)
        let added: Bool
        if fm.fileExists(atPath: marker.path) {
            added = try resumeInstall(container, marker: marker, resources: resources, title: title)
            try Data().write(to: receipt, options: .atomic)
            try? fm.removeItem(at: marker)
        } else {
            added = try listInExistingLibrary(container, resources: resources, title: title)
            try Data().write(to: receipt, options: .atomic)
        }
        return added
    }

    private static func resumeInstall(
        _ container: SharedContainer, marker: URL, resources: URL, title: String
    ) throws -> Bool {
        let fm = FileManager.default
        let root = container.rootURL
        let token = try String(contentsOf: marker, encoding: .utf8)
        guard let id = UUID(uuidString: token) else { throw CocoaError(.fileReadCorruptFile) }
        let settings = SettingsStore(container: container).load()
        // A library saved by the user (including an empty one) takes precedence.
        guard !fm.fileExists(atPath: container.contentsURL.path),
              settings.selectedContentID == id, settings.desktopOnlyStarterID == id else {
            return try listInExistingLibrary(container, resources: resources, title: title, pendingID: id)
        }

        let staging = root.appendingPathComponent(".starter-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: staging) }
        let staged = try SharedContainer(rootURL: staging)
        let content = try installMedia(id: id, title: title, resources: resources, staging: staging, root: root)
        try ContentStore(container: staged).save([content])
        // Publish the index last, without overwriting any concurrent library save.
        do {
            try fm.moveItem(at: staged.contentsURL, to: container.contentsURL)
        } catch CocoaError.fileWriteFileExists {
            return try listInExistingLibrary(container, resources: resources, title: title, pendingID: id)
        }
        return true
    }

    /// Add the built-in movie as a normal library row. Existing settings own the selection.
    private static func listInExistingLibrary(
        _ container: SharedContainer, resources: URL, title: String, pendingID: UUID? = nil
    ) throws -> Bool {
        let fm = FileManager.default
        let store = ContentStore(container: container)
        let contents = try store.load()
        if let pendingID, contents.contains(where: { $0.id == pendingID }) { return false }
        let source = resources.appendingPathComponent("MidnightWindow.mp4")
        let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize
        guard let size, size > 0 else { throw CocoaError(.fileReadCorruptFile) }
        // Existing libraries may have a random ID, a localized title, or a user rename.
        if contents.contains(where: { item in
            item.fileSize == Int64(size) && fm.contentsEqual(atPath: source.path, andPath: container.mediaURL(for: item).path)
        }) {
            return false
        }
        guard !contents.contains(where: { $0.id == upgradeID }) else { throw CocoaError(.fileWriteFileExists) }
        let root = container.rootURL
        let staging = root.appendingPathComponent(".starter-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: staging) }
        _ = try SharedContainer(rootURL: staging)
        let content = try installMedia(id: upgradeID, title: title, resources: resources, staging: staging, root: root)
        // Re-read after copying so a completed concurrent import or rename is retained.
        var updated = try store.load()
        if !updated.contains(where: { $0.id == content.id }) {
            updated.append(content)
            try store.save(updated)
        }
        return true
    }

    private static func installMedia(
        id: UUID, title: String, resources: URL, staging: URL, root: URL
    ) throws -> LiveContent {
        let fm = FileManager.default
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
        return content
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
