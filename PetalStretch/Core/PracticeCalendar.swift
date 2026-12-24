import Foundation

/// One day in the practice calendar.
struct PracticeDay: Identifiable, Equatable {
    /// The start of the day.
    let date: Date
    let number: Int
    /// All time spent stretching, like the other minutes in Your progress.
    var seconds = 0
    /// Sessions long enough to count, like the streak and the weekly goal.
    var sessions = 0
    let isToday: Bool
    let isFuture: Bool
    var id: Date { date }
    /// Nothing without a session that counts, then one to three for more minutes.
    var hearts: Int {
        guard sessions > 0 else { return 0 }
        return seconds < 300 ? 1 : seconds < 900 ? 2 : 3
    }
    /// Says in words what the calendar shows, for VoiceOver and for the day’s heading.
    var summary: String {
        guard seconds > 0 else { return "No practice" }
        return sessions == 0 ? practiceText(seconds) + ", a short session" : practiceText(seconds) + ", " + countText(sessions, "session")
    }
}

/// A month laid out in the calendar the phone uses, from its own first day of the week.
struct PracticeMonth {
    let start: Date
    let days: [PracticeDay]
    /// Rows of seven. Days outside the month are nil.
    let weeks: [[PracticeDay?]]
    /// Short names for the seven columns, in the phone’s own style.
    let weekdays: [String]
    let isCurrent: Bool
    let previous: Date
    /// Nil in the current month, so there is no way into the future.
    let next: Date?

    var seconds: Int { days.reduce(0) { $0 + $1.seconds } }
    var sessions: Int { days.reduce(0) { $0 + $1.sessions } }
    var practiceDays: Int { days.filter { $0.sessions > 0 }.count }
    var summary: String {
        guard seconds > 0 else { return isCurrent ? "Nothing here yet this month." : "A quiet month." }
        return [practiceText(seconds), countText(sessions, "session"), countText(practiceDays, "practice day")].joined(separator: " · ")
    }

    init?(containing date: Date, history: [SessionRecord], today: Date, calendar: Calendar) {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return nil }
        let todayStart = calendar.startOfDay(for: today)
        var days: [PracticeDay] = []
        // Step from day to day, as clock changes make some days 23 or 25 hours long.
        var day = calendar.startOfDay(for: month.start)
        while day < month.end {
            days.append(PracticeDay(date: day, number: calendar.component(.day, from: day), isToday: day == todayStart, isFuture: day > todayStart))
            guard let following = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            let next = calendar.startOfDay(for: following)
            guard next > day else { break }
            day = next
        }
        guard let first = days.first else { return nil }
        let positions = Dictionary(uniqueKeysWithValues: days.enumerated().map { ($1.date, $0) })
        for record in history where record.date >= month.start && record.date < month.end {
            guard let index = positions[calendar.startOfDay(for: record.date)] else { continue }
            days[index].seconds += max(0, record.practicedSeconds)
            if record.counts { days[index].sessions += 1 }
        }

        let blanks = (calendar.component(.weekday, from: first.date) - calendar.firstWeekday + 7) % 7
        var cells: [PracticeDay?] = Array(repeating: nil, count: blanks) + days.map { Optional($0) }
        while cells.count % 7 != 0 { cells.append(nil) }
        let initials = calendar.veryShortStandaloneWeekdaySymbols
        self.start = month.start
        self.days = days
        weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
        weekdays = initials.indices.map { initials[($0 + calendar.firstWeekday - 1) % initials.count] }
        isCurrent = month.start <= today && today < month.end
        previous = month.start.addingTimeInterval(-1)
        next = month.end <= today ? month.end : nil
    }
}

/// Days in a row with a session that counts, up to today, or to yesterday while today is still open.
func practiceStreak(_ history: [SessionRecord], today: Date, calendar: Calendar) -> Int {
    let days = Set(history.filter(\.counts).map { calendar.startOfDay(for: $0.date) })
    // A clock change can skip midnight, so find the start of each day again.
    func dayBefore(_ day: Date) -> Date { calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: day)!) }
    var day = calendar.startOfDay(for: today)
    if !days.contains(day) { day = dayBefore(day) }
    var count = 0
    while days.contains(day) { count += 1; day = dayBefore(day) }
    return count
}

/// "45 seconds" or "12 minutes", in full so VoiceOver reads it well.
func practiceText(_ seconds: Int) -> String {
    seconds < 60 ? countText(max(0, seconds), "second") : countText(seconds / 60, "minute")
}

func countText(_ count: Int, _ noun: String) -> String { "\(count) \(noun)\(count == 1 ? "" : "s")" }
