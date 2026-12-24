class_name Lino
extends RefCounted
## The pieces every screen of the "Linocut" look is built from (docs/redesign-plan.md, part 1).
## Ink is the piece itself. Red = now: press this, or watch out. Gold = yours to keep: medals, bests, cars, maps.
## Sizes are in the game's own pixels (720 wide), the same numbers as the drawings (720 x 1600).
## A block's cut edge is worked out once per size and kept; drawing it is one polygon.

const INK := Color("17161a")
const PAPER := Color("f6f2e8")
const RED := Color("cf3219")
const GOLD := Color("eab42b")
const MUT := Color("66625a")  # small captions on paper
const DIM := Color("57545c")  # cuts still to come, on ink
const PALE := Color("d6d1c6")  # small captions on ink
const LOCKED := Color("66615a")  # grey on locked rows (4.8:1 on the row)
const DEEP_RED := Color("8e2412")
const SOFT_RED := Color("ff6a4d")
const MEDAL := [Color(0, 0, 0, 0), Color("c47a41"), Color("b9bec4"), Color("eab42b")]
const MEDAL_NAME := ["", "bronze", "silver", "gold"]

const BIG_FONT := "res://fonts/ProtestStrike-Regular.ttf"
const SMALL_FONT := "res://fonts/FamiljenGrotesk-Variable.ttf"

static var _big: Font
static var _small: Font
static var _shapes := {}
static var _quads := {}

## When true, every block gets a thin pale edge (dark roads: night and rain in checkpoint rush).
static var night := false


# ---------------------------------------------------------------- letters

## Protest Strike: titles, numbers and buttons.
static func big() -> Font:
	if _big == null:
		_big = load(BIG_FONT) if ResourceLoader.exists(BIG_FONT) else ThemeDB.fallback_font
	return _big


## Familjen Grotesk 700: small labels.
static func small() -> Font:
	if _small == null:
		var base: Font = load(SMALL_FONT) if ResourceLoader.exists(SMALL_FONT) else ThemeDB.fallback_font
		var v := FontVariation.new()
		v.base_font = base
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
		_small = v
	return _small


static func width(s: String, size: float, cap := false) -> float:
	return (small() if cap else big()).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x


## The size that fits s into w, never above size.
static func fit(s: String, size: float, w: float, cap := false) -> float:
	var have := width(s, size, cap)
	return size if have <= w or have <= 0.0 else floorf(size * w / have)


## Big letters. pos is the baseline; align -1 left, 0 middle, 1 right (as text-anchor in the drawings).
static func text(ci: CanvasItem, s: String, pos: Vector2, size: float, col := PAPER, align := -1) -> void:
	_say(ci, big(), s, pos, size, col, align)


## Small labels.
static func cap(ci: CanvasItem, s: String, pos: Vector2, size: float, col := MUT, align := -1) -> void:
	_say(ci, small(), s, pos, size, col, align)


static func _say(ci: CanvasItem, f: Font, s: String, pos: Vector2, size: float, col: Color, align: int) -> void:
	if s == "" or size < 1.0:  # (a size of 0 while something pops in: the text server complains)
		return
	var p := pos
	if align != -1:
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
		p.x -= w * (0.5 if align == 0 else 1.0)
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), col)


## Big letters with an ink edge round them (names over a picture).
static func text_edged(ci: CanvasItem, s: String, pos: Vector2, size: float, col: Color, edge: Color, ew: int, align := -1) -> void:
	var p := pos
	if align != -1:
		p.x -= width(s, size) * (0.5 if align == 0 else 1.0)
	ci.draw_string_outline(big(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), ew, edge)
	ci.draw_string(big(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), col)


# ---------------------------------------------------------------- numbers as the game writes them

static func thousands(n: int) -> String:
	var s := str(absi(n))
	var o := ""
	while s.length() > 3:
		o = "," + s.substr(s.length() - 3) + o
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + o


## 1:40.40 style, from seconds.
static func clock(t: float, places := 2) -> String:
	t = maxf(t, 0.0)
	var m := int(t / 60.0)
	var s := t - m * 60.0
	var sec := ("%0" + str(3 + places) + "." + str(places) + "f") % s if places > 0 else "%02d" % int(s)
	return "%d:%s" % [m, sec]


## −1.20 / +1.20, with a real minus sign.
static func signed(g: float, places := 2) -> String:
	return ("−" if g < 0.0 else "+") + ("%." + str(places) + "f") % absf(g)


static func ordinal(p: int) -> String:
	if p % 100 in [11, 12, 13]:
		return "th"
	match p % 10:
		1: return "st"
		2: return "nd"
		3: return "rd"
	return "th"


# ---------------------------------------------------------------- the seeded wobble the drawings use

class Rnd:
	var a: int
	func _init(s: int) -> void:
		a = (absi(s) * 9301 + 49297) % 2147483646 + 1
		for i in 4:
			a = a * 16807 % 2147483647
	func f() -> float:
		a = a * 16807 % 2147483647
		return float(a % 100000) / 100000.0


# ---------------------------------------------------------------- the block with cut edges

## The shape of a block w x h at (0, 0): its outline and the little nicks the knife left.
static func _shape(w: float, h: float, s: int, nicks: int) -> Array:
	var key := "%d|%d|%d|%d" % [roundi(w), roundi(h), s, nicks]
	if _shapes.has(key):
		return _shapes[key]
	var r := Rnd.new(s * 77 + int(w))
	var p := PackedVector2Array()
	var sides := [[Vector2(0, 0), Vector2(w, 0), Vector2(0, 1)], [Vector2(w, 0), Vector2(w, h), Vector2(1, 0)],
		[Vector2(w, h), Vector2(0, h), Vector2(0, 1)], [Vector2(0, h), Vector2(0, 0), Vector2(1, 0)]]
	for sd in sides:
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var nrm: Vector2 = sd[2]
		var n := maxi(2, int(a.distance_to(b) / 60.0))
		for i in n:
			var u := (i + ((r.f() - 0.5) * 0.5 if i > 0 else 0.0)) / n
			var d := (r.f() - 0.5) * 4.4
			p.append(a.lerp(b, u) + nrm * d)
	var cuts_: Array[PackedVector2Array] = []
	for i in nicks:
		var vert := r.f() < 0.3 and h > 90
		var l := 10 + r.f() * 22
		var t := 1.4 + r.f() * 1.8
		var k := 4 + r.f() * 6
		if vert:
			var X := k if r.f() < 0.5 else w - k
			var Y := 14 + r.f() * (h - 28 - l)
			cuts_.append(PackedVector2Array([Vector2(X, Y), Vector2(X + t, Y + l * 0.6), Vector2(X + t * 0.2, Y + l)]))
		else:
			var Y := k * 0.8 if r.f() < 0.4 else h - k * 0.8
			var X := 12 + r.f() * maxf(1, w - 24 - l)
			cuts_.append(PackedVector2Array([Vector2(X, Y), Vector2(X + l * 0.6, Y + t), Vector2(X + l, Y + t * 0.2)]))
	var out := [p, cuts_]
	if _shapes.size() > 600:  # (sizes that animate would otherwise keep adding)
		_shapes.clear()
	_shapes[key] = out
	return out


## A block of colour with scissor-cut edges. o: "line" Color (an ink edge, for paper blocks), "lw", "n" nicks,
## "g" nick colour, "flat" (no night edge).
static func block(ci: CanvasItem, r: Rect2, col := INK, s := 1, o := {}) -> void:
	if r.size.x < 2 or r.size.y < 2:
		return
	if r.size.x < 14 or r.size.y < 14:  # (too small for a cut edge: its wobble would cross itself)
		ci.draw_rect(r, col)
		return
	var nicks: int = o.get("n", 0 if col == PAPER else mini(14, int((r.size.x + r.size.y) / 62.0)))
	var sh := _shape(r.size.x, r.size.y, s, nicks)
	var tf := Transform2D(0.0, r.position)
	var poly: PackedVector2Array = tf * (sh[0] as PackedVector2Array)
	var g: Color = o.get("g", INK if (col == PAPER or col == GOLD) else PAPER)
	if FAST_BLOCKS and _fast_block(ci, sh, tf, col, g):
		if o.has("line"):
			var closed0 := poly.duplicate()
			closed0.append(poly[0])
			ci.draw_polyline(closed0, o["line"], float(o.get("lw", 4.0)), true)
		elif night and not o.get("flat", false):
			var closed1 := poly.duplicate()
			closed1.append(poly[0])
			ci.draw_polyline(closed1, Color(PAPER, 0.8), 3.0, true)
		if not sh[1].is_empty() and (o.has("line") or (night and not o.get("flat", false))):
			var m: Array = sh[2]  # (the nicks over the edge line, as before, in one)
			var cols := PackedColorArray()
			cols.resize((m[0] as PackedVector2Array).size())
			cols.fill(g)
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), (m[1] as PackedInt32Array).slice((int(m[2]) - 2) * 3), tf * (m[0] as PackedVector2Array), cols)
		return
	ci.draw_colored_polygon(poly, col)
	if o.has("line"):
		var closed := poly.duplicate()
		closed.append(poly[0])
		ci.draw_polyline(closed, o["line"], float(o.get("lw", 4.0)), true)
	elif night and not o.get("flat", false):
		var closed2 := poly.duplicate()
		closed2.append(poly[0])
		ci.draw_polyline(closed2, Color(PAPER, 0.8), 3.0, true)
	for c in sh[1]:
		ci.draw_colored_polygon(tf * (c as PackedVector2Array), g)


## Speed switch (docs/perf-60fps-plan.md, fix 8): a block and its nicks as one ready-cut set of triangles, sent in one
## command. The shape is cut into triangles once and kept with it; before, the block and every nick were each a
## polygon cut into triangles again every frame, each its own draw call. False: the old way.
const FAST_BLOCKS := true


static func _fast_block(ci: CanvasItem, sh: Array, tf: Transform2D, col: Color, g: Color) -> bool:
	if sh.size() < 3:  # (cut once, then kept with the shape: the points, the triangles, how many are the block's own)
		var pts := PackedVector2Array(sh[0])
		var idx := Geometry2D.triangulate_polygon(pts)
		var ok := not idx.is_empty()
		for c in sh[1]:
			var cp := c as PackedVector2Array
			var ci_idx := Geometry2D.triangulate_polygon(cp)
			if ci_idx.is_empty():
				ok = false
				break
			var base := pts.size()
			pts.append_array(cp)
			for k in ci_idx:
				idx.append(base + k)
		sh.append([pts, idx, (sh[0] as PackedVector2Array).size()] if ok else [])
	var m: Array = sh[2]
	if m.is_empty():
		return false
	var pts2: PackedVector2Array = m[0]
	var own: int = m[2]
	var cols := PackedColorArray()
	cols.resize(pts2.size())
	cols.fill(g)
	for i in own:
		cols[i] = col
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), m[1], tf * pts2, cols)
	return true


## A thin ink rule, a little uneven.
static func rule(ci: CanvasItem, x: float, y: float, w: float, col := INK) -> void:
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w * 0.5, y - 1.6), Vector2(x + w, y + 0.6),
		Vector2(x + w - 2, y + 4), Vector2(x + w * 0.42, y + 3)]), col)


## A torn edge across the screen at y (paper above, ink below if down, or the other way).
static func torn_edge(ci: CanvasItem, x0: float, x1: float, y: float, col: Color, down := true, s := 3, depth := 1600.0) -> void:
	var r := Rnd.new(s)
	var p := PackedVector2Array()
	var run := 0.0
	var x := x0 - 4.0
	while x <= x1 + 24.0:
		run = run * 0.55 + (r.f() - 0.5) * 14.0
		p.append(Vector2(x, y + run))
		x += 9.0 + r.f() * 10.0
	p.append(Vector2(x1 + 24, y + (depth if down else -depth)))
	p.append(Vector2(x0 - 4, y + (depth if down else -depth)))
	ci.draw_colored_polygon(p, col)


# ---------------------------------------------------------------- progress: a row of cuts

const QUAD := [0, 1, 2, 0, 2, 3]


static func _quad(X: float, y: float, q: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(X, y + h), Vector2(X + q * 0.16, y + 1), Vector2(X + q, y), Vector2(X + q * 0.86, y + h - 1)])


## n cuts across w; u of them are done (a fraction cuts part of one). col may be an Array of colours, one per cut.
static func cuts(ci: CanvasItem, x: float, y: float, w: float, h: float, n: int, u: float, col: Variant = PAPER, dim := DIM) -> void:
	if n <= 0:
		return
	var st := w / n
	var q := st * 0.78
	var pts := PackedVector2Array()  # (all of them in one drawing: each was one of its own, or two)
	var idx := PackedInt32Array()
	var cols := PackedColorArray()
	var add := func(p: PackedVector2Array, tri: PackedInt32Array, c: Color) -> void:
		for t in tri:
			idx.append(pts.size() + t)
		pts.append_array(p)
		for t in p.size():
			cols.append(c)
	for i in n:
		var X := x + i * st + st * 0.1
		var f := clampf(u - i, 0.0, 1.0)
		var k: Color = col[i] if col is Array else col
		var quad := _quad(X, y, q, h)
		if f < 1.0:
			add.call(quad, QUAD, dim)
		if f > 0.03:
			if f < 1.0:
				var clip := PackedVector2Array([Vector2(X - 1, y - 1), Vector2(X - 1 + (q + 2) * f, y - 1),
					Vector2(X - 1 + (q + 2) * f, y + h + 1), Vector2(X - 1, y + h + 1)])
				for part in Geometry2D.intersect_polygons(quad, clip):
					add.call(part, Geometry2D.triangulate_polygon(part), k)
			else:
				add.call(quad, QUAD, k)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)


## The five marks of a map: three for the medals, one for the duel, one for the elimination.
static func five(ci: CanvasItem, x: float, y: float, w: float, h: float, m: float, duel: bool, elim: bool, off := DIM) -> void:
	cuts(ci, x, y, w * 0.54, h, 3, m, GOLD, off)
	cuts(ci, x + w * 0.6, y, w * 0.18, h, 1, 1.0 if duel else 0.0, GOLD, off)
	cuts(ci, x + w * 0.83, y, w * 0.18, h, 1, 1.0 if elim else 0.0, GOLD, off)


# ---------------------------------------------------------------- medals

static func _ngon(c: Vector2, r: float, n: int, a0: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		p.append(c + Vector2(cos(a0 + i * TAU / n), sin(a0 + i * TAU / n)) * r)
	return p


## A small medal: 1 bronze, 2 silver, 3 gold, with its place (3, 2, 1) on it. 0 is an empty dashed ring.
static func medal(ci: CanvasItem, n: int, c: Vector2, r := 18.0, line: Variant = null, empty := MUT) -> void:
	var p := _ngon(c, r, 9, -0.2)
	if n <= 0:
		var closed := p.duplicate()
		closed.append(p[0])
		ci.draw_polyline(closed, empty, maxf(2.4, r * 0.1), true)
		return
	ci.draw_colored_polygon(p, MEDAL[n])
	if line != null:
		var c2 := p.duplicate()
		c2.append(p[0])
		ci.draw_polyline(c2, line, r * 0.09, true)
	text(ci, str(4 - n), c + Vector2(0, r * 0.4), r * 1.2, INK, 0)


## The big medal: a round edge and a ring of notches.
static func big_medal(ci: CanvasItem, n: int, c: Vector2, r: float) -> void:
	var p := PackedVector2Array()
	for i in 18:
		p.append(c + Vector2(cos(i / 18.0 * TAU), sin(i / 18.0 * TAU)) * r * (1.0 if i % 2 else 0.965))
	ci.draw_colored_polygon(p, MEDAL[clampi(n, 1, 3)])
	for i in 28:
		var a := i / 28.0 * TAU
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a), sin(a)) * r * 0.83,
			c + Vector2(cos(a + 0.03), sin(a + 0.03)) * r * 0.93, c + Vector2(cos(a + 0.1), sin(a + 0.1)) * r * 0.83]), INK)
	text(ci, str(4 - n), c + Vector2(-r * 0.02, r * 0.42), r * 1.25, INK, 0)


## A ribbon over the medal (start cards).
static func ribbon(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.75, -r * 2.0), c + Vector2(-r * 0.1, -r * 2.0),
		c + Vector2(r * 0.2, -r * 0.7), c + Vector2(-r * 0.35, -r * 0.7)]), RED)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.1, -r * 2.0), c + Vector2(r * 0.75, -r * 2.0),
		c + Vector2(r * 0.35, -r * 0.7), c + Vector2(-r * 0.2, -r * 0.7)]), DEEP_RED)


# ---------------------------------------------------------------- paper chips at a win

## The bits the knife leaves. u grows from 0 to fly them out; t turns them.
static func chips(ci: CanvasItem, s: int, c: Vector2, w: float, h: float, n := 34, u := 1.0, alpha := 1.0) -> void:
	var r := Rnd.new(s)
	var cols := [RED, GOLD, INK, RED, GOLD]
	for i in n:
		var a := r.f() * TAU
		var d := 0.55 + r.f() * 0.5
		var X := c.x + cos(a) * w * d * u
		var Y := c.y + sin(a) * h * d * u
		var l := 13 + r.f() * 22
		var t := 5 + r.f() * 7
		var rot := deg_to_rad(r.f() * 180 + u * 120)
		var k: Color = cols[i % 5]
		var tf := Transform2D(rot, Vector2(X, Y))
		var poly: PackedVector2Array = tf * PackedVector2Array([Vector2(-l, -t * 0.3), Vector2(l * 0.2, -t), Vector2(l, t * 0.2), Vector2(-l * 0.3, t)])
		ci.draw_colored_polygon(poly, Color(k, alpha))
		if k != INK:
			var cl := poly.duplicate()
			cl.append(poly[0])
			ci.draw_polyline(cl, Color(INK, alpha), 2.0, true)


# ---------------------------------------------------------------- icons (drawn, so they stay sharp at any size)

## kind: back, home, gear (two sliders), maps (four squares), again, x, lock, pump, go, hold, car, play, pause, check.
static func icon(ci: CanvasItem, kind: String, c: Vector2, k: float, col: Color) -> void:
	var W := func(a: Vector2, b: Vector2, w: float) -> void: ci.draw_line(c + a * k, c + b * k, col, w * k, true)
	var P := func(pts: Array, w: float) -> void:
		var pp := PackedVector2Array()
		for q in pts:
			pp.append(c + (q as Vector2) * k)
		ci.draw_polyline(pp, col, w * k, true)
	var F := func(pts: Array) -> void:
		var pp := PackedVector2Array()
		for q in pts:
			pp.append(c + (q as Vector2) * k)
		ci.draw_colored_polygon(pp, col)
	match kind:
		"back":
			P.call([Vector2(-2, -11), Vector2(-13, 0), Vector2(-2, 11)], 5)
			W.call(Vector2(14, 0), Vector2(-12, 0), 5)
		"go":
			W.call(Vector2(-20, 0), Vector2(16, 0), 4)
			P.call([Vector2(4, -14), Vector2(18, 0), Vector2(4, 14)], 4)
		"home":
			P.call([Vector2(-20, 2), Vector2(0, -17), Vector2(20, 2)], 5.5)
			P.call([Vector2(-13, -3), Vector2(-13, 18), Vector2(13, 18), Vector2(13, -3)], 5.5)
		"gear":
			W.call(Vector2(-18, -10), Vector2(18, -10), 3.6)
			W.call(Vector2(-18, 10), Vector2(18, 10), 3.6)
			ci.draw_circle(c + Vector2(7, -10) * k, 6 * k, col)
			ci.draw_circle(c + Vector2(-7, 10) * k, 6 * k, col)
		"maps":
			for q in [Vector2(-17, -17), Vector2(2, -17), Vector2(-17, 2), Vector2(2, 2)]:
				ci.draw_rect(Rect2(c + q * k, Vector2(15, 15) * k), col)
		"again":
			var pts := []
			for i in 15:
				var a := deg_to_rad(-34.0 - i * 22.0)
				pts.append(Vector2(cos(a), sin(a)) * 16.0)
			P.call(pts, 4.4)
			F.call([Vector2(18, -20), Vector2(18, -4), Vector2(2, -4)])
		"x":
			W.call(Vector2(-13, -13), Vector2(13, 13), 7)
			W.call(Vector2(13, -13), Vector2(-13, 13), 7)
		"lock":
			var arc := []
			for i in 13:
				var a := PI + i * PI / 12.0
				arc.append(Vector2(cos(a) * 9.0, -2.0 + sin(a) * 9.0))
			P.call([Vector2(-9, -2)] + arc + [Vector2(9, -2)], 3.6)
			ci.draw_rect(Rect2(c + Vector2(-14, -2) * k, Vector2(28, 21) * k), col)
		"pump":
			P.call([Vector2(-12, 16), Vector2(-12, -16), Vector2(6, -16), Vector2(6, 16)], 3.4)
			W.call(Vector2(-16, 16), Vector2(10, 16), 3.4)
			W.call(Vector2(-7, -10), Vector2(1, -10), 3.4)
			P.call([Vector2(6, -4), Vector2(12, -4), Vector2(12, 8), Vector2(17, 8), Vector2(17, -8), Vector2(11, -14)], 3.4)
		"hold":
			ci.draw_circle(c, 9 * k, col)
			ci.draw_arc(c, 19 * k, 0, TAU, 32, col, 4 * k, true)
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-12, -15) * k, Vector2(8, 30) * k), col)
			ci.draw_rect(Rect2(c + Vector2(4, -15) * k, Vector2(8, 30) * k), col)
		"car":
			F.call([Vector2(-8, -18), Vector2(8, -18), Vector2(11, -10), Vector2(11, 10), Vector2(9, 18), Vector2(-9, 18), Vector2(-11, 10), Vector2(-11, -10)])
			var o := INK if col != INK else PAPER
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -8) * k, c + Vector2(6, -8) * k, c + Vector2(5, -3) * k, c + Vector2(-5, -3) * k]), o)
			ci.draw_rect(Rect2(c + Vector2(-5, 7) * k, Vector2(10, 4) * k), o)
		"play":
			F.call([Vector2(-9, -14), Vector2(14, 0), Vector2(-9, 14)])
		"check":
			P.call([Vector2(-14, 0), Vector2(-4, 10), Vector2(15, -11)], 5)
		"arrow_up":
			F.call([Vector2(0, -18), Vector2(15, 14), Vector2(0, 6), Vector2(-15, 14)])


# ---------------------------------------------------------------- buttons

## A button drawn into r. o: "c" colour (INK), "hold" (the ring before the word), "fill" 0..1 (pressed-and-held part,
## in "fc"), "line", "z" letter size, "s" seed, "icon" (drawn instead of the word), "dim" (locked: paler).
static func button(ci: CanvasItem, r: Rect2, t: String, o := {}) -> void:
	var c: Color = o.get("c", INK)
	var tc: Color = INK if (c == PAPER or c == GOLD) else PAPER
	var hold: bool = o.get("hold", false)
	var z := fit(t, o.get("z", r.size.y * 0.6), r.size.x - (120.0 if hold else 40.0))
	var bo := {}
	if o.has("line") or c == PAPER:
		bo["line"] = o.get("line", INK)
		bo["n"] = 0
	block(ci, r, c, o.get("s", 4), bo)
	var fill: float = o.get("fill", 0.0)
	if fill > 0.0:
		var fr := Rect2(r.position, Vector2(r.size.x * clampf(fill, 0, 1), r.size.y))
		block(ci, fr, o.get("fc", DEEP_RED), o.get("s", 4) + 1, {"n": 0})
	if o.has("icon"):
		icon(ci, o["icon"], r.get_center(), r.size.y / 64.0, tc)
		return
	var tw := width(t, z)
	if hold:
		icon(ci, "hold", Vector2(r.position.x + r.size.x / 2 - tw / 2 - 18, r.get_center().y), r.size.y / 150.0, tc)
	text(ci, t, Vector2(r.position.x + r.size.x / 2 + (26.0 if hold else 0.0), r.get_center().y + z * 0.36), z, tc, 0)


## The square pause button at the top right.
static func pause_button(ci: CanvasItem, top_right: Vector2) -> void:
	var r := Rect2(top_right - Vector2(64, 0), Vector2(64, 64))
	block(ci, r, INK, 9, {"n": 3})
	ci.draw_rect(Rect2(r.position + Vector2(20, 17), Vector2(8, 30)), PAPER)
	ci.draw_rect(Rect2(r.position + Vector2(36, 17), Vector2(8, 30)), PAPER)


## A small pointing tag over something on the road (×2, clip +50, the rival's distance).
static func word(ci: CanvasItem, t: String, at: Vector2, col := INK, z := 42.0, alpha := 1.0) -> void:
	var w := width(t, z) + 40
	var tf := Rect2(at + Vector2(-w / 2, -32 - 112), Vector2(w, 62))
	block(ci, tf, Color(col, alpha), t.length() + 3, {"n": 3})
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, 26 - 112), at + Vector2(12, 26 - 112), at + Vector2(1, 50 - 112)]), Color(col, alpha))
	text(ci, t, at + Vector2(0, 15 - 112), z, Color(INK if col == GOLD else PAPER, alpha), 0)


# ---------------------------------------------------------------- cars and their pictures

const TOP := {"datsun": "kumo", "pickup": "doro", "evo": "inazuma", "s14": "kaze", "r34": "tsuki", "mustang": "hagane",
	"buggy": "hayate", "polestar": "nishiki", "shelby": "okami"}
static var _pics := {}


## The car standing side-on (art/ui/cars): kind "" in colour, "ink" cut in solid ink while it isn't yours, "pale", "lit".
static func car_pic(id: String, kind := "") -> Texture2D:
	var path := "res://art/ui/cars/%s%s.webp" % [id, "" if kind == "" else "_" + kind]
	if not _pics.has(path):
		_pics[path] = load(path) if ResourceLoader.exists(path) else null
	return _pics[path]


## The car seen from above, small (the row of cars in a race).
static func top_pic(id: String) -> Texture2D:
	var path := "res://art/ui/top/%s.webp" % TOP.get(id, "kumo")
	if not _pics.has(path):
		_pics[path] = load(path) if ResourceLoader.exists(path) else null
	return _pics[path]


const CarBake = preload("res://scripts/car_bake.gd")


## Your own car, in the look you gave it (car_bake.gd): from the side, and small from above. A rival's is always car_pic, top_pic.
static func my_pic(id: String) -> Texture2D:
	var made := CarBake.side_of(id)
	return made if made != null else car_pic(id)


static func my_top(id: String) -> Texture2D:
	var made := CarBake.top_of(id)
	return made if made != null else top_pic(id)


static var _cars := {}


## The car's name in the game (drift.gd CARS).
static func car_name(id: String) -> String:
	if _cars.is_empty():
		_cars = (load("res://scripts/drift.gd") as Script).get_script_constant_map().get("CARS", {})
	return String(_cars.get(id, {}).get("name", id))


# ---------------------------------------------------------------- the screen

## The part of the view the phone keeps for itself at the top (camera hole, status bar), in the game's pixels.
static func safe_top(ci: CanvasItem) -> float:
	var vp := ci.get_viewport_rect().size
	var win := Vector2(window())
	if win.y <= 0:
		return 0.0
	var safe := safe_area()
	return maxf(0.0, safe.position.y * vp.y / win.y)


static func safe_bottom(ci: CanvasItem) -> float:
	var vp := ci.get_viewport_rect().size
	var win := Vector2(window())
	if win.y <= 0:
		return 0.0
	var safe := safe_area()
	return maxf(0.0, (win.y - safe.end.y) * vp.y / win.y)


## The screen's safe area and the window's size, asked of the system once a frame (on Android each ask is a call
## into Java, and the pages asked dozens of times a frame).
static var _asked_at := -1
static var _safe := Rect2i()
static var _win := Vector2i.ZERO


static func _ask() -> void:
	var f := Engine.get_process_frames()
	if f != _asked_at:
		_asked_at = f
		_safe = DisplayServer.get_display_safe_area()
		_win = DisplayServer.window_get_size()


static func safe_area() -> Rect2i:
	_ask()
	return _safe


static func window() -> Vector2i:
	_ask()
	return _win


## Eases, as the drawings use them.
static func ss(a: float, b: float, v: float) -> float:
	var t := clampf((v - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func out3(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)


## The little bounce a block makes when it lands: 1 + k at a = 0, 1 by d.
static func pop(a: float, d := 0.16, k := 0.5) -> float:
	return 1.0 if a < 0.0 else 1.0 + k * (1.0 - ss(0.0, d, a))
