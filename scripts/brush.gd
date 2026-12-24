extends RefCounted
## What is painted flat on the page, in the same ink and watercolour as the things that stand (ink.gd): every line a
## stroke of the brush, pressed in the middle and lifting at its ends, every colour a wash with the paper showing
## through. Used by street.gd _paint; the marks are art/ink/brush.png and wash.png (tools/ink_texture.py).

const INK := Color(0.15, 0.15, 0.19)
const BRUSH = preload("res://art/ink/brush.png")
const WASH = preload("res://art/ink/wash.png")
const TARMAC = preload("res://art/ink/tarmac.png")  # (tools/ground_texture.py)
const LONG := 150.0  # a longer line is drawn in strokes of about this length, each running into the next


static func _ink(col: Color) -> Color:
	if col.get_luminance() < 0.36 and col.s < 0.45:  # pencil becomes ink
		return Color(INK, minf(0.95, col.a * 1.3 + (0.08 if col.a > 0.3 else 0.0)))
	return Color(_deep(col), minf(1.0, col.a * 1.35 + 0.05))


static func _deep(col: Color) -> Color:  # a stronger colour of the same kind
	return Color.from_hsv(col.h, minf(1.0, col.s * 1.3), col.v, col.a)


static func _wide(w: float) -> float:  # half a stroke's width
	return maxf(0.95, w * 0.85 + 0.35)


static func _strip(pts: PackedVector2Array, hw: float, band: float, u0: float, u1: float, out: Array, fades: PackedFloat32Array, col: Color) -> void:
	var n := pts.size()
	var v: PackedVector2Array = out[0]
	var uv: PackedVector2Array = out[1]
	var c: PackedColorArray = out[2]
	var idx: PackedInt32Array = out[3]
	var base := v.size()
	for k in n:
		var t := (pts[mini(n - 1, k + 1)] - pts[maxi(0, k - 1)]).normalized().orthogonal() * hw
		var u := lerpf(u0, u1, k / (n - 1.0))
		v.append(pts[k] - t)
		v.append(pts[k] + t)
		uv.append(Vector2(u, band + 0.02))
		uv.append(Vector2(u, band + 0.23))
		var cc := col if fades.is_empty() else Color(col, col.a * fades[k])
		c.append(cc)
		c.append(cc)
		if k > 0:
			var a := base + k * 2
			idx.append_array(PackedInt32Array([a - 2, a, a + 1, a - 2, a + 1, a - 1]))


static func _put(c: Node2D, out: Array, tex: Texture2D) -> void:
	if (out[3] as PackedInt32Array).size() >= 3:
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), out[3], out[0], out[2], out[1], PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


static func _new() -> Array:
	return [PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]


## Separate strokes: two points each (a hand-drawn edge comes as two that share a point: they are joined again).
static func strokes(c: Node2D, segs: PackedVector2Array, w: float, col: Color) -> void:
	var out := _new()
	var hw := _wide(w)
	var ink := _ink(col)
	var k := 0
	var n := segs.size()
	while k + 1 < n:
		var p := PackedVector2Array([segs[k], segs[k + 1]])
		k += 2
		if k + 1 < n and segs[k] == p[1]:
			p.append(segs[k + 1])
			k += 2
		var turn := absi(int(p[0].x * 7.0 + p[0].y * 13.0))
		var flip := turn % 2 == 0
		_strip(p, hw * (0.85 + 0.15 * (turn % 3)), (turn % 4) * 0.25, 0.98 if flip else 0.02, 0.02 if flip else 0.98, out, PackedFloat32Array(), ink)
	_put(c, out, BRUSH)


## One line through many points. `fades`: how solid it is at each.
static func line(c: Node2D, pts: PackedVector2Array, w: float, col: Color, fades := PackedFloat32Array()) -> void:
	var n := pts.size()
	if n < 2:
		return
	var out := _new()
	var hw := _wide(w)
	var ink := _ink(col)
	var from := 0
	var run := 0.0
	var turn := absi(int(pts[0].x + pts[0].y))
	for k in range(1, n):
		run += pts[k].distance_to(pts[k - 1])
		if run < LONG and k < n - 1:
			continue
		var a := maxi(0, from - 1)
		var b := mini(n, k + 1 + (1 if k < n - 1 else 0))
		_strip(pts.slice(a, b), hw, (turn % 4) * 0.25, 0.04 if a > 0 else 0.0, 0.85 if b < n else 1.0, out, fades.slice(a, b) if not fades.is_empty() else fades, ink)
		turn += 1
		from = k
		run = 0.0
	_put(c, out, BRUSH)


static func _wash_tone(col: Color) -> Color:
	if col.get_luminance() < 0.3 and col.a <= 0.2:  # a shadow
		return Color(0.2, 0.22, 0.34, col.a * 2.1)
	if col.a < 0.5:
		return Color(_deep(col), minf(0.62, col.a * 1.9))
	return _deep(col)


const FAR := 20000.0  # px from the start of the road: from about 50000 on, small shapes were not drawn at all

## A filled shape. Far down an open road its numbers are too big for the engine to cut it into triangles: there it is cut as if it
## lay at the start, and put where it belongs.
static func fill(c: Node2D, poly: PackedVector2Array, col: Color, uv := PackedVector2Array(), tex: Texture2D = null) -> void:
	if poly.is_empty() or absf(poly[0].x) + absf(poly[0].y) < FAR:
		c.draw_colored_polygon(poly, col, uv, tex)
		return
	var near := PackedVector2Array()
	for p in poly:
		near.append(p - poly[0])
	var tris := Geometry2D.triangulate_polygon(near)
	if tris.is_empty():
		return
	var cols := PackedColorArray()
	cols.resize(poly.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), tris, poly, cols, uv, PackedInt32Array(), PackedFloat32Array(), tex.get_rid() if tex != null else RID())


static func wash(c: Node2D, poly: PackedVector2Array, col: Color) -> void:
	if poly.size() < 3:
		return
	var tone := _wash_tone(col)
	var uv := PackedVector2Array()
	for p in poly:
		uv.append(p / 210.0)
	if col.a >= 0.75:  # something solid: the paper first, so that nothing shows through
		fill(c, poly, Color(Color(0.978, 0.973, 0.957).lerp(tone, 0.4), col.a))
	fill(c, poly, tone, uv, WASH)


static func disc(c: Node2D, at: Vector2, rad: float, col: Color) -> void:
	if rad < 4.0:
		c.draw_circle(at, rad * 1.15, _ink(col) if col.get_luminance() < 0.36 else _deep(col), true, -1.0, false)
		return
	var p := PackedVector2Array()
	for k in 18:
		p.append(at + Vector2.from_angle(k * TAU / 18.0) * rad)
	wash(c, p, col)


static func ring(c: Node2D, at: Vector2, rad: float, w: float, col: Color) -> void:
	var p := PackedVector2Array()
	var n := 10 if rad < 8.0 else 18
	var from := fmod(absf(at.x + at.y), TAU)
	for k in n + 2:
		p.append(at + Vector2.from_angle(from + k * TAU / n) * rad * (1.0 + 0.012 * (k % 3)))
	line(c, p, w, col)


const SHIRTS := [Color(0.9, 0.4, 0.34), Color(0.4, 0.62, 0.86), Color(0.95, 0.76, 0.3), Color(0.5, 0.74, 0.5), Color(0.74, 0.56, 0.82), Color(0.95, 0.95, 0.92)]


static var _dab := PackedVector2Array()
static var _dab_cols: Array = []


## Doodled people, each [where, its width (-1..1), its lines (pairs of points), which shirt]: a dab of colour for each shirt, then
## every line, two drawings however many there are. `turn`: how far the place is turned, so that they stand upright.
static func people(c: CanvasItem, list: Array, turn := 0.0) -> void:
	var v := PackedVector2Array()
	var col := PackedColorArray()
	var all := PackedVector2Array()
	if _dab_cols.is_empty():  # (one dab of colour, and its colours for each shirt: moved whole, not point by point)
		_dab = dab()
		for s: Color in SHIRTS:
			var same := PackedColorArray()
			same.resize(_dab.size())
			same.fill(s)
			_dab_cols.append(same)
	var right := Vector2.RIGHT.rotated(turn)
	var down := Vector2.DOWN.rotated(turn)
	var quads := PackedVector2Array()  # (people whose lines come ready as quads: line_quads)
	for i in list.size():
		var at: Vector2 = list[i][0]
		var dab: int = int(list[i][3] if (list[i] as Array).size() > 3 else i * 7 + i / 5) % SHIRTS.size()
		v.append_array(Transform2D(right, down, at) * _dab)
		col.append_array(_dab_cols[dab])
		if (list[i] as Array).size() > 4:
			quads.append_array(Transform2D(right * float(list[i][1]), down, at) * PackedVector2Array(list[i][4]))
		else:
			all.append_array(Transform2D(right * float(list[i][1]), down, at) * PackedVector2Array(list[i][2]))
	if v.size() > 2:
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _count(v.size()), v, col)
	if quads.size() > 2:
		var qc := PackedColorArray()
		qc.resize(quads.size())
		qc.fill(Color(INK, 0.95))
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _count(quads.size()), quads, qc)
	if all.size() > 1:
		c.draw_multiline(all, Color(INK, 0.95), 1.5)


## The dab of colour on somebody.
static func dab() -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(1, 6):
		for q: int in [0, k, k + 1]:
			out.append(Vector2.from_angle(q * TAU / 7.0) * Vector2(3.4, 4.6) + Vector2(0.0, -10.0))
	return out


## The pairs of points of a multiline as its 1.5 px strokes, two triangles each: drawn as one, where draw_multiline is
## one item for the renderer per stroke (a crowd was ~1200 a frame). Turned sideways (scaled across), a stroke thins
## a little with the figure, as the figure does.
static func line_quads(segs: PackedVector2Array, w := 1.5) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, segs.size() - 1, 2):
		var a := segs[k]
		var b := segs[k + 1]
		var o := (b - a).orthogonal().normalized() * (w * 0.5)
		out.append_array([a + o, b + o, b - o, a + o, b - o, a - o])
	return out


static var _counted := PackedInt32Array()


## 0, 1, 2 .. n - 1 (kept, and only ever made longer: a fresh one of thousands for every drawing took the phone longer than the shapes)
static func _count(n: int) -> PackedInt32Array:
	var had := _counted.size()
	if had < n:
		_counted.resize(n * 2)
		for k in range(had, n * 2):
			_counted[k] = k
	return _counted.slice(0, n)


## Several shapes with no hollows, [poly, colour] each, as one drawing.
static func shapes(c: CanvasItem, list: Array) -> void:
	var v := PackedVector2Array()
	var col := PackedColorArray()
	for e: Array in list:
		var p: PackedVector2Array = e[0]
		for k in range(1, p.size() - 1):
			for q: int in [0, k, k + 1]:
				v.append(p[q])
				col.append(e[1])
	if v.size() > 2:
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _count(v.size()), v, col)


## An outline as pairs of points, for strokes().
static func edges(p: PackedVector2Array, out: PackedVector2Array) -> void:
	for k in p.size():
		out.append(p[k])
		out.append(p[(k + 1) % p.size()])


## A stretch of asphalt: real grain, pale stones and pits. `fade(p)`: how solid it is at p (none: all of it).
static func tarmac(c: Node2D, area: Rect2, tint: Color, cell: float, fade := Callable()) -> void:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var nx := ceili(area.size.x / cell)
	var ny := ceili(area.size.y / cell)
	for y in ny + 1:
		for x in nx + 1:
			var p := area.position + area.size * Vector2(float(x) / nx, float(y) / ny)
			v.append(p)
			uv.append(p / 340.0)
			col.append(Color(tint, float(fade.call(p)) if fade.is_valid() else 1.0))
			if x < nx and y < ny:
				var i := y * (nx + 1) + x
				idx.append_array([i, i + 1, i + nx + 2, i, i + nx + 2, i + nx + 1])
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), idx, v, col, uv, PackedInt32Array(), PackedFloat32Array(), TARMAC.get_rid())


## Years of use on asphalt: mended patches with tar round them, cracks (some sealed with tar), oil drips. `many`: how much
## of it, 1 for about one of each in a 300 px square.
static func worn(c: Node2D, area: Rect2, r: RandomNumberGenerator, many := 1.0) -> void:
	var count := int(area.get_area() / 90000.0 * many) + 1
	var flat: Array = []
	var tar := PackedVector2Array()
	for k in count:
		var at := area.position + area.size * Vector2(r.randf(), r.randf())
		var u := Vector2.RIGHT if r.randf() < 0.5 else Vector2.DOWN
		var a := u * r.randf_range(22.0, 60.0)
		var b := u.orthogonal() * r.randf_range(14.0, 30.0)
		var q := PackedVector2Array([at - a - b, at + a - b, at + a + b, at - a + b])
		flat.append([q, Color(0.3, 0.31, 0.35, r.randf_range(0.05, 0.11)) if r.randf() < 0.65 else Color(1, 1, 1, 0.09)])
		edges(q, tar)
	for k in count * 2:  # oil: a few drips together
		var at := area.position + area.size * Vector2(r.randf(), r.randf())
		for e in r.randi_range(1, 4):
			flat.append([circle(at + Vector2(r.randf_range(-12, 12), r.randf_range(-12, 12)), r.randf_range(1.5, 5.5), 10), Color(0.2, 0.2, 0.25, 0.13)])
	shapes(c, flat)
	strokes(c, tar, 1.6, Color(0.2, 0.2, 0.24, 0.3))
	for k in count:
		var p := area.position + area.size * Vector2(r.randf(), r.randf())
		var d := r.randf() * TAU
		var sealed := r.randf() < 0.3
		var run := PackedVector2Array([p])
		for e in r.randi_range(6, 14):
			d += r.randf_range(-0.55, 0.55)
			p += Vector2.from_angle(d) * r.randf_range(8.0, 17.0)
			run.append(p)
			if not sealed and r.randf() < 0.22:
				line(c, PackedVector2Array([p, p + Vector2.from_angle(d + r.randf_range(0.6, 1.2) * (1.0 if r.randf() < 0.5 else -1.0)) * r.randf_range(10.0, 24.0)]), 0.8, Color(0.2, 0.2, 0.24, 0.35))
		line(c, run, 2.8 if sealed else 1.1, Color(0.2, 0.2, 0.24, 0.3 if sealed else 0.45))


## Light that fades away from `at` to nothing at the edge through `rim`.
static func glow(c: CanvasItem, at: Vector2, rim: PackedVector2Array, col: Color) -> void:
	var v := PackedVector2Array([at])
	v.append_array(rim)
	var cols := PackedColorArray([col])
	var idx := PackedInt32Array()
	for k in rim.size():
		cols.append(Color(col, 0.0))
		if k > 0:
			idx.append_array([0, k, k + 1])
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), idx, v, cols)


static func circle(at: Vector2, rad: float, n := 72) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in n + 1:
		p.append(at + Vector2.from_angle(k * TAU / n) * rad)
	return p


## A traffic cone on the ground at p, in flat colours and ink strokes. `up`: what one px of height is on the ground in
## the slanted view. Knocked over, it lies pointing along `lies`.
static func cone(c: Node2D, p: Vector2, up: Vector2, lies := INF) -> void:
	var fills: Array = []
	var ink := PackedVector2Array()
	var orange := Color(0.96, 0.52, 0.24)
	var pale := Color(0.98, 0.96, 0.92)
	var dark := Color(0.2, 0.22, 0.34, 0.2)
	var down := -up.normalized()
	if lies != INF:
		var d := Vector2.from_angle(lies)
		var s := d.orthogonal() * 9.0
		var foot := PackedVector2Array([p - d * 11 + s * 1.25, p - d * 11 - s * 1.25, p - d * 7 - s * 1.25, p - d * 7 + s * 1.25])
		fills.append([PackedVector2Array([p - d * 6 + s + Vector2(3, 5), p - d * 6 - s + Vector2(3, 5), p + d * 20 + Vector2(3, 5)]), dark])
		fills.append([PackedVector2Array([p - d * 8 + s, p - d * 8 - s, p + d * 20 - s * 0.15, p + d * 20 + s * 0.15]), orange])
		fills.append([PackedVector2Array([p + d * 2 + s * 0.7, p + d * 2 - s * 0.7, p + d * 8 - s * 0.5, p + d * 8 + s * 0.5]), pale])
		fills.append([foot, orange.darkened(0.2)])
		edges(PackedVector2Array([p - d * 8 + s, p - d * 8 - s, p + d * 20]), ink)
		edges(foot, ink)
	else:
		var tip := p + up * 54.0
		var s := -down.orthogonal() * 9.0
		var base := PackedVector2Array([p - s * 1.3 - down * 6, p + s * 1.3 - down * 6, p + s * 1.3 + down * 6, p - s * 1.3 + down * 6])
		var fall := Vector2(2.75, 4.0)  # (away from the sun)
		fills.append([PackedVector2Array([base[0] + fall, base[1] + fall, base[2] + fall, base[3] + fall]), dark])
		fills.append([base, orange.darkened(0.2)])
		fills.append([PackedVector2Array([p - s, p + s, tip + s * 0.18, tip - s * 0.18]), orange])
		for e: Array in [[0.2, 0.4], [0.58, 0.74]]:
			fills.append([PackedVector2Array([(p - s).lerp(tip - s * 0.18, e[0]), (p + s).lerp(tip + s * 0.18, e[0]), (p + s).lerp(tip + s * 0.18, e[1]), (p - s).lerp(tip - s * 0.18, e[1])]), pale])
		edges(base, ink)
		ink.append_array([p - s, tip - s * 0.18, p + s, tip + s * 0.18, tip - s * 0.18, tip + s * 0.18])
		for e: float in [0.12, 0.48, 0.8]:  # shade down one side
			ink.append_array([(p + s * 0.85).lerp(tip, e), (p + s * 0.2).lerp(tip, e + 0.08)])
	shapes(c, fills)
	strokes(c, ink, 1.5, INK)
