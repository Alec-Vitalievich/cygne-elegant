import Foundation

/// A routine someone would like to do on a day of the week. It repeats every week.
struct PlannedSession: Identifiable, Codable, Equatable {
    var id = UUID()
    /// 1 is Sunday, as in Calendar.
    var weekday: Int
    var routineID: UUID
}

struct PlanItem: Identifiable {
    let routine: Routine
    let done: Bool
    var id: UUID { routine.id }
}

struct PlanDay: Identifiable {
    /// The start of the day.
    let date: Date
    let weekday: Int
    let isToday: Bool
    let items: [PlanItem]
    var id: Date { date }
    var isDone: Bool { !items.isEmpty && items.allSatisfy(\.done) }
    var summary: String {
        guard !items.isEmpty else { return "Nothing planned" }
        return items.map { $0.routine.name + ($0.done ? ", done" : "") }.joined(separator: ". ")
    }
}

extension SessionRecord {
    // Before 2.8 the journal only kept names. A shared name cannot identify a routine.
    func belongs(to routine: Routine, uniqueName: Bool) -> Bool {
        if let routineID { return routineID == routine.id }
        return uniqueName && routineName == routine.name
    }
}

enum WeekPlan {
    /// 1–7 from the first day of the week on the phone.
    static func weekdays(_ calendar: Calendar) -> [Int] { (0..<7).map { ($0 + calendar.firstWeekday - 1) % 7 + 1 } }

    /// Use a half-open interval so midnight belongs only to the new week.
    static func sessions(_ history: [SessionRecord], in week: DateInterval) -> [SessionRecord] {
        history.filter { $0.counts && $0.date >= week.start && $0.date < week.end }
    }

    /// The seven days of the week that holds this date, with what is planned and done on each.
    static func days(_ data: AppData, today: Date, calendar: Calendar) -> [PlanDay] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: today) else { return [] }
        let routines = Dictionary(data.routines.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let recent = sessions(data.history, in: week)
        let names = data.routineNameCounts
        let first = calendar.startOfDay(for: week.start)
        return (0..<7).compactMap { offset in
            guard let next = calendar.date(byAdding: .day, value: offset, to: first) else { return nil }
            let date = calendar.startOfDay(for: next), weekday = calendar.component(.weekday, from: next)
            let records = recent.filter { calendar.isDate($0.date, inSameDayAs: next) }
            let items = data.plan.filter { $0.weekday == weekday }.compactMap { planned -> PlanItem? in
                guard let routine = routines[planned.routineID] else { return nil }
                let unique = names[routine.name] == 1
                let done = records.contains { $0.belongs(to: routine, uniqueName: unique) }
                return PlanItem(routine: routine, done: done)
            }
            return PlanDay(date: date, weekday: weekday, isToday: calendar.isDate(next, inSameDayAs: today), items: items)
        }
    }
}

extension AppData {
    var routineNameCounts: [String: Int] { Dictionary(routines.map { ($0.name, 1) }, uniquingKeysWith: +) }
    /// The sessions that count for this routine.
    func sessions(of routine: Routine) -> [SessionRecord] {
        let unique = routineNameCounts[routine.name] == 1
        return history.filter { $0.counts && $0.belongs(to: routine, uniqueName: unique) }
    }
    /// "Done 3 times, last on 12 Dec 2026". Nil before the first session that counts.
    func doneText(_ routine: Routine, today: Date, calendar: Calendar) -> String? {
        let dates = sessions(of: routine).map(\.date)
        guard let last = dates.max() else { return nil }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
        let day = calendar.isDate(last, inSameDayAs: today) ? "today"
            : yesterday.map { calendar.isDate(last, inSameDayAs: $0) } == true ? "yesterday"
            : "on " + last.formatted(date: .abbreviated, time: .omitted)
        return dates.count == 1 ? "Done once, \(day)" : "Done \(dates.count) times, last \(day)"
    }
    var flex: FlexibilityLog {
        get { flexibility ?? FlexibilityLog() }
        set { flexibility = newValue }
    }
    var plan: [PlannedSession] {
        get { weeklyPlan ?? [] }
        set { weeklyPlan = newValue }
    }
    /// Leaves out routines that no longer exist, impossible days and the same routine twice on one day.
    func cleanedPlan() -> [PlannedSession] {
        let known = Set(routines.map(\.id))
        var kept: [PlannedSession] = []
        for item in plan where known.contains(item.routineID) && (1...7).contains(item.weekday) {
            if !kept.contains(where: { $0.id == item.id || ($0.weekday == item.weekday && $0.routineID == item.routineID) }) { kept.append(item) }
        }
        return kept
    }
}
