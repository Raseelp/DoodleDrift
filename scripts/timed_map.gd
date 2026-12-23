extends "res://scripts/drift.gd"
## What every map driven against the clock has (city_map.gd, and by it mall_map.gd): the same car, marks, smoke and sound as the
## endless run (drift.gd), but no road is made as it goes; a line, a clock, the target, your best and its ghost. The map
## itself says where it is (_laying), what a lap is (_gates) and what stops the car (_hits).

const Brush = preload("res://scripts/brush.gd")
const Ink = preload("res://scripts/ink.gd")
const Pages = preload("res://scripts/ui/pages.gd")
const Kit = preload("res://scripts/street_kit.gd")
const CONE_SECS := 1.0  # (a second of penalty is a second)
## Time attack scores drift points, not time (Raseel, 2026-12-21): the lap's points are the drifts banked in it; more is
## better. The target, your best, the ghost's gap and every page show points. The switch: drift_points.gd ON.
const POINTS := DriftPoints.ON
## Your best lap driven beside you as a pale car: only when time is what counts (Raseel, 2026-12-22: not in the drift trial). The lap is
## still written down, for the ghosts planned later.
const GHOST := not POINTS
const CUT_PTS := 300.0  # points off for each second a corner cut would have saved (city_map.gd _cut)
const STILL_S := 2.0  # drifting this long without getting further round the lap pays nothing (no circling in one place)
var pts_from := 0  # the score when this lap began
var rec_pts := PackedFloat32Array()  # the lap's points at each rec
var ghost_pts := PackedFloat32Array()  # and the best lap's
var far_frac := 0.0  # how far round the lap the car has got
var far_t := 0.0  # when it last got further
var card_cfg: ConfigFile  # the save, read once for the start card
var peeked := false  # your best here has been read for the start card
var lap_limit := 0.0  # s the lap must be done in (drift_points.gd LIMIT); 0: none
var hit_target := false  # this map's target has been reached, now or before, with any car
var late_at := -9.0  # when the time ran out (the lap starts again a moment later)
const RED_INK := Color(0.75, 0.16, 0.15, 0.9)
const PEN := Color(0.15, 0.15, 0.19, 0.92)
const MARKS_FADE := 0.6  # tyre marks and rips start to fade this many laps after they were made
const MARKS_GONE := 1.0  # and are gone by this many
const ROLL := 3.0  # s the car rolls to a stop after the lap that opened something
const READY := 0.6  # a retry pulls away by itself after this long
const FADE := 0.22
const REC := 0.1
const LINE := 5.0  # s the card over the line stands, the last 0.4 of them going
const LINE_HIT := 3.7  # s after a line that opened the duel, the card grows into the page

var load_line: Node2D  # on the cover: a pencil line filling while the land is drawn
var fade_rect: ColorRect
var event := ""  # what was chosen on the way here
var gone := 0.0  # how far the car has driven since the map was opened
var lap_long := 1.0  # once round the lap
var first := true  # the first go waits for a tap on "tap to start"
var page_pics: Array = []  # (_page_pics)
var start_tap := preload("res://scripts/ui/tap.gd").new()
var start_r := Rect2()  # where that button is (nowhere until it is drawn)
var ready_t := 0.0
var lap_on := false
var run_t := 0.0
var lap_no := 1
var cones_hit := 0  # seconds of penalty
var final_t := 0.0
var best_t := 0.0  # 0: none yet
var last_best := 0.0  # the best before this lap
var lap_done := -9.0  # when the last lap ended (its time shows for a while)
var car_id := ""
var fanfare := ""  # "medal" (the target, for the first time) or "best", played a moment after the finish (_process)
var fanfare_t := 0.0
var gap_on := false  # a lap to compare with (the ghost of your best)
var gap_shown := 0.0  # seconds behind (+) or ahead (-) of it, where you are now
var gap_t := 0.0
## Redesign: the screen poppers made way for the paper chips round the time (the confetti machines at the line stay).
const SCREEN_POPPERS := false
var res := {}  # the last event's result, shown for a while: {t, last, hit, up, left, opens, near}
var rec := PackedVector3Array()  # this run so far, every REC s: (x, y, heading)
var ghost := PackedVector3Array()  # the best run like it, driven beside you
var ghost_layer: Node2D
var over_t := -1.0  # s since the lap that opened something (-1: it hasn't): the car rolls to a stop, and it is written up
var roll_from := 0.0
var win := {}  # the page of the lap that opened the duel (_duel_page)
var save_as := ""  # the name its times and ghosts are kept under


func _ready() -> void:
	super._ready()
	depth.strength = 0.0


## Draws a little more of the place; true while there is more to do. Never while driving.
func _laying() -> bool:
	return false


var _lay_f := -1
var _lay_v := false


## _laying, done once a frame however often it is asked (a race asked twice: the city was built twice a frame, the
## loading page at 7 FPS; docs/perf-60fps-plan.md fix 15).
func _laying_now() -> bool:
	if _lay_f != Engine.get_process_frames():
		_lay_f = Engine.get_process_frames()
		_lay_v = _laying()
	return _lay_v


## How far it has got, 0 to 1.
func _laid() -> float:
	return 1.0


func _gates(_was: Vector2, _delta: float) -> void:
	pass


func _hits(_was: Vector2) -> void:
	pass


func _reset() -> void:
	pass


## On the screen: what this map has to say.
func _own_hud(_n: Node2D) -> void:
	pass


func _fit() -> void:
	fade_rect.size = get_viewport_rect().size


func _grow_road(_ahead := 0.0) -> void:
	pass


func _ground(_p: Vector2) -> float:
	return 0.0


## Tyre marks and rips last about a lap: each bit is stamped with how far the car had gone when it was made.
func _still(parts: Array, pts: PackedVector2Array) -> void:
	if mark_bucket != null and not still_marks.is_empty() and gone - float(still_marks[-1]["from"]) > 200.0:
		mark_bucket = null  # (not in with much older marks, which go sooner)
	super._still(parts, pts)
	var last: Dictionary = still_marks[-1]
	if not last.has("from"):
		last["from"] = gone
	last["at"] = gone


func _track() -> void:
	gone += speed * get_process_delta_time()
	while not still_marks.is_empty() and gone - float(still_marks[0]["at"]) > lap_long * MARKS_GONE:
		var old: Dictionary = still_marks.pop_front()
		if old["node"] == mark_bucket:
			mark_bucket = null
		(old["node"] as Node).queue_free()
	for m in still_marks:  # oldest first
		var a := 1.0 - smoothstep(MARKS_FADE, MARKS_GONE, (gone - float(m["at"])) / lap_long)
		if a >= 1.0:
			break
		(m["node"] as Node2D).modulate.a = a


## The marks being drawn are finished where they are.
func _end_marks() -> void:
	for k in 4:
		if live_skid[k] != null:
			_still_skid(k)
	for k in 2:
		if live_tear[k] != null:
			_still_tear(k, true)
	skid_on = [false, false]


## The same pencil line as the game's first loading page (main.gd).
func _draw_load(n: Node2D) -> void:
	var a := Vector2(view.x * 0.25, view.y * 0.5)
	var b := Vector2(view.x * 0.75, view.y * 0.5)
	n.draw_line(a, b, Color(0.2, 0.2, 0.24, 0.12), 3.0)
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(a.lerp(a.lerp(b, maxf(0.01, _laid())), i / 24.0) + Vector2(0, sin(i * 1.7) * 0.8))
	n.draw_polyline(pts, Color(0.2, 0.2, 0.24, 0.85), 3.0, true)


func _go() -> void:
	first = false
	earned0 = int(_load().get_value("points", "earned", 0))
	card_cfg = null  # (read again the next time a card shows)
	state = "play"
	_play("start", -6.0, 1.0, false)
	pause_btn.visible = true


## The start: a tap on its button. Nothing touched before it steers.
func _unhandled_input(event: InputEvent) -> void:
	if state == "ready" and first:
		var f := start_tap.event(event, [[start_r, _tapped]] if ready_t > 0.3 and start_r.has_area() else [])
		if f.is_valid():
			f.call()
		return
	super._unhandled_input(event)


func _tapped() -> void:
	touches.clear()
	Sfx.tap()
	_go()


## "tap to start", at the foot of a start card.
func _start_btn(n: Node2D) -> void:
	start_r = Rect2(view.x * 0.5 - 264.0, view.y - Lino.safe_bottom(n) - 310.0, 528, 150)
	Lino.button(n, start_r, "tap to start", {"c": Pages.PRESSED if start_tap.holds(start_r) else Lino.RED, "z": 88.0})


func _process(delta: float) -> void:
	if fanfare != "" and clock >= fanfare_t:
		_play(fanfare, -4.0, 1.0, false)
		if fanfare == "medal":
			_play("cheer_big", -8.0, 1.0)
		elif fanfare == "best":
			_play("cheer_small", -9.0, 1.0)  # (a short cheer from the crowd as the paper flies)
		fanfare = ""
	match state:
		"ready":
			if not peeked:  # (the start card shows your best before the first lap has begun: _begin reads it then)
				peeked = true
				_read_mine(_load(), "run")
			if _laying_now():  # (still drawing it, under the cover)
				load_line.queue_redraw()
			else:
				ready_t += delta
			if not first and ready_t >= READY:
				_go()
	super._process(delta)
	_party_step(delta)
	_gap_step(delta)
	var want := 0.0
	if state == "ready":
		want = 1.0 - smoothstep(0.0, FADE, ready_t)
	fade_rect.color.a = want
	load_line.modulate.a = want if first else 0.0
	_under_cover()


## Speed switch (docs/perf-60fps-plan.md fix 16): while the loading page covers all of it and it is still being built,
## the world isn't drawn (as the menu does, ui/front.gd). False: drawn under the cover too.
const HIDE_UNDER_COVER := true


func _under_cover() -> void:
	if HIDE_UNDER_COVER and fade_rect != null:
		var hide := fade_rect.color.a >= 0.999 and fade_rect.visible and (state != "ready" or _laying_now())  # (at the start: shown again under the cover once built, so its first drawing, a heavy frame, isn't seen)
		if world.visible == hide:
			world.visible = not hide


func _move(delta: float) -> void:
	on_road = true
	var cruise: float = hd["SPEED"]
	if speed < cruise:
		if speed < hd["STRONG_PULL"]:
			speed = move_toward(speed, minf(cruise, hd["STRONG_PULL"]), hd["ACCEL"] * delta)
		if speed >= hd["STRONG_PULL"] - 0.01:
			speed += (cruise - speed) * (1.0 - exp(-delta * TOP_EASE))
	else:
		speed += (cruise - speed) * (1.0 - exp(-delta * 0.7))
	var was := pos
	_roll(delta)
	if lap_on:
		run_t += delta
	if late_at < 0.0:  # (out of time: no new lap from the line until the reset)
		_gates(was, delta)
	if lap_on and lap_limit > 0.0 and run_t >= lap_limit and over_t < 0.0:  # (out of time, after the line so a lap ending this frame still counts: it is no lap, but its points go to the total)
		_bank_chain()
		keep_run()
		var late_pts := _live()
		lap_on = false
		late_at = clock
		gap_on = false
		_play("penalty", -4.0, 0.8)
		Game.vibrate(30)
		if overlay != null:  # (a pause still on its way back out: this takes its place)
			overlay.queue_free()
		var note := PauseNote.new()
		overlay = note
		ui.add_child(note)
		note.setup(self, false, "late", {"lost": {"tag": "Drift trial, " + Front._place_name(_map_key()), "big": "out of time",
			"sub": "%s of %s points" % [_val(late_pts), _val(_goal())], "bar": Pages.run_bar(_load(), earned0)}})
		pause_btn.visible = false
	if lap_on:
		while rec.size() * REC <= run_t:
			rec.append(Vector3(pos.x, pos.y, heading))
			if POINTS:
				rec_pts.append(_live())
	_hits(was)
	if over_t >= 0.0:
		over_t += delta
		speed = minf(speed, roll_from * (1.0 - smoothstep(0.0, ROLL, over_t)))
		if overlay == null and clock - lap_done >= (LINE_HIT if win.has("a") else LINE - 0.4):
			_write_up()


# ---------------------------------------------------------------- the target, your best and the ghost

func _just_drive() -> bool:
	return false


func _run_points() -> float:
	return _live() if POINTS and lap_on else 0.0


## Your best here in this car, whether the target has been reached, and the time a lap may take.
func _read_mine(cf: ConfigFile, kind: String) -> void:
	best_t = float(cf.get_value("map_" + save_as, _best_key(kind), 0.0))
	hit_target = Ladder.reached(cf, _map_key())
	lap_limit = DriftPoints.limit(_map_key()) if get("race") == null else 0.0


func _ghost_file(kind: String) -> String:
	return "user://ghost_%s_%s%s_%s.dat" % [save_as, "pts2_" if POINTS else "", kind, car_id]


## (pts2: points were counted another way before 2026-12-22, and those bests can't be compared with today's)
func _best_key(kind: String) -> String:
	return ("pts2_%s_%s" if POINTS else "%s_%s") % [kind, car_id]


## This map's target, the same for every car (drift_points.gd).
func _goal() -> float:
	return DriftPoints.target(_map_key())


## The lap so far: its time, or its points (the chain still going counts, at its combo).
func _live() -> float:
	if not POINTS:
		return run_t + cones_hit * CONE_SECS
	return maxf(0.0, score - pts_from + _chain_now() - cones_hit * CUT_PTS)


## A lap's time or points as shown; short: a target's, to a tenth.
func _val(v: float, short := false) -> String:
	if POINTS:
		return Lino.thousands(roundi(v))
	return Lino.clock(v, 1) if short else Lino.clock(v)


## Whether `a` beats `b` (b 0: there is none yet).
func _beats(a: float, b: float) -> bool:
	if b <= 0.0:
		return true
	return a > b if POINTS else a < b


func _hit(v: float) -> bool:
	return v >= _goal() if POINTS else v <= _goal()


## With POINTS: drifting that gets no further round the lap keeps its chain but adds nothing to it.
func _score(delta: float) -> void:
	if not (POINTS and lap_on):
		super._score(delta)
		return
	var f := _lap_frac()
	if f > far_frac or f < far_frac - 0.5:
		far_frac = f
		far_t = clock
	var cp := chain_pts
	var sp := side_pts
	super._score(delta)
	if clock - far_t > STILL_S and chain_on:
		chain_pts = minf(chain_pts, cp)
		side_pts = minf(side_pts, sp)


## An event starts: its best time and that run's ghost, in this car.
func _begin(kind: String) -> void:
	rec = PackedVector3Array()
	ghost = PackedVector3Array()
	rec_pts = PackedFloat32Array()
	ghost_pts = PackedFloat32Array()
	if POINTS:
		_bank_chain()  # (a drift from before the line is not this lap's: else circling before it would count, STILL_S)
	pts_from = int(score)
	paid = 0
	far_frac = 0.0
	far_t = clock
	_read_mine(_load(), kind)
	gap_on = false
	if best_t > 0.0 and FileAccess.file_exists(_ghost_file(kind)):
		var f := FileAccess.open(_ghost_file(kind), FileAccess.READ)
		var got = f.get_var() if f != null else null
		if got is PackedVector3Array:
			ghost = got
		var pts = f.get_var() if POINTS and f != null and f.get_position() < f.get_length() else null
		if pts is PackedFloat32Array:
			ghost_pts = pts


func _finish(kind: String) -> void:
	if POINTS:
		_bank_chain()  # (the drift over the line counts in this lap)
	var left := maxi(0, int(lap_limit - run_t)) if POINTS else 0  # (whole seconds, as the clock shows them)
	final_t = _live() + left * DriftPoints.LEFT_PTS
	last_best = best_t
	var cfg := _load()
	if _beats(final_t, best_t) and (final_t > 0.0 or not POINTS):
		best_t = final_t
		cfg.set_value("map_" + save_as, _best_key(kind), best_t)
		var f := FileAccess.open(_ghost_file(kind), FileAccess.WRITE)
		if f != null:
			f.store_var(rec)
			if POINTS:
				f.store_var(rec_pts)
	var hit := _hit(final_t)
	var before := Ladder.opened(cfg)
	var up := hit and not hit_target  # (reached for the first time)
	if up:
		hit_target = true
		cfg.set_value("map_" + save_as, "medal_%s_%s" % [kind, car_id], Ladder.MEDALS)  # (kept as the gold medal it was: ladder.gd MEDALS)
		cfg.set_value("map_" + save_as, "medal_" + kind, Ladder.MEDALS)
	fanfare = "medal" if up else ("best" if last_best > 0.0 and _beats(final_t, last_best) else "")
	fanfare_t = clock + 0.75  # (after the bell and the stamp)
	if POINTS:
		Ladder.add_points(cfg, maxi(0, int(final_t) - paid))
		paid = maxi(paid, int(final_t))
	var paint_won: bool = hit and final_t >= DriftPoints.hard(_map_key()) and not Ladder.skin(cfg, car_id)
	if paint_won:
		Ladder.win_skin(cfg, car_id)  # (its special paint: looks.gd)
	Ladder.news(cfg, before)
	cfg.save(SAVE)
	win = {}
	if hit:
		win = _duel_page(cfg, left) if Ladder.fresh(cfg, before).has(_map_key() + "_duel") else _hit_page(cfg, left)
	if paint_won and SpecialPage.ON and not win.is_empty():
		win = SpecialPage.of(win, car_id, win)
	res = {"t": final_t, "last": last_best, "hit": hit, "up": up, "left": left}
	gap_on = false
	lap_done = clock
	if last_best > 0.0 and _beats(final_t, last_best) and final_t != last_best or hit:
		_celebrate()
	if hit:  # (no next lap: its page. A map the points opened waits for the end of the run)
		over_t = 0.0
		roll_from = speed
		lap_on = false
	_play("finish", -4.0, 1.0, false)
	_play("stamp", -2.0, 0.9)
	Game.vibrate(25)


const SpecialPage = preload("res://scripts/ui/special_page.gd")


## What the page of any lap that reached the target has.
func _over(cfg: ConfigFile, left: int) -> Dictionary:
	return {"a": LINE_HIT, "burst": [1.9 if left > 0 else 0.1, 470.0, 270.0], "line": [left, left * DriftPoints.LEFT_PTS], "tag": "Drift trial, " + Front._place_name(_map_key()),
		"big": _val(final_t), "sub": "target reached", "bar": Pages.run_bar(cfg, earned0)}


## The page of a lap that reached the target when the duel was open already: your car, your best, and the next thing to do.
## What the page of a target reached shows, read while the loading cover is up: read at the line it was a jolt with the car still going.
func _page_pics() -> void:
	var map := _map_key()
	page_pics = [Lino.my_pic(car_id), Lino.car_pic(String(Ladder.PRIZE.get(map, "")))]
	for path: String in ["res://art/ui/win/paint_%s.webp" % car_id, "res://art/ui/win/duel_city.webp" if map == "city" else "res://art/ui/maps/m_%s.webp" % map]:
		if ResourceLoader.exists(path):
			page_pics.append(load(path))


func _hit_page(cfg: ConfigFile, left: int) -> Dictionary:
	var map := _map_key()
	var mine := car_id
	var says := ""
	var paint: Texture2D
	if POINTS and not Ladder.skin(cfg, mine):
		says = "%s wins the %s paint" % [Lino.thousands(int(DriftPoints.hard(map))), DriftPoints.PAINT[mine]]
		paint = load("res://art/ui/win/paint_%s.webp" % mine)
	var better := last_best <= 0.0 or _beats(final_t, last_best)
	var next := Pages.next_thing(cfg, map, mine)
	return _over(cfg, left).merged({"hero": func(n: CanvasItem, a: float) -> void: Pages.hero_own(n, a, mine, says, paint),
		"name": "new best" if better else "your best", "get": "first lap with this car" if last_best <= 0.0 else (_val(last_best) + " before" if better else _val(last_best)), "name_at": 0.9, "bar_at": 1.6,
		"word": next["word"], "to": {"next": next["to"], "hero": {"car": mine}}})


## The page of the lap that opened the duel: its card over the line grows into it (ui/pages.gd).
func _duel_page(cfg: ConfigFile, left: int) -> Dictionary:
	var map := _map_key()
	var prize := String(Ladder.PRIZE[map])
	var street: Texture2D = load("res://art/ui/win/duel_city.webp") if map == "city" else load("res://art/ui/maps/m_%s.webp" % map)
	var tint := Color.WHITE if map == "city" else Color(0.5, 0.55, 0.78)  # (the city at night is drawn; the others: their map, dark)
	var mine := car_id
	return _over(cfg, left).merged({"prize": true,
		"hero": func(n: CanvasItem, a: float) -> void: Pages.hero_duel(n, a, street, tint, mine, prize),
		"name": "The duel", "get": "is now open", "name_at": 1.95, "y": 960.0, "cy": 620.0, "bar_at": 2.3,
		"word": "duel", "to": {"next": {"race": map + "_duel"}, "hero": {"map": map}}, "shown": [map + "_duel"]})


## A lap that reached the target, on its page.
func _write_up() -> void:
	var note := PauseNote.new()
	overlay = note
	ui.add_child(note)
	pause_btn.visible = false
	note.setup(self, false, "race", {"win": win})


## The pause's three numbers: the lap's points, how much of it is done, and the target.
func pause_stats() -> Array:
	if not lap_on and get("race") != null:  # (before the line)
		return []
	return [["points" if POINTS else "lap", _val(_live() if lap_on else 0.0)], ["target", _val(_goal(), true)],
		["time left", Lino.clock(maxf(0.0, lap_limit - run_t) if lap_on else lap_limit, 0)] if lap_limit > 0.0 else ["done", "%d%%" % roundi(_lap_frac() * 100.0 if lap_on else 0.0)]]


func _draw_ghost(n: Node2D) -> void:
	if not GHOST or ghost.size() < 2 or not lap_on:
		return
	var at := run_t / REC
	var i := int(at)
	if i + 1 >= ghost.size():
		return
	var a := ghost[i]
	var b := ghost[i + 1]
	var p := Vector2(a.x, a.y).lerp(Vector2(b.x, b.y), at - i)
	var ang := lerp_angle(a.z, b.z, at - i)
	var rel := ang - cam_rot
	var k := int(roundf(fposmod(rel, TAU) / TAU * 64.0)) % 64
	var sz := Vector2.ONE * car_px * car_scale
	var fade := 0.55 * smoothstep(40.0, 130.0, p.distance_to(pos))  # (never hiding your own car)
	n.draw_set_transform(p, wrapf(rel - TAU * k / 64.0, -PI, PI) + cam_rot, Vector2(1.0, car_tall))
	n.draw_texture_rect_region(car_tex, Rect2(-sz * 0.5, sz), Rect2((k % 8) * car_px, (k / 8) * car_px, car_px, car_px), Color(0.75, 0.8, 0.95, fade))
	n.draw_set_transform(Vector2.ZERO)


func pause_start_over() -> void:
	get_tree().paused = false
	overlay.queue_free()
	overlay = null
	touches.clear()
	late_at = -9.0
	_reset()


## (after a duel: the same as starting over)
func drive_again() -> void:
	pause_start_over()


func _back() -> void:
	if state == "ready":
		_home()
	else:
		super._back()


# ---------------------------------------------------------------- on the screen

static func clock_text(t: float) -> String:
	var c := int(roundf(t * 100.0))
	var s := "%02d.%02d" % [c / 100 % 60, c % 100]
	return "%d:%s" % [c / 6000, s] if c >= 6000 else s


func _mid(n: Node2D, s: String, y: float, size: int, col: Color) -> void:
	var font: Font = ui_font()
	_text(n, font, s, Vector2((view.x - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) * 0.5, y), size, col)


func _draw_hud(n: Node2D) -> void:
	if fade_rect == null:
		return
	hud_style = "lap"
	super._draw_hud(n)  # (the stamps counted in, the lesson)
	var showing: bool = not res.is_empty() and clock - lap_done < LINE and get("race") == null and not get("watching")
	if not showing:  # (the result on the road stands alone, as drawn; the lap's numbers come back after it)
		_own_hud(n)
	elif overlay == null or overlay is PauseNote and overlay.kind == "pause":
		var age := clock - lap_done
		var left := int(res["left"])
		Pages.line_card(n, age, roundi(res["t"]), left, left * DriftPoints.LEFT_PTS, int(_goal()), 1.0 - smoothstep(LINE - 0.4, LINE, age) if not bool(res["hit"]) else 1.0)
	steer_hint.draw(n)


func _laps() -> int:
	return 1


## Which map this is, as the unlocking order names it ("city"), from where it keeps its times.
func _map_key() -> String:
	for k in Ladder.KEPT:
		if Ladder.KEPT[k] == "map_" + save_as:
			return k
	return ""


## How far round the event: 0 at the line, 1 at the end of the last lap.
func _lap_frac() -> float:
	return 0.0


## Where you are against your best lap: the time the ghost was nearest here, a few times a second.
func _gap_step(delta: float) -> void:
	if not GHOST or not lap_on or state != "play" or ghost.size() < 3 or run_t < 2.0:
		return
	gap_t -= delta
	if gap_t > 0.0:
		return
	gap_t = 0.25
	var j0 := int(run_t / REC)
	var bi := -1
	var bd := INF
	var span := 300 if POINTS else 80  # (a points lap can be far slower or faster than the best one)
	for j in range(maxi(0, j0 - span), mini(ghost.size(), j0 + span)):
		var d := Vector2(ghost[j].x, ghost[j].y).distance_squared_to(pos)
		if d < bd:
			bd = d
			bi = j
	if bi < 0 or bd > 260.0 * 260.0:  # (not near the best lap's line at this time: no gap rather than an old one)
		gap_on = false
		return
	var g := run_t + cones_hit * CONE_SECS - bi * REC
	if POINTS:  # (behind: fewer points than the best lap had here)
		if bi >= ghost_pts.size():
			gap_on = false
			return
		g = ghost_pts[bi] - _live()
	gap_shown = g if not gap_on else lerpf(gap_shown, g, 0.6)
	gap_on = true


## The block at the top left: the points against the target, the lap's row of cuts, the time left and how much of the lap is
## done. Under it the lap before this one, and the drift being driven. Nothing else (Raseel, 2026-12-22).
func _lap_hud(n: Node2D) -> void:
	var t0 := _top()
	var lim := lap_limit > 0.0
	Lino.block(n, Rect2(24, t0 + 24, 524, 184), Lino.INK, 2)
	var v := _live() if lap_on else 0.0
	var ct := _val(v)
	var goal := _val(_goal(), true)
	var there := v > 0.0 and _hit(v) and POINTS
	Lino.text(n, ct, Vector2(42, t0 + 118), Lino.fit(ct, 100, 300), Lino.GOLD if there else Lino.PAPER)
	Lino.cap(n, "target reached" if there else "target", Vector2(530, t0 + 62), 26, Lino.PALE, 1)
	Lino.text(n, goal, Vector2(530, t0 + 116), Lino.fit(goal, 50, 180), Lino.GOLD, 1)
	Lino.cuts(n, 42, t0 + 134, 488, 22, 16, 16.0 * clampf(v / maxf(1.0, _goal()), 0.0, 1.0) if POINTS else _lap_frac() * 16.0, Lino.GOLD)
	if lim:  # the time left for the lap, light red in its last 15 s
		var left := maxf(0.0, lap_limit - run_t) if lap_on else (0.0 if late_at > 0.0 else lap_limit)
		var hot := left < 15.0
		Lino.cap(n, "time left", Vector2(42, t0 + 192), 26, Pages.LIGHT_RED if hot else Lino.PALE)
		Lino.text(n, Lino.clock(left, 1), Vector2(158, t0 + 193), 34, Pages.LIGHT_RED if hot else Lino.PAPER)
	Lino.cap(n, "lap", Vector2(404, t0 + 192), 26, Lino.PALE)
	Lino.text(n, "%d%%" % roundi(_lap_frac() * 100.0 if lap_on else 0.0), Vector2(530, t0 + 193), 34, Lino.PAPER, 1)
	var row := t0 + 220.0
	if POINTS and not res.is_empty():
		var lt: float = res["t"]
		Lino.block(n, Rect2(24, row, 500, 64), Lino.PAPER, 4, {"line": Lino.INK, "n": 0})
		Lino.cap(n, "last lap", Vector2(42, row + 44), 30, Lino.MUT)
		Lino.text(n, _val(lt), Vector2(160, row + 46), Lino.fit(_val(lt), 40, 130), Lino.INK)
		var how := "target reached" if _hit(lt) else "%s to go" % _val(ceilf(_goal() - lt))
		Lino.text(n, how, Vector2(508, row + 45), Lino.fit(how, 36, 200), Lino.INK if _hit(lt) else Lino.RED, 1)
		row += 76.0
	if chain_on and chain_pts >= 1.0 and lap_on:
		var pt := "+" + Lino.thousands(int(chain_pts))
		var w2 := Lino.width(pt, 54) + 112
		Lino.block(n, Rect2(24, row, w2, 72), Lino.INK, 6, {"n": 3})
		Lino.text(n, pt, Vector2(42, row + 55), 54)
		Lino.text(n, "×%d" % mult, Vector2(24 + w2 - 18, row + 53), 42, Pages.LIGHT_RED, 1)


## The card before the first lap: its sky, the target, the time it has to be done in, and while the duel is still to open, an
## arrow to it and a gold strip that says so (after that, your best). The button under it.
func _start_card(n: Node2D) -> void:
	if card_cfg == null:  # (read once while the card is up: it was read from storage every frame)
		card_cfg = _load()
	var map := _map_key()
	var prize := String(Ladder.PRIZE.get(map, ""))
	var duel_shut := prize != "" and not Ladder.is_open(card_cfg, map + "_duel")
	var h := 374.0 if duel_shut else 300.0
	var x := view.x * 0.5 - 328.0
	var y := view.y - Lino.safe_bottom(self) - 342.0 - h
	Lino.block(n, Rect2(x, y, 656, h), Lino.INK, 7)
	Pages.window(n, "sun", Rect2(x + 24, y + 22, 72, 64), false, Lino.PAPER)
	Lino.text(n, "drift trial", Vector2(x + 114, y + 70), 48)
	Lino.text(n, "one lap" if _laps() == 1 else "%d laps" % _laps(), Vector2(x + 632, y + 68), 34, Lino.PALE, 1)
	var goal := _val(_goal(), true)
	Lino.text(n, goal, Vector2(x + 22, y + 212), Lino.fit(goal, 138, 390.0), Lino.GOLD)
	Lino.cap(n, "points in %s" % Lino.clock(DriftPoints.limit(map), 0) if POINTS else "to beat", Vector2(x + 26, y + 262), 34, Lino.PAPER)
	if duel_shut:
		var p := sin(clock * 4.0) * 4.0
		for i in 3:  # the dotted arrow to the duel
			n.draw_rect(Rect2(x + 424 + i * 16 + p * 0.5, y + 180, 10, 6), Lino.GOLD)
		n.draw_colored_polygon(PackedVector2Array([Vector2(x + 486 + p * 0.5, y + 183), Vector2(x + 470 + p * 0.5, y + 172), Vector2(x + 470 + p * 0.5, y + 194)]), Lino.GOLD)
		Lino.block(n, Rect2(x + 496, y + 104, 140, 176), Lino.GOLD, 12, {"n": 0})
		var pic := Lino.car_pic(prize, "ink")
		if pic != null:
			n.draw_texture_rect(pic, Rect2(x + 500, y + 110, 132, 132.0 * 400.0 / 650.0), false)
		Lino.icon(n, "lock", Vector2(x + 566, y + 206), 1.0, Lino.INK)
		Lino.text(n, "duel", Vector2(x + 566, y + 266), 40, Lino.INK, 0)
		Lino.block(n, Rect2(x + 14, y + 300, 628, 58), Lino.GOLD, 13, {"n": 0})
		Lino.text(n, "reach it and the duel opens", Vector2(x + 328, y + 341), Lino.fit("reach it and the duel opens", 38, 600), Lino.INK, 0)
	elif best_t > 0.0:
		Lino.cap(n, "your best", Vector2(x + 632, y + 158), 30, Lino.PALE, 1)
		Lino.text(n, _val(best_t), Vector2(x + 632, y + 212), Lino.fit(_val(best_t), 60, 200), Lino.PAPER, 1)
	_start_btn(n)


## Off the road: the sign, its arrow turning to the nearest road.
func _warn_road(n: Node2D, a: float, road: Vector2) -> void:
	var w := Lino.width("back to the road", 58) + 168.0
	var r := Rect2(view.x * 0.5 - w * 0.5, _top() + 380.0, w, 112)
	Lino.block(n, r, Color(Lino.RED, a), 5)
	Lino.text(n, "back to the road", r.position + Vector2(30, 77), 58, Color(Lino.PAPER, a))
	var d := (road - pos).rotated(-cam_rot)
	if d.length() > 1.0:
		road_turn = lerp_angle(road_turn, d.angle() + PI * 0.5, 1.0 - exp(-get_process_delta_time() * 8.0))
	var p := PackedVector2Array()
	for q: Vector2 in [Vector2(0, -40), Vector2(34, 4), Vector2(14, 4), Vector2(14, 38), Vector2(-14, 38), Vector2(-14, 4), Vector2(-34, 4)]:
		p.append(Vector2(r.end.x - 68.0, r.position.y + 56.0) + q.rotated(road_turn))
	n.draw_colored_polygon(p, Color(Lino.PAPER, a))


var road_turn := 0.0


## A warning in red across the middle ("corner cut", "back to the road"), with a small line under it.
func _warn(n: Node2D, t: String, a: float, sub := "") -> void:
	var y := _top() + 356.0
	var w := Lino.width(t, 60) + 60
	Lino.block(n, Rect2(view.x / 2 - w / 2, y, w, 104), Color(Lino.RED, a), 5)
	Lino.text(n, t, Vector2(view.x / 2, y + 73), 60, Color(Lino.PAPER, a), 0)
	if sub != "":
		var sw := maxf(160.0, Lino.width(sub, 46) + 40.0)  # (points are wider than "+2 s")
		Lino.block(n, Rect2(view.x / 2 - sw / 2, y + 112, sw, 66), Color(Lino.INK, a), 4, {"n": 2})
		Lino.text(n, sub, Vector2(view.x / 2, y + 160), 46, Color(Lino.PAPER, a), 0)


# ---------------------------------------------------------------- a new best: party poppers

const PARTY := [Color(0.86, 0.24, 0.22), Color(0.96, 0.72, 0.2), Color(0.22, 0.52, 0.86), Color(0.3, 0.64, 0.36), Color(0.6, 0.38, 0.78), Color(0.95, 0.5, 0.66), Color(0.98, 0.98, 0.96)]
const FALL_UP := 600.0  # px/s/s, the paper's pull down while it flies
var party_paper: Array = []  # on the screen: [at, way, turn, spin, colour, streamer, size, odd, age]
var patch_tex: GradientTexture2D = null


## Two poppers go off from the foot of the screen: paper and streamers fly up it, then drift down as the run goes on.
func _celebrate() -> void:
	party_paper.clear()
	for side in 2:
		var from := Vector2(view.x * (0.06 if side == 0 else 0.94), view.y * 0.9)
		for k in 60:
			var ang := deg_to_rad(-72.0 if side == 0 else -108.0) + rng.randf_range(-0.38, 0.38)
			var go := Vector2.from_angle(ang) * rng.randf_range(1100.0, 2100.0)
			party_paper.append([from + Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-12.0, 12.0)), go, rng.randf() * TAU, rng.randf_range(-9.0, 9.0),
				PARTY[rng.randi() % PARTY.size()], rng.randf() < 0.22, rng.randf_range(0.8, 1.3), rng.randf() * TAU, -0.12 * side])
	_play("pop", -4.0, 1.0)
	get_tree().create_timer(0.12).timeout.connect(func() -> void: if is_inside_tree(): _play("pop", -5.0, 0.95))
	get_tree().create_timer(1.6).timeout.connect(func() -> void: if is_inside_tree(): _play("rustle", -12.0, 1.0, false))


func _party_step(delta: float) -> void:
	if party_paper.is_empty():
		return
	for k in range(party_paper.size() - 1, -1, -1):
		var b: Array = party_paper[k]
		b[8] += delta
		if b[8] < 0.0:
			continue  # (the second popper, a moment after the first)
		var v: Vector2 = b[1]
		v *= exp(-delta * 1.8)  # (paper is stopped by the air quickly)
		v.y += FALL_UP * delta
		v.y = minf(v.y, 95.0 + 40.0 * sin(float(b[7]) * 3.0))  # (it falls no faster than paper flutters down)
		b[1] = v
		b[0] += (v + Vector2(sin(b[8] * 2.6 + float(b[7])) * 46.0, 0.0)) * delta
		b[2] += float(b[3]) * delta
		if b[8] > 6.0 or (b[0] as Vector2).y > view.y + 30.0:
			party_paper.remove_at(k)


func _draw_paper(n: Node2D) -> void:
	if not SCREEN_POPPERS:
		return
	for b: Array in party_paper:
		if b[8] < 0.0:
			continue
		var a := 1.0 - smoothstep(4.6, 6.0, float(b[8]))
		var col: Color = b[4]
		col.a = a
		var s: float = b[6]
		var turn := float(b[2])
		if b[5]:  # a curly streamer
			n.draw_set_transform(b[0], turn, Vector2.ONE * s)
			var pts := PackedVector2Array()
			for i in 7:
				pts.append(Vector2(i * 3.6 - 11.0, sin(i * 1.3 + float(b[7])) * 3.2))
			n.draw_polyline(pts, col, 2.2)
		else:  # a bit of paper, turning over as it flutters (narrow when edge on)
			n.draw_set_transform(b[0], turn, Vector2(maxf(0.15, absf(cos(b[8] * 5.0 + float(b[7])))), 1.0) * s)
			n.draw_rect(Rect2(-5.0, -3.0, 10.0, 6.0), col)
	n.draw_set_transform(Vector2.ZERO)


## A soft patch of paper behind the words, so that they read over the map.
func _patch(n: Node2D, mid: Vector2, half: Vector2, a: float) -> void:
	if patch_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(0.98, 0.975, 0.96, 0.9))
		gr.set_color(1, Color(0.98, 0.975, 0.96, 0.0))
		gr.add_point(0.6, Color(0.98, 0.975, 0.96, 0.78))
		patch_tex = GradientTexture2D.new()
		patch_tex.gradient = gr
		patch_tex.fill = GradientTexture2D.FILL_RADIAL
		patch_tex.fill_from = Vector2(0.5, 0.5)
		patch_tex.fill_to = Vector2(1.0, 0.5)
		patch_tex.width = 128
		patch_tex.height = 128
	n.draw_texture_rect(patch_tex, Rect2(mid - half * 1.5, half * 3.0), false, Color(1, 1, 1, a))


## The red pen going round the time (`done` how far round it has got), a little over where it started, as a hand draws it.
func _ring(n: Node2D, mid: Vector2, half: Vector2, done: float, a: float) -> void:
	var pts := PackedVector2Array()
	var steps := int(48 * done)
	for i in steps + 1:
		var t := -1.9 + (TAU + 0.35) * i / 48.0
		var wob := 1.0 + 0.035 * sin(t * 3.0 + 0.7) + 0.02 * t
		pts.append(mid + Vector2(cos(t) * half.x, sin(t) * half.y) * wob)
	if pts.size() >= 2:
		n.draw_polyline(pts, Color(RED_INK, 0.85 * a), 4.0, true)
