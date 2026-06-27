import SwiftUI
import UIKit

/// L'Archet — a luthier's bench at dusk. Deep walnut and rosewood ground, the warm
/// amber of varnished spruce, and a single resonant accent: the cuivre (brass/rosin)
/// glow of a string under the bow. Everything reads like aged wood with one live ember.
enum Theme {
    // Ground — the bench, the shadow of the workshop.
    static let ground = Color(red: 0.082, green: 0.063, blue: 0.051)   // dark walnut
    static let groundDeep = Color(red: 0.051, green: 0.039, blue: 0.031)
    static let panel = Color(red: 0.129, green: 0.098, blue: 0.078)    // raised rosewood
    static let panelHi = Color(red: 0.176, green: 0.137, blue: 0.110)
    static let line = Color(red: 0.32, green: 0.25, blue: 0.19)

    // Wood lights — varnished spruce, maple, the pale belly of an instrument.
    static let spruce = Color(red: 0.85, green: 0.71, blue: 0.49)      // warm soundboard
    static let maple = Color(red: 0.74, green: 0.60, blue: 0.42)
    static let ivory = Color(red: 0.96, green: 0.92, blue: 0.84)       // bone nut / ink
    static let haze = Color(red: 0.62, green: 0.54, blue: 0.45)        // dim label text

    // The single resonant accent — rosin amber, a string catching light.
    static let resonance = Color(red: 0.93, green: 0.62, blue: 0.24)
    static let resonanceHi = Color(red: 1.0, green: 0.78, blue: 0.42)
    static let resonanceDeep = Color(red: 0.74, green: 0.42, blue: 0.16)

    /// Voix (instrument) hues — each a different timbre of warm light, family-related so
    /// the canvas never looks garish. Used to tint strokes per instrument.
    static let voixColors: [Color] = [
        Color(red: 0.93, green: 0.62, blue: 0.24), // Corde — rosin amber
        Color(red: 0.58, green: 0.78, blue: 0.86), // Verre — cool glass
        Color(red: 0.78, green: 0.74, blue: 0.40), // Anche — reed ochre
        Color(red: 0.86, green: 0.66, blue: 0.78), // Cloche — bell rose
    ]

    static func voixColor(_ i: Int) -> Color { voixColors[i % voixColors.count] }

    // Type — SF Pro Rounded for the warm, hand-finished workshop feel; serif touch
    // is carried by the wordmark only.
    static func display(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    // MARK: - UIKit mirrors (for the Core Graphics canvas)

    static let uiLine = UIColor(red: 0.32, green: 0.25, blue: 0.19, alpha: 1)
    static let uiResonance = UIColor(red: 0.93, green: 0.62, blue: 0.24, alpha: 1)
    static let uiResonanceHi = UIColor(red: 1.0, green: 0.78, blue: 0.42, alpha: 1)

    static let uiVoixColors: [UIColor] = [
        UIColor(red: 0.93, green: 0.62, blue: 0.24, alpha: 1), // Corde
        UIColor(red: 0.58, green: 0.78, blue: 0.86, alpha: 1), // Verre
        UIColor(red: 0.78, green: 0.74, blue: 0.40, alpha: 1), // Anche
        UIColor(red: 0.86, green: 0.66, blue: 0.78, alpha: 1), // Cloche
    ]

    static func uiVoix(_ i: Int) -> UIColor { uiVoixColors[((i % uiVoixColors.count) + uiVoixColors.count) % uiVoixColors.count] }
}
