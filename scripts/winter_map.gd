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
const GRIP := Winter.GRIP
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
var was_on := 0
var moo_t := -9.0  # when a cow last lowed at the passing car
var splash_t := -9.0
var train_snd: AudioStreamPlayer2D  # the train going over the viaduct, heard from where it is
var train_n := -1
var horn_n := -1
var off := 0.0  # px from the middle of the road
var under: Node2D  # live things the car passes in front of,
var above: Node2D  # and those that are in front of it or over it
var fore: Node2D  # (the loose things in front of it: never seen through, however near the car)
var wholes := {}  # a group (the giant snowman, a barrow) -> its picture while it stands whole
var seen_now: Array = []  # (_in_view)
var seen_frame := -1
var cells := {}  # the loose things by where they stand: Vector2i (a square of CELL px) -> [them]
var astray: Array = []  # and those that have been knocked (they are looked for wherever they are)
var far_most := 760.0
const CELL := 512.0
const NEAR_CAR := 340.0  # px: standing things this near the car are drawn each frame (over it or under it); the rest are drawn once
var cells_drawn := false
var cell_nodes := {}  # Vector2i -> the node that draws that square's standing things (redrawn only when one of them is knocked)
var loose: Array = []  # {name, home, p, z, v, vz, ang, spin, state (0 stands, 1 flies, 2 lies, 3 gone)}
var folk: Array = []  # {home, p, pose, coat, odd, fear}
var cows: Array = []  # {p, to, coat, way, odd, rest}
var logs: Array = []
var river_sum := PackedFloat32Array()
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


func _lines() -> String:
	return "winter"


func _hint() -> String:
	return "Follow the road round the village."


func _amb_name() -> String:
	return "winter"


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
	fore = DrawNode.new()
	fore.draw_fn = _draw_fore
	for n: Node2D in [under, above, fore]:
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		world.add_child(n)
	under.material = flat_mat
	above.material = stand_mat
	fore.material = flat_mat  # (no hole round the car: small things are lower than it, and would flicker as it passes)
	world.move_child(under, marks_layer.get_index())
	world.move_child(above, land.stands.get_index() + 1)
	world.move_child(fore, above.get_index() + 1)
	_lights()
	_fill()
	_fill_cells()  # (and the squares that draw what stands, once)


## The village after dark (it is a painting, so nothing in it can be lit by itself): light from the windows of every house that has
## a chimney, and from the street lamps in the square.
const LAMPS := [[115, 36], [150, 57], [192, 48], [212, 40], [236, 52], [110, 64.8], [121, 63.5], [92, 18]]
const BRIDGES := [[245.7, 117.9, 367], [54.1, 91.1, 2097]]  # where the road crosses the river, and which point of the road that is


func _lights() -> void:
	if weather == null:
		return
	for e: Array in land.head["puffs"]:
		night.lamp(land.at(e[0], float(e[1]) - 4.0), 0.0, Color(1.0, 0.66, 0.3), 190.0, INF, "house")
	for e: Array in LAMPS:
		night.lamp(land.at(e[0], e[1]), 60.0, Color(1.0, 0.8, 0.5), 135.0, INF)
	for b: Array in BRIDGES:  # a lantern at each corner of the two bridges
		var u := Vector2.from_angle(_dir_at(int(b[2])))
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			night.lamp(land.at(b[0], b[1]) + u * e.x * 62.0 + u.orthogonal() * e.y * 88.0, 14.0, Color(1.0, 0.72, 0.36), 115.0, INF)


func _fill() -> void:
	var h: Dictionary = land.head
	for e: Array in h["loose"]:
		var p := land.at(e[1], e[2])
		loose.append({"name": e[0], "home": p, "p": p, "z": 0.0, "v": Vector2.ZERO, "vz": 0.0, "ang": 0.0, "spin": 0.0, "state": 0})
	# what else can be knocked about (docs/style/concepts/source/lap_loose.py): the rocks, clods, posts and people at work by
	# the road, the barrows by the giant snowman, and the snowman itself. [name, x, y, ground z, bottom z, r, made of, group, whole]
	for e: Array in h.get("knock", []):
		var p := land.at(e[1], e[2], e[3])
		var z0 := (float(e[4]) - float(e[3])) * land.px
		var sp: Array = h["sprites"][e[0]]
		var o := {"name": e[0], "home": p, "p": p, "z": z0, "z0": z0, "v": Vector2.ZERO, "vz": 0.0, "ang": 0.0, "spin": 0.0,
			"r": float(e[5]) * land.px, "mat": e[6], "group": e[7], "rest": 4 if e[7] != "" and int(e[8]) == 0 else 0,
			"far": 760.0 + Vector2(sp[3], sp[4]).length() * land.px / float(h["texel"]) * 0.5}
		o["state"] = o["rest"]
		if int(e[8]) == 1:
			o["whole"] = true
			wholes[e[7]] = o
		loose.append(o)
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


## The line lies any way here: along the road to it.
func _grid() -> Array:
	var n := city.way.size()
	return [city.way[n - 17], city._dir(n - 17).angle()]


func _road_feel() -> Array:
	return Winter.feel(land.kinds)


func _solids(_p: Vector2) -> Array:
	return [0]


## What stands here is a map of how far it is to the nearest solid thing: the deepest of the car's corners and the middles of its sides.
func _pressed(box: PackedVector2Array, _it: Variant) -> Vector2:
	var deep := 0.0
	var where := Vector2.ZERO
	for k in 4:
		for q: Vector2 in [box[k], (box[k] + box[(k + 1) % 4]) * 0.5]:
			var d := land.room(q)
			if d < deep:
				deep = d
				where = q
	return land.out_of(where) * -deep if deep < -0.3 else Vector2.ZERO


func _reset() -> void:
	super._reset()
	for o in astray:
		o.erase("astray")
		o["sy"] = (o["home"] as Vector2).rotated(-YAW).y  # (back where it stood: drawn in its place again)
	astray.clear()
	for k in cell_nodes:
		(cell_nodes[k] as Node2D).queue_redraw()
	for o in loose:
		o.erase("tip")
		o["p"] = o["home"]
		o["z"] = o.get("z0", 0.0)
		o["ang"] = 0.0
		o["state"] = o.get("rest", 0)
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
	var k := at_i if lap_on or race != null else 0  # (a race is over the line before the car stops)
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
	for o: Dictionary in astray:  # (knocked ones, wherever they went)
		_touch(o)
	var c0 := Vector2i(((pos - Vector2.ONE * 260.0) / CELL).floor())
	var c1 := Vector2i(((pos + Vector2.ONE * 260.0) / CELL).floor())
	for i in range(c0.x, c1.x + 1):
		for j in range(c0.y, c1.y + 1):
			var k := Vector2i(i, j)
			if not cells.has(k):
				continue
			var list: Array = cells[k]
			var homes: PackedVector2Array = cell_homes[k]
			for e in homes.size():  # (where each stands, from a plain list first: only those near the car are looked at closely)
				if homes[e].distance_squared_to(pos) < NEAR_HIT * NEAR_HIT and not list[e].has("astray"):
					_touch(list[e])


## Whether the car touches this loose thing, and if so knocks it (or breaks what it is part of). How far off it is is looked
## at first: hundreds are looked over each frame, and that is the cheap question.
func _touch(o: Dictionary) -> void:
	var far := 60.0 + float(o.get("r", 7.0))
	if (o["p"] as Vector2).distance_squared_to(pos) > far * far:
		return
	var st := int(o["state"])
	if st == 3 or st == 1 or o.has("whole"):
		return
	var r := _hit_r(o)
	if (o["p"] as Vector2).distance_squared_to(pos) > (60.0 + r) * (60.0 + r):
		return
	if st == 4 and (int(wholes[o["group"]]["state"]) != 0 or float(o["z0"]) > 40.0):
		return  # (a piece of something still whole is hit where it stands low enough for the car to reach)
	var q := ((o["p"] as Vector2) - pos).rotated(-heading)
	if absf(q.x) < hd["CAR_LEN"] * 0.5 + r and absf(q.y) < hd["CAR_R"] + r:
		if st == 4:
			_break(o)
		else:
			_knock(o)


var cell_homes := {}  # Vector2i: where each of the square's things stands, in the square's order
var NEAR_HIT := 60.0  # how near to the car something standing must be to be looked at closely: 60 and the biggest one's size


func _fill_cells() -> void:
	if not cells.is_empty():
		return
	for o in loose:
		far_most = maxf(far_most, float(o.get("far", 760.0)))
		o["sy"] = (o["home"] as Vector2).rotated(-YAW).y
		var k := Vector2i(((o["home"] as Vector2) / CELL).floor())
		o["cell"] = k
		if not cells.has(k):
			cells[k] = []
		cells[k].append(o)
	var keys := cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (Vector2(a) * CELL).rotated(-YAW).y < (Vector2(b) * CELL).rotated(-YAW).y)
	for k: Vector2i in keys:
		(cells[k] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["sy"]) < float(b["sy"]))
		var homes := PackedVector2Array()
		for o: Dictionary in cells[k]:
			homes.append(o["home"])
			NEAR_HIT = maxf(NEAR_HIT, 60.0 + float(o.get("r", 7.0)))
		cell_homes[k] = homes
		var nd := DrawNode.new()
		nd.draw_fn = _draw_cell.bind(k)
		nd.material = flat_mat
		nd.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		world.add_child(nd)
		world.move_child(nd, under.get_index())
		cell_nodes[k] = nd


## A square's standing things, drawn once (and again when one of them is knocked or put back).
func _draw_cell(n: Node2D, k: Vector2i) -> void:
	if not cells_drawn:
		return  # (its pictures are not read yet: drawn once they are)
	var list: Array = []
	for o: Dictionary in cells[k]:
		if int(o["state"]) == 0 and not o.has("astray") and not o.has("whole"):
			list.append(o)
	_draw_many(n, list)
	n.draw_set_transform(Vector2.ZERO)


func _dirty(o: Dictionary) -> void:
	if o.has("cell") and cell_nodes.has(o["cell"]):
		(cell_nodes[o["cell"]] as Node2D).queue_redraw()


## How near the car must come to hit it: round things by their size, a stick or a plank (a long piece) less than half its length.
func _hit_r(o: Dictionary) -> float:
	if not o.has("r"):
		return 7.0
	var r: float = o["r"]
	return r * 0.85 if o["mat"] == "snow" or r < 20.0 else r * 0.35


## Something whole is hit (the giant snowman, a barrow with its load and the one pushing it): it comes apart. What was hit goes
## as the car sends it; whatever stood on it or leant on it falls, out from the middle and a little the way the car went, each
## in its own way.
func _break(hit: Dictionary) -> void:
	var grp: String = hit["group"]
	var whole: Dictionary = wholes[grp]
	whole["state"] = 3
	var mid: Vector2 = whole["p"]
	var go := Vector2.from_angle(vdir)
	for o in loose:
		if o.get("group", "") != grp or o.has("whole"):
			continue
		_dirty(o)
		o["state"] = 0
		if o == hit:
			continue
		if o["mat"] == "snow" and float(o["r"]) < 20.0:  # (a barrow's load bursts)
			_knock(o, true)
			continue
		var big := clampf(float(o["r"]) / 40.0, 1.0, 4.0)
		var out := ((o["p"] as Vector2) - mid).normalized()
		if out == Vector2.ZERO:
			out = Vector2.from_angle(luck.randf() * TAU)
		o["state"] = 1
		_astray(o)
		o["z"] = maxf(1.0, float(o["z"]))
		o["v"] = (out * luck.randf_range(30.0, 110.0) + go * speed * luck.randf_range(0.1, 0.35)) / sqrt(big)
		o["vz"] = luck.randf_range(10.0, 70.0) / big
		o["spin"] = luck.randf_range(0.6, 2.6) * (1.0 if luck.randf() < 0.5 else -1.0) / big
		var sp: Array = land.head["sprites"][o["name"]]
		if o["mat"] != "snow" and float(sp[4]) > float(sp[3]) * 1.2:
			o["tip"] = 0.0  # (something tall, a plank, the ladder, the man: it tips over as it falls, _process)
		if o["mat"] == "person":
			say("oof", o["p"], 0.0, true)
	_knock(hit)


## What the loose things in the village sound like when knocked (drift.gd HIT).
const KNOCK := {"pot": "plastic", "crate": "crate", "barrel": "wood", "hay": "hay", "can": "metal", "snowman": "snow", "heap": "snow", "stake": "wood", "case": "case", "skis": "wood"}


## Something knocked for the first time: from now on it is moved and drawn every frame, no longer in its square.
func _astray(o: Dictionary) -> void:
	if not o.has("astray"):
		o["astray"] = true
		astray.append(o)
		_dirty(o)


func _knock(o: Dictionary, burst := false) -> void:
	var go := Vector2.from_angle(vdir) * speed
	if speed < 40.0 and not burst:
		return
	_dirty(o)
	var heavy := clampf(float(o.get("r", 10.0)) / 40.0, 1.0, 4.0)  # (the giant snowman's bottom hardly moves)
	if o["name"] in SNOW or burst or o.get("mat", "") == "snow" and float(o["r"]) < 20.0:  # (clods and loads of snow burst)
		o["state"] = 3
		for k in 26:
			_bit(o["p"], luck.randf_range(4.0, 34.0), go * luck.randf_range(0.2, 0.95) + Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(10.0, 110.0), luck.randf_range(40.0, 190.0), luck.randf_range(2.5, 7.5), Color(1, 1, 1, 0.95), luck.randf_range(0.5, 1.1))
	else:
		o["state"] = 1
		_astray(o)
		o["z"] = maxf(1.0, o["z"])
		var off := ((o["p"] as Vector2) - pos).normalized()
		o["v"] = (go * luck.randf_range(0.75, 1.0) + off * speed * 0.3) / heavy
		o["vz"] = luck.randf_range(90.0, 170.0) * clampf(speed / 300.0, 0.4, 1.2) / (heavy * heavy)
		o["spin"] = luck.randf_range(4.0, 11.0) * (1.0 if luck.randf() < 0.5 else -1.0) / (heavy * heavy)
	speed *= 0.975 if heavy < 1.5 else 0.8
	if heavy >= 1.5:
		jolt_t = clock
		jolt_k = 0.5
	if clock - float(o.get("said", -9.0)) > 0.3:
		o["said"] = clock
		hit_sound(o.get("mat", KNOCK.get(o["name"], "wood")), o["p"], clampf(speed / 500.0 * heavy, 0.2, 1.0))
		if o.get("mat", "") == "person":
			say("oof", o["p"], 0.0, true)
		Game.vibrate(10 if heavy < 1.5 else 40)


# ---------------------------------------------------------------- the lap: as city_map.gd has it, with a line that lies any way

func _stand_back() -> float:
	return 30.0  # (clear of the posts the flags hang from)


func _gates(was: Vector2, delta: float) -> void:
	if race != null and race.phase != "race" or over_t >= 0.0:
		return
	var n := city.way.size()
	var line: Vector2 = city.way[0]
	var d := city._dir(0)
	var ahead := (pos - line).dot(d)
	var over := (was - line).dot(d) < 0.0 and ahead >= 0.0 and absf((pos - line).cross(d)) < City.ROAD + 14.0
	if race != null and not lap_on and ahead >= 0.0:  # (or knocked over it, between two frames)
		over = true
	if over:
		if lap_on and at_i <= n - 60 and at_i > n / 2:
			if race != null:
				race.cut()
				return
			_cut(n - 1)
		if lap_on and at_i > n - 60:
			_passed()
		elif race == null or not lap_on:  # (in a race, turning back over the line doesn't start the laps again)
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
	if run_t > 400.0 and race == null:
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
	if not cells_drawn:
		cells_drawn = true
		for k in cell_nodes:
			(cell_nodes[k] as Node2D).queue_redraw()
	if state != "ready" or ready_t > 0.0:
		land.show_at(cam.get_screen_center_position() if cam.is_current() else pos)  # (built ahead, hidden: its camera is not the screen's yet, main.gd prepare)
	stand_mat.set_shader_parameter("open", open)
	stand_mat.set_shader_parameter("car_at", pos)
	for o: Dictionary in astray:  # (only what has been knocked moves: not the thousands standing)
		if int(o["state"]) == 1:
			_fly(o, delta)
		if o.has("tip") and float(o["tip"]) < 1.0 and int(o["state"]) != 4:
			o["tip"] = minf(1.0, float(o["tip"]) + delta * 1.4 * (1.0 + float(o["tip"]) * 2.0))  # (slow at first, then quicker)
	_scare(delta)
	_graze(delta)
	_spray(delta)
	_train_sound()
	if on != was_on:  # into a puddle or slush: a splash
		if on in [1, 3] and state == "play" and speed > 110.0 and clock - splash_t > 0.6:
			splash_t = clock
			_play("splash", lerpf(-12.0, -4.0, clampf(speed / 450.0, 0.0, 1.0)), 1.0)
		was_on = on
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
	_draw_again()


## Speed switch (docs/perf-60fps-plan.md): the people, cows, logs and smoke are drawn again every other frame, those behind the car
## and those in front of it in turn (as the crowds of the other maps: they move with the page every frame all the same). What is
## quick (the train, the skiers, snow thrown up) or has just been hit is drawn every frame. False: all of it every frame.
const LIFE_HALF := true
var life_turn := false
var life_as := 0  # what stood, lay or flew when they were last drawn


func _draw_again() -> void:
	fore.queue_redraw()
	var as_now := astray.size()
	var falls := false
	for o: Dictionary in astray:
		as_now = (as_now * 5 + int(o["state"])) & 0xffffffffff
		falls = falls or o.has("tip") and float(o["tip"]) < 1.0
	for w: Dictionary in wholes.values():
		as_now = (as_now * 2 + int(_behind(w["p"]))) & 0xffffffffff
	life_turn = not life_turn
	var both := not LIFE_HALF or state != "play" or falls or as_now != life_as or not bits.is_empty() or _quick_seen()
	life_as = as_now
	if both or life_turn:
		under.queue_redraw()
	if both or not life_turn:
		above.queue_redraw()


## Whether the train or the skiers may be on the screen.
func _quick_seen() -> bool:
	if not run.is_empty() and _seen(land.at(200.0, 306.0), 1300.0):
		return true
	var v: Array = land.head["via"]
	var long: float = v[2]
	var head_ := fposmod(clock, TRAIN_EVERY) * TRAIN_FAST - 20.0
	if head_ - 5 * 11.35 > long + 8.0:
		return false
	var s := head_ - 2.5 * 11.35
	if int(clock / TRAIN_EVERY) % 2 == 1:
		s = long - s
	return _seen(land.at(float(v[0][0]) + float(v[1][0]) * s, float(v[0][1]) + float(v[1][1]) * s, float(v[4])), 1600.0)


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
		if float(o["vz"]) < -120.0 and o.get("mat", "") == "snow":  # (a big ball of snow lands: snow flies)
			for k in int(clampf(float(o["r"]) / 8.0, 4.0, 22.0)):
				_bit(p + Vector2.from_angle(luck.randf() * TAU) * float(o["r"]) * luck.randf_range(0.3, 0.9), luck.randf_range(2.0, 10.0), Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(30.0, 140.0), luck.randf_range(60.0, 180.0), luck.randf_range(3.0, 8.0), Color(1, 1, 1, 0.95), luck.randf_range(0.5, 1.0))
			if _seen(p):
				hit_sound("snow", p, clampf(-float(o["vz"]) / 500.0, 0.3, 1.0))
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
			if float(f["fear"]) < 0.5 and speed > 150.0 and clock - float(f.get("said", -99.0)) > 10.0:
				f["said"] = clock  # (once: pushed along beside the car they called out again and again)
				say("whoa", p)  # (jumping out of the way)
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
		# one of them lows as the car goes by (one at a time, each not again for a while)
		if state == "play" and clock - moo_t > 2.5 and clock - float(c.get("mooed", -99.0)) > 12.0:
			var at := land.at(p.x, p.y)
			if at.distance_to(pos) < 520.0 and luck.randf() < delta * 2.0:
				moo_t = clock
				c["mooed"] = clock
				_play_at("moo", at, 2.0, luck.randf_range(0.92, 1.05), false)
		if float(c["rest"]) > 0.0:
			c["rest"] = float(c["rest"]) - delta
			c["go"] = 0.0
			if float(c["rest"]) <= 0.0:
				if luck.randf() < 0.3:
					_play_at("moo", land.at(p.x, p.y), -1.0, luck.randf_range(0.92, 1.05), false)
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
	if spray_t < 0.028 or state != "play":
		return
	if race != null and bits.size() < 80:  # (the rivals', while there is room for it)
		for one in race.rivals:
			var at_: Rival.Driver = one.rival.at
			if one.rival.visible and at_.speed > 130.0 and at_.pos.distance_squared_to(pos) < 640000.0:
				_throw_up(at_, land.kinds[posmod(at_.k, land.kinds.size())])
	spray_t = 0.0
	if speed < 130.0:
		return
	_throw_up(self, on)


## What a car's back wheels throw up off this ground (`c`: the player's, or a rival's driver: the same names).
func _throw_up(c: Variant, k: int) -> void:
	if k < 0:
		if land.lies(c.pos) != 1:
			return
		k = 2
	var hard: float = clampf(c.slip * 1.6, 0.0, 1.0) * clampf(c.speed / 350.0, 0.3, 1.0)
	if k == 0 or (hard < 0.2 and k != 3):
		return
	var back := -Vector2.from_angle(c.heading)
	for e: float in [-1.0, 1.0]:
		if luck.randf() < 0.35 + hard * 0.65:
			var p: Vector2 = c.pos + back * float(c.hd["CAR_LEN"]) * 0.36 + back.orthogonal() * e * float(c.hd["CAR_R"]) * 0.7
			_bit(p, 2.0, Vector2.from_angle(c.vdir) * c.speed * 0.35 + back * luck.randf_range(30.0, 130.0) + back.orthogonal() * e * luck.randf_range(0.0, 80.0), luck.randf_range(30.0, 60.0 + 120.0 * hard), luck.randf_range(1.6, 3.0 + 2.6 * hard) * (0.7 if k == 1 else 1.0), SPRAY[k], luck.randf_range(0.3, 0.65))


# ---------------------------------------------------------------- drawing it

## One of the sheets' pictures, its foot at p of the page, `up` page px higher.
func _pic(n: Node2D, name_: String, p: Vector2, up := 0.0, ang := 0.0, tint := Color.WHITE, size := 1.0, mid := -1.0, flat := 0.0) -> void:
	var e: Array = land.spots[name_]
	var s := land.px / float(land.head["texel"]) * size
	n.draw_set_transform(p + Vector2(0.0, -up).rotated(YAW), YAW + ang, Vector2(s, s * (1.0 - 0.62 * flat)))  # (flat: lying down, seen from above)
	var foot: Vector2 = e[2]
	var wide: Vector2 = (e[1] as Rect2).size
	if mid >= 0.0:
		foot = foot.lerp(wide * 0.5, mid)
	elif ang != 0.0:  # (it turns about its middle)
		foot = wide * 0.5
	n.draw_texture_rect_region(e[0], Rect2(-foot, wide), e[1], tint)


## A round dot (one small picture: drawing a circle as a many-sided shape costs the phone far more).
func _dot(n: Node2D, c: Vector2, r: float, col: Color) -> void:
	n.draw_texture_rect_region(land.sheet["a"], Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), land.disc_at, col)


func _shade(n: Node2D, p: Vector2, r: float, a := 0.2) -> void:
	n.draw_set_transform(p + Vector2(r * 0.35, -r * 0.2).rotated(YAW), YAW, Vector2(1.0, 0.6))
	_dot(n, Vector2.ZERO, r, Color(0.3, 0.33, 0.55, a))


## Whether something at p (its foot), so big (far: 760 for something of a car's size, more for bigger), can show on the screen
## however far the camera is drawn back: so nothing comes or goes where it is seen.
func _seen(p: Vector2, far := 760.0) -> bool:
	var half := view / cam.zoom * 0.5
	var d := (p - cam.get_screen_center_position()).rotated(-cam_rot)
	var pad := far - 600.0
	return absf(d.x) < half.x + pad and d.y > -half.y - pad and d.y < half.y + pad + 180.0  # (+: what stands below the foot of the screen reaches up into it)


## Whether p is further up the screen than the car.
func _behind(p: Vector2) -> bool:
	return (p - pos).rotated(-YAW).y < 0.0


func _draw_under(n: Node2D) -> void:
	if land.sheet.is_empty():
		return
	for e in logs:  # down the river, and under the bridges
		var at_: float = fposmod(float(e[0]) + clock * 3.4, river_long)
		if river_sum.size() != river.size():  # (how far down the river each of its points is)
			river_sum = PackedFloat32Array([0.0])
			for k in river.size() - 1:
				river_sum.append(river_sum[k] + river[k].distance_to(river[k + 1]))
		var from := maxi(0, river_sum.bsearch(at_) - 1)
		var left := at_ - river_sum[from]
		for k in range(from, river.size() - 1):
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
	_draw_many(n, _in_view(func(o: Dictionary) -> bool: return int(o["state"]) == 2 or o.has("whole") and int(o["state"]) == 0 and _behind(o["p"])))  # (standing things: drawn in their squares)
	for c in cows:
		_draw_cow(n, c)
	_draw_folk(n, true)
	n.draw_set_transform(Vector2.ZERO)


## The loose things to draw that are in sight, the furthest up the screen first (so that a piece of the snowman lying in front
## of another is drawn over it). There are thousands: only those in the squares round the screen are looked at.
func _in_view(want: Callable) -> Array:
	var frame := Engine.get_process_frames()
	if frame != seen_frame:  # (once a frame, for both layers)
		seen_frame = frame
		seen_now.clear()
		_fill_cells()
		var c0 := Vector2i(((pos - Vector2.ONE * NEAR_CAR) / CELL).floor())
		var c1 := Vector2i(((pos + Vector2.ONE * NEAR_CAR) / CELL).floor())
		for i in range(c0.x, c1.x + 1):
			for j in range(c0.y, c1.y + 1):
				for o: Dictionary in cells.get(Vector2i(i, j), []):
					if not o.has("astray") and not o.has("whole") and (o["p"] as Vector2).distance_squared_to(pos) < NEAR_CAR * NEAR_CAR:
						seen_now.append(o)
		for w: Dictionary in wholes.values():
			if _seen(w["p"], w.get("far", 760.0)):
				seen_now.append(w)
		var at_ := cam.get_screen_center_position()
		var half := view / cam.zoom * 0.5 + Vector2.ONE * (CELL * 0.71 + 160.0)  # (a square's half diagonal, and what stands in it reaching up)
		for k: Vector2i in cell_nodes:  # (the squares off the screen are not drawn at all)
			var d := (Vector2(k) * CELL + Vector2.ONE * CELL * 0.5 - at_).rotated(-cam_rot)
			(cell_nodes[k] as Node2D).visible = absf(d.x) < half.x and absf(d.y) < half.y
		for o: Dictionary in astray:
			if _seen(o["p"], o.get("far", 760.0)):
				o["sy"] = (o["p"] as Vector2).rotated(-YAW).y
				seen_now.append(o)
		seen_now.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["sy"]) < float(b["sy"]))
	return seen_now.filter(want)


## Loose things: all their shadows first (one picture, drawn together), then the things.
func _draw_many(n: Node2D, list: Array, standing_shade := true) -> void:
	n.draw_set_transform(Vector2.ZERO, YAW, Vector2(1.0, 0.6))
	for o: Dictionary in list:
		if o.has("whole") or not standing_shade and int(o["state"]) == 0:
			continue
		var r := clampf(float(o["r"]) * 0.8, 6.0, 150.0) if o.has("z0") else 11.0
		var a := 0.2 - 0.12 * clampf(float(o["z"]) / 60.0, 0.0, 1.0)
		var at_ := ((o["p"] as Vector2) + Vector2(r * 0.35, -r * 0.2).rotated(YAW)).rotated(-YAW) / Vector2(1.0, 0.6)
		n.draw_texture_rect_region(land.sheet["a"], Rect2(at_ - Vector2(r, r) * 1.15, Vector2(r, r) * 2.3), land.blob_at, Color(1, 1, 1, a * 1.15))
	for o: Dictionary in list:
		if not o.has("z0"):
			_pic(n, o["name"], o["p"], float(o["z"]) * 0.75, o["ang"])
		else:
			_pic(n, o["name"], o["p"], float(o["z"]) * 0.75, o["ang"], Color.WHITE, 1.0, clampf(absf(float(o["ang"])) / 1.2, 0.0, 1.0), float(o.get("tip", 0.0)))


func _draw_cow(n: Node2D, c: Dictionary) -> void:
	var m: Vector2 = c["p"]
	var p := land.at(m.x, m.y)
	if not _seen(p):
		return
	var hop := absf(sin(float(c["go"]) * 7.0)) * 13.0 if float(c["rest"]) <= 0.0 else 0.0
	_shade(n, p, 20.0)
	var k := posmod(int(roundf((float(c["way"]) - 0.2) / (TAU / 8.0))), 8)
	_pic(n, "cow%d%d" % [int(c["coat"]), k], p, hop)


var folk_seen: Array = []
var folk_frame := -1


func _draw_folk(n: Node2D, back: bool) -> void:
	var fr := Engine.get_process_frames()
	if fr != folk_frame:  # (who is on the screen: looked for once a frame, for both layers)
		folk_frame = fr
		folk_seen.clear()
		var half := view / cam.zoom * 0.5  # (as _seen, worked out once for all of them)
		var mid := cam.get_screen_center_position()
		var turn := Transform2D(-cam_rot, Vector2.ZERO)
		for f: Dictionary in folk:
			var d := turn * ((f["p"] as Vector2) - mid)
			if absf(d.x) < half.x + 160.0 and d.y > -half.y - 160.0 and d.y < half.y + 340.0:
				if not f.has("nm"):
					f["nm"] = ["man0%d" % int(f["coat"]), "man1%d" % int(f["coat"]), "man2%d" % int(f["coat"])]
				folk_seen.append(f)
			else:
				f.erase("back")
				f.erase("fore")
	for f: Dictionary in folk_seen:
		var p: Vector2 = f["p"]
		var mine: bool = _behind(p) == back or LIFE_HALF and not f.get("fore" if back else "back", false)  # (the car passes: by both layers until the
		f["back" if back else "fore"] = mine  # other one has them, as they are drawn in turn)
		if not mine:
			continue
		var near := p.distance_to(pos) < 210.0 or float(f["fear"]) > 0.0
		var pose := 2 if near else int(f["pose"])
		var hop := 0.0
		if pose == 2:
			hop = absf(sin(clock * 6.5 + float(f["odd"]))) * 7.0
		elif pose == 1:
			hop = maxf(0.0, sin(clock * 4.0 + float(f["odd"]))) * 2.5
		_shade(n, p, 6.5)
		_pic(n, f["nm"][pose], p, hop)


func _draw_fore(n: Node2D) -> void:
	if land.sheet.is_empty():
		return
	_draw_many(n, _in_view(func(o: Dictionary) -> bool: return not o.has("whole") and (int(o["state"]) == 1 or int(o["state"]) == 0 and not _behind(o["p"]))), false)  # (standing ones near the car and in front of it: over it, their shadows already drawn)
	n.draw_set_transform(Vector2.ZERO)


func _draw_above(n: Node2D) -> void:
	if land.sheet.is_empty():
		return
	_draw_many(n, _in_view(func(o: Dictionary) -> bool: return o.has("whole") and int(o["state"]) == 0 and not _behind(o["p"])))  # (the giant snowman: seen through)
	_draw_folk(n, false)
	_draw_skiers(n)
	var wheel := land.at(210.8, 115.4, -1.0)
	if _seen(wheel):
		_pic(n, "wheel%d" % (int(clock * 9.0) % 4), wheel)
		for k in 14:  # what it throws up
			var f := fposmod(clock * 1.6 + k * 0.137, 1.0)
			var q := land.at(210.8 + sin(k * 2.4) * 3.0, 114.2, 0.4 + 3.2 * f * (1.0 - f) * (1.0 + 0.5 * sin(k * 5.1)))
			n.draw_set_transform(q, YAW)
			_dot(n, Vector2.ZERO, 3.4 - f * 1.6, Color(0.97, 0.99, 1.0, 0.85 * (1.0 - f * 0.6)))
	for b in bits:
		n.draw_set_transform((b[0] as Vector2) + Vector2(0.0, -float(b[1]) * 0.75).rotated(YAW), YAW)
		var col: Color = b[5]
		col.a *= 1.0 - smoothstep(0.6, 1.0, float(b[6]) / float(b[7]))
		_dot(n, Vector2.ZERO, float(b[4]) + 0.9, Color(0.42, 0.47, 0.66, col.a * 0.5))
		_dot(n, Vector2.ZERO, b[4], col)
	_draw_cable(n)
	_draw_train(n)
	var half := view / cam.zoom * 0.5  # (as _seen, worked out once for all the chimneys)
	var mid := cam.get_screen_center_position()
	var turn := Transform2D(-cam_rot, Vector2.ZERO)
	for k in puffs.size():  # smoke from the chimneys
		var d := turn * (puffs[k] - mid)
		if absf(d.x) >= half.x + 300.0 or d.y <= -half.y - 300.0 or d.y >= half.y + 480.0:
			continue
		for j in 4:
			var f := fposmod(clock * 0.2 + j * 0.25 + k * 0.37, 1.0)
			n.draw_set_transform(puffs[k] + Vector2(f * f * 26.0 + sin(f * 6.0 + k) * 3.0, -f * 52.0).rotated(YAW), YAW)
			var a := smoothstep(0.0, 0.15, f) * (1.0 - smoothstep(0.45, 1.0, f))
			_dot(n, Vector2.ZERO, 5.5 + f * 12.0, Color(0.5, 0.53, 0.64, 0.2 * a))
			_dot(n, Vector2(-1.0, -1.5), 4.0 + f * 10.5, Color(1, 1, 1, 0.62 * a))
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
					_dot(n, Vector2.ZERO, 5.0 - k * 0.35, Color(0.96, 0.99, 1.0, 0.85))
			continue
		var gone := t - (-1.5 + sqrt(2.25 + 8.8 * (240.0 - reach))) / 4.4
		if gone > 1.5:
			continue
		for k in 20:
			var a := k * 2.4
			var r := gone * (1.2 + 1.4 * fposmod(k * 0.618, 1.0))
			var up := maxf(0.0, (3.2 + 2.6 * fposmod(k * 0.38, 1.0)) * gone - 4.6 * gone * gone)
			n.draw_set_transform(land.at(reach + cos(a) * r, lane + sin(a) * r * 0.7, up), YAW)
			_dot(n, Vector2.ZERO, 5.5 * (1.0 - gone * 0.55), Color(0.95, 0.99, 1.0, 1.0 - gone / 1.5))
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


## Snow and slush under the car (and the snow beside the road), as a sound.
func _surface() -> String:
	if state != "play" or speed < 60.0 or airborne:
		return ""
	var k := on if on >= 0 else (2 if land.lies(pos) == 1 else -1)
	return "snow" if k in [2, 3] else ""


## The train's sound follows its middle carriage over the viaduct; it sounds its horn once on the way.
func _train_sound() -> void:
	if land.head.is_empty() or not land.head.has("via"):
		return
	var v: Array = land.head["via"]
	var long: float = v[2]
	var way := 1.0 if int(clock / TRAIN_EVERY) % 2 == 0 else -1.0
	var s := clampf(fposmod(clock, TRAIN_EVERY) * TRAIN_FAST - 20.0 - 2.5 * 11.35, 0.0, long)
	if way < 0.0:
		s = long - s
	if train_snd == null:
		train_snd = AudioStreamPlayer2D.new()
		train_snd.stream = snd["train"][0]
		train_snd.max_distance = 2400.0
		train_snd.attenuation = 1.2
		train_snd.panning_strength = 0.6
		world.add_child(train_snd)
	train_snd.position = land.at(float(v[0][0]) + float(v[1][0]) * s, float(v[0][1]) + float(v[1][1]) * s, float(v[4]))
	var n_ := int(clock / TRAIN_EVERY)
	if n_ != train_n:
		train_n = n_
		if Game.sound_on and state != "home":
			train_snd.volume_db = -4.0
			train_snd.play()
	if not Game.sound_on:
		train_snd.stop()
	if horn_n != n_ and fposmod(clock, TRAIN_EVERY) * TRAIN_FAST > long * 0.25 and train_snd.playing:
		horn_n = n_
		_play_at("train_horn", train_snd.position, -2.0, 1.0, false)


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
