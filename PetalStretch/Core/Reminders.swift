import Foundation

/// One reminder. With a day it comes once. Without, it repeats every week, or every day when it has no weekday either.
struct Reminder: Equatable {
    static let prefix = "petal.daily"
    /// 1 is Sunday, as in Calendar.
    var weekday: Int?
    /// Year, month and day.
    var day: DateComponents?
    var hour: Int
    var minute: Int
    var words: String

    var repeats: Bool { day == nil }
    var id: String {
        if let day { return "\(Self.prefix).on.\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)" }
        return Self.prefix + (weekday.map { ".\($0)" } ?? "")
    }
    /// Everything about it, to tell whether the one that is waiting still fits.
    var summary: String { "\(id) \(hour):\(minute) \(words)" }
    var time: DateComponents {
        var parts = day ?? DateComponents(weekday: weekday)
        parts.hour = hour
        parts.minute = minute
        return parts
    }
}

extension AppData {
    var reminders: [Reminder] { reminders(now: Date(), calendar: .current) }

    /// The reminders the settings and the weekly plan ask for. Planned-only reminders pause when the plan is empty.
    /// Today’s is left out once its stretching is done.
    func reminders(now: Date, calendar: Calendar) -> [Reminder] {
        guard preferences.reminderEnabled else { return [] }
        let hour = preferences.reminderHour, minute = preferences.reminderMinute
        let planned = preferences.remindOnPlannedDays == true ? cleanedPlan() : []
        if preferences.remindOnPlannedDays == true && planned.isEmpty { return [] }
        func time(_ weekday: Int) -> (Int, Int) {
            guard !planned.isEmpty, let value = preferences.weekdayMinutes?[weekday],
                  (0..<1440).contains(value) else { return (hour, minute) }
            return (value / 60, value % 60)
        }
        let everyDay = Reminder(hour: hour, minute: minute, words: "Your stretching routine is ready whenever you are.")
        let today = calendar.component(.weekday, from: now)
        let stillToCome = time(today) > (calendar.component(.hour, from: now), calendar.component(.minute, from: now))
        let done = history.filter { $0.counts && calendar.isDate($0.date, inSameDayAs: now) }

        let weekly: [Reminder]
        let todayIsDone: Bool
        if planned.isEmpty {
            todayIsDone = !done.isEmpty
            guard stillToCome && todayIsDone else { return [everyDay] }
            weekly = (1...7).map { var reminder = everyDay; reminder.weekday = $0; return reminder }
        } else {
            weekly = (1...7).compactMap { weekday in
                let names = planned.filter { $0.weekday == weekday }.compactMap { item in routines.first { $0.id == item.routineID }?.name }
                guard let first = names.first else { return nil }
                let words = names.count == 1 ? first : names.count == 2 ? "\(first) and \(names[1])" : "\(first) and \(names.count - 1) more"
                return Reminder(weekday: weekday, hour: time(weekday).0, minute: time(weekday).1, words: "Planned for today: \(words).")
            }
            let forToday = planned.filter { $0.weekday == today }.compactMap { item in routines.first { $0.id == item.routineID } }
            todayIsDone = !forToday.isEmpty && forToday.allSatisfy { routine in
                let unique = routines.filter { $0.name == routine.name }.count == 1
                return done.contains { $0.belongs(to: routine, uniqueName: unique) }
            }
        }
        guard stillToCome && todayIsDone else { return weekly }
        // A repeating reminder can’t skip one day. The next four weeks stand in for it until the app is opened on another day.
        return weekly.flatMap { reminder -> [Reminder] in
            guard reminder.weekday == today else { return [reminder] }
            return (1...4).compactMap { week in
                guard let date = calendar.date(byAdding: .day, value: 7 * week, to: now) else { return nil }
                var once = reminder
                once.weekday = nil
                once.day = calendar.dateComponents([.year, .month, .day], from: date)
                return once
            }
        }
    }
}
