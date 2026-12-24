import SwiftUI

/// A month of practice days. Tapping a day selects it, and tapping it again clears the selection.
@MainActor
struct PracticeCalendarCard: View {
    let month: PracticeMonth
    @Binding var shownMonth: Date?
    @Binding var selectedDay: Date?

    private var title: String { month.start.formatted(.dateTime.month(.wide).year()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            VStack(spacing: 0) {
                weekdayRow
                ForEach(month.weeks.indices, id: \.self) { index in weekRow(month.weeks[index]) }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .frame(maxWidth: 480).frame(maxWidth: .infinity)
            // Uses some of the card’s margin, so seven columns stay easy to tap on a small iPhone.
            .padding(.horizontal, -12)
            Text(month.summary).font(.subheadline.weight(.medium)).foregroundStyle(Petal.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Hearts mark days with a session of 30 seconds or more. More hearts mean more minutes: two from 5, three from 15. A dot marks a shorter session.")
                .font(.caption).foregroundStyle(Petal.muted).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
    }

    private var header: some View {
        HStack {
            monthButton("Previous month", symbol: "chevron.backward", target: month.previous)
            Text(title).font(.headline).foregroundStyle(Petal.ink).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
            monthButton("Next month", symbol: "chevron.forward", target: month.next)
        }
    }

    private func monthButton(_ label: String, symbol: String, target: Date?) -> some View {
        Button { shownMonth = target; selectedDay = nil } label: {
            Image(systemName: symbol).font(.headline).foregroundStyle(target == nil ? Petal.muted.opacity(0.35) : Petal.rose)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(target == nil)
        .accessibilityLabel(label).accessibilityValue("Showing \(title)")
    }

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(month.weekdays.indices, id: \.self) { index in
                Text(month.weekdays[index]).font(.caption.weight(.semibold)).foregroundStyle(Petal.muted).frame(maxWidth: .infinity)
            }
        }.padding(.bottom, 4).accessibilityHidden(true)
    }

    private func weekRow(_ week: [PracticeDay?]) -> some View {
        HStack(spacing: 0) {
            ForEach(week.indices, id: \.self) { index in
                if let day = week[index] { dayButton(day) }
                else { Color.clear.frame(maxWidth: .infinity).frame(height: 1).accessibilityHidden(true) }
            }
        }
    }

    private func dayButton(_ day: PracticeDay) -> some View {
        let selected = selectedDay == day.date
        let unavailable = day.isFuture && day.seconds == 0
        return Button { selectedDay = selected ? nil : day.date } label: {
            dayLabel(day, dimmed: unavailable)
                .background(fill(day), in: RoundedRectangle(cornerRadius: 11))
                .padding(3)
                .overlay { outline(today: day.isToday, selected: selected) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(unavailable)
        .accessibilityLabel((day.isToday ? "Today, " : "") + day.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(day.summary)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHidden(unavailable)
    }

    private func dayLabel(_ day: PracticeDay, dimmed: Bool) -> some View {
        VStack(spacing: 2) {
            Text("\(day.number)").font(.callout.weight(day.isToday ? .bold : .regular)).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 1) {
                ForEach(0..<day.hearts, id: \.self) { _ in Image(systemName: "heart.fill").font(.system(size: 7)) }
                if day.hearts == 0 && day.seconds > 0 { Circle().frame(width: 5, height: 5) }
            }.frame(height: 8)
        }
        .foregroundStyle(day.hearts == 3 ? Color.white : Petal.ink.opacity(dimmed ? 0.4 : 1))
        .frame(maxWidth: .infinity, minHeight: 42)
    }

    private func fill(_ day: PracticeDay) -> Color {
        switch day.hearts {
        case 0: return .clear
        case 1: return Petal.blush
        case 2: return Color(red: 0.90, green: 0.66, blue: 0.75)
        default: return Petal.rose
        }
    }

    @ViewBuilder private func outline(today: Bool, selected: Bool) -> some View {
        if selected { RoundedRectangle(cornerRadius: 14).strokeBorder(Petal.ink, lineWidth: 2.5) }
        else if today { RoundedRectangle(cornerRadius: 14).strokeBorder(Petal.rose, lineWidth: 1.5) }
    }
}

/// Heads the journal while it shows a single day or an earlier month.
@MainActor
struct JournalFilterCard: View {
    let title: String
    let message: String
    let showAll: () -> Void

    init(day: PracticeDay, showAll: @escaping () -> Void) {
        title = day.isToday ? "Today" : day.date.formatted(.dateTime.weekday(.wide).day().month(.wide))
        if day.seconds == 0 { message = day.isToday ? "Nothing here yet. Whenever you’re ready." : "A quiet day. There’s nothing to catch up on." }
        else if day.sessions == 0 { message = day.summary + ". Every little stretch stays in your journal." }
        else { message = day.summary }
        self.showAll = showAll
    }
    init(month: PracticeMonth, showAll: @escaping () -> Void) {
        title = month.start.formatted(.dateTime.month(.wide).year())
        message = month.seconds == 0 ? "A quiet month. There’s nothing to catch up on." : "Sessions from this month."
        self.showAll = showAll
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline).foregroundStyle(Petal.ink).accessibilityAddTraits(.isHeader)
            Text(message).font(.subheadline).foregroundStyle(Petal.muted).fixedSize(horizontal: false, vertical: true)
            Button(action: showAll) {
                Label("Show all entries", systemImage: "list.bullet").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Petal.rose).frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.frame(maxWidth: .infinity, alignment: .leading).petalCard()
    }
}
