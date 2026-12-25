extends RefCounted
## The pen the standing buildings are drawn with (2026-12-13): real shapes at real heights, but every face is paper with
## brush marks, loose watercolour and hatching on it, and every edge a stroke of the brush, as in a comic.
## The marks come from art/ink/ink.png (painted by tools/ink_texture.py). Each corner carries its height, its picture,
## how deep its shade is and the way its wall faces (CUSTOM0), so one building is one mesh and one draw; a wall
## turned away from the eye folds up in the shader.

const Depth = preload("res://scripts/depth.gd")
const SUN := Vector2(0.55, 0.8)
const INK := Color(0.15, 0.15, 0.19, 0.95)
const NO_SIDE := 9.0  # (no facing: always drawn)
enum {WINDOWS, GLASS, FINS, HATCH, STROKE, SHOPS, SEATS, DECKS, BRICK, PLAIN, ROOF, RIBS, TREES, TREES2, TILES, THINGS}
## For each picture: how many columns and rows it holds, and how big one of them is on a wall.
const CELLS := {WINDOWS: [14, 12, 13.0, 15.5], GLASS: [12, 12, 15.0, 15.5], FINS: [14, 12, 13.0, 16.0], SHOPS: [8, 6, 23.0, 33.0],
	DECKS: [8, 8, 25.0, 12.5], BRICK: [8, 4, 24.0, 40.0], PLAIN: [8, 8, 24.0, 24.0], RIBS: [16, 8, 7.0, 24.0], ROOF: [8, 8, 25.0, 25.0]}
## What is on THINGS, in order, four to a row.
enum {ROCK, ROCK2, ROCK3, ROCK4, BUSH, TYRES, PALLETS, REEL, BALE, SKIP, TUFT, SHRUB, OILDRUM, CRATE, BUSH2, ROCK5}

const CODE := """
uniform sampler2DArray ink : repeat_enable, filter_linear_mipmap;
varying flat float pic;
varying float shade;
varying float back;  // (its corner faces away)
void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	pic = CUSTOM0.y;
	shade = CUSTOM0.z;
	back = 0.0;
	vec2 p = seen(w, CUSTOM0.x);
	vec2 eye = focus + vec2(-turn.y, turn.x) * cam_d * pitch.x;
	if (CUSTOM0.w < 8.0 && dot(eye - w, (MODEL_MATRIX * vec4(cos(CUSTOM0.w), sin(CUSTOM0.w), 0.0, 0.0)).xy) <= 0.0) {
		p = focus;  // (facing away: every corner to one point, so nothing of it is drawn)
		back = 1.0;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 0.0, 1.0)).xy;
}
void fragment() {
	vec4 c = COLOR;
	vec3 t = texture(ink, vec3(UV, pic)).rgb;
	vec2 l = texture(ink, vec3(UV * 1.25 + 0.37, 3.0)).rg;
	if (pic > 3.5 && pic < 4.5) {
		COLOR = vec4(c.rgb, c.a * t.r);
	} else if (pic > 14.5 || (pic > 11.5 && pic < 13.5)) {  // a picture with a shape of its own
		COLOR = vec4(mix(mix(vec3(0.978, 0.973, 0.957), c.rgb, 0.3 + t.g * 0.6), vec3(0.15, 0.15, 0.19), t.r * 0.92), c.a * smoothstep(0.35, 0.65, t.b));
	} else if (shade > 2.5) {  // (a sign: solid paint)
		COLOR = vec4(mix(c.rgb, vec3(0.978, 0.973, 0.957), (1.0 - t.g) * 0.1), c.a);
	} else {
		float one = smoothstep(-0.13, 0.13, l.r - 1.14 + shade * 0.95);
		float two = smoothstep(-0.13, 0.13, l.g - 1.14 + (shade - 0.5) * 1.1);
		vec3 col = mix(vec3(0.978, 0.973, 0.957), c.rgb, clamp(0.28 + t.g * 0.5 + shade * 0.3, 0.0, 1.0));
		COLOR = vec4(mix(col, vec3(0.15, 0.15, 0.19), max(t.r * 0.92, max(one, two) * 0.78)), c.a);
	}
	COLOR.rgb = mix(COLOR.rgb, vec3(0.978, 0.973, 0.957), max(0.0, fract(pic + 0.02) - 0.03) * 1.7);  // (pale: what stands far behind)
	COLOR.a *= step(back, 0.0001);  // (seen edge-on, a face can have only some of its corners away: it was a long thin splinter)
}
"""


static func material(depth: Node) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;" + Depth.SEEN + CODE
	m.shader = sh
	m.set_shader_parameter("ink", load("res://art/ink/ink.png"))
	depth.mats.append(m)
	return m


var r: RandomNumberGenerator
var rest: Variant = null  # an array: whoever draws a very big thing may leave its parts here ([place, callable] each), to be drawn over the next frames (street.gd)
var v := PackedVector2Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var cu := PackedFloat32Array()
var quiet := false  # no shop signs on this house (a school, a hotel)
var pale := 0.0  # 0..0.45: how much of the paper it turns to (open_ground.gd; carried in the picture's number, which the shader rounds)
var bold := false  # what is drawn now is a sign: in solid paint, as strong as the car
var o: Vector2  # the ground under it: the heights at its lot's corners, smoothed across
var ux: Vector2
var uy: Vector2
var g4: Array = [0.0, 0.0, 0.0, 0.0]
var depth: Node
## The slanted camera's own right and up, along the ground, and how it splits "up the screen" between ground and height
## (set by towers.gd): a tree is one picture facing the eye.
static var across := Vector2.RIGHT
static var away := Vector2.UP
static var lean := Vector2(1.0, 0.0)


func _init(p_depth: Node, f: Dictionary, p_r: RandomNumberGenerator) -> void:
	p_depth.settle()
	r = p_r
	depth = p_depth
	if not f.is_empty():
		lot(f)


## From here on it draws on this lot (its heights are the ground's at its corners).
func lot(f: Dictionary) -> void:
	o = f["o"]
	ux = Vector2(f["u"]) / float(f["w"])
	uy = Vector2(f["n"]) / float(f["d"])
	for k in 4:
		g4[k] = depth.height_at(o + Vector2(f["u"]) * float(f["w"]) * float(k % 2) + Vector2(f["n"]) * float(f["d"]) * float(k >> 1))


## From here on it draws on level ground at height h.
func level_at(h: float) -> void:
	ux = Vector2.ZERO
	uy = Vector2.ZERO
	g4 = [h, h, h, h]


func ground(p: Vector2) -> float:
	var x := clampf((p - o).dot(ux), 0.0, 1.0)
	var y := clampf((p - o).dot(uy), 0.0, 1.0)
	return lerpf(lerpf(g4[0], g4[1], x), lerpf(g4[2], g4[3], x), y)


func _corner(p: Vector2, h: float, t: Vector2, pic: int, col: Color, sh: float, side: float) -> void:
	v.append(p)
	c.append(col)
	uv.append(t)
	cu.append(h + ground(p))
	cu.append(pic + pale)
	cu.append(3.0 if bold else sh)
	cu.append(side)


## Four corners in order, each with its height, its place on the picture and its shade.
func quad(p: Array, h: Array, t: Array, pic: int, col: Color, sh: Array, side := NO_SIDE) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		_corner(p[k], h[k], t[k], pic, col, sh[k], side)


## How much a wall facing `out` is turned from the light (0: lit, 1: in shade).
static func dark(out: Vector2) -> float:
	return clampf(0.5 + out.dot(SUN.normalized()) * 0.5, 0.0, 1.0)


## An upright wall from a to b, with the marks of `pic` fitted to it in whole windows and floors; the hatching gets
## heavier towards the street. `edges`: its outline too.
func wall(a: Vector2, b: Vector2, h0: float, h1: float, out: Vector2, pic: int, tint: Color, edges := true, line_w := 3.4) -> void:
	var len := a.distance_to(b)
	var cell: Array = CELLS[pic]
	var across := maxi(1, roundi(len / float(cell[2]))) / float(cell[0])
	var up := maxi(1, roundi((h1 - h0) / float(cell[3]))) / float(cell[1])
	var t0 := Vector2(r.randi() % int(cell[0]) / float(cell[0]), r.randi() % int(cell[1]) / float(cell[1]))
	var nx := ceili(len / 60.0)
	var ny := ceili((h1 - h0) / 70.0)
	var side := out.angle()
	var d := dark(out)
	for y in ny:
		var y0 := float(y) / ny
		var y1 := float(y + 1) / ny
		var s0 := lerpf(0.2 + d * 0.5, d * 0.42, y0)
		var s1 := lerpf(0.2 + d * 0.5, d * 0.42, y1)
		var e0 := lerpf(h0, h1, y0)
		var e1 := lerpf(h0, h1, y1)
		for x in nx:
			var x0 := float(x) / nx
			var x1 := float(x + 1) / nx
			var p0 := a.lerp(b, x0)
			var p1 := a.lerp(b, x1)
			quad([p0, p1, p1, p0], [e0, e0, e1, e1], [t0 + Vector2(across * x0, -up * y0), t0 + Vector2(across * x1, -up * y0),
				t0 + Vector2(across * x1, -up * y1), t0 + Vector2(across * x0, -up * y1)], pic, tint, [s0, s0, s1, s1], side)
	if lit != null and edges and not bold and out.dot(away) < -0.15:
		_signs(a, b, h0, h1, out, pic)
	if edges:
		var u := (b - a) / len
		upright(a, h0, h1, line_w, u, side)
		upright(b, h0, h1, line_w * r.randf_range(0.8, 1.5), u, side)
		level(a, b, h0, line_w * 0.8, side)
		level(a, b, h1, line_w, side)


## A brush stroke from p to q; `sx` (along the ground) and `sh` (up) are half its width. It runs a little past both ends
## and is never quite straight.
func stroke(p: Vector2, q: Vector2, hp: float, hq: float, sx: Vector2, sh: float, side := NO_SIDE, col := INK, over := 4.0) -> void:
	var l := sqrt(p.distance_squared_to(q) + (hq - hp) * (hq - hp))
	if l < 1.0:
		return
	over = minf(over, l * 0.14)  # (a short stroke hardly runs past its ends)
	var e0 := r.randf_range(0.0, over) / l
	var e1 := r.randf_range(0.0, over) / l
	var band := r.randi() % 4 * 0.25
	var flip := r.randf() < 0.5
	var bow := r.randf_range(-0.5, 0.5) * minf(1.0, l / 60.0)
	var n := clampi(ceili(l / 70.0), 1 if l < 30.0 else 2, 8)
	var last: Array = []
	for k in n + 1:
		var t := float(k) / n
		var s := lerpf(-e0, 1.0 + e1, t)
		var off := bow * 4.0 * t * (1.0 - t)
		var now := [p.lerp(q, s) + sx * off, lerpf(hp, hq, s) + sh * off, 1.0 - t if flip else t]
		if k > 0:
			quad([last[0] - sx, now[0] - sx, now[0] + sx, last[0] + sx], [last[1] - sh, now[1] - sh, now[1] + sh, last[1] + sh],
				[Vector2(last[2], band), Vector2(now[2], band), Vector2(now[2], band + 0.25), Vector2(last[2], band + 0.25)], STROKE, col, [0.0, 0.0, 0.0, 0.0], side)
		last = now


func upright(p: Vector2, h0: float, h1: float, w: float, along: Vector2, side := NO_SIDE, col := INK) -> void:
	stroke(p, p, h0, h1, along * w, 0.0, side, col)


## A level stroke on a wall.
func level(a: Vector2, b: Vector2, h: float, w: float, side := NO_SIDE, col := INK) -> void:
	stroke(a, b, h, h, Vector2.ZERO, w, side, col)


## A stroke lying flat (on a roof), or a thing in the air seen from above.
func line(a: Vector2, b: Vector2, ha: float, hb: float, w: float, col := INK, over := 3.0) -> void:
	stroke(a, b, ha, hb, (b - a).orthogonal().normalized() * w, 0.0, NO_SIDE, col, over)


## One stroke along a bent line (a ring, a spiral): a height for each point, or one for all.
func trace(pts: PackedVector2Array, hs: Array, w: float, col := INK) -> void:
	var n := pts.size()
	var band := r.randi() % 4 * 0.25
	var last: Array = []
	for k in n:
		var dirv := (pts[mini(n - 1, k + 1)] - pts[maxi(0, k - 1)]).normalized().orthogonal() * w
		var now := [pts[k], float(hs[k % hs.size()]), dirv, 0.04 + 0.9 * k / (n - 1.0)]
		if k > 0:
			quad([last[0] - last[2], now[0] - now[2], now[0] + now[2], last[0] + last[2]], [last[1], now[1], now[1], last[1]],
				[Vector2(last[3], band), Vector2(now[3], band), Vector2(now[3], band + 0.25), Vector2(last[3], band + 0.25)], STROKE, col, [0.0, 0.0, 0.0, 0.0])
		last = now


static func ring(at: Vector2, rad: float, n := 20, from := 0.0, to := TAU) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n + 1:
		out.append(at + Vector2.from_angle(lerpf(from, to, float(k) / n)) * rad)
	return out


## A flat four-cornered top at height h, outlined.
func top(q: PackedVector2Array, h: float, tint: Color, line_w := 3.4) -> void:
	var t0 := Vector2(r.randf(), r.randf())
	var sx := q[0].distance_to(q[1]) / 200.0
	var sy := q[0].distance_to(q[3]) / 200.0
	var nx := ceili(sx * 3.0)
	var ny := ceili(sy * 3.0)
	for y in ny:
		for x in nx:
			var p: Array = []
			var t: Array = []
			for e: Vector2 in [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]:
				var a := Vector2(e.x / nx, e.y / ny)
				p.append(q[0].lerp(q[1], a.x).lerp(q[3].lerp(q[2], a.x), a.y))
				t.append(t0 + Vector2(a.x * sx, a.y * sy))
			quad(p, [h, h, h, h], t, ROOF, tint, [0.0, 0.0, 0.0, 0.0])
	for k in 4:
		line(q[k], q[(k + 1) % 4], h, h, line_w, INK, 6.0)


## A box on q (four corners): its walls, its top, its outline.
func box(q: PackedVector2Array, h0: float, h1: float, pic: int, tint: Color, roof_tint: Color, line_w := 3.4) -> void:
	var mid := (q[0] + q[2]) * 0.5
	for k in 4:
		var a := q[k]
		var b := q[(k + 1) % 4]
		var out := (b - a).orthogonal().normalized()
		if out.dot(a - mid) < 0.0:
			out = -out
		wall(a, b, h0, h1, out, pic, tint, true, line_w)
	top(q, h1, roof_tint, line_w)
	if lit != null and not quiet and pic in [WINDOWS, GLASS, FINS, SHOPS, BRICK]:
		_roof_board(q, h1, h1 - h0)


## A drum: its side, its top and its outline. `down`: towards the bottom of the screen.
func drum(at: Vector2, rad: float, h0: float, h1: float, tint: Color, roof_tint: Color, down: Vector2, line_w := 3.0) -> void:
	var n := clampi(roundi(rad * 0.7), 10, 18)
	var t0 := r.randf()
	var tall := (h1 - h0) / 200.0
	for k in n:
		var a0 := k * TAU / n
		var a1 := (k + 1) * TAU / n
		var p0 := at + Vector2.from_angle(a0) * rad
		var p1 := at + Vector2.from_angle(a1) * rad
		var d0 := dark(Vector2.from_angle(a0))
		var d1 := dark(Vector2.from_angle(a1))
		var u0 := t0 + a0 * rad / 200.0
		var u1 := t0 + a1 * rad / 200.0
		quad([p0, p1, p1, p0], [h0, h0, h1, h1], [Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, -tall), Vector2(u0, -tall)],
			PLAIN, tint, [0.15 + d0 * 0.6, 0.15 + d1 * 0.6, d1 * 0.6, d0 * 0.6], (a0 + a1) * 0.5)
	var across := down.orthogonal()
	trace(ring(at, rad, 10, down.angle() - PI * 0.5, down.angle() + PI * 0.5), [h0], line_w * 0.8)
	for e: float in [-1.0, 1.0]:
		upright(at + across * rad * e, h0, h1, line_w, across)
	disc(at, rad, h1, roof_tint)
	trace(ring(at, rad, n), [h1], line_w)


func disc(at: Vector2, rad: float, h: float, tint: Color) -> void:
	var n := 16
	var t0 := Vector2(r.randf(), r.randf())
	for k in n:
		for e: int in [-1, k, k + 1]:
			var q := Vector2.ZERO if e < 0 else Vector2.from_angle(e * TAU / n) * rad
			_corner(at + q, h, t0 + q / 200.0, ROOF, tint, 0.0, NO_SIDE)


# ---------------------------------------------------------------- more shapes (2026-12-13: everything in the street)

## A picture with a shape of its own standing at p, `size` across and up, its foot at the picture's bottom.
func sprite(p: Vector2, h: float, size: float, pic: int, cell: int, tint: Color) -> void:
	var n := 2 if pic != THINGS else 4
	var t0 := Vector2(cell % n, cell / n) / n
	var t1 := t0 + Vector2.ONE / n
	if r.randf() < 0.5 and pic != THINGS:
		var x := t0.x
		t0.x = t1.x
		t1.x = x
	var a := across * size * 0.5
	var foot := 0.07 if pic != THINGS else 0.2
	var lo := p - away * lean.x * size * foot
	var hi := p + away * lean.x * size * (1.0 - foot)
	var g0 := ground(p)
	var h0 := h - lean.y * size * foot
	var h1 := h + lean.y * size * (1.0 - foot)
	var ps := [lo - a, lo + a, hi + a, hi - a]
	var hs := [h0, h0, h1, h1]
	var ts := [Vector2(t0.x, t1.y), t1, Vector2(t1.x, t0.y), t0]
	for k: int in [0, 1, 2, 0, 2, 3]:
		_corner(ps[k], float(hs[k]) + g0 - ground(ps[k]), ts[k], pic, tint, 0.0, NO_SIDE)


## A block of any outline: its walls (the far ones first), its top, its edges.
func prism(p: PackedVector2Array, h0: float, h1: float, pic: int, tint: Color, roof: Color, line_w := 3.0, from := 0.0) -> void:
	var n := p.size()
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(p) else -1.0
	var curved := n > 8  # a round shape: ink its corners and its foot as whole strokes, not face by face
	var order := range(n)
	order.sort_custom(func(i: int, j: int) -> bool: return (p[i] + p[(i + 1) % n]).dot(away) > (p[j] + p[(j + 1) % n]).dot(away))
	for k: int in order:
		var a := p[k]
		var b := p[(k + 1) % n]
		if a.distance_to(b) > 1.5:
			var out := (b - a).orthogonal().normalized() * turn
			if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out, p):
				out = -out
			wall(a, b, h0, h1, out, pic, tint, not curved, line_w)
	if curved:
		for run: PackedVector2Array in _runs(p):
			for q: Vector2 in [run[0], run[run.size() - 1]]:
				if not Geometry2D.is_point_in_polygon(q - away * 2.0, p):
					upright(q, h0, h1, line_w * 0.8, across)
			var near := PackedVector2Array()  # only the side facing you shows its foot
			for q in run:
				if not Geometry2D.is_point_in_polygon(q - away * 2.0, p):
					near.append(q)
				else:
					if near.size() > 1:
						trace(near, [h0], line_w * 0.8)
					near = PackedVector2Array()
			if near.size() > 1:
				trace(near, [h0], line_w * 0.8)
	cover(p, h1, roof, line_w)


## A closed outline cut at its sharp corners, so each smooth stretch can be one stroke.
func _runs(p: PackedVector2Array) -> Array:
	var n := p.size()
	var cuts: Array = []
	for k in n:
		var u := (p[k] - p[(k + n - 1) % n]).normalized()
		var v := (p[(k + 1) % n] - p[k]).normalized()
		if u.dot(v) < 0.75:
			cuts.append(k)
	if cuts.is_empty():
		cuts.append(0)
	var out: Array = []
	for c in cuts.size():
		var from: int = cuts[c]
		var to: int = cuts[(c + 1) % cuts.size()]
		if to <= from:
			to += n
		var run := PackedVector2Array()
		for k in range(from, to + 1):
			if run.is_empty() or run[run.size() - 1].distance_to(p[k % n]) > 0.5:
				run.append(p[k % n])
		if run.size() > 1:
			out.append(run)
	return out


## A flat shape at height h, washed, outlined if line_w > 0.
func cover(p: PackedVector2Array, h: float, tint: Color, line_w := 2.4, pic := ROOF, shade := 0.0) -> void:
	var tri := Geometry2D.triangulate_polygon(p)
	for k in tri:
		_corner(p[k], h, p[k] / 200.0, pic, tint, shade, NO_SIDE)
	if line_w > 0.0:
		for run: PackedVector2Array in _runs(p):
			if run.size() == 2:
				line(run[0], run[1], h, h, line_w)
			else:
				trace(run, [h], line_w)


## A box in few strokes, for things there are many of.
func small_box(q: PackedVector2Array, h0: float, h1: float, pic: int, tint: Color, roof: Color, line_w := 1.8, roof_pic := ROOF) -> void:
	var mid := (q[0] + q[2]) * 0.5
	var t0 := Vector2(r.randf(), r.randf())
	for k in 4:
		var a := q[k]
		var b := q[(k + 1) % 4]
		var out := (b - a).orthogonal().normalized()
		if out.dot(a - mid) < 0.0:
			out = -out
		if out.dot(away) > 0.75:
			continue  # (its back: never seen)
		var d := dark(out) * 0.75
		var l := a.distance_to(b) / 200.0
		var up := (h1 - h0) / 200.0
		quad([a, b, b, a], [h0, h0, h1, h1], [t0, t0 + Vector2(l, 0), t0 + Vector2(l, -up), t0 + Vector2(0, -up)], pic, tint, [d + 0.1, d + 0.1, d, d], out.angle())
		stroke(a, a, h0, h1, across * line_w, 0.0, NO_SIDE, INK, 1.0)
		stroke(a, b, h0, h0, Vector2.ZERO, line_w * 0.8, out.angle(), INK, 1.0)
	quad([q[0], q[1], q[2], q[3]], [h1, h1, h1, h1], [q[0] / 200.0, q[1] / 200.0, q[2] / 200.0, q[3] / 200.0], roof_pic, roof, [0.0, 0.0, 0.0, 0.0])
	for k in 4:
		line(q[k], q[(k + 1) % 4], h1, h1, line_w, INK, 2.0)


## A patch of colour on an upright wall (a door, a sign, a window): a quad just off it.
func panel(a: Vector2, b: Vector2, h0: float, h1: float, out: Vector2, tint: Color, shade := 0.0, line_w := 1.3) -> void:
	a += out * 0.4
	b += out * 0.4
	var s := out.angle()
	quad([a, b, b, a], [h0, h0, h1, h1], [a / 200.0, b / 200.0, b / 200.0 + Vector2(0, 0.05), a / 200.0 + Vector2(0, 0.05)], ROOF, tint, [shade, shade, shade, shade], s)
	if line_w > 0.0:
		var u := (b - a).normalized()
		upright(a, h0, h1, line_w, u, s)
		upright(b, h0, h1, line_w, u, s)
		level(a, b, h1, line_w, s)


func _slope(p: Array, h: Array, pic: int, tint: Color, out: Vector2) -> void:
	var u: Vector2 = ((p[1] as Vector2) - p[0]).normalized()
	var d := dark(out) * 0.62
	var t: Array = []
	for k in p.size():
		var q: Vector2 = (p[k] as Vector2) - (p[0] as Vector2)
		t.append(Vector2(q.dot(u), -absf(q.dot(u.orthogonal())) * 1.3) / 200.0 + Vector2(0.2, 0.3))
	for k in range(1, p.size() - 1):
		for e: int in [0, k, k + 1]:
			_corner(p[e], h[e], t[e], pic, tint, d, NO_SIDE)


## A pitched roof over the four corners q at height h, its ridge along the longer side. `hip`: how far the ridge stops
## short of the ends, as a share of half the width (0: a gable, the end walls running up to it).
func pitched(q: PackedVector2Array, h: float, rise: float, tint: Color, hip := 1.0, wall_tint := Color(0.93, 0.9, 0.82), line_w := 2.2, pic := TILES) -> void:
	if q[0].distance_to(q[1]) < q[1].distance_to(q[2]):
		q = PackedVector2Array([q[1], q[2], q[3], q[0]])
	var u := (q[1] - q[0]).normalized()
	var half := q[1].distance_to(q[2]) * 0.5
	var a := (q[0] + q[3]) * 0.5 + u * half * hip
	var b := (q[1] + q[2]) * 0.5 - u * half * hip
	var top := h + rise
	var v := (q[0] - q[3]).normalized()
	var parts := [[[q[0], q[1], b, a], [h, h, top, top], v], [[q[2], q[3], a, b], [h, h, top, top], -v],
		[[q[1], q[2], b], [h, h, top], u], [[q[3], q[0], a], [h, h, top], -u]]
	parts.sort_custom(func(x: Array, y: Array) -> bool: return (x[2] as Vector2).dot(away) > (y[2] as Vector2).dot(away))
	for pt: Array in parts:
		var end := (pt[0] as Array).size() == 3
		if end and hip <= 0.0:
			if (pt[2] as Vector2).dot(away) > 0.6:
				continue
			_slope(pt[0], pt[1], PLAIN, wall_tint, pt[2])
		else:
			_slope(pt[0], pt[1], pic, tint, pt[2])
	for k in 4:
		line(q[k], q[(k + 1) % 4], h, h, line_w)
	line(a, b, top, top, line_w * 1.15)
	for e: Array in [[q[0], a], [q[3], a], [q[1], b], [q[2], b]]:
		line(e[0], e[1], h, top, line_w * 0.9)


## A roof curved over from side to side (a hangar, a warehouse, a polytunnel).
func barrel(q: PackedVector2Array, h: float, rise: float, tint: Color, line_w := 2.0, ribs := 0, end_tint := Color(0.9, 0.9, 0.88)) -> void:
	if q[0].distance_to(q[1]) < q[1].distance_to(q[2]):
		q = PackedVector2Array([q[1], q[2], q[3], q[0]])
	var v := (q[3] - q[0]).normalized()
	var n := 6
	var rows: Array = []
	for k in n + 1:
		var t := 0.5 - 0.5 * cos(PI * k / n)
		rows.append([q[0].lerp(q[3], t), q[1].lerp(q[2], t), h + rise * sin(PI * k / n)])
	var u := (q[1] - q[0]).normalized()
	for e: Vector2 in [u, -u]:  # the end you can see
		if e.dot(away) < 0.1:
			var side := 1 if e == u else 0
			for k in n - 1:
				for j: int in [0, k + 1, k + 2]:
					_corner(rows[j][side], rows[j][2], (rows[j][side] as Vector2) / 200.0, ROOF, end_tint, 0.15 + dark(e) * 0.5, NO_SIDE)
	var order := range(n)
	if v.dot(away) > 0.0:
		order.reverse()
	for k: int in order:
		var d := dark(v if k * 2 >= n else -v) * absf(k + 0.5 - n * 0.5) / n * 1.3
		var l := q[0].distance_to(q[1]) / 200.0
		quad([rows[k][0], rows[k][1], rows[k + 1][1], rows[k + 1][0]], [rows[k][2], rows[k][2], rows[k + 1][2], rows[k + 1][2]],
			[Vector2(0, k * 0.08), Vector2(l, k * 0.08), Vector2(l, k * 0.08 + 0.08), Vector2(0, k * 0.08 + 0.08)], ROOF, tint, [d, d, d, d])
	for x in ribs + 2:
		var t := x / (ribs + 1.0)
		var arc := PackedVector2Array()
		var hs: Array = []
		for row: Array in rows:
			arc.append((row[0] as Vector2).lerp(row[1], t))
			hs.append(row[2])
		trace(arc, hs, line_w if x == 0 or x == ribs + 1 else line_w * 0.5)
	for k: int in [0, n]:
		line(rows[k][0], rows[k][1], h, h, line_w)


## A vehicle: its body, its cab or cabin with dark glass, a few strokes. `long`, `wide`, `tall`: its size.
func car(p: Vector2, along: Vector2, h: float, tint: Color, long := 38.0, wide := 18.0) -> void:
	var v := along.orthogonal()
	var q := _ob(p, along, long * 0.5, wide * 0.5)
	small_box(q, h + 1.0, h + 7.0, ROOF, tint, tint, 1.5)
	var c := _ob(p - along * long * 0.06, along, long * 0.25, wide * 0.42)
	var dim := Color(0.2, 0.24, 0.32)
	var cabin := _ob(p - along * long * 0.06, along, long * 0.16, wide * 0.36)
	for k in 4:  # the glass, sloping up to the roof
		quad([c[k], c[(k + 1) % 4], cabin[(k + 1) % 4], cabin[k]], [h + 7.0, h + 7.0, h + 12.0, h + 12.0], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.02), Vector2(0, 0.02)], ROOF, dim, [1.0, 1.0, 0.8, 0.8])
	cover(cabin, h + 12.0, tint, 1.2)
	for e: float in [-1.0, 1.0]:  # lamps
		line(p + along * long * 0.49 + v * e * wide * 0.2, p + along * long * 0.49 + v * e * wide * 0.4, h + 6.0, h + 6.0, 1.6, Color(1.0, 0.92, 0.6), 0.0)


## A lorry: a box on wheels with its cab in front.
func lorry(p: Vector2, along: Vector2, h: float, tint: Color, box_tint: Color, long := 40.0) -> void:
	var parts := [[p - along * 7.0, long * 0.5, 6.5, 2.0, 17.0, box_tint], [p + along * (long * 0.5 - 0.5), 6.0, 6.0, 1.0, 13.0, tint]]
	if along.dot(away) > 0.0:
		parts.reverse()
	for b: Array in parts:
		small_box(_ob(b[0], along, b[1], b[2]), h + b[3], h + b[4], ROOF, b[5], b[5], 1.6)
	var cab := p + along * (long * 0.5 + 5.6)
	panel(cab - along.orthogonal() * 5.0, cab + along.orthogonal() * 5.0, h + 7.0, h + 12.0, along, Color(0.2, 0.24, 0.32), 0.9, 0.0)


static func _ob(c: Vector2, u: Vector2, hx: float, hy: float) -> PackedVector2Array:
	var v := u.orthogonal()
	return PackedVector2Array([c - u * hx - v * hy, c + u * hx - v * hy, c + u * hx + v * hy, c - u * hx + v * hy])


## A clipped hedge from a to b.
func hedge(a: Vector2, b: Vector2, w: float, h: float, tint: Color) -> void:
	var u := (b - a).normalized()
	var v := u.orthogonal() * w * 0.5
	var out := v.normalized() if v.dot(away) < 0.0 else -v.normalized()
	var l := a.distance_to(b)
	var n := maxi(1, int(l / 46.0))
	for k in n:
		var p0 := a.lerp(b, float(k) / n)
		var p1 := a.lerp(b, float(k + 1) / n)
		var e := out * w * 0.5
		var t0 := r.randf()
		quad([p0 + e, p1 + e, p1 + e, p0 + e], [0.0, 0.0, h, h], [Vector2(t0, 0.06), Vector2(t0 + 0.23, 0.06), Vector2(t0 + 0.23, 0.0), Vector2(t0, 0.0)], PLAIN, tint, [0.85, 0.85, 0.55, 0.55])
		quad([p0 - e, p1 - e, p1 + e, p0 + e], [h, h, h, h], [p0 / 200.0, p1 / 200.0, p1 / 200.0 + Vector2(0, 0.04), p0 / 200.0 + Vector2(0, 0.04)], ROOF, tint, [0.1, 0.1, 0.1, 0.1])
		for s: Array in [[e, 0.0, 1.2], [e, h, 1.5], [-e, h, 1.5]]:  # leafy edges: bumps, not a ruler
			var pts := PackedVector2Array()
			for j in 7:
				pts.append(p0.lerp(p1, j / 6.0) + (s[0] as Vector2) * (1.0 + 0.28 * (j % 2)) )
			trace(pts, [s[1]], s[2])


## A fence from a to b: posts and a rail or two.
func fence(a: Vector2, b: Vector2, h: float, step: float, rails := 1, col := INK) -> void:
	var l := a.distance_to(b)
	var n := maxi(1, int(l / step))
	for k in n + 1:
		upright(a.lerp(b, float(k) / n), 0.0, h * r.randf_range(0.9, 1.1), 1.3, across, NO_SIDE, col)
	for k in rails:
		stroke(a, b, h * (0.85 - 0.45 * k), h * (0.85 - 0.45 * k), away * 1.2, 0.0, NO_SIDE, col)


## A parked car seen close (the meet on the title page, the gymkhana): a rounded body, glass, wheels, lamps.
## `o`: hood (up, the engine showing), doors (open), boot (open on two speakers).
func show_car(p: Vector2, ang: float, tint: Color, o := {}) -> void:
	# (as tall as a real car beside the one you drive: the body to 0.8 m, the roof to 1.4 m; one metre is about 17 px)
	var u := Vector2.from_angle(ang)
	var t := func(x: float, y: float) -> Vector2: return p + Vector2(x, y).rotated(ang)
	var rubber := Color(0.24, 0.24, 0.28)
	for w: Vector2 in [Vector2(23, -14), Vector2(23, 14), Vector2(-24, -14), Vector2(-24, 14)]:
		small_box(_ob(t.call(w.x, w.y), u, 6.0, 2.6), 0.0, 10.0, PLAIN, rubber, rubber, 1.0)
	var body := PackedVector2Array()
	for q: Vector2 in [Vector2(-34, -15), Vector2(29, -15.5), Vector2(36, -11), Vector2(38, -5), Vector2(38, 5), Vector2(36, 11), Vector2(29, 15.5), Vector2(-34, 15), Vector2(-38, 11), Vector2(-38, -11)]:
		body.append(t.call(q.x, q.y))
	prism(body, 3.0, 13.5, PLAIN, tint, tint, 1.5)
	for e: float in [-1.0, 1.0]:
		line(t.call(37.5, e * 5.5), t.call(35.0, e * 11.0), 10.5, 10.5, 1.9, Color(1.0, 0.9, 0.55), 0.0)
		line(t.call(-37.5, e * 5.0), t.call(-37.5, e * 11.0), 10.5, 10.5, 1.7, Color(0.86, 0.22, 0.18), 0.0)
		line(t.call(9.0, e * 15.0), t.call(7.5, e * 19.0), 15.0, 15.0, 1.4)  # the mirrors
		level(t.call(-30.0, e * 15.2), t.call(30.0, e * 15.7), 7.5, 0.7, (u.orthogonal() * e).angle())  # the shoulder line
	var glass := PackedVector2Array([t.call(-25.0, -13.0), t.call(15.0, -13.0), t.call(15.0, 13.0), t.call(-25.0, 13.0)])
	var lid := PackedVector2Array([t.call(-18.0, -10.5), t.call(5.0, -10.5), t.call(5.0, 10.5), t.call(-18.0, 10.5)])
	for k in 4:
		quad([glass[k], glass[(k + 1) % 4], lid[(k + 1) % 4], lid[k]], [13.5, 13.5, 23.5, 23.5], [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.03), Vector2(0, 0.03)], ROOF, Color(0.36, 0.46, 0.58), [0.5, 0.5, 0.2, 0.2])
		line(glass[k], lid[k], 13.5, 23.5, 1.0)
		line(glass[k], glass[(k + 1) % 4], 13.5, 13.5, 1.0)
	cover(lid, 23.5, tint, 1.3)
	if o.get("hood", false):
		cover(PackedVector2Array([t.call(17.0, -11.0), t.call(34.0, -10.0), t.call(34.0, 10.0), t.call(17.0, 11.0)]), 13.8, Color(0.42, 0.42, 0.48), 1.2)
		for k in 3:
			line(t.call(20.0 + k * 5.0, -8.0), t.call(21.0 + k * 5.0, 7.0), 14.1, 14.1, 1.0, Color(0.9, 0.9, 0.86) if k != 1 else Color(0.86, 0.36, 0.28), 0.0)
		quad([t.call(16.0, -13.0), t.call(16.0, 13.0), t.call(5.0, 12.5), t.call(5.0, -12.5)], [14.0, 14.0, 34.0, 34.0], [Vector2.ZERO, Vector2(0.13, 0), Vector2(0.13, 0.06), Vector2(0, 0.06)], ROOF, tint.darkened(0.12), [0.3, 0.3, 0.1, 0.1])
		line(t.call(5.0, -12.5), t.call(5.0, 12.5), 34.0, 34.0, 1.5)
		for e: float in [-1.0, 1.0]:
			line(t.call(16.0, e * 13.0), t.call(5.0, e * 12.5), 14.0, 34.0, 1.3)
	if o.get("doors", false):
		for e: float in [-1.0, 1.0]:
			panel(t.call(4.0, e * 15.0), t.call(-9.0, e * 27.0), 3.0, 14.0, u.orthogonal() * -e, tint, 0.3, 1.2)
			line(t.call(4.0, e * 15.0), t.call(-9.0, e * 27.0), 14.0, 14.0, 1.9)
	if o.get("boot", false):
		small_box(_ob(t.call(-32.0, 0.0), u, 5.5, 11.0), 13.5, 18.0, PLAIN, Color(0.3, 0.3, 0.36), Color(0.4, 0.4, 0.46), 1.3)
		for e: float in [-5.0, 5.0]:
			disc(t.call(-32.0, e), 3.8, 18.2, Color(0.86, 0.84, 0.8))
			trace(ring(t.call(-32.0, e), 3.8, 10), [18.3], 0.9)


## A coffee van, its striped awning out on one side.
func van(p: Vector2, ang: float) -> void:
	var u := Vector2.from_angle(ang)
	var t := func(x: float, y: float) -> Vector2: return p + Vector2(x, y).rotated(ang)
	var cream := Color(0.95, 0.88, 0.72)
	for w: Vector2 in [Vector2(30, -18), Vector2(30, 18), Vector2(-30, -18), Vector2(-30, 18)]:
		small_box(_ob(t.call(w.x, w.y), u, 7.0, 2.6), 0.0, 7.0, PLAIN, Color(0.24, 0.24, 0.28), Color(0.24, 0.24, 0.28), 1.0)
	small_box(_ob(t.call(-9.0, 0.0), u, 39.0, 19.0), 2.0, 30.0, PLAIN, Color(0.46, 0.68, 0.7), cream, 2.0)
	small_box(_ob(t.call(39.0, 0.0), u, 9.0, 18.0), 2.0, 22.0, PLAIN, Color(0.46, 0.68, 0.7), Color(0.46, 0.68, 0.7), 1.8)
	panel(t.call(48.2, -15.0), t.call(48.2, 15.0), 12.0, 20.0, u, Color(0.3, 0.4, 0.5), 0.6, 1.2)
	for k in 8:
		var x0 := -30.0 + k * 5.5
		var col := Color(0.88, 0.34, 0.28) if k % 2 == 0 else Color(0.97, 0.96, 0.92)
		quad([t.call(x0, -19.0), t.call(x0 + 5.5, -19.0), t.call(x0 + 5.5, -34.0), t.call(x0, -34.0)], [27.0, 27.0, 20.0, 20.0], [Vector2.ZERO, Vector2(0.03, 0), Vector2(0.03, 0.07), Vector2(0, 0.07)], ROOF, col, [0.0, 0.0, 0.1, 0.1])
	for e: Array in [[Vector2(-30, -19), Vector2(-30, -34), 27.0, 20.0], [Vector2(14, -19), Vector2(14, -34), 27.0, 20.0], [Vector2(-30, -34), Vector2(14, -34), 20.0, 20.0]]:
		line(t.call(e[0].x, e[0].y), t.call(e[1].x, e[1].y), e[2], e[3], 1.5)
	word("COFFEE", t.call(-9.0, 0.0), u, 13.0, 30.4, 1.3)


## A stack of tyres.
func tyres(p: Vector2, rad: float, h: float) -> void:
	var dark_ := Color(0.4, 0.4, 0.46)
	var n := maxi(3, roundi(h / 7.0))  # (one tyre about every 7 px up)
	for k in n:
		drum(p + Vector2(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0)), rad, h * k / n, h * (k + 1) / n, dark_, Color(0.5, 0.5, 0.55), -away, 1.6)
	disc(p, rad * 0.52, h + 0.2, Color(0.18, 0.18, 0.22))
	trace(ring(p, rad * 0.52, 14), [h + 0.3], 1.3)
	trace(ring(p, rad * 0.78, 14), [h + 0.3], 0.9)


## One tyre of a stack, from h0 to h1.
func tyre(p: Vector2, rad: float, h0: float, h1: float) -> void:
	drum(p + Vector2(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0)), rad, h0, h1, Color(0.4, 0.4, 0.46), Color(0.5, 0.5, 0.55), -away, 1.6)
	disc(p, rad * 0.52, h1 + 0.2, Color(0.18, 0.18, 0.22))
	trace(ring(p, rad * 0.52, 14), [h1 + 0.3], 1.3)
	trace(ring(p, rad * 0.78, 14), [h1 + 0.3], 0.9)


## A traffic cone that looks right from straight above too.
func round_cone(p: Vector2, rad: float, h: float) -> void:
	var orange := Color(0.96, 0.5, 0.2)
	cover(_ob(p, Vector2.RIGHT, rad * 1.2, rad * 1.2), 1.0, orange.darkened(0.2), 1.0)
	for k in 4:
		var f := k / 4.0
		drum(p, rad * (1.0 - f * 0.85), 1.0 + h * f, 1.0 + h * (f + 0.25), Color(0.98, 0.97, 0.94) if k % 2 == 1 else orange, Color(0.98, 0.97, 0.94) if k % 2 == 1 else orange, -away, 0.8)


## A lamp post: its arm reaches out along `out`.
func lamp(p: Vector2, out: Vector2, h: float) -> void:
	small_box(_ob(p, out, 4.0, 4.0), 0.0, 4.0, PLAIN, Color(0.6, 0.62, 0.66), Color(0.7, 0.72, 0.76), 1.2)
	upright(p, 2.0, h, 1.8, across)
	line(p, p + out * 16.0, h, h + 2.0, 1.6)
	small_box(_ob(p + out * 20.0, out, 7.0, 3.5), h, h + 3.5, PLAIN, Color(0.5, 0.52, 0.56), Color(0.98, 0.86, 0.5), 1.4)


## A few letters in brush strokes on a flat top, its middle at p, reading along u.
const LETTERS := {
	"F": [[0, 0, 0, 1, 0.6, 1], [0, 0.55, 0.45, 0.55]],
	"U": [[0, 1, 0, 0.2, 0.15, 0, 0.45, 0, 0.6, 0.2, 0.6, 1]],
	"E": [[0.6, 1, 0, 1, 0, 0, 0.6, 0], [0, 0.52, 0.45, 0.52]],
	"L": [[0, 1, 0, 0, 0.55, 0]],
	"C": [[0.6, 0.85, 0.45, 1, 0.15, 1, 0, 0.8, 0, 0.2, 0.15, 0, 0.45, 0, 0.6, 0.15]],
	"O": [[0.15, 0, 0, 0.2, 0, 0.8, 0.15, 1, 0.45, 1, 0.6, 0.8, 0.6, 0.2, 0.45, 0, 0.15, 0]],
}


func word(text: String, p: Vector2, u: Vector2, size: float, h: float, w: float, col := INK) -> void:
	var up := u.orthogonal()
	var x := -(text.length() * 0.85 - 0.25) * 0.5
	for ch in text:
		for part: Array in LETTERS[ch]:
			for k in range(0, part.size() - 2, 2):
				line(p + (u * (x + float(part[k])) + up * (float(part[k + 1]) - 0.5)) * size, p + (u * (x + float(part[k + 2])) + up * (float(part[k + 3]) - 0.5)) * size, h, h, w, col, 1.0)
		x += 0.85


func build(parent: Node, mat: ShaderMaterial) -> void:
	if v.size() < 3:
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = cu
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mi := MeshInstance2D.new()
	mi.mesh = m
	mi.material = mat
	parent.add_child(mi)
	RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))  # (towers.gd says when it is in sight)


# ---------------------------------------------------------------- the city's signs at night (night.gd TOWN): marks and shapes only, no words, no brands
const TUBES := [Color(1.0, 0.22, 0.5), Color(0.15, 0.85, 1.0), Color(1.0, 0.25, 0.16), Color(1.0, 0.76, 0.2), Color(0.25, 1.0, 0.6), Color(0.62, 0.36, 1.0), Color(0.25, 0.5, 1.0), Color(1.0, 0.95, 0.88)]
## Every colour a light in the town can have: windows first (old yellow, old yellow, white, white, a blue screen, a pink one), then the tubes, then
## what the screens show. A sign carries its place in this list, not its colour (night.gd KEY).
const GLOW := [Color(1.0, 0.72, 0.36), Color(1.0, 0.88, 0.62), Color(0.8, 0.92, 1.0), Color(0.96, 0.98, 1.0), Color(0.35, 0.6, 1.0), Color(1.0, 0.45, 0.62),
	Color(1.0, 0.22, 0.5), Color(0.15, 0.85, 1.0), Color(1.0, 0.25, 0.16), Color(1.0, 0.76, 0.2), Color(0.25, 1.0, 0.6), Color(0.62, 0.36, 1.0), Color(0.25, 0.5, 1.0), Color(1.0, 0.95, 0.88),
	Color(0.88, 0.38, 0.3), Color(0.77, 0.32, 0.38), Color(0.65, 0.25, 0.46), Color(0.42, 0.12, 0.62), Color(1.0, 0.86, 0.36), Color(0.16, 0.1, 0.5), Color(0.95, 0.35, 0.5),
	Color(0.92, 0.1, 0.14), Color(0.1, 0.5, 0.35), Color(0.08, 0.72, 0.95), Color(0.09, 0.59, 0.9), Color(0.09, 0.46, 0.85), Color(0.1, 0.33, 0.8), Color(0.1, 0.2, 0.75), Color(1.0, 0.92, 0.3),
	Color(0.55, 0.2, 0.95), Color(0.95, 0.97, 1.0), Color(0.08, 0.3, 0.95)]
static var lit: Variant = null  # (an Array, when it is to be a town at night: night.gd. Its lamps, and what a sign throws round itself)
static var _glows: ImageTexture


static func glows() -> ImageTexture:
	if _glows == null:
		var img := Image.create(GLOW.size(), 1, false, Image.FORMAT_RGB8)
		for k in GLOW.size():
			img.set_pixel(k, 0, GLOW[k])
		_glows = ImageTexture.create_from_image(img)
	return _glows


## How a sign of this colour is painted: 4 and its place in GLOW, or 3 (plain solid paint) for what is dark in it.
static func _lamp_of(col: Color) -> float:
	if maxf(col.r, maxf(col.g, col.b)) < 0.36:
		return 3.0
	var best := 0
	var near := INF
	for k in GLOW.size():
		var e: Color = GLOW[k]
		var d := pow(e.r - col.r, 2.0) + pow(e.g - col.g, 2.0) + pow(e.b - col.b, 2.0)
		if d < near:
			near = d
			best = k
	return 4.0 + best


## The soft light a sign throws round itself (into the light's small picture, where it costs next to nothing).
static func _throw(p: Vector2, h: float, col: Color, reach: float) -> void:
	lit.append({"p": p, "h": h, "col": col, "reach": reach, "kind": "sign"})

## A lit patch on the wall a-b, in fractions of its length, h in px up.
func _lit(a: Vector2, b: Vector2, x0: float, x1: float, h0: float, h1: float, out: Vector2, col: Color, off := 1.0) -> void:
	var p := a.lerp(b, x0) + out * off
	var q := a.lerp(b, x1) + out * off
	var sh := _lamp_of(col)
	quad([p, q, q, p], [h0, h0, h1, h1], [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN], PLAIN, col, [sh, sh, sh, sh], out.angle())


func _lit_disc(a: Vector2, b: Vector2, x: float, h: float, rad: float, out: Vector2, col: Color) -> void:
	var l := a.distance_to(b)
	for k in 14:
		var y0 := -cos(k * PI / 14.0) * rad
		var y1 := -cos((k + 1) * PI / 14.0) * rad
		var w := sqrt(maxf(0.0, rad * rad - pow((y0 + y1) * 0.5, 2.0))) / l
		_lit(a, b, x - w, x + w, h + y0, h + y1, out, col, 1.6)


func _signs(a: Vector2, b: Vector2, h0: float, h1: float, out: Vector2, pic: int) -> void:
	if quiet or not pic in [WINDOWS, GLASS, FINS, SHOPS, BRICK]:
		return
	var q := RandomNumberGenerator.new()  # (its own dice: the map stays as it is)
	q.seed = hash(Vector2i(a.round()) * 7 + Vector2i(b.round()))
	var l := a.distance_to(b)
	var tall := h1 - h0
	var col: Color = TUBES[q.randi() % TUBES.size()]
	var col2: Color = TUBES[q.randi() % TUBES.size()]
	if l < 24.0:
		return
	if pic == SHOPS or tall < 60.0:  # over the shops: name boards, side by side
		var x := q.randf_range(0.02, 0.2)
		while x < 0.86:
			var w := q.randf_range(18.0, 46.0) / l
			if q.randf() < 0.62 and x + w < 0.99:
				var c1: Color = TUBES[q.randi() % TUBES.size()]
				_lit(a, b, x, x + w, h1 - 11.0, h1 - 2.0, out, c1)
				_throw(a.lerp(b, x + w * 0.5) + out * 8.0, h1 - 10.0, c1, 66.0)
				var n := 2 + q.randi() % 4
				for k in n:  # (the letters: only marks)
					_lit(a, b, x + w * (0.14 + 0.76 * k / n), x + w * (0.14 + 0.76 * (k + 0.55) / n), h1 - 8.8, h1 - 4.4, out, c1.darkened(0.72), 1.4)
			x += w + q.randf_range(8.0, 30.0) / l
		return
	var what := q.randf()
	if tall > 130.0 and l > 60.0 and what < 0.3:  # a screen
		var w := clampf(q.randf_range(70.0, 100.0) / l, 0.3, 0.84)
		var x0 := (1.0 - w) * q.randf_range(0.2, 0.8)
		var top := h1 - tall * q.randf_range(0.1, 0.4)
		_screen(a, b, x0, x0 + w, top - w * l * q.randf_range(0.6, 0.95), top, out, q)
	elif tall > 70.0 and what < 0.68:  # a tall sign, board under board
		var w := q.randf_range(13.0, 19.0) / l
		var x0 := 0.03 if q.randf() < 0.5 else 0.97 - w
		var n := clampi(int(tall * 0.55 / 19.0), 2, 7)
		var top := h1 - tall * q.randf_range(0.06, 0.25)
		var one := q.randf() < 0.55
		for k in n:
			var y := top - k * 19.0
			var c1: Color = col if one else TUBES[q.randi() % TUBES.size()]
			_lit(a, b, x0, x0 + w, y - 17.5, y, out, c1, 3.0)
			if k % 2 == 0:
				_throw(a.lerp(b, x0 + w * 0.5) + out * 8.0, y - 18.0, c1, 80.0)
			var dim := c1.darkened(0.75)
			_lit(a, b, x0 + w * 0.22, x0 + w * 0.78, y - 6.0, y - 3.6, out, dim, 3.4)
			_lit(a, b, x0 + w * (0.4 if k % 2 == 0 else 0.22), x0 + w * (0.6 if k % 2 == 0 else 0.42), y - 14.0, y - 6.0, out, dim, 3.4)
			if k % 3 != 1:
				_lit(a, b, x0 + w * 0.22, x0 + w * 0.78, y - 14.0, y - 11.8, out, dim, 3.4)
	elif tall > 130.0 and what < 0.94:  # tubes along the edges of the tower
		_throw(a.lerp(b, 0.5) + out * 4.0, h1 - 6.0, col, 150.0)
		_lit(a, b, 0.0, 2.6 / l, h0, h1, out, col, 1.2)
		_lit(a, b, 1.0 - 2.6 / l, 1.0, h0, h1, out, col, 1.2)
		_lit(a, b, 0.0, 1.0, h1 - 3.0, h1, out, col, 1.2)
		if q.randf() < 0.5:
			_lit(a, b, 0.0, 1.0, h1 - 12.0, h1 - 9.6, out, col2, 1.2)


## A big screen: a picture in a few flat shapes, no words.
func _screen(a: Vector2, b: Vector2, x0: float, x1: float, h0: float, h1: float, out: Vector2, q: RandomNumberGenerator) -> void:
	var l := a.distance_to(b)
	var w := x1 - x0
	var tall := h1 - h0
	_lit(a, b, x0 - 3.0 / l, x1 + 3.0 / l, h0 - 3.0, h1 + 3.0, out, Color(0.03, 0.03, 0.06), 0.8)
	var X := func(f: float) -> float: return x0 + w * f
	var which := q.randi() % 5
	_throw(a.lerp(b, (x0 + x1) * 0.5) + out * 14.0, (h0 + h1) * 0.5, [Color(1.0, 0.45, 0.32), Color(0.95, 0.25, 0.18), Color(0.3, 0.6, 1.0), Color(0.8, 0.35, 0.95), Color(0.45, 0.6, 1.0)][which], maxf(170.0, w * l * 2.0))
	match which:
		0:  # a sun going down behind water
			for k in 6:
				_lit(a, b, x0, x1, h0 + tall * (0.34 + 0.11 * k), h0 + tall * (0.45 + 0.11 * k), out, Color(1.0, 0.45, 0.22).lerp(Color(0.42, 0.12, 0.62), k / 5.0))
			_lit_disc(a, b, X.call(0.5), h0 + tall * 0.44, tall * 0.26, out, Color(1.0, 0.86, 0.36))
			for k in 4:
				_lit(a, b, x0, x1, h0 + tall * 0.085 * k, h0 + tall * 0.085 * (k + 1), out, Color(0.16, 0.1, 0.5) if k % 2 == 0 else Color(0.95, 0.35, 0.5), 2.0)
		1:  # a bottle on red
			_lit(a, b, x0, x1, h0, h1, out, Color(0.92, 0.1, 0.14))
			_lit_disc(a, b, X.call(0.5), h0 + tall * 0.5, tall * 0.38, out, Color(1.0, 0.8, 0.25))
			_lit(a, b, X.call(0.4), X.call(0.6), h0 + tall * 0.12, h0 + tall * 0.62, out, Color(0.1, 0.5, 0.35), 2.0)
			_lit(a, b, X.call(0.46), X.call(0.54), h0 + tall * 0.6, h0 + tall * 0.88, out, Color(0.1, 0.5, 0.35), 2.0)
			_lit(a, b, X.call(0.4), X.call(0.6), h0 + tall * 0.28, h0 + tall * 0.44, out, Color(1.0, 0.95, 0.9), 2.4)
		2:  # a car seen from the side
			for k in 5:
				_lit(a, b, x0, x1, h0 + tall * 0.2 * k, h0 + tall * 0.2 * (k + 1), out, Color(0.08, 0.72, 0.95).lerp(Color(0.1, 0.2, 0.75), k / 4.0))
			_lit(a, b, X.call(0.1), X.call(0.9), h0 + tall * 0.28, h0 + tall * 0.46, out, Color(1.0, 0.92, 0.3), 2.0)
			_lit(a, b, X.call(0.3), X.call(0.68), h0 + tall * 0.44, h0 + tall * 0.62, out, Color(1.0, 0.92, 0.3), 2.0)
			_lit(a, b, X.call(0.36), X.call(0.62), h0 + tall * 0.47, h0 + tall * 0.57, out, Color(0.1, 0.12, 0.3), 2.4)
			for e: float in [0.27, 0.73]:
				_lit_disc(a, b, X.call(e), h0 + tall * 0.27, tall * 0.11, out, Color(0.06, 0.06, 0.12))
		3:  # slanted bands of colour
			for k in 7:
				_lit(a, b, X.call(k / 7.0), X.call((k + 1) / 7.0), h0, h1, out, [Color(1.0, 0.2, 0.55), Color(0.55, 0.2, 0.95), Color(0.12, 0.75, 1.0)][k % 3])
				_lit(a, b, X.call(k / 7.0), X.call((k + 1) / 7.0), h0 + tall * (0.1 + 0.09 * k), h0 + tall * (0.3 + 0.09 * k), out, Color(1.0, 0.95, 0.9), 2.0)
		_:  # a flag for a race
			for y in 5:
				for x in 7:
					_lit(a, b, X.call(x / 7.0), X.call((x + 1) / 7.0), h0 + tall * y / 5.0, h0 + tall * (y + 1) / 5.0, out, Color(0.95, 0.97, 1.0) if (x + y) % 2 == 0 else Color(0.08, 0.3, 0.95))


## A billboard on legs on the front edge of a roof, facing the street.
func _roof_board(q: PackedVector2Array, h: float, tall: float) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash(Vector2i(q[0].round()) * 3 + Vector2i(q[2].round()))
	var mid := (q[0] + q[2]) * 0.5
	if tall < 24.0 or g.randf() > (0.4 if tall > 100.0 else 0.5):
		return
	var best := -1  # the edge that faces the street most
	var low := 9.0
	for k in 4:
		var o_ := ((q[k] + q[(k + 1) % 4]) * 0.5 - mid).normalized()
		if o_.dot(away) < low and q[k].distance_to(q[(k + 1) % 4]) > 40.0:
			low = o_.dot(away)
			best = k
	if best < 0:
		return
	var a := q[best].lerp(mid, 0.14)
	var b := q[(best + 1) % 4].lerp(mid, 0.14)
	var out := (b - a).orthogonal().normalized()
	if out.dot((a + b) * 0.5 - mid) < 0.0:
		out = -out
	var l := a.distance_to(b)
	var w := clampf((84.0 if tall > 100.0 else 66.0) / l, 0.3, 0.92)
	var x0 := (1.0 - w) * g.randf_range(0.2, 0.8)
	for e: float in [0.12, 0.5, 0.88]:
		upright(a.lerp(b, x0 + w * e), h, h + 16.0, 2.4, (b - a) / l)
	_screen(a, b, x0, x0 + w, h + 13.0, h + 13.0 + w * l * 0.5, out, g)
