extends RefCounted
## The chase's escape (docs/plans/D-chase-escape.md, agreed by Raseel 2026-12-24): drift points fill the flame in the police ring
## (chase_gauge.gd); full, it is a button, and a tap on it is a burst of speed that leaves the police behind for some seconds. It runs out while it burns, and
## drifting fills it meanwhile, so that a good drift makes the burst longer. The next one costs more. The score itself is never touched. Off: chase.gd ESCAPE.

const DrawNode = preload("res://scripts/draw_node.gd")
const Brush = preload("res://scripts/brush.gd")
const FIRST := 2000.0  # drift points the first one costs,
const MORE := 1200.0  # and how many more each one after it
const LASTS := 3.5  # s a full rim burns for,
const REFILLS := 0.6  # and how much of what burns drifting can put back at the most (under 1: it always comes to an end)
const FASTER := 1.45  # its top speed, against the car's own,
const IN_BEND := 1.14  # and round a sharp bend, so that it throws nobody over a line
const BENDS := [1.0 / 700.0, 1.0 / 300.0]  # (from here it holds back, and all it does from here)
const LOOKS := 0.75  # s ahead it looks for one
const PUSH := 600.0  # px/s² it pulls with
const COMES_DOWN := 1.6  # how quickly the speed is given back
const MINDS := 0.45  # s ahead it sees the road's edge coming, all through the burst,
const STEERS := 2.6  # and rad/s it is turned back from it by
const REACH := 126.0  # px round the ring a tap counts in
const TOLD := "escape_full"  # [ui] in the save: it has been full, and what fills it was said long enough before (chase_gauge.gd)
const TOLD_FOR := 3.0  # s that line has to have stood in all
const KNOWN := "escape_done"  # [ui] in older saves: it has been used, back when a card told of it

var g: Node
var got := 0.0  # drift points in the rim
var used := 0
var burn := 0.0  # s left of the burst
var after := 9.0  # s since it was over
var last := 0.0  # the run's points when it last looked
var told := true  # what fills it is not said again
static var told_for := 0.0  # s it has been said, over new starts too
var full_t := -1.0  # when the rim got full
var fire: Node2D
var fire_a := 0.0


func _init(game: Node) -> void:
	g = game
	var cfg: ConfigFile = g._load()
	told = bool(cfg.get_value("ui", KNOWN, false)) or bool(cfg.get_value("ui", TOLD, false))
	fire = DrawNode.new()
	fire.draw_fn = _draw_fire
	fire.visible = false
	g.world.add_child(fire)
	g.world.move_child(fire, g.top.get_index())  # (just under the car)
	fire.use_parent_material = true


func costs() -> float:
	return FIRST + MORE * used


func ready() -> bool:
	return burn <= 0.0 and got >= costs()


## How much of the rim is gold: it fills with drifting, and runs out while it burns (slower while you drift).
func rim() -> float:
	return burn / LASTS if burn > 0.0 else clampf(got / costs(), 0.0, 1.0)


## Points that were no drifting (the two minutes' prize) don't fill it.
func not_these(pts: float) -> void:
	last += pts


## A finger put down at p: true if that was the escape, and so no steering.
func tap(p: Vector2, ring: Vector2) -> bool:
	if not ready() or p.distance_to(ring) > REACH:
		return false
	used += 1
	got = 0.0
	burn = LASTS
	after = 0.0
	full_t = -1.0
	g._play("bov", -5.0)
	g._play("swoosh", -5.0, 0.75, false)
	Game.vibrate(35)
	return true


## After the car has moved (chase.gd _drive).
func step(delta: float) -> void:
	var now: float = g._run_points()
	var gain := maxf(0.0, now - last)
	if burn <= 0.0 and got < costs():
		got += gain
		if got >= costs():
			full_t = g.clock
			if not told and told_for >= TOLD_FOR:
				told = true
				var cfg: ConfigFile = g._load()
				cfg.set_value("ui", TOLD, true)
				cfg.save(g.SAVE)
			g._play("clip", -4.0, 1.25, false)
			Game.vibrate(15)
	last = now
	if burn > 0.0:
		burn = clampf(burn - delta + minf(gain / costs() * LASTS, delta * REFILLS), 0.0, LASTS)
	else:
		after += delta
	if burn <= 0.0 and after > 2.5:
		return
	var own: float = g.hd["SPEED"]
	if g.speed > own and g.on_road:  # (it turns as much quicker as it goes: round a bend it keeps the line it has at its own speed)
		var more: float = float(g.hd["FLOW_TURN"]) * sin(wrapf(g.heading - g.vdir, -PI, PI)) * (g.speed / own - 1.0) * delta
		g.vdir += more
		g.heading += more
	_mind_the_edge(delta)
	var to := own * (lerpf(FASTER, IN_BEND, _bend()) if burn > 0.0 else 1.0)
	if burn > 0.0 and g.on_road and g.speed < to:
		g.speed = minf(to, g.speed + PUSH * delta)
	elif g.speed > to:
		g.speed += (to - g.speed) * (1.0 - exp(-delta * (COMES_DOWN if burn <= 0.0 else 3.5)))


## About to run off the road: a gentle turn back along it. Only as much as it takes, and only as long as it goes outwards.
func _mind_the_edge(delta: float) -> void:
	if not g.on_road:
		return
	var i: int = mini(g.progress_i + int(g.speed * MINDS / g.STEP), g.road.size() - 9)
	var on: Vector2 = g.pos + Vector2.from_angle(g.vdir) * g.speed * MINDS
	var way: float = g._dir_at(i)
	var off: float = (on - g.road[i]).dot(Vector2.from_angle(way + PI * 0.5))
	var out := absf(off) - (float(g.widths[i]) * 0.5 - 16.0)
	if out <= 0.0:
		return
	var turn := -signf(off) * minf(1.0, out / 40.0) * STEERS * delta
	g.vdir += turn
	g.heading += turn


## 0 .. 1: how sharp the road is from here to LOOKS s on.
func _bend() -> float:
	var i: int = g.progress_i
	var most := 0.0
	var to: int = mini(i + int(g.speed * LOOKS / g.STEP), g.road.size() - 9)
	while i < to:
		most = maxf(most, absf(wrapf(g._dir_at(i + 8) - g._dir_at(i), -PI, PI)) / (8.0 * g.STEP))
		i += 4
	return smoothstep(BENDS[0], BENDS[1], most)


# ---------------------------------------------------------------- the fire behind the car

func show(delta: float) -> void:
	var on: bool = burn > 0.0 and g.state == "play"
	fire_a = move_toward(fire_a, 1.0 if on else 0.0, delta / (0.12 if on else 0.3))
	fire.visible = fire_a > 0.0
	if fire.visible:
		fire.position = g.pos
		fire.use_parent_material = g.on_upper.is_empty()
		fire.material = null if g.on_upper.is_empty() else g.on_upper["mat"]
		fire.queue_redraw()


## Where the two flames come out, from the car's middle: at its very back, whatever its own trail comes from.
func _pipes() -> Array:
	var spec: Dictionary = g.car_spec
	var m: float = g.hd["CAR_LEN"] / float(spec.get("len", 4.5))
	var out := []
	for e: float in [1.0, -1.0]:
		var v := Vector2(-float(spec.get("len", 4.5)) * 0.47, clampf(g.car_pipe.z, 0.24, 0.45) * e).rotated(g.heading - g.cam_rot) * m
		v.y = v.y * g.SHEET_TILT_COS - 0.3 * m * 0.5
		out.append(v.rotated(g.cam_rot))
	return out


## Each is a tongue, red outside, orange further in, yellow at its heart, as the airport's fire is (air_map.gd).
func _draw_fire(n: Node2D) -> void:
	var back := Vector2.from_angle(g.heading + PI)
	var side := back.orthogonal()
	var t: float = g.clock
	var big: float = fire_a * (1.0 if burn > 0.5 else lerpf(0.6, 1.0, burn / 0.5))
	var into: Array = []
	var k := 0.0
	for foot: Vector2 in _pipes():
		k += 1.0
		into.append([_round(foot + back * 9.0, 15.0 * big), Color(1.0, 0.55, 0.15, 0.16 * fire_a)])
		var far := (36.0 + 5.0 * sin(t * 31.0 + k * 2.1) + 4.0 * sin(t * 19.0 + k * 4.0)) * big
		for ring: Array in [[1.0, Color(0.86, 0.22, 0.1, 0.88)], [0.7, Color(0.97, 0.5, 0.12, 0.95)], [0.4, Color(1.0, 0.86, 0.36, 1.0)]]:
			var w: float = 5.6 * float(ring[0]) * big
			var l := far * float(ring[0])
			var sway := side * sin(t * 23.0 + k * 2.6) * 3.0
			var col: Color = ring[1]
			col.a *= fire_a
			into.append([PackedVector2Array([foot + side * w * 0.55, foot + back * l * 0.22 + side * w, foot + back * l * 0.55 + side * w * 0.66 + sway * 0.4,
				foot + back * l + sway, foot + back * l * 0.5 - side * w * 0.72 + sway * 0.4, foot + back * l * 0.2 - side * w, foot - side * w * 0.55]), col])
	Brush.shapes(n, into)


static func _round(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 14:
		out.append(c + Vector2.from_angle(k * TAU / 14.0) * r)
	return out
