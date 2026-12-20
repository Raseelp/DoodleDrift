extends RefCounted
## What is written on the empty paper across the road at a petrol station: the stop's name, the way driven since the last one
## with what was passed on it, the time, the distance and what was left in the tank. It is on the paper, so it stays there
## when the car drives off. Every third stop the map is of the whole run. Names and numbers only.

const DrawNode = preload("res://scripts/draw_node.gd")
const PEN := Color(0.15, 0.15, 0.19, 0.92)
const RED := Color(0.74, 0.15, 0.13, 0.92)
const ROAD := Color(0.36, 0.52, 0.86, 0.85)
const MAP := Vector2(168.0, 150.0)
const SIZE := 0.88  # of everything on it
const WIDE := 168.0  # what it takes up on the ground, from its middle
const DEEP := 206.0

var g: Node  # rush.gd
var st: Dictionary
var node: DrawNode
var t := 0.0
var at := Vector2.ZERO
var line := PackedVector2Array()  # the way driven, fitted into its box
var dots: Array = []  # [point of the line, kind]: the stations and what was passed
var leg: Dictionary
var flip := false
var number := 0


func setup(game: Node, station: Dictionary) -> void:
	g = game
	st = station
	number = g.passed
	leg = g.legs[g.legs.size() - 1]
	flip = number % 2 == 0
	at = Vector2(st["c"]) - Vector2(st["back"]) * (float(st["half"]) + 14.0)
	var all := number > 1 and number % 3 == 0
	_fit(g.whole if all else g.trail)
	if all:
		for i: int in g.whole_at:
			dots.append([clampi(int(float(i) / maxf(1.0, g.whole.size() - 1.0) * (line.size() - 1)), 0, line.size() - 1), "station"])
	else:
		for s: Array in leg["seen"]:
			var best := INF
			var k := 0
			for i in g.trail.size():
				var d: float = (g.trail[i] as Vector2).distance_squared_to(s[2])
				if d < best:
					best = d
					k = i
			dots.append([clampi(int(float(k) / maxf(1.0, g.trail.size() - 1.0) * (line.size() - 1)), 0, line.size() - 1), s[1]])
	g.trail = PackedVector2Array([g.pos])
	node = DrawNode.new()
	node.draw_fn = _draw
	g.page_over.add_child(node)
	g.page_bits.append({"node": node, "len": st["lb"]})  # (it goes with the paper behind the car)


## The way driven, turned as the screen shows it, thinned and made to fit its box.
func _fit(way: PackedVector2Array) -> void:
	if way.size() < 2:
		return
	var turn: float = -(st["u"] as Vector2).angle()
	var p := PackedVector2Array()
	var step := maxi(1, way.size() / 140)
	for i in range(0, way.size(), step):
		p.append(way[i].rotated(turn))
	p.append(way[way.size() - 1].rotated(turn))
	var box := Rect2(p[0], Vector2.ZERO)
	for q in p:
		box = box.expand(q)
	var k := minf(MAP.x / maxf(box.size.x, 1.0), MAP.y / maxf(box.size.y, 1.0))
	for q in p:
		line.append((q - box.get_center()) * k)


func step(delta: float) -> void:
	t += delta
	node.queue_redraw()


func finish() -> void:
	t = 99.0
	node.queue_redraw()


func _draw(n: Node2D) -> void:
	var font: Font = g.ui_font()
	n.draw_set_transform(at, (st["u"] as Vector2).angle(), Vector2.ONE * SIZE)
	# the name, letter by letter, a line under it
	var name: String = st["name"]
	var size := 44
	var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := -w * 0.5
	for i in int(name.length() * smoothstep(0.5, 1.2, t)):
		n.draw_char(font, Vector2(x + 1.5, 50.0 + sin(i * 2.3) * 1.4 + 1.0), name[i], size, Color(PEN, 0.2))
		n.draw_char(font, Vector2(x, 50.0 + sin(i * 2.3) * 1.4), name[i], size, PEN)
		x += font.get_char_size(name.unicode_at(i), size).x
	_pen(n, [Vector2(-w * 0.5 - 6.0, 62.0), Vector2(0.0, 65.0), Vector2(w * 0.5 + 8.0, 60.0)], smoothstep(1.15, 1.45, t), RED, 3.2)
	# the map
	var o := Vector2(96.0 if flip else -96.0, 156.0)
	_map(n, o, smoothstep(1.3, 2.9, t))
	# the numbers
	var cx := -154.0 if flip else 24.0
	var secs: float = leg["t"]
	_row(n, font, Vector2(cx, 106.0), "clock", "%d:%04.1f" % [int(secs / 60.0), fmod(secs, 60.0)], smoothstep(1.7, 2.1, t))
	_row(n, font, Vector2(cx, 158.0), "road", "%d m" % int(leg["m"]), smoothstep(2.1, 2.5, t))
	_row(n, font, Vector2(cx, 210.0), "drop", "%d %%" % roundi(float(leg["left"]) * 100.0), smoothstep(2.5, 2.9, t))
	n.draw_set_transform(Vector2.ZERO)


func _pen(n: Node2D, pts: Array, u: float, col: Color, wide: float) -> void:
	if u <= 0.0:
		return
	var p := PackedVector2Array()
	var total := (pts.size() - 1) * u
	for i in pts.size():
		if i <= total:
			p.append(pts[i])
		elif i - 1 < total:
			p.append((pts[i - 1] as Vector2).lerp(pts[i], total - (i - 1)))
	if p.size() > 1:
		n.draw_polyline(p, col, wide, true)


func _map(n: Node2D, o: Vector2, u: float) -> void:
	if line.size() < 2 or u <= 0.0:
		return
	var last := (line.size() - 1) * u
	var p := PackedVector2Array()
	for i in line.size():
		if i <= last:
			p.append(o + line[i])
	if p.size() < 2:
		return
	n.draw_polyline(p, Color(ROAD, 0.28), 11.0, true)
	n.draw_polyline(p, PEN, 3.0, true)
	n.draw_circle(p[0], 5.0, Color(0.98, 0.975, 0.96))
	n.draw_arc(p[0], 5.0, 0.0, TAU, 16, PEN, 2.2, true)
	for d: Array in dots:
		if int(d[0]) <= last:
			_mark(n, o + line[d[0]], d[1])
	if u >= 1.0:
		_mark(n, p[p.size() - 1], "station")


## A little sign on the map: a station, or what was driven over on the way.
func _mark(n: Node2D, p: Vector2, kind: String) -> void:
	var paper := Color(0.98, 0.975, 0.96)
	n.draw_circle(p, 10.0, paper)
	match kind:
		"station":
			n.draw_circle(p, 7.5, RED)
			n.draw_arc(p, 7.5, 0.0, TAU, 18, PEN, 1.8, true)
		"bigbridge":  # two towers and the cable between them
			n.draw_polyline(PackedVector2Array([p + Vector2(-12, 5), p + Vector2(12, 5)]), PEN, 2.4, true)
			for e: float in [-5.0, 5.0]:
				n.draw_line(p + Vector2(e, 8), p + Vector2(e, -8), PEN, 2.2, true)
			n.draw_polyline(PackedVector2Array([p + Vector2(-12, 4), p + Vector2(-5, -8), p + Vector2(0, 0), p + Vector2(5, -8), p + Vector2(12, 4)]), PEN, 1.5, true)
		"dam":  # its curved wall, water behind
			n.draw_arc(p + Vector2(0, -9), 13.0, 0.5, PI - 0.5, 14, PEN, 3.0, true)
			for e: float in [-5.0, 0.0]:
				n.draw_line(p + Vector2(-5, e - 2.0), p + Vector2(5, e - 2.0), ROAD, 1.8, true)
		"loop":  # the road over itself
			n.draw_arc(p, 6.5, 0.0, TAU, 18, PEN, 2.2, true)
			n.draw_line(p + Vector2(-11, 8), p + Vector2(11, -2), PEN, 2.2, true)


func _row(n: Node2D, font: Font, p: Vector2, icon: String, text: String, a: float) -> void:
	if a <= 0.0:
		return
	var ink := Color(PEN, PEN.a * a)
	var c := p + Vector2(16.0, -11.0)
	match icon:
		"clock":
			n.draw_arc(c, 13.0, 0.0, TAU, 24, ink, 2.4, true)
			n.draw_polyline(PackedVector2Array([c + Vector2(0, -8), c, c + Vector2(6, 3)]), ink, 2.2, true)
			n.draw_line(c + Vector2(0, -13), c + Vector2(0, -18), ink, 2.4, true)
		"road":
			n.draw_line(c + Vector2(-13, 14), c + Vector2(-5, -14), ink, 2.4, true)
			n.draw_line(c + Vector2(13, 14), c + Vector2(5, -14), ink, 2.4, true)
			for e: float in [-10.0, -1.0, 9.0]:
				n.draw_line(c + Vector2(0, e), c + Vector2(0, e + 4.0), ink, 2.0, true)
		"drop":
			var d := PackedVector2Array([c + Vector2(0, -15)])
			for i in 13:  # (a point on top of a round belly)
				d.append(c + Vector2(0, 4) + Vector2.from_angle(lerpf(-0.5, PI + 0.5, i / 12.0)) * 9.5)
			n.draw_colored_polygon(d, Color(0.95, 0.72, 0.28, 0.75 * a))
			d.append(d[0])
			n.draw_polyline(d, ink, 2.3, true)
	n.draw_string(font, p + Vector2(44.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, ink)
