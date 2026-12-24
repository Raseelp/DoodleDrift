# Plan C: fire hydrants (9a) and the breaking car (9b)

> **Last step of every item (Raseel, 2026-12-22):** once built, it goes to the performance chat
> (local_b6887990-57de-40ef-a27a-6294f087d8ed). If it doesn't meet the performance rules, it's changed there. An item is
> finished only after that.


Written 2026-12-22 from a read-only look at the project (branch `perf-60fps`, nothing touched). Nothing here is built.
Build it only after the 60 FPS work is merged, and only after Raseel answers the doubts at the end.
Raseel's words for both items are in `docs/TODO.md` (9a, 9b). This plan follows them. Where it reads them a certain way,
the doubts at the end say so.

---

## 0. What the code does today (facts the plan rests on)

- **Cars are pictures, not live 3D.** Each car is a sheet of 64 pictures (8 x 8, 192 px each) in `cars/<name>.png`, picked by heading
  and turned the last few degrees (`drift.gd _draw_top`). The sheets come from `tools/render_cars.gd`. That tool renders
  the car's own 3D model (`cars/models/<id>.scn`) from 30 degrees off overhead.
- **Every car's 3D model already ships in the APK** (`cars/models/*.scn`, 140-650 KB each, 3.3 MB for all 9). The garage
  uses them for its live 3D close look (`showroom.gd`). All 9 are our own cars, built by `tools/make_car.gd`. They use
  `cars/ink_car.gdshader`, which has a fixed sun of its own and is unshaded. So a live render seen from the sheet's camera
  looks like the sheet.
- **The model is one mesh**: body, glass, lamps and wheels are joined together, with an ink outline as a second surface.
  `make_car.gd` already knows how to make a part that moves by itself: the Tsuki's pop-up lamps are `LampA`/`LampB` with
  a hinge, and `part_at` keeps the paint pattern lined up. `showroom.gd` expects `get_child(0)` to be the whole car
  (lines 627, 634).
- **A run that ends in a crash** exists only in the **free run** (the open road) and the **checkpoint rush**. In
  `drift.gd _move` the run ends when the car is fully over a red line ("Over the red line") or 170 px off the road
  ("Lost the road"). `rush.gd _over` handles the same two, plus endings that are not crashes (`hard = false`).
  The timed maps (city, airport, parking lot, winter village) **never end in a crash**: `timed_map._move` keeps
  `on_road = true`, and walls only knock the car (`_against`).
- **At a crash today** the car is set spinning: `spin = 9.0` (`drift.gd _crash`, `rush.gd _over`). That spin fades as
  `exp(-2t)` and the speed falls by 300 px/s² (`drift.gd` "crashed" state). `pause_note.gd` slows time to 0.3 over
  0.35 s and drains the colour over `CRASH_SLOW` = 1.3 s of real time. Then it freezes the tree and writes the run up.
  So about **0.5 s of game time** is seen in slow motion.
  (The spinning crash *physics* from 2026-12-19 is gone, and stays gone. This small spin is the older look and is still there.)
- **Roadside things** (`roadside.gd`): each standing thing is handed over by the maps as a `"stand"` job
  (`street_kit.gd Kit.stand(jobs, foot, h, draw_fn)`), drawn with the ink pen (`ink.gd`: `drum`, `upright`,
  `small_box`, ...). Small things are not solid. When hit, `_send` takes them out of the street's mesh and `_launch`
  flies them as a body with spin and bounces. `put_back()` stands them all up again for a new run. A bin is
  `Kit.bin` (a `pen.drum`). Hydrants fit the same path.
- **Winter village** is different: it is painted in coloured pencil by Python (`docs/style/concepts/source/lap_*.py`,
  packed into `art/winter/lap.bin`). Its knockable things are entries in `head["knock"]` with their own sprites
  (`winter_map.gd _fill`, `_touch`, `_knock`). Memory rule: never paint a hittable thing into the ground.
- **Grip hooks already exist:** `inks.grip_mul(pos)` multiplies how far the drift bends the line (`drift.gd _steer`:
  `FLOW_TURN * sin(b) * grip`). There is also an old, switched-off ink puddle (`inks.gd USE_PUDDLES`, `_puddle`,
  `_draw_gloss`, wet tyre marks through `skid_col`). It is a good model for drawing the puddle. The winter map blends whole
  handling numbers smoothly between grounds (`winter_map._feel`: `slide_mix` against `hd_dry`, with `GRIP` rows for
  turn, angle, damping, scrub and speed). That is the model for a smooth return of grip.
- **Height on the page:** `depth.gd` has `seen(w, h)` and `uvh_mat` (things that stand up, with their height in UV.x).
  A water jet drawn with heights in UV.x leans the same way the lamps and buildings do.
- **APK today:** `build/DoodleDrift-release.apk` is **186 MB**. Each car sheet takes 3.1 MB (ETC2 plus mipmaps),
  so 9 cars come to about 28 MB in sheets. Any plan that adds whole 64-picture sheets per car works against the 30-35 MB target.

---

## 9a. Fire hydrants

### What the player sees

- A fire hydrant stands at the kerb, here and there along the road, on every map. Each map has its own subtle version
  that still reads at once as a fire hydrant (pictures first, see part H0):
  - **open road and city:** the classic one, red body, white cap, chained side caps;
  - **airport:** chrome-yellow body with a tall blue-and-white marker post beside it (airfields mark them for snowploughs and
    tugs);
  - **parking lot:** red, with the kerb beside it painted yellow (no parking here) and a short steel guard post;
  - **winter village:** painted in the village's coloured pencil, with a cap of snow on top and a tall spring marker stick with a
    little flag (real snowy towns use these so ploughs can find them);
  - **checkpoint rush:** in the town stretches only, a stubby green-grey one, as in small towns.
- Drive into one: it **breaks off with a clank** and tumbles away like the other knocked things, the car takes a small knock,
  and **water shoots straight up out of the stump**, tall, like in GTA. It is drawn in the game's hand-drawn look: a white
  column with a pale-blue wash and an ink outline that wobbles a little. The water blooms at the top into a fringe of
  drops that fall back in a ring. You can hear a hiss that fades with distance.
- **Drive over the jet** and it disappears for about a second, as if the water is going under the car. A low fan of spray comes
  out from under the car's sides. Once the car has passed, the jet comes back over about 0.3 s.
- **The puddle:** from the stump, water spreads over the ground. It grows quickly at first, then slows (like real water from a
  steady flow). It creeps further downhill and along the kerb, its edge is uneven with fingers running ahead, and it
  stops growing at its full size after about 8 s. It is darker wet paper with a pale-blue wash, a darker rim, and a shine that moves
  as you drive past. **It stays until the run ends** (the jet keeps running too).
- **Driving through the puddle:** the tyres lose grip. For about **3 seconds** the car slides on wherever it was heading,
  and the nose swings freely and settles slower. Then the grip comes back **smoothly over about 1 s**. While wet, the tyres
  leave fading wet tracks on the paper (darker paper, not ink). Driving straight through it changes little, because without
  a drift there is little to lose. In a drift it is felt strongly.
- **A crash before the puddle has reached the car is not affected by it.** The hit on the hydrant is a normal knock.
  Grip is only lost where the water has already spread to, at the moment the tyres are on it.

### Technical approach

**Placement (each map's own hands, as separate objects, never painted into the ground):**

| Map | Where it is placed | How it is drawn and hit |
|---|---|---|
| Open road (`street.gd _furniture`) | a new roll in the pavement furniture (after bin, bench, sign), at most one per stretch, min. 900 px apart | `Kit.hydrant(jobs, p, rng, style)` → `Kit.stand` + ink pen |
| City (`city_land.gd`, kerb loop at line ~410) | at fixed seeded spots on the lap's kerbs, 6-8 a lap | same |
| Airport (`air_land.gd`) / parking lot (`mall_land.gd`, `lot_land.gd`) | fixed spots by the lap's edges, 5-7 a lap | same, own style |
| Winter village | a new `knock` entry kind `hydrant` in `lap_loose.py`, with a painted sprite; `lap.bin` re-packed | `winter_map._knock` → hydrant branch |
| Checkpoint rush (`rush_sites.gd`) | town stretches only | `Kit.hydrant` |

Spots are never in a side road's mouth, never on the inside of a corner's clipping cone (`inks.gd` dots), and always at
the kerb, so a car drifting wide can reach them. On the timed maps they are fixed, so every lap and ghost is fair.

**The hydrant itself (`street_kit.gd` new `hydrant()`):** `stand(jobs, _obox(c, along, Vector2(4, 4)), 13.0, draw)` where
`draw` is `pen.drum` (body), a smaller drum (cap), two tiny `small_box` side caps and a short `upright` stem.
`roadside.add` gets `more = {"hydrant": style, "mat": "hydrant"}`. `_mat()` then returns `"hydrant"` (metal clank).
It is not solid (the car must break it, not stop on it). On the hit, `_send` calls `g.water.burst(at, style, end_len)`
before `_launch`, so the top flies off as a normal body. A stump (a flat dark ring) is left drawn on the ground
by the water layer. The knock is set heavier than a bin: `heavy = 0.45` (about 7% speed lost and a jolt), the
same path as other props.

**The water (new `scripts/hydrant_fx.gd`, one Node2D for all of them, in the world above the ground and under the car):**
- `burst(at, style, end_len)` adds `{p, t0, hide_t, pts}` to a list, at most 4 live at once (the oldest jets stop, and their
  puddles stay).
- **Jet:** a column made of 10 stacked rings. Each ring is offset by two slow sines (sway) and a fast small noise (the
  water's rough surface). Height goes up to ~110 px over 0.25 s after the burst. Drawn as one triangle strip with height
  in UV.x, using `depth.uvh_mat` (so it leans with the camera like a lamp post). It has a white fill, a pale-blue inner
  stroke, and an ink outline whose wobble is picked again 10 times a second (the hand-drawn "boil"). Option: a smooth
  wobble, see doubt 4.
- **Spray at the top and falling drops:** about 60 streaks in one fixed pool (no new nodes). Each is born at the top with
  an outward speed and falls under gravity (`roadside.G` = 250 px/s²), landing in a ring, then reborn. All are drawn in **one**
  `draw_primitive`/triangle-array call, like `drift.gd` flakes (`_tris`).
- **Hiding under the car:** each frame, if the stump is inside the car's outline (`roadside.car`, already worked out), set
  `hide_t = clock`. The jet height target is `0` while `clock - hide_t < 1.0`, eased with `exp(-20 dt)` going down and
  `exp(-8 dt)` coming back up. While hidden, emit 12-20 low spray streaks sideways from under the car's two sides
  (same pool).
- **Puddle:** a polygon of 64 points round the stump. Each point's reach is `r(t) = R * sqrt(min(t / T, 1))`
  (constant flow: area grows evenly, so the radius grows like a square root), with `R` ~ 80-110 px and `T` ~ 8 s.
  Each point is pushed further by:
  - the downhill slope (`depth.height_at` sampled 20 px out each way: a point facing downhill gets up to x1.6);
  - the kerb line (points that face across the kerb stop at it and spill along it instead: the gutter);
  - a fixed per-point noise for fingers.
  It is drawn like the old ink puddle (`inks._puddle`): 4 rings from the rim inwards (darker rim), in wet-paper and
  pale-blue tones, plus the moving shine (`_draw_gloss` code). It is redrawn **only while it grows** (10 times a second,
  never per frame), then left as a still node. It sits in the ground layer, under the marks and the car.
- **Wet test:** `water.wet_at(p) -> bool`. It first checks a squared distance to the stump against the current max
  reach, then `Geometry2D.is_point_in_polygon` on the rear tyres (`_wheels()`). This is the "the crash before the puddle is not
  affected" rule: it only reads the polygon as it is now.

**Grip (`drift.gd`, behind its own switch):**
- A new `var wet := 0.0` (0 dry .. 1 no grip). While any rear tyre is wet, `wet = 1` and `wet_left = 3.0`. After that,
  `wet_left` counts down, then `wet` eases to 0 with `smoothstep` over `GRIP_BACK` = 1.0 s.
- Use it the winter way, on top of whatever the map set: in `_steer`, the turn uses
  `grip * lerpf(1.0, WET_TURN, wet)` with `WET_TURN = 0.08` (the travel hardly bends: the car slides on). The swing's damping
  `DAMP * lerpf(1, 0.55, wet)` (the nose swings freely) and the drift's speed cost `SCRUB * lerpf(1, 0.4, wet)` (water
  doesn't slow it) go through a small `_wet_hd()` that scales a copy of `hd` each frame only while `wet > 0`, and
  restores it exactly at 0. On winter, it scales on top of `slide_mix`'s numbers, so it never fights them.
- Wet tracks: `inks.skid_col()` already turns tyre marks to a colour for 3 s after a puddle. A small branch gives
  wet-paper grey (`Color(0.35, 0.4, 0.46, 0.35)`) for water, fading with `wet`.
- Rivals: see doubt 6. If yes, `rival.gd` reads `water.wet_at` for its own car and scales its turn the same way.

**Sound:** a metal clank (the existing `"metal"` hit set is fine to start) plus a new looped hiss per jet
(`AudioStreamPlayer2D`, max 2 playing, pitch varied a little). The hiss stops while the jet is hidden and in the pause
or crash freeze. It is a downloaded CC0 water-hose or hydrant hiss (Freesound CC0 or Sonniss GDC pack, licence noted
in the credits). About 60-120 KB as ogg.

**Reset:** `put_back()` already stands knocked things up again. `water.clear()` is called from the same places
(`drive_again`, `_reset` on the timed maps, leaving a map). In the checkpoint rush, "carry on" keeps the jets and the
puddles, because it is the same run.

### Parts, in order (each with "done means")

- **H0. Pictures first** (Raseel's rule: build the agreed design). Draw the 5 hydrant versions, a jet (3 moments:
  rising, full, hidden under a car) and a puddle at 1 s, 3 s and 8 s, in-game style, as one preview sheet.
  *Done means:* Raseel picked or changed each version. Nothing is built before that.
- **H1. The hydrant on the open road and the city.** `Kit.hydrant`, placement, `roadside` kind and material.
  *Done means:* hydrants show at the kerb at the agreed rate and are never in a side road's mouth. A hit knocks
  the top off like a bin, with a clank. After "drive again" they all stand again. The analyzer count is unchanged.
- **H2. The jet** (`hydrant_fx.gd`, switch `HydrantFx.JET`). *Done means:* it rises in 0.25 s, sways, and the drops fall
  back in a ring. It leans with the camera like a lamp post (also in the pass district's hills). It is hidden for 1.0 s ±0.1
  after the car's outline covers the stump, then comes back smoothly. At most 4 live. One draw call each for the column and
  the drops (checked in the FPS meter's draw count).
- **H3. The puddle.** *Done means:* the radius follows `sqrt(t)` (measured at 1, 2, 4, 8 s), it runs further downhill, it stops at the kerb
  and runs along it, and it stops growing at T. It is redrawn only while growing (counted). It stays until the run ends and is gone after
  "drive again".
- **H4. Grip** (switch `WET_GRIP` in `drift.gd`). *Done means:* in a test drive through the puddle in a drift, the turn
  factor is ~0.08 while wet, held for 3.0 s after leaving, back to 1.0 by 4.0 s with no jump (plotted every frame).
  Wet tracks show and fade. A hit on the hydrant alone with no water under the tyres changes nothing. Winter's own grip still works
  under it, and the numbers are back exactly to the dry ones at the end.
- **H5. Airport, parking lot, checkpoint rush.** Their placements and styles. *Done means:* each shows its agreed version,
  and none is placed inside a building, a bay or a runway marking (each spot checked with the map's own `_free`).
- **H6. Winter village.** Paint the hydrant with its snow cap and marker stick in `lap_loose.py`, re-pack `lap.bin`, and add the
  `hydrant` branch in `winter_map._knock` → `water.burst`. *Done means:* it matches the village's pencil look. It is a
  separate object (memory rule), not painted into the ground. The ground tiles are untouched. `lap.bin` grows by under 30 KB.
- **H7. Sound.** *Done means:* clank on hit, hiss looping per jet (max 2), quiet when hidden, frozen in pause, gone on reset.
  Credit added to the release credits list.
- **H8. Bug pass** (our prompt) on all of 9a, then a release build.

### Cost

- **APK:** the ink-drawn hydrants are code (0 bytes). The winter sprite adds about 10-30 KB to `lap.bin`, and the hiss
  60-120 KB. **Total under 0.2 MB.**
- **Art time:** one preview sheet (H0). Five pen-drawn styles are about 20-40 lines each. One winter painting.
- **Phone (vivo T1):** per live jet, one strip of 10 rings (~40 triangles) plus one batch of ~80 small quads, updated
  on the CPU: about 0.05-0.1 ms. The puddle redraws 10 times a second for 8 s (5 rings of 64 points, triangulated), about
  0.2 ms each time, then nothing. The wet test is one distance check per hydrant per frame, plus a polygon test only near one.
  Pixels: the jet is a thin column, and the puddle is drawn into the existing ground layer: no full-screen effects, no
  extra layer. Worst case (4 jets in view) is about **0.4 ms of main thread and very little GPU**. This fits next to the 60 FPS work.
  It must not use a `CanvasGroup`, a `BackBufferCopy`, or a node per drop.

---

## 9b. The breaking car on a game-over crash

> **Changed 2026-12-22:** free run became "just drive" with no ending, so a run only ends in a crash in the checkpoint
> rush. The breaking car shows only there. Doubts 9 and 11 below shrink to the rush.

### What the player sees

Only the crash that ends the run (free run and checkpoint rush: over a red line, or lost the road). Bumps and knocks
between cars or against walls stay exactly as they are.

- At the moment of the crash, the car hits the red line as if it were a wall (the lesson already says "red lines are
  walls"). It stops hard, with a small bounce back, and keeps a little of its own turning. **No spinning away.**
- **It comes apart, more the harder the hit,** in slow motion as the colour drains:
  - **light:** the side that hit crumples in. The bumper on that end bends and **curls up**, lamp glass and small bits
    scatter, and the bonnet (or boot) lid pops up a little at its edge;
  - **medium:** plus the bonnet or boot lid buckles up into a fold, **one door bursts open** on its hinge and swings
    back a little, a mirror breaks off, a wheel cover rolls away;
  - **hard:** plus the bumper **tears off and flies**, **both doors burst open** from the pressure (one may come off and
    tumble), the bonnet folds or flies, the wing snaps off, and the glass bursts into bits.
- Big parts tumble in real 3D, bounce, slide and come to rest. Small bits (glass, plastic) are the game's paper flakes.
  The frozen pencil sketch at the end shows the moment, with parts still in the air if they were.
- "Drive again" gives a whole car. In the checkpoint rush, "carry on" puts the whole car back on the road.

### How hard the hit is

`hit = clamp(into / HIT_FULL, 0, 1)`:
- `into` is the speed across the line at the moment of the crash: `speed * max(0, dot(travel, outward normal of the
  road there))`. The outward normal is the one `drift._move` already works out as `out_side`.
- `HIT_FULL` is about 260 px/s.
- light < 0.35 ≤ medium < 0.7 ≤ hard. All amounts are smooth inside each band, not three fixed versions.

Where it hits: the car corner or side deepest over the line (the same loop as `_against`'s `deep`, over
`roadside.car`). In car space this picks the **front**, **rear**, **left** or **right** (or a corner, mixing two). A
drifting car often goes in sideways, so side hits must look as good as nose hits.

"Lost the road" has no wall: see doubt 9. My pick is a light break scaled by speed (the car digs into the rough ground).

### Ways to make sprite cars come apart (the real choice)

| Option | How | APK cost | Looks | Verdict |
|---|---|---|---|---|
| A. Damage sheets per car | extra 64-picture sheets of each car dented / doors open, picked at the crash | +3.1 MB per sheet; 9 cars x 3 levels ≈ **+80 MB** | no motion, parts can't fly | no: against the 30-35 MB target |
| B. Part sprites | the body without its loose parts as a sheet, plus small 64-angle sheets per part | ≈ +35 MB; parts can only turn flat, not tumble | doors can't really swing open | no |
| **C. Live 3D only for the crash** | swap the sprite for a live render of the car's own 3D model (**already in the APK**) seen from the sheet's camera, cut into parts **at load time**; dents, hinged doors and flying parts are real 3D | **~0 MB** (cutting is code; the models are already shipped) | real: bends, swings, tumbles, any angle | **my pick** |
| D. 2D cut-up of the sprite | cut the current picture into polygons and throw them | 0 MB | no bending, no doors opening; reads as paper torn up | fallback if C fails on the phone |

### Technical approach (option C)

**1. Cutting the car into parts (new `scripts/crash_kit.gd`, no change to the shipped files):**
- At run start (free run and rush only), load `cars/models/<id>.scn` threaded (`ResourceLoader.load_threaded_request`,
  as `showroom.gd` does; `drift.model_cache` keeps it for the session). Then, in a `WorkerThreadPool` task, read the
  mesh's two surfaces (paint and outline) and give each triangle to a part by its middle point, in car space (metres,
  +x forward, y up, z side):
  - `bumper_f`: x > nose − 0.38; `bumper_r`: x < tail + 0.38 (below the deck line);
  - `door_l` / `door_r`: |z| > half width − 0.22, x between the back of the front wheel arch and the front of the rear
    arch, y between the sill and the belt line (from `anchors` and the design's `fa`, `ra`, `wheel_r`);
  - `bonnet`: on top, x from the windscreen base to the nose; `boot`: on top, behind the rear screen;
  - `wing`, `mirror_l`, `mirror_r`, `wheel_*` (4 discs, by the wheel anchors), `glass` (by its kind, `GLASS` in UV);
  - everything else is `body`.
  A table `CRASH_PARTS` (new, in `crash_kit.gd`) holds the rules and the per-car changes: no doors on the buggy, a bed
  instead of a boot on the pickup, the Tsuki's lamp pods already separate, and the Hagane's faceted body.
- Each part becomes its own `MeshInstance3D`. Its pivot is at its **hinge** (doors: the front edge, top to bottom;
  bonnet: the windscreen base; boot: the rear screen base) or at its middle for loose parts. `part_at` is set so the paint
  pattern stays put (this is exactly what the Tsuki's lamps do).
- The cut leaves holes: inside an opened door you would see through the car. The crash material is a copy of
  `ink_car.gdshader` with `cull_disabled`, where back faces are shaded dark ink grey (`if (!FRONT_FACING)`). It reads
  as the dark inside of the car and the inside of the panels. The outline surface gets a tiny shader too (it must
  dent with the body).
- Cost: tens of thousands of triangles sorted once, about 20-60 ms on a worker thread, while the run starts. Nothing on
  the main thread except handing over the result. The garage and its files are untouched.

**2. Showing it (new `scripts/crash_view.gd`):**
- One `SubViewport` (transparent, `own_world_3d`, MSAA 2x) with an orthographic camera tilted 30° like
  `render_cars.gd`. It is sized to the screen size of **3.2 car lengths** (about 400-600 px), made at run start and
  kept `UPDATE_DISABLED` until needed.
- **Warm-up:** render it once at run start, hidden, so the shader is built before the crash (like `roadside._warm`).
  Otherwise the first crash would hitch.
- At the crash: the model's yaw = the picture's heading (`rel`), and its scale is set so its length in pixels equals the
  sprite's (`car_len_px × car_scale`, the same numbers `_draw_top` uses). `_draw_top` then draws the viewport's texture
  instead of the sheet. It uses the same transform (`pos + car_off`, rotation `cam_rot`, scale `(1, car_tall)`) and the
  same shadow (a tinted, offset copy). The sprite and the live car cross-fade over 0.06 s so the swap can't be seen.
- In the freeze (`get_tree().paused`), set the viewport to `UPDATE_ONCE`, so the frozen picture costs nothing.
  On "drive again" / "carry on" / leaving, free the viewport and the parts.

**3. Breaking (in `crash_view.gd`, stepped in game time so it slows with the slow motion):**
- **Dents:** three new shader values: `dent_at` (contact point), `dent_dir` (into the car) and `dent_k` (depth). Each
  vertex moves by `dent_k × falloff(distance to dent_at, 0.9 m) × (dent_dir + up × bend + creases)`. `bend` lifts
  the bumper's middle ("bends up"). `creases` is a fixed 3D noise, so it folds rather than melts. `dent_k` reaches its target
  in 0.08 s of game time. It runs on the graphics chip, with no mesh rewriting.
- **Doors:** a hinge spring that is kicked open (`w0` from `hit`), stops at 70-80°, and swings back a little. On a
  hard hit, one door's hinge "breaks" (it becomes a loose part).
- **Loose parts:** each is a small rigid body of our own (position, speed, spin, gravity, a bounce on y = 0 with
  friction, then rest). This is the same kind of code as `roadside.gd` bodies, not Godot physics. Launch speeds come from the
  car's own speed, the wall's normal and `hit`, and are capped so parts stay inside the 3.2 car-length view (parts that
  would leave it slide to a stop on the ground first).
- **Bits:** glass and plastic go into the existing `g.flakes` list (2D, one draw), 6-30 of them by `hit`.
- **The car body:** at the crash, `speed` drops to `speed × (1 − 0.85 × into share)` within 0.1 s, with a small bounce
  back along the normal. There is no `spin = 9` while this switch is on: the body keeps its own turning
  (`yaw`), fading quickly (doubt 8).
- **Slow motion:** `pause_note.gd` gets `CRASH_SLOW_BREAK` = 2.2 s and floor 0.22 (doubt 7), used only when the break
  is on, so about 0.75 s of game time is seen: enough for the doors to swing and parts to land.

**Switches (each its own const):** `CrashView.ON` (the whole thing; off = today's crash exactly), `CrashView.DOORS`,
`CrashView.LOOSE` (flying parts), `CrashView.DENTS`, `PauseNote.CRASH_SLOW_BREAK`, and in `drift.gd`
`BREAK_NO_SPIN` (drops the old 9 rad/s spin), `BREAK_LOST_ROAD` (break on "lost the road" too).

### Parts, in order (each with "done means")

- **B0. Proof on one car** (the Kumo), no game wiring. A zz_ test scene cuts it, renders the intact car live at 8 headings
  next to the sheet's pictures. *Done means:* the live render and the sheet match. The pixel difference inside the car
  is under a set threshold (to be set from the first measurement), with no shift over 1 px and the same size.
  If they don't match, stop and report (option D becomes the way).
- **B1. Cutting all 9 cars.** *Done means:* for each car, a picture of the parts pulled apart (exploded view), with every
  triangle in exactly one part (counts add up). Doors, bonnet and bumpers are where they should be. The inside shows
  dark, not see-through. This is shown to Raseel before the motion is built.
- **B2. The swap in the game** (`CrashView.ON` with no breaking). *Done means:* at a crash the car changes from picture to live
  3D with no visible jump (screen grabs of the frame before and after). The freeze, "drive again", "carry on" and "home" all
  clean up (node count back to the start value after 5 crashes in a row).
- **B3. Hit strength and contact.** *Done means:* logged `into`, `hit` and the contact side for nose, tail and side crashes
  at slow and fast speeds, matching what is seen. Bumps and wall knocks never trigger it.
- **B4. Dents and bumper bending up.** *Done means:* light, medium and hard crashes give clearly different, believable
  crumples on the side that hit. The outline follows the body.
- **B5. Doors and bonnet.** *Done means:* they open on their hinges with a bit of swing back, by `hit` as listed above, on
  every car that has doors (none on the buggy).
- **B6. Loose parts and bits.** *Done means:* parts tumble and come to rest on the ground, never sink through it, and never leave the view.
  Each run makes the same pieces for the same crash.
- **B7. Slow motion and the freeze.** *Done means:* the break is readable in the slow motion. The frozen sketch shows it.
  The write-up is unchanged.
- **B8. Phone check, bug pass, release build.** One run on the phone only when Raseel says so (never installed by us otherwise).

### Cost

- **APK:** about **0 MB** (two scripts and a shader copy; the 3D models are already shipped). Option A/B would cost
  35-80 MB, which is why they are out.
- **Art time:** no new pictures. The work is in the per-car cutting rules (the 9 cars differ) and in checking each car's
  exploded view.
- **Memory:** the model is already loaded once per session (`model_cache`). The viewport is about 1-2 MB at 600 px. The parts
  are copies of one car's arrays, about 1-3 MB. All of it is freed after the run.
- **Phone (vivo T1):** nothing at all while driving (the viewport is off; the cutting runs once on a worker thread).
  During the ~2 s crash: one small 3D render of one car (tens of thousands of triangles, MSAA 2x, ~500 px square), about
  1.5-3 ms GPU on an Adreno 619. That is safe, because the crash is a moment where the rest of the frame is light (time
  slowed, no new road being built). The frozen picture costs 0. The real numbers come from the FPS meter during a crash,
  in the phone check (B8).
- Does not touch the 60 FPS work: no new per-frame work while driving, no full-screen layers.

---

## How to test (both items)

- Only hidden, muted Godot runs: `--headless` where no picture is needed, otherwise a window off-screen; always
  `--audio-driver Dummy`. Total 5 minutes of testing per task at most (Raseel's rule). Ask before going over.
- Test scenes named `zz_*.tscn` / `zz_*.gd` in the project root (like the current `zz_cnt`), **deleted afterwards**. No
  test folder is left behind.
  - `zz_hydrant.tscn`: free run with a hydrant placed 300 px ahead and `perf_drive` steering into it. It saves pictures at
    0.1, 0.5, 1, 3 and 8 s, prints the puddle radius over time, the jet's hidden time after the car passes, and the turn factor
    every frame through the puddle.
  - `zz_crash.tscn`: the free run, with the car put on a road edge at a set speed and angle (nose, tail, left, right; 120,
    200 and 300 px/s). It saves the frame before and after the swap and the frozen sketch, and prints `into`, `hit`, the
    contact side and the node count after "drive again".
  - `zz_cut.tscn`: B0/B1, the live render beside the sheet picture at 8 headings, and the exploded view of each car.
- Analyzer count noted before and after (it must not change), then a release build (signed with the debug key, as usual).
- Pictures are looked at, not only numbers: the jet's lean on a hill, the puddle at the kerb, the crash at 3 strengths.

## Risks

1. **The live car may not match the sheet** (the sheets are rendered at 2x and scaled down with Lanczos, then
   ETC2-compressed; the live one is MSAA). There could be a tiny jump at the swap. Handled by the cross-fade and B0's check. If it is
   still bad, render the live view at 2x and scale down, or fall back to D.
2. **Cutting by regions** may give ragged edges where the body is one lofted skin. Seams could show as jagged lines on an
   opened door. Mitigation: cut along the panel lines that `make_car` already draws (they sit at the door edges), and
   show the dark inside. If one car looks wrong, give it its own rule in `CRASH_PARTS`.
3. **The first crash hitching** while the 3D shader is built. Handled by the warm-up at run start. It must be checked on the
   phone.
4. **The paused tree** (`pause_note` freezes everything): the viewport must keep its last picture. Handled with `UPDATE_ONCE`.
5. **The puddle redraw** triangulating a 64-point outline could fail on a self-crossing shape. Keep the reach smooth
   between neighbours and use `Geometry2D.triangulate_polygon` with a fallback to the last good outline.
6. **Fairness of timed maps:** a puddle on the racing line changes lap times and medals. Hydrants are fixed per map and
   only break when hit. Rivals and ghosts are not affected unless doubt 6 says so.
7. **Winter re-pack:** rebuilding `lap.bin` is a long Python job that once ran out of memory. Only the loose-things part
   is re-packed (the ground tiles are untouched), and a backup copy is kept.
8. **Bodies cap:** `roadside.max_bodies = 14`. A flying hydrant top takes a slot like a bin. That is fine.
9. **Rush "carry on":** the broken car must become whole on the spot. If missed, the player would drive a broken
   picture. Covered in B2.

## Doubts for Raseel (each with options and my pick)

1. **Hydrant versions per map.** (a) the five above; (b) one design, only the colour changes; (c) draw options first.
   **My pick: (c), the H0 picture sheet with the five above as the first proposal.**
2. **How many.** (a) rare: 3-4 a lap, about one per 2 km on the open road; (b) normal: 6-8 a lap, one per ~1 km;
   (c) many. **My pick: (b).** On the lap maps the puddles stay all run, so (c) would flood the lap.
3. **Rivals and ghosts.** Can rivals break hydrants? (a) only you; (b) rivals too. **My pick: (a)**, which is simpler and
   keeps races fair. The water and puddles are still there for them to drive through (doubt 6).
4. **The jet's line.** (a) the outline wobble picked again 10 times a second (hand-drawn "boil", like a cartoon); (b) a smooth
   wobble. **My pick: (a)**, which fits the drawn page. It is one const to change.
5. **Driving straight through the puddle.** Your words say "drifts through". (a) any time the rear tyres touch it;
   (b) only while drifting. **My pick: (a).** Going straight, no grip changes little anyway, and it is more realistic.
6. **Rivals in puddles.** (a) they lose grip too; (b) they don't. **My pick: (a)**, behind its own switch, tested in one
   race. If rivals then crash out too often, (b).
7. **Longer slow motion for the breaking car.** Today about 0.5 s of game time is seen. (a) keep 1.3 s; (b) 2.2 s at
   0.22 speed (~0.75 s seen); (c) longer still. **My pick: (b)**, so the doors and parts can be seen moving.
8. **The old spin at the crash** (`spin = 9`, still in the game today, not the removed physics). (a) drop it when the car
   breaks: the car hits, crumples, bounces back a little and keeps only its own turning; (b) keep it. **My pick: (a)**, because
   your words say "not the car spinning away".
9. **"Lost the road"** (170 px off the road, with no wall). (a) a light break scaled by speed, as if it dug into the rough ground;
   (b) no break, today's crash; (c) the same as a red line. **My pick: (a).**
10. **The crash before the puddle** ("not affected by it"). I read it as: hitting the hydrant is a normal knock, and grip
    is only lost where the water has already spread to. **My pick:** build it that way, unless you meant something else.
11. **The timed maps never end in a crash**, so the breaking car will never show there (only the free run and
    the checkpoint rush). (a) leave it like that; (b) change something. **My pick: (a)**, because changing it would change how those
    maps play.
12. **Winter water.** (a) plain water like the other maps; (b) slush with ice crystals that freeze at the edge.
    **My pick: (a)** now, and (b) later as an idea if you like it.
