extends "res://scripts/city_land.gd"
## The parking lot of a shopping mall on a busy day, and all that is in front of it: the parking bays, the garden, the funfair, the burger place,
## the fuel station, the market. The plan: docs/car_park/mall_plan.png. North is up the page; the camera sees the south and
## the west sides of whatever stands. What drives about is mall_map.gd's.

const Cars = preload("res://scripts/traffic_kit.gd")
## The lap: corner points and their radius, as the city's.
const ROUTE := [[250, 260, 190], [1120, 260, 190], [1120, 900, 190], [1900, 900, 190], [1900, 300, 179], [2260, 300, 179], [2260, 1250, 190], [3560, 1250, 200], [3560, 420, 190], [3960, 420, 190], [3960, -220, 185], [3560, -220, 185],
	[3560, -1150, 200], [2650, -1150, 190], [2650, -1570, 195], [1950, -1570, 195], [1950, -1150, 190], [910, -1150, 190], [910, -1570, 195], [90, -1570, 195], [90, -1150, 190], [-760, -1150, 200], [-760, -100, 190], [-1180, -100, 195], [-1180, 620, 195],
	[-760, 620, 190], [-760, 1500, 190], [-1180, 1500, 195], [-1180, 2250, 195], [-760, 2250, 190], [-760, 3500, 200], [500, 3500, 190], [500, 3930, 195], [1250, 3930, 195], [1250, 3500, 190], [2800, 3500, 200],
	[2800, 2350, 200], [1650, 2350, 190], [1650, 1600, 190], [950, 1600, 190], [950, 2350, 190], [250, 2350, 200]]
const LINE := Vector2(250, 1500)  # where it starts
const WAY_IN := 1310.0  # the way in from the street
const STREET := 2900.0  # the middle of that street
const BAY := 46.0
const DEEP := 88.0
const RED := Color(0.86, 0.27, 0.24)
const BLUE := Color(0.3, 0.5, 0.8)
const NAVY := Color(0.13, 0.2, 0.36)
const GOLD := Color(0.96, 0.76, 0.26)
const LEAF := Color(0.4, 0.62, 0.4)
const CREAM := Color(0.95, 0.89, 0.78)
const ROSE := Color(0.93, 0.62, 0.55)
const TEAL := Color(0.4, 0.66, 0.66)
const GREY := Color(0.72, 0.74, 0.77)
const GLASSY := Color(0.62, 0.8, 0.9)
const LIT := Color(0.99, 0.87, 0.52)
const SAND := Color(0.83, 0.79, 0.72)  # flat roofs: gravel,
const STONE := Color(0.73, 0.73, 0.74)  # felt,
const SLATE := Color(0.56, 0.59, 0.64)  # and dark felt
const COPE := Color(0.95, 0.93, 0.88)  # the edge round them

var chance := RandomNumberGenerator.new()  # which cars stand where: another lot each time
var open_bays: Array = []  # those beside the lap, for the cars that come and go: {at, ang, k}
var flocks: Array = []  # where the pigeons sit
var kerb_in: Array = []  # where the ground by the lap may begin: inside it,
var kerb_out := PackedVector2Array()  # and outside this
var paved: Array = []  # every piece of paving by its outline (_pave)
var isles: Array = []  # and every planted island (_island)
var full := 0  # how many cars are parked
var wheels: Array = []  # the big wheel's own material (mall_map.gd turns it)
var spins: Array = []  # what turns round by itself: [its node, how fast]
var moving: Array = []  # what else moves (mall_map.gd _draw_moving)


func _lay() -> void:
	rng.seed = 5
	st.rng.seed = 5
	chance.randomize()
	way = _route(ROUTE, 14.0, LINE)
	var ring := PackedVector2Array()
	for k in range(0, way.size(), 2):
		ring.append(way[k])
	out_lap = _largest(Geometry2D.offset_polygon(ring, ROAD, Geometry2D.JOIN_ROUND))
	in_lap = Geometry2D.offset_polygon(ring, -ROAD, Geometry2D.JOIN_ROUND)
	_find_bends()
	kerb_in = Geometry2D.offset_polygon(ring, -(ROAD + 13.0), Geometry2D.JOIN_ROUND)
	kerb_out = _largest(Geometry2D.offset_polygon(ring, ROAD + 13.0, Geometry2D.JOIN_ROUND))


## A piece of ground kept clear of the road: cut along the road's own curve wherever it would reach into it, and what
## corners it has left made round.
func _clear(p: PackedVector2Array, soft := 34.0) -> PackedVector2Array:
	var left: Array = Geometry2D.clip_polygons(p, kerb_out)
	for q: PackedVector2Array in kerb_in:
		left.append_array(Geometry2D.intersect_polygons(p, q))
	var most := _largest(left)
	if soft > 0.0 and most.size() > 2:
		var small := _largest(Geometry2D.offset_polygon(most, -soft, Geometry2D.JOIN_ROUND))
		if small.size() > 2:
			return _largest(Geometry2D.offset_polygon(small, soft, Geometry2D.JOIN_ROUND))
	return most


## Paving with a kerb round it: the stone's outer line, and its inner one.
func _pave(_jobs: Array, p: PackedVector2Array, col: Color, soft := 34.0, over := Color(0, 0, 0, 0)) -> PackedVector2Array:
	var q := _clear(p, soft)
	if q.size() < 3:
		return q
	paved.append(q)
	var base: Array = [["fill", q, col]]  # (handed on by itself, at once: all that lies on it is painted after it)
	var inner := _largest(Geometry2D.offset_polygon(q, -5.5, Geometry2D.JOIN_ROUND))
	if over.a > 0.0 and inner.size() > 2:
		base.append(["fill", inner, over])
	base.append(["poly_c", q + PackedVector2Array([q[0]]), 2.0, Color(Kit.PENCIL, 0.85)])
	if inner.size() > 2:
		base.append(["poly_c", inner + PackedVector2Array([inner[0]]), 0.9, Color(Kit.PENCIL, 0.45)])
	_put(base)
	return q


func start() -> void:
	if g.get("night") != null:  # (its roads are painted blue: they are no water, and mirror nothing until they are wet)
		g.night.mat.set_shader_parameter("sea", 0.0)
	todo = [_tarmac.bind(0), _tarmac.bind(1), _tarmac.bind(2), _tarmac.bind(3), _lap_wash, _paint_road, _wear, _outskirts, _mall, _entrance, _super, _field_a, _field_s, _field_d, _edges_w, _edges_e, _market_row, _fuel, _burger, _way_in, _rank, _plaza, _garden, _fair, _deck, _greenhouse, _median, _walls, _lamps, _rubber, _signs, _lap_paint]
	all = todo.size()


func _surfaces() -> Array:
	return []


func _beside(k: int, side: float, off := 17.0) -> Vector2:
	var p := _at(k) + _dir(k).orthogonal() * side * (ROAD + off)
	return p if not on_lap(p) else Vector2.INF


# ---------------------------------------------------------------- the ground

## What is laid with tarmac (lot_land.gd).
func _ground_lots() -> Array:
	return []


## Where people cross the road.
func _crossings() -> Array:
	return [Vector2(1120, 560), Vector2(1900, 600), Vector2(1500, 900), Vector2(2260, 820)]


func _outskirts() -> void:
	pass


func _walls() -> void:
	pass


## Speed (docs/perf-60fps-plan.md): so many of its squares each way are one piece (one draw each was 60 to 100 a frame).
const PIECE := 3


## The tarmac, in pieces that are drawn when near.
func _tarmac(part_: int, lots := _ground_lots(), tint := Color(0.87, 0.88, 0.91)) -> void:
	var tex: Texture2D = load("res://art/ink/tarmac.png")
	var box := _bounds(lots[0])
	for q: PackedVector2Array in lots:
		box = box.merge(_bounds(q))
	var y0 := floori(box.position.y / 300.0)
	var y1 := ceili(box.end.y / 300.0)
	var pieces := {}  # Vector2i -> [its points, their places in the picture, its triangles]
	for y in range(y0 + (y1 - y0) * part_ / 4, y0 + (y1 - y0) * (part_ + 1) / 4):
		for x in range(floori(box.position.x / 300.0), ceili(box.end.x / 300.0)):
			var key := Vector2i(floori(x / float(PIECE)), floori(y / float(PIECE)))
			var held_: Array = pieces.get(key, [PackedVector2Array(), PackedVector2Array(), PackedInt32Array()])
			var pts: PackedVector2Array = held_[0]
			var uv: PackedVector2Array = held_[1]
			var tri: PackedInt32Array = held_[2]
			var tile := _box(x * 300.0, y * 300.0, x * 300.0 + 300.0, y * 300.0 + 300.0)
			for lot: PackedVector2Array in lots:
				var held := Geometry2D.intersect_polygons(tile, lot)
				if held.is_empty():
					continue
				var whole := held.size() == 1 and _area(held[0]) > 89990.0
				for c in 9:  # (small, so that the slant bends the picture evenly)
					var o := Vector2(x * 300.0 + (c % 3) * 100.0, y * 300.0 + (c / 3) * 100.0)
					var cell := _box(o.x, o.y, o.x + 100.0, o.y + 100.0)
					for part: PackedVector2Array in ([cell] if whole else Geometry2D.intersect_polygons(cell, lot)):
						var n := pts.size()
						for q in part:
							pts.append(q)
							uv.append(q / 340.0)
						for t in Geometry2D.triangulate_polygon(part):
							tri.append(n + t)
			if not pts.is_empty():
				pieces[key] = [pts, uv, tri]
	for m: Array in pieces.values():
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m[0]
		arr[Mesh.ARRAY_TEX_UV] = m[1]
		arr[Mesh.ARRAY_INDEX] = m[2]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var node := MeshInstance2D.new()
		node.mesh = mesh
		node.texture = tex
		node.modulate = tint
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		g.world.add_child(node)
		g.world.move_child(node, st.layer.get_index())  # (under all that is painted on it)
		edges.append([node, _bounds(m[0])])


## The lines of the lap: its edges, a broken middle, the crossings where people walk over.
func _paint_road() -> void:
	var n := way.size()
	under.resize(n)
	under.fill("")
	for p: Vector2 in _crossings():
		zebras.append(near_way(p))
	for q in n:
		var near := 99
		for z: int in zebras:
			near = mini(near, absi(q - z))
		if near <= 2 or q < 3 or q > n - 2:
			continue
		var u := q * 14.0 / 130.0
		var a := way[q]
		var b := _at(q + 1)
		var va := _dir(q).orthogonal()
		var vb := _dir(q + 1).orthogonal()
		for side: float in [-1.0, 1.0]:
			_quad(q, a + va * side * (ROAD - 8.0), b + vb * side * (ROAD - 8.0), b + vb * side * (ROAD - 4.5), a + va * side * (ROAD - 4.5), u, u + 0.108, Color(WHITE, 0.75), Color(WHITE, 0.75))
		if q % 8 < 3:
			_quad(q, a - va * 2.2, b - vb * 2.2, b + vb * 2.2, a + va * 2.2, u, u + 0.108, Color(YELLOW, 0.9), Color(YELLOW, 0.9))
	for z: int in zebras:
		var c := way[z]
		var u := _dir(z)
		var v := u.orthogonal()
		var x := -ROAD + 13.0
		while x < ROAD - 10.0:
			_bar(z, c - u * 25.0 + v * x, c + u * 25.0 + v * x, 11.0, Color(WHITE, 0.95))
			x += 20.6
	_paint_out()


## Words on the ground, along u.
func _ground_text(jobs: Array, text: String, at: Vector2, u: Vector2, size: float, col: Color, wide := 2.4) -> void:
	var v := u.orthogonal()
	var x := -(text.length() * 0.86 - 0.24) * 0.5
	for ch in text:
		for part: Array in STROKES.get(ch, []):
			var p := PackedVector2Array()
			for k in range(0, part.size(), 2):
				p.append(at + u * (x + float(part[k])) * size + v * (float(part[k + 1]) - 0.5) * size)
			jobs.append(["poly_c", p, wide, col])
		x += 0.86


# ---------------------------------------------------------------- bays and who stands in them

## A row of bays from o along u, each open towards v. `how`: "live" (beside the lap: some are kept for the cars that come and
## go), "some" (how many are taken, 0 to 1), "first" (bays with a mark of their own, from the first on), "name" (its letter).
func _bays(jobs: Array, o: Vector2, u: Vector2, v: Vector2, n: int, how := {}) -> void:
	var line := Color(0.99, 0.985, 0.97, 0.85)
	var dry: Array = []  # (none that would reach into the road)
	for k in n:
		var at := o + u * (k + 0.5) * BAY + v * DEEP * 0.5
		var ok := off_lap(at) > 170.0
		if not ok:
			ok = true
			for e: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
				ok = ok and off_lap(at + u * e.x * BAY + v * e.y * DEEP) > ROAD + 2.0
		dry.append(ok)
		if ok:
			for e in 2:
				if e == 1 or k == 0 or not dry[k - 1]:
					jobs.append(["poly_c", PackedVector2Array([o + u * (k + e) * BAY, o + u * (k + e) * BAY + v * DEEP]), 2.6, line])
			jobs.append(["poly_c", PackedVector2Array([o + u * k * BAY, o + u * (k + 1) * BAY]), 2.6, line])
	var marks: Array = how.get("first", [])
	for k in n:
		if not dry[k]:
			continue
		var at := o + u * (k + 0.5) * BAY + v * DEEP * 0.5
		var mark: String = marks[k] if k < marks.size() else ""
		if mark != "":
			var tint: Color = {"access": BLUE, "family": ROSE, "plug": LEAF}[mark]
			var q := Ink._ob(at, u, BAY * 0.5 - 2.0, DEEP * 0.5 - 2.0)
			jobs.append(["fill", q, Color(tint, 0.55)])
			_mark_of(jobs, mark, at + v * 24.0, u, v)
		if mark == "plug":
			var post := at - v * (DEEP * 0.5 + 5.0)
			Kit.stand(jobs, Ink._ob(post, u, 4.0, 3.0), 22.0, func(pen) -> void:
				pen.small_box(Ink._ob(post, u, 4.0, 3.0), 0.0, 21.0, Ink.PLAIN, WHITE, LEAF, 1.2)
				_flat(pen, post - u * 2.0 - Ink.away * 3.4, post + u * 2.0 - Ink.away * 3.4, 12.0, 17.0, LEAF))
		if how.get("live", false) and mark == "" and k % 3 == 1:
			var near := near_way(at)
			if near > 60 and near < way.size() - 40 and way[near].distance_to(at) < 215.0:
				open_bays.append({"at": at, "ang": (-v).angle(), "k": near})
				continue
		if chance.randf() < float(how.get("some", 0.66)):
			_park_one(jobs, at, (-v).angle() if chance.randf() < 0.78 else v.angle())
	if how.has("name"):  # the letter of the row, on a post at its end
		var post: Vector2 = o - u * 17.0 + v * 8.0
		Kit.stand(jobs, Ink._ob(post, Vector2.RIGHT, 4.0, 4.0), 62.0, func(pen) -> void:
			pen.upright(post, 0.0, 60.0, 1.8, pen.across)
			_flat(pen, post - pen.across * 11.0, post + pen.across * 11.0, 42.0, 63.0, how.get("tint", BLUE))
			_say(pen, how["name"], post - pen.away * 0.6, pen.across, 52.5, 14.0, WHITE))


func _park_one(jobs: Array, at: Vector2, ang: float) -> void:
	var c: Array = Cars.any(chance)
	_car(jobs, c[0], at + Vector2(chance.randf_range(-2.5, 2.5), chance.randf_range(-2.5, 2.5)), ang + (chance.randf_range(-0.03, 0.03) if chance.randf() < 0.85 else chance.randf_range(-0.12, 0.12)), c[1], c[2])


func _car(jobs: Array, kind: String, at: Vector2, ang: float, tint: Color, o := {}) -> void:
	full += 1
	jobs.append(["fill", Cars.foot(kind, at + Kit.SUN * 6.0, ang, 1.0), Color(0.12, 0.12, 0.16, 0.2)])
	Kit.stand(jobs, Cars.foot(kind, at, ang), float(Cars.TALL[kind]), func(pen) -> void: Cars.draw(pen, kind, at, ang, tint, o))
	if kind in ["scooter", "motorbike"]:
		(jobs[-1] as Array).append("loose")


func _mark_of(jobs: Array, mark: String, at: Vector2, u: Vector2, v: Vector2) -> void:
	var c := Color(1, 1, 0.99, 0.95)
	match mark:
		"access":
			jobs.append(["ring", at + v * 1.0, 7.0, 2.0, c])
			jobs.append(["poly_c", PackedVector2Array([at - v * 11.0, at - v * 1.0, at + u * 6.0 - v * 1.0, at + u * 9.0 + v * 7.0]), 2.2, c])
			jobs.append(["disc", at - v * 14.0, 2.6, c])
		"family":
			for e: Array in [[-5.0, 1.0], [5.0, 0.7]]:
				jobs.append(["disc", at + u * float(e[0]) - v * 9.0 * float(e[1]), 3.0 * float(e[1]), c])
				jobs.append(["poly_c", PackedVector2Array([at + u * float(e[0]) - v * 5.0 * float(e[1]), at + u * float(e[0]) + v * 5.0]), 3.0, c])
		"plug":
			jobs.append(["poly_c", PackedVector2Array([at + u * 3.0 - v * 11.0, at - u * 4.0 + v * 1.0, at + u * 4.0 - v * 1.0, at - u * 3.0 + v * 10.0]), 2.4, c])


## A planted island: a kerb, grass, a tree or two and something in flower. From a corner, w by d.
func _island(jobs: Array, x: float, y: float, w: float, d: float, trees := 2) -> void:
	var q := _clear(Kit2._round_rect(Vector2(x + w * 0.5, y + d * 0.5), Vector2.RIGHT, Vector2.DOWN, w * 0.5, d * 0.5, minf(w, d) * 0.45), 0.0)
	if q.size() < 3:
		return
	jobs.append(["fill", q, Color(0.93, 0.92, 0.88, 1.0)])
	isles.append(q)
	var grass := _largest(Geometry2D.offset_polygon(q, -4.0, Geometry2D.JOIN_ROUND))
	if grass.size() > 2:
		jobs.append(["fill", grass, Color(0.56, 0.74, 0.42, 0.6)])
	jobs.append(["poly_c", q + PackedVector2Array([q[0]]), 1.6, Color(Kit.PENCIL, 0.85)])
	for k in trees:
		var at := Vector2(x + w * (0.5 if w < d else (k + 0.5) / trees), y + d * ((k + 0.5) / trees if w < d else 0.5))
		Kit.tree(jobs, at, rng.randf_range(19.0, 25.0), rng, [0, 0, 1, 2, 4][rng.randi() % 5])
	for k in 5:
		var at := Vector2(x + rng.randf_range(0.2, 0.8) * w, y + rng.randf_range(0.12, 0.88) * d)
		jobs.append(["disc", at, rng.randf_range(2.0, 3.4), [Color(0.93, 0.5, 0.56, 0.9), Color(0.98, 0.82, 0.4, 0.9), Color(1, 1, 1, 0.95)][rng.randi() % 3]])


## Two rows back to back, n bays long, an island at either end.
func _double(jobs: Array, x: float, y: float, n: int, name: String, tint: Color, north := {}, south := {}) -> void:
	var w := n * BAY
	var a := {"name": name, "tint": tint}
	a.merge(north)
	_bays(jobs, Vector2(x, y + DEEP), Vector2.RIGHT, Vector2.UP, n, a)
	_bays(jobs, Vector2(x, y + DEEP), Vector2.RIGHT, Vector2.DOWN, n, south)
	_island(jobs, x - 48.0, y + 6.0, 40.0, DEEP * 2.0 - 12.0)
	_island(jobs, x + w + 8.0, y + 6.0, 40.0, DEEP * 2.0 - 12.0)


## Where trolleys are brought back to: a low roof on posts, a row of them pushed together, a few left about.
func _trolleys(jobs: Array, x: float, y: float, many := 6) -> void:
	var c := Vector2(x, y)
	for k in many:
		_trolley(jobs, c + Vector2(-34.0 + k * 11.0, 0), 0.0)
	Kit.stand(jobs, _box(x - 44, y - 16, x + 44, y - 13), 34.0, func(pen) -> void:
		for q: Vector2 in [Vector2(x - 43, y - 15), Vector2(x + 43, y - 15)]:
			pen.upright(q, 0.0, 33.0, 1.6, pen.across)
		pen.line(Vector2(x - 43, y - 15), Vector2(x + 43, y - 15), 10.0, 10.0, 1.2)
		_plate(pen, [Vector2(x - 47, y - 20), Vector2(x + 47, y - 20), Vector2(x + 47, y + 6), Vector2(x - 47, y + 6)], [35.0, 35.0, 31.0, 31.0], Color(0.62, 0.8, 0.9, 0.75), 1.5))


func _trolley(jobs: Array, at: Vector2, ang: float, bags := false) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	Kit.stand(jobs, Ink._ob(at, u, 8.0, 5.0), 15.0, func(pen) -> void:
		var top := [at + u * 9.0 + v * 4.5, at + u * 9.0 - v * 4.5, at - u * 7.0 - v * 5.5, at - u * 7.0 + v * 5.5]
		var low := [at + u * 6.0 + v * 3.5, at + u * 6.0 - v * 3.5, at - u * 5.0 - v * 4.0, at - u * 5.0 + v * 4.0]
		for k in 4:
			pen.stroke(low[k], low[k], 0.0, 7.0, pen.across * 0.8, 0.0, pen.NO_SIDE, Ink.INK, 0.0)
			pen.stroke(low[k], top[k], 7.0, 14.0, pen.across * 0.8, 0.0, pen.NO_SIDE, Color(0.42, 0.46, 0.52), 0.0)
			pen.line(low[k], low[(k + 1) % 4], 7.0, 7.0, 0.8, Color(0.42, 0.46, 0.52), 0.0)
		if bags:
			pen.small_box(Ink._ob(at, u, 5.0, 3.0), 8.0, 15.0, Ink.PLAIN, [GOLD, ROSE, WHITE, LEAF][int(at.x) % 4], WHITE, 0.8)
		for k in 4:
			pen.line(top[k], top[(k + 1) % 4], 14.0, 14.0, 1.0, Color(0.36, 0.4, 0.46), 0.0)
		for k in 2:
			pen.line((top[0] as Vector2).lerp(top[3], (k + 1) / 3.0), (top[1] as Vector2).lerp(top[2], (k + 1) / 3.0), 14.0, 14.0, 0.6, Color(0.42, 0.46, 0.52), 0.0)
		pen.line(top[2], top[3], 15.0, 15.0, 1.8, RED, 0.0))
	(jobs[-1] as Array).append("loose")


# ---------------------------------------------------------------- brushes for what stands

## A patch of solid paint on an upright face, from a to b.
func _flat(pen, a: Vector2, b: Vector2, h0: float, h1: float, col: Color, side := Ink.NO_SIDE) -> void:
	var was: bool = pen.bold
	pen.bold = true
	pen.quad([a, b, b, a], [h0, h0, h1, h1], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0], side)
	pen.bold = was


## A sheet in the air by its four corners, outlined.
func _plate(pen, q: Array, h: Array, col: Color, w := 1.4, pic := Ink.ROOF) -> void:
	pen.quad(q, h, [q[0] / 200.0, q[1] / 200.0, q[2] / 200.0, q[3] / 200.0], pic, col, [0.05, 0.05, 0.05, 0.05])
	for k in 4:
		pen.line(q[k], q[(k + 1) % 4], h[k], h[(k + 1) % 4], w)


## Writing on an upright face, its middle at `at` and `mid` up, along u.
func _say(pen, text: String, at: Vector2, u: Vector2, mid: float, size: float, col: Color, thick := 0.08) -> void:
	var x := -(text.length() * 0.86 - 0.24) * 0.5
	var was: bool = pen.bold
	pen.bold = true
	for ch in text:
		for part: Array in STROKES.get(ch, []):
			for k in range(0, part.size() - 2, 2):
				var p0 := at + u * (x + float(part[k])) * size
				var p1 := at + u * (x + float(part[k + 2])) * size
				var h0 := mid + (float(part[k + 1]) - 0.5) * size
				var h1 := mid + (float(part[k + 3]) - 0.5) * size
				var d := Vector2((p1 - p0).dot(u), h1 - h0).normalized()
				var w := size * thick
				p0 -= u * d.x * w * 0.8
				p1 += u * d.x * w * 0.8
				h0 -= d.y * w * 0.8
				h1 += d.y * w * 0.8
				pen.quad([p0 + u * d.y * w, p1 + u * d.y * w, p1 - u * d.y * w, p0 - u * d.y * w], [h0 - d.x * w, h1 - d.x * w, h1 + d.x * w, h0 + d.x * w],
					[Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
		x += 0.86
	pen.bold = was


## Something big, solid, standing on `foot` (four corners), drawn by `fn` in a piece of its own.
func _big(foot: PackedVector2Array, h: float, fn: Callable, solid := true) -> void:
	_towers(func() -> void:
		var tw: Dictionary = g.towers._new(foot, h, INF, solid)
		var pen := Ink.new(g.depth, {}, rng)
		fn.call(pen)
		g.towers._finish(tw, pen))


## Shop windows along a south front from x0 to x1: lit glass, posts, an awning and a name over each.
func _shops(pen, x0: float, x1: float, y: float, names: Array, deep := 16.0) -> void:
	var n := names.size()
	var w := (x1 - x0) / n
	var tints := [RED, TEAL, GOLD, BLUE, ROSE, LEAF, NAVY]
	for k in n:
		var a := x0 + k * w + 5.0
		var b := a + w - 10.0
		var tint: Color = tints[(k * 3 + int(x0)) % 7]
		_flat(pen, Vector2(a, y + 0.6), Vector2(b, y + 0.6), 1.0, 32.0, Color(0.36, 0.5, 0.62))
		_flat(pen, Vector2(a + 3.0, y + 0.8), Vector2(b - 3.0, y + 0.8), 4.0, 27.0, LIT if k % 3 != 1 else GLASSY)
		for j in 4:  # what is in the window
			var x := lerpf(a + 8.0, b - 8.0, j / 3.0)
			_flat(pen, Vector2(x - 3.0, y + 1.0), Vector2(x + 3.0, y + 1.0), 5.0, 11.0 + (j * 7 + k) % 9, tints[(j + k) % 7])
			if j > 0:
				pen.upright(Vector2(lerpf(a, b, j / 4.0), y + 1.0), 1.0, 32.0, 0.9, Vector2.RIGHT)
		_flat(pen, Vector2(a, y + 1.0), Vector2(b, y + 1.0), 42.0, 60.0, tint)
		_say(pen, names[k], Vector2((a + b) * 0.5, y + 1.6), Vector2.RIGHT, 51.0, minf(12.0, (w - 18.0) / (String(names[k]).length() * 0.86)), WHITE, 0.09)
		var m := maxi(4, int(w / 14.0))
		for j in m:  # the awning, striped
			var p := lerpf(a, b, float(j) / m)
			var q := lerpf(a, b, float(j + 1) / m)
			pen.quad([Vector2(p, y), Vector2(q, y), Vector2(q, y + deep), Vector2(p, y + deep)], [41.0, 41.0, 31.0, 31.0], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.08), Vector2(0, 0.08)], Ink.PLAIN, tint if j % 2 == 0 else WHITE, [0.05, 0.05, 0.12, 0.12])
		pen.line(Vector2(a, y + deep), Vector2(b, y + deep), 31.0, 31.0, 1.5)
		pen.line(Vector2(a, y), Vector2(a, y + deep), 41.0, 31.0, 1.1)
		pen.line(Vector2(b, y), Vector2(b, y + deep), 41.0, 31.0, 1.1)


## What stands about on a big flat roof.
func _roof_things(pen, x0: float, y0: float, x1: float, y1: float, h: float, many: int) -> void:
	for k in many:
		var at := Vector2(lerpf(x0, x1, (k + 0.5) / many) + rng.randf_range(-14, 14), rng.randf_range(y0, y1))
		match k % 4:
			0, 2:  # the air cooling, with its fans
				pen.small_box(Ink._ob(at, Vector2.RIGHT, 20.0, 13.0), h, h + 14.0, Ink.PLAIN, GREY, GREY, 1.6, Ink.RIBS)
				for e: float in [-9.0, 9.0]:
					pen.disc(at + Vector2(e, 0), 6.5, h + 14.3, Color(0.4, 0.42, 0.47))
					pen.trace(Ink.ring(at + Vector2(e, 0), 6.5, 10), [h + 14.5], 1.0)
			1:  # panels for the sun
				for j in 3:
					var q := at + Vector2(0, (j - 1) * 17.0)
					_plate(pen, [q + Vector2(-26, 5), q + Vector2(26, 5), q + Vector2(26, -5), q + Vector2(-26, -5)], [h + 2.0, h + 2.0, h + 8.0, h + 8.0], Color(0.28, 0.4, 0.62), 1.0)
					for i in 3:
						pen.line(q + Vector2(-13 + i * 13, 5), q + Vector2(-13 + i * 13, -5), h + 2.3, h + 8.3, 0.6, WHITE, 0.0)
			3:
				pen.drum(at, 9.0, h, h + 17.0, GREY, WHITE, -pen.away, 1.6)


# ---------------------------------------------------------------- the mall

func _mall() -> void:
	var jobs: Array = []
	var walk := _box(-60, 0, 2360, 112)  # the pavement along its front
	jobs.append(["fill", walk, Color(0.96, 0.93, 0.86, 1.0)])
	for x in 49:
		jobs.append(["line", PackedVector2Array([Vector2(-40 + x * 50, 2), Vector2(-40 + x * 50, 110)]), 0.8, 0.22])
	jobs.append(["line", PackedVector2Array([Vector2(0, 56), Vector2(2360, 56)]), 0.8, 0.22])
	jobs.append(["poly_c", PackedVector2Array([Vector2(0, 112), Vector2(2360, 112)]), 2.2, Color(Kit.PENCIL, 0.9)])
	for x in 11:  # palms along the front
		if absf(150.0 + x * 206 - 1510.0) > 200.0 and 150.0 + x * 206 < 1740.0:
			Kit.tree(jobs, Vector2(150 + x * 206, 84), rng.randf_range(21.0, 26.0), rng, 3)
	for x in 24:  # posts along the kerb, planters, people with their bags
		var at := Vector2(60 + x * 98, 100)
		if absf(at.x - 1510.0) > 130.0:
			Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 3.0, 3.0), 13.0, func(pen) -> void:
				pen.drum(at, 3.0, 0.0, 13.0, Color(0.3, 0.32, 0.38), GOLD, -pen.away, 1.0))
		if x % 3 == 1 and absf(at.x - 1510.0) > 170.0 and at.x < 1700.0:
			_planter(jobs, at + Vector2(48, -18))
		for k in 2:
			var p := Vector2(40 + x * 98 + rng.randf() * 80.0, rng.randf_range(26, 92))
			if absf(p.x - 1510.0) > 170.0:  # (not under the porch: they'd be seen through its sign)
				person(p)
	_put(jobs, true)
	var h := 112.0
	_big(_box(-60, -620, 1330, 0), h, func(pen) -> void:
		pen.box(_box(-60, -620, 1330, 0), 0.0, h, Ink.PLAIN, CREAM, SAND, 3.4)
		_felt(pen, 560, -620, 1330, -345, h, SAND)
		_felt(pen, 560, -215, 1330, 0, h, STONE)
		_rim(pen, 560, -620, 1330, 0, h, COPE)
		_sun_panels(pen, 620, -590, 10, h)
		_roof_things(pen, 640, -500, 1290, -475, h, 7)
		_duct(pen, [Vector2(640, -420), Vector2(900, -420), Vector2(900, -385), Vector2(1250, -385)], h)
		_hut(pen, Vector2(1210, -440), 46.0, 30.0, h)
		pen.small_box(_box(560, -345, 1330, -215), h, h + 9.0, Ink.PLAIN, COPE, COPE, 2.0)  # the inside street: rounds and ovals of glass over it
		for k in 7:
			_glass_round(pen, Vector2(624 + k * 106, -280), 42.0 if k % 2 == 0 else 33.0, h + 9.0)
		_roof_things(pen, 620, -165, 1290, -150, h, 6)
		_duct(pen, [Vector2(610, -92), Vector2(790, -92), Vector2(790, -58), Vector2(980, -58), Vector2(980, -120)], h)
		_hut(pen, Vector2(1120, -84), 40.0, 26.0, h)
		for x in 12:  # the upper windows
			_flat(pen, Vector2(590 + x * 61, 0.6), Vector2(634 + x * 61, 0.6), 72.0, 100.0, GLASSY)
			_flat(pen, Vector2(590 + x * 61, 0.8), Vector2(634 + x * 61, 0.8), 72.0, 80.0, Color(0.46, 0.62, 0.74))
			pen.upright(Vector2(612 + x * 61, 1.0), 72.0, 100.0, 0.9, Vector2.RIGHT)
		_shops(pen, 608, 1300, 0.0, ["SHOES", "TOYS", "BOOKS", "MUSIC", "PHONES", "CAKES", "HATS"]))
	_big(_box(-60, -420, 560, 14), 158.0, func(pen) -> void:  # the cinema, taller, with its posters
		pen.box(_box(-60, -420, 560, 14), 0.0, 158.0, Ink.PLAIN, Color(0.66, 0.38, 0.44), STONE, 3.4)
		_felt(pen, -60, -420, 560, 14, 158.0, STONE)
		_rim(pen, -60, -420, 560, 14, 158.0, COPE)
		_roof_things(pen, 0, -372, 500, -350, 158.0, 5)
		_duct(pen, [Vector2(20, -290), Vector2(250, -290), Vector2(250, -240), Vector2(480, -240)], 158.0)
		_duct(pen, [Vector2(60, -190), Vector2(60, -110), Vector2(330, -110)], 158.0)
		_hut(pen, Vector2(440, -130), 56.0, 36.0, 158.0)
		_roof_things(pen, 120, -60, 360, -40, 158.0, 3)
		_flat(pen, Vector2(40, 14.6), Vector2(460, 14.6), 100.0, 146.0, NAVY)
		_say(pen, "CINEMA", Vector2(250, 15.4), Vector2.RIGHT, 123.0, 34.0, GOLD, 0.085)
		for k in 22:  # lamps round the sign
			for y: float in [103.0, 143.0]:
				_flat(pen, Vector2(48 + k * 19, 15.0), Vector2(53 + k * 19, 15.0), y - 2.0, y + 2.0, WHITE)
		for k in 6:
			var x := 34.0 + k * 84.0
			_flat(pen, Vector2(x, 14.8), Vector2(x + 50, 14.8), 46.0, 92.0, WHITE)
			_flat(pen, Vector2(x + 4, 15.0), Vector2(x + 46, 15.0), 50.0, 88.0, [RED, TEAL, GOLD, BLUE, ROSE, LEAF][k])
			_flat(pen, Vector2(x + 14, 15.3), Vector2(x + 36, 15.3), 58.0, 74.0, [WHITE, NAVY, RED, GOLD, NAVY, WHITE][k])
		_flat(pen, Vector2(60, 14.8), Vector2(480, 14.8), 2.0, 34.0, Color(0.3, 0.4, 0.52))
		for k in 10:
			_flat(pen, Vector2(66 + k * 41, 15.0), Vector2(100 + k * 41, 15.0), 3.0, 31.0, LIT)
		_plate(pen, [Vector2(50, 14), Vector2(490, 14), Vector2(490, 52), Vector2(50, 52)], [42.0, 42.0, 40.0, 40.0], RED, 2.2)
		for k in 14:  # (the west side: a stripe or two)
			pen.upright(Vector2(-60.6, -400 + k * 30), 0.0, 158.0, 0.8, Vector2.DOWN))
	_big(_box(1690, -520, 2340, 0), 124.0, func(pen) -> void:  # the food court, with a glass front and its terrace
		pen.box(_box(1690, -520, 2340, 0), 0.0, 124.0, Ink.BRICK, Color(0.86, 0.56, 0.42), SAND, 3.4)
		_felt(pen, 1690, -520, 2340, 0, 124.0, SAND)
		_rim(pen, 1690, -520, 2340, 0, 124.0, COPE)
		_roof_things(pen, 1760, -470, 2300, -440, 124.0, 6)
		_duct(pen, [Vector2(1740, -380), Vector2(2010, -380), Vector2(2010, -345), Vector2(2280, -345)], 124.0)
		for k in 5:  # skylights like tents of glass
			_glass_tent(pen, Vector2(1780 + k * 104, -235), 41.0, 124.0)
		_duct(pen, [Vector2(1750, -120), Vector2(1900, -120), Vector2(1900, -70), Vector2(2060, -70)], 124.0)
		_roof_things(pen, 2090, -110, 2300, -80, 124.0, 3)
		_flat(pen, Vector2(1720, 0.6), Vector2(2310, 0.6), 2.0, 70.0, Color(0.36, 0.5, 0.62))
		for k in 14:
			_flat(pen, Vector2(1726 + k * 41.6, 0.8), Vector2(1762 + k * 41.6, 0.8), 4.0, 66.0, LIT if k % 4 != 2 else GLASSY)
			pen.upright(Vector2(1722 + k * 41.6, 1.0), 0.0, 70.0, 1.2, Vector2.RIGHT)
		pen.level(Vector2(1720, 1.0), Vector2(2310, 1.0), 36.0, 1.1)
		_flat(pen, Vector2(1820, 1.0), Vector2(2210, 1.0), 80.0, 112.0, LEAF)
		_say(pen, "FOOD COURT", Vector2(2015, 1.8), Vector2.RIGHT, 96.0, 25.0, WHITE, 0.085))
	_tower(Vector2(556, 4), 46.0, 132.0)
	_tower(Vector2(2336, -6), 50.0, 142.0)
	jobs = []
	for k in 9:  # tables before it
		var at := Vector2(1780 + k * 62, 60 + (k % 2) * 22)
		_table(jobs, at, [RED, GOLD, TEAL, WHITE][k % 4])
	_put(jobs)
	# the loading bays at the far end: lorries backed up to the doors
	_big(_box(-430, -640, -60, -420), 90.0, func(pen) -> void:
		pen.box(_box(-430, -640, -60, -420), 0.0, 90.0, Ink.PLAIN, GREY, Color(0.86, 0.85, 0.82), 3.0)
		for k in 4:
			_flat(pen, Vector2(-415 + k * 90, -419.4), Vector2(-350 + k * 90, -419.4), 4.0, 58.0, Color(0.46, 0.5, 0.56))
			for j in 5:
				pen.level(Vector2(-415 + k * 90, -419.0), Vector2(-350 + k * 90, -419.0), 12.0 + j * 10.0, 0.8)
			_flat(pen, Vector2(-396 + k * 90, -418.6), Vector2(-370 + k * 90, -418.6), 64.0, 82.0, GOLD)
			_say(pen, str(k + 1), Vector2(-383 + k * 90, -418.0), Vector2.RIGHT, 73.0, 14.0, NAVY, 0.1))
	jobs = []
	for k in 4:
		if k != 2:
			_car(jobs, "lorry", Vector2(-383 + k * 90, -338), PI * 0.5, [RED, BLUE, GOLD, LEAF][k])
	_car(jobs, "van", Vector2(-203, -140), PI * 0.5 + 0.1, GOLD)
	_put(jobs)


func _planter(jobs: Array, at: Vector2) -> void:
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 17.0, 9.0), 20.0, func(pen) -> void:
		pen.small_box(Ink._ob(at, Vector2.RIGHT, 17.0, 9.0), 0.0, 10.0, Ink.PLAIN, Color(0.86, 0.62, 0.46), LEAF, 1.5)
		for k in 7:
			var q: Vector2 = at + Vector2(-13 + k * 4.4, (k % 3 - 1) * 4.0)
			pen.disc(q, 4.6, 14.0 + k % 3, Kit.LEAVES[k % 4])
			pen.disc(q + Vector2(1, -1), 2.0, 17.0 + k % 3, [RED, GOLD, WHITE, ROSE][k % 4]))
	(jobs[-1] as Array).append("loose")


func _table(jobs: Array, at: Vector2, tint: Color) -> void:
	jobs.append(["disc", at + Kit.SUN * 9.0, 19.0, Color(0.12, 0.12, 0.16, 0.13)])
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 13.0, 13.0), 30.0, func(pen) -> void:
		for k in 3:
			pen.drum(at + Vector2.from_angle(k * TAU / 3.0 + 0.4) * 13.0, 3.4, 0.0, 6.0, WHITE, GOLD, -pen.away, 0.9)
		pen.drum(at, 7.5, 0.0, 9.0, WHITE, WHITE, -pen.away, 1.0)
		pen.upright(at, 0.0, 28.0, 1.2, pen.across)
		for k in 8:
			var a := at + Vector2.from_angle(k * TAU / 8.0) * 19.0
			var b := at + Vector2.from_angle((k + 1) * TAU / 8.0) * 19.0
			pen.quad([a, b, at, at], [23.0, 23.0, 31.0, 31.0], [Vector2.ZERO, Vector2(0.06, 0), Vector2(0.03, 0.08), Vector2(0.03, 0.08)], Ink.PLAIN, tint if k % 2 == 0 else WHITE, [0.2, 0.2, 0.0, 0.0])
		pen.trace(Ink.ring(at, 19.0, 8), [23.0], 1.4))
	(jobs[-1] as Array).append("loose")
	if rng.randf() < 0.75:
		person(at + Vector2(rng.randf_range(-26, -20), rng.randf_range(-8, 8)))
	if rng.randf() < 0.75:
		person(at + Vector2(rng.randf_range(20, 26), rng.randf_range(-8, 8)))


## The main entrance: a round hall of glass under a dome, the name over its doors.
func _entrance() -> void:
	var c := Vector2(1510, -90)
	_big(_box(1330, -560, 1690, -90), 140.0, func(pen) -> void:
		pen.box(_box(1330, -560, 1690, -90), 0.0, 140.0, Ink.PLAIN, WHITE, Color(0.9, 0.9, 0.88), 3.4)
		pen.barrel(_box(1440, -540, 1580, -200), 140.0, 40.0, GLASSY, 2.4, 9))
	_big(_box(1380, -210, 1640, 40), 190.0, func(pen) -> void:
		var rad := 132.0
		var n := 28
		for k in n:
			var a := Vector2.from_angle(k * TAU / n)
			var b := Vector2.from_angle((k + 1) * TAU / n)
			var side := (a + b).angle()
			pen.quad([c + a * rad, c + b * rad, c + b * rad, c + a * rad], [0.0, 0.0, 128.0, 128.0], [Vector2(k * 0.1, 0.3), Vector2(k * 0.1 + 0.1, 0.3), Vector2(k * 0.1 + 0.1, 0), Vector2(k * 0.1, 0)], Ink.PLAIN, GLASSY, [0.2 + Ink.dark(a) * 0.3, 0.2 + Ink.dark(b) * 0.3, 0.1, 0.1], side)
			if k % 2 == 0:
				_flat(pen, c + a.lerp(b, 0.12) * (rad + 0.5), c + a.lerp(b, 0.9) * (rad + 0.5), 46.0, 84.0, Color(0.74, 0.87, 0.94), side)
			pen.stroke(c + a * rad, c + a * rad, 0.0, 128.0, a.orthogonal() * 1.5, 0.0, a.angle(), Ink.INK, 0.0)
			for h: float in [42.0, 88.0]:
				pen.stroke(c + a * rad, c + b * rad, h, h, Vector2.ZERO, 1.2, side, Ink.INK, 0.0)
		for ring in 5:  # the dome, ring on ring
			var a0 := ring / 5.0 * PI * 0.5
			var a1 := (ring + 1) / 5.0 * PI * 0.5
			for k in n:
				var a := Vector2.from_angle(k * TAU / n)
				var b := Vector2.from_angle((k + 1) * TAU / n)
				var r0 := cos(a0) * (rad + 6.0)
				var r1 := cos(a1) * (rad + 6.0)
				var h0 := 128.0 + sin(a0) * 62.0
				var h1 := 128.0 + sin(a1) * 62.0
				var d := Ink.dark((a + b).normalized()) * (0.42 - ring * 0.08)
				pen.quad([c + a * r0, c + b * r0, c + b * r1, c + a * r1], [h0, h0, h1, h1], [Vector2(k * 0.1, 0.1), Vector2(k * 0.1 + 0.1, 0.1), Vector2(k * 0.1 + 0.1, 0), Vector2(k * 0.1, 0)], Ink.PLAIN, GLASSY if (k + ring) % 2 == 0 else Color(0.78, 0.9, 0.96), [d, d, d, d], Ink.NO_SIDE)
				if k % 2 == 0:
					pen.line(c + a * r0, c + a * r1, h0, h1, 1.1, Ink.INK, 0.0)
			pen.trace(Ink.ring(c, cos(a1) * (rad + 6.0) + 0.5, n), [128.0 + sin(a1) * 62.0], 1.2)
		pen.trace(Ink.ring(c, rad + 6.0, n), [128.0], 3.0)
		pen.upright(c, 188.0, 226.0, 1.8, pen.across)
		_flat(pen, c, c + pen.across * 26.0, 208.0, 225.0, RED)
		# the porch, its doors, the name
		var y := 46.0
		for k in 5:
			_flat(pen, Vector2(1440 + k * 29, 42), Vector2(1465 + k * 29, 42), 1.0, 36.0, LIT)
			pen.upright(Vector2(1452 + k * 29, 42.5), 1.0, 36.0, 0.9, Vector2.RIGHT)
		for x: float in [1392.0, 1628.0]:
			pen.drum(Vector2(x, y + 34.0), 6.0, 0.0, 50.0, WHITE, WHITE, -pen.away, 1.8)
		_plate(pen, [Vector2(1378, 34), Vector2(1642, 34), Vector2(1642, y + 46.0), Vector2(1378, y + 46.0)], [52.0, 52.0, 52.0, 52.0], WHITE, 2.4)
		for k in 6:  # (glass, in its frame)
			_tile(pen, Vector2(1400 + k * 44, (34 + y + 46.0) * 0.5), 19.0, 24.0, 52.4, Color(0.74, 0.87, 0.94))
		_flat(pen, Vector2(1374, y + 46.0), Vector2(1646, y + 46.0), 46.0, 84.0, RED)
		for e: float in [46.0, 84.0]:
			pen.level(Vector2(1374, y + 46.4), Vector2(1646, y + 46.4), e, 1.8)
		_say(pen, "DOODLE MALL", Vector2(1510, y + 47.0), Vector2.RIGHT, 65.0, 25.0, WHITE, 0.09))


func _super() -> void:
	var x0 := 2420.0
	var x1 := 3360.0
	var y := 470.0
	_big(_box(x0, -560, x1, y), 104.0, func(pen) -> void:
		pen.box(_box(x0, -560, x1, y), 0.0, 104.0, Ink.PLAIN, Color(0.94, 0.8, 0.62), SLATE, 3.4)
		_felt(pen, x0, -560, x1, y, 104.0, SLATE)
		_rim(pen, x0, -560, x1, y, 104.0, COPE)
		for row in 8:
			for k in 11:
				if (row + k) % 4 != 3:
					_tile(pen, Vector2(x0 + 70 + k * 82, -480 + row * 108), 11.0, 8.0, 105.0, WHITE)
					_tile(pen, Vector2(x0 + 70 + k * 82, -480 + row * 108), 8.5, 5.5, 105.4, GLASSY)
		_roof_things(pen, x0 + 120, -30, x0 + 640, -10, 104.0, 5)
		_roof_things(pen, x0 + 120, 226, x0 + 700, 240, 104.0, 6)
		_duct(pen, [Vector2(x0 + 90, 340), Vector2(x0 + 420, 340), Vector2(x0 + 420, 300), Vector2(x0 + 720, 300)], 104.0)
		_hut(pen, Vector2(x0 + 800, 330), 60.0, 38.0, 104.0)
		_flat(pen, Vector2(x0 + 30, y + 0.6), Vector2(x1 - 30, y + 0.6), 2.0, 44.0, Color(0.36, 0.5, 0.62))
		for k in 20:
			_flat(pen, Vector2(x0 + 36 + k * 43.6, y + 0.8), Vector2(x0 + 72 + k * 43.6, y + 0.8), 4.0, 41.0, LIT if k % 5 != 3 else [ROSE, LEAF, GLASSY, GOLD][k / 5])
		_flat(pen, Vector2(x0 + 90, y + 2.0), Vector2(x0 + 690, y + 2.0), 54.0, 98.0, LEAF)
		_say(pen, "SUPERMARKET", Vector2(x0 + 390, y + 3.0), Vector2.RIGHT, 76.0, 33.0, WHITE, 0.09)
		for k in 8:  # the west side: pictures of what there is
			var a := Vector2(x0 - 0.6, -60 + k * 64)
			_flat(pen, a, a + Vector2(0, 44), 30.0, 78.0, [RED, LEAF, GOLD, TEAL][k % 4])
			_flat(pen, a + Vector2(-0.3, 12), a + Vector2(-0.3, 32), 42.0, 66.0, [GOLD, WHITE, RED, WHITE][k % 4])
		_plate(pen, [Vector2(x0 + 60, y), Vector2(x0 + 720, y), Vector2(x0 + 720, y + 44), Vector2(x0 + 60, y + 44)], [50.0, 50.0, 46.0, 46.0], WHITE, 2.0)
		for k in 6:
			pen.upright(Vector2(x0 + 70 + k * 128, y + 42), 0.0, 46.0, 1.8, pen.across))
	var jobs: Array = []
	jobs.append(["fill", _box(x0 - 20, y, 3060, y + 76), Color(0.96, 0.93, 0.86, 1.0)])
	jobs.append(["poly_c", PackedVector2Array([Vector2(x0 - 20, y + 76), Vector2(3060, y + 76)]), 2.2, Color(Kit.PENCIL, 0.9)])
	for k in 16:
		_trolley(jobs, Vector2(x0 + 70 + k * 11, y + 56), 0.0)
	for k in 14:
		_trolley(jobs, Vector2(x0 + 400 + k * 11, y + 56), 0.0)
	for k in 5:  # crates of fruit by the door
		var at := Vector2(x0 + 262 + k * 25, y + 30)
		var fruit: Color = [RED, Color(0.96, 0.6, 0.24), LEAF, GOLD, ROSE][k]
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 11.0, 8.0), 14.0, func(pen) -> void:
			pen.small_box(Ink._ob(at, Vector2.RIGHT, 11.0, 8.0), 0.0, 8.0, Ink.PLAIN, Color(0.84, 0.64, 0.44), fruit, 1.2)
			for q in 6:
				pen.disc(at + Vector2(-7 + (q % 3) * 7, -3 + (q / 3) * 6), 3.2, 10.0, fruit)
				pen.trace(Ink.ring(at + Vector2(-7 + (q % 3) * 7, -3 + (q / 3) * 6), 3.2, 8), [10.0], 0.6))
		(jobs[-1] as Array).append("loose")
	for k in 12:
		person(Vector2(x0 + 60 + k * 50 + rng.randf() * 30, y + 66))
	_ground_text(jobs, "PICK UP", Vector2(2900, 588), Vector2.RIGHT, 24.0, Color(YELLOW, 0.95))
	_put(jobs, true)


# ---------------------------------------------------------------- the parking

func _field_a() -> void:
	var marks := ["access", "access", "access", "family", "family", "family"]
	for k in 4:
		var jobs: Array = []
		var y: float = [376.0, 696.0, 1016.0, 1318.0][k]
		_double(jobs, 412, y, 12, "ABCD"[k], [RED, BLUE, LEAF, GOLD][k], {"live": k == 0, "first": marks if k == 0 else [], "some": 0.8 - k * 0.07}, {"some": 0.74 - k * 0.08, "live": k == 3})
		_put(jobs, true)
	var jobs: Array = []
	_trolleys(jobs, 560, 624, 6)
	_trolleys(jobs, 820, 944, 4)
	for k in 5:  # left where they were emptied
		_trolley(jobs, Vector2(rng.randf_range(420, 960), [600.0, 650.0, 920.0, 1245.0, 1260.0][k]), rng.randf() * TAU, k % 2 == 0)
	for k in 14:
		person(Vector2(rng.randf_range(400, 980), [590.0, 660.0, 905.0, 975.0, 1220.0, 1280.0][k % 6]))
	_arrows(jobs, [[Vector2(460, 624), 0.0], [Vector2(920, 944), PI], [Vector2(500, 1250), 0.0]])
	_put(jobs, true)


func _arrows(jobs: Array, list: Array) -> void:
	for a: Array in list:
		var u := Vector2.from_angle(a[1])
		var v := u.orthogonal()
		var p: Vector2 = a[0]
		jobs.append(["poly_c", PackedVector2Array([p - u * 22.0, p + u * 14.0]), 4.0, Color(1, 1, 0.99, 0.8)])
		jobs.append(["fill", PackedVector2Array([p + u * 26.0, p + u * 8.0 + v * 10.0, p + u * 8.0 - v * 10.0]), Color(1, 1, 0.99, 0.8)])


## Before the supermarket.
func _field_s() -> void:
	var jobs: Array = []
	_double(jobs, 2438, 660, 11, "S", TEAL, {"first": ["family", "family", "access", "access"], "some": 0.85}, {"some": 0.75})
	_bays(jobs, Vector2(2438, 1058), Vector2.RIGHT, Vector2.DOWN, 11, {"live": true, "some": 0.7, "name": "T", "tint": ROSE})
	_trolleys(jobs, 2560, 930, 7)
	for k in 8:
		person(Vector2(rng.randf_range(2430, 2960), rng.randf_range(880, 1030)))
	_trolley(jobs, Vector2(2760, 960), 0.7, true)
	_trolley(jobs, Vector2(2890, 905), 2.2)
	_arrows(jobs, [[Vector2(2720, 990), 0.0]])
	_put(jobs, true)


func _field_d() -> void:
	var jobs: Array = []
	_double(jobs, 1800, 1880, 18, "G", GOLD, {"some": 0.6}, {"some": 0.66})
	_put(jobs, true)
	jobs = []
	var plugs: Array = []
	plugs.resize(9)
	plugs.fill("plug")
	_bays(jobs, Vector2(1800, 2160), Vector2.RIGHT, Vector2.DOWN, 18, {"first": plugs, "live": true, "some": 0.6, "name": "H", "tint": LEAF})
	for k in 3:  # roofs that catch the sun, over the chargers
		var x := 1800.0 + k * 138.0
		Kit.stand(jobs, _box(x + 4, 2152, x + 134, 2158), 58.0, func(pen) -> void:
			for q: float in [x + 10.0, x + 128.0]:
				pen.upright(Vector2(q, 2156), 0.0, 52.0, 2.2, pen.across)
			_plate(pen, [Vector2(x + 2, 2204), Vector2(x + 136, 2204), Vector2(x + 136, 2136), Vector2(x + 2, 2136)], [48.0, 48.0, 60.0, 60.0], Color(0.26, 0.38, 0.6, 0.88), 1.8)
			for j in range(1, 6):
				pen.line(Vector2(x + 2 + j * 22.3, 2204), Vector2(x + 2 + j * 22.3, 2136), 48.4, 60.4, 0.8, Color(0.85, 0.9, 0.96), 0.0)
			for j in range(1, 3):
				pen.line(Vector2(x + 2, 2204 - j * 22.6), Vector2(x + 136, 2204 - j * 22.6), 48.4 + j * 4.0, 48.4 + j * 4.0, 0.8, Color(0.85, 0.9, 0.96), 0.0))
	_trolleys(jobs, 2420, 2100, 4)
	for k in 7:
		person(Vector2(rng.randf_range(1800, 2620), rng.randf_range(2078, 2120)))
	_put(jobs, true)


## The bays along the west and the south sides, backed against the hedge.
func _edges_w() -> void:
	var jobs: Array = []
	_bays(jobs, Vector2(36, 1190), Vector2.DOWN, Vector2.RIGHT, 5, {"some": 0.8, "live": true})
	_bays(jobs, Vector2(36, 1560), Vector2.DOWN, Vector2.RIGHT, 16, {"some": 0.7, "live": true})
	_island(jobs, 40, 1432, 76, 112)
	_put(jobs, true)
	jobs = []
	for k in 3:
		_island(jobs, 380.0 + k * 220.0, 2462, 150, 46, 2)
	_bays(jobs, Vector2(150, 2690), Vector2.RIGHT, Vector2.UP, 20, {"some": 0.62, "live": false, "name": "K", "tint": TEAL})
	_put(jobs, true)


func _edges_e() -> void:
	var jobs: Array = []
	_bays(jobs, Vector2(3036, 1392), Vector2.DOWN, Vector2.LEFT, 8, {"some": 0.72})
	_island(jobs, 2952, 1776, 76, 60, 1)
	_bays(jobs, Vector2(3036, 1850), Vector2.DOWN, Vector2.LEFT, 11, {"some": 0.6})
	_put(jobs, true)


# ---------------------------------------------------------------- places

## The weekend market, down the west side.
func _market_row() -> void:
	var jobs: Array = []
	_pave(jobs, _box(8, 150, 152, 1150), Color(0.95, 0.9, 0.8, 0.8), 22.0)
	for k in 13:
		_stall(jobs, Vector2(48, 190 + k * 74), PI * 0.5 + rng.randf_range(-0.06, 0.06))
		if k % 2 == 0:
			_stall(jobs, Vector2(112, 226 + k * 74), PI * 0.5 + rng.randf_range(-0.06, 0.06))
		person(Vector2(84 + rng.randf_range(-6, 6), 180 + k * 74))
		if k % 3 != 0:
			person(Vector2(128 + rng.randf_range(-6, 8), 214 + k * 74))
	for k in 6:  # paper flags overhead
		var y := 220.0 + k * 160.0
		Kit.stand(jobs, Ink._ob(Vector2(14, y), Vector2.RIGHT, 3.0, 3.0), 48.0, func(pen) -> void:
			pen.upright(Vector2(14, y), 0.0, 48.0, 1.4, pen.across)
			pen.upright(Vector2(146, y), 0.0, 48.0, 1.4, pen.across)
			var last := Vector2(14, y)
			var lh := 47.0
			for j in range(1, 12):
				var now := Vector2(14 + j * 12, y)
				var nh := 47.0 - sin(j / 11.0 * PI) * 9.0
				pen.line(last, now, lh, nh, 0.7, Ink.INK, 0.0)
				_flat(pen, last + Vector2(3, 0), now - Vector2(3, 0), minf(lh, nh) - 8.0, minf(lh, nh) - 0.5, [RED, GOLD, TEAL, WHITE, BLUE][j % 5])
				last = now
				lh = nh)
	_put(jobs, true)


func _fuel() -> void:
	var jobs: Array = []
	_bound(jobs, 360, 1712, 840, 2240, Color(0.74, 0.78, 0.84, 0.75))
	for k in 5:
		jobs.append(["disc", Vector2(470 + k * 70, 1932 + (k % 2) * 14), 9.0 + k % 3 * 4.0, Color(0.14, 0.14, 0.2, 0.16)])
	jobs.append(["fill", _box(448, 1870, 772, 1896), Color(0.97, 0.96, 0.92, 1.0)])  # the island with its pumps
	jobs.append(["poly_c", closed_(_box(448, 1870, 772, 1896)), 2.0, Color(Kit.PENCIL, 0.9)])
	for k in 4:
		_pump(jobs, Vector2(486 + k * 84, 1883), [RED, LEAF, GOLD, BLUE][k])
	_car(jobs, "suv", Vector2(500, 1934), 0.0, BLUE)
	_car(jobs, "hatch", Vector2(616, 1936), PI, Color(0.95, 0.95, 0.93))
	_car(jobs, "taxi", Vector2(728, 1934), 0.0, GOLD)
	for p: Vector2 in [Vector2(468, 1908), Vector2(580, 1910), Vector2(700, 1908)]:
		person(p)
	_car(jobs, "tanker", Vector2(806, 1846), PI * 0.5, RED)
	_ground_text(jobs, "IN", Vector2(388, 1800), Vector2.RIGHT, 22.0, Color(1, 1, 1, 0.95), 3.0)
	# what they sell and leave about by the shop
	for k in 4:
		var at := Vector2(392 + k * 16, 2166)
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 6.0, 6.0), 17.0, func(pen) -> void:
			pen.drum(at, 7.0, 0.0, 17.0, [RED, BLUE, RED, GOLD][k], [RED, BLUE, RED, GOLD][k], -pen.away, 1.3)
			pen.trace(Ink.ring(at, 7.0, 10), [8.5], 1.0))
		(jobs[-1] as Array).append("loose")
	for k in 3:
		var at := Vector2(480 + k * 24, 2166)
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 9.0, 9.0), 22.0, func(pen) -> void: pen.tyres(at, 10.0, 21.0))
		(jobs[-1] as Array).append("loose")
	var ice := Vector2(548, 2160)
	Kit.stand(jobs, Ink._ob(ice, Vector2.RIGHT, 14.0, 8.0), 24.0, func(pen) -> void:
		pen.small_box(Ink._ob(ice, Vector2.RIGHT, 14.0, 8.0), 0.0, 22.0, Ink.PLAIN, GLASSY, WHITE, 1.4)
		_flat(pen, ice + Vector2(-11, 8.4), ice + Vector2(11, 8.4), 6.0, 19.0, BLUE)
		_say(pen, "ICE", ice + Vector2(0, 8.8), Vector2.RIGHT, 12.5, 8.0, WHITE, 0.12))
	var sign_ := Vector2(392, 2016)  # the tall sign with the prices
	Kit.shadow(jobs, Ink._ob(sign_, Vector2.RIGHT, 16.0, 4.0), 60.0)
	Kit.stand(jobs, Ink._ob(sign_, Vector2.RIGHT, 22.0, 4.0), 150.0, func(pen) -> void:
		for e: float in [-17.0, 17.0]:
			pen.small_box(Ink._ob(sign_ + Vector2(e, 0), Vector2.RIGHT, 3.0, 3.0), 0.0, 146.0, Ink.PLAIN, WHITE, WHITE, 1.4)
		pen.small_box(Ink._ob(sign_, Vector2.RIGHT, 27.0, 5.0), 56.0, 148.0, Ink.PLAIN, RED, RED, 1.8)
		_flat(pen, sign_ + Vector2(-25, 5.4), sign_ + Vector2(25, 5.4), 122.0, 145.0, GOLD)
		_say(pen, "FUEL", sign_ + Vector2(0, 6), Vector2.RIGHT, 133.5, 13.0, RED, 0.11)
		for k in 3:
			_flat(pen, sign_ + Vector2(-23, 5.4), sign_ + Vector2(23, 5.4), 60.0 + k * 20.0, 77.0 + k * 20.0, NAVY)
			_say(pen, ["189", "172", "158"][k], sign_ + Vector2(0, 6), Vector2.RIGHT, 68.5 + k * 20.0, 12.0, [LIT, WHITE, LIT][k], 0.11))
	# the way through the wash: wet ground, one in foam, one waiting
	jobs.append(["fill", Kit2._round_rect(Vector2(700, 2172), Vector2.RIGHT, Vector2.DOWN, 110.0, 34.0, 28.0), Color(0.5, 0.72, 0.9, 0.5)])
	for k in 22:
		jobs.append(["disc", Vector2(600 + k * 9.6, 2160 + (k * 31) % 34), 3.0 + k % 4 * 1.6, Color(1, 1, 1, 0.85)])
	_car(jobs, "sedan", Vector2(690, 2172), PI, ROSE)
	_arrows(jobs, [[Vector2(590, 2216), 0.0]])
	for e: float in [-60.0, 0.0, 60.0]:
		moving.append(["suds", Vector2(700 + e, 2150), 12.0])
	for k in 3:
		moving.append(["flag", Vector2(432 + k * 160, 1726), 74.0, [RED, GOLD, BLUE][k], 30.0])
		var p := Vector2(432 + k * 160, 1726)
		Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 3.0, 3.0), 76.0, func(pen) -> void: pen.upright(p, 0.0, 76.0, 1.5, pen.across))
	_put(jobs, true)
	_big(_box(590, 1826, 610, 1846), 96.0, func(pen) -> void:  # its roof on four legs
		for q: Vector2 in [Vector2(450, 1786), Vector2(740, 1786), Vector2(450, 1876), Vector2(740, 1876)]:
			pen.small_box(Ink._ob(q, Vector2.RIGHT, 5.0, 5.0), 0.0, 76.0, Ink.PLAIN, WHITE, WHITE, 1.8)
		pen.box(_box(424, 1764, 766, 1894), 76.0, 94.0, Ink.PLAIN, RED, WHITE, 3.0)
		_felt(pen, 424, 1764, 766, 1894, 94.0, Color(0.86, 0.86, 0.85))
		_rim(pen, 424, 1764, 766, 1894, 94.0, COPE)
		pen.line(Vector2(440, 1829), Vector2(750, 1829), 94.5, 94.5, 1.2)  # (it falls to the gutter in its middle)
		for k in 3:
			_tile(pen, Vector2(500 + k * 95, 1829), 4.0, 4.0, 94.8, Color(0.36, 0.38, 0.44))
		pen.drum(Vector2(728, 1790), 4.0, 94.0, 102.0, GREY, GREY, -pen.away, 1.0)
		for k in 12:  # lamps along its edge
			if absi(k * 2 - 11) > 5:
				_flat(pen, Vector2(434 + k * 28, 1894.8), Vector2(446 + k * 28, 1894.8), 81.0, 89.0, LIT)
		_flat(pen, Vector2(530, 1895.0), Vector2(660, 1895.0), 77.0, 93.0, WHITE)  # its name, on a board along the edge
		_say(pen, "DOODLE FUEL", Vector2(595, 1895.6), Vector2.RIGHT, 85.0, 11.5, RED, 0.12), false)
	_big(_box(380, 2040, 560, 2140), 46.0, func(pen) -> void:  # its shop
		pen.box(_box(380, 2040, 560, 2140), 0.0, 46.0, Ink.PLAIN, CREAM, SAND, 2.6)
		_shops(pen, 384, 556, 2140.0, ["SNACKS", "COFFEE"], 12.0)
		_felt(pen, 380, 2040, 560, 2140, 46.0, SAND)
		_rim(pen, 380, 2040, 560, 2140, 46.0, COPE)
		_roof_things(pen, 400, 2076, 480, 2080, 46.0, 1)
		_duct(pen, [Vector2(450, 2080), Vector2(520, 2080), Vector2(520, 2112)], 46.0))
	_big(_box(600, 2040, 800, 2120), 60.0, func(pen) -> void:  # the wash: a tunnel with its brushes showing
		pen.box(_box(600, 2040, 800, 2120), 0.0, 60.0, Ink.PLAIN, BLUE, Color(0.8, 0.84, 0.87), 2.8)
		_felt(pen, 600, 2040, 800, 2120, 60.0, Color(0.84, 0.87, 0.9))
		_rim(pen, 600, 2040, 800, 2120, 60.0, COPE)
		for k in 3:
			_tile(pen, Vector2(640 + k * 60, 2068), 18.0, 9.0, 60.8, GLASSY)
		_duct(pen, [Vector2(620, 2100), Vector2(760, 2100)], 60.0)
		_flat(pen, Vector2(599.4, 2048), Vector2(599.4, 2112), 0.0, 46.0, Color(0.16, 0.2, 0.28))
		for e: float in [2056.0, 2104.0]:
			for k in 5:
				_flat(pen, Vector2(598.8, e - 7), Vector2(598.8, e + 7), 3.0 + k * 8.0, 10.0 + k * 8.0, RED if k % 2 == 0 else WHITE)
		_flat(pen, Vector2(612, 2120.6), Vector2(788, 2120.6), 6.0, 24.0, GLASSY)  # windows to watch it through
		for k in 8:
			_round_up(pen, Vector2(624 + k * 22, 2121), 15.0, 5.0 + k % 3, WHITE)
			pen.upright(Vector2(612 + k * 25, 2121.2), 6.0, 24.0, 1.2, Vector2.RIGHT)
		_say(pen, "WASH", Vector2(700, 2121.0), Vector2.RIGHT, 42.0, 22.0, WHITE, 0.1))
	for e: Array in [[Vector2(586, 2062), 1.9], [Vector2(586, 2098), -1.9]]:  # two brushes turning at its mouth
		_spin_up(e[0], 4.0, 14.0, e[1], func(pen, h: float) -> void:
			pen.drum(Vector2.ZERO, 5.0, h, h + 40.0, WHITE, GREY, -pen.away, 0.9)
			for k in 12:
				var u := Vector2.from_angle(k * TAU / 12.0)
				for j in 3:
					pen.quad([u * 4.0, u * 13.0, u * 13.0, u * 4.0], [h + 2.0 + j * 13.0, h + 2.0 + j * 13.0, h + 13.0 + j * 13.0, h + 13.0 + j * 13.0], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0, 0.05)], Ink.PLAIN, RED if k % 2 == 0 else BLUE, [0.1, 0.1, 0.0, 0.0]))


static func closed_(p: PackedVector2Array) -> PackedVector2Array:
	return p + PackedVector2Array([p[0]])


## A disc on an upright south face.
func _round_up(pen, at: Vector2, h: float, rad: float, col: Color) -> void:
	pen.bold = true
	for k in 8:
		for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(k * TAU / 8.0) * rad, Vector2.from_angle((k + 1) * TAU / 8.0) * rad]:
			pen._corner(at + Vector2(q.x, 0), h + q.y, Vector2(0.1, 0.1), Ink.PLAIN, col, 3.0, Ink.NO_SIDE)
	pen.bold = false


## A fuel pump: its screen, its hoses, a bin beside it.
func _pump(jobs: Array, at: Vector2, tint: Color) -> void:
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 10.0, 6.0), 36.0, func(pen) -> void:
		pen.small_box(Ink._ob(at + Vector2(24, 0), Vector2.RIGHT, 4.0, 4.0), 0.0, 12.0, Ink.PLAIN, Color(0.36, 0.38, 0.44), DARK_, 1.0)
		pen.small_box(Ink._ob(at, Vector2.RIGHT, 10.0, 6.0), 0.0, 28.0, Ink.PLAIN, tint, WHITE, 1.5)
		pen.small_box(Ink._ob(at, Vector2.RIGHT, 11.5, 7.0), 28.0, 35.0, Ink.PLAIN, WHITE, tint, 1.4)
		_flat(pen, at + Vector2(-7, 6.4), at + Vector2(7, 6.4), 17.0, 26.0, GLASSY)
		_flat(pen, at + Vector2(-5, 6.6), at + Vector2(5, 6.6), 20.0, 23.0, NAVY)
		_flat(pen, at + Vector2(-7, 6.4), at + Vector2(7, 6.4), 4.0, 14.0, WHITE)
		pen.trace(PackedVector2Array([at + Vector2(11, 4), at + Vector2(17, 9), at + Vector2(16, 16), at + Vector2(10, 26)]), [24.0, 8.0, 6.0, 14.0], 1.5))


const DARK_ := Color(0.24, 0.25, 0.3)


## A place of its own on the lot: its ground, kerbed.
func _bound(jobs: Array, x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	_pave(jobs, _box(x0, y0, x1, y1), col)


func _burger() -> void:
	var jobs: Array = []
	_bound(jobs, 1056, 1706, 1544, 2220, Color(0.97, 0.86, 0.66, 0.5))
	var lane := PackedVector2Array()  # the lane round it
	for p: Vector2 in Kit2._round_rect(Vector2(1300, 1930), Vector2.RIGHT, Vector2.DOWN, 176.0, 150.0, 90.0):
		lane.append(p)
	lane.append(lane[0])
	jobs.append(["poly_c", lane, 62.0, Color(0.36, 0.38, 0.44, 0.22)])
	for s: float in [-1.0, 1.0]:
		var edge := Kit2._round_rect(Vector2(1300, 1930), Vector2.RIGHT, Vector2.DOWN, 176.0 + 31.0 * s, 150.0 + 31.0 * s, 90.0 + 31.0 * s)
		jobs.append(["poly_c", edge + PackedVector2Array([edge[0]]), 2.0, Color(YELLOW, 0.95)])
	_put(jobs)
	jobs = []
	var line := [["hatch", Vector2(1476, 1900), -PI * 0.5], ["sedan", Vector2(1476, 2010), -PI * 0.5], ["minivan", Vector2(1330, 1780), PI], ["pickup", Vector2(1124, 1880), PI * 0.5]]
	for e: Array in line:
		_car(jobs, e[0], e[1], e[2], Cars.PAINTS[chance.randi() % Cars.PAINTS.size()])
	for k in 2:
		_board_up(jobs, Vector2(1410, 1842 + k * 150), RED)
	for k in 5:
		_table(jobs, Vector2(1120 + k * 92, 2168), [RED, GOLD][k % 2])
	for k in 3:
		person(Vector2(1240 + k * 40, 2060))
	_ground_text(jobs, "IN", Vector2(1476, 2112), Vector2.RIGHT, 26.0, Color(YELLOW, 1.0))
	moving.append(["steam", Vector2(1322, 1933), 98.0])
	var post := Vector2(1100, 1772)  # the sign by the road: a burger on a pole
	Kit.shadow(jobs, Ink._ob(post, Vector2.RIGHT, 20.0, 4.0), 50.0)
	Kit.stand(jobs, Ink._ob(post, Vector2.RIGHT, 24.0, 4.0), 138.0, func(pen) -> void:
		pen.small_box(Ink._ob(post, Vector2.RIGHT, 4.0, 4.0), 0.0, 78.0, Ink.PLAIN, GREY, GREY, 1.5)
		pen.small_box(Ink._ob(post, Vector2.RIGHT, 32.0, 4.5), 74.0, 138.0, Ink.PLAIN, RED, RED, 2.0)
		_flat(pen, post + Vector2(-29, 5.0), post + Vector2(29, 5.0), 90.0, 135.0, CREAM)
		for q: Array in [[17.0, 96.0, 103.0, Color(0.88, 0.62, 0.3)], [20.0, 103.0, 107.0, LEAF], [18.0, 107.0, 113.0, Color(0.42, 0.26, 0.18)], [19.0, 113.0, 116.0, GOLD], [18.0, 116.0, 123.0, Color(0.88, 0.62, 0.3)], [13.0, 123.0, 128.0, Color(0.88, 0.62, 0.3)]]:
			_flat(pen, post + Vector2(-float(q[0]), 5.6), post + Vector2(float(q[0]), 5.6), q[1], q[2], q[3])
		_say(pen, "BURGER", post + Vector2(0, 6.0), Vector2.RIGHT, 82.0, 10.5, WHITE, 0.11))
	_put(jobs, true)
	_big(_box(1205, 1856, 1395, 2010), 96.0, func(pen) -> void:
		pen.box(_box(1205, 1856, 1395, 2010), 0.0, 50.0, Ink.PLAIN, RED, CREAM, 3.0)
		_flat(pen, Vector2(1214, 2010.6), Vector2(1386, 2010.6), 3.0, 30.0, Color(0.36, 0.5, 0.62))
		for k in 5:
			_flat(pen, Vector2(1218 + k * 34, 2010.8), Vector2(1246 + k * 34, 2010.8), 5.0, 28.0, LIT)
		_say(pen, "BURGER", Vector2(1300, 2011.2), Vector2.RIGHT, 41.0, 13.0, WHITE, 0.1)
		_flat(pen, Vector2(1204.4, 1880), Vector2(1204.4, 1990), 8.0, 30.0, LIT)
		pen.pitched(_box(1199, 1850, 1401, 2016), 50.0, 34.0, Color(0.8, 0.34, 0.28), 1.0, CREAM, 2.4)  # tiles, hipped
		_tile(pen, Vector2(1300, 1933), 46.0, 22.0, 84.4, STONE)  # (cut off flat on top, for the kitchen's fans)
		for e: float in [-22.0, 22.0]:
			pen.small_box(Ink._ob(Vector2(1300 + e, 1933), Vector2.RIGHT, 14.0, 11.0), 84.0, 96.0, Ink.PLAIN, GREY, GREY, 1.4)
			pen.disc(Vector2(1300 + e, 1933), 7.0, 96.3, Color(0.4, 0.42, 0.47))
			pen.trace(Ink.ring(Vector2(1300 + e, 1933), 7.0, 10), [96.5], 1.0))


## A menu to read from the car.
func _board_up(jobs: Array, at: Vector2, tint: Color) -> void:
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 4.0, 16.0), 40.0, func(pen) -> void:
		pen.upright(at + Vector2(0, -12), 0.0, 14.0, 1.4, pen.across)
		pen.upright(at + Vector2(0, 12), 0.0, 14.0, 1.4, pen.across)
		pen.small_box(Ink._ob(at, Vector2.RIGHT, 3.0, 17.0), 12.0, 40.0, Ink.PLAIN, tint, tint, 1.4)
		_flat(pen, at + Vector2(-3.4, -14), at + Vector2(-3.4, 14), 15.0, 34.0, WHITE))
	(jobs[-1] as Array).append("loose")


## The way in from the street: barriers, the man in his box, the tall sign.
func _way_in() -> void:
	var jobs: Array = []
	var x := WAY_IN
	_bays(jobs, Vector2(1640, 2690), Vector2.RIGHT, Vector2.UP, 6, {"some": 0.6})
	for e: float in [-1.0, 1.0]:
		_arrows(jobs, [[Vector2(x + 50 * e, 2600), -PI * 0.5 * -e]])
		var a := Vector2(x + 8.0 * e, 2700)
		Kit.stand(jobs, Ink._ob(a + Vector2(42 * e, 0), Vector2.RIGHT, 46.0, 4.0), 24.0, func(pen) -> void:
			pen.small_box(Ink._ob(a, Vector2.RIGHT, 5.0, 5.0), 0.0, 22.0, Ink.PLAIN, GOLD, GOLD, 1.5)
			for k in 8:
				_flat(pen, a + Vector2((6 + k * 10.4) * e, 4.0), a + Vector2((16.4 + k * 10.4) * e, 4.0), 16.0, 21.0, RED if k % 2 == 0 else WHITE)
			pen.level(a + Vector2(6 * e, 4.4), a + Vector2(90 * e, 4.4), 21.0, 1.1)
			pen.level(a + Vector2(6 * e, 4.4), a + Vector2(90 * e, 4.4), 16.0, 1.1))
	var box := Vector2(x + 140, 2676)
	Kit.stand(jobs, Ink._ob(box, Vector2.RIGHT, 18.0, 15.0), 48.0, func(pen) -> void:
		pen.small_box(Ink._ob(box, Vector2.RIGHT, 17.0, 14.0), 0.0, 40.0, Ink.PLAIN, BLUE, WHITE, 1.8)
		_flat(pen, box + Vector2(-13, 14.6), box + Vector2(13, 14.6), 18.0, 35.0, LIT)
		_flat(pen, box + Vector2(-17.6, -10), box + Vector2(-17.6, 10), 18.0, 35.0, LIT)
		pen.small_box(Ink._ob(box, Vector2.RIGHT, 21.0, 18.0), 40.0, 44.0, Ink.PLAIN, WHITE, WHITE, 1.6))
	person(box + Vector2(-32, 6))
	_bays(jobs, Vector2(1050, 2296), Vector2.DOWN, Vector2.RIGHT, 5, {"some": 0.75})
	_bays(jobs, Vector2(1552, 2296), Vector2.DOWN, Vector2.LEFT, 5, {"some": 0.75})
	_prize(jobs, Vector2(x, 2400))
	_island(jobs, 1086, 2560, 96, 130)
	_island(jobs, 1470, 2560, 130, 130, 1)
	_put(jobs, true)
	_big(_box(1520, 2636, 1580, 2650), 200.0, func(pen) -> void:
		for e: float in [1526.0, 1574.0]:
			pen.small_box(Ink._ob(Vector2(e, 2643), Vector2.RIGHT, 5.0, 5.0), 0.0, 196.0, Ink.PLAIN, WHITE, WHITE, 2.0)
		for s: Array in [[150.0, 196.0, RED, "MALL"], [118.0, 146.0, NAVY, "CINEMA"], [92.0, 114.0, LEAF, "SUPER"], [68.0, 88.0, GOLD, "BURGER"]]:
			pen.small_box(Ink._ob(Vector2(1550, 2643), Vector2.RIGHT, 48.0, 5.0), s[0], s[1], Ink.PLAIN, s[2], s[2], 2.0)
			_flat(pen, Vector2(1504, 2648.4), Vector2(1596, 2648.4), float(s[0]) + 1.5, float(s[1]) - 1.5, s[2])
			_say(pen, s[3], Vector2(1550, 2649.0), Vector2.RIGHT, (float(s[0]) + float(s[1])) * 0.5, minf(float(s[1]) - float(s[0]) - 9.0, 24.0), WHITE, 0.1))


## Where the taxis and the autos wait.
func _rank() -> void:
	var jobs: Array = []
	_bound(jobs, 1960, 2476, 2640, 2700, Color(0.98, 0.84, 0.46, 0.35))
	_ground_text(jobs, "TAXI", Vector2(2030, 2590), Vector2.RIGHT, 34.0, Color(YELLOW, 1.0), 3.4)
	for k in 5:
		_car(jobs, "taxi", Vector2(2140 + k * 96, 2524), chance.randf_range(-0.04, 0.04), GOLD)
	for k in 8:
		_car(jobs, "auto", Vector2(2130 + k * 60, 2600), chance.randf_range(-0.08, 0.08), [LEAF, GOLD, Color(0.3, 0.55, 0.4)][k % 3])
	for k in 5:
		person(Vector2(2120 + k * 96, 2562))
	for k in 2:
		Kit.bench(jobs, Vector2(2200 + k * 200, 2660), PI * 0.5, rng)
		Kit.tree(jobs, Vector2(2300 + k * 200, 2664), 20.0, rng, 0)
	_put(jobs, true)


## Between the entrance and the lap: the tree walk, the café, the scooters, flowers, children.
func _plaza() -> void:
	var jobs: Array = []
	var whole := _clear(_box(1204, 30, 1816, 806), 40.0)
	var below := _box(1100, 112, 1900, 900)  # (above it is the pavement along the shops)
	var ground := _largest(Geometry2D.intersect_polygons(whole, below))
	jobs.append(["fill", ground, Color(0.95, 0.9, 0.82, 1.0)])
	jobs.append(["fill", _largest(Geometry2D.intersect_polygons(_box(1462, 112, 1558, 900), ground)), Color(0.88, 0.5, 0.42, 0.42)])  # the walk
	for k in 12:
		for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(1180, 160 + k * 56), Vector2(1840, 160 + k * 56)]), ground):
			jobs.append(["line", part, 0.8, 0.22])
	for k in 12:
		for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(1215 + k * 49, 114), Vector2(1215 + k * 49, 900)]), ground):
			jobs.append(["line", part, 0.8, 0.22])
	for e: Array in [[whole, 2.2, 0.9], [_largest(Geometry2D.offset_polygon(whole, -5.5, Geometry2D.JOIN_ROUND)), 0.9, 0.45]]:
		for part in Geometry2D.intersect_polyline_with_polygon((e[0] as PackedVector2Array) + PackedVector2Array([e[0][0]]), below):
			jobs.append(["poly_c", part, e[1], Color(Kit.PENCIL, e[2])])
	for k in 3:
		jobs.append(["ring", Vector2(1510, 250 + k * 190), 34.0, 2.0, Color(1, 1, 0.98, 0.9)])
	for k in 7:
		for e: float in [-1.0, 1.0]:
			var at := Vector2(1510 + 72 * e, 160 + k * 100)
			if k % 2 == 0:
				Kit.tree(jobs, at, 23.0, rng, 0)
			elif k % 4 == 1:
				Kit.bench(jobs, at, 0.0 if e < 0.0 else PI, rng)
			else:
				_planter(jobs, at)
	for k in 16:
		person(Vector2(1510 + rng.randf_range(-44, 44), 130 + k * 42))
	for k in 6:
		_table(jobs, Vector2(1650 + (k % 3) * 54, 268 + (k / 3) * 66), [TEAL, WHITE, RED][k % 3])
	jobs.append(["fill", _clear(_box(1232, 556, 1432, 784), 22.0), Color(0.6, 0.64, 0.72, 0.4)])  # the scooters' corner
	_ground_text(jobs, "BIKES", Vector2(1333, 668), Vector2.RIGHT, 26.0, Color(1, 1, 1, 0.95), 2.8)
	for row in 2:
		for k in 8:
			if chance.randf() < 0.85:
				_car(jobs, "scooter" if chance.randf() < 0.6 else "motorbike", Vector2(1250 + k * 23, 600 + row * 138), PI * 0.5 + chance.randf_range(-0.1, 0.1), Cars.PAINTS[chance.randi() % Cars.PAINTS.size()])
	var shop := Vector2(1300, 260)  # an ice cream kiosk
	Kit.shadow(jobs, Ink._ob(shop, Vector2.RIGHT, 24.0, 18.0), 34.0)
	Kit.stand(jobs, Ink._ob(shop, Vector2.RIGHT, 26.0, 20.0), 62.0, _kiosk.bind(shop))
	for k in 5:
		person(shop + Vector2(-8 + k * 4, 36 + k * 15))
	_playground(jobs, Vector2(1700, 560))
	for k in 3:  # water out of the rings in the walk
		for j in 6:
			moving.append(["jet", Vector2(1510, 250 + k * 190) + Vector2.from_angle(j * TAU / 6.0) * 26.0, 0.0, 26.0])
	for e: float in [-1.0, 1.0]:  # shopping bags as tall as a house either side of the doors
		for k in 2:  # palms in tubs by the doors
			var tub := Vector2(1510 + (162 + k * 46) * e, 134)
			Kit.stand(jobs, Ink._ob(tub, Vector2.RIGHT, 10.0, 10.0), 14.0, func(pen) -> void: pen.drum(tub, 12.0, 0.0, 13.0, Color(0.8, 0.56, 0.42), Color(0.5, 0.36, 0.28), -pen.away, 1.5))
			Kit.tree(jobs, tub, 22.0, rng, 3)
		for k in 3:
			var p := Vector2(1510 + (116 + k * 60) * e, 206)
			Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 3.0, 3.0), 84.0, func(pen) -> void:
				pen.drum(p, 4.0, 0.0, 4.0, WHITE, GOLD, -pen.away, 1.0)
				pen.upright(p, 4.0, 84.0, 1.5, pen.across))
			moving.append(["flag", p, 82.0, [RED, GOLD, TEAL][k], 34.0])
	var seller := Vector2(1420, 330)
	person(seller)
	moving.append(["balloons", seller + Vector2(5, 0), 16.0])
	flocks.append(Vector2(1400, 420))
	flocks.append(Vector2(1640, 380))
	_put(jobs, true)


func _kiosk(pen, at: Vector2) -> void:
	pen.small_box(Ink._ob(at, Vector2.RIGHT, 24.0, 18.0), 0.0, 32.0, Ink.PLAIN, ROSE, WHITE, 1.8)
	_flat(pen, at + Vector2(-19, 18.6), at + Vector2(19, 18.6), 13.0, 28.0, LIT)
	for k in 8:
		pen.quad([at + Vector2(-26 + k * 6.5, 16), at + Vector2(-19.5 + k * 6.5, 16), at + Vector2(-19.5 + k * 6.5, 32), at + Vector2(-26 + k * 6.5, 32)], [36.0, 36.0, 29.0, 29.0], [Vector2.ZERO, Vector2(0.03, 0), Vector2(0.03, 0.08), Vector2(0, 0.08)], Ink.PLAIN, RED if k % 2 == 0 else WHITE, [0.0, 0.0, 0.1, 0.1])
	var cone := Color(0.9, 0.68, 0.38)
	for s: Array in [[3.0, 32.0, 38.0, cone], [5.0, 38.0, 44.0, cone], [7.0, 44.0, 49.0, cone], [9.0, 49.0, 54.0, ROSE], [8.0, 54.0, 59.0, WHITE], [5.0, 59.0, 63.0, WHITE]]:
		pen.drum(at, s[0], s[1], s[2], s[3], s[3], -pen.away, 1.2)
	pen.drum(at, 2.2, 63.0, 66.0, RED, RED, -pen.away, 0.8)


func _playground(jobs: Array, c: Vector2) -> void:
	jobs.append(["disc", c, 92.0, Color(0.52, 0.76, 0.8, 0.55)])
	jobs.append(["ring", c, 92.0, 2.0, Color(Kit.PENCIL, 0.8)])
	jobs.append(["disc", c + Vector2(26, 20), 34.0, Color(0.98, 0.84, 0.5, 0.75)])
	var a := c + Vector2(-36, -22)
	Kit.stand(jobs, Ink._ob(a, Vector2.RIGHT, 18.0, 16.0), 60.0, func(pen) -> void:  # a tower with its slide
		for e: Vector2 in [Vector2(-14, -12), Vector2(14, -12), Vector2(-14, 12), Vector2(14, 12)]:
			pen.upright(a + e, 0.0, 48.0, 1.6, pen.across)
		_plate(pen, [a + Vector2(-15, -13), a + Vector2(15, -13), a + Vector2(15, 13), a + Vector2(-15, 13)], [26.0, 26.0, 26.0, 26.0], GOLD, 1.3)
		_plate(pen, [a + Vector2(14, -8), a + Vector2(14, 8), a + Vector2(62, 8), a + Vector2(62, -8)], [26.0, 26.0, 3.0, 3.0], RED, 1.5)
		pen.pitched(Ink._ob(a, Vector2.RIGHT, 18.0, 16.0), 46.0, 14.0, TEAL, 1.0, WHITE, 1.6, Ink.PLAIN))
	var b := c + Vector2(-6, 48)
	Kit.stand(jobs, Ink._ob(b, Vector2.RIGHT, 32.0, 8.0), 38.0, func(pen) -> void:  # swings
		for e: float in [-30.0, 30.0]:
			pen.stroke(b + Vector2(e, -9), b + Vector2(e, 0), 0.0, 36.0, pen.across * 1.3, 0.0)
			pen.stroke(b + Vector2(e, 9), b + Vector2(e, 0), 0.0, 36.0, pen.across * 1.3, 0.0)
		pen.line(b + Vector2(-30, 0), b + Vector2(30, 0), 36.0, 36.0, 1.6)
		for e: float in [-14.0, 12.0]:
			for s: float in [-4.0, 4.0]:
				pen.stroke(b + Vector2(e + s, 5), b + Vector2(e + s, 0), 10.0, 36.0, pen.across * 0.6, 0.0)
			_plate(pen, [b + Vector2(e - 5, 3), b + Vector2(e + 5, 3), b + Vector2(e + 5, 7), b + Vector2(e - 5, 7)], [10.0, 10.0, 10.0, 10.0], RED, 1.0))
	for k in 8:
		person(c + Vector2.from_angle(k * 0.8) * rng.randf_range(20.0, 84.0))


## The garden in the middle, round its fountain; the food trucks beside it.
func _garden() -> void:
	var jobs: Array = []
	var c := Vector2(1590, 1250)
	var r := Vector2(196, 218)
	var lawn := PackedVector2Array()
	for k in 48:
		lawn.append(c + Vector2.from_angle(k * TAU / 48.0) * r)
	jobs.append(["fill", lawn, Color(0.94, 0.93, 0.88, 1.0)])
	jobs.append(["fill", lawn, Color(0.5, 0.72, 0.38, 0.6)])
	jobs.append(["poly_c", lawn + PackedVector2Array([lawn[0]]), 2.4, Color(Kit.PENCIL, 0.85)])
	jobs.append(["disc", c, 92.0, Color(0.95, 0.9, 0.82, 1.0)])
	for k in 4:
		var u := Vector2.from_angle(k * PI * 0.5 + PI * 0.25)
		var v := u.orthogonal() * 15.0
		jobs.append(["fill", PackedVector2Array([c + u * 84.0 - v, c + u * 192.0 - v, c + u * 192.0 + v, c + u * 84.0 + v]), Color(0.95, 0.9, 0.82, 1.0)])
	for k in 3:
		jobs.append(["ring", c, 70.0 + k * 11.0, 1.0, Color(Kit.PENCIL, 0.35)])
	for k in 8:  # beds in flower
		var at := c + Vector2.from_angle(k * TAU / 8.0) * Vector2(124, 136)
		jobs.append(["disc", at, 19.0, Color(0.62, 0.46, 0.34, 0.5)])
		for j in 14:
			jobs.append(["disc", at + Vector2.from_angle(j * 2.4) * (3.0 + j), 3.0, [Color(0.92, 0.44, 0.5, 0.95), Color(0.98, 0.8, 0.36, 0.95), Color(1, 1, 1, 0.95), Color(0.7, 0.56, 0.84, 0.95)][(j + k) % 4]])
	jobs.append(["disc", c + Kit.SUN * 10.0, 56.0, Color(0.12, 0.12, 0.16, 0.1)])
	Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 46.0, 46.0), 46.0, func(pen) -> void:
		pen.drum(c, 52.0, 0.0, 11.0, Color(0.86, 0.85, 0.83), Color(0.62, 0.82, 0.94), -pen.away, 2.4)
		pen.trace(Ink.ring(c, 45.0, 24), [11.3], 1.2)
		pen.drum(c, 20.0, 9.0, 27.0, Color(0.88, 0.87, 0.85), Color(0.7, 0.87, 0.96), -pen.away, 1.9)
		pen.drum(c, 7.0, 27.0, 44.0, Color(0.9, 0.89, 0.87), Color(0.84, 0.94, 0.99), -pen.away, 1.5))
	for k in 12:
		var at := c + Vector2.from_angle(k * TAU / 12.0 + 0.2) * r * 0.86
		Kit.tree(jobs, at, rng.randf_range(20.0, 26.0), rng, [0, 0, 2, 4][k % 4])
	for k in 6:
		Kit.bench(jobs, c + Vector2.from_angle(k * TAU / 6.0) * 84.0, k * TAU / 6.0, rng)
		person(c + Vector2.from_angle(k * TAU / 6.0 + 0.35) * rng.randf_range(66.0, 90.0))
		person(c + Vector2.from_angle(k * TAU / 6.0 + 0.6) * rng.randf_range(110.0, 180.0))
	for e: Vector2 in [Vector2(-120, -120), Vector2(124, 116)]:
		moving.append(["spray", c + e, 3.0])
	for k in 6:
		moving.append(["butterfly", c + Vector2.from_angle(k * 1.05) * 130.0, 4.0, [GOLD, ROSE, Color(0.5, 0.66, 0.92)][k % 3]])
	for k in 4:
		moving.append(["steam", Vector2(1250, 1048 + k * 124), 48.0])
	flocks.append(c + Vector2(74, 30))
	flocks.append(c + Vector2(-80, 40))
	# the food trucks, their hatches to the tables
	_pave(jobs, _box(1218, 998, 1390, 1504), Color(0.95, 0.88, 0.76, 0.75), 28.0)
	for k in 4:
		var at := Vector2(1258, 1066 + k * 124)
		var tint: Color = [RED, TEAL, GOLD, ROSE][k]
		jobs.append(["fill", Ink._ob(at + Kit.SUN * 7.0, Vector2.RIGHT, 23.0, 48.0), Color(0.12, 0.12, 0.16, 0.18)])
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 22.0, 46.0), 52.0, _truck.bind(at, tint, ["TACOS", "TEA", "PIES", "ICE"][k]))
		_table(jobs, at + Vector2(96, -26), tint)
		_table(jobs, at + Vector2(96, 36), WHITE)
		for j in 3:
			person(at + Vector2(38 + j * 12, 8 + j * 11))
	_put(jobs, true)


func _truck(pen, at: Vector2, tint: Color, name: String) -> void:
	for y: float in [-28.0, 26.0]:
		for e: float in [-1.0, 1.0]:
			Cars._wheel(pen, at + Vector2(21 * e, y), Vector2.DOWN, Vector2(e, 0), 7.0)
	pen.small_box(Ink._ob(at + Vector2(0, -6), Vector2.RIGHT, 21.0, 40.0), 5.0, 46.0, Ink.PLAIN, tint, WHITE, 2.0)
	pen.small_box(Ink._ob(at + Vector2(0, 40), Vector2.RIGHT, 19.0, 8.0), 5.0, 30.0, Ink.PLAIN, tint, tint, 1.8)
	_flat(pen, at + Vector2(-16, 48.6), at + Vector2(16, 48.6), 17.0, 28.0, Color(0.36, 0.5, 0.62))
	_flat(pen, at + Vector2(-21.6, -40), at + Vector2(-21.6, 30), 12.0, 24.0, WHITE)
	for k in 6:
		pen.line(at + Vector2(-17 + k * 6.8, -42), at + Vector2(-17 + k * 6.8, 30), 46.4, 46.4, 1.6, tint if k % 2 == 0 else WHITE, 0.0)
	for k in 7:  # its awning, on the far side, over who waits
		pen.quad([at + Vector2(21, -38 + k * 9.0), at + Vector2(21, -29 + k * 9.0), at + Vector2(40, -29 + k * 9.0), at + Vector2(40, -38 + k * 9.0)], [42.0, 42.0, 34.0, 34.0], [Vector2.ZERO, Vector2(0.04, 0), Vector2(0.04, 0.09), Vector2(0, 0.09)], Ink.PLAIN, WHITE if k % 2 == 0 else tint, [0.0, 0.0, 0.08, 0.08])
	pen.line(at + Vector2(40, -38), at + Vector2(40, 25), 34.0, 34.0, 1.3)
	_flat(pen, at + Vector2(-18, 34.4), at + Vector2(18, 34.4), 47.0, 62.0, NAVY)
	_say(pen, name, at + Vector2(0, 35.2), Vector2.RIGHT, 54.5, minf(11.0, 34.0 / (name.length() * 0.86)), WHITE, 0.11)


## The funfair: the big wheel (it turns: _wheel_up), a bouncing castle, a roundabout, a stall or two.
func _fair() -> void:
	var jobs: Array = []
	_bound(jobs, 1806, 1008, 2156, 1530, Color(0.96, 0.8, 0.82, 0.55))
	for x in 11:  # its floor in lozenges, under strings of lamps
		for y in 16:
			if (x + y) % 2 == 0:
				var q := Vector2(1822 + x * 32, 1030 + y * 32)
				jobs.append(["fill", PackedVector2Array([q + Vector2(0, -15), q + Vector2(15, 0), q + Vector2(0, 15), q + Vector2(-15, 0)]), Color(0.98, 0.84, 0.46, 0.6) if y % 4 < 2 else Color(1, 1, 1, 0.5)])
	for k in 3:
		var y := 1190.0 + k * 150.0
		for x: float in [1816.0, 2148.0]:
			Kit.stand(jobs, Ink._ob(Vector2(x, y), Vector2.RIGHT, 3.0, 3.0), 54.0, func(pen) -> void: pen.upright(Vector2(x, y), 0.0, 54.0, 1.6, pen.across))
		moving.append(["blink", Vector2(1816, y), 52.0, 18, Vector2(2148, y)])
	moving.append(["balloons", Vector2(1880, 1260), 16.0])
	var c := Vector2(2050, 1250)
	for k in 3:
		_stall(jobs, Vector2(1840, 1060 + k * 60), PI * 0.5)
		person(Vector2(1872, 1066 + k * 60))
	for k in 10:
		person(Vector2(rng.randf_range(1870, 2130), rng.randf_range(1230, 1330)))
	jobs.append(["disc", c + Kit.SUN * 12.0, 50.0, Color(0.12, 0.12, 0.16, 0.12)])
	Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 38.0, 38.0), 62.0, func(pen) -> void:  # the roundabout: its floor stands, the rest goes round
		pen.drum(c, 50.0, 0.0, 5.0, RED, CREAM, -pen.away, 1.8))
	_spin_up(c, 5.0, 50.0, 0.6, func(pen, h: float) -> void:
		for k in 8:
			var u := Vector2.from_angle(k * TAU / 8.0 + 0.2)
			var at := u * 35.0
			var v := u.orthogonal()
			var up_ := h + (8.0 if k % 2 == 0 else 13.0)
			pen.line(at, at + u * 0.8, h, h + 38.0, 1.2, GOLD, 0.0)
			Cars._crate(pen, at, v.angle(), 0.0, 0.0, 9.0, 3.0, up_, up_ + 7.0, [WHITE, ROSE, TEAL, GOLD][k % 4], 0.9)  # a horse
			Cars._crate(pen, at, v.angle(), 9.0, 0.0, 2.6, 2.2, up_ + 5.0, up_ + 14.0, [WHITE, ROSE, TEAL, GOLD][k % 4], 0.8)
			Cars._crate(pen, at, v.angle(), -1.0, 0.0, 3.0, 3.4, up_ + 7.0, up_ + 9.0, RED, 0.6)
		for k in 16:
			var a := Vector2.from_angle(k * TAU / 16.0) * 51.0
			var b := Vector2.from_angle((k + 1) * TAU / 16.0) * 51.0
			pen.quad([a, b, Vector2.ZERO, Vector2.ZERO], [h + 38.0, h + 38.0, h + 60.0, h + 60.0], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.05, 0.2), Vector2(0.05, 0.2)], Ink.PLAIN, RED if k % 2 == 0 else WHITE, [0.1, 0.1, 0.0, 0.0])
			_flat(pen, a, b, h + 33.0, h + 38.0, GOLD if k % 2 == 0 else BLUE)
			pen.line(a, Vector2.ZERO, h + 38.2, h + 60.2, 0.8, Ink.INK, 0.0)
		pen.trace(Ink.ring(Vector2.ZERO, 51.0, 16), [h + 38.4], 1.8)
		_round_tile(pen, Vector2.ZERO, 5.0, h + 61.0, GOLD, 10), 70.0)
	var b := Vector2(1900, 1430)
	Kit.stand(jobs, Ink._ob(b, Vector2.RIGHT, 54.0, 44.0), 56.0, func(pen) -> void:  # the castle
		pen.small_box(Ink._ob(b, Vector2.RIGHT, 54.0, 44.0), 0.0, 13.0, Ink.PLAIN, BLUE, GOLD, 2.2)
		for e: Vector2 in [Vector2(46, -36), Vector2(-46, -36)]:
			pen.drum(b + e, 11.0, 0.0, 46.0, RED, RED, -pen.away, 1.8)
			pen.drum(b + e, 7.0, 46.0, 56.0, GOLD, GOLD, -pen.away, 1.3)
		for k in 5:
			pen.small_box(Ink._ob(b + Vector2(-28 + k * 14, -38), Vector2.RIGHT, 7.2, 6.0), 13.0, 34.0 + (4.0 if k % 2 == 0 else 0.0), Ink.PLAIN, GOLD if k % 2 == 0 else BLUE, WHITE, 1.3)
		for e: Vector2 in [Vector2(46, 36), Vector2(-46, 36)]:
			pen.drum(b + e, 11.0, 0.0, 38.0, RED, RED, -pen.away, 1.8)
			pen.drum(b + e, 7.0, 38.0, 48.0, GOLD, GOLD, -pen.away, 1.3))
	for k in 3:
		person(b + Vector2(-22 + k * 20, 58))
	var t := Vector2(2090, 1440)  # the tickets
	Kit.stand(jobs, Ink._ob(t, Vector2.RIGHT, 16.0, 14.0), 48.0, func(pen) -> void:
		pen.small_box(Ink._ob(t, Vector2.RIGHT, 14.0, 12.0), 0.0, 32.0, Ink.PLAIN, GOLD, GOLD, 1.6)
		_flat(pen, t + Vector2(-9, 12.6), t + Vector2(9, 12.6), 14.0, 27.0, LIT)
		pen.pitched(Ink._ob(t, Vector2.RIGHT, 17.0, 15.0), 31.0, 17.0, RED, 1.0, WHITE, 1.6, Ink.PLAIN))
	for k in 4:
		person(t + Vector2(-6 + k * 5, 26 + k * 12))
	_put(jobs, true)
	_towers(_wheel_up)


const HUB := 92.0  # the big wheel's middle, and how big it is
const REACH := 82.0

## It turns by itself: its drawing lies in its own plane, and the shader takes it round.
func _wheel_up() -> void:
	var at := Vector2(2010, 1110)
	var foot := Ink._ob(at, Vector2.RIGHT, 70.0, 16.0)
	var tw: Dictionary = g.towers._new(foot, 60.0, INF)
	var pen := Ink.new(g.depth, {}, rng)
	for y: float in [-11.0, 11.0]:
		for e: float in [-1.0, 1.0]:
			pen.stroke(at + Vector2(46 * e, y), at + Vector2(0, y), 0.0, HUB, Vector2(2.2, 0), 0.0)
			pen.stroke(at + Vector2(46 * e, y), at + Vector2(0, y), 0.0, HUB, Vector2(1.2, 0), 0.0, Ink.NO_SIDE, WHITE)
	pen.small_box(Ink._ob(at + Vector2(0, 2), Vector2.RIGHT, 30.0, 12.0), 0.0, 8.0, Ink.PLAIN, RED, GOLD, 1.6)
	g.towers._finish(tw, pen)
	var turn := Ink.new(g.depth, {}, rng)
	turn.bold = true
	var beam := func(p: Vector2, q: Vector2, y: float, w: float, col: Color) -> void:
		var n := (q - p).orthogonal().normalized() * w * 0.5
		turn.quad([Vector2(p.x - n.x, y), Vector2(q.x - n.x, y), Vector2(q.x + n.x, y), Vector2(p.x + n.x, y)], [p.y - n.y, q.y - n.y, q.y + n.y, p.y + n.y], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.01), Vector2(0, 0.01)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
	var dark := Color(0.2, 0.2, 0.25)
	for y: float in [-8.0, 8.0]:
		for k in 24:
			var a := Vector2.from_angle(k * TAU / 24.0)
			var b := Vector2.from_angle((k + 1) * TAU / 24.0)
			beam.call(a * REACH, b * REACH, y, 5.0, dark)
			beam.call(a * REACH, b * REACH, y, 3.0, WHITE)
			beam.call(a * (REACH - 13.0), b * (REACH - 13.0), y, 1.6, dark)
			if k % 2 == 0:
				beam.call(Vector2.ZERO, a * REACH, y, 1.6, dark)
		for k in 12:
			var a := Vector2.from_angle(k * TAU / 12.0) * REACH
			for part: Array in [[11.0, dark], [9.2, [RED, GOLD, BLUE, WHITE, LEAF, ROSE][k % 6]]]:
				for j in 10:
					var p := a + Vector2.from_angle(j * TAU / 10.0) * float(part[0])
					var q := a + Vector2.from_angle((j + 1) * TAU / 10.0) * float(part[0])
					for s: Vector2 in [a, p, q]:
						turn._corner(Vector2(s.x, y + signf(y) * 0.5), s.y, Vector2(0.1, 0.1), Ink.PLAIN, part[1], 3.0, Ink.NO_SIDE)
	var m: ShaderMaterial = (g.towers.mat as ShaderMaterial).duplicate()
	var sh := Shader.new()
	var code: String = g.towers.mat.shader.code
	var from := "vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;"
	assert(code.contains(from) and code.contains("seen(w, CUSTOM0.x)"))
	code = code.replace(from, "vec2 rr = vec2(VERTEX.x * cos(go) - CUSTOM0.x * sin(go), VERTEX.x * sin(go) + CUSTOM0.x * cos(go));\n	vec2 w = (MODEL_MATRIX * vec4(rr.x, VERTEX.y, 0.0, 1.0)).xy;")
	code = code.replace("void vertex() {", "uniform float go = 0.0;\nvoid vertex() {")
	sh.code = code.replace("seen(w, CUSTOM0.x)", "seen(w, rr.y + %.1f)" % HUB)
	m.shader = sh
	g.depth.mats.append(m)
	wheels.append(m)
	var spin := Node2D.new()
	spin.position = at
	tw["node"].add_child(spin)
	turn.build(spin, m)


## The parking building: three open floors, cars on its roof, a round ramp at its end.
func _deck() -> void:
	var f := {"o": Vector2(1770, 1580), "u": Vector2.RIGHT, "n": Vector2.DOWN, "w": 420.0, "d": 220.0}
	_big(_box(1770, 1580, 2190, 1790), 84.0, func(pen) -> void:
		pen.box(_box(1770, 1580, 2190, 1790), 0.0, 84.0, Ink.PLAIN, Color(0.88, 0.87, 0.84), Color(0.7, 0.74, 0.8), 3.2)
		_felt(pen, 1770, 1580, 2190, 1790, 84.0, Color(0.72, 0.75, 0.79))
		_rim(pen, 1770, 1580, 2190, 1790, 84.0, COPE)
		_hut(pen, Vector2(2158, 1610), 22.0, 18.0, 84.0)  # (the stairs come up here)
		for floor_ in 3:  # each floor open, with cars in the dark of it
			var h := 6.0 + floor_ * 27.0
			_flat(pen, Vector2(1780, 1790.6), Vector2(2180, 1790.6), h + 6.0, h + 19.0, Color(0.26, 0.28, 0.34))
			_flat(pen, Vector2(1769.4, 1590), Vector2(1769.4, 1780), h + 6.0, h + 19.0, Color(0.26, 0.28, 0.34))
			for k in 9:
				if (k + floor_) % 4 != 1:
					_flat(pen, Vector2(1790 + k * 43, 1790.9), Vector2(1818 + k * 43, 1790.9), h + 6.0, h + 13.0, Cars.PAINTS[(k * 5 + floor_ * 3) % Cars.PAINTS.size()])
					_flat(pen, Vector2(1795 + k * 43, 1791.1), Vector2(1813 + k * 43, 1791.1), h + 12.0, h + 17.0, Color(0.5, 0.62, 0.72))
			for k in 11:
				pen.upright(Vector2(1780 + k * 40, 1791.4), h + 4.0, h + 20.0, 1.8, Vector2.RIGHT)
		_flat(pen, Vector2(1900, 1791.8), Vector2(2060, 1791.8), 60.0, 82.0, BLUE)
		_say(pen, "PARKING", Vector2(1980, 1792.4), Vector2.RIGHT, 71.0, 17.0, WHITE, 0.1)
		for k in 8:
			pen.line(Vector2(1796 + k * 48, 1592), Vector2(1796 + k * 48, 1664), 84.3, 84.3, 1.5, WHITE)
			pen.line(Vector2(1796 + k * 48, 1706), Vector2(1796 + k * 48, 1778), 84.3, 84.3, 1.5, WHITE))
	for row in 2:  # (the roof's cars, drawn over it)
		_towers(func() -> void:
			var foot := _box(1772, 1588 + row * 114, 2186, 1668 + row * 114)
			var tw: Dictionary = g.towers._new(foot, 0.0, INF, false)
			var pen := Ink.new(g.depth, {}, chance)
			pen.level_at(84.0)
			for k in 7:
				if chance.randf() < 0.62:
					var c: Array = Cars.any(chance)
					if c[0] != "camper":
						Cars.draw(pen, c[0], Vector2(1820 + k * 48, 1628 + row * 114), PI * 0.5, c[1], c[2])
			g.towers._finish(tw, pen))
	_big(Ink._ob(Vector2(2262, 1690), Vector2.RIGHT, 56.0, 56.0), 92.0, func(pen) -> void:
		var c := Vector2(2262, 1690)
		for k in 6:
			pen.drum(c, 70.0 if k % 2 == 0 else 64.0, k * 15.0, (k + 1) * 15.0, WHITE if k % 2 == 0 else Color(0.42, 0.45, 0.52), Color(0.8, 0.81, 0.83), -pen.away, 1.8)
		pen.trace(Ink.ring(c, 48.0, 20), [90.5], 1.6)
		pen.disc(c, 20.0, 90.6, Color(0.5, 0.53, 0.6))
		pen.trace(Ink.ring(c, 20.0, 14), [90.8], 1.8)
		pen.line(c + Vector2(-70, -30), c + Vector2(-24, -24), 90.6, 90.6, 1.4))
	var jobs: Array = []
	Kit.shadow(jobs, _box(1770, 1580, 2190, 1790), 84.0)
	_put(jobs)
	f.clear()


## The garden centre: a glasshouse, rows of young plants outside it.
func _greenhouse() -> void:
	var jobs: Array = []
	_bound(jobs, 2370, 1362, 2700, 1800, Color(0.72, 0.84, 0.62, 0.5))
	for row in 5:
		for k in 8:
			var at := Vector2(2410 + k * 36, 1628 + row * 34)
			if row % 2 == 0:
				jobs.append(["disc", at, 11.0, [Color(0.42, 0.64, 0.34, 0.8), Color(0.56, 0.7, 0.32, 0.8)][k % 2]])
				for j in 4:
					jobs.append(["disc", at + Vector2.from_angle(j * 1.6 + k) * 5.5, 2.6, [Color(0.92, 0.44, 0.5, 0.95), Color(0.98, 0.8, 0.36, 0.95), Color(1, 1, 1, 0.95)][(k + row) % 3]])
			elif k % 2 == 0:
				Kit.tree(jobs, at, 11.0, rng, [1, 0, 2][k / 2 % 3])
	for k in 6:
		person(Vector2(rng.randf_range(2400, 2680), 1645 + (k % 2) * 68))
	for k in 3:
		_trolley(jobs, Vector2(2420 + k * 80, 1596), 0.4 * k, true)
	_put(jobs, true)
	_big(_box(2390, 1390, 2680, 1560), 70.0, func(pen) -> void:
		pen.box(_box(2390, 1390, 2680, 1560), 0.0, 40.0, Ink.PLAIN, Color(0.74, 0.88, 0.86), Color(0.74, 0.88, 0.86), 2.6)
		for k in 14:
			pen.upright(Vector2(2396 + k * 21, 1560.8), 0.0, 40.0, 0.9, Vector2.RIGHT)
		for k in 3:
			pen.pitched(_box(2390, 1390 + k * 56.6, 2680, 1446.6 + k * 56.6), 40.0, 22.0, Color(0.78, 0.92, 0.9), 0.0, Color(0.78, 0.92, 0.9), 1.8, Ink.PLAIN)
			for j in 12:
				pen.line(Vector2(2402 + j * 24, 1418.3 + k * 56.6), Vector2(2402 + j * 24, 1446.6 + k * 56.6), 62.0, 40.5, 0.9, WHITE, 0.0)
		_flat(pen, Vector2(2460, 1562), Vector2(2610, 1562), 14.0, 36.0, LEAF)
		_say(pen, "GARDEN", Vector2(2535, 1562.6), Vector2.RIGHT, 25.0, 16.0, WHITE, 0.1))


## Between the two roads by the supermarket: a long planted island, with a clock.
func _median() -> void:
	var jobs: Array = []
	_island(jobs, 2004, 470, 152, 330, 4)
	_island(jobs, 2030, 850, 100, 96, 1)
	for k in 5:
		Kit.tree(jobs, Vector2(2030 + (k % 2) * 100, 520 + k * 58), 17.0, rng, 2)
	var c := Vector2(2080, 634)
	Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 12.0, 12.0), 120.0, func(pen) -> void:
		pen.small_box(Ink._ob(c, Vector2.RIGHT, 13.0, 13.0), 0.0, 12.0, Ink.PLAIN, GREY, GREY, 1.6)
		pen.small_box(Ink._ob(c, Vector2.RIGHT, 8.0, 8.0), 12.0, 88.0, Ink.PLAIN, RED, RED, 1.8)
		pen.small_box(Ink._ob(c, Vector2.RIGHT, 14.0, 14.0), 88.0, 112.0, Ink.PLAIN, WHITE, WHITE, 1.8)
		for s: Array in [[Vector2(0, 14.6), Vector2.RIGHT], [Vector2(-14.6, 0), Vector2.DOWN]]:
			var m: Vector2 = c + s[0]
			for k in 12:
				var a := Vector2.from_angle(k * TAU / 12.0) * 9.0
				_flat(pen, m + s[1] * (a.x - 0.7), m + s[1] * (a.x + 0.7), 100.0 + a.y - 0.7, 100.0 + a.y + 0.7, PEN)
			_flat(pen, m - (s[1] as Vector2) * 0.8, m + (s[1] as Vector2) * 0.8, 100.0, 107.0, PEN)
			_flat(pen, m, m + (s[1] as Vector2) * 5.0, 99.2, 100.8, PEN)
		pen.pitched(Ink._ob(c, Vector2.RIGHT, 17.0, 17.0), 112.0, 16.0, TEAL, 1.0, WHITE, 1.7, Ink.PLAIN))
	_put(jobs, true)


func _lamps() -> void:
	var jobs: Array = []
	for p: Vector2 in [Vector2(390, 624), Vector2(1010, 624), Vector2(390, 944), Vector2(1010, 944), Vector2(390, 1256), Vector2(1010, 1256), Vector2(1232, 780), Vector2(1788, 780), Vector2(2420, 1020), Vector2(2960, 1020), Vector2(1780, 2110), Vector2(2650, 2110), Vector2(1780, 1830), Vector2(2650, 1830), Vector2(300, 2560), Vector2(1030, 2560), Vector2(1700, 2560), Vector2(2700, 2560), Vector2(1404, 1020), Vector2(2148, 1060)]:
		if off_lap(p) > ROAD + 14.0:  # (never in the road)
			_tall_lamp(jobs, p)
	_put(jobs, true)


## The lot's own lamps: high, two heads each.
func _tall_lamp(jobs: Array, at: Vector2) -> void:
	Kit.shine(at, 112.0, Color(1.0, 0.93, 0.78), 330.0)
	jobs.append(["disc", at + Kit.SUN * 8.0, 8.0, Color(0.12, 0.12, 0.16, 0.14)])
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 6.0, 6.0), 118.0, func(pen) -> void:
		pen.drum(at, 7.0, 0.0, 12.0, GOLD, GOLD, -pen.away, 1.5)
		pen.upright(at, 12.0, 112.0, 2.4, pen.across)
		for e: float in [-1.0, 1.0]:
			pen.line(at, at + Vector2(24 * e, 0), 111.0, 116.0, 1.6)
			pen.small_box(Ink._ob(at + Vector2(32 * e, 0), Vector2.RIGHT, 9.0, 4.5), 114.0, 118.0, Ink.PLAIN, Color(0.5, 0.52, 0.56), Color(0.98, 0.88, 0.54), 1.4))


## Beside the lap: how fast one may go here, and the crossings.
func _signs() -> void:
	for z: int in zebras:
		var jobs: Array = []
		for side: float in [-1.0, 1.0]:
			_sign(jobs, _beside(z - 3 * int(side), side), _dir(z), 36.0, func(pen, on: Dictionary) -> void:
				_face(pen, on, _oblong(0, 0, 24, 24), Color(0.1, 0.36, 0.76), PEN, 1.0)
				_face(pen, on, [Vector2(-8, -8), Vector2(8, -8), Vector2(0, 8)], WHITE, WHITE, 0.6, false)
				_mark(pen, on, Vector2(0, 3), Vector2(0, -2), 1.0, PEN)
				_mark(pen, on, Vector2(0, -2), Vector2(-3, -6), 0.9, PEN)
				_mark(pen, on, Vector2(0, -2), Vector2(3, -6), 0.9, PEN))
			person(_at(z) + _dir(z).orthogonal() * side * (ROAD + 20.0))
		_put(jobs)
	var k := 30
	while k < way.size() - 20:
		if _bend_near(k, 6) < 0.25:
			var jobs: Array = []
			_sign(jobs, _beside(k, 1.0, 12.0), _dir(k), 36.0, func(pen, on: Dictionary) -> void:
				_face(pen, on, _round_(13.0), WHITE, Color(0.84, 0.14, 0.12), 1.8)
				_letters(pen, on, "10", 11.0, Vector2.ZERO, PEN))
			_put(jobs)
			k += 130
		k += 4


# ---------------------------------------------------------------- what lies on the roofs (the camera sees those most)

## A flat roof laid in strips: the seams, a mended square, where the rain has stood.
func _felt(pen, x0: float, y0: float, x1: float, y1: float, h: float, tint: Color) -> void:
	for k in 5:
		var w := rng.randf_range(0.12, 0.3) * (x1 - x0)
		var d := rng.randf_range(0.12, 0.3) * (y1 - y0)
		var p := Vector2(rng.randf_range(x0 + 14.0, x1 - w - 14.0), rng.randf_range(y0 + 14.0, y1 - d - 14.0))
		var q := _box(p.x, p.y, p.x + w, p.y + d)
		pen.quad([q[0], q[1], q[2], q[3]], [h + 0.1, h + 0.1, h + 0.1, h + 0.1], [q[0] / 200.0, q[1] / 200.0, q[2] / 200.0, q[3] / 200.0], Ink.PLAIN, tint.darkened(0.07) if k % 2 == 0 else tint.lightened(0.12), [0.02, 0.02, 0.02, 0.02])
	var n := maxi(2, int((x1 - x0) / 58.0))
	for k in range(1, n):
		var x := lerpf(x0, x1, float(k) / n)
		pen.line(Vector2(x, y0 + 12.0), Vector2(x, y1 - 12.0), h + 0.2, h + 0.2, 0.6, Color(Ink.INK, 0.28), 0.0)
	for k in int((x1 - x0) * (y1 - y0) / 16000.0):  # small pipes and drains
		var p := Vector2(rng.randf_range(x0 + 24.0, x1 - 24.0), rng.randf_range(y0 + 24.0, y1 - 24.0))
		if k % 2 == 0:
			pen.drum(p, 3.0, h, h + 8.0, GREY, GREY, -pen.away, 0.9)
		else:
			_tile(pen, p, 4.0, 4.0, h + 0.4, Color(0.4, 0.42, 0.47))


## The air's way about a roof: a fat silver pipe on small feet, with bands, from a unit to where it goes in.
func _duct(pen, way_: Array, h: float) -> void:
	var lie := h + 9.0
	for k in way_.size() - 1:
		var a: Vector2 = way_[k]
		var b: Vector2 = way_[k + 1]
		var u := (b - a).normalized()
		var n := maxi(1, int(a.distance_to(b) / 34.0))
		for part: Array in [[6.6, Color(0.24, 0.25, 0.3), 0.0], [5.4, Color(0.7, 0.73, 0.77), 0.0], [2.2, Color(0.93, 0.95, 0.97), -1.6]]:
			var v := u.orthogonal() * float(part[0])
			var o: Vector2 = pen.away * -float(part[2])
			pen.bold = true
			pen.quad([a - u * 5.0 - v + o, b + u * 5.0 - v + o, b + u * 5.0 + v + o, a - u * 5.0 + v + o], [lie, lie, lie, lie], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.02), Vector2(0, 0.02)], Ink.PLAIN, part[1], [3.0, 3.0, 3.0, 3.0])
			pen.bold = false
		for j in range(1, n):
			var p := a.lerp(b, float(j) / n)
			pen.line(p - u.orthogonal() * 5.6, p + u.orthogonal() * 5.6, lie + 0.3, lie + 0.3, 0.9, Ink.INK, 0.0)
	var last: Vector2 = way_[-1]
	pen.small_box(Ink._ob(last, Vector2.RIGHT, 13.0, 11.0), h, h + 15.0, Ink.PLAIN, GREY, GREY, 1.5, Ink.RIBS)


## The house on a roof where the stairs and the machines are.
func _hut(pen, at: Vector2, hx: float, hy: float, h: float) -> void:
	pen.small_box(Ink._ob(at, Vector2.RIGHT, hx, hy), h, h + 26.0, Ink.PLAIN, CREAM, STONE, 2.0)
	_flat(pen, at + Vector2(-hx * 0.5, hy + 0.5), at + Vector2(-hx * 0.5 + 12.0, hy + 0.5), h, h + 19.0, Color(0.42, 0.46, 0.52))
	for k in 3:
		pen.level(at + Vector2(0, hy + 0.6), at + Vector2(hx * 0.8, hy + 0.6), h + 9.0 + k * 5.0, 0.7)


## A round skylight: a low ring, a dome of glass on ribs.
func _glass_round(pen, at: Vector2, rad: float, h: float) -> void:
	pen.drum(at, rad, h, h + 7.0, COPE, GLASSY, -pen.away, 1.8)
	for ring in 3:
		var a0 := ring / 3.0 * PI * 0.5
		var a1 := (ring + 1) / 3.0 * PI * 0.5
		for k in 12:
			var a := Vector2.from_angle(k * TAU / 12.0) * rad * 0.92
			var b := Vector2.from_angle((k + 1) * TAU / 12.0) * rad * 0.92
			var d := Ink.dark((a + b).normalized()) * (0.34 - ring * 0.1)
			pen.quad([at + a * cos(a0), at + b * cos(a0), at + b * cos(a1), at + a * cos(a1)], [h + 7.0 + sin(a0) * 14.0, h + 7.0 + sin(a0) * 14.0, h + 7.0 + sin(a1) * 14.0, h + 7.0 + sin(a1) * 14.0],
				[Vector2(k * 0.1, 0.1), Vector2(k * 0.1 + 0.1, 0.1), Vector2(k * 0.1 + 0.1, 0), Vector2(k * 0.1, 0)], Ink.PLAIN, GLASSY if (k + ring) % 3 != 0 else Color(0.78, 0.9, 0.96), [d, d, d, d])
			pen.line(at + a * cos(a0), at + a * cos(a1), h + 7.0 + sin(a0) * 14.0, h + 7.0 + sin(a1) * 14.0, 0.8, Ink.INK, 0.0)
		pen.trace(Ink.ring(at, rad * 0.92 * cos(a0), 12), [h + 7.0 + sin(a0) * 14.0], 1.0)


## A skylight like a tent: four panes to a point.
func _glass_tent(pen, at: Vector2, half: float, h: float) -> void:
	pen.small_box(Ink._ob(at, Vector2.RIGHT, half + 4.0, half + 4.0), h, h + 6.0, Ink.PLAIN, COPE, COPE, 1.5)
	pen.pitched(Ink._ob(at, Vector2.RIGHT, half, half), h + 6.0, 30.0, GLASSY, 1.0, GLASSY, 1.5, Ink.PLAIN)
	for k in 4:
		var a := at + Vector2(half, half).rotated(k * PI * 0.5)
		var b := at + Vector2(half, half).rotated((k + 1) * PI * 0.5)
		for j in range(1, 4):
			var t := j / 4.0
			pen.line(a.lerp(b, t), at + (a.lerp(b, t) - at) * (absf(t - 0.5) * 1.1), h + 6.3, h + 6.3 + 30.0 * (1.0 - absf(t - 0.5) * 1.1), 0.6, Ink.INK, 0.0)
		pen.line(a.lerp(at, 0.5), b.lerp(at, 0.5), h + 21.4, h + 21.4, 0.6, Ink.INK, 0.0)


## A round tower at a corner of the mall, under a roof of tiles.
func _tower(at: Vector2, rad: float, h: float) -> void:
	g.roadside.add(Ink._ob(at, Vector2.RIGHT, rad * 0.8, rad * 0.8), h, INF)
	_big(Ink._ob(at - Ink.away * 34.0, Vector2.RIGHT, rad * 0.7, rad * 0.7), h, func(pen) -> void:  # (put a little forward: drawn after the buildings it joins)
		pen.drum(at, rad, 0.0, h, CREAM, CREAM, -pen.away, 2.6)
		for k in 16:
			var u := Vector2.from_angle(k * TAU / 16.0)
			var v := u.orthogonal() * rad * 0.1
			for y: float in [44.0, h - 46.0]:
				_flat(pen, at + u * (rad * 0.985) - v, at + u * (rad * 0.985) + v, y, y + 26.0, Color(0.46, 0.6, 0.7), u.angle())
		for y: float in [36.0, h - 12.0]:
			pen.trace(Ink.ring(at, rad + 0.6, 24), [y], 1.6)
		for k in 20:  # its tiles
			var a := Vector2.from_angle(k * TAU / 20.0) * (rad + 9.0)
			var b := Vector2.from_angle((k + 1) * TAU / 20.0) * (rad + 9.0)
			var d := Ink.dark((a + b).normalized()) * 0.42
			pen.quad([at + a, at + b, at, at], [h, h, h + 34.0, h + 34.0], [Vector2(k * 0.12, 0.28), Vector2(k * 0.12 + 0.12, 0.28), Vector2(k * 0.12 + 0.06, 0), Vector2(k * 0.12 + 0.06, 0)], Ink.TILES, Color(0.85, 0.48, 0.32), [d, d, d, d])
			if k % 2 == 0:
				pen.line(at + a, at, h + 0.4, h + 34.4, 0.8, Ink.INK, 0.0)
		pen.trace(Ink.ring(at, rad + 9.0, 24), [h], 2.2)
		pen.upright(at, h + 32.0, h + 52.0, 1.6, pen.across), false)


## A flat oblong of solid paint at height h.
func _tile(pen, c: Vector2, hx: float, hy: float, h: float, col: Color) -> void:
	pen.bold = true
	pen.quad([c + Vector2(-hx, -hy), c + Vector2(hx, -hy), c + Vector2(hx, hy), c + Vector2(-hx, hy)], [h, h, h, h], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.1), Vector2(0, 0.1)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
	pen.bold = false


## A round of solid paint at height h.
func _round_tile(pen, c: Vector2, rad: float, h: float, col: Color, n := 18) -> void:
	pen.bold = true
	for k in n:
		for q: Vector2 in [c, c + Vector2.from_angle(k * TAU / n) * rad, c + Vector2.from_angle((k + 1) * TAU / n) * rad]:
			pen._corner(q, h, Vector2(0.1, 0.1) + q / 400.0, Ink.PLAIN, col, 3.0, Ink.NO_SIDE)
	pen.bold = false


## A coloured edge round a flat roof, with its inner line.
func _rim(pen, x0: float, y0: float, x1: float, y1: float, h: float, col: Color) -> void:
	var q := _box(x0 + 5, y0 + 5, x1 - 5, y1 - 5)
	var p := _box(x0 + 11, y0 + 11, x1 - 11, y1 - 11)
	for k in 4:
		var n := maxi(1, int(q[k].distance_to(q[(k + 1) % 4]) / 160.0))
		for j in n:
			var a := q[k].lerp(q[(k + 1) % 4], float(j) / n)
			var b := q[k].lerp(q[(k + 1) % 4], float(j + 1) / n)
			var v := (b - a).normalized().orthogonal() * 4.5
			pen.bold = true
			pen.quad([a - v, b - v, b + v, a + v], [h + 0.3, h + 0.3, h + 0.3, h + 0.3], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.02), Vector2(0, 0.02)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
			pen.bold = false
		pen.line(p[k], p[(k + 1) % 4], h + 0.4, h + 0.4, 1.3)


func _sun_panels(pen, x: float, y: float, n: int, h: float) -> void:
	for k in n:
		for row in 2:
			var c := Vector2(x + k * 64, y + row * 34)
			_plate(pen, [c + Vector2(-28, 12), c + Vector2(28, 12), c + Vector2(28, -12), c + Vector2(-28, -12)], [h + 2.0, h + 2.0, h + 11.0, h + 11.0], Color(0.2, 0.34, 0.62), 1.2)
			for i in 4:
				pen.line(c + Vector2(-17 + i * 11, 12), c + Vector2(-17 + i * 11, -12), h + 2.4, h + 11.4, 0.7, Color(0.8, 0.88, 0.96), 0.0)
			pen.line(c + Vector2(-28, 0), c + Vector2(28, 0), h + 6.9, h + 6.9, 0.7, Color(0.8, 0.88, 0.96), 0.0)


## Something that turns round: drawn about its own middle by `fn`, at `at`, its foot h up.
func _spin_up(at: Vector2, h: float, rad: float, fast: float, fn: Callable, over := 0.0) -> void:
	_towers(func() -> void:
		var tw: Dictionary = g.towers._new(Ink._ob(at - Ink.away * over, Vector2.RIGHT, rad, rad), 0.0, INF, false)  # (`over`: drawn after what stands under it)
		var still := Ink.new(g.depth, {}, rng)
		_round_tile(still, at, 1.0, h, NAVY, 3)
		g.towers._finish(tw, still)
		var turn := Node2D.new()
		turn.position = at
		tw["node"].add_child(turn)
		var pen := Ink.new(g.depth, {}, rng)
		fn.call(pen, h)
		pen.build(turn, g.towers.mat)
		spins.append([turn, fast]))


## The car to be won: it turns on a dark stage under lamps, before a wall that says so; a rope keeps people off.
func _prize(jobs: Array, at: Vector2) -> void:
	jobs.append(["disc", at, 96.0, Color(0.78, 0.36, 0.32, 0.5)])
	jobs.append(["ring", at, 96.0, 2.4, Color(Kit.PENCIL, 0.9)])
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 50.0, 50.0), 22.0, func(pen) -> void:
		pen.drum(at, 60.0, 0.0, 12.0, NAVY, NAVY, -pen.away, 2.4)
		_round_tile(pen, at, 56.0, 12.4, Color(0.2, 0.28, 0.46), 28)
		pen.trace(Ink.ring(at, 50.0, 28), [12.8], 1.6, GOLD)
		for k in 20:  # lamps in its edge
			var p := at + Vector2.from_angle(k * TAU / 20.0) * 60.4
			var v := (p - at).normalized().orthogonal() * 2.6
			_flat(pen, p - v, p + v, 4.0, 9.0, LIT, (p - at).angle()))
	_spin_up(at, 13.0, 46.0, 0.5, func(pen, h: float) -> void:
		pen.level_at(h)
		Cars.draw(pen, "sport", Vector2.ZERO, 0.0, Color(0.16, 0.34, 0.7), {"wing": true, "stripe": WHITE}), 75.0)
	var back := at + Vector2(0, -92)
	Kit.stand(jobs, Ink._ob(back, Vector2.RIGHT, 88.0, 5.0), 78.0, func(pen) -> void:
		for e: float in [-84.0, 84.0]:
			pen.small_box(Ink._ob(back + Vector2(e, -34), Vector2.RIGHT, 4.0, 4.0), 0.0, 60.0, Ink.PLAIN, GOLD, GOLD, 1.4)
		_lean(pen, back, 90.0, 0.0, 1.0, NAVY)  # the board leans back, to be read from the page
		_lean(pen, back, 85.0, 0.05, 0.95, RED)
		_lean_say(pen, "WIN THIS", back, 0.68, 22.0, WHITE)
		_lean_say(pen, "CAR", back, 0.28, 24.0, GOLD))
	moving.append(["blink", back + Vector2(-88, -44), 68.0, 15, back + Vector2(88, -44)])
	for k in 12:
		var p := at + Vector2.from_angle(k * TAU / 12.0) * 84.0
		if p.y > at.y - 60.0:
			var q := at + Vector2.from_angle((k + 1) * TAU / 12.0) * 84.0
			Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 3.0, 3.0), 16.0, func(pen) -> void:
				pen.drum(p, 3.4, 0.0, 2.0, GOLD, GOLD, -pen.away, 0.8)
				pen.stroke(p, p, 0.0, 15.0, pen.across * 1.4, 0.0, Ink.NO_SIDE, GOLD, 0.0)
				pen.trace(PackedVector2Array([p, p.lerp(q, 0.25), p.lerp(q, 0.5), p.lerp(q, 0.75), q]), [14.0, 10.5, 9.5, 10.5, 14.0], 1.5, RED))
			(jobs[-1] as Array).append("loose")
	for k in 9:
		person(at + Vector2.from_angle(-0.35 + k * 0.48) * rng.randf_range(100.0, 118.0))
	moving.append(["balloons", at + Vector2(-112, -60), 10.0])
	moving.append(["balloons", at + Vector2(112, -60), 10.0])


## A board that leans back from `at` (its foot 16 up, its top 64 up and 44 further off): a band of it, and writing on it.
func _lean(pen, at: Vector2, half: float, v0: float, v1: float, col: Color) -> void:
	pen.bold = true
	pen.quad([at + Vector2(-half, -44.0 * v0), at + Vector2(half, -44.0 * v0), at + Vector2(half, -44.0 * v1), at + Vector2(-half, -44.0 * v1)], [16.0 + 48.0 * v0, 16.0 + 48.0 * v0, 16.0 + 48.0 * v1, 16.0 + 48.0 * v1], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
	pen.bold = false


func _lean_say(pen, text: String, at: Vector2, v: float, size: float, col: Color) -> void:
	var x := -(text.length() * 0.86 - 0.24) * 0.5
	pen.bold = true
	for ch in text:
		for part: Array in STROKES.get(ch, []):
			for k in range(0, part.size() - 2, 2):
				var p := Vector2(x + float(part[k]), float(part[k + 1]) - 0.5) * size
				var q := Vector2(x + float(part[k + 2]), float(part[k + 3]) - 0.5) * size
				var d := (q - p).normalized() * size * 0.095
				p -= d * 0.7
				q += d * 0.7
				var ps: Array = []
				var hs: Array = []
				for e: Vector2 in [p - d.orthogonal(), q - d.orthogonal(), q + d.orthogonal(), p + d.orthogonal()]:
					var t := v + e.y / 65.0
					ps.append(at + Vector2(e.x, -44.0 * t + 0.5))
					hs.append(16.5 + 48.0 * t)
				pen.quad(ps, hs, [Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
		x += 0.86
	pen.bold = false


## Years of use: mended patches, cracks, oil where cars have stood, drains, lines that say keep clear.
func _wear() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var jobs: Array = []
	var lot: PackedVector2Array = _ground_lots()[0]
	var box := _bounds(lot)
	for k in 620:
		var at := Vector2(r.randf_range(box.position.x, box.end.x), r.randf_range(box.position.y, box.end.y))
		if not Geometry2D.is_point_in_polygon(at, lot) or Rect2(-60, -640, 3440, 1130).has_point(at) and at.y < 130.0 or at.x > 2400.0 and at.x < 3400.0 and at.y > -600.0 and at.y < 560.0 or k % 5 in [0, 4] and off_lap(at) < ROAD + 50.0:
			continue
		match k % 5:
			0:
				var q := Ink._ob(at, Vector2.from_angle(r.randf_range(-0.06, 0.06)), r.randf_range(20, 64), r.randf_range(14, 40))
				jobs.append(["fill", q, Color(0.3, 0.32, 0.38, 0.12)])
				jobs.append(["poly_c", q + PackedVector2Array([q[0]]), 1.2, Color(0.2, 0.2, 0.25, 0.22)])
			1, 2:
				var p := PackedVector2Array([at])
				var u := Vector2.from_angle(r.randf() * TAU)
				for j in r.randi_range(4, 9):
					u = u.rotated(r.randf_range(-0.6, 0.6))
					p.append(p[-1] + u * r.randf_range(8, 20))
				jobs.append(["poly_c", p, 1.1, Color(0.2, 0.2, 0.25, 0.36)])
			3:
				for j in 4:
					jobs.append(["disc", at + Vector2(r.randf_range(-12, 12), r.randf_range(-12, 12)), r.randf_range(2.5, 9.0), Color(0.16, 0.16, 0.22, 0.14)])
			4:
				jobs.append(["disc", at, 10.0, Color(0.4, 0.42, 0.48, 0.5)])
				jobs.append(["ring", at, 10.0, 1.6, Color(0.2, 0.2, 0.25, 0.75)])
				for j in 4:
					jobs.append(["poly_c", PackedVector2Array([at + Vector2(-7, -6 + j * 4), at + Vector2(7, -6 + j * 4)]), 1.0, Color(0.2, 0.2, 0.25, 0.6)])
	for y: float in [122.0, 152.0]:  # keep clear, before the shops
		var z := PackedVector2Array()
		for k in 60:
			z.append(Vector2(330 + k * 12.5, y + (8.0 if k % 2 == 0 else -8.0)))
		if y < 130.0:
			jobs.append(["poly_c", z, 2.4, Color(YELLOW, 0.95)])
	_put(jobs, true)
