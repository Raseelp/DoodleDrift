extends "res://scripts/rush.gd"
## The police chase (docs/phase-5-plan.md): the checkpoint rush's road without its petrol and its stations, and the police behind
## you (police.gd) until they have you or a red line ends it. What counts is drifting: the points are the score, and a drift with
## the police right behind you is worth more.

const Police = preload("res://scripts/police.gd")
const ChaseGauge = preload("res://scripts/chase_gauge.gd")
const ChaseNote = preload("res://scripts/chase_note.gd")
const Escape = preload("res://scripts/escape.gd")
const ESCAPE := true  # the burst earned by drifting (escape.gd)
const OFF := ["stations", "fuel", "stop", "notes", "signs", "mileage", "cans", "rival", "police", "rails", "continue"]
const BOLD := 1.0  # how much more a drift right in front of the police is worth (1: twice as much)
const FREE_FOR := 120.0  # s to stay free,
const FREE_PAYS := 3000  # and what that is worth, once a run (as much as winning a duel)

var police: Police
var free_t := -9.0  # when that came
var free_pays := true  # (not in a getaway: getaway.gd)
var plain_worth := 1.0
var bounds: Array = []  # where the road's next places begin


func _init() -> void:
	uses = [0.96, 1.0, 1.04] + USES.slice(3)  # (only the rush starts easier: here it is how soon the places change and the road gets harder)
	event = "chase"
	first_straight = Police.START + 140.0
	for k: String in OFF:
		WITH[k] = false


func _build(paper_tex: Texture2D) -> void:
	super._build(paper_tex)
	police = Police.new()
	police.setup(self)
	police.has_you = func() -> void: _over("caught", false)
	rival = police
	gauge = ChaseGauge.new()
	gauge.setup(self)
	hud_foot = ChaseGauge.FOOT
	if ESCAPE:
		escape = Escape.new(self)


func _ready() -> void:
	super._ready()
	var cfg := _load()
	had = int(cfg.get_value("chase", "points_" + car_id, 0))
	had_m = int(cfg.get_value("chase", "metres_" + car_id, 0))
	plain_worth = worth
	hud_foot = ChaseGauge.FOOT
	# (you stand a little way up the road, and the police behind you on it)
	progress_i = int(Police.START / STEP) + 3
	pos = road[progress_i]
	prev_y = pos.y
	from_len = lens[progress_i]
	since_len = from_len
	_aim(pos, _drive_zoom(), 1.0)
	police.begin()


func _new_place() -> void:
	super._new_place()
	bounds.append(lens[lens.size() - 1])


func _drive(delta: float) -> void:
	worth = plain_worth * (1.0 + BOLD * police.bold())
	super._drive(delta)
	if state != "play":
		return
	if escape != null:
		escape.step(delta)
	if not bounds.is_empty() and _progress_len() > float(bounds[0]):  # (the day goes by with the places: rush.gd _sky)
		bounds.pop_front()
		passed += 1
		since = 0.0
	if free_pays and free_t < 0.0 and police.ran_t >= FREE_FOR:
		free_t = clock
		score += FREE_PAYS
		if escape != null:
			escape.not_these(FREE_PAYS)


func _process(delta: float) -> void:
	super._process(delta)
	if police != null and police.paint != null:
		police.light(delta)
	if escape != null:
		escape.show(delta)


## A tap on the ring while its rim is full is the escape; any other finger steers.
func _unhandled_input(event: InputEvent) -> void:
	if escape != null and state == "play" and (overlay == null or overlay.get("phase") == "resuming") and event is InputEventScreenTouch and event.pressed and escape.tap(event.position, (gauge as ChaseGauge).ring_at()):
		return
	super._unhandled_input(event)


var lift := Vector2.ZERO  # px the picture is moved by, so that both cars stand in the page's frame when you are caught
var lift_u := 0.0


## On a short screen the ring stands higher, for its pointer: the picture goes up by as much, k of the way, so that the police close behind
## you are no more under it than on a taller one.
func _make_room(k: float) -> void:
	var up := remap(clampf(view.y, 1280.0, 1600.0), 1280.0, 1600.0, 14.0, 0.0) * k
	cam.offset += (Vector2(0.0, up) / (cam.zoom * depth.spread * Vector2(1.0, depth.pitch.y))).rotated(cam_rot)


func _follow(delta: float) -> void:
	super._follow(delta)
	if wreck == null or not wreck.on:  # (that one starts from where the view is: crash_view.gd)
		_make_room(1.0)
	if state != "crashed" or why_over != "caught":
		return
	if lift_u == 0.0:
		var both := (_on_screen(pos) + _on_screen(police.at())) * 0.5
		lift = both - Vector2(view.x * 0.5, (view.y - 636.0) * 0.6)
	lift_u = minf(1.0, lift_u + delta / 0.5)  # (the time runs slower meanwhile)
	cam.offset += (lift * smoothstep(0.0, 1.0, lift_u) / (cam.zoom * depth.spread * Vector2(1.0, depth.pitch.y))).rotated(cam_rot)


func points() -> int:
	return int(_run_points())


func pause_stats() -> Array:
	return [["points", Lino.thousands(points())], ["metres", Lino.thousands(metres())], ["police", "%s m behind" % Lino.thousands(maxi(0, roundi(police.gap / 17.0)))]]


func _better() -> bool:
	return not helped and points() > had


func _write_best(cfg: ConfigFile) -> void:
	cfg.set_value("chase", "points_" + car_id, points())
	cfg.set_value("chase", "metres_" + car_id, metres())


func _over(why: String, hard: bool) -> void:
	if state == "play":
		_bank_chain()  # (the drift it ended in counts too)
	super._over(why, hard)


func _end_page(why: String, better: bool) -> void:
	var note := ChaseNote.new()
	overlay = note
	ui.add_child(note)
	note.setup(self, false, "crash", {"why": why, "stations": 0, "points": points(), "m": metres(), "t": run_t, "new_best": better and had > 0, "best": had, "best_m": had_m})


func carry_on() -> void:
	super.carry_on()
	police.caught = 0.0
