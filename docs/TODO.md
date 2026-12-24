# Doodle Drift: to-do list

In the order to work through them. Updated 2026-12-22. The plan behind the modes is docs/modes-plan.md; what happens after a win is docs/after-a-win-plan.md.

## The order agreed on 2026-12-22

The refined list with all phases is Raseel's `Doodle Drift TODO list.md` on the desktop. Phases 0 and 1 are built (docs/scoring.md): new scoring, one target for each map instead of medals, the points total, maps opening by points, just drive, records kept through the pause, tablets. Phase 2 (pages and buttons) is built (docs/pages.md), on the branch `phase-2-pages`. Phase 3 (races and weather) is built (docs/weather.md), on the branch `phase-3-weather`; not yet measured on a phone. Phase 4 (the car's looks) is built on the same branch (docs/looks.md); not yet measured on a phone either. Phase 5 (open road and checkpoint rush) is planned in docs/phase-5-plan.md; its part 1, the police chase, is built on the branch `phase-5-open-road` (2026-12-23; not yet committed, not yet on a phone). Its five getaways, the last of which wins the Okami, are built too (2026-12-24, docs/plans/E-reasons-to-play.md; not committed, not on a phone). Part 2, the rush, comes next.

## Queue from Raseel (2026-12-21, in this order; ticked when built)

- [x] **Checkpoint rush picture:** its own map picture on the arcade page (from the real rush road, with a station; towers and a bridge if one comes up), small pumps beside the stations by the road. The arcade pictures swipe like the maps, with the open road's kit beside them.
- [x] **Loading after "drive":** fills with the real drawing to 90%, creeps slowly while it waits, the rest fast once ready, never 100% early; a percentage under the three dots (map_load.gd).
- [x] **Elimination bugs** (check each first, tell Raseel what it was): the "out" moment came too early and played twice; your own car is hard to see in the top row when you are last (on red); a cross over your car in 4th of 5. (Done: a rival now counts as over the line only when it really is, race.gd `_round_for`; you sit on a paper box when last. The cross: no code draws one on your car outside "out"; needs a screenshot.)
- [x] **E4, the "rival is out" card:** the same animation at 0.46 scale, at the bottom of the screen (about 294 x 198 near 213, 1342), above the touch controls, inside the safe area; the page shake about 0.6 of today's.
- [x] **Showroom lamp L4:** three stage lamps on a rail (front.gd `_stage_lamps`).
- [x] **Time gaps in words:** no bare + or -; "behind 2nd" / "ahead of 2nd" with "1.4 s" in its own block in the race; the pause, the race end, time attack while driving ("behind your best" / "ahead of your best"), its result ("0.42 s faster").
- [x] **G1 side arrows and the arcade descriptions** with their two still drawings (front.gd `SIDE_ARROWS`, `_desc_pic`).

## Now

1. **Play the latest build on the phone:** "forget my wins" in the settings, then time attack, duel, elimination and the next map. Listen to the burnout beside the duel.
2. **Push to GitHub,** when Raseel says so.

## Next

3. **Round two (plan first):** new versions of the four maps, where the last four cars are won: Hagane, Hayate, Nishiki and Okami. Until then the winter village's elimination opens nothing.
4. **The open road:** checkpoint rush is built (branch `checkpoint-rush`, docs/checkpoint-rush-plan.md), round two of it too (docs/checkpoint-rush-round2-plan.md), to be tried on the phone. Next for it: part 2, a fuller open road (plan first). Later: the police pursuit as an event in it. Then Escape, where Okami the cop chases you.
   - **Remind Raseel: part 2 of it, a fuller open road (plan first).** More and livelier things beside the road, in the town too, also from the other maps; new kinds of hills. Keep the pencil look and the style. Round 3 (his 15 points) is done: docs/checkpoint-rush-round3.md.
5. **HUD and menu redesign:** the "vs your X" text overlaps, and winning a car should feel bigger.
   - Designed and studied (2026-12-20), not built. The plan: docs/redesign-plan.md. It starts when Raseel says so.
   - **Right after it: the police chase** (Raseel, 2026-12-20). The new menu shows it as coming soon. Plan first.

## Later

6. (Replaced: one target and one hard target for each map, docs/scoring.md.)
7. A daily road and a weekly challenge.
8. Something to do after the last map.
9. Racing other players' ghosts (needs online).
9a. **Fire hydrants** (Raseel, 2026-12-21; plan first). A new roadside thing on every map, each map with its own subtle version that still reads as a fire hydrant (for example snow on it in the winter village). Hit one and it breaks off and water shoots up, like in GTA games: the water moves in a realistic way but is drawn in the hand-drawn look. When the car drives over the jet, the jet disappears for about a second, as if the water is going under the car. The water then spreads into a puddle on the ground, very realistically, and stays until the end of the run. A car that drifts through the puddle has no grip for about 3 seconds, then the grip comes back smoothly and realistically. A crash that happens before the car reaches the puddle is not affected by it.
9b. **Breaking car on a game-over crash** (Raseel, 2026-12-21; plan first). Only the crash that ends the run, not bumps or knocks between cars. The car comes apart realistically, more the harder the hit: the bumper bends up, the doors burst open from the pressure, and parts break off and fly. Shown in slow motion. (Keep apart from the old spinning crash physics, which never come back: this is the car breaking, not the car spinning away.)

## Before release

- **Turn off "continue" in the checkpoint rush** (`WITH["continue"]` in scripts/rush.gd): it is only for Raseel to try the game out.
- **Set the real date on the "coming soon" map page**: `SOON_DATE` in scripts/ui/front.gd (empty now: the page says "more maps are on the way"). "15 January" in the drawings is only a placeholder (Raseel, 2026-12-20).
- **Turn off the test switches row** in the settings: `TESTS` in scripts/ui/front.gd. No "a new map every week": a hopeful line without a promise ("more maps are on the way"), and a date shown only once there is one.
- **Film the home page again** if cars or maps have changed since the film was made (docs/redesign-plan.md, part 7).

10. Hide the dev options (unlock everything, forget my wins and the rest) and tidy the settings.
11. The cars in the credits: all nine models are built by our own tools/make_car.gd (checked 2026-12-22: rebuilt, same points and size as those in the game), so the outside names are out of scripts/ui/credits.gd (Raseel, 2026-12-22: "yes its ours").
12. A credits page: the sounds and music (sounds/CREDITS.txt, music/CREDITS.txt). The cars are our own.
13. A smaller app: about 151 MB now, the target is 30 to 35 MB.
14. New store pictures and text.

## Decided

- With the redesign on (`Front.ON`), a won car no longer drives into the pit: it is shown as a moment (scripts/ui/moments.gd).
- Two cars won before the pit is visited: only the last one drives in, the other is already parked (2026-12-20).
