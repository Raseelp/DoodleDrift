extends RefCounted
## The page of a harder target beaten: a red line passes over the car you drove and it stands in its special paint, yours from
## now on (the design's u_special). "use it" puts it on; either button goes on to the lap's own page. Shown by pause_note.gd.
## Switch: ON.

const ON := true  # false: a harder target beaten shows the lap's page only (the paint is won all the same)
const Lino = preload("res://scripts/ui/lino.gd")
const Pages = preload("res://scripts/ui/pages.gd")
const Looks = preload("res://scripts/looks.gd")
const DriftPoints = preload("res://scripts/drift_points.gd")
const LiveCar = preload("res://scripts/ui/live_car.gd")
const DARK := 0.6  # s it takes the ink to cover the run, the banner still standing


## The banner's page `o` (timed_map.gd _over) made this one, with `after` the page it goes on to.
static func of(o: Dictionary, car: String, after: Dictionary) -> Dictionary:
	return {"special": car, "a": o["a"], "burst": o["burst"], "line": o["line"], "tag": o["tag"], "big": o["big"], "sub": o["sub"], "after": after}


## The ink coming over the run under the banner. t: as Pages.over_line's.
static func cover(ci: CanvasItem, t: float, o: Dictionary) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, ci.get_viewport_rect().size), Color(Lino.INK, Pages.seg(t, o["a"], float(o["a"]) + DARK)))
	var still := o.duplicate()
	still["a"] = 999.0
	if t >= float(o["a"]):
		still.erase("line")
	Pages.over_line(ci, t, still)


## live: the car drawn in its special paint (null while it isn't there).
static func page(ci: CanvasItem, t: float, o: Dictionary, live: SubViewport, taps: Array, tap: Variant) -> void:
	var id: String = o["special"]
	var s := Pages.sheet(ci)
	var m: float = s["m"]
	var d: float = s["d"]
	ci.draw_rect(Rect2(-m, -float(s["top"]), s["w"], s["h"]), Lino.INK)
	var e := Lino.ss(0.0, 1.0, Pages.seg(t, 0.0, 0.4))
	Lino.cap(ci, o["tag"], Vector2(360, 66), 29, Color(Lino.PALE, Pages.seg(t, 0.2, 0.4)), 0)
	# the banner goes up to its place
	Lino.block(ci, Rect2(Vector2(52, 300).lerp(Vector2(34, 96), e), Vector2(616, 330).lerp(Vector2(652, 250), e)), Lino.GOLD, 5 if e < 1.0 else 3)
	var z0 := Lino.fit(o["big"], 150.0, 560.0)
	Lino.text(ci, o["big"], Vector2(360, lerpf(440, 276, e)), lerpf(z0, Lino.fit(o["big"], 190.0, 580.0), e), Lino.INK, 0)
	Lino.text(ci, "hard target" if e > 0.5 else o["sub"], Vector2(360, lerpf(562, 326, e)), lerpf(54, 38, e), Color(Lino.INK, absf(e - 0.5) * 2.0), 0)
	# the car on a band of paper: from 380 to 1240 of the drawing, smaller on a lower screen
	var k := clampf((860.0 - d) / 860.0, 0.45, 1.0)
	var y := 380.0 - minf(d, 0.0) * 0.5
	var keep := Pages.base
	Pages.base = Pages.base * Transform2D(0.0, Vector2(k, k), 0.0, Vector2(360.0 * (1.0 - k), y - 380.0 * k))
	Pages.back(ci)
	var side := 369.0 / k + m / k
	var up := Lino.out3(Pages.seg(t, 0.15, 0.55))
	if up > 0.06:
		var c := 713.0
		var h := 287.0 * up
		ci.draw_colored_polygon(PackedVector2Array([Vector2(360 - side, c - h + 7), Vector2(120, c - h), Vector2(300, c - h + 8), Vector2(470, c - h + 1), Vector2(620, c - h + 9), Vector2(360 + side, c - h + 2),
			Vector2(360 + side, c + h), Vector2(360 - side, c + h)]), Lino.PAPER)
	var car := Rect2(lerpf(-700.0, 20.0, Lino.out3(Pages.seg(t, 0.4, 0.9))), 470, 680, 680.0 * 399.0 / 650.0)
	var w := Lino.ss(0.0, 1.0, Pages.seg(t, 1.0, 2.0))
	var before := Lino.my_pic(id)
	var after: Texture2D = live.get_texture() if live != null else _small(id)
	if t > 0.4 and w < 1.0 and before != null:
		var ts := before.get_size()
		ci.draw_texture_rect_region(before, Rect2(car.position + Vector2(car.size.x * w, 0), Vector2(car.size.x * (1.0 - w), car.size.y)), Rect2(ts.x * w, 0, ts.x * (1.0 - w), ts.y))
	if w > 0.0:
		var ts2 := after.get_size()
		ci.draw_texture_rect_region(after, Rect2(car.position, Vector2(car.size.x * w, car.size.y)), Rect2(0, 0, ts2.x * w, ts2.y))
		if w < 1.0:
			ci.draw_rect(Rect2(20 + 680 * w - 5, 440, 10, 550), Lino.RED)
	Pages.burst(ci, t - 1.9, 3, Vector2(360, 700), 420, 330, 40, 2.2)
	if t > 2.1:
		var says := "the %s paint" % DriftPoints.PAINT[id]
		Pages.about(ci, Vector2(360, 1150), Lino.pop(t - 2.1, 0.2))
		Lino.text(ci, says, Vector2(360, 1130), Lino.fit(says, 104.0, 640.0), Lino.PAPER, 0)
		Lino.text(ci, "is yours", Vector2(360, 1210), 70, Lino.GOLD, 0)
	Pages.base = keep
	Pages.back(ci)
	if t > 3.0:
		var by := 1384.0 - d + lerpf(240.0, 0.0, Lino.out3(Pages.seg(t, 3.0, 3.4)))
		var yes := Rect2(34, by, 480, 158)
		var no := Rect2(530, by, 156, 158)
		var on := func(r: Rect2) -> bool: return tap != null and tap.holds(Pages.on_screen(r))
		Lino.button(ci, yes, "use it", {"c": Pages.PRESSED if on.call(yes) else Lino.RED, "z": 92})
		Lino.button(ci, no, "later", {"c": Lino.DIM if on.call(no) else Lino.INK, "line": Lino.PAPER, "z": 46})
		taps.append([Pages.on_screen(yes), "use it"])
		taps.append([Pages.on_screen(no), "later"])
	Pages.done(ci)


static func _small(id: String) -> Texture2D:
	return load("res://art/ui/win/paint_%s.webp" % id)
