extends Node2D
## The car a duel is for, showing off beside the duel's name (home_menu.gd): it stands on its front
## brakes and burns its rear tyres, the tail wandering as it strains, and its own trail, the very one it has on the road, comes off
## them. The car stays where it is on the page, so the road goes by under it instead. To the trail this node is the drive.

const TRAILS = preload("res://scripts/rival.gd").TRAILS
const FRAME := 1  # which of the car's pictures is shown: its nose a little down the page, so that the trail stays clear of the writing under it
const ANGLE := FRAME / 64.0 * TAU
const LONG := 142.0  # how long it is there
## How each one is kept small enough for a line of writing. big: its size beside the car's own, much: how much of it, road: how fast the road
## goes by (px/s), quick: how fast its time goes.
const SHOWN := {
	"mud": {"big": 0.72, "much": 1.0, "road": 42.0, "quick": 1.8},
	"leaves": {"big": 0.5, "much": 0.36, "road": 40.0, "quick": 1.35},
	"wind": {"big": 0.85, "much": 0.95, "road": 44.0, "quick": 1.0},
	"dust": {"big": 0.7, "much": 0.62, "road": 38.0, "quick": 1.0},
}
const USUAL := {"big": 0.7, "much": 0.7, "road": 38.0, "quick": 1.0}
const ENGINE_DB := -11.0
const TYRES_DB := -19.0

var cam_rot := 0.0  # (what a trail asks of the drive)
var car_tall := 1.0
var pos := Vector2.ZERO
var id := ""
var trail: Node2D
var how := {}
var big := 1.0
var tyres := []
var now := 0.0
var gas := 0.7  # how far down the throttle is
# what is heard of it: the car's own engine (drift.gd ENGINES), up in its revs, and its tyres
var g: Node  # the drive
var layers: Array = []  # [player, rpm it was recorded at]
var squeal: AudioStreamPlayer
var loud := 0.0
var front := Vector2.ZERO  # the middle of its front axle, which holds: the tail swings round it
var pose := Transform2D.IDENTITY  # how the car stands at this moment, from its place on the page


## For car `car_id` of the drive `g`.
func put(drive: Node, car_id: String) -> void:
	if car_id == id:
		return
	g = drive
	id = car_id
	_load_voice()
	if trail != null:
		trail.queue_free()
		trail = null
	if id == "":
		return
	var fx := String(g.CARS[id].get("fx", ""))
	if not TRAILS.has(fx):
		return
	how = SHOWN.get(fx, USUAL)
	var long: float = g.Vehicles.handling(id)["CAR_LEN"]
	big = LONG / long * float(how["big"])
	var spec: Dictionary = g.Vehicles.SPECS[id]
	var out: Vector3 = g.Vehicles.EXHAUST[id]
	var back := Vector2(float(spec["ra"]), float(spec["tr"])) if fx in ["mud", "slick"] else Vector2(out.x, out.z)
	tyres = []
	for e: float in [1.0, -1.0]:
		var v := Vector2(back.x, back.y * e).rotated(ANGLE) * long / float(spec["len"]) / float(how["big"])
		tyres.append(Vector2(v.x, v.y * float(g.SHEET_TILT_COS)))
	front = Vector2.from_angle(ANGLE) * float(spec["fa"]) * LONG / float(spec["len"])
	front.y *= float(g.SHEET_TILT_COS)
	trail = TRAILS[fx].new()
	trail.set("g", self)
	trail.set("density", g.fx.density * float(how["much"]))
	if fx == "forge":
		trail.set("forge", true)
	trail.scale = Vector2.ONE * big
	add_child(trail)


func step(delta: float) -> void:
	if trail == null:
		return
	now += delta
	# the throttle swells and eases; the more of it, the further the tail gets away from side to side (never twice the same) and
	# the harder it pulls against the brakes
	gas = 0.7 + 0.2 * sin(now * 1.7) + 0.1 * sin(now * 4.1 + 1.0)
	var yaw := gas * (0.062 * sin(now * 5.2 + 0.9 * sin(now * 0.83)) + 0.02 * sin(now * 8.7))
	var pull := gas * (1.6 + 1.2 * sin(now * 3.1)) + 0.45 * sin(now * 71.0)
	var side := 0.5 * gas * sin(now * 57.0)  # (and it shakes)
	var along := Vector2.from_angle(ANGLE)
	pose = Transform2D(yaw, front - front.rotated(yaw) + along * pull + along.orthogonal() * side)
	var d := delta * float(how["quick"])
	pos += along * float(how["road"]) * d
	trail.position = -pos * big
	trail.call("step", d)
	var off := []
	for p: Vector2 in tyres:
		off.append(pos + pose * (p * big) / big)
	trail.call("emit", d, ANGLE + yaw, 60.0, lerpf(0.3, 0.7, gas), 60.0, off)


func _load_voice() -> void:
	for l: Array in layers:
		(l[0] as Node).queue_free()
	layers.clear()
	if squeal != null:
		squeal.queue_free()
		squeal = null
	loud = 0.0
	if id == "":
		return
	for r: int in g.ENGINES[id].get("rpm", []):
		if r >= 3000:  # (it is never let down lower)
			layers.append([_player(load("res://sounds/engines/%s/on_%d.wav" % [id, r])), float(r)])
	squeal = _player(g.squeal.stream)


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	return p


## Called every frame, on the screen or not: how loud it should be (0..1). It swells and eases with the throttle; unheard, nothing plays.
func sound(delta: float, want: float) -> void:
	if not Game.sound_on:
		want = 0.0
	loud = move_toward(loud, want, delta * 2.2)
	if layers.is_empty():
		return
	var top: float = layers[-1][1]
	var er := top * (lerpf(0.56, 0.93, clampf((gas - 0.4) / 0.6, 0.0, 1.0)) + 0.012 * sin(now * 23.0))  # (the tyres let go and bite: it flutters)
	for k in layers.size():
		var base: float = layers[k][1]
		var w := 1.0
		if er < base and k > 0:
			w = clampf((er - float(layers[k - 1][1])) / (base - float(layers[k - 1][1])), 0.0, 1.0)
		elif er > base and k < layers.size() - 1:
			w = clampf((float(layers[k + 1][1]) - er) / (float(layers[k + 1][1]) - base), 0.0, 1.0)
		_tone(layers[k][0], loud * sqrt(w) * lerpf(0.65, 1.0, gas), ENGINE_DB, er / base)
	_tone(squeal, loud * smoothstep(0.35, 0.95, gas), TYRES_DB, 0.86 + 0.2 * gas + 0.02 * sin(now * 5.2))


func _tone(p: AudioStreamPlayer, vol: float, db: float, pitch: float) -> void:
	if vol < 0.003:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(vol) + db
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	if not p.playing:
		p.play(randf() * p.stream.get_length())
