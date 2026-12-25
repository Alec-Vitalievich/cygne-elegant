import SwiftUI

/// The rose shades. Another colour from Settings moves them to its own hue.
enum Petal {
    static var paper: Color { Color(light: 0xFFFDF9, dark: 0x2B1D24) }
    static var background: Color { Color(light: 0xFFF7F9, dark: 0x1A1216) }
    /// Cards and fields.
    static var surface: Color { Color(light: 0xFFFFFF, dark: 0x2B1D24) }
    /// Text and icons. White words go on roseFill.
    static var rose: Color { Color(light: 0xA83B63, dark: 0xF598B8) }
    static var roseFill: Color { Color(light: 0xA83B63, dark: 0xA83B63) }
    static var ink: Color { Color(light: 0x4A2E3B, dark: 0xFBEAF0) }
    static var muted: Color { Color(light: 0x7D5C66, dark: 0xCDB0BB) }
    static var blush: Color { Color(light: 0xF6DBE4, dark: 0x4D2C3A) }
    /// Between blush and roseFill, for two hearts on the calendar.
    static var heart: Color { Color(light: 0xE6A8BF, dark: 0x7A3F56) }
}

enum Appearance: String, CaseIterable {
    case automatic = "Automatic", light = "Light", dark = "Dark"
    static let setting = "appearance"
    var style: UIUserInterfaceStyle {
        switch self {
        case .automatic: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Applies light or dark and the text size to the whole window, so sheets, full-screen covers, alerts
/// and the keyboard follow them too. A sheet that is already open can miss a change back to
/// Automatic with preferredColorScheme.
struct WindowAppearance: UIViewRepresentable {
    let appearance: Appearance
    let size: AppLook.Size
    final class Probe: UIView {
        var style = UIUserInterfaceStyle.unspecified
        var steps = 0
        override init(frame: CGRect) {
            super.init(frame: frame)
            NotificationCenter.default.addObserver(self, selector: #selector(sizeChanged), name: UIContentSizeCategory.didChangeNotification, object: nil)
        }
        required init?(coder: NSCoder) { fatalError("Not used in a storyboard") }
        @objc private func sizeChanged() { apply() }
        func apply() {
            guard let window else { return }
            if window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
            guard steps != 0 else {
                if window.traitOverrides.contains(UITraitPreferredContentSizeCategory.self) {
                    window.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
                }
                return
            }
            // The app’s own value is the phone’s setting, without this change.
            let phone = UIApplication.shared.preferredContentSizeCategory
            let sizes: [UIContentSizeCategory] = [.extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge,
                .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge, .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge]
            let index = (sizes.firstIndex(of: phone) ?? 3) + steps
            window.traitOverrides.preferredContentSizeCategory = sizes[min(sizes.count - 1, max(0, index))]
        }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }
    }
    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.isUserInteractionEnabled = false
        view.style = appearance.style
        view.steps = size.steps
        return view
    }
    func updateUIView(_ view: Probe, context: Context) {
        view.style = appearance.style
        view.steps = size.steps
        // Wait until SwiftUI has finished this update before changing the window.
        DispatchQueue.main.async { view.apply() }
    }
}

/// Gives the whole app the chosen lettering, text size, accent colour and light or dark.
struct Dressed<Content: View>: View {
    let appearance: Appearance
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .fontDesign(LookStore.shared.look.text.design)
            .tint(Petal.rose)
            .background(WindowAppearance(appearance: appearance, size: LookStore.shared.look.size))
    }
}

struct PetalButtonStyle: ButtonStyle {
    var secondary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).padding(.vertical, 16).frame(maxWidth: .infinity)
            .foregroundStyle(secondary ? Petal.rose : .white)
            .background(secondary ? Petal.blush : Petal.roseFill, in: RoundedRectangle(cornerRadius: 20))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension View {
    /// Gives form and list rows the app’s dark colour. Light mode keeps the system’s white rows.
    func petalRows() -> some View { modifier(PetalRows()) }
    func petalCard() -> some View {
        self.padding(18).background(Petal.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(Petal.blush.opacity(0.55), lineWidth: 1))
    }
}

private struct PetalRows: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View { content.listRowBackground(scheme == .dark ? Petal.surface : nil) }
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
            BalletHeading(title, 37).fixedSize(horizontal: false, vertical: true)
            Text(subtitle).font(.subheadline).foregroundStyle(Petal.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

