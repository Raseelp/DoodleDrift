# A reason to play the chase and the rush (2026-12-24; the five getaways are built, the rush is not)

## Raseel's answers, 2026-12-24 (these win over the rest)
- The chase with five getaways and the Okami: **yes** ("that is good"). The endless chase stays. Later the same day: it is locked until all five are done (front.gd `_open`; the test switch "open everything" opens it too).
- The rush's trip to the sea: **not now, planned later.** Don't build or draw it yet.
- Okami for the chase, Nishiki for the rush: **yes**, and the game must tell the player about the prize where they choose the mode.
- Failing the trip: start again from station 6 once it has been reached: **okay** (for when the rush is planned).
- Still before building: distances measured, the twelve players, drawings approved.

## Measured, 2026-12-24 (20 robot runs with the escape, by day, no rain; metres reached)
| Driver, car | Five runs |
|---|---|
| beginner, Kumo | 56, 219, 352, 567, 716 |
| casual, Kumo | 892, 1171, 1306, 1319, 1438 |
| practised, Kumo | 1061, 1202, then 2065, 2095, 2202 and still going when the test stopped at 170 s |
| practised, Kaze (s14) | 1795, 2417, 2673, then 3153, 3202 and still going |

500 m take about 40 s in the Kumo, 27 s in the Kaze. Robots are weaker than Raseel.
**Distances: 1.0, 1.5, 2.0, 2.5 and 3.0 km.** I had proposed shorter ones (0.6 to 2.5 km) after these runs; Raseel, the same day: "It needs to be a bit harder. That's the whole progress. That's the whole point." So a beginner is not meant to make the first one at once, and the last wants a good driver in a faster car. Night and storm are not in these numbers; measure again when built, and don't make it easier because of the robots alone.

**Raseel:** why would they escape a cop, why go on with the checkpoints? After a while there is no motivation, the rush most of all: it is repetitive.
**What is missing:** neither can be won. Both end only by losing, and pay only points. Four of the nine cars (Hagane, Hayate, Nishiki, Okami) can't be won anywhere today.

## The chase: five getaways, and the police car is yours
- Each chase has a place to reach: a garage by the road with its door open. In you go, the door comes down, the police drive past. That is a win.
- Five of them, each further and harder: about 1, 1.5, 2, 2.5 and 3 km; from the third on by night, the last in a storm. Distances to be measured.
- Each pays points. The fifth gives the Okami.
- After that (or beside it) the endless chase as it is now, for the best score.
- The rim, the escape and being caught stay as they are. Caught: the same getaway again, points kept.
- Changes the answer of 2026-12-22/23 ("ends only when caught; two minutes free pays a bonus"): the bonus would stay in the endless one only.

## The rush: a trip with an end, the sea
- Ten stations from the city to the sea. A strip on the end page shows the whole trip and how far you have ever got.
- Each stretch has something of its own, so that no two feel the same: a race, night, rain, the police, hills, a short tank, snow.
- The third and sixth station pay a prize of points the first time. The sea gives the Nishiki (its trail is water).
- After that the road goes on without an end, as now, for the best distance.
- To measure first: how far weak and good drivers get today; whether ten is too many; whether one may start again from the sixth.

## Open
- The four cars were meant for round two's duels. This takes two of them; Hagane and Hayate would stay for the new maps.
- By the rule: past the twelve made-up players, then drawings, then building.

## As built, 2026-12-24: the five getaways
- **Files:** `scripts/getaway.gd` (the mode, on chase.gd), `getaway_garage.gd` (the garage), `getaway_gauge.gd` (metres to go), `getaway_note.gd` (end pages), `scripts/ui/getaways.gd` (the table of the five, the small doors, the pages' pictures). Small hooks in rush.gd, rush_road.gd, police.gd, chase.gd, night.gd, night_glow.gd, main.gd, pause_note.gd, front.gd, moments.gd, ladder.gd.
- **Switch:** `ON` in `scripts/ui/getaways.gd`. False: the police chase page is only the endless one, as before.
- **The five:** 1.0, 1.5 km by day; 2.0, 2.5 km at night; 3.0 km at night in a storm. They pay 1,000, 1,500, 2,000, 2,500, 3,000 on top of the run's points. The fifth again after that pays again.
- **The garage comes within about 50 m of the distance, rarely much later** (there has to be room for it beside the road). The figure on the screen runs a little slower or quicker to be at 0 at the door.
- **330 px before the door the game drives:** nobody can miss the garage. Won is saved at that moment.
- **The police are equally hard at every try**; they are not made easier after failures.
- **Two minutes free (3,000 points)** counts only in the endless chase. A getaway never touches the endless best.
- **Save:** `[chase] got` (0 to 5), `far_1` .. `far_5` (furthest try, m), Okami in `[garage] won`.
- **Robots, practised:** 1.0 km Kumo and Kaze yes; 1.5 km Kumo and Doro yes; 2.0 km Kaze yes, Kumo still going when the test ended; 2.5 km Okami caught at 594 m; 3.0 km in the storm: Hagane yes (160 s), Kaze caught at 1,512, 1,583 and 3,015 m, Tsuki at 1,904 m. A casual driver was caught at 743 m of the first.
- **Full bug pass, 2026-12-24 (own reading, a second reader, 12 made-up players, odd moments and saves, 6 screen sizes). Fixed:**
  - The phone's back button did nothing on the win page: it goes home now, or closes the settings first.
  - Aiming for the lit door from 30 to 40 m away crossed the red line and wrecked you. The line on the garage's side is open from 560 px before the door, and crossing it there counts as turning in (`SEEN`, `_open_edge`).
  - A pause just before the garage left the car standing on the road until the pause note was gone.
  - The light on the ground stayed on after the door was shut at night (`night.gd relight`). Same cause in the checkpoint rush: the light over your place at a night stop never came on.
  - A drift begun in the very frame of the turn-in was shown but never paid (2 to 3 points).
  - The garage came up to 180 m late when the port was before it: the port gives way to another place for the last 2,200 px (`DRY`). Now 56 m at most in ten tries.
  - The sea was cut square round the garage: a round coast, as at the petrol stations.
  - Police still far behind when you turned in could miss passing the shut door.
  - A hard hit with nobody near kept the crowd's "ooh" silent for 6 s, in every mode.
  - "got away" stands above the roof; the points line is 12 px lower.
- **Decided by Raseel after the made-up players, 2026-12-24 (built):**
  - The red line is a bit redder after dark, in every mode: only the ink itself, no light round it ("not too much brighter": a white line at night was taken out before, it wasn't realistic). `RED_K` in `scripts/night.gd`, 0 is as it was.
  - The police part of the ring is red from the start; gold is only the rim. "tap the ring for speed".
  - Choosing page: "win this car" goes when endless is chosen; the next garage is a gold outline; "2.0 km, furthest 900 m"; after all five the row says "getaway 5, 3.0 km to the garage".
  - Lost page: under the garage stands how far it is in all, not what was left. This try's metres stand below, "after 180 m".
- **Not known:** speed and feel on a phone.
