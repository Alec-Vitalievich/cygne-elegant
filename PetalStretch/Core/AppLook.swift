import Foundation

/// The colour, lettering and text size chosen in Settings. It stays on this device.
struct AppLook: Codable, Equatable {
    enum Theme: String, Codable, CaseIterable {
        case original = "Rose", lavender = "Lavender", sky = "Sky", sage = "Sage", honey = "Honey", cocoa = "Cocoa", mist = "Mist"
        case custom = "My colour"
        /// The rose look uses the app’s own colours as they are.
        var seed: Int? {
            switch self {
            case .original, .custom: return nil
            case .lavender: return 0x8E78C8
            case .sky: return 0x5B93C7
            case .sage: return 0x6E9E7A
            case .honey: return 0xD6A03C
            case .cocoa: return 0xA1765A
            case .mist: return 0x8B8F98
            }
        }
    }
    enum Lettering: String, Codable, CaseIterable {
        case original = "Original", rounded = "Rounded", plain = "Plain", book = "Book"
    }
    enum Headings: String, Codable, CaseIterable { case original, matching }
    enum Size: String, Codable, CaseIterable {
        case small = "Small", standard = "Standard", large = "Large", largest = "Largest"
        /// For text drawn at a fixed size.
        var factor: Double {
            switch self {
            case .small: return 0.9
            case .standard: return 1
            case .large: return 1.1
            case .largest: return 1.2
            }
        }
        /// How far to move from the phone’s own text size.
        var steps: Int { Size.allCases.firstIndex(of: self)! - 1 }
    }
    var theme = Theme.original
    var custom: Int?
    var text = Lettering.original
    var headings = Headings.original
    var size = Size.standard

    init() {}
    /// A choice this version doesn’t know falls back to the original one.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        theme = (try? box.decode(Theme.self, forKey: .theme)) ?? .original
        custom = (try? box.decode(Int.self, forKey: .custom)).flatMap { (0...0xFFFFFF).contains($0) ? $0 : nil }
        text = (try? box.decode(Lettering.self, forKey: .text)) ?? .original
        headings = (try? box.decode(Headings.self, forKey: .headings)) ?? .original
        size = (try? box.decode(Size.self, forKey: .size)) ?? .standard
    }

    /// Moves one of the app’s own colours to the chosen one. Its brightness stays the same, so words
    /// are as easy to read as before.
    func tint(_ hex: Int) -> Int {
        guard let seed = theme == .custom ? custom : theme.seed else { return hex }
        let old = Shade(hex), chosen = Shade(seed)
        var hue = chosen.hue, strength = min(1, chosen.saturation / 0.45)
        if (75...285).contains(old.hue) && old.saturation > 0.05 {
            // Greens mean something else, such as a break. They only move when they would match the chosen colour.
            guard chosen.saturation > 0.1 && abs(chosen.hue - old.hue) < 45 else { return hex }
            hue = 345
            strength = 1
        }
        let saturation = old.saturation * strength
        var low = 0.0, high = 1.0
        for _ in 0..<18 {
            let middle = (low + high) / 2
            if Shade(hue: hue, saturation: saturation, lightness: middle).luminance < old.luminance { low = middle } else { high = middle }
        }
        return Shade(hue: hue, saturation: saturation, lightness: (low + high) / 2).hex
    }
}

struct Shade {
    var red: Double, green: Double, blue: Double
    init(_ hex: Int) {
        red = Double(hex >> 16 & 255) / 255
        green = Double(hex >> 8 & 255) / 255
        blue = Double(hex & 255) / 255
    }
    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }
    init(hue: Double, saturation: Double, lightness: Double) {
        func channel(_ n: Double) -> Double {
            let k = (n + hue / 30).truncatingRemainder(dividingBy: 12)
            return lightness - saturation * min(lightness, 1 - lightness) * max(-1, min(k - 3, 9 - k, 1))
        }
        self.init(red: channel(0), green: channel(8), blue: channel(4))
    }
    var hex: Int {
        [red, green, blue].reduce(0) { $0 << 8 | Int((min(1, max(0, $1)) * 255).rounded()) }
    }
    private var range: Double { max(red, green, blue) - min(red, green, blue) }
    /// In degrees.
    var hue: Double {
        guard range > 0.001 else { return 0 }
        let high = max(red, green, blue)
        let sixth = high == red ? (green - blue) / range + 6 : high == green ? (blue - red) / range + 2 : (red - green) / range + 4
        return sixth.truncatingRemainder(dividingBy: 6) * 60
    }
    var saturation: Double {
        guard range > 0.001 else { return 0 }
        return min(1, range / max(0.001, 1 - abs(max(red, green, blue) + min(red, green, blue) - 1)))
    }
    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
    func contrast(_ other: Shade) -> Double {
        (max(luminance, other.luminance) + 0.05) / (min(luminance, other.luminance) + 0.05)
    }
}
