extends "res://scripts/city_map.gd"
## The last week of winter: one lap through a village where the snow is going (winter_land.gd). How the car holds the road goes by
## what it is on (GRIP), which is always seen before the bend it matters in.

const Winter = preload("res://scripts/winter_land.gd")
const LOOK := """shader_type canvas_item;
%s
uniform vec2 car_at;
uniform float open = 0.0;  // how far the hole round the car is open
varying vec2 scr;
varying vec2 car_s;
void vertex() {
	vec2 p = seen((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, 0.0);
	scr = p / spread;
	car_s = seen(car_at, 0.0) / spread;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 0.0, 1.0)).xy;
}
void fragment() {
	COLOR.a *= 1.0 - open * 0.84 * (1.0 - smoothstep(70.0, 140.0, distance(scr, car_s)));
}
"""
## Dry road, wet, packed snow, slush, ice: how hard it turns, how much further its tail comes round (degrees), how soon the
## swing settles, how much a drift slows it, and its speed, each against a dry road's.
const GRIP := [[1.0, 0.0, 1.0, 1.0, 1.0], [0.96, 3.0, 0.94, 0.9, 1.0], [0.9, 8.0, 0.84, 0.72, 1.0], [0.92, 4.0, 0.92, 1.25, 0.9], [0.82, 13.0, 0.74, 0.5, 1.02]]
const SOFT := 0.6  # the pace on deep snow or grass beside the road
const WILD := 360.0  # px from the middle of the road: no further than this
const TRAIN_EVERY := 30.0  # s: time enough for all of it to be over the viaduct and gone
const TRAIN_FAST := 19.0  # m/s
const FALL := 520.0  # px/s2
const SNOW := ["snowman", "heap"]  # these burst
const SPRAY := [Color(0, 0, 0, 0), Color(0.55, 0.74, 0.88, 0.75), Color(1, 1, 1, 0.9), Color(0.82, 0.86, 0.93, 0.9), Color(0.93, 0.98, 1.0, 0.85)]
const FIELD := Vector2(257, 188)  # the middle of the cows' field, m

var flat_mat: ShaderMaterial
var stand_mat: ShaderMaterial
var land: Winter
var slide_mix: Array = [1.0, 0.0, 1.0, 1.0, 1.0]  # the grip now, eased from one ground to the next
var hd_dry := {}
var on := 0  # the ground the car is on: GRIP's, or -1 beside the road
var off := 0.0  # px from the middle of the road
var under: Node2D  # live things the car passes in front of,
var above: Node2D  # and those that are in front of it or over it
var loose: Array = []  # {name, home, p, z, v, vz, ang, spin, state (0 stands, 1 flies, 2 lies, 3 gone)}
var folk: Array = []  # {home, p, pose, coat, odd, fear}
var cows: Array = []  # {p, to, coat, way, odd, rest}
var logs: Array = []
var puffs := PackedVector2Array()
var bits: Array = []  # [place, height, its velocity, its rise, size, colour, age, its life]
var river := PackedVector2Array()
var river_long := 0.0
var run: Array = []  # the ski slope: [x, y, z]
var luck := RandomNumberGenerator.new()
var spray_t := 0.0


func _place() -> City:
	land = Winter.new(self)
	return land


func _gold() -> float:
	return 112.0


func _hint() -> String:
	return "Follow the red arrow round the village."


func _ready() -> void:
	flat_mat = ShaderMaterial.new()
	flat_mat.shader = Shader.new()
	flat_mat.shader.code = LOOK % Depth.SEEN
	stand_mat = flat_mat.duplicate()
	super._ready()
	save_as = "winter2"
	depth.mats.append(flat_mat)
	depth.mats.append(stand_mat)
	luck.seed = 5
	under = DrawNode.new()
	under.draw_fn = _draw_under
	above = DrawNode.new()
	above.draw_fn = _draw_above
	for n: Node2D in [under, above]:
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		world.add_child(n)
	under.material = flat_mat
	above.material = stand_mat
	world.move_child(under, marks_layer.get_index())
	world.move_child(above, land.stands.get_index() + 1)
	_fill()


func _fill() -> void:
	var h: Dictionary = land.head
	for e: Array in h["loose"]:
		var p := land.at(e[1], e[2])
		loose.append({"name": e[0], "home": p, "p": p, "z": 0.0, "v": Vector2.ZERO, "vz": 0.0, "ang": 0.0, "spin": 0.0, "state": 0})
	for e: Array in h["people"]:
		var p := land.at(e[0], e[1], e[4])
		folk.append({"home": p, "p": p, "pose": int(e[2]), "coat": int(e[3]), "odd": luck.randf() * TAU, "fear": 0.0})
	for k in (h["cows"] as Array).size():
		var c := Vector2(h["cows"][k][0], h["cows"][k][1])
		cows.append({"p": c, "to": c, "coat": k % 2, "way": float(h["cows"][k][2]), "odd": luck.randf() * 6.0, "rest": luck.randf() * 4.0, "go": 0.0})
	for e: Array in h["puffs"]:
		puffs.append(land.at(e[0], e[1], e[2]))
	for e: Array in h["river"]:
		river.append(Vector2(e[0], e[1]))
	for k in river.size() - 1:
		river_long += river[k].distance_to(river[k + 1])
	for k in 9:
		logs.append([k * river_long / 9.0 + luck.randf_range(-9.0, 9.0), k % 2, luck.randf_range(-2.0, 2.0)])
	run = h["run"]


func _reset() -> void:
	super._reset()
	var n := city.way.size()
	pos = city.way[n - 17]
	prev_y = pos.y
	heading = city._dir(n - 17).angle()
	vdir = heading
	for o in loose:
		o["p"] = o["home"]
		o["z"] = 0.0
		o["ang"] = 0.0
		o["state"] = 0
	bits.clear()
	slide_mix = [1.0, 0.0, 1.0, 1.0, 1.0]


func _exit_tree() -> void:
	land.stop()
	super._exit_tree()


# ---------------------------------------------------------------- how it drives

## The ground under the car; at_i is only where the lap is known to have come to, so it is looked for from there.
func _feel(delta: float) -> void:
	if hd_dry.is_empty():
		hd_dry = hd.duplicate(true)
		hd = hd.duplicate(true)
	var lies := land.lies(pos)
	var k := at_i if lap_on else 0
	var n := city.way.size()
	var near := INF
	var here := k
	for j in range(k - 24, k + 30):
		var d := pos.distance_squared_to(city.way[posmod(j, n)])
		if d < near:
			near = d
			here = posmod(j, n)
	if near > 250.0 * 250.0:
		here = city.near_way(pos)
		near = pos.distance_squared_to(city.way[here])
	off = sqrt(near)
	on = land.kinds[here] if sqrt(near) < land.wides[here] + 26.0 else -1
	var want: Array = GRIP[2 if lies == 1 else 0] if on < 0 else GRIP[on]
	var ease_ := 1.0 - exp(-delta * 5.0)
	for j in 5:
		slide_mix[j] = lerpf(slide_mix[j], want[j], ease_)
	hd["FLOW_TURN"] = float(hd_dry["FLOW_TURN"]) * slide_mix[0]
	for j in 2:
		hd["FLOW_ANGLE"][j] = float(hd_dry["FLOW_ANGLE"][j]) + slide_mix[1]
	hd["DAMP"] = float(hd_dry["DAMP"]) * slide_mix[2]
	hd["SCRUB"] = float(hd_dry["SCRUB"]) * slide_mix[3]
	hd["SPEED"] = float(hd_dry["SPEED"]) * slide_mix[4]


func _drive(delta: float) -> void:
	_feel(delta)
	super._drive(delta)
	var deep := smoothstep(WILD * 0.6, WILD, off)  # (the further from the road, the deeper: the car can't get away from the village)
	var most := float(hd_dry["SPEED"]) * lerpf(SOFT, 0.16, deep)
	if on < 0 and speed > most:
		speed = lerpf(speed, most, 1.0 - exp(-delta * 2.2))


func _hits(_was: Vector2) -> void:
	for go in 2:
		roadside._car_at()
		var c: PackedVector2Array = roadside.car
		var deep := 0.0
		var where := Vector2.ZERO
		for k in 4:
			for q: Vector2 in [c[k], (c[k] + c[(k + 1) % 4]) * 0.5]:
				var d := land.room(q)
				if d < deep:
					deep = d
					where = q
		if deep >= -0.3:
			break
		var way := land.out_of(where)
		if way == Vector2.ZERO:
			way = (city.way[city.near_way(pos)] - pos).normalized()
		_against(way * -deep, false)
	for o in loose:
		if int(o["state"]) in [0, 2] and (o["p"] as Vector2).distance_squared_to(pos) < 2500.0:
			var q := ((o["p"] as Vector2) - pos).rotated(-heading)
			if absf(q.x) < hd["CAR_LEN"] * 0.5 + 7.0 and absf(q.y) < hd["CAR_R"] + 7.0:
				_knock(o)


func _knock(o: Dictionary) -> void:
	var go := Vector2.from_angle(vdir) * speed
	if speed < 40.0:
		return
	if o["name"] in SNOW:
		o["state"] = 3
		for k in 26:
			_bit(o["p"], luck.randf_range(4.0, 34.0), go * luck.randf_range(0.2, 0.95) + Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(10.0, 110.0), luck.randf_range(40.0, 190.0), luck.randf_range(2.5, 7.5), Color(1, 1, 1, 0.95), luck.randf_range(0.5, 1.1))
	else:
		o["state"] = 1
		o["z"] = maxf(1.0, o["z"])
		var off := ((o["p"] as Vector2) - pos).normalized()
		o["v"] = go * luck.randf_range(0.75, 1.0) + off * speed * 0.3
		o["vz"] = luck.randf_range(90.0, 170.0) * clampf(speed / 300.0, 0.4, 1.2)
		o["spin"] = luck.randf_range(4.0, 11.0) * (1.0 if luck.randf() < 0.5 else -1.0)
	speed *= 0.975
	if clock - float(o.get("said", -9.0)) > 0.3:
		o["said"] = clock
		_play("bump", -11.0, 1.25)
		Game.vibrate(10)


# ---------------------------------------------------------------- the lap: as city_map.gd has it, with a line that lies any way

func _gates(was: Vector2, delta: float) -> void:
	var n := city.way.size()
	var line: Vector2 = city.way[0]
	var d := city._dir(0)
	var ahead := (pos - line).dot(d)
	if (was - line).dot(d) < 0.0 and ahead >= 0.0 and absf((pos - line).cross(d)) < City.ROAD + 14.0:
		if lap_on and at_i <= n - 60 and at_i > n / 2:
			_cut(n - 1)
		if lap_on and at_i > n - 60:
			_passed()
		else:
			_set_off()
		return
	if not lap_on:
		return
	var best := 175.0 * 175.0
	var to := at_i
	for k in range(maxi(0, at_i - 4), at_i + 30):
		var q := pos.distance_squared_to(city.way[k % n])
		if q < best:
			best = q
			to = k
	if to > n and ahead > 0.0:
		_passed(to - n)
		return
	at_i = mini(to, n - 1)
	if best < 175.0 * 175.0:
		_found()
	else:
		_look_back(delta)
	if run_t > 400.0:
		lap_on = false
		at_i = 0


func _covered() -> bool:
	var n := 0
	for q: Vector2 in [Vector2.ZERO, Vector2(17, 0), Vector2(-17, 0), Vector2(0, 11), Vector2(0, -11)]:
		n += int(land.hidden(pos + q.rotated(heading)))
	return n >= 2


func _hides(_p: Vector2) -> bool:
	return false


# ---------------------------------------------------------------- what moves

func _process(delta: float) -> void:
	super._process(delta)
	if land.grid.is_empty() or not land.todo.is_empty():
		return
	if state != "ready" or ready_t > 0.0:
		land.show_at(pos + lead)
	stand_mat.set_shader_parameter("open", open)
	stand_mat.set_shader_parameter("car_at", pos)
	for o in loose:
		if int(o["state"]) == 1:
			_fly(o, delta)
	_scare(delta)
	_graze(delta)
	_spray(delta)
	for k in range(bits.size() - 1, -1, -1):
		var b: Array = bits[k]
		b[6] += delta
		if b[6] > b[7]:
			bits.remove_at(k)
			continue
		b[0] += b[2] * delta
		b[2] *= exp(-delta * 1.6)
		b[1] = maxf(0.0, b[1] + b[3] * delta)
		b[3] -= FALL * delta
	under.queue_redraw()
	above.queue_redraw()


func _bit(p: Vector2, z: float, v: Vector2, vz: float, size: float, col: Color, life: float) -> void:
	if bits.size() < 130:
		bits.append([p, z, v, vz, size, col, 0.0, life])


func _fly(o: Dictionary, delta: float) -> void:
	o["vz"] = float(o["vz"]) - FALL * delta
	o["z"] = float(o["z"]) + float(o["vz"]) * delta
	var p: Vector2 = o["p"]
	var v: Vector2 = o["v"]
	if land.room(p + v * delta) < 4.0:  # (off a wall)
		var nrm := land.out_of(p)
		if v.dot(nrm) < 0.0:
			v = v.bounce(nrm) * 0.5 if nrm != Vector2.ZERO else Vector2.ZERO
	p += v * delta
	o["ang"] = float(o["ang"]) + float(o["spin"]) * delta
	if float(o["z"]) <= 0.0:
		o["z"] = 0.0
		if float(o["vz"]) < -70.0:
			o["vz"] = -float(o["vz"]) * 0.38
			o["spin"] = float(o["spin"]) * 0.6
		else:
			o["vz"] = 0.0
		v *= 0.72
		if v.length() < 14.0 and float(o["vz"]) == 0.0:
			o["state"] = 2
	o["p"] = p
	o["v"] = v


## People cheer as the car comes by, and step out of its way.
func _scare(delta: float) -> void:
	for f in folk:
		var home: Vector2 = f["home"]
		if home.distance_squared_to(pos) > 90000.0:
			f["p"] = home
			f["fear"] = 0.0
			continue
		var p: Vector2 = f["p"]
		var off := p - pos
		var d := off.length()
		if d < 46.0 and d > 0.1:
			p += off / d * (46.0 - d) * minf(1.0, delta * 14.0)
			f["fear"] = 1.0
		else:
			f["fear"] = move_toward(float(f["fear"]), 0.0, delta * 0.7)
			if float(f["fear"]) == 0.0:
				p = p.move_toward(home, delta * 38.0)
		f["p"] = p


## The cows have been in all winter: they run a little way, jumping, and then stand.
func _graze(delta: float) -> void:
	for c in cows:
		var p: Vector2 = c["p"]
		if float(c["rest"]) > 0.0:
			c["rest"] = float(c["rest"]) - delta
			c["go"] = 0.0
			if float(c["rest"]) <= 0.0:
				for tries in 8:
					var to := FIELD + Vector2(luck.randf_range(-15.0, 15.0), luck.randf_range(-11.0, 9.0))
					if land.room(land.at(to.x, to.y)) > 34.0 and land.room(land.at((p.x + to.x) * 0.5, (p.y + to.y) * 0.5)) > 30.0 and to.distance_to(p) > 4.0:
						c["to"] = to
						break
			continue
		var step: Vector2 = (c["to"] as Vector2) - p
		if step.length() < 0.4:
			c["rest"] = luck.randf_range(1.0, 5.0)
			continue
		c["way"] = lerp_angle(float(c["way"]), step.angle(), 1.0 - exp(-delta * 6.0))
		c["go"] = float(c["go"]) + delta
		c["p"] = p + step.normalized() * delta * 6.5


func _spray(delta: float) -> void:
	spray_t += delta
	if spray_t < 0.028 or state != "play" or speed < 130.0:
		return
	spray_t = 0.0
	var k := on
	if on < 0:
		if land.lies(pos) != 1:
			return
		k = 2
	var hard := clampf(slip * 1.6, 0.0, 1.0) * clampf(speed / 350.0, 0.3, 1.0)
	if k == 0 or (hard < 0.2 and k != 3):
		return
	var back := -Vector2.from_angle(heading)
	for e: float in [-1.0, 1.0]:
		if luck.randf() < 0.35 + hard * 0.65:
			var p := pos + back * float(hd["CAR_LEN"]) * 0.36 + back.orthogonal() * e * float(hd["CAR_R"]) * 0.7
			_bit(p, 2.0, Vector2.from_angle(vdir) * speed * 0.35 + back * luck.randf_range(30.0, 130.0) + back.orthogonal() * e * luck.randf_range(0.0, 80.0), luck.randf_range(30.0, 60.0 + 120.0 * hard), luck.randf_range(1.6, 3.0 + 2.6 * hard) * (0.7 if k == 1 else 1.0), SPRAY[k], luck.randf_range(0.3, 0.65))


# ---------------------------------------------------------------- drawing it

## One of the sheets' pictures, its foot at p of the page, `up` page px higher.
func _pic(n: Node2D, name_: String, p: Vector2, up := 0.0, ang := 0.0, tint := Color.WHITE, size := 1.0) -> void:
	var e: Array = land.head["sprites"][name_]
	var s := land.px / float(land.head["texel"]) * size
	n.draw_set_transform(p + Vector2(0.0, -up).rotated(YAW), YAW + ang, Vector2(s, s))
	var foot := Vector2(e[5], e[6])
	var wide := Vector2(e[3], e[4])
	if ang != 0.0:  # (it turns about its middle)
		foot = wide * 0.5
	n.draw_texture_rect_region(land.sheet[e[0]], Rect2(-foot, wide), Rect2(e[1], e[2], e[3], e[4]), tint)


func _shade(n: Node2D, p: Vector2, r: float, a := 0.2) -> void:
	n.draw_set_transform(p + Vector2(r * 0.35, -r * 0.2).rotated(YAW), YAW, Vector2(1.0, 0.6))
	n.draw_circle(Vector2.ZERO, r, Color(0.3, 0.33, 0.55, a))


func _seen(p: Vector2, far := 760.0) -> bool:
	return p.distance_squared_to(cam.position) < far * far


## Whether p is further up the screen than the car.
func _behind(p: Vector2) -> bool:
	return (p - pos).rotated(-YAW).y < 0.0


func _draw_under(n: Node2D) -> void:
	if land.sheet.is_empty():
		return
	for e in logs:  # down the river, and under the bridges
		var at_: float = fposmod(float(e[0]) + clock * 3.4, river_long)
		var left := at_
		for k in river.size() - 1:
			var d := river[k].distance_to(river[k + 1])
			if left <= d:
				var u := (river[k + 1] - river[k]) / d
				var m := river[k] + u * left + u.orthogonal() * float(e[2])
				var p := land.at(m.x, m.y + sin(clock * 1.3 + float(e[0])) * 0.15)
				if _seen(p):
					var a := 1.0
					for s: float in [-3.4, 0.0, 3.4]:
						if land.lies(land.at(m.x + s, m.y)) != 3 or land.lies(land.at(m.x + s, m.y + 1.5)) == 0:
							a = 0.0
					e.resize(4)
					e[3] = move_toward(float(e[3]) if e[3] != null else 0.0, a, 0.07)
					_pic(n, "log%d" % int(e[1]), p, 0.0, 0.0, Color(1, 1, 1, e[3]))
				break
			left -= d
	for o in loose:
		if int(o["state"]) in [0, 2] and _seen(o["p"]) and not (int(o["state"]) == 0 and not _behind(o["p"])):
			_draw_loose(n, o)
	for c in cows:
		_draw_cow(n, c)
	_draw_folk(n, true)
	n.draw_set_transform(Vector2.ZERO)


func _draw_loose(n: Node2D, o: Dictionary) -> void:
	_shade(n, o["p"], 11.0, 0.2 - 0.12 * clampf(float(o["z"]) / 60.0, 0.0, 1.0))
	_pic(n, o["name"], o["p"], float(o["z"]) * 0.75, o["ang"])


func _draw_cow(n: Node2D, c: Dictionary) -> void:
	var m: Vector2 = c["p"]
	var p := land.at(m.x, m.y)
	if not _seen(p):
		return
	var hop := absf(sin(float(c["go"]) * 7.0)) * 13.0 if float(c["rest"]) <= 0.0 else 0.0
	_shade(n, p, 20.0)
	var k := posmod(int(roundf((float(c["way"]) - 0.2) / (TAU / 8.0))), 8)
	_pic(n, "cow%d%d" % [int(c["coat"]), k], p, hop)


func _draw_folk(n: Node2D, back: bool) -> void:
	for f in folk:
		var p: Vector2 = f["p"]
		if not _seen(p) or _behind(p) != back:
			continue
		var near := p.distance_to(pos) < 210.0 or float(f["fear"]) > 0.0
		var pose := 2 if near else int(f["pose"])
		var hop := 0.0
		if pose == 2:
			hop = absf(sin(clock * 6.5 + float(f["odd"]))) * 7.0
		elif pose == 1:
			hop = maxf(0.0, sin(clock * 4.0 + float(f["odd"]))) * 2.5
		_shade(n, p, 6.5)
		_pic(n, "man%d%d" % [pose, int(f["coat"])], p, hop)


func _draw_above(n: Node2D) -> void:
	if land.sheet.is_empty():
		return
	for o in loose:
		if _seen(o["p"]) and (int(o["state"]) == 1 or int(o["state"]) == 0 and not _behind(o["p"])):
			_draw_loose(n, o)
	_draw_folk(n, false)
	_draw_skiers(n)
	var wheel := land.at(210.8, 115.4, -1.0)
	if _seen(wheel):
		_pic(n, "wheel%d" % (int(clock * 9.0) % 4), wheel)
		for k in 14:  # what it throws up
			var f := fposmod(clock * 1.6 + k * 0.137, 1.0)
			var q := land.at(210.8 + sin(k * 2.4) * 3.0, 114.2, 0.4 + 3.2 * f * (1.0 - f) * (1.0 + 0.5 * sin(k * 5.1)))
			n.draw_set_transform(q, YAW)
			n.draw_circle(Vector2.ZERO, 3.4 - f * 1.6, Color(0.97, 0.99, 1.0, 0.85 * (1.0 - f * 0.6)))
	for b in bits:
		n.draw_set_transform((b[0] as Vector2) + Vector2(0.0, -float(b[1]) * 0.75).rotated(YAW), YAW)
		var col: Color = b[5]
		col.a *= 1.0 - smoothstep(0.6, 1.0, float(b[6]) / float(b[7]))
		n.draw_circle(Vector2.ZERO, float(b[4]) + 0.9, Color(0.42, 0.47, 0.66, col.a * 0.5))
		n.draw_circle(Vector2.ZERO, b[4], col)
	_draw_cable(n)
	_draw_train(n)
	for k in puffs.size():  # smoke from the chimneys
		if not _seen(puffs[k], 900.0):
			continue
		for j in 4:
			var f := fposmod(clock * 0.2 + j * 0.25 + k * 0.37, 1.0)
			n.draw_set_transform(puffs[k] + Vector2(f * f * 26.0 + sin(f * 6.0 + k) * 3.0, -f * 52.0).rotated(YAW), YAW)
			var a := smoothstep(0.0, 0.15, f) * (1.0 - smoothstep(0.45, 1.0, f))
			n.draw_circle(Vector2.ZERO, 5.5 + f * 12.0, Color(0.5, 0.53, 0.64, 0.2 * a))
			n.draw_circle(Vector2(-1.0, -1.5), 4.0 + f * 10.5, Color(1, 1, 1, 0.62 * a))
	n.draw_set_transform(Vector2.ZERO)


## One after another they come down the slope and try to cross the water. How far they get is another thing each time.
func _draw_skiers(n: Node2D) -> void:
	if run.is_empty() or not _seen(land.at(200.0, 306.0), 1300.0):
		return
	const EACH := 3.4
	for back in 3:
		var turn := floorf(clock / EACH) - back
		var t := clock - turn * EACH
		var reach := lerpf(202.0, 187.5, fposmod(turn * 0.618, 1.0))
		var x := 240.0 - 2.2 * t * t - 1.5 * t
		var lane := 306.0 + sin(turn * 2.1) * 2.6
		if x > reach:
			var i := clampf((240.0 - x) / 1.5, 0.0, run.size() - 1.001)
			var z := lerpf(float(run[int(i)][2]), float(run[int(i) + 1][2]), i - int(i))
			var p := land.at(x, lane, z)
			_shade(n, p, 12.0)
			_pic(n, "ski%d" % posmod(int(turn), 5), p)
			if x < 204.5:  # (over the water, in a plume of it)
				for k in 10:
					n.draw_set_transform(land.at(x + 1.2 + k * 0.5, lane + sin(k * 3.0 + clock * 20.0) * 0.6, 0.3 + absf(sin(k * 1.7 + clock * 9.0)) * 1.3), YAW)
					n.draw_circle(Vector2.ZERO, 5.0 - k * 0.35, Color(0.96, 0.99, 1.0, 0.85))
			continue
		var gone := t - (-1.5 + sqrt(2.25 + 8.8 * (240.0 - reach))) / 4.4
		if gone > 1.5:
			continue
		for k in 20:
			var a := k * 2.4
			var r := gone * (1.2 + 1.4 * fposmod(k * 0.618, 1.0))
			var up := maxf(0.0, (3.2 + 2.6 * fposmod(k * 0.38, 1.0)) * gone - 4.6 * gone * gone)
			n.draw_set_transform(land.at(reach + cos(a) * r, lane + sin(a) * r * 0.7, up), YAW)
			n.draw_circle(Vector2.ZERO, 5.5 * (1.0 - gone * 0.55), Color(0.95, 0.99, 1.0, 1.0 - gone / 1.5))
		n.draw_set_transform(land.at(reach, lane), YAW, Vector2(1.0, 0.7))
		n.draw_arc(Vector2.ZERO, 10.0 + gone * 34.0, 0.0, TAU, 28, Color(1, 1, 1, 0.8 * (1.0 - gone / 1.5)), 2.5)


func _draw_cable(n: Node2D) -> void:
	var c: Array = land.head["cable"]
	var a := Vector3(c[0][0], c[0][1], c[0][2])
	var b := Vector3(c[1][0], c[1][1], c[1][2])
	var d := Vector3(c[2][0], c[2][1], c[2][2])
	var l0 := a.distance_to(b)
	var l1 := b.distance_to(d)
	for k in 8:
		var way := 1.0 if k % 2 == 0 else -1.0
		var f := fposmod((k / 2) * 0.25 + clock * 0.016 + 0.07 * (k % 2), 1.0)
		var s := (f if way > 0.0 else 1.0 - f) * (l0 + l1)
		var q := a.lerp(b, s / l0) if s < l0 else b.lerp(d, (s - l0) / l1)
		if s < 6.0:
			continue
		var p := land.at(q.x + way * 2.0, q.y + way * 1.2, q.z - 4.1)
		if _seen(p, 900.0):
			_pic(n, "cabin%d" % (k % 4), p)


func _draw_train(n: Node2D) -> void:
	var v: Array = land.head["via"]
	var long: float = v[2]
	var way := 1.0 if int(clock / TRAIN_EVERY) % 2 == 0 else -1.0
	var head_ := fposmod(clock, TRAIN_EVERY) * TRAIN_FAST - 20.0
	for k in 6:
		var s := head_ - k * 11.35
		if s < -8.0 or s > long + 8.0:
			continue
		if way < 0.0:
			s = long - s
		var p := land.at(float(v[0][0]) + float(v[1][0]) * s, float(v[0][1]) + float(v[1][1]) * s, float(v[4]) + 0.8)
		if _seen(p, 1000.0):
			_pic(n, ["train0", "train1", "train2", "train3", "train2", "train0"][k], p)
