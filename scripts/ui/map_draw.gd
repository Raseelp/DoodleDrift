extends RefCounted
## A map drawing itself the first time its page is open: the design's V5.MO.t4 ("Both together", v6.js), ported line
## by line. A tool comes in from below, draws its layer in a wave (brushes dip in their paint first) and is laid on its
## own place in the kit while the next one is already on its way. A touch finishes it (V5.MO.t6): RUSH s later
## everything is in place, the finished picture running down over what is there.
## Drawn in the design's own numbers (a 720 x 1600 page, the picture 540 wide at 90,108, the kit at 150,586), moved and
## scaled onto the picture's place on the screen.

const PX := 90.0
const PY := 108.0
const PW := 540.0
const KX := 150.0
const KY := 586.0
const KS := 420.0 / 980.0
const DS := 0.56
const IN := 0.5
const DIP := 0.42
const DOWN := 0.62
const NEXT := 0.08
const RUSH := 0.7
const GOLD := 0.5  # s the name takes to turn gold when it is finished

## tool: [width, height, tip x, tip y, angle, place in the kit x, y] (the design's TL)
const TL := {"city_pen": [565, 69, 556, 18, -3.2, 582, 60], "city_brush": [577, 89, 566, 70, 5.9, 592, 216],
	"airport_pen": [373, 93, 364, 81, 10.0, 936, 95], "airport_red": [373, 69, 364, 10, -6.7, 966, 118],
	"airport_marker": [313, 75, 306, 40, 1.5, 942, 228], "mall_brush": [495, 151, 488, 8, -15.3, 802, 168],
	"winter_light": [493, 59, 482, 19, -2.3, 590, 51], "winter_blue": [456, 61, 447, 24, -1.6, 560, 304],
	"winter_green": [421, 59, 412, 36, 1.7, 548, 114], "winter_yellow": [349, 53, 340, 34, 2.4, 468, 244],
	"winter_red": [543, 57, 534, 22, -1.0, 602, 184], "open_pen": [641, 144, 632, 7, -11.3, 924, 213]}
const FULL := [40.0, 40.0, 560.0, 560.0]
## the passes: layer, tool, the part of the picture it covers, seconds, where it dips first (in the kit's own numbers)
const PASS := {
	"city": [["ln_city", "city_pen", FULL, 1.35], ["m_city", "city_brush", FULL, 1.5, [712, 118]]],
	"airport": [["a1", "airport_pen", FULL, 1.35], ["a2", "airport_red", [222.0, 40.0, 537.0, 531.0], 0.8], ["m_airport", "airport_marker", [90.0, 60.0, 545.0, 545.0], 0.95]],
	"mall": [["ln_mall", "mall_brush", FULL, 1.3, [398, 208]], ["m_mall", "mall_brush", FULL, 1.5, [92, 208]]],
	"winter": [["w1", "winter_light", [105.0, 190.0, 484.0, 534.0], 0.8], ["w2", "winter_blue", [72.0, 50.0, 519.0, 546.0], 1.05],
		["w3", "winter_green", [48.0, 141.0, 540.0, 397.0], 0.75], ["w4", "winter_yellow", [68.0, 141.0, 521.0, 559.0], 0.75],
		["m_winter", "winter_red", [60.0, 40.0, 545.0, 545.0], 1.05]],
	"open_road": [["m_open_road", "open_pen", FULL, 1.9]]}

var id := ""
var plan: Array = []  # [{im, tl, b, dip, same, stay, a, d, e}]
var fin := 0.0
var t := 0.0
var touch := -1.0  # s since a touch (-1: none)
var t_touch := 0.0
var gold := 0.0
var done := false
var pics := {}


func _init(map: String) -> void:
	id = map
	var A: Array = PASS.get(map, [["m_" + map, "open_pen", FULL, 1.9]])
	var tt := 0.15
	for k in A.size():
		var p: Array = A[k]
		var dip: Variant = p[4] if p.size() > 4 else null
		var same: bool = k > 0 and A[k - 1][1] == p[1]
		var a := tt
		var d := a + (IN + DIP if dip != null else IN)
		var e := d + float(p[3])
		var stay: bool = k + 1 < A.size() and A[k + 1][1] == p[1]
		tt = e if stay else e + NEXT
		plan.append({"im": p[0], "tl": p[1], "b": p[2], "dip": dip, "same": same, "stay": stay, "a": a, "d": d, "e": e})
	fin = float(plan[-1]["e"]) + DOWN
	for p: Dictionary in plan:
		_tex(p["im"])
		_tex("t_" + p["tl"])
		_tex("h_" + p["tl"])
	_tex("m_" + map)
	_tex("kit_" + map)
	_tex("rest_" + map)


func _tex(n: String) -> Texture2D:
	if not pics.has(n):
		var f := "res://art/ui/maps/%s.webp" % n
		pics[n] = load(f) if ResourceLoader.exists(f) else null
	return pics[n]


func step(delta: float) -> void:
	if touch >= 0.0:
		touch += delta
	else:
		t += delta
	var finished := touch >= RUSH + 0.25 if touch >= 0.0 else t >= fin + 0.3
	if finished:
		gold = minf(1.0, gold + delta / GOLD)
		if gold >= 1.0:
			done = true


func hurry() -> void:
	if touch < 0.0 and t < fin:
		touch = 0.0
		t_touch = t


static func _seg(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)


static func _ez(u: float) -> float:
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


static func _out(u: float) -> float:
	return 1.0 - pow(1.0 - u, 3.0)


static func _quad(a: Vector2, b: Vector2, c: Vector2, u: float) -> Vector2:
	return (1.0 - u) * (1.0 - u) * a + 2.0 * (1.0 - u) * u * b + u * u * c


## The stroke is a wave: it slows down at each side by itself, as a hand does.
static func _wave(b: Array, u: float) -> Vector2:
	var x0: float = b[0] - 34.0
	var x1: float = b[2] + 34.0
	var y0: float = b[1] - 26.0
	var y1: float = b[3] + 26.0
	var n := maxf(4.0, roundf((y1 - y0) / 100.0))
	var s := u * n * PI
	var c := cos(s)
	return Vector2((x0 + x1) / 2.0 + (x1 - x0) / 2.0 * c, lerpf(y0, y1, u) - c * 22.0 + sin(s * 2.3) * 4.0)


static func _to_page(q: Vector2) -> Vector2:
	return Vector2(PX, PY) + q * PW / 600.0


static func _seat(n: String) -> Vector2:
	return Vector2(KX + float(TL[n][5]) * KS, KY + float(TL[n][6]) * KS)


static func _pot(q: Array) -> Vector2:
	return Vector2(KX + float(q[0]) * KS, KY + float(q[1]) * KS)


## pr: the picture's place on the screen, kr: the kit's (the same layout as the design, scaled).
func draw(ci: CanvasItem, pr: Rect2, _kr: Rect2) -> void:
	var f := pr.size.x / PW
	var base := Transform2D(0.0, Vector2(f, f), 0.0, pr.position - Vector2(PX, PY) * f)
	var hurrying := touch >= 0.0
	var tt := t_touch + 0.13 * (1.0 - exp(-touch / 0.13)) if hurrying else t
	var layers: Array = []  # [name, the wave's points or null (whole), alpha]
	var st := {}
	for k in plan.size():
		var p: Dictionary = plan[k]
		var b: Array = p["b"]
		var u := _seg(tt, p["d"], p["e"])
		var eu := u + sin(u * PI * 2.0) * -0.035
		# the layer it leaves behind
		if u > 0.0:
			if u < 1.0 or tt < float(p["e"]) + 0.2:
				var pts := PackedVector2Array()
				var n := ceili(110.0 * eu)
				for j in n + 1:
					pts.append(_wave(b, minf(eu, j / 110.0)))
				layers.append([p["im"], pts, _seg(tt, p["e"], p["e"] + 0.2) if u >= 1.0 else 0.0])
			elif String(p["im"]).begins_with("m_"):
				layers = [[p["im"], null, 1.0]]
			else:
				layers.append([p["im"], null, 1.0])
		# the tool
		if p["stay"] and tt >= float(plan[k + 1]["a"]):
			continue
		if tt < float(p["a"]):
			continue
		var S := _seat(p["tl"])
		var first := _to_page(_wave(b, 0.0))
		var last := _to_page(_wave(b, 1.0))
		var su: float = p["d"]
		var q := Vector2.ZERO
		var h := 1.0
		var sw := 0.0
		var lay := 0.0
		if tt < su:
			var from := _to_page(_wave(plan[k - 1]["b"], 1.0)) if p["same"] else Vector2(-70, KY + 190)
			if p["dip"] != null:
				var D := _pot(p["dip"])
				var v := _seg(tt, p["a"], p["a"] + IN)
				if v < 1.0:
					q = _quad(from, Vector2(lerpf(from.x, D.x, 0.55), D.y - 150.0), D, _ez(v))
					h = 0.08 + sin(PI * v) * 0.7 if p["same"] else 1.0 - _ez(v) * 0.92
				else:
					var w := _seg(tt, p["a"] + IN, su)
					q = _quad(D, Vector2(lerpf(D.x, first.x, 0.35), lerpf(D.y, first.y, 0.62)), first, _ez(w))
					h = 0.08 + sin(PI * w) * 0.8
			else:
				var v := _ez(_seg(tt, p["a"], su))
				q = _quad(from, Vector2(from.x + 260.0, first.y + 120.0), first, v)
				h = 1.0 - v * 0.92
			sw = -6.0 * sin(PI * _seg(tt, p["a"], su))
		elif tt < float(p["e"]) or p["stay"]:
			q = _to_page(_wave(b, clampf(eu, 0.0, 1.0)))
			var c2 := _wave(b, minf(1.0, eu + 0.004))
			var b2 := _wave(b, maxf(0.0, eu - 0.004))
			h = 0.08
			sw = clampf((c2.x - b2.x) * 0.16, -6.0, 6.0) * minf(1.0, minf(u * 10.0, (1.0 - u) * 10.0))
		else:
			var v := _ez(_seg(tt, p["e"], p["e"] + DOWN))
			lay = v
			q = _quad(last, Vector2(lerpf(last.x, S.x, 0.7), minf(last.y, S.y) - 70.0), S, v)
			h = 0.08 * (1.0 - v) + sin(PI * v) * 0.75
		st[p["tl"]] = {"q": q, "h": h, "s": sw, "lay": lay}
	# the tools, in the order they first come
	var names: Array = []
	for p: Dictionary in plan:
		if not names.has(p["tl"]):
			names.append(p["tl"])
	var late := 0
	var laid: Array = []
	var held: Array = []
	for n: String in names:
		var s: Variant = st.get(n)
		if hurrying:
			if s == null:
				s = {"q": Vector2(-70, KY + 190), "h": 1.0, "s": 0.0, "lay": 0.0}
			if float(s["lay"]) < 1.0:
				var w := 0.045 * late
				late += 1
				var v := _ez(_seg(touch, w, w + RUSH - 0.045 * names.size()))
				var S := _seat(n)
				var q0: Vector2 = s["q"]
				s = {"q": _quad(q0, Vector2(lerpf(q0.x, S.x, 0.6), lerpf(q0.y, S.y, 0.45)), S, v),
					"h": float(s["h"]) * (1.0 - v) + sin(PI * v) * 0.25, "s": float(s["s"]) * (1.0 - v), "lay": lerpf(s["lay"], 1.0, v)}
		if s == null:
			continue
		if float(s["lay"]) >= 1.0:
			laid.append([n, s])
		else:
			held.append([n, s])
	# the picture
	ci.draw_set_transform_matrix(base)
	var pic_r := Rect2(PX, PY, PW, PW)
	for L: Array in layers:
		var tex := _tex(L[0])
		if tex == null:
			continue
		if L[1] == null:
			ci.draw_texture_rect(tex, pic_r, false)
		else:
			_stroke(ci, tex, L[1], 246.0, 0.45)
			_stroke(ci, tex, L[1], 216.0, 1.0)
			if float(L[2]) > 0.0:
				ci.draw_texture_rect(tex, pic_r, false, Color(1, 1, 1, L[2]))
	if hurrying and touch > 0.0:
		var v := _ez(_seg(touch, 0.0, RUSH * 0.85))
		var full := _tex("m_" + id)
		if v >= 1.0:
			ci.draw_texture_rect(full, pic_r, false)
		else:
			var y := lerpf(-260.0, 620.0, v)  # (white above y, fading out over 240)
			for row in range(0, 600, 12):
				var a := clampf((y + 240.0 - row) / 240.0, 0.0, 1.0)
				if a > 0.0:
					ci.draw_texture_rect_region(full, Rect2(PX, PY + row * PW / 600.0, PW, 12.0 * PW / 600.0), Rect2(0, row, 600, 12), Color(1, 1, 1, a))
	# the kit: the rest of it slides in as the first tool goes to work (paint before the brush), or beside the last pencil
	var dips := false
	for p: Dictionary in plan:
		if p["dip"] != null:
			dips = true
	var at := ((float(plan[0]["e"]) - 0.35 if id == "city" else 0.0) if dips else (0.1 if id == "airport" else float(plan[-1]["e"]) - 0.1))
	var v0 := _out(_seg(tt, at, at + 0.5))
	var kv := lerpf(v0, 1.0, _ez(_seg(touch, 0.0, 0.45))) if hurrying else v0
	var kf := _seg(touch, RUSH, RUSH + 0.25) if hurrying else _seg(tt, fin, fin + 0.3)
	var rest := _tex("rest_" + id)
	if kv > 0.0 and rest != null:
		ci.draw_texture_rect(rest, Rect2(KX + (1.0 - kv) * 60.0, KY + (1.0 - kv) * 26.0, 420, 150), false, Color(1, 1, 1, kv))
	if kf < 1.0:
		for L: Array in laid:
			_held(ci, base, L[0], L[1])
	var kit := _tex("kit_" + id)
	if kf > 0.0 and kit != null:
		ci.draw_texture_rect(kit, Rect2(KX, KY, 420, 150), false, Color(1, 1, 1, kf))
	for L: Array in held:
		_held(ci, base, L[0], L[1])
	ci.draw_set_transform(Vector2.ZERO)


## A tool in the hand (or laid down): its shadow under it while it is lifted.
func _held(ci: CanvasItem, base: Transform2D, n: String, s: Dictionary) -> void:
	var T: Array = TL[n]
	var lay: float = s["lay"]
	var H: float = s["h"]
	var r := (1.0 - lay) * (-27.0 - float(T[4])) + float(s["s"])
	var k := lerpf(DS, KS, lay) * (1.0 + 0.05 * H * (1.0 - lay))
	var q: Vector2 = s["q"]
	var tip := Vector2(-float(T[2]), -float(T[3]))
	var sh := _tex("h_" + n)
	if H > 0.02 and sh != null:
		ci.draw_set_transform_matrix(base * Transform2D(deg_to_rad(r), Vector2(k, k), 0.0, q + Vector2(10.0 + 22.0 * H, 12.0 + 26.0 * H)))
		ci.draw_texture(sh, tip, Color(1, 1, 1, 0.2 * minf(1.0, H * 3.0)))
	var tex := _tex("t_" + n)
	if tex != null:
		ci.draw_set_transform_matrix(base * Transform2D(deg_to_rad(r), Vector2(k, k), 0.0, q))
		ci.draw_texture(tex, tip)
	ci.draw_set_transform_matrix(base)


## A layer showing only under a thick stroke along pts (in the picture's own 600 numbers): quads along the line, each
## cut to the picture, with the picture's part as their texture.
func _stroke(ci: CanvasItem, tex: Texture2D, pts: PackedVector2Array, width: float, alpha: float) -> void:
	if pts.size() < 2:
		return
	var sq := PackedVector2Array([Vector2(0, 0), Vector2(600, 0), Vector2(600, 600), Vector2(0, 600)])
	var hw := width / 2.0
	var col := Color(1, 1, 1, alpha)
	var shapes: Array = []
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if a.distance_to(b) < 0.01:
			continue
		var nn := (b - a).normalized().orthogonal() * hw
		var ext := (b - a).normalized() * (hw * 0.25 if alpha >= 1.0 else 0.0)  # (see-through: no overlap, or it shows darker)
		shapes.append(PackedVector2Array([a - ext + nn, b + ext + nn, b + ext - nn, a - ext - nn]))
	# a round end, where the stroke is now
	var e := pts[-1]
	var cap := PackedVector2Array()
	for j in 16:
		cap.append(e + Vector2(cos(j / 16.0 * TAU), sin(j / 16.0 * TAU)) * hw)
	shapes.append(cap)
	for poly: PackedVector2Array in shapes:
		for cut: PackedVector2Array in Geometry2D.intersect_polygons(poly, sq):
			var page := PackedVector2Array()
			var uv := PackedVector2Array()
			for q in cut:
				page.append(Vector2(PX, PY) + q * PW / 600.0)
				uv.append(q / 600.0)
			if Geometry2D.triangulate_polygon(page).is_empty():
				continue
			ci.draw_polygon(page, PackedColorArray([col]), uv, tex)
