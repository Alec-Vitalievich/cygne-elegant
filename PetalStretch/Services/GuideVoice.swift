import AVFoundation

/// Says a session’s cues with the recorded voice. The iPhone’s voice says anything that isn’t recorded,
/// such as a name you’ve written yourself, so one cue never mixes the two.
@MainActor
final class GuideVoice: NSObject, AVAudioPlayerDelegate {
    private let speech = AVSpeechSynthesizer()
    private var players: [AVAudioPlayer] = []

    func say(_ words: [String], preferences: Preferences, iPhoneVoice: AVSpeechSynthesisVoice?, remaining: TimeInterval? = nil) {
        stop()
        guard !words.isEmpty else { return }
        if preferences.usesRecordedVoice && play(words, speed: preferences.speechRate, remaining: remaining) { return }
        guard let iPhoneVoice else { return }
        speech.speak(EnglishVoice.utterance(words.joined(separator: " "), voice: iPhoneVoice, rate: preferences.speechRate))
    }

    func stop() {
        speech.stopSpeaking(at: .immediate)
        players.forEach { $0.stop() }
        players = []
    }

    /// Plays the clips one after the other. Says nothing and returns false unless every clip is there.
    private func play(_ words: [String], speed: Double?, remaining: TimeInterval?) -> Bool {
        let clips = words.compactMap { text in
            Bundle.main.url(forResource: SpokenCue.clip(text), withExtension: "m4a", subdirectory: "Voice").flatMap { try? AVAudioPlayer(contentsOf: $0) }
        }
        guard let first = clips.first, clips.count == words.count else { return false }
        if let remaining, words.count > 1,
           !SpokenCue.fits(durations: clips.map(\.duration), speed: speed, remaining: remaining) {
            return play(["Rest."], speed: speed, remaining: remaining)
        }
        let rate = SpokenCue.playbackRate(speed)
        for clip in clips {
            clip.enableRate = true
            clip.rate = Float(rate)
            clip.volume = 0.86
            clip.delegate = self
            clip.prepareToPlay()
        }
        players = clips
        guard first.play() else { stop(); return false }
        return true
    }

    /// Each clip starts when the one before it ends. A start time set with play(atTime:) shifts when the speed isn’t 1.
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let ended = ObjectIdentifier(player)
        Task { @MainActor in
            // Anything stopped or replaced has already left the list.
            guard let current = players.first, ObjectIdentifier(current) == ended else { return }
            players.removeFirst()
            players.first?.play()
        }
    }
}
