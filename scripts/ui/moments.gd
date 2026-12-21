class_name Moments
extends Control
## The big moments (the redesign's part 6): a medal, the duel opens, a car is yours, a map opens, everything unlocked.
## Each is a full page that draws itself in; a touch finishes it, a touch after that goes on, and its button goes into what
## was won. They play over the end page of the run that won them; any missed (the game was closed) play over the home
## page the next time. What is still to be shown is kept in the save ([news] open / cars, the ladder's), and each is
## crossed off as it starts. Switch: ON.

const ON := true
const Ladder = preload("res://scripts/ladder.gd")
const DriftPoints = preload("res://scripts/drift_points.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const HomeMenu = preload("res://scripts/home_menu.gd")
## You win a map: only the quick finish (V5.MO.t8): the lock falls, the colours run down over the faded picture in one
## sweep and the tools glide to their places; the faded picture goes and the name turns gold. false: the old one.
const MapDraw = preload("res://scripts/ui/map_draw.gd")
const QUICK_MAP := true
const QUICK_LEN := 2.95
var md: MapDraw
var md_t := 0.0
var md_go := false  # the map moment's drawing has started (it is made, with its pictures, as the moment starts: _next)
var md_place := -1  # the place in the elimination that opened the map (read from the save once, not each frame)
const LEN := {"medal": 2.2, "duel": 1.9, "car": 2.8, "map": 3.2, "all": 3.2}  # s until each stands still

var g: Node
var list: Array = []  # {kind, ...}, played in order
var cur := {}
var t := 0.0
var hits: Array = []  # [Rect2, Callable]
var done_fn := Callable()  # (when the last one is gone)
var try := false  # made-up ones (test switches): the save is not touched


## What is waiting in the save, in the order it is shown. `first` (a medal from the run) goes before it.
static func waiting(cfg: ConfigFile, first: Array = []) -> Array:
	var out: Array = first.duplicate()
	for id: String in Ladder.due(cfg, "open"):
		if id.ends_with("_duel"):
			out.append({"kind": "duel", "map": id.get_slice("_", 0)})
	for id: String in Ladder.due(cfg, "cars"):
		out.append({"kind": "car", "id": id})
	for id: String in Ladder.due(cfg, "open"):
		if not id.contains("_"):
			out.append({"kind": "map", "map": id})
	if _all_done(cfg) and not bool(cfg.get_value("news", "all", false)):
		out.append({"kind": "all"})
	return out


static func _all_done(cfg: ConfigFile) -> bool:
	for m: String in Ladder.ORDER:
		if not Ladder.is_open(cfg, m) or not Vehicles.won(cfg, Ladder.PRIZE[m]):
			return false
	return int(cfg.get_value("knockout", Ladder.ORDER[-1], 9)) <= Ladder.THROUGH


## Plays what is waiting over `parent` (false: nothing was). `on_done` runs when the last one is gone.
static func play(parent: Control, game: Node, first: Array = [], on_done := Callable()) -> bool:
	if not ON:
		return false
	var l := waiting(game._load(), first)
	if l.is_empty():
		return false
	var m := Moments.new()
	m.g = game
	m.list = l
	m.done_fn = on_done
	parent.add_child(m)
	m._next()
	return true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = get_viewport_rect().size


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	t += delta / maxf(Engine.time_scale, 0.05)  # (the run under it may be in slow motion)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		accept_event()
		return
	if e is InputEventScreenTouch:
		accept_event()
		if e.pressed or e.index != 0:
			return
		if t < float(LEN[cur["kind"]]):
			t = float(LEN[cur["kind"]])  # (a touch: it stands finished)
			return
		for i in range(hits.size() - 1, -1, -1):
			if (hits[i][0] as Rect2).grow(10.0).has_point(e.position):
				(hits[i][1] as Callable).call()
				return
		_next()  # (a touch anywhere else: on to the next)
	elif e is InputEventScreenDrag:
		accept_event()


## The next one, crossed off in the save as it starts.
func _next() -> void:
	md = null
	md_go = false
	md_place = -1
	if list.is_empty():
		if done_fn.is_valid():
			done_fn.call()
		queue_free()
		return
	cur = (list.pop_front() as Dictionary).duplicate()
	t = 0.0
	var cfg: ConfigFile = g._load()
	cur["mine"] = String(cfg.get_value("dev", "car", Vehicles.STARTER))  # (read once here, not every frame)
	cur["owned"] = Vehicles.ORDER.filter(func(x: String) -> bool: return Vehicles.owns(cfg, x)).size()
	if String(cur.get("kind", "")) == "map" and cur.has("map"):  # (its fifteen or so pictures load now, not in the middle of it)
		md = MapDraw.new(String(cur["map"]))
	match cur["kind"] if not try else "":
		"duel":
			cfg.set_value("news", "open", Ladder.due(cfg, "open").filter(func(x: String) -> bool: return x != cur["map"] + "_duel"))
		"map":
			cfg.set_value("news", "open", Ladder.due(cfg, "open").filter(func(x: String) -> bool: return x != cur["map"]))
		"car":
			cfg.set_value("news", "cars", Ladder.due(cfg, "cars").filter(func(x: String) -> bool: return x != cur["id"]))
			cfg.set_value("news", "open", Ladder.due(cfg, "open").filter(func(x: String) -> bool: return not x.ends_with("_knockout")))  # (told on the duel's page)
		"all":
			cfg.set_value("news", "all", true)
	if not try:
		cfg.save(g.SAVE)
	match cur["kind"]:
		"medal":
			Sfx.ui("ui/medal", -4.0)
		"duel":
			Sfx.ui("ui/stamp_1", -4.0, 0.8)
		"car", "map":
			Sfx.ui("ui/best", -4.0)
		"all":
			Sfx.ui("ui/rustle", -4.0)
	Game.vibrate(30)


# ---------------------------------------------------------------- where each button goes

func _unfreeze() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0


func _go_map(map: String, arrive: String) -> void:
	for i in HomeMenu.MAPS.size():
		if HomeMenu.MAPS[i]["id"] == map:
			HomeMenu.map_i = i
			HomeMenu.last_map = i
	HomeMenu.arrive = arrive
	_leave(func(): g._home())


func _leave(then: Callable) -> void:
	Sfx.ui("ui/start", -8.0)
	list.clear()  # (what is left stays in the save, for the next time)
	_unfreeze()
	then.call()
	queue_free()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	hits.clear()
	if cur.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Lino.INK if cur["kind"] in ["duel", "car"] else Lino.PAPER)
	var f := clampf((_bottom() - _top() - 154.0) / 1126.0, 0.6, 1.0)  # (a short screen: all of it smaller, above the buttons)
	draw_set_transform(Vector2(size.x * (1.0 - f) / 2.0, _top() * (1.0 - f)), 0.0, Vector2(f, f))
	match cur["kind"]:
		"medal":
			_medal()
		"duel":
			_duel()
		"car":
			_car()
		"map":
			_map()
		"all":
			_all()


func _top() -> float:
	return Lino.safe_top(self)


func _bottom() -> float:
	return size.y - Lino.safe_bottom(self)


func _u(a: float, d: float) -> float:
	return Lino.out3(clampf((t - a) / d, 0.0, 1.0))


## The two buttons at the bottom: the big one into the thing, and "later".
func _buttons(go: String, go_fn: Callable, col: Color, later := true) -> void:
	draw_set_transform(Vector2.ZERO)
	var a := _u((QUICK_LEN if QUICK_MAP and cur["kind"] == "map" else float(LEN[cur["kind"]])) - 0.4, 0.35)
	if a <= 0.0:
		return
	var b := _bottom() - 24.0 + (1.0 - a) * 200.0
	var lw := 150.0 if later else 0.0
	var r := Rect2(24, b - 130, size.x - 48 - (lw + 16.0 if later else 0.0), 130)
	Lino.button(self, r, go, {"c": col, "z": 84, "s": 401})
	hits.append([r, go_fn])
	if later:
		var lr := Rect2(size.x - 24 - lw, b - 130, lw, 130)
		Lino.block(self, lr, Lino.INK, 402, {"line": Lino.PAPER, "lw": 4, "n": 0})
		Lino.text(self, "later", lr.get_center() + Vector2(0, 14), 40, Lino.PAPER, 0)
		hits.append([lr, func(): Sfx.tap(); _next()])


## A medal (only after a lap that opened something: the lap's own result is on the road).
func _medal() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	var n := int(cur.get("medal", 3))
	var top := _top()
	Lino.cap(self, String(cur.get("tag", "")), Vector2(v.x / 2, top + 70), 26, Lino.MUT, 0)
	var a := Lino.pop(t, 0.3)
	var c := Vector2(v.x / 2, top + 330)
	if a > 0.0:
		draw_set_transform(c, (1.0 - a) * 0.6, Vector2.ONE * a)
		Lino.big_medal(self, n, Vector2.ZERO, 210)
		draw_set_transform(Vector2.ZERO)
	var b := _u(0.5, 0.4)
	if b > 0.0:
		Lino.text(self, String(cur.get("time", "")), Vector2(v.x / 2, top + 700 - (1.0 - b) * 40), 150, Color(Lino.INK, b), 0)
	var gap := String(cur.get("gap", ""))
	if gap != "" and t > 0.9:
		var w := Lino.width(gap, 40) + 40
		Lino.block(self, Rect2(v.x / 2 - w / 2, top + 740, w, 62), Lino.GOLD, 403, {"n": 0})
		Lino.text(self, gap, Vector2(v.x / 2, top + 786), 40, Lino.INK, 0)
	var got := int(cur.get("count", 0))
	var fill := clampf((t - 1.2) / 0.6, 0.0, 1.0) * got
	if t > 1.1:
		Lino.cuts(self, v.x / 2 - 220, top + 850, 440, 40, Ladder.MEDALS, fill, Lino.GOLD, Lino.PALE)
		Lino.cap(self, "%d of %d medals" % [got, Ladder.MEDALS], Vector2(v.x / 2, top + 932), 26, Lino.MUT, 0)
	if n == 3:
		Lino.chips(self, 11, c, v.x, 900.0, 40, clampf(t / 1.6, 0.0, 1.0), 1.0 - smoothstep(2.6, 4.0, t))
	_buttons("next", func(): Sfx.tap(); _next(), Lino.RED, false)


## The duel opens: your car and theirs, thrown on ink and red.
func _duel() -> void:
	var v := size
	var map: String = cur["map"]
	var rival: String = Ladder.PRIZE.get(map, "pickup")
	var mine: String = cur.get("mine", Vehicles.STARTER)
	draw_rect(Rect2(Vector2.ZERO, v), Lino.INK)
	var top := _top()
	# the red steps, sweeping up from the bottom left
	var a := _u(0.1, 0.45)
	if a > 0.0:
		var p := PackedVector2Array([Vector2(0, v.y)])
		var steps := 7
		for i in steps + 1:
			var x := v.x * (i / float(steps)) * a
			var y := v.y - (v.y * 0.62) * (i / float(steps)) - 120.0
			p.append(Vector2(x, y + 60))
			p.append(Vector2(x, y))
		p.append(Vector2(v.x * a, v.y))
		draw_colored_polygon(p, Lino.RED)
	var sh := sin(t * 90.0) * 10.0 * (1.0 - clampf((t - 1.35) / 0.35, 0.0, 1.0)) if t > 1.35 and t < 1.7 else 0.0
	# yours, from the left
	var u1 := _u(0.5, 0.5)
	if u1 > 0.0:
		Lino.text(self, Lino.car_name(mine), Vector2(40 - (1.0 - u1) * 400 + sh, top + 120), 90, Lino.PAPER)
		Lino.cap(self, "you", Vector2(44 - (1.0 - u1) * 400, top + 156), 24, Lino.PALE)
		var pic := Lino.car_pic(mine)
		if pic != null:
			var w := v.x * 0.62
			draw_texture_rect(pic, Rect2(-(1.0 - u1) * v.x + 30 + sh, top + 190, w, w * pic.get_height() / pic.get_width()), false)
	# theirs, from the right
	var u2 := _u(0.9, 0.5)
	if u2 > 0.0:
		var pic := Lino.car_pic(rival)
		if pic != null:
			var w := v.x * 0.62
			draw_texture_rect(pic, Rect2(v.x - w - 30 + (1.0 - u2) * v.x - sh, top + 640, w, w * pic.get_height() / pic.get_width()), false)
		Lino.text(self, Lino.car_name(rival), Vector2(v.x - 40 + (1.0 - u2) * 400 - sh, top + 1010), 90, Lino.PAPER, 1)
		Lino.cap(self, "two laps, " + _place(map), Vector2(44 + (1.0 - u2) * 400, top + 1000), 26, Lino.PAPER)
	# the burst
	var u3 := Lino.pop(t - 1.3, 0.2) if t > 1.3 else 0.0
	if u3 > 0.0:
		var c := Vector2(v.x / 2 + sh, top + 560)
		var star := PackedVector2Array()
		for i in 24:
			var r := (150.0 if i % 2 == 0 else 108.0) * u3
			star.append(c + Vector2.from_angle(i / 24.0 * TAU + 0.1) * r * Vector2(1.15, 1.0))
		draw_colored_polygon(star, Lino.PAPER)
		var edge := star.duplicate()
		edge.append(star[0])
		draw_polyline(edge, Lino.INK, 6.0)
		Lino.text(self, "duel", c + Vector2(0, 26 * u3), 84 * u3, Lino.INK, 0)
	_buttons("race", func(): _leave(func(): g.map_requested.emit(map + "_duel")), Lino.PAPER)


## The car you won: torn open on ink, its name in gold, its needles swinging up.
func _car() -> void:
	var v := size
	var id: String = cur["id"]
	var map := ""
	for m: String in Ladder.PRIZE:
		if Ladder.PRIZE[m] == id:
			map = m
	draw_rect(Rect2(Vector2.ZERO, v), Lino.INK)
	var top := _top()
	if map != "":
		Lino.cap(self, "won in the %s duel" % _place(map).trim_prefix("the "), Vector2(v.x / 2, top + 64), 26, Lino.PALE, 0)
	var nu := Lino.pop(t - 1.2, 0.2) if t > 1.2 else 0.0
	if nu > 0.0:
		var name := Lino.car_name(id)
		var z := Lino.fit(name, 150, v.x - 100)
		var r := Rect2(24, top + 96, v.x - 48, 190)
		draw_set_transform(r.get_center(), 0.0, Vector2.ONE * nu)
		Lino.block(self, Rect2(-r.size / 2, r.size), Lino.GOLD, 410)
		Lino.text(self, name, Vector2(0, z * 0.36), z, Lino.INK, 0)
		draw_set_transform(Vector2.ZERO)
	# the paper torn open, and the car rolling in on it
	var op := _u(0.2, 0.45)
	var band := Rect2(0, top + 320, v.x, 430)
	if op > 0.0:
		var h := band.size.y * op
		var br := Rect2(band.position.x, band.get_center().y - h / 2, band.size.x, h)
		draw_rect(br, Lino.PAPER)
		Lino.torn_edge(self, 0, v.x, br.position.y, Lino.INK, false, 5, 30.0)
		Lino.torn_edge(self, 0, v.x, br.end.y, Lino.INK, true, 6, 30.0)
	var cu := _u(0.6, 0.7)
	var pic := Lino.car_pic(id)
	if cu > 0.0 and pic != null:
		var w := v.x * 0.86
		var hh := w * pic.get_height() / pic.get_width()
		draw_texture_rect(pic, Rect2(v.x / 2 - w / 2 - (1.0 - cu) * v.x, band.get_center().y - hh / 2, w, hh), false)
	# the needles
	var hd: Dictionary = Vehicles.handling(id)
	var vals := [float(hd["SPEED"]) / 400.0, float(hd["ACCEL"]) / 200.0, float(hd["GRIP"]) / 10.0, float(hd["FLOW_ANGLE"][1]) / 70.0]
	var names := ["top speed", "pull", "grip", "drift"]
	var nd := _u(1.5, 0.8)
	if t > 1.4:
		for i in 4:
			var c := Vector2(v.x * (i + 0.5) / 4.0, band.end.y + 110)
			draw_circle(c, 62, Lino.PAPER)
			draw_arc(c, 62, 0, TAU, 40, Lino.INK, 4)
			for k in 9:
				var aa := PI * 0.75 + k / 8.0 * PI * 1.5
				draw_line(c + Vector2.from_angle(aa) * 50, c + Vector2.from_angle(aa) * 58, Lino.INK, 3)
			var ang := PI * 0.75 + clampf(vals[i], 0.0, 1.0) * PI * 1.5 * nd
			draw_line(c, c + Vector2.from_angle(ang) * 46, Lino.RED, 5)
			draw_circle(c, 7, Lino.INK)
			Lino.cap(self, names[i], c + Vector2(0, 96), 24, Lino.PALE, 0)
	if t > 2.3:
		Lino.text(self, "%d of %d cars" % [int(cur.get("owned", 1)), Vehicles.ORDER.size()], Vector2(v.x / 2, band.end.y + 280), 46, Lino.GOLD, 0)
	_buttons("drive", func():
		if not try:
			var cfg: ConfigFile = g._load()
			cfg.set_value("dev", "car", id)
			cfg.save(g.SAVE)
		HomeMenu.arrive = "pit"
		_leave(func(): g._home()), Lino.RED)


## A map opens: its faded picture, the lock knocked off, the colour coming in.
func _map() -> void:
	if QUICK_MAP:
		_map_quick()
		return
	var v := size
	var map: String = cur["map"]
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	var top := _top()
	var s := minf(v.x - 80, _bottom() - top - 520)
	var pr := Rect2((v.x - s) / 2, top + 90, s, s)
	var grey: Texture2D = Front._pic("res://art/ui/maps/m_%s_grey.webp" % map)
	var full: Texture2D = Front._pic("res://art/ui/maps/m_%s.webp" % map)
	draw_texture_rect(grey, pr, false, Color(1, 1, 1, 0.7))
	var cu := clampf((t - 1.1) / 1.4, 0.0, 1.0)
	if cu > 0.0:  # (the colour runs down over it)
		var h := pr.size.y * cu
		draw_texture_rect_region(full, Rect2(pr.position, Vector2(pr.size.x, h)), Rect2(0, 0, full.get_width(), full.get_height() * cu))
	# the lock: shaken, then knocked off
	if t < 1.6:
		var drop := clampf((t - 0.8) / 0.8, 0.0, 1.0)
		var sh := sin(t * 70.0) * 9.0 if t > 0.35 and t < 0.8 else 0.0
		var lr := Rect2(pr.get_center() + Vector2(-56 + sh, -60 + drop * drop * 900.0), Vector2(112, 120))
		draw_set_transform(lr.get_center(), drop * 1.4, Vector2.ONE)
		Lino.block(self, Rect2(-lr.size / 2, lr.size), Lino.INK, 420, {"line": Lino.PAPER, "lw": 5, "n": 0})
		Lino.icon(self, "lock", Vector2.ZERO, 1.6, Lino.PAPER)
		draw_set_transform(Vector2.ZERO)
	var name := String({"city": "The city", "airport": "The airport", "mall": "The parking lot", "winter": "The winter village"}.get(map, map))
	var nr := Rect2(24, pr.end.y + 40, v.x - 48, 150)
	Lino.block(self, nr, Lino.INK if cu >= 1.0 else Color("4a4750"), 421)
	Lino.text(self, name, nr.position + Vector2(22, 104), Lino.fit(name, 100, nr.size.x - 44), Lino.GOLD if cu >= 1.0 else Lino.PAPER)
	if cu >= 1.0:
		Lino.cap(self, "open now", Vector2(28, nr.end.y + 44), 28, Lino.MUT)
	_buttons("go", func(): _go_map(map, "maps"), Lino.RED)


## t8, from the moment the page is paper (the design's t 1.85; its numbers are kept: T = t + 1.85).
func _map_quick() -> void:
	var v := size
	var map: String = cur["map"]
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	var T := t + 1.85
	var top := _top()
	var dy := _bottom() - 1600.0
	var s := clampf((948.0 + dy - top - 24.0) / 924.0, 0.5, 1.0)  # (the picture and kit, smaller on a short screen)
	var P := func(x: float, y: float) -> Vector2: return Vector2(360.0 + (x - 360.0) * s, top + y * s)
	var pr := Rect2(P.call(46.8, 185.3), Vector2(626.4, 626.4) * s)  # (the design's picture, 1.16 times: WK)
	var kr := Rect2(P.call(116.4, 739.8), Vector2(487.2, 174.0) * s)
	var gone := clampf((T - 3.55) / 0.45, 0.0, 1.0)
	var o := (1.0 - MapDraw._ez(gone)) * clampf((T - 1.9) / 0.25, 0.0, 1.0)
	if o > 0.0:  # the map as it was, shut: faded, its kit pale
		draw_texture_rect(Front._pic(_fade(map)), pr, false, Color(1, 1, 1, o))
		draw_texture_rect(Front._pic("res://art/ui/maps/kit_%s.webp" % map), kr, false, Color(1, 1, 1, 0.35 * o))
	if T >= 3.2:  # the quick finish: the colours run down, the tools glide in
		if not md_go:
			if md == null:
				md = MapDraw.new(map)
			md.hurry()
			md_t = t
			md_go = true
		md.step(t - md_t)
		md_t = t
		md.draw(self, pr, kr)
	var won := T >= 4.0
	var nr := Rect2(34, 948 + dy, 652, 200)
	var name := String({"city": "The city", "airport": "The airport", "mall": "The parking lot", "winter": "The winter village"}.get(map, map))
	var k := Lino.pop(T - (4.0 if won else 1.9), 0.25)
	if T >= 1.9:
		draw_set_transform(nr.get_center() * (1.0 - k), 0.0, Vector2.ONE * k)
		Lino.block(self, nr, Lino.GOLD if won else Lino.INK, 3)
		Lino.text(self, name, Vector2(60, 1092 + dy), Lino.fit(name, 150, 600), Lino.INK if won else Lino.PAPER)
		draw_set_transform(Vector2.ZERO)
	if T > 4.2:  # what opened it
		var i := Ladder.ORDER.find(map)
		if i > 0:
			var prev: String = Ladder.ORDER[i - 1]
			if md_place < 0:
				md_place = int(g._load().get_value("knockout", prev, 9))
			var pl := md_place
			if pl <= Ladder.THROUGH:
				Lino.text(self, "came %d%s in %s" % [pl, Lino.ordinal(pl), Front._place_name(prev)], Vector2(38, top + 130), 34, Lino.INK)
	if T > 4.5:
		var c := Vector2(360, 1240 + dy)
		var kk := Lino.pop(T - 4.5, 0.25)
		draw_set_transform(c * (1.0 - kk), 0.0, Vector2.ONE * kk)
		Front.ribbon(self, 0, Vector2(92, 1256 + dy), 1.1, Lino.INK)
		Lino.text(self, "drift trial is open" if DriftPoints.ON else "time attack is open", Vector2(150, 1262 + dy), 56, Lino.INK)
		draw_set_transform(Vector2.ZERO)
	if T < 3.3:  # the lock: rattled, then knocked off
		var f := clampf((T - 2.8) / 0.5, 0.0, 1.0)
		var rattle := sin(T * 75.0) * 9.0 if T > 2.3 and T < 2.8 else 0.0
		var lk := lerpf(1.2, 1.0, 1.0 - pow(1.0 - clampf((T - 1.9) / 0.25, 0.0, 1.0), 3.0)) if T < 2.15 else 1.0
		var la := clampf((T - 1.9) / 0.12, 0.0, 1.0)
		if la > 0.0:
			draw_set_transform(P.call(360.0, 500.0) + Vector2(rattle, 1500.0 * f * f * f), deg_to_rad(60.0 * f), Vector2.ONE * lk * s)
			Lino.block(self, Rect2(-80, -85, 160, 170), Color(Lino.INK, la), 8, {"line": Color(Lino.PAPER, la), "lw": 5, "n": 0})
			Lino.icon(self, "lock", Vector2.ZERO, 3.0, Color(Lino.PAPER, la))
			draw_set_transform(Vector2.ZERO)
	_buttons("go", func(): _go_map(map, "maps"), Lino.RED)


func _fade(map: String) -> String:
	var f := "res://art/ui/maps/m_%s_fade.webp" % map
	return f if ResourceLoader.exists(f) else "res://art/ui/maps/m_%s_grey.webp" % map


## Everything is open and every car is won.
func _all() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Lino.PAPER)
	var top := _top()
	var a := Lino.pop(t, 0.3)
	var hr := Rect2(24, top + 60, v.x - 48, 250)
	if a > 0.0:
		draw_set_transform(hr.get_center(), -0.03 * (1.0 - a), Vector2.ONE * a)
		Lino.block(self, Rect2(-hr.size / 2, hr.size), Lino.GOLD, 430)
		Lino.text(self, "everything", Vector2(0, -20), Lino.fit("everything", 110, hr.size.x - 40), Lino.INK, 0)
		Lino.text(self, "unlocked", Vector2(0, 90), Lino.fit("unlocked", 110, hr.size.x - 40), Lino.INK, 0)
		draw_set_transform(Vector2.ZERO)
	var maps := ["city", "airport", "mall", "winter", "open_road"]
	var y := hr.end.y + 50.0
	var mw := (v.x - 48) / 5.0
	for i in maps.size():
		var u := _u(0.5 + i * 0.12, 0.3)
		if u <= 0.0:
			continue
		var r := Rect2(24 + i * mw + 4, y + (1.0 - u) * 60, mw - 8, mw - 8)
		draw_texture_rect(Front._pic("res://art/ui/maps/m_%s.webp" % maps[i]), r, false, Color(1, 1, 1, u))
	if t > 1.2:
		Lino.text(self, "every map", Vector2(28, y + mw + 50), 40, Lino.INK)
		Lino.text(self, "5 of 5", Vector2(v.x - 28, y + mw + 50), 40, Lino.RED, 1)
	y += mw + 90.0
	var cars: Array = Vehicles.ORDER
	var cw := (v.x - 48) / 3.0
	var ch := cw * 0.62
	for i in cars.size():
		var u := _u(1.4 + i * 0.1, 0.3)
		var pic := Lino.car_pic(cars[i])
		if u <= 0.0 or pic == null:
			continue
		var c := Vector2(24 + (i % 3 + 0.5) * cw - (1.0 - u) * v.x, y + (i / 3) * (ch + 10) + ch / 2)
		draw_texture_rect(pic, Rect2(c - Vector2(ch * 0.8, ch / 2), Vector2(ch * 1.6, ch)), false)
	y += 3 * (ch + 10)
	if t > 2.6:
		Lino.text(self, "every car", Vector2(28, y + 50), 40, Lino.INK)
		Lino.text(self, "%d of %d" % [cars.size(), cars.size()], Vector2(v.x - 28, y + 50), 40, Lino.RED, 1)
	Lino.chips(self, 23, Vector2(v.x / 2, top + 200), v.x, 700.0, 46, clampf(t / 1.6, 0.0, 1.0), 1.0 - smoothstep(2.6, 4.0, t))
	_buttons("drive on", func(): Sfx.tap(); _next(), Lino.RED, false)


static func _place(map: String) -> String:
	return {"city": "the city", "airport": "the airport", "mall": "the parking lot", "winter": "the winter village"}.get(map, map)
