import AVFoundation
import Foundation
import IOSurface
import QuartzCore

/// Run with a disposable directory, without registering a system wallpaper.
/// --play additionally exercises the local decoder and IOSurface delivery.
@main
@MainActor
enum PlaybackSmoke {
    struct Failure: Error { let reason: String }

    static func wait(for condition: String, until predicate: () -> Bool) async throws {
        for _ in 0..<250 {
            if predicate() { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        throw Failure(reason: condition)
    }

    static func main() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let base = URL(fileURLWithPath: "Resources/Wallpapers")
        let video = base.appendingPathComponent("MidnightWindow.mp4")
        let fallback = base.appendingPathComponent("MidnightWindow.jpg")
        let other = base.appendingPathComponent("ChristmasWindow.jpg")
        let id = UUID()
        let portrait = WallpaperSelection(id: id, fileExtension: "mov", paused: true, fit: true)
        let movie = portrait.video(in: root)!
        try fm.copyItem(at: other, to: portrait.poster(in: root)!)

        let upright = try await WallpaperPlayback.makeItem(for: video)
        guard upright.videoComposition == nil else { throw Failure(reason: "Unexpected upright composition") }
        let source = try await upright.asset.loadTracks(withMediaType: .video).first!
        let size = try await source.load(.naturalSize)
        let composition = AVMutableComposition()
        let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
        let range = CMTimeRange(start: .zero, duration: CMTime(seconds: 2, preferredTimescale: 600))
        try track.insertTimeRange(range, of: source, at: .zero)
        track.preferredTransform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: size.height, ty: 0)
        let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough)!
        try await export.export(to: movie, as: .mov)
        let rotated = try await WallpaperPlayback.makeItem(for: movie)
        guard rotated.videoComposition?.renderSize == CGSize(width: size.height, height: size.width) else {
            throw Failure(reason: "The portrait track transform was lost")
        }

        func publish(_ value: WallpaperSelection) throws {
            try JSONEncoder().encode(value).write(
                to: root.appendingPathComponent(WallpaperSelection.manifest), options: .atomic
            )
        }

        let player = AVPlayer()
        func isPresenting() -> Bool { WallpaperSelection.isPresentingFrames(in: root) }
        let playback = WallpaperPlayback(directory: root, fallback: fallback, player: player)
        let preview = WallpaperDisplay(isPreview: true)
        let first = WallpaperDisplay(isPreview: false)
        let second = WallpaperDisplay(isPreview: false)
        playback.setActive(true, display: preview)
        let initial = preview.poster
        try publish(portrait)
        try await wait(for: "Poster change in an open preview") {
            preview.poster != nil && preview.poster !== initial && preview.layer.contentsGravity == .resizeAspect
        }
        let still = preview.poster
        playback.setActive(true, display: first)
        playback.setActive(true, display: second)
        guard !isPresenting(), player.currentItem == nil, first.poster === still, second.poster === still else {
            throw Failure(reason: "A paused selection should show the same still without starting a decoder")
        }

        if CommandLine.arguments.contains("--play") {
            let playing = WallpaperSelection(id: id, fileExtension: "mov", paused: false, fit: false)
            try publish(playing)
            try await wait(for: "Shared portrait IOSurface on both live displays") {
                guard let frame = first.layer.contents as? IOSurface else { return false }
                return isPresenting() && frame.width == Int(size.height) && frame.height == Int(size.width)
                    && frame === second.layer.contents as? IOSurface
                    && first.layer.contentsGravity == .resizeAspectFill
            }
            guard let item = player.currentItem, (preview.layer.contents as AnyObject?) === still else {
                throw Failure(reason: "The preview must stay on its poster")
            }
            // Both writes run before the main queue can process either event.
            try publish(portrait)
            try publish(playing)
            guard !isPresenting() else { throw Failure(reason: "New manifest inherited a stale signal") }
            try await wait(for: "Reacquire signal after coalesced pause and resume") {
                isPresenting() && player.currentItem === item
            }
            try await wait(for: "Approach end of short movie") { item.currentTime().seconds > 1.5 }
            try await wait(for: "Loop without replacing the current item") {
                player.currentItem === item && item.currentTime().seconds < 1 && player.rate > 0
            }
            try publish(portrait)
            try await wait(for: "Pause and fit without reloading") {
                !isPresenting() && player.rate == 0 && player.currentItem === item && second.layer.contentsGravity == .resizeAspect
            }
            playback.setActive(false, display: first)
            try publish(WallpaperSelection(id: id, fileExtension: "mov", paused: false, fit: true))
            try await wait(for: "Resume the remaining display") { isPresenting() && player.currentItem === item && player.rate > 0 }
            let replacement = WallpaperSelection(id: UUID(), fileExtension: "mp4", paused: false, fit: false)
            try fm.copyItem(at: video, to: replacement.video(in: root)!)
            try publish(replacement)
            guard !isPresenting() else { throw Failure(reason: "Stale playback after selection change") }
            try await wait(for: "Replace playing portrait with upright movie") {
                guard let frame = second.layer.contents as? IOSurface else { return false }
                return isPresenting() && frame.width == Int(size.width) && frame.height == Int(size.height)
                    && player.currentItem !== item && second.poster !== still && first.poster === still
            }
            try await wait(for: "Advance before display sleep") { player.currentTime().seconds > 0.6 }
            let beforeSleep = player.currentTime().seconds
            playback.setActive(false, display: second)
            guard !isPresenting(), player.currentItem == nil else { throw Failure(reason: "Preview kept a decoder alive") }
            playback.setActive(true, display: first)
            try await wait(for: "Reactivated display") {
                isPresenting() && first.layer.contents is IOSurface && first.poster === second.poster
            }
            guard player.currentTime().seconds >= beforeSleep - 0.05 else {
                throw Failure(reason: "Playback restarted after display sleep")
            }
            print("Verified shared decoded frames, pause, resume, replacement and decoder release.")
        }
        let lastPoster = first.poster
        try publish(WallpaperSelection(id: nil, fileExtension: "", paused: true, fit: true))
        try await wait(for: "Withdrawal stops playback and restores the fallback") {
            first.poster !== lastPoster && first.poster === preview.poster && player.currentItem == nil
                && first.layer.contentsGravity == .resizeAspect
        }
        let relocated = root.appendingPathExtension("old")
        try fm.moveItem(at: root, to: relocated)
        defer { try? fm.removeItem(at: relocated) }
        try await wait(for: "Dropped directory clears old state") { first.layer.contentsGravity == .resizeAspectFill }
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        try publish(portrait)
        try await wait(for: "Observe a recreated directory") { first.layer.contentsGravity == .resizeAspect }
        playback.setActive(false, display: preview)
        playback.setActive(false, display: first)
        playback.setActive(false, display: second)
        print("Verified orientation, atomic selection changes, preview and withdrawal.")
    }
}
