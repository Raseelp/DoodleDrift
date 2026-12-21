extends RefCounted
## The garage, at the night meet on the start page (UI phase 4). The cars you aren't driving are parked in
## six of the meet's spots. Tap one and you go in for
## a close look at the real car, in 3D (showroom.gd): its details written round it, swipe to walk round
## it, hold the ticket to drive it (it becomes the car doing tricks, and the one you had takes its spot).
## A car is yours once you have beaten it in its duel (vehicles.gd owns); the others can be looked at, not driven.
## Saved in drift.cfg: [garage] parked; the driven car in [dev] car.

const Vehicles = preload("res://scripts/vehicles.gd")
const SPOTS := [1, 2, 5, 8, 0, 3, 4, 10]  # which of the meet's parking spots (start_page.gd _build_meet) hold your garage (the rest are the meet's own cars)
const PAPER := Color(0.985, 0.978, 0.955)
const Showroom = preload("res://scripts/showroom.gd")

var sp: Node  # start_page.gd
var g: Node  # drift.gd
var park: Node2D  # the parked cars (under the night shade)
var parked: Array = []  # ids, one per spot
var look := ""  # the car being looked at ("" = none)
var lens := {}  # sheet -> painted width
## The game's first start: the cars warm up one at a time behind the loading page (main.gd), each one's first
## draw (and, after an install, its shaders being built) hidden there rather than a blank screen or a stall on
## the home screen.
static var started := false  # (a garage has been set up this session)
static var booting := false
static var boot_total := 1
static var sheets := {}  # id -> its sprite sheet (kept for the session: loaded again from disk each time home was built, ~70 ms on a PC)
var showroom: RefCounted  # the close look at a car, in 3D
var named := {}  # {k, id, t}: a car just won, in its spot: its name is written by it
var name_node: Node2D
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
	# nothing to load or compile when a car is tapped: every car is drawn once first. The first time this session
	# that's one at a time behind the loading page (all at once it was a blank screen for seconds, much longer
	# right after an install, with no shaders built yet; as the home screen sat still, a stall each); after
	# that they're only made again
	if Front.ON:  # (the new pages never open the 3D close look, a tap shows the car page: nothing to make ready, and
		pass  # making it ready held the phone's opening to 5 frames a second)
	elif not started:
		showroom.warm_now([current()])
		showroom.prepare(parked)
		boot_total = maxi(1, parked.size())
		booting = true
	else:
		showroom.warm_now(parked + [current()])
	started = true
	refresh()
	_expect()


## A car won since you were last here isn't in its spot yet: it is up the road, and comes in once the pit is there to be seen.
func _expect() -> void:
	if Front.ON:  # (the redesign shows a won car as its own moment instead, and keeps the news for it: front.gd)
		return
	var cars: Array = (_cfg_now().get_value("news", "cars", []) as Array)
	if cars.is_empty():
		return
	var k := parked.find(cars[-1])
	if k < 0:  # (you are driving it already: every car was open)
		_seen_cars()
		return
	var s := _spot(k)
	var p: Vector2 = s["p"]
	var fwd := Vector2.from_angle(s["ang"])
	var gate: Vector2 = sp.frame * Vector2(0.0, sp.MEET_TOP + 70.0)
	var out: Vector2 = -sp.frame.y
	var path := PackedVector2Array()
	for i in 30:
		path.append(gate + out * 480.0 * (1.0 - i / 30.0))
	var line := p + fwd * 150.0
	var c := clampf(gate.distance_to(line) * 0.55, 120.0, 300.0)
	for i in 61:
		path.append(gate.bezier_interpolate(gate - out * c, line + fwd * 110.0, line, i / 60.0))
	for i in range(1, 21):
		path.append(line.lerp(p, i / 20.0))
	path = sp.avoid_path(path, obstacles(k), 30, 21)
	var d = sp.get_script().get_script_constant_map()["Driver"].new()
	d.set_path(path, false)
	d.v = 300.0
	d.vmax = 340.0
	d.grip = 420.0
	d.end_speed = 35.0
	d.accel = 260.0
	parking = {"k": k, "id": parked[k], "drv": d, "e0": 0.0, "e_off": 0.0, "e_v": 0.0, "new": true, "wait": 0.35}
	name_node = sp.DrawNode.new()
	name_node.draw_fn = _draw_name
	g.hud.get_parent().add_child(name_node)
	g.hud.get_parent().move_child(name_node, g.hud.get_index())


## Dev: nothing has been won after all, so nothing is on its way here.
func lose_new() -> void:
	if parking.has("new"):
		parking = {}
	named = {}
	if name_node != null:
		name_node.queue_redraw()


func _seen_cars() -> void:
	var cfg: ConfigFile = sp._cfg()
	cfg.set_value("news", "cars", [])
	cfg.save(sp._c("SAVE"))
	_saved()


## Every frame it is on its way: waits for the pit, gives way to the car in its tricks, and throws up smoke as it swings round.
func _coming(delta: float) -> bool:
	var d = parking["drv"]
	if parking.has("wait"):
		if sp.mode != "home":
			return false
		parking["wait"] = float(parking["wait"]) - delta
		if parking["wait"] > 0.0:
			return false
		parking.erase("wait")
		_seen_cars()
	for far: float in [60.0, 110.0]:
		if (g.pos as Vector2).distance_to(d.at(minf(d.s + far, d.total))) < 85.0:
			d.v = maxf(40.0, d.v - 620.0 * delta)
	var swing: float = d.s - (d.total - 160.0)
	if swing > 0.0 and d.s < d.total - 30.0:
		if not parking.has("slid"):
			parking["slid"] = 0.0
			g._play("screech", -9.0, 1.05)
		parking["slid"] = float(parking["slid"]) - delta
		if parking["slid"] <= 0.0:
			parking["slid"] = 0.07
			var way := Vector2.from_angle(d.dir(d.s) + d.slip + d.extra)
			g.fx.burst(d.at(d.s) - way * 28.0, -way, 0.35)
	return true


func _arrived() -> void:
	if sp.mode not in ["home", "look", "swap"]:  # (you have set off, or gone to choose something: nobody there to be told)
		return
	named = {"k": parking["k"], "id": parking["id"], "t": 0.0}
	g._play("stamp", -5.0, 1.0)
	g._play("cheer_small", -8.0, 1.0)


## Whose it is, on a scrap of paper laid by it, as in the corners of the screen: it is put down, written on, and goes again.
func _draw_name(n: Node2D) -> void:
	if named.is_empty() or not is_instance_valid(sp.menu.label):
		return
	var t: float = named["t"]
	var s: String = "the %s is yours" % g.CARS[named["id"]]["name"]
	var k: float = sp.menu._scale()
	var font: Font = g.ui_font()
	var size := Vector2(font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 48.0, 76.0)
	var at: Vector2 = g._on_screen(_spot(named["k"])["p"]) + Vector2(0.0, 74.0 * k)
	var room: float = size.x * 0.5 * k + 14.0
	at.x = clampf(at.x, room, g.view.x - room)
	var put := smoothstep(0.0, 0.18, t)
	n.modulate.a = put * (1.0 - smoothstep(5.2, 5.8, t)) * sp.menu.label.modulate.a
	n.draw_set_transform(at, -0.03, Vector2.ONE * k * lerpf(1.25, 1.0, put))
	sp.menu._scrap(n, Rect2(-size * 0.5, size), 17, 1.0)
	n.draw_string(font, Vector2(-size.x * 0.5 + 24.0, 14.0), s.left(int(maxf(0.0, t - 0.15) * 26.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, sp.RED)
	n.draw_set_transform(Vector2.ZERO)


## How far the first start's warm-up has got, 0..1 (the loading page's pencil line).
static func boot_progress(gr: RefCounted) -> float:
	if gr == null or not booting:
		return 1.0
	return 1.0 - float(gr.showroom.warm.size()) / float(boot_total)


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
	me_id = ""


## The car you drive, remembered until the save is written again (asked every frame by contacts: read from the
## save each time, that was the save file parsed every frame on the home screen, ~1 ms on a PC).
var me_id := ""
func driven() -> String:
	if me_id == "":
		me_id = current()
	return me_id


func current() -> String:
	var id := String(_cfg_now().get_value("dev", "car", Vehicles.STARTER))
	return id if Vehicles.SPECS.has(id) else Vehicles.STARTER


func owns(id: String) -> bool:
	return Vehicles.owns(_cfg_now(), id)


func _spot(k: int) -> Dictionary:
	return sp.cars[SPOTS[k]]


## Where a car is, for the close look to hand back to: its parking spot, or for the car you drive, wherever
## it is in its tricks ("live").
func spot_for(id: String) -> Dictionary:
	var k := parked.find(id)
	return _spot(k) if k >= 0 else {"live": true}


## The close look has changed to another car (its arrows): the page's camera goes to that car (unseen
## under the close look), so closing flies back onto it.
func switched_to(id: String) -> void:
	look = id
	_aim(_car_at(id))
	g.page_at = sp.cam_pos
	g.page_z = sp.cam_zoom
	park.queue_redraw()


func _car_at(id: String) -> Vector2:
	var k := parked.find(id)
	return spot_on_page(k) if k >= 0 else Vector2(g.pos)


## The page's camera, in on a car (never out over the settings' writing).
func _aim(at: Vector2) -> void:
	var z: float = sp.home_zoom * 2.6
	sp.cam_zoom = z
	var half: float = g.view.x / z * 0.5
	at = sp.unframe * at
	sp.cam_pos = sp.frame * Vector2(clampf(at.x, -sp.panel_x + half + 10.0, sp.panel_x - half - 10.0), at.y - g.view.y * 0.16 / z)


## Where a parked car is on the page, through whatever its layer is drawn under (the meet laid out another
## way, moved or scaled, still taps and zooms onto the right car; the close look matches it the same way).
func spot_on_page(k: int) -> Vector2:
	return park.global_transform * Vector2(_spot(k)["p"])


# ---------------------------------------------------------------- input

## A tap on the meet while nothing is open: a parked car opens its close-up. True when it hit one.
func tap_home(wp: Vector2) -> bool:
	for k in parked.size():
		if wp.distance_to(spot_on_page(k)) < 46.0 and not (parking.has("new") and k == int(parking["k"])):
			if g.front != null:  # (the redesign's car page instead of the close look: front.gd)
				g.front.show_car(parked[k])
				return true
			_open(parked[k])
			return true
	return false


## A press while the close look is open (where on the screen): the x, the line, a swipe.
func tap_look(at: Vector2) -> void:
	showroom.press(at)


func drag(at: Vector2) -> void:
	showroom.drag(at)


func release() -> void:
	showroom.release()


func _open(id: String) -> void:
	Sfx.tap()
	look = id
	sp.mode = "look"
	# the page's camera starts in on the car; the 3D takes over from it (showroom.gd matches it exactly)
	var s: Dictionary = _spot(parked.find(id))
	_aim(spot_on_page(parked.find(id)))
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
	parking_step(delta)
	if look == "" and sp.mode in ["home", "swap"]:
		contacts()
	if zoom_out_due and look == "":  # the car is back on its spot, handed back to its picture: now the page zooms out
		zoom_out_due = false
		sp.cam_pos = sp.frame * sp.pit_cam
		sp.cam_zoom = sp.pit_zoom
	if look != "":
		park.queue_redraw()
		var mine := look == current()
		if mine:
			_aim(g.pos)  # (it keeps driving: the page's camera keeps on it, for the close look to fly back onto)
		g.car_fade = showroom.sprite_alpha() if mine else 1.0
		return
	g.car_fade = 1.0
	# sitting at home: the parked cars are made ready for a close look, one at a time
	var was_idle := idle
	idle = idle + delta if sp.mode == "home" else 0.0
	if idle > 1.2 and was_idle <= 1.2 and not Front.ON:  # (once each time it settles: every frame it read the save each time)
		showroom.prepare(parked + [driven()])  # (any car parked since, after a swap)
	showroom.warm_step()
	if booting and showroom.warm.is_empty() and showroom.warming == "":
		booting = false


## "drive this" in the close look: it closes, then the cars change places.
func drive_this(id: String) -> void:
	pending_drive = id
	close()


## The car you're looking at becomes the one doing tricks and the one you had parks in its spot: the new
## one rolls out of its spot and drives on slowly towards the loop, paced to get there as the old one, broken
## off its tricks, swings into the spot (a handbrake turn, so it ends nose out like the rest); then it speeds
## up onto the loop.
var parking := {}  # the old car finishing its way into its spot on its own (the new one taken over early): k, id, drv, e0, e_off
var touch_t := {}  # (two cars touching: when each pair last made a burst)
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
	var side := fwd.orthogonal() * (1.0 if fwd.orthogonal().dot(sp.frame * sp.pad - p) > 0.0 else -1.0)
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
	route = sp.avoid_path(route, obstacles(k), 3, 3)  # (round the other parked cars)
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
	path = sp.avoid_path(path, obstacles(k), 3, 21)  # (round the other parked cars; the last straight into the spot kept)
	d.set_path(path, false)
	d.vmax = 170.0
	d.end_speed = 35.0  # (rolls the last bit in; it stops on the spot below)
	d.accel = 200.0
	d.spins = []
	d.stops = []
	d.hold = 0.0
	swap["e0"] = d.settle_goal()
	swap["e_off"] = d.extra - float(swap["e0"])  # (pressed part way through a spin: it carries on round and settles)
	swap["e_v"] = d.extra_v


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
		_settle(swap, delta)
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
	d.extra_v = 0.0  # (the new car isn't turning on its own: nothing of the old car's spin carries over)
	d.extra_goal = 0.0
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


## Held during a swap: the new car is yours right away, wherever it is; the old one goes on into its spot
## by itself (its handbrake swing and all) while you drive off.
func hurry() -> void:
	if swap.is_empty():
		return
	if swap["phase"] == "out":
		var d = sp.driver
		var own = sp.get_script().get_script_constant_map()["Driver"].new()  # (a driver of its own for the old car)
		own.set_path(d.pts, false)
		own.s = d.s
		own.v = d.v
		own.slip = d.slip
		own.slip_v = d.slip_v
		own.extra = d.extra
		own.vmax = d.vmax
		own.end_speed = d.end_speed
		own.accel = d.accel
		parking = {"k": int(swap["k"]), "id": String(swap["old"]), "drv": own, "e0": float(swap["e0"]), "e_off": float(swap["e_off"]), "e_v": float(swap["e_v"])}
		_swap_parked()
	sp.mode = "home"  # (the hold now counts: the page's own hold to start the run)
	sp._redraw_stats()


## What's left of a spin the old car was in as it broke off for its spot: it carries on round at the speed it
## was turning and settles (a spring: easing it straight away turned it back at once, a snap).
static func _settle(st: Dictionary, delta: float) -> void:
	var n := maxi(1, ceili(delta * 120.0))
	var e: float = st["e_off"]
	var ev: float = st["e_v"]
	for i in n:
		ev += (-e * 30.0 - ev * 11.0) * delta / n
		e += ev * delta / n
	st["e_off"] = e
	st["e_v"] = ev


## The page is leaving for the run: a swap still under way stops driving the car (the run's start does).
func end_swap() -> void:
	swap = {}


## Every frame, wherever the page is (home, the drive out, the run's start): the old car parking by itself.
func parking_step(delta: float) -> void:
	if not named.is_empty():
		named["t"] = float(named["t"]) + delta * (1.0 if sp.mode in ["home", "look", "swap"] else 8.0)
		name_node.queue_redraw()
		if named["t"] > 5.8:
			named = {}
	if parking.is_empty() or parking.has("new") and not _coming(delta):
		return
	var d = parking["drv"]
	d.step(delta)
	_settle(parking, delta)
	d.extra = float(parking["e0"]) + float(parking["e_off"]) + PI * smoothstep(d.total - 160.0, d.total - 25.0, d.s)
	if d.s >= d.total:
		if parking.has("new"):
			_arrived()
		parking = {}
	park.queue_redraw()
	if sp.mode == "gone":  # (the page itself has stopped moving)
		sp._light_step(delta)


## Two cars at the meet touching (the one driving into a parked one, or the two of a swap): a knock, a
## burst of rubber and dust and a puff of smoke where they meet. Nothing is pushed: they just carry on.
func contacts() -> void:
	var cars_at: Array = []  # [key, centre, heading, half length, half width]
	var me := driven()
	cars_at.append(["me", Vector2(g.pos), float(g.heading)] + _half(me))
	for k in parked.size():
		var id: String = parked[k]
		var s: Dictionary = _spot(k)
		var p: Vector2 = s["p"]
		var a: float = s["ang"]
		if not parking.is_empty() and k == int(parking["k"]):
			var d = parking["drv"]
			p = d.at(d.s)
			a = d.dir(d.s) + d.slip + d.extra
		elif not swap.is_empty() and swap["phase"] == "out" and k == int(swap["k"]):
			p = swap["gp"]
			a = swap["ga"]
		cars_at.append([id, park.global_transform * p, a + park.global_transform.get_rotation()] + _half(id))
	var now := Time.get_ticks_msec() / 1000.0
	var a0: Array = cars_at[0]
	for i in range(1, cars_at.size()):
		var b: Array = cars_at[i]
		if not _overlap(a0, b):
			continue
		var key: String = b[0]
		if now - float(touch_t.get(key, -9.0)) < 0.7:
			continue
		touch_t[key] = now
		var at: Vector2 = (Vector2(a0[1]) + Vector2(b[1])) * 0.5
		var hit_dir: Vector2 = (Vector2(b[1]) - Vector2(a0[1])).normalized()
		g.fx.burst(at, hit_dir, clampf(float(g.speed) / 200.0, 0.4, 1.0))
		if g.snd.has("bump"):
			g._play("bump", -8.0, 1.15)
		Game.vibrate(20)


## The meet's other cars as circles for a way to keep clear of (three along each car: [centre, radius]),
## all but spot `skip`: parked ones, one rolling out, one still on its way into its spot (and the spot
## it's going to).
func obstacles(skip := -1) -> Array:
	var out: Array = []
	var xf: Transform2D = park.global_transform
	for k in parked.size():
		if k == skip:
			continue
		var id: String = parked[k]
		var poses: Array = []
		var s: Dictionary = _spot(k)
		if not parking.is_empty() and k == int(parking["k"]):
			var d = parking["drv"]
			poses.append([d.at(d.s), d.dir(d.s) + d.slip + d.extra])
			poses.append([Vector2(s["p"]), float(s["ang"])])
		elif not swap.is_empty() and swap["phase"] == "out" and k == int(swap["k"]):
			poses.append([Vector2(swap["gp"]), float(swap["ga"])])
		else:
			poses.append([Vector2(s["p"]), float(s["ang"])])
		var h := _half(id)
		for ps in poses:
			var c: Vector2 = xf * Vector2(ps[0])
			var f := Vector2.from_angle(float(ps[1]) + xf.get_rotation())
			for u in [-0.62, 0.0, 0.62]:
				out.append([c + f * float(h[0]) * u, float(h[1]) * 1.05])
	return out


## A car's half length and half width on the page.
func _half(id: String) -> Array:
	var L := float(Vehicles.handling(id)["CAR_LEN"])
	var v: Dictionary = Vehicles.SPECS.get(id, Vehicles.SPECS[Vehicles.STARTER])
	return [L * 0.48, L * float(v["wid"]) / float(v["len"]) * 0.48]


## Whether two cars' outlines (rectangles: centre, heading, half length, half width) overlap.
static func _overlap(a: Array, b: Array) -> bool:
	var axes: Array = []
	for c in [a, b]:
		var f := Vector2.from_angle(float(c[2]))
		axes.append(f)
		axes.append(f.orthogonal())
	for ax in axes:
		var pa := _extent(a, ax)
		var pb := _extent(b, ax)
		if pa.y < pb.x or pb.y < pa.x:
			return false
	return true


static func _extent(c: Array, ax: Vector2) -> Vector2:
	var f := Vector2.from_angle(float(c[2]))
	var r := f.orthogonal()
	var m: float = Vector2(c[1]).dot(ax)
	var e: float = absf(f.dot(ax)) * float(c[3]) + absf(r.dot(ax)) * float(c[4])
	return Vector2(m - e, m + e)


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

## Where the car of spot k is now: in it, rolling out of it, or still on its way into it.
func place(k: int) -> Dictionary:
	if not swap.is_empty() and swap["phase"] == "out" and k == int(swap["k"]):
		return {"p": swap["gp"], "ang": swap["ga"]}
	if not parking.is_empty() and k == int(parking["k"]):
		var d = parking["drv"]
		return {"p": d.at(d.s), "ang": d.dir(d.s) + d.slip + d.extra}
	return _spot(k)


func _draw_park(n: Node2D) -> void:
	for k in parked.size():
		var id: String = parked[k]
		var s := place(k)
		var tex: Texture2D = sheets.get(id)
		if tex == null:
			continue
		var px := int(g.CARS[id]["px"])
		var sheet := String(g.CARS[id]["sheet"])
		if not lens.has(sheet):  # (measured once; the trick car's own is measured already)
			lens[sheet] = maxf(8.0, float(g.car_len_px[sheet]) if g.car_len_px.has(sheet) else g._painted_width(tex.get_image(), px))
		var ang: float = s["ang"]
		var rel: float = ang - g.cam_rot  # (the picture is picked as the camera sees it, and stands as tall as the car you drive)
		var i := int(roundf(fposmod(rel, TAU) / TAU * 64.0)) % 64
		var rest: float = wrapf(rel - TAU * i / 64.0, -PI, PI) + g.cam_rot
		var tall := Vector2(1.0, g.car_tall)
		var src := Rect2((i % 8) * px, (i / 8) * px, px, px)
		var sz := Vector2.ONE * px * float(Vehicles.handling(id)["CAR_LEN"]) / float(lens[sheet])
		n.draw_set_transform(s["p"] + Vector2(-6, 8).rotated(g.cam_rot), rest, tall)
		var fade: float = showroom.sprite_alpha() if id == look else 1.0
		n.draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), src, Color(0.1, 0.08, 0.05, 0.28 * fade))  # (its shadow goes with it)
		n.draw_set_transform(s["p"], rest, tall)
		var a: float = fade
		n.draw_texture_rect_region(tex, Rect2(-sz * 0.5, sz), src, Color(1, 1, 1, a))  # (the 3D car takes its place)
	n.draw_set_transform(Vector2.ZERO)
