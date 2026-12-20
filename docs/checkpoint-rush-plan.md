# Checkpoint rush (the open road with a petrol tank)

Branch `checkpoint-rush`. Built 2026-12-20 while Raseel was away ("self-agentic mode"). Nothing is committed.
**Round two (the same day) changed much of this: [checkpoint-rush-round2-plan.md](checkpoint-rush-round2-plan.md) says what
and why. The switch table below is up to date; the history under it is round one's.**

## What it is

The open road has a page with two rows: **Free run** (the endless run, unchanged) and **Checkpoint rush**.

- The tank keeps dropping. Petrol stations along the road fill it. Empty: the engine cuts and the car rolls; rolling into a
  station still saves you, otherwise the run is over. Going off the road or over a red line ends it too.
- A new random road every run. No finish line. Kept per car: the most stations, then the most metres. It opens nothing.
- Every run starts in the town, beside a stadium or a tower.
- Five places in turn, each with its own kind of road: downtown (street corners), docks (narrow), highway (wide, long bends),
  mountain pass (U-turns, hills), industrial (in between).
- Each station is a stop of about 5 seconds: the car pulls in by itself, somebody fills the tank, and on the empty paper
  across the road the stretch is written down (name, the way driven, time, metres, petrol left).
- One petrol can between two stations, in a hard place. Every second or third stretch a duel or a six-car race to the next one.
- The day goes by: morning, evening, night, cold morning. Rain, thunder and mist come and go; a wet road slides more.
- Only names and numbers as text.

## Every part, and how to take it out

`WITH` at the top of [rush.gd](../scripts/rush.gd): set one to `false` and the rest still works.

| Switch | What it does | Its file |
|---|---|---|
| `stop` | the stop at a station (off: the tank fills as you drive through) | rush_stop.gd |
| `notes` | what is written on the paper beside it | rush_notes.gd |
| `signs` | the petrol signs before a station and the arrow on the road | rush_stations.gd `_signs` |
| `mileage` | slow cars go further on a tank, fast ones less far | rush_road.gd `mileage` |
| `cans` | petrol cans on the road | rush_cans.gd |
| `rival` | the duels and six-car races | rush_rival.gd, rush_driver.gd |
| `race_music` | other music during them | rush_heat.gd, radio.gd `instead` |
| `race_view` | the view further back | rush_heat.gd `zoom` |
| `strokes` | strokes of the pen rushing past | rush_heat.gd `draw` |
| `wind` | the wind | rush_heat.gd |
| `race_engine` | the engine louder | rush.gd `_engine` |
| `in_town` | the start in town beside something big | rush.gd `_build`, street.gd `first_mark` |
| `night` | the time of day and everything that is lit | night.gd |
| `weather` | rain and mist | rush_sky.gd (what comes when), night.gd (how it looks) |
| `thunder` | lightning and thunder in some of it | rush_sky.gd `_thunder` |
| `slippery` | a wet road slides more | rush_sky.gd `slip`, `SOAKED` |
| `sky_picture` | sun, moon and weather over the gauge | rush_gauge.gd `_sky` |
| `red_lines` | red along both edges of every road: over it, and the run is over | drift.gd `walls`, inks.gd |
| `continue` | "continue" on the page at the end. Only for trying the game out: **off before release** | rush.gd `carry_on`, rush_note.gd |
| `rails` | a knock on a crash barrier costs 5% of the tank | rush.gd `_against` |

The rest: rush.gd (the run), rush_road.gd (which place, what bends, when a station is due), rush_stations.gd and
rush_sites.gd (the stations and their drawings), rush_gauge.gd (the dial and the tag), rush_note.gd (the result page).
The whole mode goes by taking `"rush"` out of `modes` in home_menu.gd.

Numbers to turn: `TANK` (52 s), `USES` (how much of the tank each stretch takes: 82% at first, 93% from the tenth),
`SPILL`, `LOW` in rush.gd; `WORTH` in rush_cans.gd; `WIN`, `PRIZES`, `FIRST`, `FIELD`, `SPUR` in rush_rival.gd; `A_STRETCH`,
`KINDS`, `SOAKED` in rush_sky.gd; `BACK`, `TUNES` in rush_heat.gd; `HOURS` in night.gd.

## Changed from the first plan, and why

1. **Every station fills the tank to the top.** The plan kept spare petrol. With a 5-second stop, stations have to be 20 to
   35 s apart or the run is all stopping, so the stretches are measured against one full tank and grow harder.
2. **How far a tank goes is counted in time, not metres,** from what your own car can do on each bend. So the Datsun and the
   Shelby get an equally fair run, and a twisty mountain road isn't harder than a highway.
3. **The place's name is on the station's roof,** because the game is seen from above: a sign on the front can't be read.
4. **Beating the other car fills the tank past the F (120%)** instead of adding petrol: the tank is full there anyway.

## Added, and why

1. **Barriers spill petrol.** In a test a car nobody steered bounced along the highway's barriers all the way to the station
   with a third of the tank left. The free run is as it was.
2. **A tag at the screen's edge** with the distance to the next station, instead of the old red arrow.
3. **Touching the screen hurries the stop along** once the car stands, for who doesn't want to wait.
4. **Every third stop the map shows the whole run** so far, with each station on it.
5. **A needle with some weight**: it swings, trembles, jumps when you hit a barrier, and the red zone pulses when low.
6. **At night:** street lamps come on one after the other; panes light up in the windows that are drawn; headlights and brake
   lights; blinking lamps on the roadblocks; cranes, ships, trains, farmhouses, floodlights, the bridge and the dam; phones held up
   by the people watching; fireflies in the country; lamps mirrored on a wet road and on the sea; one lamp over the writing
   at the stations. Under a pause or the result page it turns back to day, because that is written on white paper.
7. **Sounds:** the nozzle, the petrol running, the hose hung up, rain, crickets (all BigSoundBank, CC0).

## What the checks found (2026-12-20)

Fixed: holes and straight edges in the sea where the docks' road bends sharply (street.gd `_sea`, only when `planned`); a
beaten car that stayed with you for two more stretches; stations that never left the memory; a car that froze when you
crashed; a car that drove off alone when the game was left during a stop (it now ends in a pause); a 0.3 s hitch when
the other car was loaded (it is loaded during the drive now); "new best!" for 0 stations; the mode's name running over
its paper in the corner of the home page.

Tried: whole day, 7 stations; every place; a driver who does nothing, a messy one; home, modes page, run, pause, dry tank,
hold to go again, home, free run; a tall phone and a tablet; all switches off, and only the stop off; the other maps load.
On the PC a frame takes about 3 ms with everything on (about 0.5 ms of it the night), the worst of 14,000 was 17 ms.
**Not tried: any phone.** The night is the part to watch there. The sounds were never listened to.

## Decided by Raseel (2026-12-20)

- Barriers keep costing petrol.
- Rain makes the road slippery (round two; before that it was a look only).

## Not in it

Choosing the road at a checkpoint and the delivery (not wanted); the drawing filling with colour and shortcuts (not now).

