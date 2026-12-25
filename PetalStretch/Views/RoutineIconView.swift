import SwiftUI

struct RoutineSymbol: Identifiable {
    var name: String
    var symbol: String
    var id: String { symbol }
    static let all: [RoutineSymbol] = [
        .init(name: "Petal", symbol: "sparkles"), .init(name: "Morning", symbol: "sun.max"),
        .init(name: "Evening", symbol: "moon.stars"), .init(name: "Ballet", symbol: "figure.ballet"),
        .init(name: "Desk", symbol: "laptopcomputer"), .init(name: "Heart", symbol: "heart"),
        .init(name: "Yoga", symbol: "figure.yoga"), .init(name: "Mindful", symbol: "figure.mind.and.body"),
        .init(name: "Walking", symbol: "figure.walk"), .init(name: "Running", symbol: "figure.run"),
        .init(name: "Cooldown", symbol: "figure.cooldown"), .init(name: "Strength", symbol: "dumbbell"),
        .init(name: "Leaf", symbol: "leaf"), .init(name: "Flower", symbol: "camera.macro"),
        .init(name: "Butterfly", symbol: "butterfly"), .init(name: "Sparkle", symbol: "sparkle"),
        .init(name: "Star", symbol: "star"), .init(name: "Moon", symbol: "moon"),
        .init(name: "Sleep", symbol: "bed.double"), .init(name: "Cloud", symbol: "cloud"),
        .init(name: "Water", symbol: "drop"), .init(name: "Energy", symbol: "bolt"),
        .init(name: "Warmth", symbol: "flame"), .init(name: "Music", symbol: "music.note"),
        .init(name: "Book", symbol: "book.closed"), .init(name: "Tea", symbol: "cup.and.saucer"),
        .init(name: "Time", symbol: "timer"), .init(name: "Flow", symbol: "wind")
    ]
}

@MainActor
struct RoutineIconView: View {
    let routine: Routine
    var size: CGFloat = 26
    var body: some View {
        Group {
            if let emoji = routine.emoji, !emoji.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(emoji).font(.system(size: size)).lineLimit(1).minimumScaleFactor(0.5)
            } else { Image(systemName: routine.symbol).font(.system(size: size)).foregroundStyle(Petal.rose) }
        }.accessibilityLabel("Icon for \(routine.name)")
    }
}

@MainActor
struct RoutineIconPicker: View {
    @Binding var routine: Routine
    @State private var useEmoji: Bool
    init(routine: Binding<Routine>) {
        _routine = routine
        _useEmoji = State(initialValue: !(routine.wrappedValue.emoji ?? "").isEmpty)
    }
    private let emojiChoices = ["🦢", "🪞", "🪶", "🩵", "🌸", "🌷", "🩰", "🎀", "🤍", "🩷", "💗", "✨", "🦋", "🧘‍♀️", "🧘", "🌿", "🍃", "🌱", "🌼", "🪷", "🌺", "🕊️", "☀️", "🌙", "⭐️", "☁️", "🌈", "💧", "🫧", "🧸", "🐈", "🦌", "🐇", "🍵", "📖", "💪", "🏃‍♀️", "🎵", "🕯️", "💤"]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack { Spacer(); RoutineIconView(routine: routine, size: 58).frame(width: 110, height: 110).background(Petal.blush, in: RoundedRectangle(cornerRadius: 28)); Spacer() }
                Picker("Icon style", selection: $useEmoji) { Text("Emoji").tag(true); Text("Symbols").tag(false) }.pickerStyle(.segmented)
                if useEmoji {
                    TextField("Type an emoji using your keyboard", text: Binding(get: { routine.emoji ?? "" }, set: { routine.emoji = String($0.prefix(3)) }))
                        .font(.title2).padding(16).background(Petal.surface, in: RoundedRectangle(cornerRadius: 16))
                    Text("Choose below or use the emoji keyboard. Up to three emoji or characters.").font(.caption).foregroundStyle(Petal.muted)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 52))], spacing: 12) {
                        ForEach(emojiChoices, id: \.self) { emoji in
                            Button { routine.emoji = emoji } label: {
                                Text(emoji).font(.system(size: 29)).frame(maxWidth: .infinity).frame(height: 54).background(routine.emoji == emoji ? Petal.blush : Petal.surface, in: RoundedRectangle(cornerRadius: 15))
                            }.buttonStyle(.plain).accessibilityLabel("Choose \(emoji)").accessibilityAddTraits(routine.emoji == emoji ? .isSelected : [])
                        }
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 85))], spacing: 14) {
                        ForEach(RoutineSymbol.all) { icon in
                            Button { routine.symbol = icon.symbol; routine.emoji = nil } label: {
                                VStack(spacing: 9) { Image(systemName: icon.symbol).font(.title2); Text(icon.name).font(.caption) }.frame(maxWidth: .infinity).frame(height: 80).background(routine.symbol == icon.symbol ? Petal.blush : Petal.surface, in: RoundedRectangle(cornerRadius: 17)).foregroundStyle(Petal.rose)
                            }.buttonStyle(.plain).accessibilityAddTraits(routine.symbol == icon.symbol ? .isSelected : [])
                        }
                    }
                }
            }.padding(22)
        }.background(Petal.background).navigationTitle("Routine icon").navigationBarTitleDisplayMode(.inline)
            .onChange(of: useEmoji) { _, enabled in routine.emoji = enabled ? "🦢" : nil }
    }
}
