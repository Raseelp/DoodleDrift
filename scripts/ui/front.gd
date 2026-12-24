class_name Front
extends Control
const Graphics = preload("res://scripts/graphics.gd")
const DriftPoints = preload("res://scripts/drift_points.gd")
## The pages in front of the game (the redesign's home, maps, settings, credits, test switches, quit), drawn flat on the
## screen over the pit. The pit is still the garage: "garage" lets it show through (page "pit"), and its hold still starts a
## run. Switch: ON (false brings back the old menus on the sheet: home_menu.gd and the settings in start_page.gd).

const ON := true
const TESTS := true  # the test switches row in the settings; false for the shop version
const SOON_DATE := ""
const FILM := true  # the film in the home page's road (false: the still picture)
const SLIDES := true  # L1 and H1 (the design's V5.MO.l5, h5): the maps take turns in the home page's road (false: the film or the still)
const SLIDE_MAPS := [["city", "datsun"], ["airport", "evo"], ["mall", "pickup"], ["winter", "r34"]]  # each map, and the car that drifts it in
const GAME_DRIFT := true  # the home page's car drifts as in the game: its own pictures, shadow, tyre marks and smoke (false: the flat picture and puffs)
const SLIDE_HOLD := 4.2  # s a map stays
const SLIDE_CROSS := 1.7  # s a car takes to drift through, the next map behind it
const SHEETS := [0.1, 0.6]  # SLIDES, after the opening: the full picture, then the ink comes in from both sides (s), leaving the road
const NAME_MID := true  # the name in the middle of the black space inside the road (false: where the design had it, low and over the road)
const HOLE := Vector2(438, 530)  # that middle, in the design's 720 x 1600 (the road's inside edge, worked out from _road_mid)
const NAME_IN := [0.35, 0.85]  # the name slides in from the right
const BUTTONS_AT := 0.6  # then the buttons rise from below
const COVER := true  # the pit's world is hidden and paused under a page that covers it all (false: always drawn)
const LIVE := false  # instead of the film: the city live, a rival driving it (live_home.gd); the still picture until it is drawn
const Intro = preload("res://scripts/ui/intro.gd")
const LiveHome = preload("res://scripts/ui/live_home.gd")
const INTRO := true  # C1 when the app starts (false: straight to the home page)
const TEAR := 1.6  # s the car takes to tear the road open  # the next map's date on the coming-soon page, e.g. "15 January" ("" : no date line yet)
const Credits = preload("res://scripts/ui/credits.gd")
const Ladder = preload("res://scripts/ladder.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const HomeMenu = preload("res://scripts/home_menu.gd")
const MapDraw = preload("res://scripts/ui/map_draw.gd")
const Pages = preload("res://scripts/ui/pages.gd")
const Ways = preload("res://scripts/ui/getaways.gd")  # (the police chase's five getaways)
const SteerHint = preload("res://scripts/ui/steer_hint.gd")

## The maps in their order on the page, then the coming-soon page. Names as in the design.
## Two parts (the design's V5.MO.p2, Raseel's pick B, 2026-12-21): a switch at the top of the map page, "maps" and
## "arcade", each with its own row of pages, its own dots and its own last page. false: one row, the open road after the maps.
const PARTS := true
const RUSH_PUMPS := [Vector2(348, 262)]  # where the stations are on m_rush_run (600 px), the small pumps beside them
const ARC_PAGES := [
	{"id": "free", "name": "just drive" if DriftPoints.JUST_DRIVE else "free run", "modes": ["endless"], "map": "open_road", "mi": 0, "pic": "res://art/ui/maps/m_open_road.webp", "kit": "open_road",
		"desc": "One road with no end. No clock, no points. Leave whenever you like."},
	{"id": "rush_run", "name": "checkpoint rush", "modes": ["rush"], "map": "open_road", "mi": 1, "pic": "res://art/ui/maps/m_rush_run.webp", "kit": "open_road", "pumps": RUSH_PUMPS,
		"desc": "Reach the next petrol station before the tank runs dry. A red line ends it too. Now and then a rival races you there."},
	{"id": "chase_run", "name": "police chase", "modes": ["getaway", "chase"] if Ways.ON else ["chase"], "map": "open_road", "mi": 2, "pic": "res://art/ui/maps/m_chase.webp", "kit": "",
		"desc": "The ring fills while the police are close behind you. Full means caught. A red line wrecks your car. Close to them, a drift pays up to double."},
]
static var part := 0  # 0 the maps, 1 the arcade
static var part_i := [0, 0]  # each part's last page
var sw_from := -1  # the part sliding out while the switch is used
var sw_old := false  # (drawing that part)


static func _pages() -> Array:
	if not PARTS:
		return PAGES
	return ARC_PAGES if part == 1 else MAP_PAGES


const PAGES := [
	{"id": "city", "name": "The city", "modes": ["city", "city_duel", "city_knockout"]},
	{"id": "airport", "name": "The airport", "modes": ["airport", "airport_duel", "airport_knockout"]},
	{"id": "mall", "name": "The parking lot", "modes": ["mall", "mall_duel", "mall_knockout"]},
	{"id": "winter", "name": "The winter village", "modes": ["winter", "winter_duel", "winter_knockout"]},
	{"id": "open_road", "name": "The open road", "modes": ["endless", "rush"]},
	{"id": "soon", "name": "coming soon", "modes": []},
]
const MAP_PAGES := [PAGES[0], PAGES[1], PAGES[2], PAGES[3], PAGES[5]]  # (the maps' row: the open road is in the arcade)
const LOCK_GREY := Color("4a4750")

## The moments, to try from "jump to" (made-up wins: the save is not touched).
const TRY := {
	"duel": {"name": "the duel opens", "m": {"kind": "duel", "map": "city"}},
	"car": {"name": "a car is yours", "m": {"kind": "car", "id": "pickup"}},
	"map": {"name": "a map opens", "m": {"kind": "map", "map": "airport"}},
}

static var map_i := 0
static var mode_of := {}  # map id -> the row chosen on it
static var came := false  # the app has shown its home page once
static var film_off := false  # the film was too slow on this phone: the still picture from now on

var g: Node  # drift.gd
var sp: Node  # start_page.gd
var page := "home"
var under := ""  # the page the settings or the quit question came over
var t := 0.0
var slide := 0.0  # the map pages' swipe, px (eased back to 0)
var press := Vector2.ZERO
var strayed := false  # the finger went too far for a tap
var down := false
var drag_dx := 0.0
var scroll := 0.0  # the credits
var hits: Array = []  # [Rect2, Callable]
var cfg: ConfigFile
var forget := 0
var jump_page := 0
var shake := 0.0
var shake_row := -1
var draw_map: MapDraw  # the map drawing itself on its first visit
var car_i := 0
## The garage only chooses a car (V5.MO.g1-g3, switch PICK): "choose" is tapped, the car drives out, the maps slide in and
## the car slides into the chosen row. The maps' small car block opens the garage; its back arrow changes nothing.
const PICK := true
const SHOW_UP := 100.0  # the car page: its showroom (name, car, floor) this far up from the design, into the room under the lamp
const DIAL_UP := 60.0  # and its dials and figures this far up, for room above "choose"
const TR := 0.48  # s a page takes to slide over another
const FIRST_VISIT := "tools"  # the first visit to a map: "tools" its tools are put down beside it (V5.MO.t1), "draw" it draws itself
const SHOWROOM := true  # the garage is the design's showroom (V3.PG.show): dark wall, lit floor, the filmed car (art/ui/roll)
const STAGE := Color("23212a")
const SHOW_INF := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 22, 25, 28, 31, 34, 37, 40, 43, 46, 49, 52, 55, 58, 61, 64, 67, 70, 73]
var chg_from := ""  # the showroom: the car driving off while the next drives in
var chg_t := -9.0
var home_t := 0.0  # a clock open() does not restart: the home picture's slow drift (no jump when "leave?" opens over it)
var picked := ""  # the car chosen in the garage, saved when the run starts (the pit's own swap saves it a little later)
var car_from := "home"  # where the garage was opened from: its back arrow returns there
var early_want := ""  # the map page's choice, and how long it has stood: built ahead once it has stood a moment (main.gd prepare)
var early_t := 0.0
var choose_t := -1.0  # "choose" tapped: the button down, the car drives out, then the maps come
var tr_from := ""  # the page sliding out while this one slides in (tr_dir 1: this one comes from the right)
var tr_dir := 1
var car_in_at := -9.0  # the maps: when your car slides into the chosen row (after "choose")
var pg_x := 0.0  # a sliding page's offset, added to every transform
var mid_x := 0.0  # how far a page 720 wide is moved to stand in the middle of a wider screen (_in_middle)
var tools_for := ""  # the first visit to a map: its tools are being put down (FIRST_VISIT "tools")
var tools_t0 := 0.0
var film: VideoStreamPlayer
var live: SubViewport
var slide0 := 0  # SLIDES: the map the opening showed, the first in the road
var slide_t := 0.0  # s the home page's road has been open and seen
var slide_pics := {}  # the painted pictures in use (two at most)
var live_a := 0.0  # the live picture over the still one, fading in when it is first ready (the opening keeps the still)
var tear := 99.0  # s since the road began to tear open (-1: not yet; C1 is still on)
var intro: Control
var slow_t := 0.0  # the film's first seconds on the home page, for the frame-time check
var slow_n := 0
var band_keep := PackedVector2Array()
var band_for := Vector2.ZERO  # the car page: which of Vehicles.ORDER


func setup(game: Node) -> void:
	g = game
	sp = g.start_page
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = g._load()
	if LIVE:
		live = LiveHome.new()
		add_child(live)
		live.start(size, _car())
	elif FILM and not SLIDES and ResourceLoader.exists("res://art/ui/home_film.ogv") and not film_off:
		film = VideoStreamPlayer.new()
		film.stream = load("res://art/ui/home_film.ogv")
		film.loop = true
		film.volume_db = -80.0
		film.position = Vector2(-4000, 0)  # (its picture is drawn in the road: home)
		film.size = Vector2(8, 8)
		add_child(film)
		film.play()
	if not came:
		_recall()
	elif PARTS:  # (the home menu's open road: the arcade, on its free run or checkpoint rush)
		part = 1 if String(HomeMenu.MAPS[clampi(HomeMenu.map_i, 0, HomeMenu.MAPS.size() - 1)]["id"]) == "open_road" else 0
		map_i = clampi(HomeMenu.mode_i, 0, ARC_PAGES.size() - 1) if part == 1 else clampi(HomeMenu.map_i, 0, _pages().size() - 1)
		part_i[part] = map_i
	else:
		map_i = clampi(HomeMenu.map_i, 0, _pages().size() - 1)
	var arrive: String = HomeMenu.arrive
	HomeMenu.arrive = ""
	if arrive == "pit" and PICK:  # (a car just won, to drive: the maps, with it sliding into the row)
		came = true
		mode_of[_pages()[map_i]["id"]] = _newest(_pages()[map_i])  # (the newest there is to drive: never the duel it was just won in)
		_sync()
		open("maps")
		car_in_at = 0.3
	elif arrive.begins_with("car:"):  # (its picture on the page of the duel that won it)
		came = true
		_sync()
		car_from = "maps"
		car_i = maxi(0, Vehicles.ORDER.find(arrive.trim_prefix("car:")))
		open("car")
	elif arrive.begins_with("paint:"):  # (what the bar at the end of a run was for: a thing for the car driven)
		came = true
		_sync()
		car_from = "maps"
		car_i = maxi(0, Vehicles.ORDER.find(arrive.get_slice(":", 1)))
		cfg = g._load()
		paints = PaintPage.new(self, arrive.get_slice(":", 1), arrive.get_slice(":", 2), arrive.get_slice(":", 3))
		open("paint")
	elif arrive == "pit":
		came = true
		open("pit")
	elif arrive != "":  # after a win: straight to the map that has something new, on the newest way to play it
		came = true
		var id: String = _pages()[map_i]["id"]
		mode_of[id] = 0 if arrive == "hard" else _newest(_pages()[map_i])
		if arrive == "hard":  # (sent to a harder target: its strip is there, seen before or not)
			hard_on[id] = true
		_sync()
		open("maps")
	elif came:
		open("home")
	else:
		var first := not came
		came = true
		open("home")
		if first and INTRO:
			tear = -1.0
			intro = preload("res://scripts/ui/intro.gd").new()
			add_child(intro)
			if SLIDES:
				slide0 = Intro.boot_map if Intro.boot_map >= 0 else Intro.next_map()  # (SLIDE_MAPS in the order of Intro.MAPS)
				Intro.boot_map = -1
				var m: String = SLIDE_MAPS[slide0][0]
				intro.setup(self, load("res://art/ui/home/s_%s.webp" % m), load("res://art/ui/home/p_%s.webp" % m))
			else:
				intro.setup(self, film.get_video_texture() if film != null else _pic("res://art/ui/home_still.webp"))
			return  # (moments wait for the end of it: end_intro)
	Moments.play(self, g)  # (anything won and not shown yet: the game was closed on it)


## The app opens where it was left: the map page's part, page and way to play of the last run (_drive).
func _recall() -> void:
	part = clampi(int(cfg.get_value("ui", "last_part", 0)), 0, 1) if PARTS else 0
	var id := String(cfg.get_value("ui", "last_map", ""))
	map_i = 0
	for i in _pages().size():
		if _pages()[i]["id"] == id and _open(id):
			map_i = i
			var modes: Array = _pages()[i]["modes"]
			var k := clampi(int(cfg.get_value("ui", "last_mode", 0)), 0, maxi(0, modes.size() - 1))
			mode_of[id] = k if not modes.is_empty() and _open(modes[k]) else 0  # (shut again since, by the test switches: "drive" would do nothing)
	part_i[part] = map_i
	_sync()


## A race begun from the page of the run before, not from here: the menu and the next start of the app know it as if it had been.
static func went(game: Node, mode: String) -> void:
	var map := mode.get_slice("_", 0)
	for p: Dictionary in MAP_PAGES:
		if p["id"] == map:
			mode_of[map] = maxi(0, p["modes"].find(mode))
			HomeMenu.go_to(map, "")  # (home opens at this map after it, wherever the menu stood)
			var c: ConfigFile = game._load()
			c.set_value("ui", "last_map", map)
			c.set_value("ui", "last_part", 0)
			c.set_value("ui", "last_mode", mode_of[map])
			c.save(game.SAVE)


## The newest way to play a map that is open.
func _newest(p: Dictionary) -> int:
	if p["id"] == "chase_run":
		return 0  # (its getaways, whatever was won there)
	var at := 0
	for i in p["modes"].size():
		if _open(p["modes"][i]):
			at = i
	return at


## C1 is over (or was skipped with a touch): the road tears open, or is open at once.
func end_intro(skipped: bool) -> void:
	if intro == null:
		return
	intro.queue_free()
	intro = null
	tear = TEAR if skipped else 0.0
	if not skipped:
		Sfx.ui("rip_a", -4.0)
		if not SLIDES:  # (no car tears it any more)
			Sfx.ui("screech", -10.0, 1.1)
	Moments.play(self, g)


func open(p: String) -> void:
	tr_from = ""
	sw_from = -1
	car_in_at = -9.0
	chg_from = ""
	choose_t = -1.0
	if p in ["settings", "quit"] and page not in ["settings", "tests", "jump", "credits", "quit"]:
		under = page
	page = p
	t = 0.0
	down = false  # (a finger still down from the page before presses nothing on this one)
	maps_t = 0.0
	lock_t0 = -9.0  # (nor is a lock or the tools of then still on their way)
	tools_t0 = -9.0
	sel_at.clear()  # (times of the page before: t starts again, and a row chosen at a later t showed as not chosen)
	if p == "tests":
		forget = 0
	scroll = 0.0
	cfg = g._load()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_PASS if p == "pit" else Control.MOUSE_FILTER_STOP
	if p == "maps":
		for m: String in Ladder.KEPT:  # (known before a page slides in: _visit)
			if not hard_on.has(m) and Ladder.reached(cfg, m):
				hard_on[m] = bool(cfg.get_value(Ladder.KEPT[m], "hard_shown", false))
		_start_drawing()
	queue_redraw()


## The back button (drift.gd _back). False: nothing here took it.
func back() -> bool:
	if intro != null:
		if intro.fill >= 1.0:  # (as a touch: only once the letters are full, the game is ready under them)
			end_intro(true)
		return true
	if _has_moment():
		for c in get_children():
			if c is Moments and not c.is_queued_for_deletion():
				c._next()  # (a moment over the page: on to the next, as "later")
				return true
	match page:
		"pit":
			if sp.mode != "home":
				return false  # (a car's close look, a swap: the pit closes those itself)
			Sfx.tap()
			open("home")
		"maps":
			open("home")
		"car":
			_tap()
			if PICK and car_from == "maps":
				_go("maps", -1)
			elif PICK:
				open(car_from)
			else:
				open("pit")
		"paint":
			_go("car", -1)
		"sheet":
			open("maps")
		"settings":
			open(under if under != "" else "home")
		"tests", "credits":
			open("settings")
		"jump":
			open("tests")
		"quit":
			open(under)
		"home":
			open("quit")
	return true


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	t += delta
	home_t += delta
	_early(delta)
	# the pit's world is not drawn or moved while a page covers all of it (every page but the pit's own; it was most of
	# each frame's work behind the map page, and the swipes there stuttered). The game itself still runs: drive still goes.
	var covered: bool = COVER and g.state == "home" and page != "pit" and not (tr_from == "pit" and _tr_e() < 1.0)
	if g.world.visible == covered:
		g.world.visible = not covered
		g.world.process_mode = Node.PROCESS_MODE_DISABLED if covered else Node.PROCESS_MODE_INHERIT
	if page == "home" and tear >= TEAR:
		_ask_pics()
	if not roll_now.is_empty() and page != "car" and not (tr_from == "car" and _tr_e() < 1.0):
		roll_now = {}  # (the showroom's frames go with it, once it has slid away)
		roll_last = {}
	if page != "car" and page != "paint" and _tr_e() >= 1.0:
		for c: LiveCar in [live_car, live_side]:
			if c != null:
				c.queue_free()
		live_car = null
		live_side = null
		side_done = false
	if page == "car" and not side_done and Looks.ON and t > 0.6 and _tr_e() >= 1.0 and not down and choose_t < 0.0 and (chg_from == "" or t - chg_t > 3.0) \
			and Vehicles.owns(cfg, Vehicles.ORDER[car_i]):
		# (the paint page's car made ready while the garage stands still: at the tap on "paint" it was a long stop, the first time most)
		var on_id: String = Vehicles.ORDER[car_i]
		side_done = _live(true).from_side(on_id, Looks.on(cfg, on_id), PaintPage.LIVE_PX)
	if g.state != "home":  # the car is off: the pit's pieces fade, and this goes
		modulate.a = move_toward(modulate.a, 0.0, delta * 4.0)
		if modulate.a <= 0.0:
			get_parent().queue_free()
		return
	if tear >= 0.0 and tear < TEAR + 1.0:
		var was := tear
		tear += delta
		if was < 0.05 and tear >= 0.05:
			Sfx.ui("ui/stamp_2", -4.0)
	if live != null:
		live.run(page == "home" and not _has_moment() and (intro != null or tear >= 0.0) or not live.on)
		if live.on and live_a < 1.0 and (page != "home" or tear < 0.0 and intro == null):
			live_a = 1.0  # (it came while not to be seen: no fade)
		elif live.on:
			live_a = move_toward(live_a, 1.0, delta / 0.6)
	if film != null:
		var want := page == "home" and not _has_moment()
		if film.paused == want:
			film.paused = not want  # (it runs only while it is seen)
		if want and tear >= TEAR and slow_t < 4.0:  # (only while it is seen)  # the first seconds it is seen: too slow on this phone, the still instead
			slow_t += delta
			slow_n += 1
			if slow_t >= 4.0 and slow_t / slow_n > 1.0 / 40.0:
				film.stop()
				film.queue_free()
				film = null
				film_off = true
	if SLIDES and page == "home" and tear >= TEAR and not _has_moment():
		slide_t += delta
		queue_redraw()
		var st := _slide_at()
		var nxt := _slide_path((int(st[0]) + 1) % SLIDE_MAPS.size())
		if int(st[1]) < 0 and not slide_pics.has(nxt) and ResourceLoader.load_threaded_get_status(nxt) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(nxt)  # (the next map's picture, read while this one stands)
	if page == "pit":
		modulate.a = move_toward(modulate.a, 1.0 if sp.mode == "home" else 0.0, delta * 5.0)
	else:
		modulate.a = 1.0
	if not down:
		slide = move_toward(slide, 0.0, maxf(abs(slide) * delta * 9.0, delta * 400.0))
	shake = maxf(0.0, shake - delta)
	if choose_t >= 0.0 and t - choose_t >= 0.57:  # (pressed, and the car has driven out: the maps come)
		_go("maps", 1)
		car_in_at = 0.53
	if draw_map != null:
		draw_map.step(delta)
		if draw_map.done:
			_drawn(draw_map.id)
			draw_map = null
	if page == "maps" and _maps_moving():
		maps_t = t
	if page in ["home", "car", "pit"] or page == "paint" and paints != null and paints.moves() or page == "maps" and t - maps_t < 0.5 or t < 1.0 or slide != 0.0 or shake > 0.0:
		queue_redraw()  # (the still pages are drawn again only when touched: _gui_input)


var maps_t := 0.0  # the map page: when something on it last moved (it was drawn again every frame while nothing on it moved)


## Whether anything on the map page moves now: a finger on it, the parts switching, a drawing, the pages warming, the
## tools put down, a row growing or the car sliding into it, a moment over it.
func _maps_moving() -> bool:
	if down or _switching() or draw_map != null or warm_k < _pages().size() or _has_moment():
		return true
	if tools_for != "" and t - tools_t0 < 1.2 or t - car_in_at < 1.2 or t - lock_t0 < 1.6:
		return true
	for at: float in sel_at.values():
		if t - at < 0.8:
			return true
	return false


# ---------------------------------------------------------------- touch

func _gui_input(e: InputEvent) -> void:
	if g.state != "home" or modulate.a < 0.5:
		return
	if choose_t >= 0.0 or (tr_from != "" and _tr_e() < 1.0) or _switching():  # (a page on its way: touches wait for it)
		down = false
		accept_event()
		return
	var at := Vector2.ZERO
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		accept_event()  # (a touch comes as a mouse click as well: only the touch is used, or each tap would count twice)
		return
	if (e is InputEventScreenTouch or e is InputEventScreenDrag) and e.index != 0:
		return
	queue_redraw()
	if e is InputEventScreenTouch:
		at = e.position
		var on: bool = e.pressed
		if page == "pit":
			if on and _hit(at).is_valid():
				_hit(at).call()
				accept_event()
			return
		if on:
			down = true
			press = at
			drag_dx = 0.0
			strayed = false
			if draw_map != null and page == "maps":
				draw_map.hurry()  # (a touch finishes the drawing; a button still does its own job)
		elif down and e.canceled:
			down = false  # (the phone took the touch away: no tap, no swipe)
			drag_dx = 0.0
		elif down:
			down = false
			if page in ["maps", "car"] and absf(drag_dx) > 90.0:
				_swipe(-1 if drag_dx > 0.0 else 1)
			elif not strayed and at.distance_to(press) < TapS.MOVED:  # (down and up on the same button)
				var f := _hit(at, press)
				if f.is_valid():
					f.call()
		accept_event()
	elif e is InputEventScreenDrag:
		queue_redraw()
		if page == "pit" or not down:
			return
		at = e.position
		if at.distance_to(press) > TapS.MOVED:
			strayed = true
		if page in ["maps", "car"] and absf(at.x - press.x) > absf(at.y - press.y):
			drag_dx = at.x - press.x
			slide = drag_dx
		elif page == "credits":
			scroll = maxf(0.0, scroll - e.relative.y)
		accept_event()


func _has_moment() -> bool:
	for c in get_children():
		if c is Moments and not c.is_queued_for_deletion():
			return true
	return false


## Whether a finger is on this button now (drawn darker). r: as it is drawn.
func _on_it(r: Rect2) -> bool:
	return down and not strayed and Rect2(r.position + Vector2(mid_x, 0.0), r.size).grow(10.0).has_point(press)


const TapS = preload("res://scripts/ui/tap.gd")


## Whether a touch here is the game's (a hold on the pit), not the pages'.
func lets_through(at: Vector2) -> bool:
	return page == "pit" and (modulate.a < 0.5 or not _hit(at).is_valid())  # (pieces still fading in: the pit's)


func _hit(at: Vector2, from := Vector2.INF) -> Callable:
	for i in range(hits.size() - 1, -1, -1):
		var r := (hits[i][0] as Rect2).grow(10.0)
		if r.has_point(at) and (from == Vector2.INF or r.has_point(from)):
			return hits[i][1]
	return Callable()


func _swipe(d: int) -> void:
	if page == "car":
		var c := clampi(car_i + d, 0, Vehicles.ORDER.size() - 1)
		if c != car_i and SHOWROOM and PICK:
			Sfx.ui("ui/tap", -14.0, 1.2)
			chg_from = Vehicles.ORDER[car_i]
			chg_t = t
			car_i = c
			slide = 0.0
		elif c != car_i:
			Sfx.ui("ui/tap", -14.0, 1.2)
			slide += d * size.x
			car_i = c
		return
	var k := clampi(map_i + d, 0, _pages().size() - 1)
	if k == map_i:
		return
	Sfx.ui("ui/tap", -14.0, 1.2)
	slide = slide + d * size.x
	map_i = k
	_sync()
	_start_drawing()


func _sync() -> void:
	var p: Dictionary = _pages()[map_i]
	if p["id"] == "soon":
		return
	for i in HomeMenu.MAPS.size():
		if HomeMenu.MAPS[i]["id"] == p.get("map", p["id"]):
			HomeMenu.map_i = i
			HomeMenu.mode_i = int(p["mi"]) if p.has("mi") else int(mode_of.get(p["id"], 0))


func _tap() -> void:
	Sfx.tap()
	Game.vibrate(8)


# ---------------------------------------------------------------- what the save says

func _car() -> String:
	if picked != "":
		return picked
	return String(cfg.get_value("dev", "car", Vehicles.STARTER))


func _open(id: String) -> bool:
	if id in ["open_road", "endless", "rush", "soon", "free", "rush_run", "chase", "getaway", "chase_run"]:
		return true
	return Ladder.is_open(cfg, id)


## The most points in a lap on a map with the car chosen now (0: none).
func _best_lap(map: String) -> float:
	return float(cfg.get_value(Ladder.KEPT[map], "pts2_run_" + _car(), 0.0))


## How far a map has been played, of 3: its target, the duel, the elimination.
func _done(map: String) -> int:
	if not Ladder.KEPT.has(map):
		return 0
	var n := 1 if Ladder.reached(cfg, map) else 0
	if Vehicles.won(cfg, Ladder.PRIZE[map]):
		n += 1
	if int(cfg.get_value("knockout", map, 9)) <= Ladder.THROUGH:
		n += 1
	return n


## The free run's best (just drive has none, and an old one isn't shown).
func _free_best() -> int:
	return 0 if DriftPoints.JUST_DRIVE else int(cfg.get_value("best", "score", 0))


func _stations() -> int:
	var best := 0
	if cfg.has_section("rush"):
		for key in cfg.get_section_keys("rush"):
			if key.begins_with("stations_"):
				best = maxi(best, int(cfg.get_value("rush", key, 0)))
	return best


func _chase_best() -> int:
	var best := 0
	if cfg.has_section("chase"):
		for key in cfg.get_section_keys("chase"):
			if key.begins_with("points_"):
				best = maxi(best, int(cfg.get_value("chase", key, 0)))
	return best


static func _place_name(map: String) -> String:
	return {"city": "the city", "airport": "the airport", "mall": "the parking lot", "winter": "the winter village"}.get(map, map)


static func _cap1(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	hits.clear()
	var v := size
	if tr_from != "" and _tr_e() < 1.0:  # one page sliding out, the other in
		var e := _tr_e()
		pg_x = -v.x * e * tr_dir
		_tf(Vector2.ZERO)
		if tr_from == "maps" and page == "maps" and sw_from >= 0:  # (the two parts: the one going with its own row)
			var keep_p := part
			var keep_i := map_i
			part_i[part] = map_i
			part = sw_from
			map_i = int(part_i[sw_from])
			sw_old = true
			_draw_page(tr_from, v)
			sw_old = false
			part = keep_p
			map_i = keep_i
		else:
			_draw_page(tr_from, v)
		pg_x = v.x * (1.0 - e) * tr_dir
		_tf(Vector2.ZERO)
		_draw_page(page, v)
		hits.clear()
		pg_x = 0.0
		_tf(Vector2.ZERO)
		return
	_draw_page(page, v)


func _tf(p: Vector2, r := 0.0, k := Vector2.ONE) -> void:
	draw_set_transform(p + Vector2(pg_x + mid_x, 0.0), r, k)


## The map page and the showroom are drawn 720 wide: on a wider screen (a tablet) that column stands in the middle, and so
## do the places to touch.
func _in_middle(draw_it: Callable, v: Vector2) -> void:
	mid_x = maxf(0.0, (v.x - 720.0) * 0.5)
	_tf(Vector2.ZERO)
	var h0 := hits.size()
	draw_it.call(v)
	for i in range(h0, hits.size()):
		var r: Rect2 = hits[i][0]
		hits[i][0] = Rect2(r.position + Vector2(mid_x, 0.0), r.size)
	mid_x = 0.0
	_tf(Vector2.ZERO)


func _tr_e() -> float:
	var u := clampf(t / TR, 0.0, 1.0)
	return 4.0 * u * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 3.0) / 2.0


## Another page, sliding over this one (dir 1: it comes in from the right).
func _go(p: String, dir: int) -> void:
	var from := page
	open(p)
	tr_from = from
	tr_dir = dir


func _draw_page(pg: String, v: Vector2) -> void:
	match pg:
		"pit":
			_pit_bar()
			return
		"home":
			_home(v)
		"maps":
			_in_middle(_maps, v)
		"sheet":
			_in_middle(_sheet, v)
		"car":
			if SHOWROOM and PICK:
				_in_middle(_show, v)
			else:
				_cars(v)
		"paint":
			if paints != null:
				_in_middle(paints.draw, v)
		"settings":
			_settings(v)
		"tests":
			_tests(v)
		"jump":
			_jump(v)
		"credits":
			_credits(v)
		"quit":
			_quit(v)


## A picture, kept once loaded: a texture only lent to the drawing is freed before the screen is painted, and shows white.
static var _pics := {}
static func _pic(path: String) -> Texture2D:
	if not _pics.has(path):
		if _asked.has(path) and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_pics[path] = ResourceLoader.load_threaded_get(path)  # (read in the background already: _ask_pics)
		else:
			_pics[path] = load(path)
	return _pics[path]


static var _asked := {}
static var warm_k := 0  # (_maps)


## The map page's pictures, read in the background while the home page is up: read as each was first swiped to, they
## were a jolt in the swipe.
func _ask_pics() -> void:
	if not _asked.is_empty():
		return
	var all: Array = ["res://art/ui/maps/m_soon1.webp"]
	for p: Dictionary in PAGES:
		var id: String = p["id"]
		if id != "soon":
			all.append_array(["res://art/ui/maps/m_%s.webp" % id, "res://art/ui/maps/kit_%s.webp" % id, _fade_of(id)])
	for p: Dictionary in ARC_PAGES:
		all.append(String(p["pic"]))
	all.append_array(["res://art/ui/maps/t_winter_blue.webp", "res://art/ui/maps/t_winter_red.webp", "res://art/ui/chase/red.webp", "res://art/ui/chase/blue.webp"])  # (the police chase's page)
	var dc: Dictionary = (load("res://scripts/drift.gd") as Script).get_script_constant_map()
	for pp: Dictionary in (dc.get("PAPERS", {}) as Dictionary).values():  # (the settings page's paper swatches: read in its first frame, a jolt)
		all.append(String(pp.get("tex", "")))
	if GAME_DRIFT:  # (and the home page's drifting cars, each a big picture of its 64 turns)
		var cars: Dictionary = dc.get("CARS", {})
		for sm: Array in SLIDE_MAPS:
			all.append(String(cars.get(sm[1], {}).get("sheet", "")))
	for path: String in all:
		if not _pics.has(path) and not _asked.has(path) and ResourceLoader.exists(path):
			_asked[path] = true
			ResourceLoader.load_threaded_request(path)


func _top() -> float:
	return Lino.safe_top(self)


func _bottom() -> float:
	return size.y - Lino.safe_bottom(self)


## The bar at the top: back (or the name), and the sheet and settings buttons.
func _bar(title: String, back_to: Callable, ink := false, right := true) -> void:
	var y := _top() + 20.0
	var col := Lino.PAPER if ink else Lino.INK
	if back_to.is_valid():
		Lino.icon(self, "back", Vector2(44, y + 38), 1.0, col)
		var bw := 60.0 + (Lino.width(title, 60) if title != "" else 0.0)
		hits.append([Rect2(0, y - 10, bw + 30, 96), back_to])
		if title != "":
			Lino.text(self, title, Vector2(80, y + 60), 60, col)
			draw_rect(Rect2(24, y + 84, size.x - 48, 4), col)
	else:
		Lino.text(self, title, Vector2(28, y + 56), 46, col)
	if right:
		Lino.icon(self, "maps", Vector2(size.x - 150, y + 38), 1.0, col)
		hits.append([Rect2(size.x - 196, y - 10, 92, 96), func(): _tap(); open("sheet")])
		Lino.icon(self, "gear", Vector2(size.x - 56, y + 38), 1.0, col)
		hits.append([Rect2(size.x - 104, y - 10, 104, 96), func(): _tap(); open("settings")])


## Over the pit (the garage): what is chosen with a way back, the gear, the hold to start, and the car's card. Holding
## anywhere still starts the run (drift.gd home_hold): the button only shows it filling.
func _pit_bar() -> void:
	if modulate.a <= 0.0:
		return  # (the close look of a car, or a swap, has its own)
	var v := size
	var y := _top() + 20.0
	# back (the old label with the way to play and the map belonged to the old layout, and led to the maps)
	Lino.icon(self, "back", Vector2(58, _top() + 70.0), 1.35, Lino.INK)
	hits.append([Rect2(0, _top(), 150, 150), func(): back()])
	var gr := Rect2(v.x - 104, y, 88, 88)
	Lino.icon(self, "gear", gr.get_center(), 1.0, Lino.INK)
	hits.append([gr, func(): _tap(); open("settings")])
	# the car's card
	var b := _bottom()
	var card := Rect2(16, b - 16 - 200, v.x - 32, 200)
	Lino.block(self, card, Lino.INK, 82, {"n": 2})
	var car: String = sp.garage.driven()  # (read fresh: a swap saves the new car after this page opened)
	var pic := Lino.my_pic(car)
	if pic != null:
		var ph := 112.0
		draw_texture_rect(pic, Rect2(card.position + Vector2(14, 18), Vector2(ph * pic.get_width() / pic.get_height(), ph)), false)
	Lino.text(self, Lino.car_name(car), card.position + Vector2(20, 180), Lino.fit(Lino.car_name(car), 50, 200), Lino.PAPER)
	var h: Dictionary = Vehicles.handling(car)
	var rows := [["top speed", float(h["SPEED"]) / 400.0], ["pull", float(h["ACCEL"]) / 200.0], ["grip", float(h["GRIP"]) / 10.0],
		["drift", float(h["FLOW_ANGLE"][1]) / 70.0]]
	var sx := card.position.x + 222.0
	var gw := 118.0
	var bw := card.end.x - gw - 22.0 - (sx + 112.0)
	for i in rows.size():
		var ry := card.position.y + 44.0 + i * 42.0
		Lino.cap(self, rows[i][0], Vector2(sx, ry + 8), 24, Lino.PALE)
		Lino.cuts(self, sx + 112.0, ry - 12, bw, 20, 8, clampf(rows[i][1], 0.0, 1.0) * 8.0, Lino.PAPER, Lino.DIM)
	var gar := Rect2(card.end.x - gw - 14, card.position.y + 16, gw, card.size.y - 32)
	Lino.block(self, gar, Lino.PAPER, 83, {"n": 0})
	Lino.icon(self, "car", gar.get_center() + Vector2(0, -18), 1.2, Lino.INK)
	Lino.cap(self, "garage", gar.get_center() + Vector2(0, 52), 26, Lino.INK, 0)
	hits.append([card, func(): pass])  # (not a place to hold; first, so the garage button over it wins)
	hits.append([gar, func(): show_car(car)])
	# hold to start
	var hr := Rect2(16, card.position.y - 16 - 132, v.x - 32, 132)
	var fill := clampf(float(g.home_hold) / float(g.HOLD_TO_START), 0.0, 1.0)
	Lino.button(self, hr, "hold to start", {"c": Lino.RED, "hold": true, "fill": fill, "z": 76, "s": 84})
	# what the sides do, taking turns with how to start
	var say := "hold anywhere to start" if fmod(t, 8.0) < 4.0 else "left side drifts left, right side right"
	var tw := Lino.small().get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 32.0
	var tg := Rect2((v.x - tw) / 2.0, hr.position.y - 16 - 50, tw, 50)
	Lino.block(self, tg, Lino.INK, 85, {"n": 0})
	Lino.cap(self, say, tg.get_center() + Vector2(0, 9), 26, Lino.PAPER, 0)


# ---------------------------------------------------------------- the cars

## The car page, on one car (from the pit: its garage button, or a parked car tapped).
func show_car(id: String) -> void:
	_tap()
	car_i = maxi(0, Vehicles.ORDER.find(id))
	open("car")


func _cars(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	var ids: Array = Vehicles.ORDER
	var y := _top() + 20.0
	Lino.icon(self, "back", Vector2(44, y + 38), 1.0, Lino.INK)
	hits.append([Rect2(0, y - 10, 110, 96), func(): back()])
	var mine := 0
	var n := ids.size()
	var rw := v.x - 110.0 - 150.0
	for i in n:
		var own := Vehicles.owns(cfg, ids[i])
		mine += 1 if own else 0
		var cw := rw / n
		var r := Rect2(100.0 + i * cw + 3.0, y + 26.0, cw - 6.0, 24.0)
		if i == car_i:
			r = r.grow(5.0)
		draw_rect(r, Lino.GOLD if own else Lino.INK)
	Lino.cap(self, "%d of %d" % [mine, n], Vector2(v.x - 28, y + 50), 26, Lino.MUT, 1)
	for d in [-1, 0, 1]:
		var k: int = car_i + d
		if k < 0 or k >= n:
			continue
		var x: float = slide + d * v.x
		if absf(x) >= v.x:
			continue
		_car_page(ids[k], x, d == 0)


func _car_page(id: String, x: float, here: bool) -> void:
	var v := size
	var own := Vehicles.owns(cfg, id)
	var mine := _car()
	var y := _top() + 104.0
	var nr := Rect2(x + 24, y, v.x - 48, 170)
	Lino.block(self, nr, Lino.INK, 300 + Vehicles.ORDER.find(id))
	var name := Lino.car_name(id)
	Lino.text(self, name, nr.position + Vector2(22, 138), Lino.fit(name, 150, nr.size.x - 44), Lino.PAPER)
	# the car, standing on its shadow
	var b := _bottom()
	var room := (b - 24 - 150 - 24 - 60 - 4 * 64 - 30 - 110) - (nr.end.y + 20)
	var ph := clampf(room, 160.0, 400.0)
	var pic := Lino.car_pic(id, "" if own else "ink")
	var top := nr.end.y + 20.0
	var sh := Rect2(x + 70, top + ph - 26, v.x - 140, 30)
	draw_colored_polygon(PackedVector2Array([sh.position + Vector2(30, 0), Vector2(sh.end.x, sh.position.y), sh.end - Vector2(30, 0), Vector2(sh.position.x, sh.end.y)]), Lino.INK)
	if pic != null:
		var pw := minf(v.x - 60, ph * pic.get_width() / pic.get_height())
		var phh := pw * pic.get_height() / pic.get_width()
		var gone := 0.0
		if here and choose_t >= 0.0:  # (chosen: it drives out to the right)
			gone = 900.0 * pow(clampf((t - choose_t - 0.15) / 0.42, 0.0, 1.0), 2.0)
		draw_texture_rect(pic, Rect2(x + (v.x - pw) / 2 + gone, top + ph - phh - 8, pw, phh), false)
	var ay := top + ph - 10
	if here:
		if car_i > 0:
			draw_polyline(PackedVector2Array([Vector2(36, ay - 18), Vector2(20, ay), Vector2(36, ay + 18)]), Lino.INK, 5.0)
			hits.append([Rect2(0, ay - 50, 70, 100), func(): _swipe(-1)])
		if car_i < Vehicles.ORDER.size() - 1:
			draw_polyline(PackedVector2Array([Vector2(v.x - 36, ay - 18), Vector2(v.x - 20, ay), Vector2(v.x - 36, ay + 18)]), Lino.INK, 5.0)
			hits.append([Rect2(v.x - 70, ay - 50, 70, 100), func(): _swipe(1)])
	# the numbers
	y = top + ph + 30.0
	var sp_: Dictionary = Vehicles.SPECS.get(id, Vehicles.SPECS[Vehicles.STARTER])
	var wheels: String = {"rwd": "rear", "awd": "all four", "awd_r": "all four", "fwd": "front"}.get(sp_["drive"], "")
	var cols := [["%d hp" % int(sp_["hp"]), "power"], ["%s kg" % Vehicles.thousands(int(sp_["mass"])), "weight"],
		[wheels, "driven wheels"], ["%.1f s" % float(sp_["t100"]), "0 to 100"]]
	var cw := (v.x - 48) / 4.0
	for i in 4:
		var cx := x + 24 + i * cw
		Lino.text(self, cols[i][0], Vector2(cx, y + 34), Lino.fit(cols[i][0], 36, cw - 10), Lino.INK)
		Lino.cap(self, cols[i][1], Vector2(cx, y + 60), 22, Lino.MUT)
	draw_rect(Rect2(x + 24, y + 74, v.x - 48, 4), Lino.INK)
	y += 104.0
	var h: Dictionary = Vehicles.handling(id)
	var hm: Dictionary = Vehicles.handling(mine)
	var rows := [["top speed", float(h["SPEED"]), float(hm["SPEED"]), 400.0], ["pull", float(h["ACCEL"]), float(hm["ACCEL"]), 200.0],
		["grip", float(h["GRIP"]), float(hm["GRIP"]), 10.0], ["drift", float(h["FLOW_ANGLE"][1]), float(hm["FLOW_ANGLE"][1]), 70.0]]
	for i in rows.size():
		var ry := y + i * 60.0
		Lino.cap(self, rows[i][0], Vector2(x + 24, ry + 30), 26, Lino.INK)
		Lino.cuts(self, x + 170, ry + 8, v.x - 170 - 24 - 110, 26, 14, clampf(rows[i][1] / rows[i][3], 0.0, 1.0) * 14.0, Lino.INK, Lino.PALE)
		if id != mine:
			var pc := roundi((rows[i][1] / maxf(rows[i][2], 0.001) - 1.0) * 100.0)
			Lino.text(self, ("+%d%%" if pc >= 0 else "−%d%%") % absi(pc), Vector2(x + v.x - 24, ry + 32), 34, Lino.INK if pc >= 0 else Lino.RED, 1)
	y += rows.size() * 60.0
	if id != mine:
		Lino.cap(self, "against your " + Lino.car_name(mine), Vector2(x + v.x - 24, y + 14), 22, Lino.MUT, 1)
	# what you can do with it
	var br := Rect2(x + 24, b - 24 - 150, v.x - 48, 150)
	if own and PICK:
		var down_ := here and choose_t >= 0.0
		Lino.button(self, Rect2(br.position + Vector2(0, 8.0 if down_ else 0.0), br.size), "choose", {"c": Color("a3260f") if down_ else Lino.RED, "z": 110, "s": 310})
		if here:
			hits.append([br, func(): _choose(id)])
		return
	if own:
		Lino.button(self, br, "drive", {"c": Lino.RED, "z": 110, "s": 310})
		if here:
			hits.append([br, func(): _choose(id)])
		return
	var map := ""
	for m: String in Ladder.PRIZE:
		if Ladder.PRIZE[m] == id:
			map = m
	if PICK:  # a car not yet yours: its lock, and where to win it (the design's confirmed showroom)
		var chase: bool = Ways.ON and id == Ways.PRIZE
		var say: String = "win it in the police chase" if chase else "win it " + Ladder.PLACE[map] if map != "" else "on a coming map"
		Lino.block(self, br, Lino.PAPER, 312, {"line": Lino.INK, "lw": 5, "n": 0})
		Lino.icon(self, "lock", Vector2(br.position.x + 58, br.get_center().y - 2), 2.0, Lino.INK)
		Lino.text(self, say, Vector2(br.position.x + 106, br.get_center().y + 20), Lino.fit(say, 60, br.size.x - 106 - (84.0 if map != "" or chase else 24.0)), Lino.INK)
		if chase:
			_arrow(Vector2(br.end.x - 50, br.get_center().y), Lino.INK)
			if here:
				hits.append([br, func():
					_to_getaways()
					_go("maps", 1)])
		if map != "":
			_arrow(Vector2(br.end.x - 50, br.get_center().y), Lino.INK)
			if here:
				hits.append([br, func():
					_tap()
					part = 0
					for i in _pages().size():
						if _pages()[i]["id"] == map:
							map_i = i
					mode_of[map] = 1 if _open(map + "_duel") else 0
					_sync()
					_go("maps", 1)])
		return
	if map == "":
		Lino.block(self, br, Lino.PAPER, 311, {"line": Lino.INK, "lw": 5, "n": 0})
		Lino.text(self, "no race yet", br.get_center() + Vector2(0, 24), 70, Lino.LOCKED, 0)
		return
	var go := Callable()
	if here:
		go = func():
			_tap()
			part = 0
			for i in _pages().size():
				if _pages()[i]["id"] == map:
					map_i = i
			mode_of[map] = 1 if _open(map + "_duel") else 0
			_sync()
			open("maps")
	if _open(map):
		var s: String = "win it " + Ladder.PLACE[map]
		Lino.block(self, br, Lino.PAPER, 312, {"line": Lino.INK, "lw": 5, "n": 0})
		Lino.text(self, s, Vector2(br.position.x + 26, br.get_center().y + 18), Lino.fit(s, 54, br.size.x - 110), Lino.INK)
		_arrow(Vector2(br.end.x - 50, br.get_center().y), Lino.INK)
	else:
		br = br.grow_individual(0, 0, 0, -40)
		var s: String = _cap1(_place_name(map))
		Lino.block(self, br, Lino.INK, 313, {"n": 2})
		Lino.text(self, s, Vector2(br.position.x + 26, br.get_center().y + 20), Lino.fit(s, 60, br.size.x - 110), Lino.PAPER)
		_arrow(Vector2(br.end.x - 50, br.get_center().y), Lino.PAPER)
		Lino.cap(self, "win the duel there", Vector2(x + v.x / 2, br.end.y + 32), 24, Lino.MUT, 0)
	if here:
		hits.append([br, go])


## A frame of the filmed car (art/ui/roll: in00-in73 driving in with its own effect, out00-out08 driving off, floor
## standing). Missing: null.
func _roll(id: String, n: String) -> Texture2D:
	var path := "res://art/ui/roll/%s_%s.webp" % [id, n]
	if not roll_now.has(path):  # (kept only while drawn: in _pics every car's 48 frames stayed, about 77 MB a car)
		roll_now[path] = roll_last[path] if roll_last.has(path) else (load(path) if ResourceLoader.exists(path) else null)
	return roll_now[path]


const LIVE_PX := Vector2i(930, 974)
const CarBake = preload("res://scripts/car_bake.gd")
var roll_now := {}  # the showroom's frames drawn this time and the time before (a texture let go before the screen is painted shows white)
var roll_last := {}


var live_car: LiveCar  # (_live)
var side_done := false  # it was made ready from the garage
var live_side: LiveCar  # the paint page's own (both are seen while one page slides over the other)
var paints: PaintPage  # the page of a car's looks
const LiveCar = preload("res://scripts/ui/live_car.gd")
const PaintPage = preload("res://scripts/ui/paint_page.gd")
const Looks = preload("res://scripts/looks.gd")


## The 3D car the garage shows in place of its film while it wears something, and the paint page; made when first wanted.
func _live(side := false) -> LiveCar:
	if side:
		if live_side == null:
			live_side = LiveCar.new()
			add_child(live_side)
		return live_side
	if live_car == null:
		live_car = LiveCar.new()
		add_child(live_car)
	return live_car


## The paint page of a car, at one of its things if asked for.
func _paint(id: String, kind := "", name := "") -> void:
	paints = PaintPage.new(self, id, kind, name)
	_go("paint", 1)


## The garage: the showroom (the design's V3.PG.show, with v7's "choose"). The design's numbers; above the floor's lower
## edge it is made smaller on a short screen, the dials and the button keep to the bottom.
func _show(v: Vector2) -> void:
	slide = 0.0
	roll_last = roll_now
	roll_now = {}
	var ids: Array = Vehicles.ORDER
	var id: String = ids[car_i]
	var own := Vehicles.owns(cfg, id)
	var top := _top()
	var dy := _bottom() - 1600.0
	var ku := clampf((1126.0 - DIAL_UP + dy - top) / (1126.0 - SHOW_UP), 0.6, 1.0)
	draw_rect(Rect2(Vector2(-mid_x, 0.0), v), STAGE)
	# the car now: driving off (the one before), driving in, standing; after "choose" it drives off
	var a := t - chg_t
	var go := 0.3 if chg_from != "" else 0.0
	var b := a - go
	var frame: Texture2D
	var floor_ := false
	var shown := id
	if chg_from != "" and b < 0.0:
		shown = chg_from
		frame = _roll(chg_from, "out%02d" % mini(8, int(a * 30.0)))
	elif chg_from != "" and b < 73.0 / 30.0:
		var f := b * 30.0
		var k := 0
		for q: int in SHOW_INF:
			if q <= f:
				k = q
		frame = _roll(id, "in%02d" % k)
		floor_ = k >= 12
	else:  # (standing: its floor with the last frame over it; some cars have their body in one, some in the other)
		frame = _roll(id, "in73")
		floor_ = true
	var side_in: Texture2D
	var out_a := t - choose_t - 0.15 if choose_t >= 0.0 else -1.0
	if out_a >= 0.0:
		frame = _roll(id, "out%02d" % mini(8, int(out_a * 30.0))) if out_a < 0.3 else null
		floor_ = false
	# (one that wears something isn't in the film: it is drawn live, moving as the film does)
	var look := Looks.on(cfg, shown)
	var worn: bool = not Looks.plain(look) or look["smoke"] != "" and chg_from != ""
	if chg_from != "" and b < 0.0:
		var coming := Looks.on(cfg, id)
		if not Looks.plain(coming) or coming["smoke"] != "":
			_live().ready_with(id, coming)  # (built while the other drives off)
	if worn and frame != null:
		if out_a < 0.0 or out_a < LiveCar.OUT:
			var off := out_a if out_a >= 0.0 else (a if chg_from != "" and b < 0.0 else -1.0)
			_live().stage(shown, look, b if chg_from != "" else 99.0, off, LIVE_PX, get_process_delta_time())
			frame = live_car.get_texture() if live_car.good == shown else null
			if frame == null and off < 0.0 and (chg_from == "" or b >= LiveCar.OUT):
				side_in = Lino.my_pic(id)  # (until it is built)
	var d := 1.0 if chg_from == "" or b < 0.0 else clampf((b - 0.2) / 0.7, 0.0, 1.0)
	var no := 1.0 - clampf((a - 0.1) / 0.2, 0.0, 1.0) if chg_from != "" and b < 0.0 else (clampf((b - 0.05) / 0.2, 0.0, 1.0) if chg_from != "" else 1.0)
	var bu := 1.0 if chg_from == "" or b < 0.0 else Lino.out3(clampf((b - 0.1) / 0.35, 0.0, 1.0))
	# the wall, the lamp, the name, the people, the floor, the car
	_tf(Vector2(360.0 * (1.0 - ku), top), 0.0, Vector2(ku, ku))
	var P := func(pts: Array) -> PackedVector2Array:
		var o := PackedVector2Array()
		for q: Array in pts:
			o.append(Vector2(q[0], q[1]))
		return o
	var U := SHOW_UP
	_stage_lamps(640.0 - U)
	var name := Lino.car_name(shown)
	Lino.text(self, name, Vector2(360, 596 - U), Lino.fit(name, 300, 640), Color(Lino.PAPER, no), 0)
	var folk := [[24, 700, 1.0, 3], [70, 682, 0.86, 8], [112, 668, 0.74, 12], [610, 668, 0.74, 5], [652, 682, 0.86, 21], [698, 700, 1.0, 9]]
	for i in folk.size():
		var fo: Array = folk[i]
		_person(Vector2(fo[0], float(fo[1]) - U - absf(sin(t * 5.0 + i)) * (6.0 if i % 3 == 0 else 2.0)), fo[2], fo[3])
	var fe := (369.0 + mid_x) / ku  # (the floor reaches both sides of the screen when a short screen scales the stage down)
	draw_colored_polygon(P.call([[360.0 - fe, 643 - U], [90, 636 - U], [230, 643 - U], [400, 637 - U], [560, 644 - U], [360.0 + fe, 638 - U], [360.0 + fe, 1180 - U], [360.0 - fe, 1180 - U]]), Lino.PAPER)
	var cr := Rect2(360.0 - 535.0 * 0.69, 366 - U, 1070.0 * 0.69, 1120.0 * 0.69)
	if floor_:
		var fl := _roll("evo" if worn else id, "floor")  # (the others have their car on it)
		if fl != null:
			draw_texture_rect(fl, cr, false)
	if side_in != null:
		var at: Vector3 = CarBake.SIDE_AT[id]
		var q := cr.size.x / CarBake.FILM.x / at.x
		draw_texture_rect(side_in, Rect2(cr.get_center() - Vector2(at.y, at.z) * q, Vector2(CarBake.SIDE) * q), false)
	if frame != null:
		draw_texture_rect(frame, cr, false)
	draw_colored_polygon(P.call([[360.0 - fe, 1126 - U], [120, 1119 - U], [300, 1127 - U], [470, 1120 - U], [620, 1128 - U], [360.0 + fe, 1121 - U], [360.0 + fe, 1609], [360.0 - fe, 1609]]), STAGE)
	# its paints, wheels and trail
	if Looks.ON and own:
		var pb := Rect2(214, 912, 292, 86)
		var pd := down and not strayed and Rect2(Vector2(360.0 + (pb.position.x - 360.0) * ku + mid_x, top + pb.position.y * ku), pb.size * ku).has_point(press)
		Lino.block(self, pb, Lino.DIM if pd else Lino.INK, 5, {"n": 2})
		for i in 3:
			draw_rect(Rect2(234 + i * 26, 934, 26, 42), [Color("e2993f"), Color("b9301f"), Color("2f66b8")][i])
		Lino.text(self, "paint", Vector2(330, 974), 60, Lino.PAPER)
	# the arrows to the next car
	for side in [[66.0, -1], [654.0, 1]]:
		var x: float = side[0]
		var w: int = side[1]
		var k_ := car_i + w
		if k_ < 0 or k_ >= ids.size():
			continue
		Lino.block(self, Rect2(x - 34, 1030 - U, 68, 68), Lino.INK, w + 5, {"n": 0})
		draw_polyline(PackedVector2Array([Vector2(x - 9 * w, 1046 - U), Vector2(x + 9 * w, 1064 - U), Vector2(x - 9 * w, 1082 - U)]), Lino.PAPER, 9.0)
	_tf(Vector2.ZERO)
	for side in [[66.0, -1], [654.0, 1]]:
		var c := Vector2(360.0 + (float(side[0]) - 360.0) * ku, top + (1064.0 - SHOW_UP) * ku)
		var w: int = side[1]
		hits.append([Rect2(c - Vector2(60, 60), Vector2(120, 120)), func(): _swipe(w)])
	if Looks.ON and own:
		hits.append([Rect2(360.0 - 146.0 * ku, top + 912.0 * ku, 292.0 * ku, 86.0 * ku), func():
			_tap()
			_paint(id)])
	# back, and where this car is among them
	Lino.icon(self, "back", Vector2(58 - mid_x, top + 86), 1.35, Lino.PAPER)
	hits.append([Rect2(-mid_x, top, 150, 160), func(): back()])
	for k in ids.size():  # (the ones there are to win, and after a gap the ones that come later, only outlined)
		var on := k == car_i
		var later := _comes_later(ids[k])
		var dot := Rect2((592.0 - LADDER_CARS * 25.0 if later else 452.0) + k * 25.0, top + 104 - (4 if on else 0), 15, 18 if on else 10)
		if on or not later or Vehicles.owns(cfg, ids[k]):
			draw_rect(dot, Color("ff5a3c") if on else (Lino.GOLD if Vehicles.owns(cfg, ids[k]) else Color("6b6573")))
		else:
			draw_rect(dot, Color("6b6573"), false, 3.0)
	# the dials, and the figures
	var h: Dictionary = Vehicles.handling(id)
	var st := [float(h["SPEED"]) / 400.0, float(h["ACCEL"]) / 200.0, float(h["GRIP"]) / 10.0, float(h["FLOW_ANGLE"][1]) / 70.0]
	var labels := ["top speed", "pull", "grip", "drift"]
	for k in 4:
		var u: float = clampf(st[k], 0.0, 1.0) * Lino.out3(d) + (0.05 * sin(d * 22.0) * (1.0 - d) if d > 0.0 and d < 1.0 else 0.0)
		_dial(Vector2(108 + k * 168, 1200 - DIAL_UP + dy), 52.0, u, labels[k])
	var sp_: Dictionary = Vehicles.SPECS.get(id, Vehicles.SPECS[Vehicles.STARTER])
	var drv := "rear wheel drive" if String(sp_["drive"]) == "rwd" else ("front wheel drive" if String(sp_["drive"]) == "fwd" else "four wheel drive")
	var figs := ["%d hp" % int(sp_["hp"]), "%s kg" % Vehicles.thousands(int(sp_["mass"])), drv]
	for k in 3:
		Lino.cap(self, figs[k], Vector2([48.0, 360.0, 672.0][k], 1334 - DIAL_UP + dy), 28, Lino.PALE, [-1, 0, 1][k])
	# choose, or where it is won
	var br := Rect2(34, 1376 + dy + lerpf(260.0, 0.0, bu), 652, 178)
	if own:
		var down_ := choose_t >= 0.0
		Lino.button(self, Rect2(br.position + Vector2(0, 8.0 if down_ else 0.0), br.size), "choose", {"c": Color("a3260f") if down_ else Lino.RED, "z": 100, "s": 310})
		hits.append([br, func(): _choose(id)])
		return
	var map := ""
	for m: String in Ladder.PRIZE:
		if Ladder.PRIZE[m] == id:
			map = m
	if Ways.ON and id == Ways.PRIZE:
		var how := "win it in the police chase"
		Lino.block(self, br, Lino.PAPER, 4, {"n": 0})
		Lino.icon(self, "lock", Vector2(92, br.position.y + 86), 2.0, Lino.INK)
		Lino.text(self, how, Vector2(140, br.position.y + 110), Lino.fit(how, 60, 470), Lino.INK)
		_arrow(Vector2(648, br.position.y + 89), Lino.INK)
		hits.append([br, func():
			_to_getaways()
			_go("maps", 1)])
		return
	if map == "":  # (no lock: it isn't there to be won yet)
		Lino.block(self, br, STAGE, 4, {"line": Lino.PALE, "n": 0})
		Lino.text(self, "later", Vector2(360, br.position.y + 124), 96, Lino.PALE, 0)
		return
	var say: String = "win it " + Ladder.PLACE[map]
	Lino.block(self, br, Lino.PAPER, 4, {"n": 0})
	Lino.icon(self, "lock", Vector2(92, br.position.y + 86), 2.0, Lino.INK)
	Lino.text(self, say, Vector2(140, br.position.y + 110), Lino.fit(say, 60, 470), Lino.INK)
	_arrow(Vector2(648, br.position.y + 89), Lino.INK)
	hits.append([br, func():
		_tap()
		part = 0
		for i in _pages().size():
			if _pages()[i]["id"] == map:
				map_i = i
		mode_of[map] = 1 if _open(map + "_duel") else 0
		_sync()
		_go("maps", 1)])


const LADDER_CARS := 5  # the starter and the four won in duels, first in Vehicles.ORDER


func _comes_later(id: String) -> bool:
	return id != Vehicles.STARTER and not Ladder.PRIZE.values().has(id)


## One of the people along the showroom's wall (the design's person()).
## The showroom's light (the design's L4): three stage lamps on a rail, leaning in to the middle, their beams
## overlapping over the car so the middle is brightest.
func _stage_lamps(floor_y: float) -> void:
	var warm := Color("ffe9ad")
	var lamps := [[210.0, 22.0], [360.0, 0.0], [510.0, -22.0]]
	for l: Array in lamps:  # (the beams first, under the lamps)
		var x: float = l[0]
		var fx: float = x - sin(deg_to_rad(l[1])) * (floor_y - 90.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 22, 96), Vector2(x + 22, 96), Vector2(fx + 130, floor_y), Vector2(fx - 130, floor_y)]), Color(warm, 0.16))
	var rail := Rect2(120, 30, 480, 12)
	draw_rect(rail, Lino.INK)
	draw_rect(rail, Lino.PAPER, false, 3.0)
	for l: Array in lamps:
		var o := Vector2(l[0], 42.0)
		var r := deg_to_rad(l[1])
		var at := func(q: Vector2) -> Vector2: return o + q.rotated(r)
		var can := PackedVector2Array([at.call(Vector2(-24, -6)), at.call(Vector2(24, -6)), at.call(Vector2(24, 54)), at.call(Vector2(-24, 54))])
		draw_line(at.call(Vector2(0, -6)), at.call(Vector2(0, -20)), Lino.PAPER, 4.0, true)
		draw_colored_polygon(can, Lino.INK)
		var ring := can.duplicate()
		ring.append(can[0])
		draw_polyline(ring, Lino.PAPER, 3.0, true)
		var face := PackedVector2Array()
		for k in 24:
			var a := TAU * k / 24.0
			face.append(at.call(Vector2(0, 54) + Vector2(cos(a) * 22.0, sin(a) * 7.0)))
		draw_colored_polygon(face, warm)


func _person(at: Vector2, k: float, seed_: int) -> void:
	var r := Lino.Rnd.new(seed_)
	var up := r.f() > 0.55
	var ph := r.f() > 0.6
	var c := Color("8d8796")
	var L := func(a: Vector2, b: Vector2) -> void: draw_line(at + a * k, at + b * k, c, 8.0 * k, true)
	draw_circle(at + Vector2(0, -104) * k, 15.0 * k, c)
	L.call(Vector2(0, -88), Vector2(0, -40))
	L.call(Vector2(0, -40), Vector2(-13, 0))
	L.call(Vector2(0, -40), Vector2(14, 0))
	if up:
		L.call(Vector2(0, -76), Vector2(-24, -104))
		L.call(Vector2(0, -76), Vector2(22, -60))
	elif ph:
		L.call(Vector2(0, -76), Vector2(20, -92))
		L.call(Vector2(0, -76), Vector2(22, -84))
		draw_rect(Rect2(at + Vector2(17, -104) * k, Vector2(9, 15) * k), c)
	else:
		L.call(Vector2(0, -76), Vector2(-18, -48))
		L.call(Vector2(0, -76), Vector2(18, -50))


## A stat as a dial (the design's dial): 13 marks lit up to the value, the last ones red, a red needle, its name under it.
func _dial(c: Vector2, r: float, u: float, label: String) -> void:
	draw_circle(c, r, Lino.INK)
	draw_arc(c, r, 0.0, TAU, 48, Lino.PAPER, 4.0, true)
	for i in 13:
		var dg := deg_to_rad(-118.0 + 236.0 * i / 12.0 - 90.0)
		var dv := Vector2(cos(dg), sin(dg))
		var lit := i / 12.0 <= u + 0.001
		draw_line(c + dv * r * 0.66, c + dv * r * 0.88, (Color("ff6a4d") if i > 9 else Lino.PAPER) if lit else Color("57545c"), r * 0.1)
	var q := deg_to_rad(-118.0 + 236.0 * clampf(u, 0.0, 1.0) - 90.0)
	var cs := cos(q)
	var sn := sin(q)
	draw_colored_polygon(PackedVector2Array([c + Vector2(cs, sn) * r * 0.74, c + Vector2(-sn * r * 0.07 - cs * r * 0.16, cs * r * 0.07 - sn * r * 0.16),
		c + Vector2(sn * r * 0.07 - cs * r * 0.16, -cs * r * 0.07 - sn * r * 0.16)]), Color("ff5a3c"))
	draw_circle(c, r * 0.13, Lino.PAPER)
	Lino.cap(self, label, c + Vector2(0, r * 1.46), 27, Lino.PALE, 0)


## Drive this car: back to the pit, where it takes over from the one doing tricks (garage.gd's swap).
func _choose(id: String) -> void:
	if PICK:
		if choose_t >= 0.0:
			return
		_tap()
		choose_t = t
		picked = id
		if id != sp.garage.current():
			sp.garage._drive_this(id)  # (the pit behind takes it too)
		return
	Sfx.ui("ui/start", -8.0)
	Game.vibrate(15)
	open("pit")
	if id != sp.garage.current():
		sp.garage._drive_this(id)


# ---------------------------------------------------------------- home

## The home page (C1's last frame; the film comes in with part 7): ink, the road torn open across it with the picture
## underneath, the name, and the three buttons.
func _home(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.INK)
	var k := v.y / 1600.0
	var tu := Lino.out3(clampf(tear / TEAR, 0.0, 1.0)) if tear >= 0.0 else 0.0
	if SLIDES and tear >= 0.0:
		tu = 1.0  # (the road is there at once: the ink comes in round it)
		if tear < SHEETS[1]:
			_sheets(v, Lino.out3(clampf((tear - SHEETS[0]) / (SHEETS[1] - SHEETS[0]), 0.0, 1.0)))
	var band := PackedVector2Array()
	var ok := false
	if tu >= 1.0 and band_for == v:  # (the finished road, kept: not worked out again every frame)
		band = band_keep
		ok = true
	elif tu > 0.0:
		band = _road_band(k, tu)
		ok = band.size() >= 6 and not Geometry2D.triangulate_polygon(band).is_empty()  # (its first sliver may not be a shape yet)
		if ok and tu >= 1.0:
			band_keep = band
			band_for = v
	if ok and SLIDES and tu >= 1.0:
		_slides(v, k)
	elif ok:
		var pic: Texture2D = film.get_video_texture() if film != null and film.is_playing() else _pic("res://art/ui/home_still.webp")
		var uvs := PackedVector2Array()
		for p in band:
			uvs.append(Vector2(p.x / v.x, p.y / v.y))
		var lp: Texture2D = live.tex() if live != null and live_a > 0.0 else null
		if SLIDES:
			pass
		elif lp == null or live_a < 1.0:
			draw_colored_polygon(band, Color.WHITE, uvs, pic)
		if lp != null:
			draw_colored_polygon(band, Color(1, 1, 1, live_a), uvs, lp)
		if SLIDES:  # (tearing open: the first map, its own edge)
			var e: Array = _edges(slide0, k, tu)
			band = PackedVector2Array(e[0]) + _rev(e[1])
			if band.size() >= 6 and not Geometry2D.triangulate_polygon(band).is_empty():
				draw_colored_polygon(band, Color.WHITE, _slide_uvs(band, v, slide0), _slide_pic(slide0))
			draw_polyline(e[0], Lino.PAPER, 8.0)
			draw_polyline(e[1], Lino.PAPER, 8.0)
		else:
			var edge := band.duplicate()
			edge.append(band[0])
			draw_polyline(edge, Lino.PAPER, 8.0)
		if tu < 1.0:  # (the car tearing it, at its end)
			var a2 := _road_mid(k, tu)
			var a1 := _road_mid(k, maxf(0.0, tu - 0.02))
			var car := Lino.my_top(_car())
			if car != null:
				var cs := 150.0 * k / car.get_height()
				_tf(a2, (a2 - a1).angle() + PI / 2.0, Vector2.ONE * cs)
				draw_texture(car, -car.get_size() / 2.0)
				_tf(Vector2.ZERO)
	var na := Lino.pop(tear - 0.05, 0.25) if tear > 0.05 else 0.0
	var name_x := 0.0
	if SLIDES:
		var ni := Lino.out3(clampf((tear - NAME_IN[0]) / (NAME_IN[1] - NAME_IN[0]), 0.0, 1.0))
		na = 1.0 if ni > 0.0 else 0.0
		name_x = (1.0 - ni) * v.x  # (in from the right)
	if na > 0.0:
		var nk := minf(1.0, k / 0.92)  # (a shorter screen: the road is shorter, so is the name inside it)
		var z1 := Lino.fit("Doodle", 400, 440) * nk
		var z2 := Lino.fit("Drift", 400, 440) * nk
		var at := Vector2(215 + name_x, 486 * k + 40 * nk)
		if NAME_MID:  # (the middle of the two lines, from the tops of the letters to the foot of "Drift", on the middle of the black)
			var mid := Vector2(maxf(Lino.width("Doodle", z1), Lino.width("Drift", z2)) / 2.0, (0.1 * z1 + 0.8 * z1 + 0.83 * z2) / 2.0)
			at = Vector2(HOLE.x * v.x / 720.0 + name_x, HOLE.y * k) - (mid * na).rotated(deg_to_rad(-5.0))
		_tf(at, deg_to_rad(-5.0), Vector2.ONE * na)
		Lino.text(self, "Doodle", Vector2(0, z1 * 0.8), z1, Lino.PAPER)
		Lino.text(self, "Drift", Vector2(0, z1 * 0.8 + z2 * 0.83), z2, Lino.PAPER)
		_tf(Vector2.ZERO)
	var btn_at: float = BUTTONS_AT if SLIDES else TEAR
	if tear < btn_at:
		return
	var b := _bottom()
	var a := Lino.out3(clampf((tear - btn_at) / 0.45, 0.0, 1.0))  # (they rise after the opening only, not each time the page opens)
	var off := (1.0 - a) * 300.0
	var play := Rect2(34, b - 34 - 130 - 16 - 170 + off, v.x - 68, 170)
	Lino.button(self, play, "play" if PARTS else "start", {"c": Lino.RED, "z": 120, "s": 91})
	hits.append([play, func(): _tap(); open("maps")])
	var hw := (v.x - 68 - 16) / 2.0
	var gar := Rect2(34, b - 34 - 130 + off, hw, 130)
	var set_ := Rect2(34 + hw + 16, b - 34 - 130 + off, hw, 130)
	Lino.block(self, gar, Lino.INK, 92, {"line": Lino.PAPER, "lw": 5, "n": 0})
	Lino.icon(self, "car", gar.position + Vector2(64, 65), 1.3, Lino.PAPER)
	Lino.text(self, "garage", gar.position + Vector2(108, 84), Lino.fit("garage", 54, hw - 120), Lino.PAPER)
	Lino.block(self, set_, Lino.INK, 93, {"line": Lino.PAPER, "lw": 5, "n": 0})
	Lino.icon(self, "gear", set_.position + Vector2(60, 65), 1.1, Lino.PAPER)
	Lino.text(self, "settings", set_.position + Vector2(104, 84), Lino.fit("settings", 50, hw - 116), Lino.PAPER)
	hits.append([gar, func():
		_tap()
		if PICK:
			car_from = "home"
			car_i = maxi(0, Vehicles.ORDER.find(_car()))
			open("car")
		else:
			open("pit")])
	hits.append([set_, func(): _tap(); open("settings")])


# ---------------------------------------------------------------- H1: the maps take turns in the road (SLIDES)

## Straight after the opening: its last picture on the whole screen, and the ink coming in over it from both sides
## (u 0-1), each sheet with a torn edge; the road is drawn over it afterwards (the same picture: a hole).
func _sheets(v: Vector2, u: float) -> void:
	var tex := _slide_pic(slide0)
	var full := PackedVector2Array([Vector2.ZERO, Vector2(v.x, 0), v, Vector2(0, v.y)])
	draw_colored_polygon(full, Color.WHITE, _slide_uvs(full, v, slide0), tex)
	for side in [-1.0, 1.0]:
		var r := Lino.Rnd.new(31 if side < 0 else 57)
		var x := lerpf(-60.0, v.x * 0.5 + 12.0, u) if side < 0 else lerpf(v.x + 60.0, v.x * 0.5 - 12.0, u)
		var out_x := -120.0 if side < 0 else v.x + 120.0
		var pts := PackedVector2Array([Vector2(out_x, -20)])
		var n := 30
		for j in n + 1:
			pts.append(Vector2(x + (r.f() - 0.5) * 22.0 * side, -20.0 + (v.y + 40.0) * j / n))
		pts.append(Vector2(out_x, v.y + 20.0))
		draw_colored_polygon(pts, Lino.INK)


## The opening shows a different map each start (kept in the save).
## A map's painted picture; only the two in use are kept (each is big).
func _slide_pic(i: int) -> Texture2D:
	var path := _slide_path(i)
	if not slide_pics.has(path):
		var st := _slide_at()
		for p2: String in slide_pics.keys():
			if p2 != _slide_path(st[0]) and (int(st[1]) < 0 or p2 != _slide_path(st[1])):
				slide_pics.erase(p2)  # (one no longer in the road)
		var got: Variant = null
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			got = ResourceLoader.load_threaded_get(path)  # (asked for while the map before it stood: ready, or waited for)
		slide_pics[path] = got if got is Texture2D else load(path)
	return slide_pics[path]


func _slide_path(i: int) -> String:
	return "res://art/ui/home/s_%s.webp" % SLIDE_MAPS[i][0]


## Which map is in the road now, the next one (-1: none crossing), how far the car is (0-1) and which way it goes.
func _slide_at() -> Array:
	var n := SLIDE_MAPS.size()
	var k := int(floor(slide_t / (SLIDE_HOLD + SLIDE_CROSS)))
	var u := slide_t - k * (SLIDE_HOLD + SLIDE_CROSS)
	var cur := (slide0 + k) % n
	if u < SLIDE_HOLD:
		return [cur, -1, 0.0, false]
	return [cur, (cur + 1) % n, (u - SLIDE_HOLD) / SLIDE_CROSS, k % 2 == 1]


## The picture's place for these screen points: covering the screen, drifting a few pixels and breathing a little.
func _slide_uvs(pts: PackedVector2Array, v: Vector2, i: int) -> PackedVector2Array:
	var tex := _slide_pic(i)
	var r: Rect2 = preload("res://scripts/ui/intro.gd").cover(tex, v)
	var a := home_t * 0.11
	var dw := smoothstep(0.0, 2.5, slide_t)  # (from the opening's still picture, without a jump)
	var z := 1.0 + (0.06 + 0.02 * sin(a)) * dw
	var off := Vector2(-18.0 * sin(a * 0.7), -26.0 * cos(a * 0.5) - 20.0) * (v.x / 720.0) * dw
	var c := v / 2.0
	var out := PackedVector2Array()
	for q in pts:
		var w := (q - c - off) / z + c
		out.append((w - r.position) / r.size)
	return out


## The road's two torn edges for map i (each map its own tear), as far as `upto`.
func _edges(i: int, k: float, upto := 1.0) -> Array:
	var mid := PackedVector2Array()
	for j in 49:
		var u := j / 48.0
		if u > upto:
			mid.append(_road_mid(k, upto))
			break
		mid.append(_road_mid(k, u))
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var r := Lino.Rnd.new(9 + i * 13)
	for j in mid.size():
		var d := (mid[mini(j + 1, mid.size() - 1)] - mid[maxi(j - 1, 0)]).normalized()
		var nn := Vector2(-d.y, d.x)
		a.append(mid[j] + nn * (86.0 * k + r.f() * 22.0 * k))
		b.append(mid[j] - nn * (86.0 * k + r.f() * 22.0 * k))
	return [a, b]


static func _rev(p: PackedVector2Array) -> PackedVector2Array:
	var o := p.duplicate()
	o.reverse()
	return o


## Part of the road (points i0 to i1 of its edges, cut at fractions) filled with map m's picture.
func _road_part(ea: Array, f0: float, f1: float, m: int, v: Vector2) -> void:
	if f1 - f0 <= 0.001:
		return
	var a := _cut(ea[0], f0, f1)
	var b := _cut(ea[1], f0, f1)
	var poly := a + _rev(b)
	if poly.size() < 4 or Geometry2D.triangulate_polygon(poly).is_empty():
		return
	draw_colored_polygon(poly, Color.WHITE, _slide_uvs(poly, v, m), _slide_pic(m))
	draw_polyline(a, Lino.PAPER, 8.0)
	draw_polyline(b, Lino.PAPER, 8.0)


## The points of a line from fraction f0 to f1 of the way along it (its 48 steps), the ends in between points.
static func _cut(l: PackedVector2Array, f0: float, f1: float) -> PackedVector2Array:
	var n := l.size() - 1
	var out := PackedVector2Array()
	var x0 := f0 * n
	var x1 := f1 * n
	out.append(l[int(floor(x0))].lerp(l[mini(n, int(floor(x0)) + 1)], x0 - floor(x0)))
	for j in range(int(floor(x0)) + 1, int(ceil(x1))):
		out.append(l[j])
	out.append(l[int(floor(x1))].lerp(l[mini(n, int(floor(x1)) + 1)], x1 - floor(x1)) if x1 < n else l[n])
	return out


## The road open: the map in it, or a car drifting through with the next map torn open behind it (the design's slides()).
func _slides(v: Vector2, k: float) -> void:
	var st := _slide_at()
	var cur: int = st[0]
	var nx: int = st[1]
	var ec: Array = _edges(cur, k)
	if nx < 0:
		_road_part(ec, 0.0, 1.0, cur, v)
		return
	var e := smoothstep(0.0, 1.0, float(st[2]))
	var fw: bool = st[3]
	var pos := lerpf(-0.04, 1.04, e) if fw else lerpf(1.04, -0.04, e)
	var pc := clampf(pos, 0.0, 1.0)
	var en: Array = _edges(nx, k)
	if fw:  # (behind the car: the next map, with its own fresh edge)
		_road_part(en, 0.0, pc, nx, v)
		_road_part(ec, pc, 1.0, cur, v)
	else:
		_road_part(ec, 0.0, pc, cur, v)
		_road_part(en, pc, 1.0, nx, v)
	if GAME_DRIFT:
		_drift_car(k, pc, e, fw, nx)
		return
	# smoke behind it, then the car, sideways into the bend
	var sm := Lino.Rnd.new(int(slide_t * 3.0))
	for j in range(11, 0, -1):
		var w := pc - j * 0.018 if fw else pc + j * 0.018
		if w < 0.0 or w > 1.0:
			continue
		var at := _road_mid(k, w)
		var g2 := Lino.Rnd.new(j + int(w * 80.0))
		var rr := (14.0 + j * 3.6) * k
		draw_circle(at + Vector2((g2.f() - 0.5) * 46.0, (g2.f() - 0.5) * 40.0) * k, rr, Color(Lino.PAPER, maxf(0.1, 0.9 - j * 0.075)))
	sm = null
	var p := _road_mid(k, pc)
	var d := _road_mid(k, minf(1.0, pc + 0.01)) - _road_mid(k, maxf(0.0, pc - 0.01))
	var an := d.angle() + (0.0 if fw else PI)
	var slip := deg_to_rad((1.0 if fw else -1.0) * (28.0 + 10.0 * sin(e * 7.0)))
	var car := Lino.top_pic(SLIDE_MAPS[nx][1])
	if car != null:
		var cs := 192.0 * k / maxf(car.get_width(), car.get_height())
		_tf(p, an + PI / 2.0 + slip, Vector2.ONE * cs)
		draw_texture(car, -car.get_size() / 2.0)
		_tf(Vector2.ZERO)


## The car through the home page as it drifts in the game (drift.gd _draw_top): its own picture of the 64 turns, its
## shadow, the nose into the bend at a steady angle, dark tyre marks from its back wheels and pale tyre smoke.
func _drift_car(k: float, pc: float, e: float, fw: bool, nx: int) -> void:
	var id: String = SLIDE_MAPS[nx][1]
	var sh := _sheet_of(id)
	var sgn := -1.0 if fw else 1.0  # (forward the road turns left: the nose points left of the way it goes)
	var len_ := 150.0 * k  # the car's length on the screen
	var gone := 1.0 - smoothstep(0.82, 1.0, e)  # (marks and smoke thin away as it leaves)
	var back := 1.0 if fw else -1.0  # (the road behind it)
	# the tyre marks: both back wheels, from where it came, darker nearer the car
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for q in 26:
			var w := pc - back * q * 0.006
			if w < 0.0 or w > 1.0:
				break
			var f := Vector2.from_angle(_drift_h(k, w, fw, sgn))
			pts.append(_road_mid(k, w) - f * len_ * 0.3 + f.orthogonal() * side * len_ * 0.2)
			cols.append(Color(0.09, 0.09, 0.11, 0.72 * (1.0 - q / 25.0) * gone))
		if pts.size() >= 2:
			draw_polyline_colors(pts, cols, 5.0 * k, true)
	var p := _road_mid(k, pc)
	var hd := _drift_h(k, pc, fw, sgn)
	# the car's shadow, then the car
	if sh.is_empty():
		var tp := Lino.top_pic(id)
		if tp != null:
			var cs := len_ / maxf(tp.get_width(), tp.get_height())
			_tf(p, hd + PI / 2.0, Vector2.ONE * cs)
			draw_texture(tp, -tp.get_size() / 2.0)
			_tf(Vector2.ZERO)
	else:
		var tex: Texture2D = sh[0]
		var px: float = sh[1]
		var i := int(roundf(fposmod(hd, TAU) / TAU * 64.0)) % 64
		var rest := wrapf(hd - TAU * i / 64.0, -PI, PI)
		var src := Rect2((i % 8) * px, (i / 8) * px, px, px)
		var sz := Vector2.ONE * px * len_ / float(sh[2])
		_tf(p + Vector2(-6, 8) * k, rest)
		draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), src, Color(0.1, 0.08, 0.05, 0.28))
		_tf(p, rest)
		draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), src)
		_tf(Vector2.ZERO)
	# the tyre smoke: pale puffs from the back wheels, growing and thinning as they are left behind
	for j in range(1, 12):
		var w := pc - back * j * 0.012
		if w < 0.0 or w > 1.0:
			continue
		var f2 := Vector2.from_angle(_drift_h(k, w, fw, sgn))
		var g2 := Lino.Rnd.new(j * 7 + nx)
		var at := _road_mid(k, w) - f2 * len_ * 0.36 + f2.orthogonal() * (g2.f() - 0.5) * len_ * 0.5
		var age := j / 11.0
		draw_circle(at, (12.0 + 34.0 * age) * k, Color(0.95, 0.95, 0.96, (0.55 * (1.0 - age) + 0.06) * gone), true, -1.0, true)


## Where the drifting car points at w along the road: the way it goes, turned into the bend.
func _drift_h(k: float, w: float, fw: bool, sgn: float) -> float:
	var d := _road_mid(k, minf(1.0, w + 0.01)) - _road_mid(k, maxf(0.0, w - 0.01))
	return d.angle() + (0.0 if fw else PI) + sgn * deg_to_rad(34.0 + 6.0 * sin(w * PI))


static var _car_sheets := {}


## The car's picture of its 64 turns (drift.gd CARS), its cell size, and the car's length in it; empty if none.
func _sheet_of(id: String) -> Array:
	if not _car_sheets.has(id):
		var cars: Dictionary = (load("res://scripts/drift.gd") as Script).get_script_constant_map().get("CARS", {})
		var c: Dictionary = cars.get(id, {})
		_car_sheets[id] = [_pic(c["sheet"]), float(c["px"]), float(c.get("painted", c["px"]))] if c.has("sheet") and ResourceLoader.exists(c["sheet"]) else []
	return _car_sheets[id]


## The road through the home page (the design's road 3, 96 wide), as one band of points, top edge out and bottom edge back.
func _road_band(k: float, upto := 1.0) -> PackedVector2Array:
	var mid := PackedVector2Array()
	for i in 49:
		var u := i / 48.0
		if u > upto:
			mid.append(_road_mid(k, upto))
			break
		mid.append(_road_mid(k, u))
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var r := Lino.Rnd.new(9)
	for i in mid.size():
		var d := (mid[mini(i + 1, mid.size() - 1)] - mid[maxi(i - 1, 0)]).normalized()
		var n := Vector2(-d.y, d.x)
		a.append(mid[i] + n * (86.0 * k + r.f() * 20.0 * k))
		b.append(mid[i] - n * (86.0 * k + r.f() * 20.0 * k))
	b.reverse()
	return a + b


## A point along the middle of that road, u 0-1.
func _road_mid(k: float, u: float) -> Vector2:
	var c1 := [Vector2(820, 120), Vector2(420, 40), Vector2(40, 110), Vector2(50, 530)]
	var c2 := [Vector2(50, 530), Vector2(60, 960), Vector2(420, 1010), Vector2(880, 950)]
	var c: Array = c1 if u < 0.5 else c2
	var s := u * 2.0 if u < 0.5 else u * 2.0 - 1.0
	return _bez(c, s) * Vector2(size.x / 720.0, k)


static func _bez(c: Array, s: float) -> Vector2:
	var u := 1.0 - s
	return u * u * u * (c[0] as Vector2) + 3.0 * u * u * s * (c[1] as Vector2) + 3.0 * u * s * s * (c[2] as Vector2) + s * s * s * (c[3] as Vector2)


# ---------------------------------------------------------------- the map pages

## The map pages (the design's V.PG.home with V5's picture and kit, and V3's locked and coming-soon pages). Laid out in
## the design's own 720 x 1600 numbers: the top keeps them; from the name down everything sits as far from the bottom as
## in the design; on a shorter screen the picture and its kit get smaller.
const PX := 90.0  # the picture: 540 wide at (90, 108); its neighbours 460 wide, 540 to each side
const PY := 108.0
const PW := 540.0
const KY := 586.0  # the kit: 420 x 150 at (150, 586)
const SHUT_FILL := Color("e9e3d5")
const SHUT_LINE := Color("b9b3a6")
const SHUT_TEXT := Color("857f73")
const RUBBER := Color("77727c")
const STEP_GREY := Color("cfc8b8")
var sel_from := {}  # map id -> the row chosen before (its block shrinks back)
var sel_at := {}  # map id -> when the chosen row last changed (the car slides in)


## How far the design's lower half is moved (0 on a 720 x 1600 screen), and the picture's scale.
func _dy() -> float:
	return _bottom() - 1600.0


func _pic_k() -> float:
	return clampf((740.0 + _dy() - 4.0 - (_top() + PY)) / 628.0, 0.3, 1.0)


func _maps(v: Vector2) -> void:
	draw_rect(Rect2(Vector2(-mid_x, 0.0), v), Lino.PAPER)
	if _switching():  # (maps <-> arcade: only the middle slides; the bar and the button stay)
		var e := _ten((t - sw_t0) / SW_LEN)
		var dir := 1.0 if part == 1 else -1.0
		var h0 := hits.size()
		var keep_p := part
		var keep_i := map_i
		part = sw_from
		map_i = int(part_i[sw_from])
		pg_x = -v.x * e * dir
		_tf(Vector2.ZERO)
		_maps_mid(v)
		part = keep_p
		map_i = keep_i
		hits.resize(h0)
		pg_x = v.x * (1.0 - e) * dir
		_tf(Vector2.ZERO)
		_maps_mid(v)
		pg_x = 0.0
		_tf(Vector2.ZERO)
	else:
		_maps_mid(v)
	# the button's words and the dots belong to the part the middle is leaving until it is half way over
	var keep_part := part
	var keep_at := map_i
	if _switching() and _ten((t - sw_t0) / SW_LEN) < 0.5:
		part = sw_from
		map_i = int(part_i[sw_from])
	_fixed_btn(v)
	# the dots
	var n := _pages().size()
	var by := _bottom() - 34.0
	for i in n:
		var bx := 360.0 - n * 17.0 + i * 34.0
		if i == map_i:
			Lino.block(self, Rect2(bx - 6, by, 38, 12), Lino.INK, 3, {"n": 0})
		else:
			draw_rect(Rect2(bx, by + 2, 22, 8), Color("c4bdad"))
	part = keep_part
	map_i = keep_at
	if SIDE_ARROWS:
		_side_arrows()
	_bar_maps()


const SW_LEN := 0.5  # s the middle takes to slide over to the other part
var sw_t0 := -9.0


const SIDE_ARROWS := true  # faint arrows at the picture's sides: there is a page that way (the design's G1, softA); false: only the dots


## The faint arrows: a thin ink chevron on a paper circle, where a page is that way; a tap goes there.
func _side_arrows() -> void:
	var y := _top() + PY + (394.0 - PY) * _pic_k()
	var n := _pages().size()
	for d in [-1, 1]:
		var k: int = map_i + d
		if k < 0 or k >= n:
			continue
		var c := Vector2(30.0 if d < 0 else 690.0, y)
		draw_circle(c, 30.0, Color(Lino.PAPER, 0.8 * 0.55), true, -1.0, true)
		var q := c + Vector2(2.0 * d, 0)
		var k2 := 0.75
		draw_polyline(PackedVector2Array([q + Vector2(-9 * d, -22) * k2, q + Vector2(11 * d, 0) * k2, q + Vector2(-9 * d, 22) * k2]), Color(Lino.INK, 0.55), 9.0 * k2, true)
		for e in [q + Vector2(-9 * d, -22) * k2, q + Vector2(11 * d, 0) * k2, q + Vector2(-9 * d, 22) * k2]:
			draw_circle(e, 4.5 * k2, Color(Lino.INK, 0.55), true, -1.0, true)  # (round caps)
		if not _switching():
			hits.append([Rect2(c - Vector2(45, 70), Vector2(90, 140)), func(): _swipe(d)])


func _switching() -> bool:
	return PARTS and sw_from >= 0 and t - sw_t0 < SW_LEN


static func _ten(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return 4.0 * u * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 3.0) / 2.0


## The button at the foot: the page nearest the middle says what it does ("drive", "go to …", the coming-soon line).
func _fixed_btn(v: Vector2) -> void:
	var c := clampi(roundi(map_i - slide / v.x), 0, _pages().size() - 1)
	var here := c == map_i and absf(slide) < 1.0 and not _switching()
	var pg: Dictionary = _pages()[c]
	var id: String = pg["id"]
	var dr := Rect2(34, 1384 + _dy(), 652, 158) if not _hard(id) else Rect2(34, 1392 + _dy(), 652, 150)
	if id == "soon":
		var line := "more maps are on the way" if SOON_DATE == "" else "next map, " + SOON_DATE
		Lino.block(self, dr, Lino.GOLD, 5, {"n": 4})
		Lino.text(self, line, Vector2(360, dr.position.y + 102), Lino.fit(line, 72, 600), Lino.INK, 0)
	elif not _open(id):
		Lino.button(self, dr, "go to " + _place_name(_last_open()), {"c": Pages.PRESSED if here and _on_it(dr) else Lino.RED, "z": 84})
		if here:
			hits.append([dr, _go_open])
	else:
		Lino.button(self, dr, "drive", {"c": Pages.PRESSED if here and _on_it(dr) else Lino.RED, "z": 108})
		if here:
			hits.append([dr, _drive])


## The newest map that is open.
func _last_open() -> String:
	var at: String = Ladder.ORDER[0]
	for m: String in Ladder.ORDER:
		if _open(m):
			at = m
	return at


## A locked map's button: to the newest open one.
func _go_open() -> void:
	_tap()
	var prev := _last_open()
	var to_i := 0
	for i in _pages().size():
		if _pages()[i]["id"] == prev:
			to_i = i
	slide = (map_i - to_i) * -size.x
	map_i = to_i
	_sync()
	_start_drawing()


## The middle of the map page: the pictures, and each page's name and rows.
func _maps_mid(v: Vector2) -> void:
	var p := map_i - slide / v.x
	var k := _pic_k()
	# the pictures: the one in the middle big, its neighbours smaller at the sides
	for j in range(map_i - 2, map_i + 3):
		if j < 0 or j >= _pages().size():
			continue
		var d := j - p
		if absf(d) > 1.9:
			continue
		var small := minf(1.0, absf(d))
		var w := lerpf(PW, 460.0, small) * k
		var y := _top() + PY + (176.0 - PY) * small * k  # (the top stays under the bar on short screens: only the size shrinks, _pic_k)
		var x := 360.0 + d * 540.0 * k - w / 2.0
		var r := Rect2(x, y, w, w)
		var id: String = _pages()[j]["id"]
		var here := j == map_i and absf(slide) < 1.0
		if id == "soon":
			_pic_in(_pic("res://art/ui/maps/m_soon1.webp"), r, v)
		elif not _open(id):
			_pic_in(_pic(_fade_of(id)), r, v)
		elif here and draw_map != null and draw_map.id == id:
			pass  # (drawn with its kit and tools, below)
		elif id == "chase_run" and _prize_left():
			_prize_in(r, v)
		else:
			_pic_in(_pic(String(_pages()[j].get("pic", "res://art/ui/maps/m_%s.webp" % id))), r, v)
			if r.end.x > -mid_x and r.position.x < v.x - mid_x:  # (checkpoint rush: a small pump beside each station, by the road)
				var sk := w / 600.0
				for pm: Vector2 in _pages()[j].get("pumps", []):
					var c := r.position + pm * sk
					Lino.block(self, Rect2(c - Vector2(27, 27) * sk, Vector2(54, 54) * sk), Lino.INK, 9, {"n": 3, "line": Lino.PAPER, "lw": 3.0 * sk})
					Lino.icon(self, "pump", c, 1.05 * sk, Lino.PAPER)
	for d in [-1, 0, 1]:
		var kk: int = map_i + d
		if kk < 0 or kk >= _pages().size():
			continue
		var x: float = slide + d * v.x
		if absf(x) >= v.x:
			continue
		_map_page(kk, x, d == 0)
	if warm_k < _pages().size():  # each map's page drawn once off the screen, one a frame, as this page opens: drawn first
		var h := hits.size()  # when swiped to, its writing and pictures were a stutter on a phone
		_map_page(warm_k, v.x * 3.0, false)
		hits.resize(h)
		warm_k += 1


## A neighbour's picture, cut at the page's sides: while the page slides over another, what
## hangs past its side was drawn over that page.
func _pic_in(tex: Texture2D, r: Rect2, v: Vector2, col := Color.WHITE) -> void:
	if tex == null:
		return
	var a := maxf(r.position.x, -mid_x)
	var b := minf(r.end.x, v.x - mid_x)
	if b <= a:
		return
	var ts := tex.get_size()
	var src := Rect2((a - r.position.x) / r.size.x * ts.x, 0.0, (b - a) / r.size.x * ts.x, ts.y)
	draw_texture_rect_region(tex, Rect2(a, r.position.y, b - a, r.size.y), src, col)


## The police chase's page while its getaways still have the Okami to give.
func _prize_left() -> bool:
	return Ways.ON and Ways.done(cfg) < Ways.WAYS.size()


## Its picture until then: that car, in the siren's paint (r: where the picture goes; the drawing's numbers are for one 540 wide at (90, 108)).
func _prize_in(r: Rect2, v: Vector2) -> void:
	var k := r.size.x / PW
	var o := r.position - Vector2(90.0, PY) * k
	var z := 330.0 * 1.42 * k
	for e: Array in [["red", -74.0, 0.78], ["blue", 74.0, 0.42]]:
		_pic_in(_pic("res://art/ui/chase/%s.webp" % e[0]), Rect2(o + Vector2(360.0 + float(e[1]) * 1.42, 372.0) * k - Vector2(z, z) * 0.5, Vector2(z, z)), v, Color(1, 1, 1, e[2]))
	var car := Lino.car_pic(Ways.PRIZE)
	if car != null:
		_pic_in(car, Rect2(o + Vector2(96.0, 196.0) * k, Vector2(540.0, 540.0 * car.get_height() / car.get_width()) * k), v)


## How much the getaway is the chosen one of the two (it goes over in 0.22 s).
func _getaway_w(id: String) -> float:
	var chosen := int(mode_of.get(id, 0))
	var f := Lino.out3(clampf((t - float(sel_at.get(id, -9.0))) / 0.22, 0.0, 1.0)) if int(sel_from.get(id, chosen)) != chosen else 1.0
	return f if chosen == 0 else 1.0 - f


## The two ways to play it (drawings: phase5-getaways): the getaway to drive now with what the five win under it, and the endless chase.
func _chase_rows(id: String, x: float, dy: float, here: bool) -> void:
	var chosen := int(mode_of.get(id, 0))
	var left := _prize_left()
	var w := _getaway_w(id)
	var u := minf(clampf((t - float(sel_at.get(id, -9.0)) - 0.06) / 0.6, 0.0, 1.0), clampf((t - car_in_at) / 0.65, 0.0, 1.0))
	if left and w > 0.02:
		var h := 84.0 * w
		var r := Rect2(x + 34, 1080.0 + dy - (1.0 - w) * 40.0, 652, h)
		Lino.block(self, r, Lino.GOLD, 6, {"n": 3})
		if w > 0.9:
			var pic := Lino.car_pic(Ways.PRIZE)
			if pic != null:
				draw_texture_rect(pic, Rect2(x + 44, r.position.y - 2, 132, 132.0 * pic.get_height() / pic.get_width()), false)
			var s := "five getaways win the " + Lino.car_name(Ways.PRIZE)
			Lino.text(self, s, Vector2(x + 186, r.position.y + 51), Lino.fit(s, 42, 480), Lino.INK)
	_row(id, "getaway", 0, Rect2(x + 34, 936.0 + dy, 652, lerpf(108.0, 150.0, w)), w, u if chosen == 0 else 1.0, chosen == 0, here)
	_row(id, "chase", 1, Rect2(x + 34, lerpf(1064.0, 1184.0 if left else 1108.0, w) + dy, 652, lerpf(150.0, 108.0, w)), 1.0 - w, u if chosen == 1 else 1.0, chosen == 1, here)
	Lino.cap(self, "Ring full: caught. Red line: wrecked." if chosen == 0 else "Two minutes free pays 3,000 points.", Vector2(x + 360, 1350.0 + dy), 28, Lino.INK, 0)


## The top: back and settings only (the design's topBar).
func _bar_maps() -> void:
	var y := _top() + 70.0
	Lino.icon(self, "back", Vector2(58 - mid_x, y), 1.35, Lino.INK)
	hits.append([Rect2(-mid_x, y - 60, 140, 120), func(): _tap(); open("home")])
	if PARTS:
		_part_switch()
	Lino.icon(self, "gear", Vector2(size.x - mid_x - 60, y), 1.3, Lino.INK)
	hits.append([Rect2(size.x - mid_x - 130, y - 60, 130, 120), func(): _tap(); open("settings")])
	if PICK:  # your car, in a small block left of the settings: the garage
		var cr := Rect2(506, _top() + 30.0, 96, 80)
		Lino.block(self, cr, Lino.INK, 7, {"n": 2})
		var tex := Lino.my_top(_car())
		if tex != null:
			_tf(cr.get_center(), PI * 0.5, Vector2.ONE * 80.0 / maxf(tex.get_width(), tex.get_height()))
			draw_texture(tex, -tex.get_size() / 2.0)
			_tf(Vector2.ZERO)
		hits.append([cr.grow_individual(10, 20, 0, 20), func():
			_tap()
			car_from = "maps"
			car_i = maxi(0, Vehicles.ORDER.find(_car()))
			_go("car", 1)])


## The switch between the two parts (the design's sw()): a paper block, the chosen half in ink, the ink sliding over.
func _part_switch() -> void:
	var r := Rect2(128, _top() + 30.0, 360, 76)
	var hw := r.size.x / 2.0
	var e := float(part)
	if _switching():  # (its ink slides over to the other half as the middle slides)
		e = lerpf(float(sw_from), float(part), _ten((t - sw_t0) / 0.3))
	Lino.block(self, r, Lino.PAPER, 6, {"line": Lino.INK, "lw": 4.0})
	Lino.block(self, Rect2(r.position.x + 5 + e * (hw - 4), r.position.y + 5, hw - 6, r.size.y - 10), Lino.INK, 8, {"n": 2})
	var labs := ["maps", "arcade"]
	for i in 2:
		var lab: String = labs[i]
		var lit := clampf(1.0 - absf(e - float(i)) * 2.0 + 0.5, 0.0, 1.0)  # (how much the ink covers it: never paper on paper mid-slide)
		Lino.text(self, lab, Vector2(r.position.x + hw * i + hw / 2.0, r.position.y + r.size.y / 2.0 + 15.0), Lino.fit(lab, 40, hw - 24), Lino.INK.lerp(Lino.PAPER, lit), 0)
		var half := Rect2(r.position.x + hw * i, r.position.y - 20, hw, r.size.y + 40)
		if i == part:
			hits.append([half, func(): pass])
		else:
			hits.append([half, func(): _part_to(i)])


## The other part: its own row slides in over this one (as the pages do), on its own last page.
func _part_to(np: int) -> void:
	if np == part or _switching() or tr_from != "" and _tr_e() < 1.0:
		return
	_tap()
	part_i[part] = map_i
	var was := part
	part = np
	map_i = clampi(int(part_i[np]), 0, _pages().size() - 1)
	slide = 0.0
	_sync()
	sw_from = was
	sw_t0 = t
	_start_drawing()
	queue_redraw()


func _fade_of(id: String) -> String:
	var f := "res://art/ui/maps/m_%s_fade.webp" % id
	return f if ResourceLoader.exists(f) else "res://art/ui/maps/m_%s_grey.webp" % id


func _pic_rect(x: float) -> Rect2:
	var k := _pic_k()
	return Rect2(x + 360.0 - PW * k / 2.0, _top() + PY, PW * k, PW * k)


func _kit_rect(x: float) -> Rect2:
	var k := _pic_k()
	return Rect2(x + 360.0 - 210.0 * k, _top() + PY + (KY - PY) * k, 420.0 * k, 150.0 * k)


func _map_page(k: int, x: float, here: bool) -> void:
	var p: Dictionary = _pages()[k]
	var id: String = p["id"]
	var dy := _dy()
	if id == "soon":
		_soon(x, dy)
		return
	if not _open(id):
		_locked(k, x, dy)
		return
	var pr := _pic_rect(x)
	var kr := _kit_rect(x)
	var drawing := here and draw_map != null and draw_map.id == id
	if drawing:
		var sl := Vector2(pg_x + mid_x, 0.0)  # (it sets its own transforms: given the page's slide, and the page's put back after)
		draw_map.draw(self, Rect2(pr.position + sl, pr.size), Rect2(kr.position + sl, kr.size))  # (the picture, the kit and the tools at work)
		_tf(Vector2.ZERO)
	elif here and tools_for == id:
		_put_down(id, kr, t - tools_t0 - 0.2)
	elif id == "chase_run":  # (two crossed pencils, the siren's colours)
		for e: Array in [["blue", 396.0, 671.0, 7.0, 0.82], ["red", 380.0, 692.0, -5.5, 0.76]]:
			var pen := _pic("res://art/ui/maps/t_winter_%s.webp" % e[0])
			var kk := kr.size.x / 420.0
			var w := (456.0 if e[0] == "blue" else 543.0) * float(e[4]) * kk
			_tf(Vector2(x + 360.0 + (float(e[1]) - 360.0) * kk, kr.position.y + (float(e[2]) - KY) * kk), deg_to_rad(float(e[3])), Vector2.ONE * w / pen.get_width())
			draw_texture(pen, -pen.get_size() / 2.0)
		var tag := _getaway_w(id) if _prize_left() else 0.0  # (endless doesn't win it: gone with the gold strip)
		if tag > 0.02:
			var pk := pr.size.x / PW
			_tf(pr.position + Vector2(520.0 - 90.0, 590.0 - PY - 22.0) * pk, deg_to_rad(-5.0), Vector2.ONE * pk * tag)
			Lino.block(self, Rect2(-150, -38, 300, 76), Lino.GOLD, 5, {"n": 2, "line": Lino.INK, "lw": 5.0})
			Lino.text(self, "win this car", Vector2(0, 18), 48, Lino.INK, 0)
		_tf(Vector2.ZERO)
	else:  # (an arcade page: the open road's kit)
		draw_texture_rect(_pic("res://art/ui/maps/kit_%s.webp" % p.get("kit", id)), kr, false)
	# the name, and the best
	var gold := drawing and draw_map.gold > 0.0
	Lino.block(self, Rect2(x + 34, 740 + dy, 652, 160), Lino.INK, 3)
	if id == "rush_run":
		var st := _stations()
		Lino.text(self, p["name"], Vector2(x + 58, 850 + dy), Lino.fit(p["name"], 108, 410.0 if st > 0 else 596.0), Lino.PAPER)
		if st > 0:
			Lino.cap(self, "best", Vector2(x + 660, 790 + dy), 27, Lino.PALE, 1)
			Lino.text(self, str(st), Vector2(x + 660, 856 + dy), 60, Lino.GOLD, 1)
	elif id == "chase_run" and Ways.ON:
		var many := Ways.done(cfg)
		Lino.text(self, p["name"], Vector2(x + 58, 850 + dy), Lino.fit(p["name"], 108, 370.0), Lino.PAPER)
		Ways.doors(self, Vector2(x + 452, 794 + dy), 38, 7, many, many, {"next": Lino.GOLD})
	elif id == "chase_run":
		var most := _chase_best()
		Lino.text(self, p["name"], Vector2(x + 58, 850 + dy), Lino.fit(p["name"], 108, 430.0 if most > 0 else 596.0), Lino.PAPER)
		if most > 0:
			var ms := Lino.thousands(most)
			Lino.cap(self, "best", Vector2(x + 660, 790 + dy), 27, Lino.PALE, 1)
			Lino.text(self, ms, Vector2(x + 660, 856 + dy), Lino.fit(ms, 60, 140), Lino.GOLD, 1)
	elif p.has("desc"):
		Lino.text(self, p["name"], Vector2(x + 66, 850 + dy), Lino.fit(p["name"], 104, 596.0), Lino.PAPER)
	else:  # (three gold cuts: its target, its duel, its elimination; a tap: everything so far)
		Lino.text(self, p["name"], Vector2(x + 58, 850 + dy), Lino.fit(p["name"], 108, 392.0), Lino.GOLD if gold else Lino.PAPER)
		Lino.cuts(self, x + 512, 800 + dy, 150, 34, 3, float(_done(id)), Lino.GOLD)
		if here:
			hits.append([Rect2(x + 480, 746 + dy, 206, 148), func(): _tap(); open("sheet")])
		var pl := int(cfg.get_value("knockout", id, 9))
		if pl <= Ladder.THROUGH and not drawing:
			_stamp(str(pl) + Lino.ordinal(pl), Vector2(x + 360, pr.position.y) + Vector2(200, 560.0 - PY) * _pic_k(), maxf(0.6, _pic_k()))
	# the ways to play
	if id == "chase_run" and Ways.ON:
		_chase_rows(id, x, dy, here)
		return
	var modes: Array = p["modes"]
	var chosen := int(mode_of.get(id, 0))
	if not _open(modes[chosen]):
		chosen = 0
		mode_of[id] = 0
	var n := modes.size()
	var was := int(sel_from.get(id, chosen))
	var at := float(sel_at.get(id, -9.0))
	var f := Lino.out3(clampf((t - at) / 0.22, 0.0, 1.0))
	var y := 936.0 + dy
	for i in n:
		var w := 0.0
		if i == chosen:
			w = f
		elif i == was and f < 1.0:
			w = 1.0 - f
		var hard := i == 0 and _hard(id)
		var h := lerpf(96.0, 146.0, w) if _hard(id) else (168.0 if p.has("desc") else 260.0) if n == 1 else (lerpf(168.0, 204.0, w) if n == 2 else lerpf(118.0, 158.0, w))  # (one row: an arcade page)
		var u := minf(clampf((t - at - 0.06) / 0.6, 0.0, 1.0), clampf((t - car_in_at) / 0.65, 0.0, 1.0)) if i == chosen else 1.0
		_row(id, String(modes[i]), i, Rect2(x + 34, y, 652, h), w, u, i == chosen, here)
		if hard:  # (the harder target, in gold under the trial's row, while the car driven hasn't its special paint)
			_hard_strip(id, x, y + h - 6.0)
			y += h + 92.0
		elif _hard(id):
			y += h + 10.0
		else:
			y += h + (22.0 if n == 2 else 16.0)
	if p.has("desc"):  # (an arcade page: a small drawing, and what the mode is)
		_desc_pic(id, Vector2(x + 34, 1128 + dy))
		var z := 33 if id == "free" else 29
		var ls := _wrap(Lino.small(), String(p["desc"]), z, 400.0)
		for li in ls.size():
			Lino.cap(self, ls[li], Vector2(x + 282, (1164 if id == "free" else 1156) + dy + li * (z + 9)), z, Lino.INK)


## An arcade page's still drawing, 220 x 232 framed (the design's pic0 and pic1). Free run: a roll of paper unrolling into
## the road, your car drifting on it. Checkpoint rush: the petrol gauge is the road, you near E, a rival ahead, the pump at F.
func _desc_pic(id: String, at: Vector2) -> void:
	_tf(at)
	var box := PackedVector2Array([Vector2(0, 0), Vector2(220, 0), Vector2(220, 232), Vector2(0, 232)])
	draw_rect(Rect2(0, 0, 220, 232), Color("efe9db"))
	var me := Lino.my_top(_car())
	var B3 := func(c: Array, n: int) -> PackedVector2Array:  # (a curve, kept inside the box)
		var o := PackedVector2Array()
		for i in n + 1:
			var q := _bez(c, i / float(n))
			if q.y <= 230.0:
				o.append(q)
		return o
	if id == "free":
		for piece in Geometry2D.intersect_polygons(PackedVector2Array([Vector2(148, 40), Vector2(184, 74), Vector2(120, 250), Vector2(-10, 250)]), box):
			draw_colored_polygon(piece, STEP_GREY)
			var ring := piece.duplicate()
			ring.append(piece[0])
			draw_polyline(ring, Lino.INK, 3.0, true)
		var mid: PackedVector2Array = B3.call([Vector2(166, 57), Vector2(150, 110), Vector2(110, 160), Vector2(55, 250)], 40)
		for i in range(0, mid.size() - 1, 2):
			draw_line(mid[i], mid[i + 1], Lino.PAPER, 4.0)
		draw_polyline(B3.call([Vector2(80, 236), Vector2(70, 200), Vector2(112, 182), Vector2(118, 150)], 20), RUBBER, 4.0, true)
		draw_polyline(B3.call([Vector2(60, 236), Vector2(54, 206), Vector2(92, 186), Vector2(100, 156)], 20), RUBBER, 4.0, true)
		if me != null:
			_tf(at + Vector2(112, 140), deg_to_rad(-35.0), Vector2.ONE * 80.0 / maxf(me.get_width(), me.get_height()))
			draw_texture(me, -me.get_size() / 2.0)
			_tf(at)
		var roll := PackedVector2Array()
		for i in 33:
			var a := i / 32.0 * TAU
			roll.append(Vector2(166, 56) + Vector2(cos(a) * 34.0, sin(a) * 30.0).rotated(deg_to_rad(42.0)))
		draw_colored_polygon(roll, Lino.PAPER)
		draw_polyline(roll, Lino.INK, 4.0, true)
		for rr in [5.0, 11.0, 17.0]:
			draw_arc(Vector2(166, 56), rr, 0.3, 0.3 + PI * 1.6, 16, Lino.INK, 3.0, true)
		for tr: Vector2 in [Vector2(30, 40), Vector2(52, 70), Vector2(200, 170)]:
			draw_circle(tr, 10.0, Lino.INK, true, -1.0, true)
			draw_rect(Rect2(tr.x - 1.5, tr.y, 3, 16), Lino.INK)
	elif id == "chase_run":
		var rc := Vector2(110, 116)
		for e: Array in [["red", 36.0, 0.78], ["blue", 184.0, 0.62]]:  # (the paint, only inside the box)
			var tex := _pic("res://art/ui/chase/%s.webp" % e[0])
			var full := Rect2(float(e[1]) - 165.0, -15.0, 330.0, 330.0)
			var in_ := full.intersection(Rect2(0, 0, 220, 232))
			draw_texture_rect_region(tex, in_, Rect2((in_.position - full.position) / 330.0 * tex.get_size(), in_.size / 330.0 * tex.get_size()), Color(1, 1, 1, float(e[2])))
		draw_arc(rc, 84.0, 0.0, TAU, 60, Color("cfc8b8"), 22.0, true)
		draw_arc(rc, 84.0, -PI * 0.5, -PI * 0.5 + 340.0 / 84.0, 44, Lino.RED, 22.0, true)
		draw_arc(rc, 96.0, 0.0, TAU, 60, Lino.INK, 3.0, true)
		draw_arc(rc, 72.0, 0.0, TAU, 48, Lino.INK, 3.0, true)
		for e: Array in [[me, Vector2(114, 84), 8.0, 84.0], [Lino.top_pic("shelby"), Vector2(108, 150), 2.0, 88.0]]:
			var tex: Texture2D = e[0]
			if tex != null:
				_tf(at + (e[1] as Vector2), deg_to_rad(float(e[2])), Vector2.ONE * float(e[3]) / maxf(tex.get_width(), tex.get_height()))
				draw_texture(tex, -tex.get_size() / 2.0)
				_tf(at)
	else:
		var cc := Vector2(110, 150)
		var r := 82.0
		var pt := func(d: float) -> Vector2: return cc + Vector2.from_angle(deg_to_rad(d - 90.0)) * r
		draw_arc(cc, r, deg_to_rad(-170.0), deg_to_rad(-10.0), 40, STEP_GREY, 34.0, true)
		var dd := -80.0
		while dd < 80.0:
			draw_arc(cc, r, deg_to_rad(dd - 90.0), deg_to_rad(minf(dd + 7.0, 80.0) - 90.0), 4, Lino.PAPER, 3.0, true)
			dd += 13.3
		for d: float in [-80.0, -40.0, 0.0, 40.0, 80.0]:
			var u := Vector2.from_angle(deg_to_rad(d - 90.0))
			draw_line(cc + u * (r + 20.0), cc + u * (r + 30.0), Lino.INK, 4.0)
		Lino.text(self, "E", pt.call(-80.0) + Vector2(-4, 44), 30, Lino.RED, 0)
		Lino.text(self, "F", pt.call(80.0) + Vector2(4, 44), 30, Lino.INK, 0)
		var car: Vector2 = pt.call(-38.0)
		draw_line(cc, car * 0.62 + cc * 0.38, Lino.RED, 6.0, true)
		draw_circle(cc, 9.0, Lino.INK, true, -1.0, true)
		var riv := Lino.top_pic("evo")
		for cv: Array in [[me, car, 52.0, 60.0], [riv, pt.call(-6.0), 84.0, 56.0]]:
			var tex: Texture2D = cv[0]
			if tex != null:
				_tf(at + (cv[1] as Vector2), deg_to_rad(float(cv[2])), Vector2.ONE * float(cv[3]) / maxf(tex.get_width(), tex.get_height()))
				draw_texture(tex, -tex.get_size() / 2.0)
				_tf(at)
		var pb: Vector2 = pt.call(80.0) + Vector2(-6, -52)
		Lino.block(self, Rect2(pb - Vector2(24, 24), Vector2(48, 48)), Lino.INK, 4, {"n": 0})
		Lino.icon(self, "pump", pb, 1.0, Lino.PAPER)
	var fr := box.duplicate()
	fr.append(box[0])
	draw_polyline(fr, Lino.INK, 4.0)
	_tf(Vector2.ZERO)


## The first visit to a map: its tools are put down beside it in one or two heaps, as by a hand (V5.MO.t1's kit()).
const HEAPS := {
	"city": [[[0, 0], [622, 0], [622, 225], [760, 225], [850, 290], [850, 350], [0, 350]], [[622, 0], [980, 0], [980, 350], [850, 350], [850, 290], [760, 225], [622, 225]]],
	"winter": [[[0, 0], [735, 0], [735, 235], [660, 235], [660, 350], [0, 350]], [[735, 0], [980, 0], [980, 350], [660, 350], [660, 235], [735, 235]]]}
func _put_down(id: String, kr: Rect2, a: float) -> void:
	var tex := _pic("res://art/ui/maps/kit_%s.webp" % id)
	var parts: Array = HEAPS.get(id, [null])
	var k := kr.size.x / 980.0
	for n in parts.size():
		var u := clampf((a - n * 0.14) / 0.3, 0.0, 1.0)
		if u <= 0.0:
			continue
		var e := 1.0 - pow(1.0 - u, 3.0)
		var c := kr.get_center() - Vector2(0, (1.0 - e) * 46.0 * kr.size.x / 420.0)
		_tf(c, deg_to_rad((1.0 - e) * (9.0 if n else -7.0)), Vector2.ONE * k * lerpf(1.22, 1.0, e))
		var col := Color(1, 1, 1, minf(1.0, u * 3.0))
		if parts[n] == null:
			draw_texture_rect(tex, Rect2(-490, -175, 980, 350), false, col)
		else:
			var pts := PackedVector2Array()
			var uv := PackedVector2Array()
			for q: Array in parts[n]:
				pts.append(Vector2(q[0] - 490.0, q[1] - 175.0))
				uv.append(Vector2(q[0] / 980.0, q[1] / 350.0))
			draw_polygon(pts, PackedColorArray([col]), uv, tex)
		_tf(Vector2.ZERO)


## One way to play, as a block: raised paper when it can be chosen, ink and bigger when chosen (your own car slides in
## and leaves its rubber), flat and dashed with a lock when shut. w: how far it is the chosen one (0-1), u: the car.
func _row(map: String, mode: String, i: int, r: Rect2, w: float, u: float, chosen: bool, here: bool) -> void:
	var kind := "time" if mode == map else mode.get_slice("_", 1)
	if mode == "endless":
		kind = "free"
	elif mode == "rush":
		kind = "rush"
	elif mode in ["chase", "getaway"]:
		kind = mode
	var open_ := _open(mode)
	var jig := sin(t * 60.0) * 8.0 * shake / 0.4 if shake > 0.0 and shake_row == i else 0.0
	r.position.x += jig
	var on := w > 0.5 and open_
	var y := r.position.y
	var h := r.size.y
	var x0 := r.position.x - 34.0  # (the page's left edge: the design's numbers are from there)
	var low := h < 110.0  # (the lower rows beside the harder target)
	if not open_:
		draw_rect(Rect2(x0 + 36, y + 2, 648, h - 4), SHUT_FILL)
		_dashed(Rect2(x0 + 36, y + 2, 648, h - 4), SHUT_LINE, 3.0, 13.0, 9.0)
	elif on:
		Lino.block(self, r, Lino.INK, i + 3, {"n": 6})
		_slide_in(x0, y, h, u)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + 44, y + h - 4), Vector2(x0 + 686, y + h - 4), Vector2(x0 + 686, y + 12),
			Vector2(x0 + 697, y + 18), Vector2(x0 + 697, y + h + 11), Vector2(x0 + 54, y + h + 11)]), Lino.INK)
		Lino.block(self, r, Lino.PAPER, i + 3, {"line": Lino.INK, "lw": 5.0})
	var name: String = {"time": "drift trial" if DriftPoints.ON else "time attack", "duel": "duel", "knockout": "elimination", "free": "just drive" if DriftPoints.JUST_DRIVE else "free run", "rush": "checkpoint rush", "chase": "police chase", "getaway": "getaways"}[kind]
	var arc := PARTS and (kind in ["free", "rush"] or kind == "chase" and not Ways.ON)  # (an arcade page: the page has the mode's name; the row says where)
	if arc:
		name = "the open road"
	elif kind == "chase":
		name = "endless"
	elif kind == "getaway":
		name = "getaway %d" % (Ways.now(cfg) + 1)
	var tc: Color = Lino.PAPER if on else (Lino.INK if open_ else SHUT_TEXT)
	var gc: Color = Lino.PALE if on else (Lino.MUT if open_ else SHUT_TEXT)
	var tx := x0 + (lerpf(62.0, 204.0, w) if open_ else 62.0)
	var cy := y + h / 2.0
	if low:
		Lino.text(self, name, Vector2(tx, cy), Lino.fit(name, 44, 360.0), tc)
	else:
		Lino.text(self, name, Vector2(tx, cy + 4), Lino.fit(name, lerpf(50.0, 60.0, w), lerpf(360.0, 300.0 if kind == "chase" else 330.0, w)), tc)
	var sub := ("day, evening, night" if kind == "free" else "stay in front of the police" if kind == "chase" else "get to the next petrol") if arc else _sub(map, kind, open_)
	Lino.cap(self, sub, Vector2(tx, cy + (34 if low else 42)), Lino.fit(sub, 26 if low else 27, 330.0 if on else 380.0, true), gc)
	# on the right: the sky it is driven under; beside it the lock, or the car won in the duel
	if kind == "free":
		for q in 3:
			Pages.window(self, ["sun", "dusk", "moon"][q], Rect2(x0 + 548 + q * 46, cy - 50, 42, 100), false, Lino.PAPER if on else Lino.INK)
	elif kind == "chase" and Ways.ON:
		for q in 3:
			Pages.window(self, ["sun", "dusk", "moon"][q], Rect2(x0 + 546 + q * 42, y + 14, 42, h - 28.0), false, Lino.PAPER if on else Lino.INK)
	elif kind == "getaway" and not _prize_left():
		Ways.door(self, Vector2(x0 + 598, cy - 30), 64, 2)
	elif kind == "getaway":
		Pages.window(self, Ways.WAYS[Ways.now(cfg)]["sky"], Rect2(x0 + 672.0 - (h - 28.0) * 1.02, y + 14, (h - 28.0) * 1.02, h - 28.0), false, Lino.PAPER if on else Lino.INK)
	elif kind == "chase":
		_siren(Vector2(x0 + 606, cy + 3), 1.12, Lino.PAPER if on else Lino.INK)
	elif kind == "rush":
		Lino.icon(self, "pump", Vector2(x0 + 618, cy), 2.1, Lino.PAPER if on else Lino.INK)
	else:
		var wz := h - 28.0
		var wx := x0 + 686.0 - 14.0 - wz * 1.02
		Pages.window(self, Pages.sky_of(mode), Rect2(wx, y + 14, wz * 1.02, wz), not open_, Lino.PAPER if on else (Lino.INK if open_ else Color("8a857b")))
		if not open_:
			Lino.icon(self, "lock", Vector2(x0 + 538, cy - 4), 1.35 if low else 1.6, Color("8a857b"))
		elif kind == "duel" and Vehicles.won(cfg, Ladder.PRIZE[map]):
			var pic := Lino.car_pic(Ladder.PRIZE[map])
			if pic != null:
				var pw := lerpf(100.0 if low else 136.0, 108.0, w)
				draw_texture_rect(pic, Rect2(wx - lerpf(62.0, 46.0, w) - pw * 0.5 - 8.0, cy - pw * 0.32, pw, pw * pic.get_height() / pic.get_width()), false)
	if here:
		if not open_:
			hits.append([r, func(): Sfx.ui("ui/reject", -10.0); shake = 0.4; shake_row = i])
		elif not chosen:
			hits.append([r, func():
				_tap()
				sel_from[map] = int(mode_of.get(map, 0))
				sel_at[map] = t
				mode_of[map] = i
				_sync()
				queue_redraw()])
		else:
			hits.append([r, func(): pass])  # (chosen already; drive starts it)


## The police siren of the chase's row: half red, half blue, on a pale foot, with short lines round it.
func _siren(c: Vector2, k: float, col: Color) -> void:
	_tf(c, 0.0, Vector2(k, k))
	for side: float in [-1.0, 1.0]:
		var dome := PackedVector2Array([Vector2(30.0 * side, 14)])
		for i in 9:
			dome.append(Vector2(side * cos(i * PI / 16.0) * 30.0, -4.0 - sin(i * PI / 16.0) * 28.0))
		dome.append(Vector2(0, 14))
		draw_colored_polygon(dome, Color("e0452c") if side < 0.0 else Color("4f86e0"))
		draw_line(Vector2(58.0 * side, -24), Vector2(44.0 * side, -14), col, 6.0, true)
		draw_line(Vector2(30.0 * side, -56), Vector2(24.0 * side, -42), col, 6.0, true)
	draw_rect(Rect2(-42, 14, 84, 14), col)
	_tf(Vector2.ZERO)


## Your car slides into the chosen row and leaves two black lines of rubber behind it (the design's slideIn).
func _slide_in(x0: float, y: float, h: float, u: float) -> void:
	var e := Lino.out3(u)
	var cx := x0 + lerpf(-130.0, 120.0, e)
	var rot := 90.0 - 62.0 * sin(minf(1.0, u * 1.25) * PI * 0.5)
	var c := y + h / 2.0
	for line in [[Vector2(20, c - 30), Vector2(40 + 20 * e, c - 34), Vector2(cx - x0 - 30, c - 24), Vector2(cx - x0 - 8, c - 18)],
			[Vector2(20, c + 22), Vector2(40 + 20 * e, c + 22), Vector2(cx - x0 - 40, c + 28), Vector2(cx - x0 - 20, c + 24)]]:
		var pts := PackedVector2Array()
		for s in 25:
			var q := _bez(line, s / 24.0)
			pts.append(Vector2(x0 + maxf(q.x, 42.0), q.y))
		draw_polyline(pts, RUBBER, 11.0, true)
	var tex := Lino.my_top(_car())
	if tex != null:
		_tf(Vector2(cx, c), deg_to_rad(rot), Vector2.ONE * 128.0 / maxf(tex.get_width(), tex.get_height()))
		draw_texture(tex, -tex.get_size() / 2.0)
		_tf(Vector2.ZERO)


## The gold stamp of a map that is won: the place, in a tilted block.
func _stamp(s: String, c: Vector2, k: float) -> void:
	_tf(c, deg_to_rad(-9.0), Vector2.ONE * k)
	Lino.block(self, Rect2(-78, -46, 156, 92), Lino.GOLD, 5, {"line": Lino.INK, "lw": 5.0, "n": 2})
	Lino.text(self, s, Vector2(0, 23), 66, Lino.INK, 0)
	_tf(Vector2.ZERO)


## Whether the strip of the harder target stands on this map's page.
func _hard(map: String) -> bool:
	return hard_on.get(map, false) and not Ladder.skin(cfg, _car())


var hard_on := {}  # map -> its strip is there on this visit


## The harder target comes on the visit after the first target was reached (kept in the save: hard_shown).
func _visit(map: String) -> void:
	if not Ladder.KEPT.has(map) or not DriftPoints.ON or not Ladder.reached(cfg, map):
		return
	var kept: String = Ladder.KEPT[map]
	if not bool(cfg.get_value(kept, "hard_shown", false)):
		cfg = g._load()
		cfg.set_value(kept, "hard_shown", true)
		cfg.save(g.SAVE)


func _hard_strip(map: String, x: float, y: float) -> void:
	Lino.block(self, Rect2(x + 34, y, 652, 84), Lino.GOLD, 12, {"line": Lino.INK, "lw": 4.0, "n": 2})
	var pic := _pic("res://art/ui/win/paint_%s.webp" % _car())
	if pic != null:
		draw_texture_rect(pic, Rect2(x + 44, y + 2, 128, 128.0 * pic.get_height() / pic.get_width()), false)
	var s := "%s wins the %s paint" % [Lino.thousands(int(DriftPoints.hard(map))), DriftPoints.PAINT[_car()]]
	Lino.text(self, s, Vector2(x + 184, y + 55), Lino.fit(s, 40, 484), Lino.INK)


## The podium: 1 and 2 in gold, because those are what you need (the design's podium).
func _podium(at: Vector2, k: float) -> void:
	var B := func(r: Rect2, col: Color, s: int, n: int) -> void:
		Lino.block(self, Rect2(at + r.position * k, r.size * k), col, s, {"n": n, "line": Lino.INK, "lw": 3.0 * k})
	B.call(Rect2(-62, -96, 122, 96), Lino.GOLD, 3, 2)
	B.call(Rect2(-184, -62, 122, 62), Lino.GOLD, 4, 2)
	B.call(Rect2(60, -36, 122, 36), STEP_GREY, 5, 0)
	Lino.text(self, "1", at + Vector2(-1, -22) * k, 72 * k, Lino.INK, 0)
	Lino.text(self, "2", at + Vector2(-123, -10) * k, 52 * k, Lino.INK, 0)
	Lino.text(self, "3", at + Vector2(121, -6) * k, 30 * k, Color("7a7468"), 0)


func _dashed(r: Rect2, col: Color, w: float, on: float, off: float) -> void:
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[i + 1]
		var l := a.distance_to(b)
		var s := 0.0
		while s < l:
			draw_line(a.lerp(b, s / l), a.lerp(b, minf(l, s + on) / l), col, w)
			s += on + off


func _sub(map: String, kind: String, open_: bool) -> String:
	match kind:
		"time":
			var mine := _best_lap(map)
			if mine > 0.0 and Ladder.reached(cfg, map):
				return "your best " + Lino.thousands(roundi(mine))
			return "%s points in %s" % [Lino.thousands(int(DriftPoints.target(map))), Lino.clock(DriftPoints.limit(map), 0)]
		"duel":
			if not open_:
				return "reach the target to open it"
			var prize: String = Ladder.PRIZE[map]
			return ("the %s is yours" if Vehicles.won(cfg, prize) else "win the %s") % Lino.car_name(prize)
		"knockout":
			if not open_:
				return "win the duel to open it"
			var pl := int(cfg.get_value("knockout", map, 9))
			return "your best place: %d%s" % [pl, Lino.ordinal(pl)] if pl <= 5 else "1st or 2nd, five cars"
		"free":
			var s := _free_best()
			return "your best is " + Lino.thousands(s) if s > 0 else "one road, no end"
		"chase":
			var most := _chase_best() if Ways.ON else 0
			return "your best " + Lino.thousands(most) if most > 0 else "stay in front of the police"
		"getaway":
			var i := Ways.now(cfg)
			var most := Ways.furthest(cfg, i)
			return "%.1f km, furthest %s m" % [Ways.WAYS[i]["km"], Lino.thousands(most)] if most > 0 and _prize_left() else "%.1f km to the garage" % Ways.WAYS[i]["km"]
		"rush":
			var n := _stations()
			return "your best is %d stations" % n if n > 0 else "get to the next petrol"
	return ""


## The map that "drive" would start now, built ahead behind the page once the choice has stood for a moment.
func _early(delta: float) -> void:
	var want := ""
	if page == "maps" and tr_from == "" and choose_t < 0.0 and not down:
		var p: Dictionary = _pages()[map_i]
		if not p["modes"].is_empty():
			var mode: String = p["modes"][int(mode_of.get(p["id"], 0))]
			if _open(mode):
				want = mode + "|" + _car()
	if want == "" or want != early_want:
		early_want = want
		early_t = 0.0
		return
	early_t += delta
	if early_t >= 0.5 and early_t - delta < 0.5:
		var m := g.get_parent()
		if m != null and m.has_method("prepare"):
			m.prepare(want.get_slice("|", 0), want.get_slice("|", 1))


func _drive() -> void:
	var p: Dictionary = _pages()[map_i]
	if p["modes"].is_empty():
		return
	var mode: String = p["modes"][int(mode_of.get(p["id"], 0))]
	if not _open(mode):
		return
	Sfx.ui("ui/start", -8.0)
	Game.vibrate(15)
	_sync()
	if picked != "" and String(g._load().get_value("dev", "car", "")) != picked:
		sp._set_dev("car", picked, false)  # (the run is the chosen car's, even if the pit's swap has not saved it yet)
	var c: ConfigFile = g._load()  # (the app opens here the next time: _recall)
	c.set_value("ui", "last_map", p["id"])
	c.set_value("ui", "last_part", part)
	c.set_value("ui", "last_mode", int(mode_of.get(p["id"], 0)))
	c.save(g.SAVE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mode == "endless":
		g.again_requested.emit()  # (main.gd: a fresh run, the page rubbed away over it)
	else:
		g.map_requested.emit(mode)


## To the police chase's page, on its getaways: where the Okami is won.
func _to_getaways() -> void:
	_tap()
	part = 1
	for i in _pages().size():
		if _pages()[i]["id"] == "chase_run":
			map_i = i
	part_i[part] = map_i
	mode_of["chase_run"] = 0
	_sync()


## A map still shut (the design's M8 to M10, third round): its picture in faded colour with a lock, what opens it, a
## podium with an arrow to this map, and a button to the map where it is won.
func _locked(k: int, x: float, dy: float) -> void:
	var p: Dictionary = _pages()[k]
	var id: String = p["id"]
	var kr := _kit_rect(x)
	var kit: Texture2D = _pic("res://art/ui/maps/kit_%s.webp" % id)
	draw_texture_rect(kit, kr, false, Color(1, 1, 1, 0.35))
	var pr := _pic_rect(x)
	var lr := Rect2(x + 304, minf(pr.end.y - 46, 602.0 + dy), 112, 116)
	Lino.block(self, lr, Lino.INK, 8, {"line": Lino.PAPER, "lw": 6.0})
	Lino.icon(self, "lock", lr.position + Vector2(56, 62), 2.15, Lino.PAPER)
	Lino.block(self, Rect2(x + 34, 740 + dy, 652, 160), LOCK_GREY, 3)
	Lino.text(self, p["name"], Vector2(x + 58, 850 + dy), Lino.fit(p["name"], 108, 596), Lino.PAPER)
	var prev: String = Ladder.ORDER[maxi(0, Ladder.ORDER.find(id) - 1)]
	var line: String = "in the elimination " + Ladder.PLACE[prev]
	var far := Ladder.toward(cfg, id)
	var pts := "%s drift points" % Lino.thousands(far.y)
	# (the bar fills the first time the page is come to; before that, at the side, it is empty)
	var u := 1.0 if lock_seen.has(id) and lock_for != id else (Lino.ss(0.3, 1.4, t - lock_t0) if lock_for == id else 0.0)
	Lino.cap(self, "to open it", Vector2(x + 38, 968 + dy), 31, Lino.MUT)
	Lino.text(self, pts, Vector2(x + 36, 1036 + dy), Lino.fit(pts, 76, 648), Lino.INK)
	Lino.cuts(self, x + 36, 1062 + dy, 648, 50, 20, 20.0 * u * clampf(float(far.x) / far.y, 0.0, 1.0), Lino.GOLD, Pages.DIM_PAPER)
	Lino.cap(self, "%s so far" % Lino.thousands(far.x), Vector2(x + 38, 1150 + dy), 31, Lino.INK)
	Lino.cap(self, "%s to go" % Lino.thousands(maxi(0, far.y - far.x)), Vector2(x + 684, 1150 + dy), 31, Lino.MUT, 1)
	Lino.rule(self, x + 36, 1212 + dy, 250, Color("b9b3a6"))
	Lino.rule(self, x + 434, 1212 + dy, 250, Color("b9b3a6"))
	Lino.text(self, "or", Vector2(x + 360, 1226 + dy), 46, Lino.MUT, 0)
	_podium(Vector2(x + 132, 1336 + dy), 0.5)
	Lino.text(self, "come 1st or 2nd", Vector2(x + 248, 1298 + dy), Lino.fit("come 1st or 2nd", 58, 436), Lino.INK)
	Lino.cap(self, line, Vector2(x + 250, 1338 + dy), Lino.fit(line, 29, 430, true), Lino.RED)


var lock_seen := {}  # the locked maps come to so far,
var lock_for := ""  # the one whose bar is filling
var lock_t0 := -9.0


## After the last map (the design's soon3): the same page as a map, but nothing on it is real yet.
func _soon(x: float, dy: float) -> void:
	var pr := _pic_rect(x)
	var lr := Rect2(x + 304, minf(pr.end.y - 46, 602.0 + dy), 112, 116)
	Lino.block(self, lr, Lino.INK, 8, {"line": Lino.PAPER, "lw": 6.0})
	var pc := lr.position + Vector2(54, 60)
	var P := func(pts: Array) -> PackedVector2Array:
		var o := PackedVector2Array()
		for q: Vector2 in pts:
			o.append(pc + q * 1.35)
		return o
	draw_colored_polygon(P.call([Vector2(-22, 24), Vector2(-16, 2), Vector2(12, -28), Vector2(26, -14), Vector2(-4, 16)]), Lino.PAPER)
	draw_colored_polygon(P.call([Vector2(-22, 24), Vector2(-12, 21), Vector2(-19, 14)]), Lino.RED)
	Lino.block(self, Rect2(x + 34, 740 + dy, 652, 160), LOCK_GREY, 23)
	Lino.text(self, "coming soon", Vector2(x + 58, 850 + dy), Lino.fit("coming soon", 108, 596), Lino.PAPER)
	var rows := [["a new map", "being drawn right now"], ["new races", "points to beat, a duel, an elimination"], ["a new car", "yours when you win the duel"]]
	for n in 3:
		var y := 936.0 + dy + n * 134.0
		draw_rect(Rect2(x + 36, y + 2, 648, 114), SHUT_FILL)
		_dashed(Rect2(x + 36, y + 2, 648, 114), SHUT_LINE, 3.0, 13.0, 9.0)
		Lino.text(self, rows[n][0], Vector2(x + 62, y + 60), 52, SHUT_TEXT)
		Lino.cap(self, rows[n][1], Vector2(x + 62, y + 96), 27, SHUT_TEXT)
		var c := Vector2(x + 618, y + 59)
		match n:
			0:
				draw_colored_polygon(PackedVector2Array([c + Vector2(-30, 20), c + Vector2(-8, -22), c + Vector2(10, 4), c + Vector2(20, -10), c + Vector2(36, 20)]), STEP_GREY)
			2:
				var ink := Lino.car_pic("mustang", "ink")
				if ink != null:
					draw_texture_rect(ink, Rect2(x + 530, y + 8, 150, 150.0 * ink.get_height() / ink.get_width()), false, Color(1, 1, 1, 0.3))

func _start_drawing() -> void:
	draw_map = null
	if page != "maps":
		return
	var id: String = _pages()[map_i]["id"]
	_visit(id)
	lock_for = ""
	if not lock_seen.has(id) and not _open(id):
		lock_seen[id] = true
		lock_for = id
		lock_t0 = t
	if _pages()[map_i].has("pic") or id == "soon" or not _open(id) or bool(cfg.get_value("drawn", id, false)):
		return
	if FIRST_VISIT == "tools":
		tools_for = id
		tools_t0 = t
		_drawn(id)
		return
	draw_map = MapDraw.new(id)


func _drawn(id: String) -> void:
	cfg = g._load()
	cfg.set_value("drawn", id, true)
	cfg.save(g.SAVE)


# ---------------------------------------------------------------- the whole sheet

## Everything so far: three things a map (its target, its duel, its elimination), the cars, the drift points. On a lower
## screen only the maps' pictures give way.
func _sheet(v: Vector2) -> void:
	draw_rect(Rect2(Vector2(-mid_x, 0.0), v), Lino.PAPER)
	var top := _top()
	var d := maxf(0.0, 1600.0 - (_bottom() - top))
	var ps := maxf(96.0, 250.0 - d * 0.5)  # a map's picture,
	var wh := clampf(58.0 - (d - 2.0 * (250.0 - ps)) * 0.5, 40.0, 58.0)  # and its windows
	var step := 170.0 + ps - (58.0 - wh)
	var total := 0
	for m: String in Ladder.ORDER:
		total += _done(m)
	Lino.icon(self, "back", Vector2(52 - mid_x, top + 86), 1.3, Lino.INK)
	hits.append([Rect2(-mid_x, top + 20, 96, 130), func(): _tap(); open("maps")])
	Lino.text(self, str(total), Vector2(100, top + 122), 120, Lino.INK)
	Lino.text(self, "of %d" % (Ladder.ORDER.size() * 3), Vector2(112 + Lino.width(str(total), 120), top + 120), 54, Lino.MUT)
	Lino.cuts(self, 36, top + 150, 648, 30, Ladder.ORDER.size() * 3, float(total), Lino.GOLD, Pages.DIM_PAPER)
	for i in Ladder.ORDER.size():
		var id: String = Ladder.ORDER[i]
		var x := 36.0 + (i % 2) * 334.0
		var y := top + 206.0 + (i / 2) * step
		var open_ := _open(id)
		var got := [Ladder.reached(cfg, id), Vehicles.won(cfg, Ladder.PRIZE[id]), int(cfg.get_value("knockout", id, 9)) <= Ladder.THROUGH]
		var all := not got.has(false)
		draw_texture_rect(_pic("res://art/ui/maps/m_%s.webp" % id if open_ else _fade_of(id)), Rect2(x + 157.0 - ps * 0.5, y, ps, ps), false)
		if got[2]:
			var pl := int(cfg.get_value("knockout", id, 9))
			_stamp(str(pl) + Lino.ordinal(pl), Vector2(x + 127.0 + ps * 0.5, y + ps - 44.0), 0.62)
		if not open_:
			Lino.block(self, Rect2(x + 129, y + ps * 0.5 - 37.0, 56, 58), Lino.INK, i + 3, {"n": 0})
			Lino.icon(self, "lock", Vector2(x + 157, y + ps * 0.5 - 6.0), 1.0, Lino.PAPER)
		var nm: String = PAGES[i]["name"]
		Lino.block(self, Rect2(x, y + ps - 4.0, 314, 60), Lino.GOLD if all else (Lino.INK if open_ else LOCK_GREY), i + 3, {"n": 2})
		Lino.text(self, nm, Vector2(x + 16, y + ps + 40.0), Lino.fit(nm, 38, 282), Lino.INK if all else Lino.PAPER)
		var modes: Array = PAGES[i]["modes"]
		for q in 3:
			Pages.window(self, Pages.sky_of(modes[q]), Rect2(x + q * 108, y + ps + 66.0, 98, wh), not got[q])
			if got[q]:
				var tk := Rect2(x + q * 108 + 58, y + ps + 42.0 + wh, 40, 34)
				Lino.block(self, tk, Lino.GOLD, q + 2, {"n": 0, "line": Lino.INK, "lw": 3.0})
				draw_polyline(PackedVector2Array([tk.position + Vector2(9, 17), tk.position + Vector2(17, 25), tk.position + Vector2(31, 9)]), Lino.INK, 6.0, true)
		hits.append([Rect2(x, y, 314, ps + 66.0 + wh), func(): _tap(); part = 0; map_i = i; _sync(); open("maps")])
	var b := _bottom() - 1600.0
	var cars: Array = [Vehicles.STARTER] + Ladder.PRIZE.values()  # (the ones there are to win; the others come later)
	var mine := cars.filter(func(id: String) -> bool: return id == Vehicles.STARTER or Vehicles.won(cfg, id))
	Lino.text(self, "cars", Vector2(36, 1106 + b), 60, Lino.INK)
	Lino.text(self, "%d of %d" % [mine.size(), cars.size()], Vector2(684, 1106 + b), 50, Lino.INK, 1)
	Lino.rule(self, 36, 1122 + b, 648)
	for i in cars.size():
		var x := 36.0 + i * 131.0
		var has := mine.has(cars[i])
		var pic := Lino.my_pic(cars[i]) if has else Lino.car_pic(cars[i], "ink")
		if pic != null:
			draw_texture_rect(pic, Rect2(x - 6, 1140 + b, 140, 140.0 * pic.get_height() / pic.get_width()), false)
		Lino.cap(self, Lino.car_name(cars[i]), Vector2(x + 62, 1254 + b), 26, Lino.INK if has else Lino.LOCKED, 0)
	Lino.text(self, "drift points", Vector2(36, 1346 + b), 46, Lino.INK)
	Lino.text(self, Lino.thousands(int(cfg.get_value("points", "earned", 0))), Vector2(684, 1346 + b), 52, Color("8a6410"), 1)
	var r := Rect2(34, 1396 + b, 652, 150)
	Lino.button(self, r, "done", {"c": Lino.DIM if _on_it(r) else Lino.INK, "z": 88})
	hits.append([r, func(): _tap(); open("maps")])


# ---------------------------------------------------------------- settings

func _settings(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	_bar("settings", func(): back(), false, false)
	var y := _top() + 130.0
	var rh := 84.0
	var rows := [["sound", "sound"], ["music", "music"], ["vibration", "vibration"], ["track", "music_pick"], ["paper", "paper"],
		["camera height", "depth"], ["graphics", "graphics"], ["credits", "credits"], ["how to steer", "steer"]]
	if TESTS:
		rows.append(["test switches", "tests"])
	for e: Array in rows:
		var r := Rect2(24, y, v.x - 48, rh)
		Lino.text(self, e[0], Vector2(28, y + 54), 40, Lino.INK)
		draw_rect(Rect2(24, y + rh - 3, v.x - 48, 2), Lino.PALE)
		var key: String = e[1]
		match key:
			"sound", "music", "vibration":
				var on: bool = sp._game_on(key)
				_switch(Vector2(v.x - 32, y + 42), on)
				hits.append([r, func():
					_tap()
					Game.set_setting(key, not sp._game_on(key))
					if key == "music":
						g._radio()
					queue_redraw()])
			"music_pick":
				_cycle_row(r, "music", "MUSIC_CHOICES", "shuffle")
			"paper":
				var papers: Dictionary = _cc("PAPERS")
				var cur := String(cfg.get_value("dev", "paper", "white"))
				var ids := papers.keys()
				for i in ids.size():
					var sw := Rect2(v.x - 32 - (ids.size() - i) * 62 + 6, y + 18, 52, 52)
					var tex: Texture2D = _pic(papers[ids[i]]["tex"])
					draw_texture_rect_region(tex, sw, Rect2(40, 40, 120, 120))
					draw_rect(sw, Lino.INK, false, 6.0 if ids[i] == cur else 2.0)
					var pid: String = ids[i]
					hits.append([sw, func(): _tap(); _put("paper", pid)])
			"depth":
				var depths: Dictionary = _cc("DEPTHS")
				var cur := String(cfg.get_value("dev", "depth", "normal"))
				var ids := depths.keys()
				var at := ids.find(cur)
				for i in ids.size():
					var br := Rect2(v.x - 32 - (ids.size() - i) * 34 + 6, y + 26, 24, 34)
					draw_rect(br, Lino.INK if i <= at and at > 0 else Lino.PALE)
				hits.append([r, func(): _tap(); _put("depth", ids[(at + 1) % ids.size()])])
			"graphics":
				var cur := Graphics.pick(cfg)  # (how sharp it is drawn: graphics.gd)
				var x := v.x - 32.0
				for k in range(Graphics.CHOICES.size() - 1, -1, -1):
					var id: String = Graphics.CHOICES[k]
					var bw := maxf(92.0, Lino.width(Graphics.LABELS[id], 32) + 28.0)
					var br := Rect2(x - bw, y + 18, bw, 52)
					x -= bw
					Lino.block(self, br, Lino.INK if cur == id else Lino.PAPER, 191 + k, {"line": Lino.INK, "n": 0})
					Lino.text(self, Graphics.LABELS[id], br.get_center() + Vector2(0, 12), 32, Lino.PAPER if cur == id else Lino.INK, 0)
					hits.append([br, func(): _tap(); _put("graphics", id)])
			"steer":  # (the hint of the first lap, once more)
				if hint_again:
					Lino.text(self, "on the next lap", Vector2(v.x - 32, y + 54), 34, Lino.MUT, 1)
				else:
					Lino.icon(self, "go", Vector2(v.x - 56, y + 42), 1.1, Lino.INK)
				hits.append([r, func():
					_tap()
					hint_again = true
					cfg = g._load()
					SteerHint.again(cfg)
					cfg.save(g.SAVE)
					queue_redraw()])
			"credits", "tests":
				_arrow(Vector2(v.x - 48, y + 42), Lino.INK)
				hits.append([r, func(): _tap(); open(key)])
		y += rh
	var done := Rect2(24, _bottom() - 24 - 120, v.x - 48, 120)
	Lino.button(self, done, "done", {"c": Lino.INK, "z": 80, "s": 199})
	hits.append([done, func(): back()])


var hint_again := false  # "how to steer" was tapped


func _switch(right_mid: Vector2, on: bool) -> void:
	var r := Rect2(right_mid - Vector2(96, 26), Vector2(96, 52))
	draw_rect(r, Lino.INK if on else Lino.PALE)
	var k := Rect2(r.position + Vector2(56 if on else 6, 8), Vector2(34, 36))
	draw_rect(k, Lino.PAPER)


func _arrow(c: Vector2, col: Color) -> void:
	draw_line(c + Vector2(-20, 0), c + Vector2(16, 0), col, 5.0)
	draw_polyline(PackedVector2Array([c + Vector2(4, -13), c + Vector2(18, 0), c + Vector2(4, 13)]), col, 5.0)


func _cycle_row(r: Rect2, key: String, opts_name: String, def: String, ink := false) -> void:
	var opts: Dictionary = _cc(opts_name)
	var ids := opts.keys()
	if key == "car":
		ids = ids.filter(func(id: String) -> bool: return sp.garage.owns(id))
	var cur := String(cfg.get_value("dev", key, def))
	var name := String((opts.get(cur, opts[def]) as Dictionary)["name"]) if key != "car" else Lino.car_name(cur)
	name = name.get_slice(" (", 0).to_lower() if key != "car" else name
	Lino.text(self, name, Vector2(r.end.x - 4, r.position.y + 54), Lino.fit(name, 34, 300), Lino.PALE if ink else Lino.MUT, 1)
	hits.append([r, func():
		_tap()
		var at := ids.find(cur)
		_put(key, ids[(at + 1) % ids.size()])])


var _consts := {}
func _cc(name: String) -> Variant:  # (drift.gd's constants, looked up once)
	if not _consts.has(name):
		_consts[name] = sp._c(name)
	return _consts[name]


func _put(key: String, value: Variant) -> void:
	sp._set_dev(key, value)
	cfg = g._load()
	if key == "car" or picked != "" and not Vehicles.owns(cfg, picked):  # (a car chosen in the garage gives way to the test switch, or to losing it)
		picked = ""
	queue_redraw()


# ---------------------------------------------------------------- test switches (left out of the shop version: TESTS)

func _tests(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.INK)
	_bar("test switches", func(): back(), true, false)
	var y := _top() + 130.0
	var rh := 84.0
	var rows := ["open everything", "forget my wins", "car", "watch a rival", "jump to", "fps meter", "auto drive"]
	for i in rows.size():
		var r := Rect2(24, y, v.x - 48, rh)
		var red := i == 1
		Lino.text(self, rows[i], Vector2(28, y + 54), 40, Lino.SOFT_RED if red else Lino.PAPER)
		draw_rect(Rect2(24, y + rh - 3, v.x - 48, 2), Lino.DIM)
		match i:
			0:
				var on := bool(cfg.get_value("dev", "unlock_all", false))
				var sw := Rect2(v.x - 32 - 96, y + 16, 96, 52)
				draw_rect(sw, Lino.PAPER, false, 4.0)
				draw_rect(Rect2(sw.position + Vector2(56 if on else 8, 8), Vector2(32, 36)), Lino.GOLD if on else Lino.PAPER)
				hits.append([r, func(): _tap(); _put("unlock_all", not on)])
			1:
				var said: String = ["", "again to forget", "forgotten"][forget]
				Lino.text(self, said, Vector2(v.x - 32, y + 54), 34, Lino.PALE, 1)
				hits.append([r, func():
					if forget == 1:
						sp._forget_wins()
						forget = 2
						if picked != "" and not Vehicles.owns(g._load(), picked):  # (the garage's choice went with the wins)
							picked = ""
					elif forget == 0:
						_tap()
						forget = 1
						get_tree().create_timer(4.0).timeout.connect(func(): if is_instance_valid(self) and forget == 1: forget = 0; queue_redraw())
					cfg = g._load()
					queue_redraw()])
			2:
				_cycle_row(r, "car", "CARS", Vehicles.STARTER, true)
			3:
				_cycle_row(r, "watch", "WATCH", "off", true)
			4:
				_arrow(Vector2(v.x - 48, y + 42), Lino.PAPER)
				hits.append([r, func(): _tap(); jump_page = 0; open("jump")])
			5:
				var on := bool(cfg.get_value("dev", "fps", false))
				var sw := Rect2(v.x - 32 - 96, y + 16, 96, 52)
				draw_rect(sw, Lino.PAPER, false, 4.0)
				draw_rect(Rect2(sw.position + Vector2(56 if on else 8, 8), Vector2(32, 36)), Lino.GOLD if on else Lino.PAPER)
				hits.append([r, func(): _tap(); _put("fps", not on)])
			6:  # (a test tool: the car follows the race line by itself, perf_drive.gd)
				var on := bool(cfg.get_value("dev", "autodrive", false))
				var sw := Rect2(v.x - 32 - 96, y + 16, 96, 52)
				draw_rect(sw, Lino.PAPER, false, 4.0)
				draw_rect(Rect2(sw.position + Vector2(56 if on else 8, 8), Vector2(32, 36)), Lino.GOLD if on else Lino.PAPER)
				hits.append([r, func(): _tap(); _put("autodrive", not on)])
		y += rh
	Lino.cap(self, "not in the shop version", Vector2(28, _bottom() - 30), 24, Lino.PALE)


func _jump(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.INK)
	_bar("jump to", func(): back(), true, false)
	var all: Dictionary = _cc("JUMPS").duplicate()
	for k: String in TRY:  # (the moments, played straight over this page: moments.gd)
		all["mo_" + k] = {"name": TRY[k]["name"]}
	var ids := all.keys()
	var per := 5
	var pages := ceili(float(ids.size()) / per)
	var cur := String(cfg.get_value("dev", "jump", "off"))
	var y := _top() + 140.0
	for k in range(jump_page * per, mini(ids.size(), (jump_page + 1) * per)):
		var id: String = ids[k]
		var r := Rect2(24, y, v.x - 48, 100)
		Lino.block(self, r, Lino.GOLD if id == cur else Lino.PAPER, 200 + k, {"n": 2})
		var name := String(all[id]["name"]).get_slice(" (", 0)
		Lino.text(self, name, r.position + Vector2(20, 66), Lino.fit(name, 50, r.size.x - 100), Lino.INK)
		_arrow(Vector2(r.end.x - 44, r.get_center().y), Lino.INK)
		hits.append([r, func():
			_tap()
			if id.begins_with("mo_"):
				var m := Moments.new()
				m.g = g
				m.list = [TRY[id.trim_prefix("mo_")]["m"]]
				m.try = true
				add_child(m)
				m._next()
				return
			sp._set_dev("jump", id)
			g.home_requested.emit()])  # (the page is laid again for it)
		y += 118.0
	for i in pages:
		draw_rect(Rect2(v.x / 2 - pages * 15 + i * 30 + 3, y + 30, 24, 24), Lino.GOLD if i == jump_page else Lino.DIM)
	var bk := Rect2(24, _bottom() - 24 - 110, (v.x - 64) / 2, 110)
	var mo := Rect2(40 + (v.x - 64) / 2, _bottom() - 24 - 110, (v.x - 64) / 2, 110)
	Lino.text(self, "back", bk.get_center() + Vector2(0, 26), 72, Lino.PAPER, 0)
	Lino.button(self, mo, "more", {"c": Lino.PAPER, "z": 72, "s": 210})
	hits.append([bk, func(): back()])
	hits.append([mo, func(): _tap(); jump_page = (jump_page + 1) % pages; queue_redraw()])


# ---------------------------------------------------------------- credits

func _credits(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	var y := _top() + 140.0 - scroll
	var w := v.x - 56
	var f := Lino.small()
	for grp: Array in Credits.LIST:
		Lino.text(self, grp[0], Vector2(28, y + 44), 44, Lino.INK)
		y += 64.0
		for line: String in grp[1]:
			var lines := _wrap(f, line, 30, w)
			for l in lines:
				draw_string(f, Vector2(28, y + 30), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Lino.INK)
				y += 40.0
			y += 6.0
		draw_rect(Rect2(28, y + 10, w, 2), Lino.INK)
		y += 34.0
	scroll = minf(scroll, maxf(0.0, y + scroll - (_bottom() - 40.0)))
	draw_rect(Rect2(0, 0, v.x, _top() + 128.0), Lino.PAPER)
	_bar("credits", func(): back(), false, false)


static func _wrap(f: Font, s: String, z: int, w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in s.split(" "):
		var next := word if cur == "" else cur + " " + word
		if f.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = next
	if cur != "":
		out.append(cur)
	return out


# ---------------------------------------------------------------- leave?

func _quit(v: Vector2) -> void:
	var was := page
	page = under
	_draw_under(v)
	page = was
	draw_rect(Rect2(Vector2.ZERO, v), Color(Lino.INK, 0.55))
	var b := _bottom()
	var top := b - 24 - 110 - 16 - 130 - 150
	draw_rect(Rect2(0, top, v.x, v.y - top), Lino.PAPER)
	Lino.text(self, "leave?", Vector2(28, top + 110), 100, Lino.INK)
	var stay := Rect2(24, b - 24 - 110 - 16 - 130, v.x - 48, 130)
	var quit := Rect2(24, b - 24 - 110, v.x - 48, 110)
	Lino.button(self, stay, "stay", {"c": Lino.RED, "z": 90, "s": 220})
	Lino.button(self, quit, "quit", {"c": Lino.PAPER, "z": 70, "s": 221})
	hits.clear()
	hits.append([stay, func(): _tap(); back()])
	hits.append([quit, func(): get_tree().quit()])


func _draw_under(v: Vector2) -> void:
	match page:
		"home":
			_home(v)
		"maps":
			_in_middle(_maps, v)
		_:
			draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
