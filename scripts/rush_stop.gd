extends RefCounted
## The stop at a petrol station (the checkpoint rush): the car turns off the road and pulls up at the pumps by itself, the view comes closer, someone
## puts the hose in and the tank fills, and on the empty paper across the road the stretch just driven is written down
## (rush_notes.gd). Then the engine is started, the car drives back out to the road and is the player's again. A fresh touch hurries it along.

const Notes = preload("res://scripts/rush_notes.gd")
const DrawNode = preload("res://scripts/draw_node.gd")
const StartPage = preload("res://scripts/start_page.gd")
const Brush = preload("res://scripts/brush.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const SOUNDS := [[0.35, "nozzle", -4.0], [0.65, "fill", -5.0], [2.95, "hang", -4.0]]  # [s after it stands, sounds/rush/, dB]
const FROM := 450.0  # it takes over this far before the pumps
const HOSE := [0.15, 0.6]  # s after it stands: the hose goes to the car,
const FILL := [0.6, 2.9]  # the tank fills,
const BACK := [2.9, 3.25]  # the hose goes back,
const START := 3.0  # the engine starts,
const GO := 3.35  # and off,
const TO := 385.0  # as far as this past the pumps, where the car is the player's again
const OFF_AT := 240.0  # px/s by then
const LITRES := 48.0

var over_place: Dictionary = {}  # the light over the place on the road (night.gd lamps)
var bright := 0.0
var g: Node  # rush.gd
var st := {}
var phase := ""  # "", in, stand, out
var t := 0.0
var k := 0.0  # how close the view has come (0 driving, 1 at the station)
var mid := Vector2.ZERO  # what it looks at there
var close := 1.0  # and how many times as near
var v0 := 0.0
var secs := 1.0
var side0 := 0.0  # how far off the road's middle it came in (towards the station +)
var side1 := 0.0
var side2 := 0.0  # and where on the road it comes out
var out_s := 0.0
var pump := Vector2.ZERO  # the machine the hose is taken from
var body := 0.0  # how far it is turned from the way it goes
var had := 0.0  # what was in the tank
var started := false
var hurry := 1.0
var held := true  # (a hold from before doesn't hurry anything)
var live: DrawNode
var heard := 0  # how many of SOUNDS have been
var speaker: AudioStreamPlayer
var full := 1.0  # what the tank is filled to (more, after beating the other car)
var who := PackedVector2Array()


func setup(game: Node) -> void:
	g = game
	live = DrawNode.new()
	live.draw_fn = _draw
	g.world.add_child(live)
	speaker = AudioStreamPlayer.new()
	speaker.max_polyphony = 3
	g.add_child(speaker)


## Looked at every frame of driving: is the car there?
func watch(next: Dictionary) -> void:
	var s: float = (g.pos - Vector2(next["c"])).dot(next["way"])
	if s < -FROM or s > 400.0 or g._progress_len() < float(next["la"]) - 100.0:
		return
	st = next
	st["done"] = true
	had = g.fuel
	g.reached(st)
	var race: Dictionary = g.legs[g.legs.size() - 1]["race"]
	full = 1.0 + float(race.get("more", 0.0)) + float((g.legs[g.legs.size() - 1]["police"] as Dictionary).get("more", 0.0))
	if not g.WITH["stop"]:
		g.fuel = full
		g.gauge.far = INF
		if g.rival != null:
			g.rival.at_station(st)
		return
	phase = "in"
	t = 0.0
	started = false
	hurry = 1.0
	held = true
	g.state = "rest"
	g.shove = Vector2.ZERO  # (nothing left over from the drive in)
	g.wall_t = 0.0
	g.wall_v = INF
	g.wall_w = 0.0
	g.airborne = false
	g.car_vz = 0.0
	g.car_z = g._ground(g.pos)
	g.pause_btn.visible = false
	g._bank_chain()
	v0 = maxf(g.speed, 150.0)
	secs = clampf(1.45 * FROM / v0, 1.5, 2.1)
	side0 = (g.pos - Vector2(st["c"])).dot(st["back"])
	side1 = float(st["half"]) + g.stops.Sites.BACK - 27.0
	side2 = float(st["half"]) * 0.3
	body = wrapf(g.heading - g.vdir, -PI, PI)
	_frame()
	var r := RandomNumberGenerator.new()
	r.randomize()
	who = StartPage._segments(StartPage._doodle(["hoodie", "blob"][r.randi() % 2], r))
	if g.WITH["notes"]:
		st["notes"] = Notes.new()
		st["notes"].setup(g, st)


## Where the view goes and how near: so that the whole station and all that is written across the road are on the screen,
## whatever its shape.
func _frame() -> void:
	var half: float = st["half"]
	var low: float = half + 14.0 + Notes.DEEP if g.WITH["notes"] else half + 60.0
	var pts: Array = []
	for q: Vector2 in [Vector2(-150.0, half + 345.0), Vector2(150.0, half + 345.0), Vector2(-Notes.WIDE, -low), Vector2(Notes.WIDE, -low), Vector2(-150.0, -half), Vector2(150.0, -half)]:
		pts.append((Vector2(st["u"]) * q.x + Vector2(st["back"]) * q.y).rotated(-g.YAW))
	var top: float = g._top()
	var leg: Dictionary = g.legs[g.legs.size() - 1]
	var result: bool = not (leg["race"] as Dictionary).is_empty() or not (leg["police"] as Dictionary).is_empty()  # (its card over the dial: rush_gauge.gd)
	var room := Rect2(16.0, top + 24.0, g.view.x - 32.0, g.view.y - top - 24.0 - g.gauge.ROOM - g.gauge._low() - (g.gauge.RESULT_H if result else 0.0))
	var z: float = g.calm_zoom()
	var m := Vector2.ZERO
	for turn in 14:  # (the view has a far and a near end: worked out by trying, as drift.gd _aim will show it)
		var box := Rect2()
		for i in pts.size():
			var d: Vector2 = pts[i] - m
			var k1: float = 1.0 - d.y * cos(g.PITCH) * z / (g.LENS * g.view.y)
			var p: Vector2 = Vector2(d.x, d.y * sin(g.PITCH)) / maxf(k1, 0.2) * z + g.view * 0.5
			box = Rect2(p, Vector2.ZERO) if i == 0 else box.expand(p)
		m += (box.get_center() - room.get_center()) / z / Vector2(1.0, sin(g.PITCH)) * 0.8
		z *= pow(minf(room.size.x / box.size.x, room.size.y / box.size.y), 0.8)
	close = z / g.calm_zoom()
	mid = Vector2(st["c"]) + m.rotated(g.YAW)


func step(delta: float) -> void:
	if phase == "":
		return
	var touching: bool = not g.touches.is_empty() or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right")
	if phase == "stand" and touching and not held and t > 0.5:
		hurry = 3.5
	held = touching
	t += delta * hurry
	_light_place(delta)
	var way: Vector2 = st["way"]
	var back: Vector2 = st["back"]
	var c: Vector2 = st["c"]
	if phase == "in":
		var u := minf(1.0, t / secs)
		var s := FROM * (3.0 * u * u - 2.0 * u * u * u) + v0 * secs * (u - 2.0 * u * u + u * u * u)
		var was: Vector2 = g.pos
		g.pos = c + way * (s - FROM) + back * lerpf(side0, side1, smoothstep(0.0, FROM - 170.0, s))
		var gone: Vector2 = g.pos - was
		g.speed = gone.length() / maxf(delta, 0.001)
		if gone.length() > 0.2:
			g.vdir = lerp_angle(g.vdir, gone.angle(), 1.0 - exp(-delta * 14.0))
		if u > 0.8:
			g.vdir = lerp_angle(g.vdir, way.angle(), 1.0 - exp(-delta * 10.0))
		body *= exp(-delta * 5.0)
		if u >= 1.0:
			phase = "stand"
			t = 0.0
			heard = 0
			_take_hose()
			if g.rival != null:
				g.rival.at_station(st)
	elif phase == "out":
		g.speed = minf(OFF_AT, g.speed + 320.0 * delta)
		out_s += g.speed * delta
		var was: Vector2 = g.pos
		g.pos = c + way * out_s + back * lerpf(side1, side2, smoothstep(165.0, TO, out_s))
		if g.pos.distance_to(was) > 0.1:
			g.vdir = (g.pos - was).angle()
	else:
		body *= exp(-delta * 8.0)
		g.vdir = lerp_angle(g.vdir, way.angle(), 1.0 - exp(-delta * 8.0))
		g.fuel = maxf(g.fuel, lerpf(had, full, smoothstep(FILL[0], FILL[1], t)))
		if heard < SOUNDS.size() and t > float(SOUNDS[heard][0]):
			var one: Array = SOUNDS[heard]
			heard += 1
			if Game.sound_on and (hurry == 1.0 or one[1] != "fill"):
				speaker.stream = load("res://sounds/rush/%s.ogg" % one[1])
				speaker.volume_db = one[2]
				speaker.play()
		if t > START and not started:
			started = true
			_start_sound()
	if phase == "stand":
		g.speed = 0.0
	g.heading = g.vdir + body
	g.slip = absf(body)
	g.drift_amt = clampf(g.slip / 0.7, 0.0, 1.0)
	g.slip_v = 0.0
	g.yaw = 0.0
	g.held_side = 0
	if st.has("notes"):
		st["notes"].step(delta * hurry)
	live.queue_redraw()
	if phase == "stand" and t >= GO:
		phase = "out"
		out_s = (g.pos - c).dot(way)
	elif phase == "out" and out_s >= TO:
		_off()


## At night the place written on the road has a light over it: it comes and goes with the writing.
func _light_place(delta: float) -> void:
	if g.night == null or (g.legs[g.legs.size() - 1]["race"] as Dictionary).is_empty():
		return
	if over_place.is_empty():
		g.night.lamp(Vector2(st["c"]) - Vector2(st["back"]) * (float(st["half"]) * 0.45), 0.0, Color.BLACK, 105.0, float(st["end_len"]), "pool")
		over_place = g.night.lamps[g.night.lamps.size() - 1]
		bright = 0.0
	var was := bright
	bright = move_toward(bright, 1.0 if phase == "stand" and t > 0.3 else 0.0, delta * 3.5)
	if bright != was:
		over_place["col"] = Color(0.95, 0.83, 0.62) * bright
		g.night.relight(over_place)


func _off() -> void:
	if not over_place.is_empty():
		over_place["end"] = -INF  # (night.gd takes it away)
		over_place = {}
	phase = ""
	g.fuel = full
	g.state = "play"
	g.hold_lock = true
	g.pause_btn.visible = true
	g.slide = Vehicles.new_slide()
	if st.has("notes"):
		st["notes"].finish()
	if g.away:  # (the game was left during the stop)
		g.away = false
		g._pause(true)


## The machine nearest to the filler of the car.
func _take_hose() -> void:
	var mouth := _filler()
	pump = st["pumps"][0]
	for p: Vector2 in st["pumps"]:
		if p.distance_squared_to(mouth) < pump.distance_squared_to(mouth):
			pump = p


func _filler() -> Vector2:  # (behind the rear wheel, on the pumps' side)
	return g.pos - Vector2(st["way"]) * g.hd["CAR_LEN"] * 0.3 + Vector2(st["back"]) * 15.0


func _start_sound() -> void:
	var f := "res://sounds/engines/%s/start.wav" % g.ENGINES.get(g.engine_id, {}).get("as", g.engine_id)
	if Game.sound_on and ResourceLoader.exists(f):
		if g.starter == null:
			g.starter = AudioStreamPlayer.new()
			g.add_child(g.starter)
		g.starter.stream = load(f)
		g.starter.volume_db = -8.0
		g.starter.play()


## How loud the engine is let be: switched off while the tank fills.
func engine() -> float:
	if phase != "stand":
		return 1.0
	return maxf(1.0 - smoothstep(0.05, 0.3, t), smoothstep(START + 0.2, START + 0.5, t))


## The view, while it is closer than in the drive. False: it is the drive's own.
func camera(delta: float) -> bool:
	var want := 1.0 if phase in ["in", "stand"] else 0.0
	k = move_toward(k, want, delta / (1.25 if want > 0.0 else 1.0))
	if k <= 0.0 or st.is_empty():
		return false
	var e := smoothstep(0.0, 1.0, k)
	var z: float = g._drive_zoom()
	g._ease_eye(delta)
	g._look_ahead(delta, z)
	g._aim((g.eye + g.lead).lerp(mid, e), z * lerpf(1.0, close, e), 1.0)
	g.cam.offset = Vector2.ZERO
	if g.state == "rest" and g.overlay != null and "base_zoom" in g.overlay:
		g.overlay.base_zoom = g.cam.zoom  # (a pause just as the stop began)
	return true


# ---------------------------------------------------------------- the hose and who holds it

func _lift(p: Vector2, h: float) -> Vector2:
	return p + Vector2(0.0, -0.47 * h).rotated(g.cam_rot)


func _draw(n: Node2D) -> void:
	if phase != "stand":
		return
	var u: Vector2 = st["u"]
	var v: Vector2 = st["back"]
	var out := smoothstep(HOSE[0], HOSE[1], t) * (1.0 - smoothstep(BACK[0], BACK[1], t))
	var tail := _filler()
	var e := 1.0 if (tail - pump).dot(u) > 0.0 else -1.0  # (which side of the machine)
	var home := pump + u * e * 8.2 - v * 2.0  # where it is fixed, high on the machine's side
	var rest := pump + u * e * 10.0 - v * 5.0  # and where it hangs
	var hand := rest.lerp(tail, out)
	var pts := PackedVector2Array()
	for i in 13:
		var q := i / 12.0
		var h := lerpf(25.0, 13.0, q) - sin(q * PI) * lerpf(9.0, 10.0, out)
		pts.append(_lift(home.lerp(hand, q) + u * e * 6.0 * sin(q * PI) * out, maxf(0.5, h)))
	var nose := (tail - home).normalized()
	var feet := hand - nose * 9.0 + v * 5.0
	var dir := 1.0 if (tail - home).dot(Vector2.RIGHT.rotated(g.cam_rot)) > 0.0 else -1.0
	var bob := absf(sin(t * 12.0)) * 1.6 * float(t < HOSE[1] or t > BACK[0] and t < BACK[1])
	Brush.people(n, [[_lift(feet, bob), dir * 1.2, who, 3]], g.cam_rot)
	n.draw_circle(pts[0], 3.4, Color(0.1, 0.1, 0.14))  # (the joint it comes out of)
	n.draw_polyline(pts, Color(0.1, 0.1, 0.14), 3.0, true)
	n.draw_line(_lift(hand - nose * 6.0, 14.0), _lift(hand + nose * 2.0, 13.0), Color(0.86, 0.28, 0.24), 4.0, true)
	n.draw_line(_lift(feet, 13.0), _lift(hand, 13.0), Color(0.15, 0.15, 0.19), 1.6, true)
	# who was here first, if there was another car
	var race: Dictionary = g.legs[g.legs.size() - 1]["race"]
	if not race.is_empty():
		var f: Font = g.ui_font()
		var ring := smoothstep(0.5, 0.9, t)
		var s0: String = ["1st", "2nd", "3rd", "4th", "5th", "6th"][int(race["place"]) - 1]
		var w0 := f.get_string_size(s0, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		n.draw_set_transform(Vector2(st["c"]) - v * (float(st["half"]) * 0.45), u.angle())
		n.draw_string(f, Vector2(-w0 * 0.5, 16.0), s0, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(0.15, 0.15, 0.19, 0.92 * smoothstep(0.3, 0.6, t)))
		if race["won"] and ring > 0.0:
			var arc := PackedVector2Array()
			for i in int(2 + 34 * ring):
				var a := -2.4 + TAU * 1.07 * i / 34.0
				arc.append(Vector2(cos(a) * (w0 * 0.5 + 20.0), sin(a) * 29.0) * (1.0 + 0.05 * i / 34.0))
			n.draw_polyline(arc, Color(0.74, 0.15, 0.13, 0.92), 3.4, true)
		n.draw_set_transform(Vector2.ZERO)
	# what has gone in, on the road beside the car
	var fill := smoothstep(FILL[0], FILL[1], t)
	if fill > 0.0:
		var font: Font = g.ui_font()
		var s := "%d L" % roundi((full - had) * LITRES * fill)
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		n.draw_set_transform(g.pos - v * 42.0, u.angle())
		n.draw_string_outline(font, Vector2(-w * 0.5, 8.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color(0.98, 0.975, 0.96, 0.9))
		n.draw_string(font, Vector2(-w * 0.5, 8.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.74, 0.15, 0.13))
		n.draw_set_transform(Vector2.ZERO)
