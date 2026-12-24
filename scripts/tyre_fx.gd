extends "res://scripts/fx_thread.gd"
## Tyre particles. Whenever the rear tyres lay a skid, even a light one: pale tyre smoke and dark rubber bits, as in Absolute Drift.
## While it tears the paper, a soft graphite smudge and rolled eraser crumbs as well.
## Each kind is one MultiMesh, so each is one draw call however many particles are alive.
## This node sits under the car (smudge, rubber, crumbs); `over` sits above it (smoke).

const FxLight = preload("res://scripts/fx_light.gd")
const FpsMeter = preload("res://scripts/ui/fps_meter.gd")
const CAP := {"smoke": 135, "rubber": 240, "smudge": 135, "crumbs": 255}
const CRUMB_COLS := [Color("e9a4ad"), Color("e4949f"), Color("bdb8b3"), Color("c9c3bd"), Color("9a9694"), Color("d8b0b5")]
const DIRTY := Color("8f8a88")  # a crumb that picked up graphite
const RUBBER := Color("1d1d21")

var haze := 1.0  # how much tyre smoke (the Okami's is thin, so its rip is seen: tear_fx.gd)
var over := Node2D.new()
## Per kind, a fixed ring of slots, one packed array a field (life 0: an empty slot), so a particle keeps its place in
## the buffer. (Each particle was a dictionary, looked up some 20 times a frame: 3 ms a frame on the phone in a drift.)
## a, b: smoke and smudge the start and end size, rubber its radius, crumbs their length and width.
const FIELDS := ["px", "py", "vx", "vy", "born", "life", "a", "b", "rot", "vr", "peak", "wake", "cr", "cg", "cb"]
var soa := {}
var head := {}  # the slot the next particle takes (the oldest one is replaced when all are taken)
var alive := {}
var tail := {}  # the oldest slot that may still be in use: only tail..head is walked each step (the rest is empty)
var mm := {}
var bufs := {}  # per kind: 12 floats an instance (2D transform, then colour), sent in one call
var wrote_ := {}  # which kinds have changed,
var some_ := {}  # and which had any when they were last worked out
var acc := {"smoke": 0.0, "rubber": 0.0, "smudge": 0.0, "crumbs": 0.0}
var cars := []  # in a race: all of them (wash.gd),
var mine := 0  # and which is its own
var rng := RandomNumberGenerator.new()
var now := 0.0  # this effect's own clock (a particle keeps its birth time, and a resting one its wake time)
var density := 1.0  # the graphics setting: 0.5 on Low (half the particles, each updated by script every frame)
static var sprites := {}  # made once per app run (about 34 ms on PC), not again on every "Drive again"


func _init() -> void:
	rng.randomize()
	for kind in CAP:
		var d := {}
		for fld in FIELDS:
			var arr := PackedFloat32Array()
			arr.resize(CAP[kind])
			d[fld] = arr
		soa[kind] = d
		head[kind] = 0
		alive[kind] = 0
		tail[kind] = 0
	if sprites.is_empty():
		sprites = {"smudge": _smudge_tex(), "rubber": _round_tex(0.7), "crumbs": _crumb_tex(), "smoke": _puff_tex()}
	_layer("smudge", self, sprites["smudge"])  # graphite lies on the page, under the bits
	_layer("rubber", self, sprites["rubber"])
	_layer("crumbs", self, sprites["crumbs"])
	_layer("smoke", over, sprites["smoke"])  # smoke rises over the car


func _layer(kind: String, parent: Node2D, tex: Texture2D) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_2D
	m.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	m.mesh = q
	m.instance_count = CAP[kind]
	# Particles are written straight into the buffer, which does not move the bounds Godot culls with: left alone they
	# stayed round the start line and the layer stopped drawing once the car drove away. Bounds that cover the sheet.
	m.custom_aabb = AABB(Vector3(-1e7, -1e7, -1.0), Vector3(2e7, 2e7, 2.0))
	m.visible_instance_count = 0
	var b := PackedFloat32Array()
	b.resize(CAP[kind] * 12)  # all zero: every slot starts see-through
	bufs[kind] = b
	m.buffer = b
	var n := MultiMeshInstance2D.new()
	n.multimesh = m
	n.texture = tex
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # sprites drawn far smaller than made don't shimmer
	parent.add_child(n)
	mm[kind] = m


## Called every frame while playing: `wheels` are the two rear tyres (each particle picks one at random:
## most frames make only one, so counting through them always picked the same tyre).
func emit(delta: float, wheels: Array, vdir: float, speed: float, slip: float, top_speed: float, marking: bool, ripping: bool) -> void:
	join()
	if not marking or speed <= 40.0:
		return
	var light := 0.3  # a light slide still makes this share of a full one
	var sp := speed / top_speed
	var back := vdir + PI
	var carry := Vector2.from_angle(vdir) * speed * 0.15
	for _n in _rate("smoke", 39.0 * haze * maxf(light, smoothstep(0.2, 0.9, slip)) * sp, delta):
		var a := back + rng.randf_range(-0.6, 0.6)
		_push("smoke", {"p": wheels[rng.randi() % 2], "v": Vector2.from_angle(a) * rng.randf_range(20, 60) + carry, "t": 0.0, "life": rng.randf_range(2.6, 4.0),
			"s0": rng.randf_range(14, 22), "s1": rng.randf_range(70, 110), "rot": rng.randf() * TAU, "vr": rng.randf_range(-0.4, 0.4), "peak": 0.7})  # 0.7: a denser smoke than the lab's 0.5
	for _n in _rate("rubber", 60.0 * maxf(light, slip) * sp, delta):
		var a := back + rng.randf_range(-1.0, 1.0)
		_push("rubber", {"p": wheels[rng.randi() % 2], "v": Vector2.from_angle(a) * rng.randf_range(80, 220), "t": 0.0, "life": rng.randf_range(5, 8), "r": rng.randf_range(1, 2.4)})
	if ripping:  # tearing adds the graphite and eraser on top
		for _n in _rate("smudge", 27.0 * smoothstep(0.2, 0.9, slip) * (0.5 + sp * 0.5), delta):
			var a := back + rng.randf_range(-0.5, 0.5)
			_push("smudge", {"p": wheels[rng.randi() % 2], "v": Vector2.from_angle(a) * rng.randf_range(10, 35), "t": 0.0, "life": rng.randf_range(3.8, 5.5),
				"s0": rng.randf_range(18, 26), "s1": rng.randf_range(60, 95), "rot": rng.randf() * TAU, "vr": rng.randf_range(-0.25, 0.25),
				"peak": rng.randf_range(0.16, 0.24) * smoothstep(0.2, 1.0, slip) + 0.05})
		for _n in _rate("crumbs", 45.0 * slip * sp, delta):
			var a := back + rng.randf_range(-1.1, 1.1)
			var col: Color = DIRTY if rng.randf() < 0.35 else CRUMB_COLS[rng.randi() % CRUMB_COLS.size()]
			_push("crumbs", {"p": wheels[rng.randi() % 2], "v": Vector2.from_angle(a) * rng.randf_range(70, 200), "t": 0.0, "life": rng.randf_range(8, 12),
				"l": rng.randf_range(3.5, 8), "w": rng.randf_range(2, 3.4), "rot": rng.randf() * TAU, "vr": rng.randf_range(-14, 14), "col": col})


## Two cars touching: rubber and grit thrown out from where they met, and a puff of smoke.
func burst(at: Vector2, dir: Vector2, power: float) -> void:
	join()
	for _n in int(5 * power) + 2:
		var a := dir.angle() + rng.randf_range(-1.6, 1.6)
		_push("smoke", {"p": at + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)), "v": Vector2.from_angle(a) * rng.randf_range(15, 45),
			"t": 0.0, "life": rng.randf_range(1.4, 2.4), "s0": rng.randf_range(12, 18), "s1": rng.randf_range(50, 80), "rot": rng.randf() * TAU,
			"vr": rng.randf_range(-0.6, 0.6), "peak": 0.6})
	for _n in int(16 * power) + 4:
		var a := rng.randf() * TAU
		_push("rubber", {"p": at, "v": Vector2.from_angle(a) * rng.randf_range(60, 240) * power, "t": 0.0, "life": rng.randf_range(4, 7), "r": rng.randf_range(0.8, 2.0)})


func _rate(kind: String, per_sec: float, delta: float) -> int:
	acc[kind] += per_sec * density * FxLight.rate() * delta
	var n := int(acc[kind])
	acc[kind] -= n
	return n


func _push(kind: String, p: Dictionary) -> void:
	var d: Dictionary = soa[kind]
	var i: int = head[kind]
	if (d["life"] as PackedFloat32Array)[i] <= 0.0:
		alive[kind] += 1
	else:  # (all taken: the oldest is replaced, and the next one is now the oldest)
		tail[kind] = (i + 1) % int(CAP[kind])
	var at: Vector2 = p["p"]
	var v: Vector2 = p["v"]
	var col: Color = p.get("col", Color.WHITE)
	var vals := {"px": at.x, "py": at.y, "vx": v.x, "vy": v.y, "born": now, "life": p["life"], "rot": p.get("rot", 0.0), "vr": p.get("vr", 0.0),
		"peak": p.get("peak", 0.0), "wake": -1.0, "cr": col.r, "cg": col.g, "cb": col.b}
	match kind:
		"smoke", "smudge":
			vals["a"] = p["s0"]
			vals["b"] = p["s1"]
		"rubber":
			vals["a"] = p["r"]
			vals["b"] = 0.0
		_:
			vals["a"] = p["l"]
			vals["b"] = p["w"]
	for fld in FIELDS:
		var arr: PackedFloat32Array = d[fld]
		d[fld] = PackedFloat32Array()  # (let go of the dictionary's hold first, so the write isn't a copy)
		arr[i] = float(vals[fld])
		d[fld] = arr
	head[kind] = (i + 1) % int(CAP[kind])


## Called every frame in every state, so what is in the air settles and fades after a crash too.
## Only what changes on screen is written again: a bit that has stopped, and is not fading in or out, is skipped.
func step(delta: float) -> void:
	join()
	now += delta
	var in_use := 0
	for kind in CAP:
		in_use += int(alive[kind])
	_look(cars, mine)
	_go(_work.bind(delta), in_use > 20)
	queue_redraw()  # (nothing is drawn by this node itself: it is when the work is taken)


func _draw() -> void:
	_arrive()


## What has changed goes to the graphics chip.
func _done() -> void:
	for kind in CAP:
		var m: MultiMesh = mm[kind]
		if wrote_.get(kind, false):
			m.buffer = bufs[kind]
			wrote_[kind] = false
		var n: int = CAP[kind] if some_.get(kind, false) else 0
		if m.visible_instance_count != n:
			m.visible_instance_count = n


func _work(delta: float) -> void:
	for kind in CAP:
		some_[kind] = alive[kind] != 0
		if alive[kind] == 0:
			continue
		var floats: bool = kind == "smoke" or kind == "smudge"
		var spins: bool = kind != "rubber"
		var f := exp(-(1.6 if floats else 4.2) * delta)  # smoke floats, bits skid to a stop
		var t_out := 1.5 if kind == "rubber" else 2.0
		var d: Dictionary = soa[kind]
		# every field out of its dictionary for the frame (held only here, so writes don't copy), back at the end
		var px: PackedFloat32Array = d["px"]
		var py: PackedFloat32Array = d["py"]
		var vx: PackedFloat32Array = d["vx"]
		var vy: PackedFloat32Array = d["vy"]
		var born: PackedFloat32Array = d["born"]
		var life: PackedFloat32Array = d["life"]
		var pa: PackedFloat32Array = d["a"]
		var pb: PackedFloat32Array = d["b"]
		var rot: PackedFloat32Array = d["rot"]
		var vr: PackedFloat32Array = d["vr"]
		var peak: PackedFloat32Array = d["peak"]
		var wake: PackedFloat32Array = d["wake"]
		var cr: PackedFloat32Array = d["cr"]
		var cg: PackedFloat32Array = d["cg"]
		var cb: PackedFloat32Array = d["cb"]
		for fld in ["px", "py", "vx", "vy", "life", "rot", "wake", "peak"]:
			d[fld] = PackedFloat32Array()
		var b: PackedFloat32Array = bufs[kind]
		bufs[kind] = PackedFloat32Array()
		var wrote := false
		var n: int = CAP[kind]
		# only the slots from the oldest in use to the newest (empty slots before it are passed over for good)
		var t0: int = tail[kind]
		var span := n if t0 == int(head[kind]) else posmod(int(head[kind]) - t0, n)
		while span > 0 and life[t0] <= 0.0:
			t0 = (t0 + 1) % n
			span -= 1
		tail[kind] = t0
		var t_in := 0.25 if floats else 0.05
		var near := near_ if kind == "smoke" else []  # (the cars that come through it)
		var own: Wash.Car = own_ if kind == "smoke" else null
		var box := Rect2()
		var gone_by := 0.0  # (inside the loop: when its fade out begins)
		for j in span:
			var i := (t0 + j) % n
			var lf := life[i]
			if lf <= 0.0 or now < wake[i]:
				continue  # (an empty slot; or at rest, not yet fading: nothing to do, not even its age)
			var t := now - born[i]
			var o := i * 12
			if t >= lf:
				life[i] = 0.0
				alive[kind] -= 1
				b[o + 11] = 0.0  # gone: see-through,
				b[o] = 0.0  # and no size, so the graphics chip draws no pixels for it (a see-through square was still
				b[o + 1] = 0.0  # filled: up to 180 px a puff, every slot, every car)
				b[o + 4] = 0.0
				b[o + 5] = 0.0
				wrote = true
				continue
			var ux := vx[i]
			var uy := vy[i]
			if floats:
				ux *= f
				uy *= f
				vx[i] = ux
				vy[i] = uy
				px[i] += ux * delta
				py[i] += uy * delta
				rot[i] += vr[i] * delta * minf(1.0, sqrt(ux * ux + uy * uy) / 40.0 + 1.0)
				for c: Wash.Car in near:
					var qx := px[i] - c.cx
					var qy := py[i] - c.cy
					if qx * qx + qy * qy > c.reach2:
						continue  # (clearly too far to be touched)
					var way := c.part(Vector2(px[i], py[i]), 16.0)
					if way != Vector2.ZERO:
						var k := c.firm(delta)
						px[i] += way.x * k
						py[i] += way.y * k
						vx[i] += (way.x * 3.0 + c.t.x * c.v * 0.15) * k
						vy[i] += (way.y * 3.0 + c.t.y * c.v * 0.15) * k
						peak[i] *= 1.0 - 0.3 * k
			elif ux * ux + uy * uy > 0.25:
				ux *= f
				uy *= f
				vx[i] = ux
				vy[i] = uy
				px[i] += ux * delta
				py[i] += uy * delta
				if spins:
					rot[i] += vr[i] * delta * minf(1.0, sqrt(ux * ux + uy * uy) / 40.0)
			elif t > 0.05 and t < lf - t_out:
				wake[i] = born[i] + lf - t_out  # settled: skipped until its fade begins
				continue
			if own != null:
				box = Rect2(px[i], py[i], 1.0, 1.0) if box == Rect2() else box.expand(Vector2(px[i], py[i]))
			gone_by = lf * 0.4 if floats else lf - t_out
			var a := 1.0
			if t < t_in:
				a = smoothstep(0.0, t_in, t)
			if t > gone_by:
				a *= 1.0 - smoothstep(gone_by, lf, t)
			b[o + 3] = px[i]
			b[o + 7] = py[i]
			wrote = true
			if not spins:  # rubber: round, all one colour
				var wide := pa[i] * 2.0
				b[o] = wide
				b[o + 1] = 0.0
				b[o + 4] = 0.0
				b[o + 5] = wide
				b[o + 8] = RUBBER.r
				b[o + 9] = RUBBER.g
				b[o + 10] = RUBBER.b
				b[o + 11] = 0.8 * a * FxLight.alpha()
				continue
			var sx := pa[i]
			var sy := pb[i]
			if floats:
				var u := 1.0 - t / lf
				sx = lerpf(sx, sy, 1.0 - u * u)
				sy = sx
				a *= peak[i]
				if own != null:  # (thin over its own car)
					a *= lerpf(0.35, 1.0, smoothstep(0.0, 30.0, own.gap(Vector2(px[i], py[i]))))
			var cs := cos(rot[i])
			var sn := sin(rot[i])
			b[o] = cs * sx
			b[o + 1] = -sn * sy
			b[o + 4] = sn * sx
			b[o + 5] = cs * sy
			b[o + 8] = cr[i]
			b[o + 9] = cg[i]
			b[o + 10] = cb[i]
			b[o + 11] = a * FxLight.alpha()
		d["px"] = px
		d["py"] = py
		d["vx"] = vx
		d["vy"] = vy
		d["life"] = life
		d["rot"] = rot
		d["wake"] = wake
		d["peak"] = peak
		bufs[kind] = b
		if kind == "smoke":
			box_ = box
		if wrote:  # (only sent to the GPU when something changed)
			wrote_[kind] = true


# ---- the sprites, drawn once in code

static func _puff_tex() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color8(205, 210, 218, 230), Color8(214, 218, 224, 115), Color8(220, 224, 230, 0)])
	return _radial(g, 128)


static func _round_tex(solid: float) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, solid, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	return _radial(g, 16)


static func _radial(g: Gradient, size: int) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)  # made on the CPU so mipmaps can be built
	var h := size * 0.5
	for y in size:
		for x in size:
			img.set_pixel(x, y, g.sample(minf(1.0, Vector2(x + 0.5 - h, y + 0.5 - h).length() / h)))
	return _mipped(img)


static func _mipped(img: Image) -> Texture2D:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A rolled crumb, white so each takes its own colour: a soft-edged capsule, a little darker below
## and with a lighter line along one side where it catches the light.
static func _crumb_tex() -> Texture2D:
	var w := 32
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := h * 0.5 - 0.5
	for y in h:
		for x in w:
			var cx := clampf(x + 0.5, r + 0.5, w - r - 0.5)
			var d := Vector2(x + 0.5 - cx, y + 0.5 - h * 0.5).length()
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			var yy := (y + 0.5) / h
			var v := 0.72 + 0.2 * (1.0 - yy)
			if yy > 0.18 and yy < 0.36 and x > 4 and x < w - 5:
				v = 1.0
			img.set_pixel(x, y, Color(v, v, v, a))
	return _mipped(img)


## Pencil shading rubbed with a finger: two layers of hatching, blurred, under a soft round mask.
static func _smudge_tex() -> Texture2D:
	var S := 128
	var acc := PackedFloat32Array()
	acc.resize(S * S)
	var r := RandomNumberGenerator.new()
	r.seed = 1234
	var base := r.randf() * PI
	for k in 90:
		var ang := base + (0.5 if k % 2 else 0.0) + (r.randf() - 0.5) * 0.35
		var c := Vector2(64 + (r.randf() - 0.5) * 70, 64 + (r.randf() - 0.5) * 70)
		var l := 18.0 + r.randf() * 40.0
		var alpha := 0.18 + r.randf() * 0.22
		var rad := (1.0 + r.randf() * 2.2) * 0.5
		var d := Vector2.from_angle(ang) * l * 0.5
		var bend := c + Vector2(r.randf() - 0.5, r.randf() - 0.5) * 6.0
		var steps := int(l)
		var stroke := {}  # cell -> coverage: a stroke does not darken itself where its stamps overlap
		for i in steps + 1:
			var t := float(i) / steps
			var p := (c - d).lerp(bend, t).lerp(bend.lerp(c + d, t), t)
			for oy in range(-2, 3):
				for ox in range(-2, 3):
					var x := int(p.x) + ox
					var y := int(p.y) + oy
					if x < 0 or y < 0 or x >= S or y >= S:
						continue
					var cover := clampf(rad + 0.5 - Vector2(x + 0.5, y + 0.5).distance_to(p), 0.0, 1.0)
					if cover > 0.0:
						var j := y * S + x
						stroke[j] = maxf(stroke.get(j, 0.0), alpha * cover)
		for j in stroke:  # strokes build up over each other like layers of pencil
			acc[j] = acc[j] + stroke[j] * (1.0 - acc[j])
	acc = _blur(_blur(acc, S), S)
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var dist := Vector2(x + 0.5 - 64, y + 0.5 - 64).length()
			var m := 1.0
			if dist > 6.0:
				var u := (dist - 6.0) / 56.0
				m = lerpf(1.0, 0.55, u / 0.55) if u < 0.55 else lerpf(0.55, 0.0, minf(1.0, (u - 0.55) / 0.45))
			# 1.85: about as dark as the Particle Lab's smudge (mean alpha ~0.12)
			img.set_pixel(x, y, Color8(52, 54, 62, int(clampf(acc[y * S + x] * m * 1.85, 0.0, 1.0) * 255)))
	return _mipped(img)


static func _blur(src: PackedFloat32Array, S: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(S * S)
	var out := PackedFloat32Array()
	out.resize(S * S)
	for y in S:
		for x in S:
			var s := 0.0
			for o in range(-2, 3):
				s += src[y * S + clampi(x + o, 0, S - 1)]
			tmp[y * S + x] = s / 5.0
	for y in S:
		for x in S:
			var s := 0.0
			for o in range(-2, 3):
				s += tmp[clampi(y + o, 0, S - 1) * S + x]
			out[y * S + x] = s / 5.0
	return out
