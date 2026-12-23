# The car's looks (phase 4, built 2026-12-23)

What the player gets: a "paint" button in the garage on every car they own, and a page with three tabs: paint, wheels, smoke. A tap puts a colour on the car at once; it stays only once it is bought and used. Every car also has one special paint that only a hard target wins.

| Thing | Price | Choices |
|---|---|---|
| Plain paint | 40,000 | eight for each car, its own first |
| Wheels | 25,000 | its own, black, gold, red |
| Smoke | 15,000 | its own, grey, red, blue |
| Special paint | never sold | the car that beats any map's hard target wins its own |

A colour the car already has is left out for that car. Looks are kept for each car, not shared.

## Where it is

| File | What |
|---|---|
| `scripts/looks.gd` | The lists, the prices, what is yours, what is on, and `dress()`, which puts a look on a 3D car. `ON = false` takes it all out. |
| `cars/skins.gdshaderinc` | The nine special paints. |
| `scripts/car_bake.gd` | Draws the pictures of the driven car on the phone: the 64 turns for the road, the one from the side, the small one from above. Made again each time the app starts; nothing is saved to the phone and the app is no bigger. |
| `scripts/ui/live_car.gd` | The live 3D car in the garage, on the paint page and on the page of a won paint. |
| `scripts/ui/paint_page.gd` | The paint page. |
| `scripts/ui/special_page.gd` | The page of a hard target beaten, then the lap's own page. `ON = false` leaves it out; the paint is won all the same. |

Save: `[looks] paint_<car>`, `wheels_<car>`, `smoke_<car>` (what is bought), `on_paint_<car>` and so on (what is on), `[skins] won_<car>`, `[points] left` (the money). "Forget my wins" clears the looks too.

## Good to know

- A car with nothing on it is drawn as before, from the pictures in the game.
- The road pictures use the shader's own light. The side picture and the garage use the light each car was filmed with (`LIT_FROM`) and the garage's filmic tone. Measured against the shipped pictures: 0 to 0.71% of a sheet's pixels visibly differ.
- `looks.gd shader()` builds on `cars/ink_car.gdshader` by finding lines in it. If those lines change it says so in the log and the cars stay plain.
- `Image.get_region()` leaves the small copies (mipmaps) empty: make them again after it, or the picture is gone when drawn small.
- Only the driven car's own trail is coloured. Rivals of the same model keep their own look. Tyre marks on the road keep their colour. Raseel agreed to both on 2026-12-23.
- After every map is open, the bar at the end of a run shows the cheapest thing not yet bought for the car driven, and its button opens the paint page there.

## Second bug pass, 2026-12-23

All of phases 3 and 4 and the speed work on the winter village and the parking lot read again. Fixed:

- Okami's black wheels were for sale at 25,000, almost the colour of its own (`WHEELS`: left out for it now).
- After "use it" on the page of a won paint, the next page could show the car in its old paint until its new pictures were made (0.99 s on the PC, the car comes in at 0.5 s). The 3D car's picture stands in (`car_bake.gd soon`, made by its `stand_in`, asked for in `pause_note.gd _special_done`).
- A garage left before its 3D car had loaded kept that model in memory (`live_car.gd asked` is shared now, so the next one takes it over).
