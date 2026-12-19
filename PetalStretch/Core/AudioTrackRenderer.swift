import Foundation

/// Produces an audible ambient track with sample-positioned cues. The audio keeps
/// its timing when view refreshes are delayed or the display is locked.
enum AudioTrackRenderer {
    static let sampleRate = 8000

    static func render(plan: SessionPlan, preferences: Preferences) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("petal-session-\(UUID().uuidString).wav")
        let seconds = Int(plan.duration)
        let count = seconds * sampleRate
        var header = Data()
        func word(_ value: UInt16) { var little = value.littleEndian; withUnsafeBytes(of: &little) { header.append(contentsOf: $0) } }
        func long(_ value: UInt32) { var little = value.littleEndian; withUnsafeBytes(of: &little) { header.append(contentsOf: $0) } }
        header.append(contentsOf: "RIFF".utf8); long(UInt32(36 + count * 2)); header.append(contentsOf: "WAVEfmt ".utf8)
        long(16); word(1); word(1); long(UInt32(sampleRate)); long(UInt32(sampleRate * 2)); word(2); word(16)
        header.append(contentsOf: "data".utf8); long(UInt32(count * 2))
        try header.write(to: url)
        let file = try FileHandle(forWritingTo: url)
        var succeeded = false
        defer { try? file.close(); if !succeeded { try? FileManager.default.removeItem(at: url) } }
        try file.seekToEnd()
        // One-second, seamlessly repeating chord; all frequencies are whole hertz.
        let bed: [Double] = (0..<sampleRate).map { index in
            let t = Double(index) / Double(sampleRate)
            return 0.045 * sin(2 * .pi * 220 * t) + 0.025 * sin(2 * .pi * 330 * t) + 0.018 * sin(2 * .pi * 440 * t)
        }
        var ticks = Set<Int>()
        var bells = Set<Int>()
        if preferences.beeps {
            for phase in plan.phases {
                let end = Int(phase.end)
                bells.insert(end - 1)
                if preferences.countdown && phase.seconds >= 5 { ticks.insert(end - 3); ticks.insert(end - 2); ticks.insert(end - 1) }
            }
        }
        var cache: [Int: Data] = [:]
        for second in 0..<seconds {
            try Task.checkCancellation()
            let key = second % 8 | (ticks.contains(second) ? 8 : 0) | (bells.contains(second) ? 16 : 0) | (second == 0 ? 32 : 0) | (second == 1 ? 64 : 0) | (second == seconds - 1 ? 128 : 0)
            if let chunk = cache[key] { try file.write(contentsOf: chunk); continue }
            var data = Data(capacity: sampleRate * 2)
            for index in 0..<sampleRate {
                let local = Double(index) / Double(sampleRate)
                let t = Double(second) + local
                let fade = min(1, t / 1.5, (Double(seconds) - t) / 0.3)
                var value = bed[index] * (0.7 + 0.3 * sin(2 * .pi * t / 8)) * max(0, fade)
                if ticks.contains(second) && local < 0.10 { value += 0.21 * sin(2 * .pi * 880 * local) * sin(.pi * local / 0.10) }
                if bells.contains(second) && local >= 0.72 {
                    let b = local - 0.72
                    value += 0.30 * (sin(2 * .pi * 660 * b) + 0.45 * sin(2 * .pi * 990 * b)) * exp(-12 * b) * min(1, b * 200)
                }
                var sample = Int16(max(-1, min(1, value)) * 32760).littleEndian
                withUnsafeBytes(of: &sample) { data.append(contentsOf: $0) }
            }
            cache[key] = data
            try file.write(contentsOf: data)
        }
        succeeded = true
        return url
    }
}
