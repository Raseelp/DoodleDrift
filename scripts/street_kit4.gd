extends RefCounted
## The street world's kit, part four (2026-11-27): things that stand up off the page (Kit.block's depth),
## homes with garages and gardens, three kinds of industrial building, tanks and chimneys as cylinders,
## skyscrapers that read as tall, stadiums in three sizes, airport layouts, railway stations and roadblocks.

const Kit = preload("res://scripts/street_kit.gd")
const Kit2 = preload("res://scripts/street_kit2.gd")
const Kit3 = preload("res://scripts/street_kit3.gd")
const PENCIL := Kit.PENCIL
const SUN := Kit.SUN
const LIFT := Kit.LIFT
const PAPER := Color(0.98, 0.975, 0.96, 0.96)
const WHITE := Color(0.97, 0.97, 0.95)
const RED := Color(0.78, 0.2, 0.18)
const YELLOW := Color(0.9, 0.72, 0.15)
const GRASS := Color(0.4, 0.62, 0.34)
const POOL := Color(0.45, 0.72, 0.88)
const TILES := [Color(0.72, 0.38, 0.28), Color(0.4, 0.42, 0.48), Color(0.55, 0.32, 0.26), Color(0.3, 0.36, 0.42)]


static func closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q


static func sub(f: Dictionary, x: float, y: float, w: float, d: float) -> Dictionary:
	return {"o": Kit.at(f, x, y), "u": f["u"], "n": f["n"], "w": w, "d": d}


## A round thing standing up: its side between the ground circle and the lifted top (shaded, with vertical
## seams), and the top's outline. Returns the top's centre.
static func cylinder(jobs: Array, c: Vector2, rad: float, h: float, r: RandomNumberGenerator, top_fill := PAPER) -> Vector2:
	var top := c + LIFT * h
	var ring := PackedVector2Array()
	var ring_t := PackedVector2Array()
	for k in 24:
		var t := k / 24.0 * TAU
		ring.append(c + Vector2(cos(t), sin(t)) * rad)
		ring_t.append(top + Vector2(cos(t), sin(t)) * rad)
	var hull := Geometry2D.convex_hull(ring + ring_t)
	var sh := PackedVector2Array()
	for q in ring:
		sh.append(q + SUN * h)
	jobs.append(["fill", Geometry2D.convex_hull(ring + sh), Color(0.12, 0.12, 0.16, 0.08)])
	jobs.append(["fill", hull, Color(0.9, 0.89, 0.87, 0.97)])
	var seams := PackedVector2Array()
	for k in range(0, 24, 2):  # vertical seams on the near side, the far ones hidden
		var q := ring[k]
		if (q - c).dot(-LIFT.normalized()) > rad * 0.1:
			seams.append(q)
			seams.append(q + LIFT * h)
	jobs.append(["multi_c", seams, 0.6, Color(PENCIL, 0.25)])
	Kit.hatch(jobs, hull, 4.0, LIFT.angle(), Color(PENCIL, 0.1), 0.8)
	jobs.append(["poly_c", closed(hull), 1.3, Color(PENCIL, 0.8)])
	jobs.append(["disc", top, rad, top_fill])
	jobs.append(["ring", top, rad, 1.3, Color(PENCIL, 0.85)])
	return top


# ---------------------------------------------------------------- homes

## Homes on a plot: one house, or two side by side on a wide plot. Each has a garden (lawn, a hedge or a
## picket fence, a tree or two), a house standing up with a pitched roof in tiles and a chimney, a garage
## (built on or standing at the back) with a driveway to it from the street (a car on some), a front path, and
## at the back a patio with sometimes a pool, a shed or a trampoline.
static func homes(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var n := 2 if w > 175.0 else 1
	var sw := w / n
	for k in n:
		_home(jobs, sub(f, k * sw, 0, sw, d), r)


static func _home(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	if not Kit.old:
		_stand_home(jobs, f, r)
		return
	var w: float = f["w"]
	var d: float = f["d"]
	var lawn := Kit.rect(f, 3, 3, w - 3, d - 3)
	Kit.hatch(jobs, lawn, 6.0, Vector2(f["u"]).angle() + 0.9, Color(GRASS, 0.18), 1.4)
	if r.randf() < 0.5:  # hedge round the sides and back
		var hed := PackedVector2Array([Kit.at(f, 3, 3), Kit.at(f, 3, d - 3), Kit.at(f, w - 3, d - 3), Kit.at(f, w - 3, 3)])
		jobs.append(["poly_c", hed, 3.0, Color(GRASS, 0.45)])
	else:  # a picket fence
		var segs := PackedVector2Array()
		for e in [[Vector2(3, 3), Vector2(3, d - 3)], [Vector2(3, d - 3), Vector2(w - 3, d - 3)], [Vector2(w - 3, d - 3), Vector2(w - 3, 3)]]:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			segs.append(Kit.at(f, a.x, a.y))
			segs.append(Kit.at(f, b.x, b.y))
			var steps := int(a.distance_to(b) / 5.0)
			for j in steps:
				var q: Vector2 = a.lerp(b, float(j) / steps)
				var pq := Kit.at(f, q.x, q.y)
				segs.append(pq)
				segs.append(pq + Vector2(0, -2.5))
		jobs.append(["multi_c", segs, 0.8, Color(PENCIL, 0.5)])
	var garage_left := r.randf() < 0.5
	var gw := 24.0
	var hw := minf(w - gw - 22.0, r.randf_range(52.0, 78.0))
	var hd := minf(d * 0.42, r.randf_range(44.0, 60.0))
	var hy := r.randf_range(26.0, 40.0)
	var hx := (w - hw - gw) * 0.5 + (gw if garage_left else 0.0)
	var gx := hx - gw if garage_left else hx + hw
	var detached := r.randf() < 0.3 and hy + hd + 48.0 < d - 6.0  # (behind the house only if the plot is deep enough)
	var gy := hy + (hd + 18.0 if detached else 4.0)
	# the driveway from the street to the garage door, and a car on it sometimes
	var dw := PackedVector2Array([Kit.at(f, gx + 3, 0), Kit.at(f, gx + gw - 3, 0), Kit.at(f, gx + gw - 3, gy), Kit.at(f, gx + 3, gy)])
	jobs.append(["fill", dw, Color(0.82, 0.8, 0.76, 0.8)])
	Kit.hand(jobs, dw, r, 0.9, 0.45)
	if r.randf() < 0.55 and gy > 44.0:
		Kit.car(jobs, Kit.at(f, gx + gw * 0.5, gy * 0.45), Vector2(f["n"]).angle(), r)
	jobs.append(["poly_c", PackedVector2Array([Kit.at(f, hx + hw * 0.5, 0), Kit.at(f, hx + hw * 0.5, hy)]), 2.2, Color(0.8, 0.78, 0.74, 0.9)])  # the path
	# the garage: low, flat roof
	var gfoot := Kit.rect(f, gx, gy, gx + gw, gy + 30.0)
	Kit.shadow(jobs, gfoot, 10.0)
	var groof := Kit.block(jobs, gfoot, 10.0, r, "plain")
	jobs.append(["fill", groof, PAPER])
	Kit.hand(jobs, groof, r, 1.2, 0.8)
	# the house, with a pitched roof in tiles and a chimney
	var hfoot := Kit.rect(f, hx, hy, hx + hw, hy + hd)
	var h := r.randf_range(16.0, 22.0)
	Kit.shadow(jobs, hfoot, h + 8.0)
	var hroof := Kit.block(jobs, hfoot, h, r, "windows")
	jobs.append(["fill", hroof, PAPER])
	var lf := Kit.lifted(f, h)
	var tile: Color = TILES[r.randi() % TILES.size()]
	Kit.hatch(jobs, hroof, 3.0, Vector2(f["u"]).angle() + PI * 0.5, Color(tile, 0.3), 1.4)
	Kit._pitched(jobs, lf, hx, hy, hx + hw, hy + hd, r)
	Kit.hand(jobs, hroof, r, 1.5, 0.9)
	var ch := Kit.at(lf, hx + hw * r.randf_range(0.2, 0.8), hy + hd * 0.3)
	var chf := Kit._obox(ch, f["u"], Vector2(3.5, 3.0))
	var chr := Kit.block(jobs, chf, 6.0, r, "brick")
	jobs.append(["fill", chr, Color(0.7, 0.45, 0.38, 0.9)])
	Kit.hand(jobs, chr, r, 0.9, 0.85)
	# the back garden
	var by := hy + hd + 14.0
	if by + 24.0 < d - 6.0:
		var patio := Kit.rect(f, hx + 4, hy + hd + 2, hx + hw - 4, hy + hd + 12)
		jobs.append(["fill", patio, Color(0.82, 0.8, 0.76, 0.7)])
		var extra := r.randi() % 4
		var bx := r.randf_range(8.0, maxf(9.0, w - 46.0))
		match extra:
			0:  # a pool
				var pool := Kit.rect(f, bx, by + 6, bx + 34, by + 22)
				jobs.append(["fill", pool, Color(POOL, 0.6)])
				Kit.hand(jobs, pool, r, 1.2, 0.8)
				Kit.line(jobs, Kit.at(f, bx + 6, by + 9), Kit.at(f, bx + 12, by + 9), r, 1.0, 0.7, WHITE)
			1:  # a shed
				var sf := Kit.rect(f, bx, by + 4, bx + 16, by + 16)
				var sr := Kit.block(jobs, sf, 8.0, r, "plain")
				jobs.append(["fill", sr, Color(0.62, 0.5, 0.36, 0.6)])
				Kit.hand(jobs, sr, r, 1.0, 0.8)
			2:  # a trampoline
				jobs.append(["ring", Kit.at(f, bx + 12, by + 14), 10.0, 1.2, Color(PENCIL, 0.7)])
				jobs.append(["disc", Kit.at(f, bx + 12, by + 14), 8.0, Color(0.2, 0.2, 0.24, 0.25)])
			_:  # a washing line
				Kit.line(jobs, Kit.at(f, bx, by + 10), Kit.at(f, bx + 40, by + 12), r, 0.7, 0.6)
				for j in 4:
					var q := Kit.at(f, bx + 6 + j * 9, by + 11)
					jobs.append(["fill", Kit._obox(q, f["u"], Vector2(3, 2.5)), Color(Kit2.BOX_TINTS[j], 0.6)])
	for j in r.randi_range(1, 2):  # trees in the garden
		var tx := r.randf_range(10.0, w - 10.0)
		var ty := r.randf_range(by, maxf(by + 1.0, d - 12.0)) if r.randf() < 0.6 else r.randf_range(6.0, 18.0)
		Kit.tree(jobs, Kit.at(f, tx, ty), r.randf_range(8.0, 14.0), r)


static func _stand_home(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var nv: Vector2 = f["n"]
	var lawn := Kit.rect(f, 3, 3, w - 3, d - 3)
	Kit.fill(jobs, lawn, Color(GRASS, 0.2))
	var round_: Array = [[Vector2(3, d - 3), Vector2(w - 3, d - 3)], [Vector2(3, 3), Vector2(3, d - 3)], [Vector2(w - 3, 3), Vector2(w - 3, d - 3)]]
	var hedged := r.randf() < 0.5
	var leaf: Color = Kit.LEAVES[r.randi() % 4]
	for e: Array in round_:
		var a := Kit.at(f, e[0].x, e[0].y)
		var b := Kit.at(f, e[1].x, e[1].y)
		for c: Array in Kit.cut(a, b):
			Kit.stand(jobs, Kit._obox((c[0] + c[1]) * 0.5, (b - a).normalized(), Vector2((c[0] as Vector2).distance_to(c[1]) * 0.5, 3.0)), 8.0, func(pen) -> void:
				if hedged:
					pen.hedge(c[0], c[1], 6.0, 8.0, leaf)
				else:
					pen.fence(c[0], c[1], 8.0, 7.0, 2))
	var left := r.randf() < 0.5
	var gw := 24.0
	var hw := minf(w - gw - 22.0, r.randf_range(52.0, 78.0))
	var hd := minf(d * 0.42, r.randf_range(44.0, 60.0))
	var hy := r.randf_range(26.0, 40.0)
	var hx := (w - hw - gw) * 0.5 + (gw if left else 0.0)
	var gx := hx - gw if left else hx + hw
	var dw := PackedVector2Array([Kit.at(f, gx + 3, 0), Kit.at(f, gx + gw - 3, 0), Kit.at(f, gx + gw - 3, hy + 4.0), Kit.at(f, gx + 3, hy + 4.0)])
	jobs.append(["fill", dw, Color(0.82, 0.8, 0.76, 0.8)])
	Kit.hand(jobs, dw, r, 0.9, 0.45)
	jobs.append(["poly_c", PackedVector2Array([Kit.at(f, hx + hw * 0.5, 0), Kit.at(f, hx + hw * 0.5, hy)]), 3.0, Color(0.8, 0.76, 0.68, 0.9)])  # the path
	if r.randf() < 0.6 and hy > 34.0:
		Kit.car(jobs, Kit.at(f, gx + gw * 0.5, 19.0), nv.angle(), r)
	var tint: Color = [Color(0.96, 0.9, 0.76), Color(0.93, 0.78, 0.62), Color(0.8, 0.88, 0.9), Color(0.95, 0.94, 0.9), Color(0.86, 0.56, 0.44)][r.randi() % 5]
	var tile: Color = [Color(0.86, 0.46, 0.34), Color(0.56, 0.62, 0.72), Color(0.74, 0.52, 0.4), Color(0.5, 0.64, 0.56)][r.randi() % 4]
	var h := minf(r.randf_range(18.0, 26.0), maxf(16.0, Kit.most))
	var rise := minf(hw, hd) * 0.32
	var house := Kit.rect(f, hx, hy, hx + hw, hy + hd)
	var gar := Kit.rect(f, gx, hy + 4.0, gx + gw, hy + 36.0)
	Kit.shadow(jobs, house, h + rise)
	Kit.shadow(jobs, gar, 14.0)
	Kit.stand(jobs, gar, 14.0, func(pen) -> void:
		pen.box(gar, 0.0, 13.0, 9, tint, Color(0.86, 0.85, 0.8), 2.0)
		if nv.dot(pen.away) > 0.0:  # its door
			pen.panel(gar[0].lerp(gar[1], 0.14), gar[0].lerp(gar[1], 0.86), 0.0, 10.0, -nv, Color(0.7, 0.76, 0.8), 0.2, 1.4))
	var hip: float = [1.0, 0.0, 0.0][r.randi() % 3]
	var up := r.randf_range(0.2, 0.8)
	var paint: Color = [Color(0.8, 0.3, 0.26), Color(0.3, 0.46, 0.66), Color(0.36, 0.56, 0.42)][r.randi() % 3]
	Kit.stand(jobs, house, h + rise, func(pen) -> void:
		pen.box(house, 0.0, h, 0, tint, tile, 2.4)
		if nv.dot(pen.away) > 0.0:  # the front door
			pen.panel(Kit.at(f, hx + hw * 0.5 - 4.0, hy), Kit.at(f, hx + hw * 0.5 + 4.0, hy), 0.0, 12.0, -nv, paint, 0.2, 1.6)
		var eaves := Kit.rect(f, hx - 3.0, hy - 3.0, hx + hw + 3.0, hy + hd + 3.0)
		pen.pitched(eaves, h - 1.0, rise, tile, hip, tint, 2.4)
		var ch := Kit.at(f, hx + hw * up, hy + hd * 0.42)
		pen.small_box(Kit._obox(ch, u, Vector2(4, 3.5)), h + rise * 0.5, h + rise + 9.0, 8, Color(0.82, 0.48, 0.38), Color(0.35, 0.32, 0.34), 1.6))
	var by := hy + hd + 14.0
	if by + 24.0 < d - 6.0:
		jobs.append(["fill", Kit.rect(f, hx + 4, hy + hd + 2, hx + hw - 4, hy + hd + 12), Color(0.82, 0.8, 0.76, 0.7)])
		var bx := r.randf_range(8.0, maxf(9.0, w - 46.0))
		match r.randi() % 4:
			0:  # a pool
				var pool := Kit.rect(f, bx, by + 6, bx + 34, by + 22)
				jobs.append(["fill", Kit.rect(f, bx - 4, by + 2, bx + 38, by + 26), Color(0.9, 0.87, 0.8, 0.8)])
				jobs.append(["fill", pool, Color(POOL, 0.8)])
				Kit.hand(jobs, pool, r, 1.4, 0.8)
				for j in 3:
					Kit.line(jobs, Kit.at(f, bx + 5 + j * 9, by + 10 + j * 3), Kit.at(f, bx + 12 + j * 9, by + 10 + j * 3), r, 1.2, 0.8, WHITE)
			1:  # a shed
				var sf := Kit.rect(f, bx, by + 4, bx + 18, by + 17)
				Kit.shadow(jobs, sf, 12.0)
				Kit.stand(jobs, sf, 15.0, func(pen) -> void:
					pen.small_box(sf, 0.0, 10.0, 9, Color(0.76, 0.58, 0.4), Color(0.6, 0.46, 0.36), 1.6)
					pen.pitched(sf, 10.0, 5.0, Color(0.6, 0.46, 0.38), 0.0, Color(0.76, 0.58, 0.4), 1.5, 11))
			2:  # a trampoline
				var tp := Kit.at(f, bx + 13, by + 14)
				jobs.append(["disc", tp + Kit.SUN * 5.0, 11.0, Color(0.12, 0.12, 0.16, 0.1)])
				Kit.stand(jobs, Kit._obox(tp, u, Vector2(11, 11)), 7.0, func(pen) -> void:
					for j in 6:
						pen.upright(tp + Vector2.from_angle(j * TAU / 6.0) * 10.0, 0.0, 6.0, 1.1, pen.across)
					pen.disc(tp, 11.0, 6.0, Color(0.36, 0.56, 0.8))
					pen.disc(tp, 8.5, 6.2, Color(0.28, 0.28, 0.34))
					pen.trace(pen.ring(tp, 11.0, 14), [6.2], 1.6))
			_:  # a washing line
				var a := Kit.at(f, bx, by + 12)
				var b := Kit.at(f, bx + 42, by + 12)
				Kit.stand(jobs, Kit.rect(f, bx, by + 10, bx + 42, by + 14), 18.0, func(pen) -> void:
					pen.upright(a, 0.0, 18.0, 1.4, pen.across)
					pen.upright(b, 0.0, 18.0, 1.4, pen.across)
					pen.stroke(a, b, 17.0, 17.0, pen.away * 0.8, 0.0)
					for j in 4:
						var q := a.lerp(b, 0.12 + j * 0.21)
						pen.panel(q, q + u * 6.5, 7.0, 16.5, -nv if nv.dot(pen.away) > 0.0 else nv, (Kit2.BOX_TINTS[j] as Color).lightened(0.2), 0.0, 1.0))
	for j in r.randi_range(1, 3):  # trees in the garden
		var ty := r.randf_range(by, maxf(by + 1.0, d - 12.0)) if r.randf() < 0.7 else r.randf_range(8.0, 16.0)
		Kit.tree(jobs, Kit.at(f, r.randf_range(10.0, w - 10.0) if ty > by else (gx + gw * 0.5 + (w * 0.5 if left else -w * 0.5)), ty), r.randf_range(9.0, 14.0), r)


# ---------------------------------------------------------------- industry

static func _stand_warehouse(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var nv: Vector2 = f["n"]
	var back_seen := nv.dot(-LIFT.normalized()) > 0.0  # the loading side is the one you see
	var y0 := 8.0 if back_seen else d * 0.32
	var y1 := d * 0.66 if back_seen else d - 6.0
	var foot := Kit.rect(f, 6.0, y0, w - 6.0, y1)
	var h := minf(r.randf_range(26.0, 34.0), maxf(18.0, Kit.most))
	var tint: Color = [Color(0.66, 0.78, 0.86), Color(0.92, 0.82, 0.62), Color(0.78, 0.84, 0.74), Color(0.88, 0.66, 0.54)][r.randi() % 4]
	var roof: Color = [Color(0.82, 0.86, 0.88), Color(0.88, 0.84, 0.76), Color(0.78, 0.8, 0.78)][r.randi() % 3]
	Kit.fill(jobs, Kit.rect(f, 6.0, y1 if back_seen else 3.0, w - 6.0, d - 4.0 if back_seen else y0), Color(0.82, 0.82, 0.8, 0.45))
	Kit.shadow(jobs, foot, h)
	var curved := r.randf() < 0.5
	var out := nv if back_seen else -nv
	var gaps: Array = []
	var x := 16.0
	while x + 14.0 < w - 8.0:
		gaps.append(x)
		x += r.randf_range(26.0, 34.0)
	Kit.stand(jobs, foot, h + 12.0, func(pen) -> void:
		pen.box(foot, 0.0, h, 11, tint, roof, 3.2)
		for gap: float in gaps:  # roller doors along the loading side
			var a := Kit.at(f, gap, y1 if back_seen else y0)
			pen.panel(a, a + u * 15.0, 0.0, 15.0, out, Color(0.94, 0.93, 0.88), 0.1, 1.6)
			for j in range(1, 4):
				pen.level(a + out, a + u * 15.0 + out, j * 4.0, 0.6, out.angle())
		if curved:
			pen.barrel(foot, h, 11.0, roof, 2.6, int(w / 26.0), tint)
		else:
			pen.pitched(foot, h, 9.0, roof, 0.0, tint, 2.8, 11)
			for j in int(w / 60.0):  # ventilators along the ridge
				var q := Kit.at(f, (j + 0.5) * w / int(w / 60.0), (y0 + y1) * 0.5)
				pen.small_box(Kit._obox(q, u, Vector2(8, 4)), h + 7.0, h + 14.0, 10, Color(0.7, 0.8, 0.86), Color(0.8, 0.86, 0.9), 1.6))
	for gap: float in gaps:
		var fits := y1 + 54.0 < d - 2.0 if back_seen else y0 - 54.0 > 2.0
		if fits and r.randf() < 0.6:
			var at := Kit.at(f, gap + 7.5, y1 + 24.0 if back_seen else y0 - 24.0)
			var c1: Color = (Kit2.BOX_TINTS[r.randi() % 4] as Color).lightened(0.15)
			var c2: Color = [Color(0.95, 0.94, 0.9), (Kit2.BOX_TINTS[r.randi() % 6] as Color).lightened(0.15)][r.randi() % 2]
			Kit.fill(jobs, Kit._obox(at + Kit.SUN * 8.0, out, Vector2(24, 7)), Color(0.12, 0.12, 0.16, 0.1))
			Kit.stand(jobs, Kit._obox(at, out, Vector2(24, 7)), 17.0, func(pen) -> void: pen.lorry(at, out, 0.0, c1, c2, 36.0))


static func _stand_shed(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var nv: Vector2 = f["n"]
	var ox := r.randf() < 0.5
	var off_w := minf(46.0, w * 0.25)
	var x0 := 6.0 + (off_w if ox else 0.0)
	var x1 := w - 6.0 - (0.0 if ox else off_w)
	var y0 := r.randf_range(14.0, 28.0)
	var y1 := minf(y0 + d * r.randf_range(0.55, 0.8), d - 6.0)
	var foot := Kit.rect(f, x0, y0, x1, y1)
	var h := minf(r.randf_range(24.0, 32.0), maxf(18.0, Kit.most))
	var office := Kit.rect(f, 6.0 if ox else x1, y0 + 4, (6.0 if ox else x1) + off_w, y0 + 4 + (y1 - y0) * 0.5)
	Kit.shadow(jobs, foot, h + 8.0)
	Kit.shadow(jobs, office, 24.0)
	var tint: Color = [Color(0.86, 0.6, 0.46), Color(0.7, 0.8, 0.86), Color(0.9, 0.8, 0.58)][r.randi() % 3]
	Kit.stand(jobs, foot, h + 10.0, func(pen) -> void:
		pen.box(foot, 0.0, h, 11, tint, Color(0.86, 0.85, 0.8), 3.0)
		var n := maxi(3, int((y1 - y0) / 20.0))
		var step := (y1 - y0) / n
		for j in n:  # the saw teeth, the far ones first: a glass face and a sloping roof each
			var k := n - 1 - j if nv.dot(pen.away) > 0.0 else j
			var ya := y0 + k * step
			var yb := ya + step
			var glass := ya if nv.dot(pen.away) > 0.0 else yb
			var low := yb if nv.dot(pen.away) > 0.0 else ya
			var a := Kit.at(f, x0, glass)
			var b := Kit.at(f, x1, glass)
			var a2 := Kit.at(f, x0, low)
			var b2 := Kit.at(f, x1, low)
			var l := (x1 - x0) / 200.0
			var top := h + 12.0
			pen.quad([a2, b2, b, a], [h, h, top, top], [Vector2(0, 0), Vector2(l, 0), Vector2(l, 0.1), Vector2(0, 0.1)], 11, Color(0.8, 0.78, 0.74), [0.35, 0.35, 0.15, 0.15])
			pen.quad([a, b, b, a], [h, h, top, top], [Vector2(0, 0.5), Vector2(l * 0.8, 0.5), Vector2(l * 0.8, 0.45), Vector2(0, 0.45)], 1, Color(0.5, 0.72, 0.88), [0.2, 0.2, 0.0, 0.0])
			for q: Vector2 in [a, b]:
				pen.upright(q, h, top, 1.8, pen.across)
			pen.line(a, b, top, top, 2.4)
			pen.line(a, b, h, h, 1.6)
			pen.line(a, a2, top, h, 1.6)
			pen.line(b, b2, top, h, 1.6))
	Kit.stand(jobs, office, 24.0, func(pen) -> void:
		pen.box(office, 0.0, 24.0, 1, Color(0.66, 0.82, 0.92), Color(0.9, 0.88, 0.82), 2.6)
		Kit._stand_roof(pen, office, 24.0, u, r))


## A distribution warehouse: long and low, its loading side lined with roller doors and trucks backed up to
## them, a barrel roof (curved ribs across it and a crown line along it) with skylight strips.
static func warehouse(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	if not Kit.old:
		_stand_warehouse(jobs, f, r)
		return
	var w: float = f["w"]
	var d: float = f["d"]
	var x0 := 6.0
	var x1 := w - 6.0
	# the loading side is the one you see (its doors show on the wall facing you), so the yard goes there
	var back_seen := Vector2(f["n"]).dot(-LIFT.normalized()) > 0.0
	var y0 := 8.0 if back_seen else d * 0.32
	var y1 := d * 0.66 if back_seen else d - 6.0
	var foot := Kit.rect(f, x0, y0, x1, y1)
	var h := r.randf_range(24.0, 32.0)
	Kit.shadow(jobs, foot, h)
	var roof := Kit.block(jobs, foot, h, r, "doors")
	jobs.append(["fill", roof, PAPER])
	var lf := Kit.lifted(f, h)
	var ribs := PackedVector2Array()
	var x := x0 + 8.0
	while x < x1 - 4.0:  # ribs across, bowed a little at the crown
		var pts := [Kit.at(lf, x, y0 + 2), Kit.at(lf, x + 1.5, (y0 + y1) * 0.5), Kit.at(lf, x, y1 - 2)]
		ribs.append(pts[0])
		ribs.append(pts[1])
		ribs.append(pts[1])
		ribs.append(pts[2])
		x += 10.0
	jobs.append(["multi_c", ribs, 0.6, Color(PENCIL, 0.3)])
	Kit.line(jobs, Kit.at(lf, x0 + 4, (y0 + y1) * 0.5), Kit.at(lf, x1 - 4, (y0 + y1) * 0.5), r, 1.1, 0.6)
	for k in 3:  # skylight strips
		var sx := lerpf(x0, x1, (k + 1) / 4.0)
		var sky := Kit.rect(lf, sx - 14, y0 + 6, sx + 14, (y0 + y1) * 0.5 - 4)
		jobs.append(["fill", sky, Color(Kit3.SEA_INK, 0.15)])
		Kit.hand(jobs, sky, r, 0.8, 0.5)
	Kit.hand(jobs, roof, r, 1.7, 0.9)
	# the yard in front: trucks at the doors (cab and trailer), a fence
	x = x0 + 10.0
	while x + 14.0 < x1:
		var fits := y1 + 52.0 < d - 2.0 if back_seen else y0 - 52.0 > 2.0  # (not out over the pavement or the next plot)
		if fits and r.randf() < 0.6:
			var ty := y1 + 2.0 if back_seen else y0 - 40.0
			var trailer := Kit.rect(f, x, ty, x + 12, ty + 38)
			jobs.append(["fill", trailer, Color(WHITE, 0.95)])
			Kit.hand(jobs, trailer, r, 1.0, 0.75)
			var cy := ty + 40.0 if back_seen else ty - 12.0
			var cab := Kit.rect(f, x + 1, cy, x + 11, cy + 10)
			jobs.append(["fill", cab, Color(Kit2.BOX_TINTS[r.randi() % 4], 0.6)])
			Kit.hand(jobs, cab, r, 1.0, 0.8)
		x += r.randf_range(24.0, 34.0)


## A factory shed: a sawtooth roof whose steep faces are glazed (blue) and shallow ones hatched, roof vents,
## and a two-storey office block with windows on one end.
static func shed(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	if not Kit.old:
		_stand_shed(jobs, f, r)
		return
	var w: float = f["w"]
	var d: float = f["d"]
	var ox := r.randf_range(0.0, 1.0) < 0.5
	var off_w := minf(46.0, w * 0.25)
	var x0 := 6.0 + (off_w if ox else 0.0)
	var x1 := w - 6.0 - (0.0 if ox else off_w)
	var y0 := r.randf_range(14.0, 28.0)
	var y1 := minf(y0 + d * r.randf_range(0.55, 0.8), d - 6.0)
	var foot := Kit.rect(f, x0, y0, x1, y1)
	var h := r.randf_range(26.0, 34.0)
	Kit.shadow(jobs, foot, h)
	var roof := Kit.block(jobs, foot, h, r, "plain")
	jobs.append(["fill", roof, PAPER])
	var lf := Kit.lifted(f, h)
	var tooth := r.randf_range(14.0, 20.0)
	var y := y0
	while y < y1 - 2.0:  # the teeth run along the shed: a glazed strip then a sloped one
		var ye := minf(y + tooth, y1)
		var glass := Kit.rect(lf, x0 + 2, y, x1 - 2, y + tooth * 0.3)
		jobs.append(["fill", glass, Color(Kit3.SEA_INK, 0.22)])
		Kit.hatch(jobs, Kit.rect(lf, x0 + 2, y + tooth * 0.3, x1 - 2, ye), 3.0, Vector2(f["u"]).angle(), Color(PENCIL, 0.16), 0.8)
		Kit.line(jobs, Kit.at(lf, x0, ye), Kit.at(lf, x1, ye), r, 1.0, 0.6)
		y = ye
	for k in r.randi_range(2, 4):  # roof vents
		jobs.append(["ring", Kit.at(lf, r.randf_range(x0 + 8, x1 - 8), r.randf_range(y0 + 6, y1 - 6)), 3.0, 1.0, Color(PENCIL, 0.7)])
	Kit.hand(jobs, roof, r, 1.7, 0.9)
	var ofx := 6.0 if ox else x1
	var office := Kit.rect(f, ofx, y0 + 4, ofx + off_w, y0 + 4 + (y1 - y0) * 0.5)
	Kit.shadow(jobs, office, 22.0)
	var oroof := Kit.block(jobs, office, 20.0, r, "glass")
	jobs.append(["fill", oroof, PAPER])
	Kit.hand(jobs, oroof, r, 1.3, 0.85)


# ---------------------------------------------------------------- skyscrapers

## A skyscraper: a podium, then the tower rising from it in setback stages, glass all the way (floors and
## mullions), each stage lifted further, a very long shadow, and on top a helipad, a spire or the plant.
## `landmark`: the tallest kind; otherwise a city tower that fits a plot.
static func skyscraper(jobs: Array, f: Dictionary, r: RandomNumberGenerator, landmark: bool) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var total := r.randf_range(220.0, 340.0) if landmark else r.randf_range(110.0, 170.0)
	var base := Kit.rect(f, 2, 2, w - 2, d - 2)
	Kit.shadow(jobs, base, total)
	var podium_h := r.randf_range(18.0, 26.0)
	var proof := Kit.block(jobs, base, podium_h, r, "windows")
	jobs.append(["fill", proof, PAPER])
	Kit.hand(jobs, proof, r, 1.6, 0.85)
	var inset := minf(w, d) * r.randf_range(0.1, 0.16)
	var hsum := podium_h
	var stages := r.randi_range(2, 3) if landmark else r.randi_range(1, 2)
	var left := total - podium_h
	for s in stages:
		var sh := left * (0.6 if s < stages - 1 else 1.0)
		left -= sh
		var lf := Kit.lifted(f, hsum)
		var foot := Kit.rect(lf, inset, inset, w - inset, d - inset)
		var roof := Kit.block(jobs, foot, sh, r, "glass")
		jobs.append(["fill", roof, PAPER])
		Kit.hand(jobs, roof, r, 1.6, 0.9)
		hsum += sh
		inset += minf(w, d) * r.randf_range(0.06, 0.1)
	var lf2 := Kit.lifted(f, hsum)
	var c := Kit.at(lf2, w * 0.5, d * 0.5)
	var top_half := minf(w, d) * 0.5 - inset
	match r.randi() % 3:
		0:  # helipad
			jobs.append(["ring", c, maxf(6.0, top_half * 0.7), 1.6, Color(PENCIL, 0.8)])
			var u: Vector2 = f["u"]
			var v: Vector2 = f["n"]
			var s := maxf(4.0, top_half * 0.32)
			for e: float in [-0.5, 0.5]:
				Kit.line(jobs, c + u * s * e - v * s, c + u * s * e + v * s, r, 2.0, 0.8)
			Kit.line(jobs, c - u * s * 0.5, c + u * s * 0.5, r, 2.0, 0.8)
		1:  # a spire with its shadow
			var tip := c + LIFT * 60.0
			jobs.append(["poly_c", PackedVector2Array([c, tip]), 1.6, Color(PENCIL, 0.85)])
			jobs.append(["poly_c", PackedVector2Array([Kit.at(f, w * 0.5, d * 0.5) + SUN * total, Kit.at(f, w * 0.5, d * 0.5) + SUN * (total + 60.0)]), 2.0, Color(0.12, 0.12, 0.16, 0.08)])
		_:  # plant: boxes and fans
			for k in 3:
				var q := c + Vector2(r.randf_range(-top_half, top_half), r.randf_range(-top_half, top_half)) * 0.5
				Kit.hand(jobs, Kit._obox(q, f["u"], Vector2(4, 3)), r, 0.9, 0.7)


# ---------------------------------------------------------------- parking

## A round ramp tower: a cylinder with the ramp spiralling up its side and, on top, the spiral seen from
## above winding in to the middle.
static func helix(jobs: Array, c: Vector2, rad: float, h: float, r: RandomNumberGenerator) -> void:
	var top := cylinder(jobs, c, rad, h, r)
	var turns := maxf(2.0, h / 9.0)
	var side := PackedVector2Array()
	for k in int(turns * 12):  # the ramp's edge winding up the near side
		var t := k / (turns * 12.0)
		var a := t * turns * TAU
		var q := c + Vector2(cos(a), sin(a)) * rad + LIFT * h * t
		if (q - c - LIFT * h * t).dot(-LIFT.normalized()) > 0.0:
			side.append(q)
		elif side.size() > 1:
			jobs.append(["poly_c", side, 0.8, Color(PENCIL, 0.55)])
			side = PackedVector2Array()
		else:
			side = PackedVector2Array()
	if side.size() > 1:
		jobs.append(["poly_c", side, 0.8, Color(PENCIL, 0.55)])
	var spiral := PackedVector2Array()
	for k in 60:  # from above: the deck spiralling in
		var t := k / 59.0
		var a := t * TAU * 2.5
		spiral.append(top + Vector2(cos(a), sin(a)) * rad * (0.92 - 0.75 * t))
	jobs.append(["poly_c", spiral, 1.0, Color(PENCIL, 0.7)])


## A parking building: open decks on every level (cars glimpsed through the gaps), the roof deck marked out
## with bays and parked cars, lift and stair cores, and spiral ramp towers at one or two corners (in and out).
static func parking_garage(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var ramp_r := minf(22.0, minf(w, d) * 0.14)
	var x0 := ramp_r * 2.0 + 6.0
	var x1 := w - (ramp_r * 2.0 + 6.0 if r.randf() < 0.5 else 4.0)
	var foot := Kit.rect(f, x0, 6, x1, d - 6)
	var h := r.randf_range(26.0, 40.0)
	Kit.shadow(jobs, foot, h)
	var roof := Kit.block(jobs, foot, h, r, "decks")
	jobs.append(["fill", roof, Color(0.84, 0.84, 0.83, 0.97)])
	var lf := Kit.lifted(f, h)
	var u: Vector2 = f["u"]
	var v: Vector2 = f["n"]
	var rows := int((d - 20.0) / 46.0)
	for row in rows:  # bays and cars on the roof deck
		var y := 12.0 + row * 46.0
		var x := x0 + 8.0
		while x + 22.0 < x1 - 6.0:
			Kit.line(jobs, Kit.at(lf, x, y), Kit.at(lf, x, y + 40.0), r, 0.7, 0.45, WHITE)
			if r.randf() < 0.55:
				Kit.car(jobs, Kit.at(lf, x + 11.0, y + 20.0), v.angle() + (0.0 if row % 2 == 0 else PI), r)
			x += 22.0
	var core := Kit.rect(lf, (x0 + x1) * 0.5 - 8, d * 0.5 - 8, (x0 + x1) * 0.5 + 8, d * 0.5 + 8)
	var croof := Kit.block(jobs, core, 6.0, r, "plain")
	jobs.append(["fill", croof, PAPER])
	Kit.hand(jobs, croof, r, 1.0, 0.8)
	Kit.hand(jobs, roof, r, 1.7, 0.9)
	helix(jobs, Kit.at(f, ramp_r + 3.0, d * 0.5), ramp_r, h, r)
	if x1 < w - 10.0:
		helix(jobs, Kit.at(f, w - ramp_r - 3.0, d * 0.5), ramp_r, h, r)


## Parking round a stadium, one of four ways: open car parks in front and behind (with coach bays); car
## parks all round; two spiral-ramp parking buildings with a coach park; or one big landscaped car park behind
## (tree-lined aisles) and a drop-off loop in front.
static func stadium_parking(jobs: Array, f: Dictionary, r: RandomNumberGenerator, how: int) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var v: Vector2 = f["n"]
	match how:
		0:
			for lot in [Kit.rect(f, 10, 8, w - 10, d * 0.13), Kit.rect(f, 10, d * 0.87, w - 10, d - 8)]:
				Kit3._lot(jobs, lot, u, v, r)
		1:
			for lot in [Kit.rect(f, 10, 8, w - 10, d * 0.13), Kit.rect(f, 10, d * 0.87, w - 10, d - 8)]:
				Kit3._lot(jobs, lot, u, v, r)
			for x0: float in [4.0, w - 56.0]:  # down the sides: laid out along them, deep enough for a row of bays
				var x1 := x0 + 52.0
				var lot := PackedVector2Array([Kit.at(f, x0, d * 0.2), Kit.at(f, x0, d * 0.8), Kit.at(f, x1, d * 0.8), Kit.at(f, x1, d * 0.2)])
				Kit3._lot(jobs, lot, v, u, r)
		2:
			# (the two parking buildings themselves stand up: towers.gd garage)
			var coach := Kit.rect(f, w * 0.3, d * 0.87, w * 0.7, d - 6)
			Kit3._lot(jobs, coach, u, v, r)
		_:
			var lot := Kit.rect(f, 10, d * 0.87, w - 10, d - 6)
			Kit3._lot(jobs, lot, u, v, r)
			var x := 40.0
			while x < w - 40.0:  # trees down the aisles
				Kit.tree(jobs, Kit.at(f, x, d * 0.87 + 3.0), 7.0, r, 0)
				x += 46.0
			var loop := PackedVector2Array()
			for k in 25:  # the drop-off loop
				var t := k / 24.0 * PI
				loop.append(Kit.at(f, w * 0.5 + cos(t) * w * 0.3, d * 0.09 - sin(t) * d * 0.05 + d * 0.04))
			jobs.append(["poly_c", loop, 6.0, Color(0.8, 0.79, 0.76, 0.9)])
			jobs.append(["poly_c", loop, 1.0, Color(PENCIL, 0.5)])


# ---------------------------------------------------------------- stadiums

## What lies on the ground of a stadium in one of three sizes (one, two or three tiers; cricket grounds are round):
## its parking, the paved ring round it, the pitch and its markings. The bowl is stood round it by towers.gd
## stadium(), from what this returns. `garages`: where its parking buildings go, if it has them.
static func stadium_ground(jobs: Array, f: Dictionary, r: RandomNumberGenerator, kind: String) -> Dictionary:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var v: Vector2 = f["n"]
	var size := r.randi_range(1, 3)
	var how := r.randi() % 4
	stadium_parking(jobs, f, r, how)
	var c := Kit.at(f, w * 0.5, d * 0.5)
	var bh := d * 0.32
	var bw := bh if kind == "cricket" else minf(w * 0.4, bh * 1.4)
	var tier := 25.0
	var rad := bh if kind == "cricket" else maxf(bh * 0.5, tier * size + 10.0)
	var plaza := Kit2._round_rect(c, u, v, bw + 22.0, bh + 22.0, rad + 22.0)
	jobs.append(["fill", plaza, Color(0.9, 0.89, 0.86, 0.6)])
	jobs.append(["poly_c", closed(plaza), 1.0, Color(PENCIL, 0.5)])
	var inner_r: Array = [bw - tier * size, bh - tier * size, rad - tier * size]
	var inner := Kit2._round_rect(c, u, v, inner_r[0], inner_r[1], inner_r[2])
	# the ground
	Kit.fill(jobs, inner, Color(GRASS, 0.32))
	var pw: float = inner_r[0] - 10.0
	var ph: float = inner_r[1] - 10.0
	for k in 12:
		if k % 2 == 0:
			var s := Kit2._round_rect(c + u * (-pw + (k + 0.5) * pw * 2.0 / 12.0), u, v, pw / 12.0, inner_r[1], 0.0)
			for part in Geometry2D.intersect_polygons(s, inner):
				jobs.append(["fill", part, Color(0.3, 0.5, 0.3, 0.16)])
	var lc_col := Color(WHITE, 0.95)
	match kind:
		"football":
			jobs.append(["poly_c", closed(Kit2._round_rect(c, u, v, pw, ph, 0.0)), 1.1, lc_col])
			jobs.append(["poly_c", PackedVector2Array([c - v * ph, c + v * ph]), 1.1, lc_col])
			jobs.append(["ring", c, ph * 0.26, 1.1, lc_col])
			for e: float in [-1.0, 1.0]:
				jobs.append(["poly_c", closed(Kit2._round_rect(c + u * e * (pw - ph * 0.17), u, v, ph * 0.17, ph * 0.45, 0.0)), 1.0, lc_col])
				jobs.append(["poly_c", closed(Kit2._round_rect(c + u * e * (pw + 2.5), u, v, 2.5, ph * 0.08, 0.0)), 1.3, Color(PENCIL, 0.8)])
		"american":
			jobs.append(["poly_c", closed(Kit2._round_rect(c, u, v, pw, ph, 0.0)), 1.1, lc_col])
			for k in range(-5, 6):
				var x := pw * k / 6.0
				jobs.append(["poly_c", PackedVector2Array([c + u * x - v * ph, c + u * x + v * ph]), 0.8, lc_col])
			for e: float in [-1.0, 1.0]:
				var ez := Kit2._round_rect(c + u * e * pw * 11.0 / 12.0, u, v, pw / 12.0, ph, 0.0)
				jobs.append(["fill", ez, Color(RED if e < 0.0 else Color(0.24, 0.38, 0.66), 0.4)])
				jobs.append(["poly_c", PackedVector2Array([c + u * e * (pw + 3.0) - v * 8.0, c + u * e * (pw + 3.0) + v * 8.0]), 1.6, Color(YELLOW, 0.95)])
		_:  # cricket: round, the rope, the inner circle, the square, sightscreens
			var rope: Array = []
			for k in 40:
				var a := k / 40.0 * TAU
				if k % 2 == 0:
					rope.append(c + (u * cos(a) + v * sin(a)) * (inner_r[1] - 8.0))
					rope.append(c + (u * cos(a + TAU / 40.0) + v * sin(a + TAU / 40.0)) * (inner_r[1] - 8.0))
			jobs.append(["multi_c", PackedVector2Array(rope), 1.0, lc_col])
			jobs.append(["ring", c, inner_r[1] * 0.45, 1.0, lc_col])
			var sq := Kit._obox(c, u, Vector2(9.0, 22.0))
			jobs.append(["fill", sq, Color(0.82, 0.7, 0.36, 0.45)])
			for e: float in [-1.0, 1.0]:
				var scr := Kit._obox(c + v * e * (inner_r[1] - 18.0), u, Vector2(14.0, 2.5))
				jobs.append(["fill", scr, WHITE])
				Kit.hand(jobs, scr, r, 0.9, 0.7)
	return {"c": c, "bw": bw, "bh": bh, "rad": rad, "size": size, "tier": tier, "h": [24.0, 40.0, 54.0][size - 1],
		"garages": [sub(f, 10, 6, w * 0.32, d * 0.115), sub(f, w * 0.68 - 10, 6, w * 0.32, d * 0.115)] if how == 2 else []}


# ---------------------------------------------------------------- airports

## One runway from a to b (world), `rw` half-wide: edge lines, piano keys, its numbers from its heading,
## touchdown marks and aiming blocks, a dashed centre line, approach lights out past each end.
static func runway(jobs: Array, a: Vector2, b: Vector2, rw: float, r: RandomNumberGenerator) -> void:
	var u := (b - a).normalized()
	var v := u.orthogonal()
	var L := a.distance_to(b)
	var strip := PackedVector2Array([a - v * rw, b - v * rw, b + v * rw, a + v * rw])
	jobs.append(["fill", strip, Color(0.42, 0.42, 0.45, 0.55)])
	Kit.hand(jobs, strip, r, 1.6, 0.9)
	for e: float in [-1.0, 1.0]:
		jobs.append(["poly_c", PackedVector2Array([a + v * e * (rw - 3.0), b + v * e * (rw - 3.0)]), 0.9, Color(WHITE, 0.9)])
	var x := 110.0
	while x < L - 130.0:
		jobs.append(["poly_c", PackedVector2Array([a + u * x, a + u * (x + 20.0)]), 1.4, Color(WHITE, 0.95)])
		x += 36.0
	var hd := int(round(fposmod(rad_to_deg(u.angle()) + 90.0, 360.0) / 10.0)) % 36
	var nums := [str(hd if hd > 0 else 36).pad_zeros(2), str((hd + 18) % 36 if (hd + 18) % 36 > 0 else 36).pad_zeros(2)]
	for e in 2:
		var p0 := a if e == 0 else b
		var inw := u if e == 0 else -u
		for k in 8:
			var o := -rw + 4.0 + (k + 0.5) * (rw * 2.0 - 8.0) / 8.0
			jobs.append(["poly_c", PackedVector2Array([p0 + inw * 8.0 + v * o, p0 + inw * 30.0 + v * o]), 2.2, Color(WHITE, 0.95)])
		jobs.append(["text_rot", p0 + inw * 48.0, inw.angle() + PI * 0.5, nums[e], 15, Color(WHITE, 0.95)])
		for k in 3:
			for s: float in [-1.0, 1.0]:
				var q := p0 + inw * (88.0 + k * 32.0) + v * s * 11.0
				jobs.append(["poly_c", PackedVector2Array([q, q + inw * 15.0]), 2.0, Color(WHITE, 0.9)])
		for s: float in [-1.0, 1.0]:
			var q := p0 + inw * 200.0 + v * s * 8.0
			jobs.append(["fill", PackedVector2Array([q - v * 3.0, q - v * 3.0 + inw * 32.0, q + v * 3.0 + inw * 32.0, q + v * 3.0]), Color(WHITE, 0.95)])
		for k in 7:
			var q := p0 - inw * (10.0 + k * 9.0)
			jobs.append(["disc", q, 1.6, Color(YELLOW, 0.95)])
			if k == 4:
				for s in range(-3, 4):
					jobs.append(["disc", q + v * s * 5.0, 1.3, Color(YELLOW, 0.95)])


static func taxiway(jobs: Array, a: Vector2, b: Vector2, r: RandomNumberGenerator) -> void:
	var u := (b - a).normalized()
	var v := u.orthogonal()
	jobs.append(["fill", PackedVector2Array([a - v * 10.0, b - v * 10.0, b + v * 10.0, a + v * 10.0]), Color(0.42, 0.42, 0.45, 0.4)])
	jobs.append(["poly_c", PackedVector2Array([a, b]), 1.0, Color(YELLOW, 0.9)])


## An airport in one of three layouts, after real ones: a single runway (like Gatwick), two parallel
## runways with the terminals between them (like Heathrow), or two runways crossing (like LaGuardia or San
## Francisco's crossed pairs). The terminal stands up off the page with a curved glass front, piers out to
## the gates with jet bridges and planes, a kerbside road and a multi-storey car park; a control tower,
## hangars and a small fuel farm.
static func airport(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var v: Vector2 = f["n"]
	var layout := r.randi() % 3
	var ty0 := d * 0.36
	var ty1 := d * 0.6
	match layout:
		0:  # single
			runway(jobs, Kit.at(f, 60, d * 0.86), Kit.at(f, w - 60, d * 0.86), 24.0, r)
			taxiway(jobs, Kit.at(f, 100, d * 0.74), Kit.at(f, w - 100, d * 0.74), r)
			for xe: float in [140.0, w * 0.5, w - 160.0]:
				taxiway(jobs, Kit.at(f, xe, d * 0.74), Kit.at(f, xe + 40.0, d * 0.86 - 24.0), r)
		1:  # parallel: terminals between
			runway(jobs, Kit.at(f, 60, d * 0.9), Kit.at(f, w - 60, d * 0.9), 22.0, r)
			runway(jobs, Kit.at(f, 120, d * 0.1), Kit.at(f, w - 40, d * 0.1), 22.0, r)
			taxiway(jobs, Kit.at(f, 100, d * 0.8), Kit.at(f, w - 100, d * 0.8), r)
			taxiway(jobs, Kit.at(f, 140, d * 0.2), Kit.at(f, w - 80, d * 0.2), r)
			for xe: float in [180.0, w * 0.55, w - 160.0]:
				taxiway(jobs, Kit.at(f, xe, d * 0.8), Kit.at(f, xe + 34.0, d * 0.9 - 22.0), r)
				taxiway(jobs, Kit.at(f, xe, d * 0.2), Kit.at(f, xe + 34.0, d * 0.1 + 22.0), r)
			ty0 = d * 0.32
			ty1 = d * 0.6
		_:  # crossing
			runway(jobs, Kit.at(f, 60, d * 0.88), Kit.at(f, w - 60, d * 0.88), 22.0, r)
			runway(jobs, Kit.at(f, w * 0.12, d * 0.92), Kit.at(f, w * 0.42, d * 0.26), 20.0, r)  # (its approach lights stay inside)
			taxiway(jobs, Kit.at(f, w * 0.48, d * 0.76), Kit.at(f, w - 100, d * 0.76), r)
			taxiway(jobs, Kit.at(f, w * 0.48, d * 0.76), Kit.at(f, w * 0.36, d * 0.3), r)
	# the terminal, set right of a crossing runway's line
	var tx0 := w * (0.5 if layout == 2 else 0.3)
	var tx1 := w * (0.9 if layout == 2 else 0.72)
	var apron := Kit.rect(f, tx0 - 40.0, ty1, tx1 + 40.0, d * (0.72 if layout != 1 else 0.76))
	jobs.append(["fill", apron, Color(0.82, 0.82, 0.8, 0.6)])
	Kit.hand(jobs, apron, r, 1.0, 0.5)
	var front := PackedVector2Array()
	for k in 13:  # the terminal: a curved glass front facing the land side
		var t := k / 12.0
		front.append(Kit.at(f, lerpf(tx0, tx1, t), ty0 - sin(t * PI) * 18.0))
	var term := front.duplicate()
	term.append(Kit.at(f, tx1, ty1))
	term.append(Kit.at(f, tx0, ty1))
	if not Kit.old:
		_stand_airport(jobs, f, r, layout, tx0, tx1, ty0, ty1, term)
		return
	Kit.shadow(jobs, term, 30.0)
	var troof := Kit.block(jobs, term, 26.0, r, "glass")
	jobs.append(["fill", troof, PAPER])
	var lt := Kit.lifted(f, 26.0)
	for k in 6:  # roof skylights
		var sx := lerpf(tx0, tx1, (k + 0.5) / 6.0)
		jobs.append(["fill", Kit.rect(lt, sx - 10, ty0 + 6, sx + 10, ty1 - 10), Color(Kit3.SEA_INK, 0.16)])
	Kit.hand(jobs, troof, r, 1.8, 0.9)
	# piers out to the gates, jet bridges and planes both sides
	for k in 3:
		var px := lerpf(tx0, tx1, 0.17 + k * 0.33)
		var pier := Kit.rect(f, px - 8, ty1, px + 8, ty1 + d * 0.1)
		var proof := Kit.block(jobs, pier, 12.0, r, "glass")
		jobs.append(["fill", proof, PAPER])
		Kit.hand(jobs, proof, r, 1.2, 0.8)
		for s: float in [-1.0, 1.0]:
			for gi in 1:  # a gate each side, the piers far enough apart that the planes' wings never meet
				var g := Kit.at(f, px + s * 8.0, ty1 + d * 0.065)
				jobs.append(["poly_c", PackedVector2Array([g, g + u * s * 18.0]), 3.0, Color(PENCIL, 0.6)])
				if r.randf() < 0.75:
					Kit3.plane(jobs, g + u * s * 46.0, (u * s).angle() + PI, r, r.randf() < 0.3)
	# land side: kerbside lanes and a multi-storey car park (beside the terminal when a runway runs behind it)
	if layout == 1:
		parking_garage(jobs, sub(f, tx0 - 220.0, ty0 + 6.0, 180.0, 90.0), r)
	else:
		for e: float in [0.0, 12.0]:
			Kit.line(jobs, Kit.at(f, tx0 - 60.0, ty0 - 30.0 - e), Kit.at(f, tx1 + 60.0, ty0 - 30.0 - e), r, 1.3, 0.7)
		parking_garage(jobs, sub(f, tx0 + 10.0, ty0 - 130.0, 220.0, 86.0), r)
	# the tower, hangars, the fuel farm
	var tw := Kit.at(f, tx1 + 70.0, ty0 + 10.0)
	var ttop := cylinder(jobs, tw, 8.0, 55.0, r)
	jobs.append(["disc", ttop, 11.0, PAPER])
	jobs.append(["ring", ttop, 11.0, 1.6, Color(PENCIL, 0.9)])
	jobs.append(["ring", ttop, 7.5, 1.0, Color(0.24, 0.38, 0.66, 0.7)])
	var hw := 80.0 if layout == 1 else 110.0  # (layout 1: narrower, so the car park beside the terminal clears them)
	for k in 2:
		var hx := 40.0 + k * (hw + 20.0)
		var hang := Kit.rect(f, hx, ty0 - 10.0, hx + hw, ty1 + 30.0)
		Kit.shadow(jobs, hang, 30.0)
		var hroof := Kit.block(jobs, hang, 30.0, r, "doors")
		jobs.append(["fill", hroof, PAPER])
		Kit.hatch(jobs, hroof, 5.0, u.angle(), Color(PENCIL, 0.18), 1.0)
		Kit.hand(jobs, hroof, r, 1.5, 0.85)
	for k in 3:
		cylinder(jobs, Kit.at(f, w - 70.0 - k * 26.0, maxf(ty0 - 70.0, d * 0.2 + 34.0 if layout == 1 else 0.0)), 10.0, 14.0, r)  # (clear of layout 1's taxiway)


## The airport's buildings standing up: the terminal with its curved glass front, the piers with jet bridges and planes,
## the car park, the control tower, hangars with curved roofs and the fuel tanks.
static func _stand_airport(jobs: Array, f: Dictionary, r: RandomNumberGenerator, layout: int, tx0: float, tx1: float, ty0: float, ty1: float, term: PackedVector2Array) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var nv: Vector2 = f["n"]
	Kit.shadow(jobs, term, 34.0)
	var glass := Color(0.62, 0.8, 0.9)
	Kit.stand(jobs, Kit._around(term, u), 34.0, func(pen) -> void:
		pen.prism(term, 0.0, 30.0, 1, glass, Color(0.93, 0.92, 0.87), 3.4)
		for k in 6:  # roof lights
			var sx := lerpf(tx0, tx1, (k + 0.5) / 6.0)
			pen.small_box(Kit.rect(f, sx - 9, ty0 + 8, sx + 9, ty1 - 12), 30.0, 35.0, 10, glass, Color(0.7, 0.84, 0.92), 1.8)
		for e: float in [0.0, 1.0]:
			pen.line(term[0].lerp(term[term.size() - 1], 0.06 + 0.88 * e), term[12].lerp(term[13], 0.06 + 0.88 * e), 30.0, 30.0, 1.4))
	for k in 3:
		var px := lerpf(tx0, tx1, 0.17 + k * 0.33)
		var pier := Kit.rect(f, px - 8, ty1, px + 8, ty1 + d * 0.1)
		Kit.shadow(jobs, pier, 18.0)
		Kit.stand(jobs, pier, 18.0, func(pen) -> void: pen.small_box(pier, 0.0, 18.0, 1, glass, Color(0.92, 0.91, 0.86), 2.2))
		for s: float in [-1.0, 1.0]:
			var gate := Kit.at(f, px + s * 8.0, ty1 + d * 0.065)
			Kit.stand(jobs, Kit._obox(gate + u * s * 9.0, u, Vector2(10, 3)), 14.0, func(pen) -> void:
				pen.small_box(Kit._obox(gate + u * s * 9.0, u, Vector2(10, 2.6)), 8.0, 14.0, 9, Color(0.88, 0.88, 0.84), Color(0.9, 0.9, 0.86), 1.5)
				pen.upright(gate + u * s * 17.0, 0.0, 8.0, 2.0, pen.across))
			if r.randf() < 0.75:
				Kit3.plane(jobs, gate + u * s * 46.0, (u * s).angle() + PI, r, r.randf() < 0.3)
	var lot := sub(f, tx0 - 220.0, ty0 + 6.0, 180.0, 90.0) if layout == 1 else sub(f, tx0 + 10.0, ty0 - 130.0, 220.0, 86.0)
	if layout != 1:
		for e: float in [0.0, 12.0]:
			Kit.line(jobs, Kit.at(f, tx0 - 60.0, ty0 - 30.0 - e), Kit.at(f, tx1 + 60.0, ty0 - 30.0 - e), r, 1.3, 0.7)
	_stand_decks(jobs, lot, r)
	var tw := Kit.at(f, tx1 + 70.0, ty0 + 10.0)
	Kit.shadow(jobs, Kit._obox(tw, u, Vector2(8, 8)), 80.0)
	Kit.stand(jobs, Kit._obox(tw, u, Vector2(13, 13)), 116.0, func(pen) -> void:  # the control tower
		var down: Vector2 = -pen.away
		pen.drum(tw, 8.5, 0.0, 78.0, Color(0.94, 0.9, 0.8), Color(0.9, 0.88, 0.82), down, 2.6)
		pen.drum(tw, 13.0, 78.0, 82.0, Color(0.86, 0.4, 0.32), Color(0.9, 0.5, 0.4), down, 2.0)
		pen.drum(tw, 11.5, 82.0, 93.0, Color(0.34, 0.56, 0.74), Color(0.92, 0.9, 0.85), down, 2.2)
		pen.drum(tw, 13.5, 93.0, 96.0, Color(0.92, 0.9, 0.85), Color(0.95, 0.94, 0.9), down, 2.0)
		pen.upright(tw, 96.0, 118.0, 1.8, pen.across))
	var hw := 80.0 if layout == 1 else 110.0
	for k in 2:
		var hx := 40.0 + k * (hw + 20.0)
		var hang := Kit.rect(f, hx, ty0 - 10.0, hx + hw, ty1 + 30.0)
		Kit.shadow(jobs, hang, 34.0)
		var tint: Color = [Color(0.7, 0.8, 0.86), Color(0.9, 0.78, 0.56)][k]
		Kit.stand(jobs, hang, 44.0, func(pen) -> void:
			pen.box(hang, 0.0, 24.0, 11, tint, tint, 3.0)
			pen.barrel(hang, 24.0, 20.0, Color(0.88, 0.88, 0.84), 2.6, 6, tint)
			for e: float in [-1.0, 1.0]:  # its doors, at whichever end faces you
				if (nv * e).dot(pen.away) < 0.0:
					var m := Kit.at(f, hx + hw * 0.5, ty1 + 30.0 if e > 0.0 else ty0 - 10.0)
					for q in 4:
						pen.panel(m + u * hw * (q * 0.2 - 0.4), m + u * hw * (q * 0.2 - 0.2), 0.0, 23.0, nv * e, Color(0.8, 0.84, 0.86), 0.25, 1.5))
	for k in 3:
		var at := Kit.at(f, w - 70.0 - k * 26.0, maxf(ty0 - 70.0, d * 0.2 + 34.0 if layout == 1 else 0.0))
		jobs.append(["disc", at + Kit.SUN * 12.0, 10.0, Color(0.12, 0.12, 0.16, 0.1)])
		Kit.stand(jobs, Kit._obox(at, u, Vector2(10, 10)), 20.0, func(pen) -> void: pen.drum(at, 10.0, 0.0, 20.0, Color(0.94, 0.94, 0.92), Color(0.95, 0.95, 0.92), -pen.away, 2.0))


## An open-decked car park, cars on its roof.
static func _stand_decks(jobs: Array, f: Dictionary, r: RandomNumberGenerator) -> void:
	var w: float = f["w"]
	var d: float = f["d"]
	var u: Vector2 = f["u"]
	var nv: Vector2 = f["n"]
	var foot := Kit.rect(f, 4, 4, w - 4, d - 4)
	Kit.shadow(jobs, foot, 38.0)
	Kit.stand(jobs, foot, 38.0, func(pen) -> void:
		pen.box(foot, 0.0, 37.5, 7, Color(0.9, 0.84, 0.72), Color(0.82, 0.82, 0.8), 3.2)
		for row in 2:
			var y := 8.0 if (row == 1) == (nv.dot(pen.away) > 0.0) else d - 44.0
			var x := 12.0
			while x + 21.0 < w - 8.0:
				var a := Kit.at(f, x, y)
				pen.line(a, a + nv * 34.0, 37.5, 37.5, 1.2)
				if r.randf() < 0.5:
					pen.car(a + u * 10.5 + nv * 18.0, nv, 37.5, [Color(0.86, 0.3, 0.26), Color(0.36, 0.54, 0.82), Color(0.95, 0.95, 0.92), Color(0.94, 0.78, 0.32)][r.randi() % 4], 32.0, 16.0)
				x += 21.0)


# ---------------------------------------------------------------- railways

## Broad gauge (after Indian Railways): rails GAUGE apart on long sleepers, each track on its own band of
## grey ballast; double track, TRACKS apart; overhead line masts with arms across both tracks.
const GAUGE := 12.0
const TRACKS := 34.0
const BALLAST := Color(0.74, 0.72, 0.68, 0.55)


## The line `run` moved sideways by `off` (+ is the `out` side), easing in and out over `ease` points at the
## ends when `ease` > 0 (a loop leaving the main line at points and joining it again).
static func shifted(run: PackedVector2Array, out: Vector2, off: float, ease := 0) -> PackedVector2Array:
	var n := run.size()
	var res := PackedVector2Array()
	var s := _out_sign(run, out)
	for k in n:
		var f := 1.0
		if ease > 0:
			f = turnout(k, n, 0, ease)
		var tan := (run[mini(k + 1, n - 1)] - run[maxi(k - 1, 0)]).normalized()
		var nv := tan.orthogonal() * s
		res.append(run[k] + nv * off * f)
	return res


## `outer` minus `inner` when `inner` lies wholly inside it: clipped as two halves split through `c` (across
## `u`), since clipping the whole gives the full outline plus a hole, and filling that covered the middle too.
static func _ring(outer: PackedVector2Array, inner: PackedVector2Array, c: Vector2, u: Vector2) -> Array:
	var out: Array = []
	var v := u.orthogonal() * 5000.0
	for e: float in [-1.0, 1.0]:
		var half := PackedVector2Array([c - v, c + v, c + v + u * e * 5000.0, c - v + u * e * 5000.0])
		for h in Geometry2D.intersect_polygons(outer, half):
			for part in Geometry2D.clip_polygons(h, inner):
				if not Geometry2D.is_polygon_clockwise(part):
					out.append(part)
	return out


## Which way along a line's normals `out` is (+1 or -1), judged once at its middle: per point, the side
## flipped where the line had turned more than 90 degrees from `out`, kinking the offset over.
static func _out_sign(line: PackedVector2Array, out: Vector2) -> float:
	var n := line.size()
	if n < 2:
		return 1.0
	var m := n / 2
	var tan := line[mini(m + 1, n - 1)] - line[maxi(m - 1, 0)]
	return -1.0 if tan.orthogonal().dot(out) < 0.0 else 1.0


## How far a loop has left the main line at point k of n (0 on it, 1 fully out): it starts leaving at point
## `lead` and is out by `lead + ease`, and joins again the same way at the far end. Smooth at both ends, so
## the loop runs into the main track along it, not at an angle.
static func turnout(k: int, n: int, lead: int, ease: int) -> float:
	return smoothstep(float(lead), float(lead + ease), float(k)) * smoothstep(float(n - 1 - lead), float(n - 1 - lead - ease), float(k))


## The loops of a station: loop 1 leaves the near main track (`near` its centre line), loop 2 leaves loop 1
## further on, a ladder of points like a real yard, so every track joins one it can merge into.
static func loops(near: PackedVector2Array, out: Vector2, o1: float, o2: float, e1: int, e2: int) -> Array:
	var n := near.size()
	var l1 := PackedVector2Array()
	var l2 := PackedVector2Array()
	var s := _out_sign(near, out)
	for k in n:
		var tan := (near[mini(k + 1, n - 1)] - near[maxi(k - 1, 0)]).normalized()
		var nv := tan.orthogonal() * s
		var f1 := turnout(k, n, 0, e1)
		var f2 := turnout(k, n, e1 - 3, e2)
		l1.append(near[k] + nv * o1 * f1)
		l2.append(near[k] + nv * (o1 * f1 + (o2 - o1) * f2))
	return [l1, l2]


## One track along `line`: its ballast band, sleepers, the two rails.
static func track(jobs: Array, line: PackedVector2Array, r: RandomNumberGenerator, rails_only := false) -> void:
	var n := line.size()
	if n < 2:
		return
	if n > 25:  # in short sections: a long line baked as one drawing would make its picture huge
		for k in range(0, n - 1, 24):
			track(jobs, line.slice(k, mini(k + 25, n)), r, rails_only)
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var rail_a := PackedVector2Array()
	var rail_b := PackedVector2Array()
	var sl := PackedVector2Array()
	for k in n:
		var tan := (line[mini(k + 1, n - 1)] - line[maxi(k - 1, 0)]).normalized()
		var nv := tan.orthogonal()
		left.append(line[k] + nv * 14.0)
		right.append(line[k] - nv * 14.0)
		rail_a.append(line[k] + nv * GAUGE * 0.5)
		rail_b.append(line[k] - nv * GAUGE * 0.5)
	if rails_only:
		jobs.append(["poly_c", rail_a, 1.3, Color(PENCIL, 0.85)])
		jobs.append(["poly_c", rail_b, 1.3, Color(PENCIL, 0.85)])
		return
	right.reverse()
	Kit.fill(jobs, left + right, BALLAST)  # (a fold in a tight bend can't be filled)
	var x := 0.0
	for k in n - 1:  # sleepers every 5 px (carried on across the joints)
		var seg := line[k + 1] - line[k]
		var len := seg.length()
		var tan := seg / maxf(len, 0.001)
		while x < len:
			var c := line[k] + tan * x
			sl.append(c + tan.orthogonal() * 10.0)
			sl.append(c - tan.orthogonal() * 10.0)
			x += 5.0
		x -= len
	jobs.append(["multi_c", sl, 1.6, Color(0.42, 0.36, 0.3, 0.45)])
	jobs.append(["poly_c", rail_a, 1.3, Color(PENCIL, 0.85)])
	jobs.append(["poly_c", rail_b, 1.3, Color(PENCIL, 0.85)])


## A double-track line along `run`: two tracks either side of it, and the overhead line's masts down the
## outer sides with their arms reaching across both tracks.
static func rail_line(jobs: Array, run: PackedVector2Array, out: Vector2, r: RandomNumberGenerator) -> void:
	track(jobs, shifted(run, out, -TRACKS * 0.5), r)
	track(jobs, shifted(run, out, TRACKS * 0.5), r)
	for off: float in [-TRACKS * 0.5, TRACKS * 0.5]:  # buffer stops where the line ends
		var line := shifted(run, out, off)
		for e in 2:
			var p := line[0] if e == 0 else line[line.size() - 1]
			var q := line[1] if e == 0 else line[line.size() - 2]
			var t := (p - q).normalized()
			var nv := t.orthogonal()
			var stop := Kit._obox(p - t * 3.0, t, Vector2(3.0, 9.0))
			if not Kit.old:
				Kit.stand(jobs, stop, 8.0, func(pen) -> void: pen.small_box(stop, 0.0, 8.0, 9, Color(0.88, 0.3, 0.26), Color(0.95, 0.9, 0.86), 1.6))
				continue
			var top := Kit.block(jobs, stop, 5.0, r, "plain")
			jobs.append(["fill", top, Color(RED, 0.85)])
			jobs.append(["poly_c", PackedVector2Array([top[0].lerp(top[1], 0.5), top[2].lerp(top[3], 0.5)]), 1.4, Color(WHITE, 0.9)])
			Kit.hand(jobs, top, r, 0.9, 0.8)
	var masts := PackedVector2Array()
	var acc := 0.0
	for k in run.size() - 1:
		acc += run[k].distance_to(run[k + 1])
		if acc > 60.0:
			acc = 0.0
			var tan := (run[k + 1] - run[k]).normalized()
			var nv := tan.orthogonal()
			var a := run[k] + nv * (TRACKS * 0.5 + 18.0)
			var b := run[k] - nv * (TRACKS * 0.5 + 18.0)
			masts.append(a)
			masts.append(b)
			if not Kit.old:
				Kit.stand(jobs, Kit._obox((a + b) * 0.5, nv, Vector2(a.distance_to(b) * 0.5, 2.0)), 46.0, func(pen) -> void:
					for q: Vector2 in [a, b]:
						pen.upright(q, 0.0, 46.0, 1.7, pen.across)
					pen.line(a, b, 44.0, 44.0, 1.5)
					pen.line(a, b, 39.0, 39.0, 0.9)
					for e in 5:
						pen.line(a.lerp(b, e / 5.0), a.lerp(b, (e + 1) / 5.0), 39.0 if e % 2 == 0 else 44.0, 44.0 if e % 2 == 0 else 39.0, 0.8, pen.INK, 0.0))
				continue
			jobs.append(["disc", a, 2.0, Color(PENCIL, 0.8)])
			jobs.append(["poly_c", PackedVector2Array([a + Kit.LIFT * 16.0, b + Kit.LIFT * 16.0]), 0.8, Color(PENCIL, 0.5)])
			jobs.append(["poly_c", PackedVector2Array([a, a + Kit.LIFT * 16.0]), 1.2, Color(PENCIL, 0.7)])


## Where a line ends (`at_start`: its first end): a small engine shed over both tracks, their buffer stops inside,
## a locomotive standing half out of it for repair, and a fitters' platform alongside with oil drums and a
## parts crate. A line ends somewhere real, even if the camera ever sees it. Returns the ground it takes.
static func depot(jobs: Array, run: PackedVector2Array, out: Vector2, at_start: bool, r: RandomNumberGenerator) -> Array:
	var line := run.duplicate()
	if at_start:
		line.reverse()
	var n := line.size()
	if n < 20:
		return []
	var L := length_of(line)
	var end := line[n - 1]
	var t := (line[n - 1] - line[n - 9]).normalized()  # along the line, towards its end
	var nv := t.orthogonal()
	if nv.dot(out) < 0.0:
		nv = -nv
	# the locomotive on the outer track, its back half inside the shed (drawn first: the roof hides that half)
	var outer := shifted(line, out, TRACKS * 0.5)
	train(jobs, outer, L - 185.0, 0, r)
	# the shed
	var c := end - t * 62.0
	var foot := Kit._obox(c, t, Vector2(68.0, TRACKS * 0.5 + 22.0))
	if not Kit.old:
		var pm := end - t * 180.0 + nv * (TRACKS * 0.5 + 34.0)
		var deck := Kit._obox(pm, t, Vector2(60.0, 10.0))
		Kit.shadow(jobs, foot, 34.0)
		Kit.shadow(jobs, deck, 6.0)
		Kit.stand(jobs, foot, 46.0, func(pen) -> void:
			pen.box(foot, 0.0, 28.0, 8, Color(0.84, 0.52, 0.4), Color(0.8, 0.78, 0.74), 3.0)
			for e: float in [-1.0, 1.0]:  # the mouths, one a track
				if t.dot(pen.away) > 0.0:
					var m := c - t * 68.0 + nv * e * TRACKS * 0.5
					pen.panel(m - nv * 12.0, m + nv * 12.0, 0.0, 22.0, -t, Color(0.2, 0.2, 0.26), 1.0, 2.0)
			pen.pitched(foot, 28.0, 16.0, Color(0.7, 0.72, 0.74), 0.0, Color(0.84, 0.52, 0.4), 2.8, 11)
			for k in 3:  # smoke vents along the ridge
				pen.small_box(Kit._obox(c + t * (k - 1) * 40.0, t, Vector2(9.0, 4.5)), 41.0, 51.0, 9, Color(0.5, 0.5, 0.54), Color(0.42, 0.42, 0.46), 1.8))
		Kit.stand(jobs, deck, 6.0, func(pen) -> void: pen.small_box(deck, 0.0, 6.0, 9, Color(0.86, 0.82, 0.74), Color(0.92, 0.89, 0.82), 1.8))
		for k in 3:
			Kit.prop(jobs, pm + t * (k * 13.0 - 46.0) - nv * 1.0, 28.0, Kit.THINGS, 12, [Color(0.36, 0.56, 0.78), Color(0.86, 0.4, 0.3), Color(0.5, 0.64, 0.5)][k])
		Kit.prop(jobs, pm + t * 30.0, 34.0, Kit.THINGS, 13, Color(0.84, 0.66, 0.44))
		return [foot, deck]
	Kit.shadow(jobs, foot, 28.0)
	var roof := Kit.block(jobs, foot, 26.0, r, "plain")
	jobs.append(["fill", roof, Color(0.8, 0.79, 0.76, 0.97)])
	Kit.hatch(jobs, roof, 4.0, nv.angle(), Color(PENCIL, 0.22), 0.8)  # corrugated roof sheets
	var rc := (roof[0] + roof[2]) * 0.5
	jobs.append(["poly_c", PackedVector2Array([rc - t * 64.0, rc + t * 64.0]), 1.4, Color(PENCIL, 0.6)])  # the ridge
	for k in 3:  # smoke vents along the ridge
		var q := rc + t * (k - 1) * 36.0
		jobs.append(["fill", Kit._obox(q, t, Vector2(5.0, 4.0)), Color(0.35, 0.35, 0.38, 0.8)])
	Kit.hand(jobs, roof, r, 1.5, 0.9)
	# its open doors at the mouth, folded back against the walls
	var mouth := c - t * 68.0
	for e: float in [-1.0, 1.0]:
		var hinge := mouth + nv * e * (TRACKS * 0.5 + 22.0)
		Kit.line(jobs, hinge, hinge - t * 22.0 + nv * e * 6.0, r, 2.0, 0.8)
	# the fitters' platform beside it, on the far side from the road
	var pc := end - t * 180.0 + nv * (TRACKS * 0.5 + 34.0)
	var plat := Kit._obox(pc, t, Vector2(60.0, 10.0))
	Kit.shadow(jobs, plat, 5.0)
	var ptop := Kit.block(jobs, plat, 5.0, r, "plain")
	jobs.append(["fill", ptop, Color(0.86, 0.85, 0.82, 0.97)])
	Kit.hand(jobs, ptop, r, 1.0, 0.8)
	for k in 3:  # oil drums
		var q := pc + Kit.LIFT * 5.0 + t * (k * 12.0 - 46.0)
		jobs.append(["disc", q, 4.5, Color(0.3, 0.34, 0.4, 0.85)])
		jobs.append(["ring", q, 4.5, 1.0, Color(PENCIL, 0.8)])
	var crate := Kit._obox(pc + Kit.LIFT * 5.0 + t * 30.0, t, Vector2(10.0, 7.0))
	var ctop := Kit.block(jobs, crate, 8.0, r, "plain")
	jobs.append(["fill", ctop, Color(0.72, 0.6, 0.42, 0.9)])
	Kit.hand(jobs, ctop, r, 0.9, 0.8)
	return [foot, plat]


## The point and direction at distance `d` along a line.
static func along(line: PackedVector2Array, d: float) -> Array:
	var acc := 0.0
	for k in line.size() - 1:
		var seg := line[k].distance_to(line[k + 1])
		if acc + seg >= d:
			var t := (d - acc) / maxf(seg, 0.001)
			return [line[k].lerp(line[k + 1], t), (line[k + 1] - line[k]).normalized()]
		acc += seg
	var n := line.size()
	return [line[n - 1], (line[n - 1] - line[n - 2]).normalized()]


static func length_of(line: PackedVector2Array) -> float:
	var l := 0.0
	for k in line.size() - 1:
		l += line[k].distance_to(line[k + 1])
	return l


## A train on `line` from distance d0: an electric locomotive (red and white, its pantograph up) and a
## rake of coaches (blue or maroon, a row of roof vents, gangways between), each standing up off the page.
static func train(jobs: Array, line: PackedVector2Array, d0: float, coaches: int, r: RandomNumberGenerator) -> void:
	var coach_l := 74.0
	var gap := 3.0
	var tint: Color = [Color(0.24, 0.36, 0.62), Color(0.5, 0.18, 0.2), Color(0.72, 0.24, 0.2)][r.randi() % 3]
	var d := d0
	for k in coaches + 1:
		var loco := k == 0
		var l := 56.0 if loco else coach_l
		var p0: Array = along(line, d)
		var p1: Array = along(line, d + l)
		var a: Vector2 = p0[0]
		var b: Vector2 = p1[0]
		var dirv := (b - a).normalized()
		var body := Kit._obox((a + b) * 0.5, dirv, Vector2(l * 0.5, 10.0))
		Kit.shadow(jobs, body, 14.0)
		Kit.shine(p1[0] if not loco else p0[0] - dirv * 60.0, 8.0, Color(1.0, 0.86, 0.6), 52.0 if not loco else 110.0)
		if not Kit.old:
			_stand_coach(jobs, body, dirv, l, loco, Color(0.88, 0.34, 0.27) if loco else tint.lightened(0.22))
			d += l + gap
			continue
		var top := Kit.block(jobs, body, 12.0, r, "windows")
		jobs.append(["fill", top, Color(RED, 0.75) if loco else Color(tint, 0.6)])
		var mid := (top[0] + top[2]) * 0.5
		if loco:
			jobs.append(["poly_c", PackedVector2Array([top[0].lerp(top[3], 0.5), top[1].lerp(top[2], 0.5)]), 2.0, Color(WHITE, 0.9)])
			var pan := mid - dirv * l * 0.2
			jobs.append(["poly_c", PackedVector2Array([pan - dirv.orthogonal() * 7.0, pan + dirv.orthogonal() * 7.0, pan + dirv * 6.0]), 1.0, Color(PENCIL, 0.85)])
		else:
			var vents := PackedVector2Array()
			for j in 7:
				var q := mid + dirv * (j - 3) * l * 0.12
				vents.append(q - dirv.orthogonal() * 2.0)
				vents.append(q + dirv.orthogonal() * 2.0)
			jobs.append(["multi_c", vents, 2.0, Color(PENCIL, 0.45)])
		Kit.hand(jobs, top, r, 1.1, 0.85)
		d += l + gap


static func _stand_coach(jobs: Array, body: PackedVector2Array, along_: Vector2, l: float, loco: bool, tint: Color) -> void:
	Kit.stand(jobs, body, 24.0, func(pen) -> void:
		var mid := (body[0] + body[2]) * 0.5
		var v := along_.orthogonal()
		pen.small_box(body, 2.0, 9.0, 10, tint, tint, 1.8)
		pen.small_box(body, 9.0, 16.0, 0, Color(0.95, 0.9, 0.78), tint, 1.2)
		var roof := Color(0.8, 0.8, 0.78) if not loco else Color(0.93, 0.5, 0.4)
		pen.small_box(Kit._obox(mid, along_, Vector2(l * 0.5 - 1.0, 8.0)), 16.0, 20.0, 10, roof, roof, 1.7)
		if loco:
			pen.line(mid - along_ * l * 0.45, mid + along_ * l * 0.45, 20.2, 20.2, 2.4, Color(0.97, 0.96, 0.92))
			var p := mid - along_ * l * 0.2
			pen.stroke(p, p + along_ * 9.0, 20.0, 29.0, pen.across * 1.1, 0.0)
			pen.stroke(p + along_ * 9.0, p, 29.0, 36.0, pen.across * 1.1, 0.0)
			pen.line(p - v * 8.0, p + v * 8.0, 36.0, 36.0, 1.6)
		else:
			for j in 6:
				pen.line(mid + along_ * (j - 2.5) * l * 0.14 - v * 2.6, mid + along_ * (j - 2.5) * l * 0.14 + v * 2.6, 20.4, 20.4, 1.6))


## A station on the double line `run` (out: the side away from the road, where it spreads): a loop track
## leaving each side at points, platforms between (a side platform and an island), long canopies on columns,
## platform numbers, a train standing at platform 1, a foot overbridge with stairs down to each platform,
## and the station building with its forecourt, autos and taxis beyond.
static func station(jobs: Array, run: PackedVector2Array, out: Vector2, r: RandomNumberGenerator) -> void:
	var n := run.size()
	if n < 30:
		return
	var ease := 12  # each turnout's length in points: long and gentle
	var near := shifted(run, out, TRACKS * 0.5)
	var lp: Array = loops(near, out, 62.0, 132.0, ease, ease)
	var loop1: PackedVector2Array = lp[0]
	var loop2: PackedVector2Array = lp[1]
	track(jobs, loop2, r)
	track(jobs, loop1, r)
	track(jobs, near, r, true)  # the main rails again over the points, so they run on unbroken
	var plat_spans := [[TRACKS * 0.5 + 14.0, TRACKS * 0.5 + 48.0, "1"], [TRACKS * 0.5 + 76.0, TRACKS * 0.5 + 118.0, "2"]]
	var a := ease * 2 - 1
	var b := n - ease * 2
	var part := run.slice(a, b)
	for ps in plat_spans:
		var e0 := shifted(part, out, float(ps[0]))
		var e1 := shifted(part, out, float(ps[1]))
		e1.reverse()
		var plat := e0 + e1
		Kit.shadow(jobs, plat, 6.0)
		if not Kit.old:
			_stand_platform(jobs, part, out, float(ps[0]), float(ps[1]), String(ps[2]))
			continue
		var top := Kit.block(jobs, plat, 5.0, r, "plain")
		jobs.append(["fill", top, Color(0.86, 0.85, 0.82, 0.97)])
		# the yellow safety line along its edges
		var top_n := top.size() / 2
		var edge_a := PackedVector2Array()
		for k in range(0, top_n):
			edge_a.append(top[k])
		jobs.append(["poly_c", edge_a, 1.2, Color(YELLOW, 0.8)])
		# the canopy over the middle two thirds, ribbed, on columns
		var c0 := shifted(part.slice(int(part.size() * 0.18), int(part.size() * 0.82)), out, float(ps[0]) + 4.0)
		var c1 := shifted(part.slice(int(part.size() * 0.18), int(part.size() * 0.82)), out, float(ps[1]) - 4.0)
		var lift := Kit.LIFT * 16.0
		var can0 := PackedVector2Array()
		var can1 := PackedVector2Array()
		for q in c0:
			can0.append(q + lift)
		for q in c1:
			can1.append(q + lift)
		var cols := PackedVector2Array()
		for k in range(0, c0.size(), 3):
			var mid := (c0[k] + c1[k]) * 0.5
			jobs.append(["poly_c", PackedVector2Array([mid, mid + lift]), 1.0, Color(PENCIL, 0.55)])
		can1.reverse()
		var canopy := can0 + can1
		jobs.append(["fill", canopy, Color(0.78, 0.8, 0.84, 0.9)])
		var ribs := PackedVector2Array()
		for k in range(0, can0.size()):
			ribs.append(can0[k])
			ribs.append(can1[can1.size() - 1 - k])
		jobs.append(["multi_c", ribs, 0.6, Color(PENCIL, 0.3)])
		Kit.hand(jobs, canopy, r, 1.2, 0.8)
		Kit.hand(jobs, top, r, 1.2, 0.8)
		var mid_pt: Vector2 = shifted(part, out, (float(ps[0]) + float(ps[1])) * 0.5)[int(part.size() * 0.1)]
		jobs.append(["disc", mid_pt + Kit.LIFT * 5.0, 6.0, WHITE])
		jobs.append(["ring", mid_pt + Kit.LIFT * 5.0, 6.0, 1.0, Color(PENCIL, 0.8)])
		jobs.append(["text_rot", mid_pt + Kit.LIFT * 5.0, 0.0, String(ps[2]), 8, Color(PENCIL, 0.9)])
	# a train standing at platform 1, on the first loop
	var d0 := length_of(loop1.slice(0, a + 1))  # on the straight, clear of the points
	var room := length_of(loop1.slice(a, b + 1))
	train(jobs, loop1, d0, int((room - 56.0) / 77.0), r)
	# the foot overbridge across everything, with stairs down
	var m := n / 2
	var tan := (run[m + 1] - run[m - 1]).normalized()
	var nv := tan.orthogonal()
	if nv.dot(out) < 0.0:
		nv = -nv
	var fa := run[m] - nv * (TRACKS * 0.5 + 18.0)
	var fb := run[m] + nv * (TRACKS * 0.5 + 170.0)
	var fob := PackedVector2Array([fa - tan * 7.0, fa + tan * 7.0, fb + tan * 7.0, fb - tan * 7.0])
	if not Kit.old:
		_stand_station(jobs, run[m], tan, nv, fa, fb, fob, r)
		return
	Kit.shadow(jobs, fob, 26.0)
	var froof := Kit.block(jobs, fob, 26.0, r, "plain")
	jobs.append(["fill", froof, PAPER])
	Kit.hatch(jobs, froof, 3.0, nv.angle(), Color(PENCIL, 0.2), 0.8)
	Kit.hand(jobs, froof, r, 1.3, 0.85)
	for o: float in [TRACKS * 0.5 + 30.0, TRACKS * 0.5 + 96.0]:  # stairs down to the platforms
		var sc := run[m] + nv * o + tan * 18.0
		var st := Kit._obox(sc, tan, Vector2(12.0, 5.0))
		jobs.append(["fill", st, PAPER])
		Kit.hatch(jobs, st, 2.0, nv.angle(), Color(PENCIL, 0.4), 0.7)
	# the station building and forecourt beyond the last loop
	var bc := run[m] + nv * (TRACKS * 0.5 + 196.0)
	var bld := Kit._obox(bc, tan, Vector2(110.0, 26.0))
	Kit.shadow(jobs, bld, 30.0)
	var broof := Kit.block(jobs, bld, 28.0, r, "windows")
	jobs.append(["fill", broof, PAPER])
	Kit.hatch(jobs, broof, 3.0, tan.angle() + PI * 0.5, Color(TILES[0], 0.28), 1.3)
	Kit.hand(jobs, broof, r, 1.7, 0.9)
	var bm := (broof[0] + broof[2]) * 0.5
	jobs.append(["text_rot", bm, tan.angle(), "DOODLE JN", 10, Color(PENCIL, 0.85)])
	var fore := Kit._obox(bc + nv * 62.0, tan, Vector2(120.0, 26.0))
	jobs.append(["fill", fore, Color(0.85, 0.84, 0.8, 0.6)])
	Kit.hand(jobs, fore, r, 1.0, 0.5)
	for j in 6:  # autos (small, yellow and black) and taxis
		var q := bc + nv * 62.0 + tan * (j - 2.5) * 34.0
		if j % 2 == 0:
			var auto := Kit._obox(q, nv, Vector2(6.0, 4.5))
			jobs.append(["fill", auto, Color(YELLOW, 0.8)])
			jobs.append(["fill", Kit._obox(q + nv * 1.5, nv, Vector2(3.5, 4.0)), Color(0.2, 0.2, 0.2, 0.6)])
			Kit.hand(jobs, auto, r, 0.8, 0.8)
		else:
			Kit.car(jobs, q, nv.angle(), r)


## A platform in lengths (so that a train or a bridge can come between them in the drawing), a ribbed canopy on
## columns over its middle.
static func _stand_platform(jobs: Array, part: PackedVector2Array, out: Vector2, o0: float, o1: float, number: String) -> void:
	var a := shifted(part, out, o0)
	var b := shifted(part, out, o1)
	var a2 := shifted(part, out, o0 + 4.0)
	var b2 := shifted(part, out, o1 - 4.0)
	var n := part.size()
	var from := int(n * 0.18)
	var to := int(n * 0.82)
	var k := 0
	while k < n - 1:
		var e := mini(k + 5, n - 1)
		var q := PackedVector2Array([a[k], a[e], b[e], b[k]])
		Kit.stand(jobs, q, 6.0, func(pen) -> void:
			pen.small_box(q, 0.0, 6.0, 9, Color(0.82, 0.74, 0.64), Color(0.93, 0.89, 0.8), 1.7)
			for s: Array in [[a[k], a[e], b[k]], [b[k], b[e], a[k]]]:  # the yellow safety line
				var inn: Vector2 = ((s[2] as Vector2) - s[0]).normalized() * 3.5
				pen.line((s[0] as Vector2) + inn, (s[1] as Vector2) + inn, 6.2, 6.2, 1.3, Color(0.95, 0.76, 0.25), 0.0))
		if k >= from and e <= to:
			var c := PackedVector2Array([a2[k], a2[e], b2[e], b2[k]])
			Kit.stand(jobs, c, 30.0, func(pen) -> void:
				var m := (a2[k] + b2[k]) * 0.5
				pen.upright(m, 6.0, 26.0, 2.2, pen.across)
				pen.small_box(c, 26.0, 29.0, 10, Color(0.8, 0.44, 0.36), Color(0.72, 0.82, 0.86), 1.8)
				for j in range(1, 5):
					pen.line(a2[k].lerp(a2[e], j / 5.0), b2[k].lerp(b2[e], j / 5.0), 29.2, 29.2, 0.8, pen.INK, 0.0)
				pen.line((a2[k] + b2[k]) * 0.5, (a2[e] + b2[e]) * 0.5, 29.2, 29.2, 1.8))
		k = e
	var p := (a[int(n * 0.1)] + b[int(n * 0.1)]) * 0.5
	Kit.stand(jobs, Kit._obox(p, Vector2.RIGHT, Vector2(7, 3)), 24.0, func(pen) -> void:  # its number on a post
		pen.upright(p, 6.0, 24.0, 1.5, pen.across)
		pen.disc(p + pen.away * 2.0, 7.0, 24.0, Color(0.36, 0.54, 0.8))
		pen.trace(pen.ring(p + pen.away * 2.0, 7.0, 12), [24.0], 1.4)
		if number == "1":
			pen.line(p - pen.away * 2.0, p + pen.away * 6.0, 24.2, 24.2, 1.6, Color(0.98, 0.97, 0.94), 0.0)
		else:
			for s: float in [-2.0, 2.0]:
				pen.line(p - pen.away * 2.0 + pen.across * s, p + pen.away * 6.0 + pen.across * s, 24.2, 24.2, 1.5, Color(0.98, 0.97, 0.94), 0.0))


static func _stand_station(jobs: Array, at_: Vector2, tan: Vector2, nv: Vector2, fa: Vector2, fb: Vector2, fob: PackedVector2Array, r: RandomNumberGenerator) -> void:
	Kit.shadow(jobs, fob, 44.0)
	Kit.stand(jobs, fob, 60.0, func(pen) -> void:  # the footbridge over everything
		for e: float in [0.02, 0.36, 0.7, 0.98]:
			for s: float in [-5.0, 5.0]:
				pen.upright(fa.lerp(fb, e) + tan * s, 0.0, 42.0, 2.0, pen.across)
		pen.small_box(fob, 42.0, 45.0, 10, Color(0.7, 0.72, 0.74), Color(0.9, 0.87, 0.8), 1.8)
		pen.small_box(fob, 45.0, 56.0, 1, Color(0.66, 0.82, 0.9), Color(0.8, 0.44, 0.36), 1.8)
		var roof := Kit._obox((fa + fb) * 0.5, nv, Vector2(fa.distance_to(fb) * 0.5 + 2.0, 9.0))
		pen.pitched(roof, 56.0, 6.0, Color(0.82, 0.46, 0.38), 0.0, Color(0.95, 0.9, 0.8), 2.0, 11))
	for o: float in [TRACKS * 0.5 + 30.0, TRACKS * 0.5 + 96.0]:  # stairs down to the platforms
		var sc := at_ + nv * o + tan * 24.0
		Kit.stand(jobs, Kit._obox(sc, tan, Vector2(19.0, 5.0)), 42.0, func(pen) -> void:
			for j in 8:
				var s := sc + tan * (17.0 - j * 4.6)
				pen.small_box(Kit._obox(s, tan, Vector2(2.4, 5.0)), 4.0, 10.0 + j * 4.5, 9, Color(0.84, 0.8, 0.72), Color(0.93, 0.9, 0.83), 1.0)
			for s: float in [-5.0, 5.0]:
				pen.stroke(sc + tan * 18.0 + nv * s, sc - tan * 18.0 + nv * s, 18.0, 52.0, pen.away * 1.2, 0.0))
	var bc := at_ + nv * (TRACKS * 0.5 + 196.0)
	var bld := Kit._obox(bc, tan, Vector2(110.0, 24.0))
	Kit.shadow(jobs, bld, 46.0)
	var brick := Color(0.88, 0.58, 0.44)
	var tile := Color(0.56, 0.64, 0.72)
	Kit.stand(jobs, bld, 76.0, func(pen) -> void:  # the building: a long hall, two end blocks, a clock tower
		var parts: Array = []
		parts.append([bc, func() -> void:
			pen.box(bld, 0.0, 28.0, 8, brick, tile, 3.0)
			pen.pitched(bld, 28.0, 14.0, tile, 0.0, brick, 2.6)])
		for e: float in [-1.0, 1.0]:
			var q := Kit._obox(bc + tan * e * 92.0, tan, Vector2(20.0, 29.0))
			parts.append([bc + tan * e * 92.0 - pen.away * 4.0, func() -> void:
				pen.box(q, 0.0, 36.0, 8, brick.lightened(0.12), tile, 3.0)
				pen.pitched(q, 36.0, 14.0, tile, 1.0, brick, 2.6)])
		var ct := Kit._obox(bc - pen.away * 6.0, tan, Vector2(11.0, 11.0))
		parts.append([bc - pen.away * 12.0, func() -> void:
			pen.box(ct, 0.0, 66.0, 9, Color(0.95, 0.86, 0.68), tile, 2.8)
			pen.pitched(ct, 66.0, 12.0, Color(0.82, 0.42, 0.34), 1.0, brick, 2.4)
			var front := nv if nv.dot(pen.away) < 0.0 else -nv
			var m: Vector2 = bc - pen.away * 6.0 + front * 11.6
			var clock := PackedVector2Array()
			var hs: Array = []
			for j in 13:
				clock.append(m + tan * cos(j * TAU / 12.0) * 6.5)
				hs.append(55.0 + sin(j * TAU / 12.0) * 6.5)
			for j in 12:
				for q: Array in [[m, 55.0], [clock[j], hs[j]], [clock[j + 1], hs[j + 1]]]:
					pen._corner(q[0], q[1], Vector2(0.3, 0.3), 10, Color(0.98, 0.97, 0.93), 0.0, 9.0)
				pen.stroke(clock[j], clock[j + 1], hs[j], hs[j + 1], pen.across * 0.5, 0.9, 9.0, pen.INK, 1.0)
			pen.stroke(m, m, 55.0, 60.0, tan * 0.9, 0.0)
			pen.stroke(m, m + tan * 4.0, 55.0, 55.0, Vector2.ZERO, 0.9)])
		parts.sort_custom(func(x: Array, y: Array) -> bool: return (x[0] as Vector2).dot(pen.away) > (y[0] as Vector2).dot(pen.away))
		for p: Array in parts:
			(p[1] as Callable).call())
	var fore := Kit._obox(bc + nv * 62.0, tan, Vector2(120.0, 26.0))
	jobs.append(["fill", fore, Color(0.85, 0.84, 0.8, 0.6)])
	Kit.hand(jobs, fore, r, 1.0, 0.5)
	jobs.append(["text_rot", bc + nv * 94.0, tan.angle(), "DOODLE JN", 14, Color(PENCIL, 0.9)])
	for j in 6:  # autos and taxis waiting outside
		var q := bc + nv * 62.0 + tan * (j - 2.5) * 34.0
		if j % 2 == 0:
			Kit.stand(jobs, Kit._obox(q, nv, Vector2(8.0, 5.0)), 13.0, func(pen) -> void:
				pen.small_box(Kit._obox(q, nv, Vector2(8.0, 5.0)), 1.0, 6.0, 10, Color(0.95, 0.78, 0.28), Color(0.95, 0.78, 0.28), 1.4)
				pen.small_box(Kit._obox(q - nv * 1.5, nv, Vector2(5.5, 4.6)), 6.0, 13.0, 10, Color(0.3, 0.32, 0.36), Color(0.95, 0.78, 0.28), 1.4))
		else:
			Kit.car(jobs, q, nv.angle(), r)


# ---------------------------------------------------------------- roadblocks

## A closed road: a barrier across it, `mouth` its middle, `across` along it, `into` into the closed road.
## One of: striped barricade boards with warning lamps, cones and a ROAD CLOSED sign; a row of concrete
## barriers with a no-entry sign; or construction fencing with sandbags and cones.
static func roadblock(jobs: Array, mouth: Vector2, across: Vector2, into: Vector2, w: float, r: RandomNumberGenerator) -> void:
	for e: float in [-0.4, 0.4]:
		Kit.shine(mouth + into * 10.0 + across * w * e, 17.0, Color(1.0, 0.6, 0.14), 58.0, "blink")
	match r.randi() % 3:
		0:
			for row in 2:
				var c := mouth + into * (8.0 + row * 14.0) + across * (row * 6.0 - 3.0)
				var board := Kit._obox(c, across, Vector2(w * 0.42, 3.0))
				if not Kit.old:
					Kit.shadow(jobs, board, 12.0)
					Kit.stand(jobs, board, 18.0, func(pen) -> void:
						var white := Color(0.97, 0.96, 0.92)
						for e: float in [-0.36, 0.36]:
							pen.upright(c + across * w * e, 0.0, 14.0, 1.8, pen.across)
						pen.small_box(Kit._obox(c, across, Vector2(w * 0.42, 1.4)), 7.0, 14.0, 10, white, white, 1.6)
						var face: Vector2 = into if into.dot(pen.away) < 0.0 else -into
						var n := maxi(3, int(w * 0.84 / 11.0))
						for k in n:
							var p0 := c + face * 2.0 + across * (-w * 0.42 + (k + 0.2) * w * 0.84 / n)
							pen.stroke(p0, p0 + across * 4.5, 7.5, 13.5, across * 2.0, 0.0, 9.0, Color(0.88, 0.28, 0.24), 0.0)
						for e: float in [-0.4, 0.4]:
							pen.drum(c + across * w * e, 2.4, 14.0, 19.0, Color(1.0, 0.76, 0.2), Color(1.0, 0.85, 0.4), -pen.away, 1.0))
					continue
				var broof := Kit.block(jobs, board, 6.0, r, "plain")
				jobs.append(["fill", broof, WHITE])
				var stripes := PackedVector2Array()
				var x := -w * 0.42
				while x < w * 0.42:
					var p0 := c + LIFT * 6.0 + across * x
					stripes.append_array(PackedVector2Array([p0 - into * 3.0, p0 + across * 3.0 + into * 3.0]))
					x += 6.0
				jobs.append(["multi_c", stripes, 2.4, Color(RED, 0.85)])
				Kit.hand(jobs, broof, r, 1.0, 0.85)
				for e: float in [-1.0, 1.0]:
					jobs.append(["disc", c + LIFT * 9.0 + across * e * w * 0.4, 2.2, Color(1.0, 0.75, 0.15, 0.95)])
			for k in 3:
				cone(jobs, mouth - into * 6.0 + across * (k - 1) * w * 0.3, r)
			_sign(jobs, mouth + into * 36.0 + across * w * 0.3, across, "ROAD CLOSED", r)
		1:  # water-filled barriers, red and white, two staggered rows; lamps, cones, no entry and a diversion
			var n := maxi(2, ceili(w / 18.0))  # right across the road
			var step := w / n
			for row in 2:
				for k in n - row:
					var c := mouth + into * (10.0 + row * 12.0) + across * (-w * 0.5 + step * (0.5 + k + row * 0.5))
					var blk := Kit._obox(c, across, Vector2(step * 0.45, 4.0))
					if not Kit.old:
						var tint := Color(0.88, 0.32, 0.27) if (k + row) % 2 == 0 else Color(0.97, 0.96, 0.92)
						Kit.stand(jobs, blk, 10.0, func(pen) -> void: pen.small_box(blk, 0.0, 10.0, 9, tint, tint, 1.6))
						continue
					var top := Kit.block(jobs, blk, 7.0, r, "plain")
					jobs.append(["fill", top, Color(RED, 0.9) if (k + row) % 2 == 0 else WHITE])
					Kit.hand(jobs, top, r, 1.1, 0.9)
					if row == 0 and k % 2 == 0:  # a warning lamp on every other one
						jobs.append(["disc", c + LIFT * 10.0, 2.2, Color(1.0, 0.75, 0.15, 0.95)])
			for e: float in [-1.0, 1.0]:
				cone(jobs, mouth - into * 5.0 + across * e * w * 0.38, r)
			cone(jobs, mouth - into * 8.0, r)
			var sp := mouth + into * 34.0 - across * w * 0.32  # no entry, on a post at the side
			jobs.append(["disc", sp + LIFT * 16.0, 6.5, Color(RED, 0.9)])
			Kit.line(jobs, sp + LIFT * 16.0 - across * 4.0, sp + LIFT * 16.0 + across * 4.0, r, 2.0, 1.0, WHITE)
			Kit.line(jobs, sp, sp + LIFT * 16.0, r, 1.2, 0.8)
			var dp := mouth - into * 14.0 + across * (w * 0.5 + 10.0)  # the diversion sign, on the pavement
			var dt := dp + LIFT * 14.0
			Kit.line(jobs, dp, dt, r, 1.2, 0.8)
			var db := Kit._obox(dt, across, Vector2(14.0, 5.0))
			jobs.append(["fill", db, Color(YELLOW, 0.95)])
			Kit.hand(jobs, db, r, 1.0, 0.9)
			jobs.append(["poly_c", PackedVector2Array([dt - across * 8.0, dt + across * 6.0, dt + across * 3.0 - into * 3.0, dt + across * 6.0, dt + across * 3.0 + into * 3.0]), 1.4, Color(PENCIL, 0.9)])
		_:
			var n := maxi(2, ceili((w - 4.0) / 16.0))  # right across the road
			var step := (w - 4.0) / n
			var mesh := PackedVector2Array()
			for k in n:
				var a := mouth + into * 12.0 + across * (-w * 0.5 + 2.0 + k * step)
				var b := a + across * (step - 1.0)
				var panel := PackedVector2Array([a, b, b + LIFT * 14.0, a + LIFT * 14.0])
				if not Kit.old:
					Kit.stand(jobs, Kit._obox((a + b) * 0.5, across, Vector2(step * 0.5, 1.5)), 20.0, func(pen) -> void:
						pen.fence(a, b, 20.0, 5.5, 2)
						for q: Vector2 in [a, b]:
							pen.upright(q, 0.0, 20.0, 1.8, pen.across)
						pen.stroke(a, b, 19.5, 19.5, pen.away * 1.6, 0.0))
					continue
				jobs.append(["poly_c", closed(panel), 1.0, Color(PENCIL, 0.75)])
				Kit.hatch(jobs, panel, 2.5, across.angle() + 0.8, Color(PENCIL, 0.25), 0.6)
				jobs.append(["fill", Kit._obox(a, across, Vector2(3.0, 2.0)), Color(0.8, 0.78, 0.74, 0.95)])
				mesh.append(a)
			for k in 3:
				jobs.append(["disc", mouth + into * 4.0 + across * (k - 1) * 10.0, 3.0, Color(0.72, 0.64, 0.48, 0.85)])
			cone(jobs, mouth - into * 4.0 - across * w * 0.35, r)
			cone(jobs, mouth - into * 4.0 + across * w * 0.35, r)
			_sign(jobs, mouth - into * 10.0 + across * (w * 0.5 + 12.0), across, "ROAD WORKS", r)
			var skip := Kit._obox(mouth + into * 40.0 + across * w * 0.15, across, Vector2(14.0, 8.0))  # a skip behind the fence
			if not Kit.old:
				Kit.prop(jobs, mouth + into * 40.0 + across * w * 0.15, 40.0, Kit.THINGS, 9, Color(0.94, 0.74, 0.28))
				return
			var stop := Kit.block(jobs, skip, 8.0, r, "plain")
			jobs.append(["fill", stop, Color(YELLOW, 0.85)])
			jobs.append(["fill", Kit._obox((stop[0] + stop[2]) * 0.5, across, Vector2(11.0, 5.0)), Color(0.5, 0.45, 0.4, 0.7)])
			Kit.hand(jobs, stop, r, 1.1, 0.9)


static func cone(jobs: Array, c: Vector2, r: RandomNumberGenerator) -> void:
	if not Kit.old:
		Kit.stand(jobs, Kit._obox(c, Vector2.RIGHT, Vector2(5, 5)), 13.0, func(pen) -> void:
			var orange := Color(0.96, 0.5, 0.2)
			pen.small_box(Kit._obox(c, pen.across, Vector2(5.0, 4.0)), 0.0, 1.5, 10, orange.darkened(0.25), orange.darkened(0.25), 0.8)
			for q: Array in [[c - pen.across * 3.8, 1.5], [c + pen.across * 3.8, 1.5], [c + pen.across * 0.8, 22.0], [c - pen.across * 3.8, 1.5], [c + pen.across * 0.8, 22.0], [c - pen.across * 0.8, 22.0]]:
				pen._corner(q[0], q[1], Vector2(0.2, 0.2), 10, orange, 0.0, 9.0)
			for e: Array in [[8.0, 2.8], [14.0, 2.0]]:  # two white bands
				pen.stroke(c - pen.across * e[1], c + pen.across * e[1], e[0], e[0], Vector2.ZERO, 1.6, 9.0, Color(0.98, 0.97, 0.94), 0.0)
			for e: float in [-1.0, 1.0]:
				pen.stroke(c + pen.across * e * 3.8, c + pen.across * e * 0.8, 1.5, 22.0, pen.across * 0.6, 0.0, 9.0, pen.INK, 0.5)
			pen.stroke(c - pen.across, c + pen.across, 22.0, 22.0, Vector2.ZERO, 0.6, 9.0))
		return
	jobs.append(["fill", Kit._obox(c, Vector2.RIGHT, Vector2(4.0, 4.0)), Color(0.95, 0.42, 0.12, 0.9)])
	jobs.append(["poly_c", PackedVector2Array([c, c + LIFT * 9.0]), 2.6, Color(1.0, 0.5, 0.16, 0.95)])
	jobs.append(["disc", c + LIFT * 5.0, 1.4, WHITE])


static func _sign(jobs: Array, p: Vector2, across: Vector2, text: String, r: RandomNumberGenerator) -> void:
	var top := p + LIFT * 16.0
	Kit.line(jobs, p, top, r, 1.2, 0.8)
	var board := Kit._obox(top, across, Vector2(text.length() * 2.3 + 4.0, 5.0))  # as long as its words
	jobs.append(["fill", board, Color(RED, 0.9)])
	Kit.hand(jobs, board, r, 1.0, 0.9)
	jobs.append(["text_rot", top, across.angle(), text, 6, WHITE])
