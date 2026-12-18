extends "res://scripts/drift.gd"
## What every map driven against the clock has (city_map.gd, and by it mall_map.gd): the same car, marks, smoke and sound as the
## endless run (drift.gd), but no road is made as it goes; a line, a clock, the best time, its medals and its ghost. The map
## itself says where it is (_laying), what a lap is (_gates) and what stops the car (_hits).

const Brush = preload("res://scripts/brush.gd")
const Ink = preload("res://scripts/ink.gd")
const Kit = preload("res://scripts/street_kit.gd")
const CONE_SECS := 1.0  # (a second of penalty is a second)
const RED_INK := Color(0.75, 0.16, 0.15, 0.9)
const PEN := Color(0.15, 0.15, 0.19, 0.92)
const MARKS_FADE := 0.6  # tyre marks and rips start to fade this many laps after they were made
const MARKS_GONE := 1.0  # and are gone by this many
## Gold (s) on the first timed map, for each car: how the cars compare. Every map scales its own gold by it (city_map.gd _targets).
const MEDALS := {
	"run": {"datsun": 98.5, "pickup": 95.0, "evo": 84.2, "s14": 75.3, "r34": 73.0, "mustang": 69.4, "buggy": 70.5, "polestar": 73.6, "shelby": 62.3},
}
const MEDAL_NAMES := ["", "bronze", "silver", "gold"]
const MEDAL_PAY := [0, 50, 100, 200]  # confetti, the first time each is won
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
var res := {}  # the last event's result, shown for a while: {t, last, medal, from}
var rec := PackedVector3Array()  # this run so far, every REC s: (x, y, heading)
var ghost := PackedVector3Array()  # the best run like it, driven beside you
var ghost_layer: Node2D
var save_as := ""  # the name its times and ghosts are kept under


func _ready() -> void:
	super._ready()
	depth.strength = 0.0


## Draws a little more of the place; true while there is more to do. Never while driving.
func _laying() -> bool:
	return false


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
	state = "play"
	_play("start", -6.0, 1.0, false)
	pause_btn.visible = true


func _process(delta: float) -> void:
	if fanfare != "" and clock >= fanfare_t:
		_play(fanfare, -4.0, 1.0, false)
		if fanfare == "medal":
			_play("cheer_big" if fanfare_gold else "cheer_small", -8.0, 1.0)
		fanfare = ""
	match state:
		"ready":
			if _laying():  # (still drawing it, under the cover)
				load_line.queue_redraw()
			else:
				ready_t += delta
			if not first and ready_t >= READY:
				_go()
			elif first and ready_t > 0.3 and _input_side() != 0:
				_go()
				hold_lock = true  # (the hold that starts it doesn't steer)
	super._process(delta)
	var want := 0.0
	if state == "ready":
		want = 1.0 - smoothstep(0.0, FADE, ready_t)
	fade_rect.color.a = want
	load_line.modulate.a = want if first else 0.0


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
	_gates(was, delta)
	if lap_on:
		while rec.size() * REC <= run_t:
			rec.append(Vector3(pos.x, pos.y, heading))
	_hits(was)


# ---------------------------------------------------------------- times, medals and the ghost

func _ghost_file(kind: String) -> String:
	return "user://ghost_%s_%s_%s.dat" % [save_as, kind, car_id]


## An event starts: its best time and that run's ghost, in this car.
func _begin(kind: String) -> void:
	rec = PackedVector3Array()
	ghost = PackedVector3Array()
	best_t = float(_load().get_value("map_" + save_as, "%s_%s" % [kind, car_id], 0.0))
	if best_t > 0.0 and FileAccess.file_exists(_ghost_file(kind)):
		var f := FileAccess.open(_ghost_file(kind), FileAccess.READ)
		var got = f.get_var() if f != null else null
		if got is PackedVector3Array:
			ghost = got


## Gold, silver and bronze for this car.
func _targets(_kind: String) -> Array:
	return [0.0, 0.0, 0.0]


func _finish(kind: String) -> void:
	final_t = run_t + cones_hit * CONE_SECS
	last_best = best_t
	var cfg := _load()
	if best_t <= 0.0 or final_t < best_t:
		best_t = final_t
		cfg.set_value("map_" + save_as, "%s_%s" % [kind, car_id], best_t)
		var f := FileAccess.open(_ghost_file(kind), FileAccess.WRITE)
		if f != null:
			f.store_var(rec)
	var tg := _targets(kind)
	var medal := 3 if final_t <= tg[0] else (2 if final_t <= tg[1] else (1 if final_t <= tg[2] else 0))
	var had := int(cfg.get_value("map_" + save_as, "medal_" + kind, 0))
	fanfare = "medal" if medal > had else ("best" if last_best > 0.0 and final_t < last_best else "")
	fanfare_t = clock + 0.75  # (after the bell and the stamp)
	fanfare_gold = medal == 3
	if medal > had:
		cfg.set_value("map_" + save_as, "medal_" + kind, medal)
		var pay := 0
		for k in range(had + 1, medal + 1):
			pay += MEDAL_PAY[k]
		_pay(pay)
	cfg.save(SAVE)
	var next := "" if medal == 3 else "%.2f s from %s" % [final_t - float(tg[2 - medal]), MEDAL_NAMES[medal + 1]]
	res = {"t": final_t, "last": last_best, "medal": medal, "from": next}
	lap_done = clock
	_play("finish", -4.0, 1.0, false)
	_play("stamp", -2.0, 0.9)
	Game.vibrate(25)


func _pay(n: int) -> void:
	coins_got += n  # (banked with the rest, drift.gd _bank_coins)
	pop_t = clock
	_play("coin", -3.0, 1.1)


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
	_reset()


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
	super._draw_hud(n)  # the points, the combo and the stamps, as in the endless run
	_own_hud(n)
	_draw_result(n, view.y * 0.24)


## The last run's time, its medal, and how it compares.
func _draw_result(n: Node2D, h: float) -> void:
	if clock - lap_done < 4.0:
		var a := 1.0 - smoothstep(3.5, 4.0, clock - lap_done)
		_mid(n, clock_text(res["t"]), h, 84, Color(PEN, a))
		var yy := h + 50.0
		if int(res["medal"]) > 0:
			_mid(n, MEDAL_NAMES[res["medal"]] + " medal", yy, 46, Color(RED_INK, a))
			yy += 44.0
		if res["from"] != "":
			_mid(n, res["from"], yy, 34, Color(PEN, a))
			yy += 38.0
		var lb: float = res["last"]
		if lb > 0.0:
			_mid(n, ("new best, %.2f s quicker" if float(res["t"]) < lb else "%.2f s from your best") % absf(float(res["t"]) - lb), yy, 28, Color(PEN, 0.75 * a))
