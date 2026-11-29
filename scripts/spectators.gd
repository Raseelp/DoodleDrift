extends Node2D
## People watching (street world step 4): doodled crowds on the outside of the tightest corners, and a few
## people walking along downtown pavements. Drawn the way the start page's meet crowd is (the same careless
## pencil doodles, start_page.gd _doodle), turning like paper cut-outs to watch the car; when it slides past
## close in a drift they bounce and some throw their arms up. They are the only things on the street that
## move, so they are drawn each frame, in one batch, and only those near the car.

const StartPage = preload("res://scripts/start_page.gd")
const KINDS := ["stick", "blob", "cap", "hoodie", "stick", "hips", "cheer", "drink", "phone", "camera", "blob", "stick", "kid"]
const DOODLE := Color(0.2, 0.2, 0.25, 0.85)
const SEE := 650.0  # people this close to the car turn to watch it
const DRAW := 1100.0  # only people this close are drawn

var g: Node  # drift.gd
var rng := RandomNumberGenerator.new()
var people: Array = []  # {p, look, rate, segs, cheer, len, walk (px/s along the road, 0 = standing), side, off, jump}
var corner_done := 0
var drew := false


func setup(game: Node) -> void:
	g = game
	rng.randomize()
	z_index = 1


## After each new piece of road: a crowd at its tight corners, walkers on its downtown pavements.
func on_block(from: int) -> void:
	while corner_done < g.corners.size():
		var c: Dictionary = g.corners[corner_done]
		corner_done += 1
		if float(c["r"]) < 260.0 * float(g.road_k) and rng.randf() < 0.65:
			_crowd(c)
	var a: float = g.lens[from]
	var b: float = g.lens[g.lens.size() - 1]
	if g.street.district_at((a + b) * 0.5) == "downtown":
		for k in rng.randi_range(1, 3):
			_walker(rng.randf_range(a, b))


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


func _spot(l: float, side: float, off: float) -> Vector2:
	var i: int = clampi(int((l - g.lens[0]) / g.STEP), 0, g.lens.size() - 1)
	return g.road[i] + Vector2.from_angle(g._dir_at(i) + PI * 0.5) * side * (float(g.widths[i]) * 0.5 + off)


func update(delta: float) -> void:
	var car: Vector2 = g.pos
	var close := false
	var keep: Array = []
	var behind: float = g.lens[0]
	for p in people:
		if float(p["len"]) < behind:
			continue  # the road behind has gone: so have they
		keep.append(p)
		var at: Vector2 = p["p"]
		var d2 := at.distance_squared_to(car)
		if d2 > DRAW * DRAW:
			continue
		close = true
		if float(p["walk"]) != 0.0:  # walkers stroll along the pavement, turning back now and then
			p["len"] = float(p["len"]) + float(p["walk"]) * delta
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
		var near: bool = d2 < 280.0 * 280.0 and g.chain_on
		p["jump"] = float(p["jump"]) + delta * (11.0 if near else 0.0)
		p["hype"] = clampf(float(p.get("hype", 0.0)) + (delta * 3.0 if near else -delta * 1.2), 0.0, 1.0)
	people = keep
	if close or drew:
		queue_redraw()  # (once more after the last one leaves, to clear them)
	drew = close


func _draw() -> void:
	var car: Vector2 = g.pos
	var all := PackedVector2Array()
	for p in people:
		var at: Vector2 = p["p"]
		if at.distance_squared_to(car) > DRAW * DRAW:
			continue
		var c := cos(float(p["look"]))
		var fx := signf(c) * maxf(0.75, minf(1.0, absf(c) * 2.2)) if c != 0.0 else 1.0  # never thinner than this
		var hype := float(p.get("hype", 0.0))
		at += Vector2(0, -absf(sin(float(p["jump"]))) * 5.0 * hype)  # a little bounce
		var segs: PackedVector2Array = p["cheer"] if hype > 0.5 and (p["cheer"] as PackedVector2Array).size() > 0 else p["segs"]
		for v in segs:
			all.append(at + Vector2(v.x * fx, v.y))
	if all.size() > 1:
		draw_multiline(all, DOODLE, 1.2)
