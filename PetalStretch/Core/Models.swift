import Foundation

enum BodyArea: String, Codable, CaseIterable, Identifiable {
    case fullBody = "Full body", upper = "Upper body", lower = "Lower body", back = "Back & hips"
    var id: String { rawValue }
}

enum Pose: String, Codable, CaseIterable, Identifiable {
    case custom, reach, shoulder, triceps, neck, chest, sideBend, hamstring, butterfly, calf, quad, figureFour, child, lunge, catCow
    case seatedTwist, seatedSide, seatedHamstring, standingFold, kneeChest, supineTwist, openBook, puppy, downDog, cobra, sphinx, pigeon, reclinedButterfly, wrist, forwardLunge, reverseLunge
    case legSwings, hipRocks, skandasana, halfFrog, middleSplits, foldLunge, reverseQuad, frontSplits, swanArms, camel, pancake, arabesque, seal, extensions, bowLift, bentBridge, straightBridge
    var id: String { rawValue }
    var title: String {
        switch self {
        case .legSwings: return "Leg swings"
        case .hipRocks: return "Hip rock openers"
        case .skandasana: return "Skandasana shifts"
        case .halfFrog: return "Half frog"
        case .middleSplits: return "Middle splits"
        case .foldLunge: return "Forward fold lunge"
        case .reverseQuad: return "Reverse quad stretch"
        case .frontSplits: return "Front splits"
        case .swanArms: return "Swan arms"
        case .camel: return "Camel pose"
        case .pancake: return "Pancake"
        case .arabesque: return "Arabesque leg lift"
        case .seal: return "Seal stretch"
        case .extensions: return "Back extensions"
        case .bowLift: return "Bow pose lift"
        case .bentBridge: return "Bent-knee bridge"
        case .straightBridge: return "Straight-knee bridge"
        case .custom: return "Ballet slippers (custom)"
        case .reach: return "Overhead reach"
        case .shoulder: return "Cross-body shoulder"
        case .triceps: return "Overhead triceps"
        case .neck: return "Gentle neck tilt"
        case .chest: return "Doorway chest"
        case .sideBend: return "Standing side reach"
        case .hamstring: return "Lying hamstring"
        case .butterfly: return "Seated butterfly"
        case .calf: return "Wall calf"
        case .quad: return "Standing quadriceps"
        case .figureFour: return "Lying figure four"
        case .child: return "Child’s pose"
        case .lunge: return "Kneeling hip flexor"
        case .catCow: return "Cat–cow"
        case .seatedTwist: return "Seated spinal twist"
        case .seatedSide: return "Seated side reach"
        case .seatedHamstring: return "Seated hamstring"
        case .standingFold: return "Soft-knee forward fold"
        case .kneeChest: return "Single knee to chest"
        case .supineTwist: return "Lying knee twist"
        case .openBook: return "Side-lying open book"
        case .puppy: return "Puppy stretch"
        case .downDog: return "Downward dog"
        case .cobra: return "Low cobra"
        case .sphinx: return "Sphinx"
        case .pigeon: return "Supported pigeon"
        case .reclinedButterfly: return "Reclined butterfly"
        case .forwardLunge: return "Forward lunge"
        case .reverseLunge: return "Reverse lunge"
        case .wrist: return "Wrist extensor stretch"
        }
    }
}

struct StretchStep: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = "My stretch"
    var seconds = 30
    var bothSides = false
    var area: BodyArea = .fullBody
    var pose: Pose = .custom
    var instructions = ""
    /// A new photo has no file yet. Set photoFile after this, not before.
    var photoData: Data? { didSet { photoFile = nil } }
    /// Where the photo is kept on this iPhone. Exports and backups carry the photo itself.
    var photoFile: UUID?
    var visualCues: [VisualCue]?
    func freshCopy() -> StretchStep {
        var copy = self
        copy.id = UUID()
        return copy
    }
    var cues: [VisualCue] { visualCues ?? [] }
    var totalHoldSeconds: Int { seconds * (bothSides ? 2 : 1) }
}

struct Routine: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = "My routine"
    var subtitle = "A little time for you"
    var symbol = "sparkles"
    var emoji: String?
    var steps: [StretchStep] = []
    var rounds = 1
    var prepareSeconds = 5
    var restSeconds = 5
    var isFavorite = false
    var createdAt = Date()
    // Missing on older routines, which always switched after each move.
    var groupSides: Bool?
    /// When the hold times last changed, or longer ones were turned down. Missing before version 2.10.
    var holdsSince: Date?
    var hideProgression: Bool?
    var grouped: Bool {
        get { groupSides == true }
        set { groupSides = newValue }
    }
    var holdCount: Int { steps.reduce(0) { $0 + ($1.bothSides ? 2 : 1) } * rounds }
    var totalSeconds: Int {
        guard !steps.isEmpty else { return 0 }
        return prepareSeconds + steps.reduce(0) { $0 + $1.totalHoldSeconds } * rounds + max(0, holdCount - 1) * restSeconds
    }
    func duplicated() -> Routine {
        var copy = self
        copy.hideProgression = nil; copy.holdsSince = nil
        copy.id = UUID(); copy.name = String(name.prefix(100 - 7)) + " · copy"; copy.createdAt = Date()
        copy.steps = steps.map { var step = $0; step.id = UUID(); return step }
        return copy
    }
    /// A copy of a starter flow. It keeps its name unless one of these already has it.
    func adopted(beside routines: [Routine]) -> Routine {
        var copy = duplicated()
        if !routines.contains(where: { $0.name.lowercased() == name.lowercased() }) { copy.name = name }
        return copy
    }
    var validationError: String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give your routine a name." }
        if name.count > 100 || subtitle.count > 300 { return "Please shorten the routine name or description." }
        if (emoji?.count ?? 0) > 3 { return "Use up to three emoji or characters for your routine icon." }
        if steps.isEmpty { return "Add at least one stretch." }
        if steps.count > 100 { return "A routine can contain up to 100 stretches." }
        if !(1...10).contains(rounds) || !(0...60).contains(prepareSeconds) || !(0...120).contains(restSeconds) { return "Check the rounds, preparation and rest times." }
        if Set(steps.map(\.id)).count != steps.count { return "This routine contains duplicate stretch identifiers." }
        for step in steps {
            if step.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || step.name.count > 120 { return "Each stretch needs a name of up to 120 characters." }
            if !(5...900).contains(step.seconds) { return "Use a hold time between 5 seconds and 15 minutes." }
            if step.instructions.count > 3000 { return "Keep stretch notes below 3,000 characters." }
            if (step.photoData?.count ?? 0) > 2_000_000 { return "A stretch photo is too large." }
            if step.cues.count > 10 { return "Add up to 10 visual links per stretch." }
            if Set(step.cues.map(\.id)).count != step.cues.count { return "This stretch contains duplicate visual links." }
            for cue in step.cues { if let error = cue.validationError { return error } }
        }
        if totalSeconds > 7200 { return "Keep each session within two hours." }
        return nil
    }
}

struct Preferences: Codable, Equatable {
    var beeps = true
    var countdown = true
    var voice = true
    /// Missing until someone chooses. The recorded voice is used unless this is false.
    var recordedVoice: Bool?
    var usesRecordedVoice: Bool { recordedVoice != false }
    var englishVoiceID: String?
    var speechRate: Double?
    var haptics = false
    var ambient = false
    var keepAwake = true
    var weeklyGoal = 3
    var reminderEnabled = false
    var reminderHour = 19
    var reminderMinute = 0
    /// Missing until someone chooses. The reminder comes every day unless this is true.
    var remindOnPlannedDays: Bool?
    var weekdayMinutes: [Int: Int]?
}

struct SessionRecord: Identifiable, Codable {
    var id = UUID()
    var routineName: String
    var date = Date()
    var practicedSeconds: Int
    var completedHolds: Int
    var totalHolds: Int
    var finished: Bool
    var feeling: String = ""
    var note: String = ""
    // The length of the version started from Fit my time. Missing for other sessions and older entries.
    var fittedSeconds: Int?
    // Missing on entries from before version 2.8.
    var routineID: UUID?
    /// Seconds in each body area, by its name. Missing on entries from before version 2.10.
    var areaSeconds: [String: Int]?
    var fittedText: String? {
        guard let fittedSeconds, fittedSeconds > 0 else { return nil }
        return durationText(fittedSeconds) + " version"
    }
    /// Shorter sessions stay in the journal, but don’t count toward days, streaks or goals.
    var counts: Bool { practicedSeconds >= 30 }
    var complete: Bool { finished && completedHolds == totalHolds }
}

struct AppData: Codable {
    static let currentVersion = 6
    var version = AppData.currentVersion
    var routines: [Routine]
    var deletedRoutines: [Routine]?
    var history: [SessionRecord] = []
    var preferences = Preferences()

    // Missing until someone uses them, and in data from before version 2.8.
    var flexibility: FlexibilityLog?
    var weeklyPlan: [PlannedSession]?

    var savedMoves: [StretchStep]?
    var moves: [StretchStep] { savedMoves ?? [] }
    mutating func saveMove(_ move: StretchStep) {
        var updated = moves
        if let index = updated.firstIndex(where: { $0.id == move.id }) {
            updated[index] = move
        } else { updated.append(move) }
        savedMoves = updated
    }

    /// One-time migration also fixes the tone for people who already installed v1.
    mutating func migrateToCurrentVersion() {
        if version == 1 { preferences.ambient = false; preferences.haptics = false }
        if version < 5 {
            routines = routines.map { $0.matchingArtwork() }
            savedMoves = savedMoves?.map { $0.matchingArtwork() }
        }
        // Version 6 keeps stretch photos in their own files, which AppStore writes.
        version = AppData.currentVersion
    }
}

struct RoutineArchive: Codable {
    var format = "PetalStretch.routines"
    var version = 3
    var routines: [Routine]
    var savedMoves: [StretchStep]?
}

func clockText(_ seconds: Int) -> String {
    let value = max(0, seconds)
    return String(format: "%d:%02d", value / 60, value % 60)
}

func durationText(_ seconds: Int) -> String {
    if seconds < 60 { return "\(seconds) sec" }
    let minutes = seconds / 60, remainder = seconds % 60
    return remainder == 0 ? "\(minutes) min" : "\(minutes)m \(remainder)s"
}
