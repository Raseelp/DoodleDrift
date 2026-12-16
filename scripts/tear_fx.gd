extends Node2D
## The Okami's own trail: the page rips open behind it. Under the paper it is night, lit red down one side and blue down
## the other by the car's light bar, flashing with it; the torn edges are white and curl back in flaps; then the rip
## closes up from its far end and the page is whole again.
## Each rip is one draw: a row of points across it at every place along it, joined into bands, the lowest band first.

const Siren = preload("res://scripts/siren.gd")
const NIGHT := Color(0.07, 0.075, 0.14)
const RED := Color(0.9, 0.13, 0.14)
const BLUE := Color(0.13, 0.32, 0.92)
const INK := Color(0.17, 0.17, 0.21)
const PAPER := Color(0.995, 0.99, 0.965)
const UNDER := Color(0.72, 0.72, 0.74)  # the paper's own shade, where a flap turns away
const SHADOW := Color(0.1, 0.09, 0.08, 0.2)
const LIFE := 1.75
const GAP := 9.0  # px between one place along it and the next
const MAX_PLACES := 84
const FAR := 620.0
const POINT := 9.0  # places its near end takes to narrow to a point, once it has stopped
const ROW := 28  # points across it at each place
# which of them are joined into bands, in the order they're drawn: the flaps' shadows, their ink edge, the flaps
# themselves (two bands each, for the curl), the ink round the hole, the night (four), and the shade of the edge in it
const BANDS := [[0, 1], [2, 3], [4, 5], [6, 7], [8, 9], [9, 10], [11, 12], [12, 13], [14, 15], [16, 17], [17, 18], [18, 19], [19, 20], [21, 22], [23, 24]]

var g: Node
var places: Array = []  # {p, n: across it, born, w: how strong, cut: the first of a new rip, j: each edge's jag, f: each side's flap}
var head := Vector2.ZERO  # its newest end, at the car
var head_w := 0.0
var head_t := -1.0
var now := 0.0
var count := 0
var flap := [0.0, 0.0]  # how far each side's flap reaches now, and where it is going
var flap_to := [0.0, 0.0]
var density := 1.0
var rng := RandomNumberGenerator.new()
var joins := {}  # how many places -> the triangles that join them


## Called every frame while it drives: its two ends at the car, how fast and how sideways.
func emit(_delta: float, vdir: float, speed: float, slip: float, top: float, ends: Array) -> void:
	var go := clampf(speed / maxf(1.0, top * 0.45), 0.0, 1.0)
	var drift := clampf((slip - 0.15) / 0.4, 0.0, 1.0) * go
	if drift <= 0.0:
		return
	var at: Vector2 = (ends[0] as Vector2).lerp(ends[1], 0.5)
	var fresh := now - head_t > 0.12 or places.is_empty()  # (a new one: not joined to the last)
	if fresh:  # (the last one's end stays a point)
		for i in mini(int(POINT), places.size()):
			places[-1 - i]["w"] *= _point(i)
			if places[-1 - i]["cut"]:
				break
	head = at
	head_t = now
	if not fresh and at.distance_to(places[-1]["p"]) < GAP / maxf(density, 0.7):
		return
	var n := Vector2.from_angle(vdir).orthogonal()
	if not fresh:
		n = (at - (places[-1]["p"] as Vector2)).normalized().orthogonal()
	head_w = 0.1 if fresh else move_toward(head_w, lerpf(0.6, 1.0, drift), 0.12)
	count += 1
	for k in 2:
		if rng.randf() < 0.2:  # (a flap starts, or is torn off)
			flap_to[k] = rng.randf_range(9.0, 19.0) if flap_to[k] < 1.0 else 0.0
		flap[k] = move_toward(flap[k], flap_to[k], 4.5 if flap_to[k] > 0.0 else 8.0)
	if places.size() >= MAX_PLACES:
		places.pop_front()
	places.append({"p": at, "n": n, "born": now, "w": head_w, "cut": fresh,
		"j": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)),
		"b": Vector2(rng.randf_range(2.4, 5.2), rng.randf_range(2.4, 5.2)), "f": Vector2(flap[0], flap[1])})


## How wide it is `i` places from its near end: drawn in to a point as soon as it stops.
func _point(i: int) -> float:
	return lerpf(1.0, minf(1.0, i / POINT), clampf((now - head_t - 0.03) / 0.22, 0.0, 1.0))


func step(delta: float) -> void:
	now += delta
	if places.is_empty():
		return
	while not places.is_empty() and now - float(places[0]["born"]) >= LIFE:
		places.pop_front()
		if not places.is_empty():
			places[0]["cut"] = true
	queue_redraw()


func _draw() -> void:
	var n := places.size()
	if n < 2:
		return
	var row: Array = places
	if now - head_t < 0.05 and (places[-1]["p"] as Vector2).distance_to(head) > 1.0:
		row = places.duplicate()
		var end: Dictionary = (places[-1] as Dictionary).duplicate()
		end.merge({"p": head, "born": now, "cut": false}, true)
		row.append(end)
		n += 1
	var on := Siren.beat(g.clock)
	var blue := BLUE.darkened(0.42).lerp(BLUE.lightened(0.22), on.y)
	var red := RED.darkened(0.42).lerp(RED.lightened(0.22), on.x)
	var blue_in := NIGHT.lerp(blue, 0.3 + 0.2 * on.y)
	var red_in := NIGHT.lerp(red, 0.3 + 0.2 * on.x)
	var light := Vector2(-0.6, -0.8).rotated(g.cam_rot)  # (where the page's light comes from)
	var drop := light * -5.0
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in n:
		var s: Dictionary = row[i]
		var p: Vector2 = s["p"]
		var gone := p.distance_squared_to(g.pos) > FAR * FAR  # (well off the screen)
		if gone or s["cut"]:
			_rip(pts, cols)
			pts.clear()
			cols.clear()
			if gone:
				continue
		var age: float = now - float(s["born"])
		var t := age / LIFE
		var a: Vector2 = s["n"]
		var open: float = (1.5 + 18.5 * pow(minf(1.0, age / 0.75), 0.75)) * (1.0 - smoothstep(0.42, 1.0, t)) * float(s["w"]) * _point(n - 1 - i)
		var part := minf(1.0, open / 7.0)
		var curl := part * smoothstep(0.03, 0.3, age)
		var j: Vector2 = s["j"]
		var b: Vector2 = s["b"]
		var f: Vector2 = s["f"]
		var l := maxf(0.0, open + j.x * 2.6 * part)  # each edge of the hole, and how far its paper is folded back
		var r := maxf(0.0, open + j.y * 2.6 * part)
		var lf := b.x * part + f.x * curl
		var rf := b.y * part + f.y * curl
		var pen := 1.1 * minf(1.0, open * 0.5)
		var lp := p + a * l
		var rp := p - a * r
		var lo := p + a * (l + lf)
		var ro := p - a * (r + rf)
		var lean := a.dot(light)  # which flap faces the light
		var lm := PAPER.lerp(UNDER, clampf(0.28 - lean * 0.28, 0.0, 1.0))
		var rm := PAPER.lerp(UNDER, clampf(0.28 + lean * 0.28, 0.0, 1.0))
		var edge := Color(NIGHT, 0.62)
		var far := Color(NIGHT, 0.0)
		# (the edge nearer the light throws its shade into the hole)
		var up := lp if lean > 0.0 else rp
		var into := (-a if lean > 0.0 else a) * minf(l + r, 6.5) * absf(lean)
		pts.append_array([lo + drop, lp + drop, rp + drop, ro + drop,
			lo + a * pen, lp, rp, ro - a * pen,
			lo, p + a * (l + lf * 0.55), lp, ro, p - a * (r + rf * 0.55), rp,
			p + a * (l + pen), p - a * (r + pen),
			lp, p + a * l * 0.5, p + a * (l - r) * 0.1, p - a * r * 0.5, rp,
			up, up + into, lp + a * pen * 0.5, lp - a * pen * 0.5, p, p, p])
		cols.append_array([SHADOW, SHADOW, SHADOW, SHADOW, INK, INK, INK, INK,
			lm, PAPER, UNDER, rm, PAPER, UNDER, INK, INK,
			blue, blue_in, NIGHT, red_in, red, edge, far, INK, INK, INK, INK, INK])
	_rip(pts, cols)


func _rip(pts: PackedVector2Array, cols: PackedColorArray) -> void:
	var n := pts.size() / ROW
	if n < 2:
		return
	if not joins.has(n):
		var idx := PackedInt32Array()
		for band: Array in BANDS:
			for i in n - 1:
				var a := i * ROW + int(band[0])
				var b := i * ROW + int(band[1])
				idx.append_array([a, b, b + ROW, a, b + ROW, a + ROW])
		joins[n] = idx
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), joins[n], pts, cols)
