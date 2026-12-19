import SwiftUI

enum Petal {
    static let paper = Color(red: 1, green: 0.993, blue: 0.978)
    static let background = Color(red: 1, green: 0.967, blue: 0.978)
    static let rose = Color(red: 0.66, green: 0.23, blue: 0.39)
    static let ink = Color(red: 0.29, green: 0.18, blue: 0.23)
    static let muted = Color(red: 0.49, green: 0.36, blue: 0.40)
    static let blush = Color(red: 0.965, green: 0.858, blue: 0.895)
    static let peach = Color(red: 0.972, green: 0.915, blue: 0.868)
    static let sage = Color(red: 0.87, green: 0.92, blue: 0.88)
}

struct PetalButtonStyle: ButtonStyle {
    var secondary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).padding(.vertical, 16).frame(maxWidth: .infinity)
            .foregroundStyle(secondary ? Petal.rose : .white)
            .background(secondary ? Petal.blush : Petal.rose, in: RoundedRectangle(cornerRadius: 20))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension View {
    func petalCard() -> some View {
        self.padding(18).background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(Petal.blush.opacity(0.55), lineWidth: 1))
    }
}

@MainActor
struct Pill: View {
    let text: String
    var symbol: String? = nil
    var body: some View {
        HStack(spacing: 4) { if let symbol { Image(systemName: symbol) }; Text(text) }
            .font(.caption.weight(.medium)).foregroundStyle(Petal.muted)
            .padding(.horizontal, 10).padding(.vertical, 6).background(Petal.background, in: Capsule())
    }
}

@MainActor
struct SectionTitle: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.ballet(37)).foregroundStyle(Petal.ink)
            Text(subtitle).font(.subheadline).foregroundStyle(Petal.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Font {
    static func ballet(_ size: CGFloat) -> Font {
        .custom("Ballet48pt-Regular", size: size, relativeTo: .title2)
    }
}
