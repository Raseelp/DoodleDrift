class_name RaceFx
## The big moments while driving, from the design (all in the design's 720-wide numbers, from the top of the screen):
## - past your best in the free run (moments.js MO.best): the total bursts into paper chips and a gold "new best" lands;
## - a rival is out in an elimination (v2b.js V.MO.gone): its card comes in shaking, a knife cuts it in two, "out" is
##   stamped on it and the halves fall off the screen;
## - a duel or a race of six begins in checkpoint rush (V.MO.rduel, V.MO.rsix): red paint is thrown over the road in three
##   splashes and one wide brush, the car and the names slam down, and the paint is pulled off to the left at the end.
## ON false: the simple versions as before (drift.gd, race.gd, rush_gauge.gd).

const ON := true
const PAINT := Color("b3200c")
const CUT := 0.9  # s the rival's card shakes before the knife (design: from 0.45 to 1.7)
const GONE_LEN := CUT + 4.3
const LAST_AT := 2.1  # s after the knife "now the X is last" comes, in race.gd's place under the row (race.gd _draw_place)
const THROWN_END := {"duel": 3.7, "six": 3.9}


static func seg(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)


static func out(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)


static func inn(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * u


static func back_ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(u - 1.0, 3.0) + c * pow(u - 1.0, 2.0)


## Drawn popping in at `start` about c (the design's at()): returns the scale, 0 before.
static func pop_at(t: float, start: float, d := 0.25) -> float:
	return 0.0 if t < start else Lino.pop(t - start, d)


static func _scaled(n: CanvasItem, c: Vector2, k: float) -> void:
	n.draw_set_transform(c * (1.0 - k), 0.0, Vector2(k, k))


# ---------------------------------------------------------------- past your best

## a: s since the total went past your best. tr: the total's block. Drawn under the total (the chips) and over it (the tag)
## by the two calls.
static func best_chips(n: CanvasItem, a: float, tr: Rect2) -> void:
	if a < 0.0 or a > 1.12:
		return
	var u := out(seg(a, -0.03, 0.82))
	Lino.chips(n, 9, tr.get_center(), 200.0 + 330.0 * u, 150.0 + 240.0 * u, 26, 1.0, 1.0 - seg(a, 0.85, 1.12))


static func best_tag(n: CanvasItem, a: float, top: float) -> void:
	if a < 0.07 or a > 1.62:
		return
	var k := pop_at(a, 0.07)
	var c := Vector2(360, top + 218)
	_scaled(n, c, k)
	Lino.block(n, Rect2(180, top + 166, 360, 104), Lino.GOLD, 4)
	Lino.text(n, "new best", Vector2(360, top + 242), 76, Lino.INK, 0)
	n.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- a rival is out

const SMALL_OUT := true  # E4: the card small at the foot of the screen, not over the road ahead (false: the big card in the middle)
const SMALL_K := 0.46
const SHAKE_K := 0.6  # the page's shake, of the big card's
static var _base := Transform2D.IDENTITY

## a: s since the rival went out. id, title: its car; next: the one now last ("" when you are); lx: the left of race.gd's blocks
## beside the place. shake: set on the camera.
static func gone(n: CanvasItem, a: float, top: float, view: Vector2, id: String, title: String, next: String, lx := 214.0) -> Vector2:
	if a < 0.0 or a > GONE_LEN:
		return Vector2.ZERO
	var Y := top + 330.0
	var A := a - CUT
	var sh := 0.0
	if SMALL_OUT:  # (E4: the card and its split at 0.46, at the foot of the screen behind your car, inside the safe area)
		var cy := minf(1441.0, view.y - Lino.safe_bottom(n) - 24.0 - 99.0)
		_base = Transform2D(0.0, Vector2(360.0, cy)) * Transform2D(0.0, Vector2(SMALL_K, SMALL_K), 0.0, Vector2.ZERO) * Transform2D(0.0, -Vector2(360.0, Y + 215.0))
	else:
		_base = Transform2D.IDENTITY
	n.draw_set_transform_matrix(_base)
	if A >= 0.0 and A < 0.35:
		sh = sin(A * 90.0) * 13.0 * (1.0 - A / 0.35)
	if A < 0.0:
		var x := lerpf(780.0, 0.0, out(seg(a, 0.0, 0.3))) + sin(a * 70.0) * (1.0 + 5.0 * seg(a, 0.3, CUT))
		_card(n, Vector2(x, 0), Y, id, title, false, PackedVector2Array())
		n.draw_set_transform(Vector2.ZERO)
		return Vector2.ZERO
	if A < 0.07 and not SMALL_OUT:
		n.draw_set_transform(Vector2.ZERO)
		n.draw_rect(Rect2(Vector2.ZERO, view), Color(Lino.PAPER, 0.6))
		n.draw_set_transform_matrix(_base)
	if A < 2.5:
		var top_half := PackedVector2Array([Vector2(-40, Y - 60), Vector2(760, Y - 60), Vector2(760, Y + 107), Vector2(-40, Y + 343)])
		var bot_half := PackedVector2Array([Vector2(-40, Y + 343), Vector2(760, Y + 107), Vector2(760, Y + 520), Vector2(-40, Y + 520)])
		var f := inn(seg(A, 0.5, 1.5))
		var o := 16.0 * out(A * 6.0)
		var piv := Vector2(360, Y + 215)
		for half in 2:
			var off := Vector2(sh - o - 60.0 * f, -o + 1400.0 * f * f) if half == 0 else Vector2(sh + o + 80.0 * f, o + 1500.0 * f)
			var rot := deg_to_rad(-3.0 * out(A * 3.0) - 16.0 * f if half == 0 else 3.0 * out(A * 3.0) + 22.0 * f)
			var tf := Transform2D(0.0, off) * Transform2D(0.0, piv) * Transform2D(rot, Vector2.ZERO) * Transform2D(0.0, -piv)
			n.draw_set_transform_matrix(_base * tf)
			_card(n, Vector2.ZERO, Y, id, title, A > 0.22, top_half if half == 0 else bot_half)
			n.draw_set_transform_matrix(_base)
		if A < 0.07 and SMALL_OUT:  # (the small card: the flash over the card only, not the whole screen; over it, or the card hides it)
			n.draw_rect(Rect2(30, Y - 10, 660, 450), Color(Lino.PAPER, 0.6))
		if A < 0.45:  # the knife's cut, and bits of paper flying from it
			var e := 1.0 - seg(A, 0.12, 0.45)
			n.draw_colored_polygon(PackedVector2Array([Vector2(-20, Y + 344), Vector2(740, Y + 104), Vector2(740, Y + 104 + 34 * e), Vector2(-20, Y + 344 + 10 * e)]), Lino.PAPER)
			n.draw_colored_polygon(PackedVector2Array([Vector2(-20, Y + 350), Vector2(740, Y + 114), Vector2(740, Y + 114 + 12 * e), Vector2(-20, Y + 350 + 4 * e)]), Lino.RED)
			var r := Lino.Rnd.new(3)
			var d := 200.0 * seg(A, 0.0, 0.45)
			for i in 16:
				var x := r.f() * 720.0
				var yy := Y + 337.0 - x * 0.333
				var p := Vector2(x + (r.f() - 0.5) * d, yy + (r.f() - 0.6) * d * 1.6)
				var tf2 := Transform2D(deg_to_rad(r.f() * 300.0), p)
				n.draw_colored_polygon(tf2 * PackedVector2Array([Vector2(-14, -3), Vector2(8, -7), Vector2(14, 2), Vector2(-8, 6)]), Lino.RED if i % 2 else Lino.PAPER)
		if A > 0.3:  # "out", stamped
			var c := Vector2(360, Y + 195)
			var k := pop_at(A, 0.3)
			var dx := -900.0 * inn(seg(A, 1.7, 2.0)) / (SMALL_K if SMALL_OUT else 1.0)  # (all the way off the screen, small too)
			n.draw_set_transform_matrix(_base * Transform2D(0.0, Vector2(k, k), 0.0, c * (1.0 - k) + Vector2(dx, 0)))
			Lino.block(n, Rect2(150, Y + 70, 420, 250), Lino.RED, 5, {"line": Lino.PAPER, "lw": 5.0})
			Lino.text(n, "out", Vector2(360, Y + 266), 230, Lino.PAPER, 0)
			n.draw_set_transform_matrix(_base)
	n.draw_set_transform(Vector2.ZERO)
	if A >= LAST_AT and A < 4.3:  # who is last now
		var s := "now the %s is last" % next if next != "" else "now you are last"
		var c := Vector2(lx + 163, top + 208)
		_scaled(n, c, pop_at(A, LAST_AT))
		Lino.block(n, Rect2(lx, top + 170, 326, 76), Lino.RED, 5, {"n": 3})
		Lino.text(n, s, Vector2(lx + 163, top + 221), Lino.fit(s, 44, 294), Lino.PAPER, 0)
		n.draw_set_transform(Vector2.ZERO)
	return Vector2(sh, sh * 0.6) * (SHAKE_K if SMALL_OUT else 1.0)


## The rival's card; clip: only the part inside it (one half after the cut), or all of it when empty.
static func _card(n: CanvasItem, at: Vector2, Y: float, id: String, title: String, grey: bool, clip: PackedVector2Array) -> void:
	var r := Rect2(at + Vector2(40, Y), Vector2(640, 430))
	var col := Color("3a3840") if grey else Lino.INK
	var shape := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	if clip.is_empty():
		Lino.block(n, r, col, 6, {"line": Lino.RED, "lw": 8.0})
	else:
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(shape, clip):
			n.draw_colored_polygon(piece, col)
			if not grey:
				var cl := piece.duplicate()
				cl.append(piece[0])
				n.draw_polyline(cl, Lino.RED, 8.0, true)
	var pic := Lino.car_pic(id, "pale" if grey else "")
	if pic != null:
		var pr := Rect2(at + Vector2(84, Y + 30), Vector2(552, 552.0 * pic.get_height() / pic.get_width()))
		if clip.is_empty():
			n.draw_texture_rect(pic, pr, false)
		else:
			var box := PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y)])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(box, clip):
				var uv := PackedVector2Array()
				for q in piece:
					uv.append((q - pr.position) / pr.size)
				n.draw_polygon(piece, PackedColorArray([Color.WHITE]), uv, pic)
	var below := clip.is_empty() or Geometry2D.is_point_in_polygon(Vector2(at.x + 100, Y + 380), clip)
	var above := clip.is_empty() or Geometry2D.is_point_in_polygon(Vector2(at.x + 620, Y + 60), clip)
	if below:
		Lino.text(n, title, at + Vector2(72, Y + 404), Lino.fit(title, 86, 560), Color("a7a2ad") if grey else Lino.PAPER)
	if above and not grey:
		Lino.text(n, "last", at + Vector2(648, Y + 80), 62, Lino.SOFT_RED, 1)


## Where the out car's small picture is, falling out of the row (u 0-1 from where it stood).
static func falling(n: CanvasItem, A: float, from: Vector2, pic: Texture2D) -> void:
	var u := seg(A, 0.1, 0.9)
	if u >= 1.0 or pic == null:
		return
	var p := from + Vector2(60.0 * u, 1500.0 * inn(u))
	n.draw_set_transform(p + Vector2(24, 24), deg_to_rad(240.0 * u))
	n.draw_texture_rect(pic, Rect2(-24, -24, 48, 48), false)
	n.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- a race begins in checkpoint rush

## t: s since the race began (the station reached). Returns [zoom, shake] for the camera. Drawn under the gauge.
static func thrown(n: CanvasItem, t: float, top: float, view: Vector2, kind: String, rival: String, rival_title: String,
		cars: Array, prizes: Array) -> Array:
	var end: float = THROWN_END.get(kind, 3.7)
	if t < 0.0 or t > end + 0.6:
		return [1.0, Vector2.ZERO]
	var z := 1.0 + 0.09 * out(seg(t, 0.5, 0.9)) * (1.0 - seg(t, end, end + 0.5))
	var sh := sin(t * 80.0) * 10.0 * maxf(0.0, 1.5 - t) if t > 0.5 and t < 1.5 else 0.0
	var k := seg(t, 0.2, 0.8) * (1.0 - seg(t, end + 0.1, end + 0.6))
	if k > 0.0:
		_rush_lines(n, t, k, Vector2(view.x * 0.5, top + 840.0))
	var o := inn(seg(t, end, end + 0.4))
	if t > 0.45 and o < 1.0:
		n.draw_set_transform(Vector2(-1000.0 * o, top))
		_splat(n, Vector2(150, 300), 150, 3, out(seg(t, 0.45, 0.6)))
		_splat(n, Vector2(590, 420), 130, 8, out(seg(t, 0.55, 0.7)))
		_splat(n, Vector2(400, 250), 170, 5, out(seg(t, 0.62, 0.78)))
		_brush(n, 200, 330, out(seg(t, 0.72, 1.05)), 4, t - 0.9)
		if kind == "duel":
			_vs(n, t, rival, rival_title, prizes, -1000.0 * o, top)
		else:
			_six(n, t, cars, prizes, -1000.0 * o, top)
		n.draw_set_transform(Vector2.ZERO)
	return [z, Vector2(sh, sh * 0.5)]


static func _vs(n: CanvasItem, t: float, rival: String, title: String, prizes: Array, dx: float, top: float) -> void:
	var o := Vector2(dx, top)
	if t > 1.05:
		var pic := Lino.car_pic(rival)
		if pic != null:
			var x := lerpf(520.0, 0.0, back_ease(seg(t, 1.05, 1.5)))
			n.draw_texture_rect(pic, Rect2(326 + x, 212, 392, 392.0 * pic.get_height() / pic.get_width()), false)
	_pop_text(n, t, 1.15, o, Vector2(130, 270), func(): Lino.text(n, "duel", Vector2(36, 302), 86, Color("ffb9a8")))
	_pop_text(n, t, 1.35, o, Vector2(190, 370), func(): Lino.text(n, title, Vector2(34, 424), Lino.fit(title, 140, 310), Lino.PAPER))
	var win := "+%d%%" % int(prizes[0]) if not prizes.is_empty() else ""
	_pop_text(n, t, 1.75, o, Vector2(150, 480), func():
		Lino.block(n, Rect2(34, 446, 236, 72), Lino.INK, 4, {"n": 2})
		Lino.icon(n, "pump", Vector2(70, 483), 1.2, Lino.PAPER)
		Lino.text(n, win, Vector2(100, 501), 52, Lino.PAPER))


static func _six(n: CanvasItem, t: float, cars: Array, prizes: Array, dx: float, top: float) -> void:
	var o := Vector2(dx, top)
	var words := ["", "one", "two", "three", "four", "five", "six", "seven"]
	var say := "%s cars" % words[mini(cars.size(), 7)]
	_pop_text(n, t, 1.1, o, Vector2(240, 270), func(): Lino.text(n, say, Vector2(34, 306), 118, Lino.PAPER))
	for i in cars.size():
		var a := 1.2 + i * 0.09
		if t < a:
			continue
		var pic := Lino.top_pic(cars[i])
		if pic != null:
			n.draw_texture_rect(pic, Rect2(24 + i * 112 + lerpf(500.0, 0.0, out(seg(t, a, a + 0.4))), 318, 112, 112), false)
	var rows := [["1st", "+%d%%" % int(prizes[0]) if prizes.size() > 0 else ""], ["2nd, 3rd", "+%d%%" % int(prizes[1]) if prizes.size() > 1 else ""]]
	_pop_text(n, t, 1.95, o, Vector2(360, 480), func():
		for i in 2:
			var ink := i == 1
			Lino.block(n, Rect2(34 + i * 330, 446, 322, 70), Lino.INK if ink else Lino.GOLD, 4 + i, {"n": 2})
			Lino.text(n, rows[i][0], Vector2(52 + i * 330, 496), 44, Lino.PAPER if ink else Lino.INK)
			Lino.text(n, rows[i][1], Vector2(340 + i * 330, 496), 44, Lino.PAPER if ink else Lino.INK, 1))


static func _pop_text(n: CanvasItem, t: float, start: float, o: Vector2, c: Vector2, body: Callable) -> void:
	var k := pop_at(t, start, 0.22)
	if k <= 0.0:
		return
	n.draw_set_transform(o + c * (1.0 - k), 0.0, Vector2(k, k))
	body.call()
	n.draw_set_transform(o)


## Speed lines running out from the middle of the screen.
static func _rush_lines(n: CanvasItem, t: float, k: float, c: Vector2) -> void:
	for i in 54:
		var r := Lino.Rnd.new(i * 7 + int(floorf(t * 16.0)) * 13)
		var a := r.f() * TAU
		var d := 430.0 + r.f() * 330.0
		var l := (130.0 + r.f() * 420.0) * k
		if l < 1.0:  # (too thin to be seen, and too thin to be drawn: "triangulation failed")
			continue
		var ca := cos(a)
		var sa := sin(a)
		var w := 3.0 + r.f() * 8.0 * k
		var col := Lino.SOFT_RED if i % 6 == 0 else Lino.PAPER
		n.draw_colored_polygon(PackedVector2Array([c + Vector2(ca * d, sa * d * 1.35), c + Vector2(ca * (d + l) - sa * w, sa * (d + l) * 1.35 + ca * w),
			c + Vector2(ca * (d + l) + sa * w, sa * (d + l) * 1.35 - ca * w)]), Color(col, 0.5 + 0.4 * r.f()))


## A splash of paint: a round blob with a few longer tongues, and drops around it.
static func _splat(n: CanvasItem, c: Vector2, rad: float, s: int, u: float) -> void:
	if u <= 0.0:
		return
	var q := Lino.Rnd.new(s)
	var p := PackedVector2Array()
	var N := 34
	for i in N:
		var a := float(i) / N * TAU
		var d := 1.1 + q.f() * 0.6 if q.f() < 0.3 else 0.74 + q.f() * 0.26
		p.append(c + Vector2(cos(a) * rad * d * u, sin(a) * rad * d * u * 0.8))
	var smooth := PackedVector2Array()  # (through the middles of its sides, bending at its points: soft like paint)
	for i in N:
		var m0 := (p[i] + p[(i + 1) % N]) * 0.5
		var k1 := p[(i + 1) % N]
		var m1 := (p[(i + 1) % N] + p[(i + 2) % N]) * 0.5
		for j in 4:
			var v := j / 4.0
			smooth.append(m0.lerp(k1, v).lerp(k1.lerp(m1, v), v))
	if not Geometry2D.triangulate_polygon(smooth).is_empty():
		n.draw_colored_polygon(smooth, PAINT)
	for i in 14:
		var a := q.f() * TAU
		var d := rad * (1.2 + q.f() * 1.1) * u
		var e := c + Vector2(cos(a) * d, sin(a) * d * 0.8)
		var rx := 4.0 + q.f() * 15.0
		var ry := 3.0 + q.f() * 9.0
		var dot := PackedVector2Array()
		for j in 12:
			dot.append(e + Vector2(cos(j / 12.0 * TAU) * rx, sin(j / 12.0 * TAU) * ry).rotated(a))
		n.draw_colored_polygon(dot, PAINT)


## One wide pull of a loaded brush, bristles at its end, the paint running down after it.
static func _brush(n: CanvasItem, y: float, h: float, u: float, s: int, t: float) -> void:
	if u <= 0.0:
		return
	var r := Lino.Rnd.new(s)
	var e := lerpf(-120.0, 820.0, u)
	var p := PackedVector2Array()
	for i in 25:
		p.append(Vector2(-20.0 + (e + 20.0) * i / 24.0, y + (r.f() - 0.5) * 16.0 + sin(i * 0.8) * 7.0))
	for i in 27:
		p.append(Vector2(e + (r.f() * 120.0 if i % 2 else -r.f() * 50.0), y + h * i / 26.0))
	for i in range(24, -1, -1):
		p.append(Vector2(-20.0 + (e + 20.0) * i / 24.0, y + h + (r.f() - 0.5) * 16.0 + sin(i * 0.7) * 8.0))
	if not Geometry2D.triangulate_polygon(p).is_empty():
		n.draw_colored_polygon(p, PAINT)
	for i in 13:  # drips
		var x := r.f() * 700.0 + 10.0
		var w := 7.0 + r.f() * 13.0
		var l := (40.0 + r.f() * 150.0) * out(seg(t, 0.15 + i * 0.05, 2.6))
		if x < e - 30.0 and l > 1.0:
			n.draw_rect(Rect2(x - w, y + h - 14, 2.0 * w, l + 14.0), PAINT)
			n.draw_circle(Vector2(x, y + h + l), w, PAINT)
	for i in 16:  # streaks of the bristles
		var yy := y + 12.0 + r.f() * (h - 24.0)
		var x := r.f() * 600.0
		var l := 60.0 + r.f() * 240.0
		var wd := 2.0 + r.f() * 5.0
		if x + l < e:
			n.draw_line(Vector2(x, yy), Vector2(x + l, yy), Color(Color("8e1707") if i % 3 else Color("d4412a"), 0.7), wd)
