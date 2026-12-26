import SwiftUI

@MainActor
struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var scheme
    @State private var search = ""
    @State private var draft: Routine?
    private var routines: [Routine] {
        store.data.routines.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.steps.contains { $0.name.localizedCaseInsensitiveContains(search) } }
            .sorted { $0.isFavorite != $1.isFavorite ? $0.isFavorite : $0.createdAt < $1.createdAt }
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                if search.isEmpty {
                    VStack(spacing: 0) {
                        Image("Swan").resizable().scaledToFit().frame(width: 90, height: 90)
                            .blendMode(.multiply)
                            .background(Petal.background).compositingGroup()
                            .environment(\.colorScheme, .light)
                            .clipShape(RoundedRectangle(cornerRadius: scheme == .dark ? 45 : 0))
                            .padding(.bottom, scheme == .dark ? 10 : 0).accessibilityHidden(true)
                        BalletHeading("Cygne Élégant", 54, centered: true, singleLine: true).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            Label("\(store.weeklySessions) / \(store.data.preferences.weeklyGoal) this week", systemImage: "heart")
                            if store.streak > 0 { Text("·  \(store.streak) day streak") }
                        }.font(.footnote).foregroundStyle(Petal.muted)
                    }.frame(maxWidth: .infinity)
                    WeekPlanCard()
                }
                HStack {
                    BalletHeading("My routines", 37).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button { draft = Routine(emoji: "🦢") } label: {
                        Label("New", systemImage: "plus")
                            .font(.subheadline.weight(.semibold)).padding(.horizontal, 17).padding(.vertical, 12)
                            .background(Petal.roseFill, in: Capsule()).foregroundStyle(.white)
                            .fixedSize().dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    }
                }
                if routines.isEmpty {
                    ContentUnavailableView(search.isEmpty ? "Make your first routine" : "No matching routines", systemImage: "sparkles", description: Text(search.isEmpty ? "Type in the stretches you love and set a time for each." : "Try another name or stretch."))
                }
                ForEach(routines) { routine in
                    NavigationLink { RoutineDetailView(routineID: routine.id) } label: { RoutineCard(routine: routine) }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { store.favorite(routine.id) } label: { Label(routine.isFavorite ? "Unfavourite" : "Favourite", systemImage: "heart") }
                            Button { draft = routine } label: { Label("Edit", systemImage: "pencil") }
                            Button { store.upsert(routine.duplicated()) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                        }
                }
                Text("Comfort over intensity. Warm up first, breathe freely, and stop if a stretch hurts.")
                    .font(.footnote).foregroundStyle(Petal.muted).padding(.bottom, 15)
            }.frame(maxWidth: 580).padding(.horizontal, 18).padding(.vertical, 8)
        }.background(Petal.background)
            .navigationTitle("").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Find a routine or stretch")
            .sheet(item: $draft) { routine in RoutineEditor(routine: routine) }
    }
}

@MainActor
struct RoutineCard: View {
    let routine: Routine
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .topLeading) {
                StepVisualView(step: routine.steps.first ?? StretchStep()).frame(height: 174)
                RoutineIconView(routine: routine, size: 26)
                    .padding(10).background(Petal.surface.opacity(0.93), in: Capsule())
                    .overlay(Capsule().stroke(Petal.blush, lineWidth: 1)).padding(10)
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    BalletHeading(routine.name, 37).fixedSize(horizontal: false, vertical: true)
                    if !routine.subtitle.isEmpty {
                        Text(routine.subtitle).font(.subheadline).foregroundStyle(Petal.muted).lineLimit(2)
                    }
                }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.headline).foregroundStyle(Petal.rose)
                    .frame(width: 40, height: 40).background(Petal.background, in: Circle())
            }
            HStack {
                Pill(text: durationText(routine.totalSeconds), symbol: "clock")
                Pill(text: "\(routine.steps.count) \(routine.steps.count == 1 ? "move" : "moves")")
                Spacer(minLength: 0)
                if routine.isFavorite { Image(systemName: "heart.fill").foregroundStyle(Petal.rose).accessibilityLabel("Favourite") }
            }
        }.petalCard()
    }
}
