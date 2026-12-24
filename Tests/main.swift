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
for template in Catalog.templates {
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
if case .backup(let back) = try ImportedFile.read(fullBytes) {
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
if let fixture = CommandLine.arguments.dropFirst().first {
    let importedFixture = try RoutineArchive.readTransfer(Data(contentsOf: URL(fileURLWithPath: fixture)))
    expect(importedFixture.routines.first?.totalSeconds == 22, "Read original Petal Stretch sample export")
}
print("PASS: \(checks) assertions covering timers, library, migration, exports and audio.")
