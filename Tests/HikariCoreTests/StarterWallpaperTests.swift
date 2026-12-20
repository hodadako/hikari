import AVFoundation
import HikariCore
import ImageIO
import XCTest

final class StarterWallpaperTests: XCTestCase {
    private let fm = FileManager.default
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var root: URL { directory.appendingPathComponent("Hikari") }
    private var resources: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Wallpapers")
    }

    override func tearDownWithError() throws {
        if fm.fileExists(atPath: directory.path) { try fm.removeItem(at: directory) }
    }

    private func install(_ source: URL? = nil) throws -> Bool {
        try StarterWallpaper.installIfNeeded(root: root, resources: source ?? resources, title: "Midnight Window")
    }

    private func installBoth(_ month: Int, source: URL? = nil) throws {
        let date = try XCTUnwrap(Calendar(identifier: .gregorian).date(from:
            DateComponents(year: 2026, month: month, day: 15)))
        try StarterWallpaper.installBundled(
            root: root, resources: source ?? resources, midnightTitle: "Rain",
            christmasTitle: "Snow", date: date
        )
    }

    func testChristmasMediaMatchesLibraryMetadata() async throws {
        try installBoth(12)
        let c = try SharedContainer(rootURL: root)
        let item = try XCTUnwrap(try ContentStore(container: c).load().first)
        let asset = AVURLAsset(url: c.mediaURL(for: item))
        let duration = try await asset.load(.duration)
        let videos = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        let video = try XCTUnwrap(videos.first)
        let size = try await video.load(.naturalSize)
        let fps = try await video.load(.nominalFrameRate)
        let formats = try await video.load(.formatDescriptions)
        XCTAssertTrue(audio.isEmpty)
        XCTAssertEqual(duration.seconds, item.duration)
        XCTAssertEqual(size, CGSize(width: item.width, height: item.height))
        XCTAssertEqual(fps, 30)
        XCTAssertEqual(CMFormatDescriptionGetMediaSubType(try XCTUnwrap(formats.first)), kCMVideoCodecType_HEVC)
        let thumbnail = try XCTUnwrap(c.thumbnailURL(for: item))
        let image = try XCTUnwrap(CGImageSourceCreateWithURL(thumbnail as CFURL, nil))
        XCTAssertNotNil(CGImageSourceCreateImageAtIndex(image, 0, nil))
    }

    func testDecemberDefaultsToSnowOnlyOnDesktop() throws {
        try installBoth(12)
        let c = try SharedContainer(rootURL: root)
        let store = ContentStore(container: c)
        let items = try store.load()
        XCTAssertEqual(items.map(\.title), ["Snow", "Rain"])
        let snow = try XCTUnwrap(items.first)
        XCTAssertEqual(snow.codec, "hvc1")
        let settings = SettingsStore(container: c).load()
        XCTAssertEqual(settings.selectedContentID, snow.id)
        XCTAssertFalse(settings.permitsAutomaticLockSelection)
        try installBoth(1)
        XCTAssertEqual(SettingsStore(container: c).load(), settings)
        XCTAssertEqual(try store.load(), items)
    }

    func testJanuaryDefaultsToRainAndRespectsSnowDeletionInDecember() throws {
        try installBoth(1)
        let c = try SharedContainer(rootURL: root)
        let store = ContentStore(container: c)
        let items = try store.load()
        XCTAssertEqual(items.map(\.title), ["Rain", "Snow"])
        XCTAssertEqual(SettingsStore(container: c).load().selectedContentID, items.first?.id)
        try store.save(Array(items.prefix(1)))
        try installBoth(12)
        XCTAssertEqual(try store.load().map(\.title), ["Rain"])
    }

    func testUpgradePreservesPauseAndDoesNotRestoreDeletedRain() throws {
        XCTAssertTrue(try install())
        let c = try SharedContainer(rootURL: root)
        let settings = HikariSettings(selectedContentID: nil, playbackPreference: .paused)
        try SettingsStore(container: c).save(settings)
        try ContentStore(container: c).save([])
        try installBoth(12)
        try installBoth(12)
        XCTAssertEqual(try ContentStore(container: c).load().map(\.title), ["Snow"])
        XCTAssertEqual(SettingsStore(container: c).load(), settings)
    }

    func testInterruptedDecemberInstallResumesAcrossNewYear() throws {
        XCTAssertThrowsError(try installBoth(12, source: directory.appendingPathComponent("missing")))
        try installBoth(1)
        let c = try SharedContainer(rootURL: root)
        let items = try ContentStore(container: c).load()
        XCTAssertEqual(items.map(\.title), ["Snow", "Rain"])
        XCTAssertEqual(SettingsStore(container: c).load().selectedContentID, items.first?.id)
    }

    func testFreshInstallSelectsPlayableOfflineVideoAndThumbnail() async throws {
        XCTAssertTrue(try install())
        let c = try SharedContainer(rootURL: root)
        let items = try ContentStore(container: c).load()
        XCTAssertEqual(items.count, 1)
        let item = try XCTUnwrap(items.first)
        var settings = SettingsStore(container: c).load()
        XCTAssertEqual(settings.selectedContentID, item.id)
        XCTAssertEqual(settings.playbackPreference, .playing)
        XCTAssertFalse(settings.permitsAutomaticLockSelection)
        let url = c.mediaURL(for: item)
        XCTAssertEqual(Int64(try Data(contentsOf: url).count), item.fileSize)
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let playable = try await asset.load(.isPlayable)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let size = try await track.load(.naturalSize)
        let fps = try await track.load(.nominalFrameRate)
        let formats = try await track.load(.formatDescriptions)
        XCTAssertTrue(playable)
        XCTAssertEqual(duration.seconds, item.duration)
        XCTAssertEqual(size, CGSize(width: item.width, height: item.height))
        XCTAssertEqual(fps, 30)
        XCTAssertEqual(CMFormatDescriptionGetMediaSubType(try XCTUnwrap(formats.first)), kCMVideoCodecType_HEVC)
        let thumbnail = try XCTUnwrap(c.thumbnailURL(for: item))
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(thumbnail as CFURL, nil))
        XCTAssertNotNil(CGImageSourceCreateImageAtIndex(source, 0, nil))

        settings.selectForPlayback(UUID())
        XCTAssertTrue(settings.permitsAutomaticLockSelection)
        settings.selectedContentID = item.id // Automatic fallback after deleting another selection
        XCTAssertFalse(settings.permitsAutomaticLockSelection)
        settings.selectForPlayback(item.id)
        try SettingsStore(container: c).save(settings)
        XCTAssertTrue(SettingsStore(container: c).load().permitsAutomaticLockSelection)
    }

    func testRelaunchPreservesSelectionAndPauseAndDeletionIsPermanent() throws {
        XCTAssertTrue(try install())
        let c = try SharedContainer(rootURL: root)
        let contents = ContentStore(container: c)
        let library = try contents.load()
        let store = SettingsStore(container: c)
        let settings = HikariSettings(selectedContentID: UUID(), playbackPreference: .paused)
        try store.save(settings)
        XCTAssertFalse(try install())
        XCTAssertEqual(store.load(), settings)
        XCTAssertEqual(try contents.load(), library)
        let item = try XCTUnwrap(library.first)
        _ = try contents.delete(item, from: library)
        XCTAssertFalse(try install())
        XCTAssertEqual(try contents.load(), [])
        XCTAssertFalse(fm.fileExists(atPath: c.mediaURL(for: item).path))
        XCTAssertTrue(fm.fileExists(atPath: resources.appendingPathComponent("MidnightWindow.mp4").path))
    }

    func testExistingLibraryListsStarterWithoutChangingSelectionOrPlayback() throws {
        let c = try SharedContainer(rootURL: root)
        let store = ContentStore(container: c)
        let other = LiveContent(title: "Old", relativePath: "Media/user.mp4", fileSize: 1,
                                duration: 2, width: 320, height: 180, codec: nil, thumbnailRelativePath: nil)
        try store.save([other])
        try SettingsStore(container: c).save(HikariSettings(selectedContentID: other.id, playbackPreference: .paused))
        let before = try Data(contentsOf: c.settingsURL)
        XCTAssertTrue(try install())
        let items = try store.load()
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.first?.id, other.id)
        let added = try XCTUnwrap(items.last)
        XCTAssertEqual(added.title, "Midnight Window")
        XCTAssertTrue(fm.fileExists(atPath: try XCTUnwrap(c.thumbnailURL(for: added)).path))
        XCTAssertEqual(try Data(contentsOf: c.settingsURL), before)
        XCTAssertFalse(try install())
        _ = try store.delete(added, from: items)
        XCTAssertFalse(try install())
        XCTAssertEqual(try store.load().map(\.id), [other.id])
    }

    func testPreviousVersionRenamedStarterIsRecognizedByFileContents() throws {
        let c = try SharedContainer(rootURL: root)
        let previous = c.mediaDirectoryURL.appendingPathComponent("user.mp4")
        try fm.copyItem(at: resources.appendingPathComponent("MidnightWindow.mp4"), to: previous)
        let size = try previous.resourceValues(forKeys: [.fileSizeKey]).fileSize!
        let other = LiveContent(title: "My rainy night", relativePath: "Media/user.mp4", fileSize: Int64(size),
                                duration: 16, width: 3840, height: 2160, codec: nil, thumbnailRelativePath: nil)
        let store = ContentStore(container: c)
        try store.save([other])
        XCTAssertFalse(try install())
        XCTAssertEqual(try store.load().map(\.id), [other.id])
        XCTAssertEqual(try store.load().first?.title, "My rainy night")
    }

    func testCorruptStorageIsUntouched() throws {
        let c = try SharedContainer(rootURL: root)
        let damaged = Data("partial".utf8)
        try damaged.write(to: c.contentsURL)
        XCTAssertThrowsError(try install())
        XCTAssertEqual(try Data(contentsOf: c.contentsURL), damaged)
        XCTAssertFalse(fm.fileExists(atPath: c.settingsURL.path))
        XCTAssertTrue(try fm.contentsOfDirectory(atPath: c.mediaDirectoryURL.path).isEmpty)
    }

    func testMissingThumbnailCanRetryAfterAppSavesSettings() throws {
        let broken = directory.appendingPathComponent("incomplete")
        try fm.createDirectory(at: broken, withIntermediateDirectories: true)
        try Data([1]).write(to: broken.appendingPathComponent("MidnightWindow.mp4"))
        XCTAssertThrowsError(try install(broken))
        let container = try SharedContainer(rootURL: root)
        XCTAssertFalse(fm.fileExists(atPath: container.contentsURL.path))
        XCTAssertTrue(try fm.contentsOfDirectory(atPath: container.mediaDirectoryURL.path).isEmpty)
        let store = SettingsStore(container: container)
        var settings = store.load()
        settings.pauseOnBattery = true
        try store.save(settings)
        // Simulate interruption after publishing the video but before the index.
        let id = try XCTUnwrap(settings.selectedContentID)
        try fm.copyItem(at: resources.appendingPathComponent("MidnightWindow.mp4"),
                        to: container.mediaDirectoryURL.appendingPathComponent(id.uuidString + ".mp4"))
        XCTAssertTrue(try install())
        XCTAssertEqual(store.load(), settings)
        XCTAssertEqual(try ContentStore(container: container).load().first?.id, id)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: container.mediaDirectoryURL.path).count, 1)
    }

    func testUserLibraryCreatedDuringFailedInstallTakesPrecedence() throws {
        XCTAssertThrowsError(try install(directory))
        let container = try SharedContainer(rootURL: root)
        let content = LiveContent(title: "User", relativePath: "Media/user.mp4", fileSize: 1,
                                  duration: 2, width: 320, height: 180, codec: nil, thumbnailRelativePath: nil)
        let store = ContentStore(container: container)
        try store.save([content])
        let original = try XCTUnwrap(store.load().first)
        let settings = HikariSettings(selectedContentID: content.id, playbackPreference: .paused)
        try SettingsStore(container: container).save(settings)
        let marker = root.appendingPathComponent(".midnight-window-pending")
        XCTAssertThrowsError(try install(directory))
        XCTAssertTrue(fm.fileExists(atPath: marker.path))
        XCTAssertTrue(try install())
        let items = try store.load()
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.first, original)
        XCTAssertEqual(items.last?.title, "Midnight Window")
        XCTAssertEqual(SettingsStore(container: container).load(), settings)
        XCTAssertFalse(fm.fileExists(atPath: marker.path))
        XCTAssertFalse(try install())
        XCTAssertEqual(try store.load(), items)
    }

    func testResumingAfterIndexPublicationHonorsSubsequentDeletion() throws {
        XCTAssertTrue(try install())
        let container = try SharedContainer(rootURL: root)
        let store = ContentStore(container: container)
        let items = try store.load()
        let starter = try XCTUnwrap(items.first)
        // Recreate an interruption after publishing the index and before saving the receipt.
        let marker = root.appendingPathComponent(".midnight-window-pending")
        try Data(starter.id.uuidString.utf8).write(to: marker)
        try fm.removeItem(at: root.appendingPathComponent(".midnight-window-listed"))

        XCTAssertFalse(try install(directory))
        XCTAssertEqual(try store.load(), items)
        XCTAssertFalse(fm.fileExists(atPath: marker.path))
        _ = try store.delete(starter, from: items)
        XCTAssertFalse(try install())
        XCTAssertTrue(try store.load().isEmpty)
    }
}
