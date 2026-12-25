extends "res://scripts/drift.gd"
## Checkpoint rush (docs/checkpoint-rush-plan.md): the open road with a tank of petrol that keeps dropping. Petrol stations
## along the road fill it; each is a stop of a few seconds (rush_stop.gd), and each stretch between two is one place
## (rush_road.gd) and a little longer for the same tank. Empty, the car rolls on; stopped, or off the road, the run is over.
## It is a scene of its own, so the free run (drift.gd) is as it was.

const Road = preload("res://scripts/rush_road.gd")
const Stations = preload("res://scripts/rush_stations.gd")
const Stop = preload("res://scripts/rush_stop.gd")
const Gauge = preload("res://scripts/rush_gauge.gd")
const Rival = preload("res://scripts/rush_rival.gd")
const Cans = preload("res://scripts/rush_cans.gd")
const Night = preload("res://scripts/night.gd")
const Weather = preload("res://scripts/rush_sky.gd")
const Heat = preload("res://scripts/rush_heat.gd")
const RushNote = preload("res://scripts/rush_note.gd")
const Cops = preload("res://scripts/rush_police.gd")
const Wreck = preload("res://scripts/crash_view.gd")

## Everything that can be taken out alone: set one to false and the rest still works.
var WITH := {  # (a mode built on this one switches off what it has no use for: chase.gd)
	"stations": true,  # petrol stations along the road (off: the place changes just the same)
	"fuel": true,  # a tank that empties
	"stop": true,  # the stop at a station (off: the tank fills as the car drives through)
	"notes": true,  # what is drawn on the empty paper beside it
	"signs": true,  # the petrol signs before it and the arrow on the road
	"mileage": true,  # slow cars go further on a tank, fast ones less far
	"cans": true,  # petrol cans on the road
	"rival": true,  # a car to beat to the next station, or five of them, now and then
	"police": true,  # the police after you to the next station, about one of those in four
	"breaks": true,  # the car breaks on what it hits when it leaves the road
	"race_music": true,  # other music then,
	"race_view": true,  # the view further back,
	"strokes": true,  # strokes of the pen rushing past,
	"wind": true,  # the wind,
	"race_engine": true,  # and the engine louder
	"in_town": true,  # every run starts in the town, beside something big
	"night": true,  # the day goes by
	"weather": true,  # and it rains, or is misty, now and then (only with the night)
	"thunder": true,  # with lightning and thunder in some of it
	"slippery": true,  # and a wet road slides more
	"sky_picture": true,  # the sun, the moon and the weather over the gauge
	"red_lines": true,  # the road's edges are red all along: over one, and the run is over
	"continue": true,  # "continue" on the page at the end, from where it ended. ONLY FOR TRYING THE GAME OUT: off before it is released
	"rails": true,  # a crash barrier knocks petrol out of the tank
}

const SPILL := 0.05  # of the tank, for each knock on a barrier
const MARKS_FADE := 0.6  # (the other car's tyre marks: timed_map.gd's)
const MARKS_GONE := 1.0
const TANK := 52.0  # s a full tank lasts a middling car (each car's own: rush_road.gd tank)
## How much of a tank a clean drive to the next station uses, stretch by stretch (the last for all after it).
const USES := [0.55, 0.74, 0.92, 1.07, 1.09, 1.105, 1.115, 1.125, 1.135, 1.14]
var uses: Array = USES  # (the police chase has its own: chase.gd)
const LOW := 0.22  # from here the gauge is in the red

var event := "rush"
var again := false  # (a retry: main.gd rubs the old page out over it)
var plan: Road  # what kind of road, and when a station is due
var stops: Stations
var stop: Stop
var gauge: Gauge
var rival: Rival
var cops: Cops  # the police, on some stretches
var escape: Variant = null  # (the chase has one: chase.gd)
var cans: Cans
var sky: Weather  # (night: drift.gd)
var heat: Heat
var morning := 0.0  # the hour it starts at
var lap_long := 6000.0  # (how long the other car's marks last, px)
var fuel := 1.0
var empty_t := -1.0  # s since the tank ran dry (-1: it hasn't)
var passed := 0  # stations reached
var since := 0.0  # s driven since the last one
var since_len := 0.0  # and the road's length there
var run_t := 0.0  # s driven in all
var from_len := 0.0
var trail := PackedVector2Array()  # the way driven since the last station, for the little map
var whole := PackedVector2Array()  # and since the start
var whole_at := PackedInt32Array()  # where on it each station was
var legs: Array = []  # each stretch done: {name, place, t, m, left}
var cover: ColorRect
var why_over := ""
var helped := false  # it was carried on after it had ended: no best from here on
var away := false  # the game isn't the window in front
var car_id := ""  # the car being driven
var had := 0  # the best of this car before this run: stations,
var had_m := 0  # and metres


func _build(paper_tex: Texture2D) -> void:
	super._build(paper_tex)
	plan = Road.new()
	plan.setup(self)
	walls = WITH["red_lines"]
	street.planned = true
	street.chapters = [[-INF, plan.place]]
	street.labels.clear()
	if WITH["in_town"] and street.force == "":
		street.first_mark = ["skyscraper", "football", "american", "cricket"].pick_random()
	stops = Stations.new()
	add_child(stops)
	stops.setup(self)
	stop = Stop.new()
	stop.setup(self)
	if WITH["cans"]:
		cans = Cans.new()
	if WITH["rival"]:
		rival = Rival.new()
		rival.setup(self)
		if WITH["police"]:
			cops = Cops.new()
			cops.setup(self)
			cops.has_you = func() -> void: _over("caught", false)
	heat = Heat.new()
	heat.setup(self)
	gauge = Gauge.new()
	gauge.setup(self)


func _ready() -> void:
	super._ready()
	var cfg := _load()
	car_id = String(cfg.get_value("dev", "car", Vehicles.STARTER))
	had = int(cfg.get_value("rush", "stations_" + car_id, 0))
	had_m = int(cfg.get_value("rush", "metres_" + car_id, 0))
	quiet = true
	hud_foot = Gauge.ROOM
	if WITH["breaks"]:
		wreck = Wreck.new()
		add_child(wreck)
		wreck.setup(self)
	earned0 = int(cfg.get_value("points", "earned", 0))
	if cans != null:
		cans.setup(self)
	if WITH["night"]:
		night = Night.new()
		add_child(night)
		night.setup(self)
		morning = rng.randf_range(0.0, 0.5)  # (some runs start later in the morning)
		if WITH["weather"]:
			sky = Weather.new()
			sky.setup(self, morning)
	from_len = lens[progress_i]
	since_len = from_len
	hold_lock = true  # (the hold that started it is not steering yet)
	cover = ColorRect.new()
	cover.color = Color(0.97, 0.965, 0.95, 0.0 if again else 1.0)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.size = get_viewport_rect().size
	ui.add_child(cover)
	_play("start", -6.0, 1.0, false)


# ---------------------------------------------------------------- the road (rush_road.gd decides, drift.gd lays)

func _width_now() -> float:
	return plan.width()


func _difficulty() -> float:
	return plan.hard()


## drift.gd's two looks at whether a piece has room, by how wide the road really is (its own take the usual width: on a
## highway's every piece came too near the road it had just left).
func _hits_old_road(keep: int) -> bool:
	var lo := maxi(0, keep - 700)
	var w := widths[road.size() - 1]
	for i in range(keep, road.size(), 2):
		w = maxf(w, widths[i])
	var box := Rect2(road[keep], Vector2.ZERO)
	for i in range(keep, road.size(), 2):
		box = box.expand(road[i])
	for j in range(lo, keep, 3):
		var gap := (widths[j] + w) * 0.5 + 170.0
		if lens[j] > lens[keep - 1] - gap * 1.25:
			break
		if not box.grow(gap + 20.0).has_point(road[j]):
			continue
		for i in range(keep, road.size(), 3):
			if road[i].distance_squared_to(road[j]) < gap * gap:
				return true
	return false


func _has_way_out() -> bool:
	var end := road[road.size() - 1]
	var hw := widths[widths.size() - 1] * 0.5
	for da: float in [0.0, 0.5, -0.5]:
		var d := Vector2.from_angle(road_dir + da)
		var clear := true
		for t: float in [0.0, 150.0, 300.0, 450.0]:
			var p := end + d * (t + maxf(150.0, hw + 75.0))
			if street.blocks(p, hw) or not street._clear(p, 1e9, 50.0):
				clear = false
				break
		if clear:
			return true
	return false


func _block(kind: String, side: float) -> Array:
	var own: Array = plan.block(kind, side)
	return own if not own.is_empty() else super._block(kind, side)


## A short bend, the sharpest first, whichever way there is room. (What drift.gd falls back on minds nothing: it went over the
## sea.)
func _squeeze_by() -> bool:
	var to := _next_side()
	for k: float in [1.0 / 190.0, 1.0 / 260.0, 1.0 / 420.0, 0.0, 1.0 / 145.0]:
		for e: float in [1.0, -1.0]:
			for long: float in [300.0, 170.0]:
				plan.ease_k = k * e * to
				plan.ease_long = long
				if _try_block("ease", 0):
					return true
	return false


func _pick_block() -> String:
	return plan.pick()


## As drift.gd's, with a station when one is due, and without the notes, cones and boxes.
func _grow_road(ahead := 2300.0) -> void:
	if OpenGround.More.GROUND:
		ahead = maxf(ahead, OpenGround.ROAD_AHEAD)
	if state == "rest":
		ahead = 3600.0
	var t0 := Time.get_ticks_usec()
	var grown := 0
	while lens[lens.size() - 1] < _progress_len() + ahead:
		if grown >= 1 and clock > 0.1 and Street.spread:
			break
		if street.booking() and lens[lens.size() - 1] > _progress_len() + 900.0:
			break
		grown += 1
		var start := road.size() - 1
		var station := _stop_here()
		var placed := not station.is_empty()
		if not placed:
			var sight := _sight_now()
			placed = sight != "" and _try_sight(sight)
		if not placed:
			for attempt in 8:
				var kind := _pick_block()
				if history.size() > 0 and kind == history[history.size() - 1] and kind in ["bigbridge", "dam", "loop", "hairpin"]:
					continue
				if _try_block(kind, attempt):
					history.append(kind)
					if history.size() > 4:
						history.pop_front()
					placed = true
					break
		if not placed and _squeeze_by():  # (nothing of this place's own fits: a short bit that does)
			history.append("ease")
			placed = true
		if not placed:
			fallbacks += 1
			piece_w = 1.0
			pending_corners.clear()
			_fallback()
			history.append("fallback")
		var kind_now: String = "station" if not station.is_empty() else String(history[history.size() - 1])
		if kind_now in ["bigbridge", "dam"] and street.pending_wonder.is_empty():  # (dev: the forced ones)
			_wonder(kind_now, start)
		plan.laid(start, kind_now)
		if cans != null and station.is_empty():
			cans.laid(start, kind_now)
		if night != null and kind_now in ["bigbridge", "dam"]:  # (the lamps along it)
			for i in range(start + 12, road.size() - 8, 19):
				var e := 1.0 if (i / 19) % 2 == 0 else -1.0
				night.lamp(road[i] + Vector2.from_angle(_dir_at(i) + PI * 0.5) * e * (widths[i] * 0.5 - 14.0), 46.0, Color(1.0, 0.82, 0.54), 130.0, lens[i] + 2200.0)
		if not station.is_empty():
			plan.timed(station)
			_add_stop(station)
		var cr := _crossing(start) if kind_now == "loop" else {}
		if not station.is_empty():  # (the road's edge is open where the station's own way leaves it and comes back)
			var cuts: Array = [start]
			for x: float in station.get("cuts", [-368.0, -290.0, 290.0, 368.0]):
				cuts.append(int((float(station["at"]) + x - lens[0]) / STEP))
			cuts.append(road.size() - 1)
			for q in cuts.size() - 1:
				edge_sides = [float(station["side"])] if q % 2 == 1 else [-1.0, 1.0]  # (_chunk counts the left as +1)
				_chunk(cuts[q], cuts[q + 1])
			edge_sides = [-1.0, 1.0]
		elif cr.is_empty():
			_chunk(start)
		else:
			var ua := int((float(cr["up_a"]) - lens[0]) / STEP)
			var ub := int((float(cr["up_b"]) - lens[0]) / STEP)
			_chunk(start, ua)
			_crossing_deck(cr, ua, ub)
			_chunk(ub)
		if station.is_empty():
			_page_things(start)
		street.on_block(start)
		mountains.on_block(start)
		open_ground.on_block(start)
		moving.on_block(start)
		depth.on_block(start)
		if station.is_empty():
			crowd.on_block(start)
		else:
			crowd.corner_done = corners.size()
			plan.next_place()
			if cans != null and cans.g != null:  # (not in the very first build, before it is ready)
				cans.plan_stretch()
		dbg["grow"] += 1
	dbg["grow_us"] += Time.get_ticks_usec() - t0


## What is laid next instead of a piece of road, when it is time for it ({}: nothing). A getaway has its garage: getaway.gd.
func _stop_here() -> Dictionary:
	if plan.station_due():
		if WITH["stations"]:
			return plan.lay_station()
		_new_place()
	elif plan.change_due():
		plan.change()
	return {}


## None with the police behind you on that stretch (no drifting there, so no getting away), and none right before a station.
func _sight_now() -> String:
	var kind := super._sight_now()
	if kind == "" or cops != null and rival.event_at(plan.stretch) == "police" or plan._due() - plan._since() < (19.0 if kind == "bigbridge" else 12.0):
		return ""
	return kind


func _add_stop(station: Dictionary) -> void:
	stops.add(station)


## Without stations: from here on the road is in the next place.
func _new_place() -> void:
	plan.next_place()
	plan.par0 = plan.par[plan.par.size() - 1]


func _track() -> void:
	var had := road.size()
	var corners_had := corners.size()
	super._track()
	plan.trim(had - road.size())
	crowd.corner_done = maxi(0, crowd.corner_done - (corners_had - corners.size()))


## A crash barrier knocks some petrol out of the tank: hands off, the car was carried along the highway's from one
## side to the other, all the way to the next station with petrol to spare.
func _against(way: Vector2, rail: bool, mat := "") -> void:
	var last := wall_hit
	super._against(way, rail, mat)
	if WITH["rails"] and rail and state == "play" and wall_hit != last and clock - last > 0.25 and fuel > 0.0:
		fuel = maxf(0.001, fuel - SPILL)
		gauge.swing -= 2.2


# ---------------------------------------------------------------- petrol

func _process(delta: float) -> void:
	if cover != null and cover.color.a > 0.0:
		cover.color.a = maxf(0.0, cover.color.a - delta / 0.45)
	if state == "rest":
		stop.step(delta)
		_track()
		_grow_road()
		_marks()
	super._process(delta)
	stops.step(delta)
	if night != null:
		_sky(delta)
	if rival != null and state in ["play", "rest", "crashed"]:
		rival.step(delta)
	if cops != null and state in ["play", "rest", "crashed"]:
		cops.step(delta)
		cops.light(delta)
	heat.step(delta)
	if cans != null:
		cans.step(delta)
	gauge.step(delta)
	if wreck != null and wreck.on:
		wreck.place()


func _drive(delta: float) -> void:
	since += delta
	run_t += delta
	if trail.is_empty() or trail[trail.size() - 1].distance_to(pos) > 26.0:
		trail.append(pos)
		whole.append(pos)
	if not WITH["fuel"]:
		pass
	elif fuel > 0.0:
		fuel = maxf(0.0, fuel - delta / plan.tank() * plan.drain() * (sky.drinks() if sky != null else 1.0))
		if fuel <= 0.0:
			empty_t = 0.0
			gauge.ran_dry()
	else:
		empty_t += delta
	var was := speed
	var st: Dictionary = stops.ahead()
	if wreck != null:
		wreck.note(delta)
	super._drive(delta)
	if state != "play":
		return
	if empty_t >= 0.0:  # (no engine: it rolls, further downhill)
		var fwd := Vector2.from_angle(vdir)
		var grade := (_ground(pos + fwd * 16.0) - _ground(pos - fwd * 16.0)) / 32.0
		speed = maxf(0.0, minf(speed, was) - (was * 0.2 + 16.0 + grade * 160.0) * delta)
		if speed < 8.0 and (st.is_empty() or _progress_len() < float(st["la"])):
			_over("out of petrol", false)
			return
	if not st.is_empty():
		stop.watch(st)


## The tank is full again: what rush_stop.gd does, or at once when there is no stop.
func reached(st: Dictionary) -> void:
	passed += 1
	legs.append({"name": st["name"], "place": st["place"], "t": since, "m": (float(st["at"]) - since_len) / 17.0, "left": fuel, "seen": plan.seen_before(float(st["at"])),
		"race": rival.result(st) if rival != null else {}, "police": cops.result(st) if cops != null else {}})
	if rival != null:
		rival.settle()
	since = 0.0
	since_len = float(st["at"])
	whole_at.append(whole.size() - 1)
	empty_t = -1.0


# ---------------------------------------------------------------- the day going by (night.gd)

## The hour it should be by now.
func _hour() -> float:
	var due: float = plan.tank() * float(uses[mini(passed, uses.size() - 1)]) * 1.15
	return morning + (passed + (minf(1.0, since / due) if state != "rest" else 0.0)) * Weather.A_STRETCH


## A stretch is a good two hours of it: the first is by day, the second runs into the night, the fourth is the next day (rush_sky.gd).
func _sky(delta: float) -> void:
	var want := _hour()
	night.hour += clampf(want - night.hour, 0.0, delta * 0.3)  # (never jumps, whatever the driving does)
	night.cars = (rival.cars + rival.waiting + rival.parked + (cops.cars.filter(func(one: Rival.One) -> bool: return one.car.visible) if cops != null else [])).map(func(one: Rival.One) -> Array: return [one.hands.pos, one.hands.heading, one.car.id]) if rival != null else []
	if sky != null:
		sky.step(delta)
	var pale := smoothstep(0.35, 0.75, night.dark)
	gauge.pale = pale
	gauge.hour = night.tint
	pause_btn.modulate = Color.WHITE  # (redesign: the pause block is ink, day and night)


## The rain, the crickets after dark out of town, or the place's own (drift.gd).
func _ambience_here() -> String:
	if night != null and state in ["play", "rest"] and not road.is_empty():
		if night.rain > 0.35:
			return "rain"
		if night.dark > 0.55 and plan_place() in ["highway", "pass", "industrial", "suburb"]:
			return "night"
	return super._ambience_here()


## Whether no rain falls on that stretch; then none will (rush_rival.gd asks before the police come on it).
func keep_dry(stretch: int) -> bool:
	return sky == null or sky.keep_dry(morning + stretch * Weather.A_STRETCH, morning + (stretch + 1) * Weather.A_STRETCH)


func plan_place() -> String:
	return street.district_at(_progress_len())


## The pause's three numbers: stations reached, the petrol left (red when it is low), and how far the next one is.
func pause_stats() -> Array:
	var next := Lino.thousands(maxi(0, roundi(gauge.far / 10.0)) * 10) + " m" if gauge.far < INF else "—"
	return [["stations", str(passed)], ["petrol", "%d%%" % roundi(clampf(fuel, 0.0, 1.0) * 100.0), Lino.RED if fuel < LOW else Lino.INK], ["next", next]]


func metres() -> int:
	return int((_progress_len() - from_len) / 17.0)


# ---------------------------------------------------------------- no points to be seen here (they count for the total)

func _just_drive() -> bool:
	return false


func _run_points() -> float:
	return score + _chain_now()


func _word(_text_: String, _p: Vector2, _col: Color) -> void:
	pass


func _draw_hud(n: Node2D) -> void:
	if state == "rest" or state == "play":
		heat.draw(n)
		gauge.draw(n)
		_draw_lesson(n)
		steer_hint.draw(n)


func _follow(delta: float) -> void:
	if wreck != null and wreck.on:
		wreck.camera(delta)
		return
	if not stop.camera(delta):
		super._follow(delta)
	if cops != null and cops.show_k > 0.0:  # (the dial is taller then: the picture goes up, so that it never hides the car close behind you)
		var up: float = maxf(0.0, view.y * 0.61 + 310.0 * _drive_zoom() / ZOOM - gauge.dial_top()) * smoothstep(0.0, 1.0, cops.show_k)
		cam.offset += (Vector2(0.0, up) / (cam.zoom * depth.spread * Vector2(1.0, depth.pitch.y))).rotated(cam_rot)


func _drive_zoom() -> float:
	return calm_zoom() * (heat.zoom() if heat != null else 1.0)


func calm_zoom() -> float:
	return super._drive_zoom()


## The car's numbers on a dry road.
func dry_hd() -> Dictionary:
	return sky.dry if sky != null else hd


func _engine(delta: float) -> void:
	super._engine(delta)
	var k := stop.engine()
	if empty_t >= 0.0 and state == "play":  # (two last coughs, and quiet)
		k = maxf(1.0 - smoothstep(0.0, 0.35, empty_t), 0.7 * exp(-pow((empty_t - 0.7) / 0.1, 2.0)))
	elif fuel < 0.08 and state == "play" and fmod(clock, 0.9) < 0.12:
		k = 0.25
	if heat.k > 0.0 and WITH["race_engine"]:
		k *= db_to_linear(Heat.LOUDER * heat.k)
	if k != 1.0:
		for ly: Array in engine_layers:
			for q in 2:
				if ly[q] != null:
					(ly[q] as AudioStreamPlayer).volume_db += linear_to_db(maxf(k, 0.0001))


# ---------------------------------------------------------------- the end of it

func _crash(why: String) -> void:
	_over({"Over the red line": "over the red line", "Lost the road": "off the road"}.get(why, why.to_lower()), true)


func _over(why: String, hard: bool) -> void:
	if state != "play":
		return
	state = "crashed"
	fx_zoom = 1.0  # (the race paint's push-in is only kept up while it is drawn: rush_gauge.gd)
	fx_shake = Vector2.ZERO
	crash_t = clock
	why_over = why
	if hard and wreck != null and wreck.ready_now():
		wreck.begin()
	elif hard:
		spin = 0.0
		_play("crash", 0.0)
		crowd_ooh(pos)
		Game.vibrate(70)
	var better := _better()
	keep_run()
	scrib.save_seen()
	if overlay != null and overlay is PauseNote:
		overlay.queue_free()
		overlay = null
	if overlay == null:
		_end_page(why, better)
		pause_btn.visible = false


func _end_page(why: String, better: bool) -> void:
	var note := RushNote.new()
	overlay = note
	ui.add_child(note)
	note.setup(self, false, "crash", {"why": why, "stations": passed, "m": metres(), "t": run_t, "new_best": better and passed > 0 and had + had_m > 0, "best": had, "best_m": had_m})


func _better() -> bool:
	return not helped and (passed > had or passed == had and metres() > had_m)


## The best so far is kept too, not only at the end: leaving through the pause lost it.
func _keep(cfg: ConfigFile, more := 0) -> bool:
	var some := super._keep(cfg, more)
	if _better():
		_write_best(cfg)
		some = true
	return some


func _write_best(cfg: ConfigFile) -> void:
	cfg.set_value("rush", "stations_" + car_id, passed)
	cfg.set_value("rush", "metres_" + car_id, metres())


## On from where it ended (rush_note.gd): on the middle of the road there, standing, with petrol to go on with.
func carry_on() -> void:
	helped = true
	touches.clear()  # (a finger lifted while the page stood still was never heard of)
	carry_hold = false
	for k in 4:  # (its tyre marks end where it crashed)
		if live_skid[k] != null:
			_still_skid(k)
	for k in 2:
		if live_tear[k] != null:
			_still_tear(k, true)
	skid_on = [false, false]
	var i := clampi(progress_i, 1, road.size() - 2)
	pos = road[i]
	vdir = _dir_at(i)
	heading = vdir
	speed = 60.0
	slip = 0.0
	slip_v = 0.0
	spin = 0.0
	slide = Vehicles.new_slide()
	shove = Vector2.ZERO
	wall_t = 0.0
	wall_v = INF
	wall_w = 0.0
	airborne = false
	car_vz = 0.0
	car_z = _ground(pos)
	if empty_t >= 0.0 or fuel < 0.3:
		fuel = 1.0 if empty_t >= 0.0 else 0.3
	empty_t = -1.0
	on_road = true
	why_over = ""
	if cops != null:
		cops.let_go()
	state = "play"
	if wreck != null and wreck.on:
		wreck.whole()
		_follow(9.0)  # (everything stands still while it counts down: the picture goes back to the road at once)
		depth.update(9.0, cam.get_screen_center_position(), _ground(pos))
		top.queue_redraw()


func _open_edge(l: float, side: float) -> bool:
	for st: Dictionary in stops.all:
		if side == float(st["side"]) and absf(l - float(st["at"])) < 400.0:
			return true
	return false


func _notification(what: int) -> void:  # (drift.gd pauses a drive itself; a stop goes on to its end first)
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		away = true
		if state == "play" and overlay is RushNote:  # (left just as it went on after "continue": a pause like any other)
			overlay.queue_free()
			overlay = null
			_pause(true)
		if state == "rest":
			touches.clear()
			keep_run()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED] and state != "rest":  # (left during a stop: it ends in a pause)
		away = false


func pause_done(note: Node) -> void:
	super.pause_done(note)
	pause_btn.visible = state == "play"


func _exit_tree() -> void:
	super._exit_tree()
	if rival != null:
		rival.leave()
	if cops != null:
		cops.leave()
	heat.leave()


func _back() -> void:
	if state == "rest":
		return  # (a moment: the stop ends by itself)
	super._back()

