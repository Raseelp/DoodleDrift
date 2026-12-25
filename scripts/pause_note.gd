extends Control
## The moments the run stops, written on the paper.
## Pause: time eases down to a tenth (the car keeps sliding, smoke hanging, the sound slowing like tape) while the frame
## drains to graphite grey, then freezes mid-drift with the camera leaned in a little. "go on" counts 3, 2, 1 over the
## picture in its colours and drives on; "start over" and "home" ask once more ("leave?").
## The end of a run: the same, slower: the spin-out plays at a third of the speed as the colour drains, then it freezes and
## the run is written up. info "lost": a run you lost (ui/pages.gd lost). info "win": the yellow banner over the line grows
## into the page of what you won (ui/pages.gd banner, win). A run whose points opened a map shows that at its
## foot, or before it is left when it won something else (points, _owes). Otherwise the older layout (ui/end_page.gd).
## Every button is a tap (ui/tap.gd). Runs on real time, so it keeps moving while the game is slowed or stopped.

const DrawNode = preload("res://scripts/draw_node.gd")
const SLOW := 0.6  # seconds of slow motion going into a pause
const CRASH_SLOW := 1.3  # and into a crash write-up (the spin-out)
const BACK := 0.8  # "go" stands this long over the drive
const EACH := 0.8  # s a number of the 3, 2, 1 stands
const ASK := 3.0  # s "leave?" stands before it is "home" again
const Pages = preload("res://scripts/ui/pages.gd")
const TapS = preload("res://scripts/ui/tap.gd")
const COVER := 0.3  # the paper coming over it all on the way to the menu
const CRASH_WAIT := 1.0  # after a crash, taps only count after this long
const PENCIL := Color(0.15, 0.15, 0.19, 0.92)
const RED := Color(0.74, 0.15, 0.13, 0.92)
const PAPER := Color(0.97, 0.965, 0.95)

var g: Node  # drift.gd
var kind := "pause"  # pause, crash
var info := {}  # crash: why, score, best, new_best, dist, combo
var phase := "slowing"  # slowing (or growing: the banner), frozen, counting, resuming, leaving, done
var t := 0.0
var last_us := 0
var base_zoom := Vector2.ONE
var note := Vector2(340, 370)  # the note's size on screen
var note_at := Vector2.ZERO  # its top-left
var tap := TapS.new()
var asked := ""  # "home" or "start over", tapped once: it says "leave?"
var asked_t := 0.0
var then := Callable()  # where to, once the paper is over it all (leaving)
var told := false  # the moments have been shown over this page
var points := {}  # the page of the map this run's points opened (ui/pages.gd points_page): it grows out of this one's bar
var row_t := -1.0  # s since that bar's row turned gold
var owes := false  # that map's own page is still to be shown before this one is left (it won something else first)
var fingers := {}  # finger index -> screen x, for handing what is held during the count on to the steering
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
	if info.has("win"):  # (nothing goes grey: the banner itself becomes the page, the run going on behind it until then)
		phase = "growing"
		grey.visible = false
		_show_hud(false)
	if instant:
		_freeze()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf(0.1, (now - last_us) / 1000000.0)
	last_us = now
	t += dt
	match phase:
		"slowing":  # time, sound and colour all ease down together, and the camera leans in
			var w: Node = _wreck()
			if w != null:  # (the car breaks: it says how fast time runs and for how long: crash_view.gd)
				Engine.time_scale = w.time_now()
				AudioServer.playback_speed_scale = lerpf(1.0, 0.6, smoothstep(0.0, 0.5, w.since))
				_set_grey(w.grey())
				if w.over():
					_freeze()
				ink.queue_redraw()
				return
			var slow := CRASH_SLOW if kind != "pause" else SLOW
			var u := smoothstep(0.0, slow, t)
			var low := 0.3 if kind != "pause" else 0.1
			Engine.time_scale = lerpf(1.0, low, smoothstep(0.0, 0.35, t) if kind != "pause" else u)
			AudioServer.playback_speed_scale = lerpf(1.0, 0.4, u)
			g.cam.zoom = base_zoom * lerpf(1.0, 1.08, u)
			_set_grey(u)
			if t >= slow:
				_freeze()
		"growing":
			if t + _from() >= float(info["win"]["a"]) + Pages.GROW:
				_freeze()
		"frozen":
			_row_on(dt)
			_special_on(dt)
			asked_t += dt
			if asked_t > ASK:
				asked = ""
		"counting":
			_set_grey(1.0 - smoothstep(0.0, 0.3, t))
			g.cam.zoom = base_zoom * lerpf(1.08, 1.0, smoothstep(0.0, 0.5, t))
			if int((t - dt) / EACH) != int(t / EACH) and t < EACH * 3.0:
				Sfx.ui("ui/tap", -6.0, 1.0)
			if t >= EACH * 3.0:
				_resume()
		"leaving":
			if t >= COVER + 0.05:
				phase = "done"
				then.call()
		"resuming":
			if t >= BACK:
				_done()
	ink.queue_redraw()


## Where the banner over the line is when this takes it over: a lap's own card has been there for a while, a race's begins here.
func _from() -> float:
	return float(info["win"].get("from", info["win"]["a"]))


func _wreck() -> Node:
	return g.wreck if kind != "pause" and g.wreck != null and g.wreck.on else null


func _freeze() -> void:
	if info.has("win"):
		if not told:
			told = true
			_cross_off(info["win"].get("shown", []))
			g.visible = false  # (the page covers all of it: the world, and the street, props and towers beside it. The page itself is on a layer of its own)
			_opened()
	elif info.has("lost"):
		if not told:
			told = true
			_opened()
	elif kind != "pause" and not told:
		told = true
		Moments.play(self, g, info.get("moments", []))  # (what the run won, over the page: moments.gd)
	if kind == "pause":
		g.keep_run()  # (whichever way it is left from here, home, start over or the app closed, nothing made so far is lost)
	phase = "frozen"
	t = 0.0
	asked = ""
	tap.drop()
	fingers.clear()
	g.touches.clear()  # (a finger lifted while the page is up isn't heard by the steering: it steered on after "go on")
	mouse_filter = Control.MOUSE_FILTER_STOP
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	get_tree().paused = true
	if _wreck() == null:
		g.cam.zoom = base_zoom * 1.08
	_set_grey(1.0)
	grey.visible = not info.has("win")
	_show_hud(false)
	note_at = (size - note) * 0.5  # always in the middle, so it's always found in the same place


const SpecialPage = preload("res://scripts/ui/special_page.gd")
const Looks = preload("res://scripts/looks.gd")
const LiveCar = preload("res://scripts/ui/live_car.gd")
const CarBake = preload("res://scripts/car_bake.gd")
var live: LiveCar  # the car in the special paint it won (ui/special_page.gd)
var painted := false  # and it is ready to be seen
var waited := 0.0  # s


func _special() -> bool:
	return info.has("win") and info["win"].has("special")


func _special_on(dt: float) -> void:
	if not _special():
		return
	if live == null:
		live = LiveCar.new()
		add_child(live)
	painted = live.from_side(info["win"]["special"], {"paint": Looks.SPECIAL}, Vector2i(1020, 626))
	if not painted and t > 0.95 and waited < 4.0:
		waited += dt
		t = 0.951  # (the red line waits for it; not for ever: then its picture stands in)
	for at: Array in [[1.0, "rip_a", -6.0], [1.95, "ui/best", -3.0]]:
		if t - dt < float(at[0]) and t >= float(at[0]):
			Sfx.ui(at[1], at[2])
			if at[0] > 1.5:
				Game.vibrate(30)


## From the page of the special paint to the lap's own.
func _special_done(use: bool) -> void:
	if phase != "frozen" or not _special():
		return
	Sfx.tap()
	if use:
		var cfg: ConfigFile = g._load()
		Looks.use(cfg, info["win"]["special"], "paint", Looks.SPECIAL)
		cfg.save(g.SAVE)
		g._wear(info["win"]["special"])
		if live != null and painted:  # (the next page shows the car before its own picture is made: it came in in its old paint and changed)
			CarBake.stand_in(get_tree(), info["win"]["special"], live.get_texture().get_image())
	info = {"win": info["win"]["after"]}
	if live != null:
		live.queue_free()
		live = null
	t = 0.0
	tap.drop()
	dark_t = 0.0
	_cross_off(info["win"].get("shown", []))
	_opened()


var dark_t := 9.0  # s since the ink of that page began to go


## Whether the run's points opened a map, by its page's bar.
func _opened() -> void:
	var page: Dictionary = info.get("win", info.get("lost", {}))
	var bar: Dictionary = page.get("bar", {})
	if not bar.get("opens", false):
		return
	if page.get("prize", false):
		owes = true
	else:
		points = Pages.points_page(g._load(), bar["map"], page.get("from", page["tag"]))


## The full bar's row turns gold and grows into the page of the map it opened, which is this page from then on.
func _row_on(dt: float) -> void:
	if points.is_empty() or settings != null:  # (under the settings sheet it would open unseen)
		return
	var page: Dictionary = info.get("win", info.get("lost", {}))
	var was := row_t
	if row_t < 0.0:
		if t < float(page.get("bar_at", 1.0)) + Pages.FULL:
			return
		row_t = 0.0
		Sfx.ui("ui/best", -4.0)
		Game.vibrate(30)
	else:
		row_t += dt
	if was < Pages.ROW_GROWS and row_t >= Pages.ROW_GROWS:
		_cross_off([page["bar"]["map"]])
		tap.drop()
	if row_t >= Pages.ROW_GROWS + Pages.GROW:
		info = {"win": points}
		points = {}
		row_t = -1.0
		t = 0.0
		g.visible = false
		grey.visible = false


## What this page shows of its own is not shown again as a moment ([news] in the save: ladder.gd).
func _cross_off(ids: Array) -> void:
	if ids.is_empty():
		return
	var cfg: ConfigFile = g._load()
	Moments.Ladder.shown(cfg, ids)
	cfg.save(g.SAVE)


## "go on": 3, 2, 1 over the picture in its colours, everything still standing.
func _count() -> void:
	phase = "counting"
	t = 0.0
	asked = ""
	fingers.clear()
	_show_hud(true)
	Sfx.ui("ui/tap", -6.0, 1.0)


## The count is over: the game runs, and a finger put down meanwhile steers at once.
func _resume() -> void:
	phase = "resuming"
	t = 0.0
	_set_grey(0.0)
	grey.visible = false
	g.cam.zoom = base_zoom
	get_tree().paused = false
	for id in fingers:
		g.touches[id] = fingers[id]
	g.hold_lock = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # from now on touches go to the game as usual
	Sfx.ui("ui/start", -8.0)


## Fingers put down and lifted during the count (a lift after it must reach the steering too).
func _input(e: InputEvent) -> void:
	if phase != "counting" and phase != "resuming":
		return
	if e is InputEventScreenTouch:
		if not e.pressed:
			fingers.erase(e.index)
			if phase == "resuming":
				g.touches.erase(e.index)
		elif phase == "counting":
			fingers[e.index] = e.position.x
	elif e is InputEventScreenDrag and fingers.has(e.index):
		fingers[e.index] = e.position.x
		if phase == "resuming" and g.touches.has(e.index):
			g.touches[e.index] = e.position.x


## The driving numbers go while the page is up (the drawings show the stopped game clean); a pause gives them back.
func _show_hud(on: bool) -> void:
	var h: Variant = g.get("hud")
	if h is CanvasItem and is_instance_valid(h):
		h.visible = on
		if on:
			h.queue_redraw()  # (nothing else asks it to while the game stands)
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
		if info.has("win"):
			g.visible = true
	_restore()  # however it ends (start over, home, the scene going), time and sound are normal again


func _gui_input(e: InputEvent) -> void:
	if phase == "slowing" and _wreck() != null and e is InputEventScreenTouch and e.pressed:
		_wreck().skip()
		return
	if phase != "frozen" or settings != null:
		return
	var f := tap.event(e, words)
	if f.is_valid():
		f.call()
	elif e is InputEventScreenTouch and not e.pressed:
		asked = ""  # (a tap anywhere else: not leaving)


## The page: the pause, or the end of a run or a race.
func _draw_ink(n: Node2D) -> void:
	words.clear()
	var taps: Array = []
	match phase:
		"slowing":
			return
		"growing":
			if _special():
				SpecialPage.cover(n, t + _from(), info["win"])
			else:
				Pages.over_line(n, t + _from(), info["win"])
			return
		"counting":
			if t < 0.2 and kind == "pause":  # (the sheet slides away under the first number)
				EndPage.pause(n, _pause_stats(), 9.0, 1.0 - t / 0.2, taps, null, "")
			Pages.count(n, t, EACH)
			return
		"resuming":
			Pages.go(n, t)
			return
	var tt := t if phase == "frozen" else 9.0  # (leaving, done: it stays written)
	if kind == "pause":
		EndPage.pause(n, _pause_stats(), tt, 1.0, taps, tap, asked)
	else:
		_draw_page(n, tt, taps)
	if RUN_SETTINGS and settings == null and (kind == "pause" or not info.has("win") and not info.has("lost")):  # (a gear at the top right, as on the map page)
		var ga := smoothstep(0.2, 0.5, tt)
		var c := Vector2(size.x - 60.0, Lino.safe_top(n) + 70.0)
		Lino.block(n, Rect2(c - Vector2(48, 48), Vector2(96, 96)), Color(Lino.PAPER, ga), 77, {"line": Color(Lino.INK, ga), "n": 2})
		Lino.icon(n, "gear", c, 1.3, Color(Lino.INK, ga))
		if ga > 0.5:  # (not before it can be seen)
			taps.append([Rect2(c - Vector2(65, 60), Vector2(130, 120)), "settings"])
	if row_t >= 0.0:
		Pages.row_opens(n, row_t, points)
		if row_t >= Pages.ROW_GROWS:
			taps.clear()
	for e: Array in taps:
		words.append([e[0], _tap(e[1]) if not owes or e[1] == "settings" else _owed(e[1])])
	if then.is_valid():  # (on the way to what it opened: the paper first)
		n.draw_rect(Rect2(Vector2.ZERO, size), Color(PAPER, 1.0 if phase == "done" else smoothstep(0.0, COVER, t)))


func _draw_page(n: Node2D, tt: float, taps: Array) -> void:
	if _special():
		SpecialPage.page(n, tt, info["win"], live if painted else null, taps, tap)
	elif info.has("win"):
		Pages.win(n, tt, info["win"], taps, tap)
		if dark_t < 0.3:
			dark_t = t
			n.draw_rect(Rect2(Vector2.ZERO, size), Color(Lino.INK, 1.0 - smoothstep(0.0, 0.3, dark_t)))
	elif info.has("lost"):
		Pages.lost(n, tt, info["lost"], taps, tap)
	else:
		EndPage.draw(n, size, _page(), tt, tap, taps)


const HomeMenuS = preload("res://scripts/home_menu.gd")
const RunSettings = preload("res://scripts/ui/run_settings.gd")
const RUN_SETTINGS := true  # a settings button on the pause and the end of a run (ui/run_settings.gd)
var settings: Control  # the settings sheet, while it is open


func _tap(what: String) -> Callable:
	match what:
		"home", "start over":
			return func():
				if phase != "frozen":
					return
				Sfx.tap()
				if kind == "pause" and asked != what:  # (in a run: asked once more)
					asked = what
					asked_t = 0.0
					return
				phase = "done"
				if what == "start over":
					g.pause_start_over()
					_still_here()
					return
				HomeMenuS.arrive = ""  # (home is home: not the maps a win before asked for)
				g._home()
		"go on":
			return _count
		"again":
			return func():
				if t >= CRASH_WAIT and phase == "frozen":
					phase = "done"
					Sfx.tap()
					g.drive_again()
					_still_here()
		"use it", "later":
			return func(): _special_done(what == "use it")
		"next", "hero", "bar":
			return func(): _on_to(what)
		"settings":
			return func():
				Sfx.tap()
				settings = RunSettings.new()
				settings.g = g
				settings.size = size
				add_child(settings)
				settings.tree_exited.connect(_settings_shut)
	return Callable()


## A page that won something, left by any of its buttons: first the map the run's points opened, then where the button goes.
func _owed(what: String) -> Callable:
	return func():
		if phase != "frozen" or t < CRASH_WAIT:
			return
		owes = false
		if not Moments.play(self, g, [], _tap(what)):
			_tap(what).call()


## From the page of a run you won: into the race it opened, or to the map or the car.
func _on_to(what: String) -> void:
	if phase != "frozen" or t < CRASH_WAIT:
		return
	var bar: Dictionary = info.get("win", info.get("lost", {})).get("bar", {})
	var to: Dictionary = info.get("win", info).get("to", {}).get(what, {}) if what != "bar" else {"map": bar.get("map", "")}
	if what == "bar" and bar.has("buy"):
		to = {"buy": bar["buy"]}
	if to.has("again"):
		_tap("again").call()
		return
	Sfx.ui("ui/start", -8.0)
	phase = "leaving"
	t = 0.0
	then = func():
		if to.has("race"):
			preload("res://scripts/ui/front.gd").went(g, to["race"])
			g.map_requested.emit(to["race"])
		elif to.has("buy"):
			HomeMenuS.arrive = "paint:" + ":".join(to["buy"])
			g._home()
		elif to.has("use"):  # (a car just won, to drive now: it slides into the row of the page it was won on)
			var cfg: ConfigFile = g._load()
			cfg.set_value("dev", "car", to["use"])
			cfg.save(g.SAVE)
			HomeMenuS.arrive = "pit"
			g._home()
		elif to.has("car"):
			HomeMenuS.arrive = "car:" + String(to["car"])
			g._home()
		else:
			HomeMenuS.go_to(to["map"], String(to.get("arrive", "maps")))
			g._home()


## The page before is still being rubbed out (main.gd _again): this one goes on instead of standing dead.
func _still_here() -> void:
	if not is_queued_for_deletion() and not g.is_queued_for_deletion():
		phase = "frozen"
		asked = ""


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
