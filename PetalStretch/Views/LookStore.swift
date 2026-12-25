import SwiftUI
import Observation

/// Holds the chosen look. A screen that uses its colours or fonts draws itself again when they change.
@Observable final class LookStore {
    static let shared = LookStore()
    static let setting = "look"
    var look: AppLook {
        didSet {
            guard look != oldValue else { return }
            colours = [:]
            UserDefaults.standard.set(try? JSONEncoder().encode(look), forKey: Self.setting)
        }
    }
    @ObservationIgnored private var colours: [Int: Color] = [:]

    private init() {
        look = UserDefaults.standard.data(forKey: Self.setting).flatMap { try? JSONDecoder().decode(AppLook.self, from: $0) } ?? AppLook()
    }

    func colour(light: Int, dark: Int) -> Color {
        // Read first, so the screen is told about a change even when the colour is already made.
        let look = self.look
        let key = light << 24 | dark
        if let made = colours[key] { return made }
        func shade(_ hex: Int) -> UIColor {
            let part = Shade(look.tint(hex))
            return UIColor(red: part.red, green: part.green, blue: part.blue, alpha: 1)
        }
        let day = shade(light), night = shade(dark)
        let made = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? night : day })
        colours[key] = made
        return made
    }
}

extension AppLook.Lettering {
    /// Nothing for the original lettering, which mixes designs.
    var design: Font.Design? {
        switch self {
        case .original: return nil
        case .rounded: return .rounded
        case .plain: return .default
        case .book: return .serif
        }
    }
}

extension Font.Design {
    /// The chosen lettering, or the design this text has in the original look.
    static func chosen(or original: Font.Design) -> Font.Design { LookStore.shared.look.text.design ?? original }
}

extension Color {
    init(light: Int, dark: Int) { self = LookStore.shared.colour(light: light, dark: dark) }
}

extension Binding where Value == Color {
    /// Your own colour, for a colour picker.
    static var customLook: Binding<Color> {
        Binding(get: {
            let part = Shade(LookStore.shared.look.custom ?? 0xD9708F)
            return Color(red: part.red, green: part.green, blue: part.blue)
        }, set: { picked in
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
            UIColor(picked).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
            var look = LookStore.shared.look
            look.custom = Shade(red: red, green: green, blue: blue).hex
            look.theme = .custom
            LookStore.shared.look = look
        })
    }
}

/// The colours to choose from.
struct ThemeGrid: View {
    let accent: Int
    var body: some View {
        let store = LookStore.shared
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 8)], spacing: 14) {
            ForEach(AppLook.Theme.allCases.filter { $0 != .custom }, id: \.self) { theme in
                let chosen = store.look.theme == theme
                Button { store.look.theme = theme } label: {
                    VStack(spacing: 5) {
                        Circle().fill(fill(theme)).frame(width: 44, height: 44)
                            .overlay { if chosen { Image(systemName: "checkmark").font(.headline).foregroundStyle(.white) } }
                        Text(theme.rawValue).font(.caption).lineLimit(1).minimumScaleFactor(0.7)
                    }.frame(maxWidth: .infinity).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(theme.rawValue).accessibilityIdentifier("theme-" + theme.rawValue)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
    private func fill(_ theme: AppLook.Theme) -> Color {
        var look = AppLook()
        look.theme = theme
        let part = Shade(look.tint(accent))
        return Color(red: part.red, green: part.green, blue: part.blue)
    }
}
