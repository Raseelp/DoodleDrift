extends Node
## The mountain pass's mountains, drawn the way the dam's hills are: rising either side of the road from a
## little way off it to ridges and down again, softly shaded in graphite by the sun, with pencil contour
## lines, hachures down the steep and shaded slopes, ridge lines, scrub and boulders, fading into the paper.
##
## - Their height is one world-wide pattern (_mh), so pieces and both sides of the road meet without a seam;
##   it is added to the ground's own height (depth.gd), drawn through uvh_mat.
## - Nothing is drawn on anything: they fade out before any road, and round plots (woods, rocks, fields,
##   stations, a dam, a river), side roads, notes and the start page's writing.
## - A stretch is drawn only once the road beyond it is laid (so no later road runs over it), fading in;
##   then its outer part is booked, so the road, plots, rivers and set pieces still to come keep off it.
## - Built in small steps (a few columns a frame), dropped with the road behind the car.

const Depth = preload("res://scripts/depth.gd")
const Wonders = preload("res://scripts/wonders.gd")
const PENCIL := Color(0.22, 0.22, 0.26)
const ROWS := [0.0, 20.0, 45.0, 75.0, 110.0, 150.0, 200.0, 260.0, 330.0, 410.0, 490.0, 570.0, 650.0]
const COL_STEP := 5  # road points between columns (40 px: fine enough that fades are smooth)
const CHUNK := 3  # columns a step (a few ms on PC: more was a hitch on a phone)
const AHEAD := 700.0  # the road laid this far past a stretch before its mountains are drawn
const REACH := 700.0  # where they have faded out, from the road's centre
## How a pass can look, one for a whole stretch of it, never the same twice running (open_more.gd LOOKS; off: always "green").
## "tint": low down, higher, at the top; "from": over which part of the height (0..1) each turns into the next; "lines": the
## heights drawn round and their pen; "trees": how many (of 1) of the squares have one, which, their colours; "rocks": how many a boulder.
const LOOKS := {
	"green": {"tint": [Color(0.82, 0.9, 0.7), Color(0.92, 0.8, 0.58), Color(0.72, 0.7, 0.76)], "from": [0.1, 0.55, 0.6, 1.0], "trees": 0.0, "rocks": 0.05},
	"tea": {"tint": [Color(0.8, 0.91, 0.62), Color(0.68, 0.85, 0.5), Color(0.62, 0.78, 0.5)], "from": [0.1, 0.5, 0.6, 1.0], "lines": [22.0, 31.0, 40.0, 49.0, 58.0, 67.0, 76.0, 85.0, 94.0, 103.0, 112.0, 121.0, 130.0, 139.0],
		"pen": Color(0.34, 0.55, 0.28, 0.62), "wide": 4.2, "trees": 0.05, "kinds": [[12, 0], [13, 3]], "leaf": [Color(0.5, 0.68, 0.38), Color(0.42, 0.6, 0.36)], "rocks": 0.0},
	"rock": {"tint": [Color(0.94, 0.88, 0.68), Color(0.96, 0.77, 0.52), Color(0.86, 0.64, 0.46)], "from": [0.05, 0.4, 0.55, 0.9], "lines": [18.0, 30.0, 38.0, 58.0, 66.0, 78.0, 98.0, 106.0, 118.0, 138.0],
		"pen": Color(0.5, 0.32, 0.2, 0.5), "wide": 1.5, "trees": 0.05, "kinds": [[13, 3]], "leaf": [Color(0.62, 0.66, 0.4)], "rocks": 0.2},
	"snow": {"tint": [Color(0.79, 0.87, 0.74), Color(0.64, 0.71, 0.81), Color(1.0, 1.0, 1.0)], "from": [0.06, 0.34, 0.5, 0.7], "lines": [18.0, 38.0, 58.0, 78.0, 98.0, 118.0, 138.0], "pen": Color(0.24, 0.3, 0.42, 0.5), "wide": 1.0, "trees": 0.6, "top": 0.42, "kinds": [[12, 2], [13, 2]], "leaf": [Color(0.3, 0.5, 0.42), Color(0.26, 0.44, 0.42)], "rocks": 0.05},
	"woods": {"tint": [Color(0.74, 0.86, 0.62), Color(0.62, 0.76, 0.54), Color(0.6, 0.68, 0.58)], "from": [0.1, 0.55, 0.6, 1.0], "trees": 0.95, "twice": true, "kinds": [[12, 2], [13, 2], [12, 2], [12, 0]], "leaf": [Color(0.3, 0.5, 0.36), Color(0.36, 0.57, 0.36), Color(0.27, 0.45, 0.38)], "rocks": 0.0},
}
var looks := {}  # where a stretch of the pass begins -> its look
var look_last := ""

var g: Node
var depth: Node
var r := RandomNumberGenerator.new()
var pending: Array = []  # [la, lb, side]: stretches of the pass waiting for the road beyond them
var ranges: Array = []  # [from, to]: each unbroken run of hills, so that its two ends can fade into the paper
var queue: Array = []  # [la, lb, side, col_from, col_stop]: building, a chunk a step (col_stop -1: to the end)
var built: Array = []  # [area, box, node, la, lb, side, c0, c1]: each chunk drawn (redrawn if a road comes in)
var near: Object  # the road near here (wonders.gd Near), rebuilt when the road has changed
var near_key := -1.0
var layer: Node2D  # under the street's plots


func setup(game: Node) -> void:
	g = game
	depth = game.depth
	r.randomize()
	layer = Node2D.new()
	g.street.layer.add_child(layer)
	g.street.layer.move_child(layer, 0)


## After each new piece of road: the pass's stretches queue up; those the road has gone far enough past
## are built.
func on_block(from: int) -> void:
	var lens: PackedFloat32Array = g.lens
	var n := lens.size()
	if n - from < 3:
		return
	while half_done.is_valid():
		_finish_step()
	var la: float = lens[from]
	var lb: float = lens[n - 1]
	if g.street.district_at((la + lb) * 0.5) == "pass" and not g.street._skipped((la + lb) * 0.5, (la + lb) * 0.5):
		for side in [-1.0, 1.0]:
			pending.append([la, lb, side])
		if ranges.is_empty() or absf(float(ranges[-1][1]) - la) > 1.0:
			ranges.append([la, lb])
		else:
			ranges[-1][1] = lb
	var front: float = lens[n - 1]
	while not pending.is_empty() and float(pending[0][1]) + AHEAD < front:
		var p: Array = pending.pop_front()
		if float(p[0]) < lens[0]:
			continue  # (already behind the car)
		queue.append([p[0], p[1], p[2], 0, -1])
	# road laid into mountains already drawn (rare: most of the road coming back is laid before they are):
	# that chunk is drawn again, round it
	var road: PackedVector2Array = g.road
	var k := from
	while k < n:
		var q := road[k]
		var j := 0
		while j < built.size():
			var b: Array = built[j]
			if (b[1] as Rect2).has_point(q) and Geometry2D.is_point_in_polygon(q, b[0]):
				if is_instance_valid(b[2]):
					(b[2] as Node).queue_free()
				queue.append([b[3], b[4], b[5], b[6], b[7]])
				built.remove_at(j)
				continue
			j += 1
		k += 3
	var keep: Array = []
	for b in built:  # dropped with the road behind the car
		if float(b[4]) + 400.0 >= lens[0]:
			keep.append(b)
		elif is_instance_valid(b[2]):
			(b[2] as Node).queue_free()
	built = keep


var half_done := Callable()  # what is still to do of the step begun last


func _finish_step() -> void:
	if half_done.is_valid():
		var step := half_done
		half_done = Callable()
		step.call()


var grown := 0


func _process(_d: float) -> void:
	if int(g.dbg["grow"]) != grown and g.clock > 0.1:  # (the road was laid on in this frame: the two together were 14 ms)
		grown = int(g.dbg["grow"])
		return
	if half_done.is_valid():
		_finish_step()
		return
	if queue.is_empty() or g.road.size() < 3:
		return
	var job: Array = queue[0]
	var done := _build(float(job[0]), float(job[1]), float(job[2]), int(job[3]))
	if done < 0 or (int(job[4]) >= 0 and done >= int(job[4])):
		queue.pop_front()
	else:
		job[3] = done


func _near_road() -> void:
	var key: float = g.lens[g.lens.size() - 1] + g.lens[0] * 0.001
	if key == near_key and near != null:
		return
	near_key = key
	near = EdgeNear.new()
	var road: PackedVector2Array = g.road
	for k in road.size():
		near.add(road[k], float(g.widths[k]) * 0.5)


## The road near here by cell, each point with its half width: how far p is from the nearest road's EDGE
## (roads differ in width: a wide pad's edge is further out than this stretch's).
class EdgeNear:
	const CELL := 150.0
	var cells := {}

	func add(p: Vector2, hw: float) -> void:
		var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		var a = cells.get(key)
		if a == null:
			a = []
			cells[key] = a
		a.append(Vector3(p.x, p.y, hw))

	func dist(p: Vector2) -> float:  # (from the edge; anything beyond about 450 counts as far)
		var cx := floori(p.x / CELL)
		var cy := floori(p.y / CELL)
		var best := 1e9
		for yy in range(cy - 5, cy + 6):  # (750 > REACH: the fade never loses the road at the outer rows)
			for xx in range(cx - 5, cx + 6):
				var a = cells.get(Vector2i(xx, yy))
				if a == null:
					continue
				for q in a:
					best = minf(best, p.distance_to(Vector2(q.x, q.y)) - q.z)
		return best


## How the pass looks at road length l.
func look_at(l: float) -> String:
	if not g.street.More.LOOKS:
		return "green"
	var key: float = g.street._chapter_start(l)
	if not looks.has(key):
		var all: Array = LOOKS.keys().filter(func(k: String) -> bool: return k != look_last)
		looks[key] = all[r.randi() % all.size()]
		look_last = looks[key]
		for old: float in looks.keys():
			if old < key - 60000.0:
				looks.erase(old)
	return looks[key]




## The mountains' height at world point p, before they are brought down near a road.
static func _mh(p: Vector2) -> float:
	var n := 0.5 + 0.24 * sin(p.x * 0.0021 + p.y * 0.0013) + 0.15 * sin(-p.x * 0.0047 + p.y * 0.0039 + 1.7) + 0.1 * sin(p.x * 0.011 - p.y * 0.009)
	return 50.0 + 130.0 * n


## Height and alpha at p, given its distance d to the nearest road and its clearance from other things.
func _at(p: Vector2, d: float, half: float, clear_k: float, wash: float) -> Vector2:
	var rise := smoothstep(half + 40.0, half + 280.0, d)
	var fall := 1.0 - smoothstep(REACH - 160.0, REACH, d)
	var h := _mh(p) * rise * fall * clear_k
	var a := smoothstep(half + 20.0, half + 230.0, d) * fall * clear_k
	if wash > 0.0:  # (their colour runs on over the open ground at their feet, to the road and under the woods there)
		a = maxf(a, smoothstep(half + 16.0, half + 170.0, d) * fall * wash * 0.8)
	return Vector2(h, a)


## How clear p is of everything else (0 on something, 1 well away from it).
func _clear_of(p: Vector2, obs: Array, soft := 200.0) -> float:
	var k := 1.0
	for ob in obs:
		if not (ob[0] as Rect2).has_point(p):
			continue
		match String(ob[1]):
			"poly":  # a smooth fade by the real distance to its edge (no stepped outline)
				var poly: PackedVector2Array = ob[2]
				if Geometry2D.is_point_in_polygon(p, poly):
					return 0.0
				var dd := INF
				for z in poly.size():
					var cp := Geometry2D.get_closest_point_to_segment(p, poly[z], poly[(z + 1) % poly.size()])
					dd = minf(dd, p.distance_to(cp))
				k = minf(k, smoothstep(6.0, soft, dd))
			"line":
				var lim: float = ob[3]
				for q in (ob[2] as PackedVector2Array):
					var dd := p.distance_to(q)
					if dd < lim:
						return 0.0
					k = minf(k, smoothstep(lim, lim + soft - 20.0, dd))
			_:
				return 0.0  # a rect: notes, the start page's writing
	return k


## What the mountains must keep off near the box: plots (grown a little, and more for the fade), side
## roads, notes, keep-clear rects.
func _obstacles(box: Rect2, wash := false) -> Array:
	var out: Array = []
	for pl in g.street.plots:
		if String(pl["district"]) == "mountain" or wash and String(pl["district"]) in ["pass", "river"]:
			continue
		var pb: Rect2 = pl["box"]
		if not pb.grow(200.0).intersects(box):
			continue
		out.append([pb.grow(200.0), "poly", pl["poly"]])  # (as far as the fade reaches: no step at the box edge)
	for sd in g.street.sides:
		var sb: Rect2 = sd["box"]
		var sg := float(sd["w"]) * 0.5 + 220.0
		if sb.grow(sg).intersects(box):
			out.append([sb.grow(sg), "line", sd["pts"], float(sd["w"]) * 0.5 + 20.0])
	if wash:  # (up to a river's rim)
		for rv: Dictionary in g.depth.rivers:
			var fine := PackedVector2Array()
			var rb := Rect2(rv["path"][0], Vector2.ZERO)
			for k in rv["path"].size() - 1:
				for j in 4:
					var q: Vector2 = (rv["path"][k] as Vector2).lerp(rv["path"][k + 1], j / 4.0)
					rb = rb.expand(q)
					if box.grow(400.0).has_point(q):
						fine.append(q)
			var rim: float = float(rv["hb"]) + 112.0
			if not fine.is_empty() and rb.grow(rim + 80.0).intersects(box):
				out.append([rb.grow(rim + 80.0), "line", fine, rim])
	for rr in g.scrib.rects:
		if (rr[0] as Rect2).grow(20.0).intersects(box):
			out.append([(rr[0] as Rect2).grow(20.0), "rect"])
	for z in g.street.keep_clear:
		if (z as Rect2).grow(20.0).intersects(box):
			out.append([(z as Rect2).grow(20.0), "rect"])
	return out


## Builds columns from `c0` of one side of the stretch la..lb (a chunk); returns the next column, or -1
## when the stretch is done.
func _build(la: float, lb: float, side: float, c0: int) -> int:
	var road: PackedVector2Array = g.road
	var ia: int = g.street._at(la)
	var ib: int = g.street._at(lb)
	if ib - ia < 4 or la < g.lens[0]:
		return -1
	var cols: Array = []
	var i := ia
	while i < ib:
		cols.append(i)
		i += COL_STEP
	cols.append(ib)
	if c0 >= cols.size() - 1:
		return -1
	var c1 := mini(c0 + CHUNK, cols.size() - 1)
	_near_road()
	var half: float = g.widths[mini(ia, g.widths.size() - 1)] * 0.5
	# the columns' points: out from the road's edge, square to it
	var P: Array = []
	var box := Rect2(road[cols[c0]], Vector2.ZERO)
	var ends: Array = []  # per column: 1 in the pass, fading out over ~300 of road where it isn't (no cut-off)
	for ci in range(c0, c1 + 1):
		var k: int = cols[ci]
		var lk: float = g.lens[k]
		var ok := 0.0
		for dl in [-300.0, -200.0, -100.0, 0.0, 100.0, 200.0, 300.0]:
			if g.street.district_at(lk + dl) == "pass" and not g.street._skipped(lk + dl, lk + dl):
				ok += 1.0
		var fade := smoothstep(0.0, 7.0, ok)
		for rg: Array in ranges:
			if lk >= float(rg[0]) - 1.0 and lk <= float(rg[1]) + 1.0:
				fade *= smoothstep(0.0, 300.0, lk - float(rg[0])) * smoothstep(0.0, 300.0, float(rg[1]) - lk)
		ends.append(fade)
		var nrm := Vector2.from_angle(g._dir_at(k) + PI * 0.5) * side
		var col: Array = []
		for o in ROWS:
			var p: Vector2 = road[k] + nrm * (half + 20.0 + float(o))
			col.append(p)
			box = box.expand(p)
		P.append(col)
	var obs := _obstacles(box.grow(20.0))
	var obs_wash: Array = _obstacles(box.grow(20.0), true) if g.street.More.LOOKS else []
	var light := Vector3(-0.5, -0.75, 1.1).normalized()
	var V: Array = []  # [pos, h, alpha, o, ground, light]
	for ci in P.size():
		var col: Array = []
		for ri in ROWS.size():
			var p: Vector2 = P[ci][ri]
			var d: float = near.dist(p) + half  # (as if from the centre of a road this wide, measured from the real edge)
			# folded ground (the inside of a bend, where the columns cross): much nearer a road than its row
			# should be, it fades away rather than doubling up with its neighbour in straight-edged shapes
			var expect := half + 20.0 + float(ROWS[ri])
			var fold: float = (smoothstep(expect - 170.0, expect - 40.0, d) if ri > 0 else 1.0) * float(ends[ci])
			var ck := 0.0
			var wash := 0.0
			if fold > 0.0 and d < REACH:  # (nothing of it is seen otherwise)
				ck = _clear_of(p, obs)
				if g.street.More.LOOKS:
					wash = (_clear_of(p, obs_wash, 80.0) if ck < 1.0 else 1.0) * fold
				ck *= fold
			var ha := _at(p, d, half, ck, wash)
			var lt := _vertex_light(p, light) if ha.y > 0.02 else 0.5
			col.append([p, ha.x, ha.y, float(ROWS[ri]), _ground(p) if ha.y > 0.02 else 0.0, lt])  # (ground and light once a corner)
		V.append(col)
	var look: Dictionary = LOOKS[look_at((la + lb) * 0.5)]
	var any := V.any(func(col: Array) -> bool: return col.any(func(q: Array) -> bool: return float(q[2]) >= 0.02))
	if any:
		var area := PackedVector2Array()  # all of it (for a road coming in later)
		var back := PackedVector2Array()
		for ci in P.size():
			area.append(P[ci][ROWS.size() - 1])
			back.append(P[ci][0])
		back.reverse()
		area.append_array(back)
		var grown := Geometry2D.offset_polygon(area, 150.0)  # (a road beside it reaches over its edge too)
		if not grown.is_empty():
			area = grown[0]
		var abox := Rect2(area[0], Vector2.ZERO)
		for q in area:
			abox = abox.expand(q)
		var seen := PackedVector3Array()  # (tools: its corners and how much shows there)
		for col in V:
			for q in col:
				seen.append(Vector3(q[0].x, q[0].y, q[2]))
		var entry := [area, abox, null, la, lb, side, c0, c1, seen]
		built.append(entry)
		half_done = func() -> void: _shape(V, look, entry)  # (the rest in the next two frames: all in one was a hitch)
		# from 120 out it is booked as a plot: plots, rivers and set pieces still to come keep off it (not
		# the road: booked for the road too, the pass's hairpins had nowhere to go and curled in fallbacks)
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for ci in P.size():
			outer.append(P[ci][ROWS.size() - 1])
			inner.append(P[ci][3])
		inner.reverse()
		outer.append_array(inner)
		if outer.size() >= 4 and not Geometry2D.triangulate_polygon(outer).is_empty():
			var ob := Rect2(outer[0], Vector2.ZERO)
			for q in outer:
				ob = ob.expand(q)
			g.street.plots.append({"poly": outer, "box": ob, "side": 0.0, "a": lb - 5000.0, "b": lb + 400.0, "district": "mountain"})
			g.street.taken.append([ob, lb + 400.0])
	return c1 if c1 < cols.size() - 1 else -1


## The second third of a step: its faces, what grows on them, and where its lines go.
func _shape(V: Array, look: Dictionary, entry: Array) -> void:
	var light := Vector3(-0.5, -0.75, 1.1).normalized()
	var segs: Array = []  # contour pieces: [a, b (x, y, height), level, alpha]
	var tint: Array = look["tint"]
	var from: Array = look["from"]
	var levels: Array = look.get("lines", LEVELS)
	var s = Depth.Solid.new(depth, true)  # (absolute: each corner's ground is already known)
	var ridge := PackedVector2Array()
	var ridge_h: Array = []
	for ci in V.size():
		var best := -1
		for ri in ROWS.size():
			if float(V[ci][ri][2]) > 0.6 and float(V[ci][ri][1]) > 45.0 and (best < 0 or float(V[ci][ri][1]) > float(V[ci][best][1])):
				best = ri
		if best >= 0:
			pass  # (no ridge line: the contours show the ridges, as on a map)
		if ci == V.size() - 1:
			continue
		for ri in ROWS.size() - 1:
			var ids := [[ci, ri], [ci + 1, ri], [ci + 1, ri + 1], [ci, ri + 1]]
			var amax := 0.0
			for id in ids:
				amax = maxf(amax, float(V[id[0]][id[1]][2]))
			if amax < 0.02:
				continue
			for tri in [[ids[0], ids[1], ids[2]], [ids[0], ids[2], ids[3]]]:
				var pts := PackedVector2Array()
				var hs: Array = []
				var cs: Array = []
				var amin := 1.0
				var v3: Array = []
				for id in tri:
					var q: Array = V[id[0]][id[1]]
					var gh := float(q[4])
					pts.append(q[0])
					hs.append(gh + float(q[1]))
					v3.append(Vector3(q[0].x, q[0].y, gh + float(q[1])))
					amin = minf(amin, float(q[2]))
				var nn: Vector3 = ((v3[1] as Vector3) - v3[0]).cross((v3[2] as Vector3) - v3[0]).normalized()
				if nn.z < 0.0:
					nn = -nn
				var b := clampf(nn.dot(light), 0.0, 1.0)
				for id in tri:
					var q: Array = V[id[0]][id[1]]
					var tone := 0.74 + 0.34 * float(q[5])
					var hk := clampf(float(q[1]) / 140.0, 0.0, 1.0)  # grass low down, dry earth above it, stone at the top
					var base: Color = (tint[0] as Color).lerp(tint[1], smoothstep(from[0], from[1], hk)).lerp(tint[2], smoothstep(from[2], from[3], hk))
					cs.append(Color(base.r * tone, base.g * tone, base.b * tone, float(q[2])))
				s.polyc(pts, hs, cs)
				if amin < 0.2:
					continue
				var h_low := minf(float(V[tri[0][0]][tri[0][1]][1]), minf(float(V[tri[1][0]][tri[1][1]][1]), float(V[tri[2][0]][tri[2][1]][1])))
				var h_top := maxf(float(V[tri[0][0]][tri[0][1]][1]), maxf(float(V[tri[1][0]][tri[1][1]][1]), float(V[tri[2][0]][tri[2][1]][1])))
				for lv: float in levels:  # contour pieces, joined and drawn as curves below
					if lv <= h_low or lv >= h_top:
						continue
					var cut := PackedVector2Array()
					var ch: Array = []
					for z in 3:
						var qa: Array = V[tri[z][0]][tri[z][1]]
						var qb: Array = V[tri[(z + 1) % 3][0]][tri[(z + 1) % 3][1]]
						var ha := float(qa[1])
						var hb := float(qb[1])
						if (ha - lv) * (hb - lv) < 0.0:
							var f: float = (lv - ha) / (hb - ha)
							var cp: Vector2 = (qa[0] as Vector2).lerp(qb[0], f)
							cut.append(cp)
							ch.append(lerpf(float(qa[4]), float(qb[4]), f) + lv + 0.4)
					if cut.size() == 2:
						segs.append([Vector3(cut[0].x, cut[0].y, ch[0]), Vector3(cut[1].x, cut[1].y, ch[1]), lv, amin])
				var slope := Vector2(nn.x, nn.y).length() / maxf(nn.z, 0.05)
				if slope > 0.15 and (b < 0.65 or r.randf() < 0.5):  # hachures down the slope
					var down := Vector2(nn.x, nn.y).normalized()
					var u1 := r.randf()
					var u2 := r.randf() * (1.0 - u1)
					var p: Vector2 = pts[0] + (pts[1] - pts[0]) * u1 + (pts[2] - pts[0]) * u2
					var hp := float(hs[0]) + (float(hs[1]) - float(hs[0])) * u1 + (float(hs[2]) - float(hs[0])) * u2
					var ln := 6.0 + 7.0 * minf(slope, 1.5)
					s.line(p, p + down * ln, hp + 0.5, hp + 0.5 - slope * ln, 0.8, Color(PENCIL, (0.12 + 0.3 * (1.0 - b)) * amin))
			var q00: Array = V[ci][ri]
			var q11: Array = V[ci + 1][ri + 1]
			var ma := minf(float(q00[2]), float(q11[2]))
			if ma > 0.6 and float(q00[3]) >= 120.0:
				var mid: Vector2 = ((q00[0] as Vector2) + q11[0]) * 0.5 + Vector2(r.randf_range(-20, 20), r.randf_range(-20, 20))
				var mh := (float(q00[4]) + float(q11[4]) + float(q00[1]) + float(q11[1])) * 0.5
				if r.randf() < 0.2:
					g.wonders._tuft(s, mid, mh + 0.6)
				elif r.randf() < float(look["rocks"]):
					g.wonders._rock(s, mid, r.randf_range(6, 11), mh)
			if ma > 0.3 and float(q00[1]) > 9.0 and float(q11[1]) > 9.0 and float(q00[3]) >= 45.0 and float(look["trees"]) > 0.0:
				for n in 1 + int(float(q00[3]) / 110.0) if look.get("twice", false) else 1:
					if r.randf() >= float(look["trees"]) or float(q00[1]) > 140.0 * float(look.get("top", 9.0)):
						continue
					var u := r.randf()
					var v := r.randf()
					var at := (q00[0] as Vector2).lerp(V[ci + 1][ri][0], u).lerp((V[ci][ri + 1][0] as Vector2).lerp(q11[0], u), v)
					var th := lerpf(lerpf(float(q00[4]) + float(q00[1]), float(V[ci + 1][ri][4]) + float(V[ci + 1][ri][1]), u), lerpf(float(V[ci][ri + 1][4]) + float(V[ci][ri + 1][1]), float(q11[4]) + float(q11[1]), u), v)
					var kind: Array = look["kinds"][r.randi() % (look["kinds"] as Array).size()]
					s.stood.append([at, th, r.randf_range(34.0, 54.0), kind[0], kind[1], look["leaf"][r.randi() % (look["leaf"] as Array).size()]])
	half_done = func() -> void:
		_contours(s, segs, look)
		var mi: MeshInstance2D = s.build(layer, depth.abs_mat)
		mi.modulate.a = 0.0
		mi.create_tween().tween_property(mi, "modulate:a", 1.0, 0.8)  # (fades in, never pops)
		entry[2] = mi


const LEVELS := [18.0, 38.0, 58.0, 78.0, 98.0, 118.0, 138.0]


## Contour lines as a hand draws them on a relief map: each level's pieces joined into one line, rounded
## into a smooth curve, then drawn with the pencil's pressure coming and going, a slight wobble, every
## fifth one heavier (an index contour), and the line lifting off now and then.
func _contours(s, segs: Array, look: Dictionary) -> void:
	var pen: Color = look.get("pen", Color(PENCIL, 0.3))
	var wide: float = look.get("wide", 0.0)
	var by_level := {}
	for sg in segs:
		if not by_level.has(sg[2]):
			by_level[sg[2]] = []
		by_level[sg[2]].append(sg)
	for lv in by_level:
		var pieces: Array = by_level[lv]
		var ends := {}  # rounded end point -> pieces touching it
		for i in pieces.size():
			for e in 2:
				var key := _key(pieces[i][e])
				if not ends.has(key):
					ends[key] = []
				ends[key].append(i)
		var used := {}
		for i in pieces.size():
			if used.has(i):
				continue
			used[i] = true
			var line: Array = [pieces[i][0], pieces[i][1]]
			var alpha: float = pieces[i][3]
			for dir in 2:  # grow it both ways along touching pieces
				var grow := true
				while grow:
					grow = false
					var tip: Vector3 = line[line.size() - 1] if dir == 0 else line[0]
					for j in ends.get(_key(tip), []):
						if used.has(j):
							continue
						used[j] = true
						var nxt: Vector3 = pieces[j][1] if _key(pieces[j][0]) == _key(tip) else pieces[j][0]
						if dir == 0:
							line.append(nxt)
						else:
							line.push_front(nxt)
						alpha = minf(alpha, float(pieces[j][3]) + 0.3)
						grow = true
						break
			if line.size() < 3:
				continue
			for it in 2:  # rounded into a curve (corner cutting)
				var sm: Array = [line[0]]
				for k in line.size() - 1:
					var a: Vector3 = line[k]
					var b: Vector3 = line[k + 1]
					sm.append(a.lerp(b, 0.25))
					sm.append(a.lerp(b, 0.75))
				sm.append(line[line.size() - 1])
				line = sm
			var index: bool = float(lv) == 78.0  # (one level drawn heavier, like an index contour)
			var w := wide if wide > 0.0 else 1.15 if index else 0.75
			var t := r.randf() * 10.0
			for k in line.size() - 1:
				t += 0.37
				if r.randf() < 0.025:
					continue  # the pencil lifts
				var a: Vector3 = line[k]
				var b: Vector3 = line[k + 1]
				var wob := Vector2(sin(t * 1.7), cos(t * 1.3)) * 0.6
				var pr := 0.75 + 0.25 * sin(t)  # its pressure coming and going
				s.line(Vector2(a.x, a.y) + wob, Vector2(b.x, b.y) + wob, a.z + 0.4, b.z + 0.4, w * pr, Color(pen, (0.42 if index and wide == 0.0 else pen.a) * pr * clampf(alpha, 0.0, 1.0)))


static func _key(v: Vector3) -> Vector2i:
	return Vector2i(roundi(v.x * 4.0), roundi(v.y * 4.0))


func _ground(p: Vector2) -> float:
	return depth.height_at(p)


## How lit the mountains are at p (from their slope there, by small steps either way).
func _vertex_light(p: Vector2, light: Vector3) -> float:
	var e := 24.0
	var dx := _mh(p + Vector2(e, 0)) - _mh(p - Vector2(e, 0))
	var dy := _mh(p + Vector2(0, e)) - _mh(p - Vector2(0, e))
	var nn := Vector3(-dx, -dy, 2.0 * e).normalized()
	return clampf(nn.dot(light), 0.0, 1.0)
