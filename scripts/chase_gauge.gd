extends "res://scripts/rush_gauge.gd"
## What is on the screen in the police chase (drawings: phase5-chase, approved 2026-12-23): the drift points with the distance and the
## time under them, the drift being driven and what it pays with the police close, and at the foot the ring that fills while they
## are close behind, red. Three quarters full it turns over, red with a pale filling, so it reads without its colour too. While they are off
## the screen a pointer on it turns to where they are.
## In its middle is the boost (escape.gd; drawings: phase5-boost, chosen 2026-12-25): a flame that drifting fills with gold;
## full, it is a raised button that beats and says "tap".

const DrawNode = preload("res://scripts/draw_node.gd")
const RIM_OFF := Color("4a4754")
const RIM_HOT := Color("8f2010")
const COMBO := Color("ff8a6e")
const FOOT := 190.0  # px at the bottom of the screen the lessons keep above
const GREY := Color("5d5968")  # the flame's empty part
const BEAT := 0.9  # s from one beat of the button to the next
const POP := 0.35  # s it jumps up as it gets full
const TIP := "drifting fills the boost"
const STRIP := 3.8  # s the gold strip stands for the two minutes

var shown := 0.0  # the points as they are shown: they count up
var point_a := 0.0
var strip := 0.0  # how far the drift is pushed down by the gold strip
var parts := {}  # on the run's screen: name -> [node, what it shows]. Each is drawn again only when that changes
var tag_u := 0.0  # the metres: at the ring's foot (0), or at its top (1) while the pointer is there
var tip_a := 0.0
var drifted := false  # there has been a drift in this run
static var flames: Array = []  # the flame and its heart, standing on (0, 2), 124 high


func step(delta: float) -> void:
	far = 0.0
	var to: float = g.score
	shown = minf(to, shown + maxf(60.0, (to - shown) * 5.0) * delta) if to > shown else to
	point_a = move_toward(point_a, 0.0 if g.police.seen() else 1.0, delta * 4.0)
	var esc: Variant = g.escape
	tag_u = move_toward(tag_u, 1.0 if point_a > 0.0 and not g.police.seen() and sin(_way()) > 0.0 else 0.0, delta * 4.0)
	drifted = drifted or g.chain_on
	var hint: bool = esc != null and drifted and not _full() and esc.burn <= 0.0 and not esc.told and not (g.inks != null and g.inks.guide_a > 0.01)
	tip_a = move_toward(tip_a, 1.0 if hint else 0.0, delta / 0.4)
	if tip_a >= 1.0:
		esc.told_for += delta
	for p: Array in parts.values():
		(p[0] as Node2D).visible = g.state in ["play", "rest"]  # (as the rest of the screen: rush.gd _draw_hud)


func ring_at() -> Vector2:
	return Vector2(g.view.x * 0.5, g.view.y - _low() - remap(clampf(g.view.y, 1280.0, 1600.0), 1280.0, 1600.0, 160.0, 162.0))


func draw(n: Node2D) -> void:
	Lino.night = pale > 0.5
	if n == g.hud:
		_keep(n)
	else:  # (over the page as you are caught: chase_note.gd)
		if point_a > 0.0:
			n.draw_set_transform(ring_at(), _way() + PI * 0.5)
			_pointer(n, point_a)
		n.draw_set_transform(ring_at())
		_ring(n)
		_core(n)
		_behind(n)
		n.draw_set_transform(Vector2.ZERO)
		_head(n)
		_points(n)
		_top(n)
	Lino.night = false


func _keep(n: Node2D) -> void:
	if parts.is_empty():
		var all := {"wave": _wave, "point": _pointer, "ring": _ring, "core": _core, "button": _button, "tag": _behind, "head": _head, "points": _points, "top": _top}
		for name_: String in all:
			var how: Callable = all[name_]
			var one := DrawNode.new()
			one.draw_fn = func(m: Node2D) -> void:
				Lino.night = pale > 0.5
				how.call(m)
				Lino.night = false
			n.add_child(one)
			parts[name_] = [one, []]
	var c := ring_at()
	for name_: String in ["wave", "point", "ring", "core", "button", "tag"]:
		(parts[name_][0] as Node2D).position = c
	var full := _full()
	var hot: bool = g.police.caught >= 0.75
	(parts["ring"][0] as Node2D).scale = Vector2.ONE * (1.0 + 0.035 * sin(g.clock * 9.0) if hot and not full and g.state == "play" else 1.0)
	var point: Node2D = parts["point"][0]  # (turned and faded, not drawn again: with it the whole ring was, in every frame)
	point.scale = (parts["ring"][0] as Node2D).scale
	point.visible = point.visible and point_a > 0.0
	point.modulate.a = point_a
	if point_a > 0.0:
		point.rotation = _way() + PI * 0.5
	# the button beats, and at each beat a circle runs outwards: neither is drawn again for it
	var t: float = g.clock - g.escape.full_t if full else 0.0
	var button: Node2D = parts["button"][0]
	button.scale = Vector2.ONE * (1.0 + 0.05 * (0.5 + 0.5 * cos(t / BEAT * TAU))) * (1.0 + 0.2 * sin(t / POP * PI) if t < POP else 1.0)
	var wave: Node2D = parts["wave"][0]
	var u := fmod(t / BEAT, 1.0)
	wave.scale = Vector2.ONE * lerpf(1.0, 158.0 / 120.0, u)
	wave.modulate.a = 1.0 - u
	button.visible = button.visible and full
	wave.visible = wave.visible and full
	_show("wave", [])
	_show("point", [hot])
	_show("ring", [roundi(g.police.caught * 1000.0)])
	var burns: bool = g.escape != null and g.escape.burn > 0.0
	_show("core", [full, burns, Engine.get_process_frames() if burns else roundi(110.0 * _fill())])
	_show("button", [full])
	_show("tag", [_metres(), roundi(tag_u * 30.0)])
	_show("head", [_under(), pale > 0.5, g._top()])
	_show("points", [int(shown), g._top()])
	var moves: bool = g.chain_on or g.free_t >= 0.0 and g.clock - g.free_t < STRIP
	_show("top", [Engine.get_process_frames() if moves else -1, roundi(tip_a * 30.0), g._top()])


func _show(name_: String, what: Array) -> void:
	if parts[name_][1] != what:
		parts[name_][1] = what
		(parts[name_][0] as Node2D).queue_redraw()


## The boost is there to be tapped.
func _full() -> bool:
	return g.escape != null and g.state in ["play", "rest"] and g.escape.ready()


func _fill() -> float:
	return g.escape.rim() if g.escape != null else 0.0


func _metres() -> int:
	return maxi(0, roundi(g.police.gap / 17.0))


## Which way the police are from the ring.
func _way() -> float:
	return (g._on_screen(g.police.at()) - ring_at()).angle()


func _pointer(n: Node2D, a := 1.0) -> void:
	var tri := PackedVector2Array([Vector2(-24, -126), Vector2(24, -126), Vector2(0, -160)])
	n.draw_colored_polygon(tri, Color(Lino.RED if g.police.caught >= 0.75 else Lino.INK, a))
	tri.append(tri[0])
	n.draw_polyline(tri, Color(Lino.PAPER, a), 5.0, true)


func _ring(n: Node2D) -> void:
	var u: float = g.police.caught
	var hot := u >= 0.75
	var face := Lino.RED if hot else Lino.INK
	n.draw_circle(Vector2.ZERO, 122.0 if hot else 118.0, Lino.PAPER, true, -1.0, true)
	n.draw_circle(Vector2.ZERO, 118.0 if hot else 113.0, face, true, -1.0, true)
	var wide := 13.0 if hot else 22.0
	n.draw_arc(Vector2.ZERO, 98.0, 0.0, TAU, 64, RIM_HOT if hot else RIM_OFF, wide, true)
	if u > 0.005:
		n.draw_arc(Vector2.ZERO, 98.0, -PI * 0.5, -PI * 0.5 + TAU * minf(u, 1.0), maxi(3, int(64.0 * u)), Lino.PAPER if hot else Lino.RED, wide, true)
	for i in 4:
		var d := Vector2.from_angle(i * PI * 0.5)
		n.draw_line(d * 83.0, d * 111.0, face, 5.0)
	if g.escape == null:
		n.draw_circle(Vector2.ZERO, 78.0, Lino.INK, true, -1.0, true)


## How far behind they are.
func _behind(n: Node2D) -> void:
	var m := _metres()
	var w := 122.0 if m > 99 else 104.0
	for e: Array in [[98.0, 1.0 - tag_u], [-142.0, tag_u]]:
		var a: float = e[1]
		if a <= 0.01:
			continue
		var y: float = e[0]
		Lino.block(n, Rect2(-w * 0.5, y, w, 44), Color(Lino.INK, a), 3, {"n": 0, "line": Color(Lino.PAPER, a), "lw": 3.0})
		Lino.text(n, "%d m" % m, Vector2(0, y + 33), 32, Color(Lino.PAPER, a), 0)


## The boost in the ring's middle: the flame filling, the edge the button stands on, or the boost running out.
func _core(n: Node2D) -> void:
	if g.escape == null:
		return
	if _full():
		n.draw_circle(Vector2(0, 8), 76.0, Lino.INK, true, -1.0, true)
		return
	n.draw_circle(Vector2.ZERO, 78.0, Lino.INK, true, -1.0, true)
	var f := _fill()
	var foot := Vector2(0, 54)
	if g.escape.burn > 0.0:
		var top := clampf((74.0 - 148.0 * f) / 75.0, -1.0, 1.0)  # (a gold disc, cut off level)
		if top < 0.98:
			var pts := PackedVector2Array()
			var from := asin(top)
			for i in 33:
				pts.append(Vector2.from_angle(lerpf(from, PI - from, i / 32.0)) * 75.0)
			n.draw_colored_polygon(pts, Lino.GOLD)
		var k := 0.9 * (1.0 + 0.05 * sin(g.clock * 23.0))
		var line := _flame(0, foot, k)
		n.draw_colored_polygon(line, Lino.PAPER)
		line.append(line[0])
		n.draw_polyline(line, Lino.INK, 4.0, true)
		_fire(n, _flame(1, foot, k), Lino.RED)
		return
	var whole := _flame(0, foot, 0.9)
	_fire(n, whole, GREY)
	if f > 0.0:
		var y := 54.0 - 110.0 * f
		for part: PackedVector2Array in Geometry2D.intersect_polygons(whole, PackedVector2Array([Vector2(-60, y), Vector2(60, y), Vector2(60, 90), Vector2(-60, 90)])):
			_fire(n, part, Lino.GOLD)
	_fire(n, _flame(1, foot, 0.9), Lino.INK)


## Full: what goes down when it is tapped.
func _button(n: Node2D) -> void:
	var c := Vector2(0, -4)
	n.draw_circle(c, 78.5, Lino.PAPER, true, -1.0, true)
	n.draw_circle(c, 73.5, Lino.GOLD, true, -1.0, true)
	_fire(n, _flame(0, Vector2(0, 14), 0.62), Lino.INK)
	_fire(n, _flame(1, Vector2(0, 14), 0.62), Lino.GOLD)
	Lino.text(n, "tap", Vector2(0, 54), 46, Lino.INK, 0)


func _wave(n: Node2D) -> void:
	n.draw_arc(Vector2.ZERO, 120.0, 0.0, TAU, 64, Lino.GOLD, 10.0, true)


## The flame (0) or its heart (1), k big, its foot at c.
func _flame(which: int, c: Vector2, k: float) -> PackedVector2Array:
	if flames.is_empty():
		for path: Array in [[Vector2(0, 2), Vector2(-30, 2), Vector2(-44, -18), Vector2(-42, -42), Vector2(-41, -62), Vector2(-28, -70), Vector2(-25, -92), Vector2(-14, -86), Vector2(-9, -77), Vector2(-9, -66),
				Vector2(2, -78), Vector2(7, -98), Vector2(0, -122), Vector2(28, -106), Vector2(46, -74), Vector2(44, -42), Vector2(43, -16), Vector2(28, 2), Vector2(0, 2)],
				[Vector2(0, -5), Vector2(-14, -5), Vector2(-21, -14), Vector2(-20, -26), Vector2(-19, -39), Vector2(-7, -45), Vector2(-3, -61), Vector2(10, -50), Vector2(21, -39), Vector2(20, -24), Vector2(19, -12), Vector2(12, -5), Vector2(0, -5)]]:
			var pts := PackedVector2Array()
			for s in range(0, path.size() - 1, 3):
				for i in 8:
					pts.append((path[s] as Vector2).bezier_interpolate(path[s + 1], path[s + 2], path[s + 3], i / 8.0))
			flames.append(pts)
	return Transform2D(0.0, Vector2(k, k), 0.0, c) * (flames[which] as PackedVector2Array)


## Filled, with a smooth edge.
func _fire(n: Node2D, pts: PackedVector2Array, col: Color) -> void:
	n.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	n.draw_polyline(pts, col, 1.5, true)


## What drifting is for here: from the first drift of a run, until the boost has been full once.
func _hint(n: Node2D) -> void:
	if tip_a <= 0.0:
		return
	var a := Lino.out3(tip_a)
	var z := Lino.fit(TIP, 40, g.view.x - 120.0)
	var w := Lino.width(TIP, z) + 56.0
	var y := ring_at().y - 248.0
	Lino.block(n, Rect2(g.view.x * 0.5 - w * 0.5, y, w, 74), Color(Lino.INK, a), 5, {"n": 2, "line": Color(Lino.PAPER, a), "lw": 3.0})
	Lino.text(n, TIP, Vector2(g.view.x * 0.5, y + 51), z, Color(Lino.GOLD, a), 0)


func _head(n: Node2D) -> void:
	var t: float = g._top()
	Lino.block(n, Rect2(24, t + 24, 430, 178), Lino.INK, 2)
	_draw_under(n, t)


## By themselves: they count up in every frame of a drift, and the whole block was drawn again for them.
func _points(n: Node2D) -> void:
	var p := Lino.thousands(int(shown))
	Lino.text(n, p, Vector2(42, g._top() + 128), Lino.fit(p, 108, 390))


## What stands under the points: when it changes, the block is drawn again. (A getaway has its own: getaway_gauge.gd.)
func _under() -> Array:
	return ["%.1f" % (g.metres() / 1000.0), int(g.run_t)]


func _draw_under(n: Node2D, t: float) -> void:
	Lino.text(n, "%.1f km" % (g.metres() / 1000.0), Vector2(44, t + 182), 38, Lino.PALE)
	Lino.text(n, Lino.clock(g.run_t, 0), Vector2(434, t + 182), 38, Lino.PALE, 1)


func _top(n: Node2D) -> void:
	_hint(n)
	var t: float = g._top()
	# two minutes free: a gold strip that comes in from the side, and what it pays
	var f: float = g.clock - g.free_t if g.free_t >= 0.0 else 99.0
	var e := 0.0
	if f < STRIP:
		e = Lino.out3(clampf(f / 0.25, 0.0, 1.0)) if f < STRIP - 0.4 else 1.0 - pow(clampf((f - STRIP + 0.4) / 0.4, 0.0, 1.0), 2.0)
		var x := lerpf(-640.0, 0.0, e)
		if f < 1.6:
			Lino.chips(n, 31, Vector2(300, t + 266), 250, 120, 22, Lino.out3(clampf(f / 0.8, 0.0, 1.0)), 1.0 - smoothstep(1.0, 1.6, f))
		Lino.block(n, Rect2(x + 24, t + 220, 560, 84), Lino.GOLD, 5, {"n": 2, "line": Lino.INK, "lw": 4.0})
		Lino.text(n, "2 minutes free", Vector2(x + 44, t + 278), 46, Lino.INK)
		Lino.text(n, "+" + Lino.thousands(g.FREE_PAYS), Vector2(x + 566, t + 279), 50, Lino.RED, 1)
	if not g.chain_on or g.chain_pts < 1.0:
		return
	var y := t + lerpf(220.0, 322.0, e)
	var dr := "+" + Lino.thousands(int(g.chain_pts))
	var w := Lino.width(dr, 54)
	Lino.block(n, Rect2(24, y, w + 112, 76), Lino.INK, 6, {"n": 3})
	Lino.text(n, dr, Vector2(42, y + 57), 54)
	Lino.text(n, "×%d" % g.mult, Vector2(w + 66, y + 55), 42, COMBO)
	var near: float = g.police.bold()
	if near > 0.0:
		var a := minf(1.0, near * 4.0)
		var x := w + 142.0
		Lino.block(n, Rect2(x, y, 196, 76), Color(Lino.GOLD, a), 9, {"n": 2, "line": Color(Lino.INK, a), "lw": 4.0})
		var pic := Lino.top_pic(g.police.POLICE)
		if pic != null:
			n.draw_set_transform(Vector2(x + 44, y + 38), PI * 0.5, Vector2.ONE * 82.0 / maxf(pic.get_width(), pic.get_height()))
			n.draw_texture(pic, -pic.get_size() * 0.5, Color(1, 1, 1, a))
			n.draw_set_transform(Vector2.ZERO)
		Lino.text(n, "×%.1f" % (1.0 + g.BOLD * near), Vector2(x + 184, y + 56), 50, Color(Lino.INK, a), 1)
