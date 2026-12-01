extends RefCounted
## The garage, at the night meet on the start page (UI phase 4). The cars you aren't driving are parked in
## four of the meet's spots. Tap one and you go in for
## a close look at the real car, in 3D (showroom.gd): its details written round it, swipe to walk round
## it, hold the line to sign for it, or "drive this" for one you own (it becomes the car doing tricks, and
## the one you had takes its spot).
## Saved in drift.cfg: [garage] owned, parked; the confetti in [total] coins; the driven car in [dev] car.

const Vehicles = preload("res://scripts/vehicles.gd")
const SPOTS := [1, 2, 5, 8]  # which of the meet's parking spots (start_page.gd _build_meet) hold your garage
const PAPER := Color(0.985, 0.978, 0.955)
const Showroom = preload("res://scripts/showroom.gd")

var sp: Node  # start_page.gd
var g: Node  # drift.gd
var park: Node2D  # the parked cars (under the night shade)
var parked: Array = []  # ids, one per spot
var look := ""  # the car being looked at ("" = none)
var lens := {}  # sheet -> painted width
var sheets := {}  # id -> its sprite sheet
var showroom: RefCounted  # the close look at a car, in 3D
var pending_drive := ""  # "drive this", waiting for the close look to finish closing

func setup(start_page: Node) -> void:
	sp = start_page
	g = sp.g
	park = sp.DrawNode.new()
	park.draw_fn = _draw_park
	g.world.add_child(park)
	g.world.move_child(park, sp.crowd.get_index() + 1)  # (over the crowd: nobody stands on a car; under the night shade)
	showroom = Showroom.new(self)
	refresh()
	showroom.warm_now(parked)  # (before the page's first frame: nothing to load or compile when a car is tapped)
	refresh()


## The garage as saved: who is parked where, who is yours.
func refresh() -> void:
	_saved()  # (the save may have been written elsewhere: the dev settings, a run)
	var cur := current()
	var cfg: ConfigFile = sp._cfg()
	var saved: Array = cfg.get_value("garage", "parked", [])
	parked.clear()
	for id in saved:
		if Vehicles.SPECS.has(id) and id != cur and not parked.has(id):
			parked.append(id)
	for id in Vehicles.ORDER:
		if id != cur and not parked.has(id):
			parked.append(id)
	parked.resize(mini(parked.size(), SPOTS.size()))
	for id in parked + [cur]:  # loaded before they are drawn (a texture first loaded inside a draw call came out
		# blank); the car you drive too, so when it parks after a swap its sheet isn't loaded again (let go by
		# the trick car, it had to come off the disk on that frame)
		if not sheets.has(id):
			sheets[id] = load(String(g.CARS[id]["sheet"]))
	park.queue_redraw()


## The save, read from disk at most once a frame (these are asked many times a frame by the drawing; a
## read each time was a file parse each time). Anything here that writes the save drops it (`_saved`).
var _cfg_c: ConfigFile
var _cfg_f := -1


func _cfg_now() -> ConfigFile:
	var f := Engine.get_process_frames()
	if _cfg_c == null or f != _cfg_f:
		_cfg_c = sp._cfg()
		_cfg_f = f
	return _cfg_c


func _saved() -> void:
	_cfg_f = -1


func current() -> String:
	var id := String(_cfg_now().get_value("dev", "car", "evo"))
	return id if Vehicles.SPECS.has(id) else "evo"


func owns(id: String) -> bool:
	var cfg: ConfigFile = _cfg_now()
	if id == "evo" or id == current() or bool(cfg.get_value("dev", "own_all", false)):
		return true
	return (cfg.get_value("garage", "owned", []) as Array).has(id)


func coins() -> int:
	return int(_cfg_now().get_value("total", "coins", 0))


func _spot(k: int) -> Dictionary:
	return sp.cars[SPOTS[k]]


## Where a parked car is on the page, through whatever its layer is drawn under (the meet laid out another
## way, moved or scaled, still taps and zooms onto the right car; the close look matches it the same way).
func spot_on_page(k: int) -> Vector2:
	return park.global_transform * Vector2(_spot(k)["p"])


# ---------------------------------------------------------------- input

## A tap on the meet while nothing is open: a parked car opens its close-up. True when it hit one.
func tap_home(wp: Vector2) -> bool:
	for k in parked.size():
		if wp.distance_to(spot_on_page(k)) < 46.0:
			_open(parked[k])
			return true
	return false


## A press while the close look is open (world position; it works on the screen): the x, the line, a swipe.
func tap_look(wp: Vector2) -> void:
	showroom.press(g.get_viewport().get_canvas_transform() * wp)


func drag(wp: Vector2) -> void:
	showroom.drag(g.get_viewport().get_canvas_transform() * wp)


func release() -> void:
	showroom.release()


func _open(id: String) -> void:
	Sfx.tap()
	look = id
	sp.mode = "look"
	# the page's camera starts in on the car; the 3D takes over from it (showroom.gd matches it exactly)
	var s: Dictionary = _spot(parked.find(id))
	var at := spot_on_page(parked.find(id))
	var z: float = sp.home_zoom * 2.6
	sp.cam_zoom = z
	var half: float = g.view.x / z * 0.5
	sp.cam_pos = Vector2(clampf(at.x, -sp.panel_x + half + 10.0, sp.panel_x - half - 10.0), at.y - g.view.y * 0.16 / z)  # (never out over the settings' writing)
	showroom.open(id, s)


func close() -> void:
	if look == "":
		return
	Sfx.tap()
	showroom.close()
	zoom_out_due = true  # (the page's camera waits: the 3D car flies back onto its sprite first)


## The close look has played backwards to the meet.
func showroom_closed() -> void:
	look = ""
	if sp.mode == "look":
		sp.mode = "home"
	park.queue_redraw()
	if pending_drive != "":
		var id := pending_drive
		pending_drive = ""
		_drive_this(id)


# ---------------------------------------------------------------- every frame

var idle := 0.0
var zoom_out_due := false


var perf_log := FileAccess.file_exists("user://perf.cfg")  # (dev: slow frames printed to the log)


func update(delta: float) -> void:
	if perf_log and delta > 0.025:
		print("HITCH %d ms at %d ms  mode=%s look=%s p=%.2f warming=%s made=%s" % [int(delta * 1000.0), Time.get_ticks_msec(), sp.mode, look, showroom.p, showroom.warming, showroom.cars.keys()])
	showroom.update(delta)
	if zoom_out_due and look == "":  # the car is back on its spot, handed back to its picture: now the page zooms out
		zoom_out_due = false
		sp.cam_pos = sp.home_cam
		sp.cam_zoom = sp.home_zoom
	if look != "":
		park.queue_redraw()
		return
	# sitting at home: the parked cars are made ready for a close look, one at a time
	idle = idle + delta if sp.mode == "home" else 0.0
	if idle > 1.2:
		showroom.prepare(parked)  # (any car parked since, after a swap)
	showroom.warm_step()


## True if it went through (the close look only stamps it OWNED then).
func buy(id: String) -> bool:
	var price := int(Vehicles.PRICES[id])
	var cfg: ConfigFile = sp._cfg()
	var have := int(cfg.get_value("total", "coins", 0))
	if have < price or owns(id):
		return false
	cfg.set_value("total", "coins", have - price)
	var owned: Array = cfg.get_value("garage", "owned", [])
	owned.append(id)
	cfg.set_value("garage", "owned", owned)
	cfg.save(sp._c("SAVE"))
	_saved()
	if g.snd.has("stamp"):
		g._play("stamp", -4.0)
	Game.vibrate(30)
	return true


## "drive this" in the close look: it closes, then the cars change places.
func drive_this(id: String) -> void:
	pending_drive = id
	close()


## The car you're looking at becomes the one doing tricks and the one you had parks in its spot: the new
## one rolls out of its spot and drives on slowly towards the loop, paced to get there as the old one, broken
## off its tricks, swings into the spot (a handbrake turn, so it ends nose out like the rest); then it speeds
## up onto the loop.
var swap := {}  # id, k (spot), old, t, phase (out, in), route / racc / gs / gv (the new car's way out to the loop, how far along, how fast), gp / ga (where it is), join


## A point `d` along a route (points, and the distance to each).
static func _route_at(pts: PackedVector2Array, acc: PackedFloat32Array, d: float) -> Vector2:
	d = clampf(d, 0.0, acc[acc.size() - 1])
	var i := acc.bsearch(d)
	if i <= 0:
		return pts[0]
	return pts[i - 1].lerp(pts[i], (d - acc[i - 1]) / maxf(acc[i] - acc[i - 1], 0.001))


func _drive_this(id: String) -> void:
	var k := parked.find(id)
	if k < 0:
		return
	sp.mode = "swap"
	var s: Dictionary = _spot(k)
	var p: Vector2 = s["p"]
	var fwd := Vector2.from_angle(s["ang"])
	var side := fwd.orthogonal() * (1.0 if fwd.orthogonal().dot(sp.pad - p) > 0.0 else -1.0)
	var wait := p + fwd * 95.0 + side * 75.0  # out of the spot, off to one side of the way in
	# the new car's whole way: out of the spot to one side, then one easy curve onto the loop
	var route := PackedVector2Array()
	for i in 30:
		route.append(p.bezier_interpolate(p + fwd * 70.0, wait - side * 40.0, wait, i / 30.0))
	var join_i := _join_from(wait, side)
	var loop: PackedVector2Array = sp._trick_path()
	var join := loop[join_i]
	var jdir := (loop[(join_i + 2) % loop.size()] - loop[(join_i - 2 + loop.size()) % loop.size()]).normalized()
	var reach := wait.distance_to(join) * 0.4
	for i in 41:
		route.append(wait.bezier_interpolate(wait + side * reach, join - jdir * reach, join, i / 40.0))
	var racc := PackedFloat32Array()
	racc.resize(route.size())
	for i in range(1, route.size()):
		racc[i] = racc[i - 1] + route[i].distance_to(route[i - 1])
	swap = {"id": id, "k": k, "old": current(), "t": 0.0, "phase": "out", "route": route, "racc": racc,
		"gs": 0.0, "gv": 0.0, "join": join_i, "gp": p, "ga": float(s["ang"])}
	# the old car: from wherever it is in its tricks, round to line up in front of the spot, then into it
	var d = sp.driver
	var from: Vector2 = d.at(d.s)
	var dir := Vector2.from_angle(d.dir(d.s))
	var line := p + fwd * 150.0
	var path := PackedVector2Array()
	for i in 61:
		path.append(from.bezier_interpolate(from + dir * clampf(from.distance_to(line) * 0.4, 60.0, 180.0), line + fwd * 90.0, line, i / 60.0))
	for i in range(1, 21):
		path.append(line.lerp(p, i / 20.0))
	d.set_path(path, false)
	d.vmax = 170.0
	d.end_speed = 35.0  # (rolls the last bit in; it stops on the spot below)
	d.accel = 200.0
	d.spins = []
	d.stops = []
	d.hold = 0.0
	swap["e0"] = roundf(d.extra / TAU) * TAU
	swap["e_off"] = d.extra - float(swap["e0"])  # (pressed part way through a spin: what's left of it, eased away)


## Every frame of the swap (instead of the tricks): the driver, the old car's swing into the spot, the
## new car rolling out and waiting, then pulling away onto the loop.
func swap_step(delta: float) -> void:
	var d = sp.driver
	swap["t"] = float(swap["t"]) + delta
	var t: float = swap["t"]
	if swap["phase"] == "out":
		# the new car keeps moving: paced to reach the loop about when the old one is parked (never stopping
		# short of it, never arriving early), gentle while it backs out of the spot's row
		var route: PackedVector2Array = swap["route"]
		var racc: PackedFloat32Array = swap["racc"]
		var rtotal: float = racc[racc.size() - 1]
		var gs: float = swap["gs"]
		var old_left := maxf(d.total - d.s, 0.0) / maxf(d.v, 30.0) + 0.4  # (seconds till the old car is in)
		var want := clampf((rtotal - gs) / old_left, 22.0, 110.0)
		var clear := 95.0  # (out of the old car's way into the spot)
		var old_near := maxf(d.total - d.s - 220.0, 0.0) / maxf(d.v, 30.0)  # (seconds till the old car is close)
		if gs < clear:  # gentle backing out, unless the old car is nearly there
			want = clampf((clear - gs) / maxf(old_near, 0.35), minf(want, 55.0), 160.0)
		want = minf(want, maxf(rtotal - 4.0 - gs, 0.0) * 1.5)  # (if the old one is late, it waits at the loop's edge)
		var gv := move_toward(float(swap["gv"]), want, 90.0 * delta)
		gs = minf(gs + gv * delta, rtotal - 4.0)
		swap["gs"] = gs
		swap["gv"] = gv
		var gp := _route_at(route, racc, gs)
		var ahead := _route_at(route, racc, gs + 4.0) - _route_at(route, racc, gs - 4.0)
		if ahead.length() > 0.01:
			swap["ga"] = ahead.angle()
		swap["gp"] = gp
		# (it carries on from its tricks without a pause; only if the new car is still backing out of the spot
		# does it ease off short of it, so the two never touch)
		if gs < clear:
			d.v = minf(d.v, maxf(12.0, (d.total - d.s - 170.0) * 1.4))
		d.step(delta)
		# the handbrake swing: over the last stretch the body turns half round, ending nose out
		# (what was left of a spin it was in eases away; the swing itself is exact, so it's done before it stops)
		swap["e_off"] = float(swap["e_off"]) * exp(-delta * 6.0)
		d.extra = float(swap["e0"]) + float(swap["e_off"]) + PI * smoothstep(d.total - 160.0, d.total - 25.0, d.s)
		sp._place_car(delta)
		if d.s >= d.total and float(swap["gs"]) > 70.0:  # (right on the spot, at the spot's own angle: nothing jumps when it's parked)
			_swap_parked()
	else:
		# pulling away from a standstill it drives straight out, and lets the tail out only as it joins the loop
		d.slide_k = smoothstep(0.55, 1.0, d.s / maxf(d.total, 1.0))
		d.step(delta)
		sp._place_car(delta)
		if d.s >= float(swap["lead"]) - 1.0:
			_swap_done()
	park.queue_redraw()


## The old car is in the spot: it's parked there now, and the new car (where it waited) is the trick car.
func _swap_parked() -> void:
	var id: String = swap["id"]
	var saved := parked.duplicate()
	saved[int(swap["k"])] = swap["old"]
	var cfg: ConfigFile = sp._cfg()
	cfg.set_value("garage", "parked", saved)
	cfg.save(sp._c("SAVE"))
	_saved()
	swap["phase"] = "in"
	for k in 4:  # the trick car jumps from the spot to where the new car waited: its tyre marks lift first,
		sp._mark(k, Vector2.ZERO, false)  # or the next mark joins the two with a line across the meet
	# (the trick car, its handling; refreshes the garage. Its length on the sheet is the one measured here
	# already, and the page's stats are drawn again once it's on the loop: both at once made this frame,
	# the one where the cars change places, about a tenth of a second long)
	var sheet := String(g.CARS[id]["sheet"])
	if lens.has(sheet) and not g.car_len_px.has(sheet):
		g.car_len_px[sheet] = lens[sheet]
	sp._set_dev("car", id, false)
	# the new car becomes the trick car right where it is on its way out, at its own speed
	var d = sp.driver
	d.set_path(swap["route"], false)
	d.s = float(swap["gs"])
	d.v = float(swap["gv"])
	d.slip = 0.0
	d.slip_v = 0.0
	d.extra = 0.0
	d.vmax = 200.0
	d.end_speed = -1.0
	d.accel = 150.0
	swap["lead"] = d.total
	sp._place_car(0.0)


## Where a car at `from`, heading `fwd`, joins the trick loop (an index of its points): near, but ahead of
## its nose and going the loop's way, so the way there is one easy curve (a join close by or against its
## direction made it drive out, turn right round and come back), and never part way through a spin.
func _join_from(from: Vector2, fwd: Vector2) -> int:
	var loop: PackedVector2Array = sp._trick_path()
	var best := 0
	var best_cost := INF
	var along := 0.0
	for i in loop.size():
		if i > 0:
			along += loop[i].distance_to(loop[i - 1])
		var in_spin := false  # (the body would snap round)
		for spn in sp._spins:
			if along > float(spn[0]) - 40.0 and along < float(spn[1]) + 20.0:
				in_spin = true
		var a := loop[i] - from
		var dist := a.length()
		if dist < 110.0 or in_spin:
			continue
		var chord := a / dist
		var ld := (loop[(i + 2) % loop.size()] - loop[(i - 2 + loop.size()) % loop.size()]).normalized()
		var cost := dist * 0.5 + (1.0 - chord.dot(fwd)) * 220.0 + (1.0 - chord.dot(ld)) * 220.0
		if cost < best_cost:
			best_cost = cost
			best = i
	return best


func _swap_done() -> void:
	sp._redraw_stats()  # (the stats, for the car you drive now: their own small picture)
	var d = sp.driver
	var v: float = d.v
	var sl: float = d.slip
	var slv: float = d.slip_v
	d.set_path(sp._trick_path(), true)
	d.s = d.acc[int(swap["join"])]
	d.v = v
	d.slip = sl
	d.slip_v = slv
	d.slide_k = 1.0
	d.spins = sp._spins
	d.stops = sp._stops
	d.stop_done = -1
	swap = {}
	sp.mode = "home"


# ---------------------------------------------------------------- the meet

func _draw_park(n: Node2D) -> void:
	for k in parked.size():
		var id: String = parked[k]
		var s: Dictionary = _spot(k)
		if not swap.is_empty() and swap["phase"] == "out" and k == int(swap["k"]):
			s = {"p": swap["gp"], "ang": swap["ga"]}  # rolling out of its spot
		var tex: Texture2D = sheets.get(id)
		if tex == null:
			continue
		var px := int(g.CARS[id]["px"])
		var sheet := String(g.CARS[id]["sheet"])
		if not lens.has(sheet):  # (measured once; the trick car's own is measured already)
			lens[sheet] = maxf(8.0, float(g.car_len_px[sheet]) if g.car_len_px.has(sheet) else g._painted_width(tex.get_image(), px))
		var ang: float = s["ang"]
		var i := int(roundf(fposmod(ang, TAU) / TAU * 64.0)) % 64
		var rest := wrapf(ang - TAU * i / 64.0, -PI, PI)
		var src := Rect2((i % 8) * px, (i / 8) * px, px, px)
		var sz := Vector2.ONE * px * float(Vehicles.handling(id)["CAR_LEN"]) / float(lens[sheet])
		n.draw_set_transform(s["p"] + Vector2(-5, 7), rest)
		var fade: float = showroom.sprite_alpha() if id == look else 1.0
		n.draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), src, Color(0.1, 0.08, 0.05, 0.28 * fade))  # (its shadow goes with it)
		n.draw_set_transform(s["p"], rest)
		var a: float = fade
		n.draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), src, Color(1, 1, 1, a))  # (the 3D car takes its place)
	n.draw_set_transform(Vector2.ZERO)
