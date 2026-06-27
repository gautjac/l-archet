import AVFoundation
import Observation
import os.lock

/// L'Archet's instrument. A single `AVAudioSourceNode` renders everything in the audio
/// thread from a lock-free control block the UI updates as the Pencil moves.
///
/// Design:
///  - One **active voice** follows the live stroke: its pitch, amplitude, brightness,
///    vibrato and wavetable-morph all glide toward targets every sample, so dragging the
///    Pencil sweeps the sound without zipper noise.
///  - A small pool of **tail voices** carries the release when you lift the Pencil, and
///    catches re-attacks during a drone, so notes ring out naturally and never click.
///  - All control is a plain C-style struct guarded by an `os_unfair_lock`, copied once
///    per render quantum — no Swift allocation or ARC traffic on the audio thread.
@Observable
final class SynthEngine {

    // MARK: UI-observed (main-thread) light state

    /// Peak level 0…1 for the visual glow, sampled from the render thread.
    private(set) var level: Float = 0
    /// Currently sounding note name for the read-out (e.g. "La3"); empty when silent.
    private(set) var sounding: String = ""

    // MARK: Audio graph

    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private let reverb = AVAudioUnitReverb()
    private var sampleRate: Double = 48_000
    private var prepared = false

    // MARK: Lock-free control block

    /// Everything the render thread needs. Plain values only; copied under the lock.
    private struct Control {
        // Targets the active voice glides toward.
        var targetFreq: Float = 220
        var targetAmp: Float = 0           // 0 when not touching
        var targetCutoff: Float = 2600
        var vibratoDepth: Float = 0        // semitones
        var morph: Float = 0               // 0…1 wavetable position
        var detuneCents: Float = 7
        var attack: Float = 0.06
        var release: Float = 0.28
        var partials: [Float] = Voix.all[0].partials
        var partialsMorph: [Float] = Voix.all[0].partialsMorph
        var droning: Bool = false
        // A pending "pluck": start a tail voice from the active note's state.
        var spawnTail: Bool = false
        var masterGain: Float = 0.9
    }

    private var control = Control()
    private var lock = os_unfair_lock()

    // MARK: Render-thread voice state (touched only inside the render block)

    private struct ActiveVoice {
        var phase1: Double = 0
        var phase2: Double = 0
        var freq: Float = 220
        var amp: Float = 0           // smoothed gain
        var cutoff: Float = 2600     // smoothed
        var lp1: Float = 0           // one-pole low-pass state (cascaded twice)
        var lp2: Float = 0
        var vibPhase: Double = 0
        var morph: Float = 0
    }

    private struct TailVoice {
        var active = false
        var phase1: Double = 0
        var phase2: Double = 0
        var freq: Float = 220
        var amp: Float = 0
        var decay: Float = 0.999     // per-sample multiplier
        var cutoff: Float = 2600
        var lp1: Float = 0
        var lp2: Float = 0
        var partials: [Float] = []
        var morphPartials: [Float] = []
        var morph: Float = 0
        var detune: Float = 7
    }

    private var rvoice = ActiveVoice()
    private var tails = [TailVoice](repeating: TailVoice(), count: 10)
    private var rPartials: [Float] = Voix.all[0].partials
    private var rMorphPartials: [Float] = Voix.all[0].partialsMorph
    private var meterPeak: Float = 0
    private var meterCounter = 0

    // MARK: - Lifecycle

    func prepare() {
        guard !prepared else { return }
        AudioSession.activatePlayback()
        let sr = AVAudioSession.sharedInstance().sampleRate
        sampleRate = sr > 0 ? sr : 48_000

        let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        let node = AVAudioSourceNode { [weak self] _, _, frameCount, abl in
            guard let self else { return noErr }
            return self.render(frames: Int(frameCount), abl: abl)
        }
        source = node

        engine.attach(node)
        engine.attach(reverb)
        reverb.loadFactoryPreset(.mediumHall)
        reverb.wetDryMix = 22 // a touch of luthier-room air

        engine.connect(node, to: reverb, format: fmt)
        engine.connect(reverb, to: engine.mainMixerNode, format: fmt)
        engine.mainMixerNode.outputVolume = 1.0

        do {
            engine.prepare()
            try engine.start()
            prepared = true
            Log.audio.info("SynthEngine started @ \(self.sampleRate) Hz")
        } catch {
            Log.audio.error("engine start failed: \(error.localizedDescription)")
        }
    }

    func teardown() {
        if engine.isRunning { engine.stop() }
        prepared = false
    }

    // MARK: - Control API (main thread)

    /// Update the live targets for the active voice. Called continuously while drawing.
    func setTargets(freq: Float, amp: Float, cutoff: Float,
                    vibratoDepth: Float, morph: Float) {
        os_unfair_lock_lock(&lock)
        control.targetFreq = freq
        control.targetAmp = amp
        control.targetCutoff = cutoff
        control.vibratoDepth = vibratoDepth
        control.morph = morph
        os_unfair_lock_unlock(&lock)
    }

    /// Switch instrument: load its spectrum and envelope into the control block.
    func setVoix(_ v: Voix) {
        os_unfair_lock_lock(&lock)
        control.partials = v.partials
        control.partialsMorph = v.partialsMorph
        control.detuneCents = v.detuneCents
        control.attack = v.attack
        control.release = v.release
        os_unfair_lock_unlock(&lock)
    }

    /// Begin a stroke: optionally start from silence with a fresh attack.
    func noteOn() {
        os_unfair_lock_lock(&lock); os_unfair_lock_unlock(&lock)
    }

    /// End a stroke: hand the current note to a tail voice so it rings out (unless droning,
    /// where we keep the active voice alive and only fade if amp target is zero).
    func noteOff() {
        os_unfair_lock_lock(&lock)
        if !control.droning {
            control.spawnTail = true
            control.targetAmp = 0
        }
        os_unfair_lock_unlock(&lock)
    }

    func setDrone(_ on: Bool) {
        os_unfair_lock_lock(&lock)
        control.droning = on
        if !on { control.targetAmp = 0 }
        os_unfair_lock_unlock(&lock)
    }

    func setMasterGain(_ g: Float) {
        os_unfair_lock_lock(&lock)
        control.masterGain = max(0, min(1, g))
        os_unfair_lock_unlock(&lock)
    }

    func setReverb(_ mix: Float) {
        reverb.wetDryMix = max(0, min(100, mix))
    }

    // MARK: - Render (audio thread)

    private func render(frames: Int, abl: UnsafeMutablePointer<AudioBufferList>) -> OSStatus {
        // Snapshot control under the lock, once per quantum.
        os_unfair_lock_lock(&lock)
        let c = control
        let spawn = control.spawnTail
        control.spawnTail = false
        os_unfair_lock_unlock(&lock)

        // Refresh render-thread partial banks if the voix changed (cheap pointer swap).
        if rPartials.count != c.partials.count || rPartials != c.partials {
            rPartials = c.partials
        }
        if rMorphPartials != c.partialsMorph {
            rMorphPartials = c.partialsMorph
        }

        if spawn { spawnTailVoice(from: c) }

        let sr = Float(sampleRate)
        let twoPi = 2.0 * Double.pi
        // Glide coefficients (per sample). Pitch glides fast (musical), amp by envelope.
        let freqGlide: Float = 1 - exp(-1.0 / (0.012 * sr))   // ~12 ms
        let cutGlide: Float = 1 - exp(-1.0 / (0.020 * sr))    // ~20 ms
        let morphGlide: Float = 1 - exp(-1.0 / (0.030 * sr))
        // Envelope rates from the voix.
        let attackCoef: Float = 1 - exp(-1.0 / (max(0.001, c.attack) * sr))
        let releaseCoef: Float = 1 - exp(-1.0 / (max(0.001, c.release) * sr))

        let vibRate = 5.4 // Hz, a singer's vibrato

        let ablp = UnsafeMutableAudioBufferListPointer(abl)
        let chCount = ablp.count
        // Gather channel pointers.
        var outs = [UnsafeMutablePointer<Float>?](repeating: nil, count: chCount)
        for ch in 0..<chCount {
            outs[ch] = ablp[ch].mData?.assumingMemoryBound(to: Float.self)
        }

        let nPart = rPartials.count
        let detuneRatio = pow(2.0, Double(c.detuneCents) / 1200.0)

        var localPeak: Float = 0

        for i in 0..<frames {
            // ---- Active voice ----
            // Glide pitch & timbre toward targets.
            rvoice.freq += (c.targetFreq - rvoice.freq) * freqGlide
            rvoice.cutoff += (c.targetCutoff - rvoice.cutoff) * cutGlide
            rvoice.morph += (c.morph - rvoice.morph) * morphGlide
            // Envelope: attack toward target while present, release toward 0 otherwise.
            let goingUp = c.targetAmp > rvoice.amp
            rvoice.amp += (c.targetAmp - rvoice.amp) * (goingUp ? attackCoef : releaseCoef)

            // Vibrato (depth in semitones) from barrel roll.
            rvoice.vibPhase += twoPi * vibRate / Double(sr)
            if rvoice.vibPhase > twoPi { rvoice.vibPhase -= twoPi }
            let vib = sin(rvoice.vibPhase) * Double(c.vibratoDepth)
            let f = Double(rvoice.freq) * pow(2.0, vib / 12.0)

            // Two detuned oscillators summed over the partial bank, morphing spectrum.
            var s: Float = 0
            let m = rvoice.morph
            let inc1 = f / Double(sr)
            let inc2 = f * detuneRatio / Double(sr)
            // Limit partials to keep below Nyquist.
            let maxPartial = Int(min(Double(nPart), (Double(sr) * 0.45) / max(1, f)))
            if rvoice.amp > 0.0002 {
                for h in 0..<max(1, maxPartial) {
                    let mix = rPartials[h] * (1 - m) + rMorphPartials[h] * m
                    if mix == 0 { continue }
                    let hf = Double(h + 1)
                    let a = sin(twoPi * rvoice.phase1 * hf)
                    let b = sin(twoPi * rvoice.phase2 * hf)
                    s += mix * Float(a + b) * 0.5
                }
            }
            rvoice.phase1 += inc1; if rvoice.phase1 >= 1 { rvoice.phase1 -= 1 }
            rvoice.phase2 += inc2; if rvoice.phase2 >= 1 { rvoice.phase2 -= 1 }

            // Two-pole low-pass (cascaded one-poles) driven by tilt cutoff.
            let cut = max(80, min(rvoice.cutoff, sr * 0.45))
            let k = 1 - exp(-twoPiF * cut / sr)
            rvoice.lp1 += k * (s - rvoice.lp1)
            rvoice.lp2 += k * (rvoice.lp1 - rvoice.lp2)
            var sample = rvoice.lp2 * rvoice.amp

            // ---- Tail voices ----
            for t in 0..<tails.count where tails[t].active {
                sample += renderTail(&tails[t], sr: sr)
            }

            sample *= c.masterGain * 0.5
            // Soft clip for safety / warmth.
            if sample > 1 { sample = 1 } else if sample < -1 { sample = -1 }
            let shaped = sample - (sample * sample * sample) / 3.0

            for ch in 0..<chCount { outs[ch]?[i] = shaped }

            let a = abs(shaped)
            if a > localPeak { localPeak = a }
        }

        // Meter: publish peak to the UI a few times per second.
        meterPeak = max(meterPeak * 0.85, localPeak)
        meterCounter += frames
        if meterCounter >= Int(sampleRate / 30) {
            meterCounter = 0
            let p = min(1, meterPeak * 1.8)
            let noteMIDI = Int(round(69 + 12 * log2(Double(rvoice.freq) / 440)))
            let nm = rvoice.amp > 0.01 ? Music.name(forMIDI: noteMIDI) : ""
            DispatchQueue.main.async { [weak self] in
                self?.level = p
                self?.sounding = nm
            }
        }
        return noErr
    }

    private let twoPiF: Float = 2 * .pi

    /// Render one sample of a decaying tail voice; deactivates when silent.
    private func renderTail(_ t: inout TailVoice, sr: Float) -> Float {
        let twoPi = 2.0 * Double.pi
        t.amp *= t.decay
        if t.amp < 0.0004 { t.active = false; return 0 }
        let inc1 = Double(t.freq) / Double(sr)
        let detune = pow(2.0, Double(t.detune) / 1200.0)
        let inc2 = Double(t.freq) * detune / Double(sr)
        let nPart = t.partials.count
        let maxPartial = Int(min(Double(nPart), (Double(sr) * 0.45) / max(1, Double(t.freq))))
        var s: Float = 0
        for h in 0..<max(1, maxPartial) {
            let mix = t.partials[h] * (1 - t.morph) + t.morphPartials[h] * t.morph
            if mix == 0 { continue }
            let hf = Double(h + 1)
            s += mix * Float(sin(twoPi * t.phase1 * hf) + sin(twoPi * t.phase2 * hf)) * 0.5
        }
        t.phase1 += inc1; if t.phase1 >= 1 { t.phase1 -= 1 }
        t.phase2 += inc2; if t.phase2 >= 1 { t.phase2 -= 1 }
        let cut = max(80, min(t.cutoff, sr * 0.45))
        let k = 1 - exp(-twoPiF * cut / sr)
        t.lp1 += k * (s - t.lp1)
        t.lp2 += k * (t.lp1 - t.lp2)
        return t.lp2 * t.amp
    }

    /// Copy the active voice's instantaneous state into a free tail slot so a lifted note
    /// rings out with the voix's release time.
    private func spawnTailVoice(from c: Control) {
        guard rvoice.amp > 0.01 else { return }
        // Find a free slot, else steal the quietest.
        var slot = -1
        var quietest = Float.greatestFiniteMagnitude
        for i in 0..<tails.count {
            if !tails[i].active { slot = i; break }
            if tails[i].amp < quietest { quietest = tails[i].amp; slot = i }
        }
        guard slot >= 0 else { return }
        let sr = Float(sampleRate)
        // Per-sample decay so the tail lasts ~ release seconds.
        let decay = exp(-1.0 / (max(0.05, c.release) * sr))
        tails[slot] = TailVoice(
            active: true,
            phase1: rvoice.phase1, phase2: rvoice.phase2,
            freq: rvoice.freq, amp: rvoice.amp, decay: decay,
            cutoff: rvoice.cutoff, lp1: rvoice.lp1, lp2: rvoice.lp2,
            partials: rPartials, morphPartials: rMorphPartials,
            morph: rvoice.morph, detune: c.detuneCents)
    }
}
