extends RefCounted
## The five getaways of the police chase (docs/plans/E-reasons-to-play.md, drawings: phase5-getaways): how far each one's garage is, the sky it is
## driven under and what it pays; how far they have been done, out of the save; and what is drawn of them on the pages. The fifth wins the Okami.
## The drive itself is getaway.gd.

const Lino = preload("res://scripts/ui/lino.gd")
const Pages = preload("res://scripts/ui/pages.gd")
const ON := true  # false: the police chase is only the endless one, as it was
const WAYS := [
	{"km": 1.0, "sky": "sun", "pays": 1000, "says": "1.0 km, by day"},
	{"km": 1.5, "sky": "sun", "pays": 1500, "says": "1.5 km, by day"},
	{"km": 2.0, "sky": "moon", "pays": 2000, "says": "2.0 km, at night"},
	{"km": 2.5, "sky": "moon", "pays": 2500, "says": "2.5 km, at night"},
	{"km": 3.0, "sky": "storm", "pays": 3000, "says": "3.0 km, in a storm"},
]
const PRIZE := "shelby"
const OFF := Color("8a857b")  # a door still to come, on ink,
const OFF_GOLD := Color("8d6a12")  # and on gold
const CUT_OFF := Color("77727c")


## How many are done (0 .. 5).
static func done(cfg: ConfigFile) -> int:
	return clampi(int(cfg.get_value("chase", "got", 0)), 0, WAYS.size())


## The one to drive now (from 0): the first not done, and the fifth again once all are.
static func now(cfg: ConfigFile) -> int:
	return mini(done(cfg), WAYS.size() - 1)


## The furthest try at one of them, in m.
static func furthest(cfg: ConfigFile, i: int) -> int:
	return int(cfg.get_value("chase", "far_%d" % (i + 1), 0))


# ---------------------------------------------------------------- the small garage doors

## st 0: still to come, 1: the one you are at (open, light inside), 2: done (shut, with its slats). full: a done one's wall, next: the open one only as an outline in this colour.
static func door(ci: CanvasItem, at: Vector2, w: float, st: int, o := {}) -> void:
	var h := w * 0.92
	var p := PackedVector2Array([at + Vector2(0, h), at + Vector2(0, h * 0.2), at + Vector2(w * 0.5, 0), at + Vector2(w, h * 0.2), at + Vector2(w, h)])
	var b := w * 0.13
	if st == 0:
		p.append(p[0])
		ci.draw_polyline(p, o.get("dim", OFF), maxf(3.0, w * 0.07), true)
		return
	if st == 1 and o.has("next"):
		p.append(p[0])
		ci.draw_polyline(p, o["next"], maxf(4.0, w * 0.1), true)
		return
	ci.draw_colored_polygon(p, o.get("full", Lino.GOLD) if st == 2 else Lino.PAPER)
	if st == 2:
		for i in 3:
			ci.draw_rect(Rect2(at + Vector2(b, h * (0.36 + i * 0.2)), Vector2(w - 2.0 * b, h * 0.09)), o.get("slat", Lino.INK))
	else:
		ci.draw_rect(Rect2(at + Vector2(b, h * 0.34), Vector2(w - 2.0 * b, h * 0.66)), Lino.GOLD)
		ci.draw_rect(Rect2(at + Vector2(b, h * 0.34), Vector2(w - 2.0 * b, h * 0.12)), Lino.INK)


## All five in a row: `many` done, the one at `here` open (-1: none).
static func doors(ci: CanvasItem, at: Vector2, w: float, gap: float, many: int, here: int, o := {}) -> void:
	for i in WAYS.size():
		door(ci, at + Vector2(i * (w + gap), 0), w, 2 if i < many else 1 if i == here else 0, o)


# ---------------------------------------------------------------- the pages

## The strip across the picture of a run that was lost: how far you came (your car), how far the furthest try before did (the flag), and how far it is in all.
static func way(ci: CanvasItem, r: Rect2, t: float, o: Dictionary) -> void:
	if t < 0.25:
		return
	var all: float = o["all"]
	var got: float = o["got"]
	var best: float = o["best"]
	var x := r.position.x + 30.0
	var w := r.size.x - 150.0
	var y := r.position.y + 66.0
	var u := got / all * Lino.out3(Pages.seg(t, 0.35, 1.0))
	var on := t > 1.0
	var past: bool = got > best
	Lino.block(ci, r, Lino.INK, 7, {"n": 2})
	Lino.cuts(ci, x, y, w, 28, 24, 24.0 * u, Lino.GOLD, Lino.DIM)
	if best > 0.0:
		var fx := x + w * minf(1.0, best / all)
		var fc: Color = CUT_OFF if past and on else Lino.PAPER
		ci.draw_rect(Rect2(fx - 3, y - 24, 6, 62), fc)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(fx + 3, y - 24), Vector2(fx + 34, y - 14), Vector2(fx + 3, y - 4)]), fc)
	var me := Lino.my_top(o["car"])
	if me != null:
		Pages.put(ci, Vector2(x + w * u, y + 14.0), 1.0, PI * 0.5)
		var k := 92.0 / maxf(me.get_width(), me.get_height())
		ci.draw_texture_rect(me, Rect2(-me.get_size() * k * 0.5, me.get_size() * k), false)
		Pages.back(ci)
	door(ci, r.position + Vector2(r.size.x - 96.0, 42.0), 72.0, 1)
	if not on:
		return
	if past:
		Pages.put(ci, Vector2(x + 126.0, r.position.y + 146.0), Lino.pop(t - 1.0, 0.16))
		Lino.block(ci, Rect2(-128, -30, 256, 60), Lino.GOLD, 5, {"n": 2})
		Lino.text(ci, "your furthest yet", Vector2(0, 13), 34, Lino.INK, 0)
		Pages.back(ci)
	elif best > 0.0:
		Lino.text(ci, "furthest %s m" % Lino.thousands(int(best)), Vector2(x, r.position.y + 158.0), 36)
	Lino.text(ci, "%.1f km" % (all / 1000.0), Vector2(r.end.x - 24.0, r.position.y + 158.0), 36, Lino.PALE, 1)


## Got in: your car inside under the lamp, the police's light going by through the slits of the shut door, and the five doors under it.
static func hero_in(ci: CanvasItem, t: float, id: String, many: int) -> void:
	if t < 0.12:
		return
	var al := Pages.seg(t, 0.12, 0.3)
	var r := Rect2(34, 344, 652, 440)
	var inner := r.grow(-12.0)
	Lino.block(ci, r, Color(Lino.INK, al), 5, {"n": 0})
	var lx := r.position.x + r.size.x * (fposmod(t * 0.32 + 0.62, 1.5) - 0.2)
	for i in 9:
		var y := r.position.y + 26.0 + i * 34.0
		ci.draw_rect(Rect2(r.position.x + 30, y, r.size.x - 60, 30), Color(Color("33303d"), al))
		ci.draw_rect(Rect2(r.position.x + 30, y + 27, r.size.x - 60, 4), Color(Color("0e0d11"), al))
	for e: Array in [[Color("e0452c"), -90.0], [Color("4f86e0"), 70.0]]:
		for i in 10:  # (a streak of light in each slit, thin at its ends)
			var y := r.position.y + 22.0 + i * 34.0
			var c := Vector2(lx + float(e[1]), y)
			var p := PackedVector2Array([c + Vector2(-120, 0), c + Vector2(-60, -4.4), c + Vector2(60, -4.4), c + Vector2(120, 0), c + Vector2(60, 4.4), c + Vector2(-60, 4.4)])
			_inside(ci, p, inner, Color(e[0], 0.95 * al))
		var glow := PackedVector2Array()
		for i in 28:
			glow.append(Vector2(lx + float(e[1]), r.position.y + 180.0) + Vector2(cos(i * TAU / 28.0) * 110.0, sin(i * TAU / 28.0) * 160.0))
		_inside(ci, glow, inner, Color(e[0], 0.22 * al))
	ci.draw_rect(Rect2(inner.position.x, r.position.y + 332.0, inner.size.x, inner.end.y - r.position.y - 332.0), Color(Color("57525f"), al))
	_inside(ci, PackedVector2Array([Vector2(360, r.position.y - 10.0), Vector2(640, r.end.y), Vector2(80, r.end.y)]), inner, Color(Color("ffe9ad"), 0.16 * al))
	if t > 0.25:
		Pages.about(ci, Vector2(360, r.end.y - 100.0), Lino.pop(t - 0.25, 0.22))
		var pic := Lino.my_pic(id)
		if pic != null:
			var h := 430.0 * pic.get_height() / pic.get_width()
			ci.draw_texture_rect(pic, Rect2(145, r.end.y - 36.0 - h, 430, h), false)
		Pages.back(ci)
	doors(ci, Vector2(172, r.end.y + 24.0), 64, 14, many - (1 if t < 1.2 else 0), -1, {"dim": Color(OFF_GOLD, al), "full": Color(Lino.INK, al), "slat": Color(Lino.GOLD, al)})


static func _inside(ci: CanvasItem, p: PackedVector2Array, r: Rect2, col: Color) -> void:
	var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	for q: PackedVector2Array in Geometry2D.intersect_polygons(p, box):
		var box_of := Rect2(q[0], Vector2.ZERO) if q.size() >= 3 else Rect2()
		for v in q:
			box_of = box_of.expand(v)
		if minf(box_of.size.x, box_of.size.y) > 0.5:  # (a sliver at its edge has nothing to fill, and is an error)
			ci.draw_colored_polygon(q, col)


## The fifth: the police's own car is yours.
static func hero_prize(ci: CanvasItem, t: float) -> void:
	if t < 0.1:
		return
	var al := Pages.seg(t, 0.1, 0.3)
	var c := Vector2(360, 640)
	ci.draw_circle(c, 276.0, Color(Lino.PAPER, al), true, -1.0, true)
	for e: Array in [["red", -74.0, 0.78], ["blue", 74.0, 0.42]]:  # (the siren's paint, only inside the ring)
		var tex: Texture2D = load("res://art/ui/chase/%s.webp" % e[0])
		var z := 330.0 * 1.6
		var o := c + Vector2(float(e[1]) * 1.6 - z * 0.5, -z * 0.5)
		var pts := PackedVector2Array()
		for i in 64:
			pts.append(c + Vector2.from_angle(i * TAU / 64.0) * 274.0)
		for q: PackedVector2Array in Geometry2D.intersect_polygons(pts, PackedVector2Array([o, o + Vector2(z, 0), o + Vector2(z, z), o + Vector2(0, z)])):
			var uv := PackedVector2Array()
			for v in q:
				uv.append((v - o) / z)
			ci.draw_polygon(q, PackedColorArray([Color(1, 1, 1, float(e[2]) * al)]), uv, tex)
	ci.draw_arc(c, 278.0, 0.0, TAU, 72, Color(Lino.INK, al), 8.0, true)
	Pages.hero_car(ci, t, PRIZE)
