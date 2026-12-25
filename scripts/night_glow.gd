extends Node2D
## What night.gd puts into its small picture of the light, made once and placed by the graphics chip: the lamps in patches of the map, the
## light on the road's edges, and each car's lamps. (All of it was worked out anew by the script every frame: a city has 1,800 lamps,
## and it took nearly as long as everything else in the race together.) What moves by itself (fireflies, phones) night.gd still draws.

const Depth = preload("res://scripts/depth.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const PATCH := 1200.0  # px: the lamps of so big a square are one drawing
const PIECE := 40  # points of an open road
const EDGE := Color(0.62, 0.68, 0.8)  # the light on the road's edges after dark
const EDGE_K := 0.05  # how strong it is: just enough to see where the road goes (0: none)
const LONG := 420.0  # px a car's beam reaches,
const WIDE := 150.0  # and its picture is to each side
const TOED := 0.035  # rad each lamp points outward
## From the world to a place in the small picture (`part`: how much smaller it is than the screen).
const PLACE := """
uniform vec2 cam_at;
uniform vec2 zoom = vec2(1.0);
uniform vec2 mid;
uniform float part = 4.0;
uniform float z = 1.0;
uniform float dark = 0.0;
vec2 px(vec2 w, float h) { return (seen(w, h) - cam_at) * zoom + mid; }
"""
const HEAD := "shader_type canvas_item;\nrender_mode unshaded, blend_add, skip_vertex_transform;\n"
## A lamp: CUSTOM0 its height, how far it reaches, how flat it lies, when it goes on; CUSTOM1 its colour, and whether it blinks.
const LAMPS := """
uniform sampler2D spot : repeat_disable, filter_linear;
uniform float t = 0.0;
varying flat vec3 col;
void vertex() {
	float odd = CUSTOM0.w;
	float k = smoothstep(0.1 + 0.5 * odd, 0.14 + 0.5 * odd, dark);  // (one after the other as it gets dark)
	if (dark < 0.75 && k < 1.0) k *= 0.4 + 0.6 * step(0.5, fract(sin(t * 40.0 + odd * 60.0)));  // (they flicker as they come on)
	if (CUSTOM1.w > 0.5) k *= smoothstep(0.35, 0.5, abs(fract(t * 0.9 + odd) - 0.5) * 2.0);
	col = CUSTOM1.rgb * k;
	vec2 at = px(VERTEX, CUSTOM0.x) + (UV * 2.0 - 1.0) * CUSTOM0.y * z * vec2(1.0, CUSTOM0.z);
	VERTEX = k > 0.0 ? at / part : vec2(-9.0);
}
void fragment() { COLOR = vec4(texture(spot, UV).rgb * col, 1.0); }
"""
## The road's edge: CUSTOM0 its height and which side of the line this is, CUSTOM1 the points before and after it. Soft, fading outwards
## (this picture is a quarter of the screen's size, and one hard line shows it).
const EDGES := """
uniform vec3 col;
varying float across;
void vertex() {
	vec2 a = px(CUSTOM1.xy, CUSTOM0.x);
	vec2 b = px(VERTEX, CUSTOM0.x);
	vec2 c = px(CUSTOM1.zw, CUSTOM0.x);
	vec2 u = normalize(b - a + vec2(1e-4, 0.0));
	vec2 v = normalize(c - b + vec2(1e-4, 0.0));
	if (distance(a, b) < 0.01) u = v;
	if (distance(b, c) < 0.01) v = u;
	vec2 n = normalize(vec2(-u.y - v.y, u.x + v.x) + vec2(1e-5, 0.0));
	n /= max(0.4, dot(n, vec2(-u.y, u.x)));
	across = CUSTOM0.y * 7.5;
	VERTEX = (b + n * across * z) / part;
}
void fragment() {
	float d = abs(across);
	COLOR = vec4(col * 3.0 * (1.0 - smoothstep(0.5, 7.5, d)), 1.0);
}
"""
## A car's lamps, on the ground as it lies (depth.gd): CUSTOM0 the place on the car (along, across, up) and which side; CUSTOM1 how far along
## and across the beam, what it is (0 beam, 1 light, 2 tail lamp, 3 its light on the road, 4 round the car) and how big.
const CAR := """
	vec2 mm = MODEL_MATRIX[3].xy;
	vec2 way = normalize(MODEL_MATRIX[0].xy);
	vec2 on = vec2(way.x * CUSTOM0.x - way.y * CUSTOM0.y, way.y * CUSTOM0.x + way.x * CUSTOM0.y);
	on = vec2(on.x * rot.x + on.y * rot.y, on.y * rot.x - on.x * rot.y);  // (as its picture lies: across the screen, up it)
	on = vec2(on.x, on.y * tall.x - CUSTOM0.z * 0.5 * tall.y);
	on = vec2(on.x * rot.x - on.y * rot.y, on.x * rot.y + on.y * rot.x);
	float toe = %f * CUSTOM0.w;
	vec2 f = vec2(way.x * cos(toe) - way.y * sin(toe), way.x * sin(toe) + way.y * cos(toe));
	vec2 w = mm + on + f * CUSTOM1.x + vec2(f.y, -f.x) * CUSTOM1.y;
""" % TOED
const CAR_END := """
	kind = CUSTOM1.z;
	float k = smoothstep(0.15, 0.4, dark) * (1.0 - out_);
	float size = CUSTOM1.w;
	if (kind > 1.5 && kind < 3.5) k *= mix(0.2, 0.7, brake) * (kind < 2.5 ? 1.4 : 1.0);
	if (kind > 2.5 && kind < 3.5) size = mix(26.0, 46.0, brake);
	col = COLOR.rgb * k;
	VERTEX = (px(w, h + (kind > 3.5 ? 6.0 : 0.0)) + (kind > 0.5 ? (UV * 2.0 - 1.0) * size * z : vec2(0.0))) / part;
}
void fragment() { COLOR = vec4((kind < 0.5 ? texture(beam, UV).rgb : texture(spot, UV).rgb) * col, 1.0); }
"""

var g: Node  # the map
var n_: Node  # night.gd
var lap := false  # the road is a lap: it is all there from the start
var lamp_mat: ShaderMaterial
var edge_mat: ShaderMaterial
var car_mats: Array[ShaderMaterial] = []  # yours (its tail lamps brake), and the others'
var patches := {}  # Vector2i -> {lamps, node, stale}
var taken := 0  # how many of the lamps are in a patch
var waits := 0
var edges := {}  # the light on the road's edges, in pieces: which -> its MeshInstance2D (a lap: one)
var crossed := 0  # how many bridges over itself the road had
var seen_at := Vector2.INF  # where the car was when it was last looked what is near
var far := 0.0  # px from the car to the furthest corner of what is seen
var cars: Array = []  # a MeshInstance2D each: yours first
static var _lamps_of := {}  # which car -> its lamps' mesh
var firsts: Array[MeshInstance2D] = []  # of no size, drawn while night.gd's `unseen` runs: the shaders of the lamps, the edges and the cars' beams are ready before dark


func setup(night: Node) -> void:
	n_ = night
	g = night.g
	lap = g.has_method("_laying")
	lamp_mat = _mat(HEAD + Depth.SEEN + PLACE + LAMPS)
	lamp_mat.set_shader_parameter("spot", night.spot)
	edge_mat = _mat(HEAD + Depth.SEEN + PLACE + EDGES)
	var ground: String = Depth.shader_code(false, "lift")
	ground = ground.replace("render_mode blend_mix;", "render_mode unshaded, blend_add, skip_vertex_transform;")
	ground = ground.replace("void vertex() {\n	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;", PLACE + """
uniform sampler2D spot : repeat_disable, filter_linear;
uniform sampler2D beam : repeat_disable, filter_linear;
uniform float out_ = 0.0;
uniform float brake = 0.0;
uniform vec2 rot = vec2(1.0, 0.0);
uniform vec2 tall = vec2(1.0);
varying flat vec3 col;
varying flat float kind;
void vertex() {""" + CAR)
	ground = ground.substr(0, ground.rfind("	VERTEX = (inverse")) + CAR_END
	for k in 2:
		var m := _mat(ground)
		m.set_shader_parameter("spot", night.spot)
		m.set_shader_parameter("beam", night.beam)
		m.set_shader_parameter("noise", g.depth.noise_tex)
		car_mats.append(m)
	car_mats[1].shader = car_mats[0].shader
	var zero := PackedFloat32Array()
	zero.resize(12)
	var dot := _mesh(PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), zero, zero, PackedInt32Array([0, 1, 2]))
	for m: ShaderMaterial in [lamp_mat, edge_mat, car_mats[0]]:
		firsts.append(_item(dot, m))


func _mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
	m.set_shader_parameter("part", n_.PART)
	g.depth.mats.append(m)  # (the camera's numbers come with everything else's)
	return m


func _item(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance2D:
	var mi := MeshInstance2D.new()
	mi.mesh = mesh
	mi.material = mat
	add_child(mi)
	RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))
	return mi


static func _mesh(v: PackedVector2Array, uv: PackedVector2Array, c0: PackedFloat32Array, c1: PackedFloat32Array, idx: PackedInt32Array, col := PackedColorArray()) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	arr[Mesh.ARRAY_INDEX] = idx
	if not col.is_empty():
		arr[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return m


# ---------------------------------------------------------------- made ahead, a little each frame (also by day)

## New lamps into their patches, and one patch made.
func tend() -> void:
	far = n_._far()
	var lamps: Array = n_.lamps
	while taken < lamps.size():
		var l: Dictionary = lamps[taken]
		taken += 1
		var key := Vector2i(((l["p"] as Vector2) / PATCH).floor())
		if not patches.has(key):
			patches[key] = {"lamps": [], "node": null, "stale": true}
		patches[key]["lamps"].append(l)
		patches[key]["stale"] = true
	if lap and edges.is_empty() and g.road.size() > 2 and n_.always:
		edges[0] = _edges(0, g.road.size() + g.road.size() % 2)
	waits += 1
	if g.state == "play" and waits % 4 != 0:  # (while driving, not every frame)
		return
	for key: Vector2i in patches:
		if patches[key]["stale"] and (lap or _off(key, g.pos) < far + 600.0):
			_make(patches[key])
			break


## Lamps that are gone (night.gd _prune took them out of its list).
func drop(gone: Array) -> void:
	taken -= gone.size()
	for l: Dictionary in gone:
		l["gone"] = true
		var key := Vector2i(((l["p"] as Vector2) / PATCH).floor())
		if patches.has(key):
			patches[key]["stale"] = true
	for key: Vector2i in patches.keys():
		if patches[key]["stale"] and patches[key]["lamps"].all(func(l: Dictionary) -> bool: return l.has("gone")):
			if patches[key]["node"] != null:
				patches[key]["node"].queue_free()
			patches.erase(key)


## How far a patch is from p.
func _off(key: Vector2i, p: Vector2) -> float:
	var a := Vector2(key) * PATCH
	return p.distance_to(p.clamp(a, a + Vector2(PATCH, PATCH)))


func _make(of: Dictionary) -> void:
	of["stale"] = false
	of["lamps"] = of["lamps"].filter(func(l: Dictionary) -> bool: return not l.has("gone"))
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var idx := PackedInt32Array()
	var low := sin(g.PITCH)
	var humps: Array = g.depth._humps_near
	if not lap:
		g.depth.settle()  # (the ground as it will be when the car gets there)
	for l: Dictionary in of["lamps"]:
		if not l.has("odd"):
			n_._first(l)
		if not l.has("z"):
			l["z"] = 0.0 if lap else g.depth.height_at(l["p"])
		var kind: String = l["kind"]
		var reach: float = l["reach"]
		var col: Color = l["col"]
		var h: float = l["z"]
		var spots: Array  # [height, reach, how flat, how strong]
		match kind:
			"pool":
				spots = [[h, reach, low, 1.0]]
			"house":
				spots = [[h, reach, 0.75, 0.85]]
			"sign":
				spots = [[h + float(l["h"]), reach * 0.6, 1.0, 0.42]]
			"flood":  # a beam from the lamp's head at p down to the ground at `to`, wider and paler as it goes
				spots = [[h + float(l["h"]), 40.0, 1.0, 1.3]]
				var long: float = (l["p"] as Vector2).distance_to(l["to"]) + float(l["h"])  # (its height too: seen from the side it is longer)
				var q := 8.0
				while q < long * 0.92:
					var u := q / long
					var wide := lerpf(11.0, reach * 0.42, u)
					spots.append([h + float(l["h"]) * (1.0 - u), wide, lerpf(1.0, low, u), 0.34 * (1.0 - 0.6 * u), (l["p"] as Vector2).lerp(l["to"], u)])
					q += wide * 0.45
				spots.append([h, reach, low, 0.4, l["to"]])
			_:
				spots = [[h, reach, low, 0.52], [h + float(l["h"]), 26.0, 1.0, 0.42]]
		for s: Array in spots:
			var at := v.size()
			for e: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				v.append(s[4] if s.size() > 4 else l["p"])
				uv.append(e)
				c0.append_array([s[0], s[1], s[2], l["odd"]])
				c1.append_array([col.r * s[3], col.g * s[3], col.b * s[3], 1.0 if kind == "blink" else 0.0])
			idx.append_array([at, at + 1, at + 2, at, at + 2, at + 3])
	g.depth._humps_near = humps
	if of["node"] == null:
		of["node"] = _item(null, lamp_mat)
		seen_at = Vector2.INF
	of["node"].mesh = _mesh(v, uv, c0, c1, idx) if not v.is_empty() else null


## Both edges of the road. Whatever the weather, they are drawn light, so that one sees where the road goes. `from` to `to`: points of the
## road counted from its very beginning, every other one of them; a lap in one go, and closed.
func _edges(from: int, to: int) -> MeshInstance2D:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var idx := PackedInt32Array()
	var gone := _gone()
	var n: int = g.road.size()
	for side: float in [-1.0, 1.0]:
		var run := PackedVector2Array()  # (with the point before and the one after, for which way it goes)
		for j in range(from - 2, to + 3, 2):
			var i := j - gone
			if lap:
				i = 0 if i == to else posmod(i, n)
			i = clampi(i, 0, n - 1)
			run.append(g.road[i] + Vector2.from_angle(g._dir_at(i)).orthogonal() * side * (float(g.widths[i]) * 0.5 - 3.0))
		for k in range(1, run.size() - 1):
			var p := run[k]
			var h := 0.0 if lap else _height(p, g.lens[clampi(from + (k - 1) * 2 - gone, 0, n - 1)])
			var at := v.size()
			for e: float in [-1.0, 1.0]:
				v.append(p)
				uv.append(Vector2.ZERO)
				c0.append_array([h, e, 0.0, 0.0])
				c1.append_array([run[k - 1].x, run[k - 1].y, run[k + 1].x, run[k + 1].y])
			if k > 1:
				idx.append_array([at - 2, at - 1, at, at, at - 1, at + 1])
	return _item(_mesh(v, uv, c0, c1, idx), edge_mat)


## How many points the road has lost behind the car.
func _gone() -> int:
	return 0 if lap else roundi(g.lens[0] / g.STEP)


## The road's own height there: on a bridge over itself, the bridge's.
func _height(p: Vector2, l: float) -> float:
	var h: float = g.depth.height_at(p)
	for cr: Dictionary in g.crossings:
		if l >= float(cr["up_a"]) and l <= float(cr["up_b"]):
			h += g._lift(cr, p)
	return h


## On an open road the edges come in pieces: one made a frame at most, as the car gets near it, and gone with the road behind.
func _pieces() -> void:
	var gone := _gone()
	var up := Vector2(INF, INF)
	if g.crossings.size() > crossed:  # (a bridge has come: what is there already goes up)
		up = Vector2(g.crossings[-1]["up_a"], g.crossings[-1]["up_b"]) / g.STEP
	crossed = g.crossings.size()
	for c: int in edges.keys():
		if (c + 1) * PIECE < gone or ((c + 1) * PIECE >= up.x and c * PIECE <= up.y):
			edges[c].queue_free()
			edges.erase(c)
	var last: int = gone + g.road.size() - 1
	for c in range(ceili(float(gone) / PIECE), ceili(float(last) / PIECE)):
		var to := mini((c + 1) * PIECE, last - last % 2)  # (the last one grows with the road)
		var off := INF
		for i: int in [c * PIECE, (c * PIECE + to) / 2, to]:
			off = minf(off, (g.road[i - gone] as Vector2).distance_to(g.pos))
		var near := off < far + 300.0
		if edges.has(c) and (int(edges[c].get_meta("to")) == to or not near):
			edges[c].visible = near
		elif near and to > c * PIECE:
			if edges.has(c):
				edges[c].queue_free()
			var humps: Array = g.depth._humps_near
			g.depth.settle()
			edges[c] = _edges(c * PIECE, to)
			edges[c].set_meta("to", to)
			g.depth._humps_near = humps
			break


# ---------------------------------------------------------------- each frame, after dark

func show_now() -> void:
	var dark: float = n_.dark
	for m: ShaderMaterial in [lamp_mat, edge_mat, car_mats[0], car_mats[1]]:
		m.set_shader_parameter("cam_at", g.cam.get_screen_center_position())
		m.set_shader_parameter("zoom", g.cam.zoom)
		m.set_shader_parameter("mid", g.view * 0.5)
		m.set_shader_parameter("z", g.cam.zoom.x * g.depth.spread.x)
		m.set_shader_parameter("dark", dark)
	lamp_mat.set_shader_parameter("t", g.clock)
	if seen_at.distance_squared_to(g.pos) > 2500.0:
		seen_at = g.pos
		for key: Vector2i in patches:
			if patches[key]["node"] != null:
				patches[key]["node"].visible = _off(key, g.pos) < far + 420.0  # (a floodlight's beam goes on into the next patch)
	if n_.always and not lap:
		_pieces()
	edge_mat.set_shader_parameter("col", Vector3(EDGE.r, EDGE.g, EDGE.b) * smoothstep(0.2, 0.7, dark) * EDGE_K)
	_cars()


func _cars() -> void:
	var up: Dictionary = {} if lap else g.on_upper
	for m in car_mats:
		m.set_shader_parameter("rot", Vector2.from_angle(g.cam_rot))
		m.set_shader_parameter("tall", Vector2(g.SHEET_TILT_COS * g.car_tall, g.car_tall))
		m.set_shader_parameter("lift_h", float(up["h"]) if not up.is_empty() else 0.0)
		if not up.is_empty():
			m.set_shader_parameter("lift_c", up["x"])
			m.set_shader_parameter("lift_r0", up["r0"])
			m.set_shader_parameter("lift_r1", up["r1"])
	car_mats[0].set_shader_parameter("brake", n_.tail)
	car_mats[0].set_shader_parameter("out_", n_.mine_out)
	_car(0, g.pos, g.heading, n_.mine if n_.mine != "" else g.car_id)
	var n := 1
	for c: Array in n_.cars:
		if (c[0] as Vector2).distance_squared_to(g.pos) < pow(far + LONG, 2.0):  # (else its light doesn't reach the screen)
			_car(n, c[0], c[1], c[2])
			n += 1
	for k in range(n, cars.size()):
		cars[k].visible = false


func _car(k: int, p: Vector2, way: float, id: String) -> void:
	if k >= cars.size():
		cars.append(_item(null, car_mats[mini(k, 1)]))
	var mi: MeshInstance2D = cars[k]
	mi.mesh = _lamps(id)
	mi.position = p
	mi.rotation = way
	mi.visible = n_.dark > 0.15


## A car's lamps are where its own model has them (vehicles.gd LAMPS), seen as its picture is: start_page.gd _car_lamps.
static func _lamps(id: String) -> ArrayMesh:
	if _lamps_of.has(id):
		return _lamps_of[id]
	var m: float = float(Vehicles.handling(id)["CAR_LEN"]) / float(Vehicles.SPECS[id]["len"])
	var long: float = float(Vehicles.SPECS[id]["len"]) * m
	var at: Vector3 = Vehicles.LAMPS[id] * m
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var idx := PackedInt32Array()
	var col := PackedColorArray()
	var warm := Color(1.0, 0.93, 0.76)
	var red := Color(1.0, 0.16, 0.1)
	var spots := [[0.0, 0.0, 0.0, 0.0, 4.0, 70.0, Color(0.3, 0.3, 0.33)]]  # (the car itself stays easy to see)
	for e: float in [-1.0, 1.0]:
		var from := v.size()
		for q in 7:  # (in pieces: the view gets smaller further off)
			for s: float in [-1.0, 1.0]:
				v.append(Vector2.ZERO)
				uv.append(Vector2(q / 6.0, s * 0.5 + 0.5))
				c0.append_array([at.x, at.z * e, 0.0, e])
				c1.append_array([LONG * q / 6.0, WIDE * s, 0.0, 0.0])
				col.append(warm)
			if q > 0:
				var b := from + q * 2
				idx.append_array([b - 2, b, b + 1, b - 2, b + 1, b - 1])
		spots.append([at.x, at.z * e, at.y, e, 1.0, 9.0, warm])  # the glass itself
		spots.append([-long * 0.49, at.z * 0.95 * e, 0.6 * m, e, 2.0, 10.0, red])
		spots.append([-long * 0.62, at.z * e, 0.0, e, 3.0, 0.0, red])
	for s: Array in spots:
		var i := v.size()
		for c: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			v.append(Vector2.ZERO)
			uv.append(c)
			c0.append_array([s[0], s[1], s[2], s[3]])
			c1.append_array([0.0, 0.0, s[4], s[5]])
			col.append(s[6])
		idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	_lamps_of[id] = _mesh(v, uv, c0, c1, idx, col)
	return _lamps_of[id]
