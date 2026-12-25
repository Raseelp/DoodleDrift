extends Node2D
const FpsMeter = preload("res://scripts/ui/fps_meter.gd")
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
		"pages": [1, 2], "kerb": true, "pavement": 30.0, "lines": "centre",
		"side_gap": [380.0, 700.0], "side_w": [70.0, 95.0], "zebra": 0.6,
		"manhole": 0.7, "drain": 260.0, "crack": 0.35, "patch": 0.3, "oil": 0.25, "marks": 0.4,
		"plots": [120.0, 240.0, 150.0, 250.0],
		"blocks": {"switchback": 1.4, "esses": 1.4, "hairpin": 1.0, "constant": 0.9, "pad": 0.6, "sweeper": 0.4, "loop": 0.0, "bigbridge": 0.0, "dam": 0.0},
	},
	"docks": {
		"pages": [1, 2], "kerb": true, "pavement": 16.0, "lines": "none",
		"side_gap": [500.0, 900.0], "side_w": [90.0, 120.0], "zebra": 0.15,
		"manhole": 0.3, "drain": 420.0, "crack": 0.5, "patch": 0.4, "oil": 0.5, "marks": 0.5,
		"plots": [180.0, 320.0, 200.0, 320.0],
		"blocks": {"constant": 1.4, "pad": 1.5, "double_apex": 1.3, "switchback": 0.8, "hairpin": 0.6, "loop": 0.0, "bigbridge": 0.0, "dam": 0.0},
	},
	"industrial": {
		"pages": [1, 2], "kerb": true, "pavement": 0.0, "lines": "none",
		"side_gap": [420.0, 800.0], "side_w": [100.0, 130.0], "zebra": 0.0,
		"manhole": 0.4, "drain": 380.0, "crack": 0.7, "patch": 0.6, "oil": 0.7, "marks": 0.8,
		"plots": [160.0, 300.0, 180.0, 300.0],
		"blocks": {"pad": 1.5, "constant": 1.2, "switchback": 1.1, "squeeze": 1.2, "double_apex": 1.0, "loop": 0.0, "bigbridge": 0.0, "dam": 0.0},
	},
	"pass": {
		"pages": [1, 2], "kerb": false, "pavement": 0.0, "lines": "centre",
		"side_gap": [], "side_w": [], "zebra": 0.0,
		"manhole": 0.0, "drain": 0.0, "crack": 0.4, "patch": 0.25, "oil": 0.0, "marks": 0.5,
		"plots": [120.0, 240.0, 130.0, 260.0], "setback": 18.0,
		"blocks": {"hairpin": 2.4, "double_apex": 1.6, "switchback": 1.2, "constant": 1.0, "sweeper": 0.6, "pad": 0.3, "loop": 1.0, "bigbridge": 0.0, "dam": 1.0},
	},
	"highway": {
		"pages": [1, 1], "kerb": false, "pavement": 0.0, "lines": "lanes",
		"side_gap": [], "side_w": [], "zebra": 0.0,
		"manhole": 0.0, "drain": 0.0, "crack": 0.2, "patch": 0.3, "oil": 0.15, "marks": 0.3,
		"plots": [200.0, 340.0, 200.0, 320.0], "setback": 34.0,
		"blocks": {"sweeper": 2.0, "constant": 1.6, "pad": 1.4, "double_apex": 1.0, "hairpin": 0.3, "esses": 0.4, "loop": 1.0, "bigbridge": 1.0, "dam": 0.0},
	},
	"suburb": {
		"pages": [1, 2], "kerb": true, "pavement": 22.0, "lines": "none",
		"side_gap": [360.0, 620.0], "side_w": [62.0, 80.0], "zebra": 0.3,
		"manhole": 0.4, "drain": 340.0, "crack": 0.25, "patch": 0.3, "oil": 0.1, "marks": 0.25,
		"plots": [130.0, 210.0, 150.0, 230.0], "setback": 14.0,
		"blocks": {"switchback": 1.6, "hairpin": 1.4, "double_apex": 1.3, "constant": 1.0, "esses": 1.0, "pad": 0.5, "sweeper": 0.2, "loop": 0.0, "bigbridge": 0.0, "dam": 0.0},
	},
}
const DrawNode = preload("res://scripts/draw_node.gd")
const Kit = preload("res://scripts/street_kit.gd")
const Kit2 = preload("res://scripts/street_kit2.gd")
const Kit3 = preload("res://scripts/street_kit3.gd")
const Roadside = preload("res://scripts/roadside.gd")
const Ink = preload("res://scripts/ink.gd")
const Brush = preload("res://scripts/brush.gd")
const Kit4 = preload("res://scripts/street_kit4.gd")
const More = preload("res://scripts/open_more.gd")
const Kit5 = preload("res://scripts/street_kit5.gd")
const PENCIL := Color(0.22, 0.22, 0.26)
var mouths: Array = []  # where side streets meet the road: [side, from, to] (hydrants.gd keeps off them)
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
var one_a_frame := false  # its pictures painted one a frame even at the start (live_home.gd)
var planned := false  # the districts come from outside (rush_road.gd), not with the pages
var pieces: Array = []  # {node, end_len}
var sides: Array = []  # side roads already laid: {pts (centre line), w, len}; the road keeps clear of them
var plots: Array = []  # {poly, side, a, b (len), district}: building plots, for step 2
var next_side := 300.0  # road length where the next side road may go
var labels: Array = []  # district names still to write: [len, name]
var keep_clear: Array = []  # world rects the street leaves empty (the start page's hints, gear and settings)
var taken: Array = []  # [Rect2, len]: paper the street uses (side roads, filled plots); notes keep off it
## What fills a plot, per district: [share, how many others must come between two of the same]. A kind away
## longer than its gap gets more likely (as the notes' mix does), so nothing comes in a pattern.
const MIXES := {
	"downtown": {"block": [4.0, 0], "homes": [3.5, 0], "shops": [2.2, 1], "tower": [0.9, 2], "carpark": [1.0, 3], "garage": [0.6, 4], "park": [0.9, 3], "petrol": [0.35, 8], "empty": [0.3, 2]},
	"docks": {"containers": [3.0, 0], "warehouse": [2.5, 1], "yard": [1.0, 2], "tower": [0.4, 3], "empty": [0.4, 3]},
	"industrial": {"shed": [2.5, 0], "factory": [1.6, 2], "yard": [2.2, 1], "tanks": [1.0, 3], "warehouse": [1.0, 2], "carpark": [0.6, 3], "empty": [0.4, 3]},
	"pass": {"forest": [1.0, 0], "rocks": [0.8, 1], "empty": [3.0, 1]},  # (the open ground is the mountains': mountains.gd)
	"highway": {"fields": [3.0, 0], "farm": [1.0, 2], "forest": [0.8, 2], "petrol": [0.4, 6], "empty": [0.6, 2]},
	"suburb": {"homes": [5.0, 0], "park": [0.6, 4], "church": [0.5, 5], "allotments": [0.8, 3], "shops": [0.4, 4], "petrol": [0.2, 9], "carpark": [0.2, 6], "empty": [0.5, 2]},
}
## What the fuller open road adds to these two tables, and the switch of each (open_more.gd).
const MORE_MIXES := {
	"downtown": {"market": [0.6, 6], "burger": [0.35, 8], "hotel": [0.5, 5], "homes": [0.4, 7], "block": [5.0, 0], "tower": [2.0, 1]},  # (the last three: instead of MIXES')
	"docks": {"fishing": [0.9, 4]},
	"industrial": {"pipeway": [0.8, 3]},
	"highway": {"sheep": [0.9, 3], "tractor": [0.5, 5]},
}
const MORE_LANDMARKS := {
	"downtown": {"fair": [0.8, 4], "buses": [0.8, 4], "playground": [0.8, 4]},
	"suburb": {"playground": [0.8, 4]},
	"highway": {"turbines": [1.0, 4]},
	"industrial": {"goods": [1.0, 4]},
}
const SWITCH := {"homes": "CITY", "block": "CITY", "tower": "CITY", "market": "MARKET", "burger": "BURGER", "hotel": "HOTEL", "fishing": "FISHING", "pipeway": "PIPES", "sheep": "SHEEP", "tractor": "TRACTOR",
	"fair": "FAIR", "buses": "BUSES", "playground": "PLAYGROUND", "turbines": "TURBINES", "goods": "GOODS", "school": "SUBURB"}
var mixes_now := {}
## Which places look alike (green, or houses with gardens): none of them comes right after another.
const ALIKE := {"downtown": ["suburb"], "suburb": ["downtown", "highway", "pass"], "highway": ["suburb", "pass"], "pass": ["suburb", "highway"]}
var mix_n := 0
var mix_last := {}
## The big things seen further off, per district: [share, gap] (gap counted in landmarks). One every
## LANDMARK_GAP of road at most, behind the plots, wherever there's room.
const LANDMARKS := {
	"downtown": {"skyscraper": [4.0, 0], "football": [0.8, 3], "american": [0.6, 4], "cricket": [0.6, 4], "railway": [1.0, 2]},
	"docks": {"crane": [2.5, 0], "skyscraper": [1.2, 1], "railway": [1.0, 2]},
	"industrial": {"railway": [2.0, 1], "skyscraper": [0.6, 3]},
	"pass": {},
	"highway": {"airport": [0.7, 4], "football": [0.6, 3], "cricket": [0.6, 3], "american": [0.5, 3], "railway": [1.5, 1]},
	"suburb": {"school": [1.4, 4], "football": [0.4, 4], "railway": [0.6, 2]},
}
const LANDMARK_GAP := [1600.0, 3200.0]
var next_landmark := 1200.0
var lm_n := 0
var lm_last := {}
var owed := ""  # a landmark that found no room yet, and how often it was tried
var owed_n := 0
var solid: Array = []  # {poly, grown, box, len}: buildings and landmarks the road must not be laid over
var red_spans: Array = []  # [len a, len b]: bridges (red edges: over them the car falls off and the run ends)
var red_sides: Array = []  # [len a, len b, side]: one edge red, where something hard stands right beside the road
const RED := Color(0.74, 0.1, 0.12, 0.92)  # (the inks' red ballpoint)
## Plots that are hard to run into: a building, a fence, parked cars, boulders. Right beside the road they
## make its edge red (no forgiving the line there); woods, fields, parks and empty lots stay soft.
const STANDING := ["tower", "garage", "factory", "tanks"]  # drawn by towers.gd
const HARD := ["block", "shops", "homes", "tower", "garage", "petrol", "warehouse", "shed", "factory", "tanks", "containers", "yard", "carpark", "rocks", "burger", "hotel", "church", "fishing", "pipeway"]
const HARD_NEAR := 70.0  # px from the road's edge to the plot's front within which it counts as right beside
var no_walk: Array = []  # [len a, len b]: a petrol station's stretch, which has no pavement (spectators.gd)
var skips: Array = []  # [len a, len b]: stretches drawn by something else (the raised road where the track crosses itself)
var next_over := 2200.0  # road length where the next overpass may go
var force_feature := ""  # dev (drift.gd JUMPS): overpass, river, station, crest or crossing, early and often
var force_landmark := ""  # dev: every landmark this kind
var first_mark := ""  # a run starts beside this one (rush.gd), on the first ground it fits
var force_plot := ""  # dev: every plot this, where it fits
var pending_wonder: Dictionary = {}  # set by drift.gd just before on_block for a big bridge or a dam piece
var next_river := 3000.0  # and the next river gorge


func setup(game: Node, p_layer: Node2D) -> void:
	g = game
	layer = p_layer
	Kit.trees = []
	rng.randomize()
	pages_left = rng.randi_range(1, 2)
	if bake:
		for k in VP_START:
			vp_pool.append(_make_vp())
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


## What can stand in district d: `table`'s own and, with their switches on, those the fuller open road adds.
func _kinds(table: Dictionary, more: Dictionary, d: String) -> Dictionary:
	var key := d + ("+" if is_same(table, MIXES) else "")
	if not mixes_now.has(key):
		var all: Dictionary = (table[d] as Dictionary).duplicate()
		var switches: Object = More
		for k: String in more.get(d, {}):
			if switches.get(SWITCH[k]):
				all[k] = more[d][k]
		mixes_now[key] = all
	return mixes_now[key]


func now() -> String:
	return chapters[chapters.size() - 1][1]


## How much more (or less) likely a block kind is in the district being laid now.
func block_mul(kind: String) -> float:
	return float(DISTRICTS[now()]["blocks"].get(kind, 0.7))


var been: Array = []  # the places so far
var holes: Array = []  # boxes of water and big sights just booked: nothing of the ground behind may stand there (open_ground.gd)


## The place to come after those in `seen` (in order), out of `of`: the one longest not seen, or now and then the one after it, and never
## one that looks like the last.
static func next_of(seen: Array, r: RandomNumberGenerator, of: Array) -> String:
	var here: String = seen[-1] if not seen.is_empty() else ""
	var all: Array = of.filter(func(p: String) -> bool: return p != here and (More.SUBURB or p != "suburb"))
	var can: Array = all.filter(func(p: String) -> bool: return not More.CHANGES or not p in ALIKE.get(here, []))
	if can.is_empty():
		can = all
	for k in range(can.size() - 1, 0, -1):
		var j := r.randi() % (k + 1)
		var t: String = can[k]
		can[k] = can[j]
		can[j] = t
	can.sort_custom(func(a: String, b: String) -> bool: return seen.rfind(a) < seen.rfind(b))
	return can[1] if can.size() > 1 and r.randf() < 0.25 else can[0]


## A new page starts at road length `at`: after a page or two the district changes.
func new_page(at: float) -> void:
	if force != "" or planned:
		return
	pages_left -= 1
	if pages_left > 0:
		return
	been.append(now())
	var pick := next_of(been, rng, DISTRICTS.keys())
	chapters.append([at, pick])
	var pg: Array = DISTRICTS[pick]["pages"]
	pages_left = rng.randi_range(pg[0], pg[1])
	labels.append([at + 250.0, pick])


## Whether a road point `p` (half-width `half`) would run over a side road; the generator rejects such pieces.
func blocks(p: Vector2, half: float) -> bool:
	for so in solid:
		# by the real outline (the road's half width and a little more off it), not a 125-130 grown blob: that
		# blob reached over the road beside a landmark, so the road's own end sat inside it, every next piece
		# counted as running over a building, and the fallback went round in circles
		if not (so["box"] as Rect2).has_point(p):
			continue
		var raw: PackedVector2Array = so.get("poly", so["grown"])
		if Geometry2D.is_point_in_polygon(p, raw):
			return true
		var lim := half + 30.0
		for z in raw.size():
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, raw[z], raw[(z + 1) % raw.size()])) < lim * lim:
				return true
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
	if not pending_wonder.is_empty():  # a big bridge or a dam: its stretch is booked before anything else
		var wd := pending_wonder
		pending_wonder = {}
		skips.append([wd["la"], wd["lb"]])
		if wd.get("red", true):  # (a petrol station's has no edge to fall off)
			red_spans.append([wd["la"], wd["lb"]])
		else:
			no_walk.append([wd["la"], wd["lb"]])
		for band in wd["bands"]:
			_book(band, float(wd["end_len"]), "wonder")
			if not (wd.get("wharf", PackedVector2Array()) as PackedVector2Array).is_empty():
				plots[-1]["wharf"] = wd["wharf"]
				plots[-1]["tug"] = wd["tug"]
			elif wd.has("shore"):
				plots[-1]["shore"] = wd["shore"]
		piece["tasks"].append(func(): (wd["build"] as Callable).call(layer, _later))
	var start_len: float = g.lens[from]
	piece["start_len"] = start_len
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
	piece["tasks"].append(func(): piece["booked"] = true)  # (all its ground is booked by now: see booking())
	piece["tasks"].append(func(): _finish(piece))
	queue.append(piece)
	if g.clock < 0.1 or not spread:  # the start of a run: everything now, before the first frame shows
		_work(INF)
		_bake_due()


var queue: Array = []  # pieces still being laid out, in order


## Whether a piece still has ground to book (its sea, side roads, landmarks, plots): the road waits for it.
func booking() -> bool:
	for pc in queue:
		if not pc.get("booked", false):
			return true
	return false

var _more: Array = []  # steps a step adds (one per plot), run right after it
var grown_was := 0
var rested := false
const BUDGET_US := 3000  # time per frame for laying out


func _process(_d: float) -> void:
	FpsMeter.begin()
	_step_work()
	FpsMeter.end("street")


## Speed switch (docs/perf-60fps-plan.md): µs a frame for building the road ahead while there is time to spare (it was
## 1800; running short, it is BUDGET_US again).
const CALM_US := 1000


func _step_work() -> void:
	var painted: int = dbg["paints"]
	_bake_due()
	var late: bool = g.lens[g.lens.size() - 1] - g._progress_len() < 1500.0  # (the road ahead runs short: no time to spare)
	if not late and not rested and (int(dbg["paints"]) != painted or int(g.dbg["grow"]) != grown_was):
		grown_was = g.dbg["grow"]
		rested = true  # (one heavy thing a frame: new road, a picture painted, or ground laid out)
		return
	rested = false
	if not queue.is_empty():
		_work(BUDGET_US if late else CALM_US)
	else:
		top_up_pool()


## Work left over when a run is left holds on to its own piece: let go of by hand, or it never leaves the memory.
func _exit_tree() -> void:
	for piece: Dictionary in queue:
		(piece["tasks"] as Array).clear()
	queue.clear()


## Runs queued steps until `budget` microseconds are used (always at least one).
var dbg := {"work_us": 0, "bakes": 0, "nodes": 0, "tiles": 0, "paints": 0}  # benchmark counters


func _work(budget: float) -> void:
	var t0 := Time.get_ticks_usec()
	_work_inner(budget, t0)
	dbg["work_us"] += Time.get_ticks_usec() - t0


func _work_inner(budget: float, t0: int) -> void:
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


## The piece's drawing is complete: drawn once into a picture (or as a node if too big). Measuring how big
## the picture must be means going over every point drawn, so that is done 150 jobs a step too.
func _finish(piece: Dictionary) -> void:
	if not piece.has("stood"):
		piece["stood"] = true
		if _stand_up(piece):
			_more.append(func(): _finish(piece))
			return
	var jobs: Array = piece["jobs"]
	var end_len: float = piece["end_len"]
	if jobs.is_empty():
		return
	if bake:
		var k0: int = piece.get("scan", 0)
		var k1 := mini(k0 + 150, jobs.size())
		var box: Rect2 = piece.get("box", Rect2())
		var has: bool = piece.get("has_box", false)
		if not piece.has("rects"):
			piece["rects"] = []
		var rects: Array = piece["rects"]  # each job's own box (null: it has no points), to bake it only into the tiles it touches
		for k in range(k0, k1):
			var jr := Rect2()
			var jhas := false
			var vals: Array = jobs[k]
			if vals[0] == "tex_poly":
				vals = [vals[1]]  # (its second list is the texture's coordinates, not places)
			elif String(vals[0]).trim_prefix("~") == "patch":
				vals = [vals[1]]  # (its second pair is its size, not a place: taken for one, the piece reached back to the world's origin)
			for v in vals:
				if v is PackedVector2Array:
					for q in (v as PackedVector2Array):
						if jhas:
							jr = jr.expand(q)
						else:
							jr = Rect2(q, Vector2.ZERO)
							jhas = true
				elif v is Vector2:
					if jhas:
						jr = jr.expand(v)
					else:
						jr = Rect2(v, Vector2.ZERO)
						jhas = true
			if jhas:  # things drawn round a single point reach further than the 40 px every box gets
				match String(jobs[k][0]).trim_prefix("~"):
					"disc", "ring":
						jr = jr.grow(float(jobs[k][2]))
					"patch":
						jr = jr.grow((jobs[k][3] as Vector2).length() * 0.5)
					"label":
						jr = jr.expand(jr.position + Vector2(g.ui_font().get_string_size(String(jobs[k][2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, 30.0))
					"text_rot":
						jr = jr.grow(g.ui_font().get_string_size(String(jobs[k][3]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(jobs[k][4])).x * 0.5)
			rects.append(jr if jhas else null)
			if jhas:
				box = box.merge(jr) if has else jr
				has = true
		piece["scan"] = k1
		piece["box"] = box
		piece["has_box"] = has
		if k1 < jobs.size():
			_more.append(func(): _finish(piece))
			return
	if bake and piece.get("has_box", false) and _bake(jobs, end_len, piece["box"], piece["rects"]):
		dbg["bakes"] += 1
		return
	dbg["nodes"] += 1
	var n := DrawNode.new()
	n.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	n.draw_fn = func(c: Node2D): _paint(c, jobs)
	layer.add_child(n)
	pieces.append({"node": n, "end_len": end_len})


var band := Vector2(420.0, 100.0)  # small standing things are gathered into one mesh per strip of the screen this big
const STAND_N := 10  # how many are drawn in a step
const STAND_US := 2000  # and for how long, µs


## Takes what stands ("stand", "prop": street_kit.gd) out of a finished piece's jobs and queues the building of it, a mesh
## for each big thing and one for each strip of small ones, so that what is further up the screen is always drawn first.
func _stand_up(piece: Dictionary) -> bool:
	var flat: Array = []
	var strips := {}
	var big: Array = []
	var walls := false
	for jb: Array in piece["jobs"]:
		var kind := String(jb[0]).trim_prefix("~")
		if kind == "wall":  # (not drawn: what is solid of a thing left in pencil)
			g.roadside.add(jb[1], float(jb[2]), float(piece["end_len"]) + 300.0)
			walls = true
			continue
		if kind != "stand" and kind != "prop":
			flat.append(jb)
			continue
		var at: Vector2 = jb[1] if kind == "prop" else ((jb[1] as PackedVector2Array)[0] + (jb[1] as PackedVector2Array)[2]) * 0.5
		if kind == "stand" and (jb[1] as PackedVector2Array)[0].distance_to((jb[1] as PackedVector2Array)[2]) > 150.0:
			big.append([at, jb])
			continue
		var seen := at.rotated(-g.YAW)
		var key := Vector3i(floori(seen.x / band.x), floori(seen.y / band.y), 1 if g.depth.covers(at, true) else 0)  # (what a raised road hides apart from the rest)
		if not strips.has(key):
			strips[key] = []
		(strips[key] as Array).append([at, jb])
	if walls:
		piece["jobs"] = flat
	if strips.is_empty() and big.is_empty():
		return false
	piece["jobs"] = flat
	var end_len := float(piece["end_len"]) + 300.0
	for e: Array in big:
		var foot: PackedVector2Array = e[1][1]
		_more.append(func() -> void: _stand_some([e], foot, float(e[1][2]), end_len, null, {}))
	for key: Vector3i in strips:
		var list: Array = strips[key]
		list.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).dot(Ink.away) > (b[0] as Vector2).dot(Ink.away))
		var o := (Vector2(key.x, key.y) * band).rotated(g.YAW)
		var u := Vector2(band.x, 0).rotated(g.YAW)
		var v := Vector2(0, band.y).rotated(g.YAW)
		_more.append(func() -> void: _stand_some(list, PackedVector2Array([o, o + u, o + u + v, o + v]), 0.0, end_len, null, {}, key.z))  # (too low to hide the road: never faded)
	return true


func _stand_some(list: Array, foot: PackedVector2Array, h: float, end_len: float, pen: RefCounted, tw: Dictionary, low := -1) -> void:
	if pen == null:
		pen = Ink.new(g.depth, {}, RandomNumberGenerator.new())
		tw = g.towers._new(foot, h, end_len, false, low)
	else:
		g.depth.settle()
	var n := 0.0
	var t0 := Time.get_ticks_usec()
	while not list.is_empty() and n < (STAND_N if not planned else 5) and Time.get_ticks_usec() - t0 < STAND_US:  # (a few big ones together were 8 to 14 ms)
		var jb: Array = list.pop_front()[1]
		var from: int = pen.v.size()
		var sd := randi()
		pen.r.seed = sd  # (so that it can be drawn the same again, by itself, when the car sends it flying)
		pen.rest = []
		Roadside.draw_one(pen, jb)
		var parts: Array = pen.rest
		pen.rest = null
		if not parts.is_empty():
			_more.push_front(func() -> void: _stand_parts(parts, jb, from, sd, list, foot, h, end_len, pen, tw))
			return
		var prop := String(jb[0]).ends_with("prop")
		if jb.size() > 4 and jb[4] is Array:  # (what is solid of it: its wings, each by itself)
			for part: PackedVector2Array in jb[4]:
				g.roadside.add(part, float(jb[2]), end_len)
		else:
			g.roadside.add(PackedVector2Array() if prop else jb[1], 0.0 if prop else float(jb[2]), end_len, jb, tw, from, pen.v.size(), sd)
		n += 0.15 if prop else clampf((pen.v.size() - from) / 300.0, 0.25, 1.0)
	if list.is_empty():
		g.towers._finish(tw, pen)
	else:
		_more.push_front(func() -> void: _stand_some(list, foot, h, end_len, pen, tw))


## The parts a very big thing left for later (ink.gd rest), as many a step as there is time for; then the rest of the list.
func _stand_parts(parts: Array, jb: Array, from: int, sd: int, list: Array, foot: PackedVector2Array, h: float, end_len: float, pen: RefCounted, tw: Dictionary) -> void:
	g.depth.settle()
	var t0 := Time.get_ticks_usec()
	while not parts.is_empty() and Time.get_ticks_usec() - t0 < STAND_US:
		(parts.pop_front()[1] as Callable).call()
	if not parts.is_empty():
		_more.push_front(func() -> void: _stand_parts(parts, jb, from, sd, list, foot, h, end_len, pen, tw))
		return
	g.roadside.add(jb[1], float(jb[2]), end_len, jb, tw, from, pen.v.size(), sd)
	_more.push_front(func() -> void: _stand_some(list, foot, h, end_len, pen, tw))


## Runs `step` with everything it draws left in pencil, flat on the page.
func _in_pencil(jobs: Array, step: Callable) -> void:
	var from := jobs.size()
	Kit.old = true
	step.call()
	Kit.old = false
	for k in range(from, jobs.size()):
		jobs[k][0] = "~" + String(jobs[k][0])


## Canvases for baking, reused: making a SubViewport costs about 5 ms (measured), so a few are made at the
## start of a run (while the first frame is still covered) and each goes back to the pool when its piece
## falls behind.
var vp_pool: Array = []
const VP_START := 16
const KEPT := 14  # so many keep their size in the pool, to be used again as they are (1 MB each at most; 4 MB with CELLS: measured 72 MB for squares and pool together in a race, against 112 MB before)


func _make_vp() -> SubViewport:
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	return vp


func _take_vp(size := Vector2i.ZERO) -> SubViewport:
	if vp_pool.is_empty():
		return _make_vp()
	for k in vp_pool.size():  # (one that is that big already: giving a canvas a new size takes 2 to 4 ms)
		if (vp_pool[k] as SubViewport).size == size:
			return vp_pool.pop_at(k)
	return vp_pool.pop_back()


## Tops the pool up, one canvas a call (called when there is no layout work this frame), so a run that
## needs more tiles than the first few does not make them in a busy frame.
func top_up_pool() -> void:
	if bake and vp_pool.size() < 12:
		vp_pool.append(_make_vp())


func _give_vp(vp: SubViewport) -> void:
	vp.set_meta("tok", -1)
	for ch in vp.get_children():
		ch.queue_free()  # the old piece's drawing
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if vp_pool.filter(func(o: SubViewport) -> bool: return o.size.x > 4).size() >= KEPT:
		vp.size = Vector2i(4, 4)  # its picture's memory back while it waits
	vp_pool.append(vp)


## The piece drawn once into pictures at full size: tiles of up to TILE px (SubViewports each rendered a
## single time, shown by sprites), each holding only the jobs that reach into it; empty tiles are skipped.
## (It used to be one picture shrunk to fit 1600 px: big pieces such as a station or the sea came out blurred
## and blocky.) Returns false (draw it as nodes instead) if it would need too many tiles.
const TILE := 512
const TILES_MAX := 400
const ONE_PICTURE := 1600.0  # a piece up to this size is one picture: every canvas alive costs the GPU a little each frame


func _bake(jobs: Array, end_len: float, box: Rect2, rects: Array) -> bool:
	if CELLS:
		return _bake_cells(jobs, end_len, box, rects)
	box = box.grow(40.0)  # discs, labels and line widths reach a little past their points
	var origin := box.position.floor()
	if maxf(box.size.x, box.size.y) <= ONE_PICTURE:
		var whole := Rect2(origin, (box.end.ceil() - origin))
		var holder1 := Node2D.new()
		var vps1: Array = []
		layer.add_child(holder1)
		pieces.append({"node": holder1, "vps": vps1, "end_len": end_len})
		_waiting.append([holder1, vps1, whole, jobs])
		return true
	var nx := ceili((box.end.x - origin.x) / TILE)
	var ny := ceili((box.end.y - origin.y) / TILE)
	var subs: Array = []  # per tile: its jobs (in order) and the box of what is drawn in it
	subs.resize(nx * ny)
	var always: Array = []  # jobs with no points
	for k in jobs.size():
		if rects[k] == null:
			always.append(k)
			continue
		var jr: Rect2 = (rects[k] as Rect2).grow(40.0)
		var x0 := clampi(int((jr.position.x - origin.x) / TILE), 0, nx - 1)
		var x1 := clampi(int((jr.end.x - origin.x) / TILE), 0, nx - 1)
		var y0 := clampi(int((jr.position.y - origin.y) / TILE), 0, ny - 1)
		var y1 := clampi(int((jr.end.y - origin.y) / TILE), 0, ny - 1)
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				var i := ty * nx + tx
				if subs[i] == null:
					subs[i] = [[], jr]
				subs[i][0].append(jobs[k])
				subs[i][1] = (subs[i][1] as Rect2).merge(jr)
	var tiles: Array = []
	for i in subs.size():
		if subs[i] == null:
			continue
		var tp := origin + Vector2(i % nx, i / nx) * TILE
		var tr := Rect2(tp, Vector2(TILE, TILE)).intersection(box)
		var used: Rect2 = (subs[i][1] as Rect2).intersection(tr)  # the tile cut down to what is drawn in it
		var p0 := used.position.floor()
		var p1 := used.end.ceil()
		if p1.x <= p0.x or p1.y <= p0.y:
			continue
		var sub: Array = subs[i][0]
		for k in always:
			sub.append(jobs[k])
		tiles.append([Rect2(p0, p1 - p0), sub])
	if tiles.size() > TILES_MAX:
		return false
	var holder := Node2D.new()
	var vps: Array = []
	layer.add_child(holder)
	pieces.append({"node": holder, "vps": vps, "end_len": end_len})
	for tl in tiles:
		_waiting.append([holder, vps, tl[0], tl[1]])
	return true


var _premult: CanvasItemMaterial
var _waiting: Array = []  # pictures still to render: [holder, vps, rect, jobs] (CELLS: the squares, as in `cells`)
const BAKE_NEAR := 1800.0  # a picture is rendered once the car is this close (its memory is only used then)
const BAKE_URGENT := 1100.0  # closer than this, a few a frame so it is ready before it shows
const BAKE_DROP := 2100.0  # a picture further than this gives its memory back (and waits again, if ever near)
var _paint_queue: Array = []  # [vp, tok, [[jobs, clip], ...]]: batches still to paint into a picture, one a frame
var _tok := 0
const PAINT_JOBS := 15
const PAINT_POINTS := 600
var _alive: Array = []  # rendered pictures: [holder, vps, rect, jobs, sprite, vp] (CELLS: the squares)
var _drop_n := 0


## Paints the next batch into its picture (all of them at a run's start). A canvas given back meanwhile has
## a new token, so a stale batch is dropped.
func _paint_next() -> void:
	var at_start: bool = g.clock < 0.1 or not spread
	while not _paint_queue.is_empty():
		var b: Array = _paint_queue.pop_front()
		var vp: SubViewport = b[0]
		if not is_instance_valid(vp) or int(vp.get_meta("tok", -1)) != int(b[1]):
			continue
		if int(vp.get_meta("painted", -1)) != Engine.get_process_frames():  # (one given this frame is still to be painted)
			for ch in vp.get_children():
				vp.remove_child(ch)  # (the batch before: already painted; out now, or it is painted again)
				ch.queue_free()
		vp.set_meta("painted", Engine.get_process_frames())
		for part: Array in b[2]:  # ([jobs, where it is cut to] each)
			var jobs: Array = part[0]
			var clip: Rect2 = part[1]
			var dn := DrawNode.new()
			dn.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # (the sea's tile)
			dn.draw_fn = func(c: Node2D): _paint(c, jobs)
			if clip.has_area():  # (cut to where the piece's own picture reached: street.gd CELLS)
				var box := Control.new()
				box.clip_contents = true
				box.position = clip.position
				box.size = clip.size
				box.mouse_filter = Control.MOUSE_FILTER_IGNORE
				dn.position = -clip.position
				box.add_child(dn)
				vp.add_child(box)
			else:
				vp.add_child(dn)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		dbg["paints"] += 1
		if not at_start or one_a_frame:
			return


## Every other quiet frame: a picture far from the car is taken down, its canvas back to the pool, and waits again. (One at a time:
## all that were far at once took 12 ms, a hitch one could feel.)
func _drop_far(car: Vector2) -> void:
	_drop_n += 1
	if _drop_n % 2 != 0:
		return
	if CELLS:
		_drop_far_cell(car)
		return
	var k := 0
	while k < _alive.size():
		var a: Array = _alive[k]
		if not is_instance_valid(a[0]) or (a[0] as Node).is_queued_for_deletion():
			_alive.remove_at(k)  # (its piece was dropped, canvases and all)
			continue
		var r: Rect2 = a[2]
		var dd := Vector2(maxf(0.0, maxf(r.position.x - car.x, car.x - r.end.x)), maxf(0.0, maxf(r.position.y - car.y, car.y - r.end.y))).length()
		if dd > (1550.0 if g.roams else BAKE_DROP):
			(a[4] as Node).queue_free()
			(a[1] as Array).erase(a[5])
			_give_vp(a[5])
			_waiting.append([a[0], a[1], a[2], a[3]])
			_alive.remove_at(k)
			return
		k += 1


## Renders the waiting picture nearest the car, if it is near enough: one a frame (each is a GPU pass of its
## own, costly on a phone, and a new canvas ~5 ms), a few when one is close; all at once at a run's start.
func _bake_due() -> void:
	var painted: int = dbg["paints"]
	_paint_next()
	if g.road.is_empty():
		return
	var car: Vector2 = g.pos if g.roams else g.road[clampi(g.progress_i, 0, g.road.size() - 1)]
	if int(dbg["paints"]) == painted or g.clock < 0.1:  # (not in a frame that paints already)
		_drop_far(car)  # (even with nothing waiting: far pictures still give their memory back)
	if _waiting.is_empty():
		return
	var at_start: bool = g.clock < 0.1 or not spread
	var done := 0
	while not _waiting.is_empty():
		var best := -1
		var bd := INF
		var k := 0
		while k < _waiting.size():
			var r: Rect2
			if CELLS:
				r = (_waiting[k] as Dictionary)["rect"]  # (whether its pieces are still there: asked when it is baked)
			else:
				var w: Array = _waiting[k]
				if not is_instance_valid(w[0]) or (w[0] as Node).is_queued_for_deletion():
					_waiting.remove_at(k)  # (its piece was dropped)
					continue
				r = w[2]
			var dd := Vector2(maxf(0.0, maxf(r.position.x - car.x, car.x - r.end.x)), maxf(0.0, maxf(r.position.y - car.y, car.y - r.end.y))).length()
			if dd < bd:
				bd = dd
				best = k
			k += 1
		if best < 0 or (bd > (1350.0 if g.roams else BAKE_NEAR) and not at_start):
			return
		if CELLS:
			var c: Dictionary = _waiting[best]
			_waiting.remove_at(best)
			if not _bake_cell(c):
				continue  # (its pieces are all gone: the next)
		else:
			var w: Array = _waiting[best]
			_waiting.remove_at(best)
			_bake_tile(w[0], w[1], w[2], w[3])
		done += 1
		if not at_start and (done >= (1 if planned and bd > 700.0 else 3) or bd > BAKE_URGENT):
			return


func _bake_tile(holder: Node2D, vps: Array, tr: Rect2, sub: Array) -> void:
	if not is_instance_valid(holder) or holder.is_queued_for_deletion():
		return  # (the piece was dropped already)
	if _premult == null:
		_premult = CanvasItemMaterial.new()
		_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA  # the picture holds colour already mixed with its alpha
	var vp := _take_vp(Vector2i(tr.size))
	vp.size = Vector2i(int(tr.size.x), int(tr.size.y))
	vp.canvas_transform = Transform2D(0.0, Vector2.ONE, 0.0, -tr.position)  # (after add_child: set before, it breaks)
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE  # cleared for the first batch; later ones add on top
	_tok += 1
	vp.set_meta("tok", _tok)
	# painted PAINT_JOBS jobs a frame (the painting runs on the main thread as the frame is drawn: a dense
	# piece at once took 50-140 ms on the phone)
	_queue_paint(vp, sub)
	var spr := MeshInstance2D.new()  # (a grid of small squares, not a sprite's four corners: hills bend it)
	spr.mesh = _grid_mesh()
	spr.position = tr.position
	spr.scale = tr.size
	spr.texture = vp.get_texture()
	spr.material = g.depth.premul_mat if g.get("depth") != null else _premult
	holder.add_child(spr)
	# drawn nearer or further than where it lies, so it must not be culled by where it lies
	RenderingServer.canvas_item_set_custom_rect(spr.get_canvas_item(), true, Rect2(-0.4, -0.4, 1.8, 1.8))
	vps.append(vp)
	_alive.append([holder, vps, tr, sub, spr, vp])
	dbg["tiles"] += 1


func _queue_paint(vp: SubViewport, sub: Array, clip := Rect2()) -> void:
	var tok := int(vp.get_meta("tok", -1))
	if g.clock < 0.1 or not spread:  # (at a run's start: all at once)
		_paint_queue.append([vp, tok, [[sub, clip]]])
	else:  # batches of about PAINT_POINTS points (a field's rows are many points in one job)
		var k0 := 0
		var pts := 0
		for k in sub.size():
			for v in sub[k]:
				if v is PackedVector2Array:
					pts += (v as PackedVector2Array).size()
			pts += 4
			if pts >= PAINT_POINTS or k - k0 >= PAINT_JOBS - 1:
				_paint_queue.append([vp, tok, [[sub.slice(k0, k + 1), clip]]])
				k0 = k + 1
				pts = 0
		if k0 < sub.size():
			_paint_queue.append([vp, tok, [[sub.slice(k0), clip]]])


# ---------------------------------------------------------------- the pictures as squares of one grid

## Speed switch (docs/perf-60fps-plan.md): the pictures are squares of one grid over the whole place, CELL px each,
## and every piece paints into the squares it reaches (in the order the pieces were made, as their own pictures were
## laid over each other). Pieces overlap a lot, so the screen holds about a third as many pictures: each is a draw
## of its own (a race drew 50 to 75 of them a frame, ~1.2 ms on a slowed phone). False: a picture per piece.
const CELLS := true
const CELL := 1024  # px, a square's side
var cells := {}  # Vector3i (x, y, layer) -> {rect, jobs: [[holder, sub, clip]], vp, spr, alive, queued, key, under}
var cells_node: Node2D  # the squares' layer pieces paint into now
var cells_gen := 0  # (a new layer of squares over anything else laid in the street's layer since: a river, a wonder)


func _bake_cells(jobs: Array, end_len: float, box: Rect2, rects: Array) -> bool:
	box = box.grow(40.0)  # discs, labels and line widths reach a little past their points
	var c0 := Vector2i(floori(box.position.x / CELL), floori(box.position.y / CELL))
	var c1 := Vector2i(floori(box.end.x / CELL), floori(box.end.y / CELL))
	if (c1.x - c0.x + 1) * (c1.y - c0.y + 1) > TILES_MAX:
		return false
	var subs := {}  # cell -> its jobs, in order
	var reach := {}  # cell -> where the piece's own picture reached in it (it is cut to that, as it was)
	var order: Array = []
	var always: Array = []  # jobs with no points
	for k in jobs.size():
		if rects[k] == null:
			always.append(jobs[k])
			continue
		var jr: Rect2 = (rects[k] as Rect2).grow(40.0)
		var x0 := clampi(floori(jr.position.x / CELL), c0.x, c1.x)
		var x1 := clampi(floori(jr.end.x / CELL), c0.x, c1.x)
		var y0 := clampi(floori(jr.position.y / CELL), c0.y, c1.y)
		var y1 := clampi(floori(jr.end.y / CELL), c0.y, c1.y)
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				var key := Vector2i(tx, ty)
				if not subs.has(key):
					subs[key] = []
					reach[key] = jr
					order.append(key)
				(subs[key] as Array).append(jobs[k])
				reach[key] = (reach[key] as Rect2).merge(jr)
	var holder := Node2D.new()  # (nothing of its own to draw: it stands for the piece, till it is pruned)
	add_child(holder)  # (not in the layer: the squares' layer must stay its last)
	pieces.append({"node": holder, "end_len": end_len})
	if cells_node == null or cells_node.get_index() != layer.get_child_count() - 1:
		# something was laid in the layer since (a river, a wonder, a piece drawn as it is): the pieces from now on
		# paint into squares of their own over it, as their own pictures were laid over it
		cells_node = Node2D.new()
		layer.add_child(cells_node)
		cells_gen += 1
	for k2: Vector2i in order:
		var key := Vector3i(k2.x, k2.y, cells_gen)
		var sub: Array = subs[k2]
		sub.append_array(always)
		var clip: Rect2 = (reach[k2] as Rect2).intersection(box).intersection(Rect2(Vector2(k2) * CELL, Vector2(CELL, CELL)))
		clip = Rect2(clip.position.floor(), clip.end.ceil() - clip.position.floor())
		if not cells.has(key):
			cells[key] = {"rect": Rect2(Vector2(k2) * CELL, Vector2(CELL, CELL)), "jobs": [], "vp": null, "spr": null, "alive": false, "queued": false, "key": key, "under": cells_node}
		var c: Dictionary = cells[key]
		(c["jobs"] as Array).append([holder, sub, clip])
		if c["alive"]:
			_queue_paint(c["vp"], sub, clip)  # (over what is painted there already: a later piece lies on top)
		elif not c["queued"]:
			c["queued"] = true
			_waiting.append(c)
	return true


## Whether any piece that paints into it is still there (its jobs of pieces gone are dropped).
func _cell_live(c: Dictionary) -> bool:
	var jobs: Array = c["jobs"]
	var k := 0
	while k < jobs.size():
		var h: Variant = jobs[k][0]  # (not typed: a freed one can't be put in a Node variable)
		if not is_instance_valid(h) or (h as Node).is_queued_for_deletion():
			jobs.remove_at(k)
		else:
			k += 1
	if jobs.is_empty():
		c["queued"] = false
		cells.erase(c["key"])
		return false
	return true


func _bake_cell(c: Dictionary) -> bool:
	c["queued"] = false
	if not _cell_live(c):
		return false
	if _premult == null:
		_premult = CanvasItemMaterial.new()
		_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA  # the picture holds colour already mixed with its alpha
	var tr: Rect2 = c["rect"]
	var vp := _take_vp(Vector2i(CELL, CELL))
	vp.size = Vector2i(CELL, CELL)
	vp.canvas_transform = Transform2D(0.0, Vector2.ONE, 0.0, -tr.position)
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE  # cleared for the first batch; later ones add on top
	_tok += 1
	vp.set_meta("tok", _tok)
	_queue_cell(vp, c["jobs"])
	var spr := MeshInstance2D.new()  # (a grid of small squares, not a sprite's four corners: hills bend it)
	spr.mesh = _grid_mesh()
	spr.position = tr.position
	spr.scale = tr.size
	spr.texture = vp.get_texture()
	spr.material = g.depth.premul_mat if g.get("depth") != null else _premult
	(c["under"] as Node).add_child(spr)
	RenderingServer.canvas_item_set_custom_rect(spr.get_canvas_item(), true, Rect2(-0.4, -0.4, 1.8, 1.8))
	c["vp"] = vp
	c["spr"] = spr
	c["alive"] = true
	_alive.append(c)
	dbg["tiles"] += 1
	return true


func _drop_far_cell(car: Vector2) -> void:
	var k := 0
	while k < _alive.size():
		var c: Dictionary = _alive[k]
		var r: Rect2 = c["rect"]
		var dd := Vector2(maxf(0.0, maxf(r.position.x - car.x, car.x - r.end.x)), maxf(0.0, maxf(r.position.y - car.y, car.y - r.end.y))).length()
		if dd > (1550.0 if g.roams else BAKE_DROP):
			var live := _cell_live(c)
			(c["spr"] as Node).queue_free()
			_give_vp(c["vp"])
			c["vp"] = null
			c["spr"] = null
			c["alive"] = false
			_alive.remove_at(k)
			if live:
				c["queued"] = true
				_waiting.append(c)
			return
		k += 1


## All the pieces of a square into its picture: several pieces a batch (one pass of the picture each), each cut to
## where its own picture reached.
func _queue_cell(vp: SubViewport, jobs: Array) -> void:
	var tok := int(vp.get_meta("tok", -1))
	var at_start: bool = g.clock < 0.1 or not spread
	var batch: Array = []
	var pts := 0
	for j: Array in jobs:
		if not is_instance_valid(j[0]):
			continue
		var sub: Array = j[1]
		if not at_start:
			var n := 0
			for job in sub:
				for v in job:
					if v is PackedVector2Array:
						n += (v as PackedVector2Array).size()
				n += 4
			if n >= PAINT_POINTS:  # (a big one is split up as before)
				if not batch.is_empty():
					_paint_queue.append([vp, tok, batch])
					batch = []
					pts = 0
				_queue_paint(vp, sub, j[2])
				continue
			if pts + n > PAINT_POINTS and not batch.is_empty():
				_paint_queue.append([vp, tok, batch])
				batch = []
				pts = 0
			pts += n
		batch.append([sub, j[2]])
	if not batch.is_empty():
		_paint_queue.append([vp, tok, batch])


static var _grid_m: ArrayMesh


## A unit square cut into 8 x 8, its UVs running 0..1 (a picture is drawn on it, scaled to its size).
static func _grid_mesh() -> ArrayMesh:
	if _grid_m != null:
		return _grid_m
	var n := 8
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in n + 1:
		for x in n + 1:
			v.append(Vector2(x, y) / n)
			uv.append(Vector2(x, y) / n)
	for y in n:
		for x in n:
			var a := y * (n + 1) + x
			idx.append_array(PackedInt32Array([a, a + 1, a + n + 2, a, a + n + 2, a + n + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	_grid_m = ArrayMesh.new()
	_grid_m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _grid_m


func prune(behind: float) -> void:
	var keep: Array = []
	for pc in pieces:
		if float(pc["end_len"]) < behind - 600.0:
			(pc["node"] as Node).queue_free()
			for vp in pc.get("vps", []):
				_give_vp(vp)
		else:
			keep.append(pc)
	pieces = keep
	if CELLS:  # (squares left behind whose pieces are all gone now: out of the waiting list and the grid)
		_waiting = _waiting.filter(func(c: Dictionary) -> bool: return _cell_live(c))
	g.roadside.prune(behind)
	solid = solid.filter(func(so): return float(so["len"]) >= behind - 600.0)
	skips = skips.filter(func(sk): return float(sk[1]) >= behind - 600.0)
	no_walk = no_walk.filter(func(sk): return float(sk[1]) >= behind - 600.0)
	red_spans = red_spans.filter(func(sk): return float(sk[1]) >= behind - 600.0)
	red_sides = red_sides.filter(func(sk): return float(sk[1]) >= behind - 600.0)
	sides = sides.filter(func(s): return float(s["len"]) >= behind - 600.0)
	taken = taken.filter(func(t): return float(t[1]) >= behind - 600.0)
	plots = plots.filter(func(p): return float(p["b"]) >= behind - 600.0)
	while chapters.size() > 2 and float(chapters[1][0]) < behind - 3000.0:
		chapters.remove_at(0)


# ---------------------------------------------------------------- laying out

func _nrm(i: int) -> Vector2:
	return Vector2.from_angle(g._dir_at(i) + PI * 0.5)


## The trees of each place (street_kit.gd tree: 0 broad, 1 fir, 2 bushy, 3 palm, 4 in blossom, 5 another broad one).
const GROWS := {"downtown": [0, 2, 4, 5], "docks": [3, 2, 0], "industrial": [2, 0], "highway": [0, 5, 2], "suburb": [0, 5, 4, 2],
	"pass_green": [1, 0, 2], "pass_tea": [0, 3, 2], "pass_rock": [2, 3], "pass_snow": [1], "pass_woods": [1, 1, 0]}


## Everything for road lengths la..lb in district d, as steps (each finds its road points when it runs).
func _dress_tasks(piece: Dictionary, la: float, lb: float, d: String) -> void:
	var cfg: Dictionary = DISTRICTS[d]
	var jobs: Array = piece["jobs"]
	var tasks: Array = piece["tasks"]
	if More.TREES:
		tasks.append(func() -> void: Kit.trees = GROWS[d if d != "pass" else "pass_" + g.mountains.look_at((la + lb) * 0.5)])
	var gaps := {-1.0: [], 1.0: []}  # road lengths where a side road meets the kerb
	for sk in skips:  # a stretch drawn elsewhere gets no kerbs, lines or plots of its own
		if float(sk[1]) >= la and float(sk[0]) <= lb:
			gaps[-1.0].append([sk[0], sk[1]])
			gaps[1.0].append([sk[0], sk[1]])
	# first, anything that rises over the road or cuts down under it (plots must know before they're laid)
	if g.get("depth") != null:
		tasks.append(func(): _raised(jobs, la, lb, d))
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
		if not _skipped(g.lens[a], g.lens[b]):
			_details(jobs, a, b, cfg))
	if d == "docks":  # one side of the page is the sea, the whole way through the docks
		tasks.append(func(): _sea(la, lb, 0.0))
	# where the docks end, or the sea moves to the other side at a page edge, the old side's water carries
	# on one piece more and ends rounded (it was cut square there: a straight edge in the water)
	var ch0 := _chapter_start(la)
	if _chapter_before(la) == "docks" and la - ch0 < 60.0:
		var old_side := sea_side(ch0 - 1.0)
		if d != "docks" or sea_side(la) != old_side:
			tasks.append(func(): _sea(la, lb, -1.0, old_side))
	tasks.append(func(): _landmark(la, lb, d))  # (before the plots: the big things get the ground beside the road)
	if not cfg["plots"].is_empty():
		for side: float in [-1.0, 1.0]:
			tasks.append(func(): _plots(jobs, _at(la), _at(lb), side, cfg, gaps[side], d))
	if d in ["downtown", "suburb"]:
		for side: float in [-1.0, 1.0]:
			tasks.append(func(): _furniture(jobs, _at(la), _at(lb), side, cfg, gaps[side]))
	if d == "pass" or d == "highway":
		for side: float in [-1.0, 1.0]:
			tasks.append(func(): _barrier(jobs, _at(la), _at(lb), side, d == "highway"))
	if d == "highway":  # direction signs on posts now and then
		tasks.append(func():
			var l := la + rng.randf_range(100.0, 500.0)
			while l < lb:
				var i := _at(l)
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var q: Vector2 = g.road[i] + _nrm(i) * side * (g.widths[i] * 0.5 + 24.0)
				Kit.sign(jobs, q, Vector2.from_angle(g._dir_at(i)), rng)
				l += rng.randf_range(600.0, 1000.0))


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
		if fmod(l, 70.0) < g.STEP and not _skipped(l, l):  # a dash every 70 px, about 30 long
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
		if _skipped(g.lens[i], g.lens[i]):
			continue
		for k in 2:
			if rng.randf() < 0.6:
				dots.append(road[i] + _nrm(i) * side * (g.widths[i] * 0.5 + rng.randf_range(4.0, 22.0)) + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)))
	jobs.append(["dots", dots, 1.3, 0.5])


## A side road branching off at road point i on `side`: two kerbs curving out of the main kerb and running
## away from the road, fading where the pencil stopped; a give-way line across its mouth, and sometimes a
## zebra crossing on the main road just before it. Only where it stays clear of the road and the notes.
func _side_road(jobs: Array, i: int, side: float, cfg: Dictionary, gaps: Dictionary) -> bool:
	var road: PackedVector2Array = g.road
	if district_at(g.lens[i]) == "docks" and side == sea_side(g.lens[i]):
		return false  # no side roads into the sea
	var w := rng.randf_range(cfg["side_w"][0], cfg["side_w"][1])
	var length := rng.randf_range(760.0, 900.0)  # (on out of sight: a street doesn't stop where the pencil did)
	var rad := 22.0
	var t := Vector2.from_angle(g._dir_at(i))
	var nv := _nrm(i) * side
	var mouth: Vector2 = road[i] + nv * (g.widths[i] * 0.5 + KERB)
	# keep clear of the road (anywhere else along it), the gear and settings, other side roads and notes
	var centre := PackedVector2Array()
	for k in 16:
		centre.append(mouth + nv * (20.0 + (length - 20.0) * k / 15.0))
	var ahead: Vector2 = road[road.size() - 1] + Vector2.from_angle(g.road_dir) * 450.0
	for q in centre:
		if not _clear(q, (q - road[i]).length(), w * 0.5 + 40.0):
			return false
		if q.distance_to(ahead) < 550.0 + w * 0.5:
			return false  # (across the ground the road still has to go: it boxed the road in and it circled)
		for pl in plots:  # never into the water, a building or anything else already there
			if (pl["box"] as Rect2).grow(w).has_point(q) and Geometry2D.is_point_in_polygon(q, pl["poly"]):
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
	var sbox := Rect2(centre[0], Vector2.ZERO)
	for q in centre:
		sbox = sbox.expand(q)
	sides.append({"pts": centre, "w": w, "len": g.lens[i], "box": sbox})
	# the main kerb opens for it
	var half := int((w * 0.5 + rad) / g.STEP) + 1
	gaps[side].append([g.lens[maxi(0, i - half)], g.lens[mini(g.lens.size() - 1, i + half)]])
	mouths.append([side, gaps[side][-1][0], gaps[side][-1][1]])
	while mouths.size() > 1 and float(mouths[0][2]) < g.lens[0]:
		mouths.pop_front()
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
	# down its middle a dashed line, and a little way in, a roadblock: it is closed
	var cl := PackedVector2Array()
	var y := 40.0
	while y < length * 0.8:
		cl.append(mouth + nv * y)
		cl.append(mouth + nv * (y + 12.0))
		y += 24.0
	jobs.append(["multi", cl, 1.6, 0.4])
	Kit4.roadblock(jobs, mouth + nv * 34.0, t, nv, w, rng)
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


func red_at(l: float) -> bool:
	for sp in red_spans:
		if l >= float(sp[0]) and l <= float(sp[1]):
			return true
	return false


## Whether the road's edge on `side` (+1 right of the way it runs, -1 left) is red at length l.
func red_side_at(l: float, side: float) -> bool:
	if red_at(l):
		return true
	for sp in red_sides:
		if l >= float(sp[0]) and l <= float(sp[1]) and float(sp[2]) == side:
			return true
	return false


## The road's edge on `side` drawn in red ballpoint from length la to lb, and remembered for the crash rule.
func _red_edge(jobs: Array, la: float, lb: float, side: float) -> void:
	var a := _at(la)
	var b := _at(lb)
	if b - a < 2:
		return
	var pts := PackedVector2Array()
	for k in range(a, b + 1):
		var wob := sin(float(g.lens[k]) * 0.05) * 0.8
		pts.append(g.road[k] + _nrm(k) * side * (float(g.widths[k]) * 0.5 + 1.5 + wob))
	jobs.append(["poly_c", pts, 2.4, RED])
	red_sides.append([la, lb, side])


func _skipped(l0: float, l1: float) -> bool:
	for sk in skips:
		if l1 >= float(sk[0]) and l0 <= float(sk[1]):
			return true
	return false


## Now and then something with real height where the road runs straight: an overpass crossing over it
## (downtown, industrial, highway) or a river in a gorge that the road crosses on a bridge (pass,
## highway). Its ground is booked (plots, side roads and the road still to come keep off it).
func _raised(jobs: Array, la: float, lb: float, d: String) -> void:
	if _skipped(la, lb):
		return  # (a big bridge or a dam's stretch: nothing else rises or cuts there)
	var forced := force_feature in ["overpass", "river"]
	var want_river := d in ["pass", "highway"] and lb >= next_river and force_feature != "overpass"
	var want_over := d in ["downtown", "industrial", "highway"] and lb >= next_over and force_feature != "river"
	if not want_river and not want_over:
		return
	var road: PackedVector2Array = g.road
	# the straightest bit of this stretch (a gentle bend is fine: the bridge's strip is a little wider)
	var best := -1
	var best_turn := 0.35 if force_feature in ["overpass", "river"] else 0.2
	var k := maxi(_at(la + (120.0 if forced else 350.0)), 30)  # (not right at the start: the last stretch's plots are there)
	# (and well before the road's end: the river's or the overpass's booked ground reaches ~400 either side
	# of it, and the road laid so far must end outside it, or the next piece has nowhere to go - it then
	# curled round in fallback pieces and ran into the river)
	while k < mini(_at(lb), road.size() - 70):
		var turn := absf(wrapf(g._dir_at(k + 18) - g._dir_at(k - 18), -PI, PI))
		if turn < best_turn:
			best_turn = turn
			best = k
		k += 4
	for i in ([best] if best >= 0 else []):
		var c: Vector2 = road[i]
		var along := Vector2.from_angle(g._dir_at(i))
		var half: float = g.widths[i] * 0.5
		if want_river:
			var v := along.orthogonal().rotated(rng.randf_range(-0.45, 0.45))
			# the river's course: from the bridge out both ways, winding round anything in its way, until it is
			# well out of sight (a river doesn't stop in a field); no river if it can't get that far
			river_ci = i  # (the river's own crossing: only the road right there may be near it)
			var path := _river_path(c, v, half + 310.0)
			if not path.is_empty():
				# the road over the gorge (out to where the gorge is well behind), as 16 points for the bridge
				var vn := v.orthogonal()
				var k0: int = i
				var k1: int = i
				while k0 > 0 and absf((road[k0] - c).dot(vn)) < 330.0:
					k0 -= 1
				while k1 < road.size() - 1 and absf((road[k1] - c).dot(vn)) < 330.0:
					k1 += 1
				var line := PackedVector2Array()
				for q in 16:
					line.append(road[int(lerpf(k0, k1, q / 15.0))])
				var rv: Dictionary = g.depth.river(c, v, line, half, lb + 2600.0, layer, rng, path, _later)
				# the bridge's span (where the gorge is cut beside the road): red edges, over them is a fall
				var span_a := INF
				var span_b := -INF
				for q in range(k0, k1 + 1):
					if absf((road[q] - c).dot(vn)) < float(rv["hb"]) + 150.0:
						span_a = minf(span_a, g.lens[q])
						span_b = maxf(span_b, g.lens[q])
				if span_a < span_b:
					red_spans.append([span_a, span_b])
				for pk in path.size() - 1:  # its ground is booked all the way along
					var sd := (path[pk + 1] - path[pk]).normalized().orthogonal() * 250.0
					_book(PackedVector2Array([path[pk] - sd, path[pk + 1] - sd, path[pk + 1] + sd, path[pk] + sd]), lb + 2600.0, "river")
				next_river = lb + (1500.0 if force_feature == "river" else rng.randf_range(4500.0, 8000.0))
				return
		if want_over and (forced or rng.randf() < 0.55):
			var u := along.orthogonal().rotated(rng.randf_range(-0.3, 0.3))
			var band := _band(c, u, 2300.0, 90.0)
			if _band_free(band, c, u, 2300.0, 90.0, half + 160.0):  # (near: past its own road and the band's width)
				jobs.append(g.depth.overpass(c, u, 2300.0, 62.0, rng.randf_range(75.0, 95.0), half, lb + 2600.0, rng, _later))
				_book(band, lb + 2600.0, "overpass")
				next_over = lb + (1500.0 if force_feature == "overpass" else rng.randf_range(3500.0, 6000.0))
				return
		return


## A river's course through c: RIVER_PTS points, RIVER_STEP apart, out from c along +v and -v. Each step
## tries straight on, then turning a little more each way, for ground with no road (past `near` of c),
## plot, side road or keep-clear area within its gorge's width; it never turns back towards c. Empty if a
## side gets stuck before it is out of sight.
const RIVER_PTS := 32
const RIVER_STEP := 170.0


func _river_path(c: Vector2, v: Vector2, near: float) -> PackedVector2Array:
	var halves: Array = []
	for sgn: float in [1.0, -1.0]:
		var pts := PackedVector2Array()
		var p := c
		var d := v * sgn
		for k in RIVER_PTS / 2:
			var moved := false
			for turn: float in [0.0, 0.22, -0.22, 0.45, -0.45, 0.7, -0.7]:
				var dd := d.rotated(turn)
				var q := p + dd * RIVER_STEP
				if (q - c).length() <= (p - c).length() + 40.0:
					continue  # (always on away from the bridge)
				if _river_ok(q, c, near):
					p = q
					d = dd
					moved = true
					break
			if not moved:
				return PackedVector2Array()
			pts.append(p)
		halves.append(pts)
	var out: PackedVector2Array = halves[1].duplicate()
	out.reverse()
	out.append(c)
	out.append_array(halves[0])
	out.resize(RIVER_PTS)  # (the shader takes exactly this many; the last point drops off the far end)
	return out


var river_ci := -1  # the road index where the river being laid out crosses


func _river_ok(q: Vector2, c: Vector2, near: float) -> bool:
	if q.distance_to(c) <= near:  # near its own crossing: clear of every OTHER stretch of road (a loop's other
		# leg came this close and the river ran under the bridge where the track crosses itself)
		var road: PackedVector2Array = g.road
		var win := int((near + 400.0) / g.STEP)
		for k in range(0, road.size(), 2):
			if absi(k - river_ci) > win and q.distance_to(road[k]) < float(g.widths[k]) * 0.5 + 340.0:
				return false
	if q.distance_to(c) > near and not _clear(q, 1e9, 340.0):  # (past its booked ground: 250 + 130 grown)
		return false
	if _kept(q):
		return false
	for pl in plots:
		if (pl["box"] as Rect2).grow(240.0).has_point(q):
			for e: float in [-240.0, 0.0, 240.0]:
				if Geometry2D.is_point_in_polygon(q + Vector2(e, 0.0), pl["poly"]) or Geometry2D.is_point_in_polygon(q + Vector2(0.0, e), pl["poly"]):
					return false
	for sr in sides:
		if (sr["box"] as Rect2).grow(260.0).has_point(q):
			return false
	return true


func _band(c: Vector2, v: Vector2, half_len: float, half_w: float) -> PackedVector2Array:
	var n := v.orthogonal()
	return PackedVector2Array([c - v * half_len - n * half_w, c + v * half_len - n * half_w, c + v * half_len + n * half_w, c - v * half_len + n * half_w])


## Whether a band across the road at c is free: no other part of the road under it (away from c), no plot,
## side road or keep-clear area already there.
func _band_free(band: PackedVector2Array, c: Vector2, v: Vector2, half_len: float, half_w: float, near: float) -> bool:
	var x := -half_len
	while x <= half_len:
		var q := c + v * x
		if absf(x) > near and not _clear(q, 1e9, half_w + 30.0):
			return false
		for z in keep_clear:
			if (z as Rect2).grow(half_w).has_point(q):
				return false
		x += 70.0
	var box := Rect2(band[0], Vector2.ZERO)
	for q in band:
		box = box.expand(q)
	for pl in plots:
		if (pl["box"] as Rect2).intersects(box) and not Geometry2D.intersect_polygons(band, pl["poly"]).is_empty():
			return false
	for sr in sides:
		if (sr["box"] as Rect2).intersects(box):
			for q in (sr["pts"] as PackedVector2Array):
				if Geometry2D.is_point_in_polygon(q, band):
					return false
	return true


func _book(band: PackedVector2Array, l: float, kind: String) -> void:
	var box := Rect2(band[0], Vector2.ZERO)
	for q in band:
		box = box.expand(q)
	plots.append({"poly": band, "box": box, "side": 0.0, "a": l - 5000.0, "b": l, "district": kind})
	holes.append(box)
	# the road still to come keeps its whole width off it (the band grown by more than half a road)
	var gr := Geometry2D.offset_polygon(band, 130.0)
	var grown: PackedVector2Array = gr[0] if not gr.is_empty() else band
	var gbox := Rect2(grown[0], Vector2.ZERO)
	for q in grown:
		gbox = gbox.expand(q)
	solid.append({"grown": grown, "poly": band, "box": gbox, "len": l})
	taken.append([box, l])


## Plots along one side: frontage cut into random widths behind the pavement, skipping side roads, each a
## quad running back from the street. Kept for step 2 (buildings); only drawn with DEBUG_PLOTS.
func _plots(jobs: Array, a: int, b: int, side: float, cfg: Dictionary, gaps: Array, d: String) -> void:
	var road: PackedVector2Array = g.road
	var lens: PackedFloat32Array = g.lens
	var pr: Array = cfg["plots"]
	if force_plot != "":  # (dev: big plots, so the chosen kind always has room)
		pr = [pr[1], pr[1] + 60.0, pr[3], pr[3] + 40.0]
	var back := KERB + float(cfg["pavement"]) + 6.0 + float(cfg.get("setback", 0.0))
	var l := lens[a]
	var t0 := Time.get_ticks_usec()
	while l < lens[b]:
		if Time.get_ticks_usec() - t0 > 1500:  # the rest in a step of its own: a long stretch is many plots
			var l_now := l
			var l_end: float = lens[b]
			_more.append(func(): _plots(jobs, _at(l_now), _at(l_end), side, cfg, gaps, d))
			return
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
		if d == "docks" and side == sea_side(lens[i0]):  # on the quay: never past the waterfront (the sea there
			depth = minf(depth, QUAY - (back - KERB) - 10.0)  # comes up to it; a plot past it left a notch in the water)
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
		plots.append({"poly": poly, "box": box, "side": side, "a": lens[i0], "b": lens[i1], "district": d})
		var l0: float = lens[i0]
		_more.append(func(): _fill(jobs, poly, box, l0, d))
		if DEBUG_PLOTS:
			var outline := poly.duplicate()
			outline.append(poly[0])
			jobs.append(["line", outline, 1.0, 0.25])


## Whether a plot's rectangle is free: clear of the road elsewhere, of plots already laid (they may share
## an edge, as terraced buildings do, but not cross), of side roads and of the start page's keep-clear areas.
## Whether a big thing (a landmark, the railway) keeps out of the ground just ahead of the road's end, where
## the road still has to go: landmarks there walled it in and it circled in fallbacks.
func _ahead_free(poly: PackedVector2Array) -> bool:
	var road: PackedVector2Array = g.road
	var c: Vector2 = road[road.size() - 1] + Vector2.from_angle(g.road_dir) * 450.0
	if Geometry2D.is_point_in_polygon(c, poly):
		return false
	for z in poly.size():
		if c.distance_to(Geometry2D.get_closest_point_to_segment(c, poly[z], poly[(z + 1) % poly.size()])) < 550.0:
			return false
	return true


func _lot_free(poly: PackedVector2Array, i0: int, i1: int) -> bool:
	if not _ahead_free(poly):
		return false  # (every plot keeps out of the road's way on: a ring of them walled it in and it circled)
	var road: PackedVector2Array = g.road
	for q: Vector2 in [poly[2], poly[3], (poly[0] + poly[1] + poly[2] + poly[3]) * 0.25, (poly[2] + poly[3]) * 0.5]:
		if not _clear(q, minf(q.distance_to(road[i0]), q.distance_to(road[i1])), 20.0):
			return false
	var shrunk := Geometry2D.offset_polygon(poly, -3.0)  # touching neighbours is fine
	if shrunk.is_empty():
		return false
	var pbox := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		pbox = pbox.expand(q)
	for pl in plots:
		if not (pl["box"] as Rect2).intersects(pbox):
			continue  # nowhere near: skip the polygon test
		if not Geometry2D.intersect_polygons(shrunk[0], pl["poly"]).is_empty():
			return false
	for sr in sides:
		if not (sr["box"] as Rect2).grow(float(sr["w"])).intersects(pbox):
			continue  # nowhere near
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
func _fill(jobs: Array, poly: PackedVector2Array, box: Rect2, l: float, d: String) -> void:
	var f := Kit.frame(poly)
	var from := jobs.size()
	var w: float = f["w"]
	var dep: float = f["d"]
	var fits := func(k: String) -> bool:
		match k:
			"petrol": return w >= 150.0 and dep >= 170.0
			"park": return w >= 100.0
			"carpark": return w >= 120.0 and dep >= 100.0
			"tanks": return w >= 90.0 and dep >= 120.0
			"homes": return w >= 90.0 and dep >= 120.0
			"tower": return w >= 120.0 and dep >= 120.0
			"garage": return w >= 150.0 and dep >= 110.0
			"factory": return w >= 150.0 and dep >= 150.0
			"farm": return w >= 160.0 and dep >= 150.0
			"market": return w >= 120.0 and dep >= 110.0
			"burger": return w >= 170.0 and dep >= 160.0
			"hotel": return w >= 120.0 and dep >= 110.0
			"church": return w >= 130.0 and dep >= 160.0
			"allotments": return w >= 110.0 and dep >= 100.0
			"pipeway": return w >= 150.0 and dep >= 130.0
			"sheep": return w >= 160.0 and dep >= 150.0
			"tractor": return w >= 200.0 and dep >= 180.0
			"fishing": return w >= 150.0 and dep >= 90.0 and _side_of(poly) == sea_side(l)
		return true
	var pick := force_plot if force_plot != "" and fits.call(force_plot) else _deck(_kinds(MIXES, MORE_MIXES, d), fits, true)
	if pick in ["block", "shops", "homes", "warehouse", "shed", "hotel", "church"]:
		Kit.most = maxf(16.0, g.towers.room(Kit.rect(f, 4, 4, w - 4, dep - 4), _at(l) - 130, _at(l) + 130) - 6.0)
	if force_plot == "" and pick in UNFINISHED and rng.randf() < PENCIL_SHARE:
		_in_pencil(jobs, func() -> void: _lay(jobs, pick, f, l))
	else:
		_lay(jobs, pick, f, l)
	if pick == "":
		return  # an empty lot: just paper
	if pick not in STANDING and _spills(jobs, from, f):  # (what stands up keeps to its lot; only its shadow leaves it)
		jobs.resize(from)  # (something of it reached the road: the lot stays empty)
		with_it.clear()
		return
	_all_with_it()
	if pick in HARD:
		var cfg: Dictionary = DISTRICTS[d]
		var back := KERB + float(cfg["pavement"]) + 6.0 + float(cfg.get("setback", 0.0))
		if back <= HARD_NEAR:
			for pl in plots:  # (this lot's own record: its side and where along the road it runs)
				if pl["poly"] == poly:
					_red_edge(jobs, float(pl["a"]) - 12.0, float(pl["b"]) + 12.0, float(pl["side"]))
					break
	taken.append([box, l])
	if pick not in ["forest", "rocks", "fields", "farm", "quay", "sheep", "tractor", "allotments"]:  # built on: the road keeps off it
		_solid(poly, l)



## Which side of the road the plot with this outline is on.
func _side_of(poly: PackedVector2Array) -> float:
	for k in range(plots.size() - 1, -1, -1):
		if plots[k]["poly"] == poly:
			return float(plots[k].get("side", 0.0))
	return 0.0


## People standing at these places for as long as the road beside them is there.
func _people(who: Array, l: float) -> void:
	for p: Vector2 in who:
		g.crowd.stand_at(p, l + 200.0)


## Which plots may be left in pencil, and how many of them are.
const UNFINISHED := ["block", "shops", "carpark", "park", "petrol", "warehouse", "homes", "yard", "shed", "forest", "rocks"]
const PENCIL_SHARE := 0.06


## Draws what `pick` is on the plot's frame f.
func _lay(jobs: Array, pick: String, f: Dictionary, l: float) -> void:
	match pick:
		"block": Kit.building(jobs, f, rng, false)
		"shops": Kit.building(jobs, f, rng, true)
		"carpark": Kit.car_park(jobs, f, rng)
		"park": Kit.park(jobs, f, rng)
		"petrol": Kit.petrol(jobs, f, rng)
		"containers": Kit2.containers(jobs, f, rng, _more)  # a row a step
		"warehouse": Kit4.warehouse(jobs, f, rng)
		"homes": Kit4.homes(jobs, f, rng)
		"garage": _garage(jobs, f, l)
		"tower": _tower(jobs, _square(f), false, l)
		"factory":
			g.towers.factory(f, _at(l), l + 900.0, rng, _later)
			Kit.shadow(jobs, Kit.rect(f, 6, 16, float(f["w"]) * 0.62, float(f["d"]) * 0.8), 45.0)
		"yard":
			Kit2.yard(jobs, f, rng)
			if More.YARDS and not Kit.old:
				Kit5.yard_more(jobs, f, rng)
		"shed": Kit4.shed(jobs, f, rng)
		"tanks":
			var bund := Kit.rect(f, 6, 10, float(f["w"]) - 6, float(f["d"]) - 8)
			Kit.fill(jobs, bund, Color(0.86, 0.85, 0.82, 0.5))
			Kit.hand(jobs, bund, rng, 1.4, 0.7)
			for tk: Array in g.towers.tanks(f, _at(l), l + 900.0, rng, _later):
				Kit.shadow(jobs, Ink.ring(tk[0], float(tk[1]), 18).slice(0, 18), float(tk[2]) * 0.7)
		"forest": Kit2.forest(jobs, f, rng)
		"rocks": Kit2.rocks(jobs, f, rng)
		"fields": Kit3.farmland(jobs, f, rng, false, _later)  # a field a step
		"farm": Kit3.farmland(jobs, f, rng, true, _later)
		"market", "burger", "fishing":
			var who: Array = []
			match pick:
				"market": Kit5.market(jobs, f, rng, who)
				"burger": Kit5.burger(jobs, f, rng, who)
				"fishing": Kit5.fishing(jobs, f, rng, who)
			with_it.append(func() -> void: _people(who, l))
		"hotel":
			var wave: Array = []
			Kit5.hotel(jobs, f, rng, wave)
			with_it.append(func() -> void: g.moving.flags(wave, l + 900.0))
		"church": Kit5.church(jobs, f, rng)
		"allotments": Kit5.allotments(jobs, f, rng)
		"pipeway": Kit5.pipe_way(jobs, f, rng)
		"sheep": Kit5.sheep(jobs, f, rng)
		"tractor":
			Kit5.ploughing(jobs, f, rng)
			with_it.append(func() -> void: g.moving.tractor(f, l + 900.0))


## Whether anything drawn from job `from` on reaches the road: every point that lies outside its own lot
## (frame f, a few px of slack) must keep clear of the road's edge and kerb. Shadows may fall across the
## road (they're shade, not things). The rule for every building, landmark and plot: nothing on the road.
func _spills(jobs: Array, from: int, f: Dictionary) -> bool:
	var o: Vector2 = f["o"]
	var u: Vector2 = f["u"]
	var n: Vector2 = f["n"]
	var w: float = f["w"]
	var dep: float = f["d"]
	for k in range(from, jobs.size()):
		var jb: Array = jobs[k]
		if String(jb[0]).ends_with("fill") and (jb[2] as Color).a <= 0.12 and (jb[2] as Color).get_luminance() < 0.3:
			continue  # a shadow
		for v in jb:
			var pts: PackedVector2Array
			if v is PackedVector2Array:
				pts = v
			elif v is Vector2:
				pts = PackedVector2Array([v])
			else:
				continue
			if jb[0] == "tex_poly" and v != jb[1]:
				continue  # (texture coordinates, not places)
			for q in pts:
				var lq := q - o
				var x := lq.dot(u)
				var y := lq.dot(n)
				if x >= -4.0 and x <= w + 4.0 and y >= -4.0 and y <= dep + 4.0:
					continue  # inside its own lot
				if not _clear(q, 1e9, KERB + 2.0):
					return true
	return false


## Queues `step` to run as a step of its own right after the step running now (kits call it from inside
## their own steps, so it always reaches the current list).
func _later(step: Callable) -> void:
	_more.append(step)


## A tall building: standing up for real where it would hide no road, else painted. Its shadow lies on the ground.
func _tower(jobs: Array, f: Dictionary, landmark: bool, l: float) -> void:
	if g.towers.build(f, _at(l), l + 900.0, landmark, rng, _later):
		Kit.shadow(jobs, Kit.rect(f, 2, 2, float(f["w"]) - 2, float(f["d"]) - 2), 170.0 if landmark else 130.0)
	else:
		Kit4.skyscraper(jobs, f, rng, landmark)


## A parking building and its shadow.
func _garage(jobs: Array, f: Dictionary, l: float) -> void:
	g.towers.garage(f, _at(l), l + 900.0, rng, _later)
	Kit.shadow(jobs, Kit.rect(f, 8, 6, float(f["w"]) - 8, float(f["d"]) - 6), 45.0)


## A square frame inside a plot's (a tower stands on a square-ish footprint, set back from the front).
func _square(f: Dictionary) -> Dictionary:
	var s := minf(float(f["w"]), float(f["d"])) * 0.86
	return Kit4.sub(f, (float(f["w"]) - s) * 0.5, 6.0, s, s)


## The next kind from a mix (see MIXES), skipping kinds `fits` rejects; `bump` counts it as used.
func _deck(mix: Dictionary, fits: Callable, plots_deck: bool) -> String:
	var n := mix_n if plots_deck else lm_n
	var last: Dictionary = mix_last if plots_deck else lm_last
	var weights := {}
	var total := 0.0
	for k in mix:
		var since := n - int(last.get(k, -100))
		var gap: int = mix[k][1]
		var wt := 0.0
		if since > gap and fits.call(k):
			wt = float(mix[k][0]) * minf(3.0, 1.0 + maxf(0.0, float(since - gap * 2)) / float(maxi(1, gap * 2)))
		weights[k] = wt
		total += wt
	if total <= 0.0:
		return ""
	var pick: String = ""
	var r := rng.randf() * total
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			pick = k
			break
	if plots_deck:
		mix_n += 1
		mix_last[pick] = mix_n
	else:
		lm_n += 1
		lm_last[pick] = lm_n
	return pick


## Something built at `poly`: the road generator won't lay road over it (with room for the road's width).
func _solid(poly: PackedVector2Array, l: float) -> void:
	var grown := Geometry2D.offset_polygon(poly, 125.0)
	if grown.is_empty():
		return
	var box := Rect2(grown[0][0], Vector2.ZERO)
	for q in grown[0]:
		box = box.expand(q)
	solid.append({"grown": grown[0], "poly": poly, "box": box, "len": l})


## A landmark for road lengths la..lb, if one is due: picked from the district's list, placed square to the
## road behind the plots on whichever side has room, drawn into its own picture.
func _landmark(la: float, lb: float, d: String) -> void:
	if d != "downtown":
		first_mark = ""
	var here := _kinds(LANDMARKS, MORE_LANDMARKS, d)
	if not here.has(owed):
		owed = ""
		owed_n = 0
	if lb < next_landmark and owed == "" or here.is_empty():
		return
	var kind := owed if owed != "" else _deck(here, func(_k: String) -> bool: return true, false)
	if force_landmark != "":
		kind = force_landmark  # (dev: always this one)
	if first_mark != "":
		kind = first_mark
	if kind == "":
		return
	next_landmark = lb + 10.0 if first_mark != "" else lb + (rng.randf_range(900.0, 1400.0) if force_landmark != "" else rng.randf_range(LANDMARK_GAP[0], LANDMARK_GAP[1]))
	var size: Vector2 = {"skyscraper": Vector2(rng.randf_range(110, 170), rng.randf_range(110, 170)), "crane": Vector2(rng.randf_range(70, 100), rng.randf_range(260, 340)),
		"football": Vector2(640, 470), "american": Vector2(660, 460), "cricket": Vector2(600, 520), "airport": Vector2(rng.randf_range(1500, 1700), 700), "railway": Vector2.ZERO,
		"fair": Vector2(500, 390), "buses": Vector2(rng.randf_range(350, 400), 230), "playground": Vector2(200, 180), "school": Vector2(400, 270), "turbines": Vector2(rng.randf_range(540, 600), 290), "goods": Vector2(rng.randf_range(410, 450), 190)}[kind]
	var mid := (la + lb) * 0.5
	var tries: Array = []
	for shift: float in ([0.0, -260.0, 260.0, -520.0, 520.0, -780.0, 780.0] if force_landmark != "" or first_mark != "" else [0.0, -260.0, 260.0]):
		for side: float in ([1.0, -1.0] if rng.randf() < 0.5 else [-1.0, 1.0]):
			tries.append([mid + shift, side])
	if kind in ["skyscraper", "fair", "turbines"]:  # on the side away from the camera first: there it can stand tall and hide nothing
		var up := Vector2.UP.rotated(g.YAW)
		var away := func(x: Array) -> float: return (_nrm(_at(float(x[0]))) * float(x[1])).dot(up)
		tries.sort_custom(func(x: Array, y: Array) -> bool: return away.call(x) > away.call(y))
	_landmark_try(tries, 0, kind, size, la, lb, d)


## One place to try for a landmark (a step each: a railway's try alone can take milliseconds); on failure
## the next try is the next step. Once it fits, drawing it is a step of its own too.
func _landmark_try(tries: Array, n: int, kind: String, size: Vector2, la: float, lb: float, d: String) -> void:
	if n >= tries.size():
		if owed_n < 6 and (SWITCH.has(kind) or kind == "railway" and More.TRAINS or kind == "airport" and More.PLANE):  # (one of the fuller road's, and no room for it here: beside the next piece, then)
			owed = kind
			owed_n += 1
		else:
			owed = ""
			owed_n = 0
		return
	var i := _at(float(tries[n][0]))
	var side: float = tries[n][1]
	var again := func(): _landmark_try(tries, n + 1, kind, size, la, lb, d)
	if kind == "railway":
		if not _railway(i, side, la, lb):
			_more.append(again)
		else:
			owed = ""
			owed_n = 0
		return
	var t := Vector2.from_angle(g._dir_at(i))
	var nv := _nrm(i) * side
	var cfg: Dictionary = DISTRICTS[d]
	var near: float = g.widths[i] * 0.5 + KERB + float(cfg["pavement"]) + 14.0  # right beside the road: you drive past it
	var back := kind in BACK
	if back:
		near += 172.0  # (behind the first row: nobody drives at the children's things)
	var o: Vector2 = g.road[i] + nv * near - t * size.x * 0.5
	var poly := PackedVector2Array([o, o + t * size.x, o + t * size.x + nv * size.y, o + nv * size.y])
	var front_ok := true
	for f in 9:  # its front, along the road: on the inside of a bend the road would run into it
		var q := poly[0].lerp(poly[1], f / 8.0)
		if not _clear(q, near, 6.0):
			front_ok = false
	if not front_ok or not _lot_free(poly, i, i) or not _ahead_free(poly):
		_more.append(again)
		return
	var k_big := 1.0  # how much of its full size the big wheel, and how high the turbines, may be here (they hide no road)
	if kind == "fair":
		k_big = minf(1.0, (g.towers.room(Ink._ob(o + t * size.x * 0.5 + nv * size.y * 0.78, Vector2.RIGHT, 110.0, 20.0), i - 160, i + 160) - 6.0) / 226.0)
	elif kind == "turbines":
		k_big = minf(150.0, g.towers.room(poly, i - 160, i + 160) - 66.0)
	if kind == "fair" and k_big < 0.62 or kind == "turbines" and k_big < 104.0:
		_more.append(again)
		return
	var l: float = g.lens[i]
	var box := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		box = box.expand(q)
	owed = ""
	owed_n = 0
	if kind == first_mark:
		first_mark = ""
		next_landmark = l + rng.randf_range(LANDMARK_GAP[0], LANDMARK_GAP[1])
	plots.append({"poly": poly, "box": box, "side": side, "a": l, "b": l + size.length(), "district": d})
	taken.append([box, l + size.length()])
	_solid(poly, l + size.length())
	var lj: Array = []
	var pc := {"jobs": lj, "end_len": l + size.length() + 600.0}
	_more.append(func():
		var f := Kit.frame(poly)
		var ground := {}
		match kind:
			"skyscraper": _tower(lj, f, true, l)
			"crane":
				var cw: float = f["w"]
				var cd: float = f["d"]
				if g.towers.crane(f, _at(l), l + size.length() + 900.0, rng, _later):
					for y: float in [cd * 0.24, cd * 0.48]:  # its rails
						Kit.line(lj, Kit.at(f, 0, y), Kit.at(f, cw, y), rng, 1.4, 0.6)
					Kit.shadow(lj, Kit.rect(f, cw * 0.5 - 7, cd * 0.06, cw * 0.5 + 7, cd * 0.96), 80.0)
				else:
					Kit2.crane(lj, f, rng)
			"airport":
				var was := rng.state
				var y: float = [0.86, 0.1, 0.88][rng.randi() % 3] * float(f["d"])  # (its layout is the first thing drawn there: Kit4.airport. Of two runways the nearer one)
				rng.state = was
				Kit4.airport(lj, f, rng)
				with_it.append(func() -> void: g.moving.landing(Kit.at(f, 120.0, y), Kit.at(f, float(f["w"]) - 60.0, y), l, l + size.length() + 900.0))
			"fair", "buses", "playground", "school", "turbines", "goods": _new_mark(lj, kind, f, l, size, k_big)
			_: ground = Kit4.stadium_ground(lj, f, rng, kind)
		if kind not in ["skyscraper", "crane"] and _spills(lj, 0, f):
			lj.clear()  # (something of it reached the road: better none than one on the road)
			with_it.clear()
			ground = {}
		elif kind != "crane" and not back:
			_red_edge(lj, l - size.x * 0.5 - 12.0, l + size.x * 0.5 + 12.0, side)
		_all_with_it()
		if not ground.is_empty():  # a stadium: its bowl stands up round the pitch
			Kit.shadow(lj, Kit2._round_rect(ground["c"], f["u"], f["n"], ground["bw"], ground["bh"], ground["rad"]), float(ground["h"]))
			for gf: Dictionary in ground["garages"]:
				_garage(lj, gf, l)
			g.towers.stadium(f, ground, l + size.length() + 900.0, rng, _later)
		_more.append(func(): _finish(pc)))


const BACK := ["playground", "school"]  # landmarks behind the first row


## The fuller open road's own (street_kit5.gd), with what moves on them (roadside_life.gd).
func _new_mark(lj: Array, kind: String, f: Dictionary, l: float, size: Vector2, k_big: float) -> void:
	var who: Array = []
	var wave: Array = []
	var end_len := l + size.length() + 900.0
	match kind:
		"fair":
			var at: Dictionary = Kit5.fair(lj, f, rng, who, wave)
			with_it.append(func() -> void:
				g.moving.wheel(at["wheel"], k_big, end_len)
				g.moving.flying_chairs(at["chairs"], end_len))
		"buses": Kit5.buses(lj, f, rng, who)
		"playground": Kit5.playground(lj, f, rng)
		"school": Kit5.school(lj, f, rng, wave)
		"goods": Kit5.goods(lj, f, rng, Kit4.track)
		"turbines":
			Kit3.farmland(lj, f, rng, false, _later)
			for e: Array in [[0.17, 0.62], [0.5, 0.34], [0.83, 0.66]]:
				var p := Kit.at(f, float(f["w"]) * float(e[0]), float(f["d"]) * float(e[1]))
				with_it.append(func() -> void: _more.append(func() -> void:
					lj.append(["disc", p, 15.0, Color(0.86, 0.84, 0.78, 0.9)])
					Kit.shadow(lj, Ink._ob(p, Vector2.RIGHT, 4.0, 4.0), k_big * 0.8)
					Kit.shine(p, k_big + 4.0, Color(1.0, 0.2, 0.14), 40.0, "blink")
					g.moving.turbine(p, k_big, end_len)))
	with_it.append(func() -> void:
		_people(who, l + size.x * 0.5)
		g.moving.flags(wave, end_len))


var with_it: Array = []  # what lives on the lot being laid (people, flags, what moves): it comes only if the lot stays


func _all_with_it() -> void:
	for step: Callable in with_it:
		step.call()
	with_it.clear()


## A railway beside the road for a stretch, further out than the plots: two rails on sleepers, broken where
## it would run into the road, a plot or a landmark. Its own picture.
const TRACK_CLEAR := 44.0  # half the width of ground a double line takes


## A railway run made fit to lay track on: smoothed (an offset of a tight road bend has kinks), then any
## point where it would turn back on itself dropped (on the inside of a hairpin the offset folds over).
func _ease_run(run: PackedVector2Array) -> PackedVector2Array:
	var pts := run
	for pass_n in 3:
		if pts.size() < 3:
			return pts
		var sm := PackedVector2Array([pts[0]])
		for k in range(1, pts.size() - 1):
			sm.append((pts[k - 1] + pts[k] * 2.0 + pts[k + 1]) * 0.25)
		sm.append(pts[pts.size() - 1])
		pts = sm
	var out := PackedVector2Array([pts[0]])
	for k in range(1, pts.size()):
		var q := pts[k]
		if out.size() >= 2:
			var d0 := out[out.size() - 1] - out[out.size() - 2]
			var d1 := q - out[out.size() - 1]
			if d1.length() < 2.0 or d0.normalized().dot(d1.normalized()) < 0.8:
				continue  # (folds back or turns too sharply for a train)
		out.append(q)
	return out


func _railway(i: int, side: float, la: float, lb: float) -> bool:
	var a := _at(la - 1600.0)  # (a piece alone is ~65 points: too short for a line that needs 30 and room to run on)
	var b := _at(lb + 400.0)
	var road: PackedVector2Array = g.road
	var lj: Array = []
	var runs: Array = []
	var cur := PackedVector2Array()
	for k in range(a, b + 1, 2):
		var off: float = g.widths[k] * 0.5 + 200.0  # (close enough to see the trains and the station from the road)
		var q: Vector2 = road[k] + _nrm(k) * side * off
		var ok := _clear(q, off, 40.0) and not _kept(q) and q.distance_to(road[road.size() - 1] + Vector2.from_angle(g.road_dir) * 300.0) > 380.0
		# only beside a gently turning road: on a tight bend the line, 200 out, and the station's loops further
		# out still, folded over themselves and the trains went with them
		if ok and absf(wrapf(g._dir_at(mini(k + 20, road.size() - 1)) - g._dir_at(maxi(k - 20, 0)), -PI, PI)) > 0.7:  # (radius under ~460)
			ok = false
		for sr in sides:  # no level crossings: the line keeps off the side roads
			if ok and (sr["box"] as Rect2).grow(float(sr["w"]) * 0.5 + TRACK_CLEAR).has_point(q):
				ok = false
		if ok:
			var nk := _nrm(k) * TRACK_CLEAR
			for pl in plots:  # the centre and both edges of the tracks' ground
				if not (pl["box"] as Rect2).grow(TRACK_CLEAR).has_point(q):
					continue
				if Geometry2D.is_point_in_polygon(q, pl["poly"]) or Geometry2D.is_point_in_polygon(q + nk, pl["poly"]) or Geometry2D.is_point_in_polygon(q - nk, pl["poly"]):
					ok = false
					break
		if ok:
			cur.append(q)
		elif cur.size() > 1:
			runs.append(cur)
			cur = PackedVector2Array()
		else:
			cur = PackedVector2Array()
	if cur.size() > 1:
		runs.append(cur)
	var total := 0
	var bands: Array = []  # (added to plots after the station is placed: it stands beside the line)
	for ri in runs.size():
		runs[ri] = _ease_run(runs[ri])
	# a real line doesn't stop in a field: each end bends away from the road and runs on out of sight; a
	# run with no room for that isn't laid at all
	var away := _nrm(i) * side
	var kept: Array = []
	for run: PackedVector2Array in runs:
		if run.size() < 30:
			continue
		var head := _run_on(run, away, true)
		var tail := _run_on(run, away, false)
		if head.is_empty() or tail.is_empty():
			continue
		head.reverse()
		kept.append(head + run + tail)
	runs = kept
	for run: PackedVector2Array in runs:
		if run.size() < 30:
			continue
		total += run.size()
		g.moving.rail(run, _nrm(i) * side, g.lens[b] + 600.0)
		Kit4.rail_line(lj, run, _nrm(i) * side, rng)  # double broad-gauge track with overhead masts
		var ends: Array = Kit4.depot(lj, run, _nrm(i) * side, true, rng) + Kit4.depot(lj, run, _nrm(i) * side, false, rng)
		for foot: PackedVector2Array in ends:  # an engine shed at each end: the line stops somewhere real
			var fb := Rect2(foot[0], Vector2.ZERO)
			for q in foot:
				fb = fb.expand(q)
			bands.append({"poly": foot, "box": fb, "side": side, "a": la, "b": lb + 800.0, "district": "railway"})
		for k in range(0, run.size() - 1, 20):  # the tracks' ground is taken: nothing is built on it, no line crosses it
			var ch := run.slice(k, mini(k + 21, run.size()))
			var e0 := Kit4.shifted(ch, _nrm(i) * side, -TRACK_CLEAR)
			var e1 := Kit4.shifted(ch, _nrm(i) * side, TRACK_CLEAR)
			e1.reverse()
			var band := e0 + e1
			var bb := Rect2(band[0], Vector2.ZERO)
			for q in band:
				bb = bb.expand(q)
			bands.append({"poly": band, "box": bb, "side": side, "a": la, "b": lb + 800.0, "district": "railway"})
	if total < 30:
		return false
	var longest: PackedVector2Array = PackedVector2Array()
	for run: PackedVector2Array in runs:
		if run.size() > longest.size():
			longest = run
	if longest.size() >= 84 and (rng.randf() < 0.65 or force_feature == "station"):  # a station on the longest stretch, if its ground is free
		var m := longest.size() / 2
		var part := longest.slice(m - 40, m + 40)
		var near := road[0]
		for k in range(0, road.size(), 3):
			if road[k].distance_squared_to(part[40]) < near.distance_squared_to(part[40]):
				near = road[k]
		var out := (part[40] - near).normalized()
		var e0 := Kit4.shifted(part, out, 10.0)
		var e1 := Kit4.shifted(part, out, 300.0)
		e1.reverse()
		var area := e0 + e1
		var box := Rect2(area[0], Vector2.ZERO)
		for q in area:
			box = box.expand(q)
		var free := true
		for pl in plots:
			if (pl["box"] as Rect2).intersects(box) and not Geometry2D.intersect_polygons(area, pl["poly"]).is_empty():
				free = false
				break
		for q in area:
			if not _clear(q, q.distance_to(near), 30.0):
				free = false
				break
		if free:
			Kit4.station(lj, part, out, rng)
			plots.append({"poly": area, "box": box, "side": side, "a": la, "b": lb + 800.0, "district": "station"})
	plots.append_array(bands)
	for bd in bands:  # and the road still to come keeps off the line, its ends and sheds (it used to run up to them)
		_solid(bd["poly"], g.lens[b] + 3000.0)
	var pc := {"jobs": lj, "end_len": g.lens[b] + 600.0}
	_more.append(func(): _finish(pc))
	return true


## The track carried on past one end of a run (`at_start`: the first end) for about 1100 px, turning away
## from the road onto `away` (and so out of the camera's view); empty if something is in the way first.
func _run_on(run: PackedVector2Array, away: Vector2, at_start: bool) -> PackedVector2Array:
	var n := run.size()
	var p := run[0] if at_start else run[n - 1]
	var d := (run[0] - run[4]).normalized() if at_start else (run[n - 1] - run[n - 5]).normalized()
	var out := PackedVector2Array()
	var go := 0.0
	while go < 1100.0:
		var want := d.slerp(away, clampf(go / 500.0, 0.0, 1.0) * 0.85)  # (eases round: a train can't turn sharply)
		p += want.normalized() * 16.0
		go += 16.0
		if not _clear(p, 1e9, 70.0) or _kept(p):
			return PackedVector2Array()
		for pl in plots:
			if (pl["box"] as Rect2).grow(TRACK_CLEAR).has_point(p) and Geometry2D.is_point_in_polygon(p, pl["poly"]):
				return PackedVector2Array()
		out.append(p)
	return out


## Which side of the page the sea is on (+1 right, -1 left), for the docks chapter around road length l (picked
## once per chapter).
var sea_sides := {}
const QUAY := 200.0  # port land between the kerb and the water's edge (containers, warehouses), at the road's furthest point
const SEA_FAR := 700.0  # how far out the sea reaches from the waterfront
const SHIPS_MAX := 2  # ships in one docks chapter (moored or at anchor)
var quayed := {}  # docks chapters whose beginning has its wall
var ships_in := {}  # chapter start -> ships so far


const BAY := 700.0  # the coast curves in over this much road where the docks start, and out where they end


func _chapter_start(l: float) -> float:
	var start := -INF
	for ch in chapters:
		if float(ch[0]) <= l:
			start = float(ch[0])
	return start


func _chapter_before(l: float) -> String:
	var prev := ""
	var cur := ""
	for ch in chapters:
		if float(ch[0]) <= l:
			prev = cur
			cur = ch[1]
	return prev


func sea_side(l: float) -> float:
	var start := _chapter_start(l)
	if district_at(l) != "docks":  # the bit after the docks: the docks' own side
		start = _chapter_start(start - 1.0)
	if not sea_sides.has(start):
		sea_sides[start] = 1.0 if rng.randf() < 0.5 else -1.0
	return sea_sides[start]


## The sea along the docks for road lengths la..lb: the water beyond the waterfront on the sea side. The
## waterfront runs alongside the road at a fixed distance (kerb plus the port land, QUAY); the water is the
## ring between that line and SEA_FAR beyond it, cut round every road (made by thickening the road's
## centre line, so curves stay smooth and bends never fold it), keeping only the side the sea is on. At
## the ends of the docks its rounded ends close it off, so the sea curves in and out by itself. Ships,
## cranes, piers and boats follow as a step of their own; it all goes in its own picture; plots keep off it.
func _sea(la: float, lb: float, fade: float, side_override := 0.0, ready := false) -> void:
	# fade < 0: the first piece after the docks. The docks' last piece couldn't know it was the last (a
	# district is only known when the road reaches its page edge), so it was cut square; this piece's
	# water carries on from there and ends rounded, so the coast curves away instead of stopping on a line
	var a := _at(la)
	var b := _at(lb)
	if b - a < 4:
		return
	var side := side_override if side_override != 0.0 else sea_side((la + lb) * 0.5)
	var road: PackedVector2Array = g.road
	var n := road.size()
	var hw := 0.0
	for k in range(a, b + 1):
		hw = maxf(hw, float(g.widths[k]) * 0.5)
	var front := hw + KERB + QUAY  # the waterfront, from the road's centre line
	var own := PackedVector2Array()
	for k in range(maxi(0, a - 2), mini(n, b + 3), 2):
		own.append(road[k])
	if not ready:  # (two steps of it: together they were 6 to 11 ms)
		_land_again(own, front, lb)
		_more.append(func() -> void: _sea(la, lb, fade, side, true))
		return
	# (round: the default is square ends and corners, so where the docks begin the water stopped on a line)
	var outer := Geometry2D.offset_polyline(own, front + SEA_FAR, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
	if fade < 0.0:  # closing off: the water narrows along this piece to the waterfront at its end (the coast
		# curving in), and never reaches past it (where the road may go next)
		var taper := PackedVector2Array()
		var back := PackedVector2Array()
		for q in own.size():
			var k := clampi(a + (b - a) * q / maxi(1, own.size() - 1), 0, n - 1)
			var t := float(q) / maxf(1.0, own.size() - 1.0)
			var nv := _nrm(k) * side
			taper.append(own[q] + nv * (front + 8.0 + SEA_FAR * (1.0 - smoothstep(0.0, 1.0, t))))
			back.append(own[q] + nv * (front - 4.0))
		back.reverse()
		taper.append_array(back)
		if Geometry2D.is_polygon_clockwise(taper):
			taper.reverse()  # (the outline the cuts below expect: not a hole)
		outer.assign([taper] if not Geometry2D.triangulate_polygon(taper).is_empty() else [])
		if planned:  # (the piece after a station is too short to narrow along: a round end, as wide as the sea)
			var cap := PackedVector2Array()
			for q in 40:
				var w := TAU * q / 40.0
				cap.append(road[a] + _nrm(a) * side * (front + SEA_FAR * 0.5) + Vector2.from_angle(w) * SEA_FAR * 0.5 * (1.0 + 0.04 * sin(w * 3.0 + a) + 0.025 * sin(w * 7.0)))
			outer.assign([cap])
	var reach_box := Rect2(own[0], Vector2.ZERO)
	for q in own:
		reach_box = reach_box.expand(q)
	var late := PackedVector2Array()  # the stretch before, whose water is filled up from here (below)
	if (planned or More.SEA_WHOLE) and fade >= 0.0:
		for k in range(maxi(0, a - 150), a + 1, 2):
			if district_at(g.lens[k]) == "docks":
				late.append(road[k])
				if More.SEA_WHOLE:  # (the road and the plots there are kept clear as well: water lay on the quay beside a bend)
					reach_box = reach_box.expand(road[k])
	reach_box = reach_box.grow(front * 2.0 + SEA_FAR + 100.0)
	var inner: Array = []  # every stretch of road near enough to matter (all of it was slow: 7-9 ms a piece)
	var run := PackedVector2Array()
	for k in range(0, n, 3):
		if reach_box.has_point(road[k]):
			run.append(road[k])
		else:
			if run.size() > 1:
				inner += Geometry2D.offset_polyline(run, front)
			run = PackedVector2Array()
	if run.size() > 1:
		inner += Geometry2D.offset_polyline(run, front)
	for sr in sides:  # and round the side roads (with room for a quay at their ends)
		inner += Geometry2D.offset_polyline(sr["pts"], float(sr["w"]) * 0.5 + KERB + 60.0)
	if planned:  # (and a petrol station's empty paper, where it is written on)
		for st: Dictionary in g.stops.all:
			var sq := PackedVector2Array()
			for e: Vector2 in [Vector2(-330, 0), Vector2(330, 0), Vector2(330, 300), Vector2(-330, 300)]:
				sq.append(Vector2(st["c"]) + Vector2(st["u"]) * e.x - Vector2(st["back"]) * (float(st["half"]) + e.y))
			if Geometry2D.is_polygon_clockwise(sq):
				sq.reverse()
			inner.append(sq)
	var parts: Array = outer.filter(func(pl): return not Geometry2D.is_polygon_clockwise(pl))
	var span := reach_box
	for q in late:
		span = span.merge(Rect2(q, Vector2.ZERO).grow(front + SEA_FAR + 100.0))
	var cuts: Array = inner.filter(func(c: PackedVector2Array) -> bool:  # (not a hole in the road's band: inside a loop of road, not road itself; and
		return not Geometry2D.is_polygon_clockwise(c) and _box_of(c).intersects(span))  # not what is nowhere near: cut with every side road there is, the step was 7 to 11 ms)
	for c in cuts:
		var next: Array = []
		for pl in parts:
			next += _clip_whole(pl, c, 0)
		parts = next
	# each piece's water ends on a line square to the road at its far end; its start is not cut (the water
	# already there is taken off below instead), so neighbouring pieces meet exactly however the road bends.
	# Cut square at both ends, the pieces fanned apart on the outside of every bend (white wedges with straight
	# edges in the sea) and overlapped on the inside (water drawn twice, darker).
	var reach := front + SEA_FAR + 60.0
	var ends: Array = []
	if fade >= 0.0 and (district_at(g.lens[b] + 20.0) == "docks" or b >= g.road.size() - 2):  # (the docks go on: meet the next piece square)
		ends.append([b, 1.0])
	for en in ends:
		var k: int = en[0]
		var t := Vector2.from_angle(g._dir_at(k)) * float(en[1])  # pointing away from the piece
		var nv := _nrm(k)
		var keep_q := PackedVector2Array([road[k] - nv * reach, road[k] + nv * reach, road[k] + nv * reach - t * reach * 2.0, road[k] - nv * reach - t * reach * 2.0])
		var next: Array = []
		for pl in parts:
			next += Geometry2D.intersect_polygons(pl, keep_q)
		parts = next
	# (the rest in two more steps: all of it was a stop of 15 to 24 ms on the phone)
	_more.append(func() -> void: _sea_fill(la, lb, fade, side, front, reach_box, late, inner, cuts, parts))


## The sea's second step: what is really water beside this piece.
func _sea_fill(la: float, lb: float, fade: float, side: float, front: float, reach_box: Rect2, late: PackedVector2Array, inner: Array, cuts: Array, parts: Array) -> void:
	var a := _at(la)
	var b := _at(lb)
	var road: PackedVector2Array = g.road
	var n := road.size()
	if late.size() > 4:  # (beside a sharp bend that square cut takes water off the piece's beginning too, which nothing filled:
		var behind: Array = Geometry2D.offset_polyline(late, front + SEA_FAR, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT).filter(func(pl): return not Geometry2D.is_polygon_clockwise(pl))
		for c in cuts + parts:  # the stretch before gets its whole band)
			var next: Array = []
			for pl in behind:
				next += _clip_whole(pl, c, 0)
			behind = next
		var wet: Array = parts + plots.filter(func(p: Dictionary) -> bool: return p["district"] == "sea" and (p["box"] as Rect2).intersects(reach_box)).map(func(p: Dictionary) -> PackedVector2Array: return p["poly"])
		parts = parts + behind.filter(func(pl): return Kit3._area(pl) > 40000.0 or _between(pl, wet))  # (the slivers: stray ponds)
	var sea: Array = []
	for pl in parts:
		if Geometry2D.is_polygon_clockwise(pl) or Kit3._area(pl) < 3000.0:
			continue  # (holes, slivers)
		var votes := 0  # which side of the road it lies on: each corner votes by its nearest road point
		for vi in range(0, pl.size(), maxi(1, pl.size() / 24)):
			var q: Vector2 = pl[vi]
			var best := INF
			var bi := a
			for k in range(maxi(0, a - 130), mini(n, b + 11), 3):  # (back as far as its rounded start reaches)
				var dd := q.distance_squared_to(road[k])
				if dd < best:
					best = dd
					bi = k
			votes += 1 if (q - road[bi]).dot(_nrm(bi) * side) > 0.0 else -1
		var probe_in := false  # or plainly out from the road on the sea's side (on a sharp bend the corners' nearest
		# road points vote wrongly: that stretch's water was dropped, a white wedge in the sea)
		for k in range(a, b + 1, 3):
			if Geometry2D.is_point_in_polygon(road[k] + _nrm(k) * side * (front + SEA_FAR * 0.5), pl):
				probe_in = true
				break
		if votes > 0 or probe_in:
			sea.append(pl)
	_more.append(func() -> void: _sea_lay(la, lb, fade, side, front, reach_box, inner, sea))


## Its third: what is still open ground.
func _sea_lay(la: float, lb: float, fade: float, side: float, front: float, reach_box: Rect2, inner: Array, sea: Array) -> void:
	# minus the water already there (the pieces before) and anything already built (plots, landmarks, the
	# railway): each piece fills only what its band reaches that is still open ground
	var built: Array = []
	for old in plots:
		if (old["box"] as Rect2).intersects(reach_box):
			built.append(old.get("wharf", old.get("shore", old["poly"])))  # (a station in the port stands on a wharf: water all round that)
	_more.append(func() -> void: _sea_cut(built, sea, func(left: Array) -> void: _sea_put(la, lb, fade, side, front, inner, left)))


## Cuts each of `built` off the water, as many a step as there is time for, then hands on what is left.
func _sea_cut(built: Array, sea: Array, then: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	while not built.is_empty() and Time.get_ticks_usec() - t0 < STAND_US:
		var off: PackedVector2Array = built.pop_front()
		var next: Array = []
		for pl in sea:
			next += _clip_whole(pl, off, 0)
		sea = next
	if built.is_empty():
		_more.append(func() -> void: then.call(sea))
	else:
		_more.append(func() -> void: _sea_cut(built, sea, then))


## Its last: laid there, with its quay and what lies on it.
func _sea_put(la: float, lb: float, fade: float, side: float, front: float, inner: Array, sea: Array) -> void:
	var a := _at(la)
	var b := _at(lb)
	var road: PackedVector2Array = g.road
	sea = sea.filter(func(pl): return not Geometry2D.is_polygon_clockwise(pl) and Kit3._area(pl) >= 400.0)
	if sea.is_empty():
		return
	var coast := PackedVector2Array()  # the waterfront line itself, for the quay wall and the berths
	var outs: Array = []
	var runs: Array = []  # (in two, where a station's wharf stands out from it)
	var wharfs: Array = plots.filter(func(p: Dictionary) -> bool: return p.has("wharf")).map(func(p: Dictionary) -> PackedVector2Array: return p["wharf"])
	for k in range(a, b + 1, 2):
		var nv := _nrm(k) * side
		var q: Vector2 = road[k] + nv * front
		if wharfs.any(func(w: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(q, w)):
			if coast.size() > 2:
				runs.append([coast, outs])
			coast = PackedVector2Array()
			outs = []
		elif _clear(q, front, 4.0):
			coast.append(q)
			outs.append(nv)
	var lj: Array = []
	_more.append(func() -> void:
		for pl in sea:
			Kit3.water_quad(lj, pl))
	for pl in sea:
		var box := Rect2(pl[0], Vector2.ZERO)
		for q in pl:
			box = box.expand(q)
		plots.append({"poly": pl, "box": box, "side": side, "a": la, "b": lb + SEA_FAR, "district": "sea"})
		holes.append(box)
		taken.append([box, lb + SEA_FAR])
		_solid(pl, lb + SEA_FAR)  # the road still to be laid keeps out of the water
	var pc := {"jobs": lj, "end_len": lb + SEA_FAR + 600.0}
	if coast.size() > 2 and not (planned and fade < 0.0):
		runs.append([coast, outs])
	for run_: Array in runs:
		_more.append(func(): Kit3.quay_edge(lj, run_[0], run_[1], rng))
		_more.append(func(): _harbour(lj, run_[0], run_[1], sea, la))
	var first := _chapter_start(la)
	if planned and fade < 0.0:  # the quay goes on round where it ends
		var on := Vector2.from_angle(g._dir_at(a))  # (asked now: the road may have been shortened by then)
		_more.append(func(): _last_quay(lj, inner, road[a], on))
	elif planned and la > first + 600.0 and not quayed.has(first):  # and where it begins, once all the water there is in
		quayed[first] = true
		var s := _at(first)
		var off := -Vector2.from_angle(g._dir_at(s))
		_more.append(func(): _last_quay(lj, inner, road[s], off))
	_more.append(func(): _finish(pc))


func _box_of(pts: PackedVector2Array) -> Rect2:
	var box := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		box = box.expand(q)
	return box


## Whether pl is a gap between two of these waters: it runs along both for a good way.
func _between(pl: PackedVector2Array, wet: Array) -> bool:
	var beside := 0
	for wide: PackedVector2Array in Geometry2D.offset_polygon(pl, 4.0):
		if Geometry2D.is_polygon_clockwise(wide):
			continue
		for w: PackedVector2Array in wet:
			var touch := 0.0
			for bit: PackedVector2Array in Geometry2D.intersect_polygons(wide, w):
				touch += Kit3._area(bit)
			if touch > 600.0:  # (150 px of shore)
				beside += 1
	return beside >= 2


## Where the road `own` bends towards water that was laid before it was there, its quay (as wide as `front`) is land again:
## papered over and taken off that water's outline. (A blue wedge lay on the quay beside such a bend.)
func _land_again(own: PackedVector2Array, front: float, lb: float) -> void:
	var quay: Array = Geometry2D.offset_polyline(own, front, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT).filter(func(pl): return not Geometry2D.is_polygon_clockwise(pl))
	var jobs: Array = []
	var more: Array = []
	for old: Dictionary in plots:
		if old["district"] != "sea":
			continue
		var rest: Array = [old["poly"]]
		for q: PackedVector2Array in quay:
			for bit: PackedVector2Array in Geometry2D.intersect_polygons(old["poly"], q):
				if not Geometry2D.is_polygon_clockwise(bit) and Kit3._area(bit) > 30.0:
					var had := jobs.size()
					Kit3.water_quad(jobs, bit)  # (cut up as the water is, with the paper itself on it: its grain goes on)
					if jobs.size() > had:
						var uv := PackedVector2Array()
						for at: Vector2 in jobs[-1][1]:
							uv.append(at / g.paper.texture.get_size())
						jobs[-1][2] = uv
						jobs[-1].append(g.paper.texture)
			var next: Array = []
			for pl: PackedVector2Array in rest:
				next += _clip_whole(pl, q, 0)
			rest = next
		rest = rest.filter(func(pl): return not Geometry2D.is_polygon_clockwise(pl) and Kit3._area(pl) >= 400.0)
		if rest.is_empty():
			continue
		old["poly"] = rest[0]
		for k in range(1, rest.size()):
			var other := old.duplicate()
			other["poly"] = rest[k]
			more.append(other)
	plots.append_array(more)
	if not jobs.is_empty():
		var pc := {"jobs": jobs, "end_len": lb + SEA_FAR + 600.0}
		_more.append(func(): _finish(pc))


## `pl` minus `c`, never leaving a hole: where `c` lies wholly inside `pl` (a bit of road out in the water)
## the result would be an outline with a hole, and a hole can't be drawn (it was dropped, so the water
## covered that road). So `pl` is first cut in two across the hole, and each half is clipped instead.
func _clip_whole(pl: PackedVector2Array, c: PackedVector2Array, depth: int) -> Array:
	var res := Geometry2D.clip_polygons(pl, c)
	var hole := PackedVector2Array()
	for q in res:
		if Geometry2D.is_polygon_clockwise(q):
			hole = q
			break
	if hole.is_empty():
		return res
	if depth > 3:
		return res.filter(func(q): return not Geometry2D.is_polygon_clockwise(q))
	var box := Rect2(pl[0], Vector2.ZERO)
	for q in pl:
		box = box.expand(q)
	box = box.grow(10.0)
	var hc := Vector2.ZERO
	for q in hole:
		hc += q
	hc /= hole.size()
	var halves := [Rect2(box.position, Vector2(hc.x - box.position.x, box.size.y)), Rect2(Vector2(hc.x, box.position.y), Vector2(box.end.x - hc.x, box.size.y))]
	var out: Array = []
	for hr: Rect2 in halves:
		var quad := PackedVector2Array([hr.position, Vector2(hr.end.x, hr.position.y), hr.end, Vector2(hr.position.x, hr.end.y)])
		for half in Geometry2D.intersect_polygons(pl, quad):
			if not Geometry2D.is_polygon_clockwise(half):
				out += _clip_whole(half, c, depth + 1)
	return out


## The quay wall round the water where the port begins and where it ends, all that is left open there. Taken round all the water
## so far as one (round each piece's own outline it ran through the sea where two pieces meet). `beyond`: which way from `at` the
## port's own road, with the quay beside it, is not.
func _last_quay(lj: Array, land: Array, at: Vector2, beyond: Vector2) -> void:
	var one: Array = []
	for p: Dictionary in plots:
		if p["district"] != "sea":
			continue
		for q: PackedVector2Array in Geometry2D.offset_polygon(p["poly"], 7.0, Geometry2D.JOIN_ROUND):
			var grown := q
			var rest: Array = []
			for o: PackedVector2Array in one:
				var m := Geometry2D.merge_polygons(grown, o).filter(func(x: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(x))
				if m.size() == 1:
					grown = m[0]
				else:
					rest.append(o)
			rest.append(grown)
			one = rest
	var shut: Array = _boxed(plots.filter(func(p: Dictionary) -> bool: return p.has("wharf")).map(func(p: Dictionary) -> PackedVector2Array: return p["wharf"]))
	var dry := shut + _boxed(land)
	for big: PackedVector2Array in one:
		_more.append(func() -> void:  # (a water a step, and then a wall a step: all of it was a stop of 22 to 45 ms on the phone)
			for pl: PackedVector2Array in Geometry2D.offset_polygon(big, -7.0, Geometry2D.JOIN_ROUND):
				if not Geometry2D.is_polygon_clockwise(pl):
					_more.append(func() -> void: _quay_round(lj, pl, dry, shut, at, beyond, 0, PackedVector2Array(), [], [])))


## The wall along the shore of one water, where nothing is: round from corner `from`, as far as there is time for. `run`, `outs`: the
## wall it is in the middle of. `walls`: those found so far.
func _quay_round(lj: Array, pl: PackedVector2Array, dry: Array, shut: Array, at: Vector2, beyond: Vector2, from: int, run: PackedVector2Array, outs: Array, walls: Array) -> void:
	var t0 := Time.get_ticks_usec()
	for k in range(from, pl.size()):
		if Time.get_ticks_usec() - t0 > STAND_US:
			_more.append(func() -> void: _quay_round(lj, pl, dry, shut, at, beyond, k, run, outs, walls))
			return
		var a := pl[k]
		var b := pl[(k + 1) % pl.size()]
		var steps := maxi(1, int(a.distance_to(b) / 16.0))
		var out := (b - a).normalized().orthogonal()
		if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 2.0, pl):
			out = -out
		for e in steps:
			var q := a.lerp(b, float(e) / steps)
			if _open_shore(q, dry, at, beyond, shut):
				run.append(q)
				outs.append(out)
			else:
				if run.size() > 2:
					walls.append([run, outs])
				run = PackedVector2Array()
				outs = []
	if run.size() > 2:
		walls.append([run, outs])
	for w: Array in walls:
		_more.append(func() -> void: Kit3.quay_edge(lj, w[0], w[1], rng))


## Each with the box round it, and what is looked at beside it.
func _boxed(list: Array) -> Array:
	return list.map(func(p: PackedVector2Array) -> Array: return [p, _box_of(p).grow(11.0)])


## dry, shut: [outline, its box].
func _open_shore(p: Vector2, dry: Array, at: Vector2, beyond: Vector2, shut: Array) -> bool:
	var past := (p - at).dot(beyond)
	if past < -700.0 or p.distance_squared_to(at) > 1700.0 * 1700.0:
		return false
	for o: Array in dry if past < 0.0 else shut:
		if not (o[1] as Rect2).has_point(p):
			continue
		for e in 6:
			if Geometry2D.is_point_in_polygon(p + Vector2.from_angle(TAU * e / 6.0) * 10.0, o[0]):
				return false
	return true


## What's on the water: container ships alongside the quay with the cranes working them, piers with boats
## tied up between, a ship at anchor further out, small boats about (some under way).
func _harbour(lj: Array, edge: PackedVector2Array, outs: Array, sea: Array, la: float) -> void:
	var key := _chapter_start(la)  # ships are counted per docks chapter
	var used: Array = []  # what's on the water already (rects), so nothing overlaps
	for old: Dictionary in plots:
		if old.has("tug"):
			var tb := Rect2(old["tug"][0], Vector2.ZERO)
			for q: Vector2 in old["tug"]:
				tb = tb.expand(q)
			used.append(tb)
	var free := func(pts: Array) -> bool:
		var bb := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			bb = bb.expand(q)
		for u in used:
			if (u as Rect2).intersects(bb.grow(24.0)):
				return false
		used.append(bb)
		return true
	var k := rng.randi_range(4, 12)
	var piers := 0
	while k < edge.size() - 4:
		var e: Vector2 = edge[k]
		var out: Vector2 = outs[k]
		var along := (edge[mini(k + 3, edge.size() - 1)] - edge[maxi(0, k - 3)]).normalized()
		if along == Vector2.ZERO:
			k += 1
			continue
		if int(ships_in.get(key, 0)) < SHIPS_MAX and rng.randf() < 0.35:  # a ship alongside
			var L := rng.randf_range(300.0, 420.0)
			var B := L * rng.randf_range(0.14, 0.16)
			var c := e + out * (12.0 + B * 0.5) + along * L * 0.5
			var pts: Array = [c + along * L * 0.5 + out * B * 0.5, c + along * L * 0.5 - out * B * 0.5, c - along * L * 0.5 + out * B * 0.5, c - along * L * 0.5 - out * B * 0.5, c + out * B * 0.5]
			if Kit3.inside_all(pts, sea) and free.call(pts):
				Kit3.ship(lj, c, along if rng.randf() < 0.5 else -along, L, B, rng, e)
				for j in rng.randi_range(2, 3):
					Kit3.quay_crane(lj, e + along * L * (0.25 + j * 0.25) - out * 6.0, along, out, B + 34.0, rng)
				ships_in[key] = int(ships_in.get(key, 0)) + 1
				k += int(L / 16.0) + 8
				continue
		if piers < 1 and rng.randf() < 0.12:  # now and then a pier with a few boats
			var length := rng.randf_range(100.0, 170.0)
			var pts: Array = [e, e + out * length + along * 30.0, e + out * length - along * 30.0]
			if Kit3.inside_all([e + out * length, e + out * length * 0.5 + along * 26.0, e + out * length * 0.5 - along * 26.0], sea) and free.call(pts):
				for spot in Kit3.pier(lj, e, out, length, rng):
					if rng.randf() < 0.4:
						Kit3.boat(lj, spot[0] + (spot[0] - e - out * (spot[0] - e).dot(out)).normalized() * 6.0, out, rng, false)
				piers += 1
				k += 14
				continue
		k += 3
	_fishermen(lj, edge, outs, sea, la, free)
	g.moving.water(edge, outs, sea, used, la, g.lens[g.lens.size() - 1] + 300.0)
	var bb := Rect2(edge[0], Vector2.ZERO)
	for pl in sea:
		for q in pl:
			bb = bb.expand(q)
	for j in rng.randi_range(1, 3):  # a few small boats out on the water, some under way
		var c := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.end.y))
		var pts: Array = [c, c + Vector2(40, 0), c - Vector2(40, 0), c + Vector2(0, 40), c - Vector2(0, 40)]
		if Kit3.inside_all(pts, sea) and free.call(pts):
			Kit3.boat(lj, c, Vector2.from_angle(rng.randf() * TAU), rng, rng.randf() < 0.5)


## The fuller docks: a lighthouse on its breakwater, once in each, and fishing boats side by side at the quay.
func _fishermen(lj: Array, edge: PackedVector2Array, outs: Array, sea: Array, la: float, free: Callable) -> void:
	var key := _chapter_start(la)
	if More.LIGHTHOUSE and not lit_docks.has(key):
		for k in range(4, edge.size() - 4, 5):
			var out: Vector2 = outs[k]
			var long := rng.randf_range(118.0, 150.0)
			var end: Vector2 = edge[k] + out * long
			var v := out.orthogonal()
			if Kit3.inside_all([end + out * 40.0, end + v * 40.0, end - v * 40.0, end - out * 50.0 + v * 22.0, end - out * 50.0 - v * 22.0], sea) and g.towers.room(Ink._ob(end, Vector2.RIGHT, 14.0, 14.0), _at(la) - 60, _at(la) + 200) > Kit5.LIGHT_H + 26.0 \
					and free.call([edge[k] + v * 26.0, edge[k] - v * 26.0, end + out * 42.0 + v * 42.0, end + out * 42.0 - v * 42.0]):
				lit_docks[key] = true
				Kit5.lighthouse(lj, edge[k], out, long, rng)
				Kit.shine(end, Kit5.LIGHT_H + 9.0, Color(1.0, 0.86, 0.5), 170.0)
				break
	if More.FISHING:
		var k := rng.randi_range(3, 16)
		var left := rng.randi_range(2, 4)
		while k < edge.size() - 4 and left > 0:
			var along := (edge[k + 3] - edge[k - 3]).normalized()
			var c: Vector2 = edge[k] + Vector2(outs[k]) * 24.0
			var pts: Array = [c + along * 31.0, c - along * 31.0, c + Vector2(outs[k]) * 14.0]
			if along != Vector2.ZERO and Kit3.inside_all(pts, sea) and free.call(pts + [edge[k]]):
				Kit5.trawler(lj, c, along if rng.randf() < 0.7 else -along, rng)
				left -= 1
				k += 5
			k += 1


var lit_docks := {}  # docks chapters that have their lighthouse


## Crash barriers: a rail just off the road edge on posts. On the pass only round the outside of bends (where
## you'd go over); on the highway all along.
func _barrier(jobs: Array, a: int, b: int, side: float, all_along: bool) -> void:
	var road: PackedVector2Array = g.road
	var cur := PackedVector2Array()
	var posts := PackedVector2Array()
	for i in range(a, b + 1):
		var want := all_along and not _skipped(g.lens[i], g.lens[i])
		if not want and i > 0 and i < road.size() - 1:
			var bend := (road[i] - road[i - 1]).cross(road[i + 1] - road[i])  # + turns right
			want = absf(bend) > 3.0 and signf(bend) == -side  # the outside of the bend
		var q: Vector2 = road[i] + _nrm(i) * side * (g.widths[i] * 0.5 + 12.0)
		if want:
			cur.append(q)
			if i % 3 == 0:
				posts.append(q)
		elif cur.size() > 1:
			_rail(jobs, cur)
			cur = PackedVector2Array()
		else:
			cur = PackedVector2Array()
	if cur.size() > 1:
		_rail(jobs, cur)
	for q in posts:
		jobs.append(["disc", q + Kit.SUN * 3.0, 3.0, Color(0.12, 0.12, 0.16, 0.12)])


## A length of crash barrier standing on its posts: a steel band with an ink line above and below.
func _rail(jobs: Array, line: PackedVector2Array) -> void:
	var k := 0
	while k < line.size() - 1:
		var part := line.slice(k, mini(k + 9, line.size()))
		k += 8
		var a := part[0]
		var b := part[part.size() - 1]
		if a.distance_to(b) < 2.0:
			continue
		var out := (b - a).normalized().orthogonal() * 2.0
		Kit.stand(jobs, PackedVector2Array([a - out, b - out, b + out, a + out]), 11.0, func(pen) -> void:
			for j in range(0, part.size(), 3):
				pen.upright(part[j], 0.0, 9.0, 1.4, pen.across)
			var n := part.size()
			for j in n - 1:  # the band, upright
				pen.quad([part[j], part[j + 1], part[j + 1], part[j]], [4.5, 4.5, 11.0, 11.0], [Vector2(j * 0.03, 0.1), Vector2(j * 0.03 + 0.03, 0.1), Vector2(j * 0.03 + 0.03, 0.06), Vector2(j * 0.03, 0.06)], 10, Color(0.72, 0.78, 0.82), [0.35, 0.35, 0.1, 0.1])
			for e: Array in [[11.0, 1.3], [4.5, 1.0]]:
				pen.trace(part, [e[0]], e[1]))
		(jobs[-1] as Array).append("rail")  # (roadside.gd: it holds the car, and only scrapes it)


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
	_grid_fresh()
	var road: PackedVector2Array = g.road
	var reach := minf(own - 6.0, _grid_wmax * 0.5 + room)
	if reach <= 0.0:
		return true
	var c0 := Vector2i(floori((q.x - reach) / GRID), floori((q.y - reach) / GRID))
	var c1 := Vector2i(floori((q.x + reach) / GRID), floori((q.y + reach) / GRID))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var cell = _grid.get(Vector2i(cx, cy))
			if cell == null:
				continue
			for j: int in cell:
				var lim := minf(own - 6.0, float(g.widths[j]) * 0.5 + room)
				if q.distance_squared_to(road[j]) < lim * lim:
					return false
	return true


## Every other road point by grid cell, for _clear (it was a scan of the whole road, ~600 points, for each
## point tested: plot layout alone made thousands a step). Rebuilt when the road has grown or been trimmed.
const GRID := 128.0
var _grid := {}
var _grid_key := Vector2(-1, -1)
var _grid_wmax := 0.0


func _grid_fresh() -> void:
	var road: PackedVector2Array = g.road
	var key := Vector2(road.size(), g.lens[0] if road.size() > 0 else 0.0)
	if key == _grid_key:
		return
	_grid_key = key
	_grid.clear()
	_grid_wmax = 0.0
	for j in range(0, road.size(), 2):
		var c := Vector2i(floori(road[j].x / GRID), floori(road[j].y / GRID))
		if _grid.has(c):
			_grid[c].append(j)
		else:
			_grid[c] = [j]
		_grid_wmax = maxf(_grid_wmax, float(g.widths[j]))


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
		var kind := String(jb[0])
		var ok := false
		match kind:  # in ink and watercolour (brush.gd); anything else as it always was
			"line", "mark":
				if jb[0] == "line":
					Brush.line(c, jb[1], float(jb[2]), Color(PENCIL, float(jb[3])))
					ok = true
			"multi":
				Brush.strokes(c, jb[1], float(jb[2]), Color(PENCIL, float(jb[3])))
				ok = true
			"fade":
				var p: PackedVector2Array = jb[1]
				var fades := PackedFloat32Array()
				for k in p.size():
					fades.append(1.0 - smoothstep(0.55, 1.0, float(k) / (p.size() - 1)))
				Brush.line(c, p, float(jb[2]), Color(PENCIL, float(jb[3])), fades)
				ok = true
			"zebra":  # crossing bars, filled in
				var bars: PackedVector2Array = jb[1]
				for k in range(0, bars.size(), 4):
					var q := bars.slice(k, k + 4)
					Brush.wash(c, q, Color(0.3, 0.32, 0.38, 0.3))
					q.append(q[0])
					Brush.line(c, q, float(jb[2]), Color(PENCIL, float(jb[3])))
				ok = true
			"multi_c":
				Brush.strokes(c, jb[1], float(jb[2]), jb[3])
				ok = true
			"poly_c":
				Brush.line(c, jb[1], float(jb[2]), jb[3])
				ok = true
			"fill":
				Brush.wash(c, jb[1], jb[2])
				ok = true
			"shade":  # a plain soft shadow: its points, how dark at each, its triangles
				RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), jb[3], jb[1], jb[2])
				ok = true
			"disc":
				Brush.disc(c, jb[1], float(jb[2]), jb[3])
				ok = true
			"ring":
				Brush.ring(c, jb[1], float(jb[2]), float(jb[3]), jb[4])
				ok = true
		if not ok:
			_paint_pencil(c, [jb])


## The same in thin pencil, as everything was before 2026-12-13: what is left of the drawing unfinished.
func _paint_pencil(c: Node2D, jobs: Array) -> void:
	for jb in jobs:
		match String(jb[0]).trim_prefix("~"):
			"line":
				c.draw_polyline(jb[1], Color(PENCIL, float(jb[3])), float(jb[2]), true)
			"multi":
				if (jb[1] as PackedVector2Array).size() >= 2 and (jb[1] as PackedVector2Array).size() % 2 == 0:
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
				if (jb[1] as PackedVector2Array).size() >= 2 and (jb[1] as PackedVector2Array).size() % 2 == 0:  # (an empty list errors)
					c.draw_multiline(jb[1], jb[3], float(jb[2]))
			"poly_c":
				c.draw_polyline(jb[1], jb[3], float(jb[2]), true)
			"fill":
				Brush.fill(c, jb[1], jb[2])
			"disc":
				c.draw_circle(jb[1], float(jb[2]), jb[3], true, -1.0, false)
			"ring":
				c.draw_arc(jb[1], float(jb[2]), 0.0, TAU, 16, jb[4], float(jb[3]), true)
			"text_rot":  # writing turned to lie along something (runway numbers, yard numbers)
				var font: Font = g.ui_font()
				var txt := String(jb[3])
				var sz := int(jb[4])
				var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
				c.draw_set_transform(jb[1], float(jb[2]), Vector2.ONE)
				c.draw_string(font, Vector2(-tw * 0.5, sz * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, jb[5])
				c.draw_set_transform(Vector2.ZERO)
			"tex_poly":  # a polygon filled with a repeated tile (the sea; or the one given last)
				RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), jb[3], jb[1], PackedColorArray([Color.WHITE]), jb[2], PackedInt32Array(), PackedFloat32Array(), (jb[4] if jb.size() > 4 else Kit3.water_tex()).get_rid())
			"label":
				c.draw_string(g.ui_font(), Vector2(jb[1]) + Vector2(0, 22), String(jb[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(PENCIL, 0.4))
