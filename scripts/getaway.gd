extends "res://scripts/chase.gd"
## A getaway (ui/getaways.gd has the five; drawings: phase5-getaways): the police chase with an end. A garage stands up the road with its
## door open; the game turns the car in, the door drops and the police shoot past. Caught or wrecked, the same one again. The fifth wins the
## police's own car. The endless chase (chase.gd) stays as it is beside it.

const Ways = preload("res://scripts/ui/getaways.gd")
const Safe = preload("res://scripts/getaway_garage.gd")
const GetawayGauge = preload("res://scripts/getaway_gauge.gd")
const GetawayNote = preload("res://scripts/getaway_note.gd")
const PagesS = preload("res://scripts/ui/pages.gd")
const PX := 17000.0  # px of road in a km
const LEADS := 930.0  # px the road to the garage takes, from where it begins to be laid
const EARLY := 450.0  # and how much sooner than that it is tried: there is not room for it everywhere, and it came late more often than not
const DRY := 2200.0  # px before that the port gives way to another place: on the land's side alone there was often no room, and it came 180 m late
const SEEN := 560.0  # px before its door the red line on its side is open
const FROM := 330.0  # px before its door the game takes the car over
const STOPS := 340.0  # px/s² it slows down by on its way in
const SLOWS := 300.0  # px/s it turns in at
const NOSE := 0.42  # rad its nose is turned in further than it goes, half way
const DROP := 0.27  # s the door takes
const WORD := [0.2, 1.25]  # s after that: "got away" stands over the roof, from, to
const LONGEST := 2.4  # s after it, at the most, until the page comes; earlier once the police are past
const HOURS := {"sun": 0.2, "moon": 3.85, "storm": 3.85}  # (night.gd)
const RAIN := 0.95

var which := 0  # which of the five (from 0),
var way := {}  # and what it is
var goal := INF  # the road's length where its garage should be
var safe: Safe
var shown_left := 0.0  # px still to go, as the screen has it,
var counted := 0.0  # and the road's length that was counted at
var path := PackedVector2Array()  # the car's way in,
var path_s := PackedFloat32Array()  # its length up to each point,
var gone := 0.0  # how far along it the car is
var turn := 0.0  # which way it bends
var body := 0.0
var shut_t := -1.0  # s since the door began to drop
var cam_k := 0.0
var got_in := false
var won_car := false  # the prize, just now
var paid_more := 0
var pic := ""  # the picture on the page to come, being read since it turned in (read as it popped up, the page stopped for it)


func _init() -> void:
	super._init()
	event = "getaway"
	free_pays = false


func _build(paper_tex: Texture2D) -> void:
	which = Ways.now(_load())
	way = Ways.WAYS[which]
	super._build(paper_tex)
	gauge = GetawayGauge.new()
	gauge.setup(self)


func _ready() -> void:
	super._ready()
	had = Ways.furthest(_load(), which)
	had_m = had
	goal = from_len + float(way["km"]) * PX
	counted = from_len
	shown_left = goal - from_len
	if night != null:
		morning = HOURS[way["sky"]]
		night.hour = morning
		if sky != null:
			sky.todo = [{"a": 98.0, "b": 99.0, "rain": 0.0, "mist": 0.0, "storm": false}, {"a": 99.0, "b": 100.0, "rain": 0.0, "mist": 0.0, "storm": false}]
			if way["sky"] == "storm":
				sky.todo.push_front({"a": morning - 1.0, "b": morning + 9.0, "rain": RAIN, "mist": 0.0, "storm": true})
				night.wet = 1.0  # (it has been raining for a while)


## It stays the time of day it is.
func _hour() -> float:
	return morning + 0.8 * clampf((_progress_len() - from_len) / maxf(1.0, goal - from_len), 0.0, 1.0)


# ---------------------------------------------------------------- the garage on the road

func _near() -> bool:
	return safe == null and goal < INF and lens[lens.size() - 1] > goal - LEADS - EARLY - DRY


func _new_place() -> void:
	super._new_place()
	if _near() and plan.place == "docks":  # (another one instead)
		street.chapters.pop_back()
		plan.stretch -= 1
		plan.next_place()


func _stop_here() -> Dictionary:
	plan.dry = goal < INF and lens[lens.size() - 1] > goal - LEADS - EARLY - DRY - 5000.0  # (a port begun now would have to end at once)
	if _near() and plan.place == "docks":
		_new_place()
	if safe == null and goal < INF and lens[lens.size() - 1] > goal - LEADS - EARLY:
		var st: Dictionary = plan.lay_station(Safe.LONG, Safe.BAND, Safe.PAGE, false)
		if not st.is_empty():
			st["cuts"] = [-Safe.EDGE, Safe.EDGE]
			return st
	return super._stop_here()


## Not where the garage should come.
func _sight_now() -> String:
	var kind := super._sight_now()
	return kind if kind == "" or lens[lens.size() - 1] + (4400.0 if kind == "bigbridge" else 2100.0) < goal - LEADS - EARLY - 1200.0 else ""


func _add_stop(st: Dictionary) -> void:
	depth.flats.append([st["c"], 420.0, float(st["end_len"])])
	depth.settle()
	safe = Safe.new(self, st, way["sky"] != "sun")
	street.pending_wonder = {"la": st["la"], "lb": st["lb"], "bands": [st["band"]], "end_len": st["end_len"], "red": false, "build": func(_layer: Node, _later: Callable) -> void: pass}
	if st["place"] != "docks":  # (where the port begins beside it, the sea keeps off it in a round, not in a square)
		street.pending_wonder["shore"] = Stations._shore(st, 380.0, 430.0)


## m still to go, as they are shown.
func left_m() -> int:
	return 0 if got_in else maxi(0, ceili(shown_left / 17.0))


## The road can't always be laid so that the garage comes just where it should: the figure then runs a little slower or quicker than the
## road, and is at 0 at its door.
func _count_down() -> void:
	var now := _progress_len()
	var real := (safe.at if safe != null else maxf(goal, lens[lens.size() - 1] + LEADS)) - now
	if real > 1.0 and now > counted:
		shown_left = maxf(0.0, shown_left * (1.0 - minf(1.0, (now - counted) / (real + now - counted))))
	counted = maxf(counted, now)


func all_m() -> int:
	return roundi(float(way["km"]) * 1000.0)


## m of it that are behind you.
func far_m() -> int:
	return clampi(all_m() - left_m(), 0, all_m())


# ---------------------------------------------------------------- the way in

func _drive(delta: float) -> void:
	super._drive(delta)
	if state != "play":
		return
	_count_down()
	if safe == null:
		return
	var s := (pos - safe.c).dot(safe.way)
	var i: int = mini(progress_i, road.size() - 1)
	var out := (pos - road[i]).dot(Vector2.from_angle(_dir_at(i) + PI * 0.5)) * float(safe.side)
	if _progress_len() > safe.at - FROM - 80.0 and s > -FROM or _open_edge(lens[i], safe.side) and out > widths[i] * 0.5 + 10.0:  # (or it was steered for the door by itself, sooner than that)
		_turn_in()


## The red line on the garage's side is open from where its light is seen: who steers for the door was wrecked in front of it.
func _open_edge(l: float, side: float) -> bool:
	return super._open_edge(l, side) or safe != null and side == float(safe.side) and l > safe.at - SEEN and l < safe.at + 100.0


## (The frame it is turned in in still counted: a drift begun then was shown, never paid.)
func _score(delta: float) -> void:
	if state == "play":
		super._score(delta)


func _turn_in() -> void:
	state = "rest"
	shove = Vector2.ZERO  # (nothing left over from the drive: rush_stop.gd watch)
	wall_t = 0.0
	wall_v = INF
	wall_w = 0.0
	airborne = false
	car_vz = 0.0
	car_z = _ground(pos)
	pause_btn.visible = false
	if escape != null:
		escape.burn = 0.0
	_bank_chain()
	for st in stamps:  # (one still on its way to the total counts now: drift.gd _crash)
		st["t"] = clock - STAMP_HOLD - 0.45
	got_in = true
	_keep_it()
	# a bend from where it is, the way it goes, to straight in through the door
	var to: Vector2 = safe.p(0.0, Safe.IN)
	var far := pos.distance_to(to)
	var b := pos + Vector2.from_angle(vdir) * far * 0.42
	var c: Vector2 = safe.p(0.0, -Safe.SET - 20.0) - safe.back * maxf(0.0, far * 0.18 - 40.0)
	path = PackedVector2Array()
	path_s = PackedFloat32Array()
	for k in 61:
		var q := pos.bezier_interpolate(b, c, to, k / 60.0)
		path_s.append(0.0 if k == 0 else path_s[k - 1] + q.distance_to(path[k - 1]))
		path.append(q)
	gone = 0.0
	turn = signf(wrapf(safe.back.angle() - vdir, -PI, PI))
	body = wrapf(heading - vdir, -PI, PI)
	speed = maxf(speed, 120.0)
	police.come_by()
	pic = "res://art/ui/cars/%s.webp" % (Ways.PRIZE if won_car else car_id)
	if ResourceLoader.exists(pic):
		ResourceLoader.load_threaded_request(pic)
	else:
		pic = ""


func _pull_in(delta: float) -> void:
	var all := path_s[path_s.size() - 1]
	var left := all - gone
	if left > 0.5:
		speed = minf(move_toward(speed, SLOWS, 420.0 * delta), maxf(22.0, sqrt(2.0 * STOPS * left)))
		gone = minf(all, gone + speed * delta)
		var k := clampi(path_s.bsearch(gone), 1, path_s.size() - 1)
		var at := path[k - 1].lerp(path[k], (gone - path_s[k - 1]) / maxf(0.001, path_s[k] - path_s[k - 1]))
		var dir := path[k] - path[k - 1]
		if dir.length() > 0.01:
			vdir = lerp_angle(vdir, dir.angle(), 1.0 - exp(-delta * 18.0))
		pos = at
	else:
		speed = 0.0
		vdir = lerp_angle(vdir, safe.back.angle(), 1.0 - exp(-delta * 12.0))
	var u := gone / maxf(1.0, all)
	body = lerpf(body, turn * NOSE * sin(PI * clampf(u / 0.72, 0.0, 1.0)), 1.0 - exp(-delta * 7.0))
	heading = vdir + body
	slip = absf(body)
	drift_amt = clampf(slip / 0.7, 0.0, 1.0) if speed > 60.0 else 0.0
	slip_v = 0.0
	yaw = 0.0
	held_side = 0
	if night != null:  # (its lights go out as its nose is through the door: they shone out of the back of the garage)
		night.mine_out = smoothstep(230.0, 130.0, left)
	if shut_t < 0.0 and left < 34.0:
		shut_t = 0.0
		_play("rattle", -5.0, 0.8)
	elif shut_t >= 0.0:
		var was := shut_t
		shut_t += delta
		safe.set_open(1.0 - pow(clampf(shut_t / DROP, 0.0, 1.0), 2.0))
		if was < DROP and shut_t >= DROP:
			_play("plate", -2.0, 0.75)
			_play("land", -6.0, 0.8)
			Game.vibrate(45)
		if overlay == null and shut_t > DROP + WORD[1] and (police.gap < -420.0 or shut_t > DROP + LONGEST):
			_won()


## s until the door is down, about.
func door_in() -> float:
	return maxf(0.0, (path_s[path_s.size() - 1] - gone) / maxf(60.0, speed * 0.62)) + DROP if shut_t < 0.0 else maxf(0.0, DROP - shut_t)


func _process(delta: float) -> void:
	if state == "rest" and got_in and not (overlay is GetawayNote and overlay.info.has("win")):  # (a pause may still be going off the screen)
		_pull_in(delta)
	super._process(delta)


func _follow(delta: float) -> void:
	if not got_in:
		super._follow(delta)
		return
	cam_k = minf(1.0, cam_k + delta / 1.3)
	var z := _drive_zoom()
	_ease_eye(delta)
	_look_ahead(delta, z)
	_aim((eye + lead).lerp(safe.p(0.0, 10.0), smoothstep(0.0, 1.0, cam_k)), z * lerpf(1.0, 1.08, smoothstep(0.0, 1.0, cam_k)), 1.0)
	cam.offset = Vector2.ZERO
	_make_room(1.0 - smoothstep(0.0, 1.0, cam_k))


func _engine(delta: float) -> void:
	super._engine(delta)
	if shut_t <= 0.0:
		return
	var k := maxf(0.0001, 1.0 - smoothstep(0.0, 0.7, shut_t))  # (switched off, behind the door)
	for ly: Array in engine_layers:
		for q in 2:
			if ly[q] != null:
				(ly[q] as AudioStreamPlayer).volume_db += linear_to_db(k)


func _draw_hud(n: Node2D) -> void:
	super._draw_hud(n)
	if shut_t < DROP + WORD[0] or overlay != null:
		return
	var a := shut_t - DROP - WORD[0]
	var at := _on_screen(safe.p(0.0, Safe.DEEP)) + Vector2(0, 62.0 - Safe.TALL * cam.zoom.y * 0.47)  # (its point on the far edge of the roof)
	n.draw_set_transform(at, 0.0, Vector2.ONE * Lino.pop(a, 0.18))
	Lino.word(n, "got away", Vector2.ZERO, Lino.INK, 56.0)
	n.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- what is kept, and the pages

func pause_stats() -> Array:
	return [["points", Lino.thousands(points())], ["to go", Lino.thousands(left_m()) + " m"], ["police", "%s m behind" % Lino.thousands(maxi(0, roundi(police.gap / 17.0)))]]


func _better() -> bool:
	return not helped and far_m() > had


func _write_best(cfg: ConfigFile) -> void:
	cfg.set_value("chase", "far_%d" % (which + 1), far_m())


## Got away: into the save at once, whatever happens to the game after it (the points, the next one, and with the fifth the car).
func _keep_it() -> void:
	var cfg := _load()
	paid_more = way["pays"]
	if which >= Ways.done(cfg):
		cfg.set_value("chase", "got", which + 1)
		if which + 1 >= Ways.WAYS.size() and not Vehicles.won(cfg, Ways.PRIZE):
			won_car = true
			var before := Ladder.opened(cfg)
			cfg.set_value("garage", "won", (cfg.get_value("garage", "won", []) as Array) + [Ways.PRIZE])
			Ladder.news(cfg, before)
			cfg.set_value("news", "cars", Ladder.due(cfg, "cars") + [Ways.PRIZE])  # (crossed off once its page has been seen)
	_keep(cfg, paid_more)
	cfg.save(SAVE)


func _won() -> void:
	var cfg := _load()
	var id := car_id
	var many := which + 1
	var last := many >= Ways.WAYS.size()
	var name := "Getaway %d" % many
	if pic != "":
		Lino._pics[pic] = ResourceLoader.load_threaded_get(pic)
		pic = ""
	var o := {"tag": name + ", police chase", "big": "got away", "sub": "%s points, +%s for the garage" % [Lino.thousands(points()), Lino.thousands(paid_more)],
		"line2": "%s points" % Lino.thousands(points()), "sub_y": 12.0, "card": ["garage", "+" + Lino.thousands(paid_more)], "from": 0.3, "a": 1.9, "burst": [0.45, 450.0, 250.0],
		"bar": PagesS.run_bar(cfg, earned0), "bar_at": 1.6, "name_at": 1.3, "hero": func(n: CanvasItem, a: float) -> void: Ways.hero_in(n, a, id, many)}
	if won_car:
		o.merge({"prize": true, "hero": Ways.hero_prize, "name": Lino.car_name(Ways.PRIZE), "get": "is yours", "name_at": 0.9, "word": "use it",
			"to": {"next": {"use": Ways.PRIZE}, "hero": {"car": Ways.PRIZE}}, "shown": [Ways.PRIZE]}, true)
	elif last:
		o.merge({"name": "+" + Lino.thousands(int(cfg.get_value("points", "earned", 0)) - earned0), "get": "drift points", "word": "again", "to": {"next": {"again": true}, "hero": {"again": true}}})
	else:
		var next: Dictionary = Ways.WAYS[many]
		o.merge({"name": "Getaway %d" % (many + 1), "get": next["says"], "word": "getaway %d" % (many + 1), "to": {"next": {"again": true}, "hero": {"again": true}}})
	var note := GetawayNote.new()
	overlay = note
	ui.add_child(note)
	note.setup(self, false, "race", {"win": o})


func _end_page(why: String, _better_: bool) -> void:
	var note := GetawayNote.new()
	overlay = note
	ui.add_child(note)
	note.setup(self, false, "crash", {"why": why, "stations": 0, "points": points(), "m": metres(), "t": run_t, "new_best": false, "best": 0, "best_m": 0,
		"which": which, "got": far_m(), "all": all_m(), "furthest": had, "car": car_id})


## On the page of a getaway you won: home, as on every other page at the end. (On the way in there is nothing to go back from: rush.gd.)
func _back() -> void:
	if got_in and overlay is GetawayNote and not is_instance_valid(overlay.settings):
		_home()
	elif got_in and overlay is PauseNote and is_instance_valid(overlay.settings):
		overlay.settings.queue_free()
	else:
		super._back()


func _exit_tree() -> void:
	super._exit_tree()
	if pic != "":  # (asked for and never fetched: left before the page came)
		ResourceLoader.load_threaded_get(pic)
	safe = null
