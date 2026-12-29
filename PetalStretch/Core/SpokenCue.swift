import Foundation

/// The recorded voice covers the app’s own words and every move in Discover.
/// Clips are in Resources/Voice and are named after the words they say.
enum SpokenCue {
    /// What to say as each part of a session starts. Each piece is one clip.
    static func words(for phase: SessionPhase) -> [String] {
        words(for: phase, remaining: Double(phase.seconds))
    }
    static func words(for phase: SessionPhase, remaining: TimeInterval) -> [String] {
        guard remaining >= 0.8 else { return [] }
        switch phase.kind {
        case .prepare: return ["Get ready."]
        case .rest:
            guard remaining >= 3.9 else { return ["Rest."] }
            return ["Up next.", sentence(phase.step?.name ?? "your next move", phase.side)]
        case .hold: return [sentence(phase.title, phase.side)]
        }
    }
    static func playbackRate(_ speed: Double?) -> Double {
        min(1.2, max(0.8, (speed ?? 0.45) / 0.45))
    }

    /// Allow time for the player to switch clips. A short rest cue is preferable
    /// to cutting off the next move's name as the hold starts.
    static func fits(durations: [TimeInterval], speed: Double?, remaining: TimeInterval) -> Bool {
        durations.reduce(0, +) / playbackRate(speed) + 0.1 <= remaining
    }

    static let preview = ["Ready? Let’s begin.", "Forward fold lunge, left side."]

    private static func sentence(_ name: String, _ side: String?) -> String {
        name + (side.map { ", \($0.lowercased()) side" } ?? "") + "."
    }

    /// "Child’s pose, left side." is child-s-pose-left-side. Capitals, accents and punctuation don’t matter.
    static func clip(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
            .split { !($0.isLetter || $0.isNumber) }.joined(separator: "-")
    }
}
