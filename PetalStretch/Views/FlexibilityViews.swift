import SwiftUI
import Charts
import ImageIO
import PhotosUI

private func dayText(_ date: Date) -> String { date.formatted(.dateTime.day().month(.abbreviated).year()) }

/// What someone is tracking, on the Progress page.
@MainActor
struct FlexibilityCard: View {
    @EnvironmentObject private var store: AppStore
    @State private var adding = false
    var body: some View {
        let log = store.data.flex
        VStack(alignment: .leading, spacing: 14) {
            Text("Your flexibility").font(.headline).foregroundStyle(Petal.ink).accessibilityAddTraits(.isHeader)
            if log.tracks.isEmpty {
                Text("Keep dated photos or measurements of your splits, folds or anything else, and see how far you’ve come.")
                    .font(.subheadline).foregroundStyle(Petal.muted).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(log.tracks) { track in
                NavigationLink { FlexTrackScreen(trackID: track.id) } label: { row(track, log) }.buttonStyle(.plain)
                Divider()
            }
            Button { adding = true } label: {
                Label(log.tracks.isEmpty ? "Start tracking" : "Track something else", systemImage: "plus")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Petal.rose).frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
            .sheet(isPresented: $adding) { FlexIdeas() }
    }
    private func row(_ track: FlexTrack, _ log: FlexibilityLog) -> some View {
        let summaries = log.summaries(for: track), count = log.entries(for: track.id).count
        return HStack(spacing: 13) {
            PoseArt(pose: track.pose).frame(width: 52, height: 56).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(track.name).font(.subheadline.weight(.medium)).foregroundStyle(Petal.ink)
                if summaries.isEmpty { Text(count == 0 ? "No check-ins yet" : countText(count, "check-in")).font(.caption).foregroundStyle(Petal.muted) }
                ForEach(summaries, id: \.side) { summary in
                    Text((summary.side.map { $0 + ": " } ?? "") + track.text(summary.latest.value ?? 0)).font(.caption).foregroundStyle(Petal.muted)
                }
            }.multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Petal.muted)
        }.contentShape(Rectangle())
    }
}

/// Starting points for something to track. Each can be changed before it is saved.
@MainActor
struct FlexIdeas: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    private var ideas: [FlexTrack] {
        let unit: FlexUnit = Locale.current.measurementSystem == .us ? .inches : .centimetres
        return FlexTrack.ideas.filter { idea in !store.data.flex.tracks.contains { $0.name == idea.name } }.map {
            var idea = $0
            idea.unit = unit
            return idea
        }
    }
    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        ForEach(ideas) { idea in
                            NavigationLink { FlexTrackForm(track: fresh(idea), isNew: true) { dismiss() } } label: {
                                HStack(spacing: 13) {
                                    PoseArt(pose: idea.pose).frame(width: 50, height: 53).accessibilityHidden(true)
                                    Text(idea.name).foregroundStyle(Petal.ink)
                                }
                            }
                        }
                        NavigationLink { FlexTrackForm(track: FlexTrack(unit: Locale.current.measurementSystem == .us ? .inches : .centimetres), isNew: true) { dismiss() } } label: {
                            Label("Something else", systemImage: "pencil")
                        }
                    } footer: { Text("Choose one to start with. You can track as many as you like.") }
                }.petalRows()
            }
            .scrollContentBackground(.hidden).background(Petal.background)
            .navigationTitle("What would you like to track?").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }.tint(Petal.rose)
    }
    private func fresh(_ idea: FlexTrack) -> FlexTrack {
        var copy = idea
        copy.id = UUID(); copy.createdAt = Date()
        return copy
    }
}

@MainActor
struct FlexTrackForm: View {
    @EnvironmentObject private var store: AppStore
    @State private var track: FlexTrack
    @State private var error: String?
    let isNew: Bool
    let onDone: () -> Void
    init(track: FlexTrack, isNew: Bool, onDone: @escaping () -> Void) {
        _track = State(initialValue: track); self.isNew = isNew; self.onDone = onDone
    }
    /// Changing these later would give earlier numbers another meaning.
    private var measured: Bool { store.data.flex.entries.contains { $0.trackID == track.id && $0.value != nil } }
    var body: some View {
        Form {
            Group {
                Section("Name") { TextField("Such as Front splits", text: $track.name) }
                Section {
                    TextField("Where to measure from and to", text: $track.how, axis: .vertical).lineLimit(2...6)
                } header: { Text("How to measure") } footer: { Text("Measuring the same way each time makes the numbers comparable. You can also use photos only.") }
                Section {
                    Picker("Measure in", selection: $track.unit) { ForEach(FlexUnit.allCases) { Text($0.title).tag($0) } }
                    Picker("Getting better is", selection: $track.lowerIsBetter) {
                        Text("A smaller number").tag(true)
                        Text("A bigger number").tag(false)
                    }
                } footer: { if measured { Text("These stay as they are once you’ve added a measurement.") } }
                .disabled(measured)
                Section { Toggle("Keep left and right apart", isOn: $track.bothSides) }
            }.petalRows()
        }
        .scrollContentBackground(.hidden).background(Petal.background)
        .navigationTitle(isNew ? "Start tracking" : "Edit").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.fontWeight(.semibold) } }
        .alert("Check the details", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK") { error = nil } } message: { Text(error ?? "") }
    }
    private func save() {
        track.name = track.name.trimmingCharacters(in: .whitespacesAndNewlines)
        track.how = track.how.trimmingCharacters(in: .whitespacesAndNewlines)
        if let problem = track.validationError { error = problem; return }
        if store.changeFlexibility({ $0.save(track) }) { onDone() }
        else { error = store.errorMessage }
    }
}

/// Everything about one track: where it stands, how it changed, photos side by side and each check-in.
@MainActor
struct FlexTrackScreen: View {
    let trackID: UUID
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var checkIn: FlexEntry?
    @State private var editing = false
    @State private var confirmDelete = false

    var body: some View {
        let log = store.data.flex
        Group {
            if let track = log.tracks.first(where: { $0.id == trackID }) { page(track, log) }
            else { ContentUnavailableView("Removed", systemImage: "leaf") }
        }
        .background(Petal.background).navigationBarTitleDisplayMode(.inline)
    }

    private func page(_ track: FlexTrack, _ log: FlexibilityLog) -> some View {
        let entries = log.entries(for: track.id), summaries = log.summaries(for: track)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                SectionTitle(title: track.name, subtitle: track.how)
                Button { checkIn = FlexEntry(trackID: track.id, side: log.nextSide(for: track)) } label: { Label("Add a check-in", systemImage: "plus") }
                    .buttonStyle(PetalButtonStyle())
                if entries.isEmpty {
                    ContentUnavailableView("Your starting point", systemImage: "ruler", description: Text("Add a photo, a measurement or both today, and there will be something to look back on."))
                }
                ForEach(summaries, id: \.side) { summary in summaryCard(summary, track) }
                if summaries.contains(where: { $0.count > 1 }) { FlexChartCard(track: track, entries: entries.filter { $0.value != nil }) }
                if let pair = log.photosToCompare(for: track.id) {
                    FlexCompareCard(track: track, photos: entries.filter { $0.photo != nil }, before: pair.before.id, after: pair.after.id)
                }
                if !entries.isEmpty { SectionTitle(title: "Check-ins", subtitle: "Tap one to change it.") }
                ForEach(entries.reversed()) { entry in
                    Button { checkIn = entry } label: { entryRow(entry, track) }.buttonStyle(.plain)
                }
                Text("Warm up first and measure gently. Flexibility changes from day to day, so months tell you more than days.")
                    .font(.footnote).foregroundStyle(Petal.muted)
            }.padding(22)
        }
        .sheet(item: $checkIn) { entry in FlexEntryEditor(entry: entry, track: track, isNew: !entries.contains { $0.id == entry.id }) }
        .sheet(isPresented: $editing) {
            NavigationStack {
                FlexTrackForm(track: track, isNew: false) { editing = false }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editing = false } } }
            }.tint(Petal.rose)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { editing = true }
                    Button("Delete", systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: { Image(systemName: "ellipsis.circle").accessibilityLabel("More") }
            }
        }
        .alert("Delete \(track.name)?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                if store.changeFlexibility({ $0.remove(track: track.id) }) { dismiss() }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text(entries.isEmpty ? "It has no check-ins yet." : "This also deletes its \(countText(entries.count, "check-in")) and photos.") }
    }

    private func summaryCard(_ summary: FlexSummary, _ track: FlexTrack) -> some View {
        let latest = summary.latest.value ?? 0
        return VStack(alignment: .leading, spacing: 6) {
            Text(summary.side.map { $0 + " side" } ?? "Latest").font(.subheadline.weight(.medium)).foregroundStyle(Petal.muted)
            Text(track.text(latest)).font(.system(.largeTitle, design: .chosen(or: .serif))).foregroundStyle(Petal.ink)
            if summary.count > 1, let first = summary.first.value {
                Text("\(track.change(from: first, to: latest)) on \(dayText(summary.first.date))").font(.subheadline.weight(.medium)).foregroundStyle(Petal.rose)
                Text("Best so far: \(track.text(summary.best))").font(.caption).foregroundStyle(Petal.muted)
            } else { Text("Measured on \(dayText(summary.latest.date))").font(.caption).foregroundStyle(Petal.muted) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading).petalCard().accessibilityElement(children: .combine)
    }

    private func entryRow(_ entry: FlexEntry, _ track: FlexTrack) -> some View {
        HStack(alignment: .top, spacing: 13) {
            if let photo = entry.photo { ShelfPhoto(id: photo, points: 64).frame(width: 64, height: 64).accessibilityLabel("Photo") }
            VStack(alignment: .leading, spacing: 5) {
                Text(entry.value.map(track.text) ?? "Photo").font(.headline).foregroundStyle(Petal.ink)
                Text(([entry.side].compactMap { $0 } + [dayText(entry.date)]).joined(separator: " · ")).font(.caption).foregroundStyle(Petal.muted)
                if !entry.note.isEmpty { Text(entry.note).font(.footnote).foregroundStyle(Petal.muted).lineLimit(3) }
            }.multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "pencil").font(.caption).foregroundStyle(Petal.rose)
        }.petalCard()
    }
}

/// Measurements over time. The check-ins below the chart list every number.
@MainActor
private struct FlexChartCard: View {
    let track: FlexTrack
    let entries: [FlexEntry]
    private func name(_ entry: FlexEntry) -> String { entry.side ?? "Both" }
    private var names: [String] { ["Both", "Left", "Right"].filter { name in entries.contains { self.name($0) == name } } }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Over time").font(.headline).foregroundStyle(Petal.ink)
                Text(track.lowerIsBetter ? "Going down is getting closer." : "Going up is getting further.").font(.caption).foregroundStyle(Petal.muted)
            }
            Chart(entries) { entry in
                LineMark(x: .value("Date", entry.date), y: .value(track.unit.title, entry.value ?? 0), series: .value("Side", name(entry)))
                    .foregroundStyle(by: .value("Side", name(entry)))
                    // The right side is dashed too, so the two don’t rely on colour.
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: entry.side == "Right" ? [2, 6] : []))
                PointMark(x: .value("Date", entry.date), y: .value(track.unit.title, entry.value ?? 0))
                    .foregroundStyle(by: .value("Side", name(entry))).symbol(by: .value("Side", name(entry))).symbolSize(70)
            }
            .chartForegroundStyleScale(domain: names, range: names.map { $0 == "Right" ? Petal.ink : Petal.rose })
            .chartSymbolScale(domain: names, range: names.map { $0 == "Right" ? BasicChartSymbolShape.square : BasicChartSymbolShape.circle })
            .chartLegend(names.count > 1 ? .visible : .hidden)
            .chartYScale(domain: .automatic(includesZero: track.lowerIsBetter))
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
            .chartYAxisLabel(track.unit.title)
            .frame(height: 200)
            // Larger axis labels would leave no room for the lines.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityLabel("\(track.name) over time, from \(countText(entries.count, "measurement"))")
        }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
    }
}

/// Two dated photos side by side. It starts with the first and the latest.
@MainActor
private struct FlexCompareCard: View {
    let track: FlexTrack
    let photos: [FlexEntry]
    let before: UUID
    let after: UUID
    @State private var chosenBefore: UUID?
    @State private var chosenAfter: UUID?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Then and now").font(.headline).foregroundStyle(Petal.ink)
            HStack(alignment: .top, spacing: 12) {
                side("Then", selection: Binding(get: { shown(chosenBefore, before) }, set: { chosenBefore = $0 }))
                side("Now", selection: Binding(get: { shown(chosenAfter, after) }, set: { chosenAfter = $0 }))
            }
            Text("Tap a date to compare another photo.").font(.caption).foregroundStyle(Petal.muted)
        }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
    }
    /// A chosen photo can be deleted while this is open.
    private func shown(_ chosen: UUID?, _ usual: UUID) -> UUID { photos.contains { $0.id == chosen } ? chosen ?? usual : usual }
    private func label(_ entry: FlexEntry) -> String { ([entry.side].compactMap { $0 } + [dayText(entry.date)]).joined(separator: " · ") }
    private func side(_ title: String, selection: Binding<UUID>) -> some View {
        let entry = photos.first { $0.id == selection.wrappedValue }
        return VStack(spacing: 6) {
            Color.clear.aspectRatio(0.75, contentMode: .fit)
                .overlay { if let photo = entry?.photo { ShelfPhoto(id: photo, points: 240, fit: true) } }
                .accessibilityElement().accessibilityLabel("\(title), photo from \(entry.map(label) ?? "")")
            Menu {
                Picker(title, selection: selection) { ForEach(photos.reversed()) { Text(label($0)).tag($0.id) } }
            } label: {
                VStack(spacing: 2) {
                    Text(entry.map(label) ?? "").font(.caption.weight(.semibold)).foregroundStyle(Petal.rose)
                    if let value = entry?.value { Text(track.text(value)).font(.caption).foregroundStyle(Petal.muted) }
                }.multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
        }.frame(maxWidth: .infinity)
    }
}

/// A saved flexibility photo, loaded off the main thread at the size it’s shown.
@MainActor
struct ShelfPhoto: View {
    let id: UUID
    let points: CGFloat
    var fit = false
    @EnvironmentObject private var store: AppStore
    @Environment(\.displayScale) private var scale
    @State private var image: UIImage?
    @State private var missing = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Petal.blush.opacity(0.6))
            if let image { Color.clear.overlay { Image(uiImage: image).resizable().aspectRatio(contentMode: fit ? .fit : .fill) } }
            else if missing { Image(systemName: "photo.badge.exclamationmark").foregroundStyle(Petal.muted).accessibilityLabel("Photo missing") }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .task(id: id) {
            let url = store.photos.url(id), pixels = points * scale * 1.4
            image = await Task.detached { () -> UIImage? in
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
                let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: pixels]
                return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map { UIImage(cgImage: $0) }
            }.value
            missing = image == nil
        }
    }
}

@MainActor
struct FlexEntryEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var entry: FlexEntry
    @State private var number: String
    @State private var past: Bool
    @State private var newPhoto: Data?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var loadingPhoto = false
    @State private var dateFromPhoto: Date?
    @State private var confirmDelete = false
    @State private var error: String?
    @FocusState private var typing: Bool
    private let track: FlexTrack
    private let isNew: Bool
    private let original: FlexEntry
    private let originalNumber: String
    private let originalPast: Bool

    init(entry: FlexEntry, track: FlexTrack, isNew: Bool) {
        self.track = track; self.isNew = isNew; original = entry
        originalNumber = entry.value.map { abs($0).formatted(.number.grouping(.never).precision(.fractionLength(0...1))) } ?? ""
        originalPast = (entry.value ?? 0) < 0
        _entry = State(initialValue: entry)
        _number = State(initialValue: originalNumber)
        _past = State(initialValue: originalPast)
    }
    private var changed: Bool { entry != original || number != originalNumber || past != originalPast || newPhoto != nil }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        if track.bothSides || entry.side != nil {
                            Picker("Side", selection: $entry.side) {
                                if !track.bothSides || entry.side == nil { Text("Not set").tag(String?.none) }
                                Text("Left").tag(String?.some("Left"))
                                Text("Right").tag(String?.some("Right"))
                            }.pickerStyle(.segmented)
                        }
                        HStack {
                            Text("Measurement")
                            Spacer()
                            TextField("Optional", text: $number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).focused($typing).accessibilityLabel("Measurement in \(track.unit.title)")
                            Text(track.unit.rawValue).foregroundStyle(Petal.muted).accessibilityHidden(true)
                        }
                        if track.lowerIsBetter { Toggle("Past zero", isOn: $past) }
                    } footer: {
                        Text([track.how, track.lowerIsBetter ? "Turn on Past zero if you go beyond flat, like an oversplit." : ""].filter { !$0.isEmpty }.joined(separator: " "))
                    }
                    Section {
                        if let newPhoto, let image = UIImage(data: newPhoto) {
                            Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 280).accessibilityLabel("Your photo")
                        } else if let photo = entry.photo { ShelfPhoto(id: photo, points: 280, fit: true).frame(height: 280).accessibilityLabel("Your photo") }
                        let hasPhoto = newPhoto != nil || entry.photo != nil
                        let photoLabel = loadingPhoto ? "Loading photo…" : hasPhoto ? "Choose another photo" : "Choose a photo"
                        PhotosPicker(selection: $selectedPhoto, matching: .images, photoLibrary: .shared()) {
                            Label(photoLabel, systemImage: "photo")
                        }.disabled(loadingPhoto)
                        if hasPhoto { Button("Remove photo", role: .destructive) { newPhoto = nil; entry.photo = nil; selectedPhoto = nil } }
                    } header: { Text("Photo") } footer: { Text("The same spot, angle and distance make photos easier to compare. Photos stay in the app and its backups.") }
                    Section {
                        DatePicker("Date", selection: $entry.date, in: ...max(Date(), original.date), displayedComponents: .date)
                    } footer: { if dateFromPhoto == entry.date { Text("Set to the day the photo was taken.") } }
                    Section("Notes") { TextField("How it felt, or how you warmed up", text: $entry.note, axis: .vertical).lineLimit(2...8).focused($typing) }
                    if !isNew { Section { Button("Delete this check-in", role: .destructive) { confirmDelete = true } } }
                }.petalRows()
            }
            .scrollContentBackground(.hidden).background(Petal.background)
            .navigationTitle(isNew ? "New check-in" : "Check-in").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.fontWeight(.semibold).disabled(loadingPhoto) }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Hide keyboard") { typing = false } }
            }
            .onChange(of: selectedPhoto) { _, photo in
                guard let photo else { return }
                loadingPhoto = true
                Task { @MainActor in
                    defer { loadingPhoto = false }
                    do {
                        let data = try await photo.loadTransferable(type: Data.self)
                        // Remove photo can clear the selection while iCloud is still downloading.
                        guard selectedPhoto == photo else { return }
                        guard let data, data.count <= 25_000_000 else { throw StoreError.message("Choose a smaller, supported image.") }
                        newPhoto = try CueImageImporter.jpeg(from: data)
                        // A date chosen by hand stays.
                        if let taken = CueImageImporter.dateTaken(data), taken <= Date(), entry.date == original.date || entry.date == dateFromPhoto, isNew {
                            entry.date = taken; dateFromPhoto = taken
                        }
                    } catch { if selectedPhoto == photo { self.error = error.localizedDescription } }
                }
            }
            .alert("Your check-in", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK") { error = nil } } message: { Text(error ?? "") }
            .alert("Delete this check-in?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) {
                    if store.changeFlexibility({ log in log.entries.removeAll { $0.id == entry.id } }) { dismiss() }
                    else { error = store.errorMessage }
                }
                Button("Cancel", role: .cancel) {}
            } message: { Text(entry.photo == nil ? "This can’t be undone." : "Its photo is deleted from the app too.") }
        }.tint(Petal.rose).interactiveDismissDisabled(changed)
    }

    private func save() {
        entry.note = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if number.trimmingCharacters(in: .whitespaces).isEmpty { entry.value = nil }
        else {
            guard let value = FlexNumber.parse(number) else { error = "Type the measurement as a number up to 400, such as 12.5."; return }
            entry.value = track.lowerIsBetter && past && value > 0 ? -value : value
        }
        guard entry.value != nil || entry.photo != nil || newPhoto != nil else { error = "Add a measurement, a photo or both."; return }
        do { try store.saveCheckIn(entry, newPhoto: newPhoto); dismiss() }
        catch { self.error = "The photo could not be saved. \(error.localizedDescription)" }
    }
}
