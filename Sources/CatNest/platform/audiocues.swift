// Sources/CatNest/audiocues.swift — Audiocues implementation.

import Foundation
#if canImport(AppKit) && !WINSHIM
import AVFoundation
#endif

enum SoundCue {
    case purr
    case chirp
    case bell
    case chime
}

/// Zero-asset procedural soft audio synthesizer. Disabled by default and never initializes audio hardware when off.
@MainActor
final class AudioCues {
    var enabled = false {
        didSet {
            if !enabled { teardown() }
        }
    }
    var volume: Double = 0.35
    var isSilenced = false

    #if canImport(AppKit) && !WINSHIM
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var releaseTimer: Timer?
    private let format = AVAudioFormat(standardFormatWithSampleRate: 22050, channels: 1)
    #endif

    func play(_ cue: SoundCue, force: Bool = false) {
        guard enabled || force else { return }
        guard !isSilenced || force else { return }
        let amp = Float(max(0.02, min(1.0, volume)) * 0.18)
        #if canImport(AppKit) && !WINSHIM
        guard let format else { return }
        ensureEngine(format: format)
        guard let engine, let player else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        guard let buffer = makeBuffer(for: cue, format: format, amplitude: amp) else { return }
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !player.isPlaying { player.play() }
        #endif
    }

    /// 宠物叫一声（见 PetCalls.swift）。和提示音的开关分开管，叫完就把声音设备放掉
    func call(_ voice: CallVoice, force: Bool = false) {
        guard !isSilenced || force else { return }
        let gain = Float(max(0.05, min(1, volume)) * 0.6), samples = CallSynth.samples(voice)
        #if canImport(AppKit) && !WINSHIM
        guard let format else { return }
        ensureEngine(format: format)
        guard let engine, let player,
              let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let ch = buf.floatChannelData?[0] else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        buf.frameLength = AVAudioFrameCount(samples.count)
        for (i, s) in samples.enumerated() { ch[i] = s * gain }
        player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        if !player.isPlaying { player.play() }
        releaseTimer?.invalidate()
        releaseTimer = makeTimer(3, repeats: false) { [weak self] in
            guard let self, !self.enabled else { return }
            self.teardown()
        }
        #else
        WinSound.play(CallSynth.wav(samples, volume: gain))
        #endif
    }

    private func teardown() {
        #if canImport(AppKit) && !WINSHIM
        player?.stop()
        engine?.stop()
        player = nil
        engine = nil
        #endif
    }

    #if canImport(AppKit) && !WINSHIM
    private func ensureEngine(format: AVAudioFormat) {
        guard engine == nil else { return }
        let e = AVAudioEngine()
        let p = AVAudioPlayerNode()
        e.attach(p)
        e.connect(p, to: e.mainMixerNode, format: format)
        engine = e
        player = p
    }

    private func makeBuffer(for cue: SoundCue, format: AVAudioFormat, amplitude: Float) -> AVAudioPCMBuffer? {
        let sr = format.sampleRate
        let duration: Double
        switch cue {
        case .purr: duration = 0.28
        case .chirp: duration = 0.14
        case .bell: duration = 0.18
        case .chime: duration = 0.32
        }
        let frameCount = AVAudioFrameCount(sr * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let ch = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frameCount
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sr
            let env = Float(sin(.pi * min(1, t / duration)))
            let sample: Float
            switch cue {
            case .purr:
                let lfo = 0.5 + 0.5 * Float(sin(2 * .pi * 24 * t))
                sample = Float(sin(2 * .pi * 110 * t)) * lfo * env * amplitude * 0.7
            case .chirp:
                let freq = 520 + 280 * (t / duration)
                sample = Float(sin(2 * .pi * freq * t)) * env * amplitude
            case .bell:
                sample = (Float(sin(2 * .pi * 880 * t)) * 0.7 + Float(sin(2 * .pi * 1320 * t)) * 0.3) * env * env * amplitude
            case .chime:
                let f1 = Float(sin(2 * .pi * 523.25 * t))
                let f2 = Float(sin(2 * .pi * 659.25 * t))
                sample = (f1 * 0.5 + f2 * 0.5) * env * amplitude
            }
            ch[i] = sample
        }
        return buf
    }
    #endif
}
