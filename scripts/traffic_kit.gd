extends RefCounted
## The cars of everyday life, by ink.gd: each kind from its own side view (17 px is a metre, as for the player's cars). Nothing in
## them depends on which way they point, so the same drawing can stand in a bay or drive about (mall_map.gd).

const Ink = preload("res://scripts/ink.gd")
const GLASS := Color(0.34, 0.45, 0.55)
const DARK := Color(0.2, 0.2, 0.25)
const CHROME := Color(0.82, 0.84, 0.86)
const WHITE := Color(0.975, 0.97, 0.95)
const PAINTS := [Color(0.95, 0.95, 0.93), Color(0.95, 0.95, 0.93), Color(0.72, 0.75, 0.78), Color(0.72, 0.75, 0.78), Color(0.46, 0.48, 0.53), Color(0.27, 0.28, 0.33), Color(0.82, 0.22, 0.2), Color(0.62, 0.15, 0.18),
	Color(0.24, 0.4, 0.7), Color(0.16, 0.24, 0.42), Color(0.5, 0.7, 0.85), Color(0.3, 0.5, 0.4), Color(0.82, 0.74, 0.58), Color(0.93, 0.56, 0.22), Color(0.95, 0.76, 0.26), Color(0.55, 0.42, 0.34)]
## Each kind: half its width, half its roof's, how high its shoulders are, and its outline from nose to tail: how far ahead of
## the middle, how high, and what the stretch up to there is made of (p paint, g glass, d dark).
const KINDS := {
	"hatch": {"w": 15.0, "roof": 11.5, "sh": 15.5, "axle": [21.0, -21.0], "line": [[33, 6, ""], [32.5, 12, "p"], [28, 14.5, "p"], [14, 16, "p"], [3, 25.5, "g"], [-20, 25, "p"], [-31, 17, "g"], [-33, 15, "p"], [-33, 6, "p"]]},
	"sedan": {"w": 15.5, "roof": 11.5, "sh": 15.0, "axle": [25.0, -24.0], "line": [[40, 6, ""], [39.5, 12, "p"], [34, 14, "p"], [15, 15.5, "p"], [3, 24.5, "g"], [-14, 24.5, "p"], [-27, 16, "g"], [-38, 15.5, "p"], [-40, 13, "p"], [-40, 6, "p"]]},
	"suv": {"w": 17.0, "roof": 14.0, "sh": 19.0, "axle": [25.0, -24.0], "line": [[40, 8, ""], [39.5, 15, "p"], [35, 18, "p"], [17, 19.5, "p"], [8, 30, "g"], [-28, 30, "p"], [-38, 21, "g"], [-40, 19, "p"], [-40, 8, "p"]]},
	"estate": {"w": 15.5, "roof": 12.5, "sh": 15.0, "axle": [26.0, -24.0], "line": [[41, 6, ""], [40.5, 12, "p"], [35, 14, "p"], [16, 15.5, "p"], [4, 25, "g"], [-29, 25, "p"], [-39, 16.5, "g"], [-41, 15, "p"], [-41, 6, "p"]]},
	"sport": {"w": 16.5, "roof": 11.0, "sh": 13.5, "axle": [24.0, -23.0], "line": [[38, 5, ""], [37.5, 9.5, "p"], [30, 12, "p"], [10, 14, "p"], [-3, 20.5, "g"], [-13, 20.5, "p"], [-30, 15, "g"], [-38, 14.5, "p"], [-38, 6, "p"]]},
	"classic": {"w": 14.5, "roof": 11.0, "sh": 16.0, "axle": [23.0, -22.0], "line": [[38, 7, ""], [38, 13, "p"], [33, 15.5, "p"], [13, 16.5, "p"], [8, 26, "g"], [-10, 26, "p"], [-18, 17, "g"], [-34, 15.5, "p"], [-38, 12, "p"], [-38, 7, "p"]]},
	"pickup": {"w": 16.5, "roof": 13.5, "sh": 18.5, "axle": [27.0, -26.0], "line": [[44, 8, ""], [43.5, 15, "p"], [38, 17.5, "p"], [20, 19, "p"], [11, 29, "g"], [-5, 29, "p"], [-10, 18.5, "g"], [-44, 18.5, "p"], [-44, 8, "p"]]},
	"minivan": {"w": 16.5, "roof": 14.0, "sh": 19.0, "axle": [26.0, -25.0], "line": [[41, 7, ""], [40, 14, "p"], [33, 18, "p"], [24, 20, "p"], [10, 31, "g"], [-34, 31, "p"], [-40, 20, "g"], [-41, 17, "p"], [-41, 7, "p"]]},
	"van": {"w": 18.0, "roof": 16.5, "sh": 22.0, "axle": [30.0, -28.0], "blind": 12.0, "line": [[47, 8, ""], [46, 17, "p"], [40, 21, "p"], [32, 23, "p"], [23, 38, "g"], [-46, 38, "p"], [-47, 34, "p"], [-47, 8, "p"]]},
	"camper": {"w": 19.0, "roof": 18.0, "sh": 22.0, "axle": [32.0, -26.0], "blind": 18.0, "line": [[50, 8, ""], [49, 17, "p"], [43, 21, "p"], [36, 23, "p"], [30, 31, "g"], [31, 42, "p"], [-49, 42, "p"], [-50, 38, "p"], [-50, 8, "p"]]},
	"auto": {"w": 11.0, "roof": 9.5, "sh": 14.0, "axle": [15.0, -14.0], "line": [[23, 7, ""], [22, 15, "p"], [16, 27, "g"], [-15, 28, "p"], [-23, 17, "d"], [-23, 7, "p"]]},
	"bus": {"w": 21.0, "roof": 19.5, "sh": 26.0, "axle": [56.0, -50.0], "line": [[92, 8, ""], [91.5, 25, "p"], [88, 49, "g"], [-90, 49, "p"], [-92, 44, "p"], [-92, 8, "p"]]},
	"cab": {"w": 19.0, "roof": 17.0, "sh": 24.0, "axle": [54.0, -36.0], "line": [[68, 9, ""], [67, 23, "p"], [62, 44, "g"], [46, 46, "p"], [44, 12, "p"]]},
}
const LONG := {"hatch": 33.0, "sedan": 40.0, "suv": 40.0, "estate": 41.0, "sport": 38.0, "classic": 38.0, "pickup": 44.0, "minivan": 41.0, "van": 47.0, "camper": 50.0, "taxi": 40.0, "auto": 23.0, "scooter": 15.0, "motorbike": 18.0, "bus": 92.0, "lorry": 68.0, "tanker": 68.0, "forklift": 17.0, "tug": 18.0, "cart": 17.0, "stairs": 34.0, "firetruck": 62.0, "follow": 40.0}
const WIDE := {"hatch": 15.0, "sedan": 15.5, "suv": 17.0, "estate": 15.5, "sport": 16.5, "classic": 14.5, "pickup": 16.5, "minivan": 16.5, "van": 18.0, "camper": 19.0, "taxi": 15.5, "auto": 11.0, "scooter": 6.0, "motorbike": 7.0, "bus": 21.0, "lorry": 20.0, "tanker": 20.0, "forklift": 9.0, "tug": 9.0, "cart": 9.0, "stairs": 14.0, "firetruck": 19.0, "follow": 15.5}
const TALL := {"hatch": 25.0, "sedan": 24.0, "suv": 30.0, "estate": 25.0, "sport": 20.0, "classic": 26.0, "pickup": 29.0, "minivan": 31.0, "van": 38.0, "camper": 42.0, "taxi": 28.0, "auto": 28.0, "scooter": 18.0, "motorbike": 19.0, "bus": 49.0, "lorry": 58.0, "tanker": 48.0, "forklift": 30.0, "tug": 22.0, "cart": 18.0, "stairs": 64.0, "firetruck": 50.0, "follow": 26.0}


## One taken at random for a bay: [kind, paint, what is special about it].
static func any(r: RandomNumberGenerator) -> Array:
	var bag := ["hatch", "hatch", "hatch", "sedan", "sedan", "sedan", "suv", "suv", "suv", "estate", "estate", "sport", "classic", "pickup", "minivan", "minivan", "van", "camper"]
	var kind: String = bag[r.randi() % bag.size()]
	var tint: Color = PAINTS[r.randi() % PAINTS.size()]
	var o := {}
	match kind:
		"classic":
			tint = [Color(0.6, 0.78, 0.74), Color(0.88, 0.5, 0.42), Color(0.86, 0.8, 0.6), Color(0.4, 0.55, 0.72)][r.randi() % 4]
			o["two"] = WHITE
		"sport":
			tint = [Color(0.86, 0.2, 0.18), Color(0.96, 0.76, 0.2), Color(0.2, 0.42, 0.78), Color(0.27, 0.28, 0.33), Color(0.5, 0.72, 0.35)][r.randi() % 5]
			o["wing"] = r.randf() < 0.5
		"van":
			tint = [WHITE, WHITE, Color(0.96, 0.76, 0.26), Color(0.55, 0.42, 0.34)][r.randi() % 4]
		"camper":
			tint = Color(0.95, 0.92, 0.84)
	var luck := r.randf()
	if kind in ["hatch", "suv", "estate", "minivan"] and luck < 0.22:
		o["rack"] = r.randi_range(1, 3)  # (bags, a surfboard, a ladder)
	elif kind in ["hatch", "sedan", "sport"] and luck < 0.14:
		o["stripe"] = WHITE if tint.get_luminance() < 0.6 else DARK
	elif kind in ["hatch", "estate", "suv"] and luck < 0.34:
		o["boot"] = true
	elif kind == "hatch" and luck < 0.42:
		o["learner"] = true
	elif kind in ["sedan", "sport", "classic"] and luck > 0.94:
		o["cover"] = true
	if luck > 0.5 and luck < 0.62:
		tint = tint.lerp(Color(0.68, 0.6, 0.48), 0.35)  # (a dusty one)
	return [kind, tint, o]


static func foot(kind: String, at: Vector2, ang: float, grow := 0.0) -> PackedVector2Array:
	return Ink._ob(at, Vector2.from_angle(ang), float(LONG[kind]) + grow, float(WIDE[kind]) + grow)


static func draw(pen, kind: String, at: Vector2, ang: float, tint: Color, o := {}) -> void:
	match kind:
		"taxi":
			_body(pen, "sedan", at, ang, Color(0.97, 0.76, 0.16), {"check": true})
			_crate(pen, at, ang, -4.0, 0.0, 3.0, 7.0, 24.5, 29.0, WHITE)
		"tug":  # it pulls the luggage
			for e: float in [-1.0, 1.0]:
				for x: float in [10.0, -10.0]:
					_wheel(pen, at + Vector2.from_angle(ang) * x + Vector2.from_angle(ang).orthogonal() * e * 8.2, Vector2.from_angle(ang), Vector2.from_angle(ang).orthogonal() * e, 4.0)
			_crate(pen, at, ang, 4.0, 0.0, 13.0, 8.0, 4.0, 13.0, tint)
			_crate(pen, at, ang, -9.0, 0.0, 5.0, 8.0, 4.0, 22.0, tint)
		"cart":
			for e: float in [-1.0, 1.0]:
				for x: float in [9.0, -9.0]:
					_wheel(pen, at + Vector2.from_angle(ang) * x + Vector2.from_angle(ang).orthogonal() * e * 8.2, Vector2.from_angle(ang), Vector2.from_angle(ang).orthogonal() * e, 3.4)
			_crate(pen, at, ang, 0.0, 0.0, 15.0, 8.5, 5.0, 8.0, Color(0.8, 0.82, 0.86))
			for j in 6:
				var paint: Color = [Color(0.2, 0.32, 0.7), WHITE, Color(0.85, 0.2, 0.2), Color(0.42, 0.58, 0.9), Color(0.96, 0.76, 0.26), WHITE][(j + int(tint.r * 9.0)) % 6]
				_crate(pen, at, ang, -11.0 + j * 4.4, -3.8 + (j % 2) * 7.4, 2.5, 3.5, 8.0, 14.0 + (j * 3) % 5, paint, 0.8)
		"stairs":  # steps on a lorry, for planes without a bridge
			var su := Vector2.from_angle(ang)
			for e: float in [-1.0, 1.0]:
				for x: float in [20.0, -22.0]:
					_wheel(pen, at + su * x + su.orthogonal() * e * 13.4, su, su.orthogonal() * e, 6.0)
			_crate(pen, at, ang, 0.0, 0.0, 34.0, 13.0, 8.0, 15.0, WHITE, 1.3)
			_crate(pen, at, ang, 26.0, -6.0, 7.0, 6.0, 15.0, 30.0, tint, 1.2)
			for k in 9:
				_crate(pen, at, ang, -28.0 + k * 7.0, 3.0, 3.6, 9.0, 16.0 + k * 4.6, 20.0 + k * 4.6, Color(0.8, 0.82, 0.86), 0.8)
		"firetruck":  # an airport's own: big, with a water gun on its roof
			var fu := Vector2.from_angle(ang)
			for e: float in [-1.0, 1.0]:
				for x: float in [40.0, 2.0, -38.0]:
					_wheel(pen, at + fu * x + fu.orthogonal() * e * 18.4, fu, fu.orthogonal() * e, 9.5)
			_crate(pen, at, ang, -12.0, 0.0, 48.0, 18.0, 12.0, 40.0, Color(0.86, 0.2, 0.18), 1.8)
			_crate(pen, at, ang, 48.0, 0.0, 13.0, 18.0, 12.0, 34.0, Color(0.86, 0.2, 0.18), 1.8)
			_crate(pen, at, ang, 50.0, 0.0, 11.4, 16.0, 26.0, 42.0, Color(0.5, 0.62, 0.85), 1.2)
			for e: float in [-1.0, 1.0]:
				var fside := fu.orthogonal() * e
				_flat(pen, [at + fu * 34.0 + fside * 18.3, at - fu * 58.0 + fside * 18.3], 22.0, 27.0, WHITE, fside.angle())
			_crate(pen, at, ang, 30.0, 0.0, 12.0, 2.4, 44.0, 49.0, WHITE, 1.2)
			_crate(pen, at, ang, -30.0, 0.0, 14.0, 10.0, 40.0, 44.0, WHITE, 1.2)
		"follow":  # the car that shows planes the way
			_body(pen, "estate", at, ang, Color(0.97, 0.78, 0.16), {"check": true})
			_crate(pen, at, ang, -12.0, 0.0, 3.0, 11.0, 25.0, 33.0, DARK)
		"forklift":
			var u := Vector2.from_angle(ang)
			var v := u.orthogonal()
			for e: float in [-1.0, 1.0]:
				for x: float in [9.0, -9.0]:
					_wheel(pen, at + u * x + v * e * 8.6, u, v * e, 4.6)
			_crate(pen, at, ang, -4.0, 0.0, 12.0, 8.5, 4.0, 15.0, tint, 1.3)
			_crate(pen, at, ang, 21.0, 0.0, 8.0, 8.0, 5.0, 19.0, Color(0.82, 0.64, 0.45), 1.0)
			for e: float in [-6.5, 6.5]:  # the mast, the cage over the driver
				pen.line(at + u * 10.5 + v * e, at + u * 10.5 + v * e + u * 0.6, 4.0, 33.0, 1.3, DARK, 0.0)
				pen.line(at + u * 6.0 + v * e, at - u * 13.0 + v * e, 29.0, 29.0, 1.3, DARK, 0.0)
			_lid(pen, at, u, 5.0, -13.0, 6.5, 29.4, Color(0.4, 0.42, 0.47))
		"scooter", "motorbike":
			_bike(pen, kind, at, ang, tint)
		"lorry", "tanker":
			var parts: Array = [func() -> void: _body(pen, "cab", at, ang, tint, {}), func() -> void: (_load if kind == "lorry" else _tank).call(pen, at, ang, tint)]
			if Vector2.from_angle(ang).dot(Ink.away) < 0.0:
				parts.reverse()
			for p: Callable in parts:
				p.call()
		_:
			_body(pen, kind, at, ang, tint, o)


## A tank on wheels behind it: silver, with bands and lids.
static func _tank(pen, at: Vector2, ang: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var silver := Color(0.84, 0.87, 0.9)
	var rows := [[19.0, 14.0], [19.0, 30.0], [14.0, 41.0], [6.0, 46.0]]  # its round side, in three
	# its two round ends (without them it was open at the back): the far one before the sides, the near one after
	var ends := [[38.0, u], [-66.0, -u]]
	if u.dot(Ink.away) > 0.0:
		ends.reverse()
	_tank_end(pen, at, u, v, rows, ends[0], silver)
	for e: float in [-1.0, 1.0]:
		for x: float in [-30.0, -46.0]:
			_wheel(pen, at + u * x + v * e * 18.5, u, v * e, 7.5)
		for k in 3:
			var a := at + u * 38.0 + v * e * float(rows[k][0])
			var b := at - u * 66.0 + v * e * float(rows[k][0])
			var a1 := at + u * 38.0 + v * e * float(rows[k + 1][0])
			var b1 := at - u * 66.0 + v * e * float(rows[k + 1][0])
			var d := Ink.dark(v * e) * (0.4 - k * 0.12)
			pen.quad([a, b, b1, a1], [rows[k][1], rows[k][1], rows[k + 1][1], rows[k + 1][1]], _t(a, b, 12.0), Ink.PLAIN, silver if k != 1 else tint, [d, d, d, d])
			pen.line(a, b, rows[k][1], rows[k][1], 0.9, Ink.INK, 0.0)
	_tank_end(pen, at, u, v, rows, ends[1], silver)
	_lid(pen, at, u, 38.0, -66.0, 6.0, 46.0, silver)
	for x: float in [24.0, -14.0, -50.0]:
		_crate(pen, at, ang, x, 0.0, 4.0, 4.0, 46.0, 50.0, tint, 0.9)
		for e: float in [-1.0, 1.0]:
			for k in 3:
				pen.line(at + u * (x - 12.0) + v * e * float(rows[k][0]), at + u * (x - 12.0) + v * e * float(rows[k + 1][0]), rows[k][1], rows[k + 1][1], 1.1, Ink.INK, 0.0)


## One flat end of the tank, at end[0] along it, facing end[1].
static func _tank_end(pen, at: Vector2, u: Vector2, v: Vector2, rows: Array, end: Array, silver: Color) -> void:
	var c: Vector2 = at + u * float(end[0])
	var d := 0.12 + Ink.dark(end[1]) * 0.4
	for k in 3:
		var a := c - v * float(rows[k][0])
		var b := c + v * float(rows[k][0])
		var b1 := c + v * float(rows[k + 1][0])
		var a1 := c - v * float(rows[k + 1][0])
		pen.quad([a, b, b1, a1], [rows[k][1], rows[k][1], rows[k + 1][1], rows[k + 1][1]], _t(a, b, float(rows[k + 1][1]) - float(rows[k][1])), Ink.PLAIN, silver, [d, d, d, d], (end[1] as Vector2).angle())
	for k in 3:
		for e: float in [-1.0, 1.0]:
			pen.line(c + v * e * float(rows[k][0]), c + v * e * float(rows[k + 1][0]), rows[k][1], rows[k + 1][1], 1.1, Ink.INK, 0.0)


## The lorry's box behind its cab.
static func _load(pen, at: Vector2, ang: float, tint: Color) -> void:
	_crate(pen, at, ang, -14.0, 0.0, 54.0, 20.0, 12.0, 58.0, WHITE, 1.8)
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	for e: float in [-1.0, 1.0]:  # a broad stripe down each side
		_flat(pen, [at + u * 38.0 + v * 20.2 * e, at - u * 66.0 + v * 20.2 * e], 26.0, 36.0, tint, (v * e).angle())
		for x: float in [-30.0, -46.0]:
			_wheel(pen, at + u * x + v * e * 19.5, u, v * e, 7.5)


## An upright box: its middle at x, y from the car's own, half as long and wide as hx, hy.
static func _crate(pen, at: Vector2, ang: float, x: float, y: float, hx: float, hy: float, h0: float, h1: float, tint: Color, w := 1.0) -> void:
	var u := Vector2.from_angle(ang)
	var q := Ink._ob(at + u * x + u.orthogonal() * y, u, hx, hy)
	var mid := (q[0] + q[2]) * 0.5
	for k in 4:
		var a := q[k]
		var b := q[(k + 1) % 4]
		var out := (b - a).orthogonal().normalized()
		if out.dot(a - mid) < 0.0:
			out = -out
		var d := 0.12 + Ink.dark(out) * 0.4
		pen.quad([a, b, b, a], [h0, h0, h1, h1], _t(a, b, h1 - h0), Ink.PLAIN, tint, [d + 0.1, d + 0.1, d, d], out.angle())
		pen.stroke(a, a, h0, h1, (b - a).normalized() * w * 0.6, 0.0, out.angle(), Ink.INK, 0.0)
	pen.quad([q[0], q[1], q[2], q[3]], [h1, h1, h1, h1], [q[0] / 200.0, q[1] / 200.0, q[2] / 200.0, q[3] / 200.0], Ink.ROOF, tint, [0.0, 0.0, 0.0, 0.0])
	for k in 4:
		pen.line(q[k], q[(k + 1) % 4], h1, h1, w, Ink.INK, 1.0)


static func _t(a: Vector2, b: Vector2, h: float) -> Array:
	var l := a.distance_to(b) / 200.0
	var o := Vector2(a.x, a.y) / 200.0
	return [o, o + Vector2(l, 0), o + Vector2(l, -h / 200.0), o + Vector2(0, -h / 200.0)]


## A patch of solid paint on an upright face, from one point of the ground to the other.
static func _flat(pen, ends: Array, h0: float, h1: float, col: Color, side: float) -> void:
	var was: bool = pen.bold
	pen.bold = true
	pen.quad([ends[0], ends[1], ends[1], ends[0]], [h0, h0, h1, h1], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.02), Vector2(0, 0.02)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0], side)
	pen.bold = was


static func _wheel(pen, at: Vector2, u: Vector2, out: Vector2, rad: float) -> void:
	var side := out.angle()
	for part: Array in [[rad, DARK, 0.5], [rad * 0.5, CHROME, 0.8]]:
		var was: bool = pen.bold
		pen.bold = true
		for k in 8:
			var a := Vector2.from_angle(k * TAU / 8.0) * float(part[0])
			var b := Vector2.from_angle((k + 1) * TAU / 8.0) * float(part[0])
			for q: Vector2 in [Vector2.ZERO, a, b]:
				pen._corner(at + out * float(part[2]) + u * q.x, rad + q.y, Vector2(0.1, 0.1), Ink.PLAIN, part[1], 3.0, side)
		pen.bold = was


static func _body(pen, kind: String, at: Vector2, ang: float, tint: Color, o: Dictionary) -> void:
	var c: Dictionary = KINDS[kind]
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var line: Array = c["line"]
	var w: float = c["w"]
	var roof_w: float = c["roof"]
	var sh: float = c["sh"]
	var n := line.size()
	var top := 0.0
	for p: Array in line:
		top = maxf(top, float(p[1]))
	var sill: float = line[0][1]
	var cover: bool = o.has("cover")
	if cover:
		tint = Color(0.72, 0.74, 0.76)
	var roof_tint: Color = o.get("two", tint if kind != "auto" else Color(0.98, 0.8, 0.2))
	var wide := func(h: float) -> float: return lerpf(w, roof_w, clampf((h - sh) / maxf(1.0, top - sh), 0.0, 1.0))
	# the sides up to the shoulders, then the windows over them
	for e: float in [-1.0, 1.0]:
		var out := v * e
		var side := out.angle()
		var d := 0.1 + Ink.dark(out) * 0.42
		for k in n - 1:
			var x0: float = line[k][0]
			var x1: float = line[k + 1][0]
			if absf(x1 - x0) < 1.2:
				continue
			var a := at + u * x0 + out * w
			var b := at + u * x1 + out * w
			var ha := minf(line[k][1], sh)
			var hb := minf(line[k + 1][1], sh)
			pen.quad([a, b, b, a], [sill, sill, hb, ha], _t(a, b, sh), Ink.PLAIN, tint, [d + 0.14, d + 0.14, d, d], side)
			if maxf(line[k][1], line[k + 1][1]) > sh + 1.5:
				var h0 := maxf(sh, line[k][1])
				var h1 := maxf(sh, line[k + 1][1])
				var p0: Vector2 = at + u * x0 + out * wide.call(h0)
				var p1: Vector2 = at + u * x1 + out * wide.call(h1)
				pen.quad([a, b, p1, p0], [sh, sh, h1, h0], _t(a, b, 10.0), Ink.PLAIN, tint, [d, d, d, d])  # (leaning in: never told by its side, a corner each way would tear it)
		if not cover:
			_windows(pen, c, at, u, out, top, wide)
			for x: float in c["axle"]:
				if kind != "auto" or x < 0.0:
					_wheel(pen, at + u * x + out * w, u, out, 6.6 if kind in ["bus", "cab", "van", "camper", "suv", "pickup"] else 5.6)
			if kind == "bus":
				_wheel(pen, at + u * -36.0 + out * w, u, out, 6.6)
				_flat(pen, [at + u * 90.0 + out * (w + 0.3), at - u * 90.0 + out * (w + 0.3)], 16.0, 21.0, WHITE, side)
			if kind in ["hatch", "sedan", "suv", "estate", "classic", "minivan", "sport"]:  # its doors
				for x: float in ([2.0, -13.0] if kind != "sport" else [-8.0]):
					pen.stroke(at + u * x + out * (w + 0.2), at + u * x + out * (w + 0.2), sill + 1.0, sh, u * 0.5, 0.0, side, Ink.INK, 0.0)
					_flat(pen, [at + u * (x + 3.0) + out * (w + 0.4), at + u * (x + 6.0) + out * (w + 0.4)], sh - 3.0, sh - 2.0, DARK, side)
			if kind == "van":
				_flat(pen, [at - u * 2.0 + out * (w + 0.3), at - u * 34.0 + out * (w + 0.3)], 15.0, 22.0, Color(0.86, 0.3, 0.26) if tint.get_luminance() > 0.8 else WHITE, side)
			if kind == "camper":
				for s: Array in [[13.0, 16.0, Color(0.9, 0.52, 0.26)], [17.0, 19.0, Color(0.55, 0.42, 0.34)]]:
					_flat(pen, [at + u * 34.0 + out * (w + 0.3), at - u * 49.0 + out * (w + 0.3)], s[0], s[1], s[2], side)
			if o.has("check"):
				for k in 9:
					_flat(pen, [at + u * (22.0 - k * 5.0) + out * (w + 0.4), at + u * (19.5 - k * 5.0) + out * (w + 0.4)], 10.0 if k % 2 == 0 else 12.0, 12.0 if k % 2 == 0 else 14.0, DARK, side)
	# its ends and everything that lies on top, front to back, the roof last
	var order: Array = range(n - 1)
	order.sort_custom(func(a: int, b: int) -> bool: return float(line[a][1]) + float(line[a + 1][1]) < float(line[b][1]) + float(line[b + 1][1]))
	for k: int in order:
		var x0: float = line[k][0]
		var x1: float = line[k + 1][0]
		var h0: float = line[k][1]
		var h1: float = line[k + 1][1]
		var w0: float = wide.call(h0)
		var w1: float = wide.call(h1)
		var stuff: String = line[k + 1][2]
		var a := at + u * x0
		var b := at + u * x1
		var side := Ink.NO_SIDE
		var d := 0.02
		if absf(x1 - x0) < 2.5:
			var out := u if k < n / 2 else -u
			side = out.angle()
			b = a  # (upright)
			d = 0.12 + Ink.dark(out) * 0.4
		var col := DARK if stuff == "d" else (roof_tint if h0 > sh + 4.0 and h1 > sh + 4.0 else tint)
		var ps := [a - v * w0, a + v * w0, b + v * w1, b - v * w1]
		pen.quad(ps, [h0, h0, h1, h1], [ps[0] / 200.0, ps[1] / 200.0, ps[2] / 200.0, ps[3] / 200.0], Ink.ROOF, col, [d, d, d, d], side)
		if stuff == "g" and not cover:
			var f := [0.86, 0.1, 0.9]
			var a2 := a.lerp(b, f[1])
			var b2 := a.lerp(b, f[2])
			var g0 := lerpf(w0, w1, f[1]) * 0.86
			var g1 := lerpf(w0, w1, f[2]) * 0.86
			pen.bold = true
			pen.quad([a2 - v * g0, a2 + v * g0, b2 + v * g1, b2 - v * g1], [lerpf(h0, h1, f[1]) + 0.2, lerpf(h0, h1, f[1]) + 0.2, lerpf(h0, h1, f[2]) + 0.2, lerpf(h0, h1, f[2]) + 0.2],
				[Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0, 0.05)], Ink.PLAIN, GLASS, [3.0, 3.0, 3.0, 3.0], side)
			pen.bold = false
			pen.line(a2.lerp(b2, 0.2) - v * g0 * 0.5, a2.lerp(b2, 0.75) - v * g1 * 0.2, lerpf(h0, h1, 0.3), lerpf(h0, h1, 0.7), 1.1, Color(1, 1, 1, 0.7), 0.0)  # (the sky in it)
		if absf(x1 - x0) >= 2.5:
			for e: float in [-1.0, 1.0]:
				pen.line(a + v * w0 * e, b + v * w1 * e, h0, h1, 1.0, Ink.INK, 1.0)
		pen.line(b - v * w1, b + v * w1, h1, h1, 0.9, Ink.INK, 0.5)
	if cover:  # a cloth over all of it, tied round
		for x: float in [18.0, -20.0]:
			pen.line(at + u * x - v * w, at + u * (x + 2.0) + v * w, sh + 2.0, sh + 2.0, 0.7, Ink.INK, 0.0)
		return
	_bits(pen, kind, at, ang, tint, o, c, top)


## The side windows: the whole glass with its posts, or in a van only the driver's.
static func _windows(pen, c: Dictionary, at: Vector2, u: Vector2, out: Vector2, top: float, wide: Callable) -> void:
	var line: Array = c["line"]
	var sh: float = c["sh"]
	var roof: Array = []
	for p: Array in line:
		if float(p[1]) > top - 2.0:
			roof.append(float(p[0]))
	var first: float = roof[0]
	var last: float = roof[-1]
	var foot0 := first
	var foot1 := last
	for k in line.size():
		if float(line[k][0]) > first and float(line[k][1]) >= sh - 0.6 and absf(float(line[k][1]) - sh) < 3.0:
			foot0 = float(line[k][0])
		if float(line[k][0]) < last and float(line[k][1]) >= sh - 0.6 and foot1 == last:
			foot1 = float(line[k][0])
	if c.has("blind"):
		last = first - float(c["blind"])
		foot1 = last
	elif foot1 == last:
		foot1 = last + 1.5
	var h0 := sh + 1.2
	var h1 := top - 1.8
	var w0: float = wide.call(h0)
	var w1: float = wide.call(h1)
	pen.bold = true
	pen.quad([at + u * (foot0 - 3.0) + out * (w0 + 0.2), at + u * (foot1 + 2.0) + out * (w0 + 0.2), at + u * (last + 0.8) + out * (w1 + 0.2), at + u * (first - 0.8) + out * (w1 + 0.2)], [h0, h0, h1, h1],
		[Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0, 0.05)], Ink.PLAIN, GLASS, [3.0, 3.0, 3.0, 3.0])
	pen.bold = false
	if c.has("blind"):
		return
	var m := 2 if first - last < 60.0 else 9
	for k in range(1, m + 1):  # the posts between them
		var x := lerpf(first, last, k / float(m + 1))
		pen.stroke(at + u * x + out * (w0 + 0.3), at + u * x + out * (w1 + 0.3), h0, h1, u * 0.8, 0.0, Ink.NO_SIDE, Ink.INK, 0.0)


## Lamps, plates, mirrors, and what makes it somebody's.
static func _bits(pen, kind: String, at: Vector2, ang: float, tint: Color, o: Dictionary, c: Dictionary, top: float) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var line: Array = c["line"]
	var w: float = c["w"]
	var sh: float = c["sh"]
	var nose: float = line[0][0]
	var tail: float = line[-1][0]
	var nh := minf(float(line[1][1]), 18.0)
	var th := minf(sh, float(line[-2][1])) if kind != "bus" else 18.0
	for e: float in [-1.0, 1.0]:
		pen.line(at + u * (nose - 1.5) + v * e * w * 0.5, at + u * (nose - 2.5) + v * e * w * 0.88, nh - 0.5, nh - 0.5, 1.7, Color(1.0, 0.95, 0.72), 0.0)
		_flat(pen, [at + u * (nose + 0.3) + v * e * w * 0.48, at + u * (nose + 0.3) + v * e * w * 0.9], nh - 4.0, nh - 1.0, Color(1.0, 0.95, 0.72), ang)
		if kind != "cab":
			pen.line(at + u * (tail + 0.8) + v * e * w * 0.5, at + u * (tail + 0.8) + v * e * w * 0.92, th + 0.3, th + 0.3, 1.3, Color(0.8, 0.14, 0.14), 0.0)
			_flat(pen, [at + u * (tail - 0.3) + v * e * w * 0.5, at + u * (tail - 0.3) + v * e * w * 0.92], th - 4.0, th - 0.8, Color(0.8, 0.14, 0.14), wrapf(ang + PI, -PI, PI))
		if kind != "auto":
			var m := at + u * (nose * 0.36 if kind not in ["bus", "cab"] else nose - 6.0) + v * e * (w + 2.0)
			pen.line(m - v * 2.0, m + v * 2.0, sh + 1.0, sh + 1.0, 1.7, DARK if kind != "classic" else CHROME, 0.0)
	_flat(pen, [at + u * (nose + 0.3) - v * 4.5, at + u * (nose + 0.3) + v * 4.5], nh - 7.0, nh - 4.2, WHITE, ang)
	if kind != "cab":
		_flat(pen, [at + u * (tail - 0.3) - v * 4.5, at + u * (tail - 0.3) + v * 4.5], th - 7.0, th - 4.0, Color(0.97, 0.85, 0.4), wrapf(ang + PI, -PI, PI))
	if kind == "classic":
		for x: float in [nose + 1.0, tail - 1.0]:
			pen.line(at + u * x - v * w * 0.9, at + u * x + v * w * 0.9, 8.0, 8.0, 1.8, CHROME, 0.0)
	if kind in ["hatch", "sedan", "suv", "estate", "sport", "classic", "pickup", "minivan"]:  # the fold down its bonnet
		for e: float in [-1.0, 1.0]:
			pen.line(at + u * (nose - 7.0) + v * e * w * 0.45, at + u * (float(line[3][0]) + 1.0) + v * e * w * 0.6, nh + 2.0, float(line[3][1]) + 0.2, 0.5, Color(Ink.INK, 0.5), 0.0)
	if kind == "suv" or kind == "estate":  # rails along its roof
		for e: float in [-1.0, 1.0]:
			pen.line(at + u * 4.0 + v * e * float(c["roof"]) * 0.8, at - u * 25.0 + v * e * float(c["roof"]) * 0.8, top + 1.5, top + 1.5, 0.9, DARK, 0.0)
	if kind == "suv":  # its spare wheel
		_wheel(pen, at + u * (tail - 1.5), v, -u, 7.0)
	if kind == "pickup":
		pen.bold = true
		pen.quad([at - u * 13.0 - v * 13.5, at - u * 13.0 + v * 13.5, at - u * 41.5 + v * 13.5, at - u * 41.5 - v * 13.5], [18.8, 18.8, 18.8, 18.8], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.1), Vector2(0, 0.1)], Ink.PLAIN, Color(0.36, 0.36, 0.4), [3.0, 3.0, 3.0, 3.0])
		pen.bold = false
		if pen.r.randf() < 0.6:
			_crate(pen, at, ang, -20.0, 3.0, 5.0, 6.0, 18.0, 24.0, Color(0.84, 0.64, 0.44))
			_crate(pen, at, ang, -33.0, -3.0, 6.0, 5.0, 18.0, 22.0, Color(0.5, 0.7, 0.5))
	if kind in ["minivan", "hatch", "suv", "sedan"] and not o.has("rack") and pen.r.randf() < 0.25:  # a glass roof
		_lid(pen, at, u, -3.0, -15.0, float(c["roof"]) * 0.6, top + 0.3, GLASS)
	if kind == "camper":
		_lid(pen, at, u, 12.0, 0.0, 8.0, top + 0.5, Color(0.6, 0.76, 0.86))
		_lid(pen, at, u, -20.0, -32.0, 8.0, top + 0.5, Color(0.6, 0.76, 0.86))
		pen.line(at + u * 24.0 + v * 17.0, at - u * 40.0 + v * 17.0, top + 1.0, top + 1.0, 2.6, Color(0.9, 0.52, 0.26))
		for e: float in [-1.0, 1.0]:
			_flat(pen, [at - u * 4.0 + v * e * 19.3, at - u * 22.0 + v * e * 19.3], 25.0, 34.0, GLASS, (v * e).angle())
	if kind == "bus":
		for x: float in [50.0, -10.0, -60.0]:
			_lid(pen, at, u, x, x - 16.0, 11.0, top + 0.4, Color(0.8, 0.83, 0.86))
		_flat(pen, [at + u * 91.0 - v * 13.0, at + u * 91.0 + v * 13.0], 42.0, 47.0, DARK, ang)
	if kind == "van":
		for e: float in [-1.0, 1.0]:
			pen.stroke(at + u * (tail - 0.4), at + u * (tail - 0.4), 9.0, 35.0, v * 0.5, 0.0, wrapf(ang + PI, -PI, PI), Ink.INK, 0.0)
	if kind == "auto":
		_flat(pen, [at + u * 10.0 + v * 11.3, at - u * 8.0 + v * 11.3], 13.5, 25.0, Color(0.16, 0.18, 0.22), v.angle())
		_flat(pen, [at + u * 10.0 - v * 11.3, at - u * 8.0 - v * 11.3], 13.5, 25.0, Color(0.16, 0.18, 0.22), (-v).angle())
		for x: float in [14.0, -13.0]:
			pen.line(at + u * x - v * 9.0, at + u * x + v * 9.0, 28.2, 28.2, 1.8, DARK, 0.0)
	if o.has("stripe"):
		for e: float in [-1.0, 1.0]:
			for k in range(1, line.size() - 2):
				if String(line[k + 1][2]) == "p":
					pen.line(at + u * float(line[k][0]) + v * e * 3.6, at + u * float(line[k + 1][0]) + v * e * 3.6, float(line[k][1]) + 0.4, float(line[k + 1][1]) + 0.4, 1.7, o["stripe"], 0.0)
	if o.get("wing", false):
		pen.line(at + u * (tail + 4.0) - v * w * 0.9, at + u * (tail + 4.0) + v * w * 0.9, 20.0, 20.0, 2.6, DARK)
		pen.line(at + u * (tail + 4.0) - v * w * 0.85, at + u * (tail + 4.0) + v * w * 0.85, 20.4, 20.4, 1.7, tint)
	match int(o.get("rack", 0)):
		1:
			_crate(pen, at, ang, -6.0, 3.0, 6.0, 5.0, top + 1.0, top + 7.0, Color(0.62, 0.36, 0.26))
			_crate(pen, at, ang, -17.0, -2.0, 4.5, 7.0, top + 1.0, top + 6.0, Color(0.36, 0.5, 0.66))
		2:
			_lid(pen, at, u, 12.0, -27.0, 4.0, top + 3.0, Color(0.98, 0.84, 0.5))
			pen.line(at + u * 13.0, at - u * 28.0, top + 3.4, top + 3.4, 0.9, Color(0.86, 0.3, 0.26), 0.0)
		3:
			for e: float in [-4.0, 4.0]:
				pen.line(at + u * 14.0 + v * e, at - u * 26.0 + v * e, top + 3.0, top + 3.0, 1.1, Color(0.6, 0.62, 0.66), 0.0)
			for k in 8:
				pen.line(at + u * (12.0 - k * 5.0) - v * 4.0, at + u * (12.0 - k * 5.0) + v * 4.0, top + 3.0, top + 3.0, 0.8, Color(0.6, 0.62, 0.66), 0.0)
	if o.has("boot"):  # its tailgate up, and the shopping in it
		var b := at + u * (tail + 5.0)
		for k in 3:
			_crate(pen, at, ang, tail - 1.0, -7.0 + k * 7.0, 3.0, 2.6, sh - 4.0, sh + 3.0, [Color(0.97, 0.76, 0.3), Color(0.95, 0.94, 0.9), Color(0.5, 0.72, 0.5)][k], 0.7)
		pen.quad([b - v * w * 0.8, b + v * w * 0.8, b - u * 13.0 + v * w * 0.72, b - u * 13.0 - v * w * 0.72], [top, top, top + 7.0, top + 7.0], [Vector2.ZERO, Vector2(0.14, 0), Vector2(0.14, 0.07), Vector2(0, 0.07)], Ink.ROOF, tint, [0.1, 0.1, 0.1, 0.1])
		for s: Array in [[b - v * w * 0.8, b - u * 13.0 - v * w * 0.72], [b + v * w * 0.8, b - u * 13.0 + v * w * 0.72]]:
			pen.line(s[0], s[1], top, top + 7.0, 1.0)
		pen.line(b - u * 13.0 - v * w * 0.72, b - u * 13.0 + v * w * 0.72, top + 7.0, top + 7.0, 1.2)
	if o.has("learner"):
		_lid(pen, at, u, -4.0, -11.0, 5.0, top + 4.0, WHITE)
		pen.line(at - u * 5.0 - v * 1.6, at - u * 10.0 - v * 1.6, top + 4.4, top + 4.4, 0.9, Color(0.84, 0.16, 0.14), 0.0)
		pen.line(at - u * 10.0 - v * 1.6, at - u * 10.0 + v * 2.4, top + 4.4, top + 4.4, 0.9, Color(0.84, 0.16, 0.14), 0.0)


## A flat panel lying at height h, from x0 back to x1.
static func _lid(pen, at: Vector2, u: Vector2, x0: float, x1: float, half: float, h: float, col: Color) -> void:
	var v := u.orthogonal() * half
	var q := [at + u * x0 - v, at + u * x0 + v, at + u * x1 + v, at + u * x1 - v]
	pen.bold = true
	pen.quad(q, [h, h, h, h], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0, 0.05)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])
	pen.bold = false
	for k in 4:
		pen.line(q[k], q[(k + 1) % 4], h, h, 0.6, Ink.INK, 0.0)


## Two wheels: they only ever stand.
static func _bike(pen, kind: String, at: Vector2, ang: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	var l: float = LONG[kind]
	for x: float in [l - 5.0, 5.0 - l]:
		for e: float in [-1.0, 1.0]:
			_wheel(pen, at + u * x + v * e, u, v * e, 5.0)
	pen.line(at + u * (l - 5.0), at + u * (l - 10.0), 5.0, 17.0, 1.3, DARK, 0.0)
	if kind == "scooter":
		_crate(pen, at, ang, -5.0, 0.0, 7.0, 3.6, 5.0, 12.0, tint, 0.7)
		_lid(pen, at, u, 1.0, -12.0, 3.2, 13.5, DARK)
		_crate(pen, at, ang, l - 8.0, 0.0, 1.6, 4.0, 5.0, 14.0, tint, 0.7)
	else:
		_crate(pen, at, ang, 0.0, 0.0, 5.0, 3.0, 5.0, 10.0, Color(0.5, 0.52, 0.56), 0.7)
		_crate(pen, at, ang, 3.0, 0.0, 5.0, 3.4, 10.0, 15.0, tint, 0.7)
		_lid(pen, at, u, -2.0, -15.0, 2.8, 14.0, DARK)
	pen.line(at + u * (l - 9.0) - v * 7.0, at + u * (l - 9.0) + v * 7.0, 18.0, 18.0, 1.2, DARK, 0.0)
	pen.line(at + u * (l - 6.5) - v * 1.5, at + u * (l - 6.5) + v * 1.5, 14.5, 14.5, 1.6, Color(1.0, 0.95, 0.72), 0.0)
