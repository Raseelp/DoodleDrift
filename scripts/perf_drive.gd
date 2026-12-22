extends RefCounted
## A test tool for measuring speed (docs/perf-60fps-plan.md): in a city race or drift trial, the car is moved along the
## race line at a steady speed, swinging its tail as in a drift, so each test drives the same way. Switched in the
## menu's test switches ("auto drive", the save's dev/autodrive); never on in the shop version unless switched.

static var on := false
static var k := -1.0  # how far along the line, in its points
static var _last_f := -10  # (the frame it last drove: a gap means the run began again)
static var _game := 0


## Called by city_map.gd each frame while playing, after the car's own driving.
static func step(g: Node, delta: float) -> void:
	var f := Engine.get_process_frames()
	if not on or g.get("city") == null or f - _last_f > 1 or g.get_instance_id() != _game:
		k = -1.0  # (a new run, or a new map: from where the car stands)
	_last_f = f
	_game = g.get_instance_id()
	if not on or g.get("city") == null:
		return
	var w: Array = g.city.way
	var n := w.size()
	if n < 2:
		return
	if k < 0.0:
		k = float(g.at_i)
	k += delta * 16.0
	var i := int(k)
	var a: Vector2 = w[i % n]
	var b: Vector2 = w[(i + 1) % n]
	var ang := (b - a).angle()
	g.pos = a.lerp(b, k - i)
	g.vdir = ang
	g.heading = ang + 0.75 * sin(k * 0.08)
	g.speed = 300.0
