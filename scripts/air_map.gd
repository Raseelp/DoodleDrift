extends "res://scripts/mall_map.gd"
## The airport: one lap through it (air_land.gd), while planes come in to land on the other runway, low over the road at its end.
## It is drawn with a blue pen, a red one and a yellow marker, so every colour of what stands is brought to one of the three.

const Air = preload("res://scripts/air_land.gd")
const Planes = preload("res://scripts/air_kit.gd")
const PENS := """
vec3 pens(vec3 c) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float red = smoothstep(0.24, 0.36, c.r - max(c.g, c.b));
	float yellow = smoothstep(0.34, 0.46, min(c.r, c.g) - c.b) * (1.0 - red);
	vec3 blue = mix(vec3(0.15, 0.27, 0.64), vec3(0.975, 0.98, 0.99), smoothstep(0.12, 0.93, l));
	return mix(mix(blue, vec3(1.0, 0.83, 0.16), yellow), mix(vec3(0.72, 0.1, 0.12), vec3(0.95, 0.42, 0.38), smoothstep(0.2, 0.65, l)), red);
}
"""
const GLIDE := 0.075  # how steeply they come down (really 0.052)
const EVERY := 22.0  # s between two
const FAST := 430.0
const SLOW := 85.0  # and so fast along the taxiway
const DOWN := 12.0  # s from where it begins (far outside what can be seen) until it touches
const OFF := -667.0  # where it turns off the runway,
const BEND := 172.5  # how wide it turns,
const WAITS := -60.0  # and how far along the taxiway it goes before it waits
const UNSEEN := 1700.0

var flyers: Array = []  # the kinds that land, one after another: {mat, shade, nodes (the same plane drawn for five ways it heads: what hides what differs), t (s since it began, below 0: not there), gone (how far it has come on the ground), at}
var fly_n := 0  # whose turn it is
var fly_t := EVERY - 1.0
var hop: Node2D  # a helicopter that comes over now and then, straight across
var hop_mat: ShaderMaterial
var hop_shade: Node2D
var hop_rotor: Node2D
var hop_t := -14.0  # s until (below 0) and since it set off
var hop_from := Vector2.ZERO
const HOP_WAY := 2.65  # which way it flies
const HOP_FAST := 330.0
const HOP_H := 225.0
const HOP_LONG := 150.0


func _place() -> City:
	return Air.new(self)


func _lines() -> String:
	return "airport"


func _gold() -> float:
	return 88.0


## Where people walk: along the front, and over the road at the crossings.
func _walks() -> Array:
	return [[Vector2(760, 2470), Vector2(1900, 2470)], [Vector2(1100, 2500), Vector2(1100, 2930)], [Vector2(1900, 2500), Vector2(1900, 2930)], [Vector2(3200, 2520), Vector2(2000, 2520)], [Vector2(3080, 3050), Vector2(3600, 3050)],
		[Vector2(4300, 3210), Vector2(4700, 3210)], [Vector2(5446, 1720), Vector2(5446, 2500)], [Vector2(800, 3010), Vector2(2560, 3010)]]


func _roofed() -> Rect2:
	return Rect2()


func _fountain() -> Vector2:
	return Vector2(1e6, 1e6)


func _pale() -> float:
	return 0.04


func _hint() -> String:
	return "Follow the road round the airport."


func _inked(code: String) -> String:
	code = code.replace("vec3(0.15, 0.15, 0.19)", "vec3(0.1, 0.17, 0.47)").replace("void vertex() {", PENS + "void vertex() {")
	assert(code.contains("	vec4 c = COLOR;"))
	return code.replace("	vec4 c = COLOR;", "	vec4 c = vec4(pic > 3.5 && pic < 4.5 && max(COLOR.r, COLOR.g) < 0.3 ? vec3(0.1, 0.17, 0.47) : pens(COLOR.rgb), COLOR.a);")


var roller: Node2D  # one on its way to the runway
var roller_shade: Polygon2D
var roll_x := 900.0


func _amb_name() -> String:
	return "airport"


func _ready() -> void:
	super._ready()
	save_as = "airport4"
	roller = Node2D.new()
	world.add_child(roller)
	world.move_child(roller, towers.layer.get_index())
	var own := Ink.new(depth, {}, RandomNumberGenerator.new())
	Planes.plane(own, Vector2.ZERO, 0.0, 320.0, {"tail": Color(0.2, 0.32, 0.7)})
	own.build(roller, towers.mat)
	roller_shade = Polygon2D.new()
	roller_shade.polygon = Planes.flat(Vector2.ZERO, 0.0, 320.0)
	roller_shade.color = Color(0.1, 0.17, 0.45, 0.2)
	world.add_child(roller_shade)
	world.move_child(roller_shade, life.get_index())
	for k in 3:  # an everyday jet, a big one with four engines, a propeller plane
		var mat: ShaderMaterial = towers.mat.duplicate()
		if k == 0:
			mat.shader = Shader.new()
			mat.shader.code = towers.mat.shader.code.replace("void vertex() {", "uniform float lift = 0.0;\nvoid vertex() {").replace("seen(w, CUSTOM0.x)", "seen(w, CUSTOM0.x + lift)").replace("open * 0.86", "open * 0.0")
		else:
			mat.shader = flyers[0]["mat"].shader
		depth.mats.append(mat)
		var l: float = [430.0, 540.0, 310.0][k]
		var nodes: Array = []
		for w in 5:
			var ang := PI - w * PI * 0.25
			var node := Node2D.new()
			world.add_child(node)
			world.move_child(node, towers.layer.get_index() + 1)
			var pen := Ink.new(depth, {}, RandomNumberGenerator.new())
			pen.r.seed = 7 + k
			if k == 2:
				Planes.prop_liner(pen, Vector2.ZERO, ang, l, Air.JET)
			else:
				Planes.plane(pen, Vector2.ZERO, ang, l, {"tail": Air.JET2} if k == 0 else {"tail": Air.JET, "four": true})
			pen.build(node, mat)
			node.visible = false
			nodes.append(node)
		var shade := Polygon2D.new()
		shade.polygon = Planes.flat(Vector2.ZERO, 0.0, l)
		shade.color = Color(0.1, 0.17, 0.45, 0.2)
		world.add_child(shade)
		world.move_child(shade, towers.layer.get_index())
		shade.visible = false
		flyers.append({"mat": mat, "shade": shade, "nodes": nodes, "t": -1.0, "gone": 0.0, "at": Vector2.ZERO, "low": false})
	hop_mat = flyers[0]["mat"].duplicate()
	depth.mats.append(hop_mat)
	_make_hop()
	var dot := Ink.new(depth, {}, RandomNumberGenerator.new())  # (too small to see: its shader is built now, not as the first one lands)
	dot.quad([Vector2.ZERO, Vector2(0.01, 0), Vector2(0.01, 0.01), Vector2(0, 0.01)], [0.0, 0.0, 0.0, 0.0], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Ink.PLAIN, Color.WHITE, [0.0, 0.0, 0.0, 0.0])
	var first := Node2D.new()
	first.position = pos
	world.add_child(first)
	dot.build(first, flyers[0]["mat"])
	get_tree().create_timer(1.5).timeout.connect(first.queue_free)
	_fly_in(0.0)


## One after another they come in from far outside: down the glide path, along the runway slower and slower, off it at its end and
## round onto the taxiway, where each waits. It is taken away once you can't see it, and only then can it land again.
## A plane coming in is heard from where it is: its engines as it comes down, the tyres touching, then it slowing on the runway.
func _plane_sound(f: Dictionary, t: float, delta: float) -> void:
	if not f.has("snd"):  # (two players: coming down, and on the runway, so the one fades out as the other comes in)
		var two: Array = []
		for k in 2:
			var q := AudioStreamPlayer2D.new()
			q.max_distance = 3200.0
			q.attenuation = 1.1
			q.panning_strength = 0.6
			world.add_child(q)
			two.append(q)
		f["snd"] = two
	var air: AudioStreamPlayer2D = f["snd"][0]
	var ground: AudioStreamPlayer2D = f["snd"][1]
	air.position = f["at"]
	ground.position = f["at"]
	if not Game.sound_on or not snd.has("plane_land") or not snd.has("plane_slow"):
		air.stop()
		ground.stop()
		return
	var was := t - delta
	if was < -6.5 and t >= -6.5:
		air.stream = snd["plane_land"][0]
		air.volume_db = -2.0
		air.play()
	elif was < 0.0 and t >= 0.0:
		_play_at("runway", f["at"], -2.0, 1.0)
		ground.stream = snd["plane_slow"][0]
		ground.volume_db = -5.0
		ground.play()


func _fly_in(delta: float) -> void:
	fly_t += delta
	if fly_t >= EVERY and float(flyers[fly_n]["t"]) < 0.0 and _clear_to_land():
		fly_t = 0.0
		flyers[fly_n]["t"] = 0.0
		flyers[fly_n]["gone"] = 0.0
		fly_n = (fly_n + 1) % flyers.size()
	for k in flyers.size():
		var f: Dictionary = flyers[k]
		if float(f["t"]) < 0.0:
			continue
		f["t"] = float(f["t"]) + delta
		var t := float(f["t"]) - DOWN
		var p := Vector2(Air.TOUCH - FAST * t, Air.NORTH)
		var ang := PI
		var h := maxf(0.0, -t) * FAST * GLIDE
		var roll := Air.TOUCH - OFF
		var brake := (FAST * FAST - SLOW * SLOW) / (2.0 * roll)
		var long := (FAST - SLOW) / brake  # (s along the runway)
		if t > 0.0 and t < long:
			p.x += brake * t * t * 0.5
		elif t >= long:
			var before: float = INF  # (it stops behind one that is still waiting there)
			for other: Dictionary in flyers:
				if other != f and float(other["t"]) > DOWN + long and float(other["gone"]) > float(f["gone"]):
					before = minf(before, float(other["gone"]) - 620.0)
			var most := PI * BEND + WAITS - OFF
			var left := maxf(0.0, minf(most, before) - float(f["gone"]))
			f["gone"] = float(f["gone"]) + minf(left, SLOW * smoothstep(-20.0, 130.0, left) * delta)
			var gone := float(f["gone"])
			var a := minf(PI, gone / BEND)
			p = Vector2(OFF - sin(a) * BEND + maxf(0.0, gone - PI * BEND), Air.NORTH + BEND - cos(a) * BEND)
			ang = PI - a
		f["at"] = p
		_plane_sound(f, t, delta)
		if t > long and gone_by(p) and float(f["gone"]) > 60.0:
			f["t"] = -1.0
		if f["low"] != (t > 0.0):  # (in the air it is over everything, on the ground it stands among the rest)
			f["low"] = t > 0.0
			for n: Node2D in f["nodes"]:
				var l: int = towers.layer.get_index()
				world.move_child(n, l if f["low"] or n.get_index() < l else l + 1)  # (what it leaves from under the layer moves that down by one)
		f["mat"].set_shader_parameter("lift", h)
		var there := float(f["t"]) >= 0.0 and pos.distance_to(p) < 2600.0
		var w := clampi(roundi((PI - ang) / (PI * 0.25)), 0, 4)
		for q in 5:
			var n: Node2D = f["nodes"][q]
			n.visible = there and q == w
			n.position = p
			n.rotation = ang - (PI - q * PI * 0.25)
		var shade: Polygon2D = f["shade"]
		shade.visible = there
		shade.position = p + Ink.SUN * (h + 14.0)
		shade.rotation = ang


## Their wings would touch if one rolled past another that waits: the next comes once the last is gone, or is sure to be in time.
func _clear_to_land() -> bool:
	var there := flyers.filter(func(f: Dictionary) -> bool: return float(f["t"]) >= 0.0).size()
	return there == 0 or there == 1 and pos.distance_to(Vector2(OFF, Air.NORTH)) > 4000.0


func gone_by(p: Vector2) -> bool:
	return p.distance_to(pos) > UNSEEN and p.distance_to(cam.position) > UNSEEN


func _make_hop() -> void:
	hop = Node2D.new()
	world.add_child(hop)
	world.move_child(hop, towers.layer.get_index() + 1)
	var pen := Ink.new(depth, {}, RandomNumberGenerator.new())
	Planes.copter(pen, Vector2.ZERO, HOP_WAY, HOP_LONG, Air.JET2)
	pen.build(hop, hop_mat)
	hop_rotor = Node2D.new()
	hop_rotor.position = Vector2.from_angle(HOP_WAY) * HOP_LONG * 0.08
	hop.add_child(hop_rotor)
	var turning := Ink.new(depth, {}, RandomNumberGenerator.new())
	Planes.rotor(turning, HOP_LONG * 0.375, HOP_LONG * 0.56, 4, Air.BLUE_PEN)
	turning.build(hop_rotor, hop_mat)
	hop_mat.set_shader_parameter("lift", HOP_H)
	hop_shade = Node2D.new()
	world.add_child(hop_shade)
	world.move_child(hop_shade, towers.layer.get_index())
	for p: PackedVector2Array in [Ink._ob(Vector2.from_angle(HOP_WAY) * 8.0, Vector2.from_angle(HOP_WAY), HOP_LONG * 0.28, HOP_LONG * 0.11), Ink._ob(Vector2.from_angle(HOP_WAY) * HOP_LONG * -0.4, Vector2.from_angle(HOP_WAY), HOP_LONG * 0.2, HOP_LONG * 0.025)]:
		var part := Polygon2D.new()
		part.polygon = p
		part.color = Color(0.1, 0.17, 0.45, 0.2)
		hop_shade.add_child(part)
	hop.visible = false
	hop_shade.visible = false


## A helicopter crosses near you every half minute or so, high over everything; it is seen through where it would hide your car.
func _hop_over(delta: float) -> void:
	hop_t += delta
	if hop_t < 0.0:
		return
	var way := Vector2.from_angle(HOP_WAY)
	if not hop.visible:
		hop.visible = true
		hop_shade.visible = true
		hop_from = pos - way * 1900.0 + way.orthogonal() * randf_range(-420.0, 420.0)
	hop.position = hop_from + way * HOP_FAST * hop_t
	hop_shade.position = hop.position + Ink.SUN * HOP_H * 0.9
	hop_rotor.rotation += 17.0 * delta
	var off: float = depth.seen(hop.position, HOP_H).distance_to(depth.seen(pos, 0.0))
	hop.modulate.a = lerpf(0.3, 1.0, smoothstep(70.0, 150.0, off))
	if (hop.position - pos).dot(way) > 1900.0:
		hop.visible = false
		hop_shade.visible = false
		hop_t = -randf_range(18.0, 34.0)


## The other one, rolling east along its taxiway; at the end it begins again, when you can't see it.
func _roll_on(delta: float) -> void:
	roll_x += 74.0 * delta
	if roll_x > 4060.0:
		roll_x = 4060.0
		if pos.distance_to(Vector2(4060, -455)) > 1500.0 and pos.distance_to(Vector2(640, -455)) > 1500.0:
			roll_x = 640.0
	roller.position = Vector2(roll_x, -455.0)
	roller_shade.position = roller.position + Ink.SUN * 18.0
	for n: Node2D in [roller, roller_shade]:
		n.visible = roller.position.distance_to(cam.position) < 1500.0


## A luggage cart goes where its tug went.
func _drive_traffic(delta: float) -> void:
	super._drive_traffic(delta)
	var tug: Dictionary
	var back := 0
	for t: Dictionary in traffic:
		if t["kind"] == "tug":
			tug = t
			back = 0
		elif t["kind"] == "cart":
			back += 1
			t["gone"] = float(tug["gone"]) - back * 37.0
			_go_on(t, 0.0, 1)
			var node: Node2D = t["node"]
			node.position = (t["at"] as Vector2) + (t["off"] as Vector2)
			node.rotation = float(t["ang"]) + float(t["spin"])


func _go_on(t: Dictionary, by: float, n: int) -> void:
	if t["kind"] != "cart" or by == 0.0:  # (a cart has no engine: it is put behind its tug, above)
		super._go_on(t, by, n)


func _held(t: Dictionary) -> bool:
	return false if t["kind"] == "cart" else super._held(t)


## Water from the fire engines, and the smoke it is meant for.
func _draw_moving(n: Node2D, up: Vector2, side: Vector2, near: Vector2) -> void:
	super._draw_moving(n, up, side, near)
	var puffs: Array = []
	var fire: Array = []
	var water := PackedVector2Array()
	for e: Array in city.moving:
		var at: Vector2 = e[1]
		if not e[0] in ["hose", "smoke", "flame"] or at.distance_squared_to(near) > 1000000.0:
			continue
		var p := at + up * float(e[2]) * RISE
		if e[0] == "flame":
			_flame(fire, p, up, side, float(e[3]), at.x)
			continue
		if e[0] == "smoke":
			_plume(puffs, p, up, side)
			continue
		var to: Vector2 = (e[3] as Vector2) + up * 24.0
		for k in 16:
			var f := fposmod(clock * 1.5 + k / 16.0, 1.0)
			var f1 := minf(1.0, f + 0.06)
			for s: float in [-1.0, 0.0, 1.0]:
				var off := side * s * 9.0
				water.append_array([p.lerp(to, f) + off * f + up * 64.0 * f * (1.0 - f), p.lerp(to, f1) + off * f1 + up * 64.0 * f1 * (1.0 - f1)])
	if not fire.is_empty():
		Brush.shapes(n, puffs + fire)
	if water.size() > 1:
		n.draw_multiline(water, Color(0.3, 0.5, 0.95, 0.75), 2.2)


## Tongues of fire that keep rising from the ground and thin out: each is red outside, orange further in, yellow at its heart.
func _flame(into: Array, foot: Vector2, up: Vector2, side: Vector2, big: float, odd: float) -> void:
	for k: float in [34.0, 22.0]:  # its light on what is round it
		_dot(into, foot, k * big, 14, Color(1.0, 0.55, 0.15, 0.13))
	var many := int(7.0 + 8.0 * big)
	var list: Array = []
	for k in many:
		var r := fposmod(k * 0.618 + odd * 0.37, 1.0)
		var f := fposmod(clock * (0.85 + r * 0.5) + k / float(many), 1.0)
		var out := (fposmod(k * 0.382 + odd * 0.11, 1.0) - 0.5) * 2.0
		var at := foot + side * (out * 24.0 * (1.0 - f * 0.55) + sin(clock * 4.3 + k * 1.9 + f * 5.0) * 6.0 * f) * big + up * (f * 62.0 * (1.0 - absf(out) * 0.5) + (1.0 - absf(out)) * 3.0) * big
		list.append([at, sin(PI * minf(1.0, 0.2 + f * 0.8)) * (12.0 - absf(out) * 3.0) * big, sin(clock * 6.1 + k * 2.4) * 0.3 - out * 0.22, f, out])
	for ring: Array in [[1.0, Color(0.86, 0.22, 0.1, 0.8), 1.0], [0.7, Color(0.97, 0.5, 0.12, 0.92), 0.8], [0.4, Color(1.0, 0.86, 0.36, 0.95), 0.52]]:
		for e: Array in list:
			var f: float = e[3]
			if f > float(ring[2]):
				continue  # (high up only the red is left)
			var w: float = float(e[1]) * float(ring[0])
			var at: Vector2 = e[0]
			var tip := at + (up + side * float(e[2])) * w * 2.5
			var col: Color = ring[1]
			col.a *= 1.0 - smoothstep(0.6, 1.0, f)
			into.append([PackedVector2Array([at - up * w, at - up * w * 0.4 + side * w * 0.85, at + up * w * 0.45 + side * w * 0.72, at.lerp(tip, 0.66) + side * w * 0.2, tip, at.lerp(tip, 0.55) - side * w * 0.32, at + up * w * 0.4 - side * w * 0.8, at - up * w * 0.4 - side * w * 0.85]), col])
	for k in int(6.0 * big):  # sparks
		var f := fposmod(clock * 0.7 + k * 0.29, 1.0)
		_dot(into, foot + up * f * 120.0 * big + side * (sin(f * 7.0 + k * 2.0) * 16.0 + (k - 2.5) * 6.0) * big, 1.7 * (1.0 - f * 0.6), 5, Color(1.0, 0.6, 0.15, 1.0 - f))


## Thick smoke: dark where it leaves the fire, wider, paler and blown aside as it climbs, each puff lit from one side.
func _plume(into: Array, foot: Vector2, up: Vector2, side: Vector2) -> void:
	var many := 15
	var step := fposmod(clock * 0.2 * many, 1.0)
	for k in range(many - 1, -1, -1):  # (the highest first: the new ones come up in front of them)
		var f := (k + step) / many
		var id := int(floorf(clock * 0.2 * many)) - k
		var off := sin(id * 2.4) * (5.0 + f * 16.0)
		var at := foot + up * f * 215.0 + side * (off + f * f * 85.0)
		var rad := 11.0 + f * 36.0 + sin(id * 4.1) * 3.0
		var a := smoothstep(0.0, 0.1, f) * (1.0 - smoothstep(0.35, 1.0, f))
		var dark := Color(0.15, 0.16, 0.23).lerp(Color(0.5, 0.53, 0.64), f)
		for part: Array in [[at, rad, Color(dark, 0.66 * a)], [at + up * rad * 0.24 - side * rad * 0.22, rad * 0.62, Color(dark.lightened(0.2), 0.5 * a)]]:
			var puff := PackedVector2Array()
			for j in 20:  # (its edge in round lumps)
				var b := j * TAU / 20.0
				puff.append((part[0] as Vector2) + Vector2.from_angle(b) * float(part[1]) * (0.9 + 0.2 * absf(sin(b * 2.5 + id * 1.7))))
			into.append([puff, part[2]])


func _draw_arrow(n: Node2D) -> void:
	if birds.is_empty():  # (no pigeons here: mall_map.gd draws what moves with them)
		_draw_moving(n, Vector2.UP.rotated(cam_rot), Vector2.RIGHT.rotated(cam_rot), cam.position)
	super._draw_arrow(n)


func _process(delta: float) -> void:
	super._process(delta)
	_fly_in(delta)
	_roll_on(delta)
	_hop_over(delta)
	_air_sounds(delta)


var hop_snd := {}
var roll_snd := {}


## The airport's own sounds, each heard from where it is: the two helicopters on their pads, the one flying over (a little
## higher as it comes, lower as it goes), the plane rolling along the taxiway, and the fire practice with its siren.
func _air_sounds(delta: float) -> void:
	if hop_snd.is_empty():
		# (louder and heard from further than at first: on the phone they were hardly there)
		for l: Dictionary in [loop_at("res://sounds/amb/heli_idle.ogg", Air.PADS[0], 1700.0, 2.0), loop_at("res://sounds/amb/heli_old.ogg", Air.PADS[1], 1700.0, 2.0),
				loop_at("res://sounds/amb/fire.ogg", Air.FIRE, 1900.0, 3.0), loop_at("res://sounds/amb/hose.ogg", Air.FIRE + Vector2(40, 60), 1200.0, 0.0),
				# the two fire engines at the practice, their pumps running (an engine's idle, low)
				loop_at("res://sounds/engines/pickup/idle.wav", Air.FIRE + Vector2(-100, 156), 1100.0, -3.0), loop_at("res://sounds/engines/pickup/idle.wav", Air.FIRE + Vector2(112, -144), 1100.0, -3.0)]:
			if not l.is_empty():
				(l["p"] as AudioStreamPlayer2D).attenuation = 1.0
				if l["p"].stream is AudioStreamWAV:
					l["p"].pitch_scale = 0.72
		# the fire engine's siren, going all the time at the wreck: loud there, fading as you go, gone a good way off
		var siren := loop_at("res://sounds/amb/siren.ogg", Air.FIRE + Vector2(-100, 156), 1500.0, 4.0)
		if not siren.is_empty():
			(siren["p"] as AudioStreamPlayer2D).attenuation = 1.7
		roll_snd = loop_at("res://sounds/amb/taxi.ogg", roller.position, 1300.0, -8.0)
		hop_snd = loop_at("res://sounds/amb/heli_fly.ogg", hop.position, 2100.0, 0.0, 0.0)
		if hop_snd.is_empty():
			hop_snd = {"none": true}
	if hop_snd.has("p"):
		var q: AudioStreamPlayer2D = hop_snd["p"]
		var was := q.position
		q.position = hop.position
		hop_snd["want"] = 1.0 if hop.visible else 0.0
		if delta > 0.0 and hop.visible:  # (Doppler: what comes nearer sounds higher)
			var closing := (pos.distance_to(was) - pos.distance_to(q.position)) / delta
			q.pitch_scale = lerpf(q.pitch_scale, clampf(1.0 + closing / 2400.0, 0.9, 1.1), minf(1.0, delta * 4.0))
	if roll_snd.has("p"):
		(roll_snd["p"] as AudioStreamPlayer2D).position = roller.position
