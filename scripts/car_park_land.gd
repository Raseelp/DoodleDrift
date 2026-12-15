extends RefCounted
## What lies round the gymkhana's lot (car_park.gd), outside its wall: grass with grandstands full of people on the two
## sides up the screen, trees and visitors' cars on the two nearest the camera, a road all the way round, and beyond it a
## neighbourhood of the endless run's own buildings (street_kit*.gd), then fields and woods, thinning out into the paper.
## Nothing here is ever driven on. Each piece is one picture of what lies flat and one mesh of what stands.

const Kit = preload("res://scripts/street_kit.gd")
const Kit2 = preload("res://scripts/street_kit2.gd")
const Kit3 = preload("res://scripts/street_kit3.gd")
const Kit4 = preload("res://scripts/street_kit4.gd")
const Ink = preload("res://scripts/ink.gd")
const Brush = preload("res://scripts/brush.gd")
const StartPage = preload("res://scripts/start_page.gd")
const GRASS_TEX = preload("res://art/ink/grass.png")
const VERGE := 150.0  # how wide the grass is
const ROAD := 76.0
const FRONT := VERGE + ROAD + 18.0  # where the plots start
const DEEP := 330.0
const FAR := 950.0  # how far out anything stands
const SCALE := 1.3  # picture px a ground px

var m: Node  # car_park.gd
var lot: Rect2
var rng := RandomNumberGenerator.new()
var far_group: Node2D  # what is up the screen from the lot (drawn before its walls)
var near_group: Node2D  # what is nearer the camera than it (drawn after them)
var queue: Array = []  # [how far from the start, what makes it]
var total := 1  # how many pieces there are in all
var pieces: Array = []  # {node, at, r}


func _init(map: Node) -> void:
	m = map
	lot = map.LOT
	rng.seed = 41


## The ground (behind everything) and the list of pieces, the nearest to the start first.
func setup(ground_index: int) -> void:
	var ground := StartPage.DrawNode.new()
	ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground.draw_fn = _draw_ground
	m.world.add_child(ground)
	m.world.move_child(ground, ground_index)
	far_group = Node2D.new()
	near_group = Node2D.new()
	m.world.add_child(far_group)
	m.world.add_child(near_group)
	var l := lot.position.x
	var t := lot.position.y
	var rr := lot.end.x
	var b := lot.end.y
	# [where a side starts, along it, outwards, how long, up the screen?]
	var sides := [[Vector2(l, t), Vector2.RIGHT, Vector2.UP, lot.size.x, true], [Vector2(rr, t), Vector2.DOWN, Vector2.RIGHT, lot.size.y, true],
		[Vector2(l, b), Vector2.RIGHT, Vector2.DOWN, lot.size.x, false], [Vector2(l, t), Vector2.DOWN, Vector2.LEFT, lot.size.y, false]]
	var mixes := ["warehouse", "shops", "homes", "containers", "park", "block", "homes", "shed", "shops", "petrol", "forest", "homes", "block", "yard", "park", "warehouse"]
	var pick := 0
	for sd: Array in sides:
		var o: Vector2 = sd[0]
		var u: Vector2 = sd[1]
		var n: Vector2 = sd[2]
		var long: float = sd[3]
		var far: bool = sd[4]
		if far:
			var count := int((long - 360.0) / 330.0)
			var from := (long - count * 330.0) * 0.5
			for k in count:
				_want(_stand.bind(o + u * (from + k * 330.0 + 15.0), u, n, 300.0, k), o + u * (from + k * 330.0 + 150.0), far)
		for k in int(long / 400.0):
			_want(_verge.bind(o + u * k * 400.0, u, n, 400.0, far, k), o + u * (k * 400.0 + 200.0), far)
		var ends: float = FRONT + DEEP if u == Vector2.RIGHT else FRONT  # (the top and bottom rows take the corners too)
		var x := -ends
		while x < long + ends - 120.0:
			var w := rng.randf_range(230.0, 330.0)
			if long + ends - x - w < 200.0:
				w = long + ends - x
			var kind: String = mixes[pick % mixes.size()]
			pick += 1
			_want(_plot.bind(kind, o + u * x + n * FRONT, u, n, w - 22.0, DEEP - rng.randf_range(10.0, 60.0)), o + u * (x + w * 0.5) + n * (FRONT + DEEP * 0.5), far)
			x += w
		if far:  # the country behind
			x = -ends
			var k := 0
			while x < long + ends:
				var w := rng.randf_range(380.0, 460.0)
				_want(_plot.bind(["forest", "fields", "fields", "farm"][k % 4], o + u * x + n * (FRONT + DEEP + 20.0), u, n, w - 26.0, FAR - FRONT - DEEP - 20.0), o + u * (x + w * 0.5) + n * 760.0, far)
				x += w
				k += 1
	queue.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	total = queue.size()


func _want(fn: Callable, at: Vector2, far: bool) -> void:
	queue.append([at.distance_to(m.START), fn, at, far])


func _make() -> void:
	var q: Array = queue.pop_front()
	var was: float = Kit.most
	Kit.most = 90.0  # (never high enough to hide the lot)
	var jobs: Array = []
	(q[1] as Callable).call(jobs)
	Kit.most = was
	_piece(jobs, q[2], q[3])


## How far it has got, 0 to 1 (the page stays covered until it is all there: car_park.gd).
func got() -> float:
	return 1.0 - float(queue.size()) / total


## A few more pieces, as many as fit in a frame.
func build() -> void:
	var t0 := Time.get_ticks_usec()
	while not queue.is_empty() and Time.get_ticks_usec() - t0 < 12000:
		_make()


## Whatever is out of sight isn't drawn.
func step(cam_at: Vector2, half: Vector2) -> void:
	for p in pieces:
		var d := ((p["at"] as Vector2) - cam_at).rotated(-m.YAW)
		var r: float = p["r"]
		p["node"].visible = absf(d.x) < half.x * 1.7 + r and d.y > -half.y * 2.1 - r and d.y < half.y * 1.3 + r


func _piece(jobs: Array, at: Vector2, far: bool) -> void:
	var flat: Array = []
	var up: Array = []
	for jb: Array in jobs:
		var kind := String(jb[0]).trim_prefix("~")
		if kind == "stand":
			up.append([((jb[1] as PackedVector2Array)[0] + (jb[1] as PackedVector2Array)[2]) * 0.5, jb])
		elif kind == "prop":
			up.append([jb[1], jb])
		else:
			flat.append(jb)
	var node := Node2D.new()
	var group := far_group if far else near_group
	group.add_child(node)
	var deep := at.dot(Ink.away)
	var k := 0
	for p in pieces:  # (the furthest up the screen first)
		if p["far"] == far and float(p["deep"]) > deep:
			k += 1
	group.move_child(node, k)
	var box := Rect2(at, Vector2.ZERO)
	for jb: Array in flat:
		for v in jb:
			if v is PackedVector2Array:
				for q in (v as PackedVector2Array):
					box = box.expand(q)
			elif v is Vector2 and absf((v as Vector2).x) + absf((v as Vector2).y) > 30.0:
				box = box.expand(v)
	pieces.append({"node": node, "at": box.get_center(), "r": maxf(box.size.length() * 0.5, 170.0) + 60.0, "deep": deep, "far": far})
	if not flat.is_empty():
		box = box.grow(16.0)
		var pic := Sprite2D.new()  # (it only holds the picture)
		pic.visible = false
		node.add_child(pic)
		var mesh: MeshInstance2D = m._grid(box, 60.0, Vector2.ONE / box.size, box.position)
		mesh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mesh.material = m.slant_pic
		node.add_child(mesh)
		pic.texture_changed.connect(func() -> void: mesh.texture = pic.texture)
		var s: float = m.pen.art_scale
		m.pen.art_scale = SCALE
		m.pen._bake(pic, box, func(n: Node2D) -> void: m.street._paint(n, flat), func() -> String: return "", {})
		m.pen.art_scale = s
	if not up.is_empty():
		up.sort_custom(func(p: Array, q: Array) -> bool: return (p[0] as Vector2).dot(Ink.away) > (q[0] as Vector2).dot(Ink.away))
		var ink := Ink.new(m.depth, {}, rng)
		ink.level_at(0.0)
		for e: Array in up:
			var jb: Array = e[1]
			if String(jb[0]).ends_with("prop"):
				ink.sprite(jb[1], 0.0, float(jb[2]), int(jb[3]), int(jb[4]), jb[5])
			else:
				(jb[3] as Callable).call(ink)
		ink.build(node, m.ink_mat)


func _plot(jobs: Array, kind: String, o: Vector2, u: Vector2, n: Vector2, w: float, d: float) -> void:
	var f := Kit.frame(PackedVector2Array([o, o + u * w, o + u * w + n * d, o + n * d]))
	match kind:
		"block": Kit.building(jobs, f, rng, false)
		"shops": Kit.building(jobs, f, rng, true)
		"park": Kit.park(jobs, f, rng)
		"petrol": Kit.petrol(jobs, f, rng)
		"containers": Kit2.containers(jobs, f, rng)
		"yard": Kit2.yard(jobs, f, rng)
		"warehouse": Kit4.warehouse(jobs, f, rng)
		"shed": Kit4.shed(jobs, f, rng)
		"homes": Kit4.homes(jobs, f, rng)
		"forest": Kit2.forest(jobs, f, rng)
		"fields": Kit3.farmland(jobs, f, rng, false)
		"farm": Kit3.farmland(jobs, f, rng, true)


## A stretch of the grass: trees and bushes along the road's edge; on the sides nearest the camera, where nothing tall may
## stand by the wall, visitors' cars parked in a row and now and then a striped tent.
func _verge(jobs: Array, o: Vector2, u: Vector2, n: Vector2, w: float, far: bool, k: int) -> void:
	var x := rng.randf_range(10.0, 40.0)
	while x < w:
		Kit.tree(jobs, o + u * x + n * rng.randf_range(VERGE - 22.0, VERGE - 12.0), rng.randf_range(11.0, 16.0), rng)
		x += rng.randf_range(48.0, 110.0)
	if far:
		return
	if k % 3 == 1:
		for e: float in [110.0, 250.0]:
			var c := o + u * e + n * 78.0
			var foot := Ink._ob(c, u, 26.0, 20.0)
			Kit.shadow(jobs, foot, 24.0)
			var tint: Color = [Color(0.9, 0.42, 0.36), Color(0.4, 0.62, 0.84), Color(0.95, 0.76, 0.34)][rng.randi() % 3]
			Kit.stand(jobs, foot, 34.0, func(ink) -> void:
				for q: Vector2 in foot:
					ink.upright(q, 0.0, 18.0, 1.3, ink.across)
				ink.pitched(foot, 18.0, 15.0, tint, 0.0, Color(0.97, 0.96, 0.92), 1.7, Ink.PLAIN))
	else:
		for q in 12:
			if rng.randf() < 0.78:
				var c := o + u * (26.0 + q * 31.0) + n * (72.0 + rng.randf_range(-3.0, 3.0))
				var tint: Color = StartPage.CAR_TINTS[rng.randi() % StartPage.CAR_TINTS.size()]
				var foot := Ink._ob(c, n, 19.0, 9.0)
				Kit.shadow(jobs, foot, 9.0)
				Kit.stand(jobs, foot, 12.0, func(ink) -> void: ink.car(c, n, 0.0, tint))


const ROWS := 6
const CROWD := [Color(0.9, 0.4, 0.34), Color(0.4, 0.62, 0.86), Color(0.95, 0.76, 0.3), Color(0.5, 0.74, 0.5), Color(0.74, 0.56, 0.82), Color(0.97, 0.96, 0.93), Color(0.35, 0.37, 0.46)]


## A grandstand with people in it: steps going up away from the lot, a rail in front, flags at its ends.
func _stand(jobs: Array, o: Vector2, u: Vector2, n: Vector2, w: float, k: int) -> void:
	var at := func(x: float, y: float) -> Vector2: return o + u * x + n * y
	var foot := PackedVector2Array([at.call(0.0, 40.0), at.call(w, 40.0), at.call(w, 40.0 + ROWS * 12.0), at.call(0.0, 40.0 + ROWS * 12.0)])
	Kit.shadow(jobs, foot, 34.0)
	var tint: Color = [Color(0.92, 0.5, 0.42), Color(0.95, 0.93, 0.87), Color(0.5, 0.68, 0.86), Color(0.95, 0.93, 0.87)][k % 4]
	Kit.stand(jobs, foot, 60.0, func(ink) -> void:
		for row in range(ROWS - 1, -1, -1):
			var y := 40.0 + row * 12.0
			var h := 8.0 + row * 8.0
			ink.small_box(PackedVector2Array([at.call(0.0, y), at.call(w, y), at.call(w, y + 12.0), at.call(0.0, y + 12.0)]), 0.0, h, Ink.PLAIN, tint, tint.lightened(0.25), 1.3)
			var x := rng.randf_range(5.0, 12.0)
			while x < w - 5.0:
				if rng.randf() < 0.72:
					var p: Vector2 = at.call(x, y + 5.0)
					var col: Color = CROWD[rng.randi() % CROWD.size()]
					var tall := rng.randf_range(7.5, 9.5)
					var a: Vector2 = ink.across * 2.9
					var g0 := Vector2(0.3, 0.3)
					ink.quad([p - a, p + a, p + a * 0.8, p - a * 0.8], [h, h, h + tall, h + tall], [g0, g0, g0, g0], Ink.PLAIN, col, [0.2, 0.2, 0.0, 0.0])
					ink.quad([p - a * 0.62, p + a * 0.62, p + a * 0.62, p - a * 0.62], [h + tall, h + tall, h + tall + 4.4, h + tall + 4.4], [g0, g0, g0, g0], Ink.PLAIN, Color(0.36, 0.28, 0.26) if rng.randf() < 0.6 else Color(0.8, 0.58, 0.42), [0.3, 0.3, 0.2, 0.2])
				x += rng.randf_range(8.0, 13.0)
		ink.fence(at.call(0.0, 37.0), at.call(w, 37.0), 13.0, 30.0)
		for e: float in [4.0, w - 4.0]:
			var p: Vector2 = at.call(e, 40.0 + ROWS * 12.0)
			ink.upright(p, 0.0, 92.0, 1.5, ink.across)
			var fl: Vector2 = ink.across * 22.0
			var g1 := Vector2(0.4, 0.4)
			ink.quad([p, p + fl, p + fl, p], [78.0, 81.0, 88.0, 92.0], [g1, g1, g1, g1], Ink.PLAIN, Color(0.9, 0.4, 0.34) if k % 2 == 0 else Color(0.4, 0.62, 0.86), [0.1, 0.3, 0.3, 0.1])
			ink.line(p, p + fl, 78.0, 81.0, 1.1)
			ink.line(p, p + fl, 92.0, 88.0, 1.1))


## A line all the way round the lot, `off` outside it, its corners round: always the same number of points.
func _round(off: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c := [lot.position, Vector2(lot.end.x, lot.position.y), lot.end, Vector2(lot.position.x, lot.end.y)]
	for k in 4:
		var a: Vector2 = c[k]
		var b: Vector2 = c[(k + 1) % 4]
		var n := (b - a).normalized().orthogonal()
		if n.dot(a - lot.get_center()) < 0.0:
			n = -n
		var steps := int(a.distance_to(b) / 50.0)
		for q in steps:
			out.append(a.lerp(b, float(q) / steps) + n * off)
		for q in 9:
			out.append(b + n.rotated(q / 9.0 * PI * 0.5) * off)
	out.append(out[0])
	return out


func _band(n: Node2D, offs: Array, cols: Array, tex: Texture2D, per: float) -> void:
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var len := 0
	for k in offs.size():
		var pts := _round(offs[k])
		len = pts.size()
		for p in pts:
			v.append(p)
			uv.append(p / per)
			c.append(cols[k])
		if k > 0:
			for q in len - 1:
				var i := (k - 1) * len + q
				idx.append_array([i, i + 1, i + len + 1, i, i + len + 1, i + len])
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, v, c, uv, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


func _draw_ground(n: Node2D) -> void:
	var green := Color(0.8, 0.9, 0.72)
	_band(n, [8.0, 60.0, VERGE + 4.0], [green.darkened(0.06), green, green], GRASS_TEX, 260.0)
	_band(n, [VERGE + ROAD - 4.0, VERGE + ROAD + 70.0, VERGE + ROAD + 190.0, VERGE + ROAD + 420.0], [green, Color(green, 0.85), Color(green, 0.5), Color(green, 0.0)], GRASS_TEX, 260.0)
	_band(n, [VERGE, VERGE + ROAD], [Color(0.9, 0.9, 0.9), Color(0.9, 0.9, 0.9)], Brush.TARMAC, 340.0)
	for e: float in [VERGE, VERGE + ROAD]:
		Brush.line(n, _round(e), 2.4, Color(Ink.INK, 0.85))
		Brush.line(n, _round(e + (5.0 if e == VERGE else -5.0)), 1.2, Color(Ink.INK, 0.4))
	var mid := _round(VERGE + ROAD * 0.5)
	var dash := PackedVector2Array()
	for k in mid.size() - 1:
		if mid[k].distance_to(mid[k + 1]) > 30.0:
			dash.append_array([mid[k].lerp(mid[k + 1], 0.1), mid[k].lerp(mid[k + 1], 0.6)])
	Brush.strokes(n, dash, 3.4, Color(0.99, 0.985, 0.97, 0.95))
