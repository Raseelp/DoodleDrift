extends RefCounted
## The road of the checkpoint rush: which place each stretch is in, what its bends are like, and when the next petrol
## station is due: when a clean drive from the last one takes as much of a tank as that stretch is meant to.

const Vehicles = preload("res://scripts/vehicles.gd")
const PLACES := ["downtown", "docks", "highway", "pass", "industrial", "suburb"]
## How wide the road is there, against the usual, and how often each kind of bend comes (block() below has the new ones;
## the others are drift.gd's).
const KINDS := {
	"downtown": {"w": 0.94, "b": {"square": 4.0, "zigzag": 3.0, "block": 2.4, "constant": 0.8, "esses": 0.6}},
	"docks": {"w": 0.74, "b": {"quay": 3.0, "constant": 2.4, "double_apex": 1.6, "switchback": 1.6, "square": 1.0}},
	"highway": {"w": 1.34, "b": {"long": 3.4, "sway": 2.6, "turnback": 2.4, "loop": 0.45, "constant": 1.6}},
	"pass": {"w": 0.96, "b": {"uturn": 4.2, "switchback": 1.4, "constant": 1.4, "loop": 0.5, "hairpin": 1.4}},
	"industrial": {"w": 1.04, "b": {"pad": 1.8, "constant": 2.0, "switchback": 2.0, "square": 1.4, "turnback": 1.2, "double_apex": 1.2}},
	"suburb": {"w": 0.92, "b": {"square": 2.4, "zigzag": 2.0, "block": 1.8, "switchback": 1.8, "hairpin": 1.4, "double_apex": 1.0, "constant": 0.8}},
}
## What can be passed on the way, for the little map (rush_stop.gd).
const SIGHTS := ["loop"]  # (the big bridge and the dam: drift.gd _sight_now)
const TWO_FROM := 44.0  # s: a stretch this long has two places, one after the other
const BEND := 0.6  # (how much of the car's most turn a clean drive uses; set by a test driver's own times)
const CAR := 17.0

var g: Node  # rush.gd
var r := RandomNumberGenerator.new()
var place := ""
var been: Array = []  # the places so far
var place_from := 0.0  # the clean drive's time where this one began (without a big sight in it)
var changed := -1  # the last stretch that had its second place
var dry := false  # no port now (getaway.gd)
var stretch := 0  # the stretch being laid
var par := PackedFloat32Array()  # s of a clean drive to each road point since the start (beside g.road)
var par_v := 0.0
var mine := 0.0  # s a clean drive of all that is laid takes in the car that is driven,
var usual := 0.0  # and in a middling one: by that the stations are set, the same way apart for every car
var mine_v := 0.0
var at0 := 0.0  # the road's length there
var par0 := 0.0  # at the last station laid
var ref: Dictionary = preload("res://scripts/vehicles.gd").handling("s14")  # the middling car
var ease_k := 0.0  # (rush.gd _squeeze_by)
var ease_long := 0.0
var waits := 0  # tries that found no room for the one that is due
var same := 0  # blocks of one kind running
var sights: Array = []  # [length, kind, where]
var pace := 240.0  # px/s a clean drive makes, about


func setup(game: Node) -> void:
	g = game
	r.randomize()
	place = _draw_place()
	been.append(place)


func _draw_place() -> String:
	if g.street != null and g.street.force != "":
		return g.street.force
	if been.is_empty() and g.WITH["in_town"]:
		return "downtown"
	var of: Array = PLACES
	if g.rival != null and g.rival.event_at(stretch) == "race":  # (six cars want a wide road)
		of = g.rival.WIDE
	elif dry:
		of = PLACES.filter(func(p: String) -> bool: return p != "docks")
	return g.street.next_of(been, r, of)


## From the station just laid on, the road is in the next place.
func next_place() -> void:
	stretch += 1
	_go_on()


func _go_on() -> void:
	place = _draw_place()
	been.append(place)
	place_from = par[par.size() - 1] if not par.is_empty() else 0.0
	g.street.chapters.append([g.lens[g.lens.size() - 1] - 8.0, place])


## Whether it is time for the second place of this stretch: about half way, and with enough of it left. (A race keeps its wide road.)
func change_due() -> bool:
	if not g.street.More.CHANGES or g.street.force != "" or changed == stretch or par.is_empty() or _due() < TWO_FROM or g.rival != null and g.rival.event_at(stretch) == "race":
		return false
	return par[par.size() - 1] - place_from >= _due() * 0.46 and _due() - _since() > 15.0


func change() -> void:
	changed = stretch
	_go_on()


func width() -> float:
	return clampf(150.0 - stretch * 2.6, 118.0, 150.0) * g.road_k * float(KINDS[place]["w"]) * (1.08 if stretch == 0 else 1.0)  # (a little room at first)


func hard() -> float:
	return clampf(stretch / 9.0, 0.0, 1.0)


func pick() -> String:
	var b: Dictionary = KINDS[place]["b"]
	var last: String = g.history[g.history.size() - 1] if not g.history.is_empty() else ""
	var total := 0.0
	for k: String in b:
		total += _weight(k, b[k], last)
	var at := r.randf() * total
	for k: String in b:
		at -= _weight(k, b[k], last)
		if at <= 0.0:
			return k
	return "constant"


func _weight(kind: String, w: float, last: String) -> float:
	if kind in SIGHTS and (stretch < 1 or _due() - _since() < 12.0 or not sights.is_empty() and float(sights[-1][0]) > g.lens[g.lens.size() - 1] - 9000.0):
		return 0.0  # (one big thing in a while, and never right before a station)
	if kind == "loop" and g.rival != null and (g.rival.event_at(stretch) != "" or not g.rival.cars.is_empty()):
		return 0.0  # (only your car is drawn up on its bridge)
	if kind == "zigzag" and stretch == 0 and g.history.size() < 2:
		return 0.0  # (not as the very first thing)
	return w * (0.3 if kind == last else 1.0)


## A bend of its own radius (drift.gd's are never tighter than R_MIN).
func _bend(side: float, rad: float, angle: float, kind: String) -> Array:
	var k := side / rad
	var ease_ := minf(rad * 0.35, angle * rad * 0.4)
	var arc := maxf(8.0, angle * rad - ease_)
	g.pending_corners.append({"side": side, "r": rad, "kind": kind, "at": ease_ + arc * 0.5})
	return [[ease_, 0.0, k], [arc, k, k], [ease_, k, 0.0]]


func _straight(a: float, b: float) -> Array:
	return [[r.randf_range(a, b) * lerpf(1.0, 0.82, hard()), 0.0, 0.0]]


## The blocks this mode has of its own ([] for one of drift.gd's).
func block(kind: String, side: float) -> Array:
	match kind:
		"square":  # a street corner: straight, round it, straight
			return _straight(140.0, 260.0) + _bend(side, lerpf(172.0, 146.0, hard()), r.randf_range(1.45, 1.62), kind) + _straight(60.0, 120.0)
		"zigzag":  # left and right at two corners close together
			var rad := lerpf(170.0, 146.0, hard())
			return _straight(140.0, 230.0) + _bend(side, rad, r.randf_range(1.35, 1.57), kind) + _straight(90.0, 190.0) + _bend(-side, rad, r.randf_range(1.35, 1.57), kind) + _straight(50.0, 90.0)
		"block":  # out round a block and back to the same street
			var rad := lerpf(168.0, 146.0, hard())
			return _straight(170.0, 260.0) + _bend(side, rad, 1.2, kind) + _straight(60.0, 120.0) + _bend(-side, rad, 1.5, kind) + _straight(120.0, 200.0) + _bend(-side, rad, 1.1, kind) + _straight(60.0, 100.0)
		"quay":  # along the water, and a tight one at its end
			return _straight(140.0, 270.0) + _bend(side, r.randf_range(176.0, 215.0), r.randf_range(1.5, 2.2), kind) + _straight(40.0, 90.0)
		"long":  # a motorway's bend
			return _straight(50.0, 120.0) + _bend(side, lerpf(340.0, 290.0, hard()) * r.randf_range(0.92, 1.1), r.randf_range(1.5, 2.4), kind)
		"turnback":  # a wide road's hairpin: right round
			return _straight(110.0, 200.0) + _bend(side, lerpf(228.0, 205.0, hard()) * r.randf_range(0.95, 1.12), r.randf_range(2.4, 2.85), kind) + _straight(50.0, 110.0)
		"sway":  # and another the other way straight after it
			var rad := r.randf_range(270.0, 350.0)
			return _bend(side, rad, r.randf_range(1.1, 1.6), kind) + _bend(-side, rad * r.randf_range(0.85, 1.1), r.randf_range(1.2, 1.8), kind) + _straight(40.0, 100.0)
		"uturn":  # up a mountain: right round, along, right round the other way
			var rad := lerpf(188.0, 160.0, hard())
			return _straight(150.0, 240.0) + _bend(side, rad, r.randf_range(2.3, 2.7), kind) + _straight(150.0, 300.0) + _bend(-side, rad, r.randf_range(2.3, 2.75), kind) + _straight(50.0, 90.0)
		"ease":
			return [[40.0, 0.0, ease_k], [ease_long, ease_k, ease_k], [40.0, ease_k, 0.0]]
		"station0", "station1":
			return _to_station(-2.35 if kind == "station0" else 0.2)
	return []


# ---------------------------------------------------------------- how long a clean drive takes

## After each piece: the time along it, from how fast this car can take each bit of it.
func laid(from: int, kind: String) -> void:
	var n: int = g.road.size()
	if par.is_empty():
		par.append(0.0)
	var a0 := par.size()
	var k := PackedFloat32Array()
	for i in range(a0, n):
		var lo := maxi(0, i - 5)
		var hi := mini(n - 1, i + 5)
		k.append(maxf(0.0001, absf(wrapf(g._dir_at(hi) - g._dir_at(lo), -PI, PI)) / maxf(8.0, (hi - lo) * 8.0)))
	var t := _drive(k, ref, par_v)
	par_v = t[t.size() - 1]
	for q in k.size():
		par.append(par[par.size() - 1] + t[q])
		usual += t[q]
	t = _drive(k, g.dry_hd(), mine_v)
	mine_v = t[t.size() - 1]
	for q in k.size():
		mine += t[q]
	if _since() > 4.0:
		pace = (g.lens[n - 1] - at0) / _since()
	if kind in ["bigbridge", "dam"]:
		place_from += par[n - 1] - par[mini(from, n - 1)]
	if kind in SIGHTS or kind in ["bigbridge", "dam"]:
		sights.append([g.lens[(from + n) / 2], kind, g.road[(from + n) / 2]])


## How long each step of a road that bends by `k` takes a car that can do `hd`, and how fast it is at the end.
func _drive(k: PackedFloat32Array, hd: Dictionary, v: float) -> PackedFloat32Array:
	var most := PackedFloat32Array()
	for x in k:
		most.append(minf(float(hd["SPEED"]) * 0.84, BEND * float(hd["FLOW_TURN"]) / x))
	for q in range(most.size() - 2, -1, -1):  # (slowing down in time)
		most[q] = minf(most[q], sqrt(most[q + 1] * most[q + 1] + 2.0 * 190.0 * 8.0))
	var out := PackedFloat32Array()
	for top in most:
		var pull: float = hd["ACCEL"] if v < float(hd["STRONG_PULL"]) else (float(hd["SPEED"]) - v) * 0.45
		v = maxf(40.0, minf(top, v + pull * 8.0 / maxf(v, 50.0)))
		out.append(8.0 / v)
	out.append(v)
	return out


## How long a full tank lasts this car: a slow one is longer on the way and goes a little further on it, a fast one less far.
func tank() -> float:
	var k: float = mine / usual if usual > 10.0 else pow(float(ref["SPEED"]) / float(g.hd["SPEED"]), 0.8)
	return g.TANK * k * mileage()


## How long this car takes for a road, against the middling one (that `par` is for).
func quick() -> float:
	return mine / usual if usual > 10.0 else 1.0


func mileage() -> float:
	return remap(clampf(float(g.hd["SPEED"]) / 330.0, 0.85, 1.15), 0.85, 1.15, 1.1, 0.93) if g.WITH["mileage"] else 1.0


## The road behind the car was dropped: so are its times.
func trim(gone: int) -> void:
	if gone > 0:
		par = par.slice(gone)


## What was passed on the stretch that ends at `l`, and is forgotten now.
func seen_before(l: float) -> Array:
	var out := sights.filter(func(s: Array) -> bool: return float(s[0]) < l)
	sights = sights.filter(func(s: Array) -> bool: return float(s[0]) >= l)
	return out


func _since() -> float:
	return par[par.size() - 1] - par0 if not par.is_empty() else 0.0


func _due() -> float:
	var u: Array = g.uses
	return g.TANK * float(u[mini(stretch, u.size() - 1)]) * (g.cops.LESS_ROAD if g.cops != null and g.rival.event_at(stretch) == "police" else 1.0)


func station_due() -> bool:
	return _since() >= _due() - 2.6


## How quickly the tank drops: as it should, or a little slower when the next station had to be laid further on.
func drain() -> float:
	var st: Dictionary = g.stops.ahead()
	if st.is_empty() or not st.has("par"):
		return 1.0 if _since() < _due() + 4.0 else 0.8
	var left: float = float(st["par"]) - par[clampi(g.progress_i, 0, par.size() - 1)]
	var over := float(st["over"])
	return clampf((left - over) / maxf(left, 1.0), 0.6, 1.0) if over > 0.0 and left > 4.0 else 1.0


# ---------------------------------------------------------------- stations

const RUN := 520.0  # the straight before the pumps,
const OUT := 545.0  # and after them (clear of its ground by more than half a wide road, or nothing could be laid there but a blind piece)
const LONG := 390.0  # half of the ground it takes along the road,
const DEEP := 460.0  # from the road's edge to the back of it,
const PAGE := 440.0  # and the empty paper on the other side


## Round to the way the road should run past it (across the screen, so that the station is above the road and the empty
## paper below it), and straight on.
func _to_station(dir: float) -> Array:
	var turn := wrapf(dir + r.randf_range(-0.1, 0.1) - g.road_dir, -PI, PI)
	var segs := _straight(70.0, 160.0)
	if absf(turn) > 0.3:
		segs += _bend(signf(turn), r.randf_range(185.0, 240.0), absf(turn), "station")
	elif absf(turn) > 0.02:
		segs += [[200.0, turn / 200.0, turn / 200.0]]
	return segs + [[RUN + OUT, 0.0, 0.0]]


## `long`, `deep`, `page`: the ground it takes. `quay`: it may stand by the sea (false: always on the land's side).
func lay_station(long := LONG, deep := DEEP, page := PAGE, quay := true) -> Dictionary:
	var first := r.randi() % 2
	var heading: float = g.road_dir
	if absf(wrapf(-2.35 - heading, -PI, PI)) < 0.5:
		first = 0
	elif absf(wrapf(0.2 - heading, -PI, PI)) < 0.5:
		first = 1
	var by_sea := -1
	if place == "docks" and (waits < 3 or not quay):  # (on the side the sea is)
		var sea: float = g.street.sea_side(g.lens[g.lens.size() - 1])
		for e in 2:
			if signf(Vector2.from_angle((-2.35 if e == 0 else 0.2) + PI * 0.5).dot(Vector2.UP.rotated(g.YAW))) == (sea if quay else -sea):
				by_sea = e
	for k in 6:
		var keep: int = g.road.size()
		var dir0: float = g.road_dir
		var c0: int = g.corners.size()
		if not g._try_block("station%d" % (by_sea if by_sea >= 0 else (first + k) % 2), 0):
			continue
		var i: int = g.road.size() - 1 - int(OUT / 8.0)
		var u := Vector2.from_angle(g.road_dir)
		var up := Vector2.UP.rotated(g.YAW)
		var side := 1.0 if u.orthogonal().dot(up) > 0.0 else -1.0  # (+1: to the right of the way it runs. orthogonal() is the left)
		var back := u.orthogonal() * side
		side = 1.0 if Vector2.from_angle(g.road_dir + PI * 0.5).dot(back) > 0.0 else -1.0
		var c: Vector2 = g.road[i]
		var half: float = g.widths[i] * 0.5
		var band := PackedVector2Array([c - u * long - back * (half + page), c + u * long - back * (half + page), c + u * long + back * (half + deep), c - u * long + back * (half + deep)])
		if _free(band, i):
			waits = 0
			g.history.append("station")
			var st := {"i": i, "c": c, "u": u, "back": back, "side": side, "half": half, "band": band, "place": place, "n": stretch,
				"at": g.lens[i], "by_sea": place == "docks" and g.street.sea_side(g.lens[i]) == side, "la": g.lens[i] - long, "lb": g.lens[i] + long, "end_len": g.lens[g.lens.size() - 1] + 2600.0}
			return st
		g.road.resize(keep)
		g.widths.resize(keep)
		g.lens.resize(keep)
		g.road_dir = dir0
		g.corners.resize(c0)
	waits += 1
	return {}


func _free(band: PackedVector2Array, i: int) -> bool:
	var own := i - int(RUN / 8.0) - 4
	for k in range(0, own, 3):
		if Geometry2D.is_point_in_polygon(g.road[k], band):
			return false
	var box := Rect2(band[0], Vector2.ZERO)
	for q in band:
		box = box.expand(q)
	for pl: Dictionary in g.street.plots:
		if (pl["box"] as Rect2).intersects(box) and not Geometry2D.intersect_polygons(band, pl["poly"]).is_empty():
			return false
	for sr: Dictionary in g.street.sides:
		if (sr["box"] as Rect2).intersects(box):
			for q: Vector2 in sr["pts"]:
				if Geometry2D.is_point_in_polygon(q, band):
					return false
	return true


## It is laid: its time, and how much later than it should have come.
func timed(st: Dictionary) -> void:
	var i: int = clampi(int((float(st["at"]) - g.lens[0]) / 8.0), 0, par.size() - 1)
	st["par"] = par[i]
	st["over"] = par[i] - par0 - _due()
	par0 = par[i]
	at0 = float(st["at"])
	mine_v = 0.0
	par_v = 0.0  # (away from a standstill)
