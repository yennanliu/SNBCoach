import AVFoundation
import Observation
import SwiftUI

/// Plays a clip and reports the time of the picture on screen, so the skeleton can follow it.
@MainActor @Observable
final class RidePlayer {
    let player: AVPlayer
    private(set) var time: TimeInterval = 0
    private(set) var isPlaying = false
    private(set) var hasPicture = false
    var isSlow = false {
        didSet { if isPlaying { player.rate = speed } }
    }
    private var duration: TimeInterval = .infinity
    private var stopTime: TimeInterval?
    private var link: CADisplayLink?
    private var pendingSeeks = 0
    /// Tells which picture is on screen. The player's own clock moves on while a picture stands still.
    private let output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)

    init(url: URL) {
        player = AVPlayer(url: url)
        player.isMuted = true
        player.currentItem?.add(output)
        player.actionAtItemEnd = .pause
    }

    private var speed: Float { isSlow ? 0.5 : 1 }

    func appear(duration: TimeInterval) {
        self.duration = duration
        let link = CADisplayLink(target: Ticker { [weak self] in self?.tick() }, selector: #selector(Ticker.tick))
        link.add(to: .main, forMode: .common)
        self.link?.invalidate()
        self.link = link
    }

    func disappear() {
        pause()
        link?.invalidate()
        link = nil
    }

    private func tick() {
        let now = player.currentTime().seconds
        var shown = CMTime.invalid
        // The first picture must be the one the screen opens on, not the start of the clip.
        if hasPicture || pendingSeeks == 0, output.hasNewPixelBuffer(forItemTime: player.currentTime()),
            output.copyPixelBuffer(forItemTime: player.currentTime(), itemTimeForDisplay: &shown) != nil
        {
            hasPicture = true
            if shown.isNumeric { time = shown.seconds }
        }
        // Until a seek is done, the player still reports the old time.
        guard isPlaying, pendingSeeks == 0 else { return }
        if let stopTime, now >= stopTime {
            pause()
        } else if player.timeControlStatus == .paused {
            isPlaying = false
        }
    }

    func play(until stop: TimeInterval? = nil) {
        if stop == nil, time >= duration - 0.1 { seek(to: 0) }
        stopTime = stop
        isPlaying = true
        player.playImmediately(atRate: speed)
    }

    func pause() {
        isPlaying = false
        player.pause()
    }

    func show(_ time: TimeInterval) {
        pause()
        seek(to: time)
    }

    func replay(_ range: ClosedRange<TimeInterval>) {
        isSlow = true
        seek(to: range.lowerBound)
        play(until: range.upperBound)
    }

    private func seek(to time: TimeInterval) {
        pendingSeeks += 1
        if !hasPicture { self.time = time }
        let target = CMTime(seconds: time, preferredTimescale: 60_000)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in self?.pendingSeeks -= 1 }
        }
    }
}

private final class Ticker: NSObject {
    private let action: @MainActor () -> Void
    init(_ action: @escaping @MainActor () -> Void) { self.action = action }
    @MainActor @objc func tick() { action() }
}

struct PlayerSurface: UIViewRepresentable {
    let player: AVPlayer

    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
    }

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        let layer = view.layer as! AVPlayerLayer
        layer.player = player
        layer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ view: Surface, context: Context) {}
}
