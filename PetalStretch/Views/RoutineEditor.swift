import SwiftUI
import PhotosUI

@MainActor
struct RoutineEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Routine
    @State private var editingStep: StretchStep?
    @State private var catalogPicker = false
    @State private var validation: String?
    private let original: Routine
    init(routine: Routine) { original = routine; _draft = State(initialValue: routine) }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section("Make it yours") {
                        TextField("Routine name", text: $draft.name)
                        TextField("A short description", text: $draft.subtitle, axis: .vertical)
                        NavigationLink { RoutineIconPicker(routine: $draft) } label: {
                            HStack { Text("Routine icon"); Spacer(); RoutineIconView(routine: draft, size: 28); Text("Emoji or symbol").font(.caption).foregroundStyle(Petal.muted) }
                        }
                        Toggle("Favourite", isOn: $draft.isFavorite)
                    }
                    Section {
                        Stepper("Get ready: \(draft.prepareSeconds) sec", value: $draft.prepareSeconds, in: 0...60)
                        Stepper("Rest between holds: \(draft.restSeconds) sec", value: $draft.restSeconds, in: 0...120)
                        Stepper("Rounds: \(draft.rounds)", value: $draft.rounds, in: 1...10)
                        LabeledContent("Full routine", value: durationText(draft.totalSeconds)).foregroundStyle(Petal.rose)
                    } header: { Text("Timing") } footer: { Text("Rest also runs between left and right sides and between rounds. Set rest to zero for an uninterrupted flow.") }
                    SideOrderSection(routine: $draft)
                    Section {
                        ForEach(draft.steps) { step in
                            Button { editingStep = step } label: {
                                HStack {
                                    PoseArt(pose: step.pose, photo: step.photoData).frame(width: 50, height: 53)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(step.name).foregroundStyle(Petal.ink)
                                        Text("\(step.seconds)s\(step.bothSides ? " per side" : "")").font(.caption).foregroundStyle(Petal.muted)
                                    }
                                    Spacer()
                                    Image(systemName: "pencil").font(.caption).foregroundStyle(Petal.rose)
                                }
                            }
                        }
                        .onDelete { draft.steps.remove(atOffsets: $0) }
                        .onMove { draft.steps.move(fromOffsets: $0, toOffset: $1) }
                        Button { editingStep = StretchStep(name: "") } label: { Label("Type a custom stretch", systemImage: "plus") }
                        Button { catalogPicker = true } label: { Label("My moves & illustrations", systemImage: "books.vertical") }
                    } header: { Text("Stretches · \(draft.steps.count)") } footer: { Text("Tap a stretch to change its timer or picture. Use Edit above to move stretches; swipe left to delete.") }
                }.petalRows()
            }
            .scrollContentBackground(.hidden).background(Petal.background)
            .navigationTitle("").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.fontWeight(.semibold) }
            }
            .sheet(item: $editingStep) { step in
                StretchEditor(step: step) { updated in
                    if let index = draft.steps.firstIndex(where: { $0.id == updated.id }) { draft.steps[index] = updated }
                    else { draft.steps.append(updated) }
                }
            }
            .sheet(isPresented: $catalogPicker) {
                CatalogPicker { step in draft.steps.append(step) }
            }
            .alert("Check your routine", isPresented: Binding(get: { validation != nil }, set: { if !$0 { validation = nil } })) { Button("OK") { validation = nil } } message: { Text(validation ?? "") }
        // Swiping down would lose the changes. Cancel still discards them.
        }.tint(Petal.rose).interactiveDismissDisabled(draft != original)
    }
    private func save() {
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let error = draft.validationError { validation = error; return }
        store.upsert(draft); dismiss()
    }
}

@MainActor
struct StretchEditor: View {
    @EnvironmentObject private var store: AppStore
    @State private var saveCopy = false
    let inLibrary: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var step: StretchStep
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var loadingPhoto = false
    @State private var error: String?
    @State private var editingCue: VisualCue?
    @State private var previewCue: VisualCue?
    @State private var downloadingID: UUID?
    @FocusState private var typing: Bool
    private let original: StretchStep
    let onSave: (StretchStep) -> Void
    init(step: StretchStep, inLibrary: Bool = false, onSave: @escaping (StretchStep) -> Void) {
        original = step
        _step = State(initialValue: step)
        self.inLibrary = inLibrary
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        TextField("Stretch name", text: $step.name).focused($typing)
                        Picker("Body area", selection: $step.area) { ForEach(BodyArea.allCases) { Text($0.rawValue).tag($0) } }
                        HStack { Text("Seconds per hold"); Spacer(); TextField("30", value: $step.seconds, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 90).focused($typing) }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack { ForEach([15, 20, 30, 45, 60, 90], id: \.self) { seconds in
                                Button("\(seconds)s") { step.seconds = seconds; typing = false }
                                    .buttonStyle(.bordered).tint(step.seconds == seconds ? Petal.rose : Petal.muted)
                            } }
                        }
                        Toggle("Repeat on both sides", isOn: $step.bothSides)
                        if step.bothSides { Text("\(step.seconds)s on each side. Set the side order in your routine.").font(.caption).foregroundStyle(Petal.muted) }
                        if !inLibrary { Toggle("Save a copy to My moves", isOn: $saveCopy) }
                    } header: { Text("Stretch & timer") } footer: {
                        Text(inLibrary ? "Choose 5–900 seconds. Editing a saved move leaves existing routines unchanged." : "Choose 5–900 seconds. Tap Done to save a reusable copy with its timer, notes and pictures if selected.")
                    }
                    Section {
                        StepVisualView(step: step).frame(height: 190).listRowBackground(Color.clear)
                        if step.photoData == nil, let suggestion = Catalog.suggestion(for: step.name), suggestion.pose != step.pose {
                            Button { step.pose = suggestion.pose } label: { Label("Use \(suggestion.pose.title) illustration", systemImage: "sparkles") }
                        }
                        Picker("Illustration", selection: $step.pose) { ForEach(Pose.allCases) { Text($0.title).tag($0) } }
                        let photoLabel = loadingPhoto ? "Loading photo…" : "Choose your own photo"
                        PhotosPicker(selection: $selectedPhoto, matching: .images, photoLibrary: .shared()) {
                            Label(photoLabel, systemImage: "photo")
                        }.disabled(loadingPhoto)
                        if step.photoData != nil { Button("Remove photo", role: .destructive) { step.photoData = nil; selectedPhoto = nil } }
                    } header: { Text("A visual reminder") } footer: { Text("Photos take priority over illustrations. Drawings are simplified pose reminders, not exact demonstrations of technique. A custom name is never used to invent a new pose.") }
                    Section {
                        ForEach(step.cues) { cue in
                            HStack {
                                Button { previewCue = cue } label: {
                                    Label { VStack(alignment: .leading, spacing: 4) { Text(cue.label); Text(cue.url?.host ?? "Web link").font(.caption).foregroundStyle(Petal.muted) } } icon: { Image(systemName: cue.kind.symbol) }
                                }.buttonStyle(.plain)
                                Spacer()
                                if downloadingID == cue.id { ProgressView() }
                                Menu {
                                    Button("Edit link", systemImage: "pencil") { editingCue = cue }
                                    Button("Preview", systemImage: "eye") { previewCue = cue }
                                    if cue.kind == .image { Button("Save image for offline use", systemImage: "arrow.down.circle") { downloadImage(cue) }.disabled(downloadingID != nil) }
                                    Button("Remove link", systemImage: "trash", role: .destructive) { step.visualCues = step.cues.filter { $0.id != cue.id } }
                                } label: { Image(systemName: "ellipsis.circle").padding(6) }
                            }
                        }
                        Button { editingCue = VisualCue() } label: { Label("Add image, video or web link", systemImage: "link.badge.plus") }.disabled(step.cues.count >= 10)
                    } header: { Text("Online visual cues · \(step.cues.count)/10") } footer: { Text("The first image link appears as the main visual when there is no saved photo. Use a link’s menu to save that image as your offline photo. Videos open when tapped and pause an active session.") }
                    Section("Your cues") {
                        TextField("How to do it, equipment, or a reminder…", text: $step.instructions, axis: .vertical).lineLimit(4...9).focused($typing)
                        if let entry = Catalog.entries.first(where: { $0.pose == step.pose }), step.instructions.isEmpty {
                            Button("Use the library’s instructions") { step.instructions = entry.instructions }
                        }
                    }
                }.petalRows()
            }
            .scrollContentBackground(.hidden).background(Petal.background)
            .navigationTitle(inLibrary ? "My move" : "Stretch").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { save() }.disabled(loadingPhoto || downloadingID != nil) }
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
                        step.photoData = try CueImageImporter.jpeg(from: data)
                    } catch { if selectedPhoto == photo { self.error = error.localizedDescription } }
                }
            }
            .sheet(item: $editingCue) { cue in
                VisualCueEditor(cue: cue, stretchName: step.name) { updated in
                    var cues = step.cues
                    if let index = cues.firstIndex(where: { $0.id == updated.id }) { cues[index] = updated }
                    else { cues.append(updated) }
                    step.visualCues = cues
                }
            }
            .sheet(item: $previewCue) { cue in VisualCuePreview(cue: cue) }
            .alert("Stretch details", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK") { error = nil } } message: { Text(error ?? "") }
        }.tint(Petal.rose).interactiveDismissDisabled(step != original)
    }
    private func save() {
        step.name = step.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let check = Routine(steps: [step])
        if let validation = check.validationError { error = validation; return }
        if saveCopy && !inLibrary { store.saveMove(step.freshCopy()) }
        onSave(step)
        dismiss()
    }
    private func downloadImage(_ cue: VisualCue) {
        guard let url = cue.url else { return }
        downloadingID = cue.id
        Task { @MainActor in
            defer { downloadingID = nil }
            do { step.photoData = try await CueImageImporter.download(url) }
            catch { self.error = error.localizedDescription }
        }
    }
}

