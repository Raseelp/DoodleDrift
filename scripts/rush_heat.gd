extends RefCounted
## A duel or a race in the checkpoint rush feels faster: other music, the view a little further back, strokes of the pen rushing past at
## the screen's edges, the wind and the engine louder. It comes on as the cars pull away and goes when it is over.

const TUNES := ["pure_raceway", "pure_raceway_last", "hyper_racing"]
const BACK := 0.87  # how near the view is then, against always
const LOUDER := 2.5  # dB the engine is
const STROKES := 26

var g: Node  # rush.gd
var k := 0.0  # 0 an ordinary drive .. 1 in the thick of it
var radio: Node
var tuned := false
var last := ""
var next := ""  # the tune the next race gets, being read in the background: read as the race began, the drive stopped for it,
var tune: AudioStream  # and held while it is on (radio.gd finds it there)
var wind: AudioStreamPlayer
var lines: Array = []  # [angle, how far out, how long, how quick]


func setup(game: Node) -> void:
	g = game
	_choose()
	if not g.WITH["wind"]:
		return
	wind = AudioStreamPlayer.new()
	wind.stream = load("res://sounds/rush/wind.ogg")
	wind.stream.loop = true
	wind.volume_db = -60.0
	g.add_child(wind)


func step(delta: float) -> void:
	var on: bool = (g.rival != null and g.rival.racing() or g.cops != null and g.cops.racing()) and g.state in ["play", "rest"]
	k = move_toward(k, 1.0 if on else 0.0, delta / (1.2 if on else 0.9))
	if on != tuned and g.WITH["race_music"]:
		tuned = on
		radio = g.get_tree().root.get_node_or_null("Radio")
		if radio != null:
			if on:
				last = next
				tune = _chosen()
				radio.instead("res://music/%s.ogg" % last)
			else:
				radio.as_before()
				_choose()
	var fast: float = k * smoothstep(0.35, 0.95, g.speed / float(g.hd["SPEED"]))
	if wind != null:
		if fast > 0.02 and Game.sound_on:
			if not wind.playing:
				wind.play(randf() * 8.0)
			wind.volume_db = linear_to_db(fast) - 13.0
			wind.pitch_scale = lerpf(0.9, 1.2, fast)
		elif wind.playing:
			wind.stop()
	if not g.WITH["strokes"]:
		return
	while lines.size() < STROKES and fast > 0.1:
		lines.append([randf() * TAU, randf_range(0.0, 1.0), randf_range(0.14, 0.34), randf_range(0.8, 1.5)])
	for l: Array in lines:
		l[1] += delta * float(l[3]) * lerpf(0.5, 1.5, fast)
	lines = lines.filter(func(l: Array) -> bool: return l[1] < 1.0)


func _choose() -> void:
	if g.WITH["race_music"] and next == last:
		next = TUNES.filter(func(t: String) -> bool: return t != last).pick_random()
		ResourceLoader.load_threaded_request("res://music/%s.ogg" % next)


func _chosen() -> AudioStream:
	return ResourceLoader.load_threaded_get("res://music/%s.ogg" % next)


## The music is the run's: gone with it.
func leave() -> void:
	if next != last:  # (asked for, and no race came: whatever is asked for has to be taken)
		_chosen()
		next = last
	if tuned and is_instance_valid(radio):
		radio.as_before()
	tuned = false


func zoom() -> float:
	return lerpf(1.0, BACK, smoothstep(0.0, 1.0, k)) if g.WITH["race_view"] else 1.0


func draw(n: Node2D) -> void:
	var fast: float = k * smoothstep(0.35, 0.95, g.speed / float(g.hd["SPEED"]))
	if lines.is_empty() or fast <= 0.02 or g.state != "play":
		return
	var c: Vector2 = g.view * 0.5
	var col: Color = Color(0.2, 0.2, 0.26).lerp(Color(0.85, 0.9, 1.0), g.gauge.pale)
	var pts := PackedVector2Array()  # (all of them go to the screen in one: each its own polygon was a draw call each)
	var cols := PackedColorArray()
	for l: Array in lines:
		var d := Vector2.from_angle(l[0])
		var edge := minf(c.x / maxf(absf(d.x), 0.001), c.y / maxf(absf(d.y), 0.001))  # (to the screen's edge that way)
		var r0 := edge * lerpf(0.72, 1.02, l[1])
		var r1 := r0 + edge * float(l[2])
		var a := fast * 0.62 * sin(PI * clampf(l[1], 0.0, 1.0))
		var s := d.orthogonal() * lerpf(2.2, 4.6, l[3] - 0.8)
		pts.append_array([c + d * r0, c + d * r1 + s, c + d * r1 - s])
		var one := Color(col, a)
		cols.append_array([one, one, one])
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), PackedInt32Array(range(pts.size())), pts, cols)
