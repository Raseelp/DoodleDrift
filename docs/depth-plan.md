# Depth on a flat page: plan (second version)

TODO item 7. Nothing is built yet. This replaces the first version, which only *drew* height (contours, hatching, chevrons). Raseel's verdict on the churam demo: drawing alone does not make you feel you are going down or up, or over the track. Height has to be something you notice **while driving**.

## What gives top-down games real height (research, 2026-11-28)

What I could confirm from sources, and what is from my own knowledge of the games:

- **GTA 1 and 2:** the city is really 3D, seen by a camera straight above the player at a fixed height. Slopes and bridges are tiles at real heights, and a bridge hides the cars under it ([gta.wiki](https://gta.wiki/w/Top-Down), [Slopes (GTA2)](https://en.wikigta.org/wiki/Slopes_(GTA2))).

  *From my own knowledge, not from those sources:* because the camera has perspective, anything higher is nearer to it, so it is drawn bigger and slides past faster when you move. That's why the building sides lean outwards and seem to sweep round as you drive. It is the main reason those games feel tall.
- **Faked in 2D:**
  - Parallax layers that move at different speeds as the camera moves.
  - Objects drawn bigger the nearer they are to the camera, for example a car getting bigger as it climbs.
  - A shadow that separates from its object as the object rises.
  - Moving the player between layers to go over or under something.

  Sources: [parallax scrolling](https://code.tutsplus.com/parallax-scrolling-a-simple-effective-way-to-add-depth-to-a-2d-game--cms-21510t), [Godot forum on moving between parallax layers](https://forum.godotengine.org/t/player-moving-between-parallax-layers/47437), [GDevelop forum on scaling a car](https://forum.gdevelop.io/t/trying-to-return-to-my-old-game/53650), [Construct forum on fake depth](https://www.construct.net/en/forum/construct-2/how-do-i-18/top-down-fake-depth3d-effect-58595).
- **Micro Machines:** cars change size and drop shadows when they jump, and they disappear under things. I couldn't find a technical write-up, so this is from memory.

**What this adds up to.** There are four cues. A drawing can only give the fourth, which is why the churam felt flat.

1. **Motion parallax, the strongest cue.** Higher things slide past faster than lower things.
   - On a bridge, the river and the fields below drift slowly while the railings stream past.
   - Driving down into a valley, the ridges around you rise, swell and sweep past faster.
   - Climbing, the land below shrinks away and slows down.
2. **Size changes with height.** The road ahead and below you looks smaller and further away, and narrows as it drops. Higher ground and decks look bigger.
3. **The car's own physics.** It slows climbing and speeds up going down. On a crest it goes light, and the shadow separates if it leaves the ground.
4. **Things covering and uncovering each other.** A deck passes over you, or you drive over the road you came along, and its picture slides over the lower one.

## How we'd do it: a real camera height over the flat page

**All the game logic stays exactly as it is now.** The track, the drifting, the collisions, the points and the notes all keep working on the flat map. Only the drawing changes: every point of the world is drawn as a real camera above the car would see it.

- **Heights:** every place has a height. The ground's height comes from a height map built along the road as it is laid. Bridges, decks and the upper stretch of a self-crossing have their own fixed heights.
- **Projection:** a point at height `h` is drawn at `car + (p - car) * D / (D - (h - h_car))`, where `D` is the camera's height above the car. Anything level with the car stays the same size and in the same place, which is why the driving doesn't change. Higher things grow and move faster, and lower things shrink and move slower. That is the parallax in cue 1, coming straight out of the maths.
- **How the GPU does it:** one small vertex shader on everything in the world (street, road, skids, notes, buildings, people) moves each corner of each drawing by that formula. It reads the ground height from a small height texture around the car. A deck, or the upper road of a crossing, gets one fixed height instead.
  - The baked pictures are flat sheets with only four corners, so they would be drawn as grids of small squares (about 8 by 8) so that a hill can bend them.
  - This runs on the phone's renderer, and per frame it's about as cheap as what we draw now. It needs measuring on the phone first.
- **The car:**
  - It is always drawn level with the camera's focus.
  - Its speed responds to the slope.
  - On a crest that drops away faster than the car can follow, it leaves the ground for a moment: the shadow separates and it lands with a bump. This is optional; see question 2.
- **Over and under:**
  - The upper road or deck is drawn above the car while the car is below it. It fades smoothly to partly see-through, never fully clear.
  - When the car is on the upper road, it is drawn above the lower one.
  - Skid marks are kept per level, so marks on the bridge don't appear on the road underneath.

## What gets height (as agreed)

1. **Overpasses**, with more realistic detail. The deck is really higher: from below it swells and sweeps over you. Its railings, piers, traffic and lamps are all drawn with depth.
2. **Bridges over a flowing river:** in the pass, on the highway and at the docks. The road lifts onto the bridge, and the river and its banks drop away and drift slowly below you. The water's flow lines move.
3. **The track crossing itself:**
   - The generator plans one rising stretch that passes over an earlier stretch on a bridge.
   - Going under it, the deck sweeps over you and fades.
   - Coming over it, you see your earlier road far below, smaller and slower.
4. **Hills (question 1).** With the camera height, going down is something you feel: the land around you rises and slides past, and the road ahead shrinks away. The churam *drawing* is dropped. Hills would come from the height map instead, with the drawing kept light.

## Order

1. **A test first.** Turn the camera height on behind a dev switch, with one test hill and one overpass. I measure the speed on PC, and you drive it on your phone to judge the feel. Everything after this depends on it feeling right.
2. Overpasses.
3. Bridges over rivers.
4. Hills along the road, if you want them after the test.
5. The track crossing itself, which is the hardest: it needs the generator, two road levels and two layers of skid marks.

## Questions

1. **Hills:** with the camera height, should the road also climb and drop (gentle hills on the highway, real climbs in the pass)? Or should only bridges, overpasses and the crossing have height? I'd include hills, judged after the test drive.
2. **Leaving the ground on crests:** yes or no? I'd say only on sharp crests, small and rare.
3. **Camera height `D`:** this sets how strong the effect is. A low camera means strong parallax but more stretching at the screen edges. I'd tune it in the test with a dev slider.
4. **Start with the test (step 1)?** I'd say yes. A still image can't show parallax, because it only exists while things move.

## Answers so far (2026-11-28)

- Under a deck or in a tunnel, the thing above fades smoothly to partly see-through, never fully clear.
- No points for any of this for now.
- Use the track crossing itself, the bridge over a flowing river, and the overpass, all with realistic detail. No churam-style drawn descent. Tunnels weren't mentioned again, so they are left out unless asked for.

## Built (2026-11-28, not committed, not tried on a phone)

- **Camera height** (scripts/depth.gd): one vertex shader on the whole world draws every point as a camera `cam_d` above the car sees it, around the screen's centre. The game logic is untouched. Baked street pictures are drawn on 8x8 grids and the paper is a 16x16 grid, so the hills can bend them. Smoke and crumbs stay flat. Dev setting "depth (camera height)": Off / Gentle 1600 / Normal 1100 / Strong 750.
- **Hills:** a seamless noise tile (the same numbers on the CPU and in the shader), as strong as the district wants: flat downtown, docks and industrial; ±70 on the highway; ±150 in the pass. The amount ramps over 500 px of y where a district changes. The camera eases to the ground height under the car.
- **Slope:** cruise speed minus slope × 700 (downhill faster, uphill slower).
- **Crests:** now and then (30% of straight highway or pass pieces, at least 1500 apart) a hump of 28–40 px. At speed the car leaves the ground when the ground falls away faster than gravity (300) can follow. In the air it is drawn bigger with its shadow further off, and it lands with a small thump.
- **Overpasses** (downtown, industrial, highway; one every 3500–6000 of road, on the straightest bit): a deck 75–95 high with 3D concrete edges, parapets with a top line, a dashed lane line, square piers on the verges (never on the track), little 3D cars, and its shadow baked on the ground. Its ground is booked so plots, side roads and later road keep off it. It is drawn over the car and fades to 45% while the car is under it.
- **River gorges** (pass, highway; every 4500–8000): the ground is cut 110–150 down either side of a river line, except along the road, which crosses on a bridge with 3D parapets, deck edges and piers standing on the gorge floor. The water, the banks, the gorge sides hatched rim to floor, rocks, and flow marks drifting downstream are drawn on the ground, so they sit at the bottom of the cut. Checked in pass drives (2026-11-28). Three fixes were needed. (1) The search for a straight bit now scans the whole stretch for its straightest part (turn under 0.2 over ±18 points, at least 350 in). (2) The free-ground check started inside the band's own reach of the crossing road, so it always found "road in the way"; now it starts past it. Overpasses had the same mistake, which is why they were rare. (3) The bridge and the uncut strip under the road follow the road's real line (16 points, `riv_road` in the shader), so a bend over the gorge is fine. The gorge is as long as the free ground allows (650–1200 each way). The bridge has a deck over the water, and its piers are drawn first so the deck hides their tops.
- **The track crossing itself:** a new "loop" block (pass and highway only, rare: weight 0.5 in the build phrase) runs about 300 degrees on a radius of 330, so its way out crosses its way in. The way out rises 72 over the crossing (fully up within 190, back to the ground by 620). It is drawn over the car as its own chunk through a lift material, with a paper deck, 3D parapets, concrete edges and piers either side of the lower road. The street doesn't dress that stretch (it is in `street.skips`). On the upper road, the car is drawn with the lift and moved above the bridge layer. On the lower road under it, the bridge fades.
- **Known gaps:** skid marks made on the raised road are drawn at ground level, so they're hidden under the bridge. On the raised road the car's shadow stays where it would be on flat ground. Tunnels are not built.

## Dev "jump to" (2026-11-28)

The settings page has a "jump to" setting, which takes effect when the settings close. It starts the run held in one district, and the chosen thing turns up early and every time it's due:
- **Districts:** downtown, docks (sea and ships), industrial, mountain pass (hills), highway (farms).
- **Height features:** overpass, river gorge and bridge, the track crossing itself, crest.
- **Landmarks:** skyscrapers, football, American football, cricket, airport, railway, railway station, dock crane.

Also every kind of plot: town buildings, shops, homes and garages, city towers, the multi-storey car park, car park, park, petrol station, container stacks, warehouses, fenced yards, factory sheds, the brick factory, storage tanks, woods, rocks, the farmyard and each kind of field (ploughed, crop rows, meadow, stubble, orchard, vineyard, polytunnels, pond, round irrigated field), plus side roads and roadblocks. Tapping the row opens the list, 11 to a page ("more" turns the page, "back" returns). Every new thing added to the map from now on gets an entry here (drift.gd `JUMPS`; the street reads `force_feature` and `force_landmark`). The pass's viewpoint lay-by is removed (Raseel: a flat arc in front of the woods that read as nothing).

## Fixes after the first phone test (2026-11-28)

- **The car blew up to about three times its size:** a run starting on a hill (any "jump to" a hilly district) left the car's height at 0 while the ground was high. That gap counted as a huge upward speed and launched the car hundreds of px up. Now:
  - a sudden jump in the ground under the car is simply followed;
  - leaving a crest keeps at most 90 px/s of upward speed (a hop of about 14 px);
  - in the air the car is drawn at most 30 px above the ground;
  - the start of every run is flat (hills only from y -300 to -1300 on);
  - the raised road of a crossing covers exactly the road within r1 of the crossing, so its lift starts and ends at nothing.
- **"Jump to" was down to luck:**
  - a forced overpass or river now accepts gentler bends, looks at more of each stretch and is never skipped by chance;
  - forced landmarks try up to 7 places;
  - forced plot kinds get the biggest plots;
  - the loop picks the turning direction that leaves it heading up the page.

  Measured on PC: overpass after 1.6 s, crossing after 8 s, river after 16 s.
- **Water bending up to the road under the bridge:** the river and the gorge's sides now use their own "gorge" material, cut down under the bridge too (the bridge deck hides them there).
- **The diagonal line across the screen:** the page's fold creases are gone, and so is art/page/crease.png.
- **Page edges have real height:** the sheet that ends at an edge lies on the next one. It rises 12 px over the last 300 px to its edge, then steps down, and its punched holes are pits 16 deep (`seams` and `holes` in the shader, `_paper()` on the CPU). At speed the car hops off the step.
- **Overpass rebuilt after a real motorway flyover:**
  - the deck: two lanes each way, a concrete median barrier, lane and edge lines, the asphalt's grain;
  - deep concrete girder faces with joint lines, and retaining walls up the ramps;
  - parapets with a steel railing on posts;
  - lamp posts with arms on alternate sides, expansion joints over the piers, hammerhead piers (a column and a cap beam), a green direction sign;
  - traffic driving along it (cars with cabins and windows, vans, yellow buses, container lorries with ribbed boxes) in 4 lanes, redrawn only near the car.
- **The track crossing itself:**
  - concrete deck with white edge lines, retaining walls up the ramps, girder faces over the road;
  - railings on posts, lamp posts;
  - expansion joints where the climb starts and where the deck levels out (where you feel the bump), and a sign at the foot of each ramp.
- **River bridge:** railings on posts and lamp posts.

## Big set pieces: the big bridge and the dam (built 2026-11-28, scripts/wonders.gd)

Approved from preview/bridge_whole/close.png and dam_whole/close.png.
- **Big bridge** (highway; road block "bigbridge", a 4400 straight; weight 0.3 in the release phrase):
  - A five-tower suspension bridge over a river 2640 wide, 140 below the road.
  - Towers with stepped legs, recessed panels and portal beams, drawn over the car, with a soft see-through patch round the car under a tower (`depth.hole_mat` on the over layer, `depth.holes`).
  - Cables span by span, with suspenders. An orange truss along the deck, footways, railings, lamps, red edges, and sign gantries at both ends.
  - Anchorages, stone banks with a promenade, a marina, a lighthouse, a vista car park.
  - Boats moving on the river (each its own small mesh, moved by its node), only while the car is near.
- **Dam** (pass; road block "dam", the arch's arc of radius 1150 for 1.19 rad, turning towards up the page; weight 0.3 in the build phrase):
  - The crest road follows the arch, with red edges, art-deco parapets and lamps.
  - The curved face drops 520 into a canyon of layered rock, with a power plant at its foot and the river leaving it.
  - A lake behind with a bathtub ring, intake towers, lift towers, a float line and moving boats.
  - A visitor centre and pylons on the rims, each placed only where it keeps off the road. Spillways were dropped, because the road carries on where they would stand.
- **How they fit:**
  - Each is built in its own frame and placed by a node transform, one part per frame (2–7 ms each on PC; the banks are split).
  - Heights are absolute (`depth.abs_mat`, a cheap vertex shader), with the hills flattened round them (`depth.flats`).
  - Their ground is checked clear (other road, buildings, landmarks; woods and fields get drawn over), then booked with the land round it.
  - A band of land at level 0 is drawn round the canyon, the lake and along the banks: in true perspective deep things are drawn pulled in towards the middle of the screen, and this land hides them past their rims, as real ground does.
  - The street skips their stretch, and the stretch is red on both sides.
- **"Jump to" entries:** "Big bridge over a wide river", "Dam".
- **PC benchmark** with the big bridge (highway, 30 s, no screenshots): 127 fps average, p99 10 ms, 1 frame over 20 ms. Not measured on a phone.

### Rework after the first phone test (2026-11-29)

Problems seen on the phone:
- The road came back through the dam's canyon and over its power plant, with spectators standing in it.
- The canyon wall lay under the approach roads.
- The crest met the road with a straight cut.
- The lake was a jagged polygon.
- The ground round the canyon was a flat sheet with straight lines.
- The bridge deck was plain, and its ends turned abruptly into the plain road.

**Why the road went through the dam:**
- The dam booked its canyon plus 830 round it. Right after the exit the road had no legal corner left.
- The fallback then took its last way regardless, straight through the canyon.

**Fixes for the road:**
- The dam now books only its canyon (+30), and the lake with its hills, minus a 330-wide corridor round the road's ways on and off the crest.
- The placement check covers all road except the crest itself, including the piece's own approaches.
- The fallback never takes a way over something built while any other way exists. If every way is blocked it still takes the last one, as before.
- Spectators never stand in a set piece's water or canyon (`wonders.wet`).

**The new dam:**
- **Canyon:** narrow. Its rims start beside the crest's ends and run downstream away from the approach roads.
  - Its walls are rock faces shaded by the sun, in colour bands, with broken strata, hachures, gullies, a ragged rim and boulders at the foot.
  - The floor and the river with gravel bars are drawn in a step of their own.
- **Lake:** runs 2200 upstream between hills, widening and bending away out of sight.
  - The hills are a grid along the shore: a steep bank with a white bathtub ring, then slopes to ridges.
  - They have smooth sun shading, pencil contour lines, hachures, ridge lines, scrub and boulders, and fade into the paper.
  - Near the road they come down to its level and fade out before it, using the road looked up in the dam's frame (`Near`).
- **Abutments** at both ends: the crest's surface and its lines run on along the road and fade into it over 230. There is a steel joint across, stepped art-deco pylons with lamps, a stone wall on the canyon side and a retaining wall on the hill side, a sign, and a gatehouse with a lay-by where there is room.
- **Crest:** lanes, a double yellow line, worn tyre tracks, block joints, drains, grain and cracks, with parapet panels.
- **Face:** shaded by how it faces the sun, with water streaks and outlet openings.
- **Ground along the rims:** rocky desert, opaque near the edge (it hides the canyon floor's perspective leak) and fading out, with stones, scrub and trees. It never reaches the road.

**The bridge:**
- **Deck:** one surface from land to land, fading in from the plain road.
  - Lanes, a double yellow line, tyre wear, patches, cracks, drains and steel expansion joints.
  - Footway paving, balusters, people walking, and the towers' beam and leg shadows.
  - It is built in two halves.
- **Approaches at each end:** a grass verge with a hedge and a row of trees, and art-deco pylons where the span begins.
  - The anchorages are moved out off the footway, with the cables splaying to them.
  - On either side, one of: an old brick fort, a toll office with its car park, a park with a lookout pavilion, or a plaza with flags and a fountain. Houses stand behind.
  - A lawn runs along the top of each bank.

**Measured on PC:**
- **Build steps:** each under about 11 ms (the dam's canyon walls are the biggest, the bridge's approaches about 9–10 ms).
- **Frames:** drives through the dam, through the bridge and with no jump had a worst frame of 19–42 ms, with 0–2 frames over 20 ms in 45 s.
- **No road inside:** across all drives, no road lay inside a lake or canyon, and the dam drives needed no fallback over built ground.
- **Not measured on a phone.**
- **River curls (2026-11-29):** after a small river bridge the road curled round and ran into the river. The crossing could sit ~150 px before the road's end, and the river kept 270 from the road while its booked ground reaches ~380. So the road's end lay inside its own river's no-go ground, every next piece was refused, and the fallback curled. Now the crossing (river or overpass) is at least 70 points (560 px) before the road's end, and the river keeps 340 from the road. In three forced-river drives: 0 fallbacks, no road near a river away from its bridge.
- **Pencil pass on the dam (2026-11-29):** the face had been a flat slope with a regular fan of lines. It now has a real profile, nearly sheer at the top and flaring at the foot (`_face_h`), with smooth graphite shading by sun and depth. The lifts are broken, wobbly freehand lines, plus faint irregular joints, streaks, and hatching gathered on the shaded side and towards the foot. Rock (`_dam_abut`) fills between the face's ends and the canyon rims, so no paper shows there. The ground, hills, canyon walls and floor are now shades of graphite instead of tan; the colour stays on the water, the plant and the buildings. Soft edges: the hills fade out on the canyon side of the approach and at their near end, and the lake has a 50 px fading rim.
- **Camera bobbing on the big bridge (2026-11-29):** the page seams (steps of 12) and punched pits, and the crests, were still under the set pieces. The car kept hopping off seam steps, and the camera height followed it, so the whole fixed-level bridge bobbed. Now everything in the ground's height except the river gorges is scaled by the set pieces' flat factor (shader `fl`, CPU `flat_k`/`height_at`). Seam thumps are skipped there, and the shader takes the two nearest flats. Bridge drive: car height 0 throughout, no hops.
- **Bridge in pencil, docks style (2026-11-29):** stone and land are graphite, the land strips fade out, and the lawn and verge are a grey wash. Boats are the docks' own Kit3 drawings (ship, boat) on DrawNodes through `abs_mat` copies with a `level` uniform, and a never-culled warm-up drawing compiles that at start (a 358 ms stall otherwise). Beside the approaches are docks-style plots (`_br_town`/`_br_plot`: containers, warehouses, yard, block, homes, shed), two deep, one plot a step and container rows a step, baked by street._finish; my own fort/toll/park/plaza/houses were removed.
- **Curl after the dam, for real (2026-11-29):** a corner after the exit could end with the road aimed straight at the canyon's booked ground, just outside it. Every next piece starts with a straight run, so all were refused, and fallbacks curled (once through the canyon). Now `drift._heads_into_built()` refuses any piece whose end points into something built or booked within 150/300/450 px, and strict fallbacks use it too. Check method (the old one only looked at the end of a drive, after the road behind was trimmed, so it could not see this): every road point is tested the moment it is laid. 13 drives of 60 s (5 dam, 3 river, 2 bridge, 3 plain): no road in any water or canyon except each bridge's own crossing, longest fallback run 2 (was 7), 0 hops on set pieces.

## Optimisation pass (2026-11-29, phone I2127, Snapdragon 480 / Adreno 619, 120 Hz screen)

Measured with bench.gd on the phone (25 s autopilot runs) and timers round every per-frame system.

**Fixes:**
- **60 fps cap** (`application/run/max_fps=60`). The game was chasing 120 Hz and swinging between 90 and 120. Now the median, 95th and 99th percentile frames are 16.7 ms.
- **Rivers:** RiverNode redrew the whole river every frame, re-triangulating its water each time (3.8 ms a frame on average over a highway run, far more while a river was on screen). Now the river is drawn once, and only the flow marks (a child DrawNode with an 8 px lookup table) redraw: 0.25 ms.
- **Materials:**
  - Every river made its own material, a new Shader (a compile stall), and stayed in `depth.mats` for good, so the per-frame uniform updates grew over a run. Now all rivers share `depth.gorge_mat`.
  - `make_material` reuses one Shader per kind (the crossing lift materials too).
  - The gorge and lift shaders get a never-culled warm-up drawing at start.
- **Dam build steps** were 26–38 ms each on the phone. The hills are now 4 steps a side, the canyon walls 2 halves a side, and the rim ground a step a side.
- **Dev setting "graphics":** High or Low. Low sets `tyre_fx.density` 0.5 (half the smoke, rubber, smudges and crumbs, each updated by script every frame, 2–3 ms on this phone).

**Tried and dropped:**
- Separate render thread (`rendering/driver/threads/thread_model=2`): it breaks GLES3 on Android (render targets and shader compiles fail).
- Turning the river carve off in the shader: no gain.

**After (25 s on the phone):**

| Area | fps | Frames over 20 ms | Worst | Before |
|---|---|---|---|---|
| Dam | 59.9 | 2 | 25 ms | 29 slow, 75 ms |
| Highway | 58.8 | 18 | — | 10–302 slow, depending on rivers |
| Docks | 59.5 | 18 | — | not measured |

**Still slow:**
- **Downtown:** 52 fps, 441 slow frames: tile painting plus about 20 ms of CPU per frame outside the game's own scripts.
- **A river every 1,500 px (forced):** about 48 fps, with 600 draw calls a frame. Normal rivers are 4,500–8,000 apart.
- **Next targets:** draw calls (the phone's GL driver costs about 25 µs each) and downtown's tile painting.

**Hour 3 (2026-11-29):**
- **Downtown:** three cool-phone runs held 60 fps (0, 7 and 1 slow frames). The earlier 441 came after about 10 minutes of non-stop benching with the big cores throttled (thermal-cpufreq-6 at level 5–7).
- **Tyre effects:** a resting particle now sleeps until its fade (a `wake` time; age taken from `born` on the effect's own clock), and the MultiMesh buffer is uploaded only when something changed. The gain was small: the remaining ~3 ms is the smoke and smudge puffs, which move all their life. The next step would be animating them in the shader from their spawn data.
- **3-minute normal sessions on the phone, in 30 s windows:** most windows hold 60 fps. Some stretches need 500–760 draw calls a frame (normal is 200–250) and stutter (up to 376–928 slow frames in a window), worse as the phone heats. Node counts go up and down: it is not a leak.
- **Next round:** find which drawings make those draw-call-heavy stretches (per street layer and piece), and batch or merge them; check the canvas custom rects (Solid meshes use size × 0.3 + 200, so they are rarely culled); move the smoke animation to the GPU.

**Hour 4 (2026-11-29, last of this pass):**
- **Probe:** when a frame went over 400 draw calls, each world layer was hidden in turn on the phone to see what it cost.
- **Street layer:** 240–275 draw calls, from about 89 baked tile pictures near the screen, each with its own texture, so one draw call each. Culling works; there are simply many small pictures.
- **Skid-marks layer:** 100–130 draw calls. Each group drew its marks one by one, and a rip has four kinds of drawing, so the batch broke at every switch. Now a group draws in passes (all skids, then each part of every rip), and the layer is 31–67.
- **The layer over the car** (over_group: overpasses, crossing decks, the big bridge's towers, overpass traffic): 157–186 draw calls where an overpass is on screen. It is a CanvasGroup (drawn through an off-screen buffer for its fade and the see-through patch), and every Solid is its own mesh. Traffic batches fine.
- **Not done (future work), in order of payoff:**
  1. Fewer, bigger street pictures: an atlas, or merging a piece's tiles into one texture.
  2. The layer over the car without a CanvasGroup (fade each item's modulate instead), and merging Solids per set piece.
  3. Smoke animated in the shader.
- **Result:** cool-phone runs of each area hold 60. Long sessions still dip where these heavy layers meet (and when the phone throttles).
- **Pass mountains (2026-11-29, scripts/mountains.gd):** the dam's hill style along both sides of the road in the pass. Height is one world-wide function (`_mh`), so pieces and sides join seamlessly. It fades smoothly: before any road (measured from each road's real edge), round plots (by the real distance to their edge), at the ends of pass stretches (over about 300 of road), and at its outer reach. Built 2 columns a step (about 3 ms on PC), once the road is 700 past the stretch, fading in over 0.8 s. It is booked as a plot only (not for the road: booking for the road trapped the pass's hairpins in fallbacks); a chunk a later road comes near is redrawn round it. The pass mix is now forest 1 / rocks 0.8 / empty 3, so the open ground is the mountains'. Checked: 0 visible mountain on road in most drives (one earlier drive had 4 points, fixed by widening the redraw trigger; that last fix is not re-tested), no fallback curls.
- **Pass mountains, round 2 (2026-11-29):** a finer grid (columns 40 px, 13 rows) and fades 3–4× wider (road 20→230, plots 6→200, side roads +180), so edges are gradients. Folded ground (inside bends, where columns cross) fades away instead of doubling up. Contours: per-level pieces joined into lines, corner-cut twice into curves, drawn with varying pressure, wobble, lifts and a heavier index line; no ridge lines. Checked in one PC drive (curved contours confirmed); the fold fix is not visually checked (two later drives paused themselves). Testing kept to 5 minutes.

**Bug pass on everything uncommitted (2026-11-29), with three parallel reviewers and each finding checked before fixing:**
- **The raised road where the track crosses itself:** while the car is on it, the live mark, the smoke and new finished marks are drawn on the deck, at its height (they were under it), and the bridge never fades. The ramp's surface fades in and the parapets grow from the road.
- **Dam placed from a stale road index:** the build lambda read `road[mid]` frames later, after trimming. The point is now captured at placement.
- **Shader and CPU disagreed when more crests or rivers were near:** the CPU now uses the same 4 nearest crests and 2 nearest rivers as the shader.
- **Noise texture:** RF → RH (32-bit float textures can't be filtered on many GLES3 phones).
- **Spectators placed before a set piece's water existed:** `_add_area` now removes any standing in it.
- **Settings panel:** it was sized for 10 rows and has 12 (the rect, zoom and camera adjusted). This is not checked on screen.
- **Mountains:**
  - The road search reached only 450–600 of the 700 fade, causing spikes and ragged outer edges; it is now 750.
  - The plot and side-road fades stopped at box edges (a step); the reach is widened.
  - Every contour was drawn as an index line; now only one level is.
- **Set pieces:**
  - Tower panel lines, intake fluting and the second crane rail were invisible or doubled.
  - Each set piece now keeps its own road width for all its steps.
- **Not fixed (low confidence):** a deck baked more than 2200 px from a page edge may show a 12 px step there later.

**Curls, railways (2026-11-29, found by driving and dumping the map at each fallback chain):**
- **Road trapped (endless fallback circles):** four causes, all fixed and re-driven.
  1. Buildings' reserved ground was a 125–130 px blob that reached over the road beside landmarks. `blocks()` now uses the real outline with half the road's width + 30.
  2. Plots, landmarks and side roads were laid across the ground just ahead of the road's end. `_ahead_free` and the side-road check keep a 550 px circle 450 px ahead clear.
  3. A piece could end in a pocket. `_has_way_out` requires straight ahead or ±0.5 rad clear for 600 px.
  4. A river's exempt zone near its crossing reached a loop's other leg; it is now exempt by road index.
- **Before and after (40 s drives):**
  - The committed version had chains of 20–60 fallbacks in the station and railway drives.
  - After: downtown 1, docks 2, normal 1, station 1–2, railway 0–2 fallbacks, no chains.
- **Railway:**
  - Lines only beside road that bends with a radius over about 460 (folds on tight bends scrambled the tracks and trains).
  - The railway now looks back 1600 along the road; a piece alone was too short, so lines were almost never laid.
  - Railway drive: 9 stretches of track and 1 station.
  - **Not yet working:** the "station" dev jump still places none.
- **Not checked visually:** the river-under-crossing fix.
- **Round 2 checks (PC, a screenshot every 3–4 s, each looked at):**
  - **Drives:** crossing, normal run (downtown), highway, docks, pass, station.
  - **Self-crossing bridge:** marks and smoke are on the deck, and it is not faded on top.
  - **Fallbacks:** single ones, no chains.
  - **Railway:** clean where placed. It is rarely placed: lines need gently bending road, which is rare on a drift road, so the "station" jump seldom shows one.
  - **Found, not fixed:** in the docks, a white straight-edged wedge cut into the sea where it is clipped round something nearby.
- **Docks sea (2026-11-29), found by drawing the sea pieces at a screenshot:**
  1. On a sharp bend a piece's water lost the corner vote (corners' nearest road points flip sides), leaving a white wedge. Now a piece is also kept if it contains a point straight out from the road on the sea side.
  2. Where the docks end, or the sea changes side at a page edge, the last piece was cut square (it can't know it's the last). The first piece after now adds a tapering closing piece, which narrows to the waterfront and never reaches past the piece (a rounded cap had boxed the road in: 15 fallbacks).
  3. offset_polyline defaulted to square ends and joins; it is now ROUND.
  4. Notes written before the sea showed as white holes in it; notes keep off the sea side in and just after the docks.
- **Not identified:** two small straight-edged shapes beside a tall building over the water, possibly its shadow.
