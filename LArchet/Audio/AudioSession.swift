import AVFoundation

enum AudioSession {
    /// Low-latency playback configuration for the live synth. Mixes politely with other
    /// audio and asks for a short IO buffer so the Pencil-to-sound gesture feels immediate.
    static func activatePlayback() {
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try s.setPreferredIOBufferDuration(0.005)
            try s.setActive(true)
        } catch {
            Log.audio.error("activatePlayback failed: \(error.localizedDescription)")
        }
    }
}
