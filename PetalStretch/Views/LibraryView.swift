import SwiftUI

@MainActor
struct LibraryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var search = ""
    @State private var area: BodyArea?
    @State private var selected: CatalogEntry?
    private var entries: [CatalogEntry] {
        Catalog.entries.filter { entry in
            (area == nil || area == entry.area) && (search.isEmpty || entry.pose.title.localizedCaseInsensitiveContains(search) || entry.aliases.contains { $0.localizedCaseInsensitiveContains(search) })
        }
    }
    private var starters: [Routine] {
        Catalog.starters.filter { flow in
            search.isEmpty || flow.name.localizedCaseInsensitiveContains(search) || flow.steps.contains { $0.name.localizedCaseInsensitiveContains(search) }
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                NavigationLink { SavedMovesView() } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "bookmark.fill").font(.title3).foregroundStyle(Petal.rose)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("My moves").font(.headline).foregroundStyle(Petal.ink)
                            Text("\(store.data.moves.count) saved · Create or edit a move").font(.caption).foregroundStyle(Petal.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption)
                    }.petalCard()
                }.buttonStyle(.plain)
                if search.isEmpty {
                    NavigationLink { QuickFlowView() } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "wand.and.stars").font(.title3).foregroundStyle(Petal.rose)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("A flow for today").font(.headline).foregroundStyle(Petal.ink)
                                Text("Choose an area and a time, and start").font(.caption).foregroundStyle(Petal.muted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption)
                        }.petalCard()
                    }.buttonStyle(.plain)
                }
                if !starters.isEmpty {
                    SectionTitle(title: "A place to start", subtitle: "Try a flow now, or add it and adjust every detail.")
                    StarterRow(flows: starters)
                }
                SectionTitle(title: "Stretch library", subtitle: "Choose an illustration to see its cues.")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        filterButton("All", value: nil)
                        ForEach(BodyArea.allCases) { item in filterButton(item.rawValue, value: item) }
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 14)], spacing: 20) {
                    ForEach(entries) { entry in
                        Button { selected = entry } label: {
                            VStack(alignment: .leading, spacing: 9) {
                                PoseArt(pose: entry.pose).frame(height: 135)
                                Text(entry.pose.title).font(.subheadline.weight(.semibold)).foregroundStyle(Petal.ink).multilineTextAlignment(.leading)
                                Text(entry.area.rawValue).font(.caption).foregroundStyle(Petal.muted)
                            }.frame(maxWidth: .infinity, alignment: .topLeading)
                        }.buttonStyle(.plain)
                    }
                }
                if entries.isEmpty { ContentUnavailableView.search(text: search) }
            }.padding(22)
        }.background(Petal.background)
            .navigationTitle("Discover").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Shoulders, butterfly, calf…")
            .sheet(item: $selected) { entry in CatalogDetail(entry: entry) }
    }
    private func filterButton(_ text: String, value: BodyArea?) -> some View {
        Button { area = value } label: { Text(text).font(.caption.weight(.semibold)).padding(.horizontal, 15).padding(.vertical, 10).background(area == value ? Petal.roseFill : Petal.surface, in: Capsule()).foregroundStyle(area == value ? .white : Petal.muted) }.buttonStyle(.plain).accessibilityAddTraits(area == value ? .isSelected : [])
    }
}

@MainActor
struct CatalogDetail: View {
    let entry: CatalogEntry
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var newRoutine: Routine?
    @State private var notice: String?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    PoseArt(pose: entry.pose).frame(height: 240)
                    BalletHeading(entry.pose.title, 41).fixedSize(horizontal: false, vertical: true)
                    HStack { Pill(text: entry.area.rawValue); Pill(text: entry.bothSides ? "Both sides" : "Single hold") }
                    Text(entry.instructions).font(.body).lineSpacing(5).foregroundStyle(Petal.ink)
                    Text("Schematic pose reference. Keep the movement gentle and follow any individual instructions from your teacher or clinician.").font(.footnote).foregroundStyle(Petal.muted)
                    Menu {
                        Button("Start a new routine") { newRoutine = Routine(name: "My new flow", steps: [entry.step]) }
                        ForEach(store.data.routines) { routine in
                            Button(routine.name) {
                                var updated = routine; updated.steps.append(entry.step)
                                if let error = updated.validationError { notice = error }
                                else { store.upsert(updated); notice = "Added to \(routine.name)." }
                            }
                        }
                    } label: { Label("Add to a routine", systemImage: "plus") }.buttonStyle(PetalButtonStyle())
                }.padding(24)
            }.background(Petal.background)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                .sheet(item: $newRoutine) { routine in RoutineEditor(routine: routine) }
                .alert("Your routine", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) { Button("OK") { notice = nil } } message: { Text(notice ?? "") }
        }.tint(Petal.rose)
    }
}
