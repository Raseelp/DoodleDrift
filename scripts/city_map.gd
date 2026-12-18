extends "res://scripts/timed_map.gd"
## The city, on match day: a lap through every part of it against the clock and your own ghost, or just a drive about.
## The city itself is city_land.gd; the timing, the medals and the ghost are timed_map.gd's. A building may stand
## between the camera and the car: it is seen through round the car, as an overpass is.

const City = preload("res://scripts/city_land.gd")
const GOLD := 81.0  # the Inazuma's, s (a first guess: a test driver takes 75)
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
	_found()
	for p: Dictionary in roadside.put_back():  # (whatever was knocked over stands again)
		p.erase("down")
		crowd.people.append(p)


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
	if back > 0.6:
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
	if lap_no < _laps():  # (round again)
		lap_no += 1
		_play("clip", -8.0, 1.1, false)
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
	_begin("run")
	run_t = 0.0
	cones_hit = 0
	at_i = 0
	shown = 0.0
	_found()
	_play("clip", -8.0, 1.0, false)


## Round the lap: how far the car has come, kept to by following it (a street cut off costs time: _cut).
func _gates(was: Vector2, delta: float) -> void:
	var n := city.way.size()
	var line: Vector2 = city.way[0]
	var over := was.y > line.y and pos.y <= line.y and absf(pos.x - line.x) < City.ROAD + 10.0
	if over:
		if lap_on and at_i <= n - 60 and at_i > n / 2:  # (the end of it cut off)
			_cut(n - 1)
		if lap_on and at_i > n - 60:
			_passed()
		else:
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
	if run_t > 400.0:  # (given up: the arrow leads back to the line)
		lap_on = false
		at_i = 0


func _hits(_was: Vector2) -> void:
	roadside.meet()


func _targets(_kind: String) -> Array:
	var times: Dictionary = MEDALS["run"]
	var gold := _gold() * lerpf(1.0, float(times.get(car_id, times[Vehicles.STARTER])) / float(times["evo"]), 0.5)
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


func _own_hud(n: Node2D) -> void:
	var y := _top() + 70.0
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
