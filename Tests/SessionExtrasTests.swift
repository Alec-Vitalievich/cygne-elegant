import Foundation

/// Holding a stretch longer, reminders on planned days, starter flows and how often a routine was done.
enum SessionExtrasTests {
    static func run() throws {
        holdLonger()
        try reminders()
        starters()
        doneText()
    }

    private static func holdLonger() {
        let start = Date(timeIntervalSince1970: 1_000)
        func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }
        // Prepare 0–3, hold 3–13, rest 13–15, hold 15–25.
        let routine = Routine(steps: [StretchStep(name: "A", seconds: 10), StretchStep(name: "B", seconds: 10)], prepareSeconds: 3, restSeconds: 2)
        var clock = SessionClock(plan: SessionPlan(routine: routine))
        clock.resume(at: at(0))
        expect(!clock.holdLonger(by: 15, at: at(1)) && clock.plan.duration == 25, "Getting ready can't be made longer")
        expect(clock.holdLonger(by: 15, at: at(12)), "The current hold can")
        expect(clock.plan.phases.map(\.start) == [0, 3, 28, 30] && clock.plan.duration == 40, "Everything after it moves")
        expect(clock.elapsed == 12 && clock.isRunning, "The session goes on without a jump")
        clock.sample(at: at(20))
        expect(clock.phase?.title == "A" && clock.completedHolds == 1, "The usual length is a full hold")
        expect(!clock.holdLonger(by: 15, at: at(29)) && clock.plan.duration == 40, "A rest can't be made longer")
        clock.pause(at: at(31))
        expect(clock.holdLonger(by: 15, at: at(500)) && !clock.isRunning && clock.elapsed == 31, "It works while paused")
        clock.resume(at: at(1_000)); clock.sample(at: at(2_000))
        expect(clock.finished && clock.completedHolds == 2 && clock.practicedSeconds == 50, "Extra time counts as practice")

        var skipped = SessionClock(plan: SessionPlan(routine: routine))
        skipped.resume(at: at(0)); skipped.holdLonger(by: 15, at: at(5)); skipped.seek(to: 28, at: at(6))
        expect(skipped.completedHolds == 0, "A skipped hold stays incomplete")

        var long = SessionPlan(routine: Routine(steps: [StretchStep(seconds: 890)], prepareSeconds: 0))
        expect(!long.extend(0, by: 15) && long.extend(0, by: 10) && long.duration == 900, "One hold stays within 15 minutes")
        var full = SessionPlan(routine: Routine(steps: (0..<9).map { _ in StretchStep(seconds: 799) }, prepareSeconds: 0, restSeconds: 0))
        expect(!full.extend(0, by: 15) && full.duration == 7191, "A session stays within two hours")
    }

    private static func reminders() throws {
        let one = Routine(name: "One", steps: Catalog.steps([.reach])), two = Routine(name: "Two", steps: Catalog.steps([.calf])), three = Routine(name: "Three", steps: Catalog.steps([.calf]))
        var data = AppData(routines: [one, two, three])
        expect(data.reminders.isEmpty, "Off by default")
        data.preferences.reminderEnabled = true
        data.preferences.reminderHour = 7
        data.plan = [PlannedSession(weekday: 2, routineID: one.id), PlannedSession(weekday: 6, routineID: one.id), PlannedSession(weekday: 6, routineID: two.id)]
        expect(data.reminders.map(\.id) == ["petal.daily"] && data.reminders[0].weekday == nil && data.reminders[0].hour == 7, "Every day unless asked")
        data.preferences.remindOnPlannedDays = true
        expect(data.reminders.map(\.id) == ["petal.daily.2", "petal.daily.6"], "Only the planned days")
        expect(data.reminders.map(\.words) == ["Planned for today: One.", "Planned for today: One and Two."], "Names what is planned")
        data.plan.append(PlannedSession(weekday: 6, routineID: three.id))
        expect(data.reminders[1].words == "Planned for today: One and 2 more.", "Short with a full day")
        expect(data.reminders.allSatisfy { Reminder.allIDs.contains($0.id) }, "Every reminder can be cancelled")
        data.routines.removeAll { $0.id == one.id }
        expect(data.reminders.map(\.id) == ["petal.daily.6"], "Deleted routines don't remind")
        let copy = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(data)).checked()
        expect(copy.reminders == data.reminders, "The choice is saved")
        data.plan = []
        expect(data.reminders.map(\.id) == ["petal.daily"], "Without a plan it stays daily")
    }

    private static func starters() {
        expect(Catalog.starters.count == 10 && Set(Catalog.starters.map(\.name)).count == 10, "Ten starter flows")
        expect(Catalog.flows.allSatisfy { $0.steps.count >= 4 }, "Every move was found in the catalogue")
        let flow = Catalog.flows[0]
        let first = flow.adopted(beside: [])
        expect(first.name == flow.name && first.id != flow.id && first.steps[0].id != flow.steps[0].id, "A new flow keeps its name")
        expect(flow.adopted(beside: [first]).name == flow.name + " · copy", "A second one is a copy")
    }

    private static func doneText() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Australia/Adelaide")!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 9))!
        let routine = Routine(name: "One", steps: Catalog.steps([.reach]))
        var data = AppData(routines: [routine])
        func add(_ daysAgo: Int, seconds: Int = 60) {
            data.history.append(SessionRecord(routineName: "One", date: calendar.date(byAdding: .day, value: -daysAgo, to: today)!, practicedSeconds: seconds, completedHolds: 1, totalHolds: 1, finished: true, routineID: routine.id))
        }
        func text() -> String? { data.doneText(routine, today: today, calendar: calendar) }
        add(0, seconds: 10)
        expect(text() == nil, "A 10-second session doesn't count")
        add(9)
        expect(text()?.hasPrefix("Done once, on ") == true, "An older day has its date")
        add(1)
        expect(text() == "Done 2 times, last yesterday", "Yesterday")
        add(0)
        expect(text() == "Done 3 times, last today", "Today")
    }
}
