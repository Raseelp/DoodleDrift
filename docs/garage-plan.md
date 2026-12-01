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
