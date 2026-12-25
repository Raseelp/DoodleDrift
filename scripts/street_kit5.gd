extends RefCounted
## The street world's kit, part five (docs/open-road-plan.md, 2): what came to the fuller open road. In town the market street,
## the burger place, the small hotel, the playground, the bus station and the funfair; the suburb's church, allotments and
## school; the docks' fishing harbour and lighthouse; along the highway wind turbines and sheep; in the industry goods wagons,
## pipes and fuller yards. All of it on a lot's frame f, as the other kits. What turns or waves is handed to roadside_life.gd.
## Switches: open_more.gd.

const Kit = preload("res://scripts/street_kit.gd")
const Kit2 = preload("res://scripts/street_kit2.gd")
const Kit3 = preload("res://scripts/street_kit3.gd")
const Ink = preload("res://scripts/ink.gd")
const Sites = preload("res://scripts/rush_sites.gd")
const PENCIL := Kit.PENCIL
const SHADE := Color(0.12, 0.12, 0.16, 0.12)

const WHITE := Color(0.975, 0.97, 0.95)
const CREAM := Color(0.97, 0.93, 0.83)
const RED := Color(0.86, 0.27, 0.24)
const BLUE := Color(0.3, 0.5, 0.8)
const NAVY := Color(0.16, 0.24, 0.42)
const GOLD := Color(0.96, 0.76, 0.26)
const TEAL := Color(0.3, 0.62, 0.62)
const ROSE := Color(0.95, 0.6, 0.68)
const PLUM := Color(0.5, 0.38, 0.68)
const LEAF := Color(0.5, 0.72, 0.4)
const GREY := Color(0.72, 0.74, 0.77)
const WOOD := Color(0.8, 0.62, 0.42)
const GLASSY := Color(0.62, 0.78, 0.88)
const BULB := Color(1.0, 0.86, 0.36)
const TINTS := [RED, GOLD, TEAL, ROSE, BLUE, PLUM]


# ---------------------------------------------------------------- brushes

## A patch of solid paint on an upright face.
static func flat(pen, a: Vector2, b: Vector2, h0: float, h1: float, col: Color, side := Ink.NO_SIDE, shade := 3.0) -> void:
	var was: bool = pen.bold
	pen.bold = shade >= 3.0 and shade < 3.01
	pen.quad([a, b, b, a], [h0, h0, h1, h1], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, col, [shade, shade, shade, shade], side)
	pen.bold = was


## A round patch facing whoever looks.
static func blob(pen, at: Vector2, h: float, rad: float, col: Color, shade := 3.0) -> void:
	var was: bool = pen.bold
	pen.bold = shade >= 3.0 and shade < 3.01
	var n := 8 if rad > 3.0 else 6
	var last := Vector2.ZERO
	for k in n + 1:
		var a := Vector2.from_angle(k * TAU / n) * rad
		if k > 0:
			for q: Vector2 in [Vector2.ZERO, last, a]:
				pen._corner(at + pen.across * q.x + pen.away * q.y * pen.lean.x, h + q.y * pen.lean.y, Vector2(0.1, 0.1), Ink.PLAIN, col, shade, Ink.NO_SIDE)
		last = a
	pen.bold = was


static func ball(pen, at: Vector2, h: float, rad: float, col: Color) -> void:
	blob(pen, at, h, rad + 1.0, Ink.INK)
	blob(pen, at, h, rad, col)


static func bulb(pen, at: Vector2, h: float, rad: float) -> void:
	blob(pen, at, h, rad, BULB, Ink._lamp_of(BULB))


## A pointed roof in stripes, from `rad` at h0 up to `top` at h1.
static func cone(pen, at: Vector2, rad: float, h0: float, h1: float, one: Color, two: Color, n: int, top := 0.0) -> void:
	var parts := range(n)
	parts.sort_custom(func(x: int, y: int) -> bool: return Vector2.from_angle((x + 0.5) * TAU / n).dot(pen.away) > Vector2.from_angle((y + 0.5) * TAU / n).dot(pen.away))
	for k: int in parts:  # (the far side first)
		var a := Vector2.from_angle(k * TAU / n)
		var b := Vector2.from_angle((k + 1) * TAU / n)
		var d: float = Ink.dark((a + b).normalized()) * 0.35
		pen.quad([at + a * rad, at + b * rad, at + b * top, at + a * top], [h0, h0, h1, h1], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.06, 0.2), Vector2(0.04, 0.2)], Ink.PLAIN, one if k % 2 == 0 else two, [d, d, d, d])
		if k % 2 == 0:
			pen.line(at + a * rad, at + a * top, h0 + 0.2, h1 + 0.2, 0.7, Ink.INK, 0.0)
	pen.trace(Ink.ring(at, rad, n), [h0], 1.4)


## A level board.
static func plate(pen, q: PackedVector2Array, h: float, col: Color, w := 1.2) -> void:
	pen.quad([q[0], q[1], q[2], q[3]], [h, h, h, h], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, col, [0.05, 0.05, 0.05, 0.05])
	for k in 4:
		pen.line(q[k], q[(k + 1) % 4], h, h, w)


## A board facing the camera with a word on it, its middle at p, from h0 to h1.
static func sign_(pen, p: Vector2, half: float, h0: float, h1: float, text: String, size: float, back: Color, ink: Color) -> void:
	var u: Vector2 = pen.across
	pen.small_box(Ink._ob(p, u, half, 2.0), h0, h1, Ink.PLAIN, back, back, 1.6)
	word(pen, text, p - pen.away * 2.6, (h0 + h1) * 0.5, u, size, ink)


static func word(pen, text: String, at: Vector2, mid: float, u: Vector2, size: float, ink: Color) -> void:
	var was: bool = pen.bold
	pen.bold = true
	var x := -(text.length() * 0.86 - 0.24) * 0.5
	for ch in text:
		for part: Array in Sites.LETTERS.get(ch, []):
			for k in range(0, part.size() - 2, 2):
				var p := Vector2(x + float(part[k]), float(part[k + 1]) - 0.5) * size
				var q := Vector2(x + float(part[k + 2]), float(part[k + 3]) - 0.5) * size
				var d := (q - p).normalized() * size * 0.09
				p -= d * 0.8
				q += d * 0.8
				var n := d.orthogonal()
				pen.quad([at + u * (p.x - n.x), at + u * (q.x - n.x), at + u * (q.x + n.x), at + u * (p.x + n.x)], [mid + p.y - n.y, mid + q.y - n.y, mid + q.y + n.y, mid + p.y + n.y],
					[Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, ink, [3.0, 3.0, 3.0, 3.0])
		x += 0.86
	pen.bold = was


static func loose(jobs: Array) -> void:
	(jobs[-1] as Array).append("loose")


## Something round on the ground, its shade beside it.
static func shade(jobs: Array, p: Vector2, rad: float) -> void:
	jobs.append(["disc", p + Kit.SUN * rad * 0.4, rad, SHADE])


## A paved lot with its edge drawn by hand.
static func paved(jobs: Array, f: Dictionary, r: RandomNumberGenerator, x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	var q := Kit.rect(f, x0, y0, x1, y1)
	Kit.fill(jobs, q, col)
	Kit.hand(jobs, q, r, 1.2, 0.55)


## A hedge or fence along lot points a to b, in short lengths.
static func edge(jobs: Array, f: Dictionary, a: Vector2, b: Vector2, h: float, tint := Color.TRANSPARENT) -> void:
	var p := Kit.at(f, a.x, a.y)
	var q := Kit.at(f, b.x, b.y)
	for c: Array in Kit.cut(p, q):
		Kit.stand(jobs, Kit._obox((c[0] + c[1]) * 0.5, (q - p).normalized(), Vector2((c[0] as Vector2).distance_to(c[1]) * 0.5, 2.5)), h, func(pen) -> void:
			if tint.a > 0.0:
				pen.hedge(c[0], c[1], 6.0, h, tint)
			else:
				pen.fence(c[0], c[1], h, 9.0, 2))


# ---------------------------------------------------------------- in town

## A market street: two rows of stalls along a way between them, paper flags over it. People: `who` gets their places.
static func market(jobs: Array, f: Dictionary, r: RandomNumberGenerator, who: Array) -> void:
	var w: float = f["w"]
	var d := minf(float(f["d"]), 176.0)
	var u: Vector2 = f["u"]
	paved(jobs, f, r, 3, 3, w - 3, d - 3, Color(0.95, 0.89, 0.78, 0.75))
	for k in int(w / 26.0):  # its paving
		Kit.line(jobs, Kit.at(f, 14 + k * 26, 6), Kit.at(f, 14 + k * 26, d - 6), r, 0.7, 0.16)
	var rows := [34.0, 88.0] if d < 140.0 else [34.0, 92.0, 142.0]
	for y: float in rows:
		var x := 28.0
		while x < w - 24.0:
			if r.randf() < 0.9:
				stall(jobs, Kit.at(f, x, y + r.randf_range(-3, 3)), u.angle() + r.randf_range(-0.05, 0.05), r)
			if r.randf() < 0.6:
				who.append(Kit.at(f, x + r.randf_range(-10, 10), y + 24.0))
			x += r.randf_range(50.0, 58.0)
	for y: float in [62.0] if rows.size() == 2 else [62.0, 118.0]:
		var a := Kit.at(f, 12, y)
		var b := Kit.at(f, w - 12, y)
		Kit.stand(jobs, Ink._ob((a + b) * 0.5, u, a.distance_to(b) * 0.5, 2.0), 44.0, func(pen) -> void: flags(pen, a, b, 42.0))
		loose(jobs)
		for k in 2:
			Kit.shine(a.lerp(b, 0.25 + k * 0.5), 38.0, Color(1.0, 0.84, 0.56), 92.0)


## A string of paper flags from a to b.
static func flags(pen, a: Vector2, b: Vector2, h: float) -> void:
	pen.upright(a, 0.0, h + 1.0, 1.3, pen.across)
	pen.upright(b, 0.0, h + 1.0, 1.3, pen.across)
	var n := maxi(4, int(a.distance_to(b) / 11.0))
	var last := a
	var lh := h
	for j in range(1, n + 1):
		var t := float(j) / n
		var now := a.lerp(b, t)
		var nh := h - sin(t * PI) * 10.0
		pen.line(last, now, lh, nh, 0.7, Ink.INK, 0.0)
		flat(pen, last.lerp(now, 0.2), last.lerp(now, 0.8), minf(lh, nh) - 7.0, minf(lh, nh) - 0.5, [RED, GOLD, TEAL, WHITE, BLUE][j % 5])
		last = now
		lh = nh


static func stall(jobs: Array, c: Vector2, ang: float, r: RandomNumberGenerator) -> void:
	var u := Vector2.from_angle(ang)
	var foot := Ink._ob(c, u, 21.0, 12.0)
	var tint: Color = Kit.AWNINGS[r.randi() % Kit.AWNINGS.size()]
	var goods: Color = [Color(0.95, 0.6, 0.25), Color(0.85, 0.3, 0.28), LEAF, GOLD][r.randi() % 4]
	Kit.shadow(jobs, foot, 14.0)
	Kit.stand(jobs, foot, 29.0, func(pen) -> void:
		pen.small_box(Ink._ob(c, u, 18.0, 9.0), 0.0, 9.0, Ink.PLAIN, Color(0.84, 0.64, 0.44), goods, 1.3)
		for q: Vector2 in foot:
			pen.upright(q, 0.0, 21.0, 1.1, pen.across)
		pen.pitched(foot, 20.0, 8.0, tint, 0.0, Color(0.96, 0.94, 0.9), 1.5, Ink.PLAIN))
	loose(jobs)


## A burger place: a lane round it with cars waiting, tables under parasols, and a burger on a pole.
static func burger(jobs: Array, f: Dictionary, r: RandomNumberGenerator, who: Array) -> void:
	var w: float = f["w"]
	var d := minf(float(f["d"]), 190.0)
	paved(jobs, f, r, 3, 3, w - 3, d - 3, Color(0.97, 0.86, 0.66, 0.5))
	var c := Vector2(w * 0.5, d * 0.52)
	var lane := Kit.rect(f, c.x - 66, c.y - 52, c.x + 66, c.y + 52)
	jobs.append(["poly_c", _closed(lane), 25.0, Color(0.36, 0.38, 0.44, 0.16)])
	for s: float in [-1.0, 1.0]:
		jobs.append(["poly_c", _closed(Kit.rect(f, c.x - 66 - 13 * s, c.y - 52 - 13 * s, c.x + 66 + 13 * s, c.y + 52 + 13 * s)), 1.3, Color(GOLD, 0.95)])
	Kit.car(jobs, Kit.at(f, c.x + 66, c.y - 12), Vector2(f["n"]).angle(), r)
	Kit.car(jobs, Kit.at(f, c.x + 66, c.y + 34), Vector2(f["n"]).angle(), r)
	Kit.car(jobs, Kit.at(f, c.x - 14, c.y + 52), Vector2(f["u"]).angle() + PI, r)
	var foot := Kit.rect(f, c.x - 42, c.y - 28, c.x + 42, c.y + 28)
	Kit.shadow(jobs, foot, 30.0)
	Kit.stand(jobs, foot, 40.0, func(pen) -> void:
		pen.box(foot, 0.0, 22.0, Ink.PLAIN, RED, CREAM, 2.2)
		for k in 4:  # its windows, all round
			var a := foot[k]
			var b := foot[(k + 1) % 4]
			var out := ((a + b) * 0.5 - Kit.at(f, c.x, c.y)).normalized()
			var n := int(a.distance_to(b) / 17.0)
			for j in n:
				flat(pen, a.lerp(b, (j + 0.18) / n) + out * 0.6, a.lerp(b, (j + 0.82) / n) + out * 0.6, 4.0, 14.0, Color(1.0, 0.93, 0.72), out.angle(), Ink._lamp_of(Color(1.0, 0.93, 0.72)))
		pen.pitched(Kit.rect(f, c.x - 46, c.y - 32, c.x + 46, c.y + 32), 22.0, 15.0, Color(0.8, 0.34, 0.28), 1.0, CREAM, 2.0)
		pen.small_box(Ink._ob(Kit.at(f, c.x, c.y), f["u"], 8.0, 5.0), 34.0, 43.0, Ink.PLAIN, GREY, GREY, 1.2))
	for k in 3:
		parasol(jobs, Kit.at(f, 16 + k * 25, d - 16), [RED, GOLD][k % 2])
		who.append(Kit.at(f, 26 + k * 25, d - 10))
	var post := Kit.at(f, w - 20, 18)
	Kit.stand(jobs, Ink._ob(post, Vector2.RIGHT, 5.0, 3.0), 74.0, func(pen) -> void:
		pen.small_box(Ink._ob(post, pen.across, 2.2, 2.2), 0.0, 40.0, Ink.PLAIN, GREY, GREY, 1.1)
		pen.small_box(Ink._ob(post, pen.across, 18.0, 2.4), 38.0, 76.0, Ink.PLAIN, RED, RED, 1.6)
		var p: Vector2 = post - pen.away * 3.0
		for q: Array in [[11.0, 49.0, 53.0, Color(0.9, 0.64, 0.32)], [13.0, 53.0, 55.5, LEAF], [12.0, 55.5, 59.5, Color(0.42, 0.26, 0.18)], [12.5, 59.5, 61.5, GOLD], [12.0, 61.5, 66.0, Color(0.9, 0.64, 0.32)], [8.5, 66.0, 69.0, Color(0.9, 0.64, 0.32)]]:
			flat(pen, p - pen.across * float(q[0]), p + pen.across * float(q[0]), q[1], q[2], q[3])
		word(pen, "EAT", p, 43.5, pen.across, 6.5, WHITE))
	loose(jobs)
	for e: float in [-1.0, 1.0]:  # (its windows' light on the ground round it)
		Kit.shine(Kit.at(f, c.x + 40.0 * e, c.y - 30.0), 12.0, Color(1.0, 0.84, 0.56), 74.0)
	Kit.shine(post, 56.0, Color(1.0, 0.3, 0.2), 54.0, "sign")


static func _closed(q: PackedVector2Array) -> PackedVector2Array:
	var o := q.duplicate()
	o.append(q[0])
	return o


static func parasol(jobs: Array, at: Vector2, tint: Color) -> void:
	shade(jobs, at, 11.0)
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 8.0, 8.0), 22.0, func(pen) -> void:
		pen.drum(at, 5.0, 0.0, 6.0, WHITE, WHITE, -pen.away, 0.9)
		pen.upright(at, 6.0, 20.0, 1.0, pen.across)
		cone(pen, at, 12.0, 15.0, 21.0, tint, WHITE, 8))
	loose(jobs)


## A small hotel: rows of windows with little balconies, a canopy over its door, its name on the roof. Its flags: `wave`.
static func hotel(jobs: Array, f: Dictionary, r: RandomNumberGenerator, wave: Array) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var bw := minf(w - 16.0, 128.0)
	var bd := minf(d - 46.0, 64.0)
	var x := (w - bw) * 0.5
	var h := clampf(r.randf_range(54.0, 66.0), 22.0, maxf(22.0, Kit.most - 14.0))
	var foot := Kit.rect(f, x, 26, x + bw, 26 + bd)
	var tint: Color = [Color(0.96, 0.86, 0.72), Color(0.86, 0.9, 0.86), Color(0.95, 0.8, 0.74)][r.randi() % 3]
	paved(jobs, f, r, x - 4, 3, x + bw + 4, 26, Color(0.9, 0.86, 0.8, 0.8))
	Kit.shadow(jobs, foot, h)
	Kit.stand(jobs, foot, h + 14.0, func(pen) -> void:
		pen.quiet = true
		pen.box(foot, 0.0, h, Ink.WINDOWS, tint, Color(0.9, 0.88, 0.84), 2.6)
		pen.quiet = false  # (the next house is drawn with the same pen)
		for k in 4:
			var a := foot[k]
			var b := foot[(k + 1) % 4]
			var out := ((a + b) * 0.5 - (foot[0] + foot[2]) * 0.5).normalized()
			if out.dot(pen.away) > 0.1:
				continue
			var y := 14.0
			while y < h - 6.0:  # a ledge a floor
				pen.line(a + out * 1.6, b + out * 1.6, y, y, 1.1)
				y += 15.0
		pen.pitched(Kit.rect(f, x - 3, 23, x + bw + 3, 29 + bd), h, 10.0, Color(0.56, 0.62, 0.72), 1.0, tint, 2.0)
		var top := Kit.at(f, x + bw * 0.5, 26 + bd * 0.5)
		sign_(pen, top, 27.0, h + 8.0, h + 21.0, "HOTEL", 8.5, NAVY, WHITE))
	var door := Kit.rect(f, x + bw * 0.5 - 15, 8, x + bw * 0.5 + 15, 26)
	Kit.stand(jobs, door, 17.0, func(pen) -> void:
		for q: Vector2 in [door[0], door[1]]:
			pen.upright(q, 0.0, 14.0, 1.2, pen.across)
		pen.small_box(door, 13.0, 17.0, Ink.PLAIN, RED, RED, 1.3))
	loose(jobs)
	Kit.shine(Kit.at(f, x + bw * 0.5, 12), 14.0, Color(1.0, 0.84, 0.56), 78.0)
	for s: float in [-1.0, 1.0]:
		Kit.tree(jobs, Kit.at(f, x + bw * 0.5 + s * 30.0, 14), 6.0, r, 1)
	for k in 3:
		wave.append([Kit.at(f, x + bw * (0.2 + k * 0.3), 12), 34.0, [RED, BLUE, GOLD][k]])
	if d > bd + 70.0:  # its garden, with a pool
		var pool := Kit.rect(f, x + 14, 44 + bd, x + 64, minf(70 + bd, d - 6))
		Kit.fill(jobs, Kit.rect(f, x + 2, 34 + bd, x + bw - 2, d - 3), Color(LEAF, 0.2))
		Kit.fill(jobs, pool, Color(0.45, 0.72, 0.88, 0.85))
		Kit.hand(jobs, pool, r, 1.3, 0.8)
		for k in 2:
			parasol(jobs, Kit.at(f, x + 80 + k * 24, 52 + bd), [WHITE, GOLD][k])


## A playground, nobody in it: a climbing tower with its slide, swings, a seesaw, a sandpit.
static func playground(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.fill(jobs, Kit.rect(f, 3, 3, w - 3, d - 3), Color(LEAF, 0.26))
	var c := Kit.at(f, w * 0.5, d * 0.5)
	var rad := minf(w, d) * 0.38
	jobs.append(["disc", c, rad, Color(0.52, 0.76, 0.8, 0.5)])
	jobs.append(["ring", c, rad, 1.6, Color(PENCIL, 0.7)])
	var sand := c + Vector2(f["u"]) * rad * 0.4 + Vector2(f["n"]) * rad * 0.4
	jobs.append(["disc", sand, rad * 0.34, Color(0.98, 0.84, 0.5, 0.8)])
	jobs.append(["ring", sand, rad * 0.34, 1.2, Color(PENCIL, 0.6)])
	for e: Array in [[Vector2(3, 3), Vector2(3, d - 3)], [Vector2(3, d - 3), Vector2(w - 3, d - 3)], [Vector2(w - 3, d - 3), Vector2(w - 3, 3)]]:
		edge(jobs, f, e[0], e[1], 7.0, Kit.LEAVES[1])
	var ac: Vector2 = Ink.across
	var a: Vector2 = c - ac * rad * 0.42 + Ink.away * rad * 0.35
	Kit.stand(jobs, Ink._ob(a, ac, 12.0, 10.0), 40.0, func(pen) -> void:
		for e: Vector2 in [Vector2(-10, 9), Vector2(10, 9), Vector2(-10, -9), Vector2(10, -9)]:
			pen.upright(a + ac * e.x + pen.away * e.y, 0.0, 30.0, 1.4, pen.across)
		plate(pen, Ink._ob(a, ac, 11.0, 10.0), 17.0, GOLD)
		var v: Vector2 = pen.away * 5.0
		var p: Vector2 = a + ac * 10.0
		var q: Vector2 = a + ac * 42.0
		pen.quad([p - v, q - v, q + v, p + v], [17.0, 2.0, 2.0, 17.0], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, RED, [0.0, 0.0, 0.0, 0.0])
		pen.line(p - v, q - v, 18.5, 3.5, 1.4)
		pen.line(p + v, q + v, 18.5, 3.5, 1.4)
		pen.pitched(Ink._ob(a, ac, 13.0, 12.0), 29.0, 10.0, TEAL, 1.0, WHITE, 1.4, Ink.PLAIN))
	var b: Vector2 = c - ac * rad * 0.1 - Ink.away * rad * 0.45
	Kit.stand(jobs, Ink._ob(b, ac, 22.0, 6.0), 26.0, func(pen) -> void:  # swings
		for e: float in [-20.0, 20.0]:
			for s: float in [-6.0, 6.0]:
				pen.stroke(b + ac * e + pen.away * s, b + ac * e, 0.0, 25.0, pen.across * 1.1, 0.0)
		pen.line(b - ac * 20.0, b + ac * 20.0, 25.0, 25.0, 1.4)
		for e: float in [-9.0, 8.0]:
			for s: float in [-3.0, 3.0]:
				pen.line(b + ac * (e + s), b + ac * (e + s) + ac * 0.3, 7.0, 25.0, 0.7, Ink.INK, 0.0)
			plate(pen, Ink._ob(b + ac * e, ac, 3.8, 2.0), 7.0, RED, 0.8))
	loose(jobs)
	var s_: Vector2 = c + ac * rad * 0.5 + Ink.away * rad * 0.3
	Kit.stand(jobs, Ink._ob(s_, ac, 14.0, 3.0), 12.0, func(pen) -> void:  # a seesaw
		pen.small_box(Ink._ob(s_, ac, 1.6, 3.0), 0.0, 6.0, Ink.PLAIN, BLUE, BLUE, 1.0)
		pen.stroke(s_ - ac * 15.0, s_ + ac * 15.0, 2.0, 10.0, pen.away * 1.6, 0.0, Ink.NO_SIDE, GOLD.darkened(0.1)))
	loose(jobs)
	for k in 5:
		Kit.tree(jobs, Kit.at(f, [12.0, w - 12.0, w - 14.0, 14.0, w * 0.5][k], [14.0, 16.0, d - 14.0, d - 12.0, d - 11.0][k]), r.randf_range(9.0, 13.0), r, 0)


## A bus station: slanting bays under long roofs, buses in some, the hall behind with its clock.
static func buses(jobs: Array, f: Dictionary, r: RandomNumberGenerator, who: Array) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	paved(jobs, f, r, 3, 3, w - 3, d - 3, Color(0.86, 0.86, 0.88, 0.7))
	var slant := (Vector2(f["u"]) * 0.62 + Vector2(f["n"])).normalized()
	var n := int((w - 70.0) / 62.0)
	for k in n + 1:
		var p := Kit.at(f, 26 + k * 62, 26)
		var isle := PackedVector2Array([p, p + Vector2(f["u"]) * 15.0, p + Vector2(f["u"]) * 15.0 + slant * 104.0, p + slant * 104.0])
		Kit.fill(jobs, isle, Color(0.96, 0.94, 0.88, 0.95))
		Kit.hand(jobs, isle, r, 1.2, 0.75)
		var c := p + Vector2(f["u"]) * 7.5 + slant * 54.0
		var roof := Ink._ob(c, slant, 46.0, 8.5)
		Kit.shadow(jobs, roof, 14.0)
		Kit.stand(jobs, roof, 27.0, func(pen) -> void:
			for e: float in [-34.0, 0.0, 34.0]:
				pen.upright(c + slant * e, 0.0, 20.0, 1.6, pen.across)
			pen.small_box(roof, 20.0, 23.0, Ink.PLAIN, [TEAL, GOLD][k % 2], [TEAL, GOLD][k % 2], 1.6))
		if r.randf() < 0.7:
			who.append(c + slant * r.randf_range(-36.0, 36.0) + slant.orthogonal() * 11.0)
		if k < n and r.randf() < 0.72:
			var b := p + Vector2(f["u"]) * 38.0 + slant * r.randf_range(50.0, 60.0)
			var bus := Kit3.obox(b, slant, Vector2(37.0, 10.0))
			Kit.shadow(jobs, bus, 12.0)
			Kit3._stand_bus(jobs, bus, r)
	var hall := Kit.rect(f, w * 0.18, d - 62, w * 0.82, d - 16)
	Kit.shadow(jobs, hall, 30.0)
	Kit.stand(jobs, hall, 40.0, func(pen) -> void:
		pen.quiet = true
		pen.box(hall, 0.0, 30.0, Ink.GLASS, Color(0.72, 0.85, 0.9), Color(0.9, 0.89, 0.86), 2.4)
		pen.quiet = false
		sign_(pen, (hall[0] + hall[2]) * 0.5, 22.0, 32.0, 46.0, "BUS", 10.0, NAVY, WHITE))
	var clock := Kit.at(f, w * 0.1, d - 36)
	Kit.stand(jobs, Ink._ob(clock, Vector2.RIGHT, 5.0, 5.0), 62.0, func(pen) -> void:
		pen.small_box(Ink._ob(clock, pen.across, 4.0, 4.0), 0.0, 46.0, Ink.PLAIN, CREAM, CREAM, 1.5)
		var p: Vector2 = clock - pen.away * 4.6
		blob(pen, p, 53.0, 10.0, Ink.INK)
		blob(pen, p, 53.0, 8.6, WHITE, Ink._lamp_of(WHITE))
		pen.line(p, p + pen.across * 4.0, 53.0, 56.0, 1.2, Ink.INK, 0.0)
		pen.line(p, p - pen.across * 0.5, 53.0, 60.0, 1.0, Ink.INK, 0.0))
	loose(jobs)
	for k in 2:
		Kit.shine(Kit.at(f, w * (0.34 + k * 0.32), d - 72), 20.0, Color(0.95, 0.97, 1.0), 84.0)


## The funfair's ground: its gate, stalls, a striped tent, strings of lamps, a helter-skelter. The big wheel and the flying
## chairs stand on it (roadside_life.gd wheel, chairs: they turn). Returns where: {"wheel", "chairs", "k" (their size)}.
static func fair(jobs: Array, f: Dictionary, r: RandomNumberGenerator, who: Array, wave: Array) -> Dictionary:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.fill(jobs, Kit.rect(f, 3, 3, w - 3, d - 3), Color(0.6, 0.78, 0.48, 0.32))
	var path := Color(0.95, 0.88, 0.74, 0.95)
	jobs.append(["poly_c", PackedVector2Array([Kit.at(f, w * 0.5, 0), Kit.at(f, w * 0.5, d - 40)]), 34.0, path])
	jobs.append(["poly_c", PackedVector2Array([Kit.at(f, 36, d * 0.42), Kit.at(f, w - 36, d * 0.42)]), 28.0, path])
	jobs.append(["disc", Kit.at(f, w * 0.5, d * 0.42), 52.0, path])
	for e: Array in [[Vector2(4, 4), Vector2(w * 0.5 - 30, 4)], [Vector2(w * 0.5 + 30, 4), Vector2(w - 4, 4)], [Vector2(4, 4), Vector2(4, d - 4)], [Vector2(w - 4, 4), Vector2(w - 4, d - 4)], [Vector2(4, d - 4), Vector2(w - 4, d - 4)]]:
		edge(jobs, f, e[0], e[1], 9.0)
	var ga := Kit.at(f, w * 0.5 - 26, 6)
	var gb := Kit.at(f, w * 0.5 + 26, 6)
	Kit.stand(jobs, Ink._ob((ga + gb) * 0.5, f["u"], 28.0, 4.0), 58.0, func(pen) -> void:
		for p: Vector2 in [ga, gb]:
			pen.small_box(Ink._ob(p, f["u"], 4.0, 4.0), 0.0, 40.0, Ink.PLAIN, RED, RED, 1.5)
			cone(pen, p, 6.0, 40.0, 52.0, GOLD, RED, 8)
		sign_(pen, (ga + gb) * 0.5, 25.0, 30.0, 45.0, "FAIR", 10.5, NAVY, GOLD))
	loose(jobs)
	# the tent, back on the right
	var t := Kit.at(f, w * 0.78, d * 0.72)
	shade(jobs, t, 50.0)
	Kit.stand(jobs, Ink._ob(t, Vector2.RIGHT, 40.0, 40.0), 72.0, func(pen) -> void:
		var n := 16
		for k in n:
			var a := Vector2.from_angle(k * TAU / n) * 48.0
			var b := Vector2.from_angle((k + 1) * TAU / n) * 48.0
			var out := (a + b).normalized()
			var dk := 0.1 + Ink.dark(out) * 0.4
			pen.quad([t + a, t + b, t + b, t + a], [0.0, 0.0, 20.0, 20.0], [Vector2.ZERO, Vector2(0.14, 0), Vector2(0.14, 0.17), Vector2(0, 0.17)], Ink.PLAIN, RED if k % 2 == 0 else WHITE, [dk, dk, dk, dk], out.angle())
		pen.trace(Ink.ring(t, 48.0, n), [0.5], 1.4)
		cone(pen, t, 51.0, 20.0, 44.0, RED, WHITE, n, 15.0)
		cone(pen, t, 15.0, 44.0, 64.0, RED, WHITE, n))
	wave.append([t, 84.0, GOLD, 62.0])
	# the helter-skelter, back on the left
	var hs := Kit.at(f, w * 0.17, d * 0.74)
	shade(jobs, hs, 24.0)
	Kit.stand(jobs, Ink._ob(hs, Vector2.RIGHT, 18.0, 18.0), 104.0, func(pen) -> void:
		for k in 7:
			pen.drum(hs, 15.0 - k * 0.9, k * 11.0, (k + 1) * 11.0, [BLUE, WHITE][k % 2], WHITE, -pen.away, 1.2)
		var last := Vector2.INF
		var lh := 0.0
		for k in 41:  # the slide winding down it
			var a: float = k * TAU * 2.4 / 40.0 + 0.6
			var q := hs + Vector2.from_angle(a) * (17.5 - (1.0 - k / 40.0) * 4.0)
			var h := 72.0 - k * 1.7
			if last != Vector2.INF and (q - hs).dot(pen.away) < 5.0:
				pen.line(last, q, lh, h, 4.2, GOLD, 0.5)
				pen.line(last, q, lh - 2.6, h - 2.6, 1.0)
			last = q
			lh = h
		cone(pen, hs, 13.0, 77.0, 98.0, RED, GOLD, 10))
	for k in 7:  # stalls along the way across
		var x := lerpf(44.0, w - 44.0, k / 6.0)
		if absf(x - w * 0.5) < 50.0:
			continue
		stall(jobs, Kit.at(f, x, d * 0.42 - 32.0), Vector2(f["u"]).angle(), r)
		if r.randf() < 0.8:
			who.append(Kit.at(f, x + r.randf_range(-12, 12), d * 0.42 + r.randf_range(-8, 10)))
	for k in 6:
		who.append(Kit.at(f, w * 0.5 + r.randf_range(-40, 40), d * r.randf_range(0.1, 0.34)))
	var posts := [Vector2(w * 0.5 - 24, 60), Vector2(w * 0.5 + 24, 60), Vector2(w * 0.5 - 54, d * 0.42 + 24), Vector2(w * 0.5 + 54, d * 0.42 + 24), Vector2(60, d * 0.42 + 24), Vector2(w - 60, d * 0.42 + 24)]
	for e: Array in [[0, 1], [0, 2], [1, 3], [2, 4], [3, 5]]:
		var a := Kit.at(f, posts[e[0]].x, posts[e[0]].y)
		var b := Kit.at(f, posts[e[1]].x, posts[e[1]].y)
		Kit.stand(jobs, Ink._ob((a + b) * 0.5, (b - a).normalized(), a.distance_to(b) * 0.5, 2.0), 40.0, func(pen) -> void:
			pen.upright(a, 0.0, 39.0, 1.3, pen.across)
			pen.upright(b, 0.0, 39.0, 1.3, pen.across)
			var n := maxi(3, roundi(a.distance_to(b) / 12.0))
			for k in n:
				var t0 := float(k) / n
				var t1 := float(k + 1) / n
				pen.line(a.lerp(b, t0), a.lerp(b, t1), 38.0 - 30.0 * t0 * (1.0 - t0), 38.0 - 30.0 * t1 * (1.0 - t1), 0.6, Ink.INK, 0.0)
				if k > 0:
					bulb(pen, a.lerp(b, t0), 36.0 - 30.0 * t0 * (1.0 - t0), 2.0))
		loose(jobs)
	for k in 5:
		Kit.tree(jobs, Kit.at(f, [16.0, w - 16.0, 18.0, w - 18.0, w * 0.5 + 60.0][k], [18.0, 20.0, d - 18.0, d - 16.0, d - 14.0][k]), r.randf_range(10.0, 14.0), r, 0)
	var wh := Kit.at(f, w * 0.5, d * 0.78)
	jobs.append(["fill", Ink._ob(wh + Kit.SUN * 14.0, Vector2.RIGHT, 70.0, 12.0), SHADE])
	return {"wheel": wh, "chairs": Kit.at(f, w * 0.5, d * 0.42)}


# ---------------------------------------------------------------- the suburb

## A church: nave, tower and spire, a path from the street, trees and low stones round it.
static func church(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.fill(jobs, Kit.rect(f, 3, 3, w - 3, d - 3), Color(LEAF, 0.26))
	var c := w * 0.5
	jobs.append(["poly_c", PackedVector2Array([Kit.at(f, c, 0), Kit.at(f, c, 40)]), 11.0, Color(0.88, 0.84, 0.74, 0.95)])
	edge(jobs, f, Vector2(3, 4), Vector2(c - 14, 4), 7.0, Kit.LEAVES[2])
	edge(jobs, f, Vector2(c + 14, 4), Vector2(w - 3, 4), 7.0, Kit.LEAVES[2])
	var stone := Color(0.9, 0.86, 0.78)
	var slate := Color(0.5, 0.56, 0.66)
	var long := minf(d - 78.0, 96.0)
	var nave := Kit.rect(f, c - 24, 62, c + 24, 62 + long)
	var tower := Kit.rect(f, c - 14, 38, c + 14, 64)
	var top := minf(46.0, maxf(26.0, Kit.most - 34.0))
	Kit.shadow(jobs, nave, 30.0)
	Kit.shadow(jobs, tower, top + 20.0)
	var body := func(pen) -> void:
		pen.box(nave, 0.0, 22.0, Ink.PLAIN, stone, slate, 2.2)
		for s: float in [-1.0, 1.0]:  # tall windows
			for k in 5:
				var y := 70.0 + (long - 16.0) * k / 5.0
				var out := Vector2(f["u"]) * s
				var a := Kit.at(f, c + s * 24.6, y)
				var b := Kit.at(f, c + s * 24.6, y + 7.0)
				flat(pen, a, b, 6.0, 18.0, Color(1.0, 0.88, 0.56), out.angle(), Ink._lamp_of(Color(1.0, 0.88, 0.56)))
		pen.pitched(Kit.rect(f, c - 27, 60, c + 27, 65 + long), 22.0, 20.0, slate, 0.0, stone, 2.2)
	var spire := func(pen) -> void:
		pen.box(tower, 0.0, top, Ink.PLAIN, stone, stone, 2.2)
		var m := (tower[0] + tower[2]) * 0.5
		for k in 4:
			var a := tower[k]
			var b := tower[(k + 1) % 4]
			var out := ((a + b) * 0.5 - m).normalized()
			flat(pen, a.lerp(b, 0.36) + out * 0.6, a.lerp(b, 0.64) + out * 0.6, top - 14.0, top - 4.0, Color(0.36, 0.36, 0.42), out.angle())
		if Vector2(f["n"]).dot(pen.away) > 0.0:
			flat(pen, Kit.at(f, c - 4, 37.4), Kit.at(f, c + 4, 37.4), 0.0, 12.0, Color(0.56, 0.36, 0.26), (-Vector2(f["n"])).angle())
		pen.pitched(Ink._ob(m, f["u"], 16.0, 15.0), top, 34.0, slate, 1.0, stone, 2.0)
	Kit.stand(jobs, Kit.rect(f, c - 24, 38, c + 24, 62 + long), top + 34.0, func(pen) -> void:
		if Vector2(f["n"]).dot(pen.away) > 0.0:  # (what is further up the screen first)
			body.call(pen)
			spire.call(pen)
		else:
			spire.call(pen)
			body.call(pen))
	for k in 9:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := Kit.at(f, c + side * r.randf_range(36.0, maxf(37.0, w * 0.5 - 12.0)), r.randf_range(64.0, d - 14.0))
		if k < 5:
			Kit.stand(jobs, Ink._ob(p, f["u"], 3.0, 1.4), 7.0, func(pen) -> void: pen.small_box(Ink._ob(p, pen.across, 3.0, 1.2), 0.0, 6.5, Ink.PLAIN, GREY, GREY, 1.0))
			loose(jobs)
	for k in 5:
		Kit.tree(jobs, Kit.at(f, [12.0, w - 12.0, 13.0, w - 13.0, w - 12.0][k], [22.0, 24.0, d * 0.55, d * 0.6, d - 14.0][k]), r.randf_range(10.0, 14.0), r, [0, 1, 1, 0, 0][k])


## Allotments: beds in rows, bean poles, a shed and a water butt each, a glasshouse on some.
static func allotments(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.fill(jobs, Kit.rect(f, 3, 3, w - 3, d - 3), Color(0.72, 0.8, 0.54, 0.4))
	for e: Array in [[Vector2(4, 4), Vector2(w - 4, 4)], [Vector2(4, 4), Vector2(4, d - 4)], [Vector2(w - 4, 4), Vector2(w - 4, d - 4)], [Vector2(4, d - 4), Vector2(w - 4, d - 4)]]:
		edge(jobs, f, e[0], e[1], 8.0)
	var nx := maxi(2, int(w / 74.0))
	var ny := maxi(1, int(d / 92.0))
	var sx := (w - 12.0) / nx
	var sy := (d - 12.0) / ny
	for iy in ny:
		for ix in nx:
			var x0 := 8.0 + ix * sx
			var y0 := 8.0 + iy * sy
			jobs.append(["poly_c", PackedVector2Array([Kit.at(f, x0 + sx - 3, y0), Kit.at(f, x0 + sx - 3, y0 + sy)]), 5.0, Color(0.9, 0.84, 0.7, 0.9)])
			for k in 4:  # its beds
				var y := y0 + 26.0 + k * (sy - 34.0) / 4.0
				var bed := Kit.rect(f, x0 + 3, y, x0 + sx - 11, y + (sy - 34.0) / 4.0 - 5.0)
				Kit.fill(jobs, bed, Color(0.62, 0.45, 0.32, 0.6))
				Kit.hand(jobs, bed, r, 0.9, 0.6)
				var kind := r.randi() % 4
				var n := int((sx - 18.0) / 9.0)
				if kind == 0:  # bean poles
					var a := Kit.at(f, x0 + 6, y + 6)
					var b := Kit.at(f, x0 + sx - 15, y + 6)
					Kit.stand(jobs, Ink._ob((a + b) * 0.5, f["u"], a.distance_to(b) * 0.5, 3.0), 18.0, func(pen) -> void:
						for j in n + 1:
							var p := a.lerp(b, float(j) / n)
							pen.stroke(p - Vector2(f["n"]) * 3.0, p, 0.0, 17.0, pen.across * 0.7, 0.0)
							pen.stroke(p + Vector2(f["n"]) * 3.0, p, 0.0, 17.0, pen.across * 0.7, 0.0)
							blob(pen, p, 7.0 + (j % 3) * 2.0, 3.2, LEAF, 0.2)
						pen.line(a, b, 16.0, 16.0, 0.8))
					loose(jobs)
				else:
					for j in n:
						var p := Kit.at(f, x0 + 8 + j * 9.0, y + 6.0)
						var col: Color = [LEAF.darkened(0.08), Color(0.62, 0.42, 0.62), Color(0.9, 0.56, 0.26)][kind - 1]
						jobs.append(["disc", p, 3.4, Color(LEAF, 0.9)])
						jobs.append(["disc", p, 1.8, Color(col, 0.95)])
			var hut := Kit.rect(f, x0 + 4, y0 + 3, x0 + 24, y0 + 18)
			Kit.shadow(jobs, hut, 12.0)
			if r.randf() < 0.3:
				Kit.stand(jobs, hut, 15.0, func(pen) -> void:
					pen.small_box(hut, 0.0, 9.0, Ink.PLAIN, GLASSY, GLASSY, 1.2)
					pen.pitched(hut, 9.0, 6.0, GLASSY.lightened(0.2), 0.0, GLASSY, 1.2, Ink.PLAIN))
			else:
				var tint: Color = [Color(0.76, 0.58, 0.4), Color(0.5, 0.66, 0.6), Color(0.55, 0.62, 0.76)][r.randi() % 3]
				Kit.stand(jobs, hut, 16.0, func(pen) -> void:
					pen.small_box(hut, 0.0, 10.0, Ink.PLAIN, tint, tint, 1.4)
					pen.pitched(Kit.rect(f, x0 + 2, y0 + 1, x0 + 26, y0 + 20), 10.0, 6.0, Color(0.6, 0.46, 0.38), 0.0, tint, 1.4, 11))
			loose(jobs)
			Kit.prop(jobs, Kit.at(f, x0 + 32, y0 + 11), 20.0, Kit.THINGS, Ink.OILDRUM, Color(0.36, 0.56, 0.5))


## A school, nobody about: a long building with a wing and a clock, its yard with games painted on it, the field behind.
static func school(jobs: Array, f: Dictionary, r: RandomNumberGenerator, wave: Array) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.fill(jobs, Kit.rect(f, 3, 3, w - 3, d - 3), Color(LEAF, 0.24))
	paved(jobs, f, r, 10, 6, w * 0.62, 92, Color(0.86, 0.85, 0.86, 0.7))
	for e: Array in [[Vector2(4, 4), Vector2(4, d - 4)], [Vector2(4, d - 4), Vector2(w - 4, d - 4)], [Vector2(w - 4, d - 4), Vector2(w - 4, 4)]]:
		edge(jobs, f, e[0], e[1], 8.0, Kit.LEAVES[0])
	var line_ := Color(1, 1, 1, 0.95)
	for k in 7:  # hopscotch
		var b := Kit.rect(f, 26 + k * 10, 26, 36 + k * 10, 36) if k % 3 != 2 else Kit.rect(f, 26 + k * 10, 21, 36 + k * 10, 41)
		jobs.append(["poly_c", _closed(b), 1.2, Color([GOLD, line_, ROSE][k % 3], 0.95)])
	var court := Kit.rect(f, 118, 14, 196, 58)
	jobs.append(["poly_c", _closed(court), 1.8, line_])
	jobs.append(["ring", Kit.at(f, 157, 36), 9.0, 1.6, line_])
	var brick := Color(0.86, 0.56, 0.44)
	var main_ := Kit.rect(f, 16, 98, w * 0.66, 140)
	var wing := Kit.rect(f, 16, 140, 62, 196)
	var tall := 32.0
	Kit.shadow(jobs, main_, tall)
	Kit.shadow(jobs, wing, tall)
	var draw_wing := func(pen) -> void:
		pen.quiet = true
		pen.box(wing, 0.0, tall, Ink.WINDOWS, brick, brick, 2.2)
		pen.quiet = false
		pen.pitched(Kit.rect(f, 13, 138, 65, 199), tall, 13.0, Color(0.56, 0.6, 0.68), 0.0, brick, 2.0)
	var draw_main := func(pen) -> void:
		pen.quiet = true
		pen.box(main_, 0.0, tall, Ink.WINDOWS, brick, brick, 2.4)
		pen.quiet = false
		pen.pitched(Kit.rect(f, 13, 95, w * 0.66 + 3, 143), tall, 14.0, Color(0.56, 0.6, 0.68), 0.0, brick, 2.2)
		var m := Kit.at(f, w * 0.34, 119)
		pen.small_box(Ink._ob(m, f["u"], 8.0, 8.0), tall + 8.0, tall + 27.0, Ink.PLAIN, CREAM, CREAM, 1.5)
		cone(pen, m, 11.0, tall + 27.0, tall + 38.0, TEAL, TEAL, 4)
		blob(pen, m - pen.away * 9.0, tall + 19.0, 5.6, Ink.INK)
		blob(pen, m - pen.away * 9.2, tall + 19.0, 4.6, WHITE)
	Kit.stand(jobs, main_, tall + 36.0, func(pen) -> void:
		var order: Array = [draw_wing, draw_main] if Vector2(f["n"]).dot(pen.away) > 0.0 else [draw_main, draw_wing]
		for fn: Callable in order:
			fn.call(pen))
	jobs.append(["wall", wing, tall])
	wave.append([Kit.at(f, w * 0.62 + 12, 84), 46.0, BLUE])
	var fx0 := w * 0.36  # the playing field
	var fy0 := 152.0
	var pitch := Kit.rect(f, fx0, fy0, w - 18, d - 16)
	Kit.fill(jobs, pitch, Color(0.44, 0.68, 0.36, 0.42))
	for k in 6:
		if k % 2 == 0:
			var a := lerpf(fx0, w - 18, k / 6.0)
			Kit.fill(jobs, Kit.rect(f, a, fy0, a + (w - 18 - fx0) / 6.0, d - 16), Color(0.44, 0.68, 0.36, 0.2))
	jobs.append(["poly_c", _closed(Kit.rect(f, fx0 + 6, fy0 + 6, w - 24, d - 22)), 1.8, line_])
	jobs.append(["poly_c", PackedVector2Array([Kit.at(f, (fx0 + w - 18) * 0.5, fy0 + 6), Kit.at(f, (fx0 + w - 18) * 0.5, d - 22)]), 1.6, line_])
	jobs.append(["ring", Kit.at(f, (fx0 + w - 18) * 0.5, (fy0 + d - 16) * 0.5), 17.0, 1.6, line_])
	for x: float in [fx0 + 7.0, w - 25.0]:
		var a := Kit.at(f, x, (fy0 + d - 16) * 0.5 - 13)
		var b := Kit.at(f, x, (fy0 + d - 16) * 0.5 + 13)
		Kit.stand(jobs, Ink._ob((a + b) * 0.5, (b - a).normalized(), 13.0, 3.0), 15.0, func(pen) -> void:
			pen.upright(a, 0.0, 14.0, 1.4, pen.across, Ink.NO_SIDE, WHITE)
			pen.upright(b, 0.0, 14.0, 1.4, pen.across, Ink.NO_SIDE, WHITE)
			pen.line(a, b, 14.0, 14.0, 1.8)
			for k in 5:
				pen.line(a.lerp(b, k / 5.0), a.lerp(b, (k + 1) / 5.0), 0.0, 14.0, 0.5, Color(PENCIL, 0.5), 0.0))
		loose(jobs)
	for k in 6:
		Kit.tree(jobs, Kit.at(f, [w - 14.0, w - 15.0, w * 0.75, w - 40.0, 22.0, 40.0][k], [20.0, 70.0, 26.0, 104.0, d - 22.0, d - 40.0][k]), r.randf_range(10.0, 14.0), r, 0)


# ---------------------------------------------------------------- the docks

## The fishermen's quay: a hall, nets hung to dry, crates of fish and boxes with floats.
static func fishing(jobs: Array, f: Dictionary, r: RandomNumberGenerator, who: Array) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	paved(jobs, f, r, 3, 3, w - 3, d - 3, Color(0.88, 0.88, 0.86, 0.55))
	var hw := minf(w * 0.44, 92.0)
	var hall := Kit.rect(f, 10, 12, 10 + hw, minf(62.0, d - 40.0))
	Kit.shadow(jobs, hall, 26.0)
	Kit.stand(jobs, hall, 34.0, func(pen) -> void:
		pen.box(hall, 0.0, 20.0, Ink.PLAIN, Color(0.56, 0.72, 0.8), WHITE, 2.2)
		for k in 4:
			var a := hall[k]
			var b := hall[(k + 1) % 4]
			var out := ((a + b) * 0.5 - (hall[0] + hall[2]) * 0.5).normalized()
			var n := maxi(1, int(a.distance_to(b) / 26.0))
			for j in n:
				flat(pen, a.lerp(b, (j + 0.2) / n) + out * 0.6, a.lerp(b, (j + 0.8) / n) + out * 0.6, 0.0, 13.0, [WHITE, NAVY][j % 2], out.angle())
		pen.pitched(Kit.rect(f, 7, 9, 13 + hw, minf(65.0, d - 37.0)), 20.0, 13.0, Color(0.74, 0.44, 0.36), 0.0, Color(0.56, 0.72, 0.8), 2.0)
		sign_(pen, (hall[0] + hall[2]) * 0.5, 19.0, 32.0, 44.0, "FISH", 8.5, WHITE, NAVY))
	for k in 3:  # nets on their poles
		var x := 24.0 + hw + k * (w - hw - 44.0) / 3.0
		var a := Kit.at(f, x, 18)
		var b := Kit.at(f, x + (w - hw - 60.0) / 3.4, 26)
		if a.distance_to(b) < 16.0:
			continue
		net(jobs, a, b, [TEAL, Color(0.86, 0.5, 0.3), BLUE][(k + r.randi()) % 3])
	for k in int(w / 24.0):  # crates and floats in heaps
		var p := Kit.at(f, r.randf_range(16.0, w - 16.0), r.randf_range(d * 0.52, d - 14.0))
		match r.randi() % 3:
			0: crates(jobs, p, f["u"], r)
			1: pots(jobs, p, r)
			_:
				Kit.prop(jobs, p, 26.0, Kit.THINGS, Ink.OILDRUM, [BLUE, RED, GOLD][r.randi() % 3])
	who.append(Kit.at(f, 20 + hw, 40))
	who.append(Kit.at(f, w * 0.6, d - 26))


static func net(jobs: Array, a: Vector2, b: Vector2, tint: Color) -> void:
	Kit.stand(jobs, Ink._ob((a + b) * 0.5, (b - a).normalized(), a.distance_to(b) * 0.5, 2.0), 27.0, func(pen) -> void:
		pen.upright(a, 0.0, 27.0, 1.6, pen.across)
		pen.upright(b, 0.0, 27.0, 1.6, pen.across)
		pen.line(a, b, 25.0, 25.0, 1.3)
		var n := maxi(4, int(a.distance_to(b) / 6.0))
		for k in n + 1:
			var t := float(k) / n
			var low := 7.0 + 5.0 * absf(sin(t * PI * 2.0))
			pen.line(a.lerp(b, t), a.lerp(b, minf(1.0, t + 1.4 / n)), 25.0, low, 0.9, Color(tint, 0.95), 0.0)
			pen.line(a.lerp(b, t), a.lerp(b, maxf(0.0, t - 1.4 / n)), 25.0, low, 0.9, Color(tint, 0.95), 0.0)
			ball(pen, a.lerp(b, t), low, 1.6, GOLD))
	loose(jobs)


static func crates(jobs: Array, p: Vector2, u: Vector2, r: RandomNumberGenerator) -> void:
	var tint: Color = [Color(0.4, 0.62, 0.82), Color(0.94, 0.62, 0.3), WHITE][r.randi() % 3]
	var tall := r.randi_range(1, 3)
	shade(jobs, p, 11.0)
	Kit.stand(jobs, Ink._ob(p, u, 11.0, 7.0), tall * 6.0, func(pen) -> void:
		for k in tall:
			pen.small_box(Ink._ob(p + u * (k % 2) * 1.4, u, 10.0, 6.0), k * 6.0, (k + 1) * 6.0, Ink.PLAIN, tint, Color(0.78, 0.84, 0.88), 1.1))
	loose(jobs)


## A heap of lobster pots with a float or two.
static func pots(jobs: Array, p: Vector2, r: RandomNumberGenerator) -> void:
	shade(jobs, p, 10.0)
	var ac: Vector2 = Ink.across
	var many := r.randi_range(2, 4)
	Kit.stand(jobs, Ink._ob(p, ac, 12.0, 6.0), 16.0, func(pen) -> void:
		for k in many:
			var c: Vector2 = p + ac * (k % 3 - 1) * 9.0 - ac * (4.5 if k == 3 else 0.0)
			var h := 9.0 if k == 3 else 0.0
			pen.small_box(Ink._ob(c, ac, 4.4, 4.0), h, h + 5.0, Ink.HATCH, WOOD, WOOD, 1.0)
			blob(pen, c, h + 5.0, 4.4, WOOD.lightened(0.1), 0.2)
		ball(pen, p - pen.away * 6.0 + ac * 11.0, 2.6, 2.6, RED))
	loose(jobs)


## A fishing boat: high bow, its house aft, a mast with a boom and a net over the stern.
static func trawler(jobs: Array, c: Vector2, fwd: Vector2, r: RandomNumberGenerator) -> void:
	var L := r.randf_range(46.0, 58.0)
	var foot := Kit3.obox(c, fwd, Vector2(L * 0.5, L * 0.17))
	Kit.fill(jobs, _by(foot, Kit.SUN * 6.0), Color(0.1, 0.16, 0.26, 0.14))
	Kit.shine(c, 14.0, Color(1.0, 0.84, 0.56), 60.0)
	var paint: Color = [RED, BLUE, TEAL, Color(0.94, 0.7, 0.3), Color(0.36, 0.56, 0.42)][r.randi() % 5]
	Kit.stand(jobs, foot, 42.0, func(pen) -> void: boat_body(pen, c, fwd, L, paint))


static func _by(q: PackedVector2Array, v: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p in q:
		o.append(p + v)
	return o


static func hull(c: Vector2, fwd: Vector2, long: float, wide: float) -> PackedVector2Array:
	var s := fwd.orthogonal() * wide * 0.5
	return PackedVector2Array([c - fwd * long * 0.5 - s * 0.86, c + fwd * long * 0.2 - s, c + fwd * long * 0.4 - s * 0.6, c + fwd * long * 0.52, c + fwd * long * 0.4 + s * 0.6, c + fwd * long * 0.2 + s, c - fwd * long * 0.5 + s * 0.86])


static func boat_body(pen, c: Vector2, fwd: Vector2, L: float, paint: Color) -> void:
	var wide := L * 0.34
	pen.prism(hull(c, fwd, L, wide), 0.0, 8.0, Ink.PLAIN, paint, Color(0.88, 0.74, 0.55), 1.8)
	var house := func() -> void:
		var h := c - fwd * L * 0.12
		pen.small_box(Kit3.obox(h, fwd, Vector2(L * 0.13, wide * 0.32)), 8.0, 17.0, Ink.PLAIN, WHITE, WHITE, 1.4)
		pen.small_box(Kit3.obox(h, fwd, Vector2(L * 0.12, wide * 0.3)), 17.0, 22.0, Ink.PLAIN, GLASSY, WHITE, 1.2)
		pen.small_box(Kit3.obox(h, fwd, Vector2(1.8, 1.8)), 22.0, 25.0, Ink.PLAIN, BULB, BULB, 0.9)
	var mast := func() -> void:
		var m := c + fwd * L * 0.14
		pen.upright(m, 8.0, 42.0, 1.5, pen.across)
		pen.line(m, m + fwd * L * 0.26, 12.0, 34.0, 1.1)
		pen.line(m, c + fwd * L * 0.46, 41.0, 9.0, 0.7, Ink.INK, 0.0)
		pen.line(m, c - fwd * L * 0.46, 41.0, 9.0, 0.7, Ink.INK, 0.0)
	var stern := func() -> void:
		var q := c - fwd * L * 0.38
		blob(pen, q, 10.0, wide * 0.26, Color(0.35, 0.6, 0.56), 0.3)
		ball(pen, q + pen.across * 4.0, 13.0, 1.8, GOLD)
	var order: Array = [mast, house, stern] if fwd.dot(pen.away) > 0.0 else [stern, house, mast]
	for fn: Callable in order:
		fn.call()


## A breakwater of rough stones from the quay out to sea, a lighthouse at its end. Returns the lighthouse's place.
static func lighthouse(jobs: Array, base: Vector2, out: Vector2, long: float, r: RandomNumberGenerator) -> Vector2:
	var end := base + out * long
	var bed := PackedVector2Array()
	var v := out.orthogonal()
	for s: float in [-1.0, 1.0]:
		for k in 9:
			var t := k / 8.0 if s < 0.0 else 1.0 - k / 8.0
			bed.append(base - out * 6.0 + out * (long + 6.0) * t + v * s * (15.0 + r.randf_range(-2.5, 2.5)))
	Kit.fill(jobs, bed, Color(0.8, 0.8, 0.78, 0.98))
	jobs.append(["disc", end, 32.0, Color(0.8, 0.8, 0.78, 0.98)])
	jobs.append(["ring", end, 32.0, 1.4, Color(PENCIL, 0.6)])
	jobs.append(["poly_c", PackedVector2Array([base, end]), 9.0, Color(0.94, 0.92, 0.87, 1.0)])
	var x := 4.0
	while x < long - 24.0:
		for s: float in [-1.0, 1.0]:
			Kit.prop(jobs, base + out * (x + r.randf_range(-3, 3)) + v * s * r.randf_range(12.0, 17.0), r.randf_range(17.0, 25.0), Kit.THINGS, [Ink.ROCK, Ink.ROCK2, Ink.ROCK3, Ink.ROCK4][r.randi() % 4], Color(0.8, 0.8, 0.8))
		x += r.randf_range(13.0, 18.0)
	for k in 11:
		var a := k * TAU / 11.0
		Kit.prop(jobs, end + Vector2.from_angle(a) * 31.0, r.randf_range(18.0, 25.0), Kit.THINGS, [Ink.ROCK, Ink.ROCK2, Ink.ROCK3, Ink.ROCK4][r.randi() % 4], Color(0.8, 0.8, 0.8))
	Kit.shadow(jobs, Ink._ob(end, Vector2.RIGHT, 12.0, 12.0), 80.0)
	Kit.stand(jobs, Ink._ob(end, Vector2.RIGHT, 16.0, 16.0), LIGHT_H + 26.0, func(pen) -> void:
		pen.drum(end, 20.0, 0.0, 7.0, GREY, CREAM, -pen.away, 1.8)
		var n := 6
		for k in n:
			pen.drum(end, 14.0 - k * 0.9, 7.0 + k * (LIGHT_H - 7.0) / n, 7.0 + (k + 1) * (LIGHT_H - 7.0) / n, RED if k % 2 == 0 else WHITE, WHITE, -pen.away, 1.6)
		pen.drum(end, 12.5, LIGHT_H, LIGHT_H + 3.0, NAVY, NAVY, -pen.away, 1.4)
		pen.drum(end, 6.5, LIGHT_H + 3.0, LIGHT_H + 14.0, BULB, BULB, -pen.away, 1.2)
		cone(pen, end, 9.0, LIGHT_H + 14.0, LIGHT_H + 24.0, RED, RED, 10))
	return end


const LIGHT_H := 92.0  # up to the lighthouse's lamp


# ---------------------------------------------------------------- along the highway

const HEAD := 1.7  # which way the wind turbines look


## A field with sheep in it, nobody near the road: a hedge round it, a trough, a small barn.
static func sheep(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.fill(jobs, Kit.rect(f, 3, 3, w - 3, d - 3), Color(0.6, 0.78, 0.44, 0.27))
	for e: Array in [[Vector2(4, 4), Vector2(w - 4, 4)], [Vector2(4, 4), Vector2(4, d - 4)], [Vector2(w - 4, 4), Vector2(w - 4, d - 4)], [Vector2(4, d - 4), Vector2(w - 4, d - 4)]]:
		edge(jobs, f, e[0], e[1], 10.0)
	for k in int(w * d / 2600.0):
		var p := Kit.at(f, r.randf_range(12, w - 12), r.randf_range(12, d - 12))
		jobs.append(["multi_c", PackedVector2Array([p, p + Vector2(-2, -5), p, p + Vector2(2.4, -4.4)]), 0.9, Color(0.34, 0.5, 0.28, 0.6)])
	var hut := Kit.rect(f, w - 60, d - 48, w - 16, d - 18)
	Kit.shadow(jobs, hut, 18.0)
	Kit.stand(jobs, hut, 26.0, func(pen) -> void:
		pen.box(hut, 0.0, 14.0, Ink.PLAIN, Color(0.8, 0.44, 0.34), WHITE, 1.8)
		pen.pitched(Kit.rect(f, w - 63, d - 51, w - 13, d - 15), 14.0, 11.0, Color(0.56, 0.6, 0.66), 0.0, Color(0.8, 0.44, 0.34), 1.8))
	var tr := Kit.at(f, w * 0.5, d - 26)
	Kit.stand(jobs, Ink._ob(tr, f["u"], 14.0, 4.0), 6.0, func(pen) -> void: pen.small_box(Ink._ob(tr, f["u"], 14.0, 4.0), 0.0, 6.0, Ink.PLAIN, GREY, Color(0.6, 0.8, 0.92), 1.2))
	loose(jobs)
	var spots: Array = []
	for k in 40:
		var q := Vector2(r.randf_range(20, w - 20), r.randf_range(d * 0.38, d - 18))
		if q.x > w - 74 and q.y > d - 62 or spots.any(func(s: Vector2) -> bool: return s.distance_to(q) < 17.0):
			continue
		spots.append(q)
		if spots.size() >= int(w / 17.0):
			break
	for q: Vector2 in spots:
		one_sheep(jobs, Kit.at(f, q.x, q.y), r)


static func one_sheep(jobs: Array, p: Vector2, r: RandomNumberGenerator) -> void:
	var e := 1.0 if r.randf() < 0.5 else -1.0
	var down := r.randf() < 0.55  # (grazing)
	var k := r.randf_range(0.85, 1.1)
	jobs.append(["disc", p + Kit.SUN * 2.0, 6.0, SHADE])
	Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 6.0, 3.0), 13.0, func(pen) -> void:
		var u: Vector2 = pen.across * e * k
		for x: float in [-4.0, -2.0, 2.0, 4.0]:
			pen.upright(p + u * x, 0.0, 4.0, 1.0, pen.across)
		for q: Vector2 in [Vector2(-3.4, 6.4), Vector2(0, 7.2), Vector2(3.2, 6.6)]:
			blob(pen, p + u * q.x, q.y * k, 4.4 * k, Ink.INK)
		for q: Vector2 in [Vector2(-3.4, 6.4), Vector2(0, 7.2), Vector2(3.2, 6.6)]:
			blob(pen, p + u * q.x, q.y * k, 3.6 * k, WHITE)
		blob(pen, p + u * 8.0, 3.4 if down else 9.0, 2.3 * k, Color(0.26, 0.25, 0.28)))
	loose(jobs)


# ---------------------------------------------------------------- the industry

## A goods siding: two tracks with wagons, buffers at their ends, a loading bank with crates and a hut.
static func goods(jobs: Array, f: Dictionary, r: RandomNumberGenerator, track: Callable) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.fill(jobs, Kit.rect(f, 3, 3, w - 3, d - 3), Color(0.8, 0.77, 0.7, 0.4))
	var u: Vector2 = f["u"]
	for row in 2:
		var y := d - 30.0 - row * 38.0
		var line := PackedVector2Array()
		for k in 21:
			line.append(Kit.at(f, 14 + (w - 28.0) * k / 20.0, y))
		track.call(jobs, line, r)
		for x: float in [12.0, w - 12.0]:
			var stop := Ink._ob(Kit.at(f, x, y), u, 3.0, 9.0)
			Kit.stand(jobs, stop, 8.0, func(pen) -> void: pen.small_box(stop, 0.0, 8.0, Ink.PLAIN, RED, WHITE, 1.4))
		var x := 24.0 + r.randf_range(0.0, 40.0)
		while x < w - 70.0:
			if r.randf() < 0.86:
				wagon(jobs, Kit.at(f, x + 25.0, y), u, r)
			x += 54.0 if r.randf() < 0.8 else 96.0
	var bank := Kit.rect(f, 26, d - 112, w - 60, d - 92)
	Kit.shadow(jobs, bank, 6.0)
	Kit.stand(jobs, bank, 7.0, func(pen) -> void: pen.small_box(bank, 0.0, 7.0, Ink.PLAIN, Color(0.84, 0.8, 0.72), Color(0.92, 0.89, 0.82), 1.7))
	for k in int((w - 100.0) / 34.0):
		var p := Kit.at(f, 44 + k * 34 + r.randf_range(-6, 6), d - 122)
		Kit.prop(jobs, p, 32.0, Kit.THINGS, [Ink.CRATE, Ink.PALLETS, Ink.REEL, Ink.OILDRUM][r.randi() % 4], [WOOD, WOOD, Color(0.8, 0.6, 0.42), BLUE][r.randi() % 4])
	if d > 170.0:
		var hut := Kit.rect(f, w - 58, 14, w - 16, 42)
		Kit.shadow(jobs, hut, 16.0)
		Kit.stand(jobs, hut, 24.0, func(pen) -> void:
			pen.box(hut, 0.0, 15.0, Ink.BRICK, Color(0.84, 0.56, 0.44), WHITE, 1.8)
			pen.pitched(hut, 15.0, 9.0, Color(0.56, 0.6, 0.66), 1.0, WHITE, 1.6))
		for k in 3:
			Kit.car(jobs, Kit.at(f, 34 + k * 28, 30), Vector2(f["n"]).angle(), r)


## One goods wagon: a tank, a van with doors, timber, or two boxes.
static func wagon(jobs: Array, c: Vector2, u: Vector2, r: RandomNumberGenerator) -> void:
	var foot := Ink._ob(c, u, 24.0, 9.0)
	Kit.shadow(jobs, foot, 14.0)
	var kind := r.randi() % 4
	var tint: Color = [Color(0.72, 0.36, 0.28), Color(0.36, 0.52, 0.66), Color(0.5, 0.6, 0.42), Color(0.86, 0.66, 0.3)][r.randi() % 4]
	Kit.stand(jobs, foot, 24.0, func(pen) -> void: wagon_body(pen, c, u, kind, tint))


static func wagon_body(pen, c: Vector2, u: Vector2, kind: int, tint: Color) -> void:
	pen.small_box(Ink._ob(c, u, 24.0, 8.0), 3.0, 6.0, Ink.PLAIN, Color(0.36, 0.36, 0.42), Color(0.5, 0.5, 0.54), 1.4)
	match kind:
		0:
			pen.barrel(Ink._ob(c, u, 21.0, 8.0), 8.0, 13.0, WHITE.lerp(tint, 0.35), 1.6, 3)
			pen.small_box(Ink._ob(c, u, 3.0, 3.0), 20.0, 24.0, Ink.PLAIN, GREY, GREY, 1.0)
		1:
			pen.small_box(Ink._ob(c, u, 23.0, 9.0), 6.0, 21.0, Ink.RIBS, tint, tint.lightened(0.2), 1.6)
			var v := u.orthogonal() if u.orthogonal().dot(pen.away) < 0.0 else -u.orthogonal()
			flat(pen, c + v * 9.5 - u * 6.0, c + v * 9.5 + u * 6.0, 7.0, 19.0, tint.darkened(0.25))
		2:
			for k in 3:
				pen.barrel(Ink._ob(c + u.orthogonal() * (k - 1) * 5.0, u, 21.0, 2.7), 6.0, 5.4, WOOD, 1.0, 0, Color(0.95, 0.84, 0.62))
			for k in 2:
				pen.barrel(Ink._ob(c + u.orthogonal() * (k - 0.5) * 5.0, u, 21.0, 2.7), 11.0, 5.4, WOOD, 1.0, 0, Color(0.95, 0.84, 0.62))
		_:
			pen.small_box(Ink._ob(c - u * 11.5, u, 10.5, 8.0), 6.0, 20.0, Ink.RIBS, tint, tint.lightened(0.15), 1.5)
			pen.small_box(Ink._ob(c + u * 11.5, u, 10.5, 8.0), 6.0, 20.0, Ink.RIBS, TEAL, TEAL.lightened(0.15), 1.5)


## More in a yard, in rows as people leave it: pipes and timber stacked, pallets high, a skip, an office in a box.
static func yard_more(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d := float(f["d"]) * 0.8
	Kit.fill(jobs, Kit.rect(f, 6, 6, w - 6, d - 4), Color(0.84, 0.79, 0.68, 0.35))
	var u: Vector2 = f["u"]
	var y := 28.0
	while y < d - 20.0:
		var x := 28.0
		while x < w - 30.0:
			var p := Kit.at(f, x + r.randf_range(-4, 4), y + r.randf_range(-4, 4))
			match r.randi() % 6:
				0: pipes(jobs, p, u, r)
				1: timber(jobs, p, u, r)
				2: Kit.prop(jobs, p, r.randf_range(38.0, 46.0), Kit.THINGS, Ink.PALLETS, Color(0.86, 0.68, 0.44))
				3: Kit.prop(jobs, p, 42.0, Kit.THINGS, Ink.SKIP, Color(0.94, 0.74, 0.28))
				4: Kit.prop(jobs, p, 40.0, Kit.THINGS, Ink.REEL, Color(0.8, 0.6, 0.42))
				_:
					for k in 3:
						Kit.prop(jobs, p + u * (k - 1) * 12.0, 28.0, Kit.THINGS, Ink.OILDRUM, [BLUE, RED, GOLD][(k + int(x)) % 3])
			x += r.randf_range(46.0, 60.0)
		y += r.randf_range(38.0, 46.0)


static func pipes(jobs: Array, p: Vector2, u: Vector2, r: RandomNumberGenerator) -> void:
	var tint: Color = [GREY, Color(0.9, 0.6, 0.36), TEAL][r.randi() % 3]
	var foot := Ink._ob(p, u, 20.0, 9.0)
	Kit.shadow(jobs, foot, 10.0)
	Kit.stand(jobs, foot, 17.0, func(pen) -> void:
		for row in 3:
			for k in 3 - row:
				pen.barrel(Ink._ob(p + u.orthogonal() * (k - (2 - row) * 0.5) * 6.0, u, 20.0, 3.0), row * 5.4, 6.0, tint, 0.9, 0, Color(0.4, 0.42, 0.46)))
	loose(jobs)


static func timber(jobs: Array, p: Vector2, u: Vector2, r: RandomNumberGenerator) -> void:
	var foot := Ink._ob(p, u, 19.0, 9.0)
	var n := r.randi_range(2, 4)
	Kit.shadow(jobs, foot, n * 4.0)
	Kit.stand(jobs, foot, n * 5.0, func(pen) -> void:
		for k in n:
			pen.small_box(Ink._ob(p, u, 19.0, 9.0), k * 5.0, k * 5.0 + 4.2, Ink.PLAIN, WOOD, Color(0.93, 0.8, 0.58), 1.1))
	loose(jobs)


## Pipes on trestles from one end of the lot to the other, with valves and a small tank.
static func pipe_way(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	paved(jobs, f, r, 4, 4, w - 4, d - 4, Color(0.85, 0.82, 0.76, 0.4))
	var y := d * 0.42
	var v: Vector2 = f["n"]
	var x := 14.0
	while x < w - 14.0:
		var c := Kit.at(f, x, y)
		Kit.stand(jobs, Ink._ob(c, u, 2.0, 12.0), 23.0, func(pen) -> void:
			pen.upright(c - v * 11.0, 0.0, 21.0, 1.8, pen.across)
			pen.upright(c + v * 11.0, 0.0, 21.0, 1.8, pen.across)
			pen.line(c - v * 12.0, c + v * 12.0, 21.0, 21.0, 2.0))
		x += 44.0
	var tints := [WHITE, Color(0.9, 0.6, 0.36), TEAL]
	x = 6.0
	while x < w - 12.0:  # (in lengths: each is its own, so that what is further up the screen is drawn first)
		var x1 := minf(x + 44.0, w - 6.0)
		var c := Kit.at(f, (x + x1) * 0.5, y)
		Kit.stand(jobs, Ink._ob(c, u, (x1 - x) * 0.5, 11.0), 29.0, func(pen) -> void:
			var rows := [-1, 0, 1] if v.dot(pen.away) < 0.0 else [1, 0, -1]
			for k: int in rows:
				pen.barrel(Ink._ob(c + v * k * 7.5, u, (x1 - x) * 0.5, 3.0), 21.0, 6.0, tints[k + 1], 1.1, 0, tints[k + 1]))
		x = x1
	for k in 2:
		var c := Kit.at(f, w * (0.26 + k * 0.42), d - 30.0)
		shade(jobs, c, 17.0)
		Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 13.0, 13.0), 40.0, func(pen) -> void:
			pen.drum(c, 16.0, 0.0, 32.0, [WHITE, Color(0.72, 0.8, 0.86)][k], WHITE, -pen.away, 2.0)
			cone(pen, c, 16.5, 32.0, 39.0, GREY, GREY, 14))
		Kit.stand(jobs, Ink._ob(Kit.at(f, w * (0.26 + k * 0.42), (y + d - 46.0) * 0.5), u, 3.0, 6.0), 20.0, func(pen) -> void:
			pen.line(Kit.at(f, w * (0.26 + k * 0.42), y + 8), Kit.at(f, w * (0.26 + k * 0.42), d - 44), 20.0, 10.0, 3.6, GREY, 0.0))
	for k in 3:
		var p := Kit.at(f, w * (0.2 + k * 0.3), 16.0)
		if r.randf() < 0.7:
			[pipes, timber][r.randi() % 2].call(jobs, p, u, r)


# ---------------------------------------------------------------- what moves (roadside_life.gd): bodies round their own middle

static func turbine_mast(pen, p: Vector2, h: float) -> void:
	var n := 5
	for k in n:
		pen.drum(p, 5.4 - k * 0.6, h * k / n, h * (k + 1) / n, WHITE, WHITE, -pen.away, 1.5 if k == 0 else 1.2)
	var u := Vector2.from_angle(HEAD)
	pen.small_box(Ink._ob(p + u * 4.0, u, 11.0, 4.0), h - 3.0, h + 5.0, Ink.PLAIN, WHITE, WHITE, 1.4)


## A car ferry: its open deck with a few cars, the bridge over it, a funnel.
static func ferry_body(pen, c: Vector2, u: Vector2, L: float) -> void:
	var wide := L * 0.27
	pen.prism(hull(c, u, L, wide), 0.0, 13.0, Ink.PLAIN, NAVY.lightened(0.18), Color(0.86, 0.87, 0.88), 2.2)
	var v := u.orthogonal()
	var parts: Array = []
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var p := c + u * L * (0.12 + k * 0.105) + v * s * wide * 0.22 * (1.0 - k * 0.2)
			var tint: Color = TINTS[(k * 2 + int(s)) % 6]
			parts.append([p, func() -> void: pen.car(p, u, 13.0, tint, 14.0, 7.5)])
	var h := c - u * L * 0.17
	parts.append([h, func() -> void:
		pen.small_box(Ink._ob(h, u, L * 0.24, wide * 0.42), 13.0, 25.0, Ink.WINDOWS, WHITE, WHITE, 1.8)
		pen.small_box(Ink._ob(h + u * L * 0.07, u, L * 0.13, wide * 0.36), 25.0, 35.0, Ink.WINDOWS, WHITE, WHITE, 1.6)
		pen.small_box(Ink._ob(h + u * L * 0.15, u, L * 0.045, wide * 0.42), 35.0, 43.0, Ink.PLAIN, GLASSY, WHITE, 1.4)
		pen.drum(h - u * L * 0.12, 6.0, 25.0, 41.0, RED, Color(0.3, 0.3, 0.34), -pen.away, 1.4)
		pen.upright(h + u * L * 0.1, 35.0, 58.0, 1.2, pen.across)
		bulb(pen, h + u * L * 0.1, 58.0, 1.9)])
	parts.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).dot(pen.away) > (b[0] as Vector2).dot(pen.away))
	for e: Array in parts:
		(e[1] as Callable).call()


## A small motor boat.
static func launch_body(pen, c: Vector2, u: Vector2, L: float, paint: Color) -> void:
	pen.prism(hull(c, u, L, L * 0.36), 0.0, 5.0, Ink.PLAIN, paint, Color(0.9, 0.76, 0.56), 1.5)
	pen.small_box(Ink._ob(c - u * L * 0.04, u, L * 0.15, L * 0.11), 5.0, 11.0, Ink.PLAIN, GLASSY, WHITE, 1.2)
	bulb(pen, c - u * L * 0.04, 12.5, 1.3)


## A tractor with its plough, looking along `ang`.
static func tractor_body(pen, c: Vector2, ang: float) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var rubber := Color(0.24, 0.24, 0.28)
	var parts: Array = []
	for s: float in [-1.0, 1.0]:
		for e: Array in [[-7.0, 7.4, 3.2], [9.5, 4.6, 2.4]]:
			var p := c + u * float(e[0]) + v * s * 8.6
			parts.append([p, func() -> void:
				var r: float = e[1]
				var face := v * (1.0 if v.dot(pen.away) < 0.0 else -1.0) * float(e[2])
				for q: Array in [[face * -0.6, r + 0.8, Ink.INK], [face * 0.6, r + 0.6, Ink.INK], [face * 0.62, r - 0.6, rubber], [face * 0.64, r * 0.5, GOLD]]:
					var last := Vector2.ZERO
					for k in 13:
						var a := Vector2.from_angle(k * TAU / 12.0) * float(q[1])
						if k > 0:
							for w: Vector2 in [Vector2.ZERO, last, a]:
								pen._corner(p + (q[0] as Vector2) + u * w.x, r + w.y, Vector2(0.1, 0.1), Ink.PLAIN, q[2], 3.0, Ink.NO_SIDE)
						last = a])
	parts.append([c + u * 5.0, func() -> void: pen.small_box(Ink._ob(c + u * 5.0, u, 9.5, 4.4), 5.0, 13.0, Ink.PLAIN, RED, RED.lightened(0.1), 1.4)])
	parts.append([c - u * 6.0, func() -> void:
		pen.small_box(Ink._ob(c - u * 6.0, u, 5.5, 6.0), 6.0, 13.0, Ink.PLAIN, RED, RED, 1.3)
		pen.small_box(Ink._ob(c - u * 6.0, u, 5.0, 5.4), 13.0, 21.0, Ink.PLAIN, GLASSY, RED, 1.3)])
	parts.append([c - u * 20.0, func() -> void:
		pen.line(c - u * 12.0, c - u * 24.0, 6.0, 6.0, 1.6)
		pen.line(c - u * 20.0 - v * 9.0, c - u * 20.0 + v * 9.0, 6.0, 6.0, 1.8)
		for k in 4:
			var p := c - u * 21.0 + v * (k - 1.5) * 5.4
			pen.line(p, p - u * 2.4, 6.0, 0.4, 1.6, BLUE.darkened(0.2), 0.0)])
	parts.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).dot(pen.away) > (b[0] as Vector2).dot(pen.away))
	for e: Array in parts:
		(e[1] as Callable).call()


## A field half ploughed, for the tractor to go round in.
static func ploughing(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	Kit.fill(jobs, Kit.rect(f, 3, 3, w - 3, d - 3), Color(0.9, 0.82, 0.54, 0.3))
	for e: Array in [[Vector2(4, 4), Vector2(w - 4, 4)], [Vector2(4, 4), Vector2(4, d - 4)], [Vector2(w - 4, 4), Vector2(w - 4, d - 4)], [Vector2(4, d - 4), Vector2(w - 4, d - 4)]]:
		edge(jobs, f, e[0], e[1], 8.0, Kit.LEAVES[r.randi() % 3])
	Kit.fill(jobs, Kit.rect(f, 14, d * 0.36, w - 14, d - 14), Color(0.74, 0.58, 0.44, 0.34))
	var y := d * 0.36 + 4.0
	while y < d - 14.0:
		Kit.line(jobs, Kit.at(f, 14, y), Kit.at(f, w - 14, y), r, 1.1, 0.34, Color(0.42, 0.28, 0.2))
		y += 7.0
	y = 14.0
	while y < d * 0.36 - 4.0:
		Kit.line(jobs, Kit.at(f, 14, y), Kit.at(f, w - 14, y), r, 0.9, 0.3, Color(0.7, 0.56, 0.24))
		y += 8.0


## A figure's strokes with a dog beside it, on its lead.
static func with_dog(segs: PackedVector2Array, r: RandomNumberGenerator) -> PackedVector2Array:
	var out := segs.duplicate()
	var x := 11.0
	for p: Array in [[Vector2(-4, -4), Vector2(2.6, -4.4), Vector2(3.6, -6.6), Vector2(5.6, -6.2), Vector2(5, -4.2), Vector2(3.2, -3.6)], [Vector2(-3.4, -4), Vector2(-3.7, 0.2)], [Vector2(-1.8, -4), Vector2(-1.4, 0.2)], [Vector2(1.4, -4.2), Vector2(1.1, 0.2)], [Vector2(2.6, -4.2), Vector2(3, 0.2)], [Vector2(-4, -4), Vector2(-5.8, -6.8)], [Vector2(3.0, -5.4), Vector2(-3, -7.0), Vector2(-8.4, -9.4)]]:
		for k in p.size() - 1:
			out.append(Vector2(x, 0) + p[k] + Vector2(r.randf_range(-0.3, 0.3), r.randf_range(-0.3, 0.3)))
			out.append(Vector2(x, 0) + p[k + 1])
	return out


## Someone on a bicycle.
static func on_bike(r: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	var add := func(p: Array) -> void:
		for k in p.size() - 1:
			out.append(p[k])
			out.append(p[k + 1])
	for x: float in [-6.5, 6.5]:
		var ring: Array = []
		for k in 11:
			ring.append(Vector2(x, -4.2) + Vector2.from_angle(k * TAU / 10.0) * 4.3)
		add.call(ring)
	add.call([Vector2(-6.5, -4.2), Vector2(-2.4, -9.6), Vector2(4.6, -9.4), Vector2(0.2, -4.0), Vector2(-6.5, -4.2)])
	add.call([Vector2(6.5, -4.2), Vector2(4.4, -11.4), Vector2(6.2, -12.0)])
	add.call([Vector2(-2.6, -10.2), Vector2(1.6, -17.0), Vector2(5.8, -12.2)])
	add.call([Vector2(-2.6, -10.2), Vector2(1.8, -7.4), Vector2(0.6, -2.4)])
	var head: Array = []
	for k in 9:
		head.append(Vector2(2.6, -20.0) + Vector2.from_angle(k * TAU / 8.0 + r.randf() * 0.1) * 2.4)
	add.call(head)
	return out
