extends "res://scripts/fx_thread.gd"
const FxLight = preload("res://scripts/fx_light.gd")
## The Kumo's own trail: one bank of drawn smoke. Round blobs are left along the slide, laid over each other in
## passes (the dusk behind, the pen line, the shade, the light), so they join into one shape with one line round
## it. They swell, then shrink away, and the bank breaks up by itself. All from one picture (art/ink/smoke.png,
## made by tools/smoke_texture.py), so the whole bank is one draw.

const INK := Color(0.15, 0.15, 0.19)
const LIGHT := Color(0.99, 0.965, 0.91)
const SHADE := Color(0.75, 0.765, 0.865)
const DUSK := Color(0.91, 0.5, 0.39)
# the Hagane's: the same drawing in charcoal, off a forge, the fire still showing along its low side and in its folds
const COAL := Color(0.33, 0.315, 0.37)
const COAL_LIGHT := Color(0.585, 0.565, 0.61)
const HOT := [Color(1.0, 0.8, 0.36), Color(0.96, 0.42, 0.15), Color(0.62, 0.13, 0.11), Color(0.2, 0.18, 0.22)]  # (the fire, cooling)
const FULL := 55.0 / 64.0  # how much of its cell a blob fills
const MAX_BLOBS := 80
const PEN := 1.3  # the line's width

static var CELLS := _cells()  # each piece's corners in the picture: four blobs, then four arcs

var g: Node  # the drive (how the camera is turned: the light comes from the top left of the screen)
var tex: Texture2D = preload("res://art/ink/smoke.png")
var blobs: Array = []  # {p, v, born, life, r, kind, arc}
var idx := PackedInt32Array()  # (two triangles a quad: kept, and only ever made longer)
var now := 0.0
var gone := 0.0  # how far it has slid since the last blob
var count := 0
var forge := false  # the black one
var tall_ := 1.0
var density := 1.0  # the graphics setting: half on Low
var cars := []  # in a race: all of them (wash.gd),
var mine := 0  # and which is its own
var rng := RandomNumberGenerator.new()


static func _cells() -> Array:
	var out: Array = []
	for k in 8:
		var a := Vector2(k % 4, k / 4) * Vector2(0.25, 0.5)
		out.append(PackedVector2Array([a, a + Vector2(0.25, 0), a + Vector2(0.25, 0.5), a + Vector2(0, 0.5)]))
	return out


## Called every frame while it drives: the rears' contact points, how fast and how sideways.
func emit(delta: float, vdir: float, speed: float, slip: float, top: float, rears: Array) -> void:
	join()
	var go := clampf(speed / maxf(1.0, top * 0.45), 0.0, 1.0)
	var drift := clampf((slip - 0.15) / 0.4, 0.0, 1.0) * go
	if drift <= 0.0:
		return
	gone += speed * delta
	var gap := (8.0 if forge else 6.5) / maxf(density * FxLight.rate(), 0.35)
	var back := Vector2.from_angle(vdir + PI)
	while gone >= gap:
		gone -= gap
		if blobs.size() >= MAX_BLOBS:
			gone = 0.0
			break
		count += 1
		var side := rng.randf_range(-1.0, 1.0)
		blobs.append({"p": (rears[0] as Vector2).lerp(rears[1], 0.5 + side * 0.75) + back * gone, "v": back * rng.randf_range(10.0, 40.0) + back.orthogonal() * rng.randf_range(-22.0, 22.0),
			"born": now, "life": rng.randf_range(1.3, 2.0), "r": rng.randf_range(8.0, 16.0) * (1.0 - 0.25 * absf(side)) * lerpf(0.6, 1.0, drift), "kind": rng.randi() % 4, "arc": count % 3 == 0})


func step(delta: float) -> void:
	join()
	now += delta
	if blobs.is_empty():
		catch_up()  # (they all went at once, and that wasn't ready to be drawn)
		return
	_look(cars, mine)
	if own_ != null and mine == 0:
		own_.set_to(g.pos, g.heading, g.vdir, g.speed)  # (your own car: where it is by now)
	rot_ = g.cam_rot
	tall_ = g.car_tall
	_go(_work.bind(delta), blobs.size() > 8)
	queue_redraw()  # (once more after the last one goes, so it's wiped)


func _draw() -> void:
	_put(tex)


func _work(delta: float) -> void:
	var stop := exp(-delta * 2.0)
	var near := near_
	var i := blobs.size() - 1
	while i >= 0:
		var b: Dictionary = blobs[i]
		if now - float(b["born"]) >= float(b["life"]):
			blobs.remove_at(i)  # (in order: the newest stay on top)
		else:
			b["p"] += b["v"] * delta
			b["v"] *= stop
			for c: Wash.Car in near:
				var bp: Vector2 = b["p"]
				if (bp.x - c.cx) * (bp.x - c.cx) + (bp.y - c.cy) * (bp.y - c.cy) > c.reach2:
					continue  # (clearly too far to be touched)
				var way := c.part(bp, float(b["r"]) * 0.8)
				if way != Vector2.ZERO:  # (a car comes through it)
					var k := c.firm(delta)
					b["p"] += way * k
					b["v"] += (way * 3.0 + c.t * c.v * 0.15) * k
					b["r"] *= 1.0 - 0.16 * k
		i -= 1
	_make()


func _ready() -> void:
	self_modulate.a = FxLight.alpha()  # (lighter smoke: fx_light.gd)


## The bank, as one list of quads: the dusk, pen, shade and light of every blob, then the arcs. Worked out on the
## screen's own axes (the light stays at the top left) and turned back as one.
func _make() -> void:
	made_ = []
	var n := blobs.size()
	if n == 0:
		box_ = Rect2()
		return
	box_ = Rect2(blobs[-1]["p"], Vector2.ONE)
	for k in range(0, n, 5):
		box_ = box_.expand(blobs[k]["p"])
	var own := own_  # (drawn over the cars then: none of it over its own)
	var flat := Transform2D(-rot_, Vector2.ZERO)
	var back := Transform2D(rot_, Vector2.ZERO) * Transform2D(Vector2(1.0, 0.0), Vector2(0.0, tall_), Vector2.ZERO)
	var pen := PackedVector2Array()
	pen.resize(n * 4)
	var body := pen.duplicate()
	var light := pen.duplicate()
	var arcs := PackedVector2Array()
	var uv := PackedVector2Array()
	var arc_uv := PackedVector2Array()
	var arc_cols := PackedColorArray()
	var embers := PackedColorArray()
	for k in n:
		var b: Dictionary = blobs[k]
		var t := (now - float(b["born"])) / float(b["life"])
		var at: Vector2 = flat * (b["p"] as Vector2)
		at.y /= tall_
		var r := float(b["r"]) * (0.4 + 0.6 * ease(minf(1.0, t * 3.5), 0.4)) * (1.0 - smoothstep(0.5, 1.0, t))
		if own != null:
			r *= smoothstep(0.0, 15.0, own.gap(b["p"]))
		var h := r / FULL
		var hp := (r + PEN * minf(1.0, r * 0.4)) / FULL
		var hl := h * 0.86
		var al := at - Vector2(r, r) * 0.1
		var o := k * 4
		pen[o] = Vector2(at.x - hp, at.y - hp)
		pen[o + 1] = Vector2(at.x + hp, at.y - hp)
		pen[o + 2] = Vector2(at.x + hp, at.y + hp)
		pen[o + 3] = Vector2(at.x - hp, at.y + hp)
		body[o] = Vector2(at.x - h, at.y - h)
		body[o + 1] = Vector2(at.x + h, at.y - h)
		body[o + 2] = Vector2(at.x + h, at.y + h)
		body[o + 3] = Vector2(at.x - h, at.y + h)
		light[o] = Vector2(al.x - hl, al.y - hl)
		light[o + 1] = Vector2(al.x + hl, al.y - hl)
		light[o + 2] = Vector2(al.x + hl, al.y + hl)
		light[o + 3] = Vector2(al.x - hl, al.y + hl)
		uv.append_array(CELLS[b["kind"]])
		if forge:
			var c3 := minf(t * 1.5 + (int(b["kind"]) - 1.5) * 0.06, 0.999)
			var ck := int(maxf(c3, 0.0) * 3.0)
			var fire: Color = (HOT[ck] as Color).lerp(HOT[ck + 1], maxf(c3, 0.0) * 3.0 - ck)
			for q in 4:
				embers.append(fire)
			if not b["arc"] and t < 0.5 and r > 7.0 and int(b["kind"]) != 2:  # a fold still glowing: the pen arc turned to the low side
				arcs.append_array(body.slice(o, o + 4))
				var cell: PackedVector2Array = CELLS[int(b["kind"]) + 4]
				arc_uv.append_array(PackedVector2Array([cell[2], cell[3], cell[0], cell[1]]))
				for q in 4:
					arc_cols.append(fire)
		if b["arc"] and r > 6.0:
			for q in 4:
				arc_cols.append(Color(INK, 0.85 if forge else 0.6))
			arcs.append_array(body.slice(o, o + 4))
			arc_uv.append_array(CELLS[int(b["kind"]) + 4])
	var pts := Transform2D(0.0, Vector2(2.2, 2.6) if forge else Vector2(-1.7, -1.5)) * pen
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var one := PackedColorArray()
	one.resize(n * 4)
	for part: Array in [[pen, INK], [body, SHADE], [light, LIGHT]]:
		pts.append_array(part[0])
	pts.append_array(arcs)
	for col: Color in [DUSK, INK, COAL if forge else SHADE, COAL_LIGHT if forge else LIGHT]:
		one.fill(col)
		cols.append_array(embers if forge and col == DUSK else one)
		uvs.append_array(uv)
	cols.append_array(arc_cols)
	uvs.append_array(arc_uv)
	while idx.size() < pts.size() / 4 * 6:
		var q := idx.size() / 6 * 4
		idx.append_array(PackedInt32Array([q, q + 1, q + 2, q, q + 2, q + 3]))
	made_ = [idx.slice(0, pts.size() / 4 * 6), back * pts, cols, uvs]
