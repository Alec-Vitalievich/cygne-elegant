import Foundation

/// Puts together a flow from the library for one body area, or a bit of each, and the minutes someone has.
enum QuickFlow {
    static let areas: [BodyArea] = [.upper, .lower, .back]
    static let minutes = [3, 5, 10, 15]

    /// Everyday stretches only. Splits, bridges and big backbends are left for people to choose themselves.
    /// The order goes from standing, through kneeling and sitting, to lying down, so there is little getting up and down.
    static let poses: [Pose] = [
        .legSwings, .neck, .shoulder, .triceps, .wrist, .swanArms, .reach, .sideBend, .calf, .quad, .standingFold,
        .downDog, .catCow, .puppy, .child, .lunge, .foldLunge,
        .seatedSide, .seatedTwist, .butterfly, .seatedHamstring,
        .sphinx, .openBook, .kneeChest, .hamstring, .figureFour, .supineTwist, .reclinedButterfly
    ]

    /// The same variation always gives the same stretches.
    static func make(area: BodyArea?, minutes: Int, variation: Int = 0) -> Routine {
        let budget = minutes * 60
        var routine = Routine(name: title(area, minutes: minutes), subtitle: "Put together for today", symbol: "sparkles", emoji: "🦢", steps: [], prepareSeconds: 5, restSeconds: 5)
        for step in candidates(area, variation: variation) {
            var longer = routine
            longer.steps.append(step)
            guard longer.steps.count <= 3 || longer.totalSeconds <= budget else { continue }
            routine = longer
        }
        let order = Dictionary(uniqueKeysWithValues: poses.enumerated().map { ($1, $0) })
        routine.steps.sort { (order[$0.pose] ?? 0) < (order[$1.pose] ?? 0) }
        return TimeFit(routine, minutes: minutes)?.routine ?? routine
    }

    /// Whether another variation can hold different stretches.
    static func hasOthers(_ routine: Routine, area: BodyArea?) -> Bool { routine.steps.count < pool(area).count }

    /// The next variation that differs from this one, and its number.
    static func another(after routine: Routine, area: BodyArea?, minutes: Int, variation: Int) -> (routine: Routine, variation: Int) {
        for next in (variation + 1)...(variation + 20) {
            let other = make(area: area, minutes: minutes, variation: next)
            if other.steps.map(\.pose) != routine.steps.map(\.pose) { return (other, next) }
        }
        return (routine, variation)
    }

    static func pool(_ area: BodyArea?) -> [StretchStep] {
        Catalog.steps(poses).filter { area == nil || $0.area == area }
    }

    private static func title(_ area: BodyArea?, minutes: Int) -> String {
        "\(area?.rawValue ?? "A bit of everything") · \(countText(minutes, "minute"))"
    }

    private static func candidates(_ area: BodyArea?, variation: Int) -> [StretchStep] {
        var dice = Dice(seed: UInt64(truncatingIfNeeded: variation))
        guard area == nil else { return dice.shuffle(pool(area)) }
        // One from each area in turn, so none is left out of a short flow.
        var piles = areas.map { dice.shuffle(pool($0)) } + [pool(.fullBody)]
        var mixed: [StretchStep] = []
        while piles.contains(where: { !$0.isEmpty }) {
            for index in piles.indices where !piles[index].isEmpty { mixed.append(piles[index].removeFirst()) }
        }
        return mixed
    }

    /// A small repeatable shuffle.
    private struct Dice {
        private var state: UInt64
        init(seed: UInt64) { state = seed }
        private mutating func roll() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
        mutating func shuffle(_ steps: [StretchStep]) -> [StretchStep] {
            var copy = steps
            for index in copy.indices.dropFirst().reversed() { copy.swapAt(index, Int(roll() % UInt64(index + 1))) }
            return copy
        }
    }
}

extension AppData {
    /// The area that had clearly less time than another over the last four weeks. Nil without enough practice to tell.
    func leastPracticedArea(today: Date, calendar: Calendar) -> BodyArea? {
        let times = practiceByArea(days: 28, today: today, calendar: calendar).filter { QuickFlow.areas.contains($0.area) }.sorted { $0.seconds < $1.seconds }
        guard times.count == 3, times[2].seconds >= 300, times[0].seconds * 2 <= times[2].seconds, times[0].seconds < times[1].seconds else { return nil }
        return times[0].area
    }
}
