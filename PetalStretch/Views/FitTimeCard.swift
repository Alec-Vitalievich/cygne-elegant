import SwiftUI

/// Offers a shorter or longer version of a routine for one session. The saved routine is only read.
@MainActor
struct FitTimeCard: View {
    let routine: Routine
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    @State private var minutes: Int?
    @State private var showHolds = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Fit my time").font(.headline).foregroundStyle(Petal.ink)
                Text("How long do you have today?").font(.subheadline).foregroundStyle(Petal.muted)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack { ForEach(TimeFit.choices(for: routine), id: \.self) { choice in choiceButton(choice) } }
            }
            if let minutes, let fit = TimeFit(routine, minutes: minutes) {
                Stepper("\(minutes) min", value: Binding(get: { self.minutes ?? minutes }, set: { self.minutes = $0 }), in: TimeFit.minutes)
                    .foregroundStyle(Petal.ink)
                Divider()
                if let message = note(fit, minutes: minutes) {
                    Text(message).font(.subheadline).foregroundStyle(Petal.ink).fixedSize(horizontal: false, vertical: true)
                }
                preview(fit.routine)
                Button { session.start(fit.routine, store: store, fitted: fit.routine != routine) } label: {
                    Label("Start the \(durationText(fit.routine.totalSeconds)) version", systemImage: "play")
                }.buttonStyle(PetalButtonStyle(secondary: true))
                Text("Just for this session. Your saved routine stays the same.").font(.caption).foregroundStyle(Petal.muted)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
    }

    private func choiceButton(_ choice: Int) -> some View {
        let selected = minutes == choice
        return Button { minutes = choice } label: {
            HStack(spacing: 5) {
                if selected { Image(systemName: "checkmark").accessibilityHidden(true) }
                Text("\(choice) min")
            }
            .font(.subheadline.weight(.semibold)).padding(.horizontal, 15).frame(minHeight: 44)
            .foregroundStyle(selected ? Color.white : Petal.rose)
            .background(selected ? Petal.roseFill : Petal.blush, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func preview(_ adjusted: Routine) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            comparison("Total time", saved: durationText(routine.totalSeconds), now: durationText(adjusted.totalSeconds))
            comparison("Rounds", saved: "\(routine.rounds)", now: "\(adjusted.rounds)")
            comparison("Each hold", saved: routine.holdTimesText, now: adjusted.holdTimesText)
            DisclosureGroup("See every stretch", isExpanded: $showHolds) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(zip(routine.steps, adjusted.steps)), id: \.0.id) { saved, now in
                        comparison(saved.name + (saved.bothSides ? " (each side)" : ""), saved: "\(saved.seconds)s", now: "\(now.seconds)s")
                    }
                }.padding(.top, 10)
            }.font(.subheadline).tint(Petal.rose)
        }
    }

    private func comparison(_ title: String, saved: String, now: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title).foregroundStyle(Petal.muted)
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(now).fontWeight(.semibold).foregroundStyle(Petal.ink)
                Text(saved == now ? "same as saved" : "saved: \(saved)").font(.caption).foregroundStyle(Petal.muted)
            }.multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }

    private func note(_ fit: TimeFit, minutes: Int) -> String? {
        let length = durationText(fit.routine.totalSeconds)
        switch fit.outcome {
        case .tooShort: return "This routine can’t fit into \(minutes) min without leaving something out. The shortest version is \(length)."
        case .tooLong: return "This routine won’t comfortably fill \(minutes) min. The longest version is \(length)."
        case .fits:
            if fit.routine == routine { return "Your routine already fits, just as you saved it." }
            return fit.spareSeconds >= 60 ? "This is as close as it gets without going over \(minutes) min." : nil
        }
    }
}
