extends RefCounted
## The weather of the checkpoint rush: what the sky does, hour by hour (night.gd shows it). A run begins in a dry day, then a dry
## night, then it rains by day, then in the night; after that it is never the same twice: showers, hard rain, thunder, mist.

const Night = preload("res://scripts/night.gd")
const A_STRETCH := 2.3  # hours a stretch takes: each of the four comes with a stretch of its own
## What can come once the four have been: how often, how hard it rains, how misty it is, whether it thunders.
const KINDS := [[0.28, 0.45, 0.0, false], [0.27, 0.75, 0.0, false], [0.28, 1.0, 0.0, true], [0.17, 0.0, 1.0, false]]
## What a soaked road does to the car, as winter_land.gd GRIP: [how hard it turns in a drift, degrees the tail hangs out further,
## how soon it settles, how much speed a drift costs, top speed].
const SOAKED := [0.94, 5.0, 0.86, 0.82, 1.0]
const DRINKS := 0.05  # less petrol used on a soaked road (a drive on it takes that much longer)

var g: Node  # rush.gd
var r := RandomNumberGenerator.new()
var todo: Array = []  # {a, b: the hours it lasts, rain, mist, storm}
var dry := {}  # the car's own numbers on a dry road
var flash := 0.0
var spare := Vector2(-1.0, -1.0)  # hours in which it is not to rain (keep_dry)
var lit := -9.0  # s: when the last lightning was,
var next := 4.0  # s until the next one
var rolls: Array = []  # [s until it is heard, how far off]
var speaker: AudioStreamPlayer
var storm := false
var claps: Array = []  # the thunder's sounds, near to far: read from the disk as one was heard, the drive stopped for it


func setup(game: Node, hour: float) -> void:
	g = game
	r.randomize()
	dry = (g.hd as Dictionary).duplicate(true)
	g.hd = dry.duplicate(true)
	speaker = AudioStreamPlayer.new()
	speaker.max_polyphony = 3
	g.add_child(speaker)
	if g.WITH["thunder"]:
		for k in 4:
			claps.append(load("res://sounds/rush/thunder_%d.ogg" % (k + 1)))
	if r.randf() < 0.5:  # (the first cold morning)
		_add(5.1, 1.3, 0.0, r.randf_range(0.6, 1.0), false)
	_add(Night.ROUND + r.randf_range(0.1, 0.6), r.randf_range(1.3, 1.7), r.randf_range(0.65, 0.85), 0.0, false)
	_add(Night.ROUND + r.randf_range(3.2, 3.7), r.randf_range(1.2, 1.6), r.randf_range(0.75, 1.0), 0.0, r.randf() < 0.5)
	while float(todo[0]["b"]) < hour:
		todo.pop_front()


func _add(a: float, long: float, rain: float, mist: float, thunder: bool) -> void:
	todo.append({"a": a, "b": a + long, "rain": rain, "mist": mist, "storm": thunder})


## No rain from hour a to b: what was to come then comes after it. False when it has begun already and goes on till then.
func keep_dry(a: float, b: float) -> bool:
	for w: Dictionary in todo:
		if float(w["rain"]) > 0.0 and float(w["a"]) < b and float(w["b"]) > a and float(w["a"]) < g.night.hour + 0.5:
			return false
	var later := 0.0
	for w: Dictionary in todo:  # (all that follows as well: they come one after the other)
		if later == 0.0 and float(w["rain"]) > 0.0 and float(w["a"]) < b and float(w["b"]) > a:
			later = b + 0.3 - float(w["a"])
		w["a"] += later
		w["b"] += later
	spare = Vector2(a, b)
	return true


func step(delta: float) -> void:
	var night: Night = g.night
	var h := night.hour
	while not todo.is_empty() and float(todo[0]["b"]) < h:
		todo.pop_front()
	while todo.size() < 2:
		var at := r.randf()
		for k: Array in KINDS:
			at -= k[0]
			if at <= 0.0 or k == KINDS[-1]:
				var from: float = maxf(h, float(todo[-1]["b"]) if not todo.is_empty() else h) + r.randf_range(0.4, 2.8)
				if float(k[1]) > 0.0 and from < spare.y and from + 2.4 > spare.x:
					from = spare.y + 0.3
				_add(from, r.randf_range(0.8, 2.3), k[1] * r.randf_range(0.85, 1.0), k[2] * r.randf_range(0.6, 1.0), k[3])
				break
	var w: Dictionary = todo[0]
	var a := smoothstep(w["a"], float(w["a"]) + 0.35, h) * (1.0 - smoothstep(float(w["b"]) - 0.35, w["b"], h))
	night.rain = float(w["rain"]) * a
	night.mist = float(w["mist"]) * a
	storm = w["storm"] and a > 0.5 and g.WITH["thunder"]
	if g.WITH["thunder"]:
		_thunder(delta)
	if g.WITH["slippery"]:
		slip(g.hd, dry)


## The car's numbers `hd` on the road as wet as it is now, from its dry ones.
func slip(hd: Dictionary, from: Dictionary) -> void:
	var wet: float = g.night.wet
	hd["FLOW_TURN"] = float(from["FLOW_TURN"]) * lerpf(1.0, SOAKED[0], wet)
	for j in 2:
		hd["FLOW_ANGLE"][j] = float(from["FLOW_ANGLE"][j]) + SOAKED[1] * wet
	hd["DAMP"] = float(from["DAMP"]) * lerpf(1.0, SOAKED[2], wet)
	hd["SCRUB"] = float(from["SCRUB"]) * lerpf(1.0, SOAKED[3], wet)


func drinks() -> float:
	return 1.0 - DRINKS * float(g.night.wet) if g.WITH["slippery"] else 1.0


## Lightning: the whole page pales once, softly (never a flicker), and the thunder comes after it.
func _thunder(delta: float) -> void:
	next -= delta
	if storm and next <= 0.0:
		next = r.randf_range(7.0, 16.0)
		lit = g.clock
		var far := r.randf()
		rolls.append([lerpf(0.5, 2.2, far), far])
	var t: float = g.clock - lit
	flash = smoothstep(0.0, 0.07, t) * exp(-maxf(0.0, t - 0.07) * 4.5) if t < 1.6 else 0.0
	g.night.flash = flash
	for k in range(rolls.size() - 1, -1, -1):
		rolls[k][0] -= delta
		if rolls[k][0] > 0.0:
			continue
		var far: float = rolls[k][1]
		rolls.remove_at(k)
		if Game.sound_on:
			speaker.stream = claps[int(far * 3.99)]
			speaker.volume_db = lerpf(-3.0, -10.0, far)
			speaker.play()
		if far < 0.3 and g.state == "play":
			Game.vibrate(25)
