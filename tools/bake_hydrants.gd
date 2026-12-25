extends SceneTree
## Makes art/hydrant/shapes.res, all that scripts/hydrants.gd draws: the hydrants (four kinds, each turned eight ways), their stumps and
## posts, the jet (six drawings of it, so that it wavers as a drawing does), its falling drops, the water thrown up by a hit or a wheel, and the
## pictures a puddle spreads by. The drawing itself is the UI chat's (2026-12-25), approved by Raseel.
##   godot --headless --path . -s tools/bake_hydrants.gd

const Drift := {"YAW": 0.646, "PITCH": 1.117}  # (as drift.gd)
const INK := Color(0.13, 0.14, 0.19)
const EDGE := Color(0.16, 0.25, 0.37)
const LINE := Color(0.33, 0.53, 0.69)
const WASH := Color(0.68, 0.835, 0.915)
const PALE := Color(0.93, 0.97, 0.99)
const WHITE := Color(1, 1, 1)
const TALL := 130.0
const SPREAD := 46.0
const FRAMES := 6
const WAYS := 8  # how many ways round a hydrant is made
const FIELD := Vector2i(512, 256)  # px of ground a puddle's picture takes: along the kerb, and across it
const FIELD_O := Vector2(160.0, 96.0)  # where in it the kerb's foot by the hydrant is
const STUMP := 12.0  # px behind that the hydrant stands

var across := Vector2.RIGHT.rotated(Drift.YAW)
var away := Vector2.UP.rotated(Drift.YAW)
var lean := Vector2(sin(Drift.PITCH), cos(Drift.PITCH))
var rng := RandomNumberGenerator.new()
var P := PackedVector2Array()
var C := PackedColorArray()
var U := PackedVector2Array()
var sides := 10  # of what is round
var X := PackedFloat32Array()  # (the drops: how each falls)


func _init() -> void:
	var out := Resource.new()
	var all := {}
	for style: String in LOOK:
		var list: Array = []
		for k in WAYS:
			hydrant(style, _turned(k * TAU / WAYS))
			list.append(_mesh())
		all[style] = list
		stub(style, Transform3D.IDENTITY)
		all[style + "_stump"] = _mesh()
	for style: String in ["airport", "lot"]:
		var list: Array = []
		for k in WAYS:
			beside(style, _turned(k * TAU / WAYS))
			list.append(_mesh())
		all[style + "_post"] = list
	shade_on(Vector2.ZERO, 13.0, 4.5)
	all["shade"] = _mesh()
	var jets: Array = []
	for k in FRAMES:
		jet(k)
		jets.append(_mesh())
	all["jet"] = jets
	drops()
	all["drops"] = _mesh()
	burst(true)
	all["crown"] = _mesh()
	burst(false)
	all["wing"] = _mesh()
	all["fields"] = [_field(3.0), _field(5.3)]
	for key: String in all:
		out.set_meta(key, all[key])
	print(ResourceSaver.save(out, "res://art/hydrant/shapes.res", ResourceSaver.FLAG_COMPRESS))
	quit()


## A hydrant whose front looks along `a` (x along the kerb, y towards the road).
func _turned(a: float) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), a), Vector3.ZERO)


## What has been drawn, as a mesh: its place on the ground, its height in UV.x.
func _mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	# (corners that are the same are kept once)
	var seen := {}
	var idx := PackedInt32Array()
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var x := PackedFloat32Array()
	for k in P.size():
		var key := [P[k].snappedf(0.01), U[k].snappedf(0.01), C[k].to_rgba32(), X.slice(k * 4, k * 4 + 4) if not X.is_empty() else null]
		if not seen.has(key):
			seen[key] = v.size()
			v.append(P[k])
			c.append(C[k])
			u.append(U[k])
			if not X.is_empty():
				x.append_array(X.slice(k * 4, k * 4 + 4))
		idx.append(seen[key])
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_INDEX] = idx
	var how := Mesh.ARRAY_FLAG_USE_2D_VERTICES
	if not x.is_empty():
		a[Mesh.ARRAY_CUSTOM0] = x
		how |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, how)
	print(v.size(), " corners, ", idx.size() / 3, " triangles")
	P.clear()
	C.clear()
	U.clear()
	X.clear()
	return m


## the eye's own flat picture: right, up; and how near
func eye(p: Vector3) -> Vector2: return Vector2(Vector2(p.x, p.y).dot(across), Vector2(p.x, p.y).dot(away) * lean.x + p.z * lean.y)
func near(p: Vector3) -> float: return -Vector2(p.x, p.y).dot(away) * lean.y + p.z * lean.x
func off(p: Vector3, e: Vector2) -> Vector3:
	var q := across * e.x + away * e.y * lean.x
	return Vector3(p.x + q.x, p.y + q.y, p.z + e.y * lean.y)
func at3(p: Vector2, z := 0.0) -> Vector3: return Vector3(p.x, p.y, z)
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	for q: Vector3 in [a, b, c]:
		P.append(Vector2(q.x, q.y))
		C.append(col)
		U.append(Vector2(q.z, 0.0))


## a flat shape in the eye's picture, hung at p
func flat(p: Vector3, poly: PackedVector2Array, col: Color) -> void:
	var t := Geometry2D.triangulate_polygon(poly)
	for k in range(0, t.size(), 3): tri(off(p, poly[t[k]]), off(p, poly[t[k + 1]]), off(p, poly[t[k + 2]]), col)
func ribbon(pts: Array, wide: Array, col: Color, more := 0.0, round_ := true) -> void:
	var n := pts.size()
	var last: Array = []
	for k in n:
		var d := eye(pts[mini(n - 1, k + 1)]) - eye(pts[maxi(0, k - 1)])
		if d.length() < 0.001: d = Vector2.UP
		var s := d.normalized().orthogonal() * (float(wide[k]) + more)
		var now := [off(pts[k], s), off(pts[k], -s)]
		if k > 0:
			tri(last[0], now[0], now[1], col); tri(last[0], now[1], last[1], col)
		last = now
	if round_:
		for k in [0, n - 1]: dot_(pts[k], float(wide[k]) + more, col)
func dot_(p: Vector3, r: float, col: Color, tall := 1.0, turn := 0.0) -> void:
	var q := PackedVector2Array()
	for k in sides: q.append((Vector2.from_angle(k * TAU / sides) * r * Vector2(1.0, tall)).rotated(turn))
	for k in range(1, sides - 1): tri(off(p, q[0]), off(p, q[k]), off(p, q[k + 1]), col)


# ---------------------------------------------------------------- solids

var parts: Array = []
## Something turned on an axis from a (local), along `ax`, its outline [[along, radius], ...]
func turned(tf: Transform3D, a: Vector3, ax: Vector3, prof: Array, col: Color, line := 0.85, end := Color(0, 0, 0, 0)) -> void:
	var s := ax.cross(Vector3(0.31, 0.77, 0.55)).normalized()
	var t := ax.cross(s).normalized()
	var N := 14
	var rings: Array = []
	var all := PackedVector2Array()
	var mid := Vector3.ZERO
	for e: Array in prof:
		var r: Array = []
		for k in N:
			var c := k * TAU / N
			var q: Vector3 = tf * (a + ax * float(e[0]) + (s * cos(c) + t * sin(c)) * float(e[1]))
			r.append(q)
			all.append(eye(q))
			mid += q
		rings.append(r)
	mid /= all.size()
	var faces: Array = []
	var V := Vector3(-away.x * lean.y, -away.y * lean.y, lean.x)
	var L := Vector3(-across.x * 0.62 + away.x * 0.25, -across.y * 0.62 + away.y * 0.25, 0.74).normalized()
	var middle: Vector3 = tf * (a + ax * (float(prof[0][0]) + float(prof[-1][0])) * 0.5)
	for j in rings.size() - 1:
		for k in N:
			var q0: Vector3 = rings[j][k]; var q1: Vector3 = rings[j][(k + 1) % N]
			var q2: Vector3 = rings[j + 1][(k + 1) % N]; var q3: Vector3 = rings[j + 1][k]
			var nn := (q2 - q0).cross(q3 - q1).normalized()
			var c0: Vector3 = tf * (a + ax * (float(prof[j][0]) + float(prof[j + 1][0])) * 0.5)
			var fm := (q0 + q1 + q2 + q3) * 0.25
			var radial := fm - c0
			if absf(float(prof[j][0]) - float(prof[j + 1][0])) < 0.01: radial = (fm - middle).project(tf.basis * ax) + Vector3.ZERO
			if nn.dot(radial) < 0.0: nn = -nn
			if nn.dot(V) <= 0.0: continue
			faces.append([near(fm), [q0, q1, q2, q3], shade(col, nn.dot(L))])
	for e: int in [0, rings.size() - 1]:
		if float(prof[e][1]) < 0.3: continue
		var nn := (tf.basis * ax).normalized() * (-1.0 if e == 0 else 1.0)
		if nn.dot(V) <= 0.0: continue
		faces.append([near(tf * (a + ax * float(prof[e][0]))) + 0.01, rings[e], shade(end if end.a > 0.0 else col, nn.dot(L))])
	faces.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	parts.append({"near": near(mid), "mid": mid, "hull": Geometry2D.convex_hull(all), "faces": faces, "line": line})
static func shade(c: Color, l: float) -> Color:
	if l > 0.8: return c.lerp(Color(1, 1, 1), 0.16)
	if l > 0.3: return c
	return c.lerp(Color(0.14, 0.13, 0.24), 0.22 if l > -0.15 else 0.38)
func put_parts() -> void:
	parts.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["near"] < y["near"])
	for p: Dictionary in parts:
		var h0: PackedVector2Array = p["hull"]
		if h0.size() < 4: continue
		h0.remove_at(h0.size() - 1)
		var o0 := eye(p["mid"])
		var rel := PackedVector2Array()
		for q in h0: rel.append(q - o0)
		for out: PackedVector2Array in Geometry2D.offset_polygon(rel, p["line"], Geometry2D.JOIN_ROUND): flat(p["mid"], out, INK)
		for f: Array in p["faces"]:
			var q: Array = f[1]
			for k in range(1, q.size() - 1): tri(q[0], q[k], q[k + 1], f[2])
	parts.clear()
const RED := Color(0.86, 0.2, 0.15)
const CAP := Color(0.965, 0.955, 0.925)
const LOOK := {
	"classic": {"body": RED, "cap": CAP, "s": 0.92, "fat": 1.0, "tall": 1.0},
	"airport": {"body": Color(0.98, 0.79, 0.13), "cap": CAP, "s": 0.92, "fat": 1.0, "tall": 1.0},
	"lot": {"body": RED, "cap": CAP, "s": 0.92, "fat": 1.0, "tall": 1.0},
	"rush": {"body": Color(0.45, 0.62, 0.5), "cap": Color(0.93, 0.94, 0.89), "s": 0.92, "fat": 1.14, "tall": 0.8}}
## Local: x along the kerb, y towards the road, z up. `loose`: the piece that broke off (no foot).
func hydrant(style: String, tf0: Transform3D, loose := false) -> void:
	var l: Dictionary = LOOK[style]
	var s: float = l["s"]
	var f: float = l["fat"]
	var h: float = l["tall"]
	var b: Color = l["body"]
	var w: Color = l["cap"]
	var tf := tf0 * Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3.ZERO)
	var Z := Vector3(0, 0, 1)
	var up := 14.5 * h
	if not loose: turned(tf, Vector3.ZERO, Z, [[0.0, 5.9 * f], [1.9, 5.9 * f]], b)
	turned(tf, Vector3.ZERO, Z, [[1.9, 3.9 * f], [up, 3.9 * f]], b)
	turned(tf, Vector3.ZERO, Z, [[up, 5.6 * f], [up + 1.9, 5.6 * f]], b)
	turned(tf, Vector3.ZERO, Z, [[up + 1.9, 3.9 * f], [up + 3.9 * h, 3.4 * f], [up + 5.3 * h, 2.1 * f], [up + 5.8 * h, 1.2 * f]], w)
	turned(tf, Vector3.ZERO, Z, [[up + 5.8 * h, 1.3], [up + 7.6 * h, 1.3]], w, 0.6)
	var nz := up * 0.7
	for e: float in [-1.0, 1.0]:
		turned(tf, Vector3(0, 0, nz), Vector3(e, 0, 0), [[3.2 * f, 1.9], [7.0 * f, 1.9]], b, 0.75)
		turned(tf, Vector3(0, 0, nz), Vector3(e, 0, 0), [[7.0 * f, 2.6], [9.3 * f, 2.6]], w, 0.8)
	turned(tf, Vector3(0, 0, nz - 0.8), Vector3(0, 1, 0), [[3.0 * f, 2.6], [5.6 * f, 2.6]], b, 0.75)
	turned(tf, Vector3(0, 0, nz - 0.8), Vector3(0, 1, 0), [[5.6 * f, 3.3], [7.5 * f, 3.3]], w, 0.8)
	put_parts()
func stub(style: String, tf0: Transform3D) -> void:
	var l: Dictionary = LOOK[style]
	var tf := tf0 * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(l["s"])), Vector3.ZERO)
	var f: float = l["fat"]
	turned(tf, Vector3.ZERO, Vector3(0, 0, 1), [[0.0, 5.9 * f], [1.9, 5.9 * f]], l["body"])
	turned(tf, Vector3.ZERO, Vector3(0, 0, 1), [[1.9, 3.6 * f], [2.5, 3.6 * f]], INK.lightened(0.1), 0.4)
	put_parts()
func shade_on(p: Vector2, long: float, r: float) -> void:  # its shadow on the ground (down and to the right)
	var d := (across * 0.55 - away * 0.8).normalized() * long
	var q := PackedVector2Array()
	var sidev := d.orthogonal().normalized() * r
	var a := [p + sidev, p + d + sidev * 0.8, p + d * 1.08, p + d - sidev * 0.8, p - sidev]
	var c := Color(0.2, 0.2, 0.27, 0.2)
	for k in range(1, 4): tri(at3(a[0]), at3(a[k]), at3(a[k + 1]), c)
## what goes with it on some maps
func beside(style: String, tf: Transform3D) -> void:
	var Z := Vector3(0, 0, 1)
	if style == "airport":
		var o := Vector3(12.5, -2.0, 0)
		for k in 6: turned(tf, o, Z, [[k * 7.0, 1.15], [k * 7.0 + 7.0, 1.15]], Color(0.12, 0.3, 0.78) if k % 2 == 0 else Color(0.98, 0.98, 0.98), 0.6)
		put_parts()
	elif style == "lot":
		turned(tf, Vector3(-15.0, 0.5, 0), Z, [[0, 2.1], [10.5, 2.1], [11.6, 1.2]], Color(0.68, 0.71, 0.75), 0.8)
		put_parts()


# ---------------------------------------------------------------- water

## The water standing up out of the stump, drawing `wob` of it: all of them the same water, a little different in each.
func jet(wob: int) -> void:
	rng.seed = 41
	var own := RandomNumberGenerator.new()
	own.seed = 700 + wob
	var foot := Vector2.ZERO
	var core: Array = []
	var cw: Array = []
	var sw := own.randf_range(-1.6, 1.6)
	for k in 9:
		var t := k / 8.0
		core.append(at3(foot + across * (sw * t * t + sin(t * 7.0 + wob * TAU / FRAMES) * 0.7), 1.5 + t * TALL * 0.9))
		cw.append(lerpf(3.4, 5.4, t) + own.randf_range(-0.4, 0.6))
	var arcs: Array = []
	var n := 26
	for k in n:
		var a := (k + rng.randf_range(-0.35, 0.35) + own.randf_range(-0.1, 0.1)) * TAU / n
		var land := SPREAD * rng.randf_range(0.5, 1.12) * own.randf_range(0.94, 1.06)
		var z0 := TALL * rng.randf_range(0.72, 0.86)
		var peak := TALL * rng.randf_range(0.93, 1.08) * own.randf_range(0.985, 1.015) - z0
		var way := Vector2.from_angle(a)
		var x_end := 0.5 + sqrt(0.25 + z0 / (4.0 * peak))
		var from := rng.randf_range(0.0, 0.12)
		var to := x_end * rng.randf_range(0.42, 0.62) * own.randf_range(0.92, 1.08)
		var pts: Array = []
		var ws: Array = []
		for j in 8:
			var x := lerpf(from, to, j / 7.0)
			pts.append(at3(foot + way * (2.0 + land * x / x_end), maxf(0.0, z0 + 4.0 * peak * x * (1.0 - x))))
			ws.append(lerpf(3.0, 0.75, pow(j / 7.0, 0.8)) * own.randf_range(0.88, 1.12))
		arcs.append([near(pts[4]), pts, ws])
	arcs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in arcs:
		ribbon(e[1], e[2], EDGE, 0.8)
	ribbon(core, cw, EDGE, 0.95)
	for e: Array in arcs:
		ribbon(e[1], e[2], WASH)
	ribbon(core, cw, WASH)
	for e: Array in arcs:  # lit from the left
		var hi: Array = []
		for q: Vector3 in e[1]:
			hi.append(off(q, Vector2(-0.45, 0.35)))
		ribbon(hi, (e[2] as Array).map(func(w: float) -> float: return maxf(0.25, w * 0.62)), WHITE if near(e[1][4]) > near(at3(foot, TALL * 0.8)) else PALE)
	var hi: Array = []
	for q: Vector3 in core:
		hi.append(off(q, Vector2(-1.1, 0.0)))
	ribbon(hi, cw.map(func(w: float) -> float: return w * 0.62), WHITE)
	for j in 7:  # the water's own lines, running up
		var x0 := own.randf_range(-2.6, 3.6)
		var a := own.randf_range(0.05, 0.6)
		var b := a + own.randf_range(0.12, 0.35)
		var ln: Array = []
		for i in 5:
			var t := lerpf(a, minf(b, 0.95), i / 4.0)
			ln.append(at3(foot + across * (x0 * lerpf(0.8, 1.2, t) + sw * t * t), 1.5 + t * TALL * 0.9))
		ribbon(ln, [0.15, 0.38, 0.42, 0.3, 0.12], LINE)
	var foam: Array = []  # at its foot it boils
	for j in 11:
		var a := j * TAU / 11.0 + own.randf_range(-0.2, 0.2)
		foam.append([at3(foot + Vector2.from_angle(a) * own.randf_range(4.0, 6.5), own.randf_range(0.5, 2.2)), own.randf_range(1.5, 2.7)])
	for q: Array in foam:
		dot_(q[0], float(q[1]) + 0.75, EDGE)
	for q: Array in foam:
		dot_(q[0], q[1], WASH)
	for q: Array in foam:
		dot_(off(q[0], Vector2(-0.35, 0.5)), float(q[1]) * 0.75, WHITE)
	dot_(at3(foot, 1.5), 4.2, WHITE)


## The drops falling out of it, and the small rings where they land: each corner is only its place in its own drop, and CUSTOM0 says
## where that one falls (hydrants.gd JET moves them). [which way + 10 x the size there, how far out, from what height, how far on it is at the start]
func drops() -> void:
	rng.seed = 907
	var many := 18
	for k in many:
		var x := [(k + rng.randf_range(-0.4, 0.4)) * TAU / many, SPREAD * rng.randf_range(0.55, 1.12), -1.0, rng.randf()]
		var r := rng.randf_range(1.6, 3.4)
		var ring: Array = []
		var from := rng.randf() * TAU
		for j in 9:
			ring.append(at3(Vector2.from_angle(from + j * 0.62) * r))
		ribbon(ring, [0.15, 0.3, 0.42, 0.42, 0.42, 0.42, 0.35, 0.25, 0.1], LINE.lerp(EDGE, 0.35), 0.0, false)
		_say(x)
	for k in 110:
		var x := [rng.randf() * TAU, SPREAD * rng.randf_range(0.5, 1.12), TALL * rng.randf_range(0.8, 0.98), rng.randf()]
		var r := rng.randf_range(0.42, 0.98)
		for e: Array in [[r + 0.36, LINE.lerp(EDGE, 0.4), 2.3], [r, PALE, 2.5]]:
			for j in range(1, 5):
				for q: int in [0, j, j + 1]:
					P.append(Vector2.from_angle(q * TAU / 6.0) * Vector2(float(e[0]), float(e[0]) * float(e[2])))
					C.append(e[1])
					U.append(Vector2.ZERO)
		_say(x)


func _say(x: Array) -> void:
	while X.size() < P.size() * 4:
		X.append_array(x)


## Water thrown up: threads that follow the way they fly, lumps of it and drops, each one falling by itself (hydrants.gd MOVE_BURST works out
## where it is). A corner is only [half its width there, how far back along the thread, 0 the head .. 1 its end]; CUSTOM0 says how that one flies:
## [which way, how fast out, how fast up, how many s long], and UV.y how many s late it starts. `crown`: all round, as a hydrant breaks;
## else low and to both sides, as a wheel throws it (the car heads along x).
func burst(crown: bool) -> void:
	rng.seed = 311 if crown else 97
	var all: Array = []  # [[way, out, up, long], width, late]
	var n := 34 if crown else 13
	for k in n:  # threads
		if crown:
			var high := rng.randf()
			all.append([[(k + rng.randf_range(-0.4, 0.4)) * TAU / n, lerpf(430.0, 130.0, high) * rng.randf_range(0.8, 1.2), lerpf(120.0, 370.0, high), rng.randf_range(0.06, 0.13)], rng.randf_range(2.8, 5.6), rng.randf_range(0.0, 0.05)])
		else:
			var a := (1.0 if k % 2 == 0 else -1.0) * rng.randf_range(0.9, 2.1)
			all.append([[a, rng.randf_range(150.0, 360.0), rng.randf_range(55.0, 130.0), rng.randf_range(0.05, 0.1)], rng.randf_range(2.6, 4.8), rng.randf_range(0.0, 0.05)])
	for k in (18 if crown else 0):  # lumps, low down: they join up to one splash
		all.append([[rng.randf() * TAU, rng.randf_range(60.0, 260.0), rng.randf_range(80.0, 200.0), rng.randf_range(0.03, 0.05)], rng.randf_range(6.5, 11.5), rng.randf_range(0.0, 0.05)])
	for k in (64 if crown else 16):  # drops
		var a := rng.randf() * TAU if crown else (1.0 if k % 2 == 0 else -1.0) * rng.randf_range(0.7, 2.3)
		all.append([[a, rng.randf_range(100.0, 520.0) if crown else rng.randf_range(150.0, 420.0), rng.randf_range(110.0, 350.0) if crown else rng.randf_range(60.0, 160.0), 0.014], rng.randf_range(1.1, 2.3) if crown else rng.randf_range(1.0, 1.9), rng.randf_range(0.0, 0.14)])
	for layer: Array in [[EDGE, 0.85, 1.0], [WASH, 0.0, 1.0], [WHITE, 0.0, 0.58]]:
		for e: Array in all:
			var last: Array = []
			var cuts := [[-0.12, 0.35], [0.0, 0.85], [0.14, 1.0], [0.45, 0.8], [0.75, 0.5], [1.0, 0.16]] if float(e[1]) > 1.8 else [[-0.3, 0.3], [0.1, 1.0], [0.6, 0.75], [1.0, 0.15]]
			for c: Array in cuts:
				var w := float(e[1]) * float(c[1]) * float(layer[2]) + float(layer[1])
				var now := [Vector2(w, c[0]), Vector2(-w, c[0])]
				if not last.is_empty():
					for q: Vector2 in [last[0], now[0], now[1], last[0], now[1], last[1]]:
						P.append(q)
						C.append(layer[0])
						U.append(Vector2(0.0, e[2]))
				last = now
			_say(e[0])


# ---------------------------------------------------------------- the puddle's picture

func _hash(x: int, y: int) -> float:
	var n := (((x + 30000) * 1597334677) & 0xffffffff) ^ (((y + 30000) * 3812015801) & 0xffffffff)
	n = ((n ^ (n >> 15)) * 2654435769) & 0xffffffff
	n ^= n >> 13
	return float(n & 65535) / 65535.0


func _noise(p: Vector2) -> float:
	var x := floori(p.x)
	var y := floori(p.y)
	var f := p - Vector2(x, y)
	f = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	return lerpf(lerpf(_hash(x, y), _hash(x + 1, y), f.x), lerpf(_hash(x, y + 1), _hash(x + 1, y + 1), f.x), f.y)


func _fbm(p: Vector2) -> float:
	return _noise(p) * 0.55 + _noise(p * 2.1 + Vector2(7.3, 7.3)) * 0.28 + _noise(p * 4.3 + Vector2(1.7, 1.7)) * 0.17


## Single wet spots: the highest where one's middle is, and higher the earlier it falls.
func _spots(p: Vector2, size: float, many: float) -> float:
	var most := 0.0
	var cx := floori(p.x / size)
	var cy := floori(p.y / size)
	for i in range(-1, 2):
		for j in range(-1, 2):
			var a := cx + i
			var b := cy + j
			var late := _hash(a + 91, b + 91) / many
			if late > 1.0:
				continue
			var at := (Vector2(a, b) + Vector2(_hash(a + 13, b + 13), _hash(a + 47, b + 47))) * size
			var rad := size * lerpf(0.18, 0.5, _hash(a + 71, b + 71))
			most = maxf(most, (1.0 - smoothstep(rad * 0.6, rad * 1.15, p.distance_to(at))) * (1.0 - 0.7 * late))
	return most


## For each px of ground: how far the water has come when it gets there, on the road (R) and on the pavement (G); how far from the
## stump it is for the wet mark (B); and the single wet spots (A). x along the kerb and downhill, y out over the road.
func _field(seedy: float) -> Image:
	var data := PackedByteArray()
	data.resize(FIELD.x * FIELD.y * 4)
	var s1 := Vector2(seedy, seedy)
	for j in FIELD.y:
		for i in FIELD.x:
			var p := Vector2(i + 0.5, j + 0.5) - FIELD_O
			var x := p.x
			var y := p.y
			var gut := exp(-maxf(y, 0.0) * maxf(y, 0.0) / 420.0)  # the gutter: it runs along the kerb
			var along := 1.0 / (1.42 + 0.95 * gut) if x > 0.0 else 1.0 / (0.78 + 0.35 * gut)
			var n := _noise(p / 31.0 + s1) * 0.7 + _noise(p / 58.0 - s1 * 2.0) * 0.3 - 0.5
			var f := _noise(p / 14.0 - s1) - 0.5
			var road := Vector2(x * along, y * 1.06).length() * (1.0 + (n * 0.68 + f * 0.17) * (1.0 - 0.6 * gut * smoothstep(20.0, 70.0, absf(x))))
			var s := p + Vector2(0.0, STUMP)
			var pave := minf(s.length() * (1.0 + n * 0.7 + f * 0.5) * 3.2, absf(x) * (1.0 + n + f * 0.8) * 5.0 + (1e4 if y < -STUMP else 0.0))
			var t := smoothstep(-1.0, STUMP, s.y)
			var r := Vector2(x / lerpf(1.22 if x > 0.0 else 1.0, 1.95 if x > 0.0 else 1.5, t), s.y).length() * (1.0 + (_fbm(p / 23.0 + s1 * 3.0) - 0.5) * 0.75)
			var spot := maxf(_spots(p, 6.5, 0.9), _spots(p + Vector2(31.0, 31.0), 3.6, 0.6)) * (1.0 - smoothstep(SPREAD * 0.8, SPREAD * 1.75, r))
			var k := (j * FIELD.x + i) * 4
			data[k] = clampi(roundi(road / 128.0 * 255.0), 0, 255)
			data[k + 1] = clampi(roundi(pave / 128.0 * 255.0), 0, 255)
			data[k + 2] = clampi(roundi(r / 128.0 * 255.0), 0, 255)
			data[k + 3] = clampi(roundi(spot * 255.0), 0, 255)
	return Image.create_from_data(FIELD.x, FIELD.y, false, Image.FORMAT_RGBA8, data)
