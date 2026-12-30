import Foundation

/// Holding a stretch longer, reminders on planned days, starter flows and how often a routine was done.
enum SessionExtrasTests {
    static func run() throws {
        try recovery()
        resumedJournal()
        holdLonger()
        try reminders()
        starters()
        doneText()
        remindersOnceDone()
        longerHolds()
        areas()
    }

    private static func recovery() throws {
        let step = StretchStep(name: "Reach", seconds: 30)
        let routine = Routine(steps: [step], prepareSeconds: 0)
        let now = Date()
        var edit = routine
        edit.name = "Renamed"
        expect(edit.updatingPractice(from: routine).holdsSince == nil, "Keep practice on routine rename")
        edit.steps = [StretchStep(name: "Another", seconds: 30)]
        expect(edit.updatingPractice(from: routine, now: now).holdsSince == now, "Replace movement")
        edit = routine
        edit.rounds = 2
        expect(edit.updatingPractice(from: routine, now: now).holdsSince == now, "Round change")
        expect(routine.gentle.steps[0].seconds == 22 && step.seconds == 30, "Temporary gentle day")
        var clock = SessionClock(plan: SessionPlan(routine: routine))
        clock.resume(at: now)
        clock.pause(at: now.addingTimeInterval(29.7))
        expect(clock.loggedSeconds == 29 && clock.areaSeconds.values.reduce(0,+) == 29, "Consistent fractional times")
        expect(clock.holdLonger(by: 15), "Extend before quit")
        let point = PracticeCheckpoint(clock, id: UUID(), fitted: 30)
        let decoded = try JSONDecoder().decode(PracticeCheckpoint.self, from: JSONEncoder().encode(point))
        let restored = SessionClock(checkpoint: decoded)
        expect(restored?.elapsed == clock.elapsed && restored?.plan.duration == 45 && restored?.loggedSeconds == 29 && restored?.isRunning == false, "Resume extended hold without gap")
        var data = AppData(routines: [routine])
        data.routines[0].steps[0].photoData = Data([1,2])
        data.putAside(routine.id)
        expect(data.routines.isEmpty && data.hasStretchPhotos, "Keep deleted photo")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let shelf = PhotoShelf(folder: root.appendingPathComponent("photos"))
        let stretches = PhotoShelf(folder: root.appendingPathComponent("stretches"))
        try data.filePhotos(on: stretches)
        let bytes = try FullBackup(data: data).automaticFile(from: shelf)
        guard case .backup(let backup) = try ImportedFile.read(bytes) else { fatalError("Expected full backup") }
        try backup.restore(to: shelf, stretches: stretches) { data = $0.stored() }
        stretches.keepOnly(data.photoFiles)
        data.loadPhotos(from: stretches)
        expect(data.photoFiles.count == 1 && !data.missesPhotos, "Deleted routine survives file cleanup and automatic restore")
        data.resolveDeleted(routine.id, restore: true)
        expect(data.routines.first?.steps.first?.photoData == Data([1,2]), "Recover photo")
    }
    private static func resumedJournal() {
        let now = Date()
        var state = AppData(routines: [])
        let partial = SessionRecord(routineName: "Flow", date: now, practicedSeconds: 31, completedHolds: 1, totalHolds: 2, finished: false, feeling: "Same", note: "Saved")
        _ = state.recordPractice(partial)
        var completed = partial
        completed.finished = true
        completed.practicedSeconds = 61
        completed.completedHolds = 2
        completed.note = ""
        completed.feeling = ""
        completed.areaSeconds = ["Full body": 61]
        _ = state.recordPractice(completed)
        expect(state.recordPractice(partial) == nil, "A stale position cannot overwrite completion")
        expect(state.history.count == 1 && state.history.first?.note == "Saved" && state.history.first?.feeling == "Same", "Keep notes without duplicate credit")
        let first = Calendar.current.dateInterval(of: .month, for: now)!.start
        var previous = partial
        previous.id = UUID()
        previous.date = first.addingTimeInterval(-1)
        state.history.append(previous)
        expect(state.monthSummary(now, calendar: .current)[0].contains("Active days 1 ") && state.monthSummary(previous.date, calendar: .current)[0].contains("31 sec"), "Separate months at midnight")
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
        data.preferences.weekdayMinutes = [2: 9 * 60 + 15]
        expect(data.reminders[0].hour == 9 && data.reminders[0].minute == 15 && data.reminders[1].hour == 7, "Weekday time override")
        expect(data.reminders.map(\.words) == ["Planned for today: One.", "Planned for today: One and Two."], "Names what is planned")
        data.plan.append(PlannedSession(weekday: 6, routineID: three.id))
        expect(data.reminders[1].words == "Planned for today: One and 2 more.", "Short with a full day")
        expect(data.reminders.allSatisfy { $0.id.hasPrefix(Reminder.prefix) && $0.repeats }, "Every reminder can be cancelled")
        data.routines.removeAll { $0.id == one.id }
        expect(data.reminders.map(\.id) == ["petal.daily.6"], "Deleted routines don't remind")
        let copy = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(data)).checked()
        expect(copy.reminders == data.reminders, "The choice is saved")
        data.plan = []
        expect(data.reminders.isEmpty, "Without a plan planned reminders pause")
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

    private static func remindersOnceDone() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Australia/Adelaide")!
        // A Wednesday.
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 9))!, evening = morning.addingTimeInterval(11 * 3600)
        let one = Routine(name: "One", steps: Catalog.steps([.reach])), two = Routine(name: "Two", steps: Catalog.steps([.calf]))
        var data = AppData(routines: [one, two])
        data.preferences.reminderEnabled = true
        func did(_ routine: Routine, daysAgo: Int = 0, seconds: Int = 60) {
            data.history.append(SessionRecord(routineName: routine.name, date: morning.addingTimeInterval(-86400 * Double(daysAgo)), practicedSeconds: seconds, completedHolds: 1, totalHolds: 1, finished: true, routineID: routine.id))
        }
        func ids(_ now: Date) -> [String] { data.reminders(now: now, calendar: calendar).map(\.id) }
        let single = ["petal.daily.on.2027-1-6", "petal.daily.on.2027-1-13", "petal.daily.on.2027-1-20", "petal.daily.on.2027-1-27"]
        did(one, daysAgo: 1); did(one, seconds: 10)
        expect(ids(morning) == ["petal.daily"], "Yesterday and a short try don't count")
        did(one)
        expect(ids(morning) == ["petal.daily.1", "petal.daily.2", "petal.daily.3"] + single + ["petal.daily.5", "petal.daily.6", "petal.daily.7"], "Every day but today")
        expect(ids(evening) == ["petal.daily"] && ids(morning.addingTimeInterval(86400)) == ["petal.daily"], "Back to normal after the time and on the next day")

        data.preferences.remindOnPlannedDays = true
        data.plan = [PlannedSession(weekday: 4, routineID: one.id), PlannedSession(weekday: 4, routineID: two.id), PlannedSession(weekday: 6, routineID: one.id)]
        expect(ids(morning) == ["petal.daily.4", "petal.daily.6"], "One of two routines is still to do")
        did(two)
        let left = data.reminders(now: morning, calendar: calendar)
        expect(left.map(\.id) == single + ["petal.daily.6"] && left.count <= 11, "Both are done")
        expect(!left[0].repeats && left[0].time == DateComponents(year: 2027, month: 1, day: 6, hour: 19, minute: 0) && left[4].repeats, "Next week's comes once")
        expect(left[0].words == "Planned for today: One and Two.", "With the same words")
        expect(Set(left.map(\.summary)).count == left.count, "Each can be told apart")
        data.preferences.weekdayMinutes = [4: 8 * 60]
        expect(ids(morning) == ["petal.daily.4", "petal.daily.6"], "Earlier weekday time has passed")
        data.preferences.weekdayMinutes = [4: 10 * 60 + 15]
        let next = data.reminders(now: morning, calendar: calendar)
        expect(next.prefix(4).allSatisfy { $0.hour == 10 && $0.minute == 15 && !$0.repeats }, "Skip completed weekday and preserve its time")
    }

    private static func longerHolds() {
        let routine = Routine(name: "One", steps: [StretchStep(seconds: 30), StretchStep(seconds: 118), StretchStep(seconds: 300)])
        expect(routine.grown?.steps.map(\.seconds) == [35, 120, 300], "Five seconds longer, up to two minutes")
        expect(Routine(steps: [StretchStep(seconds: 120)]).grown == nil, "Nothing left to grow")
        var data = AppData(routines: [routine])
        let start = Date(timeIntervalSince1970: 1_000_000)
        func did(_ day: Int, feeling: String = "", finished: Bool = true, fitted: Int? = nil) {
            data.history.append(SessionRecord(routineName: "One", date: start.addingTimeInterval(86400 * Double(day)), practicedSeconds: 400, completedHolds: finished ? 3 : 2, totalHolds: 3, finished: finished, feeling: feeling, fittedSeconds: fitted, routineID: routine.id))
        }
        did(1); did(2); did(3); did(4, finished: false); did(5, fitted: 60)
        expect(data.readyForLonger(routine) == nil, "Partial and fitted sessions don't count")
        did(6)
        expect(data.readyForLonger(routine)?.steps[0].seconds == 35, "Offered after four")
        did(7, feeling: "Uncomfortable")
        expect(data.readyForLonger(routine) == nil, "Not after an uncomfortable session")
        did(8); did(9); did(10); did(11)
        expect(data.readyForLonger(routine) != nil, "Offered again after four good ones")
        var hidden = routine
        hidden.hideProgression = true
        expect(data.readyForLonger(hidden) == nil && hidden.duplicated().hideProgression == nil, "Dismiss per routine")
        var asked = routine
        asked.holdsSince = start.addingTimeInterval(86400 * 8.5)
        expect(data.readyForLonger(asked) == nil, "Counts from the last change")
    }

    private static func areas() {
        let start = Date(timeIntervalSince1970: 1_000)
        let routine = Routine(steps: [StretchStep(name: "A", seconds: 10, area: .upper), StretchStep(name: "B", seconds: 20, area: .lower)], prepareSeconds: 3, restSeconds: 2)
        var clock = SessionClock(plan: SessionPlan(routine: routine))
        clock.resume(at: start); clock.sample(at: start.addingTimeInterval(20))
        expect(clock.areaSeconds == ["Upper body": 10, "Lower body": 5], "Time by area, without rests")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Australia/Adelaide")!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 9))!
        var data = AppData(routines: [])
        func add(_ daysAgo: Int, _ areas: [String: Int]?) {
            data.history.append(SessionRecord(routineName: "One", date: calendar.date(byAdding: .day, value: -daysAgo, to: today)!, practicedSeconds: 60, completedHolds: 1, totalHolds: 1, finished: true, areaSeconds: areas))
        }
        func seconds() -> [Int] { data.practiceByArea(days: 28, today: today, calendar: calendar).map(\.seconds) }
        add(0, nil)
        expect(seconds().isEmpty, "Older sessions have no areas")
        add(0, ["Upper body": 60]); add(27, ["Upper body": 30, "Back & hips": 90, "Something else": 5]); add(28, ["Lower body": 500])
        expect(seconds() == [0, 90, 0, 90], "Every area, over 28 days")
    }
}
