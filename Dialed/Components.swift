import SwiftUI
import Charts
import DialedCore

/// One day in a week strip. The fill is the 4-week percentage at the end of that day, on the colour
/// scale from 0% to 100%; a thin inner line says the habit was done.
struct DayCell: View {
    let state: DayState
    var corners = RectangleCornerRadii(topLeading: 2, bottomLeading: 2, bottomTrailing: 2, topTrailing: 2)
    var isSelected = false
    /// The day is still open and answering No would keep the streak.
    var restKeepsStreak = false

    var body: some View {
        let shape = UnevenRoundedRectangle(cornerRadii: corners)
        shape
            .fill(state.ratio.map(PaceScale.fill) ?? Theme.track)
            .overlay {
                if state.done {
                    shape.stroke(Color.white.opacity(0.9), lineWidth: 1.5).padding(2.75)
                }
            }
            .overlay {
                if state.inStreak, let ratio = state.ratio {
                    StreakDot(ratio: ratio)
                } else if restKeepsStreak {
                    RestDot()
                }
            }
            // Always there and only faded, so while a card slides into place the ring moves with
            // its cell instead of appearing at the cell's final place.
            .overlay {
                shape.stroke(Theme.ink, lineWidth: 2).padding(-3).opacity(isSelected ? 1 : 0)
            }
    }
}

/// Marks a day in a streak, drawn on the day's fill.
struct StreakDot: View {
    /// The day's 4-week percentage, which coloured the fill under the dot.
    let ratio: Double

    var body: some View {
        Circle()
            .fill(PaceScale.textOnFill(ratio))
            .frame(width: 5, height: 5)
    }
}

/// Marks an open day that could be a rest day without ending the streak.
struct RestDot: View {
    var body: some View {
        Circle()
            .fill(Theme.neutralSwatch)
            .frame(width: 5, height: 5)
    }
}

/// The length of the streak, in the colour of the pace of the last three times done.
struct StreakPill: View {
    let days: Int
    /// Nil until the habit was done twice, which shows as 100%.
    let recentRatio: Double?

    var body: some View {
        Text("\(days)")
            .font(.system(size: 14, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(PaceScale.textOnFill(recentRatio ?? 1))
            .padding(.horizontal, 9)
            .frame(minWidth: 24, minHeight: 24)
            .background(PaceScale.fill(recentRatio ?? 1), in: Capsule())
    }
}

/// Progress against the target, with a tick at the floor and a taller one at the target.
/// The track runs to 125% so there is room to show a surplus.
struct PaceBar: View {
    let ratio: Double
    /// The ratio that picks the colour. Nil before a habit's first answer, which draws the bar in a
    /// neutral grey.
    let colourRatio: Double?
    var floor: Double = 0.9
    /// Extra share to preview, drawn lighter. Used for "if you do it today".
    var preview: Double = 0

    private let scale = 1.25

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let filled = width * min(max(ratio, 0), scale) / scale
            let previewed = min(width - filled, width * max(preview, 0) / scale)
            let fill = colourRatio.map(PaceScale.fill) ?? Theme.neutralSwatch
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track).frame(height: 10)
                HStack(spacing: 0) {
                    Rectangle().fill(fill).frame(width: filled)
                    Rectangle().fill(fill.opacity(0.3)).frame(width: previewed)
                }
                .frame(width: width, height: 10, alignment: .leading)
                .clipShape(Capsule())
                Capsule().fill(Theme.tick).frame(width: 2, height: 14).offset(x: width * floor / scale - 1)
                Capsule().fill(Theme.ink).frame(width: 2, height: 18).offset(x: width / scale - 1)
            }
            .frame(height: 18)
        }
        .frame(height: 18)
        .accessibilityElement()
        .accessibilityLabel("\(Scoring.percent(ratio)) percent of target")
    }
}

/// The overall score as a dial on the dark card, to scale and in parts: 20 parts from 0% on the left to
/// 100% on the right, each in the colour of its own percentage, lit up to the score shown beside it.
struct ScoreGauge: View {
    /// The overall score shown beside it.
    let overall: Double

    private let parts = 20
    private let lineWidth: CGFloat = 6

    var body: some View {
        Canvas { context, size in
            let share = min(max(overall, 0), 1)
            let centre = CGPoint(x: size.width / 2, y: size.height - 4)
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
            context.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: centre.x - 4, y: centre.y - 4, width: 8, height: 8)), with: .color(.white))
        }
        .frame(width: 76, height: 44)
        .accessibilityHidden(true)
    }

    /// From the left end of the sweep, over the top, to the right end.
    private func angle(_ share: Double) -> Angle { .degrees(180 + 180 * share) }
}

/// The score at the end of each of the last weeks, with a dashed line at the target. Weeks before
/// the first answer have no score and stay empty.
struct TrendChart: View {
    let values: [Double?]
    /// A habit's line in stretches (`HabitTrend.stretches`), drawn in the colours of its percentage instead
    /// of `line`.
    var stretches: [TrendStretch]?
    /// Today, for the label under the chart's left end. The chart has one value a day up to today.
    let today: Int
    var line: Color = Theme.ink
    var target: Color = Theme.ink
    var dot: Color = Theme.blue
    var dotBorder: Color = .white
    var labels: Color = Theme.muted

    var body: some View {
        VStack(spacing: 8) {
            chart
            HStack {
                Text(values.count >= Scoring.trendDaysMax ? "12 weeks ago" : Day.dayAndMonth(today - values.count + 1))
                Spacer()
                Text("today")
            }
            .font(.system(size: 11))
            .foregroundStyle(labels)
        }
    }

    private var chart: some View {
        let known = values.compactMap { $0 }
        let low = min(known.min() ?? 1, 0.7) - 0.05
        let high = max(known.max() ?? 1, 1.0) + 0.1
        return Chart {
            RuleMark(y: .value("Target", 1.0))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
                .foregroundStyle(target)
            if let stretches {
                // Each stretch, a day or less, a line of its own in the colour of its percentage.
                ForEach(Array(stretches.enumerated()), id: \.offset) { index, piece in
                    LineMark(x: .value("Day", piece.fromPosition), y: .value("Score", piece.fromRatio), series: .value("Piece", index))
                        .lineStyle(lineStyle)
                        .foregroundStyle(PaceScale.fill((piece.fromRatio + piece.toRatio) / 2))
                    LineMark(x: .value("Day", piece.toPosition), y: .value("Score", piece.toRatio), series: .value("Piece", index))
                        .lineStyle(lineStyle)
                        .foregroundStyle(PaceScale.fill((piece.fromRatio + piece.toRatio) / 2))
                }
            } else {
                ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                    if let value {
                        LineMark(x: .value("Day", Double(index)), y: .value("Score", value))
                            .lineStyle(lineStyle)
                            .foregroundStyle(line)
                    }
                }
            }
            if let index = values.lastIndex(where: { $0 != nil }), let last = values[index] {
                PointMark(x: .value("Day", Double(index)), y: .value("Score", last))
                    .symbolSize(110)
                    .foregroundStyle(dotBorder)
                PointMark(x: .value("Day", Double(index)), y: .value("Score", last))
                    .symbolSize(50)
                    .foregroundStyle(dot)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartYScale(domain: low...high)
        .chartXScale(domain: -0.3...(Double(max(values.count, 2)) - 0.7))
        .frame(height: 72)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private var lineStyle: StrokeStyle {
        StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
    }

    private var accessibilityText: String {
        let known = values.compactMap { $0 }
        guard let first = known.first, let last = known.last else { return "No history yet" }
        return "Score over the last \(known.count) days, from \(Scoring.percent(first)) percent to \(Scoring.percent(last)) percent"
    }
}

/// The colour key under a week strip or grid: the scale from 0% to 100%, and what the border means.
struct Legend: View {
    var doneLabel = "border = done"

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                Text("0%")
                LinearGradient(colors: stride(from: 0.0, through: 1.0, by: 0.05).map(PaceScale.fill), startPoint: .leading, endPoint: .trailing)
                    .frame(width: 72, height: 10)
                    .clipShape(Capsule())
                Text("100%")
            }
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Theme.neutralSwatch)
                    .overlay { RoundedRectangle(cornerRadius: 1.5).stroke(.white, lineWidth: 1.5).padding(2.5) }
                    .frame(width: 12, height: 12)
                Text(doneLabel)
            }
            HStack(spacing: 5) {
                Circle()
                    .fill(Theme.neutralSwatch)
                    .frame(width: 5, height: 5)
                Text("streak")
            }
        }
        .font(.system(size: 12))
        .lineLimit(1)
        .foregroundStyle(Theme.muted)
        .accessibilityElement(children: .combine)
    }

}

extension View {
    /// The white rounded card most content sits on.
    func card(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
    }
}
