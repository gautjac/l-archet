import CoreHaptics
import Foundation

/// Core Haptics engine for L'Archet. On an iPad paired with **Apple Pencil Pro**, haptic
/// patterns play back *through the Pencil* (Apple routes supported haptics to the stylus),
/// so a drawn note buzzes in the hand like a string under the bow. On hardware without a
/// haptic engine (Simulator, finger-only iPad), every call degrades to a silent no-op.
final class Haptics {
    private var engine: CHHapticEngine?
    private var continuousPlayer: CHHapticAdvancedPatternPlayer?
    private(set) var supported = false

    init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            Log.pencil.info("Haptics unsupported on this hardware — running silent.")
            return
        }
        supported = true
        do {
            let e = try CHHapticEngine()
            e.isAutoShutdownEnabled = true
            e.resetHandler = { [weak self] in
                try? self?.engine?.start()
                self?.continuousPlayer = nil
            }
            e.stoppedHandler = { _ in }
            engine = e
        } catch {
            Log.pencil.error("CHHapticEngine init failed: \(error.localizedDescription)")
            supported = false
        }
    }

    func start() {
        guard supported else { return }
        try? engine?.start()
    }

    func stop() {
        try? continuousPlayer?.stop(atTime: 0)
        continuousPlayer = nil
        engine?.stop()
    }

    // MARK: - Discrete events

    /// A short, crisp "note struck" tick. Intensity/sharpness shape the bite.
    func pluck(intensity: Float = 0.8, sharpness: Float = 0.6) {
        guard supported, engine != nil else { return }
        let ev = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                .init(parameterID: .hapticIntensity, value: max(0, min(1, intensity))),
                .init(parameterID: .hapticSharpness, value: max(0, min(1, sharpness))),
            ],
            relativeTime: 0)
        play(events: [ev])
    }

    /// A soft confirmation buzz — used for squeeze toggles.
    func tock() { pluck(intensity: 0.55, sharpness: 0.2) }

    private func play(events: [CHHapticEvent]) {
        guard let engine else { return }
        do {
            try engine.start()
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
        } catch {
            Log.pencil.error("haptic play failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Continuous buzz (a sustained note's body)

    /// Begin a sustained haptic that lasts until `stopContinuous()`; this is the buzzing
    /// "string under the bow" while the Pencil draws a note.
    func startContinuous(intensity: Float = 0.5, sharpness: Float = 0.35) {
        guard supported, let engine else { return }
        do {
            try engine.start()
            let ev = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    .init(parameterID: .hapticIntensity, value: clamp(intensity)),
                    .init(parameterID: .hapticSharpness, value: clamp(sharpness)),
                ],
                relativeTime: 0, duration: 30)
            let pattern = try CHHapticPattern(events: [ev], parameters: [])
            let player = try engine.makeAdvancedPlayer(with: pattern)
            player.completionHandler = { [weak self] _ in self?.continuousPlayer = nil }
            try player.start(atTime: 0)
            continuousPlayer = player
        } catch {
            Log.pencil.error("continuous haptic start failed: \(error.localizedDescription)")
        }
    }

    /// Modulate the live sustained buzz to track pressure (intensity) and brightness
    /// (sharpness) as the Pencil moves.
    func updateContinuous(intensity: Float, sharpness: Float) {
        guard supported, let player = continuousPlayer else { return }
        let dyn = [
            CHHapticDynamicParameter(parameterID: .hapticIntensityControl,
                                     value: clamp(intensity), relativeTime: 0),
            CHHapticDynamicParameter(parameterID: .hapticSharpnessControl,
                                     value: clamp(sharpness), relativeTime: 0),
        ]
        try? player.sendParameters(dyn, atTime: 0)
    }

    func stopContinuous() {
        try? continuousPlayer?.stop(atTime: 0)
        continuousPlayer = nil
    }

    private func clamp(_ v: Float) -> Float { max(0, min(1, v)) }
}
