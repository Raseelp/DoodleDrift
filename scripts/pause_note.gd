extends Control
## The moments the run stops, written on the paper (UI phases 2 and 3).
## Pause: time eases down to a tenth (the car keeps sliding, smoke hanging, the sound slowing like tape)
## while the frame drains to graphite grey, then freezes mid-drift with the camera leaned in a little: a
## pencil sketch of the moment. "paused" is written in the middle on softly rubbed paper, with "hold to
## continue", "start over" and "home". Holding draws the underline under "hold to continue"; once it's
## drawn, the writing fades and the moment eases back to colour and full speed the same way it went in,
## and the finger that held carries straight on steering.
## Crash: the same, slower: the spin-out plays at a third of the speed as the colour drains, then it
## freezes and the run is written up in the middle: what happened, the score underlined (NEW BEST circled
## in red), distance, best combo; "hold to drive again" (holds count after a second) turns the
## page to a fresh run; "home" with a doodled arrow.
## Runs on real time throughout, so it keeps moving while the game is slowed or stopped.

const DrawNode = preload("res://scripts/draw_node.gd")
const SLOW := 0.6  # seconds of slow motion going into a pause
const CRASH_SLOW := 1.3  # and into a crash write-up (the spin-out)
const BACK := 0.6  # coming back from a pause
const HOLD := 0.45  # holding this long draws the underline and carries on
const COVER := 0.3  # the paper coming over it all on the way to the menu
const CRASH_WAIT := 1.0  # after a crash, holds only count after this long (so a hand still down doesn't restart)
const PENCIL := Color(0.15, 0.15, 0.19, 0.92)
const RED := Color(0.74, 0.15, 0.13, 0.92)
const PAPER := Color(0.97, 0.965, 0.95)

var g: Node  # drift.gd
var kind := "pause"  # pause, crash
var info := {}  # crash: why, score, best, new_best, dist, combo
var phase := "slowing"  # slowing, frozen, resuming
var t := 0.0
var last_us := 0
var base_zoom := Vector2.ONE
var note := Vector2(340, 370)  # the note's size on screen
var note_at := Vector2.ZERO  # its top-left
var held := 0.0
var told := false  # the moments have been shown over this page
var fingers := {}  # finger index -> screen x, for handing the hold on to the steering
var words: Array = []  # [Rect2, Callable]: the words you can tap
var best_read := -1  # the best score, read once for the pause page
static var _shader: Shader
var grey: ColorRect
var grey_mat: ShaderMaterial
var ink: Node2D


## `instant`: the app is being left, so no slow motion, straight to the frozen page.
func setup(game: Node, instant: bool, what := "pause", details := {}) -> void:
	g = game
	kind = what
	info = details
	if kind != "pause":
		note = Vector2(470, 520)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = g.view
	base_zoom = g.cam.zoom
	last_us = Time.get_ticks_usec()
	# the sketch: the screen drained to graphite, only while stopped (it costs one screen pass)
	grey = ColorRect.new()
	grey.size = size
	grey.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:  # built once and kept: compiling it at the moment of pausing could stutter
		_shader = Shader.new()
		_shader.code = """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 gph = vec3(l * 0.92 + 0.07, l * 0.92 + 0.07, l * 0.92 + 0.085);
	COLOR = vec4(mix(c, gph, amount), 1.0);
}"""
	grey_mat = ShaderMaterial.new()
	grey_mat.shader = _shader
	grey.material = grey_mat
	add_child(grey)
	ink = DrawNode.new()
	ink.draw_fn = _draw_ink
	add_child(ink)
	if instant:
		_freeze()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf(0.1, (now - last_us) / 1000000.0)
	last_us = now
	t += dt
	match phase:
		"slowing":  # time, sound and colour all ease down together, and the camera leans in
			var slow := CRASH_SLOW if kind != "pause" else SLOW
			var u := smoothstep(0.0, slow, t)
			var low := 0.3 if kind != "pause" else 0.1
			Engine.time_scale = lerpf(1.0, low, smoothstep(0.0, 0.35, t) if kind != "pause" else u)
			AudioServer.playback_speed_scale = lerpf(1.0, 0.4, u)
			g.cam.zoom = base_zoom * lerpf(1.0, 1.08, u)
			_set_grey(u)
			if t >= slow:
				_freeze()
		"frozen":
			var holding := not fingers.is_empty() or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right")
			if kind != "pause" and t < CRASH_WAIT or settings != null:
				holding = false  # a hand still down from the run doesn't restart it (nor one under the settings sheet)
			held = minf(HOLD, held + dt) if holding else maxf(0.0, held - dt * 2.0)
			if held >= HOLD:
				if info.get("go", false):  # (to what it opened: the paper first)
					phase = "leaving"
					t = 0.0
				elif kind != "pause":
					phase = "done"
					g.drive_again()  # the page turns to a fresh run
				else:
					_resume()
		"leaving":
			if t >= COVER + 0.05:
				phase = "done"
				g.see_it()
		"resuming":  # the same way back: colour, time, sound and the camera ease back up together
			var u := smoothstep(0.0, BACK, t)
			Engine.time_scale = lerpf(0.1, 1.0, u)
			AudioServer.playback_speed_scale = lerpf(0.4, 1.0, u)
			g.cam.zoom = base_zoom * lerpf(1.08, 1.0, u)
			_set_grey(1.0 - u)
			if t >= BACK:
				_done()
	ink.queue_redraw()


func _freeze() -> void:
	if kind != "pause" and not told:
		told = true
		Moments.play(self, g, info.get("moments", []))  # (what the run won, over the page: moments.gd)
	if kind == "pause":
		g.keep_run()  # (whichever way it is left from here, home, start over or the app closed, nothing made so far is lost)
	phase = "frozen"
	t = 0.0
	held = 0.0
	fingers.clear()
	mouse_filter = Control.MOUSE_FILTER_STOP
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	get_tree().paused = true
	g.cam.zoom = base_zoom * 1.08
	_set_grey(1.0)
	_show_hud(false)
	note_at = (size - note) * 0.5  # always in the middle, so it's always found in the same place


## Carry on: the game runs again (slowed, easing back up), and the finger that held is handed to the
## steering so it drives straight on without lifting.
func _resume() -> void:
	_show_hud(true)
	phase = "resuming"
	t = 0.0
	get_tree().paused = false
	Engine.time_scale = 0.1
	AudioServer.playback_speed_scale = 0.4
	for id in fingers:
		g.touches[id] = fingers[id]
	g.hold_lock = false  # this hold steers, even if the hold that started the run was never let go
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # from now on touches go to the game as usual


## The driving numbers go while the page is up (the drawings show the stopped game clean); a pause gives them back.
func _show_hud(on: bool) -> void:
	var h: Variant = g.get("hud")
	if h is CanvasItem and is_instance_valid(h):
		h.visible = on
	var r: Variant = g.get("race")  # (the race's place panel is drawn on layers of its own beside the HUD: race.gd PLACE_ALONE)
	if not on and r != null and is_instance_valid(r):
		for p: Variant in [r.get("place_node"), r.get("gap_node")]:
			if p is CanvasItem and is_instance_valid(p):
				p.visible = false  # (the HUD's next drawing shows them again)


func _set_grey(a: float) -> void:
	grey_mat.set_shader_parameter("amount", a)


## Back to normal time; the game takes the pause away.
func _done() -> void:
	_restore()
	g.pause_done(self)


func _restore() -> void:
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0


func _exit_tree() -> void:
	if g != null and is_instance_valid(g) and not g.is_queued_for_deletion():
		_show_hud(true)
	_restore()  # however it ends (start over, home, the scene going), time and sound are normal again


func _gui_input(e: InputEvent) -> void:
	if phase != "frozen":
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			for w in words:
				if (w[0] as Rect2).has_point(e.position):
					w[1].call()
					return
			fingers[e.index] = e.position.x
		else:
			fingers.erase(e.index)
	elif e is InputEventScreenDrag and fingers.has(e.index):
		fingers[e.index] = e.position.x


## The page (scripts/ui/end_page.gd): the pause, or the end of a run or a race. Coming back from a pause it fades as the colour
## returns.
func _draw_ink(n: Node2D) -> void:
	if phase == "slowing":
		return
	var tt := t if phase == "frozen" else 9.0  # (done: the page is turning over it; it stays written)
	var fade := 1.0 - smoothstep(0.0, 0.25, t) if phase == "resuming" else 1.0
	if fade <= 0.0:
		return
	words.clear()
	var taps: Array = []
	var u := 1.0 if phase == "resuming" else held / HOLD
	if kind == "pause":
		EndPage.pause(n, size, _pause_stats(), tt, u, fade, taps)
	else:
		_draw_page(n, tt, u if tt >= CRASH_WAIT else 0.0, taps)
	if RUN_SETTINGS and phase == "frozen" and settings == null:  # (a gear at the top right, as on the map page)
		var ga := smoothstep(0.2, 0.5, tt) * fade
		var c := Vector2(size.x - 60.0, Lino.safe_top(n) + 70.0)
		Lino.block(n, Rect2(c - Vector2(48, 48), Vector2(96, 96)), Color(Lino.PAPER, ga), 77, {"line": Color(Lino.INK, ga), "n": 2})
		Lino.icon(n, "gear", c, 1.3, Color(Lino.INK, ga))
		if ga > 0.5:  # (not before it can be seen)
			taps.append([Rect2(c - Vector2(65, 60), Vector2(130, 120)), "settings"])
	for e: Array in taps:
		words.append([e[0], _tap(e[1])])
	if info.get("go", false) and phase in ["leaving", "done"] and held >= HOLD:
		n.draw_rect(Rect2(Vector2.ZERO, size), Color(PAPER, 1.0 if phase == "done" else smoothstep(0.0, COVER, t)))


func _draw_page(n: Node2D, tt: float, u: float, taps: Array) -> void:
	EndPage.draw(n, size, _page(), tt, u, taps)


const HomeMenuS = preload("res://scripts/home_menu.gd")
const RunSettings = preload("res://scripts/ui/run_settings.gd")
const RUN_SETTINGS := true  # a settings button on the pause and the end of a run (ui/run_settings.gd)
var settings: Control  # the settings sheet, while it is open


func _tap(what: String) -> Callable:
	match what:
		"home":
			return func():
				HomeMenuS.arrive = ""  # (home is home: not the maps a win before asked for)
				g._home()
		"start over":
			return func(): g.pause_start_over()
		"again":
			return func(): g.drive_again()
		"settings":
			return func():
				Sfx.tap()
				settings = RunSettings.new()
				settings.g = g
				settings.size = size
				add_child(settings)
				settings.tree_exited.connect(_settings_shut)
	return Callable()


func _settings_shut() -> void:
	settings = null
	if is_instance_valid(ink):
		ink.queue_redraw()


## Three numbers of the run so far, for the pause: the map says its own (a lap, a race, a rush), a free run its points.
func _pause_stats() -> Array:
	if g.has_method("pause_stats"):
		var s: Array = g.pause_stats()
		if not s.is_empty():
			return s
	if g._just_drive():
		return [["distance", Lino.thousands(int(g.dist)) + " m"]]
	if best_read < 0:  # (read once while the page is up: it was read from storage every frame)
		best_read = int(g._load().get_value("best", "score", 0))
	var best := best_read
	return [["total", Lino.thousands(int(g.score))], ["this drift", "+" + Lino.thousands(int(g.chain_pts)) if g.chain_on else "—"],
		["best", Lino.thousands(best) if best > 0 else "—"]]


## The end page's contents. A race, or a lap that opened something, gives its own (info.page); this is a free run's.
func _page() -> Dictionary:
	if info.has("page"):
		return info["page"]
	var score := int(info.get("score", 0))
	var best := int(info.get("best", 0))
	var nb: bool = info.get("new_best", false)
	var d := {"tag": String(info.get("why", "")), "title": Lino.thousands(score)}
	var dist := Lino.thousands(int(info.get("dist", 0))) + " m"
	var combo := "×%d" % int(info.get("combo", 1))
	if nb:
		d["strip"] = ["new best", "+" + Lino.thousands(score - best) if best > 0 else "first one", Lino.GOLD]
		d["stats"] = [["before", Lino.thousands(best) if best > 0 else "—"], ["distance", dist], ["combo", combo]]
		d["hold_col"] = Lino.RED
	elif best <= 0:  # (no best yet: nothing to measure against)
		d["strip"] = ["no best yet", "", Lino.INK]
		d["stats"] = [["best", "—"], ["distance", dist], ["combo", combo]]
	else:
		d["strip"] = [Lino.thousands(best - score) + " to your best", "", Lino.INK]
		d["stats"] = [["best", Lino.thousands(best)], ["distance", dist], ["combo", combo]]
		d["row"] = {"n": 16, "u": 16.0 * score / maxf(1.0, best), "col": Lino.INK}
	return d


## A word written centred on `cx` (baseline at y).
func _centred(n: Node2D, font: Font, s: String, cx: float, y: float, size_px: int, reveal: float, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_word(n, font, s, Vector2(cx - w * 0.5, y), size_px, reveal, 1.0, col)


## 12345 -> "12,345"
static func _thousands(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if v < 0 else "") + s + out


## Handwriting, letter by letter as it is written (`reveal` 0..1), with a faint second pass.
func _word(n: Node2D, font: Font, s: String, at: Vector2, size_px: int, reveal: float, alpha: float, col := PENCIL) -> void:
	var count := int(ceil(s.length() * reveal))
	var x := 0.0
	for i in count:
		var p := at + Vector2(x, sin(i * 2.3) * 1.2)
		n.draw_char(font, p + Vector2(1.6, 1.2), s[i], size_px, Color(col, 0.2 * alpha))
		n.draw_char(font, p, s[i], size_px, Color(col, col.a * alpha))
		x += font.get_char_size(s.unicode_at(i), size_px).x


func _pencil(n: Node2D, pts: Array, w: float, alpha: float, sd: int) -> void:
	var p := PackedVector2Array()
	for i in pts.size():
		var v: Vector2 = pts[i]
		p.append(v + Vector2(sin(i * 12.9 + sd), cos(i * 7.3 + sd)) * 0.8)
	n.draw_polyline(p, Color(PENCIL, PENCIL.a * alpha), w, true)
