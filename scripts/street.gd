extends Node2D
## The doodle street world, step 1 (docs/street-world-plan.md): districts, the flat street drawn around the
## road, and the plots along it (filled with buildings in step 2).
##
## A run moves through districts that change at page edges, picked from a "what can follow what" table.
## Each district shapes the road (how likely each corner type is) and the street around it: kerbs and
## pavements, centre and lane lines, side roads with crossings, drains, manholes, cracks, patches, oil and
## other drivers' old tyre marks. Everything is pencil, laid by hand with a little wobble, drawn once per
## piece of road into one node (nothing here redraws while driving) and freed when it falls behind.

const DISTRICTS := {
	"downtown": {
		"next": {"docks": 1.0, "industrial": 1.0, "highway": 0.7},
		"pages": [1, 2], "kerb": true, "pavement": 30.0, "lines": "centre",
		"side_gap": [380.0, 700.0], "side_w": [70.0, 95.0], "zebra": 0.6,
		"manhole": 0.7, "drain": 260.0, "crack": 0.35, "patch": 0.3, "oil": 0.25, "marks": 0.4,
		"plots": [120.0, 240.0, 150.0, 250.0],
		"blocks": {"switchback": 1.4, "esses": 1.4, "hairpin": 1.0, "constant": 0.9, "pad": 0.6, "sweeper": 0.4},
	},
	"docks": {
		"next": {"industrial": 1.2, "highway": 1.0, "downtown": 0.6},
		"pages": [1, 2], "kerb": true, "pavement": 16.0, "lines": "none",
		"side_gap": [500.0, 900.0], "side_w": [90.0, 120.0], "zebra": 0.15,
		"manhole": 0.3, "drain": 420.0, "crack": 0.5, "patch": 0.4, "oil": 0.5, "marks": 0.5,
		"plots": [180.0, 320.0, 200.0, 320.0],
		"blocks": {"constant": 1.4, "pad": 1.5, "double_apex": 1.3, "switchback": 0.8, "hairpin": 0.6},
	},
	"industrial": {
		"next": {"docks": 1.0, "downtown": 0.8, "highway": 0.8},
		"pages": [1, 2], "kerb": true, "pavement": 0.0, "lines": "none",
		"side_gap": [420.0, 800.0], "side_w": [100.0, 130.0], "zebra": 0.0,
		"manhole": 0.4, "drain": 380.0, "crack": 0.7, "patch": 0.6, "oil": 0.7, "marks": 0.8,
		"plots": [160.0, 300.0, 180.0, 300.0],
		"blocks": {"pad": 1.5, "constant": 1.2, "switchback": 1.1, "squeeze": 1.2, "double_apex": 1.0},
	},
	"pass": {
		"next": {"highway": 1.0, "downtown": 0.4},
		"pages": [1, 2], "kerb": false, "pavement": 0.0, "lines": "centre",
		"side_gap": [], "side_w": [], "zebra": 0.0,
		"manhole": 0.0, "drain": 0.0, "crack": 0.4, "patch": 0.25, "oil": 0.0, "marks": 0.5,
		"plots": [],
		"blocks": {"hairpin": 2.4, "double_apex": 1.6, "switchback": 1.2, "constant": 1.0, "sweeper": 0.6, "pad": 0.3},
	},
	"highway": {
		"next": {"pass": 1.0, "downtown": 1.0, "docks": 0.6, "industrial": 0.6},
		"pages": [1, 1], "kerb": false, "pavement": 0.0, "lines": "lanes",
		"side_gap": [], "side_w": [], "zebra": 0.0,
		"manhole": 0.0, "drain": 0.0, "crack": 0.2, "patch": 0.3, "oil": 0.15, "marks": 0.3,
		"plots": [],
		"blocks": {"sweeper": 2.0, "constant": 1.6, "pad": 1.4, "double_apex": 1.0, "hairpin": 0.3, "esses": 0.4},
	},
}
const DrawNode = preload("res://scripts/draw_node.gd")
const Kit = preload("res://scripts/street_kit.gd")
const PENCIL := Color(0.22, 0.22, 0.26)
const KERB := 7.0  # the kerb stone's width outside the road edge
const DEBUG_PLOTS := false  # dev: draw the plots' outlines (they are filled in step 2)
static var bake := true  # draw each piece once into an image (a SubViewport rendered once) instead of a node of drawings
static var force := ""  # benchmark: stay in this district
static var spread := true  # lay pieces out a few ms a frame (off: all at once, as before; for the benchmark)

var g: Node  # drift.gd
var layer: Node2D
var rng := RandomNumberGenerator.new()
var chapters: Array = [[-INF, "downtown"]]  # [start len, district], in order (see setup)
var pages_left := 0
var pieces: Array = []  # {node, end_len}
var sides: Array = []  # side roads already laid: {pts (centre line), w, len}; the road keeps clear of them
var plots: Array = []  # {poly, side, a, b (len), district}: building plots, for step 2
var next_side := 300.0  # road length where the next side road may go
var labels: Array = []  # district names still to write: [len, name]
var keep_clear: Array = []  # world rects the street leaves empty (the start page's hints, gear and settings)
var taken: Array = []  # [Rect2, len]: paper the street uses (side roads, filled plots); notes keep off it
## What fills a downtown plot: [share, how many others must come between two of the same]. A kind away
## longer than its gap gets more likely (as the notes' mix does), so nothing comes in a pattern.
const DOWNTOWN_MIX := {"block": [5.0, 0], "shops": [2.2, 1], "carpark": [1.0, 3], "park": [0.9, 3], "petrol": [0.35, 8], "empty": [0.3, 2]}
var mix_n := 0
var mix_last := {}


func setup(game: Node, p_layer: Node2D) -> void:
	g = game
	layer = p_layer
	rng.randomize()
	pages_left = rng.randi_range(1, 2)
	if force != "":
		chapters = [[-INF, force]]
	labels.append([0.0, chapters[0][1]])


func district_at(l: float) -> String:
	var k: String = chapters[0][1]
	for ch in chapters:
		if float(ch[0]) <= l:
			k = ch[1]
		else:
			break
	return k


func now() -> String:
	return chapters[chapters.size() - 1][1]


## How much more (or less) likely a block kind is in the district being laid now.
func block_mul(kind: String) -> float:
	return float(DISTRICTS[now()]["blocks"].get(kind, 0.7))


## A new page starts at road length `at`: after a page or two the district changes.
func new_page(at: float) -> void:
	if force != "":
		return
	pages_left -= 1
	if pages_left > 0:
		return
	var nxt: Dictionary = DISTRICTS[now()]["next"]
	var total := 0.0
	for k in nxt:
		total += float(nxt[k])
	var r := rng.randf() * total
	var pick: String = nxt.keys()[0]
	for k in nxt:
		r -= float(nxt[k])
		if r <= 0.0:
			pick = k
			break
	chapters.append([at, pick])
	var pg: Array = DISTRICTS[pick]["pages"]
	pages_left = rng.randi_range(pg[0], pg[1])
	labels.append([at + 250.0, pick])


## Whether a road point `p` (half-width `half`) would run over a side road; the generator rejects such pieces.
func blocks(p: Vector2, half: float) -> bool:
	for s in sides:
		var pts: PackedVector2Array = s["pts"]
		var lim := half + float(s["w"]) * 0.5 + 8.0
		for q in pts:
			if p.distance_squared_to(q) < lim * lim:
				return true
	return false


## After each new piece of road (from = its first point): the street around it, laid out in small steps
## (side roads, kerbs, lines, details, one plot at a time, furniture) a few milliseconds a frame, so a new
## piece never stalls a frame; the road is laid well ahead, so it's ready long before the car gets there.
## The first pieces of a run are done at once (they're on screen from the start). Road points are kept as
## lengths in between steps: the road's arrays are trimmed behind the car between frames.
func on_block(from: int) -> void:
	var m: int = g.road.size()
	if m - from < 3:
		return
	var piece := {"jobs": [], "tasks": [], "end_len": g.lens[m - 1]}
	var start_len: float = g.lens[from]
	var end_len: float = g.lens[m - 1]
	# the piece may cross a district change; dress each part as its own district
	var a := from
	while a < m - 1:
		var d := district_at(g.lens[a])
		var b := a
		while b < m - 1 and district_at(g.lens[b + 1]) == d:
			b += 1
		if b > a:
			_dress_tasks(piece, g.lens[a], g.lens[b], d)
		a = b + 1 if b > a else a + 1
	var lbs: Array = labels.filter(func(lb): return float(lb[0]) >= start_len and float(lb[0]) <= end_len)
	labels = labels.filter(func(lb): return float(lb[0]) > end_len)
	for lb in lbs:
		piece["tasks"].append(func(): _label(piece["jobs"], float(lb[0]), String(lb[1])))
	piece["tasks"].append(func(): _finish(piece))
	queue.append(piece)
	if g.clock < 0.1 or not spread:  # the start of a run: everything now, before the first frame shows
		_work(INF)


var queue: Array = []  # pieces still being laid out, in order
var _more: Array = []  # steps a step adds (one per plot), run right after it
const BUDGET_US := 3000  # time per frame for laying out


func _process(_d: float) -> void:
	if not queue.is_empty():
		_work(BUDGET_US)


## Runs queued steps until `budget` microseconds are used (always at least one).
func _work(budget: float) -> void:
	var t0 := Time.get_ticks_usec()
	while not queue.is_empty():
		var piece: Dictionary = queue[0]
		var tasks: Array = piece["tasks"]
		if tasks.is_empty():
			queue.pop_front()
			continue
		var step: Callable = tasks.pop_front()
		_more = []
		step.call()
		if not _more.is_empty():
			piece["tasks"] = _more + tasks
		if Time.get_ticks_usec() - t0 >= budget:
			return


## The piece's drawing is complete: drawn once into a picture (or as a node if too big).
func _finish(piece: Dictionary) -> void:
	var jobs: Array = piece["jobs"]
	var end_len: float = piece["end_len"]
	if bake and _bake(jobs, end_len):
		return
	var n := DrawNode.new()
	n.draw_fn = func(c: Node2D): _paint(c, jobs)
	layer.add_child(n)
	pieces.append({"node": n, "end_len": end_len})


## The piece drawn once into a picture the size of everything in it: a SubViewport rendered a single time,
## shown by a sprite. Returns false (draw it as nodes instead) if it would be too big.
func _bake(jobs: Array, end_len: float) -> bool:
	var box := Rect2()
	var first := true
	for jb in jobs:
		for v in jb:
			var pts := PackedVector2Array()
			if v is PackedVector2Array:
				pts = v
			elif v is Vector2:
				pts = PackedVector2Array([v])
			for q in pts:
				if first:
					box = Rect2(q, Vector2.ZERO)
					first = false
				else:
					box = box.expand(q)
	if first:
		return false
	box = box.grow(40.0)  # discs, labels and line widths reach a little past their points
	if box.size.x > 2048.0 or box.size.y > 2048.0:
		return false
	var vp := SubViewport.new()
	vp.size = Vector2i(ceili(box.size.x), ceili(box.size.y))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	vp.canvas_transform = Transform2D(0.0, -box.position)  # (after add_child: set before, it breaks)
	var dn := DrawNode.new()
	dn.draw_fn = func(c: Node2D): _paint(c, jobs)
	vp.add_child(dn)
	var spr := Sprite2D.new()
	spr.centered = false
	spr.position = box.position
	spr.texture = vp.get_texture()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA  # the picture holds colour already mixed with its alpha
	spr.material = mat
	layer.add_child(spr)
	pieces.append({"node": spr, "vp": vp, "end_len": end_len})
	return true


func prune(behind: float) -> void:
	while not pieces.is_empty() and float(pieces[0]["end_len"]) < behind - 600.0:
		var pc: Dictionary = pieces.pop_front()
		(pc["node"] as Node).queue_free()
		if pc.has("vp"):
			(pc["vp"] as Node).queue_free()
	sides = sides.filter(func(s): return float(s["len"]) >= behind - 600.0)
	taken = taken.filter(func(t): return float(t[1]) >= behind - 600.0)
	plots = plots.filter(func(p): return float(p["b"]) >= behind - 600.0)
	while chapters.size() > 2 and float(chapters[1][0]) < behind - 3000.0:
		chapters.remove_at(0)


# ---------------------------------------------------------------- laying out

func _nrm(i: int) -> Vector2:
	return Vector2.from_angle(g._dir_at(i) + PI * 0.5)


## Everything for road lengths la..lb in district d, as steps (each finds its road points when it runs).
func _dress_tasks(piece: Dictionary, la: float, lb: float, d: String) -> void:
	var cfg: Dictionary = DISTRICTS[d]
	var jobs: Array = piece["jobs"]
	var tasks: Array = piece["tasks"]
	var gaps := {-1.0: [], 1.0: []}  # road lengths where a side road meets the kerb
	# side roads first, so the kerbs and plots leave room for them
	if not cfg["side_gap"].is_empty():
		tasks.append(func(): _side_roads(jobs, _at(la), _at(lb), cfg, gaps))
	# kerbs and pavements, or a gravel verge, or painted edge lines
	tasks.append(func():
		var a := _at(la)
		var b := _at(lb)
		for side: float in [-1.0, 1.0]:
			if cfg["kerb"]:
				_edge_line(jobs, a, b, side, KERB, gaps[side], 1.7, 0.75)
				if float(cfg["pavement"]) > 0.0:
					_edge_line(jobs, a, b, side, KERB + float(cfg["pavement"]), gaps[side], 1.2, 0.45)
			elif d == "pass":
				_verge(jobs, a, b, side)
			elif d == "highway":
				_edge_line(jobs, a, b, side, -12.0, [], 1.6, 0.55))  # the solid line inside the edge
	# lines down the road, and small things on and beside it
	tasks.append(func():
		var a := _at(la)
		var b := _at(lb)
		match String(cfg["lines"]):
			"centre":
				_dashes(jobs, a, b, 0.0)
			"lanes":
				_dashes(jobs, a, b, -0.17)
				_dashes(jobs, a, b, 0.17)
		_details(jobs, a, b, cfg))
	if not cfg["plots"].is_empty():
		for side: float in [-1.0, 1.0]:
			tasks.append(func(): _plots(jobs, _at(la), _at(lb), side, cfg, gaps[side], d))
	if d == "downtown":
		for side: float in [-1.0, 1.0]:
			tasks.append(func(): _furniture(jobs, _at(la), _at(lb), side, cfg, gaps[side]))


func _side_roads(jobs: Array, a: int, b: int, cfg: Dictionary, gaps: Dictionary) -> void:
	var lens: PackedFloat32Array = g.lens
	var i := a
	while i <= b:
		if lens[i] >= next_side and i > a + 4 and i < b - 4:
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var made := _side_road(jobs, i, side, cfg, gaps)
			if not made:
				made = _side_road(jobs, i, -side, cfg, gaps)
			if made:
				next_side = lens[i] + rng.randf_range(cfg["side_gap"][0], cfg["side_gap"][1])
			else:
				next_side = lens[i] + 80.0
		i += 4


func _in_gap(l: float, gaps: Array, pad := 0.0) -> bool:
	for gp in gaps:
		if l >= float(gp[0]) - pad and l <= float(gp[1]) + pad:
			return true
	return false


## A line parallel to the road edge, `off` px outside it (negative: inside), broken where side roads meet
## it, in strokes of a hand: a little wobble, small gaps where the pencil lifted.
func _edge_line(jobs: Array, a: int, b: int, side: float, off: float, gaps: Array, w: float, alpha: float) -> void:
	var road: PackedVector2Array = g.road
	var seed := rng.randf() * 10.0
	var cur := PackedVector2Array()
	var i := a
	var stroke_end := a + rng.randi_range(30, 80)
	while i <= b:
		var in_gap := _in_gap(g.lens[i], gaps)
		if in_gap or i >= stroke_end:
			if cur.size() > 1:
				jobs.append(["line", cur, w, alpha])
			cur = PackedVector2Array()
			if not in_gap:
				stroke_end = i + rng.randi_range(30, 80)
				if rng.randf() < 0.2:
					i += 1  # a small gap where the pencil lifted
		if not in_gap and i <= b:
			var l: float = g.lens[i]
			var wob := sin(l * 0.017 + seed) * 1.2 + sin(l * 0.06 + seed * 2.0) * 0.5
			cur.append(road[i] + _nrm(i) * side * (g.widths[i] * 0.5 + off + wob))
		i += 1
	if cur.size() > 1:
		jobs.append(["line", cur, w, alpha])


## Dashes down the road at `lat` (fraction of the width from the centre line).
func _dashes(jobs: Array, a: int, b: int, lat: float) -> void:
	var road: PackedVector2Array = g.road
	var segs := PackedVector2Array()
	for i in range(a, b - 3):
		var l: float = g.lens[i]
		if fmod(l, 70.0) < g.STEP:  # a dash every 70 px, about 30 long
			var j := mini(b, i + 4)
			var o: float = lat * g.widths[i]
			segs.append(road[i] + _nrm(i) * o)
			segs.append(road[j] + _nrm(j) * o)
	if segs.size() > 1:
		jobs.append(["multi", segs, 2.4, 0.45])


## Gravel along the edge of a mountain road: dots and short ticks just outside it.
func _verge(jobs: Array, a: int, b: int, side: float) -> void:
	var road: PackedVector2Array = g.road
	var dots := PackedVector2Array()
	for i in range(a, b, 2):
		for k in 2:
			if rng.randf() < 0.6:
				dots.append(road[i] + _nrm(i) * side * (g.widths[i] * 0.5 + rng.randf_range(4.0, 22.0)) + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)))
	jobs.append(["dots", dots, 1.3, 0.5])


## A side road branching off at road point i on `side`: two kerbs curving out of the main kerb and running
## away from the road, fading where the pencil stopped; a give-way line across its mouth, and sometimes a
## zebra crossing on the main road just before it. Only where it stays clear of the road and the notes.
func _side_road(jobs: Array, i: int, side: float, cfg: Dictionary, gaps: Dictionary) -> bool:
	var road: PackedVector2Array = g.road
	var w := rng.randf_range(cfg["side_w"][0], cfg["side_w"][1])
	var length := rng.randf_range(110.0, 190.0)
	var rad := 22.0
	var t := Vector2.from_angle(g._dir_at(i))
	var nv := _nrm(i) * side
	var mouth: Vector2 = road[i] + nv * (g.widths[i] * 0.5 + KERB)
	# keep clear of the road (anywhere else along it), the gear and settings, other side roads and notes
	var centre := PackedVector2Array()
	for k in 8:
		centre.append(mouth + nv * (20.0 + (length - 20.0) * k / 7.0))
	for q in centre:
		if not _clear(q, (q - road[i]).length(), w * 0.5 + 40.0):
			return false
		for rc in g.no_road + keep_clear:
			if (rc as Rect2).grow(w * 0.5).has_point(q):
				return false
		if blocks(q, w * 0.5):
			return false
	var box := Rect2(mouth, Vector2.ZERO)
	for q in centre:
		box = box.expand(q)
	box = box.grow(w * 0.5 + 10.0)
	for rr in g.scrib.rects + taken:
		if (rr[0] as Rect2).intersects(box):
			return false
	taken.append([box, g.lens[i]])  # notes keep off it (the camera doesn't zoom out for it)
	sides.append({"pts": centre, "w": w, "len": g.lens[i]})
	# the main kerb opens for it
	var half := int((w * 0.5 + rad) / g.STEP) + 1
	gaps[side].append([g.lens[maxi(0, i - half)], g.lens[mini(g.lens.size() - 1, i + half)]])
	# its two kerbs: a rounded corner out of the main kerb, then straight away
	for e: float in [-1.0, 1.0]:
		var p := PackedVector2Array()
		var corner := mouth + t * e * (w * 0.5 + rad)
		for k in 7:  # quarter turn from along the road to away from it
			var ang := k / 6.0 * PI * 0.5
			p.append(corner - t * e * rad * sin(ang) + nv * rad * (1.0 - cos(ang)))
		var run := length * rng.randf_range(0.8, 1.0)
		var steps := int(run / 14.0)
		var base := mouth + t * e * w * 0.5 + nv * rad
		for k in range(1, steps + 1):
			var wob := sin(k * 0.7 + e * 3.0) * 1.0
			p.append(base + nv * run * k / steps + t * e * wob)
		jobs.append(["fade", p, 1.6, 0.7])
		if float(cfg["pavement"]) > 0.0:  # its pavement edge
			var q := PackedVector2Array()
			var pv := float(cfg["pavement"])
			var c2 := mouth + t * e * (w * 0.5 + pv + rad + pv) + nv * pv
			for k in 7:
				var ang := k / 6.0 * PI * 0.5
				q.append(c2 - t * e * (rad + pv) * sin(ang) + nv * (rad + pv) * (1.0 - cos(ang)))
			var b2 := mouth + t * e * (w * 0.5 + pv) + nv * (rad + pv)
			for k in range(1, steps + 1):
				q.append(b2 + nv * (run - pv) * k / steps)
			jobs.append(["fade", q, 1.1, 0.42])
	# give way: a double dashed line across its mouth
	var gw := PackedVector2Array()
	for row in 2:
		var o := nv * (10.0 + row * 7.0)
		var x := -w * 0.5 + 4.0
		while x < w * 0.5 - 4.0:
			gw.append(mouth + o + t * x)
			gw.append(mouth + o + t * minf(x + 9.0, w * 0.5 - 4.0))
			x += 15.0
	jobs.append(["multi", gw, 2.0, 0.55])
	# a zebra crossing on the main road just before the junction
	if rng.randf() < float(cfg["zebra"]):
		var zi := clampi(i - half - 6, 0, road.size() - 1)
		var zt := Vector2.from_angle(g._dir_at(zi))
		var zn := _nrm(zi)
		var hw: float = g.widths[zi] * 0.5 - 6.0
		var bars := PackedVector2Array()
		var x := -hw
		while x < hw - 8.0:
			var c := road[zi] + zn * (x + 6.0)
			bars.append_array(PackedVector2Array([c - zt * 14.0 - zn * 5.0, c + zt * 14.0 - zn * 5.0, c + zt * 14.0 + zn * 5.0, c - zt * 14.0 + zn * 5.0]))
			x += 19.0
		jobs.append(["zebra", bars, 1.4, 0.55])
	return true


## Drains along the kerb, manholes, cracks, patches, oil stains and other drivers' old tyre marks.
func _details(jobs: Array, a: int, b: int, cfg: Dictionary) -> void:
	var road: PackedVector2Array = g.road
	var lens: PackedFloat32Array = g.lens
	var span: float = lens[b] - lens[a]
	if float(cfg["drain"]) > 0.0:  # a grate in the gutter now and then, either side
		var l := lens[a] + rng.randf_range(0.0, float(cfg["drain"]))
		while l < lens[b]:
			var i := _at(l)
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			jobs.append(["drain", road[i] + _nrm(i) * s * (g.widths[i] * 0.5 - 7.0), g._dir_at(i)])
			l += float(cfg["drain"]) * rng.randf_range(0.7, 1.4)
	var per := span / 600.0  # how many of each small thing this stretch gets, on average
	for k in _count(per * float(cfg["manhole"])):
		var i := rng.randi_range(a, b)
		jobs.append(["manhole", road[i] + _nrm(i) * rng.randf_range(-0.25, 0.25) * g.widths[i], rng.randf() * TAU])
	for k in _count(per * float(cfg["crack"])):
		var i := rng.randi_range(a, b)
		var p: Vector2 = road[i] + _nrm(i) * rng.randf_range(-0.4, 0.4) * g.widths[i]
		var c := PackedVector2Array([p])
		var ang := rng.randf() * TAU
		for s in rng.randi_range(4, 8):
			ang += rng.randf_range(-0.9, 0.9)
			p += Vector2.from_angle(ang) * rng.randf_range(6.0, 13.0)
			c.append(p)
		jobs.append(["line", c, 1.0, 0.4])
	for k in _count(per * float(cfg["patch"])):
		var i := rng.randi_range(a, b)
		var p: Vector2 = road[i] + _nrm(i) * rng.randf_range(-0.3, 0.3) * g.widths[i]
		var sz := Vector2(rng.randf_range(30.0, 70.0), rng.randf_range(20.0, 45.0))
		jobs.append(["patch", p, g._dir_at(i) + rng.randf_range(-0.2, 0.2), sz, rng.randi()])
	for k in _count(per * float(cfg["oil"])):
		var i := rng.randi_range(a, b)
		jobs.append(["oil", road[i] + _nrm(i) * rng.randf_range(-0.35, 0.35) * g.widths[i], rng.randi()])
	for k in _count(per * float(cfg["marks"])):  # someone else's drift: two faint arcs following the road
		var i := rng.randi_range(a, maxi(a, b - 30))
		var j := mini(b, i + rng.randi_range(15, 35))
		var lat := rng.randf_range(-0.25, 0.25)
		for tyre: float in [-9.0, 9.0]:
			var p := PackedVector2Array()
			for q in range(i, j + 1, 2):
				var swing := sin(float(q - i) / float(maxi(1, j - i)) * PI) * 14.0
				p.append(road[q] + _nrm(q) * (lat * g.widths[q] + tyre + swing))
			jobs.append(["mark", p, 4.0, 0.12])


## Plots along one side: frontage cut into random widths behind the pavement, skipping side roads, each a
## quad running back from the street. Kept for step 2 (buildings); only drawn with DEBUG_PLOTS.
func _plots(jobs: Array, a: int, b: int, side: float, cfg: Dictionary, gaps: Array, d: String) -> void:
	var road: PackedVector2Array = g.road
	var lens: PackedFloat32Array = g.lens
	var pr: Array = cfg["plots"]
	var back := KERB + float(cfg["pavement"]) + 6.0
	var l := lens[a]
	while l < lens[b]:
		var front := rng.randf_range(pr[0], pr[1])
		var i0 := _at(l)
		var i1 := _at(minf(l + front, lens[b]))
		l += front + rng.randf_range(4.0, 14.0)
		if i1 - i0 < 6:
			continue
		var clash := false
		for gp in gaps:
			if lens[i1] >= float(gp[0]) and lens[i0] <= float(gp[1]):
				clash = true
		if clash:
			continue
		# A true rectangle, square to the street front (built along the chord between its two ends). On the
		# outside of a bend the pavement bulges past that chord, so the front moves out until it is clear.
		var n0 := _nrm(i0) * side
		var n1 := _nrm(i1) * side
		var p0: Vector2 = road[i0] + n0 * (g.widths[i0] * 0.5 + back)
		var p1: Vector2 = road[i1] + n1 * (g.widths[i1] * 0.5 + back)
		var u := (p1 - p0).normalized()
		var nv := u.orthogonal()
		if nv.dot(n0 + n1) < 0.0:
			nv = -nv
		var push := 0.0
		for k in range(i0, i1 + 1):
			var q: Vector2 = road[k] + _nrm(k) * side * (g.widths[k] * 0.5 + back)
			push = maxf(push, (q - p0).dot(nv))
		p0 += nv * push
		p1 += nv * push
		# as deep as it can be without running into a plot already laid (on the inside of a bend they fan
		# in towards each other), a side road, the start page's writing or the road elsewhere; else left empty
		var depth := rng.randf_range(pr[2], pr[3])
		var poly := PackedVector2Array()
		var ok := false
		for tries in 3:
			poly = PackedVector2Array([p0, p1, p1 + nv * depth, p0 + nv * depth])
			if _lot_free(poly, i0, i1):
				ok = true
				break
			depth *= 0.72
			if depth < 70.0:
				break
		if not ok:
			continue
		var box := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			box = box.expand(q)
		var on_seam := false
		for sm in g.seams:  # never built across a page edge
			if absf(box.get_center().y - float(sm["y"])) < box.size.y * 0.5 + 30.0:
				on_seam = true
		if on_seam:
			continue
		plots.append({"poly": poly, "side": side, "a": lens[i0], "b": lens[i1], "district": d})
		if d == "downtown":
			var l0: float = lens[i0]
			_more.append(func(): _fill(jobs, poly, box, l0))
		if DEBUG_PLOTS:
			var outline := poly.duplicate()
			outline.append(poly[0])
			jobs.append(["line", outline, 1.0, 0.25])


## Whether a plot's rectangle is free: clear of the road elsewhere, of plots already laid (they may share
## an edge, as terraced buildings do, but not cross), of side roads and of the start page's keep-clear areas.
func _lot_free(poly: PackedVector2Array, i0: int, i1: int) -> bool:
	var road: PackedVector2Array = g.road
	for q: Vector2 in [poly[2], poly[3], (poly[0] + poly[1] + poly[2] + poly[3]) * 0.25, (poly[2] + poly[3]) * 0.5]:
		if not _clear(q, minf(q.distance_to(road[i0]), q.distance_to(road[i1])), 20.0):
			return false
	var shrunk := Geometry2D.offset_polygon(poly, -3.0)  # touching neighbours is fine
	if shrunk.is_empty():
		return false
	for pl in plots:
		if not Geometry2D.intersect_polygons(shrunk[0], pl["poly"]).is_empty():
			return false
	for sr in sides:
		var grown := Geometry2D.offset_polygon(poly, float(sr["w"]) * 0.5)
		if grown.is_empty():
			continue
		for q in (sr["pts"] as PackedVector2Array):
			if Geometry2D.is_point_in_polygon(q, grown[0]):
				return false
	var box := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		box = box.expand(q)
	for z in keep_clear:
		if (z as Rect2).intersects(box):
			return false
	for rr in g.scrib.rects:  # nor under a note written there first (the street is laid out a few frames later)
		if (rr[0] as Rect2).intersects(box):
			return false
	return true


## What goes on a downtown plot, from the mix (a kind that needs more room than the plot has is skipped).
func _fill(jobs: Array, poly: PackedVector2Array, box: Rect2, l: float) -> void:
	var f := Kit.frame(poly)
	var w: float = f["w"]
	var dep: float = f["d"]
	var weights := {}
	var total := 0.0
	for k in DOWNTOWN_MIX:
		var since := mix_n - int(mix_last.get(k, -100))
		var gap: int = DOWNTOWN_MIX[k][1]
		var fits := true
		match k:
			"petrol": fits = w >= 150.0 and dep >= 170.0
			"park": fits = w >= 100.0
			"carpark": fits = w >= 120.0 and dep >= 100.0
		var wt := 0.0
		if since > gap and fits:
			wt = float(DOWNTOWN_MIX[k][0]) * minf(3.0, 1.0 + maxf(0.0, float(since - gap * 2)) / float(maxi(1, gap * 2)))
		weights[k] = wt
		total += wt
	var pick := "block"
	var r := rng.randf() * total
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			pick = k
			break
	mix_n += 1
	mix_last[pick] = mix_n
	match pick:
		"block":
			Kit.building(jobs, f, rng, false)
		"shops":
			Kit.building(jobs, f, rng, true)
		"carpark":
			Kit.car_park(jobs, f, rng)
		"park":
			Kit.park(jobs, f, rng)
		"petrol":
			Kit.petrol(jobs, f, rng)
		_:
			return  # an empty lot: just paper
	taken.append([box, l])


## Along a downtown pavement: lamp posts at intervals reaching over the road, trees between some of them,
## and now and then a bin, a bench or a sign; never in a side road's mouth.
func _furniture(jobs: Array, a: int, b: int, side: float, cfg: Dictionary, gaps: Array) -> void:
	var road: PackedVector2Array = g.road
	var lens: PackedFloat32Array = g.lens
	var mid := KERB + float(cfg["pavement"]) * 0.5
	var l := lens[a] + rng.randf_range(20.0, 120.0)
	while l < lens[b] - 10.0:
		var i := _at(l)
		var blocked := _in_gap(lens[i], gaps, 24.0) or _kept(road[i])
		if not blocked:
			var nv := _nrm(i) * side
			var p: Vector2 = road[i] + nv * (g.widths[i] * 0.5 + mid)
			Kit.lamp(jobs, p, -nv, rng)
			var l2 := l + rng.randf_range(50.0, 90.0)
			if l2 < lens[b] - 10.0:
				var i2 := _at(l2)
				var nv2 := _nrm(i2) * side
				var p2: Vector2 = road[i2] + nv2 * (g.widths[i2] * 0.5 + mid)
				var roll := rng.randf()
				if roll < 0.45:
					Kit.tree(jobs, p2 + nv2 * 4.0, rng.randf_range(12.0, 17.0), rng)
				elif roll < 0.6:
					Kit.bin(jobs, p2, rng)
				elif roll < 0.72:
					Kit.bench(jobs, p2 + nv2 * 4.0, g._dir_at(i2) + PI * 0.5, rng)
				elif roll < 0.8:
					Kit.sign(jobs, p2, Vector2.from_angle(g._dir_at(i2)), rng)
		l += rng.randf_range(150.0, 230.0)


## A district's name written on the map where it starts, small and spaced like a map label.
func _label(jobs: Array, l: float, name: String) -> void:
	var i := _at(l)
	var text := " ".join(name.to_upper().split(""))
	var font: Font = g.ui_font()
	var size := Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, 30)
	for side: float in [1.0, -1.0]:
		var spot: Vector2 = g.scrib._free_spot(g.road[i], side, size, i)
		if spot != Vector2.INF:
			jobs.append(["label", spot, text])
			return


## Whether point q (own: its distance from the bit of road it belongs to) is clear of every other part of
## the road: no road point nearer than its own (a bend wrapping round it, the road coming back), and none
## within its half-width plus `room`.
func _clear(q: Vector2, own: float, room: float) -> bool:
	var road: PackedVector2Array = g.road
	for j in range(0, road.size(), 2):
		var lim := minf(own - 6.0, float(g.widths[j]) * 0.5 + room)
		if q.distance_squared_to(road[j]) < lim * lim:
			return false
	return true


## Whether a road point is beside one of the keep-clear areas (furniture on its pavement would sit in it).
func _kept(p: Vector2) -> bool:
	for z in keep_clear:
		if (z as Rect2).grow(90.0).has_point(p):
			return true
	return false


func _at(l: float) -> int:
	return clampi(int((l - g.lens[0]) / g.STEP), 0, g.lens.size() - 1)


func _count(mean: float) -> int:
	var n := int(mean)
	if rng.randf() < mean - n:
		n += 1
	return n


# ---------------------------------------------------------------- drawing (once per piece)

func _paint(c: Node2D, jobs: Array) -> void:
	for jb in jobs:
		match String(jb[0]):
			"line":
				c.draw_polyline(jb[1], Color(PENCIL, float(jb[3])), float(jb[2]), true)
			"multi":
				c.draw_multiline(jb[1], Color(PENCIL, float(jb[3])), float(jb[2]))
			"fade":  # a line whose far end fades out, where the pencil stopped
				var p: PackedVector2Array = jb[1]
				var cols := PackedColorArray()
				for k in p.size():
					cols.append(Color(PENCIL, float(jb[3]) * (1.0 - smoothstep(0.55, 1.0, float(k) / (p.size() - 1)))))
				c.draw_polyline_colors(p, cols, float(jb[2]), true)
			"dots":
				for q in (jb[1] as PackedVector2Array):
					c.draw_rect(Rect2(q, Vector2(jb[2], jb[2])), Color(PENCIL, float(jb[3])))
			"zebra":
				var bars: PackedVector2Array = jb[1]
				for k in range(0, bars.size(), 4):
					var q := bars.slice(k, k + 4)
					q.append(q[0])
					c.draw_polyline(q, Color(PENCIL, float(jb[3])), float(jb[2]), true)
			"drain":
				var p: Vector2 = jb[1]
				c.draw_set_transform(p, float(jb[2]), Vector2.ONE)
				c.draw_rect(Rect2(-9, -5, 18, 10), Color(PENCIL, 0.6), false, 1.3)
				for k in 4:
					c.draw_line(Vector2(-6 + k * 4, -3), Vector2(-6 + k * 4, 3), Color(PENCIL, 0.45), 1.1)
				c.draw_set_transform(Vector2.ZERO)
			"manhole":
				var p: Vector2 = jb[1]
				c.draw_arc(p, 13.0, 0.0, TAU, 20, Color(PENCIL, 0.55), 1.5, true)
				c.draw_arc(p, 10.5, 0.0, TAU, 18, Color(PENCIL, 0.3), 1.0, true)
				c.draw_set_transform(p, float(jb[2]), Vector2.ONE)
				for k in range(-2, 3):  # the cast pattern
					c.draw_line(Vector2(-8, k * 3.5), Vector2(8, k * 3.5), Color(PENCIL, 0.25), 1.0)
				c.draw_set_transform(Vector2.ZERO)
			"patch":  # a rough rectangle of newer tarmac, hatched
				var r := RandomNumberGenerator.new()
				r.seed = int(jb[4])
				var sz: Vector2 = jb[3]
				c.draw_set_transform(jb[1], float(jb[2]), Vector2.ONE)
				var q := PackedVector2Array()
				for v in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					q.append(v * sz * 0.5 + Vector2(r.randf_range(-3, 3), r.randf_range(-3, 3)))
				q.append(q[0])
				c.draw_polyline(q, Color(PENCIL, 0.35), 1.2, true)
				var x := -sz.x * 0.5 + 5.0
				while x < sz.x * 0.5 - 5.0:
					c.draw_line(Vector2(x, -sz.y * 0.5 + 3), Vector2(x + sz.y * 0.4, sz.y * 0.5 - 3), Color(PENCIL, 0.12), 1.0)
					x += 6.0
				c.draw_set_transform(Vector2.ZERO)
			"oil":  # a soft blot of a few overlapping smudges
				var r := RandomNumberGenerator.new()
				r.seed = int(jb[2])
				for k in 4:
					c.draw_circle(Vector2(jb[1]) + Vector2(r.randf_range(-9, 9), r.randf_range(-6, 6)), r.randf_range(6.0, 13.0), Color(0.2, 0.2, 0.24, 0.06), true, -1.0, false)
			"mark":
				c.draw_polyline(jb[1], Color(PENCIL, float(jb[3])), float(jb[2]), false)
			"multi_c":
				c.draw_multiline(jb[1], jb[3], float(jb[2]))
			"poly_c":
				c.draw_polyline(jb[1], jb[3], float(jb[2]), true)
			"fill":
				c.draw_colored_polygon(jb[1], jb[2])
			"disc":
				c.draw_circle(jb[1], float(jb[2]), jb[3], true, -1.0, false)
			"ring":
				c.draw_arc(jb[1], float(jb[2]), 0.0, TAU, 16, jb[4], float(jb[3]), true)
			"label":
				c.draw_string(g.ui_font(), Vector2(jb[1]) + Vector2(0, 22), String(jb[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(PENCIL, 0.4))
