# The redesign: "Linocut" (plan)

Written 2026-12-21. **Nothing is built. Raseel wants to start "tomorrow", on their word; then it is built to the end in one go**
(self-agentic mode: see "How Raseel wants it done").

The design is finished and picked. What it looks like is not decided here, only in what order it is built and when a part
is done. Read these first; where they disagree, the later one is right:

1. `HANDOVER-ui-design.md`: which drawing of each screen is final, the look, the sounds.
2. `DESIGN-ANSWERS.md`: short screens, first runs, things already won, buttons, the maps that draw themselves.
3. `linocut-screens/*.js`: the drawings, 720 x 1600, with every size and time in them. To copy from, not code for the game.

They are in `C:\Users\rasee\AppData\Local\Claude-Data\claude_pzs8sxrjxfjjc\side-session-notes\local_7486038e-a07d-4600-8929-716c0533f3e5\`.
That folder is outside the project, so part 1 copies what the game needs into it.

## The order, and why

| Part | What | Why here |
|---|---|---|
| 0 | Try the film inside C1 | The only thing that may not work. Better to know before anything is built on it |
| 1 | The pieces: blocks, letters, buttons, medals, locks | Every screen is made of them |
| 2 | The driving screens | Seen the most, and must never cost smoothness |
| 3 | Start cards, pause, end pages | They belong to the driving: after this a whole race is in the new look |
| 4 | Maps, settings, credits, quit | The way into a race |
| 5 | The pit and the showroom | The showroom is the biggest single piece of code to change, and nothing else waits for it |
| 6 | The big moments | They use the pieces, the maps and the cars from parts 1 to 5 |
| 7 | C1: the start of the game and the home page | It ends on the home page, which leads to the maps and the garage, so those must be there |
| 8 | Sounds together, tuning, review, bug pass | Needs everything in place |

**The phone, once:** Raseel installs the release build when everything is finished, and tries the whole new design then.

## How Raseel wants it done (2026-12-21)

- No stops between the parts and no questions on the way: decide, and write down why. Raseel tries it once, at the end.
- Each finished part is committed on the `redesign` branch. Nothing is pushed.
- Anything may be downloaded without asking: fonts, sounds, music. Still only what may be used in a game that is sold, credited.
- Creative additions are welcome: each with its own switch, and written down here.
- At the end: the doubts, what differs from this plan, what was added and how to turn it off, what could not be checked, and the
  thinking behind every decision (what was seen, what else was possible, why this).

## How it is built

- On a new branch, `redesign`, from `checkpoint-rush`. The old look stays there, whole. There is no switch between the old
  and the new look: two versions of 130 screens would both have to be kept working.
- New screens go in new files (`scripts/ui/`). The old drawing code goes when its replacement works.
- The rules of the game, the saves, the cars, the maps and the driving stay as they are. Times, medals and wins are kept.
- Each part has its own sounds. Real recordings only, with a licence for a game that is sold, credited in `sounds/CREDITS.txt`.
- Blocks with cut edges are made once and kept as pictures or shapes, not worked out again every frame.
- Checked for each part, muted and without a window: pictures beside the drawings; 720 x 1280, 720 x 1600, a tall phone with
  a camera hole, a 4:3 tablet; the longest names and numbers; animations turned off; the time a frame takes, before and after.

## The parts

### 0. The film test
C1 shows the film through the letters while the game loads. Godot plays only Ogg Theora, and the film must be converted.
- Measured so far: the film is 10.2 s. As it is now 7.9 MB; converted at 720 x 1600 it is 13 to 27 MB, at 540 x 1200 about
  10 MB. In the one picture I compared, the small one looks almost the same.
- It needs the font Protest Strike for the letters.
- Nobody tries it on the phone before the end, so the game has to look after itself: it counts its own frame times while the
  film runs, and if they are bad it goes over to the still picture, softly, and remembers that for this phone.
- Tried here with the film there is now: the cost of a film frame on the computer, beside the loading.
- **Done:** film and still picture both work in the letters, and the change between them can't be seen as a fault.

### 1. The pieces
Colours, two fonts, the block with cut edges, title, big and small button, switch, cut line, medal, chips, lock, podium,
fuel sign, arrows, torn edge, stamp on the road. One place for "what gives way on a short screen" and for the camera hole.
One way for buttons: what is pressed, its sound, its size for a thumb. The back button of the phone.
- The design pictures that the game needs are copied into the project, with the scripts that made them.
- **Done:** a sheet with all pieces looks like the drawings at all four sizes.

### 2. The driving screens
- Free run: the total with its bar to your best, gold once past it; the points being driven, the combo, the stamps; the
  lessons as pictures.
- Time attack: the clock against gold and against your best, the line at the end of a lap, the first bronze or silver.
- Duel and elimination: place, laps and the gap (red + behind, ink - ahead); the row of five, the last one on red.
- Checkpoint rush: the round dial with the sun, moon and weather round it, dark red under a quarter; the station tag, cans,
  the paper beside the station, the rival's tag. Readable at night and in rain.
- **Done:** every mode driven from start to end without anything old on the screen, nothing covering the car or the road
  ahead, and a frame no slower than now.

### 3. Start cards, pause and end pages
- The start cards of time attack, duel, elimination, free run and checkpoint rush, with your own car and its own medal times.
- Pause. The crash itself stays as it is; the black frame and the sheet after it are new.
- Every end page, won and lost, with how close it was. Nothing about a best on a first run.
- "Continue" in checkpoint rush stays for testing, in the new look, behind its switch.
- **Done:** every way a run can end has its page, and each button leads where the design says.

### 4. Maps, settings, credits, quit
- Maps and modes on one page instead of two; swipe from map to map; locked maps with what opens them and a button to the map
  that moves you on; two coming-soon pages with "more maps are on the way", and a date only once there is one.
- A map draws itself on the first visit (the city and the open road). A touch finishes it in 0.7 s. Its pictures are made
  again at the size of the game's own.
- Settings; the test switches on a page of their own, left out of the shop version; credits from the two CREDITS files and
  the car models; quit.
- Goes: the desk, the folded sheet, the little stories, the old settings beside the pit.
- **Done:** from a new player (only the city and the open road) to everything won, each state looks right, on a short phone too.

### 5. The pit and the showroom
- The pit itself stays as it is drawn now; its signs, its gear and the car's name and figures get the new look. Hold to start.
  The won car no longer drives in, and its slip goes.
- The showroom: the lit paper floor, the name on the wall, the dials, the arrows, each car's own effect behind it, then you
  turn it. Locked cars in colour with a lock and where to win them.
- It uses the game's own 3D cars, not the filmed ones.
- **Done:** all nine cars shown, changed and turned, with no more memory or waiting than now.

### 6. The big moments
A medal, past your best, the duel opens, the car is yours, a map opens (it draws itself), a rival is out, a duel or a race of
six begins in checkpoint rush, everything unlocked.
- The numbers of cars and maps are worked out by the game, never written in.
- If one win opens two things, they come one after the other. A moment missed because the game was closed is shown the next time.
- They can be reached from "jump to" for testing.
- **Done:** each plays from a real win, can be touched through, and every button goes into the thing that was won.

### 7. C1
The letters fill with the real loading, wait if it takes longer, then through the "l", the ink closes, the car tears the road
and the name lands. In full only when the app starts; after that the finished home page. A tap skips it once loading is done.

**The film is made new, as a trailer** (Raseel, 2026-12-21). Each shot is another place, and it shows off what is big in the game:
- the city: the big detailed stadium, and the streets between the skyscrapers
- the airport: a plane landing while the car drives
- the parking lot: the big shopping mall
- the winter village: the snowman
- the open road and checkpoint rush: the port, the stadiums, the petrol stations, the railway stations, the helicopters
- Different cars, drifting, with their own effects; day, night and rain. Cut like a trailer, with no shot that looks like the last.
- Filmed from the game itself, without the driving screen over it. It also runs behind the home page, so its end meets its start.
- As long as about 10 MB allows; the shots that show the most come first.
- A check that every place in this list can be seen in it.
- **Made 2026-12-21, waiting for Raseel's yes:** `preview/trailer/` (git-ignored; `.gdignore` so Godot skips it). 18.4 s, 15 shots,
  540×1200, 30 fps, cross-fades, the last shot fades into the first. `home-trailer.mp4` to watch; the Godot copies for the game. They were made by Godot's own film recorder (`--write-movie`), because
  this ffmpeg's Theora output plays back garbled in Godot. `trailer-source/` has the filming script, the take list, the cut
  list (`cut.py`) and the cut pictures, so a shot can be swapped without filming everything again.
- **Second cut, same day (Raseel's notes):** no shot may show writing from the game (the station card and names were
  switched off in the filming copy: `rush_notes.gd` `_draw` returns, the `draw_string` lines in `rush_stop/note/gauge.gd`
  off), and the car may not drive through another car (the mall shot now starts after the yellow car has passed). The
  stadium shot is now a drift through the bend below it, with the camera nudged toward the stadium (filming copy only:
  `drift.gd` `film_pull`/`film_k`). A drift through the crowd in the square was tried; it ran over the stalls, so it was left out.
- **Third cut (Raseel: duels and races, drifting in step):** four race shots, filmed close (film zoom 1.6): a city duel
  nose to tail through an S, the elimination pack one behind the other, an airport duel round a hairpin side by side, a snow
  duel chase. Film copy only: in a race the camera follows a driver of the game driving your car (`city_map.gd`), every car
  is given the same lap time so they stay together, and they keep more room (`driver.gd` APART 44 to 72, follows from
  further back). Copies in `preview/trailer/trailer-source/film-copy-patches/`. Every clip was checked frame by frame for a
  car inside another; where one came, the clip ends before it. Cricket ground, farms, mountain pass and the first skyscraper
  drive were taken out to keep the size: 19.7 s, `home-trailer-14MB.ogv` (0.3) and `-22MB.ogv` (0.45).
- **Fourth cut (Raseel: no crashing; drift out through the crowd; the pack bigger and all in view):** the stadium shot is now
  one drift: over the start line, off the road to the right through the people and flags on the red walk and the north stalls
  (all of them knocked flying, nothing solid hit), and back onto the road. It leaves the road after the line, because the start
  post (100 px tall, no collision) hangs over the spot below it from this camera. The pack shot: drivers hang the tail out 1.6x
  further (`driver.gd`, env DRIFTX, film copy only) and the camera keeps to the middle of the pack (env PACK); the clip is the
  U-curve onto the bridge from the frame the yellow and blue cars stop touching. 20.9 s; `home-trailer-14MB.ogv`, `-24MB.ogv`.

- **Done:** a cold start has no blank screen and no jump, and takes no longer than now to be ready, plus the animation.

### 8. The end
- The parking lot's medal times, and other numbers that were only examples in the drawings, set from real laps.
- All sounds together: nothing too loud, nothing twice, the music with it.
- Old files and pictures no longer used are taken out. The size of the app before and after.
- A fresh reviewer who hasn't seen this plan's reasoning, then our bug pass, then the release build.
- **Done:** every part above is done, and a last look finds nothing. Then Raseel installs it and gets the report.

## What could go wrong

| Risk | What I do about it |
|---|---|
| The film stutters on the phone, and nobody has seen it there before the end | Part 0: the game notices it and shows the still picture |
| Text too small, or a button out of the thumb's reach, seen only at the end | The sizes of the design are kept (26 px driving, 24 in menus), and the pictures are looked at in the phone's real size |
| The app gets bigger: about 10 MB for the film, up to 6.6 MB for the map layers. It is 156 MB now and should become 30 to 35 | WebP for the layers, the shadows drawn instead of stored, the old menu pictures out. Getting the whole app smaller stays a job of its own (to-do list, before release) |
| Nothing drawn for short phones | The rule from the answers: buttons keep their size, the picture shrinks first, then the gaps |
| The home film shows the game as it is now | If cars or maps change, it has to be filmed again: on the release list |
| Something that worked breaks | One part at a time, the old one kept on its branch, all modes driven after each part |

## Not in it
The police chase (right after this, its own plan), a fuller open road, new versions of the maps, the smaller app, new game rules.

## Raseel's answers (2026-12-21)
1. Stops: none, only when everything is finished.
2. A commit for each finished part on the branch: yes. No push.
3. The fonts, and any other download: yes, without asking.
4. About 10 MB for the film: yes, if it runs smoothly, and as a trailer (part 7).

## Log (self-agentic run, from 2026-12-21)

Decisions, changes from the plan and additions, with where each switch is.

**The trailer.** Raseel picked the fourth cut ("Yep, that's good. Use it."). The 14 MB file (`preview/trailer/home-trailer-14MB.ogv`)
is the one used: Raseel allowed about 10 MB "if it runs smoothly", and the smaller cuts lost too much in the drifts. If the
phone stutters, part 7's frame-time check falls back to the still picture.

**Part 1, the pieces** (`scripts/ui/lino.gd`, `scripts/ui/lino_button.gd`, fonts in `fonts/`, car cut-outs in `art/ui/`).
- Every screen draws with the same few pieces (block, cuts, medal, button, word tag, icons), so a change of look is made once.
- Blocks under 14 px are drawn as plain rectangles: the cut edge's wobble crossed itself on such small shapes and Godot
  could not fill them ("triangulation failed" in the log). Seen in a time-attack run; gone after the change.
- Fonts: Protest Strike and Familjen Grotesk (both OFL, from github.com/google/fonts). Credited in part 8.

**Part 2, the driving screens.**
- Free run (`drift.gd _draw_hud`): total block with cuts towards the best, chain block, stamps that fly into the total.
  First run: only the total, as drawn.
- The lessons on the paper (red walls, close gives points, crayon, ink) are now a block at the bottom of the screen.
  Switch: `inks.gd LESSON_ON_SCREEN` (false brings back the old writing on the paper).
- Pop words are lowercase and upright on the screen ("line", "×3", "clip +150", "perfect +300"), as in the drawings.
- Time attack (`timed_map.gd`): clock block, medal goal, lap cuts, gap to your best (ghost), start card with the three medals
  and, while the duel is shut, the gold strip and the locked duel box. The screen poppers at the line are replaced by chips;
  the confetti machines in the world stay. Switch: `timed_map.gd SCREEN_POPPERS`.
- `hud_style` in drift.gd: "free" or "lap". Lap modes keep the stamps flying but not the total block.
- Duel and elimination (`race.gd`): place block (red when last), lap block with the gap, the row of five cars with the ones
  out crossed through, "last one is out", 3/2/1 and "go" blocks, rival tags at the edge with their car and distance,
  "X is out" / "X is in". Start cards: duel "you vs them" with the gold "win, and the X is yours" strip only while the car
  is still to win; elimination 5-4-3 with what 1st or 2nd opens (the map name is worked out from the ladder, not written in).
- The news line now says "Doro is out" (was "The Doro is out"): shorter, it fits the block on a 320-wide screen.
- Checkpoint rush (`rush_gauge.gd`): the round dial at the foot (dark red face under a quarter), sun or moon and weather on
  its rim, distance tag at the top (gold under 250 m) with an arrow that turns to the station, red "duel"/"race" tag under
  it, stations block, duel and race cards. The pause button stays ink at night (it was lightened before).
  `ROOM` (the dial's height kept clear for station cards) went from 200 to 222 to fit the bigger dial.
- Watching (a test switch, `[dev] watch`): a block with the rival's name, its lap clock and last lap.

**Part 3, start cards, pause and end pages** (`scripts/ui/end_page.gd`, used by `pause_note.gd`, `rush_note.gd`, `race.gd`,
`timed_map.gd`).
- One page layout for every ending: the stopped game greyed in an ink frame with what happened on a tag, then the big
  result, a strip, three numbers, a row of cuts (or what was won), and the buttons. Each mode only fills in a dictionary.
- Holding anywhere still goes again (as before), and the "again" button fills while you hold, so the old habit keeps working.
  The home, again (tap) and continue buttons are taps.
- The driving numbers are hidden while a page is up (the drawings show the picture clean); a pause gives them back.
- Pause: "paused", three numbers that suit the mode (free run: total, this drift, best; lap: clock, % done, next medal;
  race: place, lap, gap; rush: stations, petrol, next station), red "go on" (hold), start over, home.
- Rush end: the whole way drawn on ink in the frame, stations in gold with their names, a red cross where it ended.
  "80 m short" in red when the petrol ran out within 400 m of a station. "continue" stays behind `rush.gd WITH["continue"]`.
- Race ends: duel won/lost, elimination out/3rd/through, and what it opens on the red button ("elimination", the next map's
  name, or "drive" after the last map). Time attack's page (only when the lap opened the duel) shows the medal beside the time.

**Part 4, maps, settings, credits, quit** (`scripts/ui/front.gd`, `map_draw.gd`, `credits.gd`; pictures in `art/ui/maps/`).
- The new pages are one layer over the pit, made by drift.gd when the home screen starts. Switch: `front.gd ON` (false brings
  back the old desk, sheet menus and pencil settings, which are left in place untouched).
  Why a layer and not a rework of home_menu.gd: the old menus are a camera flying over one big sheet, built around the
  desk; redrawing them in place would have meant rewriting most of 3,600 lines, and a layer keeps the old way one switch away.
- Home page: ink, the road torn across it with the still picture under it (the film comes in part 7), the name, and
  "maps", "garage", "settings". "maps" (not "play"), as the design answers say.
- "garage" lets the pit show through with a back button; holding there still starts a run as before. The old corner
  buttons and the swipe up to the old sheet are off while `ON`.
- Map pages: one per map plus coming soon, swiped sideways. Picture, name block with 5 gold marks (medal points, duel,
  elimination), best lap with any car, the ways to play (the chosen one bigger with what it needs; shut ones grey with
  what opens them), red "drive". Tapping the chosen row also drives.
- "drive" starts the mode directly (a map: main.gd start_map; free run: a fresh run with the rub-out). The car is the one
  chosen in the garage.
- Locked map: faded picture with a lock, "come 1st or 2nd in the elimination in ...", podium, "go to ..." (goes to that map).
- Coming soon: one page (the design drew two; the second only differed by the dropped "a new map every week" line).
  Gold strip "more maps are on the way"; the date goes in `front.gd SOON_DATE` when there is one (on the release list).
- A map draws itself the first time its page opens (`map_draw.gd`): its first tool draws the lines, the others lay their
  colour band by band, then the name turns gold. A touch finishes it in 0.7 s. Remembered in the save (`[drawn] <map>`).
  Simpler than the design's version: the kit of tools under the picture is left out, because on a 1280-tall phone it would
  have pushed the rows off the page; the tools still come in and draw.
- Whole sheet (the grid button): progress of 20, the four maps, the cars won of all of them.
- Settings: sound, music, vibration, track, paper, camera height, graphics, credits, and "test switches" while
  `front.gd TESTS` is true (set false for the shop version). Test switches: open everything, forget my wins, car,
  watch a rival, jump to (5 a page).
- Credits: one scrolling list, from `scripts/ui/credits.gd` (music, sounds, engines, letters, cars).
- Back on home asks "leave?" with "stay" and "quit".
- Bug found while testing: pictures loaded only for the drawing were freed before the screen was painted and showed white.
  They are kept in a cache now (`front.gd _pic`).

**Part 5, the pit and the cars** (`front.gd` pages "pit" and "car"; small switches in `home_menu.gd`, `start_page.gd`, `garage.gd`).
- The pit (the garage) gets the design's pieces over it: an ink label with the way to play and the map (tap: back to the
  map page), the gear, a red "hold to start" that fills while held, and an ink card with the car, its four stats and a
  "garage" button. A small ink tag above the button takes turns between "hold anywhere to start" and which side drifts
  which way (the design's P2 note).
- Holding anywhere on the bare pit still starts the run. A touch on any page or button is the page's, not a hold:
  `front.gd lets_through`, checked in drift.gd `_unhandled_input`.
- The old pit pieces are off while `Front.ON`: the corner scraps and their icons, the pencil hint, the paper stats sheet,
  the map sheet the camera used to start on, and the cover after a win.
- The close look at a car is now the design's car page instead of the 3D showroom (its code is still there and comes back
  with `ON` false). Swipe or the arrows go through all 9: owned in colour, the rest as black shapes; the real specs,
  the stats with how they compare to your car, and one button: "drive" (back to the pit, where it takes over with the
  old swap), "win it in <map>" (that map, with the duel picked), the map's name when it is still shut ("win the duel
  there"), or "no race yet". The design's dark spotlight version (marked "chg") was not used; the paper one is the one
  drawn for most cars.
  Why: the 3D showroom is a different look from everything else in the redesign; the car pictures already exist.
- A car won since the last visit no longer drives into its spot (`garage.gd _expect`); part 6 shows it as a moment, so the
  news of it is left for that.
- Bugs found while testing: one tap came in twice (as a touch and as a mouse click), so a button could press the next
  page's button too; only touches are used now. The whole car card sat over the garage button and swallowed its taps.
  The card read the save before a swap wrote the new car; it reads the car being driven now.

**Part 6, the big moments** (`scripts/ui/moments.gd`, switch `Moments.ON`).
- Full-page moments: a medal, the duel opens, a car is yours, a map opens, everything unlocked. Each draws itself in
  (about 2-3 s); a touch finishes it, a touch after that goes on; its button goes into what was won ("race" starts the
  duel, "drive" puts the won car in the pit ready to drive, "go" opens the new map's page, where it draws itself),
  "later" goes on. If one win opens two things they come one after the other.
- They play over the end page of the run that won them (`pause_note.gd _freeze`). Anything missed because the game was
  closed plays over the home page the next time: what is still to show is kept in the save (the ladder's [news] lists,
  plus [news] all) and crossed off as each starts.
- The medal moment only comes with a lap that opened something (a lap that opens nothing keeps its result on the road,
  as in the drawings E1-E5), and before the duel-opens one.
- The elimination opening after a duel win has no moment of its own: the duel's end page already shows it in its row.
- Test switches, jump to, last page: each moment with a made-up win (only "everything unlocked" marks itself seen).
- Left as in part 2/3, not the animated drawings: past your best (the gold "new best" on the driving screen), a rival is
  out (the "X is out" block), the rush duel and race of six (the red tags on the rush screen). Why: they happen while
  driving, and the drawings' versions (a card cut in two, paint splashes over the road) would cover the road for 1-2 s
  mid-race; worth trying with Raseel on the phone first.
- Numbers of cars and maps are counted from the game, never written in.

**Part 7, C1 and the home film** (`scripts/ui/intro.gd`; `front.gd` switches `INTRO`, `FILM`, `TEAR`).
- When the app starts: on ink, "Doodle Drift" fills from the left with the film, the camera goes in through the "l" until
  the film is the whole screen, the ink closes, and the car tears the road open on the home page with the film in it;
  the name lands, then the buttons. After that, coming home shows the finished home page (no C1).
- A touch skips it once the letters are full.
- "Fills with the loading": by the time this page exists the game has loaded, so the fill instead runs on the frames as
  they come, never more than 1/30 s a frame: the slow first second (shaders, the pit) holds it back instead of skipping it.
- The film is the trailer Raseel picked (`preview/trailer/home-trailer-14MB.ogv`, copied to `art/ui/home_film.ogv`,
  14 MB of the app). It plays only while the home page is seen. If the home page runs slower than 40 frames a second
  over its first 4 s with the film, the film stops and the still picture is used until the app is closed (a weak phone).
- Missed moments (part 6) wait until C1 is over.

**Part 8, finishing.**
- Sounds: no new downloads. Every moment uses sounds the game already has (stamps, medal, best, rustle, swoosh, rip,
  screech), as the handover's table allowed ("may already be there").
- Credits: the two new fonts in sounds/CREDITS.txt and on the credits page. The film is filmed from the game: no credit.
- Parking lot medal times: the game's own (`mall_map.gd _gold`), not the made-up ones in the drawings.
- Old menu files are kept: `Front.ON` false brings them back (checked: the old map sheet comes up with no errors).
- A fresh reviewer read the code: 12 findings, all fixed (commit 1dfdb97).
- Release APK: 155.7 MB before, 179.1 MB now: the film 14.9 MB, the new pictures 8.2 MB (Godot keeps them lossless).
- Pictures compressed (Raseel's yes, 2026-12-21, "make sure you won't compromise in quality"): the 66 pictures in art/ui
  are stored as high-quality lossy WebP (quality 0.95) instead of lossless. Measured on what is visible over the paper:
  worst picture 41 dB, median 48 dB; side by side at 2× zoom no difference could be seen. APK 179.1 → 174.1 MB.
  To undo: compress/mode=0 in their .import files.
