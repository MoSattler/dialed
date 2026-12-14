import SwiftUI
import WidgetKit
import DialedCore

/// The overall score on the Home Screen, as on Today's dark card: the gauge, the percentage, its change
/// in a week and its verdict. Tapping it opens the app.
@main
struct ScoreWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetData.kind, provider: ScoreProvider()) { entry in
            ScoreWidgetView(score: entry.score)
                .containerBackground(Theme.ink, for: .widget)
        }
        .configurationDisplayName("Score")
        .description("All habits, last 4 weeks.")
        .supportedFamilies([.systemSmall])
    }
}

struct ScoreEntry: TimelineEntry {
    let date: Date
    /// Nil until a habit has an answer.
    let score: TodayScore?
}

/// Today's score, then the score at each of the next 7 midnights if nothing more is answered, so the
/// widget moves on with the day while the app is closed. Every change in the app replaces the timeline.
struct ScoreProvider: TimelineProvider {
    private let scoring = Scoring()

    func placeholder(in context: Context) -> ScoreEntry {
        ScoreEntry(date: .now, score: TodayScore(overall: 0.87, change: 3))
    }

    /// The widget gallery shows the example score until there are answers.
    func getSnapshot(in context: Context, completion: @escaping (ScoreEntry) -> Void) {
        let entry = entry(at: .now, histories: WidgetData.load())
        completion(context.isPreview && entry.score == nil ? placeholder(in: context) : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScoreEntry>) -> Void) {
        let histories = WidgetData.load()
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: .now)
        let midnights = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: midnight) }
        let entries = ([.now] + midnights).map { entry(at: $0, histories: histories) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(at date: Date, histories: [HabitHistory]) -> ScoreEntry {
        ScoreEntry(date: date, score: scoring.todayScore(histories, today: Day.number(for: date)))
    }
}

struct ScoreWidgetView: View {
    let score: TodayScore?

    private let scoring = Scoring()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScoreGauge(overall: score?.overall ?? 0, width: 112)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 8)
            if let score {
                let word = scoring.verdict(score.overall).title
                Group {
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("\(Scoring.percent(score.overall))%")
                            .font(Theme.title(34))
                        ScoreChange(change: score.change)
                    }
                    Text(word)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(PaceScale.onDark(score.overall))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(score.spoken(word: word))
            } else {
                Text("No answers yet")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.mutedOnDark)
            }
        }
    }
}

#Preview(as: .systemSmall) {
    ScoreWidget()
} timeline: {
    ScoreEntry(date: .now, score: TodayScore(overall: 0.87, change: 3))
    ScoreEntry(date: .now, score: TodayScore(overall: 0.42, change: -6))
    ScoreEntry(date: .now, score: TodayScore(overall: 1, change: 0))
    ScoreEntry(date: .now, score: nil)
}
