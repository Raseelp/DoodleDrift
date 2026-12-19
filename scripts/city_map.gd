extends "res://scripts/timed_map.gd"
## The city, on match day: a lap through every part of it against the clock and your own ghost, or just a drive about.
## The city itself is city_land.gd; the timing, the medals and the ghost are timed_map.gd's. A building may stand
## between the camera and the car: it is seen through round the car, as an overpass is.

const City = preload("res://scripts/city_land.gd")
const Rival = preload("res://scripts/rival.gd")
const Race = preload("res://scripts/race.gd")
const GOLD := 81.0  # the Inazuma's, s (a first guess: a test driver takes 75)
## The two slowest cars can't come near the Inazuma's gold: theirs is as far from the quickest lap there is (tools/racing_line.gd) as its own.
const SLOWER := {"datsun": 1.24, "pickup": 1.24}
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
var watching := false  # only looking on as it drives: the camera goes with it, and your own car isn't there
var seen_lap := [0, 0.0, 0.0]  # watching: its laps so far, when this one began, the last one's time
var race: Race  # this is a race (a duel, or an elimination), not a lap against the clock
var shown := 0.0  # how far round the writing says: it fills up after a cut


## What another place built on this one has of its own (mall_map.gd): its land, how many laps, the gold time, its first words.
func _place() -> City:
	return City.new(self)


func _laps() -> int:
	return 1


func _gold() -> float:
	return GOLD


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
	city = _place()
	road = PackedVector2Array()
	widths = PackedFloat32Array()
	lens = PackedFloat32Array()
	for k in city.way.size():  # (the lap, for whatever asks after the road)
		road.append(city.way[k])
		widths.append(City.ROAD * 2.0)
		lens.append(k * 14.0)
	progress_i = 0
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
	_reset()


## The city's own background; and the crowd in the stadium, heard from the stadium (a roar now and then on match day).
func _ambience_here() -> String:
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
	street._paint_next()
	for w: Array in street._waiting:
		if (w[2] as Rect2).grow(900.0).has_point(pos):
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
	airborne = false
	lap_on = false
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
	pos = city.way[0] + Vector2(0.0, 240.0)
	prev_y = pos.y
	heading = -PI * 0.5  # (up the screen, as every run sets off)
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
	_found()
	for p: Dictionary in roadside.put_back():  # (whatever was knocked over stands again)
		p.erase("down")
		crowd.people.append(p)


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


## The app left during 3, 2, 1: the race waits for a hold again, it doesn't go off without you.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and race != null and race.phase == "count":
		race.phase = "wait"
		first = true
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
	if race != null and state == "ready" and not _laying():
		race.stand(delta)
	super._process(delta)
	if race != null and state == "play":
		fade_rect.color.a = race.cover()
	if race != null:
		race.drift_on(delta)
	elif rival != null:
		rival.drift_on(delta)


func _marks() -> void:
	if not watching:
		super._marks()


func _score(delta: float) -> void:
	if not watching and race == null:  # (no points in a race)
		super._score(delta)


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


## The lap goes on from k. The penalty is the time that was saved: what the part left out takes at a bronze medal's pace, or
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


## Points of the lap a second, at a bronze medal's pace.
func _slow() -> float:
	return city.way.size() * _laps() / float(_targets("run")[2])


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
	if race != null and race.phase != "race":
		return
	var n := city.way.size()
	var line: Vector2 = city.way[0]
	var over := was.y > line.y and pos.y <= line.y and absf(pos.x - line.x) < City.ROAD + 10.0
	if race != null and not lap_on and pos.y <= line.y:  # (or knocked over it, between two frames)
		over = true
	if over:
		_pop_line()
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


func _targets(_kind: String) -> Array:
	var times: Dictionary = MEDALS["run"]
	var gold: float = _gold() * float(SLOWER.get(car_id, lerpf(1.0, float(times.get(car_id, times["evo"])) / float(times["evo"]), 0.5)))
	return [gold, gold * 1.1, gold * 1.28]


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
	arrow.queue_redraw()


func _draw_hud(n: Node2D) -> void:
	if watching or race != null:
		_own_hud(n)  # (no points of your own)
	else:
		super._draw_hud(n)


func _own_hud(n: Node2D) -> void:
	if race != null:
		race.draw(n)
		return
	var y := _top() + 70.0
	if watching:
		_mid(n, "You are watching the " + rival.title, y - 24, 30, PEN)
		_mid(n, "lap %d, %s" % [int(seen_lap[0]) + 1, clock_text(clock - float(seen_lap[1])) if state == "play" else "0.00"] + ("   the last one took " + clock_text(seen_lap[2]) if float(seen_lap[2]) > 0.0 else ""), y + 8, 24, Color(PEN, 0.7))
		if state == "ready" and first and city.todo.is_empty():
			_mid(n, "hold to start", view.y * 0.3, 60, PEN)
		return
	if lap_on:
		_mid(n, clock_text(run_t) + ("  +%d" % cones_hit if cones_hit > 0 else ""), y - 24, 44, RED_INK if cones_hit > 0 else PEN)
		_mid(n, ("%d%% of the lap" if _laps() == 1 else "lap " + str(lap_no) + " of " + str(_laps()) + ", %d%%") % int(100.0 * shown / city.way.size()), y + 6, 24, Color(PEN, 0.7))
		if lost > 0.5 and state == "play":
			_mid(n, "Go back to the road", view.y * 0.38, 40, Color(PEN, smoothstep(0.5, 0.7, lost)))
	if clock - cut_at < 2.6:
		var a := smoothstep(0.0, 0.15, clock - cut_at) * (1.0 - smoothstep(2.1, 2.6, clock - cut_at))
		_mid(n, "Corner cut, +%d s" % cut_n, view.y * 0.38, 40, Color(RED_INK, a))
	if state == "ready" and first and city.todo.is_empty():
		_mid(n, "hold to go", view.y * 0.3, 60, PEN)
		_mid(n, _hint(), view.y * 0.3 + 52, 28, Color(PEN, 0.8))


## A layer of its own over the buildings (the maps draw what flies on it). The red arrow that pointed along the lap was
## here; the road shows the way now.
func _draw_arrow(_n: Node2D) -> void:
	pass


# ---------------------------------------------------------------- party poppers at the line

## A party popper on a wooden stake each side of the line, aimed up and across the road. As the car passes, the string is pulled:
## a bang and a puff of smoke, it kicks back, its foil cap blows off, and paper and streamers fly up and out and come down on the
## road. Then it is spent (open, streamers hanging out of it) until a fresh one is on.
const POST := 24.0  # the stake's height
const AIM_UP := 0.85  # how steeply the popper points up (radians from the ground)
const TUBE := 34.0  # its length, string end to mouth
const FRESH := 4.5  # s until a fresh one is on the stake
var poppers: DrawNode
var line_paper: Array = []  # [at Vector3, way Vector3, colour, turn, odd, age]
var line_streamers: Array = []  # [trail Array of Vector3, way Vector3, colour, age]
var popped_t := -99.0


## Where the two stakes stand (beside the banner's posts) and the way each popper points: across the road.
func _stands() -> Array:
	var line: Vector2 = city.way[0]
	var across := city._dir(0).orthogonal()
	return [[line + across * (City.ROAD + 34.0), -across], [line - across * (City.ROAD + 34.0), across]]


## A point at height z, as it is seen: straight up the screen from where it stands.
func _pop_lift(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y) + Vector2(0.0, -1.0).rotated(cam_rot) * p.z


func _pop_aim(way: Vector2) -> Vector3:
	return Vector3(way.x * cos(AIM_UP), way.y * cos(AIM_UP), sin(AIM_UP))


func _pop_kick() -> float:  # (it jumps back in the hand as it goes off, and settles)
	var t := clock - popped_t
	return 7.0 * exp(-t * 9.0) * cos(t * 28.0) if t < 0.7 else 0.0


func _pop_line() -> void:
	if state != "play" and state != "ready":
		return
	popped_t = clock
	for st: Array in _stands():
		var g: Vector2 = st[0]
		var aim := _pop_aim(st[1])
		var mouth := Vector3(g.x, g.y, POST) + aim * TUBE
		var side := Vector3(-aim.y, aim.x, 0.0).normalized()
		for k in 40:  # the paper: a cone of it, fast at first (no more: each bit costs the phone its drawing every frame)
			var sp := rng.randf_range(300.0, 640.0)
			var go := aim * sp + side * rng.randf_range(-0.4, 0.4) * sp + Vector3(0, 0, rng.randf_range(-0.2, 0.3) * sp)
			line_paper.append([mouth, go, PARTY[rng.randi() % PARTY.size()], rng.randf() * TAU, rng.randf() * TAU, 0.0])
		for k in 5:  # and the streamers, long and curling
			var sp := rng.randf_range(280.0, 520.0)
			var go := aim * sp + side * rng.randf_range(-0.35, 0.35) * sp + Vector3(0, 0, rng.randf_range(0.0, 0.25) * sp)
			line_streamers.append([[mouth], go, PARTY[k % PARTY.size()], 0.0, rng.randf() * TAU])
		_play_at("pop", g, -2.0, rng.randf_range(0.95, 1.08))


func _party_step(delta: float) -> void:
	super._party_step(delta)
	if city == null or city.way.is_empty() or poppers == null:
		return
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
	var near := (city.way[0] as Vector2).distance_to(cam.get_screen_center_position()) < 1500.0
	if near or not line_paper.is_empty():
		poppers.queue_redraw()  # (stood up to the screen, which turns: redrawn while it is in sight)


func _draw_poppers(n: Node2D) -> void:
	if city == null or city.way.is_empty():
		return
	var light := Vector2(-0.6, -0.8).rotated(cam_rot)  # (light from the top left of the screen)
	var since := clock - popped_t
	var spent := since < FRESH
	for st: Array in _stands():
		var g: Vector2 = st[0]
		var way: Vector2 = st[1]
		var aim := _pop_aim(way)
		var base3 := Vector3(g.x, g.y, POST) - aim * _pop_kick()
		var mouth3 := base3 + aim * TUBE
		var top := _pop_lift(Vector3(g.x, g.y, POST))
		# shadows on the ground: the stake's, and the popper's
		var sh := Vector2(9.0, 7.0)
		n.draw_line(g, g + sh * 1.6, Color(0.3, 0.33, 0.5, 0.16), 6.0)
		n.draw_line(Vector2(base3.x, base3.y) + sh * 2.2, Vector2(mouth3.x, mouth3.y) + sh * 2.2, Color(0.3, 0.33, 0.5, 0.14), 14.0)
		# the stake
		var up_ := (top - g).normalized()
		var w_ := up_.orthogonal() * 3.2
		var lit_w := 1.0 if w_.dot(light) > 0.0 else -1.0
		n.draw_polygon(PackedVector2Array([g + w_, top + w_, top - w_, g - w_]), PackedColorArray([Color(0.78, 0.6, 0.4) if lit_w > 0 else Color(0.5, 0.36, 0.24), Color(0.78, 0.6, 0.4) if lit_w > 0 else Color(0.5, 0.36, 0.24), Color(0.5, 0.36, 0.24) if lit_w > 0 else Color(0.78, 0.6, 0.4), Color(0.5, 0.36, 0.24) if lit_w > 0 else Color(0.78, 0.6, 0.4)]))
		n.draw_polyline(PackedVector2Array([g + w_, top + w_, top - w_, g - w_]), PEN, 1.3, true)
		# the popper: a cone of printed card, narrow at the string end
		var b := _pop_lift(base3)
		var m := _pop_lift(mouth3)
		var ax := (m - b).normalized()
		var pp := ax.orthogonal()
		if pp.dot(light) < 0.0:
			pp = -pp  # (pp: the lit side)
		var rb := 4.2
		var rm := 10.0
		var body := Color(0.97, 0.78, 0.22)
		n.draw_polygon(PackedVector2Array([b + pp * rb, m + pp * rm, m - pp * rm, b - pp * rb]), PackedColorArray([body.lightened(0.3), body.lightened(0.3), body.darkened(0.35), body.darkened(0.35)]))
		for f: float in [0.12, 0.42, 0.72]:  # its stripes, wound round it
			var red := Color(0.84, 0.2, 0.2)
			var a0 := b.lerp(m, f)
			var a1 := b.lerp(m, f + 0.12)
			var c0 := b.lerp(m, f + 0.16)
			var c1 := b.lerp(m, f + 0.28)
			var r0 := lerpf(rb, rm, f)
			var r1 := lerpf(rb, rm, f + 0.2)
			n.draw_polygon(PackedVector2Array([a0 + pp * r0, a1 + pp * r0, c1 - pp * r1, c0 - pp * r1]), PackedColorArray([red.lightened(0.25), red.lightened(0.25), red.darkened(0.3), red.darkened(0.3)]))
		n.draw_polyline(PackedVector2Array([b + pp * rb, m + pp * rm, m - pp * rm, b - pp * rb, b + pp * rb]), PEN, 1.5, true)
		n.draw_line(b.lerp(m, 0.15) + pp * (rb + 1.2), b.lerp(m, 0.85) + pp * (rm - 1.0), Color(1, 1, 1, 0.55), 1.4)  # (a shine along the lit side)
		# its mouth: the foil cap, or (spent) open, with streamers hanging out
		var mouth_pts := PackedVector2Array()
		for i in 17:
			var t := TAU * i / 16.0
			mouth_pts.append(m + pp * cos(t) * rm + ax * sin(t) * rm * 0.5)
		if not spent:
			var foil := PackedColorArray()
			for i in 17:
				foil.append(Color(0.88, 0.9, 0.95).lerp(Color(0.62, 0.66, 0.74), 0.5 + 0.5 * sin(i * 2.3)))
			n.draw_polygon(mouth_pts, foil)
			for i in 4:  # (crinkled)
				var q := m + pp * (i - 1.5) * 3.6
				n.draw_line(q - ax * 2.5, q + ax * 2.5 + pp * 1.5, Color(1, 1, 1, 0.8), 1.0)
		else:
			n.draw_colored_polygon(mouth_pts, Color(0.35, 0.22, 0.14))
			for k in 4:
				var col: Color = PARTY[k]
				col.a = 1.0 - smoothstep(FRESH - 0.6, FRESH, since)
				var hang := PackedVector2Array()
				var from_ := m + pp * (k - 1.5) * 4.0
				for i in 6:  # (draped over the rim and hanging down to the ground)
					hang.append(from_ + ax * (i * 2.0) + (g - top).normalized() * i * i * 0.9 + pp * sin(i * 1.4 + k) * 2.0)
				n.draw_polyline(hang, col, 2.0)
		n.draw_polyline(mouth_pts, PEN, 1.4, true)
		# the string and its tab, at the narrow end (pulled back as it goes off)
		var pull := 9.0 + (10.0 if since < 0.25 else 0.0)
		var tab := b - ax * pull + (g - top).normalized() * 6.0
		n.draw_line(b, tab, Color(0.96, 0.96, 0.96), 1.4)
		n.draw_set_transform(tab, ax.angle())
		n.draw_rect(Rect2(-3.5, -2.5, 7.0, 5.0), Color(0.86, 0.24, 0.22))
		n.draw_set_transform(Vector2.ZERO)
		if since < 0.7:  # the bang: a puff of smoke from the mouth
			var f := since / 0.7
			for k in 3:
				var at_ := m + ax * (8.0 + f * 22.0 + k * 6.0) + (top - g).normalized() * f * 10.0
				n.draw_circle(at_, 6.0 + f * (16.0 + k * 4.0), Color(0.86, 0.86, 0.84, 0.55 * (1.0 - f)))
	for s_: Array in line_streamers:
		var col: Color = s_[2]
		col.a = 1.0 - smoothstep(4.6, 6.0, float(s_[3]))
		var pts := PackedVector2Array()
		for q: Vector3 in s_[0]:
			pts.append(_pop_lift(q))
		if pts.size() >= 2:
			n.draw_polyline(pts, col, 2.4, true)
	for b2: Array in line_paper:
		var a := 1.0 - smoothstep(4.6, 6.0, float(b2[5]))
		var col: Color = b2[2]
		col.a = a
		var p: Vector3 = b2[0]
		n.draw_set_transform(_pop_lift(p), b2[3], Vector2(maxf(0.2, absf(cos(float(b2[3]) * 0.7 + float(b2[4])))) if p.z > 0.0 else 1.0, 1.0))
		n.draw_rect(Rect2(-5.0, -3.0, 10.0, 6.0), col)
	n.draw_set_transform(Vector2.ZERO)
