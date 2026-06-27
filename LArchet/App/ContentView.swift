import SwiftUI

struct ContentView: View {
    @Environment(Performance.self) private var perf
    @State private var clearToken = 0
    @State private var showControls = true
    @State private var squeezeFlash = false
    @State private var didOnboard = UserDefaults.standard.bool(forKey: "didOnboard")

    var body: some View {
        ZStack {
            // The bench: a deep wood gradient with a faint center vignette.
            backdrop

            // The expressive canvas fills everything.
            CanvasRepresentable(performance: perf,
                                clearToken: clearToken,
                                onSqueeze: { flashSqueeze() })
                .ignoresSafeArea()

            // HUD overlays.
            VStack(spacing: 0) {
                topBar
                Spacer()
                if showControls { controlRail.transition(.move(edge: .bottom).combined(with: .opacity)) }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 18)

            if squeezeFlash { squeezeBanner }

            if !didOnboard { OnboardingView(dismiss: dismissOnboarding) }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: showControls)
        .animation(.easeOut(duration: 0.25), value: squeezeFlash)
    }

    // MARK: - Backdrop

    private var backdrop: some View {
        ZStack {
            LinearGradient(colors: [Theme.groundDeep, Theme.ground],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Theme.panel.opacity(0.5), .clear],
                           center: .center, startRadius: 40, endRadius: 700)
        }
        .ignoresSafeArea()
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(alignment: .center) {
            wordmark
            Spacer()
            hoverReadout
            Spacer()
            HStack(spacing: 12) {
                LevelMeter(level: perf.synth.level, tint: Theme.voixColor(perf.currentVoix.colorIndex))
                    .frame(width: 54, height: 26)
                iconButton(showControls ? "slider.horizontal.3" : "slider.horizontal.below.rectangle") {
                    showControls.toggle()
                }
                iconButton("trash") { clearToken += 1 }
            }
        }
    }

    private var wordmark: some View {
        HStack(spacing: 9) {
            BowGlyph()
                .frame(width: 26, height: 26)
            Text("L'Archet")
                .font(Theme.serif(22, .medium))
                .foregroundStyle(Theme.ivory)
        }
    }

    private var hoverReadout: some View {
        Group {
            if perf.hoverActive && !perf.hoverNote.isEmpty {
                Text(perf.hoverNote)
                    .font(Theme.mono(15, .semibold))
                    .foregroundStyle(Theme.resonanceHi)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(Capsule().fill(Theme.panel.opacity(0.85)))
                    .overlay(Capsule().stroke(Theme.resonance.opacity(0.4), lineWidth: 1))
                    .transition(.opacity)
            } else if !perf.synth.sounding.isEmpty {
                Text(perf.synth.sounding)
                    .font(Theme.mono(15, .semibold))
                    .foregroundStyle(Theme.spruce)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: perf.hoverNote)
        .animation(.easeOut(duration: 0.15), value: perf.synth.sounding)
    }

    // MARK: - Control rail

    private var controlRail: some View {
        VStack(spacing: 16) {
            // Voix row.
            VStack(alignment: .leading, spacing: 8) {
                railLabel(L("Voix", "Voice"), trailing: L("ou pince l'Apple Pencil Pro", "or squeeze Apple Pencil Pro"))
                HStack(spacing: 10) {
                    ForEach(Array(Voix.all.enumerated()), id: \.element.id) { idx, v in
                        VoixChip(voix: v, selected: perf.voixIndex == idx) {
                            perf.voixIndex = idx
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 22) {
                // Key.
                VStack(alignment: .leading, spacing: 8) {
                    railLabel(L("Tonalité", "Key"))
                    Picker("", selection: bindingKey) {
                        ForEach(Key.all) { k in Text(k.displayName).tag(k.id) }
                    }
                    .pickerStyle(.menu).tint(Theme.spruce)
                    .frame(minWidth: 70, alignment: .leading)
                }
                // Scale.
                VStack(alignment: .leading, spacing: 8) {
                    railLabel(L("Gamme", "Scale"))
                    Picker("", selection: bindingScale) {
                        ForEach(Array(Scale.all.enumerated()), id: \.element.id) { i, s in
                            Text(s.displayName).tag(i)
                        }
                    }
                    .pickerStyle(.menu).tint(Theme.spruce)
                }
                // Octave span.
                VStack(alignment: .leading, spacing: 8) {
                    railLabel(L("Étendue", "Range"))
                    Stepper(value: bindingOctaves, in: 1...5) {
                        Text(L("\(perf.octaveSpan) oct.", "\(perf.octaveSpan) oct"))
                            .font(Theme.mono(14))
                            .foregroundStyle(Theme.ivory)
                    }
                    .tint(Theme.resonance)
                    .fixedSize()
                }
                Spacer()
                // Drone toggle.
                Toggle(isOn: bindingDrone) {
                    Text(L("Bourdon", "Drone"))
                        .font(Theme.display(15, .semibold))
                        .foregroundStyle(Theme.ivory)
                }
                .toggleStyle(.switch)
                .tint(Theme.resonance)
                .fixedSize()
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Theme.panel.opacity(0.92))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Theme.line.opacity(0.7), lineWidth: 1))
                .shadow(color: .black.opacity(0.5), radius: 24, y: 10)
        )
    }

    private func railLabel(_ text: String, trailing: String? = nil) -> some View {
        HStack(spacing: 8) {
            Text(text.uppercased())
                .font(Theme.display(11, .bold))
                .tracking(1.5)
                .foregroundStyle(Theme.haze)
            if let trailing {
                Text(trailing)
                    .font(Theme.display(10, .medium))
                    .foregroundStyle(Theme.haze.opacity(0.7))
            }
        }
    }

    private func iconButton(_ system: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.spruce)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Theme.panel.opacity(0.85)))
                .overlay(Circle().stroke(Theme.line.opacity(0.6), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Squeeze flash

    private var squeezeBanner: some View {
        VStack {
            Spacer()
            HStack(spacing: 10) {
                Image(systemName: "hand.pinch.fill")
                    .foregroundStyle(Theme.voixColor(perf.currentVoix.colorIndex))
                Text(perf.currentVoix.displayName)
                    .font(Theme.display(20, .semibold))
                    .foregroundStyle(Theme.ivory)
            }
            .padding(.horizontal, 24).padding(.vertical, 14)
            .background(Capsule().fill(Theme.panel.opacity(0.95)))
            .overlay(Capsule().stroke(Theme.voixColor(perf.currentVoix.colorIndex).opacity(0.6), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.5), radius: 18, y: 6)
            Spacer().frame(height: 150)
        }
        .allowsHitTesting(false)
    }

    private func flashSqueeze() {
        squeezeFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            squeezeFlash = false
        }
    }

    private func dismissOnboarding() {
        UserDefaults.standard.set(true, forKey: "didOnboard")
        didOnboard = true
    }

    // MARK: - Bindings

    private var bindingKey: Binding<Int> {
        Binding(get: { perf.keyIndex }, set: { perf.keyIndex = $0 })
    }
    private var bindingScale: Binding<Int> {
        Binding(get: { perf.scaleIndex }, set: { perf.scaleIndex = $0 })
    }
    private var bindingOctaves: Binding<Int> {
        Binding(get: { perf.octaveSpan }, set: { perf.octaveSpan = $0 })
    }
    private var bindingDrone: Binding<Bool> {
        Binding(get: { perf.drone }, set: { perf.drone = $0 })
    }
}
