extends RefCounted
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
var phase := "wait"  # wait (for a hold), count, race, over (you are in, or out: rolling to a stop)
var t := 0.0  # s in this phase
var cut_lap := 1  # the lap whose last car goes next
var news := ""
var news_t := -9.0
var roll_from := 0.0
var won := false
var place := 1  # at the end
var through := false  # and good enough
var fell := 0  # the lap you went out on (0: you didn't)
var opens := ""  # what it opened, in a line
var leads := false  # and the menu has it to show
var prize := false  # the rival's car is won with it, for the first time
var beaten := false  # and whether it was won before this go
var my_time := 0.0
var lap_from := 0.0  # when this lap of yours began
var best_lap := INF
var gap := 0.0  # at the end, s
var noted := false
var back_t := -1.0  # s since a corner was cut (-1: none): the car is put back where it left the road
var air: Array[Wash.Car] = []  # yours, then the rivals': what hangs in the air makes way for them
var touched := {}  # who touched whom, and when last
var scraped := -9.0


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
func _lap_for(id: String) -> float:
	var order: Array = g.Vehicles.ORDER
	var its: Array = Rival.Driver.laps(id, g._lines())
	var more: float = HARDER.get(g._lines(), 0.0)
	var my: Array = Rival.Driver.laps(you.id, g._lines()).map(func(s: float) -> float: return s + more)
	if not knocks:
		return lerpf(its[1], lerpf(my[1], my[0], HELD), clampf((float(my[1]) - float(its[1])) / APART, 0.0, 1.0)) * DUEL_PACE
	var first: float = Rival.Driver.laps(order[0], g._lines())[0] + more
	var yours := first + (float(my[0]) - first) * 0.85  # (measured: you get less out of a strong car than they do)
	var them := field(order, you.id, g._lines())
	if id == them[0]:
		return maxf(float(its[0]) + EASY, yours + FIRST_OUT) * PACE
	var above := them.slice(1).filter(func(c: String) -> bool: return order.find(c) > order.find(you.id))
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
	best_lap = INF
	lap_from = 0.0
	noted = false
	back_t = -1.0
	fell = 0
	beaten = g.Vehicles.won(g._load(), rivals[0].id)
	touched.clear()


## The hold, or the retry, sets the count going; true once it is over.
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
		g._input_side()  # (the hold that started it is let go of meanwhile)
		var was := ceili(COUNT - t)
		t += delta
		if ceili(COUNT - t) != was and t < COUNT:
			g._play("clip", -4.0, 0.8, false)


## The smoke in the air goes on, though nobody is moved on.
func drift_on(delta: float) -> void:
	_stir()
	for one in rivals:
		one.rival.drift_on(delta)


func step(delta: float) -> void:
	t += delta
	_hear()
	var seen := {}  # (what the rivals mind of one another)
	for one in all:
		seen[one] = [one.far, one.rival.at.wide(), one.rival.at.speed] if one.rival != null else [one.far, _my_wide(), g.speed]
	for one in rivals:
		_drive(one, seen, delta)
	_touch(delta)
	if back_t >= 0.0:
		_put_back(delta)
	if phase == "over":
		_roll_on()
		g.speed = minf(g.speed, roll_from * (1.0 - smoothstep(0.0, ROLL, t)))
		if not noted and t > (2.4 if won else 1.6) and g.overlay == null:
			noted = true
			_write_up()
		return
	you.far = _along(g.pos, g.at_i) + (g.lap_no - 1) * _round()
	for one in all:
		while one.times.size() * EACH <= one.far:
			one.times.append(t)
		if one.rival != null and one.in_t < 0.0 and one.far >= laps * _round():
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
		r.at.ease = 1.0
		if knocks and phase == "race" and one.far > you.far:
			r.at.ease = 1.0 - WAITS * smoothstep(1.5, 4.0, _between(one, you))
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
	return g.lap_no > nth if one.rival == null else one.far >= nth * _round()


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
		_finish(false)
		return
	last.rival.at.stopping = true
	news = "The %s is out" % last.title
	news_t = t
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
	if i + 1 >= a.times.size():
		return 0.0
	return maxf(0.0, t - lerpf(a.times[i], a.times[i + 1], k - i))


## Round again: how long that one took.
func lap_done() -> void:
	best_lap = minf(best_lap, t - lap_from)
	lap_from = t


## You are over the line for the last time.
func mine_done() -> void:
	lap_done()
	you.far = laps * _round()
	place = 1
	var first := INF
	var next := INF
	for one in rivals:
		if one.out:
			continue
		if one.in_t >= 0.0:
			place += 1
			first = minf(first, one.in_t)
		else:
			next = minf(next, _between(you, one))
	gap = next if place == 1 else t - first
	_finish(place == 1)


func _finish(first: bool) -> void:
	won = first
	opens = ""
	leads = false
	through = knocks and fell == 0 and place <= THROUGH
	if through:
		_keep_place()
	prize = won and not knocks and _take_car()
	leads = leads or prize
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
	if into > 0.0:
		var hard := (1.0 + SPRINGY) * into / both
		var swing := _kick(a, n * hard * one.light, at)
		if one == you:
			g.slip_v += swing
		else:
			a.slide["w"] = float(a.slide["w"]) + swing
		b.slide["w"] = float(b.slide["w"]) + _kick(b, -n * hard * two.light, at)
		if g.clock - float(touched.get(key, -9.0)) > 0.25 and into > 12.0 and at.distance_squared_to(g.pos) < 900.0 * 900.0:
			var heavy := clampf(into / 260.0, 0.0, 1.0)
			g.hit_sound("car", at, heavy)
			if one == you:
				Game.vibrate(int(lerpf(8.0, 45.0, heavy)))
				g.jolt_t = g.clock
				g.jolt_k = lerpf(0.05, 0.45, heavy)
	if one == you and absf(rel.dot(n.orthogonal())) > 50.0 and g.clock - scraped > 0.7:
		scraped = g.clock
		g._play_at("scrape", at, -12.0)
	touched[key] = g.clock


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
func _take_car() -> bool:
	var cfg: ConfigFile = g._load()
	var id := rivals[0].id
	if g.Vehicles.won(cfg, id):
		return false
	var before := Ladder.opened(cfg)
	var mine_now: Array = (cfg.get_value("garage", "won", []) as Array).duplicate()
	mine_now.append(id)
	cfg.set_value("garage", "won", mine_now)
	opens = Ladder.news(cfg, before)
	cfg.set_value("news", "cars", Ladder.due(cfg, "cars") + [id])  # (it comes to the pit the next time you are there: garage.gd)
	cfg.save(g.SAVE)
	return true


## Your best place in this map's elimination, saved at once (what comes after it will open by it).
func _keep_place() -> void:
	var cfg: ConfigFile = g._load()
	if place < int(cfg.get_value("knockout", g._lines(), 9)):
		var before := Ladder.opened(cfg)
		var new_map := int(cfg.get_value("knockout", g._lines(), 9)) > THROUGH
		cfg.set_value("knockout", g._lines(), place)
		opens = Ladder.news(cfg, before)
		leads = opens != ""
		if new_map and g._lines() == Ladder.ORDER[-1]:
			opens = "That was the last map."
		cfg.save(g.SAVE)


func _write_up() -> void:
	var title := "you won"
	var by := "by %.2f s" % gap
	if fell > 0:
		title = "you are out"
		by = "last over the line on lap %d" % fell
	elif not won and knocks:
		title = "you're through" if through else "you came %s" % PLACES[place - 1]
		by = "%s, %.2f s behind" % [PLACES[place - 1], gap] if through else "the first two get through"
	elif not won:
		title = "the %s won" % rivals[0].title
	var note := PauseNote.new()
	g.overlay = note
	g.ui.add_child(note)
	note.setup(g, false, "race", {"won": won or through, "title": title, "by": by, "again": "hold to race again" if knocks else "hold to duel again",
		"time": g.clock_text(my_time), "lap": g.clock_text(best_lap) if best_lap < INF else "none", "opens": opens, "go": leads})
	if prize:
		g._play("stamp", -4.0)
	g.pause_btn.visible = false


# ---------------------------------------------------------------- on the screen

func draw(n: Node2D) -> void:
	var font: Font = g.ui_font()
	var top: float = g._top()
	var pen: Color = g.PEN
	if phase in ["race", "over"] and g.overlay == null:
		_draw_place(n, font, top, pen)
	match phase:
		"wait":
			if g.first and g.city.todo.is_empty():
				var lines := ["Finish 1st or 2nd.", "After laps 1 and 2, the last one is out."]
				if not knocks:
					lines = ["Two laps against the %s." % rivals[0].title, "The first over the line wins." if beaten else "Win, and it's yours."]
				g._mid(n, "hold to start", g.view.y * 0.3, 60, pen)
				g._mid(n, lines[0], g.view.y * 0.3 + 52.0, 28, Color(pen, 0.8))
				g._mid(n, lines[1], g.view.y * 0.3 + 88.0, 28, Color(pen, 0.8))
		"count":
			var left := ceili(COUNT - t)
			var age := fposmod(t, 1.0)
			if left > 0:
				g._mid(n, str(left), g.view.y * 0.3, int(120.0 + 60.0 * (1.0 - smoothstep(0.0, 0.16, age))), Color(g.RED_INK, 1.0 - smoothstep(0.75, 1.0, age)))
		"race":
			g._patch(n, Vector2(g.view.x * 0.5, top + 46.0), Vector2(92.0, 36.0), 1.0)
			g._mid(n, "lap %d of %d" % [g.lap_no, laps], top + 56.0, 34, pen)
			if t < 0.8:
				g._mid(n, "Go!", g.view.y * 0.3, 120, Color(g.RED_INK, 1.0 - smoothstep(0.4, 0.8, t)))
			if back_t >= 0.0:
				g._mid(n, "Corner cut, back to the road", g.view.y * 0.38, 38, Color(g.RED_INK, smoothstep(0.0, 0.15, back_t) * (1.0 - smoothstep(1.8, 2.2, back_t))))
			elif g.lost > 0.5:
				g._mid(n, "Go back to the road", g.view.y * 0.38, 40, Color(pen, smoothstep(0.5, 0.7, g.lost)))
			_draw_news(n, font, top)
			for one in rivals:
				_draw_mark(n, font, one)
		"over":
			if g.overlay == null:
				var a := smoothstep(0.0, 0.2, t)
				var s := "You win!"
				if fell > 0:
					s = "You're out"
				elif not won:
					s = PLACES[place - 1] + " place" if knocks else "The %s wins" % rivals[0].title
				g._patch(n, Vector2(g.view.x * 0.5, g.view.y * 0.28), Vector2(230.0, 90.0), a)
				g._mid(n, s, g.view.y * 0.29, 76 if won else 60, Color(g.RED_INK if won or through or fell > 0 else BLUE, a))
	g._draw_paper(n)


## Your place, and how far off the car in front is (or the next one, when you lead).
func _draw_place(n: Node2D, font: Font, top: float, pen: Color) -> void:
	var at := all.find(you) if phase == "race" else place - 1
	g._patch(n, Vector2(112.0 if knocks else 86.0, top + 62.0), Vector2(130.0 if knocks else 96.0, 56.0), 1.0)
	g._text(n, font, PLACES[at], Vector2(30.0, top + 66.0), 58, g.RED_INK if at == 0 else pen)
	if phase != "race" or all.size() < 2:
		return
	if knocks:
		g._text(n, font, "of %d" % all.size(), Vector2(40.0 + font.get_string_size(PLACES[at], HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x, top + 66.0), 28, Color(pen, 0.7))
	if t > 2.0:
		var s := "%.1f s ahead" % _between(you, all[1]) if at == 0 else "%.1f s behind" % _between(all[at - 1], you)
		if knocks and at > 0:
			s += " the " + all[at - 1].title
		g._text(n, font, s, Vector2(32.0, top + 98.0), 25, Color(pen, 0.8))


## One line under the lap: who has gone out, who is in already, or that it is you who goes next.
func _draw_news(n: Node2D, font: Font, top: float) -> void:
	var s := ""
	var col := BLUE
	var a := 1.0
	if t - news_t < 3.0:
		s = news
		a = smoothstep(0.0, 0.2, t - news_t) * (1.0 - smoothstep(2.6, 3.0, t - news_t))
	elif all[0] != you and all[0].in_t >= 0.0:
		s = "The %s is over the line" % all[0].title
	elif knocks and cut_lap < laps and all[-1] == you and t - lap_from > 5.0:
		s = "You're last. The last one goes out."
		col = g.RED_INK
	if s != "":
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		g._patch(n, Vector2(g.view.x * 0.5, top + 150.0), Vector2(w * 0.5 + 34.0, 30.0), a)
		g._mid(n, s, top + 160.0, 30, Color(col, a))


## Where a rival is, when it is off the screen: its name on a bit of paper at the edge, with an arrow, and how far off it is. (Of
## several, only the one in front of you and the one behind.)
func _draw_mark(n: Node2D, font: Font, one: Racer) -> void:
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
	var box := Rect2(Vector2(84.0, g._top() + 250.0), Vector2(g.view.x - 168.0, g.view.y - g._top() - 380.0))
	var c := box.get_center()
	var way := (d + half - c).normalized()
	var k := minf(box.size.x * 0.5 / maxf(absf(way.x), 0.001), box.size.y * 0.5 / maxf(absf(way.y), 0.001))
	var want := c + way * k
	one.mark_at = want if one.mark_at == Vector2.ZERO else one.mark_at.lerp(want, 1.0 - exp(-delta * 9.0))
	g._patch(n, one.mark_at, Vector2(62.0, 42.0), one.mark_a)
	var far := "%d m" % int(one.rival.at.pos.distance_to(g.pos) / 17.0)
	var w := font.get_string_size(one.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	g._text(n, font, one.title, one.mark_at + Vector2(-w * 0.5, 4.0), 30, Color(BLUE, one.mark_a))
	w = font.get_string_size(far, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	g._text(n, font, far, one.mark_at + Vector2(-w * 0.5, 28.0), 21, Color(BLUE, 0.75 * one.mark_a))
	var tip := one.mark_at + way * Vector2(70.0, 56.0)
	var back := way.orthogonal() * 10.0
	n.draw_polyline(PackedVector2Array([tip - way * 13.0 + back, tip, tip - way * 13.0 - back]), Color(BLUE, one.mark_a), 4.0, true)
