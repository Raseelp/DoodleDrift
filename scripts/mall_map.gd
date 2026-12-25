extends "res://scripts/city_map.gd"
## The parking lot: one long lap all round a shopping mall on a busy day (lot_land.gd), where others drive too. They come
## out of their bays, go a way round the lap, in either direction, and park again; which, when and where to is chance. They keep
## their side, brake for you and hoot; run into, they are knocked aside. The rest is the city's (city_map.gd).

const MadeAhead = preload("res://scripts/made_ahead.gd")
const Mall = preload("res://scripts/lot_land.gd")
const Cars = preload("res://scripts/traffic_kit.gd")
const MANY := 18  # how many come and go,
const AT_ONCE := 9  # and how many of them are out of their bays at the same time
const LANE := 43.0  # how far from the middle of the road they keep
const RISE := 0.487  # how far up the page a thing is drawn for each px it is off the ground (the camera's slant)
const FAIR := 430.0  # none pulls out nearer to you than this

var traffic: Array = []  # {kind, node, stop (its brake lamps), phase, at, ang, v, ...}
var walkers: Array = []  # those of the people who go about (the cars wait for them)
var life: Node2D  # what moves on the ground: shadows, water, pigeons
var birds: Array = []  # {home, p, v, t (in the air since), h}
var luck := RandomNumberGenerator.new()
var honk_t := -9.0


func _place() -> City:
	return Mall.new(self)


func _laps() -> int:
	return 1


func _lines() -> String:
	return "mall"


func _hint() -> String:
	return "Follow the road. Look out for other cars."


func _pale() -> float:
	return 0.14


## (fuller colour than elsewhere: less of the paper comes through the wash)
func _inked(code: String) -> String:
	var was := "clamp(0.28 + t.g * 0.5 + shade * 0.3, 0.0, 1.0)"
	assert(code.contains(was))
	return code.replace(was, "clamp(0.37 + t.g * 0.52 + shade * 0.28, 0.0, 1.0)").replace("(1.0 - t.g) * 0.1)", "0.1 + (1.0 - t.g) * 0.14)")


func _amb_name() -> String:
	return "mall"


func _ready() -> void:
	luck.randomize()
	super._ready()
	save_as = "mall2"  # (a new route: times and ghosts of its own)
	life = DrawNode.new()
	life.draw_fn = _draw_life
	world.add_child(life)
	world.move_child(life, street.layer.get_index() + 1)


func _laying() -> bool:
	if city.build():
		return true
	if traffic.is_empty():
		_people_walk()
		_fill_traffic()
		_perch()
		return true
	return super._laying()


func _reset() -> void:
	super._reset()
	for t: Dictionary in traffic:  # none stands in the way of a new start
		if (t["at"] as Vector2).distance_to(pos) < 700.0 and not t["phase"] in ["park", "loop"]:
			_to_bay(t)


# ---------------------------------------------------------------- those who walk

## Where they walk: from, to.
func _walks() -> Array:
	return [[Vector2(1000, 560), Vector2(1400, 560)], [Vector2(1780, 600), Vector2(2040, 600)], [Vector2(1534, 780), Vector2(1534, 1010)], [Vector2(2150, 820), Vector2(2420, 820)], [Vector2(2730, 1868), Vector2(2925, 1868)], [Vector2(2900, 1166), Vector2(2900, 1380)], [Vector2(3840, 100), Vector2(4110, 100)], [Vector2(1400, -1290), Vector2(1400, -1066)], [Vector2(-910, 1060), Vector2(-600, 1060)], [Vector2(-400, 3360), Vector2(-400, 3640)], [Vector2(1900, 3360), Vector2(1900, 3630)], [Vector2(2660, 2700), Vector2(2940, 2700)], [Vector2(-580, 3340), Vector2(400, 3340)], [Vector2(1300, 3340), Vector2(2600, 3340)], [Vector2(-600, 832), Vector2(-280, 832)], [Vector2(3780, 685), Vector2(4280, 685)], [Vector2(4120, 280), Vector2(4860, 280)],
		[Vector2(1510, 150), Vector2(1510, 760)], [Vector2(420, 676), Vector2(980, 676)], [Vector2(980, 986), Vector2(420, 986)], [Vector2(600, 60), Vector2(1330, 60)], [Vector2(1700, 34), Vector2(2230, 34)], [Vector2(2450, 880), Vector2(2940, 880)], [Vector2(1820, 2092), Vector2(2350, 2092)],
		[Vector2(1240, 980), Vector2(1960, 980)], [Vector2(84, 200), Vector2(84, 1100)]]


## A roof one can drive under.
func _roofed() -> Rect2:
	return Rect2(404, 1744, 372, 170)


func _fountain() -> Vector2:
	return Vector2(1590, 1250)


## Some of the people go to and fro between the mall and their cars, a few with a trolley before them or bags in hand.
func _people_walk() -> void:
	var paths := _walks()
	if race != null:  # (nobody crosses the road then)
		paths = paths.filter(func(p: Array) -> bool: return _beside(p))
	for k in 64:
		var path: Array = paths[k % paths.size()]
		var off := Vector2(luck.randf_range(-13, 13), luck.randf_range(-13, 13))
		var a: Vector2 = path[0] + off
		var b: Vector2 = path[1] + off
		city.person(a.lerp(b, luck.randf()))
		var p: Dictionary = crowd.people[-1]
		walkers.append(p)
		p["from"] = a
		p["to"] = b
		p["pace"] = luck.randf_range(17.0, 30.0)
		var segs: PackedVector2Array = p["segs"]
		if k % 3 == 0:  # (a trolley)
			for e: Array in [[7, -9, 9, -3], [9, -3, 17, -3], [17, -3, 19, -9], [7, -9, 19, -9], [10, -3, 10, 0], [16, -3, 16, 0], [11, -9, 12, -3], [15, -9, 14.5, -3], [4, -11, 7, -9]]:
				segs.append_array([Vector2(e[0], e[1]), Vector2(e[2], e[3])])
		elif k % 3 == 1:  # (bags)
			for x: float in [-5.0, 5.0]:
				for e: Array in [[-2, -6, 2, -6], [2, -6, 2, -1], [2, -1, -2, -1], [-2, -1, -2, -6], [0, -8, 0, -6]]:
					segs.append_array([Vector2(x + e[0], e[1]), Vector2(x + e[2], e[3])])
		p["segs"] = segs


# ---------------------------------------------------------------- those who drive

func _fill_traffic() -> void:
	var bays: Array = city.open_bays
	for b: Dictionary in bays:
		b["who"] = -1
	var kinds := ["hatch", "sedan", "taxi", "suv", "auto", "van", "minivan", "estate", "pickup", "classic", "hatch", "auto"]
	var many := clampi(bays.size() - 3, 0, MANY)
	var loops: Array = city.loops
	if race != null:  # (nor drives on it)
		loops = loops.filter(func(l: Array) -> bool: return _beside(Array(l[2]) + [l[2][0]]))
	for k in many + loops.size():
		var kind: String = kinds[luck.randi() % kinds.size()]
		var tint: Color = Cars.PAINTS[luck.randi() % Cars.PAINTS.size()]
		var ring: Array = loops[k - many] if k >= many else []
		if not ring.is_empty():
			kind = ring[0]
			tint = ring[1]
		if kind == "auto" and ring.is_empty():
			tint = [Color(0.96, 0.76, 0.26), Color(0.36, 0.6, 0.42)][luck.randi() % 2]
		var node := Node2D.new()
		world.add_child(node)
		world.move_child(node, towers.layer.get_index())
		var pen := Ink.new(depth, {}, luck)
		Cars.draw(pen, kind, Vector2.ZERO, 0.0, tint)
		pen.build(node, towers.mat)
		var stop := Node2D.new()
		node.add_child(stop)
		var red := Ink.new(depth, {}, luck)
		var tail := -float(Cars.LONG[kind]) - 0.6
		for e: float in [-1.0, 1.0]:
			var w := float(Cars.WIDE[kind])
			Cars._flat(red, [Vector2(tail, e * w * 0.45), Vector2(tail, e * w * 0.95)], 9.0, 15.0, Color(1.0, 0.2, 0.16), PI)
			red.line(Vector2(tail + 1.6, e * w * 0.45), Vector2(tail + 1.6, e * w * 0.95), 15.4, 15.4, 2.4, Color(1.0, 0.2, 0.16), 0.0)
		red.build(stop, towers.mat)
		stop.visible = false
		var t := {"n": traffic.size(), "kind": kind, "node": node, "stop": stop, "phase": "park", "at": Vector2.ZERO, "ang": 0.0, "v": 0.0, "bay": -1, "k": 0.0, "dir": 1, "path": PackedVector2Array(), "gone": 0.0, "wait": 0.0, "stuck": 0.0,
			"off": Vector2.ZERO, "offv": Vector2.ZERO, "spin": 0.0, "spinv": 0.0, "hit": -9.0, "cruise": luck.randf_range(105.0, 165.0)}
		traffic.append(t)
		if not ring.is_empty():  # (a bus in its station, a fork-lift in the yard: round and round)
			t["phase"] = "loop"
			t["path"] = _round(City._smooth(ring[2], true, 12.0))
			t["cruise"] = ring[3]
			t["gone"] = float((t["path"] as PackedVector2Array).size()) * 12.0 * (float(ring[4]) if ring.size() > 4 else (k % 2) * 0.5)
			_go_on(t, 0.0, 1)
			continue
		_to_bay(t)
		t["wait"] = luck.randf_range(0.0, 14.0)
		if k < 6 and race == null:  # (some are on their way already)
			_set_out(t, true)


## Whether the way from corner to corner of `at` stays off the lap.
func _beside(at: Array) -> bool:
	for k in at.size() - 1:
		var many := ceili((at[k] as Vector2).distance_to(at[k + 1]) / 60.0)
		for j in many + 1:
			if city.off_lap((at[k] as Vector2).lerp(at[k + 1], j / float(maxi(1, many)))) < City.ROAD + 35.0:
				return false
	return true


func _free_bay(from_k: float, dir: int) -> int:
	var bays: Array = city.open_bays
	var n: int = city.way.size()
	var fit: Array = []
	for j in bays.size():
		var far := posmod((int(bays[j]["k"]) - int(from_k)) * dir, n)
		if int(bays[j]["who"]) < 0 and far > 55 and far < 420:
			fit.append(j)
	return fit[luck.randi() % fit.size()] if not fit.is_empty() else -1


## Straight into a bay that nobody sees.
func _to_bay(t: Dictionary) -> void:
	var bays: Array = city.open_bays
	var best := -1
	for tries in 40:
		var j := luck.randi() % bays.size()
		if int(bays[j]["who"]) < 0 and (bays[j]["at"] as Vector2).distance_to(pos) > 260.0:
			best = j
			break
	if best < 0:
		return
	if int(t["bay"]) >= 0:
		bays[t["bay"]]["who"] = -1
	bays[best]["who"] = int(t["n"])
	t["bay"] = best
	t["phase"] = "park"
	_rest_in(t)


func _rest_in(t: Dictionary) -> void:
	var b: Dictionary = city.open_bays[t["bay"]]
	if t["phase"] != "in":  # (put there; one that has driven in stands as it stopped, and _settle does the rest)
		t["at"] = b["at"]
		t["ang"] = b["ang"]
		t.erase("front")
	t["phase"] = "park"
	t["v"] = 0.0
	t["wait"] = luck.randf_range(3.0, 16.0)
	t["stop"].visible = false


## A point of its side of the road, and which way it goes there.
func _lane(k: float, dir: int) -> Array:
	var n: int = city.way.size()
	var i := posmod(int(floorf(k)), n)
	var f := k - floorf(k)
	var u: Vector2 = (city._dir(i) as Vector2).lerp(city._dir(i + 1), f).normalized() * dir
	var p: Vector2 = (city._at(i) as Vector2).lerp(city._at(i + 1), f)
	return [p + _left(u) * LANE, u]


static func _left(u: Vector2) -> Vector2:
	return Vector2(u.y, -u.x)


static func _bend(a: Vector2, ua: Vector2, b: Vector2, ub: Vector2, ease_: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 25:
		out.append(a.bezier_interpolate(a + ua * ease_, b - ub * ease_, b, k / 24.0))
	return out


## Out of its bay and off. `already`: it is on the road when you come.
func _set_out(t: Dictionary, already := false) -> void:
	var bays: Array = city.open_bays
	var b: Dictionary = bays[t["bay"]]
	var dir := 1 if luck.randf() < 0.62 else -1
	var to := _free_bay(float(b["k"]), dir)
	if to < 0:
		t["wait"] = 3.0
		return
	b["who"] = -1
	bays[to]["who"] = int(t["n"])
	t["bay"] = to
	t["dir"] = dir
	t["gone"] = 0.0
	t.erase("front")
	t["acc"] = 0.0
	if already:
		t["phase"] = "road"
		t["k"] = float(b["k"])
		t["v"] = t["cruise"]
		return
	var k := float(b["k"]) - dir * 10.0
	var l := _lane(k, dir)
	var nose := Vector2.from_angle(b["ang"])
	t["path"] = _bend(b["at"], -nose, l[0], -(l[1] as Vector2), 72.0)  # (backwards)
	t["long"] = _long(t["path"])
	t["k"] = k
	t["phase"] = "out"


func _drive_traffic(delta: float) -> void:
	var n: int = city.way.size()
	var out := 0
	for t: Dictionary in traffic:
		if not t["phase"] in ["park", "loop"]:
			out += 1
	for t: Dictionary in traffic:
		var want := 0.0
		match t["phase"]:
			"park":
				_settle(t, delta)
				t["wait"] = float(t["wait"]) - delta
				if race == null and float(t["wait"]) <= 0.0 and out < AT_ONCE and state == "play" and (t["at"] as Vector2).distance_to(pos) > FAIR and _clear_at(t, t["at"], 330.0):
					_set_out(t)
					out += 1
			"out":
				want = minf(52.0, 9.0 + (float(t["long"]) - float(t["gone"])) * 1.7)  # (and slower as it gets there)
			"road":
				want = t["cruise"]
				var turn := absf(city._turn(posmod(int(t["k"]) + 6 * int(t["dir"]), n)))
				want *= lerpf(1.0, 0.55, smoothstep(0.1, 0.7, turn))
				var left := posmod((int(city.open_bays[t["bay"]]["k"]) - int(t["k"])) * int(t["dir"]), n)
				if left < 26:
					want = minf(want, 78.0)
					if left < 13 and float(t["stuck"]) < 8.0 and not _clear_at(t, city.open_bays[t["bay"]]["at"], 215.0):  # (lets the others by first)
						want = 0.0
						t["stuck"] = float(t["stuck"]) + delta * 3.0
			"in":
				want = minf(50.0, 7.0 + (float(t["long"]) - float(t["gone"])) * 1.5)
			"loop":
				want = t["cruise"]
				var ring: PackedVector2Array = t["path"]
				var here := int(float(t["gone"]) / 12.0) + int(float(Cars.LONG[t["kind"]]) / 24.0)
				var m := ring.size() - 1
				var bend := absf((ring[(here + 1) % m] - ring[here % m]).angle_to(ring[(here + 5) % m] - ring[(here + 4) % m]))
				want *= lerpf(1.0, 0.6, smoothstep(0.15, 1.0, bend))
		if t["phase"] != "park":
			t["look"] = int(t.get("look", int(t["n"]))) + 1
			if int(t["look"]) % 5 == 0:
				var now := _held(t)
				if now:
					t["free"] = clock + 0.45  # (it waits a moment before it goes on, rather than starting and stopping)
				t["held"] = now or clock < float(t.get("free", 0.0))
			var held: bool = t.get("held", false)
			if held:
				want = 0.0
			t["stuck"] = float(t["stuck"]) + delta if held else maxf(0.0, float(t["stuck"]) - delta * 2.0)
			t["stop"].visible = held or float(t["v"]) > want + 12.0
			if clock - float(t["hit"]) < 1.3:
				want = 0.0
			# the foot comes down on the brake, and off it, over a moment: nothing jerks
			var push := clampf((want - float(t["v"])) * 3.4, -300.0, 85.0)
			t["acc"] = move_toward(float(t.get("acc", 0.0)), push, (1500.0 if push < float(t.get("acc", 0.0)) else 420.0) * delta)
			t["v"] = maxf(0.0, float(t["v"]) + float(t["acc"]) * delta)
			if want == 0.0 and float(t["v"]) < 2.5:
				t["v"] = 0.0
				t["acc"] = 0.0
			_go_on(t, float(t["v"]) * delta, n)
		# knocked out of its way: it slides, turns, and finds back
		if t["off"] != Vector2.ZERO or t["spin"] != 0.0:
			t["off"] = (t["off"] as Vector2) + (t["offv"] as Vector2) * delta
			t["offv"] = (t["offv"] as Vector2) * exp(-delta * 4.0)
			t["spin"] = float(t["spin"]) + float(t["spinv"]) * delta
			t["spinv"] = float(t["spinv"]) * exp(-delta * 4.0)
			if clock - float(t["hit"]) > 1.0:
				t["off"] = (t["off"] as Vector2) * exp(-delta * 1.6)
				t["spin"] = float(t["spin"]) * exp(-delta * 1.8)
				if (t["off"] as Vector2).length() < 0.4 and absf(float(t["spin"])) < 0.01:
					t["off"] = Vector2.ZERO
					t["spin"] = 0.0
		var node: Node2D = t["node"]
		node.position = (t["at"] as Vector2) + (t["off"] as Vector2)
		node.rotation = float(t["ang"]) + float(t["spin"])
		node.visible = node.position.distance_to(cam.position) < 1250.0
		var goes: Vector2 = Vector2.from_angle(t["ang"]) * float(t["v"]) + (t["offv"] as Vector2)
		if goes.length_squared() > 25.0:
			hydrants.comes(node.position, node.rotation, goes.angle(), goes.length(), float(Cars.LONG[t["kind"]]), float(Cars.WIDE[t["kind"]]))


## A ring with its corners rounded off, as wide as a wheel can be turned.
static func _round(ring: PackedVector2Array) -> PackedVector2Array:
	var m := ring.size() - 1  # (its last point is its first)
	for turn in 5:
		var was := ring.duplicate()
		for k in m:
			ring[k] = (was[posmod(k - 2, m)] + was[posmod(k - 1, m)] * 2.0 + was[k] * 3.0 + was[(k + 1) % m] * 2.0 + was[(k + 2) % m]) / 9.0
		ring[m] = ring[0]
	return ring


static func _long(path: PackedVector2Array) -> float:
	var sum := 0.0
	for i in path.size() - 1:
		sum += path[i].distance_to(path[i + 1])
	return sum


## The point `on` further along its path than the car's middle.
func _ahead(t: Dictionary, on: float) -> Vector2:
	match t["phase"]:
		"road":
			return _lane(float(t["k"]) + on / 14.0 * int(t["dir"]), t["dir"])[0]
		"loop":
			var ring: PackedVector2Array = t["path"]
			var f := fposmod(float(t["gone"]) + on, (ring.size() - 1) * 12.0) / 12.0
			var k := mini(int(f), ring.size() - 2)
			return ring[k].lerp(ring[k + 1], f - k)
	var path: PackedVector2Array = t["path"]
	var left: float = float(t["gone"]) + on
	for i in path.size() - 1:
		var long := path[i].distance_to(path[i + 1])
		if left <= long:
			return path[i].lerp(path[i + 1], left / long)
		left -= long
	return path[path.size() - 1] + (path[path.size() - 1] - path[path.size() - 2]).normalized() * left  # (straight on past its end)


## The car goes as its wheels do: the axle in front (the one at the back, backwards) keeps to the path, and the other is drawn
## along behind it. So it turns as a car turns, and never by jumps.
func _wheel_round(t: Dictionary, by: float) -> void:
	var base := float(Cars.LONG[t["kind"]]) * 1.24  # (between its axles)
	var backwards: bool = t["phase"] == "out"
	var lead := "back" if backwards else "front"
	var trail := "front" if backwards else "back"
	var to := _ahead(t, base * 0.5)
	if not t.has("front"):  # (it is put on its path)
		if t["phase"] in ["out", "in"]:
			var u := Vector2.from_angle(t["ang"]) * base * 0.5
			t["front"] = (t["at"] as Vector2) + u
			t["back"] = (t["at"] as Vector2) - u
		else:
			t[lead] = to
			t[trail] = _ahead(t, -base * 0.5)
		t["off_path"] = Vector2.ZERO
		t["was_on"] = t["phase"]
		if t["phase"] in ["out", "in"]:
			t["off_path"] = (t[lead] as Vector2) - to
	if t["was_on"] != t["phase"]:  # from one path to the next: what is between them is made up on the way
		t["was_on"] = t["phase"]
		t["off_path"] = (t[lead] as Vector2) + ((t[lead] as Vector2) - (t[trail] as Vector2)).normalized() * by - to
	t["off_path"] = (t["off_path"] as Vector2) * exp(-absf(by) / 26.0)
	t[lead] = to + (t["off_path"] as Vector2)
	t[trail] = (t[lead] as Vector2) + ((t[trail] as Vector2) - (t[lead] as Vector2)).normalized() * base
	t["at"] = ((t["front"] as Vector2) + (t["back"] as Vector2)) * 0.5
	t["ang"] = ((t["front"] as Vector2) - (t["back"] as Vector2)).angle()


## In its bay: the last finger's breadth.
func _settle(t: Dictionary, delta: float) -> void:
	if not t.has("front"):
		return
	var b: Dictionary = city.open_bays[t["bay"]]
	var k := 1.0 - exp(-delta * 2.6)
	t["at"] = (t["at"] as Vector2).lerp(b["at"], k)
	t["ang"] = lerp_angle(t["ang"], b["ang"], k)
	if (t["at"] as Vector2).distance_to(b["at"]) < 0.2 and absf(angle_difference(t["ang"], b["ang"])) < 0.004:
		t.erase("front")


func _go_on(t: Dictionary, by: float, n: int) -> void:
	match t["phase"]:
		"road":
			t["k"] = float(t["k"]) + by / 14.0 * int(t["dir"])
			var b: Dictionary = city.open_bays[t["bay"]]
			var left := wrapf((float(b["k"]) - float(t["k"])) * int(t["dir"]), -n * 0.5, n * 0.5)
			if left < 10.0 and left > 4.0:
				var l := _lane(t["k"], t["dir"])
				t["path"] = _bend(l[0], l[1], b["at"], Vector2.from_angle(b["ang"]), 72.0)
				t["long"] = _long(t["path"])
				t["gone"] = 0.0
				t["phase"] = "in"
		"loop":
			t["gone"] = fposmod(float(t["gone"]) + by, ((t["path"] as PackedVector2Array).size() - 1) * 12.0)
		_:
			t["gone"] = float(t["gone"]) + by
			if float(t["gone"]) >= float(t["long"]):
				t["gone"] = t["long"]
				_wheel_round(t, by)
				if t["phase"] == "out":
					t["phase"] = "road"
					t["v"] = 0.0
				else:
					_rest_in(t)
				return
	_wheel_round(t, by)


## Whether something is in front of it: you (it hoots), another of them, someone walking.
func _held(t: Dictionary) -> bool:
	var p: Vector2 = t["at"]
	var u := Vector2.from_angle(t["ang"]) * (-1.0 if t["phase"] == "out" else 1.0)
	var long: float = Cars.LONG[t["kind"]]
	var to := pos - p
	var ahead := to.dot(u)
	var aside := absf(to.cross(u))
	if ahead > 0.0 and ahead < long + 60.0 + float(t["v"]) * 1.1 and aside < 52.0:
		if clock - honk_t > 1.6 and ahead < 260.0 and state == "play":
			honk_t = clock
			_play_at("horn", p, -8.0 - ahead * 0.02, 1.0)
		return true
	for w: Dictionary in (walkers if float(t["stuck"]) < 12.0 else []):  # (who is knocked over is no longer in the way)
		var d: Vector2 = (w["p"] as Vector2) - p
		if absf(d.x) < 200.0 and absf(d.y) < 200.0 and not w.get("down", false) and d.dot(u) > 0.0 and d.dot(u) < long + 34.0 + float(t["v"]) * 0.25 and absf(d.cross(u)) < float(Cars.WIDE[t["kind"]]) + 9.0:
			return true
	if float(t["stuck"]) < 12.0:
		for o: Dictionary in traffic:
			if is_same(o, t) or o["phase"] == "park":
				continue
			if t["phase"] == "road" and o["phase"] == "road":  # on the same side of the road: behind it; on the other: past it
				var gap := fposmod((float(o["k"]) - float(t["k"])) * int(t["dir"]), city.way.size()) * 14.0
				if o["dir"] == t["dir"] and gap < long + float(Cars.LONG[o["kind"]]) + 40.0:
					return true
				continue
			if _goes_first(t) > _goes_first(o):
				continue
			var d: Vector2 = (o["at"] as Vector2) - p
			if d.dot(u) > 0.0 and d.dot(u) < long + float(Cars.LONG[o["kind"]]) + 22.0 and absf(d.cross(u)) < 30.0:
				return true
	return false


## (the fuel station's roof stands on four legs: one drives under it)
func _hides(p: Vector2) -> bool:
	return _roofed().has_point(p + Ink.away * -42.0) or super._hides(p)


## Who has the right of way: one that is halfway out of its bay, then one turning in, then the road.
func _goes_first(t: Dictionary) -> float:
	return {"road": 0.0, "in": 1.0, "out": 2.0, "loop": 0.5}[t["phase"]] + int(t["n"]) * 0.01


## Whether the road before a bay is free of the others.
func _clear_at(t: Dictionary, at: Vector2, far: float) -> bool:
	for o: Dictionary in traffic:
		if not is_same(o, t) and o["phase"] != "park" and (o["at"] as Vector2).distance_to(at) < far:
			return false
	return true


func _hits(was: Vector2) -> void:
	super._hits(was)
	roadside._car_at()
	for t: Dictionary in traffic:
		var node: Node2D = t["node"]
		if node.position.distance_squared_to(pos) > 130.0 * 130.0:
			continue
		var out: Vector2 = Roadside.apart(roadside.car, Cars.foot(t["kind"], node.position, node.rotation))
		if out == Vector2.ZERO:
			continue
		var nrm := out.normalized()
		var hard := maxf(0.0, -Vector2.from_angle(vdir).dot(nrm)) * speed
		_against(out, false, "car")
		roadside._car_at()
		if hard > 25.0:
			t["hit"] = clock
			t["v"] = 0.0
			t["off"] = (t["off"] as Vector2) - nrm * 2.0
			t["offv"] = ((t["offv"] as Vector2) - nrm * hard * 0.85).limit_length(230.0)
			t["spinv"] = clampf((pos - node.position).cross(nrm) * hard * -0.0006, -2.6, 2.6)
			if clock - honk_t > 0.9:
				honk_t = clock
				_play_at("horn", node.position, -5.0, 0.96)


# ---------------------------------------------------------------- water and pigeons

func _perch() -> void:
	for home: Vector2 in city.flocks:
		for k in 9:
			var p := home + Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(4.0, 40.0)
			birds.append({"home": p, "p": p, "v": Vector2.ZERO, "t": -1.0, "h": 0.0, "look": 1.0 if luck.randf() < 0.5 else -1.0, "beat": luck.randf() * TAU})


func _fly_birds(delta: float) -> void:
	for b: Dictionary in birds:
		if float(b["t"]) < 0.0:
			if (b["p"] as Vector2).distance_squared_to(pos) < 150.0 * 150.0 and speed > 40.0:
				b["t"] = 0.0
				b["v"] = ((b["p"] as Vector2) - pos).normalized().rotated(luck.randf_range(-0.7, 0.7)) * luck.randf_range(120.0, 210.0)
			continue
		b["t"] = float(b["t"]) + delta
		if float(b["t"]) < 4.5:
			b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
			b["h"] = minf(110.0, float(b["h"]) + 95.0 * delta)
		else:  # (and back, once it is quiet there)
			var home: Vector2 = b["home"]
			if home.distance_to(pos) > 420.0:
				b["p"] = (b["p"] as Vector2).move_toward(home, 150.0 * delta)
				if (b["p"] as Vector2).distance_to(home) < 160.0:
					b["h"] = (b["p"] as Vector2).distance_to(home) * 0.6
				if b["p"] == home:
					b["t"] = -1.0
					b["h"] = 0.0


func _draw_life(n: Node2D) -> void:
	var near := cam.position
	for t: Dictionary in traffic:
		var node: Node2D = t["node"]
		if node.visible:
			n.draw_colored_polygon(Cars.foot(t["kind"], node.position + Vector2(5, 7), node.rotation, 2.0), Color(0.12, 0.12, 0.16, 0.24))
	for b: Dictionary in birds:
		if float(b["t"]) >= 0.0 and (b["p"] as Vector2).distance_to(near) < 900.0:
			n.draw_circle(b["p"], 3.0, Color(0.12, 0.12, 0.16, 0.14))


## Speed switch (docs/perf-60fps-plan.md): flags, balloons, fountains, steam and standing pigeons are worked out every other
## frame, in the frames between the crowd's (spectators.gd HALF_RATE), so the two never come together. Pigeons in the air near
## the car: every frame. False: always every frame.
const HALF_AIR := true


## Speed switch: and on another core of the phone, drawn a frame later (made_ahead.gd). False: here.
const AIR_AHEAD := true
var aloft: MadeAhead
var air_clock := 0.0  # the game's as they were begun: the time, and where the camera was
var air_near := Vector2.ZERO
var air_mid := Vector2.ZERO
var air_half := Vector2.ZERO
var air_rot := 0.0


func _air_look() -> void:
	air_clock = clock
	air_near = cam.position
	air_mid = cam.get_screen_center_position()
	air_half = view / cam.zoom * 0.5
	air_rot = cam_rot


## As on_page, with the camera as it was then.
func _air_page(p: Vector2) -> bool:
	var d := (p - air_mid).rotated(-air_rot)
	return absf(d.x) < air_half.x + 170.0 and d.y > -air_half.y - 260.0 and d.y < air_half.y + 170.0


func _shapes(n: Node, list: Array) -> void:
	if n is MadeAhead:
		n.shapes(list)
	else:
		Brush.shapes(n, list)


func _strokes(n: Node, segs: PackedVector2Array, col: Color, w: float) -> void:
	if n is MadeAhead:
		n.lines(segs, col, w)
	else:
		(n as CanvasItem).draw_multiline(segs, col, w)


func _air_now() -> bool:
	return not AIR_AHEAD and _air_due()


## What there is in the air here, on n (a canvas, or what is made ahead).
func _draw_all_air(n: Node) -> void:
	if not birds.is_empty():
		_draw_air(n)


func _air_due() -> bool:
	if not HALF_AIR or crowd._skip:
		return true
	for b: Dictionary in birds:
		if float(b["t"]) >= 0.0 and (b["p"] as Vector2).distance_squared_to(cam.position) < 810000.0:
			return true
	return false


## Over everything: the water of the fountain, and the pigeons.
func _draw_air(n: Node) -> void:
	var up := Vector2.UP.rotated(air_rot)
	var side := Vector2.RIGHT.rotated(air_rot)
	var near := air_near
	var c := _fountain()
	if c.distance_to(near) < 900.0:
		var drops := PackedVector2Array()
		for k in 14:
			var a := Vector2.from_angle(k * TAU / 14.0)
			for j in 3:
				var f := fposmod(air_clock * 0.9 + j / 3.0 + k * 0.13, 1.0)
				var g0 := c + a * f * 36.0 + up * (20.0 + 50.0 * f * (1.0 - f) * 1.6 - f * 14.0)
				var f1 := f + 0.07
				drops.append_array([g0, c + a * f1 * 36.0 + up * (20.0 + 50.0 * f1 * (1.0 - f1) * 1.6 - f1 * 14.0)])
		_strokes(n, drops, Color(0.42, 0.66, 0.86, 0.9), 2.2)
	_draw_moving(n, up, side, near)
	var dark := PackedVector2Array()
	var flat: Array = []
	for b: Dictionary in birds:
		if (b["p"] as Vector2).distance_squared_to(near) > 810000.0 or not _air_page(b["p"]):
			continue
		var p: Vector2 = (b["p"] as Vector2) + up * float(b["h"]) * 0.45
		var e: float = b["look"]
		if float(b["t"]) < 0.0:
			var peck := 1.5 if sin(air_clock * 1.7 + float(b["beat"])) > 0.6 else 0.0
			_dot(flat, p + up * 3.5, 3.0, 8, Color(0.58, 0.6, 0.67))
			_dot(flat, p + up * (6.5 - peck * 2.0) + side * e * 3.0, 1.8, 6, Color(0.42, 0.46, 0.56))
			dark.append_array([p + up * 3.6 - side * e * 2.0, p + up * 2.4 - side * e * 6.5, p, p + up * 1.4, p + up * (6.4 - peck * 2.0) + side * e * 4.6, p + up * (6.0 - peck * 2.0) + side * e * 6.2])
		else:
			var w := sin(air_clock * 22.0 + float(b["beat"])) * 5.0
			_dot(flat, p, 2.6, 7, Color(0.58, 0.6, 0.67))
			dark.append_array([p, p + side * 8.0 + up * w, p, p - side * 8.0 + up * w])
	if not flat.is_empty():
		_shapes(n, flat)
	if dark.size() > 1:
		_strokes(n, dark, Color(0.2, 0.2, 0.26, 0.95), 1.5)


static func _dot(into: Array, at: Vector2, rad: float, sides: int, col: Color) -> void:
	var ring := PackedVector2Array()
	for k in sides:
		ring.append(at + Vector2.from_angle(k * TAU / sides) * rad)
	into.append([ring, col])


## All that moves by itself (mall_land.gd `moving`: [what, where on the ground, how high, its colour or size]): flags, balloons,
## steam, suds, water.
func _draw_moving(n: Node, up: Vector2, side: Vector2, near: Vector2) -> void:
	var flat: Array = []
	var ink := PackedVector2Array()
	var water := PackedVector2Array()
	for e: Array in city.moving:
		var at: Vector2 = e[1]
		if at.distance_squared_to(near) > 810000.0 or not _air_page(at):
			continue
		var seed_ := at.x * 0.37 + at.y * 0.71
		var p := at + up * float(e[2]) * RISE
		match e[0]:
			"flag":  # cloth in the wind, in four lengths
				var wide: float = e[4]
				var deep := wide * 0.62
				var last := p
				for k in range(1, 5):
					var now := p + side * wide * k / 4.0 + up * sin(air_clock * 5.0 + seed_ - k * 1.1) * k * wide * 0.032
					flat.append([PackedVector2Array([last, now, now - up * deep, last - up * deep]), (e[3] as Color).darkened(0.1 * maxf(0.0, sin(air_clock * 5.0 + seed_ - k * 1.1 + 1.2)))])
					ink.append_array([last, now, last - up * deep, now - up * deep])
					last = now
				ink.append_array([last, last - up * deep])
			"balloons":
				var cols: Array = [Color(0.88, 0.28, 0.26), Color(0.98, 0.78, 0.26), Color(0.32, 0.56, 0.86), Color(0.5, 0.74, 0.42), Color(0.95, 0.6, 0.68), Color(0.97, 0.97, 0.95)]
				for k in 7:
					var q := p + side * ((k % 4 - 1.5) * 8.5 + sin(air_clock * 1.3 + k + seed_) * 2.2) + up * (26.0 + (k / 4) * 12.0 + sin(air_clock * 1.7 + k * 1.9) * 1.8)
					ink.append_array([p, q - up * 6.0])
					var ball := PackedVector2Array()
					for j in 10:
						var a := Vector2.from_angle(j * TAU / 10.0)
						ball.append(q + side * a.x * 5.6 + up * a.y * 6.8)
					flat.append([ball, cols[k % 6]])
					for j in 10:
						ink.append_array([ball[j], ball[(j + 1) % 10]])
			"steam":
				for k in 4:
					var f := fposmod(air_clock * 0.35 + k * 0.25 + seed_, 1.0)
					_dot(flat, p + up * f * 46.0 + side * (sin(f * 5.0 + k) * 5.0 + f * 12.0), 4.0 + f * 11.0, 10, Color(0.93, 0.93, 0.95, 0.5 * (1.0 - f) * smoothstep(0.0, 0.15, f)))
			"suds":
				for k in 9:
					var f := fposmod(air_clock * 0.28 + k * 0.111 + seed_, 1.0)
					var q := p + side * (sin(k * 2.4 + seed_) * 26.0 + sin(air_clock + k) * 5.0) + up * f * 62.0
					var rad := (2.5 + k % 3 * 1.6) * minf(1.0, (1.0 - f) * 4.0)
					_dot(flat, q, rad + 0.6, 9, Color(0.34, 0.5, 0.68, 0.8))
					_dot(flat, q, rad - 0.5, 9, Color(0.86, 0.95, 1.0, 0.95))
			"jet":  # water out of the ground, up and down in its turn
				var tall := (0.5 + 0.5 * sin(air_clock * 1.6 + seed_)) * float(e[3]) + 6.0
				for k in 5:
					var f := fposmod(air_clock * 1.4 + k * 0.2, 1.0)
					var h0 := tall * 4.0 * f * (1.0 - f)
					var f1 := minf(1.0, f + 0.1)
					var h1 := tall * 4.0 * f1 * (1.0 - f1)
					water.append_array([p + up * h0 + side * (f - 0.5) * 5.0, p + up * h1 + side * (f1 - 0.5) * 5.0])
				water.append_array([p, p + up * tall * 0.9])
			"spray":  # a lawn sprinkler going round
				for k in 3:
					var a := Vector2.from_angle(air_clock * 1.5 + seed_ + k * TAU / 3.0)
					for j in 5:
						var f := j / 5.0
						water.append_array([p + a * f * 46.0 + up * 34.0 * f * (1.0 - f) * 2.0, p + a * (f + 0.12) * 46.0 + up * 34.0 * (f + 0.12) * (0.88 - f) * 2.0])
			"duck":
				var q := at + Vector2(sin(air_clock * 0.23 + seed_) * 34.0, cos(air_clock * 0.19 + seed_ * 1.7) * 16.0)
				var way_ := 1.0 if cos(air_clock * 0.23 + seed_) > 0.0 else -1.0
				_dot(flat, q + up * 2.0, 4.6, 8, Color(0.62, 0.46, 0.34))
				_dot(flat, q + up * 6.0 + side * way_ * 4.6, 2.5, 7, Color(0.2, 0.46, 0.34))
				ink.append_array([q + up * 6.0 + side * way_ * 6.6, q + up * 5.6 + side * way_ * 9.4, q - side * way_ * 4.0 + up * 3.0, q - side * way_ * 7.4 + up * 5.0])
				water.append_array([q - side * 7.0 - up * 2.0, q + side * 7.0 - up * 2.0])
			"butterfly":
				var q := p + Vector2(sin(air_clock * 0.7 + seed_) * 34.0, cos(air_clock * 0.53 + seed_ * 2.0) * 26.0) + up * (14.0 + sin(air_clock * 2.3 + seed_) * 5.0)
				var w := absf(sin(air_clock * 11.0 + seed_)) * 5.0 + 1.0
				for s: float in [-1.0, 1.0]:
					flat.append([PackedVector2Array([q, q + side * w * s + up * 4.5, q + side * w * s * 1.1 - up * 1.0, q + side * w * s * 0.6 - up * 3.5]), e[3]])
			"blink":  # bulbs along a sign, lit by turns: [.., how many, from which to which]
				var b: Vector2 = e[4]
				for k in int(e[3]):
					var on := (k + int(air_clock * 3.0)) % 3 == 0
					_dot(flat, p.lerp(b + up * float(e[2]) * RISE, k / (float(e[3]) - 1.0)), 2.6, 6, Color(1.0, 0.93, 0.55) if on else Color(0.93, 0.62, 0.24))
	if not flat.is_empty():
		_shapes(n, flat)
	if ink.size() > 1:
		_strokes(n, ink, Color(0.17, 0.17, 0.22, 0.9), 1.2)
	if water.size() > 1:
		_strokes(n, water, Color(0.42, 0.68, 0.9, 0.85), 2.0)


func _process(delta: float) -> void:
	super._process(delta)
	if traffic.is_empty() or delta <= 0.0:
		return
	if AIR_AHEAD:
		if aloft == null:
			aloft = MadeAhead.new()
			add_child(aloft)
		if aloft.task_ != -1:
			aloft.join()
			arrow.queue_redraw()
	if state == "play" or state == "ready":
		_drive_traffic(delta)
		_fly_birds(delta)
	if AIR_AHEAD and _air_due():
		_air_look()
		aloft.start(_draw_all_air)
		if aloft.task_ == -1:
			arrow.queue_redraw()
	_traffic_sounds()
	for m: ShaderMaterial in city.wheels:  # (by the game's own clock: it stands still in a pause)
		m.set_shader_parameter("go", clock * 0.22)
	for s: Array in city.spins:
		if is_instance_valid(s[0]):
			s[0].rotation = wrapf(s[0].rotation + float(s[1]) * delta, -PI, PI)
	life.queue_redraw()


## Which engine each kind of car has (our own Engine Simulator recordings, sounds/engines), and how high it is played.
const HUM := {"hatch": ["evo", 1.05], "auto": ["evo", 1.5], "sedan": ["s14", 0.95], "taxi": ["s14", 0.95], "estate": ["s14", 0.9],
	"minivan": ["s14", 0.9], "suv": ["pickup", 1.0], "van": ["pickup", 1.0], "pickup": ["pickup", 0.95], "tug": ["pickup", 1.15],
	"classic": ["datsun", 0.95], "bus": ["pickup", 0.8], "forklift": ["evo", 1.3], "tanker": ["pickup", 0.85], "stairs": ["pickup", 1.1]}


## A quiet engine on each car while it drives about, heard only close by, a little higher as it goes faster; off when parked.
func _traffic_sounds() -> void:
	for t: Dictionary in traffic:
		if not HUM.has(t["kind"]):
			continue  # (luggage carts have no engine)
		if not t.has("hum"):
			t["hum"] = loop_at("res://sounds/engines/%s/idle.wav" % HUM[t["kind"]][0], (t["node"] as Node2D).position, 420.0, -14.0, 0.0)
		var l: Dictionary = t["hum"]
		if l.is_empty():
			continue
		var q: AudioStreamPlayer2D = l["p"]
		q.position = (t["node"] as Node2D).position
		var v := absf(float(t["v"]))
		l["want"] = 0.0 if t["phase"] == "park" or (t["phase"] == "loop" and v < 1.0) else 0.7 + clampf(v / 60.0, 0.0, 0.3)
		q.pitch_scale = float(HUM[t["kind"]][1]) * (0.9 + clampf(v / 60.0, 0.0, 1.0) * 0.35)


## (the arrow's layer, over the buildings, holds what is in the air too)
func _draw_arrow(n: Node2D) -> void:
	if AIR_AHEAD:
		if aloft != null:
			aloft.hand(n)
	else:
		_air_look()
		_draw_all_air(n)
	super._draw_arrow(n)
