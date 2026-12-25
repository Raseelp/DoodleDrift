extends Node
## Fire hydrants at the kerb (docs/phase-5-plan.md, part 3). The car breaks one off, water stands up out of the stump and spreads over the
## road. Wet tyres are a gift, to you, the others and the police alike: for a while the tail swings out more easily, a drift
## costs less speed, and it still steers (WET). Once you have driven a lap from there, the water dies down. The drawing is the UI chat's; its shapes
## are made ready in art/hydrant/shapes.res (tools/bake_hydrants.gd).

const ON := true  # false: none anywhere
const Depth = preload("res://scripts/depth.gd")
const City = preload("res://scripts/city_land.gd")
const WET := preload("res://scripts/driver.gd").SPLASHED
const SHAPES := "res://art/hydrant/shapes.res"
const WINTER := {"hydrant": ["res://art/hydrant/winter.png", Vector2(45, 147)], "stump": ["res://art/hydrant/winter_stump.png", Vector2(26, 32)], "mark": ["res://art/hydrant/winter_mark.png", Vector2(14, 136)]}
const WINTER_K := 0.41 * 15.79 / 22.0  # px of the page for one of those pictures' (the pencil squeezes them a little: 0.95)
const BEHIND := 12.0  # px behind the kerb's foot it stands,
const EDGE_OUT := 3.0  # which is so far outside the road's edge
const REACH := 92.0  # px the puddle has come when it is full,
const FULL := 8.0  # s after the hit
const TALL := 18.0  # px it stands up
const LASTS := [0.8, 1.1]  # laps you drive from the hit on, until the water begins to die down, and until it has stopped (its puddle stays)
const JETS := 4  # so many stand at once: one more, and the oldest stops (its puddle stays)
const UP_IN := 0.16  # s the water takes to stand up,
const HIDES := 1.0  # s it stays down when a car comes on it,
const BACK_IN := 0.3  # and takes to be back
const THROWN := 14  # so much water is in the air at most: a hit's, or one throw of a wheel's,
const EVERY := 0.11  # s between two of those
const SURGE := 0.45  # the first water stands so much higher
const WOBBLE := 11.0  # drawings of it a second
## Wet tyres: for so long after the tyres were last in the water, then they dry over so long.
const DRY_IN := 3.0
const GRIP_BACK := 1.0
const TRACK := Color(0.27, 0.36, 0.47, 0.62)  # wet tyres' tracks,
const TRACK_END := 0.45  # and what is left of them as they dry
const APART := [13000.0, 21000.0]  # px of an open road from one to the next (17 px are a metre)
const FIRST := [4000.0, 9000.0]
const HEARD := 900.0  # px its hiss is heard from,
const HISS_DB := -4.0  # and how loud it is
const DRIES := [22.0, 6.0]  # just drive, where nobody comes back to it: s until a puddle dries, and s it takes
const SEEN := 1500.0  # px from the car within which they are drawn
## Where they stand on the laps: [point of the lap, which side (1 right), how much further out the kerb is there]. Fixed, so that every lap is the same.
const SPOTS := {
	"city": [[120, -1], [228, 1], [594, 1], [723, -1], [954, 1], [1131, 1], [1410, 1], [1611, -1]],
	"airport": [[96, 1], [372, 1], [591, -1], [897, 1], [1206, -1], [1425, -1], [1662, -1]],
	"mall": [[192, -1, 10], [306, 1, 10], [726, -1, 10], [915, -1, 10], [1410, -1, 10], [1539, -1, 10], [1902, -1, 10]],
	"winter": [[261, -1], [483, -1], [891, -1], [1116, 1], [1392, 1], [1971, -1], [2202, -1]],
}
const STYLES := {"city": "classic", "airport": "airport", "mall": "lot", "winter": "winter"}
const LIGHT := Color(0.86, 0.95, 1.0)  # what the water gives back of the light after dark

const SOLID := """shader_type canvas_item;
%s
uniform sampler2DArray ink : repeat_enable, filter_linear_mipmap;
uniform float base = 0.0;  // the ground's height there, and how far up it is
uniform float mid = 0.0;  // it turns round this height,
uniform float spin = 0.0;  // as the eye sees it
uniform float rise = 1.0;  // (water: how far it stands up)
uniform float pencil = 0.0;
uniform float clock = 0.0;
uniform float age = 0.0;  // (water thrown up)
uniform vec2 aim = vec2(1.0, 0.0);
uniform float high = 1.0;
uniform float start = 4.0;
uniform vec2 carry;
varying vec3 at;
varying float faint;
float hs(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float ns(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hs(i), hs(i + vec2(1.0, 0.0)), f.x), mix(hs(i + vec2(0.0, 1.0)), hs(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	vec2 w = VERTEX;
	float h = UV.x;
	vec2 across = turn;
	vec2 away = vec2(turn.y, -turn.x);
	faint = 1.0;
	#MOVE
	vec2 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	at = vec3(foot + w, h);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(seen(foot + w, h + base), 0.0, 1.0)).xy;
}
void fragment() {
	float g = texture(ink, vec3((at.xy + at.z * vec2(0.4, -0.6)) / 90.0, 10.0)).g;
	COLOR.rgb = mix(vec3(0.978, 0.973, 0.957), COLOR.rgb, clamp(0.93 + g * 0.1, 0.0, 1.0));
	COLOR.a *= faint;
	if (pencil > 0.5) {
		vec2 e = at.xy + at.z * vec2(0.3, -0.4);
		float st = ns(vec2(dot(e, vec2(0.98, 0.2)) / 1.4, dot(e, vec2(-0.2, 0.98)) / 26.0));
		COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * vec3(0.80, 0.89, 0.96), smoothstep(0.5, 0.72, st) * 0.8);
	}
}
"""
## A thing thrown up turns as a picture facing the eye does: flat, round its middle.
const MOVE_THING := """if (spin != 0.0) {
		vec2 e = vec2(dot(w, across), dot(w, away) * pitch.x + (h - mid) * pitch.y);
		e = vec2(e.x * cos(spin) - e.y * sin(spin), e.x * sin(spin) + e.y * cos(spin));
		w = across * e.x + away * e.y * pitch.x;
		h = mid + e.y * pitch.y;
	}"""
const MOVE_JET := "w *= mix(0.3, 1.0, rise);\n	h *= rise;"
## A drop falls from near the top out to where it lands; a ring opens where one has landed, and is gone.
const MOVE_DROP := """vec2 way = vec2(cos(CUSTOM0.x), sin(CUSTOM0.x));
	if (CUSTOM0.z < 0.0) {
		float k = fract(CUSTOM0.w + clock * 1.7);
		w = way * CUSTOM0.y + w * mix(0.35, 1.25, k);
		h = 0.4;
		faint = (1.0 - smoothstep(0.55, 1.0, k)) * smoothstep(0.6, 0.9, rise);
	} else {
		float k = mix(0.12, 1.0, fract(CUSTOM0.w + clock * 1.25));
		vec2 to = way * mix(0.55, 1.0, k) * CUSTOM0.y;
		float z = CUSTOM0.z * (1.0 - k * k);
		vec2 e = w * (1.0 - 0.25 * k) * smoothstep(0.15, 0.7, rise);
		vec2 go = normalize(vec2(dot(way, across) * CUSTOM0.y * 0.45, dot(way, away) * CUSTOM0.y * 0.45 * pitch.x - 2.0 * k * CUSTOM0.z * pitch.y) + vec2(0.0, 0.001));
		e = vec2(go.y, -go.x) * e.x + go * e.y;
		w = to * mix(0.3, 1.0, rise) + across * e.x + away * e.y * pitch.x;
		h = max(0.0, z * rise + e.y * pitch.y);
	}"""
## Water thrown up (bake_hydrants.gd burst): each thread, lump and drop flies its own way and falls. `age`: s since; `aim`: where it is
## turned to, times how far it is thrown; `high`: times how high; `start`: px out from the middle it begins; `carry`: px a second that all of it moves with the car.
const MOVE_BURST := """float t = max(0.0, age - UV.y - VERTEX.y * CUSTOM0.w);
	float lands = CUSTOM0.z * high / 270.0;
	t = min(t, lands);
	float slow = exp(-3.2 * t);
	vec2 out_ = vec2(cos(CUSTOM0.x), sin(CUSTOM0.x));
	out_ = vec2(out_.x * aim.x - out_.y * aim.y, out_.x * aim.y + out_.y * aim.x);
	vec2 begin = normalize(out_) * start;
	out_ = out_ * CUSTOM0.y + carry;
	w = begin + out_ * (1.0 - slow) / 3.2;
	h = CUSTOM0.z * high * t - 270.0 * t * t;
	vec2 go = vec2(dot(out_, across) * slow, dot(out_, away) * slow * pitch.x + (CUSTOM0.z * high - 540.0 * t) * pitch.y);
	go = normalize(go + vec2(0.0, 0.001));
	vec2 e = vec2(go.y, -go.x) * VERTEX.x * smoothstep(0.0, 0.015, t) * (1.0 - smoothstep(0.72, 1.0, t / lands)) * mix(0.7, 1.0, high);
	w += across * e.x + away * e.y * pitch.x;
	h += e.y * pitch.y;"""
const PICTURE := """shader_type canvas_item;
%s
uniform float base = 0.0;
uniform float mid = 0.0;
uniform float spin = 0.0;
void vertex() {
	vec2 e = VERTEX - vec2(0.0, mid);
	e = vec2(e.x * cos(spin) - e.y * sin(spin), e.x * sin(spin) + e.y * cos(spin)) + vec2(0.0, mid);
	vec2 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	vec2 w = foot + turn * e.x + vec2(turn.y, -turn.x) * e.y * pitch.x;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(seen(w, base + e.y * pitch.y), 0.0, 1.0)).xy;
}
"""
## The ground: the puddle on the road, the small one round the stump, and the wet mark they lie on. UV is where it is by the kerb: along it
## (downhill), and out over the road. `field` says how far the water has to have come to be there (bake_hydrants.gd _field).
const WATER := """shader_type canvas_item;
%s
uniform sampler2D field : filter_linear, repeat_disable;
uniform sampler2D grit : filter_linear, repeat_enable;
uniform sampler2DArray ink : repeat_enable, filter_linear_mipmap;
uniform float reach = 0.0;
uniform float since = 0.0;
uniform float jets = 1.0;
uniform float clock = 0.0;
uniform float level = 0.0;  // no kerb there: it spreads over the line
uniform float pencil = 0.0;
uniform float fade = 1.0;
uniform vec2 own;  // where in the sky's pattern this one looks: no two alike
varying vec2 at;
varying vec2 by;
varying vec2 eye;
float noise(vec2 p) { vec2 i = floor(p); vec2 f = p - i; f = f * f * (3.0 - 2.0 * f); return texture(grit, (i + f + 0.5) / 64.0).r; }
void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	at = VERTEX;
	by = UV;
	eye = vec2(dot(at, turn), dot(at, vec2(turn.y, -turn.x))) + own;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(seen(w, CUSTOM0.x), 0.0, 1.0)).xy;
}
void fragment() {
	vec4 f = texture(field, (by + vec2(160.0, 96.0)) / vec2(512.0, 256.0)) * vec4(128.0, 128.0, 128.0, 1.0);
	float y = by.y;
	bool pave = y < 0.0;
	float d = pave && level < 0.5 ? f.g : f.r;
	float road = pave && level < 0.5 ? 0.0 : 1.0;
	float px = max(fwidth(by.x), fwidth(by.y)) * 0.8 + 0.001;
	float deep = reach - d;
	float in_ = smoothstep(-px, px, deep);
	float g = texture(ink, vec3(at / 230.0, 10.0)).g;
	float g2 = texture(ink, vec3(at / 61.0, 10.0)).g;
	float damp = (1.0 - smoothstep(0.0, 4.0, -deep)) * (1.0 - in_) * road;
	// the wet mark: the ground's own colour, darker; single spots at first, that join up
	bool land = pave || level > 0.5;
	float full = 66.0 * pow(since / 8.0, 0.3);
	float wet = land ? 1.0 - smoothstep(full - 13.0, full + 5.0, f.b) : 0.0;
	float late = mix(1.0, 0.1, 1.0 - exp(-since));
	float m = land ? max(wet, smoothstep(late, late + 0.16, f.a) * 0.75) : 0.0;
	if (in_ <= 0.0 && damp <= 0.0 && m <= 0.0 && (!pave || level > 0.5 || abs(by.x) > 50.0)) {  // nothing there: most of the net (the rest costs)
		COLOR = vec4(0.0);
	} else {
	float rim = in_ * (1.0 - smoothstep(0.9, 2.6, deep + (g2 - 0.5) * 1.6));
	float lip = in_ * smoothstep(2.2, 3.4, deep) * (1.0 - smoothstep(4.0, 6.5, deep + (g2 - 0.5) * 3.0));
	float body = smoothstep(0.0, 34.0, deep);
	// the sky in it: long flat patches across the screen
	vec2 bent = eye + vec2(0.0, 5.0 * noise(eye / 21.0));
	float shine = 0.0;
	float lines = 0.0;
	if (deep > 8.0) {
		float sky = noise(vec2(bent.x / 40.0 + clock * 0.15, bent.y / 13.0)) * 0.72 + noise(vec2(bent.x / 17.0, bent.y / 6.0)) * 0.28;
		shine = smoothstep(0.665, 0.695, sky) * smoothstep(8.0, 15.0, deep) * in_;
		lines = smoothstep(0.012, 0.0, abs(sky - 0.36)) * smoothstep(9.0, 18.0, deep) * in_ * smoothstep(0.35, 0.6, g2);
	}
	// rings running out from where the drops fall
	float r = length(by + vec2(0.0, 12.0));
	float rings = 0.0;
	if (in_ * jets > 0.0 && r > 16.0 && r < 69.0) rings = smoothstep(0.72, 0.95, sin((r - clock * 40.0) * 0.62 + 3.0 * noise(at / 9.0))) * smoothstep(16.0, 27.0, r) * (1.0 - smoothstep(46.0, 69.0, r)) * smoothstep(0.42, 0.6, noise(at / 11.0 + 5.0)) * in_ * jets;
	vec3 c = mix(vec3(0.53, 0.72, 0.84), vec3(0.36, 0.58, 0.75), body);
	float a = mix(0.44, 0.64, body) * (0.85 + 0.3 * g);
	float st = 0.0;
	if (pencil > 0.5) {  // the village: pencil strokes
		st = noise(vec2((eye.x + eye.y) / 2.12, (eye.x - eye.y) / 48.0));
		c = mix(vec3(0.36, 0.62, 0.80), vec3(0.72, 0.87, 0.94), smoothstep(0.35, 0.75, st));
		a = mix(0.72, 0.86, body);
	}
	c = mix(c, vec3(0.30, 0.47, 0.62), lines * 0.45);
	a = max(a, lines * 0.55);
	c = mix(c, vec3(0.97, 0.985, 0.995), max(shine * 0.72, max(lip * 0.55, rings * 0.85)));
	a = mix(a, 0.8, max(shine * 0.8, max(lip * 0.6, rings * 0.8)));
	c = mix(c, vec3(0.17, 0.27, 0.39), rim * 0.9);
	a = max(a * in_, rim * 0.78 * (0.6 + 0.6 * g2));
	if (level < 0.5) c = mix(c, vec3(0.16, 0.25, 0.36), 0.45 * in_ * (1.0 - smoothstep(0.6, 2.4, y)) * road);  // in the kerb's shade
	c = mix(vec3(0.33, 0.37, 0.43), c, step(0.001, in_));
	a = max(a, damp * 0.13);
	if (land) {
		if (y > -1.6 && level < 0.5) { a *= 0.9; c = mix(c, vec3(0.16, 0.25, 0.36), 0.5 * in_); }
		vec3 kc = vec3(0.11, 0.18, 0.29);
		float ka = m * (0.25 + 0.10 * (1.0 - smoothstep(0.0, full * 0.9, f.b))) * (0.8 + 0.4 * g);
		if (pencil > 0.5) {
			kc = vec3(0.07, 0.17, 0.29);
			ka = m * mix(0.34, 0.6, smoothstep(0.3, 0.7, st));
		}
		float gleam = 0.0;
		if (wet > 0.0) gleam = smoothstep(0.54, 0.74, noise(vec2(bent.x / 24.0 + 7.0, bent.y / 7.0)) * 0.7 + noise(vec2(bent.x / 9.0, bent.y / 3.0)) * 0.3) * wet * (1.0 - smoothstep(full * 0.55, full * 0.95, f.b));
		kc = mix(kc, vec3(0.86, 0.93, 0.98), gleam * 0.85);
		ka = mix(ka, 0.42, gleam * 0.8);
		float sum = a + ka * (1.0 - a);
		c = (c * a + kc * ka * (1.0 - a)) / max(sum, 0.001);
		a = sum;
		if (level < 0.5) {  // white threads where it runs to the road, and a thin bright line where it tips over the kerb
			float s = y + 12.0;
			float half_ = mix(9.0, mix(17.0, 38.0, smoothstep(0.0, 3.0, since)), smoothstep(-3.0, 12.0, s)) * (pencil > 0.5 ? 1.35 : 1.0);
			float mid = 5.0 * smoothstep(0.0, 12.0, s);
			float film = (1.0 - smoothstep(half_ - 2.5, half_ + 1.0, abs(by.x - mid))) * smoothstep(-9.0, -5.0, s) * smoothstep(0.0, 0.5, since) * jets;
			float run = film > 0.0 ? noise(vec2((by.x - mid) * 13.0 / half_ + 40.0, y / 15.0 - clock * 1.6)) : 0.0;
			float thread = smoothstep(0.62, 0.72, run) * film * smoothstep(4.2, 9.6, s);
			float tip = film * (1.0 - smoothstep(0.7, 1.5, abs(y + 1.3))) * smoothstep(0.3, 0.5, run);
			c = mix(c, vec3(0.97, 0.99, 1.0), max(thread, tip) * 0.8);
			a = mix(a, 0.85, max(thread, tip) * 0.7);
		}
	}
	COLOR = vec4(c, a * fade);
	}
}
"""


## One hydrant.
class Spot:
	var p: Vector2  # its foot,
	var out: Vector2  # which way the road is,
	var along: Vector2  # and which way its puddle runs further
	var ground := 0.0
	var line := PackedVector2Array()  # the kerb's foot, a point every CELL px, from FROM along it on
	var outs := PackedVector2Array()  # and the way out over the road at each
	var end_len := INF  # (an open road: how far along it stands)
	var style := "classic"
	var way := 0  # which of its eight pictures
	var stands: Node2D
	var posts: Array[Node2D] = []
	var t := -1.0  # s since it broke (-1: whole)
	var down := 0.0  # s its water stays down yet (a car on it)
	var on := false  # the car is on it
	var rise := 0.0
	var up_t := 0.0  # s since it last came up,
	var fresh := true  # and whether it has yet to
	var from := 0.0  # how far you had driven when it broke
	var flow := 1.0  # how strongly its water still comes (1 .. 0)
	var wing := 0.0  # s until it is pressed out from under a car again
	var drawn := -1.0  # how old its puddle is as last drawn (out of sight it goes on spreading)
	var runs := false  # its jet stands
	var jet: MeshInstance2D
	var drops: MeshInstance2D
	var stump: Node2D
	var pool: MeshInstance2D
	var net: ArrayMesh  # and the net it is drawn on, made as the car comes near
	var lights: Array = []
	var piece := {}  # what flies off
	var near := true
	var low := false  # a house stands before it


const CELL := 14.0
const FROM := -154.0
const CELLS := 35

var g: Node  # drift.gd
var spots: Array[Spot] = []
var shapes := {}
var fields: Array[Image] = []
var pics: Array[ImageTexture] = []
var grit: ImageTexture
var shaders := {}
var floor_: Node2D  # what lies on the ground, under the car
var pools: Node2D  # the water on the ground: under the tyre marks
var high: Node2D  # what stands: over the car,
var behind: Node2D  # or before the houses that hide it
var bursts: Array[Dictionary] = []  # water in the air: {n, t (s since, -1: none), long, by}
var moving: Array[Dictionary] = []  # the other cars near one of them this frame (comes)
var laid := false
var next_l := -1.0
var warm := 0
var faint: Array[Node2D] = []
var turn_ := 0
var hiss: Array[Dictionary] = []  # (loops of drift.gd, loop_at)
var rng := RandomNumberGenerator.new()
const DRY := {"left": -9.0, "hold": 0.0, "in": false}
var mine := DRY.duplicate()  # your tyres
var soft := {}  # the car's numbers as they are on wet tyres
var driven := 0.0  # px you have driven
var others := {}  # the same for the others: driver -> {left, hold}


func setup(game: Node) -> void:
	g = game
	set_process(false)


## The nodes and the shapes, once a map wants them.
func _begin() -> void:
	if floor_ != null:
		return
	var from: Resource = load(SHAPES)
	for key: String in from.get_meta_list():
		shapes[key] = from.get_meta(key)
	fields.assign(shapes["fields"])
	for im in fields:
		pics.append(ImageTexture.create_from_image(im))
	var dots := PackedByteArray()
	var luck := RandomNumberGenerator.new()
	luck.seed = 77
	for k in 4096:
		dots.append(luck.randi() & 255)
	grit = ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_R8, dots))
	pools = _layer(g.marks_layer)
	floor_ = _layer(g.top)
	behind = _layer(g.towers.layer)
	high = _layer(null)
	for k in THROWN:
		var n := _thing(null, "burst")
		n.visible = false
		high.add_child(n)
		bursts.append({"n": n, "t": -1.0, "long": 0.0})


func _layer(under: Node) -> Node2D:
	var n := Node2D.new()
	n.set_meta("flat", true)  # (what is in it brings its own material)
	g.world.add_child(n)
	if under != null:
		g.world.move_child(n, under.get_index())
	return n


func _shader(kind: String) -> Shader:
	if not shaders.has(kind):
		var sh := Shader.new()
		match kind:
			"water":
				sh.code = WATER % Depth.SEEN
			"picture":
				sh.code = PICTURE % Depth.SEEN
			_:
				sh.code = (SOLID % Depth.SEEN).replace("#MOVE", {"thing": MOVE_THING, "jet": MOVE_JET, "drops": MOVE_DROP, "burst": MOVE_BURST}[kind])
		shaders[kind] = sh
	return shaders[kind]


func _mat(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(kind)
	if kind != "picture":
		m.set_shader_parameter("ink", load("res://art/ink/ink.png"))
		m.set_shader_parameter("pencil", 1.0 if _style() == "winter" else 0.0)
	return m


func _thing(mesh: Mesh, kind: String) -> MeshInstance2D:
	var n := MeshInstance2D.new()
	n.mesh = mesh
	n.material = _mat(kind)
	_everywhere(n)
	return n


## (The shader moves it to where it is seen: it is never left out as off the screen. What is far from the car is hidden: _show_near.)
func _everywhere(n: Node2D) -> void:
	RenderingServer.canvas_item_set_custom_rect(n.get_canvas_item(), true, Rect2(-1e6, -1e6, 2e6, 2e6))


## One of the village's own pictures of it, standing.
func _picture(name_: String) -> MeshInstance2D:
	var tex: Texture2D = load(WINTER[name_][0])
	var foot: Vector2 = WINTER[name_][1]
	var size := tex.get_size()
	var k := Vector2(WINTER_K, WINTER_K * 0.95)
	var a := -foot * k
	var b := (size - foot) * k
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(a.x, -a.y), Vector2(b.x, -a.y), Vector2(b.x, -b.y), Vector2(a.x, -b.y)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	var n := MeshInstance2D.new()
	n.mesh = m
	n.texture = tex
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.material = _mat("picture")
	_everywhere(n)
	return n


# ---------------------------------------------------------------- where they stand

func _map() -> String:
	return g._lines() if g.has_method("_lines") else ""


func _style() -> String:
	if g.get("event") == "rush":
		return "rush"
	return STYLES.get(_map(), "classic")


## Those of a lap, once all else is built.
func _lay_lap() -> void:
	laid = true
	for e: Array in SPOTS.get(_map(), []):
		_by_lap(e[0], e[1], e[2] if e.size() > 2 else 0.0)


func _by_lap(k: int, side: float, further := 0.0) -> void:
	var n: int = g.city.way.size()
	add(func(s: float) -> Array:
		var f := k + s / 14.0
		var i := floori(f)
		var u: Vector2 = g.city._dir(posmod(i, n)).slerp(g.city._dir(posmod(i + 1, n)), f - i)
		var v := u.orthogonal() * side  # (orthogonal() is to the left, on a page whose y goes down)
		var half: float = lerpf(g.land.wides[posmod(i, n)], g.land.wides[posmod(i + 1, n)], f - i) if _map() == "winter" else City.ROAD
		return [(g.city.way[posmod(i, n)] as Vector2).lerp(g.city.way[posmod(i + 1, n)], f - i) - v * (half + EDGE_OUT + further), v], INF, 1.0)


## One more on an open road, well before it can be seen.
func _look_ahead() -> void:
	var lens: PackedFloat32Array = g.lens
	var at: float = lens[g.progress_i]
	if next_l < 0.0:
		next_l = at + rng.randf_range(FIRST[0], FIRST[1]) * (0.6 if _style() == "rush" else 1.0)  # (its town at the start is short)
	if next_l < at + 1300.0:
		next_l = at + 1300.0
	if next_l > at + 1900.0 or next_l > lens[lens.size() - 1] - 420.0:
		return
	for piece: Dictionary in g.street.queue:  # (what stands there is still being built: it waits)
		if next_l < float(piece["end_len"]) + 200.0 and next_l > float(piece.get("start_len", piece["end_len"])) - 200.0:
			return
	var i := clampi(int((next_l - lens[0]) / g.STEP), 0, lens.size() - 1)
	var right: Vector2 = Vector2.from_angle(g._dir_at(i) + PI * 0.5)
	var up := Vector2.UP.rotated(g.YAW)
	var side := 1.0 if right.dot(up) > 0.0 else -1.0  # (the side further up the screen: no house hides that one)
	for e: float in ([side] if absf(right.dot(up)) > 0.35 else [side, -side]):
		if _room_at(i, e):
			var o := next_l
			add(func(s: float) -> Array:
				var f := clampf((o + s - lens[0]) / g.STEP, 0.0, lens.size() - 2.0)
				var j := int(f)
				var v := Vector2.from_angle(lerp_angle(g._dir_at(j), g._dir_at(j + 1), f - j) + PI * 0.5) * -e
				var half: float = lerpf(g.widths[j], g.widths[j + 1], f - j) * 0.5
				return [(g.road[j] as Vector2).lerp(g.road[j + 1], f - j) - v * (half + EDGE_OUT), v], o, 1.0)
			next_l += rng.randf_range(APART[0], APART[1])
			return
	next_l += 56.0


## Whether one can stand by point i of an open road: on a pavement in a place with houses, clear of all that stands there, of side streets and
## of people.
func _room_at(i: int, side: float) -> bool:
	var l: float = g.lens[i]
	var place: String = g.street.district_at(l)
	var cfg: Dictionary = g.street.DISTRICTS.get(place, {})
	if not cfg.get("kerb", false) or float(cfg.get("pavement", 0.0)) < 15.0 or _style() == "rush" and place not in ["downtown", "suburb"]:
		return false
	var road: PackedVector2Array = g.road
	if i < 20 or i > road.size() - 45 or g.street._kept(road[i]):
		return false
	for m: Array in g.street.mouths:
		if float(m[0]) == side and l > float(m[1]) - 110.0 and l < float(m[2]) + 110.0:
			return false
	var v := Vector2.from_angle(g._dir_at(i) + PI * 0.5) * side
	var half: float = g.widths[i] * 0.5
	var p := road[i] + v * (half + EDGE_OUT + BEHIND)
	if not g.street._clear(p, half + EDGE_OUT + BEHIND, 60.0) or g.depth.covers(p) or g.wonders.wet(p) or _in_sight(p):  # (never in sight: it would pop up)
		return false
	if absf(wrapf(g._dir_at(i + 18) - g._dir_at(i - 14), -PI, PI)) > 1.3:  # (not in a hairpin)
		return false
	return empty_at(p)


## Whether p is on the screen, or just off it (drift.gd on_page reaches much further: next to nothing ahead is outside that).
func _in_sight(p: Vector2) -> bool:
	return Rect2(Vector2.ZERO, g.view).grow(60.0).has_point(g._on_screen(p))


## Nothing stands and nobody is at p.
func empty_at(p: Vector2) -> bool:
	var box := Rect2(p, Vector2.ZERO).grow(20.0)
	for it: Dictionary in g.roadside._around(p, 60.0):
		if box.intersects(it["box"]):
			return false
	for q: Dictionary in g.crowd.people:
		if (q["p"] as Vector2).distance_squared_to(p) < 34.0 * 34.0:
			return false
	return true


## Stands one. `edge`: for so many px along the kerb, its foot there and the way out over the road.
func add(edge: Callable, end_len: float, downhill: float) -> void:
	_begin()
	var h := Spot.new()
	var e0: Array = edge.call(0.0)
	h.out = e0[1]
	h.p = (e0[0] as Vector2) - h.out * BEHIND
	h.style = _style()
	h.end_len = end_len
	h.ground = g.depth.height_at(h.p) if end_len < INF else 0.0
	var on: Vector2 = (edge.call(8.0)[0] as Vector2) - (edge.call(-8.0)[0] as Vector2)
	if end_len < INF:  # (its water runs the way the road falls)
		downhill = -1.0 if g.depth.height_at(h.p + on.normalized() * 60.0) > g.depth.height_at(h.p - on.normalized() * 60.0) else 1.0
	h.along = on.normalized() * downhill
	# the kerb by its own length (on a bend it is longer or shorter than the road)
	var s := 0.0
	var back := PackedVector2Array([e0[0]])
	var back_v := PackedVector2Array([h.out])
	for dir: float in [-1.0, 1.0]:
		var pts := PackedVector2Array([e0[0]])
		var vs := PackedVector2Array([h.out])
		var need := -FROM if dir < 0.0 else FROM + CELLS * CELL
		s = 0.0
		var last: Vector2 = e0[0]
		var had := 0.0
		while pts.size() <= int(need / CELL) and absf(s) < 900.0:
			s += dir * downhill * 4.0
			var q: Array = edge.call(s)
			var step_ := last.distance_to(q[0])
			while had + step_ >= CELL and step_ > 0.01:
				var k := (CELL - had) / step_
				last = last.lerp(q[0], k)
				pts.append(last)
				vs.append(q[1])
				step_ = last.distance_to(q[0])
				had = 0.0
			had += step_
			last = q[0]
		if dir < 0.0:
			pts.reverse()
			vs.reverse()
			back = pts
			back_v = vs
		else:
			back.append_array(pts.slice(1))
			back_v.append_array(vs.slice(1))
	h.line = back
	h.outs = back_v
	h.way = posmod(roundi((h.out.orthogonal().angle() + (0.0 if h.style == "winter" else PI)) / (TAU / 8.0)), 8)
	spots.append(h)
	_stand(h)
	_beside(h)
	_show_near(h)


func _put(h: Spot, on: Node2D, n: Node2D, at := Vector2.INF) -> Node2D:
	n.position = h.p if at == Vector2.INF else at
	(n.material as ShaderMaterial).set_shader_parameter("base", h.ground)
	on.add_child(n)
	return n


func _stand(h: Spot) -> void:
	h.stands = Node2D.new()
	h.stands.set_meta("flat", true)
	high.add_child(h.stands)
	if h.style == "winter":
		_put(h, h.stands, _picture("hydrant"))
		return
	_put(h, h.stands, _thing(shapes["shade"], "thing"))
	_put(h, h.stands, _thing(shapes[h.style][h.way], "thing"))


## What stands or is painted by it, and stays when it is hit.
func _beside(h: Spot) -> void:
	match h.style:
		"winter":
			h.posts.append(_put(h, high, _picture("mark"), h.p + Vector2.RIGHT.rotated(g.YAW) * 17.0))
		"airport", "lot":
			h.posts.append(_put(h, high, _thing(shapes[h.style + "_post"][h.way], "thing")))
	if h.style == "lot":  # the kerb painted yellow: no parking here
		var v := PackedVector2Array()
		var c := PackedColorArray()
		var stones: Array = (g.city.paved + g.city.isles).filter(func(q: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(q, _square(h.p, 80.0)).is_empty())
		for e: Array in [[35.0, 1.0, 6.2, Color(0.13, 0.14, 0.19)], [34.0, 0.0, 5.0, Color(0.97, 0.78, 0.12)]]:
			var last: Array = []
			for k in 9:
				var x := lerpf(-float(e[0]), float(e[0]), k / 8.0)
				var at := _by_stone(_on_kerb(h, x), stones)
				var now: Array = [(at[0] as Vector2) + at[1] * float(e[1]) - h.p, (at[0] as Vector2) - at[1] * float(e[2]) - h.p]
				if k > 0:
					v.append_array([last[0], now[0], now[1], last[0], now[1], last[1]])
					for q in 6:
						c.append(e[3])
				last = now
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_COLOR] = c
		var uv := PackedVector2Array()
		uv.resize(v.size())
		arr[Mesh.ARRAY_TEX_UV] = uv
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		h.posts.append(_put(h, pools, _thing(m, "thing")))


func _square(p: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([p + Vector2(-r, -r), p + Vector2(r, -r), p + Vector2(r, r), p + Vector2(-r, r)])


## The same on the kerb as it is drawn there, on the parking lot: its islands' own round it off beside the lap's line.
func _by_stone(at: Array, stones: Array) -> Array:
	var p: Vector2 = at[0]
	var best := 26.0 * 26.0
	var out := at
	for q: PackedVector2Array in stones:
		for i in q.size():
			var a := q[i]
			var b := q[(i + 1) % q.size()]
			var near := Geometry2D.get_closest_point_to_segment(p, a, b)
			var d := near.distance_squared_to(p)
			if d < best:
				var v := (b - a).orthogonal().normalized()
				best = d
				out = [near, v if v.dot(at[1]) > 0.0 else -v]
	return out


## The kerb's foot x px along it, and the way out over the road there.
func _on_kerb(h: Spot, x: float) -> Array:
	var f := clampf((x - FROM) / CELL, 0.0, h.line.size() - 1.001)
	var i := int(f)
	return [h.line[i].lerp(h.line[i + 1], f - i), h.outs[i].lerp(h.outs[i + 1], f - i).normalized()]


# ---------------------------------------------------------------- every frame

func step(delta: float) -> void:
	var cars := moving
	moving = []
	if not ON:
		return
	for at: Object in others.keys():
		if g.clock - float(others[at]["at"]) > DRY_IN + GRIP_BACK + 1.0:
			others.erase(at)  # (long dry, or gone from the road)
	_begin()  # (the shapes are read at once, while the page still loads)
	_fall(delta)
	driven += g.speed * delta
	if warm < 4 and g.world.visible:
		_warm()
	if g.state == "home" or g.state == "intro":
		return
	if g.roams:
		if not laid:
			if not g._laying_now():
				_lay_lap()
			return
	elif g.state == "play" and g.start_page == null or g.state == "play" and g.progress_i > 40:
		_look_ahead()
	if g.state != "play" and float(mine["left"]) > -GRIP_BACK:
		mine = DRY.duplicate()  # (stopped or wrecked in the water: it drives on with dry tyres)
	if spots.is_empty():
		return
	_hit(cars)
	turn_ = (turn_ + 1) % spots.size()
	var one := spots[turn_]
	if one.end_len < INF and one.t < 0.0 and one.end_len > float(g.lens[g.progress_i]) and not _in_sight(one.p) and not empty_at(one.p):
		_gone(one)  # (something has been built there since: another place, a little further on)
		spots.remove_at(turn_)
		next_l = one.end_len + 56.0
	else:
		_show_near(one)
		if one.net == null and one.t < 0.0 and one.p.distance_squared_to(g.pos) < 360000.0:
			_net(one)  # (not in the frame of the hit)
	for k in range(spots.size() - 1, -1, -1):
		var h := spots[k]
		if h.end_len < float(g.lens[0]) + 200.0:
			_gone(h)
			spots.remove_at(k)
			continue
		var by := g.pos as Vector2
		for c in cars:
			if h.p.distance_squared_to(c["p"]) < h.p.distance_squared_to(by):
				by = c["p"]
		if h.near and h.p.distance_squared_to(by) < 22500.0:
			_sort(h, by)
		if h.t >= 0.0:
			var over: Array[Dictionary] = []
			if h.near:
				if _over(h):
					over.append({"p": g.pos, "a": g.heading, "s": g.speed, "base": h.ground})
				for c in cars:
					if Geometry2D.is_point_in_polygon(h.p, _box(c["p"], c["a"], float(c["l"]) + 4.0, float(c["w"]) + 4.0)):
						c["base"] = h.ground
						over.append(c)
			_run(h, delta, over)
	_hiss()


## The water's hiss, from the nearest two that stand (a real hose, sounds/amb/hose.ogg); quiet while a car holds it down.
func _hiss() -> void:
	var two: Array[Spot] = [null, null]
	for h in spots:
		if h.runs and (two[0] == null or h.p.distance_squared_to(g.pos) < two[0].p.distance_squared_to(g.pos)):
			two = [h, two[0]]
		elif h.runs and (two[1] == null or h.p.distance_squared_to(g.pos) < two[1].p.distance_squared_to(g.pos)):
			two[1] = h
	for k in 2:
		var h := two[k]
		if h == null:
			if k < hiss.size():
				hiss[k]["want"] = 0.0
			continue
		if k >= hiss.size():
			_hose()
			if k >= hiss.size():
				return
		var p: AudioStreamPlayer2D = hiss[k]["p"]
		if p.position != h.p:
			p.position = h.p
		hiss[k]["want"] = h.rise * h.flow


## One more of its two sounds, not heard yet.
func _hose() -> void:
	var l: Dictionary = g.loop_at("res://sounds/amb/hose.ogg", g.pos, HEARD, HISS_DB, 0.0)
	if not l.is_empty():
		l["p"].pitch_scale = [1.06, 0.94][hiss.size()]
		hiss.append(l)


## Drawn once at the start, too faint to be seen, so that the first of them doesn't wait for the shaders to be built.
func _warm() -> void:
	warm += 1
	if warm == 1:
		if _style() == "winter":
			shapes["stump_pic"] = load(WINTER["stump"][0])  # (held: not read in the frame of the first hit)
		for e: Array in [[shapes["shade"], "thing"], [shapes["jet"][0], "jet"], [shapes["drops"], "drops"], [shapes["crown"], "burst"], [shapes["drops"], "water"]]:
			var n := _thing(e[0], e[1])
			n.modulate.a = 0.01
			n.position = g.pos
			(n.material as ShaderMaterial).set_shader_parameter("fade", 0.01)
			if e[1] == "water":
				_ground_of(n.material, 0)
			g.depth.mats.append(n.material)
			high.add_child(n)
			faint.append(n)
	elif warm < 4 and hiss.size() < 2:
		_hose()  # (not in the frame of the first hit)
	elif warm == 4:
		for n in faint:
			_off(n)
		faint.clear()


## The pictures the water is drawn by.
func _ground_of(mat: ShaderMaterial, which: int) -> void:
	mat.set_shader_parameter("field", pics[which])
	mat.set_shader_parameter("grit", grit)


func _mats_of(h: Spot) -> Array:
	var out: Array = []
	for n: Node in h.posts + [h.jet, h.drops, h.stump, h.pool, h.piece.get("node")] + (h.stands.get_children() if h.stands != null else []):
		if n != null:
			out.append((n as CanvasItem).material)
	return out


## Drawn, and told of the camera, only while the car is near.
func _show_near(h: Spot) -> void:
	h.near = h.p.distance_squared_to(g.pos) < SEEN * SEEN
	var all: Array = g.depth.mats
	for m: ShaderMaterial in _mats_of(h):
		var there := all.has(m)
		if h.near and not there:
			all.append(m)
		elif not h.near and there:
			all.erase(m)
	for n: Node in h.posts + [h.jet, h.drops, h.stump, h.pool, h.stands, h.piece.get("node")]:
		if n != null:
			(n as CanvasItem).visible = h.near
	if not h.near:
		return
	if _map() == "winter":
		_sort(h)
		return
	var d: Node = g.depth
	var eye: Vector2 = d.focus_now + Vector2(0.0, d.eye_d * d.pitch.x).rotated(g.cam_rot)
	h.low = d.covers(h.p) or g.crowd._behind_house(h.p, eye, d.eye_d * d.pitch.y)
	_sort(h)


## What of it is drawn over the car, and what under it: a post or a hydrant further up the screen than the car stands behind it.
func _sort(h: Spot, by: Vector2 = g.pos) -> void:
	var before: bool = (h.p - by).dot(Vector2.DOWN.rotated(g.YAW)) > 0.0
	for n: Node in h.posts + [h.jet, h.drops, h.stands]:
		if n == null or n.get_parent() == pools:
			continue
		var on := behind if h.low else high if before or n == h.jet or n == h.drops else floor_
		if n.get_parent() != on:
			n.reparent(on, false)


## Whether the car stands over the stump.
func _over(h: Spot) -> bool:
	return h.p.distance_squared_to(g.pos) < 3600.0 and _on_ground() and Geometry2D.is_point_in_polygon(h.p, _car(4.0))


func _on_ground() -> bool:
	return not g.airborne and (g.on_upper as Dictionary).is_empty()


func _car(more := 0.0) -> PackedVector2Array:
	return _box(g.pos, g.heading, float(g.hd["CAR_LEN"]) * 0.46 + more, float(g.hd["CAR_R"]) * 0.82 + more)


func _box(p: Vector2, way: float, long: float, wide: float) -> PackedVector2Array:
	var f := Vector2.from_angle(way) * long
	var s := Vector2.from_angle(way).orthogonal() * wide
	return PackedVector2Array([p + f + s, p + f - s, p - f - s, p - f + s])


## Another car that moves (rival.gd: rivals and police; mall_map.gd: the cars that drive about), told of every frame: it breaks
## them as you do, and the water goes down under it. `long`, `wide`: half its size. `who`: the car itself (rival.gd), if it has a driver.
func comes(p: Vector2, way: float, goes: float, fast: float, long: float, wide: float, who: Node2D = null) -> void:
	for h in spots:
		if h.p.distance_squared_to(p) < 22500.0:
			moving.append({"p": p, "a": way, "v": goes, "s": fast, "l": long, "w": wide, "who": who})
			if h.net == null and h.t < 0.0:
				_net(h)  # (not in the frame of the hit)
			if who != null and floor_.get_index() > who.get_index():
				g.world.move_child(floor_, who.get_index())  # (what lies on the ground lies under it)
			return


func _touches(h: Spot, p: Vector2, way: float, long: float, wide: float) -> bool:
	if h.t >= 0.0 or h.p.distance_squared_to(p) > (long + 40.0) * (long + 40.0):
		return false
	var f := Vector2.from_angle(way)
	var q := h.p - p
	var x := maxf(0.0, absf(q.dot(f)) - long)
	var y := maxf(0.0, absf(q.dot(f.orthogonal())) - wide)
	return x * x + y * y < 5.5 * 5.5


func _hit(cars: Array[Dictionary]) -> void:
	for c in cars:
		for h in spots:
			if float(c["s"]) > 5.0 and _touches(h, c["p"], c["a"], c["l"], c["w"]):
				_break(h, c)
				if c["who"] != null:
					c["who"].at.speed *= 0.93  # (as yours)
	if g.state != "play" or g.get("watching") == true or not (g.on_upper as Dictionary).is_empty():
		return
	if g.airborne and g.car_z - g._ground(g.pos) > TALL:  # (a small hop doesn't clear it)
		return
	for h in spots:
		if _touches(h, g.pos, g.heading, float(g.hd["CAR_LEN"]) * 0.46, float(g.hd["CAR_R"]) * 0.82):
			_break(h)


## It breaks off: a knock for the car, the hydrant flies as the hit sends it, and the water comes. `by`: whose hit it is ({}: yours).
func _break(h: Spot, by := {}) -> void:
	h.t = 0.0
	h.on = false
	h.down = 0.0
	h.rise = 0.0
	h.runs = true
	h.fresh = true
	h.from = driven
	h.flow = 1.0
	h.wing = 0.12
	h.up_t = 0.0
	var flying: Array = []
	for o in spots:
		if o.runs:
			flying.append(o)
	if flying.size() > JETS:
		var old: Spot = flying[0]
		for o: Spot in flying:
			var unseen: bool = not g.on_page(o.p)
			var was: bool = not g.on_page(old.p)
			if unseen and not was or unseen == was and o.t > old.t:
				old = o  # (the oldest, out of sight if there is one)
		old.runs = false
		_dark(old)
	var node: Node2D = h.stands.get_child(h.stands.get_child_count() - 1)
	h.stands.remove_child(node)
	for n: Node in h.stands.get_children():
		g.depth.mats.erase((n as CanvasItem).material)
	h.stands.queue_free()
	h.stands = null
	high.add_child(node)
	var dir := Vector2.from_angle(by.get("v", g.vdir))
	var side: Vector2 = h.p - (by.get("p", g.pos) as Vector2)
	side = (side - dir * side.dot(dir)) / 18.0
	var fast: float = maxf(60.0, by.get("s", g.speed))
	(node.material as ShaderMaterial).set_shader_parameter("mid", 9.0)
	h.piece = {"node": node, "p": h.p, "z": 1.0, "v": (dir + side.limit_length(1.0) * 0.4).normalized() * fast * rng.randf_range(0.5, 0.66), "vz": 40.0 + fast * rng.randf_range(0.2, 0.32),
		"spin": 0.0, "w": rng.randf_range(5.0, 8.0) * (1.0 if dir.dot(Vector2.RIGHT.rotated(g.YAW)) < 0.0 else -1.0), "lies": false}
	h.stump = _put(h, floor_, _picture("stump") if h.style == "winter" else _thing(shapes[h.style + "_stump"], "thing"))
	h.pool = _pool(h)
	pools.add_child(h.pool)
	h.jet = _thing(shapes["jet"][0], "jet")
	h.drops = _thing(shapes["drops"], "drops")
	for n: Node2D in [h.jet, h.drops]:
		_put(h, high, n)
		(n.material as ShaderMaterial).set_shader_parameter("rise", 0.0)
	_show_near(h)
	if h.p.distance_squared_to(g.pos) < HEARD * HEARD:
		g.hit_sound("metal", h.p, 0.7)
		g._play_at("burst", h.p, -1.0)
	_throw(true, h.p, 0.0, 1.0, 1.0, dir * fast * 0.3, h.ground, h.low)
	if not by.is_empty():
		return
	mine["splash"] = g.clock  # (one splash is heard, not two)
	g.speed *= 0.97
	g.jolt_t = g.clock
	g.jolt_k = 0.3
	Game.vibrate(24)


## The ground the water can come to, as a net that follows the kerb.
func _net(h: Spot) -> void:
	var ys := [-94.0, -64.0, -38.0, -14.0, -0.01, 0.01, 14.0, 34.0, 60.0, 92.0, 126.0, 158.0]
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var cu := PackedFloat32Array()
	var idx := PackedInt32Array()
	var many := ys.size()
	var o := h.line[-int(FROM / CELL)]
	var flat := h.end_len == INF
	var side := h.along
	var mid := -int(FROM / CELL)
	var back := Vector2i(mid, mid)  # the points of the kerb the pavement's part goes by: until it has turned away too far
	while back.x > 0 and (h.line[back.x] - h.line[back.x - 1]).dot(side) > CELL * 0.35:
		back.x -= 1
	while back.y < h.line.size() - 1 and (h.line[back.y + 1] - h.line[back.y]).dot(side) > CELL * 0.35:
		back.y += 1
	for i in h.line.size():
		for y: float in ys:
			# (on the pavement straight back from the kerb, all one way: square to it they would run into each other on a tight bend)
			var on_pave := y < 0.0 and h.style != "airport"
			var q := h.line[clampi(i, back.x, back.y)] + h.out * y if on_pave else h.line[i] + h.outs[i] * y
			v.append(q - o)
			uv.append(Vector2((h.line[clampi(i, back.x, back.y)] - o).dot(side) if on_pave else FROM + i * CELL, y))
			cu.append_array([0.0 if flat else g.depth.height_at(q), 0.0, 0.0, 0.0])
		if i > 0:
			for j in many - 1:
				var a := (i - 1) * many + j
				idx.append_array([a, a + many, a + many + 1, a, a + many + 1, a + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = cu
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	h.net = m


func _pool(h: Spot) -> MeshInstance2D:
	if h.net == null:
		_net(h)
	var n := _thing(h.net, "water")
	n.position = h.line[-int(FROM / CELL)]
	var mat: ShaderMaterial = n.material
	_ground_of(mat, _seed(h))
	mat.set_shader_parameter("own", Vector2(fposmod(h.p.x * 7.3, 2500.0), fposmod(h.p.y * 5.1, 800.0)))
	mat.set_shader_parameter("level", 1.0 if h.style == "airport" else 0.0)
	return n


func _seed(h: Spot) -> int:
	return absi(int(h.p.x) + int(h.p.y)) % pics.size()


static func _reach(t: float) -> float:
	return REACH * sqrt(clampf(t / FULL, 0.0, 1.0))


func _run(h: Spot, delta: float, cars: Array[Dictionary]) -> void:
	var over := not cars.is_empty()
	h.t += delta
	if not h.piece.is_empty() and not h.piece["lies"]:
		_fly(h, delta)
	if over and not h.on and not h.fresh:  # (it stands at once when the car that broke it is off it: that is the moment to see it)
		h.down = HIDES
		if h.runs and h.rise * h.flow > 0.2:
			_throw(true, h.p, 0.0, 0.9 * h.flow, 0.62 * h.flow, Vector2.from_angle(cars[0]["a"]) * float(cars[0]["s"]) * 0.2, h.ground, h.low)
			g._play_at("wade", h.p, -5.0)
	h.on = over
	if over and h.runs and h.flow > 0.15:  # it is pressed out to the sides of the car on it
		h.wing -= delta
		if h.wing <= 0.0 and float(cars[0]["s"]) > 25.0:
			h.wing = EVERY
			_throw(false, h.p, cars[0]["a"], 0.95 * h.flow, 0.8 * h.flow, Vector2.ZERO, h.ground, h.low)
	h.down = maxf(0.0, h.down - delta)
	if h.runs:
		_die_down(h)
	var want := 1.0 if h.runs and h.down <= 0.0 and not over else 0.0
	h.rise = move_toward(h.rise, want, delta / (0.1 if want == 0.0 else UP_IN if h.fresh else BACK_IN))
	if want == 0.0:
		h.up_t = 0.0
	else:
		h.up_t += delta
		h.fresh = h.fresh and h.rise < 1.0
	if h.rise > 0.5 and h.runs and h.flow > 0.5 and h.lights.is_empty() and g.night != null:
		_light(h)
	if h.near:
		var clock := fmod(g.clock, 6400.0)  # (a whole number of rounds for all that goes by it: nothing jumps)
		var up := (1.0 - (1.0 - h.rise) * (1.0 - h.rise)) * (1.0 + SURGE * smoothstep(0.0, 0.2, h.up_t) * exp(-2.4 * h.up_t)) * h.flow  # (it shoots up, and sinks back to its height)
		var shown := h.rise * h.flow > 0.01
		h.jet.visible = shown
		h.drops.visible = shown
		if shown:
			h.jet.mesh = shapes["jet"][int(g.clock * WOBBLE) % (shapes["jet"] as Array).size()]
			(h.jet.material as ShaderMaterial).set_shader_parameter("rise", up)
			(h.drops.material as ShaderMaterial).set_shader_parameter("rise", up)
			(h.drops.material as ShaderMaterial).set_shader_parameter("clock", clock)
		var m: ShaderMaterial = h.pool.material
		if h.drawn < FULL:
			h.drawn = h.t
			m.set_shader_parameter("reach", _reach(h.t))
			m.set_shader_parameter("since", minf(h.t, FULL))
		m.set_shader_parameter("jets", h.rise * h.flow)
		if h.rise > 0.0:
			m.set_shader_parameter("clock", clock)
	if g._just_drive() and h.t > float(DRIES[0]):
		(h.pool.material as ShaderMaterial).set_shader_parameter("fade", 1.0 - smoothstep(0.0, DRIES[1], h.t - float(DRIES[0])))
		if h.t > float(DRIES[0]) + float(DRIES[1]):
			h.end_len = -INF  # (gone, at the next look)


## Its water comes ever more weakly, and stops: once you have driven about a lap since; in just drive after a while.
func _die_down(h: Spot) -> void:
	if g._just_drive():
		h.flow = 1.0 - smoothstep(float(DRIES[0]) - 6.0, DRIES[0], h.t)
	elif h.end_len == INF:  # (on an open road you never come by it again)
		var lap: float = g.city.way.size() * 14.0
		h.flow = 1.0 - smoothstep(LASTS[0], LASTS[1], (driven - h.from) / lap)
	if h.flow <= 0.0 and (h.lights.is_empty() or not _in_sight(h.p)):  # (its light goes out unseen)
		h.runs = false
		_dark(h)


func _fly(h: Spot, delta: float) -> void:
	var b := h.piece
	var p: Vector2 = b["p"]
	var v: Vector2 = b["v"]
	var to := p + v * delta
	if _in_wall(to, b["z"]):
		v = -v * 0.3
		to = p
	b["p"] = to
	b["vz"] = float(b["vz"]) - 250.0 * delta
	b["z"] = float(b["z"]) + float(b["vz"]) * delta
	b["spin"] = float(b["spin"]) + float(b["w"]) * delta
	if float(b["z"]) <= 0.0:
		b["z"] = 0.0
		if absf(float(b["vz"])) > 45.0:
			b["vz"] = -float(b["vz"]) * 0.36
			v *= 0.72
			b["w"] = float(b["w"]) * 0.6
			if absf(float(b["vz"])) > 30.0:
				g.hit_sound("metal", to, 0.15)
		else:
			b["vz"] = 0.0
			v = v.move_toward(Vector2.ZERO, 260.0 * delta)
			# it comes to lie on its side
			var spin: float = b["spin"]
			var side := (roundf(spin / PI - 0.5) + 0.5) * PI
			b["spin"] = lerpf(spin, side, 1.0 - exp(-delta * 9.0))
			b["w"] = 0.0
			if v.length() < 2.0 and absf(spin - side) < 0.03:
				b["lies"] = true
				(b["node"] as Node).reparent(floor_, false)
	b["v"] = v
	var n: Node2D = b["node"]
	n.position = to
	var low := 3.5 * absf(sin(float(b["spin"])))  # (on its side it lies lower)
	var m: ShaderMaterial = n.material
	m.set_shader_parameter("spin", b["spin"])
	m.set_shader_parameter("base", (0.0 if h.end_len == INF else g.depth.height_at(to)) + float(b["z"]) - low)


func _in_wall(p: Vector2, z: float) -> bool:
	if _map() == "winter":
		return g.land.room(p) < 5.0
	for it: Dictionary in g.roadside._around(p, 6.0):
		if it["solid"] and z < float(it["h"]) and Geometry2D.is_point_in_polygon(p, it["foot"]):
			return true
	return false


## Water thrown up at p: all round as a hydrant breaks or is driven over (`crown`), else to both sides of a car heading for a.
func _throw(crown: bool, p: Vector2, a: float, wide: float, tall: float, carry: Vector2, base: float, low := false) -> void:
	if bursts.is_empty() or not _in_sight(p):
		return
	var to: Dictionary = bursts[0]
	for b in bursts:
		if float(b["t"]) < 0.0:
			to = b
			break
		if float(b["t"]) / float(b["long"]) > float(to["t"]) / float(to["long"]):
			to = b  # (none free: the one nearest its end)
	var n: MeshInstance2D = to["n"]
	var m: ShaderMaterial = n.material
	to["t"] = 0.02
	to["long"] = (370.0 if crown else 160.0) * tall / 270.0 + 0.2
	var on := behind if low else high if crown else floor_  # (what a wheel throws comes out from under the car)
	if n.get_parent() != on:
		n.reparent(on, false)
	n.mesh = shapes["crown" if crown else "wing"]
	n.position = p
	n.visible = true
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("age", 0.02)
	m.set_shader_parameter("aim", Vector2.from_angle(a) * wide)
	m.set_shader_parameter("start", 4.0 if crown else 13.0)
	m.set_shader_parameter("high", tall)
	m.set_shader_parameter("carry", carry)
	if not g.depth.mats.has(m):
		g.depth.mats.append(m)


## What is in the air goes on.
func _fall(delta: float) -> void:
	for b in bursts:
		if float(b["t"]) < 0.0:
			continue
		b["t"] = float(b["t"]) + delta
		var n: MeshInstance2D = b["n"]
		if float(b["t"]) > float(b["long"]):
			_land(b)
		else:
			(n.material as ShaderMaterial).set_shader_parameter("age", b["t"])


func _land(b: Dictionary) -> void:
	b["t"] = -1.0
	(b["n"] as Node2D).visible = false
	g.depth.mats.erase((b["n"] as Node2D).material)


## A car in the water throws it out to both sides, the faster the further; as it goes in, the most. `who` keeps when it last did.
func _wade(who: Dictionary, p: Vector2, a: float, fast: float, delta: float, yours: bool) -> void:
	var was: bool = who.get("wades", false)
	who["wades"] = who["in"]
	who["next"] = float(who.get("next", 0.0)) - delta
	if not who["in"] or fast < 70.0:
		return
	var k := clampf(fast / 330.0, 0.2, 1.1)
	if not was and g.clock - float(who.get("splash", -9.0)) > 0.7:
		who["splash"] = g.clock
		who["next"] = 0.0
		if yours:
			g._play("wade", lerpf(-13.0, -4.0, k), lerpf(1.1, 0.95, k))
			Game.vibrate(12)
		elif p.distance_squared_to(g.pos) < HEARD * HEARD:
			g._play_at("wade", p, lerpf(-14.0, -6.0, k))
		k *= 1.35
	if float(who["next"]) <= 0.0:
		who["next"] = EVERY
		var f := Vector2.from_angle(a)
		var big := lerpf(0.55, 1.0, k)
		_throw(false, p + f * 14.0, a, big, big, f * fast * 0.45, _height(p))


func _height(p: Vector2) -> float:
	return 0.0 if g.roams else g.depth.height_at(p)


# ---------------------------------------------------------------- the grip

## Whether there is water at p now.
func wet_at(p: Vector2) -> bool:
	for h in spots:
		if h.t < 0.0 or h.p.distance_squared_to(p) > 122500.0:
			continue
		var best := INF
		var x := 0.0
		var y := 0.0
		for i in h.line.size() - 1:
			var a := h.line[i]
			var u := h.line[i + 1] - a
			var k := clampf((p - a).dot(u) / maxf(0.01, u.length_squared()), 0.0, 1.0)
			var d := p.distance_squared_to(a + u * k)
			if d < best:
				best = d
				x = FROM + (i + k) * CELL
				y = signf((p - a - u * k).dot(h.outs[i])) * sqrt(d)
		var c := Vector2i(floori(x + 160.0), floori(y + 96.0))
		var im := fields[_seed(h)]
		if c.x < 0 or c.y < 0 or c.x >= im.get_width() or c.y >= im.get_height():
			continue
		var q := im.get_pixelv(c)
		if (q.r if y >= 0.0 or h.style == "airport" else q.g) * 128.0 < _reach(h.t):
			return true
	return false


## How much of its grip a car has lost (0 none .. 1 all of it): `who` keeps when its tyres were last in the water.
func _hold(who: Dictionary, wheels: Array, delta: float, grounded := true) -> float:
	delta = maxf(delta, g.clock - float(who.get("at", g.clock)))  # (they dry while it is carried back or parked, too)
	who["at"] = g.clock
	who["in"] = grounded and (wet_at(wheels[0]) or wet_at(wheels[1]))
	who["left"] = DRY_IN if who["in"] else float(who["left"]) - delta
	var left: float = who["left"]
	var want := 1.0 if left > 0.0 else 1.0 - smoothstep(0.0, GRIP_BACK, -left)
	who["hold"] = minf(want, float(who["hold"]) + delta / 0.12)
	return who["hold"]


## Your car, before it is steered. In just drive it keeps its grip.
func mine_now(delta: float) -> float:
	if not _any_wet() and float(mine["left"]) < -GRIP_BACK:
		mine["hold"] = 0.0
		mine["in"] = false
		return 0.0
	_hold(mine, g._wheels(), delta, _on_ground())
	_wade(mine, g.pos, g.heading, g.speed, delta, true)
	if g._just_drive():
		mine["hold"] = 0.0
	return mine["hold"]


## Another's (rival.gd), which it is told of.
func other_now(at: Object, wheels: Array, delta: float) -> float:
	if not others.has(at):
		if not _any_wet() or not wet_at(wheels[0]) and not wet_at(wheels[1]):
			return 0.0
		others[at] = DRY.duplicate()
	var hold := _hold(others[at], wheels, delta)
	_wade(others[at], at.pos, at.heading, at.speed, delta, false)
	if float(others[at]["left"]) < -GRIP_BACK:
		others.erase(at)  # (dry again)
	return hold


func _any_wet() -> bool:
	for h in spots:
		if h.t >= 0.0:
			return true
	return false


## The car's numbers on wet tyres.
func handling(hd: Dictionary) -> Dictionary:
	var k: float = mine["hold"]
	if k <= 0.0:
		return hd
	soft.merge(hd, true)
	for key: String in ["FLOW_TURN", "SPRING", "DAMP", "SCRUB"]:
		soft[key] = float(hd[key]) * lerpf(1.0, WET[key], k)
	soft["FLOW_ANGLE"] = [float(hd["FLOW_ANGLE"][0]) + WET["deeper"] * k, float(hd["FLOW_ANGLE"][1]) + WET["deeper"] * k]
	return soft


## The colour of the tracks wet tyres leave (none of it: they are dry).
func track(who: Dictionary) -> Color:
	var left: float = who["left"]
	if left <= -GRIP_BACK or who.get("in", false):
		return Color(0, 0, 0, 0)
	return Color(TRACK, TRACK.a * lerpf(TRACK_END, 1.0, clampf((left + GRIP_BACK) / (DRY_IN + GRIP_BACK), 0.0, 1.0)))


# ---------------------------------------------------------------- over again

func _off(n: Node) -> void:
	if n != null and is_instance_valid(n):
		g.depth.mats.erase((n as CanvasItem).material)
		n.queue_free()


## After dark the water shows by a soft pale light (once it stands).
func _light(h: Spot) -> void:
	for e: Array in [[50.0, 90.0, 0.8], [105.0, 100.0, 1.6]]:
		g.night.lamp(h.p, e[0], LIGHT * float(e[2]), e[1], h.end_len + 1800.0 if h.end_len < INF else INF, "sign")
		h.lights.append(g.night.lamps[-1])


## The light its water gave is put out.
func _dark(h: Spot) -> void:
	if g.night != null and not h.lights.is_empty():
		var known: Array = []
		for l: Dictionary in h.lights:
			for k in range(g.night.lamps.size() - 1, -1, -1):
				if is_same(g.night.lamps[k], l):
					g.night.lamps.remove_at(k)
					if k < g.night.glow.taken:
						known.append(l)
						g.night.glow.taken -= 1
					break
		g.night.glow.taken += known.size()  # (drop takes them off itself)
		if not known.is_empty():
			g.night.glow.drop(known)
	h.lights.clear()


## What came of the hit is taken away.
func _clean(h: Spot) -> void:
	for n: Node in [h.jet, h.drops, h.stump, h.pool, h.piece.get("node")]:
		_off(n)
	h.jet = null
	h.drops = null
	h.stump = null
	h.pool = null
	h.piece = {}
	h.runs = false
	h.t = -1.0
	h.drawn = -1.0
	_dark(h)


func _gone(h: Spot) -> void:
	_clean(h)
	if h.stands != null:
		for n: Node in h.stands.get_children():
			g.depth.mats.erase((n as CanvasItem).material)
		h.stands.queue_free()
	for n: Node in h.posts:
		_off(n)


## A new run on the same map: all stand again, and the ground is dry.
func again() -> void:
	mine = DRY.duplicate()
	others.clear()
	for h in spots:
		if h.t >= 0.0:
			_clean(h)
			_stand(h)
			_show_near(h)
	moving = []
	for b in bursts:
		if float(b["t"]) >= 0.0:
			_land(b)
	_hiss()
