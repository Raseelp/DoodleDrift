extends SceneTree
## The racing-line bot: works out how a car is best driven round a lap map, and writes that line down for the rivals to follow.
## It drives as a player does, by holding a side or letting go, with the game's own car (vehicles.gd, and the same steps as
## drift.gd _steer and timed_map.gd _move at 60 a second). Every 0.1 s each drive still in the running tries all three; the
## best few hundred, kept different from each other, go on, and any that leaves the road is dropped (a beam search).
##   godot --headless --path . -s tools/racing_line.gd -- [map=city] car=evo things=city_things.json out=evo.json [laps=2] [flair=0] [keep=700] [room=76] [calm=9] [spare=6] [least=1] [fuss=0] [deep=0] [game=res://lines/city/evo.json]
## things: what stands near the lap (tools/lap_check.gd writes it): the whole car is kept clear of it, not only its middle, by `spare` px (a rival
## needs more of it than the bot: it is not as exact).
## least: how many choices (0.1 s) it keeps a hold, or keeps off, at least: a person doesn't tap.
## fuss: what a little swing of its tail costs, px (2 to 18 degrees and back: a flick the wrong way before a drift, a wobble).
## deep: what a wild driver likes: px it finds a second of hanging right out (65 degrees and more) worth, none of it at 45.
## calm: what a change of hold costs, px (more: longer, steadier holds). game: writes the line as the rivals read it
## (driver.gd): the way from the start to the line's end, then one flying lap that closes on itself.
## The winter village needs no things=: it knows what stands there, and its snow and ice, from its own file.
## flair: how much the drift points count against the time (0: only the time). room: how far from the road's middle it may go.

const LANDS := {"city": ["city_land", "LAP", "START"], "airport": ["air_land", "FIELD", "BEGIN"], "mall": ["mall_land", "ROUTE", "LINE"]}  # a map's land, and what its lap is made from
const YAW := 0.646  # the winter village's lap is painted beforehand (winter_land.gd), and lies this way on the page
const FRAME := 1.0 / 60.0
const HOLD := 6  # frames between one choice and the next
const X := 0
const Y := 1
const DIR := 2
const B := 3  # the drift's angle, and its swing
const W := 4
const HELD := 5  # how long a side has been held, the same side, and which
const SAME := 6
const SIDE := 7
const V := 8
const AT := 9  # how far round the lap it is, px (laps and all)
const PTS := 10
const SINCE := 11  # how many choices ago it last changed what it holds
const SWING := 12  # the furthest its tail has swung out this way (signed),
const FUSS := 13  # and what it has paid for little swings so far, less what it liked (deep)
const SIZE := 14

const CELL := 5.0  # px: what stands near the lap, as a grid of cells taken
var spare := 6.0  # px kept clear of it
var taken := PackedByteArray()
var grid := Rect2i()
var rim := PackedVector2Array()  # points round the car's outline, its nose along +x (roadside.gd _car_at)
var way: PackedVector2Array
var n := 0
var h: Dictionary
var opt := {"map": "city", "car": "evo", "out": "", "laps": "2", "flair": "0", "keep": "700", "room": "76", "things": "", "calm": "9", "spare": "6", "least": "1", "fuss": "0", "deep": "0", "game": ""}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if opt["map"] == "winter":
		_village()
	else:
		var of: Array = LANDS[opt["map"]]
		var land: GDScript = load("res://scripts/%s.gd" % of[0])
		way = land._route(land.get_script_constant_map()[of[1]], 14.0, land.get_script_constant_map()[of[2]])
	n = way.size()
	h = load("res://scripts/vehicles.gd").handling(opt["car"]).duplicate(true)
	var src := FileAccess.get_file_as_string("res://scripts/drift.gd")
	var pace := float(src.get_slice("const PACE := ", 1).get_slice(" ", 0))
	for k in ["SPEED", "STRONG_PULL", "ACCEL", "SCRUB", "FLOOR", "FLOW_TURN"]:  # (drift.gd _quicken)
		h[k] = float(h[k]) * pace
	if opt["map"] == "winter":
		_village_things()
	else:
		_things()
	var t0 := Time.get_ticks_msec()
	_work()
	print("LINE %s worked out in %.0f s" % [opt["car"], (Time.get_ticks_msec() - t0) / 1000.0])
	quit()


class Page extends Node:
	const YAW := 0.646
	var street: Node


var village: RefCounted
var facing := Transform2D()  # the village turned so that the lap sets off up the screen, as the bot has it (undone in what it writes)
var feel: Array = []  # its ground (winter_land.gd feel); []: dry all the way


func _village() -> void:
	var page := Page.new()
	village = load("res://scripts/winter_land.gd").new(page)
	var lap: PackedVector2Array = village.way
	facing = Transform2D(-PI * 0.5 - (lap[0] - lap[lap.size() - 17]).angle(), Vector2.ZERO)
	way = facing * lap
	feel = village.feel(village.kinds)


## What is solid there (a map of how far it is to the nearest such thing), and the loose things by the road.
func _village_things() -> void:
	village._read_grid()
	_outline()
	var back := facing.affine_inverse()
	for k in n:  # (only beside the road)
		var c := Vector2i((way[k] / CELL).floor()) - grid.position
		for y in range(c.y - 30, c.y + 31, 1):
			for x in range(c.x - 30, c.x + 31, 1):
				var i := y * grid.size.x + x
				if taken[i] == 0:
					taken[i] = 1 if village.room(back * ((Vector2(grid.position + Vector2i(x, y)) + Vector2(0.5, 0.5)) * CELL)) < spare else 2
	for i in taken.size():
		taken[i] = 1 if taken[i] == 1 else 0
	for e: Array in village.head["loose"]:
		var c := facing * (village.at(e[1], e[2]) as Vector2) / CELL - Vector2(grid.position)
		var r := (7.0 + spare) / CELL
		for y in range(int(c.y - r), int(c.y + r) + 2):
			for x in range(int(c.x - r), int(c.x + r) + 2):
				if Rect2i(Vector2i.ZERO, grid.size).has_point(Vector2i(x, y)) and Vector2(x + 0.5, y + 0.5).distance_to(c) < r:
					taken[y * grid.size.x + x] = 1
	(village.g as Node).free()


func _things() -> void:
	_outline()
	if opt["things"] == "":
		return
	for t: Array in JSON.parse_string(FileAccess.get_file_as_string(opt["things"]))["things"]:
		_take(PackedVector2Array(t.map(func(v: Array) -> Vector2: return Vector2(v[0], v[1]))))


func _outline() -> void:
	spare = float(opt["spare"])
	var f := float(h["CAR_LEN"]) * 0.46
	var s := float(h["CAR_R"]) * 0.82
	for q in 7:
		for e in [-s, s]:
			rim.append(Vector2(lerpf(-f, f, q / 6.0), e))
	rim.append_array([Vector2(f, 0.0), Vector2(-f, 0.0)])
	var box := Rect2(way[0], Vector2.ZERO)
	for q in way:
		box = box.expand(q)
	box = box.grow(300.0)
	grid = Rect2i(Vector2i((box.position / CELL).floor()), Vector2i((box.size / CELL).ceil()))
	taken.resize(grid.size.x * grid.size.y)


func _take(foot: PackedVector2Array) -> void:
	var b := Rect2(foot[0], Vector2.ZERO)
	for q in foot:
		b = b.expand(q)
	b = b.grow(spare)
	for y in range(maxi(0, int(b.position.y / CELL) - grid.position.y), mini(grid.size.y, int(b.end.y / CELL) + 1 - grid.position.y)):
		for x in range(maxi(0, int(b.position.x / CELL) - grid.position.x), mini(grid.size.x, int(b.end.x / CELL) + 1 - grid.position.x)):
			var p := (Vector2(grid.position + Vector2i(x, y)) + Vector2(0.5, 0.5)) * CELL
			var in_ := Geometry2D.is_point_in_polygon(p, foot)
			for k in (0 if in_ else foot.size()):
				in_ = in_ or p.distance_to(Geometry2D.get_closest_point_to_segment(p, foot[k], foot[(k + 1) % foot.size()])) < spare
			if in_:
				taken[y * grid.size.x + x] = 1


## Whether the car, as it is in `s`, touches anything.
func _touches(s: PackedFloat64Array) -> bool:
	var f := Vector2.from_angle(s[DIR] + s[B]) / CELL
	var o := Vector2(s[X], s[Y]) / CELL - Vector2(grid.position)
	for q in rim:
		if taken[int(o.y + f.y * q.x + f.x * q.y) * grid.size.x + int(o.x + f.x * q.x - f.y * q.y)] == 1:
			return true
	return false


## `s` driven on for one choice, holding `side`: false if it touches something. The same sums as the game's, in the same order.
func _drive(s: PackedFloat64Array, side: int, path = null) -> bool:
	var a0 := float(h["FLOW_ANGLE"][0])
	var a1 := float(h["FLOW_ANGLE"][1])
	var spring := float(h["SPRING"])
	var damp := float(h["DAMP"])
	var turn := float(h["FLOW_TURN"])
	var top := float(h["SPEED"])
	var strong := float(h["STRONG_PULL"])
	var pull := float(h["ACCEL"]) * FRAME
	var low := float(h["FLOOR"])
	var scrub := float(h["SCRUB"]) * FRAME
	var ease_ := 1.0 - exp(-FRAME * 0.45)
	var dt := FRAME * 0.5
	if not feel.is_empty():
		var k := posmod(int(s[AT] / 14.0), n)
		turn *= feel[0][k]
		a0 += feel[1][k]
		a1 += feel[1][k]
		damp *= feel[2][k]
		scrub *= feel[3][k]
		top *= feel[4][k]
	for f in HOLD:
		var pace := smoothstep(0.0, 90.0, s[V])
		for q in 2:
			s[HELD] = s[HELD] + dt if side != 0 else 0.0
			s[SAME] = s[SAME] + dt if side != 0 and side == int(s[SIDE]) else 0.0
			s[SIDE] = side
			var want := 0.0
			if side != 0:
				want = side * deg_to_rad(lerpf(a0, a1, smoothstep(0.0, 1.2, s[HELD])) + 16.0 * smoothstep(1.2, 3.5, s[SAME])) * pace
			s[W] += ((want - s[B]) * spring - s[W] * damp) * dt
			s[B] = clampf(s[B] + s[W] * dt, -1.25, 1.25)
			if absf(s[B]) >= 1.25:
				s[W] = 0.0
			s[DIR] += turn * sin(s[B]) * minf(1.0, s[V] / 150.0) * dt
		var slip := absf(s[B])
		if slip > 0.15 and s[V] > low:
			s[V] = maxf(low, s[V] - scrub * sin(minf(slip, 1.4)))
		if s[V] < top:
			if s[V] < strong:
				s[V] = move_toward(s[V], strong, pull)
			if s[V] >= strong - 0.01:
				s[V] += (top - s[V]) * ease_
		s[X] += cos(s[DIR]) * s[V] * FRAME
		s[Y] += sin(s[DIR]) * s[V] * FRAME
		var deg := rad_to_deg(slip)
		if deg > 25.0:
			s[PTS] += 120.0 * lerpf(0.4, 1.0, smoothstep(25.0, 65.0, deg)) * clampf(s[V] / 140.0, 0.2, 1.0) * FRAME
		if path != null:
			path.append([s[X], s[Y], s[DIR] + s[B], s[V], side, s[B]])
		elif f % 2 == 1 and _touches(s):
			return false
	return true


## Where p is on the lap, looked for from `at` px on: [px round, px from the middle (right is +), the way the road goes there].
func _find(p: Vector2, at: float) -> Vector3:
	var k0 := int(at / 14.0)
	var best := INF
	var out := Vector3(at, 1e9, 0.0)
	for k in range(k0 - 2, k0 + 8):
		var a := way[posmod(k, n)]
		var b := way[posmod(k + 1, n)]
		var u := b - a
		var l := u.length()
		if l < 0.5:
			continue
		var t := clampf((p - a).dot(u) / (l * l), 0.0, 1.0)
		var d := p - (a + u * t)
		if d.length_squared() < best:
			best = d.length_squared()
			out = Vector3((k + t) * 14.0, signf(u.cross(p - a)) * d.length(), u.angle())
	return out


var tries := 0


## What a drive pays for its speed as it nears a bend that has thrown every drive off before.
func _care(slow: Array, s: PackedFloat64Array) -> float:
	var out := 0.0
	for b: Array in slow:
		var left: float = b[0] - s[AT]
		if left > 0.0 and left < 1500.0:
			out += s[V] * float(b[1]) * (1.0 - left / 1500.0)
	return out


func _work() -> void:
	var laps := int(opt["laps"])
	var keep := int(opt["keep"])
	var room := float(opt["room"])
	var flair := float(opt["flair"])
	var calm := float(opt["calm"])
	var least := int(opt["least"])
	var fuss := float(opt["fuss"])
	var deep := float(opt["deep"])
	var start := PackedFloat64Array()
	start.resize(SIZE)
	start[X] = way[0].x
	start[Y] = way[0].y + 240.0
	start[DIR] = -PI * 0.5
	start[AT] = -240.0
	start[SINCE] = 99.0
	var front: Array = [start]
	var from: Array = []  # for every choice: which drive each one kept came from, and the side it held
	var held: Array = []
	var goal := laps * n * 14.0 + 300.0
	var done := -1
	var kept: Array = [[0, front]]  # the drives as they were now and then, to go back to
	var slow: Array = []  # the bends every drive went off at: [where, how much to slow down for it]
	while done < 0 and from.size() < 6000:
		var best := {}
		for i in front.size():
			var was: PackedFloat64Array = front[i]
			for side in [-1, 0, 1]:
				if side != int(was[SIDE]) and was[SINCE] < least:
					continue
				var s := was.duplicate()
				s[SINCE] = 1.0 if side != int(was[SIDE]) else was[SINCE] + 1.0
				if not _drive(s, side):
					continue
				if s[B] * s[SWING] >= 0.0:
					s[SWING] = s[B] if absf(s[B]) > absf(s[SWING]) else s[SWING]
				else:
					if absf(s[SWING]) > 0.035 and absf(s[SWING]) < 0.314:
						s[FUSS] += fuss
					s[SWING] = s[B]
				s[FUSS] -= deep * smoothstep(45.0, 65.0, rad_to_deg(absf(s[B]))) * HOLD * FRAME
				var p := Vector2(s[X], s[Y])
				if was[AT] < 0.0:  # (the run up to the line)
					s[AT] = way[0].y - s[Y]
					if absf(s[X] - way[0].x) > room or s[AT] >= 0.0 and s[AT] > 60.0:
						continue
					if s[AT] >= 0.0:
						s[AT] = _find(p, 0.0).x
				var f := Vector3(s[AT], s[X] - way[0].x, -PI * 0.5) if s[AT] < 0.0 else _find(p, s[AT])
				if absf(f.y) > room:
					continue
				s[AT] = f.x
				var aim := wrapf(s[DIR] - f.z, -PI, PI)
				if absf(aim) > 1.5:
					continue
				var worth := s[AT] + s[V] * 0.35 + s[PTS] * flair - s[FUSS] - _care(slow, s) - (calm if side != int(was[SIDE]) else 0.0)
				var key := Vector4i(int(f.y / 11.0 + 100.0), int(aim * 9.0 + 100.0), int(s[B] * 6.0 + 100.0), int(s[AT] / 30.0) * 8 + mini(7, int(s[SINCE]) if s[SINCE] < least else 7))
				if not best.has(key) or float(best[key][0]) < worth:
					best[key] = [worth, s, i, side, Vector3(0.0, f.y, aim)]
		if best.is_empty():
			var off: float = front[0][AT]
			for s: PackedFloat64Array in front:
				off = maxf(off, s[AT])
			var bend: Array = []
			for b: Array in slow:
				if absf(b[0] - off) < 350.0:
					bend = b
			if bend.is_empty():
				bend = [off, 0.0, 0]
				slow.append(bend)
			bend[0] = maxf(bend[0], off)
			bend[1] += 1.5
			bend[2] += 1
			if bend[2] > 24:
				print("LINE %s: every drive leaves the road at %.0f px" % [opt["car"], off])
				return
			while kept.size() > 1 and float(kept[-1][1][0][AT]) > off - 500.0 - 130.0 * int(bend[2]):
				kept.pop_back()
			front = kept[-1][1]
			from.resize(kept[-1][0])
			held.resize(kept[-1][0])
			tries += 1
			continue
		var list: Array = best.values()
		list.sort_custom(func(a, b): return a[0] > b[0])
		if list.size() > keep:  # (places for every kind: slow, wide or turned the other way, else the quickest into a bend are all that's left, and none gets round it)
			var kinds := {}
			var rounds := []  # (one of each kind first, then a second of each, and so on)
			for e in list:
				var s: PackedFloat64Array = e[1]
				var kind := Vector4i(int(e[4].y / 30.0 + 10.0), int(e[4].z * 3.0 + 20.0), int(s[V] / 45.0), int(s[B] * 2.0 + 10.0))
				var c: int = kinds.get(kind, 0)
				kinds[kind] = c + 1
				while rounds.size() <= c:
					rounds.append([])
				rounds[c].append(e)
			list = []
			for r in rounds:
				list.append_array(r)
				if list.size() >= keep:
					break
			list.resize(mini(list.size(), keep))
		var fr := PackedInt32Array()
		var he := PackedInt32Array()
		front = []
		for e in list:
			front.append(e[1])
			fr.append(e[2])
			he.append(e[3])
		from.append(fr)
		held.append(he)
		if from.size() % 8 == 0:
			kept.append([from.size(), front])
		for i in front.size():
			if float(front[i][AT]) >= goal:
				done = i
				break
	if done < 0:
		print("LINE %s: never came round" % opt["car"])
		return
	var sides := PackedInt32Array()
	var i := done
	for k in range(from.size() - 1, -1, -1):
		sides.append(held[k][i])
		i = from[k][i]
	sides.reverse()
	# driven once more from those holds alone, every frame of it written down
	var s := start.duplicate()
	var path: Array = []
	for side in sides:
		_drive(s, side, path)
		var p := Vector2(s[X], s[Y])  # (where on the lap it is: what the ground is like there)
		s[AT] = way[0].y - s[Y] if s[AT] < 0.0 else _find(p, s[AT]).x
	var at := 0.0
	var cross := PackedInt32Array()  # the frame it crosses the line, each time
	var widest := 0.0
	var turned := 0
	for k in path.size():
		var p := Vector2(path[k][0], path[k][1])
		if cross.is_empty():
			if p.y <= way[0].y:
				cross.append(k)
			continue
		var f := _find(p, at)
		at = f.x
		widest = maxf(widest, absf(f.y))
		if at >= n * 14.0 * cross.size():
			cross.append(k)
	for k in range(1, sides.size()):
		turned += int(sides[k] != sides[k - 1])
	var times := []
	for k in range(1, cross.size()):
		times.append(snappedf((cross[k] - cross[k - 1]) * FRAME, 0.01))
	print("LINE %s laps %s s, at most %.0f px from the middle, %d changes of hold, %.0f drift points, went back %d times" % [opt["car"], times, widest, turned, s[PTS], tries])
	if village != null:  # (as the game has it)
		var undo := facing.affine_inverse()
		way = undo * way
		for q: Array in path:
			var p := undo * Vector2(q[0], q[1])
			q[0] = p.x
			q[1] = p.y
			q[2] -= facing.get_rotation()
	if opt["out"] != "":
		var out := FileAccess.open(opt["out"], FileAccess.WRITE)
		out.store_string(JSON.stringify({"car": opt["car"], "flair": flair, "laps": times, "cross": cross, "sides": sides, "hold": HOLD, "path": path}))
	if opt["game"] != "":
		var part := func(a: int, b: int) -> Array:
			var list := []
			var on := 0.0
			for k in range(a, b, HOLD):
				var q: Array = path[k]
				var f := Vector3(0.0, (facing * Vector2(q[0], q[1])).x - (facing * way[0]).x, 0.0)
				if k >= cross[0]:
					f = _find(Vector2(q[0], q[1]), on)
					on = f.x
				list.append([q[0], q[1], q[2] - q[5], q[3], q[4], q[5], f.y])  # x, y, the way it travels, speed, side held, slide, px right of the road's middle
			return list
		var loop: Array = part.call(cross[-2], cross[-1])
		var gap := Vector2(path[cross[-2]][0] - path[cross[-1]][0], path[cross[-2]][1] - path[cross[-1]][1])
		for k in mini(30, loop.size()):  # (the last 3 s of it eased over to where it began)
			var e: Array = loop[-1 - k]
			var m := smoothstep(0.0, 1.0, 1.0 - k / 30.0)
			e[0] += gap.x * m
			e[1] += gap.y * m
		var tidy := func(l: Array) -> Array: return l.map(func(e: Array) -> Array: return [snappedf(e[0], 0.1), snappedf(e[1], 0.1), snappedf(wrapf(e[2], -PI, PI), 0.001), snappedf(e[3], 0.1), e[4], snappedf(e[5], 0.001), roundf(e[6])])
		DirAccess.make_dir_recursive_absolute(String(opt["game"]).get_base_dir())
		FileAccess.open(opt["game"], FileAccess.WRITE).store_string(JSON.stringify({"car": opt["car"], "lap": times[-1], "step": HOLD * FRAME, "start": tidy.call(part.call(0, cross[-2])), "loop": tidy.call(loop)}))
