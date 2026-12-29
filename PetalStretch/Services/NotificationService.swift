import UserNotifications

@MainActor
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()
    private var sessionGeneration = 0
    private var sessionIDs: [String] = []
    override init() {
        super.init(); center.delegate = self
        Task {
            let pending = await center.pendingNotificationRequests()
            let current = Set(sessionIDs)
            let stale = pending.map(\.identifier).filter { $0.hasPrefix("petal.session.") && !current.contains($0) }
            center.removePendingNotificationRequests(withIdentifiers: stale)
            center.removeDeliveredNotifications(withIdentifiers: stale)
        }
    }

    func permission() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound])
    }
    private var reminderWork: Task<Void, Never>?
    /// Whether the reminders that are waiting differ from the ones asked for.
    func remindersMissing(_ reminders: [Reminder]) async -> Bool {
        let waiting = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(Reminder.prefix) }
        return Set(waiting.map { $0.content.userInfo["summary"] as? String }) != Set(reminders.map(\.summary))
    }
    /// Sets missing reminders when the app opens.
    func restoreReminders(_ reminders: [Reminder]) async {
        if await remindersMissing(reminders) { await updateReminders(reminders) }
    }
    /// Follows a change to the weekly plan. It never asks for permission: Settings does that.
    func updateReminders(_ reminders: [Reminder]) async {
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        try? await setReminders(reminders)
    }
    /// Replaces every reminder. Changes wait their turn, so the last one wins.
    func setReminders(_ reminders: [Reminder]) async throws {
        let earlier = reminderWork
        let work = Task {
            await earlier?.value
            try await replaceReminders(with: reminders)
        }
        reminderWork = Task { _ = await work.result }
        try await work.value
    }
    private func replaceReminders(with reminders: [Reminder]) async throws {
        let waiting = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Reminder.prefix) }
        center.removePendingNotificationRequests(withIdentifiers: waiting)
        guard !reminders.isEmpty else { return }
        guard try await permission() else { throw StoreError.message("Notifications are disabled. Allow them in iPhone Settings to use reminders.") }
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = "A little time for you 🌸"
            content.body = reminder.words
            content.sound = .default
            content.userInfo = ["summary": reminder.summary]
            let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.time, repeats: reminder.repeats)
            try await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
        }
    }
    func cancelSession() {
        sessionGeneration += 1
        let ids = sessionIDs
        sessionIDs = []
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }
    /// Schedule only for quiet-mode background sessions. iOS owns actual delivery.
    func scheduleSession(plan: SessionPlan, elapsed: Double, sounds: Bool) async throws {
        cancelSession()
        let generation = sessionGeneration
        let batch = UUID().uuidString
        let scheduledAt = Date()
        let status = await center.notificationSettings().authorizationStatus
        guard status != .notDetermined && status != .denied else { return }
        let remaining = plan.phases.filter { $0.end > elapsed + 0.5 }
        // An iPhone keeps 64 at most, and the reminders need up to 11 of them.
        // Reserve the last slot for completion, even for a very long routine.
        let selected = Array(remaining.dropLast().prefix(50)) + Array(remaining.suffix(1))
        for (index, phase) in selected.enumerated() {
            guard generation == sessionGeneration else { return }
            let next = plan.phases.first { $0.id == phase.id + 1 }
            let content = UNMutableNotificationContent()
            content.title = next?.spokenTitle ?? "Your session has finished"
            content.body = next.map { "\($0.seconds) seconds · \(plan.routine.name)" } ?? "Open Cygne Élégant to save how you felt."
            if sounds { content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: "chime.wav")) }
            let interval = phase.end - elapsed - Date().timeIntervalSince(scheduledAt)
            guard interval > 0.1 else { continue }
            let identifier = "petal.session.\(batch).\(index)"
            sessionIDs.append(identifier)
            try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)))
            // Cancellation can happen while add suspends. Remove that late addition.
            if generation != sessionGeneration { center.removePendingNotificationRequests(withIdentifiers: [identifier]); return }
        }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        notification.request.identifier.hasPrefix("petal.session") ? [] : [.banner, .sound]
    }
}
