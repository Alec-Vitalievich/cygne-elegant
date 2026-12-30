import UIKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    @AppStorage(Appearance.setting) private var appearance = Appearance.light
    @State private var reminderDate = Date()
    @State private var reminderTask: Task<Void, Never>?
    @State private var exporting = false
    @State private var exportFile: SettingsExport?
    @State private var importing = false
    @State private var restoring: FullBackup?
    @State private var imported: [Routine] = []
    @State private var importedMoves: [StretchStep] = []
    @State private var confirmImport = false
    @State private var notice: String?
    @State private var clearHistory = false

    var body: some View {
        Form {
            Group {
                Section {
                    Picker("Light or dark", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    NavigationLink("Colours and fonts") { LookScreen() }
                } header: { Text("Your look") } footer: { Text("Automatic follows your iPhone. Your look stays on this iPhone and isn’t part of a backup.") }
                Section {
                    Toggle("Transition chimes", isOn: $store.data.preferences.beeps)
                    Toggle("Final three-second countdown", isOn: $store.data.preferences.countdown).disabled(!store.data.preferences.beeps)
                    Toggle("Speak stretch names on screen", isOn: $store.data.preferences.voice)
                    Toggle("Gentle haptics on screen", isOn: $store.data.preferences.haptics)
                    Toggle("Keep screen awake", isOn: $store.data.preferences.keepAwake)
                    Toggle("Background tone & media controls (optional)", isOn: $store.data.preferences.ambient)
                    DisclosureGroup("How lock-screen audio works") {
                    Text("Off by default: stretches are quiet between transition cues. Enable this only if you want a continuous audible tone and lock-screen media controls.")
                    Text("On: a soft audible background tone plays throughout the session. Cues are part of that track, and the lock-screen media controls let you pause, resume or skip. Use your iPhone’s volume controls.")
                    Text("Off: the timer catches up when you reopen the app. Background transitions use local notifications, which can be delayed or silenced by iOS, Focus or notification settings. Up to 50 upcoming transitions plus the finish alert are queued.")
                    Text("Spoken names and haptics are provided while the app is visible. Calls or disconnected headphones pause audio sessions. Force-quitting the app stops audio.")
                    }.font(.subheadline)
                } header: { Text("Timer and audio") } footer: { Text("Changes apply to the next session. Chimes follow media volume, including in Silent mode.") }
                if store.data.preferences.voice { VoiceOptions() }
                Section("A gentle intention") { Stepper("\(countText(store.data.preferences.weeklyGoal, "session")) per week", value: $store.data.preferences.weeklyGoal, in: 1...14) }
                Section {
                    Toggle("Stretch reminders", isOn: $store.data.preferences.reminderEnabled)
                    DatePicker("Time", selection: $reminderDate, displayedComponents: .hourAndMinute).disabled(!store.data.preferences.reminderEnabled)
                    Toggle("Only on days I’ve planned", isOn: Binding(get: { store.data.preferences.remindOnPlannedDays == true }, set: { store.data.preferences.remindOnPlannedDays = $0 }))
                        .disabled(!store.data.preferences.reminderEnabled)
                    if store.data.preferences.reminderEnabled && store.data.preferences.remindOnPlannedDays == true {
                        WeekdayTimes()
                    }
                    Button("Open iPhone notification settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
                } header: { Text("Make a little space") } footer: {
                    Text(store.data.preferences.remindOnPlannedDays == true && store.data.cleanedPlan().isEmpty
                         ? "Reminders are paused until you plan a day. Tap Plan your week on the Routines page to choose days."
                         : "On planned days, the reminder says which routines you chose. It stays away on a day you’ve already done them. Changes take effect straight away.")
                }
                Section {
                    Button { exportFile = .backup(BackupDocument(store.data, photos: store.photos)); exporting = true } label: { Label("Back up everything", systemImage: "externaldrive") }
                    Button { importing = true } label: { Label("Restore or import a file", systemImage: "square.and.arrow.down") }
                    Text("A backup holds your routines, weekly plan, moves, photos, flexibility check-ins, journal and settings. Use it to move to a new iPhone. Restoring replaces what’s in the app now.").font(.caption).foregroundStyle(Petal.muted)
                } header: { Text("Backup") }
                Section {
                    AutoBackupRows()
                    Text("Pick a folder once, such as one in iCloud Drive. A copy is saved there when you leave the app, and the last 7 days are kept. Anyone who can open that folder can read them.").font(.caption).foregroundStyle(Petal.muted)
                } header: { Text("Automatic backups") }
                Section {
                    Button { exportFile = .routines(RoutineDocument(routines: store.data.routines, savedMoves: store.data.moves)); exporting = true } label: { Label("Export routines & moves", systemImage: "square.and.arrow.up") }.disabled(store.data.routines.isEmpty && store.data.moves.isEmpty)
                    Text("Someone else can import this file as copies. It holds your routines and saved moves with their photos, notes and links, but not your journal, flexibility check-ins, plan or settings.").font(.caption).foregroundStyle(Petal.muted)
                } header: { Text("Share routines") }
                BariStoreUpdates()
                Section("About Cygne Élégant") {
                    Text("Made for gentle routines, personal timers and a little everyday consistency.")
                    Text("Your routines, selected photos, flexibility check-ins and journal are saved locally. Linked images load from their original websites, and web/video references open when tapped. No account is required. Export a copy before deleting the app or changing its bundle identifier.").font(.footnote).foregroundStyle(Petal.muted)
                    Link("General stretching guidance · NHS", destination: URL(string: "https://www.nhs.uk/live-well/exercise/how-to-stretch-after-exercising/")!)
                }
                if !(store.data.deletedRoutines ?? []).isEmpty {
                    Section { NavigationLink("Recently deleted routines") { DeletedRoutines() } }
                }
                Section { Button("Clear session history", role: .destructive) { clearHistory = true }.disabled(store.data.history.isEmpty) }
            }.petalRows()
        }
        .scrollContentBackground(.hidden).background(Petal.background)
        .navigationTitle("Make it yours").navigationBarTitleDisplayMode(.inline)
        .task { if await NotificationService.shared.remindersMissing(store.data.reminders) { applyReminder() } }
        .onAppear {
            reminderDate = Calendar.current.date(from: DateComponents(hour: store.data.preferences.reminderHour, minute: store.data.preferences.reminderMinute)) ?? Date()
        }
        .onChange(of: store.data.preferences) { old, new in
            store.save()
            if old.reminderEnabled != new.reminderEnabled || old.remindOnPlannedDays != new.remindOnPlannedDays || old.weekdayMinutes != new.weekdayMinutes { applyReminder() }
        }
        .onChange(of: reminderDate) {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: reminderDate)
            guard let hour = parts.hour, let minute = parts.minute,
                  hour != store.data.preferences.reminderHour || minute != store.data.preferences.reminderMinute else { return }
            store.data.preferences.reminderHour = hour
            store.data.preferences.reminderMinute = minute
            applyReminder()
        }
        // One exporter for every file: iOS 26 ignores a second one on the same screen.
        .fileExporter(isPresented: $exporting, document: exportFile, contentType: .json, defaultFilename: exportFile?.filename) { result in
            switch result { case .success: notice = exportFile?.confirmation; case .failure(let error): notice = error.localizedDescription }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                switch try store.readFile(result.get()) {
                case .routines(let archive):
                    imported = archive.routines
                    importedMoves = archive.savedMoves ?? []
                    confirmImport = true
                case .backup(let backup):
                    guard !session.active else { notice = "Finish your current session before restoring a backup."; return }
                    restoring = backup
                }
            }
            catch { notice = "Could not import that file: \(error.localizedDescription)" }
        }
        .confirmationDialog("Add \(countText(imported.count, "routine")) and \(countText(importedMoves.count, "saved move"))?", isPresented: $confirmImport, titleVisibility: .visible) {
            Button("Import as new copies") { store.importRoutines(imported, moves: importedMoves); notice = "Added \(countText(imported.count, "routine")) and \(countText(importedMoves.count, "saved move"))."; imported = []; importedMoves = [] }
            Button("Cancel", role: .cancel) { imported = []; importedMoves = [] }
        } message: { Text("Your existing routines and journal will be kept.") }
        .alert("Replace everything in the app?", isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } }), presenting: restoring) { backup in
            Button("Replace", role: .destructive) { restore(backup) }
            Button("Cancel", role: .cancel) {}
        } message: { backup in
            let missing = backup.missingPhotoCount
            let warning = missing > 0 ? " This file is missing \(countText(missing, "check-in photo"))." : ""
            let names = backup.data.routines.prefix(3).map(\.name).joined(separator: ", ")
            let photos = (backup.data.allRoutines.flatMap(\.steps) + backup.data.moves).filter { $0.photoData != nil }.count + (backup.photos?.count ?? 0)
            Text("\(names)\n\(photos) photos, \(backup.data.deletedRoutines?.count ?? 0) deleted routines, \(backup.data.moves.count) saved moves, \(backup.data.cleanedPlan().count) planned sessions.\nThe backup has \(countText(backup.data.routines.count, "routine")), \(backup.data.history.count) journal \(backup.data.history.count == 1 ? "entry" : "entries") and \(countText(backup.data.flex.entries.count, "flexibility check-in")).\(warning) It replaces your current routines, plan, moves, check-ins, journal and settings.")
        }
        .confirmationDialog("Clear all session history?", isPresented: $clearHistory, titleVisibility: .visible) {
            Button("Clear history", role: .destructive) { store.data.history = []; if store.save() && !session.active { store.discardCheckpoint() } }
        } message: { Text("This removes your journal, streak and progress totals. Your routines and flexibility check-ins stay saved.") }
        .alert("Cygne Élégant", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) { Button("OK") { notice = nil } } message: { Text(notice ?? "") }
    }
    private func restore(_ backup: FullBackup) {
        do { try store.restore(backup) } catch { notice = error.localizedDescription; return }
        let preferences = backup.data.preferences
        reminderDate = Calendar.current.date(from: DateComponents(hour: preferences.reminderHour, minute: preferences.reminderMinute)) ?? Date()
        // Reminders belong to the phone, so set the restored one up again here.
        Task {
            do { try await NotificationService.shared.setReminders(store.data.reminders); notice = "Your backup has been restored." }
            catch { store.data.preferences.reminderEnabled = false; notice = "Your backup has been restored without its reminder. \(error.localizedDescription)" }
        }
    }
    /// Sets or cancels the reminder to match the settings. Changes wait their turn, so the last one wins.
    private func applyReminder() {
        let earlier = reminderTask
        reminderTask = Task {
            await earlier?.value
            do { try await NotificationService.shared.setReminders(store.data.reminders) }
            catch { store.data.preferences.reminderEnabled = false; notice = error.localizedDescription }
        }
    }
}

/// Changes show straight away, here and in the rest of the app.
@MainActor
struct LookScreen: View {
    var body: some View {
        @Bindable var store = LookStore.shared
        Form {
            Group {
                Section {
                    BalletHeading("Cygne Élégant", 41, centered: true, singleLine: true).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
                    Text("Breathe gently and reach a little further.").foregroundStyle(Petal.muted)
                } header: { Text("Preview") }
                Section("Colour") {
                    ThemeGrid(accent: 0xA83B63).padding(.vertical, 6)
                    ColorPicker("Choose my own colour", selection: .customLook, supportsOpacity: false)
                    Text("Shades are worked out for you, so words stay easy to read. The sketches keep their own colours.").font(.footnote).foregroundStyle(Petal.muted)
                }
                Section("Lettering") {
                    Picker("Text", selection: $store.look.text) {
                        ForEach(AppLook.Lettering.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Headings", selection: $store.look.headings) {
                        Text("Script").tag(AppLook.Headings.original)
                        Text("Match the text").tag(AppLook.Headings.matching)
                    }
                }
                Section {
                    Picker("Text size", selection: $store.look.size) {
                        ForEach(AppLook.Size.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented).labelsHidden()
                } header: { Text("Text size") } footer: { Text("Standard follows the text size on your iPhone.") }
                Section { Button("Back to the original look") { store.look = AppLook() }.disabled(store.look == AppLook()) }
            }.petalRows()
        }
        .scrollContentBackground(.hidden).background(Petal.background)
        .navigationTitle("Colours and fonts").navigationBarTitleDisplayMode(.inline)
    }
}

// Only contacts the public release feed when the user asks.
private struct PublishedVersions: Decodable {
    struct App: Decodable {
        struct Release: Decodable { let version: String }
        let bundleIdentifier: String
        let versions: [Release]
    }
    let apps: [App]
}

@MainActor
private struct BariStoreUpdates: View {
    private let source = "https://raw.githubusercontent.com/Alec-Vitalievich/cygne-elegant/gh-pages/source.json"
    private let bundle = "com.jan.petalstretch"
    private let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    @State private var checking = false
    @State private var message = ""
    @State private var available = false

    var body: some View {
        Section {
            LabeledContent("Installed version", value: current)
            Button(checking ? "Checking…" : "Check for updates") {
                Task { await check() }
            }.disabled(checking)
            if !message.isEmpty { Text(message).font(.footnote) }
            if available {
                Button("Open in BariStore") {
                    let command = "baristore open sourceapp " + source + " " + bundle
                    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
                    if let escaped = command.addingPercentEncoding(withAllowedCharacters: allowed),
                       let url = URL(string: "ashell://" + escaped) {
                        UIApplication.shared.open(url) { opened in
                            if !opened { message = "Open BariStore and add the source from the installation guide." }
                        }
                    }
                }
            }
            Link("Installation guide", destination: URL(string: "https://alec-vitalievich.github.io/cygne-elegant/#install")!)
        } header: { Text("App updates") }
          footer: { Text("Checks GitHub on request. Back up first and keep your existing signing team and app ID in BariStore.") }
    }

    private func check() async {
        checking = true
        available = false
        message = ""
        defer { checking = false }
        do {
            let request = URLRequest(url: URL(string: source)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let feed = try JSONDecoder().decode(PublishedVersions.self, from: data)
            guard let latest = feed.apps.first(where: { $0.bundleIdentifier == bundle })?.versions.first?.version else {
                message = "No IPA has been published yet."
                return
            }
            guard latest.range(of: #"^[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil else {
                throw URLError(.cannotParseResponse)
            }
            available = latest.compare(current, options: .numeric) == .orderedDescending
            message = available ? "Version \(latest) is available." : "No newer version is available."
        } catch {
            message = "Couldn’t check for updates. Try again later or check BariStore."
        }
    }
}

private struct WeekdayTimes: View {
    @EnvironmentObject var store: AppStore
    private var weekdays: [Int] { Set(store.data.cleanedPlan().map(\.weekday)).sorted() }
    private func time(_ day: Int) -> Binding<Date> {
        Binding(get: {
            let prefs = store.data.preferences
            let value = prefs.weekdayMinutes?[day] ?? (prefs.reminderHour * 60 + prefs.reminderMinute)
            return Calendar.current.date(from: DateComponents(hour: value / 60, minute: value % 60)) ?? Date()
        }, set: { date in
            var times = store.data.preferences.weekdayMinutes ?? [:]
            times[day] = Calendar.current.component(.hour, from: date) * 60 + Calendar.current.component(.minute, from: date)
            store.data.preferences.weekdayMinutes = times
        })
    }
    var body: some View {
        if !weekdays.isEmpty {
            DisclosureGroup("Times for planned days") {
                ForEach(weekdays, id: \.self) { day in
                    DatePicker(Calendar.current.weekdaySymbols[day - 1], selection: time(day), displayedComponents: .hourAndMinute)
                }
                Button("Use the same time every day") { store.data.preferences.weekdayMinutes = nil }
            }
        }
    }
}

private struct DeletedRoutines: View {
    @EnvironmentObject var store: AppStore
    @State private var erasing: Routine?
    var body: some View {
        List(store.data.deletedRoutines ?? []) { item in
            Menu(item.name) {
                Button("Restore routine") { store.resolveDeleted(item.id, restore: true) }
                Button("Erase permanently", role: .destructive) { erasing = item }
            }
        }.navigationTitle("Recently deleted")
            .alert("Erase this routine permanently?", isPresented: Binding(get: { erasing != nil }, set: { if !$0 { erasing = nil } }), presenting: erasing) { item in
                Button("Erase", role: .destructive) { store.resolveDeleted(item.id, restore: false) }
                Button("Cancel", role: .cancel) {}
            } message: { item in Text(item.name) }
    }
}
