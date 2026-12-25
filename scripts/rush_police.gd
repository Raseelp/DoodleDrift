extends "res://scripts/police.gd"
## The police on one stretch of the checkpoint rush (docs/phase-5-plan.md part 2; drawings: phase5-rush, approved 2026-12-24): the Okami
## pulls in behind you at the pumps, comes after you as you leave, and drives past when you turn in at the next station. Got away: more
## than a full tank. Caught: the run is over. Which stretch it is, rush_rival.gd says.

const MORE := 0.2  # of a tank more than full, for getting away
const LESS_ROAD := 0.9  # the stretch is this much of its usual length: bends are drifted all the way, and that takes petrol
const HEARD := 300.0  # m before the station it is first heard,
const QUIET := -24.0  # dB there
const PULLS_IN := [0.05, 1.75]  # s after you stand,
const FAR_X := -760.0  # px along the road from the pumps where it is put for that
const PULLS_OUT := 0.7  # s after you drive off it follows
const AT_IT := 45.0  # it drives as it does so many s into the chase: there is only one stretch to do it in
const YOURS := 1.5  # s after the car is yours the ring can fill

var phase := ""  # "", near (heard), in, stand, out, hunt, past
var st := {}  # the station it waits at, then the one it drives past
var x := 0.0  # px along the road from the pumps there,
var v := 0.0
var in_t := 0.0
var free := 0.0  # s since the car was yours again
var past_t := 0.0
var got_away := false  # (for the page and the card at that station)
var show_k := 0.0  # how far the ring stands in the dial
var kept: Array = []  # its light and its siren, read and drawn unseen as the run begins, under the cover (on the road it stood still for them)


## Whether they are after you now.
func hunting() -> bool:
	return phase in ["out", "hunt"] and g.state in ["play", "rest"]


func racing() -> bool:
	return phase == "hunt" and g.state == "play"


## A station is reached (rush_stop.gd watch): {} or what its card says.
func result(at: Dictionary) -> Dictionary:
	if phase in ["out", "hunt"]:
		phase = "past"
		st = at
		past_t = 0.0
		caught = 0.0
		come_by()
		return {"kind": "away", "more": MORE}
	if g.rival.event_at(g.passed) == "police":
		_ready_for(at)
		return {"kind": "police", "more": 0.0}
	return {}


func _ready_for(at: Dictionary) -> void:
	st = at
	if cars.is_empty():
		_wait_behind()
	phase = "in"
	in_t = 0.0
	x = FAR_X
	v = 0.0
	free = 0.0


func _wait_behind() -> void:
	t = 0.0
	ran_t = 0.0
	caught = 0.0
	away = 0.0
	by = false
	drove.clear()
	begin(900.0)
	cars[0].car.visible = false
	paint_a = 0.0


func step(delta: float) -> void:
	if g.state != "crashed":  # (it stays as it was then)
		show_k = move_toward(show_k, 1.0 if hunting() and g.state == "play" else 0.0, delta / 0.7)
	if kept.is_empty():
		kept = [Paint.new(g.depth), load("res://sounds/rush/siren.ogg")]
		g.world.add_child(kept[0])
	if kept[0].age < Paint.WARM:
		kept[0].position = g.pos
		kept[0].show_at(0.0, 0.0, 0.0)
	if phase == "":
		if g.state == "play" and g.rival.event_at(g.passed + 1) == "police" and g.gauge.far < HEARD and not g.stops.ahead().is_empty():
			_wait_behind()
			phase = "near"
		return
	if cars.is_empty():
		phase = ""
		return
	var one := cars[0]
	var h := one.hands
	match phase:
		"near":  # (only heard, somewhere behind)
			siren.position = g.pos - Vector2.from_angle(g.vdir) * 700.0
			siren.volume_db = lerpf(-40.0, QUIET, smoothstep(HEARD, HEARD * 0.4, g.gauge.far)) if Game.sound_on and g.state == "play" else -60.0
			if siren.volume_db > -59.0 and not siren.playing:
				siren.play()
			return
		"in", "stand", "out":
			_at_the_pumps(one, delta)
			return
		"past":
			past_t += delta
	free += delta if g.state == "play" else 0.0
	super.step(delta)
	if phase == "past" and past_t > 2.5 and not _in_view(h.pos) and absf(h.at_length() - g._progress_len()) > 900.0:
		_gone()


func _gone() -> void:
	phase = ""
	_off(cars[0])
	siren.stop()
	siren.queue_free()
	siren = null
	paint.queue_free()
	paint = null


## In behind you, standing there, and out again after you: moved along a line, as your own car is there (rush_stop.gd).
func _at_the_pumps(one: One, delta: float) -> void:
	var h := one.hands
	var way: Vector2 = st["way"]
	var back: Vector2 = st["back"]
	var c: Vector2 = st["c"]
	var deep: float = float(st["half"]) + g.stops.Sites.BACK - 27.0
	var stop: Variant = g.stop
	var side := deep
	if phase == "in":
		if stop.phase == "in":
			siren.position = c + way * FAR_X
			return
		in_t += delta * float(stop.hurry)
		var u := clampf((in_t - PULLS_IN[0]) / (PULLS_IN[1] - PULLS_IN[0]), 0.0, 1.0)
		var secs: float = PULLS_IN[1] - PULLS_IN[0]
		var long := PARK_X - FAR_X
		x = FAR_X + long * (3.0 * u * u - 2.0 * u * u * u) + 420.0 * secs * (u - 2.0 * u * u + u * u * u)
		side = lerpf(0.0, deep, smoothstep(FAR_X + 180.0, PARK_X - 110.0, x))
		one.car.visible = true
		if u >= 1.0:
			phase = "stand"
	elif phase == "stand":
		x = PARK_X
		if stop.phase == "out" or stop.phase == "":
			in_t = PULLS_OUT if stop.phase == "" else 0.0
			phase = "out"
			v = 0.0
	else:
		in_t += delta
		if g.state == "play":
			free += delta
		if in_t > PULLS_OUT:
			v = minf(310.0, v + 360.0 * delta)
		x += v * delta
		side = lerpf(deep, float(st["half"]) * 0.2, smoothstep(PARK_X + 130.0, PARK_X + 400.0, x))
	var was := h.pos
	h.pos = c + way * x + back * side
	var moved := h.pos - was
	h.speed = 0.0 if phase == "stand" else minf(500.0, moved.length() / maxf(delta, 0.001))
	h.vdir = lerp_angle(h.vdir, moved.angle(), 1.0 - exp(-delta * 14.0)) if moved.length() > 0.3 and moved.length() < 60.0 else lerp_angle(h.vdir, way.angle(), 1.0 - exp(-delta * 9.0)) if moved.length() < 60.0 else way.angle()
	h.heading = h.vdir
	h.slip = 0.0
	h.shove = Vector2.ZERO
	h.grow()
	h.k = clampi(int((float(st["at"]) + x - h.from_l) / Hands.STEP), 0, maxi(0, h.n - 2))
	gap = g._progress_len() - float(st["at"]) - x
	one.car.modulate.a = 1.0
	one.car.coast(delta)
	_puffs(one.car)
	one.car.drift_on(delta)
	_wail(h, delta)
	if phase == "stand" or phase == "in":
		siren.volume_db = minf(siren.volume_db, -17.0)
	if phase == "out" and x > PARK_X + 430.0:
		phase = "hunt"
		t = WAIT
		ran_t = AT_IT


## Not while the tank is dry (then that is how it ends), nor in the first moments.
func _hold(h: Hands, right: float, delta: float) -> void:
	if phase != "hunt" or free < YOURS or g.empty_t >= 0.0:
		caught = maxf(0.0, caught - (delta / DRAIN if g.empty_t < 0.0 else 0.0))
		return
	super._hold(h, right, delta)


func _wail(h: Hands, delta: float) -> void:
	super._wail(h, delta)
	if siren != null and Game.sound_on and g.state == "rest" and not by:
		siren.volume_db = move_toward(siren.volume_db, -14.0, delta * 120.0)
		if not siren.playing:
			siren.play()


func light(delta: float) -> void:
	if paint == null:
		return
	if phase == "near" or phase == "in" and not cars[0].car.visible:
		paint.visible = phase == "near"  # (its first moments draw it unseen: chase_paint.gd WARM)
		paint.show_at(g.clock, g.gauge.pale, 0.0)
		return
	paint.visible = true
	super.light(delta)


# (where it goes past: police.gd _hunt)
func _past_at() -> float:
	return float(st["at"])


func _past_in() -> float:
	return maxf(0.0, 1.5 - past_t)


func _past_side() -> float:
	return float(st["side"])


## "again" after "continue" (a test switch: rush.gd carry_on).
func let_go() -> void:
	caught = 0.0
	free = 0.0
