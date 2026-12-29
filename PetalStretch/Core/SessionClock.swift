import Foundation

struct SessionPhase: Identifiable {
    enum Kind { case prepare, hold, rest }
    var id: Int
    var kind: Kind
    var title: String
    var seconds: Int
    /// Added by the person during the session, and included in seconds.
    var extraSeconds = 0
    var step: StretchStep?
    var side: String?
    var round: Int
    var start: TimeInterval
    var end: TimeInterval { start + Double(seconds) }
    var spokenTitle: String { side.map { "\(title), \($0) side" } ?? title }
}

struct PlannedHold: Identifiable {
    let id: Int
    let step: StretchStep
    let side: String?
    var label: String { step.name + (side.map { " · \($0)" } ?? "") }
}

extension Routine {
    /// One shared ordering for the editor preview, details, alerts, audio and timer.
    /// Single holds divide neighbouring groups and run only once.
    var roundHolds: [PlannedHold] {
        var result = [PlannedHold]()
        var pending = [StretchStep]()
        func append(_ step: StretchStep, _ side: String?) {
            result.append(PlannedHold(id: result.count, step: step, side: side))
        }
        func flushRight() {
            for step in pending { append(step, "Right") }
            pending.removeAll(keepingCapacity: true)
        }
        for step in steps {
            if step.bothSides {
                append(step, "Left")
                pending.append(step)
                if !grouped { flushRight() }
            } else {
                flushRight()
                append(step, nil)
            }
        }
        flushRight()
        return result
    }
}

struct SessionPlan {
    var routine: Routine
    var phases: [SessionPhase] = []
    var duration: TimeInterval { phases.last?.end ?? 0 }
    var holdCount: Int { phases.filter { $0.kind == .hold }.count }

    init(routine: Routine) {
        self.routine = routine
        var holds: [(StretchStep, String?, Int)] = []
        let order = routine.roundHolds
        for round in 1...max(1, routine.rounds) {
            for hold in order { holds.append((hold.step, hold.side, round)) }
        }
        guard !holds.isEmpty else { return }
        func append(_ kind: SessionPhase.Kind, _ title: String, _ seconds: Int, _ step: StretchStep?, _ side: String?, _ round: Int) {
            guard seconds > 0 else { return }
            let phase = SessionPhase(id: phases.count, kind: kind, title: title, seconds: seconds, step: step, side: side, round: round, start: phases.last?.end ?? 0)
            phases.append(phase)
        }
        append(.prepare, "Get comfortable", routine.prepareSeconds, holds[0].0, holds[0].1, 1)
        for (index, hold) in holds.enumerated() {
            append(.hold, hold.0.name, hold.0.seconds, hold.0, hold.1, hold.2)
            if index < holds.count - 1 {
                let next = holds[index + 1]
                append(.rest, "Breathe & change", routine.restSeconds, next.0, next.1, next.2)
            }
        }
    }

    /// Makes one hold longer and moves everything after it. Returns false when it would pass a limit.
    mutating func extend(_ id: Int, by seconds: Int) -> Bool {
        guard let index = phases.firstIndex(where: { $0.id == id }), phases[index].kind == .hold,
              phases[index].seconds + seconds <= 900, Int(duration) + seconds <= 7200 else { return false }
        phases[index].seconds += seconds
        phases[index].extraSeconds += seconds
        for later in phases.indices where later > index { phases[later].start += Double(seconds) }
        return true
    }

    func phase(at elapsed: TimeInterval) -> SessionPhase? {
        phases.first { elapsed >= $0.start && elapsed < $0.end }
    }
}

/// Absolute deadlines prevent timer drift. Timer callbacks only refresh the view.
/// Seeking changes the playhead without awarding practice time for skipped holds.
struct SessionClock {
    private(set) var plan: SessionPlan
    private(set) var elapsed: TimeInterval = 0
    private(set) var isRunning = false
    private(set) var practicedSeconds: TimeInterval = 0
    private(set) var heldByPhase: [Int: TimeInterval] = [:]
    private var base: TimeInterval = 0
    private var anchor: Date?
    var finished: Bool { elapsed >= plan.duration }
    var phase: SessionPhase? { plan.phase(at: elapsed) }
    var completedHolds: Int {
        plan.phases.filter { $0.kind == .hold && (heldByPhase[$0.id] ?? 0) >= Double($0.seconds - $0.extraSeconds) - 0.05 }.count
    }

    init(plan: SessionPlan) { self.plan = plan }
    mutating func resume(at now: Date = Date()) {
        guard !isRunning && !finished else { return }
        base = elapsed; anchor = now; isRunning = true
    }
    mutating func sample(at now: Date = Date()) {
        guard isRunning, let anchor else { return }
        let next = min(plan.duration, max(elapsed, base + now.timeIntervalSince(anchor)))
        for phase in plan.phases where phase.kind == .hold {
            let delta = max(0, min(next, phase.end) - max(elapsed, phase.start))
            practicedSeconds += delta
            heldByPhase[phase.id, default: 0] += delta
        }
        elapsed = next
        if finished { isRunning = false; self.anchor = nil; base = elapsed }
    }
    /// Only the stretch happening now can be made longer. Its usual length is still enough for a full hold.
    @discardableResult mutating func holdLonger(by seconds: Int, at now: Date = Date()) -> Bool {
        sample(at: now)
        guard !finished, let phase, phase.kind == .hold else { return false }
        return plan.extend(phase.id, by: seconds)
    }
    mutating func pause(at now: Date = Date()) {
        sample(at: now); isRunning = false; base = elapsed; anchor = nil
    }
    mutating func seek(to target: TimeInterval, at now: Date = Date()) {
        sample(at: now)
        elapsed = min(plan.duration, max(0, target)); base = elapsed
        anchor = isRunning ? now : nil
        if finished { isRunning = false; anchor = nil }
    }
}
