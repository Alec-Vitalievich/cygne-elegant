import Foundation

/// Holds that grow slowly, a few seconds at a time and only when asked.
extension Routine {
    static let growth = 5
    private static let longestGrown = 120
    /// This routine with each hold a little longer, up to two minutes. Nil when nothing can grow.
    var grown: Routine? {
        var copy = self
        for index in copy.steps.indices where copy.steps[index].seconds < Self.longestGrown {
            copy.steps[index].seconds = min(Self.longestGrown, copy.steps[index].seconds + Self.growth)
        }
        return copy != self && copy.validationError == nil ? copy : nil
    }
}

extension AppData {
    static let sessionsBeforeLonger = 4
    /// The longer version, once the routine was finished a few times with its own hold times
    /// and none of the latest sessions felt uncomfortable.
    func readyForLonger(_ routine: Routine) -> Routine? {
        let unique = routines.filter { $0.name == routine.name }.count == 1
        let done = history.filter {
            $0.counts && $0.complete && $0.fittedSeconds == nil && $0.belongs(to: routine, uniqueName: unique) && $0.date > routine.holdsSince ?? .distantPast
        }.sorted { $0.date > $1.date }.prefix(Self.sessionsBeforeLonger)
        guard done.count == Self.sessionsBeforeLonger, !done.contains(where: { $0.feeling == "Uncomfortable" }) else { return nil }
        return routine.grown
    }
}

struct AreaPractice: Identifiable, Equatable {
    let area: BodyArea
    let seconds: Int
    var id: BodyArea { area }
    var text: String { seconds == 0 ? "None" : practiceText(seconds) }
}

extension SessionClock {
    /// Time in each body area, without rests or skipped time.
    var areaSeconds: [String: Int] {
        var totals: [String: TimeInterval] = [:]
        for phase in plan.phases {
            guard let area = phase.step?.area, let held = heldByPhase[phase.id], held > 0 else { continue }
            totals[area.rawValue, default: 0] += held
        }
        return totals.mapValues { Int($0.rounded()) }.filter { $0.value > 0 }
    }
}

extension AppData {
    /// Every area over the last days, today included. Empty until a session has recorded its areas.
    func practiceByArea(days: Int, today: Date, calendar: Calendar) -> [AreaPractice] {
        guard let first = calendar.date(byAdding: .day, value: 1 - days, to: calendar.startOfDay(for: today)) else { return [] }
        let recorded = history.filter { $0.date >= first }.compactMap(\.areaSeconds)
        guard recorded.contains(where: { !$0.isEmpty }) else { return [] }
        return BodyArea.allCases.map { area in AreaPractice(area: area, seconds: recorded.reduce(0) { $0 + max(0, $1[area.rawValue] ?? 0) }) }
    }
}
