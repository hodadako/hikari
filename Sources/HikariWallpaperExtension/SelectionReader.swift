import Foundation
import Darwin

/// NSHomeDirectory() points inside the sandbox. The read-only entitlement
/// covers just this export folder, not Hikari's library or preferences.
enum SelectionReader {
    static let directory: URL? = {
        var record = passwd()
        var result: UnsafeMutablePointer<passwd>?
        var bytes = [CChar](repeating: 0, count: 16384)
        return bytes.withUnsafeMutableBufferPointer { buffer -> URL? in
            guard getpwuid_r(getuid(), &record, buffer.baseAddress!, buffer.count, &result) == 0,
                  result != nil, let home = record.pw_dir else { return nil }
            return URL(fileURLWithPath: String(cString: home), isDirectory: true)
                .appendingPathComponent("Library/Application Support/Hikari")
                .appendingPathComponent(WallpaperSelection.directoryName)
        }
    }()

    static func current() -> WallpaperSelection? {
        directory.flatMap { WallpaperSelection.read(in: $0) }
    }

    static func poster(fallback: URL) -> URL {
        poster(for: current(), fallback: fallback)
    }

    static func poster(for selection: WallpaperSelection?, fallback: URL) -> URL {
        guard let directory, let url = selection?.poster(in: directory),
              FileManager.default.isReadableFile(atPath: url.path) else { return fallback }
        return url
    }
}
