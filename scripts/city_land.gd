extends RefCounted
## The city, laid out once and always the same: a winding lap, side streets that run into it, and the blocks they leave
## between them (_plan). Whatever stands is placed inside its block, facing the street along the block's own edge, and only
## where it fits (_free): so nothing can ever stand on a road, however the roads bend.
## It is drawn by the endless road's own hands: street.gd lays its kerbs, dashes, drains and lamps and paints its ground
## (_finish), drift.gd _chunk strokes the road's edges, the kits and towers.gd build what stands. Each street is handed to
## them as if it were the road (_as_road).

const Kit = preload("res://scripts/street_kit.gd")
const Kit2 = preload("res://scripts/street_kit2.gd")
const Kit3 = preload("res://scripts/street_kit3.gd")
const Kit4 = preload("res://scripts/street_kit4.gd")
const Ink = preload("res://scripts/ink.gd")
const Arena = preload("res://scripts/arena.gd")
const ROAD := 90.0  # half the lap's road
const SIDE := 74.0  # half a side street
const LANE := 52.0  # half a lane in the old town
const LAND := [-170.0, 800.0, 6150.0, 5160.0]  # the city's ground: left, top, right, bottom
const BANK := [60.0, 700.0]  # the river lies between these
const START := Vector2(4700, 3700)
const BRIDGES := [2350.0, 3450.0]
const STEP := 8.0  # (as the road's: drift.gd)
const PAPER := Color(0.978, 0.973, 0.957)
const PEN := Color(0.15, 0.15, 0.19)
## The lap: from corner to corner, each with its radius. It sets off up the screen, as every run does. The corners are the
## endless run's kind (drift.gd _block): most turn 90 to 150 degrees on a radius of 175 to 225, hairpins all the way round, with short links between, so
## each has to be drifted; a gentler one could be taken flat by cutting across it.
const LAP := [[4700, 3150, 215], [3900, 3500, 205], [3830, 2500, 195], [3080, 2940, 215], [2930, 1870, 210], [4010, 2000, 175], [3120, 1480, 200], [3450, 1060, 340],
	[3450, -500, 225], [2900, -270, 340], [2350, -500, 225], [2350, 1250, 215], [1560, 990, 210], [1490, 1680, 205], [780, 1300, 205], [640, 2100, 180], [50, 1580, 175], [80, 2730, 215], [1080, 2370, 215],
	[1180, 3090, 215], [300, 3230, 215], [370, 4000, 225], [1410, 3700, 210], [1470, 4820, 195], [1880, 4820, 195], [1960, 3420, 205], [3020, 3700, 210], [2960, 4860, 187], [3345, 4860, 187], [3400, 4090, 187], [3785, 4090, 187],
	[3850, 4900, 200], [4700, 4680, 215]]
## The side streets: half their width, then what they run through. They end on another road, or at the edge of the city.
const STREETS := [
	[SIDE, Vector2(4650, 3230), Vector2(5200, 3060), Vector2(6400, 3030)],
	[SIDE, Vector2(4700, 4100), Vector2(5300, 4090), Vector2(6400, 4110)],
	[SIDE, Vector2(3540, 1940), Vector2(4100, 2000), Vector2(4650, 2030), Vector2(5430, 1960), Vector2(6400, 1980)],
	[SIDE, Vector2(4720, 400), Vector2(4730, 1250), Vector2(4640, 2020), Vector2(4500, 2600), Vector2(4560, 3220)],
	[LANE, Vector2(3440, 1090), Vector2(4100, 1300), Vector2(4730, 1290)],
	[SIDE, Vector2(5450, 400), Vector2(5390, 1350), Vector2(5430, 1960), Vector2(5380, 3060)],
	[SIDE, Vector2(2340, 1080), Vector2(2780, 1160), Vector2(3180, 1460)],
	[SIDE, Vector2(2780, 1160), Vector2(2560, 1900), Vector2(2460, 2650), Vector2(2220, 3480)],
	[LANE, Vector2(1520, 1600), Vector2(2000, 1890), Vector2(2560, 1960), Vector2(2960, 1980)],
	[SIDE, Vector2(1080, 2430), Vector2(1700, 2620), Vector2(2460, 2600), Vector2(3030, 2480)],
	[SIDE, Vector2(1160, 2990), Vector2(1700, 3130), Vector2(2220, 3480)],
	[LANE, Vector2(1700, 3130), Vector2(1560, 3450), Vector2(1380, 3740)],
	[SIDE, Vector2(1480, 1620), Vector2(1640, 2100), Vector2(1700, 2620), Vector2(1700, 3130)],
	[LANE, Vector2(540, 1850), Vector2(760, 1960), Vector2(1100, 2000), Vector2(1620, 2060)],
	[SIDE, Vector2(2440, 3560), Vector2(2390, 4300), Vector2(2420, 5500)],
	[LANE, Vector2(1920, 4300), Vector2(2390, 4340), Vector2(2970, 4240)],
	[LANE, Vector2(3900, 4840), Vector2(3930, 5500)],
	[SIDE, Vector2(420, 3930), Vector2(520, 4460), Vector2(480, 5500)],
	[LANE, Vector2(-400, 4560), Vector2(500, 4480), Vector2(1490, 4540)],
	[SIDE, Vector2(1130, 400), Vector2(1150, 950), Vector2(1120, 1490)],
	[LANE, Vector2(3850, 2960), Vector2(4200, 2960), Vector2(4530, 2780)],
	[SIDE, Vector2(4700, 4080), Vector2(4250, 3900), Vector2(3800, 4090)],
	[LANE, Vector2(3000, 3740), Vector2(3480, 3790), Vector2(4250, 3900)],
	[LANE, Vector2(-400, 2180), Vector2(70, 2180)],
	[LANE, Vector2(-400, 3620), Vector2(340, 3600)],
	[LANE, Vector2(2600, 3590), Vector2(2680, 3060), Vector2(2440, 2680)],
]
## What belongs where: the block this point is in is of this kind; any other is what its nearest point says.
const PLACES := [["dock", 450, 1050], ["dock", 1900, 900], ["dock", 700, 1000], ["old", 1100, 1780], ["old", 350, 2300], ["old", 800, 2780], ["old", 1320, 2250], ["old", -60, 1900], ["old", -60, 3000], ["market", 2100, 1600], ["market", 2000, 2250], ["square", 3000, 3250],
	["down", 2900, 1000], ["down", 2850, 1550], ["down", 4050, 1080], ["down", 4150, 1650], ["down", 4250, 2400], ["down", 3400, 2350], ["down", 4250, 3250], ["homes", 5100, 1300], ["homes", 5800, 1300], ["flats", 4980, 2500], ["lot", 5800, 2500],
	["stadium", 5450, 3570], ["station", 5400, 4600], ["flats", 2150, 2850], ["flats", 1400, 3250], ["flats", 800, 3500], ["flats", 1900, 3900], ["flats", 3600, 3950], ["park", 3150, 4400], ["park", 3590, 4600], ["park", 1680, 4300], ["flats", 4350, 4400], ["homes", 950, 4200], ["homes", 1000, 4850],
	["homes", 100, 4300], ["homes", 150, 4850], ["homes", 1900, 4950], ["homes", 2650, 4800], ["flats", 2680, 3950], ["flats", 2150, 4000], ["flats", 3500, 4900], ["flats", 2780, 2250], ["flats", 3500, 3150]]

var stadium_at := Vector2.INF  # the middle of the stadium, once there is one
var g: Node  # city_map.gd
var st: Node  # street.gd
var rng := RandomNumberGenerator.new()
var way := PackedVector2Array()  # the lap, a point every 14 px
var bends: Array = []  # [where on the lap it begins, its middle, which way: 1 right, -1 left (its inner side: _hand)]
var blocks: Array = []  # the ground between the roads, an outline each
var todo: Array = []
## Microseconds of building a frame (live_home.gd: little, so what is shown over it stays smooth). Under the loading
## page: 6 ms a frame keeps it moving at 60 (docs/perf-60fps-plan.md fix 16); the building takes as long in all
## (26 ms a frame ran the page at 7-18 FPS, so as much got built each second). LOAD_SLICE 26000: as before.
const LOAD_SLICE := 6000
var budget := LOAD_SLICE
var all := 1
var edges: Array = []  # [node, its box]: the strokes along the streets
var out_lap := PackedVector2Array()  # the lap's road lies inside this,
var in_lap: Array = []  # and outside these
var lines: Array = []  # the side streets: [half, its line, the ground it takes, its box]
var taken: Array = []  # what the block being built has standing already: [outline, its box]


func _init(game: Node) -> void:
	g = game
	st = g.street
	_lay()


## Where everything is. (Another place built on this one has its own: mall_land.gd.)
func _lay() -> void:
	rng.seed = 12
	st.rng.seed = 12
	way = _route(LAP, 14.0, START)
	_plan()
	_find_bends()


func _find_bends() -> void:
	var k := 0
	while k < way.size():
		if absf(_turn(k)) > 0.36:
			var from := k
			while k < way.size() and absf(_turn(k)) > 0.26 and signf(_turn(k)) == signf(_turn(from)):
				k += 1
			bends.append([from, (from + k) / 2, signf(_turn(from))])
		k += 1


## How much the lap turns about its point k, radians.
func _turn(k: int) -> float:
	var n := way.size()
	return (way[k] - way[(k + n - 12) % n]).angle_to(way[(k + 12) % n] - way[k])


## A smooth line through `at` (Catmull-Rom), a point every `step` px.
static func _smooth(at: Array, closed: bool, step := STEP) -> PackedVector2Array:
	var fine := PackedVector2Array()
	var n := at.size()
	for k in (n if closed else n - 1):
		var a: Vector2 = at[(k + n - 1) % n] if closed or k > 0 else at[0] * 2.0 - at[1]
		var b: Vector2 = at[k]
		var c: Vector2 = at[(k + 1) % n]
		var d: Vector2 = at[(k + 2) % n] if closed or k < n - 2 else at[n - 1] * 2.0 - at[n - 2]
		for j in 24:
			fine.append(b.cubic_interpolate(c, a, d, j / 24.0))
	fine.append(at[0] if closed else at[n - 1])
	return _even(fine, step)


## The line through LAP: straight from corner to corner, the corners rounded, easing in and out of each turn.
static func _route(at: Array, step: float, start_at: Vector2) -> PackedVector2Array:
	var n := at.size()
	var fine := PackedVector2Array()
	for k in n:
		var c := Vector2(at[k][0], at[k][1])
		var u := (Vector2(at[(k + n - 1) % n][0], at[(k + n - 1) % n][1]) - c).normalized()
		var v := (Vector2(at[(k + 1) % n][0], at[(k + 1) % n][1]) - c).normalized()
		var half := absf(u.angle_to(v)) * 0.5
		var r: float = at[k][2]
		var m := c + (u + v).normalized() * r / sin(half)
		var a := (c + u * r / tan(half)) - m
		var turn := a.angle_to((c + v * r / tan(half)) - m)
		var steps := maxi(4, int(r * absf(turn) / 10.0))
		for j in steps + 1:
			fine.append(m + a.rotated(turn * j / steps))
	fine.append(fine[0])
	var out := _even(fine, 10.0)
	for pass_ in 3:  # (the eases)
		var was := out.duplicate()
		for k in out.size():
			var sum := Vector2.ZERO
			for e in range(-4, 5):
				sum += was[(k + e + was.size()) % was.size()]
			out[k] = sum / 9.0
	var from := 0  # it begins on the start's straight
	for k in out.size():
		if out[k].distance_squared_to(start_at) < out[from].distance_squared_to(start_at):
			from = k
	var lap := PackedVector2Array([start_at]) + out.slice(from + 1) + out.slice(0, from) + PackedVector2Array([start_at])
	return _even(lap, step)


static func _even(fine: PackedVector2Array, step := STEP) -> PackedVector2Array:
	var out := PackedVector2Array()
	var left := 0.0
	for k in fine.size() - 1:
		var l := fine[k].distance_to(fine[k + 1])
		while left < l:
			out.append(fine[k].lerp(fine[k + 1], left / l))
			left += step
		left -= l
	return out


func off_lap(p: Vector2) -> float:
	var best := INF
	for k in range(0, way.size(), 4):
		best = minf(best, way[k].distance_squared_to(p))
	return sqrt(best)


func on_lap(p: Vector2) -> bool:
	if not Geometry2D.is_point_in_polygon(p, out_lap):
		return false
	for q: PackedVector2Array in in_lap:
		if Geometry2D.is_point_in_polygon(p, q):
			return false
	return true


## Whether p is on no road, with a little to spare.
func _off_road(p: Vector2) -> bool:
	for q: PackedVector2Array in blocks:
		if Geometry2D.is_point_in_polygon(p, q):
			return true
	return false


static func _largest(list: Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	var most := 0.0
	for p: PackedVector2Array in list:
		var a := _area(p)
		if a > most:
			most = a
			best = p
	return best


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for k in p.size():
		s += p[k].cross(p[(k + 1) % p.size()])
	return absf(s) * 0.5


static func _bounds(p: PackedVector2Array) -> Rect2:
	var box := Rect2(p[0], Vector2.ZERO)
	for q in p:
		box = box.expand(q)
	return box


## The roads cut out of the city's ground; what is left are the blocks, their corners rounded.
func _plan() -> void:
	var loop := PackedVector2Array()
	for k in range(0, way.size(), 2):
		loop.append(way[k])
	out_lap = _largest(Geometry2D.offset_polygon(loop, ROAD, Geometry2D.JOIN_ROUND))
	in_lap = Geometry2D.offset_polygon(loop, -ROAD, Geometry2D.JOIN_ROUND)
	var land := _box(LAND[0], LAND[1], LAND[2], LAND[3])
	var left: Array = Geometry2D.clip_polygons(land, out_lap)
	for q: PackedVector2Array in in_lap:
		left.append_array(Geometry2D.intersect_polygons(land, q))
	for s: Array in STREETS:
		var line := _smooth(s.slice(1), false)
		var thin := PackedVector2Array()
		for k in range(0, line.size(), 3):
			thin.append(line[k])
		thin.append(line[-1])
		var band := _largest(Geometry2D.offset_polyline(thin, s[0], Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT))
		lines.append([s[0], line, band, _bounds(band)])
		var next: Array = []
		for p: PackedVector2Array in left:
			next.append_array(Geometry2D.clip_polygons(p, band))
		left = next
	for p: PackedVector2Array in left:
		for small: PackedVector2Array in Geometry2D.offset_polygon(p, -30.0, Geometry2D.JOIN_ROUND):  # (what is thinner than this goes)
			var round_ := _largest(Geometry2D.offset_polygon(small, 30.0, Geometry2D.JOIN_ROUND))
			if _area(round_) > 6000.0:
				blocks.append(round_)


## Lists everything there is to make, a step each.
func start() -> void:
	todo.append(_lap_wash)
	todo.append(_road_paint)
	todo.append(_river)
	for p: PackedVector2Array in blocks:
		todo.append(_block.bind(p))
	var lap := _even(way + PackedVector2Array([way[0]]))
	var k := 0
	while k < lap.size() - 4:
		todo.append(_lap_piece.bind(lap.slice(k, mini(lap.size(), k + 111))))
		k += 110
	todo.append(_rubber)
	todo.append(_signs)
	todo.append(_gates)
	for s: Array in lines:
		todo.append(_street.bind(s))
	todo.append(_outside)
	todo.append(_round_it)
	todo.append(_lap_paint)
	all = todo.size()


func got() -> float:
	return 0.9 * (1.0 - float(todo.size()) / all)


## Some of it, for most of two frames (only the loading line is to be seen); true while there is more.
func build() -> bool:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < budget:
		if not st.queue.is_empty():
			st._work(minf(8000.0, budget))
		elif not todo.is_empty():
			(todo.pop_front() as Callable).call()
		else:
			return false
	return true


## These jobs painted and built, as a finished piece of the endless road is.
## `apart`: they lie far from each other, so each neighbourhood is a piece of its own (one picture each, where a long
## piece would be many small ones).
func _put(jobs: Array, apart := false) -> void:
	if apart:
		var here := {}
		for jb: Array in jobs:
			var at := Vector2.ZERO
			if jb[1] is Vector2:
				at = jb[1]
			else:
				var pts: PackedVector2Array = jb[1]
				at = (pts[0] + pts[pts.size() - 1]) * 0.5
			var key := Vector2i((at / 900.0).floor())
			if not here.has(key):
				here[key] = []
			(here[key] as Array).append(jb)
		for key: Vector2i in here:
			_put(here[key])
		return
	var piece := {"jobs": jobs, "end_len": INF, "tasks": []}
	(piece["tasks"] as Array).append(func() -> void: st._finish(piece))
	st.queue.append(piece)


## A tall one, by towers.gd. (With no road to be told of it is as tall as it likes: the car is seen through it, city_map.gd.)
func _towers(step: Callable) -> void:
	var free := func() -> void:
		var was: PackedVector2Array = g.road
		g.road = PackedVector2Array()
		step.call()
		g.road = was
	st.queue.append({"jobs": [], "end_len": INF, "tasks": [free]})


## The road's edge (drift.gd), remembering where it is, so that it's drawn only when it is near.
func _edge(from := 0, to := -1) -> void:
	var n: Node2D = g._chunk(from, to)
	if n == null:
		return
	var box := Rect2(g.road[from], Vector2.ZERO)
	for k in range(from, g.road.size() if to < 0 else to + 1, 8):
		box = box.expand(g.road[k])
	edges.append([n, box.grow(ROAD + 10.0)])


## What is out of sight isn't drawn: `seen` is about what the screen shows.
func show_round(seen: Rect2) -> void:
	for e: Array in edges:
		e[0].visible = seen.intersects(e[1])
	for a: Variant in st._alive:
		if a is Dictionary:  # (street.gd CELLS)
			if is_instance_valid(a["spr"]):
				a["spr"].visible = seen.intersects(a["rect"])
		elif is_instance_valid(a[4]):
			a[4].visible = seen.intersects(a[2])


## `fn` called with `pts` in the road's place, `wide` across.
func _as_road(pts: PackedVector2Array, wide: float, fn: Callable) -> void:
	var was: Array = [g.road, g.widths, g.lens]
	var ws := PackedFloat32Array()
	var ls := PackedFloat32Array()
	for k in pts.size():
		ws.append(wide)
		ls.append(k * STEP)
	g.road = pts
	g.widths = ws
	g.lens = ls
	fn.call(pts.size() - 1)
	g.road = was[0]
	g.widths = was[1]
	g.lens = was[2]


static func _box(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


func _frame(x0: float, y0: float, x1: float, y1: float) -> Dictionary:
	return Kit.frame(_box(x0, y0, x1, y1))


# ---------------------------------------------------------------- the blocks

func _kind(p: PackedVector2Array) -> String:
	for e: Array in PLACES:
		if Geometry2D.is_point_in_polygon(Vector2(e[1], e[2]), p):
			return e[0]
	if _area(p) < 60000.0:
		return "green"
	var c := _bounds(p).get_center()
	var best := INF
	var kind := "flats"
	for e: Array in PLACES:
		var d := c.distance_squared_to(Vector2(e[1], e[2]))
		if d < best and not e[0] in ["stadium", "station", "square", "market", "park", "lot"]:
			best = d
			kind = e[0]
	return kind


func _block(p: PackedVector2Array) -> void:
	var kind := _kind(p)
	var pave := 16.0 if kind in ["dock", "old"] else 28.0
	var jobs: Array = []
	# its edge: the road's own pencil line all the way round, then the kerb and the pavement inside it
	var loop := _even(p + PackedVector2Array([p[0]]))
	loop.append(loop[0])
	_as_road(loop, 0.0, func(n: int) -> void:
		g.edge_sides = [1.0]
		var k := 0
		while k < n - 4:  # (in lengths, as the road is)
			_edge(k, mini(n, k + 120))
			k += 120
		g.edge_sides = [-1.0, 1.0]
		var inward := 1.0 if Geometry2D.is_point_in_polygon(loop[4] + st._nrm(4) * 6.0, p) else -1.0
		st._edge_line(jobs, 0, n, inward, st.KERB, [], 1.7, 0.75)
		st._edge_line(jobs, 0, n, inward, st.KERB + pave, [], 1.2, 0.4)
		# few things stand along the kerb, so that the road has the eye: a lamp now and then, a tree, someone passing
		var l := rng.randf_range(8.0, 30.0)
		while l < n - 8.0:
			var i := int(l)
			var nv: Vector2 = st._nrm(i) * inward
			Kit.lamp(jobs, loop[i] + nv * (st.KERB + pave * 0.5), -nv, rng)
			if rng.randf() < 0.45 and i + 18 < n:
				Kit.tree(jobs, loop[i + 18] + st._nrm(i + 18) * inward * (st.KERB + pave * 0.6), rng.randf_range(12.0, 16.0), rng)
			if rng.randf() < 0.3 and i + 9 < n:
				person(loop[i + 9] + st._nrm(i + 9) * inward * (st.KERB + pave * 0.5))
			l += rng.randf_range(38.0, 52.0))
	taken = []
	var yard := _largest(Geometry2D.offset_polygon(p, -(st.KERB + pave + 5.0), Geometry2D.JOIN_MITER))
	if yard.size() > 2:
		call("_" + kind, jobs, yard)
	_put(jobs)


## Whether the outline `q` lies wholly inside `p` and clear of what stands there already.
func _free(q: PackedVector2Array, p: PackedVector2Array) -> bool:
	for c in q:
		if not Geometry2D.is_point_in_polygon(c, p):
			return false
	var box := _bounds(q)
	for t: Array in taken:
		if box.intersects(t[1]) and _area(_largest(Geometry2D.intersect_polygons(q, t[0]))) > 30.0:
			return false
	return Geometry2D.clip_polygons(q, p).is_empty()


func _take(q: PackedVector2Array) -> void:
	taken.append([q, _bounds(q)])


## Buildings shoulder to shoulder along the edge of `p`, however it bends, `deep` from it; `make` gets each one's frame.
func _ring(p: PackedVector2Array, deep: float, least: float, most: float, make: Callable) -> void:
	var line := _even(p + PackedVector2Array([p[0]]), 6.0)
	var n := line.size()
	var k := 0
	while k < n:
		var want := rng.randf_range(least, most)
		var done := false
		for size: float in [want, least, least * 0.75]:
			var m := int(size / 6.0)
			var a := line[k]
			var b := line[(k + m) % n]
			if a.distance_to(b) < m * 6.0 * 0.965 or k + m > n + 4:  # (round a corner: the next one starts after it)
				continue
			var u := (b - a).normalized()
			var v := u.orthogonal()
			if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + v * 30.0, p):
				v = -v
			for dd: float in [deep * rng.randf_range(0.9, 1.0), deep * 0.7]:
				for back: float in [1.0, 12.0, 30.0]:  # (where the street bends in, it stands back a little)
					var q := PackedVector2Array([a + v * back + u * 1.5, b + v * back - u * 1.5, b + v * (back + dd) - u * 1.5, a + v * (back + dd) + u * 1.5])
					if _free(q, p):
						_take(q)
						make.call(Kit.frame(q))
						done = true
						break
				if done:
					break
			if done:
				k += m
				break
		if not done:
			k += 3


## What is left inside a ring `deep` from the edge, or nothing.
func _within(p: PackedVector2Array, deep: float) -> PackedVector2Array:
	return _largest(Geometry2D.offset_polygon(p, -deep, Geometry2D.JOIN_MITER))


## The largest place for something `w` by `d` (made smaller until it fits), square to the map, near `c`.
func _spot(p: PackedVector2Array, w: float, d: float, c: Vector2, least := 0.55) -> Array:
	var box := _bounds(p)
	var step := maxf(30.0, box.size.length() / 45.0)
	var s := 1.0
	while s > least:
		var best: Array = []
		var bd := INF
		var h := Vector2(w, d) * s * 0.5
		var y := box.position.y + h.y
		while y <= box.end.y - h.y:
			var x := box.position.x + h.x
			while x <= box.end.x - h.x:
				var m := Vector2(x, y)
				if m.distance_squared_to(c) < bd and _free(_box(x - h.x, y - h.y, x + h.x, y + h.y), p):
					bd = m.distance_squared_to(c)
					best = [x - h.x, y - h.y, x + h.x, y + h.y]
				x += step
			y += step
		if not best.is_empty():
			return best
		s -= 0.09
	return []


## How tall what stands on `q` may be so that the lap behind it (up the screen) stays in sight, but for its near edge.
func _cap(q: PackedVector2Array) -> float:
	var best := INF
	for k in 4:
		for e: float in [0.0, 0.5]:
			var from := q[k].lerp(q[(k + 1) % 4], e)
			var t := 0.0
			while t < minf(best, 420.0):
				if on_lap(from + Ink.away * t):
					best = t
					break
				t += 14.0
	return 2.05 * (best + 45.0)


## Trees, a bench or two and a little green where nothing stands.
func _yard(jobs: Array, p: PackedVector2Array, per := 9000.0) -> void:
	if p.size() < 3:
		return
	if taken.is_empty():
		jobs.append(["fill", p, Color(0.62, 0.78, 0.48, 0.22)])
	var box := _bounds(p)
	for k in int(box.get_area() / per):
		var at := Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y))
		if _free(Ink._ob(at, Vector2.RIGHT, 22.0, 22.0), p):
			_take(Ink._ob(at, Vector2.RIGHT, 18.0, 18.0))
			if rng.randf() < 0.86:
				Kit.tree(jobs, at, rng.randf_range(12.0, 19.0), rng)
			else:
				Kit.bench(jobs, at, rng.randf() * TAU, rng)


func _green(jobs: Array, p: PackedVector2Array) -> void:
	_yard(jobs, p, 5200.0)


## A court behind the houses: parked cars or a small park where there is room, and trees.
func _court(jobs: Array, p: PackedVector2Array) -> void:
	var c := _bounds(p).get_center()
	for k in 2:
		var s := _spot(p, 300.0 - k * 60.0, 200.0, c + Vector2(k * 260.0, 0.0), 0.5)
		if s.is_empty():
			break
		_take(_box(s[0], s[1], s[2], s[3]))
		if rng.randf() < 0.45:
			Kit.car_park(jobs, _frame(s[0], s[1], s[2], s[3]), rng)
		else:
			Kit.park(jobs, _frame(s[0], s[1], s[2], s[3]), rng)
	_yard(jobs, p, 7000.0)


func _flats(jobs: Array, p: PackedVector2Array) -> void:
	_ring(p, 150.0, 110.0, 230.0, func(f: Dictionary) -> void:
		Kit.tall = rng.randf_range(1.3, 2.7)  # (no two streets of one height)
		Kit.building(jobs, f, rng, rng.randf() < 0.4))
	Kit.tall = 1.6
	_court(jobs, p)


func _old(jobs: Array, p: PackedVector2Array) -> void:
	Kit.most = 52.0
	var one := func(f: Dictionary) -> void: Kit.building(jobs, f, rng, rng.randf() < 0.5)
	_ring(p, 104.0, 72.0, 130.0, one)
	var inner := _within(p, 170.0)
	if _area(inner) > 50000.0:
		_ring(inner, 96.0, 72.0, 120.0, one)
	Kit.most = 1000.0
	_yard(jobs, p, 6000.0)


## Skyscrapers and office houses, row behind row, alleys between; a garage and a garden among them.
func _down(jobs: Array, p: PackedVector2Array) -> void:
	var inner := p
	var odd := rng.randi_range(2, 5)
	for row in 4:
		_ring(inner, 190.0, 140.0, 260.0, func(f: Dictionary) -> void:
			odd -= 1
			var q := Kit.rect(f, 0, 0, f["w"], f["d"])
			if odd == 0 and float(f["w"]) > 170.0 and float(f["d"]) > 150.0:
				odd = rng.randi_range(7, 11)
				Kit.shadow(jobs, Kit.rect(f, 8, 6, float(f["w"]) - 8, float(f["d"]) - 6), 45.0)
				_towers(func() -> void: g.towers.garage(f, 0, INF, rng, st._later))
				return
			var cap := _cap(q)
			if rng.randf() < 0.62 and cap > 190.0 and minf(f["w"], f["d"]) > 110.0:
				Kit.shadow(jobs, Kit.rect(f, 4, 4, float(f["w"]) - 4, float(f["d"]) - 4), 70.0)
				_towers(func() -> void:
					g.towers.cap = cap
					g.towers.build(f, 0, INF, false, rng, st._later)
					g.towers.cap = INF)
			else:
				Kit.tall = rng.randf_range(1.5, 3.0)
				Kit.building(jobs, f, rng, true)
				Kit.tall = 1.6)
		inner = _within(inner, 206.0)
		if _area(inner) < 22000.0:
			break
	_yard(jobs, p, 9000.0)


func _homes(jobs: Array, p: PackedVector2Array) -> void:
	_ring(p, 215.0, 150.0, 200.0, func(f: Dictionary) -> void: Kit4.homes(jobs, f, rng))
	var inner := _within(p, 260.0)
	if _area(inner) > 90000.0:
		_ring(inner, 200.0, 150.0, 190.0, func(f: Dictionary) -> void: Kit4.homes(jobs, f, rng))
	_yard(jobs, p, 5200.0)


func _market(jobs: Array, p: PackedVector2Array) -> void:
	_ring(p, 130.0, 100.0, 170.0, func(f: Dictionary) -> void: Kit.building(jobs, f, rng, true))
	var inner := _within(p, 170.0)
	if inner.size() < 3:
		return
	var box := _bounds(inner)
	var y := box.position.y + 20.0
	while y < box.end.y:
		var x := box.position.x + 20.0
		while x < box.end.x:
			var at := Vector2(x, y) + Vector2(rng.randf_range(-8, 8), rng.randf_range(-6, 6))
			if rng.randf() < 0.8 and _free(Ink._ob(at, Vector2.RIGHT, 24.0, 16.0), inner):
				_take(Ink._ob(at, Vector2.RIGHT, 24.0, 16.0))
				_stall(jobs, at, rng.randf_range(-0.12, 0.12))
				if rng.randf() < 0.5:
					person(at + Vector2(rng.randf_range(-20, 20), 27.0))
			x += 86.0
		y += 92.0


## The main square: the fountain and its ring of trees, houses round it, stalls in front of them.
func _square(jobs: Array, p: PackedVector2Array) -> void:
	var s := _spot(p, 480.0, 480.0, _bounds(p).get_center(), 0.96)
	if s.is_empty():
		_flats(jobs, p)
		return
	_take(_box(s[0], s[1], s[2], s[3]))
	_fountain(jobs, Vector2(s[0] + s[2], s[1] + s[3]) * 0.5)
	_ring(p, 130.0, 100.0, 180.0, func(f: Dictionary) -> void: Kit.building(jobs, f, rng, true))
	_court(jobs, p)


func _park(jobs: Array, p: PackedVector2Array) -> void:
	jobs.append(["fill", p, Color(0.62, 0.78, 0.48, 0.28)])
	var c := _bounds(p).get_center()
	var s := _spot(p, 470.0, 280.0, c, 0.5)
	if not s.is_empty():
		_take(_box(s[0], s[1], s[2], s[3]))
		c = Vector2(s[0] + s[2], s[1] + s[3]) * 0.5
		var pond := PackedVector2Array()
		for k in 40:
			pond.append(c + Vector2.from_angle(TAU * k / 40.0) * Vector2(s[2] - s[0], s[3] - s[1]) * 0.43 * (1.0 + 0.12 * sin(TAU * k / 40.0 * 3.0 + 0.6)))
		Kit3.water(jobs, pond, rng)
		var rim := pond.duplicate()
		rim.append(pond[0])
		jobs.append(["line", rim, 2.0, 0.8])
		for k in 10:
			person(c + Vector2.from_angle(k * 0.63) * Vector2(s[2] - s[0], s[3] - s[1]) * 0.53)
	var walk := _within(p, 46.0)  # a path all the way round under the trees
	if walk.size() > 2:
		var line := _even(walk + PackedVector2Array([walk[0]]), 20.0)
		for k in line.size():
			var a := line[k]
			var b := line[(k + 1) % line.size()]
			var v := (b - a).normalized().orthogonal() * 11.0
			jobs.append(["fill", PackedVector2Array([a - v, b - v, b + v, a + v]), Color(0.96, 0.9, 0.76, 0.9)])
			_take(PackedVector2Array([a - v, b - v, b + v, a + v]))
	_yard(jobs, p, 3600.0)


func _lot(jobs: Array, p: PackedVector2Array) -> void:
	var s := _spot(p, 110.0, 560.0, _bounds(p).end, 0.6)
	if not s.is_empty():
		_take(_box(s[0], s[1], s[2], s[3]))
		var y: float = s[1] + 30.0
		while y < s[3] - 20.0:  # the match coaches
			var bus := Ink._ob(Vector2((s[0] + s[2]) * 0.5, y), Vector2.RIGHT, 46.0, 12.0)
			Kit.shadow(jobs, bus, 12.0)
			Kit3._stand_bus(jobs, bus, rng)
			y += 78.0
	for k in 6:
		var q := _spot(p, 270.0, 330.0, _bounds(p).position, 0.6)
		if q.is_empty():
			break
		_take(_box(q[0] - 3.0, q[1] - 3.0, q[2] + 3.0, q[3] + 3.0))
		Kit.car_park(jobs, _frame(q[0], q[1], q[2], q[3]), rng)
	_yard(jobs, p, 6000.0)


func _stadium(jobs: Array, p: PackedVector2Array) -> void:
	var mid := Vector2.ZERO
	for q in p:
		mid += q / p.size()
	stadium_at = mid  # (for the crowd's sound: city_map.gd)
	var arena := Arena.new(self)
	arena.ground(jobs, p)
	for step: Callable in arena.steps():
		_towers(step)
	todo.push_front(func() -> void:  # (what comes after it is as it was with the stadium before this one)
		rng.state = 1275466814002826702
		st.rng.state = 7452102275751997261)


func _station(jobs: Array, p: PackedVector2Array) -> void:
	var s := _spot(p, 1100.0, 800.0, _bounds(p).get_center(), 0.7)
	if not s.is_empty():
		_take(_box(s[0] - 60.0, s[1], s[2], s[3]))
		_trains(jobs, s[0], s[1], s[2], s[3])
	_ring(p, 130.0, 100.0, 180.0, func(f: Dictionary) -> void: Kit.building(jobs, f, rng, true))
	_court(jobs, p)
	_court(jobs, p)


## The docks: cranes on the quay, warehouses on the street, containers between.
func _dock(jobs: Array, p: PackedVector2Array) -> void:
	var box := _bounds(p)
	var x := box.position.x + 90.0
	while x < box.end.x - 60.0:
		var q := _box(x - 60.0, box.position.y + 2.0, x + 60.0, box.position.y + 180.0)
		if _free(q, p):
			_take(q)
			var f := Kit.frame(PackedVector2Array([q[3], q[2], q[1], q[0]]))
			Kit.shadow(jobs, Kit.rect(f, 53, 10, 67, 170), 80.0)
			_towers(func() -> void: g.towers.crane(f, 0, INF, rng, st._later))
			x += rng.randf_range(300.0, 420.0)
		else:
			x += 30.0
	var n := 0
	_ring(p, 140.0, 190.0, 300.0, func(f: Dictionary) -> void:
		n += 1
		if n % 4 == 3:
			Kit4.shed(jobs, f, rng)
		else:
			Kit4.warehouse(jobs, f, rng))
	for k in 5:
		var s := _spot(p, 420.0 - k * 50.0, 230.0 - k * 20.0, Vector2(box.get_center().x, box.position.y), 0.6)
		if s.is_empty():
			break
		_take(_box(s[0], s[1], s[2], s[3]))
		Kit2.containers(jobs, _frame(s[0], s[1], s[2], s[3]), rng)


## A market stall: a table of goods under a striped awning. Hit, it goes flying.
func _stall(jobs: Array, c: Vector2, ang: float) -> void:
	var u := Vector2.from_angle(ang)
	var foot := Ink._ob(c, u, 21.0, 13.0)
	var tint: Color = Kit.AWNINGS[rng.randi() % Kit.AWNINGS.size()]
	var goods: Color = [Color(0.95, 0.6, 0.25), Color(0.85, 0.3, 0.28), Color(0.55, 0.72, 0.35)][rng.randi() % 3]
	Kit.shadow(jobs, foot, 14.0)
	Kit.stand(jobs, foot, 30.0, func(pen) -> void:
		pen.small_box(Ink._ob(c, u, 19.0, 10.0), 0.0, 9.0, Ink.PLAIN, Color(0.84, 0.64, 0.44), goods, 1.4)
		for q: Vector2 in foot:
			pen.upright(q, 0.0, 22.0, 1.2, pen.across)
		pen.pitched(foot, 21.0, 8.0, tint, 0.0, PAPER, 1.6, Ink.PLAIN))
	(jobs[-1] as Array).append("loose")


func _fountain(jobs: Array, c: Vector2) -> void:
	for k in 3:  # paving, ring on ring
		jobs.append(["ring", c, 118.0 + k * 58.0, 1.5, Color(PEN, 0.4)])
	for k in 24:
		var u := Vector2.from_angle(TAU * k / 24.0)
		jobs.append(["line", PackedVector2Array([c + u * 118.0, c + u * 234.0]), 1.0, 0.3])
	jobs.append(["disc", c + Kit.SUN * 12.0, 74.0, Color(0.12, 0.12, 0.16, 0.1)])
	Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 66.0, 66.0), 40.0, func(pen) -> void:  # the fountain
		pen.drum(c, 70.0, 0.0, 10.0, Color(0.86, 0.85, 0.83), Color(0.62, 0.82, 0.94), -pen.away, 2.6)
		pen.drum(c, 26.0, 8.0, 24.0, Color(0.86, 0.85, 0.83), Color(0.7, 0.87, 0.96), -pen.away, 2.0)
		pen.drum(c, 9.0, 24.0, 44.0, Color(0.9, 0.89, 0.87), Color(0.8, 0.92, 0.98), -pen.away, 1.6))
	for k in 18:
		var at := c + Vector2.from_angle(TAU * k / 18.0) * 205.0
		if k % 3 == 1:
			Kit.bench(jobs, at, TAU * k / 18.0, rng)
		else:
			Kit.tree(jobs, at, 15.0, rng)
		person(c + Vector2.from_angle(TAU * (k + 0.5) / 18.0) * rng.randf_range(100.0, 170.0))
	for k in 4:
		_stall(jobs, c + Vector2(-108.0 + k * 72.0, 222.0), 0.0)


func _trains(jobs: Array, x0: float, y0: float, x1: float, y1: float) -> void:
	var run := PackedVector2Array()
	var y := y0 + 4.0
	while y < y1:
		run.append(Vector2(x0 + 470.0, y))
		y += 14.0
	Kit4.rail_line(jobs, run, Vector2.LEFT, rng)
	Kit4.station(jobs, run, Vector2.LEFT, rng)
	for k in 6:  # taxis before it
		var q := Vector2(x0 + 14.0, y0 + 100.0 + k * 92.0)
		jobs.append(["fill", Ink._ob(q + Kit.SUN * 5.0, Vector2.DOWN, 19.0, 9.0), Color(0.12, 0.12, 0.16, 0.1)])
		Kit.stand(jobs, Ink._ob(q, Vector2.DOWN, 19.0, 9.0), 12.0, func(pen) -> void: pen.car(q, Vector2.DOWN, 0.0, Color(0.96, 0.78, 0.22), 38.0))
		person(q + Vector2(20.0, 36.0))
	var gf := _frame(x1 - 330.0, y0 + 4.0, x1, y0 + 330.0)
	Kit.shadow(jobs, Kit.rect(gf, 8, 6, float(gf["w"]) - 8, float(gf["d"]) - 6), 45.0)
	_towers(func() -> void: g.towers.garage(gf, 0, INF, rng, st._later))
	Kit.car_park(jobs, _frame(x1 - 330.0, y0 + 340.0, x1, y1), rng)


## Someone standing at p, watching as the crowds of the endless road do (spectators.gd).
func person(p: Vector2) -> void:
	var c: Node = g.crowd
	var kind: String = c.KINDS[rng.randi() % c.KINDS.size()]
	c.people.append({"p": p, "look": rng.randf() * TAU, "rate": rng.randf_range(2.0, 4.5), "segs": c.StartPage._segments(c.StartPage._doodle(kind, rng)),
		"cheer": c.StartPage._segments(c.StartPage._doodle("cheer", rng)) if rng.randf() < 0.45 else PackedVector2Array(), "len": 1e12, "walk": 0.0, "side": 1.0, "off": 0.0, "jump": rng.randf() * TAU})


# ---------------------------------------------------------------- the streets

const CALM := {"drain": 420.0, "manhole": 0.35, "crack": 0.15, "patch": 0.12, "oil": 0.0, "marks": 0.3}  # (few marks on a road, so that it reads)


func _calm() -> Dictionary:
	var cfg: Dictionary = (st.DISTRICTS["downtown"] as Dictionary).duplicate()
	cfg.merge(CALM, true)
	return cfg


## What the lap is laid with, part by part: between the two points of it nearest to these. Elsewhere it is plain tarmac.
const SURFACES := [["fresh", Vector2(3080, 2750), Vector2(3350, 1250)], ["deck", Vector2(3450, 730), Vector2(3450, 20)], ["worn", Vector2(3300, -440), Vector2(2500, -440)], ["deck", Vector2(2350, 20), Vector2(2350, 730)],
	["slabs", Vector2(2150, 1160), Vector2(1000, 1440)], ["cobble", Vector2(640, 1800), Vector2(1150, 2900)], ["brick", Vector2(700, 3170), Vector2(800, 3860)], ["worn", Vector2(1440, 4200), Vector2(1910, 4200)],
	["cobble", Vector2(2300, 3510), Vector2(2990, 4150)], ["brick", Vector2(3370, 4600), Vector2(3820, 4500)], ["fresh", Vector2(4350, 4770), Vector2(4700, 4000)]]
const OVER := 26  # how many points of the lap (14 px each) one surface takes to go over into the next


func near_way(p: Vector2) -> int:
	var best := 0
	for k in way.size():
		if way[k].distance_squared_to(p) < way[best].distance_squared_to(p):
			best = k
	return best


## The road's colour: a light grey wash all round the lap, darker at its rims as watercolour dries, and on it the
## surfaces, each thinning out (half of its stones gone, then the rest) where it ends.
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
			im.set_pixel(x, y, Color(0.36, 0.39, 0.47, 0.2 + t * 0.16 + rim * 0.12))
	im.generate_mipmaps()
	var n := way.size()
	var ones := PackedFloat32Array()
	ones.resize(n + 1)
	ones.fill(1.0)
	var at := g.road_layer.get_index() as int
	_strip(0, ones, ImageTexture.create_from_image(im), 520.0, 0.0, 1.0, at)
	for s: Array in _surfaces():
		var a := near_way(s[1])
		var b := near_way(s[2])
		var m := (b - a + n) % n
		var tex: Texture2D = load("res://art/ink/road_%s.png" % s[0])
		var whole := PackedFloat32Array()
		var thin := PackedFloat32Array()
		for k in m + OVER * 2 + 1:  # (k counts from OVER before its start)
			var into := minf(k, m + OVER * 2 - k) / float(OVER)
			whole.append(smoothstep(0.75, 1.5, into))
			thin.append(smoothstep(0.0, 0.8, into) * (1.0 - smoothstep(1.0, 1.7, into)))
		_strip(a - OVER, thin, tex, 360.0, 0.5, 1.0, at + 1)
		_strip(a - OVER, whole, tex, 360.0, 0.0, 0.5, at + 1)


func _surfaces() -> Array:
	return SURFACES


## A length of the lap covered by a picture, `alpha` at each of its points, cut in lengths so that what is far isn't drawn.
func _strip(from: int, alpha: PackedFloat32Array, tex: Texture2D, long: float, v0: float, v1: float, layer: int) -> void:
	var n := way.size()
	var k0 := 0
	while k0 < alpha.size() - 1:
		var k1 := mini(k0 + 48, alpha.size() - 1)
		var pts := PackedVector2Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		var tri := PackedInt32Array()
		var most := 0.0
		for k in range(k0, k1 + 1):
			var i := (from + k + n) % n
			var u := (way[(i + 1) % n] - way[(i + n - 1) % n]).normalized().orthogonal()
			for e: float in [-1.0, 0.0, 1.0]:
				pts.append(way[i] + u * e * ROAD)
				uv.append(Vector2(k * 14.0 / long, lerpf(v0, v1, 0.5 + e * 0.49)))
				col.append(Color(1, 1, 1, alpha[k]))
			most = maxf(most, alpha[k])
			if k < k1:
				var q := (k - k0) * 3
				tri.append_array([q, q + 1, q + 3, q + 1, q + 4, q + 3, q + 1, q + 2, q + 4, q + 2, q + 5, q + 4])
		k0 = k1
		if most <= 0.0:
			continue
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pts
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = tri
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var node := MeshInstance2D.new()  # (no material of its own: depth.gd gives it the camera's)
		node.mesh = mesh
		node.texture = tex
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		g.world.add_child(node)
		g.world.move_child(node, layer)
		layer += 1
		edges.append([node, _bounds(pts)])


## The tyre marks of all who have drifted here before, through the tight bends: swinging out, in and out again.
func _rubber() -> void:
	var n := way.size()
	for b: Array in bends:
		var jobs: Array = []
		for k in rng.randi_range(3, 5):
			var long := rng.randi_range(14, 26)
			var mid: int = int(b[1]) + rng.randi_range(-6, 6)
			var off := rng.randf_range(-0.45, 0.35) * ROAD
			var dark := rng.randf_range(0.1, 0.2)
			for tyre: float in [-10.0, 10.0]:
				var p := PackedVector2Array()
				for q in range(-long, long + 1):
					var i := (mid + q + n) % n
					var u := (way[(i + 1) % n] - way[(i + n - 1) % n]).normalized().orthogonal() * _hand(b)
					p.append(way[i] + u * (off + tyre + 26.0 * cos(q * PI / long)))
				jobs.append(["mark", p, rng.randf_range(4.0, 6.5), dark])
		_put(jobs)


func _lap_piece(pts: PackedVector2Array) -> void:
	if pts.size() < 5 or _bounds(pts).position.y < LAND[1] - 60.0:
		return  # (over the river: _river)
	var jobs: Array = []
	_as_road(pts, ROAD * 2.0, func(n: int) -> void:
		st._details(jobs, 0, n, _calm()))
	_put(jobs)


## A side street, between the roads it meets: what lies on it. Where it meets the lap it is closed, as a side road of the
## endless run is.
func _street(s: Array) -> void:
	var half: float = s[0]
	var line: PackedVector2Array = s[1]
	var run := PackedVector2Array()
	for k in line.size() + 1:
		var free := k < line.size() and line[k].x > LAND[0] and line[k].x < LAND[2] and line[k].y > LAND[1] and line[k].y < LAND[3] and not on_lap(line[k])
		if free:
			for o: Array in lines:
				free = free and (o == s or not (o[3] as Rect2).has_point(line[k]) or not Geometry2D.is_point_in_polygon(line[k], o[2]))
		if free:
			run.append(line[k])
		elif run.size() > 24:
			_stretch(run, half)
			run = PackedVector2Array()
		else:
			run = PackedVector2Array()


func _stretch(run: PackedVector2Array, half: float) -> void:
	var n := run.size()
	var jobs: Array = []
	_as_road(run.slice(7, n - 7), half * 2.0, func(m: int) -> void:
		if half > LANE:
			st._dashes(jobs, 0, m, 0.0)
		st._details(jobs, 0, m, _calm()))
	for e: Array in [[run[0], run[4], run[2]], [run[n - 1], run[n - 5], run[n - 3]]]:
		var u: Vector2 = (e[1] - e[0]).normalized()
		var v := u.orthogonal()
		var out: Vector2 = e[0] - u * 30.0
		var lap := on_lap(out)
		var edge := out.x < LAND[0] or out.x > LAND[2] or out.y < LAND[1] or out.y > LAND[3]
		if not edge and half > LANE:
			var bars := PackedVector2Array()
			var x := -half + 8.0
			while x < half - 12.0:
				var m: Vector2 = e[0] + u * 22.0 + v * (x + 6.0)
				bars.append_array(PackedVector2Array([m - u * 14.0 - v * 5.0, m + u * 14.0 - v * 5.0, m + u * 14.0 + v * 5.0, m - u * 14.0 + v * 5.0]))
				x += 19.0
			jobs.append(["zebra", bars, 1.4, 0.5])
			for side: float in [1.0, -1.0]:  # (on the pavement: a street that comes in at a slant has it on one side only)
				var post: Vector2 = e[0] + u * 50.0 + v * (half + 17.0) * side
				if _off_road(post):
					_lights(jobs, post, u)
					break
		if lap or edge:
			Kit4.roadblock(jobs, e[0] + u * (58.0 if lap else 26.0), v, u, half * 2.0, rng)
	_put(jobs, true)


func _lights(jobs: Array, post: Vector2, u: Vector2) -> void:
	Kit.stand(jobs, Ink._ob(post, u, 3.0, 3.0), 44.0, func(pen) -> void:
		pen.upright(post, 0.0, 40.0, 1.8, pen.across)
		pen.small_box(Ink._ob(post, u, 4.0, 4.0), 28.0, 48.0, Ink.PLAIN, Color(0.28, 0.29, 0.35), Color(0.3, 0.31, 0.37), 1.3)
		for e: Array in [[44.0, Color(0.88, 0.26, 0.22)], [38.0, Color(0.96, 0.76, 0.3)], [32.0, Color(0.4, 0.74, 0.46)]]:
			pen.upright(post - pen.away * 4.6, e[0] - 1.8, e[0] + 1.8, 2.0, pen.across, pen.NO_SIDE, e[1]))


# ---------------------------------------------------------------- what is painted on the lap, and its signs

const WHITE := Color(0.995, 0.99, 0.975)
const YELLOW := Color(0.97, 0.74, 0.16)
const GREEN := Color(0.02, 0.4, 0.26)
const PAINT := {  # what each surface has: its edge lines, its middle (dash: one broken line, two: a double one)
	"": [WHITE, "dash", WHITE], "fresh": [WHITE, "two", YELLOW], "worn": [WHITE, "dash", WHITE], "slabs": [YELLOW, "dash", WHITE], "deck": [WHITE, "", WHITE], "cobble": [Color(1, 1, 1, 0), "", WHITE], "brick": [Color(1, 1, 1, 0), "", WHITE]}
## Letters as strokes of a brush, in a box one high and 0.62 wide.
const STROKES := {
	"A": [[0, 0, 0.31, 1, 0.62, 0], [0.12, 0.36, 0.5, 0.36]], "B": [[0, 0, 0, 1, 0.42, 1, 0.56, 0.78, 0.42, 0.54, 0, 0.54], [0.42, 0.54, 0.62, 0.28, 0.44, 0, 0, 0]],
	"C": [[0.62, 0.84, 0.42, 1, 0.16, 1, 0, 0.78, 0, 0.22, 0.16, 0, 0.42, 0, 0.62, 0.16]], "D": [[0, 0, 0, 1, 0.36, 1, 0.62, 0.74, 0.62, 0.26, 0.36, 0, 0, 0]],
	"E": [[0.58, 1, 0, 1, 0, 0, 0.58, 0], [0, 0.52, 0.46, 0.52]], "G": [[0.62, 0.84, 0.42, 1, 0.16, 1, 0, 0.78, 0, 0.22, 0.16, 0, 0.46, 0, 0.62, 0.18, 0.62, 0.46, 0.36, 0.46]],
	"F": [[0.58, 1, 0, 1, 0, 0], [0, 0.52, 0.46, 0.52]], "V": [[0, 1, 0.31, 0, 0.62, 1]], "Z": [[0, 1, 0.62, 1, 0, 0, 0.62, 0]],
	"I": [[0.31, 0, 0.31, 1]], "K": [[0, 0, 0, 1], [0.6, 1, 0, 0.42], [0.2, 0.6, 0.62, 0]], "L": [[0, 1, 0, 0, 0.56, 0]], "M": [[0, 0, 0, 1, 0.31, 0.4, 0.62, 1, 0.62, 0]],
	"N": [[0, 0, 0, 1, 0.62, 0, 0.62, 1]], "O": [[0.16, 0, 0, 0.22, 0, 0.78, 0.16, 1, 0.46, 1, 0.62, 0.78, 0.62, 0.22, 0.46, 0, 0.16, 0]], "P": [[0, 0, 0, 1, 0.44, 1, 0.62, 0.76, 0.44, 0.48, 0, 0.48]],
	"R": [[0, 0, 0, 1, 0.44, 1, 0.62, 0.76, 0.44, 0.48, 0, 0.48], [0.3, 0.48, 0.62, 0]], "S": [[0.58, 0.86, 0.42, 1, 0.16, 1, 0, 0.8, 0.12, 0.56, 0.5, 0.46, 0.62, 0.22, 0.46, 0, 0.16, 0, 0, 0.14]],
	"T": [[0, 1, 0.62, 1], [0.31, 1, 0.31, 0]], "U": [[0, 1, 0, 0.2, 0.16, 0, 0.46, 0, 0.62, 0.2, 0.62, 1]], "W": [[0, 1, 0.14, 0, 0.31, 0.62, 0.48, 0, 0.62, 1]], "Y": [[0, 1, 0.31, 0.5, 0.62, 1], [0.31, 0.5, 0.31, 0]],
	"H": [[0, 0, 0, 1], [0.62, 0, 0.62, 1], [0, 0.5, 0.62, 0.5]], "X": [[0, 0, 0.62, 1], [0, 1, 0.62, 0]],
	"1": [[0.1, 0.8, 0.34, 1, 0.34, 0]], "2": [[0, 0.8, 0.16, 1, 0.46, 1, 0.62, 0.76, 0, 0, 0.62, 0]], "3": [[0, 1, 0.6, 1, 0.3, 0.6, 0.6, 0.36, 0.46, 0, 0, 0.04]], "4": [[0.46, 0, 0.46, 1, 0, 0.3, 0.62, 0.3]], "5": [[0.6, 1, 0.06, 1, 0, 0.56, 0.44, 0.6, 0.62, 0.3, 0.44, 0, 0, 0.04]],
	"8": [[0.16, 0.54, 0.04, 0.8, 0.2, 1, 0.42, 1, 0.58, 0.8, 0.46, 0.54, 0.16, 0.54, 0, 0.26, 0.16, 0, 0.46, 0, 0.62, 0.26, 0.46, 0.54]], "9": [[0.6, 0.5, 0.16, 0.46, 0.02, 0.74, 0.18, 1, 0.46, 1, 0.6, 0.74, 0.56, 0.2, 0.36, 0]],
	"0": [[0.16, 0, 0, 0.22, 0, 0.78, 0.16, 1, 0.46, 1, 0.62, 0.78, 0.62, 0.22, 0.46, 0, 0.16, 0]], "7": [[0, 1, 0.62, 1, 0.2, 0]]}
## The boards of each gate over the road (17 px is a metre, as it is for the cars).
const GATES := [
	[{"x": -52.0, "w": 52.0, "h": 40.0, "say": ["STADIUM"], "arrows": 2}, {"x": 8.0, "w": 54.0, "h": 44.0, "say": ["SKY", "AIRPORT"], "plane": true, "exit": "EXIT 12"}],
	[{"x": -58.0, "w": 44.0, "h": 40.0, "say": ["CITY"], "road": "84", "arrows": 2}, {"x": 2.0, "w": 48.0, "h": 34.0, "say": ["BRIDGE"], "arrows": 1}, {"x": 57.0, "w": 48.0, "h": 42.0, "say": ["DOCKS"], "only": true, "exit": "EXIT 15"}],
	[{"x": 44.0, "w": 56.0, "h": 40.0, "say": ["OLD", "TOWN"], "only": true, "exit": "EXIT 21"}],
	[{"x": -48.0, "w": 54.0, "h": 44.0, "say": ["SKY", "AIRPORT"], "plane": true}, {"x": 46.0, "w": 46.0, "h": 40.0, "say": ["PARK"], "only": true, "exit": "EXIT 24"}],
	[{"x": -40.0, "w": 50.0, "h": 40.0, "say": ["MARKET"], "road": "91"}, {"x": 16.0, "w": 48.0, "h": 34.0, "say": ["CITY"], "arrows": 1}],
	[{"x": -50.0, "w": 56.0, "h": 40.0, "say": ["STATION"], "arrows": 2}, {"x": 12.0, "w": 46.0, "h": 42.0, "say": ["PARK"], "only": true, "exit": "EXIT 30"}],
	[{"x": 0.0, "w": 60.0, "h": 40.0, "say": ["STADIUM"], "road": "84", "arrows": 2}]]
const SIGN := 0.62  # (the small signs are drawn in a size of their own)

var under: Array = []  # for each point of the lap, what it is laid with
var zebras: Array = []  # where on the lap people cross
var gates_at: Array = []  # and where the green boards are
var paint := {}  # the mesh being made for each length of the lap: [points, uv, colours, triangles]


func _at(k: int) -> Vector2:
	return way[(k + way.size() * 2) % way.size()]


func _dir(k: int) -> Vector2:
	return (_at(k + 1) - _at(k - 1)).normalized()


## Which side of the road a bend turns to, along _dir().orthogonal().
func _hand(b: Array) -> float:
	return signf(_dir(int(b[0])).orthogonal().dot(_dir(int(b[1]) + 4)))


## The least straight it is within `m` points of k.
func _bend_near(k: int, m: int) -> float:
	var most := 0.0
	for e in range(-m, m + 1, 2):
		most = maxf(most, absf(_turn((k + e + way.size()) % way.size())))
	return most


func _quad(k: int, a: Vector2, b: Vector2, c: Vector2, d: Vector2, u0: float, u1: float, col: Color, col2: Color) -> void:
	var key := ((k + way.size()) % way.size()) / 48
	if not paint.has(key):
		paint[key] = [PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var m: Array = paint[key]
	var n: int = (m[0] as PackedVector2Array).size()
	m[0].append_array([a, b, c, d])
	m[1].append_array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)])
	m[2].append_array([col, col2, col2, col])
	m[3].append_array([n, n + 1, n + 2, n, n + 2, n + 3])


## A straight stroke of road paint from a to b.
func _bar(k: int, a: Vector2, b: Vector2, wide: float, col: Color) -> void:
	var v := (b - a).normalized().orthogonal() * wide * 0.5
	var u := rng.randf()
	_quad(k, a - v, b - v, b + v, a + v, u, u + a.distance_to(b) / 130.0, col, col)


## Lines and crossings, over the road's wash. They are let in and out where the surface under them changes.
func _road_paint() -> void:
	var n := way.size()
	under.resize(n)
	under.fill("")
	for s: Array in SURFACES:
		var a := near_way(s[1])
		var m := (near_way(s[2]) - a + n) % n
		for k in m + 1:
			under[(a + k) % n] = s[0]
	var k := 40
	while k < n - 60:  # where people cross: on a straight bit, never on the bridges
		if _bend_near(k, 10) < 0.3 and not under[k] in ["deck", "cobble"] and _at(k).y > LAND[1] + 150.0:
			zebras.append(k)
			k += 150
		else:
			k += 3
	var edge := PackedColorArray()
	var mid := PackedColorArray()
	var two := PackedFloat32Array()
	for q in n:  # (a colour for each point, smoothed along the lap)
		var e := Color(0, 0, 0, 0)
		var c := Color(0, 0, 0, 0)
		var t := 0.0
		for j in range(-6, 7):
			var kind: Array = PAINT[under[(q + j + n) % n]]
			var ce: Color = kind[0]
			e += Color(ce.r * ce.a, ce.g * ce.a, ce.b * ce.a, ce.a) / 13.0
			if kind[1] != "":
				var cm: Color = kind[2]
				c += cm / 13.0
				t += 1.0 / 13.0 if kind[1] == "two" else 0.0
		edge.append(Color(e.r / maxf(e.a, 0.01), e.g / maxf(e.a, 0.01), e.b / maxf(e.a, 0.01), e.a * 0.9))
		mid.append(Color(c.r / maxf(c.a, 0.01), c.g / maxf(c.a, 0.01), c.b / maxf(c.a, 0.01), c.a * 0.92))
		two.append(t)
	for q in n:
		var near := 99
		for z: int in zebras:
			near = mini(near, absi(q - z))
		if near <= 2 or q < 3 or q > n - 2:
			continue
		var a := way[q]
		var b := _at(q + 1)
		var va := _dir(q).orthogonal()
		var vb := _dir(q + 1).orthogonal()
		var u := q * 14.0 / 130.0
		for side: float in [-1.0, 1.0]:
			var ca := edge[q]
			var cb := edge[(q + 1) % n]
			if ca.a + cb.a > 0.02:
				_quad(q, a + va * side * (ROAD - 14.0), b + vb * side * (ROAD - 14.0), b + vb * side * (ROAD - 10.0), a + va * side * (ROAD - 10.0), u, u + 0.108, ca, cb)
		var ma := mid[q]
		var mb := mid[(q + 1) % n]
		if ma.a + mb.a < 0.02:
			continue
		if two[q] > 0.5:
			for off: float in [-4.5, 4.5]:
				_quad(q, a + va * (off - 2.0), b + vb * (off - 2.0), b + vb * (off + 2.0), a + va * (off + 2.0), u, u + 0.108, ma, mb)
		elif q % 8 < 3 or near == 5 or near == 4 or near == 3:
			_quad(q, a - va * 2.4, b - vb * 2.4, b + vb * 2.4, a + va * 2.4, u, u + 0.108, ma, mb)
	for z: int in zebras:
		var c := way[z]
		var u := _dir(z)
		var v := u.orthogonal()
		var x := -ROAD + 13.0
		while x < ROAD - 10.0:
			_bar(z, c - u * 23.0 + v * x, c + u * 23.0 + v * x, 11.0, Color(WHITE, 0.95))
			x += 20.6
		_bar(z, c - u * 42.0 - v * (ROAD - 10.0), c - u * 42.0 + v * (ROAD - 10.0), 6.0, Color(WHITE, 0.9))  # (where to stop)
	_paint_out()


## What has been put in `paint`, as drawings on the road.
func _paint_out() -> void:
	var tex: Texture2D = load("res://art/ink/road_paint.png")
	for key: int in paint:
		var m: Array = paint[key]
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m[0]
		arr[Mesh.ARRAY_TEX_UV] = m[1]
		arr[Mesh.ARRAY_COLOR] = m[2]
		arr[Mesh.ARRAY_INDEX] = m[3]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var node := MeshInstance2D.new()
		node.mesh = mesh
		node.texture = tex
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		g.world.add_child(node)
		g.world.move_child(node, g.road_layer.get_index())
		edges.append([node, _bounds(m[0])])
	paint = {}


## A point beside the lap where a sign may stand: on the pavement, not in the mouth of a street.
func _beside(k: int, side: float, off := 17.0) -> Vector2:
	var p := _at(k) + _dir(k).orthogonal() * side * (ROAD + off)
	return p if _off_road(p) or (p.y < BANK[0] - 30.0 and not on_lap(p)) else Vector2.INF


## A sign on a post, at its real size, upright and facing who drives along `u`. `draw` gets the board (_board()); hit,
## it goes flying.
func _sign(jobs: Array, p: Vector2, u: Vector2, high: float, draw: Callable) -> void:
	if p == Vector2.INF:
		return
	Kit.shadow(jobs, Ink._ob(p, Vector2.RIGHT, 1.6, 1.6), 22.0)
	Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 4.0, 4.0), high + 12.0, func(pen) -> void:
		var seen_back := u.dot(Ink.away) < 0.0
		if not seen_back:
			pen.upright(p, 0.0, high + 6.0, 1.3, pen.across)
		pen.bold = true
		draw.call(pen, _board(p - u * 1.5, u, high, SIGN))
		pen.bold = false
		if seen_back:
			pen.upright(p, 0.0, high + 6.0, 1.3, pen.across))
	(jobs[-1] as Array).append("loose")


## The right hand of who drives along u.
static func _right(u: Vector2) -> Vector2:
	return u.orthogonal() * signf(Ink.away.orthogonal().dot(Ink.across))


## An upright plane to draw on, its middle at p and `h` up: "at" says where its point x, y is ([on the ground, how
## high]), "side" which way it faces.
static func _board(p: Vector2, u: Vector2, h: float, size := 1.0) -> Dictionary:
	var v := _right(u)
	return {"at": func(x: float, y: float) -> Array: return [p + v * x * size, h + y * size], "side": (-u).angle(), "size": size}


## A flat shape on a board, plain grey metal from behind.
func _face(pen, on: Dictionary, corners: Array, col: Color, rim: Color, w := 1.5, back := true) -> void:
	var pts: Array = corners.map(func(c: Vector2) -> Array: return on["at"].call(c.x, c.y))
	for k in range(1, corners.size() - 1):
		for e: int in [0, k, k + 1]:
			var t := Vector2(0.1 + corners[e].x / 200.0, 0.1 + corners[e].y / 200.0)
			pen._corner(pts[e][0], pts[e][1], t, Ink.PLAIN, col, 0.0, on["side"])
		if back:
			for e: int in [0, k, k + 1]:
				pen._corner(pts[e][0], pts[e][1], Vector2(0.1, 0.1), Ink.PLAIN, Color(0.62, 0.65, 0.68), 0.0, wrapf(on["side"] + PI, -PI, PI))
	for k in corners.size():
		_mark(pen, on, corners[k], corners[(k + 1) % corners.size()], w, rim, back)


static func _round_(r: float, n := 14) -> Array:
	var out: Array = []
	for k in n:
		out.append(Vector2.from_angle(TAU * k / n) * r)
	return out


static func _oblong(x: float, y: float, w: float, h: float) -> Array:
	return [Vector2(x - w * 0.5, y - h * 0.5), Vector2(x + w * 0.5, y - h * 0.5), Vector2(x + w * 0.5, y + h * 0.5), Vector2(x - w * 0.5, y + h * 0.5)]


## A brush stroke on a board. `through`: seen from behind too (its rim).
func _mark(pen, on: Dictionary, a: Vector2, b: Vector2, w: float, col: Color, through := false) -> void:
	var d := (b - a).normalized() * w * 0.4
	var v := Vector2(-d.y, d.x) / 0.4 * 0.75 / float(on["size"])
	var pts: Array = [a - d - v, b + d - v, b + d + v, a - d + v].map(func(c: Vector2) -> Array: return on["at"].call(c.x, c.y))
	var band: float = pen.r.randi() % 4 * 0.25
	for twice in 2:  # (so that it is solid)
		pen.quad([pts[0][0], pts[1][0], pts[2][0], pts[3][0]], [pts[0][1], pts[1][1], pts[2][1], pts[3][1]],
			[Vector2(0.1, band), Vector2(0.9, band), Vector2(0.9, band + 0.25), Vector2(0.1, band + 0.25)], Ink.STROKE, col, [0.0, 0.0, 0.0, 0.0], pen.NO_SIDE if through else on["side"])


## Signs beside the lap: the zebras' blue signs, a limit on the straights, a warning before a bend.
func _signs() -> void:
	var n := way.size()
	var flip := signf(Ink.away.orthogonal().dot(Ink.across))
	for b: Array in bends:
		var jobs: Array = []
		var to := _hand(b) * flip  # (to the driver's right, or left)
		if int(b[1]) % 2 == 0:  # (a bend ahead)
			var k := int(b[0]) - 14
			_sign(jobs, _beside(k, -_hand(b)), _dir(k), 36.0, func(pen, on: Dictionary) -> void:
				_face(pen, on, [Vector2(-14, -10), Vector2(14, -10), Vector2(0, 14)], Color(1.0, 0.82, 0.2), Color(0.84, 0.16, 0.14), 1.5)
				_mark(pen, on, Vector2(0, -6), Vector2(0, 2), 1.2, PEN)
				_mark(pen, on, Vector2(0, 2), Vector2(4.0 * to, 6), 1.2, PEN))
		_put(jobs)
	for z: int in zebras:
		var jobs: Array = []
		for side: float in [-1.0, 1.0]:
			_sign(jobs, _beside(z - 3 * int(side), side), _dir(z), 36.0, func(pen, on: Dictionary) -> void:
				_face(pen, on, _oblong(0, 0, 24, 24), Color(0.1, 0.36, 0.76), PEN, 1.0)
				_face(pen, on, [Vector2(-8, -8), Vector2(8, -8), Vector2(0, 8)], WHITE, WHITE, 0.6, false)
				_mark(pen, on, Vector2(0, 3), Vector2(0, -2), 1.0, PEN)
				_mark(pen, on, Vector2(0, -2), Vector2(-3, -6), 0.9, PEN)
				_mark(pen, on, Vector2(0, -2), Vector2(3, -6), 0.9, PEN))
			var at := _beside(z + 2, side, 22.0)
			if at != Vector2.INF:
				person(at)
		_put(jobs)
	var k := 25
	while k < n - 20:
		var p := _beside(k, 1.0)
		if _bend_near(k, 6) < 0.25 and p != Vector2.INF and not zebras.any(func(z: int) -> bool: return absi(z - k) < 8):
			var jobs: Array = []
			_sign(jobs, p, _dir(k), 36.0, func(pen, on: Dictionary) -> void:
				_face(pen, on, _round_(13.0), WHITE, Color(0.84, 0.14, 0.12), 1.8)
				_letters(pen, on, "70", 11.0, Vector2.ZERO, PEN))
			_put(jobs)
			k += 170
		k += 4


## Words in brush strokes, their middle at `at` of the board.
func _letters(pen, on: Dictionary, text: String, size: float, at: Vector2, col: Color) -> void:
	var x := -(text.length() * 0.86 - 0.24) * 0.5
	for ch in text:
		for part: Array in STROKES.get(ch, []):
			for k in range(0, part.size() - 2, 2):
				_mark(pen, on, at + Vector2(x + float(part[k]), float(part[k + 1]) - 0.5) * size, at + Vector2(x + float(part[k + 2]), float(part[k + 3]) - 0.5) * size, size * 0.11 * float(on["size"]), col)
		x += 0.86


## The gates over the road with their green boards, in pipes as real ones are.
func _gates() -> void:
	var n := way.size()
	var k := 24
	var i := 0
	while k < n - 25 and i < GATES.size():
		var clear := _bend_near(k, 5) < 0.45 and _dir(k).dot(Ink.away) > 0.72 and _beside(k, -1.0) != Vector2.INF and _beside(k, 1.0) != Vector2.INF
		clear = clear and not zebras.any(func(z: int) -> bool: return absi(z - k) < 7)
		if clear:
			gates_at.append(k)
			_gate(k, GATES[i])
			i += 1
			k += 110
		k += 2


func _gate(k: int, boards: Array) -> void:
	var u := _dir(k)
	var v := _right(u)
	var c := _at(k)
	var half := ROAD + 15.0
	# (nobody stands where the boards would be in front of them: people are drawn over all that stands)
	g.crowd.people = g.crowd.people.filter(func(o: Dictionary) -> bool:
		var to: Vector2 = o["p"] - c
		return absf(to.dot(Ink.across)) > half + 25.0 or to.dot(Ink.away) < 10.0 or to.dot(Ink.away) > 110.0)
	var jobs: Array = []
	var grey := Color(0.6, 0.63, 0.67)
	var low := 96.0  # (5.6 m over the road)
	var top := 114.0
	var deep := 7.0
	Kit.shadow(jobs, Ink._ob(c, v, half, 2.0), 60.0)
	Kit.stand(jobs, Ink._ob(c - v * half, v, 4.0, 4.0), 135.0, func(pen) -> void:
		pen.bold = true
		for w: float in [deep, 0.0]:  # the frame: a pipe at each of its corners, and the thin ones between them
			for q in 14:
				var a := c + u * w + v * lerpf(-half, half, q / 14.0)
				var b := c + u * w + v * lerpf(-half, half, (q + 1) / 14.0)
				_pipe(pen, a, b, low if q % 2 == 0 else top, top if q % 2 == 0 else low, 1.5)
			for h: float in [low, top]:
				_pipe(pen, c + u * w - v * half, c + u * w + v * half, h, h, 3.0)
		for q in 8:
			var a := c + v * lerpf(-half, half, q / 7.0)
			_pipe(pen, a, a + u * deep, top, top, 1.5)
		for e: float in [-1.0, 1.0]:  # a pipe at each side, on its foot
			var a := c + u * deep * 0.5 + v * half * e
			pen.box(Ink._ob(a, v, 5.0, 5.0), 0.0, 4.0, Ink.PLAIN, grey, grey, 1.0)
			_pipe(pen, a, a, 4.0, 122.0, 5.0)
		for b: Dictionary in boards:
			_hang(pen, c - u * 2.5, u, v, b)
		pen.bold = false)
	g.roadside.add(Ink._ob(c + v * half, v, 4.0, 4.0), 110.0, INF)
	_put(jobs)


## A pipe of grey metal, `w` thick as it is seen: dark edges, light down its middle.
func _pipe(pen, a: Vector2, b: Vector2, ha: float, hb: float, w: float) -> void:
	var e: Vector2 = (b - a)
	var s := Vector2(e.dot(Ink.across), e.dot(Ink.away) * Ink.lean.y + (hb - ha) * Ink.lean.x)  # (along it on the screen)
	var n := s.orthogonal().normalized()
	for part: Array in [[w * 0.5 + 0.7, PEN], [w * 0.5, Color(0.56, 0.59, 0.64)], [w * 0.2, Color(0.84, 0.86, 0.88)]]:
		var o: Vector2 = (Ink.across * n.x + Ink.away * n.y / maxf(Ink.lean.y, 0.5)) * float(part[0])
		pen.quad([a - o, b - o, b + o, a + o], [ha, hb, hb, ha], [Vector2(0.1, 0.1), Vector2(0.3, 0.1), Vector2(0.3, 0.12), Vector2(0.1, 0.12)], Ink.PLAIN, part[1], [0.0, 0.0, 0.0, 0.0])


## One green board: "x" along the gate, "w" and "h" its size, "say" its lines, and what else is on it.
func _hang(pen, p: Vector2, u: Vector2, v: Vector2, b: Dictionary) -> void:
	var w: float = b["w"]
	var h: float = b["h"]
	var on := _board(p + v * float(b["x"]), u, 105.0)
	if b.has("exit"):  # its number, on a small board of its own on top
		_face(pen, on, _oblong(w * 0.5 - 13.0, h * 0.5 + 5.0, 26.0, 9.0), GREEN, WHITE, 0.6)
		_letters(pen, on, b["exit"], 5.0, Vector2(w * 0.5 - 13.0, h * 0.5 + 5.0), WHITE)
	_face(pen, on, _oblong(0, 0, w, h), GREEN, WHITE, 0.9)
	var mid := 0.0
	if b.has("only"):  # the yellow foot of a lane that leaves
		_face(pen, on, _oblong(0, -h * 0.5 + 6.0, w - 1.5, 11.0), YELLOW, PEN, 0.5, false)
		_lane(pen, on, Vector2(0, -h * 0.5 + 6.0), PEN)
		for e: float in [-1.0, 1.0]:
			_letters(pen, on, "EXIT" if e < 0.0 else "ONLY", 4.6, Vector2(e * w * 0.29, -h * 0.5 + 6.0), PEN)
		mid = 5.5
	elif b.get("arrows", 0) > 0:
		for q: int in b["arrows"]:
			_lane(pen, on, Vector2((q - (b["arrows"] - 1) * 0.5) * w * 0.55, -h * 0.5 + 7.0), WHITE)
		mid = 5.0
	var left := 0.0
	if b.has("road"):  # the road's number on its shield
		var s := Vector2(0.0, h * 0.5 - 9.0)
		_face(pen, on, [s + Vector2(-6, 5), s + Vector2(-6, -1), s + Vector2(0, -6.5), s + Vector2(6, -1), s + Vector2(6, 5)], Color(0.12, 0.3, 0.66), WHITE, 0.7, false)
		_mark(pen, on, s + Vector2(-5, 4), s + Vector2(5, 4), 1.3, Color(0.8, 0.16, 0.16))
		_letters(pen, on, b["road"], 5.0, s + Vector2(0, -0.6), WHITE)
		mid -= 6.0
	if b.has("plane"):
		var s := Vector2(-w * 0.5 + 10.0, 0.0)
		_face(pen, on, _oblong(s.x, s.y, 14.0, 18.0), WHITE, WHITE, 0.5, false)
		var blue := Color(0.1, 0.34, 0.74)
		_mark(pen, on, s + Vector2(0, -6), s + Vector2(0, 6.5), 1.6, blue)
		for e: float in [-1.0, 1.0]:
			_mark(pen, on, s + Vector2(0, 2), s + Vector2(5.5 * e, -2), 1.3, blue)
			_mark(pen, on, s + Vector2(0, -5), s + Vector2(2.5 * e, -6.5), 1.0, blue)
		left = 8.0
	var say: Array = b["say"]
	for q in say.size():
		var text: String = say[q]
		var size := minf(8.0, (w - 7.0 - left * 2.0) / (text.length() * 0.86 - 0.24))
		_letters(pen, on, text, size, Vector2(left, mid + ((say.size() - 1) * 0.5 - q) * 10.0), WHITE)


func _lane(pen, on: Dictionary, at: Vector2, col: Color) -> void:
	_mark(pen, on, at + Vector2(0, 4), at + Vector2(0, -2), 1.2, col)
	_mark(pen, on, at + Vector2(-3, 0), at + Vector2(0, -3.5), 1.2, col)
	_mark(pen, on, at + Vector2(3, 0), at + Vector2(0, -3.5), 1.2, col)


# ---------------------------------------------------------------- the river

func _river() -> void:
	var w := ROAD + 9.0  # (no water is painted where the bridges lie)
	for e2: Array in [[-900.0, 100.0], [100.0, 1100.0], [1100.0, BRIDGES[0] - w], [BRIDGES[0] + w, BRIDGES[1] - w], [BRIDGES[1] + w, 4500.0], [4500.0, 5600.0], [5600.0, 6900.0]]:
		var x0: float = e2[0]
		var x1: float = e2[1]
		var jobs: Array = []
		var sea := _box(x0, BANK[0], x1, BANK[1])
		Kit3.water(jobs, sea, rng)
		Kit3.waves(jobs, [sea], Rect2(sea[0], sea[2] - sea[0]), rng)
		for e: Array in [[BANK[1], Vector2.UP], [BANK[0], Vector2.DOWN]]:
			var edge := PackedVector2Array()
			var outs: Array = []
			for q in int((x1 - x0) / 15.8) + 1:
				edge.append(Vector2(x0 + q * 15.8, e[0]))
				outs.append(e[1])
			Kit3.quay_edge(jobs, edge, outs, rng)
		_put(jobs)
	var jobs: Array = []
	for s: Array in [[560.0, 400.0, 1.0], [1680.0, 360.0, -1.0]]:  # two ships being worked
		var c := Vector2(s[0], BANK[1] - 12.0 - s[1] * 0.075)
		Kit3.ship(jobs, c, Vector2.RIGHT * s[2], s[1], s[1] * 0.15, rng, Vector2(s[0], BANK[1]))
		for k in 3:
			Kit3.quay_crane(jobs, Vector2(s[0] + (k - 1) * s[1] * 0.28, BANK[1] + 6.0), Vector2.RIGHT, Vector2.UP, s[1] * 0.15 + 34.0, rng)
		_put(jobs)
		jobs = []
	jobs = []
	for x: float in [4150.0, 5300.0]:
		for spot: Array in Kit3.pier(jobs, Vector2(x, BANK[1]), Vector2.UP, 150.0, rng):
			Kit3.boat(jobs, spot[0] + Vector2(signf(spot[0].x - x) * 6.0, 0.0), Vector2.UP, rng, false)
	for k in 6:
		Kit3.boat(jobs, Vector2([2900.0, 3900.0, 4700.0, 5700.0, 1200.0, 200.0][k], rng.randf_range(160.0, 420.0)), Vector2.RIGHT.rotated(rng.randf_range(-0.3, 0.3)), rng, true)
	_put(jobs, true)
	# over there: woods and fields, a farm, and the road round to the other bridge
	for k in 14:
		var x0 := -700.0 + k * 520.0
		for row in 2:
			var y1 := 10.0 - row * 330.0
			jobs = []
			var f := _frame(x0 + 4.0, y1 - 322.0, x0 + 512.0, y1)
			var free := true
			for q in 9:
				free = free and off_lap(Vector2(lerpf(x0, x0 + 516.0, (q % 3) / 2.0), lerpf(y1 - 322.0, y1, (q / 3) / 2.0))) > ROAD + 60.0
			if free:
				match (k + row * 2) % 4:
					0: Kit2.forest(jobs, f, rng)
					1, 3: Kit3.farmland(jobs, f, rng, false)
					2: Kit3.farmland(jobs, f, rng, true)
			else:
				for q in 16:
					var at := Vector2(rng.randf_range(x0, x0 + 516.0), rng.randf_range(y1 - 322.0, y1))
					if off_lap(at) > ROAD + 40.0:
						Kit.tree(jobs, at, rng.randf_range(12, 19), rng)
			_put(jobs)
	var loop := PackedVector2Array()
	for p in _even(way):
		if p.y < LAND[1] + 30.0:
			loop.append(p)
	jobs = []
	_as_road(loop, ROAD * 2.0, func(n: int) -> void:
		st._details(jobs, 0, n, _calm())
		_edge())
	_put(jobs, true)
	for x: float in BRIDGES:
		_bridge(x)


func _bridge(x: float) -> void:
	var jobs: Array = []
	var red := Color(0.88, 0.36, 0.3)
	Kit.shadow(jobs, _box(x + ROAD + 9.0, BANK[0], x + ROAD + 12.0, BANK[1]), 26.0)
	for e: float in [-1.0, 1.0]:
		for k in 7:
			var a := Vector2(x + e * (ROAD + 9.0), BANK[0] - 20.0 + k * 97.0)
			var b := a + Vector2(0.0, 97.0)
			Kit.stand(jobs, PackedVector2Array([a - Vector2(3, 0), b - Vector2(3, 0), b + Vector2(3, 0), a + Vector2(3, 0)]), 16.0, func(pen) -> void: pen.fence(a, b, 16.0, 24.0, 2, red.darkened(0.15)))
			(jobs[-1] as Array).append("rail")
	for y: float in [200.0, 560.0]:  # a gate of two legs, the cables hanging from it
		Kit.stand(jobs, _box(x - ROAD - 22.0, y - 9.0, x - ROAD - 4.0, y + 9.0), 170.0, func(pen) -> void:
			for e: float in [-1.0, 1.0]:
				pen.box(Ink._ob(Vector2(x + e * (ROAD + 14.0), y), Vector2.RIGHT, 9.0, 9.0), 0.0, 170.0, Ink.PLAIN, red, red.lightened(0.15), 2.2)
				var line := PackedVector2Array()
				var hs: Array = []
				for k in 21:
					var t := k / 20.0 * 2.0 - 1.0
					line.append(Vector2(x + e * (ROAD + 12.0), y + t * 180.0))
					hs.append(18.0 + 150.0 * pow(1.0 - absf(t), 2.0))
				pen.trace(line, hs, 2.2, red.darkened(0.25))
				for k in range(2, 19, 2):
					pen.upright(line[k], 14.0, hs[k], 0.7, pen.across, pen.NO_SIDE, red.darkened(0.25))
			pen.box(_box(x - ROAD - 14.0, y - 6.0, x + ROAD + 14.0, y + 6.0), 132.0, 148.0, Ink.PLAIN, red, red.lightened(0.15), 2.0))
		g.roadside.add(_box(x + ROAD + 4.0, y - 9.0, x + ROAD + 22.0, y + 9.0), 170.0, INF)
		for e: float in [-1.0, 1.0]:
			Kit.shine(Vector2(x + e * (ROAD + 14.0), y), 172.0, Color(1.0, 0.2, 0.14), 46.0, "blink")
	for k in 8:  # lamps, one side and the other
		var e := 1.0 if k % 2 == 0 else -1.0
		Kit.lamp(jobs, Vector2(x + e * (ROAD + 9.0), BANK[0] + 25.0 + k * 84.0), Vector2(-e, 0.0), rng)
		Kit.shine(Vector2(x - e * ROAD * 0.2, BANK[0] + 25.0 + k * 84.0), 0.0, Color(0.62, 0.52, 0.36), 125.0, "pool")
	_put(jobs)


# ---------------------------------------------------------------- round it, and the lap

## Outside the city: houses, woods and fields, so that it goes over into the country.
func _outside() -> void:
	var lots: Array = []
	for k in 14:
		lots.append([LAND[0] - 100.0 + k * 480.0, LAND[3] + 50.0, LAND[0] - 100.0 + (k + 1) * 480.0, LAND[3] + 380.0, k])
	for k in 15:
		lots.append([LAND[0] - 420.0, 760.0 + k * 300.0, LAND[0] - 50.0, 760.0 + (k + 1) * 300.0, k + 1])
		lots.append([LAND[2] + 50.0, 760.0 + k * 300.0, LAND[2] + 420.0, 760.0 + (k + 1) * 300.0, k + 2])
	for q: Array in lots:
		var jobs: Array = []
		var f := _frame(q[0] + 4.0, q[1] + 4.0, q[2] - 4.0, q[3] - 4.0)
		match int(q[4]) % 4:
			0, 2: Kit2.forest(jobs, f, rng)
			1: Kit3.farmland(jobs, f, rng, false)
			3:
				for e in 2:
					Kit4.homes(jobs, _frame(lerpf(q[0], q[2], e * 0.5) + 3.0, q[1] + 6.0, lerpf(q[0], q[2], e * 0.5 + 0.5) - 3.0, q[3] - 6.0), rng)
		_put(jobs)


## Where the world ends: the river's banks, and a hedge round the city.
func _round_it() -> void:
	var wall := func(x0: float, y0: float, x1: float, y1: float) -> void: g.roadside.add(_box(x0, y0, x1, y1), 14.0, INF)
	var o := ROAD + 14.0
	for y: Array in [[BANK[1] - 30.0, BANK[1] + 2.0], [BANK[0] - 2.0, BANK[0] + 30.0]]:
		for e: Array in [[-900.0, BRIDGES[0] - o], [BRIDGES[0] + o, BRIDGES[1] - o], [BRIDGES[1] + o, 6900.0]]:
			wall.call(e[0], y[0], e[1], y[1])
	wall.call(LAND[0] - 210.0, -1300.0, LAND[0] - 8.0, LAND[3] + 210.0)
	wall.call(LAND[2] + 8.0, -1300.0, LAND[2] + 210.0, LAND[3] + 210.0)
	wall.call(LAND[0] - 210.0, LAND[3] + 8.0, LAND[2] + 210.0, LAND[3] + 210.0)
	wall.call(-900.0, -1300.0, 6900.0, -760.0)
	for s: Array in [[Vector2(LAND[0] - 14.0, 720), Vector2(LAND[0] - 14.0, LAND[3] + 14.0)], [Vector2(LAND[2] + 14.0, 720), Vector2(LAND[2] + 14.0, LAND[3] + 14.0)], [Vector2(LAND[0] - 14.0, LAND[3] + 14.0), Vector2(LAND[2] + 14.0, LAND[3] + 14.0)]]:
		var jobs: Array = []
		for c: Array in Kit.cut(s[0], s[1], 90.0):
			Kit.stand(jobs, Ink._ob((c[0] + c[1]) * 0.5, (c[1] - c[0]).normalized(), 45.0, 6.0), 12.0, func(pen) -> void: pen.hedge(c[0], c[1], 11.0, 12.0, Kit.LEAVES[1]))
		_put(jobs)


## The line under its banner. (Where to go is the arrow's to say: city_map.gd.)
func _lap_paint() -> void:
	var jobs: Array = []
	var line := way[0]
	var sq := ROAD / 7.0
	for r in 2:
		for c in 14:
			if (r + c) % 2 == 0:
				jobs.append(["fill", _box(line.x - ROAD + c * sq, line.y + r * sq, line.x - ROAD + (c + 1) * sq, line.y + (r + 1) * sq), Color(PEN, 0.9)])
	var a := line + Vector2(-ROAD - 12.0, 0.0)
	var b := line + Vector2(ROAD + 12.0, 0.0)
	Kit.stand(jobs, Ink._ob(a, Vector2.RIGHT, 5.0, 5.0), 100.0, func(pen) -> void:
		for q: Vector2 in [a, b]:
			pen.upright(q, 0.0, 98.0, 2.6, pen.across)
		pen.box(_box(a.x, a.y - 2.0, b.x, b.y + 2.0), 74.0, 96.0, Ink.PLAIN, Color(0.86, 0.24, 0.22), Color(0.86, 0.24, 0.22), 2.0))
	_put(jobs)
