extends MeshInstance3D
## What comes off a car's tyres as it brakes to a stop in the studio: the same thing it leaves on the road (the Kumo's
## drawn smoke, the Hagane's black one, the Inazuma's leaves, the Tsuki's moon dust, the Kaze's flecks of paint,
## the Okami's torn paper, the Doro's mud, the Hayate's rubber), from
## the same pictures and in the same colours. All of it is one mesh, made again each frame while any is in the air.

const SmokeFx = preload("res://scripts/smoke_fx.gd")
const LeafFx = preload("res://scripts/leaf_fx.gd")
const DustFx = preload("res://scripts/dust_fx.gd")
const WindFx = preload("res://scripts/wind_fx.gd")
const WakeFx = preload("res://scripts/wake_fx.gd")
const TearFx = preload("res://scripts/tear_fx.gd")
const MudFx = preload("res://scripts/mud_fx.gd")
const SlickFx = preload("res://scripts/slick_fx.gd")
const RATES := {"slick": 130.0, "mud": 150.0, "tear": 95.0, "smoke": 170.0, "forge": 135.0, "wake": 230.0, "leaves": 300.0, "dust": 1000.0, "wind": 420.0}  # a second, while it brakes (which is short)
const MAX_BITS := 230
const FLOOR := 0.02

var tint := Callable()  # (Color) -> Color: its trail in another colour (looks.gd)
var kind := ""  # the car's effect ("": it has none of its own)
var bits: Array = []  # {p, v, age, life, r, cell, col, turn, spin, flip, arc}
var acc := 0.0
var count := 0
var mats := {}
var pts := PackedVector3Array()
var uvs := PackedVector2Array()
var cols := PackedColorArray()
var right := Vector3.RIGHT  # the camera's own axes, as this mesh sees them
var up := Vector3.UP


func _init() -> void:
	mesh = ArrayMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-40, -2, -10), Vector3(80, 12, 20))
	for q: Array in [["smoke", "smoke"], ["forge", "smoke"], ["wake", "smoke"], ["leaves", "leaves"], ["dust", "dust"], ["wind", "dust"], ["tear", "smoke"], ["mud", "smoke"], ["slick", "smoke"]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_texture = load("res://art/ink/%s.png" % q[1])
		m.render_priority = 10
		mats[q[0]] = m


## Emptied, ready for the next car.
func start(fx: String) -> void:
	kind = fx if RATES.has(fx) else ""
	bits.clear()
	acc = 0.0
	(mesh as ArrayMesh).clear_surfaces()


## One of each, drawn once unseen behind the start-up screen, so nothing is made ready in the middle of a change.
func warm() -> void:
	start("smoke")
	_quad(Vector3(0, 1, 0), right * 0.05, up * 0.05, _cell(0, 4, 2), Color(1, 1, 1, 0.02))
	_commit()


func emit(delta: float, at: Vector3, half: float) -> void:
	if kind == "":
		return
	acc += RATES[kind] * delta
	while acc >= 1.0:
		acc -= 1.0
		if bits.size() >= MAX_BITS:
			acc = 0.0
			return
		count += 1
		var side := 1.0 if count % 2 == 0 else -1.0
		var b := {"p": at + Vector3(randf_range(-0.15, 0.0), randf_range(-0.08, 0.08), side * half * randf_range(0.4, 1.2)), "age": 0.0, "turn": randf() * TAU, "spin": randf_range(-6.0, 6.0), "flip": randf() * TAU, "arc": count % 3}
		match kind:
			"smoke", "forge":
				b.merge({"v": Vector3(randf_range(-1.1, 0.7), randf_range(0.1, 0.8), side * randf_range(0.2, 1.5)), "life": randf_range(1.2, 2.0), "r": randf_range(0.17, 0.38), "cell": randi() % 4, "col": Color.WHITE})
			"wake":  # (a splash of foam, thrown up and falling back)
				b.merge({"v": Vector3(randf_range(-1.6, 1.3), randf_range(0.6, 3.1), side * randf_range(0.2, 2.0)), "life": randf_range(0.8, 1.5), "r": lerpf(0.05, 0.27, pow(randf(), 1.6)), "cell": randi() % 4, "col": Color.WHITE})
			"tear":  # (scraps of the page, white on one side and the siren's colours on the other)
				var corners: Array = []
				for k in 7:
					corners.append(Vector2.from_angle(TAU * k / 7.0 + randf_range(-0.25, 0.25)) * randf_range(0.6, 1.15) * Vector2(1.25, 0.8))
				b.merge({"v": Vector3(randf_range(-1.6, 1.5), randf_range(0.9, 3.5), side * randf_range(0.3, 2.3)), "life": randf_range(1.5, 2.4), "r": lerpf(0.08, 0.27, pow(randf(), 1.4)), "cell": 0, "col": [TearFx.RED, TearFx.BLUE, TearFx.NIGHT][count % 3], "form": corners})
			"mud":  # (wet drops and clods off the tyres, lying flat where they land)
				var drop: Array = []
				for k in 7:
					drop.append(Vector2.from_angle(TAU * k / 7.0 + randf_range(-0.2, 0.2)) * randf_range(0.65, 1.1) * Vector2(1.35, 0.8))
				var tone: Color = [MudFx.WET, MudFx.DEEP, MudFx.WET, MudFx.DRY][randi() % 4]
				b.merge({"v": Vector3(randf_range(-1.9, 1.0), randf_range(0.5, 2.7), side * randf_range(0.2, 2.1)), "life": randf_range(1.3, 2.3), "r": lerpf(0.025, 0.12, pow(randf(), 2.2)), "cell": 0, "col": tone, "face": tone.lightened(0.08), "form": drop})
			"slick":  # (strips of rubber, and every fourth a spark)
				var hot := count % 4 == 0
				var strip: Array = []
				for k in 7:
					strip.append(Vector2.from_angle(TAU * k / 7.0 + randf_range(-0.15, 0.15)) * randf_range(0.8, 1.1) * (Vector2(1.9, 0.22) if hot else Vector2(1.6, 0.5)))
				var tone: Color = SlickFx.SPARK if hot else (SlickFx.RED if count % 13 == 0 else SlickFx.RUBBER.lightened(randf() * 0.2))
				b.merge({"v": Vector3(randf_range(-2.6, 0.8), randf_range(0.5, 2.9), side * randf_range(0.2, 2.2)), "life": randf_range(0.4, 0.8) if hot else randf_range(1.3, 2.3), "r": randf_range(0.05, 0.09) if hot else lerpf(0.03, 0.1, pow(randf(), 1.7)), "cell": 0, "col": tone, "face": tone.lightened(0.1), "form": strip})
			"leaves":
				b.merge({"v": Vector3(randf_range(-1.8, 1.9), randf_range(0.8, 3.4), side * randf_range(0.4, 2.6)), "life": randf_range(1.7, 2.6), "r": randf_range(0.11, 0.19), "cell": randi() % 4, "col": LeafFx.COLS[LeafFx.MIX[randi() % LeafFx.MIX.size()]]})
			"dust":
				var star := count % 9 == 0
				b.merge({"v": Vector3(randf_range(-1.7, 1.8), randf_range(0.1, 1.9), side * randf_range(0.1, 2.4)), "life": randf_range(1.2, 2.1), "r": randf_range(0.08, 0.14) if star else lerpf(0.014, 0.042, pow(randf(), 2.0)), "cell": 2 + randi() % 2 if star else randi() % 2, "col": DustFx.STARS[randi() % DustFx.STARS.size()] if star else DustFx.GRAINS[randi() % DustFx.GRAINS.size()]})
			"wind":
				b.merge({"v": Vector3(randf_range(-1.6, 2.0), randf_range(0.5, 3.0), side * randf_range(0.3, 2.3)), "life": randf_range(1.1, 1.8), "r": randf_range(0.03, 0.075), "cell": 0, "col": WindFx.INK if count % 11 == 0 else WindFx.PAINTS[randi() % WindFx.PAINTS.size()]})
		bits.append(b)


## A frame of it, seen by `cam`; `clear` keeps a bit out of the car's body. True while any is in the air.
func step(delta: float, cam: Camera3D, clear: Callable) -> bool:
	if bits.is_empty():
		return false
	var see := (get_parent() as Node3D).global_transform.basis.inverse() * cam.global_transform.basis
	right = see.x.normalized()
	up = see.y.normalized()
	var fall: float = {"tear": 2.6, "mud": 6.5, "slick": 7.0, "smoke": -0.35, "forge": -0.5, "wake": 5.5, "leaves": 3.4, "dust": 0.12, "wind": 6.0}[kind]
	var slow := exp(-delta * float({"tear": 1.7, "mud": 0.8, "slick": 0.7, "smoke": 1.3, "forge": 1.3, "wake": 0.7, "leaves": 1.5, "dust": 2.2, "wind": 0.8}[kind]))
	for i in range(bits.size() - 1, -1, -1):
		var b: Dictionary = bits[i]
		b["age"] += delta
		if b["age"] >= b["life"]:
			bits.remove_at(i)  # (in order: the newest stay on top)
			continue
		var v: Vector3 = b["v"]
		v.y -= fall * delta
		v *= slow
		b["v"] = v
		var p: Vector3 = clear.call((b["p"] as Vector3) + v * delta, v, float(b["r"]), b)
		if p.y <= FLOOR and fall > 0.0:
			p.y = FLOOR
			b["v"] = Vector3(v.x, 0.0, v.z) * exp(-delta * 7.0)
		else:
			b["turn"] += float(b["spin"]) * delta
			b["flip"] += absf(float(b["spin"])) * 1.6 * delta
		b["p"] = p
	(mesh as ArrayMesh).clear_surfaces()
	if bits.is_empty():
		return true  # (once more, so it's wiped)
	if kind in ["smoke", "forge", "wake"]:
		_bank()
	elif kind in ["tear", "mud", "slick"]:
		_scraps()
	else:
		_loose()
	_commit()
	return true


func _cell(c: int, wide: int, tall: int, turned := false) -> PackedVector2Array:
	var s := Vector2(1.0 / wide, 1.0 / tall)
	var a := Vector2(c % wide, c / wide) * s
	var q := PackedVector2Array([a, a + Vector2(s.x, 0), a + s, a + Vector2(0, s.y)])
	return PackedVector2Array([q[2], q[3], q[0], q[1]]) if turned else q


func _quad(p: Vector3, x: Vector3, y: Vector3, uv: PackedVector2Array, col: Color) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		pts.append(p + x * [-1.0, 1.0, 1.0, -1.0][k] + y * [1.0, 1.0, -1.0, -1.0][k])
		uvs.append(uv[k])
		cols.append(col)


func _commit() -> void:
	if pts.is_empty():  # (all of it too faint to draw)
		return
	if tint.is_valid():
		for i in cols.size():
			cols[i] = tint.call(cols[i])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	(mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	(mesh as ArrayMesh).surface_set_material(0, mats[kind])
	pts.clear()
	uvs.clear()
	cols.clear()


## The smoke: as on the road (smoke_fx.gd), every blob's back first, then every pen line, shade and light, so that they
## join into one drawn bank.
func _bank() -> void:
	var forge := kind == "forge"
	var wet := kind == "wake"
	var rs: Array = []
	for b: Dictionary in bits:
		var t: float = b["age"] / b["life"]
		rs.append(float(b["r"]) * (0.4 + 0.6 * ease(minf(1.0, t * 3.5), 0.4)) * (1.0 - smoothstep(0.5, 1.0, t)) / SmokeFx.FULL)
	for part in 5:
		for i in bits.size():
			var b: Dictionary = bits[i]
			var h: float = rs[i]
			var p: Vector3 = b["p"]
			var cell: int = b["cell"]
			if h < 0.01:
				continue
			var t: float = b["age"] / b["life"]
			var hot := minf(t * 1.5, 0.999) * 3.0
			var fire: Color = (SmokeFx.HOT[int(hot)] as Color).lerp(SmokeFx.HOT[int(hot) + 1], hot - int(hot))
			var pen := h + minf(0.02, h * 0.3)
			match part:
				0: _quad(p + (right * 0.03 - up * 0.035 if forge else up * 0.02 - right * 0.024), right * pen, up * pen, _cell(cell, 4, 2), fire if forge else WakeFx.WATER if wet else SmokeFx.DUSK)
				1: _quad(p, right * pen, up * pen, _cell(cell, 4, 2), WakeFx.EDGE if wet else SmokeFx.INK)
				2: _quad(p, right * h, up * h, _cell(cell, 4, 2), SmokeFx.COAL if forge else WakeFx.FOAM_SHADE if wet else SmokeFx.SHADE)
				3: _quad(p + (up - right) * h * 0.09, right * h * 0.86, up * h * 0.86, _cell(cell, 4, 2), SmokeFx.COAL_LIGHT if forge else WakeFx.FOAM if wet else SmokeFx.LIGHT)
				4:
					if h < 0.09:
						continue
					if b["arc"] == 0:
						_quad(p, right * h, up * h, _cell(cell + 4, 4, 2), Color(SmokeFx.INK, 0.7))
					elif forge and b["arc"] == 1 and t < 0.5:
						_quad(p, right * h, up * h, _cell(cell + 4, 4, 2, true), fire)


## Torn paper, or mud: each scrap its own ragged shape, inked round, turning over as it comes down.
func _scraps() -> void:
	var solid := Vector2(0.125, 0.25)  # (the middle of a blob: the plain colour)
	for b: Dictionary in bits:
		var t: float = b["age"] / b["life"]
		var r := float(b["r"]) * minf(1.0, t * 12.0) * (1.0 - smoothstep(0.75, 1.0, t))
		var p: Vector3 = b["p"]
		var down := p.y <= FLOOR
		var turn: float = b["turn"]
		var x := (Vector3.RIGHT if down else right)
		var y := (Vector3.FORWARD if down else up)
		var x2 := x * cos(turn) + y * sin(turn)
		y = y * cos(turn) - x * sin(turn)
		var over := cos(float(b["flip"]))
		if not down:
			y *= signf(over) * maxf(0.22, absf(over))
		var face: Color = b.get("face", TearFx.PAPER) if over > 0.0 else b["col"]
		var form: Array = b["form"]
		for part in 2:
			var size := r + (0.016 if part == 0 else 0.0) * minf(1.0, r * 12.0)
			var lift := (right.cross(up) if not down else Vector3.UP) * 0.004 * part
			for k in form.size():
				var c0: Vector2 = form[k]
				var c1: Vector2 = form[(k + 1) % form.size()]
				pts.append_array([p + lift, p + lift + (x2 * c0.x + y * c0.y) * size, p + lift + (x2 * c1.x + y * c1.y) * size])
				uvs.append_array([solid, solid, solid])
				var shade := face.darkened(0.12 * (k % 3)) if part == 1 else TearFx.INK
				cols.append_array([face if part == 1 else TearFx.INK, shade, shade])


## Leaves, dust and flecks: each turning as it falls, lying flat once it's down.
func _loose() -> void:
	for b: Dictionary in bits:
		var t: float = b["age"] / b["life"]
		var r: float = b["r"]
		var col: Color = b["col"]
		var cell: int = b["cell"]
		col.a = 1.0 - smoothstep(0.65, 1.0, t)
		var x := right
		var y := up
		if kind == "dust":
			if cell >= 2:
				r *= sin(PI * t) * (0.75 + 0.25 * sin(float(b["flip"]) * 2.0))  # (stars open, twinkle and close)
				col.a = 1.0
			else:
				r *= 1.0 - 0.4 * t
		else:
			if (b["p"] as Vector3).y <= FLOOR:
				x = Vector3.RIGHT
				y = Vector3.FORWARD
			var c := cos(float(b["turn"]))
			var s := sin(float(b["turn"]))
			var x2 := x * c + y * s
			y = y * c - x * s
			x = x2
			if (b["p"] as Vector3).y > FLOOR:
				y *= 0.3 + 0.7 * absf(cos(float(b["flip"])))
			if kind == "wind":
				x *= 1.7
		_quad(b["p"], x * r, y * r, _cell(cell, 4, 1), col)
