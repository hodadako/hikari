import ExtensionFoundation
import Foundation
import OSLog
import QuartzCore
import Security

private let logger = Logger(subsystem: "com.hodadako.Hikari.WallpaperPreview", category: "WallpaperExtension")

@main
struct HikariWallpaperPreviewExtension: AppExtension {
    var configuration: some AppExtensionConfiguration { WallpaperConfiguration() }
}

private struct WallpaperConfiguration: AppExtensionConfiguration {
    func accept(connection: NSXPCConnection) -> Bool {
        guard WallpaperRuntime.framework != nil, isAppleHost(connection) else {
            logger.error("Rejected unsupported or untrusted wallpaper host")
            return false
        }
        guard let wallpaper = PreviewWallpaper(), let provider = Bundle.main.bundleIdentifier else {
            logger.error("Bundled preview media or extension identifier is missing")
            return false
        }
        let handler = WallpaperHandler(wallpaper: wallpaper, provider: provider)
        connection.exportedInterface = makeInterface()
        connection.exportedObject = handler
        connection.resume()
        logger.notice("Accepted Apple wallpaper host")
        return true
    }

    private func isAppleHost(_ connection: NSXPCConnection) -> Bool {
        guard connection.responds(to: #selector(getter: NSXPCConnection.auditToken)) else { return false }
        var token = connection.auditToken
        let auditData = withUnsafeBytes(of: &token) { Data($0) }
        var code: SecCode?
        var requirement: SecRequirement?
        guard SecCodeCopyGuestWithAttributes(nil, [kSecGuestAttributeAudit: auditData] as CFDictionary, [], &code) == errSecSuccess,
              let code,
              SecRequirementCreateWithString("anchor apple" as CFString, [], &requirement) == errSecSuccess,
              let requirement else { return false }
        return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
    }

    private func makeInterface() -> NSXPCInterface {
        let interface = NSXPCInterface(with: WallpaperExtensionXPCProtocol.self)
        let methods: [(String, [String], [String])] = [
            ("acquireWithId:request:reply:", ["WallpaperIDXPC", "WallpaperCreationRequestXPC"], ["WallpaperRemoteContextXPC"]),
            ("updateWithId:request:reply:", ["WallpaperIDXPC", "WallpaperUpdateRequestXPC"], []),
            ("invalidateWithId:reply:", ["WallpaperIDXPC"], []),
            ("snapshotWithId:reply:", ["WallpaperIDXPC"], ["WallpaperSnapshotXPC"]),
            ("provideSettingsViewModelsWithContentTypes:reply:", ["WallpaperContentTypeSetXPC"], ["WallpaperSettingsViewModelsXPC"]),
            ("addChoiceRequestWithChoiceRequest:onBehalfOfProcess:reply:", ["WallpaperExtensionChoiceRequestXPC", "AuditTokenXPC"], ["WallpaperChoiceRequestAdditionResultXPC"]),
            ("removeChoiceRequestWithChoiceRequest:reply:", ["WallpaperExtensionChoiceRequestXPC"], []),
            ("selectedChoicesDidChangeFor:reply:", ["WallpaperChoiceIDsXPC"], []),
            ("invokeContextMenuActionWithMenuItemID:groupItemID:reply:", ["WallpaperChoiceIDXPC", "WallpaperChoiceIDXPC"], []),
            ("isChoiceDownloadedWith:reply:", ["WallpaperChoiceIDXPC"], []),
            ("downloadWithChoiceID:reply:", ["WallpaperChoiceIDXPC"], []),
            ("pauseDownloadFor:reply:", ["WallpaperChoiceIDXPC"], []),
            ("cancelDownloadFor:reply:", ["WallpaperChoiceIDXPC"], []),
            ("resumeDownloadFor:reply:", ["WallpaperChoiceIDXPC"], []),
            ("removeDownloadFor:reply:", ["WallpaperChoiceIDXPC"], []),
            ("migrateSelectedChoiceFor:reply:", ["WallpaperChoiceIDXPC"], ["WallpaperChoiceIDXPC"]),
            ("migrateFrom:to:reply:", ["WallpaperMigrationVersionXPC", "WallpaperMigrationVersionXPC"], []),
            ("skipShuffledContentWithId:reply:", ["WallpaperIDXPC"], []),
            ("canSkipShuffledContentWithId:reply:", ["WallpaperIDXPC"], []),
            ("handleDebugRequestFor:reply:", ["WallpaperDebugRequestXPC"], ["WallpaperDebugResponseXPC"]),
            ("handleNotificationWithNamed:reply:", ["NSString"], [])
        ]
        for (name, inputs, outputs) in methods {
            let selector = NSSelectorFromString(name)
            for (argumentIndex, type) in inputs.enumerated() {
                allow(type, for: selector, at: argumentIndex, isReply: false, on: interface)
            }
            for (argumentIndex, type) in outputs.enumerated() {
                allow(type, for: selector, at: argumentIndex, isReply: true, on: interface)
            }
        }
        return interface
    }

    private func allow(_ name: String, for selector: Selector, at argumentIndex: Int, isReply: Bool, on interface: NSXPCInterface) {
        guard let type = NSClassFromString(name), let classes = NSSet(object: type) as? Set<AnyHashable> else { return }
        interface.setClasses(classes, for: selector, argumentIndex: argumentIndex, ofReply: isReply)
    }
}

@MainActor
private enum ActivePreviews {
    static var surfaces: [UUID: PreviewSurface] = [:]
}

private final class WallpaperHandler: NSObject, WallpaperExtensionXPCProtocol {
    private let wallpaper: PreviewWallpaper
    private let provider: String

    init(wallpaper: PreviewWallpaper, provider: String) {
        self.wallpaper = wallpaper
        self.provider = provider
    }

    func provideSettingsViewModels(withContentTypes types: Any?, reply: @escaping (Any?, Error?) -> Void) {
        do {
            reply(try wallpaper.settingsModel(provider: provider), nil)
            logger.notice("Returned Hikari wallpaper choice")
        } catch {
            logger.error("Could not encode wallpaper choice: \(error.localizedDescription, privacy: .public)")
            reply(nil, nil)
        }
    }

    func acquire(withId id: Any?, request: Any?, reply: @escaping (Any?, Error?) -> Void) {
        let destination = WallpaperRuntime.property("destination", in: request)
        guard let id = WallpaperRuntime.surfaceID(id),
              let size = WallpaperRuntime.property("size", in: destination) as? CGSize,
              size.width.isFinite, size.height.isFinite,
              (1...32_768).contains(size.width), (1...32_768).contains(size.height) else {
            logger.error("Rejected wallpaper acquisition with unreadable ID or display geometry")
            reply(nil, PreviewError.invalidRequest)
            return
        }
        let display = WallpaperRuntime.property("directDisplayID", in: destination) as? UInt32
        let isPreview = WallpaperRuntime.property("isPreview", in: request) as? Bool ?? false
        Task { @MainActor in
            // Created surfaces live across connections until WallpaperAgent
            // invalidates their IDs. Bound the pilot's maximum resource usage.
            if let existing = ActivePreviews.surfaces[id],
               let response = WallpaperRuntime.contextResponse(id: existing.context.contextId) {
                reply(response, nil)
                return
            }
            guard ActivePreviews.surfaces.count < 8,
                  let surface = PreviewSurface(wallpaper: wallpaper, size: size, displayID: display, isPreview: isPreview),
                  let response = WallpaperRuntime.contextResponse(id: surface.context.contextId) else {
                logger.error("Could not create a wallpaper render surface")
                reply(nil, PreviewError.incompatibleHost)
                return
            }
            ActivePreviews.surfaces[id] = surface
            surface.setActive(true)
            CATransaction.flush()
            logger.notice("Created wallpaper surface, preview=\(isPreview)")
            reply(response, nil)
        }
    }

    func update(withId id: Any?, request: Any?, reply: @escaping (Error?) -> Void) {
        guard let id = WallpaperRuntime.surfaceID(id) else { reply(PreviewError.invalidRequest); return }
        let activity = WallpaperRuntime.property("activityState", in: request).map { String(describing: $0) }
        Task { @MainActor in
            if let activity { ActivePreviews.surfaces[id]?.setActive(activity == "active") }
            reply(nil)
        }
    }

    func invalidate(withId id: Any?, reply: @escaping (Error?) -> Void) {
        guard let id = WallpaperRuntime.surfaceID(id) else { reply(PreviewError.invalidRequest); return }
        Task { @MainActor in
            ActivePreviews.surfaces.removeValue(forKey: id)?.setActive(false)
            reply(nil)
        }
    }

    func snapshot(withId id: Any?, reply: @escaping (Any?, Error?) -> Void) {
        guard let id = WallpaperRuntime.surfaceID(id) else { reply(nil, PreviewError.invalidRequest); return }
        Task { @MainActor in
            // Use the poster already adopted by this surface, not a fresh
            // manifest read that may refer to a different movie.
            guard let thumbnail = ActivePreviews.surfaces[id]?.snapshotThumbnail
                    ?? WallpaperRuntime.thumbnail(at: wallpaper.thumbnail),
                  let snapshot = WallpaperRuntime.snapshotResponse(image: thumbnail) else {
                reply(nil, PreviewError.incompatibleHost)
                return
            }
            reply(snapshot, nil)
        }
    }

    // The preview has a single bundled movie. It doesn't manage user files,
    // network downloads, shuffling, migrations, or menu actions.
    func addChoiceRequest(withChoiceRequest request: Any?, onBehalfOfProcess process: Any?, reply: @escaping (Any?, Error?) -> Void) { reply(nil, nil) }
    func removeChoiceRequest(withChoiceRequest request: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func selectedChoicesDidChange(for id: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func invokeContextMenuAction(withMenuItemID menuItemID: Any?, groupItemID: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func isChoiceDownloaded(with choiceID: Any?, reply: @escaping (Bool, Error?) -> Void) { reply(true, nil) }
    func download(withChoiceID choiceID: Any?, reply: @escaping (Error?) -> Void) -> Any? { reply(nil); return nil }
    func pauseDownload(for choiceID: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func cancelDownload(for choiceID: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func resumeDownload(for choiceID: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func removeDownload(for choiceID: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func migrateSelectedChoice(for id: Any?, reply: @escaping (Any?, Error?) -> Void) { reply(nil, nil) }
    func migrate(from: Any?, to: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func skipShuffledContent(withId id: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    func canSkipShuffledContent(withId id: Any?, reply: @escaping (Bool, Error?) -> Void) { reply(false, nil) }
    func handleDebugRequest(for request: Any?, reply: @escaping (Any?, Error?) -> Void) { reply(nil, nil) }
    func handleNotification(withNamed name: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
}
