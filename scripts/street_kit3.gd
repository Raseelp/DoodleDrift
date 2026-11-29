extends RefCounted
## The street world's kit, part three (2026-11-27): the sea along the docks (water, quay, container ships,
## quay cranes, piers, small boats), farmland that reads as fields, stadium complexes and an airport with
## the infrastructure around them. Same rules as the other kits: parts with random sizes, pencil with
## coloured-pencil touches, one sun.

const Kit = preload("res://scripts/street_kit.gd")
const Kit2 = preload("res://scripts/street_kit2.gd")
const PENCIL := Kit.PENCIL
const SUN := Kit.SUN
const PAPER := Color(0.98, 0.975, 0.96, 0.95)
const SEA := Color(0.74, 0.84, 0.92, 1.0)  # the water's wash: opaque, so pieces that overlap don't show a seam
const SEA_INK := Color(0.28, 0.46, 0.7)
const WHITE := Color(0.97, 0.97, 0.95)
const YELLOW := Color(0.9, 0.72, 0.15)
const HULLS := [Color(0.62, 0.18, 0.16), Color(0.18, 0.24, 0.42), Color(0.2, 0.34, 0.3), Color(0.3, 0.3, 0.33)]
const BOXES := Kit2.BOX_TINTS
const GREENS := [Color(0.36, 0.58, 0.3), Color(0.45, 0.62, 0.32), Color(0.3, 0.5, 0.3)]
const SOIL := Color(0.55, 0.42, 0.28)
const STRAW := Color(0.82, 0.7, 0.36)
static var force_field := -1  # dev (drift.gd JUMPS): every field this kind (0..8, as in _farm_field)


# ---------------------------------------------------------------- helpers

## Hatching that lines up with the world (not with the shape), so it runs on across neighbouring pieces.
static func whatch(jobs: Array, poly: PackedVector2Array, gap: float, angle: float, col: Color, w := 1.0) -> void:
	if poly.size() < 3:
		return
	var dir := Vector2.from_angle(angle)
	var across := dir.orthogonal()
	var lo := INF
	var hi := -INF
	var alo := INF
	var ahi := -INF
	for p in poly:
		lo = minf(lo, p.dot(across))
		hi = maxf(hi, p.dot(across))
		alo = minf(alo, p.dot(dir))
		ahi = maxf(ahi, p.dot(dir))
	var segs := PackedVector2Array()
	var o := floorf(lo / gap) * gap
	while o <= hi:
		var l := PackedVector2Array([across * o + dir * (alo - 2.0), across * o + dir * (ahi + 2.0)])
		for piece in Geometry2D.intersect_polyline_with_polygon(l, poly):
			if piece.size() >= 2:
				segs.append(piece[0])
				segs.append(piece[piece.size() - 1])
		o += gap
	if segs.size() > 1:
		jobs.append(["multi_c", segs, w, col])


static func obox(c: Vector2, axis: Vector2, half: Vector2) -> PackedVector2Array:
	return Kit._obox(c, axis, half)


static func inside_all(pts: Array, polys: Array) -> bool:
	for q in pts:
		var ok := false
		for pl in polys:
			if Geometry2D.is_point_in_polygon(q, pl):
				ok = true
				break
		if not ok:
			return false
	return true


static func closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q


# ---------------------------------------------------------------- the sea

## The sea's look as one small tile, made once: the wash, ripple lines at a gentle slant (1 in 3, so the
## tile repeats without a seam: 288 x 96), and a few little wave marks. Water is drawn with it repeated in
## world space, so it runs on unbroken across pieces and costs one simple draw per piece of water.
const WATER_TILE := Vector2(288, 96)
static var _water: ImageTexture


static func water_tex() -> ImageTexture:
	if _water != null:
		return _water
	var w := int(WATER_TILE.x)
	var h := int(WATER_TILE.y)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(SEA)
	var ink := Color(SEA_INK, 0.2)
	for c in range(0, h, 12):  # ripple lines, y = x / 3 + c, wrapping
		for x in w:
			var y := float(x) / 3.0 + c
			var y0 := int(floorf(y))
			var f := y - y0
			_blend(img, x, posmod(y0, h), Color(ink, ink.a * (1.0 - f)))
			_blend(img, x, posmod(y0 + 1, h), Color(ink, ink.a * f))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 7:  # wave marks
		var cx := rng.randi_range(0, w - 1)
		var cy := rng.randi_range(0, h - 1)
		for j in 22:
			var x := cx + j
			var y := cy + int(round(sin(j * 0.6) * 1.6))
			_blend(img, posmod(x, w), posmod(y, h), Color(SEA_INK, 0.45))
	_water = ImageTexture.create_from_image(img)
	return _water


static func _blend(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


## A piece of water, drawn with the repeated tile (see water_tex).
static func water_quad(jobs: Array, poly: PackedVector2Array) -> void:
	if poly.size() < 3 or Geometry2D.triangulate_polygon(poly).is_empty():
		return  # (a sliver folded over itself by the clipping can't be filled)
	var uv := PackedVector2Array()
	for p in poly:
		uv.append(p / WATER_TILE)
	jobs.append(["tex_poly", poly, uv])

## A stretch of sea (one polygon): the wash, ripples that run on across pieces, and little wave marks.
static func water(jobs: Array, poly: PackedVector2Array, r: RandomNumberGenerator) -> void:
	Kit.fill(jobs, poly, SEA)
	whatch(jobs, poly, 9.0, 0.32, Color(SEA_INK, 0.16), 1.0)
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var n := int(box.get_area() / 5500.0)
	for k in n:  # small wave marks, like a pen's quick "~"
		var c := Vector2(r.randf_range(box.position.x, box.end.x), r.randf_range(box.position.y, box.end.y))
		if not Geometry2D.is_point_in_polygon(c, poly):
			continue
		var w := PackedVector2Array()
		var s := r.randf_range(5.0, 9.0)
		for j in 7:
			w.append(c + Vector2(j * s * 0.5, sin(j * 1.57) * s * 0.28))
		jobs.append(["poly_c", w, 1.0, Color(SEA_INK, r.randf_range(0.25, 0.45))])


## Little wave marks scattered over the sea (the pieces of water `sea`, within `box`), like a pen's quick "~".
static func waves(jobs: Array, sea: Array, box: Rect2, r: RandomNumberGenerator) -> void:
	for k in int(box.get_area() / 9000.0):
		var c := Vector2(r.randf_range(box.position.x, box.end.x), r.randf_range(box.position.y, box.end.y))
		if not inside_all([c], sea):
			continue
		var w := PackedVector2Array()
		var s := r.randf_range(5.0, 9.0)
		for j in 7:
			w.append(c + Vector2(j * s * 0.5, sin(j * 1.57) * s * 0.28))
		jobs.append(["poly_c", w, 1.0, Color(SEA_INK, r.randf_range(0.25, 0.45))])


## The quay wall along the water's edge: a heavy line, its shadow on the water, bollards and the mooring rail.
static func quay_edge(jobs: Array, edge: PackedVector2Array, out: Array, r: RandomNumberGenerator) -> void:
	if edge.size() < 2:
		return
	var shade := PackedVector2Array()
	for k in edge.size():
		shade.append(edge[k] + Vector2(out[k]) * 9.0)
	for k in range(edge.size() - 1, -1, -1):
		shade.append(edge[k])
	Kit.fill(jobs, shade, Color(SEA_INK, 0.14))
	jobs.append(["poly_c", edge, 2.6, Color(PENCIL, 0.85)])
	var rail := PackedVector2Array()
	for k in edge.size():
		rail.append(edge[k] - Vector2(out[k]) * 5.0)
	jobs.append(["poly_c", rail, 0.8, Color(PENCIL, 0.4)])
	for k in range(0, edge.size(), 5):
		jobs.append(["disc", edge[k] - Vector2(out[k]) * 2.5, 2.3, Color(PENCIL, 0.8)])


## A container ship alongside (or at anchor): the hull with its bow, the deck laid with bays of coloured
## containers, the accommodation block and bridge wings near the stern, the funnel, a long shadow on the
## water, and lines to the quay when moored.
static func ship(jobs: Array, c: Vector2, fwd: Vector2, L: float, B: float, r: RandomNumberGenerator, moored_to := Vector2.INF) -> PackedVector2Array:
	var side := fwd.orthogonal()
	var bow := L * 0.14
	var outline := PackedVector2Array()
	for k in 9:  # starboard shoulder round the bow to its point
		var t := k / 8.0
		outline.append(c + fwd * (L * 0.5 - bow * (1.0 - sin(t * PI * 0.5))) + side * B * 0.5 * cos(t * PI * 0.5))
	for k in range(1, 9):  # back down the port side of the bow
		var t := 1.0 - k / 8.0
		outline.append(c + fwd * (L * 0.5 - bow * (1.0 - sin(t * PI * 0.5))) - side * B * 0.5 * cos(t * PI * 0.5))
	for k in 9:  # the stern, gently rounded, port to starboard
		var t := k / 8.0
		outline.append(c - fwd * (L * 0.5 + 4.0 * sin(t * PI)) + side * B * 0.5 * (-1.0 + 2.0 * t))
	# its shadow on the water
	var sh := PackedVector2Array()
	for q in outline:
		sh.append(q + SUN * 14.0)
	Kit.fill(jobs, sh, Color(0.1, 0.16, 0.26, 0.14))
	var tint: Color = HULLS[r.randi() % HULLS.size()]
	Kit.fill(jobs, outline, Color(tint.lerp(WHITE, 0.25), 0.95))
	var deck_l := Geometry2D.offset_polygon(outline, -3.5)
	var deck: PackedVector2Array = deck_l[0] if not deck_l.is_empty() else outline
	Kit.fill(jobs, deck, Color(0.86, 0.86, 0.84, 0.97))
	jobs.append(["poly_c", closed(outline), 1.6, Color(PENCIL, 0.9)])
	jobs.append(["poly_c", closed(deck), 0.8, Color(PENCIL, 0.45)])
	# the accommodation block, two thirds aft, and the containers forward of it and behind
	var house_x := -L * 0.5 + L * r.randf_range(0.12, 0.2)
	var house := obox(c + fwd * house_x, fwd, Vector2(L * 0.045, B * 0.42))
	var bay_w := 13.0
	var x := house_x + L * 0.045 + 6.0
	var x_end := L * 0.5 - bow - 6.0
	while x + bay_w < x_end:
		_bay(jobs, c, fwd, side, x + bay_w * 0.5, bay_w, B, r)
		x += bay_w + 2.0
	x = -L * 0.5 + 8.0
	while x + bay_w < house_x - L * 0.045 - 4.0:
		_bay(jobs, c, fwd, side, x + bay_w * 0.5, bay_w, B, r)
		x += bay_w + 2.0
	var hs := PackedVector2Array()
	for q in house:
		hs.append(q + SUN * 26.0)
	Kit.fill(jobs, Geometry2D.convex_hull(house + hs), Color(0.1, 0.12, 0.2, 0.12))
	Kit.fill(jobs, house, PAPER)
	Kit.hand(jobs, house, r, 1.4, 0.85)
	var wings := obox(c + fwd * (house_x + L * 0.03), fwd, Vector2(2.0, B * 0.5))
	Kit.fill(jobs, wings, PAPER)
	Kit.hand(jobs, wings, r, 1.0, 0.75)
	var funnel := obox(c + fwd * (house_x - L * 0.065), fwd, Vector2(L * 0.018, B * 0.12))
	Kit.fill(jobs, funnel, Color(tint, 0.8))
	Kit.hand(jobs, funnel, r, 1.0, 0.8)
	if moored_to != Vector2.INF:  # lines to the bollards, fore and aft
		for e: float in [-0.42, 0.42]:
			var a := c + fwd * L * e
			var near := moored_to + fwd * (fwd.dot(c - moored_to) + L * e * 1.15)
			jobs.append(["poly_c", PackedVector2Array([a, near]), 0.7, Color(PENCIL, 0.55)])
	return outline


## One bay of containers across the deck: stacks side by side, each its own colour, with a hatch line.
static func _bay(jobs: Array, c: Vector2, fwd: Vector2, side: Vector2, x: float, w: float, B: float, r: RandomNumberGenerator) -> void:
	var n := int((B * 0.82) / 7.0)
	var y := -B * 0.41
	for k in n:
		if r.randf() < 0.92:
			var box := obox(c + fwd * x + side * (y + 3.5), fwd, Vector2(w * 0.5, 3.2))
			var tint: Color = BOXES[r.randi() % BOXES.size()]
			jobs.append(["fill", box, Color(tint, 0.75)])  # (a rectangle: no need for Kit.fill's shape check)
		y += 7.0
	var outline := obox(c + fwd * x, fwd, Vector2(w * 0.5, B * 0.41))
	jobs.append(["poly_c", closed(outline), 0.7, Color(PENCIL, 0.55)])


## A ship-to-shore crane on the quay: legs on the rails along the edge, its frame, and the boom reaching out
## over the water (over a ship when one is there), with its long shadow.
static func quay_crane(jobs: Array, base: Vector2, along: Vector2, out: Vector2, reach: float, r: RandomNumberGenerator) -> void:
	var legs := PackedVector2Array([base - along * 14.0 - out * 10.0, base + along * 14.0 - out * 10.0, base + along * 14.0 + out * 6.0, base - along * 14.0 + out * 6.0])
	var boom_a := base - out * 30.0
	var boom_b := base + out * reach
	var boom := PackedVector2Array([boom_a - along * 4.0, boom_b - along * 4.0, boom_b + along * 4.0, boom_a + along * 4.0])
	var sh := PackedVector2Array()
	for q in boom:
		sh.append(q + SUN * 70.0)
	Kit.fill(jobs, sh, Color(0.1, 0.12, 0.2, 0.08))
	Kit.hand(jobs, legs, r, 1.4, 0.8)
	jobs.append(["poly_c", PackedVector2Array([legs[0], legs[2]]), 0.8, Color(PENCIL, 0.45)])
	jobs.append(["poly_c", PackedVector2Array([legs[1], legs[3]]), 0.8, Color(PENCIL, 0.45)])
	Kit.fill(jobs, boom, Color(YELLOW, 0.5))
	Kit.hand(jobs, boom, r, 1.3, 0.85)
	var zz := PackedVector2Array()
	var k := 0
	var t := 0.0
	while t < 1.0:
		zz.append(boom_a.lerp(boom_b, t) + along * (3.0 if k % 2 == 0 else -3.0))
		t += 9.0 / (reach + 30.0)
		k += 1
	jobs.append(["poly_c", zz, 0.6, Color(PENCIL, 0.5)])
	var cab := obox(base + out * (reach * 0.45), along, Vector2(5.0, 4.0))
	Kit.fill(jobs, cab, PAPER)
	Kit.hand(jobs, cab, r, 1.0, 0.85)


## A pier running out from the quay: planks on piles, a lamp at the end, boats tied alongside.
static func pier(jobs: Array, base: Vector2, out: Vector2, length: float, r: RandomNumberGenerator) -> Array:
	var along := out.orthogonal()
	var deck := PackedVector2Array([base - along * 8.0, base + along * 8.0, base + along * 8.0 + out * length, base - along * 8.0 + out * length])
	var sh := PackedVector2Array()
	for q in deck:
		sh.append(q + SUN * 8.0)
	Kit.fill(jobs, sh, Color(0.1, 0.16, 0.26, 0.12))
	Kit.fill(jobs, deck, Color(0.82, 0.72, 0.58, 0.9))
	var x := 5.0
	while x < length:
		jobs.append(["poly_c", PackedVector2Array([base - along * 8.0 + out * x, base + along * 8.0 + out * x]), 0.6, Color(PENCIL, 0.35)])
		x += 5.0
	Kit.hand(jobs, deck, r, 1.3, 0.85)
	x = 10.0
	while x < length:
		jobs.append(["disc", base - along * 9.0 + out * x, 1.6, Color(PENCIL, 0.75)])
		jobs.append(["disc", base + along * 9.0 + out * x, 1.6, Color(PENCIL, 0.75)])
		x += 22.0
	var spots: Array = []  # where boats can tie up
	x = 30.0
	while x < length - 20.0:
		spots.append([base + along * (8.0 + 9.0) + out * x, out])
		spots.append([base - along * (8.0 + 9.0) + out * x, out])
		x += r.randf_range(40.0, 60.0)
	return spots


## A small boat: hull with a pointed bow, a cabin or open deck, sometimes moving with a wake behind it.
static func boat(jobs: Array, c: Vector2, fwd: Vector2, r: RandomNumberGenerator, moving: bool) -> void:
	var side := fwd.orthogonal()
	var L := r.randf_range(18.0, 34.0)
	var B := L * r.randf_range(0.3, 0.38)
	var hull := PackedVector2Array([c - fwd * L * 0.5 - side * B * 0.45, c + fwd * L * 0.2 - side * B * 0.5, c + fwd * L * 0.5, c + fwd * L * 0.2 + side * B * 0.5, c - fwd * L * 0.5 + side * B * 0.45])
	if moving:  # the wake: a widening V of broken water behind it
		for e: float in [-1.0, 1.0]:
			var w := PackedVector2Array()
			for k in 8:
				var t := k / 7.0
				w.append(c - fwd * (L * 0.5 + t * L * 3.0) + side * e * (B * 0.4 + t * L * 0.9) + Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)))
			jobs.append(["poly_c", w, 1.0, Color(WHITE, 0.9)])
			jobs.append(["poly_c", w, 0.6, Color(SEA_INK, 0.35)])
	var sh := PackedVector2Array()
	for q in hull:
		sh.append(q + SUN * 4.0)
	Kit.fill(jobs, sh, Color(0.1, 0.16, 0.26, 0.14))
	Kit.fill(jobs, hull, PAPER)
	jobs.append(["poly_c", closed(hull), 1.2, Color(PENCIL, 0.85)])
	if r.randf() < 0.7:
		var cab := obox(c - fwd * L * 0.08, fwd, Vector2(L * 0.16, B * 0.3))
		Kit.fill(jobs, cab, Color(HULLS[r.randi() % HULLS.size()], 0.35))
		Kit.hand(jobs, cab, r, 0.9, 0.75)


# ---------------------------------------------------------------- farmland

## Farmland in a plot: the ground split into a few fields of irregular shape, each farmed its own way
## (ploughed furrows, crop rows with tractor tramlines, meadow, stubble with round bales), divided by
## hedgerows with trees in them and gates, a dirt track along one side; a farmyard on some.
## `later` (optional): a Callable that takes a step (a Callable) to run as its own step after this one.
static func farmland(jobs: Array, f: Dictionary, r: RandomNumberGenerator, farm: bool, later = null) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var fields: Array = [PackedVector2Array([Vector2(6, 8), Vector2(w - 6, 8), Vector2(w - 6, d - 6), Vector2(6, d - 6)])]
	var cuts: Array = []  # [a, b]: the lines fields were split along (a border two fields share gets one hedge)
	for k in r.randi_range(1, 3):  # split the biggest piece along a line at a slight slant
		fields.sort_custom(func(a, b): return _area(a) > _area(b))
		var big: PackedVector2Array = fields.pop_front()
		var bb := Rect2(big[0], Vector2.ZERO)
		for p in big:
			bb = bb.expand(p)
		var vertical := bb.size.x > bb.size.y
		var cut := lerpf(0.35, 0.65, r.randf())
		var tilt := r.randf_range(-0.25, 0.25)
		var a: Vector2
		var b: Vector2
		if vertical:
			var x := bb.position.x + bb.size.x * cut
			a = Vector2(x - bb.size.y * tilt * 0.5, bb.position.y - 10)
			b = Vector2(x + bb.size.y * tilt * 0.5, bb.end.y + 10)
		else:
			var y := bb.position.y + bb.size.y * cut
			a = Vector2(bb.position.x - 10, y - bb.size.x * tilt * 0.5)
			b = Vector2(bb.end.x + 10, y + bb.size.x * tilt * 0.5)
		var dirv := (b - a).normalized()
		var half_a := PackedVector2Array([a, b, b + dirv.orthogonal() * 2000.0, a + dirv.orthogonal() * 2000.0])
		var half_b := PackedVector2Array([a, b, b - dirv.orthogonal() * 2000.0, a - dirv.orthogonal() * 2000.0])
		cuts.append([a, b])
		for part in Geometry2D.intersect_polygons(big, half_a) + Geometry2D.intersect_polygons(big, half_b):
			if _area(part) > 900.0:
				fields.append(part)
	var yard_field := -1
	if farm and fields.size() > 1:  # the farmyard goes in the biggest field
		yard_field = 0
		for k in fields.size():
			if _area(fields[k]) > _area(fields[yard_field]):
				yard_field = k
	for k in fields.size():
		var fk: PackedVector2Array = fields[k]
		var yk := k == yard_field
		var skip := _shared_edges(fk, cuts)
		if later != null:
			later.call(func(): _farm_field(jobs, f, fk, yk, r, skip, later))
		else:
			_farm_field(jobs, f, fk, yk, r, skip)


## Which edges of a field lie on a cut line it shares with the field beyond it; of the two fields only the
## one on the cut's left side keeps that edge's hedge.
static func _shared_edges(poly: PackedVector2Array, cuts: Array) -> Array:
	var out: Array = []
	var mid := Vector2.ZERO
	for p in poly:
		mid += p
	mid /= poly.size()
	for k in poly.size():
		var p := poly[k]
		var q := poly[(k + 1) % poly.size()]
		var skip := false
		for ct in cuts:
			var a: Vector2 = ct[0]
			var dirv: Vector2 = (Vector2(ct[1]) - a).normalized()
			if absf(dirv.cross(p - a)) < 0.5 and absf(dirv.cross(q - a)) < 0.5:
				skip = dirv.cross(mid - a) < 0.0
				break
		out.append(skip)
	return out


## One field of a farm (drawn as a step of its own when the street asks: a whole farm at once was 10-20 ms on
## a phone).
static func _farm_field(jobs: Array, f: Dictionary, local: PackedVector2Array, is_yard: bool, r: RandomNumberGenerator, skip: Array = [], later = null) -> void:
	var world := PackedVector2Array()
	for p in local:
		world.append(Kit.at(f, p.x, p.y))
	var inner_l := Geometry2D.offset_polygon(world, -5.0)
	if inner_l.is_empty():
		return
	var inner: PackedVector2Array = inner_l[0]
	var axis := _long_axis(inner)
	if is_yard:
		_farmyard(jobs, inner, axis, r)
	else:
		var bbx := Rect2(inner[0], Vector2.ZERO)
		for p in inner:
			bbx = bbx.expand(p)
		match (force_field if force_field >= 0 else r.randi() % 9):
			4:  # an orchard: trees in rows
				Kit.fill(jobs, inner, Color(GREENS[0], 0.1))
				var dirv := Vector2.from_angle(axis)
				var ac := dirv.orthogonal()
				var reach := bbx.size.length() * 0.5  # (the field's half diagonal covers it at any angle)
				var y := -reach
				while y < reach:  # a few rows a step: a big orchard is over a thousand drawings
					var y_end := minf(y + 18.0 * 4.0, reach)
					var rows := func(y0: float, y1: float) -> void:
						var yy := y0
						while yy < y1:
							var x := -reach
							while x < reach:
								var c := bbx.get_center() + dirv * x + ac * yy
								if Geometry2D.is_point_in_polygon(c, inner):
									Kit.tree(jobs, c, r.randf_range(5.0, 7.0), r, 0)
								x += 18.0
							yy += 18.0
					if later != null:
						later.call(rows.bind(y, y_end))
					else:
						rows.call(y, y_end)
					y = y_end
			5:  # a vineyard: rows of vines, dotted
				Kit.fill(jobs, inner, Color(SOIL, 0.08))
				_rows(jobs, inner, axis, 7.0, 1000, Color(SOIL, 0.25))
				var dirv := Vector2.from_angle(axis)
				var ac := dirv.orthogonal()
				var reach := bbx.size.length() * 0.5
				var y := -reach
				while y < reach:  # a few rows a step
					var y_end := minf(y + 7.0 * 6.0, reach)
					var vines := func(y0: float, y1: float) -> void:
						var segs := PackedVector2Array()
						var yy := y0
						while yy < y1:
							var x := -reach
							while x < reach:
								var c := bbx.get_center() + dirv * x + ac * yy
								if Geometry2D.is_point_in_polygon(c, inner):
									segs.append(c)
									segs.append(c + dirv * 2.0 + ac * 1.5)
								x += 5.0
							yy += 7.0
						if segs.size() > 1:
							jobs.append(["multi_c", segs, 2.0, Color(GREENS[2], 0.6)])
					if later != null:
						later.call(vines.bind(y, y_end))
					else:
						vines.call(y, y_end)
					y = y_end
			6:  # polytunnels: long white hoops in a row
				Kit.fill(jobs, inner, Color(SOIL, 0.06))
				var dirv := Vector2.from_angle(axis)
				var ac := dirv.orthogonal()
				var c0 := bbx.get_center()
				for kk in range(-3, 4):
					var c := c0 + ac * kk * 16.0
					var tun := Kit._obox(c, dirv, Vector2(minf(bbx.size.x, bbx.size.y) * 0.4, 6.0))
					var ok := true
					for q in tun:
						if not Geometry2D.is_point_in_polygon(q, inner):
							ok = false
					if not ok:
						continue
					var top := Kit.block(jobs, tun, 5.0, r, "plain")
					jobs.append(["fill", top, Color(WHITE, 0.95)])
					Kit.hatch(jobs, top, 4.0, axis + PI * 0.5, Color(PENCIL, 0.25), 0.7)
					jobs.append(["poly_c", closed(top), 1.0, Color(PENCIL, 0.7)])
			7:  # a pond in rough grass, with reeds
				Kit.fill(jobs, inner, Color(GREENS[0], 0.12))
				_stipple(jobs, inner, r, Color(GREENS[2], 0.45), 0.003)
				var c := bbx.get_center()
				var rr := minf(bbx.size.x, bbx.size.y) * 0.28
				var pond := PackedVector2Array()
				for kk in 20:
					var t := kk / 20.0 * TAU
					pond.append(c + Vector2(cos(t) * rr * 1.3, sin(t) * rr) * r.randf_range(0.88, 1.08))
				jobs.append(["fill", pond, SEA])
				jobs.append(["poly_c", closed(pond), 1.2, Color(SEA_INK, 0.6)])
				var reeds := PackedVector2Array()
				for kk in 14:
					var q := pond[r.randi() % pond.size()]
					reeds.append(q)
					reeds.append(q + Vector2(r.randf_range(-1.5, 1.5), -r.randf_range(3.0, 6.0)))
				jobs.append(["multi_c", reeds, 0.9, Color(GREENS[2], 0.7)])
			8:  # a round field watered by a centre pivot: rings of crop and the pivot arm
				Kit.fill(jobs, inner, Color(STRAW, 0.08))
				var c := bbx.get_center()
				var rr := minf(bbx.size.x, bbx.size.y) * 0.46
				jobs.append(["disc", c, rr, Color(GREENS[1], 0.22)])
				for kk in range(1, int(rr / 6.0)):
					jobs.append(["ring", c, kk * 6.0, 0.8, Color(GREENS[2], 0.35)])
				jobs.append(["poly_c", PackedVector2Array([c, c + Vector2.from_angle(r.randf() * TAU) * rr]), 1.4, Color(PENCIL, 0.7)])
				jobs.append(["disc", c, 2.5, Color(PENCIL, 0.8)])
			0:  # ploughed: brown furrows along the field's length
				Kit.fill(jobs, inner, Color(SOIL, 0.12))
				Kit.hatch(jobs, inner, 3.5, axis, Color(SOIL, 0.35), 1.0)
			1:  # crop rows, with the tractor's tramlines left bare every so often
				Kit.fill(jobs, inner, Color(GREENS[r.randi() % 3], 0.12))
				_rows(jobs, inner, axis, 5.0, 6, Color(GREENS[r.randi() % 3], 0.5))
			2:  # meadow: grass flecks and a few flowers
				Kit.fill(jobs, inner, Color(GREENS[0], 0.12))
				_stipple(jobs, inner, r, Color(GREENS[2], 0.5), 0.004)
				_stipple(jobs, inner, r, Color(0.85, 0.75, 0.25, 0.6), 0.0006)
			_:  # stubble after harvest, with round bales
				Kit.fill(jobs, inner, Color(STRAW, 0.14))
				Kit.hatch(jobs, inner, 4.0, axis, Color(STRAW, 0.4), 1.0)
				var bb := Rect2(inner[0], Vector2.ZERO)
				for p in inner:
					bb = bb.expand(p)
				for j in r.randi_range(3, 9):
					var c := Vector2(r.randf_range(bb.position.x, bb.end.x), r.randf_range(bb.position.y, bb.end.y))
					if Geometry2D.is_point_in_polygon(c, inner):
						jobs.append(["disc", c + SUN * 4.0, 5.0, Color(0.12, 0.12, 0.16, 0.1)])
						jobs.append(["disc", c, 5.0, Color(STRAW, 0.55)])
						jobs.append(["ring", c, 5.0, 1.0, Color(PENCIL, 0.7)])
						jobs.append(["ring", c, 2.4, 0.7, Color(PENCIL, 0.4)])
	if later != null:  # (after the rows above, as before: the hedge is drawn over the field)
		later.call(func(): _hedge(jobs, world, r, skip))
	else:
		_hedge(jobs, world, r, skip)


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for k in p.size():
		a += p[k].cross(p[(k + 1) % p.size()])
	return absf(a) * 0.5


static func _long_axis(p: PackedVector2Array) -> float:
	var best := 0.0
	var ang := 0.0
	for k in p.size():
		var e := p[(k + 1) % p.size()] - p[k]
		if e.length() > best:
			best = e.length()
			ang = e.angle()
	return ang


## Rows at `gap`, every `tram`-th pair left bare (where the tractor's wheels run).
static func _rows(jobs: Array, poly: PackedVector2Array, angle: float, gap: float, tram: int, col: Color) -> void:
	var dir := Vector2.from_angle(angle)
	var across := dir.orthogonal()
	var lo := INF
	var hi := -INF
	for p in poly:
		lo = minf(lo, p.dot(across))
		hi = maxf(hi, p.dot(across))
	var segs := PackedVector2Array()
	var k := 0
	var o := lo + gap * 0.5
	while o < hi:
		if k % tram != 0:
			var l := PackedVector2Array([across * o + dir * -5000.0, across * o + dir * 5000.0])
			for piece in Geometry2D.intersect_polyline_with_polygon(l, poly):
				if piece.size() >= 2:
					segs.append(piece[0])
					segs.append(piece[piece.size() - 1])
		o += gap
		k += 1
	if segs.size() > 1:
		jobs.append(["multi_c", segs, 1.1, col])


static func _stipple(jobs: Array, poly: PackedVector2Array, r: RandomNumberGenerator, col: Color, density: float) -> void:
	var bb := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bb = bb.expand(p)
	var segs := PackedVector2Array()
	for k in int(bb.get_area() * density):
		var c := Vector2(r.randf_range(bb.position.x, bb.end.x), r.randf_range(bb.position.y, bb.end.y))
		if Geometry2D.is_point_in_polygon(c, poly):
			segs.append(c)
			segs.append(c + Vector2(r.randf_range(-1.5, 1.5), -r.randf_range(1.5, 3.0)))
	if segs.size() > 1:
		jobs.append(["multi_c", segs, 1.0, col])


## A hedgerow round a field: a bumpy green line, trees standing in it here and there, and a gate.
static func _hedge(jobs: Array, poly: PackedVector2Array, r: RandomNumberGenerator, skip: Array = []) -> void:
	var gate_edge := r.randi() % poly.size()
	for k in poly.size():
		if k < skip.size() and skip[k]:
			continue  # (the field beyond draws this one)
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		var len := a.distance_to(b)
		var n := int(len / 6.0)
		var g0 := 0.4 if k == gate_edge else 2.0
		var hed := PackedVector2Array()
		for j in n + 1:
			var t := float(j) / maxf(1.0, n)
			if t > g0 and t < g0 + 16.0 / maxf(len, 1.0):
				if hed.size() > 1:
					jobs.append(["poly_c", hed, 2.0, Color(GREENS[2], 0.55)])
				hed = PackedVector2Array()
				continue
			hed.append(a.lerp(b, t) + (b - a).orthogonal().normalized() * absf(sin(j * 1.7)) * 2.2)
		if hed.size() > 1:
			jobs.append(["poly_c", hed, 2.0, Color(GREENS[2], 0.55)])
		var x := r.randf_range(20.0, 70.0)
		while x < len - 10.0:
			Kit.tree(jobs, a.lerp(b, x / len), r.randf_range(7.0, 12.0), r)
			x += r.randf_range(60.0, 130.0)


## A farmyard: the farmhouse, a long barn and a shed round a yard, a tractor, a silo.
static func _farmyard(jobs: Array, poly: PackedVector2Array, axis: float, r: RandomNumberGenerator) -> void:
	var u := Vector2.from_angle(axis)
	var nv := u.orthogonal()
	# the yard is laid out round (0, 0), 136 x 78 at full size (-60..76 along, -40..38 across); smaller in a
	# small field, so it stays inside the hedges
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in poly:
		var q := Vector2(p.dot(u), p.dot(nv))
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var k := minf(1.0, minf((hi.x - lo.x - 12.0) / 136.0, (hi.y - lo.y - 12.0) / 78.0))
	var mid := (lo + hi) * 0.5
	var c := u * mid.x + nv * mid.y - (u * 8.0 - nv * 1.0) * k  # (the layout's middle on the field's middle)
	Kit.fill(jobs, poly, Color(SOIL, 0.08))
	if k < 0.45:
		return  # (no room for a farmyard: just the yard's bare ground)
	var f := {"o": c - u * 60.0 * k - nv * 40.0 * k, "u": u, "n": nv, "w": 70.0 * k, "d": 50.0 * k}
	Kit.building(jobs, f, r, false)
	var barn := obox(c + u * 40.0 * k + nv * 10.0 * k, u, Vector2(36.0, 14.0) * k)
	Kit.shadow(jobs, barn, 22.0 * k)
	Kit.fill(jobs, barn, PAPER)
	Kit.hatch(jobs, barn, 4.0, axis + PI * 0.5, Color(0.62, 0.3, 0.24, 0.3), 1.2)
	Kit.hand(jobs, barn, r, 1.5, 0.85)
	var silo := c - u * 10.0 * k + nv * 30.0 * k
	jobs.append(["disc", silo + SUN * 16.0 * k, 8.0 * k, Color(0.12, 0.12, 0.16, 0.08)])
	jobs.append(["disc", silo, 8.0 * k, PAPER])
	jobs.append(["ring", silo, 8.0 * k, 1.4, Color(PENCIL, 0.85)])
	jobs.append(["ring", silo, 3.0 * k, 0.9, Color(PENCIL, 0.5)])
	var tractor := obox(c + u * 5.0 * k - nv * 20.0 * k, u, Vector2(6.0, 4.0))
	Kit.fill(jobs, tractor, Color(0.75, 0.2, 0.18, 0.5))
	Kit.hand(jobs, tractor, r, 1.0, 0.8)


# ---------------------------------------------------------------- stadium complexes

## A car park: kerbed edge, rows of bays with an aisle, most taken; a row of coaches on the bigger ones.
static func _lot(jobs: Array, lot: PackedVector2Array, u: Vector2, v: Vector2, r: RandomNumberGenerator) -> void:
	Kit.fill(jobs, lot, Color(0.85, 0.85, 0.84, 0.5))
	Kit.hand(jobs, lot, r, 1.2, 0.65)
	var o := lot[0]
	var len := lot[0].distance_to(lot[1])
	var dep := lot[0].distance_to(lot[3])
	var rows := int((dep - 6.0) / 46.0)
	for row in rows:
		var y0 := 6.0 + row * 46.0
		var x := 8.0
		var coaches := row == 0 and len > 300.0 and r.randf() < 0.5
		while x + (40.0 if coaches else 22.0) < len - 6.0:
			var bw := 40.0 if coaches else 22.0
			jobs.append(["poly_c", PackedVector2Array([o + u * x + v * y0, o + u * x + v * (y0 + 40.0)]), 0.8, Color(PENCIL, 0.4)])
			if r.randf() < 0.8:
				if coaches:
					var bus := obox(o + u * (x + bw * 0.5) + v * (y0 + 20.0), v, Vector2(19.0, 7.0))
					Kit.fill(jobs, bus, Color(WHITE, 0.95))
					Kit.hand(jobs, bus, r, 1.1, 0.8)
					Kit.hatch(jobs, obox(o + u * (x + bw * 0.5) + v * (y0 + 20.0), v, Vector2(15.0, 4.0)), 3.0, v.angle(), Color(Kit2.BOX_TINTS[1], 0.3), 1.0)
				else:
					Kit.car(jobs, o + u * (x + bw * 0.5) + v * (y0 + 20.0), v.angle() + (0.0 if row % 2 == 0 else PI), r)
			x += bw


# ---------------------------------------------------------------- airport

## A plane from above: a tapered fuselage, swept wings with engines slung under them, the tailplane and fin.
static func plane(jobs: Array, c: Vector2, ang: float, r: RandomNumberGenerator, wide: bool) -> void:
	var fwd := Vector2.from_angle(ang)
	var side := fwd.orthogonal()
	var L := r.randf_range(70.0, 84.0) if wide else r.randf_range(50.0, 62.0)
	var R := L * (0.065 if wide else 0.06)
	var span := L * (0.95 if wide else 0.9)
	var body := PackedVector2Array()
	for k in 14:  # nose to tail down one side, back up the other
		var t := k / 13.0
		var width := R * (sin(minf(t, 0.15) / 0.15 * PI * 0.5) if t < 0.15 else (1.0 if t < 0.7 else 1.0 - (t - 0.7) / 0.3 * 0.8))
		body.append(c + fwd * (L * 0.5 - t * L) + side * width)
	for k in range(13, -1, -1):
		var t := k / 13.0
		var width := R * (sin(minf(t, 0.15) / 0.15 * PI * 0.5) if t < 0.15 else (1.0 if t < 0.7 else 1.0 - (t - 0.7) / 0.3 * 0.8))
		body.append(c + fwd * (L * 0.5 - t * L) - side * width)
	var root := c + fwd * L * 0.05
	var wing := PackedVector2Array()
	for e: float in [1.0, -1.0]:
		wing.append_array(PackedVector2Array([root + side * e * R, root - fwd * L * 0.25 + side * e * span * 0.5, root - fwd * L * 0.32 + side * e * span * 0.5, root - fwd * L * 0.12 + side * e * R]))
	var wing_l := PackedVector2Array([wing[0], wing[1], wing[2], wing[3]])
	var wing_r := PackedVector2Array([wing[4], wing[5], wing[6], wing[7]])
	var tail_root := c - fwd * L * 0.4
	var tail := PackedVector2Array([tail_root + side * R * 0.5, tail_root - fwd * L * 0.08 + side * span * 0.17, tail_root - fwd * L * 0.11 + side * span * 0.17, tail_root - fwd * L * 0.07, tail_root - fwd * L * 0.11 - side * span * 0.17, tail_root - fwd * L * 0.08 - side * span * 0.17, tail_root - side * R * 0.5])
	for part in [wing_l, wing_r, tail, body]:
		var moved := PackedVector2Array()
		for q in part:
			moved.append(q + SUN * 10.0)
		Kit.fill(jobs, moved, Color(0.12, 0.12, 0.16, 0.07))
	for part in [wing_l, wing_r, tail, body]:
		Kit.fill(jobs, part, PAPER)
		jobs.append(["poly_c", closed(part), 1.1, Color(PENCIL, 0.85)])
	for e: float in ([-1.0, 1.0] if not wide else [-1.0, -0.55, 0.55, 1.0]):  # engines under the wings
		var at := root - fwd * L * 0.1 + side * e * span * (0.32 if wide else 0.18)
		jobs.append(["poly_c", closed(obox(at + fwd * 3.0, fwd, Vector2(5.0, 2.0))), 1.0, Color(PENCIL, 0.8)])
	jobs.append(["poly_c", PackedVector2Array([c - fwd * L * 0.38, c - fwd * L * 0.5]), 1.6, Color(HULLS[r.randi() % HULLS.size()], 0.85)])  # the fin, edge on
