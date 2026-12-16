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
	# the Kaze as it will be: a long tail, round arches, a drop of glass for a cabin, fins; "kaze" is wind, and it's
	# tearing the paint off towards the back in the flecks it leaves on the road
	"gale": {
		"gale": true,
		"len": 4.8, "wid": 1.9, "paint": Color(0.13, 0.44, 0.52), "fa": 1.4, "ra": -1.3, "wheel_r": 0.345, "track": 0.825,
		"cream": Color(0.95, 0.9, 0.78), "dusk": Color(0.94, 0.42, 0.3), "rim": Color(0.93, 0.88, 0.77),
		"deck": [[-2.4, 0.87], [-2.1, 0.84], [-1.3, 0.85], [-0.4, 0.8], [0.6, 0.78], [1.2, 0.755], [1.8, 0.67], [2.4, 0.54]],
		"roof": [[-2.1, 0.8], [-1.5, 0.97], [-0.85, 1.14], [-0.3, 1.21], [0.08, 1.18], [0.5, 1.0], [0.95, 0.74]],
	},
	# an electric wagon, heavy and quiet: "nishiki" is the brocade the prized koi are named for, and like them it's made to
	# be looked at from above: white, with patches of red and of ink, scales down its back, a forked tail
	"nishiki": {
		"koi": true,
		"len": 4.8, "wid": 2.0, "paint": Color(0.95, 0.94, 0.92), "fa": 1.42, "ra": -1.36, "wheel_r": 0.36, "track": 0.87,
		"cream": Color(0.16, 0.17, 0.22), "dusk": Color(0.87, 0.23, 0.13), "rim": Color(0.9, 0.9, 0.92),
		"deck": [[-2.4, 0.95], [-1.6, 0.97], [-0.4, 0.9], [0.6, 0.87], [1.2, 0.84], [1.8, 0.74], [2.4, 0.56]],
		"roof": [[-2.38, 0.97], [-2.05, 1.19], [-1.6, 1.28], [-0.9, 1.35], [-0.25, 1.38], [0.12, 1.34], [0.6, 1.13], [1.1, 0.82]],
	},
	# a toy pickup, after the user's own: yellow, its paint knocked off to the bare metal on the roof and the corners, orange
	# stripes half gone, teal windows, a cream bed and two cream stacks
	"pickup": {
		"truck": true,
		"len": 4.9, "wid": 1.95, "paint": Color(0.89, 0.68, 0.13), "fa": 1.5, "ra": -1.36, "wheel_r": 0.36, "track": 0.8,
		"cream": Color(0.45, 0.5, 0.52), "dusk": Color(0.86, 0.33, 0.12), "rim": Color(0.95, 0.94, 0.9),
		"deck": [[-2.4, 1.0], [1.2, 1.0], [2.4, 0.93]],
		"roof": [[-0.5, 1.0], [0.0, 1.6], [0.6, 1.6], [1.24, 0.97]],
	},
	# a toy racing buggy: no doors, no glass, its wheels and springs out in the open, a wing held up over the motor
	"buggy": {
		"buggy": true, "fill": 0.72,
		"len": 4.5, "wid": 2.3, "paint": Color(0.93, 0.94, 0.93), "fa": 1.68, "ra": -1.22, "wheel_r": 0.43, "track": 1.02,
		"cream": Color(0.93, 0.94, 0.93), "dusk": Color(0.85, 0.16, 0.17),
		"deck": [[-2.2, 0.9], [0.3, 0.96], [2.2, 0.5]],
		"roof": [[-1.2, 1.2], [-0.5, 1.48], [0.3, 0.96]],
	},
	# a patrol car, big and square: "okami" is the wolf, and in the old stories one follows travellers down the road at
	# night; black and white as its kind are, the white torn into the black like fur, a mane of ink down its back
	"okami": {
		"wolf": true,
		"len": 4.8, "wid": 2.0, "paint": Color(0.15, 0.155, 0.185), "fa": 1.42, "ra": -1.34, "wheel_r": 0.37, "track": 0.87,
		"cream": Color(0.94, 0.94, 0.93), "dusk": Color(0.55, 0.57, 0.63), "rim": Color(0.27, 0.28, 0.32),
		"deck": [[-2.4, 0.95], [-2.1, 0.94], [-1.3, 0.94], [-0.4, 0.92], [0.6, 0.91], [1.2, 0.91], [1.9, 0.87], [2.4, 0.83]],
		"roof": [[-1.95, 0.92], [-1.3, 1.12], [-0.85, 1.29], [-0.3, 1.34], [0.1, 1.31], [0.55, 1.1], [1.0, 0.88]],
	},
	# a 70s Japanese fastback: long nose, slatted rear window, bolted arches, mirrors out on the wings; "kumo" is
	# cloud, painted along its sides and over its tail, with a pale sun on the bonnet
	"kumo": {
		"classic": true, "flow": true, "flare": 0.02,
		"len": 4.46, "wid": 1.66, "paint": Color(0.88, 0.52, 0.2), "fa": 1.384, "ra": -1.232, "wheel_r": 0.32, "track": 0.74,
		"cream": Color(0.85, 0.78, 0.64), "dusk": Color(0.78, 0.3, 0.25), "rim": Color(0.74, 0.75, 0.78),
		"nose_p": 9.0, "tail_p": 8.0,
		"deck": [[-2.23, 0.79], [-2.12, 0.89], [-1.85, 0.9], [-1.2, 0.9], [0.8, 0.87], [1.6, 0.83], [2.08, 0.78], [2.23, 0.71]],
		"roof": [[-1.95, 0.87], [-1.5, 1.01], [-0.75, 1.26], [-0.28, 1.33], [0.1, 1.31], [0.8, 0.85]],
	},
	# a 2000s Japanese rally saloon: four doors, short and tall, a big wing, a scoop on the roof, lamps on the nose;
	# "inazuma" is lightning, struck down its sides and over its top
	"inazuma": {
		"rally": true, "flow": true, "flare": 0.06, "spokes": 6,
		"len": 4.5, "wid": 1.79, "paint": Color(0.74, 0.13, 0.16), "fa": 1.3, "ra": -1.31, "wheel_r": 0.335, "track": 0.775,
		"cream": Color(0.87, 0.81, 0.67), "dusk": Color(0.9, 0.6, 0.18), "rim": Color(0.84, 0.64, 0.26),
		"nose_p": 10.0, "tail_p": 8.0,
		"deck": [[-2.25, 0.86], [-2.14, 0.99], [-1.6, 1.01], [-1.0, 0.99], [0.95, 0.93], [1.6, 0.87], [2.08, 0.79], [2.25, 0.71]],
		"roof": [[-1.62, 0.98], [-1.35, 1.1], [-0.95, 1.35], [-0.45, 1.42], [0.05, 1.41], [0.34, 1.33], [1.04, 0.9]],
	},
	# a late 90s Japanese coupé built for the night: square shoulders, bolted-on arches, a wing like a crescent;
	# "tsuki" is the moon: on the roof with the rabbit in it, in the nose behind bars of mist, and a little one on each wheel;
	# along its sides the tall autumn grass that goes with it in the old pictures
	"tsuki": {
		"night": true, "flow": true, "flare": 0.02,
		"len": 4.6, "wid": 1.785, "paint": Color(0.25, 0.27, 0.47), "fa": 1.326, "ra": -1.301, "wheel_r": 0.335, "track": 0.82,
		"cream": Color(0.99, 0.89, 0.62), "dusk": Color(0.56, 0.52, 0.8), "rim": Color(0.96, 0.87, 0.62),
		"nose_p": 9.0, "tail_p": 11.0,
		"deck": [[-2.3, 0.86], [-2.2, 0.95], [-1.5, 0.96], [-1.0, 0.94], [0.8, 0.88], [1.6, 0.82], [2.12, 0.74], [2.3, 0.65]],
		"roof": [[-1.5, 0.94], [-1.15, 1.1], [-0.78, 1.26], [-0.3, 1.31], [0.08, 1.27], [0.86, 0.87]],
	},
	# a wide, low thing with a big engine, folded out of flat planes: a prow for a nose and no bumper, shoulders over
	# the wheels, a pinched waist, the cabin drawn to a point behind; "hagane" is the steel of a sword: black lacquer
	# above, the bare blade below, and between them the wavy line its tempering leaves
	"hagane": {
		"blade": true,
		"len": 4.5, "wid": 1.96, "paint": Color(0.235, 0.228, 0.24), "fa": 1.42, "ra": -1.3, "wheel_r": 0.365, "track": 0.87,
		"cream": Color(0.68, 0.7, 0.74), "dusk": Color(0.93, 0.94, 0.95), "rim": Color(0.6, 0.62, 0.67),
		"deck": [[-2.15, 0.84], [-1.3, 0.92], [-0.6, 0.86], [0.6, 0.83], [1.45, 0.8], [2.0, 0.64], [2.36, 0.43]],
		"roof": [[-2.0, 0.87], [-1.35, 1.05], [-0.75, 1.19], [-0.35, 1.23], [-0.05, 1.205], [0.66, 0.84]],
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
	var classic: bool = d.get("classic", false)
	var rally: bool = d.get("rally", false)
	var night: bool = d.get("night", false)
	var blade: bool = d.get("blade", false)
	var gale: bool = d.get("gale", false)
	var koi: bool = d.get("koi", false)
	var wolf: bool = d.get("wolf", false)
	var truck: bool = d.get("truck", false)
	var buggy: bool = d.get("buggy", false)
	if buggy:
		_buggy_body()
	elif truck:
		_truck_body()
	elif gale or koi or wolf:
		_gale_body()
	elif blade:
		_blade_body()
	else:
		_body()
	if blade or gale or koi or wolf or truck or buggy:
		pass
	elif classic or rally or night:
		_fastback()
	else:
		_greenhouse()
	if not buggy:
		_wheels()
	if buggy:
		_buggy_bits()
	elif truck:
		_truck_bits()
	elif wolf:
		_wolf_bits()
	elif koi:
		_koi_bits()
	elif gale:
		_gale_bits()
	elif blade:
		_blade_bits()
	elif night:
		_night_bits()
	elif rally:
		_rally_bits()
	elif classic:
		_classic_bits()
	else:
		_bits()
	var outlined := verts.size()
	if buggy:
		_buggy_lines()
	elif truck:
		_truck_lines()
	elif wolf:
		_wolf_lines()
	elif koi:
		_koi_lines()
	elif gale:
		_gale_lines()
	elif blade:
		_blade_lines()
	elif night:
		_night_lines()
		_night_ends()
	elif rally:
		_rally_lines()
		_rally_ends()
	elif classic:
		_classic_lines()
		_classic_ends()
	else:
		_lines()
		_lamps()
		_details()
	var mi := _made(outlined, Vector3.ZERO)
	mi.name = "Car"
	var top := Node3D.new()
	top.name = String(a[1].get_file().get_basename())
	top.add_child(mi)
	mi.owner = top
	if night:  # its headlights: parts of their own, so that they can fold down (showroom.gd)
		for e: float in [1.0, -1.0]:
			verts.clear()
			norms.clear()
			cols.clear()
			kinds.clear()
			var pod := _made(_popup(e), Vector3(HINGE.x, HINGE.y, HINGE.z * e))
			pod.name = "LampA" if e > 0.0 else "LampB"
			top.add_child(pod)
			pod.owner = top
		top.set_meta("fold", FOLD)
	var wr: float = d["wheel_r"]
	if d.has("fill"):
		top.set_meta("fill", d["fill"])
	top.set_meta("anchors", {
		"wheel": Vector3(d["fa"], wr, d["track"] + 0.1), "bonnet": Vector3(1.0, _deck(1.0), 0.0), "roof": Vector3(-0.5, _roof(-0.5), 0.0),
		"nose": Vector3(d["len"] * 0.5, 0.45, 0.0), "lamp": Vector3(0.26, 1.02, 0.46) if buggy else Vector3(2.45, 0.7, 0.7) if truck else Vector3(2.3, 0.66, 0.62) if wolf else Vector3(2.0, 0.7, 0.72) if gale or koi else Vector3(2.07, 0.6, 0.72) if d.get("blade", false) else Vector3(2.12, 0.87, HINGE.z) if night else Vector3(d["len"] * 0.5 - 0.08, 0.56 if classic or rally else 0.6, 0.49 if classic else 0.6)})
	var ps := PackedScene.new()
	ps.pack(top)
	var err := ResourceSaver.save(ps, a[1], ResourceSaver.FLAG_COMPRESS)
	print("DONE ", a[1], " err=", err, " aabb=", mi.mesh.get_aabb())
	quit()


## What has been built so far as a mesh: the first `outlined` points of it get the ink outline. `at`: where the
## part's own middle is on the car (it turns about it).
func _made(outlined: int, at: Vector3) -> MeshInstance3D:
	var night: bool = d.get("night", false)
	var rally: bool = d.get("rally", false)
	var blade: bool = d.get("blade", false)
	var hull := _hull(outlined, 0.026)
	for k in verts.size():
		verts[k] -= at
	for k in (hull[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		hull[Mesh.ARRAY_VERTEX][k] -= at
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
	if at != Vector3.ZERO:
		mat.set_shader_parameter("part_at", at)
	if d.has("stripe"):
		mat.set_shader_parameter("livery", true)
		mat.set_shader_parameter("stripe_col", d["stripe"])
		mat.set_shader_parameter("swoosh_col", d["swoosh"])
	if d.has("cream"):
		mat.set_shader_parameter("buggy" if d.get("buggy", false) else "toy" if d.get("truck", false) else "wolf" if d.get("wolf", false) else "koi" if d.get("koi", false) else "gale" if d.get("gale", false) else "steel" if blade else "moon" if night else ("bolts" if rally else "clouds"), true)
		mat.set_shader_parameter("stripe_col", d["cream"])
		mat.set_shader_parameter("swoosh_col", d["dusk"])
		if night or blade or d.get("gale", false) or d.get("koi", false) or d.get("wolf", false) or d.get("truck", false) or d.get("buggy", false):  # (as plain numbers: a Color doesn't reach these two, and the older cars are drawn in their defaults, which is how they were liked)
			for q: Array in [["stripe_col", d["cream"]], ["swoosh_col", d["dusk"]]]:
				mat.set_shader_parameter(q[0], Vector3(q[1].r, q[1].g, q[1].b))
	am.surface_set_material(0, mat)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, hull)
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.albedo_color = INK
	om.cull_mode = BaseMaterial3D.CULL_FRONT
	am.surface_set_material(1, om)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.position = at
	return mi


# --- the shape ---

func _curve(keys: Array, x: float) -> float:
	if x <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if x <= keys[i][0]:
			var t := (x - float(keys[i - 1][0])) / (float(keys[i][0]) - float(keys[i - 1][0]))
			if d.get("flow", false):  # one flowing line through the points, with no dips between them
				var gap: float = float(keys[i][0]) - float(keys[i - 1][0])
				var t2 := t * t
				var t3 := t2 * t
				return (2.0 * t3 - 3.0 * t2 + 1.0) * float(keys[i - 1][1]) + (t3 - 2.0 * t2 + t) * gap * _grade(keys, i - 1) \
					+ (3.0 * t2 - 2.0 * t3) * float(keys[i][1]) + (t3 - t2) * gap * _grade(keys, i)
			return lerpf(keys[i - 1][1], keys[i][1], t * t * (3.0 - 2.0 * t))
	return keys[-1][1]


## How steep the flowing line is at point i (level where it turns).
func _grade(keys: Array, i: int) -> float:
	var rise := func(k: int) -> float: return (float(keys[k + 1][1]) - float(keys[k][1])) / (float(keys[k + 1][0]) - float(keys[k][0]))
	if i == 0:
		return rise.call(0)
	if i == keys.size() - 1:
		return rise.call(i - 1)
	var a: float = rise.call(i - 1)
	var b: float = rise.call(i)
	return 0.0 if a * b <= 0.0 else 2.0 * a * b / (a + b)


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
		w *= 1.0 + float(d.get("flare", 0.05)) * exp(-pow((x - ax) / 0.42, 2.0))  # (the wings flared over the wheels)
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
			if d.get("night", false):  # a cover over the whole wheel: the moon, its seas, and the dark creeping in at one side
				ring.call(o + z * 0.008, 0.0, 0.78 * wr, rim, FLAT)
				for m: Array in [[0.3, 0.28, 0.17], [-0.2, 0.4, 0.11], [-0.32, -0.1, 0.2], [0.14, -0.3, 0.13], [0.42, -0.12, 0.07]]:
					_disc(o + z * 0.011 + Vector3(m[0], m[1], 0.0) * wr, float(m[2]) * wr, z, rim.darkened(0.16).lerp(Color(0.6, 0.56, 0.66), 0.25), 12)
				for rr: float in [wr, 0.78 * wr]:
					_round_line(o + z * 0.018, rr, z, 0.012)
				_disc(o + z * 0.014, 0.07 * wr, z, Color(0.2, 0.2, 0.23), 8)
				continue
			if d.get("truck", false):
				_truck_wheel(o, z, wr, ring, rim)
				continue
			if d.get("wolf", false):
				_wolf_wheel(o, z, wr, ring, rim)
				continue
			if d.get("koi", false):
				_koi_wheel(o, z, wr, ring, rim)
				continue
			if d.get("gale", false):
				_gale_wheel(o, z, wr, ring, rim, e)
				continue
			if d.get("blade", false):  # nine blades, all leaning the same way, in a thin gold lip
				ring.call(o + z * 0.005, 0.3 * wr, 0.64 * wr, Color(0.66, 0.1, 0.12), METAL, 0.4, 1.5, 8)
				ring.call(o + z * 0.012, 0.74 * wr, 0.79 * wr, Color(0.8, 0.61, 0.28), METAL)
				for sp in 9:
					var was := [Vector3.ZERO, Vector3.ZERO]
					for q in 6:
						var t := q / 5.0
						var a := TAU * sp / 9.0 + 0.55 * t * t
						var u := Vector3(cos(a), sin(a), 0.0) * wr * lerpf(0.12, 0.75, t)
						var v := Vector3(-sin(a), cos(a), 0.0) * wr * lerpf(0.05, 0.085, t)
						var now := [o + z * 0.011 + u - v, o + z * 0.011 + u + v]
						if q > 0:
							_quad(was[0], now[0], now[1], was[1], rim, METAL, z, true)
						was = now
				ring.call(o + z * 0.015, 0.0, 0.16 * wr, Color(0.2, 0.2, 0.24), METAL, 0.0, TAU, 12)
				ring.call(o + z * 0.017, 0.0, 0.07 * wr, Color(0.8, 0.61, 0.28), METAL, 0.0, TAU, 8)
				for rr: float in [wr, 0.79 * wr, 0.16 * wr]:
					_round_line(o + z * 0.019, rr, z, 0.011)
				continue
			var spokes: int = d.get("spokes", 8 if d.get("classic", false) else 5)
			if spokes < 8:
				ring.call(o + z * 0.005, 0.25 * wr, 0.62 * wr, Color(0.8, 0.22, 0.2), METAL, 0.5, 1.5, 8)  # the brake calliper behind the spokes
			ring.call(o + z * 0.009, 0.64 * wr, 0.71 * wr, rim, METAL)  # the rim's lip
			for sp in spokes:  # wide at the hub
				var a := TAU * sp / spokes + 0.2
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


# --- the 70s fastback ---

## The cabin's widths at x, as parts of the body's: its foot, the top of the side windows, the edge of the roof.
func _cab_w(x: float) -> Array:
	var open := clampf((1.3 - _roof(x)) / 0.4, 0.0, 1.0) if x > 0.0 else 0.0  # (the windscreen widens towards its foot)
	return [0.93, lerpf(0.76, 0.9, open), lerpf(0.66, 0.84, open)]


## A point on the cabin's side: x along, f up it (0 its foot, 1 the top of the side).
func _cab(x: float, f: float, e: float, off := 0.0) -> Vector3:
	var c := _cab_w(x)
	var w := _w(x)
	var yb := _deck(x) - 0.03
	var yr := maxf(_roof(x), yb)
	return Vector3(x, lerpf(yb, yb + (yr - yb) * 0.86, f), (w * lerpf(c[0], c[1], f) + off) * e)


## A point on the cabin's top: x along, s across it (-1 .. 1).
func _lid(x: float, s: float, off := 0.0) -> Vector3:
	return Vector3(x, maxf(_roof(x), _deck(x) - 0.03) - 0.012 * absf(s) + off, _w(x) * float(_cab_w(x)[2]) * s)


## A surface drawn over the body from a grid of points at(u, v), with an ink line round it.
func _patch(at: Callable, nu: int, nv: int, col: Color, kind: int, inside: Vector3, out: Vector3, line := 0.013) -> void:
	for i in nu:
		for j in nv:
			_quad(at.call(float(i) / nu, float(j) / nv), at.call((i + 1.0) / nu, float(j) / nv), at.call((i + 1.0) / nu, (j + 1.0) / nv), at.call(float(i) / nu, (j + 1.0) / nv), col, kind, inside)
	var lift := out * 0.004
	for side: Array in [[Vector2(0, 0), Vector2(1, 0)], [Vector2(1, 0), Vector2(1, 1)], [Vector2(1, 1), Vector2(0, 1)], [Vector2(0, 1), Vector2(0, 0)]]:
		var pts := []
		for k in 9:
			var q: Vector2 = (side[0] as Vector2).lerp(side[1], k / 8.0)
			pts.append((at.call(q.x, q.y) as Vector3) + lift)
		_stroke(pts, out, line)


func _fastback() -> void:
	var x0: float = d["roof"][0][0]
	var x1: float = d["roof"][-1][0]
	var n := 72
	var last: Array = []
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		var now := [_cab(x, 0.0, 1.0), _cab(x, 1.0, 1.0), _lid(x, 1.0), _lid(x, 0.0)]
		if i > 0:
			for k in 3:
				for e: float in [1.0, -1.0]:
					_quad(_m(last[k], e), _m(now[k], e), _m(now[k + 1], e), _m(last[k + 1], e), d["paint"], PAINT, Vector3(x, 0.6, 0.0))
		last = now


func _classic_bits() -> void:
	var dark := Color(0.2, 0.2, 0.23)
	var chrome := Color(0.8, 0.8, 0.82)
	for e: float in [1.0, -1.0]:
		var mz := _w(1.2) * 0.86  # the mirrors, out on the front wings
		_box(Vector3(1.2, _deck(1.2) + 0.05, mz * e), Vector3(0.012, 0.07, 0.012), dark, TRIM)
		_box(Vector3(1.19, _deck(1.2) + 0.14, mz * e), Vector3(0.035, 0.04, 0.055), dark, TRIM)
		for ax: float in [d["fa"], d["ra"]]:  # the arches bolted on over the wheels
			var r0: float = float(d["wheel_r"]) + 0.055
			var zi := _w(ax) - 0.03
			var last: Array = []
			for k in 15:
				var a := lerpf(0.0, PI, k / 14.0)
				var u := Vector3(cos(a), sin(a), 0.0)
				var c := Vector3(ax, d["wheel_r"], 0.0)
				var now := [c + u * r0 + Vector3(0, 0, (zi + 0.085) * e), c + u * (r0 + 0.05) + Vector3(0, 0, (zi + 0.08) * e), c + u * (r0 + 0.1) + Vector3(0, 0, zi * e)]
				if k > 0:
					for q in 2:
						_quad(last[q], now[q], now[q + 1], last[q + 1], dark, TRIM, c + Vector3(0, 0, (zi - 0.3) * e))
				last = now
	for f: float in [1.0, -1.0]:  # the bumpers: slim and bright, round the corners
		var y := 0.4 if f > 0.0 else 0.46
		var last: Array = []
		for k in 15:
			var p := _end(lerpf(-0.8, 0.8, k / 14.0), y, f)
			var o := Vector3(0.06 * f, 0, 0)
			var now := [p + Vector3(0, 0.04, 0), p + o + Vector3(0, 0.035, 0), p + o - Vector3(0, 0.035, 0), p - Vector3(0, 0.04, 0)]
			if k > 0:
				for q in 3:
					_quad(last[q], now[q], now[q + 1], last[q + 1], chrome, METAL, Vector3(p.x - 0.3 * f, y, p.z))
			last = now
	_turbo()
	var was: Array = []  # the lip on its tail: swept up out of the boot, round with the back of the car
	for k in 17:
		var s := lerpf(-1.0, 1.0, k / 16.0)
		var z := s * 0.7
		var rear := _end(z, 0.0, -1.0).x + 0.03
		var up := 0.06 * sqrt(maxf(0.0, 1.0 - pow(absf(s), 6.0)))
		var now := [Vector3(rear + 0.2, _deck(rear + 0.2) - 0.015, z), Vector3(rear + 0.02, 0.9 + up, z), Vector3(rear - 0.015, 0.89 + up, z), Vector3(rear, 0.76, z)]
		if k > 0:
			for q in 3:
				_quad(was[q], now[q], now[q + 1], was[q + 1], d["paint"], PAINT, Vector3(rear + 0.12, 0.6, z))
		was = now
	for z: float in [0.42, 0.5]:
		_box(Vector3(-2.24, 0.25, z), Vector3(0.06, 0.028, 0.028), chrome, METAL)


const TURBO_X := 1.5

## The turbo standing up out of the sun on the bonnet: a snail of red pipe that swells as it winds round, its
## outlet running off to one side, and the round mouth it breathes through.
func _turbo() -> void:
	var red: Color = d["dusk"]
	var mid := Vector3(TURBO_X, _deck(TURBO_X), 0.0)
	var rings: Array = []  # [the pipe's middle, its outward direction, its radius]
	for k in 27:
		var t := k / 26.0
		var a := lerpf(0.3, 0.3 + TAU, t)
		var out := Vector3(cos(a), 0.0, sin(a))
		var rad := lerpf(0.035, 0.085, t)
		rings.append([mid + out * (0.115 + rad) + Vector3(0, 0.05, 0), out, rad])
	var tail: Array = rings[-1]
	var along := Vector3(-(tail[1] as Vector3).z, 0.0, (tail[1] as Vector3).x)
	for q: Array in [[0.09, 0.085], [0.17, 0.085], [0.171, 0.108], [0.205, 0.108]]:  # the outlet and its flange
		rings.append([(tail[0] as Vector3) + along * float(q[0]), tail[1], q[1]])
	var ring := func(q: Array, j: int) -> Vector3:
		var b := TAU * j / 10.0
		return (q[0] as Vector3) + ((q[1] as Vector3) * cos(b) + Vector3.UP * sin(b)) * float(q[2])
	for k in range(1, rings.size()):
		var flange := k >= rings.size() - 2
		for j in 10:
			_quad(ring.call(rings[k - 1], j), ring.call(rings[k], j), ring.call(rings[k], j + 1), ring.call(rings[k - 1], j + 1),
				Color(0.8, 0.8, 0.82) if flange else red, METAL, ((rings[k - 1][0] as Vector3) + rings[k][0]) * 0.5)
	for j in 10:  # the dark end of the outlet
		_tri(rings[-1][0], ring.call(rings[-1], j), ring.call(rings[-1], j + 1), Color(0.17, 0.17, 0.2), TRIM, along, true)
	for k in 20:  # the mouth's bright collar
		var u0 := Vector3(cos(TAU * k / 20.0), 0.0, sin(TAU * k / 20.0))
		var u1 := Vector3(cos(TAU * (k + 1) / 20.0), 0.0, sin(TAU * (k + 1) / 20.0))
		var h := Vector3(0, 0.15, 0)
		_quad(mid + u0 * 0.15, mid + u1 * 0.15, mid + u1 * 0.15 + h, mid + u0 * 0.15 + h, Color(0.8, 0.8, 0.82), METAL, mid)
		_quad(mid + u0 * 0.15 + h, mid + u1 * 0.15 + h, mid + u1 * 0.122 + h, mid + u0 * 0.122 + h, Color(0.8, 0.8, 0.82), METAL, Vector3.UP, true)


## Inside the turbo's mouth: the dark, the fan's curved blades, and its nut.
func _turbo_fan() -> void:
	var up := Vector3.UP
	var mid := Vector3(TURBO_X, _deck(TURBO_X) + 0.151, 0.0)
	var at := func(a: float, rad: float, h: float) -> Vector3: return mid + Vector3(cos(a) * rad, h, sin(a) * rad)
	for k in 20:
		_tri(mid, at.call(TAU * k / 20.0, 0.126, 0.0), at.call(TAU * (k + 1) / 20.0, 0.126, 0.0), Color(0.15, 0.15, 0.19), FLAT, up, true)
	for k in 7:
		var a := TAU * k / 7.0
		for q in 3:
			var r0 := lerpf(0.03, 0.115, q / 3.0)
			var r1 := lerpf(0.03, 0.115, (q + 1) / 3.0)
			var a0 := a + 0.7 * q / 3.0
			var a1 := a + 0.7 * (q + 1) / 3.0
			_quad(at.call(a0, r0, 0.003), at.call(a1, r1, 0.003), at.call(a1 + 0.4, r1, 0.003), at.call(a0 + 0.45, r0, 0.003), Color(0.95, 0.91, 0.8), FLAT, up, true)
	for k in 10:
		_tri(mid + up * 0.006, at.call(TAU * k / 10.0, 0.036, 0.006), at.call(TAU * (k + 1) / 10.0, 0.036, 0.006), Color(0.93, 0.68, 0.25), FLAT, up, true)
	for rad: float in [0.15, 0.124]:
		var pts := []
		for k in 19:
			pts.append(at.call(TAU * k / 18.0, rad, 0.006))
		_stroke(pts, up, 0.012)


func _classic_lines() -> void:
	var glass := Color(0.2, 0.25, 0.33)
	var dark := Color(0.19, 0.19, 0.22)
	var up := Vector3.UP
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0, e)
		var tilted := Vector3(0, 0.45, e).normalized()
		# the side window, one long opening swept up at the back
		_patch(func(u: float, v: float) -> Vector3: return _cab(lerpf(lerpf(-0.86, 0.62, u), lerpf(-0.6, 0.17, u), v), lerpf(0.13, 0.9, v), e, 0.006),
			18, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		_stroke([_cab(-0.3, 0.13, e, 0.012), _cab(-0.27, 0.9, e, 0.012)], tilted, 0.022)
		for dx: float in [0.6, -0.5]:  # the door
			var pts := []
			for k in 6:
				pts.append(_side(dx, lerpf(0.27, _deck(dx) - 0.07, k / 5.0), e))
			_stroke(pts, out, 0.014)
		_stroke([_side(-0.28, 0.7, e, 0.01), _side(-0.42, 0.7, e, 0.01)], out, 0.028)
		var crease := []  # the line that rises over the back wheel and runs out to the tail
		for k in 11:
			var x := lerpf(-0.35, -2.1, k / 10.0)
			crease.append(_side(x, 0.6 + 0.17 * sin(clampf((-0.35 - x) / 1.0, 0.0, 1.0) * PI * 0.5), e))
		_stroke(crease, out, 0.017)
		var flank := []
		for k in 9:
			flank.append(_side(lerpf(2.05, 0.65, k / 8.0), 0.69, e))
		_stroke(flank, out, 0.012)
		var foot := []
		var eave := []
		for k in 25:
			var x := lerpf(-1.9, 0.76, k / 24.0)
			foot.append(_cab(x, 0.02, e, 0.006))
			eave.append(_cab(x, 1.0, e, 0.004) + up * 0.004)
		_stroke(foot, tilted, 0.012)
		_stroke(eave, tilted, 0.013)
		var hood := []
		for k in 9:
			var x := lerpf(0.88, 2.1, k / 8.0)
			hood.append(_top(x, _w(x) * 0.8 * e))
		_stroke(hood, up, 0.013)
		var rib := []  # two raised lines down the long bonnet
		for k in 7:
			rib.append(_top(lerpf(1.0, 2.1, k / 6.0), 0.43 * e))
		_stroke(rib, up, 0.01)
		for k in 3:  # vents at the foot of the windscreen
			_stroke([_top(0.92 + k * 0.045, 0.2 * e), _top(0.92 + k * 0.045, 0.4 * e)], up, 0.014)
		for ax: float in [d["fa"], d["ra"]]:  # the arches' bolts
			for k in 5:
				var a := lerpf(0.45, PI - 0.45, k / 4.0)
				var p := Vector3(ax + cos(a) * (float(d["wheel_r"]) + 0.115), float(d["wheel_r"]) + sin(a) * (float(d["wheel_r"]) + 0.115), (_w(ax) + 0.045) * e)
				_disc(p, 0.013, Vector3(0, 0, e), Color(0.75, 0.75, 0.78), 6)
	_patch(func(u: float, v: float) -> Vector3: return _lid(lerpf(0.75, 0.15, u), lerpf(-0.95, 0.95, v), 0.006), 12, 8, glass, GLASS, Vector3(0, 0.6, 0), Vector3(0.5, 0.85, 0).normalized())
	for e: float in [0.1, 0.62]:  # its wipers, parked
		_stroke([_lid(0.74, e - 0.6, 0.014), _lid(0.66, e - 0.12, 0.014)], Vector3(0.5, 0.85, 0).normalized(), 0.016)
	var back := Vector3(-0.35, 0.93, 0).normalized()
	_patch(func(u: float, v: float) -> Vector3: return _lid(lerpf(-1.62, -0.78, u), lerpf(-0.9, 0.9, v), 0.006), 12, 8, dark, TRIM, Vector3(-1, 0.5, 0), back)
	for k in 6:  # its slats, each standing up a little from the glass
		var x := lerpf(-1.58, -0.92, k / 5.0)
		for j in 6:
			var s0 := lerpf(-0.84, 0.84, j / 6.0)
			var s1 := lerpf(-0.84, 0.84, (j + 1.0) / 6.0)
			_quad(_lid(x, s0, 0.045), _lid(x, s1, 0.045), _lid(x + 0.09, s1, 0.012), _lid(x + 0.09, s0, 0.012), Color(0.36, 0.36, 0.42), TRIM, back, true)
		_stroke([_lid(x, -0.84, 0.048), _lid(x, 0.0, 0.048), _lid(x, 0.84, 0.048)], back, 0.012)


func _disc(p: Vector3, rad: float, out: Vector3, col: Color, n := 16) -> void:
	var a := out.cross(Vector3.UP).normalized()
	for k in n:
		var t0 := TAU * k / n
		var t1 := TAU * (k + 1) / n
		_tri(p, p + (a * cos(t0) + Vector3.UP * sin(t0)) * rad, p + (a * cos(t1) + Vector3.UP * sin(t1)) * rad, col, FLAT, out, true)


func _round_line(p: Vector3, rad: float, out: Vector3, wid: float) -> void:
	var a := out.cross(Vector3.UP).normalized()
	var pts := []
	for k in 15:
		var t := TAU * k / 14.0
		pts.append(p + (a * cos(t) + Vector3.UP * sin(t)) * rad)
	_stroke(pts, out, wid)


## A dark panel set into the nose (+1) or the tail (-1), following its curve.
func _face(half_z: float, y0: float, y1: float, f: float, col: Color) -> void:
	var edge := [[], []]
	for k in 13:
		var z := lerpf(-half_z, half_z, k / 12.0)
		for q in 2:
			(edge[q] as Array).append(_end(z, [y0, y1][q], f))
	var out := Vector3(f, 0, 0)
	for k in 12:
		_quad(edge[0][k], edge[0][k + 1], edge[1][k + 1], edge[1][k], col, FLAT, out, true)
	_stroke(edge[0], out, 0.014)
	_stroke(edge[1], out, 0.014)


func _classic_ends() -> void:
	_turbo_fan()
	var dark := Color(0.17, 0.17, 0.2)
	var fwd := Vector3.RIGHT
	_face(0.7, 0.46, 0.66, 1.0, dark)  # the grille, with two round lamps at each end
	for k in 3:
		var bar := []
		for q in 7:
			bar.append(_end(lerpf(-0.28, 0.28, q / 6.0), 0.5 + k * 0.06, 1.0) + fwd * 0.006)
		for q in 6:
			_quad(bar[q], bar[q + 1], bar[q + 1] + Vector3(0, 0.014, 0), bar[q] + Vector3(0, 0.014, 0), Color(0.72, 0.72, 0.75), FLAT, fwd, true)
	_face(0.5, 0.24, 0.31, 1.0, dark)
	for e: float in [1.0, -1.0]:
		for z: float in [0.4, 0.58]:
			var p := _end(z * e, 0.56, 1.0) + fwd * 0.008
			_disc(p, 0.078, fwd, Color(0.82, 0.82, 0.84))
			_disc(p + fwd * 0.004, 0.06, fwd, Color(1.0, 0.95, 0.78))
			_round_line(p + fwd * 0.008, 0.078, fwd, 0.01)
		for y: float in [0.0]:  # an orange marker on each corner
			_quad(_side(2.02, 0.56, e), _side(1.9, 0.56, e), _side(1.9, 0.61, e), _side(2.02, 0.61, e), Color(0.95, 0.6, 0.2), FLAT, Vector3(0, 0, e), true)
	var aft := Vector3.LEFT
	_face(0.7, 0.55, 0.74, -1.0, dark)  # the back: round lamps in pairs, a big one and a small one
	for e: float in [1.0, -1.0]:
		for l: Array in [[0.56, 0.085], [0.36, 0.066]]:
			var p := _end(float(l[0]) * e, 0.645, -1.0) + aft * 0.008
			_disc(p, l[1], aft, Color(0.86, 0.22, 0.18))
			_disc(p + aft * 0.004, float(l[1]) * 0.42, aft, Color(1.0, 0.72, 0.55))
			_round_line(p + aft * 0.008, l[1], aft, 0.01)
	_quad(_end(-0.17, 0.59, -1.0) + aft * 0.01, _end(0.17, 0.59, -1.0) + aft * 0.01, _end(0.17, 0.7, -1.0) + aft * 0.01, _end(-0.17, 0.7, -1.0) + aft * 0.01, Color(0.95, 0.93, 0.86), FLAT, aft, true)


# --- the rally saloon ---

## A wedge or plate: a quad given thickness along `thick`.
func _slab(q: Array, thick: Vector3, col: Color, kind: int) -> void:
	var mid := Vector3.ZERO
	for p: Vector3 in q:
		mid += p * 0.25
	mid += thick * 0.5
	_quad(q[0], q[1], q[2], q[3], col, kind, mid)
	_quad(q[0] + thick, q[1] + thick, q[2] + thick, q[3] + thick, col, kind, mid)
	for k in 4:
		var a: Vector3 = q[k]
		var b: Vector3 = q[(k + 1) % 4]
		_quad(a, b, b + thick, a + thick, col, kind, mid)


func _rally_bits() -> void:
	var dark := Color(0.2, 0.2, 0.23)
	var chrome := Color(0.8, 0.8, 0.82)
	for e: float in [1.0, -1.0]:
		var mz := _w(0.72)  # the mirrors, on the doors
		_box(Vector3(0.72, _deck(0.72) + 0.02, (mz + 0.02) * e), Vector3(0.025, 0.03, 0.07), dark, TRIM)
		_box(Vector3(0.7, _deck(0.72) + 0.08, (mz + 0.11) * e), Vector3(0.05, 0.055, 0.085), d["paint"], PAINT)
		_slab([Vector3(-2.02, 1.0, 0.5 * e), Vector3(-1.84, 1.0, 0.5 * e), Vector3(-1.98, 1.3, 0.5 * e), Vector3(-2.1, 1.3, 0.5 * e)], Vector3(0, 0, 0.03 * e), dark, TRIM)  # the wing's feet
		_slab([Vector3(-2.3, 1.2, 0.86 * e), Vector3(-1.9, 1.24, 0.86 * e), Vector3(-1.9, 1.38, 0.86 * e), Vector3(-2.3, 1.42, 0.86 * e)], Vector3(0, 0, 0.025 * e), d["paint"], PAINT)  # and its ends
		for ax: float in [d["fa"], d["ra"]]:  # mud flaps behind the wheels
			_box(Vector3(ax - 0.42, 0.2, (_w(ax) - 0.12) * e), Vector3(0.012, 0.12, 0.11), d["dusk"], FLAT)
		_box(Vector3(0.0, 0.2, (_w(0.0) + 0.005) * e), Vector3(0.82, 0.035, 0.035), dark, TRIM)  # the sills
	_slab([Vector3(-2.3, 1.35, -0.86), Vector3(-1.96, 1.3, -0.86), Vector3(-1.96, 1.3, 0.86), Vector3(-2.3, 1.35, 0.86)], Vector3(0, 0.03, 0), dark, TRIM)  # the wing
	# the scoop on the roof, open at the front
	var y := _roof(-0.1)
	var f := [Vector3(0.26, y - 0.05, -0.13), Vector3(0.26, y - 0.05, 0.13), Vector3(0.23, y + 0.07, 0.11), Vector3(0.23, y + 0.07, -0.11)]
	var b := [Vector3(-0.08, y - 0.03, -0.15), Vector3(-0.08, y - 0.03, 0.15), Vector3(-0.08, y - 0.01, 0.12), Vector3(-0.08, y - 0.01, -0.12)]
	for q in 4:
		_quad(f[q], f[(q + 1) % 4], b[(q + 1) % 4], b[q], Color(0.34, 0.34, 0.39), TRIM, Vector3(0.08, y, 0))
	_quad(f[0], f[1], f[2], f[3], Color(0.14, 0.14, 0.17), TRIM, Vector3.RIGHT, true)
	for k in 5:  # the fins along the roof's back edge
		var z := lerpf(-0.42, 0.42, k / 4.0)
		_slab([Vector3(-0.72, _roof(-0.72) - 0.02, z), Vector3(-0.92, _roof(-0.92) - 0.02, z), Vector3(-0.9, _roof(-0.92) + 0.07, z), Vector3(-0.84, _roof(-0.84) + 0.06, z)], Vector3(0, 0, 0.016), dark, TRIM)
	# the rally lamps: four in one low black pod across the front of the bonnet
	_loft([[-0.62, 0.0], [-0.5, 1.0], [0.5, 1.0], [0.62, 0.0]], func(z: float, f: float) -> Array:
		return [Vector3(1.78, 0.83, z), Vector3(1.93, 0.86 + 0.11 * f, z), Vector3(2.07, 0.86 + 0.1 * f, z), Vector3(2.1, 0.76, z)], dark, TRIM, Vector3(1.95, 0.8, 0))
	for z: float in LAMPS:
		_can(Vector3(2.15, 0.875, z), 0.108, 0.12, dark)
	# the bumper: a block of its own standing out from the nose, its corners cut back
	var half: float = d["wid"] * 0.5
	_loft([[-half * 1.0, -0.26], [-half * 0.93, -0.1], [-half * 0.72, 0.0], [half * 0.72, 0.0], [half * 0.93, -0.1], [half * 1.0, -0.26]], func(z: float, f: float) -> Array:
		return [Vector3(1.96 + f, 0.5, z), Vector3(BUMP + f - 0.03, 0.5, z), Vector3(BUMP + f, 0.46, z), Vector3(BUMP + f - 0.015, 0.2, z), Vector3(1.96 + f, 0.2, z)], d["paint"], PAINT, Vector3(1.9, 0.35, 0))
	# the splitter: one thin blade under it
	_loft([[-half * 1.04, -0.24], [-half * 0.95, -0.07], [-half * 0.72, 0.03], [half * 0.72, 0.03], [half * 0.95, -0.07], [half * 1.04, -0.24]], func(z: float, f: float) -> Array:
		return [Vector3(1.9 + f, 0.2, z), Vector3(BUMP + f + 0.06, 0.195, z), Vector3(BUMP + f + 0.06, 0.165, z), Vector3(1.9 + f, 0.165, z)], dark, TRIM, Vector3(1.9, 0.18, 0))
	for e: float in [1.0, -1.0]:  # two little blades on each corner
		for y2: float in [0.3, 0.4]:
			_slab([Vector3(BUMP - 0.24, y2 + 0.035, half * 0.99 * e), Vector3(BUMP - 0.06, y2, half * 0.93 * e), Vector3(BUMP - 0.07, y2, (half + 0.06) * e), Vector3(BUMP - 0.26, y2 + 0.035, (half + 0.07) * e)], Vector3(0, 0.014, 0), dark, TRIM)
	_can_back(Vector3(-2.26, 0.28, 0.52), 0.07, 0.12, chrome)


const LAMPS := [-0.42, -0.14, 0.14, 0.42]
const BUMP := 2.34  # how far out the bumper's face is

## A part stretched across the car: `keys` are [z, f] stations, and at(z, f) the outline there, all joined up and
## closed at both ends. (One skin, so the ink goes round the whole of it and not round every piece.)
func _loft(keys: Array, at: Callable, col: Color, kind: int, inside: Vector3) -> void:
	var last: Array = []
	for k in keys.size():
		var now: Array = at.call(float(keys[k][0]), float(keys[k][1]))
		if k > 0:
			var mid := Vector3(inside.x, inside.y, (float(keys[k][0]) + float(keys[k - 1][0])) * 0.5)
			for q in now.size() - 1:
				_quad(last[q], now[q], now[q + 1], last[q + 1], col, kind, mid)
		if k == 0 or k == keys.size() - 1:
			for q in range(1, now.size() - 1):
				_tri(now[0], now[q], now[q + 1], col, kind, Vector3(0, 0, -1.0 if k == 0 else 1.0), true)
		last = now


## A round can with its open face to the front (+x), or (below) to the back.
func _can(c: Vector3, rad: float, deep: float, col: Color, f := 1.0) -> void:
	for k in 14:
		var a0 := TAU * k / 14.0
		var a1 := TAU * (k + 1) / 14.0
		var u0 := Vector3(0, sin(a0), cos(a0)) * rad
		var u1 := Vector3(0, sin(a1), cos(a1)) * rad
		var back := Vector3(-deep * f, 0, 0)
		_quad(c + u0, c + u1, c + back + u1 * 0.7, c + back + u0 * 0.7, col, METAL if f < 0.0 else TRIM, c + back * 0.5)
		_tri(c, c + u0, c + u1, Color(0.16, 0.16, 0.19), TRIM, Vector3(f, 0, 0), true)


func _can_back(c: Vector3, rad: float, deep: float, col: Color) -> void:
	_can(c, rad, deep, col, -1.0)


func _rally_lines() -> void:
	var glass := Color(0.2, 0.25, 0.33)
	var dark := Color(0.19, 0.19, 0.22)
	var up := Vector3.UP
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0, e)
		var tilted := Vector3(0, 0.45, e).normalized()
		# the side windows, front door and back, and the small one behind
		_patch(func(u: float, v: float) -> Vector3: return _cab(lerpf(lerpf(-0.24, 0.8, u), lerpf(-0.22, 0.3, u), v), lerpf(0.13, 0.9, v), e, 0.006), 12, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		_patch(func(u: float, v: float) -> Vector3: return _cab(lerpf(lerpf(-1.0, -0.33, u), lerpf(-0.82, -0.31, u), v), lerpf(0.13, 0.9, v), e, 0.006), 10, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		_patch(func(u: float, v: float) -> Vector3: return _cab(lerpf(lerpf(-1.28, -1.06, u), lerpf(-0.95, -0.88, u), v), lerpf(0.18, 0.84, v), e, 0.006), 4, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted, 0.009)
		for dx: float in [0.74, -0.28]:  # the doors
			var pts := []
			for k in 6:
				pts.append(_side(dx, lerpf(0.28, _deck(dx) - 0.07, k / 5.0), e))
			_stroke(pts, out, 0.014)
		var rear := []  # the back door's edge, round the wheel
		for q: Vector2 in [Vector2(-1.02, 0.92), Vector2(-1.0, 0.8), Vector2(-0.9, 0.66), Vector2(-0.83, 0.5), Vector2(-0.82, 0.28)]:
			rear.append(_side(q.x, q.y, e))
		_stroke(rear, out, 0.014)
		for hx: float in [-0.1, -0.78]:
			_stroke([_side(hx, 0.8, e, 0.012), _side(hx - 0.15, 0.8, e, 0.012)], out, 0.03)
		for ax: float in [d["fa"], d["ra"]]:  # a crease round each swollen arch
			var arch := []
			for k in 13:
				var a := lerpf(0.12, PI - 0.12, k / 12.0)
				var rr: float = float(d["wheel_r"]) + 0.15
				arch.append(_side(ax + cos(a) * rr, float(d["wheel_r"]) + sin(a) * rr, e))
			_stroke(arch, out, 0.014)
		for k in 3:  # the vent behind the front wheel
			_stroke([_side(0.88 - k * 0.05, 0.5, e, 0.01), _side(0.85 - k * 0.05, 0.64, e, 0.01)], out, 0.022)
		var foot := []
		var eave := []
		for k in 25:
			var x := lerpf(-1.6, 1.0, k / 24.0)
			foot.append(_cab(x, 0.02, e, 0.006))
			eave.append(_cab(x, 1.0, e, 0.004) + up * 0.004)
		_stroke(foot, tilted, 0.012)
		_stroke(eave, tilted, 0.013)
		var hood := []
		var boot := []
		for k in 9:
			var x := lerpf(1.06, 2.1, k / 8.0)
			hood.append(_top(x, _w(x) * 0.8 * e))
			x = lerpf(-1.66, -2.12, k / 8.0)
			boot.append(_top(x, _w(x) * 0.8 * e))
		_stroke(hood, up, 0.013)
		_stroke(boot, up, 0.013)
		var v := [_top(1.3, 0.42 * e), _top(1.62, 0.36 * e), _top(1.62, 0.56 * e), _top(1.3, 0.6 * e)]  # the bonnet's side vents
		_vent(v, 3)
	_vent([_top(1.2, -0.24), _top(1.52, -0.2), _top(1.52, 0.2), _top(1.2, 0.24)], 4)  # and the big one in the middle
	var slope := Vector3(0.5, 0.85, 0).normalized()
	_patch(func(u: float, v: float) -> Vector3: return _lid(lerpf(0.98, 0.36, u), lerpf(-0.95, 0.95, v), 0.006), 12, 8, glass, GLASS, Vector3(0, 0.6, 0), slope)
	for e: float in [0.1, 0.62]:
		_stroke([_lid(0.97, e - 0.6, 0.014), _lid(0.88, e - 0.12, 0.014)], slope, 0.016)
	var back := Vector3(-0.55, 0.83, 0).normalized()
	_patch(func(u: float, v: float) -> Vector3: return _lid(lerpf(-1.56, -1.0, u), lerpf(-0.9, 0.9, v), 0.006), 12, 8, glass, GLASS, Vector3(0, 0.6, 0), back)
	for k in 4:  # the heater's lines in it
		var x := lerpf(-1.48, -1.1, k / 3.0)
		_stroke([_lid(x, -0.75, 0.012), _lid(x, 0.0, 0.012), _lid(x, 0.75, 0.012)], back, 0.006)
	for x: float in [-0.95]:
		_stroke([_lid(x, -0.95, 0.008), _lid(x, 0.0, 0.008), _lid(x, 0.95, 0.008)], up, 0.012)


## A dark opening with slats across it.
func _vent(q: Array, slats: int) -> void:
	var lift := Vector3(0, 0.003, 0)
	_quad(q[0] + lift, q[1] + lift, q[2] + lift, q[3] + lift, Color(0.17, 0.17, 0.2), FLAT, Vector3.UP, true)
	for k in slats:
		var t := (k + 1.0) / (slats + 1.0)
		var a: Vector3 = (q[0] as Vector3).lerp(q[1], t) + lift * 2.0
		var b: Vector3 = (q[3] as Vector3).lerp(q[2], t) + lift * 2.0
		var w := Vector3(0.009, 0, 0)
		_quad(a - w, b - w, b + w, a + w, Color(0.45, 0.45, 0.5), FLAT, Vector3.UP, true)
	_stroke([q[0] + lift * 2.0, q[1] + lift * 2.0, q[2] + lift * 2.0, q[3] + lift * 2.0, q[0] + lift * 2.0], Vector3.UP, 0.012)


## A flat shape on the front at x, its corners as (z, y), with an ink line round it.
func _plate(pts: Array, x: float, col: Color, line := 0.015) -> void:
	var at := []
	var flat := PackedVector2Array()
	for p: Vector2 in pts:
		at.append(Vector3(x, p.y, p.x))
		flat.append(p)
	var idx := Geometry2D.triangulate_polygon(flat)
	for k in range(0, idx.size(), 3):
		_tri(at[idx[k]], at[idx[k + 1]], at[idx[k + 2]], col, FLAT, Vector3.RIGHT, true)
	if line > 0.0:
		for k in at.size():
			_stroke([at[k] + Vector3(0.002, 0, 0), at[(k + 1) % at.size()] + Vector3(0.002, 0, 0)], Vector3.RIGHT, line)


## A lamp round a corner of the nose (f 1) or the tail (-1), from z0 out to z1, its lower and upper edges rising
## from their first height to their second.
func _corner(z0: float, z1: float, e: float, f: float, low: Array, high: Array, col: Color) -> void:
	var out := Vector3(f, 0, 0)
	var a := []
	var b := []
	for k in 9:
		var t := k / 8.0
		var z := lerpf(z0, z1, t) * e
		a.append(_end(z, lerpf(low[0], low[1], t), f) + out * 0.012)
		b.append(_end(z, lerpf(high[0], high[1], t), f) + out * 0.012)
	for k in 8:
		_quad(a[k], a[k + 1], b[k + 1], b[k], col, FLAT, (out + Vector3(0, 0, e * 0.5)).normalized(), true)
	var round := a.duplicate()
	var top := b.duplicate()
	top.reverse()
	round.append_array(top)
	round.append(a[0])
	_stroke(round, (out + Vector3(0, 0, e * 0.4)).normalized(), 0.016)


func _rally_ends() -> void:
	var dark := Color(0.17, 0.17, 0.2)
	var fwd := Vector3.RIGHT
	var aft := Vector3.LEFT
	var half: float = d["wid"] * 0.5
	var silver := Color(0.74, 0.75, 0.79)
	# the grille between the headlights: black, two bars, a gold bolt in the middle
	var gx := _end(0.0, 0.0, 1.0).x + 0.012
	_plate([Vector2(-0.34, 0.525), Vector2(0.34, 0.525), Vector2(0.4, 0.675), Vector2(-0.4, 0.675)], gx, dark)
	for y: float in [0.575, 0.63]:
		_plate([Vector2(-0.35, y - 0.007), Vector2(0.35, y - 0.007), Vector2(0.35, y + 0.007), Vector2(-0.35, y + 0.007)], gx + 0.004, silver, 0.0)
	_plate([Vector2(-0.015, 0.62), Vector2(0.06, 0.69), Vector2(0.03, 0.62), Vector2(0.07, 0.62), Vector2(-0.045, 0.505), Vector2(-0.005, 0.585), Vector2(-0.06, 0.585), Vector2(0.0, 0.69)], gx + 0.01, Color(0.97, 0.74, 0.25), 0.009)
	# the bumper's mouth, with the silver cooler behind its bars
	var bx := BUMP + 0.004
	_plate([Vector2(-0.46, 0.225), Vector2(0.46, 0.225), Vector2(0.38, 0.425), Vector2(-0.38, 0.425)], bx, dark)
	_plate([Vector2(-0.36, 0.265), Vector2(0.36, 0.265), Vector2(0.32, 0.385), Vector2(-0.32, 0.385)], bx + 0.004, silver, 0.008)
	for k in 4:
		var y := 0.283 + k * 0.026
		_stroke([Vector3(bx + 0.01, y, -0.335), Vector3(bx + 0.01, y, 0.335)], fwd, 0.011)
	for k in 2:
		var z := -0.12 + k * 0.24
		_stroke([Vector3(bx + 0.012, 0.23, z), Vector3(bx + 0.012, 0.42, z)], fwd, 0.02)
	for e: float in [1.0, -1.0]:
		# the headlights: a black housing cut like a blade, two round lamps in it, a gold line under them
		var hx := func(z: float) -> float: return _end(z, 0.0, 1.0).x + 0.012
		var low := []  # (many short pieces, so that it follows the corner and doesn't sink into it)
		var high := []
		for k in 15:
			var t := k / 14.0
			var z := lerpf(0.42, 0.888, 1.0 - (1.0 - t) * (1.0 - t))
			low.append(Vector3(float(hx.call(z)), 0.515 + 0.1 * t * t, z * e))
			high.append(Vector3(float(hx.call(z)), 0.665 + 0.075 * t, z * e))
		var line := []
		for k in 14:
			_quad(low[k], low[k + 1], high[k + 1], high[k], dark, FLAT, (fwd + Vector3(0, 0, e * 0.4)).normalized(), true)
			line.append((low[k] as Vector3) + Vector3(0.006, 0.014, 0))
		for k in 13:
			_quad(line[k], line[k + 1], line[k + 1] + Vector3(0, 0.022, 0), line[k] + Vector3(0, 0.022, 0), Color(0.97, 0.74, 0.25), FLAT, fwd, true)
		var round := low.duplicate()
		var upper := high.duplicate()
		upper.reverse()
		round.append_array(upper)
		round.append(low[0])
		_stroke(round, fwd, 0.016)
		for l: Array in [[0.53, 0.618, 0.062], [0.695, 0.645, 0.066]]:
			var p := Vector3(float(hx.call(float(l[0]) + float(l[2]) * 0.6)) + 0.022, l[1], float(l[0]) * e)
			_disc(p, l[2], fwd, silver)
			_disc(p + fwd * 0.004, float(l[2]) * 0.78, fwd, Color(1.0, 0.96, 0.82))
			_round_line(p + fwd * 0.008, l[2], fwd, 0.01)
		# the ducts at the bumper's corners, a round fog lamp in each
		_plate([Vector2(0.52 * e, 0.235), Vector2(0.64 * e, 0.235), Vector2(0.64 * e, 0.43), Vector2(0.47 * e, 0.43)], bx, dark)
		var fog := Vector3(bx + 0.008, 0.335, 0.565 * e)
		_disc(fog, 0.056, fwd, Color(0.97, 0.74, 0.25))
		_disc(fog + fwd * 0.004, 0.03, fwd, Color(1.0, 0.95, 0.78))
		_round_line(fog + fwd * 0.006, 0.056, fwd, 0.01)
	for z: float in LAMPS:  # the rally lamps, taped across against the stones
		var p := Vector3(2.156, 0.875, z)
		_disc(p, 0.092, fwd, Color(0.97, 0.78, 0.3))
		_disc(p + fwd * 0.004, 0.06, fwd, Color(1.0, 0.95, 0.78))
		_round_line(p + fwd * 0.008, 0.106, fwd, 0.012)
		for a: float in [0.8, -0.8]:
			var u := Vector3(0, sin(a), cos(a)) * 0.088
			_stroke([p + fwd * 0.01 - u, p + fwd * 0.01 + u], fwd, 0.018)
	for e: float in [1.0, -1.0]:
		_corner(0.38, 0.85, e, -1.0, [0.68, 0.66], [0.8, 0.84], Color(0.19, 0.13, 0.17))  # the tail lights: broad, with two round lamps in each
		for z: float in [0.5, 0.68]:
			var p := _end(z * e, 0.75, -1.0) + aft * 0.02
			_disc(p, 0.062, aft, Color(0.97, 0.32, 0.22) if z > 0.6 else Color(1.0, 0.86, 0.7))
			_round_line(p + aft * 0.006, 0.062, aft, 0.011)
	_face(0.55, 0.22, 0.33, -1.0, dark)
	_quad(_end(-0.22, 0.5, -1.0) + aft * 0.01, _end(0.22, 0.5, -1.0) + aft * 0.01, _end(0.22, 0.61, -1.0) + aft * 0.01, _end(-0.22, 0.61, -1.0) + aft * 0.01, Color(0.95, 0.93, 0.86), FLAT, aft, true)


# --- the night coupé ---

const NOSE := 2.4  # how far out this one's bumper is


func _night_bits() -> void:
	var dark := Color(0.2, 0.2, 0.24)
	var half: float = d["wid"] * 0.5
	var wr: float = d["wheel_r"]
	for e: float in [1.0, -1.0]:
		for ax: float in [d["fa"], d["ra"]]:  # the arches, bolted on: a square-cut band over each wheel
			var last: Array = []
			var n := 18
			for k in n + 1:
				var a := lerpf(-0.12, PI + 0.12, float(k) / n)
				var u := Vector3(cos(a), sin(a), 0.0)
				var c := Vector3(ax, wr, 0.0)
				var zi := (_w(ax) - 0.1) * e
				var zo := (half + 0.085) * e
				var now := [c + u * (wr + 0.045) + Vector3(0, 0, zi), c + u * (wr + 0.045) + Vector3(0, 0, zo), c + u * (wr + 0.125) + Vector3(0, 0, zo - 0.012 * e), c + u * (wr + 0.15) + Vector3(0, 0, zi)]
				if k > 0:
					_quad(last[0], now[0], now[1], last[1], dark, TRIM, -u, true)
					_quad(last[1], now[1], now[2], last[2], d["paint"], PAINT, Vector3(0, 0, e), true)
					_quad(last[2], now[2], now[3], last[3], d["paint"], PAINT, u, true)
				if k == 0 or k == n:
					_quad(now[0], now[1], now[2], now[3], d["paint"], PAINT, Vector3(0, -1, 0), true)
				last = now
		_slab([Vector3(-0.8, 0.22, (half - 0.02) * e), Vector3(0.82, 0.22, (half - 0.02) * e), Vector3(0.82, 0.22, (half + 0.07) * e), Vector3(-0.8, 0.22, (half + 0.07) * e)], Vector3(0, 0.03, 0), dark, TRIM)  # the skirts
		_box(Vector3(0.6, _deck(0.6) + 0.04, (_w(0.6) + 0.03) * e), Vector3(0.02, 0.015, 0.07), dark, TRIM)  # the mirrors
		_box(Vector3(0.58, _deck(0.6) + 0.085, (_w(0.6) + 0.12) * e), Vector3(0.05, 0.045, 0.075), d["cream"], FLAT)
		_slab([Vector3(-1.86, 0.94, 0.36 * e), Vector3(-1.72, 0.94, 0.36 * e), Vector3(-1.98, 1.3, 0.36 * e), Vector3(-2.08, 1.26, 0.36 * e)], Vector3(0, 0, 0.028 * e), dark, TRIM)  # the wing's two necks
		for y2: float in [0.31, 0.42]:  # blades on the bumper's corners
			_slab([Vector3(NOSE - 0.26, y2 + 0.045, half * 0.97 * e), Vector3(NOSE - 0.06, y2, half * 0.9 * e), Vector3(NOSE - 0.08, y2, (half + 0.07) * e), Vector3(NOSE - 0.28, y2 + 0.045, (half + 0.08) * e)], Vector3(0, 0.014, 0), dark, TRIM)
	# the wing: a crescent lying on its back, its horns swept behind
	var keys: Array = []
	for k in 25:
		keys.append([lerpf(-0.98, 0.98, k / 24.0), 0.0])
	_loft(keys, func(z: float, _f: float) -> Array:
		var t := absf(z) / 0.98
		var front := -1.82 - 0.66 * (1.0 - sqrt(maxf(0.0, 1.0 - t * t * 0.98)))
		var back := -2.17 - 0.31 * (1.0 - sqrt(maxf(0.0, 1.0 - t * t * 0.98)))
		back = minf(back, front - 0.004)
		var up := 1.31 + 0.05 * t * t
		return [Vector3(front, up - 0.012, z), Vector3(front, up, z), Vector3(back, up + 0.045 * (1.0 - t), z), Vector3(back, up + 0.02 * (1.0 - t) - 0.012, z), Vector3(front, up - 0.012, z)], d["cream"], METAL, Vector3(-2.0, 1.31, 0))
	# the bumper and the splitter
	_loft([[-half, -0.24], [-half * 0.94, -0.09], [-half * 0.78, 0.0], [half * 0.78, 0.0], [half * 0.94, -0.09], [half, -0.24]], func(z: float, f: float) -> Array:
		return [Vector3(2.0 + f, 0.47, z), Vector3(NOSE + f - 0.04, 0.47, z), Vector3(NOSE + f, 0.43, z), Vector3(NOSE + f - 0.02, 0.2, z), Vector3(2.0 + f, 0.2, z)], d["paint"], PAINT, Vector3(1.9, 0.34, 0))
	_loft([[-half * 1.07, -0.26], [-half * 0.98, -0.06], [-half * 0.75, 0.04], [half * 0.75, 0.04], [half * 0.98, -0.06], [half * 1.07, -0.26]], func(z: float, f: float) -> Array:
		return [Vector3(1.94 + f, 0.2, z), Vector3(NOSE + f + 0.07, 0.195, z), Vector3(NOSE + f + 0.07, 0.165, z), Vector3(1.94 + f, 0.165, z)], dark, TRIM, Vector3(1.9, 0.18, 0))
	# the moon in the nose: a drum set through the bonnet's edge, with the mist crossing in front of it
	var c0 := MOON + Vector3(-0.42, 0, 0)
	for k in 28:
		var a0 := TAU * k / 28.0
		var a1 := TAU * (k + 1) / 28.0
		var u0 := Vector3(0, sin(a0), cos(a0)) * MOON_R
		var u1 := Vector3(0, sin(a1), cos(a1)) * MOON_R
		_quad(MOON + u0, MOON + u1, c0 + u1, c0 + u0, d["paint"], TRIM, MOON + Vector3(-0.2, 0, 0))
		_tri(MOON, MOON + u0, MOON + u1, d["cream"], FLAT, Vector3.RIGHT, true)
	for b: Array in [[0.6, -0.8, -0.12, -0.06], [0.54, 0.12, 0.8, -0.06], [0.425, -0.36, 0.1, 0.03]]:  # (two run behind it, one across)
		_bar(MOON.x + 0.03 + float(b[3]), b[0], b[1], b[2], 0.023)
	for z: float in [-0.095, 0.095]:  # two pipes side by side in the middle
		_can_back(Vector3(-2.38, 0.33, z), 0.085, 0.16, Color(0.8, 0.8, 0.84))
	for k in 5:  # the fins under the tail
		_slab([Vector3(-2.05, 0.16, -0.6 + k * 0.3), Vector3(-2.4, 0.16, -0.6 + k * 0.3), Vector3(-2.36, 0.27, -0.6 + k * 0.3), Vector3(-2.05, 0.24, -0.6 + k * 0.3)], Vector3(0, 0, 0.016), dark, TRIM)


const HINGE := Vector3(1.72, 0.795, 0.6)  # where a headlight folds, at its back edge
const FOLD := -0.655  # how far it turns to lie shut, its top level with the bonnet


## A pop-up headlight, standing open: a wedge with two round lamps in its dark face. Gives how much of it is outlined.
func _popup(e: float) -> int:
	var zc := HINGE.z * e
	_loft([[zc - 0.17, 0.0], [zc + 0.17, 0.0]], func(z: float, _f: float) -> Array:
		return [Vector3(1.72, 0.79, z), Vector3(1.76, 0.84, z), Vector3(2.03, 0.985, z), Vector3(2.08, 0.975, z), Vector3(2.1, 0.66, z)], d["paint"], PAINT, Vector3(1.95, 0.8, 0))
	var upto := verts.size()
	var fwd := Vector3.RIGHT
	var fx := 2.106
	_plate([Vector2(zc - 0.145, 0.79), Vector2(zc + 0.145, 0.79), Vector2(zc + 0.145, 0.95), Vector2(zc - 0.145, 0.95)], fx - 0.004, Color(0.14, 0.14, 0.19), 0.012)
	for dz: float in [-0.07, 0.07]:
		_disc(Vector3(fx + 0.002, 0.87, zc + dz), 0.06, fwd, Color(0.8, 0.8, 0.86))
		_disc(Vector3(fx + 0.006, 0.87, zc + dz), 0.048, fwd, Color(1.0, 0.95, 0.74))
		_round_line(Vector3(fx + 0.009, 0.87, zc + dz), 0.06, fwd, 0.01)
	return upto


const MOON := Vector3(2.44, 0.52, 0.0)
const MOON_R := 0.245


## A bar of mist across the nose: round-ended, standing out from what's behind it.
func _bar(x: float, y: float, z0: float, z1: float, rad: float) -> void:
	var pts := []
	for k in 9:
		var a := PI * 0.5 + PI * k / 8.0
		pts.append(Vector3(x, y + sin(a) * rad, z0 + rad + cos(a) * rad))
	for k in 9:
		var a := -PI * 0.5 + PI * k / 8.0
		pts.append(Vector3(x, y + sin(a) * rad, z1 - rad + cos(a) * rad))
	if absf(z1 - z0) > 0.5:  # a long one: in many short pieces, lying along the nose as it curves round
		var run := 14
		pts.clear()
		for k in run + 1:
			pts.append(Vector3(0, y + rad * sqrt(minf(1.0, 5.0 * minf(k, run - k) / run + 0.1)), lerpf(z0, z1, float(k) / run)))
		for k in run + 1:
			pts.append(Vector3(0, 2.0 * y - (pts[run - k] as Vector3).y, (pts[run - k] as Vector3).z))
		for q in pts.size():
			pts[q] = Vector3(_end((pts[q] as Vector3).z, 0.0, 1.0).x + 0.035, (pts[q] as Vector3).y, (pts[q] as Vector3).z)
	var deep := Vector3(-0.05, 0, 0)
	var mid := Vector3(x - 0.02, y, (z0 + z1) * 0.5)
	for k in pts.size():
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % pts.size()]
		_quad(a, b, b + deep, a + deep, d["dusk"], FLAT, mid)
	var n := pts.size()
	for k in n / 2 - 1:
		_quad(pts[k], pts[k + 1], pts[n - 2 - k], pts[n - 1 - k], d["dusk"], FLAT, Vector3.RIGHT, true)


## A blade or a plume laid on the side: through the points (x, y), as wide as `wid` in the middle, running to nothing.
func _blade(a: Vector2, b: Vector2, c: Vector2, wid: float, e: float, col: Color, off: float) -> void:
	var last: Array = []
	for k in 13:
		var t := k / 12.0
		var p := a.lerp(b, t).lerp(b.lerp(c, t), t)
		var tan := ((b - a).lerp(c - b, t)).normalized()
		var n := Vector2(-tan.y, tan.x) * wid * 0.5 * pow(sin(PI * clampf(t * 0.86 + 0.14, 0.0, 1.0)), 0.8)
		var now := [_side(p.x + n.x, p.y + n.y, e, off), _side(p.x - n.x, p.y - n.y, e, off)]
		if k > 0:
			_quad(last[0], now[0], now[1], last[1], col, FLAT, Vector3(0, 0, e), true)
		last = now


## Pampas grass in the moonlight: clumps of it along the side, blown towards the tail, thick behind the front wheel
## and by the back one, thin between. Where it would cross a wheel's arch there is none.
func _grass(e: float) -> void:
	var dim := Color(0.36, 0.34, 0.62)
	var lit := Color(0.72, 0.67, 0.86)
	var tip: Color = d["cream"]
	for k in 46:  # the leaves: long, thin, bending over
		var x := lerpf(-0.78, 0.84, k / 45.0) + r.randf_range(-0.03, 0.03)
		var tall := (0.15 + 0.2 * absf(sin(x * 2.3 + 0.7))) * r.randf_range(0.6, 1.15)
		var lean := tall * r.randf_range(0.3, 1.0)
		_blade(Vector2(x, 0.25), Vector2(x - lean * 0.15, 0.25 + tall * 0.8), Vector2(maxf(-0.84, x - lean), 0.25 + tall), 0.017, e, dim if k % 3 else lit, 0.007 + 0.0006 * (k % 5))
	for s: Array in [[0.74, 0.42, 0.26], [0.62, 0.3, 0.2], [0.3, 0.25, 0.22], [0.08, 0.4, 0.3], [-0.06, 0.31, 0.24], [-0.4, 0.42, 0.27], [-0.5, 0.3, 0.2], [-0.62, 0.36, 0.17]]:  # the plumes on their stalks
		var foot := Vector2(s[0], 0.25)
		var head := foot + Vector2(-float(s[2]) * 0.45, s[1])
		_blade(foot, foot + Vector2(-0.01, float(s[1]) * 0.6), head, 0.009, e, lit, 0.011)
		for q in 11:  # each plume: fine hairs off one side of the drooping end
			var t := q / 10.0
			var at := head + Vector2(-t * float(s[2]) * 0.55, 0.035 * sin(t * PI * 0.8) - 0.03 * t)
			var run := r.randf_range(0.07, 0.11) * (1.0 - 0.45 * t)
			_blade(at, at + Vector2(-run * 0.5, 0.012), at + Vector2(-run, r.randf_range(-0.045, -0.012)), 0.013, e, tip if q % 3 else Color(1.0, 0.96, 0.84), 0.013 + 0.0004 * q)


func _night_lines() -> void:
	var glass := Color(0.17, 0.2, 0.29)
	var up := Vector3.UP
	var wr: float = d["wheel_r"]
	var half: float = d["wid"] * 0.5
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0, e)
		var tilted := Vector3(0, 0.45, e).normalized()
		_patch(func(u: float, v: float) -> Vector3: return _cab(lerpf(lerpf(-0.52, 0.62, u), lerpf(-0.48, 0.12, u), v), lerpf(0.14, 0.9, v), e, 0.006), 12, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		_patch(func(u: float, v: float) -> Vector3: return _cab(lerpf(lerpf(-1.12, -0.62, u), lerpf(-0.86, -0.58, u), v), lerpf(0.16, 0.88, v), e, 0.006), 8, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		_grass(e)
		for dx: float in [0.6, -0.6]:  # one long door
			var pts := []
			for k in 6:
				pts.append(_side(dx, lerpf(0.28, _deck(dx) - 0.07, k / 5.0), e))
			_stroke(pts, out, 0.014)
		_stroke([_side(-0.38, 0.79, e, 0.012), _side(-0.54, 0.79, e, 0.012)], out, 0.03)
		for ax: float in [d["fa"], d["ra"]]:  # the arches' bolts
			for k in 5:
				var a := lerpf(0.35, PI - 0.35, k / 4.0)
				_disc(Vector3(ax + cos(a) * (wr + 0.087), wr + sin(a) * (wr + 0.087), (half + 0.092) * e), 0.014, out, d["cream"], 7)
		var foot := []
		var eave := []
		for k in 25:
			var x := lerpf(-1.48, 0.82, k / 24.0)
			foot.append(_cab(x, 0.02, e, 0.006))
			eave.append(_cab(x, 1.0, e, 0.004) + up * 0.004)
		_stroke(foot, tilted, 0.012)
		_stroke(eave, tilted, 0.013)
		var hood := []
		var boot := []
		for k in 9:
			var x := lerpf(0.9, 2.16, k / 8.0)
			hood.append(_top(x, _w(x) * 0.8 * e))
			x = lerpf(-1.54, -2.2, k / 8.0)
			boot.append(_top(x, _w(x) * 0.8 * e))
		_stroke(hood, up, 0.013)
		_stroke(boot, up, 0.013)
		_vent([_top(1.2, 0.18 * e), _top(1.56, 0.12 * e), _top(1.5, 0.46 * e), _top(1.24, 0.5 * e)], 4)  # two vents in the bonnet, leaning together
	var lead := []  # the wing's own edges
	var trail := []
	for k in 33:
		var z := lerpf(-0.98, 0.98, k / 32.0)
		var t := absf(z) / 0.98
		var c := 1.0 - sqrt(maxf(0.0, 1.0 - t * t * 0.98))
		lead.append(Vector3(-1.82 - 0.66 * c, 1.316 + 0.05 * t * t, z))
		trail.append(Vector3(minf(-2.17 - 0.31 * c, -1.824 - 0.66 * c), 1.361 + 0.05 * t * t - 0.045 * t, z))
	_stroke(lead, up, 0.03)
	_stroke(trail, up, 0.03)
	var slope := Vector3(0.5, 0.85, 0).normalized()
	_patch(func(u: float, v: float) -> Vector3: return _lid(lerpf(0.8, 0.14, u), lerpf(-0.95, 0.95, v), 0.006), 12, 8, glass, GLASS, Vector3(0, 0.6, 0), slope)
	for e: float in [0.1, 0.62]:
		_stroke([_lid(0.79, e - 0.6, 0.014), _lid(0.69, e - 0.12, 0.014)], slope, 0.016)
	var back := Vector3(-0.5, 0.86, 0).normalized()
	_patch(func(u: float, v: float) -> Vector3: return _lid(lerpf(-1.44, -0.9, u), lerpf(-0.9, 0.9, v), 0.006), 12, 8, glass, GLASS, Vector3(0, 0.6, 0), back)


## A crescent on the nose (f 1) or the tail (-1): open towards the middle of the car.
func _crescent(c: Vector3, rad: float, e: float, f: float, col: Color) -> void:
	var out := Vector3(f, 0, 0)
	var rim := []
	var inner := []
	for k in 17:
		var a := lerpf(-1.9, 1.9, k / 16.0)
		rim.append(c + Vector3(0, sin(a), cos(a) * e) * rad)
		var t := absf(a) / 1.9
		inner.append(c + Vector3(0, sin(a) * lerpf(0.72, 1.0, t * t), (cos(a) * 0.72 - 0.1 + (cos(1.9) - cos(1.9) * 0.72 + 0.1) * t * t) * e) * rad)
	for k in 16:
		_quad(rim[k], rim[k + 1], inner[k + 1], inner[k], col, FLAT, out, true)
	var lift := out * 0.004
	for line: Array in [rim, inner]:
		_stroke(line.map(func(p: Vector3) -> Vector3: return p + lift), out, 0.011)


func _night_ends() -> void:
	var dark := Color(0.14, 0.14, 0.19)
	var fwd := Vector3.RIGHT
	var aft := Vector3.LEFT
	var glow := Color(1.0, 0.95, 0.74)
	_corner(0.0, 0.87, 1.0, 1.0, [0.485, 0.51], [0.655, 0.7], dark)  # one dark visor right across the nose, and in it two crescents
	_corner(0.0, 0.87, -1.0, 1.0, [0.485, 0.51], [0.655, 0.7], dark)
	for m: Array in [[0.07, 0.11, 0.06], [-0.07, -0.01, 0.045], [0.12, -0.1, 0.04], [-0.05, 0.17, 0.026], [0.0, -0.15, 0.05], [0.04, 0.0, 0.02]]:  # the moon's seas
		_disc(MOON + Vector3(0.004, m[1], m[0]), m[2], fwd, Color(0.9, 0.78, 0.52), 14)
	_round_line(MOON + fwd * 0.006, MOON_R, fwd, 0.014)
	var bx := NOSE + 0.004
	for e: float in [1.0, -1.0]:
		_plate([Vector2(0.33 * e, 0.225), Vector2(0.68 * e, 0.225), Vector2(0.64 * e, 0.4), Vector2(0.33 * e, 0.4)], bx, dark)  # a deep intake either side of it
		for k in 3:
			var y := 0.265 + k * 0.046
			_stroke([Vector3(bx + 0.006, y, 0.36 * e), Vector3(bx + 0.006, y, 0.62 * e)], fwd, 0.011)
			_plate([Vector2(0.36 * e, y + 0.006), Vector2(0.63 * e, y + 0.006), Vector2(0.63 * e, y + 0.02), Vector2(0.36 * e, y + 0.02)], bx + 0.004, Color(0.5, 0.5, 0.62), 0.0)
		_stroke([_top(1.7, 0.42 * e), _top(1.7, 0.78 * e)], Vector3.UP, 0.012)  # the edge it folds down into
	_corner(0.0, 0.86, 1.0, -1.0, [0.62, 0.62], [0.82, 0.84], dark)  # the tail: one dark band with two red crescents
	_corner(0.0, 0.86, -1.0, -1.0, [0.62, 0.62], [0.82, 0.84], dark)
	for e: float in [1.0, -1.0]:
		for q: Array in [[0.7, 0.088], [0.46, 0.066]]:
			var p := _end(float(q[0]) * e, 0.725, -1.0)
			p.x -= 0.018
			_crescent(p, q[1], e, -1.0, Color(0.98, 0.3, 0.27))
	_face(0.62, 0.22, 0.44, -1.0, dark)
	_quad(_end(-0.2, 0.5, -1.0) + aft * 0.01, _end(0.2, 0.5, -1.0) + aft * 0.01, _end(0.2, 0.6, -1.0) + aft * 0.01, _end(-0.2, 0.6, -1.0) + aft * 0.01, Color(0.95, 0.93, 0.86), FLAT, aft, true)


# --- the blade ---

const B_WIDE := [[-2.15, 0.84], [-1.85, 0.94], [-1.3, 0.995], [-0.65, 0.86], [-0.1, 0.83], [0.6, 0.88], [1.42, 0.98], [1.85, 0.93], [2.08, 0.76], [2.36, 0.0]]
const B_CREST := [[-2.15, 0.9], [-1.75, 0.985], [-1.3, 1.01], [-0.7, 0.87], [0.0, 0.8], [0.7, 0.86], [1.35, 0.945], [1.7, 0.89], [2.08, 0.66], [2.36, 0.43]]
const B_EDGE := [[-2.15, 0.68], [-1.3, 0.7], [-0.2, 0.55], [0.8, 0.58], [1.42, 0.66], [2.08, 0.5], [2.36, 0.4]]
const B_FOOT := [[-2.15, 0.3], [-1.9, 0.19], [1.95, 0.17], [2.12, 0.2], [2.36, 0.37]]
const B_CABIN := [[-2.0, 0.16], [-1.35, 0.46], [-0.7, 0.66], [-0.1, 0.71], [0.66, 0.66]]  # half its width at the foot


func _straight(keys: Array, x: float) -> float:
	for i in range(1, keys.size()):
		if x <= float(keys[i][0]):
			return lerpf(keys[i - 1][1], keys[i][1], clampf((x - float(keys[i - 1][0])) / (float(keys[i][0]) - float(keys[i - 1][0])), 0.0, 1.0))
	return keys[-1][1]


## Its cross-section at x, one side: underneath, the sill, the edge (its widest), the shoulder's crest, the valley
## beside the bonnet, the ridge down the middle.
func _blade_section(x: float) -> Array:
	var w := _straight(B_WIDE, x)
	var foot := _straight(B_FOOT, x)
	var wr: float = d["wheel_r"]
	for ax: float in [d["fa"], d["ra"]]:
		var ar := wr + 0.055
		if absf(x - ax) < ar:
			foot = maxf(foot, wr + sqrt(ar * ar - (x - ax) * (x - ax)))
	var edge := maxf(_straight(B_EDGE, x), foot + 0.03)
	var crest := maxf(_straight(B_CREST, x), edge + 0.015)
	var deck := _straight(d["deck"], x)
	var ridge := 0.055 * clampf((2.36 - x) / 0.5, 0.0, 1.0)
	return [Vector3(x, minf(foot, 0.22), 0.0), Vector3(x, foot, w * 0.93), Vector3(x, edge, w), Vector3(x, crest, w * 0.83), Vector3(x, minf(deck, crest), w * 0.56), Vector3(x, deck + ridge, 0.0)]


## A point on its skin: x along, f round it (1 the sill, 2 the edge, 3 the crest, 4 the valley, 5 the ridge), `off` out from it.
func _skin(x: float, f: float, e: float, off := 0.006) -> Vector3:
	var at := func(xx: float, ff: float) -> Vector3:
		if d.get("gale", false) or d.get("koi", false) or d.get("wolf", false):
			return _gale_at(xx, ff)
		var s := _blade_section(xx)
		var k := clampi(int(ff), 0, 4)
		return (s[k] as Vector3).lerp(s[k + 1], ff - k)
	var p: Vector3 = at.call(x, f)
	var n: Vector3 = ((at.call(x + 0.01, f) as Vector3) - at.call(x - 0.01, f)).cross((at.call(x, minf(5.0, f + 0.02)) as Vector3) - at.call(x, maxf(1.0, f - 0.02))).normalized()
	if n.dot(Vector3(0.0, 0.25, 1.0)) < 0.0:
		n = -n
	return _m(p + n * off, e)


func _blade_body() -> void:
	var xs: Array = []
	for i in 131:
		xs.append(lerpf(-2.15, 2.36, i / 130.0))
	for k: Array in B_WIDE + B_CREST:  # (a station at every fold, so the planes meet in a clean line)
		if not xs.has(float(k[0])):
			xs.append(float(k[0]))
	xs.sort()
	var last: Array = []
	for i in xs.size():
		var x: float = xs[i]
		var now := _blade_section(x)
		if i > 0:
			for k in 5:
				for e: float in [1.0, -1.0]:
					_quad(_m(last[k], e), _m(now[k], e), _m(now[k + 1], e), _m(last[k + 1], e), Color(0.2, 0.2, 0.24) if k == 0 else d["paint"], TRIM if k == 0 else PAINT, Vector3(x, 0.5, 0.0))
		last = now
	var tail := _blade_section(-2.15)
	for k in range(1, 5):
		for e: float in [1.0, -1.0]:
			_tri(_m(tail[0], e), _m(tail[k], e), _m(tail[k + 1], e), d["paint"], PAINT, Vector3.LEFT, true)
	last = []
	for i in 61:  # the cabin
		var x := lerpf(-2.0, 0.66, i / 60.0)
		var now := [_hut(x, 0.0, 1.0), _hut(x, 1.0, 1.0), _hut(x, 2.0, 1.0)]
		if i > 0:
			for k in 2:
				for e: float in [1.0, -1.0]:
					_quad(_m(last[k], e), _m(now[k], e), _m(now[k + 1], e), _m(last[k + 1], e), d["paint"], PAINT, Vector3(x, 0.6, 0.0))
		last = now


## A point on the cabin: f 0 its foot, 1 the edge of the roof, 2 the ridge down its middle.
func _hut(x: float, f: float, e: float, off := 0.0) -> Vector3:
	var w := _straight(B_CABIN, x)
	var foot := _straight(d["deck"], x) - 0.03
	var top := maxf(_curve(d["roof"], x), foot + 0.01)
	var side := clampf((x - 0.0) / 0.66, 0.0, 1.0)
	var a := Vector3(x, foot, w)
	var b := Vector3(x, lerpf(foot, top, 0.86), w * lerpf(0.7, 0.94, side))
	var c := Vector3(x, top + 0.012, 0.0)
	var p := a.lerp(b, f) if f <= 1.0 else b.lerp(c, f - 1.0)
	return _m(p + (Vector3(0, 0.4, 0.9) if f < 1.0 else Vector3(0, 1, 0)) * off, e)


const GUARD := -0.66  # where the sword's guard stands, at the back of the roof


## The height of the car's middle line at x.
func _spine(x: float) -> float:
	var y := _straight(d["deck"], x) + 0.055 * clampf((2.36 - x) / 0.5, 0.0, 1.0)
	return maxf(y, _curve(d["roof"], x) + 0.012) if x < 0.66 else y


## The sword the car is built round: its blade over the roof and the bonnet and out past the nose, a gold guard
## standing on the roof, its grip down between the back windows.
func _sword() -> void:
	var steel: Color = d["cream"]
	var gold := Color(0.85, 0.64, 0.27)
	var last: Array = []
	for k in 91:
		var x := lerpf(GUARD, 2.56, k / 90.0)
		var y := _spine(x)
		var along := clampf((x + 0.15) / 2.71, 0.0, 1.0)  # (one long line from the roof to its point: clear of the glass, and of the nose as that falls away)
		if along > 0.0:
			y = maxf(y, lerpf(_spine(-0.15), 0.67, along) - 0.075 * sin(PI * along))
		var tip := clampf((2.56 - x) / 0.42, 0.0, 1.0)
		var bend := 0.03 * sin((x + 0.66) * 0.95)
		var back := -0.135 + bend
		var edge := back + 0.27 * sqrt(tip) * lerpf(1.0, 0.84, clampf((x + 0.66) / 3.0, 0.0, 1.0)) + 0.002
		var wid := edge - back
		var ham := 0.6 + 0.035 * sin(x * 5.1) + 0.03 * sin(x * 11.3 + 1.0) + 0.025 * sin(x * 23.0)  # (the temper line)
		var h := 0.065 * minf(1.0, tip * 2.0 + 0.1)
		var now := [Vector3(x, y - 0.05, back), Vector3(x, y + h * 0.6, back), Vector3(x, y + h, back + wid * 0.3), Vector3(x, y + h * lerpf(1.0, 0.35, (ham - 0.3) / 0.7), back + wid * ham), Vector3(x, y + h * 0.35, edge), Vector3(x, y - 0.05, edge)]
		if k > 0:
			for q in 5:
				var col: Color = [steel.darkened(0.45), steel.darkened(0.3), steel, d["dusk"], steel.darkened(0.3)][q]
				if k < 9:  # the gold collar at its root
					col = gold if q < 4 else gold.darkened(0.3)
				_quad(last[q], now[q], now[q + 1], last[q + 1], col, FLAT, Vector3(x, y - 0.1, back + wid * 0.5))
		last = now
	var c := Vector3(GUARD, _spine(GUARD) + 0.015, 0.0)  # the guard: an iron-thick oval of gold, cut into four petals
	for k in 32:
		var rim := func(q: int) -> Vector3:
			var a := TAU * q / 32.0
			var rr := 0.235 + 0.02 * absf(sin(a * 2.0))
			return c + Vector3(0, sin(a) * rr * 0.72, cos(a) * rr)
		var a: Vector3 = rim.call(k)
		var b: Vector3 = rim.call(k + 1)
		var deep := Vector3(-0.075, 0, 0)
		_quad(a, b, b + deep, a + deep, gold, METAL, c + deep * 0.5)
		_tri(c, a, b, gold.darkened(0.15), METAL, Vector3.RIGHT, true)
		_tri(c + deep, a + deep, b + deep, gold.darkened(0.15), METAL, Vector3.LEFT, true)
	last = []
	for k in 31:  # the grip
		var x := lerpf(GUARD - 0.07, -2.02, k / 30.0)
		var y := _spine(x)
		var w := 0.105 - 0.015 * sin(PI * k / 30.0)
		var now := [Vector3(x, y - 0.05, -w - 0.01), Vector3(x, y + 0.045, -w), Vector3(x, y + 0.055, 0.0), Vector3(x, y + 0.045, w), Vector3(x, y - 0.05, w + 0.01)]
		if k > 0:
			for q in 4:
				_quad(last[q], now[q], now[q + 1], last[q + 1], gold if k > 27 else Color(0.9, 0.86, 0.76), FLAT, Vector3(x, y - 0.1, 0.0))
		last = now


## The cord wound over the grip, crossing itself, with the pale ray skin showing in the diamonds between.
func _wrap() -> void:
	var cord := Color(0.6, 0.1, 0.11)
	var step := 0.158
	for k in 8:
		var x0 := GUARD - 0.075 - k * step
		var x1 := x0 - step
		for e: float in [1.0, -1.0]:
			var lift := 0.063 if (e > 0.0) == (k % 2 == 0) else 0.059
			var l := []
			var rr := []
			for q in 7:
				var t := q / 6.0
				var x := lerpf(x0, x1, t)
				var p := Vector3(x, _spine(x) + lift - 0.008 * absf(lerpf(-1.0, 1.0, t)), lerpf(-0.104, 0.104, t) * e)
				l.append(p + Vector3(0.034, 0, 0))
				rr.append(p - Vector3(0.034, 0, 0))
			for q in 6:
				_quad(l[q], l[q + 1], rr[q + 1], rr[q], cord, FLAT, Vector3.UP, true)
			_stroke(l, Vector3.UP, 0.009)
			_stroke(rr, Vector3.UP, 0.009)


func _blade_bits() -> void:
	var dark := Color(0.17, 0.17, 0.21)
	_sword()
	var steel: Color = d["cream"]
	var ks: Array = []
	for k in 25:
		ks.append([lerpf(-0.98, 0.98, k / 24.0), 0.0])
	for half_b in 2:  # the wing: a blade too, held up and out behind the tail, its back dark and its edge bright
		_loft(ks, func(z: float, _f: float) -> Array:
			var t := absf(z) / 0.98
			var lead := Vector3(-2.1 - 0.2 * t, 1.135 + 0.03 * t, z)
			var mid := Vector3(-2.27 - 0.17 * t, 1.185 + 0.03 * t, z)
			var trail := Vector3(-2.56 - 0.06 * t, 1.205 + 0.03 * t, z)
			var low := Vector3(-2.27 - 0.17 * t, 1.135 + 0.03 * t, z)
			return [lead, mid, low, lead] if half_b == 0 else [mid, trail, low, mid], steel.darkened(0.3) if half_b == 0 else d["dusk"].darkened(0.06), METAL, Vector3(-2.2 if half_b == 0 else -2.36, 1.165, 0))
	for e: float in [1.0, -1.0]:
		_slab([Vector3(-1.84, 0.88, 0.5 * e), Vector3(-2.06, 0.86, 0.5 * e), Vector3(-2.36, 1.16, 0.5 * e), Vector3(-2.2, 1.15, 0.5 * e)], Vector3(0, 0, 0.035 * e), dark, TRIM)
		_slab([Vector3(-2.24, 1.07, 0.98 * e), Vector3(-2.62, 1.12, 0.98 * e), Vector3(-2.66, 1.3, 0.98 * e), Vector3(-2.36, 1.24, 0.98 * e)], Vector3(0, 0, 0.022 * e), Color(0.62, 0.1, 0.11), FLAT)
	for e: float in [1.0, -1.0]:
		var last: Array = []
		for k in 13:  # the splitter: a thin blade under the prow
			var x := lerpf(2.4, 1.86, k / 12.0)
			var w := _straight(B_WIDE, x - 0.04)
			var o := (w + 0.045 * smoothstep(2.4, 2.25, x)) * e if k > 0 else 0.0
			var now := [Vector3(x + 0.05, 0.15, o), Vector3(x - 0.2, 0.15, maxf(0.0, w - 0.14) * e), Vector3(x - 0.2, 0.185, maxf(0.0, w - 0.14) * e), Vector3(x + 0.05, 0.175, o)]
			if k > 0:
				for q in 4:
					_quad(last[q], now[q], now[(q + 1) % 4], last[(q + 1) % 4], dark, TRIM, Vector3(x - 0.08, 0.165, (w - 0.05) * e))
			last = now
		_slab([Vector3(0.95, 0.16, 0.72 * e), Vector3(-0.84, 0.16, 0.72 * e), Vector3(-0.84, 0.16, 0.98 * e), Vector3(0.95, 0.16, 0.88 * e)], Vector3(0, 0.035, 0), dark, TRIM)  # the skirts, wider towards the back
		var m := _hut(0.42, 0.1, e)
		_slab([m + Vector3(0.02, 0.0, 0.0), m + Vector3(-0.03, 0.0, 0.0), m + Vector3(-0.06, 0.07, 0.2 * e), m + Vector3(-0.02, 0.07, 0.2 * e)], Vector3(0, 0.014, 0), dark, TRIM)  # the mirrors: thin, on thin arms
		_slab([m + Vector3(0.03, 0.06, 0.15 * e), m + Vector3(-0.07, 0.06, 0.15 * e), m + Vector3(-0.09, 0.07, 0.32 * e), m + Vector3(-0.02, 0.07, 0.32 * e)], Vector3(0, 0.065, 0), dark, TRIM)
		for z: float in [0.12, 0.3]:  # four pipes
			_can_back(Vector3(-2.24, 0.34, z * e), 0.078, 0.16, Color(0.72, 0.73, 0.77))
		for z: float in [0.2, 0.45, 0.7]:  # the fins under the tail
			_slab([Vector3(-1.8, 0.15, z * e), Vector3(-2.17, 0.17, z * e), Vector3(-2.14, 0.28, z * e), Vector3(-1.8, 0.2, z * e)], Vector3(0, 0, 0.016), dark, TRIM)


## A flat shape cut into its skin: corners as (x, f).
func _cut(pts: Array, e: float, col: Color, line := 0.013, off := 0.008) -> void:
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	var c: Vector2 = pts[2]
	var dd: Vector2 = pts[3]
	var out := _skin((a.x + c.x) * 0.5, (a.y + c.y) * 0.5, e, 1.0) - _skin((a.x + c.x) * 0.5, (a.y + c.y) * 0.5, e, 0.0)
	var at := func(u: float, v: float) -> Vector3:
		var q := a.lerp(b, u).lerp(dd.lerp(c, u), v)
		return _skin(q.x, q.y, e, off)
	for i in 12:
		for j in 2:
			_quad(at.call(i / 12.0, j / 2.0), at.call((i + 1) / 12.0, j / 2.0), at.call((i + 1) / 12.0, (j + 1) / 2.0), at.call(i / 12.0, (j + 1) / 2.0), col, FLAT, out, true)
	if line > 0.0:
		for s: Array in [[0, 0, 1, 0], [1, 0, 1, 1], [1, 1, 0, 1], [0, 1, 0, 0]]:
			var l := []
			for k in 9:
				l.append((at.call(lerpf(s[0], s[2], k / 8.0), lerpf(s[1], s[3], k / 8.0)) as Vector3) + out * 0.003)
			_stroke(l, out, line)


func _blade_lines() -> void:
	_wrap()
	var dark := Color(0.1, 0.1, 0.13)
	var glass := Color(0.13, 0.15, 0.2)
	var up := Vector3.UP
	var aft := Vector3.LEFT
	var light := Color(0.96, 0.97, 1.0)
	var red := Color(0.86, 0.11, 0.12)
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0, e)
		var tilted := Vector3(0, 0.45, e).normalized()
		_patch(func(u: float, v: float) -> Vector3: return _hut(lerpf(lerpf(-1.2, 0.5, u), lerpf(-0.72, -0.02, u), v), lerpf(0.2, 0.9, v), e, 0.007), 16, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		_stroke([_hut(-0.48, 0.2, e, 0.012), _hut(-0.44, 0.9, e, 0.012)], tilted, 0.026)
		# the windscreen and the back window, each in two halves either side of the ridge
		_patch(func(u: float, v: float) -> Vector3: return _hut(lerpf(0.6, 0.02, u), lerpf(1.06, 1.985, v), e, 0.007), 10, 5, glass, GLASS, Vector3(0, 0.6, 0), Vector3(0.5, 0.85, 0).normalized())
		_patch(func(u: float, v: float) -> Vector3: return _hut(lerpf(-1.72, -0.76, u), lerpf(1.1, 1.9, v), e, 0.007), 10, 5, glass, GLASS, Vector3(0, 0.6, 0), Vector3(-0.4, 0.9, 0).normalized())
		for f: Array in [[2.0, 0.016], [3.0, 0.013], [4.0, 0.01]]:  # the folds
			var l := []
			for k in 61:
				var x := lerpf(-2.13, 2.24, k / 60.0)
				if f[0] == 4.0 and x < 0.7:
					continue
				l.append(_skin(x, f[0], e))
			_stroke(l, tilted if f[0] < 4.0 else up, f[1])
			if f[0] < 4.0:  # (the light along each fold's upper side: on black, that's what shows its shape)
				_stroke_in(l.slice(4, 57).map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0.012, -0.004 * e)), tilted, 0.011, Color(0.56, 0.58, 0.65))
		var foot := []
		for k in 25:
			foot.append(_hut(lerpf(-1.95, 0.64, k / 24.0), 0.04, e, 0.008))
		_stroke(foot, tilted, 0.013)
		for dx: Array in [[0.5, 0.42], [-0.72, -0.62]]:  # the door, its edges leaning
			var pts := []
			for k in 9:
				pts.append(_skin(lerpf(dx[0], dx[1], k / 8.0), lerpf(1.1, 3.4, k / 8.0), e))
			_stroke(pts, out, 0.014)
		for k in 3:  # three cuts behind the front wheel, as a sword would leave them
			var x := 0.93 - k * 0.12
			_cut([Vector2(x, 1.5), Vector2(x - 0.1, 2.75 - k * 0.1), Vector2(x - 0.145, 2.75 - k * 0.1), Vector2(x - 0.075, 1.5)], e, dark, 0.01)
		_cut([Vector2(-0.62, 2.2), Vector2(-0.95, 2.95), Vector2(-0.8, 2.97), Vector2(-0.42, 2.25)], e, dark)  # the intake in its haunch
		_cut([Vector2(1.72, 4.3), Vector2(1.02, 4.18), Vector2(0.94, 4.52), Vector2(1.6, 4.5)], e, dark)  # a long slash down each side of the bonnet
		for k in 4:
			var x := lerpf(1.08, 1.5, k / 3.0)
			_stroke([_skin(x, 4.22, e, 0.014), _skin(x - 0.05, 4.48, e, 0.014)], up, 0.02)
		# the eyes: one thin slit each, deep under the shoulder
		_cut([Vector2(2.25, 2.3), Vector2(1.86, 2.28), Vector2(1.8, 2.86), Vector2(2.23, 2.62)], e, dark, 0.016)
		_cut([Vector2(2.22, 2.42), Vector2(1.88, 2.48), Vector2(1.85, 2.68), Vector2(2.21, 2.54)], e, light, 0.0, 0.014)
		# the mouth: cut back under the prow's edge
		_cut([Vector2(2.27, 1.2), Vector2(2.1, 1.14), Vector2(2.06, 1.72), Vector2(2.27, 1.74)], e, dark, 0.014)
		# the back: one dark panel from side to side, a thin red line of light along it
		var tx := -2.156
		var pan := [Vector3(tx, 0.5, 0.0), Vector3(tx, 0.52, 0.74 * e), Vector3(tx, 0.72, 0.79 * e), Vector3(tx, 0.86, 0.69 * e), Vector3(tx, 0.82, 0.0)]
		for k in range(1, 4):
			_tri(pan[0], pan[k], pan[k + 1], dark, FLAT, aft, true)
		_stroke([pan[0], pan[1], pan[2], pan[3], pan[4]], aft, 0.014)
		_quad(Vector3(tx - 0.005, 0.705, 0.07 * e), Vector3(tx - 0.005, 0.735, 0.74 * e), Vector3(tx - 0.005, 0.785, 0.7 * e), Vector3(tx - 0.005, 0.735, 0.07 * e), red, FLAT, aft, true)
		_quad(Vector3(tx - 0.005, 0.6, 0.5 * e), Vector3(tx - 0.005, 0.61, 0.73 * e), Vector3(tx - 0.005, 0.64, 0.74 * e), Vector3(tx - 0.005, 0.62, 0.5 * e), Color(0.6, 0.08, 0.1), FLAT, aft, true)
		_quad(Vector3(tx - 0.005, 0.54, 0.0), Vector3(tx - 0.005, 0.54, 0.19 * e), Vector3(tx - 0.005, 0.64, 0.19 * e), Vector3(tx - 0.005, 0.64, 0.0), Color(0.86, 0.85, 0.8), FLAT, aft, true)


## A pen line in another colour.
func _stroke_in(pts: Array, out: Vector3, wid: float, col: Color) -> void:
	var from := verts.size()
	_stroke(pts.map(func(p: Vector3) -> Vector3: return p + out * 0.002), out, wid)
	for k in range(from, verts.size()):
		cols[k] = col
		kinds[k] = Vector2(FLAT, 0)



# --- the Kaze as it is now: a long-tailed racer, rounded as if the wind had done it ---

const G_WIDE := [[-2.4, 0.74], [-1.9, 0.87], [-1.3, 0.96], [-0.6, 0.87], [0.1, 0.83], [0.8, 0.89], [1.4, 0.95], [1.6, 0.94]]
const G_CREST := [[-2.4, 0.83], [-1.9, 0.91], [-1.3, 0.98], [-0.6, 0.84], [0.1, 0.74], [0.75, 0.82], [1.35, 0.92], [1.7, 0.87], [2.1, 0.72], [2.4, 0.6]]
const G_FOOT := [[-2.4, 0.34], [-1.9, 0.2], [0.0, 0.16], [2.0, 0.18], [2.4, 0.2]]
const G_CABIN := [[-2.1, 0.08], [-1.5, 0.34], [-0.8, 0.55], [-0.2, 0.63], [0.3, 0.61], [0.65, 0.5], [0.95, 0.3]]
const G_TIP := 2.37


func _gale_section(x: float) -> Array:
	var koi: bool = d.get("koi", false)
	var wolf: bool = d.get("wolf", false)
	var w := _curve(W_WIDE if wolf else K_WIDE if koi else G_WIDE, x)
	var foot := _straight(G_FOOT, x)
	var wr: float = d["wheel_r"]
	for ax: float in [d["fa"], d["ra"]]:
		var ar := wr + 0.05
		if absf(x - ax) < ar:
			foot = maxf(foot, wr + sqrt(ar * ar - (x - ax) * (x - ax)))
	var t := clampf((x - 1.5) / (G_TIP - 1.5), 0.0, 1.0)
	w *= pow(1.0 - pow(t, 11.0 if wolf else 2.6), 0.45)
	var low := pow(1.0 - pow(t, 9.0 if wolf else 3.0), 0.5)
	var tip := 0.74 if wolf else 0.47
	var crest := lerpf(tip, _curve(W_CREST if wolf else K_CREST if koi else G_CREST, x), low)
	var deck := lerpf(tip, _curve(d["deck"], x), low)
	foot = lerpf(0.27, foot, low)
	var edge := maxf(lerpf(0.4, 0.52, low), foot + 0.04)
	crest = maxf(crest, edge + 0.03)
	var sq := 0.92 if wolf else 0.8  # (how square its shoulders are)
	return [Vector3(x, minf(foot, 0.2), 0.0), Vector3(x, foot, w * 0.94), Vector3(x, edge, w), Vector3(x, crest, w * sq), Vector3(x, minf(deck, crest), w * (sq - 0.3)), Vector3(x, deck + 0.015, 0.0)]


## A point on it: f as on the Hagane (1 the sill .. 5 the middle), but rounded from one to the next.
func _gale_at(x: float, f: float) -> Vector3:
	var s := _gale_section(x)
	var k := clampi(int(f), 0, 4)
	if k == 0:
		return (s[0] as Vector3).lerp(s[1], f)
	var before: Vector3 = s[k - 1] if k > 1 else s[1]
	var after: Vector3 = s[k + 2] if k < 4 else _m(s[4], -1.0)
	return (s[k] as Vector3).cubic_interpolate(s[k + 1], before, after, f - k)


func _gale_body() -> void:
	var last: Array = []
	for i in 121:
		var x := lerpf(-2.4, 1.5, i / 88.0) if i <= 88 else 1.5 + (G_TIP - 1.5) * sin((i - 88) / 32.0 * PI * 0.5) * (0.972 if d.get("koi", false) or d.get("wolf", false) else 1.0)
		var now := [_gale_at(x, 0.0)]
		for k in 17:
			now.append(_gale_at(x, 1.0 + k * 0.25))
		if i > 0:
			for k in 17:
				for e: float in [1.0, -1.0]:
					_quad(_m(last[k], e), _m(now[k], e), _m(now[k + 1], e), _m(last[k + 1], e), Color(0.2, 0.2, 0.24) if k == 0 else d["paint"], TRIM if k == 0 else PAINT, Vector3(x, 0.5, 0.0))
		else:
			for k in range(1, 17):
				for e: float in [1.0, -1.0]:
					_tri(_m(now[0], e), _m(now[k], e), _m(now[k + 1], e), d["paint"], PAINT, Vector3.LEFT, true)
		last = now
	if d.get("koi", false) or d.get("wolf", false):  # (its nose closed flat across, not drawn to a point)
		for k in range(1, 17):
			_quad(_m(last[k], 1.0), _m(last[k], -1.0), _m(last[k + 1], -1.0), _m(last[k + 1], 1.0), d["paint"], PAINT, Vector3.RIGHT, true)
	var skin_end := verts.size()
	_soften(0, skin_end)
	last = []
	for i in 51:
		var x := lerpf(-1.95, 1.0, i / 50.0) if d.get("wolf", false) else lerpf(-2.38, 1.1, i / 50.0) if d.get("koi", false) else lerpf(-2.1, 0.95, i / 50.0)
		var now := []
		for k in 9:
			now.append(_bubble(x, k / 8.0, 1.0))
		if i > 0:
			for k in 8:
				for e: float in [1.0, -1.0]:
					_quad(_m(last[k], e), _m(now[k], e), _m(now[k + 1], e), _m(last[k + 1], e), d["paint"], PAINT, Vector3(x, 0.6, 0.0))
		last = now

	_soften(skin_end, verts.size())


## A point on the cabin, a drop of glass: a 0 its foot, 1 its top.
func _bubble(x: float, a: float, e: float, off := 0.0) -> Vector3:
	var foot := _curve(d["deck"], x) - 0.05
	var top := maxf(_curve(d["roof"], x), foot + 0.01)
	var c := pow(maxf(0.0, cos(a * PI * 0.5)), 0.5 if d.get("wolf", false) else 0.72)
	var s := pow(sin(a * PI * 0.5), 0.85)
	return _m(Vector3(x, lerpf(foot, top, s), _curve(W_CABIN if d.get("wolf", false) else K_CABIN if d.get("koi", false) else G_CABIN, x) * c) + Vector3(0, s, c).normalized() * off, e)


func _gale_wheel(o: Vector3, z: Vector3, wr: float, ring: Callable, rim: Color, e: float) -> void:
	ring.call(o + z * 0.007, 0.0, 0.76 * wr, rim, METAL)  # a fan over the whole wheel, its slots swept back
	for sp in 9:
		var was := [Vector3.ZERO, Vector3.ZERO]
		for q in 6:
			var t := q / 5.0
			var a := TAU * sp / 9.0 + 0.75 * t * e
			var u := Vector3(cos(a), sin(a), 0.0) * wr * lerpf(0.26, 0.68, t)
			var v := Vector3(-sin(a), cos(a), 0.0) * wr * (0.015 + 0.06 * sin(PI * (0.15 + 0.75 * t)))
			var now := [o + z * 0.012 + u - v, o + z * 0.012 + u + v]
			if q > 0:
				_quad(was[0], now[0], now[1], was[1], Color(0.16, 0.2, 0.25), FLAT, z, true)
			was = now
	ring.call(o + z * 0.015, 0.0, 0.15 * wr, d["dusk"], METAL, 0.0, TAU, 12)
	for rr: float in [wr, 0.77 * wr, 0.15 * wr]:
		_round_line(o + z * 0.019, rr, z, 0.011)


## Its faces shaded as one round surface, not plane by plane.
func _soften(from: int, upto: int) -> void:
	var sum := {}
	for i in range(from, upto):
		var key := Vector3i((verts[i] * 1000.0).round())
		sum[key] = (sum.get(key, Vector3.ZERO) as Vector3) + norms[i]
	for i in range(from, upto):
		var nn: Vector3 = (sum[Vector3i((verts[i] * 1000.0).round())] as Vector3).normalized()
		if nn.dot(norms[i]) > 0.5:  # (a real edge stays one)
			norms[i] = nn


func _gale_bits() -> void:
	var dark := Color(0.17, 0.18, 0.22)
	var coral: Color = d["dusk"]
	for e: float in [1.0, -1.0]:
		# the tail fins, and the thin wing from one to the other
		var fin := [Vector3(-1.55, 0.9, 0.7 * e), Vector3(-2.36, 0.8, 0.62 * e), Vector3(-2.68, 1.24, 0.66 * e), Vector3(-2.36, 1.23, 0.67 * e)]
		_slab(fin, Vector3(0, 0, 0.035 * e), d["paint"], PAINT)
		# mirrors: drops on thin arms
		var m := _bubble(0.5, 0.12, e)
		_slab([m, m + Vector3(-0.04, 0, 0), m + Vector3(-0.03, 0.06, 0.2 * e), m + Vector3(0, 0.06, 0.2 * e)], Vector3(0, 0.014, 0), dark, TRIM)
		_slab([m + Vector3(0.07, 0.05, 0.2 * e), m + Vector3(-0.07, 0.04, 0.16 * e), m + Vector3(-0.07, 0.04, 0.31 * e), m + Vector3(0.03, 0.05, 0.29 * e)], Vector3(0, 0.07, 0), d["paint"], PAINT)
		_slab([Vector3(0.9, 0.14, 0.7 * e), Vector3(-0.85, 0.14, 0.7 * e), Vector3(-0.85, 0.14, 0.96 * e), Vector3(0.9, 0.14, 0.88 * e)], Vector3(0, 0.035, 0), dark, TRIM)
		_can_back(Vector3(-2.47, 0.42, 0.12 * e), 0.09, 0.16, Color(0.72, 0.73, 0.77))
		for z: float in [0.28, 0.5]:
			_slab([Vector3(-2.0, 0.16, z * e), Vector3(-2.42, 0.19, z * e), Vector3(-2.4, 0.34, z * e), Vector3(-2.0, 0.22, z * e)], Vector3(0, 0, 0.016), dark, TRIM)
		var last: Array = []
		for k in 15:  # the lip under the nose
			var z := 0.84 * k / 14.0
			var x := _nose(z) + 0.03
			var now := [Vector3(x, 0.16, z * e), Vector3(x - 0.25, 0.16, z * e * 0.9), Vector3(x - 0.25, 0.19, z * e * 0.9), Vector3(x, 0.185, z * e)]
			if k > 0:
				for q in 4:
					_quad(last[q], now[q], now[(q + 1) % 4], last[(q + 1) % 4], dark, TRIM, Vector3(x - 0.12, 0.172, z * e))
			last = now
	_slab([Vector3(-2.3, 1.16, -0.67), Vector3(-2.3, 1.16, 0.67), Vector3(-2.6, 1.2, 0.67), Vector3(-2.6, 1.2, -0.67)], Vector3(0, 0.03, 0), coral, METAL)


func _nose(z: float) -> float:
	if d.get("wolf", false):
		return minf(1.5 + (G_TIP - 1.5) * 0.972, 1.5 + (G_TIP - 1.5) * pow(1.0 - pow(minf(absf(z) / 0.955, 1.0), 2.22), 1.0 / 11.0))
	return 1.5 + (G_TIP - 1.5) * pow(1.0 - pow(minf(absf(z) / 0.94, 1.0), 2.22), 1.0 / 2.6)


## A drop lying on its skin, its point to the back: the middle (x, f), half its length and half its height.
func _drop(c: Vector2, rad: Vector2, e: float, col: Color, line := 0.014, off := 0.009, point := 0.6) -> void:
	var mid := _skin(c.x, c.y, e, off)
	var out := (_skin(c.x, c.y, e, 1.0) - _skin(c.x, c.y, e, 0.0)).normalized()
	var rim := []
	for k in 29:
		var a := TAU * k / 28.0
		rim.append(_skin(c.x + rad.x * cos(a), c.y + rad.y * sin(a) * (1.0 + point * cos(a)) / (1.0 + point * 0.4), e, off))
	for j in 3:  # (in rings, so that it follows the curve of the body)
		for k in 28:
			var q := []
			for s: Array in [[k, j], [k + 1, j], [k + 1, j + 1], [k, j + 1]]:
				var a := TAU * int(s[0]) / 28.0
				var h := int(s[1]) / 3.0
				q.append(_skin(c.x + rad.x * cos(a) * h, c.y + rad.y * sin(a) * h * (1.0 + point * cos(a)) / (1.0 + point * 0.4), e, off) if j > 0 or int(s[1]) > 0 else mid)
			_quad(q[0], q[1], q[2], q[3], col, FLAT, out, true)
	if line > 0.0:
		_stroke(rim.map(func(p: Vector3) -> Vector3: return p + out * 0.003), out, line)


func _gale_lines() -> void:
	var dark := Color(0.12, 0.14, 0.18)
	var glass := Color(0.16, 0.22, 0.29)
	var cream := Color(d["cream"].r, d["cream"].g, d["cream"].b)
	var coral: Color = d["dusk"]
	var up := Vector3.UP
	var aft := Vector3.LEFT
	# the windscreen, wrapped round in one piece
	_patch(func(u: float, v: float) -> Vector3:
		var b := v * 2.0 - 1.0
		return _bubble(lerpf(0.86 - 0.12 * b * b, 0.14 - 0.3 * b * b, u), 1.0 - 0.84 * absf(b), 1.0 if b >= 0.0 else -1.0, 0.008), 10, 22, glass, GLASS, Vector3(0, 0.6, 0), Vector3(0.5, 0.85, 0).normalized(), 0.016)
	_patch(func(u: float, v: float) -> Vector3:
		var b := v * 2.0 - 1.0
		return _bubble(lerpf(-0.82, -1.72, u), 1.0 - lerpf(0.5, 0.3, u) * absf(b), 1.0 if b >= 0.0 else -1.0, 0.008), 8, 12, glass, GLASS, Vector3(0, 0.6, 0), Vector3(-0.4, 0.9, 0).normalized(), 0.014)
	for k in 4:  # slats over the back window
		var x := -0.98 - k * 0.19
		var l := []
		for q in 13:
			var b := q / 6.0 - 1.0
			l.append(_bubble(x, 1.0 - lerpf(0.48, 0.32, k / 3.0) * absf(b), 1.0 if b >= 0.0 else -1.0, 0.016))
		_stroke_in(l, up, 0.05, coral if k == 0 else cream)
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0, e)
		var tilted := Vector3(0, 0.5, e).normalized()
		_patch(func(u: float, v: float) -> Vector3: return _bubble(lerpf(lerpf(-0.24, -0.1, v * 0.4), lerpf(-1.28, -0.86, v), u), lerpf(0.16, 0.56, v), e, 0.008), 10, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		var foot := []
		for k in 25:
			foot.append(_bubble(lerpf(-1.95, 0.86, k / 24.0), 0.07, e, 0.01))
		_stroke(foot, tilted, 0.013)
		for ax: float in [d["fa"], d["ra"]]:  # the arches
			var l := []
			for k in 17:
				l.append(_skin(ax + (float(d["wheel_r"]) + 0.045) * cos(PI * k / 16.0), 1.06, e, 0.008))
			_stroke(l, out, 0.016)
		for dx: Array in [[0.5, 0.36], [-0.6, -0.74]]:
			var l := []
			for k in 11:
				l.append(_skin(lerpf(dx[0], dx[1], pow(k / 10.0, 1.6)), lerpf(1.1, 3.6, k / 10.0), e))
			_stroke(l, out, 0.013)
		var bon := []  # the front lid's edge, round over the wheel
		for k in 21:
			bon.append(_skin(lerpf(2.2, 0.82, k / 20.0), 4.25 + 0.25 * sin(PI * k / 20.0), e))
		_stroke(bon, up, 0.011)
		# lamps: two in a row under a glass drop
		_drop(Vector2(1.93, 3.0), Vector2(0.23, 0.52), e, dark, 0.016, 0.009, 0.35)
		_drop(Vector2(2.04, 2.93), Vector2(0.085, 0.3), e, Color(1.0, 0.95, 0.8), 0.0, 0.015, 0.0)
		_drop(Vector2(1.86, 3.05), Vector2(0.065, 0.27), e, Color(1.0, 0.86, 0.6), 0.0, 0.015, 0.0)
		for k in 4:  # gills over the front wheel
			var x := 1.5 - k * 0.11
			_cut([Vector2(x, 3.0), Vector2(x - 0.07, 3.62), Vector2(x - 0.11, 3.62), Vector2(x - 0.055, 3.0)], e, dark, 0.008)
		_cut([Vector2(1.28, 4.97), Vector2(1.12, 4.28), Vector2(1.03, 4.3), Vector2(1.17, 4.97)], e, dark, 0.012)  # one slim vent across the bonnet, swept back
		_drop(Vector2(-0.78, 2.62), Vector2(0.2, 0.34), e, dark, 0.014, 0.009, -0.6)  # the breath for the engine
		# the tail
		var tx := -2.407
		var pan := [Vector3(tx, 0.5, 0.0), Vector3(tx, 0.52, 0.62 * e), Vector3(tx, 0.66, 0.67 * e), Vector3(tx, 0.76, 0.58 * e), Vector3(tx, 0.79, 0.0)]
		for k in range(1, 4):
			_tri(pan[0], pan[k], pan[k + 1], dark, FLAT, aft, true)
		_stroke(pan, aft, 0.014)
		for z: float in [0.5, 0.3]:
			_disc(Vector3(tx - 0.006, 0.645, z * e), 0.085, aft, coral)
			_disc(Vector3(tx - 0.01, 0.645, z * e), 0.04, aft, Color(1.0, 0.78, 0.6))
			_round_line(Vector3(tx - 0.014, 0.645, z * e), 0.085, aft, 0.011)
	var tip := Vector3(0.75, 0.66, 0).normalized()  # its badge
	_disc(Vector3(2.385, 0.5, 0), 0.075, tip, cream)
	_disc(Vector3(2.385, 0.5, 0) + tip * 0.004, 0.035, tip, coral)
	_round_line(Vector3(2.385, 0.5, 0) + tip * 0.007, 0.075, tip, 0.014)
	# the mouth: one long smile of a hole under the nose
	_patch(func(u: float, v: float) -> Vector3:
		var z := lerpf(-0.52, 0.52, u)
		var h := sqrt(maxf(0.0, 1.0 - pow(z / 0.525, 2.0)))
		return Vector3(_nose(z / 0.97) + 0.012, 0.325 + (v - 0.5) * 0.12 * h, z), 22, 2, dark, FLAT, Vector3(1.0, 0.33, 0), Vector3.RIGHT, 0.016)



# --- the koi: a long-roofed wagon, broad in front and narrowing to its tail, as the fish is from above ---

const K_WIDE := [[-2.4, 0.64], [-1.9, 0.82], [-1.3, 0.93], [-0.6, 0.89], [0.1, 0.91], [0.8, 0.97], [1.4, 1.01], [1.6, 0.99]]
const K_CREST := [[-2.4, 0.92], [-1.9, 0.98], [-1.3, 1.0], [-0.6, 0.91], [0.1, 0.88], [0.75, 0.9], [1.35, 0.95], [1.7, 0.89], [2.1, 0.75], [2.4, 0.6]]
const K_CABIN := [[-2.38, 0.4], [-2.0, 0.53], [-1.2, 0.63], [-0.3, 0.69], [0.35, 0.67], [0.75, 0.54], [1.1, 0.3]]


## A fin: its front edge from `a` to `tip`, its back edge from `b` to `tip2`, white at the root and red at the edge, its rays inked.
func _fin(a: Vector3, b: Vector3, tip: Vector3, tip2: Vector3, bow: Vector3, rays: int, thick := 0.014) -> void:
	var white := Color(0.95, 0.93, 0.9)
	var red: Color = d["dusk"]
	var out := (tip - a).cross(b - a).normalized()
	if out.y < -0.01 or (absf(out.y) < 0.01 and out.z < 0.0):
		out = -out
	var at := func(u: float, v: float) -> Vector3:  # u from the root to the tip, v from the front edge to the back
		v = lerpf(0.42, v, sqrt(1.0 - 0.9 * pow(smoothstep(0.55, 1.0, u), 2.6)))  # (its end rounded off)
		var p := a.lerp(tip, u).lerp(b.lerp(tip2, u), v) + bow * sin(PI * u) * (1.0 - 0.6 * v)
		return p + (b - a).normalized() * 0.035 * sin(v * 2.0) * absf(sin(u * rays * PI * 0.5)) * u  # (the edge uneven between its rays)
	for i in 14:
		for j in 6:
			var t := (i + 0.5) / 14.0 + 0.16 * sin(j * 2.1)
			var col := white.lerp(red, smoothstep(0.42, 0.66, t))
			for s: float in [1.0, -1.0]:
				var o := out * thick * s
				_quad(at.call(i / 14.0, j / 6.0) + o, at.call((i + 1) / 14.0, j / 6.0) + o, at.call((i + 1) / 14.0, (j + 1) / 6.0) + o, at.call(i / 14.0, (j + 1) / 6.0) + o, col if s > 0.0 else col.darkened(0.3), FLAT, out * s, true)
	fins.append([at, out, rays, thick])


var fins: Array = []  # (their pen lines, drawn with the others)


func _koi_bits() -> void:
	var dark := Color(0.17, 0.18, 0.22)
	for e: float in [1.0, -1.0]:
		# the tail: forked, swept back and up, on one slim stalk each side
		_fin(Vector3(-1.98, 1.2, 0.02 * e), Vector3(-2.56, 1.19, 0.01 * e), Vector3(-2.52, 1.33, 0.98 * e), Vector3(-3.04, 1.33, 0.8 * e), Vector3(0.1, 0.0, 0.0), 10)
		_slab([Vector3(-2.06, 0.94, 0.3 * e), Vector3(-2.3, 0.92, 0.3 * e), Vector3(-2.46, 1.24, 0.3 * e), Vector3(-2.3, 1.24, 0.3 * e)], Vector3(0, 0, 0.03 * e), dark, TRIM)
		# the side fins, low behind the front wheels
		_fin(Vector3(0.92, 0.36, 0.9 * e), Vector3(0.42, 0.3, 0.88 * e), Vector3(0.28, 0.4, 1.24 * e), Vector3(0.08, 0.38, 1.16 * e), Vector3(0.05, 0, 0.03 * e), 5)
		var m := _bubble(0.58, 0.1, e)
		_slab([m, m + Vector3(-0.04, 0, 0), m + Vector3(-0.03, 0.06, 0.2 * e), m + Vector3(0, 0.06, 0.2 * e)], Vector3(0, 0.014, 0), dark, TRIM)
		_slab([m + Vector3(0.06, 0.05, 0.19 * e), m + Vector3(-0.07, 0.04, 0.16 * e), m + Vector3(-0.07, 0.04, 0.32 * e), m + Vector3(0.02, 0.05, 0.3 * e)], Vector3(0, 0.06, 0), dark, TRIM)
		_slab([Vector3(0.9, 0.14, 0.72 * e), Vector3(-0.85, 0.14, 0.72 * e), Vector3(-0.85, 0.14, 0.95 * e), Vector3(0.9, 0.14, 0.93 * e)], Vector3(0, 0.035, 0), dark, TRIM)
		for z: float in [0.14, 0.36]:
			_slab([Vector3(-2.0, 0.16, z * e), Vector3(-2.42, 0.19, z * e), Vector3(-2.4, 0.34, z * e), Vector3(-2.0, 0.22, z * e)], Vector3(0, 0, 0.016), dark, TRIM)
		var last: Array = []
		for k in 15:
			var z := 0.88 * k / 14.0
			var x := _nose(z) + 0.025
			var now := [Vector3(x, 0.16, z * e), Vector3(x - 0.25, 0.16, z * e * 0.9), Vector3(x - 0.25, 0.19, z * e * 0.9), Vector3(x, 0.185, z * e)]
			if k > 0:
				for q in 4:
					_quad(last[q], now[q], now[(q + 1) % 4], last[(q + 1) % 4], dark, TRIM, Vector3(x - 0.12, 0.172, z * e))
			last = now
	# the back fin: a low sail along the middle of the roof
	_fin(Vector3(-0.3, 1.36, 0.0), Vector3(-1.75, 1.24, 0.0), Vector3(-0.85, 1.5, 0.0), Vector3(-1.95, 1.4, 0.0), Vector3(0.05, 0.02, 0.0), 11, 0.016)


func _koi_wheel(o: Vector3, z: Vector3, wr: float, ring: Callable, rim: Color) -> void:
	ring.call(o + z * 0.007, 0.0, 0.77 * wr, rim, METAL)  # a still disc, and the rings a fish leaves on the water
	for q: Array in [[0.62, 0.3, 4.9], [0.48, 2.2, 7.3], [0.34, 0.9, 5.4], [0.2, 3.4, 8.2]]:
		ring.call(o + z * 0.012, (float(q[0]) - 0.035) * wr, float(q[0]) * wr, Color(0.2, 0.22, 0.28), FLAT, q[1], q[2], 18)
	ring.call(o + z * 0.015, 0.0, 0.1 * wr, d["dusk"], FLAT, 0.0, TAU, 12)
	for rr: float in [wr, 0.78 * wr]:
		_round_line(o + z * 0.019, rr, z, 0.012)


func _koi_lines() -> void:
	var dark := Color(0.12, 0.13, 0.17)
	var glass := Color(0.15, 0.18, 0.24)
	var red: Color = d["dusk"]
	var up := Vector3.UP
	var aft := Vector3.LEFT
	for f: Array in fins:
		var at: Callable = f[0]
		for s: float in [1.0, -1.0]:
			var out: Vector3 = (f[1] as Vector3) * s
			var lift: Vector3 = out * (float(f[3]) + 0.004)
			for k in int(f[2]):  # its rays, running out from the root
				var v := (k + 0.5) / float(f[2])
				var l := []
				for q in 9:
					l.append((at.call(lerpf(0.12, 0.96, q / 8.0), v) as Vector3) + lift)
				_stroke(l, out, 0.011)
			for side: Array in [[0, 0, 1, 0], [1, 0, 1, 1], [1, 1, 0, 1]]:
				var l := []
				for q in 15:
					l.append((at.call(lerpf(side[0], side[2], q / 14.0), lerpf(side[1], side[3], q / 14.0)) as Vector3) + lift)
				_stroke(l, out, 0.026)
	_patch(func(u: float, v: float) -> Vector3:
		var b := v * 2.0 - 1.0
		return _bubble(lerpf(0.99 - 0.12 * b * b, 0.2 - 0.26 * b * b, u), 1.0 - 0.84 * absf(b), 1.0 if b >= 0.0 else -1.0, 0.008), 10, 22, glass, GLASS, Vector3(0, 0.6, 0), Vector3(0.5, 0.85, 0).normalized(), 0.016)
	_patch(func(u: float, v: float) -> Vector3:
		var b := v * 2.0 - 1.0
		return _bubble(lerpf(-1.98, -2.31, u), 1.0 - 0.62 * absf(b), 1.0 if b >= 0.0 else -1.0, 0.008), 6, 12, glass, GLASS, Vector3(0, 0.6, 0), Vector3(-0.8, 0.6, 0).normalized(), 0.014)
	var tip := Vector3(0.75, 0.66, 0).normalized()  # its badge: a drop of red in a ring of ink
	_disc(Vector3(2.39, 0.5, 0), 0.085, tip, Color(0.95, 0.94, 0.92))
	_disc(Vector3(2.39, 0.5, 0) + tip * 0.004, 0.04, tip, red)
	_round_line(Vector3(2.39, 0.5, 0) + tip * 0.007, 0.085, tip, 0.016)
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0, e)
		var tilted := Vector3(0, 0.5, e).normalized()
		# one long side window, drawn to a point behind
		_patch(func(u: float, v: float) -> Vector3: return _bubble(lerpf(-0.02 - 0.12 * v, -1.9, u), lerpf(0.17, lerpf(0.58, 0.24, u * u), v), e, 0.008), 18, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		_stroke([_bubble(-0.74, 0.16, e, 0.013), _bubble(-0.8, 0.54, e, 0.013)], tilted, 0.03)
		var foot := []
		for k in 25:
			foot.append(_bubble(lerpf(-2.3, 1.02, k / 24.0), 0.07, e, 0.01))
		_stroke(foot, tilted, 0.013)
		for ax: float in [d["fa"], d["ra"]]:
			var l := []
			for k in 17:
				l.append(_skin(ax + (float(d["wheel_r"]) + 0.045) * cos(PI * k / 16.0), 1.06, e, 0.008))
			_stroke(l, out, 0.016)
		for dx: Array in [[0.56, 0.42], [-0.72, -0.8]]:
			var l := []
			for k in 11:
				l.append(_skin(lerpf(dx[0], dx[1], pow(k / 10.0, 1.6)), lerpf(1.1, 3.6, k / 10.0), e))
			_stroke(l, out, 0.013)
		var gill := []  # the lid's shut line, curved round behind the wheels as a gill is
		for k in 19:
			var t := k / 18.0
			gill.append(_skin(0.9 + 0.2 * sin(PI * t), lerpf(2.4, 4.9, t), e))
		_stroke(gill, up, 0.016)
		# lamps: one slim curved line of light under the shoulder
		_drop(Vector2(1.96, 2.86), Vector2(0.25, 0.3), e, dark, 0.016, 0.009, 0.45)
		_cut([Vector2(2.16, 2.88), Vector2(1.8, 3.0), Vector2(1.8, 2.88), Vector2(2.16, 2.76)], e, Color(1.0, 0.98, 0.92), 0.0, 0.016)
		_cut([Vector2(2.2, 1.2), Vector2(2.02, 1.16), Vector2(1.98, 1.62), Vector2(2.2, 1.72)], e, dark, 0.013)
		# the tail: one thin line of red light bent round its end
		var tx := -2.407
		_quad(Vector3(tx, 0.76, 0.0), Vector3(tx, 0.74, 0.56 * e), Vector3(tx, 0.8, 0.56 * e), Vector3(tx, 0.82, 0.0), dark, FLAT, aft, true)
		_quad(Vector3(tx - 0.005, 0.782, 0.0), Vector3(tx - 0.005, 0.764, 0.54 * e), Vector3(tx - 0.005, 0.79, 0.54 * e), Vector3(tx - 0.005, 0.808, 0.0), Color(1.0, 0.3, 0.2), FLAT, aft, true)
		_quad(Vector3(tx, 0.34, 0.0), Vector3(tx, 0.36, 0.52 * e), Vector3(tx, 0.5, 0.58 * e), Vector3(tx, 0.5, 0.0), dark, FLAT, aft, true)



# --- the wolf: a big square-shouldered patrol car ---

const W_WIDE := [[-2.4, 0.9], [-1.9, 0.95], [-1.3, 1.01], [-0.7, 0.92], [0.5, 0.91], [1.4, 1.0], [1.8, 0.97], [2.4, 0.95]]
const W_CREST := [[-2.4, 0.96], [-1.9, 0.98], [-1.3, 1.01], [-0.7, 0.94], [0.5, 0.92], [1.4, 0.98], [1.9, 0.93], [2.4, 0.89]]
const W_CABIN := [[-1.9, 0.5], [-1.2, 0.64], [-0.3, 0.7], [0.3, 0.69], [0.75, 0.63], [1.0, 0.52]]
const W_RED := Color(0.9, 0.16, 0.16)
const W_BLUE := Color(0.16, 0.36, 0.88)
const W_AMBER := Color(1.0, 0.74, 0.28)


func _wolf_bits() -> void:
	var dark := Color(0.17, 0.18, 0.22)
	var steel := Color(0.4, 0.42, 0.47)
	for e: float in [1.0, -1.0]:
		# the light bar: two arms swept back, cells of light along each
		var arm := func(t: float, f: float, y: float) -> Vector3: return Vector3(lerpf(0.1, -0.36, t) - 0.19 * f, y, 0.74 * t * e)
		_slab([arm.call(0.0, -0.1, 1.36), arm.call(1.04, -0.1, 1.36), arm.call(1.04, 1.1, 1.36), arm.call(0.0, 1.1, 1.36)], Vector3(0, 0.03, 0), dark, TRIM)
		for k in 4:
			var a := 0.05 + k * 0.245
			var b := a + 0.215
			var col := (W_RED if e > 0.0 else W_BLUE) if k != 1 else Color(0.96, 0.97, 1.0)
			_slab([arm.call(a, 0.0, 1.39), arm.call(b, 0.0, 1.39), arm.call(b, 1.0, 1.39), arm.call(a, 1.0, 1.39)], Vector3(0, 0.065, 0), col, FLAT)
		# the bar in front: two uprights, bent back at the top, and the rails between and out to the corners
		_slab([Vector3(2.46, 0.2, 0.27 * e), Vector3(2.52, 0.2, 0.27 * e), Vector3(2.5, 0.78, 0.27 * e), Vector3(2.4, 0.82, 0.27 * e)], Vector3(0, 0, 0.055 * e), dark, TRIM)
		for q: Array in [[0.32, 0.8, 2.3], [0.66, 0.72, 2.36]]:
			_slab([Vector3(2.49, q[0], 0.0), Vector3(q[2], q[0], float(q[1]) * e), Vector3(float(q[2]) - 0.05, q[0], float(q[1]) * e), Vector3(2.43, q[0], 0.0)], Vector3(0, 0.05, 0), dark, TRIM)
		# a search lamp at the foot of each windscreen pillar, mirrors
		var m := _bubble(0.62, 0.14, e)
		_slab([m, m + Vector3(-0.04, 0, 0), m + Vector3(-0.03, 0.05, 0.22 * e), m + Vector3(0, 0.05, 0.22 * e)], Vector3(0, 0.014, 0), dark, TRIM)
		_slab([m + Vector3(0.05, 0.03, 0.18 * e), m + Vector3(-0.07, 0.03, 0.18 * e), m + Vector3(-0.07, 0.03, 0.35 * e), m + Vector3(0.03, 0.03, 0.35 * e)], Vector3(0, 0.1, 0), d["paint"], PAINT)
		_can(Vector3(0.82, 1.06, 0.62 * e), 0.07, 0.13, steel)
		_disc(Vector3(0.826, 1.06, 0.62 * e), 0.055, Vector3.RIGHT, Color(1.0, 0.97, 0.88), 12)
		_slab([Vector3(0.95, 0.14, 0.74 * e), Vector3(-0.85, 0.14, 0.74 * e), Vector3(-0.85, 0.14, 0.97 * e), Vector3(0.95, 0.14, 0.97 * e)], Vector3(0, 0.04, 0), dark, TRIM)
		for z: float in [0.46, 0.62]:
			_can_back(Vector3(-2.46, 0.27, z * e), 0.07, 0.16, Color(0.72, 0.73, 0.77))
		# the lip on the tail, its corners turned up
		_slab([Vector3(-2.12, 0.97, 0.0), Vector3(-2.12, 0.97, 0.84 * e), Vector3(-2.52, 1.13, 0.9 * e), Vector3(-2.5, 1.07, 0.0)], Vector3(0, 0.03, 0), d["paint"], PAINT)
	# two aerials on the boot lid, and the blower through the bonnet
	for z: float in [0.36, -0.36]:
		_slab([Vector3(-1.96, 0.95, z), Vector3(-1.985, 0.95, z), Vector3(-2.3, 1.62, z), Vector3(-2.285, 1.62, z)], Vector3(0, 0, 0.018), dark, TRIM)
	_slab([Vector3(1.62, 0.9, -0.2), Vector3(1.62, 0.9, 0.2), Vector3(1.12, 0.9, 0.24), Vector3(1.12, 0.9, -0.24)], Vector3(0, 0.1, 0), steel, METAL)
	_slab([Vector3(1.68, 1.0, -0.24), Vector3(1.68, 1.0, 0.24), Vector3(1.2, 1.0, 0.2), Vector3(1.2, 1.0, -0.2)], Vector3(0, 0.11, 0), dark, TRIM)


func _wolf_wheel(o: Vector3, z: Vector3, wr: float, ring: Callable, rim: Color) -> void:
	ring.call(o + z * 0.007, 0.0, 0.7 * wr, rim, METAL)  # a plain steel wheel, as patrol cars have
	ring.call(o + z * 0.01, 0.66 * wr, 0.73 * wr, Color(0.75, 0.76, 0.8), METAL)
	for k in 8:
		var a := TAU * k / 8.0
		_disc(o + z * 0.012 + Vector3(cos(a), sin(a), 0.0) * wr * 0.47, 0.085 * wr, z, Color(0.08, 0.08, 0.1), 10)
	_disc(o + z * 0.015, 0.25 * wr, z, Color(0.78, 0.79, 0.83), 14)
	_disc(o + z * 0.017, 0.09 * wr, z, W_AMBER, 10)
	for rr: float in [wr, 0.73 * wr, 0.25 * wr]:
		_round_line(o + z * 0.019, rr, z, 0.012)


const LETTERS := {"P": [[0, 0, 0, 1], [0, 1, 0.8, 0.95], [0.8, 0.95, 0.8, 0.5], [0.8, 0.5, 0, 0.45]], "O": [[0, 0.1, 0, 0.9], [0, 0.9, 0.8, 0.95], [0.8, 0.95, 0.8, 0.05], [0.8, 0.05, 0, 0.1]],
	"L": [[0, 1, 0, 0], [0, 0, 0.75, 0.05]], "I": [[0.3, 0, 0.3, 1]], "C": [[0.8, 0.9, 0, 0.95], [0, 0.95, 0, 0.05], [0, 0.05, 0.8, 0.08]], "E": [[0.75, 1, 0, 0.95], [0, 0.95, 0, 0], [0, 0, 0.8, 0.04], [0, 0.5, 0.6, 0.52]]}


func _wolf_lines() -> void:
	var dark := Color(0.09, 0.1, 0.13)
	var glass := Color(0.13, 0.16, 0.21)
	var up := Vector3.UP
	var aft := Vector3.LEFT
	var fore := Vector3.RIGHT
	_patch(func(u: float, v: float) -> Vector3:
		var b := v * 2.0 - 1.0
		return _bubble(lerpf(0.94 - 0.08 * b * b, 0.2 - 0.06 * b * b, u), 1.0 - 0.8 * absf(b), 1.0 if b >= 0.0 else -1.0, 0.008), 10, 22, glass, GLASS, Vector3(0, 0.6, 0), Vector3(0.5, 0.85, 0).normalized(), 0.016)
	_patch(func(u: float, v: float) -> Vector3:
		var b := v * 2.0 - 1.0
		return _bubble(lerpf(-0.92, -1.74, u), 1.0 - 0.62 * absf(b), 1.0 if b >= 0.0 else -1.0, 0.008), 8, 12, glass, GLASS, Vector3(0, 0.6, 0), Vector3(-0.5, 0.85, 0).normalized(), 0.016)
	for k in 4:  # slats over the back window
		var l := []
		for q in 13:
			var b := q / 6.0 - 1.0
			l.append(_bubble(-1.04 - k * 0.18, 1.0 - 0.6 * absf(b), 1.0 if b >= 0.0 else -1.0, 0.018))
		_stroke_in(l, up, 0.06, Color(0.3, 0.31, 0.36))
	# the face: one dark slot from side to side, and deep in it two narrow amber lamps, slanted
	_patch(func(u: float, v: float) -> Vector3:
		var z := lerpf(-0.86, 0.86, u)
		return Vector3(_nose(z) + 0.014, lerpf(0.5, 0.74, v) + 0.03 * absf(z), z), 26, 2, dark, FLAT, fore, fore, 0.018)
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0, e)
		var tilted := Vector3(0, 0.4, e).normalized()
		for q: Array in [[0.0, Color(1.0, 0.68, 0.2), 0.026], [0.03, Color(1.0, 0.95, 0.78), 0.034]]:  # (in short pieces, to follow the curve of the nose)
			var g := float(q[0])
			for k in 8:
				var la := []
				for c: Array in [[k, 0], [k + 1, 0], [k + 1, 1], [k, 1]]:
					var u := int(c[0]) / 8.0
					var z := lerpf(0.4 + g, 0.88 - g, u)
					la.append(Vector3(_nose(z) + float(q[2]), lerpf(0.575 + 0.085 * u + g * 0.45, 0.62 + 0.14 * u - g * 0.45, int(c[1])), z * e))
				_quad(la[0], la[1], la[2], la[3], q[1], FLAT, Vector3(1, 0, 0.4 * e), true)
		for k in 5:
			var z := 0.06 + k * 0.08
			_stroke_in([Vector3(_nose(z) + 0.02, 0.52, z * e), Vector3(_nose(z) + 0.02, 0.72, z * e)], fore, 0.018, Color(0.45, 0.47, 0.53))
		_patch(func(u: float, v: float) -> Vector3: return Vector3(_nose(lerpf(0.0, 0.62, u)) + 0.014, lerpf(0.26, 0.38, v), lerpf(0.0, 0.62, u) * e), 10, 1, dark, FLAT, fore, fore, 0.012)
		for w: Array in [[0.12, -0.42, 0.05], [-0.5, -1.16, 0.2]]:
			_patch(func(u: float, v: float) -> Vector3: return _bubble(lerpf(lerpf(w[0], float(w[0]) - 0.04, v), lerpf(w[1], float(w[1]) + w[2], v), u), lerpf(0.2, 0.68, v), e, 0.008), 8, 4, glass, GLASS, Vector3(0, 0.6, 0), tilted)
		var foot := []
		for k in 25:
			foot.append(_bubble(lerpf(-1.85, 0.97, k / 24.0), 0.07, e, 0.01))
		_stroke(foot, tilted, 0.013)
		for ax: float in [d["fa"], d["ra"]]:
			var l := []
			for k in 17:
				l.append(_skin(ax + (float(d["wheel_r"]) + 0.05) * cos(PI * k / 16.0), 1.06, e, 0.008))
			_stroke(l, out, 0.022)
		for dx: float in [0.52, -0.46, -0.98]:
			var l := []
			for k in 11:
				l.append(_skin(dx - 0.05 * k / 10.0, lerpf(1.1 if dx > -0.9 else 2.0, 3.5, k / 10.0), e))
			_stroke(l, out, 0.013)
		var lid := []
		for k in 15:
			lid.append(_skin(lerpf(2.22, 0.95, k / 14.0), 4.05, e))
		_stroke(lid, up, 0.013)
		for k in 4:
			_cut([Vector2(0.98 - k * 0.07, 2.1), Vector2(0.95 - k * 0.07, 2.8), Vector2(0.915 - k * 0.07, 2.8), Vector2(0.945 - k * 0.07, 2.1)], e, dark, 0.0)  # gills
		# its word on the doors, with a brush
		var word := "POLICE"
		for i in word.length():
			for s: Array in LETTERS[word[i]]:
				var l := []
				for k in 5:
					var px := lerpf(s[0], s[2], k / 4.0)
					var py := lerpf(s[1], s[3], k / 4.0)
					var along := (i - 2.95 + px * 0.82) * 0.185 + py * 0.03
					var f := lerpf(1.45, 2.35, py)
					l.append(_skin(-0.1 + along * e, f, e, 0.011))
				_stroke_in(l, out, 0.052, Color(0.12, 0.13, 0.17))
		var tx := -2.407
		_quad(Vector3(tx, 0.62, 0.0), Vector3(tx, 0.62, 0.84 * e), Vector3(tx, 0.8, 0.84 * e), Vector3(tx, 0.8, 0.0), dark, FLAT, aft, true)
		for k in 3:  # three bars of light each side
			var z := 0.36 + k * 0.16
			_quad(Vector3(tx - 0.005, 0.65, z * e), Vector3(tx - 0.005, 0.65, (z + 0.12) * e), Vector3(tx - 0.005, 0.77, (z + 0.1) * e), Vector3(tx - 0.005, 0.77, (z - 0.02) * e), W_RED, FLAT, aft, true)
		_quad(Vector3(tx, 0.4, 0.0), Vector3(tx, 0.4, 0.2 * e), Vector3(tx, 0.5, 0.2 * e), Vector3(tx, 0.5, 0.0), Color(0.86, 0.85, 0.8), FLAT, aft, true)

# --- the toy pickup: a die-cast one, its yellow worn off by years of hands ---

const T_CAB := [[0.96, 1.24, -0.12, 0.885, 0.05], [1.44, 0.82, -0.06, 0.775, 0.07], [1.55, 0.68, -0.01, 0.71, 0.1], [1.615, 0.5, 0.12, 0.56, 0.12]]  # its cab from the belt up: height, front, back, half width, how far the corners are cut
const T_CREAM := Color(0.93, 0.89, 0.77)
const T_DARK := Color(0.16, 0.17, 0.2)
const T_CHROME := Color(0.74, 0.75, 0.77)


func _arch(x: float, at: float, low: float) -> float:
	var q := 0.47 * 0.47 - (x - at) * (x - at)
	return maxf(low, float(d["wheel_r"]) + sqrt(q)) if q > 0.0 else low


## The front and the cab below its windows, cut across at x: from the middle underneath, out and up to the middle on top.
func _truck_section(x: float) -> Array:
	var w := 0.95 - 0.03 * smoothstep(2.0, 2.4, x)
	var foot := _arch(x, d["fa"], 0.3)
	var top := 1.0 - 0.07 * smoothstep(1.2, 2.4, x)
	return [Vector3(x, minf(foot, 0.3), 0.0), Vector3(x, foot, w * 0.96), Vector3(x, maxf(0.62, foot + 0.02), w), Vector3(x, top - 0.1, w * 0.985), Vector3(x, top - 0.025, w * 0.92), Vector3(x, top, w * 0.8), Vector3(x, top + 0.015, 0.0)]


func _truck_side(x: float, y: float, e: float, off := 0.008) -> Vector3:
	var s := _truck_section(x)
	var a: Vector3 = s[2]
	var b: Vector3 = s[3]
	var z := lerpf(a.z, b.z, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0)) if y > a.y else lerpf((s[1] as Vector3).z, a.z, clampf((y - s[1].y) / maxf(0.01, a.y - s[1].y), 0.0, 1.0))
	return Vector3(x, y, (z + off) * e)


func _truck_ring(l: Array) -> Array:
	var c: float = l[4]
	return [Vector3(l[1], l[0], l[3] - c), Vector3(l[1] - c, l[0], l[3]), Vector3(l[2] + c, l[0], l[3]), Vector3(l[2], l[0], l[3] - c),
		Vector3(l[2], l[0], c - l[3]), Vector3(l[2] + c, l[0], -l[3]), Vector3(l[1] - c, l[0], -l[3]), Vector3(l[1], l[0], c - l[3])]


## The top of a rear fender, along it.
func _fender(x: float) -> float:
	return 0.3 + 0.62 * pow(maxf(0.0, 1.0 - pow(absf((x + 1.36) / 0.83), 5.0)), 0.5)


func _truck_body() -> void:
	var paint: Color = d["paint"]
	var from := verts.size()
	var n := 64
	for i in n:
		var a := _truck_section(lerpf(-0.12, 2.4, i / float(n)))
		var b := _truck_section(lerpf(-0.12, 2.4, (i + 1.0) / n))
		for q in a.size() - 1:
			for e: float in [1.0, -1.0]:
				_quad(_m(a[q], e), _m(b[q], e), _m(b[q + 1], e), _m(a[q + 1], e), paint if q > 0 else T_DARK, PAINT if q > 0 else TRIM, Vector3(a[q].x, 0.6, 0.0))
	for x: float in [-0.12, 2.4]:
		var s := _truck_section(x)
		for q in s.size() - 1:
			for e: float in [1.0, -1.0]:
				_tri(Vector3(x, 0.6, 0.0), _m(s[q], e), _m(s[q + 1], e), paint, PAINT, Vector3(signf(x), 0, 0), true)
	var mid := Vector3(0.4, 1.2, 0.0)
	for k in T_CAB.size() - 1:
		var a := _truck_ring(T_CAB[k])
		var b := _truck_ring(T_CAB[k + 1])
		for q in 8:
			_quad(a[q], a[(q + 1) % 8], b[(q + 1) % 8], b[q], paint, PAINT, mid)
	var lid := _truck_ring(T_CAB[-1])
	for q in 8:
		_tri(Vector3(0.31, 1.63, 0.0), lid[q], lid[(q + 1) % 8], paint, PAINT, Vector3.UP, true)
	_soften(from, verts.size())
	# the bed: two sides, the front wall and the tailgate, open on top
	for e: float in [1.0, -1.0]:
		_box(Vector3(-1.25, 0.7, 0.75 * e), Vector3(1.11, 0.3, 0.045), paint, PAINT)
		_box(Vector3(-1.25, 1.0, 0.765 * e), Vector3(1.11, 0.025, 0.07), paint, PAINT)  # (its rail)
		# a fender standing out from it
		from = verts.size()
		for i in 44:
			var x0 := lerpf(-0.535, -2.185, i / 44.0)
			var x1 := lerpf(-0.535, -2.185, (i + 1) / 44.0)
			var o0 := []
			var o1 := []
			for q: Array in [[x0, o0], [x1, o1]]:
				var x: float = q[0]
				var t := _fender(x)
				var f := minf(_arch(x, d["ra"], 0.3), t)
				(q[1] as Array).append_array([Vector3(x, f, 0.78 * e), Vector3(x, f, 0.965 * e), Vector3(x, lerpf(f, t, 0.5), 0.985 * e), Vector3(x, maxf(f, t - 0.05), 0.965 * e), Vector3(x, t, 0.9 * e), Vector3(x, t + 0.01, 0.78 * e)])
			for q in 5:
				_quad(o0[q], o1[q], o1[q + 1], o0[q + 1], paint, PAINT, Vector3(clampf(x0, -1.9, -0.85), 0.62, 0.8 * e))
		_soften(from, verts.size())
		_box(Vector3(-0.33, 0.36, 0.84 * e), Vector3(0.21, 0.05, 0.09), paint, PAINT)  # the step between it and the cab
	_box(Vector3(-0.19, 0.72, 0.0), Vector3(0.05, 0.29, 0.75), paint, PAINT)
	_box(Vector3(-2.335, 0.72, 0.0), Vector3(0.045, 0.3, 0.8), paint, PAINT)
	_box(Vector3(-1.25, 0.5, 0.0), Vector3(1.05, 0.08, 0.72), T_CREAM, TRIM)  # its cream floor, and the cream wall behind the cab
	_slab([Vector3(-0.24, 0.5, -0.7), Vector3(-0.24, 0.5, 0.7), Vector3(-0.24, 1.07, 0.7), Vector3(-0.24, 1.07, -0.7)], Vector3(-0.07, 0, 0), T_CREAM, TRIM)
	_box(Vector3(-0.05, 0.36, 0.0), Vector3(2.2, 0.1, 0.64), T_DARK, TRIM)


func _tube(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, kind: int) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	var from := verts.size()
	for k in 12:
		var p := u * cos(TAU * k / 12.0) + v * sin(TAU * k / 12.0)
		var q := u * cos(TAU * (k + 1) / 12.0) + v * sin(TAU * (k + 1) / 12.0)
		_quad(a + p * r0, a + q * r0, b + q * r1, b + p * r1, col, kind, (a + b) * 0.5)
		_tri(a, a + p * r0, a + q * r0, col, kind, -ax, true)
		_tri(b, b + p * r1, b + q * r1, col, kind, ax, true)
	_soften(from, verts.size())


func _truck_bits() -> void:
	for e: float in [1.0, -1.0]:
		# the wheels' humps in the bed, and the two stacks, leaning out
		_box(Vector3(-1.38, 0.64, 0.62 * e), Vector3(0.4, 0.09, 0.09), T_CREAM, TRIM)
		var foot := Vector3(-0.34, 0.3, 0.93 * e)
		var head := Vector3(-0.45, 1.44, 1.14 * e)
		_tube(foot, foot.lerp(head, 0.8), 0.085, 0.075, T_CREAM, TRIM)
		_tube(foot.lerp(head, 0.8), foot.lerp(head, 0.86), 0.06, 0.06, T_CREAM, TRIM)
		_tube(foot.lerp(head, 0.86), head, 0.07, 0.06, T_CREAM, TRIM)
		# the two long flats pressed into the bonnet, either side of its rib
		_slab([Vector3(2.2, 0.955, 0.1 * e), Vector3(2.2, 0.95, 0.34 * e), Vector3(1.42, 1.0, 0.34 * e), Vector3(1.42, 1.005, 0.1 * e)], Vector3(0, 0.022, 0), d["paint"], PAINT)
	# chrome in front, the bumpers
	_box(Vector3(2.41, 0.7, 0.0), Vector3(0.035, 0.16, 0.86), T_CHROME, METAL)
	_box(Vector3(2.44, 0.44, 0.0), Vector3(0.075, 0.075, 0.9), T_CHROME, METAL)
	_box(Vector3(-2.43, 0.39, 0.0), Vector3(0.075, 0.07, 0.86), T_DARK, TRIM)


func _truck_wheel(o: Vector3, z: Vector3, wr: float, ring: Callable, rim: Color) -> void:
	ring.call(o + z * 0.007, 0.0, 0.72 * wr, rim, METAL)  # white, with five windows cut in it
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var u := Vector3(cos(a), sin(a), 0.0) * wr
		var v := Vector3(-sin(a), cos(a), 0.0) * wr
		var g := o + z * 0.012
		_quad(g + u * 0.24 - v * 0.07, g + u * 0.52 - v * 0.2, g + u * 0.52 + v * 0.2, g + u * 0.24 + v * 0.07, Color(0.13, 0.13, 0.16), TRIM, z, true)
		_tri(g + u * 0.52 - v * 0.2, g + u * 0.6, g + u * 0.52 + v * 0.2, Color(0.13, 0.13, 0.16), TRIM, z, true)
	_disc(o + z * 0.015, 0.1 * wr, z, rim.darkened(0.25), 10)
	for rr: float in [wr, 0.73 * wr]:
		_round_line(o + z * 0.019, rr, z, 0.012)


func _truck_lines() -> void:
	var up := Vector3.UP
	var aft := Vector3.LEFT
	var fore := Vector3.RIGHT
	var teal := Color(0.16, 0.55, 0.55)
	var lo: Array = T_CAB[0]
	var hi: Array = T_CAB[1]
	# glass: the windscreen, the back window, a pane each side
	_patch(func(u: float, v: float) -> Vector3:
		var t := lerpf(0.1, 0.93, v)
		return Vector3(lerpf(lo[1], hi[1], t) + 0.012, lerpf(lo[0], hi[0], t) + 0.006, lerpf(-1.0, 1.0, u) * lerpf(0.79, 0.66, t)), 10, 4, teal, GLASS, Vector3(0.3, 0.9, 0), Vector3(0.75, 0.66, 0).normalized(), 0.016)
	_patch(func(u: float, v: float) -> Vector3:
		var t := lerpf(0.24, 0.88, v)
		return Vector3(lerpf(lo[2], hi[2], t) - 0.012, lerpf(lo[0], hi[0], t), lerpf(-0.64, 0.64, u)), 8, 3, teal, GLASS, Vector3(0.3, 1.2, 0), aft, 0.016)
	for e: float in [1.0, -1.0]:
		var out := Vector3(0, 0.2, e).normalized()
		_patch(func(u: float, v: float) -> Vector3:
			var t := lerpf(0.1, 0.9, v)
			return Vector3(lerpf(lerpf(lo[1], hi[1], t) - 0.15, 0.09, u), lerpf(lo[0], hi[0], t), (lerpf(lo[3], hi[3], t) + 0.012) * e), 8, 3, teal, GLASS, Vector3(0.4, 1.0, 0), out, 0.016)
		var side := Vector3(0, 0, e)
		var l := []
		for k in 9:  # the door, its handle, the fender's edge
			l.append(_truck_side(1.02, lerpf(0.94, 0.33, k / 8.0), e))
		_stroke(l, side, 0.016)
		l = []
		for k in 9:
			l.append(_truck_side(0.03, lerpf(0.94, 0.33, k / 8.0), e))
		_stroke(l, side, 0.016)
		_slab([_truck_side(0.1, 0.86, e), _truck_side(0.25, 0.86, e), _truck_side(0.25, 0.825, e), _truck_side(0.1, 0.825, e)], side * 0.03, T_DARK, TRIM)
		l = []
		for k in 13:
			l.append(_truck_side(lerpf(0.0, 2.36, k / 12.0), 0.86 - 0.02 * k / 12.0, e))
		_stroke(l, side, 0.011)
		l = []
		for k in 19:
			var a := PI * k / 18.0
			l.append(_truck_side(d["fa"] + 0.5 * cos(a), float(d["wheel_r"]) + 0.5 * sin(a), e, 0.012))
		_stroke(l, side, 0.02)
		l = []
		for k in 19:
			var a := PI * k / 18.0
			l.append(Vector3(d["ra"] + 0.5 * cos(a), float(d["wheel_r"]) + 0.5 * sin(a), 0.995 * e))
		_stroke(l, side, 0.02)
		for x: float in [-0.75, -1.25, -1.75]:  # boards of the floor run along it, ribs up its sides
			_stroke([Vector3(x, 0.6, 0.703 * e), Vector3(x, 0.96, 0.703 * e)], -side, 0.012)
		for z: float in [0.11, 0.33, 0.52]:
			_stroke([Vector3(-0.33, 0.585, z * e), Vector3(-2.27, 0.585, z * e)], up, 0.013)
		_stroke([Vector3(2.38, 0.95, 0.5 * e), Vector3(1.3, 1.02, 0.56 * e)], up, 0.012)
		_quad(Vector3(-2.384, 0.6, 0.69 * e), Vector3(-2.384, 0.6, 0.78 * e), Vector3(-2.384, 0.84, 0.78 * e), Vector3(-2.384, 0.84, 0.69 * e), Color(0.82, 0.16, 0.13), FLAT, aft, true)
		# lamps let into the grille
		_quad(Vector3(2.449, 0.6, 0.6 * e), Vector3(2.449, 0.6, 0.82 * e), Vector3(2.449, 0.81, 0.82 * e), Vector3(2.449, 0.81, 0.6 * e), Color(1.0, 0.96, 0.84), FLAT, fore, true)
		_stroke([Vector3(2.453, 0.6, 0.6 * e), Vector3(2.453, 0.6, 0.82 * e), Vector3(2.453, 0.81, 0.82 * e), Vector3(2.453, 0.81, 0.6 * e), Vector3(2.453, 0.6, 0.6 * e)], fore, 0.016)
	_quad(Vector3(2.448, 0.58, -0.55), Vector3(2.448, 0.58, 0.55), Vector3(2.448, 0.82, 0.55), Vector3(2.448, 0.82, -0.55), Color(0.2, 0.21, 0.25), FLAT, fore, true)
	for k in 4:
		_stroke_in([Vector3(2.452, 0.61 + k * 0.06, -0.54), Vector3(2.452, 0.61 + k * 0.06, 0.54)], fore, 0.022, T_CHROME)
	for k in 7:
		_stroke_in([Vector3(2.453, 0.59, -0.48 + k * 0.16), Vector3(2.453, 0.81, -0.48 + k * 0.16)], fore, 0.018, T_CHROME)
	for q: Array in [[0.6, 0.53, 0.89], [0.28, 0.64, 0.78]]:  # the tailgate's pressings, one inside the other
		var z: float = q[0]
		_stroke([Vector3(-2.385, q[1], -z), Vector3(-2.385, q[1], z), Vector3(-2.385, q[2], z), Vector3(-2.385, q[2], -z), Vector3(-2.385, q[1], -z)], aft, 0.016)
	for k in 9:  # the vents under the windscreen
		var z := -0.36 + k * 0.09
		_stroke([Vector3(1.27, 1.022, z), Vector3(1.36, 1.02, z)], up, 0.02)
	_stroke([Vector3(1.4, 1.02, -0.86), Vector3(1.4, 1.024, 0.0), Vector3(1.4, 1.02, 0.86)], up, 0.012)


# --- the buggy: a toy one, all springs and arms, its wheels out in the open ---

const B_DARK := Color(0.17, 0.175, 0.2)
const B_RED := Color(0.86, 0.17, 0.17)
const B_COPPER := Color(0.82, 0.55, 0.36)
# along it: x, how far out, its top, its foot
const B_HOOD := [[0.32, 0.37, 0.96, 0.34], [0.9, 0.34, 0.89, 0.32], [1.4, 0.275, 0.77, 0.33], [1.85, 0.22, 0.65, 0.34], [2.15, 0.16, 0.53, 0.35], [2.25, 0.1, 0.48, 0.37]]
const B_POD := [[-1.1, 0.6, 0.86, 0.46], [-0.98, 0.69, 0.93, 0.4], [-0.5, 0.7, 0.93, 0.34], [-0.1, 0.59, 0.88, 0.33], [0.25, 0.48, 0.84, 0.33], [0.6, 0.455, 0.8, 0.33], [0.95, 0.45, 0.74, 0.34], [1.25, 0.37, 0.66, 0.36], [1.5, 0.27, 0.56, 0.4]]


func _at(keys: Array, x: float, k: int) -> float:
	return _curve(keys.map(func(q: Array) -> Array: return [q[0], q[k]]), x)


## A rounded shell along the car through `keys`; `inner` is where its inside edge runs (0: it goes right across).
func _shell(keys: Array, inner: float, e: float, col: Color, kind: int, square := 3.2, n := 44) -> void:
	var from := verts.size()
	var last := []
	var mid0 := Vector3.ZERO
	for i in n + 1:
		var x := lerpf(keys[0][0], keys[-1][0], float(i) / n)
		var w := _at(keys, x, 1)
		var top := _at(keys, x, 2)
		var foot := _at(keys, x, 3)
		var zc := (w + inner) * 0.5 * e if inner > 0.0 else 0.0
		var hw := (w - inner) * 0.5 if inner > 0.0 else w
		var mid := Vector3(x, (top + foot) * 0.5, zc)
		var now := []
		for k in 25:
			var a := TAU * k / 24.0
			now.append(mid + Vector3(0, (top - foot) * 0.5 * signf(sin(a)) * pow(absf(sin(a)), 2.0 / square), hw * signf(cos(a)) * pow(absf(cos(a)), 2.0 / square)))
		if i > 0:
			for k in 24:
				_quad(last[k], now[k], now[k + 1], last[k + 1], col, kind, (mid + mid0) * 0.5)
		if i == 0 or i == n:
			for k in 24:
				_tri(mid, now[k], now[k + 1], col, kind, Vector3(-1.0 if i == 0 else 1.0, 0, 0), true)
		last = now
		mid0 = mid
	_soften(from, verts.size())


func _buggy_body() -> void:
	_shell(B_HOOD, 0.0, 1.0, Color(0.13, 0.135, 0.16), PAINT, 3.4)
	for e: float in [1.0, -1.0]:
		_shell(B_POD, 0.2, e, d["paint"], PAINT, 3.0)
	_shell([[-1.95, 0.3, 0.56, 0.28], [-1.8, 0.33, 0.62, 0.26], [0.4, 0.33, 0.62, 0.26], [0.6, 0.3, 0.5, 0.28]], 0.0, 1.0, B_DARK, TRIM, 5.0, 12)  # the tub it all sits on
	# the seat, the roof, the red scoop behind it
	_shell([[-0.62, 0.17, 1.14, 0.6], [-0.5, 0.2, 1.2, 0.6], [-0.36, 0.19, 1.12, 0.6], [-0.2, 0.2, 0.74, 0.6], [0.12, 0.18, 0.7, 0.6]], 0.0, 1.0, Color(0.27, 0.28, 0.32), TRIM, 3.0, 16)
	_shell([[-0.74, 0.27, 1.47, 1.4], [-0.5, 0.285, 1.48, 1.4], [-0.2, 0.275, 1.45, 1.38], [-0.1, 0.25, 1.4, 1.36]], 0.0, 1.0, Color(0.9, 0.95, 0.95), PAINT, 4.5, 12)
	_shell([[-1.2, 0.27, 1.24, 1.1], [-1.1, 0.3, 1.33, 1.1], [-0.85, 0.29, 1.43, 1.16], [-0.7, 0.28, 1.46, 1.3]], 0.0, 1.0, B_RED, PAINT, 4.5, 14)
	# the motor, finned, and the gearbox under it
	_shell([[-1.68, 0.2, 0.92, 0.5], [-1.6, 0.24, 1.0, 0.5], [-1.2, 0.24, 1.02, 0.5], [-1.1, 0.22, 0.95, 0.5]], 0.0, 1.0, Color(0.24, 0.25, 0.29), TRIM, 4.5, 12)


func _link(a: Vector3, b: Vector3, e: float, rad: float, col := B_DARK) -> void:
	_tube(_m(a, e), _m(b, e), rad, rad, col, TRIM)


func _buggy_bits() -> void:
	for e: float in [1.0, -1.0]:
		# the cage
		_link(Vector3(0.36, 0.93, 0.31), Vector3(-0.14, 1.4, 0.24), e, 0.028)
		_link(Vector3(-0.7, 1.4, 0.26), Vector3(-0.3, 0.86, 0.45), e, 0.028)
		_link(Vector3(-0.72, 1.4, 0.26), Vector3(-0.92, 0.88, 0.36), e, 0.028)
		_link(Vector3(-1.1, 1.14, 0.24), Vector3(-1.7, 0.86, 0.26), e, 0.026)
		_link(Vector3(-1.7, 0.86, 0.26), Vector3(-2.0, 0.5, 0.26), e, 0.026)
		# round lamps, one each side of the cockpit
		_link(Vector3(0.2, 0.84, 0.42), Vector3(0.2, 1.0, 0.45), e, 0.02)
		_tube(Vector3(0.14, 1.02, 0.46 * e), Vector3(0.25, 1.02, 0.46 * e), 0.06, 0.085, B_DARK, TRIM)
		# the front arms, two below and one above, and the bar the springs hang from
		_link(Vector3(1.42, 0.42, 0.2), Vector3(1.66, 0.4, 0.88), e, 0.03)
		_link(Vector3(1.95, 0.42, 0.16), Vector3(1.7, 0.4, 0.88), e, 0.03)
		_link(Vector3(1.5, 0.64, 0.22), Vector3(1.66, 0.56, 0.86), e, 0.026)
		_link(Vector3(1.86, 0.6, 0.18), Vector3(1.7, 0.56, 0.86), e, 0.026)
		_box(Vector3(1.68, 0.48, 0.88 * e), Vector3(0.07, 0.12, 0.05), B_DARK, TRIM)
		_link(Vector3(1.42, 0.7, 0.2), Vector3(1.4, 0.98, 0.33), e, 0.03)
		# the rear axle and its arms
		_link(Vector3(-1.22, 0.43, 0.3), Vector3(-1.22, 0.43, 0.86), e, 0.07)
		_link(Vector3(-0.98, 0.5, 0.4), Vector3(-1.2, 0.52, 0.76), e, 0.028)
		_link(Vector3(-1.55, 0.52, 0.3), Vector3(-1.26, 0.52, 0.76), e, 0.028)
		_link(Vector3(-1.46, 0.95, 0.2), Vector3(-1.46, 1.24, 0.34), e, 0.032)
		# the four springs: a fat red cap, then the thin red rod the coil winds round (_buggy_lines)
		for s: Array in _springs():
			var a: Vector3 = _m(s[0], e)
			var b: Vector3 = _m(s[1], e)
			_tube(a, a.lerp(b, 0.4), 0.07, 0.078, B_RED, TRIM)
			_tube(a.lerp(b, 0.4), a.lerp(b, 0.86), 0.034, 0.034, Color(0.6, 0.14, 0.15), TRIM)
			_tube(a.lerp(b, 0.86), b, 0.062, 0.05, B_RED, TRIM)
		# the wing's posts and its end plates
		_link(Vector3(-1.5, 1.0, 0.17), Vector3(-1.88, 1.4, 0.2), e, 0.034)
		_slab([Vector3(-1.64, 1.35, 0.92 * e), Vector3(-1.7, 1.49, 0.92 * e), Vector3(-2.22, 1.56, 0.92 * e), Vector3(-2.19, 1.31, 0.92 * e)], Vector3(0, 0, 0.035 * e), B_DARK, TRIM)
	_tube(Vector3(1.4, 0.98, -0.36), Vector3(1.4, 0.98, 0.36), 0.032, 0.032, B_DARK, TRIM)
	_tube(Vector3(-1.46, 1.24, -0.36), Vector3(-1.46, 1.24, 0.36), 0.032, 0.032, B_DARK, TRIM)
	for q: Vector2 in [Vector2(-1.7, 0.86), Vector2(-2.0, 0.5)]:
		_tube(Vector3(q.x, q.y, -0.28), Vector3(q.x, q.y, 0.28), 0.026, 0.026, B_DARK, TRIM)
	_shell([[2.2, 0.1, 0.5, 0.36], [2.3, 0.09, 0.48, 0.37]], 0.0, 1.0, B_DARK, TRIM, 3.0, 2)  # its rubber nose
	# the wing: hollowed, curling up at the back
	var from := verts.size()
	var last := []
	for i in 13:
		var t := i / 12.0
		var x := lerpf(-1.64, -2.2, t)
		var y := 1.405 - 0.05 * sin(PI * t * 0.8) + 0.13 * t * t * t
		var now := [Vector3(x, y, -0.92), Vector3(x, y, 0.92), Vector3(x, y - 0.035, 0.92), Vector3(x, y - 0.035, -0.92)]
		if i > 0:
			for k in 4:
				_quad(last[k], now[k], now[(k + 1) % 4], last[(k + 1) % 4], Color(0.2, 0.205, 0.23), TRIM, Vector3(x, y - 0.017, 0))
		last = now
	_soften(from, verts.size())
	for ax: float in [d["fa"], d["ra"]]:
		for e: float in [1.0, -1.0]:
			_buggy_tyre(ax, e)


func _springs() -> Array:
	return [[Vector3(1.41, 1.02, 0.36), Vector3(1.66, 0.47, 0.64)], [Vector3(-1.46, 1.28, 0.38), Vector3(-1.28, 0.5, 0.64)]]


## Where a tyre is: its middle, how big, how fat.
func _buggy_at(ax: float, e: float) -> Array:
	return [Vector3(ax, 0.41, 1.07 * e), 0.41, 0.15] if ax > 0.0 else [Vector3(ax, 0.44, 1.0 * e), 0.44, 0.205]


func _buggy_tyre(ax: float, e: float) -> void:
	var q := _buggy_at(ax, e)
	var c: Vector3 = q[0]
	var rad: float = q[1]
	var hw: float = q[2]
	var from := verts.size()
	var prof := [[-1.0, 0.62], [-1.0, 0.8], [-0.8, 0.93], [-0.4, 0.98], [0.4, 0.98], [0.8, 0.93], [1.0, 0.8], [1.0, 0.64], [0.72, 0.6]]
	for s in 28:
		var u0 := Vector3(cos(TAU * s / 28.0), sin(TAU * s / 28.0), 0.0)
		var u1 := Vector3(cos(TAU * (s + 1) / 28.0), sin(TAU * (s + 1) / 28.0), 0.0)
		for k in prof.size() - 1:
			var z0 := Vector3(0, 0, float(prof[k][0]) * hw * e)
			var z1 := Vector3(0, 0, float(prof[k + 1][0]) * hw * e)
			var r0: float = float(prof[k][1]) * rad
			var r1: float = float(prof[k + 1][1]) * rad
			_quad(c + u0 * r0 + z0, c + u1 * r0 + z0, c + u1 * r1 + z1, c + u0 * r1 + z1, Color(0.2, 0.2, 0.225), TRIM, c + (u0 + u1) * 0.5 * rad * 0.72)
		_tri(c - Vector3(0, 0, hw * e), c + u0 * 0.62 * rad - Vector3(0, 0, hw * e), c + u1 * 0.62 * rad - Vector3(0, 0, hw * e), B_DARK, TRIM, Vector3(0, 0, -e), true)
	_soften(from, verts.size())


func _buggy_lines() -> void:
	for ax: float in [d["fa"], d["ra"]]:
		for e: float in [1.0, -1.0]:
			var q := _buggy_at(ax, e)
			var c: Vector3 = q[0]
			var rad: float = q[1]
			var hw: float = q[2]
			var z := Vector3(0, 0, e)
			# the tread's knobs: blocks in front, studs set between each other behind
			var rows := 3 if ax > 0.0 else 5
			var round_ := 20 if ax > 0.0 else 24
			for row in rows:
				var across := lerpf(-0.76, 0.76, float(row) / (rows - 1))
				for s in round_:
					var a := TAU * (s + 0.5 * (row % 2)) / round_
					var u := Vector3(cos(a), sin(a), 0.0)
					var v := Vector3(-sin(a), cos(a), 0.0) * rad * TAU / round_ * 0.31
					var w := z * hw * (0.25 if ax > 0.0 else 0.145)
					var mid := c + z * hw * across + u * rad * (0.975 - 0.05 * smoothstep(0.4, 0.8, absf(across)))
					var lift := u * 0.026
					var b := [mid - v, mid - w, mid + v, mid + w] if ax < 0.0 else [mid - v - w, mid - v + w, mid + v + w, mid + v - w]
					_quad(b[0] + lift, b[1] + lift, b[2] + lift, b[3] + lift, Color(0.33, 0.335, 0.36), TRIM, u, true)
					for k in 4:
						_quad(b[k], b[(k + 1) % 4], b[(k + 1) % 4] + lift, b[k] + lift, Color(0.12, 0.12, 0.14), TRIM, mid)
			# the rim: red, set in a little, a worn white band round it, six holes
			var o := c + z * hw * 0.74
			_disc(o, 0.61 * rad, z, B_RED, 24)
			for s in 30:
				var a0 := TAU * s / 30.0
				var a1 := TAU * (s + 1) / 30.0
				var u0 := Vector3(cos(a0), sin(a0), 0.0) * rad
				var u1 := Vector3(cos(a1), sin(a1), 0.0) * rad
				if r.randf() < 0.86:
					_quad(o + z * 0.012 + u0 * 0.5, o + z * 0.012 + u1 * 0.5, o + z * 0.016 + u1 * r.randf_range(0.58, 0.61), o + z * 0.016 + u0 * 0.6, Color(0.93, 0.91, 0.87), FLAT, z, true)
			for k in 6:
				var a := TAU * k / 6.0 + 0.3
				_disc(o + z * 0.01 + Vector3(cos(a), sin(a), 0.0) * rad * 0.31, rad * 0.085, z, Color(0.36, 0.06, 0.08), 8)
			_tube(o, o + z * 0.06, 0.1 * rad, 0.08 * rad, B_DARK, TRIM)
			_round_line(o + z * 0.02, 0.62 * rad, z, 0.014)
			_round_line(o + z * 0.018, 0.49 * rad, z, 0.009)
	for e: float in [1.0, -1.0]:
		for s: Array in _springs():  # the coils
			var a: Vector3 = _m(s[0], e)
			var b: Vector3 = _m(s[1], e)
			var ax := (b - a).normalized()
			var u := ax.cross(Vector3.RIGHT).normalized()
			var v := ax.cross(u)
			var was := Vector3.ZERO
			for k in 61:
				var t := k / 60.0
				var p := a.lerp(b, lerpf(0.41, 0.85, t)) + (u * cos(t * TAU * 5.0) + v * sin(t * TAU * 5.0)) * 0.062
				if k > 0:
					_tube(was, p, 0.0115, 0.0115, B_COPPER, METAL)
				was = p
			_disc(a + Vector3(0.0, 0.0, 0.075 * e), 0.034, Vector3(0, 0, e), B_DARK, 10)
		_disc(Vector3(0.256, 1.02, 0.46 * e), 0.064, Vector3.RIGHT, Color(1.0, 0.96, 0.84), 14)
		_round_line(Vector3(0.26, 1.02, 0.46 * e), 0.066, Vector3.RIGHT, 0.012)
		# the shoulder line along each pod, and where it meets the bonnet
		var l := []
		for k in 22:
			var x := lerpf(-0.98, 1.3, k / 21.0)
			l.append(Vector3(x, lerpf(_at(B_POD, x, 3), _at(B_POD, x, 2), 0.72), (_at(B_POD, x, 1) + 0.004) * e))
		_stroke(l, Vector3(0, 0.3, e).normalized(), 0.013)
		_stroke([Vector3(-1.0, 0.935, 0.5 * e), Vector3(-0.62, 0.938, 0.42 * e), Vector3(-0.2, 0.9, 0.37 * e)], Vector3.UP, 0.013)
		_quad(Vector3(-2.02, 0.4, 0.18 * e), Vector3(-2.02, 0.4, 0.3 * e), Vector3(-2.02, 0.47, 0.3 * e), Vector3(-2.02, 0.47, 0.18 * e), Color(0.82, 0.16, 0.13), FLAT, Vector3.LEFT, true)
		_tube(Vector3(-1.89, 1.35, 0.2 * e), Vector3(-1.89, 1.4, 0.2 * e), 0.032, 0.026, Color(0.7, 0.7, 0.72), METAL)
	# the scoop's mouth, the motor's fins, the cockpit's front edge
	_patch(func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.05, -0.86, v)
		return Vector3(x, _curve([[-1.2, 1.24], [-1.1, 1.33], [-0.85, 1.43], [-0.7, 1.46]], x) + 0.008, lerpf(-1.0, 1.0, u) * lerpf(0.13, 0.16, v)), 8, 4, Color(0.12, 0.12, 0.15), TRIM, Vector3(-0.95, 1.0, 0), Vector3(-0.35, 0.94, 0).normalized(), 0.016)
	for k in 5:
		var x := -1.58 + k * 0.095
		_stroke([Vector3(x, 1.026, -0.2), Vector3(x, 1.026, 0.2)], Vector3.UP, 0.022)
	_stroke([Vector3(0.34, 0.968, -0.33), Vector3(0.36, 0.972, 0.0), Vector3(0.34, 0.968, 0.33)], Vector3.UP, 0.02)
	for k in 3:
		_stroke([Vector3(-1.78 - 0.12 * k, 1.385 + 0.02 * k * k, -0.86), Vector3(-1.78 - 0.12 * k, 1.385 + 0.02 * k * k, 0.86)], Vector3.UP, 0.009)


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
