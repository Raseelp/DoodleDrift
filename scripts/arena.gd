extends RefCounted
## The city's big stadium and all that goes on round it on a match day (city_land.gd _stadium).
## Its ground is painted (jobs, as everything on the ground is); the bowl itself stands, by ink.gd, in one piece.

const Kit = preload("res://scripts/street_kit.gd")
const Kit3 = preload("res://scripts/street_kit3.gd")
const Ink = preload("res://scripts/ink.gd")

const MID := Vector2(5580, 3582)
const HALF := Vector2(436, 302)  # the outer wall, half across and half deep
const RAD := 186.0
const DEEP := 116.0  # the stands, from the outer wall to the grass
const RIM := 96.0  # the top of the outer wall
const ROOF := 106.0
const GATE := 5076.0  # where the tickets are looked at
const WHITE := Color(0.975, 0.97, 0.95)
const RED := Color(0.86, 0.27, 0.24)
const BLUE := Color(0.3, 0.5, 0.8)
const NAVY := Color(0.13, 0.2, 0.36)
const YELLOW := Color(0.96, 0.76, 0.26)
const SHIRTS := [RED, RED, RED, WHITE, WHITE, YELLOW, Color(0.2, 0.2, 0.26), Color(0.93, 0.74, 0.6), Color(0.98, 0.5, 0.3)]
const AWAY := [BLUE, BLUE, BLUE, WHITE, Color(0.55, 0.75, 0.95), Color(0.93, 0.74, 0.6)]

var land: RefCounted  # city_land.gd
var g: Node
var rng := RandomNumberGenerator.new()  # (its own, so that the rest of the city stays as it is)
var tw := {}
var pen: RefCounted


func _init(city: RefCounted) -> void:
	land = city
	g = city.g
	rng.seed = 7


## The bowl's outline `inward` px in from its outer wall; the same points opposite each other whatever `inward` is.
static func loop(inward: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for k in 4:
		var e: Vector2 = corners[k]
		var cc := MID + e * (HALF - Vector2(RAD, RAD))
		for j in 13:
			out.append(cc + Vector2.from_angle((k + j / 12.0) * PI * 0.5) * (RAD - inward))
		var n := 14 if k % 2 == 0 else 7
		var to := MID + (corners[(k + 1) % 4] as Vector2) * (HALF - Vector2(RAD, RAD)) + Vector2.from_angle((k + 1) * PI * 0.5) * (RAD - inward)
		var from := out[-1]
		for j in range(1, n):
			out.append(from.lerp(to, float(j) / n))
	return out


static func closed(p: PackedVector2Array) -> PackedVector2Array:
	return p + PackedVector2Array([p[0]])


static func box(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


# ---------------------------------------------------------------- the ground

func ground(jobs: Array, yard: PackedVector2Array) -> void:
	var line := Color(Kit.PENCIL, 0.4)
	jobs.append(["fill", yard, Color(0.9, 0.86, 0.78, 0.5)])  # the paving
	for k in 4:  # ring on ring about the bowl, and the joints across them
		for part in Geometry2D.intersect_polyline_with_polygon(closed(loop(-18.0 - k * 22.0)), yard):
			jobs.append(["poly_c", part, 1.1 if k % 3 == 0 else 0.8, line])
	var a := loop(-18.0)
	var b := loop(-84.0)
	for k in range(0, a.size(), 2):
		if Geometry2D.is_point_in_polygon(b[k], yard):
			jobs.append(["line", PackedVector2Array([a[k], b[k]]), 0.9, 0.28])
	Kit.shadow(jobs, loop(0.0), RIM)
	_front(jobs)
	_pitch(jobs)
	_parking(jobs)


## Mown in squares, with all its lines.
func _pitch(jobs: Array) -> void:
	var lawn := loop(DEEP)
	Kit.fill(jobs, lawn, Color(0.36, 0.62, 0.33, 0.62))
	var w := HALF.x - DEEP - 24.0
	var h := HALF.y - DEEP - 22.0
	for x in 14:
		for y in 4:
			if (x + y) % 2 == 0:
				var q := box(MID.x - w + x * w / 7.0, MID.y - h + y * h / 2.0, MID.x - w + (x + 1) * w / 7.0, MID.y - h + (y + 1) * h / 2.0)
				jobs.append(["fill", q, Color(0.82, 0.94, 0.55, 0.26)])
	var c := Color(1, 1, 0.98, 0.95)
	jobs.append(["poly_c", closed(box(MID.x - w, MID.y - h, MID.x + w, MID.y + h)), 1.5, c])
	jobs.append(["poly_c", PackedVector2Array([MID - Vector2(0, h), MID + Vector2(0, h)]), 1.5, c])
	jobs.append(["ring", MID, 44.0, 1.5, c])
	jobs.append(["disc", MID, 3.0, c])
	for e: float in [-1.0, 1.0]:
		var end := MID + Vector2(w * e, 0)
		for s: Vector2 in [Vector2(88, 92), Vector2(34, 44)]:
			jobs.append(["poly_c", PackedVector2Array([end - Vector2(0, s.y), end - Vector2(s.x * e, s.y), end - Vector2(s.x * e, -s.y), end + Vector2(0, s.y)]), 1.4, c])
		jobs.append(["disc", end - Vector2(62 * e, 0), 2.4, c])
		var arc := PackedVector2Array()
		for k in 9:
			arc.append(end - Vector2(62 * e, 0) - Vector2.from_angle(lerpf(-0.93, 0.93, k / 8.0)) * Vector2(44 * e, 44))
		jobs.append(["poly_c", arc, 1.4, c])
		for f: float in [-1.0, 1.0]:
			var corner := PackedVector2Array()
			for k in 5:
				corner.append(MID + Vector2(w * e, h * f) - Vector2.from_angle(k * PI / 8.0) * Vector2(e, f) * 11.0)
			jobs.append(["poly_c", corner, 1.2, c])


## Before the front: the red walk from the street to the gate with its flags, the cup, the stalls and who comes to them.
func _front(jobs: Array) -> void:
	var x0 := 4836.0
	var x1 := MID.x - HALF.x - 4.0
	Kit.fill(jobs, box(x0, MID.y - 30.0, x1, MID.y + 30.0), Color(0.86, 0.36, 0.3, 0.5))
	for e: float in [-1.0, 1.0]:
		jobs.append(["poly_c", PackedVector2Array([Vector2(x0, MID.y + 30.0 * e), Vector2(x1, MID.y + 30.0 * e)]), 1.4, Color(Kit.PENCIL, 0.8)])
		jobs.append(["poly_c", PackedVector2Array([Vector2(x0, MID.y + 25.0 * e), Vector2(x1, MID.y + 25.0 * e)]), 1.6, Color(1, 1, 0.98, 0.9)])
	var cup := Vector2(4962, MID.y)
	jobs.append(["disc", cup, 62.0, Color(0.96, 0.93, 0.86, 1.0)])
	jobs.append(["ring", cup, 62.0, 1.6, Color(Kit.PENCIL, 0.8)])
	jobs.append(["ring", cup, 54.0, 1.0, Color(Kit.PENCIL, 0.5)])
	for k in 16:  # (a star of paving)
		var u := Vector2.from_angle(k * TAU / 16.0)
		if k % 2 == 0:
			jobs.append(["fill", PackedVector2Array([cup, cup + u.rotated(-0.2) * 30.0, cup + u * 52.0, cup + u.rotated(0.2) * 30.0]), Color(0.86, 0.36, 0.3, 0.6) if k % 4 == 0 else Color(0.3, 0.5, 0.8, 0.5)])
	jobs.append(["disc", cup + Kit.SUN * 14.0, 20.0, Color(0.12, 0.12, 0.16, 0.14)])
	Kit.stand(jobs, Ink._ob(cup, Vector2.RIGHT, 19.0, 19.0), 78.0, _cup.bind(cup))
	for k in 5:
		for e: float in [-1.0, 1.0]:
			if k != 2:
				_flag(jobs, Vector2(4862 + k * 50.0, MID.y + 41.0 * e), RED if (k + int(e > 0.0)) % 2 == 0 else YELLOW)
	# the gate: booths in a row under one roof, and who waits before them
	for k in 6:
		var y := MID.y - 70.0 + k * 28.0
		for s in 2:
			land.person(Vector2(GATE - 24.0 - s * 17.0 - rng.randf() * 7.0, y + rng.randf_range(-3.0, 3.0)))
	Kit.stand(jobs, Ink._ob(Vector2(GATE, MID.y), Vector2.RIGHT, 15.0, 88.0), 42.0, func(p) -> void:
		for k in 7:
			p.small_box(Ink._ob(Vector2(GATE, MID.y - 84.0 + k * 28.0), Vector2.RIGHT, 10.0, 5.0), 0.0, 13.0, Ink.PLAIN, BLUE, WHITE, 1.4)
			p.upright(Vector2(GATE - 8.0, MID.y - 84.0 + k * 28.0), 0.0, 32.0, 1.5, p.across)
		for k in 8:  # (its roof in stripes)
			p.small_box(Ink._ob(Vector2(GATE, MID.y - 80.5 + k * 23.0), Vector2.RIGHT, 15.0, 11.5), 32.0, 40.0, Ink.PLAIN, RED, RED if k % 2 == 0 else WHITE, 1.5))
	# the stalls, in two bows that face each other over the open middle
	for e: float in [-1.0, 1.0]:
		for k in 5:
			land._stall(jobs, Vector2(4866.0 + k * 41.0 + (k % 2) * 4.0, MID.y + e * (96.0 + (10.0 if k in [0, 4] else 0.0))), 0.04 * (k - 2) * e)
			land.person(Vector2(4860.0 + k * 41.0 + rng.randf() * 20.0, MID.y + e * 70.0 + rng.randf_range(-6.0, 6.0)))
		for k in 3:  # the round tables behind them
			var at := Vector2(4880.0 + k * 62.0, MID.y + e * 146.0)
			var tint: Color = [RED, YELLOW, BLUE][(k + int(e > 0.0)) % 3]
			jobs.append(["disc", at + Kit.SUN * 8.0, 17.0, Color(0.12, 0.12, 0.16, 0.12)])
			Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 12.0, 12.0), 26.0, _parasol.bind(at, tint))
			(jobs[-1] as Array).append("loose")
			land.person(at + Vector2(22.0, rng.randf_range(-8.0, 8.0)))
			land.person(at + Vector2(-21.0, rng.randf_range(-8.0, 8.0)))
	# the five-a-side court, for who has no ticket
	var q := box(4862.0, 3300.0, 5046.0, 3398.0)
	Kit.fill(jobs, q, Color(0.3, 0.52, 0.82, 0.62))
	var c := Color(1, 1, 0.98, 0.95)
	jobs.append(["poly_c", closed(box(4870, 3307, 5038, 3391)), 1.4, c])
	jobs.append(["poly_c", PackedVector2Array([Vector2(4954, 3307), Vector2(4954, 3391)]), 1.3, c])
	jobs.append(["ring", Vector2(4954, 3349), 17.0, 1.3, c])
	for e: float in [-1.0, 1.0]:
		var gx := 4954.0 + 84.0 * e
		jobs.append(["poly_c", PackedVector2Array([Vector2(gx, 3327), Vector2(gx - 22.0 * e, 3327), Vector2(gx - 22.0 * e, 3371), Vector2(gx, 3371)]), 1.3, c])
		Kit.stand(jobs, box(gx - 3.0, 3337.0, gx + 3.0, 3361.0), 11.0, func(p) -> void: _goal(p, Vector2(gx, 3349), e, 12.0, 11.0))
	for s: Array in [[q[1], q[2]], [q[2], q[3]], [q[3], q[0]], [q[0], q[1]]]:
		for part: Array in Kit.cut(s[0], s[1], 46.0):
			var foot := PackedVector2Array([part[0], part[1], part[1] + Vector2.ONE, part[0] + Vector2.ONE])
			Kit.stand(jobs, foot, 15.0, func(p) -> void: p.fence(part[0], part[1], 15.0, 15.0, 2))
	for k in 7:
		land.person(Vector2(rng.randf_range(4885, 5025), rng.randf_range(3315, 3383)))
	# the television's vans behind the south stalls, their dishes up
	for k in 3:
		var at := Vector2(4880.0 + k * 66.0, 3842.0)
		var foot := Ink._ob(at, Vector2.RIGHT, 27.0, 11.0)
		var tint: Color = [WHITE, BLUE, YELLOW][k]
		Kit.shadow(jobs, foot, 18.0)
		Kit.stand(jobs, foot, 40.0, func(p) -> void: _tv(p, at, tint))
		land.person(at + Vector2(rng.randf_range(-20, 20), -24.0))
	for k in 5:  # and the people who walk over from everywhere
		for e: float in [-1.0, 1.0]:
			if k != 2:
				land.person(Vector2(4850.0 + k * 50.0 + rng.randf() * 20.0, MID.y + e * rng.randf_range(4.0, 22.0)))


## The cars on two sides, the coaches on the third; trees between them and the bowl.
func _parking(jobs: Array) -> void:
	Kit3._lot(jobs, box(5060, 3188, 6096, 3242), Vector2.RIGHT, Vector2.DOWN, rng)
	Kit3._lot(jobs, box(4856, 3918, 5990, 3972), Vector2.RIGHT, Vector2.DOWN, rng)
	var lane := box(6044, 3262, 6102, 3890)
	Kit.fill(jobs, lane, Color(0.85, 0.85, 0.84, 0.5))
	Kit.hand(jobs, lane, rng, 1.2, 0.65)
	for k in 12:
		var y := 3290.0 + k * 52.0
		jobs.append(["poly_c", PackedVector2Array([Vector2(6048, y - 26.0), Vector2(6098, y - 26.0)]), 0.9, Color(Kit.PENCIL, 0.4)])
		if k % 5 != 3:
			Kit3._stand_bus(jobs, Ink._ob(Vector2(6073, y), Vector2.RIGHT, 22.0, 9.0), rng)
	var out := loop(-34.0)
	var near := loop(-12.0)
	for k in range(0, out.size(), 3):
		if out[k].x > 5190.0 and out[k].x < 5985.0:
			Kit.tree(jobs, out[k], rng.randf_range(10.0, 14.0), rng, 0)
		if k % 2 == 0 and out[k].x > 5150.0 and (near[k] - MID).dot(Ink.away) < -60.0:  # (not behind it, they'd be seen through it)
			land.person(near[k] + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4)))
	for k in 8:
		Kit.tree(jobs, Vector2(4866.0 + k * 45.0, 3888.0 + rng.randf_range(-3, 3)), rng.randf_range(11.0, 14.0), rng, 0)
	for k in 3:  # more tables, round the corner
		var at := Vector2(5106.0 + k * 24.0, 3762.0 + k * 42.0)
		var tint: Color = [BLUE, RED, YELLOW][k]
		jobs.append(["disc", at + Kit.SUN * 8.0, 17.0, Color(0.12, 0.12, 0.16, 0.12)])
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 12.0, 12.0), 26.0, func(p) -> void: _parasol(p, at, tint))
		(jobs[-1] as Array).append("loose")
		land.person(at + Vector2(-20.0, 8.0))
	for y: float in [3430.0, 3476.0, 3690.0, 3736.0]:
		Kit.tree(jobs, Vector2(5074.0 + rng.randf_range(-4, 4), y), 13.0, rng, 0)
	for e: float in [-1.0, 1.0]:
		Kit.bench(jobs, Vector2(5062, MID.y + e * 128.0), PI, rng)


func _cup(p, at: Vector2) -> void:
	var gold := Color(0.97, 0.75, 0.22)
	p.drum(at, 20.0, 0.0, 7.0, WHITE, WHITE, -p.away, 1.8)
	p.drum(at, 14.0, 7.0, 20.0, NAVY, Color(0.4, 0.46, 0.6), -p.away, 1.6)
	p.drum(at, 8.0, 20.0, 25.0, gold, gold, -p.away, 1.3)
	p.drum(at, 3.0, 25.0, 38.0, gold, gold, -p.away, 1.2)
	for e: float in [-1.0, 1.0]:  # the ears
		var ear := PackedVector2Array()
		var hs: Array = []
		for k in 9:
			var t := k * PI / 8.0
			ear.append(at + p.across * e * (11.0 + sin(t) * 10.0))
			hs.append(55.0 + cos(t) * 10.0)
		p.trace(ear, hs, 2.6)
		p.trace(ear, hs, 1.4, gold)
	for k in 5:
		p.drum(at, 5.0 + k * 2.6, 38.0 + k * 6.0, 44.0 + k * 6.0, gold, gold.darkened(0.12 if k == 4 else 0.0), -p.away, 1.1 if k < 4 else 1.8)


func _parasol(p, at: Vector2, tint: Color) -> void:
	p.drum(at, 7.0, 0.0, 8.0, WHITE, WHITE, -p.away, 1.0)
	p.upright(at, 0.0, 24.0, 1.2, p.across)
	for k in 8:
		var a := at + Vector2.from_angle(k * TAU / 8.0) * 17.0
		var b := at + Vector2.from_angle((k + 1) * TAU / 8.0) * 17.0
		p.quad([a, b, at, at], [19.0, 19.0, 26.0, 26.0], [Vector2.ZERO, Vector2(0.06, 0), Vector2(0.03, 0.08), Vector2(0.03, 0.08)], Ink.PLAIN, tint if k % 2 == 0 else WHITE, [0.2, 0.2, 0.0, 0.0])
	p.trace(Ink.ring(at, 17.0, 8), [19.0], 1.4)


func _flag(jobs: Array, at: Vector2, tint: Color) -> void:
	jobs.append(["disc", at + Kit.SUN * 5.0, 4.0, Color(0.12, 0.12, 0.16, 0.14)])
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 3.0, 3.0), 62.0, func(p) -> void:
		p.drum(at, 3.4, 0.0, 3.0, WHITE, WHITE, -p.away, 0.9)
		p.upright(at, 0.0, 62.0, 1.5, p.across)
		_cloth(p, at, p.across, 60.0, 17.0, 30.0, tint, true))


## A flag hung from a pole: `wide` out from it along u, `long` down from h; it hangs in a fold or two.
func _cloth(p, at: Vector2, u: Vector2, h: float, wide: float, long: float, tint: Color, band := false) -> void:
	p.bold = true
	var last := at
	var lh := 0.0
	for k in range(1, 4):
		var now := at + u * wide * k / 3.0
		var dh := -1.6 * k + (2.2 if k == 2 else 0.0)
		var col := tint.darkened(0.0 if k != 2 else 0.12)
		p.quad([last, now, now, last], [h - long + lh, h - long + dh, h + dh, h + lh], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.1), Vector2(0, 0.1)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
		if band:
			p.quad([last, now, now, last], [h - long * 0.66 + lh, h - long * 0.66 + dh, h - long * 0.36 + dh, h - long * 0.36 + lh], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.1), Vector2(0, 0.1)], Ink.PLAIN, WHITE, [3.0, 3.0, 3.0, 3.0])
		last = now
		lh = dh
	p.bold = false
	p.line(at, last, h, h + lh, 1.0, Ink.INK, 1.0)
	p.line(at, last, h - long, h - long + lh, 1.0, Ink.INK, 1.0)
	p.stroke(last, last, h - long + lh, h + lh, u * 0.9, 0.0)


func _goal(p, at: Vector2, e: float, wide: float, h: float) -> void:
	var a := at - Vector2(0, wide)
	var b := at + Vector2(0, wide)
	var back := Vector2(h * 0.7 * e, 0)
	for k in 6:  # the net
		var m := a.lerp(b, k / 5.0)
		p.line(m, m + back, h, 1.0, 0.6, Color(1, 1, 1, 0.8), 0.0)
	for k in 3:
		p.line(a + back * k / 3.0, b + back * k / 3.0, h * (1.0 - k / 3.0), h * (1.0 - k / 3.0), 0.6, Color(1, 1, 1, 0.8), 0.0)
	for q: Vector2 in [a, b]:
		p.upright(q, 0.0, h, 1.9, p.across)
		p.upright(q, 0.0, h, 1.1, p.across, Ink.NO_SIDE, Color(1, 1, 1))
	p.line(a, b, h, h, 1.9)
	p.line(a, b, h, h, 1.1, Color(1, 1, 1))


func _tv(p, at: Vector2, tint: Color) -> void:
	p.small_box(Ink._ob(at - Vector2(5, 0), Vector2.RIGHT, 21.0, 10.0), 2.0, 19.0, Ink.PLAIN, tint, WHITE, 1.7)
	p.small_box(Ink._ob(at + Vector2(21, 0), Vector2.RIGHT, 6.0, 9.0), 2.0, 14.0, Ink.PLAIN, tint, tint, 1.5)
	p.upright(at - Vector2(10, 0), 19.0, 27.0, 1.5, p.across)
	p.drum(at - Vector2(10, 0), 10.0, 27.0, 29.0, WHITE, WHITE, -p.away, 1.6)
	p.trace(Ink.ring(at - Vector2(10, 0), 5.0, 10), [29.2], 0.9)
	p.line(at - Vector2(10, 0), at - Vector2(4, 4), 29.0, 38.0, 1.1)


# ---------------------------------------------------------------- what stands

## The steps the bowl is built in, the furthest away first (the camera looks from the south-west, always).
func steps() -> Array:
	var all: Array = [_begin, _boards]
	for t in 2:
		for part in 3:
			all.append(_seats.bind(t, part))
		if t == 0:
			all.append(_boxes)
	for part in 3:
		all.append(_wall.bind(part))
	all.append_array([_names, _roof, _rig, _arch.bind(false), _front_towers, _end])
	return all


func _begin() -> void:
	tw = g.towers._new(Ink._ob(MID, Vector2.RIGHT, HALF.x, HALF.y), RIM + 20.0, INF, false)
	var foot := PackedVector2Array()
	for e: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:  # (its corners rounded, for the car too)
		var cc := MID + e * (HALF - Vector2(RAD, RAD))
		var three := [cc + Vector2(e.x, 0) * RAD, cc + e.normalized() * RAD, cc + Vector2(0, e.y) * RAD]
		if e.x * e.y < 0.0:
			three.reverse()
		foot.append_array(PackedVector2Array(three))
	g.roadside.add(foot, RIM, INF)
	pen = Ink.new(g.depth, Kit.frame(box(MID.x - HALF.x, MID.y - HALF.y, MID.x + HALF.x, MID.y + HALF.y)), rng)
	_arch(true)
	_stairs(Vector2(1, -1))


## The round stairs at a corner, winding up in white and red.
func _stairs(e: Vector2) -> void:
	var at := MID + e * (HALF - Vector2(RAD, RAD)) + e.normalized() * (RAD + 17.0)
	var down: Vector2 = g.towers._down()
	for k in 8:
		pen.drum(at, 24.0 if k % 2 == 0 else 22.0, k * 13.0, (k + 1) * 13.0, WHITE if k % 2 == 0 else RED, WHITE, down, 1.5)
	pen.trace(Ink.ring(at, 24.0, 18), [104.0], 2.4)
	pen.drum(at, 9.0, 104.0, 112.0, RED, RED, down, 1.5)
	pen.upright(at, 112.0, 140.0, 1.5, pen.across)
	_cloth(pen, at, pen.across, 139.0, 20.0, 12.0, YELLOW)


func _face(a: Vector2, b: Vector2, h0: float, h1: float, col: Color, side := Ink.NO_SIDE) -> void:
	pen.bold = true
	pen.quad([a, b, b, a], [h0, h0, h1, h1], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0], side)
	pen.bold = false


## What is round the grass: the boards that pay for it all, the goals, the benches, the corner flags, the game.
func _boards() -> void:
	var a := loop(DEEP + 8.0)
	var cols := [RED, WHITE, BLUE, YELLOW, WHITE, NAVY]
	for k in a.size():
		_face(a[k], a[(k + 1) % a.size()], 0.0, 7.0, cols[(k / 3) % 6])
	g.towers._round(pen, a, 7.0, 1.3)
	var w := HALF.x - DEEP - 24.0
	var h := HALF.y - DEEP - 22.0
	for e: float in [-1.0, 1.0]:
		_goal(pen, MID + Vector2(w * e, 0), e, 17.0, 14.0)
		for f: float in [-1.0, 1.0]:
			var at := MID + Vector2(w * e, h * f)
			pen.upright(at, 0.0, 11.0, 0.9, pen.across)
			_cloth(pen, at, pen.across, 11.0, 6.0, 4.0, RED)
		var seat := MID + Vector2(74.0 * e, -h - 8.0)
		pen.small_box(Ink._ob(seat, Vector2.RIGHT, 24.0, 4.0), 0.0, 9.0, Ink.PLAIN, RED if e < 0.0 else BLUE, Color(0.75, 0.87, 0.95), 1.4)
	for k in 22:  # the two teams, and the one in black
		var t := k / 2
		var e := -1.0 if k % 2 == 0 else 1.0
		var at := MID + Vector2(e * ([278.0, 160.0, 190.0, 184.0, 163.0, 92.0, 104.0, 90.0, 34.0, 30.0, 60.0][t] - rng.randf() * 18.0), [0.0, -96.0, -36.0, 32.0, 94.0, -70.0, 4.0, 66.0, -34.0, 40.0, -8.0][t] + rng.randf_range(-9, 9))
		_player(at, (RED if e < 0.0 else BLUE) if t > 0 else YELLOW, WHITE if e < 0.0 else NAVY)
	_player(MID + Vector2(12, 14), Color(0.16, 0.16, 0.2), Color(0.16, 0.16, 0.2))
	pen.disc(MID + Vector2(-5, -8), 2.6, 3.0, Color(1, 1, 1))
	pen.trace(Ink.ring(MID + Vector2(-5, -8), 2.6, 8), [3.0], 0.8)


func _player(at: Vector2, shirt: Color, shorts: Color) -> void:
	var x: Vector2 = pen.across
	var run := rng.randf_range(1.2, 3.4)
	for e: float in [-1.0, 1.0]:
		pen.stroke(at + x * run * e, at + x * 0.8 * e, 0.0, 6.0, x * 0.9, 0.0, Ink.NO_SIDE, Ink.INK, 0.0)
		pen.stroke(at + x * 2.0 * e, at + x * (run + 2.4) * e, 13.0, 9.0 + rng.randf() * 4.0, x * 0.7, 0.0, Ink.NO_SIDE, Ink.INK, 0.0)
	_face(at - x * 2.2, at + x * 2.2, 5.5, 8.5, shorts)
	_face(at - x * 2.6, at + x * 2.6, 8.5, 14.5, shirt)
	pen.disc(at, 2.3, 17.0, Color(0.95, 0.75, 0.6))
	pen.trace(Ink.ring(at, 2.3, 8), [17.0], 0.8)


## One third of one tier: its front, its rows in the club's colours, the gangways, and everyone in them.
func _seats(t: int, part: int) -> void:
	var d0: float = [DEEP, 58.0][t]
	var d1: float = [64.0, 4.0][t]
	var h0: float = [9.0, 46.0][t]
	var h1: float = [34.0, RIM - 4.0][t]
	var a := loop(d0)
	var b := loop(d1)
	var n := a.size()
	for k in range(part * n / 3, (part + 1) * n / 3):
		var j := (k + 1) % n
		var out := (b[k] + b[j] - a[k] - a[j]).normalized()
		var guests := a[k].x > MID.x + 150.0 and a[k].y < MID.y - 20.0  # (the corner for who came from afar)
		var tint := BLUE if guests else (RED if (k / 3 + t) % 3 != 0 else WHITE)
		if not guests and t == 1 and (k / 3) % 6 == 4:
			tint = YELLOW
		var l := b[k].distance_to(b[j]) / 170.0
		var run := float(k) * 0.2
		var sh := 0.05 + 0.3 * (1.0 - Ink.dark(out))
		var foot := 0.0 if t == 0 else h0 - 8.0
		pen.quad([a[k], a[j], a[j], a[k]], [foot, foot, h0, h0], [Vector2(run, 0.1), Vector2(run + l, 0.1), Vector2(run + l, 0.05), Vector2(run, 0.05)], Ink.PLAIN, WHITE, [0.5, 0.5, 0.3, 0.3], (-out).angle())
		pen.quad([a[k], a[j], b[j], b[k]], [h0, h0, h1, h1], [Vector2(run, 0.31), Vector2(run + l, 0.31), Vector2(run + l, 0.0), Vector2(run, 0.0)], Ink.SEATS, tint, [sh + 0.1, sh + 0.1, sh, sh])
		pen.bold = true
		for row in (6 if t == 0 else 4):  # the crowd, a shirt for each, some on their feet
			var f := (row + 0.45) / 6.5
			var p0 := a[k].lerp(b[k], f)
			var p1 := a[j].lerp(b[j], f)
			var m := maxi(1, int(p0.distance_to(p1) / 6.2))
			for q in m:
				if rng.randf() < 0.36:
					continue
				var at := p0.lerp(p1, (q + rng.randf_range(0.25, 0.75)) / m)
				var h := lerpf(h0, h1, f) + 1.0
				var x: Vector2 = pen.across * 1.9
				var col: Color = AWAY[rng.randi() % AWAY.size()] if guests else SHIRTS[rng.randi() % SHIRTS.size()]
				var up := 5.5 if rng.randf() < 0.75 else 8.5
				pen.quad([at - x, at + x, at + x * 0.8, at - x * 0.8], [h, h, h + up, h + up], [Vector2.ZERO, Vector2(0.01, 0), Vector2(0.01, 0.01), Vector2(0, 0.01)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
		pen.bold = false
		if k % 3 == 0:  # a gangway
			pen.line(a[k], b[k], h0 + 0.5, h1 + 0.5, 3.4, WHITE, 0.0)
			var by := (b[j] - b[k]).normalized() * 2.8
			pen.line(a[k] + by, b[k] + by, h0 + 1.0, h1 + 1.0, 1.0, Ink.INK, 0.0)
	if part == 2:
		g.towers._round(pen, a, h0, 2.0)
		g.towers._round(pen, b, h1, 1.6)


## The ring of glass between the tiers.
func _boxes() -> void:
	var a := loop(64.0)
	for k in a.size():
		var j := (k + 1) % a.size()
		var out := (a[j] - a[k]).orthogonal().normalized()
		if out.dot(MID - a[k]) < 0.0:
			out = -out
		_face(a[k], a[j], 34.0, 40.0, Color(0.36, 0.5, 0.62) if k % 2 == 0 else Color(0.6, 0.76, 0.86), out.angle())
		pen.stroke(a[k], a[k], 34.0, 40.0, (a[j] - a[k]).normalized() * 0.9, 0.0, out.angle(), Ink.INK, 0.0)


## The outer wall: lit doors at the foot, above them a skin of diamonds in white, pale blue and the club's red.
func _wall(part: int) -> void:
	var e := loop(0.0)
	var n := e.size()
	var skin := [WHITE, Color(0.72, 0.84, 0.93), WHITE, Color(0.55, 0.73, 0.9)]
	var rows := [22.0, 40.0, 58.0, 76.0, RIM]
	for k in range(part * n / 3, (part + 1) * n / 3):
		var a := e[k]
		var b := e[(k + 1) % n]
		var along := (b - a).normalized()
		var out := along.orthogonal()
		if out.dot(a - MID) < 0.0:
			out = -out
		var side := out.angle()
		var sh := 0.04 + Ink.dark(out) * 0.4
		var m := (a + b) * 0.5
		pen.quad([a, b, b, a], [0.0, 0.0, 22.0, 22.0], [Vector2(k * 0.15, 0.1), Vector2(k * 0.15 + 0.15, 0.1), Vector2(k * 0.15 + 0.15, 0.0), Vector2(k * 0.15, 0.0)], Ink.PLAIN, NAVY, [0.75, 0.75, 0.5, 0.5], side)
		if k % 2 == 0:
			_face(a + along * 5.0 + out * 0.4, b - along * 5.0 + out * 0.4, 2.0, 16.0, Color(0.99, 0.87, 0.52), side)  # lit from inside
			pen.stroke(m + out * 0.5, m + out * 0.5, 1.0, 16.0, along * 0.9, 0.0, side, Ink.INK, 0.0)
		for y in 4:
			var lo: float = rows[y]
			var hi: float = rows[y + 1]
			var even := (k + y) % 2 == 0
			var tint: Color = skin[(k * 2 + y * 3) % 4]
			if (k + y) % 9 == 0 or (k - y + 36) % 9 == 0:
				tint = RED
			var u := Vector2(k * 0.15, y * 0.1)
			pen.quad([a, b, b, a], [lo, lo, hi, hi], [u + Vector2(0, 0.1), u + Vector2(0.15, 0.1), u + Vector2(0.15, 0), u], Ink.PLAIN, tint, [sh + 0.08, sh + 0.08, sh, sh], side)
			pen.stroke(a if even else b, b if even else a, lo, hi, along * 1.1, 0.0, side, Ink.INK, 0.0)
		pen.stroke(a, b, 22.0, 22.0, Vector2.ZERO, 1.5, side, Ink.INK, 1.0)
		if k % 4 == 0:  # the posts that carry the roof, out from the wall
			pen.stroke(a + out * 9.0, a + out * 2.0, 0.0, RIM + 4.0, along * 2.0, 0.0, side, Ink.INK, 0.0)
			pen.stroke(a + out * 9.0, a + out * 2.0, 0.0, RIM + 4.0, along * 1.1, 0.0, side, WHITE, 0.0)


## Its name over the front door, and on the long side.
func _names() -> void:
	for s: Array in [[MID + Vector2(0, HALF.y + 2.0), Vector2.RIGHT, 150.0, 26.0], [MID - Vector2(HALF.x + 2.0, 0), Vector2.DOWN, 112.0, 20.0]]:
		var at: Vector2 = s[0]
		var u: Vector2 = s[1]
		var wide: float = s[2]
		var size: float = s[3]
		var mid := 59.0
		_face(at - u * wide, at + u * wide, mid - size * 0.85, mid + size * 0.85, NAVY)
		for e: float in [-1.0, 1.0]:
			pen.level(at - u * wide, at + u * wide, mid + size * 0.85 * e, 1.6)
			pen.stroke(at + u * wide * e, at + u * wide * e, mid - size * 0.85, mid + size * 0.85, u * 1.5, 0.0)
		_write("DOODLE ARENA", at, u, mid, size)


## Writing on an upright face, in solid paint: its middle at `at` and `mid` up, along u.
func _write(text: String, at: Vector2, u: Vector2, mid: float, size: float) -> void:
	var x := -(text.length() * 0.86 - 0.24) * 0.5
	pen.bold = true
	for ch in text:
		for part: Array in land.STROKES.get(ch, []):
			for k in range(0, part.size() - 2, 2):
				var p0 := at + u * (x + float(part[k])) * size
				var p1 := at + u * (x + float(part[k + 2])) * size
				var h0 := mid + (float(part[k + 1]) - 0.5) * size
				var h1 := mid + (float(part[k + 3]) - 0.5) * size
				var d := Vector2((p1 - p0).dot(u), h1 - h0).normalized()
				var w := size * 0.08
				p0 -= u * d.x * w * 0.8
				p1 += u * d.x * w * 0.8
				h0 -= d.y * w * 0.8
				h1 += d.y * w * 0.8
				pen.quad([p0 + u * d.y * w, p1 + u * d.y * w, p1 - u * d.y * w, p0 - u * d.y * w], [h0 - d.x * w, h1 - d.x * w, h1 + d.x * w, h0 + d.x * w],
					[Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, WHITE, [3.0, 3.0, 3.0, 3.0])
		x += 0.86
	pen.bold = false


## The roof: white ribs over the upper tier, a red hem, and a glass lip so that the sun gets to the grass.
func _roof() -> void:
	var rim := loop(-9.0)
	var hem := loop(0.0)
	var mid := loop(30.0)
	var lip := loop(47.0)
	var n := rim.size()
	for k in n:
		var j := (k + 1) % n
		var out := (rim[k] + rim[j] - mid[k] - mid[j]).normalized()
		var sh := 0.02 + 0.16 * Ink.dark(out)
		var run := k * 0.17
		var t: Array = [Vector2(run, 0.15), Vector2(run + 0.17, 0.15), Vector2(run + 0.17, 0), Vector2(run, 0)]
		pen.quad([rim[k], rim[j], rim[j], rim[k]], [RIM, RIM, ROOF - 3.0, ROOF - 3.0], t, Ink.PLAIN, RED, [0.5, 0.5, 0.3, 0.3], out.angle())
		pen.quad([rim[k], rim[j], hem[j], hem[k]], [ROOF - 3.0, ROOF - 3.0, ROOF, ROOF], t, Ink.PLAIN, RED, [0.15, 0.15, 0.1, 0.1])
		pen.quad([hem[k], hem[j], mid[j], mid[k]], [ROOF, ROOF, ROOF + 9.0, ROOF + 9.0], t, Ink.PLAIN, Color(0.93, 0.94, 0.95), [sh, sh, 0.0, 0.0])
		pen.quad([mid[k], mid[j], lip[j], lip[k]], [ROOF + 9.0, ROOF + 9.0, ROOF + 6.0, ROOF + 6.0], t, Ink.PLAIN, Color(0.5, 0.74, 0.92, 0.42), [0.3, 0.3, 0.1, 0.1])
		pen.line(hem[k], mid[k], ROOF, ROOF + 9.0, 1.3 if k % 2 == 0 else 0.8, Ink.INK, 0.0)
		pen.line(mid[k], lip[k], ROOF + 9.0, ROOF + 6.0, 0.8, Ink.INK, 0.0)
	for s: Array in [[rim, ROOF - 3.0, 2.6], [hem, ROOF, 1.4], [mid, ROOF + 9.0, 1.6], [lip, ROOF + 6.0, 2.2]]:
		g.towers._round(pen, s[0], s[1], s[2])


## What hangs from it: lamps all the way round the lip, two big screens, and flags along the rim.
func _rig() -> void:
	var lip := loop(49.0)
	var n := lip.size()
	for k in range(0, n, 2):
		var m := lip[k].lerp(lip[(k + 1) % n], 0.5)
		var u := (lip[(k + 1) % n] - lip[k]).normalized()
		var v := u.orthogonal() * 1.8
		pen.stroke(m - u * 5.0, m + u * 5.0, ROOF + 4.0, ROOF + 4.0, v * 1.6, 0.0, Ink.NO_SIDE, Ink.INK, 0.0)
		pen.bold = true
		pen.quad([m - u * 4.5 - v, m + u * 4.5 - v, m + u * 4.5 + v, m - u * 4.5 + v], [ROOF + 4.5, ROOF + 4.5, ROOF + 4.5, ROOF + 4.5], [Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.01), Vector2(0, 0.01)], Ink.PLAIN, Color(1.0, 0.93, 0.55), [3.0, 3.0, 3.0, 3.0])
		pen.bold = false
	for s: Array in [[MID + Vector2(HALF.x - 56.0, 0), Vector2.DOWN], [MID - Vector2(0, HALF.y - 56.0), Vector2.RIGHT]]:
		var at: Vector2 = s[0]
		var u: Vector2 = s[1]
		_face(at - u * 46.0, at + u * 46.0, 78.0, 120.0, Color(0.12, 0.14, 0.2))
		_face(at - u * 42.0, at - u * 2.0, 82.0, 116.0, RED)
		_face(at + u * 2.0, at + u * 42.0, 82.0, 116.0, BLUE)
		for e: float in [-1.0, 1.0]:  # two to one
			_write("2" if e < 0.0 else "1", at + u * 22.0 * e, u, 99.0, 26.0)
			pen.level(at - u * 46.0, at + u * 46.0, 99.0 + 21.0 * e, 1.7)
			pen.stroke(at + u * 46.0 * e, at + u * 46.0 * e, 78.0, 120.0, u * 1.7, 0.0)
	for e: Vector2 in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1)]:  # after dark: from the lip down to the grass
		var to := MID + e * (HALF - Vector2(DEEP, DEEP)) * Vector2(0.6, 0.35)
		var from := MID + e * (HALF - Vector2(66.0, 49.0))
		var best := lip[0]
		for q in lip:
			if q.distance_squared_to(from) < best.distance_squared_to(from):
				best = q
		Kit.flood(best, ROOF + 4.0, to, 200.0)
	for x: float in [-190.0, 0.0, 190.0]:
		Kit.shine(MID + Vector2(x, 0.0), 0.0, Color(0.42, 0.44, 0.46), 230.0, "pool")
	var rim := loop(-6.0)
	for k in range(0, n, 4):
		pen.upright(rim[k], ROOF - 2.0, ROOF + 26.0, 1.2, pen.across)
		_cloth(pen, rim[k], pen.across, ROOF + 25.0, 14.0, 9.0, [RED, WHITE, YELLOW, BLUE][(k / 4) % 4])


## The great white arch from end to end that the roof hangs from. `behind`: its far foot, which the stands hide; else the rest.
func _arch(behind: bool) -> void:
	var y := -112.0
	var wide := HALF.x + 42.0
	var pts := PackedVector2Array()
	var low := PackedVector2Array()
	var hs: Array = []
	var ls: Array = []
	for k in 33:
		var t := k / 32.0
		var up := sin(t * PI)
		pts.append(MID + Vector2(-cos(t * PI) * wide, y - 12.0 * up))
		low.append(MID + Vector2(-cos(t * PI) * (wide - 13.0), y + 6.0 * up))
		hs.append(4.0 + 250.0 * up)
		ls.append(4.0 + 233.0 * up)
	var lip := loop(47.0)
	for k in (range(0) if behind else range(5, 28, 2)):  # the cables, down to the glass behind it
		for e: float in [-1.0]:
			var to := Vector2(clampf(low[k].x, MID.x - HALF.x + 70.0, MID.x + HALF.x - 70.0), MID.y + e * (HALF.y - 47.0))
			var best := lip[0]
			for q in lip:
				if q.distance_squared_to(to) < best.distance_squared_to(to):
					best = q
			pen.line(low[k], best, ls[k], ROOF + 6.0, 0.7, Color(Ink.INK, 0.6), 0.0)
	for e in 2:
		var p := low if e == 0 else pts
		var h := ls if e == 0 else hs
		var from := 28 if behind else 0
		var to := 32 if behind else 28
		_tube(p.slice(from, to + 1), h.slice(from, to + 1), 4.6, Color(0.2, 0.2, 0.25))
		_tube(p.slice(from, to + 1), h.slice(from, to + 1), 3.2, Color(1, 1, 0.99))
		if e == 0:
			for k in range(from, to):
				var flip := k % 2 == 0
				pen.line(pts[k] if flip else low[k], low[k + 1] if flip else pts[k + 1], hs[k] if flip else ls[k], ls[k + 1] if flip else hs[k + 1], 1.6, Ink.INK, 0.0)
	pen.small_box(Ink._ob(MID + Vector2((1.0 if behind else -1.0) * (wide - 5.0), y), Vector2.RIGHT, 15.0, 11.0), 0.0, 11.0, Ink.PLAIN, WHITE, WHITE, 1.8)


func _tube(p: PackedVector2Array, h: Array, w: float, col: Color) -> void:
	pen.bold = true
	var last := Vector2.ZERO
	for k in p.size():
		var a := maxi(0, k - 1)
		var b := mini(p.size() - 1, k + 1)
		var along: Vector2 = p[b] - p[a] + pen.away * (float(h[b]) - float(h[a])) * 0.5  # (as it runs on the screen)
		var off := along.orthogonal().normalized() * w
		if k > 0:
			pen.quad([p[k - 1] - last, p[k] - off, p[k] + off, p[k - 1] + last], [h[k - 1], h[k], h[k], h[k - 1]], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.03), Vector2(0, 0.03)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
		last = off
	pen.bold = false


func _front_towers() -> void:
	_stairs(Vector2(-1, -1))
	_stairs(Vector2(1, 1))
	_stairs(Vector2(-1, 1))


func _end() -> void:
	g.towers._finish(tw, pen)
	pen = null
