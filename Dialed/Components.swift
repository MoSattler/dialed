import SwiftUI
import Charts
import DialedCore

/// One day in a week strip. The fill says where the 4-week average stood that day;
/// a thin inner line says the habit was done.
struct DayCell: View {
    let state: DayState
    var corners = RectangleCornerRadii(topLeading: 2, bottomLeading: 2, bottomTrailing: 2, topTrailing: 2)
    var isSelected = false

    var body: some View {
        let shape = UnevenRoundedRectangle(cornerRadii: corners)
        shape
            .fill(state.tier?.fill ?? Theme.track)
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
    /// Nil before a habit's first answer, which draws the bar in a neutral grey.
    let tier: Tier?
    var floor: Double = 0.9
    /// Extra share to preview, drawn lighter. Used for "if you do it today".
    var preview: Double = 0

    private let scale = 1.25

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let filled = width * min(max(ratio, 0), scale) / scale
            let previewed = min(width - filled, width * max(preview, 0) / scale)
            let fill = tier?.fill ?? Theme.neutralSwatch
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

/// The overall score as a dial on the dark card, to scale: the sweep runs from 0% on the left to 100% on
/// the right, filled up to the score in its verdict's colour, with a tick where Dialed in starts. While every
/// habit is still dialing in, it shows how they are doing so far, their pace, capped at 100%.
struct ScoreGauge: View {
    /// The overall score, or while every habit is still dialing in, how they are doing so far.
    let overall: Double

    private let scoring = Scoring()
    private let lineWidth: CGFloat = 6

    var body: some View {
        Canvas { context, size in
            let verdict = scoring.verdict(overall)
            let share = min(max(overall, 0), 1)
            let centre = CGPoint(x: size.width / 2, y: size.height - 4)
            let radius = min(size.width / 2, centre.y) - lineWidth / 2
            func arc(to end: Double) -> Path {
                var path = Path()
                path.addArc(center: centre, radius: radius, startAngle: angle(0), endAngle: angle(end), clockwise: false)
                return path
            }
            let stroke = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            context.stroke(arc(to: 1), with: .color(Theme.mutedOnDark.opacity(0.25)), style: stroke)
            if share > 0 {
                context.stroke(arc(to: share), with: .color(verdict.colorOnDark), style: stroke)
            }
            // Where Dialed in starts, across the arc.
            let tick = angle(scoring.rules.onTrackFrom).radians
            var mark = Path()
            mark.move(to: CGPoint(x: centre.x + cos(tick) * (radius - lineWidth), y: centre.y + sin(tick) * (radius - lineWidth)))
            mark.addLine(to: CGPoint(x: centre.x + cos(tick) * (radius + lineWidth), y: centre.y + sin(tick) * (radius + lineWidth)))
            context.stroke(mark, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 2))
            context.stroke(mark, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 1))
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
    /// A habit's line cut by tier (`HabitTrend.stretches`), drawn in the tiers' colours instead of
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
                // Each stretch is a line of its own, so it can have its own colour.
                ForEach(Array(stretches.enumerated()), id: \.offset) { index, stretch in
                    LineMark(x: .value("Week", stretch.fromPosition), y: .value("Score", stretch.fromRatio), series: .value("Stretch", index))
                        .lineStyle(lineStyle)
                        .foregroundStyle(stretch.tier.fill)
                    LineMark(x: .value("Week", stretch.toPosition), y: .value("Score", stretch.toRatio), series: .value("Stretch", index))
                        .lineStyle(lineStyle)
                        .foregroundStyle(stretch.tier.fill)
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

    private var accessibilityText: String {
        let known = values.compactMap { $0 }
        guard let first = known.first, let last = known.last else { return "No history yet" }
        return "Score over the last \(known.count) \(unit), from \(Scoring.percent(first)) percent to \(Scoring.percent(last)) percent"
    }
}

/// The colour key under a week strip or grid.
struct Legend: View {
    var doneLabel = "border = done"

    var body: some View {
        HStack(spacing: 10) {
            swatch(.onPace)
            swatch(.okay)
            swatch(.below)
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

    private func swatch(_ tier: Tier) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(tier.fill).frame(width: 12, height: 12)
            Text(tier.title.lowercased())
        }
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
