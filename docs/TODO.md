# Doodle Drift: to-do list

In the order to work through them. Items marked **plan** start with research and a written plan for Raseel to approve before anything is built. Details of what is built are in the plan files under docs/ (each item names its file).

Updated 2026-12-02.

## The theme (found 2026-11-26)

**Doodle street drift.** The whole game is a pencil-drawn street scene on a notebook page, the way the start page's night car meet is drawn: hand-drawn cars, careless doodle people, street furniture, buildings, all in pencil, with the track running through it. Every item below is designed in this style.

## Built, needs a test on the phone

Everything here is built and committed, and checked on PC. Each still needs playing on the phone.

- **Home page and car meet** (scripts/start_page.gd): the start page is a pencil-drawn night car meet; the car you drive does tricks in the middle until you hold a side, then sweeps up to the start line and the run begins.
- **Garage at the meet** (docs/garage-plan.md): your cars are parked at the meet; tap one for a close look at the real 3D car in a drawn showroom, change cars with the arrows, hold PURCHASE to buy with confetti and hold DRIVE to swap. Seven cars from weakest to strongest: Datsun 240K (free), Evo, S14, R34, Mustang GT, Polestar 1, Shelby GT500. Each has its own engine sound and start.
- **Handling** (docs/handling-research.md): every car drifts when you hold a side. Dearer cars are steadier and easier to hold; cheaper ones overshoot and take more feel. Each car has its own character (a strength and a weakness). The old "classic" handling is gone.
- **Loading page:** shown from the very first frame after the splash while the cars warm up (on a fresh install this used to be a long blank screen); the splash is paper-coloured.
- **Run HUD, pause and crash write-up** (UI phases 2-3): the score pencilled on the paper, red-ink stamps for each drift, a pencil pause sign, and a hand-written summary of the run when you crash, rubbed out when you drive again.
- **Points and combos:** only drifting scores (angle x speed), with combos for linked drifts and cone/box clips at drift corners; confetti is collected for the garage.
- **Ink rules** (scripts/inks.gd): pen-colour chapters at page edges; red ink is a wall you must not cross; clipping cones in marked chapters; a note teaches each rule once.
- **The doodle street world** (docs/street-world-plan.md): five districts (downtown, docks, industrial, mountain pass, highway) that change at page edges, each built up with streets, buildings, plots, landmarks (stadiums, airports, railways with stations, cranes, skyscrapers), farmland and spectators at the best corners.
- **Depth on the page** (docs/depth-plan.md): the world is drawn as a camera above the car sees it: hills, crests, overpasses, river gorges with bridges, a big bridge over a wide river, and a dam with its lake.
- **Road fixes (2026-12-02):** no more spiral or knotted roads, the docks sea joins up without white wedges, railways end at an engine shed, and the self-crossing loop is removed.
- **Performance work (2026-12-01/02):** home screen cost halved, the road clean-up spread over frames, tyre particles 3x cheaper, the gorge shader skips rivers out of reach.
- **Sound:** tyre squeal, paper rips, engine with gears per car, garage sounds, and radio-style music that shuffles across runs.
- **Drawing and particles:** pencil road edges, the notebook page (torn edges, punched holes, page numbers), narrator notes and doodles, four-tyre skid marks, tyre smoke, rubber, graphite smudge and eraser crumbs.
- **Camera, restart and back button:** one top-down camera; a restart starts up the road; the back button pauses a run or asks before quitting.

## Next

1. **Gameplay loop, modes and engagement (plan).** What makes a run fun, what brings players back, and which modes to have. Street ideas to weigh: touge runs, a gymkhana lot, tandem with a ghost car, crowd points for drifting close to spectators, takeover events. Mode choice would live at the meet.
2. **Real car prices.** The prices are placeholders (Datsun free up to Shelby 3,000 confetti). Set them with the gameplay plan, so a new car takes a sensible number of runs to earn.
3. **Something on the road in place of the desk objects (plan).** The pencils, rulers and erasers on the road were removed on 2026-11-27, along with near misses and bumps. Something in the street style should take their place (street cones, barriers, parked cars?).
4. **Ink rules in the street style.** Review the ink rules against the street theme: red ink could become walls or barriers, and clipping cones could become street cones or spectators to drift past.
5. **Meets along the route.** The street plan has meets and gatherings as short set pieces during a run, like the meet on the start page. Not built yet.
6. **Cosmetic paints for the cars.** Different colours or liveries per car, bought with confetti.
7. **Performance leftovers (on hold, 2026-12-02).** In the mountain pass some frames are slow while the ground pictures are drawn; the river gorge adds draw calls and the dam adds triangles; after a few minutes the phone heats up and slows down, which is what makes long runs feel laggy.
8. **Multiplayer (plan).** How players could drive together or against each other (live or not), what it needs, and whether it fits a free game.

## Later

9. **In-game radio controls:** let the player pick or skip tracks while driving (music is in the dev settings for now).
10. **More narrator lines** when the jokes start feeling familiar (about 138 now).
11. **Credits and licences** (before release): a Credits section in settings for the car models, engine sounds and other sounds. The Evo and Shelby models are licensed for non-commercial use only: replace them or get permission before selling or showing ads.
12. **Release build:** an app bundle, and the download size: the APK is about 130 MB now (mostly the 3D car models and their pictures), against a target of 30-35 MB.
13. **Store listing:** new Doodle Drift screenshots and text (replacing the old Finding Light ones).
14. **Ad rewards (last).** Opt-in only: continue once per run, double confetti, a daily bonus.

## Done

- **Package name** (2026-11-25): `dev.raseel.doodledrift`, its own repo (Raseelp/DoodleDrift).
- **The area outside the track:** folded into the doodle street world.
- **UI phases 2-4:** crash summary, run HUD and pause, and the garage at the meet.
