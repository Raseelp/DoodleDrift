extends Node2D
## People watching (street world step 4): doodled crowds on the outside of the tightest corners, and a few
## people walking along downtown pavements. Drawn the way the start page's meet crowd is (the same careless
## pencil doodles, start_page.gd _doodle), turning like paper cut-outs to watch the car; when it slides past
## close in a drift they bounce and some throw their arms up. They are the only things on the street that
## move, so they are drawn each frame, in one batch, and only those near the car.

const StartPage = preload("res://scripts/start_page.gd")
const KINDS := ["stick", "blob", "cap", "hoodie", "stick", "hips", "cheer", "drink", "phone", "camera", "blob", "stick", "kid"]
const Brush = preload("res://scripts/brush.gd")
const FpsMeter = preload("res://scripts/ui/fps_meter.gd")
const MadeAhead = preload("res://scripts/made_ahead.gd")
const SEE := 650.0  # people this close to the car turn to watch it
const DRAW := 1500.0  # only people this close are drawn (and only those on the page: as far as its corner reaches when the camera is drawn back)

var g: Node  # drift.gd
var rng := RandomNumberGenerator.new()
var people: Array = []  # {p, look, rate, segs, cheer, len, walk (px/s along the road, 0 = standing), side, off, jump}
var corner_done := 0
var drew := false
## Speed switch (docs/perf-60fps-plan.md): only the people near the car are looked at each frame, from a list made
## again when the car has gone a little way (every person in the city was gone through every frame: 1 to 2 ms on
## the phone). Far off they stand still until the car comes (none of it is on the screen then). False: the old way.
const NEAR_LIST := true
## Speed switch (docs/perf-60fps-plan.md): the people's strokes and colours are made into one set of triangles on another core
## (made_ahead.gd), and drawn in the frame after they are worked out. False: here, and draw_multiline, one item for the
## renderer per stroke.
const AHEAD := true
var ahead: MadeAhead
var cut_ := {}  # a figure's strokes as triangles, by its strokes, which way and how narrow it is (only the other core uses it)
var see_ := []  # [the car, the middle of the screen, half of it, how it is turned] as the work began
## Speed switch: the people worked out and drawn again every other frame, the time of both frames at once (they move
## with the page every frame all the same; their bounce, turning and walking go at 30 a second). False: every frame.
const HALF_RATE := true
var _waited := 0.0
var _skip := false
const REFRESH := 400.0  # px the car goes before the list is made again
var near: Array = []
var near_from := Vector2.INF
var near_count := -1
var near_src: Array = []  # (the list it was made from: the city swaps in a filtered one at times)
var near_dirty := false
var behind_: Node2D  # those behind a building or under a raised road: drawn before what stands, the rest over it
var had_behind := false
var turn_ := 0  # whose turn it is to be looked at (_sort_some)


func setup(game: Node) -> void:
	g = game
	rng.randomize()
	z_index = 1
	behind_ = Node2D.new()
	g.world.add_child(behind_)
	behind_.draw.connect(_draw_behind)
	if AHEAD:
		ahead = MadeAhead.new()
		add_child(ahead)


## After each new piece of road: a crowd at its tight corners, walkers on its downtown pavements.
func on_block(from: int) -> void:
	while corner_done < g.corners.size():
		var c: Dictionary = g.corners[corner_done]
		corner_done += 1
		if float(c["r"]) < 260.0 * float(g.road_k) and rng.randf() < 0.65:
			_crowd(c)
	var a: float = g.lens[from]
	var b: float = g.lens[g.lens.size() - 1]
	if g.street.district_at((a + b) * 0.5) in ["downtown", "suburb"]:
		for k in rng.randi_range(1, 3):
			_walker(rng.randf_range(a, b))


## Someone standing at p, for as long as the road's length l is there.
func stand_at(p: Vector2, l: float) -> void:
	var n := people.size()
	_add(l, 1.0, 0.0, 0.0)
	if people.size() > n:
		people[-1]["p"] = p


## The strip beside the road at length l where people can stand: from just off the edge to where the plots
## begin (on the pavement in town, on the verge out of it, behind the barrier where there is one).
func _strip(l: float) -> Vector2:
	var cfg: Dictionary = g.street.DISTRICTS[g.street.district_at(l)]
	var lo := 9.0 if cfg["kerb"] else 18.0
	var hi := float(g.street.KERB) + float(cfg["pavement"]) + 6.0 + float(cfg.get("setback", 0.0)) - 4.0
	if g.inks.kind_at(l) == "marked":  # the clipping box and its tyres are on the outside: stand behind them
		lo = maxf(lo, 36.0)
	return Vector2(lo, maxf(lo + 6.0, hi))


func _crowd(c: Dictionary) -> void:
	var l: float = c["len"]
	var out := -float(c["side"])  # the outside of the corner, where the car's tail swings
	var strip := _strip(l)
	for k in rng.randi_range(5, 12):
		var ll := l + rng.randf_range(-90.0, 90.0)
		var off := rng.randf_range(strip.x, strip.y)
		_add(ll, out, off, 0.0)


func _walker(l: float) -> void:
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var strip := _strip(l)
	_add(l, side, (strip.x + strip.y) * 0.5, rng.randf_range(16.0, 30.0) * (1.0 if rng.randf() < 0.5 else -1.0))


func _add(l: float, side: float, off: float, walk: float) -> void:
	if walk != 0.0 and _no_walk(l):
		return
	var p := _spot(l, side, off)
	for z in g.street.keep_clear:  # never on the start page's writing
		if (z as Rect2).grow(20.0).has_point(p):
			return
	if g.wonders.wet(p):  # nor in a big river, a lake or a canyon
		return
	var kind: String = KINDS[rng.randi() % KINDS.size()]
	people.append({"p": p, "look": rng.randf() * TAU, "rate": rng.randf_range(2.0, 4.5),
		"segs": StartPage._segments(StartPage._doodle(kind, rng)),
		"cheer": StartPage._segments(StartPage._doodle("cheer", rng)) if rng.randf() < 0.45 else PackedVector2Array(),
		"len": l, "walk": walk, "side": side, "off": off, "jump": rng.randf() * TAU})


## Whether the road at length l runs past a petrol station: hedges and the way in there, no pavement to walk on.
func _no_walk(l: float) -> bool:
	for sk: Array in g.street.no_walk:
		if l > float(sk[0]) - 20.0 and l < float(sk[1]) + 20.0:
			return true
	return false


## Which way along the road the nearer end of the petrol station's stretch at length l is.
func _way_out(l: float) -> float:
	for sk: Array in g.street.no_walk:
		if l > float(sk[0]) - 20.0 and l < float(sk[1]) + 20.0:
			return 1.0 if l > (float(sk[0]) + float(sk[1])) * 0.5 else -1.0
	return 1.0


func _spot(l: float, side: float, off: float) -> Vector2:
	var i: int = clampi(int((l - g.lens[0]) / g.STEP), 0, g.lens.size() - 1)
	return g.road[i] + Vector2.from_angle(g._dir_at(i) + PI * 0.5) * side * (float(g.widths[i]) * 0.5 + off)


func update(delta: float) -> void:
	if HALF_RATE:
		_waited += delta
		_skip = not _skip
		if _skip:
			if AHEAD and ahead.task_ != -1:
				ahead.join()
				_again()
			return
		delta = _waited
		_waited = 0.0
	if AHEAD:
		ahead.join()
	var car: Vector2 = g.pos
	var close := false
	var behind: float = g.lens[0]
	if not NEAR_LIST or near_dirty or people.size() != near_count or not is_same(people, near_src) or near_from.distance_squared_to(car) > REFRESH * REFRESH:
		_refresh_near(car, behind)
	_sort_some()
	var gone := false
	for p: Dictionary in (near if NEAR_LIST else people):
		if float(p["len"]) < behind:
			gone = true
			continue  # the road behind has gone: so have they
		var at: Vector2 = p["p"]
		var d2 := at.distance_squared_to(car)
		if d2 < 3000.0 and g.roadside.person(p):
			close = true
			p["down"] = true
			gone = true
			continue  # (hit: a doll now, roadside.gd)
		if p.has("to"):  # there and back again (mall_map.gd), near or far: the cars wait for them
			p["p"] = at.move_toward(p["to"], float(p["pace"]) * delta)
			if at.distance_squared_to(p["to"]) < 4.0:
				var to: Vector2 = p["to"]
				p["to"] = p["from"]
				p["from"] = to
		if d2 > DRAW * DRAW:
			continue
		close = true
		# a call as the car comes at them fast ("whoa!"), or slides past close in a drift ("wooow!"): g.say keeps it to one voice at a time
		if d2 < 130.0 * 130.0 and g.state == "play" and g.clock - float(p.get("said", -9.0)) > 8.0:
			var toward := (at - car).normalized().dot(Vector2.from_angle(g.vdir))  # (1: the car is heading straight at them)
			if g.cheered() and float(p.get("hype", 0.0)) > 0.6 and toward < 0.3:
				p["said"] = g.clock
				g.say("wow", at, 3.0)
			elif g.speed > 300.0 and toward > 0.7:
				p["said"] = g.clock
				g.say("whoa", at)
		if p.has("to"):
			var to: Vector2 = p["to"]
			p["look_in"] = float(p.get("look_in", rng.randf() * 0.25)) - delta
			if float(p["look_in"]) <= 0.0:  # (gone behind something?)
				p["look_in"] = 0.25
				p["hid"] = g._hides(p["p"])
			var face := (to - at).angle()
			p["look"] = float(p["look"]) + wrapf(face - float(p["look"]), -PI, PI) * (1.0 - exp(-delta * float(p["rate"])))
		elif float(p["walk"]) != 0.0:  # walkers stroll along the pavement, turning back now and then
			var on := float(p["len"]) + float(p["walk"]) * delta
			if not g.street.no_walk.is_empty() and _no_walk(on):
				if not _no_walk(float(p["len"])):
					p["walk"] = -float(p["walk"])
				else:  # (it came while they were there: out by the nearer end, not to and fro on the spot)
					p["walk"] = absf(float(p["walk"])) * _way_out(on)
					p["len"] = float(p["len"]) + float(p["walk"]) * delta
			else:
				p["len"] = on
				if rng.randf() < delta * 0.05:
					p["walk"] = -float(p["walk"])
			var np := _spot(float(p["len"]), float(p["side"]), float(p["off"]))
			var want := (np - at).angle() if d2 > SEE * SEE else (car - at).angle()
			p["p"] = np
			p["look"] = float(p["look"]) + wrapf(want - float(p["look"]), -PI, PI) * (1.0 - exp(-delta * float(p["rate"])))
		elif d2 < SEE * SEE:
			var want := (car - at).angle()
			p["look"] = float(p["look"]) + wrapf(want - float(p["look"]), -PI, PI) * (1.0 - exp(-delta * float(p["rate"])))
		# excited: the car sliding past close
		var near: bool = d2 < 280.0 * 280.0 and g.cheered()
		if not near and float(p.get("hype", 0.0)) <= 0.0:
			continue
		p["jump"] = float(p["jump"]) + delta * (11.0 if near else 0.0)
		p["hype"] = clampf(float(p.get("hype", 0.0)) + (delta * 3.0 if near else -delta * 1.2), 0.0, 1.0)
	near_dirty = gone
	if close or drew:
		if AHEAD:
			see_ = [car, g.cam.get_screen_center_position(), g.view / g.cam.zoom * 0.5, float(g.cam_rot)]
			ahead.start(_people_ahead)
			if gone:
				ahead.join()  # (one is hit: a doll from this frame on)
		if not AHEAD or ahead.task_ == -1:
			_again()  # (once more after the last one leaves, to clear them)
	drew = close


func _refresh_near(car: Vector2, behind: float) -> void:
	people = people.filter(func(p: Dictionary) -> bool: return float(p["len"]) >= behind and not p.get("down", false))
	var reach := (DRAW + REFRESH + 200.0) * (DRAW + REFRESH + 200.0)
	near = people.filter(func(p: Dictionary) -> bool: return p.has("to") or (p["p"] as Vector2).distance_squared_to(car) < reach)  # (those going there and back always: the cars wait for them)
	if cut_.size() > near.size() * 2 + 100:  # (a road without end: those left behind are not kept for ever)
		cut_.clear()
	near_from = car
	near_count = people.size()
	near_src = people
	near_dirty = false


func _again() -> void:
	queue_redraw()
	var any: bool = ahead.has_low() if AHEAD else near.any(func(p: Dictionary) -> bool: return p.get("low", false))
	if any or had_behind:
		behind_.queue_redraw()
	had_behind = any


## One of those on the page each time, in turn: who is behind a building or under a raised road? (They walk, the houses
## may come after them, and the camera sees past the houses' sides differently as it goes by.)
func _sort_some() -> void:
	if near.is_empty():
		return
	var depth: Node = g.depth
	var eye: Vector2 = depth.focus_now + Vector2(0.0, depth.eye_d * depth.pitch.x).rotated(g.cam_rot)
	for k in mini(20, near.size()):
		turn_ = (turn_ + 1) % near.size()
		var p: Dictionary = near[turn_]
		if not g.on_page(p["p"]):
			continue
		p["low"] = depth.covers(p["p"]) or _behind_house(p["p"], eye, depth.eye_d * depth.pitch.y)
		return


## Whether a building stands between p on the ground and the camera, `up` above the ground at `eye`.
func _behind_house(p: Vector2, eye: Vector2, up: float) -> bool:
	var far := maxf(1.0, eye.distance_to(p))
	var way := (eye - p) / far
	var mid := p + way * 200.0
	var side: Node = g.roadside
	var a := Vector2i(((mid - Vector2(220.0, 220.0)) / side.SQUARE).floor())
	var b := Vector2i(((mid + Vector2(220.0, 220.0)) / side.SQUARE).floor())
	var squares: Dictionary = side.squares
	for x in range(a.x, b.x + 1):  # (as roadside.gd _around, without a list of all that stands there)
		for y in range(a.y, b.y + 1):
			for it: Dictionary in squares.get(Vector2i(x, y), []):
				var h: float = it["h"]
				if h < 30.0:
					continue
				var to := p + way * minf(far, far * h / up)  # (as far as it is tall enough to be in the way)
				if not (it["box"] as Rect2).grow(1.0).intersects(Rect2(p, to - p).abs(), true) or it.has("tree") or it.has("gone"):
					continue
				var foot: PackedVector2Array = it["foot"]
				if Geometry2D.is_point_in_polygon(p, foot):
					return true
				for k in foot.size():
					if Geometry2D.segment_intersects_segment(p, to, foot[k], foot[(k + 1) % foot.size()]) != null:
						return true
	return false


## Whether anyone is watching within r of at (for the crowd's "ooh!").
func watching(at: Vector2, r: float) -> bool:
	for p in people:
		if (p["p"] as Vector2).distance_squared_to(at) < r * r and not p.get("down", false):
			return true
	return false


func _draw() -> void:
	FpsMeter.begin()
	if AHEAD:
		ahead.hand(self)
	else:
		_draw_people()
	FpsMeter.end("draw:crowd")


func _draw_behind() -> void:
	if AHEAD:
		ahead.hand_low(behind_)
	else:
		_draw_people(behind_, true)


func _draw_people(on: Node2D = self, low := false) -> void:
	var car: Vector2 = g.pos
	var list: Array = []
	var mid: Vector2 = g.cam.get_screen_center_position()  # (as drift.gd on_page, worked out once for all of them)
	var half: Vector2 = g.view / g.cam.zoom * 0.5
	var turn := Transform2D(-float(g.cam_rot), Vector2.ZERO)
	var up := Vector2(0, -5.0).rotated(g.cam_rot)
	for p: Dictionary in (near if NEAR_LIST else people):
		if p.get("down", false) or p.get("low", false) != low:
			continue
		var at: Vector2 = p["p"]
		if at.distance_squared_to(car) > DRAW * DRAW or p.get("hid", false):
			continue
		var d := turn * (at - mid)
		if absf(d.x) >= half.x + 170.0 or d.y <= -half.y - 260.0 or d.y >= half.y + 170.0:  # (off the page: need not be drawn)
			continue
		var c := cos(float(p["look"]))
		var fx := signf(c) * maxf(0.75, minf(1.0, absf(c) * 2.2)) if c != 0.0 else 1.0  # never thinner than this
		var hype := float(p.get("hype", 0.0))
		if hype > 0.0:
			at += up * absf(sin(float(p["jump"]))) * hype  # a little bounce
		var cheer: bool = hype > 0.5 and (p["cheer"] as PackedVector2Array).size() > 0
		list.append([at, fx, p["cheer"] if cheer else p["segs"], int(float(p["rate"]) * 100.0)])
	Brush.people(on, list, g.cam_rot)  # (upright, however the place is turned)


## The same on another core: the colours first, then all the strokes.
func _people_ahead(to: MadeAhead) -> void:
	var car: Vector2 = see_[0]
	var half: Vector2 = see_[2]
	var turn := Transform2D(-float(see_[3]), Vector2.ZERO)
	var right := Vector2.RIGHT.rotated(see_[3])
	var down := Vector2.DOWN.rotated(see_[3])
	var up := down * -5.0
	var lines := PackedVector2Array()
	var lines_low := PackedVector2Array()
	var shirt := Brush.dab()
	for p: Dictionary in (near if NEAR_LIST else people):
		if p.get("down", false):
			continue
		var at: Vector2 = p["p"]
		if at.distance_squared_to(car) > DRAW * DRAW or p.get("hid", false):
			continue
		var d := turn * (at - (see_[1] as Vector2))
		if absf(d.x) >= half.x + 170.0 or d.y <= -half.y - 260.0 or d.y >= half.y + 170.0:
			continue
		var c := cos(float(p["look"]))
		var fx := signf(c) * maxf(0.75, minf(1.0, absf(c) * 2.2)) if c != 0.0 else 1.0
		var hype := float(p.get("hype", 0.0))
		if hype > 0.0:
			at += up * absf(sin(float(p["jump"]))) * hype
		var segs: PackedVector2Array = p["cheer"] if hype > 0.5 and (p["cheer"] as PackedVector2Array).size() > 0 else p["segs"]
		var step := roundi(fx * 64.0)  # (a 64th of its width at most off)
		var cuts: Dictionary = cut_.get_or_add(segs, {})
		if not cuts.has(step):
			cuts[step] = Brush.line_quads(Transform2D(Vector2(step / 64.0, 0.0), Vector2.DOWN, Vector2.ZERO) * segs)
		var stand := Transform2D(right, down, at)
		var low: bool = p.get("low", false)
		to.add(stand * shirt, Brush.SHIRTS[int(float(p["rate"]) * 100.0) % Brush.SHIRTS.size()], low)
		if low:
			lines_low.append_array(stand * (cuts[step] as PackedVector2Array))
		else:
			lines.append_array(stand * (cuts[step] as PackedVector2Array))
	to.add(lines, Color(Brush.INK, 0.95))
	to.add(lines_low, Color(Brush.INK, 0.95), true)
