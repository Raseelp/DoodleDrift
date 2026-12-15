extends SceneTree
## Builds one of the game's own cars from scratch, drawn in the page's ink-and-watercolour look, and saves it like
## the packed models (cars/models/<id>.scn: a Node3D with one MeshInstance3D, front +x, wheels on y = 0, metres,
## "anchors" meta), so tools/render_cars.gd can draw its 64-angle sheet.
## The body is lofted from cross-sections along its length: a plan outline (rounded at nose and tail), the deck
## line (bonnet, boot), the roof line, and wheel arches cut out of the sides. The glass, lamps, panel lines and
## wheels are added on top, and a slightly larger copy turned inside out gives the ink outline.
## args: <design id> <out .scn>

const INK := Color(0.15, 0.15, 0.19)
const PAINT := 0
const GLASS := 1
const TRIM := 2
const LINE := 3
const METAL := 4
const FLAT := 5

## The designs. Lengths in metres; x along the car (+ front), y up.
const DESIGNS := {
	# a 90s Japanese coupé: long bonnet, short boot with a wing, slim lamps, five-spoke wheels
	"kaze": {
		"len": 4.5, "wid": 1.76, "paint": Color(0.15, 0.42, 0.5), "fa": 1.335, "ra": -1.29, "wheel_r": 0.33, "track": 0.76,
		"stripe": Color(0.95, 0.9, 0.78), "swoosh": Color(0.94, 0.42, 0.3), "rim": Color(0.78, 0.62, 0.36), "number": "7",
		"nose_p": 4.5, "tail_p": 7.0,
		"deck": [[-2.25, 0.8], [-2.12, 0.92], [-1.6, 0.94], [-1.25, 0.93], [0.55, 0.85], [1.5, 0.77], [2.05, 0.66], [2.25, 0.52]],
		"roof": [[-1.3, 0.93], [-0.85, 1.24], [-0.25, 1.29], [0.55, 0.86]],
		"wing": true,
	},
}

var d: Dictionary
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var kinds := PackedVector2Array()
var cabin: Array = []  # (its lines, drawn with the others)
var r := RandomNumberGenerator.new()


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	d = DESIGNS[a[0]]
	r.seed = 7
	_body()
	_greenhouse()
	_wheels()
	_bits()
	var outlined := verts.size()
	_lines()
	_lamps()
	_details()
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = kinds
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://cars/ink_car.gdshader")
	if d.has("stripe"):
		mat.set_shader_parameter("livery", true)
		mat.set_shader_parameter("stripe_col", d["stripe"])
		mat.set_shader_parameter("swoosh_col", d["swoosh"])
	am.surface_set_material(0, mat)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _hull(outlined, 0.026))
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.albedo_color = INK
	om.cull_mode = BaseMaterial3D.CULL_FRONT
	am.surface_set_material(1, om)
	var mi := MeshInstance3D.new()
	mi.name = "Car"
	mi.mesh = am
	var top := Node3D.new()
	top.name = String(a[1].get_file().get_basename())
	top.add_child(mi)
	mi.owner = top
	var wr: float = d["wheel_r"]
	top.set_meta("anchors", {
		"wheel": Vector3(d["fa"], wr, d["track"] + 0.1), "bonnet": Vector3(1.0, _deck(1.0), 0.0), "roof": Vector3(-0.5, _roof(-0.5), 0.0),
		"nose": Vector3(d["len"] * 0.5, 0.45, 0.0), "lamp": Vector3(d["len"] * 0.5 - 0.08, 0.6, 0.6)})
	var ps := PackedScene.new()
	ps.pack(top)
	var err := ResourceSaver.save(ps, a[1], ResourceSaver.FLAG_COMPRESS)
	print("DONE ", a[1], " err=", err, " tris=", verts.size() / 3, " aabb=", am.get_aabb())
	quit()


# --- the shape ---

func _curve(keys: Array, x: float) -> float:
	if x <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if x <= keys[i][0]:
			var t := (x - float(keys[i - 1][0])) / (float(keys[i][0]) - float(keys[i - 1][0]))
			return lerpf(keys[i - 1][1], keys[i][1], t * t * (3.0 - 2.0 * t))
	return keys[-1][1]


func _deck(x: float) -> float:
	return _curve(d["deck"], x)


func _roof(x: float) -> float:
	return _curve(d["roof"], x)


## Half the car's width at x: rounded off at the nose and tail, a little wider over the wheels.
func _w(x: float) -> float:
	var half: float = d["len"] * 0.5
	var t := clampf(absf(x) / half, 0.0, 1.0)
	var p: float = d["nose_p"] if x > 0.0 else d["tail_p"]
	var w: float = d["wid"] * 0.5 * pow(maxf(0.0, 1.0 - pow(t, p)), 1.0 / p)
	for ax: float in [d["fa"], d["ra"]]:
		w *= 1.0 + 0.05 * exp(-pow((x - ax) / 0.42, 2.0))  # (the wings flared over the wheels)
	return w


## Where the side ends at the bottom: the sill, or the arch over a wheel.
func _bottom(x: float) -> float:
	var y := 0.2
	var wr: float = d["wheel_r"]
	for ax: float in [d["fa"], d["ra"]]:
		var dx := x - ax
		var ar := wr + 0.07
		if absf(dx) < ar:
			y = maxf(y, wr + sqrt(ar * ar - dx * dx))
	return y


## The body's cross-section at x, one side (z >= 0), from the middle underneath round to the middle on top.
func _section(x: float) -> Array:
	var w := _w(x)
	var top := _deck(x)
	var b := _bottom(x)
	var low := maxf(b + 0.05, top - 0.15)
	return [Vector3(x, 0.2, 0.0), Vector3(x, b, w * 0.9), Vector3(x, b + 0.03, w * 0.97), Vector3(x, low, w),
		Vector3(x, top - 0.05, w * 0.97), Vector3(x, top - 0.012, w * 0.84), Vector3(x, top, 0.0)]


func _body() -> void:
	var half: float = d["len"] * 0.5
	var n := 96
	var last: Array = []
	for i in n + 1:
		var x := lerpf(-half, half, float(i) / n)
		var now := _section(x)
		if i > 0:
			for k in now.size() - 1:
				var kind := TRIM if k == 0 else PAINT
				var col: Color = Color(0.22, 0.22, 0.25) if k == 0 else d["paint"]
				for e: float in [1.0, -1.0]:
					_quad(_m(last[k], e), _m(now[k], e), _m(now[k + 1], e), _m(last[k + 1], e), col, kind, Vector3(x, 0.55, 0.0))
		last = now


func _m(p: Vector3, e: float) -> Vector3:
	return Vector3(p.x, p.y, p.z * e)


## The cabin on top: the windscreen, roof and rear window, with the side glass between the pillars.
func _greenhouse() -> void:
	var x0: float = d["roof"][0][0]
	var x1: float = d["roof"][-1][0]
	var n := 40
	var last: Array = []
	var edges := [[], [], [], []]  # the cabin's lines: along its foot and along the roof's edge, each side
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		var w := _w(x)
		var yb := _deck(x) - 0.03
		var yr := maxf(_roof(x), yb)
		var yt := yb + (yr - yb) * 0.86
		var now := [Vector3(x, yb, w * 0.93), Vector3(x, yt, w * 0.68), Vector3(x, yr - 0.008, w * 0.36), Vector3(x, yr, 0.0)]
		for e in 2:
			var f := 1.0 if e == 0 else -1.0
			edges[e].append(_m(now[0], f) + Vector3(0, 0.004, 0.006 * f))
			edges[e + 2].append(_m(now[1], f) + Vector3(0, 0.006, 0.004 * f))
		if i > 0:
			var xm := x - (x1 - x0) / n * 0.5
			for k in 3:
				for e: float in [1.0, -1.0]:
					var glass := false
					if k == 0:  # the side windows, the B pillar dark between them
						glass = xm > -1.08 and xm < 0.36 and absf(xm + 0.35) > 0.04
						var kind := GLASS if glass else (TRIM if absf(xm + 0.35) <= 0.04 else PAINT)
						var col: Color = Color(0.2, 0.25, 0.33) if glass else (Color(0.2, 0.2, 0.23) if kind == TRIM else d["paint"])
						_quad(_m(last[k], e), _m(now[k], e), _m(now[k + 1], e), _m(last[k + 1], e), col, kind, Vector3(x, 0.6, 0.0))
						continue
					var flat := _roof(xm) > _roof(-0.25) - 0.04  # the roof itself
					glass = not flat
					_quad(_m(last[k], e), _m(now[k], e), _m(now[k + 1], e), _m(last[k + 1], e),
						Color(0.2, 0.25, 0.33) if glass else d["paint"], GLASS if glass else PAINT, Vector3(x, 0.6, 0.0))
		last = now
	cabin = edges


func _wheels() -> void:
	var wr: float = d["wheel_r"]
	var tr: float = d["track"]
	var rim: Color = d.get("rim", Color(0.78, 0.78, 0.8))
	var tyre := Color(0.2, 0.2, 0.23)
	for ax: float in [d["fa"], d["ra"]]:
		for e: float in [1.0, -1.0]:
			var c := Vector3(ax, wr, tr * e)
			var segs := 26
			var hw := 0.11
			var o := c + Vector3(0, 0, hw * e)
			var z := Vector3(0, 0, e)
			var ring := func(p: Vector3, r0: float, r1: float, col: Color, kind: int, a0 := 0.0, a1 := TAU, n := segs) -> void:
				for s in n:
					var t0 := lerpf(a0, a1, float(s) / n)
					var t1 := lerpf(a0, a1, float(s + 1) / n)
					var u0 := Vector3(cos(t0), sin(t0), 0.0)
					var u1 := Vector3(cos(t1), sin(t1), 0.0)
					if r0 <= 0.0:
						_tri(p, p + u0 * r1, p + u1 * r1, col, kind, z, true)
					else:
						_quad(p + u0 * r0, p + u1 * r0, p + u1 * r1, p + u0 * r1, col, kind, z, true)
			for s in segs:  # the tread
				var a0 := TAU * s / segs
				var a1 := TAU * (s + 1) / segs
				var p0 := Vector3(cos(a0) * wr, sin(a0) * wr, 0.0)
				var p1 := Vector3(cos(a1) * wr, sin(a1) * wr, 0.0)
				_quad(c + p0 + Vector3(0, 0, -hw), c + p1 + Vector3(0, 0, -hw), c + p1 + Vector3(0, 0, hw), c + p0 + Vector3(0, 0, hw), tyre, TRIM, c)
			ring.call(o, 0.7 * wr, wr, tyre, TRIM)  # the sidewall
			ring.call(o + z * 0.003, 0.0, 0.7 * wr, Color(0.13, 0.13, 0.16), TRIM)  # the dark inside of the rim
			ring.call(o + z * 0.005, 0.25 * wr, 0.62 * wr, Color(0.8, 0.22, 0.2), METAL, 0.5, 1.5, 8)  # the brake calliper behind the spokes
			ring.call(o + z * 0.009, 0.64 * wr, 0.71 * wr, rim, METAL)  # the rim's lip
			for sp in 5:  # five spokes, wide at the hub
				var a := TAU * sp / 5.0 + 0.2
				var u := Vector3(cos(a), sin(a), 0.0)
				var v := Vector3(-sin(a), cos(a), 0.0)
				var g := o + z * 0.012
				_quad(g + u * wr * 0.14 - v * wr * 0.1, g + u * wr * 0.66 - v * wr * 0.045, g + u * wr * 0.66 + v * wr * 0.045, g + u * wr * 0.14 + v * wr * 0.1, rim, METAL, z, true)
			ring.call(o + z * 0.015, 0.0, 0.17 * wr, rim.lightened(0.15), METAL, 0.0, TAU, 10)  # the hub
			for k in 3:  # ink: round the tyre, the rim, the hub
				var rr := [wr, 0.71 * wr, 0.17 * wr][k] as float
				var pts := []
				for q in 15:
					var t := TAU * q / 14.0 + r.randf_range(0.0, 0.3)
					pts.append(o + z * 0.018 + Vector3(cos(t), sin(t), 0.0) * rr)
				_stroke(pts, z, 0.012 if k == 0 else 0.009)


## Mirrors on their stalks, the wing on posts with end plates, the exhaust.
func _bits() -> void:
	var dark := Color(0.2, 0.2, 0.23)
	for e: float in [1.0, -1.0]:
		var c := Vector3(0.4, _deck(0.4) + 0.1, (_w(0.4) + 0.08) * e)
		_box(c, Vector3(0.06, 0.045, 0.06), d["paint"], PAINT)
		_box(c + Vector3(0.02, -0.04, -0.06 * e), Vector3(0.02, 0.012, 0.04), dark, TRIM)
	if d.get("wing", false):
		var x: float = -d["len"] * 0.5 + 0.2
		var y := _deck(x) + 0.17
		for e: float in [1.0, -1.0]:
			_box(Vector3(x + 0.01, y - 0.085, 0.52 * e), Vector3(0.035, 0.085, 0.012), dark, TRIM)
			_box(Vector3(x, y + 0.01, (_w(x) * 0.95) * e), Vector3(0.11, 0.06, 0.008), dark, TRIM)
		_box(Vector3(x, y, 0.0), Vector3(0.1, 0.012, _w(x) * 0.95), d["paint"], PAINT)
		_box(Vector3(x - 0.09, y + 0.02, 0.0), Vector3(0.012, 0.01, _w(x) * 0.95), dark, TRIM)  # its gurney flap
	_box(Vector3(-d["len"] * 0.5 - 0.02, 0.24, 0.5), Vector3(0.05, 0.035, 0.035), Color(0.72, 0.7, 0.68), METAL)


func _box(c: Vector3, h: Vector3, col: Color, kind: int) -> void:
	var p := []
	for k in 8:
		p.append(c + Vector3(h.x * (1 if k & 1 else -1), h.y * (1 if k & 2 else -1), h.z * (1 if k & 4 else -1)))
	for f: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		_quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], col, kind, c)


# --- the drawing on top: panel lines and lamps ---

## The body's surface on the side at (x, y), just proud of it.
func _side(x: float, y: float, e: float, off := 0.006) -> Vector3:
	return Vector3(x, y, (_w(x) * (0.97 if y < 0.35 else 1.0) + off) * e)


## The front (+1) or back (-1) face at height y and across z.
func _end(z: float, y: float, e: float) -> Vector3:
	var half: float = d["len"] * 0.5
	var p: float = d["nose_p"] if e > 0.0 else d["tail_p"]
	var t := clampf(absf(z) / (d["wid"] * 0.5), 0.0, 0.999)
	return Vector3(e * (half * pow(1.0 - pow(t, p), 1.0 / p) + 0.006), y, z)


func _top(x: float, z: float) -> Vector3:
	var w := _w(x)
	return Vector3(x, _deck(x) - 0.012 * absf(z) / (w * 0.84) + 0.006, z)


## A pen line along the points, on a surface facing `out`: a little wobble, thicker in the middle, running on a
## touch past its ends.
func _stroke(pts: Array, out: Vector3, wid: float) -> void:
	var fine: Array = []
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var m := maxi(1, ceili(a.distance_to(b) / 0.05))
		for q in m:
			fine.append(a.lerp(b, float(q) / m))
	fine.append(pts[-1])
	var n := fine.size()
	if n < 2:
		return
	fine[0] = (fine[0] as Vector3) + ((fine[0] as Vector3) - fine[1]).normalized() * r.randf_range(0.0, 0.02)
	fine[n - 1] = (fine[n - 1] as Vector3) + ((fine[n - 1] as Vector3) - fine[n - 2]).normalized() * r.randf_range(0.0, 0.02)
	var wob := 0.0
	var pa := Vector3.ZERO
	var pb := Vector3.ZERO
	for i in n:
		var t := float(i) / (n - 1)
		var tan: Vector3 = ((fine[mini(n - 1, i + 1)] as Vector3) - fine[maxi(0, i - 1)]).normalized()
		var sd := out.cross(tan).normalized()
		wob = clampf(wob + r.randf_range(-0.0015, 0.0015), -0.004, 0.004)
		var w := wid * 0.5 * (0.4 + 0.6 * sin(PI * t)) * r.randf_range(0.85, 1.15)
		var c: Vector3 = (fine[i] as Vector3) + sd * wob
		if i > 0:
			_quad(pa, c - sd * w, c + sd * w, pb, INK, LINE, out, true)
		pa = c - sd * w
		pb = c + sd * w


func _lines() -> void:
	var half: float = d["len"] * 0.5
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0, e)
		for dx: float in [0.36, -0.62]:  # the door's front and back edges
			var pts := []
			for k in 6:
				pts.append(_side(dx, lerpf(_bottom(dx) + 0.04, _deck(dx) - 0.07, k / 5.0), e))
			_stroke(pts, out, 0.014)
		_stroke([_side(-0.4, 0.71, e), _side(-0.52, 0.71, e)], out, 0.025)  # its handle
		var sill := []
		for k in 9:
			var x := lerpf(d["ra"] + 0.42, d["fa"] - 0.42, k / 8.0)
			sill.append(_side(x, 0.3, e))
		_stroke(sill, out, 0.012)
		var hood := []  # the bonnet's and the boot's edges
		for k in 8:
			var x := lerpf(0.58, half - 0.22, k / 7.0)
			hood.append(_top(x, _w(x) * 0.78 * e))
		_stroke(hood, Vector3.UP, 0.012)
		var boot := []
		for k in 5:
			var x := lerpf(-1.32, -half + 0.14, k / 4.0)
			boot.append(_top(x, _w(x) * 0.8 * e))
		_stroke(boot, Vector3.UP, 0.012)
		var bump := []  # where the bumpers meet the wings
		for k in 6:
			bump.append(_end(k * 0.14 * e, 0.42, 1.0))
		_stroke(bump, Vector3.RIGHT, 0.012)
		var rb := []
		for k in 6:
			rb.append(_end(k * 0.14 * e, 0.52, -1.0))
		_stroke(rb, Vector3.LEFT, 0.012)
	for k in 4:
		_stroke(cabin[k], Vector3(0, 0.6, 1.0 if k % 2 == 0 else -1.0).normalized(), 0.013)
	var across := []
	for k in 9:
		across.append(_top(-1.32, lerpf(-1.0, 1.0, k / 8.0) * _w(-1.32) * 0.8))
	_stroke(across, Vector3.UP, 0.012)


func _lamps() -> void:
	for e: float in [1.0, -1.0]:
		var hz := [0.44, 0.8]  # the headlights: long and slim, swept round the corners
		var a := _end(hz[0] * e, 0.5, 1.0)
		var b := _end(hz[1] * e, 0.52, 1.0)
		_quad(a, b, b + Vector3(-0.07, 0.06, 0), a + Vector3(-0.04, 0.05, 0), Color(1.0, 0.95, 0.78), FLAT, Vector3(1, 0.3, 0), true)
		_stroke([a, b, b + Vector3(-0.07, 0.06, 0), a + Vector3(-0.04, 0.05, 0), a], Vector3(1, 0.3, 0), 0.01)
		var ta := _end(0.42 * e, 0.66, -1.0)  # the tail lights: a red band
		var tb := _end(0.82 * e, 0.66, -1.0)
		_quad(ta, tb, tb + Vector3(0, 0.1, 0), ta + Vector3(0, 0.1, 0), Color(0.86, 0.24, 0.2), FLAT, Vector3(-1, 0, 0), true)
		_stroke([ta, tb, tb + Vector3(0, 0.1, 0), ta + Vector3(0, 0.1, 0), ta], Vector3(-1, 0, 0), 0.01)
	var g0 := _end(-0.38, 0.28, 1.0)  # the intake: wide and low
	var g1 := _end(0.38, 0.28, 1.0)
	_quad(g0, g1, g1 + Vector3(0, 0.09, 0), g0 + Vector3(0, 0.09, 0), Color(0.18, 0.18, 0.21), FLAT, Vector3(1, 0, 0), true)
	_stroke([g0, g1, g1 + Vector3(0, 0.09, 0), g0 + Vector3(0, 0.09, 0), g0], Vector3.RIGHT, 0.01)
	var p0 := _end(-0.22, 0.48, -1.0)  # the number plate
	var p1 := _end(0.22, 0.48, -1.0)
	_quad(p0, p1, p1 + Vector3(0, 0.11, 0), p0 + Vector3(0, 0.11, 0), Color(0.95, 0.93, 0.86), FLAT, Vector3(-1, 0, 0), true)


## The extras that make it this car: vents in the bonnet, a lip under the nose, skirts along the sills, the race
## number in a roundel on each door.
func _details() -> void:
	var dark := Color(0.17, 0.17, 0.2)
	for f: float in [1.0, -1.0]:  # the bonnet's vents
		var q := [_top(1.05, 0.1 * f), _top(1.42, 0.12 * f), _top(1.42, 0.33 * f), _top(1.05, 0.3 * f)]
		for k in 4:
			q[k] = (q[k] as Vector3) + Vector3(0, 0.002, 0)
		_quad(q[0], q[1], q[2], q[3], dark, FLAT, Vector3.UP, true)
		for k in 3:
			var t := (k + 1) / 4.0
			var a: Vector3 = (q[0] as Vector3).lerp(q[1], t) + Vector3(0, 0.003, 0)
			var b: Vector3 = (q[3] as Vector3).lerp(q[2], t) + Vector3(0, 0.003, 0)
			_quad(a - Vector3(0.008, 0, 0), b - Vector3(0.008, 0, 0), b + Vector3(0.008, 0, 0), a + Vector3(0.008, 0, 0), Color(0.42, 0.42, 0.46), FLAT, Vector3.UP, true)
		_stroke([q[0], q[1], q[2], q[3], q[0]], Vector3.UP, 0.011)
	var lip := []  # the lip under the nose
	for k in 13:
		var zz := lerpf(-0.78, 0.78, k / 12.0)
		lip.append(_end(zz, 0.2, 1.0) + Vector3(0.05, 0, 0))
	for k in 12:
		var a: Vector3 = lip[k]
		var b: Vector3 = lip[k + 1]
		_quad(a, b, b - Vector3(0.07, 0, 0), a - Vector3(0.07, 0, 0), dark, TRIM, Vector3.UP, true)
		_quad(a, b, b - Vector3(0, 0.035, 0), a - Vector3(0, 0.035, 0), dark, TRIM, Vector3.RIGHT, true)
	_stroke(lip, Vector3.UP, 0.01)
	var num: String = d.get("number", "")
	for e: float in [1.0, -1.0]:
		var z := Vector3(0, 0, e)
		var x0: float = d["ra"] + 0.45
		var x1: float = d["fa"] - 0.45
		var sk := []
		for k in 9:
			var x := lerpf(x0, x1, k / 8.0)
			sk.append([_side(x, 0.19, e, 0.03), _side(x, 0.27, e, 0.03)])
		for k in 8:
			_quad(sk[k][0], sk[k + 1][0], sk[k + 1][1], sk[k][1], dark, TRIM, z, true)
		_stroke(sk.map(func(p: Array) -> Vector3: return p[1]), z, 0.01)
		if num == "":
			continue
		var cx := -0.12  # the roundel: a paper-white disc, inked round, the number drawn in it
		var cy := 0.55
		var rr := 0.17
		var ring := []
		for q in 19:
			var t := TAU * q / 18.0
			ring.append(_side(cx + cos(t) * rr, cy + sin(t) * rr, e, 0.012))
		for q in 18:
			_tri(_side(cx, cy, e, 0.012), ring[q], ring[q + 1], Color(0.97, 0.95, 0.9), FLAT, z, true)
		_stroke(ring, z, 0.012)
		var u := e  # (the number reads the right way round from either side)
		_stroke([_side(cx - 0.06 * u, cy + 0.075, e, 0.016), _side(cx + 0.065 * u, cy + 0.08, e, 0.016), _side(cx - 0.015 * u, cy - 0.085, e, 0.016)], z, 0.022)
		_stroke([_side(cx - 0.035 * u, cy, e, 0.016), _side(cx + 0.04 * u, cy, e, 0.016)], z, 0.016)


# --- triangles ---

## A quad (two triangles) facing away from `from`, a point inside the part, or along `from` when `dir`. Wound so
## its front is the outside.
func _quad(a: Vector3, b: Vector3, c: Vector3, dd: Vector3, col: Color, kind: int, from: Vector3, dir := false) -> void:
	_tri(a, b, c, col, kind, from, dir)
	_tri(a, c, dd, col, kind, from, dir)


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, kind: int, from: Vector3, dir := false) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var mid := (a + b + c) / 3.0
	var out := from if dir else mid - from
	if n.dot(out) < 0.0:
		n = -n
		var t := b
		b = c
		c = t
	for p: Vector3 in [a, c, b]:  # (Godot's front faces wind clockwise)
		verts.append(p)
		norms.append(n)
		cols.append(col)
		kinds.append(Vector2(kind, 0))


## The outline: every triangle so far, pushed out along the smoothed normals and drawn from inside only.
func _hull(upto: int, grow: float) -> Array:
	var sm := {}
	for i in upto:
		var key := Vector3i((verts[i] * 400.0).round())
		sm[key] = (sm.get(key, Vector3.ZERO) as Vector3) + norms[i]
	var v := PackedVector3Array()
	for i in upto:
		var nn: Vector3 = sm[Vector3i((verts[i] * 400.0).round())]
		var p := verts[i]
		v.append(p + nn.normalized() * grow * (1.0 + 0.4 * sin(p.x * 6.0 + p.z * 3.0) * sin(p.y * 5.0 + p.x * 2.0)))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	return arr
