# Scoring, targets and what points open

Built 2026-12-22 (phases 0 and 1 of the to-do list). The numbers are in `scripts/drift_points.gd` and `scripts/ladder.gd` (`GOAL`).

## How a drift is counted (`SCORE_V2`, drift.gd `_score`)

- It pays only where the road bends to the drift's side. Below 0.10 rad of bend it pays nothing, from 0.34 rad it pays fully, eased over 0.3 s. So wiggling on a straight earns nothing, and the number just stops climbing: no punishment.
- Faster pays more, measured against the car's own top speed.
- A change of sides raises the multiplier (4 at most), only if the drift before it earned something. It pays from then on, not for what was driven before.
- Each map has a worth (`WORTH`), so that no map is the one to earn points on.
- Seconds left at the line are 150 points each (`LEFT_PTS`).

## Where points count

| Where | What is paid into the total |
|---|---|
| Drift trial | the lap's points and the seconds left. Out of time: the drifting done so far |
| Duel | the drifting, counted silently, and 3,000 for winning |
| Elimination | the drifting, counted silently, and 4,000 for 1st or 3,000 for 2nd |
| Checkpoint rush | the drifting, counted silently |
| Just drive | nothing |

They are paid at the end and whenever the game is paused, so leaving through the pause loses nothing. The save keeps `[points] earned` (only grows, opens maps) and `[points] left` (to spend, phase 4).

## The numbers

| Map | Car meant | Target | Time | Hard target (a guess, not used yet) | Points that open it |
|---|---|---|---|---|---|
| City | Kumo | 8,500 | 2:05 | 11,500 | open |
| Airport | Doro | 9,500 | 2:00 | 13,000 | 350,000 |
| Parking lot | Inazuma | 10,500 | 2:00 | 14,500 | 850,000 |
| Winter village | Kaze S2 | 12,500 | 2:00 | 17,000 | 1,700,000 |

Paint prices, proposed only (phase 4 builds the shop): smoke 15,000, wheels 25,000, a plain colour 40,000. At about 4,500 points a minute that is 3, 6 and 9 minutes of driving.

## How it was measured

`tools/score_bot.gd` drives the real game by the left and right hold alone, with late and unsteady hands ("slow", "ordinary", "good", "keen", "sharp"). Its header says how to run it. It has no person's feel for the road, and few laps were run (1 to 4 for each driver), so these are starting values to correct after real play.

- City, Kumo, ordinary and good: 7,100 to 9,300 a lap. Target reached in about one lap of four.
- Airport, Doro: 7,000 to 10,400.
- Parking lot, Inazuma: 8,600, 8,900 and 10,800 with the final worth.
- Winter village, Kaze S2: 7,300 (ordinary), 11,800 (good) and 13,800 (keen).
- A lap that avoids drifting, city, Inazuma: 4,400. Speed alone doesn't reach the target.
- Swinging from side to side all the time, city: about 1,000 to 1,200 a minute, against about 3,000 for driving well (before the bonus for seconds left).
- A minute's worth: city 4,600 to 4,900, airport 4,200 to 5,500, parking lot 4,800 to 6,500, winter village 3,800 to 7,800, duel 3,000 to 3,200 before the 3,000 for winning, rush 2,600 to 4,500.
- The map goals are about 100 minutes of a slow driver's time for the airport, and rise from there.
- An Inazuma passes the city target easily (10,400 and 11,800). That is meant: it was earned.

## Bug pass, 2026-12-22

Just drive: a car being turned back could pass through the corner of a building. It is now pushed round it, a little each frame (roadside.gd `way_out`, drift.gd `_turning_back`).

## Performance check, 2026-12-22 (against fc130a9, on the PC)

- Counting the points costs 0.015 ms a frame in an elimination (0.003 before, when races didn't score), 0.020 in the drift trial (0.019) and 0.008 in the rush (0.003). Draw calls are not up in any of them. Just drive is lighter than the free run was: its points display is gone.
- Changed: finishing a race wrote the save two or three times in the same frame, and the rush twice. It is one write now, with the same contents (`_keep` in drift.gd and rush.gd, `_finish` in race.gd; compared in 15 cases). One write took about 1.5 to 8 ms on the PC.
- Not measured: anything on a phone, the map page and showroom on a wide screen, the airport, parking lot and winter village.
