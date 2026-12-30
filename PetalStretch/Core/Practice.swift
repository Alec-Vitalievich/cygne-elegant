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
        guard routine.hideProgression != true else { return nil }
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
        // Assign whole seconds once across the areas so the journal and breakdown agree.
        var whole = totals.mapValues { Int($0) }
        let order = totals.keys.sorted { a, b in
            let x = totals[a]! - Double(whole[a]!), y = totals[b]! - Double(whole[b]!)
            return x == y ? a < b : x > y
        }
        for key in order.prefix(max(0, loggedSeconds - whole.values.reduce(0, +))) { whole[key, default: 0] += 1 }
        return whole.filter { $0.value > 0 }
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

extension Routine {
    func updatingPractice(from old: Routine, now: Date = Date()) -> Routine {
        var result = self
        let same = rounds == old.rounds && grouped == old.grouped && steps.elementsEqual(old.steps) { a, b in
            a.id == b.id && a.name == b.name && a.area == b.area && a.pose == b.pose &&
                a.bothSides == b.bothSides && a.seconds == b.seconds
        }
        if !same { result.holdsSince = now }
        return result
    }

    var gentle: Routine {
        var copy = self
        for i in steps.indices { copy.steps[i].seconds = max(5, steps[i].seconds * 3 / 4) }
        return copy
    }
}

extension AppData {
    var allRoutines: [Routine] { routines + (deletedRoutines ?? []) }
    mutating func putAside(_ id: UUID) {
        guard let index = routines.firstIndex(where: { $0.id == id }) else { return }
        let item = routines.remove(at: index)
        deletedRoutines = [item] + (deletedRoutines ?? [])
        if weeklyPlan != nil { plan = cleanedPlan() }
    }
    mutating func resolveDeleted(_ id: UUID, restore: Bool) {
        guard let item = deletedRoutines?.first(where: { $0.id == id }),
              !routines.contains(where: { $0.id == id }) else { return }
        if restore { routines.append(item) }
        deletedRoutines?.removeAll { $0.id == id }
    }

    func monthSummary(_ date: Date, calendar: Calendar) -> [String] {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return [] }
        func inside(_ d: Date) -> Bool { d >= month.start && d < month.end }
        let records = history.filter { inside($0.date) }
        let days = Set(records.filter(\.counts).map { calendar.startOfDay(for: $0.date) })
        var lines = ["Active days \(days.count) · Sessions \(records.filter(\.counts).count) · \(durationText(records.reduce(0) { $0 + $1.practicedSeconds })) total"]
        for area in BodyArea.allCases {
            let seconds = records.reduce(0) { $0 + ($1.areaSeconds?[area.rawValue] ?? 0) }
            if seconds > 0 { lines.append("\(area.rawValue) · \(durationText(seconds))") }
        }
        for track in flex.tracks {
            let entries = flex.entries.filter { $0.trackID == track.id && inside($0.date) && $0.value != nil }
            for side in [nil, "Left", "Right"] as [String?] {
                if let latest = entries.filter({ $0.side == side }).max(by: { $0.date < $1.date }), let value = latest.value {
                    lines.append("\(track.name) \(side ?? "") · \(track.text(value))")
                }
            }
        }
        return lines
    }
}

extension AppData {
    /// A recovered partial and the resumed session are one journal entry.
    mutating func recordPractice(_ record: SessionRecord) -> SessionRecord? {
        var latest = record
        if let index = history.firstIndex(where: { $0.id == record.id }) {
            let old = history[index]
            guard !old.finished && record.practicedSeconds >= old.practicedSeconds else { return nil }
            latest.feeling = old.feeling
            latest.note = old.note
            history.remove(at: index)
        }
        history.insert(latest, at: 0)
        return latest
    }
}
