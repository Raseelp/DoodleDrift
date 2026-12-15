# Modes and maps: plan

Status: **plan, waiting for Raseel's approval. Nothing built.** (2026-12-02, rewritten after Raseel's notes)

## The idea

The endless run stays as one mode. Next to it come **fixed maps**: hand-designed places, the same every time, so players can learn them, improve, and race each other on them. Each map hosts several **modes** (events). This is how most racing and drift games are built: CarX, Need for Speed, Absolute Drift, Art of Rally, Mario Kart, Hot Wheels.

Kept for later (Raseel, 2026-12-02): confetti buying looks (paint, smoke colours, skid-mark pens, paper types, stickers) and each car having its own goals that unlock its liveries.

## Modes other games use

| Mode | What it is | Seen in |
|---|---|---|
| **Time attack** | Beat the clock over a lap or a point-to-point stage; your best run drives as a ghost to beat | Hot Wheels Unleashed 2, Xenon Racer, Trackmania (medals and "author" time) |
| **Drift trial / score attack** | Score as many drift points as you can over a set route or time | Need for Speed (2015), Forza drift zones (1-3 star targets) |
| **Race** | Race other cars over laps; first over the line wins | Every racer |
| **Elimination** | Race other cars; the last one is knocked out each lap | Ridge Racer Slipstream, Xenon Racer |
| **Touge battle** | Two cars on a mountain road. The leader sets the pace, the chaser must stay close; then they swap. The gap decides it | Real touge racing, Initial D |
| **Tandem drift** | Leader and follower drift together, judged on angle, line and how close the follower stays | CarX Drift Racing 2 (100-point judging) |
| **Drift train** | Drift in a line with other cars, keeping close | Need for Speed (2015) |
| **Gymkhana** | A lot full of cones and pillars: donuts round them, slides through gates, freestyle or in a set order | Dirt 3, Need for Speed, Ken Block videos |
| **Checkpoint rush** | Reach each checkpoint before the time runs out; each gives more time | Xenon Racer, Dangerous Driving |
| **Pursuit** | Escape a police car, or be the police and catch someone | Dangerous Driving, Need for Speed |
| **Ghosts of other players** | Race the best runs of friends or the leaderboard | Trackmania, Daily Racer, Ghost Pro Racing |
| **Daily / weekly challenge** | One event on one map for everyone, with a leaderboard | Art of Rally |
| **Multiplayer** (future) | Live races or tandems with others | CarX, Torque Drift (lobbies up to 10, tournaments up to 32) |

## The maps (fixed, drawn in the game's pencil style)

Each map is a notebook page drawn once from a hand-made road layout, dressed by the same street drawing the endless run uses (with a fixed seed, so it's the same every time):

1. **Downtown block:** a city circuit round blocks of buildings: tight 90 degree corners, a long avenue. Laps.
2. **Docks:** a harbour loop between container stacks, cranes and the sea. Wide fast sweepers and one container maze.
3. **Mountain touge:** a point-to-point road up or down the pass: hairpins, the river gorge bridge, the dam. For touge battles and time attack.
4. **Highway and farms:** long fast sweepers through the fields, an overpass. Laps.
5. **Industrial yard:** an open lot between sheds, with tanks and pillars. For gymkhana.
6. **The meet car park:** the home page's own lot, for gymkhana and practice.

## Raseel's choices (2026-12-02)

- **Single player, now:**
  - **Endless run** (as now);
  - **time attack** and **drift trial** on the fixed maps;
  - **gymkhana**;
  - **pursuit**;
  - **other players' ghosts and daily or weekly challenges**.
- **Checkpoint rush goes on the endless road:** a resource that runs down as you drive (fuel or tyres), topped up by reaching the next stop (a petrol station, say), so you drift on to the next one.
- **Kept for multiplayer:** race, elimination, tandem drift; pursuit also later in multiplayer.
- **Maps:** the six below are approved, with events grouped in cups per map. They're built one at a time.
- **Next to research:** rewards: what brings a player back and pulls them on to the next map (Raseel doesn't think confetti alone does it). Written up in docs/rewards-research.md.

## Which modes fit Doodle Drift (first draft, before the choices above)

1. **Endless run** (as now).
2. **Time attack** on every map, with your ghost (a pencil-outline car) and four targets: bronze, silver, gold and the narrator's own "author" time.
3. **Drift trial** on every map: a score in one lap, with 1-3 star targets.
4. **Race** against 3-5 drawn cars, with laps. Drifting well should be the fast way round.
5. **Touge battle** on the mountain map, against one rival car (lead, then chase).
6. **Tandem drift** against a rival who leads, judged on angle, line and closeness.
7. **Gymkhana** in the yard and the meet lot: cones, pillars and gates, against the clock or for score.
8. **Elimination** and **pursuit** (the Shelby is already a police car) as later extras.
9. **Online, later:** other players' ghosts on the same maps, daily challenges with leaderboards, then live multiplayer (to-do item 8).

Events can be grouped into **cups** per map (three events each), so finishing one map opens the next.

## What it takes to build

- **Fixed maps:** the road generator today only makes an endless road going up the page. Maps need:
  - road layouts made by hand and closed into loops;
  - the street, buildings and sea drawn round them with a fixed seed.
  
  This is the biggest new piece.
- **Laps, start and finish, timing, results:** new, small.
- **Your ghost:** record your best run and replay it as a faint car. Small.
- **Rival cars (AI):** new. They follow the racing line and drift through corners. Needed for race, touge, tandem and elimination.
- **Judging** (tandem): new, and builds on the drift scoring already there.
- **Mode choice:** at the meet (where to put it is a question below).

## Suggested order (each step shown to you before the next)

1. **One map (downtown block) with time attack and your ghost.** This proves fixed maps, laps and timing with no AI yet.
2. **Drift trial** on the same map.
3. **The other maps,** one at a time.
4. **Rival cars:** race first, then touge battle and tandem.
5. **Gymkhana** in the yard and the meet lot.
6. **Cups** grouping the events per map.
7. **Later:** elimination, pursuit, online ghosts and daily challenges, then multiplayer.

## Questions for Raseel

1. **Which modes do you want?** All of the list, or only some? I'd start with time attack, drift trial, race and touge.
2. **Which maps?** The six above, or others? Should a map look like one district, or mix districts the way the endless run does?
3. **Where is a mode chosen?** For example a notice board at the meet, or road signs at the meet's exits, or a page in the notebook.
4. **Rewards:** should events give confetti and unlock the next map or cup (like Absolute Drift opening the next area)?

## Sources

- Hot Wheels Unleashed 2 modes (time attack with ghost): [Prima Games](https://primagames.com/gaming/all-race-and-game-modes-in-hot-wheels-unleashed-2-turbocharged)
- Xenon Racer modes (checkpoint attack, time attack, elimination): [Gematsu](https://gematsu.com/2019/03/xenon-racer-feature-showcase-game-modes-trailer)
- Dangerous Driving modes (pursuit, checkpoints): [Three Fields Entertainment](https://www.threefieldsentertainment.com/2019/03/27/dangerous-driving-game-modes-detailed/)
- Ridge Racer Slipstream knockout: [GameRevolution](https://www.gamerevolution.com/?p=62701)
- Elimination: [Netflix game help](https://help.netflix.com/en/node/560126879920740)
- Need for Speed (2015) events (drift trial, drift train, gymkhana, time trial): [NFS Wiki](https://nfs.fandom.com/wiki/Need_for_Speed_(2015)/Events)
- Gymkhana in games: [Giant Bomb](https://giantbomb.com/wiki/Concepts/Gymkhana)
- Touge racing (leader and chaser): [Red Bull](https://redbull.com/za-en/what-is-drifting-guide)
- Initial D battle modes: [Wikipedia](https://en.wikipedia.org/wiki/Initial_D_(video_game_series))
- CarX Drift Racing 2 tandem judging: [App Store](https://apps.apple.com/app/id1198510863)
- Torque Drift multiplayer: [Steam](https://store.steampowered.com/app/1029550/Torque_Drift)
- Art of Rally (career, daily and weekly challenges): [Wikipedia](https://Www.Wikipedia.org/wiki/Art_of_Rally)
- Trackmania medals: [ManiaExchange](https://tm.mania-exchange.com/blogs/entry/569/what-do-you-think-medal-times)
- Forza drift zones: [Forza Wiki](https://forza.fandom.com/wiki/Drift_Zone)
- Ghost racing others: [Daily Racer](https://apps.apple.com/us/app/daily-racer/id1627187644), [Ghost Pro Racing](https://hn.svelte.dev/item/45490844)
