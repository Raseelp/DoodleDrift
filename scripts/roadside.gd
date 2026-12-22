extends Node2D
## Running into what stands beside the road. Every standing thing is known by the ground it takes (street.gd hands each
## one over as it is built, towers.gd the big ones), kept by squares of ground, so that only what is right by the car is
## looked at. What is big and heavy stops the car and turns it along itself; anything small is taken out of the street's
## drawing and becomes a body of its own, with a weight, a spin and corners that strike the ground; a person goes limp.

const Ink = preload("res://scripts/ink.gd")
const Brush = preload("res://scripts/brush.gd")
const SQUARE := 160.0
const HEAVY := 5200.0  # ground taken x height: from here on it is solid
const MAX_DOLLS := 6
const G := 250.0  # px/s2
const H := 1.0 / 120.0
const FLY := """
uniform mat3 rot;
uniform vec3 com;
uniform vec3 at3;
void vertex() {
	pic = CUSTOM0.y;
	shade = CUSTOM0.z;
	back = 0.0;
	vec3 q = rot * (vec3(VERTEX, CUSTOM0.x) - com) + at3;
	vec2 p = seen(q.xy, q.z);
	vec3 eye = vec3(focus + vec2(-turn.y, turn.x) * cam_d * pitch.x, cam_h + cam_d * pitch.y);
	if (CUSTOM0.w < 8.0 && dot(eye - q, rot * vec3(cos(CUSTOM0.w), sin(CUSTOM0.w), 0.0)) <= 0.0) {
		p = focus;
		back = 1.0;
	}
	VERTEX = p;
}
"""

var g: Node  # drift.gd
var squares := {}  # Vector2i -> [things]
var bodies: Array = []
var sent: Array = []  # every thing knocked over, and everyone (put_back)
var hurt: Array = []
var dolls: Array = []
var low: Node2D  # what has come to rest: under the car
var air: Node2D  # what is in the air: over it
var low_dolls: Node2D
var air_dolls: Node2D
var mats: Array = []  # spare materials
var live: Array = []  # those in use
var base: ShaderMaterial  # the camera they are seen by (towers.gd's)
var max_bodies := 14
var shader: Shader
var look := 0  # (each look round: a thing lying over several squares is found once)
var left := 0.0  # time not stepped yet
var said := -9.0
var rng := RandomNumberGenerator.new()
var car := PackedVector2Array()  # its four corners now


func setup(game: Node, under: Node) -> void:
	g = game
	low = Node2D.new()
	low.set_meta("flat", true)  # (each body brings its own material)
	g.world.add_child(low)
	g.world.move_child(low, under.get_index())
	low_dolls = Node2D.new()
	low_dolls.draw.connect(_draw_dolls.bind(low_dolls, false))
	g.world.add_child(low_dolls)
	g.world.move_child(low_dolls, under.get_index())
	air = Node2D.new()
	air.set_meta("flat", true)
	g.world.add_child(air)
	air_dolls = Node2D.new()
	air_dolls.draw.connect(_draw_dolls.bind(air_dolls, true))
	g.world.add_child(air_dolls)
	shader = Shader.new()
	var code: String = Ink.CODE
	var a := code.find("void vertex()")
	var b := code.find("void fragment()")
	shader.code = "shader_type canvas_item;" + Ink.Depth.SEEN + code.substr(0, a) + FLY + code.substr(b)
	base = g.towers.mat
	_warm()


## Drawn once now, too small to see, so that the first thing hit doesn't wait for its shader to be built.
func _warm() -> void:
	var pen := Ink.new(g.depth, {}, rng)
	pen.quad([Vector2.ZERO, Vector2(0.01, 0), Vector2(0.01, 0.01), Vector2(0, 0.01)], [0.0, 0.0, 0.0, 0.0], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Ink.PLAIN, Color.WHITE, [0.0, 0.0, 0.0, 0.0])
	var m := _new_mat()
	mats.append(m)
	var first := Node2D.new()
	air.add_child(first)
	pen.build(first, m)
	get_tree().create_timer(1.5).timeout.connect(first.queue_free)


# ---------------------------------------------------------------- what is there

## Something standing on `foot`, h high. `jb`: what draws it, `tw`: whose mesh it is in, at points v0..v1 (none of these: a
## building, never moved).
func add(foot: PackedVector2Array, h: float, end_len: float, jb: Array = [], tw := {}, v0 := 0, v1 := 0, sd := 0, more := {}) -> void:
	var kind := String(jb[0]).trim_prefix("~") if not jb.is_empty() else "wall"
	var it := {"foot": foot, "h": h, "end_len": end_len, "jb": jb, "tw": tw, "v0": v0, "v1": v1, "seed": sd, "solid": true, "rail": more.get("rail", false), "seen": 0}
	it.merge(more)
	if kind == "prop":
		var size: float = jb[2]
		var cell: int = jb[4]
		var tree := int(jb[3]) != Ink.THINGS
		var r := size * (0.1 if tree else 0.2)
		var at: Vector2 = jb[1]
		it["foot"] = PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(r, r), at + Vector2(-r, r)])
		it["h"] = size * (0.8 if tree else 0.5)
		it["tree"] = tree
		it["solid"] = not tree and (cell in [Ink.ROCK, Ink.ROCK2, Ink.ROCK3, Ink.ROCK4, Ink.ROCK5] and size > 38.0 or cell == Ink.SKIP)
	elif kind == "stand":
		var long := foot[0].distance_to(foot[1])
		var wide := foot[0].distance_to(foot[3])
		it["rail"] = jb.size() > 4 and jb[4] is String and jb[4] == "rail"
		if jb.size() > 4 and jb[4] is String and jb[4] == "loose":
			more = {"solid": false}  # (big, but light: a market stall)
		it["solid"] = more["solid"] if more.has("solid") else it["rail"] or long * wide * h >= HEAVY
	if kind == "stand" and h < 5.0:
		return
	if not it.has("mat"):
		it["mat"] = _mat(it, kind)
	var box := Rect2((it["foot"] as PackedVector2Array)[0], Vector2.ZERO)
	for q: Vector2 in it["foot"]:
		box = box.expand(q)
	it["box"] = box
	var a := Vector2i((box.position / SQUARE).floor())
	var b := Vector2i((box.end / SQUARE).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var k := Vector2i(x, y)
			if not squares.has(k):
				squares[k] = []
			(squares[k] as Array).append(it)


## What a thing is made of, for the sound of hitting it (drift.gd HIT), when whoever added it didn't say ("mat" in more).
## Props are known by their picture; things drawn with the pen by their size.
static func _mat(it: Dictionary, kind: String) -> String:
	var jb: Array = it["jb"]
	if kind == "prop":
		if it.get("tree", false):
			return "tree"
		var cell: int = jb[4]
		if cell in [Ink.BUSH, Ink.BUSH2, Ink.SHRUB, Ink.TUFT]:
			return "bush"
		if cell in [Ink.ROCK, Ink.ROCK2, Ink.ROCK3, Ink.ROCK4, Ink.ROCK5]:
			return "stone"
		if cell == Ink.TYRES:
			return "tyre"
		if cell == Ink.BALE:
			return "hay"
		if cell in [Ink.SKIP, Ink.OILDRUM]:
			return "metal"
		return "crate"  # pallets, crates, cable reels
	if it.get("rail", false):
		return "rail"
	if kind != "stand":
		return "wall"
	var foot: PackedVector2Array = it["foot"]
	var long := maxf(foot[0].distance_to(foot[1]), foot[0].distance_to(foot[3]))
	var wide := minf(foot[0].distance_to(foot[1]), foot[0].distance_to(foot[3]))
	var h: float = it["h"]
	if wide < 5.0:
		return "fence" if h < 45.0 else "pole"  # fences, railings; a thin tall sign
	if long < 12.0 and h > 30.0:
		return "pole"  # lamps, signs, posts
	if long > 50.0 and long < 100.0 and wide > 20.0 and wide < 42.0 and h < 32.0:
		return "car"
	if h > 60.0 or long * wide > 4000.0:
		return "wall"
	if long < 24.0 and h < 22.0:
		return "plastic"  # cones, bins, boxes, barriers
	return "wood" if not it["solid"] else "wall"


func prune(behind: float) -> void:
	for k: Vector2i in squares.keys():
		var list: Array = (squares[k] as Array).filter(func(it: Dictionary) -> bool: return not it.has("gone") and float(it["end_len"]) >= behind - 600.0)
		if list.is_empty():
			squares.erase(k)
		else:
			squares[k] = list


func _around(p: Vector2, r: float) -> Array:
	var out: Array = []
	look += 1
	var a := Vector2i(((p - Vector2(r, r)) / SQUARE).floor())
	var b := Vector2i(((p + Vector2(r, r)) / SQUARE).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for it: Dictionary in squares.get(Vector2i(x, y), []):
				if it["seen"] != look and not it.has("gone"):
					it["seen"] = look
					out.append(it)
	return out


## How to get `a` out of `b` (both convex): the shortest way, or zero when they don't touch.
static func apart(a: PackedVector2Array, b: PackedVector2Array) -> Vector2:
	var best := INF
	var way := Vector2.ZERO
	for who in 2:
		var s := a if who == 0 else b
		for k in s.size():
			var n := (s[(k + 1) % s.size()] - s[k]).orthogonal().normalized()
			if n == Vector2.ZERO:
				continue
			var a0 := INF
			var a1 := -INF
			var b0 := INF
			var b1 := -INF
			for q in a:
				a0 = minf(a0, q.dot(n))
				a1 = maxf(a1, q.dot(n))
			for q in b:
				b0 = minf(b0, q.dot(n))
				b1 = maxf(b1, q.dot(n))
			if a1 <= b0 or b1 <= a0:
				return Vector2.ZERO
			var one := b1 - a0  # out along +n
			var two := a1 - b0
			if minf(one, two) < best:
				best = minf(one, two)
				way = n * one if one < two else -n * two
	return way


# ---------------------------------------------------------------- the car meets it

func _car_at() -> void:
	var f: Vector2 = Vector2.from_angle(g.heading) * g.hd["CAR_LEN"] * 0.46
	var s: Vector2 = Vector2.from_angle(g.heading).orthogonal() * g.hd["CAR_R"] * 0.82
	car = PackedVector2Array([g.pos + f + s, g.pos + f - s, g.pos - f - s, g.pos - f + s])


## The way out of it that a driver would expect: off the long side of a barrier (they stand end to end, and their ends are not to
## catch the car), and off a post to the side it was passed on.
func _fair(way: Vector2, it: Dictionary) -> Vector2:
	var foot: PackedVector2Array = it["foot"]
	if foot.size() != 4:
		return way
	var a := foot[1] - foot[0]
	var b := foot[3] - foot[0]
	var mid := (foot[0] + foot[2]) * 0.5
	var long := maxf(a.length(), b.length())
	var thin := minf(a.length(), b.length())
	if long > 24.0 and thin < 14.0:
		var n := (b if a.length() > b.length() else a).normalized()
		if (g.pos - mid).dot(n) < 0.0:
			n = -n
		var low := INF
		for q in car:
			low = minf(low, (q - mid).dot(n))
		return n * maxf(0.5, thin * 0.5 - low)
	if long < 22.0:
		var side := Vector2.from_angle(g.heading).orthogonal()
		return (way.normalized() + side * clampf((g.pos - mid).dot(side) / 11.0, -1.0, 1.0) * 0.8).normalized() * way.length()
	return way


## After each move of the car. Nothing while it's up on a bridge, or in the air over it.
func meet() -> void:
	if not g.on_upper.is_empty():
		return
	_car_at()
	var near := _around(g.pos, 60.0)
	var box := Rect2(car[0], Vector2.ZERO)
	for q in car:
		box = box.expand(q)
	for it: Dictionary in near:
		if not box.intersects(it["box"]):
			continue
		var way := apart(car, it["foot"])
		if way == Vector2.ZERO:
			continue
		if g.airborne and g.car_z - g.depth.height_at(g.pos) > float(it["h"]):
			continue
		if it["solid"]:
			var from: Vector2 = g.pos
			g._against(_fair(way, it), it["rail"], it.get("mat", ""))
			_car_at()
			box.position += g.pos - from
		else:
			_send(it)
	for b: Dictionary in bodies:  # what it has already knocked over, and catches up with
		if g.clock - float(b["hit"]) > 0.22 and (b["p"] as Vector3).z - float(b["gh"]) < 16.0:
			var at := Vector2(b["p"].x, b["p"].y)
			if at.distance_squared_to(g.pos) < 3600.0 and Geometry2D.is_point_in_polygon(at, car):
				_shove(b, 0.75)


## The way out of whatever solid the car stands in, with no bump (drift.gd _turning_back: it is carried, not driven). What is
## light is knocked over as always.
func way_out() -> Vector2:
	if not g.on_upper.is_empty():
		return Vector2.ZERO
	_car_at()
	var out := Vector2.ZERO
	for it: Dictionary in _around(g.pos, 60.0):
		var way := apart(car, it["foot"])
		if way == Vector2.ZERO:
			continue
		if it["solid"]:
			out += way
			for k in 4:
				car[k] += way
		else:
			_send(it)
	return out


# ---------------------------------------------------------------- what flies

func _send(it: Dictionary) -> void:
	it["gone"] = true
	if g.roams:
		sent.append(it)
	var held := _mesh_of(it["tw"])
	if held.is_empty():
		return
	# out of the street's own mesh: its corners all drawn together to one point
	var mesh: ArrayMesh = held[0]
	var off: int = held[1]
	var n: int = int(it["v1"]) - int(it["v0"])
	if n <= 0:
		return
	var none := PackedByteArray()
	none.resize(n * 8)
	mesh.surface_update_vertex_region(0, (int(it["v0"]) + off) * 8, none)
	for e: Array in it.get("also", []):  # (what hung from it goes too)
		none.resize((int(e[1]) - int(e[0])) * 8)
		mesh.surface_update_vertex_region(0, (int(e[0]) + off) * 8, none)
	if it.has("then"):
		(it["then"] as Callable).call()
	_launch(it)


## The mesh a thing's points are in, and where they start in it: its own, or the patch it was joined into
## (towers.gd MERGE). Empty when there is none.
func _mesh_of(tw: Dictionary) -> Array:
	if not tw.has("ready"):
		return []
	if tw.has("merged"):
		var mi: Variant = tw.get("merged_in")
		if is_instance_valid(mi) and (mi as MeshInstance2D).mesh is ArrayMesh:
			return [(mi as MeshInstance2D).mesh, int(tw.get("merged_at", 0))]
		return []
	if not is_instance_valid(tw["node"]) or (tw["node"] as Node).get_child_count() == 0:
		return []
	return [((tw["node"] as Node).get_child(0) as MeshInstance2D).mesh, 0]


## All that was knocked over where it stood before: each drawn again as it was (the same seed), into the street's own mesh.
## Returns the people who were hit, to stand again.
func put_back() -> Array:
	while not bodies.is_empty():
		_drop(bodies.size() - 1)
	dolls.clear()
	low_dolls.queue_redraw()
	air_dolls.queue_redraw()
	for it: Dictionary in sent:
		it.erase("gone")
		var held := _mesh_of(it["tw"])
		if held.is_empty():
			continue
		rng.seed = int(it["seed"])
		var pen := Ink.new(g.depth, {}, rng)
		draw_one(pen, it["jb"])
		if pen.v.size() == int(it["v1"]) - int(it["v0"]):
			(held[0] as ArrayMesh).surface_update_vertex_region(0, (int(it["v0"]) + int(held[1])) * 8, pen.v.to_byte_array())
	rng.randomize()
	sent.clear()
	var who := hurt
	hurt = []
	return who


## A stack of tyres that is only drawn flat on the road (inks.gd): whether the car has hit it; if so, off it goes.
func tyres(p: Vector2, end_len: float) -> bool:
	if not g.on_upper.is_empty() or p.distance_squared_to(g.pos) > 3600.0:
		return false
	_car_at()
	var r := Vector2(8, 8)
	var foot := PackedVector2Array([p - r, p + Vector2(r.x, -r.y), p + r, p + Vector2(-r.x, r.y)])
	if apart(foot, car) == Vector2.ZERO:
		return false
	_launch({"foot": foot, "h": 14.0, "end_len": end_len, "jb": ["prop", p, 34.0, Ink.THINGS, Ink.TYRES, Color(0.6, 0.6, 0.64)], "seed": randi(), "tree": false})
	return true


func _launch(it: Dictionary) -> Dictionary:
	# drawn again (the same strokes: the same seed), as a mesh of its own
	var jb: Array = it["jb"]
	var prop: bool = it.has("tree")
	rng.seed = int(it["seed"])
	var pen := Ink.new(g.depth, {}, rng)
	draw_one(pen, jb)
	rng.randomize()
	if pen.v.size() < 3:
		return {}
	var foot: PackedVector2Array = it["foot"]
	var mid := (foot[0] + foot[2]) * 0.5
	var level: bool = jb[-1] is String and jb[-1] == "level"
	var gh: float = 0.0 if level else g.depth.height_at(mid)
	var b := {"level": level, "p": Vector3.ZERO, "v": Vector3.ZERO, "w": Vector3.ZERO, "b": Basis.IDENTITY, "gh": gh, "hit": g.clock, "still": 0.0, "asleep": false, "flat": Vector3.ZERO, "end_len": it["end_len"], "born": g.clock, "h": it["h"]}
	var pts := PackedVector3Array()
	var com: Vector3
	var size3: Vector3
	if prop:  # a picture facing the eye: it turns in its own plane
		var size: float = jb[2]
		var x := Vector3(Ink.across.x, Ink.across.y, 0.0)
		var y := Vector3(Ink.away.x * Ink.lean.x, Ink.away.y * Ink.lean.x, Ink.lean.y)
		var base := Vector3(mid.x, mid.y, gh)
		b["flat"] = x.cross(y).normalized()
		if it["tree"]:
			com = base + y * size * 0.4
			for q: Vector2 in [Vector2(-0.05, 0.0), Vector2(0.05, 0.0), Vector2(-0.3, 0.45), Vector2(0.3, 0.45), Vector2(-0.24, 0.72), Vector2(0.24, 0.72), Vector2(0.0, 0.88)]:
				pts.append(base + (x * q.x + y * q.y) * size - com)
		else:
			com = base + y * size * 0.24
			for q: Vector2 in [Vector2(-0.26, 0.0), Vector2(0.26, 0.0), Vector2(-0.28, 0.3), Vector2(0.28, 0.3), Vector2(-0.18, 0.5), Vector2(0.18, 0.5)]:
				pts.append(base + (x * q.x + y * q.y) * size - com)
		size3 = Vector3.ONE * size * (0.55 if it["tree"] else 0.4)
	else:
		var u := (foot[1] - foot[0]).normalized()
		var v := (foot[3] - foot[0]).normalized()
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for k in pen.v.size():
			var q: Vector2 = pen.v[k] - mid
			var c := Vector3(q.dot(u), q.dot(v), pen.cu[k * 4] - gh)
			lo = lo.min(c)
			hi = hi.max(c)
		size3 = (hi - lo).max(Vector3(3.0, 3.0, 3.0))
		com = Vector3(mid.x, mid.y, gh) + _out((lo + hi) * 0.5, u, v)
		com.z = gh + lo.z + (hi.z - lo.z) * 0.44
		for k in 8:
			pts.append(Vector3(mid.x, mid.y, gh) + _out(Vector3(hi.x if k & 1 else lo.x, hi.y if k & 2 else lo.y, hi.z if k & 4 else lo.z), u, v) - com)
	b["pts"] = pts
	b["wide"] = clampf(float(jb[2]) * 0.3 if prop else minf(size3.x, size3.y) * 0.6 + size3.z * 0.12, 4.0, 22.0)
	b["p"] = com
	var s2 := size3 * size3 / 12.0
	b["ease"] = 1.0 / maxf(6.0, (s2.x + s2.y + s2.z) * 0.6)  # (how readily it turns, for its weight)
	var m: ShaderMaterial = mats.pop_back() if not mats.is_empty() else _new_mat()
	live.append(m)
	g.depth.mats.append(m)
	m.set_shader_parameter("com", com)
	b["mat"] = m
	var node := Node2D.new()
	air.add_child(node)
	pen.build(node, m)
	b["node"] = node
	_place(b)
	if bodies.size() >= max_bodies:  # the one furthest off gives way
		var far := 0
		for k in bodies.size():
			if Vector2(bodies[k]["p"].x, bodies[k]["p"].y).distance_squared_to(g.pos) > Vector2(bodies[far]["p"].x, bodies[far]["p"].y).distance_squared_to(g.pos):
				far = k
		_drop(far)
	bodies.append(b)
	_shove(b, 1.0)
	var heavy := clampf(float(it["h"]) / 55.0, 0.1, 1.0) if not prop or it["tree"] else 0.15
	if it.has("light"):
		heavy = 0.07
	g.speed *= 1.0 - 0.15 * heavy
	g.slip_v += randf_range(-1.0, 1.0) * heavy * 0.9
	g.jolt_t = g.clock
	g.jolt_k = 0.15 + 0.3 * heavy
	_say(heavy, it.get("mat", "wood"), Vector2(com.x, com.y))
	for k in 3 + int(heavy * 4.0):  # bits of it
		g.flakes.append({"p": mid, "v": Vector2.from_angle(g.vdir + randf_range(-1.1, 1.1)) * g.speed * randf_range(0.2, 0.9), "t": g.clock, "a": randf() * TAU, "s": randf_range(2.0, 4.0)})
	return b


static func _out(c: Vector3, u: Vector2, v: Vector2) -> Vector3:
	var q := u * c.x + v * c.y
	return Vector3(q.x, q.y, c.z)


## One standing thing, drawn with `pen` (street.gd draws them all through this).
static func draw_one(pen: RefCounted, jb: Array) -> void:
	var level: bool = jb[-1] is String and jb[-1] == "level"  # (on the pit's or the car park's own flat ground)
	if level and not String(jb[0]).ends_with("prop"):
		pen.level_at(0.0)
		(jb[3] as Callable).call(pen)
		return
	if String(jb[0]).ends_with("prop"):
		pen.level_at(0.0 if level else pen.depth.height_at(jb[1]))
		pen.sprite(jb[1], 0.0, float(jb[2]), int(jb[3]), int(jb[4]), jb[5])
		return
	var q: PackedVector2Array = jb[1]
	var long := q[0].distance_to(q[1])
	var wide := q[0].distance_to(q[3])
	if long > 0.5 and wide > 0.5:
		pen.lot({"o": q[0], "u": (q[1] - q[0]) / long, "n": (q[3] - q[0]) / wide, "w": long, "d": wide})
	else:
		pen.level_at(pen.depth.height_at(q[0]))
	(jb[3] as Callable).call(pen)


func _new_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_meta("own", true)
	for k: String in ["ink", "strength", "turn", "pitch", "spread", "focus", "cam_h", "cam_d"]:
		var was: Variant = base.get_shader_parameter(k)
		if was != null:
			m.set_shader_parameter(k, was)
	return m


func _drop(k: int) -> void:
	var b: Dictionary = bodies[k]
	(b["node"] as Node).queue_free()
	g.depth.mats.erase(b["mat"])
	live.erase(b["mat"])
	mats.append(b["mat"])
	bodies.remove_at(k)


## The bumper's push: low down, so that a tall thing's foot is swept away and its top comes back over the car.
func _shove(b: Dictionary, k: float) -> void:
	b["hit"] = g.clock
	b["asleep"] = false
	b["still"] = 0.0
	if (b["node"] as Node).get_parent() != air:
		(b["node"] as Node).reparent(air, false)
	var p: Vector3 = b["p"]
	var dir := Vector2.from_angle(g.vdir)
	var side: Vector2 = (Vector2(p.x, p.y) - g.pos)
	side = (side - dir * side.dot(dir)) / 18.0
	var aside := side.limit_length(1.0) * 0.35
	if k < 1.0:  # (caught up with: thrown out to one side, never carried along on the bonnet)
		aside = dir.orthogonal() * (signf(side.dot(dir.orthogonal())) if side.length() > 0.15 else (1.0 if randf() < 0.5 else -1.0)) * 1.3
	var want := (dir + aside).normalized() * maxf(40.0, g.speed) * randf_range(1.0, 1.2) * k
	var at := Vector3(0.0, 0.0, minf(0.0, float(b["gh"]) + 8.0 - p.z))  # (from its middle to the bumper's height)
	var push := Vector3(want.x, want.y, want.length() * randf_range(0.16, 0.3)) - (b["v"] as Vector3)
	var n := push.normalized()
	var ease_: float = b["ease"]
	var j := push.length() / (1.0 + (at.cross(n) * ease_).cross(at).dot(n))
	b["v"] += n * j
	b["w"] += at.cross(n * j) * ease_ + Vector3(0, 0, randf_range(-2.5, 2.5)) * k
	_keep_flat(b)
	b["w"] = (b["w"] as Vector3).limit_length(11.0)


func _keep_flat(b: Dictionary) -> void:
	var f: Vector3 = b["flat"]
	if f != Vector3.ZERO:
		var turn := f * (b["w"] as Vector3).dot(f)
		if turn.length() < 4.5 and b["v"].length() > 80.0 and g.clock - float(b["hit"]) < 0.02:  # (hit from behind or before: it still falls to one side)
			turn = f * randf_range(4.5, 8.0) * (1.0 if randf() < 0.5 else -1.0)
		b["w"] = turn


func _place(b: Dictionary) -> void:
	var m: ShaderMaterial = b["mat"]
	m.set_shader_parameter("rot", b["b"])
	m.set_shader_parameter("at3", b["p"])


func _say(heavy: float, mat: String, at: Vector2) -> void:
	if g.clock - said < 0.09:
		return
	said = g.clock
	g.hit_sound(mat, at, heavy)
	Game.vibrate(int(lerpf(10.0, 28.0, heavy)))


func step(delta: float) -> void:
	if bodies.is_empty() and dolls.is_empty():
		return
	var behind: float = g.lens[0] - 300.0 if g.lens.size() > 0 else -INF
	for k in range(bodies.size() - 1, -1, -1):
		var b: Dictionary = bodies[k]
		if float(b["end_len"]) < behind:
			_drop(k)
		elif not b["asleep"]:
			if not b["level"]:
				b["gh"] = g.depth.height_at(Vector2(b["p"].x, b["p"].y))
			_off_walls(b)
	left = minf(left + delta, 0.05)
	var n := int(left / H)
	left -= n * H
	var shades := false
	for b: Dictionary in bodies:
		if b["asleep"]:
			continue
		shades = true
		for k in n:
			_fall(b)
		_place(b)
		if b["asleep"]:
			(b["node"] as Node).reparent(low, false)
	if shades:
		low_dolls.queue_redraw()
	var lively := false
	for k in range(dolls.size() - 1, -1, -1):
		var d: Dictionary = dolls[k]
		if float(d["end_len"]) < behind:
			dolls.remove_at(k)
			low_dolls.queue_redraw()
		elif not d["asleep"]:
			lively = true
			_doll_walls(d)
			for q in n:
				_flop(d)
			if d["asleep"]:
				low_dolls.queue_redraw()
				air_dolls.queue_redraw()
	if lively:
		air_dolls.queue_redraw()


## One step of a body: it falls, turns, and each of its corners that reaches the ground is pushed back and dragged.
func _fall(b: Dictionary) -> void:
	var v: Vector3 = b["v"]
	var w: Vector3 = b["w"]
	var p: Vector3 = b["p"]
	var turn: Basis = b["b"]
	var ease_: float = b["ease"]
	var gh: float = b["gh"]
	v.z -= G * H
	v *= 1.0 - 0.25 * H
	w *= 1.0 - 0.3 * H
	p += v * H
	var rate := w.length()
	if rate > 0.001:
		turn = (Basis(w / rate, rate * H) * turn).orthonormalized()
	var deep := 0.0
	var down := 0
	for q: Vector3 in b["pts"]:
		var r := turn * q
		var z := p.z + r.z - gh
		if z >= 0.0:
			continue
		down += 1
		deep = minf(deep, z)
		var pv := v + w.cross(r)
		if pv.z < 0.0:
			var arm := Vector3(r.y, -r.x, 0.0)  # r x up
			var j := -pv.z * (1.28 if pv.z < -22.0 else 1.0) / (1.0 + arm.length_squared() * ease_)
			v.z += j
			w += arm * j * ease_
			var slide := Vector3(pv.x, pv.y, 0.0)
			var fast := slide.length()
			if fast > 0.01:
				var t := -slide / fast
				var rt := r.cross(t)
				var f := minf(fast / (1.0 + rt.length_squared() * ease_), j * 0.55 + 0.4)
				v += t * f
				w += rt * f * ease_
	if down > 0:
		p.z -= deep * 0.35
		w *= 1.0 - 2.2 * H
		var flat: Vector3 = b["flat"]
		if flat != Vector3.ZERO:
			w = flat * w.dot(flat)
		if v.length_squared() < 90.0 and w.length_squared() < 0.25:
			b["still"] = float(b["still"]) + H
			if float(b["still"]) > 0.35:
				b["asleep"] = true
		else:
			b["still"] = 0.0
	b["v"] = v
	b["w"] = w
	b["p"] = p
	b["b"] = turn


## Flung against a wall, it comes back off it.
func _off_walls(b: Dictionary) -> void:
	var at := Vector2(b["p"].x, b["p"].y)
	for it: Dictionary in _around(at, 4.0):
		if not it["solid"] or (b["p"] as Vector3).z - float(b["gh"]) > float(it["h"]) or not (it["box"] as Rect2).has_point(at):
			continue
		var r := Vector2(3, 3)
		var way := apart(PackedVector2Array([at - r, at + Vector2(r.x, -r.y), at + r, at + Vector2(-r.x, r.y)]), it["foot"])
		if way == Vector2.ZERO:
			continue
		var n := way.normalized()
		b["p"] += Vector3(way.x, way.y, 0.0)
		var v := Vector2(b["v"].x, b["v"].y)
		if v.dot(n) < 0.0:
			v -= n * v.dot(n) * 1.35
			v *= 0.75
			b["v"] = Vector3(v.x, v.y, b["v"].z)
			b["w"] *= 0.7


func _doll_walls(d: Dictionary) -> void:
	var hip: Vector3 = d["now"][HIP]
	var at := Vector2(hip.x, hip.y)
	var r := Vector2(5, 5)
	for it: Dictionary in _around(at, 6.0):
		if not it["solid"] or hip.z > float(it["h"]):
			continue
		var way := apart(PackedVector2Array([at - r, at + Vector2(r.x, -r.y), at + r, at + Vector2(-r.x, r.y)]), it["foot"])
		if way == Vector2.ZERO:
			continue
		var n := way.normalized()
		var now: PackedVector3Array = d["now"]
		var was: PackedVector3Array = d["was"]
		for k in now.size():  # (stopped dead against it, and dropped)
			var v := (now[k] - was[k])
			var into := v.x * n.x + v.y * n.y
			if into < 0.0:
				v -= Vector3(n.x, n.y, 0.0) * into * 1.2
			now[k] += Vector3(way.x, way.y, 0.0)
			was[k] = now[k] - Vector3(v.x * 0.6, v.y * 0.6, v.z)
		d["now"] = now
		d["was"] = was


# ---------------------------------------------------------------- people

const HEAD := 0
const NECK := 1
const HIP := 2
## A person's joints, standing: across, up (px). Then what holds which to which.
const JOINTS := [Vector2(0, 16.6), Vector2(0, 13.0), Vector2(0, 7.6), Vector2(-1.5, 3.8), Vector2(1.5, 3.8), Vector2(-2.4, 0.0), Vector2(2.4, 0.0), Vector2(-2.7, 10.6), Vector2(2.7, 10.6), Vector2(-3.8, 7.8), Vector2(3.8, 7.8)]
const BONES := [[0, 1], [1, 2], [2, 3], [2, 4], [3, 5], [4, 6], [1, 7], [1, 8], [7, 9], [8, 10], [0, 2]]
const APART := [[1, 3, 5.5], [1, 4, 5.5], [5, 6, 1.5], [2, 5, 3.5], [2, 6, 3.5], [3, 4, 1.2]]  # (joints that never fold closer than this)


## Whether the car has hit the person at p (spectators.gd asks for anyone right beside it); if so they're a doll now.
func person(p: Dictionary) -> bool:
	if not g.on_upper.is_empty() or g.speed < 25.0 or g.state == "home":
		return false
	_car_at()
	var at: Vector2 = p["p"]
	var r := Vector2(3, 3)
	if apart(PackedVector2Array([at - r, at + Vector2(r.x, -r.y), at + r, at + Vector2(-r.x, r.y)]), car) == Vector2.ZERO:
		return false
	var size: float = 0.75 if (p["segs"] as PackedVector2Array).size() > 0 and _tall(p["segs"]) < 15.5 else 1.0
	var x := Vector3(1, 0, 0).rotated(Vector3(0, 0, 1), g.cam_rot)
	var y := Vector3(0, 1, 0).rotated(Vector3(0, 0, 1), g.cam_rot)
	var now := PackedVector3Array()
	var was := PackedVector3Array()
	var dir := Vector2.from_angle(g.vdir)
	var aside: Vector2 = at - g.pos
	aside = (aside - dir * aside.dot(dir)) / 18.0
	var go: Vector2 = (dir + aside.limit_length(1.0) * 0.45).normalized() * maxf(60.0, g.speed)
	var up: float = g.speed * randf_range(0.16, 0.26) + 15.0
	for k in JOINTS.size():
		var j: Vector2 = JOINTS[k] * size
		var q := Vector3(at.x, at.y, 0.0) + x * j.x + y * randf_range(-0.8, 0.8) + Vector3(0, 0, j.y)
		# the bumper takes the legs; the rest of them is still where it was, and follows over the bonnet
		var share := lerpf(0.95, 0.3, smoothstep(2.0, 15.0, j.y)) * randf_range(0.9, 1.1)
		var v := Vector3(go.x * share, go.y * share, up)
		now.append(q)
		was.append(q - v * H)
	if dolls.size() >= MAX_DOLLS:
		dolls.pop_front()
		low_dolls.queue_redraw()
	dolls.append({"now": now, "was": was, "size": size, "asleep": false, "still": 0.0, "t": 0.0, "end_len": float(p["len"]), "shirt": int(float(p["rate"]) * 100.0)})
	g.speed *= 0.97
	_say(0.3, "person", at)
	g.say("oof", at, 0.0, true)
	if g.roams:
		hurt.append(p)
	return true


static func _tall(segs: PackedVector2Array) -> float:
	var top := 0.0
	for q in segs:
		top = minf(top, q.y)
	return -top


func _flop(d: Dictionary) -> void:
	var now: PackedVector3Array = d["now"]
	var was: PackedVector3Array = d["was"]
	var size: float = d["size"]
	d["t"] = float(d["t"]) + H
	var moved := 0.0
	var dir := Vector2.from_angle(g.heading)
	var hl: float = g.hd["CAR_LEN"] * 0.46
	var hw: float = g.hd["CAR_R"] * 0.8
	for k in now.size():
		var p := now[k]
		var v := (p - was[k]) * 0.999
		v.z -= G * H * H
		if p.z <= 0.01:  # on the ground: it drags
			v.x *= 0.955
			v.y *= 0.955
		was[k] = p
		p += v
		if p.z < 0.0:
			p.z = 0.0
			was[k].z = minf(0.0, v.z * 0.22)  # (hardly a bounce)
		var o: Vector2 = Vector2(p.x, p.y) - g.pos  # over the car, not through it
		var along: float = o.dot(dir)
		if absf(along) < hl and absf(o.dot(dir.orthogonal())) < hw:
			var roof := lerpf(8.0, 14.0, smoothstep(hl, hl * 0.2, absf(along)))
			if p.z < roof:
				p.z = minf(roof, p.z + 2.0)
		now[k] = p
		moved = maxf(moved, v.length_squared())
	for it in 3:
		for k in BONES.size():
			var a: int = BONES[k][0]
			var b: int = BONES[k][1]
			var want: float = (JOINTS[a] as Vector2).distance_to(JOINTS[b]) * size
			var gap := now[b] - now[a]
			var l := maxf(0.01, gap.length())
			var fix := gap * (0.5 * (l - want) / l) * (0.35 if k == 10 else 1.0)  # (the neck gives a little)
			now[a] += fix
			now[b] -= fix
		for e: Array in APART:
			var gap := now[e[1]] - now[e[0]]
			var l := maxf(0.01, gap.length())
			var least: float = e[2] * size
			if l < least:
				var fix := gap * (0.5 * (least - l) / l)
				now[e[0]] -= fix
				now[e[1]] += fix
	d["now"] = now
	d["was"] = was
	d["still"] = float(d["still"]) + H if moved < pow(9.0 * H, 2.0) else 0.0
	if float(d["still"]) > 0.3 or float(d["t"]) > 6.0:
		d["asleep"] = true


func _draw_dolls(n: Node2D, flying: bool) -> void:
	var up: Vector2 = Vector2.UP.rotated(g.cam_rot)
	if not flying:  # the shadows of what is in the air: wider and fainter the higher it is
		for b: Dictionary in bodies:
			var high: float = (b["p"] as Vector3).z - float(b["gh"])
			var r: float = b["wide"] * (1.0 + high * 0.012)
			n.draw_set_transform(Vector2(b["p"].x, b["p"].y), g.cam_rot, Vector2(1.0, 0.75))
			n.draw_circle(Vector2.ZERO, r, Color(0.12, 0.12, 0.16, 0.13 / (1.0 + high * 0.03)))
		n.draw_set_transform(Vector2.ZERO)
	var lines := PackedVector2Array()
	for d: Dictionary in dolls:
		if d["asleep"] == flying:
			continue
		var q := PackedVector2Array()
		for p: Vector3 in d["now"]:
			q.append(Vector2(p.x, p.y) + up * p.z)
		var size: float = d["size"]
		if flying:
			var m: Vector3 = d["now"][HIP]
			n.draw_circle(Vector2(m.x, m.y), 5.0 * size, Color(0.12, 0.12, 0.16, 0.12))
		var spine := (q[NECK] - q[HIP])
		var wide := spine.orthogonal().normalized() * 3.0 * size
		n.draw_colored_polygon(PackedVector2Array([q[NECK] + wide * 0.8, q[NECK] - wide * 0.8, q[HIP] - wide - spine * 0.1, q[HIP] + wide - spine * 0.1]) if spine.length() > 1.5 else PackedVector2Array([q[HIP] + Vector2(-3, -2), q[HIP] + Vector2(3, -2), q[HIP] + Vector2(3, 2), q[HIP] + Vector2(-3, 2)]), Brush.SHIRTS[int(d["shirt"]) % Brush.SHIRTS.size()])
		for k in 10:
			lines.append(q[BONES[k][0]])
			lines.append(q[BONES[k][1]])
		var h := q[HEAD]
		n.draw_circle(h, 2.7 * size, Color(0.99, 0.985, 0.97))
		for k in 8:
			lines.append(h + Vector2.from_angle(TAU * k / 8.0) * 2.8 * size)
			lines.append(h + Vector2.from_angle(TAU * (k + 1) / 8.0) * 2.8 * size)
	if not lines.is_empty():
		n.draw_multiline(lines, Color(Brush.INK, 0.95), 1.5)
