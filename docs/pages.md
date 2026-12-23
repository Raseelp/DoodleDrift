# Pages and buttons (phase 2, built 2026-12-22)

The drawings are Raseel's approved ones: `FINAL-SPEC-after-the-user-test.md` in the side-session notes (parts 1 to 9). This says where each thing is in the code.

- **Every button is a tap** (`scripts/ui/tap.gd`): down and up on the same button, no holds. Only steering is held.
- **Win and lost pages** (`scripts/ui/pages.gd`): `banner` grows into `win`; `lost` keeps the stopped game grey in a frame. Who fills them: `timed_map.gd` (`_duel_page`, `_hit_page`, out of time), `race.gd` (`_win_page`, `_lost_page`), `rush_note.gd`. `pause_note.gd` shows them and goes where their buttons lead.
- **A lap that reaches the target always ends on its page.** A lap that doesn't goes on into the next one.
- **Red button when nothing new was won** (`Pages.next_thing`): this map's duel, its elimination, the next open map, "hard targets", then "again".
- **Points open a map** (`Pages.run_bar`): on the end page the bar fills, its row turns gold and grows into the map's page (`row_opens`). On a page that already gives a prize, the map's page comes after a tap on a button. After leaving through the pause it comes in the menu (`moments.gd`). Shown once; `[news] open` in the save keeps it until then.
- **The last map won** has its own page (`Pages.hero_all`) in place of "everything unlocked".
- **The hard target** can be beaten now and the win is kept (`[skins] won_<car>`); the paints themselves are in docs/looks.md.
- **The bar for the next paint** once every map is open came with phase 4 (docs/looks.md).
- **Weather signs** on rows and start cards show what phase 3 brings; every race is still by day and dry.
- **The steering hint** shows in the drift trial, just drive and the rush, not in a duel or an elimination.
- On a lower screen only the picture gives way; on a wide one the lower part stays 720 wide in the middle.

## Performance check, 2026-12-22 (against a5e43f1, on the PC)

Things drawn a frame, before the fixes / after / the pages before this phase:

| | before | after | a5e43f1 |
|---|---|---|---|
| Elimination won, banner over the road | 590 | 252 | 340 |
| Its page, standing still | 403 | 36 | 220 |
| Drift trial page | not measured | 38 | 197 |

- **Paper bits, rays and bars go to the screen in one drawing each** (`Pages.burst`, `_bits`, `_rays`, `Lino.cuts`): every bit was two drawings, every ray and every cut one. The pictures are the same (77 compared, no pixel off by more than 2 of 255).
- **While a win page is up the whole map is hidden** (`pause_note.gd`, `g.visible`), not only `world`: street, props and towers stand beside `world` and were still drawn under the page.
- **The trial's end pictures are read under the loading cover** (`timed_map.gd` `_page_pics`), not at the line: about 6 to 19 ms for the duel's street on the PC.
- Driving is no heavier than before in the drift trial, the elimination and the rush. The map page is not redrawn while nothing on it moves.
- The steering hint costs about 80 drawings and 0.6 ms a frame until the first touch, once ever. Left as it is.
- Not measured: anything on a phone, the winter village, the parking lot, a wide screen.
