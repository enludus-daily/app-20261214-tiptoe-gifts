import AVFoundation
import UIKit

/// 手応えの音（その場で作る短い音。外の音源は使わない）と振動
@MainActor
final class Feel {
    static let shared = Feel()

    enum Sound: CaseIterable {
        /// しのび足（靴下で床をとん）
        case step
        /// 待つ（柱時計のこち）
        case tick
        /// 壁や家具にぶつかった
        case bump
        /// きしむ床板（ぎぃ）
        case creak
        /// 枕元に贈り物を置いた（鈴）
        case jingle
        /// ひやり（光のすぐ隣）
        case hush
        /// 見つかった（はっ）
        case gasp
        /// 煙突から出た（星）
        case chime
    }

    var soundOn = true
    var hapticsOn = true
    /// 撮影・UI テストでは鳴らさない
    var allowed = true

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private var next = 0
    private var started = false
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)

    private init() {}

    private func start() {
        guard !started, let format else { return }
        started = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        for _ in 0..<5 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        for s in Sound.allCases { buffers[s] = Self.make(s, format: format) }
        try? engine.start()
    }

    func play(_ sound: Sound, volume: Float = 1) {
        guard allowed, soundOn else { return }
        start()
        guard engine.isRunning, let buffer = buffers[sound], !players.isEmpty else { return }
        let p = players[next % players.count]
        next += 1
        p.volume = volume
        p.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !p.isPlaying { p.play() }
    }

    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat = 1) {
        guard allowed, hapticsOn else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: max(0.2, min(1, intensity)))
    }

    func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard allowed, hapticsOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }

    func tickHaptic() {
        guard allowed, hapticsOn else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private static func make(_ s: Sound, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let length: Double = switch s {
        case .step: 0.09
        case .tick: 0.07
        case .bump: 0.12
        case .creak: 0.42
        case .jingle: 0.7
        case .hush: 0.3
        case .gasp: 0.38
        case .chime: 0.9
        }
        let frames = AVAudioFrameCount(rate * length)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        var seed: UInt32 = 24_681
        func noise() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed >> 8) / Float(1 << 24) * 2 - 1
        }
        var low: Float = 0
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            let u = t / length
            var v: Float = 0
            switch s {
            case .step:
                low += (noise() - low) * 0.18
                v = low * Float(exp(-t * 55)) * 1.6 + Float(sin(2 * .pi * 140 * t) * exp(-t * 40)) * 0.25
            case .tick:
                v = Float(sin(2 * .pi * 2_400 * t)) * Float(exp(-t * 90)) * 0.45
            case .bump:
                v = Float(sin(2 * .pi * 95 * t)) * Float(exp(-t * 30)) * 0.8 + noise() * Float(exp(-t * 80)) * 0.15
            case .creak:
                // のこぎり波の高さがゆれる（木がきしむ）
                let f = 170 + 60 * sin(2 * .pi * 7 * t) + 40 * u
                let phase = (f * t).truncatingRemainder(dividingBy: 1)
                v = Float(phase * 2 - 1) * Float(sin(u * .pi)) * 0.28
            case .jingle:
                var x = 0.0
                for (k, f) in [1_568.0, 1_976.0, 2_349.0].enumerated() {
                    let t0 = Double(k) * 0.07
                    if t > t0 { x += sin(2 * .pi * f * (t - t0)) * exp(-(t - t0) * 7) }
                }
                v = Float(x) * 0.22
            case .hush:
                low += (noise() - low) * 0.08
                v = low * Float(sin(u * .pi)) * 0.7
            case .gasp:
                let f = 440 + 330 * u
                v = Float(sin(2 * .pi * f * t) + 0.4 * sin(2 * .pi * f * 2 * t)) * Float(exp(-t * 6)) * 0.35
            case .chime:
                var x = 0.0
                for (k, f) in [784.0, 988.0, 1_175.0, 1_568.0].enumerated() {
                    let t0 = Double(k) * 0.11
                    if t > t0 { x += sin(2 * .pi * f * (t - t0)) * exp(-(t - t0) * 4) }
                }
                v = Float(x) * 0.2
            }
            data[i] = v
        }
        return buf
    }
}

/// 手応えの表（README の「手応え」と同じ）
@MainActor
enum FeelTable {
    static func play(_ event: PlayModel.Event) {
        let f = Feel.shared
        switch event {
        case .step:
            f.play(.step, volume: 0.7)
            f.impact(.soft, intensity: 0.45)
        case .wait:
            f.play(.tick, volume: 0.6)
            f.tickHaptic()
        case .bump:
            f.play(.bump)
            f.impact(.rigid, intensity: 0.7)
        case .creak:
            f.play(.creak)
            f.impact(.heavy, intensity: 0.6)
        case .gift:
            f.play(.jingle)
            f.notify(.success)
        case .closeCall:
            f.play(.hush)
            f.impact(.light, intensity: 0.9)
        case .caught:
            f.play(.gasp)
            f.notify(.error)
        case .won:
            f.play(.chime)
            f.notify(.success)
        case .undo:
            f.play(.step, volume: 0.4)
            f.tickHaptic()
        }
    }
}
