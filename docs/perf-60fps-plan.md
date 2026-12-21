# A steady 60 FPS on the phone: plan (2026-12-21)

Raseel's goal: the game holds **60 FPS on the vivo T1 the whole time**, the way it does on the PC, including races
with 5 cars and the loading page after "drive". One graphics setting, no low/high.

Nothing in the code has been changed for this yet. This plan waits for a yes.

---

## 1. What was measured on the phone

Phone: vivo T1 5G (I2127). Snapdragon 695: 2 fast cores at up to 2.2 GHz, 6 slow ones at 1.8 GHz, Adreno 619 graphics
chip. Screen 1080 x 2408 at 120 Hz. Android 14. Game 0.5.0 (release build).

The numbers come from Android's own record of when each game frame reached the screen (SurfaceFlinger timestats),
plus how busy each of the game's threads was (`top`). "GPU after hand-over" is how long the graphics chip still
worked after the game handed it the frame. For 60 FPS that must stay under about 14 ms.

| Where | FPS | Frames late | Main thread busy | GPU after hand-over |
|---|---|---|---|---|
| Home page (right after start) | 46 | 1 in 5 took 33-66 ms | - | 0-8 ms |
| Home page (settled) | 60 | none | 73% | 1-7 ms |
| Map page | 60 | none | 80% | 3-9 ms |
| **Loading page after "drive"** | **7-9** | every frame 66-700 ms | **97-98%** | 12-38 ms |
| Elimination start card, 5 cars standing | 44 | 1 in 3 took 33 ms | 95% | 13-19 ms |
| **Elimination, 5 cars driving** | **31** | 3 in 4 took 33-50 ms | **92%** | **18-25 ms** |
| Paused over the race | 57-62 | few | 77% | 8-22 ms |

After about 10 minutes of testing, the phone was at 40 °C. It was holding its fast cores at **1.2 GHz instead of
2.2 GHz** (thermal limit, level 7). The game has to fit in a frame on a warm phone, not only on a cool one.

### Baseline (the "before" numbers, 2026-12-21, phone warm: 40-41 °C, fast cores held at 1.2 GHz)

| Where | FPS | Main thread | GPU after hand-over | Notes |
|---|---|---|---|---|
| Home page | 60 | 77% | 1-8 ms | |
| Map page | 60 | 80% | 3-9 ms | |
| Garage, opening | 60 | 79% | 1-17 ms | |
| Garage, swiping 4 cars | 57 | 87% | 1-17 ms | memory 770 MB → **1.06 GB** (car frames kept) |
| Loading: city elimination | **7-18** | 90-98% | 10-42 ms | about 20 s |
| Loading: city duel | **7** | 98% | 10-38 ms | |
| Loading: free run | 60 | 74% | 0-22 ms | smooth |
| Loading: checkpoint rush | 60 | 70% | 0-12 ms | smooth |
| City elimination start grid (5 cars standing) | 51-52 | 98% | 11-14 ms | |
| City duel start card | 48 | 100% | 11-13 ms | |
| City time attack start card (only your car) | 52 | 99% | 13 ms | |
| **City elimination, driving** | **33-37** | 97-98% | 18-25 ms | memory 770 MB (394 MB pictures) |
| **City duel, driving** | **38** | 96% | 11-21 ms | |
| **City time attack, driving (only your car)** | **33** | 90% | 14-20 ms | |
| Free run, driving | 60 | 76% | 0-9 ms | |

What it shows:
- **The city itself is the main cost, not the number of cars.** Time attack with only your car is as slow as the
  5-car elimination, and even standing still the city keeps the main thread at 98-100%. Free run, on its simpler
  road, holds 60. So the city's per-frame work comes first in the implementation: road building and baking
  while driving (C6, G4), the height values pushed to every material (C4), the layer over the cars (G3), the
  start card reading the save every frame (C5), the HUD and draw calls (C1).
- Memory: the game uses 650-870 MB in a race and passed 1 GB in the garage. Android closes big apps in the
  background, which may be why the game sometimes restarts after switching apps.

### Option A measured (fewer pixels on its own)
Same start grid, same moment, measured at both sizes:

| | 1080 wide | 720 wide |
|---|---|---|
| FPS | 51-52 | 56 |
| GPU per frame | ~12 ms | ~11 ms |
| Main thread | 98% | 98% |

**Fewer pixels on its own gains only about 10% (+5 FPS).** The graphics chip's work here is mostly the number of
things drawn and the height shader on every corner of every shape, not filling pixels, and the main thread, the
real limit, does not change at all. Raseel's choice: option A looks fine; bring back a graphics setting with the
choice of 1080 or 720 drawing so the difference can be felt. Keep it as a choice, not as the fix: the 60 comes from
steps 1, 3 and 4.

### Lighter effects preview
`docs/perf-preview-effects.png`: the same frozen race frame on the PC, as now and with the smoke and tyre marks at
60% strength. The sparkles and leaves were left as they are in the preview.
**Raseel: 60% is good** (2026-12-21). Smoke and tyre marks for all cars at 60% of today's strength; sparkles and
leaves unchanged.

### Bugs seen while measuring (not fixed)
- The settings gear added to the end pages today sits on top of the "continue" button on the checkpoint rush
  crash page (top right).
- The checkpoint rush crash picture came out almost all black (a dark band with a red cross); maybe the night
  scene, maybe a broken snapshot. Check.

## 2. Why the PC is smooth and the phone is not

1. **The PC draws 9 times fewer pixels.** The PC window is 405 x 720, about 0.3 million pixels. The phone draws at
   its full 1080 x 2408, about 2.6 million, because the project scales "canvas_items" to the screen
   (`project.godot`). Every see-through layer, smoke puff, shader and paper pass costs 9 times more on the phone.
2. **The phone's processor is several times slower than the PC's**, and slower again when warm. On the phone,
   one thread does all the game logic *and* sends every drawing command to the graphics chip. In a race that thread
   is busy 92-98% of the time. That is the main limit today.
3. **The graphics chip is also over budget in races** (18-25 ms). So both halves need work. Fixing only one would
   leave the game at about 40 FPS.
4. **A frame that misses 16.7 ms shows for 33 ms** (the game paces to 60 on a 120 Hz screen). So "a little too
   slow" becomes "30 FPS". 60 needs real room to spare: the aim is **under 12 ms** per frame for both the processor
   and the graphics chip on a warm phone.

## 3. What costs the most (five read-throughs of all the code, then checked)

Every script was read line by line, split into five areas: core loop, world drawing, cars and effects, maps and
loading, menus and HUD. The main points are below; the full list is in section 6. Items marked **(bug)** are
mistakes that make the game do work for nothing; fixing those does not change the look at all.

### Graphics chip (pixels)
- **G1. Full-resolution drawing:** 2.6 million pixels a frame (above).
- **G2. Smoke that is gone is still drawn (bug).** When a smoke puff dies it is only made see-through. Its
  full-size square (up to about 180 screen pixels across) is still drawn, for all 135 slots of each kind, for every
  car (`tyre_fx.gd:206-209`, the count at 194). With 5 cars drifting that is millions of invisible pixels a frame.
  **This is also why "low graphics" did nothing:** low only makes fewer puffs, but every slot is still drawn.
- **G3. The layer over the cars is on almost all the time (bug).** Bridges and overpasses that pass over the car
  sit in a "CanvasGroup". That draws them on a separate full-screen layer and then copies it back, which is costly
  on phone graphics chips. It should only run near a bridge. But anything without a size box counts as "always
  near" (`drift.gd:1487`): the overpass traffic and the big bridge's top. So it runs for the whole time one is
  anywhere ahead.
- **G4. Street pictures baked while driving.** The road and buildings are painted into pictures up to 1600 x 1600
  while you drive, a bit each frame, re-drawing the whole picture each time (`street.gd` 521-727). Pieces are also
  thrown away only 200 px after being made, so they keep being re-baked on a lap.
- **G5. Big pictures not compressed for the graphics chip:** the ink hatching (`art/ink/ink.png`, 21 MB in
  memory), the road textures without mipmaps, the home page slides (10 MB each) and the car showroom frames.
- **G6. Checkpoint rush at night:** a full-screen effect copies the screen and does up to 9 lookups per pixel
  (`night.gd`).

### Processor (main thread)
- **C1. Too many separate drawing commands.** On this renderer, every filled shape (each block, button, nick,
  cut, circle) is its own draw call and is re-triangulated every frame. A lap HUD alone is about 45 of them a
  frame. The road is made of dozens of separate lines per piece. Each draw call costs the phone's processor much
  more than the PC's.
- **C2. Rival effects double their work exactly when the game is slow (bug).** A rival's smoke and marks are
  worked out every other frame, but every frame once a frame takes over 25 ms (`rival.gd:18, 198`). Below 40 FPS
  all 4 rivals' effects double, which makes it slower still.
- **C3. Every particle checks every car (bug-like).** Smoke, leaves and dust check whether each passing car
  pushes them aside, for every particle and every car (`tyre_fx.gd:192-230`, `smoke_fx`, `dust_fx`). That grows
  with cars x cars.
- **C4. About 25 values are sent to each of the 10-20 materials every frame** (`depth.gd:472-493`), including
  long lists, so every material is re-uploaded every frame.
- **C5. The HUD and the pages redraw everything every frame, even when nothing changes.** They also ask Android
  for the screen's safe area (a slow call into Java) dozens of times a frame, and read the save file from disk
  every frame in four places (`timed_map._start_card`, `moments`, `pause_note`, `run_settings`).
- **C6. Building the road while driving takes 3 ms every frame** (`street.gd` `_work(3000)`), plus 2-5 ms
  stalls when a picture holder is made or resized.
- **C7. Text at changing sizes.** Some words grow or shrink by changing the font size every frame (stamps,
  "out", the medal moment, the loading percentage). Each new size has to be drawn into the font's memory the first
  time, which causes a hitch.

### The loading page (7-9 FPS)
- **L1. The map is built on the same thread that draws the page, 26 ms of building per frame** (`city_land.gd:75`),
  which is already more than one frame. Some single steps can't be split, taking 50-150 ms each: the lap's wash
  picture done pixel by pixel, a whole riverside or 44 lots of farms in one step, the height noise
  (`depth.gd:226`, about 200,000 pixel reads).
- **L2. In duel and elimination the building step runs twice per frame (bug):** `city_map.gd:358` and
  `timed_map.gd:178`.
- **L3. The whole city is drawn behind the loading cover** (12-38 ms on the graphics chip), though nobody can see
  it.
- **L4. Shaders are compiled the first time they are used, under the cover:** tens of ms each on this phone.

### Menus
- **M1. The car showroom loads every frame of a car's drive-in from storage, and never lets go of them.**
  Swiping through all cars could hold about 690 MB in memory (`front.gd:904-943`). That can get the game closed by
  Android and heats the phone.
- **M2. The old menu's 17 big pictures (about 32 MB) are loaded at start even though they are no longer shown**
  (`home_menu.gd:24-33`).

## 4a. Every fix, what it should gain, and what it really gained

How to read it: a frame must be ready in 16.7 ms for 60 FPS. In a city race today the **main thread needs about
28 ms** a frame and the **graphics chip 18-25 ms**. Both must get under about 14 ms. The FPS only jumps to 60 once
*both* are under, so most single fixes show as "ms saved", not as FPS. The guesses come from the code and the
baseline; the last column is filled in after each fix, measured on Raseel's phone with the same test.

| # | Fix (simple words) | Where it helps | Expected | Real (after) |
|---|---|---|---|---|
| 1 | Smoke that has already faded is no longer drawn | races, drifting | graphics chip -4 to -8 ms | |
| 2 | The extra layer for bridges only runs when a bridge is on screen | city races | graphics chip -2 to -5 ms | |
| 3 | Rivals' smoke is never worked out twice when the game is slow | races with rivals | main thread -2 to -4 ms | |
| 4 | Smoke and leaves only check cars that are close | races with rivals | main thread -1 to -2 ms | |
| 5 | The map's height values sent once a frame, not to each material | all city races | main thread -1 to -3 ms | |
| 6 | The save file read once when a page opens, not every frame | start cards, pause, end pages | main thread -2 to -5 ms there | |
| 7 | Ask Android for the screen's edges once a frame, not dozens of times | everywhere | main thread -0.5 to -1.5 ms | |
| 8 | The HUD and pages redrawn only when something changes, shapes kept | races, menus | main thread -2 to -4 ms | |
| 9 | Each road piece drawn as one shape; overpass traffic built once | city races | main thread -1 to -3 ms | |
| 10 | Road building and street painting while driving limited and spread out | city races | main thread -2 to -3 ms, no stutters | |
| 11 | Growing and shrinking text without re-making the font each frame | big moments, loading | no hitches when text pops | |
| 12 | Smoke and tyre marks at 60% (fewer and lighter puffs, not just see-through) | races | graphics chip -1 to -3 ms | |
| 13 | Big pictures compressed for the graphics chip | everywhere | memory -100 to -300 MB, cooler phone | |
| 14 | Garage keeps only the shown car's frames | garage | memory 1.06 GB → about 0.7 GB; swipes 57 → 60 | |
| 15 | Loading: build once a frame, not twice | duel, elimination loading | loading 7 → about 12 FPS | |
| 16 | Loading: small building steps with a 6 ms limit, city hidden under the cover, shaders ready first | all loading pages | loading about 12 → 50-60 FPS, same length or a little shorter | |
| 17 | Graphics setting: 1080 or 720 drawing (Raseel's choice) | everywhere | 720: about +5 FPS (measured) | |
| 18 | Safety net: world drawn a little smaller only while frames run late | hot or weak phones | keeps 60 when warm; off when cool | |

**Totals I expect in a city race (warm phone):**

| | Today | Expected after | Real (after) |
|---|---|---|---|
| Main thread per frame | about 28 ms | about 11-15 ms | |
| Graphics chip per frame | 18-25 ms | about 8-12 ms | |
| City elimination FPS | 33-37 | 55-60, 60 with the safety net | |
| City duel FPS | 38 | 60 | |
| City time attack FPS | 33 | 60 | |
| Start cards | 48-52 | 60 | |
| City loading page | 7-18 | 50-60 | |
| Memory after the garage | 1.06 GB | about 0.7 GB | |

Honest limits: these are estimates. If the city race is still a few ms short after all of this, the next step is
baking the fixed maps when the game is built (step 5.5), which removes the building work completely.

## 4. The plan

Each step is measured on the phone before and after, with the same test route. Every change has its own switch
so it can be turned off on its own. Steps in this order, biggest and safest first.

### Step 0: honest measuring (no change to the game)
- Keep the phone frame-measuring tool in `tools/` (it reads Android's frame record; no change to the phone).
- In the test switches, add a "frame report": the FPS meter also shows the processor ms, graphics-chip ms and
  draw calls per frame. Fix the meter to use real time (it uses game time today, so slow motion reads wrong).
- One fixed test route: a 5-car elimination in the city, 3 laps, with the phone already warm after 10 minutes.
  Pass mark: **at least 99% of frames on time (16.7 ms), none over 33 ms**, in a race, on the loading page and in
  menus.

### Step 1: the bugs (same look, biggest safe wins)
1. Dead smoke puffs drawn as nothing (G2). Expected: several ms of graphics chip in races.
2. The layer over the cars only on when a bridge is actually on screen or fading (G3).
3. Rival effects always every other frame, never doubled when slow (C2).
4. Each particle skips cars that are clearly too far before checking them (C3).
5. Loading: build once per frame, not twice (L2).
6. Read the save once when a page opens, not every frame (C5).
7. The safe-area answer kept once per frame instead of asking Android dozens of times (C5).
8. The showroom: load a car's frames in the background, and let go of other cars' frames (M1). Stop loading the
   old menu's pictures (M2).

### Step 2: draw fewer pixels (graphics chip)
Two ways; I recommend trying A first because it is one setting:
- **A. Draw the whole game at 720 x 1605 on phones, then stretch it to the screen.** That is 2.25 times fewer
  pixels for everything. The drawing stays the same; edges and text come out a little softer, which may suit a
  pencil look. One project setting for mobile only.
- **B. Draw only the world at about 75% size, and keep the HUD, text and menus sharp.** More work (the world moves
  into its own layer), and the effects that read the screen need checking.

Then, also in this step: compress the big pictures for the graphics chip (G5), and mipmaps on the road textures.
Test the look side by side for each (a before/after sheet like the one done for the car textures).

### Step 3: fewer draw calls (processor)
1. Blocks, buttons, nicks and cuts drawn as one shape each, worked out once and kept, not re-triangulated every
   frame (C1). The same pixels.
2. HUD and pages redrawn only when something on them changes or moves (C5).
3. The ~25 camera values sent once per frame to all materials together ("global" values), and the long lists only
   when they change (C4).
4. Text that grows or shrinks scaled as a picture instead of changing font size; a few sizes prepared on the
   loading page (C7). Or one setting on the fonts (MSDF) that serves every size from one copy. That needs a look
   check.
5. Each road piece's lines merged into one shape (one draw call instead of dozens).
6. Overpass traffic built once and moved, not rebuilt every frame.

### Step 4: building and baking without stalls
1. One time budget per frame for all building while driving (about 1.5 ms on the phone instead of 3+). Road laid
   further ahead to make up for it.
2. Street pictures in small tiles of a fixed size (no resizing, no 1600 x 1600 targets), each painted in one go,
   and kept a little longer so a lap doesn't re-bake them.
3. All picture holders made while loading, not while driving.

### Step 5: the loading page at 60
1. Building gets at most about 6 ms of each frame on the phone, checked inside long steps, not only between them.
2. The big steps split into small ones (one lot, one building, ~200 points of road per step), and pixel-by-pixel
   work done from fixed data instead of pixel by pixel in the script.
3. The world hidden while the cover is fully over it (L3).
4. Shaders prepared once under the cover, before the bar starts (L4).
5. Best and biggest, and best done last: the maps with a fixed layout (city, airport, parking lot) baked once
   when the game is built, so loading only reads files. The loading page then takes a second or two instead of
   building the city. This is a big job; decide after steps 1-4.

### Step 6: one graphics setting, and a safety net
- Remove the low/high graphics choice from settings, as asked. After steps 1-5 everything runs at one quality.
- A **steady-60 safety net** that the player never sees: if frames start running late for a few seconds (a hot
  phone, a weaker phone), the world is drawn at a slightly smaller size until it catches up, then sized back up.
  This is what big mobile games do (Google's case studies: lowering resolution when hot gave the biggest drop in
  load and heat). On the T1 when cool it should never kick in.

### Step 7: check
- The full test route on a warm phone, every map and mode, the menus, the loading page, the showroom.
- 15 minutes of play in a row (Google's advice for heat), with the frame record.
- A before/after picture sheet of each look change for Raseel to approve.
- Fresh-eyes review and our bug pass, then the release build.

## 5. Questions for Raseel (my pick first)

1. **Pixels (step 2): A (whole game at 720 wide, everything a little softer) or B (only the world smaller, text
   sharp)?** My pick: try A first and show you side-by-side pictures. Switch to B only if the softer text bothers
   you.
2. **The safety net (step 6): yes or no?** My pick: yes. It is the only way to promise a steady 60 on phones
   weaker than yours, and on yours it should stay off.
3. **Rival effects:** if after steps 1-5 races are still short of 60, may rivals have slightly less smoke and
   shorter tyre marks than your car (about two thirds)? Your own car keeps everything. My pick: yes, only if needed.
4. **Baking the fixed maps at build time (step 5.5):** it makes loading near-instant but is the biggest single
   job. My pick: do steps 1-5.4 first, measure, then decide.
5. **The 120 Hz screen:** the game asks for 60. Keep 60 (smooth, cooler), or later allow 90/120 on phones with
   room to spare? My pick: keep 60.

### Raseel's answers (2026-12-21)

1. **Pixels:** try A first, show side-by-side pictures. It is a paid game, so it must not look worse: if A looks
   softer in a way Raseel notices, do B (only the world smaller, text and menus sharp), or keep full size and win
   the time elsewhere.
1b. **After the measurement:** option A looks fine to Raseel. Bring back the graphics setting as a choice
   between 1080 and 720 drawing (see "Option A measured"); low/high particles go.
2. **Safety net:** yes ("anything that helps"). Only the world is drawn smaller, only while frames run late, and
   sized back up when they are on time again; the HUD, text and menus stay sharp.
   Preview of option A, taken on the phone itself (screen set to 720 wide for a moment):
   `docs/perf-preview-720.png`, and the race start grid at full, 85% and 720 wide: `docs/perf-preview-grid.png`.
3. **Rival effects (and the effects in general):** yes. Raseel feels there are already a lot of particles, and
   that it is sometimes too much. Make the trails and smoke **a bit lighter and more subtle**, for every car,
   but not removed and not so faint that they can't be recognised: it must still feel like drifting. Show
   before/after pictures.
4. **Pre-baking the fixed maps:** decide after steps 1-5 are measured.
5. **Refresh rate:** keep 60.

**When building starts:** on a new branch made for this work (off `redesign`), so the current game stays safe.

## 6. Full list of findings (for the implementation)

Per area, with file:line, from the read-throughs (the line numbers are from 2026-12-21):

- **Core:** depth uniforms every frame (`depth.gd:406-493`); the over-car group full-screen and always on
  (`drift.gd:636, 1413-1489`; `depth.gd:268-283, 817-824`; `wonders.gd:333-356`); HUD redraw every frame
  (`drift.gd:1775`, `3270-3336`); `_top()` asks Android each call (`drift.gd:727`); the road as many Line2D nodes
  with mixed texture filters (`drift.gd:1171-1558`); warm-up nodes never freed (`depth.gd:243-252`); full 4x4
  inverse per vertex (`depth.gd:211, 262`, `ink.gd`); the height noise normalised pixel by pixel (`depth.gd:226`);
  ~100 sounds loaded at once on start (`_sound_setup`); a full-screen read-back on "drive again" (`main.gd:92`);
  the squeal still decoding at silence (`drift.gd:2349`).
- **World:** pictures baked while driving, up to 1600 px, re-baked after 200 px (`street.gd:494-727`); 3 ms
  building a frame (`street.gd:266-279`); mountains 3 columns a frame (`mountains.gd:92`); standing things as
  many small meshes (`street.gd:390-435`); never-culled boats, trees, rocks, bodies (`wonders.gd:213`,
  `depth.gd:629-668`); 2-3 see-through road layers and no mipmaps on road textures (`city_land.gd:842-921,
  1163-1183`); ink.png uncompressed; night effect (`night.gd`); overpass traffic rebuilt each frame
  (`depth.gd:867-937`).
- **Cars and effects:** dead smoke drawn (`tyre_fx.gd:206, 194`); rivals' every-frame effects when slow
  (`rival.gd:18, 198`); particles x cars (`tyre_fx.gd:192-230`, `smoke_fx.gd:69-89`, `dust_fx`, `leaf_fx`); 765
  slots walked per car per update (`tyre_fx.gd:154-294`); 4 layers per smoke blob (`smoke_fx.gd:155-172`); rival
  marks grouped 8 per node (`rival.gd GROUP`); rush race cars placed with 25 nodes and ~16 sounds each, one per
  frame (`rush_rival.gd`).
- **Maps and loading:** 26 ms budget (`city_land.gd:75`); double building (`city_map.gd:358`,
  `timed_map.gd:178`); long single steps (`city_land.gd:842-860, 1423, 1520, 394, 1091`; `air_land.gd:179`;
  `mall_land.gd:91`); work before the page's first frame (`city_map.gd:131`, `street.gd:131`, `air_map.gd:105`);
  spikes at the end (`city_map.gd:203`, `mall_map.gd:67-75`); shaders made at runtime (`city_map.gd:116`,
  `air_map.gd:107`, `mall_land.gd:1353`, `winter_map.gd:95`); winter uploads (`winter_land.gd:149-178`); mall and
  airport traffic and their looping sounds (`mall_map.gd:285-358, 745`, `air_map.gd:441-470`); winter redraws
  every frame (`winter_map.gd:542-544, 750-776`); rush block growth in one frame (`rush.gd:206-283`).
- **Menus and HUD:** showroom frames loaded in `_draw` and never freed (`front.gd:904-943`, `626-632`); one draw
  call per block piece and triangulation every frame (`lino.gd:183-300`); font sizes changing every frame
  (`drift.gd:3326`, `moments.gd:298`, `end_page.gd:194`, `map_load.gd:73`); save read every frame (4 places);
  safe area asked dozens of times (`lino.gd:489-504`, `front.gd`); home slides 10 MB each, blocking loads
  (`front.gd:1246-1257`, `map_load.gd:29`); home road worked out every frame (`front.gd:1292-1326`); pages redrawn
  when still (`front.gd:352`); the map painting moment (`map_draw.gd:256-335`); the pause grey effect every frame
  (`pause_note.gd:63-125`); the loading page's letter mask (`intro.gd:68-155`); old menu pictures loaded
  (`home_menu.gd:24-33`). The home film is off and not in the build, so it costs nothing.

Sources used for the approach: Godot's GPU optimisation docs (batching works only in the OpenGL renderer, and
texture/material changes break it); Google's Android game pages on frame pacing and on lowering resolution under
heat (Netmarble, NCSoft, Kakao case studies).
