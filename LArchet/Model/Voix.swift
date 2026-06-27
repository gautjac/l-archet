import Foundation

/// A *voix* — an instrument preset. Each voix is a small additive/wavetable recipe plus
/// an amplitude envelope shape and a base filter character. The synth voice interprets
/// these into live sound; the canvas tints strokes by `colorIndex`.
struct Voix: Identifiable, Hashable {
    let id: String
    let nameFR: String
    let nameEN: String
    let colorIndex: Int

    /// Relative levels of harmonics 1…N (the timbre's spectrum at rest). The synth blends
    /// these as a small bank of sine partials, cheap and clean.
    let partials: [Float]

    /// Wavetable "morph" partner — at full barrel-roll the spectrum leans toward these
    /// partials, so rolling the Pencil sweeps the timbre.
    let partialsMorph: [Float]

    /// Base low-pass cutoff in Hz at neutral tilt, and how far tilt opens/closes it.
    let baseCutoff: Float
    let cutoffRange: Float

    /// Envelope (seconds). Bell/glass have long tails; reed/string sustain while drawn.
    let attack: Float
    let release: Float

    /// A gentle detune (cents) between the two oscillators for body/chorus.
    let detuneCents: Float

    /// Vibrato depth ceiling (semitones) reachable via barrel roll.
    let vibratoDepth: Float

    var displayName: String { L(nameFR, nameEN) }

    static let all: [Voix] = [
        // Corde — a bowed string. Rich odd+even partials, sustains while drawn, warm.
        Voix(id: "corde", nameFR: "Corde", nameEN: "String", colorIndex: 0,
             partials:      [1.0, 0.6, 0.45, 0.32, 0.24, 0.16, 0.12, 0.08],
             partialsMorph: [1.0, 0.25, 0.55, 0.18, 0.40, 0.12, 0.28, 0.10],
             baseCutoff: 2600, cutoffRange: 3400,
             attack: 0.06, release: 0.28, detuneCents: 7, vibratoDepth: 0.5),

        // Verre — a glass harmonica. Nearly pure, shimmering high partials, slow swell.
        Voix(id: "verre", nameFR: "Verre", nameEN: "Glass", colorIndex: 1,
             partials:      [1.0, 0.04, 0.30, 0.02, 0.16, 0.0, 0.09, 0.0],
             partialsMorph: [0.7, 0.0, 0.55, 0.0, 0.42, 0.0, 0.30, 0.0],
             baseCutoff: 4200, cutoffRange: 4200,
             attack: 0.18, release: 0.9, detuneCents: 4, vibratoDepth: 0.25),

        // Anche — a reed (harmonium/accordion). Buzzy, full odd harmonics, fast speech.
        Voix(id: "anche", nameFR: "Anche", nameEN: "Reed", colorIndex: 2,
             partials:      [1.0, 0.0, 0.7, 0.0, 0.5, 0.0, 0.38, 0.0],
             partialsMorph: [0.8, 0.45, 0.6, 0.30, 0.45, 0.22, 0.34, 0.16],
             baseCutoff: 2200, cutoffRange: 3000,
             attack: 0.03, release: 0.18, detuneCents: 11, vibratoDepth: 0.6),

        // Cloche — a struck bell. Inharmonic-leaning partials, long ring, percussive on.
        Voix(id: "cloche", nameFR: "Cloche", nameEN: "Bell", colorIndex: 3,
             partials:      [1.0, 0.0, 0.0, 0.55, 0.0, 0.0, 0.40, 0.30],
             partialsMorph: [0.9, 0.0, 0.6, 0.0, 0.45, 0.0, 0.0, 0.35],
             baseCutoff: 5000, cutoffRange: 3600,
             attack: 0.005, release: 1.6, detuneCents: 2, vibratoDepth: 0.15),
    ]

    static func at(_ i: Int) -> Voix { all[((i % all.count) + all.count) % all.count] }
}
