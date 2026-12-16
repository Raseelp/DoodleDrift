extends "res://scripts/strip_fx.gd"
## The Hayate's own trail: what a racing car's slick tyres leave. Two wide smooth marks of rubber, each right under its
## own tyre, with the red line of a soft tyre along the outside; strips of rubber thrown off both tyres, which bounce,
## roll and lie there; and in a hard slide, sparks where the plate under the car strikes the road.

const SLICK := preload("res://art/ink/slick.png")
const RUBBER := Color(0.17, 0.165, 0.2)
const SHEEN := Color(0.45, 0.45, 0.5)
const RED := Color(0.84, 0.15, 0.165)
const SPARK := Color(1.0, 0.72, 0.2)
const SPARK_EDGE := Color(0.85, 0.36, 0.08)
const SPARK_CORE := Color(1.0, 0.97, 0.82)
const LIFE := 4.2
const GAP := 14.0  # px between one place along it and the next
const LONG := 256.0  # px of road before the picture repeats
const HALF := 6.6  # a mark's half width, its red line with it, px
const ROWS := [Vector2(0.0, 56.0 / 136.0), Vector2(68.0 / 136.0, 124.0 / 136.0)]  # the picture's two strips, top and bottom
const GOES := [0.35, 0.62]  # when each half of it starts to go, of its life
const GOING := 0.38
const MAX_BITS := 60
const MAX_SPARKS := 46
const FALL := 260.0
static var SHADE := PackedColorArray(range(12).map(func(_k: int) -> Color: return Color(0, 0, 0, 0.18)))

var bits: Array = []  # rubber: {p, v, z: height, vz, age, life, turn, spin, form: its shape, drawn once, tint: its colours}
var sparks: Array = []  # {p, v, z, vz, age, life}
var bit_acc := 0.0
var spark_acc := 0.0
var strike := 0.0  # how long the plate goes on striking, s
var counted := PackedInt32Array()
var loose := RID()  # what those are drawn on, over the marks


func _life() -> float:
	return LIFE


func _gap() -> float:
	return GAP


func _ends() -> PackedFloat32Array:
	var ends := PackedFloat32Array()
	for k in 8:  # (the two marks and their halves never stop in one line)
		ends.append(randf_range(0.0, 16.0) + 9.0 * (k % 2))
	return ends


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and loose.is_valid():
		RenderingServer.free_rid(loose)


## Called every frame while it drives: its two rear tyres (right, left), how fast and how sideways.
func emit(delta: float, vdir: float, speed: float, slip: float, top: float, tyres: Array) -> void:
	var drift := clampf((slip - 0.15) / 0.4, 0.0, 1.0) * clampf(speed / maxf(1.0, top * 0.45), 0.0, 1.0)
	if drift > 0.0:
		_throw(delta, Vector2.from_angle(vdir), speed, drift, (tyres[0] as Vector2).lerp(tyres[1], 0.5), tyres)
		_on(vdir, tyres, minf(1.0, drift * 4.0), 0.5)


## Rubber off the tyres, and now and then a burst of sparks from under the middle of the car.
func _throw(delta: float, along: Vector2, speed: float, drift: float, at: Vector2, tyres: Array) -> void:
	bit_acc = minf(bit_acc + 28.0 * drift * density * delta, 3.0)
	while bit_acc >= 1.0:
		bit_acc -= 1.0
		if bits.size() >= MAX_BITS:
			break
		var k := randi() % 2
		var out := along.orthogonal() * (1.0 if k == 0 else -1.0)
		var b := {"p": (tyres[k] as Vector2) + out * randf_range(-3.0, 3.0), "v": -along * speed * randf_range(0.05, 0.4) + out * randf_range(8.0, 75.0) + along.orthogonal() * randf_range(-18.0, 18.0),
			"z": 1.0, "vz": randf_range(25.0, 105.0), "age": 0.0, "life": randf_range(1.3, 2.4), "turn": randf() * TAU, "spin": randf_range(-16.0, 16.0)}
		_shape(b, lerpf(1.4, 4.2, pow(randf(), 1.7)), randf_range(-1.1, 1.1), RED if randf() < 0.1 else RUBBER)
		bits.append(b)
	if drift < 0.55:
		return
	strike -= delta
	if strike <= 0.0 and randf() < delta * 4.5:
		strike = randf_range(0.12, 0.34)
	if strike <= 0.0:
		return
	spark_acc = minf(spark_acc + 95.0 * density * delta, 4.0)
	while spark_acc >= 1.0:
		spark_acc -= 1.0
		if sparks.size() >= MAX_SPARKS:
			break
		sparks.append({"p": at + along.orthogonal() * randf_range(-4.0, 4.0), "v": (-along).rotated(randfn(0.0, 0.3)) * randf_range(110.0, 300.0), "z": 0.5, "vz": randf_range(5.0, 60.0), "age": 0.0, "life": randf_range(0.16, 0.42)})


func step(delta: float) -> void:
	super(delta)
	if bits.is_empty() and sparks.is_empty():
		return
	for list: Array in [bits, sparks]:
		for i in range(list.size() - 1, -1, -1):
			var b: Dictionary = list[i]
			b["age"] += delta
			if b["age"] >= b["life"]:
				list.remove_at(i)
				continue
			b["vz"] -= FALL * delta
			b["z"] += float(b["vz"]) * delta
			b["p"] += (b["v"] as Vector2) * delta
			if b["z"] <= 0.0:
				b["z"] = 0.0
				b["vz"] = -float(b["vz"]) * 0.42 if absf(float(b["vz"])) > 18.0 else 0.0
				b["v"] *= 0.6 if b["vz"] > 0.0 else exp(-delta * 5.0)  # (it bounces, then rolls to a stop)
				if b.has("spin"):
					b["spin"] *= 0.6 if b["vz"] > 0.0 else exp(-delta * 6.0)
			if b.has("spin"):
				b["turn"] += float(b["spin"]) * delta
	_loose()


func _lay(item: RID, row: Array) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in row.size():
		var s: Dictionary = row[i]
		var t: float = (now - float(s["born"])) / LIFE
		var r: Dictionary = s["run"]
		var ends: PackedFloat32Array = r["ends"]
		var d: float = s["d"]
		var to_end: float = float(r["long"]) - d
		var reach := minf(1.0, float(r["long"]) / 200.0)  # (a short flick has short ends)
		var left := smoothstep(0.03, 0.4, now - float(r["t"]))  # (its end wears off once it stops, and stays so)
		var whole := d > 60.0 and (left <= 0.0 or to_end > 60.0)  # (nowhere near either end)
		var u := float(s["at"]) / LONG
		var off: Vector2 = (s["n"] as Vector2) * HALF
		var pr: Vector2 = s["r"]
		var pl: Vector2 = s["l"]
		for part in 2:
			var a := float(s["w"]) * (1.0 - smoothstep(GOES[part], GOES[part] + GOING, t))
			var rows: Vector2 = ROWS[part]
			pts.append_array([pr - off, pr + off, pl + off, pl - off])  # (the red line on the outside of each)
			uvs.append_array([Vector2(u, rows.x), Vector2(u, rows.y), Vector2(u, rows.x), Vector2(u, rows.y)])
			for k in 2:
				var e := k * 2 + part
				var c := Color(1, 1, 1, a if whole else a * _end(d, ends[e], 24.0, reach) * lerpf(1.0, _end(to_end, ends[4 + e], 24.0, reach), left))
				cols.append(c)
				cols.append(c)
				var q := i * 8 + part * 4 + k * 2
				if i > 0 and c.a + cols[q - 8].a > 0.004:
					idx.append_array([q - 8, q - 7, q + 1, q - 8, q + 1, q])
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(item, idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), SLICK.get_rid())


func _loose() -> void:
	if not loose.is_valid():
		loose = _new_item(1 << 20)
	RenderingServer.canvas_item_clear(loose)
	if bits.is_empty() and sparks.is_empty():
		return  # (the last has gone)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var up: Vector2 = Vector2.UP.rotated(g.cam_rot)
	for b: Dictionary in bits:
		var size := 1.0 - smoothstep(0.75, 1.0, float(b["age"]) / float(b["life"]))  # (it shrinks away at the end)
		var lie := Transform2D(b["turn"], Vector2(size, size), 0.0, (b["p"] as Vector2) - up * 1.2)
		if float(b["z"]) > 1.5:
			pts.append_array(lie * (b["form"] as PackedVector2Array).slice(0, 12))
			cols.append_array(SHADE)
		lie.origin = (b["p"] as Vector2) + up * float(b["z"])
		pts.append_array(lie * (b["form"] as PackedVector2Array))
		cols.append_array(b["tint"])
	for b: Dictionary in sparks:  # a long thin streak, hottest at its front
		var t: float = b["age"] / b["life"]
		var v: Vector2 = b["v"]
		var x := v.normalized()
		var y := x.orthogonal()
		var p: Vector2 = (b["p"] as Vector2) + up * float(b["z"])
		var long := minf(v.length() * 0.075, 8.0 + float(b["age"]) * v.length()) * (1.0 - 0.6 * t)
		for part in 3:
			var w: float = [1.5, 0.95, 0.45][part] * (1.0 - 0.5 * t)
			var c: Color = [SPARK_EDGE, SPARK, SPARK_CORE][part]
			c.a = 1.0 - smoothstep(0.6, 1.0, t)
			var l := long * (1.0 - 0.14 * part)
			pts.append_array([p + x * (w + 0.6), p + y * w, p - y * w, p + y * w, p - x * l, p - y * w])
			cols.append_array([c, c, c, c, Color(c, 0.0 if part == 0 else c.a), c])
	RenderingServer.canvas_item_add_triangle_array(loose, _count(pts.size()), pts, cols)


## A bent strip of rubber lying along x: the strip, then the light along it.
func _shape(b: Dictionary, r: float, bow: float, col: Color) -> void:
	var form := PackedVector2Array()
	var tint := PackedColorArray()
	for part in 2:
		var w := r * (0.36 if part == 0 else 0.1)
		var o := Vector2(0.0, -0.12 * r * part)
		var ends := [o + Vector2(-r, 0.0), o + Vector2(0.0, r * bow), o + Vector2(r, 0.0)]
		var c := col if part == 0 else (SHEEN if col == RUBBER else col.lightened(0.4))
		for k in 2:
			var m: Vector2 = ends[k]
			var m2: Vector2 = ends[k + 1]
			var w0 := Vector2(0.0, w * (0.45 if k == 0 else 1.0))
			var w1 := Vector2(0.0, w * (1.0 if k == 0 else 0.45))
			form.append_array([m - w0, m + w0, m2 + w1, m - w0, m2 + w1, m2 - w1])
			tint.append_array([c, c, c, c, c, c])
	b["form"] = form
	b["tint"] = tint


## 0, 1, 2 .. n - 1
func _count(n: int) -> PackedInt32Array:
	while counted.size() < n:
		counted.append(counted.size())
	return counted.slice(0, n)
