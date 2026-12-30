import SwiftUI

/// Choose an area and a time, and start a flow made from the library. Nothing is saved unless it’s added.
@MainActor
struct QuickFlowView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    @State private var area: BodyArea?
    @State private var minutes = 5
    @State private var variation = 0
    @State private var flow = Routine()
    @State private var least: BodyArea?
    @State private var ready = false
    @State private var draft: Routine?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SectionTitle(title: "A flow for today", subtitle: "Choose where and how long. The stretches go from standing to lying down.")
                VStack(alignment: .leading, spacing: 14) {
                    Text("Where").font(.headline).foregroundStyle(Petal.ink)
                    chips {
                        chip("A bit of everything", selected: area == nil) { area = nil }
                        ForEach(QuickFlow.areas) { item in chip(item.rawValue, selected: area == item) { area = item } }
                    }
                    if let least {
                        Text("\(least.rawValue) had the least time in the last four weeks.").font(.caption).foregroundStyle(Petal.muted)
                    }
                    Text("How long").font(.headline).foregroundStyle(Petal.ink)
                    chips { ForEach(QuickFlow.minutes, id: \.self) { item in chip("\(item) min", selected: minutes == item) { minutes = item } } }
                }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
                if !flow.steps.isEmpty {
                    TimingPills(routine: flow)
                    Button { session.start(flow, store: store) } label: { Label(session.active ? "Return to session" : "Begin stretching", systemImage: "play.fill") }.buttonStyle(PetalButtonStyle())
                    if QuickFlow.hasOthers(flow, area: area) {
                        Button { (flow, variation) = QuickFlow.another(after: flow, area: area, minutes: minutes, variation: variation) } label: { Label("Show me another", systemImage: "arrow.triangle.2.circlepath") }.buttonStyle(PetalButtonStyle(secondary: true))
                    }
                    Button { draft = flow.adopted(beside: store.data.routines) } label: { Label("Add to my routines", systemImage: "plus") }.buttonStyle(PetalButtonStyle(secondary: true))
                    SectionTitle(title: "The flow", subtitle: "\(flow.prepareSeconds)s to settle in · \(countText(flow.roundHolds.count, "hold")) per round")
                    FlowRows(routine: flow) { _ in }
                    Text("Skip anything that isn’t comfortable for you. These are everyday stretches, not an individual exercise prescription.").font(.footnote).foregroundStyle(Petal.muted)
                }
            }.padding(22)
        }.background(Petal.background)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $draft) { routine in RoutineEditor(routine: routine) }
            .onAppear {
                // Coming back from a session or the editor keeps the flow on screen.
                guard !ready else { return }
                ready = true
                least = store.data.leastPracticedArea(today: Date(), calendar: .current)
                area = least
                // A different flow each day.
                variation = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
                make()
            }
            .onChange(of: area) { _, _ in make() }
            .onChange(of: minutes) { _, _ in make() }
    }
    private func make() { flow = QuickFlow.make(area: area, minutes: minutes, variation: variation) }
    private func chips(@ViewBuilder _ content: () -> some View) -> some View {
        ScrollView(.horizontal, showsIndicators: false) { HStack { content() } }
    }
    private func chip(_ text: String, selected: Bool, choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            Text(text).font(.subheadline.weight(.semibold)).padding(.horizontal, 15).frame(minHeight: 44)
                .foregroundStyle(selected ? Color.white : Petal.rose)
                .background(selected ? Petal.roseFill : Petal.blush, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
