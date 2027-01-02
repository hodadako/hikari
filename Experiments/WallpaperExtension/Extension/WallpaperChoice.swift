// WallpaperExtensionKit wire shapes adapted from Phosphene (MIT).
// See ../LICENSE-Phosphene.md for attribution and terms.
import Foundation

struct PreviewWallpaper {
    #if HIKARI_SYSTEM_WALLPAPER
    static let identifier = "hikari-current"
    private var name: String { NSLocalizedString("Current Hikari Video", comment: "System wallpaper choice") }
    var poster: URL { SelectionReader.poster(fallback: thumbnail) }
    #else
    static let identifier = "midnight-window"
    private var name: String { "Midnight Window" }
    var poster: URL { thumbnail }
    #endif

    let video: URL
    let thumbnail: URL

    init?(bundle: Bundle = .main) {
        #if HIKARI_SYSTEM_WALLPAPER
        let directory: String? = nil
        #else
        let directory: String? = "Wallpapers"
        #endif
        guard let video = bundle.url(forResource: "MidnightWindow", withExtension: "mp4", subdirectory: directory),
              let thumbnail = bundle.url(forResource: "MidnightWindow", withExtension: "jpg", subdirectory: directory) else {
            return nil
        }
        self.video = video
        self.thumbnail = thumbnail
    }

    func settingsModel(provider: String) throws -> AnyObject {
        let id = Self.identifier
        #if HIKARI_SYSTEM_WALLPAPER
        // The system can build its own preview from the descriptor's file.
        // Resolve the movie and grid thumbnail from a single committed selection.
        let selection = SelectionReader.current()
        let exported = SelectionReader.directory.flatMap { selection?.video(in: $0) }
        let movie = exported.flatMap { FileManager.default.isReadableFile(atPath: $0.path) ? $0 : nil } ?? video
        let image = Thumbnail.image(url: SelectionReader.poster(for: selection, fallback: thumbnail))
        #else
        let movie = video
        let image = Thumbnail.image(url: poster)
        #endif
        let choiceID = ChoiceID(id: id, descriptor: .init(
            provider: provider, identifier: id, files: [movie], configuration: Data(id.utf8)
        ))
        let choice = Choice(
            id: choiceID, provider: provider, identifier: id, name: name,
            localizedDescription: "Hikari", thumbnail: image, isDownloaded: true, options: []
        )
        let item = Item(id: choiceID, localizedName: choice.name, thumbnail: image, choice: choice)
        let model = ViewModel(groups: [Group(
            id: .init(id: "hikari"), items: [item], localizedName: "Hikari",
            sortID: .init(id: "com.apple.wallpaper.aerials")
        )])
        return try SettingsArchive.systemObject(for: .init(desktop: model, screenSaver: model))
    }
}

private struct SettingsModels: Encodable {
    let desktop: ViewModel
    let screenSaver: ViewModel
}

private struct ViewModel: Encodable {
    let groups: [Group]
    let refreshPolicy = RefreshPolicy.default
    let isModificationDisabled = false
}

private struct Group: Encodable {
    let id: GroupID
    let items: [Item]
    let localizedName: String
    let sortID: GroupID
    let disposability = Disposability.none
    let sortOrder = 0
    let shouldHideItemLabels = false
}

private struct GroupID: Encodable { let id: String }

private struct Item: Encodable {
    let id: ChoiceID
    let localizedName: String
    let thumbnail: Thumbnail
    let choice: Choice
    let contentBadge = ContentBadge.video
    let showInTopLevel = true
    let sortOrder = 0
    let disposability = Disposability.none
}

private struct ChoiceID: Encodable {
    let id: String
    let descriptor: Descriptor
}

private struct Descriptor: Encodable {
    let provider: String
    let identifier: String
    let files: [URL]
    let configuration: Data
}

private struct Choice: Encodable {
    let id: ChoiceID
    let provider: String
    let identifier: String
    let name: String
    let localizedDescription: String
    let thumbnail: Thumbnail
    let isDownloaded: Bool
    let options: [String]
}

private enum Disposability: Encodable { case none }
private enum ContentBadge: Encodable { case video }
private enum RefreshPolicy: Encodable { case `default` }
private enum Thumbnail: Encodable { case image(url: URL) }

@objc(HikariWallpaperPreviewSettingsArchive)
private final class SettingsArchive: NSObject, NSSecureCoding {
    static let supportsSecureCoding = true
    private let values: SettingsModels

    private init(values: SettingsModels) {
        self.values = values
    }

    required init?(coder: NSCoder) { nil }

    func encode(with coder: NSCoder) {
        guard let archiver = coder as? NSKeyedArchiver else { return }
        do {
            try archiver.encodeEncodable(values, forKey: "WallpaperSettingsViewModels")
        } catch {
            archiver.failWithError(error)
        }
    }

    static func systemObject(for values: SettingsModels) throws -> AnyObject {
        guard let systemClass = NSClassFromString("WallpaperSettingsViewModelsXPC") else {
            throw PreviewError.incompatibleHost
        }
        let archive = try NSKeyedArchiver.archivedData(
            withRootObject: SettingsArchive(values: values), requiringSecureCoding: false
        )
        // Both ends of this class remapping are local. Incoming XPC archives
        // are decoded by the host protocol's secure class allowlist instead.
        let reader = try NSKeyedUnarchiver(forReadingFrom: archive)
        reader.requiresSecureCoding = false
        reader.decodingFailurePolicy = .setErrorAndReturn
        reader.setClass(systemClass, forClassName: "HikariWallpaperPreviewSettingsArchive")
        defer { reader.finishDecoding() }
        guard let value = reader.decodeObject(forKey: NSKeyedArchiveRootObjectKey) else {
            throw reader.error ?? PreviewError.incompatibleHost
        }
        return value as AnyObject
    }
}
