# Garage at the meet (UI phase 4): plan

Status: **built on PC**: parked cars in colour with price cards; tap one for the close look (scripts/showroom.gd): the real car in 3D (cars/models/<id>.scn, packed by tools/pack_car.gd), the camera taking over from the sprite and moving live to a low three-quarter view, a drawn night showroom (paper, graphite, hatching, floor rings and the crowd placed in 3D), studio light (softboxes, lamp, rim), the lamp clacking on, a glint, headlights, phone flashes, an engine rev; the details written round it in white pencil with call-outs pinned to its parts; swipe to walk round; hold to sign to buy; drive this (animated swap). Confetti is one wallet saved within a second of pickup. Saved in drift.cfg ([garage] owned, parked).

## What it is

The night car meet on the start page becomes the garage. There is no new screen and no menu: the cars you own are parked at the meet among the show cars, and you choose and buy cars right there, on the paper.

## What exists now

- **One car:** the red Evo, `cars/evo.png`. It is a 3D-rendered car seen slightly from above, in 64 rotation steps (an 8 × 8 grid of 192 px frames).
- **Stats:** four hatched pencil bars under the start line (top speed, pull, grip, drift), taken from the game's global handling numbers. Every car would show the same.
- **Handling:** about a dozen global numbers in `drift.gd`: SPEED, ACCEL, STRONG_PULL, GRIP, ALIGN, TURN, YAW_LAG, SCRUB, DRIFT_FLOOR, FLOW_ANGLE, FLOW_SPRING, FLOW_DAMP, CAR_LEN, CAR_R.
- **The meet:** 11 show cars drawn in pencil, with a crowd, the van, lights and the drone.
- **Confetti:** collected in runs and saved as a total. It is shown, never spent.

## The cars: your models

From `Desktop/Car Models` (92 MB of .glb files):

| Model | Drive | Weight | Power | Character |
|---|---|---|---|---|
| Nissan Silvia S14 (drift build) | rear (RWD) | ~1,240 kg | ~300 hp (drift-build engine) | light, the easiest to drift |
| Nissan Skyline GT-R R34 | all-wheel (rear-biased AWD) | ~1,560 kg | ~330 hp | grippy, fast, harder to hold sideways |
| Toyota Supra MK4 (2JZ) | rear (RWD) | ~1,570 kg | ~320 hp | big power, long fast slides, heavy nose |
| Volvo Polestar 1 | all-wheel (hybrid AWD) | ~2,350 kg | ~600 hp | huge pull, very heavy, slow to swing |
| Mitsubishi Evo (today's) | all-wheel (AWD) | ~1,420 kg | ~280 hp | stays exactly as it drives now |

**Sprites made from the models.** A small Godot tool loads each .glb directly from your folder and renders it at the same 64 angles, camera tilt and light as the Evo, into a sheet in the same format (`cars/<name>.png`). Only the sheets go into the game (about the Evo's size each); the 92 MB of models stay outside it. The tool also measures each car's length and width, so it is drawn at its real size.

## Realistic handling

- **The idea:** each vehicle is described by its real specs: weight, power, drivetrain (rear, front or all-wheel), length, width, wheelbase, top speed, 0–100 km/h time, and weight balance.
- **Derived numbers:** the game's numbers are worked out from those specs relative to the Evo. With the Evo's own specs the formulas give exactly today's numbers, so the Evo drives the same.
- **What follows from the specs:**
  - **Top speed:** from the real top speed.
  - **Pull:** from power-to-weight and the 0–100 time.
  - **Grip:** from drivetrain and weight. All-wheel drive holds on and catches the slide sooner; rear drive lets go more easily.
  - **Drift angle:** rear drive goes deeper and holds it; all-wheel drive is shallower.
  - **Swing:** from weight and wheelbase. Heavy and long cars swing slower and wider; a light car flicks quickly.
  - **Speed lost sliding:** heavier cars carry their speed through a slide.
  - **Size:** the real length and width, for the drawing and for hitting the edges.
- **Vehicles that aren't cars** (a school bus, later) get specs the same way: 12 m long, very heavy, little power, slow to swing, and a wide turning circle. It just works.

## How it plays

1. **Your cars at the meet.**
   - Each car you own is parked in one of the meet's spots, drawn with its rendered sprite in colour.
   - The car you drive is the one doing tricks in the middle, as now.
2. **Cars still to buy.** They are parked as pencil sketches (outline and hatching, no colour, made from the same sheet), each with a handwritten price tag on a little card.
3. **Choosing a car.**
   - Tap one of your cars: the camera eases to it and a note is written beside it with its name, its character in a few words, and its stats.
   - Tap "drive this": it swaps with the trick car (the old one drives into the parking spot, the new one rolls out).
4. **Buying a car.**
   - Tap a sketch: the same note shows its stats against your car's, and its price.
   - **The buy button:** a creatively drawn pencil button, a ticket stub stamped "BUY" with a dashed tear line. Hold it: pencil hatching fills it from one end (about 0.8 s, like "hold to drive again"). Let go early and nothing happens.
   - **When bought:** the stub tears off along the dashed line, and the sketch is coloured in stroke by stroke.
   - **If you can't afford it:** the stub is greyed with how much more confetti you need.
5. **Stats under the start line.** They show the chosen car's values; while looking at another car, both are shown, the difference marked with a small arrow.
6. **Starting a run.** "Hold a side" stays the only way to start. The garage only works by tapping, on the start page.

## Prices

Decided later with the gameplay plan. For now there is a simple rule: the price rises with how good and how special the car is, the cheapest about a few runs of confetti and the dearest a few tens of runs. They are kept in one table, easy to change.

## Saving and dev

- **Saved in `save.cfg`:** the cars you own and the one you drive. Buying subtracts from the confetti total already saved there.
- **Dev settings:**
  - "own all cars" for testing.
  - "car" picks any car directly.

## Steps (each shown to you before the next)

1. **Render the sheets:** the tool, the four sheets made and compared side by side with the Evo's (angle, light, size).
2. **Mock image** of the meet as a garage: owned cars in colour, sketches with price tags, the note and the drawn buy stub. Wait for your OK.
3. **Realistic handling:** the vehicle specs, the formulas (the Evo unchanged), and each car checked in a PC drive (drift circle, speed, swing).
4. **Owned and locked cars at the meet,** with price tags.
5. **Tap to look:** the camera eases to the car and the note is written.
6. **Buy and swap:** the hold-to-tear stub, colouring in, saving.
7. **Stats compare** under the start line.
8. **Bug pass, phone test.**

## A licensing point to keep in mind (not blocking the build)

These are real, trademarked cars (Nissan, Toyota, Volvo; the Evo too), and two of the models are Fast & Furious replicas downloaded from a free-models site. That is fine for building and testing. Before a store release:
- check each model's licence, and
- either license the brands or rename and restyle the cars (as most indie games do, e.g. "Silva S14").

## Buying, as built (2026-12-01)

- **The ticket stays (2E).** No tear. Hold PURCHASE and the ticket hatches in. When it's bought:
  - a big OWNED stamp slams down across the screen (the picture jolts),
  - PURCHASE is scribbled out and DRIVE > is written in,
  - the stamp drops onto the stub where the price was.
- **From then on:** OWNED on the stub, DRIVE > on the main part (tap it to swap cars). The car you drive shows a greyed ticket, a tick, and IN USE.
- **Car models re-packed** (`tools/pack_car.gd`) with mipmaps, and a clear coat only on untextured paint. This removed the Evo's glitter on the wing and splitter. The models now take 16.7 MB (was 14.6 MB).

## Fixes (2026-12-01, afternoon)

- **The close look's car sat off its parked sprite on the phone.** The game read the screen size once, before the phone hid its bars. `drift.gd` now re-reads it whenever it changes. The match goes through the parked layer's own transform and the camera (`garage.spot_on_page`, `showroom._sprite_match`), so another screen size or a redesigned pit needs no changes. Checked at 320x570, 360x800, 405x903, 600x800, 768x1024, a window that grows, and a moved/rotated/scaled layer.
- **The swap.**
  - The old car rolls exactly into its spot: within 0.5 px, at its parked angle.
  - The new car drives out on one smooth curve and joins the loop ahead of it, never inside a spin.
  - Tyre marks close at the hand-over, so no straight line is drawn across the meet.
- **Pit trails:** about two laps kept (`MAX_MARKS` 700, was 2600), fading softly, at 60% of the run's darkness. The drawn rings under them are unchanged.

## Swap and bug pass (2026-12-01, evening)

- **The swap.**
  - The new car drives on while the old one parks. It's paced to join the loop as the old car stops.
  - It hurries out of the row if the old car is close, and the old car eases off until the spot is clear; the cars stay 84 px or more apart.
  - The hand-over frame went from about 0.12 s to normal: the car's length is reused, the old car's sheet is kept loaded, and the page art is redrawn after the swap.
- **Performance.**
  - The close look draws its 2D layers and renders its 3D only when something changes. Once settled: 0 redraws and 0 renders; the picture is identical.
  - The garage reads the save once a frame (it was a file parse per question, about six a frame).
  - The OWNED stamp's letters are made at one size while it moves.
  - The trail fade builds colours only for the fading part.
- **Leaks and bugs.**
  - The garage and the close look held each other and were never freed after a run (broken in `start_page._exit_tree`).
  - The engine loop now stops on close, and the lamp clack plays on every look.
  - The camera no longer whips round on close after many swipes.
  - The clock starts when the car is ready.
  - Near-square screens no longer produce NaN.
  - A purchase that's refused doesn't stamp.
  - A failed model load doesn't stall the warm-up.
  - The typed coin amount is saved when the settings close.
  - The counter is right after a quick restart.
- **Assets.**
  - Car textures are packed once and shared (about 46 MB less GPU memory).
  - The new sheets have mipmaps.
  - `tools/` is left out of the APK.

## Hand-back, textures, stats (2026-12-01, night)

- **The car's hand-back on close (and the hand-over on open).**
  - The 3D car sat almost still on its spot for about 0.38 s before the picture took over. It looks a little unlike the picture: other light, see-through glass, its own soft shadow.
  - It then cross-faded with both half see-through.
  - Now the settle near the spot plays 3x faster (0.2 s), and the picture stays fully drawn under the 3D car while that fades (`showroom.sprite_alpha`), so nothing shows through.
- **Car textures are ETC2** (`tools/pack_car.gd`), kept compressed on the phone.
  - Video memory at home: 360 MB → 216 MB.
  - Models on disk: 16 → 23 MB.
  - Before/after: `docs/texture-compression-before-after.png`.
- **The stats** (the car's name and bars) are their own small baked picture (`_bake_stats`), so a car change no longer redraws the whole page art. That frame was about 58 ms on a PC; it's now normal.
- **Credits:** a Credits section in settings, at release (see the licence notes above).
- **Price cards at the meet removed** (2026-12-01, at your request): the garage's price-card layer is gone; prices show only in the close look.

## Changing car in the close look (2026-12-01)

- **Arrows:** a white-pencil arrow either side of the car goes round all five cars (`Vehicles.ORDER`), the one you drive included (IN USE). Arrows only.
- **The change** (`showroom.switch_car`, `_switch_step`, `SW_S` 0.6 s):
  - The car on show drives off ahead, nose lifting; the next rolls in from behind and brakes to a stop, nose dipping.
  - The framing eases between the two cars' sizes.
  - The details fade out at the middle and are written in again for the new car.
- **The studio turns with the car:** the crowd and the floor marks are on the car's turntable, so a change never moves them on screen.
- **Closing goes onto whichever car is shown.**
  - For a parked one, its spot; the page's camera moves there unseen when the car changes.
  - For the car you drive, it closes onto it live as it drives (`spot = {"live": true}`); its picture gives way to the 3D the same way (`drift.car_fade`).
  - The camera's angle is kept continuous while it turns.
- The driven car's model is warmed at the start too.
- **Tyre marks under each car's own tyres** (2026-12-01): `drift._wheels` uses each car's track and axles measured from its model (`vehicles.gd` SPECS tr/fa/ra; was a fixed 13 units and fixed axle fractions), squeezed to cos 30 up and down the screen as the car pictures are drawn.
- **The next car brakes in with smoke, skid marks and rubber** (2026-12-01): white tyre smoke billowing from the rear tyres and rising (`smoke`, CPUParticles3D), four dark skid marks fading in to where it stops (`skids`), small rubber bits (`grit`); warmed at the start; the 3D view is laid on the page as pre-multiplied (`view_rect` CanvasItemMaterial), or anything see-through in it was dimmed twice.
- **DRIVE is held, like PURCHASE** (2026-12-01): the ticket hatches in as you hold ("hold to drive" under DRIVE), and confirms after 1.1 s.
- **Taking over during a swap:** holding the screen during a swap gives you the new car at once (`garage.hurry`). The old car finishes parking into its spot on its own (`parking`, its own Driver), including during the drive out to the run (`drive_exit`, `after`).
- **Cars touching at the meet** (`garage.contacts`, rectangle overlap): a burst of rubber bits and a puff of smoke where they meet (`tyre_fx.burst`), a knock (`bump`) and a short vibration. Nothing is pushed. 40 s of normal tricks touch nothing.
- **Garage sounds** (2026-12-01, `tools/make_sounds.py`, sounds/CREDITS.txt): whoosh into and out of the close look (with a thump as the lamp takes); a whoosh and a tyre screech when changing car; a rising tone while holding PURCHASE; the engine revving up while holding DRIVE; stamp, till ring and crowd cheer when bought; a tyre chirp on DRIVE and when the run starts; shutter clicks with the crowd's flashes. Engine sounds per car are left for later.
- **Cars steer round each other** (2026-12-01): every planned way (the run's drive out of the pit, the old car into its spot, the new car out to the loop) is bent round the other cars (`start_page.avoid_path`, `garage.obstacles`: three circles per car), keeping its start direction, so nothing turns at once. Early in the run, a car about to hit one is eased aside (`steer_clear`). The drive-out now keeps at least 23 px from every parked car (it was as close as 4).
- **A hold during a swap really takes over:** a touch during a swap used to be swallowed as a page tap (`start_page.tap`), so it never counted as a hold. Still holding DRIVE when the studio closes counts as a hold too (`drift.carry_hold`): the new car takes off as soon as the swap begins.
- **Braking smoke:** lumpy, wispy puffs (a noise texture) that roll as they billow, dense at the tyres and thinning, greyer, as they spread.
- **Black disc round the rear wheel after a change of car** (2026-12-01): Godot's CPUParticles3D, in this renderer, now and then drew one smoke puff solid black (black and fully opaque, whatever its colour ramp). The braking smoke is now a pool of 44 camera-facing sprites moved, swelled and faded in code (`showroom._smoke_step`), drawn over the floor's shadow, marks and skids. Also: looking at the car you drive, the studio's angle is held still while fully in, so the 3D stops redrawing when nothing moves.
- **Smoke stays outside the car** (2026-12-01): puffs start at the rear tyres' outer edges and drift back, up and out. Any puff drifting into the car's body is pushed out the shortest way, with its drift into the car stopped (`_clear_of_car`), so it rolls round the car and never shows through the glass or seats. At most about 12 puffs are in the air (60 a second while braking); 0.08 ms a frame on the PC; nothing at all when none are in the air.
- **Engine sounds per car** (2026-12-01): rendered with Engine Simulator from engines like each car's real one (`tools/engines`), at full and closed throttle every 1000 rpm, crossfaded by revs and throttle (`drift._engine`, `_load_engine`); only the heard loops play (4 at most). The close look revs each car's own engine (a low and a high loop).
- **Garage effects from real recordings** (2026-12-01, `tools/real_sounds.py`, BigSoundBank CC0): crowd cheer, camera shutter, braking screech and chirp, whooshes (changing car, into and out of the studio), and a shower of coin clinks for a purchase. The rising tone while holding PURCHASE stays synthesised.
- **Evo and Supra hiss removed** (2026-12-01, `tools/engines/make_engines.py` TWEAKS, `install_sounds.py`): the Evo's turbo has a silenced inlet and the Supra a real muffler (`mild_exhaust`); both get a gentle roll-off above 9 kHz. Their 2–6 kHz air noise is now below the S14's and R34's.
- **Quieter tyres, lighter night** (2026-12-01): every tyre sound (the drift squeal, scrub, chirps, paper rip, the studio's braking screech) is 4–5 dB down so the music leads; the night shade over the meet is about half as dark (alpha 0.2 → 0.11).
- **No snapping turns at the meet** (2026-12-01): `avoid_path` ignores the cars a way starts among (the car's own spot as it leaves it was pushing a kink right in front of it: 71° within 30 px, now 30°) and keeps the bend near the car no tighter than about 90 px round. A spin broken off part way (the hold, or a swap) carries on round the way it was going and settles on a spring (`Driver.extra_v`, `settle_goal`, `garage._settle`), instead of snapping back.
- **DRIVE launch sound** (2026-12-01): the tyre chirp when DRIVE filled is gone. The car's own engine (the game's, `drift.launch`) blips and holds about 4,300 rpm from that moment, through the camera flying back, until the car pulls away; the close look's engine crossfades out over 0.2 s. Pulling away, a low soft tyre bite plays and the held revs ease into the car's own over a second. Still holding DRIVE, it pulls away with no extra 0.25 s wait; let go before that and the revs fall away. `_load_engine` no longer restarts the loops of the car already loaded.
- **Engine start on DRIVE, no tyre chirp** (2026-12-01): when DRIVE fills, the car's own engine starts (its starter cranking, then catching: `sounds/engines/<car>/start.wav`, `tools/engines/install_starts.py`), the game's engine comes in as it catches with a blip and holds its revs; pulling away (from DRIVE or a plain hold on the page) the revs rise and ease into the car's own. The tyre chirp is no longer played anywhere (`chirp.ogg` removed).
- **DRIVE held into the run steers** (2026-12-01): the finger held from the close look was counted as a hold on the page (always the right side, locked till let go), so the car ran straight. Fingers are now tracked even where the page takes them (`drift.fingers`); once the run is yours, that finger is a normal hold on its own side.
- **DRIVE hold tone** (2026-12-01): holding DRIVE plays the same rising tone as PURCHASE; the studio engine no longer climbs with it, so the engine is first heard starting as the hold fills.
- **Bug pass on the garage, sound and movement work** (2026-12-01):
  - Pressing PURCHASE / DRIVE during a car change is ignored (`showroom.press`): the hold carried over to the next car at the halfway point and could buy or drive the wrong one.
  - Leaving the app while still holding DRIVE clears that hold (`drift._notification`): its lift may never arrive, and the car would have started the run by itself on return.
  - Letting go of DRIVE while the starter is still cranking no longer cuts in the engine's revs over it: the start plays out first.
  - `avoid_path` is about 3x faster (12.7 to 4.5 ms on a PC; it runs as the car takes off, twice when cars change): each point checks only the cars near it, and it stops once nothing moves. Paths differ from before by 7 px at most.
  - `chirp.ogg`, no longer played, is removed (sound, its line in sounds/CREDITS.txt, its cut in tools/real_sounds.py).
