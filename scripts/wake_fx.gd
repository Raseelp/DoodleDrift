extends "res://scripts/fx_thread.gd"
## The Nishiki's own trail: a wake, as if it swam down the road. One ribbon of water laid along the slide, opening as it
## ages, its flow drawn in long lines, a bank of foam along either edge; then it thins into strands, tears and is gone.
## All of it is one draw, from the smoke's picture (art/ink/smoke.png: its round blobs are the foam, the solid middle of
## one the water's flat colour).

const SmokeFx = preload("res://scripts/smoke_fx.gd")
const EDGE := Color(0.2, 0.3, 0.42)
const WATER := Color(0.6, 0.76, 0.84)
const DEEP := Color(0.25, 0.43, 0.58)
const PALE := Color(0.88, 0.94, 0.955)
const FOAM_SHADE := Color(0.69, 0.8, 0.865)
const FOAM := Color(0.995, 0.995, 0.985)
const LIFE := 1.7
const GAP := 13.0  # px between one place along it and the next
const MAX_PLACES := 70
const FAR := 620.0
const LANES := 3
const FLOW := [-0.7, -0.3, 0.12, 0.6]  # where its lines run, across it
const SOLID := Vector2(0.125, 0.25)  # (the middle of a blob)
static var QUAD := PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])

var g: Node
var tex: Texture2D = preload("res://art/ink/smoke.png")
var places: Array = []  # {p, n: across it, born, w: how strong, ends: when each strand tears, foam: [along, out, size, which]}
var head := Vector2.ZERO  # its newest end, at the car
var head_w := 0.0
var head_t := -1.0
var idx := PackedInt32Array()
var now := 0.0
var count := 0
var from_ := Vector2.ZERO  # where the player's car is
var density := 1.0
var rng := RandomNumberGenerator.new()


## Called every frame while it drives: its two ends at the car, how fast and how sideways.
func emit(_delta: float, vdir: float, speed: float, slip: float, top: float, ends: Array) -> void:
	join()
	var go := clampf(speed / maxf(1.0, top * 0.45), 0.0, 1.0)
	var drift := clampf((slip - 0.15) / 0.4, 0.0, 1.0) * go
	if drift <= 0.0:
		return
	var at: Vector2 = (ends[0] as Vector2).lerp(ends[1], 0.5)
	var fresh := now - head_t > 0.12 or places.is_empty()  # (a new one: not joined to the last)
	head = at
	head_t = now
	if not fresh and at.distance_to(places[-1]["p"]) < GAP / maxf(density, 0.7):
		return
	var n := Vector2.from_angle(vdir).orthogonal()
	if not fresh:
		n = (at - (places[-1]["p"] as Vector2)).normalized().orthogonal()
	head_w = 0.15 if fresh else move_toward(head_w, lerpf(0.6, 1.0, drift), 0.14)
	count += 1
	var tears: Array = []
	for i in LANES:
		tears.append(0.8 + 0.13 * sin(count * 0.47 + i * 2.1) + 0.07 * sin(count * 1.17 + i * 4.3))
	var foam: Array = []
	for side: float in [-1.0, 1.0]:
		for k in 3:
			foam.append([k * 0.34 + rng.randf_range(-0.15, 0.15), side * rng.randf_range(0.94, 1.1), rng.randf_range(2.8, 5.8), rng.randi() % 4])
	if places.size() >= MAX_PLACES:
		places.pop_front()
	places.append({"p": at, "n": n, "born": now, "w": head_w, "cut": fresh, "ends": tears, "foam": foam, "k": count})


func step(delta: float) -> void:
	join()
	now += delta
	if places.is_empty():
		return
	while not places.is_empty() and now - float(places[0]["born"]) >= LIFE:
		places.pop_front()
	rot_ = g.cam_rot
	from_ = g.pos
	_go(_make, places.size() > 6)
	queue_redraw()


func _draw() -> void:
	_put(tex)


func _half(age: float, w: float) -> float:
	return (4.5 + 22.0 * pow(minf(1.0, age / 1.1), 0.7)) * w


func _make() -> void:
	made_ = []
	var n := places.size()
	if n < 2:
		return
	var row: Array = places
	if now - head_t < 0.05 and (places[-1]["p"] as Vector2).distance_to(head) > 1.0:
		row = places.duplicate()
		var end: Dictionary = (places[-1] as Dictionary).duplicate()
		end.merge({"p": head, "born": now, "cut": false, "foam": []}, true)
		row.append(end)
		n += 1
	var edge := PackedVector2Array()
	var body := PackedVector2Array()
	var deep := PackedVector2Array()
	var pale := PackedVector2Array()
	var pen := PackedVector2Array()
	var shade := PackedVector2Array()
	var white := PackedVector2Array()
	var uv := PackedVector2Array()
	var lit := Vector2(-1.0, -1.0).rotated(rot_)
	var was_l := PackedVector2Array()
	var was_e := PackedVector2Array()
	var was_f := PackedVector2Array()
	for i in n:
		var s: Dictionary = row[i]
		if (s["p"] as Vector2).distance_squared_to(from_) > FAR * FAR:  # (well off the screen)
			was_l.clear()
			continue
		var age: float = now - float(s["born"])
		var t := age / LIFE
		var hw := _half(age, s["w"])
		var p: Vector2 = s["p"]
		var across: Vector2 = s["n"]
		var num: int = s["k"]
		var lane := PackedVector2Array()
		var rim := PackedVector2Array()
		var keep: Array = []
		var whole := t < 0.22  # (no strand has begun to thin: one sheet of water, edge to edge)
		for j in LANES:
			if whole:
				keep.append(1.0)
				lane.append(p + across * (((j) / float(LANES) * 2.0 - 1.0) * hw))
				lane.append(p + across * (((j + 1) / float(LANES) * 2.0 - 1.0) * hw))
				continue
			var k := 1.0 - smoothstep(float(s["ends"][j]) - 0.3, float(s["ends"][j]), t)
			keep.append(k)
			var mid := ((j + 0.5) / LANES * 2.0 - 1.0) * hw
			var half := hw / LANES * 1.06 * k
			var line := 1.1 * minf(1.0, half)
			lane.append(p + across * (mid - half))
			lane.append(p + across * (mid + half))
			rim.append(p + across * (mid - half - line))
			rim.append(p + across * (mid + half + line))
		var flow := PackedVector2Array()
		for j in FLOW.size():
			var c: float = FLOW[j] + 0.07 * sin(num * 0.3 + j * 1.9)
			var k: float = keep[clampi(int((c * 0.5 + 0.5) * LANES), 0, LANES - 1)]
			var half := (0.35 + 0.75 * absf(sin(num * 0.25 + j * 1.7))) * smoothstep(0.35, 0.8, k) * minf(1.0, hw / 14.0)
			flow.append(p + across * (c * hw - half))
			flow.append(p + across * (c * hw + half))
		if not was_l.is_empty() and not s["cut"]:
			for j in LANES:
				var o := j * 2
				if not was_e.is_empty() and not rim.is_empty():
					edge.append(was_e[o])
					edge.append(was_e[o + 1])
					edge.append(rim[o + 1])
					edge.append(rim[o])
				if whole and j > 0:
					continue
				var far := LANES * 2 - 1 if whole else o + 1
				body.append(was_l[o])
				body.append(was_l[far])
				body.append(lane[far])
				body.append(lane[o])
			for j in FLOW.size():
				var o := j * 2
				var to := pale if j % 2 == 1 else deep
				to.append(was_f[o])
				to.append(was_f[o + 1])
				to.append(flow[o + 1])
				to.append(flow[o])
		was_l = lane
		was_e = rim
		was_f = flow
		var ahead: Vector2 = row[i + 1]["p"] - p if i < n - 1 and not row[i + 1]["cut"] else Vector2.ZERO
		var big := (0.4 + 0.6 * minf(1.0, age / 0.35)) * (1.0 - smoothstep(0.45, 1.0, t)) * float(s["w"])
		for f: Array in s["foam"]:
			var r := float(f[2]) * big
			if r < 0.3:
				continue
			var at := p + ahead * float(f[0]) + across * float(f[1]) * hw
			var h := (r + 1.1 * minf(1.0, r * 0.5)) / SmokeFx.FULL
			var h2 := r / SmokeFx.FULL
			pen.append_array(Transform2D(Vector2(h, 0.0), Vector2(0.0, h), at) * QUAD)  # (a whole blob at a time: corner by corner was most of what the wake cost)
			shade.append_array(Transform2D(Vector2(h2, 0.0), Vector2(0.0, h2), at) * QUAD)
			white.append_array(Transform2D(Vector2(h2 * 0.8, 0.0), Vector2(0.0, h2 * 0.8), at + lit * r * 0.14) * QUAD)
			uv.append_array(SmokeFx.CELLS[f[3]])
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for part: Array in [[edge, EDGE], [body, WATER], [deep, DEEP], [pale, PALE], [pen, EDGE], [shade, FOAM_SHADE], [white, FOAM]]:
		var q: PackedVector2Array = part[0]
		pts.append_array(q)
		var one := PackedColorArray()
		one.resize(q.size())
		one.fill(part[1])
		cols.append_array(one)
	uvs.resize(edge.size() + body.size() + deep.size() + pale.size())
	uvs.fill(SOLID)
	for k in 3:
		uvs.append_array(uv)
	if pts.is_empty():
		return
	while idx.size() < pts.size() / 4 * 6:
		var q := idx.size() / 6 * 4
		idx.append_array(PackedInt32Array([q, q + 1, q + 2, q, q + 2, q + 3]))
	made_ = [idx.slice(0, pts.size() / 4 * 6), pts, cols, uvs]

