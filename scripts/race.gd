extends RefCounted
const FpsMeter = preload("res://scripts/ui/fps_meter.gd")
const SafetyNet = preload("res://scripts/safety_net.gd")
const FxLight = preload("res://scripts/fx_light.gd")
## A race on a lap map: off the line together after a 3, 2, 1, three laps (a duel: two), the first over the line wins. A duel is against one
## rival, whose car is won with it. In an elimination there are four, and whoever is last over the line at the end of the first
## lap is out, and again at the end of the second; first or second at the end gets you through. The map (city_map.gd) holds it
## and calls it; the rivals drive themselves (rival.gd, driver.gd). How far each has come is counted in points of the lap
## (14 px), all laps together; the gap between two is how long ago the one in front was where the other is now.

const Rival = preload("res://scripts/rival.gd")
const PauseNote = preload("res://scripts/pause_note.gd")
const Roadside = preload("res://scripts/roadside.gd")
const Wash = preload("res://scripts/wash.gd")
const LAPS := 3  # an elimination,
const DUEL_LAPS := 2  # and a duel
const BESIDE := 38.0  # px either side of the road's middle on the grid
const ROW := 90.0  # px between two rows of it
const COUNT := 3.0  # s: 3, 2, 1
const ROLL := 3.0  # s the car rolls to a stop after the line
const EACH := 4  # points of the lap between the times that are kept
const BACK := 0.25  # s the paper takes to come over, and to go, when the car is put back on the road
const SPRINGY := 0.25  # how much of a knock the cars bounce back with
const THROWN := 130.0  # px/s a knock throws a car aside with, at most
const LOST := 2.5  # s a rival may be off the road before it is put back on it
const FADE := 1.6  # s a car that is out takes to go
## Holding back, in an elimination: how much quicker a lap the cars above yours are than a good lap of yours, s, weakest first
## (all they have would be ten to thirty); and one well out in front of you waits a little.
const QUICKER := [2.0, 3.2, 4.5, 5.2]
const EASY := 3.6  # the weakest one there is to be beaten: so much slower than a good lap of its own, s,
## Lost an elimination: the next time there everyone else is this much slower for each time lost in a row, up to HELPS of them, until
## you get through. It never changes during a race, and nothing says so. 0: no help.
const HELP := 0.015
const HELPS := 4
const FIRST_OUT := 2.0  # or than one of yours, if that is slower still
const WEAKEST := {"city": 1, "airport": 2, "mall": 3, "winter": 4}  # who that is on each map (its place in Vehicles.ORDER): further on, stronger ones
const HELD := 0.65  # in a duel: from the best lap of yours (0) to a good one (1);
const APART := 9.0  # s a lap its car is quicker than yours for it to hold back that far (less, if it is nearer)
const WAITS := 0.04
const PACE := 0.985  # in an elimination their laps take this much of that (Raseel: a bit harder),
const DUEL_PACE := 0.975  # in a duel this much;
const CARRY := 1.45  # most of it won on the straights (driver.gd CARRY)
const HARDER := {"winter": 2.0}  # s a lap you lose to them on a map where the road is slippery
const BLUE := Color(0.15, 0.25, 0.65, 0.95)  # the rivals' ink
const Ladder = preload("res://scripts/ladder.gd")
const Pages = preload("res://scripts/ui/pages.gd")
const THROUGH := Ladder.THROUGH  # an elimination: this place or better gets you through
const PLACES := ["1st", "2nd", "3rd", "4th", "5th"]


## One of those racing: you (rival: null), or a rival.
class Racer:
	var rival: Rival
	var id := ""
	var title := ""
	var light := 1.0  # 1 / its weight
	var far := 0.0  # how far it has come
	var times := PackedFloat32Array()  # when it was at every EACH-th point
	var in_t := -1.0  # when it was over the line for the last time (-1: not yet)
	var out := false
	var out_t := 0.0
	var loose := true  # you and it can touch (not while you have just been put back on the road, until you are clear of each other)
	var off := 0.0  # how long it has been off the road
	var wall := -9.0  # when it last leaned on something beside the road
	var mark_at := Vector2.ZERO  # its name at the edge of the screen,
	var mark_a := 0.0  # and how far it is there


var g: Node2D  # the map (city_map.gd)
var knocks := false  # an elimination
var laps := LAPS
var you := Racer.new()
var rivals: Array[Racer] = []
var all: Array[Racer] = []  # everyone still in it, the first first
var phase := "wait"  # wait (for a tap), count, race, over (you are in, or out: rolling to a stop)
var t := 0.0  # s in this phase
var cut_lap := 1  # the lap whose last car goes next
var news := ""
var news_t := -9.0
var gone_t := -99.0  # a rival thrown out (RaceFx.gone): when, which car, its slot in the row
var gone_id := ""
var gone_title := ""
var gone_slot := 0
var hud_low := 0.0  # where the blocks at the top left end (the rivals' markers keep below it: _draw_mark)
var slot_y := 0.0  # px the gap is pushed down by the red line over it ("last one is out", or who is last now), eased
var roll_from := 0.0
var won := false
var place := 1  # at the end
var through := false  # and good enough
var fell := 0  # the lap you went out on (0: you didn't)
var opens := ""  # the map it opened
var all_four := false  # it was the last elimination of the four to get through
var prize := false  # the rival's car is won with it, for the first time
var held := 1.0  # the others' speed, against what it would be (HELP)
var beaten := false  # and whether it was won before this go
var my_time := 0.0
var lap_from := 0.0  # when this lap of yours began
var best_lap := INF
var gap := 0.0  # at the end, s: to the one behind when you won, to the winner as 2nd, to the 2nd from there on
var page_it := false  # won, or through: the banner over the line, growing into its page (ui/pages.gd)
var noted := false
var back_t := -1.0  # s since a corner was cut (-1: none): the car is put back where it left the road
var air: Array[Wash.Car] = []  # yours, then the rivals': what hangs in the air makes way for them


## False if a rival has no way round this map (then there is no race).
func setup(map: Node2D, lines: String, cars: Array, knock_out: bool) -> bool:
	g = map
	knocks = knock_out
	laps = LAPS if knocks else DUEL_LAPS
	you.id = g.car_id
	you.light = 1.0 / float(g.Vehicles.SPECS[g.car_id]["mass"])
	for id: String in cars:
		var one := Racer.new()
		one.id = id
		one.rival = Rival.new()
		if not one.rival.setup(g, lines, id, _lap_for(id), 0.6 if knocks else 1.0, CARRY):
			one.rival.free()
			for had in rivals:
				for n: Node2D in [had.rival.ground, had.rival.low, had.rival.high, had.rival]:
					n.queue_free()
			rivals.clear()
			return false
		if g.weather != null and g.weather.grips:
			one.rival.at.soak(_lap_for(id, true), CARRY)
		one.title = one.rival.title
		one.light = 1.0 / float(one.rival.spec["mass"])
		one.rival.turn = rivals.size()
		rivals.append(one)
	_share_air()
	return true


## Every trail knows all the cars; yours, if it hangs in the air, is drawn over them all (the rivals' are already: rival.gd).
func _share_air() -> void:
	for k in rivals.size() + 1:
		air.append(Wash.Car.new())
	for n: Node2D in [g.smoke, g.dust]:
		g.world.move_child(n, g.top.get_index() + (0 if n.get_index() < g.top.get_index() else 1))
	for n: Node2D in [g.fx, g.smoke, g.dust, g.leaves]:
		n.set("cars", air)
	for k in rivals.size():
		for n: Node2D in [rivals[k].rival.haze, rivals[k].rival.trail]:
			if n != null and "cars" in n:
				n.set("cars", air)
				n.set("mine", k + 1)


## Where they are now.
func _stir() -> void:
	air[0].set_to(g.pos, g.heading, g.vdir, g.speed)
	for k in rivals.size():
		var at := rivals[k].rival.at
		air[k + 1].set_to(at.pos if rivals[k].rival.visible else Vector2.INF, at.heading, at.vdir, at.speed)


## Who you meet in an elimination: the four cars from the weakest one on that map up, never your own.
static func field(order: Array, mine: String, map: String) -> Array:
	return order.slice(WEAKEST[map]).filter(func(id: String) -> bool: return id != mine).slice(0, 4)


## How long each one is to take for a lap, s. In an elimination a car above yours holds back, so that it is only a little quicker
## than you, and the weakest is one to beat. In a duel it gives all it has; one in a much
## stronger car than yours drives nearly the best lap of yours, and one in a little stronger one holds back a little.
func _lap_for(id: String, wet := false) -> float:
	var order: Array = g.Vehicles.ORDER
	var its: Array = Rival.Driver.laps(id, g._lines(), wet)
	var more: float = HARDER.get(g._lines(), 0.0)
	var my: Array = Rival.Driver.laps(you.id, g._lines(), wet).map(func(s: float) -> float: return s + more)
	if not knocks:
		return lerpf(its[1], lerpf(my[1], my[0], HELD), clampf((float(my[1]) - float(its[1])) / APART, 0.0, 1.0)) * DUEL_PACE
	var first: float = Rival.Driver.laps(order[0], g._lines(), wet)[0] + more
	var yours := first + (float(my[0]) - first) * 0.85  # (measured: you get less out of a strong car than they do)
	var them := field(order, you.id, g._lines())
	if id == them[0]:
		return maxf(float(its[0]) + EASY, yours + FIRST_OUT) * PACE
	# (above yours: quicker round this map, not further on in the list; the slowest of them first)
	var quick := func(c: String) -> float: return Rival.Driver.laps(c, g._lines())[1]
	var above := them.slice(1).filter(func(c: String) -> bool: return quick.call(c) < quick.call(you.id))
	above.sort_custom(func(a: String, b: String) -> bool: return quick.call(a) > quick.call(b))
	return (maxf(its[1], yours - QUICKER[above.find(id)]) if above.has(id) else float(its[1])) * PACE


## Everyone on the grid (the map has put your car in the road's middle, where the last row is).
func reset() -> void:
	var on := Vector2.from_angle(g.heading)
	var across := on.rotated(PI * 0.5)
	var mid: Vector2 = g.pos
	g.pos = mid - across * BESIDE
	for i in rivals.size():
		var one := rivals[i]
		# (a duel: beside you. An elimination: in front, two by two, the strongest first)
		var row := 1 + i / 2 if knocks else 0
		var right := -1.0 if knocks and i % 2 == 1 else 1.0
		one.rival.start(mid + on * row * ROW + across * BESIDE * right, g.heading, 17 - int(row * ROW / 14.0))
		one.far = one.rival.at.come()
		one.times.clear()
		one.in_t = -1.0
		one.out = false
		one.loose = true
		one.off = 0.0
		one.mark_a = 0.0
	you.far = _along(g.pos, 0)
	you.times.clear()
	all = [you]
	all.append_array(rivals)
	all.sort_custom(func(a: Racer, b: Racer) -> bool: return a.far > b.far)
	phase = "wait"
	t = 0.0
	cut_lap = 1
	news_t = -9.0
	gone_t = -99.0  # (a retry: nothing of the last go's moments)
	slot_y = 0.0
	g.fx_shake = Vector2.ZERO
	you.out = false
	best_lap = INF
	lap_from = 0.0
	noted = false
	page_it = false
	back_t = -1.0
	fell = 0
	var cfg: ConfigFile = g._load()
	beaten = g.Vehicles.won(cfg, rivals[0].id)
	held = 1.0 - HELP * mini(HELPS, int(cfg.get_value("elimination_lost", g._lines(), 0))) if knocks else 1.0
	g.knocks.clear()


## The tap, or the retry, sets the count going; true once it is over.
func may_go() -> bool:
	if phase == "wait":
		phase = "count"
		t = 0.0
		g.first = false
		g._play("clip", -4.0, 0.8, false)
	return phase == "count" and t >= COUNT


func off() -> void:
	phase = "race"
	t = 0.0


## On the grid.
func stand(delta: float) -> void:
	_hear()
	for one in rivals:
		one.rival._voice(delta)
	if phase == "count":
		g._input_side()  # (what is held since before the count is let go of meanwhile)
		var was := ceili(COUNT - t)
		t += delta
		if ceili(COUNT - t) != was and t < COUNT:
			g._play("clip", -4.0, 0.8, false)


## The smoke in the air goes on, though nobody is moved on.
func drift_on(delta: float) -> void:
	_stir()
	for one in rivals:
		var r := one.rival
		if r.haze != null:  # (in a bunch, each puts out fewer puffs: fx_light.gd PACK)
			var near := 1 if r.at.pos.distance_squared_to(g.pos) < FxLight.PACK_NEAR * FxLight.PACK_NEAR else 0
			for other in rivals:
				if other != one and not other.out and other.rival.at.pos.distance_squared_to(r.at.pos) < FxLight.PACK_NEAR * FxLight.PACK_NEAR:
					near += 1
			var k := (FxLight.pack() if near >= 2 else 1.0) * SafetyNet.puffs()
			r.haze.density = r.fx_base * k
			if r.trail != null:
				r.trail.set("density", r.fx_base * k)
		r.drift_on(delta)


func step(delta: float) -> void:
	t += delta
	_hear()
	var seen := {}  # (what the rivals mind of one another)
	for one in all:
		seen[one] = [one.far, one.rival.at.wide(), one.rival.at.speed] if one.rival != null else [one.far, _my_wide(), g.speed]
	FpsMeter.end("race_misc")
	for one in rivals:
		_drive(one, seen, delta)
	FpsMeter.end("race_ai")
	_touch(delta)
	FpsMeter.end("race_touch")
	if back_t >= 0.0:
		_put_back(delta)
	if phase == "over":
		_roll_on()
		g.speed = minf(g.speed, roll_from * (1.0 - smoothstep(0.0, ROLL, t)))
		if not noted and (page_it or t > 1.6) and g.overlay == null:
			noted = true
			_write_up()
		return
	you.far = _along(g.pos, g.at_i) + (g.lap_no - 1) * _round()
	for one in all:
		while one.times.size() * EACH <= one.far:
			one.times.append(t)
		if one.rival != null and one.in_t < 0.0 and _round_for(one, laps):  # (really over the line, as at the end of a lap)
			one.in_t = t
	for i in range(1, all.size()):  # who is in front (nose to nose it stays as it was)
		for q in range(i, 0, -1):
			if all[q].far <= all[q - 1].far + 1.5:
				break
			var up := all[q]
			all[q] = all[q - 1]
			all[q - 1] = up
	if knocks and cut_lap < laps:
		_last_out()


## Where you are once it is over (the map doesn't follow you round any more): the others go round you there.
func _roll_on() -> void:
	var way: PackedVector2Array = g.city.way
	var n := _round()
	while g.pos.distance_squared_to(way[(g.at_i + 1) % n]) < g.pos.distance_squared_to(way[g.at_i % n]):
		g.at_i += 1
	you.far = _along(g.pos, g.at_i) + (g.lap_no - 1 if fell > 0 else laps) * n


func _drive(one: Racer, seen: Dictionary, delta: float) -> void:
	var r := one.rival
	if one.out:
		if not r.visible:
			return
		r.modulate.a = 1.0 - smoothstep(0.3, FADE, t - one.out_t)
		if t - one.out_t > FADE:
			r.leave()
			return
	else:
		var others := []
		for other: Racer in seen:
			if other != one and (other != you or one.loose):
				others.append(seen[other])
		r.at.mind(others)
		r.at.ease = held
		if knocks and phase == "race" and one.far > you.far:
			r.at.ease = held * (1.0 - WAITS * smoothstep(1.5, 4.0, _between(one, you)))
	r.at.wet = g.night.wet if g.weather != null and g.weather.grips else 0.0
	r.step(delta)
	one.far = r.at.come()
	if one.out:
		return
	one.off = one.off + delta if absf(r.at.wide()) > 130.0 else 0.0
	if one.off > LOST:  # (it can't find its way back: there again, and it comes up out of the paper)
		r.put_back()
		one.off = 0.0
		one.loose = false
	r.modulate.a = move_toward(r.modulate.a, 1.0, delta * 2.5)


## Whether this one is round for the `nth` time.
func _round_for(one: Racer, nth: int) -> bool:
	if one.rival == null:
		return g.lap_no > nth
	var need := nth * _round()
	if one.far < need:
		return false
	# (its count can run on a lap early where its line passes near the start, as at the city's last bend: it is
	# round only once it is really over the line, or clearly past it)
	var line: Vector2 = g.city.way[0]
	var p: Vector2 = one.rival.at.pos
	return one.far >= need + 60.0 or (p.y <= line.y + 10.0 and absf(p.x - line.x) < 260.0)


## At the end of laps one and two: when all but one are over the line, that one is out.
func _last_out() -> void:
	var left := all.filter(func(one: Racer) -> bool: return not _round_for(one, cut_lap))
	if left.size() > 1:
		return
	var last: Racer = left[0] if left.size() == 1 else all[-1]
	place = all.size()
	all.erase(last)
	last.out = true
	last.out_t = t
	cut_lap += 1
	if last == you:
		fell = cut_lap - 1
		gap = _between(all[-1], you) if not all.is_empty() else 0.0  # (to the car just ahead: the end page's "behind")
		_finish(false)
		return
	last.rival.at.stopping = true
	news = "%s is out" % last.title
	news_t = t
	if RaceFx.ON:
		news = ""
		gone_t = t
		gone_id = last.id
		gone_title = last.title
		gone_slot = all.size()
	g._play("stamp", -8.0, 0.9)


func _round() -> int:
	return g.city.way.size()


## How far round `p` is, beside point k of the lap.
func _along(p: Vector2, k: int) -> float:
	return k + clampf((p - g.city.way[k % _round()]).dot(g.city._dir(k % _round())) / 14.0, -20.0, 20.0)


func _my_wide() -> float:
	var k: int = g.at_i % _round()
	return (g.pos - g.city.way[k]).dot(g.city._dir(k).rotated(PI * 0.5))


## How many s `a` is in front of `b`.
func _between(a: Racer, b: Racer) -> float:
	var k := maxf(0.0, b.far) / EACH
	var i := int(k)
	if i >= a.times.size():
		return 0.0
	if i + 1 == a.times.size():  # (less than one step in front: from the last one kept to where it is now)
		return maxf(0.0, t - a.times[i]) * (1.0 - clampf((k - i) / maxf(0.001, a.far / EACH - i), 0.0, 1.0))
	return maxf(0.0, t - lerpf(a.times[i], a.times[i + 1], k - i))


## Round again: how long that one took.
func lap_done() -> void:
	best_lap = minf(best_lap, t - lap_from)
	lap_from = t


## You are over the line for the last time.
func mine_done() -> void:
	lap_done()
	you.far = laps * _round()
	var before: Array[float] = []  # (when those in front of you came in)
	var next := INF
	for one in rivals:
		if one.out:
			continue
		if one.in_t >= 0.0:
			before.append(one.in_t)
		else:
			next = minf(next, _between(you, one))
	before.sort()
	place = before.size() + 1
	gap = next if place == 1 else t - before[mini(before.size(), 2) - 1]
	_finish(place == 1)


func _finish(first: bool) -> void:
	won = first
	opens = ""
	all_four = false
	through = knocks and fell == 0 and place <= THROUGH
	var cfg: ConfigFile = g._load()  # (all of it in one write: the car is still going)
	var placed := through and _keep_place(cfg)
	var told := knocks and HELP > 0.0 and _count_lost(cfg)
	prize = won and not knocks and _take_car(cfg)
	page_it = through or won
	g._bank_chain()
	if g._keep(cfg, _bonus()) or placed or prize or told:
		cfg.save(g.SAVE)
	my_time = t
	for one in rivals:
		one.out_t -= t  # (the clock starts again)
	g.lap_on = false
	phase = "over"
	t = 0.0
	roll_from = g.speed
	g._play("finish", -4.0, 1.0, false)
	if won:
		g._celebrate()
		g._play("cheer_big", -8.0, 1.0)
	Game.vibrate(25)


## Points for how it ended, on top of the drifting done in it (drift_points.gd WIN).
func _bonus() -> int:
	if knocks:
		return int(g.DriftPoints.WIN[str(place)]) if through else 0
	return int(g.DriftPoints.WIN["duel"]) if won else 0


# ---------------------------------------------------------------- the cars touch

## A car's outline on the ground (roadside.gd _car_at).
func _outline(p: Vector2, way: float, h: Dictionary) -> PackedVector2Array:
	var f: Vector2 = Vector2.from_angle(way) * h["CAR_LEN"] * 0.46
	var s: Vector2 = Vector2.from_angle(way).orthogonal() * h["CAR_R"] * 0.82
	return PackedVector2Array([p + f + s, p + f - s, p - f - s, p - f + s])


func _touch(delta: float) -> void:
	var here: Array[Racer] = [you]
	for one in rivals:
		if not one.out:
			here.append(one)
			if absf(one.rival.at.wide()) > 80.0:
				_off_walls(one, delta)
	for i in here.size():
		for j in range(i + 1, here.size()):
			_meet(here[i], here[j])


## Two cars in the same place: each is pressed out, the lighter one more, and the knock is shared out by their weights. Along the
## way a car goes it changes its speed; across it, it throws the car aside for a moment; struck off its middle it swings round.
func _meet(one: Racer, two: Racer) -> void:
	var a: Variant = g if one.rival == null else one.rival.at  # (you, or a rival's driver: the same names)
	var b: Rival.Driver = two.rival.at
	var way := Vector2.ZERO
	var ab: PackedVector2Array
	var bb: PackedVector2Array
	if b.pos.distance_squared_to(a.pos) < 100.0 * 100.0:
		ab = _outline(a.pos, a.heading, a.hd)
		bb = _outline(b.pos, b.heading, b.hd)
		way = Roadside.apart(ab, bb)
	if way == Vector2.ZERO:
		if one == you:
			two.loose = two.loose or back_t < 0.0
		return
	if one == you and not two.loose:
		return
	var n := way.normalized()
	var both := one.light + two.light
	var out := minf(way.length(), 6.0)
	a.pos += n * out * one.light / both
	b.pos -= n * out * two.light / both
	# where: the corners of each that are in the other
	var at := Vector2.ZERO
	var found := 0
	for q in ab:
		if Geometry2D.is_point_in_polygon(q, bb):
			at += q
			found += 1
	for q in bb:
		if Geometry2D.is_point_in_polygon(q, ab):
			at += q
			found += 1
	at = at / found if found > 0 else (a.pos + b.pos) * 0.5
	var rel: Vector2 = Vector2.from_angle(a.vdir) * a.speed + a.shove - Vector2.from_angle(b.vdir) * b.speed - b.shove
	var into := -rel.dot(n)
	var key := one.id + " " + two.id + (" you" if one == you else "")
	var heavy := clampf(into / 260.0, 0.0, 1.0)
	var fresh: bool = g.fresh_knock(key, heavy)  # (asked on every touch)
	if into > 0.0:
		var hard := (1.0 + SPRINGY) * into / both
		var swing := _kick(a, n * hard * one.light, at)
		if one == you:
			g.slip_v += swing
		else:
			a.slide["w"] = float(a.slide["w"]) + swing
		b.slide["w"] = float(b.slide["w"]) + _kick(b, -n * hard * two.light, at)
		if fresh and at.distance_squared_to(g.pos) < 900.0 * 900.0:
			g.hit_sound("car", at, heavy)
			if one == you:
				Game.vibrate(int(lerpf(8.0, 45.0, heavy)))
				g.jolt_t = g.clock
				g.jolt_k = lerpf(0.05, 0.45, heavy)
	if one == you and g.fresh_knock("scrape " + key, 0.1 if absf(rel.dot(n.orthogonal())) > 50.0 else 0.0):  # (one scrape a lean)
		g._play_at("scrape", at, -12.0)


## What a knock does to one car; returns how it swings it round (rad/s).
func _kick(c: Variant, kick: Vector2, at: Vector2) -> float:
	var on := Vector2.from_angle(c.vdir)
	var along := kick.dot(on)
	c.speed = clampf(c.speed + along, 0.0, maxf(c.speed, c.hd["SPEED"] * 1.06))
	c.shove = (c.shove + kick - on * along).limit_length(THROWN)
	return clampf((at - c.pos).cross(kick) * 0.0004, -1.1, 1.1)


## A rival thrown off the road doesn't go through what stands there.
func _off_walls(one: Racer, delta: float) -> void:
	var r: Rival.Driver = one.rival.at
	var box := _outline(r.pos, r.heading, r.hd)
	for it: Variant in g._solids(r.pos):
		var way: Vector2 = g._pressed(box, it)
		if way == Vector2.ZERO:
			continue
		var n := way.normalized()
		var move := n * minf(way.length(), 6.0)
		r.pos += move
		for k in 4:
			box[k] += move
		r.shove -= n * minf(0.0, r.shove.dot(n))
		var into := -Vector2.from_angle(r.vdir).dot(n)
		if into > 0.02:  # (it turns along it, the way that leads back to the road, and loses speed once, not for as long as it leans there)
			var along := n.orthogonal() if (r.home_to() - r.pos if absf(r.wide()) > 95.0 else Vector2.from_angle(r.vdir)).dot(n.orthogonal()) > 0.0 else -n.orthogonal()
			var turn := clampf(wrapf(along.angle() - r.vdir, -PI, PI), -4.8 * delta, 4.8 * delta)
			r.vdir += turn
			r.heading += turn
			if g.clock - one.wall > 0.25:
				r.speed = maxf(minf(r.speed, 70.0), r.speed * (sqrt(1.0 - minf(1.0, into * into)) - 0.1 * into))
			one.wall = g.clock


## Only the two nearest engines are heard (each is several sounds at once).
func _hear() -> void:
	var near := rivals.filter(func(one: Racer) -> bool: return one.rival.visible and not one.out)
	if near.size() > 2:
		near.sort_custom(func(a: Racer, b: Racer) -> bool: return a.rival.at.pos.distance_squared_to(g.pos) < b.rival.at.pos.distance_squared_to(g.pos))
	for one in rivals:
		var k := near.find(one)
		one.rival.heard = k >= 0 and k < 2


# ---------------------------------------------------------------- a corner cut

## In a race nothing may be won by it: the car goes back to where it left the road.
func cut() -> void:
	if back_t < 0.0:
		back_t = 0.0
		g._play("penalty", -6.0, 1.0)


func _put_back(delta: float) -> void:
	var was := back_t
	back_t += delta
	if was < BACK and back_t >= BACK:
		var k: int = g.at_i % _round()  # (once it is over it counts on past the line: _roll_on)
		g._end_marks()
		g.pos = g.city.way[k]
		g.prev_y = g.pos.y
		g.vdir = g.city._dir(k).angle()
		g.heading = g.vdir
		g.slide = g.Vehicles.new_slide()
		g.slip = 0.0
		g.slip_v = 0.0
		g.speed = 0.0
		g.wall_t = 0.0
		g.wall_w = 0.0
		g.wall_v = INF
		g.shove = Vector2.ZERO
		g.flow = Vector2.ZERO
		g.lead = Vector2.ZERO
		for one in rivals:
			one.loose = false
		g._found()
	if back_t > 2.2:
		back_t = -1.0


## The paper over the screen meanwhile, 0 to 1.
func cover() -> float:
	return 0.0 if back_t < 0.0 else smoothstep(0.0, BACK, back_t) * (1.0 - smoothstep(BACK + 0.05, BACK * 2.0 + 0.05, back_t))


## The car you beat is yours from now on (saved at once: nothing that happens after can lose it). False if you had won it before.
func _take_car(cfg: ConfigFile) -> bool:
	var id := rivals[0].id
	if g.Vehicles.won(cfg, id):
		return false
	var before := Ladder.opened(cfg)
	var mine_now: Array = (cfg.get_value("garage", "won", []) as Array).duplicate()
	mine_now.append(id)
	cfg.set_value("garage", "won", mine_now)
	Ladder.news(cfg, before)
	cfg.set_value("news", "cars", Ladder.due(cfg, "cars") + [id])  # (it comes to the pit the next time you are there: garage.gd)
	return true


## How often this map's elimination has been lost in a row (HELP), into the save. True: it changed.
func _count_lost(cfg: ConfigFile) -> bool:
	var was := int(cfg.get_value("elimination_lost", g._lines(), 0))
	var now := 0 if through else was + 1
	cfg.set_value("elimination_lost", g._lines(), now)
	return now != was


## Your best place in this map's elimination, into the save (what comes after it will open by it). True: it is a better one.
func _keep_place(cfg: ConfigFile) -> bool:
	if place < int(cfg.get_value("knockout", g._lines(), 9)):
		var before := Ladder.opened(cfg)
		var new_one := int(cfg.get_value("knockout", g._lines(), 9)) > THROUGH
		cfg.set_value("knockout", g._lines(), place)
		for id: String in Ladder.fresh(cfg, before):
			if Ladder.GOAL.has(id):
				opens = id
		Ladder.news(cfg, before)
		all_four = new_one and Ladder.ORDER.all(func(m: String) -> bool: return int(cfg.get_value("knockout", m, 9)) <= THROUGH)
		return true
	return false


## Everyone in the order it ended: over the line, still on the way, out (the last one out first).
func _order() -> Array:
	var others := rivals.duplicate()
	var rank := func(one: Racer) -> float:
		if one.out:
			return 2e6 - one.out_t  # (out_t counts back from the end by now)
		return one.in_t if one.in_t >= 0.0 else 1e6 - one.far
	others.sort_custom(func(a: Racer, b: Racer) -> bool: return rank.call(a) < rank.call(b))
	var ids := others.map(func(one: Racer) -> String: return one.id)
	ids.insert(place - 1, g.car_id)
	return ids


## The page of a race won, or got through: the car of the duel, the next map, all four once the last of them is passed, or
## (when it was yours already) what the run was worth.
func _win_page(cfg: ConfigFile, map: String) -> Dictionary:
	var o := {"from": 0.0, "a": 3.4, "burst": [0.6, 450.0, 250.0], "bar": Pages.run_bar(cfg, g.earned0, opens), "tag": ("Elimination, " if knocks else "Duel, ") + _map_name(map)}
	var mine: String = g.car_id
	var next := Pages.next_thing(cfg, map, mine)
	var worth := {"name": "+" + Lino.thousands(int(cfg.get_value("points", "earned", 0)) - g.earned0), "get": "drift points", "word": next["word"], "to": {"next": next["to"]}}
	if not knocks:
		var r := rivals[0]
		var id := r.id
		var by := gap
		o.merge({"big": "won", "sub": "by %.2f s" % gap, "card": ["winning", "+" + Lino.thousands(_bonus())],
			"art": func(n: CanvasItem, a: float, al: float) -> void: Pages.art_duel(n, a, al, mine, id, by)})
		if prize:
			o.merge({"prize": true, "hero": func(n: CanvasItem, a: float) -> void: Pages.hero_car(n, a, id),
				"name": r.title, "get": "is yours", "name_at": 0.9, "bar_at": 1.8, "word": "elimination",
				"to": {"next": {"race": map + "_knockout"}, "hero": {"car": id}}, "shown": [map + "_knockout", id]})
		else:
			o.merge(worth)
			o.merge({"hero": func(n: CanvasItem, a: float) -> void: Pages.hero_both(n, a, mine, id), "name_at": 1.0, "bar_at": 1.6})
			o["to"]["hero"] = {"car": mine}
		return o
	var placed := str(place) + Lino.ordinal(place)
	var order := _order()
	var me := place - 1
	var first := place == 1
	o.merge({"big": placed, "sub": ("%.2f s in front" if first else "%.2f s behind") % gap, "first": first, "card": [placed + " place", "+" + Lino.thousands(_bonus())],
		"art": func(n: CanvasItem, a: float, al: float) -> void: Pages.art_elim(n, a, al, order, me, [0.8, 1.15])})
	if opens != "":
		var pale: Texture2D = load("res://art/ui/maps/m_%s_fade.webp" % opens)
		var full: Texture2D = load("res://art/ui/maps/m_%s.webp" % opens)
		o.merge({"prize": true, "hero": func(n: CanvasItem, a: float) -> void:
				Pages.hero_map(n, a, pale, full)
				if first:
					Pages.burst(n, a - 1.7, 12, Vector2(360, 630), 440, 360, 46, 2.4),
			"name": Pages.NAMES[opens], "get": "is now open", "name_at": 1.7, "bar_at": 2.4, "word": _map_name(opens),
			"to": {"next": {"map": opens}, "hero": {"map": opens}}, "shown": [opens]})
		return o
	o.merge(worth)
	o["to"]["hero"] = {"map": map}
	if all_four:
		var maps := Ladder.ORDER.map(func(m: String) -> Array: return [load("res://art/ui/maps/m_%s.webp" % m), _best_place(cfg, m)])
		o.merge({"prize": true, "hero": func(n: CanvasItem, a: float) -> void: Pages.hero_all(n, a, maps), "name": "All four maps", "get": "are won", "name_at": 1.9, "y": 1000.0, "bar_at": 2.5}, true)
		return o
	var here: Texture2D = load("res://art/ui/maps/m_%s.webp" % map)
	var best := _best_place(cfg, map)
	o.merge({"hero": func(n: CanvasItem, a: float) -> void: Pages.hero_stamp(n, a, here, best), "name_at": 1.2, "bar_at": 1.7})
	return o


static func _best_place(cfg: ConfigFile, map: String) -> String:
	var p := int(cfg.get_value("knockout", map, 1))
	return str(p) + Lino.ordinal(p)


## The page of a race lost: 2nd in the duel, 3rd, or out after a lap.
func _lost_page(cfg: ConfigFile, map: String) -> Dictionary:
	var o := {"tag": ("Elimination, " if knocks else "Duel, ") + _map_name(map), "bar": Pages.run_bar(cfg, g.earned0)}
	if not knocks:
		o.merge({"big": "2nd", "sub": "%.2f s behind the %s" % [gap, rivals[0].title]})
		return o
	var placed := str(place) + Lino.ordinal(place)
	var order := _order()
	var me := place - 1
	var out: Array = [[0.8, 1.1], [0.9], [0.7, 1.1]][fell]
	o.merge({"big": "out" if fell > 0 else placed, "sub": "%s after lap %d" % [placed, fell] if fell > 0 else "%.2f s behind 2nd" % gap, "bar_at": 1.3,
		"over": func(n: CanvasItem, a: float, low: float) -> void: Pages.art_elim(n, a, 1.0, order, me, out, 794.0 - low, true)})
	return o


func _write_up() -> void:
	var map: String = g._map_key()
	var cfg: ConfigFile = g._load()
	var note := PauseNote.new()
	g.overlay = note
	g.ui.add_child(note)
	g.pause_btn.visible = false
	note.setup(g, false, "race", {"win": _win_page(cfg, map)} if page_it else {"lost": _lost_page(cfg, map)})


## The pause's three numbers: your place, the lap, and the gap to the one in front (or behind, when you lead).
func pause_stats() -> Array:
	if phase != "race":
		return []
	var at := all.find(you)
	var gp := ""
	if all.size() > 1:
		gp = ("%.1f s" % _between(you, all[1])) if at == 0 else ("%.1f s" % _between(all[at - 1], you))
	return [["place", "%d of %d" % [at + 1, all.size()]], ["lap", "%d of %d" % [g.lap_no, laps]], [_gap_word(at), gp, Lino.RED if at > 0 else Lino.INK]]


## Which side of the gap you are on, in words (the number is only its size): "behind 2nd", or "ahead of 2nd" leading.
static func _gap_word(at: int) -> String:
	return "ahead of 2nd" if at == 0 else "behind %d%s" % [at, Lino.ordinal(at)]


# ---------------------------------------------------------------- on the screen

func draw(n: Node2D) -> void:
	var top: float = g._top()
	var clear: bool = g.overlay == null or g.overlay is PauseNote and g.overlay.phase in ["counting", "resuming"]
	if PLACE_ALONE:
		_place_alone(n, top, phase == "race" and clear or phase == "count")
	elif phase == "race" and clear:
		_draw_place(n, top)
	match phase:
		"wait":
			if g.first and g.city.todo.is_empty() and g.fade_rect.color.a < 0.5:  # (not over the loading page's letters)
				_start_card(n)
		"count":
			if not PLACE_ALONE:
				_draw_place(n, top)
			var left := ceili(COUNT - t)
			var age := fposmod(t, 1.0)
			if left > 0:
				var k := Lino.pop(age, 0.14, 0.35)
				n.draw_set_transform(Vector2(g.view.x / 2, top + 351) * (1.0 - k), 0.0, Vector2(k, k))
				Lino.block(n, Rect2(g.view.x / 2 - 110, top + 236, 220, 230), Lino.INK, 6)
				Lino.text(n, str(left), Vector2(g.view.x / 2, top + 434), 234, Lino.PAPER, 0)
				n.draw_set_transform(Vector2.ZERO)
				Lino.cuts(n, g.view.x / 2 - 110, top + 480, 220, 26, 3, 4 - left, Lino.RED, Lino.INK)
		"race":
			if t < 0.8:
				var a := 1.0 - smoothstep(0.5, 0.8, t)
				var k := Lino.pop(t, 0.14, 0.3)
				n.draw_set_transform(Vector2(g.view.x / 2, top + 351) * (1.0 - k), 0.0, Vector2(k, k))
				Lino.block(n, Rect2(g.view.x / 2 - 200, top + 236, 400, 230), Color(Lino.RED, a), 6)
				Lino.text(n, "go", Vector2(g.view.x / 2, top + 424), 216, Color(Lino.PAPER, a), 0)
				n.draw_set_transform(Vector2.ZERO)
			if back_t >= 0.0:
				g._warn(n, "corner cut", smoothstep(0.0, 0.15, back_t) * (1.0 - smoothstep(1.8, 2.2, back_t)))
			elif g.lost > 0.5:
				g._warn_road(n, smoothstep(0.5, 0.7, g.lost), g.city.way[g.at_i % _round()])
			for one in rivals:
				_draw_mark(n, one)
		"over":
			if g.overlay == null:
				_draw_over(n, top)


## The card before the start: a duel is you against its driver, for its car; an elimination is the laps' rule.
func _start_card(n: Node2D) -> void:
	var vb: float = g.view.y - Lino.safe_bottom(n)
	var cx: float = g.view.x / 2
	var map: String = g._map_key()
	if not knocks:
		var r := rivals[0]
		var y := vb - 330.0 - 300.0 - (70.0 if not beaten else 0.0)  # (the drawing: 900 of 1600)
		var box := Rect2(cx - 320, y, 640, 300)
		Lino.block(n, box, Lino.INK, 7)
		n.draw_colored_polygon(PackedVector2Array([box.position + Vector2(300, 2), box.position + Vector2(638, 2), box.end - Vector2(2, 2), box.position + Vector2(240, 298)]), Lino.RED)
		Lino.text(n, Lino.car_name(g.car_id), box.position + Vector2(24, 62), 56)
		Lino.cap(n, "you", box.position + Vector2(26, 98), 27, Lino.PALE)
		Pages.window(n, "moon", Rect2(box.position + Vector2(168, 18), Vector2(84, 70)), false, Lino.PAPER)
		var mine := Lino.my_pic(g.car_id)
		if mine != null:
			n.draw_texture_rect(mine, Rect2(box.position + Vector2(6, 118), Vector2(262, 161)), false)
		var theirs := Lino.car_pic(r.id)
		if theirs != null:
			n.draw_texture_rect(theirs, Rect2(box.position + Vector2(366, 26), Vector2(254, 156)), false)
		Lino.text(n, r.title, box.end - Vector2(24, 26), Lino.fit(r.title, 66, 300), Lino.PAPER, 1)
		Lino.cap(n, "%d laps" % laps, box.end - Vector2(24, 94), 27, Color("ffd9cf"), 1)
		var star := PackedVector2Array()
		for i in 16:
			var ang := i * TAU / 16.0
			star.append(box.position + Vector2(275, 150) + Vector2(cos(ang), sin(ang)) * (46.0 if i % 2 == 0 else 30.0))
		n.draw_colored_polygon(star, Lino.PAPER)
		Lino.text(n, "vs", box.position + Vector2(275, 166), 44, Lino.INK, 0)
		if not beaten:
			var st := "win, and the %s is yours" % r.title
			Lino.block(n, Rect2(cx - 320, y + 312, 640, 58), Lino.GOLD, 13, {"n": 0})
			Lino.text(n, st, Vector2(cx, y + 354), Lino.fit(st, 38, 600), Lino.INK, 0)
	else:
		var k_map := Ladder.ORDER.find(map)
		var nxt := "" if k_map < 0 or k_map >= Ladder.ORDER.size() - 1 else String(Ladder.ORDER[k_map + 1])
		var y := vb - 754.0
		var box := Rect2(cx - 320, y, 640, 356)
		Lino.block(n, box, Lino.INK, 7)
		Lino.text(n, "elimination", box.position + Vector2(24, 70), 62)
		Lino.cap(n, "three laps" if laps == 3 else "%d laps" % laps, box.position + Vector2(616, 66), 27, Lino.PALE, 1)
		var field := all.size()
		for k in laps:
			var bx := Rect2(box.position.x + 30 + k * 204, y + 96, 172, 132)
			Lino.block(n, bx, Lino.PAPER, 20 + k, {"n": 0})
			Lino.text(n, str(field - k), bx.position + Vector2(86, 114), 124, Lino.INK, 0)
			Pages.window(n, (["dusk", "snowy", "snownight"] if map == "winter" else ["dusk", "wet", "wild"])[mini(k, 2)], Rect2(bx.position.x, y + 236, 172, 66), false, Lino.PAPER)
			Lino.cap(n, "lap %d" % (k + 1), Vector2(bx.position.x + 86, y + 334), 27, Lino.PALE, 0)
			if k < laps - 1:
				var mk := Rect2(box.position.x + 203 + k * 204, y + 138, 30, 46)
				Lino.block(n, mk, Lino.RED, 30 + k, {"n": 0})
				Lino.text(n, "−1", mk.position + Vector2(15, 32), 25, Lino.PAPER, 0)
		var st := "1st or 2nd wins the winter village" if nxt == "" else "1st or 2nd opens " + _map_name(nxt)
		Lino.block(n, Rect2(cx - 320, vb - 388, 640, 58), Lino.GOLD, 13, {"n": 0})
		_podium(n, Vector2(cx - 300, vb - 344), 0.9)
		Lino.text(n, st, Vector2(cx + 58, vb - 347), Lino.fit(st, 36, 490), Lino.INK, 0)
	g._start_btn(n)


static func _map_name(id: String) -> String:
	return {"city": "the city", "airport": "the airport", "mall": "the parking lot", "winter": "the winter village"}.get(id, id)


## A small podium: 2, 1, 3.
static func _podium(n: CanvasItem, at: Vector2, k: float) -> void:
	var steps := [[Vector2(0, -26), Vector2(30, 26), "2", Lino.GOLD], [Vector2(32, -40), Vector2(32, 40), "1", Lino.GOLD], [Vector2(66, -14), Vector2(30, 14), "3", Lino.PALE]]
	for s in steps:
		var r := Rect2(at + (s[0] as Vector2) * k, (s[1] as Vector2) * k)
		n.draw_rect(r, s[3])
		n.draw_rect(r, Lino.INK, false, 2.0)
		if r.size.y > 20:
			Lino.text(n, s[2], Vector2(r.get_center().x, r.end.y - 4), 22 * k, Lino.INK, 0)


## At the end, on the road: the place in a big block (gold when it is good), and by how much.
func _draw_over(n: Node2D, top: float) -> void:
	var a := smoothstep(0.0, 0.2, t)
	var p := place
	var txt := "out" if fell > 0 else str(p) + Lino.ordinal(p)
	var cx: float = g.view.x / 2
	var k := Lino.pop(t, 0.18, 0.25)
	n.draw_set_transform(Vector2(cx, top + 421) * (1.0 - k), 0.0, Vector2(k, k))
	Lino.block(n, Rect2(cx - 270, top + 276, 540, 290), Color(Lino.INK, a), 5)
	Lino.text(n, txt, Vector2(cx, top + 496), Lino.fit(txt, 270, 470), Color(Lino.PAPER, a), 0)
	n.draw_set_transform(Vector2.ZERO)
	var d := ""
	if fell > 0:
		d = str(place) + Lino.ordinal(place)
	else:
		d = "%.2f s behind%s" % [gap, " 2nd" if place > 2 else ""]
	var col := Lino.RED
	var dw := Lino.width(d, 50) + 60
	Lino.block(n, Rect2(cx - dw / 2, top + 550, dw, 74), Color(col, a), 3, {"n": 2})
	Lino.text(n, d, Vector2(cx, top + 604), 50, Color(Lino.PAPER, a), 0)


## Your place in a big block (red when you are last), the lap and the gap; in an elimination the row of cars, the ones out
## crossed through; under it what just happened.
func _draw_place(n: Node2D, top: float, part := -1) -> void:
	var at := all.find(you) if phase == "race" else all.size() - 1
	var of := all.size()
	var p := at + 1
	var last := p == of and of > 1 and phase == "race" and t > 2.0
	var dw := Lino.width(str(p), 164)
	if part != 1:
		Lino.block(n, Rect2(24, top + 24, maxf(178.0, dw + 96), 172), Lino.RED if last else Lino.INK, 2, {"line": Lino.PAPER})
		Lino.text(n, str(p), Vector2(42, top + 166), 164)
		Lino.text(n, Lino.ordinal(p), Vector2(50 + dw, top + 84), 44)
		Lino.cap(n, "of %d" % of, Vector2(50 + dw, top + 164), 28, Lino.PAPER if last else Lino.PALE)
	if phase != "race":
		g.fx_shake = Vector2.ZERO
		return
	var lx := maxf(214.0, dw + 132)
	var lw := 330.0 if knocks else 290.0
	if part != 1:
		Lino.block(n, Rect2(lx, top + 24, lw, 116 if knocks else 64), Lino.PAPER, 3, {"line": Lino.INK})
		Lino.text(n, "lap %d/%d" % [g.lap_no, laps], Vector2(lx + 18, top + 68), 38, Lino.INK)
	if knocks and part != 1:
		var order: Array = all.duplicate()
		if not RaceFx.ON:
			for one in rivals:
				if one.out:
					order.append(one)
		for i in order.size():
			var one: Racer = order[i]
			var pic := (Lino.my_top(g.car_id) if one == you else Lino.top_pic(one.id))
			var px := Vector2(lx + 18 + i * 60, top + 82)
			if pic != null:
				n.draw_texture_rect(pic, Rect2(px, Vector2(48, 48)), false, Color(1, 1, 1, 0.22 if one.out else 1.0))
			if one == you:
				n.draw_rect(Rect2(px - Vector2(2, 3), Vector2(52, 54)), Lino.RED, false, 5.0)
			if one.out:
				Lino.icon(n, "x", px + Vector2(24, 24), 1.0, Lino.RED)
	var y := top + (152.0 if knocks else 92.0)
	var ga := t - gone_t
	var moment := RaceFx.ON and ga <= RaceFx.GONE_LEN
	var slot := knocks and (last and cut_lap < laps or moment and ga >= RaceFx.CUT + RaceFx.LAST_AT)  # (RaceFx.gone's card takes the same place)
	if part == 0:
		return  # (the rest is drawn on its own: _place_alone)
	slot_y = move_toward(slot_y, 76.0 if slot else 0.0, g.get_process_delta_time() * 380.0)
	if last and knocks and cut_lap < laps and not moment:
		Lino.block(n, Rect2(lx, y, 288, 64), Lino.RED, 5, {"n": 3})
		Lino.text(n, "last one is out", Vector2(lx + 144, y + 45), 38, Lino.PAPER, 0)
	y += slot_y
	if t > 2.0 and all.size() > 1:  # (the gap: a word for which side, the number only its size; red behind)
		var gp := _between(you, all[1]) if at == 0 else _between(all[at - 1], you)
		Lino.block(n, Rect2(lx, y, 290, 104), Lino.PAPER, 7, {"line": Lino.INK})
		Lino.cap(n, _gap_word(at), Vector2(lx + 18, y + 38), 28, Lino.INK)
		Lino.text(n, "%.1f s" % gp, Vector2(lx + 18, y + 90), 46, Lino.INK if at == 0 else Lino.RED)
		y += 116.0
	hud_low = y
	var s := ""
	var na := 1.0
	if t - news_t < 3.0:
		s = news
		na = smoothstep(0.0, 0.2, t - news_t) * (1.0 - smoothstep(2.6, 3.0, t - news_t))
	elif all[0] != you and all[0].in_t >= 0.0:
		s = "%s is in" % all[0].title
	if moment:
		if knocks:  # (it stands in its place in the row until the knife, then falls out of it)
			RaceFx.falling(n, ga - RaceFx.CUT, Vector2(lx + 18 + gone_slot * 60, top + 82), Lino.top_pic(gone_id))
		var nxt: Racer = all[-1] if not all.is_empty() else null
		var nm := "" if nxt == null or nxt == you else String(nxt.title)
		g.fx_shake = RaceFx.gone(n, ga, top, g.view, gone_id, gone_title, nm, lx)
		return
	g.fx_shake = Vector2.ZERO
	if s != "":
		var w := Lino.width(s, 34) + 40
		Lino.block(n, Rect2(lx, y, w, 56), Color(Lino.INK, na), 6, {"n": 2})
		Lino.text(n, s, Vector2(lx + 20, y + 40), 34, Color(Lino.PAPER, na))
		hud_low = y + 68.0  # (the rivals' markers keep below the news too)


## Speed switch (docs/perf-60fps-plan.md fix 8): the place, lap and gap panel is drawn on a layer of its own, drawn
## again only when what it shows changes or while it moves (a frame of the HUD cost ~1.2 ms on the phone, most of it this
## panel). False: drawn with the rest of the HUD every frame.
const PLACE_ALONE := true
var place_node: Node2D
var place_key: Array = []
var gap_node: Node2D  # (what is under it: the red line, the gap, the news, a car thrown out; changes often)
var gap_key: Array = []


func _place_alone(n: Node2D, top: float, shown: bool) -> void:
	if place_node == null:
		place_node = (n.get_script() as GDScript).new()
		place_node.set("draw_fn", func(c: Node2D) -> void: _draw_place(c, g._top(), 0))
		n.add_sibling(place_node)
		n.get_parent().move_child(place_node, n.get_index())  # (under the rest of the HUD, as it was drawn first)
		gap_node = (n.get_script() as GDScript).new()
		gap_node.set("draw_fn", func(c: Node2D) -> void: _draw_place(c, g._top(), 1))
		n.add_sibling(gap_node)
		n.get_parent().move_child(gap_node, place_node.get_index() + 1)
	if place_node.visible != shown:
		place_node.visible = shown
		gap_node.visible = shown
	if not shown:
		place_key = []
		gap_key = []
		return
	var key: Array = [phase, top, g.view, g.lap_no, t > 2.0, cut_lap]
	for one in all:
		key.append(one)  # (the racer itself: in a duel both cars can be the same model)
	for one in rivals:
		key.append(one.out)
	if key != place_key:
		place_key = key.duplicate()
		place_node.queue_redraw()
	if phase == "race":
		var at := all.find(you)
		if t > 2.0 and all.size() > 1:
			key.append("%.1f" % (_between(you, all[1]) if at == 0 else _between(all[at - 1], you)))
		key.append(all[0].in_t >= 0.0)
		key.append(news)
		var moving := t - news_t < 3.0 or (RaceFx.ON and t - gone_t <= RaceFx.GONE_LEN) or t < 2.2
		var last := at == all.size() - 1 and all.size() > 1 and t > 2.0
		var slot := knocks and (last and cut_lap < laps)
		if moving or not is_equal_approx(slot_y, 76.0 if slot else 0.0):
			key.append(Engine.get_process_frames())  # (moving: drawn every frame)
	if key != gap_key:
		gap_key = key
		gap_node.queue_redraw()


## Where a rival is, when it is off the screen: its car in a small block at the edge, pointing at it, and how far off.
## (Of several, only the one in front of you and the one behind.)
func _draw_mark(n: Node2D, one: Racer) -> void:
	var delta: float = g.get_process_delta_time()
	var d: Vector2 = (one.rival.at.pos - g.cam.get_screen_center_position()).rotated(-g.cam_rot)
	d.y *= sin(g.PITCH)
	d *= g._drive_zoom()
	var half: Vector2 = g.view * 0.5
	var shown := not one.out and absi(all.find(one) - all.find(you)) == 1 and (absf(d.x) > half.x + 20.0 or absf(d.y) > half.y + 20.0)
	one.mark_a = move_toward(one.mark_a, 1.0 if shown else 0.0, delta * 5.0)
	if one.mark_a <= 0.0:
		one.mark_at = Vector2.ZERO
		return
	var box_top := maxf(g._top() + 300.0, hud_low + 96.0)  # (a marker and its arrow stay clear of the blocks at the top)
	var low := 140.0 + (240.0 if t - gone_t <= RaceFx.GONE_LEN else 0.0)  # (above the small "out" card while it is up)
	var box := Rect2(Vector2(84.0, box_top), Vector2(g.view.x - 168.0, g.view.y - box_top - low))
	var c := box.get_center()
	var way := (d + half - c).normalized()
	var k := minf(box.size.x * 0.5 / maxf(absf(way.x), 0.001), box.size.y * 0.5 / maxf(absf(way.y), 0.001))
	var want := c + way * k
	one.mark_at = want if one.mark_at == Vector2.ZERO else one.mark_at.lerp(want, 1.0 - exp(-delta * 9.0))
	var a := one.mark_a
	var r := Rect2(one.mark_at - Vector2(55, 59), Vector2(110, 118))
	var tip := one.mark_at + way * Vector2(80.0, 84.0)
	var side := way.orthogonal() * 18.0
	n.draw_colored_polygon(PackedVector2Array([one.mark_at + way * 50.0 + side, tip, one.mark_at + way * 50.0 - side]), Color(Lino.INK, a))
	Lino.block(n, r, Color(Lino.INK, a), 5, {"n": 2})
	var pic := Lino.top_pic(one.id)
	if pic != null:
		n.draw_texture_rect(pic, Rect2(r.position + Vector2(23, 6), Vector2(64, 64)), false, Color(1, 1, 1, a))
	Lino.text(n, "%d m" % int(one.rival.at.pos.distance_to(g.pos) / 17.0), r.position + Vector2(55, 104), 32, Color(Lino.PAPER, a), 0)
