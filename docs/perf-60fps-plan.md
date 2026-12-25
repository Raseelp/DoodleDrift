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
| 1 | Smoke that has already faded is no longer drawn | races, drifting | graphics chip -4 to -8 ms | done; part of the city-race jump below (not measured alone) |
| 2 | The extra layer for bridges only runs when a bridge is on screen | city races | graphics chip -2 to -5 ms | done; with 1-7: elimination 33-37 → 44-46 |
| 3 | Rivals' smoke is never worked out twice when the game is slow | races with rivals | main thread -2 to -4 ms | done (rivals step every 2nd frame, never every frame) |
| 4 | Smoke and leaves only check cars that are close | races with rivals | main thread -1 to -2 ms | done |
| 5 | The map's height values sent once a frame, not to each material | all city races | main thread -1 to -3 ms | done |
| 6 | The save file read once when a page opens, not every frame | start cards, pause, end pages | main thread -2 to -5 ms there | done; start cards 48-52 → 60-62 |
| 7 | Ask Android for the screen's edges once a frame, not dozens of times | everywhere | main thread -0.5 to -1.5 ms | done |
| 8 | The HUD and pages redrawn only when something changes, shapes kept | races, menus | main thread -2 to -4 ms | HUD blocks as one shape (HUD 2.7 → 1.2 ms); buildings joined, 2400×400 patches (draws ~570 → ~300); crowd near-list. Redraw-only-on-change not done |
| 9 | Each road piece drawn as one shape; overpass traffic built once | city races | main thread -1 to -3 ms | road strokes one mesh per piece (-30 to -75 draws); overpass traffic not done |
| 10 | Road building and street painting while driving limited and spread out | city races | main thread -2 to -3 ms, no stutters | not done |
| 11 | Growing and shrinking text without re-making the font each frame | big moments, loading | no hitches when text pops | not done |
| 12 | Smoke and tyre marks at 60% (fewer and lighter puffs, not just see-through) | races | graphics chip -1 to -3 ms | done (fx_light.gd); plus rivals in a bunch at half (PACK) |
| 13 | Big pictures compressed for the graphics chip | everywhere | memory -100 to -300 MB, cooler phone | not done |
| 14 | Garage keeps only the shown car's frames | garage | memory 1.06 GB → about 0.7 GB; swipes 57 → 60 | not done |
| 15 | Loading: build once a frame, not twice | duel, elimination loading | loading 7 → about 12 FPS | done: loading 7 → 23 FPS |
| 16 | Loading: small building steps with a 6 ms limit, city hidden under the cover, shaders ready first | all loading pages | loading about 12 → 50-60 FPS, same length or a little shorter | 6 ms slice + city hidden: 23 → 24-25 FPS. Blocked by single block steps of 40-140 ms (PC) / up to 0.7 s (phone): needs each block kind split |
| 17 | Graphics setting: 1080 or 720 drawing (Raseel's choice) | everywhere | 720: about +5 FPS (measured) | done (graphics.gd); 720p: graphics chip 15-19 → 13-16 ms in the pack, FPS about the same (processor-bound there) |
| 18 | Safety net: world drawn a little smaller only while frames run late | hot or weak phones | keeps 60 when warm; off when cool | not done (would only help the graphics chip; the pack is processor-bound) |

**Totals I expect in a city race (warm phone):**

| | Today | Expected after | Real (after) |
|---|---|---|---|
| Main thread per frame | about 28 ms | about 11-15 ms | scripts 8-10 ms + drawing callbacks ~4 ms + engine 5-6 ms in the pack |
| Graphics chip per frame | 18-25 ms | about 8-12 ms | 13-16 ms (720p) / 15-19 ms (1080p) in the pack; 4-11 ms on the start card |
| City elimination FPS | 33-37 | 55-60, 60 with the safety net | 56-58 spread out; 44-50 in the five-car bunch (phone 42-44 °C) |
| City duel FPS | 38 | 60 | not measured again yet |
| City time attack FPS | 33 | 60 | 57.5 (yesterday) |
| Start cards | 48-52 | 60 | 60-62 |
| City loading page | 7-18 | 50-60 | 24-25 (was 7), with a few 0.5-0.7 s pauses left |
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

## 7. Work log (branch `perf-60fps`, made from `redesign`; nothing committed yet)

### 2026-12-21 evening: done so far (all uncommitted on `perf-60fps`)

| # | What changed | Where | Switch |
|---|---|---|---|
| 1 | Faded smoke puffs get no size, so they draw no pixels | `tyre_fx.gd` step | none (bug fix) |
| 2 | Overpass traffic and the big bridge top got a size box, so the costly layer over the car only runs near them | `depth.gd`, `wonders.gd` | none (bug fix) |
| 3 | Rivals' effects always every other frame (never doubled when slow) | `rival.gd` drift_on | none (bug fix) |
| 4 | Quick distance test before each smoke-parting check | `wash.gd` (cx, cy, reach2), `tyre_fx.gd`, `smoke_fx.gd` | none |
| 5 | Height values sent to the materials only when they change | `depth.gd` update (`_sent`, `_sent_mats`) | none |
| 6 | Save read once for the pause page and the start card | `pause_note.gd` best_read, `timed_map.gd` card_cfg | none |
| 7 | Screen safe area asked once a frame | `ui/lino.gd` safe_area()/window(), `drift.gd` _top, `rush_gauge.gd` | none |
| 8a | HUD blocks drawn as one ready-cut set of triangles each | `ui/lino.gd` | `FAST_BLOCKS` |
| 8b | City buildings joined into one mesh per 800x400 patch once the city is built (286 draw calls -> ~25) | `towers.gd` | `MERGE` |
| 8c | Crowd: only people near the car looked at / drawn | `spectators.gd` | `NEAR_LIST` |
| 8d | Buildings: after joining, only the few left alone are looked at (was a 4-6 ms spike every 12th frame) | `towers.gd` singles | with `MERGE` |
| 12 | Lighter effects: puffs x0.7, each x0.85, tyre marks at 60% | new `fx_light.gd`, used in `tyre_fx`, `smoke_fx`, `drift.gd` marks_layer/live, `rival.gd` ground | `FxLight.ON` |
| tool | Frame report in the FPS meter: scripts ms, draws, items, engine render ms, per-part timings and peaks (also printed as FPSREP / FPSPARTS / FPSPEAKS / FPSENG lines; Android sometimes drops them) | `ui/fps_meter.gd`, `ui/fps_tail.gd`, timers in `drift.gd`, `city_map.gd`, `race.gd`, `street.gd`, `draw_node.gd`, `spectators.gd` | shows only with the fps meter on |
| tool | "auto drive" test switch: the car follows the race line at a steady drift, for repeatable tests | new `perf_drive.gd`, `ui/front.gd` test switches row 6, `drift.gd` apply_dev, `main.gd`, `city_map.gd` | save dev/autodrive (on on Raseel's phone now) |

Before release: take the timers out or leave them (they cost nothing while the meter is off); turn "auto drive" off on
the phone (settings > test switches).

### Measured on the phone (city, phone 37-41 °C, graphics setting "low" on the phone)

| Where | Baseline | Now |
|---|---|---|
| Elimination start grid | 51-52 | 60-62 |
| Duel / time attack start card | 48 / 52 | 60-62 |
| Time attack driving (own steering) | 33 | 57.5 |
| Elimination, own steering, pack spread out | 33-37 | 56-58 |
| Elimination, **auto drive, all 5 cars together drifting** (hardest case) | — | 43-46 |
| City loading page | 7-18 | still 7-12 (not started) |

Draw calls in a city race: ~450-600 -> ~190-380. Engine sending time 7 ms -> 4-6 ms.

### Where the hardest case (5-car pack, auto drive) spends its frame now
- Engine sending the drawing: ~6.3 ms (380 draw calls; rivals' layers and marks)
- Rivals' effects (`rivals_fx`): ~2.1 ms. Each rival's smoke costs twice the player's because the phone's "low"
  setting only ever thinned the player's (`rival.gd` never sets haze.density).
- Rivals' driving (`race_ai`): ~1.5 ms
- HUD: ~1.2-1.4 ms, crowd ~1.4 ms (draw + update), street ~0.9 ms, rivals' wet marks ~0.6 ms
- Graphics chip: 15-19 ms in the pack (smoke and marks overdraw) - also near the limit.

### Next steps (tomorrow)
1. Count the pack race's draw calls by layer on the PC (hide-each-layer test) and cut the rivals' ones.
2. Rivals' smoke: rival haze density follows the single setting, at about 2/3 of the player's (Raseel agreed
   to rivals lighter, Q3); maybe fewer slots walked per step in `tyre_fx.gd`.
3. Graphics setting: replace low/high with 1080 / 720 drawing (Raseel's choice); the 720 choice also cuts the
   graphics chip time in the pack. Then the safety net (step 6).
4. Loading page (fixes 15-16): build once a frame (`city_map.gd:358` + `timed_map.gd:178`), 6 ms budget, hide the
   city under the cover, shaders first.
5. Garage memory (fix 14), big pictures compressed (13).
6. Fill the "Real (after)" column of section 4a, then fresh-eyes review, bug pass, release build.

Test kit kept in `tools/perf/` (not exported): `meas.py <secs> <label>` (Android frame timings), `route.sh <row y>
<secs> <label>` (installs, opens the city mode on that map-page row, measures loading, start card, driving;
`AUTO=1` skips the steering taps, `NOINSTALL=1` skips the install), `build_release.sh` (signed release build; reads the
key from the Godot editor settings, never prints it). Output pictures and reports go to `tools_tmp/perf/`.

### 2026-12-22: done today (still uncommitted, branch `perf-60fps`)

| What | Where | Switch |
|---|---|---|
| FPS meter moved in from the corner (Raseel's screen guard hid it); second line shows engine time and the 6 dearest parts | `ui/fps_meter.gd` | meter on/off |
| Building patches widened to 2400×400 (fewer seams, ~40 fewer draws) | `towers.gd` CELL | `MERGE` |
| Road pencil strokes built as one mesh per road piece, shaped like Line2D (checked by picture) | `drift.gd` `_strip`, `_flush_strips` | `ROAD_MESH` |
| Smoke slots: only the used part of the ring is walked | `tyre_fx.gd` tail | none |
| Graphics setting is now 1080p / 720p (old "low" reads as 720p); particles no longer halved by it | new `graphics.gd`, `front.gd`, `run_settings.gd`, `drift.gd`, `main.gd`, `start_page.gd` | `Graphics.CHOICES` |
| Rivals in a bunch (2+ others within 700 px) make half the puffs and trail puffs | `race.gd` drift_on, `rival.gd` fx_base | `FxLight.PACK` (1.0 = off) |
| Loading: city built once a frame (also the live home picture), 6 ms slices, city hidden while fully covered | `timed_map.gd` `_laying_now`, `_under_cover`, `city_land.gd` LOAD_SLICE, `ui/live_home.gd` | `LOAD_SLICE`, `HIDE_UNDER_COVER` |

Found: in the five-car bunch the phone is processor-bound, not graphics-bound (720p barely helps there). The frame
is many ~1 ms parts: rivals' effects ~2 ms (trails 1.1-1.3, tyre smoke 0.8), rivals' driving 1.5, HUD 1.2, crowd
0.8, street 0.9, rivals' wet/torn marks 1, plus ~5 ms engine. The phone ran at 42-44 °C all day.

Next: (a) loading: split each block kind's filling (`city_land.gd` `_down`, `_dock`, `_square`, `_station`, `_flats`,
`_homes`, `_old`...) into steps without changing the random order (pictures must stay identical); (b) bunch: HUD and
rivals' marks redrawn only when they change, rivals' trail particles in packed arrays like tyre_fx; (c) garage memory,
pictures (13, 14); (d) duel and arcade measured; then review, bug pass, release build.

Raseel noticed (2026-12-22): a steady 45-55 FPS dips the moment the system navigation bar is swiped up. Code check: the
game is immersive (export_presets screen/immersive_mode=true), so the bars only lay over it; no game code reacts to them
(no resize, no focus change while they show). Likely Android-side: the bars over the game make the phone combine the
layers on the graphics chip instead of the display hardware, and/or the screen switches refresh rate (120 Hz for the
bar animation). To check with the phone: `dumpsys SurfaceFlinger` (composition type) and the display refresh rate
while swiping, with the frame report on.

### 2026-12-22, second sitting
- Separate drawing thread (rendering/driver/threads/thread_model=2): crashes the game at random moments in its first
  seconds (engine fault "Index p_index = 0 is out of bounds", not ours: a tiny test project runs). Turned back off.
  The FPS meter skips its engine read-backs when it is on (fps_meter.gd THREADED), harmless otherwise.
- Race HUD place/lap/gap panel on its own layer, drawn again only when it changes: race.gd PLACE_ALONE. HUD 1.2 -> 0.3 ms.
  Pack 52.6 fps (was 44-50, phone 37 C).
- Leaves and dust: quick too-far test before the parting maths (leaf_fx.gd, dust_fx.gd). No measurable change.
- Crowd strokes as one triangle set: spectators.gd QUAD_LINES + brush.gd line_quads. draw_multiline with a width is
  one renderer item per stroke: the crowd was 1227 of the 1540 items in a pack frame. Pictures match at 6x zoom.
  NOT yet measured on the phone (the phone was taken back mid-run).
- Next: measure QUAD_LINES on the phone; other thick draw_multiline users (97 call sites) per frame; mud trail
  (rxt_mud 0.6 ms); rivals' wet marks (0.45 ms); race_ai (1.2-1.5 ms).

### 2026-12-22, third sitting: the phone held at 1.23 GHz
Raseel's target: 55-60 FPS in the elimination race even on a low-battery phone, whose fast cores Android holds at
1.23 GHz (charging, battery 12-23 %; cpu6/7 scaling_max_freq 1228800, the rest 1516800, thermal status 0). Measured
there (auto drive, 15 s of the five-car pack, `tools/perf/route.sh 1965 15`):

| Run | What changed | FPS |
|---|---|---|
| i5-i7 | first runs at the cap | 45-46 |
| i8 | panel split, crowd half rate, mud packed, CALM_US | 47.5 |
| i9 | + safety net | 49.2 |
| x1 | (test only) street pictures hidden | 52.2: the street was worth ~3 fps |
| i10 | street grid squares, 512 px, first version | 47.9 |
| i11 | squares 512 px, lazy checks, several pieces a paint pass | 51.8 |
| i12, i13 | squares 1024 px | 53.4, 53.1 |
| i14-i16 | + rivals' wet marks every other frame | 50.8 (phone slower that run), 53.4, 52.8 |

Stopped there at Raseel's word (battery 12 %): to measure again on a charged, cool phone.

| What | Where | Switch |
|---|---|---|
| Street pictures as one grid of 1024 px squares instead of one picture per piece: 223 draws instead of 270, picture memory 72 MB instead of 112, street script 0.10 ms instead of 0.54 (PC). Each piece is painted cut to the outline its own picture had, so the look matches (compared by picture with the camera held still) | `street.gd` `_bake_cells`, `_bake_cell`, `_queue_cell`, `_drop_far_cell`; `city_land.gd` show_round; `city_map.gd` `_laying` | `street.gd` `CELLS`, size `CELL` |
| The street lays out at most 1 ms a frame once the race runs (was 1.8) | `street.gd` | `CALM_US` |
| Safety net: when frames run late for half a second, rivals' smoke works every 3rd frame and all cars make 70 % of the puffs; back to normal after 2 s on time | new `safety_net.gd`, `city_map.gd`, `race.gd`, `rival.gd` | `SafetyNet.ON` |
| Crowd worked out and drawn every other frame | `spectators.gd` | `HALF_RATE` |
| Mud trail's lists built in one go | `mud_fx.gd` | `PACKED` |
| Rivals' wet marks drawn again every other frame (at once when one starts or ends) | `rival.gd` | `WET_HALF` |
| Tried and switched off: rivals' wet mark tip on its own layer (cost more) | `rival.gd` | `WET_SPLIT` false |
| Tried and switched off: crowd strokes as one triangle set (script time ate the saving) | `spectators.gd` | `QUAD_LINES` false |

Left at the cap (per frame): engine drawing ~5 ms (about 240 draws), rivals' effects ~2.4 ms (haze, mud, marks, trails),
tyre smoke 0.6, crowd 0.6, camera 0.4. Spikes: a street square being painted (up to 6 ms in one frame), the place panel
redrawn (up to 4.5 ms). Ideas next: paint a square over two frames; rivals' marks merged; the place panel's blocks.

### 2026-12-22: bug pass over all the speed work (three fresh reviewers, each finding checked and fixed here)
| Fixed | Where |
|---|---|
| "Lighter tyre marks" also made the Okami's paper tears see-through, and marks on bridge decks weren't lighter: now only the tyre marks' own colour is lighter | `drift.gd` `_skid_tris`, `rival.gd` `_draw_wet` (layer fades removed) |
| Lamps, bins and other small things joined into building patches didn't fly when hit: the hit and the put-back now move their points inside the patch | `towers.gd` merge (`merged_in`, `merged_at`), `roadside.gd` `_mesh_of` |
| On the endless road the street's waiting list kept growing (squares left behind whose pieces were gone) | `street.gd` `prune` |
| A freed piece in a typed variable stopped the square check (debug runs) | `street.gd` `_cell_live` |
| Rivers and landmarks laid after the first squares drew over every later street piece: they now start a new layer of squares above them (the city race still needs only one) | `street.gd` `cells_gen` |
| Buildings alone in their patch drew under all the patches: they are joined too | `towers.gd` |
| Race place panel: stale in a duel of two same cars; stayed on the frozen pause page when the app was left mid-race; redrawn every frame of the 3-2-1 | `race.gd` `_place_alone`, `pause_note.gd` `_show_hud` |
| Safety net: carried its state from one map to the next and never ran in rush; counted slow-motion time and load stalls | `safety_net.gd` `reset`, step in `drift.gd` |
| City hidden under the loading cover until the fade began: its first (heavy) drawing was the fade's first frame. Now shown under the cover once built | `timed_map.gd` `_under_cover` |
| "720p" on a screen narrower than 720 drew more, not less | `graphics.gd` |
| The engine timed its drawing every frame even with the meter off | `ui/fps_meter.gd` |
| Auto drive could run from an old save in a version without the test switches; it didn't start from the car after a retry | `city_map.gd`, `perf_drive.gd` |
| Crowd's near list could miss a swapped list of the same size; spare wet-mark layer made for nothing; comments | `spectators.gd`, `rival.gd`, `smoke_fx.gd`, `street.gd`, `towers.gd` |

Raseel's answers after the bug pass (2026-12-22):
- Rush rivals make fewer puffs too while frames run late, as race rivals do: done (`rush_rival.gd` `_puffs`, switch
  `SafetyNet.ON`).
- Garage and pit drawn at 720 when "720p" is chosen (`showroom.gd` 302/397/440/765 and `start_page.gd` 320 size from
  the window, not the root viewport; the font warm-up then warms the wrong sizes): yes, as its own small job **after**
  the next phone measurements.
- Next sitting: phone charged and cool, then measure the elimination pack at the 1.23 GHz cap again.

### 2026-12-22: second bug pass (the whole diff read again, the first pass's own fixes included)
| Fixed | Where |
|---|---|
| Someone hit just before a restart came back twice: the crowd now takes the hit ones out a moment later, and the restart added them again. Put back only if no longer listed (tested on the city race) | `city_map.gd` `_reset` |
| A comment that said the safety net counts game time | `safety_net.gd` |

Looked at and left: on the endless road a street square keeps showing scenery whose piece was dropped, until the square is
far from the car (before, it went with its piece). Over ~237,000 px of road no new piece was ever laid over such a leftover,
so a fix that cleared them was written, measured, found to change nothing and taken out again.
Not measured on the phone since the two bug passes.

### 2026-12-23: the camera that moves in steps, with the FPS steady (Raseel, elimination, mostly while drifting)
- **Not the camera's maths.** On the PC, 60 s of real steering in the elimination and in just drive (84 to 89% drifting):
  the camera's step changes by 0.1 px or less from frame to frame; every one over 1 px was a knock or a landing.
- **Likely cause, not yet seen on the phone:** the screen going back to 120 Hz at a touch. The game asks Android for 60
  (game.gd `_sixty`), but with the kind meant for films. In Android 12 to 14's source (RefreshRateSelector.cpp) that
  kind lets a touch raise the screen to its fastest; the kind for games blocks it. At 120 Hz, 60 frames a second are
  held for 1, 2 or 3 refreshes unevenly: steps, with the FPS meter still at 60. Holding a side is a touch.
- **Changed:** `setFrameRate(60, 1, 1)` to `(60, 0, 1)`.
- **To check on the phone:** the screen's rate (`dumpsys display` / `SurfaceFlinger`) while holding a side, before and after.
- **If steps remain:** the game's own 60 timer and the screen's 60 are two clocks that drift past each other; next try
  is letting the screen alone set the pace.

### 2026-12-23: winter park and parking lot (Raseel on the phone: about 30 FPS, and 40 to 50 in front of the mall)
Measured on the PC only (eliminations, driven by the test driver); not on the phone yet.

| | Things drawn a frame | Preparing the drawing | Scripts |
|---|---|---|---|
| Winter, before | 763 to 803 | 2.6 to 2.7 ms | 2.5 to 2.6 ms |
| Winter, after | 261 to 272 | 1.2 ms | 2.3 to 2.4 ms |
| Parking lot, before | 259 to 262 | 1.3 to 1.4 ms | 2.7 to 2.9 ms |
| Parking lot, after | 206 to 208 | 1.15 ms | 2.4 to 2.5 ms |

- **Winter, painted pieces** (winter_land.gd `HIDE_FAR`): every quarter in memory was drawn, about three in four of them
  off the screen. Those are hidden now (each looked at every third frame, 70 px to spare), and empty ones are not made.
  72 stops while driving, on a phone, a phone on its side and a tablet: not one pixel different from drawing them all.
- **Winter, small things** (winter_land.gd `JOIN`): nine sheets, a shadow and a dot are one picture (3464 x 3530), so a
  square's rocks and posts are one draw, not one for each change of sheet.
- **Parking lot and airport, asphalt** (mall_land.gd `PIECE`): 3 x 3 squares are one piece (372 -> 70, 320 -> 72).
  Airport elimination: 259 -> 222 things drawn.
- **Parking lot, what is in the air** (mall_map.gd `HALF_AIR`): flags, balloons, fountains, steam and standing pigeons every
  other frame, between the crowd's frames. Pigeons flying near the car: every frame.
- **Crowd** (spectators.gd): who is on the page is worked out with less repeated work.
- Loading time and memory: about the same. Start over, leaving, turning the screen, knocking things over: no errors.
- **Next, on the phone:** both eliminations, with the FPS and which part is late (processor or graphics chip).

### 2026-12-23: car looks (phase 4), checked for speed
PC only; not on the phone yet. The pictures keep their look.

- **Making a car's pictures** (car_bake.gd): shrinking, fixing the edges and copying go to another thread, a row is read a
  frame after it was drawn, and the eight cars are built one a frame. Longest stop 200 to 270 ms -> 28 to 41 ms (the first car
  after the start 82 ms: its shader is made ready); each of the eight rows about 40 ms -> 17 to 22 ms at 60 a second. It takes
  0.95 s in all instead of 0.6 s, with the game running. Against the pictures before: at most 1 of 255 different.
- **Smoke tab** (paint_page.gd `_dot`): its 140 circles are drawn from a few ready spots. A frame 5.2 -> 1.9 ms.
- **Fine as it was:** the garage and the paint page (the 3D car is not drawn again while it stands), the trail's colour, and
  races: winter and parking lot eliminations with a special paint and a blue trail against a plain car, 4.8 / 4.75 and
  4.9 / 4.9 ms a frame, same number of things drawn. The pictures were ready before the race began.
- **On the phone:** the first use of the paints' shader, and the upload of the finished sheet (about 12 MB, once a look).

### 2026-12-23: after the second bug pass over phases 3 and 4
PC only. The looks are the same (paint page pictures: at most 1 of 255 different).

- **"use it" on the page of a won paint** (pause_note.gd `_special_done`, car_bake.gd `stand_in`): 30 to 33 ms -> 3 to 8 ms.
  Reading the 3D car's picture back stays (3 to 4 ms); shrinking it and its edges go to another thread. The stand-in is there
  0.05 to 0.12 s after the tap (the car comes in at 0.5 s), the real picture at about 1 s.
- **Opening the paint page:** the first time 110 ms -> 12, each later time 55 -> 4 to 7 ms. The cars' own 3D shader was let go
  with the last car and compiled again at each visit: live_car.gd keeps it (`ink`). And front.gd makes that page's car ready
  once the garage has stood still for 0.6 s (`side_done`): the first compile (about 70 ms) falls there, where little moves.
  Tapped sooner than that, the page opens as before. The garage holds the paint page's 3D picture (930x571) from then on.
- **Garage in and out seven times:** nothing left over (nodes, orphans, memory the same). Opening it with a painted car still
  takes one frame of 20 to 26 ms (a plain one 13), 40 the first time.
- **All together:** city elimination, storm at night, special paint, red wheels and blue trail 3.9 ms a frame, a plain car
  3.6 to 3.9; the evening before it 3.8 against 3.7. (Run before the paint page change, which races do not use.)

### 2026-12-23: police chase, checked for speed
PC only (window 1080 wide, cut short by the PC's screen). Drawn pixel for pixel as before (18 pairs of the ring, the points and the gold strip,
by day, dusk and night, and the strokes and blocks on their own).

- **Heaviest: what is written on the screen**, not the siren. On a stopped picture it was 59 of 242 draws and 0.5 ms of script.
  - `rush_heat.gd`: the 26 strokes at the edges go in one draw (each was its own). The checkpoint rush gets this too.
  - `chase_gauge.gd _keep`: the ring and the points' block are nodes of their own, drawn again only when what they show changes;
    the drift and the gold strip each frame, only while there are any.
  - `ui/lino.gd block`: the small cuts over a block's edge line (all blocks at night) go in one draw. Every page gets this.
- **Driving, two runs each:** day 3.2 and 3.6 -> 2.7 and 2.8 ms a frame, night 3.7 and 4.3 -> 3.1 and 3.4; about 35 fewer draws.
  The checkpoint rush, with the same changes: 2.9 and 2.9.
- **Left as it is:** the siren's paint (2 draws, under 0.1 ms of the graphics chip here; `BIG` is the whole width of a sprite, so one covers
  about 9% of a 720x1604 screen by day and 16% by night, and its ground shader works on the corners only); `police.light()` 0.03 ms off the screen.
- **Caught:** no stop as the page comes (three runs, worst frame 17 ms at 60 a second); the page 2.0 ms.
- Pause, go on, caught and again three times: the ring and the points come and go with the rest, no orphans.
- **On the phone:** real FPS, and how much of the chip the siren's paint takes.

### 2026-12-24: the chase's escape, checked for speed
PC only.

- **Changed, `chase_gauge.gd _gold`:** the gold in the rim is a node of its own (part 1; the points' block is now 2, what comes and goes 3).
  In a burst it runs out every frame, and the whole ring was drawn again for it: at 60 frames a second 100% of them, 0.17-0.18 ms each.
  Now the ring is drawn in about 22% of them and the gold (0.03 ms) in all: about 0.1 ms a frame less in a burst. While it only fills there
  is little to gain. Too small to show in the whole frame's time, which differs more than that from run to run (burst 2.9-5.5 ms).
  The ring old and new in 7 states, day and night: 0 pixels different.
- **Left as it is:** the fire 0.07 ms a frame, only in the burst; `escape.gd step` with the bend and the edge 0.006-0.009 ms;
  `Brush.fill` far down the road 0.019 ms a shape instead of 0.010, only as a place is drawn.
- **A long run,** to 34600 px: 3.1-3.6 ms a frame all the way, no slower at the end. `police.drove` had 2475 numbers by then (10 KB),
  the road stays at about 520 points, no orphans.
- **Single slow frames** (71 and 72 ms in two runs with the new ring, 99 ms in one with the old) were not there in four more runs, two of
  each; the worst was 27 ms. No cause found.
- **On the phone:** real FPS in a burst.

### 2026-12-24: the five getaways, checked for speed
PC only. The fifth (night, storm) and the first (by day), driven by a test to the garage, through the door and on to the win page.

- **Changed:**
  - `rush_sky.gd`: the four thunder sounds are read as the game is made. Each clap read its file from the disk while driving: a stop of 10 and
    22 ms in two runs, under 1 ms since. The checkpoint rush had it too.
  - `chase_gauge.gd _points`: the number is a part of its own (3; what comes and goes is 4 now). While points came in the whole block was drawn
    again every frame, 0.25-0.27 ms; now the number every frame (0.08) and the block in about 25% of them (0.23): about 0.14. The endless chase too.
  - `getaway.gd pic`: the car on the win page is read in the background from the moment the game turns in. It was read as it popped up: 5 ms here,
    64 ms the very first time from the disk.
  - The points' block old and new in 6 states, with and without its night edge: 0 pixels different.
- **Left as it is:** the garage's mesh 0.9-1.6 ms, once, far up the road (that frame 12 ms with the piece of road, as others with one);
  the door 0.35 and the ground under it 0.12-0.17 ms a frame for 0.27 s (5.0-5.1 ms a frame in all, no more than driving there);
  the way in 0.02; the picture on the win page 0.25-0.33 ms, the page 1.4-1.8 ms a frame once it stands;
  the chase's page in the menu 1.4 ms a drawing (the rush's 1.3), `_chase_best` 0.01 of it, and nothing is drawn while it stands still.
- **On the phone:** real FPS, above all the fifth in the storm.

### 2026-12-24: the getaways a second time, after the bug pass
PC only, at 60 frames a second. Getaways 2 to 5 driven to the win page; caught and wrecked in the getaway and in the endless chase.

- **Changed, `rush_heat.gd`:** the race's tune is read in the background beforehand (`_choose`, `_chosen`) and held. It was read from the disk as
  the police set off, or a race of the checkpoint rush began: 4.5-5 ms here, 18 and 22 ms in runs just after the files were copied. Now
  `step` is 1.2-1.8 ms in that frame, most of it starting the player.
- **Left as it is:**
  - `night.gd relight`: the patch made again takes 0.11-0.22 ms a frame (0.56 at the most) for the 17 frames of the door; the fullest patch
    of a rush road, 8 lamps, 0.10. By day it is made too, 0.11, unseen.
  - `police.come_by` under 0.01 ms, `_open_edge` 0.004, the sea cut by 48 points 0.024 against 0.021 by 4.
  - Caught and wrecked: no slow frame, but one of 60 ms as the strip first read the car's small picture. The menu reads it before in a real game.
- **Seen, not of the getaways, not touched:** `street.gd top_up_pool` makes canvases while driving, mostly 1-4 ms, 15 and 22 ms once each; single
  steps of the ground being laid out up to 13 ms. `radio.gd` reads the next track from the disk as one ends. Worth a look on the phone.
- **The eight look changes after it, nothing changed for speed:** the red ink after dark (`night.gd` SHADE, RED_K) is sums only, no more
  lookups: a full 1080x2400 screen of the night effect 0.67-0.73 ms without and 0.70-0.72 with it, 0.78-0.84 and 0.80-0.84 on a wet road (the
  effect drawn 40 times over, a PC's graphics chip): about 0.01 ms. The chase's page in the menu 1.4-1.8 ms a drawing, also as it goes over
  from one row to the other, nothing while it stands; the small doors 0.014 each; the strip on the lost page 0.17.

### 2026-12-24: on the phone, its fast cores held at 1.23 GHz (warm, 41-43 degrees, battery 48%)
Eliminations. NOT in the game on the phone yet (measured in a second app, "DD perf").

| Map | Before | Lap 1 after | Last lap (dark, rain or snow), before LEAN |
|---|---|---|---|
| Parking lot | 38.5 | 49.9 to 51.9 | 39.5 |
| City | 35.3 | 50.9 to 52.8 | 38.4 |
| Winter village | 36 to 40 | 43.2 to 48.1 | 39.5 |

The main chat took pictures of the screen from 12:41 to 13:13, so some of the "before" may read low. 55 to 60 is not reached yet.

- **Switches, each one alone puts the old way back:** `night.gd THIN` (evening without the glass) and `LEAN` (below), `fx_thread.gd THREAD`
  (smoke, leaves, dust, spray and tyre smoke on another core), `drift.gd LIVE_KEPT`, `winter_land.gd REUSE` (ground pictures used again),
  `winter_map.gd LIFE_HALF` (people, cows and smoke at 30 a second), `spectators.gd AHEAD` and `mall_map.gd AIR_AHEAD` (crowd, fountain,
  birds, flags and fire on another core, `made_ahead.gd`). `game.gd` puts the game's thread first (Android, no switch).
- **What the dark laps cost, one thing off at a time (city):** the glass 4.5 to 5 ms a frame, rain and lamps under 1 ms each.
- **`LEAN`:** the lamps' light with its reflections on the wet road is worked out in the light's own small picture, and the glass only lays it
  on. PC: the same picture (3 of 255 at most, city and winter, dry, wet and misty), and in place in the first frame after the camera moves.
  **Its gain on the phone is not measured yet.**
- **Tried and dropped:** the world drawn into a picture of its own for the glass to read (28 FPS against 38); winter's ground as one array
  of pictures (writing to it while it is on the screen stopped the phone for 44 ms).
- **Found in the check and mended:** `city_map.gd` start over waits for the crowd's work before it stands people up again.
- **Stopped here on Raseel's word.** Not finished on the PC: every colour, water too, through the old and the new night was compared for one
  hour of the evening only (the same), not for full night, rain and mist; quick repeated start overs on the parking lot and winter maps.
- **Bug pass on this part (2026-12-24, main chat), PC only:** old and new night compared on all four maps, eight hours and weathers at three
  places each: the same (8 of 255 at most); only the evening after a night differs, where the old one kept faint lamp glows. Start overs
  and leaving at odd moments on the city, parking lot and winter: nothing left behind. Tyre marks and rips: point for point the same. Mended:
  smoke, leaves and dust could stay drawn when all of it went in one late frame (`catch_up`); the crowd's cut strokes (`cut_`) were kept for
  ever on an endless road; the winter ground came late at 30 frames a second (three pieces a frame when many wait); the two new files were
  missing from `start_pieces.gd`. Also `race.gd _between`: a lead under 56 px read 0.0 s.
- **Speed check of that bug pass (PC, winter, 24 s each at 30 and 45 frames a second):** nothing else in it costs time. Three ground pieces a
  frame against two: the same pieces in all, none late on the screen either way; three at once in 31% and 20% of the frames, 0.54 against
  0.37 ms here (on the phone about 1 ms more in such a frame, a guess). Kept, as two did come late on the phone in 9 of 1188 frames.
  To be timed there: if it shows, back to two in `show_at`.
- **Still to do on the phone:** `LEAN`, all three maps on lap 1 and the last lap, the chase, the fifth getaway in the storm, the rush.

### The city's match-day fair (2026-12-24)

The railway station beside the road before the stadium is gone; `scripts/city_fair.gd` stands there (Raseel: its tracks ended on blank paper, and the row of taxis looked copied).
What turns is not joined with the buildings: the big wheel (a material of its own, turned in the shader), the flying chairs and the dodgems (three nodes that rotate). `turn` does nothing further than 1500 px from it.
Beside it, on the PC, against the station: 194-202 draw calls became 202-210, triangles +6 %, time per picture within the noise. Not measured on the phone. The rest of the city is as it was (the random numbers are set back after it).

### 2026-12-24: the match-day fair, speed check (PC only)
The same drive past it (way points 1600 to 1740, 540x1204, no frame limit) with the fair and with the railway station, twice by day, once in
the dark and rain.

- The middle frame: 5.43 and 5.34 ms against 5.34 and 5.29 by day, 6.25 against 6.17 at night. Draw calls +4 to +5, triangles +4 to +5 %.
- No jerk stands out as the big wheel (its own shader) comes on the screen: the worst frames of the first pass were 13 to 18 ms with the fair, 10 without.
- Nothing changed for speed. **On the phone:** that first look at the wheel, straight after an install.
- Seen, not of the fair: the first frame of full night takes the drawing 44 to 46 ms here, with both. Most likely the night's shader being made
  ready; in a race it would come once, as it gets dark. To be looked at on the phone.

### 2026-12-24, evening: the chase's longer boost, speed check (PC only)
One drive, the kinds in turn, two times 5 s each by day and in the dark and rain (540x1204, no frame limit; each kind had its own stretch of road).

- The middle frame by day: 2.36 ms at the car's own speed, 2.95 with the flames only, 2.77 with the whole boost. At night 3.83, 4.24 and 3.83.
  So 0.6 ms at the most, part of it the road being another. Twice as long costs no more in any one frame.
- Quicker, the road is laid sooner: frames over 14 ms by day 12 in 10 s of boost, 1 at its own speed, 0 and 1 at night. In a second run the parts
  named most in slow frames were `street.gd`'s laying steps, 3 to 7 ms each: an old cost, now more often. Too coarse for the phone, perhaps.
- A whole boost of 8.75 s at 45 and at 30 frames a second: the road at least 2300 px ahead all the time, never more than one piece waiting.
- Nothing changed. **On the phone:** a boost by day. If it stutters, cut the laying steps smaller (`street.gd _dress_tasks`).

### 2026-12-24, night: the breaking car and the rush's police, speed check (PC only)
Silvia, Skyline, Datsun and Evo; 1080x2400 asked for (the PC's window is lower), no frame limit, one crash also at 30 frames a second.

- **Changed, three stops that came on the road:**
  - `crash_view.gd _warm`: the shaders of the breaking are built in the first frame, under the cover. Before, 78 to 97 ms just as the cover had gone
    (once for each start of the game), and the 14 to 23 ms step before it is now 0.3 ms. The first frame under the cover takes that much longer.
  - `crash_break.gd bit`: the glass's mesh and material are kept, and drawn once in `_warm`. Before, 24 to 27 ms at the first blow; now no frame over 14.
  - `rush_police.gd kept`: the siren's light (4 pictures, 2 shaders) and its sound are read as the run begins. Before, 27 ms each time the police car was made,
    300 m before a station, and about 110 ms the first time its light was drawn; now under 2 ms, and no frame over 14.
- **Looked at and left:** the slow motion and the end page cost no more than driving in the rush (Silvia: 2.4 and 2.2 ms against 2.4); in the chase the slow motion was
  3.5 against 3.1. At 30 frames a second the breaking's own sums are 0.6 ms a frame. The biggest part ("body") takes 3 to 4 ms to build, in one frame.
- The police stretch: 3.6 ms against 2.7, two passes, most of it the second car; the open dial is 0.08 ms of it.
- Memory over six crashes, rush and chase: level (static 241 to 242 MB, no orphans, video memory up and down with the road). Getaways not run here.
- **On the phone:** the start of a first run, the first crash, the slow motion (the 3D picture is up to 1100 px wide there), the police stretch.

## 2026-12-25: driving at 720p, everything else at 1080p (replaces fix 17)

Raseel: "make the gameplay in 720p and the rest, the UI and everything outside the gameplay should be 1080p", and the HUD at 1080p too. The 720p/1080p choice is gone from all settings pages; the old value in a save is ignored.

- `scripts/graphics.gd` (a child of main.gd) draws the driven world into a picture 720 wide and shows it under everything else. Gauges, buttons and pages are drawn over it at the screen's own sharpness. Home, map pages and garage are not in it at all. `ON := false` turns it off (all at 1080p).
- The world as a layer over the map (night.gd's glass, rain, thunder) is put in the 720 picture as it is made (`Graphics.over_world()`). A new layer that belongs to the world and not to the HUD must do the same.
- Any new shader that goes by screen pixels in the world must use `Graphics.to_px()`, as the hole under the bridge towers does.
- Visibility layer bit 10 is taken by this. Screens that are 720 wide or less draw as before.
- The breaking car's street picture is made at the 720 size too (`crash_view.gd _across`).
- The "garage and pit at 720" idea is dropped: they are 1080p by this decision.
- PC check, picture against picture: the world is the same as the old 720p (mean difference 0.3 of 255). Costs one more draw a frame and about 0.05 ms of script side. PC graphics time was no higher than before. FPS on the phone: not measured.

### Same day: the rewritten crash, the chase boost button
- `scribbles.gd save_seen()`: no save written if nothing changed (it took about 5.5 ms in the crash frame).
- `crash_view.gd _size()`: the street picture gets its size a frame later (about 3 ms out of the crash frame).
- `crash_kit.gd shaders()`: a paint's shader is kept when the paint changes.
- `crash_break.gd`: the step is about 22 % cheaper; 40 runs old against new, none different.
- Leaving the road: 10.7 to 21.5 ms before, 8.2 and 11.5 ms after (PC, two crashes each kind). Sparks at most about 0.5 ms, the burn at most about 0.3 ms: left alone.
- `crash_view.gd setup()`: the end page showed no wrecked car (its camera looked into an empty 3D world). `find_world_3d()` instead of `world_3d`. Seen frame by frame at 1080 x 2400: same shape in the street and on the page.

### 2026-12-25: what covers what (the drawing-order fix), speed check on the PC
- `spectators.gd _sort_some`: 67 to 78 us a call before, 40 to 44 after, every other frame. `_behind_house` looks through the ground squares itself and tests a building's box before its corners; 7,662 answers old against new, none different (rush, city).
- `_again`: 12 to 19 us before, 5 to 7 after (`made_ahead.gd has_low`).
- A planned bridge (`under_spans`): 0.26 to 0.5 ms, once per bridge, with 48 to 99 things standing. Left alone. So are `_new` (about 0.03 ms a thing while driving) and `covers` (2 to 5 us).
- Frames at 60 on the PC in rush, chase and city, 99 % under 17.3 ms; no slow frame from this. Not measured on the phone.

### 2026-12-25: the fire hydrants, speed check on the PC
- The hit frame, before: `_break` 1.5 to 3.8 ms. Of it: the two hit sounds about 0.9 to 1.2, the puddle's net 0.4 to 0.9, all else about 0.3.
- **Changed:** `hydrants.gd _net`: the net is made as the car comes within 600 px and kept, not in the frame of the hit (12 hydrants on the open road: the same net to the last number). A hit with its net ready: 1.05 ms in one timed case.
- **Changed:** the water's shader leaves early where nothing is to be seen, and leaves out sums that come to nothing. 30 more puddles cost the PC's graphics about 0.9 ms before, 0.3 to 0.4 after (1080x1000; the readings jump, the lowest are compared). City, airport, parking lot and winter, picture against picture: the water is the same.
- **Changed:** `depth.gd update`: a material new in the list gets everything, the others only what changed. One more in the list: 182 us before, 78 after; one less: 105 and 44.
- **Looked at and left:** `shapes.res` 7 ms to read, once; `step` 0.04 to 0.1 ms; `wet_at` 6 us; the jet (2,900 triangles, up to 4). `_by_stone` (parking lot) about 20 ms in all, once, as the lap is laid.
- **Open:** every hit sound in the game opens its ogg as it is played, about 0.45 ms each here. Short ones as WAV would likely cost less: not tried.
- **On the phone:** the first hit of a run, and four jets with their puddles on the screen.

### 2026-12-25, later: hydrants that every car can break, speed check on the PC
- The worst made by hand (all 8 broken, four rivals and you at the water of two): about 0.19 ms a frame in all, `step` 0.11, the others' grip 0.05, `comes` under 0.01. An elimination on the parking lot as it is, with nothing broken in it: `step` 0.07 to 0.1 ms, 60 frames a second.
- **Changed:** `hydrants.gd _hose`: the two hiss sounds are made in `_warm`, at the start of the map. Before, one each in the frame of the first two hits: 1.6 to 2.3 ms on top of the hit. Heard as before.
- Looked at and left: a rival's hit 0.6 to 1.2 ms; one more spray 0.1 to 0.2 ms the first time; the flying hydrant's clang about 1.1 ms (two sounds, the ogg opening named above).
- **On the phone:** a rival's hit and the first hit of a run.

## The loading page at once (2026-12-25, asked by Raseel)

- Seen: after a tap on "drive" the old page stood still until the new scene was read and made, as its loading page is part of it.
  On the PC, several runs at once: city 1.2 s, checkpoint rush 1.8 s, just drive 0.5 s, home and start over 0.25 s.
- Now `main.gd` `_with_page` puts `ui/go_page.gd` up first and does the work behind it, reading `start_pieces.gd` MAPS a few files a
  frame. On the lap maps `ui/map_load.gd` goes on from it (`on_from`). Start over keeps its rubbing out; the page goes darker with
  three dots until it begins. Switch: `main.gd` AT_ONCE.
- Left: making the scene itself is still one long frame (`_ready`), so the dots stand still for a moment.
- After adding a script or a preload to a map: make start_pieces.gd again (tools/make_start_pieces.gd).

### 2026-12-25: the new splash and the loading page, speed check on the PC

- **Changed:** `hydrants.gd _warm`: the village's stump picture is read as the map starts. Before, in the frame of the first hit there: 2.5 to 5.5 ms; now 0.7 to 0.8.
- The splash, left as it is: 30 more on the screen cost the graphics about 0.1 ms (720x1604), the same as 30 more jets. `_throw` about 0.06 ms, `_fall` with 14 in the air 0.02
  (0.09 at most), the camera's list with one more material 0.1. Five cars throwing all the time: no frame over 17.5 ms, the first splash included.
- Five hydrants broken and driven through, city and winter: `step` 0.14 to 0.18 ms (0.4 for the slowest twentieth), no frame over 17.6 ms.
- The loading page (1080x2400, files already in the PC's memory): the longest frame 0.4 to 0.5 s instead of 1.2 to 1.4. Until the map is ready it takes about as long as
  before on the lap maps, in the rush 0.1 to 0.4 s more. Hiding the old page behind it made no difference: not done.
- **On the phone:** the first splash and the first hit of a run, and how long the rush takes to load.

### 2026-12-25: the open road timed on the phone before the fuller road

- The table is in [open-road-plan.md](open-road-plan.md) ("Timed on the phone before anything was added"). Compare the fuller road with it: just drive, day, 720p, town, docks and mountain pass.
- What the new things cost on the PC is not the phone's time. To look at first there: the ground patches' memory, the frame in which a patch is put down, and trains, boats and birds together.
- **After it was built (PC only, not on the phone):** 30 to 80 draws more a frame, a mountain step in three frames, ground patches drawn only where the screen shows them. Numbers in the same file, "Checked on the PC". `scripts/open_more.gd` switches each thing off to compare: GROUND costs the most, then HILLS with LOOKS.

### 2026-12-25, night: the fuller open road, bug pass and speed work on the PC

Not measured on the phone. The longest script frame of a drive, before and after (60 FPS, same seeds, 380 px/s; runs vary by a few ms):

| Drive | Before | After |
|---|---|---|
| Highway with the big bridge | 36 ms | 8.9 to 10.4 (16.9 once, page pictures not yet read ahead) |
| Mountain pass with the dam | 21 | 14.2 (before the last change below) |
| Docks | 20 | 8.5 to 9.3 |

- **The 150 ms frame:** not the bridge. It was the first nightfall or rain of a run: the glass over the page, the drops and the lamps' light were drawn for the first time then,
  and the graphics driver makes a shader ready at its first drawing. Seen as 283 ms the first time on this PC, 14 to 28 after that. `night.gd` `unseen` and `night_glow.gd` `firsts`
  draw them in the first 4 frames of a run, where they change nothing. Nightfall after it: 2 to 3.3 ms of drawing in 3 of 3 runs, the first lamps 2 to 4.2 (10 to 20 before).
- **`wonders.gd`:** the bridge and the dam are built in many more small steps (`_then`), a boat in two. A step of 17 to 35 ms was the worst.
- **`depth.gd`:** a gorge is known by the squares it is cut in (`cells`), so a point elsewhere is not measured against it; heights are asked once a corner; its bridge comes in steps. A flyover near a gorge
  was 10 to 24 ms a step (also with everything new switched off).
- **`street.gd`:** the sea in three steps and cut only with what is near it; houses stop after 2 ms a step (`STAND_US`); in just drive too, no building work in a frame that laid road or painted.
- **`mountains.gd`:** no mountain step in a frame that laid road.
- **`drift.gd` `_tex_soon`:** the staple and the writing from the back of the page are read behind the start (12 to 15 ms each, in the drive, once an app start).
- **Same picture:** the bridge, dam, gorge bridge and flyover, old code against new from the same seeds: every corner, colour and height the same (3 seeds). The ground booked and the random numbers
  over 14 pieces of road each in docks (2 seeds), pass and highway: the same.
- **What the new things cost:** about 0.13 to 0.36 ms of scripts a frame, 40 to 70 draws, 1.3 to 1.6 ms of the PC's graphics on the highway and downtown. 310 to 440 MB of video memory in the test copy, about the same with them off.
- **Checked:** rush (2 seeds), chase and getaway driven 36,000 to 40,000 px: no road and no house in water in 25,103 looks, no place twice running, none laid in a hurry. A sight that found no room
  leaves nothing (10 tries, 3 refused). Seven starts one after the other: nothing piles up. Each of the 32 switches off by itself: no error. Police on the bridge and the dam: on the deck, 256 to 344 px behind.
  Just drive at 700 px/s (top speed is 330): never less than 3,000 px of road ahead.
- **Still the longest:** a single big house or plot up to 11 to 15 ms now and then, a mountain step 6.5, a piece of the sea 5 to 8. Now and then a long frame of 17 to 119 ms that comes at another place each run: put down to this PC, not proven.
- **On the phone:** the bridge and the dam as they come up, the first nightfall and the first rain, docks, and downtown's houses.

### 2026-12-25, 22:35 to 23:20: the fuller open road timed on the phone, and what it showed

vivo T1 5G, day, 720p, a test copy that drives itself. The phone was warm (39 to 41 C, battery 52 %) and held its fast cores back (1.52 GHz instead of 1.80) in all runs but the first, so these are times for the slowed state.
Release of 22:29, before the changes below:

| Place | Mean frame | Slowest 5 % / 1 % from | Frames over 25 / 33 ms |
|---|---|---|---|
| Highway with the bridge, 45 s | 16.7 ms (60 FPS) | 18.0 / 20.9 | 12 / 5 of 2690, the longest 124 and 65 |
| Pass with the dam, 40 s | 16.9 (59) | 22.2 / 26.1 | 39 / 5 of 2363 |
| Docks, 40 s | 16.7 (60) | 17.7 / 23.2 | 17 / 2 of 2398 |
| Downtown, 35 s | 16.7 (60) | 18.5 / 21.5 | 7 / 0 of 2095 |
| Police chase, 50 s | 19.4 (52) | 26.2 / 31.9 | 163 / 20 of 2584 |

With everything new switched off: highway, docks, downtown 16.7; the chase 16.7 without a flyover, 54 to 58 FPS with one near. The new ground costs about 2 ms of drawing.

- **`depth.gd` `Traffic`:** the cars on a flyover were worked out anew each frame (about 2 ms on the phone, older code). Their boxes are made once and only moved now.
- **`roadside_life.gd` `_first`:** the shaders of wheels, waves, boats and gorges are made ready in the first 4 frames. The highway's longest drawing 15 ms (115 before).
- **After these two, on the phone (extra clocks in the copy):** chase 18.2 ms (55 FPS), 35 / 10 of 1210 frames over 25 / 33 ms. Highway 16.9.

**Changed after that, checked on the PC only:**

- **`chase_gauge.gd`:** the arrow to the police is a part of its own, turned and faded; the ring is drawn again only when it fills (274 times in 1501 frames, before nearly each frame).
- **`siren.gd` `lamps`:** the eight shapes of a side go out in one call. The same to the pixel (3 moments).
- **`towers.gd` `update`:** on the open road, buildings out of sight are looked at every fourth frame in turn. The 0.8 ms on the phone was this list.
- **`street.gd`:** the sea in five steps (`_sea_fill`, `_sea_lay`; 15 to 24 ms on the phone before), the end of the quay one water and one wall a step (`_quay_round`; 22 to 46 before).
  Old against new from the same seeds: everything painted, the booked ground and the random numbers are the same (just drive in the docks, 2 seeds x 14 pieces; the chase, 2 seeds x 34 pieces, 7 quay ends).

Checked: chase, rush, getaway and docks driven to about 27,000 px each, seven starts one after the other: no error from the game, nothing piles up.
**Seen once, not explained:** one rush (seed 6) had something standing in the sea at one place for 30 looks. The same seed again: 5 runs of the new code and 5 of the old, clean. Not known whether it is older than today.

**Timed on the phone at 23:23, all of the above in** (fast cores held at 1.52 GHz, at 1.23 by the end; 39 to 40 C):

| Place | Mean frame | Slowest 5 % / 1 % from | Frames over 25 / 33 ms |
|---|---|---|---|
| Police chase, 26 s, twice | 17.4 ms (57 FPS) both times | 22 / 28 to 29 | 33 / 10 of 1493, 32 / 6 of 1492 |
| Docks, 28 s | 16.7 (60) | 18.0 / 21.2 | 7 / 2 of 1679 |
| Pass with the dam, 26 s | 17.0 (59) | 22.4 / 27.7 | 33 / 4 of 1531 |

The chase's longest stops came at the same places both times: a container ship drawn in one step (7,200 to 8,900 corners: 46 to 59 ms and 25 to 36), and a step by the sea (34 to 42).

**Split after that (release of 23:31, checked on the PC only):**

- **Ships:** the hull in one step, the containers as many a step as there is time for (`ink.gd` `rest`, `street_kit3.gd` `_stand_ship`, `street.gd` `_stand_parts`). 9.5 ms a step on the PC before, 2.2 after.
- **Sea and shore:** cut against what is built there a few at a time (`_sea_cut`, `_sea_put`), and the shore walked a stretch a step (`_quay_round`).
- Old against new, chase and docks, 2 seeds each: 4,396 things that stand (about 4 million corners, colours included), all that is painted, the booked ground and the random numbers are the same.
- Chase, rush, getaway and docks driven, city and winter started: no error. One docks drive at 700 px/s (twice the top speed) had one road point in the water in one look; the same road three more times, old and new code: none.

**Left on the phone:** a railway up to 22 ms, a new piece of road 12 to 19, the dam's canyon 18, a mountain step 16, the first drive step of a run 39, once.
**Not timed on the phone:** the ships' split. Raseel closed this job; if it is wanted later: `tools_tmp/perf/kit-2026-12-25-open-road/plan9.gd` (one chase, a minute).
