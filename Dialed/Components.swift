import SwiftUI
import Charts
import DialedCore

/// One day in a week strip. The fill says where the habit stood at the end of that day, on the colour
/// scale from 0% to 100%; a thin inner line says the habit was done.
struct DayCell: View {
    let state: DayState
    var corners = RectangleCornerRadii(topLeading: 2, bottomLeading: 2, bottomTrailing: 2, topTrailing: 2)
    var isSelected = false

    var body: some View {
        let shape = UnevenRoundedRectangle(cornerRadii: corners)
        shape
            .fill(state.pace.map(PaceScale.fill) ?? Theme.track)
            .overlay {
                if state.done {
                    shape.stroke(Color.white.opacity(0.9), lineWidth: 1.5).padding(2.75)
                }
            }
            // Always there and only faded, so while a card slides into place the ring moves with
            // its cell instead of appearing at the cell's final place.
            .overlay {
                shape.stroke(Theme.ink, lineWidth: 2).padding(-3).opacity(isSelected ? 1 : 0)
            }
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
/// 100% on the right, each in the colour of its own percentage, lit up to the score. While every habit is
/// still dialing in, it shows how they are doing so far, their pace, capped at 100%.
struct ScoreGauge: View {
    /// The overall score, or while every habit is still dialing in, how they are doing so far.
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
    /// A habit's line in stretches (`HabitTrend.stretches`), drawn in the colours of its pace instead of
    /// `line`.
    var stretches: [TrendStretch]?
    /// What one value stands for, for VoiceOver.
    var unit = "weeks"
    var line: Color = Theme.ink
    var target: Color = Theme.ink
    var dot: Color = Theme.blue
    var dotBorder: Color = .white

    var body: some View {
        let known = values.compactMap { $0 }
        let low = min(known.min() ?? 1, 0.7) - 0.05
        let high = max(known.max() ?? 1, 1.0) + 0.1
        Chart {
            RuleMark(y: .value("Target", 1.0))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
                .foregroundStyle(target)
            if let stretches {
                // Each stretch in short pieces, each a line of its own in the colour of its pace.
                ForEach(Array(pieces(of: stretches).enumerated()), id: \.offset) { index, piece in
                    LineMark(x: .value("Week", piece.fromPosition), y: .value("Score", piece.fromRatio), series: .value("Piece", index))
                        .lineStyle(lineStyle)
                        .foregroundStyle(PaceScale.fill((piece.fromPace + piece.toPace) / 2))
                    LineMark(x: .value("Week", piece.toPosition), y: .value("Score", piece.toRatio), series: .value("Piece", index))
                        .lineStyle(lineStyle)
                        .foregroundStyle(PaceScale.fill((piece.fromPace + piece.toPace) / 2))
                }
            } else {
                ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                    if let value {
                        LineMark(x: .value("Week", Double(index)), y: .value("Score", value))
                            .lineStyle(lineStyle)
                            .foregroundStyle(line)
                    }
                }
            }
            if let index = values.lastIndex(where: { $0 != nil }), let last = values[index] {
                PointMark(x: .value("Week", Double(index)), y: .value("Score", last))
                    .symbolSize(110)
                    .foregroundStyle(dotBorder)
                PointMark(x: .value("Week", Double(index)), y: .value("Score", last))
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

    /// Each stretch cut in four, so the colour changes along the line rather than once per step.
    private func pieces(of stretches: [TrendStretch]) -> [TrendStretch] {
        stretches.flatMap { stretch in
            (0..<4).map { part in
                func along(_ from: Double, _ to: Double, _ t: Double) -> Double { from + (to - from) * t }
                let start = Double(part) / 4, end = Double(part + 1) / 4
                return TrendStretch(
                    fromPosition: along(stretch.fromPosition, stretch.toPosition, start),
                    fromRatio: along(stretch.fromRatio, stretch.toRatio, start),
                    toPosition: along(stretch.fromPosition, stretch.toPosition, end),
                    toRatio: along(stretch.fromRatio, stretch.toRatio, end),
                    tier: stretch.tier,
                    fromPace: along(stretch.fromPace, stretch.toPace, start),
                    toPace: along(stretch.fromPace, stretch.toPace, end)
                )
            }
        }
    }

    private var accessibilityText: String {
        let known = values.compactMap { $0 }
        guard let first = known.first, let last = known.last else { return "No history yet" }
        return "Score over the last \(known.count) \(unit), from \(Scoring.percent(first)) percent to \(Scoring.percent(last)) percent"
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
                    .frame(width: 96, height: 10)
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
        }
        .font(.system(size: 12))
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
