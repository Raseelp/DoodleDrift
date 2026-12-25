extends Node
const FpsMeter = preload("res://scripts/ui/fps_meter.gd")
## Starts Doodle Drift: home is the start line of a fresh page (drift.gd with start_home), and a run goes
## straight on from there. "Drive again" starts a new run directly.

## (the game itself is loaded once the loading page is up, not before this starts: preloaded here it, and all it
## loads, came in before anything could be drawn, a blank screen for seconds on a phone's first start)
var Drift: GDScript
var Garage: GDScript

var current: Node

const EARLY := false  # the map picked on the map page is built behind it, hidden, so "drive" goes straight in (prepare)
var pre: Node  # that map, being built (or built) while the map page is up; null: none
var pre_event := ""
var pre_car := ""
var pre_hid: Array = []  # its layers kept hidden until it is driven


func _ready() -> void:
	if FileAccess.file_exists("user://bench.cfg"):  # dev: a benchmark run (scripts/bench.gd); only with that file
		var b: Node = load("res://scripts/bench.gd").new()
		b.main = self
		add_child(b)
		return
	var top := CanvasLayer.new()  # the test switches' "fps meter", over every page (ui/fps_meter.gd)
	top.layer = 128
	add_child(top)
	var cf := ConfigFile.new()
	cf.load("user://drift.cfg")
	FpsMeter.on = bool(cf.get_value("dev", "fps", false))
	preload("res://scripts/perf_drive.gd").on = bool(cf.get_value("dev", "autodrive", false))
	var sharp := preload("res://scripts/graphics.gd").new()
	sharp.main = self
	add_child(sharp)
	top.add_child(FpsMeter.new())
	# the loading page first, drawn before anything heavy starts (the page and the cars behind it)
	var cover := CanvasLayer.new()
	cover.layer = 120
	add_child(cover)
	var page := Loading.new()
	page.main = self
	cover.add_child(page)
	await get_tree().process_frame
	await get_tree().process_frame
	# the game read a few pieces a frame (start_pieces.gd), so the page's dots keep pulsing; read all at once it was
	# 4 s of a still screen on a phone. (Only the scripts that need each other still come in one go.)
	var budget := Time.get_ticks_usec()
	var keep: Array = []  # (held until the game is made: a picture let go here was freed, and read again by its script)
	for path: String in load("res://scripts/start_pieces.gd").LIST:
		if ResourceLoader.exists(path):
			keep.append(load(path))
		if Time.get_ticks_usec() - budget > 12000:
			await get_tree().process_frame
			budget = Time.get_ticks_usec()
	show_home()


func show_home() -> void:
	if AT_ONCE and current != null:
		var from: String = String(current._lines()) if current.has_method("_lines") else String(current.event).get_slice("_", 0) if current.get("event") != null else ""
		_with_page(from if from != "" else "endless", [], start_run.bind(true))
		return
	start_run(true)


const AT_ONCE := true  # a button that loads shows the loading page at once (ui/go_page.gd); false: its page stands still until all is made
var busy := false  # something is being loaded behind it: no other button counts


## The loading page now; then, behind it, `pieces` are read and `then` makes the new scene. `lap`: a map whose own loading page goes on from it.
func _with_page(what: String, pieces: Array, then: Callable, lap := false) -> void:
	if busy:
		return
	busy = true
	var layer := CanvasLayer.new()
	layer.layer = 110
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var page: Control = load("res://scripts/ui/go_page.gd").new()
	page.what = what
	page.whole = pieces.is_empty()
	if lap:
		page.most = 0.12
	layer.add_child(page)
	add_child(layer)
	if current != null:
		current.process_mode = Node.PROCESS_MODE_DISABLED  # (it goes: nothing in it runs on, or can be tapped)
	await get_tree().process_frame
	await get_tree().process_frame  # (it is on the screen)
	var keep: Array = await page.read(pieces)
	if lap:
		(load("res://scripts/ui/map_load.gd") as GDScript).set("on_from", [page.fill, page.page.dots_t])
	then.call()
	for k in 3:  # (made, and drawn once)
		await get_tree().process_frame
	keep.clear()
	busy = false
	if lap:
		layer.queue_free()
		return
	if current.get("plan") != null and current.get("cover") is ColorRect:  # (rush.gd: its own paper isn't needed over it)
		current.cover.color.a = 0.0
	page.leave()


func start_run(home := false) -> void:
	if Drift == null:
		Drift = load("res://scripts/drift.gd")
		Garage = load("res://scripts/garage.gd")
	var s: Node = Drift.new()
	s.start_home = home
	s.home_requested.connect(show_home)
	s.again_requested.connect(_again)
	s.map_requested.connect(start_map)
	_swap(s)


## A map driven against the clock: the city, the parking lot, the airport or the village in winter. Its retries start themselves; home comes back to the pit.
func start_map(event: String, again := false) -> void:
	var kind := event.get_slice("_", 0)
	if AT_ONCE and not EARLY and not again and current != null:
		_with_page(kind, load("res://scripts/start_pieces.gd").MAPS.get(kind, []), _make_map.bind(event, false), kind not in ["rush", "chase", "getaway"])
		return
	_make_map(event, again)


func _make_map(event: String, again: bool) -> void:
	if pre != null and pre_event == event and not again and String(pre.get("car_id")) == _saved_car():
		_take_prepared()
		return
	drop_prepared()
	var s: Node = load("res://scripts/%s.gd" % {"mall": "mall_map", "airport": "air_map", "winter": "winter_map", "rush": "rush", "chase": "chase", "getaway": "getaway"}.get(event.get_slice("_", 0), "city_map")).new()
	s.event = event
	s.home_requested.connect(show_home)
	s.map_requested.connect(start_map)  # (a win's button goes straight into the race it opened)
	if event in ["rush", "chase", "getaway"]:  # (a new road each time: a new scene)
		s.again = again
		s.again_requested.connect(_again.bind(event))
	_swap(s)


## Drive again (after a crash, or "start over"): the screen as it is now is kept as a picture, the new run
## is laid under it straight away, and the picture is rubbed out from the top right down to the bottom in
## zigzag strokes, uncovering the new page.
func _again(event := "") -> void:
	if turning or busy:
		return
	if AT_ONCE and event == "" and current.get("start_home") == true:  # (just drive, from the menu)
		_with_page("endless", [], start_run.bind(false))
		return
	turning = true
	var shot := ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var wipe := EraseWipe.new()
	wipe.shot = shot
	wipe.finished = func():
		layer.queue_free()
		turning = false
	layer.add_child(wipe)
	if AT_ONCE:  # (the tap is answered on the next frame: the page goes darker, with the loading page's dots, until the new run is laid)
		wipe.waits = true
		busy = true
		current.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().process_frame
		await get_tree().process_frame
		wipe.waits = false
		busy = false
	if event != "":
		start_map(event, true)
	else:
		start_run(false)


var turning := false


## The old screen (a picture) rubbed out the way a hand rubs a page clean: six strokes from the top right,
## right to left then back, each a little lower, bowing down in the middle the way an arm swings. Each
## stroke picks up speed, slows into the turn and pauses there a moment before the next. The cleared swath
## has a round leading end and a ragged edge, with a faint grey smudge just behind it that is gone a moment
## later. Real time, so it runs the same whatever the game's time scale.
class EraseWipe extends Control:
	const TIME := 1.0
	const ROWS := 6.0
	const WAIT := 0.15  # a beat before the first stroke (the new run draws its first frame under the picture)
	var shot: Texture2D
	var finished: Callable
	var t := 0.0
	var waits := false  # the new run isn't being laid yet
	var dots_t := 0.0
	var veil: Node2D
	var last_us := 0
	var mat: ShaderMaterial
	static var _shader: Shader

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_IGNORE  # the hold carries on into the new run
		size = get_viewport_rect().size
		last_us = Time.get_ticks_usec()
		if _shader == null:
			_shader = Shader.new()
			_shader.code = """
shader_type canvas_item;
uniform float prog = 0.0;
uniform float rows = 6.0;
uniform float aspect = 0.5;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float s = prog * rows;
	float r = min(floor(s), rows - 1.0);
	float local = s >= rows ? 1.0 : fract(s);
	float f = smoothstep(0.0, 0.85, local);  // speeds up, slows into the turn, rests there a moment
	bool even = mod(r, 2.0) < 0.5;
	float hx = even ? 1.0 - f : f;  // even strokes go right to left, odd ones back
	hx = mix(-0.12, 1.12, hx);  // each stroke runs off both edges of the page
	// the swath: bowed down in the middle like an arm's swing, running a little downhill, edges ragged
	float bow = sin(clamp(UV.x, 0.0, 1.0) * 3.14159) * 0.18;
	float hill = (even ? 1.0 - UV.x : UV.x) * 0.2;
	float rag = (noise(UV * vec2(7.0, 3.0)) - 0.5) * 0.35 + (noise(UV * vec2(70.0, 45.0)) - 0.5) * 0.12;
	float py = UV.y * rows - bow + hill + rag - 0.05;
	float pr = floor(py);
	float erased = 0.0;
	float fresh = 0.0;
	if (pr < r || s >= rows) {
		erased = 1.0;
	} else if (pr == r) {
		float along = (even ? UV.x - hx : hx - UV.x) * aspect * rows;  // behind the leading end, in rows
		float dy = fract(py) - 0.5;
		float tip = length(vec2(min(along, 0.0), dy));  // the leading end is round
		float rim = 0.5 + (noise(UV * vec2(40.0, 40.0)) - 0.5) * 0.12;
		erased = along > 0.0 ? 1.0 : 1.0 - smoothstep(rim - 0.04, rim + 0.04, tip);
		fresh = (1.0 - smoothstep(0.0, 0.8, max(along, 0.0))) * erased;
	}
	// just rubbed: a faint graphite smudge left for a moment behind the leading end
	vec4 smudge = vec4(0.5, 0.5, 0.53, 0.15 * fresh);
	COLOR = vec4(mix(c.rgb, smudge.rgb, erased), mix(c.a, smudge.a, erased));
}
"""
		mat = ShaderMaterial.new()
		mat.shader = _shader
		mat.set_shader_parameter("rows", ROWS)
		mat.set_shader_parameter("aspect", size.x / size.y)
		var pic := TextureRect.new()
		pic.texture = shot
		pic.size = size
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.material = mat
		add_child(pic)
		if AT_ONCE:
			veil = Node2D.new()
			veil.draw.connect(_veil)
			add_child(veil)

	func _veil() -> void:
		veil.draw_rect(Rect2(Vector2.ZERO, size), Color(Lino.INK, 0.45))
		var k := size.x / 720.0
		for i in 3:
			var p := 0.5 + 0.5 * sin(dots_t * TAU * 0.8 - i * 0.9)
			veil.draw_circle(size * 0.5 + Vector2((i - 1) * 44.0 * k, 0), (8.0 + 3.0 * p) * k, Color(Lino.PAPER, 0.4 + 0.6 * p), true, -1.0, true)

	func _process(_d: float) -> void:
		var now := Time.get_ticks_usec()
		var dt := minf(0.05, (now - last_us) / 1000000.0)
		last_us = now
		if veil != null:
			dots_t += dt
			veil.queue_redraw()
			veil.modulate.a = 1.0 - smoothstep(0.0, WAIT, t)
		if waits:
			return
		t += dt
		mat.set_shader_parameter("prog", clampf((t - WAIT) / TIME, 0.0, 1.0))
		if t >= WAIT + TIME + 0.05:
			finished.call()


func _swap(n: Node) -> void:
	drop_prepared()
	get_tree().paused = false
	if current != null:
		current.queue_free()
	current = n
	add_child.call_deferred(n)


## The first start: the paper with the title and a pencil line filling as the cars are made ready behind it
## (garage.gd), then it fades away. Taps don't reach the page under it until then.
class Loading extends Control:
	var main: Node
	var t := 0.0
	var shown := 0.0  # the line, eased towards how far it has got
	var going := -1.0  # fading out since
	# the redesign's opening (front.gd ON, INTRO and SLIDES all on). Not read from front.gd: naming it here made the
	# engine read the whole game, and its pictures, before it could show this page (4 s of the phone's icon screen)
	const NEW_START := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		# (sized from the screen itself: on a phone a full-rect anchor isn't laid out yet on its first frames, so it
		# was 0 x 0 and drew nothing)
		size = get_viewport_rect().size
		get_viewport().size_changed.connect(func() -> void: size = get_viewport_rect().size)
		if NEW_START:  # (the opening's letters at once, with this start's map in pencil, while the game is made behind them)
			var intro_s: GDScript = load("res://scripts/ui/intro.gd")
			intro_s.boot_map = intro_s.next_map()
			var still: Control = intro_s.new()
			add_child(still)
			still.setup(null, null, load("res://art/ui/home/p_%s.webp" % intro_s.MAPS[intro_s.boot_map]), size)

	func _process(delta: float) -> void:
		t += delta
		var gr: RefCounted = null
		var d: Node = main.current
		if d != null and is_instance_valid(d) and d.get("start_page") != null:
			gr = d.start_page.garage
		var gs: GDScript = main.Garage
		var got := 0.0
		if gs != null and gs.started:
			got = gs.boot_progress(gr)
		shown = move_toward(shown, got, delta * 1.5)
		if NEW_START and going < 0.0 and d != null and is_instance_valid(d) and d.get("front") != null and d.front != null and d.front.intro != null:
			get_parent().queue_free()  # (the opening is up: it shows the loading in its own letters)
			return
		if going < 0.0 and gs != null and gs.started and not gs.booting and shown >= 0.999 or going < 0.0 and t > 40.0:
			going = 0.0
		if going >= 0.0:
			going += delta
			modulate.a = 1.0 - smoothstep(0.0, 0.45, going)
			if going > 0.45:
				get_parent().queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		var v := get_viewport_rect().size
		if NEW_START:
			draw_rect(Rect2(Vector2.ZERO, v), Lino.INK)  # (the opening's first frame: no old title or pencil line)
			return
		draw_rect(Rect2(Vector2.ZERO, v), Color(0.97, 0.965, 0.95))
		var font: Font = Game.title_font
		var fs := maxi(16, int(v.x / 11.0))
		var tw := font.get_string_size("Doodle Drift", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((v.x - tw) * 0.5, v.y * 0.45), "Doodle Drift", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.2, 0.2, 0.24))
		# a pencil line drawn across, as far as it has got
		var a := Vector2(v.x * 0.25, v.y * 0.52)
		var b := Vector2(v.x * 0.75, v.y * 0.52)
		draw_line(a, b, Color(0.2, 0.2, 0.24, 0.12), 3.0)
		var end := a.lerp(b, shown)
		var pts := PackedVector2Array()
		for i in 25:
			var p := a.lerp(end, i / 24.0)
			pts.append(p + Vector2(0, sin(i * 1.7) * 0.8))
		if shown > 0.01:
			draw_polyline(pts, Color(0.2, 0.2, 0.24, 0.85), 3.0, true)



# ---------------------------------------------------------------- the map built ahead (EARLY)

## The map page asks for the map that would be driven now: it is built hidden behind the page (silent, no touches),
## so that "drive" shows it at once instead of its loading page. A different choice throws the last one away.
func prepare(event: String, car: String) -> void:
	if not EARLY or current == null or event in ["", "endless", "rush", "chase", "getaway"]:  # (rush: a new road each time, as it was)
		return
	if pre != null and pre_event == event and pre_car == car:
		return
	drop_prepared()
	if AudioServer.get_bus_index("Early") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Early")
		AudioServer.set_bus_mute(AudioServer.bus_count - 1, true)
	var s: Node = load("res://scripts/%s.gd" % {"mall": "mall_map", "airport": "air_map", "winter": "winter_map"}.get(event.get_slice("_", 0), "city_map")).new()
	s.event = event
	s.home_requested.connect(show_home)
	s.map_requested.connect(start_map)
	pre = s
	pre_event = event
	pre_car = car
	(s as CanvasItem).visible = false
	s.set_process_unhandled_input(false)
	get_tree().node_added.connect(_pre_added)
	add_child(s)
	move_child(s, 0)  # (under the page)
	_keep_eyes(current)  # (its camera and ears took over in its _ready: back to the page's)


## What comes into the map being built: its layers hidden, its sounds sent to a silent bus.
func _pre_added(n: Node) -> void:
	if pre == null or not (n == pre or pre.is_ancestor_of(n)):
		return
	if n is CanvasLayer and (n as CanvasLayer).visible:
		(n as CanvasLayer).visible = false
		pre_hid.append(n)
	elif n is AudioStreamPlayer or n is AudioStreamPlayer2D:
		n.set_meta("early_bus", n.get("bus"))
		n.set("bus", "Early")
	if n != pre and n.has_method("_unhandled_input"):
		n.set_process_unhandled_input(false)


func _keep_eyes(of: Node) -> void:
	if of == null or not is_instance_valid(of):
		return
	var c: Variant = of.get("cam")
	if c is Camera2D and (c as Camera2D).is_inside_tree():
		(c as Camera2D).make_current()
	var e: Variant = of.get("ears")
	if e is AudioListener2D and (e as AudioListener2D).is_inside_tree():
		(e as AudioListener2D).make_current()


## Drive: the map built ahead is shown, heard and touched, and the page goes.
func _take_prepared() -> void:
	var s := pre
	pre = null
	if get_tree().node_added.is_connected(_pre_added):
		get_tree().node_added.disconnect(_pre_added)
	for l: Variant in pre_hid:
		if is_instance_valid(l):
			(l as CanvasLayer).visible = true
	pre_hid.clear()
	_wake(s)
	(s as CanvasItem).visible = true
	get_tree().paused = false
	if current != null:
		current.queue_free()
	current = s
	_keep_eyes(s)


func _wake(n: Node) -> void:
	if n.has_meta("early_bus"):
		n.set("bus", n.get_meta("early_bus"))
		n.remove_meta("early_bus")
	if n.has_method("_unhandled_input"):
		n.set_process_unhandled_input(true)
	for c in n.get_children():
		_wake(c)


func drop_prepared() -> void:
	if get_tree().node_added.is_connected(_pre_added):
		get_tree().node_added.disconnect(_pre_added)
	pre_hid.clear()
	if pre != null and is_instance_valid(pre):
		pre.queue_free()
		_keep_eyes(current)
	pre = null
	pre_event = ""


func _saved_car() -> String:
	var cfg := ConfigFile.new()
	cfg.load("user://drift.cfg")
	return String(cfg.get_value("dev", "car", (load("res://scripts/vehicles.gd") as GDScript).get("STARTER")))  # (as the map itself reads it: city_map.gd _ready)
