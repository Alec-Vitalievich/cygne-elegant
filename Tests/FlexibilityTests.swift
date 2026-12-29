import Foundation

/// Flexibility check-ins, their photos in backups, and the weekly plan.
enum FlexibilityTests {
    static func run() throws {
        func check(_ ok: Bool, _ what: String) { precondition(ok, what) }
        let day = 86400.0, start = Date(timeIntervalSince1970: 1_790_000_000)

        let splits = FlexTrack(name: "Front splits", bothSides: true)
        let kick = FlexTrack(name: "Arabesque", unit: .degrees, lowerIsBetter: false)
        check(FlexTrack.ideas.allSatisfy { $0.validationError == nil } && FlexTrack().validationError != nil, "Ideas are ready to save")
        check(splits.text(8) == "8 cm" && splits.text(-3) == "3 cm past" && splits.text(0) == "0 cm", "Measurements in words")
        check(kick.text(90) == "90°" && kick.text(-5) == "−5°", "Degrees")
        check(splits.change(from: 12, to: 8) == "4 cm closer than" && splits.change(from: 2, to: -3) == "5 cm closer than", "Closer, also past zero")
        check(splits.change(from: 8, to: 9) == "1 cm further away than" && kick.change(from: 80, to: 95) == "15° more than", "Both directions")
        check(splits.change(from: 8.1, to: 8.1) == "The same as", "No change")

        check(FlexNumber.parse(" 12,5 ") == 12.5 && FlexNumber.parse("12.55") == 12.6 && FlexNumber.parse("٣٫٥") == 3.5, "Commas and other digits")
        for wrong in ["", ".", "1.2.3", "-4", "12 cm", "401", "nan", "½"] { check(FlexNumber.parse(wrong) == nil, "Not a number: \(wrong)") }

        var log = FlexibilityLog(tracks: [splits, kick])
        check(log.nextSide(for: splits) == "Left" && log.nextSide(for: kick) == nil, "Starts with the left")
        let photo = UUID(), later = UUID(), other = UUID()
        // Added out of order, as with an older photo.
        log.save(FlexEntry(trackID: splits.id, date: start + 30 * day, side: "Left", value: 8, photo: later))
        check(log.nextSide(for: splits) == "Right", "Then the right")
        log.save(FlexEntry(trackID: splits.id, date: start + 5 * day, side: "Right", value: 9, photo: other))
        log.save(FlexEntry(trackID: splits.id, date: start, side: "Left", value: 12, photo: photo))
        log.save(FlexEntry(trackID: splits.id, date: start + 10 * day, side: "Left", value: 6))
        check(log.nextSide(for: splits) == "Right", "The side left longest")
        let sums = log.summaries(for: splits)
        check(sums.map(\.side) == ["Left", "Right"] && sums[0].first.value == 12 && sums[0].latest.value == 8 && sums[0].best == 6 && sums[0].count == 3, "First, latest and best by date")
        let pair = log.photosToCompare(for: splits.id)!
        check(pair.before.photo == photo && pair.after.photo == later, "Compares photos of one side")
        check(log.photosToCompare(for: kick.id) == nil, "Needs two photos")

        var broken = log
        broken.entries.append(log.entries[0])
        broken.entries.append(FlexEntry(trackID: UUID(), value: 1))
        broken.tracks.append(splits)
        check(broken.cleaned() == log, "Repeats and strays are left out")

        // Photos travel in the backup, not in the app’s own file.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let shelf = PhotoShelf(folder: folder.appendingPathComponent("a")), phone = PhotoShelf(folder: folder.appendingPathComponent("b"))
        try shelf.save(Data([1, 2]), as: photo)
        try shelf.save(Data([3]), as: later)
        let morning = Routine(name: "Morning", steps: [StretchStep()]), evening = Routine(name: "Evening", steps: [StretchStep()])
        var data = AppData(routines: [morning, evening])
        check(FullBackup(data: data).withPhotos(from: shelf).photos == nil, "No photos, no change to the file")
        data.flex = log
        data.plan = [PlannedSession(weekday: 2, routineID: morning.id)]
        let bytes = try JSONEncoder().encode(FullBackup(data: data).withPhotos(from: shelf))
        guard case .backup(let back) = try ImportedFile.read(bytes) else { preconditionFailure("Recognise the backup") }
        check(back.data.flex.entries.count == 4 && back.data.plan == data.plan && back.photos?.count == 2, "One missing photo doesn’t stop a backup")
        try back.restore(to: phone) { _ in }
        check(phone.read(photo) == Data([1, 2]) && phone.read(later) == Data([3]) && phone.read(other) == nil, "Photos arrive on the other phone")
        var sneaky = back
        sneaky.photos = ["../../escape": Data([9])]
        try sneaky.restore(to: phone) { _ in }
        check(try FileManager.default.contentsOfDirectory(atPath: phone.folder.path).count == 2, "Other names are ignored")
        check(back.missingPhotoCount == 1, "Warn before restoring an incomplete manual backup")
        check((try? back.automaticFile(from: shelf)) == nil, "Missing media cannot replace a good automatic copy")
        try shelf.save(Data([4]), as: other)
        let full = try back.automaticFile(from: shelf)
        check(try back.automaticFile(from: shelf) == full, "Stable automatic snapshot")
        guard case .backup(var incoming) = try ImportedFile.read(full) else { preconditionFailure("Full backup") }
        incoming.photos?[photo.uuidString] = Data([99])
        incoming.photos?[UUID().uuidString] = Data([5])
        var rejected = false
        do {
            try incoming.restore(to: phone) { _ in throw CocoaError(.fileWriteOutOfSpace) }
        } catch { rejected = true }
        check(rejected && phone.read(photo) == Data([1, 2]), "A failed commit cannot replace a live photo")
        check(try FileManager.default.contentsOfDirectory(atPath: phone.folder.path).count == 2, "Staged files roll back")
        try incoming.restore(to: phone) { candidate in
            let entry = candidate.flex.entries.first { $0.date == start }
            check(entry?.photo.flatMap(phone.read) == Data([99]), "The new record points to the incoming photo")
            check(phone.read(photo) == Data([1, 2]), "The old photo survives until commit")
            check(candidate.plan == data.plan && candidate.flex.entries.count == 4, "Plan and check-ins restored")
        }
        check(try FileManager.default.contentsOfDirectory(atPath: phone.folder.path).count == 4, "Ignore unrelated photos and reuse identical ones")
        phone.remove([photo])
        check(phone.read(photo) == nil && phone.read(later) != nil, "Removes one photo")
        log.remove(track: splits.id)
        check(log.entries.isEmpty && log.tracks == [kick] && log.photoIDs.isEmpty, "Removing a track takes its check-ins")

        try weekPlan(morning, evening)
    }

    private static func weekPlan(_ morning: Routine, _ evening: Routine) throws {
        func check(_ ok: Bool, _ what: String) { precondition(ok, what) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Australia/Adelaide")!
        calendar.firstWeekday = 2
        check(WeekPlan.weekdays(calendar) == [2, 3, 4, 5, 6, 7, 1], "Week starts on Monday")
        // Wednesday. Clocks go forward on Sunday 4 October 2026.
        let today = calendar.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 9))!
        func at(_ day: Int, _ month: Int = 9) -> Date { calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 20))! }
        var data = AppData(routines: [morning, evening])
        data.plan = [PlannedSession(weekday: 2, routineID: morning.id), PlannedSession(weekday: 4, routineID: morning.id),
                     PlannedSession(weekday: 4, routineID: evening.id), PlannedSession(weekday: 1, routineID: evening.id)]
        func record(_ routine: Routine, _ date: Date, seconds: Int = 60, old: Bool = false) -> SessionRecord {
            SessionRecord(routineName: old ? routine.name : "Earlier name", date: date, practicedSeconds: seconds, completedHolds: 1, totalHolds: 1, finished: true, routineID: old ? nil : routine.id)
        }
        data.history = [record(morning, at(28)), record(morning, at(30), old: true), record(evening, at(30), seconds: 10), record(evening, at(27))]
        let days = WeekPlan.days(data, today: today, calendar: calendar)
        check(days.map(\.weekday) == [2, 3, 4, 5, 6, 7, 1] && days.filter(\.isToday).map(\.weekday) == [4], "Seven days, across a clock change")
        check(days[0].isDone && !days[1].isDone && days[1].items.isEmpty, "Monday done, Tuesday free")
        check(days[2].items.map(\.done) == [true, false] && !days[2].isDone, "A 10-second session doesn’t count")
        check(!days[6].isDone && days[6].items.count == 1, "Last Sunday’s session doesn’t count for this Sunday")
        check(days[2].summary == "Morning, done. Evening", "Read aloud")

        data.plan.append(PlannedSession(weekday: 4, routineID: morning.id))
        data.plan.append(PlannedSession(weekday: 9, routineID: morning.id))
        data.routines.removeAll { $0.id == evening.id }
        check(try data.checked().plan.map(\.weekday) == [2, 4], "Deleted routines leave the plan")

        let older = #"{"version":5,"routines":[],"history":[],"preferences":{"beeps":true,"countdown":true,"voice":true,"haptics":false,"ambient":false,"keepAwake":true,"weeklyGoal":3,"reminderEnabled":false,"reminderHour":19,"reminderMinute":0}}"#
        let opened = try JSONDecoder().decode(AppData.self, from: Data(older.utf8)).checked()
        check(opened.flexibility == nil && opened.weeklyPlan == nil && opened.flex.tracks.isEmpty, "A 2.7 save still opens")
    }
}
