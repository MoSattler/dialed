import SwiftUI
import DialedCore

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
/// locked in, dialed in, drifting.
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

/// The colour of a percentage, from 0% to 100%: maroon, red, vermilion, orange, amber, yellow, lime, green,
/// teal, sky and blue at 100% and above. Each colour sits as far along as it looks different from the one
/// before, measured in Oklab, so every 5% is the same visible step anywhere on the scale. Every screen
/// colours a number with it. The tier words stay with their thresholds.
enum PaceScale {
    private static let colours: [UInt32] = [
        0x7A1A12, 0xB4311A, 0xD6501E, 0xE0701A, 0xE8A317, 0xE8C51A, 0x9BB52E, 0x3FA34D, 0x1A9C8C, 0x2B8BD6, 0x1F4FD1,
    ]

    /// Each colour with its place on the scale, by distance travelled through Oklab.
    private static let stops: [(at: Double, lab: Lab)] = {
        let labs = colours.map(oklab(hex:))
        var travelled = [0.0]
        for (previous, next) in zip(labs, labs.dropFirst()) {
            travelled.append(travelled.last! + ((next.l - previous.l) * (next.l - previous.l) + (next.a - previous.a) * (next.a - previous.a) + (next.b - previous.b) * (next.b - previous.b)).squareRoot())
        }
        return zip(travelled, labs).map { ($0 / travelled.last!, $1) }
    }()

    private static let lightest = stops.map(\.lab.l).max()!
    private static let darkest = stops.map(\.lab.l).min()!

    /// Fill colour, for day cells, bars and lines.
    static func fill(_ ratio: Double) -> Color { color(oklab(ratio)) }

    /// For text on a white card: the scale's lightness squeezed into a readable range, so neighbouring
    /// percentages still differ.
    static func text(_ ratio: Double) -> Color { color(oklab(ratio), lightness: 0.36...0.52) }

    /// For the dark cards: the scale's lightness squeezed into a light range.
    static func onDark(_ ratio: Double) -> Color { color(oklab(ratio), lightness: 0.74...0.9) }

    /// For a number written on the fill: white on the darker colours, ink on the lighter ones.
    static func textOnFill(_ ratio: Double) -> Color {
        oklab(ratio).l < 0.6 ? .white : Theme.ink
    }

    private struct Lab { var l: Double; var a: Double; var b: Double }

    private static func oklab(_ ratio: Double) -> Lab {
        let p = min(max(ratio, 0), 1)
        guard let upper = stops.firstIndex(where: { $0.at >= p }), upper > 0 else { return stops[0].lab }
        let (from, to) = (stops[upper - 1], stops[upper])
        let t = (p - from.at) / (to.at - from.at)
        let (a, b) = (from.lab, to.lab)
        return Lab(l: a.l + (b.l - a.l) * t, a: a.a + (b.a - a.a) * t, b: a.b + (b.b - a.b) * t)
    }

    /// The colour with its lightness moved from the scale's range into `lightness`, keeping its order.
    private static func color(_ lab: Lab, lightness: ClosedRange<Double>) -> Color {
        let share = (lab.l - darkest) / (lightest - darkest)
        return color(Lab(l: lightness.lowerBound + share * (lightness.upperBound - lightness.lowerBound), a: lab.a, b: lab.b))
    }

    private static func oklab(hex: UInt32) -> Lab {
        func linear(_ c: UInt32) -> Double {
            let v = Double(c) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        let r = linear((hex >> 16) & 0xFF), g = linear((hex >> 8) & 0xFF), b = linear(hex & 0xFF)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return Lab(
            l: 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            a: 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            b: 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        )
    }

    private static func color(_ lab: Lab) -> Color {
        let l = pow(lab.l + 0.3963377774 * lab.a + 0.2158037573 * lab.b, 3)
        let m = pow(lab.l - 0.1055613458 * lab.a - 0.0638541728 * lab.b, 3)
        let s = pow(lab.l - 0.0894841775 * lab.a - 1.2914855480 * lab.b, 3)
        func gamma(_ v: Double) -> Double {
            let c = min(max(v, 0), 1)
            return c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055
        }
        return Color(
            red: gamma(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
            green: gamma(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
            blue: gamma(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
        )
    }
}

extension Tier {
    /// What the tier is called on every screen, for a habit and for the overall score.
    var title: String {
        switch self {
        case .onPace: return "Locked in"
        case .okay: return "Dialed in"
        case .below: return "Drifting"
        }
    }

    /// What it is called in the first 4 weeks, judged on the days so far: how the start is going, in
    /// words someone new understands.
    var soFarTitle: String {
        switch self {
        case .onPace: return "Great start"
        case .okay: return "Good start"
        case .below: return "Slow start"
        }
    }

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

    /// Colour on the dark cards.
    var colorOnDark: Color {
        switch self {
        case .onPace: return Theme.blueOnDark
        case .okay: return Theme.greenOnDark
        case .below: return Theme.orangeOnDark
        }
    }
}

extension Verdict {
    /// The overall score is shown in the habits' words and colours, though its Dialed in starts lower,
    /// at `ScoringRules.onTrackFrom`.
    var tier: Tier {
        switch self {
        case .spectacular: return .onPace
        case .onTrack: return .okay
        case .needsToImprove: return .below
        }
    }

    var title: String { tier.title }
    var soFarTitle: String { tier.soFarTitle }
    var colorOnDark: Color { tier.colorOnDark }
}
