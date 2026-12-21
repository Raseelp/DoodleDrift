# Doodle Drift: to-do list

In the order to work through them. Updated 2026-12-20. The plan behind the modes is docs/modes-plan.md; what happens after a win is docs/after-a-win-plan.md.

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

6. Medals for each car, and one very hard top medal.
7. A daily road and a weekly challenge.
8. Something to do after the last map.
9. Racing other players' ghosts (needs online).

## Before release

- **Turn off "continue" in the checkpoint rush** (`WITH["continue"]` in scripts/rush.gd): it is only for Raseel to try the game out.
- **Set the real date on the "coming soon" map page**: `SOON_DATE` in scripts/ui/front.gd (empty now: the page says "more maps are on the way"). "15 January" in the drawings is only a placeholder (Raseel, 2026-12-20).
- **Turn off the test switches row** in the settings: `TESTS` in scripts/ui/front.gd. No "a new map every week": a hopeful line without a promise ("more maps are on the way"), and a date shown only once there is one.
- **Film the home page again** if cars or maps have changed since the film was made (docs/redesign-plan.md, part 7).

10. Hide the dev options (unlock everything, forget my wins and the rest) and tidy the settings.
11. Replace the Inazuma and Okami 3D models or get permission for them: their licences are non-commercial, so before any ads or sales.
12. A credits page: the car models and the sounds (sounds/CREDITS.txt).
13. A smaller app: about 151 MB now, the target is 30 to 35 MB.
14. New store pictures and text.
15. Ad rewards, last.

## Decided

- With the redesign on (`Front.ON`), a won car no longer drives into the pit: it is shown as a moment (scripts/ui/moments.gd).
- Two cars won before the pit is visited: only the last one drives in, the other is already parked (2026-12-20).
