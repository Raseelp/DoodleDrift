extends "res://scripts/drift.gd"
## What every map driven against the clock has (city_map.gd, and by it mall_map.gd): the same car, marks, smoke and sound as the
## endless run (drift.gd), but no road is made as it goes; a line, a clock, the best time, its medals and its ghost. The map
## itself says where it is (_laying), what a lap is (_gates) and what stops the car (_hits).

const Brush = preload("res://scripts/brush.gd")
const Ink = preload("res://scripts/ink.gd")
const Kit = preload("res://scripts/street_kit.gd")
const CONE_SECS := 1.0  # (a second of penalty is a second)
## Time attack scores drift points, not time (Raseel, 2026-12-21): the lap's points are the drifts banked in it; more is
## better. Medals, your best, the ghost's gap and every page show points. The switch: drift_points.gd ON.
const DriftPoints = preload("res://scripts/drift_points.gd")
const POINTS := DriftPoints.ON
const CUT_PTS := 300.0  # points off for each second a corner cut would have saved (city_map.gd _cut)
const STILL_S := 2.0  # drifting this long without getting further round the lap pays nothing (no circling in one place)
var pts_from := 0  # the score when this lap began
var rec_pts := PackedFloat32Array()  # the lap's points at each rec
var ghost_pts := PackedFloat32Array()  # and the best lap's
var far_frac := 0.0  # how far round the lap the car has got
var far_t := 0.0  # when it last got further
var card_cfg: ConfigFile  # the save, read once for the start card
var peeked := false  # your best and medal here have been read for the start card
var lap_limit := 0.0  # s the lap must be done in (drift_points.gd LIMIT); 0: none
var late_at := -9.0  # when the time ran out (the lap starts again a moment later)
const RED_INK := Color(0.75, 0.16, 0.15, 0.9)
const PEN := Color(0.15, 0.15, 0.19, 0.92)
const MARKS_FADE := 0.6  # tyre marks and rips start to fade this many laps after they were made
const MARKS_GONE := 1.0  # and are gone by this many
## Gold (s) on the first timed map, for each car: how the cars compare. Every map scales its own gold by it (city_map.gd _targets).
const MEDALS := {
	"run": {"datsun": 98.5, "pickup": 95.0, "evo": 84.2, "s14": 75.3, "r34": 73.0, "mustang": 69.4, "buggy": 70.5, "polestar": 73.6, "shelby": 62.3},
}
const MEDAL_NAMES := ["", "bronze", "silver", "gold"]
const Ladder = preload("res://scripts/ladder.gd")
const ROLL := 3.0  # s the car rolls to a stop after the lap that opened the duel
const READY := 0.6  # a retry pulls away by itself after this long
const FADE := 0.22
const REC := 0.1

var load_line: Node2D  # on the cover: a pencil line filling while the land is drawn
var fade_rect: ColorRect
var event := ""  # what was chosen on the way here
var gone := 0.0  # how far the car has driven since the map was opened
var lap_long := 1.0  # once round the lap
var first := true  # the first go waits for a hold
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
var fanfare := ""  # "medal" or "best", played a moment after the finish (_process)
var fanfare_t := 0.0
var fanfare_gold := false
var my_medal := 0  # the best medal this car has here (redesign: the clock block aims at the next one)
var gap_on := false  # a lap to compare with (the ghost of your best)
var gap_shown := 0.0  # seconds behind (+) or ahead (-) of it, where you are now
var gap_t := 0.0
## Redesign: the screen poppers made way for the paper chips round the time (the confetti machines at the line stay).
const SCREEN_POPPERS := false
var res := {}  # the last event's result, shown for a while: {t, last, medal, from}
var rec := PackedVector3Array()  # this run so far, every REC s: (x, y, heading)
var ghost := PackedVector3Array()  # the best run like it, driven beside you
var ghost_layer: Node2D
var over_t := -1.0  # s since the lap that opened the duel (-1: it hasn't): the car rolls to a stop, and it is written up
var roll_from := 0.0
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
	card_cfg = null  # (read again the next time a card shows)
	state = "play"
	_play("start", -6.0, 1.0, false)
	pause_btn.visible = true


func _process(delta: float) -> void:
	if fanfare != "" and clock >= fanfare_t:
		_play(fanfare, -4.0, 1.0, false)
		if fanfare == "medal":
			_play("cheer_big" if fanfare_gold else "cheer_small", -8.0, 1.0)
		elif fanfare == "best":
			_play("cheer_small", -9.0, 1.0)  # (a short cheer from the crowd as the paper flies)
		fanfare = ""
	match state:
		"ready":
			if not peeked:  # (the start card shows your best and your medal before the first lap has begun: _begin reads them then)
				peeked = true
				var cf0 := _load()
				best_t = float(cf0.get_value("map_" + save_as, _best_key("run"), 0.0))
				my_medal = int(cf0.get_value("map_" + save_as, "medal_run_" + car_id, 0))
				lap_limit = DriftPoints.limit(float(_targets("run")[0]), _map_key()) if POINTS and get("race") == null else 0.0
			if _laying_now():  # (still drawing it, under the cover)
				load_line.queue_redraw()
			else:
				ready_t += delta
			if not first and ready_t >= READY:
				_go()
			elif first and ready_t > 0.3 and _input_side() != 0:
				_go()
				hold_lock = true  # (the hold that starts it doesn't steer)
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
	if lap_on and lap_limit > 0.0 and run_t >= lap_limit and over_t < 0.0:  # (out of time, after the line so a lap ending this frame still counts: the lap counts for nothing, and starts again)
		lap_on = false
		late_at = clock
		gap_on = false
		_play("penalty", -4.0, 0.8)
		Game.vibrate(30)
	if late_at > 0.0 and clock - late_at > 1.6 and state == "play":
		late_at = -9.0
		_reset()
	if lap_on:
		while rec.size() * REC <= run_t:
			rec.append(Vector3(pos.x, pos.y, heading))
			if POINTS:
				rec_pts.append(_live())
	_hits(was)
	if over_t >= 0.0:
		over_t += delta
		speed = minf(speed, roll_from * (1.0 - smoothstep(0.0, ROLL, over_t)))
		if over_t > 2.6 and overlay == null:
			_write_up()


# ---------------------------------------------------------------- times, medals and the ghost

func _ghost_file(kind: String) -> String:
	return "user://ghost_%s_%s%s_%s.dat" % [save_as, "pts_" if POINTS else "", kind, car_id]


func _best_key(kind: String) -> String:
	return ("pts_%s_%s" if POINTS else "%s_%s") % [kind, car_id]


## The medal targets: times, or with POINTS the points (gold, silver, bronze).
func _goals() -> Array:
	var tg := _targets("run")
	if not POINTS:
		return tg
	var gold := DriftPoints.gold(float(tg[0]), _map_key())
	return [gold, snappedf(gold * DriftPoints.MEDALS[1], 100.0), snappedf(gold * DriftPoints.MEDALS[2], 100.0)]


## The lap so far: its time, or its points (the chain still going counts, at its combo).
func _live() -> float:
	if not POINTS:
		return run_t + cones_hit * CONE_SECS
	return maxf(0.0, score - pts_from + (chain_pts * mult if chain_on else 0.0) - cones_hit * CUT_PTS)


## A lap's time or points as shown; short: a medal's, to a tenth.
func _val(v: float, short := false) -> String:
	if POINTS:
		return Lino.thousands(roundi(v))
	return Lino.clock(v, 1) if short else Lino.clock(v)


## Whether `a` beats `b` (b 0: there is none yet).
func _beats(a: float, b: float) -> bool:
	if b <= 0.0:
		return true
	return a > b if POINTS else a < b


## How much `a` beats `b` by, in words ("0.42 s faster", "1,200 more").
func _by(a: float, b: float, d := 2) -> String:
	if POINTS:
		return "%s %s" % [Lino.thousands(roundi(absf(a - b))), "more" if a > b else "less"]
	return ("%." + str(d) + "f s %s") % [absf(a - b), "faster" if a < b else "slower"]


## How far a lap is from a medal's target, with its unit ("0.4 s", "800 points").
func _short_of(v: float, goal: float, d := 2) -> String:
	if POINTS:
		return "%s points" % Lino.thousands(roundi(absf(goal - v)))
	return ("%." + str(d) + "f s") % absf(v - goal)


func _medal_of(v: float, tg: Array) -> int:
	for k in 3:
		if (v >= float(tg[k]) if POINTS else v <= float(tg[k])):
			return 3 - k
	return 0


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
	pts_from = score
	lap_limit = DriftPoints.limit(float(_targets("run")[0]), _map_key()) if POINTS and get("race") == null else 0.0
	far_frac = 0.0
	far_t = clock
	var cf := _load()
	best_t = float(cf.get_value("map_" + save_as, _best_key(kind), 0.0))
	my_medal = int(cf.get_value("map_" + save_as, "medal_%s_%s" % [kind, car_id], 0))
	gap_on = false
	if best_t > 0.0 and FileAccess.file_exists(_ghost_file(kind)):
		var f := FileAccess.open(_ghost_file(kind), FileAccess.READ)
		var got = f.get_var() if f != null else null
		if got is PackedVector3Array:
			ghost = got
		var pts = f.get_var() if POINTS and f != null and f.get_position() < f.get_length() else null
		if pts is PackedFloat32Array:
			ghost_pts = pts


## Gold, silver and bronze for this car.
func _targets(_kind: String) -> Array:
	return [0.0, 0.0, 0.0]


func _finish(kind: String) -> void:
	if POINTS:
		_bank_chain()  # (the drift over the line counts in this lap)
	final_t = _live()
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
	var tg := _goals()
	var medal := _medal_of(final_t, tg)
	var had := int(cfg.get_value("map_" + save_as, "medal_" + kind, 0))
	fanfare = "medal" if medal > had else ("best" if last_best > 0.0 and _beats(final_t, last_best) else "")
	fanfare_t = clock + 0.75  # (after the bell and the stamp)
	fanfare_gold = medal == 3
	medal_up = medal > had
	var before := Ladder.opened(cfg)
	var mine := "medal_%s_%s" % [kind, car_id]
	var up := medal > int(cfg.get_value("map_" + save_as, mine, 0))
	if up:
		my_medal = medal
		cfg.set_value("map_" + save_as, mine, medal)
	if medal > had:
		cfg.set_value("map_" + save_as, "medal_" + kind, medal)
	var news := Ladder.news(cfg, before)
	cfg.save(SAVE)
	var next := "" if medal == 3 else "%s from %s" % [_short_of(final_t, float(tg[2 - medal])), MEDAL_NAMES[medal + 1]]
	res = {"t": final_t, "last": last_best, "medal": medal, "from": next, "news": news, "up": up,
		"near": "" if medal == 3 else "%s to %s" % [_short_of(final_t, float(tg[2 - medal]), 1), MEDAL_NAMES[medal + 1]]}
	gap_on = false
	lap_done = clock
	if last_best > 0.0 and _beats(final_t, last_best) and final_t != last_best or res["news"] != "":
		_celebrate()
	if res["news"] != "":  # (no next lap: there is something to see)
		over_t = 0.0
		roll_from = speed
		lap_on = false
	_play("finish", -4.0, 1.0, false)
	_play("stamp", -2.0, 0.9)
	Game.vibrate(25)


var medal_up := false  # the last lap won a better medal on this map than it had


## The lap that opened the duel, on the page a race ends with (end_page.gd).
func _write_up() -> void:
	var cfg := _load()
	var map := _map_key()
	var where: String = {"city": "The city", "airport": "The airport", "mall": "The parking lot", "winter": "The winter village"}.get(map, "")
	var tg := _goals()
	var d := {"tag": where, "title": _val(res["t"]), "medal": int(res["medal"]), "next": "duel"}
	var last: float = res["last"]
	var won_best := last > 0.0 and _beats(float(res["t"]), last) and float(res["t"]) != last
	if won_best:
		d["strip"] = ["new best", _by(float(res["t"]), last), Lino.GOLD]
	else:
		d["strip"] = [MEDAL_NAMES[res["medal"]] + " medal", "", Lino.GOLD]
	d["stats"] = [["before", _val(last) if last > 0.0 else "—"], ["gold", _val(float(tg[0]), true)], ["best lap", _val(best_t) if best_t > 0.0 else "—"]]
	var got := mini(Ladder.medals(cfg, map), Ladder.MEDALS)
	d["row"] = {"n": Ladder.MEDALS, "u": float(got), "col": Lino.GOLD, "cap": "%d of %d medals" % [got, Ladder.MEDALS]}
	var note := PauseNote.new()
	overlay = note
	ui.add_child(note)
	var mo: Array = []
	if medal_up and int(res["medal"]) > 0:  # (the medal first, as its own moment: moments.gd)
		mo.append({"kind": "medal", "medal": int(res["medal"]), "time": _val(res["t"]), "count": got,
			"gap": _by(float(res["t"]), last) if won_best else "", "tag": ("drift trial, " if POINTS else "time attack, ") + where.to_lower()})
	note.setup(self, false, "race", {"page": d, "go": true, "moments": mo})
	pause_btn.visible = false


## The pause's three numbers: the lap's clock, how much of it is done, and the next medal's time.
func pause_stats() -> Array:
	var tg := _goals()
	var nxt := mini(my_medal + 1, 3)
	if not lap_on:  # (before the line, or a lap given up: this lap's numbers at nothing, not the free run's)
		if get("race") != null:
			return []
		return [["points" if POINTS else "lap", _val(0.0)], ["done", "0%"], [MEDAL_NAMES[nxt], _val(float(tg[3 - nxt]), true)]]
	return [["points" if POINTS else "lap", _val(_live())], ["done", "%d%%" % roundi(_lap_frac() * 100.0)], [MEDAL_NAMES[nxt], _val(float(tg[3 - nxt]), true)]]


func _draw_ghost(n: Node2D) -> void:
	if ghost.size() < 2 or not lap_on:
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
	var stay := 6.0 if res.get("news", "") != "" else 4.0
	var showing: bool = not res.is_empty() and clock - lap_done < stay - 0.4 and get("race") == null and not get("watching")
	if not showing:  # (the result on the road stands alone, as drawn; the lap's numbers come back after it)
		_own_hud(n)
	_draw_result(n, _top() + 306.0)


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
	if not lap_on or state != "play" or ghost.size() < 3 or run_t < 2.0:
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


## The clock block at the top left: the time, your best, the medal you are after and its time, the lap's row of cuts;
## below it the gap to your best lap and the drift being driven.
const GOLD_ONLY := true  # the lap's top block shows the gold time only, not the next medal with its disc
func _lap_hud(n: Node2D) -> void:
	var t0 := _top()
	var tg := _goals()
	var nxt := mini(my_medal + 1, 3)
	var goal := float(tg[3 - nxt])
	var lim := lap_limit > 0.0
	Lino.block(n, Rect2(24, t0 + 24, 504, 190 if lim else 148), Lino.INK, 2)
	var ct := _val(_live() if lap_on else 0.0)
	var room := 340.0
	if GOLD_ONLY:  # (the time stops short of the gold medal: the word "gold" there was over its last figures)
		room = minf(room, 508.0 - Lino.width(_val(float(tg[0]), true), 34) - 26.0 - 15.0 - 16.0 - 42.0)
	Lino.text(n, ct, Vector2(42, t0 + 121), Lino.fit(ct, 104, room))
	if best_t > 0.0:
		Lino.cap(n, "best", Vector2(508, t0 + 54), 22, Lino.PALE, 1)
		Lino.text(n, _val(best_t), Vector2(508, t0 + 86), 30, Lino.PAPER, 1)
	if GOLD_ONLY:  # (only the gold time, no medal: Raseel, round 2)
		goal = float(tg[0])
		var mc := Vector2(508 - Lino.width(_val(goal, true), 34) - 26, t0 + 106)
		for sd in [-1.0, 1.0]:  # (a gold medal on its red ribbon, as on the start card, instead of the word)
			n.draw_colored_polygon(PackedVector2Array([mc + Vector2(sd * 3.0, -8.0), mc + Vector2(sd * 13.0, -30.0), mc + Vector2(sd * 4.0, -30.0), mc + Vector2(sd * -5.0, -8.0)]), Lino.RED)
		Lino.medal(n, 3, mc, 15, Lino.INK)
	elif best_t > 0.0:
		Lino.medal(n, nxt, Vector2(508 - Lino.width(_val(goal, true), 34) - 24, t0 + 109), 15, Lino.INK)
	else:
		Lino.medal(n, nxt, Vector2(486, t0 + 62), 21, Lino.INK)
	Lino.text(n, _val(goal, true), Vector2(508, t0 + 121), 34, Lino.GOLD, 1)
	Lino.cuts(n, 42, t0 + 138, 468, 18, 16, _lap_frac() * 16.0)
	var row := t0 + 184.0
	if lim:  # the time left for the lap, red in its last 15 s
		var left := maxf(0.0, lap_limit - run_t) if lap_on else (0.0 if late_at > 0.0 else lap_limit)
		var hot := left < 15.0
		Lino.cap(n, "time left", Vector2(42, t0 + 198), 24, Lino.SOFT_RED if hot else Lino.PALE)
		Lino.text(n, Lino.clock(left, 1), Vector2(508, t0 + 200), 34, Lino.SOFT_RED if hot else Lino.PAPER, 1)
		row += 42.0
	if clock - late_at < 1.6:
		_warn(n, "out of time", smoothstep(0.0, 0.15, clock - late_at) * (1.0 - smoothstep(1.3, 1.6, clock - late_at)))
	var x := 24.0
	if gap_on and lap_on:
		var gs := ("%s points" % Lino.thousands(roundi(absf(gap_shown)))) if POINTS else "%.2f s" % absf(gap_shown)  # (the size of the gap; the word over it says which side)
		var ahead := gap_shown < 0.0
		var word := "ahead of your best" if ahead else "behind your best"
		var w := maxf(Lino.width(gs, 46), Lino.width(word, 27, true)) + 40
		Lino.block(n, Rect2(x, row, w, 104), Lino.PAPER if ahead else Lino.RED, 3, {"line": Lino.INK, "n": 2} if ahead else {"n": 2})
		Lino.cap(n, word, Vector2(x + 20, row + 36), 27, Lino.INK if ahead else Lino.PAPER)
		Lino.text(n, gs, Vector2(x + 20, row + 88), 46, Lino.INK if ahead else Lino.PAPER)
		x += w + 12
	if chain_on and chain_pts >= 1.0 and lap_on:
		var pt := "+" + Lino.thousands(int(chain_pts))
		var w2 := Lino.width(pt, 50) + 102
		Lino.block(n, Rect2(x, row, w2, 68), Lino.INK, 6, {"n": 3})
		Lino.text(n, pt, Vector2(x + 18, row + 51), 50)
		Lino.text(n, "×%d" % mult, Vector2(x + w2 - 16, row + 49), 36, Lino.PALE, 1)


## The card before the first lap: the three medal times for this car, the one you have, your best, and while the duel is
## still to open, the gold strip that says what gold opens and for which car. The hold-to-start button under it.
func _start_card(n: Node2D) -> void:
	var vb := view.y - Lino.safe_bottom(self)
	if card_cfg == null:  # (read once while the card is up: it was read from storage every frame)
		card_cfg = _load()
	var cfg := card_cfg
	var map := _map_key()
	var prize := String(Ladder.PRIZE.get(map, ""))
	var duel_shut := prize != "" and not Ladder.is_open(cfg, map + "_duel")
	var h := 374.0 if duel_shut else 300.0
	var y := vb - 336.0 - h
	var x0 := view.x / 2 - 328
	Lino.block(n, Rect2(x0, y, 656, h), Lino.INK, 7)
	var laps_s := "one lap" if _laps() == 1 else "%d laps" % _laps()
	var lim0 := DriftPoints.limit(float(_targets("run")[0]), _map_key()) if POINTS else 0.0
	Lino.cap(n, laps_s + ((" in %s, drift points" % Lino.clock(lim0, 0)) if lim0 > 0.0 else (", drift points" if POINTS else "")), Vector2(x0 + 24, y + 40), 24, Lino.PALE)
	if best_t > 0.0:
		Lino.text(n, _val(best_t), Vector2(x0 + 632, y + 44), 34, Lino.PAPER, 1)
		Lino.cap(n, "your best", Vector2(x0 + 620 - Lino.width(_val(best_t), 34), y + 40), 24, Lino.PALE, 1)
	var tg := _goals()
	var xs := [x0 + 76, x0 + 214, x0 + 360]
	if not duel_shut:  # (no duel box on the right: the three medals across the whole card)
		xs = [x0 + 150, x0 + 328, x0 + 506]
	for k in 3:
		var m := k + 1  # bronze, silver, gold
		var r := 40.0 if m == 3 else 30.0
		var c := Vector2(xs[k], y + 152)
		Lino.ribbon(n, c, r)
		Lino.medal(n, m, c, r, Lino.INK)
		var t := _val(float(tg[3 - m]), true)
		Lino.text(n, t, Vector2(c.x, y + 238), 48.0 if m == 3 else 34.0, Lino.GOLD if m == 3 else Lino.PAPER, 0)
		if my_medal == m:
			Lino.block(n, Rect2(c.x - 40, y + 252, 80, 32), Lino.GOLD, 11, {"n": 0})
			Lino.text(n, "yours", Vector2(c.x, y + 277), 24, Lino.INK, 0)
		else:
			Lino.cap(n, Lino.MEDAL_NAME[m], Vector2(c.x, y + 276), 22, Lino.PALE, 0)
	if duel_shut:
		var bx := Rect2(x0 + 488, y + 76, 140, 210)
		for i in 4:  # the dashed arrow to the duel
			n.draw_line(Vector2(x0 + 418 + i * 16, y + 152), Vector2(x0 + 428 + i * 16, y + 152), Lino.GOLD, 5.0)
		n.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 482, y + 152), Vector2(x0 + 468, y + 142), Vector2(x0 + 468, y + 162)]), Lino.GOLD)
		Lino.block(n, bx, Lino.GOLD, 12, {"n": 0})
		var pic := Lino.car_pic(prize, "ink")
		if pic != null:
			n.draw_texture_rect(pic, Rect2(bx.position + Vector2(4, 34), Vector2(132, 132 * 400.0 / 650.0)), false)
		Lino.icon(n, "lock", bx.position + Vector2(70, 124), 1.1, Lino.INK)
		Lino.text(n, "duel", Vector2(bx.position.x + 70, bx.end.y - 18), 40, Lino.INK, 0)
		var st := "gold opens the duel for the " + Lino.car_name(prize)
		Lino.block(n, Rect2(x0 + 14, y + h - 60, 628, 46), Lino.GOLD, 13, {"n": 0})
		Lino.text(n, st, Vector2(view.x / 2, y + h - 26), Lino.fit(st, 30, 600), Lino.INK, 0)
	Lino.button(n, Rect2(view.x / 2 - 264, vb - 310, 528, 150), "hold to start", {"c": Lino.RED, "hold": true})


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


## The last run's time, its medal, and how it compares. A new best: circled in red pen, on a patch of paper, and the paper
## from the poppers over it all (_celebrate).
func _draw_result(n: Node2D, h: float) -> void:
	var stay := 6.0 if res.get("news", "") != "" else 4.0
	var age := clock - lap_done
	if age < stay and not (over_t >= 0.0 and overlay != null) and not res.is_empty():
		var a := 1.0 - smoothstep(stay - 0.5, stay, age)
		var lb: float = res["last"]
		var t: float = res["t"]
		var m := int(res["medal"])
		var best_ := lb > 0.0 and _beats(t, lb) and t != lb
		var gold := best_ or (m > 0 and bool(res.get("up", false)))
		if gold or m == 3:
			Lino.chips(n, int(t * 7.0) + m, Vector2(view.x / 2, h + 110), 380, 250, 34, Lino.out3(age / 0.5) * 1.05, a)
		var k := Lino.pop(age, 0.18, 0.25)
		n.draw_set_transform(Vector2(view.x / 2, h + 103) * (1.0 - k), 0.0, Vector2(k, k))
		var x0 := view.x / 2 - 308
		Lino.block(n, Rect2(x0, h, 616, 206), Color(Lino.GOLD if gold else Lino.INK, a), 5)
		var ts := _val(t)
		if m > 0:
			Lino.text(n, ts, Vector2(x0 + 30, h + 152), 134, Color(Lino.INK if gold else Lino.PAPER, a))
			n.draw_set_transform(Vector2(view.x / 2, h + 103) * (1.0 - k) + Vector2(x0 + 560, h - 8) * k, 0.0, Vector2(k, k) * Lino.pop(age - 0.25, 0.2, 0.6))
			Lino.big_medal(n, m, Vector2.ZERO, 82)
		else:
			Lino.text(n, ts, Vector2(view.x / 2, h + 152), 160, Color(Lino.INK if gold else Lino.PAPER, a), 0)
		n.draw_set_transform(Vector2.ZERO)
		var bits: Array = []
		if best_:
			bits.append(["new best", Lino.GOLD])
		if lb > 0.0 and t != lb:  # (a tie says nothing rather than "0 less")
			bits.append([_by(t, lb), Lino.PAPER if _beats(t, lb) else Lino.INK])
		if String(res.get("near", "")) != "":
			bits.append([res["near"], Lino.INK])
		var x := x0
		var y := h + 222.0
		for b in bits:
			var w := Lino.width(b[0], 44) + 44
			if x > x0 and x + w > x0 + 616.0:  # (no room left on the card's width: on a row under it, not off the screen)
				x = x0
				y += 82.0
			var col: Color = b[1]
			Lino.block(n, Rect2(x, y, w, 70), Color(col, a), 3, {"n": 2, "line": Color(Lino.INK, a)} if col == Lino.PAPER else {"n": 2})
			Lino.text(n, b[0], Vector2(x + w / 2, y + 50), 44, Color(Lino.PAPER if col == Lino.INK else Lino.INK, a), 0)
			x += w + 12
	_draw_paper(n)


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
