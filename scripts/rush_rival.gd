extends RefCounted
## The others in the checkpoint rush: on about every second or third stretch someone is waiting beyond the pumps and pulls out as
## you do. One car to beat (a duel), or five on a wide road (a race). Whoever is at the next station first gets more than a full
## tank there. What comes is settled a station ahead, so that the tag can show it and the road can be a wide one.

const Rival = preload("res://scripts/rival.gd")
const Hands = preload("res://scripts/rush_driver.gd")
const Roadside = preload("res://scripts/roadside.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const SafetyNet = preload("res://scripts/safety_net.gd")
const WIN := 0.2  # of a tank more than full for beating one car,
const PRIZES := [0.3, 0.1, 0.1]  # and for the first three of a race
const FIRST := 2  # the first stretch that can have anyone
const FIELD := 5  # how many others are in a race
const WIDE := ["highway", "industrial"]  # where one can be
const AHEAD := 440.0  # px past the pumps the first one waits,
const ROW := 105.0  # and the rows behind it
const SPREAD := [0.0, 0.05, -0.04, 0.1, 0.16]  # how much slower each of a race is
const EASE := 0.2  # how much it lets off, well ahead of you
const SPRINGY := 0.25
const SPUR := 0.3  # how much harder one drives that has dropped back
const POLICE := "shelby"  # (kept for the pursuit: never one to race against)
const HUNTED := 3  # the first stretch the police can be after you on: the fourth (rush_police.gd)
const BETTER := {"SPEED": 1.12, "ACCEL": 1.25, "STRONG_PULL": 1.1, "FLOW_TURN": 1.12}  # what its car has over yours, so that it can make up ground
const SOON := 1700.0  # px before the pumps they are put there, long before they can be seen
const PARK_X := -125.0  # a duel you won: the other car pulls in behind you at the pumps (px along the road from yours) and stays
const PARK_FROM := 420.0  # px before that spot it turns off the road


## One of them.
class One extends RefCounted:
	var car: Rival
	var hands: Hands
	var dry: Dictionary  # its numbers on a dry road
	var lost := 0.0
	var park := 0  # a duel you won: 1 on its way to the spot at the station behind yours, 2 turning in, 3 standing there
	var park_t := 0.0
	var park_secs := 1.8
	var park_len := 0.0  # px it has to go from where it turned in
	var park_v := 0.0
	var park_side := 0.0
	var park_body := 0.0


var g: Node  # rush.gd
var cars: Array[One] = []
var waiting: Array[One] = []  # standing beyond the next pumps
var asked_for := -1  # the stretch they were called for
var to_come: Array = []  # who still has to be put on the road at this station
var kinds := {}  # stretch -> "duel" or "race"
var bag: Array = []
var last := 0  # the last stretch with one
var kind := ""  # what is on now
var ran := false  # somebody was put on the road for it
var ahead_gone := 0  # how many drove out of reach in front of you
var gone := false  # past the station: they only drive off
var over := 0.0  # s since you drove on after that
var t := 0.0  # s since they pulled out
var force := ""  # (for trying it out: every stretch has this)
var ids: Array = []  # who comes next: their pictures and engines are loaded behind the drive, one after the other
var asked: Array = []
var held: Array = []
var field: Array = []  # (who is in it now)
var parked: Array[One] = []  # parked at a station behind you: kept, standing, until far behind
var end_st := {}  # the station a duel ended at
var against := ""  # who the one on now is against (field is already the next one's by the time it ends)


func setup(game: Node) -> void:
	g = game


func event_at(stretch: int) -> String:
	return kinds.get(stretch, "")


## Whether a duel or a race is on.
func racing() -> bool:
	return not cars.is_empty() and not gone and t > 0.0


## At a station: what the stretch after the one that begins here has.
func settle() -> void:
	var s: int = g.passed + 1
	if force != "":
		kinds[s] = force
	elif s < FIRST or s - last < 2 or s - last == 2 and g.rng.randf() > 0.55:
		return
	else:
		if bag.is_empty():
			bag = ["duel", "duel"]
			bag.insert(1 + g.rng.randi() % 2, "race")
			if g.cops != null:
				bag.insert(1 + g.rng.randi() % 2, "police")
		if bag[0] == "police" and (s < HUNTED or not g.keep_dry(s)):  # (too soon, or it rains then: the next time)
			kinds[s] = bag.pop_at(1) if bag.size() > 1 else "duel"
		else:
			kinds[s] = bag.pop_front()
	if kinds[s] == "race" and g.plan.stretch >= s and not g.plan.place in WIDE:
		kinds[s] = "duel"  # (that road is there already, and narrow)
	last = s
	if kinds[s] == "police":  # (its picture and engine, a file at a time)
		_want(POLICE)
		return
	var all: Array = Hands.HANDS.keys().filter(func(k: String) -> bool: return k != g.car_id and k != POLICE)
	for k in all.size():  # (shuffled, those who were in the last one at the end)
		all.append(all.pop_at(g.rng.randi() % (all.size() - k)))
	all = all.filter(func(k: String) -> bool: return not k in field) + all.filter(func(k: String) -> bool: return k in field)
	for k in mini(all.size(), FIELD) if kinds[s] == "race" else 1:
		ids.append(all[k])
		_want(ids[-1])


func _want(id: String) -> void:
	asked.append(g.CARS[id]["sheet"])
	for r: int in g.ENGINES[id].get("rpm", []):
		for w: String in ["on", "off"]:
			asked.append("res://sounds/engines/%s/%s_%d.wav" % [id, w, r])


## Someone to race against on that stretch.
func meets(stretch: int) -> bool:
	return event_at(stretch) in ["duel", "race"]


## One file at a time.
func _fetch(all := false) -> void:
	while not asked.is_empty():
		var p: String = asked[0]
		var how := ResourceLoader.load_threaded_get_status(p)
		if how == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(p)
			if not all:
				return
		elif how == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not all:
			return
		held.append(ResourceLoader.load_threaded_get(p))
		asked.pop_front()
		if not all:
			return


func leave() -> void:
	if not asked.is_empty() and ResourceLoader.load_threaded_get_status(asked[0]) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(asked[0])
	asked.clear()
	held.clear()


## At a station, while the tank fills: who is waiting there?
func at_station(_st: Dictionary) -> void:
	kind = event_at(g.passed)
	if not meets(g.passed):
		return
	while not cars.is_empty():
		if cars[0].park >= 2:  # (it has turned in or stands at this station: it stays there; one still on its way is taken off)
			parked.append(cars.pop_front())
		else:
			_off(cars[0])
	if asked_for != g.passed:  # (the station was laid too late to put them there before)
		_call(g.passed)
	while not to_come.is_empty():
		_put(_st)
	cars = waiting
	waiting = []
	ran = not cars.is_empty()
	against = cars[0].car.title if ran else ""
	ahead_gone = 0
	gone = false
	over = 0.0
	t = 0.0


## Who comes for that stretch.
func _call(stretch: int) -> void:
	asked_for = stretch
	_fetch(true)
	field = ids.slice(0, FIELD if event_at(stretch) == "race" else 1)
	ids = ids.slice(field.size())
	to_come = field.duplicate()


func _put(st: Dictionary) -> void:
	var nth := field.size() - to_come.size()
	var id: String = to_come.pop_front()
	var one := One.new()
	var row := (nth + 1) / 2
	var at: float = float(st["at"]) + AHEAD + ROW * row
	one.dry = (g.dry_hd() as Dictionary).duplicate(true)  # (it can do what yours can: in any car it is a fair one)
	one.dry["CAR_LEN"] = Vehicles.handling(id)["CAR_LEN"]
	for k: String in BETTER:
		one.dry[k] = float(one.dry[k]) * float(BETTER[k])
	one.hands = Hands.new()
	var slower := lerpf(1.06, 0.97, clampf(g.passed / 9.0, 0.0, 1.0)) + (float(SPREAD[nth]) if field.size() > 1 else 0.0)
	one.hands.learn(g, one.dry.duplicate(true), at - 120.0, slower * g.plan.quick())
	if one.hands.n < 60 or not g.car_len_px.has(g.CARS[id]["sheet"]):
		return
	one.car = Rival.new()
	one.car.at = one.hands
	one.car.g = g
	one.car.id = id
	one.car.car = g.CARS[id]
	one.car.title = String(g.CARS[id]["name"])
	one.car.turn = nth
	one.car.dress(one.hands.hd, 0.7 if field.size() == 1 else 0.4)
	var i: int = clampi(int((at - g.lens[0]) / g.STEP), 0, g.road.size() - 1)
	var way: float = g._dir_at(i)
	var half: float = g.widths[i] * 0.5
	var out := half - 34.0 if nth == 0 else half * (0.42 if nth % 2 == 1 else -0.42)
	one.car.start(g.road[i] + Vector2.from_angle(way + PI * 0.5) * float(st["side"]) * out, way, -8)
	waiting.append(one)


## Where you are among them: 1 is in front.
func place() -> int:
	var my: float = g._progress_len()
	return 1 + ahead_gone + cars.filter(func(one: One) -> bool: return one.hands.at_length() > my).size()


## The next station has been reached: in what place, and what is it worth? (Nothing when there was nobody.)
func result(_st: Dictionary) -> Dictionary:
	if not ran or gone:
		return {}
	ran = false
	gone = true
	var at := place()
	var more := (WIN if at == 1 else 0.0) if kind == "duel" else (float(PRIZES[at - 1]) if at <= PRIZES.size() else 0.0)
	var first := ""  # who got there first, when it wasn't you
	var my: float = g._progress_len()
	var best := -INF
	for one in cars:
		if one.hands.at_length() > my and one.hands.at_length() > best:
			best = one.hands.at_length()
			first = one.car.title
		if kind == "duel" and at == 1:  # (beaten: it follows you in and parks behind you, not off past you)
			one.park = 1
	end_st = _st
	return {"kind": kind, "place": at, "of": field.size() + 1, "won": at == 1, "more": more, "first": first if first != "" or at == 1 else against,
		"against": against}  # (first: it may have been taken off far ahead already, ahead_gone; a duel's is the one it was against)


func step(delta: float) -> void:
	_fetch()
	for one in parked.duplicate():
		_park(one, delta)
	var next: Dictionary = g.stops.ahead()
	if g.state == "play" and not next.is_empty() and float(next["at"]) - g._progress_len() < SOON:
		if asked_for != g.passed + 1 and meets(g.passed + 1):
			_call(g.passed + 1)
		elif not to_come.is_empty() and g.lens[g.lens.size() - 1] > float(next["at"]) + AHEAD + ROW * 3.0 + 1000.0:
			_put(next)  # (one a frame)
			if to_come.is_empty():
				held.clear()
	if cars.is_empty():
		return
	if g.state == "rest" and t <= 0.0 and g.stop.phase in ["in", "stand"]:  # (waiting, engines running)
		_hear()
		for one in cars:
			one.car._voice(delta)
		return
	t += delta
	if gone:
		over += delta
	_hear()
	var my: float = g._progress_len()
	var i: int = g.progress_i
	var right: float = (g.pos - g.road[i]).dot(Vector2.from_angle(g._dir_at(i) + PI * 0.5))
	var seen: Array = [[my, right, g.speed]]
	for one in cars:
		one.hands.grow()
		seen.append([one.hands.at_length(), one.hands.wide(), one.hands.speed])
	for k in range(cars.size() - 1, -1, -1):
		_drive(cars[k], k, seen, my, delta)
	if cars.is_empty():
		return
	for one in cars:
		_touch(g, one.hands, one)
	for a in cars.size():
		for b in range(a + 1, cars.size()):
			_touch(cars[a].hands, cars[b].hands, cars[a])


func _drive(one: One, nth: int, seen: Array, my: float, delta: float) -> void:
	var h := one.hands
	if one.park > 0 and _park(one, delta):
		return
	var others: Array = []
	for q in seen.size():
		if q != nth + 1:
			others.append([(float(seen[q][0]) - h.from_l) / Hands.STEP, seen[q][1], seen[q][2]])
	h.mind(others)
	if g.sky != null and g.WITH["slippery"]:
		g.sky.slip(h.hd, one.dry)
	# it keeps near enough for a race: a little easier when it is well ahead, harder when it has dropped back
	var lead := h.at_length() - my
	h.ease = 1.0 - EASE * smoothstep(60.0, 420.0, lead) - 0.2 * smoothstep(450.0, 1000.0, lead) + SPUR * smoothstep(0.0, 420.0, -lead)
	if gone:
		h.ease = 1.15 + 0.45 * smoothstep(0.0, 5.0, over)  # (and away, until it is out of sight: never gone while it can be seen)
	one.car.step(delta)
	_puffs(one.car)
	one.car.drift_on(delta)
	one.lost = one.lost + delta if absf(h.wide()) > 130.0 else 0.0
	if one.lost > 1.6 and not _in_view(h.pos) and not _in_view(h.way["p"][posmod(h.k, h.n)]):
		one.lost = 0.0
		one.car.put_back()
	one.car.modulate.a = move_toward(one.car.modulate.a, 1.0, delta * 2.0)
	if not _in_view(h.pos) and (h.left() < 260.0 or lead < -2400.0 or gone and (absf(lead) > 1300.0 or g.state == "play" and over > 1.0)):
		if not gone and lead > 0.0:
			ahead_gone += 1
		_off(one)


## A beaten duel's car: driven on as before until it reaches the station, then it turns in behind yours, stops and stands
## there (with its engine running) until it is far behind. True while it is not driving itself.
func _park(one: One, delta: float) -> bool:
	var st := end_st
	if st.is_empty():
		one.park = 0
		return false
	var h := one.hands
	var way: Vector2 = st["way"]
	var back: Vector2 = st["back"]
	var c: Vector2 = st["c"]
	var spot: Vector2 = c + way * PARK_X + back * (float(st["half"]) + g.stops.Sites.BACK - 27.0)
	if one.park == 1:
		var s: float = (h.pos - spot).dot(way)
		if s < -PARK_FROM:
			if s < -2600.0 and not _in_view(h.pos):  # (far behind: it would come long after you left)
				one.park = 0
			return false
		one.park = 2
		one.park_t = 0.0
		one.park_len = maxf(60.0, -s)
		one.park_v = maxf(h.speed, 120.0)
		one.park_secs = clampf(1.45 * one.park_len / one.park_v, 1.4, 2.4)
		one.park_side = (h.pos - c).dot(back)
		one.park_body = wrapf(h.heading - h.vdir, -PI, PI)
		one.car.modulate.a = 1.0
	if one.park == 2:  # (as your car pulls up at the pumps: rush_stop.gd)
		one.park_t += delta
		var u := minf(1.0, one.park_t / one.park_secs)
		var L := one.park_len
		var s2 := L * (3.0 * u * u - 2.0 * u * u * u) + one.park_v * one.park_secs * (u - 2.0 * u * u + u * u * u)
		var was := h.pos
		h.pos = c + way * (PARK_X - L + s2) + back * lerpf(one.park_side, float(st["half"]) + g.stops.Sites.BACK - 27.0, smoothstep(0.0, maxf(1.0, L - 120.0), s2))
		var moved := h.pos - was
		h.speed = moved.length() / maxf(delta, 0.001)
		if moved.length() > 0.2:
			h.vdir = lerp_angle(h.vdir, moved.angle(), 1.0 - exp(-delta * 14.0))
		if u > 0.8:
			h.vdir = lerp_angle(h.vdir, way.angle(), 1.0 - exp(-delta * 10.0))
		one.park_body *= exp(-delta * 5.0)
		if u >= 1.0:
			one.park = 3
	if one.park == 3:
		h.speed = 0.0
		h.vdir = lerp_angle(h.vdir, way.angle(), 1.0 - exp(-delta * 8.0))
		one.park_body *= exp(-delta * 8.0)
	h.heading = h.vdir + one.park_body
	h.slip = absf(one.park_body)
	h.shove = Vector2.ZERO
	one.car.coast(delta)
	_puffs(one.car)
	one.car.drift_on(delta)
	if g.state == "play" and not _in_view(h.pos) and (g._progress_len() - h.at_length() > 1300.0 or h.pos.distance_to(g.pos) > 1600.0):
		if parked.has(one):
			parked.erase(one)
			one.car.leave()
			for n: Node in [one.car.low, one.car.high, one.car]:
				n.queue_free()
			g.page_bits.append({"node": one.car.ground, "len": g._progress_len() + 600.0})
		else:
			_off(one)
	return true


func _in_view(p: Vector2) -> bool:
	return p.distance_squared_to(g.pos) < 2200.0 * 2200.0 and Rect2(Vector2.ZERO, g.view).grow(160.0).has_point(g._on_screen(p))


## Only the two nearest engines are heard (race.gd).
func _hear() -> void:
	var near := cars.duplicate()
	near.sort_custom(func(a: One, b: One) -> bool: return a.hands.pos.distance_squared_to(g.pos) < b.hands.pos.distance_squared_to(g.pos))
	for k in near.size():
		near[k].car.heard = k < 2


func _off(one: One) -> void:
	cars.erase(one)
	one.car.leave()
	for n: Node in [one.car.low, one.car.high, one.car]:
		n.queue_free()
	g.page_bits.append({"node": one.car.ground, "len": g._progress_len() + 600.0})  # (its marks stay on the paper until that is gone)


func _outline(p: Vector2, way: float, long: float, wide: float) -> PackedVector2Array:
	var f := Vector2.from_angle(way) * long * 0.46
	var s := Vector2.from_angle(way).orthogonal() * wide * 0.82
	return PackedVector2Array([p + f + s, p + f - s, p - f - s, p - f + s])


## Two cars in the same place (race.gd _meet, for two of one weight).
func _touch(a: Variant, b: Variant, one: One) -> void:
	if g.state != "play" or b.pos.distance_squared_to(a.pos) > 10000.0:
		return
	var way := Roadside.apart(_outline(a.pos, a.heading, a.hd["CAR_LEN"], g.hd["CAR_R"]), _outline(b.pos, b.heading, b.hd["CAR_LEN"], g.hd["CAR_R"]))
	if way == Vector2.ZERO:
		return
	var n := way.normalized()
	var out := minf(way.length(), 6.0)
	a.pos += n * out * 0.5
	b.pos -= n * out * 0.5
	var rel: Vector2 = Vector2.from_angle(a.vdir) * a.speed + a.shove - Vector2.from_angle(b.vdir) * b.speed - b.shove
	var into := -rel.dot(n)
	var heavy := clampf(into / 260.0, 0.0, 1.0)
	var heard: bool = is_same(a, g) and g.fresh_knock("rival %d" % one.get_instance_id(), heavy)  # (asked on every touch)
	if into <= 0.0:
		return
	var kick := n * (1.0 + SPRINGY) * into * 0.5
	for c: Variant in [a, b]:
		var k: Vector2 = kick if is_same(c, a) else -kick
		var ahead := Vector2.from_angle(c.vdir)
		var along := k.dot(ahead)
		c.speed = clampf(c.speed + along, 0.0, maxf(c.speed, float(c.hd["SPEED"]) * 1.06))
		c.shove = (c.shove + k - ahead * along).limit_length(130.0)
	if heard:
		g.hit_sound("car", (g.pos + b.pos) * 0.5, heavy)
		Game.vibrate(int(lerpf(8.0, 45.0, heavy)))
		g.jolt_t = g.clock
		g.jolt_k = lerpf(0.05, 0.45, heavy)


## Fewer puffs while the frames run late, as in a race (safety_net.gd; race.gd sets its rivals' the same way).
func _puffs(car: Rival) -> void:
	if car.haze == null:
		return
	var d: float = car.fx_base * SafetyNet.puffs()
	if car.haze.density != d:
		car.haze.density = d
		if car.trail != null:
			car.trail.set("density", d)
