extends RefCounted
## The patrol car's light bar (the Okami's): red flashes twice, then blue, over and over. On the road its cells are drawn
## over the car's picture, where they are on it, with their glow on the car and on the road either side; in the studio
## the same beat lights the model's own cells (cars/ink_car.gdshader, "siren").

const BEAT := 1.1  # s, red and blue both
const RED := Color(1.0, 0.13, 0.12)
const BLUE := Color(0.12, 0.36, 1.0)
const LONG := 5.085  # the model's whole length, m

static var glow_tex: GradientTexture2D
static var CELLS := _cells()  # the triangles of the eight shapes of a side


static func _cells() -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in range(0, 32, 4):
		out.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))
	return out


## How bright each side is now, 0..1: (red, blue).
static func beat(t: float) -> Vector2:
	var x := fposmod(t, BEAT)
	return Vector2(_flash(x), _flash(fposmod(x - BEAT * 0.5, BEAT)))


static func _flash(x: float) -> float:
	var best := 0.0
	for at: float in [0.0, 0.17]:
		if x >= at:
			best = maxf(best, 1.0 if x - at < 0.08 else exp(-(x - at - 0.08) * 26.0))  # (a lamp's glow dies away, it isn't cut)
	return best


static func _glow() -> Texture2D:
	if glow_tex == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.17), Color(1, 1, 1, 0)])
		glow_tex = GradientTexture2D.new()
		glow_tex.gradient = gr
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(1.0, 0.5)
		glow_tex.width = 64
		glow_tex.height = 64
	return glow_tex


## A point on the car (ahead, up, out to its right, m) as its picture shows it, from the picture's middle.
static func _at(p: Vector3, rel: float, m: float, tilt: float) -> Vector2:
	var v := Vector2(p.x, p.z).rotated(rel) * m
	return Vector2(v.x, v.y * tilt - p.y * 0.5 * m)


## Its light on the road, under the car. The drawing is already set to the car's middle, upright on the screen.
static func road(n: Node2D, t: float, rel: float, length: float, tilt: float, fade: float) -> void:
	var on := beat(t)
	var m := length / LONG
	for k in 2:
		if on[k] > 0.02:
			var c := _at(Vector3(-0.2, 0.0, 1.5 if k == 0 else -1.5), rel, m, tilt)
			var r := 3.3 * m
			n.draw_texture_rect(_glow(), Rect2(c - Vector2(r, r * tilt), Vector2(r, r * tilt) * 2.0), false, Color(RED if k == 0 else BLUE, 0.5 * on[k] * fade))


## The cells themselves, and the glare off them.
static func lamps(n: Node2D, t: float, rel: float, length: float, tilt: float, fade: float) -> void:
	var on := beat(t)
	var m := length / LONG
	for k in 2:
		if on[k] <= 0.02:
			continue
		var e := 1.0 if k == 0 else -1.0
		var col := RED if k == 0 else BLUE
		var a := on[k] * fade
		var all := PackedVector2Array()  # (sent in one go: each cell by itself was eight things to draw)
		var cols := PackedColorArray()
		for j in 4:
			var t0 := 0.05 + j * 0.245
			var pts := PackedVector2Array()
			var core := PackedVector2Array()
			for c: Array in [[0.0, 0.0], [0.215, 0.0], [0.215, 1.0], [0.0, 1.0]]:
				pts.append(_at(_arm(t0 + float(c[0]), c[1], e), rel, m, tilt))
				core.append(_at(_arm(t0 + 0.05 + float(c[0]) * 0.55, 0.25 + float(c[1]) * 0.5, e), rel, m, tilt))
			for one: Array in [[pts, Color(col.lerp(Color.WHITE, 0.25), a)], [core, Color(1.0, 0.95, 0.94, a) if k == 0 else Color(0.93, 0.97, 1.0, a)]]:
				all.append_array(one[0])
				for c in 4:
					cols.append(one[1])
		RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), CELLS, all, cols)
		var mid := _at(_arm(0.55, 0.5, e), rel, m, tilt)
		for q: Array in [[1.35, 0.6], [0.6, 0.55]]:
			var r: float = float(q[0]) * m
			n.draw_texture_rect(_glow(), Rect2(mid - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col.lerp(Color.WHITE, 0.0 if q[0] > 1.0 else 0.35), float(q[1]) * a))


## Along one arm of the bar (tools/make_car.gd, _wolf_bits): t out from the middle, f from its front edge to its back.
static func _arm(t: float, f: float, e: float) -> Vector3:
	return Vector3(lerpf(0.1, -0.36, t) - 0.19 * f, 1.455, 0.74 * t * e)
