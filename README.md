<div align="center">

<img src="docs/icon.png" width="96" alt="">

# Dialed

**A habit tracker that judges your pace, not your streak.**

An iPhone app for the habits you want to keep up, a few times a week or every day.<br>
Dialed looks at your last 4 weeks, so a day off while you're on pace costs you nothing.

[![Latest release](https://img.shields.io/github/v/release/MoSattler/dialed?color=1f4fd1&labelColor=0e1a2b)](https://github.com/MoSattler/dialed/releases/latest)
![iOS 18 or newer](https://img.shields.io/badge/iOS-18%2B-1f4fd1?labelColor=0e1a2b)

[App Store](https://apps.apple.com/app/id6841075006) · [Website](https://mosattler.github.io/dialed/) · [Install](#install) · [Features](#features) · [Contributing](CONTRIBUTING.md)

<img src="docs/screenshots/today.webp" width="31%" alt="Today: the overall score at 79%, Building up, then five habits, each with its streak, its percentage and its last seven days coloured locked in, dialed in or building up">
<img src="docs/screenshots/habit.webp" width="31%" alt="Running: 104%, a 150-day chain, what doing it today or leaving it would mean, and the last 4 weeks">
<img src="docs/screenshots/score.webp" width="31%" alt="The Score: 90% over the last 4 weeks, its trend over 12 weeks, and each habit against the 90% floor and its target">

</div>

> [!IMPORTANT]
> Dialed is early software. Expect rough edges.
>
> Bug reports and ideas are very welcome: please [open an issue](https://github.com/MoSattler/dialed/issues/new). To help with code, start with [CONTRIBUTING.md](CONTRIBUTING.md).

## Features

A streak breaks the day you miss. Dialed asks something else: are you keeping the pace you set?

- **Set a pace, not a schedule.** Say how often, like running 5 times a week or 8 times a month. Dialed checks your last 28 days, not calendar weeks, so it doesn't matter which days you do it.
- **One tap a day.** Open a habit on Today and answer Yes or No. Forgot a day? Pick it in the week strip and fill it in. Unanswered days stay grey, so they're easy to spot. Hold a habit and drag it to change the order.
- **Locked in, dialed in or building up.** Each habit shows how much of its pace you kept over the last 4 weeks. At 100% or more it's locked in, from 90% it's dialed in, and below that it's building up.
- **A streak from the first day.** Do a habit once and its streak starts. It grows for as long as you keep 90% of your pace since that day, rest days included, and a dot marks each of its days on Today.
- **A chain that survives rest days.** The chain holds on any day you did it, or stayed at 90% or more without it. Rest while you're on pace, and it keeps growing.
- **Know what today is worth.** A habit's page shows where you'd stand if you do it today and if you leave it, the last 4 weeks, and how the number has moved over 12 weeks.
- **One score for everything.** The gauge on Today averages all your habits. The Score page breaks it down by habit.
- **One reminder.** If you want it, one notification at 21:00 reminds you to check in, and the app icon shows how many habits are left to answer today.
- **Yours alone.** No account, no ads, no tracking. Your habits are stored on your iPhone. If you turn on iCloud sync, they sync through your own iCloud account to your other iPhones.

<p align="center">
<img src="docs/screenshots/checkin.webp" width="31%" alt="Running opened on Today, with Erase, Yes and No for today">
<img src="docs/screenshots/new-habit.webp" width="31%" alt="New habit: Meditate, 5 times per week, which is 20 in any 4 weeks, with an optional daily check-in reminder">
<img src="docs/screenshots/welcome.webp" width="31%" alt="The welcome screen: get your habits dialed in, and how it works in three steps">
</p>

## Install

You need an iPhone with iOS 18 or newer.

<a href="https://apps.apple.com/app/id6841075006"><img src="docs/app-store-badge.svg" height="40" alt="Download on the App Store"></a>

To build it yourself instead, use Xcode 16 or newer on a Mac:

```bash
git clone https://github.com/MoSattler/dialed.git
```

Open `Dialed.xcodeproj`. Under Signing & Capabilities, pick your team, a bundle identifier of your own and, under iCloud, a container of your own. Then run the **Dialed** scheme on your iPhone.

## Contributing

Dialed is built with SwiftUI and SwiftData. The scoring rules live in the `DialedCore` Swift package, which has no UI, so their tests run without a simulator. Launch the app with `-sampleData` to see every colour and chain state without weeks of answers.

How to build, test, take the screenshots and release: [CONTRIBUTING.md](CONTRIBUTING.md).
