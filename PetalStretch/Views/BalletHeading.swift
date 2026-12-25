import SwiftUI
import CoreText
import UIKit

/// A heading in Ballet, or in the same lettering as the text.
@MainActor
struct BalletHeading: View {
    let title: String
    let pointSize: CGFloat
    let centered: Bool
    let singleLine: Bool
    @Environment(\.colorScheme) private var scheme

    init(_ title: String, _ size: CGFloat, centered: Bool = false, singleLine: Bool = false) {
        self.title = title
        self.pointSize = size
        self.centered = centered
        self.singleLine = singleLine
    }

    var body: some View {
        let look = LookStore.shared.look
        let ink = UIColor(Petal.ink).resolvedColor(with: UITraitCollection(userInterfaceStyle: scheme == .dark ? .dark : .light))
        BalletInk(title: title, pointSize: pointSize, centered: centered, singleLine: singleLine,
                  lettering: look.headings == .original ? nil : look.text, colour: ink)
    }
}

/// Ballet's first and last swashes extend beyond the typographic advance.
/// Reserve the full ink rectangle on every line, including accents and descenders.
@MainActor
private struct BalletInk: UIViewRepresentable {
    let title: String
    let pointSize: CGFloat
    let centered: Bool
    let singleLine: Bool
    /// Nothing for Ballet.
    let lettering: AppLook.Lettering?
    let colour: UIColor
    @Environment(\.dynamicTypeSize) private var typeSize

    func makeUIView(context: Context) -> BalletInkView {
        let view = BalletInkView()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.contentMode = .redraw
        view.isAccessibilityElement = true
        view.accessibilityTraits = [.staticText, .header]
        return view
    }

    func updateUIView(_ view: BalletInkView, context: Context) {
        let scale: CGFloat = typeSize.isAccessibilitySize ? 1.25 : min(1.2, UIFontMetrics(forTextStyle: .title2).scaledValue(for: 1, compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize))))
        view.configure(title, size: pointSize * scale, centered: centered, singleLine: singleLine, lettering: lettering, colour: colour)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: BalletInkView, context: Context) -> CGSize? {
        uiView.measure(proposal.width)
    }
}

@MainActor
final class BalletInkView: UIView {
    private struct Ink {
        let line: CTLine
        let rect: CGRect
    }
    private var title = ""
    private var size: CGFloat = 40
    private var centered = false
    private var singleLine = false
    private var lettering: AppLook.Lettering?
    private var colour = UIColor.black
    private let inset: CGFloat = 3
    private let gap: CGFloat = 5
    private var layouts: [CGFloat: [Ink]] = [:]

    func configure(_ title: String, size: CGFloat, centered: Bool, singleLine: Bool, lettering: AppLook.Lettering?, colour: UIColor) {
        guard self.title != title || self.size != size || self.centered != centered || self.singleLine != singleLine || self.lettering != lettering || self.colour != colour else { return }
        self.title = title
        self.size = size
        self.centered = centered
        self.singleLine = singleLine
        self.lettering = lettering
        self.colour = colour
        accessibilityLabel = title
        layouts.removeAll()
        invalidateIntrinsicContentSize()
        setNeedsDisplay()
    }

    /// Ballet is small for its size, so the other fonts step down to match.
    private static func matching(_ lettering: AppLook.Lettering, _ pt: CGFloat) -> UIFont {
        let system = UIFont.systemFont(ofSize: pt * 0.66, weight: .semibold)
        let design: UIFontDescriptor.SystemDesign = lettering == .rounded ? .rounded : lettering == .book ? .serif : .default
        return system.fontDescriptor.withDesign(design).map { UIFont(descriptor: $0, size: 0) } ?? system
    }

    private func ink(_ string: String, _ pt: CGFloat) -> Ink {
        let font = lettering.map { Self.matching($0, pt) } ?? UIFont(name: "Ballet48pt-Regular", size: pt) ?? UIFont.systemFont(ofSize: pt)
        let text = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: colour])
        let line = CTLineCreateWithAttributedString(text as CFAttributedString)
        let outline = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds])
        let rect = outline.isEmpty || outline.isNull ? CTLineGetBoundsWithOptions(line, []) : outline
        return Ink(line: line, rect: rect.integral)
    }

    private func lines(_ width: CGFloat) -> [Ink] {
        guard !title.isEmpty else { return [] }
        let limit = max(1, floor(width - inset * 2))
        if let cached = layouts[limit] { return cached }
        var result: [Ink] = []
        let whole = ink(title, size)
        if whole.rect.width <= limit {
            result = [whole]
        } else if singleLine {
            var points = size
            var fitted = whole
            while fitted.rect.width > limit && points > 8 {
                points = max(8, points * limit / fitted.rect.width * 0.985)
                fitted = ink(title, points)
            }
            result = [fitted]
        } else {
            var buffer = ""
            for word in title.split(whereSeparator: { $0.isWhitespace }) {
                let candidate = buffer.isEmpty ? String(word) : buffer + " " + String(word)
                if ink(candidate, size).rect.width <= limit { buffer = candidate; continue }
                if !buffer.isEmpty { result.append(ink(buffer, size)) }
                buffer = ""
                for ch in word {
                    let part = buffer + String(ch)
                    if !buffer.isEmpty && ink(part, size).rect.width > limit {
                        result.append(ink(buffer, size))
                        buffer = String(ch)
                    } else { buffer = part }
                }
            }
            if !buffer.isEmpty { result.append(ink(buffer, size)) }
        }
        if layouts.count > 8 { layouts.removeAll() }
        layouts[limit] = result
        return result
    }

    func measure(_ proposed: CGFloat?) -> CGSize {
        let width = min(100_000, max(1, proposed ?? 100_000))
        let rows = lines(width)
        let usedWidth = (rows.map { $0.rect.width }.max() ?? 0) + inset * 2
        let height = rows.reduce(CGFloat.zero) { $0 + $1.rect.height } + CGFloat(max(0, rows.count - 1)) * gap
        // Retain the proposed width for wrapped rows so kerning and word breaks stay identical.
        return CGSize(width: rows.count > 1 ? width : min(width, ceil(usedWidth)), height: ceil(height + inset * 2))
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.textMatrix = .identity
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: 1, y: -1)
        var top = bounds.height - inset
        for row in lines(bounds.width) {
            let left = centered ? (bounds.width - row.rect.width) / 2 : inset
            ctx.textPosition = CGPoint(x: left - row.rect.minX, y: top - row.rect.maxY)
            CTLineDraw(row.line, ctx)
            top -= row.rect.height + gap
        }
    }
}
