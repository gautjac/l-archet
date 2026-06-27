import SwiftUI

/// A slim bow glyph — the wordmark mark. A gently curved stick with a taut hair line and a
/// resonant tip, drawn so it reads at small sizes.
struct BowGlyph: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                // The stick (wood) — a slight bow curve.
                Path { p in
                    p.move(to: CGPoint(x: w * 0.10, y: h * 0.82))
                    p.addQuadCurve(to: CGPoint(x: w * 0.90, y: h * 0.18),
                                   control: CGPoint(x: w * 0.40, y: h * 0.30))
                }
                .stroke(LinearGradient(colors: [Theme.maple, Theme.spruce],
                                       startPoint: .bottomLeading, endPoint: .topTrailing),
                        style: StrokeStyle(lineWidth: max(1.4, w * 0.07), lineCap: .round))
                // The hair (taut, straight) — the resonant line.
                Path { p in
                    p.move(to: CGPoint(x: w * 0.12, y: h * 0.78))
                    p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.22))
                }
                .stroke(Theme.resonance,
                        style: StrokeStyle(lineWidth: max(0.8, w * 0.035), lineCap: .round))
                // Tip ember.
                Circle()
                    .fill(Theme.resonanceHi)
                    .frame(width: w * 0.14, height: w * 0.14)
                    .position(x: w * 0.90, y: h * 0.18)
                    .shadow(color: Theme.resonance.opacity(0.8), radius: w * 0.12)
            }
        }
    }
}

/// A live level meter — a small row of bars that lights amber with the sound.
struct LevelMeter: View {
    var level: Float
    var tint: Color
    private let bars = 7

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<bars, id: \.self) { i in
                let threshold = Float(i + 1) / Float(bars)
                let on = level >= threshold * 0.85
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(on ? tint : Theme.line.opacity(0.5))
                    .frame(height: CGFloat(6 + i * 3))
                    .shadow(color: on ? tint.opacity(0.8) : .clear, radius: on ? 4 : 0)
                    .animation(.easeOut(duration: 0.08), value: on)
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

/// A voix selector chip — a coloured pill that lights when selected.
struct VoixChip: View {
    let voix: Voix
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let color = Theme.voixColor(voix.colorIndex)
        Button(action: action) {
            HStack(spacing: 7) {
                Circle()
                    .fill(color)
                    .frame(width: 9, height: 9)
                    .shadow(color: selected ? color : .clear, radius: 5)
                Text(voix.displayName)
                    .font(Theme.display(15, selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Theme.ivory : Theme.haze)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(selected ? color.opacity(0.18) : Theme.groundDeep.opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(selected ? color.opacity(0.8) : Theme.line.opacity(0.5),
                            lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// First-launch onboarding — a single calm card that explains the gesture vocabulary,
/// in French first.
struct OnboardingView: View {
    let dismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 22) {
                BowGlyph().frame(width: 56, height: 56)
                Text("L'Archet")
                    .font(Theme.serif(34, .medium))
                    .foregroundStyle(Theme.ivory)
                Text(L("Un instrument qu'on joue en dessinant.",
                       "An instrument you play by drawing."))
                    .font(Theme.display(17))
                    .foregroundStyle(Theme.spruce)
                    .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 14) {
                    row("pencil.tip", L("Dessine pour jouer", "Draw to play"),
                        L("La position donne la note, la pression le volume.",
                          "Position sets the note, pressure the volume."))
                    row("rotate.3d", L("Roule le crayon", "Roll the pencil"),
                        L("La rotation du barillet ajoute un vibrato.",
                          "Barrel roll adds vibrato."))
                    row("hand.pinch", L("Pince l'Apple Pencil Pro", "Squeeze Apple Pencil Pro"),
                        L("Change de voix d'un seul geste.",
                          "Switch voice in one gesture."))
                    row("hand.point.up.left", L("Survole pour prévisualiser", "Hover to preview"),
                        L("La note apparaît avant même de toucher.",
                          "The note appears before you touch."))
                }
                .padding(.vertical, 4)

                Button(action: dismiss) {
                    Text(L("Commencer", "Begin"))
                        .font(Theme.display(18, .semibold))
                        .foregroundStyle(Theme.groundDeep)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(Theme.resonance))
                }
                .buttonStyle(.plain)
            }
            .padding(30)
            .frame(maxWidth: 440)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Theme.panel)
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Theme.line, lineWidth: 1))
                    .shadow(color: .black.opacity(0.6), radius: 40, y: 16)
            )
            .padding(28)
        }
    }

    private func row(_ icon: String, _ title: String, _ sub: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Theme.resonance)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.display(16, .semibold))
                    .foregroundStyle(Theme.ivory)
                Text(sub)
                    .font(Theme.display(13))
                    .foregroundStyle(Theme.haze)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
