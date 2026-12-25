extends "res://scripts/timed_map.gd"
## The city, on match day: a lap through every part of it against the clock and your own ghost, or just a drive about.
## The city itself is city_land.gd; the timing, the target and the ghost are timed_map.gd's. A building may stand
## between the camera and the car: it is seen through round the car, as an overpass is.

const MAP_LOAD := true  # the loading page after "drive": the opening's letters filling with the map (ui/map_load.gd); false: the old pencil line
const City = preload("res://scripts/city_land.gd")
const Rival = preload("res://scripts/rival.gd")
const Race = preload("res://scripts/race.gd")
const SEE := """
uniform vec2 car_at;
uniform float open = 0.0;  // how far the hole round the car is open
varying vec2 scr;
varying vec2 car_s;
varying float nearer;
"""

var city: City
var at_i := 0  # how far round the lap the car has come
var open := 0.0
var hid := false
var look_n := 0
var point := Vector2.ZERO  # where the arrow points, smoothed
var arrow: Node2D
var lost := 0.0  # for how long it has been off the lap,
var near_t := 0.0  # and the clock when it left it
var further := -1  # where on the lap it has come back, further on than it left (a cut),
var back := 0.0  # and for how long it has been there
var cut_n := 0  # the last penalty,
var cut_at := -9.0  # and when it was given
var cleared := false
var rival: Rival  # another car on the lap
var home_view := false  # the home page's picture (live_home.gd): nothing written over it, no pause button
var watching := false  # only looking on as it drives: the camera goes with it, and your own car isn't there
var seen_lap := [0, 0.0, 0.0]  # watching: its laps so far, when this one began, the last one's time
var race: Race  # this is a race (a duel, or an elimination), not a lap against the clock
var shown := 0.0  # how far round the writing says: it fills up after a cut


## What another place built on this one has of its own (mall_map.gd): its land, how many laps, its first words.
func _place() -> City:
	return City.new(self)


func _laps() -> int:
	return 1


## The shader of what stands, changed if this place wants it.
func _inked(code: String) -> String:
	return code


## How much paler than the car what stands here is.
func _pale() -> float:
	return 0.27


func _hint() -> String:
	return "Follow the road round the city."


func _ready() -> void:
	super._ready()
	save_as = "city_lap2"  # (each new route keeps its own times and ghost)
	var racing := event.get_slice("_", 1)  # (the menu's names: city_duel, city_knockout)
	event = "run"
	roams = true
	depth.strength = 1.0
	depth.flats = [[Vector2.ZERO, 1e7, INF]]  # (level everywhere)
	tilt_t = 1.0
	var cfg := _load()
	car_id = String(cfg.get_value("dev", "car", Vehicles.STARTER))
	if not CARS.has(car_id):
		car_id = Vehicles.STARTER
	ghost_layer = DrawNode.new()
	ghost_layer.draw_fn = _draw_ghost
	ghost_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	world.add_child(ghost_layer)
	world.move_child(ghost_layer, top.get_index())
	poppers = DrawNode.new()
	poppers.draw_fn = _draw_poppers
	world.add_child(poppers)
	world.move_child(poppers, top.get_index())
	popper_low = DrawNode.new()
	popper_low.draw_fn = func(n: Node2D) -> void: _draw_paper_at(n, false)
	world.add_child(popper_low)
	world.move_child(popper_low, top.get_index())
	popper_air = DrawNode.new()  # (what is in the air is over the cars)
	popper_air.draw_fn = func(n: Node2D) -> void: _draw_paper_at(n, true)
	world.add_child(popper_air)
	world.move_child(popper_air, top.get_index() + 1)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.97, 0.965, 0.95, 1.0)
	fade_rect.size = view
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade_rect)
	ui.move_child(fade_rect, 0)
	get_viewport().size_changed.connect(_fit)
	load_line = StartPage.DrawNode.new()
	load_line.draw_fn = _draw_load
	fade_rect.add_child(load_line)
	if MAP_LOAD:  # (the opening's letters with this map in them, instead of the pencil line)
		load_line.visible = false
		var lp: Control = load("res://scripts/ui/map_load.gd").new()
		lp.host = self
		fade_rect.add_child(lp)
	# what stands opens round the car where it would hide it (the rest of it stays as it is)
	var m: ShaderMaterial = towers.mat
	var code := m.shader.code
	# (and all of it paler than the car and the road, which are to have the eye)
	code = code.substr(0, code.rfind("}")) + "	COLOR.rgb = mix(COLOR.rgb, vec3(0.978, 0.973, 0.957), shade > 2.5 ? 0.0 : PALE);\n	COLOR.a *= 1.0 - open * 0.86 * step(-12.0, nearer) * (1.0 - smoothstep(95.0, 175.0, distance(scr, car_s)));\n}\n"
	code = code.replace("void vertex() {", SEE + "void vertex() {").replace("	VERTEX = (inverse", "	scr = p / spread;\n	car_s = seen(car_at, 0.0) / spread;\n	nearer = dot(w - car_at, vec2(-turn.y, turn.x));\n	VERTEX = (inverse")
	m.shader.code = _inked(code).replace("PALE", "%.2f" % _pale())
	# (what is hit keeps that paleness as it flies: roadside.gd draws it with a shader of its own)
	var fly: String = _inked(roadside.shader.code)
	roadside.shader.code = fly.substr(0, fly.rfind("}")) + "	COLOR.rgb = mix(COLOR.rgb, vec3(0.978, 0.973, 0.957), shade > 2.5 ? 0.0 : %.2f);\n}\n" % _pale()
	street.layer.modulate = Color.WHITE * (1.0 - _pale() * 0.8)  # (its pictures hold colour mixed with its alpha already)
	towers.fades = false
	roadside.max_bodies = 18
	for n: Node2D in [roadside.air_dolls, roadside.air]:  # (what flies goes behind a building as the car does)
		world.move_child(n, towers.layer.get_index())
	street.band = Vector2(900.0, 130.0)  # (so much stands here that it is gathered into fewer drawings)
	_weather(racing if racing in ["duel", "knockout"] else "", _lines() == "winter")
	city = _place()
	road = PackedVector2Array()
	widths = PackedFloat32Array()
	lens = PackedFloat32Array()
	for k in city.way.size():  # (the lap, for whatever asks after the road)
		road.append(city.way[k])
		widths.append(City.ROAD * 2.0)
		lens.append(k * 14.0)
	progress_i = 0
	worth = float(DriftPoints.WORTH.get(_lines(), 1.0))
	city.start()
	arrow = DrawNode.new()  # (over the buildings)
	arrow.draw_fn = _draw_arrow
	world.add_child(arrow)
	mark_group = 6
	lap_long = 6000.0
	if racing in ["duel", "knockout"]:
		race = Race.new()
		var out := racing == "knockout"
		if not race.setup(self, _lines(), Race.field(Vehicles.ORDER, car_id, _lines()) if out else [_rival()], out):
			race = null
	else:
		_watch(String(cfg.get_value("dev", "watch", "off")))
		_page_pics()
	_reset()


## The city's own background; and the crowd in the stadium, heard from the stadium (a roar now and then on match day).
func _ambience_here() -> String:
	if weather != null and night.rain > 0.35 and not weather.snows:
		return "rain"
	return "" if state == "home" or city == null else _amb_name()


func _amb_name() -> String:
	return "city"


var stadium: AudioStreamPlayer2D
var stadium_vol := 0.0
var roar_t := 8.0  # (the first one a little after the start)


func _amb_step(delta: float) -> void:
	super._amb_step(delta)
	if city == null or city.stadium_at == Vector2.INF or not ResourceLoader.exists("res://sounds/crowd/stadium.ogg"):
		return
	if stadium == null:
		var st: AudioStreamOggVorbis = (load("res://sounds/crowd/stadium.ogg") as AudioStreamOggVorbis).duplicate()
		st.loop = true
		stadium = AudioStreamPlayer2D.new()
		stadium.stream = st
		stadium.position = city.stadium_at
		stadium.max_distance = 2600.0
		stadium.attenuation = 1.2
		stadium.panning_strength = 0.6
		world.add_child(stadium)
		stadium.play(rng.randf() * st.get_length())
	stadium_vol = move_toward(stadium_vol, 1.0 if Game.sound_on and state != "home" else 0.0, delta * 0.6)  # (never cut off: faded)
	stadium.volume_db = linear_to_db(maxf(stadium_vol, 0.0001)) - 2.0
	stadium.stream_paused = stadium_vol <= 0.0 or pos.distance_to(city.stadium_at) > stadium.max_distance * 1.05  # (unheard: not decoded)
	# now and then near it: the announcer over the loudspeakers, or a roar (never both at once)
	roar_t -= delta
	if roar_t <= 0.0:
		roar_t = rng.randf_range(12.0, 24.0)
		if pos.distance_to(city.stadium_at) < 1800.0 and state != "home":
			var near := city.stadium_at + Vector2.from_angle(rng.randf() * TAU) * 120.0  # (a loudspeaker somewhere on the stand)
			if rng.randf() < 0.65:
				_play_at("announce", near, -3.0, 1.0, false)
			else:
				_play_at("roar", city.stadium_at, 0.0, 1.0)


func _laying() -> bool:
	if city.build():
		return true
	if not cleared:  # (the people are drawn over everything: none stands where a building hides it, or in something)
		cleared = true
		crowd.people = crowd.people.filter(func(p: Dictionary) -> bool: return p.has("to") or not (_hides(p["p"]) or _inside(p["p"])))
	street._bake_due()  # (and the ground round the car painted, before it is shown)
	street._paint_next()
	if not home_view:
		street._paint_next()
	for w: Variant in street._waiting:
		if ((w["rect"] if w is Dictionary else w[2]) as Rect2).grow(900.0).has_point(pos):
			return true
	return not street._paint_queue.is_empty()


func _laid() -> float:
	return city.got()


func _reset() -> void:
	_end_marks()
	speed = 0.0
	slip = 0.0
	slip_v = 0.0
	wall_t = 0.0
	wall_w = 0.0
	wall_v = INF
	shove = Vector2.ZERO
	steer = 0.0
	spin = 0.0
	drift_amt = 0.0
	slide = Vehicles.new_slide()
	car_z = 0.0
	_bank_chain()
	pts_from = int(score)
	paid = 0
	airborne = false
	lap_on = false
	if over_t >= 0.0:
		over_t = -1.0
	lap_done = -9.0  # (the card of the lap before doesn't stand over a new start)
	lap_no = 1
	run_t = 0.0
	cones_hit = 0
	words.clear()
	ready_t = 0.0
	state = "ready"
	pause_btn.visible = false
	cam_rot = YAW
	flow = Vector2.ZERO
	lead = Vector2.ZERO
	var on := _grid()
	pos = on[0]
	prev_y = pos.y
	heading = on[1]
	vdir = heading
	at_i = 0
	point = Vector2.ZERO
	shown = 0.0
	cut_at = -9.0
	if watching:
		rival.start(pos, heading)
		seen_lap = [0, clock, 0.0]
	elif race != null:
		race.reset()
	if weather != null:
		weather.again()
	_found()
	if crowd.ahead != null:
		crowd.ahead.join()  # (nobody is changed while they are being drawn on another core)
	hydrants.again()
	for p: Dictionary in roadside.put_back():  # (whatever was knocked over stands again)
		p.erase("down")
		if not crowd.people.any(func(o: Dictionary) -> bool: return is_same(o, p)):  # (hit a moment ago: not taken out yet)
			crowd.people.append(p)


## Where every run sets off from, and which way: up the screen.
func _grid() -> Array:
	return [city.way[0] + Vector2(0.0, 240.0), -PI * 0.5]


## What the road is like at each point of the lap, for the rivals ([]: dry all the way; winter_land.gd feel).
func _road_feel() -> Array:
	return []


## What a rival at p could drive into, one after another,
func _solids(p: Vector2) -> Array:
	return roadside._around(p, 60.0).filter(func(it: Dictionary) -> bool: return it["solid"])


## and the way out of one of them for a car of this outline (zero: it doesn't touch it).
func _pressed(box: PackedVector2Array, it: Variant) -> Vector2:
	return Race.Roadside.apart(box, it["foot"])


## Dev: a rival driving this map's lap by itself, to look at (the settings: "watch a rival").
func _watch(id: String) -> void:
	if not CARS.has(id):
		return
	var r := Rival.new()
	if not r.setup(self, _lines(), id):
		r.free()
		return
	rival = r
	watching = true
	car_fade = 0.0


func _go() -> void:
	if race != null and not race.may_go():  # (3, 2, 1 first)
		return
	super._go()
	seen_lap[1] = clock
	if race != null:
		race.off()


## The app left during 3, 2, 1: the race waits for a tap again, it doesn't go off without you.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and race != null and race.phase == "count":
		race.phase = "wait"
		first = true
		start_tap.drop()
		touches.clear()


## Who the duel on this map is against.
func _rival() -> String:
	return Race.Ladder.PRIZE[_lines()]


## Where the rivals' way round this map is (lines/).
func _lines() -> String:
	return "city"


func _drive(delta: float) -> void:
	if not watching:
		super._drive(delta)
		FpsMeter.end("drive_me")
		if race != null:
			race.step(delta)
		return
	rival.step(delta)
	pos = rival.at.pos  # (the camera, what opens round a car, what is drawn near it)
	heading = rival.at.heading
	vdir = rival.at.vdir
	speed = rival.at.speed
	slip = rival.at.slip
	if rival.at.lap > int(seen_lap[0]):
		seen_lap = [rival.at.lap, clock, clock - float(seen_lap[1])]


func _process(delta: float) -> void:
	if race != null and state == "ready" and not _laying_now():
		race.stand(delta)
	super._process(delta)
	if state == "play" and Front.TESTS:  # (never in a shop version without the test switches, whatever the save says)
		PerfDrive.step(self, delta)  # (a test tool: off unless switched on)
	if city != null and city.fair != null:
		city.fair.turn(clock, pos)
	if race != null and state == "play":
		fade_rect.color.a = race.cover()
		_under_cover()
	FpsMeter.begin()
	if race != null:
		race.drift_on(delta)
	elif rival != null:
		rival.drift_on(delta)
	FpsMeter.end("rivals_fx")


func _marks() -> void:
	if not watching:
		super._marks()


func _score(delta: float) -> void:
	quiet = race != null  # (in a race they are counted for the points total alone)
	if not watching and (race == null or race.phase == "race"):
		super._score(delta)


## (along the lap: the road's own list isn't followed on these maps)
func _road_turn() -> float:
	var n := city.way.size()
	return wrapf(city._dir((at_i + 16) % n).angle() - city._dir((at_i + n - 6) % n).angle(), -PI, PI)


func _run_points() -> float:
	if race != null:
		return score - pts_from + _chain_now() if race.phase == "race" else 0.0
	return super._run_points()


func cheered() -> bool:
	return chain_on and race == null


func _engine(delta: float) -> void:
	if not watching:
		super._engine(delta)


func _squeal(delta: float) -> void:
	if not watching:
		super._squeal(delta)


func _way_on() -> Vector2:
	return point if point != Vector2.ZERO else super._way_on()


## On the lap, where it should be.
func _found() -> void:
	lost = 0.0
	near_t = run_t
	further = -1
	back = 0.0


## Off the lap: has it come back to it further on, be it past the line? Then that is a cut. (More than half the lap isn't: it has
## to go back.)
func _look_back(delta: float) -> void:
	lost += delta
	if look_n % 6 == 0:
		further = -1
		var best := (City.ROAD + 10.0) * (City.ROAD + 10.0)
		var n := city.way.size()
		for k in range(at_i + 30, at_i + n / 2, 2):
			var d := pos.distance_squared_to(city.way[k % n])
			if d < best and Vector2.from_angle(vdir).dot(city._dir(k % n)) > 0.2:
				best = d
				further = k
	back = back + delta if further >= 0 else 0.0
	if back > 0.6 and race != null:
		race.cut()
	elif back > 0.6:
		var past := further - city.way.size()
		_cut(further)
		if past >= 0:
			_passed(past)


## The lap goes on from k. The penalty is the time that was saved: what the part left out takes at the pace of a lap that only just makes the time limit, or
## at the driver's own on this lap if that is slower, less the time spent off it. (So cutting never pays.)
func _cut(k: int) -> void:
	var slow := _slow()
	var pace := slow
	var so_far := at_i + (lap_no - 1) * city.way.size()
	if so_far > 150:
		pace = clampf(so_far / maxf(near_t, 1.0), slow * 0.7, slow)
	if k >= city.way.size():  # (a wide finish at speed is no cut: what counts is how fast the car goes there)
		pace = maxf(pace, speed / 14.0)
	var saved := (k - at_i) / pace - (run_t - near_t)
	if k < city.way.size() or saved > 0.3:  # (past the line without gaining by it: no more than a wide finish)
		cut_n = maxi(1, ceili(saved))
		cut_at = clock
		cones_hit += cut_n  # (seconds on the clock)
		_play("penalty", -6.0, 1.0)
	at_i = k
	_found()


## Points of the lap a second, at the pace of a lap that only just makes the time limit.
func _slow() -> float:
	return city.way.size() * _laps() / float(DriftPoints.LIMIT[_map_key()])


## Over the line at the end of a lap, or past it by `past` points of the next one (the time those take belongs to that one).
func _passed(past := 0) -> void:
	if lap_no < (race.laps if race != null else _laps()):  # (round again)
		lap_no += 1
		_play("clip", -8.0, 1.1, false)
		if race != null:
			race.lap_done()
	elif race != null:
		race.mine_done()
	else:
		var since := past / maxf(_slow(), speed / 14.0)
		run_t = maxf(0.0, run_t - since)
		_finish("run")
		if over_t < 0.0:
			_set_off()
			run_t = since
	at_i = past
	shown = past
	_found()


func _set_off() -> void:
	lap_on = true
	lap_no = 1
	if race == null:
		_begin("run")
	run_t = 0.0
	cones_hit = 0
	at_i = 0
	shown = 0.0
	_found()
	_play("clip", -8.0, 1.0, false)


## Round the lap: how far the car has come, kept to by following it (a street cut off costs time: _cut).
func _gates(was: Vector2, delta: float) -> void:
	if race != null and race.phase != "race" or over_t >= 0.0:
		return
	var n := city.way.size()
	var line: Vector2 = city.way[0]
	var over := was.y > line.y and pos.y <= line.y and absf(pos.x - line.x) < City.ROAD + 10.0
	if race != null and not lap_on and pos.y <= line.y:  # (or knocked over it, between two frames)
		over = true
	if over:
		if lap_on and at_i <= n - 60 and at_i > n / 2:  # (the end of it cut off)
			if race != null:
				race.cut()
				return
			_cut(n - 1)
		if lap_on and at_i > n - 60:
			_passed()
		elif race == null or not lap_on:  # (in a race, turning back over the line doesn't start the laps again)
			_set_off()
		return
	if not lap_on:
		return
	var best := 175.0 * 175.0
	var to := at_i
	for k in range(maxi(0, at_i - 4), at_i + 30):
		var d := pos.distance_squared_to(city.way[k % n])
		if d < best:
			best = d
			to = k
	if to > n and pos.y < line.y:  # (past the line, but beside its gate)
		_passed(to - n)
		return
	at_i = mini(to, n - 1)
	if best < 175.0 * 175.0:
		_found()
	else:
		_look_back(delta)
	if run_t > 400.0 and race == null:  # (given up: the arrow leads back to the line)
		lap_on = false
		at_i = 0


func _hits(_was: Vector2) -> void:
	roadside.meet()


## Whether something stands between the camera and the car: down the screen from it, and tall enough there.
func _covered() -> bool:
	return _hides(pos)


func _hides(p: Vector2) -> bool:
	var down := Vector2.DOWN.rotated(YAW)
	var across := down.orthogonal() * 26.0
	var rise := tan(PITCH)
	for it: Dictionary in roadside._around(p + down * 150.0, 170.0):
		var h: float = it["h"]
		if h < 30.0 or it.has("tree"):
			continue
		var foot: PackedVector2Array = it["foot"]
		var far := down * minf(300.0, h / (rise * 0.8))
		for e: float in [-1.0, 0.0, 1.0]:  # (along the whole line of sight, so that a thin thing isn't stepped over)
			var a := p + across * e + down * 8.0
			if Geometry2D.is_point_in_polygon(a, foot):
				return true
			for k in foot.size():
				if Geometry2D.segment_intersects_segment(a, a + far, foot[k], foot[(k + 1) % foot.size()]) != null:
					return true
	return false


func _inside(p: Vector2) -> bool:
	for it: Dictionary in roadside._around(p, 8.0):
		if float(it["h"]) > 12.0 and not it.has("tree") and Geometry2D.is_point_in_polygon(p, it["foot"]):
			return true
	return false


func _follow(delta: float) -> void:
	super._follow(delta)
	look_n += 1
	if look_n % 6 == 1:
		city.show_round(Rect2(cam.position, Vector2.ZERO).grow(view.length() * 0.75 / _drive_zoom()))
	if look_n % 3 == 0:
		hid = _covered()
	open = move_toward(open, 1.0 if hid else 0.0, delta * 5.0)
	towers.mat.set_shader_parameter("open", open)
	towers.mat.set_shader_parameter("car_at", pos)
	shown = move_toward(shown, at_i, maxf(40.0, absf(at_i - shown) * 4.0) * delta)
	ghost_layer.queue_redraw()
	var d: Vector2 = city.way[(at_i + 22) % city.way.size()] - pos
	if d.length() > 1.0:
		d = d.normalized()
		point = d if point == Vector2.ZERO else Vector2.from_angle(lerp_angle(point.angle(), d.angle(), 1.0 - exp(-delta * 10.5)))
	if _air_now():
		arrow.queue_redraw()


func _draw_hud(n: Node2D) -> void:
	if home_view:
		return
	if watching or race != null:
		_own_hud(n)  # (no points of your own)
	else:
		super._draw_hud(n)


func _own_hud(n: Node2D) -> void:
	if race != null:
		race.draw(n)
		return
	var y := _top() + 70.0
	if watching:  # (a test switch: a rival drives the lap alone)
		var tt := Lino.clock(clock - float(seen_lap[1])) if state == "play" else Lino.clock(0.0)
		Lino.block(n, Rect2(24, y - 46, 420, 124), Lino.INK, 2)
		Lino.cap(n, "watching the " + rival.title, Vector2(44, y - 12), 26, Lino.PALE)
		Lino.text(n, tt, Vector2(44, y + 58), 62)
		Lino.text(n, "lap %d" % (int(seen_lap[0]) + 1), Vector2(424, y + 58), 40, Lino.GOLD, 1)
		if float(seen_lap[2]) > 0.0:
			Lino.block(n, Rect2(24, y + 88, 300, 56), Lino.PAPER, 3, {"line": Lino.INK})
			Lino.text(n, "last " + Lino.clock(seen_lap[2]), Vector2(44, y + 128), 34, Lino.INK)
		if state == "ready" and first and city.todo.is_empty():
			_start_btn(n)
		return
	if lap_on or state == "play" or state == "ready" and not first:  # (not on the loading cover, nor before "tap to start" is tapped; a retry keeps it)
		_lap_hud(n)
	if lap_on and lost > 0.5 and state == "play":
		_warn_road(n, smoothstep(0.5, 0.7, lost), city.way[at_i])
	if clock - cut_at < 2.6:
		var a := smoothstep(0.0, 0.15, clock - cut_at) * (1.0 - smoothstep(2.1, 2.6, clock - cut_at))
		_warn(n, "corner cut", a, ("-" + Lino.thousands(roundi(cut_n * CUT_PTS))) if POINTS else "+%d s" % cut_n)
	if state == "ready" and first and city.todo.is_empty() and (not MAP_LOAD or fade_rect.color.a < 0.5):  # (not over the loading page's letters)
		_start_card(n)


func pause_stats() -> Array:
	if race != null:
		return race.pause_stats()
	return super.pause_stats()


func _lap_frac() -> float:
	var n := float(city.way.size())
	return clampf(((lap_no - 1) + shown / n) / (race.laps if race != null else _laps()), 0.0, 1.0) if n > 0 else 0.0


## Whether what is in the air is drawn again this frame.
func _air_now() -> bool:
	return true


## A layer of its own over the buildings (the maps draw what flies on it). The red arrow that pointed along the lap was
## here; the road shows the way now.
func _draw_arrow(_n: Node2D) -> void:
	pass


# ---------------------------------------------------------------- confetti machines at the line

## A confetti machine on the ground each side of the line, as at a concert: a black box with its switches, and two barrels on a
## floor plate, one nearly upright and one aimed over the road. Every car that comes over the line sets them off: a bang, a flash
## and smoke, the barrels kick, and paper and streamers fly up and out and come down on the road. Cars that cross it side by side
## or overlapping are one bang; nose to tail they are one each.
const AIMS := [1.36, 0.92]  # how steeply each barrel points up (radians from the ground),
const STANDS := [-16.0, 16.0]  # and how far from the box's middle it stands, towards the road
const TUBE := 31.0  # a barrel's length
const BORE := 5.2  # half its width
const BOX := Vector3(8.5, 7.5, 21.0)  # the box: half of it towards the road, half along it, its height
const TOGETHER := 68.0  # px: one less than this in front of the next is beside it (a car is 76 long)
const MOST_PAPER := 170  # (when there is more, what has been lying longest goes)
const MOST_STREAMERS := 20
const CASE := Color(0.2, 0.205, 0.25)
var poppers: DrawNode
var popper_low: DrawNode  # the paper on the road,
var popper_air: DrawNode  # and in the air
var popper_turn := INF  # how the view was turned when the machines were last drawn
var popper_frame := 0
var paper_was := false
var bat_pts := PackedVector2Array()  # (the machines are gathered into one drawing)
var bat_cols := PackedColorArray()
var bat_idx := PackedInt32Array()
var line_paper: Array = []  # [at Vector3, way Vector3, colour, turn, odd, age]
var line_streamers: Array = []  # [trail Array of Vector3, way Vector3, colour, age]
var popped_t := -99.0
var line_was := {}  # each car: how far over the line it was,
var line_t := {}  # and when it last came over it


## Where the two machines stand (beside the banner's posts) and the way each points: across the road.
func _stands() -> Array:
	var line: Vector2 = city.way[0] - city._dir(0) * _stand_back()
	var across := city._dir(0).orthogonal()
	return [[line + across * (City.ROAD + 34.0), -across], [line - across * (City.ROAD + 34.0), across]]


## How far before the line.
func _stand_back() -> float:
	return 0.0


## A point at height z, as it is seen: straight up the screen from where it stands.
func _pop_lift(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y) + Vector2(0.0, -1.0).rotated(cam_rot) * p.z


## A barrel's foot and the way it points.
func _barrel(g: Vector2, way: Vector2, k: int) -> Array:
	var foot := g + way * float(STANDS[k])
	var up: float = AIMS[k]
	return [Vector3(foot.x, foot.y, 6.0), Vector3(way.x * cos(up), way.y * cos(up), sin(up))]


func _pop_kick() -> float:  # (the barrels jump back as they go off, and settle)
	var t := clock - popped_t
	return 5.0 * exp(-t * 9.0) * cos(t * 28.0) if t < 0.7 else 0.0


## Which cars have come over the line since the last frame, yours and the rivals'.
func _line_step() -> void:
	if state != "play" and state != "ready":
		line_was.clear()
		return
	var line: Vector2 = city.way[0]
	var d := city._dir(0)
	var at := {"you": pos}
	if race != null:
		for one in race.rivals:
			if one.rival.visible and not one.out:
				at[one.id] = one.rival.at.pos
	var now := {}
	for k: String in at:
		now[k] = ((at[k] as Vector2) - line).dot(d)
	var bang := false
	var over := now.keys().filter(func(k: String) -> bool:
		var was: float = line_was.get(k, now[k])
		return was < 0.0 and now[k] >= 0.0 and now[k] - was < 60.0 and absf(((at[k] as Vector2) - line).cross(d)) < City.ROAD + 14.0)
	over.sort_custom(func(a: String, b: String) -> bool: return now[a] > now[b])  # (the first over it first)
	for k: String in over:
		var beside := false
		for other: String in line_t:
			if other != k and clock - float(line_t[other]) < 1.0 and absf(float(now.get(other, INF)) - float(now[k])) < TOGETHER:
				beside = true
		line_t[k] = clock
		bang = bang or not beside
	line_was = now
	if bang:
		_pop_line()


func _pop_line() -> void:
	if (city.way[0] as Vector2).distance_to(cam.get_screen_center_position()) > 1500.0:
		return  # (nobody there to see or hear it)
	popped_t = clock
	for st: Array in _stands():
		for q in 2:
			var b := _barrel(st[0], st[1], q)
			var aim: Vector3 = b[1]
			var mouth: Vector3 = (b[0] as Vector3) + aim * TUBE
			var side := Vector3(-aim.y, aim.x, 0.0).normalized()
			for k in 16:  # the paper: a cone of it, fast at first (no more: each bit costs the phone its drawing every frame)
				var sp := rng.randf_range(300.0, 640.0)
				var go := aim * sp + side * rng.randf_range(-0.4, 0.4) * sp + Vector3(0, 0, rng.randf_range(-0.2, 0.3) * sp)
				line_paper.append([mouth, go, PARTY[rng.randi() % PARTY.size()], rng.randf() * TAU, rng.randf() * TAU, 0.0])
			for k in 2 + q:  # and the streamers, long and curling
				var sp := rng.randf_range(280.0, 520.0)
				var go := aim * sp + side * rng.randf_range(-0.35, 0.35) * sp + Vector3(0, 0, rng.randf_range(0.0, 0.25) * sp)
				line_streamers.append([[mouth], go, PARTY[(k + q * 2) % PARTY.size()], 0.0, rng.randf() * TAU])
		_play_at("pop", st[0], -2.0, rng.randf_range(0.95, 1.08))
	for k in line_paper.size() - MOST_PAPER:  # (it fades, sooner than it would have)
		line_paper[k][5] = maxf(line_paper[k][5], 4.6)
	for k in line_streamers.size() - MOST_STREAMERS:
		line_streamers[k][3] = maxf(line_streamers[k][3], 4.6)


func _party_step(delta: float) -> void:
	super._party_step(delta)
	if city == null or city.way.is_empty() or poppers == null:
		return
	_line_step()
	for k in range(line_paper.size() - 1, -1, -1):
		var b: Array = line_paper[k]
		b[5] += delta
		var p: Vector3 = b[0]
		if p.z > 0.0:  # (in the air: slowed by it, and coming down as paper does, fluttering)
			var v: Vector3 = b[1] * exp(-delta * 2.2)
			v.z = maxf(v.z - 560.0 * delta, -55.0)
			b[1] = v
			p += v * delta + Vector3(sin(b[5] * 5.0 + float(b[4])) * 18.0, 0.0, 0.0) * delta * float(v.z < 0.0)
			p.z = maxf(0.0, p.z)
			b[0] = p
			b[3] += delta * 8.0
		if b[5] > 6.0:
			line_paper.remove_at(k)
	for k in range(line_streamers.size() - 1, -1, -1):
		var s_: Array = line_streamers[k]
		s_[3] += delta
		var trail: Array = s_[0]
		var head: Vector3 = trail[trail.size() - 1]
		if head.z > 0.0 or s_[3] < 0.05:
			var v: Vector3 = s_[1] * exp(-delta * 1.7)
			v.z = maxf(v.z - 430.0 * delta, -70.0)
			s_[1] = v
			var curl := Vector3(cos(s_[3] * 9.0 + float(s_[4])), sin(s_[3] * 9.0 + float(s_[4])), 0.0) * 40.0  # (a ribbon curls as it goes)
			head += (v + curl) * delta
			head.z = maxf(0.0, head.z)
			trail.append(head)
			if trail.size() > 16:
				trail.pop_front()
		if s_[3] > 6.0:
			line_streamers.remove_at(k)
	popper_frame += 1
	if (city.way[0] as Vector2).distance_to(cam.get_screen_center_position()) < 1500.0:
		# (stood up to the screen, which turns: at rest, only drawn again when it has)
		var since := clock - popped_t
		if since < 0.9 or (since > 1.15 and since < 1.95) or absf(angle_difference(popper_turn, cam_rot)) > 0.012 or popper_turn == INF:
			popper_turn = cam_rot
			poppers.queue_redraw()
	if not line_paper.is_empty() or not line_streamers.is_empty() or paper_was:
		paper_was = not line_paper.is_empty() or not line_streamers.is_empty()  # (once more after the last of it, so it's wiped)
		popper_air.queue_redraw()
		if popper_frame % 5 == 0 or not paper_was:  # (what lies on the road only fades)
			popper_low.queue_redraw()


## Into the machines' one drawing: a flat shape (its corners go round it), in one colour or two (its first half, its second),
func _bat(pts: PackedVector2Array, col: Color, col2 := Color.TRANSPARENT) -> void:
	var o := bat_pts.size()
	var n := pts.size()
	bat_pts.append_array(pts)
	for i in n:
		bat_cols.append(col if col2.a == 0.0 or i < n / 2 else col2)
	for i in range(1, n - 1):
		bat_idx.append(o)
		bat_idx.append(o + i)
		bat_idx.append(o + i + 1)


## a line,
func _bat_line(a: Vector2, b: Vector2, col: Color, wide: float) -> void:
	var w := (b - a).normalized().orthogonal() * wide * 0.5
	_bat(PackedVector2Array([a + w, b + w, b - w, a - w]), col)


func _bat_ring(pts: PackedVector2Array, col: Color, wide: float) -> void:
	for i in pts.size():
		_bat_line(pts[i - 1], pts[i], col, wide)


## and a dot.
func _bat_dot(at: Vector2, r: float, col: Color, sides := 8) -> void:
	var pts := PackedVector2Array()
	for i in sides:
		pts.append(at + Vector2.from_angle(TAU * i / sides) * r)
	_bat(pts, col)


## One of the machine's flat-sided parts, stood on the page at `c`: `half` of it along `a` and across it, from z0 to z1.
func _draw_box(c: Vector2, a: Vector2, half: Vector2, z0: float, z1: float, col: Color) -> void:
	var b := a.orthogonal()
	var down := Vector2(0.0, 1.0).rotated(cam_rot)
	var light := Vector2(-0.6, -0.8).rotated(cam_rot)
	var around := PackedVector2Array([c + a * half.x + b * half.y, c - a * half.x + b * half.y, c - a * half.x - b * half.y, c + a * half.x - b * half.y])
	var outs := [b, -a, -b, a]
	for k in 4:
		var out: Vector2 = outs[k]
		if out.dot(down) < 0.03:
			continue  # (turned away)
		var p := around[k]
		var q := around[(k + 1) % 4]
		_bat(PackedVector2Array([p - down * z1, q - down * z1, q - down * z0, p - down * z0]), col.darkened(0.28 - 0.22 * out.dot(light)))
		_bat_line(q - down * z1, q - down * z0, PEN, 1.3)
		_bat_line(p - down * z1, p - down * z0, PEN, 1.3)
		_bat_line(p - down * z0, q - down * z0, PEN, 1.3)
	var lid := Transform2D(0.0, -down * z1) * around
	_bat(lid, col.lightened(0.16))
	_bat_ring(lid, PEN, 1.3)


## The box's switches, on its sides along the road (the one that is seen): a small screen, the red switch and two blue sockets.
func _draw_switches(g: Vector2, way: Vector2, firing: bool) -> void:
	var up := Vector2(0.0, -1.0).rotated(cam_rot)
	for side: float in [-1.0, 1.0]:
		var out := way.orthogonal() * side
		if out.dot(up) > -0.25:
			continue
		var x := way * (1.0 if way.dot(Vector2.RIGHT.rotated(cam_rot)) > 0.0 else -1.0)  # (left to right as it is seen)
		var o := g + out * BOX.y
		_bat(PackedVector2Array([o - x * 6.5 + up * 18.5, o + x * 0.5 + up * 18.5, o + x * 0.5 + up * 12.5, o - x * 6.5 + up * 12.5]), Color(0.55, 0.85, 0.9))
		_bat_line(o - x * 5.5 + up * 16.6, o - x * 1.5 + up * 16.6, Color(0.15, 0.35, 0.45), 1.0)
		_bat_line(o - x * 5.5 + up * 14.6, o - x * 2.8 + up * 14.6, Color(0.15, 0.35, 0.45), 1.0)
		_bat(PackedVector2Array([o + x * 3.0 + up * 18.5, o + x * 6.8 + up * 18.5, o + x * 6.8 + up * 12.5, o + x * 3.0 + up * 12.5]), Color(1.0, 0.5, 0.35) if firing else Color(0.86, 0.2, 0.18))
		for u: float in [-4.2, 0.6]:
			_bat_dot(o + x * u + up * 7.6, 2.2, Color(0.25, 0.5, 0.9))
			_bat_dot(o + x * u + up * 7.6, 0.9, Color(0.08, 0.1, 0.2), 5)
		_bat_dot(o + x * 5.0 + up * 7.6, 1.5, Color(1.0, 0.75, 0.2) if firing else Color(0.35, 0.85, 0.4), 6)  # (its light: ready, or going off)


func _draw_barrel(g: Vector2, way: Vector2, k: int, since: float) -> void:
	var one := _barrel(g, way, k)
	var aim: Vector3 = one[1]
	var b3: Vector3 = (one[0] as Vector3) - aim * _pop_kick()
	var b := _pop_lift(b3)
	var m := _pop_lift(b3 + aim * TUBE)
	var ax := (m - b).normalized()
	var pp := ax.orthogonal()
	if pp.dot(Vector2(-0.6, -0.8).rotated(cam_rot)) < 0.0:
		pp = -pp  # (the lit side: light from the top left of the screen)
	var u := Vector3(-aim.y, aim.x, 0.0).normalized()
	var u2 := _pop_lift(u)
	var v2 := _pop_lift(aim.cross(u))
	var round_ := PackedVector2Array()
	for i in 12:
		round_.append(u2 * cos(TAU * i / 12.0) + v2 * sin(TAU * i / 12.0))
	var foot := Transform2D(0.0, Vector2(BORE, BORE), 0.0, b) * round_
	_bat(foot, CASE.darkened(0.35))
	_bat_ring(foot, PEN, 1.3)
	var steel := Color(0.7, 0.72, 0.78)
	var trim: Color = PARTY[k]  # (a coloured band round each, and steel ones)
	var edge := pp * BORE
	var core := edge * 0.25
	for f: Array in [[0.0, 1.0, CASE], [0.55, 0.74, trim], [0.9, 1.0, steel], [0.2, 0.27, steel]]:
		var p := b.lerp(m, f[0])
		var q := b.lerp(m, f[1])
		var col: Color = f[2]
		var lit := col.lightened(0.36)
		_bat(PackedVector2Array([p + edge, q + edge, q + core, p + core]), col.lightened(0.1), lit)
		_bat(PackedVector2Array([p + core, q + core, q - edge, p - edge]), lit, col.darkened(0.4))
	_bat_line(b + edge, m + edge, PEN, 1.4)
	_bat_line(b - edge, m - edge, PEN, 1.4)
	var mouth := Transform2D(0.0, Vector2(BORE, BORE), 0.0, m) * round_
	_bat(mouth, steel)
	_bat(Transform2D(0.0, Vector2(BORE, BORE) * 0.74, 0.0, m) * round_, Color(0.07, 0.07, 0.1))
	var loaded := smoothstep(1.2, 1.8, since)
	if loaded > 0.0:  # the paper in it, for the next one
		for i in 6:
			var col: Color = PARTY[i]
			_bat_dot(m + (round_[i * 2] * BORE * 0.4 if i > 0 else Vector2.ZERO), 1.25, Color(col, loaded), 5)
	_bat_ring(mouth, PEN, 1.4)
	if since < 0.1:  # the flash,
		var f := 1.0 - since / 0.1
		_bat_dot(m + ax * 7.0, 15.0 * f, Color(1.0, 0.86, 0.45, 0.6), 14)
		_bat_dot(m + ax * 6.0, 8.0 * f, Color(1.0, 0.98, 0.88, 0.95), 12)
	if since < 0.8:  # and the smoke
		var f := since / 0.8
		for i in 3:
			_bat_dot(m + ax * (8.0 + f * 24.0 + i * 7.0), 5.0 + f * (14.0 + i * 4.0), Color(0.86, 0.86, 0.84, 0.5 * (1.0 - f)), 16)


func _draw_poppers(n: Node2D) -> void:
	if city == null or city.way.is_empty():
		return
	bat_pts.clear()
	bat_cols.clear()
	bat_idx.clear()
	var down := Vector2(0.0, 1.0).rotated(cam_rot)
	var sh := Vector2(7.0, 5.0).rotated(cam_rot)
	var since := clock - popped_t
	for st: Array in _stands():
		var g: Vector2 = st[0]
		var way: Vector2 = st[1]
		var along := way.orthogonal()
		# the shadows, and its cable away from the road
		_bat(PackedVector2Array([g + sh + way * 24.0 + along * 9.0, g + sh - way * 24.0 + along * 9.0, g + sh - way * 24.0 - along * 9.0, g + sh + way * 24.0 - along * 9.0]), Color(0.3, 0.33, 0.5, 0.2))
		for k in 2:
			var foot := g + way * float(STANDS[k]) + sh
			_bat_line(foot, foot + sh * 2.6 + way * cos(AIMS[k]) * TUBE, Color(0.3, 0.33, 0.5, 0.16), BORE * 2.0)
		var last := g - way * 22.0
		for i in range(1, 13):
			var next := g - way * (22.0 + i * 3.6) + along * sin(i * 0.75) * 5.0
			_bat_line(last, next, Color(0.12, 0.12, 0.16), 2.0)
			last = next
		_draw_box(g, way, Vector2(24.0, 9.0), 0.0, 2.5, CASE.lightened(0.1))
		var first := 0 if way.dot(down) >= 0.0 else 1  # (the barrel further up the screen, the box, the other)
		_draw_barrel(g, way, first, since)
		_draw_box(g, way, Vector2(BOX.x, BOX.y), 2.5, BOX.z, CASE)
		_draw_switches(g, way, since < 0.5)
		_draw_barrel(g, way, 1 - first, since)
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), bat_idx, bat_pts, bat_cols)


## The paper and the streamers: what is lying on the road, or what is in the air (over the cars).
func _draw_paper_at(n: Node2D, air: bool) -> void:
	for s_: Array in line_streamers:
		var trail: Array = s_[0]
		if ((trail[-1] as Vector3).z > 0.0) != air:
			continue
		var col: Color = s_[2]
		col.a = 1.0 - smoothstep(4.6, 6.0, float(s_[3]))
		var pts := PackedVector2Array()
		for q: Vector3 in trail:
			pts.append(_pop_lift(q))
		if pts.size() >= 2:
			n.draw_polyline(pts, col, 2.4, true)
	var corners := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	corners.resize(line_paper.size() * 4)
	cols.resize(line_paper.size() * 4)
	var up := Vector2(0.0, -1.0).rotated(cam_rot)
	var o := 0
	for b: Array in line_paper:  # (all in one draw)
		var p: Vector3 = b[0]
		if (p.z > 0.0) != air:
			continue
		var age: float = b[5]
		var col: Color = b[2]
		if age > 4.6:
			col.a = 1.0 - smoothstep(4.6, 6.0, age)
		var turn: float = b[3]
		var x := Vector2.from_angle(turn)
		var y := x.orthogonal() * 3.0
		x *= 5.0 * maxf(0.2, absf(cos(turn * 0.7 + float(b[4])))) if air else 5.0
		var c := Vector2(p.x, p.y) + up * p.z
		corners[o] = c - x - y
		corners[o + 1] = c + x - y
		corners[o + 2] = c + x + y
		corners[o + 3] = c - x + y
		cols[o] = col
		cols[o + 1] = col
		cols[o + 2] = col
		cols[o + 3] = col
		idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
		o += 4
	if o > 0:
		corners.resize(o)
		cols.resize(o)
		RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, corners, cols)
