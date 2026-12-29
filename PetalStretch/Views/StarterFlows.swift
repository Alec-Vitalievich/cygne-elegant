import SwiftUI

/// Starter flows at the top of Discover, side by side so the library stays within reach.
@MainActor
struct StarterRow: View {
    let flows: [Routine]
    /// Wider with large text, so words stay whole.
    @ScaledMetric(relativeTo: .subheadline) private var width = 165.0
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(flows) { flow in
                    NavigationLink { StarterFlowView(flow: flow) } label: { tile(flow) }.buttonStyle(.plain)
                }
            }.padding(.horizontal, 22)
        }.padding(.horizontal, -22)
    }
    private func tile(_ flow: Routine) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // The last move is usually what the flow leads to.
            PoseArt(pose: flow.steps.last?.pose ?? .custom).frame(height: 125).accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let emoji = flow.emoji { Text(emoji).accessibilityHidden(true) }
                Text(flow.name).font(.subheadline.weight(.semibold)).foregroundStyle(Petal.ink)
            }
            Text("\(durationText(flow.totalSeconds)) · \(countText(flow.steps.count, "move"))").font(.caption).foregroundStyle(Petal.muted)
        }.multilineTextAlignment(.leading).frame(width: min(width, 290), alignment: .topLeading).contentShape(Rectangle())
    }
}

/// Look through a starter flow, try it once, or add a copy to change.
@MainActor
struct StarterFlowView: View {
    let flow: Routine
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    @State private var draft: Routine?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PoseArt(pose: flow.steps.last?.pose ?? .custom).frame(height: 210)
                VStack(alignment: .leading, spacing: 8) {
                    BalletHeading(flow.name, 41).fixedSize(horizontal: false, vertical: true)
                    Text(flow.subtitle).foregroundStyle(Petal.muted)
                }
                TimingPills(routine: flow)
                Button { session.start(flow, store: store) } label: { Label(session.active ? "Return to session" : "Try it now", systemImage: "play.fill") }.buttonStyle(PetalButtonStyle())
                Button { draft = flow.adopted(beside: store.data.routines) } label: { Label("Add to my routines", systemImage: "plus") }.buttonStyle(PetalButtonStyle(secondary: true))
                SectionTitle(title: "The flow", subtitle: "\(flow.prepareSeconds)s to settle in · \(countText(flow.roundHolds.count, "hold")) per round")
                FlowRows(routine: flow) { _ in }
                Text("Starter flows are editable examples. Choose movements you already know are comfortable for you; they are not an individual exercise prescription.").font(.footnote).foregroundStyle(Petal.muted)
            }.padding(22)
        }.background(Petal.background)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $draft) { routine in RoutineEditor(routine: routine) }
    }
}
