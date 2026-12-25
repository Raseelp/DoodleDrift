extends Node2D
## The stations along the road of the checkpoint rush: where each is, its ground and its buildings (rush_sites.gd) given to
## the street to draw, the signs before it, and the smoke from its chimney.

const Sites = preload("res://scripts/rush_sites.gd")
const Kit = preload("res://scripts/street_kit.gd")
const Ink = preload("res://scripts/ink.gd")
const DrawNode = preload("res://scripts/draw_node.gd")
const FAR_SIGN := 850.0  # px before the pumps: the first sign (50 m)

var g: Node  # rush.gd
var all: Array = []
var named := {}  # place -> the names not used yet
var puffs: Array = []  # [place, height, age, odd]: a chimney's smoke
var had := false
var air: DrawNode


func setup(game: Node) -> void:
	g = game
	air = DrawNode.new()
	air.draw_fn = _draw_puffs
	g.world.add_child(air)


func name_for(place: String) -> String:
	var left: Array = named.get(place, [])
	if left.is_empty():
		left = (Sites.NAMES[place] as Array).duplicate()
		left.shuffle()
		named[place] = left
	return left.pop_back()


## The one that comes next ({} while none is laid).
func ahead() -> Dictionary:
	for st: Dictionary in all:
		if not st.get("done", false):
			return st
	return {}


## A stretch for one has just been laid: its ground is booked and its drawing queued with the street's (street.gd).
func add(st: Dictionary) -> void:
	st["name"] = name_for(st["place"])
	st["way"] = Vector2.from_angle(g._dir_at(int((float(st["at"]) - g.lens[0]) / g.STEP)))
	var site := Sites.new()
	st.merge(site.draw(st, g.rng.randi()), true)
	st["site"] = site
	all.append(st)
	g.depth.flats.append([st["c"], 540.0, float(st["end_len"])])
	if g.night != null:
		for l: Array in st["lights"]:
			g.night.lamp(l[0], l[1], (l[2] as Color) * 0.6, l[3], float(st["end_len"]), "sign" if l[4] == "sign" else "lamp")
		if g.WITH["notes"]:  # (and one lamp on the paper, to read by)
			for x: float in [-85.0, 85.0]:
				g.night.lamp(Vector2(st["c"]) - Vector2(st["back"]) * (float(st["half"]) + 118.0) + Vector2(st["u"]) * x, 0.0, Color(0.95, 0.83, 0.62), 185.0, float(st["end_len"]), "pool")
	var jobs: Array = st["jobs"]
	for k in 22:  # the dashes down its middle
		var p: Vector2 = Vector2(st["c"]) + Vector2(st["way"]) * (-470.0 + k * 44.0)
		Kit.line(jobs, p, p + Vector2(st["way"]) * 20.0, g.rng, 2.2, 0.6)
	if g.WITH["signs"]:
		_signs(st, jobs)
	g.street.pending_wonder = {"la": st["la"], "lb": st["lb"], "bands": [st["band"]], "end_len": st["end_len"], "red": false, "wharf": st.get("wharf", PackedVector2Array()), "tug": st.get("tug", PackedVector2Array()), "shore": _shore(st), "build": func(_layer: Node, _later: Callable) -> void: pass}
	_hand_over(jobs, st["end_len"])


## How far the sea keeps off it where the port begins beside it: a rounded coast, not the square of its ground.
static func _shore(st: Dictionary, along := 560.0, deep := 660.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var odd: float = float(st["at"]) * 0.01
	for k in 48:
		var a := TAU * k / 48.0
		var w := 1.0 + 0.035 * sin(a * 3.0 + odd) + 0.02 * sin(a * 7.0 + odd)
		out.append(Vector2(st["c"]) + Vector2(st["u"]) * cos(a) * along * w + Vector2(st["back"]) * sin(a) * (float(st["half"]) + deep) * w)
	if Geometry2D.is_polygon_clockwise(out):
		out.reverse()
	return out


## A sign a way before it, one at the way in, and an arrow on the road.
func _signs(st: Dictionary, jobs: Array) -> void:
	var way: Vector2 = st["way"]
	var back: Vector2 = st["back"]
	var along := Vector2.RIGHT.rotated(g.YAW)  # (across the screen: it is read from here, not from the car)
	var tint: Color = {"downtown": Color(0.22, 0.42, 0.72), "docks": Color(0.22, 0.42, 0.72), "highway": Color(0.2, 0.52, 0.38), "pass": Color(0.56, 0.38, 0.24), "suburb": Color(0.62, 0.3, 0.42)}.get(st["place"], Color(0.82, 0.5, 0.18))
	var half: float = st["half"]
	Sites.board(jobs, Vector2(st["c"]) - way * 408.0 + back * (half + 36.0), along, "", 1.0 if way.dot(along) > 0.0 else -1.0, tint)
	var o: Vector2 = Vector2(st["c"]) - way * 500.0 + back * half * 0.35
	var d := (way + back * 0.75).normalized()
	var s := d.orthogonal()
	var w := way.orthogonal()
	for q: PackedVector2Array in [PackedVector2Array([o - way * 62.0 - w * 5.0, o - w * 5.0, o + w * 5.0, o - way * 62.0 + w * 5.0]), PackedVector2Array([o - s * 5.0, o + d * 34.0 - s * 5.0, o + d * 34.0 + s * 5.0, o + s * 5.0]), PackedVector2Array([o + d * 32.0 - s * 15.0, o + d * 60.0, o + d * 32.0 + s * 15.0])]:
		jobs.append(["fill", q, Color(0.15, 0.15, 0.19, 0.62)])
	var i: int = int(st["i"]) - int(FAR_SIGN / g.STEP)
	if i < g.progress_i + 60:
		return
	var n := Vector2.from_angle(g._dir_at(i) + PI * 0.5)
	for e: float in [st["side"], -float(st["side"])]:
		var p: Vector2 = g.road[i] + n * e * (g.widths[i] * 0.5 + 38.0)
		if not _open(p) or not g.street._clear(p, 1e9, 24.0):
			continue
		var more: Array = []
		Sites.board(more, p, along, "%d M" % roundi(FAR_SIGN / 17.0), 1.0, tint)
		if g.night != null:
			g.night.lamp(p, 46.0, Color(0.8, 0.86, 1.0), 60.0, g.lens[i] + 900.0, "sign")
		_hand_over(more, g.lens[i] + 900.0)
		return


func _open(p: Vector2) -> bool:
	for pl: Dictionary in g.street.plots:
		if (pl["box"] as Rect2).grow(24.0).has_point(p) and Geometry2D.is_point_in_polygon(p, pl["poly"]):
			return false
	return not g.street.blocks(p, 10.0)


func _hand_over(jobs: Array, end_len: float) -> void:
	var piece := {"jobs": jobs, "tasks": [], "end_len": end_len, "booked": true}
	piece["tasks"].append(func() -> void: g.street._finish(piece))
	g.street.queue.append(piece)


## A station holds its drawing and its drawing holds the station: let go of by hand, or neither ever leaves the memory.
func _forget(st: Dictionary) -> void:
	st["site"].jobs = []
	st["site"].st = {}
	if st.has("notes"):
		st["notes"].st = {}
	st.clear()


func _exit_tree() -> void:
	for st: Dictionary in all:
		_forget(st)
	all.clear()


func step(delta: float) -> void:
	while all.size() > 1 and float(all[0]["lb"]) < g.lens[0] - 300.0:
		_forget(all.pop_front())
	for st: Dictionary in all:
		for s: Array in st["steam"]:
			if (s[0] as Vector2).distance_to(g.pos) < 900.0 and g.clock - float(st.get("puff", 0.0)) > 0.42:
				st["puff"] = g.clock
				puffs.append([s[0], s[1], 0.0, randf() * TAU])
	for p: Array in puffs:
		p[2] += delta
	puffs = puffs.filter(func(p: Array) -> bool: return p[2] < 3.2)
	if not puffs.is_empty() or had:
		had = not puffs.is_empty()
		air.queue_redraw()


func _draw_puffs(n: Node2D) -> void:
	var up := Vector2(0.0, -1.0).rotated(g.cam_rot) * 0.44
	for p: Array in puffs:
		var t: float = p[2] / 3.2
		var at: Vector2 = p[0] + up * (float(p[1]) + t * 70.0) + Vector2(sin(p[3] + t * 5.0) * 6.0 + t * 22.0, 0.0).rotated(g.cam_rot)
		var rad := 4.0 + t * 13.0
		var a := (1.0 - t) * smoothstep(0.0, 0.1, t)
		n.draw_circle(at, rad, Color(0.93, 0.93, 0.92, 0.6 * a))
		n.draw_arc(at, rad, p[3], p[3] + 4.6, 14, Color(0.2, 0.2, 0.25, 0.55 * a), 1.4, true)
