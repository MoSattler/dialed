# Dialed design

Five iPhone screens (390×844), designed on a Claude Design canvas:
https://claude.ai/artifact/3PmGmNpVLVpVeSEyuSCnry

The `.dc.html` files are the canvas source, one per screen. They render on the canvas, not when opened directly. `canvas.json` is the canvas layout.

| File | Screen |
|---|---|
| `Welcome.dc.html` | First launch: the promise, then the concept in three steps |
| `Main.dc.html` | Today: overall score with verdict, a week strip per habit, Erase / Yes / No |
| `Habit.dc.html` | Habit detail: percentage, chain, last 4 weeks, 12-week trend |
| `NewHabit.dc.html` | New habit: name, N times per week or month, reminder |
| `Score.dc.html` | Overall score with verdict, trend and per-habit breakdown |
| `Verdicts.dc.html` | The Today score card in its three verdict states |

## Rules the design assumes

- **Target:** N times per week (or month), judged over a rolling 28 days, never per calendar week.
- **Habits are always something you do.** There is no "avoid" type. To avoid something, name the habit that way ("Don't eat candy"). The app does not explain this anywhere.
- **Percentage:** times done divided by what the target asks for in that window. Before today is answered, the window is the last 27 days.
- **Chain:** a day keeps the chain if the habit was done, or if the 4 weeks stayed at or above the floor without it. It breaks only on a "No" below the floor.
- **Floor:** 90% of the target.
- **Answers:** Yes or No per day, plus Erase. There is no Skip.
- **Overall score:** the average of all habits, each capped at 100%, so it tops out at 100%. A single habit still shows its real number above 100%.
- **Words:** one set for each habit and the overall score. A habit is Locked in at 100% or more, Dialed in from the floor, and Drifting below it. The overall score is Dialed in from 85%. In its first 4 weeks a habit is Dialing in.

## Colour coding, the same on every screen

Colour follows the number, on one scale from 0% to 100%: maroon, red, vermilion, orange, amber, yellow, lime, green, teal, sky and blue at 100% and above (`PaceScale` in `Theme.swift`). Each colour is placed by how different it looks from the one before, measured in Oklab, so every 5% is the same visible step, about 2.5 times the smallest difference people notice. So 91% and 97% look different. The words keep their thresholds:

| Word | Per habit | Overall score |
|---|---|---|
| Locked in | 100% or more | 100% |
| Dialed in | 90% to 99% | 85% to 99% |
| Drifting | below 90% | below 85% |

On dark cards the colours are lightened, and text on white cards darkened, so they stay readable. The gauge on Today is the same scale in 20 parts, lit up to the percentage shown. Colour always follows the percentage shown, never the pace so far; only the words use the pace in a habit's first 4 weeks.

## Day cells

- **Fill:** the 4-week percentage at the end of that day, on the colour scale above, also in a habit's first 4 weeks.
- **Border:** the habit was done that day. A rest day has no border.
- **Unanswered:** light grey. Today, before it is answered, has a dashed outline on Habit detail and Welcome.

A done day can therefore be orange: the habit was done, but the average was still below 90%.

## Check-in behaviour on Today

The behaviour is copied from Way of Life, not its look.

- **Two states.** Collapsed, every habit shows its name, numbers and week strip. Open, one habit also shows the Erase / Yes / No buttons.
- **Launch.** Collapsed. Nothing opens by itself, also not when the date changes.
- **Opening.** Tapping a collapsed habit opens it on today, whichever cell was tapped. Tapping the open habit's name again closes it.
- **One at a time.** Tapping another habit opens that one instead. It keeps the selected day and what an answer does next.
- **Picking a day.** Tapping a cell of the open habit selects that day. The cell gets a ring and the date is circled in the week header. Tapping the day already selected changes nothing.
- **Week header.** Collapsed, a tap opens the first habit unanswered for that day; if the day is complete it stays collapsed and a short message says so ("Thursday is fully answered"). Open, it jumps to that day; tapping the selected day again moves to the next habit unanswered for it.
- **Answering.** Yes, No and Erase set the answer. What happens next depends on how the habit was opened:
  - Opened with a tap, day not changed since: it closes.
  - Opened with a tap, then another day picked with a cell or the week header: it stays open on that habit and day, so several days can be filled in a row.
  - Opened from the week header while collapsed: Yes or No opens the next habit unanswered for that day and closes after the last one; Erase stays put. Picking another day keeps this going for that day.
- **Closing.** Swiping down closes the open habit.
- **Reordering.** Holding a habit and dragging it moves it to another place in the list, open or collapsed, as in Cabs' Queue. The Score page lists the habits in the same order.
- **Icon number.** Switched on in Settings, the app icon shows how many habits are still unanswered today. A silent notification at midnight sets it to all habits for the new day, since the app isn't running then.

In Way of Life the difference comes from its auto-advance switch: a tap on a habit turns it off, a tap on a header date turns it on.

Left out on purpose: Way of Life's bottom toolbar (next habit, auto-advance switch, day back and forward, note), its pointer under the selected day, and its changing title. Also not copied: right after a tap on a header date, Way of Life lets the next tap on a collapsed habit pick the tapped cell's day; here a collapsed habit always opens on today. And after its onboarding, Way of Life opens the first empty habit once; here the first habit is added from a form and stays collapsed.

## Open points

- The canvas predates the name Dialed. It still shows the old words (Spectacular, On track and Needs to improve for the overall score; on pace, okay and below for a habit), the old icon, the Today score card without its gauge, and longer explanations than the app has. The app keeps its words short and leaves the meaning to the numbers and colours.
- A habit's first 4 weeks are not on the canvas. The app shows them as Dialing in: the percentage counts all 4 weeks and grows as they pass, and the colour says whether the habit is on pace for the days so far, so a low percentage can be blue. It joins the overall score once the 4 weeks are complete; see the root README. Until the first habit does, the Today score card and the Score page show the average of the habits dialing in and say Dialing in until the day the first one is done. Its colour and gauge say how they are doing so far, and its words say it plainly: Great start, Good start or Slow start.
- Habit detail's 12-week trend takes the colours above, changing where it crosses the floor or the target. In a habit's first 4 weeks it shows those 4 weeks day by day instead, so there is a line from the second day, coloured by the days so far, like the day cells.
- The per-habit floor (90%) and the overall score's Dialed in threshold (85%) differ, so Dialed in means slightly different numbers in the two places.
