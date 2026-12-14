import SwiftUI
import DialedCore

/// The overall score as a dial on the dark card and the Home Screen widget, to scale and in parts: 20 parts
/// from 0% on the left to 100% on the right, each in the colour of its own percentage, lit up to the score
/// shown beside it.
struct ScoreGauge: View {
    /// The overall score shown beside it.
    let overall: Double
    /// The Today card's size. The widget shows it larger, with everything in proportion.
    var width: CGFloat = 76

    private let parts = 20
    private var scale: CGFloat { width / 76 }
    private var lineWidth: CGFloat { 6 * scale }

    var body: some View {
        Canvas { context, size in
            let share = min(max(overall, 0), 1)
            let hub = 4 * scale
            let centre = CGPoint(x: size.width / 2, y: size.height - hub)
            let radius = min(size.width / 2, centre.y) - lineWidth / 2
            // A small gap between parts, as an angle.
            let gap = 0.012
            for part in 0..<parts {
                let from = Double(part) / Double(parts), to = Double(part + 1) / Double(parts)
                let middle = (from + to) / 2
                var arc = Path()
                arc.addArc(center: centre, radius: radius, startAngle: angle(from + gap), endAngle: angle(to - gap), clockwise: false)
                let lit = middle <= share || (part == 0 && share > 0)
                context.stroke(arc, with: .color(PaceScale.onDark(middle).opacity(lit ? 1 : 0.22)), lineWidth: lineWidth)
            }
            let needle = angle(share).radians
            let length = radius - lineWidth
            var line = Path()
            line.move(to: centre)
            line.addLine(to: CGPoint(x: centre.x + cos(needle) * length, y: centre.y + sin(needle) * length))
            context.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 2.5 * scale, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: centre.x - hub, y: centre.y - hub, width: hub * 2, height: hub * 2)), with: .color(.white))
        }
        .frame(width: width, height: 44 * scale)
        .accessibilityHidden(true)
    }

    /// From the left end of the sweep, over the top, to the right end.
    private func angle(_ share: Double) -> Angle { .degrees(180 + 180 * share) }
}

/// The change in points from 7 days ago, beside the score: green and up, or red and down. Nothing when
/// it is unchanged.
struct ScoreChange: View {
    let change: Int

    var body: some View {
        if change != 0 {
            HStack(spacing: 2) {
                Image(systemName: change > 0 ? "arrow.up" : "arrow.down")
                    .font(.system(size: 11, weight: .bold))
                Text("\(abs(change))")
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(change > 0 ? Theme.greenOnDark : Theme.redOnDark)
        }
    }
}

extension TodayScore {
    /// "Overall score 87 percent, Dialed in, up 3 from 7 days ago", for VoiceOver.
    func spoken(word: String) -> String {
        "Overall score \(Scoring.percent(overall)) percent, \(word)"
            + (change == 0 ? "" : ", \(change > 0 ? "up" : "down") \(abs(change)) from 7 days ago")
    }
}
