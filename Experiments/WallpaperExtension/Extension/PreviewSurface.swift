import AVFoundation
import CoreGraphics
import CoreVideo
import OSLog
import QuartzCore

@MainActor
final class PreviewSurface {
    let context: CAContext
    private let layer: CALayer
    private let player: AVPlayer
    private var output: AVPlayerItemVideoOutput?
    private var endObserver: NSObjectProtocol?
    private var tick: Timer?
    private var playing = false
    private var presentedFrames = 0
    private let isPreview: Bool
    private var requestedActive = false
    private var paused = false
    private(set) var snapshotThumbnail: CGImage?
    #if HIKARI_SYSTEM_WALLPAPER
    private var selection: WallpaperSelection?
    private var monitor: Timer?
    private var fallback: URL?
    #endif

    init?(wallpaper: PreviewWallpaper, size: CGSize, displayID: UInt32?, isPreview: Bool) {
        let context = displayID.map { CAContext.remoteContext(options: ["displayId": $0]) }
            ?? CAContext.remoteContext()
        guard let context, context.contextId != 0 else { return nil }
        self.context = context
        self.isPreview = isPreview

        let layer = CALayer()
        layer.frame = CGRect(origin: .zero, size: size)
        layer.contentsGravity = .resizeAspectFill
        let thumbnail = WallpaperRuntime.thumbnail(at: wallpaper.thumbnail)
        layer.contents = thumbnail
        snapshotThumbnail = thumbnail
        layer.backgroundColor = CGColor(gray: 0, alpha: 1)
        context.layer = layer
        CATransaction.flush()
        self.layer = layer

        self.player = AVPlayer()
        player.isMuted = true
        player.actionAtItemEnd = .pause
        #if HIKARI_SYSTEM_WALLPAPER
        fallback = wallpaper.thumbnail
        refreshSelection()
        #else
        replaceMovie(wallpaper.video)
        #endif
        setActive(true)
    }

    private func replaceMovie(_ url: URL?) {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        output = nil
        player.replaceCurrentItem(with: nil)
        guard let url, !isPreview else { return }
        let item = AVPlayerItem(url: url)
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: String]()
        ])
        item.add(output)
        self.output = output
        player.replaceCurrentItem(with: item)
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.rewind() }
        }
    }

    #if HIKARI_SYSTEM_WALLPAPER
    private func refreshSelection() {
        let next = SelectionReader.current()
        guard next != selection else { return }
        let changed = next?.id != selection?.id || next?.fileExtension != selection?.fileExtension
        paused = next?.paused ?? true
        selection = next
        layer.contentsGravity = next?.fit == true ? .resizeAspect : .resizeAspectFill
        if changed {
            stopPlayback()
            if let fallback {
                let poster = SelectionReader.poster(for: next, fallback: fallback)
                snapshotThumbnail = WallpaperRuntime.thumbnail(at: poster) ?? WallpaperRuntime.thumbnail(at: fallback)
                layer.contents = snapshotThumbnail
            }
            let movie = SelectionReader.directory.flatMap { next?.video(in: $0) }
            replaceMovie(movie)
        }
        reconcile()
    }
    #endif

    func setActive(_ active: Bool) {
        requestedActive = active
        #if HIKARI_SYSTEM_WALLPAPER
        if active {
            refreshSelection()
            if monitor == nil && !isPreview {
                let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.refreshSelection() }
                }
                timer.tolerance = 0.15
                RunLoop.main.add(timer, forMode: .common)
                monitor = timer
            }
        } else {
            monitor?.invalidate()
            monitor = nil
        }
        #endif
        reconcile()
    }

    private func stopPlayback() {
        tick?.invalidate()
        tick = nil
        player.pause()
        playing = false
    }

    private func reconcile() {
        let shouldPlay = requestedActive && !isPreview && !paused && output != nil
        guard shouldPlay != playing else { return }
        playing = shouldPlay
        if shouldPlay {
            player.play()
            let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.showFrame() }
            }
            timer.tolerance = 0.002
            RunLoop.main.add(timer, forMode: .common)
            tick = timer
        } else {
            stopPlayback()
        }
    }

    private func rewind() {
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            Task { @MainActor in
                if finished, let self, self.playing { self.player.play() }
            }
        }
    }

    private func showFrame() {
        guard let output else { return }
        let time = output.itemTime(forHostTime: CACurrentMediaTime())
        guard output.hasNewPixelBuffer(forItemTime: time),
              let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil),
              let surface = CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue() else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contents = surface
        CATransaction.commit()
        if presentedFrames < 30 {
            presentedFrames += 1
            if presentedFrames == 30 {
                Logger(subsystem: "com.hodadako.Hikari.WallpaperPreview", category: "Playback")
                    .notice("Presented 30 decoded video frames")
            }
        }
    }

    deinit {
        #if HIKARI_SYSTEM_WALLPAPER
        monitor?.invalidate()
        #endif
        tick?.invalidate()
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        player.pause()
    }
}
