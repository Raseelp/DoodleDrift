extends "res://scripts/rush_rival.gd"
## The police car (docs/phase-5-plan.md): the Okami, behind you on the open road until it has you. It is quicker than you where the
## road is straight and runs wide in a bend, so a good drift is what gets you away from it. While it sits right behind you `caught`
## fills; full, it has you. Its body, marks, engine and knocks are those of the rush's others (rush_rival.gd).

const Paint = preload("res://scripts/chase_paint.gd")
const START := 420.0  # px behind you it stands as the run begins,
const WAIT := 1.5  # and s until it comes
## It drives each bit of the road as fast as you just did, and this many px/s more: [as it sets off, from GROWS s on]
const PLAIN := [42.0, 78.0]  # on a straight, or where you only steer round a bend,
const DRIFTED := [-80.0, -45.0]  # and while you drift through one: that is what gets you away
const SLID := [0.3, 0.55]  # rad of slide that is a drift: from here, and all of one
const BENDS := [1.0 / 900.0, 1.0 / 420.0]  # and how sharp the road has to be for it (zigzags on a straight are none)
const GROWS := 100.0
const SOFT_FOR := 24.0  # s in which it is only getting going
const SLOWEST := 150.0  # px/s it does at the least, however slow you were there
const HURRY := 170.0  # px/s more yet when it has dropped back
const LEFT := -110.0  # and as you get away from it in a burst (escape.gd),
const BACK_IN := 6.0  # s after which it has found its pace again
const LETS_GO := 0.35  # s in which a full ring empties then
const FALLS := [230.0, 620.0]  # (from this many px behind, and all of it from here)
const WIDE_OUT := 30.0  # px it is carried out there
const CLOSING := 26.0  # px/s it comes closer by at the end
const NEAR := 135.0  # px: this near it has a hand on you
const ON_SIGHT := 270.0  # px it stays behind you over the big bridge and the dam
const FILL := 4.4  # s of that until it has you,
const FILL_SLOW := 1.8  # s when you hardly move,
const DRAIN := 3.0  # and s to shake off a full one
const LOSES := 1150.0  # px behind, and out of sight: it is back a little nearer (it never gives up)
const BACK_AT := 900.0
const LOUD := 5.0  # dB the siren is louder by when it nearly has you
const PASSES := 440.0  # px/s it goes by at when you are in the garage (getaway.gd),
const PASSES_LATE := 620.0  # or at the most, when it is still far behind,
const PASSES_BY := 700.0  # and px behind it is at the most as you turn in: it comes just after the door is down
const BEAT := [0.75, 0.7]  # so full, the phone knocks once every so many s (as the ring beats)
const BOLD := [150.0, 460.0]  # px: a drift this near in front of it is worth the most, and this far nothing more

var caught := 0.0
var gap := START  # px it is behind you
var ran_t := 0.0  # s since it set off
var drove := PackedFloat32Array()  # how fast you were at each point of its way
var away := 0.0  # s it has been far behind and out of sight
var siren: AudioStreamPlayer2D
var has_you := Callable()
var paint: Paint  # the siren on the road
var paint_a := 0.0
var by := false  # (you are in: it goes past)
var beat_t := 0.0  # s until the phone's next knock


func racing() -> bool:
	return not cars.is_empty() and ran_t > 0.0


## On the road behind you, standing.
func begin(behind := START) -> void:
	kind = "police"
	var id := POLICE
	var one := One.new()
	one.dry = (g.dry_hd() as Dictionary).duplicate(true)
	one.dry["CAR_LEN"] = Vehicles.handling(id)["CAR_LEN"]
	for k: String in BETTER:
		one.dry[k] = float(one.dry[k]) * float(BETTER[k])
	one.hands = Hands.new()
	var at: float = maxf(g.lens[0] + 20.0, g._progress_len() - behind)
	one.hands.learn(g, one.dry.duplicate(true), maxf(g.lens[0], at - 120.0), g.plan.quick())
	one.car = Rival.new()
	one.car.at = one.hands
	one.car.g = g
	one.car.id = id
	one.car.car = g.CARS[id]
	one.car.title = String(g.CARS[id]["name"])
	one.car.dress(one.hands.hd, 0.7)
	var i: int = clampi(int((at - g.lens[0]) / g.STEP), 0, g.road.size() - 1)
	one.car.start(g.road[i], g._dir_at(i), 0)
	one.hands.k = int((at - one.hands.from_l) / Hands.STEP)
	one.car.painted = true
	cars.append(one)
	paint = Paint.new(g.depth)
	g.world.add_child(paint)
	g.world.move_child(paint, one.car.ground.get_index())
	siren = AudioStreamPlayer2D.new()
	siren.stream = load("res://sounds/rush/siren.ogg")
	(siren.stream as AudioStreamOggVorbis).loop = true
	siren.max_distance = 2600.0
	siren.attenuation = 1.4
	siren.volume_db = -60.0
	g.world.add_child(siren)


func step(delta: float) -> void:
	if cars.is_empty():
		return
	var one := cars[0]
	var h := one.hands
	t += delta
	var my: float = g._progress_len()
	gap = my - h.at_length()
	if t < WAIT:
		one.car._voice(delta)
		_wail(h, delta)
		return
	ran_t += delta
	h.grow()
	var i: int = g.progress_i
	var right: float = (g.pos - g.road[i]).dot(Vector2.from_angle(g._dir_at(i) + PI * 0.5))
	_hunt(h, right, g.widths[i] * 0.5)
	if g.sky != null and g.WITH["slippery"]:
		g.sky.slip(h.hd, one.dry)
	one.car.step(delta)
	_puffs(one.car)
	one.car.drift_on(delta)
	one.car.modulate.a = move_toward(one.car.modulate.a, 1.0, delta * 2.0)
	_touch(g, h, one)
	_astray(one, my, delta)
	if g.state == "play":
		_hold(h, right, delta)
	_wail(h, delta)


## How fast you drove where you have just been.
func _note(h: Hands) -> void:
	var to := int((g._progress_len() - h.from_l) / Hands.STEP)
	while drove.size() <= to:
		drove.append(maxf(SLOWEST, minf(g.speed, g.hd["SPEED"]) if g.escape != null and g.escape.after < 2.5 else g.speed))  # (it doesn't burst with you)


## 0 .. 1: are you drifting round a bend?
func _drifting() -> float:
	var i: int = clampi(g.progress_i, 4, g.road.size() - 9)
	var kap: float = absf(wrapf(g._dir_at(i + 8) - g._dir_at(i - 4), -PI, PI)) / (12.0 * g.STEP)
	return smoothstep(BENDS[0], BENDS[1], kap) * smoothstep(SLID[0], SLID[1], g.slip) if g.on_road else 0.0


## How quick it wants to be, and where on the road.
func _hunt(h: Hands, right: float, half: float) -> void:
	var kap: float = h.way["kap"][mini(h.k + 3, h.n - 1)]
	var bend := smoothstep(1.0 / 900.0, 1.0 / 330.0, absf(kap))
	_note(h)
	var hard := sqrt(minf(1.0, ran_t / GROWS))
	var more := lerpf(lerpf(PLAIN[0], PLAIN[1], hard) * smoothstep(0.0, SOFT_FOR, ran_t + 3.0), lerpf(DRIFTED[0], DRIFTED[1], hard), _drifting())
	more += HURRY * smoothstep(FALLS[0], FALLS[1], gap)
	if g.on_sight(g._progress_len()):  # (nobody can drift on the big bridge, so nobody could get away there: it only follows)
		more = clampf((gap - ON_SIGHT) * 0.4, -60.0, 50.0)
	if g.escape != null and g.escape.after < BACK_IN:
		more = lerpf(LEFT, more, smoothstep(0.0, BACK_IN, g.escape.after))
	h.ease = (drove[clampi(h.k + 1, 0, drove.size() - 1)] + more) / maxf(60.0, h.top_at[mini(h.k + 1, h.n - 1)])
	h.held_to = INF
	var out := -signf(kap) * WIDE_OUT * bend
	var room := minf(h.ROOM, half - 26.0)
	h.lane_to = clampf(lerpf(right, out, maxf(bend * 0.7, smoothstep(160.0, 420.0, gap))), -room, room)
	if by:
		var left := _past_at() - h.at_length()
		var go := clampf((left + 40.0) / maxf(0.05, _past_in() + 0.25), 90.0, PASSES_LATE) if left > 0.0 else PASSES
		h.ease = maxf(h.ease, go / maxf(60.0, h.top_at[mini(h.k + 1, h.n - 1)]))
		h.held_to = go
		h.lane_to = -_past_side() * minf(room, half * 0.45)
	elif g.state != "play":  # (it is over: it pulls up behind you)
		h.held_to = 0.0 if gap < 190.0 else maxf(120.0, g.speed)
	elif gap < 0.0:  # (it has shot past: it lets you come up to it)
		h.held_to = maxf(0.0, g.speed - 45.0)
	elif gap < NEAR:  # (at your bumper, never through you)
		h.held_to = maxf(0.0, g.speed + CLOSING * smoothstep(75.0, NEAR, gap) - 60.0 * (1.0 - smoothstep(55.0, 80.0, gap)))


## What it goes past (the garage: getaway.gd), in how many s, and on which side of the road that is.
func _past_at() -> float:
	return g.safe.at


func _past_in() -> float:
	return g.door_in()


func _past_side() -> float:
	return float(g.safe.side)


## You are turning into the garage: from now on it only goes past, and it is near enough for that to be seen.
func come_by() -> void:
	by = true
	var h := cars[0].hands
	var back := PASSES_BY
	var to := h.k
	while back < gap - 60.0:  # (as near as it can be put without being seen there)
		to = clampi(int((g._progress_len() - back - h.from_l) / Hands.STEP), h.k, h.n - 30)
		if not _in_view(h.way["p"][to]):
			break
		back += 50.0
	if back >= gap - 60.0 or _in_view(h.pos):
		return
	h.k = to
	cars[0].car.put_back()
	h.speed = PASSES


## Where it is, and whether it can be seen there.
func at() -> Vector2:
	return cars[0].hands.pos


func seen() -> bool:
	return Rect2(Vector2.ZERO, g.view).grow(10.0).has_point(g._on_screen(at()))


## The siren's paint under it; when it is off the screen, in at the edge it is behind.
func light(delta: float) -> void:
	paint_a = move_toward(paint_a, 1.0 - smoothstep(800.0, 1250.0, gap), delta * 1.5)
	var p := at()
	if not seen():  # (the last place on the way to it that is still on the screen)
		var a := 0.0
		var b := 1.0
		for q in 9:
			var mid := (a + b) * 0.5
			if Rect2(Vector2.ZERO, g.view).grow(10.0).has_point(g._on_screen(g.pos.lerp(p, mid))):
				a = mid
			else:
				b = mid
		p = g.pos.lerp(p, a)
	paint.position = p
	paint.rotation = g.cam_rot
	paint.scale = Vector2(1.0, g.car_tall) / (g.cam.zoom.x * g.depth.spread.x)
	paint.show_at(g.clock, g.gauge.pale, paint_a)


## Has it got you? Only while it is right there; `caught` runs out again as soon as it isn't.
func _hold(h: Hands, right: float, delta: float) -> void:
	if g.escape != null and g.escape.burn > 0.0:
		caught -= delta / LETS_GO
	elif absf(gap) < NEAR and absf(h.wide() - right) < 90.0:
		caught += delta / lerpf(FILL_SLOW, FILL, smoothstep(40.0, 110.0, g.speed))
	else:
		caught -= delta / DRAIN
	caught = clampf(caught, 0.0, 1.0)
	beat_t = maxf(0.0, beat_t - delta)
	if caught >= BEAT[0] and beat_t <= 0.0:
		beat_t = BEAT[1]
		Game.vibrate(18)
	if caught >= 1.0 and has_you.is_valid():
		has_you.call()


## 0 far from it .. 1 right in front of it.
func bold() -> float:
	return 1.0 - smoothstep(BOLD[0], BOLD[1], gap) if ran_t > 0.0 and gap > 0.0 else 0.0


## Far behind, or thrown off the road, and nothing of it to be seen: it is put back on the road out of sight.
func _astray(one: One, my: float, delta: float) -> void:
	var h := one.hands
	one.lost = one.lost + delta if absf(h.wide()) > 130.0 else 0.0
	away = away + delta if gap > LOSES and (g.escape == null or g.escape.burn <= 0.0) else 0.0  # (not while you burst away from it)
	if (one.lost < 1.6 and away < 1.0) or _in_view(h.pos):
		return
	var to := clampi(int((my - BACK_AT - h.from_l) / Hands.STEP), h.k, h.n - 30)
	if _in_view(h.way["p"][to]):
		return
	h.k = to
	one.car.put_back()
	h.speed = maxf(h.speed, g.speed * 0.9)
	one.lost = 0.0
	away = 0.0


func _wail(h: Hands, delta: float) -> void:
	if siren == null:
		return
	siren.position = h.pos
	var on: bool = Game.sound_on and (g.state == "play" or by)
	siren.volume_db = move_toward(siren.volume_db, -7.0 + LOUD * caught if on else -60.0, delta * (60.0 if on else 45.0))
	siren.pitch_scale = 1.0 + 0.05 * clampf((h.speed - g.speed) / 120.0, -1.0, 1.0)  # (a little higher as it comes nearer)
	if on and not siren.playing:
		siren.play()
	elif siren.playing and siren.volume_db <= -59.0:
		siren.stop()


func leave() -> void:
	super.leave()
	if is_instance_valid(siren):
		siren.stop()
