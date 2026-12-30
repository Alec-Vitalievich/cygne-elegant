import SwiftUI
import AVFoundation
import MediaPlayer

@MainActor
final class SessionController: ObservableObject {
    @Published private(set) var clock: SessionClock?
    @Published private(set) var preparing = false
    @Published private(set) var result: SessionRecord?
    @Published var message: String?
    @Published var isPresented = false
    private var prefs = Preferences()
    private var timer: Timer?
    private var player: AVAudioPlayer?
    private var cue: AVAudioPlayer?
    private var iPhoneVoice: AVSpeechSynthesisVoice?
    private let guide = GuideVoice()
    private var trackURL: URL?
    private var buildTask: Task<Void, Never>?
    private var renderTask: Task<URL, Error>?
    private var lastPhaseID: Int?
    private var lastCountdown: Int?
    private var keptSeconds: TimeInterval = 0
    private var isInBackground = false
    private var pausedByAudio = false
    private var store: AppStore?
    private var sessionID = UUID()
    private var fittedSeconds: Int?
    private var notificationToken: NSObjectProtocol?
    private var routeToken: NSObjectProtocol?
    private var commands: [(MPRemoteCommand, Any)] = []
    var active: Bool { preparing || clock != nil }
    var phase: SessionPhase? { clock?.phase }
    var remaining: Int { clock.map(Self.secondsLeft) ?? 0 }
    private static func secondsLeft(_ clock: SessionClock) -> Int { clock.phase.map { max(0, Int(ceil($0.end - clock.elapsed))) } ?? 0 }
    var totalRemaining: Int { guard let clock else { return 0 }; return max(0, Int(ceil(clock.plan.duration - clock.elapsed))) }
    var nextHold: SessionPhase? {
        guard let clock, let phase = clock.phase else { return nil }
        return clock.plan.phases.first { $0.id > phase.id && $0.kind == .hold }
    }

    init() {
        let temporary = FileManager.default.temporaryDirectory
        if let leftovers = try? FileManager.default.contentsOfDirectory(at: temporary, includingPropertiesForKeys: nil) {
            for url in leftovers where url.lastPathComponent.hasPrefix("petal-session-") && url.pathExtension == "wav" { try? FileManager.default.removeItem(at: url) }
        }
        notificationToken = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] notification in
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in self?.pauseForAudio("Session paused for an audio interruption. Resume when you’re ready.") }
        }
        routeToken = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] notification in
            guard let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt, reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            Task { @MainActor in self?.pauseForAudio("Audio device disconnected. Your session is paused.") }
        }
    }

    func start(_ routine: Routine, store: AppStore, fitted: Bool = false, checkpoint: PracticeCheckpoint? = nil) {
        guard !active else { isPresented = true; return }
        if let error = routine.validationError { message = error; return }
        let recovered = checkpoint.flatMap { SessionClock(checkpoint: $0) }
        guard checkpoint == nil || recovered != nil else { message = "This session cannot be resumed."; return }
        self.store = store; prefs = store.data.preferences
        iPhoneVoice = prefs.voice ? EnglishVoice.selected(prefs.englishVoiceID, from: EnglishVoice.installed()) : nil
        result = nil; message = nil; lastPhaseID = nil; lastCountdown = nil; keptSeconds = 0; sessionID = checkpoint?.id ?? UUID(); pausedByAudio = false
        fittedSeconds = checkpoint?.fitted ?? (fitted ? routine.totalSeconds : nil)
        clock = recovered ?? SessionClock(plan: SessionPlan(routine: routine)); isPresented = true
        preparing = true
        buildTask = Task { [weak self] in
            guard !Task.isCancelled, let self, let plan = self.clock?.plan else { return }
            if self.prefs.ambient {
                let preferences = self.prefs
                self.renderTask = Task.detached(priority: .userInitiated) { try AudioTrackRenderer.render(plan: plan, preferences: preferences) }
                do {
                    let url = try await self.renderTask!.value
                    if Task.isCancelled { try? FileManager.default.removeItem(at: url); return }
                    self.trackURL = url
                    self.player = try AVAudioPlayer(contentsOf: url)
                    self.player?.prepareToPlay()
                } catch {
                    if Task.isCancelled { return }
                    self.message = "Background audio could not be prepared. The session can run on screen. \(error.localizedDescription)"
                    self.prefs.ambient = false
                }
            }
            guard !Task.isCancelled, self.clock != nil else { return }
            if checkpoint == nil { store.discardCheckpoint() }
            self.preparing = false
            self.installCommands()
            self.resume()
            self.timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in Task { @MainActor in self?.tick() } }
            if let timer = self.timer { RunLoop.main.add(timer, forMode: .common) }
            if !self.prefs.ambient { self.askForAlerts() }
        }
    }
    /// The session doesn’t wait for this answer, which can come late or never.
    private func askForAlerts() {
        let asked = sessionID
        Task { [weak self] in
            let problem: String?
            do {
                problem = try await NotificationService.shared.permission() ? nil : "Background notifications are off. Keep the app visible for transition cues, or enable notifications in iPhone Settings."
            } catch { problem = "Background notifications are unavailable. Keep the app visible for cues." }
            // Ignore an answer that arrives after this session has ended.
            guard let self, self.sessionID == asked, self.clock != nil else { return }
            if let problem { self.message = self.message ?? problem }
            else { self.scheduleBackgroundAlertsIfNeeded() }
        }
    }

    private func activateAudio() throws {
        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try audio.setActive(true)
    }
    func resume() {
        guard clock?.isRunning == false, clock?.finished == false, !preparing else { return }
        if pausedByAudio { pausedByAudio = false; message = nil }
        do { try activateAudio() }
        catch { message = "Audio is unavailable: \(error.localizedDescription)" }
        if let player { player.currentTime = clock?.elapsed ?? 0; if !player.play() { message = "Audio did not start. Keep the app visible and check your sound output." } }
        clock?.resume(); UIApplication.shared.isIdleTimerDisabled = prefs.keepAwake
        announcePhase(force: true); updateNowPlaying(); scheduleBackgroundAlertsIfNeeded()
    }
    func pause() {
        clock?.pause(); player?.pause(); cue?.stop(); guide.stop()
        UIApplication.shared.isIdleTimerDisabled = false
        NotificationService.shared.cancelSession(); updateNowPlaying(); keepProgress()
    }
    private func pauseForAudio(_ reason: String) { pause(); message = reason; pausedByAudio = true }
    func toggle() { clock?.isRunning == true ? pause() : resume() }
    static let longerBy = 15
    /// The background tone is one recording with its cues already in place, so its holds can’t change.
    var canHoldLonger: Bool {
        guard !preparing, player == nil, let clock, let phase = clock.phase else { return false }
        return clock.plan.canExtend(phase.id, by: Self.longerBy)
    }
    func holdLonger(phaseID: Int) {
        guard phase?.id == phaseID, canHoldLonger, clock?.holdLonger(by: Self.longerBy) == true else { return }
        lastCountdown = nil
        keepProgress()
        scheduleBackgroundAlertsIfNeeded()
    }
    func skip() { move(.skip) }
    func previous() { move(.previous) }
    func restartPhase() { move(.restart) }
    private func move(_ control: SessionClock.Control) {
        guard !preparing, clock != nil else { return }
        clock?.move(control)
        player?.currentTime = clock?.elapsed ?? 0
        lastCountdown = nil; cue?.stop(); guide.stop()
        if clock?.finished == true { finish(completed: true) }
        else { announcePhase(force: true); updateNowPlaying(); scheduleBackgroundAlertsIfNeeded() }
    }
    func tick() {
        guard var sampled = clock else { return }
        sampled.sample()
        // The page shows whole seconds. Drawing it only when one passes saves the work of drawing it ten times as often.
        if sampled.finished || sampled.phase?.id != phase?.id || Self.secondsLeft(sampled) != remaining { clock = sampled }
        // Pausing or leaving the app can also reach the end, so check this before isRunning.
        if clock?.finished == true { finish(completed: true); return }
        guard clock?.isRunning == true else { return }
        announcePhase(force: false)
        // If the app stops suddenly, only the last few seconds are lost.
        if let clock, clock.practicedSeconds - keptSeconds >= 5 { keepProgress() }
        if !prefs.ambient && !isInBackground && prefs.beeps && prefs.countdown && phase?.hasCountdown == true && remaining <= 3 && remaining > 0 && lastCountdown != remaining {
            lastCountdown = remaining; playCue()
        }
    }
    private func announcePhase(force: Bool) {
        guard let phase, force || phase.id != lastPhaseID else { return }
        let changed = lastPhaseID != nil && phase.id != lastPhaseID
        lastPhaseID = phase.id; lastCountdown = nil; keepProgress()
        guard clock?.isRunning == true else { return }
        if !isInBackground && changed && prefs.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        if !prefs.ambient && !isInBackground && changed && prefs.beeps { playCue() }
        if prefs.voice && !isInBackground, let clock {
            let left = phase.end - clock.elapsed
            guide.say(SpokenCue.words(for: phase, remaining: left), preferences: prefs, iPhoneVoice: iPhoneVoice, remaining: left)
        }
        updateNowPlaying()
    }
    private func playCue() {
        guard let url = Bundle.main.url(forResource: "chime", withExtension: "wav") else { return }
        cue = try? AVAudioPlayer(contentsOf: url); cue?.play()
    }
    private func record(_ clock: SessionClock, finished: Bool) -> SessionRecord {
        var sampled = clock; sampled.pause()
        return SessionRecord(id: sessionID, routineName: sampled.plan.routine.name, practicedSeconds: sampled.loggedSeconds, completedHolds: sampled.completedHolds, totalHolds: sampled.plan.holdCount, finished: finished, fittedSeconds: fittedSeconds, routineID: sampled.plan.routine.id, areaSeconds: sampled.areaSeconds)
    }
    private func keepProgress() {
        guard var clock else { return }
        clock.pause()
        if !clock.finished { store?.saveCheckpoint(PracticeCheckpoint(clock, id: sessionID, fitted: fittedSeconds)) }
        keptSeconds = clock.practicedSeconds
        let record = record(clock, finished: false)
        if record.practicedSeconds > 0 { AppStore.keepUnfinished(record) }
    }
    func finish(completed: Bool) {
        guard let clock, result == nil else { return }
        let record = record(clock, finished: completed)
        if record.practicedSeconds > 0 { store?.addRecord(record) }
        store?.discardCheckpoint()
        result = record; cleanup(); self.clock = nil; preparing = false
        if completed && !prefs.ambient && !isInBackground && prefs.beeps { playCue() }
        if prefs.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
    func cancelPreparation() { cleanup(); clock = nil; preparing = false; isPresented = false }
    func dismissResult() { result = nil; isPresented = false }
    private func cleanup() {
        buildTask?.cancel(); renderTask?.cancel(); timer?.invalidate(); timer = nil
        player?.stop(); player = nil; cue?.stop(); guide.stop()
        if let trackURL { try? FileManager.default.removeItem(at: trackURL); self.trackURL = nil }
        NotificationService.shared.cancelSession(); UIApplication.shared.isIdleTimerDisabled = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        for (command, target) in commands { command.removeTarget(target) }; commands = []
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    func backgroundChanged(_ background: Bool) {
        // A session that ended while the app was away finishes without a late chime.
        if !background && isInBackground { clock?.sample(); if clock?.finished == true { finish(completed: true) } }
        isInBackground = background
        if background { clock?.sample(); keepProgress(); guide.stop(); scheduleBackgroundAlertsIfNeeded() }
        else { NotificationService.shared.cancelSession(); tick(); updateNowPlaying() }
    }
    private func scheduleBackgroundAlertsIfNeeded() {
        clock?.sample()
        guard isInBackground, !prefs.ambient, clock?.isRunning == true else { return }
        let requested = sessionID
        Task {
            guard requested == self.sessionID, self.isInBackground, !self.prefs.ambient else { return }
            self.clock?.sample()
            guard let clock = self.clock, clock.isRunning else { return }
            do { try await NotificationService.shared.scheduleSession(plan: clock.plan, elapsed: clock.elapsed, sounds: prefs.beeps) }
            catch {
                if requested == self.sessionID && self.clock?.isRunning == true {
                    self.message = "Background alerts could not be scheduled. \(error.localizedDescription)"
                }
            }
        }
    }
    private func installCommands() {
        guard prefs.ambient else { return }
        let center = MPRemoteCommandCenter.shared()
        let play = center.playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.resume() }; return .success }
        let pause = center.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.pause() }; return .success }
        let toggle = center.togglePlayPauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.toggle() }; return .success }
        let next = center.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.skip() }; return .success }
        let previous = center.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.previous() }; return .success }
        commands = [(center.playCommand, play), (center.pauseCommand, pause), (center.togglePlayPauseCommand, toggle), (center.nextTrackCommand, next), (center.previousTrackCommand, previous)]
        for (command, _) in commands { command.isEnabled = true }
        center.changePlaybackPositionCommand.isEnabled = false
    }
    private func updateNowPlaying() {
        guard prefs.ambient, let clock, let phase = clock.phase else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: phase.spokenTitle,
            MPMediaItemPropertyArtist: clock.plan.routine.name,
            MPMediaItemPropertyPlaybackDuration: Double(phase.seconds),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: clock.elapsed - phase.start,
            MPNowPlayingInfoPropertyPlaybackRate: clock.isRunning ? 1.0 : 0.0
        ]
    }
}
