extends RefCounted
## The petrol stations of the checkpoint rush, each built the way its place is: a little white one with a round roof in a
## street, one made of containers on a quay, a timber one in the mountains, a long one by the highway with lorries behind
## it, a steel one between tanks, a family garage among the gardens. Everything is drawn by the same pen as the buildings (ink.gd).
##
## A spot is (x, y): x along the road as the screen runs (left to right), y away from the road's edge. `m` turns the
## layout round (not the writing), so that two of the same place are not the same.

const Kit = preload("res://scripts/street_kit.gd")
const Kit4 = preload("res://scripts/street_kit4.gd")
const Ink = preload("res://scripts/ink.gd")
const WHITE := Color(0.97, 0.96, 0.93)
const STEEL := Color(0.7, 0.72, 0.76)
const GLASS := Color(0.36, 0.48, 0.6)
const RED := Color(0.86, 0.28, 0.24)
const BLUE := Color(0.3, 0.5, 0.8)
const YELLOW := Color(0.96, 0.76, 0.28)
const GREEN := Color(0.36, 0.62, 0.46)
const WOOD := Color(0.74, 0.54, 0.36)
const STONE := Color(0.74, 0.72, 0.7)
const RUST := Color(0.72, 0.42, 0.3)
const BACK := 130.0  # px from the road's edge to the station's own ground
const QUAY := 206.0  # from there to the water's edge, where the station is by the sea
const LANE := 62.0  # how wide the way past the pumps is (y -LANE to 0)
const MOUTH := [196.0, 286.0, 372.0]  # x where the way in leaves the pumps, and where it opens on the road: from, to
const RUBBER := Color(0.24, 0.24, 0.28)

## What each place's stops can be called (a name is used once before any comes again).
const NAMES := {
	"downtown": ["Market Street", "Fifth Corner", "Old Cinema", "Bell Square", "Tram Street", "Clock Lane"],
	"docks": ["Pier 9", "Ferry Quay", "Dry Dock 2", "Salt Wharf", "Harbour Gate", "Crane Row"],
	"highway": ["Exit 14", "Mile 60", "Long Field", "Exit 27", "Windmill Rest", "Mile 85"],
	"pass": ["Fir Saddle", "Goat Rock", "Eagle Bend", "Cloud Gate", "Old Cabin", "High Spring"],
	"industrial": ["Kiln Yard", "Gate 4", "Mill Road", "Foundry Row", "Pipe Works", "Brick End"],
	"suburb": ["Chapel Lane", "School Corner", "Garden Row", "Elm Close", "Orchard Way", "Hill Terrace"],
}

## The pen's letters, one stroke a list: x 0 to 0.6, y 0 (foot) to 1.
const LETTERS := {
	"A": [[0, 0, 0.3, 1, 0.6, 0], [0.12, 0.38, 0.48, 0.38]],
	"B": [[0, 0, 0, 1, 0.4, 1, 0.55, 0.85, 0.5, 0.6, 0.35, 0.53, 0, 0.53], [0.35, 0.53, 0.6, 0.4, 0.58, 0.12, 0.4, 0, 0, 0]],
	"C": [[0.6, 0.82, 0.42, 1, 0.15, 0.98, 0, 0.75, 0, 0.25, 0.15, 0.02, 0.42, 0, 0.6, 0.18]],
	"D": [[0, 0, 0, 1, 0.35, 1, 0.6, 0.75, 0.6, 0.25, 0.35, 0, 0, 0]],
	"E": [[0.58, 1, 0, 1, 0, 0, 0.6, 0], [0, 0.52, 0.45, 0.52]],
	"F": [[0.6, 1, 0, 1, 0, 0], [0, 0.52, 0.45, 0.52]],
	"G": [[0.58, 0.84, 0.42, 1, 0.15, 0.98, 0, 0.75, 0, 0.25, 0.15, 0.02, 0.42, 0, 0.6, 0.18, 0.6, 0.48, 0.34, 0.48]],
	"H": [[0, 0, 0, 1], [0.6, 0, 0.6, 1], [0, 0.52, 0.6, 0.52]],
	"I": [[0.3, 0, 0.3, 1]],
	"J": [[0.5, 1, 0.5, 0.2, 0.35, 0, 0.12, 0.02, 0, 0.2]],
	"K": [[0, 0, 0, 1], [0.56, 1, 0, 0.45, 0.6, 0]],
	"L": [[0, 1, 0, 0, 0.56, 0]],
	"M": [[0, 0, 0.02, 1, 0.3, 0.4, 0.58, 1, 0.6, 0]],
	"N": [[0, 0, 0, 1, 0.6, 0, 0.6, 1]],
	"O": [[0.3, 1, 0.08, 0.88, 0, 0.5, 0.08, 0.12, 0.3, 0, 0.52, 0.12, 0.6, 0.5, 0.52, 0.88, 0.3, 1]],
	"P": [[0, 0, 0, 1, 0.42, 1, 0.6, 0.85, 0.58, 0.6, 0.42, 0.47, 0, 0.47]],
	"Q": [[0.3, 1, 0.08, 0.88, 0, 0.5, 0.08, 0.12, 0.3, 0, 0.52, 0.12, 0.6, 0.5, 0.52, 0.88, 0.3, 1], [0.36, 0.28, 0.64, -0.06]],
	"R": [[0, 0, 0, 1, 0.42, 1, 0.6, 0.85, 0.58, 0.6, 0.42, 0.49, 0, 0.49], [0.32, 0.49, 0.6, 0]],
	"S": [[0.56, 0.86, 0.4, 1, 0.14, 0.98, 0.02, 0.8, 0.1, 0.6, 0.5, 0.44, 0.6, 0.24, 0.46, 0.03, 0.16, 0, 0, 0.16]],
	"T": [[0, 1, 0.6, 1], [0.3, 1, 0.3, 0]],
	"U": [[0, 1, 0, 0.22, 0.14, 0.02, 0.46, 0.02, 0.6, 0.22, 0.6, 1]],
	"V": [[0, 1, 0.3, 0, 0.6, 1]],
	"W": [[0, 1, 0.14, 0, 0.3, 0.6, 0.46, 0, 0.6, 1]],
	"X": [[0, 1, 0.6, 0], [0.6, 1, 0, 0]],
	"Y": [[0, 1, 0.3, 0.5, 0.6, 1], [0.3, 0.5, 0.3, 0]],
	"Z": [[0, 1, 0.6, 1, 0, 0, 0.6, 0]],
	"0": [[0.3, 1, 0.08, 0.88, 0, 0.5, 0.08, 0.12, 0.3, 0, 0.52, 0.12, 0.6, 0.5, 0.52, 0.88, 0.3, 1]],
	"1": [[0.1, 0.78, 0.34, 1, 0.34, 0]],
	"2": [[0, 0.8, 0.14, 0.98, 0.44, 1, 0.58, 0.8, 0.5, 0.55, 0, 0, 0.6, 0]],
	"3": [[0.02, 0.9, 0.25, 1, 0.52, 0.9, 0.52, 0.65, 0.25, 0.53], [0.25, 0.53, 0.58, 0.4, 0.56, 0.1, 0.3, 0, 0, 0.12]],
	"4": [[0.42, 0, 0.42, 1, 0, 0.3, 0.6, 0.3]],
	"5": [[0.54, 1, 0.06, 1, 0.02, 0.58, 0.35, 0.62, 0.6, 0.4, 0.52, 0.08, 0.25, 0, 0, 0.1]],
	"6": [[0.5, 0.96, 0.2, 0.85, 0.02, 0.45, 0.06, 0.1, 0.3, 0, 0.55, 0.1, 0.58, 0.38, 0.34, 0.54, 0.06, 0.4]],
	"7": [[0, 1, 0.6, 1, 0.2, 0]],
	"8": [[0.3, 0.54, 0.06, 0.7, 0.1, 0.94, 0.3, 1, 0.5, 0.94, 0.54, 0.7, 0.3, 0.54, 0.02, 0.36, 0.06, 0.06, 0.3, 0, 0.54, 0.06, 0.58, 0.36, 0.3, 0.54]],
	"9": [[0.1, 0.04, 0.4, 0.15, 0.58, 0.55, 0.54, 0.9, 0.3, 1, 0.05, 0.9, 0.02, 0.62, 0.26, 0.46, 0.54, 0.6]],
}

var st: Dictionary
var c: Vector2  # the road's edge at the pump
var u: Vector2  # left to right on the screen, along the road
var v: Vector2  # away from the road
var m := 1.0
var r := RandomNumberGenerator.new()
var jobs: Array = []
var lights: Array = []  # [place, height, colour, reach, kind]
var pumps: Array = []  # where each machine stands
var door := Vector2.ZERO  # where someone comes out
var steam: Array = []  # [place, height]: a chimney that smokes


## Works out the whole station on st's ground. Returns what the rest needs to know of it.
func draw(station: Dictionary, seed_: int) -> Dictionary:
	st = station
	r.seed = seed_
	u = st["u"]
	if u.dot(Vector2.RIGHT.rotated(0.646)) < 0.0:  # (as the camera is turned: drift.gd YAW)
		u = -u
	v = st["back"]
	c = Vector2(st["c"]) + v * (float(st["half"]) + BACK)
	m = 1.0 if r.randf() < 0.5 else -1.0
	_way_through()
	call("_" + String(st["place"]))
	if st["place"] == "docks" and st["by_sea"]:  # (street.gd _sea: the water comes up to this, and no ship lies there)
		st["wharf"] = R(-300.0, -BACK, 300.0, QUAY)
		st["tug"] = R(-20.0, QUAY, 220.0, QUAY + 90.0)
	return {"jobs": jobs, "lights": lights, "pumps": pumps, "door": door, "steam": steam, "u": u}


# ---------------------------------------------------------------- tools

func P(x: float, y: float) -> Vector2:
	return c + u * x * m + v * y


func R(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	if m < 0.0:  # (its corners always go round the same way)
		var t := x0
		x0 = x1
		x1 = t
	return PackedVector2Array([P(x0, y0), P(x1, y0), P(x1, y1), P(x0, y1)])


func box(foot: PackedVector2Array, h: float, fn: Callable) -> void:
	Kit.stand(jobs, foot, h, fn)


func at_box(x: float, y: float, hx: float, hy: float) -> PackedVector2Array:
	return R(x - hx, y - hy, x + hx, y + hy)


## Writing on a face: its middle at p, `along` the way it reads, `up` the way its letters stand (with `rise`, how much of
## that is height), each letter `size` tall.
static func write(pen, text: String, p: Vector2, hp: float, along: Vector2, up: Vector2, rise: float, size: float, w: float, col := Ink.INK) -> void:
	var x := -wide(text) * 0.5
	for ch in text.to_upper():
		for part: Array in LETTERS.get(ch, []):
			for k in range(0, part.size() - 2, 2):
				var a := Vector2(x + float(part[k]), float(part[k + 1]) - 0.5) * size
				var b := Vector2(x + float(part[k + 2]), float(part[k + 3]) - 0.5) * size
				pen.line(p + along * a.x + up * a.y, p + along * b.x + up * b.y, hp + rise * a.y, hp + rise * b.y, w, col, 1.2)
		x += 0.5 if ch == " " else 0.84


static func wide(text: String) -> float:
	var x := 0.0
	for ch in text:
		x += 0.5 if ch == " " else 0.84
	return x - 0.24


static func size_for(text: String, most: float, room: float) -> float:
	return minf(most, room / wide(text))


## The hard ground in front: its shape, the joints of its slabs, the tyre marks of everyone who turned in, oil.
func apron(w: float, d: float, tint: Color, joints := true) -> void:
	var q := PackedVector2Array([P(-w - 46.0, -1.0), P(w + 46.0, -1.0), P(w + 8.0, 26.0), P(w, 46.0), P(w, d), P(-w, d), P(-w, 46.0), P(-w - 8.0, 26.0)])
	Kit.fill(jobs, q, tint)
	var rim := q.slice(1, 8)
	rim.append(q[0])
	Kit.hand(jobs, rim, r, 2.2, 0.8)
	if joints:
		for x in range(int(-w) + 62, int(w) - 20, 62):
			Kit.line(jobs, P(x, 30.0 + r.randf() * 8.0), P(x, d - 6.0), r, 1.0, 0.22)
		for y in range(92, int(d) - 20, 62):
			Kit.line(jobs, P(-w + 6.0, y), P(w - 6.0, y), r, 1.0, 0.22)
	for k in 4:
		jobs.append(["disc", P(r.randf_range(-w * 0.8, w * 0.8), r.randf_range(28.0, minf(d, 90.0))), r.randf_range(4.0, 9.0), Color(0.16, 0.16, 0.2, 0.1)])


## The station's own way off the road, past the pumps and back on it, and the island that leaves between the two.
func _way_through() -> void:
	var a: float = MOUTH[0]
	var b: float = MOUTH[1]
	var e: float = MOUTH[2]
	var place: String = st["place"]
	var tint: Color = {"pass": Color(0.8, 0.74, 0.64, 0.6), "docks": Color(0.8, 0.82, 0.84, 0.6), "industrial": Color(0.78, 0.77, 0.76, 0.62)}.get(place, Color(0.84, 0.84, 0.84, 0.6))
	for s: float in [-1.0, 1.0]:
		Kit.fill(jobs, PackedVector2Array([P(s * e, -BACK), P(s * b, -BACK), P(s * a, -LANE), P(s * a, 0.0), P(s * 250.0, 0.0)]), tint)
		Kit.hand(jobs, PackedVector2Array([P(s * e, -BACK), P(s * 330.0, -74.0), P(s * 286.0, -24.0), P(s * 250.0, 0.0)]), r, 2.2, 0.8)
	Kit.fill(jobs, PackedVector2Array([P(-a, -LANE), P(a, -LANE), P(a, 0.0), P(-a, 0.0)]), tint)
	# worn by everyone who came through
	for k in 3:
		var y := -34.0 + k * 11.0 + r.randf() * 3.0
		var p := PackedVector2Array()
		for i in 25:
			var x := lerpf(-e + 30.0, e - 30.0, i / 24.0)
			p.append(P(x, lerpf(-BACK, y, 1.0 - smoothstep(180.0, 345.0, absf(x)))))
		jobs.append(["line", p, 3.4, 0.1])
	# the island: grass, or paving in town
	var isle := PackedVector2Array([P(-b + 10.0, -BACK + 8.0), P(b - 10.0, -BACK + 8.0), P(a + 8.0, -LANE - 8.0), P(a - 12.0, -LANE - 2.0), P(-a + 12.0, -LANE - 2.0), P(-a - 8.0, -LANE - 8.0)])
	Kit.fill(jobs, isle, {"highway": Color(0.6, 0.78, 0.5, 0.6), "pass": Color(0.62, 0.74, 0.5, 0.6), "suburb": Color(0.62, 0.8, 0.5, 0.6), "downtown": Color(0.9, 0.88, 0.84, 0.8), "docks": Color(0.86, 0.86, 0.84, 0.8)}.get(place, Color(0.8, 0.78, 0.72, 0.7)))
	isle.append(isle[0])
	Kit.hand(jobs, isle, r, 2.4, 0.9)
	var mid := -(BACK + LANE) * 0.5
	for k in 6:
		var x := -180.0 + k * 72.0 + r.randf_range(-12.0, 12.0)
		match place:
			"pass":
				prop(x, mid + r.randf_range(-8.0, 8.0), r.randf_range(16.0, 26.0), [Ink.ROCK, Ink.ROCK2, Ink.ROCK3][r.randi() % 3], STONE)
			"downtown", "highway", "suburb":
				box(at_box(x, mid, 24.0, 7.0), 10.0, func(pen) -> void: pen.hedge(P(x - 24.0, mid), P(x + 24.0, mid), 13.0, 9.0, GREEN.lightened(0.1)))
			_:
				box(at_box(x, mid, 4.0, 4.0), 12.0, func(pen) -> void:
					pen.drum(P(x, mid), 3.6, 0.0, 6.0, YELLOW, YELLOW, -pen.away, 1.3)
					pen.drum(P(x, mid), 3.6, 6.0, 12.0, RUBBER, RUBBER, -pen.away, 1.3))


## A board on two posts with a petrol pump on it, and either how far it is or the way in (`turn`: -1 left, 1 right on the board).
static func board(out: Array, p: Vector2, along: Vector2, text: String, turn: float, tint: Color) -> void:
	var hw := 34.0
	Kit.stand(out, Ink._ob(p, along, hw + 2.0, 4.0), 78.0, func(pen) -> void:
		var face := Vector2(along.y, -along.x)
		if face.dot(pen.away) > 0.0:
			face = -face
		for e: float in [-0.6, 0.6]:
			pen.upright(p + along * hw * e, 0.0, 34.0, 2.8, pen.across)
		pen.small_box(Ink._ob(p, along, hw, 2.0), 32.0, 76.0, Ink.PLAIN, tint, tint, 2.2)
		pen.panel(p - along * (hw - 3.0) + face * 2.0, p + along * (hw - 3.0) + face * 2.0, 35.0, 73.0, face, WHITE, 0.0, 1.2)
		var at := p + face * 2.8
		var o := at + along * (-19.0 if turn >= 0.0 else 17.0)  # the pump: its body, its window, its foot and the hose
		var deep := tint.darkened(0.25)
		pen.panel(o - along * 7.0, o + along * 7.0, 39.0, 69.0, face, deep, 0.0, 0.0)
		pen.panel(o - along * 4.4 + face * 0.6, o + along * 4.4 + face * 0.6, 56.0, 65.0, face, WHITE, 0.0, 0.0)
		for s: Array in [[-9, 39, 9, 39], [7, 50, 11, 50], [11, 50, 11, 62], [11, 62, 8, 67]]:
			pen.line(o + along * float(s[0]), o + along * float(s[2]), s[1], s[3], 2.6, deep, 0.5)
		if text != "":
			write(pen, text, at + along * 12.0, 54.0, along, Vector2.ZERO, 1.0, 14.0, 2.6)
		else:
			var q := at + along * 13.0 * turn
			for s: Array in [[-10, 54, 11, 54], [11, 54, 2, 63], [11, 54, 2, 45]]:
				pen.line(q + along * float(s[0]) * turn, q + along * float(s[2]) * turn, s[1], s[3], 3.6, Ink.INK, 0.5))


func arrow(x: float, y: float, way: float) -> void:
	jobs.append(["multi_c", PackedVector2Array([P(x - 13 * way, y), P(x + 13 * way, y), P(x + 4 * way, y - 7), P(x + 13 * way, y), P(x + 4 * way, y + 7), P(x + 13 * way, y)]), 3.4, Color(1, 1, 1, 0.85)])


## A pump: the box, its glass with the numbers, the hose on its side. `old`: a round one with a globe on it.
func pump_at(x: float, y: float, tint: Color, old := false) -> void:
	var p := P(x, y)
	pumps.append(p)
	var out := -v
	var uu := u
	box(Ink._ob(p, u, 9.0, 6.0), 30.0, func(pen) -> void:
		pen.small_box(Ink._ob(p, uu, 12.0, 8.5), 0.0, 3.0, Ink.PLAIN, WHITE, WHITE, 1.3)
		if old:
			pen.drum(p, 6.5, 3.0, 25.0, tint, tint.lightened(0.2), -pen.away, 1.7)
			pen.drum(p, 5.0, 25.0, 28.0, WHITE, WHITE, -pen.away, 1.2)
			pen.drum(p, 5.6, 28.0, 36.0, Color(1.0, 0.95, 0.78), Color(1.0, 0.97, 0.86), -pen.away, 1.5)
			pen.disc(p + out * 6.8, 3.4, 18.0, WHITE)
		else:
			pen.small_box(Ink._ob(p, uu, 8.0, 5.0), 3.0, 27.0, Ink.PLAIN, tint, tint.lightened(0.15), 1.7)
			pen.panel(p + out * 5.0 - uu * 5.4, p + out * 5.0 + uu * 5.4, 16.0, 24.0, out, Color(0.88, 0.94, 0.9), 0.0, 1.1)
			pen.panel(p + out * 5.0 - uu * 4.0, p + out * 5.0 + uu * 4.0, 6.0, 12.0, out, WHITE, 0.0, 0.0)
		for e: float in [-1.0, 1.0]:  # the hose hanging on each side
			var hs := PackedVector2Array()
			var ht: Array = []
			for k in 7:
				var t := k / 6.0
				hs.append(p + uu * e * (8.6 + sin(t * PI) * 4.0) + out * 2.0)
				ht.append(22.0 - sin(t * PI) * 15.0 - t * 4.0)
			pen.trace(hs, ht, 1.5, Color(0.12, 0.12, 0.16)))
	lights.append([p, 24.0, Color(1.0, 0.9, 0.66), 70.0, "pump"])


## The raised kerb the pumps stand on, with a post at each end.
func island(x0: float, x1: float, y: float, tint := YELLOW) -> void:
	var q := R(x0, y - 9.0, x1, y + 9.0)
	jobs.append(["fill", q, Color(0.98, 0.97, 0.94, 0.9)])
	Kit.hand(jobs, PackedVector2Array([q[0], q[1], q[2], q[3], q[0]]), r, 2.0, 0.85)
	for x: float in [x0 + 6.0, x1 - 6.0]:
		var p := P(x, y)
		box(Ink._ob(p, u, 3.0, 3.0), 15.0, func(pen) -> void:
			pen.drum(p, 3.2, 0.0, 5.0, tint, tint, -pen.away, 1.2)
			pen.drum(p, 3.2, 5.0, 10.0, WHITE, WHITE, -pen.away, 1.2)
			pen.drum(p, 3.2, 10.0, 15.0, tint, tint, -pen.away, 1.2))


func lamp(x: float, y: float, way: Vector2, h := 74.0) -> void:
	var p := P(x, y)
	box(Ink._ob(p, u, 3.0, 3.0), h, func(pen) -> void: pen.lamp(p, way, h))
	lights.append([p + way * 20.0, h, Color(1.0, 0.86, 0.58), 190.0, "lamp"])


func car(x: float, y: float, ang: float, tint: Color) -> void:
	var p := P(x, y)
	var a := u.angle() + (ang if m > 0.0 else PI - ang)
	Kit.shadow(jobs, Ink._ob(p, Vector2.from_angle(a), 36.0, 15.0), 16.0)
	box(Ink._ob(p, Vector2.from_angle(a), 38.0, 16.0), 24.0, func(pen) -> void: pen.show_car(p, a, tint))


func prop(x: float, y: float, size: float, cell: int, tint: Color) -> void:
	Kit.prop(jobs, P(x, y), size, Ink.THINGS, cell, tint)


func tree(x: float, y: float, rad: float, kind := -1) -> void:
	Kit.tree(jobs, P(x, y), rad, r, kind)


## A shop window wall facing the road: panes, a door, and something on the shelves. `from` to `to`: x along it, at depth y.
func shopfront(pen, from: float, to: float, y: float, h0: float, h1: float, door_at: float) -> void:
	var q0 := P(from, y)
	var q1 := P(to, y)
	var n := maxi(2, roundi(absf(to - from) / 24.0))
	var uu := u * m
	for k in n:
		var a := q0.lerp(q1, (k + 0.08) / n)
		var b := q0.lerp(q1, (k + 0.92) / n)
		if k == int(door_at * n):
			pen.panel(a, b, 0.0, h1, -v, Color(0.24, 0.3, 0.4), 0.5, 1.4)
			continue
		pen.panel(a, b, h0, h1, -v, Color(0.98, 0.9, 0.66), 0.0, 1.3)
		for e in 3:
			var p := a.lerp(b, (e + 0.5) / 3.0)
			pen.panel(p - uu * 1.8, p + uu * 1.8, h0, h0 + pen.r.randf_range(3.0, 7.0), -v, [RED, BLUE, GREEN, YELLOW][pen.r.randi() % 4], 0.0, 0.0)


func glow(x: float, y: float, reach := 110.0) -> void:
	lights.append([P(x, y - 20.0), 4.0, Color(1.0, 0.85, 0.55), reach, "window"])


func picnic(x: float, y: float) -> void:
	box(at_box(x, y, 17, 14), 12.0, func(pen) -> void:
		pen.small_box(at_box(x, y + 11, 16, 2.6), 5.0, 6.8, Ink.PLAIN, WOOD, WOOD, 1.2)
		pen.small_box(at_box(x, y, 17, 6), 10.0, 12.0, Ink.PLAIN, WOOD, WOOD, 1.5)
		pen.small_box(at_box(x, y - 11, 16, 2.6), 5.0, 6.8, Ink.PLAIN, WOOD, WOOD, 1.2))


func fence(x0: float, x1: float, y: float, h: float, gap: float, col := Ink.INK) -> void:
	for s: Array in Kit.cut(P(x0, y), P(x1, y)):
		box(Ink._ob((s[0] + s[1]) * 0.5, u, (s[0] as Vector2).distance_to(s[1]) * 0.5, 2.0), h, func(pen) -> void: pen.fence(s[0], s[1], h, gap, 2, col))


# ---------------------------------------------------------------- in a street

func _downtown() -> void:
	var main: Color = [RED, Color(0.2, 0.56, 0.6), Color(0.9, 0.5, 0.24), Color(0.4, 0.42, 0.72)][r.randi() % 4]
	var name: String = st["name"]
	apron(172.0, 190.0, Color(0.86, 0.85, 0.82, 0.62))
	island(-64.0, 64.0, 17.0, main)
	pump_at(-30.0, 17.0, main)
	pump_at(30.0, 17.0, main)
	arrow(-128.0, 44.0, 1.0)
	arrow(128.0, 44.0, 1.0)
	# the roof: a long disc on two round columns, rings on it and the name in its middle
	var cy := 62.0
	var hx := 96.0
	var rad := 40.0
	var shell := PackedVector2Array()
	for e: float in [1.0, -1.0]:
		for k in 13:
			var a := -PI * 0.5 + PI * k / 12.0
			shell.append(c + u * e * (hx + cos(a) * rad) + v * (cy + sin(a) * rad * e))
	Kit.shadow(jobs, R(-hx - 26.0, cy - 34.0, hx + 26.0, cy + 34.0), 46.0)
	box(R(-hx - rad, cy - rad, hx + rad, cy + rad), 56.0, func(pen) -> void:
		for x: float in [-70.0, 70.0]:
			pen.drum(P(x, cy), 6.0, 0.0, 44.0, WHITE, WHITE, -pen.away, 1.8)
		pen.prism(shell, 44.0, 52.0, Ink.PLAIN, main, WHITE, 2.6)
		for k: float in [0.92, 0.84]:
			var inner := PackedVector2Array()
			for q in shell:
				inner.append(P(0, cy) + (q - P(0, cy)) * k)
			inner.append(inner[0])
			pen.trace(inner, [52.4], 2.4 if k == 0.92 else 1.0, main if k == 0.92 else Ink.INK)
		for q in shell:  # bulbs round the rim
			pen.disc(q.lerp(P(0, cy), 0.03), 1.7, 52.8, Color(1.0, 0.9, 0.55))
		write(pen, name, P(0, cy), 53.0, u, v, 0.0, size_for(name, 34.0, 200.0), 2.9, main.darkened(0.25)))
	for k in range(0, shell.size(), 3):
		lights.append([shell[k], 50.0, Color(1.0, 0.82, 0.5), 60.0, "bulb"])
	lights.append([P(0, 30), 42.0, Color(1.0, 0.94, 0.8), 210.0, "roof"])
	# the shop: white tiles, rounded at one end, with a fin standing up from it
	var shop := PackedVector2Array([P(-118, 132), P(60, 132)])
	for k in range(1, 6):
		var a := -PI * 0.5 + PI * k / 6.0
		shop.append(P(60.0 + cos(a) * 26.0, 158.0 + sin(a) * 26.0))
	shop.append_array([P(60, 184), P(-118, 184)])
	if m < 0.0:
		shop.reverse()
	Kit.shadow(jobs, R(-118, 132, 80, 184), 34.0)
	box(R(-118, 132, 86, 184), 60.0, func(pen) -> void:
		pen.prism(shop, 0.0, 34.0, Ink.BRICK, WHITE, Color(0.9, 0.88, 0.82), 2.6)
		shopfront(pen, -110.0, 52.0, 132.0, 6.0, 22.0, 0.55)
		pen.line(P(-118, 131.5), P(60, 131.5), 27.0, 27.0, 3.0, main, 1.0)
		pen.small_box(at_box(-92, 160, 12, 10), 34.0, 43.0, Ink.PLAIN, STEEL, STEEL, 1.4)
		pen.small_box(at_box(-20, 166, 16, 8), 34.0, 40.0, Ink.PLAIN, STEEL, WHITE, 1.4)
		pen.small_box(at_box(70, 152, 4, 18), 34.0, 78.0, Ink.PLAIN, main, main, 1.8))
	door = P(-12, 126)
	glow(-70.0, 132.0)
	glow(20.0, 132.0)
	lights.append([P(70, 150), 74.0, main.lightened(0.35), 90.0, "sign"])
	# town close round it
	for e: Array in [[-300.0, -188.0], [188.0, 300.0]]:
		Kit.building(jobs, Kit.frame(R(e[0], 26.0, e[1], 150.0)), r, true)
		glow((e[0] + e[1]) * 0.5, 30.0)
	for x: float in [-150.0, -50.0, 50.0, 150.0]:
		Kit.building(jobs, Kit.frame(R(x - 46.0, 212.0, x + 46.0, 300.0)), r, false)
	lamp(-170.0, 10.0, -v)
	lamp(170.0, 10.0, -v)
	for x: float in [-158.0, 152.0]:
		box(at_box(x, 96.0, 9.0, 9.0), 10.0, func(pen) -> void: pen.small_box(at_box(x, 96.0, 9.0, 9.0), 0.0, 9.0, Ink.PLAIN, WHITE, Color(0.5, 0.42, 0.36), 1.5))
		tree(x, 97.0, 15.0, 4 if r.randf() < 0.4 else 0)
	# a telephone box, a paper stand, a taxi waiting
	box(at_box(110, 140, 8, 8), 36.0, func(pen) -> void:
		pen.small_box(at_box(110, 140, 8, 8), 0.0, 34.0, Ink.PLAIN, RED, RED, 1.8)
		pen.panel(P(104, 132), P(116, 132), 8.0, 28.0, -v, Color(0.8, 0.9, 0.95), 0.1, 1.2))
	box(at_box(96, 122, 5, 4), 12.0, func(pen) -> void: pen.small_box(at_box(96, 122, 5, 4), 0.0, 11.0, Ink.PLAIN, BLUE, BLUE, 1.3))
	car(130.0, 168.0, 1.5, YELLOW)


# ---------------------------------------------------------------- on a quay

func _docks() -> void:
	var name: String = st["name"]
	var two: Array = [[Color(0.88, 0.5, 0.26), Color(0.26, 0.5, 0.66)], [Color(0.8, 0.3, 0.26), Color(0.36, 0.56, 0.5)], [Color(0.3, 0.5, 0.72), Color(0.94, 0.74, 0.3)]][r.randi() % 3]
	apron(214.0, 188.0, Color(0.8, 0.82, 0.84, 0.6))
	# the water behind, its wall and bollards, a tug tied up to it
	var ground := Color(0.8, 0.82, 0.84, 0.6)
	for q: PackedVector2Array in [R(-300, 60, -214, 206), R(214, 60, 300, 206), R(-214, 188, 214, 206)]:
		Kit.fill(jobs, q, ground)
	var wall := Color(0.16, 0.26, 0.36, 0.3)
	if st["by_sea"]:  # a wharf out into the sea itself (street.gd _sea): its wall on three sides, dark where it goes down to the water
		Kit.fill(jobs, R(-311, 206, 311, 219), wall)
		for x: float in [-300.0, 300.0]:
			Kit.fill(jobs, R(minf(x, x * 1.037), 74, maxf(x, x * 1.037), 206), wall)
			Kit.hand(jobs, PackedVector2Array([P(x, 72), P(x, 206)]), r, 3.4, 0.95)
			Kit.hand(jobs, PackedVector2Array([P(x * 0.967, 72), P(x * 0.967, 196)]), r, 1.4, 0.5)
	else:  # (no sea there: a basin of its own, walled all round)
		Kit.fill(jobs, R(-300.0, 206.0, 300.0, 330.0), Color(0.6, 0.76, 0.84, 0.85))
		Kit.fill(jobs, R(-300, 206, 300, 217), wall)
		Kit.fill(jobs, R(-300, 206, -290, 330), wall)
		for k in 26:
			var p := P(r.randf_range(-290.0, 280.0), r.randf_range(216.0, 322.0))
			jobs.append(["line", PackedVector2Array([p, p + u * 8.0 + v * 2.0, p + u * r.randf_range(14.0, 24.0)]), 1.5, 0.4])
		for e: Array in [[0.0, 3.0], [11.0, 1.4]]:
			Kit.hand(jobs, PackedVector2Array([P(-300 - e[0], 206), P(-300 - e[0], 330 + e[0]), P(300 + e[0], 330 + e[0]), P(300 + e[0], 206)]), r, e[1], 0.9)
	Kit.hand(jobs, PackedVector2Array([P(-300, 206), P(300, 206)]), r, 3.4, 0.95)
	Kit.hand(jobs, PackedVector2Array([P(-300, 196), P(300, 196)]), r, 1.4, 0.5)
	for k in 14:  # yellow along the edge
		Kit.fill(jobs, R(-292.0 + k * 42.0, 197.0, -271.0 + k * 42.0, 205.0), Color(0.96, 0.76, 0.28, 0.85))
	var iron := Color(0.3, 0.32, 0.38)
	for x: float in [-230.0, -110.0, 30.0, 170.0, 270.0]:
		box(at_box(x, 201.0, 5.0, 5.0), 9.0, func(pen) -> void:
			pen.drum(P(x, 201.0), 4.0, 0.0, 6.0, iron, iron, -pen.away, 1.4)
			pen.drum(P(x, 201.0), 5.4, 6.0, 9.0, iron, Color(0.44, 0.46, 0.5), -pen.away, 1.4))
	var hull := PackedVector2Array()
	for q: Vector2 in [Vector2(-66, -20), Vector2(40, -21), Vector2(66, -12), Vector2(78, 0), Vector2(66, 12), Vector2(40, 21), Vector2(-66, 20), Vector2(-74, 10), Vector2(-74, -10)]:
		hull.append(P(100.0 + q.x, 248.0 + q.y))
	if m < 0.0:
		hull.reverse()
	box(R(26, 226, 178, 270), 44.0, func(pen) -> void:
		pen.prism(hull, 0.0, 13.0, Ink.PLAIN, two[0], Color(0.84, 0.74, 0.58), 2.6)
		pen.small_box(at_box(104, 248, 22, 13), 13.0, 30.0, Ink.PLAIN, WHITE, WHITE, 1.9)
		pen.panel(P(84, 235), P(124, 235), 20.0, 27.0, -v, GLASS, 0.5, 1.1)
		pen.drum(P(74, 248), 6.5, 13.0, 40.0, two[1], Color(0.3, 0.3, 0.34), -pen.away, 1.7)
		for k in 5:
			pen.drum(P(34 + k * 26, 226.5), 4.6, 2.0, 9.0, RUBBER, Color(0.4, 0.4, 0.44), -pen.away, 1.1))
	for q: Array in [[P(30, 201), P(38, 232)], [P(170, 201), P(160, 238)]]:
		jobs.append(["line", PackedVector2Array([q[0], (q[0] + q[1]) * 0.5 + u * 5.0, q[1]]), 1.8, 0.8])
	lights.append([P(104, 236), 24.0, Color(1.0, 0.88, 0.6), 90.0, "window"])
	lights.append([P(74, 248), 44.0, Color(1.0, 0.3, 0.2), 40.0, "red"])
	island(-76.0, 76.0, 17.0)
	pump_at(-34.0, 17.0, two[1])
	pump_at(34.0, 17.0, two[1])
	# the roof: two containers side by side, up on a steel frame
	Kit.shadow(jobs, R(-112.0, 40.0, 112.0, 98.0), 50.0)
	box(R(-118, 36, 118, 100), 76.0, func(pen) -> void:
		for x: float in [-106.0, 0.0, 106.0]:
			for y: float in [94.0, 42.0]:
				pen.small_box(at_box(x, y, 3.5, 3.5), 0.0, 44.0, Ink.PLAIN, YELLOW, YELLOW, 1.4)
		for x: float in [-106.0, 0.0]:
			pen.line(P(x, 42), P(x + 106.0, 42), 4.0, 43.0, 1.8)
		pen.small_box(R(-114, 69, 114, 98), 45.0, 71.0, Ink.RIBS, two[0], two[0], 2.4, Ink.RIBS)
		pen.small_box(R(-100, 38, 106, 67), 45.0, 71.0, Ink.RIBS, two[1], two[1], 2.4, Ink.RIBS)
		pen.small_box(R(-92, 42, 98, 63), 71.0, 72.0, Ink.PLAIN, WHITE, WHITE, 1.4)
		write(pen, name, P(3, 52.5), 72.5, u, v, 0.0, size_for(name, 17.0, 170.0), 2.4))
	for x: float in [-60.0, 0.0, 60.0]:
		lights.append([P(x, 34), 44.0, Color(0.86, 0.95, 1.0), 120.0, "roof"])
	# the office: one more, its side cut open, and half of one on top
	Kit.shadow(jobs, R(-196, 128, -86, 160), 28.0)
	box(R(-200, 128, -86, 160), 60.0, func(pen) -> void:
		pen.small_box(R(-196, 128, -90, 158), 0.0, 27.0, Ink.RIBS, two[0].lightened(0.1), two[0], 2.4, Ink.RIBS)
		shopfront(pen, -186.0, -100.0, 128.0, 8.0, 21.0, 0.3)
		pen.small_box(R(-150, 132, -90, 158), 27.0, 52.0, Ink.RIBS, two[1], two[1], 2.2, Ink.RIBS)
		pen.panel(P(-140, 132), P(-104, 132), 35.0, 46.0, -v, GLASS, 0.4, 1.3))
	door = P(-150, 122)
	glow(-130.0, 128.0)
	# stacks, barrels, pallets
	var tints := [two[0], two[1], RED, Color(0.55, 0.6, 0.66), GREEN, YELLOW]
	for e: Array in [[-262.0, 60.0, 3], [-262.0, 92.0, 2], [262.0, 72.0, 2], [262.0, 104.0, 3], [262.0, 136.0, 1]]:
		var foot := at_box(e[0], e[1], 36.0, 14.0)
		Kit.shadow(jobs, foot, 24.0 * e[2])
		box(foot, 24.0 * e[2], func(pen) -> void:
			for k: int in e[2]:
				var t: Color = tints[pen.r.randi() % tints.size()]
				pen.small_box(at_box(e[0] + pen.r.randf_range(-3.0, 3.0), e[1], 35.0, 13.0), 24.0 * k, 24.0 * k + 23.0, Ink.RIBS, t, t, 2.0, Ink.RIBS))
	for q: Vector2 in [Vector2(60, 140), Vector2(76, 146), Vector2(66, 156), Vector2(140, 170)]:
		prop(q.x, q.y, 26.0, Ink.OILDRUM, [BLUE, RED, GREEN][r.randi() % 3])
	prop(116, 150, 34.0, Ink.PALLETS, WOOD)
	prop(-40, 168, 34.0, Ink.CRATE, WOOD)
	prop(-12, 174, 30.0, Ink.CRATE, WOOD)
	prop(176, 150, 40.0, Ink.REEL, WOOD)
	lamp(-210.0, 30.0, -v, 92.0)
	lamp(210.0, 190.0, -v, 92.0)


# ---------------------------------------------------------------- in the mountains

func _pass() -> void:
	var name: String = st["name"]
	var roof: Color = [Color(0.66, 0.34, 0.26), Color(0.36, 0.5, 0.42), Color(0.42, 0.46, 0.56)][r.randi() % 3]
	apron(150.0, 150.0, Color(0.8, 0.74, 0.64, 0.6), false)
	for k in 46:  # gravel
		jobs.append(["disc", P(r.randf_range(-150.0, 150.0), r.randf_range(4.0, 146.0)), r.randf_range(0.8, 1.9), Color(0.3, 0.28, 0.28, 0.35)])
	island(-50.0, 50.0, 17.0, RED)
	pump_at(-22.0, 17.0, roof, true)
	pump_at(24.0, 17.0, Color(0.92, 0.72, 0.34), true)
	# the roof over them: tiles on four logs, its board lying on the front slope
	Kit.shadow(jobs, R(-92, 32, 92, 104), 48.0)
	box(R(-98, 32, 98, 104), 84.0, func(pen) -> void:
		for x: float in [-80.0, 80.0]:
			for y: float in [96.0, 40.0]:
				pen.drum(P(x, y), 4.6, 0.0, 42.0, WOOD, WOOD, -pen.away, 1.7)
				pen.line(P(x, y), P(x * 0.72, y), 26.0, 42.0, 2.6, WOOD.darkened(0.3))
		pen.pitched(R(-96, 30, 96, 106), 42.0, 30.0, roof, 0.0, WOOD, 2.6)
		# (the slope that is seen: from y 30 to 68 it rises from 42 to 72)
		var rise := 30.0 / 38.0
		var mid := P(0, 49)
		var size := size_for(name, 21.0, 136.0)
		var hw := wide(name) * size * 0.5 + 9.0
		var hh := size * 0.5 + 5.0
		var h0 := 42.0 + 19.0 * rise + 2.0
		pen.quad([mid - u * hw - v * hh, mid + u * hw - v * hh, mid + u * hw + v * hh, mid - u * hw + v * hh], [h0 - rise * hh, h0 - rise * hh, h0 + rise * hh, h0 + rise * hh],
			[Vector2.ZERO, Vector2(0.4, 0), Vector2(0.4, 0.1), Vector2(0, 0.1)], Ink.ROOF, Color(0.95, 0.86, 0.68), [0.0, 0.0, 0.0, 0.0])
		for s: float in [-1.0, 1.0]:
			pen.line(mid - u * hw + v * hh * s, mid + u * hw + v * hh * s, h0 + rise * hh * s, h0 + rise * hh * s, 2.2)
			pen.line(mid + u * hw * s - v * hh, mid + u * hw * s + v * hh, h0 - rise * hh, h0 + rise * hh, 2.2)
		write(pen, name, mid, h0 + 0.6, u, v, rise, size, 2.5, Color(0.36, 0.2, 0.14)))
	lights.append([P(0, 26), 40.0, Color(1.0, 0.78, 0.44), 190.0, "roof"])
	# the cabin: logs, a steeper roof, a stone chimney that smokes
	Kit.shadow(jobs, R(-34, 138, 104, 208), 60.0)
	box(R(-40, 134, 110, 212), 96.0, func(pen) -> void:
		pen.box(R(-32, 140, 102, 206), 0.0, 34.0, Ink.PLAIN, WOOD, WOOD, 2.4)
		for k in range(1, 6):  # the logs
			pen.line(P(-32, 139.5), P(102, 139.5), k * 5.6, k * 5.6, 1.2, WOOD.darkened(0.45), 1.0)
		pen.panel(P(20, 140), P(40, 140), 0.0, 25.0, -v, WOOD.darkened(0.35), 0.3, 1.7)
		for x: float in [-20.0, 58.0]:
			pen.panel(P(x, 140), P(x + 24.0, 140), 10.0, 24.0, -v, Color(1.0, 0.88, 0.56), 0.0, 1.8)
			pen.upright(P(x + 12.0, 139), 10.0, 24.0, 1.2, u)
		pen.pitched(R(-42, 130, 112, 216), 34.0, 40.0, roof.darkened(0.08), 0.0, WOOD, 2.6)
		pen.small_box(at_box(78, 186, 8, 8), 34.0, 92.0, Ink.BRICK, STONE, STONE, 2.0))
	steam.append([P(78, 186), 94.0])
	door = P(30, 132)
	glow(4.0, 140.0, 100.0)
	glow(70.0, 140.0, 100.0)
	# a wood pile, a table, a spring running into a trough, rocks
	box(R(-108, 138, -58, 158), 22.0, func(pen) -> void:
		for row in 3:
			for k in 6 - row:
				var x := -102.5 + k * 8.0 + row * 4.0
				pen.small_box(R(x - 3.5, 140, x + 3.5, 156), row * 7.0, row * 7.0 + 6.5, Ink.PLAIN, WOOD, WOOD.lightened(0.15), 1.2)
				pen.line(P(x - 1.5, 139), P(x + 1.5, 139), row * 7.0 + 3.4, row * 7.0 + 3.4, 1.0))
	picnic(-118.0, 98.0)
	var brook := PackedVector2Array()
	for k in 12:
		brook.append(P(128.0 + sin(k * 1.1) * 8.0 + k * 3.0, 60.0 + k * 20.0))
	jobs.append(["poly_c", brook, 7.0, Color(0.5, 0.74, 0.86, 0.8)])
	for e: float in [-5.0, 5.0]:
		var p := PackedVector2Array()
		for q in brook:
			p.append(q + u * e)
		Kit.hand(jobs, p, r, 1.5, 0.7)
	box(at_box(122, 56, 15, 7), 10.0, func(pen) -> void:
		pen.small_box(at_box(122, 56, 15, 7), 0.0, 9.0, Ink.PLAIN, WOOD, Color(0.56, 0.78, 0.88), 1.8))
	for k in 9:
		prop(-176.0 - r.randf() * 90.0, 20.0 + k * 30.0 + r.randf() * 14.0, r.randf_range(34.0, 52.0), [Ink.ROCK, Ink.ROCK2, Ink.ROCK3, Ink.ROCK4][r.randi() % 4], STONE)
	for k in 30:  # firs all round it
		var x := r.randf_range(168.0, 292.0) * (-1.0 if k % 2 == 0 else 1.0)
		var y := r.randf_range(20.0, 300.0)
		if k > 19:
			x = r.randf_range(-160.0, 240.0)
			y = r.randf_range(236.0, 310.0)
		tree(x, y, r.randf_range(16.0, 27.0), 1)
	fence(-286.0, -172.0, 7.0, 12.0, 17.0, WOOD.darkened(0.45))
	fence(176.0, 290.0, 7.0, 12.0, 17.0, WOOD.darkened(0.45))


# ---------------------------------------------------------------- by the highway

func _highway() -> void:
	var name: String = st["name"]
	var main: Color = [BLUE, GREEN, Color(0.86, 0.36, 0.26), Color(0.94, 0.62, 0.22)][r.randi() % 4]
	apron(268.0, 248.0, Color(0.82, 0.83, 0.85, 0.6))
	arrow(-226.0, 40.0, 1.0)
	arrow(226.0, 40.0, 1.0)
	var before := 0
	for y: float in [17.0, 92.0]:
		before = jobs.size()
		for x: float in [0.0, -148.0, 148.0]:
			island(x - 48.0, x + 48.0, y, main)
			pump_at(x - 22.0, y, WHITE)
			pump_at(x + 22.0, y, WHITE)
	car(70.0, 126.0, 0.0, [RED, YELLOW, GREEN][r.randi() % 3])
	car(-120.0, 126.0, PI, [Color(0.9, 0.9, 0.88), BLUE][r.randi() % 2])
	# one long white roof on six columns (what stands under it and behind it is drawn with it, before it: on its own it
	# came out on top of the roof)
	var under: Array = []
	for k in range(jobs.size() - 1, before - 1, -1):
		if jobs[k][0] == "stand":
			under.append(jobs[k])
			jobs.remove_at(k)
	Kit.shadow(jobs, R(-196, 34, 196, 112), 60.0)
	box(R(-200, 32, 200, 114), 72.0, func(pen) -> void:
		for jb: Array in under:
			jb[3].call(pen)
		for x: float in [-160.0, 0.0, 160.0]:
			for y: float in [104.0, 42.0]:
				pen.small_box(at_box(x, y, 5.0, 5.0), 0.0, 54.0, Ink.PLAIN, WHITE, WHITE, 1.6)
		pen.small_box(R(-200, 30, 200, 116), 54.0, 58.0, Ink.PLAIN, WHITE, WHITE, 1.8)
		pen.small_box(R(-200, 30, 200, 116), 58.0, 66.0, Ink.PLAIN, main, Color(0.94, 0.94, 0.92), 2.8)
		for y: float in [38.0, 108.0]:
			pen.line(P(-193, y), P(193, y), 66.4, 66.4, 2.6, main)
		for x: float in [-160.0, 160.0]:
			pen.small_box(at_box(x, 73, 11, 11), 66.0, 69.0, Ink.PLAIN, STEEL, WHITE, 1.2)
		write(pen, name, P(0, 73), 66.8, u, v, 0.0, size_for(name, 46.0, 240.0), 3.6, main.darkened(0.2)))
	for x: float in [-150.0, -50.0, 50.0, 150.0]:
		lights.append([P(x, 30), 54.0, Color(0.94, 0.97, 1.0), 150.0, "roof"])
		lights.append([P(x, 100), 54.0, Color(0.94, 0.97, 1.0), 130.0, "roof"])
	# the shop behind, all glass, and lorries at rest
	Kit.shadow(jobs, R(-120, 170, 120, 226), 34.0)
	box(R(-124, 168, 124, 230), 44.0, func(pen) -> void:
		pen.small_box(R(-120, 172, 120, 226), 0.0, 32.0, Ink.PLAIN, WHITE, WHITE, 2.4)
		shopfront(pen, -114.0, 114.0, 172.0, 5.0, 22.0, 0.5)
		pen.small_box(R(-126, 164, 126, 174), 25.0, 31.0, Ink.PLAIN, main, main, 1.9)
		for x: float in [-80.0, 10.0, 70.0]:
			pen.small_box(at_box(x, 204, 12, 9), 32.0, 41.0, Ink.PLAIN, STEEL, STEEL, 1.4))
	door = P(4, 160)
	for x: float in [-80.0, 0.0, 80.0]:
		glow(x, 172.0)
	for k in 3:
		var x := 172.0 + k * 34.0
		var t: Color = [RED, BLUE, GREEN, YELLOW, Color(0.6, 0.5, 0.7)][r.randi() % 5]
		var foot := R(x - 13.0, 142.0, x + 13.0, 236.0)
		Kit.shadow(jobs, foot, 38.0)
		Kit.line(jobs, P(x - 17.0, 138.0), P(x - 17.0, 240.0), r, 1.8, 0.4)
		box(foot, 42.0, func(pen) -> void:
			pen.small_box(R(x - 12.5, 168, x + 12.5, 236), 6.0, 42.0, Ink.PLAIN, [WHITE, t.lightened(0.45)][k % 2], WHITE, 2.1)
			pen.line(P(x - 12.5, 190), P(x + 12.5, 178), 42.4, 42.4, 4.0, t)
			pen.small_box(R(x - 12, 144, x + 12, 164), 3.0, 30.0, Ink.PLAIN, t, t, 1.9)
			pen.panel(P(x - 10, 144), P(x + 10, 144), 17.0, 26.0, -v, GLASS, 0.6, 1.3)
			for e: float in [-8.0, 8.0]:
				pen.line(P(x + e - 2.0, 143.4), P(x + e + 2.0, 143.4), 9.0, 9.0, 2.0, Color(1.0, 0.92, 0.6), 0.0))
	# the tall sign that is seen from far off
	box(at_box(-256, 30, 20, 6), 118.0, func(pen) -> void:
		for e: float in [-13.0, 13.0]:
			pen.upright(P(-256 + e, 30), 0.0, 112.0, 3.2, pen.across)
		for k in 3:
			pen.small_box(at_box(-256, 30, 21, 4), 50.0 + k * 21.0, 69.0 + k * 21.0, Ink.PLAIN, main if k == 2 else WHITE, main, 1.8)
			if k < 2:
				for e in 2:
					pen.line(P(-268.0, 25.5), P(-244.0, 25.5), 55.0 + k * 21.0 + e * 7.0, 55.0 + k * 21.0 + e * 7.0, 1.5))
	lights.append([P(-256, 24), 100.0, main.lightened(0.45), 120.0, "sign"])
	# grass, trees and tables beside it, flags
	Kit.fill(jobs, R(-300, 120, -150, 300), Color(0.6, 0.78, 0.5, 0.5))
	for k in 7:
		tree(r.randf_range(-296.0, -160.0), r.randf_range(170.0, 300.0), r.randf_range(15.0, 23.0), [0, 2, 0][k % 3])
	for k in 5:
		tree(-110.0 + k * 62.0, 262.0 + r.randf() * 20.0, r.randf_range(16.0, 24.0), 0)
	picnic(-190.0, 146.0)
	picnic(-240.0, 152.0)
	for k in 4:
		var p := P(214.0 + k * 16.0, 112.0)
		var t: Color = [main, WHITE, YELLOW, main][k]
		box(Ink._ob(p, u, 2.0, 2.0), 66.0, func(pen) -> void:
			pen.upright(p, 0.0, 66.0, 1.6, pen.across)
			pen.quad([p, p + u * 13.0, p + u * 13.0, p], [52.0, 50.0, 62.0, 65.0], [Vector2.ZERO, Vector2(0.06, 0), Vector2(0.06, 0.05), Vector2(0, 0.05)], Ink.ROOF, t, [0.1, 0.1, 0.1, 0.1]))
	lamp(-274.0, 110.0, u * m, 100.0)
	lamp(272.0, 70.0, u * -m, 100.0)


# ---------------------------------------------------------------- among the gardens

## The garage at the corner: a house with its workshop built on, two pumps under a little tiled roof, flowers, and homes
## with their gardens round it.
func _suburb() -> void:
	var name: String = st["name"]
	var main: Color = [Color(0.8, 0.36, 0.34), Color(0.3, 0.52, 0.62), Color(0.42, 0.58, 0.4), Color(0.66, 0.42, 0.56)][r.randi() % 4]
	var tile: Color = [Color(0.86, 0.46, 0.34), Color(0.56, 0.62, 0.72), Color(0.74, 0.52, 0.4)][r.randi() % 3]
	var cream := Color(0.96, 0.9, 0.76)
	Kit.fill(jobs, R(-300, 4, -166, 306), Color(0.62, 0.8, 0.5, 0.5))
	Kit.fill(jobs, R(166, 4, 300, 306), Color(0.62, 0.8, 0.5, 0.5))
	Kit.fill(jobs, R(-166, 176, 166, 306), Color(0.62, 0.8, 0.5, 0.5))
	apron(152.0, 176.0, Color(0.86, 0.84, 0.8, 0.62))
	arrow(-118.0, 42.0, 1.0)
	arrow(118.0, 42.0, 1.0)
	island(-54.0, 54.0, 17.0, main)
	pump_at(-24.0, 17.0, main)
	pump_at(24.0, 17.0, main)
	# the little roof: four white posts, tiles, and the name on a board lying on its front slope
	Kit.shadow(jobs, R(-84, 34, 84, 84), 42.0)
	box(R(-92, 28, 92, 86), 56.0, func(pen) -> void:
		for x: float in [-76.0, 76.0]:
			for y: float in [76.0, 38.0]:
				pen.small_box(at_box(x, y, 3.0, 3.0), 0.0, 34.0, Ink.PLAIN, WHITE, WHITE, 1.5)
		pen.pitched(R(-90, 28, 90, 86), 34.0, 20.0, tile, 0.0, WHITE, 2.4)
		pen.line(P(-90, 27.6), P(90, 27.6), 33.0, 33.0, 3.4, main, 0.6)
		# (the slope that is seen: from y 28 to 57 it rises from 34 to 54)
		var rise := 20.0 / 29.0
		var mid := P(0, 42)
		var size := size_for(name, 16.0, 142.0)
		var hw := wide(name) * size * 0.5 + 8.0
		var hh := size * 0.5 + 3.5
		var h0 := 34.0 + 14.0 * rise + 2.0
		pen.quad([mid - u * hw - v * hh, mid + u * hw - v * hh, mid + u * hw + v * hh, mid - u * hw + v * hh], [h0 - rise * hh, h0 - rise * hh, h0 + rise * hh, h0 + rise * hh],
			[Vector2.ZERO, Vector2(0.4, 0), Vector2(0.4, 0.1), Vector2(0, 0.1)], Ink.ROOF, WHITE, [0.0, 0.0, 0.0, 0.0])
		for s: float in [-1.0, 1.0]:
			pen.line(mid - u * hw + v * hh * s, mid + u * hw + v * hh * s, h0 + rise * hh * s, h0 + rise * hh * s, 2.0, main)
			pen.line(mid + u * hw * s - v * hh, mid + u * hw * s + v * hh, h0 - rise * hh, h0 + rise * hh, 2.0, main)
		write(pen, name, mid, h0 + 0.6, u, v, rise, size, 2.4, main.darkened(0.35)))
	lights.append([P(0, 26), 32.0, Color(1.0, 0.88, 0.62), 190.0, "roof"])
	lights.append([P(0, 34), 46.0, main.lightened(0.4), 80.0, "sign"])
	# the workshop: its door up, a car on the ramp inside, tyres beside it
	Kit.shadow(jobs, R(-126, 116, -34, 170), 30.0)
	box(R(-126, 116, -34, 170), 32.0, func(pen) -> void:
		pen.small_box(R(-126, 118, -34, 170), 0.0, 28.0, Ink.BRICK, Color(0.88, 0.6, 0.48), Color(0.86, 0.85, 0.8), 2.4)
		pen.panel(P(-116, 118), P(-62, 118), 0.0, 23.0, -v, Color(0.22, 0.24, 0.3), 0.2, 1.8)
		pen.panel(P(-110, 117.4), P(-68, 117.4), 5.0, 13.0, -v, [RED, BLUE, YELLOW][pen.r.randi() % 3], 0.1, 1.2)
		pen.panel(P(-103, 117.0), P(-75, 117.0), 13.0, 18.0, -v, GLASS, 0.0, 1.0)
		for k in 3:  # the door, rolled up
			pen.line(P(-116, 117.4), P(-62, 117.4), 20.0 + k * 1.6, 20.0 + k * 1.6, 1.0, STEEL, 0.4)
		pen.panel(P(-56, 118), P(-41, 118), 9.0, 20.0, -v, Color(0.98, 0.9, 0.66), 0.0, 1.3))
	for e: Array in [[-136.0, 122.0, 3], [-137.0, 136.0, 2]]:
		box(at_box(e[0], e[1], 6.0, 6.0), 5.0 * int(e[2]), func(pen) -> void:
			for k in int(e[2]):
				pen.drum(P(e[0], e[1]), 6.0, k * 5.0, k * 5.0 + 4.6, RUBBER, RUBBER.lightened(0.12), -pen.away, 1.2))
	# the house it is built on, with the shop downstairs
	Kit.shadow(jobs, R(-34, 112, 72, 172), 58.0)
	box(R(-38, 108, 76, 176), 76.0, func(pen) -> void:
		pen.box(R(-34, 112, 72, 172), 0.0, 38.0, Ink.PLAIN, cream, tile, 2.4)
		shopfront(pen, -26.0, 64.0, 112.0, 5.0, 17.0, 0.5)
		pen.quad([P(-30, 111.6), P(68, 111.6), P(68, 102), P(-30, 102)], [23.0, 23.0, 18.5, 18.5], [Vector2.ZERO, Vector2(0.4, 0), Vector2(0.4, 0.1), Vector2(0, 0.1)], Ink.ROOF, main, [0.0, 0.0, 0.0, 0.0])
		pen.line(P(-30, 102), P(68, 102), 18.5, 18.5, 1.6)
		for x: float in [-16.0, 19.0, 54.0]:  # upstairs, with a box of flowers under each window
			pen.panel(P(x - 7.0, 112), P(x + 7.0, 112), 26.0, 35.0, -v, Color(1.0, 0.9, 0.62), 0.0, 1.3)
			pen.line(P(x - 8.0, 111), P(x + 8.0, 111), 25.0, 25.0, 2.6, [RED, YELLOW, main][pen.r.randi() % 3], 0.6)
		pen.pitched(R(-39, 107, 77, 177), 37.0, 24.0, tile, 0.0, cream, 2.5)
		pen.small_box(at_box(52, 146, 5, 5), 46.0, 74.0, Ink.BRICK, Color(0.82, 0.48, 0.38), Color(0.35, 0.32, 0.34), 1.7))
	steam.append([P(52, 146), 76.0])
	door = P(20, 104)
	glow(-12.0, 112.0, 100.0)
	glow(44.0, 112.0, 100.0)
	car(114.0, 132.0, 1.5, [YELLOW, BLUE, Color(0.9, 0.9, 0.88)][r.randi() % 3])
	# homes with their gardens on both sides and behind it
	for e: Array in [[-300.0, -172.0, 34.0, 178.0], [172.0, 300.0, 34.0, 178.0], [-292.0, -150.0, 190.0, 306.0], [-142.0, -4.0, 190.0, 306.0], [4.0, 142.0, 190.0, 306.0], [150.0, 292.0, 190.0, 306.0]]:
		Kit4.homes(jobs, Kit.frame(R(e[0], e[2], e[1], e[3])), r)
	for e: float in [-236.0, 236.0]:
		glow(e, 58.0, 90.0)
	# along the pavement: a hedge, flower beds, a tree at each side, a post box
	for e: Array in [[-292.0, -246.0], [-226.0, -180.0], [180.0, 226.0], [246.0, 292.0]]:
		box(R(e[0], 11.0, e[1], 21.0), 10.0, func(pen) -> void: pen.hedge(P(e[0], 16), P(e[1], 16), 9.0, 9.0, GREEN.lightened(0.1)))
	for e: float in [-1.0, 1.0]:
		Kit.fill(jobs, R(e * 146.0 - 9.0, 58.0, e * 146.0 + 9.0, 104.0), Color(0.6, 0.48, 0.36, 0.7))
		for k in 16:
			jobs.append(["disc", P(e * 146.0 + r.randf_range(-7.0, 7.0), r.randf_range(60.0, 102.0)), r.randf_range(1.6, 2.8), [RED, YELLOW, Color(0.86, 0.56, 0.76), WHITE][r.randi() % 4]])
		tree(e * 162.0, 40.0, r.randf_range(15.0, 19.0), 4 if r.randf() < 0.4 else 0)
	box(at_box(90, 108, 4, 4), 18.0, func(pen) -> void: pen.drum(P(90, 108), 4.0, 0.0, 17.0, RED, RED, -pen.away, 1.5))
	lamp(-158.0, 10.0, -v)
	lamp(158.0, 10.0, -v)


# ---------------------------------------------------------------- between factories

func _industrial() -> void:
	var name: String = st["name"]
	var main: Color = [Color(0.92, 0.58, 0.22), Color(0.34, 0.56, 0.6), RUST, Color(0.86, 0.74, 0.3)][r.randi() % 4]
	var brick := Color(0.8, 0.5, 0.4)
	apron(220.0, 196.0, Color(0.78, 0.77, 0.76, 0.62))
	for k in 9:  # stripes behind the pumps
		Kit.fill(jobs, PackedVector2Array([P(-90.0 + k * 21.0, 30.0), P(-80.0 + k * 21.0, 30.0), P(-73.0 + k * 21.0, 38.0), P(-83.0 + k * 21.0, 38.0)]), Color(0.96, 0.76, 0.28, 0.8))
	island(-82.0, 82.0, 17.0)
	pump_at(-36.0, 17.0, main)
	pump_at(36.0, 17.0, main)
	# a round tin roof on lattice frames, the name on a board along its top
	Kit.shadow(jobs, R(-116, 42, 116, 112), 56.0)
	box(R(-122, 38, 122, 114), 84.0, func(pen) -> void:
		for x: float in [-108.0, 0.0, 108.0]:
			for y: float in [108.0, 44.0]:
				pen.upright(P(x - 4, y), 0.0, 48.0, 1.8, pen.across)
				pen.upright(P(x + 4, y), 0.0, 48.0, 1.8, pen.across)
				for k in 4:
					var e := 4.0 if k % 2 == 0 else -4.0
					pen.line(P(x - e, y), P(x + e, y), k * 12.0, k * 12.0 + 12.0, 1.1)
		pen.barrel(R(-120, 38, 120, 114), 48.0, 24.0, main.lightened(0.12), 2.6, 11)
		var size := size_for(name, 25.0, 178.0)
		var hw := wide(name) * size * 0.5 + 11.0
		pen.small_box(R(-hw, 70.0 - size * 0.5, hw, 82.0 + size * 0.5), 72.5, 74.5, Ink.PLAIN, WHITE, WHITE, 2.0)
		write(pen, name, P(0, 76), 75.0, u, v, 0.0, size, 3.0))
	for x: float in [-70.0, 0.0, 70.0]:
		lights.append([P(x, 34), 46.0, Color(1.0, 0.8, 0.45), 130.0, "roof"])
	# the tanks it all comes out of, a stair round each, pipes over to the pumps
	for k in 3:
		var tx := 148.0 + (k % 2) * 62.0
		var ty := 88.0 + k * 36.0
		var rad := 28.0 if k != 1 else 24.0
		var h: float = [62.0, 46.0, 74.0][k]
		var t: Color = [WHITE, main, STEEL][k]
		Kit.shadow(jobs, Ink.ring(P(tx, ty), rad, 18).slice(0, 18), h * 0.7)
		box(at_box(tx, ty, rad, rad), h, func(pen) -> void:
			pen.drum(P(tx, ty), rad, 0.0, h, t, t.lightened(0.2), -pen.away, 2.4)
			pen.trace(Ink.ring(P(tx, ty), rad * 0.72, 18), [h + 0.4], 1.1)
			pen.disc(P(tx, ty), 4.0, h + 1.0, RED)
			var pts := PackedVector2Array()
			var hs: Array = []
			for q in 11:
				pts.append(P(tx, ty) + Vector2.from_angle((-v).angle() - 1.0 + q * 0.2) * (rad + 2.5))
				hs.append(h * q / 10.0)
			pen.trace(pts, hs, 2.2))
		lights.append([P(tx, ty), h + 4.0, Color(1.0, 0.25, 0.18), 34.0, "red"])
	box(R(60, 118, 152, 126), 24.0, func(pen) -> void:
		for x: float in [64.0, 96.0, 128.0]:
			pen.upright(P(x, 122), 0.0, 18.0, 1.8, pen.across)
		for e: float in [0.0, 5.0]:
			pen.line(P(60, 120 + e), P(150, 120 + e), 20.0, 20.0, 3.0, main if e == 0.0 else STEEL)
			pen.line(P(60, 118.4 + e), P(150, 118.4 + e), 20.0, 20.0, 0.9))
	# a brick office with saw-tooth roofs and a chimney
	Kit.shadow(jobs, R(-196, 132, -40, 194), 36.0)
	box(R(-200, 130, -36, 198), 78.0, func(pen) -> void:
		pen.box(R(-196, 134, -40, 194), 0.0, 32.0, Ink.BRICK, brick, Color(0.84, 0.82, 0.78), 2.5)
		pen.panel(P(-186, 134), P(-140, 134), 0.0, 25.0, -v, STEEL, 0.2, 1.8)
		for k in range(1, 5):
			pen.line(P(-186, 133.4), P(-140, 133.4), k * 5.0, k * 5.0, 1.0)
		shopfront(pen, -126.0, -50.0, 134.0, 8.0, 22.0, 0.15)
		for k in 3:
			pen.pitched(R(-194.0 + k * 52.0, 136, -146.0 + k * 52.0, 192), 32.0, 15.0, STEEL, 0.0, brick, 2.0)
		pen.drum(P(-54, 180), 6.0, 32.0, 74.0, brick, Color(0.3, 0.3, 0.34), -pen.away, 1.9))
	steam.append([P(-54, 180), 76.0])
	door = P(-112, 128)
	glow(-80.0, 134.0)
	# a tanker filling up, a skip, barrels
	var tk := R(-28, 152, 66, 176)
	Kit.shadow(jobs, tk, 26.0)
	box(tk, 30.0, func(pen) -> void:
		for x: float in [-20.0, -8.0, 14.0, 48.0]:
			pen.small_box(at_box(x, 153, 5, 2), 0.0, 9.0, Ink.PLAIN, RUBBER, RUBBER, 1.0)
		pen.small_box(R(-28, 153, 38, 175), 7.0, 11.0, Ink.PLAIN, STEEL, STEEL, 1.4)
		pen.barrel(R(-27, 154, 37, 174), 12.0, 15.0, WHITE, 2.0, 3, main)
		pen.line(P(-27, 164), P(37, 164), 27.4, 27.4, 3.0, main)
		pen.small_box(R(42, 153, 62, 175), 3.0, 25.0, Ink.PLAIN, main, main, 1.9)
		pen.panel(P(45, 153), P(59, 153), 13.0, 21.0, -v, GLASS, 0.5, 1.2))
	for q: Vector2 in [Vector2(-24, 128), Vector2(-10, 132), Vector2(-18, 138), Vector2(-206, 100), Vector2(-196, 108)]:
		prop(q.x, q.y, 26.0, Ink.OILDRUM, [BLUE, RED, main][r.randi() % 3])
	prop(-250, 70, 62.0, Ink.SKIP, YELLOW)
	prop(-256, 120, 46.0, Ink.TYRES, Color(0.5, 0.5, 0.56))
	prop(-238, 150, 40.0, Ink.PALLETS, WOOD)
	for k in 3:
		Kit.building(jobs, Kit.frame(R(-290.0 + k * 200.0, 222.0, -110.0 + k * 200.0, 300.0)), r, false)
	fence(-300.0, -232.0, 9.0, 20.0, 11.0)
	fence(236.0, 300.0, 9.0, 20.0, 11.0)
	lamp(-216.0, 26.0, -v, 92.0)
	lamp(112.0, 190.0, -v, 92.0)
