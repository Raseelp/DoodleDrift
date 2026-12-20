# Checkpoint rush, round 2 (2026-12-20, after Raseel drove it)

**Raseel said go (2026-12-20). Part 1 is built, not committed and not pushed. Not yet driven on a phone.**

### Raseel's answers
- Rain makes the road slippery too ("that would be cool"). This replaces the earlier "rain is only a look".
- The car turns into the station by itself.
- Prizes: +20 % petrol for beating one car, +30 % for winning a six-car race, +10 % for 2nd and 3rd. Other rewards come
  later, with the game's economy.
- Other cars about every second or third stretch, never in the first two, one race for every two duels. From the station
  before it, a small mark beside the distance tag shows that something special comes next.
- Downloads: anything, without asking.
- Later, not now: once the police pursuit exists as its own mode, it comes into this one too, like the duel and the race.

## Part 1: to build

### 1. Petrol and distance
- Stations about twice as far apart: about 42 s of clean driving at first (was 21 s), growing to about 48 s.
- The tank grows only a little: 38 s to about 52 s for a middle car. A clean drive then arrives with about 20 % at first
  and about 8 % later (was about 45 %).
- Each car has its own mileage. Slow cars (Datsun, pickup) go far on a tank; fast ones (Shelby, Polestar) burn it
  quickly but get there sooner. The distance to a station is the same for every car.
- One can between two stations (was 1 or 2), worth the same as now, always in a hard place: tight inside a sharp bend,
  right by a barrier, or far out at the end of a bend. Never on the easy line.

### 2. The petrol station
- No poppers, gate or chequered line. The station stands a little off the road with its own way in, past the pumps and out
  again: not a road, its own ground. The main road carries on beside it.
- Signs on the main road before it: a petrol sign with the distance, then an arrow at the way in.
- The car turns in by itself, as it already stops by itself (question 1).
- The hose starts on the machine itself, on the side where it hangs, at the machine nearest the car's filler.

### 3. Headlights
- Cause: the beam is one picture stretched over a shape that widens, drawn as two triangles that stretch differently, so
  it kinks to one side. And every car uses one guessed lamp position.
- Fix: two straight beams, one from each lamp, at each car's own lamp places (vehicles.gd `LAMPS`, as in the pit). Tail lights
  too. Checked in pictures for all nine cars, in several directions.

### 4. Gauge and weather on the screen
- The petrol gauge goes to the bottom middle, a bit bigger.
- The weather sits on top of it: a thin arc with a small sun or moon moving along it as the day passes, and a cloud, rain,
  mist or lightning drawn over it when there is some. No words.

### 5. Weather
- Each run: a dry day, then a dry night, then rain by day, then a rainy night. After that anything, at any hour, for any
  length: rain in the morning or evening, drizzle, heavy rain, mist, a thunderstorm, or nothing.
- Thunder: a soft flash over the paper, the sound a moment later. No fast flicker.
- Needs a free thunder sound.

### 6. The other cars
- One car to beat, as now, or a six-car race (five others) on a stretch that is made wider for it. Places with
  wide roads only: the highway and the industrial area.
- When it starts: the cars' names come up with the petrol you can win, the music changes to a harder track, the view pulls
  back and leans into the speed, speed strokes at the edges, stronger wind and engine sound. It all eases off at the next station.
- Prize: first place in a race gets more petrol than beating one car, second and third a little, the rest nothing extra.
- Never in the first two stretches.

### 7. The start
- Always in town, with something big beside the first bends: a stadium, towers, or a big square. Which one changes.

### 8. The jitter
- Measured on the PC: most frames take 2 ms, but those that draw new road ahead take 6 to 8 ms and up to 21 ms. On a phone
  that is likely a missed frame now and then, which feels like smooth, jitter, smooth.
- Fix to try: cut that work into smaller pieces, and spread it over more frames. One try, measured before and after, then leave it.

### Order
Headlights and hose, petrol and cans, jitter, stations, gauge and weather, start, races, then review, bug pass, release build.

### Done means
- [x] A clean drive arrives with about 10 to 25 % (robot driver: Datsun 13 to 23 %, Shelby 7 to 29 %, Mustang in rain 15 to 26 %,
  pickup 27 %, Evo 7 %). It varies with the road, and a person will use more.
- [x] One can a stretch, never on the easy line
- [x] Every station is driven into and out of, in all five places; no gate or popper left
- [x] The hose joins the machine
- [x] Both beams straight and on the lamps, all nine cars
- [x] Gauge and weather readable by day and night at 480x800, 720x1600 and 1200x1600
- [x] Weather order right at the start of a run, and different between runs after that
- [x] One-car and six-car races start, are won and lost, and end cleanly (a lost duel was never seen: the robot won all nine or more)
- [x] Frame times measured before and after the jitter fix, and with six cars
- [x] Free run, the lap maps and their races still load and start; their own code paths are unchanged
- [x] Every part behind its own switch, each tried switched off

## What was built, and the thinking (2026-12-20)

### Different from the plan above, and why
1. **The others' speed follows your own car and grows with the run.** They were first paced for a middling car: a slow car never
   caught them, a fast one lost them at once. Now they are set against what your car can do on that road (about 20 % slower at
   first, 10 % later), a little easier when they are ahead and quicker when they have dropped back, so it stays a race.
   A lone rival is a little quicker than that, because the robot driver won every duel. It still does: to be judged by hand.
2. **The names stand beside the cars only for the first seconds,** written on the screen and not on the road: on the road they were
   dark at night and lay over each other.
3. **Nothing special comes back to back:** at least one ordinary stretch between two events, otherwise it stops being special.
4. **The car's drift smoke, hits and engines of the others** are those of the lap races. Only the two nearest engines are heard.

### Added, and why
1. **Your place (3/6) at the top left in a race,** because with six cars you can't count who is in front.
2. **The place drawn on the road at the station (1st to 6th),** with its own light at night. The result needs to be seen somewhere,
   and the road there is empty. Without the light it was dark ink on a dark road.
3. **A wet road dries slowly** and so stays slippery for a while after the rain: it looks wet, so it should feel wet.
4. **The bolt, cloud and drops over the gauge** are the weather now; nothing tells what comes.
5. **A safety valve in the road drawing:** if less than about 90 m of road is ready ahead, it draws at the old, faster rate. In the
   tests it never opened; it is there for slow phones.

### What the review found (a fresh reader who had not seen the reasoning), all fixed
- A car that fell far behind or got far ahead was taken away and not counted: a duel won by a lot paid nothing, and a race lost by
  a lot could call you 1st.
- The sums for your car left out pulling away from the station, so the tank was about 2 % short.
- A wall touched just before a station still pulled at the car after it.
- The same place could come twice in a row after a race.
- Leaving the app during a stop on Android: it now always ends in a pause.
- With thunder switched off the bolt still showed. The big building at the start could have landed outside the town.
- Found by the switch tests: an error when a run began with a station very near.

### Measured on the PC (no phone was used)
- Drawing the road: the worst single step was one bridge built in one go, 37 to 111 ms; now at most about 9 ms. Frames over 12 ms
  in the same kind of drive: 16 of 23,235 before, 8 of 24,579 after.
- A six-car race: a frame takes 5.3 ms in the middle against 2.7 ms alone. Most of the rest is the other cars' driving and smoke.
- Now and then a single frame of 100 to 200 ms was seen, mostly as the others appear at a station while you stand. Repeating the
  same drive didn't bring it back (31 ms), and it was not in our own code. Not solved; watch for it on the phone.

## Part 2: to plan with Raseel after part 1
The open road feels empty next to the lap maps. Keep the one-line road and the style; add more to the hills (colours, kinds
of hills), the town, the suburbs and the docks. Ask first, then plan.
