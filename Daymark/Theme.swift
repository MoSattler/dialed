import SwiftUI
import DaymarkCore

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Colours from the design canvas. Blue, green and orange mean the same on every screen:
/// on pace, okay, below.
enum Theme {
    static let ground = Color(hex: 0xF2F4F7)
    static let card = Color.white
    static let ink = Color(hex: 0x0E1A2B)
    static let muted = Color(hex: 0x56627A)
    static let body = Color(hex: 0x3B475C)
    static let line = Color(hex: 0xD9DEE7)
    static let track = Color(hex: 0xE4E8EF)
    static let tick = Color(hex: 0x8C97AA)
    static let neutralSwatch = Color(hex: 0x9AA4B5)
    static let mutedOnDark = Color(hex: 0xAAB6CC)

    static let blue = Color(hex: 0x1F4FD1)
    static let green = Color(hex: 0x1A9C8C)
    static let orange = Color(hex: 0xE0701A)

    static let greenText = Color(hex: 0x0F6B60)
    static let orangeText = Color(hex: 0xA3470A)

    // Lighter shades for the dark cards.
    static let blueOnDark = Color(hex: 0x7FA2FF)
    static let greenOnDark = Color(hex: 0x7ADCC0)
    static let orangeOnDark = Color(hex: 0xF5A25D)

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .default)
    }
}

extension Tier {
    /// Fill colour on a white card.
    var fill: Color {
        switch self {
        case .onPace: return Theme.blue
        case .okay: return Theme.green
        case .below: return Theme.orange
        }
    }

    /// Text colour on a white card.
    var text: Color {
        switch self {
        case .onPace: return Theme.blue
        case .okay: return Theme.greenText
        case .below: return Theme.orangeText
        }
    }

    /// Text colour for a number sitting on this tier's fill.
    var textOnFill: Color {
        self == .onPace ? .white : Theme.ink
    }

    var spoken: String {
        switch self {
        case .onPace: return "on pace"
        case .okay: return "okay"
        case .below: return "below the floor"
        }
    }
}

extension Verdict {
    var title: String {
        switch self {
        case .spectacular: return "Spectacular"
        case .onTrack: return "On track"
        case .needsToImprove: return "Needs to improve"
        }
    }

    var colorOnDark: Color {
        switch self {
        case .spectacular: return Theme.blueOnDark
        case .onTrack: return Theme.greenOnDark
        case .needsToImprove: return Theme.orangeOnDark
        }
    }
}
