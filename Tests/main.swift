import Foundation

var checks = 0
func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    checks += 1
    if !condition() { fatalError("FAILED: \(message)") }
}
func near(_ actual: Double, _ expected: Double, _ message: String) { expect(abs(actual - expected) < 0.001, "\(message): \(actual) vs \(expected)") }
let origin = Date(timeIntervalSince1970: 1_000)
func time(_ seconds: Double) -> Date { origin.addingTimeInterval(seconds) }

let both = StretchStep(name: "Both", seconds: 5, bothSides: true)
let single = StretchStep(name: "Single", seconds: 7)
let routine = Routine(name: "Test", steps: [both, single], rounds: 2, prepareSeconds: 3, restSeconds: 2)
let plan = SessionPlan(routine: routine)
expect(plan.holdCount == 6, "Both sides and rounds expand into six holds")
expect(plan.phases.count == 12, "One preparation, six holds, five rests")
near(plan.duration, 47, "Exact expanded duration")
expect(routine.totalSeconds == 47, "Displayed duration matches engine")
expect(plan.phases.first?.kind == .prepare, "Preparation is first")
expect(plan.phases.last?.kind == .hold, "No trailing rest")
expect(plan.phases[1].side == "Left" && plan.phases[3].side == "Right", "Side order")
expect(plan.phase(at: 8)?.kind == .rest, "Boundary belongs to the next phase")
expect(plan.phase(at: 47) == nil, "Completion has no phase")
for pair in zip(plan.phases, plan.phases.dropFirst()) { near(pair.0.end, pair.1.start, "No gap or overlap") }

var clock = SessionClock(plan: plan)
clock.resume(at: time(0)); clock.sample(at: time(4))
near(clock.elapsed, 4, "Absolute playhead")
near(clock.practicedSeconds, 1, "Preparation excluded")
clock.pause(at: time(6)); clock.sample(at: time(106))
near(clock.elapsed, 6, "Pause freezes playhead")
near(clock.practicedSeconds, 3, "Pause excludes waiting")
clock.resume(at: time(106)); clock.sample(at: time(108))
near(clock.elapsed, 8, "Resume resumes remaining time")
near(clock.practicedSeconds, 5, "Actual hold accounted")
expect(clock.completedHolds == 1, "Completed hold counted")
clock.sample(at: time(147))
expect(clock.finished && !clock.isRunning, "Late callback completes routine")
near(clock.practicedSeconds, 34, "Rests excluded, all holds counted once")
expect(clock.completedHolds == 6, "All holds complete")
clock.sample(at: time(200)); near(clock.practicedSeconds, 34, "Repeated completion does not double count")

var skipped = SessionClock(plan: plan)
skipped.resume(at: time(0)); skipped.sample(at: time(4))
skipped.seek(to: 8, at: time(4))
near(skipped.practicedSeconds, 1, "Skip does not award skipped seconds")
skipped.sample(at: time(43))
near(skipped.practicedSeconds, 30, "Actual remaining practice counted")
expect(skipped.completedHolds == 5, "Skipped hold is not complete")
expect(skipped.finished, "Skipped session still reaches end")

var replay = SessionClock(plan: plan)
replay.resume(at: time(0)); replay.sample(at: time(6)); replay.seek(to: 3, at: time(6)); replay.sample(at: time(8))
near(replay.practicedSeconds, 5, "Replayed time counts as actual practice")
expect(replay.completedHolds == 1, "Revisited hold count is unique")
replay.pause(at: time(8)); replay.seek(to: -50, at: time(50)); near(replay.elapsed, 0, "Seek clamps negative time")
expect(!replay.isRunning, "Paused seek stays paused")
replay.seek(to: 1_000, at: time(50)); near(replay.elapsed, 47, "Seek clamps past end")

// Pausing can be the moment that reaches the end, for example when the phone wakes up late.
// The session screen relies on seeing this as finished, not as a pause.
var endedByPause = SessionClock(plan: plan)
endedByPause.resume(at: time(0)); endedByPause.sample(at: time(46)); endedByPause.pause(at: time(90))
expect(endedByPause.finished && !endedByPause.isRunning && endedByPause.phase == nil, "A pause past the end finishes the session")
near(endedByPause.practicedSeconds, 34, "Finishing during a pause keeps all practice time")
endedByPause.resume(at: time(95)); expect(!endedByPause.isRunning, "A finished session cannot be resumed")

let noRest = Routine(steps: [single], prepareSeconds: 0, restSeconds: 0)
let noRestPlan = SessionPlan(routine: noRest)
expect(noRestPlan.phases.count == 1 && noRestPlan.duration == 7, "Zero preparation and rest")
let empty = SessionPlan(routine: Routine())
expect(empty.phases.isEmpty && empty.duration == 0, "Empty plan is safe")
var invalid = routine; invalid.steps[0].seconds = 0
expect(invalid.validationError != nil, "Reject zero duration")
invalid = routine; invalid.rounds = 0
expect(invalid.validationError != nil, "Reject zero rounds")
invalid = routine; invalid.steps[0].name = " "
expect(invalid.validationError != nil, "Reject blank stretch")
invalid = routine; invalid.steps[1].id = invalid.steps[0].id
expect(invalid.validationError != nil, "Reject duplicate identifiers")
invalid = Routine(steps: [StretchStep(seconds: 900, bothSides: true)], rounds: 10)
expect(invalid.validationError != nil, "Reject excessive total duration")
expect(clockText(65) == "1:05" && clockText(-1) == "0:00", "Clock formatting")
expect(durationText(90) == "1m 30s", "Duration formatting")
expect(Catalog.entries.count == 47 && Set(Catalog.entries.map(\.id)).count == Pose.allCases.count - 1, "Unique illustrated catalog covers every pose")
expect(Catalog.suggestion(for: "hamstring stretch")?.pose == .hamstring, "Familiar name suggestion")
expect(Catalog.suggestion(for: "My unusual custom movement") == nil, "Unknown names do not invent poses")
for template in Catalog.starters {
    expect(template.validationError == nil, "Starter routine validates")
    expect(Int(SessionPlan(routine: template).duration) == template.totalSeconds, "Starter total matches expanded plan")
}
let copy = routine.duplicated()
expect(copy.id != routine.id && copy.steps[0].id != routine.steps[0].id, "Duplication gets fresh identities")
let original = AppData(routines: [routine], history: [SessionRecord(routineName: routine.name, practicedSeconds: 34, completedHolds: 6, totalHolds: 6, finished: true)])
let encoded = try JSONEncoder().encode(original)
let decoded = try JSONDecoder().decode(AppData.self, from: encoded)
expect(decoded.routines == original.routines, "Routine persistence round trip")
expect(decoded.history[0].complete, "History persistence round trip")
let archive = RoutineArchive(routines: [routine])
let imported = try JSONDecoder().decode(RoutineArchive.self, from: JSONEncoder().encode(archive))
expect(imported.routines[0] == routine, "Export/import round trip")
var preferences = Preferences(); preferences.ambient = true
expect(!Preferences().ambient && !Preferences().haptics, "Fresh installs have quiet holds and haptics off")
var legacy = original
legacy.version = 1
legacy.preferences.ambient = true
legacy.preferences.haptics = true
legacy.migrateToCurrentVersion()
expect(legacy.version == 5 && !legacy.preferences.ambient && !legacy.preferences.haptics, "Existing installs migrate to quiet mode")
expect(legacy.routines == original.routines && legacy.history[0].id == original.history[0].id, "Migration preserves routines and history")
legacy.preferences.ambient = true
legacy.preferences.haptics = true
legacy.migrateToCurrentVersion()
expect(legacy.preferences.ambient && legacy.preferences.haptics, "Migration does not repeatedly override later opt-in choices")
var previousVersion = original
previousVersion.version = 2
previousVersion.preferences.ambient = true
previousVersion.migrateToCurrentVersion()
expect(previousVersion.version == 5 && previousVersion.preferences.ambient, "Version 2 upgrades preserve explicit sound preferences")
expect(Catalog.suggestion(for: "seated hamstring stretch")?.pose == .seatedHamstring, "Specific name beats generic hamstring suggestion")
expect(Catalog.suggestion(for: "reclined butterfly stretch")?.pose == .reclinedButterfly, "Specific butterfly illustration")
expect(WebLink.url("www.youtube.com/watch?v=abcdefghijk")?.scheme == "https", "Normalize pasted scheme-less link")
expect(WebLink.url("javascript:alert(1)") == nil, "Reject executable URL schemes")
expect(WebLink.url("file:///private/example") == nil, "Reject local file links")
expect(WebLink.url("https://user:pass@example.com/image.png") == nil, "Reject credentials in reference links")
expect(!WebLink.isYouTube(URL(string: "https://youtube.com.example.org/watch")!), "Do not confuse another host with YouTube")
var video = VisualCue(title: "My tutorial", address: "https://youtu.be/abcdefghijk?t=10", startSeconds: 42)
expect(video.validationError == nil && URLComponents(url: video.url!, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "t" })?.value == "42s", "YouTube start time is applied")
video.startSeconds = 0
expect(video.url?.query == "t=10", "Zero preserves the original timestamp")
var imageCue = VisualCue(address: "http://example.com/stretch.png", kind: .image)
expect(imageCue.validationError != nil, "Online image must use HTTPS")
imageCue.address = "https://example.com/stretch.png"
expect(imageCue.validationError == nil, "Valid direct image link")
var illustrated = routine
illustrated.emoji = "🩰🌸"
illustrated.steps[0].visualCues = [video, imageCue]
let mediaRoundTrip = try JSONDecoder().decode(Routine.self, from: JSONEncoder().encode(illustrated))
expect(mediaRoundTrip == illustrated, "Emoji and visual links persist together")
illustrated.emoji = "1234"
expect(illustrated.validationError != nil, "Icon length limit is enforced")
var legacyObject = try JSONSerialization.jsonObject(with: JSONEncoder().encode(routine)) as! [String: Any]
legacyObject.removeValue(forKey: "emoji")
var legacySteps = legacyObject["steps"] as! [[String: Any]]
for index in legacySteps.indices { legacySteps[index].removeValue(forKey: "visualCues") }
legacyObject["steps"] = legacySteps
let legacyRoutine = try JSONDecoder().decode(Routine.self, from: JSONSerialization.data(withJSONObject: legacyObject))
expect(legacyRoutine.emoji == nil && legacyRoutine.steps.allSatisfy { $0.cues.isEmpty }, "Old routines decode without new optional fields")
let audioURL = try AudioTrackRenderer.render(plan: noRestPlan, preferences: preferences)
defer { try? FileManager.default.removeItem(at: audioURL) }
let audio = try Data(contentsOf: audioURL)
expect(audio.count == 44 + 7 * 8000 * 2, "WAV duration and sample size")
expect(String(data: audio.prefix(4), encoding: .utf8) == "RIFF", "WAV header")
expect(audio.dropFirst(44).contains(where: { $0 != 0 }), "Ambient audio is audible data, not a silent background keepalive")

let duo = Routine(name: "Lunge duet", emoji: "🦢", steps: Catalog.steps([.forwardLunge, .reverseLunge], seconds: 5), rounds: 2, prepareSeconds: 3, restSeconds: 2, groupSides: true)
let duetPlan = SessionPlan(routine: duo)
let labels = ["Forward lunge · Left", "Reverse lunge · Left", "Forward lunge · Right", "Reverse lunge · Right"]
expect(duo.roundHolds.map(\.label) == labels, "Group consecutive moves on one side")
expect(duetPlan.holdCount == 8 && duetPlan.duration == 57 && duo.totalSeconds == 57, "Rounds and rests stay intact")
for number in 1...2 {
    let holds = duetPlan.phases.filter { $0.kind == .hold && $0.round == number }
    expect(holds.map { $0.title + " · " + ($0.side ?? "") } == labels, "Timer and preview agree across rounds")
}
for transition in duetPlan.phases where transition.kind != .hold {
    let next = duetPlan.phases[transition.id + 1]
    expect(transition.step == next.step && transition.side == next.side, "Upcoming side and move are correct")
}
expect(duetPlan.phases[3].spokenTitle == "Reverse lunge, Left side", "Speech uses grouped order")
var alternate = duo
alternate.grouped = false
expect(alternate.roundHolds.map(\.label) == [labels[0],labels[2],labels[1],labels[3]], "By move retains old behaviour")
expect(!legacyRoutine.grouped && legacyRoutine.roundHolds.map(\.side) == ["Left","Right",nil], "Prior routines keep their order")
var divided = duo
divided.steps.append(single)
divided.steps.append(both)
expect(divided.roundHolds.map(\.label) == labels + ["Single","Both · Left","Both · Right"], "Single hold splits groups and runs once")
divided.restSeconds = 0
divided.prepareSeconds = 0
expect(SessionPlan(routine: divided).phases.allSatisfy { $0.kind == .hold }, "Grouping works without breaks")
var notebook = AppData(routines: [duo])
let saved = illustrated.steps[0].freshCopy()
notebook.saveMove(saved)
var updated = saved
updated.seconds = 55
notebook.saveMove(updated)
expect(notebook.moves == [updated], "Editing a saved move keeps one entry")
let borrowed = updated.freshCopy()
expect(borrowed.id != updated.id && borrowed.cues == updated.cues && borrowed.bothSides, "Move copies preserve settings but have new identities")
let restored = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(notebook))
expect(restored.moves == notebook.moves && restored.routines == [duo], "Saved moves and side order persist")
let backup = RoutineArchive(routines: notebook.routines, savedMoves: notebook.moves)
let unpacked = try JSONDecoder().decode(RoutineArchive.self, from: JSONEncoder().encode(backup))
expect(unpacked.savedMoves == notebook.moves && unpacked.routines == [duo], "Backup restores grouped holds and saved moves")
var existing = original
existing.version = 3
let oldData = try JSONEncoder().encode(existing)
var v3 = try JSONDecoder().decode(AppData.self, from: oldData)
v3.migrateToCurrentVersion()
expect(v3.moves.isEmpty && v3.routines == original.routines && v3.history.first?.id == original.history.first?.id, "Preserve v3 data")

expect(Catalog.suggestion(for: "Scandanasa swift")?.pose == .skandasana, "Search spelling variation")
expect(Catalog.suggestion(for: "Forward fold lunge")?.pose == .foldLunge, "Half split is not the standing fold")
expect(Catalog.suggestion(for: "Forward lunge")?.pose == .forwardLunge, "Keep the original lunge")
expect(Catalog.suggestion(for: "reverse quad stretch")?.pose == .reverseQuad, "Match the rear quad lunge")
expect(Catalog.suggestion(for: "bridge with straightened knees")?.pose == .straightBridge, "Find straight bridge")
expect(Catalog.suggestion(for: "bridge with bent knees")?.pose == .bentBridge, "Find bent bridge")
let petal = try RoutineArchive.forPetalStretch([duo, routine])
expect(petal.version == 2 && petal.savedMoves == nil, "Original Petal Stretch header")
expect(petal.routines[0].steps.map(\.name) == labels, "Export preserves staggered group order")
expect(petal.routines[0].steps.allSatisfy { !$0.bothSides && $0.pose == .custom }, "Old app recognises every converted step")
expect(petal.routines[0].totalSeconds == duo.totalSeconds && petal.routines[0].validationError == nil, "Legacy duration and validation")
expect(petal.routines[1] == routine, "Existing compatible routine remains unchanged")
let oldBytes = try JSONEncoder().encode(petal)
let petalImport = try RoutineArchive.readTransfer(oldBytes)
expect(petalImport.routines.map(\.totalSeconds) == [duo.totalSeconds, routine.totalSeconds], "Import both routines")
let v1Bytes = try JSONEncoder().encode(RoutineArchive(version: 1, routines: [legacyRoutine]))
let v1Import = try RoutineArchive.readTransfer(v1Bytes)
expect(v1Import.routines.first == legacyRoutine, "Accept legacy v1")
var overridden = StretchStep(name: "Forward fold lunge", seconds: 50, bothSides: true, pose: .forwardLunge, instructions: "My cue")
overridden.photoData = Data([1, 2, 3])
let updatedArt = overridden.matchingArtwork()
expect(updatedArt.pose == .foldLunge && updatedArt.instructions == "My cue" && updatedArt.photoData == overridden.photoData && updatedArt.seconds == 50, "Keep user cues and timer")
var v4 = AppData(version: 4, routines: [Routine(steps: [overridden])])
v4.migrateToCurrentVersion()
expect(v4.version == 5 && v4.routines.first?.steps.first == updatedArt, "Upgrade existing illustration")
var invalidTransfer = petal
invalidTransfer.version = 99
let futureBytes = try JSONEncoder().encode(invalidTransfer)
expect((try? RoutineArchive.readTransfer(futureBytes)) == nil, "Reject unsupported transfer versions")
let oversized = Routine(steps: (0..<51).map { _ in StretchStep(seconds: 5, bothSides: true) }, groupSides: true)
expect((try? RoutineArchive.forPetalStretch([oversized])) == nil, "Never truncate large grouped sequences")

var everything = notebook
everything.history = original.history
everything.preferences.weeklyGoal = 5
let fullBytes = try JSONEncoder().encode(FullBackup(data: everything))
if case .backup(let file) = try ImportedFile.read(fullBytes) {
    let back = file.data
    expect(back.routines == everything.routines && back.moves == everything.moves, "Full backup keeps routines and moves")
    expect(back.history.map(\.id) == original.history.map(\.id) && back.preferences == everything.preferences, "Full backup keeps the journal and settings")
} else { expect(false, "Recognise a full backup") }
if case .routines(let shared) = try ImportedFile.read(v1Bytes) { expect(shared.routines.count == 1, "Routine files still import as routines") }
else { expect(false, "Recognise a routine file") }
var futureBackup = FullBackup(data: everything)
futureBackup.version = 2
expect((try? ImportedFile.read(JSONEncoder().encode(futureBackup))) == nil, "Reject backups from a newer version")
var damaged = everything
damaged.routines.append(damaged.routines[0])
expect((try? ImportedFile.read(JSONEncoder().encode(FullBackup(data: damaged)))) == nil, "Reject a backup with duplicate routines")
var olderBackup = everything
olderBackup.version = 3
let upgraded = try olderBackup.checked()
expect(upgraded.version == 5, "Upgrade data from an older version")
expect((try? ImportedFile.read(Data("{}".utf8))) == nil, "Reject unrelated files")
for wrong in ["{}", "{\"format\":\"Other.backup\",\"items\":[]}", "{\"format\":\"CygneElegant.backup\",\"version\":1}", "not json"] {
    do { _ = try ImportedFile.read(Data(wrong.utf8)); expect(false, "Reject \(wrong)") }
    catch { expect(error.localizedDescription.hasPrefix("This file isn’t a Cygne Élégant backup"), "Say clearly that a file isn’t a backup: \(wrong)") }
}
var longName = routine
longName.name = String(repeating: "a", count: 100)
expect(longName.duplicated().validationError == nil && longName.duplicated().name.hasSuffix(" · copy"), "Duplicate a routine with the longest name")
// Fit my time: only rounds and holds change, and the time chosen is never passed when it can be kept.
func untouched(_ routine: Routine, like original: Routine) -> Bool {
    var copy = routine
    copy.rounds = original.rounds
    guard copy.steps.count == original.steps.count else { return false }
    for index in copy.steps.indices { copy.steps[index].seconds = original.steps[index].seconds }
    return copy == original
}
func checkFit(_ original: Routine, _ minutes: Int) {
    let name = "\(original.name), \(minutes) min"
    guard let fit = TimeFit(original, minutes: minutes) else { expect(false, "Fit a valid routine: \(name)"); return }
    let result = fit.routine, budget = minutes * 60, total = result.totalSeconds
    let expanded = SessionPlan(routine: result)
    expect(result.validationError == nil, "Fitted routine validates: \(name)")
    expect(Int(expanded.duration) == total && expanded.holdCount == result.holdCount, "Fitted total matches the timer: \(name)")
    expect(untouched(result, like: original), "Only rounds and holds change: \(name)")
    expect(result.roundHolds.map(\.label) == original.roundHolds.map(\.label), "Order and both sides stay: \(name)")
    for (old, new) in zip(original.steps, result.steps) {
        expect(new.seconds == old.seconds || new.seconds % 5 == 0, "Holds move in fives: \(name)")
        expect(new.seconds >= min(old.seconds, 10) && new.seconds <= max(old.seconds, min(120, old.seconds * 2)), "Holds stay sensible: \(name)")
    }
    expect((1...min(10, original.rounds + 2)).contains(result.rounds), "Rounds stay sensible: \(name)")
    for (first, second) in zip(original.steps.indices, original.steps.indices.dropFirst()) where original.steps[first].seconds != original.steps[second].seconds {
        let longerFirst = original.steps[first].seconds > original.steps[second].seconds
        expect(longerFirst ? result.steps[first].seconds >= result.steps[second].seconds : result.steps[first].seconds <= result.steps[second].seconds, "Longer stretches stay longer: \(name)")
    }
    switch fit.outcome {
    case .tooShort:
        expect(total > budget && result.rounds == 1, "Only too long when it can't be shorter: \(name)")
        expect(zip(original.steps, result.steps).allSatisfy { $1.seconds == min($0.seconds, 10) }, "Offer the very shortest version: \(name)")
    case .fits: expect(total <= budget && fit.spareSeconds == budget - total, "Never over the time chosen: \(name)")
    case .tooLong:
        expect(total < budget && result.rounds == min(10, original.rounds + 2), "Say when the longest version ends early: \(name)")
        expect(TimeFit(original, minutes: 120)?.routine == result, "One longest version: \(name)")
    }
}
var seed: UInt64 = 20_26
func pick(_ range: ClosedRange<Int>) -> Int {
    seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return range.lowerBound + Int((seed >> 33) % UInt64(range.count))
}
var fitted = Catalog.templates + [routine, noRest, duo, divided]
while fitted.count < 80 {
    let odd = pick(0...3) == 0
    let steps = (0..<pick(1...(fitted.count % 20 == 0 ? 100 : 12))).map { index in
        StretchStep(name: "Move \(index)", seconds: odd ? pick(5...900) : pick(1...18) * 5, bothSides: pick(0...1) == 1)
    }
    let next = Routine(name: "Sweep \(fitted.count)", steps: steps, rounds: pick(1...10), prepareSeconds: pick(0...60), restSeconds: pick(0...4) == 0 ? pick(0...120) : pick(0...10), groupSides: pick(0...1) == 1)
    if next.validationError == nil { fitted.append(next) }
}
for item in fitted {
    for minutes in 1...120 { checkFit(item, minutes) }
    let choices = TimeFit.choices(for: item)
    expect(!choices.isEmpty && choices.count <= 5 && choices == choices.sorted() && choices.allSatisfy(TimeFit.minutes.contains), "Offer a few sensible times")
    if choices.count > 1 { expect(choices.allSatisfy { TimeFit(item, minutes: $0)?.outcome == .fits }, "Every quick choice fits") }
}
let duet = Routine(name: "Duet", steps: [StretchStep(name: "A", seconds: 30, bothSides: true), StretchStep(name: "B", seconds: 60)], rounds: 2, prepareSeconds: 5, restSeconds: 5)
expect(duet.totalSeconds == 270, "Fixture length")
let halved = TimeFit(duet, minutes: 3)!.routine
expect(halved.rounds == 1 && halved.steps.map(\.seconds) == [40, 85], "Drop a round before changing holds a lot")
let exactly = Routine(name: "Exact", steps: [StretchStep(name: "A", seconds: 33), StretchStep(name: "B", seconds: 27)], rounds: 2, prepareSeconds: 0, restSeconds: 0)
expect(TimeFit(exactly, minutes: 2)?.routine == exactly && TimeFit(exactly, minutes: 2)?.outcome == .fits, "Leave a routine alone when it already fits exactly")
let one = TimeFit(exactly, minutes: 1)!.routine
expect(one.rounds == 1 && one.steps.map(\.seconds) == [33, 27], "Half the time is half the rounds")
expect(TimeFit(Routine(), minutes: 10) == nil && TimeFit(invalid, minutes: 10) == nil, "Don't fit a routine that can't start")
expect(TimeFit.choices(for: Routine()).isEmpty, "No times for an empty routine")
let paused = Routine(name: "Long rests", steps: [StretchStep(seconds: 10)], prepareSeconds: 0, restSeconds: 120)
expect(TimeFit(paused, minutes: 2)?.routine.totalSeconds == 20 && TimeFit(paused, minutes: 2)?.spareSeconds == 100, "Long rests can leave time over, never push past it")
expect(TimeFit(duet, minutes: 0)?.spareSeconds == 0, "Nothing to spare when it can't be short enough")
expect(TimeFit(duet, minutes: 0)?.outcome == .tooShort && TimeFit(duet, minutes: .min)?.outcome == .tooShort, "Zero and negative time")
expect(TimeFit(duet, minutes: .max)?.routine == TimeFit(duet, minutes: 120)?.routine, "Huge times are capped")
let brief = Routine(name: "Brief", steps: [StretchStep(seconds: 5)], prepareSeconds: 0, restSeconds: 0)
expect(TimeFit(brief, minutes: 1)?.outcome == .tooLong && TimeFit(brief, minutes: 1)?.routine.totalSeconds == 30, "Tiny routine stops at its longest version")
expect(TimeFit.choices(for: brief) == [1], "Tiny routine still offers a time")
let fullDay = Routine(name: "Two hours", steps: [StretchStep(seconds: 720)], rounds: 10, prepareSeconds: 0, restSeconds: 0)
expect(fullDay.validationError == nil && TimeFit(fullDay, minutes: 120)?.routine == fullDay, "Two-hour routine keeps its own long holds")
expect(duet.holdTimesText == "30–60s" && brief.holdTimesText == "5s" && Routine().holdTimesText == "0s", "Hold time wording")

// The timer, the journal numbers and the sound track all follow the fitted session.
var pictured = duet
pictured.steps[0].photoData = Data([1, 2, 3]); pictured.steps[0].visualCues = [imageCue]; pictured.grouped = true
let shorter = TimeFit(pictured, minutes: 2)!.routine
expect(shorter != pictured && shorter.steps[0].photoData == Data([1, 2, 3]) && shorter.steps[0].cues == [imageCue] && shorter.grouped, "Photos, cues and side order come along")
var fittedClock = SessionClock(plan: SessionPlan(routine: shorter))
fittedClock.resume(at: time(0)); fittedClock.sample(at: time(5 + Double(shorter.steps[0].seconds)))
expect(fittedClock.completedHolds == 1, "A shortened hold counts once its own time is done")
near(fittedClock.practicedSeconds, Double(shorter.steps[0].seconds), "Practice time follows the shortened hold")
fittedClock.sample(at: time(120))
expect(fittedClock.finished && fittedClock.completedHolds == shorter.holdCount && fittedClock.plan.holdCount == shorter.holdCount, "A fitted session can be completed in full")
near(fittedClock.practicedSeconds, Double(shorter.steps.reduce(0) { $0 + $1.totalHoldSeconds } * shorter.rounds), "Fitted practice time is exact")
let fittedAudio = try AudioTrackRenderer.render(plan: fittedClock.plan, preferences: preferences)
defer { try? FileManager.default.removeItem(at: fittedAudio) }
let fittedSize = try Data(contentsOf: fittedAudio).count
expect(fittedSize == 44 + shorter.totalSeconds * 8000 * 2, "Sound track matches the fitted length")

// Practice calendar. Fixed calendars, so results don't depend on the machine running the tests.
func calendar(_ zone: String = "UTC", firstWeekday: Int = 2, _ identifier: Calendar.Identifier = .gregorian) -> Calendar {
    var result = Calendar(identifier: identifier)
    result.locale = Locale(identifier: "en_US"); result.timeZone = TimeZone(identifier: zone)!; result.firstWeekday = firstWeekday
    return result
}
func moment(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0, _ second: Int = 0, in calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
}
func practice(_ date: Date, _ seconds: Int) -> SessionRecord {
    SessionRecord(routineName: "Test", date: date, practicedSeconds: seconds, completedHolds: 1, totalHolds: 1, finished: true)
}
let utc = calendar()
let lateDecember = moment(2026, 12, 24, in: utc)
func monthOf(_ year: Int, _ month: Int, _ history: [SessionRecord] = [], today: Date = lateDecember, in calendar: Calendar = utc) -> PracticeMonth {
    PracticeMonth(containing: moment(year, month, 1, in: calendar), history: history, today: today, calendar: calendar)!
}
func leadingBlanks(_ month: PracticeMonth) -> Int { month.weeks[0].prefix { $0 == nil }.count }
func checkLayout(_ month: PracticeMonth, _ name: String) {
    expect(month.weeks.allSatisfy { $0.count == 7 } && month.weeks.flatMap { $0 }.compactMap { $0 } == month.days, "Rows of seven hold every day once: \(name)")
    expect(leadingBlanks(month) < 7 && month.weeks.last!.contains { $0 != nil }, "No empty rows: \(name)")
    expect(month.weekdays.count == 7, "Seven column titles: \(name)")
}

// 1 August 2026 is a Saturday.
for (weekday, blanks, initial, rows) in [(1, 6, "S", 6), (2, 5, "M", 6), (7, 0, "S", 5)] {
    let august = monthOf(2026, 8, in: calendar(firstWeekday: weekday))
    checkLayout(august, "August from weekday \(weekday)")
    expect(leadingBlanks(august) == blanks && august.weeks.count == rows && august.weekdays.first == initial, "First day of the week \(weekday)")
}
expect(monthOf(2026, 8).weekdays == ["M", "T", "W", "T", "F", "S", "S"], "Column titles from Monday")
expect(monthOf(2026, 2, in: calendar(firstWeekday: 1)).weeks.count == 4, "28 days can fill exactly four rows")
for (year, month, length) in [(2026, 2, 28), (2024, 2, 29), (2000, 2, 29), (1900, 2, 28), (2026, 4, 30), (2026, 12, 31)] {
    let days = monthOf(year, month).days
    expect(days.map(\.number) == Array(1...length), "\(length) days in \(year)-\(month)")
}

// Clock changes, including places where midnight itself is skipped.
for (zone, year, month, length) in [("Australia/Sydney", 2026, 4, 30), ("Australia/Sydney", 2026, 10, 31), ("Europe/London", 2026, 3, 31), ("America/New_York", 2026, 11, 30),
                                    ("America/Sao_Paulo", 2018, 11, 30), ("Asia/Beirut", 2024, 3, 31), ("Africa/Cairo", 2025, 4, 30), ("Asia/Amman", 2016, 4, 30)] {
    let local = calendar(zone)
    let history = (1...length).flatMap { day in [practice(moment(year, month, day, 1, 30, in: local), 60), practice(moment(year, month, day, 23, 59, 59, in: local), 60)] }
    let result = monthOf(year, month, history, in: local)
    checkLayout(result, zone)
    expect(result.days.map(\.number) == Array(1...length), "Every day once across a clock change: \(zone)")
    expect(result.days.allSatisfy { $0.sessions == 2 && $0.seconds == 120 }, "Sessions stay on their day across a clock change: \(zone)")
}

// Midnight and the turn of the year.
let nearMidnight = [practice(moment(2026, 1, 1, 0, 0, 0, in: utc), 60), practice(moment(2025, 12, 31, 23, 59, 59, in: utc), 90), practice(moment(2025, 12, 31, 0, 0, 0, in: utc), 30)]
let december = monthOf(2025, 12, nearMidnight), january = monthOf(2026, 1, nearMidnight)
expect(december.days.last?.sessions == 2 && december.seconds == 120 && december.practiceDays == 1, "The last second belongs to the old year")
expect(january.days.first?.sessions == 1 && january.seconds == 60, "Midnight belongs to the new year")
expect(PracticeMonth(containing: december.next!, history: [], today: lateDecember, calendar: utc)?.start == january.start, "Next crosses the year")
expect(PracticeMonth(containing: january.previous, history: [], today: lateDecember, calendar: utc)?.start == december.start, "Previous crosses the year")
let newYorkDay = calendar("America/New_York")
expect(monthOf(2025, 12, [nearMidnight[0]], in: newYorkDay).days.last?.sessions == 1, "Days follow the phone's own time zone")

// The streak agrees with the calendar, also where a clock change skips midnight.
for (zone, year, month, day) in [("UTC", 2026, 12, 24), ("Australia/Sydney", 2026, 10, 6), ("Australia/Sydney", 2026, 4, 7), ("America/Sao_Paulo", 2018, 11, 6), ("Asia/Beirut", 2024, 4, 2), ("Africa/Cairo", 2025, 4, 27)] {
    let local = calendar(zone), today = moment(year, month, day, in: local)
    let week = (0..<7).map { practice(local.date(byAdding: .day, value: -$0, to: today)!, 60) }
    expect(practiceStreak(week, today: today, calendar: local) == 7, "Seven days in a row: \(zone)")
    expect(practiceStreak(Array(week.dropFirst()), today: today, calendar: local) == 6, "Today is still open: \(zone)")
    expect(practiceStreak(Array(week.dropFirst(2)), today: today, calendar: local) == 0, "A missed day ends the streak: \(zone)")
    expect(practiceStreak(Array(week.prefix(3) + week.dropFirst(4)), today: today, calendar: local) == 3, "Count back to the gap: \(zone)")
}
expect(practiceStreak([], today: lateDecember, calendar: utc) == 0 && practiceStreak([practice(lateDecember, 29)], today: lateDecember, calendar: utc) == 0, "Short sessions don't make a streak")

// Today, and no way into the future.
let present = monthOf(2026, 12)
expect(present.isCurrent && present.next == nil && !december.isCurrent && december.next != nil, "Stop at the current month")
expect(present.days.filter(\.isToday).map(\.number) == [24] && present.days.filter(\.isFuture).map(\.number) == Array(25...31), "Mark today and later days")
expect(!december.days.contains { $0.isToday || $0.isFuture }, "No today in another month")
let firstMoment = monthOf(2026, 12, today: moment(2026, 12, 1, 0, in: utc)), lastMoment = monthOf(2026, 11, today: moment(2026, 11, 30, 23, 59, 59, in: utc))
expect(firstMoment.isCurrent && firstMoment.days[0].isToday && lastMoment.isCurrent && lastMoment.next == nil, "First and last moments of a month")
expect(monthOf(2026, 11, today: moment(2026, 12, 1, 0, in: utc)).next != nil, "The old month opens into the new one at midnight")

// What counts, and how it reads.
expect(present.summary == "Nothing here yet this month." && december.practiceDays == 1 && monthOf(2025, 6).summary == "A quiet month.", "No data")
expect(present.days[0].summary == "No practice" && present.days[0].hearts == 0, "Empty day")
let mixed = monthOf(2026, 12, [practice(moment(2026, 12, 2, in: utc), 29), practice(moment(2026, 12, 2, 13, in: utc), 29), practice(moment(2026, 12, 3, in: utc), 30),
                               practice(moment(2026, 12, 3, 14, in: utc), 10), practice(moment(2026, 12, 4, in: utc), -5), practice(moment(2026, 12, 5, in: utc), 0)])
expect(mixed.days[1].sessions == 0 && mixed.days[1].hearts == 0 && mixed.days[1].summary == "58 seconds, a short session", "Short sessions don't add up to one that counts")
expect(mixed.days[2].sessions == 1 && mixed.days[2].seconds == 40 && mixed.days[2].summary == "40 seconds, 1 session", "Thirty seconds counts")
expect(mixed.days[3].seconds == 0 && mixed.days[4].summary == "No practice", "Damaged and empty times are harmless")
expect(mixed.summary == "1 minute · 1 session · 1 practice day" && mixed.seconds == 98, "Month total keeps all stretching time")
expect(practice(origin, 30).counts && !practice(origin, 29).counts, "One rule for the calendar, streak and goal")
for (seconds, hearts) in [(29, 0), (30, 1), (299, 1), (300, 2), (899, 2), (900, 3), (1_000_000_000, 3)] {
    expect(monthOf(2026, 12, [practice(lateDecember, seconds)]).days[23].hearts == hearts, "Hearts for \(seconds) seconds")
}
expect(monthOf(2026, 12, [practice(lateDecember, 750), practice(lateDecember, 60)]).days[23].summary == "13 minutes, 2 sessions", "VoiceOver wording")

// Other device calendars lay out their own months.
for identifier in [Calendar.Identifier.buddhist, .japanese, .hebrew, .islamicUmmAlQura, .islamicCivil, .persian, .chinese, .coptic, .ethiopicAmeteMihret, .indian, .republicOfChina, .iso8601] {
    let local = calendar("Asia/Tokyo", firstWeekday: 7, identifier)
    var month = PracticeMonth(containing: lateDecember, history: [practice(lateDecember, 60)], today: lateDecember, calendar: local)!
    expect(month.practiceDays == 1 && month.next == nil && month.days.contains { $0.isToday && $0.sessions == 1 }, "Today's practice in \(identifier)")
    for _ in 1...40 {
        checkLayout(month, "\(identifier)")
        expect(month.days.map(\.number) == Array(1...month.days.count), "Days in order in \(identifier)")
        let earlier = PracticeMonth(containing: month.previous, history: [], today: lateDecember, calendar: local)!
        expect(earlier.next == month.start, "Months join up in \(identifier)")
        month = earlier
    }
}

// The length chosen in Fit my time is optional in saves, backups and unfinished sessions.
var fittedRecord = practice(lateDecember, 60)
expect(fittedRecord.fittedSeconds == nil && fittedRecord.fittedText == nil, "Other sessions have no fitted length")
let plainRecord = try JSONEncoder().encode(fittedRecord)
expect(!String(decoding: plainRecord, as: UTF8.self).contains("fittedSeconds"), "Without the field, a record is the same as in older versions")
let plainBack = try JSONDecoder().decode(SessionRecord.self, from: plainRecord)
expect(plainBack.id == fittedRecord.id && plainBack.fittedSeconds == nil, "An unfinished session from an older version is recovered")
fittedRecord.fittedSeconds = 115
let recovered = try JSONDecoder().decode(SessionRecord.self, from: JSONEncoder().encode(fittedRecord))
expect(recovered.fittedSeconds == 115 && recovered.fittedText == "1m 55s version", "An unfinished fitted session keeps its length")
let fittedBackup = AppData(routines: [routine], history: [fittedRecord, practice(origin, 60)])
if case .backup(let file) = try ImportedFile.read(JSONEncoder().encode(FullBackup(data: fittedBackup))) {
    let back = file.data
    expect(back.history.map(\.fittedSeconds) == [115, nil] && back.routines == [routine], "Full backup keeps the fitted length")
} else { expect(false, "Recognise a backup with a fitted session") }
let olderSave = """
{"version":5,"routines":[],"preferences":{"beeps":true,"countdown":true,"voice":true,"haptics":false,"ambient":false,"keepAwake":true,"weeklyGoal":3,"reminderEnabled":false,"reminderHour":19,"reminderMinute":0},
"history":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","routineName":"Silky legs","date":700000000,"practicedSeconds":95,"completedHolds":3,"totalHolds":4,"finished":true,"feeling":"Relaxed","note":"Lovely"}]}
"""
let opened = try JSONDecoder().decode(AppData.self, from: Data(olderSave.utf8)).checked()
expect(opened.history.first?.note == "Lovely" && opened.history.first?.fittedSeconds == nil && opened.history.first?.counts == true, "A 2.3 save still opens")

/// Every colour keeps its brightness, so the contrast that was checked for the rose look stays the same.
func checkLook() throws {
    let shades = [(0x4A2E3B, 0xFFF7F9), (0x7D5C66, 0xFFF7F9), (0xA83B63, 0xF6DBE4), (0xFFFFFF, 0xA83B63), (0xFBEAF0, 0x1A1216), (0xCDB0BB, 0x2B1D24), (0xF598B8, 0x4D2C3A), (0xFBEAF0, 0x7A3F56)]
    var looks = AppLook.Theme.allCases.map { theme in
        var look = AppLook()
        look.theme = theme
        return look
    }
    for custom in [0xFFFF00, 0x00FF00, 0x0000FF, 0xFF0000, 0x000000, 0xFFFFFF, 0x808080] {
        var look = AppLook()
        look.theme = .custom
        look.custom = custom
        looks.append(look)
    }
    for look in looks {
        for (words, page) in shades {
            let before = Shade(words).contrast(Shade(page)), after = Shade(look.tint(words)).contrast(Shade(look.tint(page)))
            precondition(abs(after - before) / before < 0.05, "\(look.theme) \(String(words, radix: 16)) on \(String(page, radix: 16)): \(before) became \(after)")
        }
        let copy = try JSONDecoder().decode(AppLook.self, from: JSONEncoder().encode(look))
        precondition(copy == look)
    }
    precondition(AppLook().tint(0xC52E61) == 0xC52E61 && looks[1].tint(0xC52E61) != 0xC52E61)
    precondition(looks[1].tint(0xFFFFFF) == 0xFFFFFF && looks[1].tint(0) == 0)
    // Green stays green, unless green is the chosen colour.
    let sage = looks[AppLook.Theme.allCases.firstIndex(of: .sage)!]
    precondition(looks[1].tint(0x418573) == 0x418573 && sage.tint(0x418573) != 0x418573)
    let unknown = try JSONDecoder().decode(AppLook.self, from: Data(#"{"theme":"Neon","text":"Book","custom":-4}"#.utf8))
    precondition(unknown.theme == .original && unknown.text == .book && unknown.custom == nil && unknown.size == .standard)
}
try checkLook()
expect(Shade(0xF598B8).contrast(Shade(0x4D2C3A)) >= 4.5 && Shade(0xCDB0BB).contrast(Shade(0x2B1D24)) >= 4.5 && Shade(0xFFFFFF).contrast(Shade(0xA83B63)) >= 4.5 && Shade(0xFBEAF0).contrast(Shade(0x7A3F56)) >= 4.5, "Words are readable in dark mode")

// The recorded voice.
expect(SpokenCue.clip("Child’s pose, left side.") == "child-s-pose-left-side" && SpokenCue.clip("Child's Pose, Left side.") == "child-s-pose-left-side", "Quotes and capitals don't matter")
expect(SpokenCue.clip("Cat–cow.") == SpokenCue.clip("cat-cow") && SpokenCue.clip("Plié.") == "plie", "Dashes and accents don't matter")
var slowerDuo = duo
slowerDuo.restSeconds = 4
expect(SessionPlan(routine: slowerDuo).phases.prefix(3).map(SpokenCue.words) == [["Get ready."], ["Forward lunge, left side."], ["Up next.", "Reverse lunge, left side."]], "Words for each part of a session")
expect(SpokenCue.words(for: duetPlan.phases[2]) == ["Rest."], "A short rest has no time for the next name")
let voiceFolder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("PetalStretch/Resources/Voice")
var recorded = ["Get ready.", "Rest.", "Up next."] + SpokenCue.preview
for name in Catalog.entries.map(\.pose.title) + [StretchStep().name] { recorded += [name + ".", name + ", left side.", name + ", right side."] }
for words in recorded {
    expect(FileManager.default.fileExists(atPath: voiceFolder.appendingPathComponent(SpokenCue.clip(words) + ".m4a").path), "Recording of \(words)")
}
expect(opened.preferences.usesRecordedVoice && opened.preferences.recordedVoice == nil, "Older saves use the recorded voice")

if let fixture = CommandLine.arguments.dropFirst().first {
    let importedFixture = try RoutineArchive.readTransfer(Data(contentsOf: URL(fileURLWithPath: fixture)))
    expect(importedFixture.routines.first?.totalSeconds == 22, "Read original Petal Stretch sample export")
}
// Commands are resolved at the instant of the tap, even if the UI is a tick behind.
func checkLateControls() {
    var clock = SessionClock(plan: duetPlan)
    clock.resume(at: time(0))
    clock.sample(at: time(2.95))
    clock.move(.skip, at: time(3.15))
    near(clock.elapsed, 8, "Skip after preparation advances the current hold")
    near(clock.practicedSeconds, 0.15, "Only the fraction actually held counts")
    expect(clock.phase?.kind == .rest && clock.phase?.step?.name == "Reverse lunge", "Grouped next move survives a delayed skip")
    expect(clock.phase?.spokenTitle == "Breathe & change · Next Reverse lunge, Left side", "The next side is attached to the move")
    expect(clock.phase?.hasCountdown == false, "A two-second rest has no competing countdown")
    clock.pause(at: time(3.2))
    clock.move(.skip, at: time(50))
    expect(!clock.isRunning && clock.phase?.title == "Reverse lunge", "Seeking while paused stays silent and paused")
    clock.move(.previous, at: time(60))
    near(clock.elapsed, 8, "Previous interval returns to rest")
    clock.resume(at: time(100))
    clock.move(.restart, at: time(102.1))
    near(clock.elapsed, 10, "Restart resolves the new hold at a boundary")
    clock.move(.previous, at: time(110.1))
    near(clock.elapsed, 15, "Previous resolves the preceding rest in grouped order")
    clock.move(.skip, at: time(300))
    expect(clock.finished && !clock.isRunning, "A delayed command cannot revive a finished session")

    var threshold = SessionClock(plan: SessionPlan(routine: Routine(steps: [StretchStep(seconds: 30)], prepareSeconds: 0)))
    threshold.resume(at: time(0))
    threshold.sample(at: time(29.65))
    expect(threshold.loggedSeconds == 29, "Do not round a short session up to a weekly goal")
    threshold.sample(at: time(30))
    expect(threshold.loggedSeconds == 30, "Thirty real seconds count")

    let rest = SessionPlan(routine: slowerDuo).phases[2]
    expect(SpokenCue.words(for: rest, remaining: 2) == ["Rest."], "A resumed rest uses only the time left")
    expect(SpokenCue.words(for: rest, remaining: 0.2).isEmpty, "Do not start a stale phrase")
    expect(!SpokenCue.fits(durations: [1, 2.79], speed: 0.36, remaining: 4), "Slow, long cue needs a shorter alternative")
    expect(SpokenCue.fits(durations: [1, 2.79], speed: 0.45, remaining: 4), "Normal speed fits")
    for grouped in [true, false] {
        var edited = divided
        edited.grouped = grouped
        edited.steps.swapAt(0, 1)
        edited.restSeconds = 6
        let timeline = SessionPlan(routine: edited)
        for phase in timeline.phases where phase.kind == .rest {
            let next = timeline.phases[phase.id + 1]
            expect(SpokenCue.words(for: phase).last == SpokenCue.words(for: next).first, "Next cue matches hold after reordering, across groups and rounds")
        }
    }
}
checkLateControls()

func checkExtendedPractice() throws {
    let pair = Routine(name: "Pair", steps: [StretchStep(name: "A", seconds: 5), StretchStep(name: "B", seconds: 5)],
                       prepareSeconds: 0, restSeconds: 0)
    var late = SessionClock(plan: SessionPlan(routine: pair))
    late.resume(at: time(0))
    late.sample(at: time(4.9))
    expect(!late.holdLonger(by: 15, at: time(5.04)), "A delayed tap on A cannot extend B")
    expect(late.phase?.title == "B" && late.plan.duration == 10 && late.completedHolds == 1, "Resolve the boundary without changing the plan")
    var limited = SessionPlan(routine: pair)
    for amount in [0, -1, Int.max] {
        expect(!limited.extend(0, by: amount) && limited.duration == 10, "Invalid extensions leave both holds untouched")
    }
    expect(limited.extend(0, by: 880) && limited.canExtend(0, by: 15), "The last legal extension is available")
    expect(limited.extend(0, by: 15) && !limited.canExtend(0, by: 15), "Hide the action once the limit is reached")

    var clock = SessionClock(plan: SessionPlan(routine: pair))
    clock.resume(at: time(0))
    expect(clock.holdLonger(by: 15, at: time(2)), "Add time while running")
    clock.pause(at: time(4))
    expect(clock.holdLonger(by: 15, at: time(95)) && !clock.isRunning, "Add time while paused")
    clock.resume(at: time(104))
    clock.sample(at: time(129.9))
    expect(clock.loggedSeconds == 29 && clock.completedHolds == 1, "Only actual practice counts towards the weekly goal")
    clock.sample(at: time(135))
    expect(clock.phase?.title == "B" && clock.phase?.start == 35, "The next cue moves by both extensions")
    clock.sample(at: time(140))
    expect(clock.finished && clock.loggedSeconds == 40 && clock.completedHolds == 2, "No duplicate credit or pause time")
    expect(clock.plan.routine == pair && pair.totalSeconds == 10, "Extensions do not edit the saved routine")

    let monday = moment(2026, 9, 28, in: utc)
    var data = AppData(routines: [pair])
    data.plan = [PlannedSession(weekday: 2, routineID: pair.id)]
    data.preferences.reminderEnabled = true
    data.preferences.remindOnPlannedDays = true
    data.history = [SessionRecord(routineName: pair.name, date: monday, practicedSeconds: clock.loggedSeconds,
                                  completedHolds: clock.completedHolds, totalHolds: clock.plan.holdCount, finished: true, routineID: pair.id)]
    let shelf = PhotoShelf(folder: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    let bytes = try FullBackup(data: data).automaticFile(from: shelf)
    guard case .backup(let backup) = try ImportedFile.read(bytes) else { fatalError("Expected full backup") }
    var restored = AppData(routines: [])
    try backup.restore(to: shelf) { restored = $0 }
    expect(restored.history.first?.practicedSeconds == 40 && restored.routines.first?.totalSeconds == 10, "Restore actual time and original routine separately")
    expect(restored.reminders.map(\.id) == ["petal.daily.2"], "Planned-only reminders survive automatic backup")
    let saved = restored.reminders[0]
    func matches(_ reminder: Reminder) -> Bool {
        reminder.matches(id: saved.id, schedule: saved.schedule, repeats: true, words: saved.words)
    }
    expect(matches(saved), "A matching scheduled reminder can stay in place")
    restored.preferences.reminderMinute = 15
    expect(!matches(restored.reminders[0]), "A time change must replace a reminder with the same ID")
    restored.preferences.reminderMinute = saved.minute
    restored.routines[0].name = "New name"
    expect(!matches(restored.reminders[0]), "A stale routine name must also be replaced on relaunch")
    expect(restored.reminders.map(\.words) == ["Planned for today: New name."], "Plan reminders follow a rename")
    expect(WeekPlan.days(restored, today: monday, calendar: utc).first(where: \.isToday)?.isDone == true, "The planned day stays complete")
    expect(restored.doneText(restored.routines[0], today: monday, calendar: utc) == "Done once, today", "The renamed routine has one completion")
}
try checkExtendedPractice()

func checkWeeklyProgress() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Australia/Adelaide")!
    calendar.firstWeekday = 2
    let monday = calendar.date(from: DateComponents(year: 2026, month: 9, day: 28))!
    let week = calendar.dateInterval(of: .weekOfYear, for: monday)!
    var twin = duo.duplicated()
    twin.name = duo.name
    var state = AppData(routines: [duo, twin])
    state.plan = state.routines.map { PlannedSession(weekday: 2, routineID: $0.id) }
    var old = practice(monday, 30)
    old.routineName = duo.name
    state.history = [old, practice(week.end, 30), practice(monday - 1, 30), practice(week.end - 1, 29)]
    expect(WeekPlan.sessions(state.history, in: week).map(\.id) == [old.id], "Next Monday is excluded, even across daylight saving")
    func done() -> [Bool] { WeekPlan.days(state, today: monday, calendar: calendar)[0].items.map(\.done) }
    expect(done() == [false, false], "Ambiguous older entry cannot check off two routines")
    func summary(_ routine: Routine) -> String? { state.doneText(routine, today: monday, calendar: calendar) }
    expect(summary(duo) == nil && summary(twin) == nil, "The routine summaries also exclude ambiguous older sessions")
    state.routines.removeLast()
    expect(done() == [true] && summary(duo) == "Done once, today", "A unique name still matches an older journal entry")
    state.routines.append(twin)
    state.history[0].routineID = twin.id
    state.history[0].routineName = "Earlier name"
    expect(done() == [false, true], "Stable IDs win after a rename")
    expect(summary(duo) == nil && summary(twin) == "Done once, today", "Only the matching routine summary gets credit")
    state.history.append(old)
    expect((try? state.checked()) == nil, "Reject duplicate journal IDs before restore")
    state.history.removeLast()
    state.history[0].practicedSeconds = Int.max
    expect((try? state.checked()) == nil, "A corrupt total cannot overflow Progress")
    state.history[0].practicedSeconds = -1
    expect((try? state.checked()) == nil, "Negative journal times are rejected")
}
try checkWeeklyProgress()
BackupTests.run()
try FlexibilityTests.run()
try SessionExtrasTests.run()
print("PASS: \(checks) assertions covering timers, library, migration, exports, audio, the practice calendar, flexibility and the weekly plan.")
