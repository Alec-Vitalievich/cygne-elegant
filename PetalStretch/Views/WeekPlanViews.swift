import SwiftUI

private func dayName(_ weekday: Int) -> String { Calendar.current.standaloneWeekdaySymbols[weekday - 1] }

/// This week’s plan on the Routines page. Choosing a day shows what is planned for it.
@MainActor
struct WeekPlanCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    @State private var editing = false
    /// Nothing for today, so the card moves on with the date.
    @State private var chosen: Int?

    var body: some View {
        let days = WeekPlan.days(store.data, today: Date(), calendar: .current)
        Group {
            if store.data.plan.isEmpty { invitation }
            else if let shown = days.first(where: { $0.weekday == chosen }) ?? days.first(where: \.isToday) { week(days, shown: shown) }
        }
        .sheet(isPresented: $editing) { WeekPlanEditor(plan: store.data.plan) }
    }

    private var invitation: some View {
        Button { editing = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "calendar").font(.title3).foregroundStyle(Petal.rose)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Plan your week").font(.headline).foregroundStyle(Petal.ink)
                    Text("Choose which routines you’d like on which days.").font(.caption).foregroundStyle(Petal.muted)
                }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Petal.muted)
            }.petalCard()
        }.buttonStyle(.plain).disabled(store.data.routines.isEmpty)
    }

    private func week(_ days: [PlanDay], shown: PlanDay) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Your week").font(.headline).foregroundStyle(Petal.ink).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Edit plan") { editing = true }.font(.subheadline.weight(.semibold)).foregroundStyle(Petal.rose)
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
            HStack(spacing: 0) { ForEach(days) { day in dayButton(day, selected: day.id == shown.id) } }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge).padding(.horizontal, -8)
            VStack(alignment: .leading, spacing: 10) {
                Text(shown.isToday ? "Today" : dayName(shown.weekday)).font(.subheadline.weight(.semibold)).foregroundStyle(Petal.ink)
                if shown.items.isEmpty {
                    Text("Nothing planned. Rest is part of it too.").font(.subheadline).foregroundStyle(Petal.muted)
                }
                ForEach(shown.items) { item in itemRow(item) }
            }
        }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
    }

    private func dayButton(_ day: PlanDay, selected: Bool) -> some View {
        Button { chosen = day.isToday ? nil : day.weekday } label: {
            VStack(spacing: 6) {
                Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day.weekday - 1])
                    .font(.caption.weight(day.isToday ? .bold : .semibold)).foregroundStyle(day.isToday ? Petal.rose : Petal.muted)
                ZStack {
                    Circle().fill(day.isDone ? Petal.roseFill : day.items.isEmpty ? Color.clear : Petal.blush)
                    if day.isDone { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.white) }
                    else if day.items.isEmpty { Circle().fill(Petal.muted.opacity(0.4)).frame(width: 5, height: 5) }
                    else { Text("\(day.items.count)").font(.caption.weight(.semibold)).foregroundStyle(Petal.ink) }
                }
                .frame(width: 30, height: 30).padding(3)
                .overlay { if selected { Circle().strokeBorder(Petal.ink, lineWidth: 2) } }
            }.frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel((day.isToday ? "Today, " : "") + dayName(day.weekday))
        .accessibilityValue(day.summary)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func itemRow(_ item: PlanItem) -> some View {
        HStack(spacing: 12) {
            NavigationLink { RoutineDetailView(routineID: item.routine.id) } label: {
                HStack(spacing: 12) {
                    RoutineIconView(routine: item.routine, size: 26)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.routine.name).font(.subheadline.weight(.medium)).foregroundStyle(Petal.ink)
                        Text(item.done ? "Done" : durationText(item.routine.totalSeconds)).font(.caption).foregroundStyle(Petal.muted)
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            if item.done { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Petal.rose).frame(width: 44, height: 44).accessibilityHidden(true) }
            else {
                Button { session.start(item.routine, store: store) } label: {
                    Image(systemName: "play.fill").font(.subheadline).foregroundStyle(.white)
                        .frame(width: 44, height: 44).background(Petal.roseFill, in: Circle())
                }.buttonStyle(.plain).accessibilityLabel("Start \(item.routine.name)")
            }
        }
    }
}

@MainActor
struct WeekPlanEditor: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: [PlannedSession]
    @State private var matchGoal = false
    private let original: [PlannedSession]
    init(plan: [PlannedSession]) { original = plan; _draft = State(initialValue: plan) }

    private var goal: Int { store.data.preferences.weeklyGoal }
    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section { Text("Pick the routines you’d like on each day. The plan repeats every week, and a day you miss is never marked against you.").font(.subheadline).foregroundStyle(Petal.muted) }
                    ForEach(WeekPlan.weekdays(.current), id: \.self) { weekday in daySection(weekday) }
                    if (1...14).contains(draft.count) && draft.count != goal {
                        Section {
                            Toggle("Make my weekly intention \(countText(draft.count, "session"))", isOn: $matchGoal)
                        } footer: { Text("Your weekly intention is \(countText(goal, "session")) now.") }
                    }
                }.petalRows()
            }
            .scrollContentBackground(.hidden).background(Petal.background)
            .navigationTitle("Plan your week").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.fontWeight(.semibold) }
            }
        }.tint(Petal.rose).interactiveDismissDisabled(draft != original)
    }

    private func daySection(_ weekday: Int) -> some View {
        let planned = draft.filter { $0.weekday == weekday }
        let free = store.data.routines.filter { routine in !planned.contains { $0.routineID == routine.id } }
        return Section(dayName(weekday)) {
            ForEach(planned) { item in
                if let routine = store.data.routines.first(where: { $0.id == item.routineID }) {
                    HStack(spacing: 12) {
                        RoutineIconView(routine: routine, size: 22)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(routine.name).foregroundStyle(Petal.ink)
                            Text(durationText(routine.totalSeconds)).font(.caption).foregroundStyle(Petal.muted)
                        }
                        Spacer(minLength: 0)
                        Button { draft.removeAll { $0.id == item.id } } label: {
                            Image(systemName: "minus.circle").font(.title3).foregroundStyle(Petal.rose).frame(width: 44, height: 36).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel("Remove \(routine.name) from \(dayName(weekday))")
                    }
                }
            }
            if !free.isEmpty {
                Menu {
                    ForEach(free) { routine in
                        Button(routine.name) { draft.append(PlannedSession(weekday: weekday, routineID: routine.id)) }
                    }
                } label: {
                    // The whole row opens the menu, not only the words.
                    HStack(spacing: 16) { Image(systemName: "plus"); Text("Add a routine").multilineTextAlignment(.leading) }.padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading).contentShape(Rectangle())
                }
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                    .accessibilityLabel("Add a routine to \(dayName(weekday))")
            }
        }
    }

    private func save() {
        if matchGoal && (1...14).contains(draft.count) { store.data.preferences.weeklyGoal = draft.count }
        store.setPlan(draft)
        dismiss()
    }
}
