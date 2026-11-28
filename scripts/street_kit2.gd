extends RefCounted
## The street world's kit, part two: what fills the plots of the docks, industrial yards, mountain pass and
## highway, and the big landmarks seen further off (skyscrapers, dock cranes, stadiums, an airport). Same rules
## as street_kit.gd: built from parts with random sizes, pencil with a few coloured-pencil touches, shadows
## always falling the same way (taller things throw longer ones).

const Kit = preload("res://scripts/street_kit.gd")
const PENCIL := Kit.PENCIL
const BOX_TINTS := [Color(0.78, 0.3, 0.22), Color(0.25, 0.45, 0.68), Color(0.35, 0.58, 0.4), Color(0.85, 0.65, 0.2), Color(0.55, 0.55, 0.58), Color(0.62, 0.35, 0.55)]
const WATER := Color(0.3, 0.5, 0.75)
const GRASS := Color(0.38, 0.6, 0.32)
const CROPS := [Color(0.42, 0.62, 0.3), Color(0.8, 0.68, 0.3), Color(0.6, 0.5, 0.3)]
const PAPER_FILL := Color(0.98, 0.975, 0.96, 0.92)


# ---------------------------------------------------------------- docks

## Shipping containers in rows with aisles between, some stacked (a second box offset on top), coloured in.
static func containers(jobs: Array, f: Dictionary, r: RandomNumberGenerator, later = null) -> void:
	var w: float = f["w"]
	var d: float = f["d"] * r.randf_range(0.8, 0.98)
	var long := r.randf() < 0.5  # rows along the street or running back from it
	var cl := 38.0
	var cw := 12.0
	var y := 6.0
	while y + (cw if long else cl) < d:
		var yy := y
		if later != null:  # a row a step (a whole yard at once was up to 23 ms on a phone)
			later.append(func(): _container_row(jobs, f, r, yy, long, cl, cw, w))
		else:
			_container_row(jobs, f, r, yy, long, cl, cw, w)
		y += (cw if long else cl) + (2.0 if r.randf() < 0.6 else 14.0)


static func _container_row(jobs: Array, f: Dictionary, r: RandomNumberGenerator, y: float, long: bool, cl: float, cw: float, w: float) -> void:
	var x := 6.0
	while x + (cl if long else cw) < w - 4.0:
		if r.randf() < 0.85:
			var x1 := x + (cl if long else cw)
			var y1 := y + (cw if long else cl)
			var stack := r.randi_range(1, 3)
			var foot := Kit.rect(f, x, y, x1, y1)
			Kit.shadow(jobs, foot, 7.0 * stack)
			var tint: Color = BOX_TINTS[r.randi() % BOX_TINTS.size()]
			jobs.append(["fill", foot, Color(tint, 0.38)])  # (a rectangle)
			Kit.hand(jobs, foot, r, 1.1, 0.75)
			for k in 3:  # corrugation
				var t := (k + 1) / 4.0
				if long:
					Kit.line(jobs, Kit.at(f, lerpf(x, x1, t), y + 1), Kit.at(f, lerpf(x, x1, t), y1 - 1), r, 0.6, 0.3)
				else:
					Kit.line(jobs, Kit.at(f, x + 1, lerpf(y, y1, t)), Kit.at(f, x1 - 1, lerpf(y, y1, t)), r, 0.6, 0.3)
		x += (cl if long else cw) + (2.0 if r.randf() < 0.8 else 10.0)


# ---------------------------------------------------------------- industrial

## A fenced yard: a fence of posts and wire round it with a gate, and stuff in it: pallet stacks, skips,
## tyre piles, coils.
static func yard(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"] * r.randf_range(0.8, 0.98)
	var gate := clampf(r.randf_range(0.2, 0.6) * w, 14.0, w - 48.0)  # (on a narrow yard the fence never doubles back)
	var fence := PackedVector2Array([Kit.at(f, gate + 30.0, 4), Kit.at(f, w - 4, 4), Kit.at(f, w - 4, d), Kit.at(f, 4, d), Kit.at(f, 4, 4), Kit.at(f, gate, 4)])
	jobs.append(["poly_c", fence, 1.0, Color(PENCIL, 0.55)])
	for k in fence.size() - 1:  # posts
		var a := fence[k]
		var b := fence[k + 1]
		var n := int(a.distance_to(b) / 14.0)
		for j in n + 1:
			jobs.append(["disc", a.lerp(b, float(j) / maxf(1.0, n)), 1.5, Color(PENCIL, 0.7)])
	var taken: Array = []
	for k in r.randi_range(4, 9):
		var kind := r.randi() % 4
		var c := Vector2(r.randf_range(20.0, w - 20.0), r.randf_range(22.0, d - 18.0))
		var clash := false
		for t in taken:
			if (t as Vector2).distance_to(c) < 30.0:
				clash = true
		if clash:
			continue
		taken.append(c)
		var p := Kit.at(f, c.x, c.y)
		var u: Vector2 = f["u"]
		match kind:
			0:  # pallets, stacked
				for s in r.randi_range(1, 3):
					var b := Kit._obox(p + Vector2(s * 1.5, -s * 1.5), u, Vector2(10, 8))
					Kit.hand(jobs, b, r, 1.0, 0.65)
				for j in 3:
					Kit.line(jobs, p + u * (-8 + j * 8) - u.orthogonal() * 7, p + u * (-8 + j * 8) + u.orthogonal() * 7, r, 0.7, 0.4)
			1:  # a skip
				var b := Kit._obox(p, u, Vector2(16, 9))
				Kit.shadow(jobs, b, 6.0)
				Kit.fill(jobs, b, Color(BOX_TINTS[3], 0.4))
				Kit.hand(jobs, b, r, 1.2, 0.75)
				Kit.hand(jobs, Kit._obox(p, u, Vector2(12, 6)), r, 0.8, 0.45)
			2:  # a pile of tyres
				for j in r.randi_range(3, 6):
					var q := p + Vector2(r.randf_range(-10, 10), r.randf_range(-10, 10))
					jobs.append(["ring", q, 6.0, 1.6, Color(PENCIL, 0.7)])
					jobs.append(["ring", q, 2.5, 1.0, Color(PENCIL, 0.45)])
			_:  # cable drums
				jobs.append(["disc", p + Kit.SUN * 5.0, 10.0, Color(0.12, 0.12, 0.16, 0.08)])
				jobs.append(["disc", p, 10.0, PAPER_FILL])
				jobs.append(["ring", p, 10.0, 1.3, Color(PENCIL, 0.75)])
				jobs.append(["ring", p, 4.0, 1.0, Color(PENCIL, 0.5)])


# ---------------------------------------------------------------- mountain pass and highway

## Woods: a dense clump of trees of different sizes.
static func forest(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var placed: Array = []
	for k in int(w * d / 900.0):
		var rad := r.randf_range(10.0, 24.0)
		var c := Vector2(r.randf_range(rad, w - rad), r.randf_range(rad, d - rad))
		var ok := true
		for q in placed:
			if (q as Vector3).z + rad > Vector2(q.x, q.y).distance_to(c) * 1.4:
				ok = false
				break
		if not ok:
			continue
		placed.append(Vector3(c.x, c.y, rad))
		Kit.tree(jobs, Kit.at(f, c.x, c.y), rad, r)


## Boulders: rough many-sided stones, shaded on the side away from the sun, with a few pebbles.
static func rocks(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	for k in r.randi_range(3, 7):
		var c := Kit.at(f, r.randf_range(20.0, w - 20.0), r.randf_range(20.0, d - 20.0))
		var rad := r.randf_range(8.0, 22.0)
		var stone := PackedVector2Array()
		var n := r.randi_range(6, 9)
		for j in n:
			stone.append(c + Vector2.from_angle(j / float(n) * TAU + r.randf_range(-0.2, 0.2)) * rad * r.randf_range(0.7, 1.1))
		Kit.shadow(jobs, stone, rad * 0.6)
		Kit.fill(jobs, stone, PAPER_FILL)
		var shade := PackedVector2Array()
		for q in stone:
			if (q - c).dot(Kit.SUN) > 0.0:
				shade.append(q)
		shade.append(c)
		if shade.size() >= 3:
			Kit.hatch(jobs, Geometry2D.convex_hull(shade), 3.0, -0.8, Color(PENCIL, 0.3), 1.0)
		Kit.hand(jobs, stone, r, 1.3, 0.8)
		for j in 3:
			jobs.append(["disc", c + Vector2(r.randf_range(-rad * 2, rad * 2), r.randf_range(-rad * 2, rad * 2)), r.randf_range(1.0, 2.2), Color(PENCIL, 0.5)])


## A viewpoint lay-by: a small paved bay off the road with two parking spaces, a bench and a coin telescope.
static func viewpoint(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var bay := PackedVector2Array()
	for k in 13:
		var t := k / 12.0
		bay.append(Kit.at(f, 10.0 + t * (w - 20.0), 4.0 + sin(t * PI) * 46.0))
	jobs.append(["poly_c", bay, 1.4, Color(PENCIL, 0.7)])
	for k in 3:
		var x := w * 0.3 + k * 28.0
		Kit.line(jobs, Kit.at(f, x, 6), Kit.at(f, x, 36), r, 0.9, 0.45)
	Kit.bench(jobs, Kit.at(f, w * 0.75, 40), Vector2(f["n"]).angle() + PI * 0.5, r)
	var tel := Kit.at(f, w * 0.62, 44)
	jobs.append(["disc", tel, 2.4, Color(PENCIL, 0.75)])
	Kit.line(jobs, tel, tel + Vector2(f["n"]) * 9.0, r, 1.6, 0.7)
	forest(jobs, {"o": Kit.at(f, 0, 70), "u": f["u"], "n": f["n"], "w": w, "d": maxf(30.0, float(f["d"]) - 70.0)}, r)  # trees behind


# ---------------------------------------------------------------- landmarks (big, further from the road)

## A dock crane: rails along the quay, the gantry's legs, the long boom reaching out over the water with its
## bracing zigzag and the cab, and its shadow.
static func crane(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.line(jobs, Kit.at(f, 0, d * 0.25), Kit.at(f, w, d * 0.25), r, 1.4, 0.6)  # the rails
	Kit.line(jobs, Kit.at(f, 0, d * 0.45), Kit.at(f, w, d * 0.45), r, 1.4, 0.6)
	var x := w * r.randf_range(0.35, 0.65)
	var legs := Kit.rect(f, x - 20, d * 0.22, x + 20, d * 0.48)
	Kit.shadow(jobs, legs, 60.0)
	Kit.hand(jobs, legs, r, 1.6, 0.8)
	Kit.line(jobs, legs[0], legs[2], r, 1.0, 0.5)
	Kit.line(jobs, legs[1], legs[3], r, 1.0, 0.5)
	var boom := Kit.rect(f, x - 6, 0, x + 6, d)
	var moved := PackedVector2Array()
	for q in boom:
		moved.append(q + Kit.SUN * 90.0)
	Kit.fill(jobs, moved, Color(0.12, 0.12, 0.16, 0.07))
	Kit.fill(jobs, boom, Color(BOX_TINTS[3], 0.35))
	Kit.hand(jobs, boom, r, 1.4, 0.85)
	var zz := PackedVector2Array()
	var k := 0
	var y := 0.0
	while y < d:
		zz.append(Kit.at(f, x + (5.0 if k % 2 == 0 else -5.0), y))
		y += 10.0
		k += 1
	jobs.append(["poly_c", zz, 0.8, Color(PENCIL, 0.55)])
	var cab := Kit.rect(f, x - 9, d * 0.32, x + 9, d * 0.4)
	Kit.fill(jobs, cab, PAPER_FILL)
	Kit.hand(jobs, cab, r, 1.2, 0.8)


static func _round_rect(c: Vector2, u: Vector2, v: Vector2, hx: float, hy: float, rad: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	rad = clampf(rad, 0.0, minf(hx, hy))
	var corners := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for k in 4:
		var e: Vector2 = corners[k]
		var cc := c + u * e.x * (hx - rad) + v * e.y * (hy - rad)
		var a0 := k * PI * 0.5
		for j in (6 if rad > 0.5 else 1):
			var a := a0 + j / 5.0 * PI * 0.5 if rad > 0.5 else a0 + PI * 0.25
			var dir := Vector2(cos(a), sin(a))
			out.append(cc + (u * dir.x + v * dir.y) * (rad if rad > 0.5 else 0.0))
	return out


