extends "res://scripts/lot_land.gd"
## The airport (docs/airport/plan.png). North is up the page, so its two runways lie along 090 and 270 degrees: the north one is
## 09L from the west and 27R from the east, the south one 09R and 27L. The south one is closed for works, and the lap uses it.
## What is painted on the ground follows the rules (FAA AIM 2-3): runways white, taxiways yellow; from its end inwards a
## runway has stripes (12 for one 45 m wide), its letter, its number, then pairs of bars and the two broad aiming marks; a
## closed one has a yellow cross at each end; where a taxiway meets a runway four yellow lines say stop, the two whole ones on
## the side where the plane waits. Signs: white on red before a runway, yellow on black "you are here", black on yellow "that way".

const Air = preload("res://scripts/air_kit.gd")
const FIELD := [[600, 2700, 200], [600, 3290, 193], [210, 3290, 193], [210, 2240, 200], [-250, 2240, 200], [-250, 1480, 200], [400, 1480, 200], [400, 780, 200], [-250, 780, 198], [-250, 250, 200],
	[380, 250, 190], [380, -190, 190], [1000, -190, 190], [1000, 250, 190], [1700, 250, 260], [1700, 740, 200], [2100, 740, 200], [2100, 1760, 195], [2490, 1760, 195], [2490, 740, 200], [2890, 740, 200], [2890, 250, 215], [3460, 250, 200], [3460, -190, 200], [4000, -190, 200],
	[4000, 250, 200], [4780, 250, 330], [4780, -1200, 240], [5260, -1200, 240], [5260, -120, 190], [5660, -120, 190], [5660, 420, 190], [5260, 420, 190], [5260, 1060, 220], [4600, 1060, 220],
	[4600, 1700, 240], [5260, 1700, 260], [5260, 2720, 230], [3760, 2720, 200], [3760, 3290, 200], [2880, 3290, 200], [2880, 2700, 200]]
const BEGIN := Vector2(210, 2760)  # (on a road up the screen: the line is crossed upwards, city_map.gd _gates)
const NORTH := -800.0  # the middle of the runway in use,
const TOUCH := 3300.0  # and where they touch down on it
const SOUTH := 250.0  # the middle of the closed one,
const WEST := -480.0  # its ends,
const EAST := 4480.0
const RW := 210.0  # and half its width
const CHALK := Color(0.985, 0.985, 0.99)
const FIRE := Vector2(3730, 250)
const PADS := [Vector2(-150, 2556), Vector2(5790, 560)]  # the two helicopters that stand turning their rotors (the rescue one, the old one)
## Where the closed runway is dug up: the middle, half as wide, half as high.
const DUG := [[Vector2(6, 92), 106.0, 46.0], [Vector2(620, 250), 92.0, 200.0], [Vector2(3226, 92), 118.0, 54.0], [Vector2(3734, 250), 142.0, 132.0]]
const MARKER := Color(1.0, 0.82, 0.12)
const RED_PEN := Color(0.82, 0.16, 0.17)
const BLUE_PEN := Color(0.1, 0.17, 0.47)
const JET := Color(0.2, 0.32, 0.7)
const JET2 := Color(0.85, 0.2, 0.2)
const JET3 := Color(0.42, 0.58, 0.9)


func _lay() -> void:
	rng.seed = 9
	st.rng.seed = 9
	chance.seed = 4
	way = _route(FIELD, 14.0, BEGIN)
	var ring := PackedVector2Array()
	for k in range(0, way.size(), 2):
		ring.append(way[k])
	out_lap = _largest(Geometry2D.offset_polygon(ring, ROAD, Geometry2D.JOIN_ROUND))
	in_lap = Geometry2D.offset_polygon(ring, -ROAD, Geometry2D.JOIN_ROUND)
	_find_bends()
	kerb_in = Geometry2D.offset_polygon(ring, -(ROAD + 13.0), Geometry2D.JOIN_ROUND)
	kerb_out = _largest(Geometry2D.offset_polygon(ring, ROAD + 13.0, Geometry2D.JOIN_ROUND))


## What the lap is here: part of the "run"way, a "taxi"way, or a "road" for cars.
func _is(k: int) -> String:
	var p := _at(k)
	if absf(p.y - SOUTH) < RW and p.x > WEST and p.x < EAST:
		return "run"
	if (p.x < 0.0 and p.y > 0.0 and p.y < 800.0) or (p.x > 1600.0 and p.x < 3000.0 and p.y > 0.0 and p.y < 1900.0) or (p.x > 3200.0 and p.x < 4300.0 and p.y < 300.0) or (p.x > 200.0 and p.x < 1200.0 and p.y < 300.0):
		return "taxi"
	return "road"


func start() -> void:
	todo = [_grass, _hard, _between, _lap_wash, _lap_lines, _runway.bind(SOUTH, WEST, EAST, RW, "R", "L"), _runway.bind(NORTH, -900.0, 4450.0, 170.0, "L", "R"), _closed, _holds, _stands, _paint_out, _lap_edge, _rubber,
		_hangars, _piers, _terminal, _control, _cargo, _tanks, _fire_station, _works, _repairs, _stores, _practice, _helicopters, _airfield_signs, _edge_lights, _after_dark, _radar, _approach, _small_ones, _museum, _watchers, _fences, _guard, _front, _parking, _rentals, _train_hall, _hotel_s, _school, _kitchen, _fields, _lap_paint, _woods]
	for p: Array in PARKED:
		todo.append(_parked.bind(p))
	all = todo.size()


func _surfaces() -> Array:
	return []


func _crossings() -> Array:
	return [Vector2(1900, 2700), Vector2(1100, 2700)]


# ---------------------------------------------------------------- the ground

func _grass() -> void:
	var jobs: Array = []
	for y in 14:
		for x in 17:
			var o := Vector2(-1700 + x * 500, -2500 + y * 500)
			jobs.append(["fill", _box(o.x, o.y, o.x + 500, o.y + 500), Color(0.55, 0.7, 0.95, 0.13 if (x + y) % 2 == 0 else 0.1)])
			for k in 26:  # grass, as a pen does it: a few short strokes together
				var p := o + Vector2(rng.randf() * 500.0, rng.randf() * 500.0)
				if _on_hard(p) or Rect2(-900, NORTH - 180, 5520, 360).has_point(p) or off_lap(p) < ROAD + 26.0:
					continue
				for e in 3:
					var a := p + Vector2(e * 5.0, rng.randf_range(-2, 2))
					jobs.append(["poly_c", PackedVector2Array([a, a + Vector2(rng.randf_range(2, 7), rng.randf_range(-12, -6))]), 1.1, Color(BLUE_PEN, 0.42)])
	_put(jobs, true)


## What is paved: the lap and its shoulders, the aprons in slabs of concrete, and darker, both runways.
func _hard() -> void:
	var lots: Array = []
	var n := way.size()
	var k := 0
	var edge: Array = []
	while k < n:
		var run := PackedVector2Array()
		for q in range(k, mini(k + 41, n + 1)):
			run.append(_at(q))
		lots.append(_largest(Geometry2D.offset_polyline(run, ROAD + 15.0, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)))  # (round ends: on a bend two square ends left a thin wedge of paper between them)
		k += 40
	var aprons := [_box(640, 850, 4400, 2040), _box(-1000, 860, 640, 1420), _box(700, 2384, 3960, 2790), _box(740, 2700, 900, 2960), _box(2400, 2700, 2640, 2960), _box(1060, 2700, 1140, 2900), _box(1860, 2700, 1940, 2900), _box(3380, -60, 4080, 80), _box(300, -60, 1080, 80), _box(-900, -520, 4300, -390), _box(4180, -640, 4300, -500), _box(-900, -640, -780, -500)]
	for t in 4:
		_tarmac(t, lots + aprons, Color(0.86, 0.9, 1.0))
	for t in 4:
		_tarmac(t, [_box(WEST, SOUTH - RW, EAST + 170, SOUTH + RW), _box(-900, NORTH - 170, 4620, NORTH + 170)], Color(0.7, 0.77, 0.95))
	for m: Array in MEET:  # each taxiway opens out into the runway, and the runway's darker ground fades into it
		var u: Vector2 = m[1]
		var mouth := Vector2((m[0] as Vector2).x, SOUTH - u.y * RW)
		for j in 9:
			var a0 := mouth - u * (j * 11.0 - 2.0)
			var a1 := mouth - u * (j * 11.0 + 9.0)
			var w0 := ROAD + 15.0 + 70.0 * pow(1.0 - j / 9.0, 2.0)
			var w1 := ROAD + 15.0 + 70.0 * pow(1.0 - (j + 1) / 9.0, 2.0)
			var q := PackedVector2Array([a0 - Vector2(w0, 0), a0 + Vector2(w0, 0), a1 + Vector2(w1, 0), a1 - Vector2(w1, 0)])
			edge.append(["fill", q, Color(0.64, 0.74, 0.95).lerp(Color(0.78, 0.85, 0.98), j / 8.0)])
			for e: int in [0, 1]:
				edge.append(["poly_c", PackedVector2Array([q[e], q[3 - e]]), 2.0, Color(BLUE_PEN, 0.75)])
	for a: PackedVector2Array in aprons.slice(0, 2):  # the joints of the slabs
		var b := _bounds(a)
		for x in range(ceili(b.position.x / 110.0), floori(b.end.x / 110.0) + 1):
			edge.append(["poly_c", PackedVector2Array([Vector2(x * 110.0, b.position.y), Vector2(x * 110.0, b.end.y)]), 0.9, Color(BLUE_PEN, 0.2)])
		for y in range(ceili(b.position.y / 110.0), floori(b.end.y / 110.0) + 1):
			edge.append(["poly_c", PackedVector2Array([Vector2(b.position.x, y * 110.0), Vector2(b.end.x, y * 110.0)]), 0.9, Color(BLUE_PEN, 0.2)])
		var rim := _even(a + PackedVector2Array([a[0]]), 20.0)
		for q in rim.size() - 1:  # (not across the road)
			if off_lap(rim[q]) > ROAD + 12.0 and off_lap(rim[q + 1]) > ROAD + 12.0:
				edge.append(["poly_c", PackedVector2Array([rim[q], rim[q + 1]]), 1.8, Color(BLUE_PEN, 0.7)])
	for e: Array in [[SOUTH, WEST, EAST, RW], [NORTH, -900.0, 4450.0, 170.0]]:
		for s: float in [-1.0, 1.0]:
			var at_x: float = e[1]
			while at_x < float(e[2]) + 170.0:
				if off_lap(Vector2(at_x + 12.0, e[0] + s * e[3])) > ROAD + 34.0:
					edge.append(["poly_c", PackedVector2Array([Vector2(at_x, e[0] + s * e[3]), Vector2(at_x + 25.0, e[0] + s * e[3])]), 2.0, Color(BLUE_PEN, 0.8)])
				at_x += 24.0
		var x: float = e[1]
		while x < float(e[2]) + 160.0:
			for s: float in [-1.0, 1.0]:
				var long := rng.randf_range(16.0, 44.0)
				var y: float = float(e[0]) + s * (float(e[3]) - 2.0)
				if off_lap(Vector2(x, y)) > ROAD + 40.0:
					edge.append(["poly_c", PackedVector2Array([Vector2(x, y), Vector2(x + long * 0.6, y - s * long)]), 1.2, Color(BLUE_PEN, 0.34)])
			x += rng.randf_range(7.0, 13.0)
		for m in 46:
			var a := Vector2(rng.randf_range(float(e[1]) + 900.0, float(e[1]) + 2000.0) if m % 2 == 0 else rng.randf_range(float(e[2]) - 1900.0, float(e[2]) - 700.0), float(e[0]) + (1.0 if m % 4 < 2 else -1.0) * rng.randf_range(16.0, 46.0))
			edge.append(["mark", PackedVector2Array([a, a + Vector2(rng.randf_range(140, 420), rng.randf_range(-5, 5))]), rng.randf_range(4.0, 7.0), rng.randf_range(0.08, 0.16)])
	_put(edge, true)


## The lap's own outline, where it doesn't run over something paved already.
func _lap_edge() -> void:
	var jobs: Array = []
	for s: float in [-1.0, 1.0]:
		var run := PackedVector2Array()
		for k in way.size() + 1:
			var p := _at(k) + _dir(k).orthogonal() * s * (ROAD + 14.0)
			var bare := off_lap(p) > ROAD + 8.0 and not _on_hard(p)
			if bare:
				run.append(p)
			if run.size() > 30 or not bare:
				if run.size() > 2:
					jobs.append(["poly_c", run, 2.0, Color(BLUE_PEN, 0.75)])
				run = PackedVector2Array([p]) if bare else PackedVector2Array()
	_put(jobs, true)


func _on_hard(p: Vector2) -> bool:
	for b: Rect2 in [Rect2(WEST, SOUTH - RW, EAST - WEST + 170, RW * 2.0), Rect2(640, 850, 3760, 1190), Rect2(-1000, 860, 1640, 560), Rect2(700, 2384, 3260, 406), Rect2(3380, -60, 700, 140), Rect2(300, -60, 780, 140), Rect2(-900, -520, 5200, 130)]:
		if b.has_point(p):
			return true
	return false


## The road's wash, only where it is a road for cars.
func _lap_wash() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.018
	noise.fractal_octaves = 3
	var cloud := noise.get_seamless_image(256, 128)
	var im := Image.create(256, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 256:
			var t := cloud.get_pixel(x, y).r
			var rim := smoothstep(0.88, 0.985, absf(y / 63.5 - 1.0) + (t - 0.5) * 0.07)
			im.set_pixel(x, y, Color(0.2, 0.32, 0.7, 0.2 + t * 0.2 + rim * 0.14))
	im.generate_mipmaps()
	var a := PackedFloat32Array()
	for k in way.size() + 1:
		a.append(1.0 if _is(k) == "road" else (0.35 if _is(k) == "taxi" else 0.0))
	_strip(0, a, ImageTexture.create_from_image(im), 520.0, 0.0, 1.0, g.road_layer.get_index())


## What is painted along the lap: white lines for cars, yellow for planes.
func _lap_lines() -> void:
	var n := way.size()
	under.resize(n)
	under.fill("")
	for p: Vector2 in _crossings():
		zebras.append(near_way(p))
	for k in n:
		var what := _is(k)
		if what == "run" or zebras.any(func(z: int) -> bool: return absi(z - k) <= 2):
			continue
		var u := k * 14.0 / 130.0
		var a := _at(k)
		var b := _at(k + 1)
		var va := _dir(k).orthogonal()
		var vb := _dir(k + 1).orthogonal()
		var along := func(off: float, half: float, col: Color) -> void:
			_quad(k, a + va * (off - half), b + vb * (off - half), b + vb * (off + half), a + va * (off + half), u, u + 0.108, col, col)
		for s: float in [-1.0, 1.0]:
			if what == "road":
				along.call(s * (ROAD - 6.0), 1.9, CHALK)
			elif not _on_hard(a + va * s * (ROAD + 12.0)):  # (over an apron it has no edge)
				along.call(s * (ROAD - 4.0), 1.5, MARKER)
				along.call(s * (ROAD - 10.0), 1.5, MARKER)
		if what == "taxi":
			along.call(0.0, 2.6, MARKER)
		elif k % 8 < 3:
			along.call(0.0, 2.2, CHALK)
	for z: int in zebras:
		var x := -ROAD + 13.0
		while x < ROAD - 10.0:
			var c := way[z] + _dir(z).orthogonal() * x
			_bar(z, c - _dir(z) * 25.0, c + _dir(z) * 25.0, 11.0, CHALK)
			x += 20.6


## A long painted stroke, in lengths that are drawn when near.
func _stroke(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	for e: Array in DUG:
		var size := Vector2(e[1], e[2]) + Vector2.ONE * w * 0.5
		if not Rect2(e[0] - size, size * 2.0).intersects(Rect2(a, Vector2.ZERO).expand(b).grow(1.0)):
			continue
		var from := -1.0  # (no paint is left where the ground is dug up: only the parts outside it)
		var many := maxi(2, ceili(a.distance_to(b) / 4.0))
		for k in many + 1:
			var q := ((a.lerp(b, float(k) / many) - (e[0] as Vector2)) / size).abs()
			var gone := pow(q.x, 4.0) + pow(q.y, 4.0) < 1.0
			if not gone and from < 0.0:
				from = float(k) / many
			if from >= 0.0 and (gone or k == many):
				if (float(k) / many - from) * a.distance_to(b) > 6.0:
					_paint_bar(a.lerp(b, from), a.lerp(b, float(k) / many), w, col)
				from = -1.0
		return
	_paint_bar(a, b, w, col)


func _paint_bar(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var m := maxi(1, ceili(a.distance_to(b) / 240.0))
	for k in m:
		var p := a.lerp(b, float(k) / m)
		_bar(near_way(p), p, a.lerp(b, float(k + 1) / m), w, col)


## Figures on the ground: `size` from foot to top, read along u.
func _figures(text: String, at: Vector2, u: Vector2, size: float, thick: float, col: Color) -> void:
	var v := u.orthogonal()
	var x := -(text.length() * 0.86 - 0.24) * 0.5
	for ch in text:
		for part: Array in STROKES.get(ch, []):
			for k in range(0, part.size() - 2, 2):
				var a := at + (u * (x + float(part[k])) + v * (float(part[k + 1]) - 0.5)) * size
				var b := at + (u * (x + float(part[k + 2])) + v * (float(part[k + 3]) - 0.5)) * size
				var d := (b - a).normalized() * thick * 0.42
				_stroke(a - d, b + d, thick, col)
		x += 0.86


# ---------------------------------------------------------------- runways and taxiways

## A runway along y from x0 to x1, `half` its width; `west` and `east`: the letter each end goes by.
func _runway(y: float, x0: float, x1: float, half: float, west: String, east: String) -> void:
	for s: float in [-1.0, 1.0]:
		var at_x := x0
		while at_x < x1:  # (open where a taxiway joins it)
			if off_lap(Vector2(at_x + 12.0, y + s * half)) > ROAD + 34.0:
				_stroke(Vector2(at_x, y + s * (half - 9.0)), Vector2(minf(at_x + 25.0, x1), y + s * (half - 9.0)), 9.0, CHALK)
			at_x += 24.0
	var moved := 600.0 if y == SOUTH else 40.0  # (the closed one is entered before its threshold: that stretch has arrows)
	for e: Array in [[x0 + moved, 1.0, "09", west], [x1 - 30.0, -1.0, "27", east]]:
		var o := Vector2(e[0], y)
		var u := Vector2(e[1], 0)
		var v := Vector2(0, e[1])  # (to the right of who lands here)
		if moved > 100.0 and float(e[1]) > 0.0:
			_stroke(o - u * 14.0 - v * (half - 14.0), o - u * 14.0 + v * (half - 14.0), 16.0, CHALK)
			for k in 4:
				_arrow_head(o - u * 34.0 + v * (k - 1.5) * half * 0.46, u, 44.0)
			for k in 2:
				_stroke(o - u * (300.0 + k * 170.0), o - u * (200.0 + k * 170.0), 7.0, CHALK)
				_arrow_head(o - u * (190.0 + k * 170.0), u, 44.0)
		for k in 12:  # twelve stripes, a wider gap in the middle
			var off := (k - 5.5) * half * 0.152 + (7.0 if k > 5 else -7.0)
			_stroke(o + u * 18.0 + v * off, o + u * 200.0 + v * off, half * 0.08, CHALK)
		_figures(e[3], o + u * 282.0, v, 104.0, 25.0, CHALK)
		_figures(e[2], o + u * 432.0, v, 134.0, 29.0, CHALK)
		for s: float in [-1.0, 1.0]:
			for k in 3:
				_stroke(o + u * 720.0 + v * s * half * (0.3 + k * 0.13), o + u * 830.0 + v * s * half * (0.3 + k * 0.13), half * 0.08, CHALK)
			_stroke(o + u * 1010.0 + v * s * half * 0.42, o + u * 1190.0 + v * s * half * 0.42, half * 0.22, CHALK)
			for k in 2:
				_stroke(o + u * 1400.0 + v * s * half * (0.3 + k * 0.13), o + u * 1510.0 + v * s * half * (0.3 + k * 0.13), half * 0.08, CHALK)
	var x := x0 + moved + 530.0
	while x < x1 - 560.0:
		_stroke(Vector2(x, y), Vector2(minf(x + 130.0, x1 - 560.0), y), 7.0, CHALK)
		x += 217.0
	for k in 4:  # past its east end: not to be used
		var c := Vector2(x1 + 30.0 + k * 40.0, y)
		for s: float in [-1.0, 1.0]:
			_stroke(c, c + Vector2(-38.0, s * (half - 12.0)) if k > 0 else c + Vector2(-20.0, s * half * 0.5), 9.0, MARKER)


func _arrow_head(at: Vector2, u: Vector2, size: float) -> void:
	for s: float in [-1.0, 1.0]:
		_stroke(at, at - u * size + u.orthogonal() * s * size * 0.5, 8.0, CHALK)


## The crosses of a runway that is closed for now: one at each end.
func _closed() -> void:
	for x: float in [WEST + 330.0, 2694.0]:
		for s: float in [-1.0, 1.0]:
			_stroke(Vector2(x - 130.0, SOUTH - 130.0 * s), Vector2(x + 130.0, SOUTH + 130.0 * s), 30.0, MARKER)


## Where a taxiway meets the closed runway: [where, the way a plane comes, its name, what the red sign says].
const MEET := [[Vector2(-250, 560), Vector2.UP, "A", "09R"], [Vector2(1700, 540), Vector2.UP, "C", "09R-27L"], [Vector2(2890, 540), Vector2.UP, "D", "09R-27L"], [Vector2(3460, -40), Vector2.DOWN, "E", "27L-09R"],
	[Vector2(4000, -40), Vector2.DOWN, "F", "27L-09R"], [Vector2(380, -40), Vector2.DOWN, "B1", "27L-09R"], [Vector2(1000, -40), Vector2.DOWN, "B2", "27L-09R"]]


func _holds() -> void:
	for m: Array in MEET:
		var c: Vector2 = m[0]
		var u: Vector2 = m[1]
		var v := u.orthogonal()
		for k in 4:
			var o := c + u * k * 9.0
			if k < 2:
				_stroke(o - v * (ROAD - 12.0), o + v * (ROAD - 12.0), 3.6, MARKER)
			else:
				for j in 11:
					_stroke(o + v * ((j - 5) * 14.4 - 4.0), o + v * ((j - 5) * 14.4 + 4.0), 3.6, MARKER)
		for s: float in [-1.0, 1.0]:  # dashes beside the middle line say that it is near
			for k in 4:
				_stroke(c - u * (16.0 + k * 24.0) + v * s * 9.0, c - u * (30.0 + k * 24.0) + v * s * 9.0, 2.6, MARKER)


# ---------------------------------------------------------------- the planes at their gates

## [where, which way its nose points, how long, its tail's colour, its gate].
const PARKED := [[Vector2(1110, 1180), 0.0, 400.0, JET, "11"], [Vector2(1110, 1680), 0.0, 400.0, JET3, "13"], [Vector2(1690, 1180), PI, 400.0, JET2, "12"], [Vector2(1690, 1680), PI, 400.0, JET, "14", "prop"],
	[Vector2(2890, 1180), 0.0, 400.0, JET3, "21"], [Vector2(2890, 1680), 0.0, 400.0, JET2, "23"], [Vector2(3470, 1180), PI, 400.0, JET2, "22", "prop"], [Vector2(4000, 1520), -PI * 0.5, 560.0, JET, "", "four"], [Vector2(-690, 1130), PI * 0.5, 430.0, GOLD, "", "cargo"]]


func _stands() -> void:
	for p: Array in PARKED:
		var at: Vector2 = p[0]
		var u := Vector2.from_angle(p[1])
		var v := u.orthogonal()
		var l: float = p[2]
		_stroke(at - u * l * 0.78, at + u * l * 0.46, 3.4, MARKER)  # the line it rolls in along, and where its wheel stops
		_stroke(at + u * l * 0.39 - v * 16.0, at + u * l * 0.39 + v * 16.0, 4.0, MARKER)
		var q := [at + u * l * 0.53 - v * l * 0.5, at + u * l * 0.53 + v * l * 0.5, at - u * l * 0.54 + v * l * 0.5, at - u * l * 0.54 - v * l * 0.5]
		for k in 4:  # the red line nobody else may cross while it moves
			if off_lap(q[k]) > ROAD + 14.0 and off_lap(q[(k + 1) % 4]) > ROAD + 14.0:
				_stroke(q[k], q[(k + 1) % 4], 3.0, RED_PEN)
		if p[4] != "":
			_figures(p[4], at - u * l * 0.62 + v * 34.0, u.orthogonal() * -1.0, 34.0, 5.0, MARKER)


func _parked(p: Array) -> void:
	var at: Vector2 = p[0]
	var ang: float = p[1]
	var l: float = p[2]
	var u := Vector2.from_angle(ang)
	var kind: String = p[5] if p.size() > 5 else ""
	if kind == "prop":
		_short_hop(at + u * 48.0, ang, 300.0, p[3])
		return
	_put([["fill", Transform2D(0.0, Ink.SUN * l * 0.07) * Air.flat(at, ang, l), Color(0.12, 0.2, 0.5, 0.24)]])
	for e: float in [-1.0, 1.0]:  # (its engines stop the car; its wings are higher than one)
		g.roadside.add(Ink._ob(at + u * l * 0.08 + u.orthogonal() * e * l * 0.162, u, l * 0.055, l * 0.027), 30.0, INF)
	_big(Ink._ob(at, u, l * 0.47, l * 0.045), l * 0.2, func(pen) -> void: Air.plane(pen, at, ang, l, {"tail": p[3], kind: true}))
	if p[4] == "":
		return
	var left := u.orthogonal()  # people always go in and out on its left side
	var door := at + u * l * 0.362 + left * l * 0.05
	var mid := at + u * l * 0.362 + left * 112.0
	var wall := mid + u * (l * 0.138 + 24.0)
	_big(Ink._ob((mid + wall) * 0.5, u, wall.distance_to(mid) * 0.5, 11.0), 60.0, func(pen) -> void:
		pen.drum(mid, 5.0, 0.0, 30.0, GREY, GREY, -pen.away, 1.2)
		pen.small_box(Ink._ob(mid, u, 17.0, 5.0), 0.0, 6.0, Ink.PLAIN, NAVY, NAVY, 1.2)
		var legs: Array = [[(mid + wall) * 0.5, u, wall.distance_to(mid) * 0.5 + 11.0], [(mid + door) * 0.5, left, mid.distance_to(door) * 0.5]]
		if left.dot(Ink.away) < 0.0:
			legs.reverse()
		for q: Array in legs:
			pen.small_box(Ink._ob(q[0], q[1], q[2], 12.0), 30.0, 56.0, Ink.PLAIN, WHITE, GREY, 1.6, Ink.RIBS)
			for s: float in [-1.0, 1.0]:
				var out: Vector2 = (q[1] as Vector2).orthogonal() * s
				if out.dot(Ink.away) < 0.3:
					_flat(pen, (q[0] as Vector2) - (q[1] as Vector2) * (float(q[2]) - 8.0) + out * 12.3, (q[0] as Vector2) + (q[1] as Vector2) * (float(q[2]) - 8.0) + out * 12.3, 40.0, 50.0, Color(0.36, 0.48, 0.75), out.angle()))
	var jobs: Array = []
	_luggage(jobs, at - u * l * 0.19 - left * 104.0, ang, 3)
	var truck := at + u * l * 0.3 - left * l * 0.27
	if chance.randf() < 0.6:
		_car(jobs, "tanker", truck - left * 34.0, ang, JET)
	_cones_at(jobs, [at + u * l * 0.1 + left * l * 0.5, at + u * l * 0.1 - left * l * 0.5, at - u * l * 0.56])
	var men := at + u * l * 0.56 - left * 40.0
	if off_lap(men) > 130.0:
		person(men)
	person(at - u * l * 0.24 - left * 78.0)
	_put(jobs)


## A propeller plane at its stand: too low for the bridge, so people walk over to its own stairs, by the tail.
func _short_hop(at: Vector2, ang: float, l: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	var left := u.orthogonal()
	var jobs: Array = [["fill", Ink._ob(at + Ink.SUN * 16.0, u, l * 0.48, l * 0.05), Color(0.12, 0.2, 0.5, 0.24)], ["fill", Ink._ob(at + Ink.SUN * 24.0 + u * l * 0.03, u, l * 0.055, l * 0.5), Color(0.12, 0.2, 0.5, 0.24)],
		["fill", Ink._ob(at + Ink.SUN * 30.0 - u * l * 0.48, u, l * 0.04, l * 0.14), Color(0.12, 0.2, 0.5, 0.24)]]
	_luggage(jobs, at - u * l * 0.16 - left * 100.0, ang, 2)
	_cones_at(jobs, [at + u * l * 0.06 + left * l * 0.56, at + u * l * 0.06 - left * l * 0.56, at - u * l * 0.6])
	for k in 5:
		var man := at - u * l * 0.31 + left * (50.0 + k * 22.0) + u * (k * 9.0 + (k % 2) * 8.0)
		if off_lap(man) > 130.0:
			person(man)
	_put(jobs)
	_big(Ink._ob(at, u, l * 0.48, l * 0.05), l * 0.2, func(pen) -> void:
		Air.prop_liner(pen, at, ang, l, tint)
		for k in 4:  # (the stairs, folded down)
			var c := at - u * l * 0.31 + left * (l * 0.05 + 4.0 + k * 5.0)
			pen.small_box(Ink._ob(c, left, 2.5, 7.0), 0.0, 14.0 - k * 3.6, Ink.PLAIN, WHITE, GREY, 1.0))


## A white H in a ring, its foot along `down`.
func _helipad(jobs: Array, pad: Vector2, r: float, turn := 0.0) -> void:
	jobs.append(["disc", pad, r, Color(0.5, 0.63, 0.93, 1.0)])
	jobs.append(["ring", pad, r * 0.9, 7.0, CHALK])
	for e: Array in [[Vector2(-28, -42), Vector2(-28, 42)], [Vector2(28, -42), Vector2(28, 42)], [Vector2(-28, 0), Vector2(28, 0)]]:
		jobs.append(["poly_c", PackedVector2Array([pad + (e[0] as Vector2).rotated(turn) * r / 112.0, pad + (e[1] as Vector2).rotated(turn) * r / 112.0]), 13.0, CHALK])


## Two more helicopters: the big yellow one that fetches people, by the fire station, and an old one with a rotor at each end, on the
## museum's side.
func _helicopters() -> void:
	var jobs: Array = []
	var a: Vector2 = PADS[0]
	_helipad(jobs, a, 124.0)
	jobs.append(["fill", Ink._ob(a + Ink.SUN * 18.0, Vector2.from_angle(0.6), 88.0, 15.0), Color(BLUE_PEN, 0.22)])
	var b: Vector2 = PADS[1]
	_helipad(jobs, b, 150.0, 0.3)
	jobs.append(["fill", Ink._ob(b + Ink.SUN * 18.0, Vector2.from_angle(2.0), 100.0, 22.0), Color(BLUE_PEN, 0.22)])
	for p: Vector2 in [a + Vector2(-128, 60), a + Vector2(-146, 44), b + Vector2(150, 70), b + Vector2(168, 84), b + Vector2(120, 110)]:
		person(p)
	_put(jobs, true)
	_big(Ink._ob(a, Vector2.from_angle(0.6), 80.0, 17.0), 46.0, func(pen) -> void: Air.rescue(pen, a, 0.6, 180.0, GOLD, RED))
	_spin_up(a + Vector2.from_angle(0.6) * 10.8, Air.rescue_top(180.0), 20.0, 8.0, func(pen, h: float) -> void: Air.rotor(pen, h, 92.0, 5, BLUE_PEN), 30.0)
	_big(Ink._ob(b, Vector2.from_angle(2.0), 100.0, 19.0), 56.0, func(pen) -> void: Air.twin(pen, b, 2.0, 200.0, JET3, WHITE))
	for e: Array in Air.twin_tops(b, 2.0, 200.0):
		_spin_up(e[0], e[1], 20.0, 2.4 if e[0] == Air.twin_tops(b, 2.0, 200.0)[0][0] else -2.4, func(pen, h: float) -> void: Air.rotor(pen, h, 96.0, 3, BLUE_PEN), 30.0)


## A little tug and its carts of suitcases, from at along ang.
func _luggage(jobs: Array, at: Vector2, ang: float, many: int) -> void:
	var u := Vector2.from_angle(ang)
	for k in many + 1:
		var p := at - u * k * 36.0
		Kit.shadow(jobs, Ink._ob(p, u, 14.0, 8.0), 10.0)
		Kit.stand(jobs, Ink._ob(p, u, 14.0, 8.0), 24.0, func(pen) -> void:
			for x: float in [-8.0, 8.0]:
				for e: float in [-1.0, 1.0]:
					Cars._wheel(pen, p + u * x + u.orthogonal() * e * 7.6, u, u.orthogonal() * e, 3.6)
			if k == 0:
				Cars._crate(pen, p, ang, 4.0, 0.0, 10.0, 7.5, 4.0, 13.0, RED)
				Cars._crate(pen, p, ang, -8.0, 0.0, 5.0, 7.5, 4.0, 21.0, RED)
				return
			Cars._crate(pen, p, ang, 0.0, 0.0, 14.0, 8.0, 5.0, 8.0, GREY)
			for j in 5:
				var tint: Color = [JET, WHITE, RED, JET3, GOLD][(j + k * 2) % 5]
				Cars._crate(pen, p, ang, -9.0 + j * 4.6, -3.6 + (j % 2) * 7.0, 2.6, 3.4, 8.0, 14.0 + (j * 3) % 5, tint, 0.8))
		(jobs[-1] as Array).append("loose")


## Between the two ways of the hairpin: where the gates keep what they need, on an island with a kerb, under a tall light.
func _between() -> void:
	var jobs: Array = []
	_pave(jobs, _box(2150, 850, 2440, 1610), Color(0.95, 0.96, 1.0), 40.0)
	for k in 7:
		var y := 900.0 + k * 86.0
		jobs.append(["poly_c", PackedVector2Array([Vector2(2222, y), Vector2(2368, y)]), 2.6, RED_PEN])
		if k == 3:
			_tall_lamp(jobs, Vector2(2295, y + 43.0))
		elif k % 3 == 0:
			_luggage(jobs, Vector2(2345, y + 43.0), 0.0, 2)
		elif k % 3 == 1:
			for x: float in [2255.0, 2332.0]:
				var c := Vector2(x, y + 43.0)
				Kit.shadow(jobs, Ink._ob(c, Vector2.RIGHT, 32.0, 24.0), 24.0)
				Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 32.0, 24.0), 34.0, func(pen) -> void:
					pen.small_box(Ink._ob(c, Vector2.RIGHT, 32.0, 24.0), 0.0, 32.0, Ink.PLAIN, WHITE if x < 2300.0 else JET3, GREY, 1.6, Ink.RIBS))
		else:
			_car(jobs, "van", Vector2(2295, y + 43.0), 0.0, GOLD)
	_put(jobs, true)


func _cones_at(jobs: Array, list: Array) -> void:
	for c: Vector2 in list:
		if off_lap(c) < ROAD + 10.0 and off_lap(c) > 4.0 and _is(near_way(c)) != "run":
			continue
		Kit.shadow(jobs, Ink._ob(c, Vector2.RIGHT, 4.0, 4.0), 12.0)
		Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 5.0, 5.0), 17.0, func(pen) -> void: pen.round_cone(c, 6.0, 17.0))
		(jobs[-1] as Array).append("loose")


# ---------------------------------------------------------------- the buildings

func _piers() -> void:
	for x: float in [1400.0, 3180.0]:
		_block_of(x - 65.0, 980.0, x + 65.0, 1956.0, 74.0, CREAM, GREY, func(pen) -> void:
			for k in 24:
				var y := 992.0 + k * 40.0
				_flat(pen, Vector2(x - 65.6, y), Vector2(x - 65.6, y + 35.0), 34.0, 62.0, GLASSY if k % 4 else LIT, PI)
				_flat(pen, Vector2(x - 65.6, y + 4.0), Vector2(x - 65.6, y + 31.0), 4.0, 20.0, SLATE, PI))


func _terminal() -> void:
	_block_of(700, 1960, 3900, 2380, 118.0, CREAM, GREY, func(pen) -> void:
		_glazed(pen, 730, 3870, 2380, 6.0, 78.0, 5)
		for k in 25:
			pen.upright(Vector2(730 + k * 130.8, 2383), 0.0, 100.0, 2.6, Vector2.RIGHT)
		_signboard(pen, "DEPARTURES", Vector2(1500, 2381), 190.0, 84.0, 112.0, JET)
		_signboard(pen, "ARRIVALS", Vector2(3000, 2381), 160.0, 84.0, 112.0, JET)
		for k in 48:  # the glass in its west wall
			var y := 1975.0 + k * 8.3
			_flat(pen, Vector2(699.4, y), Vector2(699.4, y + 7.0), 20.0, 78.0, GLASSY if k % 6 else LIT, PI))


## The control tower: a slim shaft, wider at the top, with glass all round that leans out.
func _control() -> void:
	var at := Vector2(260, 1820)
	_big(Ink._ob(at, Vector2.RIGHT, 80.0, 60.0), 34.0, func(pen) -> void: pen.box(Ink._ob(at, Vector2.RIGHT, 80.0, 60.0), 0.0, 34.0, Ink.PLAIN, WHITE, GREY, 2.2))
	_big(Ink._ob(at - Ink.away * 8.0, Vector2.RIGHT, 22.0, 22.0), 330.0, func(pen) -> void:
		pen.drum(at, 24.0, 30.0, 250.0, WHITE, WHITE, -pen.away, 2.4)
		for h: float in [90.0, 150.0, 210.0]:
			pen.trace(Ink.ring(at, 24.4, 20), [h], 1.0)
		pen.drum(at, 44.0, 250.0, 264.0, JET, GREY, -pen.away, 2.2)
		for k in 16:
			var a := Vector2.from_angle(k * TAU / 16.0)
			var b := Vector2.from_angle((k + 1) * TAU / 16.0)
			if (a + b).dot(Ink.away) < 0.8:
				pen.bold = true
				pen.quad([at + a * 38.0, at + b * 38.0, at + b * 48.0, at + a * 48.0], [264.0, 264.0, 296.0, 296.0], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0, 0.05)], Ink.PLAIN, GLASSY, [3.0, 3.0, 3.0, 3.0])
				pen.bold = false
				pen.line(at + a * 38.0, at + a * 48.0, 264.0, 296.0, 1.4, Ink.INK, 0.0)
		pen.drum(at, 52.0, 296.0, 304.0, WHITE, WHITE, -pen.away, 2.2)
		pen.drum(at, 12.0, 304.0, 316.0, RED, RED, -pen.away, 1.4)
		for e: float in [-20.0, 20.0]:
			pen.upright(at + pen.across * e, 304.0, 340.0, 1.4, pen.across))


func _cargo() -> void:
	var jobs: Array = []
	for k in 6:
		var at := Vector2(-60 + (k % 3) * 118, 950 + (k / 3) * 300)
		var high := 1 + (k * 5) % 3
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 34.0, 22.0), high * 28.0, func(pen) -> void:  # (a whole stack at once, from the ground up: one by one, the top box could be drawn behind the one it stands on)
			for j in high:
				var p := at + Vector2(j * 3.0, (j % 2) * 3.0)
				var h := j * 28.0
				pen.small_box(Ink._ob(p, Vector2.RIGHT, 34.0, 22.0), h, h + 27.0, Ink.PLAIN, [JET3, WHITE, RED, WHITE, JET][(k + j) % 5], GREY, 1.6)
				for e in 3:
					pen.line(p + Vector2(-17 + e * 17, -22), p + Vector2(-17 + e * 17, 22), h + 27.4, h + 27.4, 1.0, Ink.INK, 0.0))
	for k in 8:  # (and a wall of them where one could drive straight on)
		var at := Vector2(-285 + (k % 2) * 72, 915 + (k / 2) * 138)
		var many := 2 + k % 2
		Kit.stand(jobs, Ink._ob(at, Vector2.DOWN, 58.0, 31.0), many * 34.0, func(pen) -> void:
			for j in many:
				pen.small_box(Ink._ob(at, Vector2.DOWN, 58.0, 31.0), j * 34.0, j * 34.0 + 33.0, Ink.PLAIN, [RED, JET3, WHITE, JET, GOLD][(k + j * 2) % 5], [RED, JET3, WHITE, JET, GOLD][(k + j * 2) % 5], 1.8, Ink.RIBS))
		g.roadside.add(Ink._ob(at, Vector2.DOWN, 58.0, 31.0), 60.0, INF)
	_car(jobs, "lorry", Vector2(-480, 1320), 0.0, RED)
	_put(jobs)


## The hole in the closed runway: barriers round it, a digger in it, cones that lead you off.
func _works() -> void:
	var jobs: Array = []
	var pit := _box(2010, 100, 2570, 400)
	jobs.append(["fill", pit, Color(0.95, 0.94, 0.9, 1.0)])
	jobs.append(["poly_c", pit + PackedVector2Array([pit[0]]), 2.4, Color(BLUE_PEN, 0.9)])
	for k in 170:
		var p := Vector2(rng.randf_range(2020, 2560), rng.randf_range(110, 390))
		jobs.append(["poly_c", PackedVector2Array([p, p + Vector2(rng.randf_range(4, 18), rng.randf_range(-6, 6))]), 1.2, Color(BLUE_PEN, 0.4)])
	for k in 11:
		for y: float in [84.0, 416.0]:
			_barrier_along(jobs, Vector2(2030 + k * 52.0, y), Vector2.RIGHT)
	for k in 6:
		for x: float in [1992.0, 2588.0]:
			_barrier_along(jobs, Vector2(x, 118 + k * 52.0), Vector2.DOWN)
	var cones: Array = []
	for k in 7:
		cones.append(Vector2(2650 + k * 66.0, 126.0 - k * 10.0))
	_cones_at(jobs, cones)
	for e: Array in [[Vector2(1992, 250), 200.0, 6.0], [Vector2(2588, 250), 200.0, 6.0]]:
		g.roadside.add(Ink._ob(e[0], Vector2.DOWN, e[1], e[2]), 20.0, INF)
	for y: float in [84.0, 416.0]:
		g.roadside.add(Ink._ob(Vector2(2290, y), Vector2.RIGHT, 300.0, 6.0), 20.0, INF)
	for k in 2:  # the huts of those who work here
		var hut := Vector2(2130 + k * 330.0, -40)
		_block_of(hut.x - 110.0, hut.y - 34.0, hut.x + 110.0, hut.y + 34.0, 44.0, [GOLD, WHITE][k], GREY, func(pen) -> void:
			for j in 4:
				_flat(pen, hut + Vector2(-92 + j * 48, 34.6), hut + Vector2(-60 + j * 48, 34.6), 4.0 if j == 1 else 16.0, 34.0, GLASSY if j != 1 else NAVY))
	for e: Array in [[Vector2(2190, 220), 0.5], [Vector2(2420, 300), 2.7]]:
		_digger(jobs, e[0], e[1])
	for k in 3:  # what they dug up
		var c := Vector2(2100 + k * 170.0, 360.0 if k != 1 else 150.0)
		_heap(jobs, c)
	_put(jobs, true)


## The closed runway gets a new surface a piece at a time, now on one side and now on the other: the way that is left open swings
## round where they are at work. A patch that is dug up, what digs it, what rolls it, and the lorry that brings the rest.
func _repairs() -> void:
	var jobs: Array = []
	for e: Array in DUG.slice(0, 3):
		_dug(jobs, e[0], e[1], e[2])
	_car(jobs, "lorry", Vector2(0, 62), 0.04, RED)
	_heap(jobs, Vector2(-44, 104))
	_car(jobs, "lorry", Vector2(664, 116), 1.5, GOLD)
	_digger(jobs, Vector2(590, 158), 0.7)
	_heap(jobs, Vector2(650, 214))
	_heap(jobs, Vector2(578, 236))
	_roller(jobs, Vector2(664, 290), 1.62)
	_heap(jobs, Vector2(590, 312))
	_paver(jobs, Vector2(610, 386), PI * 0.5)
	_heap(jobs, Vector2(674, 400))
	_digger(jobs, Vector2(3212, 88), 0.3)
	_heap(jobs, Vector2(3296, 92))
	_cones_at(jobs, [Vector2(-116, 92), Vector2(124, 84), Vector2(514, 120), Vector2(508, 200), Vector2(508, 290), Vector2(514, 376), Vector2(3098, 108), Vector2(3150, 148), Vector2(3250, 148)])
	for q: Vector2 in [Vector2(48, 100), Vector2(556, 270), Vector2(626, 250), Vector2(3160, 60)]:
		person(q)
	_put(jobs, true)


## Further on it is where the airport keeps what it has no room for: containers, stairs, a bus. One stack stands across the end of
## the straight, seen from afar, where the way turns off the runway.
func _stores() -> void:
	var jobs: Array = []
	for k in 7:  # right across it, behind where it is dug up: the way on goes round
		_stack(jobs, Vector2(752, 64 + k * 62), [2, 1, 2, 3, 2, 1, 2][k])
		if k < 6:
			_stack(jobs, Vector2(829, 95 + k * 62), [1, 2, 2, 1, 2, 2][k])
	for e: Array in [[Vector2(1290, 84), 2], [Vector2(1368, 84), 1],
			[Vector2(1340, 422), 2], [Vector2(1418, 422), 1], [Vector2(1496, 422), 2],
			[Vector2(1908, 88), 2], [Vector2(1922, 148), 2], [Vector2(1928, 208), 3], [Vector2(1922, 268), 2],
			[Vector2(3060, 408), 2], [Vector2(3140, 384), 1], [Vector2(3222, 386), 2], [Vector2(3150, 440), 1]]:
		_stack(jobs, e[0], e[1])
	for e: Array in [["stairs", Vector2(1440, 76), 1.9, GOLD], ["tanker", Vector2(1186, 68), 0.1, RED], ["bus", Vector2(1956, 366), 1.57, GOLD], ["stairs", Vector2(1908, 344), 1.2, GOLD], ["stairs", Vector2(3236, 436), 0.1, GOLD]]:
		_car(jobs, e[0], e[1], e[2], e[3])
	_luggage(jobs, Vector2(1540, 62), 0.0, 3)
	_put(jobs, true)


func _stack(jobs: Array, at: Vector2, many: int) -> void:
	Kit.shadow(jobs, Ink._ob(at, Vector2.RIGHT, 35.0, 23.0), many * 24.0)
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 35.0, 23.0), many * 33.0, func(pen) -> void:
		for j in many:
			var tint: Color = [WHITE, JET3, RED, WHITE, GOLD, JET][(int(at.x / 39.0) + int(at.y / 58.0) * 2 + j) % 6]
			pen.small_box(Ink._ob(at, Vector2.RIGHT, 35.0, 23.0), j * 33.0, j * 33.0 + 32.0, Ink.PLAIN, tint, tint, 1.8, Ink.RIBS))


func _dug(jobs: Array, c: Vector2, rx: float, ry: float) -> void:
	var p := PackedVector2Array()
	for k in 28:
		var a := Vector2.from_angle(k * TAU / 28.0)
		var f := 1.0 / pow(pow(absf(a.x), 4.0) + pow(absf(a.y), 4.0), 0.25)
		p.append(c + a * f * Vector2(rx, ry) * rng.randf_range(0.93, 1.05))
	jobs.append(["fill", p, Color(0.95, 0.93, 0.86)])
	jobs.append(["poly_c", p + PackedVector2Array([p[0]]), 2.6, Color(BLUE_PEN, 0.9)])
	for k in int(rx * ry / 260.0):
		var q := c + Vector2(rng.randf_range(-0.85, 0.85) * rx, rng.randf_range(-0.85, 0.85) * ry)
		jobs.append(["poly_c", PackedVector2Array([q, q + Vector2(rng.randf_range(4, 16), rng.randf_range(-5, 5))]), 1.2, Color(BLUE_PEN, 0.4)])


func _heap(jobs: Array, c: Vector2) -> void:
	Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 34.0, 22.0), 24.0, func(pen) -> void:
		for j in 12:
			var a := Vector2.from_angle(j * TAU / 12.0)
			var b := Vector2.from_angle((j + 1) * TAU / 12.0)
			Air.sheet(pen, PackedVector2Array([c + a * Vector2(36, 24), c + b * Vector2(36, 24), c]), [0.0, 0.0, 26.0], SAND, 0.8, Ink.dark((a + b).normalized()) * 0.6))


func _lying(pen, at: Vector2, u: Vector2, r: float, half: float, tint: Color) -> void:  # a drum on its side, across u
	Air.tube(pen, at + u.orthogonal() * half, u.orthogonal(), [[0.0, 0.85, 0.0], [0.04, 1.0, 0.0], [0.96, 1.0, 0.0], [1.0, 0.85, 0.0]], half * 2.0, r, r, func(_t: float, _z: float) -> Color: return tint, 1.5, 12)


func _roller(jobs: Array, at: Vector2, ang: float) -> void:
	var u := Vector2.from_angle(ang)
	Kit.shadow(jobs, Ink._ob(at, u, 38.0, 17.0), 24.0)
	Kit.stand(jobs, Ink._ob(at, u, 38.0, 17.0), 46.0, func(pen) -> void:
		var ends := [-1.0, 1.0] if u.dot(Ink.away) < 0.0 else [1.0, -1.0]
		_lying(pen, at + u * ends[0] * 25.0, u, 13.0, 16.0, GREY)
		Cars._crate(pen, at, ang, 0.0, 0.0, 22.0, 13.0, 12.0, 30.0, GOLD, 1.6)
		for e: Vector2 in [Vector2(-8, -10), Vector2(-8, 10), Vector2(10, -10), Vector2(10, 10)]:
			pen.upright(at + u * e.x + u.orthogonal() * e.y, 30.0, 48.0, 1.4, pen.across)
		Cars._crate(pen, at, ang, 1.0, 0.0, 12.0, 13.0, 48.0, 51.0, WHITE, 1.4)
		_lying(pen, at + u * ends[1] * 25.0, u, 13.0, 16.0, GREY))


func _paver(jobs: Array, at: Vector2, ang: float) -> void:
	var u := Vector2.from_angle(ang)
	jobs.append(["fill", Ink._ob(at - u * 78.0, u, 60.0, 30.0), Color(0.3, 0.36, 0.55, 0.8)])  # (what it has just laid)
	Kit.shadow(jobs, Ink._ob(at, u, 38.0, 26.0), 26.0)
	Kit.stand(jobs, Ink._ob(at, u, 38.0, 26.0), 50.0, func(pen) -> void:
		Cars._crate(pen, at, ang, -30.0, 0.0, 8.0, 32.0, 1.0, 12.0, GREY, 1.6)
		Cars._crate(pen, at, ang, -4.0, 0.0, 24.0, 18.0, 4.0, 28.0, GOLD, 1.6)
		Cars._crate(pen, at, ang, 28.0, 0.0, 10.0, 24.0, 4.0, 24.0, DARK_, 1.6)
		for e: float in [-13.0, 13.0]:
			pen.upright(at - u * 10.0 + u.orthogonal() * e, 28.0, 50.0, 1.4, pen.across)
		Cars._crate(pen, at, ang, -10.0, 0.0, 13.0, 18.0, 50.0, 53.0, RED, 1.4))


func _barrier_along(jobs: Array, at: Vector2, u: Vector2) -> void:
	Kit.stand(jobs, Ink._ob(at, u, 24.0, 4.0), 18.0, func(pen) -> void:
		for k in 4:
			var c: Color = RED if k % 2 == 0 else WHITE
			pen.small_box(Ink._ob(at + u * (k - 1.5) * 12.0, u, 6.0, 4.5), 0.0, 16.0, Ink.PLAIN, c, c, 1.2))
	(jobs[-1] as Array).append("loose")


func _digger(jobs: Array, at: Vector2, ang: float) -> void:
	var u := Vector2.from_angle(ang)
	Kit.shadow(jobs, Ink._ob(at, u, 34.0, 24.0), 30.0)
	Kit.stand(jobs, Ink._ob(at, u, 34.0, 24.0), 80.0, func(pen) -> void:
		for e: float in [-1.0, 1.0]:
			Cars._crate(pen, at, ang, 0.0, e * 18.0, 34.0, 7.0, 0.0, 14.0, DARK_, 1.4)
		var arm := func() -> void:
			var p := [at + u * 18.0, at + u * 62.0, at + u * 98.0, at + u * 84.0]
			var h := [30.0, 78.0, 46.0, 12.0]
			for k in 3:
				for s: float in [-3.4, 3.4]:
					pen.line(p[k] + u.orthogonal() * s, p[k + 1] + u.orthogonal() * s, h[k], h[k + 1], 5.0, GOLD, 1.0)
				pen.line(p[k], p[k + 1], h[k] + 4.0, h[k + 1] + 4.0, 1.4, Ink.INK, 0.0)
			Cars._crate(pen, p[3], ang, 0.0, 0.0, 9.0, 12.0, 2.0, 18.0, GREY, 1.4)
		if u.dot(Ink.away) > 0.0:
			arm.call()
		Cars._crate(pen, at, ang, -6.0, 0.0, 28.0, 20.0, 16.0, 36.0, GOLD, 1.6)
		Cars._crate(pen, at, ang, 8.0, -9.0, 13.0, 10.0, 36.0, 58.0, Color(0.5, 0.62, 0.85), 1.4)
		if u.dot(Ink.away) <= 0.0:
			arm.call())


# ---------------------------------------------------------------- signs and lights

## A low sign beside a taxiway, to be read by who comes along u: its panels from left to right, [what it says, its ground, its
## writing].
func _low(jobs: Array, at: Vector2, u: Vector2, panels: Array) -> void:
	if off_lap(at) < ROAD + 6.0:
		return
	var wide := 0.0
	for p: Array in panels:
		wide += String(p[0]).length() * 18.5 + 15.0
	Kit.shadow(jobs, Ink._ob(at, u.orthogonal(), wide * 0.5, 3.0), 20.0)
	Kit.stand(jobs, Ink._ob(at, u.orthogonal(), wide * 0.5, 4.0), 40.0, func(pen) -> void:
		var v := _right(u)
		for e: float in [-0.35, 0.35]:
			pen.upright(at + v * wide * e, 0.0, 10.0, 2.0, pen.across)
		pen.bold = true
		var on := {"at": func(x: float, y: float) -> Array: return [at - u * 2.0 + v * x + u * (y + 17.0) * 0.8, 25.0 + y * 0.75], "side": Ink.NO_SIDE, "size": 1.0}
		var x := -wide * 0.5
		for p: Array in panels:
			var w: float = String(p[0]).length() * 18.5 + 15.0
			_face(pen, on, _oblong(x + w * 0.5, 0.0, w, 34.0), p[1], PEN, 1.4, false)
			var text: String = p[0]
			if text.contains("-"):
				var k := text.find("-")
				_mark(pen, on, Vector2(x + 7.5 + (k + 0.2) * 18.5, 0), Vector2(x + 7.5 + (k + 0.8) * 18.5, 0), 2.6, p[2])
			_letters(pen, on, text, 21.0, Vector2(x + w * 0.5, 0), p[2])
			x += w
		pen.bold = false)
	(jobs[-1] as Array).append("loose")


func _airfield_signs() -> void:
	var jobs: Array = []
	for m: Array in MEET:
		var u: Vector2 = m[1]
		var left := -_right(u)
		var text: String = m[3]
		var half := (text.length() * 18.5 + 49.0) * 0.5
		_low(jobs, (m[0] as Vector2) + left * (ROAD + 24.0 + half), u, [[m[2], Color(0.12, 0.13, 0.2), MARKER], [text, RED, WHITE]])
	# on the runway: which way off it
	for e: Array in [[Vector2(1470, SOUTH + RW + 30.0), Vector2.RIGHT, "C"], [Vector2(3230, SOUTH - RW - 30.0), Vector2.RIGHT, "E"], [Vector2(2060, 560), Vector2.DOWN, "T1"]]:
		_low(jobs, e[0], e[1], [[e[2], MARKER, PEN]])
	for k in 3:  # how much runway is left
		_low(jobs, Vector2(690 + k * 460.0 + (60.0 if k == 1 else 0.0), SOUTH - RW - 34.0), Vector2.RIGHT, [[str(5 - k), Color(0.12, 0.13, 0.2), WHITE]])
	var sock := Vector2(640, 640)  # the wind, for those who land
	Kit.stand(jobs, Ink._ob(sock, Vector2.RIGHT, 5.0, 5.0), 110.0, func(pen) -> void:
		pen.upright(sock, 0.0, 96.0, 2.4, pen.across)
		for k in 5:
			var a := Vector2(1.0, 0.25).normalized()
			var rad := 11.0 - k * 1.5
			Air.tube(pen, sock + a * (4.0 + k * 17.0 + 17.0), a, [[0.0, (rad - 1.5) / rad, 0.0], [1.0, 1.0, 0.0]], 17.0, rad, 90.0 - k * 2.0, func(_t: float, _z: float) -> Color: return RED if k % 2 == 0 else WHITE, 1.2, 10))
	_put(jobs, true)


## The little lamps along the edges: blue ones by a taxiway, white ones by a runway.
func _edge_lights() -> void:
	var jobs: Array = []
	var spots: Array = []
	for k in range(0, way.size(), 6):
		if _is(k) == "taxi":
			for s: float in [-1.0, 1.0]:
				var p := _at(k) + _dir(k).orthogonal() * s * (ROAD + 20.0)
				if not _on_hard(p):
					spots.append([p, JET])
	for k in 34:
		for s: float in [-1.0, 1.0]:
			spots.append([Vector2(WEST + 40.0 + k * 148.0, SOUTH + s * (RW + 12.0)), WHITE])
	for e: Array in spots:
		var p: Vector2 = e[0]
		if off_lap(p) < ROAD + 12.0:
			continue
		Kit.shine(p, 9.0, Color(1.0, 0.95, 0.85) if e[1] == WHITE else Color(0.25, 0.45, 1.0), 56.0, "sign")
		Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 4.0, 4.0), 12.0, func(pen) -> void:
			pen.drum(p, 4.0, 0.0, 6.0, GOLD, GOLD, -pen.away, 0.9)
			pen.drum(p, 3.2, 6.0, 12.0, e[1], e[1], -pen.away, 1.0))
		(jobs[-1] as Array).append("loose")
	_put(jobs, true)


const LIGHTS := true  # the airport's lights after dark (docs/weather.md)
const GREEN_L := Color(0.2, 1.0, 0.45)
const RED_L := Color(1.0, 0.2, 0.14)
const AMBER_L := Color(1.0, 0.72, 0.2)
const WHITE_L := Color(1.0, 0.95, 0.85)
const BLUE_L := Color(0.25, 0.45, 1.0)


## The lights of an airport, as real ones have them: small coloured ones low on the ground, which say what is what without blinding
## a pilot (taxiway: blue edges, green middle, yellow where one waits; runway: white edges, green where it begins, red where it ends),
## tall masts that shine down on the planes at their gates, a red light on top of whatever is high, and street lamps only along
## the roads for cars.
func _after_dark() -> void:
	if not LIGHTS:
		return
	if g.get("night") != null:
		g.night.mat.set_shader_parameter("sea", 0.0)
	var jobs: Array = []
	var small := func(p: Vector2, col: Color, reach := 34.0, h := 1.0, kind := "sign") -> void: Kit.shine(p, h, col, reach, kind)
	for k in range(0, way.size(), 5):
		if _is(k) == "taxi":
			small.call(_at(k), GREEN_L)
	var side := 1.0
	for k in range(8, way.size() - 8, 21):  # the roads for cars
		var p := _at(k) + _dir(k).orthogonal() * side * (ROAD + 24.0)
		if _is(k) == "road" and _is(k - 8) == "road" and _is(k + 8) == "road" and off_lap(p) > ROAD + 18.0 and not Rect2(640, 850, 3760, 1190).has_point(p):
			Kit.lamp(jobs, p, -_dir(k).orthogonal() * side, rng)
			side = -side
	for m: Array in MEET:  # wait here: a yellow row across, and one that blinks on each side
		var v := (m[1] as Vector2).orthogonal()
		for j in 7:
			small.call((m[0] as Vector2) + v * (j - 3) * (ROAD - 14.0) / 3.0, AMBER_L, 30.0)
		for s: float in [-1.0, 1.0]:
			small.call((m[0] as Vector2) + v * s * (ROAD + 18.0), AMBER_L, 60.0, 10.0, "blink")
	for k in 37:  # the runway in use; planes come in from the east
		var x := -880.0 + k * 148.0
		for s: float in [-1.0, 1.0]:
			small.call(Vector2(x, NORTH + s * 178.0), AMBER_L if k < 9 else WHITE_L, 56.0, 9.0)
		small.call(Vector2(x, NORTH), WHITE_L, 30.0)
	for k in 13:
		small.call(Vector2(4460.0, NORTH + (k - 6) * 27.0), GREEN_L, 48.0, 5.0)
		small.call(Vector2(-900.0, NORTH + (k - 6) * 27.0), RED_L, 48.0, 5.0)
		for j in (9 if k == 4 else 3):
			var p := Vector2(4690.0 + k * 92.0, NORTH + (j - (4 if k == 4 else 1)) * 17.0)
			if off_lap(p) > ROAD + 12.0:
				small.call(p, WHITE_L, 44.0, 16.0)
	for k in 4:
		small.call(Vector2(3700, NORTH + 206 + k * 24.0), WHITE_L if k < 2 else RED_L, 50.0, 12.0)
	for k in 34:  # the taxiway beside it
		small.call(Vector2(-780.0 + k * 148.0, -455.0), GREEN_L)
		for s: float in [-1.0, 1.0]:
			small.call(Vector2(-780.0 + k * 148.0, -455.0 + s * 70.0), BLUE_L, 50.0, 6.0)
	# the masts over the gates, between two planes, with their backs to the building: [where, what they shine on]
	for x: float in [1400.0, 3180.0]:
		for s: float in [-1.0, 1.0]:
			_mast(jobs, Vector2(x + s * 78.0, 1430.0), [Vector2(x + s * 290.0, 1200.0), Vector2(x + s * 290.0, 1660.0)])
	_mast(jobs, Vector2(4240.0, 1290.0), [Vector2(4040.0, 1480.0)])
	_mast(jobs, Vector2(-900.0, 900.0), [Vector2(-700.0, 1080.0)])
	_mast(jobs, Vector2(1900.0, 60.0), [Vector2(2290.0, 250.0)])  # (those who mend the runway work at night)
	for e: Array in [[Vector2(260, 1820), 318.0], [Vector2(5350, 150), 168.0], [Vector2(4625, 685), 116.0], [Vector2(4945, 685), 116.0], [Vector2(700, 2380), 120.0], [Vector2(3900, 2380), 120.0], [Vector2(-880, 1680), 95.0], [Vector2(-684, 1906), 95.0]]:
		small.call(e[0], RED_L, 58.0, e[1])
	for x: float in [4625.0, 4945.0]:  # out of the hangars' doors
		Kit.shine(Vector2(x, 890.0), 0.0, WHITE_L, 190.0, "house")
	for e: Array in [[PADS[0], 132.0], [PADS[1], 158.0]]:
		for k in 10:
			small.call((e[0] as Vector2) + Vector2.from_angle(k * TAU / 10.0) * float(e[1]), GREEN_L, 40.0, 3.0)
	_put(jobs, true)


## A tall mast with lamps that look down at what stands on the apron (never up, nor at the tower), and a red light on top.
func _mast(jobs: Array, at: Vector2, tos: Array) -> void:
	if off_lap(at) < ROAD + 20.0:
		return
	const HIGH := 185.0
	for to: Vector2 in tos:
		Kit.flood(at, HIGH - 4.0, to, 270.0)
	Kit.shine(at, HIGH + 8.0, RED_L, 46.0, "sign")
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 7.0, 7.0), HIGH + 8.0, func(pen) -> void:
		pen.drum(at, 8.0, 0.0, 10.0, GREY, GREY, -pen.away, 1.4)
		pen.upright(at, 10.0, HIGH, 3.0, pen.across)
		pen.small_box(Ink._ob(at, Vector2.DOWN, 24.0, 5.0), HIGH - 8.0, HIGH, Ink.PLAIN, Color(0.5, 0.52, 0.56), Color(0.98, 0.88, 0.54), 1.6))


# ---------------------------------------------------------------- what keeps you on your way

## A fence that holds, from a to b, not across the lap. `blast`: the slanted plates that turn the wind of the engines upwards;
## otherwise wire between posts, leaning out at the top.
func _hold(jobs: Array, a: Vector2, b: Vector2, blast := false) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 44.0))
	var u := (b - a).normalized()
	var v := u.orthogonal()
	if v.dot(Ink.away) > 0.0:
		v = -v
	for k in n:
		var p := a.lerp(b, float(k) / n)
		var q := a.lerp(b, float(k + 1) / n)
		var m := (p + q) * 0.5
		if off_lap(p) < ROAD + 20.0 or off_lap(q) < ROAD + 20.0:
			continue
		g.roadside.add(Ink._ob(m, u, 23.0, 6.0 if not blast else 12.0), 34.0, INF)
		if blast:
			Kit.shadow(jobs, Ink._ob(m, u, 22.0, 12.0), 26.0)
			Kit.stand(jobs, Ink._ob(m, u, 22.0, 12.0), 46.0, func(pen) -> void:
				var tint: Color = RED if k % 2 == 0 else WHITE
				Air.sheet(pen, PackedVector2Array([p + v * 12.0, q + v * 12.0, q - v * 10.0, p - v * 10.0]), [0.0, 0.0, 44.0, 44.0], tint, 1.8, 0.12)
				for j in 3:
					var t := (j + 1) / 4.0
					pen.line((p + v * 12.0).lerp(p - v * 10.0, t), (q + v * 12.0).lerp(q - v * 10.0, t), 44.0 * t, 44.0 * t, 0.9, Ink.INK, 0.0))
		else:
			Kit.stand(jobs, Ink._ob(m, u, 22.0, 3.0), 40.0, func(pen) -> void:
				for e: Vector2 in [p, q]:
					pen.upright(e, 0.0, 34.0, 1.5, pen.across)
					pen.line(e, e + v * 6.0, 34.0, 41.0, 1.2, Ink.INK, 0.0)
				for h: float in [3.0, 33.0]:
					pen.line(p, q, h, h, 1.1, Ink.INK, 0.0)
				pen.line(p + v * 6.0, q + v * 6.0, 41.0, 41.0, 0.8, Ink.INK, 0.0)
				for j in 5:
					pen.line(p.lerp(q, j / 5.0), p.lerp(q, minf(1.0, j / 5.0 + 0.34)), 3.0, 33.0, 0.6, Ink.INK, 0.0)
					pen.line(p.lerp(q, minf(1.0, j / 5.0 + 0.34)), p.lerp(q, j / 5.0), 3.0, 33.0, 0.6, Ink.INK, 0.0))


func _fences() -> void:
	var jobs: Array = []
	for e: Array in [[Vector2(612, 480), Vector2(612, 2040)], [Vector2(4420, 900), Vector2(4420, 2040)]]:  # the aprons' sides: engines blow that way
		_hold(jobs, e[0], e[1], true)
	for e: Array in [[Vector2(330, 2190), Vector2(696, 2190)], [Vector2(3904, 2040), Vector2(5150, 2040)], [Vector2(2290, -560), Vector2(2290, -80)], [Vector2(2295, 470), Vector2(2295, 846)], [Vector2(3730, 466), Vector2(3730, 846)],
			[Vector2(5020, -960), Vector2(5020, 450)], [Vector2(5020, 450), Vector2(4780, 500)], [Vector2(60, 1600), Vector2(60, 2110)], [Vector2(420, 1600), Vector2(420, 2110)], [Vector2(60, 2110), Vector2(420, 2110)],
			[Vector2(3300, 2388), Vector2(3300, 2700)]]:
		_hold(jobs, e[0], e[1])
	_put(jobs, true)


## Where the road turns round on itself before the terminal: an old plane on a post, as airports have at their gate, in a garden.
func _guard() -> void:
	var jobs: Array = []
	var q := _pave(jobs, _box(318, 2420, 492, 3130), Color(0.93, 0.95, 1.0), 40.0, Color(0.6, 0.74, 0.96, 0.4))
	for k in 5:
		var at := Vector2(405, 2470 + k * 150.0)
		if k != 2:
			Kit.tree(jobs, at, 24.0, rng)
			g.roadside.add(Ink._ob(at, Vector2.RIGHT, 8.0, 8.0), 30.0, INF)
	var c := Vector2(405, 2770)
	for e: Array in [[Vector2(345, 2700), Vector2(345, 2840)], [Vector2(465, 2700), Vector2(465, 2840)]]:
		Kit.stand(jobs, Ink._ob((e[0] + e[1]) * 0.5, Vector2.DOWN, 70.0, 7.0), 18.0, func(pen) -> void: pen.hedge(e[0], e[1], 14.0, 18.0, LEAF))
	g.roadside.add(_box(335, 2690, 475, 2850), 30.0, INF)
	_put(jobs, true)
	_big(Ink._ob(c, Vector2.RIGHT, 34.0, 34.0), 120.0, func(pen) -> void:
		pen.drum(c, 34.0, 0.0, 16.0, WHITE, GREY, -pen.away, 2.0)
		pen.line(c, c + Vector2(10, 0), 16.0, 66.0, 7.0, JET, 0.0)
		pen.level_at(58.0)
		Air.small(pen, c + Vector2(10, 0), -1.1, 150.0, RED)
		pen.level_at(0.0), false)


# ---------------------------------------------------------------- at work

func _hangars() -> void:
	var jobs: Array = []
	_pave(jobs, _box(4440, 500, 5130, 962), Color(0.86, 0.9, 1.0), 24.0)
	_small(jobs, Vector2(4560, 905), 0.25, 100.0, JET)
	_car(jobs, "stairs", Vector2(4760, 900), 0.1, GOLD)
	_put(jobs, true)
	for k in 2:
		var x0 := 4480.0 + k * 320.0
		var x1 := x0 + 290.0
		_big(_box(x0, 540, x1, 830), 130.0, func(pen) -> void:
			pen.box(_box(x0, 540, x1, 830), 0.0, 70.0, Ink.PLAIN, WHITE, GREY, 2.6)
			pen.barrel(_box(x0, 540, x1, 830), 70.0, 44.0, [JET3, WHITE][k], 2.6, 7, WHITE)
			_flat(pen, Vector2(x0 + 20.0, 830.6), Vector2(x1 - 20.0, 830.6), 0.0, 46.0, NAVY)  # it is open: what is in it, then its doors
			for j in 6:
				if j == 0 or j == 5 or (k == 1 and j < 3):
					_flat(pen, Vector2(x0 + 20.0 + j * 41.6, 831.2), Vector2(x0 + 60.0 + j * 41.6, 831.2), 0.0, 46.0, [WHITE, JET3][j % 2])
			for j in 3:
				_flat(pen, Vector2(x0 + 96.0 + j * 40.0, 831.0), Vector2(x0 + 112.0 + j * 40.0, 831.0), 34.0, 40.0, LIT)
			_say(pen, "HANGAR %d" % (k + 1), Vector2((x0 + x1) * 0.5, 831.4), Vector2.RIGHT, 58.5, 17.0, BLUE_PEN))


## The tanks the planes' fuel comes from, in a low wall that would hold it if one leaked.
func _tanks() -> void:
	var jobs: Array = []
	_pave(jobs, _box(-1010, 1540, -360, 2090), Color(0.86, 0.9, 1.0), 30.0)
	for e: Array in [[Vector2(-780, 1566), Vector2.RIGHT, 190.0], [Vector2(-780, 2030), Vector2.RIGHT, 190.0], [Vector2(-975, 1798), Vector2.DOWN, 232.0], [Vector2(-585, 1798), Vector2.DOWN, 232.0]]:
		Kit.stand(jobs, Ink._ob(e[0], e[1], e[2], 5.0), 14.0, func(pen) -> void: pen.small_box(Ink._ob(e[0], e[1], e[2], 5.0), 0.0, 13.0, Ink.PLAIN, WHITE, WHITE, 1.4))
		g.roadside.add(Ink._ob(e[0], e[1], e[2], 5.0), 20.0, INF)
	_put(jobs, true)
	for k in 4:
		var at := Vector2(-880 + (k % 2) * 196, 1680 + (k / 2) * 226)
		_big(Ink._ob(at, Vector2.RIGHT, 62.0, 62.0), 92.0, func(pen) -> void:
			pen.drum(at, 80.0, 0.0, 86.0, WHITE, WHITE, -pen.away, 2.6)
			pen.drum(at, 81.0, 60.0, 72.0, [JET, RED, RED, JET][k], WHITE, -pen.away, 1.4)
			pen.drum(at, 80.0, 72.0, 86.0, WHITE, WHITE, -pen.away, 2.2)
			for j in 10:  # its steps, round the outside
				var a := Vector2.from_angle(0.9 + j * 0.17)
				pen.line(at + a * 81.0, at + Vector2.from_angle(0.9 + (j + 1) * 0.17) * 81.0, 6.0 + j * 8.0, 14.0 + j * 8.0, 2.6, Ink.INK, 0.0)
			for j in 8:
				pen.line(at, at + Vector2.from_angle(j * TAU / 8.0) * 78.0, 86.4, 86.4, 0.8, Ink.INK, 0.0)
			pen.drum(at, 9.0, 86.0, 94.0, GREY, GREY, -pen.away, 1.2))


func _fire_station() -> void:
	_block_of(-1010, 2190, -560, 2400, 66.0, WHITE, GREY, func(pen) -> void:
		for k in 5:
			_flat(pen, Vector2(-996 + k * 70, 2400.6), Vector2(-936 + k * 70, 2400.6), 0.0, 44.0, RED if k != 2 else NAVY)
			for j in 4:
				pen.level(Vector2(-996 + k * 70, 2401), Vector2(-936 + k * 70, 2401), 8.0 + j * 10.0, 0.9)
		_glazed(pen, -634, -572, 2400, 4.0, 44.0, 2)
		_signboard(pen, "FIRE STATION", Vector2(-780, 2401), 130.0, 47.0, 63.0, RED))
	var jobs: Array = []
	_pave(jobs, _box(-1010, 2404, -360, 2640), Color(0.86, 0.9, 1.0), 24.0)
	_car(jobs, "firetruck", Vector2(-890, 2490), 1.35, RED)
	_car(jobs, "firetruck", Vector2(-690, 2500), 1.75, RED)
	_car(jobs, "pickup", Vector2(-560, 2560), 0.2, RED)
	for k in 5:
		person(Vector2(-800 + k * 37, 2560 + (k % 2) * 26))
	_put(jobs, true)


## On the closed runway the fire crew practise: an old hull, two engines, water over it (air_map.gd draws what flies).


func _practice() -> void:
	var jobs: Array = []
	_dug(jobs, DUG[3][0], DUG[3][1], DUG[3][2])  # a bed of gravel, so the runway doesn't burn
	for e: Array in [[Vector2(-30, 30), 62.0, 0.34], [Vector2(30, -20), 74.0, 0.26], [Vector2(78, 24), 46.0, 0.3], [Vector2(-34, 34), 34.0, 0.4]]:  # what the fires have left there
		var burnt := PackedVector2Array()
		for k in 22:
			burnt.append(FIRE + e[0] + Vector2.from_angle(k * TAU / 22.0) * float(e[1]) * rng.randf_range(0.78, 1.08))
		jobs.append(["fill", burnt, Color(0.13, 0.15, 0.27, e[2])])
	for k in 34:  # what came off it when it broke: bits of skin, seats, cases
		var a := rng.randf() * TAU
		var q := FIRE + Vector2(36, 2) + Vector2.from_angle(a) * Vector2(88, 84) * sqrt(rng.randf_range(0.05, 1.0))
		var bit := PackedVector2Array()
		for j in 4:
			bit.append(q + Vector2.from_angle(a + j * TAU / 4.0 + rng.randf_range(-0.4, 0.4)) * rng.randf_range(2.0, 8.0))
		jobs.append(["fill", bit, [WHITE, GREY, WHITE, Color(0.3, 0.32, 0.42), NAVY, RED][k % 6]])
		jobs.append(["poly_c", bit + PackedVector2Array([bit[0]]), 1.3, Color(BLUE_PEN, 0.9)])
	for k in 8:
		for x: float in [3566.0, 3894.0]:
			_barrier_along(jobs, Vector2(x, 72 + k * 52.0), Vector2.DOWN)
	for x: float in [3566.0, 3894.0]:
		g.roadside.add(Ink._ob(Vector2(x, 250), Vector2.DOWN, 206.0, 5.0), 20.0, INF)
	_car(jobs, "firetruck", FIRE + Vector2(-100, 156), -0.8, RED)
	_car(jobs, "firetruck", FIRE + Vector2(112, -144), 2.0, RED)
	# a hose along the ground, to the two who hold it
	var hose := PackedVector2Array()
	for k in 25:
		var f := k / 24.0
		hose.append((FIRE + Vector2(-66, 178)).lerp(FIRE + Vector2(56, 124), f) + Vector2(0, sin(f * TAU) * 13.0))
	jobs.append(["poly_c", hose, 3.4, GOLD])
	for q: Vector2 in [Vector2(56, 128), Vector2(72, 136), Vector2(-134, 92), Vector2(-120, -66), Vector2(-104, -80), Vector2(122, 66)]:
		person(FIRE + q)
	_cones_at(jobs, [FIRE + Vector2(-146, -110), FIRE + Vector2(-146, -40), FIRE + Vector2(148, 120), FIRE + Vector2(96, 152)])
	_put(jobs, true)
	var gap := FIRE + Vector2(40, -4)  # where it broke in two
	_put([["fill", Ink._ob(gap + Vector2(-66, -12) + Ink.SUN * 8.0, Vector2.from_angle(PI), 76.0, 13.0), Color(0.12, 0.2, 0.5, 0.26)], ["fill", Ink._ob(gap + Vector2(58, 20) + Ink.SUN * 8.0, Vector2.from_angle(PI + 0.46), 46.0, 10.0), Color(0.12, 0.2, 0.5, 0.26)]])
	_big(Ink._ob(FIRE, Vector2.from_angle(PI + 0.1), 118.0, 14.0), 60.0, func(pen) -> void: Air.wreck(pen, gap, PI + 0.1, 264.0, Color(0.8, 0.36, 0.32), rng), false)
	for e: Array in [[Vector2(-55, 2), -0.08, 82.0], [Vector2(95, 20), 0.46, 50.0]]:  # (its front, and its tail)
		g.roadside.add(Ink._ob(FIRE + e[0], Vector2.from_angle(e[1]), e[2], 12.0), 60.0, INF)
	moving.append(["hose", FIRE + Vector2(-72, 128), 46.0, gap + Vector2(-48, 28)])
	moving.append(["hose", FIRE + Vector2(100, -116), 46.0, gap + Vector2(14, -36)])
	moving.append(["hose", FIRE + Vector2(56, 126), 12.0, gap + Vector2(36, 2)])
	moving.append(["flame", gap + Ink.away * 34.0 + Vector2(-4, 0), 4.0, 1.0])
	moving.append(["flame", gap + Vector2(-54, 34), 6.0, 0.6])
	moving.append(["flame", gap + Vector2(46, -8), 8.0, 0.5])
	moving.append(["smoke", gap + Ink.away * 34.0 + Vector2(-4, 0), 44.0])


## The radar that sees the planes come, in the middle of the bend before the old planes.
func _radar() -> void:
	var c := Vector2(5350, 150)
	var jobs: Array = []
	_pave(jobs, _box(5180, 0, 5530, 300), Color(0.86, 0.9, 1.0), 40.0)
	for e: Array in [[Vector2(5200, 40), Vector2(5200, 262)], [Vector2(5500, 40), Vector2(5500, 262)], [Vector2(5200, 262), Vector2(5500, 262)], [Vector2(5200, 40), Vector2(5500, 40)]]:
		_hold(jobs, e[0], e[1])
	_car(jobs, "van", Vector2(5440, 200), 1.5, WHITE)
	_put(jobs, true)
	_block_of(5222, 70, 5290, 200, 40.0, WHITE, GREY, func(pen) -> void: _flat(pen, Vector2(5240, 200.6), Vector2(5262, 200.6), 0.0, 26.0, NAVY))
	_big(Ink._ob(c, Vector2.RIGHT, 24.0, 24.0), 150.0, func(pen) -> void:
		for k in 5:  # a mast of red and white frames
			var h := k * 26.0
			var w := 24.0 - k * 2.6
			var tint: Color = RED if k % 2 == 0 else WHITE
			for j in 4:
				var a := c + Vector2.from_angle(j * TAU / 4.0 + 0.785) * w * 1.3
				var b := c + Vector2.from_angle((j + 1) * TAU / 4.0 + 0.785) * w * 1.3
				pen.line(a, a, h, h, 1.0, tint)
				pen.upright(a, h, h + 26.0, 3.4, pen.across, Ink.NO_SIDE, tint)
				pen.line(a, b, h, h + 26.0, 1.4, Ink.INK, 0.0)
				pen.line(a, b, h + 26.0, h + 26.0, 1.4, Ink.INK, 0.0)
		pen.drum(c, 22.0, 130.0, 136.0, GREY, GREY, -pen.away, 1.6))
	_spin_up(c, 136.0, 24.0, 1.5, func(pen, h: float) -> void:
		for k in 8:
			Air.sheet(pen, PackedVector2Array([Vector2(-60 + k * 15.0, absf(k - 3.5) * 2.0), Vector2(-45 + k * 15.0, absf(k - 2.5) * 2.0), Vector2(-45 + k * 15.0, absf(k - 2.5) * 2.0 - 7.0), Vector2(-60 + k * 15.0, absf(k - 3.5) * 2.0 - 7.0)]),
				[h + 4.0, h + 4.0, h + 30.0, h + 30.0], RED if k % 2 == 0 else WHITE, 1.4, 0.1), 30.0)


## The lights that lead a plane in: rows of lamps before the runway, with one broad row, and the four beside it that say too high or
## too low (two red, two white: just right). At its other end the red frames whose beam it follows.
func _approach() -> void:
	var jobs: Array = []
	for k in 13:
		var x := 4690.0 + k * 92.0
		for j in (9 if k == 4 else 3):
			var p := Vector2(x, NORTH + (j - (4 if k == 4 else 1)) * 17.0)
			if off_lap(p) < ROAD + 12.0:
				continue
			Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 3.0, 3.0), 16.0, func(pen) -> void:
				pen.upright(p, 0.0, 11.0, 1.2, pen.across)
				pen.drum(p, 3.6, 11.0, 16.0, GOLD, WHITE, -pen.away, 0.9))
			(jobs[-1] as Array).append("loose")
	for k in 4:
		for at: Vector2 in [Vector2(3700, NORTH + 206 + k * 24.0), Vector2(720, SOUTH - 246 - k * 24.0)]:
			Kit.stand(jobs, Ink._ob(at, Vector2.DOWN, 8.0, 7.0), 14.0, func(pen) -> void: pen.small_box(Ink._ob(at, Vector2.DOWN, 8.0, 7.0), 3.0, 13.0, Ink.PLAIN, WHITE if k < 2 else RED, WHITE if k < 2 else RED, 1.2))
			(jobs[-1] as Array).append("loose")
	for x: float in [-1010.0, -590.0]:
		var y0: float = NORTH if x < -900.0 else SOUTH
		for k in 13:
			var p := Vector2(x, y0 + (k - 6) * 24.0)
			Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 8.0, 4.0), 36.0, func(pen) -> void:
				pen.upright(p, 0.0, 34.0, 1.8, pen.across, Ink.NO_SIDE, RED_PEN)
				pen.line(p - Vector2(14, 0), p + Vector2(14, 0), 32.0, 32.0, 1.6, RED_PEN, 0.0)
				pen.line(p - Vector2(0, 12), p + Vector2(0, 12), 24.0, 24.0, 1.6, RED_PEN, 0.0))
			(jobs[-1] as Array).append("loose")
	var y := -455.0  # the taxiway to the runway in use, and where one waits on it
	_put(jobs, true)
	for e: Array in [[Vector2(-840, y), Vector2(4240, y)], [Vector2(4240, y), Vector2(4240, -630)], [Vector2(-840, y), Vector2(-840, -630)]]:
		_stroke(e[0], e[1], 3.4, MARKER)
	for s: float in [-1.0, 1.0]:
		_stroke(Vector2(-780, y + s * 58.0), Vector2(4180, y + s * 58.0), 2.0, MARKER)
		_stroke(Vector2(-780, y + s * 63.0), Vector2(4180, y + s * 63.0), 2.0, MARKER)
	_paint_out()


# ---------------------------------------------------------------- small planes, old planes, and who looks at them

func _small(jobs: Array, at: Vector2, ang: float, l: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	jobs.append(["fill", Ink._ob(at + Ink.SUN * 12.0, u, l * 0.46, l * 0.06), Color(BLUE_PEN, 0.2)])
	jobs.append(["fill", Ink._ob(at + Ink.SUN * 12.0 + u * l * 0.09, u, l * 0.09, l * 0.64), Color(BLUE_PEN, 0.2)])
	Kit.stand(jobs, Ink._ob(at, u, l * 0.48, l * 0.12), l * 0.4, func(pen) -> void: Air.small(pen, at, ang, l, tint))


func _private(jobs: Array, at: Vector2, ang: float, l: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	jobs.append(["fill", Ink._ob(at + Ink.SUN * 10.0, u, l * 0.47, l * 0.05), Color(BLUE_PEN, 0.2)])
	for e: float in [-1.0, 1.0]:
		jobs.append(["fill", PackedVector2Array([at + Ink.SUN * 10.0 + u * l * 0.1, at + Ink.SUN * 10.0 - u * l * 0.1 + u.orthogonal() * e * l * 0.44, at + Ink.SUN * 10.0 - u * l * 0.155 + u.orthogonal() * e * l * 0.45, at + Ink.SUN * 10.0 - u * l * 0.12]), Color(BLUE_PEN, 0.2)])
	Kit.stand(jobs, Ink._ob(at, u, l * 0.48, l * 0.1), l * 0.25, func(pen) -> void: Air.jet(pen, at, ang, l, tint))


func _small_ones() -> void:
	var jobs: Array = []
	_pave(jobs, _box(4700, 1158, 5360, 1602), Color(0.86, 0.9, 1.0), 40.0)
	for k in 3:
		_small(jobs, Vector2(4786 + k * 140.0, 1262), 1.57 + 0.12 * (k - 1), 94.0, [RED, JET, GOLD][k])
		person(Vector2(4850 + k * 130.0, 1376))
	for k in 2:  # and two private jets
		_private(jobs, Vector2(4812 + k * 206.0, 1494), -1.57 + 0.08 * (1 - 2 * k), 176.0, [JET, RED][k])
	_cones_at(jobs, [Vector2(4716, 1376), Vector2(5130, 1376)])
	_put(jobs, true)
	_block_of(5196, 1200, 5330, 1560, 48.0, WHITE, JET3, func(pen) -> void:
		_signboard(pen, "SKY CLUB", Vector2(5263, 1561), 60.0, 32.0, 46.0, RED)
		_glazed(pen, 5206, 5320, 1560, 3.0, 28.0, 2)
		for k in 8:
			_flat(pen, Vector2(5195.4, 1212 + k * 43), Vector2(5195.4, 1244 + k * 43), 12.0, 34.0, GLASSY if k % 3 else LIT, PI))


func _museum() -> void:
	var jobs: Array = []
	for e: Array in [[Vector2(5620, 1360), 2.6, 150.0, GOLD], ]:
		_small(jobs, e[0], e[1], e[2], e[3])
	var old := Vector2(5790, 1180)  # the oldest one, with two wings
	jobs.append(["fill", Ink._ob(old + Ink.SUN * 14.0, Vector2.from_angle(2.2), 60.0, 8.0), Color(BLUE_PEN, 0.2)])
	jobs.append(["fill", Ink._ob(old + Ink.SUN * 20.0 + Vector2.from_angle(2.2) * 20.0, Vector2.from_angle(2.2), 11.0, 78.0), Color(BLUE_PEN, 0.2)])
	Kit.stand(jobs, Ink._ob(old, Vector2.from_angle(2.2), 60.0, 12.0), 44.0, func(pen) -> void: Air.biplane(pen, old, 2.2, 130.0, RED))
	for k in 9:
		person(Vector2(5480 + k * 34.0, 1180 + (k % 3) * 22.0))
	_low(jobs, Vector2(5450, 780), Vector2.UP, [["MUSEUM", JET, WHITE]])
	for k in 5:
		Kit.bench(jobs, Vector2(5470 + k * 70, 1270), 1.57, rng)
	jobs.append(["fill", Transform2D(0.0, Ink.SUN * 22.0) * Air.flat(Vector2(5660, 950), 2.75, 340.0), Color(BLUE_PEN, 0.22)])
	_put(jobs, true)
	_big(Ink._ob(Vector2(5660, 950), Vector2.from_angle(2.75), 160.0, 16.0), 70.0, func(pen) -> void: Air.plane(pen, Vector2(5660, 950), 2.75, 340.0, {"tail": GOLD}))


## Outside the fence: a bank of grass where people come to watch, with their cars and something to eat.
func _watchers() -> void:
	var jobs: Array = []
	_hold(jobs, Vector2(5400, 1640), Vector2(5400, 2600))
	_pave(jobs, _box(5600, 1660, 5960, 2640), Color(0.86, 0.9, 1.0), 30.0)
	for k in 16:
		person(Vector2(5440 + (k % 3) * 24.0, 1700 + k * 54.0))
	_bays(jobs, Vector2(5690, 1700), Vector2.DOWN, Vector2.RIGHT, 18, {"some": 0.75})
	_put(jobs, true)
	_big(_box(5500, 2130, 5560, 2230), 60.0, func(pen) -> void: _truck(pen, Vector2(5530, 2180), RED, "ICE"))


# ---------------------------------------------------------------- before the terminal

func _front() -> void:
	var jobs: Array = []
	_pave(jobs, _box(700, 2384, 3960, 2600), Color(0.9, 0.93, 1.0), 20.0)
	for k in 34:
		var x := 730.0 + k * 94.0
		jobs.append(["poly_c", PackedVector2Array([Vector2(x, 2390), Vector2(x, 2596)]), 0.8, Color(BLUE_PEN, 0.2)])
		if k % 4 == 1 and x < 3900.0:
			_planter(jobs, Vector2(x, 2440))
		elif k % 4 == 3:
			_luggage_pile(jobs, Vector2(x, 2500))
	for k in 46:
		person(Vector2(rng.randf_range(760, 3250), rng.randf_range(2420, 2560)))
	for k in 5:
		_flagpole(jobs, Vector2(2150 + k * 46.0, 2560), 130.0, [JET, RED, GOLD, JET3, RED][k])
	for k in 7:
		_tall_lamp(jobs, Vector2(800 + k * 280.0, 2584))
	_put(jobs, true)
	var ring := PackedVector2Array([Vector2(2560, 2950), Vector2(2560, 2800), Vector2(2470, 2657), Vector2(1700, 2657), Vector2(900, 2657), Vector2(810, 2780), Vector2(810, 2870), Vector2(900, 2950), Vector2(1700, 2950)])
	for k in 4:
		loops.append([["taxi", "bus", "taxi", "minivan"][k], [GOLD, RED, GOLD, JET][k], ring, 112.0, k * 0.25])
	var carts := PackedVector2Array([Vector2(700, 960), Vector2(700, 1790), Vector2(760, 1845), Vector2(820, 1790), Vector2(820, 960), Vector2(760, 905)])
	for k in 8:  # two luggage trains, a tug and three carts each
		loops.append(["tug" if k % 4 == 0 else "cart", RED if k < 4 else JET, carts, 62.0, (k / 4) * 0.5])
	loops.append(["tanker", JET, PackedVector2Array([Vector2(-520, 1640), Vector2(-520, 1990), Vector2(-470, 2050), Vector2(-420, 1990), Vector2(-420, 1640), Vector2(-470, 1580)]), 34.0, 0.0])
	loops.append(["follow", GOLD, PackedVector2Array([Vector2(3000, 905), Vector2(3720, 905), Vector2(4300, 905), Vector2(4335, 932), Vector2(4300, 960), Vector2(3720, 960), Vector2(3000, 960), Vector2(2965, 932)]), 88.0, 0.0])
	loops.append(["minivan", WHITE, PackedVector2Array([Vector2(4060, 2890), Vector2(4960, 2890), Vector2(5040, 2960), Vector2(5040, 3380), Vector2(4960, 3450), Vector2(4060, 3450), Vector2(3980, 3380), Vector2(3980, 2960)]), 92.0, 0.0])
	loops.append(["forklift", GOLD, PackedVector2Array([Vector2(-80, 1080), Vector2(200, 1080), Vector2(240, 1120), Vector2(200, 1160), Vector2(-80, 1160), Vector2(-120, 1120)]), 46.0, 0.3])


## Suitcases somebody has put down.
func _luggage_pile(jobs: Array, at: Vector2) -> void:
	for k in 3:
		var p := at + Vector2(k * 13.0 - 13.0, (k % 2) * 9.0)
		Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 5.0, 3.0), 14.0, func(pen) -> void:
			pen.small_box(Ink._ob(p, Vector2.RIGHT, 5.0, 3.0), 0.0, 11.0 + k * 2.0, Ink.PLAIN, [RED, JET, GOLD][k], [RED, JET, GOLD][k], 1.1)
			pen.line(p - Vector2(2.5, 0), p + Vector2(2.5, 0), 16.0 + k * 2.0, 16.0 + k * 2.0, 1.0, Ink.INK, 0.0))
		(jobs[-1] as Array).append("loose")


func _parking() -> void:
	var jobs: Array = []
	_pave(jobs, _box(760, 2880, 2640, 3520), Color(0.86, 0.9, 1.0), 40.0)
	for k in 3:
		_bays(jobs, Vector2(850, 3110 + k * 190.0), Vector2.RIGHT, Vector2.UP, 36, {"some": 0.72})
		if k < 2:
			_bays(jobs, Vector2(850, 3110 + k * 190.0), Vector2.RIGHT, Vector2.DOWN, 36, {"some": 0.66})
		_tall_lamp(jobs, Vector2(1250, 3110 + k * 190.0))
		_tall_lamp(jobs, Vector2(2080, 3110 + k * 190.0))
	_put(jobs, true)


func _rentals() -> void:
	var jobs: Array = []
	_pave(jobs, _box(4130, 2070, 5140, 2600), Color(0.86, 0.9, 1.0), 40.0)
	_bays(jobs, Vector2(4190, 2240), Vector2.RIGHT, Vector2.UP, 19, {"some": 0.9})
	_bays(jobs, Vector2(4190, 2240), Vector2.RIGHT, Vector2.DOWN, 19, {"some": 0.85})
	_bays(jobs, Vector2(4190, 2540), Vector2.RIGHT, Vector2.UP, 13, {"some": 0.8})
	for k in 6:
		_flagpole(jobs, Vector2(4190 + k * 110.0, 2580), 84.0, [RED, GOLD][k % 2], 28.0)
	_put(jobs, true)
	_block_of(4850, 2420, 5070, 2540, 46.0, WHITE, GOLD, func(pen) -> void:
		_glazed(pen, 4862, 5058, 2540, 3.0, 28.0, 3)
		_signboard(pen, "RENT A CAR", Vector2(4960, 2541), 96.0, 30.0, 45.0, RED))


## The trains into the city stop under a round roof, right in the bend; the taxis wait behind it.
func _train_hall() -> void:
	var jobs: Array = []
	_pave(jobs, _box(2985, 2640, 3655, 3195), Color(0.9, 0.93, 1.0), 40.0)
	for k in 6:
		_car(jobs, "taxi", Vector2(3110 + k * 88.0, 3120), PI, GOLD)
	for k in 12:
		person(Vector2(rng.randf_range(3060, 3600), rng.randf_range(3030, 3085)))
	for k in 4:
		_planter(jobs, Vector2(3090 + k * 150.0, 2672))
	_put(jobs, true)
	_big(_box(3040, 2720, 3600, 2980), 130.0, func(pen) -> void:
		pen.box(_box(3040, 2720, 3600, 2980), 0.0, 52.0, Ink.PLAIN, WHITE, GREY, 2.6)
		pen.barrel(_box(3040, 2720, 3600, 2980), 52.0, 60.0, GLASSY, 2.4, 11, WHITE)
		_glazed(pen, 3050, 3590, 2980, 3.0, 34.0, 4)
		_signboard(pen, "TRAINS", Vector2(3320, 2981), 90.0, 36.0, 51.0, JET))


func _hotel_s() -> void:
	var jobs: Array = []
	_pave(jobs, _box(3900, 2830, 5110, 3510), Color(0.88, 0.92, 1.0), 40.0)
	var pool := Kit2._round_rect(Vector2(4500, 3300), Vector2.RIGHT, Vector2.DOWN, 160.0, 54.0, 46.0)
	jobs.append(["fill", pool, Color(0.97, 0.985, 1.0, 1.0)])
	jobs.append(["fill", pool, Color(0.36, 0.56, 0.95, 0.65)])
	jobs.append(["poly_c", closed_(pool), 2.2, Color(BLUE_PEN, 0.9)])
	for k in 6:
		for y: float in [3275.0, 3325.0]:
			jobs.append(["poly_c", PackedVector2Array([Vector2(4375 + k * 44, y), Vector2(4390 + k * 44, y + 5), Vector2(4405 + k * 44, y)]), 1.4, Color(1, 1, 1, 0.9)])
	for k in 8:
		_table(jobs, Vector2(4330 + k * 48, 3384), [RED, WHITE, GOLD][k % 3])
		person(Vector2(4340 + k * 45, 3222 + (k % 2) * 10))
		Kit.tree(jobs, Vector2(4110 + k * 112, 3412), 22.0, rng)
	_bays(jobs, Vector2(4880, 3040), Vector2.DOWN, Vector2.RIGHT, 7, {"some": 0.6})
	_put(jobs, true)
	_big(_box(4230, 2990, 4780, 3140), 190.0, func(pen) -> void:
		pen.box(_box(4230, 2990, 4780, 3140), 0.0, 190.0, Ink.PLAIN, WHITE, GREY, 3.0)
		for y in 7:
			var h := 34.0 + y * 21.0
			for k in 13:
				var x := 4242.0 + k * 41.0
				_flat(pen, Vector2(x, 3140.6), Vector2(x + 30, 3140.6), h + 2.0, h + 16.0, LIT if (k * 5 + y * 3) % 7 == 0 else GLASSY)
				_flat(pen, Vector2(x - 2, 3141), Vector2(x + 32, 3141), h - 3.0, h + 3.0, [JET3, WHITE][y % 2])
			for k in 3:
				_flat(pen, Vector2(4229.4, 3004 + k * 44), Vector2(4229.4, 3032 + k * 44), h + 2.0, h + 16.0, GLASSY, PI)
		_felt(pen, 4230, 2990, 4780, 3140, 190.0, GREY)
		_rim(pen, 4230, 2990, 4780, 3140, 190.0, COPE)
		_roof_things(pen, 4270, 3020, 4600, 3040, 190.0, 4)
		_hut(pen, Vector2(4690, 3066), 46.0, 28.0, 190.0)
		_glazed(pen, 4420, 4590, 3140, 2.0, 27.0, 2)
		_signboard(pen, "HOTEL", Vector2(4505, 3142), 70.0, 28.0, 46.0, RED))


## The flying school: a little house, its planes, and a helicopter on its pad (a white H in a ring, its foot to the way in).
func _school() -> void:
	var jobs: Array = []
	_pave(jobs, _box(-1010, 2700, 100, 3500), Color(0.86, 0.9, 1.0), 50.0)
	for k in 3:
		_small(jobs, Vector2(-900 + k * 170.0, 3190), -1.45, 118.0, [GOLD, RED, JET3][k])
	for k in 6:
		person(Vector2(-900 + k * 70, 3030 + (k % 2) * 18))
	var pad := Vector2(-180, 3180)
	jobs.append(["disc", pad, 112.0, Color(0.5, 0.63, 0.93, 1.0)])
	jobs.append(["ring", pad, 100.0, 7.0, CHALK])
	for e: Array in [[Vector2(-28, -42), Vector2(-28, 42)], [Vector2(28, -42), Vector2(28, 42)], [Vector2(-28, 0), Vector2(28, 0)]]:
		jobs.append(["poly_c", PackedVector2Array([pad + e[0], pad + e[1]]), 13.0, CHALK])
	jobs.append(["fill", Ink._ob(pad + Ink.SUN * 18.0, Vector2.from_angle(-0.9), 70.0, 12.0), Color(BLUE_PEN, 0.2)])
	_put(jobs, true)
	_block_of(-960, 2760, -560, 2920, 50.0, WHITE, RED, func(pen) -> void:
		_glazed(pen, -944, -700, 2920, 4.0, 32.0, 3)
		_flat(pen, Vector2(-680, 2920.7), Vector2(-640, 2920.7), 0.0, 32.0, NAVY)
		_signboard(pen, "FLYING SCHOOL", Vector2(-760, 2921), 150.0, 34.0, 49.0, JET))
	_big(Ink._ob(pad, Vector2.from_angle(-0.9), 56.0, 14.0), 46.0, func(pen) -> void: Air.copter(pen, pad, -0.9, 130.0, RED))
	_spin_up(pad + Vector2.from_angle(-0.9) * 10.4, 49.0, 20.0, 0.0, func(pen, h: float) -> void:
		for k in 4:
			var a := Vector2.from_angle(k * PI * 0.5)
			Air.sheet(pen, PackedVector2Array([a * 4.0 + a.orthogonal() * 3.0, a * 74.0 + a.orthogonal() * 3.0, a * 74.0 - a.orthogonal() * 3.0, a * 4.0 - a.orthogonal() * 3.0]), [h, h + 1.0, h + 1.0, h], BLUE_PEN, 1.0, 0.0), 30.0)


## Where the meals for the planes are cooked, its lorries waiting behind the bend.
func _kitchen() -> void:
	var jobs: Array = []
	_pave(jobs, _box(2790, 3420, 3830, 3800), Color(0.86, 0.9, 1.0), 40.0)
	for k in 5:
		_car(jobs, "lorry", Vector2(2960 + k * 120.0, 3740), -1.57, WHITE)
	_bays(jobs, Vector2(3600, 3470), Vector2.DOWN, Vector2.RIGHT, 8, {"some": 0.7})
	for k in 5:
		person(Vector2(2920 + k * 118.0, 3660 + (k % 2) * 16))
	_tall_lamp(jobs, Vector2(3560, 3700))
	_put(jobs, true)
	_block_of(2850, 3470, 3480, 3610, 70.0, WHITE, GREY, func(pen) -> void:
		for k in 8:
			_flat(pen, Vector2(2866 + k * 76, 3610.6), Vector2(2916 + k * 76, 3610.6), 6.0, 38.0, [JET3, WHITE][k % 2])
			for j in 4:
				pen.level(Vector2(2866 + k * 76, 3611), Vector2(2916 + k * 76, 3611), 10.0 + j * 8.0, 0.8)
		_signboard(pen, "SKY KITCHEN", Vector2(3165, 3611), 130.0, 45.0, 63.0, RED))


## Under the way in, only fields: nothing tall may stand there. And what fills the hotel's and the school's yards.
func _fields() -> void:
	var jobs: Array = []
	for f: Rect2 in [Rect2(5470, -1250, 480, 400), Rect2(5470, -760, 480, 420), Rect2(-1000, 120, 420, 560)]:
		jobs.append(["fill", _box(f.position.x, f.position.y, f.end.x, f.end.y), Color(0.7, 0.8, 0.98, 0.45)])
		for k in int(f.size.y / 22.0):
			var y := f.position.y + 11.0 + k * 22.0
			jobs.append(["poly_c", _even(PackedVector2Array([Vector2(f.position.x + rng.randf_range(4, 18), y), Vector2(f.end.x - rng.randf_range(4, 18), y + 3.0)]), 60.0), 1.3, Color(BLUE_PEN, 0.36)])
		for k in 6:
			var at := f.position + Vector2(70 + (k % 3) * 150.0 + (k / 3) * 46.0, 90 + (k / 3) * 190.0)
			Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 14.0, 14.0), 24.0, func(pen) -> void:
				pen.drum(at, 15.0, 0.0, 22.0, MARKER, WHITE, -pen.away, 1.6)
				pen.drum(at, 7.0, 22.0, 22.4, WHITE, WHITE, -pen.away, 0.9))
			(jobs[-1] as Array).append("loose")
	_bays(jobs, Vector2(4170, 3000), Vector2.DOWN, Vector2.LEFT, 8, {"some": 0.7})
	for k in 4:
		_planter(jobs, Vector2(4270 + k * 150.0, 2950))
	for k in 2:
		_small(jobs, Vector2(-420 + k * 190.0, 2850), 1.3, 112.0, [JET, RED][k])
	for k in 5:
		Kit.tree(jobs, Vector2(-980 + k * 34.0, 3440 + (k % 2) * 20.0), 22.0, rng)
	_put(jobs, true)


## Outside: woods, far enough from where planes fly; a pond; here and there a bush in the grass.
func _woods() -> void:
	var jobs: Array = []
	_water(jobs, Vector2(1150, -1560), Vector2(230, 120), 5)
	for k in 5:
		moving.append(["duck", Vector2(1060 + k * 46, -1560 + (k % 2) * 36), 0.0])
	for k in 620:
		var p := Vector2(rng.randf_range(-1600, 6600), rng.randf_range(-2300, 4300))
		var out := p.y < -1330.0 or p.y > 3860.0 or (p.y > 3560.0 and (p.x < 2760.0 or p.x > 3860.0)) or p.x < -1100.0 or p.x > 6020.0
		if not out or off_lap(p) < 190.0 or ((p - Vector2(1150, -1560)) / Vector2(270, 160)).length() < 1.0:
			continue
		Kit.tree(jobs, p, rng.randf_range(22.0, 34.0), rng)
	for k in 150:
		var p := Vector2(rng.randf_range(-1000, 5900), rng.randf_range(-600, 820))
		if off_lap(p) > ROAD + 50.0 and not _on_hard(p) and absf(p.y - NORTH) > 250.0:
			Kit.prop(jobs, p, rng.randf_range(18.0, 30.0), Ink.THINGS, [Ink.TUFT, Ink.TUFT, Ink.SHRUB, Ink.BUSH][k % 4], Color(0.55, 0.68, 0.9))
	_put(jobs, true)
