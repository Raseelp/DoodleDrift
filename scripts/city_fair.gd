extends RefCounted
## The match-day fair beside the road before the stadium (city_land.gd _match_day): where the football crowd goes before the match.
## A meadow with paths; the big wheel, the flying chairs and the dodgems turn (turn, called by city_map.gd), all else stands still.
## Its own random numbers, so that the rest of the city stays as it is.

const Kit = preload("res://scripts/street_kit.gd")
const Ink = preload("res://scripts/ink.gd")
const Cars = preload("res://scripts/traffic_kit.gd")

const X0 := 4818.0  # its ground, up to the car park
const Y0 := 4264.0
const X1 := 5618.0
const Y1 := 5046.0
const GATE := Vector2(4836, 4500)
const MID := Vector2(5070, 4500)  # the round place in the middle, the flying chairs on it
const WHEEL := Vector2(5068, 4326)
const HUB := 112.0  # the big wheel's middle, and how big it is
const REACH := 100.0
const TOWER := Vector2(4888, 4340)
const CASTLE := Vector2(4912, 4672)
const DODGEMS := Vector2(5150, 4745)
const RINK := 86.0
const TENT := Vector2(5400, 4430)
const DUCKS := Vector2(4895, 4850)

const WHITE := Color(0.975, 0.97, 0.95)
const RED := Color(0.86, 0.27, 0.24)
const BLUE := Color(0.3, 0.5, 0.8)
const NAVY := Color(0.13, 0.2, 0.36)
const GOLD := Color(0.96, 0.76, 0.26)
const TEAL := Color(0.3, 0.62, 0.62)
const ROSE := Color(0.95, 0.6, 0.68)
const LEAF := Color(0.5, 0.72, 0.4)
const PATH := Color(0.95, 0.88, 0.74, 1.0)
const BULB := Color(1.0, 0.86, 0.36)
const PLUM := Color(0.5, 0.38, 0.68)

const NEAR := 1500.0  # further from the car than this nothing here turns

var land: RefCounted  # city_land.gd, while it is being laid out (build)
var strokes := {}  # its letters
var g: Node
var rng := RandomNumberGenerator.new()
var wheel: ShaderMaterial  # the big wheel's own: it turns in the shader
var spins: Array = []  # what turns flat: [its node, how fast]


func _init(city: RefCounted) -> void:
	land = city
	g = city.g
	strokes = city.STROKES
	rng.seed = 11


## Every frame, by the game's own clock (it stands still in a pause).
func turn(clock: float, from: Vector2) -> void:
	if from.distance_squared_to(MID) > NEAR * NEAR:
		return
	if wheel != null:
		wheel.set_shader_parameter("go", fposmod(clock * 0.2, TAU))
		for n: String in ["car_at", "open", "night"]:  # (its material is a copy: what the buildings' is told, it is told too)
			var now: Variant = g.towers.mat.get_shader_parameter(n)
			if now != null:
				wheel.set_shader_parameter(n, now)
	for s: Array in spins:
		if is_instance_valid(s[0]):
			(s[0] as Node2D).rotation = wrapf(clock * float(s[1]), -PI, PI)


# ---------------------------------------------------------------- the ground, and all that stands

func build() -> void:
	var jobs: Array = []
	_ground(jobs)
	_gate(jobs)
	_edge(jobs)
	_food(jobs)
	_castle(jobs)
	_duck_pond(jobs)
	_rink(jobs)
	_picnic(jobs)
	_people()
	land._put(jobs, true)
	land._towers(_helter)
	land._towers(_wheel_up)
	land._towers(_tent)
	land._towers(_chairs)
	land._towers(_cars)
	land._towers(_strings)
	_lamps()
	land = null  # (each would hold the other for ever)


## Takes the street's trees out from behind the big wheel. (What turns is drawn before what stands still: towers.gd _order_cells. So
## they would be seen through it on its near side.)
func clear(jobs: Array) -> void:
	var hub := WHEEL + Ink.away * HUB * Ink.lean.y
	var kept: Array = []
	for jb: Array in jobs:
		if jb[0] == "prop" and hub.distance_to(jb[1]) < REACH + 40.0:
			if not kept.is_empty() and kept[-1][0] == "disc" and (jb[1] as Vector2).distance_to(kept[-1][1]) < 20.0:  # (its shadow)
				kept.pop_back()
			continue
		kept.append(jb)
	jobs.assign(kept)


func _path(jobs: Array, a: Vector2, b: Vector2, half: float) -> void:
	var v := (b - a).normalized().orthogonal() * half
	jobs.append(["fill", PackedVector2Array([a + v, b + v, b - v, a - v]), PATH])


func _ground(jobs: Array) -> void:
	var pen_ := Color(Kit.PENCIL, 0.55)
	jobs.append(["fill", land._box(X0, Y0, X1, Y1), Color(0.6, 0.79, 0.46, 0.42)])
	for k in 46:  # the grass, darker and lighter by patches
		var at := Vector2(rng.randf_range(X0 + 40, X1 - 40), rng.randf_range(Y0 + 40, Y1 - 40))
		jobs.append(["disc", at, rng.randf_range(16.0, 38.0), [Color(0.5, 0.72, 0.38, 0.16), Color(0.84, 0.9, 0.5, 0.2)][k % 2]])
	for e: Array in [[GATE - Vector2(18, 0), MID, 34.0], [MID, Vector2(WHEEL.x, WHEEL.y + 26.0), 24.0], [MID, Vector2(TENT.x - 6.0, 4540), 24.0], [MID, DODGEMS, 24.0],
			[Vector2(4905, 4510), Vector2(4905, 4850), 22.0], [Vector2(4905, 4490), TOWER + Vector2(8, 20), 20.0], [DODGEMS, Vector2(5420, 4790), 18.0], [Vector2(5394, 4540), Vector2(5420, 4790), 18.0]]:
		_path(jobs, e[0], e[1], e[2])
	jobs.append(["disc", Vector2(5394, 4540), 40.0, PATH])
	jobs.append(["disc", Vector2(5420, 4790), 42.0, PATH])
	jobs.append(["disc", DUCKS + Vector2(56, 0), 58.0, PATH])
	jobs.append(["disc", Vector2(WHEEL.x, WHEEL.y + 34.0), 52.0, PATH])
	jobs.append(["disc", MID, 124.0, PATH])
	jobs.append(["ring", MID, 124.0, 1.5, pen_])
	jobs.append(["ring", MID, 112.0, 1.0, Color(Kit.PENCIL, 0.3)])
	for e: Array in [[TOWER, 16.0, 26.0], [TENT, 22.0, 92.0], [MID, 22.0, 42.0]]:
		jobs.append(["disc", e[0] + Kit.SUN * float(e[1]), e[2], Color(0.12, 0.12, 0.16, 0.13)])
	for k in 24:  # coloured stones round it
		jobs.append(["disc", MID + Vector2.from_angle(k * TAU / 24.0) * 118.0, 3.2, Color([RED, GOLD, BLUE, WHITE][k % 4], 0.85)])
	for k in 60:  # what the crowd let fall: paper on the paths
		var at := Vector2(rng.randf_range(4850, 5300), rng.randf_range(4400, 4620))
		if at.distance_to(MID) < 116.0 or absf(at.y - 4500.0) < 30.0 and at.x < 5000.0:
			jobs.append(["disc", at, 1.5, Color([RED, GOLD, BLUE, ROSE, TEAL][k % 5], 0.8)])
	jobs.append(["poly_c", PackedVector2Array([Vector2(X0, Y0), Vector2(X1, Y0), Vector2(X1, Y1), Vector2(X0, Y1), Vector2(X0, Y0)]), 1.5, pen_])


## Two striped posts and the board over the way in, to be read from the road.
func _gate(jobs: Array) -> void:
	for e: float in [-60.0, 60.0]:
		var at := GATE + Vector2(0, e)
		jobs.append(["disc", at + Kit.SUN * 9.0, 11.0, Color(0.12, 0.12, 0.16, 0.13)])
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 9.0, 9.0), 92.0, func(pen) -> void:
			for k in 6:
				pen.drum(at, 9.0, k * 12.0, (k + 1) * 12.0, RED if k % 2 == 0 else WHITE, WHITE, -pen.away, 1.4)
			_cone(pen, at, 12.0, 72.0, 92.0, GOLD, RED, 8))
	Kit.stand(jobs, Ink._ob(GATE, Vector2.RIGHT, 3.0, 53.0), 78.0, func(pen) -> void:
		pen.level_at(46.0)
		pen.small_box(Ink._ob(GATE, Vector2.RIGHT, 3.0, 54.0), 0.0, 26.0, Ink.PLAIN, NAVY, GOLD, 1.8)
		pen.level_at(0.0)
		var x := GATE.x - 3.8
		_flat(pen, Vector2(x, GATE.y - 52), Vector2(x, GATE.y + 52), 47.0, 71.0, NAVY)
		_say(pen, "FUN FAIR", Vector2(x - 0.7, GATE.y), Vector2.DOWN, 59.0, 14.6, WHITE, Ink._lamp_of(WHITE))
		for k in 9:
			_bulb(pen, Vector2(GATE.x, GATE.y - 48.0 + k * 12.0), 75.0, 2.4))


## Along the road: a clipped hedge, beds of flowers behind it, a tree here and there.
func _edge(jobs: Array) -> void:
	for run: Array in [[Y0 + 10.0, 4430.0], [4572.0, Y1 - 12.0]]:
		for c: Array in Kit.cut(Vector2(X0 + 10.0, run[0]), Vector2(X0 + 10.0, run[1]), 46.0):
			Kit.stand(jobs, Ink._ob((c[0] + c[1]) * 0.5, Vector2.RIGHT, 6.0, (c[0] as Vector2).distance_to(c[1]) * 0.5), 12.0, func(pen) -> void: pen.hedge(c[0], c[1], 11.0, 12.0, Color(0.42, 0.64, 0.34)))
	var beds := [Vector2(4866, 4432), Vector2(4866, 4570), Vector2(4852, 4770), Vector2(5010, 4915), Vector2(5236, 4350), Vector2(5205, 4600)]
	for b: int in beds.size():
		var c: Vector2 = beds[b]
		var wide := 24.0 if b < 2 else 30.0
		jobs.append(["fill", _oval(c, wide, 13.0), Color(0.44, 0.62, 0.32, 0.8)])
		jobs.append(["poly_c", _oval(c, wide, 13.0, true), 1.3, Color(Kit.PENCIL, 0.7)])
		for k in 22:
			var at := c + Vector2.from_angle(k * 2.4) * Vector2(wide - 4.0, 9.5) * sqrt((k + 0.5) / 22.0)
			jobs.append(["disc", at, 2.5, [[RED, GOLD], [ROSE, WHITE], [PLUM, GOLD], [RED, WHITE], [ROSE, PLUM], [GOLD, WHITE]][b][k % 2]])
	for e: Array in [[4856, 4290, 15], [4850, 4992, 16], [4972, 5002, 14], [5060, 4870, 15], [4900, 4950, 14], [5262, 4650, 13], [5296, 4352, 13], [5520, 4310, 17], [5570, 4400, 14], [5540, 4560, 16],
			[5585, 4680, 14], [5120, 4960, 17], [5230, 5000, 14], [5330, 4940, 16], [5470, 4980, 17], [5570, 4900, 15], [5290, 4890, 12], [5590, 5010, 13]]:
		Kit.tree(jobs, Vector2(e[0], e[1]), float(e[2]), rng)


## Something to eat: hot dogs, candy floss, popcorn, each its own hut; and the tickets.
func _food(jobs: Array) -> void:
	var a := Vector2(4952, 4431)
	_shade(jobs, a, 32.0, 17.0)
	Kit.stand(jobs, Ink._ob(a, Vector2.RIGHT, 32.0, 24.0), 60.0, func(pen) -> void:
		pen.small_box(Ink._ob(a, Vector2.RIGHT, 30.0, 15.0), 0.0, 30.0, Ink.PLAIN, GOLD, WHITE, 1.8)
		_flat(pen, a + Vector2(-25, 15.6), a + Vector2(25, 15.6), 12.0, 25.0, Color(0.42, 0.26, 0.2))
		_awning(pen, a + Vector2(-32, 15), a + Vector2(32, 15), 13.0, 33.0, 25.0, RED, WHITE)
		pen.barrel(Ink._ob(a + Vector2(0, -3), Vector2.RIGHT, 24.0, 6.5), 31.0, 7.0, Color(0.9, 0.66, 0.36), 1.4)  # the hot dog on its roof
		pen.barrel(Ink._ob(a + Vector2(0, -3), Vector2.RIGHT, 28.0, 3.4), 36.0, 6.0, Color(0.8, 0.34, 0.24), 1.3)
		var drip := PackedVector2Array()
		for k in 13:
			drip.append(a + Vector2(-22 + k * 3.7, -3 + (1.7 if k % 2 == 0 else -1.7)))
		pen.trace(drip, [43.0], 1.5, GOLD))
	var b := Vector2(4968, 4584)
	_shade(jobs, b, 17.0, 17.0)
	Kit.stand(jobs, Ink._ob(b, Vector2.RIGHT, 18.0, 18.0), 74.0, func(pen) -> void:
		pen.drum(b, 17.0, 0.0, 12.0, TEAL, WHITE, -pen.away, 1.8)
		for k in 4:
			pen.upright(b + Vector2.from_angle(k * TAU / 4.0 + 0.3) * 14.0, 12.0, 32.0, 1.2, pen.across)
		_cone(pen, b, 23.0, 32.0, 46.0, ROSE, WHITE, 12)
		pen.upright(b, 44.0, 52.0, 1.6, pen.across, Ink.NO_SIDE, Color(0.8, 0.62, 0.4))
		for s: Array in [[8.0, 51.0, 56.0], [11.0, 56.0, 63.0], [8.5, 63.0, 69.0]]:  # the candy floss
			pen.drum(b, s[0], s[1], s[2], ROSE, Color(0.98, 0.76, 0.82), -pen.away, 1.2))
	var c := Vector2(5232, 4462)
	_shade(jobs, c, 20.0, 15.0)
	Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 20.0, 20.0), 56.0, func(pen) -> void:
		for k in 6:
			pen.small_box(Ink._ob(c + Vector2(-15 + k * 6.0, 0), Vector2.RIGHT, 3.1, 14.0), 0.0, 28.0, Ink.PLAIN, RED if k % 2 == 0 else WHITE, WHITE, 1.0)
		_flat(pen, c + Vector2(-14, 14.7), c + Vector2(14, 14.7), 12.0, 23.0, NAVY)
		for k in 26:  # the popcorn, heaped
			var u := Vector2.from_angle(k * 2.4) * sqrt(k / 26.0) * 13.0
			_blob(pen, c + u, 31.0 + 15.0 * (1.0 - u.length() / 13.0), 4.2, Color(0.99, 0.93, 0.7) if k % 3 != 0 else GOLD))
	var t := Vector2(4888, 4452)  # the tickets, just inside
	_shade(jobs, t, 12.0, 11.0)
	Kit.stand(jobs, Ink._ob(t, Vector2.RIGHT, 13.0, 12.0), 48.0, func(pen) -> void:
		pen.small_box(Ink._ob(t, Vector2.RIGHT, 11.0, 10.0), 0.0, 30.0, Ink.PLAIN, PLUM, WHITE, 1.6)
		_flat(pen, t + Vector2(-7, 10.6), t + Vector2(7, 10.6), 13.0, 25.0, Color(0.99, 0.87, 0.52), Ink.NO_SIDE, Ink._lamp_of(BULB))
		_flat(pen, t + Vector2(-11.6, -6), t + Vector2(-11.6, 6), 13.0, 25.0, Color(0.99, 0.87, 0.52), Ink.NO_SIDE, Ink._lamp_of(BULB))
		_cone(pen, t, 17.0, 30.0, 47.0, GOLD, PLUM, 8))
	var s := Vector2(4934, 4540)  # the balloon man's cart
	Kit.stand(jobs, Ink._ob(s, Vector2.RIGHT, 7.0, 6.0), 76.0, func(pen) -> void:
		pen.small_box(Ink._ob(s, Vector2.RIGHT, 7.0, 5.0), 3.0, 13.0, Ink.PLAIN, BLUE, WHITE, 1.2)
		for k in 9:
			var q: Vector2 = s + pen.across * (((k % 3) - 1) * 10.0 + (k / 3 % 2) * 4.0)
			var h := 44.0 + (k / 3) * 11.0 + (k % 3) * 3.0
			pen.stroke(s, q, 13.0, h - 6.0, pen.across * 0.5, 0.0)
			_blob(pen, q, h, 6.4, Ink.INK)
			_blob(pen, q, h, 5.6, [RED, GOLD, BLUE, ROSE, LEAF, WHITE, PLUM, TEAL, RED][k]))


## The bouncing castle, in blue-green and rose, its slide to the south.
func _castle(jobs: Array) -> void:
	var c := CASTLE + Vector2(70, 0)
	_shade(jobs, c, 46.0, 38.0)
	Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 46.0, 40.0), 58.0, func(pen) -> void:
		pen.small_box(Ink._ob(c, Vector2.RIGHT, 46.0, 38.0), 0.0, 11.0, Ink.PLAIN, TEAL, ROSE, 2.0)
		for e: Vector2 in [Vector2(38, -30), Vector2(-38, -30)]:
			_keep(pen, c + e, 44.0)
		for k in 6:
			pen.small_box(Ink._ob(c + Vector2(-27 + k * 11, -32), Vector2.RIGHT, 5.6, 5.0), 11.0, 27.0 + (6.0 if k % 2 == 0 else 0.0), Ink.PLAIN, WHITE if k % 2 == 0 else TEAL, WHITE, 1.2)
		pen.small_box(Ink._ob(c + Vector2(-41, 2), Vector2.RIGHT, 4.0, 26.0), 11.0, 21.0, Ink.PLAIN, TEAL, WHITE, 1.3)
		pen.small_box(Ink._ob(c + Vector2(41, 2), Vector2.RIGHT, 4.0, 26.0), 11.0, 21.0, Ink.PLAIN, TEAL, WHITE, 1.3)
		for e: Vector2 in [Vector2(38, 30), Vector2(-38, 30)]:
			_keep(pen, c + e, 34.0))
	for k in 4:  # (their shoes, in a row)
		jobs.append(["disc", c + Vector2(-20 + k * 13, 50), 2.6, [RED, BLUE, GOLD, NAVY][k]])


func _keep(pen, at: Vector2, h: float) -> void:
	pen.drum(at, 9.5, 0.0, h, ROSE, ROSE, -pen.away, 1.6)
	_cone(pen, at, 12.5, h, h + 17.0, WHITE, TEAL, 8)


## Hook a duck: a round pool under a striped roof on thin posts, open enough to see them swim.
func _duck_pond(jobs: Array) -> void:
	var c := DUCKS + Vector2(56, 0)
	_shade(jobs, c, 34.0, 34.0)
	Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 34.0, 34.0), 24.0, func(pen) -> void:
		pen.drum(c, 38.0, 0.0, 10.0, GOLD, Color(0.55, 0.8, 0.9), -pen.away, 2.0)
		pen.trace(Ink.ring(c, 32.0, 20), [10.4], 1.0, WHITE)
		pen.drum(c, 9.0, 10.0, 24.0, RED, WHITE, -pen.away, 1.4)
		for k in 9:
			var at := c + Vector2.from_angle(k * TAU / 9.0 + 0.2) * (18.0 + (k % 3) * 5.0)
			_blob(pen, at, 13.0, 3.9, GOLD)
			_blob(pen, at + pen.across * 3.0, 17.0, 2.4, GOLD)
			_blob(pen, at + pen.across * 5.4, 16.6, 1.0, RED))


## The dodgems' floor, its rail and lamps; the cars are _cars.
func _rink(jobs: Array) -> void:
	var c := DODGEMS
	jobs.append(["disc", c, RINK + 8.0, Color(0.78, 0.36, 0.34, 1.0)])
	jobs.append(["ring", c, RINK + 8.0, 1.8, Color(Kit.PENCIL, 0.9)])
	jobs.append(["disc", c, RINK - 1.0, Color(0.62, 0.68, 0.78, 1.0)])
	jobs.append(["ring", c, RINK - 1.0, 1.4, Color(Kit.PENCIL, 0.8)])
	for k in 9:
		var y := -72.0 + k * 18.0
		var x := sqrt(maxf(0.0, 80.0 * 80.0 - y * y))
		jobs.append(["poly_c", PackedVector2Array([c + Vector2(-x, y), c + Vector2(x, y)]), 0.9, Color(1, 1, 1, 0.4)])
		jobs.append(["poly_c", PackedVector2Array([c + Vector2(y, -x), c + Vector2(y, x)]), 0.9, Color(1, 1, 1, 0.4)])
	for k in 8:
		var at := c + Vector2.from_angle((k + 0.5) * TAU / 8.0) * (RINK + 4.0)
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 3.0, 3.0), 36.0, func(pen) -> void:
			pen.drum(at, 3.4, 0.0, 6.0, GOLD, GOLD, -pen.away, 0.9)
			pen.upright(at, 6.0, 32.0, 1.3, pen.across)
			_blob(pen, at, 34.0, 4.6, Ink.INK)
			_blob(pen, at, 34.0, 3.7, BULB))


## The meadow behind: tables under parasols, no two alike next to each other, and rugs on the grass.
func _picnic(jobs: Array) -> void:
	for e: Array in [[5330, 4640, RED], [5480, 4650, TEAL], [5350, 4760, GOLD], [5500, 4790, BLUE], [5430, 4880, ROSE], [5210, 4900, PLUM]]:
		var at := Vector2(e[0], e[1])
		var tint: Color = e[2]
		jobs.append(["disc", at + Kit.SUN * 12.0, 17.0, Color(0.12, 0.12, 0.16, 0.12)])
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 9.0, 9.0), 36.0, func(pen) -> void:
			pen.drum(at, 9.0, 0.0, 9.0, Color(0.84, 0.64, 0.44), WHITE, -pen.away, 1.1)
			pen.upright(at, 9.0, 28.0, 1.2, pen.across)
			_cone(pen, at, 20.0, 24.0, 34.0, tint, WHITE, 8))
	for e: Array in [[5180, 5000, RED, 0.4], [5400, 4990, BLUE, -0.5], [5530, 4720, GOLD, 0.9], [5040, 4990, TEAL, 0.2]]:
		var u := Vector2.from_angle(e[3])
		var q := Ink._ob(Vector2(e[0], e[1]), u, 19.0, 14.0)
		jobs.append(["fill", q, Color(e[2], 0.8)])
		jobs.append(["poly_c", q + PackedVector2Array([q[0]]), 1.2, Color(Kit.PENCIL, 0.8)])
		for k in 3:
			var off := u * (-9.0 + k * 9.0)
			jobs.append(["poly_c", PackedVector2Array([(q[0] + q[1]) * 0.5 + off, (q[2] + q[3]) * 0.5 + off]), 1.6, Color(1, 1, 1, 0.8)])


func _people() -> void:
	for k in 5:  # in line for the tickets, and for something to eat
		land.person(Vector2(4889 + k * 3, 4474 + k * 10))
	for k in 3:
		land.person(Vector2(4940 + k * 13, 4466 + k * 4))
		land.person(Vector2(4990 + k * 9, 4598 + k * 9))
		land.person(Vector2(5226 + k * 9, 4488 + k * 7))
	for k in 5:  # at the wheel's foot
		land.person(WHEEL + Vector2(-26 + k * 13, 28 + (k % 2) * 8))
	for k in 6:  # watching the chairs
		land.person(MID + Vector2.from_angle(0.5 + k * 1.05) * rng.randf_range(100.0, 112.0))
	for k in 5:
		land.person(DODGEMS + Vector2.from_angle(1.9 + k * 0.75) * (RINK + 20.0))
	for e: Array in [[4966, 4728], [4998, 4726], [4906, 4826], [4910, 4880], [4950, 4898], [4905, 4640], [4880, 4400], [5380, 4552], [5410, 4560], [5312, 4654], [5465, 4664], [5372, 4776], [5180, 4986], [5402, 4976], [5528, 4708], [5010, 4500], [4860, 4510]]:
		land.person(Vector2(e[0], e[1]))


## Its light at night (night.gd): few, and wide.
func _lamps() -> void:
	var warm := Color(1.0, 0.84, 0.56)
	Kit.shine(GATE + Vector2(-14, 0), 50.0, warm, 170.0)
	Kit.shine(Vector2(4940, 4500), 44.0, warm, 190.0)
	Kit.shine(MID, 66.0, Color(1.0, 0.9, 0.7), 300.0)
	Kit.shine(WHEEL + Vector2(0, 40), 60.0, Color(1.0, 0.7, 0.72), 230.0)
	Kit.shine(DODGEMS, 40.0, Color(0.72, 0.84, 1.0), 240.0)
	Kit.shine(CASTLE + Vector2(40, 60), 40.0, warm, 200.0)
	Kit.shine(TENT + Vector2(0, 90), 50.0, warm, 250.0)
	Kit.shine(Vector2(5420, 4790), 40.0, warm, 200.0)
	for e: Array in [[MID, 250.0, 1.0], [WHEEL + Vector2(20, 20), 200.0, 0.8], [DODGEMS, 170.0, 0.8], [TENT, 190.0, 0.7], [Vector2(4910, 4640), 200.0, 0.6]]:  # (the glow of it all on the ground)
		Kit.shine(e[0], 0.0, Color(0.62, 0.5, 0.34) * float(e[2]), e[1], "pool")


# ---------------------------------------------------------------- the tall ones

## The slide round a tower, striped, with its pointed roof.
func _helter() -> void:
	var at := TOWER
	var tw: Dictionary = g.towers._new(Ink._ob(at, Vector2.RIGHT, 24.0, 24.0), 120.0, INF)
	var pen := Ink.new(g.depth, {}, rng)
	pen.drum(at, 30.0, 0.0, 7.0, GOLD, Color(0.86, 0.72, 0.5), -pen.away, 1.8)
	var n := 8
	for k in n:
		pen.drum(at, 20.0 - k * 0.9, 7.0 + k * 11.0, 18.0 + k * 11.0, RED if k % 2 == 0 else WHITE, WHITE, -pen.away, 1.5)
	var last: Array = []
	for k in 53:  # the slide, down and round (only what is on this side of the tower)
		var t := k / 52.0
		var u := Vector2.from_angle(PI * 0.5 + t * TAU * 2.75)
		var r := lerpf(12.5, 20.0, t)
		var now := [at + u * r, at + u * (r + 9.0), lerpf(90.0, 7.0, t), u]
		if not last.is_empty() and u.dot(pen.away) < 0.42:
			var h0: float = last[2]
			var h1: float = now[2]
			pen.quad([last[1], now[1], now[1], last[1]], [h0 - 1.0, h1 - 1.0, h1 + 4.5, h0 + 4.5], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.03), Vector2(0, 0.03)], Ink.PLAIN, BLUE, [0.2, 0.2, 0.1, 0.1])
			pen.quad([last[0], now[0], now[1], last[1]], [h0, h1, h1, h0], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.03), Vector2(0, 0.03)], Ink.PLAIN, GOLD, [0.0, 0.0, 0.0, 0.0])
			pen.line(last[1], now[1], h0 + 4.6, h1 + 4.6, 1.1, Ink.INK, 0.0)
		last = now
	pen.drum(at, 14.5, 95.0, 101.0, GOLD, GOLD, -pen.away, 1.4)
	_cone(pen, at, 19.0, 101.0, 124.0, BLUE, WHITE, 10)
	_pennant(pen, at, 123.0, RED)
	g.towers._finish(tw, pen)


## The big wheel: its frame stands, the wheel turns in its own plane (the shader takes it round, as the parking lot's).
func _wheel_up() -> void:
	var at := WHEEL
	var tw: Dictionary = g.towers._new(Ink._ob(at, Vector2.RIGHT, 78.0, 18.0), 60.0, INF)
	var pen := Ink.new(g.depth, {}, rng)
	pen.small_box(Ink._ob(at, Vector2.RIGHT, 64.0, 18.0), 0.0, 4.0, Ink.PLAIN, NAVY, Color(0.8, 0.82, 0.86), 1.8)
	for y: float in [-13.0, 13.0]:
		for e: float in [-1.0, 1.0]:
			pen.stroke(at + Vector2(54 * e, y), at + Vector2(0, y), 4.0, HUB, Vector2(3.0, 0), 0.0)
			pen.stroke(at + Vector2(54 * e, y), at + Vector2(0, y), 4.0, HUB, Vector2(1.8, 0), 0.0, Ink.NO_SIDE, TEAL)
	g.towers._finish(tw, pen)
	var turn_ := Ink.new(g.depth, {}, rng)
	turn_.bold = true
	var dark := Color(0.2, 0.2, 0.25)
	for y: float in [-8.0, 8.0]:
		for k in 24:
			var a := Vector2.from_angle(k * TAU / 24.0)
			var b := Vector2.from_angle((k + 1) * TAU / 24.0)
			_beam(turn_, a * REACH, b * REACH, y, 5.4, dark)
			_beam(turn_, a * REACH, b * REACH, y, 3.4, TEAL if k % 2 == 0 else WHITE, Ink._lamp_of(TEAL) if k % 2 == 0 else 3.0)
			_beam(turn_, a * REACH * 0.62, b * REACH * 0.62, y, 1.6, dark)
		for k in 12:
			var a := Vector2.from_angle(k * TAU / 12.0)
			var b := Vector2.from_angle((k + 1) * TAU / 12.0)
			_beam(turn_, Vector2.ZERO, a * REACH, y, 1.7, dark)
			_beam(turn_, a * REACH * 0.62, (a + b).normalized() * REACH, y, 1.2, dark)  # (a star in it)
			_beam(turn_, b * REACH * 0.62, (a + b).normalized() * REACH, y, 1.2, dark)
	for y: float in [-9.0, 9.0]:
		for k in 12:
			var a := Vector2.from_angle(k * TAU / 12.0) * REACH
			_round_on(turn_, a, y, 11.6, dark)
			_round_on(turn_, a, y + signf(y) * 0.4, 9.8, [RED, GOLD, TEAL, ROSE, BLUE, PLUM][k % 6])
			_round_on(turn_, a, y + signf(y) * 0.8, 4.6, WHITE, Ink._lamp_of(WHITE))
			_round_on(turn_, Vector2.from_angle((k + 0.5) * TAU / 12.0) * REACH, y + signf(y) * 0.8, 3.0, BULB, Ink._lamp_of(BULB))
		_round_on(turn_, Vector2.ZERO, y + signf(y), 13.0, dark)
		_round_on(turn_, Vector2.ZERO, y + signf(y) * 1.4, 11.0, GOLD, Ink._lamp_of(GOLD))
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
	wheel = m
	var spin := Node2D.new()
	spin.position = at
	tw["node"].add_child(spin)
	turn_.build(spin, m)


## The big top: striped, a ring of small flags round it, its door to the south.
func _tent() -> void:
	var at := TENT
	var tw: Dictionary = g.towers._new(Ink._ob(at, Vector2.RIGHT, 74.0, 74.0), 60.0, INF)
	var pen := Ink.new(g.depth, {}, rng)
	var n := 20
	for k in n:
		var a := Vector2.from_angle(k * TAU / n) * 92.0
		var b := Vector2.from_angle((k + 1) * TAU / n) * 92.0
		var out := (a + b).normalized()
		var d := 0.1 + Ink.dark(out) * 0.4
		pen.quad([at + a, at + b, at + b, at + a], [0.0, 0.0, 34.0, 34.0], [Vector2.ZERO, Vector2(0.14, 0), Vector2(0.14, 0.17), Vector2(0, 0.17)], Ink.PLAIN, RED if k % 2 == 0 else WHITE, [d, d, d, d], out.angle())
	pen.trace(Ink.ring(at, 92.0, n), [0.5], 1.6)
	_flat(pen, at + Vector2(-15, 91.5), at + Vector2(15, 91.5), 0.0, 27.0, NAVY, PI * 0.5)
	_cone(pen, at, 97.0, 34.0, 70.0, RED, WHITE, n, 30.0)
	_cone(pen, at, 30.0, 70.0, 104.0, RED, WHITE, n)
	for k in 16:
		var p := at + Vector2.from_angle(k * TAU / 16.0) * 97.0
		if (p - at).dot(pen.away) < 40.0:
			var v: Vector2 = pen.across * 4.0
			pen.quad([p - v, p + v, p, p], [34.0, 34.0, 25.0, 25.0], [Vector2.ZERO, Vector2(0.02, 0), Vector2(0.01, 0.03), Vector2(0.01, 0.03)], Ink.PLAIN, GOLD, [3.0, 3.0, 3.0, 3.0])
	_pennant(pen, at, 103.0, GOLD)
	g.towers._finish(tw, pen)


## The flying chairs: the post stands; the roof and what hangs from it, swung out, go round.
func _chairs() -> void:
	var at := MID
	var tw: Dictionary = g.towers._new(Ink._ob(at, Vector2.RIGHT, 20.0, 20.0), 70.0, INF)
	var pen := Ink.new(g.depth, {}, rng)
	pen.drum(at, 26.0, 0.0, 6.0, NAVY, Color(0.86, 0.8, 0.7), -pen.away, 1.8)
	for k in 5:
		pen.drum(at, 9.0, 6.0 + k * 13.0, 19.0 + k * 13.0, GOLD if k % 2 == 0 else BLUE, GOLD, -pen.away, 1.5)
	g.towers._finish(tw, pen)
	_spin(tw, at, 0.75, func(p) -> void:  # (hung on the same thing as its post, so that it is drawn over it)
		for k in 10:
			var u := Vector2.from_angle(k * TAU / 10.0)
			var seat := u * 74.0
			var col: Color = [RED, GOLD, TEAL, ROSE, BLUE][k % 5]
			p.line(u * 38.0, seat - u * 1.0, 74.0, 36.0, 0.7, Ink.INK, 0.0)
			p.line(u * 38.0 + u.orthogonal() * 3.0, seat + u.orthogonal() * 3.0, 74.0, 36.0, 0.7, Ink.INK, 0.0)
			_blob(p, seat, 28.0, 5.6, Ink.INK)
			_blob(p, seat, 28.0, 4.6, col)
			_blob(p, seat - u * 1.5, 35.0, 3.4, Ink.INK)
			_blob(p, seat - u * 1.5, 35.0, 2.6, Color(0.93, 0.76, 0.62))
		for k in 20:
			var a := Vector2.from_angle(k * TAU / 20.0) * 44.0
			var b := Vector2.from_angle((k + 1) * TAU / 20.0) * 44.0
			_flat(p, a, b, 70.0, 77.0, GOLD if k % 2 == 0 else NAVY, Ink.NO_SIDE, Ink._lamp_of(GOLD if k % 2 == 0 else NAVY))
		_cone(p, Vector2.ZERO, 44.0, 77.0, 97.0, BLUE, WHITE, 20)
		for k in 20:
			_bulb(p, Vector2.from_angle((k + 0.5) * TAU / 20.0) * 45.0, 73.5, 1.7)
		_blob(p, Vector2.ZERO, 99.0, 5.0, Ink.INK)
		_blob(p, Vector2.ZERO, 99.0, 4.0, GOLD))


## The dodgems: two rings of them, one each way round.
func _cars() -> void:
	var tw: Dictionary = g.towers._new(Ink._ob(DODGEMS, Vector2.RIGHT, 80.0, 80.0), 0.0, INF, false)
	for ring_: Array in [[62.0, 5, 0.42, 0.0], [30.0, 3, -0.62, 0.6]]:
		_spin(tw, DODGEMS, ring_[2], func(p) -> void:
			for k in int(ring_[1]):
				var a := k * TAU / float(ring_[1]) + float(ring_[3]) + (0.22 if k % 2 == 1 else 0.0)
				var c := Vector2.from_angle(a) * (float(ring_[0]) + (5.0 if k % 2 == 1 else -3.0))
				var ang := a + (PI * 0.5 if float(ring_[2]) > 0.0 else -PI * 0.5) + (0.25 if k % 2 == 0 else -0.2)
				var tint: Color = [RED, GOLD, TEAL, ROSE, PLUM][(k + (2 if float(ring_[2]) < 0.0 else 0)) % 5]
				Cars._crate(p, c, ang, 0.0, 0.0, 13.0, 8.5, 1.0, 5.0, NAVY, 1.0)  # (its rubber edge)
				Cars._crate(p, c, ang, 0.5, 0.0, 11.0, 6.8, 5.0, 10.0, tint, 1.0)
				_deck(p, c, ang, 0.5, 10.4, 6.2, 10.2, tint)
				Cars._crate(p, c, ang, -5.5, 0.0, 3.6, 5.6, 10.0, 15.0, WHITE, 0.8)
				_deck(p, c, ang, 7.0, 1.4, 6.2, 10.4, WHITE)
				var head := c - Vector2.from_angle(ang) * 1.0
				_blob(p, head, 17.0, 3.8, Ink.INK)
				_blob(p, head, 17.0, 3.0, Color(0.93, 0.76, 0.62)))


## Hangs on `tw` what `fn` draws about its own middle; it goes round flat, `fast` radians a second. (What turns is not joined
## with the buildings: towers.gd _joinable.)
func _spin(tw: Dictionary, at: Vector2, fast: float, fn: Callable) -> void:
	var node := Node2D.new()
	node.position = at
	(tw["node"] as Node2D).add_child(node)
	var pen := Ink.new(g.depth, {}, rng)
	fn.call(pen)
	pen.build(node, g.towers.mat)
	tw["ready"] = true
	spins.append([node, fast])


## Strings of lamps over the way in and round the middle.
func _strings() -> void:
	var tw: Dictionary = g.towers._new(Ink._ob(Vector2(4950, 4560), Vector2.RIGHT, 110.0, 60.0), 0.0, INF, false)
	var pen := Ink.new(g.depth, {}, rng)
	var posts := [Vector2(4862, 4462), Vector2(4862, 4538), Vector2(4930, 4462), Vector2(4945, 4562), Vector2(4995, 4392), Vector2(4995, 4608), Vector2(5145, 4392), Vector2(5145, 4608)]
	for p: Vector2 in posts:
		pen.upright(p, 0.0, 47.0, 1.4, pen.across)
	for e: Array in [[0, 3], [1, 2], [2, 4], [3, 5], [4, 6], [5, 7]]:
		var a: Vector2 = posts[e[0]]
		var b: Vector2 = posts[e[1]]
		var n := roundi(a.distance_to(b) / 11.0)
		var was := a
		for k in range(1, n + 1):
			var t := float(k) / n
			var now := a.lerp(b, t)
			var h := 46.0 - 44.0 * t * (1.0 - t)
			var t0 := float(k - 1) / n
			pen.line(was, now, 46.0 - 44.0 * t0 * (1.0 - t0), h, 0.6, Ink.INK, 0.0)
			if k < n:
				_bulb(pen, now, h - 2.0, 2.3)
			was = now
	g.towers._finish(tw, pen)


# ---------------------------------------------------------------- brushes

func _shade(jobs: Array, at: Vector2, hx: float, hy: float) -> void:
	jobs.append(["fill", Ink._ob(at + Kit.SUN * 11.0, Vector2.RIGHT, hx, hy), Color(0.12, 0.12, 0.16, 0.12)])


static func _oval(c: Vector2, rx: float, ry: float, closed := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 19 if closed else 18:
		out.append(c + Vector2.from_angle(k * TAU / 18.0) * Vector2(rx, ry))
	return out


## A patch of solid paint on an upright face.
func _flat(pen, a: Vector2, b: Vector2, h0: float, h1: float, col: Color, side := Ink.NO_SIDE, shade := 3.0) -> void:
	pen.bold = true
	pen.quad([a, b, b, a], [h0, h0, h1, h1], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, col, [shade, shade, shade, shade], side)
	pen.bold = false


## A round patch facing whoever looks: a ball, from any side.
func _blob(pen, at: Vector2, h: float, rad: float, col: Color, shade := 3.0) -> void:
	pen.bold = true
	var n := 8 if rad > 3.0 else 6
	var last := Vector2.ZERO
	for k in n + 1:
		var a := Vector2.from_angle(k * TAU / n) * rad
		if k > 0:
			for q: Vector2 in [Vector2.ZERO, last, a]:
				pen._corner(at + pen.across * q.x + pen.away * q.y * pen.lean.x, h + q.y * pen.lean.y, Vector2(0.1, 0.1), Ink.PLAIN, col, shade, Ink.NO_SIDE)
		last = a
	pen.bold = false


## A level patch of solid paint on something that lies at `ang` round `at`, `x` along it.
func _deck(pen, at: Vector2, ang: float, x: float, hx: float, hy: float, h: float, col: Color) -> void:
	var q := Ink._ob(at + Vector2.from_angle(ang) * x, Vector2.from_angle(ang), hx, hy)
	pen.bold = true
	pen.quad([q[0], q[1], q[2], q[3]], [h, h, h, h], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
	pen.bold = false


## A lamp's bulb: it glows at night (ink.gd GLOW).
func _bulb(pen, at: Vector2, h: float, rad: float) -> void:
	_blob(pen, at, h, rad, BULB, Ink._lamp_of(BULB))


## A pointed roof in stripes, from `rad` at h0 up to `top` (a point) at h1.
func _cone(pen, at: Vector2, rad: float, h0: float, h1: float, one: Color, two: Color, n: int, top := 0.0) -> void:
	var parts := range(n)
	parts.sort_custom(func(x: int, y: int) -> bool: return Vector2.from_angle((x + 0.5) * TAU / n).dot(pen.away) > Vector2.from_angle((y + 0.5) * TAU / n).dot(pen.away))
	for k: int in parts:  # (the far side first)
		var a := Vector2.from_angle(k * TAU / n)
		var b := Vector2.from_angle((k + 1) * TAU / n)
		var d: float = Ink.dark((a + b).normalized()) * 0.35
		pen.quad([at + a * rad, at + b * rad, at + b * top, at + a * top], [h0, h0, h1, h1], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.06, 0.2), Vector2(0.04, 0.2)], Ink.PLAIN, one if k % 2 == 0 else two, [d, d, d, d])
		if n <= 12 or k % 2 == 0:
			pen.line(at + a * rad, at + a * top, h0 + 0.2, h1 + 0.2, 0.7, Ink.INK, 0.0)
	pen.trace(Ink.ring(at, rad, n), [h0], 1.5)


func _awning(pen, a: Vector2, b: Vector2, out: float, h0: float, h1: float, one: Color, two: Color) -> void:
	var n := roundi(a.distance_to(b) / 7.0)
	var v := Vector2(0, out)
	for k in n:
		var p := a.lerp(b, float(k) / n)
		var q := a.lerp(b, float(k + 1) / n)
		pen.quad([p, q, q + v, p + v], [h0, h0, h1, h1], [Vector2.ZERO, Vector2(0.03, 0), Vector2(0.03, 0.08), Vector2(0, 0.08)], Ink.PLAIN, one if k % 2 == 0 else two, [0.0, 0.0, 0.1, 0.1])
	pen.line(a + v, b + v, h1, h1, 1.3)


func _pennant(pen, at: Vector2, h: float, tint: Color) -> void:
	pen.upright(at, h, h + 22.0, 1.2, pen.across)
	var u: Vector2 = pen.across
	pen.bold = true
	pen.quad([at, at, at + u * 17.0, at + u * 17.0], [h + 11.0, h + 21.0, h + 16.0, h + 16.0], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0, 0.05)], Ink.PLAIN, tint, [3.0, 3.0, 3.0, 3.0])
	pen.bold = false


## On the wheel: a beam from p to q (across and up from its middle), `y` before or behind it.
func _beam(pen, p: Vector2, q: Vector2, y: float, w: float, col: Color, shade := 3.0) -> void:
	var n := (q - p).orthogonal().normalized() * w * 0.5
	pen.quad([Vector2(p.x - n.x, y), Vector2(q.x - n.x, y), Vector2(q.x + n.x, y), Vector2(p.x + n.x, y)], [p.y - n.y, q.y - n.y, q.y + n.y, p.y + n.y], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.01), Vector2(0, 0.01)], Ink.PLAIN, col, [shade, shade, shade, shade])


func _round_on(pen, a: Vector2, y: float, rad: float, col: Color, shade := 3.0) -> void:
	var n := 10 if rad > 4.0 else 6
	for j in n:
		for s: Vector2 in [a, a + Vector2.from_angle(j * TAU / n) * rad, a + Vector2.from_angle((j + 1) * TAU / n) * rad]:
			pen._corner(Vector2(s.x, y), s.y, Vector2(0.1, 0.1), Ink.PLAIN, col, shade, Ink.NO_SIDE)


## Writing on an upright face (arena.gd _write), its middle at `at` and `mid` up, along u.
func _say(pen, text: String, at: Vector2, u: Vector2, mid: float, size: float, col: Color, shade := 3.0) -> void:
	var x := -(text.length() * 0.86 - 0.24) * 0.5
	pen.bold = true
	for ch in text:
		for part: Array in strokes.get(ch, []):
			for k in range(0, part.size() - 2, 2):
				var p := Vector2(x + float(part[k]), float(part[k + 1]) - 0.5) * size
				var q := Vector2(x + float(part[k + 2]), float(part[k + 3]) - 0.5) * size
				var d := (q - p).normalized() * size * 0.085
				p -= d * 0.8
				q += d * 0.8
				var n := d.orthogonal()
				pen.quad([at + u * (p.x - n.x), at + u * (q.x - n.x), at + u * (q.x + n.x), at + u * (p.x + n.x)], [mid + p.y - n.y, mid + q.y - n.y, mid + q.y + n.y, mid + p.y + n.y],
					[Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, col, [shade, shade, shade, shade])
		x += 0.86
	pen.bold = false
