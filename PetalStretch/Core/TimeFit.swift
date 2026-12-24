import Foundation

/// One session's version of a routine, fitted to the minutes someone has.
/// Only the rounds and hold times change, and nothing here is ever saved.
struct TimeFit {
    enum Outcome { case fits, tooShort, tooLong }
    let outcome: Outcome
    let routine: Routine
    private let budget: Int
    /// Time left over at the end. Long rests can make this a while, as nothing in between fits.
    var spareSeconds: Int { max(0, budget - routine.totalSeconds) }

    static let minutes = 1...120
    private static let shortestHold = 10
    private static let longestHold = 120
    private static let extraRounds = 2
    private static let fullScale = 10_000

    /// Returns nil for a routine that can't be started as it is.
    init?(_ original: Routine, minutes: Int) {
        guard original.validationError == nil else { return nil }
        let budget = min(max(minutes, 0), Self.minutes.upperBound) * 60
        self.budget = budget
        let shortest = Self.shortest(original), longest = Self.longest(original)
        if shortest.totalSeconds > budget { outcome = .tooShort; routine = shortest; return }
        if longest.totalSeconds <= budget {
            outcome = longest.totalSeconds == budget ? .fits : .tooLong
            routine = longest
            return
        }
        let versions = (1...Self.maxRounds(original)).compactMap { Self.version(of: original, rounds: $0, budget: budget) }
        let fullest = versions.map(\.totalSeconds).max() ?? 0
        // Several round counts can come about equally close. Keep the one whose holds
        // changed least, so rounds take up the difference before hold times do.
        let close = versions.filter { $0.totalSeconds >= fullest - 30 }
        outcome = .fits
        routine = close.min { left, right in
            let a = Self.holdChange(left, original), b = Self.holdChange(right, original)
            return a != b ? a < b : abs(left.rounds - original.rounds) < abs(right.rounds - original.rounds)
        } ?? shortest
    }

    /// Up to five round numbers of minutes this routine can fill, nearest to its usual length.
    static func choices(for original: Routine) -> [Int] {
        guard original.validationError == nil else { return [] }
        let shortest = Self.shortest(original).totalSeconds, longest = Self.longest(original).totalSeconds
        let usual = Double(original.totalSeconds)
        func distance(_ minutes: Int) -> Double { abs(log(Double(minutes * 60) / usual)) }
        let possible = [1, 2, 3, 5, 8, 10, 15, 20, 25, 30, 45, 60, 75, 90, 105, 120].filter {
            (shortest...longest).contains($0 * 60) && $0 * 60 != original.totalSeconds
        }
        guard !possible.isEmpty else { return [(shortest + 59) / 60] }
        return possible.sorted { distance($0) < distance($1) }.prefix(5).sorted()
    }

    static func shortest(_ original: Routine) -> Routine {
        var copy = original
        copy.rounds = 1
        for index in copy.steps.indices { copy.steps[index].seconds = range(original.steps[index].seconds).lowerBound }
        return copy
    }

    /// Can pass the two-hour limit for a long routine. It is only offered when it fits the time chosen.
    private static func longest(_ original: Routine) -> Routine {
        var copy = original
        copy.rounds = maxRounds(original)
        for index in copy.steps.indices { copy.steps[index].seconds = range(original.steps[index].seconds).upperBound }
        return copy
    }

    private static func maxRounds(_ original: Routine) -> Int { min(10, original.rounds + extraRounds) }

    /// At most double a hold, stopping at two minutes. Holds already outside the usual range keep their own time as the limit.
    private static func range(_ seconds: Int) -> ClosedRange<Int> {
        min(seconds, shortestHold)...max(seconds, min(seconds * 2, longestHold) / 5 * 5)
    }

    /// Hold times are multiples of five, or the time the person chose themselves.
    private static func hold(_ seconds: Int, scale: Int) -> Int {
        let wanted = seconds * scale / fullScale
        var value = wanted / 5 * 5
        if seconds <= wanted { value = max(value, seconds) }
        let limits = range(seconds)
        return min(max(value, limits.lowerBound), limits.upperBound)
    }

    private static func nextHold(after value: Int, original: Int) -> Int? {
        var next = (value / 5 + 1) * 5
        if value < original { next = min(next, original) }
        return next <= range(original).upperBound ? next : nil
    }

    private static func version(of original: Routine, rounds: Int, budget: Int) -> Routine? {
        var copy = original
        copy.rounds = rounds
        func apply(_ scale: Int) {
            for index in copy.steps.indices { copy.steps[index].seconds = hold(original.steps[index].seconds, scale: scale) }
        }
        apply(0)
        guard copy.totalSeconds <= budget else { return nil }
        var low = 0, high = 2 * fullScale
        while low < high {
            let middle = (low + high + 1) / 2
            apply(middle)
            if copy.totalSeconds <= budget { low = middle } else { high = middle - 1 }
        }
        apply(low)
        // Use up what rounding left over: at most one more notch each, nearest to its share first,
        // without letting a shorter stretch overtake a longer one.
        let notches = copy.steps.indices.compactMap { index -> (index: Int, next: Int, share: Double)? in
            let usual = original.steps[index].seconds
            guard let next = nextHold(after: copy.steps[index].seconds, original: usual) else { return nil }
            return (index, next, Double(next) / Double(usual))
        }.sorted { $0.share != $1.share ? $0.share < $1.share : $0.index < $1.index }
        var spare = budget - copy.totalSeconds
        for notch in notches {
            let step = copy.steps[notch.index]
            let cost = (notch.next - step.seconds) * (step.bothSides ? 2 : 1) * rounds
            let overtakes = copy.steps.indices.contains {
                original.steps[$0].seconds > original.steps[notch.index].seconds && copy.steps[$0].seconds < notch.next
            }
            guard cost <= spare, !overtakes else { continue }
            copy.steps[notch.index].seconds = notch.next
            spare -= cost
        }
        return copy
    }

    /// How far the holds in a round moved from the saved ones, in either direction. 1 is unchanged.
    private static func holdChange(_ version: Routine, _ original: Routine) -> Double {
        let new = Double(version.steps.reduce(0) { $0 + $1.totalHoldSeconds })
        let old = Double(original.steps.reduce(0) { $0 + $1.totalHoldSeconds })
        return max(new / old, old / new)
    }
}

extension Routine {
    /// "30s", or "20–45s" when the stretches have different times.
    var holdTimesText: String {
        let times = steps.map(\.seconds)
        guard let low = times.min(), let high = times.max() else { return "0s" }
        return low == high ? "\(low)s" : "\(low)–\(high)s"
    }
}
