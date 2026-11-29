# Strides — research notes

Captured 2026-11-29 on an iPhone 17 (iOS 27.2.1), driven through Xcode's Device Hub. First launch, full onboarding, one test tracker created ("5 times per week") and logged once. App version not recorded. Screenshots are small (260 px wide) because they were captured from the Device Hub preview.

## Summary

Strides is a general goal tracker with four tracker types. A habit has a real target: N times per day, week, month, quarter or year. Progress is shown against that target with a pace marker, which is close to what we want. But the period is a **fixed calendar period**, and history is judged as **weeks hit or missed**. That is the pass/fail-per-week model we want to avoid. It also sells hard: a subscription offer on launch and a paywall inside onboarding.

## Onboarding

| | | | |
|---|---|---|---|
| ![Offer](screenshots/strides/01-launch-subscription-offer.jpg) | ![Welcome](screenshots/strides/02-welcome.jpg) | ![Survey](screenshots/strides/03-survey.jpg) | ![You can do it](screenshots/strides/04-you-can-do-it.jpg) |
| 1. On first launch, before anything else: an App Store sheet offering Strides Plus (closed, not redeemed) | 2. Welcome: "Get Started" or "Already using Strides?" | 3. "How can Strides help you?" multi-select; I chose "Build good habits" | 4. "You can do it! There are just 4 simple steps" |

| | | | |
|---|---|---|---|
| ![Goals](screenshots/strides/05-slide-set-clear-goals.jpg) | ![Reminders](screenshots/strides/06-slide-reminders.jpg) | ![Track](screenshots/strides/07-slide-track-progress.jpg) | ![Wins](screenshots/strides/08-slide-celebrate-wins.jpg) |
| 5. Slide 1: set clear goals, 150+ templates, four tracker types | 6. Slide 2: reminders; "Get Reminders" or "Maybe Later" (chose later) | 7. Slide 3: track your progress, widgets | 8. Slide 4: streaks, reports, "Perfect Day!" card |

| | | | |
|---|---|---|---|
| ![Pitch](screenshots/strides/09-ad-free-pitch.jpg) | ![Paywall](screenshots/strides/10-paywall.jpg) | ![Empty](screenshots/strides/11-empty-due-now.jpg) | ![New goal](screenshots/strides/12-new-goal.jpg) |
| 9. "Ad-free and in active development since 2012", leads into the premium pitch | 10. Paywall (closed with the X, nothing bought) | 11. Empty home screen, "Let's set your first goal!" | 12. New Goal: custom, Apple Health, or templates by category |

Observations:

- Onboarding is slides, not practice. You do not touch a tracker until after the paywall.
- The survey answer did not visibly change anything afterwards.
- A second tutorial (five slides) appears the first time you tap a tracker, see below.
- An App Store rating prompt appeared right after my first log.

## Creating a tracker

| | | | |
|---|---|---|---|
| ![Types](screenshots/strides/13-tracker-types.jpg) | ![Settings](screenshots/strides/16-tracker-settings.jpg) | ![Period](screenshots/strides/14-time-period-menu.jpg) | ![Goal](screenshots/strides/15-goal-number.jpg) |
| Name it, then pick one of four types; each shows an example chart | Settings for a Habit, here set to 5 times per week | Time period: Day, Week, Month, Quarter, Year | Goal amount on a number pad |

Four tracker types:

| Type | Described as | Example given |
|---|---|---|
| Habit | Repeating action | Drink water 4 times per day |
| Average | Repeating number | not opened |
| Project | Actions by date | not opened |
| Target | Number by date | not opened |

Habit settings:

- **Goal** (count) and **Time Period** (day / week / month / quarter / year)
- **Start Date**
- **Due** (default "Every Day")
- **Reminders** (default 18:00)
- **Bad Habit** toggle
- **Set Goal Streak** toggle
- **Log with Notes** toggle
- **Tags**, **Siri Shortcut**

Saving the first tracker triggers the iOS notification permission prompt (declined):

![Notification prompt](screenshots/strides/17-notification-permission.jpg)

## Daily check-in

| | | | |
|---|---|---|---|
| ![0/5](screenshots/strides/18-due-now-zero-of-five.jpg) | ![Pace](screenshots/strides/24-progress-layout-pace-marker.jpg) | ![Great start](screenshots/strides/25-great-start.jpg) | ![1/5 red](screenshots/strides/26-one-of-five-red.jpg) |
| "Due Now" list, streak layout: "5 Times a Week", 0/5 this week | Progress layout: a bar with a small pace marker | Celebration card after the first log | After one log: 1/5, bar in red |

- Home is a "Due Now" list with a week of day bubbles across the top and a done counter.
- Tap the circle (or swipe right) to log. Swipe left to skip. Long-press for edit, reorder, undo, history.
- Two list layouts: **Streaks** (shows the streak text) and **Progress** (shows a bar toward the period goal).
- The progress bar has a tick mark. I read it as "where you should be by now in the period"; that is my interpretation, the app did not label it.
- I created the tracker on a Sunday. One log later it read 1/5 with a red bar. I read red as "behind pace". With weeks appearing to start on Monday, a tracker started late in the week is behind immediately.

First-tap tutorial:

| | | | | |
|---|---|---|---|---|
| ![T1](screenshots/strides/19-tutorial-swipe-to-log.jpg) | ![T2](screenshots/strides/20-tutorial-more-options.jpg) | ![T3](screenshots/strides/21-tutorial-organize.jpg) | ![T4](screenshots/strides/22-tutorial-choose-layout.jpg) | ![T5](screenshots/strides/23-tutorial-finish.jpg) |
| Swipe right or tap to log | Swipe left to skip, long-press for more | Layouts, filters, grouping | Choose Streaks or Progress layout | "Keep Making Strides!", then opens New Goal again |

## Progress and reports

| | | | |
|---|---|---|---|
| ![Detail](screenshots/strides/28-tracker-detail.jpg) | ![Reports](screenshots/strides/29-reports-progress.jpg) | ![Repeating](screenshots/strides/30-reports-repeating.jpg) | ![Rating](screenshots/strides/27-rating-prompt.jpg) |
| Tracker detail: calendar, streaks, "Goal Met", weekly bars against a goal line | Reports → Progress: one bar per tracker | Reports → Repeating: "Weekly Goals" over 6w / 12w / 26w | Rating prompt after first log |

- Tracker detail has four tabs: Charts, History, Notes, Settings.
- **Current Streak** and **Best Streak** are counted in **weeks** for a weekly goal.
- **Goal Met** is a percentage with "0/0 weeks" under it: the share of weeks in which the target was reached.
- The chart is one bar per week with a horizontal line at the goal (5).
- Reports has four tabs: Progress, Repeating, Goal Date, and a fourth cut off on screen (not opened).
- "Repeating" shows per tracker: Streak in weeks, Best in weeks, Success %.
- The onboarding slide for reports shows an **"Average Progress 98%"** row at the top of the list. That looks like an overall score across trackers. It did not appear in my reports with a single tracker, so I could not check how it is calculated.

## Monetisation

- Launch offer: Strides Plus, one month free then a yearly price (figure not legible in my capture).
- Paywall inside onboarding: Lifetime €99.99, Monthly €5.99, Yearly €2.49/month (shown as €29.99/year, "58% OFF").
- Free tier is limited: the paywall sells "Unlimited Trackers", and the Task type showed "Add goals to unlock 0/3". I did not find the exact free limit.

## What to take for our app

- Setting a target as "N times per period" with a simple count and period picker.
- The pace marker on a progress bar. Ours would sit on a rolling 28-day bar instead of a calendar week.
- The Bad Habit toggle.
- Possibly the overall "Average Progress" row, if it is what it looks like.

## What to avoid

- Fixed calendar periods. A late start or one bad week reads as failure.
- History measured as weeks hit or missed, and streaks counted in weeks.
- Selling before the user has done anything, and a rating prompt after one tap.
- Two separate tutorials.

## Not explored

Average, Project and Target tracker types, templates, Apple Health sync, the fourth Reports tab, History and Notes tabs, filters and grouping, widgets, and the settings tab.

## State left on the phone

- One tracker named **"Aaaaaaa"** (typing through Device Hub came out garbled), Habit, 5 times per week, reminder 18:00, one log on 2026-11-29.
- Notifications declined. Nothing purchased or redeemed.
