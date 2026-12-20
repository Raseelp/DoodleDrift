# Checkpoint rush, round 3 (2026-12-20, Raseel's 15 points after driving round 2)

| # | Asked | What it was | What is done, where, how to change it |
|---|---|---|---|
| 1 | The hit sound repeats | Every new touch made a bang, and two cars leaning on each other touch and part many times a second | One bang a lean, in every mode: again only after 1.5 s apart or if clearly harder (a full hit always, at least 0.6 s apart). drift.gd `fresh_knock`, `KNOCK_REST` |
| 2 | Uneven movement | Four causes: (a) the engine's own "delta smoothing" handed out double steps; (b) at a page edge or a hit the drawing used the camera's old place for one frame: the world stood still and then jumped; (c) a random camera shake; (d) a push out of a wall moved the whole view at once | project.godot `delta_smoothing=false`; drift.gd `force_update_scroll`, one soft bob, `_ease_eye`. On all maps |
| 3 | The station by the sea | It had a small sea of its own laid over the real one | A wharf that stands in the one sea, and a quay wall round where the port begins and ends. rush_sites.gd `_docks`, street.gd `_sea`, `_last_quay` |
| 4 | Time goes on in a pause | The light faded to day while the game was held | The hour and its light are held. night.gd |
| 5 | Wide roads straight | Their bends were very wide ones, and there was a 260 m bridge | Long bends of 1.5 to 2.4 rad, wide hairpins, no big bridge and no dam here. rush_road.gd, the shapes and how often each comes |
| 6 | No police car | It was in the draw | Kept out, for the pursuit. rush_rival.gd `POLICE` |
| 7 | Rivals harder, always with you | They had their own car's power | They get YOUR car's numbers and a little more, keep up when behind and wait a little when far ahead. rush_rival.gd `BETTER`, `SPUR`, `EASE` |
| 8 | Rivals drift properly | They braked and were drawn at an angle | One long slide a bend, begun before it, with a swing the other way into tight ones. rush_driver.gd `_drifts` |
| 9 | The car vanished after the duel | It faded out at the next station | It drives off, and is taken away only when it can't be seen. rush_rival.gd `_drive`, `_in_view` |
| 10 | Petrol too easy | A clean drive left about a fifth over | A clean drive with the cans now mostly arrives with 0 to 7 %, at best 18 %. rush.gd `USES` |
| 11 | What the distance is | Along the road | Kept: racing games count along the track; straight-line is for a point on an open map |
| 12 | The can's sound | It was the coin's | A real can with petrol in it (freesound, CC0). sounds/rush/can_1, can_2 |
| 13 | Where can't I go? | Only some pages had red edges | Red along both edges of every road; over it ends the run. Switch `red_lines` in rush.gd |
| 14 | Continue | - | On the page at the end, after a crash or an empty tank. Switch `continue` in rush.gd. **Off before release.** No best is saved once it was used |
| 15 | A fuller open road | - | On the to-do list, to plan first |

Found on the way and fixed: a blind piece of road after nearly every station (it could run over the sea); an error when a small field was split.
Found in other modes and fixed with it: point 1 and 2 there too.

## The review and the bug pass (2026-12-20)
A fresh reviewer found seven small ones, all fixed: steering dead after Continue, a tyre line drawn across to where it went on, hard hits that stayed silent, the quay wall asking the road too late, a rival put back in view, the end page not fading, and the game left just after Continue.
The bug pass after it, over everything that isn't committed:
- The road went on getting wet or drying in a pause (and the fireflies flew on): held now. night.gd `_process`.
- Ground still being laid out when a run was left never went from the memory (about 0.03 MB a run, in the free run too). street.gd `_exit_tree`.
- Two explanations in the code stood over the wrong function. drift.gd, street_kit.gd.

## Measured
- Frames in which the view moved unevenly by more than 3 px, in a minute's drive: 100 to 250 before (up to 45 px), none after (worst 2.3 px).
- Four drives of 4 minutes: cars that popped in or vanished: none.
