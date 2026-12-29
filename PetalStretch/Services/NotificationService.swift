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
    /// The app can close after saving an edit but before replacing the scheduled requests.
    func remindersNeedUpdate(_ reminders: [Reminder]) async -> Bool {
        let pending = await center.pendingNotificationRequests().filter { Reminder.allIDs.contains($0.identifier) }
        guard pending.count == reminders.count else { return true }
        return !reminders.allSatisfy { reminder in
            guard let request = pending.first(where: { $0.identifier == reminder.id }),
                  let trigger = request.trigger as? UNCalendarNotificationTrigger else { return false }
            return reminder.matches(id: request.identifier, schedule: trigger.dateComponents,
                                    repeats: trigger.repeats, words: request.content.body)
        }
    }
    func restoreReminders(_ reminders: [Reminder]) async {
        if await remindersNeedUpdate(reminders) { await updateReminders(reminders) }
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
        center.removePendingNotificationRequests(withIdentifiers: Reminder.allIDs)
        guard !reminders.isEmpty else { return }
        guard try await permission() else { throw StoreError.message("Notifications are disabled. Allow them in iPhone Settings to use reminders.") }
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = "A little time for you 🌸"
            content.body = reminder.words
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.schedule, repeats: true)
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
        // Reserve the last slot for completion, even for a very long routine.
        let selected = Array(remaining.dropLast().prefix(58)) + Array(remaining.suffix(1))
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
