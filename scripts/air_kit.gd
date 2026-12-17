extends RefCounted
## The planes of the airport, by ink.gd: a round body in rings, swept wings, engines under them, the tail. Shapes after an
## everyday jet (an A320: 37.6 m long, 35.8 m across, its body 4 m thick), all as parts of its length.

const Ink = preload("res://scripts/ink.gd")
const WHITE := Color(0.975, 0.97, 0.95)
const DARK := Color(0.16, 0.2, 0.36)
const GREY := Color(0.8, 0.82, 0.86)
const EYE := Vector2(0.438, 0.899)  # how far the camera looks along the ground, and down (drift.gd PITCH)
## From nose to tail: how far back (0 to 1), how thick, how far its middle is raised (both in parts of the body's radius).
const BODY := [[0.0, 0.04, -0.3], [0.012, 0.3, -0.25], [0.035, 0.54, -0.16], [0.07, 0.78, -0.07], [0.115, 0.94, -0.01], [0.17, 1.0, 0.0], [0.28, 1.0, 0.0], [0.39, 1.0, 0.0], [0.5, 1.0, 0.0],
	[0.62, 1.0, 0.0], [0.72, 0.92, 0.08], [0.82, 0.7, 0.3], [0.91, 0.43, 0.55], [0.97, 0.22, 0.74], [1.0, 0.1, 0.84]]
const POD := [[0.0, 0.92, 0.0], [0.12, 1.0, 0.0], [0.55, 0.97, 0.0], [0.8, 0.74, 0.0], [1.0, 0.5, 0.0]]


## A round thing lying along u: `rows` as BODY, `long` from end to end, its front at `nose`, its middle `hc` up.
static func tube(pen, nose: Vector2, u: Vector2, rows: Array, long: float, rad: float, hc: float, paint: Callable, w := 2.0, n := 14) -> void:
	var v := u.orthogonal()
	var side := v.dot(Ink.away)
	var faces: Array = []
	for j in n:
		var m := (j + 0.5) * TAU / n
		faces.append([-side * cos(m) * EYE.x + sin(m) * EYE.y, j])
	faces.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for f: Array in faces:
		if float(f[0]) < -0.4:
			continue  # (its far side: never seen)
		var a0 := int(f[1]) * TAU / n
		var a1 := a0 + TAU / n
		var out := v * signf(cos(a0 + PI / n))
		var d := (0.1 + Ink.dark(out) * 0.5) * absf(cos(a0 + PI / n)) + (0.42 if sin(a0 + PI / n) < -0.1 else 0.0)
		for i in rows.size() - 1:
			var p: Array = []
			var h: Array = []
			for e: Array in [[i, a0], [i + 1, a0], [i + 1, a1], [i, a1]]:
				var row: Array = rows[e[0]]
				p.append(nose - u * float(row[0]) * long + v * cos(e[1]) * rad * float(row[1]))
				h.append(hc + rad * (float(row[2]) + sin(e[1]) * float(row[1])))
			var t0 := Vector2(float(rows[i][0]) * long, a0 * rad) / 200.0
			var t1 := Vector2(float(rows[i + 1][0]) * long, a1 * rad) / 200.0
			pen.quad(p, h, [t0, Vector2(t1.x, t0.y), t1, Vector2(t0.x, t1.y)], Ink.PLAIN, paint.call((float(rows[i][0]) + float(rows[i + 1][0])) * 0.5, sin(a0 + PI / n)), [d, d, d, d])
	# the line round it, where it turns away from the eye
	var top := atan2(EYE.y, -side * EYE.x)
	for e: float in [-1.0, 1.0]:
		var line := PackedVector2Array()
		var hs: Array = []
		for row: Array in rows:
			line.append(nose - u * float(row[0]) * long + v * cos(top + e * PI * 0.5) * rad * float(row[1]))
			hs.append(hc + rad * (float(row[2]) + sin(top + e * PI * 0.5) * float(row[1])))
		pen.trace(line, hs, w)


## A thin flat part by its corners, each at its own height.
static func sheet(pen, p: PackedVector2Array, h: Array, tint: Color, w := 1.8, shade := 0.0) -> void:
	for k in range(1, p.size() - 1):
		for e: int in [0, k, k + 1]:
			pen._corner(p[e], h[e], p[e] / 200.0 + Vector2(0, float(h[e]) / 200.0), Ink.ROOF, tint, shade, Ink.NO_SIDE)
	for k in p.size():
		var j := (k + 1) % p.size()
		if p[k].distance_to(p[j]) + absf(float(h[k]) - float(h[j])) > 1.0:
			if p[k].distance_to(p[j]) < 1.0:
				pen.upright(p[k], h[k], h[j], w, pen.across)
			else:
				pen.line(p[k], p[j], h[k], h[j], w, Ink.INK, 1.0)


## A plane with its middle at `at`, its nose along `ang`, `l` long. `o`: "tail" (its colour), "up" (how high it flies: its
## wheels are down all the same), "four" (two engines on each wing), "cargo" (no windows, a wide door at its side).
static func plane(pen, at: Vector2, ang: float, l: float, o := {}) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var rad := l * 0.053
	var up: float = o.get("up", 0.0)
	var hc := up + l * 0.042 + rad
	var tail: Color = o.get("tail", Color(0.2, 0.32, 0.7))
	var nose := at + u * l * 0.5
	for leg: Array in [[0.39, 0.0, 0.5], [-0.035, 0.075, 1.0], [-0.035, -0.075, 1.0]]:  # the wheels
		var q := at + u * l * float(leg[0]) + v * l * float(leg[1])
		pen.upright(q, up + 4.0, hc - rad * 0.5, 1.6, pen.across)
		for e: float in [-1.0, 1.0]:
			pen.small_box(Ink._ob(q + v * e * 3.2, u, l * 0.011, 1.8), up, up + l * 0.022, Ink.PLAIN, DARK, DARK, 0.9)
	var far := 1.0 if v.dot(Ink.away) > 0.0 else -1.0
	_side(pen, at, u, v * far, l, rad, hc, tail, o.has("four"))
	_tailplane(pen, at, u, v * far, l, rad, hc)
	tube(pen, nose, u, BODY, l, rad, hc, func(t: float, z: float) -> Color: return tail if t > 0.86 else (WHITE if z > -0.35 else GREY), 2.2)
	var on := func(t: float, a: float) -> Array:  # a point of its skin
		var i := 0
		while i < BODY.size() - 2 and float(BODY[i + 1][0]) < t:
			i += 1
		var s := inverse_lerp(float(BODY[i][0]), float(BODY[i + 1][0]), t)
		var thick := lerpf(BODY[i][1], BODY[i + 1][1], s) * (rad + 0.5)
		return [nose - u * t * l + v * cos(a) * thick, hc + lerpf(BODY[i][2], BODY[i + 1][2], s) * rad + sin(a) * thick]
	var patch := func(t0: float, t1: float, a0: float, a1: float, col: Color) -> void:
		var c: Array = [on.call(t0, a0), on.call(t1, a0), on.call(t1, a1), on.call(t0, a1)]
		pen.bold = true
		pen.quad([c[0][0], c[1][0], c[2][0], c[3][0]], [c[0][1], c[1][1], c[2][1], c[3][1]], [Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
		pen.bold = false
	for e: float in [far, -far]:
		if v.dot(Ink.away) * e > 0.42:
			continue  # (that side can't be seen)
		var a := func(deg: float) -> float: return deg_to_rad(deg) if e > 0.0 else PI - deg_to_rad(deg)
		patch.call(0.2, 0.82, a.call(-14.0), a.call(-4.0), tail)  # a band along it
		if o.has("cargo"):
			patch.call(0.2, 0.3, a.call(-2.0), a.call(50.0), GREY)
		for k in (0 if o.has("cargo") else 34):
			var t := lerpf(0.165, 0.79, k / 33.0)
			if absf(t - 0.43) > 0.012:
				patch.call(t, t + 0.0075, a.call(9.0), a.call(25.0), DARK)
		for t: float in [0.125, 0.81]:  # the doors
			var c: Array = [on.call(t, a.call(-18.0)), on.call(t + 0.024, a.call(-18.0)), on.call(t + 0.024, a.call(36.0)), on.call(t, a.call(36.0))]
			for k in 4:
				pen.line(c[k][0], c[(k + 1) % 4][0], c[k][1], c[(k + 1) % 4][1], 1.0, Ink.INK, 0.0)
	for k in 4:  # what the pilots look out of
		var s := 34.0 + k * 28.0 + 2.0
		patch.call(0.046, 0.066, deg_to_rad(s), deg_to_rad(s + 24.0), DARK)
	# the fin
	var fin := PackedVector2Array([at - u * l * 0.335, at - u * l * 0.46, at - u * l * 0.515, at - u * l * 0.478])
	var fh := [hc + rad * 0.9, hc + rad * 1.5, hc + rad * 0.9 + l * 0.165, hc + rad * 0.9 + l * 0.165]
	sheet(pen, PackedVector2Array([fin[0], fin[1] - u * l * 0.01, fin[2], fin[3]]), [fh[0], hc + rad * 0.95, fh[2], fh[3]], tail, 2.0, 0.1)
	pen.line(at - u * l * 0.445, at - u * l * 0.497, hc + rad * 1.1, hc + rad * 0.9 + l * 0.16, 1.0, Ink.INK, 0.0)
	var m := at - u * l * 0.452
	var mh := hc + rad * 0.9 + l * 0.092
	var was: bool = pen.bold
	pen.bold = true
	for k in 10:  # its badge
		for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(k * TAU / 10.0), Vector2.from_angle((k + 1) * TAU / 10.0)]:
			pen._corner(m + u * q.x * l * 0.018, mh + q.y * l * 0.018, Vector2(0.1, 0.1), Ink.PLAIN, WHITE, 3.0, Ink.NO_SIDE)
	pen.bold = was
	_tailplane(pen, at, u, -v * far, l, rad, hc)
	_side(pen, at, u, -v * far, l, rad, hc, tail, o.has("four"))


## The wing and the engine on the side `s`.
static func _side(pen, at: Vector2, u: Vector2, s: Vector2, l: float, rad: float, hc: float, tail: Color, four := false) -> void:
	if four:  # (the outer one, further back: the wing sweeps)
		tube(pen, at + s * l * 0.3 + u * l * 0.02, u, POD, l * 0.1, l * 0.024, hc - rad * 0.5 + l * 0.005, func(t: float, _z: float) -> Color: return tail if t < 0.5 else GREY, 1.6, 12)
		if u.dot(Ink.away) < 0.35:
			pen.bold = true
			for k in 12:
				for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(k * TAU / 12.0), Vector2.from_angle((k + 1) * TAU / 12.0)]:
					pen._corner(at + s * (l * 0.3 + q.x * l * 0.019) + u * (l * 0.02 + 0.4), hc - rad * 0.5 + l * 0.005 + q.y * l * 0.019, Vector2(0.1, 0.1), Ink.PLAIN, DARK, 3.0, u.angle())
			pen.bold = false
	var h0 := hc - rad * 0.5
	var rise := l * 0.045
	var er := l * 0.027
	var e := at + s * l * 0.162 + u * l * 0.135
	var eh := maxf(h0 + rise * 0.25 - er * 1.25, hc - rad - l * 0.042 + er + 2.5)
	tube(pen, e, u, POD, l * 0.115, er, eh, func(t: float, _z: float) -> Color: return tail if t < 0.5 else GREY, 1.6, 12)
	if u.dot(Ink.away) < 0.35:  # its mouth, and the fan in it
		for part: Array in [[0.9, WHITE], [0.76, DARK], [0.2, WHITE]]:
			pen.bold = true
			for k in 14:
				for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(k * TAU / 14.0), Vector2.from_angle((k + 1) * TAU / 14.0)]:
					pen._corner(e + u * 0.4 + s * q.x * er * float(part[0]), eh + q.y * er * float(part[0]), Vector2(0.1, 0.1), Ink.PLAIN, part[1], 3.0, u.angle())
			pen.bold = false
	var at_ := func(x: float, y: float) -> Vector2: return at + u * x * l + s * y * l
	var p := PackedVector2Array([at_.call(0.125, 0.035), at_.call(-0.13, 0.465), at_.call(-0.172, 0.472), at_.call(-0.085, 0.19), at_.call(-0.09, 0.035)])
	var h := [h0, h0 + rise, h0 + rise, h0 + rise * 0.4, h0]
	sheet(pen, p, h, Color(0.9, 0.92, 0.95), 2.0, 0.08)
	for k: Array in [[-0.055, 0.04, -0.052, 0.19], [-0.052, 0.19, -0.128, 0.40], [0.1, 0.05, -0.128, 0.45]]:  # its flaps, its front edge
		pen.line(at_.call(k[0], k[1]), at_.call(k[2], k[3]), h0 + rise * float(k[1]) / 0.47 + 0.3, h0 + rise * float(k[3]) / 0.47 + 0.3, 1.0, Ink.INK, 0.0)
	for y: float in [0.1, 0.24, 0.33]:
		pen.line(at_.call(-0.05 - maxf(0.0, y - 0.19) * 0.36, y), at_.call(-0.1 - maxf(0.0, y - 0.19) * 0.3, y), h0 + rise * y / 0.47 + 0.4, h0 + rise * y / 0.47 + 0.4, 1.6, Ink.INK, 0.0)
	var tip := h0 + rise  # and its tip, turned up
	sheet(pen, PackedVector2Array([at_.call(-0.13, 0.465), at_.call(-0.172, 0.472), at_.call(-0.195, 0.482), at_.call(-0.172, 0.482)]), [tip, tip, tip + l * 0.05, tip + l * 0.05], tail, 1.5, 0.1)


static func _tailplane(pen, at: Vector2, u: Vector2, s: Vector2, l: float, rad: float, hc: float) -> void:
	var h := hc + rad * 0.55
	var at_ := func(x: float, y: float) -> Vector2: return at + u * x * l + s * y * l
	sheet(pen, PackedVector2Array([at_.call(-0.385, 0.02), at_.call(-0.472, 0.165), at_.call(-0.5, 0.168), at_.call(-0.462, 0.015)]), [h, h + l * 0.015, h + l * 0.015, h], Color(0.9, 0.92, 0.95), 1.8, 0.08)


## One that came down and broke in two behind its wings, lying on its belly: the front half with one wing down and the other torn
## off, the tail half turned away from it, its inside open to the eye. `gap` is where it broke.
static func wreck(pen, gap: Vector2, ang: float, l: float, tail: Color, rng: RandomNumberGenerator) -> void:
	var rad := l * 0.053
	var hc := rad * 0.9
	var soot := Color(0.2, 0.2, 0.27)
	var old := Color(0.86, 0.86, 0.85)
	# the tail half
	var u := Vector2.from_angle(ang + 0.36)
	var v := u.orthogonal()
	var far := 1.0 if v.dot(Ink.away) > 0.0 else -1.0
	var at := gap - u * l * 0.065 + u * l * 0.1
	var nose := at + u * l * 0.5
	var rows := _cut(0.6, 1.0, 13)
	_tailplane(pen, at, u, v * far, l, rad, hc)
	tube(pen, nose, u, rows, l, rad, hc, func(t: float, z: float) -> Color: return (tail if t > 0.86 else (old if z > -0.35 else GREY)).lerp(soot, clampf((0.74 - t) * 6.5, 0.0, 0.85)), 2.2)
	var glass: Array = []
	for k in 8:
		glass.append(0.675 + k * 0.0185)
	_holes(pen, rows, nose, u, l, rad, hc, v, glass)
	_hollow(pen, nose - u * l * 0.6, u, rad, hc, soot, rng)
	var fin := PackedVector2Array([at - u * l * 0.335, at - u * l * 0.47, at - u * l * 0.515, at - u * l * 0.478])
	sheet(pen, fin, [hc + rad * 0.9, hc + rad * 0.95, hc + rad * 0.9 + l * 0.165, hc + rad * 0.9 + l * 0.165], tail, 2.0, 0.1)
	pen.line(at - u * l * 0.445, at - u * l * 0.497, hc + rad * 1.1, hc + rad * 0.9 + l * 0.16, 1.0, Ink.INK, 0.0)
	_tailplane(pen, at, u, -v * far, l, rad, hc)
	# the front half
	u = Vector2.from_angle(ang - 0.17)
	v = u.orthogonal()
	far = 1.0 if v.dot(Ink.away) > 0.0 else -1.0
	at = gap + u * l * 0.165
	nose = at + u * l * 0.5
	rows = _cut(0.0, 0.56, 22)
	var wing := Color(0.86, 0.88, 0.9)
	var at_ := func(x: float, y: float) -> Vector2: return at + u * x * l + v * far * y * l
	sheet(pen, PackedVector2Array([at_.call(0.125, 0.035), at_.call(-0.13, 0.465), at_.call(-0.172, 0.472), at_.call(-0.085, 0.19), at_.call(-0.05, 0.035)]), [rad * 0.8, 3.0, 3.0, rad * 0.5, rad * 0.8], wing, 2.0, 0.1)
	for k: Array in [[-0.055, 0.05, -0.052, 0.19], [-0.052, 0.19, -0.128, 0.40], [0.1, 0.05, -0.128, 0.45]]:
		pen.line(at_.call(k[0], k[1]), at_.call(k[2], k[3]), rad * 0.8, 4.0, 1.0, Ink.INK, 0.0)
	tube(pen, at_.call(0.15, 0.17), u, POD, l * 0.1, l * 0.026, l * 0.02, func(t: float, _z: float) -> Color: return tail if t < 0.5 else GREY, 1.6, 12)
	_ragged(pen, nose - u * l * 0.56, -u, rad, hc, soot, rng)
	tube(pen, nose, u, rows, l, rad, hc, func(t: float, z: float) -> Color: return (old if z > -0.35 else GREY).lerp(soot, clampf((t - 0.42) * 6.5, 0.0, 0.85)), 2.2)
	glass = []
	for k in 18:
		if k != 7 and k != 12:
			glass.append(0.165 + k * 0.0185)
	_holes(pen, rows, nose, u, l, rad, hc, v, glass)
	_front_glass(pen, BODY, nose, u, l, rad, hc, 0.046, 0.066)
	for e: Array in [[0.2, 0.235], [0.37, 0.43]]:  # plates torn loose, what shows under them
		_spot(pen, rows, nose, u, l, rad, hc, v, e[0], e[1], 36.0, 72.0, Color(0.6, 0.55, 0.53))
	# what is left of the near wing, the rest of it on the ground, and the engine that came off
	far = -far
	sheet(pen, PackedVector2Array([at_.call(0.125, -0.04), at_.call(0.02, -0.2), at_.call(0.0, -0.175), at_.call(-0.02, -0.225), at_.call(-0.05, -0.17), at_.call(-0.085, -0.2), at_.call(-0.07, -0.04)]), [rad * 0.8, 6.0, 6.0, 5.0, 5.0, 5.0, rad * 0.8], wing.lerp(soot, 0.35), 2.0, 0.1)
	var off := at_.call(-0.16, -0.33) as Vector2
	var w := (v * far).rotated(-0.55 * far)
	var f := w.orthogonal() * far
	sheet(pen, PackedVector2Array([off - w * l * 0.11 + f * l * 0.055, off - w * l * 0.075 + f * l * 0.02, off - w * l * 0.12, off - w * l * 0.08 - f * l * 0.045, off + w * l * 0.13 - f * l * 0.02, off + w * l * 0.13 + f * l * 0.02]), [3.0, 3.0, 3.0, 3.0, 8.0, 8.0], wing, 2.0, 0.05)
	pen.line(off - w * l * 0.08 - f * l * 0.02, off + w * l * 0.12 - f * l * 0.005, 3.4, 8.4, 1.0, Ink.INK, 0.0)
	var pod := at_.call(0.26, -0.18) as Vector2
	var pu := u.rotated(0.75)
	tube(pen, pod, pu, POD, l * 0.105, l * 0.027, l * 0.027, func(t: float, _z: float) -> Color: return tail if t < 0.5 else GREY.lerp(soot, 0.4), 1.6, 12)
	for part: Array in [[0.9, WHITE], [0.76, DARK], [0.2, WHITE]]:
		_disc(pen, pod + pu * 0.4, pu, l * 0.027 * float(part[0]), l * 0.027, part[1])


## The rows of BODY between two places along it, evenly.
static func _cut(t0: float, t1: float, many: int) -> Array:
	var out: Array = []
	for k in many:
		var t := lerpf(t0, t1, k / (many - 1.0))
		var i := 0
		while i < BODY.size() - 2 and float(BODY[i + 1][0]) < t:
			i += 1
		var s := inverse_lerp(float(BODY[i][0]), float(BODY[i + 1][0]), t)
		out.append([t, lerpf(BODY[i][1], BODY[i + 1][1], s), lerpf(BODY[i][2], BODY[i + 1][2], s)])
	return out


static func _spot(pen, rows: Array, nose: Vector2, u: Vector2, l: float, rad: float, hc: float, v: Vector2, t0: float, t1: float, a0: float, a1: float, col: Color) -> void:
	for e: float in [1.0, -1.0]:
		if v.dot(Ink.away) * e > 0.42:
			continue
		var c: Array = []
		for q: Array in [[t0, a0], [t1, a0], [t1, a1], [t0, a1]]:
			c.append(_skin(rows, nose, u, l, rad, hc, q[0], deg_to_rad(q[1]) if e > 0.0 else PI - deg_to_rad(q[1])))
		pen.bold = true
		pen.quad([c[0][0], c[1][0], c[2][0], c[3][0]], [c[0][1], c[1][1], c[2][1], c[3][1]], [Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
		pen.bold = false


static func _holes(pen, rows: Array, nose: Vector2, u: Vector2, l: float, rad: float, hc: float, v: Vector2, at: Array) -> void:
	for t: float in at:
		_spot(pen, rows, nose, u, l, rad, hc, v, t, t + 0.009, 8.0, 27.0, DARK)


static func _disc(pen, at: Vector2, u: Vector2, r: float, h: float, col: Color) -> void:
	var v := u.orthogonal()
	pen.bold = true
	for k in 16:
		for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(k * TAU / 16.0), Vector2.from_angle((k + 1) * TAU / 16.0)]:
			pen._corner(at + v * q.x * r, h + q.y * r, Vector2(0.1, 0.1), Ink.PLAIN, col, 3.0, u.angle())
	pen.bold = false


## Where the body broke, seen from its open end: its skin in shreds, the dark inside, the floor and a row of seats.
static func _hollow(pen, at: Vector2, u: Vector2, rad: float, hc: float, soot: Color, rng: RandomNumberGenerator) -> void:
	var v := u.orthogonal()
	_disc(pen, at + u * 0.3, u, rad, hc, Color(0.62, 0.6, 0.6))
	_disc(pen, at + u * 0.6, u, rad * 0.86, hc, Color(0.11, 0.12, 0.2))
	pen.line(at + u * 0.9 - v * rad * 0.8, at + u * 0.9 + v * rad * 0.8, hc - rad * 0.25, hc - rad * 0.25, 2.0, Color(0.62, 0.6, 0.6), 0.0)
	for k: float in [-0.55, -0.27, 0.27, 0.55]:
		pen.upright(at + u * 1.1 + v * rad * k, hc - rad * 0.2, hc + rad * 0.28, 3.0, pen.across)
	_ragged(pen, at, u, rad, hc, soot, rng)


static func _ragged(pen, at: Vector2, u: Vector2, rad: float, hc: float, soot: Color, rng: RandomNumberGenerator) -> void:
	var v := u.orthogonal()
	for k in 15:
		var a := k * TAU / 15.0 + rng.randf_range(-0.1, 0.1)
		if sin(a) < -0.55:
			continue
		var long := rng.randf_range(0.2, 1.05) * rad
		var wide := rng.randf_range(0.2, 0.34)
		var p := PackedVector2Array([at + v * cos(a - wide) * rad, at + v * cos(a) * rad * 1.08 + u * long, at + v * cos(a + wide) * rad])
		sheet(pen, p, [maxf(0.5, hc + sin(a - wide) * rad), maxf(0.5, hc + sin(a) * rad * 1.04), maxf(0.5, hc + sin(a + wide) * rad)], Color(0.8, 0.8, 0.8).lerp(soot, rng.randf_range(0.1, 0.9)), 1.1, 0.1)


## A small one with a propeller, its straight wing on top (a Cessna 172: 8.3 m long, 11 m across).
static func small(pen, at: Vector2, ang: float, l: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var rad := l * 0.075
	var hc := l * 0.1 + rad
	for leg: Array in [[0.34, 0.0], [0.04, 0.15], [0.04, -0.15]]:
		var q := at + u * l * float(leg[0]) + v * l * float(leg[1])
		pen.line(q, at + u * l * float(leg[0]), 3.0, hc - rad * 0.6, 1.5, Ink.INK, 0.0)
		pen.small_box(Ink._ob(q, u, l * 0.03, 1.8), 0.0, l * 0.055, Ink.PLAIN, DARK, DARK, 0.9)
	var rows := [[0.0, 0.3, 0.0], [0.03, 0.75, 0.0], [0.12, 0.95, 0.0], [0.24, 1.1, 0.15], [0.45, 1.05, 0.2], [0.62, 0.65, 0.2], [0.85, 0.36, 0.25], [1.0, 0.16, 0.3]]
	tube(pen, at + u * l * 0.5, u, rows, l, rad, hc, func(t: float, z: float) -> Color: return tint if t < 0.16 or z < -0.2 else (DARK if t > 0.2 and t < 0.4 and z > 0.25 and z < 0.9 else WHITE), 1.7, 12)
	var at_ := func(x: float, y: float) -> Vector2: return at + u * x * l + v * y * l
	sheet(pen, PackedVector2Array([at_.call(-0.4, -0.2), at_.call(-0.4, 0.2), at_.call(-0.49, 0.2), at_.call(-0.49, -0.2)]), [hc + 2.0, hc + 2.0, hc + 2.0, hc + 2.0], WHITE, 1.4, 0.05)
	sheet(pen, PackedVector2Array([at_.call(-0.33, 0), at_.call(-0.47, 0), at_.call(-0.5, 0), at_.call(-0.44, 0)]), [hc + 3.0, hc + 3.0, hc + l * 0.2, hc + l * 0.2], tint, 1.5, 0.1)
	var top := hc + rad * 1.3
	sheet(pen, PackedVector2Array([at_.call(0.16, -0.66), at_.call(0.2, 0), at_.call(0.16, 0.66), at_.call(0.0, 0.66), at_.call(-0.01, 0), at_.call(0.0, -0.66)]), [top + 3.0, top, top + 3.0, top + 3.0, top, top + 3.0], WHITE, 1.8, 0.04)
	for e: float in [-1.0, 1.0]:
		pen.line(at_.call(0.03, 0.12 * e), at_.call(0.03, 0.62 * e), top + 0.5, top + 3.0, 0.9, Ink.INK, 0.0)
		sheet(pen, PackedVector2Array([at_.call(0.16, 0.56 * e), at_.call(0.16, 0.66 * e), at_.call(0.0, 0.66 * e), at_.call(0.0, 0.56 * e)]), [top + 3.1, top + 3.3, top + 3.3, top + 3.1], tint, 1.0, 0.05)
	pen.line(at_.call(0.515, -0.12), at_.call(0.515, 0.12), hc - l * 0.07, hc + l * 0.07, 2.4, Ink.INK, 0.0)


## A helicopter without its rotor (that turns: air_land.gd).
static func copter(pen, at: Vector2, ang: float, l: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var hc := l * 0.2
	for e: float in [-1.0, 1.0]:
		pen.line(at + u * l * 0.34 + v * e * l * 0.12, at - u * l * 0.14 + v * e * l * 0.12, 2.0, 2.0, 2.6, Ink.INK, 1.0)
		for x: float in [0.22, -0.04]:
			pen.line(at + u * l * x + v * e * l * 0.12, at + u * l * x + v * e * l * 0.05, 2.0, hc - l * 0.07, 1.4, Ink.INK, 0.0)
	tube(pen, at + u * l * 0.4, u, [[0.0, 0.2, -0.2], [0.04, 0.6, -0.1], [0.13, 0.95, 0.0], [0.3, 1.05, 0.05], [0.44, 0.8, 0.2], [0.54, 0.34, 0.45], [0.8, 0.24, 0.5], [1.0, 0.14, 0.55]], l, l * 0.115, hc,
		func(t: float, z: float) -> Color: return DARK if t < 0.2 and z > -0.2 else (tint if t < 0.5 else WHITE), 1.8, 12)
	sheet(pen, PackedVector2Array([at - u * l * 0.52, at - u * l * 0.6, at - u * l * 0.66, at - u * l * 0.6]), [hc + 2.0, hc + 2.0, hc + l * 0.16, hc + l * 0.16], tint, 1.5, 0.1)
	pen.drum(at + u * l * 0.08, l * 0.03, hc + l * 0.1, hc + l * 0.17, GREY, GREY, -pen.away, 1.2)


## Its shape on the ground, for its shadow.
static func flat(at: Vector2, ang: float, l: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var half := [[0.5, 0.0], [0.44, 0.04], [0.125, 0.05], [-0.13, 0.465], [-0.172, 0.472], [-0.085, 0.19], [-0.09, 0.05], [-0.36, 0.035], [-0.472, 0.165], [-0.5, 0.168], [-0.47, 0.015]]
	for q: Array in half:
		out.append(at + Vector2(float(q[0]), float(q[1])).rotated(ang) * l)
	half.reverse()
	for q: Array in half.slice(0, -1):
		out.append(at + Vector2(float(q[0]), -float(q[1])).rotated(ang) * l)
	return out


# ---------------------------------------------------------------- the other kinds

## A point on the skin of a round body (`rows`): how far back, and how far round it (0: its left or right, 90 degrees: its top).
static func _skin(rows: Array, nose: Vector2, u: Vector2, l: float, rad: float, hc: float, t: float, a: float) -> Array:
	var i := 0
	while i < rows.size() - 2 and float(rows[i + 1][0]) < t:
		i += 1
	var s := inverse_lerp(float(rows[i][0]), float(rows[i + 1][0]), t)
	return [nose - u * t * l + u.orthogonal() * cos(a) * lerpf(rows[i][1], rows[i + 1][1], s) * (rad + 0.5), hc + lerpf(rows[i][2], rows[i + 1][2], s) * rad + sin(a) * lerpf(rows[i][1], rows[i + 1][1], s) * (rad + 0.5)]


## Panes, bands and doors on that skin, on each side that can be seen: [from, to, how many, its gap, low, high (degrees), colour].
static func _panes(pen, rows: Array, nose: Vector2, u: Vector2, l: float, rad: float, hc: float, list: Array) -> void:
	for e: float in [-1.0, 1.0]:
		if u.orthogonal().dot(Ink.away) * e > 0.42:
			continue
		for q: Array in list:
			var n: int = q[2]
			var step := (float(q[1]) - float(q[0])) / n
			for k in n:
				var t0 := float(q[0]) + step * k
				var t1 := t0 + step * (1.0 - float(q[3]))
				var lo := deg_to_rad(q[4]) if e > 0.0 else PI - deg_to_rad(q[4])
				var hi := deg_to_rad(q[5]) if e > 0.0 else PI - deg_to_rad(q[5])
				var c: Array = []
				for m: Array in [[t0, lo], [t1, lo], [t1, hi], [t0, hi]]:
					c.append(_skin(rows, nose, u, l, rad, hc, m[0], m[1]))
				pen.bold = true
				pen.quad([c[0][0], c[1][0], c[2][0], c[3][0]], [c[0][1], c[1][1], c[2][1], c[3][1]], [Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, q[6], [3.0, 3.0, 3.0, 3.0])
				pen.bold = false


## What its pilots look out of, over the nose from t0 to t1.
static func _front_glass(pen, rows: Array, nose: Vector2, u: Vector2, l: float, rad: float, hc: float, t0: float, t1: float) -> void:
	for k in 4:
		var a := deg_to_rad(30.0 + k * 30.0 + 2.0)
		var b := deg_to_rad(30.0 + k * 30.0 + 27.0)
		var c: Array = []
		for m: Array in [[t0, a], [t1, a], [t1, b], [t0, b]]:
			c.append(_skin(rows, nose, u, l, rad, hc, m[0], m[1]))
		pen.bold = true
		pen.quad([c[0][0], c[1][0], c[2][0], c[3][0]], [c[0][1], c[1][1], c[2][1], c[3][1]], [Vector2.ZERO, Vector2(0.02, 0), Vector2(0.02, 0.02), Vector2(0, 0.02)], Ink.PLAIN, DARK, [3.0, 3.0, 3.0, 3.0])
		pen.bold = false


## Wheels: [how far forward, how far out] for each leg.
static func _legs(pen, at: Vector2, u: Vector2, l: float, hc: float, legs: Array, up := 0.0) -> void:
	for leg: Array in legs:
		var q := at + u * l * float(leg[0]) + u.orthogonal() * l * float(leg[1])
		pen.upright(q, up + 3.0, hc, 1.6, pen.across)
		for e: float in [-1.0, 1.0]:
			pen.small_box(Ink._ob(q + u.orthogonal() * e * 2.6, u, l * 0.014, 1.6), up, up + l * 0.028, Ink.PLAIN, DARK, DARK, 0.9)


## A tall fin with the small wing on its top.
static func _t_tail(pen, at: Vector2, u: Vector2, l: float, hc: float, rad: float, high: float, half: float, tint: Color) -> void:
	var v := u.orthogonal()
	var foot := hc + rad * 0.8
	var top := foot + l * high
	sheet(pen, PackedVector2Array([at - u * l * 0.33, at - u * l * 0.47, at - u * l * 0.51, at - u * l * 0.43]), [foot, foot, top, top], tint, 2.0, 0.1)
	pen.line(at - u * l * 0.44, at - u * l * 0.485, foot + 2.0, top - 2.0, 1.0, Ink.INK, 0.0)
	var p := PackedVector2Array()
	for q: Array in [[-0.41, 0.0], [-0.465, half], [-0.505, half], [-0.5, 0.0], [-0.505, -half], [-0.465, -half]]:
		p.append(at + u * l * float(q[0]) + v * l * float(q[1]))
	sheet(pen, p, [top, top, top, top, top, top], Color(0.9, 0.92, 0.95), 1.8, 0.06)
	pen.line(at - u * l * 0.478 + v * l * half * 0.95, at - u * l * 0.478 - v * l * half * 0.95, top + 0.3, top + 0.3, 1.0, Ink.INK, 0.0)


## The blades of a propeller, seen from the front: a nose cone and `many` blades.
static func _blades(pen, at: Vector2, u: Vector2, h: float, r: float, many: int) -> void:
	var v := u.orthogonal()
	for k in many:
		var a := k * TAU / many + 0.4
		pen.line(at, at + v * cos(a) * r, h, h + sin(a) * r, 2.6, Ink.INK, 0.0)
	tube(pen, at + u * r * 0.3, u, [[0.0, 0.1, 0.0], [0.5, 0.8, 0.0], [1.0, 1.0, 0.0]], r * 0.34, r * 0.17, h, func(_t: float, _z: float) -> Color: return GREY, 1.0, 8)


## A short-hop airliner: its long wing on top of the body, a propeller at each side of it, the tail's small wing up on the fin
## (an ATR 72: 27 m long, 27 m across).
static func prop_liner(pen, at: Vector2, ang: float, l: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var rad := l * 0.054
	var hc := l * 0.03 + rad
	var nose := at + u * l * 0.5
	_legs(pen, at, u, l, hc, [[0.4, 0.0], [-0.02, 0.07], [-0.02, -0.07]])
	var top := hc + rad * 1.02
	var pods := func(e: float) -> void:
		var front := at + u * l * 0.2 + v * e * l * 0.16
		tube(pen, front, u, [[0.0, 0.5, 0.0], [0.1, 0.9, 0.0], [0.45, 1.0, 0.0], [0.8, 0.6, 0.25], [1.0, 0.2, 0.5]], l * 0.27, l * 0.024, top - l * 0.016, func(t: float, _z: float) -> Color: return tint if t < 0.5 else WHITE, 1.5, 10)
		_blades(pen, front, u, top - l * 0.016, l * 0.07, 6)
	var far := 1.0 if v.dot(Ink.away) > 0.0 else -1.0
	pods.call(far)
	tube(pen, nose, u, BODY, l, rad, hc, func(t: float, z: float) -> Color: return tint if t > 0.84 or z < -0.2 else WHITE, 2.2)
	_panes(pen, BODY, nose, u, l, rad, hc, [[0.2, 0.8, 22, 0.5, 6.0, 26.0, DARK], [0.16, 0.84, 1, 0.0, -18.0, -10.0, tint], [0.135, 0.165, 1, 0.0, -14.0, 34.0, GREY], [0.8, 0.825, 1, 0.0, -14.0, 34.0, GREY]])
	_front_glass(pen, BODY, nose, u, l, rad, hc, 0.05, 0.08)
	pods.call(-far)
	var wing := PackedVector2Array()
	for q: Array in [[0.09, 0.0], [0.09, 0.2], [0.065, 0.5], [0.005, 0.5], [-0.03, 0.2], [-0.03, 0.0], [-0.03, -0.2], [0.005, -0.5], [0.065, -0.5], [0.09, -0.2]]:
		wing.append(at + u * l * float(q[0]) + v * l * float(q[1]))
	var flat_h: Array = []
	flat_h.resize(wing.size())
	flat_h.fill(top)
	sheet(pen, wing, flat_h, Color(0.93, 0.95, 0.98), 2.0, 0.04)
	for e: float in [-1.0, 1.0]:
		pen.line(at + u * l * -0.006 + v * e * l * 0.06, at + u * l * 0.018 + v * e * l * 0.48, top + 0.3, top + 0.3, 1.0, Ink.INK, 0.0)
		var tip := func(x: float, y: float) -> Vector2: return at + u * l * x + v * e * l * y
		sheet(pen, PackedVector2Array([tip.call(0.069, 0.45), tip.call(0.065, 0.5), tip.call(0.005, 0.5), tip.call(0.0, 0.45)]), [top + 0.3, top + 0.3, top + 0.3, top + 0.3], tint, 1.0, 0.05)
	_t_tail(pen, at, u, l, hc, rad, 0.16, 0.14, tint)


## A private jet: slim, few windows, its two engines by the tail (a Learjet or a Falcon: 17 m long, 16 m across).
static func jet(pen, at: Vector2, ang: float, l: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var rad := l * 0.052
	var hc := l * 0.045 + rad
	var rows := [[0.0, 0.03, -0.4], [0.03, 0.3, -0.32], [0.08, 0.56, -0.2], [0.14, 0.82, -0.08], [0.2, 1.0, 0.0], [0.4, 1.0, 0.0], [0.6, 1.0, 0.0], [0.76, 0.84, 0.12], [0.9, 0.5, 0.36], [1.0, 0.16, 0.6]]
	var nose := at + u * l * 0.5
	_legs(pen, at, u, l, hc, [[0.36, 0.0], [-0.06, 0.09], [-0.06, -0.09]])
	var far := 1.0 if v.dot(Ink.away) > 0.0 else -1.0
	var wing := func(e: float) -> void:
		var p := func(x: float, y: float) -> Vector2: return at + u * l * x + v * e * l * y
		var h := hc - rad * 0.55
		sheet(pen, PackedVector2Array([p.call(0.1, 0.03), p.call(-0.1, 0.44), p.call(-0.155, 0.45), p.call(-0.12, 0.03)]), [h, h + l * 0.025, h + l * 0.025, h], Color(0.9, 0.92, 0.95), 1.8, 0.06)
		pen.line(p.call(-0.085, 0.06), p.call(-0.125, 0.42), h + 1.0, h + l * 0.024, 0.9, Ink.INK, 0.0)
		sheet(pen, PackedVector2Array([p.call(-0.1, 0.44), p.call(-0.155, 0.45), p.call(-0.19, 0.465), p.call(-0.15, 0.465)]), [h + l * 0.025, h + l * 0.025, h + l * 0.085, h + l * 0.085], tint, 1.4, 0.1)
	var pod := func(e: float) -> void:
		tube(pen, at - u * l * 0.17 + v * e * l * 0.1, u, POD, l * 0.17, l * 0.034, hc + rad * 0.5, func(t: float, _z: float) -> Color: return GREY if t < 0.1 or t > 0.7 else WHITE, 1.5, 10)
		if u.dot(Ink.away) < 0.35:  # (the dark mouth of it)
			pen.bold = true
			for k in 12:
				for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(k * TAU / 12.0), Vector2.from_angle((k + 1) * TAU / 12.0)]:
					pen._corner(at - u * l * 0.168 + v * (e * l * 0.1 + q.x * l * 0.026), hc + rad * 0.5 + q.y * l * 0.026, Vector2(0.1, 0.1), Ink.PLAIN, DARK, 3.0, u.angle())
			pen.bold = false
	wing.call(far)
	pod.call(far)
	tube(pen, nose, u, rows, l, rad, hc, func(_t: float, z: float) -> Color: return tint if z < -0.2 else WHITE, 2.0, 14)
	_panes(pen, rows, nose, u, l, rad, hc, [[0.29, 0.6, 7, 0.42, 6.0, 32.0, DARK], [0.2, 0.86, 1, 0.0, -16.0, -6.0, tint], [0.225, 0.265, 1, 0.0, -18.0, 40.0, GREY]])
	_front_glass(pen, rows, nose, u, l, rad, hc, 0.12, 0.165)
	wing.call(-far)
	pod.call(-far)
	_t_tail(pen, at, u, l, hc, rad, 0.17, 0.15, tint)


## One with two wings, one over the other, held apart by struts, and an open seat (a Stearman: 7.6 m long, 9.8 m across).
static func biplane(pen, at: Vector2, ang: float, l: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var rad := l * 0.068
	var hc := l * 0.13 + rad
	_legs(pen, at, u, l, hc - rad, [[0.24, 0.11], [0.24, -0.11], [-0.46, 0.0]])
	var wing := func(x: float, half: float, h: float, col: Color) -> void:
		var p := PackedVector2Array()
		for q: Array in [[x, -half], [x, half], [x - 0.02, half + 0.03], [x - 0.13, half + 0.03], [x - 0.16, half], [x - 0.16, -half], [x - 0.13, -half - 0.03], [x - 0.02, -half - 0.03]]:
			p.append(at + u * l * float(q[0]) + v * l * float(q[1]))
		sheet(pen, p, [h, h, h, h, h, h, h, h], col, 1.8, 0.05)
		for k in 9:  # its ribs
			var y := lerpf(-half, half, k / 8.0)
			pen.line(at + u * l * (x - 0.01) + v * l * y, at + u * l * (x - 0.15) + v * l * y, h + 0.3, h + 0.3, 0.8, Ink.INK, 0.0)
	wing.call(0.21, 0.56, hc - rad * 0.7, tint)
	var top := hc + l * 0.17
	var rows := [[0.0, 0.7, 0.0], [0.03, 1.2, 0.0], [0.1, 1.25, 0.0], [0.13, 0.95, 0.0], [0.3, 1.0, 0.05], [0.55, 0.85, 0.05], [0.8, 0.5, 0.1], [1.0, 0.18, 0.2]]
	tube(pen, at + u * l * 0.46, u, rows, l * 0.96, rad, hc, func(t: float, _z: float) -> Color: return GREY if t < 0.11 else tint, 1.8, 12)
	for x: float in [0.0, -0.13]:  # where one sits
		pen.small_box(Ink._ob(at + u * l * x, u, l * 0.035, l * 0.035), hc + rad * 0.8, hc + rad * 1.12, Ink.PLAIN, DARK, DARK, 1.0)
	_blades(pen, at + u * l * 0.47, u, hc, l * 0.15, 2)
	for e: float in [-1.0, 1.0]:
		for y: float in [0.1, 0.42]:
			for x: float in [0.18, 0.08]:
				pen.line(at + u * l * x + v * e * l * y, at + u * l * (x + 0.06) + v * e * l * y, hc - rad * 0.6, top, 1.5, Ink.INK, 0.0)
	var tp := PackedVector2Array()
	for q: Array in [[-0.34, 0.0], [-0.4, 0.18], [-0.48, 0.18], [-0.46, 0.0], [-0.48, -0.18], [-0.4, -0.18]]:
		tp.append(at + u * l * float(q[0]) + v * l * float(q[1]))
	sheet(pen, tp, [hc + 1.0, hc + 1.0, hc + 1.0, hc + 1.0, hc + 1.0, hc + 1.0], WHITE, 1.4, 0.05)
	sheet(pen, PackedVector2Array([at - u * l * 0.36, at - u * l * 0.48, at - u * l * 0.53, at - u * l * 0.46]), [hc + 2.0, hc + 2.0, hc + l * 0.16, hc + l * 0.18], WHITE, 1.5, 0.1)
	wing.call(0.27, 0.6, top, WHITE)


## A big rescue helicopter: a long cabin with windows and a wide door, wheels, a fin with its small rotor.
static func rescue(pen, at: Vector2, ang: float, l: float, tint: Color, band: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var rad := l * 0.088
	var hc := l * 0.05 + rad
	var nose := at + u * l * 0.42
	var rows := [[0.0, 0.2, -0.35], [0.04, 0.6, -0.2], [0.1, 0.92, -0.05], [0.18, 1.05, 0.0], [0.42, 1.05, 0.0], [0.52, 0.8, 0.2], [0.6, 0.42, 0.5], [0.85, 0.26, 0.62], [1.0, 0.16, 0.7]]
	_legs(pen, at, u, l, hc, [[0.28, 0.0], [-0.02, 0.1], [-0.02, -0.1]])
	tube(pen, nose, u, rows, l, rad, hc, func(t: float, _z: float) -> Color: return band if t > 0.2 and t < 0.27 else tint, 2.0, 14)
	_panes(pen, rows, nose, u, l, rad, hc, [[0.08, 0.16, 1, 0.0, 2.0, 42.0, DARK], [0.28, 0.42, 1, 0.0, -24.0, 40.0, WHITE], [0.295, 0.405, 2, 0.2, 8.0, 30.0, DARK], [0.6, 0.8, 1, 0.0, -20.0, 20.0, band]])
	_front_glass(pen, rows, nose, u, l, rad, hc, 0.05, 0.13)
	tube(pen, at + u * l * 0.16, u, [[0.0, 0.5, 0.0], [0.15, 0.95, 0.0], [0.7, 1.0, 0.0], [1.0, 0.5, 0.0]], l * 0.26, l * 0.045, hc + rad * 1.05, func(_t: float, _z: float) -> Color: return GREY, 1.6, 10)
	var h := hc + rad * 0.6
	sheet(pen, PackedVector2Array([at - u * l * 0.48, at - u * l * 0.58, at - u * l * 0.66, at - u * l * 0.6]), [h, h, h + l * 0.15, h + l * 0.15], band, 1.6, 0.1)
	var hub := at - u * l * 0.6 + v * l * 0.02
	for k in 4:
		var a := k * PI * 0.5 + 0.5
		pen.line(hub, hub + u * cos(a) * l * 0.075, h + l * 0.11, h + l * 0.11 + sin(a) * l * 0.075, 2.0, Ink.INK, 0.0)
	pen.drum(at + u * l * 0.06, l * 0.018, hc + rad * 1.4, hc + rad * 1.9, GREY, GREY, -pen.away, 1.2)


## How high its rotor is.
static func rescue_top(l: float) -> float:
	return l * (0.05 + 0.088 * 2.9)


## One with a rotor at each end, and a door at the back (a Chinook: its body 15.5 m long, with the rotors 30 m).
static func twin(pen, at: Vector2, ang: float, l: float, tint: Color, band: Color) -> void:
	var u := Vector2.from_angle(ang)
	var rad := l * 0.095
	var hc := l * 0.04 + rad
	var nose := at + u * l * 0.5
	var rows := [[0.0, 0.25, -0.35], [0.04, 0.65, -0.2], [0.1, 0.95, -0.04], [0.16, 1.0, 0.0], [0.5, 1.0, 0.0], [0.82, 1.0, 0.0], [0.94, 0.85, 0.15], [1.0, 0.6, 0.35]]
	_legs(pen, at, u, l, hc, [[0.24, 0.1], [0.24, -0.1], [-0.28, 0.11], [-0.28, -0.11]])
	var front := at + u * l * 0.33
	var back := at - u * l * 0.4
	tube(pen, nose, u, rows, l, rad, hc, func(_t: float, _z: float) -> Color: return tint, 2.2, 14)
	_panes(pen, rows, nose, u, l, rad, hc, [[0.08, 0.15, 1, 0.0, 4.0, 40.0, DARK], [0.28, 0.78, 6, 0.6, 14.0, 34.0, DARK], [0.18, 0.9, 1, 0.0, -20.0, -8.0, band], [0.19, 0.24, 1, 0.0, -24.0, 40.0, GREY]])
	_front_glass(pen, rows, nose, u, l, rad, hc, 0.05, 0.12)
	for k: Array in [[front, 0.055, 0.95, 0.5], [back, 0.07, 0.8, 1.15]]:  # what each rotor stands on: a low hump, a tall one at the back
		var c: Vector2 = k[0]
		pen.small_box(Ink._ob(c, u, l * float(k[1]), rad * 0.34), hc + rad * 0.82, hc + rad * (1.0 + float(k[3])), Ink.PLAIN, tint, tint, 1.8)
		pen.drum(c, l * 0.018, hc + rad * (1.0 + float(k[3])), hc + rad * (1.25 + float(k[3])), GREY, GREY, -pen.away, 1.2)


## Where the twin's rotors turn: [place, how high].
static func twin_tops(at: Vector2, ang: float, l: float) -> Array:
	var u := Vector2.from_angle(ang)
	var rad := l * 0.095
	var hc := l * 0.04 + rad
	return [[at + u * l * 0.33, hc + rad * 1.75], [at - u * l * 0.4, hc + rad * 2.4]]


## The blades of a helicopter, about the middle: they are turned by whoever made them.
static func rotor(pen, h: float, r: float, many: int, tint: Color) -> void:
	for k in many:
		var a := Vector2.from_angle(k * TAU / many)
		var b := a.orthogonal() * r * 0.04
		sheet(pen, PackedVector2Array([a * 4.0 + b, a * r + b, a * r - b, a * 4.0 - b]), [h, h + 1.0, h + 1.0, h], tint, 1.0, 0.0)
