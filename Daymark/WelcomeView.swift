import SwiftUI
import DaymarkCore

/// First launch: the promise, then how it works in three steps.
struct WelcomeView: View {
    let onStart: () -> Void
    let onLookAround: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(spacing: 8) {
                        Image(systemName: "dial.medium.fill")
                            .font(.system(size: 18))
                        Text("Dialed")
                            .font(Theme.title(20))
                    }
                    .foregroundStyle(Theme.ink)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Get your habits dialed in.")
                            .font(Theme.title(32))
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Dialed in is a pace, not a streak. Keep the pace and a day off costs you nothing.")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    exampleWeek

                    VStack(alignment: .leading, spacing: 14) {
                        Text("How it works")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                        step(1, "Set a pace", "Say how often, like running 5 times a week.")
                        step(2, "Check in each day", "Did you do it? Yes or no, one tap.")
                        step(3, "Keep your chain going", "Dialed looks at your recent weeks, not single days. While you're dialed in, your chain holds even when you rest.")
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
            }

            VStack(spacing: 4) {
                Button("Start with one habit", action: onStart)
                    .buttonStyle(PrimaryButtonStyle())
                Button("Look around first", action: onLookAround)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .background(Theme.ground)
        .tint(Theme.blue)
    }

    /// A made-up week: five days done, two rest days, today still open.
    private var exampleWeek: some View {
        let letters = ["M", "T", "W", "T", "F", "S", "S"]
        let done = [true, false, true, true, false, true]
        return VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in
                        Text(letter)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.mutedOnDark)
                            .frame(maxWidth: .infinity)
                    }
                }
                HStack(spacing: 6) {
                    ForEach(Array(done.enumerated()), id: \.offset) { _, wasDone in
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Theme.blueOnDark)
                            .overlay {
                                if wasDone {
                                    RoundedRectangle(cornerRadius: 5.5).stroke(.white, lineWidth: 1.5).padding(2.75)
                                }
                            }
                            .frame(height: 30)
                    }
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(.white, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                        .padding(1)
                        .frame(height: 30)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("A week of running: done on five days, rested on Tuesday and Friday, today still open")

            HStack {
                Text("Rested Tuesday and Friday.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.mutedOnDark)
                Spacer()
                HStack(spacing: 6) {
                    // The example's days are all blue, so it is locked in.
                    Circle().fill(Tier.onPace.colorOnDark).frame(width: 8, height: 8)
                    Text("Still \(Tier.onPace.title.lowercased())")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Tier.onPace.colorOnDark)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(Theme.ink, in: RoundedRectangle(cornerRadius: 20))
    }

    private func step(_ number: Int, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(Theme.title(15))
                .foregroundStyle(Theme.ink)
                .frame(width: 32, height: 32)
                .background(Theme.card, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(text)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
