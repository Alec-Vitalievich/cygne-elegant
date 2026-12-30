import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct RoutineDetailView: View {
    let routineID: UUID
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    @Environment(\.dismiss) private var dismiss
    @State private var edit = false
    @State private var confirmDelete = false
    @State private var exporting = false
    @State private var exportFile: RoutineDocument?
    @State private var visualCue: VisualCue?
    private var routine: Routine? { store.data.routines.first { $0.id == routineID } }

    var body: some View {
        Group {
            if let routine {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        StepVisualView(step: routine.steps.first ?? StretchStep()).frame(height: 210)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) { RoutineIconView(routine: routine, size: 32); BalletHeading(routine.name, 41).fixedSize(horizontal: false, vertical: true) }
                            Text(routine.subtitle).foregroundStyle(Petal.muted)
                            if let done = store.data.doneText(routine, today: Date(), calendar: .current) {
                                Label(done, systemImage: "heart").font(.footnote).foregroundStyle(Petal.rose)
                            }
                        }
                        TimingPills(routine: routine)
                        Button { session.start(routine, store: store) } label: { Label(session.active ? "Return to session" : "Begin stretching", systemImage: "play.fill") }.buttonStyle(PetalButtonStyle())
                        if !session.active {
                            if routine.gentle.totalSeconds < routine.totalSeconds {
                                Button("Gentle day · \(durationText(routine.gentle.totalSeconds))") {
                                    session.start(routine.gentle, store: store, fitted: true)
                                }.buttonStyle(PetalButtonStyle(secondary: true))
                                    .accessibilityHint("Shortens holds for this session only")
                            }
                            if let longer = store.data.readyForLonger(routine) { LongerHoldsCard(routine: routine, longer: longer) }
                            FitTimeCard(routine: routine)
                        }
                        SectionTitle(title: "Your flow", subtitle: "\(routine.prepareSeconds)s to settle in · \(countText(routine.roundHolds.count, "hold")) per round")
                        FlowRows(routine: routine) { visualCue = $0 }
                    }.padding(22)
                }.background(Petal.background)
                    .sheet(isPresented: $edit) { RoutineEditor(routine: routine) }
                    .fileExporter(isPresented: $exporting, document: exportFile, contentType: .json, defaultFilename: "Cygne-Elegant-Routine") { result in if case .failure(let error) = result { store.errorMessage = error.localizedDescription } }
            } else { ContentUnavailableView("Routine removed", systemImage: "leaf") }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $visualCue) { cue in VisualCuePreview(cue: cue) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let routine, routine.hideProgression == true {
                        Button("Show longer hold suggestions") {
                            var copy = routine
                            copy.hideProgression = nil
                            store.upsert(copy)
                        }
                    }
                    Button("Edit routine", systemImage: "pencil") { edit = true }
                    Button("Toggle favourite", systemImage: "heart") { store.favorite(routineID) }
                    Button("Duplicate", systemImage: "plus.square.on.square") { if let routine { store.upsert(routine.duplicated()) } }
                    Button("Export routine", systemImage: "square.and.arrow.up") {
                        if let routine { exportFile = RoutineDocument(routines: [routine]); exporting = true }
                    }
                    Button("Delete routine", systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .confirmationDialog("Delete this routine?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete routine", role: .destructive) { if let routine { store.delete(routine) }; dismiss() }
        } message: { Text("Restore this routine in Settings under Recently deleted. Journal entries stay saved. Planned days will be removed.") }
    }
}

@MainActor
struct TimingPills: View {
    let routine: Routine
    var body: some View {
        // One below the other when large text doesn’t fit in a row.
        ViewThatFits(in: .horizontal) {
            HStack { pills }
            VStack(alignment: .leading) { pills }
        }
    }
    @ViewBuilder private var pills: some View {
        Pill(text: durationText(routine.totalSeconds), symbol: "clock")
        Pill(text: countText(routine.rounds, "round"))
        Pill(text: "\(routine.restSeconds)s rest")
    }
}

/// Every hold in one round, in the order the timer plays them.
@MainActor
struct FlowRows: View {
    let routine: Routine
    let onCue: (VisualCue) -> Void
    var body: some View {
        ForEach(routine.roundHolds) { hold in
            let step = hold.step
            HStack(alignment: .top, spacing: 13) {
                Text(String(format: "%02d", hold.id + 1)).font(.system(.headline, design: .chosen(or: .serif))).foregroundStyle(Petal.rose).fixedSize().frame(minWidth: 28)
                VStack(alignment: .leading, spacing: 7) {
                    Text(hold.label).font(.headline).foregroundStyle(Petal.ink)
                    Text("\(step.seconds)s · \(step.area.rawValue)").font(.caption).foregroundStyle(Petal.muted)
                    if !step.instructions.isEmpty { Text(step.instructions).font(.footnote).foregroundStyle(Petal.muted) }
                    if !step.cues.isEmpty { CueLinks(cues: step.cues, onOpen: onCue) }
                }
                Spacer(minLength: 0)
                PoseArt(pose: step.pose, photo: step.photoData, mirrored: hold.side == "Right").frame(width: 64, height: 70)
            }.petalCard()
        }
    }
}

/// Offered after a few complete sessions, so holds can grow slowly. Nothing changes without a tap.
@MainActor
struct LongerHoldsCard: View {
    let routine: Routine
    let longer: Routine
    @EnvironmentObject private var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ready for a little longer?").font(.headline).foregroundStyle(Petal.ink)
            Text("You’ve finished this routine a few times now. You could stay \(Routine.growth) seconds longer in each stretch, from \(routine.holdTimesText) to \(longer.holdTimesText).")
                .font(.subheadline).foregroundStyle(Petal.muted).fixedSize(horizontal: false, vertical: true)
            Button { store.upsert(longer) } label: { Label("Hold \(Routine.growth) seconds longer", systemImage: "plus") }.buttonStyle(PetalButtonStyle(secondary: true))
            Button("Stop suggesting longer holds for this routine") {
                var copy = routine
                copy.hideProgression = true
                store.upsert(copy)
            }.font(.subheadline)
            Button { store.keepHolds(routine) } label: { Text("Not yet").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle()) }
                .buttonStyle(.plain).foregroundStyle(Petal.rose)
        }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
    }
}
