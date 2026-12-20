# Doodle Drift: modes, progression and rivals (plan)

Agreed with Raseel in the planning chat on 2026-12-19. Built so far: step 1 of section 9. This file replaces the older mode ideas in gameplay-loop-plan.md and rewards-research.md wherever they disagree.

## 0. Decided after playing the first duel (2026-12-19): this overrules anything below that says otherwise

- **No drift-points contests for now.** To score, the Doro slid at full angle even down the straights, and that wasn't fun. Every race, the duel included, is a normal race: the first over the line wins. The drift race is set aside.
- **On each map:** time attack, then the duel, then the elimination.
- **Two rounds of the same four maps,** so that the early maps are driven again with good cars, against rivals as strong:

| Round | Maps | Cars won |
|---|---|---|
| 1 | city, airport, parking lot, winter | Doro, Inazuma, Kaze, Tsuki |
| 2 | the same four, changed (night, rain or the other way round: not chosen yet) | Hagane, Hayate, Nishiki, Okami |

- Proposed, not decided: the Kumo should be slower than the others but just as fun to drift.
- **Holding back (Raseel: "yes, but not a lot"):** in an elimination the cars above yours are 2 to 5 s a lap quicker than a good lap of yours, and one more than 1.5 s in front of you eases off very slightly (raised after Raseel came 2nd on the first races, with the Kumo and the Doro: "not that much holding off is needed"). The weakest car in the race is always one you can beat. They must still feel stronger, and drift more smoothly the higher the car. In a duel nobody holds back, unless the car is in another class than yours: a Kumo or a Doro could never catch the Inazuma at its best (83 s a lap against 98), so there it drives at nearly your own car's best pace (built with the airport, 2026-12-19; Raseel raced it: "its good"). The nearer the two cars are, the less it holds back. Holding back is a lower speed all round the lap, never braking for the bends: rivals drift every bend properly, deepest in the hairpins.
- **The order things open in (built 2026-12-19, scripts/ladder.gd):** city, airport, parking lot, winter. On a map: 3 medals in the time attack (a silver counts as 2, a gold as 3, different cars add up) open the duel; winning the duel opens the elimination; 1st or 2nd there opens the next map. Winter has no races yet: when it gets them, add it to `Ladder.PRIZE`. The open road is always open. Dev switch "open all maps and races" (hidden at release).
- **Gold times for the Kumo and the Doro** are 1.24 times the Inazuma's on every map (city 100.4 s): their old gold was quicker than the quickest lap there is (Kumo 92.3 s, gold was 87.9). Checked on the city and the airport (airport gold 109.1 s for both, quickest possible 91.9 and 92.8).
- A corner cut in a race puts the car back where it left the road (time attack keeps its seconds).

## 1. Why we changed direction

- **The worry:** we have 4 maps (city, airport, parking lot, winter) and the open road. If maps simply unlock by medals, players run out of new places fast and expect new maps again and again.
- **What we looked at:** art of rally, Absolute Drift, Trackmania, Dirt Rally and small phone racers (Daily Racer, Daily Drivers, Dice Racer).
  - Art of rally gets 72 to 91 stages from 5 to 7 places by cutting each place into many routes.
  - Absolute Drift gives each area missions and added harder events and night events on the same tracks.
  - Trackmania has bronze, silver, gold and a hidden author medal on every track, plus a new track every day, but that needs a big community making tracks.
  - Small phone racers use a generated daily track (free to make), your own ghost, and medals on every track.
- **Conclusion:** get more out of each place (variants, modes, per-car medals), instead of relying on new maps.

## 2. Map variants (later)

- A night version of all 4 maps with their own routes, reusing the same places and assets: the city at night, maybe a different airport, winter at another time (deep winter instead of the last week), a bigger parking lot.
- This can take us to about 10 tracks.
- The extra maps are also needed for the car ladder (section 5): 4 maps only reach car #5.

## 3. Cars, drivers and what was removed

**Cars by rank, weakest to strongest:** #1 Kumo, #2 Doro, #3 Inazuma, #4 Kaze, #5 Tsuki, #6 Hagane, #7 Hayate, #8 Nishiki, #9 Okami. (This is today's price order, `Vehicles.ORDER`.)

**Removed from the game:**
- **Car prices:** cars are won in duels instead of bought.
- **Confetti:** remove everything to do with it (clip rewards, the crash write-up, the garage buy button, saved confetti, any lines that mention it). Old saves lose it.
- **Cars are locked again since 2026-12-19**: only the Kumo is yours at first, and each car is won in its duel. A dev switch ("unlock everything") unlocks them all, with every map and race.

**Every car is a rival driver:**
- The driver's name is the car's name.
- No speech lines and no "remembers you" lines for now (maybe later).
- Skill rises from #1 to #9: fewer mistakes, faster through bends.
- In a duel a driver drives at their best (fewer mistakes than in races).
- Styles build on each car's existing strength and weakness (`Vehicles.ABOUT` / `IDENTITY`):

| # | Driver | Personality | In a drift race | In the elimination |
|---|---|---|---|---|
| 1 | Kumo | Laid-back, old-school, drives for the look | Big lazy angles, often late, wobbles | Slow, easy to pass |
| 2 | Doro | Muddy, wild, all sideways | Huge angles but runs wide, loses points on edges | Bumps into people a lot |
| 3 | Inazuma | Rally driver, fast and clean | Weak: shallow angles score little | Strong: quick lines, a real threat |
| 4 | Kaze | Restless, never sits still | Quick switches, big combos, sometimes overcooks | Darts for gaps |
| 5 | Tsuki | Calm, quiet, consistent | Rarely makes mistakes, slower on quick switches | Steady, hard to shake |
| 6 | Hagane | Heavy, imposing | Holds huge angles for big points | Blocks and defends, pushy on contact |
| 7 | Hayate | Jumpy opportunist | Fast switches, low angles | Dives up the inside, unpredictable |
| 8 | Nishiki | Smooth and graceful | Long flowing drifts, never touches anyone | Wide lines, leaves gaps on the inside |
| 9 | Okami | The cop, the champion, hunts you | Near perfect | Aggressive and near perfect |

No driver is better at everything: Inazuma is weak in drift races but dangerous in the elimination, Hagane the opposite.

## 4. Modes on the four maps

The four maps all get the same modes. Every race is **3 laps**, a duel **2** (Raseel, 2026-12-19, all maps). **No traffic** in any race (the parking lot's and airport's traffic is removed in race modes).

| Mode | What it is |
|---|---|
| **Time attack** | Built. Beat the clock, with your ghost and medals per car. |
| **Drift race** | 4 cars including you, 3 laps. The winner has the most drift points, not the first over the line. |
| **Drift duel** | You against one rival, 3 laps, most drift points wins. Win and you get their car. |
| **Elimination** | The only real race (first over the line). 5 cars including you. |
| **Ghost race** | Later, needs online: race other players' best runs. |

**Removed or set aside:**
- The plain race mode is removed: elimination is the real race.
- Pursuit is **not** on the maps (open road only, see section 7).
- On hold, don't bring up unless Raseel asks: clipping points mode, traffic drift, tandem battle.

## 5. The ladder on each map

Maps open **in order**: 1 city, 2 airport, 3 parking lot, 4 winter, then new maps and variants. The order also sets how strong the rivals are.

On each map, in order:
1. **Time attack:** get **any 3 medals**, with any cars.
2. **Drift race:** finish **1st on points** to open the duel.
3. **Drift duel:** against the car **one place above your best car**. Win and you get it.
4. **Elimination:** **finish 1st or 2nd** to open the next map.

**Why this order (the path we took):**
- First idea: time attack → race → duel, with the duel against a strong car from the race. Problem: winning a high car would skip cars on the ladder.
- Fix 1: the duel is always against the next car up, so no car can be skipped.
- Problem 2: you might beat #5 Tsuki in the race, then duel the weaker #2 Doro, which feels like a step down.
- Fix 2 (Raseel's idea): put the duel before any real race. The drift race comes first so the player still gets a race feel. Because it's about points, the duel is about points too. The real race (elimination) moves to the end as the finale, with no car prize after it.

**Who is in the races:**
- Fields are the cars around the player's level, never the same car twice. If your car would be in the field, the next car fills its place.
- Example on the city map: elimination = you + #2 Doro, #3 Inazuma, #4 Kaze, #5 Tsuki.
- On later maps the weaker cars drop out and stronger ones come in.

**Which car each map's duel gives (starting with #1 Kumo):**

| Map | Duel against |
|---|---|
| 1 City | #2 Doro |
| 2 Airport | #3 Inazuma |
| 3 Parking lot | #4 Kaze |
| 4 Winter | #5 Tsuki |
| 5 to 8 (new maps or variants) | #6 Hagane, #7 Hayate, #8 Nishiki, #9 Okami |

## 6. Mode details

### Duel (build this first)
- **The start:** side by side, heading up the screen, 3-2-1 countdown. You drive any car you own.
- **The race:** 2 laps (Raseel, 2026-12-19; it was 3), the first over the line wins. The same gates as time attack catch shortcuts.
- **Contact:** the cars really bump; nothing is deducted.
- **On screen:** 1st or 2nd and the gap in seconds, the lap, the rival's name at the screen edge when it's off screen, and its engine heard from where it is.
- **The result:** win and the car is yours, and the elimination opens; lose and you can hold to try again straight away. After winning, the duel stays open for rematches.
- **The rival driver:**
  - the same car physics as the player, but with lighter hands: it asks for just the angle a bend needs (since 2026-12-19; holding a side like the player made it wiggle);
  - follows one way round, made once per map (tools/race_path.py, lines/<map>/path.json), the same for every car;
  - its style comes from the driver table.
- **Racing-line bot:** a dedicated bot for making racing lines. You give it any car and it drives with that car's driver personality.
- **Build steps** (each shown to Raseel before the next):
  1. the racing line for the city (**worked out 2026-12-19**, pictures in docs/duel; waiting for Raseel);
  2. the rival drives the city lap alone, Raseel watches (**built 2026-12-19**: settings, "watch a rival drive the city"; Raseel: not bad, but it wobbles before a drift like a bot; steadier hands built the same day, **approved**);
  3. per-driver styles (Doro's wide wild angles against Inazuma's tight shallow line): **the Doro's is built 2026-12-19**; the other eight wait until the races need them (Raseel: "just the Doro, then build the duel");
  4. the duel: first built with drift points (2026-12-19) and played by Raseel, then **turned into a race the same day**; waiting for Raseel;
  5. contact: the cars bump (**built 2026-12-19**: by their outlines and weights, nothing deducted, the rival drives round you); waiting for Raseel;
  6. winning the car (**built 2026-12-19**: you start with the Kumo, beating the Doro wins it, the rest are locked until their duels exist; "unlock everything" in the settings opens them, and every map and race, for testing); retry is in; it opens with 3 medals.

### Drift race (set aside: section 0)
- 4 cars including you, 3 laps, most drift points wins.
- Contact costs points and breaks the combo, as in the duel.
- 1st place opens the duel.

### Elimination
- 5 cars, 3 laps.
- Last place is knocked out at the end of laps 1 and 2. Lap 3 is the final with 3 cars.
- **1st or 2nd opens the next map** (Raseel, 2026-12-19; it was 1st only). The best place is saved ([knockout] <map>).
- **Built on the city 2026-12-19** (scripts/race.gd, which also runs the duel); waiting for Raseel. Opened by winning the duel.
- **Built on the airport 2026-12-19:** duel against the Inazuma; elimination against the Inazuma, Kaze, Tsuki and Hagane (your own car is left out and the Hayate comes in). No traffic, and nobody crosses the road. Raseel: "its good".
- **Built on the parking lot 2026-12-19:** duel against the Kaze S2; elimination against the Kaze, Tsuki, Hagane and Hayate (the Nishiki comes in for your own car). Nobody pulls out of a bay or crosses the road. Waiting for Raseel.
- **Built in the winter village 2026-12-19:** duel against the Tsuki; elimination against the Tsuki, Hagane, Hayate and Nishiki (the Okami comes in for your own car). The rivals have the same snow, slush and ice as the player: they brake earlier, hang out further and throw it up. They count your laps as 2 s slower here. Round 1 now has all its races. Waiting for Raseel.

### The rival driver is shared
The drift race, drift duel, elimination and Escape (open road) all use the same rival driver. That's why the duel is built first.

## 7. The open road

The open road is the exception to the map ladder:
- **Free run:** the current endless run. With confetti gone it earns nothing, so it's just a drive for when you're bored (best scores and distances only).
- **Checkpoint rush:** the timer version. Reach each checkpoint before time runs out; each one adds time. Checkpoints sit on the road's own bends. The next one must always be easy to find without the old red arrow. Details later.
- **Escape:** Okami, the cop, chases you down the endless road until it catches you. It uses the shared rival driver. Details later.
- Considered and **not chosen**: stage, unbroken chain, keep moving.

## 8. Later list

- Map variants and new maps (section 2), needed for cars #6 to #9.
- Per-car medals on every map, plus a very hard top medal (agreed).
- A daily road on the open road (the same generated road for everyone each day), and a weekly challenge on one map (set car, route and conditions).
- Ghost race against other players (needs online).
- What's left to do after the last map.
- Checkpoint rush and Escape in detail.
- Maybe driver speech lines, and drivers remembering the player.

## 9. Order of work

1. Unlock all cars, and remove confetti and car prices. **Built 2026-12-19.**
2. The duel on the city (build steps in section 6).
3. Elimination on the city.
4. The map ladder (opening modes and maps in order). **Built 2026-12-19.**
5. The other three maps, then round two of all four.
6. Open road: checkpoint rush, then Escape.
