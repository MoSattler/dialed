# Way of Life — research notes

Captured 2026-11-29 on an iPhone 17 (iOS 27.2.1), driven through Xcode's Device Hub. First launch, interactive walk-through taken, then two real habits set up. App version not recorded. Screenshots are small (260 px wide) because they were captured from the Device Hub preview.

## Summary

Way of Life is a daily yes/no journal. Every habit gets one answer per day, coloured green or red, and the app's whole message is "keep the green bars tall". It has **no target frequency**: you cannot say "5 times a week", and nothing tells you whether you are on pace. It is the closer model for our check-in flow, but it does not do the rolling-average idea.

## Onboarding

| | | | |
|---|---|---|---|
| ![Welcome](screenshots/way-of-life/01-welcome.jpg) | ![Intro](screenshots/way-of-life/02-walkthrough-intro.jpg) | ![Tap the bar](screenshots/way-of-life/03-tap-the-bar.jpg) | ![Menu](screenshots/way-of-life/04-yes-no-skip-menu.jpg) |
| 1. Welcome: "Interactive walk-through" (recommended) or "Nah, just get me started" | 2. Explains the red/green idea and that the walk-through uses a pretend habit | 3. Fake "Exercising" habit; told to tap its bar | 4. Tapping opens Erase / Yes / No / Skip |

| | | | |
|---|---|---|---|
| ![Backfill](screenshots/way-of-life/05-backfill-yesterday.jpg) | ![Core idea](screenshots/way-of-life/06-red-green-core-idea.jpg) | ![Trend](screenshots/way-of-life/07-trend-chart.jpg) | ![Options](screenshots/way-of-life/08-chart-options.jpg) |
| 5. Tap another day to move the indicator and fill in a missed day | 6. "Coloring your days red and green is the core idea" | 7. Fake 9-month trend chart, green/red days per month | 8. Swipe down on the chart for options |

| | | | |
|---|---|---|---|
| ![Trend line](screenshots/way-of-life/09-trend-line.jpg) | ![Goal](screenshots/way-of-life/10-goal-tall-green-bars.jpg) | ![Setup](screenshots/way-of-life/11-setup-journal.jpg) | ![Tip](screenshots/way-of-life/12-tip-three-free.jpg) |
| 9. Trend line switched on | 10. "The ultimate goal is to keep the green bars as tall as possible" | 11. Walk-through ends, hands off to journal setup | 12. Tip: start with few habits; three are free |

| | | | |
|---|---|---|---|
| ![Suggestions](screenshots/way-of-life/13-suggestions.jpg) | ![Item settings](screenshots/way-of-life/14-item-settings.jpg) | ![Two items](screenshots/way-of-life/15-journal-two-items.jpg) | ![Reminder](screenshots/way-of-life/16-reminder-time.jpg) |
| 13. Pick from suggestions or "Create New Item" | 14. Per-habit settings | 15. Journal with two habits; then asks whether to reorder | 16. Daily reminder time, default 22:00, with "Later" to skip (top of image cropped) |

Observations:

- The walk-through teaches by doing, on fake data, before asking for any real setup. Each step waits for the real gesture.
- Every step can be left with a "Quit Walk-Through" button at the top.
- The "next" arrow has a ring that fills over a few seconds. I assume it paces the reading; I did not test whether it blocks an early tap.
- Setup is one screen: a list of suggestions with a plus button each.
- Reminder advice: "it's best to be reminded at the end of day where you are most likely to have completed most of your tasks".

## Data model

Per habit (screenshot 14):

- **Name**
- **"Is X good for you?" Yes / No.** Decides whether a "yes" day is green or red. This is how it handles bad habits.
- **Tags** (Private, Work, Family, Exercising, Food, Mind, School, Health, Productivity). Used as filters on the main screen.
- **Chains** (streaks), on by default. "A chain is started when you have at least 3 green days in a row. If the chain is not within the last three days it will be hidden until you catch up. Skipping does not break a chain."
- **Description** (free text)

Per day, per habit: one of **Yes, No, Skip, or empty**.

Not present: target frequency, quantity (how many, how long), time of day, schedule (which weekdays).

## Daily check-in

| | | |
|---|---|---|
| ![Main](screenshots/way-of-life/17-main-journal.jpg) | ![Auto-advance](screenshots/way-of-life/18-auto-advance.jpg) | ![Skip](screenshots/way-of-life/19-skip-hatched.jpg) |
| Main journal: week header, tag filters, one 7-day strip per habit, answer menu under the active habit | After answering, the menu jumps to the next unanswered habit; the bar at the top fills | Skip shows as a hatched cell |

- One row per habit, each a strip of seven day cells for the current week.
- The selection always starts on today, "to avoid accidentally changing previous entries". Tapping a day in the week header moves it.
- Two chips at the top right count unanswered entries for **Yesterday** and **Today**.
- While answering, the tab bar is replaced by navigation buttons (next item, auto-advance toggle, previous/next day, add note).
- Whole check-in for two habits took two taps.

## Trends

| | | |
|---|---|---|
| ![Trend tab](screenshots/way-of-life/20-trend-tab.jpg) | ![Summary](screenshots/way-of-life/21-summary-of-all.jpg) | ![Setup](screenshots/way-of-life/22-setup-tab.jpg) |
| Trend tab: chart type, time range, list of habits plus "Summarize All" | "Summary of All": every habit's entries combined into one chart | Setup tab |

- Three chart types (bar, pie, line) and six ranges (6w, 12w, 3m, 6m, 1y, 3y).
- Bars are stacked green over red per period, with the day counts printed in each segment.
- Chart options (screenshot 8): counts or percentages, trend line on/off and style, and four bar modes (green only, red only, stacked, side by side).
- "Summarize All" is the nearest thing to an overall score, but it is a chart of combined counts, not a single number.

## Monetisation

- Free for three habits "forever"; premium unlocks unlimited habits.
- No paywall during onboarding. The limit is mentioned once, in a tip.
- This phone's account shows as a premium member, so I did not see the upgrade screen.

## What to take for our app

- The check-in mechanics: Yes / No / Skip / Erase, auto-advance to the next habit, tap a day to fill in the past.
- Skip as a neutral third state that does not count against you.
- The good/bad switch per habit.
- The 7-day colour strip as the at-a-glance history.
- Pending counters for today and yesterday.
- Onboarding that practises on fake data, with setup only at the end.
- Streaks being optional and tolerant.

## What it lacks that we want

- A target ("5 times a week") per habit.
- Any on-pace / behind-pace judgement.
- A hint about what today's answer changes.
- A single overall score.

## Not explored

Notes tab, Reminders tab, the pie and line chart types, "Create New Item" from scratch, and the upgrade screen.

## Check-in interaction in detail

Second pass on 2026-11-29, done to copy the behaviour. Two habits in the journal, today already answered at the start. Everything below was observed directly unless marked as a guess.

### Two states

| | |
|---|---|
| ![Collapsed](screenshots/way-of-life/30-checkin-collapsed.jpg) | ![Open](screenshots/way-of-life/31-checkin-open-today.jpg) |
| Collapsed: title "This Week", no day selected, tab bar at the bottom | Open: answer band under one habit, title "Today", today circled, tab bar replaced by a toolbar |

- **Collapsed** is the resting state when nothing is being answered.
- **Open** shows a grey band with Erase / Yes / No / Skip directly under one habit. The habits below are pushed down. Only one habit is open at a time.
- A small pointer on top of the band sits under the selected day's cell.
- The bar under the title is a tally of the green and red entries in the visible week.

### Opening

- Tap anywhere on a habit (name or strip) → it opens with **today** selected, whichever cell was under the finger. The first tap never picks a past day.
- Tap a day in the week header while collapsed → opens the first habit that is still empty for that day.

### Moving the selection

| | |
|---|---|
| ![Past day](screenshots/way-of-life/32-checkin-pointer-on-past-day.jpg) | ![Next habit](screenshots/way-of-life/33-checkin-menu-under-next-habit.jpg) |
| Tapping a cell of the open habit moves the pointer to that day | The band has moved under the next habit |

- Tap inside the **open** habit → selects the day in that column. This works on the name row too, not only on the strip.
- Tap a **different** habit → the band moves there and the selected day stays the same.
- Tap a day in the header while open → jumps to that day; tapping the same day again moves to the next habit that is empty for it.
- The selected day is shown three ways: circled in the header (green for today, black for a past day), the pointer on the band, and the title ("Today", "Yesterday", or the full date).
- Tapping the cell that is already selected does nothing. Tapping empty space does nothing.

### Answering

![After an answer](screenshots/way-of-life/35-checkin-after-answer-advanced.jpg)

- Yes, No and Skip colour the cell at once (green, red, hatched).
- With auto-advance on, the band then moves to the next habit that is empty for the same day.
- When the last empty habit for that day is answered, everything **collapses by itself**: band gone, tab bar back, title "This Week".
- Erase clears the cell and stays put. It never advances.
- With auto-advance off, an answer stays put as well.

### Toolbar while open

Five buttons replace the tab bar:

| Button | What it does |
|---|---|
| Down arrow | Moves the band to the next habit that is **empty** for the selected day. Does nothing if none is. |
| Boxed double arrow | Auto-advance on/off, green when on. Its tip: "When enabled, Way of Life will automatically move to the next empty journal once you've updated the current one." |
| Left arrow | Selected day one back |
| Right arrow | Selected day one forward |
| Text cursor | Swaps the answer buttons for a Notes field in the same band; a second tap focuses it |

| | |
|---|---|
| ![Tip](screenshots/way-of-life/34-checkin-auto-advance-tip.jpg) | ![Notes](screenshots/way-of-life/37-checkin-notes-field.jpg) |
| Auto-advance tip | Notes field in place of the buttons |

The auto-advance toggle showed as off whenever I opened a habit on a day with nothing left to answer, and on after I had switched it on. I could not tell whether the app changes it by itself.

### Day chips and the title menu

| | | |
|---|---|---|
| ![Yesterday](screenshots/way-of-life/38-checkin-yesterday-chip.jpg) | ![Today filter](screenshots/way-of-life/39-checkin-today-chip-filter.jpg) | ![Menu](screenshots/way-of-life/36-checkin-calendar-menu.jpg) |
| "Yesterday" chip active | "Today" chip active: only the habit still empty today is listed | Title menu: Week / Month / Today |

- The "Yesterday" and "Today" chips show how many habits are still empty for that day.
- Tapping a chip **filters** the list to those habits and opens the first one. The tab bar stays visible in this mode.
- Tapping the active chip again removes the filter and collapses everything.
- The title is a menu: Week, Month, Today. "Today" moves the selection back to today.

### Closing

Corrected in the third pass below: there **is** a close gesture. Swiping down on the screen closes the open habit.

## Check-in interaction, third pass

Done on 2026-11-29 to pin down what each tap does in each situation. This corrects two points from the pass above. Auto-advance was switched on and off during the test.

### Corrections to the second pass

- **Swiping down closes the open habit.** Tested four times, each time it collapsed. The second pass said there was no close gesture.
- **A tap on a collapsed habit does not always open on today.** Normally it does, whichever cell was tapped. But right after tapping a date in the week header (I only tried dates that were fully answered, which just show a toast), the next tap on a habit selected the day of the **tapped cell** instead. I saw this three times, with the header date and the tapped cell being different days. Without a header tap in between, the same tap opened on today again.

### What each action does

| Situation | Action | Result |
|---|---|---|
| Collapsed | Tap a habit, any cell | Opens that habit on today |
| Collapsed, right after a header date tap | Tap a cell of a habit | Opens that habit on the tapped cell's day |
| Collapsed | Tap a date with something unanswered | Opens the first habit unanswered for that date |
| Collapsed | Tap a date with nothing unanswered | Stays collapsed, shows a toast "Thursday is fully updated" |
| Open | Tap a cell of the open habit | Selects that day |
| Open | Tap another habit | That habit opens instead, the selected day is kept |
| Open | Tap a date in the header | Jumps to that date on the same habit |
| Open | Swipe down | Collapses |
| Open | Tap the grey band beside the buttons, or empty space | Nothing |
| Open | Press Home and reopen the app | Still open on the same habit and day |

### What each answer button does

Corrected on 2026-11-29 at 19:00 from the screenshots of all three passes. The first version of this table said that with auto-advance off an answer always leaves the menu open. That is only true once another day has been picked.

Way of Life has an auto-advance switch in the toolbar (the boxed double arrow, green when on).

**Auto-advance on**

| Button | Result |
|---|---|
| Yes / No / Skip | Sets it, then opens the next habit still empty for that day; closes if there is none |
| The same answer again | Nothing changes, but it still moves on or closes |
| Erase | Clears it and stays |

**Auto-advance off**

| How the menu got to this habit and day | Button | Result |
|---|---|---|
| Opened by tapping the habit, day not changed since | Yes / No / Skip / Erase, or the same answer again | Applies it and **closes** |
| Another day picked since (a cell or a header date) | Yes / No / Skip / Erase | Applies it and stays on the same habit and day |
| Another day picked since | The same answer again | Nothing |

- Switching to another habit while open does not change which row applies.
- Tapping the day that is already selected does not count as picking another day.
- An answer never toggles off. Only Erase clears.
- The down arrow moves to the next habit unanswered for the selected day and does nothing when there is none.

Seen: closes after tap-and-answer at 16:15 (Yes), 16:15 (Erase, which left the day incomplete), 16:16 (Skip on a day already Skip) and 16:32 (Yes). Stays after picking another day at 16:13 (Yes, then Skip), 16:33 (Skip) and 16:34 (Erase twice, then Yes while Running was still empty).

**The auto-advance switch**

Corrected in the fourth pass below. The switch is set each time the menu opens, by how it was opened:

- Tapping a habit while collapsed switches it **off**, whether or not that day has empty habits left.
- Tapping a date in the week header while collapsed switches it **on**.
- Picking another day while open leaves it as it is.
- It can still be switched by hand while open.

The earlier reading, that it switched itself off on fully answered days and then stayed off, fits the same rule: those menus had been opened by tapping a habit. So tapping a habit and answering always closes the menu, unless another day was picked first.

| | | |
|---|---|---|
| ![Before](screenshots/way-of-life/42-checkin-tap-open-auto-advance-off.jpg) | ![After](screenshots/way-of-life/43-checkin-closes-after-yes.jpg) | ![Stays](screenshots/way-of-life/44-checkin-stays-after-day-change.jpg) |
| Running opened by a tap, auto-advance off | After Yes: closed | After picking Saturday and back, Yes leaves it open |

| | |
|---|---|
| ![Toast](screenshots/way-of-life/40-checkin-day-fully-updated.jpg) | ![Stays open](screenshots/way-of-life/41-checkin-stays-open-auto-advance-off.jpg) |
| Tapping a fully answered date while collapsed | Friday picked from the header, so Skip leaves it open |

## Check-in interaction, fourth pass

Done on 2026-11-29 from 19:19 to 19:23 to settle the cases the third pass left open. For the cold launch the app was quit and started again with `xcrun devicectl device process launch --terminate-existing`.

| Situation | Action | Result |
|---|---|---|
| Collapsed, Running still empty today | Tap No Alcohol's today cell, then No | Closes. Running stays empty |
| Same | Tap No Alcohol again, then Yes | Closes |
| Collapsed, both habits empty on Saturday | Tap Saturday in the header | Opens No Alcohol on Saturday, auto-advance **on** |
| Then | Skip | Moves on to Running on Saturday |
| Then | Skip | Closes: Saturday has nothing left |
| Collapsed, both habits empty today | Quit and start the app | Stays collapsed. Nothing opens by itself |
| Opened from today's date in the header | Tap No Alcohol's Saturday cell | Selects Saturday. Auto-advance stays on |
| Then | Yes | Closes: Saturday had nothing else empty |
| Collapsed, after the header opens above had closed | Tap a habit, once on its Saturday cell | Opens on today with auto-advance **off** |

| | | | |
|---|---|---|---|
| ![Closes](screenshots/way-of-life/45-checkin-closes-while-another-is-empty.jpg) | ![Moves on](screenshots/way-of-life/46-checkin-header-open-moves-on.jpg) | ![Launch](screenshots/way-of-life/47-checkin-cold-launch-stays-collapsed.jpg) | ![Other day](screenshots/way-of-life/48-checkin-header-open-other-day-keeps-auto-advance.jpg) |
| Tapped No Alcohol, No: closed with Running still empty | Opened from Saturday in the header, Skip: moved on to Running | After a cold launch with two habits empty today | Opened from the header, then Saturday picked: auto-advance still on |

Right after onboarding the app did open the first empty habit by itself (first session). A normal launch does not.

### Still not checked

- Week and Month in the title menu, swiping between weeks, and the hamburger menu.
- Whether opening from a "Today" or "Yesterday" chip switches auto-advance on.
- What happens when the date changes while the app is open.

## State left on the phone

- Two habits: **No Alcohol** and **Running**.
- Today: No Alcohol Yes, Running Skip (restored at 19:23). Saturday the 28th: both empty, as before the fourth pass.
- Auto-advance needs no restoring: it is set each time the menu opens.
- Daily reminder not set.
