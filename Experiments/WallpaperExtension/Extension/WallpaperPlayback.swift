import AVFoundation
import CoreVideo
import OSLog
import QuartzCore

/// Each system context owns its layer and the poster it last adopted.
@MainActor
final class WallpaperDisplay {
    let layer = CALayer()
    let isPreview: Bool
    private(set) var poster: CGImage?

    init(isPreview: Bool) {
        self.isPreview = isPreview
        layer.backgroundColor = CGColor(gray: 0, alpha: 1)
    }

    func showPoster(_ image: CGImage?) {
        poster = image
        layer.contents = image
    }
}

/// The provider exports one movie. Decode it once and fan each IOSurface out
/// to all active displays, even during a desktop / lock screen handoff.
@MainActor
final class WallpaperPlayback {
    private let player: AVPlayer
    private var output: AVPlayerItemVideoOutput?
    private var preparation: Task<Void, Never>?
    private var endObserver: NSObjectProtocol?
    private var tick: Timer?
    private var resumeTime: CMTime?
    private var presentedFrames = 0
    private var displays = [ObjectIdentifier: WallpaperDisplay]()
    private var movie: URL?
    private var poster: CGImage?
    private var paused = false
    private var gravity: CALayerContentsGravity = .resizeAspectFill
    #if HIKARI_SYSTEM_WALLPAPER
    private let directory: URL?
    private let fallback: URL
    private var selection: WallpaperSelection?
    private var monitor: SelectionMonitor?
    private var playbackSignal: FileHandle?
    private var lastFrameTime: CFTimeInterval = 0
    private var nextSignalAttempt: CFTimeInterval = 0

    init(directory: URL?, fallback: URL, player: AVPlayer = AVPlayer()) {
        self.directory = directory
        self.fallback = fallback
        self.player = player
        poster = WallpaperRuntime.thumbnail(at: fallback)
    }
    #else
    init(video: URL, thumbnail: URL) {
        player = AVPlayer()
        movie = video
        poster = WallpaperRuntime.thumbnail(at: thumbnail)
    }
    #endif

    func setActive(_ active: Bool, display: WallpaperDisplay) {
        let key = ObjectIdentifier(display)
        if active {
            #if HIKARI_SYSTEM_WALLPAPER
            if monitor == nil, let directory {
                monitor = SelectionMonitor(directory: directory) { [weak self] in
                    self?.refreshSelection()
                }
            }
            refreshSelection()
            #endif
            guard displays[key] == nil else { return }
            displays[key] = display
            display.layer.contentsGravity = gravity
            display.showPoster(poster)
        } else {
            guard displays.removeValue(forKey: key) != nil else { return }
            // An inactive context must not keep a full-resolution frame alive.
            display.layer.contents = display.poster
            #if HIKARI_SYSTEM_WALLPAPER
            if displays.isEmpty { monitor = nil }
            #endif
        }
        reconcile()
    }

    #if HIKARI_SYSTEM_WALLPAPER
    private func signalIsCurrent(_ signal: FileHandle) -> Bool {
        guard let directory else { return false }
        let manifest = directory.appendingPathComponent(WallpaperSelection.manifest)
        var held = stat()
        var current = stat()
        return fstat(signal.fileDescriptor, &held) == 0 && lstat(manifest.path, &current) == 0
            && held.st_dev == current.st_dev && held.st_ino == current.st_ino
    }

    private func refreshSelection() {
        let next = directory.flatMap(WallpaperSelection.read(in:))
        // A rapid pause/resume can replace the manifest twice before the
        // directory event arrives, leaving equal values on a different inode.
        if next == selection {
            guard let signal = playbackSignal, !signalIsCurrent(signal) else { return }
        }
        playbackSignal = nil
        nextSignalAttempt = 0
        guard next != selection else { return }
        let changed = next?.id != selection?.id || next?.fileExtension != selection?.fileExtension
        selection = next
        paused = next?.paused ?? true
        gravity = next?.fit == true ? .resizeAspect : .resizeAspectFill
        if changed {
            unload()
            resumeTime = nil
            movie = directory.flatMap { next?.video(in: $0) }
            let thumbnail = directory.flatMap { next?.poster(in: $0) }
            poster = thumbnail.flatMap(WallpaperRuntime.thumbnail(at:)) ?? WallpaperRuntime.thumbnail(at: fallback)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for display in displays.values {
            display.layer.contentsGravity = gravity
            if changed { display.showPoster(poster) }
        }
        CATransaction.commit()
        reconcile()
    }
    #endif

    private func reconcile() {
        guard displays.values.contains(where: { !$0.isPreview }), let movie else {
            if let item = player.currentItem {
                let time = item.currentTime()
                if time.isNumeric && time > .zero && time < item.duration {
                    resumeTime = time
                }
            }
            unload()
            return
        }
        if paused {
            stopPlayback()
        } else if output == nil {
            if preparation == nil { prepare(movie) }
        } else if tick == nil {
            player.play()
            let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.showFrame() }
            }
            timer.tolerance = 0.002
            RunLoop.main.add(timer, forMode: .common)
            tick = timer
        }
    }

    /// AVPlayerItemVideoOutput returns encoded pixels without applying the
    /// track transform. Leave upright movies on the direct decoder path.
    static func makeItem(for url: URL) async throws -> AVPlayerItem {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw PreviewError.missingMovie
        }
        let item = AVPlayerItem(asset: asset)
        if try await track.load(.preferredTransform) != .identity {
            item.videoComposition = try await AVVideoComposition.videoComposition(withPropertiesOf: asset)
        }
        return item
    }

    private func prepare(_ url: URL) {
        preparation = Task { [weak self] in
            do {
                let item = try await Self.makeItem(for: url)
                guard !Task.isCancelled, let self else { return }
                self.preparation = nil
                self.install(item)
                self.reconcile()
            } catch {
                guard !Task.isCancelled else { return }
                self?.preparation = nil
                Logger(subsystem: "com.hodadako.Hikari.WallpaperPreview", category: "Playback")
                    .error("Could not prepare wallpaper video. Keeping the poster visible.")
            }
        }
    }

    private func install(_ item: AVPlayerItem) {
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: String]()
        ])
        item.add(output)
        self.output = output
        player.isMuted = true
        player.actionAtItemEnd = .pause
        player.replaceCurrentItem(with: item)
        if let resumeTime {
            self.resumeTime = nil
            item.seek(to: resumeTime, toleranceBefore: .zero, toleranceAfter: .zero, completionHandler: nil)
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self, weak item] _ in
            Task { @MainActor in
                guard let self, let item, self.player.currentItem === item else { return }
                let finished = await item.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
                if finished, self.tick != nil, self.player.currentItem === item { self.player.play() }
            }
        }
    }

    private func stopPlayback() {
        #if HIKARI_SYSTEM_WALLPAPER
        playbackSignal = nil
        nextSignalAttempt = 0
        #endif
        tick?.invalidate()
        tick = nil
        player.pause()
    }

    private func unload() {
        preparation?.cancel()
        preparation = nil
        stopPlayback()
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        output = nil
        player.replaceCurrentItem(with: nil)
    }

    private func showFrame() {
        guard let output else { return }
        let now = CACurrentMediaTime()
        #if HIKARI_SYSTEM_WALLPAPER
        if now - lastFrameTime > 3 { playbackSignal = nil }
        #endif
        let time = output.itemTime(forHostTime: now)
        guard output.hasNewPixelBuffer(forItemTime: time),
              let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil),
              let surface = CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue() else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for display in displays.values where !display.isPreview {
            display.layer.contents = surface
        }
        CATransaction.commit()
        #if HIKARI_SYSTEM_WALLPAPER
        lastFrameTime = now
        if playbackSignal == nil, now >= nextSignalAttempt, let directory {
            playbackSignal = selection?.holdPlaybackSignal(in: directory)
            nextSignalAttempt = now + 1
        }
        #endif
        if presentedFrames < 30 {
            presentedFrames += 1
            if presentedFrames == 30 {
                Logger(subsystem: "com.hodadako.Hikari.WallpaperPreview", category: "Playback")
                    .notice("Presented 30 decoded video frames")
            }
        }
    }

    deinit {
        preparation?.cancel()
        tick?.invalidate()
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        player.pause()
    }
}
