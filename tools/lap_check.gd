extends Node
## Beside the racing-line bot (racing_line.gd), in the real game: writes down what stands near a map's lap, for the bot to
## keep clear of, and drives a line the bot made, by its holds alone, to see that the game's car does the same. Run it with
## a save folder of its own (APPDATA set to a folder with "lapcheck" in its name): it writes a save.
##   godot --headless --fixed-fps 60 --path . res://tools/lap_check.tscn -- things city out.json
##   godot --headless --fixed-fps 60 --path . res://tools/lap_check.tscn -- drive city line.json [pictures folder]

const MAPS := {"city": "city_map", "mall": "mall_map", "airport": "air_map", "winter": "winter_map"}
var a: PackedStringArray
var c: Node  # the map
var d := {}  # the line
var k := -1
var off := 0.0
var off_at := 0
var gone := 0
var walls := 0
var wall := -9.0
var lap := 0.0


func _ready() -> void:
	a = OS.get_cmdline_user_args()
	if not "lapcheck" in OS.get_user_data_dir():
		print("CHECK needs a save folder of its own")
		get_tree().quit()
		return
	var cfg := ConfigFile.new()
	cfg.set_value("garage", "starter", "datsun")
	if a[0] == "drive":
		d = JSON.parse_string(FileAccess.get_file_as_string(a[2]))
		cfg.set_value("dev", "car", d["car"])
		cfg.set_value("dev", "unlock_all", true)
	cfg.save("user://drift.cfg")
	c = load("res://scripts/%s.gd" % MAPS[a[1]]).new()
	c.event = a[1]
	add_child(c)


func _process(_delta: float) -> void:
	if c == null or c.get("city") == null or c._laying() or c.ready_t < 0.5 and k < 0:
		return
	if a[0] == "things":
		_things()
		return
	# the map's own clock, moved on by hand: even steps (the holds are timed to them, and a slow frame of the test isn't one
	# of the game's), and several a frame when there are no pictures to take
	c.set_process(false)
	for q in (1 if a.size() > 3 else 12):
		if is_processing():
			_step()
			c._process(1.0 / 60.0)


func _step() -> void:
	if k < 0:
		k = 0
		if a.size() > 3:
			_line()
		c._go()
		c.hold_lock = false
		c.first = false
	else:
		var q: Array = d["path"][k - 1]
		var e: float = c.pos.distance_to(Vector2(q[0], q[1]))
		if e > off:
			off = e
			off_at = k
		if c.wall_hit != wall:
			wall = c.wall_hit
			walls += 1
		if c.roadside.sent.size() > gone:
			gone = c.roadside.sent.size()
			if gone < 4:
				print("CHECK %s knocks over %s at %s" % [d["car"], c.roadside.sent[-1]["jb"].slice(0, 1), c.pos])
		if lap == 0.0 and c.final_t > 0.0:
			lap = c.final_t
	if k >= int(d["cross"][-1]) or c.state != "play":
		print("CHECK %s lap %.2f s in the game, %.2f s by the bot; at most %.2f px apart (frame %d of %d); walls %d, knocked over %d; %s" % [d["car"], lap, d["laps"][0], off, off_at, k, walls, gone, c.state])
		get_tree().quit()
		set_process(false)
		return
	var side := int(d["sides"][k / int(d["hold"])])
	c.touches = {} if side == 0 else {0: c.view.x * (0.25 if side < 0 else 0.75)}
	if a.size() > 3 and k % 400 == 300:
		_picture(k)
	k += 1


func _things() -> void:
	set_process(false)
	var out := []
	var seen := {}
	for sq: Array in c.roadside.squares.values():
		for it: Dictionary in sq:
			var foot: PackedVector2Array = it["foot"]
			var near := false
			for q in foot:
				near = near or c.city.off_lap(q) < 260.0
			var mid := (foot[0] + foot[foot.size() / 2]) * 0.5
			if (near or c.city.off_lap(mid) < 260.0) and not seen.has(str(foot)):
				seen[str(foot)] = true
				out.append(Array(foot).map(func(v: Vector2) -> Array: return [snappedf(v.x, 0.1), snappedf(v.y, 0.1)]))
	var plan := Array(c.city.blocks).map(func(b: PackedVector2Array) -> Array: return Array(b).map(func(v: Vector2) -> Array: return [roundf(v.x), roundf(v.y)]))
	var f := FileAccess.open(a[2], FileAccess.WRITE)
	f.store_string(JSON.stringify({"things": out, "blocks": plan}))
	print("CHECK %d things stand near the lap" % out.size())
	get_tree().quit()


## The line laid on the road, for the pictures.
func _line() -> void:
	var ln := Line2D.new()
	var pts := PackedVector2Array()
	for i in range(int(d["cross"][-2]), int(d["cross"][-1]), 4):
		pts.append(Vector2(d["path"][i][0], d["path"][i][1]))
	ln.points = pts
	ln.width = 9.0
	ln.default_color = Color(0.86, 0.12, 0.1, 0.85)
	ln.joint_mode = Line2D.LINE_JOINT_ROUND
	c.world.add_child(ln)
	c.world.move_child(ln, c.marks_layer.get_index() + 1)


func _picture(n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%05d.png" % [a[3], n])
