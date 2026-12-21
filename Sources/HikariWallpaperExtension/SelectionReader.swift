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

/// The host commits selection.json by atomic replacement. Watch its directory
/// so the next commit is visible even though the manifest inode has changed.
@MainActor
final class SelectionMonitor {
    private let directory: URL
    private let changed: @MainActor () -> Void
    private var source: DispatchSourceFileSystemObject?
    private var retry: Timer?

    init(directory: URL, changed: @escaping @MainActor () -> Void) {
        self.directory = directory
        self.changed = changed
        start()
    }

    private func start() {
        let fd = open(directory.path, O_EVTONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else {
            // The picker can open before the first export. Never watch the
            // parent directory, which is outside the extension's sandbox.
            let timer = Timer(fire: Date(timeIntervalSinceNow: 1), interval: 0, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.start()
                    self?.changed()
                }
            }
            timer.tolerance = 0.15
            RunLoop.main.add(timer, forMode: .common)
            retry = timer
            return
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd, eventMask: [.write, .delete, .rename, .revoke], queue: .main
        )
        source.setCancelHandler { close(fd) }
        source.setRegistrationHandler { [weak self] in
            // Cover a commit between the initial read and registration.
            self?.changed()
        }
        source.setEventHandler { [weak self] in
            guard let self, let current = self.source else { return }
            if !current.data.intersection([.delete, .rename, .revoke]).isEmpty {
                current.cancel()
                self.source = nil
                self.start()
            }
            self.changed()
        }
        self.source = source
        source.activate()
    }

    deinit {
        source?.cancel()
        retry?.invalidate()
    }
}
