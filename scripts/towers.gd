extends Node
## The things that really stand up (2026-12-13): skyscrapers and city towers, stadiums, parking buildings, factories,
## tanks and dock cranes. Every corner has its own height, drawn through the slanted camera, so a tower leans away as
## you come up to it, shows another side as you pass and grows towards the eye. They are drawn in ink and brush
## (ink.gd). The lower buildings are still painted flat (street_kit*.gd).
##
## - Nothing tall hides the road: how high it may be is worked out from the road already laid near it, for the
##   camera at every place along that road. If a later road does go behind one, it fades while the car is there.

const Ink = preload("res://scripts/ink.gd")
const Kit2 = preload("res://scripts/street_kit2.gd")
const LOWEST := 130.0  # with less room than this it is painted like the others instead
const WASH := [Color(0.6, 0.76, 0.88), Color(0.9, 0.76, 0.5), Color(0.68, 0.8, 0.66), Color(0.9, 0.66, 0.54), Color(0.72, 0.72, 0.82), Color(0.62, 0.8, 0.8)]
const SEATS := [Color(0.9, 0.42, 0.34), Color(0.4, 0.6, 0.86), Color(0.94, 0.74, 0.3), Color(0.45, 0.72, 0.5)]
const CARS := [Color(0.85, 0.3, 0.25), Color(0.4, 0.58, 0.82), Color(0.94, 0.78, 0.35), Color(0.92, 0.92, 0.9), Color(0.6, 0.64, 0.68)]
const ROOF_TINT := Color(0.88, 0.86, 0.8)

var g: Node  # drift.gd
var layer: Node2D
var mat: ShaderMaterial  # ink and brush (ink.gd)
var all: Array = []  # {node, foot, at, r, h, end_len, a}, the furthest up the screen first


func setup(game: Node) -> void:
	g = game
	mat = Ink.material(g.depth)
	Ink.across = Vector2.RIGHT.rotated(g.YAW)
	Ink.away = Vector2.UP.rotated(g.YAW)
	Ink.lean = Vector2(sin(g.PITCH), cos(g.PITCH))
	layer = Node2D.new()
	layer.set_meta("flat", true)  # (its meshes bring their own material)
	g.world.add_child(layer)


## How tall something on `foot` may be before it hides a piece of the road from the camera.
func room(foot: PackedVector2Array, road_from: int, road_to: int) -> float:
	var road: PackedVector2Array = g.road
	var dist: float = g.LENS * g.view.y / g._drive_zoom()
	var eye_h := dist * sin(g.PITCH)
	var back := Vector2(0.0, dist * cos(g.PITCH)).rotated(g.YAW)  # from where it looks to the ground under the eye
	var box := Rect2(foot[0], Vector2.ZERO)
	for q in foot:
		box = box.expand(q)
	var most := 2000.0
	for k in range(maxi(0, road_from), mini(road.size(), road_to), 8):
		var eye := road[k] + back
		for j in range(k, mini(road.size(), k + 72), 8):  # the car's own place and the road it has in front of it
			var across: Vector2 = Vector2.from_angle(g._dir_at(j)).orthogonal() * g.widths[j] * 0.3
			for e: float in [-1.0, 1.0]:
				var to: Vector2 = road[j] + across * e
				if not box.intersects(Rect2(eye, Vector2.ZERO).expand(to)):
					continue
				for q in 4:  # where the line of sight comes out of the footprint, it is at its lowest
					var hit: Variant = Geometry2D.segment_intersects_segment(eye, to, foot[q], foot[(q + 1) % 4])
					if hit != null:
						most = minf(most, eye_h * (hit as Vector2).distance_to(to) / maxf(1.0, eye.distance_to(to)))
	return most


## A new standing thing on the ground `foot` (four corners), up to `h` high, put in its place among the others:
## further up the screen is further away, and those are drawn first.
func _new(foot: PackedVector2Array, h: float, end_len: float) -> Dictionary:
	var node := Node2D.new()
	var mid: Vector2 = (foot[0] + foot[2]) * 0.5
	var tw := {"node": node, "foot": foot, "at": mid, "r": mid.distance_to(foot[0]), "end_len": end_len, "a": 1.0, "h": h}
	var down := _down()
	var n := 0
	while n < all.size() and (all[n]["at"] as Vector2).dot(down) < mid.dot(down):
		n += 1
	all.insert(n, tw)
	layer.add_child(node)
	layer.move_child(node, n)
	node.visible = false
	return tw


func _finish(tw: Dictionary, pen: Ink) -> void:
	if is_instance_valid(tw["node"]):
		pen.build(tw["node"], mat)
		tw["ready"] = true


func _down() -> Vector2:
	return Vector2.DOWN.rotated(g.YAW)


## As high as `want`, or as there is room for, but never lower than `least`.
func _height(foot: PackedVector2Array, i: int, want: float, least: float) -> float:
	return clampf(room(foot, i - 130, i + 130) - 8.0, least, want)


## A tower on the square frame `f` (street_kit.gd frame). Returns false where there is no room for a tall one.
func build(f: Dictionary, i: int, end_len: float, landmark: bool, r: RandomNumberGenerator, later: Callable) -> bool:
	var w: float = f["w"]
	var d: float = f["d"]
	var foot := _rect(f, 2.0, 2.0, w - 2.0, d - 2.0)
	var want := r.randf_range(470.0, 600.0) if landmark else r.randf_range(270.0, 430.0)
	var total := minf(want, room(foot, i - 130, i + 130) - 15.0)
	if total < LOWEST:
		return false
	var tw := _new(foot, total, end_len)
	var pen := Ink.new(g.depth, f, r)
	var tint: Color = WASH[r.randi() % WASH.size()]
	var pic: int = [Ink.WINDOWS, Ink.WINDOWS, Ink.GLASS, Ink.FINS][r.randi() % 4]
	var stages: Array = []  # [inset, from, to]
	var podium := r.randf_range(28.0, 36.0)
	stages.append([0.0, 0.0, podium])
	var inset := minf(w, d) * r.randf_range(0.08, 0.13)
	if total > 330.0 and r.randf() < 0.75:  # stepped in once or twice on the way up
		var cut := total * r.randf_range(0.55, 0.72)
		stages.append([inset, podium, cut])
		stages.append([inset + minf(w, d) * r.randf_range(0.08, 0.12), cut, total])
	else:
		stages.append([inset, podium, total])
	for s in stages.size():
		var st: Array = stages[s]
		var q := _rect(f, 2.0 + st[0], 2.0 + st[0], w - 2.0 - st[0], d - 2.0 - st[0])
		later.call(func() -> void:
			pen.box(q, st[1], st[2], Ink.SHOPS if s == 0 else pic, Color(0.93, 0.82, 0.62) if s == 0 else tint, ROOF_TINT, 4.2)
			if s == stages.size() - 1:
				_crown(pen, q, total, r)
				_finish(tw, pen))
	return true


## What stands on a tower's roof.
func _crown(pen: Ink, c: PackedVector2Array, h: float, r: RandomNumberGenerator) -> void:
	var mid := (c[0] + c[2]) * 0.5
	var u := (c[1] - c[0]).normalized()
	var v := (c[3] - c[0]).normalized()
	var half := minf(c[0].distance_to(c[1]), c[0].distance_to(c[3])) * 0.5
	var across := Vector2.RIGHT.rotated(g.YAW)
	for k in 4:  # the parapet, a lighter line inside
		pen.line(c[k].lerp(mid, 0.1), c[(k + 1) % 4].lerp(mid, 0.1), h, h, 1.6)
	match r.randi() % 3:
		0:  # somewhere to land a helicopter
			var rr := half * 0.62
			pen.trace(Ink.ring(mid, rr, 22, 0.3, TAU + 0.45), [h], 3.0)
			for e: float in [-0.3, 0.3]:
				pen.line(mid + u * rr * e - v * rr * 0.45, mid + u * rr * e + v * rr * 0.45, h, h, 4.0)
			pen.line(mid - u * rr * 0.3, mid + u * rr * 0.3, h, h, 4.0)
		1:  # a mast with a red light
			pen.upright(mid, h, h + 75.0, 5.0, across)
			pen.upright(mid, h + 60.0, h + 108.0, 2.6, across)
			pen.upright(mid, h + 98.0, h + 112.0, 8.0, across, Ink.NO_SIDE, Color(0.85, 0.18, 0.14))
		_:  # the plant room and a tank beside it
			pen.box(_obox(mid - u * half * 0.15, u, v, half * 0.4, half * 0.3), h, h + 16.0, Ink.PLAIN, Color(0.75, 0.75, 0.73), ROOF_TINT, 2.6)
			pen.drum(mid + u * half * 0.55 + v * half * 0.4, half * 0.16, h, h + 12.0, Color(0.8, 0.6, 0.45), ROOF_TINT, _down(), 2.0)


func _obox(c: Vector2, u: Vector2, v: Vector2, hx: float, hy: float) -> PackedVector2Array:
	return PackedVector2Array([c - u * hx - v * hy, c + u * hx - v * hy, c + u * hx + v * hy, c - u * hx + v * hy])


func _rect(f: Dictionary, x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	var o: Vector2 = f["o"]
	var u: Vector2 = f["u"]
	var n: Vector2 = f["n"]
	return PackedVector2Array([o + u * x0 + n * y0, o + u * x1 + n * y0, o + u * x1 + n * y1, o + u * x0 + n * y1])


## Puts parts ([middle, what draws it]) in order, the ones further up the screen first, a step each; then the mesh.
func _in_order(parts: Array, tw: Dictionary, pen: Ink, later: Callable) -> void:
	var down := _down()
	parts.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).dot(down) < (b[0] as Vector2).dot(down))
	for p: Array in parts:
		later.call(p[1])
	later.call(func() -> void: _finish(tw, pen))


# ---------------------------------------------------------------- stadiums

## The bowl round a pitch that is already drawn on the ground (s: street_kit4.gd stadium_ground): tiers of seats
## rising from it, the outer wall, a roof round the bigger ones, and floodlights or stair towers at the corners.
func stadium(f: Dictionary, s: Dictionary, end_len: float, r: RandomNumberGenerator, later: Callable) -> void:
	var u: Vector2 = f["u"]
	var v: Vector2 = f["n"]
	var c: Vector2 = s["c"]
	var bw: float = s["bw"]
	var bh: float = s["bh"]
	var rad: float = s["rad"]
	var size: int = s["size"]
	var tier: float = s["tier"]
	var wall_h: float = s["h"]
	var tw := _new(_obox(c, u, v, bw, bh), wall_h + 14.0, end_len)
	var pen := Ink.new(g.depth, f, r)
	var down := _down()
	var tint: Color = SEATS[r.randi() % SEATS.size()]
	var cuts: Array = []
	var edge := _loop(c, u, v, bw, bh, rad, 0.0, cuts)
	var turn := 1.0 if (edge[1] - edge[0]).orthogonal().dot(edge[0] - c) > 0.0 else -1.0  # (which way round it runs)
	var corners: Array = []  # [place, outward]
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var diag := (u * e.x + v * e.y).normalized()
		corners.append([c + u * e.x * (bw - rad) + v * e.y * (bh - rad) + diag * (rad + 13.0), diag])
	corners.sort_custom(func(x: Array, y: Array) -> bool: return (x[0] as Vector2).dot(down) < (y[0] as Vector2).dot(down))
	var corner := func(k: int) -> void:
		if size == 3:
			pen.drum(corners[k][0], 11.0, 0.0, wall_h + 24.0, tint, ROOF_TINT, down, 2.8)
		else:
			_floodlight(pen, corners[k][0], -(corners[k][1] as Vector2), 120.0 if size == 2 else 95.0)
	later.call(func() -> void:
		corner.call(0)
		corner.call(1))
	for t in size:  # from the pitch outwards: a low wall, then its rows
		later.call(func() -> void:
			var a := _loop(c, u, v, bw, bh, rad, tier * (size - t), cuts)
			var b := _loop(c, u, v, bw, bh, rad, tier * (size - t - 1), cuts)
			var h_in := wall_h * t / size
			var h0 := h_in + (3.0 if t == 0 else 6.0)
			var h1 := wall_h * (t + 1) / size
			var run := 0.0
			for k in a.size():
				var j := (k + 1) % a.size()
				var out := (b[k] + b[j] - a[k] - a[j]).normalized()
				var l := b[k].distance_to(b[j]) / 170.0
				var sh := 0.1 + 0.4 * (1.0 - Ink.dark(out))  # (rows look inwards: the shade is the other way round)
				pen.quad([a[k], a[j], a[j], a[k]], [h_in, h_in, h0, h0], [Vector2(run, 0.1), Vector2(run + l, 0.1), Vector2(run + l, 0.06), Vector2(run, 0.06)], Ink.PLAIN, tint, [0.6, 0.6, 0.5, 0.5], (-out).angle())
				pen.quad([a[k], a[j], b[j], b[k]], [h0, h0, h1, h1], [Vector2(run, 0.3125), Vector2(run + l, 0.3125), Vector2(run + l, 0.0), Vector2(run, 0.0)], Ink.SEATS, tint, [sh + 0.1, sh + 0.1, sh, sh])
				run += l
				if k % 4 == 0:  # a gangway
					pen.line(a[k], b[k], h0, h1, 4.0, Color(0.975, 0.97, 0.95), 0.0)
					var by := (b[j] - b[k]).normalized() * 3.0
					pen.line(a[k] + by, b[k] + by, h0, h1, 1.3, Ink.INK, 0.0)
			_round(pen, a, h0, 2.6 if t == 0 else 2.0))
	later.call(func() -> void:  # the outer wall, and its rim
		for k in edge.size():
			var along := edge[(k + 1) % edge.size()] - edge[k]
			var out := along.orthogonal().normalized() * turn
			pen.wall(edge[k], edge[k] + along, 0.0, wall_h + 3.0, out, Ink.SHOPS if size > 1 else Ink.PLAIN, tint, false)
			if k % 2 == 0:
				pen.upright(edge[k], 0.0, wall_h + 3.0, 2.6, along.normalized(), out.angle())
		_round(pen, edge, wall_h + 3.0, 4.0))
	if size >= 2:
		later.call(func() -> void:  # the roof: a ribbed band over the upper rows, held up off them
			var deep := tier * (0.85 if size == 2 else 1.45)
			var a := _loop(c, u, v, bw, bh, rad, deep, cuts)
			var b := _loop(c, u, v, bw, bh, rad, -3.0, cuts)
			var hi := wall_h + 18.0
			var lo := wall_h + 11.0
			var run := 0.0
			for k in a.size():
				var j := (k + 1) % a.size()
				var out := (b[j] - b[k]).orthogonal().normalized() * turn
				var l := b[k].distance_to(b[j]) / 190.0
				var sh := 0.22 * Ink.dark(out)
				pen.quad([a[k], a[j], b[j], b[k]], [hi, hi, lo, lo], [Vector2(run, 0.0), Vector2(run + l, 0.0), Vector2(run + l, deep / 190.0), Vector2(run, deep / 190.0)], Ink.RIBS, Color(0.82, 0.85, 0.88), [0.02, 0.02, sh, sh])
				pen.quad([b[k], b[j], b[j], b[k]], [wall_h + 4.0, wall_h + 4.0, lo, lo], [Vector2(run, 0.1), Vector2(run + l, 0.1), Vector2(run + l, 0.0), Vector2(run, 0.0)], Ink.PLAIN, tint, [0.7, 0.7, 0.5, 0.5], out.angle())
				run += l
				if k % 3 == 0:
					pen.line(a[k], b[k], hi, lo, 2.2)
			_round(pen, a, hi, 4.0)
			_round(pen, b, lo, 4.0))
	later.call(func() -> void:
		corner.call(2)
		corner.call(3)
		_finish(tw, pen))


## A stadium's outline `inward` px in from its outer wall, its long sides cut into short pieces. The first one asked
## for fills `cuts` (pieces per side), so that every other one has the same points opposite.
func _loop(c: Vector2, u: Vector2, v: Vector2, bw: float, bh: float, rad: float, inward: float, cuts: Array) -> PackedVector2Array:
	var p := Kit2._round_rect(c, u, v, bw - inward, bh - inward, rad - inward)
	var first := cuts.is_empty()
	var out := PackedVector2Array()
	for k in p.size():
		var q := p[(k + 1) % p.size()]
		if first:
			cuts.append(0 if p[k].distance_to(q) < 1.5 else ceili(p[k].distance_to(q) / 34.0))
		for j: int in cuts[k]:
			out.append(p[k].lerp(q, float(j) / int(cuts[k])))
	return out


## A closed line gone round in a few long strokes.
func _round(pen: Ink, p: PackedVector2Array, h: float, w: float) -> void:
	var k := 0
	while k < p.size():
		var m := mini(p.size() - k, 9)
		var part := PackedVector2Array()
		for j in m + 2:
			part.append(p[(k + j) % p.size()])
		pen.trace(part, [h], w)
		k += m


## A floodlight mast: two legs and their bracing, and a frame of lamps turned to the pitch.
func _floodlight(pen: Ink, p: Vector2, toward: Vector2, h: float) -> void:
	var x := Vector2.RIGHT.rotated(g.YAW)
	for e: float in [-1.0, 1.0]:
		pen.stroke(p + x * 5.0 * e, p + x * 2.0 * e, 0.0, h, x * 2.4, 0.0)
	var n := int(h / 14.0)
	for k in n:
		var e := -1.0 if k % 2 == 0 else 1.0
		pen.stroke(p + x * 4.5 * e * (1.0 - 0.6 * k / n), p - x * 4.5 * e * (1.0 - 0.6 * (k + 1) / n), h * k / n, h * (k + 1) / n, x * 1.1, 0.0, Ink.NO_SIDE, Ink.INK, 0.0)
	var y := toward.orthogonal()
	var a := p - y * 17.0
	var b := p + y * 17.0
	pen.quad([a, b, b + toward * 5.0, a + toward * 5.0], [h - 2.0, h - 2.0, h + 17.0, h + 17.0], [Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.1), Vector2(0, 0.1)], Ink.PLAIN, Color(0.5, 0.5, 0.55), [0.9, 0.9, 0.8, 0.8])
	for row in 2:
		for k in 4:
			var q := a.lerp(b, 0.14 + k * 0.24) + toward * (1.5 + row * 2.2)
			pen.stroke(q - y * 2.0, q + y * 2.0, h + 3.0 + row * 8.0, h + 3.0 + row * 8.0, toward, 4.6, Ink.NO_SIDE, Color(1.0, 0.9, 0.5), 0.0)
	pen.line(a, b, h - 2.0, h - 2.0, 2.2)
	pen.line(a + toward * 5.0, b + toward * 5.0, h + 17.0, h + 17.0, 2.6)


# ---------------------------------------------------------------- other big things

## A parking building: open decks, cars on the roof, and a round ramp at one end or both.
func garage(f: Dictionary, i: int, end_len: float, r: RandomNumberGenerator, later: Callable) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var v: Vector2 = f["n"]
	var o: Vector2 = f["o"]
	var ramp := minf(24.0, minf(w, d) * 0.16)
	var x0 := ramp * 2.0 + 6.0
	var x1 := w - (x0 if r.randf() < 0.5 else 4.0)
	var lot := _rect(f, 2.0, 4.0, w - 2.0, d - 4.0)
	var h := _height(lot, i, 12.5 * r.randi_range(4, 6), 37.5)
	var tw := _new(lot, h, end_len)
	var pen := Ink.new(g.depth, f, r)
	var down := _down()
	var tint: Color = WASH[r.randi() % WASH.size()]
	var parts: Array = []
	parts.append([o + u * (x0 + x1) * 0.5 + v * d * 0.5, func() -> void:
		pen.box(_rect(f, x0, 6.0, x1, d - 6.0), 0.0, h, Ink.DECKS, tint, Color(0.8, 0.8, 0.79), 4.0)
		for row in maxi(1, int((d - 16.0) / 46.0)):
			var x := x0 + 10.0
			while x + 20.0 < x1 - 6.0:
				var a := o + u * x + v * (10.0 + row * 46.0)
				pen.line(a, a + v * minf(38.0, d - 20.0), h, h, 1.5)
				if r.randf() < 0.55:
					_car(pen, a + u * 10.5 + v * 17.0, v, u, h, CARS[r.randi() % CARS.size()])
				x += 21.0
		pen.box(_obox(o + u * (x0 + x1) * 0.5 + v * d * 0.5, u, v, 9.0, 9.0), h, h + 14.0, Ink.PLAIN, tint, ROOF_TINT, 2.6)])
	for x: float in ([ramp + 3.0, w - ramp - 3.0] if x1 < w - 10.0 else [ramp + 3.0]):
		var at := o + u * x + v * d * 0.5
		parts.append([at, func() -> void:
			pen.drum(at, ramp, 0.0, h + 5.0, tint, ROOF_TINT, down)
			for k in int(h / 12.5):  # the ramp winding up its near side
				pen.trace(Ink.ring(at, ramp + 0.5, 8, down.angle() - 1.4, down.angle() + 1.4), range(9).map(func(j: int) -> float: return (k + j / 16.0 + 0.3) * 12.5), 2.0)
			var spiral := PackedVector2Array()
			for k in 30:
				spiral.append(at + Vector2.from_angle(k * 0.42) * ramp * (0.86 - 0.024 * k))
			pen.trace(spiral, [h + 5.0], 2.0)])
	_in_order(parts, tw, pen, later)


## A parked car seen from above, in a few strokes.
func _car(pen: Ink, p: Vector2, along: Vector2, across: Vector2, h: float, tint: Color) -> void:
	pen.stroke(p - along * 13.0, p + along * 13.0, h + 2.0, h + 2.0, across * 11.0, 0.0, Ink.NO_SIDE, tint, 0.0)
	for e: float in [-1.0, 1.0]:
		pen.line(p - along * 12.0 + across * 6.0 * e, p + along * 12.0 + across * 6.0 * e, h + 2.0, h + 2.0, 1.3, Ink.INK, 1.0)
		pen.line(p + along * 12.5 * e - across * 5.0, p + along * 12.5 * e + across * 5.0, h + 2.0, h + 2.0, 1.3, Ink.INK, 1.0)
	pen.line(p + along * 5.0 - across * 4.5, p + along * 5.0 + across * 4.5, h + 3.0, h + 3.0, 2.6, Ink.INK, 0.0)


## A factory: the brick hall with a row of skylights, the boiler house and a tall chimney with its smoke.
func factory(f: Dictionary, i: int, end_len: float, r: RandomNumberGenerator, later: Callable) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var v: Vector2 = f["n"]
	var hall := _rect(f, 6.0, 16.0, w * 0.62, d * 0.8)
	var boiler := _rect(f, w * 0.68, d * 0.45, w - 8.0, d * 0.8)
	var stack := Vector2(f["o"]) + u * w * 0.82 + v * d * 0.28
	var h := _height(hall, i, r.randf_range(42.0, 58.0), 30.0)
	var tall := _height(_obox(stack, u, v, 10.0, 10.0), i, r.randf_range(130.0, 170.0), 60.0)
	var tw := _new(_rect(f, 6.0, 16.0, w - 8.0, d * 0.8), h, end_len)
	var pen := Ink.new(g.depth, f, r)
	var down := _down()
	var tint := Color(0.82, 0.5, 0.38) if r.randf() < 0.6 else Color(0.78, 0.66, 0.48)
	_in_order([[(hall[0] + hall[2]) * 0.5, func() -> void:
		pen.box(hall, 0.0, h, Ink.BRICK, tint, ROOF_TINT, 4.0)
		var n := maxi(2, int(w * 0.56 / 34.0))
		for k in n:  # skylights
			var m := hall[0].lerp(hall[1], (k + 0.5) / n).lerp(hall[3].lerp(hall[2], (k + 0.5) / n), 0.5)
			pen.box(_obox(m, u, v, 8.0, d * 0.22), h, h + 8.0, Ink.PLAIN, Color(0.6, 0.74, 0.82), Color(0.62, 0.76, 0.84), 2.2)],
	[(boiler[0] + boiler[2]) * 0.5, func() -> void: pen.box(boiler, 0.0, h * 0.65, Ink.BRICK, tint, ROOF_TINT, 3.4)],
	[stack, func() -> void:
		pen.drum(stack, 11.0, 0.0, tall, tint, Color(0.3, 0.3, 0.33), down, 3.4)
		for e: float in [0.82, 0.9]:
			pen.trace(Ink.ring(stack, 11.5, 8, down.angle() - 1.5, down.angle() + 1.5), [tall * e], 3.0)
		var p := stack
		for k in 5:  # smoke: curls, fainter as they rise
			p += Vector2.UP.rotated(g.YAW + 0.5) * (10.0 + k * 5.0)
			pen.trace(Ink.ring(p, 8.0 + k * 3.4, 14, r.randf() * TAU, r.randf_range(8.0, 11.0)), [tall + 10.0 + k * 12.0], 2.2, Color(Ink.INK, 0.55 - k * 0.09))]], tw, pen, later)


## Storage tanks: drums with a stair winding up each. Returns [place, radius, height] of each, for their shadows.
func tanks(f: Dictionary, i: int, end_len: float, r: RandomNumberGenerator, later: Callable) -> Array:
	var w: float = f["w"]
	var d: float = f["d"]
	var lot := _rect(f, 6.0, 10.0, w - 6.0, d - 8.0)
	var most := _height(lot, i, 74.0, 34.0)
	var tw := _new(lot, most, end_len)
	var pen := Ink.new(g.depth, f, r)
	var down := _down()
	var n := clampi(int(w / 80.0), 1, 4)
	var rad := minf(w / n * 0.36, d * 0.3)
	var list: Array = []
	var parts: Array = []
	for k in n:
		var at := Vector2(f["o"]) + Vector2(f["u"]) * (k + 0.5) * w / n + Vector2(f["n"]) * d * r.randf_range(0.48, 0.58)
		var rr := rad * r.randf_range(0.8, 1.0)
		var h := most * r.randf_range(0.65, 1.0)
		var tint: Color = WASH[r.randi() % WASH.size()]
		list.append([at, rr, h])
		parts.append([at, func() -> void:
			pen.drum(at, rr, 0.0, h, tint, ROOF_TINT, down, 3.6)
			pen.trace(Ink.ring(at, rr + 1.5, 9, down.angle() - 1.2, down.angle() + 1.2), range(10).map(func(j: int) -> float: return h * j / 9.0), 2.6)
			pen.trace(Ink.ring(at, rr * 0.84, 18, 0.5, TAU + 0.3), [h], 1.5)
			pen.trace(Ink.ring(at, rr * 0.16, 10, 0.0, TAU + 0.5), [h + 3.0], 2.2)
			for j in 8:
				var ray := Vector2.from_angle(j * TAU / 8.0) * rr
				pen.line(at + ray * 0.2, at + ray * 0.8, h + 2.0, h, 1.3)])
	_in_order(parts, tw, pen, later)
	return list


## A dock crane: a portal on four legs, the long boom across its top, the mast that holds it and its cables.
## False where its boom would hide the road.
func crane(f: Dictionary, i: int, end_len: float, r: RandomNumberGenerator, later: Callable) -> bool:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var v: Vector2 = f["n"]
	var x := w * 0.5
	var boom := _rect(f, x - 7.0, d * 0.06, x + 7.0, d * 0.96)
	var h := minf(r.randf_range(95.0, 120.0), room(boom, i - 130, i + 130) - 20.0)
	if h < 60.0:
		return false
	var tw := _new(_rect(f, x - 24.0, d * 0.06, x + 24.0, d * 0.96), h, end_len)
	var pen := Ink.new(g.depth, f, r)
	var tint: Color = [Color(0.86, 0.32, 0.24), Color(0.3, 0.5, 0.75), Color(0.93, 0.72, 0.25)][r.randi() % 3]
	var across := Vector2.RIGHT.rotated(g.YAW)
	var at := func(a: float, b: float) -> Vector2: return Vector2(f["o"]) + u * a + v * b
	later.call(func() -> void:
		for y: float in [d * 0.24, d * 0.48]:
			var a: Vector2 = at.call(x - 22.0, y)
			var b: Vector2 = at.call(x + 22.0, y)
			for p: Vector2 in [a, b]:
				pen.upright(p, 0.0, h, 11.0, across, Ink.NO_SIDE, tint)
				for s: float in [-4.5, 4.5]:
					pen.upright(p + across * s, 0.0, h, 2.4, across)
			for q: float in [0.35, 0.98]:
				pen.level(a, b, h * q, 8.0, Ink.NO_SIDE, tint)
				pen.level(a, b, h * q + 4.0, 2.2)
				pen.level(a, b, h * q - 4.0, 2.2)
		for e: float in [-22.0, 22.0]:  # bracing down the sides
			pen.stroke(at.call(x + e, d * 0.24), at.call(x + e, d * 0.48), h * 0.35, h, across * 1.8, 0.0)
			pen.stroke(at.call(x + e, d * 0.48), at.call(x + e, d * 0.24), h * 0.35, h, across * 1.8, 0.0))
	later.call(func() -> void:
		pen.box(boom, h, h + 10.0, Ink.PLAIN, tint, tint, 3.2)
		var n := int(d * 0.9 / 16.0)
		for k in n:  # the lattice along its top
			var e := -6.0 if k % 2 == 0 else 6.0
			pen.line(at.call(x + e, d * (0.06 + 0.9 * k / n)), at.call(x - e, d * (0.06 + 0.9 * (k + 1) / n)), h + 10.0, h + 10.0, 1.7, Ink.INK, 0.0)
		pen.box(_obox(at.call(x, d * 0.4), u, v, 12.0, 16.0), h + 10.0, h + 24.0, Ink.SHOPS, Color(0.93, 0.9, 0.8), ROOF_TINT, 2.8)
		var m: Vector2 = at.call(x, d * 0.3)
		pen.upright(m, h + 10.0, h + 58.0, 5.0, across)
		for e: float in [0.08, 0.18, 0.62, 0.94]:
			pen.stroke(m, at.call(x, d * e), h + 56.0, h + 10.0, across * 1.5, 0.0, Ink.NO_SIDE, Ink.INK, 0.0)
		_finish(tw, pen))
	return true


## Every frame, after the camera has moved: which are in sight, and whether the car
## is behind one.
func update(delta: float) -> void:
	if all.is_empty():
		return
	var depth: Node = g.depth
	var eye: Vector2 = depth.focus_now + Vector2(0.0, depth.eye_d * depth.pitch.x).rotated(g.cam_rot)
	var keep: Array = []
	var behind: float = g.lens[0] - 600.0
	var view: Rect2 = g._view_rect().grow(350.0)
	var clear: Array = [g.pos, g.pos + Vector2.from_angle(g.vdir) * 150.0]  # the car, the road just ahead
	if float(g.inks.guide.get("t", -1.0)) >= 0.0:  # and a teaching note while it is there to be read
		for x: float in [0.0, 180.0, 360.0, 540.0]:
			clear.append(Vector2(g.inks.guide["p"]) + Vector2(x, 10.0))
	for tw in all:
		var node: Node2D = tw["node"]
		if float(tw["end_len"]) < behind:
			node.queue_free()
			continue
		keep.append(tw)
		var at: Vector2 = tw["at"]
		node.visible = tw.has("ready") and view.grow(float(tw["r"])).has_point(at)
		if not node.visible:
			continue
		# does it hide any of those?
		var hidden := false
		var foot: PackedVector2Array = tw["foot"]
		for p: Vector2 in (clear if float(tw["h"]) > 45.0 else []):  # (anything lower hides next to nothing)
			for q in 4:
				var hit: Variant = Geometry2D.segment_intersects_segment(eye, p, foot[q], foot[(q + 1) % 4])
				if hit != null and depth.eye_d * depth.pitch.y * (hit as Vector2).distance_to(p) / maxf(1.0, eye.distance_to(p)) < float(tw["h"]):
					hidden = true
		tw["a"] = move_toward(float(tw["a"]), 0.25 if hidden else 1.0, delta * 2.5)
		node.modulate.a = tw["a"]
	all = keep
