class_name Front
extends Control
## The pages in front of the game (the redesign's home, maps, settings, credits, test switches, quit), drawn flat on the
## screen over the pit. The pit is still the garage: "garage" lets it show through (page "pit"), and its hold still starts a
## run. Switch: ON (false brings back the old menus on the sheet: home_menu.gd and the settings in start_page.gd).

const ON := true
const TESTS := true  # the test switches row in the settings; false for the shop version
const SOON_DATE := ""
const FILM := true  # the film in the home page's road (false: the still picture)
const INTRO := true  # C1 when the app starts (false: straight to the home page)
const TEAR := 1.6  # s the car takes to tear the road open  # the next map's date on the coming-soon page, e.g. "15 January" ("" : no date line yet)
const Credits = preload("res://scripts/ui/credits.gd")
const Ladder = preload("res://scripts/ladder.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const HomeMenu = preload("res://scripts/home_menu.gd")
const MapDraw = preload("res://scripts/ui/map_draw.gd")

## The maps in their order on the page, then the coming-soon page. Names as in the design.
const PAGES := [
	{"id": "city", "name": "The city", "modes": ["city", "city_duel", "city_knockout"]},
	{"id": "airport", "name": "The airport", "modes": ["airport", "airport_duel", "airport_knockout"]},
	{"id": "mall", "name": "The parking lot", "modes": ["mall", "mall_duel", "mall_knockout"]},
	{"id": "winter", "name": "The winter village", "modes": ["winter", "winter_duel", "winter_knockout"]},
	{"id": "open_road", "name": "The open road", "modes": ["endless", "rush"]},
	{"id": "soon", "name": "coming soon", "modes": []},
]
## Each map's gold time for the Inazuma, s (the maps' _gold(): city_map.gd, air_map.gd, mall_map.gd, winter_map.gd), and
## the two slow cars' handicap (city_map.gd SLOWER). Kept in step by hand.
const GOLDS := {"city": 81.0, "airport": 88.0, "mall": 100.0, "winter": 112.0}
const SLOWER := {"datsun": 1.24, "pickup": 1.24}
const LOCK_GREY := Color("4a4750")
const SHUT := Color("e4ded2")

## The moments, to try from "jump to" (made-up wins: the save is not touched).
const TRY := {
	"medal": {"name": "a gold medal", "m": {"kind": "medal", "medal": 3, "time": "1:39.54", "gap": "−9.74", "count": 3, "tag": "time attack, the city"}},
	"duel": {"name": "the duel opens", "m": {"kind": "duel", "map": "city"}},
	"car": {"name": "a car is yours", "m": {"kind": "car", "id": "pickup"}},
	"map": {"name": "a map opens", "m": {"kind": "map", "map": "airport"}},
	"all": {"name": "everything unlocked", "m": {"kind": "all"}},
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
var press_t := 0.0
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
var film: VideoStreamPlayer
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
	if FILM and ResourceLoader.exists("res://art/ui/home_film.ogv") and not film_off:
		film = VideoStreamPlayer.new()
		film.stream = load("res://art/ui/home_film.ogv")
		film.loop = true
		film.volume_db = -80.0
		film.position = Vector2(-4000, 0)  # (its picture is drawn in the road: home)
		film.size = Vector2(8, 8)
		add_child(film)
		film.play()
	map_i = clampi(HomeMenu.map_i, 0, PAGES.size() - 1)
	var arrive: String = HomeMenu.arrive
	HomeMenu.arrive = ""
	if arrive == "pit":  # (a car just won, to drive)
		came = true
		open("pit")
	elif arrive != "":  # after a win: straight to the map that has something new, on the newest way to play it
		came = true
		var modes: Array = PAGES[map_i]["modes"]
		for i in modes.size():
			if _open(modes[i]):
				mode_of[PAGES[map_i]["id"]] = i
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
			intro.setup(self, film.get_video_texture() if film != null else _pic("res://art/ui/home_still.webp"))
			return  # (moments wait for the end of it: end_intro)
	Moments.play(self, g)  # (anything won and not shown yet: the game was closed on it)


## C1 is over (or was skipped with a touch): the road tears open, or is open at once.
func end_intro(skipped: bool) -> void:
	if intro == null:
		return
	intro.queue_free()
	intro = null
	tear = TEAR if skipped else 0.0
	if not skipped:
		Sfx.ui("rip_a", -4.0)
		Sfx.ui("screech", -10.0, 1.1)
	Moments.play(self, g)


func open(p: String) -> void:
	if p in ["settings", "quit"] and page not in ["settings", "tests", "jump", "credits", "quit"]:
		under = page
	page = p
	t = 0.0
	if p == "tests":
		forget = 0
	scroll = 0.0
	cfg = g._load()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_PASS if p == "pit" else Control.MOUSE_FILTER_STOP
	if p == "maps":
		_start_drawing()
	queue_redraw()


## The back button (drift.gd _back). False: nothing here took it.
func back() -> bool:
	if intro != null:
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
			open("pit")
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
	if page == "pit":
		modulate.a = move_toward(modulate.a, 1.0 if sp.mode == "home" else 0.0, delta * 5.0)
	else:
		modulate.a = 1.0
	if not down:
		slide = move_toward(slide, 0.0, maxf(abs(slide) * delta * 9.0, delta * 400.0))
	shake = maxf(0.0, shake - delta)
	if draw_map != null:
		draw_map.step(delta)
		if draw_map.done:
			_drawn(draw_map.id)
			draw_map = null
	if page in ["home", "maps", "car", "pit", "quit"] or t < 1.0 or slide != 0.0 or shake > 0.0:
		queue_redraw()  # (the still pages are drawn again only when touched: _gui_input)


# ---------------------------------------------------------------- touch

func _gui_input(e: InputEvent) -> void:
	if g.state != "home" or modulate.a < 0.5:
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
			press_t = t
			drag_dx = 0.0
			if draw_map != null and page == "maps":
				draw_map.hurry()  # (a touch finishes the drawing; a button still does its own job)
		elif down:
			down = false
			var moved := at.distance_to(press)
			if page in ["maps", "car"] and absf(drag_dx) > 90.0:
				_swipe(-1 if drag_dx > 0.0 else 1)
			elif moved < 30.0:
				var f := _hit(at)
				if f.is_valid():
					f.call()
		accept_event()
	elif e is InputEventScreenDrag:
		queue_redraw()
		if page == "pit" or not down:
			return
		at = e.position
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


## Whether a touch here is the game's (a hold on the pit), not the pages'.
func lets_through(at: Vector2) -> bool:
	return page == "pit" and (modulate.a < 0.5 or not _hit(at).is_valid())  # (pieces still fading in: the pit's)


func _hit(at: Vector2) -> Callable:
	for i in range(hits.size() - 1, -1, -1):
		if (hits[i][0] as Rect2).grow(10.0).has_point(at):
			return hits[i][1]
	return Callable()


func _swipe(d: int) -> void:
	if page == "car":
		var c := clampi(car_i + d, 0, Vehicles.ORDER.size() - 1)
		if c != car_i:
			Sfx.ui("ui/tap", -14.0, 1.2)
			slide += d * size.x
			car_i = c
		return
	var k := clampi(map_i + d, 0, PAGES.size() - 1)
	if k == map_i:
		return
	Sfx.ui("ui/tap", -14.0, 1.2)
	slide = slide + d * size.x
	map_i = k
	_sync()
	_start_drawing()


func _sync() -> void:
	var p: Dictionary = PAGES[map_i]
	if p["id"] == "soon":
		return
	for i in HomeMenu.MAPS.size():
		if HomeMenu.MAPS[i]["id"] == p["id"]:
			HomeMenu.map_i = i
			HomeMenu.mode_i = int(mode_of.get(p["id"], 0))


func _tap() -> void:
	Sfx.tap()
	Game.vibrate(8)


# ---------------------------------------------------------------- what the save says

func _car() -> String:
	return String(cfg.get_value("dev", "car", Vehicles.STARTER))


func _open(id: String) -> bool:
	if id in ["open_road", "endless", "rush", "soon"]:
		return true
	return Ladder.is_open(cfg, id)


static func gold_of(map: String, car: String) -> float:
	var times: Dictionary = preload("res://scripts/timed_map.gd").MEDALS["run"]
	return float(GOLDS[map]) * float(SLOWER.get(car, lerpf(1.0, float(times.get(car, times["evo"])) / float(times["evo"]), 0.5)))


## The best lap on a map with any car (0: none).
func _best_lap(map: String) -> float:
	var kept: String = Ladder.KEPT[map]
	var best := 0.0
	if cfg.has_section(kept):
		for key in cfg.get_section_keys(kept):
			if key.begins_with("run_") and not key.begins_with("run_t"):
				var v := float(cfg.get_value(kept, key, 0.0))
				if v > 0.0 and (best == 0.0 or v < best):
					best = v
	return best


func _medal(map: String) -> int:
	var best := int(cfg.get_value(Ladder.KEPT[map], "medal_run", 0))
	if cfg.has_section(Ladder.KEPT[map]):
		for key in cfg.get_section_keys(Ladder.KEPT[map]):
			if key.begins_with("medal_run_"):
				best = maxi(best, int(cfg.get_value(Ladder.KEPT[map], key)))
	return best


## How far a map has been played, of 5: its medal points, the duel, the elimination.
func _done(map: String) -> int:
	if not Ladder.KEPT.has(map):
		return 0
	var n := mini(Ladder.medals(cfg, map), Ladder.MEDALS)
	if Vehicles.won(cfg, Ladder.PRIZE[map]):
		n += 1
	if int(cfg.get_value("knockout", map, 9)) <= Ladder.THROUGH:
		n += 1
	return n


func _stations() -> int:
	var best := 0
	if cfg.has_section("rush"):
		for key in cfg.get_section_keys("rush"):
			if key.begins_with("stations_"):
				best = maxi(best, int(cfg.get_value("rush", key, 0)))
	return best


static func _place_name(map: String) -> String:
	return {"city": "the city", "airport": "the airport", "mall": "the parking lot", "winter": "the winter village"}.get(map, map)


static func _cap1(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	hits.clear()
	var v := size
	match page:
		"pit":
			_pit_bar()
			return
		"home":
			_home(v)
		"maps":
			_maps(v)
		"sheet":
			_sheet(v)
		"car":
			_cars(v)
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
		_pics[path] = load(path)
	return _pics[path]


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
	var mode: String = sp.menu.mode_id()
	var map: String = sp.menu.map_id()
	var kind := "time" if mode == map else ("free" if mode == "endless" else ("rush" if mode == "rush" else mode.get_slice("_", 1)))
	var name: String = {"time": "time attack", "duel": "duel", "knockout": "elimination", "free": "free run", "rush": "checkpoint rush"}[kind]
	var place := ""
	for p: Dictionary in PAGES:
		if p["id"] == map:
			place = p["name"]
	var w := maxf(Lino.width(name, 46), Lino.small().get_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x) + 110.0
	var r := Rect2(16, y, minf(w, v.x - 140), 118)
	Lino.block(self, r, Lino.INK, 81, {"n": 2})
	Lino.icon(self, "back", r.position + Vector2(40, 59), 0.9, Lino.PAPER)
	Lino.text(self, name, r.position + Vector2(80, 56), Lino.fit(name, 46, r.size.x - 96), Lino.PAPER)
	Lino.cap(self, place, r.position + Vector2(82, 94), 26, Lino.PALE)
	hits.append([r, func(): _tap(); open("maps")])
	var gr := Rect2(v.x - 104, y, 88, 88)
	Lino.icon(self, "gear", gr.get_center(), 1.0, Lino.INK)
	hits.append([gr, func(): _tap(); open("settings")])
	# the car's card
	var b := _bottom()
	var card := Rect2(16, b - 16 - 200, v.x - 32, 200)
	Lino.block(self, card, Lino.INK, 82, {"n": 2})
	var car: String = sp.garage.driven()  # (read fresh: a swap saves the new car after this page opened)
	var pic := Lino.car_pic(car)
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
		draw_texture_rect(pic, Rect2(x + (v.x - pw) / 2, top + ph - phh - 8, pw, phh), false)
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
	if own:
		Lino.button(self, br, "drive", {"c": Lino.RED, "hold": true, "z": 110, "s": 310})
		if here:
			hits.append([br, func(): _choose(id)])
		return
	var map := ""
	for m: String in Ladder.PRIZE:
		if Ladder.PRIZE[m] == id:
			map = m
	if map == "":
		Lino.block(self, br, Lino.PAPER, 311, {"line": Lino.INK, "lw": 5, "n": 0})
		Lino.text(self, "no race yet", br.get_center() + Vector2(0, 24), 70, Lino.LOCKED, 0)
		return
	var go := Callable()
	if here:
		go = func():
			_tap()
			for i in PAGES.size():
				if PAGES[i]["id"] == map:
					map_i = i
			mode_of[map] = 1 if _open(map + "_duel") else 0
			_sync()
			open("maps")
	if _open(map):
		var s := "win it in " + _place_name(map)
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


## Drive this car: back to the pit, where it takes over from the one doing tricks (garage.gd's swap).
func _choose(id: String) -> void:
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
	if ok:
		var pic: Texture2D = film.get_video_texture() if film != null and film.is_playing() else _pic("res://art/ui/home_still.webp")
		var uvs := PackedVector2Array()
		for p in band:
			uvs.append(Vector2(p.x / v.x, p.y / v.y))
		draw_colored_polygon(band, Color.WHITE, uvs, pic)
		var edge := band.duplicate()
		edge.append(band[0])
		draw_polyline(edge, Lino.PAPER, 8.0)
		if tu < 1.0:  # (the car tearing it, at its end)
			var a2 := _road_mid(k, tu)
			var a1 := _road_mid(k, maxf(0.0, tu - 0.02))
			var car := Lino.top_pic(_car())
			if car != null:
				var cs := 150.0 * k / car.get_height()
				draw_set_transform(a2, (a2 - a1).angle() + PI / 2.0, Vector2.ONE * cs)
				draw_texture(car, -car.get_size() / 2.0)
				draw_set_transform(Vector2.ZERO)
	var na := Lino.pop(tear - 0.05, 0.25) if tear > 0.05 else 0.0
	if na > 0.0:
		var nk := minf(1.0, k / 0.92)  # (a shorter screen: the road is shorter, so is the name inside it)
		var z1 := Lino.fit("Doodle", 400, 440) * nk
		var z2 := Lino.fit("Drift", 400, 440) * nk
		draw_set_transform(Vector2(215, 486 * k + 40 * nk), deg_to_rad(-5.0), Vector2.ONE * na)
		Lino.text(self, "Doodle", Vector2(0, z1 * 0.8), z1, Lino.PAPER)
		Lino.text(self, "Drift", Vector2(0, z1 * 0.8 + z2 * 0.83), z2, Lino.PAPER)
		draw_set_transform(Vector2.ZERO)
	if tear < TEAR:
		return
	var b := _bottom()
	var a := Lino.out3(clampf(minf(t, tear - TEAR) / 0.45, 0.0, 1.0))
	var off := (1.0 - a) * 300.0
	var play := Rect2(34, b - 34 - 130 - 16 - 170 + off, v.x - 68, 170)
	Lino.button(self, play, "maps", {"c": Lino.RED, "z": 120, "s": 91})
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
	hits.append([gar, func(): _tap(); open("pit")])
	hits.append([set_, func(): _tap(); open("settings")])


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

func _maps(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	_bar("", func(): _tap(); open("home"))
	for d in [-1, 0, 1]:
		var k: int = map_i + d
		if k < 0 or k >= PAGES.size():
			continue
		var x: float = slide + d * v.x
		if absf(x) >= v.x:
			continue
		_map_page(k, x, d == 0)
	# the dots
	var n := PAGES.size()
	var y := _bottom() - 22.0
	for i in n:
		var r := Rect2(v.x / 2 - n * 15 + i * 30 + 3, y, 24, 6)
		draw_rect(r, Lino.INK if i == map_i else Lino.PALE)


func _map_page(k: int, x: float, here: bool) -> void:
	var p: Dictionary = PAGES[k]
	var id: String = p["id"]
	var v := size
	var b := _bottom() - 44.0
	var top := _top() + 110.0
	# room for the rows decides the picture (short screens: the picture shrinks first)
	var rows_h: float = 0.0 if id == "soon" else (104.0 + (p["modes"].size() - 1) * 74.0)
	var below: float = 150.0 + 28.0 + rows_h + 30.0 + 150.0
	var pic := clampf(b - below - top - 10.0, 260.0, 560.0)
	var pr := Rect2(x + (v.x - pic) / 2.0, top, pic, pic)
	var y := pr.end.y + 10.0
	if id == "soon":
		_soon(x, pr, y, b)
		return
	var locked := not _open(id)
	if locked:
		_locked(k, x, pr, y, b, here)
		return
	if here and draw_map != null and draw_map.id == id:
		draw_map.draw(self, pr)
	else:
		draw_texture_rect(_pic("res://art/ui/maps/m_%s.webp" % id), pr, false)
	# the name
	var tr := Rect2(x + 24, y, v.x - 48, 150)
	var gold := here and draw_map != null and draw_map.id == id and draw_map.gold > 0.0
	Lino.block(self, tr, Lino.INK, 100 + k)
	var right := ""
	if id == "open_road":
		var s := int(cfg.get_value("best", "score", 0))
		right = Lino.thousands(s) if s > 0 else ""
	else:
		var bl := _best_lap(id)
		right = Lino.clock(bl) if bl > 0.0 else ""
	var nz := Lino.fit(p["name"], 92, tr.size.x - 40 - (Lino.width(right, 40) + 20 if right != "" else 0))
	Lino.text(self, p["name"], tr.position + Vector2(20, 92), nz, Lino.GOLD if gold else Lino.PAPER)
	if right != "":
		if id == "open_road":
			Lino.cap(self, "best", tr.end - Vector2(20, 54), 22, Lino.PALE, 1)
		Lino.text(self, right, tr.end - Vector2(20, 18), 40, Lino.PAPER, 1)
	if id != "open_road":
		Lino.cuts(self, tr.position.x + 20, tr.end.y - 34, 300, 18, 5, float(_done(id)), Lino.GOLD, Lino.DIM)
	y = tr.end.y + 28.0
	# the ways to play
	var modes: Array = p["modes"]
	var chosen := int(mode_of.get(id, 0))
	if not _open(modes[chosen]):
		chosen = 0
		mode_of[id] = 0
	for i in modes.size():
		var h := 104.0 if i == chosen else 74.0
		var r := Rect2(x + 24, y, v.x - 48, h)
		_row(id, String(modes[i]), i, r, i == chosen, here)
		y += h
	# drive
	var dr := Rect2(x + 24, b - 150, v.x - 48, 150)
	Lino.button(self, dr, "drive", {"c": Lino.RED, "z": 110, "s": 120})
	if here:
		hits.append([dr, _drive])


## One way to play: its name, and on the right what has been done in it. The chosen one is bigger, with a red mark and a
## line under it. A shut one is grey with a lock, and says what opens it.
func _row(map: String, mode: String, i: int, r: Rect2, chosen: bool, here: bool) -> void:
	var kind := "time" if mode == map else mode.get_slice("_", 1)
	if mode == "endless":
		kind = "free"
	elif mode == "rush":
		kind = "rush"
	var open_ := _open(mode)
	var jig := sin(t * 60.0) * 8.0 * shake / 0.4 if shake > 0.0 and shake_row == i else 0.0
	r.position.x += jig
	var name: String = {"time": "time attack", "duel": "duel", "knockout": "elimination", "free": "free run", "rush": "checkpoint rush"}[kind]
	if not open_:
		Lino.block(self, r.grow_individual(0, -6, 0, -6), SHUT, 130 + i, {"n": 0})
		Lino.text(self, name, r.position + Vector2(16, 44), 44, Lino.LOCKED)
		var why := "a gold medal opens it" if kind == "duel" else "win the duel to open it"
		Lino.cap(self, why, r.position + Vector2(16, 70), 24, Lino.LOCKED)
		Lino.icon(self, "lock", Vector2(r.end.x - 40, r.get_center().y), 0.9, Lino.LOCKED)
		if here:
			hits.append([r, func(): Sfx.ui("ui/reject", -10.0); shake = 0.4; shake_row = i])
		return
	var nx := r.position.x + (40.0 if chosen else 0.0)
	if chosen:
		draw_colored_polygon(PackedVector2Array([r.position + Vector2(4, 22), r.position + Vector2(26, 38), r.position + Vector2(4, 54)]), Lino.RED)
	Lino.text(self, name, Vector2(nx, r.position.y + (56.0 if chosen else 48.0)), 56 if chosen else 46, Lino.INK)
	if chosen:
		Lino.cap(self, _sub(map, kind), Vector2(nx, r.position.y + 88), 24, Lino.MUT)
	draw_rect(Rect2(r.position.x, r.end.y - 4, r.size.x, 3), Lino.INK)
	# on the right
	var c := Vector2(r.end.x - 34, r.position.y + (40.0 if chosen else 36.0))
	match kind:
		"time":
			var m := _medal(map)
			if m > 0:
				Lino.medal(self, m, c, 20, Lino.INK)
		"duel":
			var prize: String = Ladder.PRIZE[map]
			var pic := Lino.car_pic(prize)
			if pic != null:
				draw_texture_rect(pic, Rect2(c - Vector2(60, 26), Vector2(84, 52)), false)
		"knockout":
			var pl := int(cfg.get_value("knockout", map, 9))
			if pl <= 5:
				var s := str(pl) + Lino.ordinal(pl)
				var w := Lino.width(s, 34) + 20
				Lino.block(self, Rect2(r.end.x - w, c.y - 24, w, 48), Lino.GOLD if pl <= Ladder.THROUGH else Lino.PALE, 140 + i, {"n": 0})
				Lino.text(self, s, Vector2(r.end.x - w / 2, c.y + 13), 34, Lino.INK, 0)
		"free":
			var s := int(cfg.get_value("best", "score", 0))
			if s > 0:
				Lino.text(self, Lino.thousands(s), Vector2(r.end.x - 4, c.y + 14), 36, Lino.DIM, 1)
		"rush":
			var n := _stations()
			if n > 0:
				Lino.icon(self, "pump", Vector2(r.end.x - 70, c.y), 0.8, Lino.DIM)
				Lino.text(self, str(n), Vector2(r.end.x - 4, c.y + 14), 36, Lino.DIM, 1)
	if here:
		hits.append([r, func():
			if chosen:
				_drive()
				return
			_tap()
			mode_of[map] = i
			_sync()
			queue_redraw()])


func _sub(map: String, kind: String) -> String:
	match kind:
		"time":
			var gd := gold_of(map, _car())
			return "gold %s, silver %s" % [Lino.clock(gd, 1), Lino.clock(gd * 1.1, 1)]
		"duel":
			var prize: String = Ladder.PRIZE[map]
			return ("won, the %s is yours" if Vehicles.won(cfg, prize) else "two laps, prize: %s") % Lino.car_name(prize)
		"knockout":
			var k := Ladder.ORDER.find(map)
			if k >= 0 and k < Ladder.ORDER.size() - 1:
				return "1st or 2nd opens " + _cap1(_place_name(Ladder.ORDER[k + 1]))
			return "three laps, the last one drops out"
		"free":
			return "one road, no end"
		"rush":
			return "reach the next petrol station"
	return ""


func _drive() -> void:
	var p: Dictionary = PAGES[map_i]
	if p["modes"].is_empty():
		return
	var mode: String = p["modes"][int(mode_of.get(p["id"], 0))]
	if not _open(mode):
		return
	Sfx.ui("ui/start", -8.0)
	Game.vibrate(15)
	_sync()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mode == "endless":
		g.again_requested.emit()  # (main.gd: a fresh run, the page rubbed away over it)
	else:
		g.map_requested.emit(mode)


## A map still shut: its faded picture with a lock, what opens it, and a button to the map that does.
func _locked(k: int, x: float, pr: Rect2, y: float, b: float, here: bool) -> void:
	var p: Dictionary = PAGES[k]
	var id: String = p["id"]
	var v := size
	var grey: Texture2D = _pic("res://art/ui/maps/m_%s_grey.webp" % id)
	draw_texture_rect(grey, pr, false, Color(1, 1, 1, 0.7))
	var lr := Rect2(pr.get_center().x - 46, pr.end.y - 120, 92, 96)
	Lino.block(self, lr, Lino.INK, 150 + k, {"line": Lino.PAPER, "lw": 5, "n": 0})
	Lino.icon(self, "lock", lr.get_center(), 1.3, Lino.PAPER)
	var tr := Rect2(x + 24, y, v.x - 48, 130)
	Lino.block(self, tr, LOCK_GREY, 160 + k)
	Lino.text(self, p["name"], tr.position + Vector2(20, 90), Lino.fit(p["name"], 88, tr.size.x - 40), Lino.PAPER)
	var prev: String = Ladder.ORDER[maxi(0, Ladder.ORDER.find(id) - 1)]
	var yy := tr.end.y + 40.0
	Lino.cap(self, "to open it", Vector2(x + 24, yy), 24, Lino.MUT)
	Lino.text(self, "come 1st or 2nd", Vector2(x + 24, yy + 62), Lino.fit("come 1st or 2nd", 66, v.x - 48), Lino.INK)
	var line := "in the elimination in " + _place_name(prev)
	Lino.text(self, line, Vector2(x + 24, yy + 108), Lino.fit(line, 38, v.x - 48), Lino.RED)
	# the podium, and an arrow to the map it is on
	var py := b - 150 - 30
	if py - (yy + 130) > 110.0:
		EndPage._podium(self, Vector2(x + 40, py - 4), 2.4, 1)
		draw_rect(Rect2(x + 24, py, v.x - 48, 4), Lino.INK)
		var to: Texture2D = _pic("res://art/ui/maps/m_%s.webp" % prev)
		draw_texture_rect(to, Rect2(x + v.x - 150, py - 110, 104, 104), false)
		draw_arc(Vector2(x + v.x - 230, py - 30), 46, PI * 1.1, PI * 1.75, 12, Lino.INK, 7)
	var dr := Rect2(x + 24, b - 150, v.x - 48, 150)
	var go := "go to " + _place_name(prev)
	Lino.button(self, dr, go, {"c": Lino.RED, "z": 76, "s": 121})
	if here:
		hits.append([dr, func():
			_tap()
			var to_i := 0
			for i in PAGES.size():
				if PAGES[i]["id"] == prev:
					to_i = i
			slide = (map_i - to_i) * -size.x
			map_i = to_i
			_sync()
			_start_drawing()])


## The page after the last map: more is coming.
func _soon(x: float, pr: Rect2, y: float, b: float) -> void:
	var v := size
	draw_texture_rect(_pic("res://art/ui/maps/m_soon1.webp"), pr, false)
	var tr := Rect2(x + 24, y, v.x - 48, 130)
	Lino.block(self, tr, LOCK_GREY, 170)
	Lino.text(self, "coming soon", tr.position + Vector2(20, 92), Lino.fit("coming soon", 96, tr.size.x - 40), Lino.PAPER)
	var yy := tr.end.y + 16.0
	var tiles := [["a new map", "being drawn right now"], ["new races", "a time to beat, a duel, an elimination"], ["a new car", "yours when you win the duel"]]
	var room := (b - 96.0) - yy
	var th := clampf(room / 3.0 - 10.0, 64.0, 108.0)
	for i in 3:
		var r := Rect2(x + 24, yy + i * (th + 10.0), v.x - 48, th)
		Lino.block(self, r, SHUT, 171 + i, {"n": 0})
		Lino.text(self, tiles[i][0], r.position + Vector2(20, th * 0.5 + 6), 46, Lino.LOCKED)
		if th > 90.0:
			Lino.cap(self, tiles[i][1], r.position + Vector2(20, th * 0.5 + 40), 24, Lino.LOCKED)
	var line := "more maps are on the way" if SOON_DATE == "" else "next map, " + SOON_DATE
	var gr := Rect2(x + 24, b - 84, v.x - 48, 84)
	Lino.block(self, gr, Lino.GOLD, 175, {"n": 3})
	Lino.text(self, line, gr.get_center() + Vector2(0, 18), Lino.fit(line, 52, gr.size.x - 40), Lino.INK, 0)


func _start_drawing() -> void:
	draw_map = null
	if page != "maps":
		return
	var id: String = PAGES[map_i]["id"]
	if id == "soon" or not _open(id) or bool(cfg.get_value("drawn", id, false)):
		return
	draw_map = MapDraw.new(id)


func _drawn(id: String) -> void:
	cfg = g._load()
	cfg.set_value("drawn", id, true)
	cfg.save(g.SAVE)


# ---------------------------------------------------------------- the whole sheet

func _sheet(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	var y := _top() + 20.0
	var total := 0
	var all := 0
	for m: String in Ladder.ORDER:
		total += _done(m)
		all += 5
	Lino.icon(self, "back", Vector2(44, y + 48), 1.0, Lino.INK)
	hits.append([Rect2(0, y, 120, 100), func(): _tap(); open("maps")])
	Lino.text(self, str(total), Vector2(84, y + 92), 110, Lino.INK)
	Lino.text(self, "of %d" % all, Vector2(94 + Lino.width(str(total), 110), y + 88), 40, Lino.INK)
	var s := int(cfg.get_value("best", "score", 0))
	if s > 0:
		Lino.cap(self, "open road, best", Vector2(v.x - 28, y + 40), 22, Lino.MUT, 1)
		Lino.text(self, Lino.thousands(s), Vector2(v.x - 28, y + 86), 44, Lino.INK, 1)
	Lino.cuts(self, 28, y + 112, v.x - 56, 22, all, float(total), Lino.GOLD, Lino.PALE)
	y += 160.0
	var cw := (v.x - 56 - 20) / 2.0
	var ph := minf(cw, (_bottom() - y - 470.0) / 2.0 - 70.0)
	for i in 4:
		var id: String = Ladder.ORDER[i]
		var r := Rect2(28 + (i % 2) * (cw + 20), y + (i / 2) * (ph + 90), cw, ph)
		var open_ := _open(id)
		var pic: Texture2D = _pic("res://art/ui/maps/m_%s%s.webp" % [id, "" if open_ else "_grey"])
		draw_texture_rect(pic, Rect2(r.get_center().x - ph / 2, r.position.y, ph, ph), false, Color(1, 1, 1, 1.0 if open_ else 0.6))
		var tag := Rect2(r.position.x, r.end.y - 10, cw, 52)
		var done := _done(id) >= 5
		Lino.block(self, tag, Lino.GOLD if done else Lino.INK, 180 + i, {"n": 0})
		Lino.text(self, PAGES[i]["name"], tag.position + Vector2(10, 38), Lino.fit(PAGES[i]["name"], 34, cw - 20), Lino.INK if done else Lino.PAPER)
		Lino.cuts(self, r.position.x, tag.end.y + 8, cw, 12, 5, float(_done(id)), Lino.GOLD, Lino.PALE)
		hits.append([Rect2(r.position, Vector2(cw, ph + 70)), func(): _tap(); map_i = i; _sync(); open("maps")])
	y += 2.0 * (ph + 90) + 10.0
	var ids: Array = Vehicles.ORDER
	var mine := ids.filter(func(id: String) -> bool: return Vehicles.owns(cfg, id))
	Lino.text(self, "cars", Vector2(28, y + 50), 52, Lino.INK)
	Lino.text(self, str(mine.size()), Vector2(v.x - 100, y + 50), 52, Lino.INK, 1)
	Lino.cap(self, "of %d" % ids.size(), Vector2(v.x - 90, y + 48), 24, Lino.MUT)
	draw_rect(Rect2(28, y + 64, v.x - 56, 3), Lino.INK)
	y += 80.0
	var gw := (v.x - 56) / 3.0
	var gh := minf(gw * 0.62, (_bottom() - y - 20.0) / 3.0 - 30.0)
	for i in ids.size():
		var id: String = ids[i]
		var c := Vector2(28 + (i % 3 + 0.5) * gw, y + (i / 3) * (gh + 34) + gh / 2)
		var pic := Lino.car_pic(id, "" if mine.has(id) else "ink")
		if pic != null:
			draw_texture_rect(pic, Rect2(c - Vector2(gh * 0.81, gh / 2), Vector2(gh * 1.62, gh)), false)
		Lino.cap(self, Lino.car_name(id), c + Vector2(0, gh / 2 + 24), 24, Lino.MUT, 0)


# ---------------------------------------------------------------- settings

func _settings(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	_bar("settings", func(): back(), false, false)
	var y := _top() + 130.0
	var rh := 84.0
	var rows := [["sound", "sound"], ["music", "music"], ["vibration", "vibration"], ["track", "music_pick"], ["paper", "paper"],
		["camera height", "depth"], ["graphics", "graphics"], ["credits", "credits"]]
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
				var cur := String(cfg.get_value("dev", "graphics", "high"))
				var lo := Rect2(v.x - 32 - 184, y + 18, 90, 52)
				var hi := Rect2(v.x - 32 - 92, y + 18, 92, 52)
				Lino.block(self, lo, Lino.INK if cur == "low" else Lino.PAPER, 191, {"line": Lino.INK, "n": 0})
				Lino.block(self, hi, Lino.INK if cur == "high" else Lino.PAPER, 192, {"line": Lino.INK, "n": 0})
				Lino.text(self, "low", lo.get_center() + Vector2(0, 12), 32, Lino.PAPER if cur == "low" else Lino.INK, 0)
				Lino.text(self, "high", hi.get_center() + Vector2(0, 12), 32, Lino.PAPER if cur == "high" else Lino.INK, 0)
				hits.append([lo, func(): _tap(); _put("graphics", "low")])
				hits.append([hi, func(): _tap(); _put("graphics", "high")])
			"credits", "tests":
				_arrow(Vector2(v.x - 48, y + 42), Lino.INK)
				hits.append([r, func(): _tap(); open(key)])
		y += rh
	var done := Rect2(24, _bottom() - 24 - 120, v.x - 48, 120)
	Lino.button(self, done, "done", {"c": Lino.INK, "z": 80, "s": 199})
	hits.append([done, func(): back()])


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
	queue_redraw()


# ---------------------------------------------------------------- test switches (left out of the shop version: TESTS)

func _tests(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Lino.INK)
	_bar("test switches", func(): back(), true, false)
	var y := _top() + 130.0
	var rh := 84.0
	var rows := ["open everything", "forget my wins", "car", "watch a rival", "jump to"]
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
			_maps(v)
		_:
			draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
