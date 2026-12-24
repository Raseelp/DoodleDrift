# Plan B: the open road and the police (to-do items 4, 4a, 5 "right after")

> **Last step of every item (Raseel, 2026-12-22):** once built, it goes to the performance chat
> (local_b6887990-57de-40ef-a27a-6294f087d8ed). If it doesn't meet the performance rules, it's changed there. An item is
> finished only after that.


Written 2026-12-22, read-only, while the 60 FPS session works on branch `perf-60fps`. Nothing in the project was changed.
For Raseel, and for the session that builds it later. Plain words. Raseel decides the doubts at the end of each part.

Read before building: docs/TODO.md, docs/checkpoint-rush-plan.md, -round2-plan.md, -round3.md, docs/street-world-plan.md,
docs/modes-plan.md (sections 3, 6, 7), docs/perf-60fps-plan.md (sections 4a and 7), and this file.

---

## 0. The four items, and how they hang together

| # | Item | What it is |
|---|---|---|
| 1 | A fuller open road (part 2) | More, and livelier, things beside the road; the town fuller; things borrowed from the four maps; new kinds of hills |
| 2 | Police pursuit, as an event | Inside the checkpoint rush: some stretches, the Okami chases you to the next station instead of a duel or race |
| 3 | Police chase, as a mode | Its own page in the arcade (the redesign planned it under "coming soon") |
| 4 | Escape | Okami the cop chases you down the endless road until it catches you (docs/modes-plan.md section 7) |

**3 and 4 are the same thing.** The modes plan calls it "Escape"; the redesign named it "police chase" (handover:
"police chase rather than police pursuit"). I plan **one arcade mode, shown as "police chase"**, which is the Escape
idea: the Okami chases you on the open road until it catches you. (Doubt C1 if Raseel meant two different modes.)

**One police brain, shared by 2 and 3/4.** A new `scripts/police.gd` (the chase, the "caught" meter, the siren) and
`scripts/cop_driver.gd` (its hands on the road). The mode uses it at full strength the whole run; the rush event uses
it for one stretch, a little weaker. Built once, tuned with two sets of numbers.

It stands on what exists:
- **Hands:** `rush_driver.gd` (extends `driver.gd`) already drives a car along the open road as it is laid, learning it
  from `rush_road.gd` `par` (a clean drive's time to every road point). The cop's hands extend it.
- **Body, marks, smoke, engine, light bar:** `rival.gd` `dress()` already draws any car, and already draws the Okami's
  light bar (`Siren.road`, `Siren.lamps` in `_draw_car`, line ~253) because `CARS["shelby"]` has `"siren": true`.
- **Contact:** `rush_rival.gd` `_touch()` pushes two cars apart and trades speed. No spin anywhere.
- **The cop is already held back for this:** `rush_rival.gd` `POLICE := "shelby"`, never drawn as a rival.

**The old spinning crash physics never come back** (removed 2026-12-19, memory). For the police that means:
- being caught ends the run with `rush.gd` `_over(why, false)`: `hard = false` sets no `spin`;
- the cop never does a spinning "PIT" move; contact goes only through the existing `_touch()`, which changes speed and
  `shove`, never `slip_v` or `spin`;
- nothing new adds any turning force on a crash.

**Licence warning (Okami).** The Okami is the Shelby GT500 Patrol model by Ddiaz Design, licence CC-BY-NC-SA-4.0
(non-commercial). Credits say "Inazuma and Okami: by Ddiaz Design". On 2026-12-21 Raseel said they are getting a licence
from the creator. Items 2, 3 and 4 are built **around** this car, so: keep the police car's id in one place
(`police.gd` `CAR := "shelby"`, and `rush_rival.gd` `POLICE` reads it), make no art that only works with this model
(the menu picture can be redrawn from the game), and before any release or sale, check that the licence has
arrived, or swap the police car for one of our own (tools/make_car.gd can make a patrol car).

**Build order I recommend:**
1. **The police brain and the police chase mode** (items 3 + 4). Raseel asked for the chase "right after the
   redesign". It is mostly new files, so it barely touches what `perf-60fps` is changing (rush.gd, rush_rival.gd,
   rush_road.gd are not changed on that branch; front.gd, rival.gd and rush_gauge.gd are, by a few lines).
2. **The pursuit event in the rush** (item 2): small once the brain exists.
3. **The fuller open road** (item 1), last: it lives in street.gd, depth.gd, towers.gd, spectators.gd and the
   mountains, which the 60 FPS work is changing right now (street building budget, tiles), and it needs the frame time
   that work frees up. Build it on the merged result, after measuring.
Everything starts only after `perf-60fps` is finished and merged, on a new branch made from that.

**Before any of it:** small groundwork in rush.gd so a mode can reuse it (section 3.2 part P1).

---

## 1. Shared things for testing (all four items)

- **Test scenes:** at the project root, named `zz_<item>_<what>.tscn` + `.gd` (for example `zz_chase_bot.tscn`). Do NOT
  touch `zz_cnt.gd` / `zz_cnt.tscn`: they belong to the 60 FPS session. Delete your own zz_ files at the end of each
  part, and any pictures in tools_tmp/ you made. No test folder left behind.
- **Run hidden and muted:** `python tools/hidden.py 300 C:/Users/rasee/Desktop/Godot/Godot_v4.7.2-stable_win64_console.exe --path . res://zz_x.tscn --audio-driver Dummy`
  (a desktop of its own, never seen). Logic-only runs may add `--headless --fixed-fps 60`. Pictures need a windowed run
  (in headless, `frame_post_draw` never comes).
- **Starting a mode from a test:** as `zz_cnt.gd` does: make `main.gd`, wait for the home page, call
  `m.start_map("chase")` (or `"rush"`), wait for `state == "play"`.
- **Robot driver:** a zz_ helper that sets `held_side` from the angle between the car and a road point ~120 px ahead
  (`g.road[g.progress_i + 15]`). Plus the messy drivers from memory ("test like a real player"): one that never steers,
  one that stands still, one that does donuts at the start, one that hits walls, one that goes off the road, one that
  pauses and leaves the app mid-chase.
- **Frame time:** the FPS meter's frame report (`ui/fps_meter.gd`, FPSPARTS lines) and the timers the 60 FPS work
  added. Report ms per part before and after.
- **Never** install on or run anything on Raseel's phone without their yes. `tools/perf/route.sh` installs: only with a yes.
- Keep each test round to about 5 minutes.

---

## 2. The police brain (shared): `police.gd` and `cop_driver.gd`

### What it does
One police car, the Okami, light bar flashing, siren on. It follows you along the road. Far behind, it drives its best
line, quicker than you. Close, it matches your speed and closes in, moving into your lane to bump you and box you
in. If it sits on your tail while you are slow, or pins you against a wall, a **caught** meter fills. Full: caught.
Pull away and the meter drains.

### Files and functions
- **`scripts/cop_driver.gd`** (`extends "res://scripts/rush_driver.gd"`):
  - `learn()` as the parent, with the car numbers given by police.gd.
  - `chase(player_len, player_wide, player_speed, delta)`: sets `ease`, `lane_to` and `held_to` (fields `driver.gd` already uses in `step()`):
    - gap = your road length − `at_length()`.
    - gap > `FAR_GAP` (1300 px): `ease = PUSH` (e.g. 1.12); line in the middle.
    - `CLOSE` (250) < gap < 1300: `ease` from `PUSH` down to 1.0; it follows its own drift line (`_drifts`, already there).
    - 0 < gap < 250: `held_to = your speed + CLOSE_IN` (30 px/s); `lane_to` moves to your `wide()`, so its nose lines up
      behind yours; under `BUMP` (90 px) it keeps pushing in.
    - gap < 0 (it has passed you, for example after you hit a wall): `held_to = your speed − 40`, `lane_to` = your lane:
      it blocks in front of you instead of driving off.
    - You stopped (speed < 40): `held_to` drops to 0 at 70 px behind you, so it stops on your bumper and does not drive
      through you.
  - It does not call `mind()` for your car (it wants to touch you); it still calls it for other rush cars.
- **`scripts/police.gd`** (`extends RefCounted`): one chase.
  - `const CAR := "shelby"` (the only place the police car is named; `rush_rival.gd` `POLICE` reads it).
  - `const STRENGTH := {"mode": {...}, "event": {...}}`: the car numbers over yours (like `rush_rival.gd` `BETTER`) and
    how they grow with time (mode: `SPEED` ×0.97 at the start up to ×1.06 after 6 minutes; event: ×0.96 to ×1.02).
  - `start(at_len, side_offset, wait)`: makes the car like `rush_rival.gd` `_put()` does (a `Rival` with
    `dress(hd, 0.7)` and a `cop_driver` as `at`), standing, siren lit, waits `wait` seconds after you drive off.
  - `step(delta)`: grows its road (`hands.grow()`), calls `chase()`, `car.step()`, `car.drift_on()`, `_touch()`
    (call `rush_rival._touch` or move that function into a small shared helper; same numbers, no spin), the meter, the
    siren sound, and the "put back" rule below.
  - **Caught meter** `caught` 0..1: rises over `FILL_SLOW` (2.0 s) while it is within 110 px behind or alongside you
    and you are not faster than it by more than 10 px/s; over `FILL_PINNED` (0.8 s) when you are under 60 px/s (stopped,
    against a wall, off the road); drains over `DRAIN` (3.0 s) when it is not near. Full: `caught_cb.call()`.
  - **Too far behind:** never jumps while it can be seen (`rush_rival.gd` `_in_view()`). In the mode: more than
    `FAR_GAP` behind and out of view for 1.5 s → put back 1000 px behind you, out of view, at your speed (it never gives up).
    In the event: out of view and more than 1300 px behind for 3 s → "lost him".
  - Its road must stay in memory: `drift.gd` `_track()` keeps about 180 points (≈1440 px) behind you, so "put back" is
    never further than 1100 px behind.
  - `leave()`: as `rush_rival.gd` `_off()`: the car leaves, its marks stay until the paper goes.
  - **Siren sound:** an `AudioStreamPlayer2D` on the car, looped, louder near, pitch a little up as it closes and down as
    it falls back. Needs a free police siren recording (wail and yelp), CC0, from BigSoundBank or freesound
    (downloads are allowed in this project; licence must allow a sold game; add to sounds/CREDITS.txt).
    The airport's `sounds/amb/siren.ogg` is a fire engine: not used.
  - **At night:** its light bar lights the road. Add the car to `night.cars` (rush.gd `_sky()` builds that list: add
    the police car) for headlights, and one red-or-blue spot a frame in `night.gd` `_draw_light` at the light bar,
    following `Siren.beat()`.

### Done means
- [ ] In a test, the cop starts behind, catches a robot driver who drives at 90% of its par, and the meter fills only
  when it is on the tail.
- [ ] It never drives through your car (checked frame by frame in pictures: outlines never overlap more than the
  6 px `_touch` allows for a frame).
- [ ] A driver who stands still is caught in about 1 s once it arrives; one who drives clean at par is not caught in 3 minutes (mode numbers at the start).
- [ ] It never appears or vanishes in view (the frozen-rival lesson: check what is drawn, not only positions).
- [ ] No `spin` is set anywhere by the police code (grep), and the car never turns on its own at a catch.
- [ ] The police car's id is written in one place only.

---

## 3. Items 3 + 4: the police chase mode ("Escape")

### 3.1 What the player sees and does
- Arcade page 3, **police chase**, after free run and checkpoint rush: the open road picture with the Okami behind
  your car, siren lit; one tall row "the open road"; a still drawing and words like the other arcade pages, for example
  "The Okami is on your tail. Keep away from it for as long as you can." Best: metres, with this car.
- Hold "drive": the run starts in town, as the rush does. The Okami stands behind you, lights flashing. 2.5 s after you
  pull away its siren starts and it comes.
- The road is the rush's road: the five places one after another, the day going by, rain and mist, red lines on every
  edge. No petrol, no stations, no rivals.
- At the bottom middle (where the rush's petrol gauge is): how far behind the Okami is ("84 m") and the caught meter as
  a ring in red and blue. A small siren icon at the screen's edge points to it while it is out of view.
- It gets quicker over the minutes. Clean driving keeps you ahead; a wall, a slow spin-out of your own, or going off the
  line lets it catch up.
- Caught: the run is over ("caught"). Over a red line or off the road: over too, as in the rush. The end page: metres,
  time, the whole road as a line (as `rush_note.gd` draws it) with where it caught you, the best.
- The music changes to the chase music (rush_heat.gd's race tunes) while it is near; the view pulls back a little
  (`rush_heat.gd` `zoom`).

### 3.2 How it fits, and the parts in order

**P1. Let rush.gd be reused (groundwork, small).**
`rush.gd` `WITH` is a const: a mode built on it can't switch parts off. Add `func on(k: String) -> bool: return WITH.get(k, false)`
to rush.gd, and change the 26 reads `WITH[...]` / `g.WITH[...]` in rush.gd, rush_gauge.gd, rush_heat.gd, rush_note.gd,
rush_rival.gd, rush_road.gd, rush_sky.gd, rush_stations.gd, rush_stop.gd to `on(...)` / `g.on(...)`. Add two keys:
`"stations": true` and `"fuel": true`.
- rush.gd `_grow_road()`: when `plan.station_due()` and not `on("stations")`: no station; call `plan.next_place()` and
  set `plan.par0` to the end of `par` (the place still changes every stretch).
- rush.gd `_drive()`: skip the petrol lines when not `on("fuel")`.
- Done means: with every key true, the rush plays exactly as before (same robot drive, same station count and
  metres); nothing else changes.

**P2. `scripts/escape.gd`** (`extends "res://scripts/rush.gd"`), the mode itself.
- `const WITH_CHASE := {...}` and `func on(k)` returning: stations, fuel, stop, notes, signs, mileage, cans, rival,
  rails off; in_town, night, weather, thunder, slippery, red_lines, race_music, race_view, strokes, wind, race_engine
  on; `continue` follows rush.gd's (testing only, off before release).
- `var police: Police`; made in `_ready()` after super; `start(at = your length − 260, beside, wait 2.5)`.
- `_process()`: `police.step(delta)` while state is "play".
- `_draw_hud()`: its own small file `scripts/chase_gauge.gd` (gap, meter ring, siren tag at the edge; Lino blocks
  like `rush_gauge.gd`, same place and size `ROOM`, so nothing moves on screen). Keep `rush_gauge.gd` `_sky` (sun,
  moon, weather) over it if `sky_picture`.
- `_heat`: `rush_heat.gd` `step()` asks `g.rival.racing()`; change it to ask `g.chasing()` (rush.gd: rival racing;
  escape.gd: police within 900 px).
- `pause_stats()`: metres, time, "Okami 84 m".
- `_over()`: as rush.gd's, but saves `[chase] metres_<car>` and `time_<car>`, writes the end page with "caught".
  Caught uses `_over("caught", false)`: no spin.
- `_exit_tree()`: `police.leave()`.
- Done means: a robot run starts, the cop comes, the meter works, caught ends the run, retry (main.gd `_again`) works,
  home works, the best is saved per car.

**P3. Wiring into the menu.**
- `main.gd` `start_map()`: the script map gets `"chase": "escape"`; the "a new road each time" branch becomes
  `event in ["rush", "chase"]`; line ~288 (`EARLY` prepare) gets `"chase"` too.
- `home_menu.gd`: open road `"modes": ["endless", "rush", "chase"]`; `MODES["chase"] = {"name": "Police chase", "lines": [...]}`.
- `ui/front.gd`:
  - `ARC_PAGES` third entry `{"id": "chase", "name": "police chase", "modes": ["chase"], "map": "open_road", "mi": 2, "pic": "res://art/ui/maps/m_chase.webp", "kit": "open_road", "desc": "..."}` behind a new `const CHASE := true`.
  - line ~166: `clampi(HomeMenu.mode_i, 0, 1)` must become `0, ARC_PAGES.size() - 1` (today it would never open page 3).
  - `_open()`: add `"chase"` (see doubt C3 about a lock).
  - the name block's best (as `_stations()` does for the rush): best metres from `[chase]`.
  - `_desc_pic` still drawing for it: the road as a line, your car, the Okami behind with its light bar.
- The page picture `art/ui/maps/m_chase.webp`: taken from a real chase road in the game, as `m_rush_run.webp` was.
- `rush_note.gd`: a chase end page, either a subclass `chase_note.gd` or a switch on `g.event == "chase"`: metres as the
  big number (no stations), the line, a mark where it caught you.
- Done means: page 3 swipes like the others at 540x1204, 540x960, 768x1024; arrows, dots and the fixed button work;
  coming back from a chase opens the arcade on page 3.

**P4. Tuning.** The robot driver at three skills (clean at par, 95%, messy) in three cars (Datsun, Mustang, Shelby
not allowed: see C4). Goal for Raseel to try: a clean robot lasts 3 to 6 minutes, a messy one under 1 minute.
Numbers to turn: `police.gd` `STRENGTH["mode"]`, `FILL_SLOW`, `FILL_PINNED`, `DRAIN`, `cop_driver.gd` `PUSH`, `CLOSE_IN`.

**P5. Review, our bug pass, release build** (Raseel's standing rules).

### Switches
`front.gd CHASE` (the page), `escape.gd WITH_CHASE` (every part), `police.gd` `SIREN_SOUND`, `NIGHT_GLOW`, `BUMP_IN`
(moving into your lane), `BLOCK_AHEAD` (blocking when it has passed you). Each can be false alone.

### 3.3 Cost on a vivo T1
- Measured base (perf plan section 1): free run and checkpoint rush already run at 60 on the phone (main thread 70-76%).
  The heaviest open-road case today is the rush's six-car race.
- One police car is one rival: from the pack measurements (4 rivals: driving about 1.5 ms, effects about 2.1 ms on the
  phone) one car is about 0.4 ms driving + 0.5 ms smoke and marks, plus about 10-15 draw calls (body, marks, haze, the
  light bar's glows). The siren sound and one night spot: next to nothing.
- So the chase costs much less than a rush race, which already runs. Expect it to hold 60 if the rush does. Use the
  60 FPS work's lighter effects (`fx_light.gd`) and rival smoke density for the cop.
- Can't be measured without the phone: say so in the report; ask Raseel before any phone run.

### 3.4 How to test
- `zz_chase_bot.tscn`: start "chase", robot driver, 3 minutes at `--fixed-fps 60`; log gap, meter, caught time, frame ms.
- `zz_chase_messy.tscn`: one run each: stands still at the start (caught soon after it arrives, no overlap), donuts,
  drives into a wall and stays, goes off the road, pauses mid-chase and resumes, leaves the app (focus out) mid-chase,
  retry three times in a row (memory, nodes and sounds do not grow: count nodes and the siren players).
- `zz_chase_pics.tscn` (windowed, hidden): pictures every 0.5 s while it is close, at day and night, in rain; check
  the light bar, its glow, it never overlapping you, nothing popping in.
- Every place: force each with `Street.force` (downtown, docks, highway, pass, industrial).
- Screens: 540x1204, 540x960 (short), 768x1024 (tablet): the meter, the tag and the pause button never overlap.
- The rush and free run after P1: one robot drive each, same as before.

### 3.5 Risks
- **The licence** (above). Biggest risk for selling.
- Rubber banding feels unfair if seen: never move it in view; all jumps happen out of view and behind.
- It may stack on you or wedge you against a wall forever: the "stops on your bumper" rule, and a test for it.
- Its road behind you is dropped by `_track()`: if it ever falls further than that, `learn()` has no road. The put-back
  rule must keep it inside 1100 px.
- A slippery road: give the cop the same wet road (`g.sky.slip(h.hd, dry)`, as rush_rival.gd does), or rain makes it
  unfair.
- P1 touches files the 60 FPS branch also touches (rush_gauge.gd): do it after that branch is merged.

### 3.6 Doubts for Raseel (my pick first)
- **C1. One mode or two?** A: "police chase" in the arcade IS the Escape idea, one mode (pick). B: two modes: a "police
  chase" with ordinary patrol cars and roadblocks, and "Escape" with only the Okami. B needs new police cars (only the
  Okami exists) and more work.
- **C2. How does it end?** A: only when caught (as the modes plan says), best = metres (pick). B: you can also win by
  getting a set distance away and keeping it for 10 s. C: a time limit to survive (medals at 2, 4, 6 minutes).
- **C3. Is it locked?** A: open from the start, like free run and the rush (pick: the arcade has no locks today). B:
  opened by winning the city's duel (the designer's pick). C: opened by reaching 5 stations in the rush.
- **C4. Driving the Okami yourself in a police chase?** A: not allowed: the row says "the Okami is the police" and asks
  you to choose another car (pick). B: allowed, both cars are the Okami.
- **C5. Points for style?** The rewards notes had "escaped with style (drift points while being chased)". A: not now (pick). B: drift points counted during the chase and shown at the end.
- **C6. Until the chase is built, show a "coming soon" page for it in the arcade?** Today there is none ("no page until it exists", feedback-round-1). A: no, it comes with the mode (pick). B: a locked page now.

---

## 4. Item 2: the police pursuit as an event in the checkpoint rush

### 4.1 What the player sees and does
- Now and then, instead of a duel or a six-car race, a **police** stretch. At the station before, the small mark under
  the distance tag says **police** (red and blue instead of red).
- At that station, while the tank fills, the Okami pulls in behind you at the pumps (where a beaten duel car parks).
  As you drive out its siren starts and it follows.
- Reach the next station before the caught meter fills, or lose it (far behind and out of sight for 3 s): **+20%**
  petrol at the next station, like a won duel ("escaped" on the card over the gauge).
- Caught: a **fine**, 25% of the tank at once; the Okami switches its siren off, falls back and leaves. The run goes on
  (the empty tank may still end it).
- While it chases: the chase music, the view back a little, strokes and wind, as in a duel (rush_heat.gd).

### 4.2 How it fits, and the parts in order
**E1. The draw.** `rush_rival.gd` `settle()`: with `g.on("police")` (a new key in rush.gd `WITH`), the bag becomes
`["duel", "duel", "race", "police"]` mixed (the race kept off narrow roads as now; police can be anywhere: one car).
Never before stretch `FIRST_POLICE` (4). The rule "nothing special back to back" stays. `rush_road.gd` `_weight()`
already keeps the loop away while an event is on: add "police" there automatically (it checks `event_at(stretch) != ""`).
- Done means: over 30 forced stretches (`rush_rival.force`), the kinds come in the right share and order rules.

**E2. `scripts/rush_police.gd`** (the event; uses `police.gd` with `STRENGTH["event"]`).
- `rush_rival.gd` `at_station()`: if `kind == "police"`: `police_ev.at_station(st)` puts the Okami at the park spot
  (`PARK_X`, `_park()` style, standing, lights on); `ran = true`, `against = "Okami"`.
- Starts when the stop hands the car back (`rush_stop.gd` phase over, the car `TO` 385 px past the pumps) plus 1.5 s.
- `rush_rival.gd` `step()`: steps it. `racing()` is true while it chases (so rush_heat.gd works unchanged).
- `rush_rival.gd` `result(st)`: `{"kind": "police", "won": escaped, "more": 0.2 if escaped else 0.0, ...}`; the
  station fill already reads `more` (`rush_stop.gd` line ~70: `full = 1.0 + more`).
- Caught: `g.fuel = maxf(0.001, g.fuel - FINE)`, `gauge.swing` as for a barrier, then it drops back and is taken away
  out of view. Lost: the same leaving, with the prize kept for the station.
- Night: `rush.gd` `_sky()` adds it to `night.cars`.
- Done means: escaped, lost and caught each end cleanly; the next stretch is ordinary; the station card says which.

**E3. What it shows.**
- `rush_gauge.gd` `_tag()`: the "police" mark (red and blue block, siren icon); while it chases, the caught meter as a
  thin ring round the petrol dial (no new place on the screen).
- `rush_gauge.gd` `_race_card()`: a police card ("Okami", the meter, "+20%"), `_result()`: "escaped" / "caught, −25%".
- `rush_notes.gd` (the paper at the station): the stretch written as "chased by the Okami, escaped".

**E4. Tuning.** Event numbers easier than the mode: a clean robot should escape about 7 times in 10, a messy one 3 in 10.

### Switches
`rush.gd` `WITH["police"]` (the whole event), `rush_police.gd` `FINE` (0 = no fine), `PRIZE`, `FIRST_POLICE`, and the
police.gd switches from section 2.

### 4.3 Cost on a vivo T1
One car for one stretch: about the cost of a duel (~1 ms main thread, +10-15 draw calls), well under a six-car race.
No new cost on other stretches. The siren sound is one player.

### 4.4 How to test
- `zz_rush_police.tscn`: `rush_rival.force = "police"`, robot driver; 10 stretches; log escaped / lost / caught, fuel
  before and after, card text; frame ms.
- Messy: stand still at the pumps after the stop (it must not push you while the stop has the car), crash just after
  the station, run dry during the chase (out of petrol ends the run, the cop just stops behind you: no extra meter
  fill after the end), "continue" after being caught and after running dry, pause and leave the app mid-chase.
- All rush switches off one at a time with police on, and police off: the rush as before.
- Pictures at the station (the Okami parked, not inside your car or the pumps) by day and night.

### 4.5 Risks
- The stop (`rush_stop.gd`) drives your car by itself: the cop must not touch you or move until the stop hands the
  car back. `_touch()` already only runs in `state == "play"`; check it.
- A fine that empties the tank feels like a double punishment: the fine never takes it below 10% (doubt P2).
- Two things want the bottom middle (meter and gauge): keep the meter as a ring on the gauge.

### 4.6 Doubts for Raseel (my pick first)
- **P1. How often?** A: one in four events (duel, duel, race, police) (pick). B: one in three. C: only from station 6.
- **P2. Caught means?** A: a fine of 25% of the tank, never below 10%, the run goes on (pick). B: the run is over.
  C: a forced stop of 3 s (pulled over), no fine.
- **P3. Escaping pays?** A: +20% at the next station, like a duel (pick). B: +30% like winning a race.
- **P4. Can you lose it early** (far behind and out of sight for 3 s)? A: yes, it counts as escaped (pick). B: only by reaching the station.

---

## 5. Item 1: part 2, a fuller open road

### 5.1 What the player sees
The open road (free run and the rush, both use `street.gd`) gets busier and more alive, still pencil with a few
coloured-pencil touches (approved 2026-11-26), still one road line:
- **Things that move** beside the road, near you: a train running along the railway lines, boats under way at the
  docks, a plane taking off or landing at a highway airport, a helicopter crossing over with its shadow, birds lifting
  off fields as you pass, a tractor working a field with dust behind it, wind turbines turning on farmland, smoke rising
  from factory chimneys and farmhouses, flags and washing flapping, more walkers in town with dogs and bikes.
- **A fuller town** with things borrowed from the maps: a market row of stalls (parking lot), a funfair with a turning
  big wheel (parking lot), a burger drive-through, a bus station (parking lot), a drive-in cinema, caravans, a
  playground, a hotel; from the city on match day, crowds walking to a stadium; from the airport, planes and helicopters.
- **Suburbs**, a new place between town and country: houses with gardens, a school with a playing field, a church,
  allotments, kids on bikes, parked cars. Its road: gentle street corners.
- **New kinds of hills:** rolling downs on the highway (low green hills, fields draped over them, hedges following the
  slope, sheep); tea or rice terraces stepping down slopes in the pass; red rock crags and mesas with layer lines;
  snow on the high ridges (from the winter village's look); wooded hills covered in tree tops.
- **Fuller docks:** a fishing harbour (nets, crates, gulls), a lighthouse on a breakwater, a ferry coming in.

### 5.2 How it fits (what exists)
- `street.gd`: `DISTRICTS` (road and street per place), `MIXES` (what fills a plot), `LANDMARKS`, `_plots()`, `_fill()`,
  `_lay()`, `_landmark_try()`, `_railway()`, `_sea()`/`_harbour()`, `_furniture()`; everything static is baked into tiles
  (`_bake`, `_bake_tile`, `_paint_queue`) within a time budget a frame (`_work`, `BUDGET_US`); `_spills()` throws away any
  drawing that reaches the road; `HARD` plots give red edges.
- Kits: `street_kit.gd` (downtown), `street_kit2.gd`, `street_kit3.gd` (farmland, boats), `street_kit4.gd` (homes,
  warehouses, factories, railway, stations, `train()`), `traffic_kit.gd` (everyday cars, any direction).
- `towers.gd` (things that stand up), `spectators.gd` (crowds and walkers, drawn near the car only, `NEAR_LIST`),
  `roadside.gd` (what you can knock flying), `night.gd` (lamps, lit panes, light picture).
- Hills: `depth.gd` `AMPS` (ground height per place: town 0, highway 70, pass 150) and `mountains.gd` (the pass's drawn
  mountains: contours, hachures, scrub; built a few columns a frame; only in "pass").
- The rush's places: `rush_road.gd` `PLACES` and `KINDS` (five places, their bends and widths).
- The maps' drawings (mall_land.gd `_fair`, `_wheel_up`, `_spin_up`, `_market_row`, `_burger`, `_playground`,
  `_truck`; lot_land.gd `_bus_station`, `_drive_in`, `_caravans`, `_caravan`, `_hotel`, `_flagpole`; air_map.gd plane
  and helicopter, `_plane_sound`; mall_map.gd `_fly_birds`, the `moving` list of flags and balloons) are written for
  fixed map positions. They have to be **ported** into a plot kit that draws inside a plot's polygon, as Kit4 does.

### 5.3 Parts, in order
All behind switches in one new file `scripts/open_more.gd`: `const ON := {"life": true, "trains": true, "boats": true,
"planes": true, "heli": true, "birds": true, "tractors": true, "turbines": true, "smoke": true, "flags": true,
"walkers": true, "town_kit": true, "suburbs": true, "hills": true, "docks_more": true}`. Read by street.gd, mountains.gd,
depth.gd, rush_road.gd. All false = today's open road exactly.

**F0. Ask first** (the round-2 plan says "ask first, then plan"): show Raseel a sheet of pencil sketches of each new
thing and each hill kind (drawn by the game itself into pictures, in a zz_ scene), and let them strike what they don't
want. Then build only what is kept. Build the agreed drawings, never simpler stand-ins (memory).

**F1. Moving things layer** `scripts/roadside_life.gd` (one Node2D in the world, like spectators.gd):
- Things are registered by the street as it lays plots and lines (`add(kind, path or spot, end_len)`), pruned with the
  road (`prune(behind)`).
- Only those within about 1500 px of the car are moved and drawn; one draw per texture; a list rebuilt every 400 px as
  `spectators.gd` `NEAR_LIST` does.
- Trains: on runs from `_railway()`: every so often a train enters from out of view and runs the line, drawn as one
  textured strip (Kit4 `train()` baked once into a small picture per loco and coach); the standing station train stays.
- Boats: the small boats `_harbour()` draws "under way" become moving ones with a wake.
- Planes and helicopter: at highway airports a plane lands or takes off now and then, low over the road if the runway
  points at it (air_map's way, its sound heard from where it is); a helicopter crosses once in a while, its shadow on the ground.
- Birds: a flock on fields lifts as you come near (mall_map `_fly_birds`).
- Tractor: drives along a field's tramlines (Kit3 farmland knows them), dust behind.
- Turbines: a new standing thing on highway farmland, blades turning (one drawn blade set rotated).
- Smoke: puffs rising from factory chimneys and farm chimneys (a few drawn puffs, not tyre smoke).
- Flags, washing lines: flap as in mall_map's `moving`.
- Walkers: more in town and suburbs, some with dogs or bikes (spectators.gd kinds).
- At night: train windows, the plane's lights, the turbines' red tips (night.gd `lamp()`).
- Done means: each moves smoothly with no jump, appears and leaves out of view, and stops in a pause.

**F2. Town kit** `scripts/street_kit5.gd`: ports of market row, funfair with big wheel (turning: via F1), burger
drive-through, bus station, drive-in, caravans, playground, hotel; added to `MIXES["downtown"]` (and suburbs) as new
plot kinds with their share and gap; the big ones (funfair, bus station) as `LANDMARKS` instead, they need room.
Hard ones go into `HARD` (red edge rule). `_spills()` must pass for each.
- Done means: 20 town stretches: each kind appears, nothing on the road, no overlap, red edges right.

**F3. Suburbs** (a 6th place): `street.gd` `DISTRICTS["suburbs"]` (kerbs, pavements, centre line, side roads, gentle
corners), `MIXES["suburbs"]` (homes most, school, church, allotments, playground, shops), `LANDMARKS["suburbs"]`
(school field, church, railway); `rush_road.gd` `PLACES` + `KINDS["suburbs"]` (width about 0.9, square and zigzag
corners) and a station name list (rush_stations.gd / rush_sites.gd, the place's station drawing: a small forecourt);
night.gd lamps. In the free run, `next` entries in the other districts so it can follow downtown and the highway.
- Done means: free run and rush both reach it; the rush's place order rules still hold (no place twice in a row).

**F4. Hill kinds** (`mountains.gd` + `depth.gd`):
- A `look` per stretch picked from a deck per place: pass = classic, terraces, crags, snow, wooded; highway = downs
  (mountains.gd drawing turned on for the highway at low height, using its existing `AMPS` 70).
- The height pattern (`_mh`, depth's noise) stays the same for all, so pieces still meet without a seam; only the
  drawing changes: contour style, hatching, colour washes, and what is put on the slopes (terrace bands along the
  contours with rows of bushes, strata lines and scree, snow above a height with blue shading, tree tops, draped field
  patches and hedges).
- Between two looks, fade over `RAMP` (500 px) like the heights do.
- Colour: a little coloured pencil (green terraces, red rock, white and blue snow), the rest graphite.
- Done means: pictures of each look by day and night; no seam between pieces or looks; nothing drawn over the road,
  plots or rivers (mountains.gd's own rules).

**F5. Fuller docks:** fishing harbour plots, a lighthouse landmark on a breakwater at the docks' start or end
(`_last_quay` knows the ends), a ferry moving (F1).

**F6. Review, our bug pass, release build.**

### 5.4 Cost on a vivo T1 (do not plan against the 60 FPS work)
- Today free run and rush hold 60 on the phone (main thread 70-76%). The 60 FPS work is changing exactly this area:
  a lower building budget while driving (about 1.5 ms a frame), fixed-size tiles kept longer, pictures made at load.
  **Build part 2 on top of that, inside those budgets, and never raise them.**
- **Still things** (town kit, suburbs, hills, docks): no cost per frame beyond more baked tiles to draw (a few more
  draw calls and video memory). Their building goes through street.gd's budget: more to build means the road must be
  laid a little further ahead, not a bigger budget. Watch video memory (the docks peaked at 170-390 MB before).
- **Moving things:** a budget of at most **0.5 ms main thread and 10 draw calls on the phone** for all of F1 together
  (spectators cost about 1.4 ms on the phone today as a guide: so keep counts small, near the car only, one batch).
  Cap: 1 train, 2 boats, 1 plane, 1 helicopter, 1 flock, 2 tractors, 6 turbines, 6 smoke columns at once.
- **Hills:** drawn into the same meshes as today (vertex colours, no extra layer); building in the same small steps.
- Each part measured on the PC with the frame report before and after (FPSPARTS "street" and a new "life" row); on
  the phone only with Raseel's yes. If a part costs more than its share, it is made lighter or left off by its switch.

### 5.5 How to test
- `zz_road_more.tscn`: free run and rush, robot driver, `Street.force` each place, 2 minutes each; log frame ms
  (worst and over 12 ms), build ms a frame, video memory, nodes; pictures every 2 s (windowed, hidden).
- A check on every picture's drawing: nothing within the road edge (`_spills` count), nothing overlapping.
- What is left behind: stop for 30 s (things keep moving, nothing piles up), drive back and forth at a page edge, pause
  (all life holds still), leave the app, retry 3 times (no growth in nodes or memory).
- All switches false: compare a robot drive with today's (same pieces, same frame times).
- Night and rain on: lights of the new things.

### 5.6 Risks
- Frame time: the biggest risk; the open road has no spare time to waste. Strict budgets, measured, switches.
- Build stutters (laying more each piece): spread work, stay inside the budget, test the worst place (docks).
- Ported map drawings carry the maps' fixed sizes: each must be fitted to plots and checked with `_spills`.
- A 6th place changes the rush's place order and station names: check the rush rules and the free run's table.
- Video memory on a phone that already uses 650-870 MB in a race.
- Style: too much colour or too busy breaks the pencil look; that is why F0 asks first.

### 5.7 Doubts for Raseel (my pick first)
- **R1. Which new things?** A: show the sketch sheet first and strike what you don't want (pick). B: build all of the list.
- **R2. Suburbs as a 6th place?** A: yes, in free run and rush (pick). B: no, homes stay a part of downtown.
- **R3. Which hills?** A: downs, terraces, crags, snow, wooded (pick: all five, each a switch). B: only some.
- **R4. Snow on ridges always, or only on cold mornings in the rush?** A: only when it is cold (the rush's cold morning; in free run, now and then) (pick). B: always on the highest ridges.
- **R5. Free run too, or only the rush?** A: both (pick: they share street.gd). B: only the rush.
- **R6. Can the new moving things be knocked over** (walkers, bikes, as roadside.gd does with people)? A: walkers and bikes yes, trains, tractors and planes never touch the road (pick). B: none.

---

## 6. Summary of the order

1. Wait for `perf-60fps` to be finished and merged. New branch from it.
2. Section 2 (police brain) + section 3 (the police chase mode), parts P1 to P5. Raseel tries it on the phone.
3. Section 4 (the pursuit event in the rush), parts E1 to E4, then review and bug pass.
4. Section 5 (the fuller open road): F0 sketch sheet for Raseel's pick, then F1 to F6, measured part by part.
5. Each part: its own commit only when Raseel says yes; no push without a yes.

**Release list additions:** the Okami's licence (or a new police car of our own), the siren recording's credit,
`continue` off in both the rush and the chase.
