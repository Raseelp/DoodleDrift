# A fuller open road: the whole of phase 5, part 4

Written 2026-12-25, built the same day (see "Built" at the end); not committed yet. Raseel, 2026-12-25: plan it "not as two steps but together, the whole phase". So all of it is drawn at once, built one piece after the other without stopping, and comes to the phone as one build.

This page replaces section 5 of [plans/B-open-road-police.md](plans/B-open-road-police.md) where they differ. That section still has useful detail on the code.

## What Raseel has already decided (2026-11-26 to 2026-12-25)

- Everything on the list that is possible, in the look of today's drawings. Drawings the game already has may be used again, but not so often that it shows.
- Still pencil with a few touches of colour, as if the same person drew it.
- Drawings first, building after a yes. Nothing is swapped for a simpler version later.
- No sparks, bolts or effects nobody asked for. No writing in the game that talks to the player.

## How the road looks today

Seen on 2026-12-25, driving each place for 26 s on the PC (nine pictures each). The number is the share of the screen with nothing drawn on it, the bare road counted too.

| Place | Blank | What stands out |
|---|---|---|
| Industry | 56 % | The emptiest: a shed here, a yard there |
| Highway | 49 % | Fields like small rugs on blank paper |
| Town | 47 % | One row of houses, nothing behind it; side streets lead nowhere |
| Mountain pass | 35 % | The same hills every time |
| Docks | 29 % | Sea on one side, blank on the other. Boats stand still. **A fault:** white wedges cut into the sea in 3 of 7 pictures |

Apart from a few people nothing beside the road moves. So "fuller" needs two things: ground that goes on behind the first row, and life on it. New buildings alone would be more islands.

## What the player gets

### 1. The ground goes on (new in this plan; Raseel's question 1)
- Behind the first row: more roofs and back streets in town, fields that meet at their hedges, paved quays, yards with fences and pipes in the industry.
- It gets paler the further it is from the road and ends in paper. A strip right beside the road stays as light as today, so the road is still the clearest thing on the screen.
- Side streets have houses along them.

### 2. Each place gets its own new things

| Place | Standing | Moving |
|---|---|---|
| Town | Market street, funfair, bus station, burger place, playground, small hotel | The big wheel, flags, more people further back, some with a dog or a bike |
| Suburb (new, a sixth place) | Houses with gardens, a school with a playing field, a church, allotments, parked cars; street corners tight enough to drift | A bike, washing on the line |
| Docks | Fishing harbour with nets and crates, a lighthouse on a breakwater | Boats with a wake, a ferry, gulls |
| Highway | Wind turbines, green hills with the fields laid over them, sheep | The turbines, a tractor, birds that fly up as you pass, a plane landing at the airport |
| Industry | Fuller yards, pipes between the halls, goods wagons | Trains, chimney smoke |
| Mountain pass | Five looks: green, tea terraces, orange-brown rock, snow on the tops, thick woods | Birds, now and then a helicopter |

- **Trains** run wherever there is a railway today (industry, highway, town, docks). They come out of the engine shed at one end and go into the one at the other, so nobody sees one appear.
- **One look of the mountains for a whole stretch,** another the next time. Two looks blend where they meet.
- **Snow is only on the tops,** never on the road, so nobody wonders whether it is slippery. The rock isn't red: red means wall in this game.
- **Every place its own ground colours and its own trees** (firs in the mountains, no palms beside them), so that town and industry can be told apart at a glance.
- **At night:** lit windows in the new houses and the trains, the lighthouse's lamp, the plane's lights, red lamps on the turbines. All of it as soft as the lamps are now.

### 3. Rules, so that it doesn't get too much
- Two or three moving things on the screen at the most, and never two big ones together (train, ferry, plane, helicopter, big wheel). Question 2: fewer in the rush and the chase.
- They move ahead of the car, where the driver is looking. Beside it or behind it nobody sees them.
- Birds fly up away from the road, a different way each time. No shadow of a plane or a helicopter falls on the road.
- New people, dogs and bikes stay back from the road's edge. Playground and school stand behind the first row, with nobody in them.
- No helicopter in the chase: it would be taken for the police.
- A big thing (funfair, bus station, school, harbour, lighthouse) doesn't come again before at least four other big things.
- Nothing new stands on the road or reaches over it, and nothing hides the car. What moves never crosses the road.
- Market stalls, fences and bins fly when hit, as such things do today. A house or a wall gives the red edge, as today. Red edges must not get more frequent: that would make the rush and the chase harder.
- The same road in all modes: just drive, checkpoint rush, police chase, getaways. Station distances, garages and points stay as they are.

## How it is built

One switch file, `scripts/open_more.gd`: one switch for each thing. All off is exactly today's road.

| Step | What | Where | Taken from |
|---|---|---|---|
| 1 | The switches, and one layer for what moves: a short list near the car, worked out on another core, taken down with the road behind | new `roadside_life.gd` | `mall_map.gd` (birds, flags), `made_ahead.gd` |
| 2 | The ground behind the first row, drawn only once the road beyond is laid, so no later road runs over it | new `open_ground.gd` | the way `mountains.gd` does it |
| 3 | The white wedges in the sea | `street.gd` `_sea` | |
| 4 | Town, docks and industry | new `street_kit5.gd`, `MIXES` and `LANDMARKS` in `street.gd` | `city_fair.gd`, `mall_land.gd`, `lot_land.gd` |
| 5 | The suburb, with its bends, its petrol station and station names, and hydrants | `street.gd` `DISTRICTS`, `rush_road.gd` `PLACES`, `rush_sites.gd`, `hydrants.gd` | homes in `street_kit4.gd` |
| 6 | The mountains' five looks and the highway's green hills | `mountains.gd`, `depth.gd` | |
| 7 | Trains, boats, ferry, plane, helicopter, tractor, turbines, smoke, birds, people | `roadside_life.gd` | `street_kit4.gd` `train`, `street_kit3.gd` `boat`, `air_map.gd` |
| 8 | Night, rain, and sounds if wanted (question 2) | `night.gd`, `drift.gd` | |
| 9 | Our bug pass, a reviewer who hasn't seen the work, the performance chat, the release build | | |

To watch for:
- The big wheel has a material of its own in `depth.mats`: it must come out of the list when the wheel falls behind, or an endless road collects them.
- The road is laid about 2300 px ahead. Filled ground must never wall it in: it is booked only behind the road's end, as the mountains are.
- `getaway.gd` treats the docks specially; the suburb must be checked there too.
- `start_pieces.gd` has to be made again. The home page also uses the street: it must look and run as today.

## Speed

This is the biggest risk of the phase. The open road held 60 on the phone before phases 3 to 5; night, rain, the police and the hydrants have not been measured there since.

- **What moves:** at most 0.5 ms and 10 drawings a frame on the phone, all of it together.
- **What stands:** nothing extra in each frame but the ground's squares. More of them are filled, so their memory goes up: to be measured.
- **Laying it:** inside today's time for each frame, in smaller steps. Some steps take 3 to 7 ms on the PC today and already show up when the car is boosted. If there is more to lay, the road is laid earlier, not faster.
- Each step is timed on the PC against the build before it. What costs more than its share is made cheaper; if that isn't enough, Raseel is asked. It is not quietly left out or drawn simpler.

## Done means

1. In 20 stretches of each place nothing stands on the road, overlaps or hides the car.
2. Blank screen: from 47 to 56 % down to about 25 % in town, highway and industry, and the road is still the first thing you see.
3. No white wedges in the sea, and no edge visible where the filled ground ends.
4. Nothing appears or vanishes on the screen, and everything stands still in a pause.
5. Red edges are as frequent as today, and robot drivers get as far in the rush and the chase as before.
6. Ten minutes of road, and ten restarts, leave nothing behind in memory.
7. All switches off: today's road.
8. Small phone, tall phone and tablet; day, night and rain.
9. The performance chat has passed it.

## The made-up players

(They are made up, so this is no evidence.)

In the first round (2026-12-23) eight of twelve wanted a few things done well, Meera and Hugo wanted all of it, and Arjun, Rahul and Sofia wanted it as today. That is where the limits above come from. The second round, on this plan:

| Idea | What they said |
|---|---|
| Ground filled in | Paler with distance: seven. Full colour like the lap maps: Arjun, Rahul, Hugo. As today: Kenji, Sofia |
| What they would notice | Train 11, plane 9, birds 9, turbines 6, boats or ferry 6, helicopter 4, tractor 3, smoke 1, washing 1, flags and dogs 0 |
| What would annoy | People and dogs close to the road (5), birds over the bend (3), helicopter (2), a low plane or its shadow (2) |
| Things in town | Yes: nine, mostly for the big wheel |
| Suburb | Yes: six. No: Arjun, Kenji, Hugo, Sofia. Rahul and Tom: as today, it must look different from the town |
| Mountains | One look for a whole stretch: eight |
| Quiet sounds | Yes: seven. None: Kenji, Imran, Sofia |
| Where they wouldn't want all of it | Chase: seven. Rush: six. Just drive: nobody |

The rules above and the suburb's tighter corners come from these answers. All of it: `player-study/raw/ideas10-open-road.md` in the notes folder.

## Answers (Raseel, 2026-12-25): all four picks
And: start working and say when it is done. Raseel looks at it first and then hands it to the performance chat; nothing goes there before. The phone is used once, for question 4, and is free after that.

## Questions for Raseel (answered above)

1. **The blank paper behind the houses.** (a) Fill it in, paler the further from the road **(pick)**; (b) full colour to the edge of the screen, like the lap maps; (c) leave it blank and only add the new things.
2. **Moving things in the rush and the chase.** (a) One at a time there, up to three in just drive **(pick)**; (b) the same everywhere; (c) none there.
3. **Sounds when passing close** (train, gulls, plane). (a) Quiet ones, under the engine **(pick)**; (b) none.
   **Changed 2026-12-25: no gull cries, ever.** The repeating "aughhh" was a gull screaming 24 times inside the docks' background loop
   (Raseel confirmed it by ear). The gulls fly, silent. Any new loop: look at its picture first (ffmpeg showspectrumpic), nothing may stand out of it.
4. **Timing today's build on the phone before anything is added,** about 10 minutes. (a) Yes **(pick)**: otherwise nobody can tell later what made it slower; (b) build first, time it at the end.

Decided here without asking, to be struck if wrong: the suburb is a sixth place in every mode; one look of the mountains for a whole stretch; the white wedges in the sea are repaired; trees that fit the place.

## Built (2026-12-25): what was decided, what differs from the plan, and why

Every switch is in `scripts/open_more.gd`; set to false, that thing is as it was before.

| What | Switch | What was decided and why |
|---|---|---|
| Ground behind the first row | GROUND | Worked out in patches on another core and never booked as a plot, so it can't wall the road in or change its bends. A patch is drawn again if something is laid on it later. Paler with the distance from the road. Fields run up to the rim of a river gorge: at first a white strip stayed beside every river. |
| The road is laid further ahead | GROUND | About 3000 px instead of 2300: there is more to lay, so it starts earlier and not faster. |
| Hills and mountains | HILLS, LOOKS | Five looks (green, tea terraces, rock, snow on the tops, woods), one for a whole stretch, never the same twice running. Their colour now runs down to the road: the feet of the mountains were the blankest part. **Differs:** two looks don't blend; a pass is always followed by another place, so two never meet. |
| Trees that fit the place | TREES | Each place and each mountain look has its own kinds. |
| Sea | SEA_WHOLE | The white wedges are gone. |
| Suburb | SUBURB | A sixth place in every mode, with its own bends, petrol station, station names, hydrants. |
| Town, docks, industry, highway | MARKET, BURGER, HOTEL, FAIR, BUSES, PLAYGROUND, STROLLERS, FISHING, LIGHTHOUSE, TURBINES, SHEEP, GOODS, PIPES, YARDS, FLAGS | As in the table above. |
| Railway and airport | TRAINS, PLANE | They often found no room and were dropped, so hardly a train would ever have been seen. Now such a place is tried again further on. |
| Trains, boats, ferry, tractor, birds, smoke | TRAINS, BOATS, TRACTOR, BIRDS, SMOKE | At most three near each other, never two big ones; one in the rush and the chase. The smoke is small drawn clouds: the first try looked like soap bubbles. |
| Plane and helicopter | PLANE, COPTER | Timed by where the screen will show them. At first they flew where nobody was looking. No landing if its approach would cross the road. No helicopter in the chase. |
| Sounds | SOUNDS | A train passing and a plane landing, once each, quiet, from recordings the game already had. No loop, no gulls. |
| Night | with each thing | Lit windows, lamps on the funfair, lighthouse, a slow red lamp on each turbine, a little light on the ground at the burger place, hotel, bus station and market. |

## Timed on the phone before anything was added (build of 16:14, just drive, day, 720p)

| | Frames over 17 ms | Scripts | Draws | Things drawn | Nodes | Main thread | Graphics |
|---|---|---|---|---|---|---|---|
| Home page | none | | | | | | |
| Town, 3 runs | first run 7 of 33 ms and one of 50, of 1314; then none | 3.5 to 4.8 ms, at most 9.7 | 160 to 190 | 300 to 420 | 330 to 580 | 74 to 84 % | mostly 3 to 8 ms |
| Docks, 20 s | 5 of 33 ms, one of 50, of 1196; once 53 fps | 3.1 to 4.1 ms, once 8.2 | 64 to 120 | 173 to 450 | 322 to 414 | 69 % | mostly 1 to 5 ms |
| Mountain pass, 18 s | 19 of 33 ms, one of 86, of 1061 | 3.5 to 5.0 ms, once 13.5 | 62 to 189 | 174 to 513 | 264 to 520 | 75 % | mostly 2 to 8 ms |

40.9 to 41.5 °C. Not timed: highway, industry, night, rain, rush, chase. **The new build has not been on the phone.**

## Checked on the PC

- Blank share of the screen: town 8 to 12 %, suburb 8 to 11, docks 12 to 13, industry 13 to 18, highway 3 to 8, pass 11 to 21.
- Road laid for 300,000 to 500,000 px in each place, new against all switches off. Red edges: industry 29.3 against 28.7 %, highway 7.9 against 7.8, town 31.4 to 31.7 against 31.7.
- Restarts: eleven runs one after the other (just drive, rush, chase): nodes, things and memory stand still from the fourth on.
- Docks: the road there finds no room for a planned bend more often than before (2.9 to 4.1 times per 10,000 px of road against 2.0 to 2.4) and lays a short gentle piece in its place. That is the price of the whole sea. No robot run failed because of it.
- Rush and chase with the practised robot, new against all off: metres after 44 s in the rush 535, 544, 562, 576 against 547, 582, 551, 610; in the chase 738, 717 against 696, 696. No easier and no harder that could be told apart.
- Frame times on the PC, one run at a time, new against all off: 95 of 100 frames 16.7 ms in both; frames over that 9 and 3 against 3 and 4 in town, 8 and 11 against 3 and 4 on the highway, of about 360 to 480. Graphics 0.3 ms against 0.2. Draws 150 to 200 against 90 to 160. (Longer waits seen before were Chrome using the graphics card at 95 %.)
- Pause: trains, boats, birds, smoke and the clock stand still. Night, tablets (1200x1600) and sideways (1600x720): pictures looked at.

## Found and fixed in the bug pass

- **The suburb had no petrol station.** The rush asked for one and got a script error at every frame. It has its own now: a house with a workshop, two pumps under a small tiled roof with the name on it, homes with gardens round it (`rush_sites.gd _suburb`).
- **Walkers went across a petrol station's hedges, its way in and the note.** There is no pavement there: now they turn round before it. The same could happen in town before this work (`street.gd no_walk`, `spectators.gd _no_walk`).
- Trains, the plane and the tractor did not follow the hills (`depth.gd put`).
- People, flags, a tractor or a wheel could be left standing where their plot had been thrown away (`street.gd with_it`).
- A ground patch being worked out while something was laid on it kept the old drawing.
- Full-colour container stacks stood in a pencil yard. A second big wheel stood still.
- Ground patches beside the screen were drawn too, up to half of them: now they are tried against the slanted piece of ground the screen really shows (`open_ground.gd _in_view`, `depth.gd under`; tried in every screen shape: none hidden that could be seen).
- A mountain step is spread over three frames (`mountains.gd half_done`): the longest step 6.8 ms on the PC, 12.5 before that.
- Night trains had mostly dark windows.

### Second bug pass (2026-12-25, night: every new file and every changed line read again)

- **Water on the quay in the docks.** Sea is laid before the road after it is there; where that road bends towards it, a blue wedge lay on the land inside the quay wall (older than this phase, a little more often since). It is papered over with the real paper and taken off the sea's outline (`street.gd _land_again`): 438 places of about 16,000 looked at before, 10 of about 14,700 now.
- **Containers standing in the sea for the first seconds of a run** in the docks: the ground was drawn before the last of the sea was known (`open_ground.gd on_block`).
- **Dry strips with straight edges in the sea:** a narrow gap between two waters is filled as well (`street.gd _between`).
- **Blank paper at the top of the screen on the pass:** a patch of ground lower than the camera was taken for off screen. The test knows each patch's own height now (`open_ground.gd _in_view`, `_on_screen`, `depth.gd under`): 418 wrongly hidden in one drive before, 0 in the same drive after. The first pass's "none hidden that could be seen" was not true for the hills.
- **The big wheel, the flags and the plane had no night pen in the rush** (its night is set up after the first road): `roadside_life.gd _shader`, `night_known`.
- **A hotel took the shop signs off the houses drawn after it** (`street_kit5.gd`, `pen.quiet` was never put back).
- A walker caught inside a petrol station's stretch turned to and fro on the spot; now they walk out by the nearer end (`spectators.gd _way_out`).
- A patch or a tractor dropped while it was being made could stay behind; a landmark waiting for room took its number of tries along into the next place.
- Tried: what stands on the road, counted over laid roads in every place: nothing, no tractor either.

## The places change, the bridge and the dam are back (2026-12-25, night)

Raseel, after driving it: "I feel like I was stuck in village forever", and the big red bridge and the dam had not been seen for a long time.

What was wrong (nothing was stuck: a place lasted 370 to 610 m on average):

- Four of the six places looked alike: suburb, highway and pass are green, and the new ground had put small houses with pointed roofs behind the town. Several of them could come one after the other.
- The bridge and the dam were kept out of the rush and the chase on purpose (my choice of long ago: they are driven without a drift), and in just drive they came by a rare chance. When their ground was not free, a bare straight of 260 m was left.

What was done, each with its switch in `open_more.gd`:

| Switch | What | Where |
|---|---|---|
| CITY | The town is a city: blocks of flats with flat roofs behind, twice the towers, hardly a house with a garden | `open_ground.gd _town`, `street.gd MORE_MIXES` |
| CHANGES | No two places that look alike in a row (`ALIKE`), the one longest not seen comes next. In the rush and the chase a stretch of 44 s or more has two places. A race keeps its wide road | `street.gd next_of`, `rush_road.gd change_due` |
| SIGHTS | The first highway of a run has the bridge, the first pass the dam; after that now and then (6 in 10, at least 14000 px apart). Never at the start, before a station, on a police stretch of the rush, or where a getaway's garage comes. No room: no bare straight stays | `drift.gd _sight_now, _try_sight` |

- The police only follow over the bridge and the dam, about 16 m behind (`police.gd ON_SIGHT`): nobody can drift on a straight, so nobody could get away there.
- Houses stood in the sea for some seconds where the town met the port: they go as soon as the water is booked (`open_ground.gd _clear_off`).

Counted over 43 km in each mode, before and after: average place 591 to 414 m in the rush, 610 to 373 m in the chase, 409 to 469 m in just drive. Bridges and dams: 0 to 24 in the rush, 0 to 24 in the chase, 4 to 22 in just drive; every one of the 36 runs had one within its first 3 km.
