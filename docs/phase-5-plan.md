# Phase 5: the open road, the police and the crash

Written 2026-12-23. **Part 1 is built (2026-12-23); parts 2 to 4 are not.** Raseel answered the questions the same day (at the end) and agreed how drifting counts in the chase.
The code-level detail is in [plans/B-open-road-police.md](plans/B-open-road-police.md) and
[plans/C-hydrants-crash.md](plans/C-hydrants-crash.md), written 2026-12-22. **Where they differ, this page wins.**

## What changed since those two plans

- **The crash page is done.** Phase 2 rebuilt it (rush_note.gd `_draw_way`): a light-edged road with a dashed middle, scaled to the frame, a red cross at the end. Left: look at it after a run of a few metres.
- **Just drive never ends,** so the breaking car shows where a run ends in a crash: the rush and the police chase.
- **The phone already draws the 3D car like its pictures** (car_bake.gd, looks.gd, phase 4). The breaking car's riskiest step is mostly proven, and it must wear the paint, wheels and special paint the player chose.
- **All nine car models are our own,** the Okami too. The licence warning in plan B is out of date.
- **Every button is a tap,** and drift points count silently in every mode but just drive. The chase does the same.
- **The rush already has nobody else on the road before the second station,** and its first stretch is dry.

## The twelve made-up players (not evidence; IDEAS-5.md in the notes folder)

Laura and her son Hugo are one of the twelve; where they disagree both are named.

| Idea | What they said |
|---|---|
| Police chase | Want an end they can win: Arjun, Rahul, Imran, Hugo. Endless, one number: Kenji, Tom, Sofia. A set time: Priya, Dan. Would not play it: Emma, Meera, George, Laura; a page of its own bothers none of them |
| Red line in the chase | Turned back: nine. Ends the run: Kenji, Tom, Sofia |
| Police in the rush | A fine: Arjun, Kenji, Rahul, Tom, Imran, Dan, Hugo. None at all: Emma, Meera, Priya, George, Sofia, Laura. The weakest idea |
| Easier start | Yes: ten. As today: Kenji, Sofia (slow for a good player) |
| Breaking car | Yes, but it can be skipped: eight. As today: Emma, Meera, George, Laura |
| Hydrants | At the outside edge only: Kenji, Tom, Imran, Dan, Sofia. Everywhere: Arjun, Laura and Hugo. Only to look at: Emma, Meera, George. None: Rahul, Priya |
| Fuller road | A few things done well: eight. All: Meera, Hugo. As today: Arjun, Rahul, Sofia |

What they noticed that nobody had asked:
1. A finger is already on the screen at a crash: only a **new** tap may skip it.
2. A car that bursts apart on a painted line looks wrong. It has to hit something.
3. There is no reverse, so "caught because you are stuck" must never be the game's fault. Being turned back must not fill the ring by itself.
4. Just drive never ends, so a puddle there would stay for ever.
5. Police, petrol, rain and a rival together are too much: one trouble at a time.
6. Colours alone can't carry it: the ring fills by length, hydrants have a dark outline and a pale cap, puddles have a drawn edge.
7. Everybody will ask why the Okami can't be won. (It is planned for round two.)

## What will be built, in this order

Each part ends with our bug pass and then the performance chat. Each has its own switch. A commit only when Raseel says so.

**Pictures first.** Before a part is built, Raseel sees it drawn: the chase's page, driving screen and end page; the hydrants and the water; a car broken lightly, medium and hard; the new things on the road. Only what is approved is built.

### Part 1. The police chase (plan B, sections 2 and 3)

**As built** (this wins over the plan below where they differ): `chase.gd` on top of `rush.gd` (its `WITH` switches turn the petrol, stations and signs off), `police.gd` (the Okami, on `rush_rival.gd`), `chase_gauge.gd`, `chase_note.gd`, `chase_paint.gd` (the siren as paint on the road). `cop_driver.gd` and `escape.gd` were not needed.
- You start 25 m in front of the police (`START`; the road's first straight is longer for it: `first_straight` in drift.gd). They come after 1.5 s (`WAIT`; Raseel, 2026-12-23: sooner) and are only getting going for the first 24 s (`SOFT_FOR`).
- The ring fills in 4.4 s while they are within 135 px, 1.8 s when you hardly move, and runs out in 3 s. The siren gets louder with it (`LOUD`), and once it is red the phone knocks with its beat (`BEAT`).
- How hard they push (2026-12-24; Raseel played it: too easy, even in the first car they never caught up): they drive each bit of the road as fast as you just did, plus `PLAIN` px/s, or minus `DRIFTED` while you drift round a bend. So only drifting gets you away, in every car; zigzags on a straight are no drift. Before, they had a speed of their own (`PACE`, `BY_CAR`), lower for slow cars, and eased off about 30 m behind. The robots now: beginners about 20-65 s, good drivers 70 s to over 150 s with several close calls.
- Tried with robot drivers: a practised one lasts about 1 to 4 minutes, a beginner 5 to 26 s (mostly their own red lines), zigzagging on a straight is caught in about 20 s. The points come to about as many a second as in the rush.
- Saved for each car: `[chase] points_<car>, metres_<car>`.
- The red line still uses the present crash and says "wrecked"; the breaking car of part 2 takes its place.
- Bug pass (2026-12-23): the police that had fallen far behind were hardly ever put back nearer (`_astray` asked `on_page`, which counts a good deal more than the screen; it asks `_in_view` now); a run over at once left the wrecked page's box empty (chase_note.gd). About eight minutes of play leave nothing behind in memory.
- No self-crossing bridges come in the chase: rush_road.gd lays none while another car is on the road.
- Far along any open road (about 5 minutes on) small round spots of the scenery were not drawn: the numbers got too big for Godot to cut them into triangles. Fixed in brush.gd `fill` (only further than 20000 px out, so the lap maps draw as before).
- Cries that went on for ever (Raseel, 2026-12-24, every map): each new person hit cut off the last "oof" and began again; somebody pushed along by the car cried every 0.3 s; a car held against a wall near people got the crowd's "ooh" every 4.5 s. All human voices now ask drift.gd `_may_cry` first (heard once, not again until nobody asked for 3 or 6 s). New voices must go through `say` or `crowd_ooh`, never straight to `_play_at`.
- An escape that is earned with drift points: built, see docs/plans/D-chase-escape.md.
- Driving the Okami, the police car is the same car: left so (Raseel, 2026-12-23).
- Third arcade page, open from the start. Endless new road, day, night and rain as in the rush; no petrol, no stations, no rivals.
- The Okami starts behind you. Close behind you, a ring fills; get away and it empties. Full: caught.
- It ends when you are caught, or when you cross a red line: then the car is wrecked (the breaking car). Staying free for 2 minutes pays bonus points and the run goes on.
- It speeds up slowly, up to a limit that can still be outrun.
- **Drifting (agreed by Raseel, 2026-12-23):** (1) the Okami is quicker on straights and runs wide in bends, so a good drift is what opens the gap; (2) the big number is drift points, the distance is small beside it, and the best is kept by points; (3) a drift with the Okami close behind pays more, up to double, so staying just in front of it is worth the risk; (4) being caught or wrecked never takes points away.
- (3) is an exception to "the same scoring everywhere"; how much it adds to the points total has to be measured.
- New files: police.gd, cop_driver.gd, escape.gd (on top of rush.gd), chase_gauge.gd. A siren recording is needed (free licence, noted in the credits).
- Done means: a clean robot driver lasts 3 to 6 minutes and a messy one about 1; wiggling on a straight doesn't outrun it; the police car is never seen appearing, vanishing or driving through you; nothing left behind after ten goes.

### Part 2. The rush (plan B section 4, plan C 9b)
- **Easier start:** first station at about 350 m (about 610 now), then further each time, today's distances from the fourth. Bests stay as they are.
- **Police:** about one event in four, never before the fourth stretch and never in rain. A siren is heard and a sign seen at the station before. Escaping gives 20% petrol. Caught: the run is over, as with an empty tank; the page says "caught".
- **Breaking car:** used here and in the chase. The car goes on over the red line and breaks on what is there (a house, a tree, a barrier), or digs into the ground.
  - **Physics, not a fixed animation:** the speed, the direction and the point of the hit decide what bends, what opens and what tears off. Loose parts keep the car's speed and turn, hit the ground and what stands around, bounce and slide. Two crashes never look the same unless they were the same.
  - 2.2 s of slow motion; a new tap skips it. The old spin at the crash goes. Nobody is seen inside.
- **Crash page:** checked after a very short run.
- Done means: the car changes from picture to 3D with no visible jump, in every paint; whole again after "again"; five crashes in a row leave nothing behind.

### Part 3. Fire hydrants (plan C 9a)
- Every map has its own version. Six to eight a lap, about one a kilometre on the open road. Fixed places on the maps, **on the good line too**: getting round them, and round the puddle, is the challenge.
- The puddle flows and fills realistically: with the slope, along the kerb, slower as it grows.
- The jet, the puddle and three seconds without grip exactly as Raseel described them (docs/TODO.md 9a).
- Only you break them. Everybody slides in the puddle, the rivals too.
- A slide in a puddle pays no drift points, or it would be the best place to collect them.
- Just drive: the puddle dries and is removed after a while (you never come back to it, and it would fill the memory). The car keeps its grip there (my reading of the answer).
- Done means: grip is lost only where the water already is, and comes back with no jump; the puddle stops at the kerb; at most four jets at once.

### Part 4. A fuller open road (plan B, section 5)
- The whole list of plan B, one thing at a time: first trains, boats, birds, the big wheel and new hills, then planes, tractors, wind turbines, market stalls and the suburb.
- It must look like the same artist drew it: same pen, same kind of drawings. Drawings the game already has may be used again, but not so often that it shows.
- Everything stays clear of the road's edge.
- It must stay inside today's drawing time on the phone. This part is the biggest risk for 60 FPS, so it comes last and is measured thing by thing.

## Not known until it is on a phone
Whether the chase is tense or tiring, whether the ring feels fair, how three seconds without grip feel, and the speed of all of it. Phases 3 and 4 have not been measured on the phone either.
Breaking cars and a police chase may also raise the store's age rating; the store's own questions decide that.

## Questions for Raseel
1. How the chase ends. (a) only when caught, best = metres, plus one fixed goal of 2 minutes that pays bonus points while the run goes on **(pick)**; (b) only when caught; (c) you win and it stops.
2. The red line in the chase. (a) turns you back and costs time **(pick)**; (b) ends the run.
3. Caught in the rush. (a) a quarter of the tank, never the last bit **(pick)**; (b) the run is over; (c) no police in the rush.
4. What the car breaks against. (a) it goes on over the line and hits what is there: a house, a tree, a barrier, or it digs into the ground **(pick)**; (b) it breaks on the line as if that were a wall.
5. Where hydrants stand. (a) at the outside edge, away from the good line **(pick)**; (b) anywhere along the kerb.
6. Hydrants in just drive. (a) water, but no loss of grip, and the puddle dries after a while **(pick)**; (b) the same as everywhere.
7. The first new things on the open road. (a) trains, boats, birds, a turning big wheel and new hills **(pick)**; (b) the whole list of plan B.

## Answers (Raseel, 2026-12-23)
1. (a), but drifting needs recognition too: look at how other drift games do a police mode. (Done, below; the proposal is in part 1.)
2. (b), and the car is wrecked with the breaking car.
3. (b): over, as with an empty tank, and it says you are caught.
4. (a), and it must be real physics: parts moved by the hit and their inertia, never a fixed animation.
5. (b), on the good line as well. "That's how we make a challenge."
6. The puddle dries and is removed after a while.
7. Everything on the list that is possible, in the look of today's drawings; reuse is fine, not too much.

## Police in other drift games (looked up 2026-12-23; store pages and reviews, not played)
- **CarX Drift Racing 2, "Endless Pursuit"** (an online event, 2025): the outlaw runs from the police and collects as many drift points as possible; the police are players too and ram.
- **Downtown Drift** (PC): every drift pays and raises a multiplier; hitting anything resets it. Evading and drifting both count. Steam: "very positive", about 250 reviews.
- **Police Drift Escape** (browser): the police are faster but can't turn as sharply, so sharp turns shake them off; police crashing into each other pays.
- **Need for Speed Heat:** the more wanted you are, the more your points are multiplied; caught, you lose the multiplier. Players complain about losing money when caught.
- **Need for Speed Hot Pursuit:** drifting and near misses fill the boost.
- **Pako Forever, Drifty Chase:** one solid hit and it's over, quick restart, more police or more speed with time.
- **Common complaint:** police that catch up unfairly however well you drive (Reckless Getaway, Kotaku).
