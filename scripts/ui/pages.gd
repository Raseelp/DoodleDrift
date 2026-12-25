extends RefCounted
## The pieces the pages drawn after the user test share (docs/redesign-plan.md, phase 2): the weather windows, the paper bits
## thrown up at a win, the bar of the next map, the yellow banner that grows into the page of a run you won, that page, the
## page of a run you lost, and the finish of a race in small. Numbers are the drawings' (720 x 1600): a page is laid out from
## the top of the screen's safe part, what is at its foot from the bottom, and on a wider screen it stands in the middle.

const Ladder = preload("res://scripts/ladder.gd")
const DIM_PAPER := Color("d9d3c5")  # cuts still to come, on paper
const DIM_GOLD := Color("b98a1c")  # and on gold
const LIGHT_RED := Color("ff8a6e")
const RAY := Color("f3c95a")
const PRESSED := Color("a3260f")  # a red button under a finger
const NAMES := {"city": "The city", "airport": "The airport", "mall": "The parking lot", "winter": "The winter village"}
const PLACES := {"city": "the city", "airport": "the airport", "mall": "the parking lot", "winter": "the winter village"}

static var base := Transform2D.IDENTITY  # where the page's own (0, 0) is


# ---------------------------------------------------------------- laying it out

static func seg(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


## The page on this screen: m, how much wider each side is than the 720 of the drawing; d, how much lower than 1600; w, h.
static func sheet(ci: CanvasItem) -> Dictionary:
	var v := ci.get_viewport_rect().size
	var top := Lino.safe_top(ci)
	var m := maxf(0.0, (v.x - 720.0) * 0.5)
	base = Transform2D(0.0, Vector2(m, top))
	ci.draw_set_transform_matrix(base)
	return {"m": m, "top": top, "d": 1600.0 - (v.y - top - Lino.safe_bottom(ci)), "w": v.x, "h": v.y}


static func done(ci: CanvasItem) -> void:
	base = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(base)


## Drawn from here on about c, turned and scaled.
static func put(ci: CanvasItem, c: Vector2, k := 1.0, turn := 0.0) -> void:
	ci.draw_set_transform_matrix(base * Transform2D(turn, Vector2(k, k), 0.0, c))


## Scaled about c, everything keeping its own numbers.
static func about(ci: CanvasItem, c: Vector2, k: float) -> void:
	ci.draw_set_transform_matrix(base * Transform2D(0.0, Vector2(k, k), 0.0, c * (1.0 - k)))


static func back(ci: CanvasItem) -> void:
	ci.draw_set_transform_matrix(base)


static func on_screen(r: Rect2) -> Rect2:
	return Rect2(r.position + base.origin, r.size)


# ---------------------------------------------------------------- weather windows

static func _cut(r: Rect2, col: Color, to: PackedVector2Array, ci: CanvasItem) -> void:
	_poly(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), col, to)


## A shape, cut off at the window's edge.
static func _poly(ci: CanvasItem, p: PackedVector2Array, col: Color, inside: PackedVector2Array) -> void:
	for q in Geometry2D.intersect_polygons(p, inside):
		if q.size() >= 3 and not Geometry2D.triangulate_polygon(q).is_empty():
			ci.draw_colored_polygon(q, col)


static func _round(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r, col, true, -1.0, true)


## A crescent.
static func _moon(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 25:  # its round back, from the top the long way to the right-hand tip
		p.append(c + Vector2.from_angle(lerpf(deg_to_rad(-96.0), deg_to_rad(-339.0), i / 24.0)) * r)
	var a := p[p.size() - 1]
	var b := p[0]
	var mid := (a + b) * 0.5
	var half := a.distance_to(b) * 0.5
	var r2 := maxf(r * 0.86, half + 0.01)
	var o := mid + (a - b).orthogonal().normalized() * sqrt(maxf(0.0, r2 * r2 - half * half))
	if o.distance_to(c) > (mid * 2.0 - o).distance_to(c):
		pass  # (the hollow's middle lies away from the back)
	else:
		o = mid * 2.0 - o
	var a0 := (a - o).angle()
	var turn := wrapf((b - o).angle() - a0, -PI, PI)
	for i in range(1, 16):
		p.append(o + Vector2.from_angle(a0 + turn * i / 16.0) * r2)
	if not Geometry2D.triangulate_polygon(p).is_empty():
		ci.draw_colored_polygon(p, col)


static func _cloud(ci: CanvasItem, c: Vector2, k: float, col: Color) -> void:
	_round(ci, c + Vector2(24, -3) * k, 13.0 * k, col)
	_round(ci, c + Vector2(6, -12) * k, 19.0 * k, col)
	_round(ci, c + Vector2(-23, -5) * k, 15.5 * k, col)
	ci.draw_rect(Rect2(c + Vector2(-24, -8) * k, Vector2(48, 18) * k), col)


static func _drops(ci: CanvasItem, c: Vector2, k: float, col: Color) -> void:
	for i in 3:
		var x := (-16.0 + i * 16.0) * k
		var y := (4.0 if i % 2 else 0.0) * k
		ci.draw_line(c + Vector2(x, y), c + Vector2(x - 5.0 * k, y + 14.0 * k), col, 4.0 * k, true)


static func _bolt(ci: CanvasItem, c: Vector2, k: float) -> void:
	var p := PackedVector2Array()
	for q: Vector2 in [Vector2(4, -16), Vector2(-10, 4), Vector2(-1, 4), Vector2(-6, 20), Vector2(11, -3), Vector2(2, -3), Vector2(9, -16)]:
		p.append(c + q * k)
	ci.draw_colored_polygon(p, Lino.GOLD)


static func _flakes(ci: CanvasItem, c: Vector2, k: float) -> void:
	for i in 3:
		var q := c + Vector2([-20.0, 1.0, 22.0][i], 15.0 if i % 2 else 3.0) * k
		for j in 3:
			var a := Vector2.from_angle(j * 1.047 + 0.5) * 8.0 * k
			ci.draw_line(q - a, q + a, Lino.PAPER, 2.9 * k, true)


## A small window with the sky a race is driven under. sun: the day; moon: the night; storm: evening into a night of rain
## (snow: of snow); dusk, wet, wild: the three laps of that (snowy, snownight: in the village). off: pale, still shut.
static func window(ci: CanvasItem, kind: String, r: Rect2, off := false, line := Lino.INK) -> void:
	var sh: Array = Lino._shape(r.size.x, r.size.y, 2, 0)
	var e: PackedVector2Array = Transform2D(0.0, r.position) * (sh[0] as PackedVector2Array)
	var c := r.get_center()
	var u := minf(r.size.x, r.size.y) / 100.0
	var sky := func(col: String) -> void: ci.draw_colored_polygon(e, Color(col))
	match kind:
		"sun":
			sky.call("a9cde0")
			for i in 8:
				var a := Vector2.from_angle(i * TAU / 8.0) * 19.0 * u
				ci.draw_line(c + a * 1.32, c + a * 1.72, Lino.GOLD, 4.9 * u, true)
			_round(ci, c, 19.0 * u, Lino.GOLD)
		"moon":
			sky.call("2b355c")
			_moon(ci, c, 25.0 * u, Color("f3e3a8"))
			for q: Vector2 in [Vector2(-32, -26), Vector2(30, -32), Vector2(34, 20), Vector2(-30, 28)]:
				_round(ci, c + q * u, 2.6 * u, Lino.PAPER)
		"storm", "snow":
			sky.call("2b355c")
			_poly(ci, PackedVector2Array([r.position - Vector2(6, 6), r.position + Vector2(r.size.x * 0.62, -6), r.position + Vector2(r.size.x * 0.38, r.size.y + 6), r.position + Vector2(-6, r.size.y + 6)]), Color("e79a5c"), e)
			_round(ci, c + Vector2(-27, -19) * u, 12.0 * u, Color("ffe08a"))
			_moon(ci, c + Vector2(30, -20) * u, 13.0 * u, Color("f3e3a8"))
			_cloud(ci, c + Vector2(0, 10) * u, 0.86 * u, Lino.PAPER)
			if kind == "storm":
				_drops(ci, c + Vector2(-6, 25) * u, 0.9 * u, Lino.PAPER)
				_bolt(ci, c + Vector2(20, 29) * u, 0.8 * u)
			else:
				_flakes(ci, c + Vector2(0, 26) * u, u)
		"dusk":
			sky.call("e79a5c")
			_round(ci, c + Vector2(0, 6) * u, 20.0 * u, Color("ffe08a"))
			_cut(Rect2(r.position.x - 6, c.y + 18.0 * u, r.size.x + 12, r.size.y), Color("8c4a3c"), e, ci)
		"wet":
			sky.call("5d5a7c")
			_cloud(ci, c + Vector2(0, -6) * u, 1.15 * u, Lino.PAPER)
			_drops(ci, c + Vector2(0, 16) * u, 1.15 * u, Lino.PAPER)
		"wild":
			sky.call("222a4c")
			_cloud(ci, c + Vector2(0, -10) * u, 1.15 * u, Lino.PALE)
			_drops(ci, c + Vector2(-14, 12) * u, 1.1 * u, Lino.PAPER)
			_bolt(ci, c + Vector2(18, 20) * u, 1.15 * u)
		"snowy":
			sky.call("7f8bb0")
			_cloud(ci, c + Vector2(0, -12) * u, 1.15 * u, Lino.PAPER)
			_flakes(ci, c + Vector2(0, 19) * u, 1.25 * u)
		"snownight":
			sky.call("222a4c")
			_moon(ci, c + Vector2(34, -20) * u, 15.0 * u, Color("f3e3a8"))
			_cloud(ci, c + Vector2(-4, -8) * u, 1.1 * u, Lino.PALE)
			_flakes(ci, c + Vector2(0, 22) * u, 1.25 * u)
	if off:
		ci.draw_colored_polygon(e, Color("e9e3d5", 0.5))
	var ring := e.duplicate()
	ring.append(e[0])
	ci.draw_polyline(ring, line, 4.0, true)


## The sky of each way to play a map.
static func sky_of(mode: String) -> String:
	if mode.ends_with("_duel"):
		return "moon"
	if mode.ends_with("_knockout"):
		return "snow" if mode.begins_with("winter") else "storm"
	return "sun"


# ---------------------------------------------------------------- paper bits

## Thrown up at a win: quick at first, then slow, and they go on drifting down until the next page is there.
static func burst(ci: CanvasItem, a: float, s: int, c: Vector2, w: float, h: float, n := 38, fade := 0.0, seen := 1.0) -> void:
	if a <= 0.0:
		return
	var al := seen * (1.0 if fade <= 0.0 else 1.0 - seg(a, fade, fade + 1.4))
	if al <= 0.0:
		return
	var e := 1.0 - exp(-5.0 * a)
	var cut := _bits(s, n)
	var pts := PackedVector2Array()
	for b: Array in cut[0]:
		var g: float = b[1]
		var d: float = b[2]
		var y := c.y + sin(g) * h * d * e + (30.0 * a + 15.0 * a * a) * float(b[6])
		if y > 1700.0:
			pts.append_array(NO_BIT)
			continue
		pts.append_array(Transform2D(deg_to_rad(float(b[5]) + float(b[4]) * (150.0 * e + 38.0 * a)), Vector2(c.x + cos(g) * w * d * e + sin(a * 1.5 + float(b[3])) * 12.0 * (a / (a + 1.0)), y)) * (b[0] as PackedVector2Array))
	var cols: PackedColorArray = cut[2]
	if al < 1.0:
		cols = cols.duplicate()
		for i in cols.size():
			cols[i].a *= al
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), cut[1], pts, cols)


static var _cut_bits := {}
static var NO_BIT := _none()


static func _none() -> PackedVector2Array:
	var p := PackedVector2Array()
	p.resize(20)
	return p


## The paper bits of a burst, cut once and kept: [each one's points about its own middle and how it flies], the triangles, the
## colours. They all go to the screen as one drawing; each bit and its edge line were a drawing of their own, some 80 a burst.
## A bit: its 4 corners, then its edge line as the engine draws one 2 px wide with soft edges (at each corner: soft, full, full, soft).
static func _bits(s: int, n: int) -> Array:
	var key := Vector2i(s, n)
	if _cut_bits.has(key):
		return _cut_bits[key]
	var r := Lino.Rnd.new(s)
	var paper := [Lino.RED, Lino.GOLD, Lino.INK, Lino.RED, Lino.GOLD]
	var all := []
	var idx := PackedInt32Array()
	var cols := PackedColorArray()
	for i in n:
		var g := r.f() * TAU
		var d := 0.5 + r.f() * 0.62
		var l := 13.0 + r.f() * 22.0
		var t := 5.0 + r.f() * 7.0
		var ph := r.f() * TAU
		var sp := (r.f() - 0.5) * 2.0
		var r0 := r.f() * 180.0
		var v := 0.7 + r.f() * 0.6
		var q := PackedVector2Array([Vector2(-l, -t * 0.3), Vector2(l * 0.2, -t), Vector2(l, t * 0.2), Vector2(-l * 0.3, t)])
		var p := q.duplicate()
		var k: Color = paper[i % 5]
		var line: Color = Lino.PAPER if k == Lino.INK else Lino.INK
		var o := i * 20
		cols.append_array([k, k, k, k])
		idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
		for j in 4:
			var to := (q[(j + 1) % 4] - q[j]).normalized()
			var was := (q[j] - q[(j + 3) % 4]).normalized()
			var mid := (was - to).normalized()
			var off := mid * clampf(1.0 / sin(mid.angle_to(was)), -3.0, 3.0)
			p.append_array([q[j] + off * 1.75, q[j] + off * 0.5, q[j] - off * 0.5, q[j] - off * 1.75])
			cols.append_array([Color(line, 0.0), line, line, Color(line, 0.0)])
		for from: int in [1, 0, 2]:  # (the line, then its soft edges)
			for j in 4:
				var x := o + 4 + j * 4 + from
				var y := o + 4 + (j + 1) % 4 * 4 + from
				idx.append_array([x, x + 1, y + 1, x, y + 1, y] if from == 0 else [x, x + 1, y, x + 1, y, y + 1])
		all.append([p, g, d, ph, sp, r0, v])
	_cut_bits[key] = [all, idx, cols]
	return _cut_bits[key]


# ---------------------------------------------------------------- the bar of the next map

## The next map still shut, and how far its points are: {map, a (before this run), b, g}. {} once every map is open.
static func bar_of(cfg: ConfigFile, before: int) -> Dictionary:
	for map: String in Ladder.ORDER:
		if not Ladder.is_open(cfg, map):
			var far := Ladder.toward(cfg, map)
			return {"map": map, "a": mini(before, far.x), "b": far.x, "g": far.y}
	return paint_bar(cfg, before)


const Looks = preload("res://scripts/looks.gd")


## Every map open: the cheapest thing there is to buy for the car you drive, filled by the points left to spend ({}: it has all).
static func paint_bar(cfg: ConfigFile, before: int) -> Dictionary:
	var car := String(cfg.get_value("dev", "car", Ladder.Vehicles.STARTER))
	var it := Looks.next(cfg, car) if Looks.ON and Looks.BODY.has(car) else []
	if it.is_empty():
		return {}
	var left := Looks.left(cfg)
	var price := int(it[3])
	var made := maxi(0, int(cfg.get_value("points", "earned", 0)) - before)
	return {"buy": [car, it[0], it[1]], "n": "%s %s" % [it[1], it[0]], "c": it[2], "a": clampi(left - made, 0, price), "b": mini(left, price), "g": price}


## The bar of the run just ended. When its points opened a map ([news] in the save says so until its page was shown), that
## map's, filled ("opens"), and not `won`, which the run's own page is about.
static func run_bar(cfg: ConfigFile, before: int, won := "") -> Dictionary:
	for map: String in Ladder.due(cfg, "open"):
		if Ladder.GOAL.has(map) and map != won:
			var far := Ladder.toward(cfg, map)
			if far.x >= far.y:
				return {"map": map, "a": mini(before, far.y), "b": far.y, "g": far.y, "opens": true}
	return bar_of(cfg, before)


## What the red button of a page that gives no prize leads to: the first thing not done yet. This map's duel, its
## elimination, the next open map, a harder target (its paint is won once for each car), or the same again.
static func next_thing(cfg: ConfigFile, map: String, car: String) -> Dictionary:
	var from := maxi(0, Ladder.ORDER.find(map))
	for i in Ladder.ORDER.size():
		var m: String = Ladder.ORDER[(from + i) % Ladder.ORDER.size()]
		if not Ladder.is_open(cfg, m):
			continue
		var duel: bool = not Ladder.Vehicles.won(cfg, Ladder.PRIZE[m])
		var knock := int(cfg.get_value("knockout", m, 9)) > Ladder.THROUGH
		if i > 0:
			if duel or knock or not Ladder.reached(cfg, m):
				return {"word": PLACES[m], "to": {"map": m}}
		elif duel and Ladder.is_open(cfg, m + "_duel"):
			return {"word": "duel", "to": {"race": m + "_duel"}}
		elif knock and Ladder.is_open(cfg, m + "_knockout"):
			return {"word": "elimination", "to": {"race": m + "_knockout"}}
	if not Ladder.skin(cfg, car):
		for m: String in Ladder.ORDER:
			if Ladder.is_open(cfg, m) and Ladder.reached(cfg, m):
				return {"word": "hard targets", "to": {"map": m, "arrive": "hard"}}
	return {"word": "again", "to": {"again": true}}


## y: its top; it fills from `at` on.
static func next_bar(ci: CanvasItem, y: float, t: float, o: Dictionary, at: float, al := 1.0) -> void:
	var v := lerpf(o["a"], o["b"], Lino.ss(0.0, 1.0, seg(t, at, at + 1.1)))
	var goal := "/ " + Lino.thousands(int(o["g"]))
	if o.has("buy"):
		Lino.block(ci, Rect2(28, y + 2, 38, 38), Color(o["c"], al), 4, {"n": 0, "line": Color(Lino.INK, al), "lw": 3.0})
		Lino.text(ci, ("buy " if v >= float(o["g"]) else "") + String(o["n"]), Vector2(78, y + 34), 38, Color(Lino.INK, al))
	else:
		Lino.icon(ci, "lock", Vector2(52, y + 22), 0.62, Color(Lino.INK, al))
		Lino.text(ci, NAMES[o["map"]], Vector2(78, y + 34), 38, Color(Lino.INK, al))
	Lino.text(ci, goal, Vector2(694, y + 33), 30, Color(Lino.MUT, al), 1)
	Lino.text(ci, Lino.thousands(int(v)), Vector2(694 - Lino.width(" " + goal, 30), y + 34), 38, Color(Lino.INK, al), 1)
	Lino.cuts(ci, 26, y + 54, 668, 24, 26, 26.0 * clampf(v / maxf(1.0, o["g"]), 0.0, 1.0), Color(Lino.GOLD, al), Color(DIM_PAPER, al))


# ---------------------------------------------------------------- a run you won

const EDGE := [-14.0, 4.0, -10.0, 8.0, -6.0]  # the gold's lower edge, from right to left
const GROW := 0.8  # s the banner takes to grow into the page


static func _rays(ci: CanvasItem, c: Vector2, t: float, al := 1.0, inside := PackedVector2Array()) -> void:
	var pts := PackedVector2Array()  # (all fourteen in one drawing)
	var idx := PackedInt32Array()
	for i in 14:
		var g := i * TAU / 14.0 + t * 0.07
		var p := PackedVector2Array([c, c + Vector2.from_angle(g - 0.12) * 1300.0, c + Vector2.from_angle(g + 0.12) * 1300.0])
		if inside.is_empty():
			idx.append_array([pts.size(), pts.size() + 1, pts.size() + 2])
			pts.append_array(p)
			continue
		for q in Geometry2D.intersect_polygons(p, inside):
			for k in Geometry2D.triangulate_polygon(q):
				idx.append(pts.size() + k)
			pts.append_array(q)
	if idx.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, PackedColorArray([Color(RAY, al)]))


## Where things stand on the page of a run you won: only the picture (and the big result) gives way on a lower screen.
static func _win_at(s: Dictionary, o: Dictionary) -> Dictionary:
	var d: float = s["d"]
	var k := clampf(d / 320.0, 0.0, 1.3)
	var low: float = o.get("y", 980.0)
	var Y := low - d
	var cy: float = o.get("cy", 640.0)
	if d > 0.0:
		cy = lerpf(cy, (232.0 + Y) * 0.5 + 18.0, minf(1.0, k))
	else:
		cy -= d * 0.5
	return {"Y": Y, "cy": cy, "hk": lerpf(1.0, 0.62, k), "z": lerpf(176.0, 124.0, minf(k, 1.0)), "by": lerpf(236.0, 194.0, minf(k, 1.0)), "sy": lerpf(290.0, 240.0, minf(k, 1.0)) + float(o.get("sub_y", 0.0))}


static func _lower(Y: float, m: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(720.0 + m, Y + EDGE[0]), Vector2(540, Y + EDGE[1]), Vector2(330, Y + EDGE[2]), Vector2(140, Y + EDGE[3]), Vector2(-m, Y + EDGE[4])])


## The page. o: tag, big, sub, hero (called with the canvas and t: its picture, drawn about (360, 640)), name, get, name_at,
## y, cy, bar ({}: none), bar_at, word (on the red button). taps gets [Rect2 on the screen, what].
static func win(ci: CanvasItem, t: float, o: Dictionary, taps: Array, tap: Variant = null) -> void:
	var s := sheet(ci)
	var m: float = s["m"]
	var d: float = s["d"]
	var w := _win_at(s, o)
	var Y: float = w["Y"]
	ci.draw_rect(Rect2(-m, -s["top"], s["w"], Y + 40.0 + s["top"]), Lino.GOLD)
	_rays(ci, Vector2(360, w["cy"]), t)
	var paper := _lower(Y, m)
	paper.append(Vector2(-m, 1720.0 - d + 200.0))
	paper.append(Vector2(720.0 + m, 1720.0 - d + 200.0))
	ci.draw_colored_polygon(paper, Lino.PAPER)
	Lino.cap(ci, o["tag"], Vector2(40 - m, 76), 30, Lino.INK)
	Lino.icon(ci, "gear", Vector2(664 + m, 66), 1.2, Lino.INK)
	taps.append([on_screen(Rect2(604 + m, 6, 116, 120)), "settings"])
	Lino.text(ci, o["big"], Vector2(36 - m, w["by"]), Lino.fit(o["big"], w["z"], 640.0), Lino.INK)
	Lino.cap(ci, o["sub"], Vector2(42 - m, w["sy"]), 36, Lino.INK)
	var keep := base
	var hk: float = w["hk"]
	base = base * Transform2D(0.0, Vector2(hk, hk), 0.0, Vector2(360.0 * (1.0 - hk), float(w["cy"]) - float(o.get("cy", 640.0)) * hk))
	back(ci)
	(o["hero"] as Callable).call(ci, t)
	base = keep
	back(ci)
	var na: float = o.get("name_at", 0.6)
	if t > na:
		about(ci, Vector2(360, Y + 90.0), Lino.pop(t - na, 0.2))
		Lino.text(ci, o["name"], Vector2(360, Y + 140.0), Lino.fit(o["name"], 138.0, 640.0), Lino.INK, 0)
		back(ci)
		taps.append([on_screen(Rect2(20, float(w["sy"]) + 20.0, 680, Y - float(w["sy"]) + 180.0)), "hero"])
	if t > na + 0.25:
		Lino.cap(ci, o["get"], Vector2(360, Y + 198.0), 44, Lino.INK, 0)
	var bar: Dictionary = o.get("bar", {})
	if t > 1.4 and not bar.is_empty():
		next_bar(ci, 1294.0 - d, t, bar, o.get("bar_at", 1.8), seg(t, 1.4, 1.7))
		taps.append([on_screen(Rect2(20, 1284.0 - d, 680, 100)), "bar"])
	if t > 1.7:
		var e := 60.0 * (1.0 - Lino.out3(seg(t, 1.7, 1.95))) - d
		_foot(ci, e, o["word"], Lino.RED, "next", taps, tap)
	done(ci)


## Home, and one button beside it.
static func _foot(ci: CanvasItem, e: float, word: String, col: Color, what: String, taps: Array, tap: Variant) -> void:
	var home := Rect2(26, 1440.0 + e, 150, 124)
	var go := Rect2(196, 1440.0 + e, 498, 124)
	Lino.block(ci, home, Lino.INK, 6, {"n": 3})
	Lino.icon(ci, "home", home.get_center(), 1.7, Lino.PAPER)
	var down: bool = tap != null and tap.holds(on_screen(go))
	Lino.button(ci, go, word, {"c": (PRESSED if col == Lino.RED else Lino.DIM) if down else col, "z": 76.0, "s": 4})
	taps.append([on_screen(home), "home"])
	taps.append([on_screen(go), what])


## The yellow banner over the line, and how that same banner grows into the page: its edges run out to the screen's, the
## result slides to its place, the paper comes up from below. o as win's, and: a (when it begins to grow), art (drawn in it,
## called with the canvas, its time and how solid), cuts (its bar is full), line2 (the words in it), card [left, right].
static func banner(ci: CanvasItem, t: float, o: Dictionary, k := 1.0) -> void:
	var s := sheet(ci)
	var at: float = o["a"]
	var m := Lino.ss(0.0, 1.0, seg(t, at, at + GROW))
	var side: float = s["m"]
	var w := _win_at(s, o)
	var f := 1.0 - seg(t, at, at + 0.25)
	var big: String = o["big"]
	var z0 := Lino.fit(big, 150.0, 560.0)
	var z := lerpf(z0, Lino.fit(big, w["z"], 640.0), m)
	var art: bool = o.has("art")
	var H := 376.0 if art else 330.0
	if k != 1.0:
		about(ci, Vector2(360, 450), k)
	if m > 0.0:
		var from := [Vector2(668, 300.0 + H), Vector2(540, 302.0 + H), Vector2(330, 298.0 + H), Vector2(140, 303.0 + H), Vector2(52, 299.0 + H)]
		var to := _lower(w["Y"], side)
		var p := PackedVector2Array([Vector2(52, 300).lerp(Vector2(-side, -s["top"]), m), Vector2(668, 300).lerp(Vector2(720.0 + side, -s["top"]), m)])
		for i in 5:
			p.append((from[i] as Vector2).lerp(to[i], m))
		var up := lerpf(1640.0 - float(s["d"]), float(w["Y"]) - 20.0, m)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-side, up + 8), Vector2(150, up - 10), Vector2(340, up + 9), Vector2(560, up - 8), Vector2(720.0 + side, up + 6),
			Vector2(720.0 + side, 2000), Vector2(-side, 2000)]), Lino.PAPER)
		ci.draw_colored_polygon(p, Lino.GOLD)
		_rays(ci, Vector2(360, w["cy"]), t - at - GROW, m, p)
	else:
		Lino.block(ci, Rect2(52, 300, 616, H), Lino.GOLD, 5)
	Lino.text(ci, big, Vector2(lerpf(360.0 - Lino.width(big, z0) * 0.5, 36.0 - side, m), lerpf(440.0, w["by"], m)), z, Lino.INK)
	if f > 0.0:
		if art:
			(o["art"] as Callable).call(ci, t - 0.5, f)
		else:
			Lino.cuts(ci, 80, 466, 560, 34, 20, 20.0, Color(Lino.INK, f), Color(DIM_GOLD, f))
		Lino.text(ci, o.get("line2", o["sub"]), Vector2(360, 624.0 if art else 562.0), 50.0 if art else 54.0, Color(Lino.INK, f), 0)
		if o.has("card") and t > 1.0:
			card(ci, 696.0, o["card"][0], o["card"][1], f * seg(t, 1.0, 1.15))
	if m > 0.93:
		var al := seg(m, 0.93, 1.0)
		Lino.cap(ci, o["sub"], Vector2(42 - side, w["sy"]), 36, Color(Lino.INK, al))
		Lino.cap(ci, o["tag"], Vector2(40 - side, 76), 30, Color(Lino.INK, al))
		Lino.icon(ci, "gear", Vector2(664 + side, 66), 1.2, Color(Lino.INK, al))
	done(ci)


## What is on the road once a run is won: the paper bits, and the banner (o as banner's; burst [when it begins, its middle's
## height, its height]; line [seconds left, their points]: the white card of the line's own block, going as the banner grows).
static func over_line(ci: CanvasItem, t: float, o: Dictionary) -> void:
	sheet(ci)
	var b: Array = o["burst"]
	burst(ci, t - float(b[0]), 9, Vector2(360, b[1]), 400, b[2], 40)
	done(ci)
	if t > 0.5:
		banner(ci, t, o, Lino.pop(t - 0.5, 0.18, 0.2) if o.has("art") else 1.0)
	if o.get("first", false):  # (1st: more paper, over the banner too)
		sheet(ci)
		burst(ci, t - 0.85, 21, Vector2(360, 470), 430, 290, 46)
		done(ci)
	if o.has("line") and int(o["line"][0]) > 0:
		sheet(ci)
		card(ci, 650.0, "%d s left" % int(o["line"][0]), "+" + Lino.thousands(o["line"][1]), 1.0 - seg(t, o["a"], float(o["a"]) + 0.2))
		done(ci)


## 3, 2, 1, each standing `each` s, and "go".
static func count(ci: CanvasItem, t: float, each: float) -> void:
	var left := 3 - int(t / each)
	if left < 1:
		return
	sheet(ci)
	about(ci, Vector2(360, 351), Lino.pop(fposmod(t, each), 0.14, 0.35))
	Lino.block(ci, Rect2(250, 236, 220, 230), Lino.INK, 6)
	Lino.text(ci, str(left), Vector2(360, 434), 234, Lino.PAPER, 0)
	back(ci)
	Lino.cuts(ci, 250, 480, 220, 26, 3, 4.0 - left, Lino.RED, Lino.INK)
	done(ci)


static func go(ci: CanvasItem, t: float) -> void:
	var a := 1.0 - smoothstep(0.5, 0.8, t)
	if a <= 0.0:
		return
	sheet(ci)
	about(ci, Vector2(360, 351), Lino.pop(t, 0.14, 0.3))
	Lino.block(ci, Rect2(160, 236, 400, 230), Color(Lino.RED, a), 6)
	Lino.text(ci, "go", Vector2(360, 424), 216, Color(Lino.PAPER, a), 0)
	done(ci)


## The white card under the banner: what for, and how much.
static func card(ci: CanvasItem, y: float, left: String, right: String, al := 1.0) -> void:
	if al <= 0.0:
		return
	Lino.block(ci, Rect2(150, y, 420, 84), Color(Lino.PAPER, al), 6, {"line": Color(Lino.INK, al), "n": 0})
	Lino.text(ci, left, Vector2(172, y + 58.0), Lino.fit(left, 46.0, 210.0), Color(Lino.INK, al))
	Lino.text(ci, right, Vector2(548, y + 58.0), 46, Color(Lino.RED, al), 1)


## Over the line: the seconds left turn into points while you look, then the total against the target. al: it goes again.
static func line_card(ci: CanvasItem, t: float, total: int, left: int, bonus: int, goal: int, al := 1.0) -> void:
	sheet(ci)
	var u := Lino.ss(0.0, 1.0, seg(t, 1.0, 1.9)) if bonus > 0 else 1.0
	var tot := int(total - bonus + bonus * u)
	var hit := total >= goal and u >= 1.0
	if hit:
		burst(ci, t - (1.9 if bonus > 0 else 0.1), 9, Vector2(360, 470), 400, 270, 40, 0.0, al)
	about(ci, Vector2(360, 450), Lino.pop(t, 0.18, 0.25))
	Lino.block(ci, Rect2(52, 300, 616, 330.0 if hit else 300.0), Color(Lino.GOLD if hit else Lino.INK, al), 5)
	var ts := Lino.thousands(tot)
	Lino.text(ci, ts, Vector2(360, 440), Lino.fit(ts, 150.0, 560.0), Color(Lino.INK if hit else Lino.PAPER, al), 0)
	Lino.cuts(ci, 80, 466, 560, 34, 20, 20.0 * minf(1.0, float(tot) / goal), Color(Lino.INK if hit else Lino.GOLD, al), Color(DIM_GOLD if hit else Lino.DIM, al))
	if t > 0.7 and hit:
		Lino.text(ci, "target reached", Vector2(360, 562), 54, Color(Lino.INK, al), 0)
	elif t > 0.7:
		Lino.cap(ci, "target " + Lino.thousands(goal), Vector2(80, 550), 34, Color(Lino.PALE, al))
		if total < goal:
			Lino.text(ci, Lino.thousands(goal - total) + " to go", Vector2(640, 552), 44, Color(Lino.GOLD, al * seg(t, 1.9, 2.1)), 1)
	back(ci)
	if bonus > 0:
		card(ci, 650.0 if hit else 620.0, "%d s left" % left, "+" + Lino.thousands(bonus), al * seg(t, 0.7, 0.85))
	done(ci)


# ---------------------------------------------------------------- how a race ended, in the banner

static func _car(ci: CanvasItem, id: String, at: Vector2, w: float, al: float, yours := false) -> void:
	var tex := Lino.my_top(id) if yours else Lino.top_pic(id)
	if tex != null:
		ci.draw_set_transform_matrix(base * Transform2D(PI * 0.5, Vector2.ONE * w / tex.get_width(), 0.0, at))
		ci.draw_texture(tex, -tex.get_size() * 0.5, Color(1, 1, 1, al))
		back(ci)


## The finish of a duel: a strip of road, yours over the line first, the other as far behind as it was.
static func art_duel(ci: CanvasItem, t: float, al: float, mine: String, theirs: String, gap: float) -> void:
	var e := 512.0
	var a := lerpf(20.0, e + 76.0, Lino.out3(seg(t, 0.15, 1.15)))
	var b := lerpf(-60.0, e - clampf(gap * 100.0, 62.0, 370.0), Lino.out3(seg(t, 0.2, 1.7)))
	var line := Color("5b5850", al)
	Lino.block(ci, Rect2(80, 468, 560, 96), Color(Lino.INK, al), 3, {"n": 0})
	for i in 12:
		ci.draw_rect(Rect2(94 + i * 46, 514, 24, 4), Color("8f8b80", al))
	for i in 8:
		for j in 2:
			ci.draw_rect(Rect2(e + j * 13, 468 + i * 12, 13, 12), Color(Lino.PAPER if (i + j) % 2 else Lino.INK, al))
	for c: Array in [[b, 538.0, theirs, false], [a, 494.0, mine, true]]:
		for d: float in [-9.0, 9.0]:
			var x := 84.0
			while x < float(c[0]) - 38.0:
				ci.draw_line(Vector2(x, c[1] + d), Vector2(minf(x + 9.0, float(c[0]) - 34.0), c[1] + d), line, 4.0)
				x += 14.0
		var in_ := clampf((float(c[0]) - 100.0) / 40.0, 0.0, 1.0)  # (it comes in over the strip's left end, not from outside it)
		if in_ > 0.0:
			_car(ci, c[2], Vector2(c[0], c[1]), 116.0, al * in_, c[3])


## An elimination: the five in the order they finished, yours on red, those that went out crossed off. out: when each cross
## comes, the last one's first. y: the row's middle; grey: over the stopped picture of a run you lost.
static func art_elim(ci: CanvasItem, t: float, al: float, order: Array, mine: int, out: Array, y := 516.0, grey := false) -> void:
	for i in order.size():
		var at0 := 0.2 + i * 0.08
		if t < at0:
			continue
		var from_end := order.size() - 1 - i
		var gone: bool = from_end < out.size() and t > float(out[from_end])
		var keep := base
		base = base * Transform2D(0.0, Vector2.ONE * Lino.pop(t - at0, 0.14, 0.2), 0.0, Vector2(136 + i * 112, y))
		back(ci)
		Lino.block(ci, Rect2(-52, -46, 104, 92), Color(Lino.RED if i == mine else (Color("a9a59c" if grey else "c9971f") if gone else Lino.PAPER), al), 10 + i, {"line": Color(Lino.INK, al), "lw": 4.0, "n": 0})
		_car(ci, order[i], Vector2.ZERO, 108.0, al * (0.5 if gone else 1.0), i == mine)
		base = keep
		back(ci)
		if gone:
			put(ci, Vector2(136 + i * 112, y), Lino.pop(t - float(out[from_end]), 0.14))
			ci.draw_line(Vector2(-32, -28), Vector2(32, 28), Color(Lino.INK, al), 10.0, true)
			ci.draw_line(Vector2(32, -28), Vector2(-32, 28), Color(Lino.INK, al), 10.0, true)
			back(ci)


# ---------------------------------------------------------------- what you got, each its own little show

static func hero_car(ci: CanvasItem, t: float, id: String) -> void:
	if t < 0.5:
		return
	burst(ci, t - 0.55, 5, Vector2(360, 640), 440, 360, 40, 2.0)
	var pic := Lino.car_pic(id)
	if pic != null:
		about(ci, Vector2(360, 660), Lino.pop(t - 0.5, 0.24))
		ci.draw_texture_rect(pic, Rect2(30, 440, 660, 660.0 * pic.get_height() / pic.get_width()), false)
		back(ci)


static func _car_side(ci: CanvasItem, id: String, x: float, y: float, w: float, yours := false) -> void:
	var pic := Lino.my_pic(id) if yours else Lino.car_pic(id)
	if pic != null:
		ci.draw_texture_rect(pic, Rect2(x, y, w, w * pic.get_height() / pic.get_width()), false)


## The target reached once more: your car, and while it hasn't got its special paint, what wins it.
static func hero_own(ci: CanvasItem, t: float, id: String, says: String, paint: Texture2D) -> void:
	if t < 0.5:
		return
	burst(ci, t - 0.55, 5, Vector2(360, 560), 440, 320, 40, 2.0)
	about(ci, Vector2(360, 580), Lino.pop(t - 0.5, 0.24))
	_car_side(ci, id, 55, 365, 610, true)
	back(ci)
	if says == "" or t <= 1.1:
		return
	var x := lerpf(-720.0, 0.0, Lino.out3(seg(t, 1.1, 1.4)))
	Lino.block(ci, Rect2(34 + x, 858, 652, 88), Lino.INK, 6, {"n": 3})
	if paint != null:
		ci.draw_texture_rect(paint, Rect2(46 + x, 861, 132, 132.0 * paint.get_height() / paint.get_width()), false)
	Lino.text(ci, says, Vector2(190 + x, 916), Lino.fit(says, 42.0, 478.0), Lino.GOLD)


## The duel won once more: both cars.
static func hero_both(ci: CanvasItem, t: float, mine: String, theirs: String) -> void:
	if t < 0.4:
		return
	burst(ci, t - 0.75, 5, Vector2(360, 600), 440, 340, 40, 2.0)
	_car_side(ci, theirs, 300.0 + lerpf(500.0, 0.0, Lino.out3(seg(t, 0.4, 0.8))), 330, 390)
	if t > 0.7:
		about(ci, Vector2(300, 650), Lino.pop(t - 0.7, 0.24))
		_car_side(ci, mine, 14, 470, 580, true)
		back(ci)


## A map in a circle, about the pen's own (0, 0).
static func _ring(ci: CanvasItem, tex: Texture2D, r: float, al := 1.0) -> void:
	ci.draw_circle(Vector2.ZERO, r, Color(Lino.PAPER, al), true, -1.0, true)
	if tex != null:
		_disc(ci, Vector2.ZERO, r, tex, Rect2(-r * 1.02, -r * 1.02, r * 2.04, r * 2.04), al)
	ci.draw_arc(Vector2.ZERO, r + 2.0, 0.0, TAU, 72, Color(Lino.INK, al), 8.0, true)


## The place you came in, as the map pages have it.
static func _stamp(ci: CanvasItem, says: String, c: Vector2, k: float) -> void:
	put(ci, c, k, deg_to_rad(-9.0))
	Lino.block(ci, Rect2(-78, -46, 156, 92), Lino.GOLD, 4, {"line": Lino.INK, "lw": 5.0, "n": 3})
	Lino.text(ci, says, Vector2(0, 23), 66, Lino.INK, 0)
	back(ci)


## An elimination got through once more: its map, with your best place there.
static func hero_stamp(ci: CanvasItem, t: float, tex: Texture2D, says: String) -> void:
	if t < 0.4:
		return
	put(ci, Vector2(360, 630))
	_ring(ci, tex, 270.0, seg(t, 0.4, 0.55))
	back(ci)
	burst(ci, t - 0.95, 5, Vector2(520, 800), 300, 240, 30, 2.0)
	if t > 0.9:
		_stamp(ci, says, Vector2(540, 826), 1.7 * Lino.pop(t - 0.9, 0.2))


## The last map passed: all four, each with its stamp. maps: [picture, place].
static func hero_all(ci: CanvasItem, t: float, maps: Array) -> void:
	for i in maps.size():
		var c := Vector2(196 + (i % 2) * 328, 478 + (i / 2) * 310)
		var a := 0.35 + i * 0.28
		if t < a:
			continue
		put(ci, c, Lino.pop(t - a, 0.2))
		_ring(ci, maps[i][0], 142.0)
		back(ci)
		if t > a + 0.2:
			_stamp(ci, maps[i][1], c + Vector2(88, 92), 0.92 * Lino.pop(t - a - 0.2, 0.16))
	burst(ci, t - 1.7, 4, Vector2(360, 630), 460, 380, 54, 2.6)


static func _disc(ci: CanvasItem, c: Vector2, r: float, tex: Texture2D, box: Rect2, al: float) -> void:
	var p := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 64:
		p.append(c + Vector2.from_angle(i / 64.0 * TAU) * r)
	if not (box.has_point(c - Vector2(r, r)) and box.has_point(c + Vector2(r, r))):  # (past the picture's edge there is nothing of it)
		var cut_ := Geometry2D.intersect_polygons(p, PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]))
		if cut_.is_empty():
			return
		p = cut_[0]
	if Geometry2D.triangulate_polygon(p).is_empty():
		return
	for q in p:
		uv.append((q - box.position) / box.size)
	ci.draw_polygon(p, PackedColorArray([Color(1, 1, 1, al)]), uv, tex)


static func _falling_lock(ci: CanvasItem, t: float, at: Vector2, shake: Array, fall: Array, al: float, paper := false) -> void:
	var f := pow(seg(t, fall[0], fall[1]), 3.0)
	if f >= 1.0:
		return
	var s := sin(t * 80.0) * 7.0 if t > shake[0] and t < shake[1] else 0.0
	put(ci, Vector2(at.x + s, lerpf(at.y, 1900.0, f)), 1.0, deg_to_rad(f * 50.0))
	Lino.block(ci, Rect2(-70, -72, 140, 144), Color(Lino.PAPER if paper else Lino.INK, al), 8, {"line": Color(Lino.INK if paper else Lino.PAPER, al), "lw": 6.0, "n": 0})
	Lino.icon(ci, "lock", Vector2(0, -12), 2.6, Color(Lino.INK if paper else Lino.PAPER, al))
	back(ci)


## A map in a circle: pale with a lock on it, the lock drops, the colour comes in from the middle.
static func hero_map(ci: CanvasItem, t: float, pale: Texture2D, full: Texture2D) -> void:
	if t < 0.4:
		return
	var al := seg(t, 0.4, 0.55)
	var c := Vector2(360, 630)
	var box := Rect2(80, 350, 560, 560)
	ci.draw_circle(c, 276.0, Color(Lino.PAPER, al), true, -1.0, true)
	_disc(ci, c, 276.0, pale, box, al)
	var o := Lino.out3(seg(t, 1.25, 1.85))
	if o > 0.0:
		_disc(ci, c, 276.0 * o, full, box, al)
	ci.draw_arc(c, 278.0, 0.0, TAU, 72, Color(Lino.INK, al), 8.0, true)
	_falling_lock(ci, t, c, [0.85, 1.25], [1.25, 1.95], al)


## The duel opens: a dark street with a lock on it; the lock drops, the lights come on, the two cars drive in.
static func hero_duel(ci: CanvasItem, t: float, street: Texture2D, tint: Color, mine: String, theirs: String) -> void:
	burst(ci, t - 1.95, 9, Vector2(360, 620), 440, 330, 40, 2.0)
	if t < 0.35:
		return
	var al := seg(t, 0.35, 0.5)
	Lino.block(ci, Rect2(34, 372, 652, 500), Color(Lino.INK, al), 5, {"n": 0})
	var r := Rect2(46, 384, 628, 476)
	var lit := Lino.ss(0.0, 1.0, seg(t, 1.2, 1.7))
	if street != null:
		var ts := street.get_size()
		var h := ts.x * r.size.y / r.size.x
		ci.draw_texture_rect_region(street, r, Rect2(0, (ts.y - h) * 0.5, ts.x, h), Color(tint, al))
	ci.draw_rect(r, Color(Lino.INK, 0.86 * (1.0 - lit) * al))
	var a := Lino.out3(seg(t, 1.6, 2.0))
	if a > 0.0:  # (cut off at the picture's sides while they drive in)
		_side_in(ci, Lino.my_pic(mine), Rect2(lerpf(-400.0, 22.0, a), 634, 370, 370.0 * 400.0 / 650.0), r)
		_side_in(ci, Lino.car_pic(theirs), Rect2(lerpf(760.0, 346.0, a), 432, 350, 350.0 * 400.0 / 650.0), r)
	if t > 1.95:
		put(ci, Vector2(352, 640), Lino.pop(t - 1.95))
		var star := PackedVector2Array()
		for i in 24:
			star.append(Vector2.from_angle(i * TAU / 24.0) * (44.0 if i % 2 else 66.0))
		ci.draw_colored_polygon(star, Lino.PAPER)
		star.append(star[0])
		ci.draw_polyline(star, Lino.INK, 5.0, true)
		Lino.text(ci, "vs", Vector2(0, 19), 56, Lino.INK, 0)
		back(ci)
	_falling_lock(ci, t, Vector2(360, 622), [0.75, 1.1], [1.1, 1.8], al, true)


static func _side_in(ci: CanvasItem, tex: Texture2D, r: Rect2, box: Rect2) -> void:
	if tex == null:
		return
	var c := r.intersection(box)
	if c.size.x <= 0.0 or c.size.y <= 0.0:
		return
	var k := tex.get_size() / r.size
	ci.draw_texture_rect_region(tex, c, Rect2((c.position - r.position) * k, c.size * k))


# ---------------------------------------------------------------- drift points open a map

const FULL := 1.15  # s after a bar begins to fill its row turns gold (it is full by then)
const ROW_GROWS := 0.95  # s the gold row stands before it grows, GROW long, into the page of the map


## The bar of a run's end page came full: its row turns gold, the lock drops off, and the row grows into the page of the map
## it opened (o, as win's). t: since it turned gold.
static func row_opens(ci: CanvasItem, t: float, o: Dictionary) -> void:
	var s := sheet(ci)
	var side: float = s["m"]
	var d: float = s["d"]
	var w := _win_at(s, o)
	var m := Lino.ss(0.0, 1.0, seg(t, ROW_GROWS, ROW_GROWS + GROW))
	var big: String = o["big"]
	if m <= 0.0:
		burst(ci, t - 0.05, 8, Vector2(360, 1330.0 - d), 400, 220, 34)
		about(ci, Vector2(360, 1330.0 - d), Lino.pop(t, 0.18))
		Lino.block(ci, Rect2(14, 1270.0 - d, 692, 122), Lino.GOLD, 5)
		back(ci)
	else:
		var from := [Vector2(706, 1390.0 - d), Vector2(540, 1394.0 - d), Vector2(330, 1389.0 - d), Vector2(140, 1394.0 - d), Vector2(14, 1391.0 - d)]
		var to := _lower(w["Y"], side)
		var p := PackedVector2Array([Vector2(14, 1272.0 - d).lerp(Vector2(-side, -s["top"]), m), Vector2(706, 1268.0 - d).lerp(Vector2(720.0 + side, -s["top"]), m)])
		for i in 5:
			p.append((from[i] as Vector2).lerp(to[i], m))
		var up := lerpf(1640.0 - d, float(w["Y"]) - 20.0, m)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-side, up + 8), Vector2(150, up - 10), Vector2(340, up + 9), Vector2(560, up - 8), Vector2(720.0 + side, up + 6),
			Vector2(720.0 + side, 2000), Vector2(-side, 2000)]), Lino.PAPER)
		ci.draw_colored_polygon(p, Lino.GOLD)
		_rays(ci, Vector2(360, w["cy"]), t - ROW_GROWS - GROW, m, p)
	Lino.text(ci, big, Vector2(lerpf(110.0, 36.0 - side, m), lerpf(1356.0 - d, w["by"], m)), lerpf(72.0, Lino.fit(big, w["z"], 640.0), m), Lino.INK)
	if m < 0.4:
		Lino.text(ci, o["sub"], Vector2(684, 1354.0 - d), 44, Color(Lino.INK, 1.0 - seg(m, 0.0, 0.4)), 1)
	if m > 0.93:
		var al := seg(m, 0.93, 1.0)
		Lino.cap(ci, o["sub"], Vector2(42 - side, w["sy"]), 36, Color(Lino.INK, al))
		Lino.cap(ci, o["tag"], Vector2(40 - side, 76), 30, Color(Lino.INK, al))
		Lino.icon(ci, "gear", Vector2(664 + side, 66), 1.2, Color(Lino.INK, al))
	var f := pow(seg(t, 0.3, 0.95), 3.0)
	if f < 1.0:
		put(ci, Vector2(62.0 + (sin(t * 80.0) * 4.0 if t < 0.3 else 0.0), lerpf(1330.0, 1760.0, f) - d), 1.0, deg_to_rad(f * 60.0))
		Lino.icon(ci, "lock", Vector2.ZERO, 1.05, Lino.INK)
		back(ci)
	done(ci)


## The page that row grows into. tag: the run's own.
static func points_page(cfg: ConfigFile, map: String, tag: String) -> Dictionary:
	var pale: Texture2D = load("res://art/ui/maps/m_%s_fade.webp" % map)
	var full: Texture2D = load("res://art/ui/maps/m_%s.webp" % map)
	var goal: int = Ladder.GOAL[map]
	return {"tag": tag, "big": Lino.thousands(goal), "sub": "drift points", "hero": func(n: CanvasItem, a: float) -> void: hero_map(n, a, pale, full),
		"name": NAMES[map], "get": "is now open", "name_at": 1.7, "bar": bar_of(cfg, goal), "bar_at": 2.2, "word": PLACES[map], "to": {"next": {"map": map}, "hero": {"map": map}}}

const OPENED := 3.9  # s until the page stands still


## The bar fills, the lock shakes and drops, the colour comes in from the middle, the name turns gold. o: map, from (what was
## driven, a line), goal, pale, full, kit. On a lower screen only the picture gives way.
static func opened(ci: CanvasItem, t: float, o: Dictionary, taps: Array) -> void:
	var s := sheet(ci)
	var m: float = s["m"]
	var d: float = s["d"]
	var u := Lino.ss(0.0, 1.0, seg(t, 0.4, 1.7))
	var got := t > 2.05
	var f := Lino.out3(seg(t, 2.05, 2.6))
	var fall := pow(seg(t, 2.1, 2.9), 3.0)
	var sh := sin(t * 90.0) * 7.0 if t > 1.7 and t < 2.05 else 0.0
	ci.draw_rect(Rect2(-m, -s["top"], s["w"], s["h"]), Lino.PAPER)
	Lino.cap(ci, o["from"], Vector2(360, 66), 29, Lino.MUT, 0)
	var k := clampf((656.0 - d) / 656.0, 0.4, 1.15)  # (the picture and the kit: from 90 to 746)
	var x0 := 360.0 - 270.0 * k
	var y0 := 90.0 + 18.0 * k
	var c := Vector2(360, y0 + 272.0 * k)
	var pr := Rect2(x0, y0, 540.0 * k, 540.0 * k)
	var kr := Rect2(360.0 - 210.0 * k, y0 + 478.0 * k, 420.0 * k, 150.0 * k)
	ci.draw_texture_rect(o["pale"], pr, false)
	if f >= 1.0:
		ci.draw_texture_rect(o["full"], pr, false)
		ci.draw_texture_rect(o["kit"], kr, false)
	elif f > 0.0:
		_disc(ci, c, 440.0 * k * f, o["full"], pr, 1.0)
		_disc(ci, c, 440.0 * k * f, o["kit"], kr, 1.0)
	burst(ci, t - 2.05, 5, Vector2(360, 560.0 - d * 0.5), 400, 330, 40, 0.0 if t < 3.0 else 2.0)
	var nm: String = NAMES[o["map"]]
	if got:
		about(ci, Vector2(360, 850.0 - d), Lino.pop(t - 2.05, 0.22))
	Lino.block(ci, Rect2(34, 760.0 - d, 652, 190), Lino.GOLD if got else Lino.INK, 3)
	Lino.text(ci, nm, Vector2(360, 896.0 - d), Lino.fit(nm, 130, 600), Lino.INK if got else Lino.PAPER, 0)
	back(ci)
	if fall < 1.0:
		put(ci, Vector2(360.0 + sh, lerpf(660.0 - d, 1760.0, fall)), 1.0, deg_to_rad(fall * 50.0))
		Lino.block(ci, Rect2(-62, -64, 124, 128), Lino.INK, 8, {"line": Lino.PAPER, "lw": 6.0, "n": 0})
		Lino.icon(ci, "lock", Vector2(0, -6), 2.3, Lino.PAPER)
		back(ci)
	Lino.cuts(ci, 36, 1000.0 - d, 648, 56, 20, 20.0 * u, Lino.GOLD, DIM_PAPER)
	Lino.cap(ci, "%s of %s drift points" % [Lino.thousands(int(float(o["goal"]) * u)), Lino.thousands(o["goal"])], Vector2(360, 1108.0 - d), 32, Lino.INK, 0)
	if t > 3.0:
		about(ci, Vector2(360, 1210.0 - d), Lino.pop(t - 3.0, 0.2))
		window(ci, "sun", Rect2(150, 1168.0 - d, 96, 84))
		Lino.text(ci, "drift trial is open", Vector2(272, 1228.0 - d), 46, Lino.INK)
		back(ci)
	if t > 3.5:
		var e := 240.0 * (1.0 - Lino.out3(seg(t, 3.5, 3.9))) - d
		var go_ := Rect2(34, 1384.0 + e, 480, 158)
		var later := Rect2(530, 1384.0 + e, 156, 158)
		Lino.button(ci, go_, "go there", {"c": Lino.RED, "z": 92.0})
		Lino.button(ci, later, "later", {"c": Lino.PAPER, "z": 46.0})
		taps.append([on_screen(go_), "go"])
		taps.append([on_screen(later), "later"])
	done(ci)


# ---------------------------------------------------------------- a run you lost

## The stopped game, grey, in a frame at the top; what happened, one line, the bar of the next map, home and "again".
## o: tag, big, sub, bar, bar_at, ink (the frame filled with ink), over (drawn on the picture: the canvas, t, how much lower). Returns the frame's inside, on the screen.
static func lost(ci: CanvasItem, t: float, o: Dictionary, taps: Array, tap: Variant = null) -> Rect2:
	var s := sheet(ci)
	var m: float = s["m"]
	var d: float = s["d"]
	var top := 964.0 - d
	var a := smoothstep(0.0, 0.25, t)
	var ink: bool = o.get("ink", false)
	var paper := Color(Lino.PAPER, a)
	var W: float = s["w"]
	var f := Rect2(24.0 - m, 24.0, 672.0 + 2.0 * m, top - 24.0)
	ci.draw_rect(Rect2(-m, -s["top"], W, f.position.y + s["top"]), paper)
	ci.draw_rect(Rect2(-m, f.end.y, W, 2000.0), paper)
	ci.draw_rect(Rect2(-m, f.position.y, f.position.x + m, f.size.y), paper)
	ci.draw_rect(Rect2(f.end.x, f.position.y, 720.0 + m - f.end.x, f.size.y), paper)
	if ink:
		ci.draw_rect(f, Color(Lino.INK, a))
	ci.draw_rect(f.grow(-5.0), Color(Lino.INK, a), false, 10.0)
	if o["tag"] != "":  # ("": it brings its own: rush_note.gd)
		Lino.block(ci, Rect2(24.0 - m, top - 64.0, Lino.width(o["tag"], 38) + 40.0, 64.0), Color(Lino.PAPER if ink else Lino.INK, a), 4, {"n": 0})
		Lino.text(ci, o["tag"], Vector2(44.0 - m, top - 18.0), 38, Color(Lino.INK if ink else Lino.PAPER, a))
	Lino.block(ci, Rect2(628.0 + m, 24, 72, 72), Color(Lino.PAPER, a), 9, {"line": Color(Lino.INK, a), "lw": 4.0, "n": 0})
	Lino.icon(ci, "gear", Vector2(664.0 + m, 60), 1.1, Color(Lino.INK, a))
	taps.append([on_screen(Rect2(604.0 + m, 0, 116, 120)), "settings"])
	if o.has("over"):
		(o["over"] as Callable).call(ci, t, d)
	if t > 0.12:
		about(ci, Vector2(200, 1080.0 - d), Lino.pop(t - 0.12))
		Lino.text(ci, o["big"], Vector2(24, 1138.0 - d), Lino.fit(o["big"], 172.0, 672.0), Lino.INK)
		back(ci)
	if t > 0.4:
		Lino.cap(ci, o["sub"], Vector2(28, 1200.0 - d), Lino.fit(o["sub"], 38.0, 664.0, true), Lino.MUT)
	var bar: Dictionary = o.get("bar", {})
	if t > 0.6 and not bar.is_empty():
		next_bar(ci, 1294.0 - d, t, bar, o.get("bar_at", 1.0), seg(t, 0.6, 0.85))
	if t > 0.7:
		_foot(ci, 60.0 * (1.0 - Lino.out3(seg(t, 0.7, 0.95))) - d, "again", Lino.INK, "again", taps, tap)
	var inside := on_screen(f.grow(-10.0))
	done(ci)
	return inside
