import Foundation
import Observation
import CoreGraphics

/// The performance coordinator. Holds the musical settings and the engines, and turns raw
/// Pencil/finger input (a normalized touch sample) into live synth control + haptics.
/// Views read its observable state; the canvas pushes samples into it.
@Observable
final class Performance {
    let synth = SynthEngine()
    let haptics = Haptics()

    // Settings (UI-bound)
    var voixIndex: Int = 0 { didSet { synth.setVoix(currentVoix) } }
    var scaleIndex: Int = 3 // pentatonic — forgiving and pretty by default
    var keyIndex: Int = 9    // La / A
    var octaveSpan: Int = 3
    var rootOctave: Int = 3  // MIDI octave for the lowest note (A3 = MIDI 57)
    var drone: Bool = false { didSet { synth.setDrone(drone) } }

    // Live read-outs for the HUD
    private(set) var hoverNote: String = ""
    private(set) var hoverActive: Bool = false
    private(set) var isPlaying: Bool = false

    var currentVoix: Voix { Voix.at(voixIndex) }
    var currentScale: Scale { Scale.all[scaleIndex % Scale.all.count] }
    var rootMIDI: Int { (rootOctave + 1) * 12 + (keyIndex % 12) }

    func start() {
        synth.prepare()
        synth.setVoix(currentVoix)
        haptics.start()
    }

    func stop() {
        synth.teardown()
        haptics.stop()
    }

    func cycleVoix() {
        voixIndex = (voixIndex + 1) % Voix.all.count
    }

    // MARK: - Mapping input → sound

    /// A normalized input sample from the canvas.
    struct Sample {
        var x: Double        // 0…1 across the canvas → pitch
        var y: Double        // 0…1 down the canvas (0 top) → register/level tweak
        var pressure: Double // 0…1 (force)
        var altitude: Double // 0…π/2 radians (π/2 = perpendicular) → cutoff/timbre
        var roll: Double     // -π…π barrel-roll → vibrato / morph
        var isPencil: Bool
    }

    /// Map and push a live sample while drawing. Returns the MIDI note chosen (for visuals).
    @discardableResult
    func play(_ s: Sample) -> Int {
        let midi = currentScale.midi(forFraction: s.x, rootMIDI: rootMIDI, octaves: octaveSpan)
        let freq = Float(Music.frequency(forMIDI: Double(midi)))

        // Pressure → amplitude. Finger has no force, so fall back to a healthy fixed level.
        let amp: Float
        if s.isPencil && s.pressure > 0 {
            amp = Float(0.18 + 0.82 * pow(s.pressure, 0.8))
        } else {
            amp = 0.7
        }

        // Altitude/tilt → filter cutoff. Lay the Pencil flat (low altitude) → darker;
        // hold it upright → bright. Altitude ranges 0…π/2.
        let v = currentVoix
        let tilt = Float(min(max(s.altitude / (.pi / 2), 0), 1)) // 0 flat, 1 upright
        let cutoff = v.baseCutoff + (tilt - 0.5) * v.cutoffRange

        // Barrel roll → vibrato depth and wavetable morph. Map -π…π to 0…1 magnitude,
        // centered so a neutral grip is calm.
        let rollMag = Float(min(abs(s.roll) / .pi, 1))
        let vibrato = rollMag * v.vibratoDepth
        let morph = rollMag

        synth.setTargets(freq: freq, amp: amp, cutoff: cutoff,
                         vibratoDepth: vibrato, morph: morph)

        // Haptics: a sustained buzz whose body tracks pressure, whose bite tracks tilt.
        haptics.updateContinuous(intensity: amp * 0.8, sharpness: 0.2 + tilt * 0.6)

        if !isPlaying { isPlaying = true }
        return midi
    }

    /// Begin a stroke. Fires a pluck haptic and opens the continuous buzz.
    func begin(_ s: Sample) {
        synth.noteOn()
        let amp: Float = s.isPencil && s.pressure > 0
            ? Float(0.3 + 0.7 * s.pressure) : 0.7
        haptics.pluck(intensity: amp, sharpness: 0.55)
        haptics.startContinuous(intensity: amp * 0.7, sharpness: 0.4)
        play(s)
    }

    /// End a stroke. Releases the note into a tail and stops the continuous buzz.
    func end() {
        synth.noteOff()
        haptics.stopContinuous()
        if !drone { isPlaying = false }
    }

    // MARK: - Hover preview (Pencil hover, no contact)

    /// Pencil hovering over the canvas: preview the note name without making sound.
    func hover(x: Double, active: Bool) {
        guard active else {
            if hoverActive { hoverActive = false; hoverNote = "" }
            return
        }
        let midi = currentScale.midi(forFraction: x, rootMIDI: rootMIDI, octaves: octaveSpan)
        hoverNote = Music.name(forMIDI: midi)
        hoverActive = true
    }

    /// The squeeze gesture (Pencil Pro): cycle the voix and give a confirming tock.
    func squeeze() {
        cycleVoix()
        haptics.tock()
    }
}
