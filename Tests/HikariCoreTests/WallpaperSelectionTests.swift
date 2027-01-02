import Foundation
import XCTest
import HikariCore

final class WallpaperSelectionTests: XCTestCase {
    private let fm = FileManager.default
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var directory: URL { root.appendingPathComponent(WallpaperSelection.directoryName) }

    override func setUpWithError() throws {
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try fm.removeItem(at: root)
    }

    func testDesktopHandoffRequiresWallpaperRatherThanOnlyScreenSaverOrDefault() throws {
        let provider = "com.hodadako.Hikari.NativeLocal.Wallpaper"
        let choice = ["Content": ["Choices": [["Provider": provider]]]]
        func selected(_ index: [String: Any]) throws -> Bool {
            let data = try PropertyListSerialization.data(fromPropertyList: index, format: .binary, options: 0)
            return WallpaperSelection.isDesktopSelected(in: data, provider: provider)
        }
        XCTAssertTrue(try selected(["AllSpacesAndDisplays": ["Linked": choice]]))
        XCTAssertTrue(try selected(["Spaces": ["space": ["Displays": ["screen": ["Desktop": choice]]]]]))
        XCTAssertFalse(try selected(["SystemDefault": ["Linked": choice], "Displays": ["screen": ["Idle": choice]]]))
        XCTAssertFalse(try selected(["AllSpacesAndDisplays": ["Desktop": ["Content": ["Choices": [["Provider": "other"]]]]]]))
        XCTAssertFalse(WallpaperSelection.isDesktopSelected(in: Data(), provider: provider))
    }

    func testSwitchPauseAndDisableKeepLibraryAndRemovePreviousLinks() throws {
        let source = root.appendingPathComponent("source.mov")
        let poster = root.appendingPathComponent("poster.jpg")
        try Data([1, 2]).write(to: source)
        try Data([3]).write(to: poster)
        let first = WallpaperSelection(id: UUID(), fileExtension: "mov", paused: false, fit: false)
        try first.publish(in: directory, media: source, thumbnail: poster)
        let url = try XCTUnwrap(first.video(in: directory))
        XCTAssertEqual(try Data(contentsOf: url), Data([1, 2]))
        let paused = WallpaperSelection(id: first.id, fileExtension: "mov", paused: true, fit: true)
        try paused.publish(in: directory, media: source, thumbnail: poster)
        XCTAssertEqual(WallpaperSelection.read(in: directory), paused)
        let second = WallpaperSelection(id: UUID(), fileExtension: "mp4", paused: false, fit: true)
        try second.publish(in: directory, media: source, thumbnail: nil)
        XCTAssertFalse(fm.fileExists(atPath: url.path))
        XCTAssertFalse(fm.fileExists(atPath: try XCTUnwrap(first.poster(in: directory)).path))
        let off = WallpaperSelection(id: nil, fileExtension: "", paused: true, fit: false)
        try off.publish(in: directory, media: nil, thumbnail: nil)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: directory.path), [WallpaperSelection.manifest])
        XCTAssertEqual(WallpaperSelection.read(in: directory), off)
        XCTAssertEqual(try Data(contentsOf: source), Data([1, 2]))
        XCTAssertEqual(try Data(contentsOf: poster), Data([3]))
    }

    func testWithdrawOnlyMatchingExportWithoutRemovingLibraryFiles() throws {
        let source = root.appendingPathComponent("source.mov")
        let poster = root.appendingPathComponent("source.jpg")
        try Data([1]).write(to: source)
        try Data([2]).write(to: poster)
        let id = UUID()
        let selected = WallpaperSelection(id: id, fileExtension: "mov", paused: false, fit: true)
        try selected.publish(in: directory, media: source, thumbnail: poster)

        XCTAssertNil(try WallpaperSelection.withdrawIfSelected(UUID(), in: directory))
        XCTAssertEqual(WallpaperSelection.read(in: directory), selected)

        XCTAssertNil(try WallpaperSelection.withdrawIfSelected(id, in: directory))
        XCTAssertEqual(WallpaperSelection.read(in: directory),
                       WallpaperSelection(id: nil, fileExtension: "", paused: true, fit: false))
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: directory.path), [WallpaperSelection.manifest])
        XCTAssertEqual(try Data(contentsOf: source), Data([1]))
        XCTAssertEqual(try Data(contentsOf: poster), Data([2]))
    }

    func testWithdrawalFailureLeavesExistingExportAndSourceIntact() throws {
        let source = root.appendingPathComponent("source.mov")
        try Data([1]).write(to: source)
        let id = UUID()
        let selected = WallpaperSelection(id: id, fileExtension: "mov", paused: false, fit: false)
        try selected.publish(in: directory, media: source, thumbnail: nil)

        let moved = root.appendingPathComponent("moved")
        try fm.moveItem(at: directory, to: moved)
        try fm.createSymbolicLink(at: directory, withDestinationURL: moved)

        XCTAssertThrowsError(try WallpaperSelection.withdrawIfSelected(id, in: directory))
        XCTAssertEqual(WallpaperSelection.read(in: moved), selected)
        XCTAssertEqual(try Data(contentsOf: source), Data([1]))
    }

    func testPublicationFailureIncludesOnlyThisWithdrawalDiagnostic() {
        let failure = NSError(domain: "WallpaperSelectionTests", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "publish failed"])
        let warning = NSError(domain: "WallpaperSelectionTests", code: 2,
                              userInfo: [NSLocalizedDescriptionKey: "cleanup failed"])
        let withdrawalFailure = NSError(domain: "WallpaperSelectionTests", code: 3,
                                        userInfo: [NSLocalizedDescriptionKey: "withdrawal failed"])

        XCTAssertEqual(WallpaperSelection.publicationFailureMessage(failure) { warning },
                       "publish failed\n\ncleanup failed")
        XCTAssertEqual(WallpaperSelection.publicationFailureMessage(failure) { nil }, "publish failed")
        XCTAssertEqual(WallpaperSelection.publicationFailureMessage(failure) { throw withdrawalFailure },
                       "publish failed\n\nwithdrawal failed")
    }

    func testFailedAndMalformedExportsDoNotReplaceSelection() throws {
        let source = root.appendingPathComponent("video.mp4")
        try Data([1]).write(to: source)
        let first = WallpaperSelection(id: UUID(), fileExtension: "mp4", paused: false, fit: false)
        try first.publish(in: directory, media: source, thumbnail: nil)
        let link = root.appendingPathComponent("alias")
        try fm.createSymbolicLink(at: link, withDestinationURL: source)
        let unrelated = directory.appendingPathComponent(UUID().uuidString + ".backup.mov")
        try Data([2]).write(to: unrelated)
        XCTAssertNil(try first.publish(in: directory, media: source, thumbnail: nil))
        XCTAssertEqual(try Data(contentsOf: unrelated), Data([2]))
        let next = WallpaperSelection(id: UUID(), fileExtension: "mov", paused: false, fit: true)
        XCTAssertThrowsError(try next.publish(in: directory, media: source, thumbnail: link))
        XCTAssertFalse(fm.fileExists(atPath: try XCTUnwrap(next.video(in: directory)).path))
        let invalid = WallpaperSelection(id: UUID(), fileExtension: "../mov", paused: false, fit: false)
        XCTAssertThrowsError(try invalid.publish(in: directory, media: source, thumbnail: nil))
        XCTAssertEqual(WallpaperSelection.read(in: directory), first)
        try JSONEncoder().encode(invalid).write(to: directory.appendingPathComponent(WallpaperSelection.manifest))
        XCTAssertNil(WallpaperSelection.read(in: directory))
    }
}
