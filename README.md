# Daymark

A habit tracker for iPhone that judges a habit by its pace over the last 4 weeks, not by daily streaks or calendar weeks. Miss a day while on pace and nothing breaks.

## Run it

Open `Daymark.xcodeproj` in Xcode and run the `Daymark` scheme, or from the command line:

```bash
xcodebuild -project Daymark.xcodeproj -scheme Daymark -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath build build
```

To see every colour and chain state without weeks of answers, launch with the `-sampleData` argument. It loads four example habits into a store that is not saved to disk:

```bash
xcrun simctl launch booted com.mosattler.Daymark -sampleData
```

## Test the scoring rules

```bash
swift test --package-path DaymarkCore
```

## Layout

| Path | What it holds |
|---|---|
| `DaymarkCore/` | The scoring rules as a Swift package with no UI: ratio, tiers, chain, overall score, trend. Unit-tested. |
| `Daymark/` | The SwiftUI app. Data is stored with SwiftData. |
| `design/` | The design canvas source and the rules the design assumes. |
| `research/` | Notes and screenshots from Way of Life and Strides. |

## Rules decided while building

These were open in the design and are now fixed in `DaymarkCore`:

- **New habits start on pace.** Days before a habit was added count as if they had been exactly on target. A new habit therefore starts at 100%, and its real history takes over during the first 4 weeks. Resting on day one does not break anything.
- **Unanswered past days count as not done.** They stay grey in the week strip so they are easy to spot and fill in.
- **The week strip is the last seven days**, today on the right, not Monday to Sunday.
- **Monthly targets** are converted with an average month of 30.44 days.
- **The reminder is one daily notification** at 21:00 for all habits, not one per habit.
