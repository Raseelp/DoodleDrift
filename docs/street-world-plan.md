# The doodle street world: plan

Approved by Raseel 2026-11-26 with the recommended answers to the questions below (mostly pencil with a few coloured-pencil touches; fewer notebook notes once the street is busy; downtown first; spectators at corners plus a few walkers downtown). Nothing is built yet. Covers to-do item 2 (the street world) and the first part of item 7 (depth on a flat page).

## What we have to build on

- The road is generated piece by piece ahead of the car (`drift.gd`, `_grow_road`). After each piece, `scribbles.gd` and `inks.gd` get `on_block()` and add things beside it.
- Free paper is already booked in `scrib.rects`, so nothing overlaps the road or the notes, and the camera already zooms out to fit what is booked beside the road.
- The start page shows the target style: a car meet drawn in pencil by code (cars, people, vans, lamps), baked into one image so the frames stay cheap.
- Old road behind the car is dropped (`prune`), so memory stays flat however long a run is.

## The rule that keeps it from repeating

Nothing is a fixed picture. Every building, car, tree and person is put together from parts with random sizes, picked by a few rules, and drawn by hand in pencil (the way the meet is drawn now). On top of that, the **deck system the narrator already uses** decides what comes next: each kind of thing has a deck, a kind can't come back until enough others have had a turn, and a kind that has been missing for a while becomes more likely. So the street changes all the time, but never in a pattern you can spot.

## How it is put together (four layers)

### 1. Districts (what kind of place we're in)
- A run moves through districts: **downtown, docks, industrial, mountain pass, highway**, plus the **meet** as a short set piece.
- Which district comes next is picked with a small "what can follow what" table (for example docks can lead to industrial or a highway, never straight to the mountains). Each district lasts a random number of pages.
- A district decides the road too: downtown has tighter 90-degree corners, the pass has hairpins, the highway has long sweepers. The generator already has these corner types; the district only changes how likely each one is.
- Districts change at page edges, like the pen-colour chapters do now, with a short mixed stretch between them.

### 2. The street itself (drawn with the road)
- **Kerbs and pavements** on both sides, with gaps at junctions and driveways.
- **Painted lines:** centre dashes, stop lines and zebra crossings at junctions.
- **Small details:** drains, manholes, cracks, patches, oil stains, old tyre marks from other drivers.
- **Side roads:** short stubs branching off that end at the page edge or behind buildings. They make it a street, not a lone road.
- This is all flat, so it goes into the same baked image as the road edges and costs nothing per frame.

### 3. Lots (what lines the street)
- Each side of the road is cut into **plots** of random width (frontage), between the pavement and how far the paper reaches.
- Each plot gets one thing from the district's deck. Examples per district:
  - **Downtown:** buildings seen from above (flat roofs with AC units, water tanks, stairwell boxes, satellite dishes), a shop strip with awnings, a petrol station, a car park with parked cars, a little park.
  - **Docks:** container stacks, cranes, warehouses, a quay edge with water hatching.
  - **Industrial:** sheds with ridged roofs, chimneys, fenced yards, tyre stacks, pallets.
  - **Mountain pass:** trees, rocks, crash barriers, a viewpoint lay-by, contour lines (see depth).
  - **Highway:** crash barriers, gantry signs, a lay-by, fields hatched in rows.
- Every building is made from parts: footprint (a rectangle, an L shape or a notch), roof type, how many rooftop details and where, a shadow on the same side every time (the sun never moves). Two buildings with the same parts still differ in size, angle and pencil wobble.
- Street furniture fills the gaps: lamp posts (with a lighter patch under them), bins, benches, signs, cones, trees, graffiti on walls.
- The free-paper booking stops lots from covering notes, doodles or each other. When there's no room, the plot stays empty paper, which is fine.

### 4. People (the only things that move)
- Groups of doodled spectators stand on the outside of the **best corners** (the generator already knows them). They turn to watch you, like at the meet, and cheer or film when you clip or drift close.
- A few people walk on pavements downtown.
- Later the crowd can feed into scoring (points for drifting close to them), but that belongs to the gameplay plan (item 3).

## Keeping it fast

- **Bake per stretch:** everything that doesn't move (street, lots, furniture) is drawn once, into one image per stretch of road, just after the stretch is made. This is the trick that keeps the start page at about 10 ms. Drawing happens a little at a time over several frames, so making a stretch never causes a hitch.
- **Only moving things redraw each frame:** people, smoke, the car.
- **Budget to test against:** a frame no slower than now on the phone, and memory flat on a 10-minute run. Measure before and after each phase.
- Old stretches and their images are freed as they fall behind, like the road is now.

## Depth on a flat page (first ideas for item 7)

How other top-down games show height (from what I know of them; to be checked properly when we get to it):
- **GTA 1 and 2:** buildings are drawn with their sides leaning away from the screen centre as the camera moves, so they look tall. **Micro Machines:** a bridge is a road drawn above another one, with the car drawn smaller and a shadow when it is under, and the car hidden for a moment under the deck. **Mini Motorways:** on a flat map, tunnels are short dashed bits through hills, and bridges are just roads drawn over others with a shadow.
- On paper we can use **map conventions people already know**:
  - **Hills:** contour lines and hatching beside the road. The car's shadow moves further from the car the higher it is, it grows a touch on crests, and uphill slows it a little.
  - **Overpass (easiest, most effect):** another road crossing over the track as a drawn deck with railings and a shadow. The car drives under it and disappears for a moment under the deck.
  - **Tunnels:** the road through a hatched mountain shown as dashed lines, the way maps draw tunnels. The car shows as a faint outline inside.
  - **The track crossing itself on a bridge:** the hardest one. The car on top must be drawn over the road below it and the other way round. Leave this until the others work.
  - **Pop-up buildings:** a building drawn as if folded up off the paper, its side leaning with the camera like in GTA. This can come in a later pass.

## Suggested order

1. Districts and plots, with flat streets only (kerbs, lines, manholes, side roads) and the bake-per-stretch system. Measure.
2. Buildings and furniture for **downtown** first, then each district one at a time (each is a set of parts and a deck).
3. Spectators at corners.
4. Depth: overpasses first, then hills with contour lines and the car's shadow, then tunnels. The self-crossing bridge comes last, if at all.

Each step ends with a test on your phone before the next one starts.

## Questions for you

1. **Look:** keep everything in grey pencil like the meet, or allow a little colour (for example coloured pencil for roofs, trees and water)? I'd go with mostly pencil plus a few coloured-pencil touches.
2. **The page itself:** the street is drawn on the notebook page, so the notes, doodles and coffee rings stay. Should they become rarer once the street is busy? I'd go with fewer, so the street is the main thing.
3. **First district:** start with downtown (most to build, best showcase) or the mountain pass (fewer parts, easy depth)? I'd start with downtown.
4. **Spectators:** only at the best corners, or along the road too? I'd keep them to corners plus a few walkers downtown, for speed.

## Progress

- **Step 1 (2026-11-26):** built in scripts/street.gd. Districts, the flat street and plots as above. The bake-per-stretch system is not needed yet (each piece is one node of batched lines, drawn once); it comes with step 2, when buildings add far more lines. Side roads are kept short (110-190 px) because the road generator has to steer round them: in tests that caused 2-4 extra fallback pieces a minute.
- **Step 2 (2026-11-26):** downtown built in scripts/street_kit.gd (buildings, shops, car parks, parks, petrol station, furniture), filled from a mix like the notes' mix. GPU cost on PC with the street shown vs hidden: downtown 0.75 vs 0.44 ms, docks 1.12 vs 0.68 ms. Baking each piece into an image would cut that but costs memory (an image per piece, several MB each); left until the phone shows whether it is needed. Side roads now book their paper in street.taken (notes keep off it) instead of the notes' list the camera fits, which had made the camera zoom out.
- **Phone benchmark (2026-11-26, vivo I2127, downtown, 40 s autopilot, scripts/bench.gd):** not baked: 70 fps average, frame median 14.0 ms, p95 17.4, p99 19.9, 28 frames over 20 ms, ~1500 draw calls, video memory 75 MB. Baked: 86 fps, median 11.1 ms, p95 15.4, p99 16.7, 15 frames over 20 ms, ~970 draw calls, video memory 97 MB. Worst single frames were about 100 ms either way (likely laying out a new stretch).
- **Spread layout (2026-11-26):** new street laid out in small steps (3 ms a frame), road grown one piece a frame; baking on. Phone A/B, both baked, same 120 Hz: all at once 85 fps, p95 16.7 ms, worst frame 114 ms; spread 92 fps, p95 14.3 ms, worst 63 ms. Frames over 20 ms about the same (22 vs 24).
