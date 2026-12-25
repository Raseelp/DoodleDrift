extends Node
## What moves beside the open road (docs/open-road-plan.md, 2 and 3): trains from shed to shed, boats, the ferry, a tractor, wind
## turbines, the funfair's wheel, a plane landing, a helicopter over the pass, birds, smoke and flags.
##
## - street.gd tells it what there is as it lays the road (rail, water, landing, wheel, turbine, flags, tractor, smoke); on_block adds birds
##   and strollers. It goes with the road behind the car.
## - Nothing is drawn anew each frame: every thing is a mesh made once by the pen (ink.gd), and only its place or one number in
##   its shader changes. Birds and smoke are one drawing each, however many there are.
## - Two or three of them at a time, one in the rush and the chase, never two big ones together (_room). Those that may not move
##   stand still. All go by the game's own clock, so all stand still in a pause.
## - Nothing here can be run into and nothing crosses the road.
## Switches: open_more.gd.

const Ink = preload("res://scripts/ink.gd")
const Kit = preload("res://scripts/street_kit.gd")
const Kit3 = preload("res://scripts/street_kit3.gd")
const Kit4 = preload("res://scripts/street_kit4.gd")
const Kit5 = preload("res://scripts/street_kit5.gd")
const Planes = preload("res://scripts/air_kit.gd")
const More = preload("res://scripts/open_more.gd")
const Brush = preload("res://scripts/brush.gd")

const SEEN_FROM := 1500.0  # px from the car within which something counts as being on the screen, or nearly
const COACH := 77.0
const HUB := 112.0  # the big wheel at its full size: its middle, and how far it reaches
const REACH := 100.0
const BLADE := 62.0

static var shaders := {}  # (made once for all runs)

var g: Node
var low: Node2D  # trains, boats, the tractor: under all that stands
var air: Node2D  # birds and smoke: over it
var rng := RandomNumberGenerator.new()
var mats := {}  # name -> ShaderMaterial: "wheel", "turbine", "wave", "plane", "copter"
var trains: Array = []
var boats: Array = []
var tractors: Array = []
var turbines: Array = []  # [place, road length it goes with]
var wheels: Array = []  # the same
var chairs: Array = []  # [node, how fast, road length]
var landings: Array = []
var chimneys: Array = []  # [place, height, road length]
var flocks: Array = []
var making: Array = []  # what is still to be built, one a frame
var plane: Dictionary = {}
var copter: Dictionary = {}
var next_copter := 0.0
var next_flock := 900.0
var birds: MultiMeshInstance2D
var puffs: MultiMeshInstance2D
var turn := 0
var night_known := false  # whether these pens have what night adds to the pen (it is there only after the first road is laid)
var dark := 0.0  # how dark it is, as these pens have been told
var calm := false  # the rush and the chase: one at a time
var police := false
var unseen := 4  # frames at the start in which `firsts` are drawn
var firsts: Array[MeshInstance2D] = []  # of no size: what turns, waves, flies or lies over the car is ready before the first of it comes (a stop of 57 and 115 ms in the drive, on the phone)


func setup(game: Node) -> void:
	g = game
	rng.randomize()
	var kind := String(g.get("event")) if g.get("event") != null else ""
	calm = kind != ""
	police = kind in ["chase", "getaway"]
	next_copter = rng.randf_range(8.0, 20.0)


## Its layers and materials, with the first thing that needs them (a map without any of this has none of it).
func _ready_up() -> void:
	if low != null:
		return
	low = Node2D.new()
	g.world.add_child(low)
	g.world.move_child(low, g.towers.layer.get_index())
	air = Node2D.new()
	air.set_meta("flat", true)
	g.world.add_child(air)
	g.world.move_child(air, g.towers.layer.get_index() + 1)
	birds = _many(_bird_mesh(), 24)
	for k in 24:
		birds.multimesh.set_instance_color(k, Color(0.17, 0.17, 0.22, 0.95))
	puffs = _many(_puff_mesh(), 24)


## Up to `n` of one small drawing in one go.
func _many(mesh: ArrayMesh, n: int) -> MultiMeshInstance2D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var node := MultiMeshInstance2D.new()
	node.multimesh = mm
	air.add_child(node)
	RenderingServer.canvas_item_set_custom_rect(node.get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))
	return node


static func _strokes(list: Array, w: float) -> ArrayMesh:
	var segs := PackedVector2Array()
	for p: PackedVector2Array in list:
		for k in p.size() - 1:
			segs.append(p[k])
			segs.append(p[k + 1])
	var v := Brush.line_quads(segs, w)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## A bird with its wings up; the same drawing pressed flat and turned over is the rest of its beat.
static func _bird_mesh() -> ArrayMesh:
	return _strokes([PackedVector2Array([Vector2(-9, -5), Vector2(-5.5, -4.6), Vector2(-2, -1.5), Vector2(0, 0.6), Vector2(2, -1.5), Vector2(5.5, -4.6), Vector2(9, -5)]),
		PackedVector2Array([Vector2(-1.4, 0.4), Vector2(2.6, 0.9)])], 1.9)


static func _puff_mesh() -> ArrayMesh:  # a small cloud: paler inside, its outline in ink, a curl in it
	var lumps := [Vector3(-5.5, 1.5, 6.6), Vector3(4.8, 2.6, 6.2), Vector3(0.6, -4.2, 7.4)]
	var v := PackedVector2Array()
	var c := PackedColorArray()
	for o: Vector3 in lumps:
		for k in 12:
			v.append_array(PackedVector2Array([Vector2(o.x, o.y), Vector2(o.x, o.y) + Vector2.from_angle(k * TAU / 12.0) * o.z, Vector2(o.x, o.y) + Vector2.from_angle((k + 1) * TAU / 12.0) * o.z]))
	for k in v.size():
		c.append(Color(0.93, 0.92, 0.91, 0.9))
	var segs := PackedVector2Array()
	for o: Vector3 in lumps:
		for k in 18:
			var a := Vector2(o.x, o.y) + Vector2.from_angle(k * TAU / 18.0) * o.z
			var b := Vector2(o.x, o.y) + Vector2.from_angle((k + 1) * TAU / 18.0) * o.z
			if lumps.all(func(q: Vector3) -> bool: return q == o or ((a + b) * 0.5).distance_to(Vector2(q.x, q.y)) > q.z - 0.4):
				segs.append(a)
				segs.append(b)
	for q: Array in [[Vector2(-3.5, 2.5), Vector2(-1.0, 4.2)], [Vector2(-1.0, 4.2), Vector2(1.8, 3.2)], [Vector2(1.8, 3.2), Vector2(2.4, 0.8)]]:
		segs.append_array(PackedVector2Array(q))
	var lines := Brush.line_quads(segs, 1.3)
	v.append_array(lines)
	while c.size() < v.size():
		c.append(Color(0.2, 0.2, 0.25, 0.75))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## The pen's material with one more thing it can do: "wheel" and "turbine" turn what is drawn round its own middle (CUSTOM0.w: 100 and
## how high that is), "wave" lets a flag fly (CUSTOM0.w: 100 and how far from its pole), "plane" and "copter" lift all of it.
func _mat(kind: String) -> ShaderMaterial:
	if mats.has(kind):
		return mats[kind]
	var m: ShaderMaterial = (g.towers.mat as ShaderMaterial).duplicate()
	m.shader = _shader(kind)
	m.set_shader_parameter("night", dark)
	g.depth.mats.append(m)
	mats[kind] = m
	return m


func _shader(kind: String) -> Shader:
	var way: String = {"turbine": "wheel", "copter": "plane"}.get(kind, kind)
	var code: String = g.towers.mat.shader.code  # (by night the pen has more to it: night.gd)
	var made := "%s %d" % [way, code.hash()]
	if not shaders.has(made):
		var from := "vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;"
		assert(code.contains(from) and code.contains("seen(w, CUSTOM0.x)"))
		match way:
			"wheel":
				code = code.replace(from, "vec2 rr = vec2(VERTEX.x * cos(go) - CUSTOM0.x * sin(go), VERTEX.x * sin(go) + CUSTOM0.x * cos(go));\n	vec2 w = (MODEL_MATRIX * vec4(rr.x, VERTEX.y, 0.0, 1.0)).xy;")
				code = code.replace("seen(w, CUSTOM0.x)", "seen(w, rr.y + CUSTOM0.w - 100.0)")
			"wave":
				code = code.replace(from, from + "\n	float far = CUSTOM0.w - 100.0;\n	w += vec2(-turn.y, turn.x) * sin(go * 5.0 - far * 0.42 + VERTEX.x * 0.13) * far * 0.2;")
				code = code.replace("seen(w, CUSTOM0.x)", "seen(w, CUSTOM0.x + sin(go * 3.1 - far * 0.3 + VERTEX.y * 0.1) * far * 0.09)")
			_:
				code = code.replace("seen(w, CUSTOM0.x)", "seen(w, CUSTOM0.x + go)")
		var sh := Shader.new()
		sh.code = code.replace("void vertex() {", "uniform float go = 0.0;\nvoid vertex() {")
		shaders[made] = sh
	return shaders[made]


func _forget(kind: String) -> void:  # (every material is told where the camera is each frame: none is kept for nothing)
	if mats.has(kind):
		g.depth.forget(mats[kind])
		mats.erase(kind)


func _first() -> void:
	if firsts.is_empty():
		var none := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		var zero := PackedFloat32Array()
		zero.resize(12)
		var dot: Mesh = preload("res://scripts/night_glow.gd")._mesh(none, none, zero, zero, PackedInt32Array([0, 1, 2]))
		for m: ShaderMaterial in [_mat("wheel"), _mat("wave"), _mat("plane"), g.depth.abs_mat]:
			var mi := MeshInstance2D.new()
			mi.mesh = dot
			mi.material = m
			(g.over_group if m == g.depth.abs_mat else g.world).add_child(mi)  # (in the layer over the car: that one's own as well)
			RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))
			firsts.append(mi)
	unseen -= 1
	if unseen == 0:
		for mi in firsts:
			mi.queue_free()
		firsts.clear()


func _pen() -> Ink:
	return Ink.new(g.depth, {}, rng)


# ---------------------------------------------------------------- what the street tells it

## The big wheel at p, k of its full size. It looks the way the city's does.
func wheel(p: Vector2, k: float, end_len: float) -> void:
	_ready_up()
	var tw: Dictionary = g.towers._new(Ink._ob(p, Vector2.RIGHT, 78.0 * k, 18.0 * k), 60.0 * k, end_len)
	var pen := _pen()
	pen.small_box(Ink._ob(p, Vector2.RIGHT, 64.0 * k, 18.0 * k), 0.0, 4.0, Ink.PLAIN, Kit5.NAVY, Color(0.8, 0.82, 0.86), 1.6)
	for y: float in [-13.0 * k, 13.0 * k]:
		for e: float in [-1.0, 1.0]:
			pen.stroke(p + Vector2(54 * e * k, y), p + Vector2(0, y), 4.0, HUB * k, Vector2(3.0, 0), 0.0)
			pen.stroke(p + Vector2(54 * e * k, y), p + Vector2(0, y), 4.0, HUB * k, Vector2(1.8, 0), 0.0, Ink.NO_SIDE, Kit5.TEAL)
	g.towers._finish(tw, pen)
	making.append(func() -> void:
		if not is_instance_valid(tw["node"]):
			return
		var t := _pen()
		t.level_at(0.0)
		var dark := Color(0.2, 0.2, 0.25)
		var rad := REACH * k
		for y: float in [-8.0 * k, 8.0 * k]:
			for j in 24:
				var a := Vector2.from_angle(j * TAU / 24.0) * rad
				var b := Vector2.from_angle((j + 1) * TAU / 24.0) * rad
				_beam(t, a, b, y, 5.4 * k, dark)
				_beam(t, a, b, y, 3.2 * k, Kit5.TEAL if j % 2 == 0 else Kit5.WHITE)
				_beam(t, a * 0.62, b * 0.62, y, 1.6, dark)
			for j in 12:
				var a := Vector2.from_angle(j * TAU / 12.0) * rad
				_beam(t, Vector2.ZERO, a, y, 1.6, dark)
		for y: float in [-9.0 * k, 9.0 * k]:
			for j in 12:
				var a := Vector2.from_angle(j * TAU / 12.0) * rad
				_round_on(t, a, y, 11.6 * k, dark)
				_round_on(t, a, y + signf(y) * 0.4, 9.6 * k, Kit5.TINTS[j % 6])
				_round_on(t, a, y + signf(y) * 0.8, 4.4 * k, Kit5.BULB)
			_round_on(t, Vector2.ZERO, y + signf(y), 13.0 * k, dark)
			_round_on(t, Vector2.ZERO, y + signf(y) * 1.4, 11.0 * k, Kit5.GOLD)
		_about(t, HUB * k)
		var spin := Node2D.new()
		spin.position = p
		(tw["node"] as Node2D).add_child(spin)
		t.build(spin, _mat("wheel")))
	wheels.append([p, end_len])


## Marks all the pen has drawn as turning round a middle `h` up.
static func _about(pen: Ink, h: float) -> void:
	for k in pen.v.size():
		pen.cu[k * 4 + 3] = 100.0 + h


static func _beam(pen: Ink, p: Vector2, q: Vector2, y: float, w: float, col: Color) -> void:
	var n := (q - p).orthogonal().normalized() * w * 0.5
	pen.quad([Vector2(p.x - n.x, y), Vector2(q.x - n.x, y), Vector2(q.x + n.x, y), Vector2(p.x + n.x, y)], [p.y - n.y, q.y - n.y, q.y + n.y, p.y + n.y], [Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.01), Vector2(0, 0.01)], Ink.PLAIN, col, [3.0, 3.0, 3.0, 3.0])


static func _round_on(pen: Ink, a: Vector2, y: float, rad: float, col: Color) -> void:
	var n := 10 if rad > 4.0 else 6
	for j in n:
		for s: Vector2 in [a, a + Vector2.from_angle(j * TAU / n) * rad, a + Vector2.from_angle((j + 1) * TAU / n) * rad]:
			pen._corner(Vector2(s.x, y), s.y, Vector2(0.1, 0.1), Ink.PLAIN, col, 3.0, Ink.NO_SIDE)


## The flying chairs, going round their post.
func flying_chairs(p: Vector2, end_len: float) -> void:
	_ready_up()
	var tw: Dictionary = g.towers._new(Ink._ob(p, Vector2.RIGHT, 20.0, 20.0), 60.0, end_len)
	var pen := _pen()
	pen.drum(p, 20.0, 0.0, 5.0, Kit5.NAVY, Color(0.86, 0.8, 0.7), -pen.away, 1.5)
	for k in 5:
		pen.drum(p, 7.0, 5.0 + k * 10.0, 15.0 + k * 10.0, Kit5.GOLD if k % 2 == 0 else Kit5.BLUE, Kit5.GOLD, -pen.away, 1.2)
	var node := Node2D.new()
	node.position = p
	var t := _pen()
	t.level_at(pen.ground(p))
	for k in 9:
		var u := Vector2.from_angle(k * TAU / 9.0)
		var seat := u * 47.0
		t.line(u * 30.0, seat, 56.0, 26.0, 0.7, Ink.INK, 0.0)
		Kit5.ball(t, seat, 21.0, 3.6, Kit5.TINTS[k % 6])
		Kit5.ball(t, seat - u, 26.5, 2.2, Color(0.93, 0.76, 0.62))
	for k in 18:
		var a := Vector2.from_angle(k * TAU / 18.0) * 34.0
		var b := Vector2.from_angle((k + 1) * TAU / 18.0) * 34.0
		Kit5.flat(t, a, b, 53.0, 59.0, Kit5.GOLD if k % 2 == 0 else Kit5.NAVY)
	Kit5.cone(t, Vector2.ZERO, 34.0, 59.0, 74.0, Kit5.BLUE, Kit5.WHITE, 18)
	Kit5.ball(t, Vector2.ZERO, 76.0, 3.2, Kit5.GOLD)
	g.towers._finish(tw, pen)
	(tw["node"] as Node2D).add_child(node)
	t.build(node, g.towers.mat)
	chairs.append([node, 0.75, end_len])


## A wind turbine h high at p: its mast stands (street_kit5.gd turbine's drawing), its blades turn.
func turbine(p: Vector2, h: float, end_len: float) -> void:
	_ready_up()
	var tw: Dictionary = g.towers._new(Ink._ob(p, Vector2.RIGHT, 5.0, 5.0), h, end_len)
	tw["r"] = BLADE + 10.0
	var pen := _pen()
	Kit5.turbine_mast(pen, p, h)
	g.towers._finish(tw, pen)
	var t := _pen()
	t.level_at(0.0)
	var from := rng.randf() * TAU
	var dark := Color(0.2, 0.2, 0.25)
	for k in 3:
		var a := Vector2.from_angle(from + k * TAU / 3.0)
		var v := a.orthogonal()
		var shape := [a * 3.0 - v * 1.4, a * 13.0 - v * 1.4, a * BLADE - v * 0.4, a * BLADE + v * 0.6, a * 13.0 + v * 5.2, a * 3.0 + v * 1.8]
		for w: Array in [[1.35, dark], [0.0, Kit5.WHITE]]:
			var grow: float = w[0]
			var c := a * BLADE * 0.4 + v * 1.2
			for j in range(1, 5):
				for q: Vector2 in [shape[0], shape[j], shape[j + 1]]:
					var s: Vector2 = q + (a * signf((q - c).dot(a)) + v * signf((q - c).dot(v))) * grow
					t._corner(Vector2(s.x, 0.0 if grow > 0.0 else 0.3), s.y, Vector2(0.1, 0.1), Ink.PLAIN, w[1], 3.0, Ink.NO_SIDE)
	_round_on(t, Vector2.ZERO, 0.4, 5.6, dark)
	_round_on(t, Vector2.ZERO, 0.6, 4.4, Kit5.WHITE)
	_about(t, h + 1.0 + pen.ground(p))
	var node := Node2D.new()
	var u := Vector2.from_angle(Kit5.HEAD)
	node.position = p + u * 17.0
	node.rotation = Kit5.HEAD - PI * 0.5
	(tw["node"] as Node2D).add_child(node)
	t.build(node, _mat("turbine"))
	turbines.append([p, end_len])


## Flags on poles: [place, height, colour, from which height the pole begins (0)] each.
func flags(list: Array, end_len: float) -> void:
	if list.is_empty() or not More.FLAGS:
		return
	_ready_up()
	var box := Rect2(list[0][0], Vector2.ZERO)
	for e: Array in list:
		box = box.expand(e[0])
	var tw: Dictionary = g.towers._new(Ink._ob(box.get_center(), Vector2.RIGHT, box.size.x * 0.5 + 2.0, box.size.y * 0.5 + 2.0), 40.0, end_len, false)
	var pen := _pen()
	var t := _pen()
	for e: Array in list:
		var p: Vector2 = e[0]
		var h := float(e[1])
		pen.upright(p, float(e[3]) if e.size() > 3 else 0.0, h, 1.4, pen.across)
		var long := 17.0
		for s: Array in [[1.2, Color(0.2, 0.2, 0.25)], [0.0, e[2]]]:
			for k in 5:
				var x0 := long * k / 5.0
				var x1 := long * (k + 1) / 5.0
				var edge: float = float(s[0]) if k == 4 else 0.0
				for q: Vector2 in [Vector2(x0, h - 10.0), Vector2(x1, h - 10.0), Vector2(x1, h), Vector2(x0, h - 10.0), Vector2(x1, h), Vector2(x0, h)]:
					var far: float = q.x + (edge if q.x == x1 else 0.0)
					t._corner(p + pen.across * far, q.y + (float(s[0]) if q.y == h else -float(s[0])), Vector2(0.1, 0.1), Ink.PLAIN, s[1], 3.0, 100.0 + far)
	g.towers._finish(tw, pen)
	var node := Node2D.new()
	(tw["node"] as Node2D).add_child(node)
	t.build(node, _mat("wave"))


## Whether the chimneys' smoke rises (else towers.gd draws it standing).
func smokes() -> bool:
	return More.SMOKE


func smoke(p: Vector2, h: float, end_len: float) -> void:
	if not smokes():
		return
	_ready_up()
	chimneys.append([p, h, end_len])


## A railway: `line` from shed to shed, `out` away from the road.
func rail(run: PackedVector2Array, out: Vector2, end_len: float) -> void:
	if not More.TRAINS or run.size() < 150:
		return
	_ready_up()
	var line := Kit4.shifted(run, out, -Kit4.TRACKS * 0.5)
	var far := PackedFloat32Array([0.0])
	for k in range(1, line.size()):
		far.append(far[k - 1] + line[k].distance_to(line[k - 1]))
	var l0 := INF  # the road beside where it first comes near, and beside where it leaves
	var l1 := -INF
	for k: int in [72, line.size() - 72]:
		var l: float = g.lens[_road_at(line[k])]
		l0 = minf(l0, l)
		l1 = maxf(l1, l)
	if g.lens[_road_at(line[72])] > g.lens[_road_at(line[line.size() - 72])]:  # (they run the way you drive)
		line.reverse()
		var back := PackedFloat32Array()
		for k in far.size():
			back.append(far[far.size() - 1] - far[far.size() - 1 - k])
		far = back
	var t := {"line": line, "far": far, "long": far[far.size() - 1], "l0": l0, "l1": l1, "end": end_len, "d": -1.0, "v": 0.0, "cars": [], "wait": 0.0, "goods": rng.randf() < 0.4, "tint": Kit5.TINTS[rng.randi() % 6], "seed": rng.randi()}
	trains.append(t)
	var ways: Array = []  # each coach is drawn as it lies in the middle of the line
	var mid: Vector2 = (line[line.size() / 2 + 6] - line[line.size() / 2 - 6]).normalized()
	ways.append(mid)
	for k in 6:
		making.append(func() -> void: _coach(t, k, ways[0]))


func _road_at(p: Vector2) -> int:
	var best := INF
	var at := 0
	for k in range(0, g.road.size(), 3):
		var d: float = p.distance_squared_to(g.road[k])
		if d < best:
			best = d
			at = k
	return at


const PANE := Color(1.0, 0.93, 0.74)


func _coach(t: Dictionary, k: int, u: Vector2) -> void:
	if float(t["end"]) < g.lens[0]:
		return
	var node := Node2D.new()
	var pen := _pen()
	pen.level_at(0.0)
	var long := 56.0 if k == 0 else 74.0
	var body := Ink._ob(Vector2.ZERO, u, long * 0.5, 10.0)
	pen.bold = true
	pen.quad([body[0] + Kit.SUN * 9.0, body[1] + Kit.SUN * 9.0, body[2] + Kit.SUN * 9.0, body[3] + Kit.SUN * 9.0], [0.2, 0.2, 0.2, 0.2], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Ink.PLAIN, Color(0.12, 0.12, 0.16, 0.13), [3.0, 3.0, 3.0, 3.0])
	pen.bold = false
	if k > 0 and t["goods"]:
		var r := RandomNumberGenerator.new()
		r.seed = int(t["seed"]) + k
		Kit5.wagon_body(pen, Vector2.ZERO, u, r.randi() % 4, Kit5.TINTS[r.randi() % 6].lerp(Color(0.6, 0.55, 0.5), 0.4))
	else:
		var jobs: Array = []
		Kit4._stand_coach(jobs, body, u, long, k == 0, Color(0.88, 0.34, 0.27) if k == 0 else (t["tint"] as Color).lightened(0.12))
		(jobs[0][3] as Callable).call(pen)
		if k == 0:
			Kit5.bulb(pen, u * (long * 0.5 + 1.0), 8.0, 2.4)
		else:
			for e: float in [-1.0, 1.0]:  # (its windows: by night lit from end to end)
				var out := u.orthogonal() * e
				for j in 7:
					var a := u * ((j - 3) * 9.6 - 3.0) + out * 10.3
					Kit5.flat(pen, a, a + u * 6.0, 10.4, 14.8, PANE, out.angle(), Ink._lamp_of(PANE))
	pen.build(node, g.towers.mat)
	node.visible = false
	low.add_child(node)
	node.set_meta("way", u.angle())
	(t["cars"] as Array).append(node)


## The water along a stretch of the docks: `edge` the quay, `outs` away from it, `sea` the water, `used` what lies on it.
func water(edge: PackedVector2Array, outs: Array, sea: Array, used: Array, la: float, end_len: float) -> void:
	if not More.BOATS or edge.size() < 24:
		return
	_ready_up()
	var kinds: Array = ["boat", "trawler"]
	if rng.randf() < 0.4 and not boats.any(func(b: Dictionary) -> bool: return b["kind"] == "ferry"):
		kinds.push_front("ferry")
	for kind: String in kinds:
		if kind == "boat" and rng.randf() < 0.4:
			continue
		var off: float = {"ferry": 400.0, "trawler": 270.0, "boat": 215.0}[kind]
		var half: float = {"ferry": 44.0, "trawler": 20.0, "boat": 14.0}[kind]
		var path := PackedVector2Array()
		var best := PackedVector2Array()
		for k in range(0, edge.size(), 2):
			var p: Vector2 = edge[k] + Vector2(outs[k]) * off
			var ok: bool = Kit3.inside_all([p, p + Vector2(half, 0), p - Vector2(half, 0), p + Vector2(0, half), p - Vector2(0, half)], sea)
			for q in used:
				if ok and (q as Rect2).grow(half + 14.0).has_point(p):
					ok = false
			if ok and path.size() > 1 and (p - path[-1]).normalized().dot((path[-1] - path[-2]).normalized()) < 0.8:
				ok = false
			if ok and (path.is_empty() or p.distance_to(path[-1]) > 14.0):
				path.append(p)
			elif not ok:
				if path.size() > best.size():
					best = path
				path = PackedVector2Array()
		if path.size() > best.size():
			best = path
		for n in 3:  # (a boat goes in one long line, not along every stone of the quay)
			for k in range(1, best.size() - 1):
				best[k] = (best[k - 1] + best[k] * 2.0 + best[k + 1]) * 0.25
		var far := PackedFloat32Array([0.0])
		for k in range(1, best.size()):
			far.append(far[k - 1] + best[k].distance_to(best[k - 1]))
		if best.size() < 6 or far[-1] < (520.0 if kind == "ferry" else 260.0):
			continue
		if rng.randf() < 0.5:
			best.reverse()
			var back := PackedFloat32Array()
			for k in far.size():
				back.append(far[-1] - far[far.size() - 1 - k])
			far = back
		var b := {"kind": kind, "line": best, "far": far, "long": far[-1], "d": 0.0, "v": 0.0, "top": {"ferry": 46.0, "trawler": 34.0, "boat": 62.0}[kind], "l": la, "end": end_len, "go": false, "at": best[0], "node": null}
		boats.append(b)
		making.append(func() -> void: _boat(b))


func _boat(b: Dictionary) -> void:
	var line: PackedVector2Array = b["line"]
	var u := (line[line.size() / 2 + 1] - line[line.size() / 2 - 1]).normalized()
	var node := Node2D.new()
	var kind: String = b["kind"]
	var long: float = {"ferry": 150.0, "trawler": 54.0, "boat": 30.0}[kind]
	var wake := Node2D.new()
	wake.draw.connect(_wake.bind(wake, u, long))
	node.add_child(wake)
	var pen := _pen()
	pen.level_at(0.0)
	match kind:
		"ferry": Kit5.ferry_body(pen, Vector2.ZERO, u, long)
		"trawler": Kit5.boat_body(pen, Vector2.ZERO, u, long, Kit5.TINTS[rng.randi() % 5])
		_: Kit5.launch_body(pen, Vector2.ZERO, u, long, [Kit5.WHITE, Kit5.RED, Kit5.BLUE, Kit5.GOLD][rng.randi() % 4])
	pen.build(node, g.towers.mat)
	low.add_child(node)
	node.position = line[0]
	node.rotation = (line[1] - line[0]).angle() - u.angle()
	node.set_meta("way", u.angle())
	wake.modulate.a = 0.0
	b["wake"] = wake
	b["node"] = node


static func _wake(c: Node2D, u: Vector2, long: float) -> void:
	var v := u.orthogonal()
	var wide := long * 0.16
	var hull := PackedVector2Array([u * long * 0.5, u * long * 0.2 + v * wide, -u * long * 0.5 + v * wide, -u * long * 0.5 - v * wide, u * long * 0.2 - v * wide])
	c.draw_colored_polygon(Kit5._by(hull, Kit.SUN * 5.0), Color(0.1, 0.16, 0.26, 0.14))
	for e: float in [-1.0, 1.0]:
		for q: Array in [[0.32, 2.6, 0.9, 1.0], [-0.5, 1.9, 0.45, 0.8]]:
			var p := PackedVector2Array()
			for k in 9:
				var t := k / 8.0
				p.append(u * long * (float(q[0]) - t * float(q[1])) + v * e * (wide * 0.8 + t * long * float(q[2]) * 0.55) + v * sin(k * 2.1) * 0.9)
			c.draw_polyline(p, Color(1, 1, 1, float(q[3])), 2.2)
			c.draw_polyline(p, Color(0.2, 0.36, 0.56, 0.4), 0.9)


## A field on frame f a tractor goes round in: along its long sides and round its ends.
func tractor(f: Dictionary, end_len: float) -> void:
	_ready_up()
	var w: float = f["w"]
	var d: float = f["d"]
	var x0 := 34.0
	var y0 := d * 0.42
	var x1 := w - 34.0
	var y1 := d - 32.0
	var rad := minf(26.0, (y1 - y0) * 0.5)
	var p := PackedVector2Array()
	for c: Array in [[x1 - rad, y0 + rad, -0.5], [x1 - rad, y1 - rad, 0.0], [x0 + rad, y1 - rad, 0.5], [x0 + rad, y0 + rad, 1.0]]:
		for k in 7:
			var a := (float(c[2]) + k / 12.0) * PI
			p.append(Kit.at(f, float(c[0]) + cos(a) * rad, float(c[1]) + sin(a) * rad))
	p.append(p[0])
	var far := PackedFloat32Array([0.0])
	for k in range(1, p.size()):
		far.append(far[k - 1] + p[k].distance_to(p[k - 1]))
	var t := {"line": p, "far": far, "long": far[-1], "d": rng.randf() * far[-1], "end": end_len, "nodes": [], "at": p[0], "go": false}
	tractors.append(t)
	for k in 4:  # (it goes all the way round: drawn from four sides, what is behind it is behind it)
		making.append(func() -> void:
			if float(t["end"]) < g.lens[0] - 600.0:
				return  # (gone already)
			var node := Node2D.new()
			var pen := _pen()
			pen.level_at(0.0)
			Kit5.tractor_body(pen, Vector2.ZERO, k * PI * 0.5)
			pen.build(node, g.towers.mat)
			node.visible = false
			low.add_child(node)
			(t["nodes"] as Array).append(node))


## An airport's runway from a to b, beside road length l.
func landing(a: Vector2, b: Vector2, l: float, end_len: float) -> void:
	if not More.PLANE:
		return
	if (b - a).dot(Vector2.from_angle(g._dir_at(g.street._at(l)))) < 0.0:
		var t := a
		a = b
		b = t
	var pick := {}
	var best := INF
	for way in 2:  # the way you drive or towards you, whichever is seen better: never over the road
		var u := (b - a).normalized()
		var ok := true
		for k in range(0, g.road.size(), 4):
			var q: Vector2 = g.road[k]
			var x := (q - a).dot(u)
			if x > -1900.0 and x < 200.0 and absf((q - a).dot(u.orthogonal())) < 190.0:
				ok = false
				break
		if ok:
			var down := a + u * 350.0  # (just past where it touches: at road length `l` the picture shows that best)
			for k in range(0, g.road.size(), 4):
				if g.lens[k] < l - 900.0:
					continue
				var v := _on_view(down, g.road[k])
				var far := v.x * v.x * 4.0 + v.y * v.y
				if absf(v.x) < 400.0 and v.y > -900.0 and v.y < 620.0 and far < best:
					best = far
					pick = {"a": a, "u": u, "long": a.distance_to(b), "l": g.lens[k], "end": end_len}
		var t := a
		a = b
		b = t
	if not pick.is_empty():
		_ready_up()
		landings.append(pick)


## Where p is in the picture while the car is at `car`: how far to its side, and how far under it (less than 0: over it).
func _on_view(p: Vector2, car: Vector2) -> Vector2:
	var d := p - car
	var turn_now: Vector2 = g.depth.turn
	return Vector2(d.dot(turn_now), d.y * turn_now.x - d.x * turn_now.y)


# ---------------------------------------------------------------- with each new piece of road

## Each pen drawn with once at the start, too small to see: the first wheel or plane of a drive doesn't wait for its shader.
func _warm() -> void:
	_ready_up()
	for kind: String in ["wheel", "wave", "plane"]:
		var pen := _pen()
		pen.quad([Vector2.ZERO, Vector2(0.01, 0), Vector2(0.01, 0.01), Vector2(0, 0.01)], [0.0, 0.0, 0.0, 0.0], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Ink.PLAIN, Color.WHITE, [0.0, 0.0, 0.0, 0.0])
		var first := Node2D.new()
		first.position = g.road[mini(12, g.road.size() - 1)]
		air.add_child(first)
		pen.build(first, _mat(kind))
		first.create_tween().tween_callback(func() -> void:
			first.queue_free()
			if kind == "plane" and plane.is_empty():
				_forget("plane")).set_delay(1.5)


func on_block(from: int) -> void:
	if g.street == null:
		return
	if low == null:
		_warm()
	var a: float = g.lens[from]
	var b: float = g.lens[g.lens.size() - 1]
	var place: String = g.street.district_at((a + b) * 0.5)
	if More.BIRDS and place in ["highway", "pass", "docks", "suburb"] and b > next_flock and not (calm and place == "docks" and rng.randf() < 0.5):
		next_flock = b + rng.randf_range(1500.0, 2800.0)
		var i: int = g.street._at((a + b) * 0.5)
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		if place == "docks":
			side = g.street.sea_side(g.lens[i])
		var out := Vector2.from_angle(g._dir_at(i) + PI * 0.5) * side
		var off := float(g.widths[i]) * 0.5 + (330.0 if place == "docks" else rng.randf_range(105.0, 165.0))
		var c: Vector2 = g.road[i] + out * off
		if g.street._clear(c, 1e9, 95.0) and not g.wonders.wet(c):
			_ready_up()
			flocks.append(_flock(c, out, place, g.lens[i]))
	if More.STROLLERS and place in ["downtown", "suburb"]:
		for k in rng.randi_range(1, 2):
			var l := rng.randf_range(a, b)
			var kind: String = ["dog", "bike", "walk", "dog"][rng.randi() % 4]
			var n: int = g.crowd.people.size()
			var strip: Vector2 = g.crowd._strip(l)
			g.crowd._add(l, -1.0 if rng.randf() < 0.5 else 1.0, strip.y - 3.0, (58.0 if kind == "bike" else rng.randf_range(15.0, 24.0)) * (1.0 if rng.randf() < 0.5 else -1.0))
			if g.crowd.people.size() > n and kind != "walk":
				var p: Dictionary = g.crowd.people[-1]
				p["cheer"] = PackedVector2Array()
				p["segs"] = Kit5.with_dog(p["segs"], rng) if kind == "dog" else Kit5.on_bike(rng)


func _flock(c: Vector2, out: Vector2, place: String, l: float) -> Dictionary:
	var gulls := place == "docks"
	var list: Array = []
	for k in rng.randi_range(4, 6) if gulls else rng.randi_range(6, 11):
		var at := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 42.0)
		list.append({"p": at, "home": at, "g": g.depth.height_at(at), "h": rng.randf_range(70.0, 130.0) if gulls else 0.0, "v": Vector2.ZERO, "up": 0.0, "t": rng.randf() * 10.0, "k": rng.randf_range(0.8, 1.15), "late": rng.randf_range(0.0, 0.45)})
	return {"at": c, "out": out, "gulls": gulls, "list": list, "l": l, "end": l + 900.0, "up": -1.0, "way": out.rotated(rng.randf_range(-0.85, 0.85))}


# ---------------------------------------------------------------- each frame

func _process(delta: float) -> void:
	if unseen > 0 and not g.road.is_empty() and not g.has_method("_laying"):  # (the maps driven in laps have none of it)
		_first()
	if low == null or g.road.is_empty():
		return
	turn += 1
	if g.night != null and not night_known:
		night_known = true
		for kind: String in mats:
			mats[kind].shader = _shader(kind)
			mats[kind].set_shader_parameter("night", dark)
	if not making.is_empty() and turn % 2 == 0:
		(making.pop_front() as Callable).call()
	if turn % 20 == 0:
		_tidy()
	if g.state == "home":
		return
	if g.night != null and absf(float(g.night.dark) - dark) > 0.002:
		dark = g.night.dark
		for m: ShaderMaterial in mats.values():
			m.set_shader_parameter("night", dark)
	var car: Vector2 = g.pos
	var clock: float = g.clock
	if not turbines.is_empty() and turbines.any(func(e: Array) -> bool: return (e[0] as Vector2).distance_squared_to(car) < 2.6e6):
		mats["turbine"].set_shader_parameter("go", fposmod(-clock * 1.15, TAU))
	if mats.has("wheel") and wheels.any(func(e: Array) -> bool: return (e[0] as Vector2).distance_squared_to(car) < 3.0e6):
		mats["wheel"].set_shader_parameter("go", fposmod(clock * 0.2, TAU))
	for e: Array in chairs:
		if is_instance_valid(e[0]):
			(e[0] as Node2D).rotation = wrapf(clock * float(e[1]), -PI, PI)
	if mats.has("wave"):
		mats["wave"].set_shader_parameter("go", fposmod(clock, TAU * 100.0))
	_trains(delta, car)
	_boats(delta, car)
	_tractors(delta, car)
	_plane(delta, car)
	_copter(delta, car)
	_birds(delta, car)
	_smoke(clock, car)


## Whether one more may start to move near `at`.
func _room(at: Vector2, big: bool) -> bool:
	var n := 0
	var bigs := 0
	var near := func(p: Vector2) -> bool: return p.distance_squared_to(at) < SEEN_FROM * SEEN_FROM * 1.4
	for t: Dictionary in trains:
		if float(t["d"]) >= 0.0:
			n += 1
			bigs += 1
	for b: Dictionary in boats:
		if b["go"] and near.call(b["at"]):
			n += 1
			bigs += 1 if b["kind"] == "ferry" else 0
	for t: Dictionary in tractors:
		if t["go"] and near.call(t["at"]):
			n += 1
	if not plane.is_empty():
		n += 1
		bigs += 1
	if not copter.is_empty():
		n += 1
		bigs += 1
	for e: Array in wheels:
		if near.call(e[0]):
			n += 1
			bigs += 1
	if turbines.any(func(e: Array) -> bool: return near.call(e[0])):
		n += 1
	for f: Dictionary in flocks:
		if near.call(f["at"]) and (f["gulls"] or float(f["up"]) >= 0.0):
			n += 1
	return n < (1 if calm else 3) and not (big and bigs > 0)


func _tidy() -> void:
	players = players.filter(func(q: Variant) -> bool: return is_instance_valid(q))
	if not Game.sound_on:
		for q: AudioStreamPlayer2D in players:
			q.stop()
	var behind: float = g.lens[0] - 600.0
	for t: Dictionary in trains:
		if float(t["end"]) < behind:
			for c: Node in t["cars"]:
				c.queue_free()
	trains = trains.filter(func(t: Dictionary) -> bool: return float(t["end"]) >= behind)
	for b: Dictionary in boats:
		if float(b["end"]) < behind and b["node"] != null:
			(b["node"] as Node).queue_free()
	boats = boats.filter(func(b: Dictionary) -> bool: return float(b["end"]) >= behind or b["node"] == null)
	for t: Dictionary in tractors:
		if float(t["end"]) < behind:
			for c: Node in t["nodes"]:
				c.queue_free()
			t["nodes"] = []
	tractors = tractors.filter(func(t: Dictionary) -> bool: return float(t["end"]) >= behind)
	turbines = turbines.filter(func(e: Array) -> bool: return float(e[1]) >= behind)
	wheels = wheels.filter(func(e: Array) -> bool: return float(e[1]) >= behind)
	chairs = chairs.filter(func(e: Array) -> bool: return is_instance_valid(e[0]))
	chimneys = chimneys.filter(func(e: Array) -> bool: return float(e[2]) >= behind)
	landings = landings.filter(func(e: Dictionary) -> bool: return float(e["end"]) >= behind)
	flocks = flocks.filter(func(e: Dictionary) -> bool: return float(e["end"]) >= behind)


## Where on a line `d` along it is; `k` where to begin to look: [place, direction, k].
static func _on(line: PackedVector2Array, far: PackedFloat32Array, d: float, k: int) -> Array:
	k = clampi(k, 0, line.size() - 2)
	while k < line.size() - 2 and far[k + 1] < d:
		k += 1
	while k > 0 and far[k] > d:
		k -= 1
	var t := clampf((d - far[k]) / maxf(0.01, far[k + 1] - far[k]), 0.0, 1.0)
	return [line[k].lerp(line[k + 1], t), line[k + 1] - line[k], k]


func _trains(delta: float, car: Vector2) -> void:
	var here: float = g._progress_len()
	for t: Dictionary in trains:
		var cars: Array = t["cars"]
		if float(t["d"]) < 0.0:
			t["wait"] = float(t["wait"]) - delta
			if cars.size() < 6 or float(t["wait"]) > 0.0 or g.state != "play" or g.speed < 60.0 or here > float(t["l1"]) - 500.0:
				continue
			var v := clampf(g.speed * 0.94, 230.0, 420.0)
			if (float(t["l0"]) - here) / maxf(80.0, g.speed) > 1150.0 / v + 1.0 or not _room(car, true):
				continue
			t["v"] = v
			t["d"] = 0.0
			t["heard"] = false
			var high := PackedFloat32Array()  # how high the ground is along the line, at every fourth point of it
			for k in range(0, (t["line"] as PackedVector2Array).size() + 3, 4):
				high.append(g.depth.height_at(t["line"][mini(k, (t["line"] as PackedVector2Array).size() - 1)]))
			t["high"] = high
		t["d"] = float(t["d"]) + float(t["v"]) * delta
		var d: float = t["d"]
		var long: float = t["long"]
		if d - 6.0 * COACH > long:
			t["d"] = -1.0
			t["wait"] = 25.0
			for c: Node2D in cars:
				c.visible = false
			continue
		for k in cars.size():
			var c: Node2D = cars[k]
			var at := d - k * COACH - (0.0 if k == 0 else -9.0)
			if at < 42.0 or at > long - 42.0:  # (in the shed)
				c.visible = false
				continue
			var w := _on(t["line"], t["far"], at + 20.0, int(c.get_meta("k", 0)))
			var w0 := _on(t["line"], t["far"], at - 20.0, int(w[2]))
			c.set_meta("k", w[2])
			var mid := ((w[0] as Vector2) + (w0[0] as Vector2)) * 0.5
			c.visible = mid.distance_squared_to(car) < 2.9e6
			if not c.visible:
				continue
			var a: Vector2 = g.depth.put(w0[0], _high(t, at - 20.0, w0[2]))
			var b: Vector2 = g.depth.put(w[0], _high(t, at + 20.0, w[2]))
			c.position = (a + b) * 0.5
			c.rotation = (b - a).angle() - float(c.get_meta("way"))
			if k == 1 and not t["heard"] and c.position.distance_squared_to(car) < 640000.0:
				t["heard"] = true
				_heard(c, "train", TRAIN_DB)


## The ground's height `d` along a train's line, k the point of it before that.
static func _high(t: Dictionary, d: float, k: int) -> float:
	var high: PackedFloat32Array = t["high"]
	var far: PackedFloat32Array = t["far"]
	var x := (k + clampf((d - far[k]) / maxf(0.01, far[k + 1] - far[k]), 0.0, 1.0)) / 4.0
	var i := mini(int(x), high.size() - 2)
	return lerpf(high[i], high[i + 1], x - i)


const TRAIN_DB := -13.0
const PLANE_DB := -12.0
var players: Array = []


## A quiet sound that goes with something, once each time it comes past (never a loop).
func _heard(who: Node2D, kind: String, db: float) -> void:
	if not More.SOUNDS or not Game.sound_on or not g.snd.has(kind):
		return
	var q: AudioStreamPlayer2D = who.get_node_or_null("heard")
	if q == null:
		q = AudioStreamPlayer2D.new()
		q.name = "heard"
		q.max_distance = 1500.0
		q.attenuation = 1.2
		q.panning_strength = 0.8
		who.add_child(q)
		players.append(q)
	q.stream = g.snd[kind][0]
	q.volume_db = db
	q.play()


func _boats(delta: float, car: Vector2) -> void:
	for b: Dictionary in boats:
		if b["node"] == null:
			continue
		var node: Node2D = b["node"]
		var near: bool = (b["at"] as Vector2).distance_squared_to(car) < 1.7e6
		node.visible = near
		if not near:
			continue
		if not b["go"]:
			if float(b["d"]) > 0.0 or turn % 10 != 0 or not _room(b["at"], b["kind"] == "ferry"):
				continue
			b["go"] = true
		var left := float(b["long"]) - float(b["d"])
		var want := float(b["top"]) * clampf(left / 90.0, 0.0, 1.0)
		b["v"] = move_toward(float(b["v"]), want, 16.0 * delta)
		if left < 1.5:
			b["go"] = false
			(b["wake"] as Node2D).modulate.a = 0.0
			continue
		b["d"] = float(b["d"]) + maxf(1.0, float(b["v"])) * delta
		var w := _on(b["line"], b["far"], float(b["d"]), int(b.get("k", 0)))
		b["k"] = w[2]
		b["at"] = w[0]
		node.position = w[0]
		var ang := (w[1] as Vector2).angle() - float(node.get_meta("way"))
		node.rotation = lerp_angle(node.rotation, ang, 1.0 - exp(-delta * 1.2))
		(b["wake"] as Node2D).modulate.a = clampf(float(b["v"]) / float(b["top"]), 0.0, 1.0)


func _tractors(delta: float, car: Vector2) -> void:
	for t: Dictionary in tractors:
		var nodes: Array = t["nodes"]
		if nodes.size() < 4:
			continue
		var near: bool = (t["at"] as Vector2).distance_squared_to(car) < 1.7e6
		if not near:
			for c: Node2D in nodes:
				c.visible = false
			t["go"] = false
			continue
		if not t["go"] and turn % 10 == 0 and _room(t["at"], false):
			t["go"] = true
		if t["go"]:
			t["d"] = fposmod(float(t["d"]) + 21.0 * delta, float(t["long"]))
		var w := _on(t["line"], t["far"], fposmod(float(t["d"]) + 7.0, float(t["long"])), int(t.get("k", 0)))
		var w0 := _on(t["line"], t["far"], fposmod(float(t["d"]) - 7.0, float(t["long"])), int(w[2]))
		t["k"] = w[2]
		t["at"] = ((w[0] as Vector2) + (w0[0] as Vector2)) * 0.5
		var ang := ((w[0] as Vector2) - (w0[0] as Vector2)).angle()
		var side := posmod(roundi(ang / (PI * 0.5)), 4)
		var put: Vector2 = g.depth.put(t["at"], g.depth.height_at(t["at"]))
		for k in 4:
			var c: Node2D = nodes[k]
			c.visible = k == side
			c.position = put
			c.rotation = wrapf(ang - k * PI * 0.5, -PI, PI)


const PLANE_LONG := 120.0
const TOUCH := 420.0  # px a second as it comes down


func _plane(delta: float, car: Vector2) -> void:
	if plane.is_empty():
		if landings.is_empty() or g.state != "play" or turn % 6 != 0:
			return
		var here: float = g._progress_len()
		for e: Dictionary in landings:
			var left := (float(e["l"]) - here) / maxf(120.0, g.speed)  # (its wheels touch as the runway comes past)
			if left < 1700.0 / TOUCH and left > 0.5 and _room(car, true):
				landings.erase(e)
				_new_plane(e)
				break
		return
	var e := plane
	var t := float(e["t"]) + delta
	e["t"] = t
	var touch := 1700.0 / TOUCH  # s until its wheels are down
	var x := -1500.0 + TOUCH * t  # along the runway from its near end
	var h := 0.0
	if t >= touch - 2.0 and t - delta < touch - 2.0:
		_heard(e["node"], "plane_land", PLANE_DB)
	if t < touch:
		h = 300.0 * pow(1.0 - t / touch, 1.25)
	else:  # rolling out, slower and slower, to stand before the runway ends
		var room := float(e["long"]) - 200.0 - 130.0
		x = 200.0 + room * (1.0 - exp(-(t - touch) * TOUCH / room))
	var p: Vector2 = Vector2(e["a"]) + Vector2(e["u"]) * x
	var node: Node2D = e["node"]
	node.position = p
	node.visible = p.distance_squared_to(car) < 5.0e6
	mats["plane"].set_shader_parameter("go", h + lerpf(g.depth.height_at(p), float(e["ground"]), clampf(h / 200.0, 0.0, 1.0)))
	var shade: Node2D = e["shade"]
	shade.position = p + Ink.SUN * (h * 0.35 + 6.0)
	shade.modulate.a = clampf(1.0 - h / 80.0, 0.0, 1.0)  # (its shadow comes to it as it comes down on the runway; none falls on the road)
	shade.visible = node.visible and shade.modulate.a > 0.0
	if float(e["end"]) < g.lens[0] or t > touch + 4.0 and p.distance_to(car) > 2600.0:
		node.queue_free()
		shade.queue_free()
		plane = {}
		_forget("plane")


func _new_plane(e: Dictionary) -> void:
	plane = e
	var u: Vector2 = e["u"]
	var node := Node2D.new()
	node.set_meta("flat", true)
	g.world.add_child(node)
	g.world.move_child(node, air.get_index())
	var pen := _pen()
	pen.level_at(0.0)
	Planes.plane(pen, Vector2.ZERO, u.angle(), PLANE_LONG, {"tail": [Kit5.RED, Kit5.BLUE, Kit5.TEAL, Kit5.GOLD][rng.randi() % 4]})
	for q: Vector2 in [Vector2(-0.16, 0.47), Vector2(-0.16, -0.47), Vector2(0.44, 0.0)]:
		Kit5.bulb(pen, q.rotated(u.angle()) * PLANE_LONG, PLANE_LONG * 0.1, 2.2)
	pen.build(node, _mat("plane"))
	node.visible = false
	var shade := Polygon2D.new()
	shade.polygon = Planes.flat(Vector2.ZERO, u.angle(), PLANE_LONG)
	shade.color = Color(0.1, 0.12, 0.2, 0.2)
	low.add_child(shade)
	shade.visible = false
	plane["node"] = node
	plane["shade"] = shade
	plane["t"] = 0.0
	plane["ground"] = g.depth.height_at(e["a"])


const HOP_LONG := 74.0


## Now and then in the pass a helicopter comes over the mountains beside the road, stands in the air a moment and leaves the way it came.
func _copter(delta: float, car: Vector2) -> void:
	if copter.is_empty():
		if not More.COPTER or police or g.state != "play" or g.clock < next_copter or turn % 30 != 0:
			return
		next_copter = g.clock + 4.0
		var here: float = g._progress_len()
		var l: float = here + maxf(g.speed, 120.0) * 6.0  # (where the car is while it stands in the air)
		if g.street.district_at(here) != "pass" or g.street.district_at(l) != "pass" or l > g.lens[g.lens.size() - 1] - 400.0 or not _room(car, true):
			return
		var then: Vector2 = g.road[g.street._at(l)]
		for dl: float in [0.0, 200.0, -200.0, 400.0]:
			var i: int = g.street._at(l + dl)
			for side: float in [1.0, -1.0]:
				var out := Vector2.from_angle(g._dir_at(i) + PI * 0.5) * side
				var c: Vector2 = g.road[i] + out * 310.0
				var v := _on_view(c, then)
				var ok := absf(v.x) < 270.0 and v.y > -640.0 and v.y < 420.0
				if ok:
					for k in range(maxi(0, i - 260), mini(g.road.size(), i + 260), 5):  # (it never flies over the road)
						var q: Vector2 = g.road[k] - c
						if q.length() < 230.0 or q.dot(out) > 0.0 and absf(q.dot(out.orthogonal())) < 420.0:
							ok = false
							break
				if ok:
					_new_copter(c, out)
					next_copter = g.clock + rng.randf_range(60.0, 100.0)
					return
		return
	var e := copter
	var t := float(e["t"]) + delta
	e["t"] = t
	var c: Vector2 = e["c"]
	var out: Vector2 = e["out"]
	var side: Vector2 = e["side"]
	var node: Node2D = e["node"]
	var was := node.position
	if t < 4.6:
		var k := 1.0 - t / 4.6
		node.position = c + out * 1500.0 * k * k + side * 260.0 * k * k
	elif t < 7.6:
		node.position = c + side * (-26.0 * (1.0 - cos((t - 4.6) / 3.0 * PI)))
	else:
		var k := (t - 7.6) / 4.6
		node.position = c - side * (52.0 + 420.0 * k * k) + out * 1500.0 * k * k
	var go := node.position - was
	if go.length() > 40.0 * delta:
		node.rotation = lerp_angle(node.rotation, go.angle() - float(e["way"]), 1.0 - exp(-delta * 2.6))
	mats["copter"].set_shader_parameter("go", 185.0 + sin(t * 1.7) * 5.0)
	(e["rotor"] as Node2D).rotation = wrapf(t * 17.0, -PI, PI)
	node.visible = node.position.distance_squared_to(car) < 4.0e6
	if t > 12.4:
		node.queue_free()
		copter = {}
		_forget("copter")


func _new_copter(c: Vector2, out: Vector2) -> void:
	var way := (-out).angle()
	var node := Node2D.new()
	node.set_meta("flat", true)
	g.world.add_child(node)
	g.world.move_child(node, air.get_index())
	var pen := _pen()
	pen.level_at(0.0)
	Planes.copter(pen, Vector2.ZERO, way, HOP_LONG, Kit5.GOLD)
	Kit5.bulb(pen, Vector2.from_angle(way) * HOP_LONG * 0.4, HOP_LONG * 0.12, 2.0)
	pen.build(node, _mat("copter"))
	var spin := Node2D.new()
	spin.position = Vector2.from_angle(way) * HOP_LONG * 0.08
	node.add_child(spin)
	var t := _pen()
	t.level_at(0.0)
	Planes.rotor(t, HOP_LONG * 0.375, HOP_LONG * 0.56, 4, Color(0.3, 0.32, 0.4))
	t.build(spin, _mat("copter"))
	node.visible = false
	node.position = c + out * 1500.0
	copter = {"node": node, "rotor": spin, "t": 0.0, "c": c, "out": out, "side": out.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0), "way": way}


func _birds(delta: float, car: Vector2) -> void:
	var mm := birds.multimesh
	var many := 0
	var lie: float = g.cam_rot
	for f: Dictionary in flocks:
		if (f["at"] as Vector2).distance_squared_to(car) > 1.4e6 and float(f["up"]) < 0.0:
			continue
		var gulls: bool = f["gulls"]
		if float(f["up"]) < 0.0 and not gulls and (f["at"] as Vector2).distance_squared_to(car) < 520.0 * 520.0 and g.speed > 40.0:
			f["up"] = 0.0
		var up: bool = float(f["up"]) >= 0.0
		if up:
			f["up"] = float(f["up"]) + delta
			if float(f["up"]) > 9.0:
				f["end"] = -INF
				continue
		for b: Dictionary in f["list"]:
			if many >= mm.instance_count:
				break
			var beat := 0.0
			var lean_ := 0.0
			b["t"] = float(b["t"]) + delta
			var t: float = b["t"]
			if gulls:  # round and round over the water, mostly gliding
				var a := t * 0.42 * (1.0 if float(b["k"]) > 0.95 else -1.0)
				b["p"] = (b["home"] as Vector2) + Vector2(cos(a) * 74.0, sin(a) * 52.0)
				lean_ = sin(a) * 0.25
				beat = 0.55 + 0.45 * sin(t * 7.0) * smoothstep(0.3, 0.7, sin(t * 0.9))
			elif up and float(f["up"]) > float(b["late"]):
				var s := float(f["up"]) - float(b["late"])
				var v: Vector2 = Vector2(f["way"]).rotated((float(b["k"]) - 0.97) * 1.3) * minf(250.0, 60.0 + s * 150.0)
				b["p"] = (b["p"] as Vector2) + v * delta
				b["h"] = float(b["h"]) + (34.0 + minf(62.0, s * 50.0)) * delta
				beat = sin(t * (17.0 + float(b["k"]) * 3.0))
			var at: Vector2 = g.depth.seen(b["p"], float(b["h"]) + 4.0 + float(b["g"]))
			var k: float = float(b["k"]) * (1.0 if gulls or beat != 0.0 else 0.55)
			var x := Vector2.from_angle(lie + lean_) * k
			mm.set_instance_transform_2d(many, Transform2D(x, Vector2(-x.y, x.x) * (beat if beat != 0.0 else 0.35), at))
			many += 1
	if mm.visible_instance_count != many:
		mm.visible_instance_count = many


## Smoke from the chimneys near the car: curls that rise, grow and go.
func _smoke(clock: float, car: Vector2) -> void:
	var mm := puffs.multimesh
	var many := 0
	var drift := Ink.away.rotated(0.5)
	for e: Array in chimneys:
		if (e[0] as Vector2).distance_squared_to(car) > 1.4e6 or many + 6 > mm.instance_count:
			continue
		for k in 6:
			var t := fposmod(clock * 0.16 + k / 6.0 + float(e[1]) * 0.37, 1.0)
			var at: Vector2 = g.depth.seen(Vector2(e[0]) + drift * t * t * 80.0, float(e[1]) + 6.0 + t * 92.0)
			var s := 1.0 + t * 2.3
			var a: float = float(g.cam_rot) + k * 1.7 + t * 0.9
			var x := Vector2.from_angle(a) * s
			mm.set_instance_transform_2d(many, Transform2D(x, Vector2(-x.y, x.x), at))
			mm.set_instance_color(many, Color(1.0, 1.0, 1.0, 0.9 * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.4, 1.0, t))))
			many += 1
	if mm.visible_instance_count != many:
		mm.visible_instance_count = many
