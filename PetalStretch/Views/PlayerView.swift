import SwiftUI

@MainActor
struct PlayerView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    @State private var confirmStop = false
    @State private var visualCue: VisualCue?

    var body: some View {
        Group {
            if let result = session.result {
                SessionSummary(record: result) { session.dismissResult() }
            } else if session.preparing {
                VStack(spacing: 22) {
                    PoseArt(pose: .butterfly).frame(width: 230, height: 200)
                    ProgressView().tint(Petal.rose)
                    BalletHeading("Preparing your little pause", 35, centered: true).fixedSize(horizontal: false, vertical: true)
                    Text("Laying out the audio cues for your session.").font(.subheadline).foregroundStyle(Petal.muted)
                    Button("Cancel") { session.cancelPreparation() }.padding()
                }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(Petal.background)
            } else if let clock = session.clock, let phase = session.phase {
                ScrollView {
                    VStack(spacing: 20) {
                        HStack {
                            Button { session.isPresented = false } label: { Image(systemName: "chevron.down").frame(width: 44, height: 44) }.accessibilityLabel("Minimise session")
                            Spacer()
                            HStack(spacing: 7) { RoutineIconView(routine: clock.plan.routine, size: 20); Text(clock.plan.routine.name).font(.subheadline.weight(.medium)).lineLimit(2).multilineTextAlignment(.center) }
                            Spacer()
                            Button { confirmStop = true } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }.accessibilityLabel("End session")
                        }.foregroundStyle(Petal.rose)
                        HStack { Pill(text: phase.kind == .hold ? "STRETCH" : phase.kind == .prepare ? "GET READY" : "TRANSITION"); Pill(text: "Round \(phase.round) / \(clock.plan.routine.rounds)") }
                            .lineLimit(1).minimumScaleFactor(0.5)
                        VStack(spacing: 8) {
                            BalletHeading(phase.title, 41, centered: true).fixedSize(horizontal: false, vertical: true)
                            if let side = phase.side, phase.kind == .hold { Text("\(side) side").font(.headline).foregroundStyle(Petal.rose) }
                            if phase.kind != .hold { Text("Next: \(phase.step?.name ?? "your first stretch")\(phase.side.map { " · \($0)" } ?? "")").font(.subheadline).foregroundStyle(Petal.muted).multilineTextAlignment(.center) }
                        }.accessibilityElement(children: .combine)
                        StepVisualView(step: phase.step ?? StretchStep(), mirrored: phase.side == "Right", animate: clock.isRunning).frame(height: 185)
                        ZStack {
                            Circle().stroke(Petal.blush, lineWidth: 7)
                            Circle().trim(from: 0, to: min(1, Double(session.remaining) / Double(phase.seconds)))
                                .stroke(Petal.rose, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
                                // Glides from second to second. A new interval starts with a full ring.
                                .animation(.linear(duration: 1), value: session.remaining).id(phase.id)
                            VStack(spacing: 2) {
                                Text(clockText(session.remaining)).font(.system(size: 57, weight: .light, design: .chosen(or: .rounded))).monospacedDigit().foregroundStyle(Petal.ink)
                                Text(clock.isRunning ? "breathe gently" : "paused").font(.caption).foregroundStyle(Petal.muted).lineLimit(1).minimumScaleFactor(0.4).frame(maxWidth: 140)
                            }
                        }.frame(width: 194, height: 194).accessibilityElement(children: .ignore).accessibilityLabel("\(session.remaining) seconds remaining, \(clock.isRunning ? "running" : "paused")")
                        HStack(spacing: 26) {
                            Button { session.previous() } label: { Image(systemName: "backward.end.fill").font(.title3).frame(width: 52, height: 52).background(Petal.surface, in: Circle()) }.accessibilityLabel("Previous interval")
                            Button { session.toggle() } label: { Image(systemName: clock.isRunning ? "pause.fill" : "play.fill").font(.title).frame(width: 80, height: 80).foregroundStyle(.white).background(Petal.roseFill, in: Circle()) }.accessibilityLabel(clock.isRunning ? "Pause" : "Resume")
                            Button { session.skip() } label: { Image(systemName: "forward.end.fill").font(.title3).frame(width: 52, height: 52).background(Petal.surface, in: Circle()) }.accessibilityLabel("Skip interval")
                        }.foregroundStyle(Petal.rose)
                        if session.canHoldLonger {
                            Button { session.holdLonger(phaseID: phase.id) } label: {
                                Label("Hold \(SessionController.longerBy) seconds longer", systemImage: "plus")
                                    .font(.subheadline.weight(.semibold)).padding(.horizontal, 17).frame(minHeight: 44)
                                    .background(Petal.blush, in: Capsule()).foregroundStyle(Petal.rose)
                            }.buttonStyle(.plain)
                        }
                        Button("Restart this interval") { session.restartPhase() }.font(.subheadline).frame(minHeight: 44)
                        VStack(spacing: 9) {
                            ProgressView(value: clock.elapsed, total: max(1, clock.plan.duration)).tint(Petal.rose)
                                .accessibilityLabel("Session progress")
                                .accessibilityValue("\(clock.completedHolds) of \(clock.plan.holdCount) holds completed, \(durationText(session.totalRemaining)) left")
                            HStack { Text("\(clock.completedHolds) / \(clock.plan.holdCount) holds completed"); Spacer(); Text("\(clockText(session.totalRemaining)) left") }.font(.caption).foregroundStyle(Petal.muted)
                        }
                        if let next = session.nextHold, phase.kind == .hold {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) { Text("UP NEXT").font(.caption2.weight(.bold)).tracking(1); Text(next.spokenTitle).font(.subheadline.weight(.medium)) }
                                Spacer(); Text("\(next.seconds)s").font(.subheadline).monospacedDigit()
                            }.foregroundStyle(Petal.muted).petalCard().accessibilityElement(children: .combine)
                        }
                        if let instructions = phase.step?.instructions, !instructions.isEmpty {
                            VStack(alignment: .leading, spacing: 8) { Text(phase.kind == .hold ? "Your cues" : "For the next stretch").font(.headline); Text(instructions).font(.subheadline).lineSpacing(4) }.foregroundStyle(Petal.ink).frame(maxWidth: .infinity, alignment: .leading).petalCard()
                        }
                        if let step = phase.step, !step.cues.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Watch & remember").font(.headline).foregroundStyle(Petal.ink)
                                CueLinks(cues: step.cues) { cue in session.pause(); visualCue = cue }
                                Text("Opening a reference pauses this session. Tap Resume when you’re ready.").font(.caption).foregroundStyle(Petal.muted)
                            }.petalCard()
                        }
                        if let message = session.message { Text(message).font(.footnote).foregroundStyle(Petal.rose).petalCard() }
                        Text("The halo is a gentle breathing cue; the drawing is a static pose reference.").font(.caption2).foregroundStyle(Petal.muted).multilineTextAlignment(.center)
                    }.padding(.horizontal, 24).padding(.bottom, 30)
                }.background(Petal.background)
            } else {
                VStack(spacing: 20) { Text("Ready when you are"); Button("Back to routines") { session.isPresented = false } }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Petal.background)
            }
        }
        .tint(Petal.rose).interactiveDismissDisabled()
        // The button would show through the question about ending the session.
        .safeAreaInset(edge: .bottom) {
            if let clock = session.clock, !clock.isRunning, !session.preparing, session.result == nil, !confirmStop {
                Button { session.resume() } label: { Label("Resume stretching", systemImage: "play.fill") }
                    .buttonStyle(PetalButtonStyle()).padding(.horizontal, 24).padding(.vertical, 10).background(Petal.background)
            }
        }
        .sheet(item: $visualCue) { cue in VisualCuePreview(cue: cue) }
        // An alert, because a dialog on newer iPhones leaves out its Keep stretching button.
        .alert("End this session?", isPresented: $confirmStop) {
            Button("End & save time practised") { session.finish(completed: false) }
            Button("Keep stretching", role: .cancel) {}
        } message: { Text("Only time you actually spent on stretches will count.") }
    }
}

@MainActor
struct SessionSummary: View {
    @EnvironmentObject private var store: AppStore
    @State private var record: SessionRecord
    let onDone: () -> Void
    init(record: SessionRecord, onDone: @escaping () -> Void) { _record = State(initialValue: record); self.onDone = onDone }
    var body: some View {
        ScrollView {
            VStack(spacing: 25) {
                Spacer(minLength: 25)
                Image(systemName: "heart.circle").font(.system(size: 85, weight: .ultraLight)).foregroundStyle(Petal.rose)
                BalletHeading(record.complete ? "A little softer." : "A moment for you.", 43, centered: true).fixedSize(horizontal: false, vertical: true)
                Text(record.routineName).font(.headline).foregroundStyle(Petal.muted)
                HStack {
                    VStack(spacing: 8) { Text(durationText(record.practicedSeconds)).font(.title2); Text("time stretching").font(.caption) }.frame(maxWidth: .infinity)
                    Divider()
                    VStack(spacing: 8) { Text("\(record.completedHolds) / \(record.totalHolds)").font(.title2); Text("full holds").font(.caption) }.frame(maxWidth: .infinity)
                }.foregroundStyle(Petal.ink).fixedSize(horizontal: false, vertical: true).frame(minHeight: 65).petalCard()
                VStack(alignment: .leading, spacing: 13) {
                    BalletHeading("How do you feel?", 35, centered: true).fixedSize(horizontal: false, vertical: true)
                    ViewThatFits {
                        HStack { feelingButtons }
                        VStack(alignment: .leading) { feelingButtons }
                    }
                    TextField("A little note to future you…", text: $record.note, axis: .vertical).lineLimit(3...6).padding(15).background(Petal.surface, in: RoundedRectangle(cornerRadius: 16))
                }.foregroundStyle(Petal.ink)
                if record.counts { Text(weekText).font(.subheadline.weight(.medium)).foregroundStyle(Petal.rose).multilineTextAlignment(.center) }
                Text(record.practicedSeconds > 0 ? "Practice time excludes pauses, rests and skipped intervals." : "No stretch time recorded in this session.").font(.footnote).foregroundStyle(Petal.muted).multilineTextAlignment(.center)
                Button("Save & finish") { store.updateRecord(record); onDone() }.buttonStyle(PetalButtonStyle())
            }.padding(25)
        }.background(Petal.background)
    }
    private var weekText: String {
        let done = store.weeklySessions, goal = store.data.preferences.weeklyGoal
        return done < goal ? "\(done) of \(countText(goal, "session")) this week" : "You’ve reached your weekly intention 🌸"
    }
    @ViewBuilder private var feelingButtons: some View {
        ForEach(["Relaxed", "Energised", "Same", "Uncomfortable"], id: \.self) { feeling in
            Button(feeling) { record.feeling = feeling }.font(.caption.weight(.medium)).padding(.horizontal, 10).padding(.vertical, 12).background(record.feeling == feeling ? Petal.blush : Petal.surface, in: Capsule()).foregroundStyle(Petal.rose)
                .accessibilityAddTraits(record.feeling == feeling ? .isSelected : [])
        }
    }
}
