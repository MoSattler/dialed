# Daymark design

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
- **Verdict on the overall score:** 100% is "Spectacular", 85% to 99% is "On track", below 85% is "Needs to improve".

## Colour coding, the same on every screen

| Colour | Per habit | Overall verdict |
|---|---|---|
| Blue | on pace, 100% or more | Spectacular, 100% |
| Green | okay, 90% to 99% | On track, 85% to 99% |
| Orange | below 90% | Needs to improve, below 85% |

On dark cards the shades are lighter (light blue, mint, light orange); on white cards they are deeper.

## Day cells

- **Fill:** where the 4-week average stood at the end of that day, in the colours above.
- **Border:** the habit was done that day. A rest day has no border.
- **Unanswered:** light grey. Today, before it is answered, has a dashed outline on Habit detail and Welcome.

A done day can therefore be orange: the habit was done, but the average was still below 90%.

## Open points

- A habit with less than 4 weeks of history is not designed yet.
- The per-habit floor (90%) and the overall "On track" threshold (85%) differ, so green means slightly different numbers in the two places.
