# Races and weather (phase 3)

Built 2026-12-22 on the branch `phase-3-weather`. Drawings it follows: `final-screens/3-races-and-pause.png` in the notes folder.

## What each way to play has

| Way to play | Sky |
|---|---|
| Drift trial | dry day (nothing of this runs) |
| Duel | night, dry |
| Elimination | evening in lap 1; rain begins gently early in lap 2; night, rain and thunder in lap 3 |
| Elimination, winter village | the same hours with snow. Snow changes only the look, never the grip. No thunder |
| Just drive | day, evening, night and morning again: one whole round in 10 minutes of driving (full night after about 5). Every drive starts by day |
| Checkpoint rush | its own sky, as before |

The elimination's sky follows how far you have driven, and never moves faster than `HASTE`, so nothing jumps. "Start over" puts it back.

## Switches (scripts/map_weather.gd, `ON`)

`duel`, `knockout`, `drive`, `signs`, `slippery`, `thunder`. Each can be false on its own. `DAY`: the length of the round in just drive. `STORM`: the elimination's curve.
Help after losses: `HELP` in scripts/race.gd (0: none).

## How it is made

- **night.gd** shows it, as in the rush: one small picture of the lights (a quarter of the screen's size) and one shader over the drawing.
- **Coloured lights:** a sign's paint carries a key colour with its place in `Ink.GLOW`; the shader looks the real colour up. So what stands in front hides a sign, and it costs one small lookup.
- **Signs, screens, billboards** (ink.gd `_signs`, `_screen`, `_roof_board`): marks and shapes only, no words, no brands. City and just drive only by kind of house; the airport and the parking lot have tall lamps, runway lamps and lit windows.
- **The road's edges** are drawn light after dark on every map (`_draw_edges`), whatever the weather.
- **Winter village:** it is a painting, so its windows can't light up by themselves. Light falls on the ground in front of each house, and from the lamps in the square.

## Rivals

- **Wet road:** each rival has a second lap worked out for a soaked road and goes from one to the other as the road gets wet. `Driver.WET` says how much longer each car's lap takes (2 to 4 %), measured by `tools/wet_laps.gd`. Run it again if a car's handling or a lap changes.
- **Help after losses:** lose an elimination, and the next time on that map all rivals are 1.5 % slower for each loss in a row, 6 % at most. Getting through ends it. It never changes during a race and nothing on the screen says so. In the save: `elimination_lost`/<map>. Leaving or starting over is not a loss.
- **Cars above yours** are now those that are quicker round that map, no longer those further on in the car list.

## Checked

Whole eliminations at high speed on all four maps: no rival thrown off the road, no jump in speed or light, the order as on a dry road. Not checked: any phone.

## Bug pass (2026-12-22)

- Lamps and the light road edges reached a fixed distance, so on tablets, on a phone on its side and a little on tall phones they popped into sight. They now reach as far as the screen shows (night.gd `near_far`).
- The light road edge had a small gap at the start line of a lap.
- "Forget my wins" left the count of lost eliminations (ladder.gd `forget`).
- Checked: five screen shapes, starting each way to play over and over (memory stays level), pausing, starting over from the storm, no picture with the pure red that signs use as their key. If a plain red paint is added (phase 4), keep it below full red or with some green, or it will show as a lit sign at night.

## After Raseel's first night on the phone (2026-12-22)

- **The light road edge is much fainter** (`EDGE_K` in night_glow.gd, was 0.36, now 0.05 and soft instead of a hard line; 0 turns it off). It is there on purpose, so the road can be read in the dark.
- **The "ripple" beside the city's bridges** was that edge, mirrored five times by the river. With the fainter edge it is gone.
- **Stadiums** have floodlight beams you can see, down to the pitch (`Kit.flood`, the lamp kind "flood"): the city's arena from its roof, just drive's from their masts.
- **Bridges** have lamps: the city's two (new posts, also there by day, and red lights on the gates), just drive's big bridge, river bridge, overpass, dam and crossings (their posts were there, but gave no light: `Kit.deck_lamp`), and lanterns on winter's two.
- **Boats, piers, the marina and the lighthouse** have lights. The moving boats carry a lamp that is part of their drawing.
- **Bug fixed:** the big bridge's moving ship left its lamps shining at the map's middle, where there is no ship.

## The airport after dark (2026-12-22)

As real airports do it: nothing may blind a pilot, so there are small coloured lights low on the ground, and tall masts that look straight down.

- **Taxiway:** blue edges, green middle; a yellow row and a blinking pair where it meets the runway. (Red stop bars were left out: in just drive red lines are walls.)
- **Runway in use:** white edges, yellow on the last stretch, green where planes come in, red at the end, the lead-in lights, and the two white and two red ones beside it.
- **The closed runway** keeps its white edge lights, because the lap uses it (a real one would be dark).
- **Masts** over the gates, the cargo plane and the works; a red light on whatever is high; green rings round the helicopters; light out of the hangars; street lamps along the roads for cars only.
- All of it is `_after_dark` in air_land.gd; `LIGHTS := false` takes it away. The masts and street lamps stand there by day too.
- **Bug fixed:** at night whatever is painted blue was taken for water and mirrored the lights. The airport's tarmac and the mall's roads are blue. Both now say `sea` 0 (night.gd); in rain they still shine.
- Sources: FAA AIM chapter 2 section 1 (colours), Indian standard IS 11116 (masts high, turned away from the tower).

## Performance check, 2026-12-22

Only on the PC (720x1604), not on any phone. The night as first built made the script of a race about twice as heavy: every lamp, road edge and headlight was placed again by the script each frame.

- **night_glow.gd (new):** lamps, road edges and car lights are made once and placed by the graphics chip. The lamps are in patches of the map; just drive's road edges in pieces, one made a frame at most.
- **night_falls.gd (new):** rain and snow draw only the drops. Before, three layers were worked out for every pixel of the screen.
- **night.gd** keeps what moves by itself (fireflies, phones held up).

| Script a frame, night | Last commit (no night) | As first built | Now |
|---|---|---|---|
| City elimination, storm | 2.4 to 3.1 ms | 4.7 to 4.9 ms | 2.5 ms |
| Winter elimination, snow | 2.5 ms | 3.6 to 4.1 ms | 2.6 ms |
| City duel | 2.3 ms | 4.0 ms | 2.1 ms |
| Just drive, town | 1.5 ms | 2.5 ms | 1.5 ms |

The light's picture is the same as before at 720x1604, on a tablet and on its side (0.01 to 0.03 of 255 different on average where nothing else moved). One thing looks different, for the better: where the road crosses over itself, the light now lies on the bridge's edges, not on the ground beside them.

Still a cost: the shine of a wet road (six look-ups for every pixel), and the light's picture itself, which is one more picture to draw each frame. To be measured on the phone.

**Bug pass on the lights, 2026-12-23:** night_glow.gd and night_falls.gd read line by line. Just drive driven for about 25,000 px at night on three roads: lamps, patches, edge pieces and nodes go up and down but do not pile up. The airport by day looked at in 18 places round the lap: no lamp post or mast on the road or in a building. Nothing had to be fixed.

Later lights (stadium beams, bridges, airport masts), measured with the car held at the heaviest places in the storm, lights
on and off: city stadium, both city bridges and the airport's gates differ by less than the runs differ from each other;
drawing the light's picture takes about 0.06 ms more on the processor. Nothing had to be made lighter.
