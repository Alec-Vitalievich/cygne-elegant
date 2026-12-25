import SwiftUI

@MainActor
struct SideOrderSection: View {
    @Binding var routine: Routine
    var body: some View {
        Section {
            Picker("Side order", selection: $routine.grouped) {
                Text("By move").tag(false)
                Text("By side").tag(true)
            }.pickerStyle(.segmented)
            if !routine.steps.isEmpty {
                DisclosureGroup("Preview one round") {
                    ForEach(routine.roundHolds) { hold in
                        HStack {
                            Text("\(hold.id + 1)").foregroundStyle(Petal.rose)
                            Text(hold.label)
                            Spacer()
                            Text("\(hold.step.seconds)s").foregroundStyle(Petal.muted)
                        }.font(.subheadline)
                    }
                }
            }
        } header: { Text("Side order") } footer: {
            Text(routine.grouped
                 ? "Do consecutive two-sided moves on the left, then repeat them on the right. A single hold starts a new group."
                 : "Finish the left and right sides of each move before starting the next one.")
        }
    }
}

@MainActor
struct MoveRow: View {
    let step: StretchStep
    let icon: String
    var body: some View {
        HStack(spacing: 12) {
            PoseArt(pose: step.pose, photo: step.photoData).frame(width: 65, height: 68)
            VStack(alignment: .leading, spacing: 4) {
                Text(step.name).foregroundStyle(Petal.ink)
                Text("\(step.area.rawValue) · \(step.seconds)s\(step.bothSides ? " per side" : "")")
                    .font(.caption).foregroundStyle(Petal.muted)
            }
            Spacer()
            Image(systemName: icon).foregroundStyle(Petal.rose)
        }.contentShape(Rectangle())
    }
}

@MainActor
struct SavedMovesView: View {
    @EnvironmentObject private var store: AppStore
    @State private var search = ""
    @State private var draft: StretchStep?
    @State private var removal: StretchStep?
    private var matches: [StretchStep] {
        store.data.moves.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.area.rawValue.localizedCaseInsensitiveContains(search) }
    }
    var body: some View {
        List {
            Group {
                Section {
                    Button { draft = StretchStep(name: "") } label: { Label("New move", systemImage: "plus") }
                    ForEach(matches) { move in
                        Button { draft = move } label: { MoveRow(step: move, icon: "pencil") }
                            .swipeActions {
                                Button(role: .destructive) { removal = move } label: { Label("Delete", systemImage: "trash") }
                            }
                    }
                } footer: {
                    Text("Add these moves from the routine editor. Each copy has its own timer and notes. Swipe left to remove a saved move.")
                }
                if matches.isEmpty && !search.isEmpty { ContentUnavailableView.search(text: search) }
            }.petalRows()
        }
        .scrollContentBackground(.hidden).background(Petal.background)
        .navigationTitle("My moves").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Find a saved move")
        .sheet(item: $draft) { step in
            StretchEditor(step: step, inLibrary: true) { store.saveMove($0) }
        }
        .confirmationDialog("Remove this saved move?", isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }), titleVisibility: .visible, presenting: removal) { move in
            Button("Remove from My moves", role: .destructive) { store.removeMove(move.id) }
        } message: { _ in Text("Copies in your routines will stay.") }
    }
}

@MainActor
struct CatalogPicker: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var added = 0
    let onAdd: (StretchStep) -> Void
    private var saved: [StretchStep] {
        store.data.moves.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.area.rawValue.localizedCaseInsensitiveContains(search) }
    }
    private var catalog: [CatalogEntry] {
        Catalog.entries.filter { entry in
            search.isEmpty || entry.pose.title.localizedCaseInsensitiveContains(search) ||
            entry.area.rawValue.localizedCaseInsensitiveContains(search) ||
            entry.aliases.contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }
    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section("My moves") {
                        if store.data.moves.isEmpty {
                            Text("Turn on “Save a copy to My moves” in stretch details, or create a move in Discover.")
                                .font(.footnote).foregroundStyle(Petal.muted)
                        } else if saved.isEmpty { Text("No matching saved moves").foregroundStyle(Petal.muted) }
                        ForEach(saved) { step in
                            Button { onAdd(step.freshCopy()); added += 1 } label: { MoveRow(step: step, icon: "plus.circle.fill") }
                        }
                    }
                    Section("Illustrated stretches") {
                        ForEach(catalog) { entry in
                            Button { onAdd(entry.step); added += 1 } label: { MoveRow(step: entry.step, icon: "plus.circle.fill") }
                        }
                    }
                }.petalRows()
            }
            .scrollContentBackground(.hidden).background(Petal.background)
            .navigationTitle("Choose stretches").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search)
            .safeAreaInset(edge: .bottom) { Text("\(added) added · Tap again to repeat a move").font(.caption).padding().frame(maxWidth: .infinity).background(Petal.background) }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(Petal.rose)
    }
}
