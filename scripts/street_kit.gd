extends RefCounted
## The street world's kit of parts (step 2, downtown): buildings seen from above and what fills the other
## plots, plus street furniture. Nothing is a fixed picture: each thing is put together from parts with
## random sizes and laid out as drawing jobs once (street.gd draws them). Pencil throughout, with a few
## coloured-pencil touches. The sun is always in the same place (top left), so every shadow falls the same way.

const PENCIL := Color(0.22, 0.22, 0.26)
const SUN := Vector2(0.55, 0.8)  # where shadows fall (screen down and to the right)
const ROOF_TINTS := [Color(0.72, 0.38, 0.28), Color(0.35, 0.5, 0.62), Color(0.42, 0.58, 0.4), Color(0.62, 0.55, 0.42)]
const AWNINGS := [Color(0.78, 0.25, 0.22), Color(0.25, 0.52, 0.38), Color(0.24, 0.38, 0.66), Color(0.85, 0.62, 0.2)]
const CAR_TINTS := [Color(0.75, 0.2, 0.18), Color(0.25, 0.4, 0.7), Color(0.95, 0.95, 0.92), Color(0.15, 0.15, 0.18), Color(0.85, 0.7, 0.2), Color(0.5, 0.55, 0.6)]


# ---------------------------------------------------------------- pencil helpers (they add jobs)

## A closed shape drawn by hand: each edge its own stroke, bowed a touch and running a little past the
## corners, as an architect's sketch does.
static func hand(jobs: Array, pts: PackedVector2Array, r: RandomNumberGenerator, w := 1.6, alpha := 0.8, col := PENCIL) -> void:
	var segs := PackedVector2Array()
	var n := pts.size()
	for k in n:
		var a := pts[k]
		var b := pts[(k + 1) % n]
		var d := b - a
		var len := d.length()
		if len < 0.5:
			continue
		var u := d / len
		var ov := minf(len * 0.15, r.randf_range(1.5, 4.5))
		var bow := u.orthogonal() * r.randf_range(-0.8, 0.8)
		var a2 := a - u * r.randf_range(0.0, ov) + u.orthogonal() * r.randf_range(-0.5, 0.5)
		var b2 := b + u * r.randf_range(0.0, ov) + u.orthogonal() * r.randf_range(-0.5, 0.5)
		var m := (a2 + b2) * 0.5 + bow
		segs.append_array(PackedVector2Array([a2, m, m, b2]))
	jobs.append(["multi_c", segs, w, Color(col, alpha)])


static func line(jobs: Array, a: Vector2, b: Vector2, r: RandomNumberGenerator, w := 1.2, alpha := 0.6, col := PENCIL) -> void:
	var m := (a + b) * 0.5 + (b - a).orthogonal().normalized() * r.randf_range(-0.6, 0.6)
	jobs.append(["multi_c", PackedVector2Array([a, m, m, b]), w, Color(col, alpha)])


## Parallel hatching inside a polygon (clipped to it), at `angle`, every `gap` px.
static func hatch(jobs: Array, poly: PackedVector2Array, gap: float, angle: float, col: Color, w := 1.0) -> void:
	if poly.size() < 3:
		return
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var c := box.get_center()
	var reach := box.size.length() * 0.5 + 2.0
	var dir := Vector2.from_angle(angle)
	var across := dir.orthogonal()
	var segs := PackedVector2Array()
	var o := -reach
	while o <= reach:
		var l := PackedVector2Array([c + across * o - dir * reach, c + across * o + dir * reach])
		for piece in Geometry2D.intersect_polyline_with_polygon(l, poly):
			if piece.size() >= 2:
				segs.append(piece[0])
				segs.append(piece[piece.size() - 1])
		o += gap
	if segs.size() > 1:
		jobs.append(["multi_c", segs, w, col])


static func fill(jobs: Array, poly: PackedVector2Array, col: Color) -> void:
	if poly.size() >= 3 and not Geometry2D.triangulate_polygon(poly).is_empty():  # (a shape folded over itself can't be filled)
		jobs.append(["fill", poly, col])


## The shadow a block of height h throws on the ground: the footprint swept towards SUN, minus the footprint.
static func shadow(jobs: Array, foot: PackedVector2Array, h: float) -> void:
	var moved := PackedVector2Array()
	for p in foot:
		moved.append(p + SUN * h)
	var hull := Geometry2D.convex_hull(foot + moved)
	for part in Geometry2D.clip_polygons(hull, foot):
		fill(jobs, part, Color(0.12, 0.12, 0.16, 0.08))
		hatch(jobs, part, 5.0, -0.9, Color(PENCIL, 0.12), 1.0)


# ---------------------------------------------------------------- depth

## Height on paper: a raised thing's top is drawn shifted by LIFT per unit of height (up and a little to the
## right, as if the page were seen slightly from below-left), with the walls you'd see between the ground and
## the top. Faces turned from the sun are shaded darker. The shadow stays on the ground (shadow()).
const LIFT := Vector2(0.16, -0.42)
const WALL := Color(0.93, 0.92, 0.89, 0.97)


## A block standing on `foot`, `h` high: its visible walls (shaded, with `style` on them: "windows",
## "glass" (a curtain wall), "brick", "plain", "doors" (roller doors)), and returns the roof's outline, lifted,
## for the caller to draw on.
static func block(jobs: Array, foot: PackedVector2Array, h: float, r: RandomNumberGenerator, style := "windows") -> PackedVector2Array:
	var lift := LIFT * h
	var roof := PackedVector2Array()
	for p in foot:
		roof.append(p + lift)
	var view := -LIFT.normalized()
	var n := foot.size()
	for k in n:
		var a := foot[k]
		var b := foot[(k + 1) % n]
		var e := b - a
		var len := e.length()
		if len < 1.0:
			continue
		var nv := e.orthogonal() / len
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + nv * 2.0, foot):
			nv = -nv  # outward
		if nv.dot(view) < 0.05:
			continue  # a wall facing away: hidden behind the block
		var wall := PackedVector2Array([a, b, b + lift, a + lift])
		var shade := clampf(0.5 - nv.dot(SUN.normalized()) * 0.6, 0.0, 1.0)  # turned from the sun: darker
		jobs.append(["fill", wall, Color(WALL.lerp(Color(0.72, 0.72, 0.74), 0.15 + 0.3 * shade), 0.97)])
		hatch(jobs, wall, 7.0 - shade * 2.0, e.angle() + 1.1, Color(PENCIL, 0.05 + 0.07 * shade), 0.8)
		var floors := int(h / 9.0)
		var u := e / len
		match style:
			"windows", "glass":  # floors, each a dashed row of windows
				var segs := PackedVector2Array()
				var step := 6.0 if style == "glass" else 9.0
				var fl := int(h / (5.0 if style == "glass" else 9.0))
				for f in range(1, fl + 1):
					var t := (f - 0.45) / maxf(1.0, fl)
					var x := 3.0
					while x + 3.0 < len - 2.0:
						segs.append(a + u * x + lift * t)
						segs.append(a + u * (x + (step - 2.5)) + lift * t)
						x += step
				if segs.size() > 1:
					jobs.append(["multi_c", segs, 1.9 if style == "windows" else 1.4, Color(0.25, 0.3, 0.4, 0.55 if style == "windows" else 0.45)])
				if style == "glass":  # mullions
					var ms := PackedVector2Array()
					var x := 12.0
					while x < len - 4.0:
						ms.append(a + u * x)
						ms.append(a + u * x + lift)
						x += 12.0
					jobs.append(["multi_c", ms, 0.7, Color(PENCIL, 0.4)])
			"brick":  # courses of bricks, staggered
				var segs := PackedVector2Array()
				for f in range(1, int(h / 3.0)):
					var t := f * 3.0 / h
					var off := 0.0 if f % 2 == 0 else 3.0
					var x := off
					while x + 4.0 < len:
						segs.append(a + u * x + lift * t)
						segs.append(a + u * (x + 4.0) + lift * t)
						x += 6.0
				jobs.append(["multi_c", segs, 0.6, Color(0.55, 0.3, 0.24, 0.3)])
			"decks":  # an open parking deck on each level: a slab edge, the dark gap above it, cars glimpsed
				var segs := PackedVector2Array()
				var levels := int(h / 8.0)
				for f in range(0, levels + 1):
					var t := f * 8.0 / h
					segs.append(a + lift * t)
					segs.append(b + lift * t)
				jobs.append(["multi_c", segs, 1.2, Color(PENCIL, 0.55)])
				for f in levels:
					var t0 := (f * 8.0 + 2.0) / h
					var t1 := (f * 8.0 + 6.0) / h
					var gap := PackedVector2Array([a + lift * t0, b + lift * t0, b + lift * t1, a + lift * t1])
					jobs.append(["fill", gap, Color(0.3, 0.3, 0.34, 0.35)])
			"doors":  # roller doors along the bottom
				var x := 8.0
				while x + 16.0 < len - 6.0:
					var d := PackedVector2Array([a + u * x, a + u * (x + 16.0), a + u * (x + 16.0) + lift * minf(0.7, 14.0 / h), a + u * x + lift * minf(0.7, 14.0 / h)])
					jobs.append(["fill", d, Color(0.62, 0.62, 0.66, 0.6)])
					hatch(jobs, d, 2.0, e.angle(), Color(PENCIL, 0.35), 0.7)
					x += r.randf_range(24.0, 34.0)
		hand(jobs, wall, r, 1.1, 0.6)
	return roof


static func lifted(f: Dictionary, h: float) -> Dictionary:
	var g := f.duplicate()
	g["o"] = Vector2(f["o"]) + LIFT * h
	return g


# ---------------------------------------------------------------- a plot's frame

## Local frame of a plot: origin at its front start, x along the street, y away from it.
static func frame(poly: PackedVector2Array) -> Dictionary:
	var u := (poly[1] - poly[0]).normalized()
	var n := u.orthogonal()  # square to the front (an average of the sides made buildings lean)
	if n.dot(poly[3] - poly[0]) < 0.0:
		n = -n
	return {"o": poly[0], "u": u, "n": n, "w": poly[0].distance_to(poly[1]), "d": minf(poly[0].distance_to(poly[3]), poly[1].distance_to(poly[2]))}


static func at(f: Dictionary, x: float, y: float) -> Vector2:
	return Vector2(f["o"]) + Vector2(f["u"]) * x + Vector2(f["n"]) * y


static func rect(f: Dictionary, x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([at(f, x0, y0), at(f, x1, y0), at(f, x1, y1), at(f, x0, y1)])


# ---------------------------------------------------------------- buildings

## A building filling most of a plot: a footprint (plain, L, notched or with a lower annex), its shadow,
## a flat roof with a parapet and rooftop clutter or a pitched roof with ridge and hips, sometimes a
## coloured-pencil roof. `shop`: an awning along the street front.
static func building(jobs: Array, f: Dictionary, r: RandomNumberGenerator, shop: bool) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var x0 := r.randf_range(3.0, 9.0)
	var x1 := w - r.randf_range(3.0, 9.0)
	var y0 := r.randf_range(2.0, 10.0) + (14.0 if shop else 0.0)
	var y1 := y0 + d * r.randf_range(0.55, 0.92)
	if x1 - x0 < 30.0 or y1 - y0 < 30.0:
		return
	var h := r.randf_range(22.0, 64.0)
	var shape: String = ["rect", "rect", "L", "notch", "annex"][r.randi() % 5]
	var parts: Array = []  # [footprint, height]
	match shape:
		"L":  # a back corner left open
			var cx := lerpf(x0, x1, r.randf_range(0.45, 0.7))
			var cy := lerpf(y0, y1, r.randf_range(0.45, 0.7))
			if r.randf() < 0.5:
				parts.append([_poly(f, [[x0, y0], [x1, y0], [x1, cy], [cx, cy], [cx, y1], [x0, y1]]), h])
			else:
				parts.append([_poly(f, [[x0, y0], [x1, y0], [x1, y1], [cx, y1], [cx, cy], [x0, cy]]), h])
		"notch":  # a recess in the front (an entrance court)
			var nx0 := lerpf(x0, x1, r.randf_range(0.3, 0.45))
			var nx1 := lerpf(x0, x1, r.randf_range(0.55, 0.7))
			var ny := y0 + (y1 - y0) * r.randf_range(0.15, 0.3)
			parts.append([_poly(f, [[x0, y0], [nx0, y0], [nx0, ny], [nx1, ny], [nx1, y0], [x1, y0], [x1, y1], [x0, y1]]), h])
		"annex":  # a lower block at the back
			var split := lerpf(y0, y1, r.randf_range(0.5, 0.7))
			parts.append([rect(f, x0, y0, x1, split), h])
			var ax0 := lerpf(x0, x1, r.randf_range(0.0, 0.3))
			var ax1 := lerpf(x0, x1, r.randf_range(0.7, 1.0))
			parts.append([rect(f, ax0, split, ax1, y1), h * r.randf_range(0.4, 0.65)])
		_:
			parts.append([rect(f, x0, y0, x1, y1), h])
	for pt in parts:
		shadow(jobs, pt[0], float(pt[1]))
	var pitched: bool = shape == "rect" and r.randf() < 0.3
	var order := range(parts.size())
	order.sort_custom(func(i, j): return float(parts[i][1]) < float(parts[j][1]))  # the lower part first
	var style: String = ["windows", "windows", "glass", "brick"][r.randi() % 4]
	for k in order:
		var foot: PackedVector2Array = parts[k][0]
		var ph: float = parts[k][1]
		var roof := block(jobs, foot, ph, r, style)
		fill(jobs, roof, Color(0.98, 0.975, 0.96, 0.96))  # the roof hides what's under it
		if pitched and k == 0:
			_pitched(jobs, lifted(f, ph), x0, y0, x1, y1, r)
		else:
			_flat(jobs, roof, r, k == 0)
		hand(jobs, roof, r, 1.7, 0.85)
	if shop:
		_awning(jobs, f, x0, x1, y0, r)


static func _poly(f: Dictionary, pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(at(f, float(p[0]), float(p[1])))
	return out


## A flat roof: the parapet drawn as a second line just inside, then rooftop things that fit inside it.
static func _flat(jobs: Array, foot: PackedVector2Array, r: RandomNumberGenerator, clutter: bool) -> void:
	var inner_list := Geometry2D.offset_polygon(foot, -5.0)
	if inner_list.is_empty():
		return
	var inner: PackedVector2Array = inner_list[0]
	hand(jobs, inner, r, 1.0, 0.45)
	if r.randf() < 0.25:  # a coloured-pencil roof
		var tint: Color = ROOF_TINTS[r.randi() % ROOF_TINTS.size()]
		hatch(jobs, inner, 4.0, r.randf_range(0.5, 1.0), Color(tint, 0.22), 1.6)
	if not clutter:
		return
	var box := Rect2(inner[0], Vector2.ZERO)
	for p in inner:
		box = box.expand(p)
	var taken: Array = []
	var axis := (foot[1] - foot[0]).normalized()
	for k in r.randi_range(2, 6):
		var kind: String = ["ac", "ac", "tank", "stair", "sky", "vent", "solar", "dish"][r.randi() % 8]
		var size := {"ac": Vector2(14, 10), "tank": Vector2(20, 20), "stair": Vector2(22, 17), "sky": Vector2(13, 9), "vent": Vector2(6, 6), "solar": Vector2(26, 15), "dish": Vector2(11, 11)}[kind] as Vector2
		for tries in 6:
			var c := Vector2(r.randf_range(box.position.x, box.end.x), r.randf_range(box.position.y, box.end.y))
			var corners := _obox(c, axis, size * 0.5)
			var ok := true
			for q in corners:
				if not Geometry2D.is_point_in_polygon(q, inner):
					ok = false
			for t in taken:
				if (t as Rect2).intersects(Rect2(c - size * 0.6, size * 1.2)):
					ok = false
			if not ok:
				continue
			taken.append(Rect2(c - size * 0.6, size * 1.2))
			_roof_thing(jobs, kind, c, axis, size, r)
			break


static func _obox(c: Vector2, axis: Vector2, half: Vector2) -> PackedVector2Array:
	var v := axis.orthogonal()
	return PackedVector2Array([c - axis * half.x - v * half.y, c + axis * half.x - v * half.y, c + axis * half.x + v * half.y, c - axis * half.x + v * half.y])


static func _roof_thing(jobs: Array, kind: String, c: Vector2, axis: Vector2, size: Vector2, r: RandomNumberGenerator) -> void:
	var v := axis.orthogonal()
	match kind:
		"ac":  # a box with a fan
			var b := _obox(c, axis, size * 0.5)
			shadow(jobs, b, 4.0)
			hand(jobs, b, r, 1.1, 0.7)
			jobs.append(["ring", c + axis * 2.0, 3.2, 1.0, Color(PENCIL, 0.6)])
		"tank":  # a round water tank on legs, with its lid
			jobs.append(["disc", c + SUN * 6.0, size.x * 0.5, Color(0.12, 0.12, 0.16, 0.08)])
			jobs.append(["disc", c, size.x * 0.5, Color(0.98, 0.975, 0.96, 0.95)])
			jobs.append(["ring", c, size.x * 0.5, 1.4, Color(PENCIL, 0.75)])
			jobs.append(["ring", c, size.x * 0.22, 1.0, Color(PENCIL, 0.5)])
		"stair":  # the stairwell box, its shaded side hatched
			var b := _obox(c, axis, size * 0.5)
			shadow(jobs, b, 10.0)
			hand(jobs, b, r, 1.3, 0.75)
			hatch(jobs, PackedVector2Array([c - v * size.y * 0.5, c + axis * size.x * 0.5 - v * size.y * 0.5, c + axis * size.x * 0.5 + v * size.y * 0.5, c + v * size.y * 0.5]), 3.0, 0.8, Color(PENCIL, 0.25))
		"sky":  # a skylight: a pane with a glint
			var b := _obox(c, axis, size * 0.5)
			hand(jobs, b, r, 1.0, 0.6)
			line(jobs, b[0], b[2], r, 0.8, 0.35)
		"vent":
			jobs.append(["ring", c, 3.0, 1.0, Color(PENCIL, 0.6)])
		"solar":  # panels: a grid
			var b := _obox(c, axis, size * 0.5)
			fill(jobs, b, Color(0.25, 0.32, 0.5, 0.18))
			hand(jobs, b, r, 1.0, 0.65)
			for k in range(1, 4):
				line(jobs, b[0].lerp(b[1], k / 4.0), b[3].lerp(b[2], k / 4.0), r, 0.7, 0.35)
			line(jobs, b[0].lerp(b[3], 0.5), b[1].lerp(b[2], 0.5), r, 0.7, 0.35)
		"dish":
			jobs.append(["ring", c, size.x * 0.5, 1.1, Color(PENCIL, 0.6)])
			line(jobs, c, c + axis.rotated(0.7) * size.x * 0.5, r, 0.9, 0.5)


## A pitched roof over the main rectangle: the ridge along the long side, hips to the corners, and the
## slopes facing away from the sun shaded; sometimes tiled in coloured pencil.
static func _pitched(jobs: Array, f: Dictionary, x0: float, y0: float, x1: float, y1: float, r: RandomNumberGenerator) -> void:
	var w := x1 - x0
	var d := y1 - y0
	var along_x := w >= d
	var inset := minf(w, d) * 0.5
	var a: Vector2
	var b: Vector2
	if along_x:
		a = at(f, x0 + inset, (y0 + y1) * 0.5)
		b = at(f, x1 - inset, (y0 + y1) * 0.5)
	else:
		a = at(f, (x0 + x1) * 0.5, y0 + inset)
		b = at(f, (x0 + x1) * 0.5, y1 - inset)
	var c := [at(f, x0, y0), at(f, x1, y0), at(f, x1, y1), at(f, x0, y1)]
	var tint: Color = ROOF_TINTS[0] if r.randf() < 0.5 else ROOF_TINTS[r.randi() % ROOF_TINTS.size()]
	if r.randf() < 0.45:
		hatch(jobs, PackedVector2Array(c), 4.0, r.randf_range(0.3, 0.9), Color(tint, 0.2), 1.6)
	# the four slopes; shade the ones facing away from the sun
	var slopes: Array
	if along_x:
		slopes = [[c[0], c[1], b, a], [c[1], c[2], b], [c[2], c[3], a, b], [c[3], c[0], a]]
	else:
		slopes = [[c[0], c[1], a], [c[1], c[2], b, a], [c[2], c[3], b], [c[3], c[0], a, b]]
	for sl in slopes:
		var poly := PackedVector2Array(sl)
		var mid := Vector2.ZERO
		for p in poly:
			mid += p
		mid /= poly.size()
		var facing := (mid - (a + b) * 0.5).normalized()
		if facing.dot(SUN.normalized()) > 0.2:
			hatch(jobs, poly, 3.5, r.randf_range(-1.0, -0.6), Color(PENCIL, 0.18), 1.0)
	line(jobs, a, b, r, 1.5, 0.8)
	# hips: each corner to the nearer end of the ridge
	var ends := [a, b, b, a] if along_x else [a, a, b, b]
	for k in 4:
		line(jobs, c[k], ends[k], r, 1.1, 0.6)


## A shop awning along the street front: coloured stripes with a scalloped edge, over the pavement.
static func _awning(jobs: Array, f: Dictionary, x0: float, x1: float, y0: float, r: RandomNumberGenerator) -> void:
	var col: Color = AWNINGS[r.randi() % AWNINGS.size()]
	var ax0 := x0 + r.randf_range(0.0, 8.0)
	var ax1 := x1 - r.randf_range(0.0, 8.0)
	var top := y0 - 14.0
	var stripe := 7.0
	var x := ax0
	var k := 0
	while x < ax1 - 1.0:
		var xe := minf(x + stripe, ax1)
		if k % 2 == 0:
			fill(jobs, rect(f, x, top, xe, y0), Color(col, 0.42))
		x = xe
		k += 1
	hand(jobs, rect(f, ax0, top, ax1, y0), r, 1.2, 0.7)
	var sc := PackedVector2Array()
	x = ax0
	while x < ax1 - 1.0:  # the scalloped edge facing the street
		for s in 5:
			var t := s / 4.0
			sc.append(at(f, x + stripe * t, top - sin(t * PI) * 3.0))
		x += stripe
	jobs.append(["poly_c", sc, 1.0, Color(PENCIL, 0.55)])


# ---------------------------------------------------------------- other plots

## A car park: a low kerb round it with an entrance, bays marked out, some of them taken.
static func car_park(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"] * r.randf_range(0.75, 0.95)
	var gate := clampf(r.randf_range(0.2, 0.6) * w, 14.0, w - 52.0)  # (on a narrow plot the edge never doubles back)
	var edge := PackedVector2Array([at(f, gate + 34.0, 4), at(f, w - 4, 4), at(f, w - 4, d), at(f, 4, d), at(f, 4, 4), at(f, gate, 4)])
	jobs.append(["poly_c", edge, 1.4, Color(PENCIL, 0.7)])
	var bay := 26.0
	for row in 2:
		var yb := d - 4.0 if row == 0 else 4.0
		var yf := yb - 44.0 if row == 0 else yb + 44.0
		if row == 1 and d < 140.0:
			break
		var x := 10.0
		while x + bay < w - 8.0:
			if row == 1 and x + bay > gate - 4.0 and x < gate + 38.0:
				x += bay
				continue
			line(jobs, at(f, x, yb), at(f, x, yf), r, 1.0, 0.5)
			if r.randf() < 0.55:
				car(jobs, at(f, x + bay * 0.5, (yb + yf) * 0.5), Vector2(f["n"]).angle() + (0.0 if row == 0 else PI) + r.randf_range(-0.06, 0.06), r)
			x += bay
		line(jobs, at(f, x, yb), at(f, x, yf), r, 1.0, 0.5)


## A parked car from above: body, windscreen, rear window, roof; sometimes coloured in.
static func car(jobs: Array, c: Vector2, ang: float, r: RandomNumberGenerator) -> void:
	var fwd := Vector2.from_angle(ang)
	var side := fwd.orthogonal()
	var L := r.randf_range(36.0, 42.0)
	var W := r.randf_range(17.0, 19.0)
	var body := PackedVector2Array()
	for k in 16:  # a rounded rectangle
		var t := k / 16.0 * TAU
		var e := Vector2(cos(t), sin(t))
		e = Vector2(signf(e.x) * pow(absf(e.x), 0.35), signf(e.y) * pow(absf(e.y), 0.35))
		body.append(c + fwd * e.x * L * 0.5 + side * e.y * W * 0.5)
	jobs.append(["disc", c + SUN * 4.0, W * 0.55, Color(0.12, 0.12, 0.16, 0.08)])
	var tint: Color = CAR_TINTS[r.randi() % CAR_TINTS.size()]
	fill(jobs, body, Color(tint, 0.35) if r.randf() < 0.6 else Color(0.98, 0.975, 0.96, 0.9))
	jobs.append(["poly_c", body + PackedVector2Array([body[0]]), 1.2, Color(PENCIL, 0.75)])
	var roof := _obox(c - fwd * 2.0, fwd, Vector2(L * 0.2, W * 0.36))
	hand(jobs, roof, r, 0.9, 0.55)
	line(jobs, c + fwd * L * 0.12 - side * W * 0.38, c + fwd * L * 0.12 + side * W * 0.38, r, 1.0, 0.6)
	line(jobs, c - fwd * L * 0.3 - side * W * 0.34, c - fwd * L * 0.3 + side * W * 0.34, r, 0.9, 0.5)


## A little park: grass hatched green, a path curving through, a bench, and trees.
static func park(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"] * r.randf_range(0.8, 0.98)
	var lawn := rect(f, 4, 4, w - 4, d)
	hatch(jobs, lawn, 6.0, r.randf_range(0.9, 1.3), Color(0.35, 0.6, 0.3, 0.16), 1.6)
	hand(jobs, lawn, r, 1.1, 0.55)
	var path := PackedVector2Array()
	var path2 := PackedVector2Array()
	var sx := r.randf_range(0.3, 0.7) * w
	var ex := r.randf_range(0.2, 0.8) * w
	for k in 9:
		var t := k / 8.0
		var x := lerpf(sx, ex, t) + sin(t * PI) * r.randf_range(-1.0, 1.0) * 18.0
		path.append(at(f, x - 7.0, 4 + t * (d - 8)))
		path2.append(at(f, x + 7.0, 4 + t * (d - 8)))
	jobs.append(["poly_c", path, 1.1, Color(PENCIL, 0.55)])
	jobs.append(["poly_c", path2, 1.1, Color(PENCIL, 0.55)])
	bench(jobs, at(f, lerpf(sx, ex, 0.5) + 22.0, d * 0.5), Vector2(f["n"]).angle(), r)
	for k in r.randi_range(3, 7):
		var p := at(f, r.randf_range(14.0, w - 14.0), r.randf_range(14.0, d - 14.0))
		tree(jobs, p, r.randf_range(12.0, 22.0), r)


## A petrol station: a canopy over the pump islands, the kiosk at the back, and the forecourt.
static func petrol(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var cy0 := 16.0
	var cy1 := minf(d * 0.6, 110.0)
	var cx0 := w * 0.12
	var cx1 := w * 0.88
	for k in 3:  # pump islands under the canopy
		var x := lerpf(cx0 + 16.0, cx1 - 16.0, k / 2.0)
		var isl := rect(f, x - 5, (cy0 + cy1) * 0.5 - 16, x + 5, (cy0 + cy1) * 0.5 + 16)
		hand(jobs, isl, r, 1.0, 0.6)
	var canopy := rect(f, cx0, cy0, cx1, cy1)
	shadow(jobs, canopy, 26.0)
	fill(jobs, canopy, Color(0.98, 0.975, 0.96, 0.55))
	hand(jobs, canopy, r, 1.6, 0.8)
	hatch(jobs, rect(f, cx0, cy0, cx1, cy0 + 7.0), 3.0, 0.0, Color(AWNINGS[r.randi() % AWNINGS.size()], 0.45), 2.0)  # the coloured fascia
	var kiosk := rect(f, w * 0.3, cy1 + 26.0, w * 0.75, minf(d - 6.0, cy1 + 70.0))
	shadow(jobs, kiosk, 20.0)
	fill(jobs, kiosk, Color(0.98, 0.975, 0.96, 0.92))
	_flat(jobs, kiosk, r, true)
	hand(jobs, kiosk, r, 1.5, 0.8)
	jobs.append(["ring", at(f, w - 10.0, 8.0), 5.0, 1.4, Color(PENCIL, 0.7)])  # the price sign's post


# ---------------------------------------------------------------- furniture

## A tree from above, one of several kinds: a broadleaf (a bumpy round canopy gone over twice), a conifer (a
## spiky star with its branches drawn out from the middle), a bushy clump (a few overlapping rounds), a palm
## (fronds from the crown) or a tree in blossom; each its own green, with its shadow and the trunk's dot.
static func tree(jobs: Array, c: Vector2, rad: float, r: RandomNumberGenerator, kind := -1) -> void:
	if kind < 0:
		kind = [0, 0, 1, 1, 2, 3, 4][r.randi() % 7]
	var greens := [Color(0.36, 0.56, 0.32), Color(0.28, 0.48, 0.3), Color(0.45, 0.6, 0.3), Color(0.3, 0.52, 0.4)]
	var green: Color = greens[r.randi() % greens.size()]
	jobs.append(["disc", c + SUN * rad * 0.7, rad * 0.9, Color(0.12, 0.12, 0.16, 0.08)])
	match kind:
		1:  # conifer
			var star := PackedVector2Array()
			var spikes := r.randi_range(9, 13)
			for k in spikes * 2:
				var t := float(k) / (spikes * 2) * TAU
				star.append(c + Vector2(cos(t), sin(t)) * rad * (1.0 if k % 2 == 0 else 0.62) * r.randf_range(0.92, 1.05))
			fill(jobs, star, Color(green.darkened(0.15), 0.26))
			star.append(star[0])
			jobs.append(["poly_c", star, 1.1, Color(PENCIL, 0.6)])
			var br := PackedVector2Array()
			for k in spikes:
				var t := float(k) / spikes * TAU + 0.2
				br.append(c)
				br.append(c + Vector2(cos(t), sin(t)) * rad * 0.8)
			jobs.append(["multi_c", br, 0.7, Color(PENCIL, 0.3)])
		2:  # a bushy clump
			for k in r.randi_range(3, 5):
				var o := c + Vector2.from_angle(r.randf() * TAU) * rad * r.randf_range(0.2, 0.5)
				var rr := rad * r.randf_range(0.45, 0.7)
				var ring := PackedVector2Array()
				for j in 17:
					var t := float(j) / 16.0 * TAU
					ring.append(o + Vector2(cos(t), sin(t)) * rr * (0.88 + 0.12 * absf(sin(t * 3.0 + k))))
				fill(jobs, ring, Color(green, 0.16))
				jobs.append(["poly_c", ring, 1.0, Color(PENCIL, 0.5)])
		3:  # palm
			for k in r.randi_range(6, 8):
				var t := float(k) / 7.0 * TAU + r.randf_range(-0.2, 0.2)
				var tip := c + Vector2.from_angle(t) * rad * 1.1
				var mid := c + Vector2.from_angle(t + 0.25) * rad * 0.6
				var frond := PackedVector2Array([c, mid, tip])
				jobs.append(["poly_c", frond, 1.4, Color(green, 0.7)])
				var ribs := PackedVector2Array()
				for j in 4:
					var q := c.lerp(tip, 0.3 + j * 0.17)
					var sd := (tip - c).orthogonal().normalized() * rad * 0.22
					ribs.append(q)
					ribs.append(q + sd)
					ribs.append(q)
					ribs.append(q - sd)
				jobs.append(["multi_c", ribs, 0.7, Color(green, 0.5)])
		_:  # broadleaf (4: in blossom)
			var outline := PackedVector2Array()
			var bumps := r.randi_range(7, 11)
			var seed := r.randf() * TAU
			for k in bumps * 4 + 1:
				var t := float(k) / (bumps * 4) * TAU
				var rr := rad * (0.86 + 0.14 * absf(sin(t * bumps * 0.5 + seed)))
				outline.append(c + Vector2(cos(t), sin(t)) * rr)
			fill(jobs, outline, Color(green, 0.18))
			jobs.append(["poly_c", outline, 1.2, Color(PENCIL, 0.6)])
			var inner := PackedVector2Array()
			for k in outline.size():
				inner.append(c + (outline[k] - c) * 0.6 + Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)))
			jobs.append(["poly_c", inner, 0.8, Color(PENCIL, 0.25)])
			if kind == 4:
				var tint := [Color(0.92, 0.6, 0.72), Color(0.95, 0.85, 0.5), Color(0.9, 0.5, 0.4)][r.randi() % 3] as Color
				for k in 14:
					jobs.append(["disc", c + Vector2.from_angle(r.randf() * TAU) * rad * sqrt(r.randf()) * 0.85, r.randf_range(1.2, 2.2), Color(tint, 0.8)])
	jobs.append(["disc", c, 1.8, Color(PENCIL, 0.6)])


## A street lamp at `p` reaching over the road (`toward`): its post, arm and head, and a faint warm pool.
static func lamp(jobs: Array, p: Vector2, toward: Vector2, r: RandomNumberGenerator) -> void:
	var head := p + toward * 16.0
	jobs.append(["disc", head + toward * 4.0, 30.0, Color(1.0, 0.85, 0.45, 0.07)])
	jobs.append(["disc", p, 2.6, Color(PENCIL, 0.7)])
	line(jobs, p, head, r, 1.3, 0.7)
	hand(jobs, _obox(head, toward.orthogonal(), Vector2(5.0, 2.5)), r, 1.0, 0.75)


static func bench(jobs: Array, c: Vector2, ang: float, r: RandomNumberGenerator) -> void:
	var b := _obox(c, Vector2.from_angle(ang + PI * 0.5), Vector2(12.0, 4.0))
	hand(jobs, b, r, 1.1, 0.65)
	line(jobs, b[0].lerp(b[3], 0.5), b[1].lerp(b[2], 0.5), r, 0.8, 0.4)


static func bin(jobs: Array, c: Vector2, r: RandomNumberGenerator) -> void:
	jobs.append(["ring", c, 4.0, 1.2, Color(PENCIL, 0.65)])
	jobs.append(["ring", c, 2.0, 0.8, Color(PENCIL, 0.35)])


## A sign on a post: the post's dot and a small board, faced to the road.
static func sign(jobs: Array, c: Vector2, along: Vector2, r: RandomNumberGenerator) -> void:
	jobs.append(["disc", c, 1.8, Color(PENCIL, 0.7)])
	var board := _obox(c, along, Vector2(9.0, 2.0))
	fill(jobs, board, Color(0.24, 0.38, 0.66, 0.35))
	hand(jobs, board, r, 1.0, 0.7)
