import SwiftUI
import Charts

struct DayPractice: Identifiable {
    var date: Date
    var minutes: Double
    var id: Date { date }
}

@MainActor
struct ProgressViewScreen: View {
    @EnvironmentObject private var store: AppStore
    @State private var selected: SessionRecord?
    @State private var today = Date()
    // Nil is the current month.
    @State private var shownMonth: Date?
    @State private var selectedDay: Date?
    private var totalSeconds: Int { store.data.history.reduce(0) { $0 + $1.practicedSeconds } }
    private var meaningfulSessions: Int { store.data.history.filter(\.counts).count }
    private var days: [DayPractice] {
        let calendar = Calendar.current
        return (0..<7).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: Date()))!
            let seconds = store.data.history.filter { calendar.isDate($0.date, inSameDayAs: date) }.reduce(0) { $0 + $1.practicedSeconds }
            return DayPractice(date: date, minutes: Double(seconds) / 60)
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SectionTitle(title: "Small moments add up.", subtitle: "Consistency, at your own pace.")
                HStack(spacing: 12) {
                    metric("\(totalSeconds / 60)", label: "minutes", symbol: "clock")
                    metric("\(meaningfulSessions)", label: "sessions", symbol: "heart")
                    metric("\(store.streak)", label: "day streak", symbol: "sparkles")
                }
                VStack(alignment: .leading, spacing: 15) {
                    HStack { Text("Your weekly intention").font(.headline); Spacer(); Text("\(store.weeklySessions)/\(store.data.preferences.weeklyGoal)").foregroundStyle(Petal.rose) }
                    ProgressView(value: Double(min(store.weeklySessions, store.data.preferences.weeklyGoal)), total: Double(max(1, store.data.preferences.weeklyGoal))).tint(Petal.rose)
                    Text("A session counts toward your goal after 30 seconds of actual stretching.").font(.caption).foregroundStyle(Petal.muted)
                }.petalCard()
                VStack(alignment: .leading, spacing: 18) {
                    Text("The last seven days").font(.headline)
                    Chart(days) { day in BarMark(x: .value("Day", day.date, unit: .day), y: .value("Minutes", day.minutes)).foregroundStyle(Petal.rose.gradient).cornerRadius(5) }
                        .chartXAxis { AxisMarks(values: .stride(by: .day)) { value in AxisValueLabel(format: .dateTime.weekday(.narrow)) } }
                        .chartYAxisLabel("Minutes").frame(height: 160)
                        .accessibilityLabel("Stretching time for the past seven days")
                }.petalCard()
                DisclosureGroup("This month and last month") {
                    ForEach([0, -1], id: \.self) { offset in
                        if let date = Calendar.current.date(byAdding: .month, value: offset, to: today) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(date, format: .dateTime.month(.wide).year()).font(.headline)
                                ForEach(Array(store.data.monthSummary(date, calendar: .current).enumerated()), id: \.offset) { line in
                                    Text(line.element)
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
                        }
                    }
                }.petalCard()
                AreaCard(areas: store.data.practiceByArea(days: AreaCard.days, today: today, calendar: .current))
                FlexibilityCard()
                VStack(alignment: .leading, spacing: 14) {
                    Text("Little milestones").font(.headline)
                    milestone("Your first moment", detail: "One session of 30 seconds or more", achieved: meaningfulSessions >= 1)
                    milestone("Ten little pauses", detail: "Ten sessions of 30 seconds or more", achieved: meaningfulSessions >= 10)
                    milestone("An hour for yourself", detail: "60 minutes of actual stretching", achieved: totalSeconds >= 3600)
                }.petalCard()
                journal
            }.padding(22)
        }.background(Petal.background).navigationTitle("Your progress").navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selected) { record in HistoryEditor(record: record) }
            .onAppear { today = Date() }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in today = Date() }
    }
    @ViewBuilder private var journal: some View {
        let month = PracticeMonth(containing: shownMonth ?? today, history: store.data.history, today: today, calendar: .current)
        let day = month?.days.first { $0.date == selectedDay }
        SectionTitle(title: "Your journal", subtitle: "Choose a day, or tap a session to revisit your notes.")
        if let month { PracticeCalendarCard(month: month, shownMonth: $shownMonth, selectedDay: $selectedDay) }
        // An earlier month on the calendar shows that month’s sessions below it.
        let pastMonth = month.flatMap { $0.isCurrent ? nil : $0 }
        if let day { JournalFilterCard(day: day, showAll: showAll) }
        else if let pastMonth { JournalFilterCard(month: pastMonth, showAll: showAll) }
        else if store.data.history.isEmpty { ContentUnavailableView("Your story starts here", systemImage: "leaf", description: Text("Finished and partially completed sessions appear here.")) }
        // Lazy, so a long journal only builds the entries on screen.
        LazyVStack(spacing: 24) {
            ForEach(entries(on: day, in: pastMonth)) { record in
                Button { selected = record } label: { journalRow(record) }.buttonStyle(.plain)
            }
        }
    }
    private func showAll() { selectedDay = nil; shownMonth = nil }
    private func entries(on day: PracticeDay?, in month: PracticeMonth?) -> [SessionRecord] {
        let calendar = Calendar.current
        if let day { return store.data.history.filter { calendar.isDate($0.date, inSameDayAs: day.date) } }
        if let month { return store.data.history.filter { calendar.isDate($0.date, equalTo: month.start, toGranularity: .month) } }
        return store.data.history
    }
    private func journalRow(_ record: SessionRecord) -> some View {
        HStack(alignment: .top) {
            Image(systemName: record.complete ? "checkmark.circle.fill" : "circle.lefthalf.filled").foregroundStyle(Petal.rose).accessibilityLabel(record.complete ? "Completed" : "Partial")
            VStack(alignment: .leading, spacing: 6) {
                Text(record.routineName).font(.headline).foregroundStyle(Petal.ink)
                Text(record.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(Petal.muted)
                if let fitted = record.fittedText { Text("Fit my time · \(fitted)").font(.caption).foregroundStyle(Petal.muted) }
                if !record.feeling.isEmpty { Text(record.feeling).font(.caption).foregroundStyle(Petal.rose) }
            }
            Spacer()
            Text(durationText(record.practicedSeconds)).font(.caption.weight(.semibold)).foregroundStyle(Petal.muted)
        }.petalCard()
    }
    private func metric(_ value: String, label: String, symbol: String) -> some View {
        VStack(spacing: 8) { Image(systemName: symbol).foregroundStyle(Petal.rose); Text(value).font(.system(.title, design: .chosen(or: .serif))); Text(label).font(.caption).foregroundStyle(Petal.muted) }.frame(maxWidth: .infinity).padding(.vertical, 18).background(Petal.surface, in: RoundedRectangle(cornerRadius: 20)).foregroundStyle(Petal.ink)
    }
    private func milestone(_ title: String, detail: String, achieved: Bool) -> some View {
        HStack { Image(systemName: achieved ? "checkmark.seal.fill" : "seal").font(.title2).foregroundStyle(achieved ? Petal.rose : Petal.muted.opacity(0.5)).accessibilityLabel(achieved ? "Reached" : "Not reached yet"); VStack(alignment: .leading, spacing: 3) { Text(title).font(.subheadline.weight(.medium)); Text(detail).font(.caption).foregroundStyle(Petal.muted) }; Spacer() }
    }
}

/// Where the stretching went lately. Hidden until there is something to show.
@MainActor
struct AreaCard: View {
    static let days = 28
    let areas: [AreaPractice]
    var body: some View {
        if let most = areas.map(\.seconds).max(), most > 0 {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Where you’ve stretched").font(.headline).foregroundStyle(Petal.ink)
                    Text("The last \(Self.days) days, counted since version 2.10").font(.caption).foregroundStyle(Petal.muted)
                }
                ForEach(areas) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        ViewThatFits(in: .horizontal) {
                            HStack { Text(item.area.rawValue).foregroundStyle(Petal.ink); Spacer(minLength: 12); Text(item.text).foregroundStyle(Petal.muted) }
                            VStack(alignment: .leading) { Text(item.area.rawValue).foregroundStyle(Petal.ink); Text(item.text).foregroundStyle(Petal.muted) }
                        }.font(.subheadline)
                        ProgressView(value: Double(item.seconds), total: Double(most)).tint(Petal.rose).accessibilityHidden(true)
                    }.accessibilityElement(children: .combine)
                }
            }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
        }
    }
}

@MainActor
struct HistoryEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var record: SessionRecord
    @State private var confirmDelete = false
    private let original: SessionRecord
    init(record: SessionRecord) { original = record; _record = State(initialValue: record) }
    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        LabeledContent("Routine", value: record.routineName)
                        LabeledContent("Date", value: record.date.formatted(date: .abbreviated, time: .shortened))
                        LabeledContent("Time stretching", value: durationText(record.practicedSeconds))
                        if let fitted = record.fittedText { LabeledContent("Fit my time", value: fitted) }
                        LabeledContent("Full holds", value: "\(record.completedHolds) / \(record.totalHolds)")
                        LabeledContent("Status", value: record.complete ? "Completed" : "Partial")
                    }
                    Section("Your reflections") {
                        Picker("Feeling", selection: $record.feeling) { Text("Not recorded").tag(""); ForEach(["Relaxed", "Energised", "Same", "Uncomfortable"], id: \.self) { Text($0).tag($0) } }
                        TextField("Notes", text: $record.note, axis: .vertical).lineLimit(4...10)
                    }
                    Section { Button("Delete this session", role: .destructive) { confirmDelete = true } }
                }.petalRows()
            }.scrollContentBackground(.hidden).background(Petal.background)
                .navigationTitle("Session journal").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { store.updateRecord(record); dismiss() } } }
                .confirmationDialog("Delete this journal entry?", isPresented: $confirmDelete, titleVisibility: .visible) { Button("Delete", role: .destructive) { store.data.history.removeAll { $0.id == record.id }; if store.save(), store.checkpoint?.id == record.id { store.discardCheckpoint() }; dismiss() } }
        }.tint(Petal.rose).interactiveDismissDisabled(record.note != original.note || record.feeling != original.feeling)
    }
}
