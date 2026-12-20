extends RefCounted
## Petrol cans on the road of the checkpoint rush: one between two stations, where a clean line
## doesn't go: right at the inside edge of a sharp bend, or out at the far edge where it ends. Driven over, it is a little petrol. Passed, it is gone.

const DrawNode = preload("res://scripts/draw_node.gd")
const WORTH := 0.06  # of a tank
const NEAR := 34.0  # px from the car's middle: picked up
const SHARP := 0.36  # rad in 80 px of road
const RED := Color(0.84, 0.25, 0.2)
const PEN := Color(0.14, 0.14, 0.18)

var g: Node  # rush.gd
var r := RandomNumberGenerator.new()
var all: Array = []  # {p, l, got: when it was picked up (-1: not)}
var due: Array = []  # s into the stretch each is to be laid at
var node: DrawNode
var shown := false


func setup(game: Node) -> void:
	g = game
	r.randomize()
	node = DrawNode.new()
	node.draw_fn = _draw
	g.world.add_child(node)
	g.world.move_child(node, g.top.get_index())
	plan_stretch()


## For the stretch that starts being laid now.
func plan_stretch() -> void:
	due.clear()
	var long: float = g.plan._due()
	due.append(long * r.randf_range(0.3, 0.6))


## A piece of road has been laid from point `from` on.
func laid(from: int, kind: String) -> void:
	if due.is_empty() or g.plan._since() < float(due[0]) or kind in ["bigbridge", "dam", "loop", "station", "fallback"]:
		return
	var top := from
	var bend := 0.0
	for i in range(from + 8, g.road.size() - 32, 3):
		var k := wrapf(g._dir_at(i + 5) - g._dir_at(i - 5), -PI, PI)
		if absf(k) > absf(bend):
			bend = k
			top = i
	if top == from or absf(bend) < SHARP and g.plan._since() < g.plan._due() * 0.8:  # (a sharper one may come yet)
		return
	due.pop_front()
	var i := top
	var off: float = signf(bend) * (g.widths[top] * 0.5 - 15.0)  # right at the edge inside it,
	if r.randf() < 0.55:  # or at the far one, where the car is carried to when it comes in too fast
		i = mini(g.road.size() - 9, top + 22)
		off = -signf(bend) * (g.widths[i] * 0.5 - 17.0)
	all.append({"p": (g.road[i] as Vector2) + Vector2.from_angle(g._dir_at(i) + PI * 0.5) * off, "l": g.lens[i], "got": -1.0})


func step(_delta: float) -> void:
	while not all.is_empty() and float(all[0]["l"]) < g._progress_len() - 900.0:
		all.pop_front()
	var near := false
	for c: Dictionary in all:
		var d: float = (c["p"] as Vector2).distance_to(g.pos)
		near = near or d < 1500.0
		if c["got"] < 0.0 and d < NEAR and g.state == "play":
			c["got"] = g.clock
			g.fuel = minf(maxf(g.fuel, 0.0) + WORTH, maxf(1.0, g.fuel))
			g.empty_t = -1.0  # (and an engine that had stopped runs again)
			g.gauge.swing += 1.6
			g._play("can", -5.0)
			Game.vibrate(18)
	if near or shown:
		shown = near
		node.queue_redraw()


func _draw(n: Node2D) -> void:
	for c: Dictionary in all:
		var p: Vector2 = c["p"]
		if p.distance_to(g.pos) > 1500.0:
			continue
		var a := 1.0
		var up := 0.0
		var big := 1.0
		if c["got"] >= 0.0:
			var t: float = (g.clock - float(c["got"])) / 0.55
			if t >= 1.0:
				continue
			a = 1.0 - t * t
			up = 46.0 * sqrt(t)
			big = 1.0 + 0.25 * t
			p = p.lerp(g.pos, t)
		n.draw_set_transform(c["p"], g.cam_rot)
		n.draw_colored_polygon(PackedVector2Array([Vector2(-9, 3), Vector2(13, 3), Vector2(22, -5), Vector2(2, -6)]), Color(0.1, 0.1, 0.16, 0.2 * a))
		n.draw_set_transform(p + Vector2(0.0, -up).rotated(g.cam_rot), g.cam_rot + sin(g.clock * 2.2 + float(c["l"])) * 0.035, Vector2.ONE * big * 1.12)
		_can(n, a)
	n.draw_set_transform(Vector2.ZERO)


## A jerrycan, its foot at the origin.
func _can(n: Node2D, a: float) -> void:
	var ink := Color(PEN, a)
	var side := PackedVector2Array([Vector2(12, 3), Vector2(17, -1), Vector2(17, -25), Vector2(12, -23)])
	var front := PackedVector2Array([Vector2(-12, 3), Vector2(12, 3), Vector2(12, -23), Vector2(7, -28), Vector2(-9, -28), Vector2(-12, -24)])
	n.draw_colored_polygon(side, Color(RED.darkened(0.28), a))
	n.draw_colored_polygon(front, Color(RED, a))
	n.draw_colored_polygon(PackedVector2Array([Vector2(-9, -28), Vector2(7, -28), Vector2(12, -23), Vector2(17, -25), Vector2(11, -31), Vector2(-4, -31)]), Color(RED.lightened(0.2), a))
	n.draw_polyline(PackedVector2Array([Vector2(-12, 3), Vector2(12.5, 2.5), Vector2(12, -23), Vector2(7, -28), Vector2(-9, -28.5), Vector2(-12, -24), Vector2(-12.5, 3.5)]), ink, 2.2, true)
	n.draw_polyline(PackedVector2Array([Vector2(12, 3), Vector2(17, -1), Vector2(17.5, -25), Vector2(11, -31), Vector2(-4, -31), Vector2(-9, -28)]), ink, 1.8, true)
	n.draw_multiline(PackedVector2Array([Vector2(-8, -20), Vector2(8, -2), Vector2(8, -20), Vector2(-8, -2)]), Color(RED.darkened(0.45), a), 2.6, true)
	n.draw_polyline(PackedVector2Array([Vector2(-5, -31), Vector2(-5, -37), Vector2(7, -37), Vector2(8, -31)]), ink, 3.0, true)
	n.draw_line(Vector2(-10, -29), Vector2(-15, -35), ink, 4.5, true)
	n.draw_line(Vector2(-9, -20), Vector2(-9, -6), Color(1, 1, 1, 0.45 * a), 2.0, true)
