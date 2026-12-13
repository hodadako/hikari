import AVFoundation
import CoreVideo
import OSLog
import QuartzCore

@MainActor
final class PreviewSurface {
    let context: CAContext
    private let layer: CALayer
    private let player: AVPlayer
    private let output: AVPlayerItemVideoOutput
    private var endObserver: NSObjectProtocol?
    private var tick: Timer?
    private var playing = false
    private var presentedFrames = 0
    private let isPreview: Bool

    init?(wallpaper: PreviewWallpaper, size: CGSize, displayID: UInt32?, isPreview: Bool) {
        let context = displayID.map { CAContext.remoteContext(options: ["displayId": $0]) }
            ?? CAContext.remoteContext()
        guard let context, context.contextId != 0 else { return nil }
        self.context = context
        self.isPreview = isPreview

        let layer = CALayer()
        layer.frame = CGRect(origin: .zero, size: size)
        layer.contentsGravity = .resizeAspectFill
        layer.contents = WallpaperRuntime.thumbnail(at: wallpaper.thumbnail)
        layer.backgroundColor = CGColor(gray: 0, alpha: 1)
        context.layer = layer
        CATransaction.flush()
        self.layer = layer

        let item = AVPlayerItem(url: wallpaper.video)
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: String]()
        ])
        item.add(output)
        self.output = output
        self.player = AVPlayer(playerItem: item)
        player.isMuted = true
        player.actionAtItemEnd = .pause
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.rewind() }
        }
        setActive(true)
    }

    func setActive(_ active: Bool) {
        let shouldPlay = active && !isPreview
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
            tick?.invalidate()
            tick = nil
            player.pause()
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
        tick?.invalidate()
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        player.pause()
    }
}
