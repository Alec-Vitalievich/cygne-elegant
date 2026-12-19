import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var reminderDate = Date()
    @State private var reminderBusy = false
    @State private var exporting = false
    @State private var importing = false
    @State private var imported: [Routine] = []
    @State private var importedMoves: [StretchStep] = []
    @State private var confirmImport = false
    @State private var notice: String?
    @State private var clearHistory = false

    var body: some View {
        Form {
            Section {
                Toggle("Transition chimes", isOn: $store.data.preferences.beeps)
                Toggle("Final three-second countdown", isOn: $store.data.preferences.countdown).disabled(!store.data.preferences.beeps)
                Toggle("Speak stretch names on screen", isOn: $store.data.preferences.voice)
                Toggle("Gentle haptics on screen", isOn: $store.data.preferences.haptics)
                Toggle("Keep screen awake", isOn: $store.data.preferences.keepAwake)
            } header: { Text("Your timer") } footer: { Text("Timer preferences apply to the next session. Chimes follow media volume, including when your phone is in Silent mode.") }
            Section {
                Toggle("Background tone & media controls (optional)", isOn: $store.data.preferences.ambient)
                Text("Off by default: stretches are quiet between transition cues. Enable this only if you want a continuous audible tone and lock-screen media controls.")
                Text("On: a soft audible background tone plays throughout the session. Cues are part of that track, and the lock-screen media controls let you pause, resume or skip. Use your iPhone’s volume controls.")
                Text("Off: the timer catches up when you reopen the app. Background transitions use local notifications, which can be delayed or silenced by iOS, Focus or notification settings. Up to 58 upcoming transitions plus the finish alert are queued.")
                Text("Spoken names and haptics are provided while the app is visible. Calls or disconnected headphones pause audio sessions. Force-quitting the app stops audio.")
            } header: { Text("When the screen is locked") } footer: { Text("This uses the standard media panel, not a separate Lock Screen widget or Live Activity.") }
            .font(.subheadline)
            Section("A gentle intention") { Stepper("\(store.data.preferences.weeklyGoal) sessions per week", value: $store.data.preferences.weeklyGoal, in: 1...14) }
            Section {
                Toggle("Daily reminder", isOn: $store.data.preferences.reminderEnabled)
                DatePicker("Time", selection: $reminderDate, displayedComponents: .hourAndMinute).disabled(!store.data.preferences.reminderEnabled)
                Button(reminderBusy ? "Applying…" : "Apply reminder") { applyReminder() }.disabled(reminderBusy)
                Button("Open iPhone notification settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
            } header: { Text("Make a little space") } footer: { Text("Tap Apply reminder after changing its time or turning it on. Turning it off cancels the existing reminder immediately.") }
            Section {
                Button { exporting = true } label: { Label("Export routines & moves", systemImage: "square.and.arrow.up") }.disabled(store.data.routines.isEmpty && store.data.moves.isEmpty)
                Button { importing = true } label: { Label("Import routines & moves", systemImage: "square.and.arrow.down") }
                Text("Export saves a JSON file with routines, saved moves, notes and any stretch photos. Import adds new copies without replacing existing routines. Journal history and settings are not included.").font(.caption).foregroundStyle(Petal.muted)
            } header: { Text("Keep & share") }
            Section("About cygne élégant") {
                Text("Made for gentle routines, personal timers and a little everyday consistency.")
                Text("Your routines, selected photos and journal are saved locally. Linked images load from their original websites, and web/video references open when tapped. No account is required. Export a copy before deleting the app or changing its bundle identifier.").font(.footnote).foregroundStyle(Petal.muted)
                Link("General stretching guidance · NHS", destination: URL(string: "https://www.nhs.uk/live-well/exercise/how-to-stretch-after-exercising/")!)
                LabeledContent("Version", value: "2.0.0")
            }
            Section { Button("Clear session history", role: .destructive) { clearHistory = true }.disabled(store.data.history.isEmpty) }
        }
        .scrollContentBackground(.hidden).background(Petal.background)
        .navigationTitle("Make it yours").navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reminderDate = Calendar.current.date(from: DateComponents(hour: store.data.preferences.reminderHour, minute: store.data.preferences.reminderMinute)) ?? Date()
        }
        .onChange(of: store.data.preferences) { old, new in
            store.save()
            if old.reminderEnabled && !new.reminderEnabled { Task { try? await NotificationService.shared.scheduleReminder(new) } }
        }
        .fileExporter(isPresented: $exporting, document: RoutineDocument(routines: store.data.routines, savedMoves: store.data.moves), contentType: .json, defaultFilename: "Cygne-Elegant-Routines") { result in
            switch result { case .success: notice = "Your routines have been exported."; case .failure(let error): notice = error.localizedDescription }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let archive = try store.readArchive(result.get())
                imported = archive.routines
                importedMoves = archive.savedMoves ?? []
                confirmImport = true
            }
            catch { notice = "Could not import that file: \(error.localizedDescription)" }
        }
        .confirmationDialog("Add \(imported.count) routines and \(importedMoves.count) saved moves?", isPresented: $confirmImport, titleVisibility: .visible) {
            Button("Import as new copies") { store.importRoutines(imported, moves: importedMoves); notice = "Added \(imported.count) routines and \(importedMoves.count) saved moves."; imported = []; importedMoves = [] }
            Button("Cancel", role: .cancel) { imported = []; importedMoves = [] }
        } message: { Text("Your existing routines and journal will be kept.") }
        .confirmationDialog("Clear all session history?", isPresented: $clearHistory, titleVisibility: .visible) {
            Button("Clear history", role: .destructive) { store.data.history = []; store.save() }
        } message: { Text("This removes your journal, streak and progress totals. Your routines stay saved.") }
        .alert("cygne élégant", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) { Button("OK") { notice = nil } } message: { Text(notice ?? "") }
    }
    private func applyReminder() {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: reminderDate)
        store.data.preferences.reminderHour = parts.hour ?? 19
        store.data.preferences.reminderMinute = parts.minute ?? 0
        store.save(); reminderBusy = true
        Task {
            defer { reminderBusy = false }
            do { try await NotificationService.shared.scheduleReminder(store.data.preferences); notice = store.data.preferences.reminderEnabled ? "Your daily reminder is set." : "Your reminder is turned off." }
            catch { notice = error.localizedDescription }
        }
    }
}
