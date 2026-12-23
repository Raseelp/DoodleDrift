extends Node
## How much longer a lap takes each car on a soaked road, for driver.gd WET: its rival driver goes round by itself, as quick as it can, dry and
## then soaked. Needs a save folder of its own (APPDATA, with "ddt" in its name).
##   MAP=city godot --headless --audio-driver Dummy --path . res://tools/wet_laps.tscn

const MAPS := {"city": "city_map", "mall": "mall_map", "airport": "air_map"}
const Driver = preload("res://scripts/driver.gd")
const Vehicles = preload("res://scripts/vehicles.gd")


func _ready() -> void:
	if not "ddt" in OS.get_user_data_dir():
		print("WET needs a save folder of its own")
		get_tree().quit()
		return
	var map := OS.get_environment("MAP")
	var c: Node = load("res://scripts/%s.gd" % MAPS[map]).new()
	c.event = map
	await get_tree().process_frame
	add_child(c)
	c.set_process(false)
	var out := []
	for id: String in Vehicles.ORDER:
		var hd: Dictionary = Vehicles.handling(id).duplicate(true)
		for k in ["SPEED", "STRONG_PULL", "ACCEL", "SCRUB", "FLOOR", "FLOW_TURN"]:
			hd[k] = float(hd[k]) * c.PACE
		var at := Driver.new()
		at.setup(hd, map, id, c.city.way)
		at.soak(0.0)
		var took := []
		var wide := []
		for wet: float in [0.0, 1.0]:
			at.wet = wet
			at.start(c.city.way[0] + Vector2(0, 240), -PI * 0.5)
			var t := 0.0
			var was := -1.0  # when the first lap was over: the second is timed, off a flying start
			var most := 0.0
			while t < 400.0:
				at.step(1.0 / 60.0)
				t += 1.0 / 60.0
				most = maxf(most, absf(at.wide()))
				if was < 0.0 and at.come() >= c.city.way.size():
					was = t
				elif at.come() >= c.city.way.size() * 2:
					break
			took.append(t - was)
			wide.append(most)
		print("WET %s %s dry %.2f wet %.2f, furthest from the middle %.0f and %.0f px" % [map, id, took[0], took[1], wide[0], wide[1]])
		out.append("\"%s\": %.3f" % [id, took[1] / took[0]])
	print("WET \"%s\": {%s}," % [map, ", ".join(out)])
	get_tree().quit()
