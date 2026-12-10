import AVFoundation
import os

/// Synthesised sound with AVAudioEngine: no audio files.
/// Uses the ambient category, so the silent switch mutes it.
final class SoundEngine {
    static let shared = SoundEngine()

    enum Cue {
        case click(strength: Double, clay: Bool)
        case wall(strength: Double)
        case hole
        case burnt
        case win
        case lose
        case tick
        case land
        case release(power: Double)
    }

    private struct Voice {
        var freq: Double
        var freqEnd: Double
        var glide: Double
        var amp: Double
        var decay: Double
        var duration: Double
        var noise = false
        var t = 0.0
        var phase = 0.0
        var delay = 0.0
    }

    private struct Synth {
        var voices: [Voice] = []
        var rollTarget = 0.0
        var rollLevel = 0.0
        var noiseState: UInt32 = 22_222
        var lowpass = 0.0
        var lowpass2 = 0.0
    }

    var enabled = true {
        didSet { if !enabled { lock.withLock { $0.voices.removeAll(); $0.rollTarget = 0 } } }
    }

    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private let lock = OSAllocatedUnfairLock(initialState: Synth())
    private var started = false
    private var sampleRate = 44_100.0

    private init() {}

    private func startIfNeeded() {
        guard !started else { return }
        started = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
        let format = engine.outputNode.inputFormat(forBus: 0)
        sampleRate = format.sampleRate > 0 ? format.sampleRate : 44_100
        let rate = sampleRate
        let mono = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)
        let node = AVAudioSourceNode(format: mono!) { [lock] _, _, frameCount, bufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
            guard let out = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let dt = 1.0 / rate
            lock.withLock { s in
                for frame in 0..<Int(frameCount) {
                    var sample = 0.0
                    // Rolling: very low filtered noise, one voice.
                    s.rollLevel += (s.rollTarget - s.rollLevel) * 0.0015
                    if s.rollLevel > 0.0005 {
                        s.noiseState ^= s.noiseState << 13
                        s.noiseState ^= s.noiseState >> 17
                        s.noiseState ^= s.noiseState << 5
                        let white = Double(s.noiseState) / 2_147_483_648.0 - 1
                        s.lowpass += (white - s.lowpass) * 0.06
                        s.lowpass2 += (s.lowpass - s.lowpass2) * 0.06
                        sample += s.lowpass2 * s.rollLevel * 2.2
                    }
                    var i = 0
                    while i < s.voices.count {
                        var v = s.voices[i]
                        if v.delay > 0 {
                            v.delay -= dt
                            s.voices[i] = v
                            i += 1
                            continue
                        }
                        let k = min(v.t / max(v.glide, 0.0001), 1)
                        let f = v.freq + (v.freqEnd - v.freq) * k
                        let attack = min(v.t / 0.002, 1)
                        let env = v.amp * attack * exp(-v.t / v.decay)
                        if v.noise {
                            s.noiseState ^= s.noiseState << 13
                            s.noiseState ^= s.noiseState >> 17
                            s.noiseState ^= s.noiseState << 5
                            sample += (Double(s.noiseState) / 2_147_483_648.0 - 1) * env
                        } else {
                            v.phase += 2 * .pi * f * dt
                            if v.phase > 2 * .pi { v.phase -= 2 * .pi }
                            sample += (sin(v.phase) + 0.18 * sin(v.phase * 2.76)) * env
                        }
                        v.t += dt
                        if v.t > v.duration {
                            s.voices.remove(at: i)
                        } else {
                            s.voices[i] = v
                            i += 1
                        }
                    }
                    out[frame] = Float(max(-1, min(1, sample)))
                }
                for b in buffers.dropFirst() {
                    b.mData?.copyMemory(from: out, byteCount: Int(frameCount) * MemoryLayout<Float>.size)
                }
            }
            return noErr
        }
        source = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: mono)
        engine.mainMixerNode.outputVolume = 0.8
        do { try engine.start() } catch { started = false }
    }

    /// A call, an alarm or a route change stops the engine; start it again on the next sound.
    private func ensureRunning() {
        startIfNeeded()
        if started && !engine.isRunning {
            try? AVAudioSession.sharedInstance().setActive(true)
            try? engine.start()
        }
    }

    func play(_ cue: Cue) {
        guard enabled else { return }
        ensureRunning()
        var new: [Voice] = []
        switch cue {
        case let .click(strength, clay):
            let s = min(strength / 700, 1)
            let f = clay ? 900.0 : 1800.0
            new.append(Voice(freq: f * (1 + 0.08 * s), freqEnd: f, glide: 0.04, amp: 0.08 + 0.22 * s, decay: clay ? 0.012 : 0.02, duration: 0.05))
            new.append(Voice(freq: f * 2.4, freqEnd: f * 2.3, glide: 0.04, amp: 0.04 * s, decay: 0.008, duration: 0.03))
        case let .wall(strength):
            let s = min(strength / 900, 1)
            new.append(Voice(freq: 220, freqEnd: 150, glide: 0.05, amp: 0.1 * s + 0.03, decay: 0.03, duration: 0.07))
        case .hole:
            new.append(Voice(freq: 700, freqEnd: 260, glide: 0.28, amp: 0.22, decay: 0.16, duration: 0.36))
            new.append(Voice(freq: 140, freqEnd: 90, glide: 0.2, amp: 0.12, decay: 0.08, duration: 0.2, delay: 0.18))
        case .burnt:
            new.append(Voice(freq: 180, freqEnd: 120, glide: 0.08, amp: 0.24, decay: 0.05, duration: 0.12))
            new.append(Voice(freq: 0, freqEnd: 0, glide: 0, amp: 0.05, decay: 0.03, duration: 0.06, noise: true))
        case .win:
            for (i, f) in [1320.0, 1660.0, 1980.0].enumerated() {
                new.append(Voice(freq: f, freqEnd: f, glide: 0, amp: 0.14, decay: 0.07, duration: 0.18, delay: Double(i) * 0.11))
            }
        case .lose:
            new.append(Voice(freq: 520, freqEnd: 390, glide: 0.25, amp: 0.1, decay: 0.15, duration: 0.3))
        case .tick:
            new.append(Voice(freq: 2400, freqEnd: 2200, glide: 0.01, amp: 0.05, decay: 0.006, duration: 0.02))
        case .land:
            new.append(Voice(freq: 1500, freqEnd: 1400, glide: 0.02, amp: 0.1, decay: 0.014, duration: 0.04))
        case let .release(power):
            new.append(Voice(freq: 0, freqEnd: 0, glide: 0, amp: 0.03 + 0.05 * min(power / 1080, 1), decay: 0.02, duration: 0.05, noise: true))
        }
        let added = new
        lock.withLock { s in
            s.voices.append(contentsOf: added)
            if s.voices.count > 24 { s.voices.removeFirst(s.voices.count - 24) }
        }
    }

    /// Rolling noise follows the fastest marble, only above 40 points per second.
    func setRoll(speed: Double) {
        guard enabled else { return }
        let target = speed > 40 ? min((speed - 40) / 1000, 1) * 0.06 : 0
        if target > 0 { ensureRunning() }
        lock.withLock { $0.rollTarget = target }
    }
}
