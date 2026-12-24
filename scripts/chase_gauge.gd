extends "res://scripts/rush_gauge.gd"
## What is on the screen in the police chase (drawings: phase5-chase, approved 2026-12-23): the drift points with the distance and the
## time under them, the drift being driven and what it pays with the police close, and at the foot the ring that fills while they
## are close behind, red (gold is the rim's, which drifting fills). Three quarters full it turns over, red with a pale filling, so it reads without its colour too. While they are off the
## screen a pointer on its rim turns to where they are.

const DrawNode = preload("res://scripts/draw_node.gd")
const RIM_OFF := Color("4a4754")
const RIM_HOT := Color("8f2010")
const COMBO := Color("ff8a6e")
const FOOT := 190.0  # px at the bottom of the screen the lessons keep above
const RIM := 108.0  # px from the ring's middle: the gold rim that drifting fills (escape.gd)
const STRIP := 3.8  # s the gold strip stands for the two minutes

var shown := 0.0  # the points as they are shown: they count up
var point_a := 0.0
var strip := 0.0  # how far the drift is pushed down by the gold strip
var parts: Array = []  # on the run's screen: the ring, the gold in its rim, the points' block, the points, what comes and goes: [node, what it shows]. Drawn again only when that changes


func step(delta: float) -> void:
	far = 0.0
	var to: float = g.score
	shown = minf(to, shown + maxf(60.0, (to - shown) * 5.0) * delta) if to > shown else to
	point_a = move_toward(point_a, 0.0 if g.police.seen() else 1.0, delta * 4.0)
	for p: Array in parts:
		(p[0] as Node2D).visible = g.state in ["play", "rest"]  # (as the rest of the screen: rush.gd _draw_hud)


func ring_at() -> Vector2:
	return Vector2(g.view.x * 0.5, g.view.y - _low() - remap(clampf(g.view.y, 1280.0, 1600.0), 1280.0, 1600.0, 146.0, 162.0))


func draw(n: Node2D) -> void:
	Lino.night = pale > 0.5
	if n == g.hud:
		_keep(n)
	else:  # (over the page as you are caught: chase_note.gd)
		_ring(n, ring_at(), _beat())
		_gold(n, ring_at(), _beat())
		_head(n)
		_points(n)
		_top(n)
	Lino.night = false


func _keep(n: Node2D) -> void:
	if parts.is_empty():
		for how: Callable in [func(m: Node2D) -> void: _ring(m, Vector2.ZERO, 1.0), func(m: Node2D) -> void: _gold(m, Vector2.ZERO, 1.0), _head, _points, _top]:
			var one := DrawNode.new()
			one.draw_fn = func(m: Node2D) -> void:
				Lino.night = pale > 0.5
				how.call(m)
				Lino.night = false
			n.add_child(one)
			parts.append([one, []])
	for k in 2:
		var ring: Node2D = parts[k][0]
		ring.position = ring_at()
		ring.scale = Vector2.ONE * _beat()
	_show(0, [roundi(g.police.caught * 1000.0), _metres(), roundi(point_a * 100.0), roundi(_way() * 200.0) if point_a > 0.0 else 0, _full()])
	_show(1, [roundi(g.escape.rim() * 300.0) if g.escape != null else 0])
	_show(2, [_under(), pale > 0.5, g._top()])
	_show(3, [int(shown), g._top()])
	var moves: bool = _full() and not g.escape.known or g.chain_on or g.free_t >= 0.0 and g.clock - g.free_t < STRIP
	_show(4, [Engine.get_process_frames() if moves else -1])


func _show(k: int, what: Array) -> void:
	if parts[k][1] != what:
		parts[k][1] = what
		(parts[k][0] as Node2D).queue_redraw()


func _beat() -> float:
	if g.state != "play":
		return 1.0
	return 1.0 + 0.035 * sin(g.clock * 9.0) if g.police.caught >= 0.75 else 1.0 + 0.03 * sin(g.clock * 5.0) if _full() else 1.0


## The escape is there to be tapped.
func _full() -> bool:
	return g.escape != null and g.state in ["play", "rest"] and g.escape.ready()


func _metres() -> int:
	return maxi(0, roundi(g.police.gap / 17.0))


## Which way the police are from the ring.
func _way() -> float:
	return (g._on_screen(g.police.at()) - ring_at()).angle()


func _ring(n: Node2D, c: Vector2, k: float) -> void:
	var u: float = g.police.caught
	var hot := u >= 0.75
	var face := Lino.RED if hot else Lino.INK
	if point_a > 0.0:
		n.draw_set_transform(c, _way() + PI * 0.5, Vector2(k, k))
		var o := -18.0 if g.escape != null else 0.0  # (clear of the rim)
		var tri := PackedVector2Array([Vector2(-24, -106 + o), Vector2(24, -106 + o), Vector2(0, -140 + o)])
		n.draw_colored_polygon(tri, Color(face, point_a))
		tri.append(tri[0])
		n.draw_polyline(tri, Color(Lino.PAPER, point_a), 5.0, true)
	n.draw_set_transform(c, 0.0, Vector2(k, k))
	if g.escape != null:
		n.draw_circle(Vector2.ZERO, RIM + 10.0, Lino.PAPER, true, -1.0, true)
		n.draw_arc(Vector2.ZERO, RIM, 0.0, TAU, 64, Lino.INK, 14.0, true)
	n.draw_circle(Vector2.ZERO, 98.0, Lino.PAPER, true, -1.0, true)
	n.draw_circle(Vector2.ZERO, 92.0, face, true, -1.0, true)
	n.draw_arc(Vector2.ZERO, 66.0, 0.0, TAU, 48, RIM_HOT if hot else RIM_OFF, 28.0, true)
	if u > 0.005:
		n.draw_arc(Vector2.ZERO, 66.0, -PI * 0.5, -PI * 0.5 + TAU * u, maxi(3, int(48.0 * u)), Lino.PAPER if hot else Lino.RED, 28.0, true)
	for i in 4:
		var d := Vector2.from_angle(i * PI * 0.5)
		n.draw_line(d * 50.0, d * 82.0, face, 5.0)
	var m := _metres()
	if _full():
		_flame(n, Vector2(0, 12), 1.0, Lino.PAPER, face)
		Lino.text(n, "%d m" % m, Vector2(0, 40), 26, Lino.PAPER, 0)
		n.draw_set_transform(Vector2.ZERO)
		return
	Lino.text(n, str(m), Vector2(0, 10), 40 if m > 99 else 50, Lino.PAPER, 0)
	Lino.cap(n, "m", Vector2(0, 34), 24, Lino.PAPER, 0)
	n.draw_set_transform(Vector2.ZERO)


## What drifting has filled of the rim. By itself: in a burst it runs out a little every frame, and the whole ring was drawn again for it.
func _gold(n: Node2D, c: Vector2, k: float) -> void:
	var r: float = g.escape.rim() if g.escape != null else 0.0
	if r <= 0.005:
		return
	n.draw_set_transform(c, 0.0, Vector2(k, k))
	n.draw_arc(Vector2.ZERO, RIM, -PI * 0.5, -PI * 0.5 + TAU * r, maxi(3, int(64.0 * r)), Lino.GOLD, 9.0, true)
	n.draw_set_transform(Vector2.ZERO)


## The sign of the escape: a cut-out flame standing on c.
func _flame(n: Node2D, c: Vector2, k: float, col: Color, heart: Color) -> void:
	for part: Array in [[PackedVector2Array([Vector2(-10, 0), Vector2(-20, -12), Vector2(-20, -26), Vector2(-11, -38), Vector2(-9, -28), Vector2(-3, -40), Vector2(2, -58), Vector2(11, -44), Vector2(20, -28), Vector2(20, -12), Vector2(10, 0)]), col],
			[PackedVector2Array([Vector2(-5, -3), Vector2(-9, -12), Vector2(-4, -20), Vector2(1, -28), Vector2(8, -17), Vector2(8, -9), Vector2(4, -3)]), heart]]:
		var pts: PackedVector2Array = part[0]
		for i in pts.size():
			pts[i] = c + pts[i] * k
		n.draw_colored_polygon(pts, part[1])


## The first time it is there, and until it has been used once: what to do with it.
func _hint(n: Node2D) -> void:
	if not _full() or g.escape.known or g.inks != null and g.inks.guide_a > 0.01:
		return
	var a := Lino.out3(clampf((g.clock - g.escape.full_t) / 0.4, 0.0, 1.0))
	var t := "tap the ring for speed"
	var z := Lino.fit(t, 44, g.view.x - 180.0)
	var w := Lino.width(t, z) + 60.0
	var y := ring_at().y - RIM - 150.0
	Lino.block(n, Rect2(g.view.x * 0.5 - w * 0.5, y, w, 84), Color(Lino.GOLD, a), 5, {"n": 2, "line": Color(Lino.INK, a), "lw": 4.0})
	Lino.text(n, t, Vector2(g.view.x * 0.5, y + 57), z, Color(Lino.INK, a), 0)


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
