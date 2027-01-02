import Foundation
import Darwin

/// One opt-in selection shared with the sandboxed wallpaper provider.
/// No library index, original paths, titles or transaction files cross this boundary.
public struct WallpaperSelection: Codable, Equatable, Sendable {
    public let id: UUID?
    public let fileExtension: String
    public let paused: Bool
    public let fit: Bool

    public init(id: UUID?, fileExtension: String, paused: Bool, fit: Bool) {
        self.id = id
        self.fileExtension = fileExtension
        self.paused = paused
        self.fit = fit
    }

    public static let directoryName = "WallpaperExtension"
    public static let manifest = "selection.json"

    private var valid: Bool {
        if id == nil { return fileExtension.isEmpty }
        return (1...16).contains(fileExtension.count)
            && fileExtension.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) }
    }

    public func video(in directory: URL) -> URL? {
        guard valid, let id else { return nil }
        return directory.appendingPathComponent(id.uuidString + "." + fileExtension)
    }

    public func poster(in directory: URL) -> URL? {
        id.map { directory.appendingPathComponent($0.uuidString + "-poster.jpg") }
    }

    public static func read(in directory: URL) -> Self? {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(manifest)),
              let value = try? JSONDecoder().decode(Self.self, from: data), value.valid else { return nil }
        return value
    }

    // The read-only provider holds a shared lock while presenting frames.
    // Atomic replacement isolates the next selection, and process exit releases
    // the lock even if WallpaperAgent kills the provider without invalidation.
    func holdPlaybackSignal(in directory: URL) -> FileHandle? {
        guard id != nil, !paused else { return nil }
        let fd = open(directory.appendingPathComponent(Self.manifest).path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW)
        guard fd >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        guard flock(fd, LOCK_SH | LOCK_NB) == 0,
              let data = try? handle.read(upToCount: 4096),
              (try? JSONDecoder().decode(Self.self, from: data)) == self else { return nil }
        return handle
    }

    public static func isPresentingFrames(in directory: URL) -> Bool {
        let fd = open(directory.appendingPathComponent(manifest).path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        return flock(fd, LOCK_EX | LOCK_NB) == -1 && errno == EWOULDBLOCK
    }

    #if !HIKARI_SYSTEM_WALLPAPER
    public static func isDesktopSelected(in index: Data, provider: String) -> Bool {
        guard let root = try? PropertyListSerialization.propertyList(
            from: index, format: nil
        ) as? [String: Any] else { return false }

        // Ignore Idle-only selections and the inactive SystemDefault template.
        func containsDesktop(_ node: [String: Any]) -> Bool {
            for key in ["Linked", "Desktop"] {
                guard let entry = node[key] as? [String: Any],
                      let content = entry["Content"] as? [String: Any],
                      let choices = content["Choices"] as? [[String: Any]] else { continue }
                if choices.contains(where: { $0["Provider"] as? String == provider }) { return true }
            }
            return node.values.compactMap { $0 as? [String: Any] }.contains(where: containsDesktop)
        }

        return ["AllSpacesAndDisplays", "Displays", "Spaces"].contains { key in
            guard let node = root[key] as? [String: Any] else { return false }
            return containsDesktop(node)
        }
    }

    /// Keep the publish failure and report only diagnostics from this withdrawal.
    public static func publicationFailureMessage(_ failure: Error, withdraw: () throws -> Error?) -> String {
        let followUp: Error?
        do {
            followUp = try withdraw()
        } catch {
            followUp = error
        }
        return [failure.localizedDescription, followUp?.localizedDescription]
            .compactMap { $0 }.joined(separator: "\n\n")
    }

    /// Withdraw before a library deletion so a failed manifest write leaves the
    /// library item intact, rather than leaving a deleted movie exported.
    @discardableResult
    public static func withdrawIfSelected(_ id: UUID, in directory: URL) throws -> Error? {
        let data: Data
        do {
            data = try Data(contentsOf: directory.appendingPathComponent(manifest))
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
        // The provider also ignores malformed manifests. Read failures other
        // than a missing export must not silently authorize deletion.
        guard let selection = try? JSONDecoder().decode(Self.self, from: data),
              selection.valid, selection.id == id else { return nil }
        return try Self(id: nil, fileExtension: "", paused: true, fit: false)
            .publish(in: directory, media: nil, thumbnail: nil)
    }

    /// Managed videos are immutable. Link first, then atomically publish the selection.
    /// A link also lets an already-open player finish reading across a selection change.
    /// Throws only before commit. A returned error means stale links need a cleanup retry.
    @discardableResult
    public func publish(in directory: URL, media: URL?, thumbnail: URL?) throws -> Error? {
        let fm = FileManager.default
        guard valid, (id == nil) == (media == nil) else { throw CocoaError(.fileWriteInvalidFileName) }
        try fm.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let directoryInfo = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard directoryInfo.isDirectory == true, directoryInfo.isSymbolicLink != true else {
            throw CocoaError(.fileWriteNoPermission)
        }
        var created = [URL]()
        func link(_ source: URL, _ destination: URL) throws {
            let info = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard info.isRegularFile == true, info.isSymbolicLink != true else {
                throw CocoaError(.fileReadInvalidFileName)
            }
            if fm.fileExists(atPath: destination.path) {
                let existing = try destination.resourceValues(forKeys: [.fileResourceIdentifierKey, .isSymbolicLinkKey])
                let expected = try source.resourceValues(forKeys: [.fileResourceIdentifierKey])
                guard existing.isSymbolicLink != true,
                      let identifier = existing.fileResourceIdentifier,
                      identifier.isEqual(expected.fileResourceIdentifier) else {
                    throw CocoaError(.fileWriteFileExists)
                }
                return
            }
            try fm.linkItem(at: source, to: destination)
            created.append(destination)
        }
        do {
            if let media, let video = video(in: directory) { try link(media, video) }
            if let thumbnail, let poster = poster(in: directory), fm.fileExists(atPath: thumbnail.path) {
                try link(thumbnail, poster)
            }
            if Self.read(in: directory) != self {
                try JSONEncoder().encode(self).write(to: directory.appendingPathComponent(Self.manifest), options: .atomic)
            }
        } catch {
            for url in created { try? fm.removeItem(at: url) }
            throw error
        }
        let keep = [video(in: directory), poster(in: directory)].compactMap { $0?.lastPathComponent }
        let names: [String]
        do {
            names = try fm.contentsOfDirectory(atPath: directory.path)
        } catch { return error }
        var cleanupError: Error?
        for name in names where !keep.contains(name) {
            guard let uuid = UUID(uuidString: String(name.prefix(36))) else { continue }
            let url = directory.appendingPathComponent(name)
            let old = Self(id: uuid, fileExtension: url.pathExtension, paused: false, fit: false)
            guard name == old.video(in: directory)?.lastPathComponent ||
                  name == old.poster(in: directory)?.lastPathComponent else { continue }
            do {
                let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard info.isRegularFile == true, info.isSymbolicLink != true else { continue }
                try fm.removeItem(at: url)
            } catch { cleanupError = error }
        }
        return cleanupError
    }
    #endif
}
