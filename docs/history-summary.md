# Doodle Drift: history summary of the other account's chat (2026-11-28 to 2026-12-04)

Taken from the two saved chat files, 33bb5a15… (older, 28–30 Nov) and c5d035fd… (newer, 30 Nov–4 Dec), in `C:\Users\rasee\.claude\projects\C--Users-rasee-Desktop-DoodleDrift\`. Only Raseel's messages and the AI replies were used. Images and tool output were skipped. Where two entries disagree, the newer one wins, and the older one is marked *(replaced)*. Read this file together with docs/handover-2026-12-04.md, docs/TODO.md, docs/gameplay-loop-plan.md, docs/rewards-research.md, docs/handling-research.md and docs/garage-plan.md.

## 0. Newest: the other account's "Godot - Doodle Drift" chat, 2026-12-12 to 12-13 (newer than everything below)

Read from the TwinSync catch-up (2026-12-14). None of it is committed: main is still at 5f8d273, eight commits ahead of GitHub (not pushed).

**New rules and preferences**
- Raseel installs the APK on the phone themself (`adb install -r …\build\DoodleDrift-debug.apk`). Still never uninstall or clear data.
- The narrator is unwanted.
- No punched holes in the paper.
- Keep the hand-drawn ink, brush and watercolour look (this replaces "pencil graphite, not colour" in section 1).
- "Let's plan X" means talk it through in chat. Don't write plans into docs unless asked.

**Decisions**
- Two fixed maps first:
  - the meet car park (the same place as the home meet, but bigger and more detailed);
  - then the downtown block, which opens at silver in two car park events.
- Maps are laid out in code.
- In the car park:
  - a cone adds 1 s;
  - a wall or parked car knocks you aside and slows you (this changed from an instant restart).
- The endless run stays, named "The open road".
- The home page is "Across the sheet": the flow from the prototype artifact 8UWXStgD2XE7SC8WP2hUM5, whose source is `preview/home-flow/index.html`.

**Built (uncommitted, PC-tested; Raseel tried some on the phone)**
- **Car park map** (`scripts/car_park.gd`):
  - an open lot with 12 tasks, three-lap time attack, and a six-step gymkhana;
  - bronze, silver and gold medals for each car, a ghost car, and a "seconds from gold" line;
  - a ramp jump, near-miss points, confetti rewards and a red arrow pointing to the next gate.
- **Camera, Absolute Drift style,** in the car park and the endless run, measured from gameplay video:
  - it never turns or zooms;
  - it's tilted about 26°, with the world turned about 37°;
  - the car stays within about 12% of the screen's middle;
  - the home page tilts into it over about 2 s.
- **Speed:** cars in the endless run now match the gymkhana pace, 18% faster than before.
- **Ink and watercolour artwork, with real height,** for every building and asset:
  - towers are in `scripts/towers.gd`;
  - about 1 in 16 plots is left as an old thin-pencil sketch, so it feels unfinished;
  - every asset is pictured in `docs/all-assets-sheet.jpg`;
  - the gymkhana and the title drift pit are redrawn the same way.
- **Fixes:**
  - punched holes removed;
  - headlights belong to each car, placed at its model's lamps;
  - the drift cones use the new model;
  - overpass shadows redrawn;
  - crop rows vanished far from the start;
  - dam hill gaps;
  - hard hill edges.
- **Drift pit:** asphalt that fades softly into the paper.
- **Gymkhana surroundings:** grandstands, grass, roads and buildings outside the walls, with a short loading cover.
- **Gymkhana trails:** marks and tears fade within one lap.
- **Menu "Across the sheet":** maps (the car park, the open road) → modes (gymkhana, time attack, endless) → drift pit.
  - The back button steps back through them.
  - The gear sits on the maps page.
  - "Drive the car park map" is gone from the settings.

**In progress when that chat hit its usage limit (2026-12-13)**
- Raseel asked for:
  - the drift pit to fill the whole screen with more detail and no road entry;
  - subtle instructions such as "tap a car to choose it" and "hold to start";
  - a creative "expand" view showing all three screens at once.
- The new pit layout was written (an upright figure of eight, cars on all four sides, a gate at the top), but not tested.
- The whole-sheet view (the paper folded out on a desk) was not started.

**Open**
- Phone checks:
  - smoothness downtown and at stadiums;
  - how long the gymkhana loading takes;
  - the docks sea's straight outer edge.
- Medal times are guesses until Raseel sends real lap times.

## 1. Standing rules Raseel gave

- **Commits and pushes:** never commit or push without a clear yes. Ask before any download. No "Co-Authored-By" lines.
- **Muted test runs:** every Godot test run uses `--audio-driver Dummy` (rule given 2026-12-01).
- **Phone testing is stopped** (2026-12-02: "drop it… otherwise stop testing on the phone").
  - When told to install, update only with `adb install -r`. Never uninstall or clear data.
- **Testing time:** at most about 5 minutes per job. Ask, with the reason, before going over.
- **Scope:** do only what is asked.
  - Plan items get research first and are written as a plan. They wait for approval.
  - "When I say build, build it": answer questions, but don't build until told.
- **Fix claims:** never claim a fix without verifying it the way the bug really shows.
  - Reproduce the bug first, on the real path.
  - The curly-road bug was "fixed" falsely several times, and Raseel nearly cancelled over it.
  - The loading page was "fixed" on PC only and was still broken on the phone.
- **Nothing ends on screen:** railways, rivers, roads and the sea must run off the page. Where that's impossible, end them with something real; railways end at an engine shed.
- **Nothing drawn onto the road:** no structure may ever be drawn onto the road (the `_spills` guard, "never repeat it").
- **Road and rivers:** the road may never pass over a river, except on the proper bridges.
- **Red edges:** they go on automatically wherever buildings, river or dam sit beside the road. Bridges get red lines, and falling off ends the run.
- **Landmarks:** they go beside the road, where they can be seen.
- **Dev "jump to" list:** every new place or feature gets an entry (46 so far, also on the paper's punch holes).
- **Drawing style:** hand-drawn pencil graphite, not colour, for structures. No hard edges. Natural water.
- **Turns:** no instant turns or snaps anywhere. Motion must feel natural.
- **Commits:** `preview/` stays out of them.

## 2. Handling (newest first)

- **Final design (2026-12-01/02, committed in 5f8d273).** Raseel's words: "remove all that realistic things, its not fun… every car need to be able to drift, high end cars easier to drift and control, low tiers still drifting but takes more skill… dont make it frustrating."
  - Hold a side to drift; the drift deepens the longer you hold. Let go and the car straightens. Switch sides and it swings across.
  - Every car reaches a full drift equally fast.
  - Cheaper cars overshoot more when switching sides or letting go, run a slightly shallower angle and take a wider line.
  - **Speed lost in a drift is the same for every car:** 220/s, never below 140. Raseel: "make it how it was before."
  - **Car identities** (`Vehicles.IDENTITY`): each car has one strength and one weakness, shown in the meet and studio descriptions.
    - Datsun: big floaty angles, slow to settle.
    - Evo: tight line, shallow drift.
    - S14: quick and deep, a little lively.
    - R34: very steady, slow to change sides.
    - Mustang: huge angles, slow to switch.
    - Polestar: rock steady, widest line of the top cars.
    - Shelby: deepest and quickest, a touch of overshoot.
  - **"Classic" handling mode removed:** Raseel said it wasn't useful.
- **Research** on how other games tier cars is in handling-research.md §11 (CarX, Drift Hunters, Forza, NFS and others). Starter cars there are easy rather than hard, and "better" comes mostly from upgrades. No upgrades were chosen.
- *(replaced)* Realistic physics: understeer, lift-off oversteer, caster, manual counter-steer, stability control, spins and rollovers (a roll that lands back on its wheels carries on, otherwise game over). Built and then rejected:
  - "feels like auto correcting";
  - "don't take the control right away";
  - finally "not fun".

## 3. Cars and garage (newest first)

- **Line-up:** 7 cars, in order:
  1. Datsun 240K, free starter;
  2. Evo 900;
  3. S14 1,200;
  4. R34 1,600;
  5. Mustang GT drift spec 2,000 (replaced the Supra);
  6. Polestar 2,500;
  7. Shelby GT500 patrol 3,000.
  - Prices are placeholders.
  - There are 6 parking spots.
  - Old saves holding a removed car get the Datsun (`drift._retired`).
- **Removed:** the Nissan Tiida and VW Polo, with their models, pictures, sounds and scripts. They were added on 2026-12-01; the Polo was briefly the free starter. Removed on 2026-12-02 at Raseel's request.
- **Engine sounds:** each car has its own, made with Engine Simulator, and its own starter-crank start. Hiss removed. The chirp was replaced by the crank.
- **Studio:** a car switcher with arrows. DRIVE is a hold, and holding DRIVE into the run steers. The hold sound is a rising tone.
- **Garage at the meet** (268c4ce, planned in garage-plan.md):
  - parked cars;
  - a live 3D close look (re-lit, showroom moment, camera moving in real time);
  - swipe to rotate the car, with people drawn behind as parallax;
  - "notes in the margin" for the specs;
  - hold to buy, swap animation;
  - locked cars shown in colour;
  - one global confetti wallet.
  - Rejected: opening the bonnet.
  - Options artifact: https://claude.ai/artifact/8wwnVyRMTff5upoxLTMZBN
- **Car art:** models come from Desktop\Car Models and are rendered to 64-angle sheets by tools/render_cars.gd. Specs are in scripts/vehicles.gd.
- **Sound mix:** tyre sounds are 4–5 dB quieter so the music leads. Pit shading halved.

## 4. Loading and start-up

- **Built:** a paper-coloured boot splash, then a loading page (paper, "Doodle Drift" title, pencil line filling) while the cars warm up one by one. Returning home after a run skips it.
- **Phone check:** seen working on the phone on 2026-12-02. The first PC-only fix had failed there because of a 0×0 size; it now takes its size from the screen.

## 5. Street world and roads (newest first)

- **Track-crossing loop removed** (2026-12-02, uncommitted in drift.gd). Raseel: it looked like a spiral.
- **Spiral and knotted roads, root fix** (5f8d273). Tested on 54 roads with no knots.
  - The next piece waits until earlier pieces have booked their ground (`street.booking()`).
  - The emergency piece is gentle and never overlaps the road (`drift._fallback`).
- **Docks:**
  - the sea pieces join with no white wedges or cut-offs;
  - quay plots stop at the waterfront;
  - typed-array fix merged, and its branch deleted.
- **Railways:**
  - they end at an engine shed with a locomotive under repair (`Kit4.depot`);
  - the road keeps off the whole line;
  - railways stay rare ("enough about the railways").
- **Older fixes** (f5f0eae): four causes of curling roads, scrambled railways, docks sea wedges.
- **Depth** (feda81f; drawn-only "churam" approach rejected):
  - real elevation through camera and height cues;
  - pass hills ±150 and highway hills ±70;
  - slower uphill, small hops on crests, and a dev strength slider.
  - Built: overpasses (particles and marks on the deck, no fade on top, ramp blend), river gorges and bridges.
  - Viewpoint arc removed.
- **Big bridge:** Golden Gate style with 5 red towers, a soft see-through patch over the car, and no camera jitter.
- **Dam:** Hoover style, with drifting curves and a curved face.
  - Both the bridge and the dam were reworked: blended ends, natural water, pencil graphite, no hard edges.
- **Pass mountains:** the dam-hill style throughout, with smooth relief-map contour lines.
- **Earlier street answers** (c662397):
  - floodlights outside the stadium bowl, as lattice masts;
  - deep stadium car parks;
  - airport hangar and car-park overlap fixed, gates spread out;
  - farmyard scaled to its field, one hedge per border;
  - narrow yard fence fixed;
  - orchards and vineyards in steps;
  - container stacks approved.
- **Bugs fixed:**
  - a giant car when starting on a hill;
  - a diagonal page-edge line;
  - overpass traffic made realistic.

## 6. Performance

- **Done:**
  - 60 fps cap;
  - rivers drawn once, with a shared material and shaders and a warm-up;
  - cheaper tyre effects, then particles 3x cheaper;
  - skid-mark batching;
  - the garage no longer reads the save every frame;
  - road clean-up spread over frames;
  - the gorge shader skips rivers out of reach (a box test);
  - home stutter cause fixed.
- **On hold** (Raseel: "for now leave it"):
  - pass ground painting at 22–33 ms (about 5% of frames);
  - gorge and bridge draw calls (+100–150);
  - dam triangles (+20k);
  - the phone throttling when hot.

## 7. Gameplay loop, modes and maps (current step, TODO item 1)

- **Problem:** the cars are close in strength on purpose, so buying a stronger car can't be the hook.
- **Chosen for single player now:**
  - the endless run (kept);
  - time attack and drift trial on fixed maps;
  - gymkhana;
  - pursuit;
  - other players' ghosts;
  - daily or weekly challenges.
- **Endless road:** add a checkpoint rush with fuel or tyres, topped up at the next stop (a petrol station, say).
- **Saved for multiplayer:** race, elimination, tandem drift, and pursuit as well.
- **Maps:** fixed and hand-made, built one at a time, with events in cups per map:
  1. downtown block;
  2. docks;
  3. mountain touge;
  4. highway and farms;
  5. industrial yard;
  6. the meet car park.
- **Later, not now:**
  - confetti buys looks: paint, smoke colours, skid pens, paper types, stickers;
  - per-car goals unlock liveries.
- **Rejected** ("bullshit"): margin-note missions, a rep level with a growing meet, the sketchbook album, Zen mode.
- **Rewards research** (rewards-research.md): confetti alone won't hold players. What does is getting better and seeing it, medals with a very hard "author" medal on top, near misses, and other people.

## 8. Still open and waiting on Raseel

1. **Rewards questions:**
   - Do medals open the next map, rather than confetti? At about two thirds of a map's medals?
   - Should the narrator be the "author" ghost, the hardest target?
   - Daily challenge online from the start (Google Play Games sign-in), or offline first?
   - Seasons of new maps and events, or the fixed six maps first?
2. **Uncommitted work to commit or not:**
   - docs/TODO.md;
   - docs/garage-plan.md;
   - scripts/drift.gd (loop removal);
   - the new docs: gameplay-loop-plan, rewards-research, handover, and this summary.
3. **Phone checks** for everything since the garage: docks, pass, gorge, home stutter, railway sheds, the new handling.
   - Before the next install, remove any leftover bench file: `adb shell run-as dev.raseel.doodledrift rm files/bench.cfg`.
4. **Before release:**
   - the Evo and Shelby models are licensed non-commercial only;
   - the APK is about 130 MB against a 30–35 MB target;
   - store screenshots;
   - credits.
