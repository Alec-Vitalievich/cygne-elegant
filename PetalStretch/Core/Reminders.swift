import Foundation

/// One repeating reminder. Without a weekday it comes every day.
struct Reminder: Equatable {
    /// 1 is Sunday, as in Calendar.
    var weekday: Int?
    var hour: Int
    var minute: Int
    var words: String
    var id: String { "petal.daily" + (weekday.map { ".\($0)" } ?? "") }
    var schedule: DateComponents { DateComponents(hour: hour, minute: minute, weekday: weekday) }
    func matches(id: String, schedule: DateComponents, repeats: Bool, words: String) -> Bool {
        repeats && id == self.id && words == self.words && schedule.weekday == weekday
            && schedule.hour == hour && schedule.minute == minute
    }
    static let allIDs = ["petal.daily"] + (1...7).map { "petal.daily.\($0)" }
}

extension AppData {
    /// The reminders the settings and the weekly plan ask for. Without a plan, planned days means every day.
    var reminders: [Reminder] {
        guard preferences.reminderEnabled else { return [] }
        let hour = preferences.reminderHour, minute = preferences.reminderMinute
        let planned = preferences.remindOnPlannedDays == true ? cleanedPlan() : []
        guard !planned.isEmpty else {
            return [Reminder(hour: hour, minute: minute, words: "Your stretching routine is ready whenever you are.")]
        }
        return (1...7).compactMap { weekday in
            let names = planned.filter { $0.weekday == weekday }.compactMap { item in routines.first { $0.id == item.routineID }?.name }
            guard let first = names.first else { return nil }
            let words = names.count == 1 ? first : names.count == 2 ? "\(first) and \(names[1])" : "\(first) and \(names.count - 1) more"
            return Reminder(weekday: weekday, hour: hour, minute: minute, words: "Planned for today: \(words).")
        }
    }
}
