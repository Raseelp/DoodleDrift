extends Node2D
const FxLight = preload("res://scripts/fx_light.gd")
const SafetyNet = preload("res://scripts/safety_net.gd")
## Another car on a lap map, driven by itself (driver.gd): its picture, what its tyres leave, its own trail and its engine, heard
## from where it is. Its body hangs in the map's world just under the player's car, what it leaves on the road under all the cars
## (low), what hangs in the air over them all (high); the map moves it on (step), so it stops when the
## game does.

const Driver = preload("res://scripts/driver.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const TyreFx = preload("res://scripts/tyre_fx.gd")
const DrawNode = preload("res://scripts/draw_node.gd")
const Siren = preload("res://scripts/siren.gd")
const TRAILS := {"wind": preload("res://scripts/wind_fx.gd"), "smoke": preload("res://scripts/smoke_fx.gd"), "forge": preload("res://scripts/smoke_fx.gd"),
	"leaves": preload("res://scripts/leaf_fx.gd"), "dust": preload("res://scripts/dust_fx.gd"), "wake": preload("res://scripts/wake_fx.gd"),
	"tear": preload("res://scripts/tear_fx.gd"), "mud": preload("res://scripts/mud_fx.gd"), "slick": preload("res://scripts/slick_fx.gd")}
const AIR := ["smoke", "forge", "dust"]  # the trails that hang in the air (the others lie on the road; leaves are soon down)
const GROUP := 8  # finished marks drawn by one node
const HEARD := 1100.0  # px: how far off its engine can be heard
const SEEN := 1900.0  # px: further off than this nothing of it is on the screen (a tablet on its side sees 1675)

var g: Node2D  # the map (drift.gd)
var id := ""
var title := ""  # the driver's name is the car's
var at := Driver.new()
var car: Dictionary
var spec: Dictionary
var fx_name := ""
var tex: Texture2D
var size := 0.0
var trail: Node2D
var haze: TyreFx
var fx_base := 1.0  # its puffs' share alone (race.gd: less in a bunch, fx_light.gd PACK)
var body: DrawNode
var low: Node2D
var high: Node2D
# its tyre marks
var ground: Node2D  # where they lie: with the player's, under both cars
var wet: DrawNode  # the ones being drawn,
var rips: DrawNode  # and the rips (only drawn again when they have grown)
## Speed switch (docs/perf-60fps-plan.md): the wet marks' laid part drawn again only when it grows, their ends on the
## tyres every frame on a node of their own. False: the whole of them every frame.
const WET_SPLIT := false  # (tried: a second drawing a frame per rival cost more than it saved)
## Speed switch (docs/perf-60fps-plan.md): a rival's wet marks (the ones still being laid) are drawn again every other
## frame, the rivals in turn (their tip is a frame behind the wheel at most); every frame when the marks have just ended.
const WET_HALF := true
var wet_tip: DrawNode
var wet_dirty := false
var wet_laying := 0  # (WET_HALF: the marks being laid when they were last drawn)
var skid: Array = [null, null, null, null]
var tear: Array = [null, null]
var skid_on := [false, false]
var tips := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var quiet := 0.0
var driven := 0.0
var dry: Array = []  # {node, parts, n, at}: the finished ones, oldest first
# its engine
var layers: Array = []  # [on the throttle, off it, the revs it was recorded at]
var squeal: AudioStreamPlayer2D
var squeal_vol := 0.0
var top_rpm := 7000.0
var gear := 1
var rpm := 1000.0
var shift_t := -9.0
var silent := false  # everything stopped
var turn := 0  # (race.gd: which of the frames are its own, for its effects)
var waited := 0.0  # s of them not worked out yet
var frames := 0
var painted := false  # (its siren lies on the road as paint: chase_paint.gd)
var heard := true  # (race.gd: of several, only the nearest ones)


## Put into `game`'s world as car `car_id`, on that map's way round. `lap`: s it is to take for a lap (0: as little as it can). `share`: how much
## smoke it makes (less, with more cars about). `carry`: driver.gd setup. False if there is no way round there (and nothing is made).
func setup(game: Node2D, map: String, car_id: String, lap := 0.0, share := 1.0, carry := Driver.CARRY) -> bool:
	g = game
	id = car_id
	var hd: Dictionary = Vehicles.handling(id).duplicate(true)
	for k in ["SPEED", "STRONG_PULL", "ACCEL", "SCRUB", "FLOOR", "FLOW_TURN"]:  # (drift.gd _quicken)
		hd[k] = float(hd[k]) * g.PACE
	if not at.setup(hd, map, id, g.city.way, lap, g._road_feel(), carry):
		return false
	car = g.CARS[id]
	title = String(car["name"])
	dress(hd, share)
	return true


## All that is seen and heard of it (rush_rival.gd uses only this half: its car has no lap).
func dress(hd: Dictionary, share: float) -> void:
	spec = Vehicles.SPECS[id]
	fx_name = String(car.get("fx", ""))
	tex = load(car["sheet"])
	size = float(car["px"]) * hd["CAR_LEN"] / maxf(8.0, float(g.car_len_px[car["sheet"]]))
	ground = Node2D.new()
	g.world.add_child(ground)
	g.world.move_child(ground, g.marks_layer.get_index() + 1)
	wet = DrawNode.new()
	wet.draw_fn = _draw_wet
	ground.add_child(wet)
	if WET_SPLIT:
		wet_tip = DrawNode.new()
		wet_tip.draw_fn = _draw_wet_tip
		ground.add_child(wet_tip)
	rips = DrawNode.new()
	rips.draw_fn = _draw_torn
	ground.add_child(rips)
	g.world.add_child(self)
	g.world.move_child(self, g.top.get_index())
	low = Node2D.new()
	g.world.add_child(low)
	g.world.move_child(low, g.fx.get_index())
	high = Node2D.new()
	g.world.add_child(high)
	g.world.move_child(high, g.top.get_index() + 1)
	haze = TyreFx.new()
	haze.density = g.fx.density * share
	fx_base = haze.density
	haze.haze = g.HAZE.get(fx_name, 1.0)
	low.add_child(haze)
	if TRAILS.has(fx_name):
		trail = TRAILS[fx_name].new()
		trail.set("g", g)
		trail.set("density", g.fx.density * share)
		if fx_name == "forge":
			trail.set("forge", true)
		(high if fx_name in AIR else low).add_child(trail)
	body = DrawNode.new()
	body.draw_fn = _draw_car
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(body)
	high.add_child(haze.over)
	_voice_setup()


## On the grid at `p`, `behind` points before the line, pointing `way`, standing.
func start(p: Vector2, way: float, behind := 17) -> void:
	at.start(p, way, behind)
	visible = true
	modulate.a = 1.0
	for k in 4:
		skid[k] = null
	tear = [null, null]
	skid_on = [false, false]
	for m: Dictionary in dry:
		(m["node"] as Node).queue_free()
	dry.clear()
	gear = 1
	rpm = g.IDLE_RPM
	body.visible = true
	body.queue_redraw()
	_wet_redraw()
	rips.queue_redraw()


func step(delta: float) -> void:
	at.slides = g.hydrants.other_now(at, _wheels(), delta)
	at.step(delta)
	g.hydrants.comes(at.pos, at.heading, at.vdir, at.speed, float(at.hd["CAR_LEN"]) * 0.46, float(at.hd["CAR_R"]) * 0.82, self)
	driven += at.speed * delta
	var seen: bool = at.pos.distance_squared_to(g.pos) < SEEN * SEEN
	body.visible = seen  # (not drawn again out there: its last picture mustn't stay standing on the road)
	_marks(delta, seen)
	if seen:
		_trail(delta)
		body.queue_redraw()
	_voice(delta)


## Moved by someone else (rush_rival.gd parking it at a station): drawn and heard as step does, without driving it.
func coast(delta: float) -> void:
	driven += at.speed * delta
	var seen: bool = at.pos.distance_squared_to(g.pos) < SEEN * SEEN
	body.visible = seen
	_marks(delta, seen)
	if seen:
		_trail(delta)
		body.queue_redraw()
	_voice(delta)


## Back on the road from somewhere off it (its marks end where it was).
func put_back() -> void:
	_lift()
	at.put_back()
	modulate.a = 0.0


## Out of the race, and gone; its marks stay.
func leave() -> void:
	visible = false
	_lift()
	heard = false
	_voice(1.0)


## The marks being drawn are finished where they are.
func _lift() -> void:
	for k in 4:
		if skid[k] != null:
			_finish(k, false)
	for k in 2:
		if tear[k] != null:
			_finish(k, true)
	skid_on = [false, false]
	_wet_redraw()


## What goes on though the car isn't moved on (smoke in the air). Worked out every other frame, and the rivals in turn, so that a
## pack of them costs little more than one car does; seldom when it is off the screen.
func drift_on(delta: float) -> void:
	for n: Node2D in [low, high]:  # (they come and go with the car)
		n.visible = visible
		n.modulate.a = modulate.a
	frames += 1
	waited += delta
	var each := SafetyNet.every()  # (it was every frame once frames ran slow, which doubled the work just when there was no time for it)
	if at.pos.distance_squared_to(g.pos) > SEEN * SEEN:
		each = 6
	if (frames + turn) % each != 0:
		haze.catch_up()
		if trail != null and trail.has_method("catch_up"):
			trail.catch_up()
		return
	haze.step(waited)
	if trail != null:
		trail.step(waited)
	waited = 0.0


# ---------------------------------------------------------------- what is seen

func _wheels() -> Array:
	var m: float = at.hd["CAR_LEN"] / float(spec["len"])
	var tr := float(spec["tr"]) * m
	var ftr := float(spec.get("ftr", spec["tr"])) * m
	var f := Vector2.from_angle(at.heading)
	var r := f.orthogonal()
	var out := []
	for o: Vector2 in [f * float(spec["ra"]) * m + r * tr, f * float(spec["ra"]) * m - r * tr, f * float(spec["fa"]) * m + r * ftr, f * float(spec["fa"]) * m - r * ftr]:
		var v := o.rotated(-g.cam_rot)
		v.y *= g.SHEET_TILT_COS
		out.append(at.pos + v.rotated(g.cam_rot))
	return out


func _pipes() -> Array:
	var ex: Vector3 = Vehicles.EXHAUST[id] * (at.hd["CAR_LEN"] / float(spec["len"]))
	var out := []
	for e: float in [1.0, -1.0]:
		var v := Vector2(ex.x, ex.z * e).rotated(at.heading - g.cam_rot)
		v.y = v.y * g.SHEET_TILT_COS - ex.y * 0.5
		out.append(at.pos + v.rotated(g.cam_rot))
	return out


func _trail(delta: float) -> void:
	var w := _wheels()
	var who: Dictionary = g.hydrants.others.get(at, g.hydrants.DRY)
	var wets: bool = who["in"] or g.hydrants.track(who).a > 0.0  # (as the player's, drift.gd _marks)
	var slip: float = 0.0 if wets else at.slip
	haze.emit(delta, [w[0], w[1]], at.vdir, at.speed, slip, at.hd["SPEED"], skid_on[0] and not wets, slip > 0.75 and at.speed > 110.0)
	if trail != null:
		trail.emit(delta, at.vdir, at.speed, slip, at.hd["SPEED"], [w[0], w[1]] if fx_name in ["mud", "slick"] else _pipes())


## Its picture as the camera sees it, and its shadow (drift.gd _draw_top).
func _draw_car(n: Node2D) -> void:
	draw_over(n)


func draw_over(n: Node2D, on := Transform2D.IDENTITY) -> void:
	var rel: float = at.heading - g.cam_rot
	var i := int(roundf(fposmod(rel, TAU) / TAU * 64.0)) % 64
	var rest: float = wrapf(rel - TAU * i / 64.0, -PI, PI) + g.cam_rot
	var px := float(car["px"])
	var src := Rect2((i % 8) * px, (i / 8) * px, px, px)
	var box := Rect2(Vector2.ONE * size * -0.5, Vector2.ONE * size)
	var put := func(p: Vector2, turned: float) -> void: n.draw_set_transform_matrix(on * Transform2D(turned, Vector2(1.0, g.car_tall), 0.0, p))
	put.call(at.pos + Vector2(-6, 8).rotated(g.cam_rot), rest)
	n.draw_texture_rect_region(tex, box, src, Color(0.1, 0.08, 0.05, 0.28))
	if car.get("siren", false) and not painted:
		put.call(at.pos, g.cam_rot)
		Siren.road(n, g.clock, rel, at.hd["CAR_LEN"], g.SHEET_TILT_COS, 1.0)
	put.call(at.pos, rest)
	n.draw_texture_rect_region(tex, box, src)
	if car.get("siren", false):
		put.call(at.pos, g.cam_rot)
		Siren.lamps(n, g.clock, rel, at.hd["CAR_LEN"], g.SHEET_TILT_COS, 1.0)
	n.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- what its tyres leave (as the player's: drift.gd _marks)

func _marks(delta: float, seen: bool) -> void:
	var w := _wheels()
	quiet = quiet + delta if at.side == 0 and at.slip < 0.12 or at.speed < 40.0 else 0.0
	var stop: bool = quiet > g.SKID_GRACE
	skid_on[0] = not stop if skid_on[0] else at.slip > 0.18 and at.speed > 40.0
	skid_on[1] = not stop if skid_on[1] else at.slip > 0.30 and at.speed > 40.0
	var who: Dictionary = g.hydrants.others.get(at, g.hydrants.DRY)
	var swims: bool = who["in"]  # (as the player's, drift.gd _marks)
	var wet_: Color = g.hydrants.track(who)
	var ripping: bool = at.slip > 0.75 and at.speed > 110.0 and not swims and wet_.a <= 0.0
	for k in 4:
		var front := k >= 2
		tips[k] = w[k]
		if skid[k] != null and (skid[k] as Dictionary).has("wet") != (wet_.a > 0.0):
			_finish(k, false)
		if wet_.a > 0.0 and not swims and not front and at.speed > 20.0:
			if skid[k] == null:
				skid[k] = {"pts": PackedVector2Array([w[k]]), "a": 1.0, "col": wet_, "w": 4.8, "wet": true, "v": PackedVector2Array()}
			var wp: PackedVector2Array = skid[k]["pts"]
			if wp[-1].distance_to(w[k]) > 5.0:
				wp.append(w[k])
				skid[k]["pts"] = wp
				_settle(skid[k], wp)
				if wp.size() >= 12:
					_finish(k, false)
					skid[k] = {"pts": PackedVector2Array([w[k]]), "a": 1.0, "col": wet_, "w": 4.8, "wet": true, "v": PackedVector2Array()}
		elif skid_on[1 if front else 0] and not swims and wet_.a <= 0.0:
			if skid[k] == null:
				skid[k] = {"pts": PackedVector2Array([w[k]]), "a": 0.6 if front else 0.35 if fx_name in ["mud", "slick"] else 1.0, "col": g.inks.skid_col(), "w": 4.5 if front else 6.0, "v": PackedVector2Array()}
			var pts: PackedVector2Array = skid[k]["pts"]
			if pts[-1].distance_to(w[k]) > 5.0:
				pts.append(w[k])
				skid[k]["pts"] = pts
				_settle(skid[k], pts)
				if pts.size() >= g.MARK_POINTS:
					var on: Dictionary = skid[k]
					_finish(k, false)
					skid[k] = {"pts": PackedVector2Array([w[k]]), "a": on["a"], "col": on["col"], "w": on["w"], "v": PackedVector2Array()}
		elif skid[k] != null:
			_finish(k, false)
		if front:
			continue
		if ripping:
			if tear[k] == null:
				tear[k] = {"pts": PackedVector2Array([w[k]]), "w": PackedFloat32Array([2.0]), "seed": randf() * 100.0}
				rips.queue_redraw()
			var t: Dictionary = tear[k]
			var tp: PackedVector2Array = t["pts"]
			if tp[-1].distance_to(w[k]) > 6.0:
				tp.append(w[k])
				var ww: PackedFloat32Array = t["w"]
				ww.append(clampf(4.0 + (at.slip - 0.75) * 18.0, 3.0, 11.0))
				t["pts"] = tp
				t["w"] = ww
				rips.queue_redraw()
				if tp.size() >= g.MARK_POINTS:
					var more := {"pts": PackedVector2Array([tp[-2], tp[-1]]), "w": PackedFloat32Array([ww[-2], ww[-1]]), "seed": t["seed"] + 7.0, "joined": true}
					_finish(k, true, false)
					tear[k] = more
		elif tear[k] != null:
			_finish(k, true)
	if seen and WET_SPLIT:
		wet_tip.queue_redraw()
		if wet_dirty:
			wet.queue_redraw()
			wet_dirty = false
	elif seen:
		var laying := 0  # (which marks are being laid: one that starts or ends is drawn at once)
		for k in 4:
			if skid[k] != null:
				laying |= 1 << k
		if not WET_HALF or (frames + turn) % 2 == 0 or laying != wet_laying:
			wet.queue_redraw()
			wet_laying = laying
	# they wear off as the player's do, by how far it has driven
	while not dry.is_empty() and driven - float(dry[0]["at"]) > g.lap_long * g.MARKS_GONE:
		(dry.pop_front()["node"] as Node).queue_free()
	for m: Dictionary in dry:
		var a: float = 1.0 - smoothstep(g.MARKS_FADE, g.MARKS_GONE, (driven - float(m["at"])) / g.lap_long)
		if a >= 1.0:
			break
		(m["node"] as Node2D).modulate.a = a


func _finish(k: int, torn: bool, ends := true) -> void:
	var one: Dictionary = tear[k] if torn else skid[k]
	if torn:
		tear[k] = null
		one["end"] = ends
		rips.queue_redraw()
	else:
		skid[k] = null
	if (one["pts"] as PackedVector2Array).size() < 2:
		return
	if dry.is_empty() or int(dry[-1]["n"]) >= GROUP:
		var node := DrawNode.new()
		var m := {"node": node, "parts": g._mark_parts(), "n": 0, "at": driven}
		node.draw_fn = func(n: Node2D) -> void: g._draw_parts(n, m["parts"])
		dry.append(m)
		ground.add_child(node)
		ground.move_child(wet, -1)
		if wet_tip != null:
			ground.move_child(wet_tip, -1)
		ground.move_child(rips, -1)
	var last: Dictionary = dry[-1]
	if torn:
		g._tear_tris(one, last["parts"])
	else:
		g._skid_tris(one, last["parts"])
	last["n"] += 1
	last["at"] = driven
	(last["node"] as Node2D).queue_redraw()
	_wet_redraw()


## The line so far, but for its last two points, as triangles that won't change any more (drift.gd _line_tris).
func _settle(one: Dictionary, pts: PackedVector2Array) -> void:
	var i := pts.size() - 2
	if i < 1:
		return
	var half := float(one["w"]) * 0.5
	var s0 := (pts[i] - pts[maxi(0, i - 2)]).normalized().orthogonal() * half
	var s1 := (pts[i + 1] - pts[i - 1]).normalized().orthogonal() * half
	var v: PackedVector2Array = one["v"]
	one["v"] = PackedVector2Array()  # (let go of, so that adding to it isn't a copy)
	_quad(v, pts[i - 1], s0, pts[i], s1)
	one["v"] = v
	wet_dirty = true


static func _quad(v: PackedVector2Array, a: Vector2, s0: Vector2, b: Vector2, s1: Vector2) -> void:
	v.append(a + s0)
	v.append(b + s1)
	v.append(b - s1)
	v.append(a + s0)
	v.append(b - s1)
	v.append(a - s0)


func _wet_redraw() -> void:
	wet.queue_redraw()
	if wet_tip != null:
		wet_tip.queue_redraw()
	wet_dirty = false


func _draw_wet_tip(n: Node2D) -> void:
	if WET_SPLIT:
		_draw_wet(n, true)


func _draw_wet(n: Node2D, tip_only := false) -> void:
	var v := PackedVector2Array()
	var c := PackedColorArray()
	for k in 4:
		if skid[k] == null:
			continue
		var one: Dictionary = skid[k]
		var pts: PackedVector2Array = one["pts"]
		var m := pts.size()
		if not tip_only:
			v.append_array(one["v"])
		if WET_SPLIT and not tip_only:  # (its end on the tyre: _draw_wet_tip)
			var of_laid := PackedColorArray()
			of_laid.resize(v.size() - c.size())
			of_laid.fill(Color(one["col"], (one["col"] as Color).a * float(one["a"]) * FxLight.marks()))
			c.append_array(of_laid)
			continue
		var half := float(one["w"]) * 0.5
		var tip: Vector2 = tips[k]
		var on := pts[m - 1].distance_to(tip) > 0.5  # (on to the tyre itself)
		var end := tip if on else pts[m - 1]
		var s1 := Vector2.ZERO
		if m > 1:
			var s0 := (pts[m - 1] - pts[maxi(0, m - 3)]).normalized().orthogonal() * half
			s1 = (end - pts[m - 2]).normalized().orthogonal() * half
			_quad(v, pts[m - 2], s0, pts[m - 1], s1)
		elif on:
			s1 = (end - pts[0]).normalized().orthogonal() * half
		if on:
			_quad(v, pts[m - 1], s1, end, (end - pts[m - 1]).normalized().orthogonal() * half)
		var col: Color = one["col"]
		var of_it := PackedColorArray()
		of_it.resize(v.size() - c.size())
		of_it.fill(Color(col, col.a * float(one["a"]) * FxLight.marks()))  # (lighter tyre marks: fx_light.gd)
		c.append_array(of_it)
	g._tris(n, v, c)


func _draw_torn(n: Node2D) -> void:
	var parts: Array = g._mark_parts()
	for k in 2:
		if tear[k] != null:
			g._tear_live(tear[k], parts)
	g._draw_parts(n, parts)


# ---------------------------------------------------------------- what is heard (as the player's: drift.gd _engine), from where it is

func _player(stream: AudioStream) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.stream = stream
	p.max_distance = HEARD
	p.attenuation = 1.4
	p.panning_strength = 0.8
	p.volume_db = -80.0
	add_child(p)
	return p


func _voice_setup() -> void:
	for r: int in g.ENGINES[id].get("rpm", []):
		layers.append([_player(load("res://sounds/engines/%s/on_%d.wav" % [id, r])), _player(load("res://sounds/engines/%s/off_%d.wav" % [id, r])), float(r)])
		top_rpm = float(r)
	squeal = _player(g.squeal.stream)


func _voice(delta: float) -> void:
	var tops: Array = g.GEAR_TOP
	var lo := 0.0 if gear == 1 else float(tops[gear - 2])
	if at.speed > float(tops[gear - 1]) and gear < tops.size():
		gear += 1
		shift_t = g.clock
	elif gear > 1 and at.speed < lo - 12.0:
		gear -= 1
		shift_t = g.clock
	lo = 0.0 if gear == 1 else float(tops[gear - 2])
	var pull := clampf((at.speed - lo) / (float(tops[gear - 1]) - lo), 0.0, 1.0)
	var want: float = lerpf(g.IDLE_RPM * 1.6 if gear == 1 else g.PULL_RPM, g.SHIFT_RPM, pull) + clampf(at.slip / 0.7, 0.0, 1.0) * clampf(at.slip / 0.8, 0.0, 1.0) * 1800.0
	rpm += (minf(want, 7800.0) - rpm) * (1.0 - exp(-delta * 9.0))
	var lift := smoothstep(0.0, 0.18, g.clock - shift_t)
	var near: bool = heard and Game.sound_on and at.pos.distance_to(g.pos) < HEARD
	var vol: float = (0.55 + 0.45 * clampf((rpm - g.IDLE_RPM) / (g.SHIFT_RPM - g.IDLE_RPM), 0.0, 1.0)) * lerpf(0.55, 1.0, lift) if near else 0.0
	if not near and squeal_vol <= 0.0 and silent:
		return
	silent = not near and squeal_vol <= 0.0
	var er := 1000.0 + (rpm - 1000.0) * (top_rpm - 1000.0) / 6800.0
	for k in layers.size():
		var base: float = layers[k][2]
		var w := 1.0
		if er < base and k > 0:
			w = clampf((er - float(layers[k - 1][2])) / (base - float(layers[k - 1][2])), 0.0, 1.0)
		elif er > base and k < layers.size() - 1:
			w = clampf((float(layers[k + 1][2]) - er) / (float(layers[k + 1][2]) - base), 0.0, 1.0)
		for e in 2:
			var p: AudioStreamPlayer2D = layers[k][e]
			var loud := vol * sqrt(w) * sqrt(lift if e == 0 else 1.0 - lift)
			if loud < 0.003:
				if p.playing:
					p.stop()
				continue
			p.position = at.pos
			if not p.playing:
				p.play(randf() * p.stream.get_length())
			p.volume_db = linear_to_db(loud) - 8.0
			p.pitch_scale = clampf(er / base, 0.5, 2.0)
	squeal_vol = move_toward(squeal_vol, smoothstep(0.15, 0.9, at.slip) * clampf(at.speed / at.hd["SPEED"], 0.3, 1.0) if near else 0.0, delta * 3.0)
	squeal.position = at.pos
	squeal.volume_db = linear_to_db(maxf(squeal_vol, 0.0001)) - 14.0
	squeal.pitch_scale = 0.85 + 0.3 * clampf(at.slip / 1.2, 0.0, 1.0)
	if squeal_vol > 0.001 and not squeal.playing:
		squeal.play(randf() * squeal.stream.get_length())
	elif squeal_vol <= 0.001 and squeal.playing:
		squeal.stop()
