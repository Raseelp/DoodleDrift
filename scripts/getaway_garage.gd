extends RefCounted
## The garage at the end of a getaway (drawings: phase5-getaways): one building in the street's own ink, its door open and light coming
## out of it on to the road. It stands where rush_road.gd lay_station made room, always above the road on the screen, so its front is seen.
## `open`: 1 the door is up .. 0 it is down. Everything about it is measured from the middle of its front: along the road, and in from it.

const Ink = preload("res://scripts/ink.gd")
const DrawNode = preload("res://scripts/draw_node.gd")
const SET := 34.0  # px from the road's edge to its front
const WIDE := 105.0  # half its width,
const DEEP := 186.0
const TALL := 104.0
const DOOR := 61.0  # half the door's width,
const LINTEL := 0.84  # and its height, of the whole
const IN := 108.0  # how far in the car stands
const LONG := 250.0  # half of the ground it takes along the road,
const BAND := 270.0  # from the road's edge to the back of that,
const PAGE := 70.0  # and across the road
const EDGE := 100.0  # the road's edge is open this far either side of the door
const FRONT := [Color("c9695a"), Color("8a4a44")]  # by day, by night
const SIDE := [Color("a94f45"), Color("6e3a3a")]
const ROOF := [Color("aab4c4"), Color("4e5878")]
const PANE := [Color("e9f1f5"), Color("ffdf8a")]
const SLATS := [Color("e6e0d0"), Color("aeb2c8")]
const LIGHT := [Color("f5bf35"), Color("ffdf8a")]
const ARROW := [Color("c98f0c"), Color("ffd977")]

var g: Node  # getaway.gd
var at := 0.0  # the road's length at its door
var c := Vector2.ZERO  # the middle of the road there
var way := Vector2.RIGHT  # the way the road runs,
var u := Vector2.RIGHT  # along its front,
var back := Vector2.UP  # and in
var side := 1.0  # which side of the road it is on (+1: right)
var half := 0.0
var front := Vector2.ZERO
var night := 0
var open := 1.0
var low: DrawNode  # what lies on the ground,
var high: Node2D  # what stands,
var door: Node2D  # and its door
var pool := {}  # the light on the road (night.gd)
var pool_col := Color.BLACK


func _init(game: Node, st: Dictionary, by_night: bool) -> void:
	g = game
	at = st["at"]
	c = st["c"]
	side = st["side"]
	half = st["half"]
	back = st["back"]
	u = st["u"]
	way = Vector2.from_angle(g._dir_at(int(st["i"])))
	front = c + back * (half + SET)
	night = 1 if by_night else 0
	low = DrawNode.new()
	low.draw_fn = _draw_low
	g.world.add_child(low)
	g.world.move_child(low, g.marks_layer.get_index())  # (over the road, under every car and its marks)
	high = Node2D.new()
	high.set_meta("flat", true)  # (its meshes bring their own material)
	door = Node2D.new()
	door.set_meta("flat", true)
	for n: Node2D in [high, door]:
		g.world.add_child(n)
	g.world.move_child(high, g.towers.layer.get_index() + 1)
	g.world.move_child(door, high.get_index() + 1)
	_build()
	_hang()
	if g.night != null:
		var end: float = g.lens[g.lens.size() - 1] + 4000.0
		for e: float in [-1.0, 1.0]:
			g.night.lamp(p(e * 82.0, -4.0), TALL * 0.9, Color(1.0, 0.82, 0.5) * 0.7, 105.0, end)
		pool_col = Color(1.0, 0.84, 0.52)
		g.night.lamp(p(0.0, -64.0), 0.0, pool_col, 190.0, end, "pool")
		pool = g.night.lamps[g.night.lamps.size() - 1]


## A place on its ground: s along the front from its middle, q in from it.
func p(s: float, q: float) -> Vector2:
	return front + u * s + back * q


func set_open(a: float) -> void:
	if a == open:
		return
	open = a
	_hang()
	low.queue_redraw()
	if not pool.is_empty():
		pool["col"] = pool_col * open
		g.night.relight(pool)


func _pen() -> Ink:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var pen := Ink.new(g.depth, {}, r)
	pen.level_at(g._ground(front))
	return pen


func _build() -> void:
	var was: Variant = Ink.lit
	Ink.lit = null  # (no neon signs on it)
	var pen := _pen()
	var q := PackedVector2Array([p(-WIDE, 0.0), p(WIDE, 0.0), p(WIDE, DEEP), p(-WIDE, DEEP)])
	pen.wall(q[1], q[2], 0.0, TALL, u, Ink.BRICK, SIDE[night])
	pen.wall(q[3], q[0], 0.0, TALL, -u, Ink.BRICK, SIDE[night])
	var out := -back
	var top := TALL * LINTEL
	pen.wall(q[0], p(-DOOR, 0.0), 0.0, TALL, out, Ink.BRICK, FRONT[night], false)
	pen.wall(p(DOOR, 0.0), q[1], 0.0, TALL, out, Ink.BRICK, FRONT[night], false)
	pen.wall(p(-DOOR, 0.0), p(DOOR, 0.0), top, TALL, out, Ink.BRICK, FRONT[night], false)
	var s := out.angle()
	for x: float in [-WIDE, WIDE, -DOOR, DOOR]:
		pen.upright(p(x, 0.0), 0.0, TALL if absf(x) == WIDE else top, 3.4, u, s)
	pen.level(p(-DOOR, 0.0), p(DOOR, 0.0), top, 3.0, s)
	pen.level(q[0], p(-DOOR, 0.0), 0.0, 2.6, s)
	pen.level(p(DOOR, 0.0), q[1], 0.0, 2.6, s)
	pen.top(q, TALL, ROOF[night])
	pen.bold = night == 1
	for e: float in [-1.0, 1.0]:  # two skylights
		var o := PackedVector2Array([p(e * 46.0 - 32.0, 44.0), p(e * 46.0 + 32.0, 44.0), p(e * 46.0 + 32.0, 138.0), p(e * 46.0 - 32.0, 138.0)])
		pen.top(o, TALL + 1.0, PANE[night], 2.2)
		pen.line((o[0] + o[1]) * 0.5, (o[2] + o[3]) * 0.5, TALL + 1.5, TALL + 1.5, 1.5)
		pen.line((o[0] + o[3]) * 0.5, (o[1] + o[2]) * 0.5, TALL + 1.5, TALL + 1.5, 1.5)
	pen.bold = true
	for e: float in [-1.0, 1.0]:  # and a lamp either side of the door
		pen.disc(p(e * 82.0, -5.0), 6.5, TALL * 0.88, LIGHT[0])
	pen.build(high, g.towers.mat)
	Ink.lit = was


## The door, as far down as it is.
func _hang() -> void:
	for n in door.get_children():
		n.queue_free()
	if open >= 1.0:
		return
	var was: Variant = Ink.lit
	Ink.lit = null
	var pen := _pen()
	var top := TALL * LINTEL
	var foot := top * open
	var out := -back
	pen.bold = true
	pen.panel(p(-DOOR, 0.0), p(DOOR, 0.0), foot, top, out, SLATS[night], 0.0, 2.4)
	pen.bold = false
	var s := out.angle()
	for i in range(1, 7):
		var h := top * (1.0 - i / 7.0)
		if h > foot + 1.0:
			pen.level(p(-DOOR, 0.0) + out * 0.8, p(DOOR, 0.0) + out * 0.8, h, 1.2, s)
	pen.level(p(-DOOR, 0.0) + out * 0.8, p(DOOR, 0.0) + out * 0.8, foot, 2.6, s)
	pen.build(door, g.towers.mat)
	Ink.lit = was


func _draw_low(n: Node2D) -> void:
	var ink := Color(0.15, 0.15, 0.19, 0.8) if night == 0 else Color(0.85, 0.85, 0.9, 0.8)
	var foot := PackedVector2Array([p(-WIDE, 0.0), p(WIDE, 0.0), p(WIDE, DEEP), p(-WIDE, DEEP)])
	if night == 0:
		var all := foot.duplicate()
		for q in foot:
			all.append(q + Ink.SUN * 44.0)
		n.draw_colored_polygon(Geometry2D.convex_hull(all), Color(0.14, 0.14, 0.23, 0.2))
	n.draw_colored_polygon(PackedVector2Array([p(-DOOR - 16.0, 0.0), p(DOOR + 16.0, 0.0), p(DOOR + 26.0, -SET + 2.0), p(-DOOR - 26.0, -SET + 2.0)]), Color("f4f1e8") if night == 0 else Color("7a7c96"))
	for e: float in [-1.0, 1.0]:  # the kerb runs in to it
		n.draw_polyline(PackedVector2Array([p(e * (DOOR + 14.0), 0.0), p(e * (DOOR + 16.0), -SET * 0.45), p(e * (DOOR + 34.0), -SET + 3.0), p(e * EDGE, -SET)]), ink, 2.6, true)
	n.draw_colored_polygon(PackedVector2Array([p(-DOOR, 0.0), p(DOOR, 0.0), p(DOOR, 150.0), p(-DOOR, 150.0)]), Color("d99a26") if night == 0 else Color("e0a63a"))
	if open <= 0.01:
		return
	var lit := Color(LIGHT[night], (0.72 if night == 0 else 0.5) * open)
	for k in 3:  # the light out of the door, weaker further off
		var a := k / 3.0
		var b := (k + 1) / 3.0
		n.draw_polygon(PackedVector2Array([p(-lerpf(DOOR, 146.0, a), -190.0 * a), p(lerpf(DOOR, 146.0, a), -190.0 * a), p(lerpf(DOOR, 146.0, b), -190.0 * b), p(-lerpf(DOOR, 146.0, b), -190.0 * b)]),
			PackedColorArray([Color(lit, lit.a * (1.0 - a)), Color(lit, lit.a * (1.0 - a)), Color(lit, lit.a * (1.0 - b)), Color(lit, lit.a * (1.0 - b))]))
	for k in 3:
		var q := -62.0 - k * 34.0
		n.draw_polyline(PackedVector2Array([p(-21.0, q - 16.0), p(0.0, q), p(21.0, q - 16.0)]), Color(ARROW[night], open), 8.5, true)
