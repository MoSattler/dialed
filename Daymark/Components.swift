import SwiftUI
import Charts
import DaymarkCore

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
            .overlay {
                if isSelected {
                    shape.stroke(Theme.ink, lineWidth: 2).padding(-3)
                }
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

/// The score at the end of each of the last weeks, with a dashed line at the target. Weeks before
/// the first answer have no score and stay empty.
struct TrendChart: View {
    let values: [Double?]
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
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                if let value {
                    LineMark(x: .value("Week", index), y: .value("Score", value))
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(line)
                }
            }
            if let index = values.lastIndex(where: { $0 != nil }), let last = values[index] {
                PointMark(x: .value("Week", index), y: .value("Score", last))
                    .symbolSize(110)
                    .foregroundStyle(dotBorder)
                PointMark(x: .value("Week", index), y: .value("Score", last))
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

    private var accessibilityText: String {
        let known = values.compactMap { $0 }
        guard let first = known.first, let last = known.last else { return "No history yet" }
        return "Score over the last \(known.count) weeks, from \(Scoring.percent(first)) percent to \(Scoring.percent(last)) percent"
    }
}

/// The colour key under a week strip or grid.
struct Legend: View {
    var doneLabel = "border = done"

    var body: some View {
        HStack(spacing: 10) {
            swatch(Theme.blue, "on pace")
            swatch(Theme.green, "okay")
            swatch(Theme.orange, "below")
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

    private func swatch(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(label)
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
