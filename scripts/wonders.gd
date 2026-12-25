extends Node
## The big set pieces (approved 2026-11-28 from preview/bridge_*.png and dam_*.png), drawn with real height
## (depth.gd Solid meshes, absolute heights: the hills are flattened round them) in pencil, with shading,
## hatching and outlines:
##
## - The big bridge: a suspension bridge with five red towers over a wide river. The road crosses it at its
##   own level; the water is far below. Towers, portal beams and cables are drawn over the car, and a soft
##   see-through patch opens round the car under them. Banks of stone with a promenade, a marina, a
##   lighthouse, anchorages, a vista car park; boats moving on the river.
## - The dam (after the Hoover Dam): an arch whose crest the road follows (a long curve to drift). Its curved
##   face falls into a narrow canyon of layered rock; a power plant at its foot, the river leaving it; a lake
##   behind running away up a valley between hills, round a bend and out of sight, with intake towers, a
##   bathtub ring and boats; abutments where the road comes on and off; a visitor centre, pylons.
##
## Both are drawn as a hand draws: pencil outlines gone over twice, faces shaded by the sun facet by facet,
## hachures down slopes, hatching on shaded sides, grain and wear on the roads. Nothing of either is ever
## drawn on the road (the road near them is looked up, and they keep off it).
##
## Both are built in their own frame (the road along -y for the bridge, along +x round the arch for the dam)
## and placed with a node transform, in steps (one part a frame) so nothing stalls. Each is a handful of
## single-draw meshes; boats are their own small meshes moved each frame (never rebuilt).

const Depth = preload("res://scripts/depth.gd")
const Ink = preload("res://scripts/ink.gd")
const DrawNode = preload("res://scripts/draw_node.gd")
const Kit = preload("res://scripts/street_kit.gd")
const Kit2 = preload("res://scripts/street_kit2.gd")
const Kit3 = preload("res://scripts/street_kit3.gd")
const Kit4 = preload("res://scripts/street_kit4.gd")
const PENCIL := Color(0.22, 0.22, 0.26)
const ORANGE := Color(0.78, 0.29, 0.17)
const ORANGE_D := Color(0.6, 0.21, 0.13)
const ORANGE_L := Color(0.86, 0.4, 0.26)
const WATER := Color(0.66, 0.79, 0.9)
const WATER_D := Color(0.52, 0.68, 0.83)
const CONC := Color(0.88, 0.87, 0.84)
const CONC_D := Color(0.72, 0.71, 0.7)
const CONC_DD := Color(0.6, 0.6, 0.6)
const ROCK := Color(0.88, 0.8, 0.68)  # (warm stone)
const ROCK_D := Color(0.71, 0.71, 0.72)
const RED := Color(0.74, 0.1, 0.12, 0.95)
const DECK := Color(0.9, 0.895, 0.88)
const SUN := Vector2(0.55, 0.8)
const LAND := Color(0.965, 0.96, 0.945)  # the ground round a deep thing (the paper's own colour)

## The big bridge's measures, in its own frame (the road along y, the river along x).
const BR_SHORE := 1320.0  # the banks, either side of the middle
const BR_WATER := -140.0  # the river's surface, under the road's level (0)
const BR_TOP := 330.0  # the towers' tops
const BR_TOWERS := [-1100.0, -550.0, 0.0, 550.0, 1100.0]
const BR_HALF := 2050.0  # how far the bridge's drawing reaches along the road either way
const BR_RIVER_HALF := 2600.0  # how far the river runs across either way (out of sight)
## The dam's measures, in its own frame (the arch's centre downstream).
const DAM_RAD := 1150.0
const DAM_ARC := 1.19  # radians of arch (about 68 degrees): the crest road's curve
const DAM_FLOOR := -520.0
const DAM_LAKE := -40.0
const LAKE_LEN := 2200.0  # how far the lake runs upstream (round the bend, far out of sight)
const HILL_W := 600.0  # how far the hills reach back from the lake's shore
const RIM_N := 34  # the canyon's rim, in points 70 apart downstream

var g: Node  # drift.gd
var depth: Node
var r := RandomNumberGenerator.new()
var level_mats := {}  # height -> a material drawing a flat drawing at that height (boats on the water)
var areas: Array = []  # [polygons (world), end_len]: water and canyons no one may stand in (spectators ask)


func setup(game: Node) -> void:
	g = game
	depth = game.depth
	r.randomize()
	# Warm-up: the boats are pencil drawings through the set pieces' height shader; the first time that is
	# drawn Godot compiles it for those kinds of drawing (a 100-350 ms stall). A tiny, invisible drawing of
	# each kind from the start does it while the page loads, never mid-drive.
	var warm := DrawNode.new()
	warm.material = _level_mat(0.0)
	warm.draw_fn = func(c: Node2D):
		var a := Color(1, 1, 1, 0.004)
		c.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(2, 0), Vector2(2, 2)]), a, 1.0, true)
		c.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(2, 1)]), a, 1.0, false)
		c.draw_multiline(PackedVector2Array([Vector2.ZERO, Vector2(1, 1)]), a, 1.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(2, 0), Vector2(0, 2)]), a)
		c.draw_rect(Rect2(0, 0, 1, 1), a)
		c.draw_circle(Vector2.ONE, 1.0, a, true, -1.0, false)
	g.world.add_child(warm)
	RenderingServer.canvas_item_set_custom_rect(warm.get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))  # (never culled)


# ---------------------------------------------------------------- pencil helpers (on a Solid)

func _poly(s, pts: PackedVector2Array, h, col: Color) -> void:  # h: one height, or one per corner
	var tri := Geometry2D.triangulate_polygon(pts)
	for k in range(0, tri.size(), 3):
		var hs: Array = []
		for q in 3:
			hs.append(h[tri[k + q]] if h is Array else h)
		s.poly(PackedVector2Array([pts[tri[k]], pts[tri[k + 1]], pts[tri[k + 2]]]), hs, col)


func _line(s, pts: PackedVector2Array, h, w: float, col: Color, closed := false) -> void:
	var n := pts.size()
	for k in (n if closed else n - 1):
		var ha: float = h[k] if h is Array else h
		var hb: float = h[(k + 1) % n] if h is Array else h
		s.line(pts[k], pts[(k + 1) % n], ha, hb, w, col)
		if w >= 1.2:  # a hand's second pass, a touch off
			var j := Vector2(r.randf_range(-0.8, 0.8), r.randf_range(-0.8, 0.8))
			s.line(pts[k] + j, pts[(k + 1) % n] + j, ha, hb, w * 0.5, Color(col, col.a * 0.5))


func _hatch(s, pts: PackedVector2Array, h: float, gap: float, ang: float, col: Color) -> void:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	var lo := INF
	var hi := -INF
	for q in pts:
		lo = minf(lo, q.dot(n))
		hi = maxf(hi, q.dot(n))
	var x := lo + gap * 0.5
	while x < hi:
		for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([n * x - d * 9000.0, n * x + d * 9000.0]), pts):
			if seg.size() >= 2:
				s.line(seg[0], seg[seg.size() - 1], h + 0.2, h + 0.2, 0.8, col)
		x += gap


## A vertical face, filled, its top edge pencilled, strokes down it when it's in shade.
func _face(s, a: Vector2, b: Vector2, h0a: float, h0b: float, h1a: float, h1b: float, col: Color, strokes := 0) -> void:
	s.wall(a, b, h0a, h0b, h1a, h1b, col)
	s.line(a, b, h1a, h1b, 1.2, Color(PENCIL, 0.8))
	for k in strokes:
		var t := (k + 0.5) / strokes
		s.post(a.lerp(b, t), lerpf(h0a, h0b, t), lerpf(h1a, h1b, t), 0.7, Color(PENCIL, 0.3), b - a)


## A box: shaded, hatched sides away from the sun, outlined edges and top.
func _box(s, foot: PackedVector2Array, h0: float, h1: float, side: Color, top: Color, strokes := 4) -> void:
	for k in 4:
		var a := foot[k]
		var b := foot[(k + 1) % 4]
		var shade := (b - a).orthogonal().normalized().dot(SUN.normalized()) > 0.0
		_face(s, a, b, h0, h0, h1, h1, side.darkened(0.12) if shade else side, strokes if shade else 0)
		s.post(a, h0, h1, 0.9, Color(PENCIL, 0.7), b - a)
	_poly(s, foot, h1, top)
	_line(s, foot, h1, 1.2, Color(PENCIL, 0.85), true)


func _rect(c: Vector2, u: Vector2, hx: float, hy: float) -> PackedVector2Array:
	var n := u.orthogonal()
	return PackedVector2Array([c - u * hx - n * hy, c + u * hx - n * hy, c + u * hx + n * hy, c - u * hx + n * hy])


func _cyl(s, c: Vector2, rad: float, h0: float, h1: float, side: Color, top: Color, n := 16) -> void:
	var ring := PackedVector2Array()
	for k in n:
		ring.append(c + Vector2.from_angle(k * TAU / n) * rad)
	for k in n:
		var shade := Vector2.from_angle((k + 0.5) * TAU / n).dot(SUN.normalized()) > 0.2
		s.wall(ring[k], ring[(k + 1) % n], h0, h0, h1, h1, side.darkened(0.15) if shade else side)
		if shade:
			s.post(ring[k], h0, h1, 0.6, Color(PENCIL, 0.3), ring[(k + 1) % n] - ring[k])
	_poly(s, ring, h1, top)
	_line(s, ring, h1, 1.1, Color(PENCIL, 0.8), true)


func _tree(s, c: Vector2, rad: float) -> void:
	var ring := PackedVector2Array()
	var bumps := r.randi_range(7, 10)
	for k in 20:
		ring.append(c + Vector2.from_angle(k * TAU / 20.0) * rad * (0.85 + 0.15 * absf(sin(k * bumps * PI / 20.0))))
	var sh := PackedVector2Array()
	for q in ring:
		sh.append(q + SUN * rad * 0.9)
	_poly(s, sh, 0.2, Color(0.1, 0.12, 0.14, 0.12))
	var fir := r.randf() < 0.3
	s.stood.append([c, 0.0, rad * 3.0, 12, 2 if fir else r.randi() % 2, (Color(0.3, 0.5, 0.36) if fir else Color(0.48, 0.66, 0.36)).lerp(Color(0.75, 0.72, 0.35), r.randf() * 0.35)])


func _car(s, c: Vector2, ang: float, h: float, col: Color) -> void:
	var f := Vector2.from_angle(ang)
	_box(s, _rect(c, f, 17, 7.5), h + 1.5, h + 7.0, col.darkened(0.3), col, 0)
	_box(s, _rect(c - f, f, 7.5, 6.5), h + 7.0, h + 11.0, Color(0.22, 0.27, 0.35), col.lightened(0.1), 0)


## A lamp's light on a deck, at p in root's own frame.
func _shine(root: Node2D, p: Vector2, toward: Vector2, tall: float) -> void:
	Kit.deck_lamp(root.position + p.rotated(root.rotation), toward.rotated(root.rotation), 0.0, tall)


## A boat, drawn as the docks draw theirs (Kit3: a container ship with its bays, or a small boat with its
## wake), round (0, 0) facing +x, at water level h (moved by its node). Painted once; drawn at that height.
func _boat(kind: String, h: float, parent: Node, placed: Callable) -> void:
	var jobs: Array = []
	var lit: Variant = Kit.lit
	Kit.lit = null  # (it is drawn round (0, 0) and moves: its lamps would stay behind there)
	match kind:
		"ship":
			Kit3.ship(jobs, Vector2.ZERO, Vector2.RIGHT, 300.0, 46.0, r)
		"ferry", "tug":
			Kit3.ship(jobs, Vector2.ZERO, Vector2.RIGHT, 120.0 if kind == "ferry" else 80.0, 26.0 if kind == "ferry" else 20.0, r)
		"moored":
			Kit3.boat(jobs, Vector2.ZERO, Vector2.RIGHT, r, false)
		_:
			Kit3.boat(jobs, Vector2.ZERO, Vector2.RIGHT, r, true)
	Kit.lit = lit
	var n := Node2D.new()
	n.visible = false  # (until it is where it belongs)
	parent.add_child(n)
	_then(func() -> void:  # (a big ship in one step was 8 to 14 ms)
		_boat_up(n, jobs, h)
		placed.call(n)
		n.visible = true)


## What of a boat stands up, and its shadow and wake.
func _boat_up(n: Node2D, jobs: Array, h: float) -> void:
	var flat: Array = []
	var pen: RefCounted = Ink.new(depth, {}, r)
	pen.level_at(h)
	for jb: Array in jobs:
		if jb[0] == "stand":
			(jb[3] as Callable).call(pen)
		elif jb[0] != "prop":
			flat.append(jb)
	var dn := DrawNode.new()  # (its shadow and its wake, flat on the water)
	dn.material = _level_mat(h)
	dn.draw_fn = func(c: Node2D): g.street._paint_pencil(c, flat)
	n.add_child(dn)
	pen.build(n, g.towers.mat)


## A material that draws a flat drawing as if it lay at height `level` (the projection of depth.gd).
func _level_mat(level: float) -> ShaderMaterial:
	if level_mats.has(level):
		return level_mats[level]
	var m: ShaderMaterial = depth.abs_mat.duplicate()  # (the same shader: nothing new to compile)
	m.set_shader_parameter("level", level)
	depth.mats.append(m)
	level_mats[level] = m
	return m


## A stone on the ground: an irregular outline, pale on top, pencilled, hatched on its shaded side, its
## shadow beside it (the game's own rocks are drawn like this).
func _rock(s, c: Vector2, rad: float, h: float) -> void:
	var ring := PackedVector2Array()
	var n := r.randi_range(6, 8)
	var a0 := r.randf() * TAU
	for k in n:
		ring.append(c + Vector2.from_angle(a0 + k * TAU / n + r.randf_range(-0.25, 0.25)) * rad * r.randf_range(0.7, 1.1))
	var sh := PackedVector2Array()
	for q in ring:
		sh.append(q + SUN * rad * 0.45)
	_poly(s, sh, h + 0.1, Color(0.1, 0.12, 0.14, 0.1))
	s.stood.append([c, h, rad * 2.9, 15, [0, 1, 2, 3, 15][r.randi() % 5], Color(0.78, 0.74, 0.66)])


func _tuft(s, c: Vector2, h: float) -> void:  # a bit of scrub: a few short strokes
	for k in 4:
		var a := c + Vector2(r.randf_range(-4, 4), r.randf_range(-2, 2))
		s.line(a, a + Vector2(r.randf_range(-4, 4), r.randf_range(-7, -3)), h, h, 0.9, Color(0.3, 0.33, 0.3, 0.55))


var piece_half := 0.0  # while one of a set piece's steps runs: its own road width (set when it was placed)


## What is left of a step that is too much for one frame: done as a step of its own, right after it.
func _then(step: Callable) -> void:
	var hh := piece_half
	g.street._later(func() -> void:
		piece_half = hh
		step.call()
		piece_half = 0.0)


func _half() -> float:
	if piece_half > 0.0:
		return piece_half
	return g.widths[g.widths.size() - 1] * 0.5


## The road near a set piece, in its frame, bucketed so the distance from anything to it is quick to find.
class Near:
	const CELL := 150.0
	var cells := {}

	func add(p: Vector2) -> void:
		var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		var a = cells.get(key)
		if a == null:
			a = []
			cells[key] = a
		a.append(p)

	func dist(p: Vector2) -> float:  # (anything beyond about 450 counts as far)
		var cx := floori(p.x / CELL)
		var cy := floori(p.y / CELL)
		var best := 1e12
		for yy in range(cy - 3, cy + 4):
			for xx in range(cx - 3, cx + 4):
				var a = cells.get(Vector2i(xx, yy))
				if a == null:
					continue
				for q in a:
					best = minf(best, p.distance_squared_to(q))
		return sqrt(best)


func _add_area(polys: Array, end_len: float) -> void:
	var boxes: Array = []
	for poly in polys:
		var bb := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			bb = bb.expand(q)
		boxes.append(bb)
	areas = areas.filter(func(ar): return float(ar[2]) > g.lens[0] - 4000.0)
	areas.append([polys, boxes, end_len])
	# a crowd placed before this was built (the build comes a few frames after the road) must not stand in it
	if g.crowd != null:
		var before: int = g.crowd.people.size()
		g.crowd.people = g.crowd.people.filter(func(q): return not wet(q["p"]))
		if g.crowd.people.size() != before:
			g.crowd.queue_redraw()


## Whether `p` (in the world) is in a set piece's water or canyon.
func wet(p: Vector2) -> bool:
	for ar in areas:
		for k in (ar[0] as Array).size():
			if (ar[1][k] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, ar[0][k]):
				return true
	return false


## Whether something round `p` (in `frame`'s own coordinates), `rad` across, keeps off the road (the road
## carries on past a set piece wherever it likes: nothing of the set piece may stand on it).
func _off_road(frame: Node2D, p: Vector2, rad: float) -> bool:
	return g.street._clear(frame.to_global(p), 1e9, rad + 20.0)


func _water_marks(s, area: PackedVector2Array, h: float, n: int) -> void:
	var bb := Rect2(area[0], Vector2.ZERO)
	for q in area:
		bb = bb.expand(q)
	for k in n:
		var p := Vector2(r.randf_range(bb.position.x, bb.end.x), r.randf_range(bb.position.y, bb.end.y))
		if Geometry2D.is_point_in_polygon(p, area):
			var l := r.randf_range(10, 34)
			s.line(p, p + Vector2(l, r.randf_range(-1.5, 1.5)), h + 0.3, h + 0.3, 1.1, Color(1, 1, 1, 0.8))


## Boats sailing along their frame's x, round again, only while the car is near.
class Boats extends Node2D:
	var g: Node
	var span := 2400.0
	var ships: Array = []  # [node, speed]

	func _process(delta: float) -> void:
		if g.pos.distance_to(global_position) > span + 2500.0:
			return
		for sh in ships:
			var nd: Node2D = sh[0]
			nd.position.x = wrapf(nd.position.x + float(sh[1]) * delta, -span, span)


# ---------------------------------------------------------------- the big bridge

## Where the big bridge goes: centre `c` on the road, the road heading `ang`. Returns the frame's node.
func big_bridge(c: Vector2, ang: float, end_len: float, parent_under: Node, later: Callable) -> Node2D:
	var hh := _half()  # (its width now: each step runs frames later, when the road ahead may differ)
	var root := Node2D.new()
	root.position = c
	root.rotation = ang + PI * 0.5  # (its frame's -y along the road)
	parent_under.add_child(root)
	root.set_meta("end_len", end_len)
	var over := Node2D.new()
	over.position = c
	over.rotation = root.rotation
	over.set_meta("flat", true)
	var reach := BR_HALF + 600.0  # (the same reach as its flat ground below: the layer over the car only near it)
	over.set_meta("box", Rect2(c - Vector2(reach, reach), Vector2(reach, reach) * 2.0))
	g.over_group.add_child(over)
	depth.flats.append([c, BR_HALF + 600.0, end_len])
	var to_world := func(p: Vector2) -> Vector2: return c + p.rotated(root.rotation)
	for ty in BR_TOWERS:  # the see-through patch opens round the car under each tower
		depth.holes.append([to_world.call(Vector2(0, ty)), 300.0, end_len])
	depth.decks.append({"node": root, "end_len": end_len})
	depth.decks.append({"node": over, "end_len": end_len})
	var river := PackedVector2Array()
	for q in [Vector2(-BR_RIVER_HALF, -BR_SHORE), Vector2(BR_RIVER_HALF, -BR_SHORE), Vector2(BR_RIVER_HALF, BR_SHORE), Vector2(-BR_RIVER_HALF, BR_SHORE)]:
		river.append(to_world.call(q))
	_add_area([river], end_len)
	later.call(func(): piece_half = hh; _br_water(root); piece_half = 0.0)
	later.call(func(): piece_half = hh; _br_boats(root); piece_half = 0.0)  # (before the banks: the land along them hides what's low beyond them)
	later.call(func(): piece_half = hh; _br_banks(root, 0); piece_half = 0.0)
	later.call(func(): piece_half = hh; _br_banks(root, 1); piece_half = 0.0)
	for part in 2:
		var s := Depth.Solid.new(depth, true)
		for step in 5:
			later.call(func(): piece_half = hh; _br_deck(root, part, s, step); piece_half = 0.0)
	var up := Depth.Solid.new(depth, true)
	for ty: float in BR_TOWERS:
		later.call(func(): piece_half = hh; _br_tower(up, ty); piece_half = 0.0)
	later.call(func(): piece_half = hh; _br_cables(up, over); piece_half = 0.0)
	later.call(func(): piece_half = hh; _br_shore_things(root); piece_half = 0.0)
	later.call(func(): piece_half = hh; _br_approach(root, 1.0); piece_half = 0.0)
	later.call(func(): piece_half = hh; _br_approach(root, -1.0); piece_half = 0.0)
	return root


func _br_river() -> PackedVector2Array:
	var n := PackedVector2Array()
	var s := PackedVector2Array()
	for k in 53:
		var x := -BR_RIVER_HALF + k * BR_RIVER_HALF * 2.0 / 52.0
		n.append(Vector2(x, -BR_SHORE + sin(x * 0.003) * 70.0 + sin(x * 0.011) * 16.0))
		s.append(Vector2(x, BR_SHORE + sin(x * 0.0028 + 1.0) * 70.0 + sin(x * 0.012) * 16.0))
	return n + s


func _br_water(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	var both := _br_river()
	var bank_n := both.slice(0, 53)
	var bank_s := both.slice(53)
	var river := bank_n.duplicate()
	var rs := bank_s.duplicate()
	rs.reverse()
	river.append_array(rs)
	_poly(s, river, BR_WATER, WATER)
	_water_marks(s, river, BR_WATER, 420)
	for k in 50:  # the current: long strokes
		var p := Vector2(r.randf_range(-2500, 2500), r.randf_range(-900, 900))
		s.line(p, p + Vector2(r.randf_range(60, 140), 0), BR_WATER + 0.3, BR_WATER + 0.3, 0.8, Color(0.35, 0.5, 0.7, 0.45))
	for k in 10:  # channel buoys, red one side, green the other
		var p := Vector2(-2200 + k * 480.0, -480.0 if k % 2 == 0 else 480.0)
		_cyl(s, p, 5.0, BR_WATER, BR_WATER + 12, Color(0.8, 0.2, 0.15) if k % 2 == 0 else Color(0.2, 0.55, 0.3), Color(0.92, 0.92, 0.9), 8)
	s.build(root, depth.abs_mat)


func _br_banks(root: Node2D, bi: int) -> void:
	var s = Depth.Solid.new(depth, true)
	var both := _br_river()
	var bank := both.slice(0, 53) if bi == 0 else both.slice(53)
	var e := -1.0 if bi == 0 else 1.0
	for from in [0, 18, 36]:
		_then(func() -> void: _br_slope(s, bank, e, from, mini(from + 18, bank.size() - 1)))
	_then(func() -> void:
		_line(s, bank, BR_WATER + 0.5, 1.4, Color(0.3, 0.45, 0.65, 0.85))
		_br_land(root, s, bank, e))


## The stones down to the water, from one point of the bank to another.
func _br_slope(s: Variant, bank: PackedVector2Array, e: float, from: int, to: int) -> void:
	for k in range(from, to):
		var a := bank[k]
		var b := bank[k + 1]
		var a2 := a + Vector2(0, e * 90.0)
		var b2 := b + Vector2(0, e * 90.0)
		s.poly(PackedVector2Array([a2, b2, b, a]), [0.0, 0.0, BR_WATER, BR_WATER], ROCK)  # the riprap slope
		for q in 2:  # boulders on the slope, and short strokes for the smaller stones
			var t := r.randf()
			var p := a.lerp(b, t) + Vector2(0, e * r.randf_range(8, 80))
			var hh := lerpf(BR_WATER, 0.0, clampf((p - a.lerp(b, t)).length() / 90.0, 0.0, 1.0))
			_cyl(s, p, r.randf_range(4.0, 7.0), hh, hh + 3.0, ROCK_D, ROCK, 5)
		for q in 4:
			var t := r.randf()
			var u := r.randf()
			s.line(a.lerp(b, t).lerp(a2.lerp(b2, t), u), a.lerp(b, t).lerp(a2.lerp(b2, t), u) + Vector2(5, 1), lerpf(BR_WATER, 0.0, u) + 0.4, lerpf(BR_WATER, 0.0, u) + 0.4, 1.4, Color(PENCIL, 0.45))
		s.line(a2, b2, 0.0, 0.0, 1.6, Color(PENCIL, 0.8))


## The land along the top of that bank.
func _br_land(root: Node2D, s: Variant, bank: PackedVector2Array, e: float) -> void:
	for k in bank.size() - 1:  # the land along the bank (it hides the river where it'd show past it)
		var a0 := bank[k] + Vector2(0, e * 90.0)
		var b0 := bank[k + 1] + Vector2(0, e * 90.0)
		s.poly(PackedVector2Array([a0, b0, b0 + Vector2(0, e * 320.0), a0 + Vector2(0, e * 320.0)]), [0.0, 0.0, 0.0, 0.0], LAND)
		s.polyc(PackedVector2Array([a0 + Vector2(0, e * 320.0), b0 + Vector2(0, e * 320.0), b0 + Vector2(0, e * 560.0), a0 + Vector2(0, e * 560.0)]), [0.0, 0.0, 0.0, 0.0], [LAND, LAND, Color(LAND, 0.0), Color(LAND, 0.0)])
	var lawn := Color(0.7, 0.84, 0.56)
	var dwb: float = _half() + 40.0
	for k in bank.size() - 1:  # a lawn along the top of the bank, fading back into the paper
		var a0 := bank[k] + Vector2(0, e * 90.0)
		var b0 := bank[k + 1] + Vector2(0, e * 90.0)
		if absf(a0.x) < dwb or absf(b0.x) < dwb or signf(a0.x) != signf(b0.x):
			continue
		s.polyc(PackedVector2Array([a0, b0, b0 + Vector2(0, e * 300.0), a0 + Vector2(0, e * 300.0)]), [0.1, 0.1, 0.1, 0.1], [Color(lawn, 0.5), Color(lawn, 0.5), Color(lawn, 0.0), Color(lawn, 0.0)])
	for off in [130.0, 160.0]:  # a promenade path along the top of the bank
		var path := PackedVector2Array()
		for q in bank:
			path.append(q + Vector2(0, e * off))
		_line(s, path, 0.2, 1.0, Color(PENCIL, 0.45))
	s.build(root, depth.abs_mat)


func _br_boats(root: Node2D) -> void:
	var b := Boats.new()
	b.g = g
	b.span = BR_RIVER_HALF - 200.0
	root.add_child(b)
	for spec in [["ship", -250.0, 18.0], ["ferry", 320.0, -40.0], ["tug", 520.0, -22.0], ["sail", -620.0, 30.0], ["sail", -350.0, -26.0], ["kayak", 760.0, 14.0], ["kayak", 790.0, 16.0]]:
		_then(func() -> void:  # (a boat a step: all of them at once was 17 to 34 ms)
			_boat(spec[0], BR_WATER, b, func(nd: Node2D) -> void:
				nd.position = Vector2(r.randf_range(-2000, 2000), spec[1])
				if float(spec[2]) < 0.0:
					nd.rotation = PI
				b.ships.append([nd, spec[2]])))
	var mar := Vector2(-1500, BR_SHORE - 40)
	_then(func() -> void: _br_marina(b, mar))
	for k in 4:
		for q in 3:
			_then(func() -> void:
				_boat("moored", BR_WATER, root, func(nd: Node2D) -> void:
					nd.position = mar + Vector2(k * 110.0 + 26, -60 - q * 60)
					nd.rotation = PI * 0.5))
	_then(func() -> void: _br_light(root, mar))


## The pontoons of a marina on the south bank.
func _br_marina(b: Node2D, mar: Vector2) -> void:
	var s = Depth.Solid.new(depth, true)
	for k in 4:
		var pc := mar + Vector2(k * 110.0, 0)
		_box(s, _rect(pc + Vector2(0, -120), Vector2.DOWN, 120, 5), BR_WATER + 2, BR_WATER + 6, Color(0.55, 0.42, 0.28), Color(0.72, 0.56, 0.38), 0)
	s.build(b, depth.abs_mat)


## A lighthouse on a rock off the north bank.
func _br_light(root: Node2D, mar: Vector2) -> void:
	var t = Depth.Solid.new(depth, true)
	var lh := Vector2(1650, -BR_SHORE + 150)
	_cyl(t, lh, 40.0, BR_WATER, 6.0, ROCK_D, ROCK, 12)
	for k in 7:
		_cyl(t, lh, 16.0 - k * 0.9, 6.0 + k * 20.0, 6.0 + (k + 1) * 20.0, Color(0.85, 0.2, 0.15) if k % 2 == 0 else Color(0.94, 0.94, 0.92), Color(0.95, 0.95, 0.93), 14)
	_cyl(t, lh, 11.0, 146.0, 160.0, Color(0.98, 0.9, 0.5), Color(0.3, 0.3, 0.32), 12)
	t.build(root, depth.abs_mat)
	if Kit.lit != null:  # after dark: the lighthouse, and a lamp at the end of each pontoon
		for e: Array in [[lh, 155.0, 0.0, 230.0]] + range(4).map(func(k: int) -> Array: return [mar + Vector2(k * 110.0, -150.0), 14.0, BR_WATER, 105.0]):
			Kit.lit.append({"p": root.position + (e[0] as Vector2).rotated(root.rotation), "h": e[1], "z": e[2], "col": Color(1.0, 0.84, 0.56), "reach": e[3], "kind": "lamp"})


## The deck: one surface from the land on one side to the land on the other, fading in from the plain road
## at each end. Asphalt with lanes, a double yellow line, worn tyre tracks, patches, cracks and drains;
## expansion joints; footways with paving joints, railings with balusters, people walking; the shadows of
## the towers' beams and legs across it; the truss along its sides over the water; the piers under it.
func _br_deck(root: Node2D, part: int, s: Variant, step: int) -> void:  # (part 0 the far half with the piers, 1 the near half; five steps each: the piers, the road in three, the rest)
	var half := _half()
	var dw := half + 28.0
	var leg_x := dw + 26.0
	var sun := SUN.rotated(-root.rotation).normalized()  # (the shadows' way, in this frame)
	for ty in (BR_TOWERS if part == 0 and step == 0 else []):  # the piers first (the deck passes over them)
		var pier := PackedVector2Array()
		for k in 20:
			var a := k * TAU / 20.0
			pier.append(Vector2(cos(a) * (leg_x + 60.0), ty + sin(a) * 60.0))
		for k in 20:
			_face(s, pier[k], pier[(k + 1) % 20], BR_WATER, BR_WATER, -40.0, -40.0, CONC if sin(k * TAU / 20.0) < 0.0 else CONC_D)
		_poly(s, pier, -40.0, CONC)
		_line(s, pier, -40.0, 1.3, Color(PENCIL, 0.85), true)
		for k in 5:  # the tide's marks on the pier
			_line(s, PackedVector2Array([pier[k + 2], pier[k + 3]]), BR_WATER + 8.0, 0.9, Color(0.4, 0.5, 0.45, 0.6))
		for e in [-1.0, 1.0]:
			s.line(Vector2(-leg_x, ty + e * 6), Vector2(leg_x, ty + e * 6), -40.0, -34.0, 2.0, ORANGE_D)
			s.line(Vector2(-leg_x, ty + e * 6), Vector2(leg_x, ty + e * 6), -34.0, -40.0, 2.0, ORANGE_D)
	for py in range(-2000, 2050, 200) if step == 0 else []:  # approach piers on the banks' slopes
		if (py > 0) != (part == 0) or absf(py) < BR_SHORE - 60.0 or absf(py) > BR_SHORE + 90.0:
			continue
		for e in [-1.0, 1.0]:
			_box(s, _rect(Vector2(e * (dw - 26), py), Vector2.RIGHT, 9, 9), BR_WATER, -12.0, CONC_D, CONC, 2)
	var joints: Array = []  # where the deck has expansion joints (over each tower, at the banks)
	for ty in BR_TOWERS:
		joints.append(ty)
	joints.append_array([BR_SHORE + 90.0, -BR_SHORE - 90.0])
	if step == 0:
		return
	var k := (step - 1) * 17 + part * 51 if step < 4 else 102  # (the halves meet at 0, 40 a piece)
	var to := mini(k + 17, 102)
	var y := 2040.0 - k * 40.0
	var asphalt := Color(0.86, 0.855, 0.84)
	while k < to:
		var y2 := y - 40.0
		var over_water := absf(y) < BR_SHORE + 90.0
		var fa := 1.0 - smoothstep(BR_HALF - 340.0, BR_HALF, absf(y))  # the fade from the plain road
		var fb := 1.0 - smoothstep(BR_HALF - 340.0, BR_HALF, absf(y2))
		var railed := absf(y) < BR_HALF - 110.0
		s.polyc(PackedVector2Array([Vector2(-half, y), Vector2(half, y), Vector2(half, y2), Vector2(-half, y2)]), [0.0, 0.0, 0.0, 0.0], [Color(asphalt, fa), Color(asphalt, fa), Color(asphalt, fb), Color(asphalt, fb)])
		for e in [-1.0, 1.0]:  # the footways (paving, a lighter grey)
			var fw := Color(0.93, 0.925, 0.91)
			s.polyc(PackedVector2Array([Vector2(e * half, y), Vector2(e * dw, y), Vector2(e * dw, y2), Vector2(e * half, y2)]), [0.0, 0.0, 0.0, 0.0], [Color(fw, fa), Color(fw, fa), Color(fw, fb), Color(fw, fb)])
		var m := minf(fa, fb)
		# markings: edge lines, lane dashes, the double yellow line in the middle
		for e in [-1.0, 1.0]:
			s.line(Vector2(e * (half - 9), y), Vector2(e * (half - 9), y2), 0.5, 0.5, 1.6, Color(1, 1, 1, 0.95 * m))
			s.line(Vector2(e * half * 0.5, y - 2), Vector2(e * half * 0.5, y - 20), 0.5, 0.5, 1.7, Color(1, 1, 1, 0.95 * m))
			s.line(Vector2(e * 2.4, y), Vector2(e * 2.4, y2), 0.5, 0.5, 1.4, Color(0.92, 0.74, 0.18, 0.95 * m))
			for lane in [0.25, 0.75]:  # tyre tracks, worn darker
				for w in [-11.0, 11.0]:
					var x: float = e * half * lane + w
					s.line(Vector2(x, y), Vector2(x, y2), 0.3, 0.3, 7.0, Color(0.2, 0.2, 0.22, 0.045 * m))
		for q in 5:  # the asphalt's grain
			var p := Vector2(r.randf_range(-half + 4, half - 4), r.randf_range(y2, y))
			s.line(p, p + Vector2(r.randf_range(-2, 2), 1.6), 0.4, 0.4, 1.3, Color(PENCIL, r.randf_range(0.08, 0.2) * m))
		if k % 7 == 3:  # a patch, its edges pencilled
			var pc := Vector2(r.randf_range(-half + 30, half - 30), y - 20)
			var patch := _rect(pc, Vector2.RIGHT, r.randf_range(12, 24), r.randf_range(8, 14))
			_poly(s, patch, 0.35, Color(0.8, 0.795, 0.78, m))
			_line(s, patch, 0.45, 0.8, Color(PENCIL, 0.3 * m), true)
		if k % 5 == 1:  # a crack, wandering
			var a := Vector2(r.randf_range(-half + 10, half - 10), y - r.randf_range(4, 30))
			var pts := PackedVector2Array([a])
			for q in 4:
				a += Vector2(r.randf_range(-7, 7), r.randf_range(-9, -4))
				pts.append(a)
			_line(s, pts, 0.45, 0.7, Color(PENCIL, 0.35 * m))
		for e in [-1.0, 1.0]:
			if k % 3 == 0:  # drains along the gutters
				_poly(s, _rect(Vector2(e * (half - 4), y - 20), Vector2.DOWN, 5, 2.5), 0.4, Color(0.3, 0.3, 0.32, 0.8 * m))
			for q in 4:  # paving joints across the footway
				var py := y - 5.0 - q * 10.0
				s.line(Vector2(e * (half + 3), py), Vector2(e * (dw - 3), py), 0.4, 0.4, 0.6, Color(PENCIL, 0.22 * m))
			s.line(Vector2(e * (half + 3), y), Vector2(e * (half + 3), y2), 0.6, 0.6, 1.0, Color(PENCIL, 0.6 * m))  # the kerb
			var x: float = e * dw
			if over_water:  # the truss: a deep orange lattice along the deck's side
				_face(s, Vector2(x, y), Vector2(x, y2), -30.0, -30.0, 0.0, 0.0, ORANGE if e > 0 else ORANGE_D)
				s.line(Vector2(x, y), Vector2(x, y2), -30.0 if k % 2 == 0 else 0.0, 0.0 if k % 2 == 0 else -30.0, 1.4, ORANGE_D)
				s.line(Vector2(x, y), Vector2(x, y2), -15.0, -15.0, 0.8, ORANGE_D)
			if railed:  # the railing on posts, balusters between (on land, a concrete parapet)
				var rx: float = e * (dw - 2)
				_face(s, Vector2(rx, y), Vector2(rx, y2), 0.0, 0.0, 6.0, 6.0, ORANGE if over_water else CONC)
				s.post(Vector2(rx, y), 6.0, 16.0, 1.2, Color(ORANGE_D if over_water else PENCIL, 0.85), Vector2.DOWN)
				for q in 3:
					s.post(Vector2(rx, y - 10.0 - q * 10.0), 6.0, 16.0, 0.6, Color(ORANGE_D if over_water else PENCIL, 0.55), Vector2.DOWN)
				s.line(Vector2(rx, y), Vector2(rx, y2), 16.0, 16.0, 1.3, ORANGE_D if over_water else Color(0.4, 0.42, 0.46))
			s.line(Vector2(e * half, y), Vector2(e * half, y2), 0.7, 0.7, 2.6, Color(RED, RED.a * m))
			if over_water and r.randf() < 0.14:  # someone walking (a head and shoulders, seen from above)
				var pp := Vector2(e * r.randf_range(half + 9, dw - 9), y - r.randf_range(5, 35))
				var col: Color = [Color(0.75, 0.25, 0.2), Color(0.25, 0.4, 0.65), Color(0.3, 0.55, 0.35), Color(0.85, 0.7, 0.2), Color(0.35, 0.35, 0.4)][r.randi() % 5]
				_poly(s, _rect(pp, Vector2.RIGHT, 4.2, 2.6), 9.0, col)
				_cyl(s, pp, 2.3, 9.0, 11.0, Color(0.3, 0.22, 0.16), Color(0.35, 0.26, 0.18), 6)
		y = y2
		k += 1
	if step < 4:
		return
	for jy in joints:  # the expansion joints: steel combs across the road
		var jyf: float = jy
		if (jyf > 0.0) != (part == 0):
			continue
		_poly(s, _rect(Vector2(0, jyf), Vector2.RIGHT, dw - 2, 3), 0.6, Color(0.42, 0.43, 0.46))
		for q in int((dw - 4) * 2.0 / 7.0):
			var qx := -dw + 4.0 + q * 7.0
			s.line(Vector2(qx, jyf - 3), Vector2(qx, jyf + 3), 0.8, 0.8, 0.8, Color(PENCIL, 0.6))
		_line(s, PackedVector2Array([Vector2(-dw + 2, jyf - 3), Vector2(dw - 2, jyf - 3)]), 0.8, 1.0, Color(PENCIL, 0.7))
		_line(s, PackedVector2Array([Vector2(-dw + 2, jyf + 3), Vector2(dw - 2, jyf + 3)]), 0.8, 1.0, Color(PENCIL, 0.7))
	var deck := PackedVector2Array([Vector2(-dw, -BR_SHORE - 90), Vector2(dw, -BR_SHORE - 90), Vector2(dw, BR_SHORE + 90), Vector2(-dw, BR_SHORE + 90)])
	for ty in (BR_TOWERS if part == 1 else []):  # the towers' shadows over the deck: the beams across, the legs slanting
		for bh in [110.0, 180.0, 250.0, BR_TOP - 14.0]:
			var c: Vector2 = Vector2(0, ty) + sun * bh * 0.55
			_poly(s, _rect(Vector2(0, c.y), Vector2.RIGHT, dw, 8), 0.9, Color(0.12, 0.14, 0.2, 0.07))
		for e in [-1.0, 1.0]:
			var a := Vector2(e * leg_x, ty)
			for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, a + sun * BR_TOP * 0.55]), deck):
				if seg.size() >= 2:
					s.line(seg[0], seg[seg.size() - 1], 0.9, 0.9, 26.0, Color(0.12, 0.14, 0.2, 0.08))
	for ly in range(-2000, 2050, 150):  # lamps, alternate sides
		if absf(ly) > BR_HALF - 120 or (ly > 0) != (part == 0):
			continue
		var e := 1.0 if (ly / 150) % 2 == 0 else -1.0
		depth.lamp(s, Vector2(e * (dw - 2), ly), 6.0, Vector2(-e, 0), 44.0, Vector2.DOWN)
		_shine(root, Vector2(e * (dw - 2), ly), Vector2(-e, 0), 48.0)
	for ey in [BR_HALF - 110.0 if part == 0 else -(BR_HALF - 110.0)]:  # where the railings start: a stout end post
		for e in [-1.0, 1.0]:
			_box(s, _rect(Vector2(e * (dw - 2), ey), Vector2.RIGHT, 5, 5), 0.0, 20.0, CONC_D, CONC, 1)
	s.build(root, depth.abs_mat)


## Over the car: the five towers (stepped legs with recessed panels, four portal beams across the road, the
## saddles), the main cables span by span and the suspenders, sign gantries at the ends.
func _br_tower(s: Variant, ty: float) -> void:
	var half := _half()
	var dw := half + 28.0
	var leg_x := dw + 26.0
	for e in [-1.0, 1.0]:
		var c := Vector2(e * leg_x, ty)
		for st in [[-40.0, 120.0, 18.0, 30.0], [120.0, 230.0, 15.0, 26.0], [230.0, BR_TOP, 12.0, 22.0]]:
			_box(s, _rect(c, Vector2.RIGHT, st[2], st[3]), st[0], st[1], ORANGE_D, ORANGE, 6)
			for px in [-0.45, 0.45]:
				s.post(c + Vector2(float(st[2]) * px, st[3]), float(st[0]) + 6.0, float(st[1]) - 6.0, 1.0, ORANGE_D, Vector2.RIGHT)
		_cyl(s, c, 7.0, BR_TOP, BR_TOP + 14.0, ORANGE_D, ORANGE_L, 10)
	for bh in [110.0, 180.0, 250.0, BR_TOP - 14.0]:
		_box(s, _rect(Vector2(0, ty), Vector2.RIGHT, leg_x, 9), bh, bh + 18.0, ORANGE_D, ORANGE, 0)
		s.line(Vector2(-leg_x + 14, ty + 9), Vector2(leg_x - 14, ty + 9), bh + 9.0, bh + 9.0, 1.0, ORANGE_D)
		for q in 6:
			s.post(Vector2(-leg_x + 30.0 + q * (leg_x * 2.0 - 60.0) / 5.0, ty + 9.2), bh + 3.0, bh + 15.0, 0.8, ORANGE_D, Vector2.RIGHT)


func _br_cables(s: Variant, over: Node2D) -> void:
	for e in [-1.0, 1.0]:
		_then(func() -> void: _br_cable(s, e))
	_then(func() -> void:
		_br_gantries(s)
		s.build(over, depth.abs_mat))


func _br_cable(s: Variant, e: float) -> void:
	var leg_x := _half() + 28.0 + 26.0
	var ch := func(yy: float) -> float:
		if absf(yy) > 1100.0:  # down to the anchorage's top
			return lerpf(BR_TOP, 62.0, pow(clampf((absf(yy) - 1100.0) / 500.0, 0.0, 1.0), 0.85))
		var mid := (floorf((yy + 1100.0) / 550.0) + 0.5) * 550.0 - 1100.0
		var t := (yy - mid) / 275.0
		return 40.0 + (BR_TOP - 40.0) * t * t
	var anch_x := _anch_x()
	var yy := 1600.0
	while yy > -1600.0:
		var y2 := yy - 20.0
		var h1: float = ch.call(yy)
		var h2: float = ch.call(y2)
		# past the end towers the cables splay out to the anchorages
		var x1: float = e * lerpf(leg_x, anch_x, clampf((absf(yy) - 1100.0) / 500.0, 0.0, 1.0))
		var x2: float = e * lerpf(leg_x, anch_x, clampf((absf(y2) - 1100.0) / 500.0, 0.0, 1.0))
		s.line(Vector2(x1, yy), Vector2(x2, y2), h1, h2, 3.2, ORANGE_D)
		s.line(Vector2(x1 + 1.5, yy), Vector2(x2 + 1.5, y2), h1 + 0.5, h2 + 0.5, 1.0, ORANGE_L)
		if h1 > 14.0 and absf(yy) < 1100.0:
			s.post(Vector2(x1, yy), 6.0, h1, 0.8, Color(ORANGE_D, 0.9), Vector2.DOWN)
		yy = y2


func _br_gantries(s: Variant) -> void:
	var half := _half()
	var dw := half + 28.0
	for ey in [-1900.0, 1900.0]:  # sign gantries over the road at each end
		for e in [-1.0, 1.0]:
			s.post(Vector2(e * (dw + 8), ey), 0.0, 90.0, 3.0, Color(0.45, 0.46, 0.5), Vector2.DOWN)
		_box(s, _rect(Vector2(0, ey), Vector2.RIGHT, dw + 12, 4), 84.0, 92.0, Color(0.4, 0.42, 0.46), Color(0.5, 0.52, 0.56), 0)
		for e in [-1.0, 1.0]:
			_box(s, _rect(Vector2(e * half * 0.5, ey), Vector2.RIGHT, 42, 2.5), 92.0, 118.0, Color(0.15, 0.4, 0.25), Color(0.2, 0.48, 0.3), 0)
			for q in 3:  # its lettering, white strokes
				s.line(Vector2(e * half * 0.5 - 30 + q * 22, ey - 2.6), Vector2(e * half * 0.5 - 14 + q * 22, ey - 2.6), 112.0 - q * 0.0, 112.0, 1.3, Color(1, 1, 1, 0.9))


func _anch_x() -> float:
	return _half() + 28.0 + 130.0


## On the banks: the anchorages where the cables go into the ground, a vista car park with a visitor
## building, lamps and trees along the promenades.
func _br_shore_things(root: Node2D) -> void:  # (in steps: at once it was 5 to 11 ms)
	var s = Depth.Solid.new(depth, true)
	for ay in [-1650.0, 1650.0]:
		_then(func() -> void: _br_anchorage(s, ay))
	for bi in [-1.0, 1.0]:
		_then(func() -> void: _br_trees(root, s, bi))
	_then(func() -> void: s.build(root, depth.abs_mat))


## The anchorages on one bank: stepped concrete, the cables going into their tops.
func _br_anchorage(s: Variant, ay: float) -> void:
	var ax := _anch_x()
	for e in [-1.0, 1.0]:
		var c := Vector2(e * ax, ay)
		var toward := Vector2(0, -signf(ay))  # (towards the river)
		_box(s, _rect(c, Vector2.RIGHT, 52, 100), 0.0, 34.0, CONC_D, CONC, 8)
		_box(s, _rect(c + toward * 26, Vector2.RIGHT, 40, 58), 34.0, 56.0, CONC_D, CONC, 5)
		_box(s, _rect(c + toward * 40, Vector2.RIGHT, 26, 26), 56.0, 66.0, CONC_D, Color(0.82, 0.8, 0.76), 3)
		_hatch(s, _rect(c - toward * 50, Vector2.RIGHT, 52, 48), 34.2, 6.0, 0.7, Color(PENCIL, 0.15))
		for q in 5:  # art-deco grooves down its long faces
			s.post(c + Vector2(-46 + q * 23, -100.2 * toward.y), 4.0, 30.0, 1.0, Color(PENCIL, 0.35), Vector2.RIGHT)


func _br_trees(root: Node2D, s: Variant, bi: float) -> void:
	var leg_x := _half() + 28.0 + 26.0
	for k in 12:
		var x := r.randf_range(-BR_RIVER_HALF + 200, BR_RIVER_HALF - 200)
		if absf(x) < leg_x + 260.0:
			continue
		var p := Vector2(x, bi * (BR_SHORE + 230.0 + r.randf_range(0, 80)))
		if not _off_road(root, p, 30.0):
			continue
		_tree(s, p, r.randf_range(16, 26))
		if k % 3 == 0:
			depth.lamp(s, Vector2(x + 40, bi * (BR_SHORE + 125.0)), 0.0, Vector2(0, -bi), 34.0, Vector2.RIGHT)
			_shine(root, Vector2(x + 40, bi * (BR_SHORE + 125.0)), Vector2(0, -bi), 32.0)


## The way onto the bridge at one end (`sy` +1 the far bank in its frame, -1 the near one): it isn't a plain
## road that suddenly becomes a bridge. Grass verges with a row of trees along the road, art-deco pylons
## where the suspension span begins, and on either side something of the town: an old brick fort, a toll
## office with its car park, a lookout in a park, a plaza with flags; houses behind.
func _br_approach(root: Node2D, sy: float) -> void:
	var s = Depth.Solid.new(depth, true)
	var half := _half()
	var dw := half + 28.0
	for e in [-1.0, 1.0]:
		# the verge: grass fading in from the paper, a hedge line, a row of trees
		var gx0: float = e * (dw + 6)
		var gx1: float = e * (dw + 80)
		var y0 := sy * (BR_SHORE + 120.0)
		var y1 := sy * (BR_HALF + 140.0)
		var grass := Color(0.7, 0.84, 0.56)
		s.polyc(PackedVector2Array([Vector2(gx0, y0), Vector2(gx1, y0), Vector2(gx1, y1), Vector2(gx0, y1)]), [0.2, 0.2, 0.2, 0.2], [Color(grass, 0.55), Color(grass, 0.0), Color(grass, 0.0), Color(grass, 0.0)])
		s.polyc(PackedVector2Array([Vector2(gx0, y0), Vector2(gx0 + e * 40, y0), Vector2(gx0 + e * 40, y1), Vector2(gx0, y1)]), [0.2, 0.2, 0.2, 0.2], [Color(grass, 0.6), Color(grass, 0.25), Color(grass, 0.0), Color(grass, 0.0)])
		var yy := absf(y0) + 30.0
		while yy < BR_HALF + 100.0:
			var near_thing := (yy > 1400.0 and yy < 1500.0) or (yy > 1530.0 and yy < 1770.0) or (yy > 1870.0 and yy < 1930.0)
			var p := Vector2(e * (dw + 44), sy * yy)
			if not near_thing and _off_road(root, p, 24.0):
				_tree(s, p, r.randf_range(13, 18))
			yy += r.randf_range(58, 76)
		var hedge := PackedVector2Array()
		for q in 30:
			hedge.append(Vector2(e * (dw + 14) + sin(q * 1.7) * 1.5, sy * (BR_SHORE + 140.0 + q * 25.0)))
		_line(s, hedge, 0.6, 1.0, Color(0.35, 0.5, 0.3, 0.6))
		# the pylons where the suspension span begins
		var pc := Vector2(e * (dw + 46), sy * 1450.0)
		if _off_road(root, pc, 30.0):
			_box(s, _rect(pc, Vector2.RIGHT, 22, 30), 0.0, 72.0, CONC_D, CONC, 6)
			_box(s, _rect(pc, Vector2.RIGHT, 17, 24), 72.0, 104.0, CONC_D, CONC, 4)
			_box(s, _rect(pc, Vector2.RIGHT, 11, 17), 104.0, 122.0, CONC_D, Color(0.82, 0.8, 0.76), 2)
			for q in 4:
				s.post(pc + Vector2(-15 + q * 10, 30.2 * sy), 6.0, 66.0, 1.0, Color(PENCIL, 0.4), Vector2.RIGHT)
			_cyl(s, pc, 4.0, 122.0, 130.0, Color(0.85, 0.75, 0.4), Color(1.0, 0.92, 0.6), 8)
	s.build(root, depth.abs_mat)
	_br_town(root, sy, dw)


## Beside the approach at one end: port land and town, drawn exactly as the docks and the town are (the
## street's own kits, baked the same way): container yards, warehouses and yards nearer the river, blocks
## and homes behind. Every plot keeps off the road.
func _br_town(root: Node2D, sy: float, dw: float) -> void:
	var near_kinds := ["containers", "warehouse", "containers", "yard", "warehouse"]
	var far_kinds := ["block", "warehouse", "homes", "block", "shed"]
	for e in [-1.0, 1.0]:
		for row in 2:
			var y0 := 1475.0 if row == 0 else 1715.0
			var y1 := 1690.0 if row == 0 else 1935.0
			var x0 := dw + 200.0
			while x0 < dw + 640.0:  # (two plots deep: further out is never on screen, and each plot costs baking)
				var w := r.randf_range(170.0, 260.0)
				var x1 := x0 + w
				var loc := [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]
				var poly := PackedVector2Array()
				var ok := true
				for q in loc:
					var wp := root.to_global(Vector2(e * q.x, sy * q.y))
					poly.append(wp)
				for q in poly:
					if not g.street._clear(q, 1e9, 40.0):
						ok = false
				var cen := (poly[0] + poly[2]) * 0.5
				if ok and g.street._clear(cen, 1e9, maxf(w, y1 - y0) * 0.5 + 20.0):
					var kinds: Array = near_kinds if row == 0 else far_kinds
					var kind := String(kinds[r.randi() % kinds.size()])
					var end_len := float(root.get_meta("end_len", g.lens[g.lens.size() - 1] + 3200.0))
					g.street._later(func(): _br_plot(Kit.frame(poly), kind, end_len))  # (one plot a step)
				x0 = x1 + r.randf_range(24.0, 50.0)


## One docks-style plot beside the bridge: drawn by the street's kit, then baked like the street's own.
func _br_plot(f: Dictionary, kind: String, end_len: float) -> void:
	var jobs: Array = []
	match kind:
		"containers": Kit2.containers(jobs, f, r, g.street._more)  # (a row a step, on the street's list)
		"warehouse": Kit4.warehouse(jobs, f, r)
		"yard": Kit2.yard(jobs, f, r)
		"homes": Kit4.homes(jobs, f, r)
		"shed": Kit4.shed(jobs, f, r)
		_: Kit.building(jobs, f, r, false)
	g.street._later(func(): g.street._finish({"jobs": jobs, "end_len": end_len}))  # (after its rows)


func bridge_band(c: Vector2, ang: float, wide := true) -> PackedVector2Array:
	var rot := ang + PI * 0.5
	var pts := PackedVector2Array()
	var m := 640.0 if wide else 120.0
	for q in [Vector2(-BR_RIVER_HALF, -BR_SHORE - m), Vector2(BR_RIVER_HALF, -BR_SHORE - m), Vector2(BR_RIVER_HALF, BR_SHORE + m), Vector2(-BR_RIVER_HALF, BR_SHORE + m)]:
		pts.append(c + q.rotated(rot))
	return pts


# ---------------------------------------------------------------- the dam

## The dam on the road's arc: `mid` the arc's middle point, `ang` the road's heading there, `turn` +1 if the
## road turns right round it (the arch's centre on its right), -1 left. Returns the frame's node.
##
## In its frame the arch's centre is at (0, 0) and the crest runs round at DAM_RAD, its middle up at -y.
## Downstream (inside the arch) the face falls into a narrow canyon; upstream (outside) the lake runs away
## up a valley between hills, round a bend and out of sight. The road comes onto the crest from the canyon's
## rims at each end, through an abutment: a joint, art-deco pylons, the crest's surface fading into the road.
func dam(mid: Vector2, ang: float, turn: float, end_len: float, parent_under: Node, later: Callable) -> Node2D:
	var hh := _half()  # (its width now: each step runs frames later, when the road ahead may differ)
	var root := Node2D.new()
	root.rotation = ang
	root.scale = Vector2(1.0, turn)  # (its frame has the centre on +y: mirrored for a left turn)
	root.position = mid - (Vector2(0, -DAM_RAD) * Vector2(1.0, turn)).rotated(ang)  # the arch's centre
	parent_under.add_child(root)
	depth.flats.append([root.position, DAM_RAD + LAKE_LEN + 1300.0, end_len])
	depth.decks.append({"node": root, "end_len": end_len})
	var wet_polys: Array = []
	for poly in [_lake_outline(), _canyon_outline()]:
		var w := PackedVector2Array()
		for q in poly:
			w.append(root.to_global(q))
		wet_polys.append(w)
	_add_area(wet_polys, end_len)
	later.call(func(): piece_half = hh; _dam_prep(root); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_lake(root); piece_half = 0.0)
	for e in [-1.0, 1.0]:  # (small steps: on a phone a bigger one was a 26-38 ms hitch)
		for part in 4:
			later.call(func(): piece_half = hh; _dam_hills(root, e, part); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_floor(root); piece_half = 0.0)
	for e in [-1.0, 1.0]:
		for part in 2:
			later.call(func(): piece_half = hh; _dam_canyon(root, e, part); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_abut(root); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_face(root); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_plant(root); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_rimland(root, -1.0); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_rimland(root, 1.0); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_crest(root); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_ends(root); piece_half = 0.0)
	later.call(func(): piece_half = hh; _dam_rims(root); piece_half = 0.0)
	return root


func _arc(a: float, rr: float) -> Vector2:  # in the dam's frame: its centre at (0, 0), the crest up at -y
	return Vector2.from_angle(a) * rr


func _a0() -> float:
	return -PI * 0.5 - DAM_ARC * 0.5


func _a1() -> float:
	return -PI * 0.5 + DAM_ARC * 0.5


func _crest_w() -> float:
	return _half() + 40.0


## Where the lake's shore leaves the crest on side `e` (-1 the a0 end, +1 the a1 end).
func _p0(e: float) -> Vector2:
	return _arc(_a0() if e < 0.0 else _a1(), DAM_RAD + _crest_w() + 4.0)


## The lake's shore on side `e`, `s` along it upstream from the dam: it widens, wanders in bays and points,
## and the whole valley bends away (so it runs out of sight round the bend).
func _shore(e: float, s: float) -> Vector2:
	var p0 := _p0(e)
	if s <= 0.0:
		return Vector2(p0.x, p0.y - s)
	var f := smoothstep(0.0, 320.0, s)
	var x := p0.x + e * (s * 0.2 + f * (60.0 * sin(s * 0.0031 + e * 1.7) + 26.0 * sin(s * 0.0083 + e * 0.6) + 40.0))
	return Vector2(x + 560.0 * smoothstep(500.0, LAKE_LEN, s), p0.y - s)


func _lake_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	var cw := _crest_w()
	for k in 25:  # along the crest's upstream edge, from the a1 end round to the a0 end
		out.append(_arc(lerpf(_a1(), _a0(), k / 24.0), DAM_RAD + cw + 4.0))
	for k in range(1, 23):
		out.append(_shore(-1.0, k * 100.0))
	for k in range(22, 0, -1):
		out.append(_shore(1.0, k * 100.0))
	return out


## The lake and the hills round it (what the road still to come must keep off).
func _hills_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	var cw := _crest_w()
	for k in 25:
		out.append(_arc(lerpf(_a1(), _a0(), k / 24.0), DAM_RAD + cw + 4.0))
	for k in range(0, 23):
		out.append(_shore(-1.0, k * 100.0) - Vector2(HILL_W, 0))
	for k in range(22, -1, -1):
		out.append(_shore(1.0, k * 100.0) + Vector2(HILL_W, 0))
	return out


## The canyon's rim on side `e`, point `k` downstream (70 apart), from beside the crest's end.
func _rim(e: float, k: int) -> Vector2:
	var st := _arc(_a0() + 0.03 if e < 0.0 else _a1() - 0.03, DAM_RAD - _crest_w() - 8.0)
	var dy := k * 70.0
	var y := st.y + dy
	var f := smoothstep(0.0, 200.0, dy)
	return Vector2(st.x + e * (0.09 * dy + f * (34.0 * sin(y * 0.0042 + e) + 14.0 * sin(y * 0.013 + e * 2.0))), y)


func _rim_floor(e: float, k: int) -> Vector2:  # where its wall meets the floor
	return _rim(e, k) - Vector2(e * (330.0 + 22.0 * sin(k * 0.8 + e)), 0)


func _canyon_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in RIM_N + 1:
		out.append(_rim(-1.0, k))
	for k in range(RIM_N, -1, -1):
		out.append(_rim(1.0, k))
	var cw := _crest_w()
	for k in range(1, 24):  # across the top, along the crest's downstream edge (the face is in it)
		out.append(_arc(lerpf(_a1() - 0.03, _a0() + 0.03, k / 24.0), DAM_RAD - cw - 8.0))
	return out


## The ground the dam takes, in the world: "checks" (the water and the canyon: no road may be in them) and
## "bands" (what the road still to come must keep off: the canyon, the lake and its hills, but never the
## road's own way off the crest, so it is never boxed in).
func dam_areas(root_pos: Vector2, ang: float, turn: float, approaches: Array) -> Dictionary:
	var to_w := func(poly: PackedVector2Array, grow: float) -> PackedVector2Array:
		var p := poly
		if grow != 0.0:
			var gr := Geometry2D.offset_polygon(poly, grow)
			if not gr.is_empty():
				p = gr[0]
		var w := PackedVector2Array()
		for q in p:
			w.append(root_pos + (q * Vector2(1.0, turn)).rotated(ang))
		return w
	var checks: Array = [to_w.call(_lake_outline(), 50.0), to_w.call(_canyon_outline(), 50.0)]
	var bands: Array = [to_w.call(_canyon_outline(), 30.0)]
	var hills: Array = [to_w.call(_hills_outline(), 0.0)]
	for ap in approaches:
		if (ap as PackedVector2Array).size() < 2:
			continue
		for cut in Geometry2D.offset_polyline(ap, 330.0):
			var next: Array = []
			for h in hills:
				var cw: bool = Geometry2D.is_polygon_clockwise(h)
				for q in Geometry2D.clip_polygons(h, cut):
					if Geometry2D.is_polygon_clockwise(q) == cw and q.size() >= 3:
						next.append(q)
			hills = next
	bands.append_array(hills)
	return {"checks": checks, "bands": bands}


## The road near the dam, in its frame (the abutments and the hills keep off it).
func _dam_prep(root: Node2D) -> void:
	var near := Near.new()
	var ordered := PackedVector2Array()
	var road: PackedVector2Array = g.road
	for k in road.size():
		var p := root.to_local(road[k])
		if p.length() < DAM_RAD + LAKE_LEN + 1200.0:
			near.add(p)
			ordered.append(p)
	root.set_meta("near", near)
	root.set_meta("road", ordered)


func _near(root: Node2D) -> Near:
	if not root.has_meta("near"):
		_dam_prep(root)
	return root.get_meta("near")


## The road's way off the crest at one end: from `end` (on the crest), going `away`, `length` long.
func _approach(root: Node2D, end: Vector2, away: Vector2, length: float) -> PackedVector2Array:
	var pts: PackedVector2Array = root.get_meta("road", PackedVector2Array())
	var out := PackedVector2Array()
	var j := -1
	var best := INF
	for k in pts.size():
		var d := pts[k].distance_squared_to(end)
		if d < best:
			best = d
			j = k
	if j < 0 or best > 50.0 * 50.0:
		return out
	var dj := 1
	if j + 1 >= pts.size() or (pts[j + 1] - pts[j]).dot(away) < 0.0:
		dj = -1
	out.append(pts[j])
	var walked := 0.0
	var k := j
	while walked < length and k + dj >= 0 and k + dj < pts.size():
		var step := pts[k].distance_to(pts[k + dj])
		if step > 24.0:
			break  # (a gap: the road left and came back)
		walked += step
		k += dj
		out.append(pts[k])
	return out


## The lake: the water, deeper in its middle, the ripples and reflections, intake towers, the floats strung
## across, and boats.
func _dam_lake(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	var crest_w := _crest_w()
	var lake := _lake_outline()
	_poly(s, lake, DAM_LAKE, WATER)
	var deep := Geometry2D.offset_polygon(lake, -110.0)
	for dp in deep:
		if not Geometry2D.is_polygon_clockwise(dp) == Geometry2D.is_polygon_clockwise(lake):
			continue
		_poly(s, dp, DAM_LAKE + 0.2, Color(WATER_D, 0.45))
	_water_marks(s, lake, DAM_LAKE, 520)
	for k in range(24, lake.size()):  # a soft edge round its shores (where the hills fade out, no hard line)
		var p := lake[k]
		var q := lake[(k + 1) % lake.size()]
		var nrm := (q - p).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((p + q) * 0.5 + nrm * 4.0, lake):
			nrm = -nrm
		s.polyc(PackedVector2Array([p, q, q + nrm * 50.0, p + nrm * 50.0]), [DAM_LAKE, DAM_LAKE, DAM_LAKE, DAM_LAKE], [WATER, WATER, Color(WATER, 0.0), Color(WATER, 0.0)])
	for e in [-1.0, 1.0]:  # the hills' reflections: short dark strokes off the shore
		for k in 60:
			var sv := r.randf_range(60.0, LAKE_LEN - 100.0)
			var p := _shore(e, sv) - Vector2(e * r.randf_range(12, 70), 0)
			s.line(p, p - Vector2(e * r.randf_range(14, 40), r.randf_range(-1, 1)), DAM_LAKE + 0.3, DAM_LAKE + 0.3, 1.2, Color(0.3, 0.42, 0.55, 0.35))
	_then(func() -> void: _dam_intakes(root, s, crest_w))


## The intake towers, the floats and the boats.
func _dam_intakes(root: Node2D, s: Variant, crest_w: float) -> void:
	for k in 4:
		_then(func() -> void: _dam_intake(s, crest_w, k))
	_then(func() -> void: _dam_boom(root, s))


## One of the intake towers out in the lake.
func _dam_intake(s: Variant, crest_w: float, k: int) -> void:
	var a := _a0() + 0.16 if k < 2 else _a1() - 0.16
	var c := _arc(a, DAM_RAD + crest_w + 170.0 + (k % 2) * 170.0)
	_cyl(s, c, 40.0, DAM_LAKE, 96.0, CONC_D, CONC, 20)
	_cyl(s, c, 48.0, 96.0, 110.0, CONC_D, Color(0.82, 0.72, 0.5), 20)
	_cyl(s, c, 28.0, 110.0, 128.0, CONC_D, CONC, 16)
	for q in 8:
		var fa := q * TAU / 8.0
		s.post(c + Vector2.from_angle(fa) * 40.5, DAM_LAKE + 4.0, 94.0, 1.2, Color(PENCIL, 0.45), Vector2.from_angle(fa).orthogonal())
	for q in 3:  # the water lapping round it
		var ring := PackedVector2Array()
		for z in 16:
			ring.append(c + Vector2.from_angle(z * TAU / 16.0) * (48.0 + q * 9.0))
		_line(s, ring, DAM_LAKE + 0.3, 0.8, Color(1, 1, 1, 0.7 - q * 0.2), true)
	var foot := _arc(a, DAM_RAD + crest_w)
	_box(s, _rect(c.lerp(foot, 0.5), Vector2.from_angle(a), (c - foot).length() * 0.5 - 36.0, 5), 0.0, 6.0, CONC_D, CONC, 0)


## The floats across the lake, and its boats.
func _dam_boom(root: Node2D, s: Variant) -> void:
	var boom := PackedVector2Array()  # the floats strung across, shore to shore
	var bl := _shore(-1.0, 520.0) + Vector2(10, 0)
	var br := _shore(1.0, 520.0) - Vector2(10, 0)
	for k in 30:
		var t := k / 29.0
		boom.append(bl.lerp(br, t) + Vector2(0, sin(t * PI) * 160.0))
	_line(s, boom, DAM_LAKE + 2.0, 1.0, Color(PENCIL, 0.8))
	for q in boom:
		_cyl(s, q, 5.0, DAM_LAKE, DAM_LAKE + 5.0, Color(0.85, 0.55, 0.12), Color(0.96, 0.75, 0.25), 8)
	s.build(root, depth.abs_mat)
	var b := Boats.new()  # boats on the lake (up beyond the floats, inside its shores)
	b.g = g
	var by := _p0(-1.0).y - 1150.0
	var mid_x := (_shore(-1.0, 1150.0).x + _shore(1.0, 1150.0).x) * 0.5
	b.span = (_shore(1.0, 1150.0).x - _shore(-1.0, 1150.0).x) * 0.5 - 170.0
	b.position = Vector2(mid_x, by)
	root.add_child(b)
	for spec in [["sail", -260.0, 24.0], ["ferry", 160.0, -36.0], ["sail", 330.0, -20.0], ["kayak", -420.0, 12.0], ["sail", 520.0, 16.0]]:
		_then(func() -> void:  # (a boat a step)
			_boat(spec[0], DAM_LAKE, b, func(nd: Node2D) -> void:
				nd.position = Vector2(r.randf_range(-b.span, b.span), spec[1])
				if float(spec[2]) < 0.0:
					nd.rotation = PI
				b.ships.append([nd, spec[2]])))


## The hills round the lake on side `e` (half `part` of its length a step): the shore's steep bank with its
## white bathtub ring, then slopes up to ridges and down again, softly shaded by the sun, with pencil
## contour lines round them, hachures down the steep and shaded slopes, ridge lines, scrub and boulders,
## fading out into the paper. Near the road they come down to its level, fade out, and never reach it.
func _dam_hills(root: Node2D, e: float, part: int) -> void:
	var s = Depth.Solid.new(depth, true)
	var near := _near(root)
	var half := _half()
	var end := _arc(_a0() if e < 0.0 else _a1(), DAM_RAD)
	var tang := Vector2(sin(_a0()), -cos(_a0())) if e < 0.0 else Vector2(-sin(_a1()), cos(_a1()))
	var cn := tang.orthogonal()
	if cn.dot(-end) < 0.0:
		cn = -cn  # (towards the canyon's side of the road leaving the crest)
	var rows := [0.0, 14.0, 36.0, 70.0, 115.0, 170.0, 235.0, 305.0, 380.0, 450.0, 520.0, HILL_W]
	var cuts := [-280.0, 340.0, 1000.0, 1600.0, LAKE_LEN]
	var s0: float = cuts[part]
	var s1: float = cuts[part + 1]
	var cols: Array = []
	var sv := s0
	while sv <= s1 + 0.1:
		cols.append(sv)
		sv += 70.0
	if float(cols[-1]) < s1 - 0.1:
		cols.append(s1)  # (right up to the next part: there was a bare strip between them)
	var light := Vector3(-0.5, -0.75, 1.1).normalized()
	var P: Array = []  # per column, per row: [pos, h, alpha, side_ok, o, road_ok]
	for cs in cols:
		var col: Array = []
		var sh := _shore(e, cs)
		for o in rows:
			var p := sh + Vector2(e * float(o), 0)
			var d := near.dist(p)
			var sd := -(p - end).dot(cn)  # (how far on the lake's side of the road leaving the crest)
			var side_ok: bool = cs >= 0.0 or sd > -140.0
			var h := _hill_h(e, cs, o)
			if h > 0.0:
				h *= smoothstep(half + 30.0, half + 200.0, d)
			var a := (1.0 - smoothstep(HILL_W - 170.0, HILL_W, o)) * smoothstep(half + 18.0, half + 130.0, d)
			if cs < 0.0:  # (it fades out there rather than stopping on a line)
				a *= smoothstep(-10.0, 110.0, sd) * smoothstep(-280.0, -150.0, cs)
			col.append([p, h, a, side_ok, o, d >= half + 18.0])
		P.append(col)
	# each corner's colour, shaded by the slope round it (so the light changes smoothly, no facets)
	var C: Array = []
	for ci in P.size():
		var col: Array = []
		for ri in rows.size():
			var q: Array = P[ci][ri]
			var qa: Array = P[maxi(ci - 1, 0)][ri]
			var qb: Array = P[mini(ci + 1, P.size() - 1)][ri]
			var qc: Array = P[ci][maxi(ri - 1, 0)]
			var qd: Array = P[ci][mini(ri + 1, rows.size() - 1)]
			var ta := Vector3(qb[0].x - qa[0].x, qb[0].y - qa[0].y, float(qb[1]) - float(qa[1]))
			var tb := Vector3(qd[0].x - qc[0].x, qd[0].y - qc[0].y, float(qd[1]) - float(qc[1]))
			var nn := ta.cross(tb).normalized()
			if nn.z < 0.0:
				nn = -nn
			var b := clampf(nn.dot(light), 0.0, 1.0)
			col.append([_hill_col(float(q[4]), float(q[1]), cols[ci] >= 0.0, 0.8 + 0.28 * b, float(q[2]) if q[5] else 0.0), b, nn])
		C.append(col)
	var so_far := [PackedVector2Array(), []]  # the ridge's line, as far as it has come
	for from in range(0, P.size(), 3):  # (three columns a step: all of them were 8 ms)
		_then(func() -> void: _dam_hill_part(s, P, C, rows.size(), so_far, from, mini(from + 3, P.size())))
	_then(func() -> void: _dam_shore(root, s, e, cols, so_far))


func _dam_hill_part(s: Variant, P: Array, C: Array, n_rows: int, so_far: Array, from: int, to: int) -> void:
	var ridge: PackedVector2Array = so_far[0]
	var ridge_h: Array = so_far[1]
	for ci in range(from, to):
		var best := -1
		for ri in n_rows:
			if P[ci][ri][3] and P[ci][ri][5] and float(P[ci][ri][1]) > 35.0 and (best < 0 or float(P[ci][ri][1]) > float(P[ci][best][1])):
				best = ri
		if best >= 0:
			ridge.append(P[ci][best][0])
			ridge_h.append(float(P[ci][best][1]) + 0.6)
		else:
			if ridge.size() >= 2:
				_line(s, ridge, ridge_h, 1.2, Color(PENCIL, 0.45))
			ridge = PackedVector2Array()
			ridge_h = []
		if ci == P.size() - 1:
			continue
		for ri in n_rows - 1:
			var ids := [[ci, ri], [ci + 1, ri], [ci + 1, ri + 1], [ci, ri + 1]]
			var skip := false
			var any_road_ok := false
			for id in ids:
				if not P[id[0]][id[1]][3]:
					skip = true
				if P[id[0]][id[1]][5]:
					any_road_ok = true
			if skip or not any_road_ok:
				continue
			for tri in [[ids[0], ids[1], ids[2]], [ids[0], ids[2], ids[3]]]:
				var pts3 := PackedVector2Array()
				var hs3: Array = []
				var cs3: Array = []
				var amin := 1.0
				for id in tri:
					var q: Array = P[id[0]][id[1]]
					pts3.append(q[0])
					hs3.append(q[1])
					cs3.append(C[id[0]][id[1]][0])
					amin = minf(amin, (C[id[0]][id[1]][0] as Color).a)
				s.polyc(pts3, hs3, cs3)
				if amin < 0.3 or float(P[tri[0][0]][tri[0][1]][4]) < 36.0:
					continue
				for lv in [15.0, 40.0, 65.0, 90.0, 115.0]:  # contour lines, where a level crosses this triangle
					var cut := PackedVector2Array()
					for z in 3:
						var ha := float(hs3[z])
						var hb := float(hs3[(z + 1) % 3])
						if (ha - lv) * (hb - lv) < 0.0:
							cut.append(pts3[z].lerp(pts3[(z + 1) % 3], (lv - ha) / (hb - ha)))
					if cut.size() == 2:
						s.line(cut[0], cut[1], lv + 0.4, lv + 0.4, 0.8, Color(PENCIL, 0.26 * amin))
				var nn: Vector3 = C[tri[0][0]][tri[0][1]][2]
				var b: float = C[tri[0][0]][tri[0][1]][1]
				var slope := Vector2(nn.x, nn.y).length() / maxf(nn.z, 0.05)
				if slope > 0.22 and (b < 0.6 or r.randf() < 0.4):  # hachures, down the slope
					var down := Vector2(nn.x, nn.y).normalized()
					var u1 := r.randf()
					var u2 := r.randf() * (1.0 - u1)
					var p: Vector2 = pts3[0] + (pts3[1] - pts3[0]) * u1 + (pts3[2] - pts3[0]) * u2
					var hp := float(hs3[0]) + (float(hs3[1]) - float(hs3[0])) * u1 + (float(hs3[2]) - float(hs3[0])) * u2
					var ln := 6.0 + 7.0 * minf(slope, 1.5)
					s.line(p, p + down * ln, hp + 0.5, hp + 0.5 - slope * ln, 0.8, Color(PENCIL, (0.12 + 0.3 * (1.0 - b)) * amin))
			var q00: Array = P[ci][ri]
			var q11: Array = P[ci + 1][ri + 1]
			var mid: Vector2 = (q00[0] + q11[0]) * 0.5
			var mh := (float(q00[1]) + float(q11[1])) * 0.5
			var ma := minf((C[ci][ri][0] as Color).a, (C[ci + 1][ri + 1][0] as Color).a)
			if float(q00[4]) >= 70.0 and ma > 0.6:
				if r.randf() < 0.22:
					_tuft(s, mid + Vector2(r.randf_range(-20, 20), r.randf_range(-20, 20)), mh + 0.6)
				if r.randf() < 0.05:
					_rock(s, mid, r.randf_range(6, 11), mh)
	so_far[0] = ridge
	so_far[1] = ridge_h


func _dam_shore(root: Node2D, s: Variant, e: float, cols: Array, so_far: Array) -> void:
	var near := _near(root)
	var half := _half()
	if so_far[0].size() >= 2:
		_line(s, so_far[0], so_far[1], 1.2, Color(PENCIL, 0.45))
	# the shore line and the top of the bank, pencilled
	var wl := PackedVector2Array()
	var tl := PackedVector2Array()
	for cs in cols:
		if cs < 0.0:
			continue
		var sh := _shore(e, cs)
		wl.append(sh)
		if near.dist(sh + Vector2(e * 36.0, 0)) >= half + 20.0:
			tl.append(sh + Vector2(e * 36.0, 0))
	if wl.size() >= 2:
		_line(s, wl, DAM_LAKE + 0.5, 1.4, Color(0.3, 0.42, 0.6, 0.8))
	if tl.size() >= 2:
		_line(s, tl, 0.6, 1.1, Color(PENCIL, 0.6))
	s.build(root, depth.abs_mat)


func _hill_h(e: float, s: float, o: float) -> float:
	if o < 36.0 and s >= 0.0:  # the bank: from the water up a steep little cliff
		return lerpf(DAM_LAKE, 0.0, smoothstep(0.0, 36.0, o))
	var hh := maxf(62.0 + 42.0 * sin(s * 0.0021 + e * 2.1) + 20.0 * sin(s * 0.0067 + e), 22.0)
	hh *= smoothstep(-280.0, -40.0, s)
	var t := clampf((o - 36.0) / (HILL_W - 36.0), 0.0, 1.0)
	return hh * pow(sin(PI * t), 0.85) * (1.0 + 0.18 * sin(o * 0.035 + s * 0.011))


func _hill_col(o: float, h: float, bank: bool, tone: float, a: float) -> Color:
	var c: Color
	if bank and o < 14.0:
		c = Color(0.62, 0.62, 0.64)  # wet rock at the water
	elif bank and o < 36.0:
		c = Color(0.97, 0.97, 0.96)  # the bathtub ring
	else:  # grass low down, dry earth above, stone at the top
		c = Color(0.82, 0.9, 0.7).lerp(Color(0.92, 0.8, 0.58), smoothstep(15.0, 70.0, h)).lerp(Color(0.74, 0.71, 0.74), smoothstep(75.0, 130.0, h))
	return Color(c.r * tone, c.g * tone, c.b * tone, a)


## One wall of the canyon (`e` its side): broken into rock faces, each shaded by the sun, in bands of
## colour, strata pencilled across (broken here and there), hachures down the shaded faces, cracks and
## gullies, the rim's edge ragged, boulders fallen at its foot. On side -1 also the floor and the river.
func _dam_canyon(root: Node2D, e: float, part: int) -> void:  # (part 0 the upstream half, 1 the rest)
	var s = Depth.Solid.new(depth, true)
	var tj := [0.0, 0.15, 0.36, 0.6, 0.82, 1.0]
	var hj := [0.0, 0.3, 0.55, 0.76, 0.92, 1.0]
	var bands := [Color(0.93, 0.8, 0.62), Color(0.86, 0.66, 0.5), Color(0.92, 0.76, 0.58), Color(0.8, 0.62, 0.52), Color(0.94, 0.84, 0.68)]  # (sandstone)
	var light := Vector3(-0.5, -0.75, 1.1).normalized()
	var G: Array = []  # [pos, h] per row, per k
	for k in RIM_N + 1:
		var col: Array = []
		var top := _rim(e, k)
		var bot := _rim_floor(e, k)
		for j in tj.size():
			var p := top.lerp(bot, tj[j])
			var h := DAM_FLOOR * float(hj[j])
			if j > 0 and j < tj.size() - 1:
				p += Vector2(_hash(k, j) * 12.0, _hash(j, k) * 14.0)
				h += _hash(k * 3, j) * 14.0
			col.append([p, h])
		G.append(col)
	for k in range(0, RIM_N / 2) if part == 0 else range(RIM_N / 2, RIM_N):
		for j in tj.size() - 1:
			var a: Array = G[k][j]
			var b: Array = G[k + 1][j]
			var c: Array = G[k + 1][j + 1]
			var d: Array = G[k][j + 1]
			for tri in [[a, b, c], [a, c, d]]:
				var v0 := Vector3(tri[0][0].x, tri[0][0].y, tri[0][1])
				var v1 := Vector3(tri[1][0].x, tri[1][0].y, tri[1][1])
				var v2 := Vector3(tri[2][0].x, tri[2][0].y, tri[2][1])
				var nn := (v1 - v0).cross(v2 - v0).normalized()
				if nn.z < 0.0:
					nn = -nn
				var lb := clampf(nn.dot(light), 0.0, 1.0)
				var tone := 0.8 + 0.26 * lb + _hash(k, j * 7) * 0.04
				var base: Color = bands[(j + k / 9) % bands.size()]
				_poly(s, PackedVector2Array([tri[0][0], tri[1][0], tri[2][0]]), [tri[0][1], tri[1][1], tri[2][1]], Color(base.r * tone, base.g * tone, base.b * tone))
				if lb < 0.6 or r.randf() < 0.3:  # hachures down the face
					var down := Vector2(nn.x, nn.y).normalized()
					var u1 := r.randf()
					var u2 := r.randf() * (1.0 - u1)
					var p: Vector2 = tri[0][0] + (tri[1][0] - tri[0][0]) * u1 + (tri[2][0] - tri[0][0]) * u2
					var hp := float(tri[0][1]) + (float(tri[1][1]) - float(tri[0][1])) * u1 + (float(tri[2][1]) - float(tri[0][1])) * u2
					s.line(p, p + down * 14.0, hp + 0.5, hp - 18.0, 0.8, Color(PENCIL, 0.16 + 0.3 * (1.0 - lb)))
		for ts in [0.08, 0.22, 0.3, 0.45, 0.52, 0.68, 0.74, 0.88]:  # strata, broken here and there
			if _hash(k, int(ts * 100.0)) < -0.45:
				continue
			var pa := _col_at(G[k], tj, ts)
			var pb := _col_at(G[k + 1], tj, ts + _hash(k + 1, int(ts * 50.0)) * 0.012)
			var heavy := int(ts * 100.0) % 3 == 0
			s.line(pa[0], pb[0], float(pa[1]) + 0.5, float(pb[1]) + 0.5, 1.1 if heavy else 0.7, Color(PENCIL, 0.38 if heavy else 0.22))
		if k % 5 == 2:  # a gully down the wall
			var pts := PackedVector2Array()
			var hs: Array = []
			for j in tj.size():
				pts.append(G[k][j][0] + Vector2(_hash(k, j + 9) * 6.0, 0))
				hs.append(float(G[k][j][1]) + 0.6)
			_line(s, pts, hs, 0.9, Color(PENCIL, 0.45))
		var ra: Vector2 = G[k][0][0]
		var rb: Vector2 = G[k + 1][0][0]
		var inward := (_rim_floor(e, k) - _rim(e, k)).normalized()
		for q in 2:  # the rim's edge, ragged: ticks over into the canyon
			var p := ra.lerp(rb, (q + r.randf()) * 0.5)
			s.line(p, p + inward * r.randf_range(5, 12) + Vector2(0, r.randf_range(-3, 3)), 0.3, -10.0, 0.9, Color(PENCIL, 0.55))
		for q in 2:  # boulders fallen at its foot
			var fp: Vector2 = G[k][tj.size() - 1][0].lerp(G[k + 1][tj.size() - 1][0], r.randf()) + inward * r.randf_range(4, 50)
			_rock(s, fp, r.randf_range(5, 11), DAM_FLOOR)
	var rim_line := PackedVector2Array()
	for k in (range(0, RIM_N / 2 + 1) if part == 0 else range(RIM_N / 2, RIM_N + 1)):
		rim_line.append(G[k][0][0])
	_line(s, rim_line, 0.4, 2.0, Color(PENCIL, 0.85))
	s.build(root, depth.abs_mat)


## The canyon's floor: gravel, and the river leaving the plant, white where it boils out, bars along it.
func _dam_floor(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	if true:
		var fl := PackedVector2Array()
		for k in RIM_N + 1:
			fl.append(_rim_floor(-1.0, k))
		for k in range(RIM_N, -1, -1):
			fl.append(_rim_floor(1.0, k))
		_poly(s, fl, DAM_FLOOR, Color(0.9, 0.85, 0.74))
		for k in 140:  # gravel
			var p := Vector2(r.randf_range(-300, 300), r.randf_range(-400, _rim(1.0, RIM_N).y))
			if Geometry2D.is_point_in_polygon(p, fl):
				s.line(p, p + Vector2(1.6, 0.4), DAM_FLOOR + 0.3, DAM_FLOOR + 0.3, 1.4, Color(PENCIL, 0.2))
		var top_y := -(DAM_RAD - _crest_w() - 640.0) + 10.0
		var bot_y := _rim(1.0, RIM_N).y
		var lb := PackedVector2Array()
		var rb := PackedVector2Array()
		var n := 30
		for q in n + 1:
			var yy := lerpf(top_y, bot_y, q / float(n))
			var cx := 36.0 * sin(yy * 0.003) * smoothstep(top_y, top_y + 300.0, yy)
			var w := lerpf(62.0, 96.0, q / float(n)) + 8.0 * sin(q * 1.3)
			lb.append(Vector2(cx - w, yy))
			rb.append(Vector2(cx + w, yy))
		for side in [lb, rb]:  # gravel bars along it
			for q in n:
				if q % 4 == 1:
					var bar := PackedVector2Array([side[q], side[q + 1], side[q + 1] + (side[q + 1] - Vector2((lb[q + 1].x + rb[q + 1].x) * 0.5, side[q + 1].y)).normalized() * 26.0])
					_poly(s, bar, DAM_FLOOR + 0.3, Color(0.93, 0.9, 0.84))
		var river := lb.duplicate()
		var rr := rb.duplicate()
		rr.reverse()
		river.append_array(rr)
		_poly(s, river, DAM_FLOOR + 0.5, WATER_D)
		_line(s, lb, DAM_FLOOR + 0.8, 1.1, Color(0.3, 0.42, 0.6, 0.8))
		_line(s, rb, DAM_FLOOR + 0.8, 1.1, Color(0.3, 0.42, 0.6, 0.8))
		for q in n:  # white where it boils out of the plant, rapids further down
			for z in (8 if q < 3 else 2):
				var p := lb[q].lerp(rb[q], r.randf()) + Vector2(0, r.randf_range(0, 30))
				s.line(p, p + Vector2(r.randf_range(-10, 10), r.randf_range(10, 24)), DAM_FLOOR + 1.0, DAM_FLOOR + 1.0, 1.3, Color(1, 1, 1, 0.9))
	s.build(root, depth.abs_mat)


func _col_at(col: Array, tj: Array, t: float) -> Array:  # a point down a wall's column, t from rim to foot
	for j in tj.size() - 1:
		if t <= float(tj[j + 1]):
			var f := (t - float(tj[j])) / (float(tj[j + 1]) - float(tj[j]))
			return [(col[j][0] as Vector2).lerp(col[j + 1][0], f), lerpf(col[j][1], col[j + 1][1], f)]
	return col[col.size() - 1]


func _hash(a: int, b: int) -> float:  # a steady random number in -1..1 for a pair of ints
	var x := sin(a * 12.9898 + b * 78.233) * 43758.5453
	return (x - floorf(x)) * 2.0 - 1.0


## The ground along the canyon's rims: rocky desert, opaque near the edge (it hides the canyon's floor
## where the perspective would show it past the rim) and fading into the paper; stones, scrub and a few
## trees on it. It stops short of the road.
func _dam_rimland(root: Node2D, side: float) -> void:
	var s = Depth.Solid.new(depth, true)
	var near := _near(root)
	var half := _half()
	var rows := [0.0, 110.0, 200.0, 300.0]
	var ra := [1.0, 1.0, 0.55, 0.0]
	var e := side
	var P: Array = []
	for k in RIM_N + 1:
		var p0 := _rim(e, k)
		var tg := (_rim(e, mini(k + 1, RIM_N)) - _rim(e, maxi(k - 1, 0))).normalized()
		var out := tg.orthogonal()
		if out.x * e < 0.0:
			out = -out
		var col: Array = []
		for ri in rows.size():
			var p := p0 + out * float(rows[ri])
			var d := near.dist(p)
			col.append([p, d >= half + 18.0, float(ra[ri]) * smoothstep(half + 18.0, half + 130.0, d)])
		P.append(col)
	for from in range(0, RIM_N, 12):
		_then(func() -> void: _dam_rim_part(root, s, e, P, from, mini(from + 12, RIM_N)))
	_then(func() -> void: s.build(root, depth.abs_mat))


func _dam_rim_part(root: Node2D, s: Variant, e: float, P: Array, from: int, to: int) -> void:
	var near := _near(root)
	var half := _half()
	var tint := [Color(0.86, 0.82, 0.64), Color(0.84, 0.88, 0.68), Color(0.88, 0.93, 0.78), Color(0.96, 0.96, 0.93)]  # (dry grass, fading to paper)
	for k in range(from, to):
		for ri in 4 - 1:
			var a: Array = P[k][ri]
			var b: Array = P[k + 1][ri]
			var c: Array = P[k + 1][ri + 1]
			var d: Array = P[k][ri + 1]
			if not (a[1] or b[1] or c[1] or d[1]):
				continue  # (all of it on the road; where only part is, it has faded out there)
			s.polyc(PackedVector2Array([a[0], b[0], c[0], d[0]]), [0.0, 0.0, 0.0, 0.0], [Color(tint[ri], a[2]), Color(tint[ri], b[2]), Color(tint[ri + 1], c[2]), Color(tint[ri + 1], d[2])])
		var m: Array = P[k][1]
		if not m[1] or float(m[2]) < 0.7:
			continue
		for q in 5:  # the ground's grain: stipple and little strokes
			var p: Vector2 = (P[k][0][0] as Vector2).lerp(P[k + 1][1][0], r.randf()) + Vector2(e * r.randf_range(0, 60), 0)
			s.line(p, p + Vector2(r.randf_range(-2, 2), 1.5), 0.3, 0.3, 1.2, Color(PENCIL, 0.2))
		var g: Vector2 = (P[k][1][0] as Vector2).lerp(P[k + 1][2][0], r.randf())
		if near.dist(g) > half + 40.0:
			if r.randf() < 0.35:
				_rock(s, g, r.randf_range(5, 12), 0.0)
			elif r.randf() < 0.5:
				_tuft(s, g, 0.4)
			elif r.randf() < 0.15 and near.dist(g) > half + 60.0:
				_tree(s, g, r.randf_range(10, 15))


## The downstream face, drawn as a hand would: a great curved wall from the crest down to the canyon floor,
## nearly sheer at the top and flaring out at its foot (a real arch-gravity dam's profile, not a flat slope),
## softly shaded in graphite by how each part faces the sun and darker towards its foot; then freehand:
## the lifts it was poured in, as broken, wobbling lines; a few column joints; hatching gathered on the
## shaded side and near the foot; streaks where water has run; the line where it meets the rock.
func _dam_face(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	var crest_w := _crest_w()
	var r0 := DAM_RAD - crest_w
	var n := 48
	var tr := [0.0, 0.06, 0.14, 0.24, 0.36, 0.5, 0.66, 0.83, 1.0]
	var light := Vector3(-0.5, -0.75, 1.1).normalized()
	var base := Color(0.9, 0.895, 0.88)
	var V: Array = []  # [pos, h, colour] per column, per row
	for k in n + 1:
		var a := lerpf(_a0(), _a1(), float(k) / n)
		var u := Vector2.from_angle(a)
		var col: Array = []
		for t in tr:
			var tf: float = t
			var m := 514.0 * 2.2 * pow(1.0 - tf, 1.2) / 640.0  # (its steepness there)
			var nn := Vector3(-u.x * m, -u.y * m, 1.0).normalized()
			var tone := (0.66 + 0.4 * clampf(nn.dot(light), 0.0, 1.0)) * lerpf(1.0, 0.84, smoothstep(0.7, 1.0, tf))
			col.append([_arc(a, r0 - 640.0 * tf), _face_h(tf), Color(base.r * tone, base.g * tone, base.b * tone)])
		V.append(col)
	for k in n:
		for j in tr.size() - 1:
			var q: Array = [V[k][j], V[k + 1][j], V[k + 1][j + 1], V[k][j + 1]]
			s.polyc(PackedVector2Array([q[0][0], q[1][0], q[2][0], q[3][0]]), [q[0][1], q[1][1], q[2][1], q[3][1]], [q[0][2], q[1][2], q[2][2], q[3][2]])
	_then(func() -> void: _dam_pencil(root, s, r0, n, tr, base, V))


## What is drawn on the face.
func _dam_pencil(root: Node2D, s: Variant, r0: float, n: int, tr: Array, base: Color, V: Array) -> void:  # (in steps: at once it was 8 to 12 ms)
	_then(func() -> void: _face_lifts(s, r0))
	_then(func() -> void: _face_streaks(s, r0))
	for q in 4:
		_then(func() -> void: _face_hatch(s, r0, n, tr, base, V))
	_then(func() -> void: _face_edges(root, s, r0, n))


func _face_lifts(s: Variant, r0: float) -> void:
	var at := func(a: float, t: float) -> Array:  # a point on the face: [pos, height]
		return [_arc(a, r0 - 640.0 * t), _face_h(t)]
	for lt in [0.1, 0.19, 0.29, 0.4, 0.52, 0.65, 0.79, 0.9]:  # the lifts: broken, wobbling freehand lines
		var a := _a0() + r.randf_range(0.0, 0.04)
		while a < _a1() - 0.02:
			var a2 := minf(a + r.randf_range(0.06, 0.22), _a1())
			var pts := PackedVector2Array()
			var hs: Array = []
			var steps := 6
			for z in steps + 1:
				var az := lerpf(a, a2, float(z) / steps)
				var tz: float = float(lt) + sin(az * 37.0 + float(lt) * 9.0) * 0.006
				var pa: Array = at.call(az, tz)
				pts.append(pa[0])
				hs.append(float(pa[1]) + 0.5)
			_line(s, pts, hs, r.randf_range(0.6, 1.0), Color(PENCIL, r.randf_range(0.12, 0.3)))
			a = a2 + r.randf_range(0.01, 0.07)


func _face_streaks(s: Variant, r0: float) -> void:
	var at := func(a: float, t: float) -> Array:  # a point on the face: [pos, height]
		return [_arc(a, r0 - 640.0 * t), _face_h(t)]
	for q in 9:  # column joints, irregular, faint and broken
		var a := lerpf(_a0(), _a1(), (q + 0.5 + r.randf_range(-0.3, 0.3)) / 9.0)
		var t0 := r.randf_range(0.0, 0.2)
		while t0 < 0.95:
			var t1 := minf(t0 + r.randf_range(0.12, 0.35), 1.0)
			var pa: Array = at.call(a, t0)
			var pb: Array = at.call(a + r.randf_range(-0.004, 0.004), t1)
			s.line(pa[0], pb[0], float(pa[1]) + 0.5, float(pb[1]) + 0.5, 0.7, Color(PENCIL, r.randf_range(0.1, 0.2)))
			t0 = t1 + r.randf_range(0.03, 0.12)
	for q in 26:  # streaks where water has run down from the crest
		var a := r.randf_range(_a0() + 0.02, _a1() - 0.02)
		var ln := r.randf_range(0.15, 0.55)
		var pts := PackedVector2Array()
		var hs: Array = []
		for z in 5:
			var pa: Array = at.call(a + sin(z * 1.3 + q) * 0.002, ln * z / 4.0)
			pts.append(pa[0])
			hs.append(float(pa[1]) + 0.4)
		_line(s, pts, hs, r.randf_range(2.0, 6.0), Color(0.4, 0.4, 0.42, r.randf_range(0.04, 0.1)))


func _face_hatch(s: Variant, r0: float, n: int, tr: Array, base: Color, V: Array) -> void:
	var at := func(a: float, t: float) -> Array:  # a point on the face: [pos, height]
		return [_arc(a, r0 - 640.0 * t), _face_h(t)]
	for q in 130:  # hatching, gathered where it is turned from the sun and towards its foot
		var a := r.randf_range(_a0() + 0.01, _a1() - 0.01)
		var t := sqrt(r.randf())
		var ki := clampi(int((a - _a0()) / (_a1() - _a0()) * n), 0, n)
		var ji := 0
		while ji < tr.size() - 2 and float(tr[ji + 1]) < t:
			ji += 1
		var tone: float = (V[ki][ji][2] as Color).r / base.r
		if r.randf() > (1.0 - tone) * 2.2 + 0.05:
			continue
		var pa: Array = at.call(a, t)
		var pb: Array = at.call(a + 0.012, minf(t + 0.035, 1.0))
		s.line(pa[0], pb[0], float(pa[1]) + 0.5, float(pb[1]) + 0.5, 0.7, Color(PENCIL, r.randf_range(0.14, 0.32)))


func _face_edges(root: Node2D, s: Variant, r0: float, n: int) -> void:
	var at := func(a: float, t: float) -> Array:  # a point on the face: [pos, height]
		return [_arc(a, r0 - 640.0 * t), _face_h(t)]
	var top := PackedVector2Array()  # the edge under the crest, and the foot where it meets the rock
	var foot := PackedVector2Array()
	for k in n + 1:
		var a := lerpf(_a0(), _a1(), float(k) / n)
		top.append(_arc(a, r0 + sin(k * 2.1) * 0.8))
		foot.append(_arc(a, r0 - 640.0 + sin(k * 1.7) * 3.0))
	_line(s, top, -6.0, 1.2, Color(PENCIL, 0.6))
	_line(s, foot, DAM_FLOOR + 0.6, 1.5, Color(PENCIL, 0.55))
	for q in 8:  # the outlet works at its foot
		var a := lerpf(_a0() + 0.2, _a1() - 0.2, q / 7.0)
		var pa: Array = at.call(a, 0.94)
		_poly(s, _rect(pa[0], Vector2.from_angle(a + PI * 0.5), 7, 4), float(pa[1]) + 1.0, Color(0.3, 0.32, 0.36, 0.45))
	s.build(root, depth.abs_mat)


func _face_h(t: float) -> float:  # the face's height at t from its top (0) to its foot (1): sheer, then flaring
	return -6.0 + (DAM_FLOOR + 6.0) * (1.0 - pow(1.0 - t, 2.2))


## Where the face's ends meet the canyon: rock from the face's edge out to the ground at the rim, so the
## dam sits keyed into the rock (no paper showing between the face and the land).
func _dam_abut(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	var r0 := DAM_RAD - _crest_w()
	var light := Vector3(-0.5, -0.75, 1.1).normalized()
	var stone := Color(0.88, 0.78, 0.64)
	for e in [-1.0, 1.0]:
		var a_end := _a0() if e < 0.0 else _a1()
		var st := _rim(e, 0)
		var rows: Array = []
		for z in 11:
			var t := z / 10.0
			var f := _arc(a_end, r0 - 640.0 * t)
			var kf := clampf((f.y - st.y) / 70.0, 0.0, float(RIM_N - 1))
			var k0 := int(kf)
			var rim_x := lerpf(_rim(e, k0).x, _rim(e, k0 + 1).x, kf - k0)
			var ox: float = minf(f.x - 30.0, rim_x) if e < 0.0 else maxf(f.x + 30.0, rim_x)
			var o := Vector2(ox, f.y)
			var hf := _face_h(t)
			var m := f.lerp(o, 0.45) + Vector2(0, _hash(z, int(e * 3.0)) * 8.0)
			rows.append([[f, hf + 1.0], [m, hf * 0.5 + _hash(z, 5) * 10.0], [o, 0.0]])
		for z in 10:
			for c in 2:
				var q: Array = [rows[z][c], rows[z][c + 1], rows[z + 1][c + 1], rows[z + 1][c]]
				var v0 := Vector3(q[0][0].x, q[0][0].y, q[0][1])
				var v1 := Vector3(q[1][0].x, q[1][0].y, q[1][1])
				var v2 := Vector3(q[2][0].x, q[2][0].y, q[2][1])
				var nn := (v1 - v0).cross(v2 - v0).normalized()
				if nn.z < 0.0:
					nn = -nn
				var tone := 0.78 + 0.28 * clampf(nn.dot(light), 0.0, 1.0)
				var col := Color(stone.r * tone, stone.g * tone, stone.b * tone)
				_poly(s, PackedVector2Array([q[0][0], q[1][0], q[2][0], q[3][0]]), [q[0][1], q[1][1], q[2][1], q[3][1]], col)
				for w in 3:  # strokes down the rock
					var p: Vector2 = (q[0][0] as Vector2).lerp(q[2][0], r.randf())
					var hp := lerpf(float(q[0][1]), float(q[2][1]), 0.5)
					s.line(p, p + Vector2(e * r.randf_range(4, 10), r.randf_range(-3, 3)), hp + 0.6, hp - 8.0, 0.8, Color(PENCIL, 0.18 + 0.25 * (1.0 - tone)))
		var edge := PackedVector2Array()
		var eh: Array = []
		for z in 11:
			edge.append(rows[z][0][0])
			eh.append(float(rows[z][0][1]) + 0.5)
		_line(s, edge, eh, 1.2, Color(PENCIL, 0.55))
	s.build(root, depth.abs_mat)


## The crest: the road across it (the crest's own surface: lanes, a double yellow line, worn tyre tracks,
## the joints between the dam's blocks, drains), footways, art-deco parapets with lamps on little towers,
## the red edges of the road, the elevator towers on its upstream side.
func _dam_crest(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	var half := _half()
	var crest_w := half + 40.0
	var n := 64
	for from in range(0, n, 16):
		_then(func() -> void: _dam_road(s, half, crest_w, n, from))
	for e in [-1.0, 1.0]:
		_then(func() -> void: _dam_parapets(root, s, e, half, crest_w, n))
	_then(func() -> void: _dam_lifts(root, s, crest_w))


## A quarter of the road along the crest.
func _dam_road(s: Variant, half: float, crest_w: float, n: int, from: int) -> void:
	for k in range(from, from + 16):
		var a := lerpf(_a0(), _a1(), float(k) / n)
		var b := lerpf(_a0(), _a1(), float(k + 1) / n)
		_poly(s, PackedVector2Array([_arc(a, DAM_RAD - half), _arc(b, DAM_RAD - half), _arc(b, DAM_RAD + half), _arc(a, DAM_RAD + half)]), 0.0, Color(0.87, 0.865, 0.85))
		for e in [-1.0, 1.0]:  # footways
			var r0: float = DAM_RAD + e * half
			var r1: float = DAM_RAD + e * crest_w
			_poly(s, PackedVector2Array([_arc(a, r0), _arc(b, r0), _arc(b, r1), _arc(a, r1)]), 0.0, Color(0.93, 0.925, 0.91))
			s.line(_arc(a, (r0 + r1) * 0.5 - e * 8.0), _arc(a, (r0 + r1) * 0.5 + e * 8.0), 0.3, 0.3, 0.6, Color(PENCIL, 0.2))
			# markings: the edge line, tyre tracks
			s.line(_arc(a, DAM_RAD + e * (half - 9)), _arc(b, DAM_RAD + e * (half - 9)), 0.5, 0.5, 1.6, Color(1, 1, 1, 0.95))
			s.line(_arc(a, DAM_RAD + e * 2.4), _arc(b, DAM_RAD + e * 2.4), 0.5, 0.5, 1.4, Color(0.92, 0.74, 0.18, 0.95))
			for w in [-11.0, 11.0]:
				var rr: float = DAM_RAD + e * half * 0.5 + w
				s.line(_arc(a, rr), _arc(b, rr), 0.3, 0.3, 7.0, Color(0.2, 0.2, 0.22, 0.045))
			if k % 5 == 2:  # drains
				var dc := _arc((a + b) * 0.5, DAM_RAD + e * (half - 4))
				_poly(s, _rect(dc, Vector2.from_angle((a + b) * 0.5 + PI * 0.5), 5, 2.5), 0.4, Color(0.3, 0.3, 0.32, 0.8))
		if k % 4 == 0:  # the joint between two of the dam's blocks, across the road
			s.line(_arc(a, DAM_RAD - crest_w), _arc(a, DAM_RAD + crest_w), 0.4, 0.4, 0.8, Color(PENCIL, 0.3))
		for q in 4:  # the surface's grain
			var p := _arc(lerpf(a, b, r.randf()), DAM_RAD + r.randf_range(-half + 4, half - 4))
			s.line(p, p + Vector2(r.randf_range(-2, 2), 1.6), 0.4, 0.4, 1.3, Color(PENCIL, r.randf_range(0.08, 0.2)))
		if k % 9 == 4:  # a crack
			var p := _arc(lerpf(a, b, 0.5), DAM_RAD + r.randf_range(-half + 10, half - 10))
			var pts := PackedVector2Array([p])
			for q in 4:
				p += Vector2(r.randf_range(-7, 7), r.randf_range(-7, 7))
				pts.append(p)
			_line(s, pts, 0.45, 0.7, Color(PENCIL, 0.35))


func _dam_parapets(root: Node2D, s: Variant, e: float, half: float, crest_w: float, n: int) -> void:
	var edge := PackedVector2Array()
	var par := PackedVector2Array()
	for k in n + 1:
		var a := lerpf(_a0(), _a1(), float(k) / n)
		edge.append(_arc(a, DAM_RAD + e * half))
		par.append(_arc(a, DAM_RAD + e * (crest_w - 4.0)))
	_line(s, edge, 0.7, 2.6, RED)
	for k in n:
		_face(s, par[k], par[k + 1], 0.0, 0.0, 12.0, 12.0, CONC, 2)
		s.post(par[k], 1.0, 11.0, 0.7, Color(PENCIL, 0.3), par[k + 1] - par[k])  # the parapet's panels
	_line(s, par, 12.0, 1.4, Color(PENCIL, 0.85))
	for k in range(3, n - 2, 6):
		var c := par[k]
		var u := (par[k + 1] - par[k]).normalized()
		_box(s, _rect(c, u, 6, 6), 12.0, 26.0, CONC_D, CONC, 1)
		depth.lamp(s, c, 26.0, -c.normalized() * e, 30.0, u)
		_shine(root, c, -c.normalized() * e, 54.0)


func _dam_lifts(root: Node2D, s: Variant, crest_w: float) -> void:
	for k in 4:  # elevator towers on the upstream side
		var a := lerpf(_a0() + 0.12, _a1() - 0.12, k / 3.0)
		var c := _arc(a, DAM_RAD + crest_w + 18.0)
		var u := Vector2.from_angle(a + PI * 0.5)
		_box(s, _rect(c, u, 26, 20), DAM_LAKE, 70.0, CONC_D, CONC, 6)
		_box(s, _rect(c, u, 20, 15), 70.0, 92.0, CONC_D, Color(0.82, 0.7, 0.45), 3)
		for q in 3:  # its windows, tall slits
			s.post(c + u * (-12.0 + q * 12.0) + Vector2.from_angle(a) * 20.2, 20.0, 64.0, 2.4, Color(0.25, 0.3, 0.38, 0.8), u)
	s.build(root, depth.abs_mat)


## Where the road comes onto the crest, at both ends: the crest's surface runs on along the road and fades
## into it (with its lines), a steel joint across, tall art-deco pylons either side, a stone wall along the
## canyon's side, a retaining wall where the hill is cut back on the lake's side, a sign, and a small
## gatehouse with a lay-by where there is room.
func _dam_ends(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	for e in [-1.0, 1.0]:
		_then(func() -> void: _dam_end(root, s, e))
	_then(func() -> void: s.build(root, depth.abs_mat))


func _dam_end(root: Node2D, s: Variant, e: float) -> void:
	var half := _half()
	var crest_w := half + 40.0
	var near := _near(root)
	var a := _a0() if e < 0.0 else _a1()
	var end := _arc(a, DAM_RAD)
	var away := Vector2(sin(a), -cos(a)) if e < 0.0 else Vector2(-sin(a), cos(a))
	var app := _approach(root, end, away, 300.0)
	if app.size() < 4:
		return
	var cn := away.orthogonal()
	if cn.dot(-end) < 0.0:
		cn = -cn  # (the canyon's side)
	var walked := 0.0
	for i in app.size() - 1:
		var p := app[i]
		var q := app[i + 1]
		var u := (q - p).normalized()
		var v := u.orthogonal()
		if v.dot(cn) < 0.0:
			v = -v
		var l2 := walked + p.distance_to(q)
		var fa := 1.0 - smoothstep(0.0, 230.0, walked)
		var fb := 1.0 - smoothstep(0.0, 230.0, l2)
		var sur := Color(0.87, 0.865, 0.85)
		var fw := Color(0.93, 0.925, 0.91)
		s.polyc(PackedVector2Array([p - v * half, q - v * half, q + v * half, p + v * half]), [0.0, 0.0, 0.0, 0.0], [Color(sur, fa), Color(sur, fb), Color(sur, fb), Color(sur, fa)])
		for side in [-1.0, 1.0]:
			s.polyc(PackedVector2Array([p + v * side * half, q + v * side * half, q + v * side * crest_w * lerpf(0.7, 1.0, fb), p + v * side * crest_w * lerpf(0.7, 1.0, fa)]), [0.0, 0.0, 0.0, 0.0], [Color(fw, fa), Color(fw, fb), Color(fw, fb * 0.6), Color(fw, fa * 0.6)])
			s.line(p + v * side * (half - 9), q + v * side * (half - 9), 0.5, 0.5, 1.6, Color(1, 1, 1, 0.95 * fb))
			s.line(p + v * side * 2.4, q + v * side * 2.4, 0.5, 0.5, 1.4, Color(0.92, 0.74, 0.18, 0.95 * fb))
		if i % 2 == 0 and fa > 0.2:
			var gp := p + v * r.randf_range(-half + 4, half - 4)
			s.line(gp, gp + u * 1.6, 0.4, 0.4, 1.3, Color(PENCIL, 0.15 * fa))
		# the stone wall on the canyon's side, the retaining wall on the hill's, both lowering to nothing
		var wa := 9.0 * (1.0 - smoothstep(150.0, 230.0, walked))
		var wb := 9.0 * (1.0 - smoothstep(150.0, 230.0, l2))
		if walked > 6.0 and wa > 0.3:
			var sa := p + v * (crest_w - 6.0)
			var sb := q + v * (crest_w - 6.0)
			_face(s, sa, sb, 0.0, 0.0, wa, wb, Color(0.86, 0.83, 0.77), 0)
			if i % 2 == 0:
				s.post(sa, 0.5, wa - 0.5, 0.7, Color(PENCIL, 0.4), u)
			var ra := p - v * (crest_w - 6.0)
			var rb := q - v * (crest_w - 6.0)
			_face(s, ra, rb, 0.0, 0.0, wa * 1.6, wb * 1.6, Color(0.82, 0.78, 0.72), 0)
			if i % 3 == 0:
				s.post(ra, 0.5, wa * 1.6 - 0.5, 0.7, Color(PENCIL, 0.4), u)
		walked = l2
	# the joint across the road where the crest ends
	var rad := end.normalized()
	var tg := rad.orthogonal()
	_poly(s, _rect(end, rad, crest_w - 4, 3), 0.6, Color(0.42, 0.43, 0.46))
	for q in int((crest_w - 6) * 2.0 / 7.0):
		var qp := end + rad * (-crest_w + 6.0 + q * 7.0)
		s.line(qp - tg * 3, qp + tg * 3, 0.8, 0.8, 0.8, Color(PENCIL, 0.6))
	# the pylons: stepped towers with fluting, a lamp on top
	for side in [-1.0, 1.0]:
		var pc := _arc(a - e * 0.012, DAM_RAD + side * (crest_w - 7.0))
		_box(s, _rect(pc, tg, 9, 9), 0.0, 46.0, CONC_D, CONC, 3)
		_box(s, _rect(pc, tg, 7, 7), 46.0, 58.0, CONC_D, CONC, 1)
		_box(s, _rect(pc, tg, 4.5, 4.5), 58.0, 64.0, CONC_D, Color(0.82, 0.78, 0.7), 0)
		for q in 3:
			s.post(pc + tg * (-5.0 + q * 5.0) + rad * side * 9.2, 4.0, 42.0, 0.8, Color(PENCIL, 0.4), tg)
		_cyl(s, pc, 3.5, 64.0, 70.0, Color(0.85, 0.75, 0.4), Color(1.0, 0.92, 0.6), 8)
	# a sign on the canyon's side, a gatehouse with a lay-by beyond it where there is room
	if app.size() > 22:
		var sp := app[20] + cn * (crest_w + 14.0)
		if near.dist(sp) > half + 20.0:
			s.post(sp, 0.0, 26.0, 1.4, Color(0.4, 0.42, 0.46), away)
			_box(s, _rect(sp, away, 11, 2), 22.0, 34.0, Color(0.5, 0.35, 0.2), Color(0.62, 0.42, 0.24), 0)
	if app.size() > 30:
		var gc := app[26] + cn * (half + 70.0)
		var gu := (app[28] - app[24]).normalized()
		if near.dist(gc) > half + 40.0 and not Geometry2D.is_point_in_polygon(gc, _canyon_outline()):
			var bay := _rect(gc - cn * 26.0, gu, 60, 14)
			_poly(s, bay, 0.3, Color(0.88, 0.87, 0.85))
			_line(s, bay, 0.4, 1.0, Color(PENCIL, 0.5), true)
			_box(s, _rect(gc + cn * 6.0, gu, 15, 11), 0.0, 18.0, Color(0.82, 0.76, 0.66), Color(0.6, 0.38, 0.3), 3)
			_car(s, gc - cn * 26.0 + gu * 22.0, gu.angle(), 0.3, Color(0.25, 0.35, 0.55))


## The power plant at the foot of the face: two long wings either side of the river, transformers on their
## roofs, tall windows on the river side, a gantry crane over them.
func _dam_plant(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	var base_y := -(DAM_RAD - _crest_w() - 640.0)
	var u := Vector2.DOWN
	for e in [-1.0, 1.0]:
		var c := Vector2(e * 125.0, base_y + 140.0)
		var foot := _rect(c, u, 130, 42)
		_box(s, foot, DAM_FLOOR, DAM_FLOOR + 62.0, CONC_D, CONC, 8)
		_hatch(s, _rect(c + Vector2(e * 21, 0), u, 130, 21), DAM_FLOOR + 62.2, 6.0, 0.0, Color(PENCIL, 0.15))
		for k in 6:  # transformers on the roof
			_box(s, _rect(c + u * (-100 + k * 40), u, 9, 12), DAM_FLOOR + 62.0, DAM_FLOOR + 76.0, Color(0.42, 0.42, 0.46), Color(0.55, 0.55, 0.58), 0)
			s.line(c + u * (-100 + k * 40) - Vector2(0, 0), c + u * (-100 + k * 40) + Vector2(-e * 30, 0), DAM_FLOOR + 76.0, DAM_FLOOR + 90.0, 0.8, Color(PENCIL, 0.6))
		for k in 10:  # tall windows on the river side
			s.post(c + u * (-117 + k * 26) - Vector2(e * 42.2, 0), DAM_FLOOR + 10.0, DAM_FLOOR + 54.0, 6.0, Color(0.25, 0.3, 0.4, 0.85), u)
	for q in [-1.0, 1.0]:  # the gantry crane's rails across both wings, its bridge
		s.line(Vector2(-170, base_y + 45 + q * 30.0), Vector2(170, base_y + 45 + q * 30.0), DAM_FLOOR + 80.0, DAM_FLOOR + 80.0, 1.6, Color(0.35, 0.36, 0.4))
	_box(s, _rect(Vector2(0, base_y + 60), Vector2.RIGHT, 170, 5), DAM_FLOOR + 80.0, DAM_FLOOR + 86.0, Color(0.8, 0.55, 0.15), Color(0.92, 0.68, 0.2), 0)
	s.build(root, depth.abs_mat)


## On the rims: a visitor centre with its car park, pylons with lines sagging across the canyon.
func _dam_rims(root: Node2D) -> void:
	var s = Depth.Solid.new(depth, true)
	var near := _near(root)
	var half := _half()
	var vc := _rim(-1.0, 9) + Vector2(-210.0, 0)
	if near.dist(vc) > half + 140.0:
		_cyl(s, vc, 70.0, 0.0, 34.0, CONC_D, CONC, 24)
		_cyl(s, vc, 48.0, 34.0, 48.0, CONC_D, Color(0.8, 0.72, 0.55), 24)
		var lot := vc + Vector2(0, 150)
		if near.dist(lot) > half + 120.0:
			var lr := _rect(lot, Vector2.DOWN, 60, 80)
			_poly(s, lr, 0.3, Color(0.87, 0.87, 0.85))
			_line(s, lr, 0.4, 1.2, Color(PENCIL, 0.6), true)
			for k in 6:
				if r.randf() < 0.75:
					_car(s, lot + Vector2(-40 + (k % 2) * 80, -45 + (k / 2) * 40), 0.0, 0.3, [Color(0.85, 0.85, 0.82), Color(0.7, 0.18, 0.15), Color(0.2, 0.32, 0.55)][k % 3])
	var pylons := [_rim(-1.0, 22) + Vector2(-190, 0), _rim(1.0, 22) + Vector2(190, 0)]
	if near.dist(pylons[0]) < half + 60.0 or near.dist(pylons[1]) < half + 60.0:
		s.build(root, depth.abs_mat)
		return
	for pc in pylons:
		for q in 4:
			s.line(pc + Vector2(-12 + (q % 2) * 24, -12 + (q / 2) * 24), pc, 0.0, 150.0, 1.2, Color(0.4, 0.42, 0.46))
		for hh in [40.0, 80.0, 120.0]:
			s.line(pc - Vector2(10, 0), pc + Vector2(10, 0), hh, hh, 1.0, Color(0.4, 0.42, 0.46))
		s.line(pc - Vector2(36, 0), pc + Vector2(36, 0), 150.0, 150.0, 2.0, Color(0.4, 0.42, 0.46))
	for e in [-30.0, 30.0]:
		var a: Vector2 = pylons[0] + Vector2(0, e)
		var b: Vector2 = pylons[1] + Vector2(0, e)
		for q in 20:
			var t0 := q / 20.0
			var t1 := (q + 1) / 20.0
			s.line(a.lerp(b, t0), a.lerp(b, t1), 150.0 - 110.0 * sin(t0 * PI), 150.0 - 110.0 * sin(t1 * PI), 0.8, Color(PENCIL, 0.6))
	s.build(root, depth.abs_mat)
