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
		elif fanfare == "best":
			_play("cheer_small", -9.0, 1.0)  # (a short cheer from the crowd as the paper flies)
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
	_party_step(delta)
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
	if over_t >= 0.0:
		over_t += delta
		speed = minf(speed, roll_from * (1.0 - smoothstep(0.0, ROLL, over_t)))
		if over_t > 2.6 and overlay == null:
			_write_up()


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
	var before := Ladder.opened(cfg)
	var mine := "medal_%s_%s" % [kind, car_id]
	if medal > int(cfg.get_value("map_" + save_as, mine, 0)):
		cfg.set_value("map_" + save_as, mine, medal)
	if medal > had:
		cfg.set_value("map_" + save_as, "medal_" + kind, medal)
	var news := Ladder.news(cfg, before)
	cfg.save(SAVE)
	var next := "" if medal == 3 else "%.2f s from %s" % [final_t - float(tg[2 - medal]), MEDAL_NAMES[medal + 1]]
	res = {"t": final_t, "last": last_best, "medal": medal, "from": next, "news": news}
	lap_done = clock
	if last_best > 0.0 and final_t < last_best or res["news"] != "":
		_celebrate()
	if res["news"] != "":  # (no next lap: there is something to see)
		over_t = 0.0
		roll_from = speed
		lap_on = false
	_play("finish", -4.0, 1.0, false)
	_play("stamp", -2.0, 0.9)
	Game.vibrate(25)


## The lap that opened the duel, on the page a race ends with.
func _write_up() -> void:
	var cfg := _load()
	var note := PauseNote.new()
	overlay = note
	ui.add_child(note)
	note.setup(self, false, "race", {"won": true, "title": MEDAL_NAMES[res["medal"]] + " medal", "by": "%d of %d medals" % [Ladder.MEDALS, Ladder.MEDALS],
		"time": clock_text(res["t"]), "lap": clock_text(best_t), "opens": res["news"], "go": true})
	pause_btn.visible = false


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
	super._draw_hud(n)  # the points, the combo and the stamps, as in the endless run
	_own_hud(n)
	_draw_result(n, view.y * 0.24)


## The last run's time, its medal, and how it compares. A new best: circled in red pen, on a patch of paper, and the paper
## from the poppers over it all (_celebrate).
func _draw_result(n: Node2D, h: float) -> void:
	var stay := 6.0 if res.get("news", "") != "" else 4.0
	if clock - lap_done < stay and not (over_t >= 0.0 and overlay != null):
		var a := 1.0 - smoothstep(stay - 0.5, stay, clock - lap_done)
		var lb_: float = res["last"]
		var best_ := lb_ > 0.0 and float(res["t"]) < lb_
		if res["news"] != "":
			_patch(n, Vector2(view.x * 0.5, h + 70.0), Vector2(290.0, 190.0), a)
		elif best_:
			_patch(n, Vector2(view.x * 0.5, h + 40.0), Vector2(250.0, 150.0), a)
		if best_:
			_ring(n, Vector2(view.x * 0.5, h - 30.0), Vector2(170.0, 62.0), clampf((clock - lap_done) / 0.4, 0.0, 1.0), a)
		_mid(n, clock_text(res["t"]), h, 84, Color(PEN, a))
		var yy := h + 50.0
		if int(res["medal"]) > 0:
			_mid(n, MEDAL_NAMES[res["medal"]] + " medal", yy, 46, Color(RED_INK, a))
			yy += 44.0
		if res["from"] != "":
			_mid(n, res["from"], yy, 34, Color(PEN, a))
			yy += 38.0
		var lb: float = res["last"]
		if best_:
			_mid(n, "new best!", yy + 4.0, 44, Color(RED_INK, a))
			_mid(n, "%.2f s quicker" % (lb - float(res["t"])), yy + 48.0, 32, Color(PEN, a))
			yy += 48.0
		elif lb > 0.0:
			_mid(n, "%.2f s from your best" % absf(float(res["t"]) - lb), yy, 28, Color(PEN, 0.75 * a))
		if res["news"] != "":
			_mid(n, res["news"], yy + 50.0, 40, Color(RED_INK, a))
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
