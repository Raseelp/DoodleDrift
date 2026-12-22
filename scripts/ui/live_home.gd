extends SubViewport
## The home page's picture, live (instead of the film): the city with a rival driving its lap by itself, drawn by the game
## at the phone's own size, silent and with nothing written over it. front.gd shows `tex()` in the road and the opening
## shows it in its letters. Until the map is drawn (and if it can't be made) they show the still picture.
## Switch: front.gd LIVE.

const MAP := "city"
const BUDGET := 26000  # microseconds of building a frame, as behind a map's loading cover (the opening's letters wait for it)
var g: Node  # the map (city_map.gd), its own scene in here
var on := false  # it is driving and can be shown
var bus := -1


func _init() -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	transparent_bg = false
	handle_input_locally = false
	gui_disable_input = true
	audio_listener_enable_2d = false


func start(view_size: Vector2, car: String) -> void:
	size = Vector2i(view_size)
	# (everything it plays goes to a bus of its own, kept silent)
	bus = AudioServer.get_bus_index("Live")
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "Live")
		AudioServer.set_bus_mute(bus, true)
	get_tree().node_added.connect(_quiet)
	var s: GDScript = load("res://scripts/city_map.gd")
	g = s.new()
	g.set("event", MAP)
	add_child(g)
	g.call("_watch", car if g.get("CARS").has(car) else "s14")
	(g.get("city") as Object).set("budget", BUDGET)
	(g.get("street") as Object).set("one_a_frame", true)
	g.set("home_view", true)


func _quiet(n: Node) -> void:
	if (n is AudioStreamPlayer or n is AudioStreamPlayer2D) and is_ancestor_of(n):
		n.set("bus", "Live")


func _process(_d: float) -> void:
	if g == null or not is_instance_valid(g):
		return
	if not on and String(g.get("state")) == "ready" and not g.call("_laying_now") and float(g.get("ready_t")) > 0.2:
		g.call("_go")
	if not on and String(g.get("state")) == "play":
		on = true
		(g.get("pause_btn") as Control).visible = false


## Shown (true) or not: while not, it neither drives nor draws.
func run(yes: bool) -> void:
	if g == null:
		return
	g.process_mode = Node.PROCESS_MODE_INHERIT if yes else Node.PROCESS_MODE_DISABLED
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if yes else SubViewport.UPDATE_DISABLED


## 0..1: how far it is from being shown (the opening's fill waits for it).
func progress() -> float:
	if on:
		return 1.0
	if g == null or g.get("city") == null:
		return 0.0
	return minf(0.98, float(g.call("_laid")) / 0.9 * 0.95)


func tex() -> Texture2D:
	return get_texture() if on else null


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_quiet):
		get_tree().node_added.disconnect(_quiet)
