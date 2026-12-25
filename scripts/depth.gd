extends Node
## Real height on the flat page (docs/depth-plan.md). Nothing in the game's logic moves: the track,
## drifting, collisions, points and notes all stay on the flat map. Only the drawing changes: every point
## of the world is drawn as a camera at height `cam_d` above the car would see it. Something level with
## the car stays where it is; higher things come nearer the camera (bigger, sliding past faster), lower
## things fall away (smaller, slower). That parallax is what makes a climb, a drop or a bridge felt.
##
## Heights: the ground is a smooth hill field (a seamless noise tile, the same numbers on the CPU and in the
## shader), as strong as the district wants (flat in town, rolling on the highway, real climbs in the pass).
## Decks (overpasses, bridges, the track crossing itself) are raised above it by their own materials.
## One small vertex shader on the world does the projection; the car's own height and its jumps are
## handled in drift.gd with height_at().

const Kit = preload("res://scripts/street_kit.gd")
const TILE_WORLD := 9000.0  # world px one noise tile covers (hills a few thousand px across)
const NOISE_PX := 256
const AMPS := {"downtown": 0.0, "docks": 0.0, "industrial": 0.0, "highway": 70.0, "pass": 150.0, "suburb": 0.0}
const RAMP := 500.0  # a district's hills fade in and out over this much (world y) either side of where it starts
const MAX_PTS := 8

var g: Node  # drift.gd
var noise_img: Image
var noise_tex: ImageTexture
var mats: Array[ShaderMaterial] = []  # every material that projects (their parameters are kept in step)
var _sent := {}  # what update() last sent them, by name,
var _sent_mats: Array[ShaderMaterial] = []  # and to which
var ground_mat: ShaderMaterial  # the world's own (and every child that has no material of its own)
var premul_mat: ShaderMaterial  # baked pictures (their colour is already multiplied by alpha)
var uvh_mat: ShaderMaterial  # things that stand up off the ground (their height in UV.x)
var abs_mat: ShaderMaterial  # big structures: their height in UV.x is absolute (cheap: no hills, rivers or pages)
var hole_mat: ShaderMaterial  # on the layer over the car: a soft see-through patch round the car while under something
var holes: Array = []  # [centre, radius, end_len]: places (a big bridge's towers) where the patch opens round the car
var rivers: Array = []  # {c, v, rn, depth, hb, road_half, half_len, end_len}: gorges cut across the road
var spans: Array = []  # {line, half, reach, box, end_len}: the raised roads as known from the moment they are planned (covers)
var decks: Array = []  # {node, end_len, under: Callable(car pos) -> bool}: raised things drawn over the car
var cam_d := 1100.0  # the camera's height above the car (lower: stronger effect); dev setting
var hills := 1.0  # 0 while the menu lies over the road: its paper is level, whatever the road under it does
var strength := 1.0  # 0 turns the projection off
var cam_h := 0.0  # the ground height the camera follows (eased), where things are drawn at their own size
var amp_pts := PackedVector2Array()  # (world y, amplitude), y going down the list = further up the page
var _y_of := {}  # chapter start length -> world y (once the road there exists)
const HUMP_R := 140.0
## How a point of the world at height h is seen (2026-12-13): by an eye `cam_d` px away that looks down at
## `focus` at `pitch` (cos, sin; straight down: 0, 1), with the place turned by `turn` (cos, sin). Straight down and
## not turned it is the plain parallax there was before. `spread` undoes the camera node's own zoom, which is set
## wider than what is seen, so that nothing the slant brings into view has been left out (drift.gd _aim).
const SEEN := """
uniform vec2 focus;
uniform float cam_h;
uniform float cam_d = 1100.0;
uniform float strength = 1.0;
uniform vec2 turn = vec2(1.0, 0.0);
uniform vec2 pitch = vec2(0.0, 1.0);
uniform vec2 spread = vec2(1.0, 1.0);

vec2 seen(vec2 w, float h) {
	vec2 d = w - focus;
	vec2 v = vec2(d.x * turn.x + d.y * turn.y, d.y * turn.x - d.x * turn.y);
	float up = (h - cam_h) * strength;
	float k = cam_d / max(cam_d - v.y * pitch.x - up * pitch.y, cam_d * 0.12);
	return focus + vec2(v.x, v.y * pitch.y - up * pitch.x) * k * spread;
}
"""
## What is drawn by height (bridges, the dam, the hills, the gorge) is ink and watercolour too (2026-12-13): a face is
## paper with a wash of its colour, hatched the more the darker it is; a line (UV.y from 2 to 4 across it) is a brush
## stroke whose width comes and goes.
const INKED := """
uniform sampler2DArray ink : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void fragment() {
	vec4 c = COLOR;
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float strong = max(c.r, max(c.g, c.b));
	vec2 q = vec2(at.x * 0.8 + at.y * 0.6, at.z + at.y * 0.8 - at.x * 0.6);
	float g = texture(ink, vec3(q / 230.0, 10.0)).g;
	vec3 deep = clamp(mix(vec3(lum), c.rgb, 1.35), 0.0, 1.0);
	if (UV.y > 1.5) {
		float a = abs(UV.y - 3.0);
		float edge = 0.4 + 0.55 * texture(ink, vec3(q / 70.0, 0.0)).g;
		float soft = fwidth(UV.y) * 0.8 + 0.02;
		COLOR = vec4(strong < 0.42 ? vec3(0.15, 0.15, 0.19) : deep, min(1.0, c.a * 1.3) * (1.0 - smoothstep(edge - soft, edge + soft, a)));
	} else if (c.a < 0.2) {
		COLOR = vec4(c.rgb, c.a * (0.7 + g));
	} else if (strong < 0.42) {
		COLOR = vec4(mix(deep, vec3(0.15, 0.15, 0.19), 0.35 + 0.3 * g), c.a);
	} else {
		vec2 l = texture(ink, vec3(q / 150.0 + 0.37, 3.0)).rg;
		float shade = clamp((0.95 - strong) * 2.0, 0.0, 1.0);
		float one = smoothstep(-0.13, 0.13, l.r - 1.14 + shade * 0.95);
		float two = smoothstep(-0.13, 0.13, l.g - 1.14 + (shade - 0.5) * 1.1);
		COLOR = vec4(mix(mix(vec3(0.978, 0.973, 0.957), deep, clamp(0.42 + g * 0.5 + shade * 0.15, 0.0, 1.0)), vec3(0.15, 0.15, 0.19), max(one, two) * 0.62), c.a);
	}
}
"""
var eye_d := 1100.0  # the eye's distance now (cam_d, or the slanted camera's own)
var turn := Vector2(1.0, 0.0)
var pitch := Vector2(0.0, 1.0)
var spread := Vector2.ONE
var focus_now := Vector2.ZERO
const SHADE := Color(0.16, 0.17, 0.24, 0.2)  # what a deck overhead throws on the ground
const PAGE_STEP := 12.0  # how thick a sheet is drawn: its edge is a step down onto the next one
var _seams_near: Array = []
static var _no_line := PackedVector2Array()  # (a river that isn't there)
static var _no_path := PackedVector2Array()
var _rv_near: Array = []  # the rivers the shader knows about (the CPU uses the same ones)
var flats: Array = []  # [centre, radius, end_len]: where the hills give way to a big structure's own level
var humps: Array = []
var _humps_near: Array = []  # the crests the shader has now (the 4 nearest)  # [world pos, height]: short sharp crests where a fast car leaves the ground for a moment


## mode: "ground" (the ground's height), "lift" (plus a rise round a point: the upper road where the track
## crosses itself), "uvh" (plus a height carried in each corner's UV.x, in thousands of px: decks, piers,
## railings, anything that stands up off the ground).
const Looks = preload("res://scripts/looks.gd")


static func shader_code(premul: bool, mode: String) -> String:
	var extra := ""
	var inked := mode == "uvh" or mode == "gorge"
	var keep := "smoothstep(riv_c[i].x, riv_c[i].x + 14.0, road_dist(w, i * 16))"
	if mode == "lift" or mode == "trail":
		extra = "h += lift_h * (1.0 - smoothstep(lift_r0, lift_r1, distance(w, lift_c)));"
	elif mode == "uvh":
		extra = "h += UV.x * 1000.0;"
	elif mode == "gorge":
		keep = "1.0"  # (the river and the gorge's sides: cut down under the bridge too)
	return """shader_type canvas_item;
render_mode %s;
%s
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float tile_world = 9000.0;
uniform vec2 amps[8];
uniform int amp_n = 0;
uniform vec2 lift_c;
uniform float lift_h = 0.0;
uniform float lift_r0 = 0.0;
uniform float lift_r1 = 1.0;
uniform vec3 flats[2];  // (x, y, r): the hills fade out within r (and over 700 more) of a big structure
uniform vec3 humps[4];
uniform float hump_r = 140.0;
uniform float hills = 1.0;
uniform vec4 riv_a[2];
uniform vec4 riv_b[2];
uniform vec4 riv_c[2];
uniform vec2 riv_road[32];
uniform vec2 riv_path[64];  // each river's course: 32 points (see street.gd _river_path)
uniform vec4 seams[2];  // page edges near the camera: (y, x0, x1, step); the sheet ending there lies on top  // each river's road over the gorge: 16 points (the bridge follows it)
uniform vec4 riv_box[2];  // each river's reach: its course's box grown by the gorge's width (outside, it cuts nothing)
uniform int riv_n = 0;

float road_dist(vec2 p, int base) {
	float best = 1e9;
	for (int k = 0; k < 15; k++) {
		vec2 a = riv_road[base + k];
		vec2 b = riv_road[base + k + 1];
		vec2 ab = b - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
		best = min(best, distance(p, a + ab * t));
	}
	return best;
}

float path_dist(vec2 p, int base) {
	float best = 1e9;
	for (int k = 0; k < 31; k++) {
		vec2 a = riv_path[base + k];
		vec2 b = riv_path[base + k + 1];
		vec2 ab = b - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
		best = min(best, distance(p, a + ab * t));
	}
	return best;
}

float amp_at(float y) {
	if (amp_n == 0) { return 0.0; }
	if (y >= amps[0].x) { return amps[0].y; }
	for (int i = 0; i < 7; i++) {
		if (i + 1 >= amp_n) { break; }
		if (y >= amps[i + 1].x) {
			float t = (y - amps[i].x) / (amps[i + 1].x - amps[i].x);
			return mix(amps[i].y, amps[i + 1].y, clamp(t, 0.0, 1.0));
		}
	}
	return amps[amp_n - 1].y;
}

void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float fl = 1.0;
	for (int i = 0; i < 2; i++) {
		if (flats[i].z > 0.0) { fl *= smoothstep(flats[i].z, flats[i].z + 700.0, distance(w, flats[i].xy)); }
	}
	float h = amp_at(w.y) * fl * (textureLod(noise, w / tile_world, 0.0).r * 2.0 - 1.0);
	for (int i = 0; i < 4; i++) {
		vec2 dd = (w - humps[i].xy) / hump_r;
		h += fl * humps[i].z * exp(-dot(dd, dd));
	}
	for (int i = 0; i < 2; i++) {
		if (i >= riv_n) { break; }
		// (outside its reach the cut is exactly 0: skipped, so the 46 segment distances below are only worked
		// out near the river; on the phone every vertex on screen did them, and the gorge ran at ~45 fps)
		if (w.x < riv_box[i].x || w.y < riv_box[i].y || w.x > riv_box[i].z || w.y > riv_box[i].w) { continue; }
		vec2 c = riv_a[i].xy;
		vec2 v = riv_a[i].zw;
		vec2 vn = vec2(-v.y, v.x);
		float prof = 1.0 - smoothstep(riv_b[i].y, riv_b[i].y + 110.0, path_dist(w, i * 32));
		if (prof <= 0.0) { continue; }
		float fade = smoothstep(0.0, 300.0, min(distance(w, riv_path[i * 32]), distance(w, riv_path[i * 32 + 31])));
		float keep = %s;
		h -= riv_b[i].x * prof * fade * keep;
	}
	for (int i = 0; i < 2; i++) {
		float dy = w.y - seams[i].x;
		float inx = step(seams[i].y, w.x) * step(w.x, seams[i].z);
		h += fl * seams[i].w * inx * smoothstep(-3.0, 3.0, dy) * (1.0 - smoothstep(0.0, 300.0, dy));
	}
	h *= hills;
	%s
	VERTEX = (inverse(MODEL_MATRIX) * vec4(seen(w, h), 0.0, 1.0)).xy;
}
""" % ["blend_premul_alpha" if premul else "blend_mix", SEEN + (INKED if inked else ""), keep, extra + ("\n\tat = vec3(w, h);" if inked else "")] + (Looks.TINT_CODE if mode == "trail" else "")


func setup(game: Node) -> void:
	g = game
	var fn := FastNoiseLite.new()
	fn.seed = randi()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.006
	fn.fractal_octaves = 2
	noise_img = fn.get_seamless_image(NOISE_PX, NOISE_PX, false, false, 0.1, true)
	noise_img.convert(Image.FORMAT_RH)  # (half float: filterable on every GLES3 phone; 32-bit float often isn't)
	# stretch the values to fill 0..1, so the amplitudes mean what they say
	var lo := INF
	var hi := -INF
	for y in NOISE_PX:
		for x in NOISE_PX:
			var v := noise_img.get_pixel(x, y).r
			lo = minf(lo, v)
			hi = maxf(hi, v)
	for y in NOISE_PX:
		for x in NOISE_PX:
			noise_img.set_pixel(x, y, Color((noise_img.get_pixel(x, y).r - lo) / maxf(0.001, hi - lo), 0, 0))
	noise_tex = ImageTexture.create_from_image(noise_img)
	ground_mat = make_material(false, "ground")
	premul_mat = make_material(true, "ground")
	uvh_mat = make_material(false, "uvh")
	gorge_mat = make_material(false, "gorge")
	# Warm-up: the river's and the crossing's projections compile the first time something is drawn through
	# them (100-350 ms on a phone, mid-drive). A tiny invisible drawing through each, from the start.
	var lift_warm := make_material(false, "lift")
	for wm in [gorge_mat, lift_warm]:
		var wn := Node2D.new()
		wn.material = wm
		wn.draw.connect(func():
			wn.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(2, 0), Vector2(0, 2)]), Color(1, 1, 1, 0.004))
			wn.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(2, 1), Vector2(3, 3)]), Color(1, 1, 1, 0.004), 1.0, true)
			wn.draw_multiline(PackedVector2Array([Vector2.ZERO, Vector2(1, 1)]), Color(1, 1, 1, 0.004), 1.0))
		g.world.add_child(wn)
		RenderingServer.canvas_item_set_custom_rect(wn.get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))
	forget(lift_warm)
	abs_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;" + SEEN + INKED + """
uniform float level = 0.0;  // (added to every height: flat drawings lying at one height, boats on the water)
void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float h = UV.x * 1000.0 + level;  // its own height, absolute (a big structure stands where the hills are flat)
	at = vec3(w, h);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(seen(w, h), 0.0, 1.0)).xy;
}
"""
	abs_mat.shader = sh
	abs_mat.set_shader_parameter("ink", load("res://art/ink/ink.png"))
	mats.append(abs_mat)
	hole_mat = ShaderMaterial.new()
	var hs := Shader.new()
	hs.code = """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 hole;
uniform float r0 = 40.0;
uniform float r1 = 90.0;
uniform float strength = 0.0;
void fragment() {
	vec4 c = textureLod(screen_tex, SCREEN_UV, 0.0) * COLOR;
	float d = distance(FRAGCOORD.xy, hole);
	c.a *= mix(1.0, mix(0.3, 1.0, smoothstep(r0, r1, d)), strength);
	COLOR = c;
}
"""
	hole_mat.shader = hs


var _shaders := {}  # one Shader per kind: a material made later reuses it (a new Shader compiles anew: a stall)
var gorge_mat: ShaderMaterial  # every river shares this (one each grew the per-frame list for good)


func make_material(premul: bool, mode: String) -> ShaderMaterial:
	var key := "%s/%s" % [premul, mode]
	if not _shaders.has(key):
		var nsh := Shader.new()
		nsh.code = shader_code(premul, mode)
		_shaders[key] = nsh
	var sh: Shader = _shaders[key]
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise", noise_tex)
	m.set_shader_parameter("tile_world", TILE_WORLD)
	if mode == "uvh" or mode == "gorge":
		m.set_shader_parameter("ink", load("res://art/ink/ink.png"))
	mats.append(m)
	return m


func forget(m: ShaderMaterial) -> void:
	mats.erase(m)


## The ground's height at a world point (the same numbers the shader uses).
## 0 inside a big set piece's level ground, 1 well away from it.
func flat_k(p: Vector2) -> float:
	var f := 1.0
	for fz in flats:
		f *= smoothstep(float(fz[1]), float(fz[1]) + 700.0, p.distance_to(fz[0]))
	return f


func height_at(p: Vector2) -> float:
	# round a big set piece (drawn at its own fixed level) the ground is level: no hills, crests, page steps
	# there (they made the car hop and the camera bob all the way across the big bridge)
	var f := 1.0
	for fz in flats:
		f *= smoothstep(float(fz[1]), float(fz[1]) + 700.0, p.distance_to(fz[0]))
	var hu := 0.0
	for hp in _humps_near:
		var dd: Vector2 = (p - Vector2(hp[0])) / HUMP_R
		hu += float(hp[1]) * exp(-dd.length_squared())
	hu = (hu + _paper(p)) * f - _carve(p)
	var a := amp_at(p.y) * f
	if a == 0.0:
		return hu
	var u := p.x / TILE_WORLD * NOISE_PX - 0.5
	var v := p.y / TILE_WORLD * NOISE_PX - 0.5
	var x0 := floori(u)
	var y0 := floori(v)
	var fx := u - x0
	var fy := v - y0
	var s00 := noise_img.get_pixel(posmod(x0, NOISE_PX), posmod(y0, NOISE_PX)).r
	var s10 := noise_img.get_pixel(posmod(x0 + 1, NOISE_PX), posmod(y0, NOISE_PX)).r
	var s01 := noise_img.get_pixel(posmod(x0, NOISE_PX), posmod(y0 + 1, NOISE_PX)).r
	var s11 := noise_img.get_pixel(posmod(x0 + 1, NOISE_PX), posmod(y0 + 1, NOISE_PX)).r
	var n := lerpf(lerpf(s00, s10, fx), lerpf(s01, s11, fx), fy)
	return a * (n * 2.0 - 1.0) + hu


func amp_at(y: float) -> float:
	var n := amp_pts.size()
	if n == 0:
		return 0.0
	if y >= amp_pts[0].x:
		return amp_pts[0].y
	for i in n - 1:
		if y >= amp_pts[i + 1].x:
			var t := (y - amp_pts[i].x) / (amp_pts[i + 1].x - amp_pts[i].x)
			return lerpf(amp_pts[i].y, amp_pts[i + 1].y, clampf(t, 0.0, 1.0))
	return amp_pts[n - 1].y


## Where each district's hills begin and end, in world y (the road heads up the page, so y falls as it
## goes on): a ramp of RAMP either side of each change. Only the changes near the car are kept.
func _amps() -> void:
	var chs: Array = g.street.chapters
	var lens: PackedFloat32Array = g.lens
	var pts := PackedVector2Array()
	var prev := -1.0
	for ch in chs:
		var a := float(AMPS.get(ch[1], 0.0))
		var l := float(ch[0])
		if l == -INF:  # flat at the start (the meet, the start line), the district's hills after
			pts.append(Vector2(INF, 0.0))
			pts.append(Vector2(-300.0, 0.0))
			pts.append(Vector2(-1300.0, a))
			prev = a
			continue
		if not _y_of.has(l):
			if lens.size() == 0 or l > lens[lens.size() - 1]:
				break  # (not laid yet)
			var i := clampi(int((l - lens[0]) / g.STEP), 0, lens.size() - 1)
			_y_of[l] = g.road[i].y
		var y: float = minf(_y_of[l], pts[pts.size() - 1].x - RAMP * 2.0 - 2.0) if pts.size() > 0 else float(_y_of[l])
		pts.append(Vector2(y + RAMP, prev))
		pts.append(Vector2(y - RAMP, a))
		prev = a
	# keep the stretch round the car, at most MAX_PTS points
	var car_y: float = g.pos.y
	while pts.size() > MAX_PTS and pts.size() > 2 and pts[2].x > car_y + 4000.0:
		pts.remove_at(0)
	if pts.size() > MAX_PTS:
		pts.resize(MAX_PTS)
	if pts.size() > 0 and pts[0].x == INF:
		pts[0].x = 1e9
	amp_pts = pts


## The ground as it will be when the car gets there, for what is built ahead of it: the hills worked out now (at a
## run's start they were not yet, and everything built then stood at height 0 under or over the hills) and every crest.
func settle() -> void:
	_amps()
	_humps_near = humps


## Every frame: where the camera looks, the height it follows, and the same numbers into every material.
func update(delta: float, focus: Vector2, car_ground: float) -> void:
	_amps()
	focus_now = focus
	cam_h += (car_ground - cam_h) * (1.0 - exp(-delta * 4.0))
	var near: Array = humps.filter(func(hp): return Vector2(hp[0]).distance_to(focus) < 2600.0)
	# the shader takes the 4 nearest crests and 2 nearest rivers: the ground's height here uses exactly those
	# (it summed every one, so with more near the car rode a crest or a gorge nobody could see)
	near.sort_custom(func(x, y): return Vector2(x[0]).distance_to(focus) < Vector2(y[0]).distance_to(focus))
	near = near.slice(0, 4)
	_humps_near = near
	var hv := PackedVector3Array()
	for k in 4:
		if k < near.size():
			hv.append(Vector3(Vector2(near[k][0]).x, Vector2(near[k][0]).y, float(near[k][1])))
		else:
			hv.append(Vector3(0, 0, 0))
	var rv: Array = rivers.filter(func(r): return Vector2(r["c"]).distance_to(focus) < float(r["half_len"]) + 2500.0)
	rv.sort_custom(func(x, y): return Vector2(x["c"]).distance_to(focus) < Vector2(y["c"]).distance_to(focus))
	rv = rv.slice(0, 2)
	var ra := PackedVector4Array()
	var rb := PackedVector4Array()
	var rc := PackedVector4Array()
	var rl := PackedVector2Array()
	var rp := PackedVector2Array()
	var rbox := PackedVector4Array()
	for k in 2:
		if k < rv.size():
			var r: Dictionary = rv[k]
			var pb := Rect2(Vector2(r["path"][0]), Vector2.ZERO)
			for q in (r["path"] as PackedVector2Array):
				pb = pb.expand(q)
			pb = pb.grow(float(r["hb"]) + 111.0)  # (where prof reaches 0)
			rbox.append(Vector4(pb.position.x, pb.position.y, pb.end.x, pb.end.y))
			ra.append(Vector4(r["c"].x, r["c"].y, r["v"].x, r["v"].y))
			rb.append(Vector4(r["depth"], r["hb"], r["rn"].x, r["rn"].y))
			rc.append(Vector4(r["road_half"], r["half_len"], 0, 0))
			rl.append_array(r["line"])
			rp.append_array(r["path"])
		else:
			ra.append(Vector4.ZERO)
			rb.append(Vector4.ZERO)
			rbox.append(Vector4.ZERO)
			rc.append(Vector4.ZERO)
			if _no_line.is_empty():  # (made once: a map has mostly no river near)
				_no_line.resize(16)
				_no_line.fill(Vector2(1e7, 1e7))
				_no_path.resize(32)
				_no_path.fill(Vector2(1e7, 1e7))
			rl.append_array(_no_line)
			rp.append_array(_no_path)
	_rv_near = rv
	# the page edges near the camera
	var near_seams: Array = (g.seams as Array).filter(func(sm): return absf(float(sm["y"]) - focus.y) < 2200.0)
	near_seams.sort_custom(func(a, b): return absf(float(a["y"]) - focus.y) < absf(float(b["y"]) - focus.y))
	var sv := PackedVector4Array()
	_seams_near = []
	for k in 2:
		if k < near_seams.size():
			var sm: Dictionary = near_seams[k]
			sv.append(Vector4(sm["y"], sm["x0"], sm["x1"], PAGE_STEP))
			_seams_near.append(sm)
		else:
			sv.append(Vector4(0, 0, 0, 0))
	var fv := PackedVector3Array()
	var fnear: Array = flats.filter(func(fz): return Vector2(fz[0]).distance_to(focus) < float(fz[1]) + 4000.0)
	fnear.sort_custom(func(x, y): return Vector2(x[0]).distance_to(focus) - float(x[1]) < Vector2(y[0]).distance_to(focus) - float(y[1]))  # (the two that matter here)
	for k in 2:
		fv.append(Vector3(fnear[k][0].x, fnear[k][0].y, fnear[k][1]) if k < fnear.size() else Vector3.ZERO)
	var padded := amp_pts.duplicate()
	padded.resize(MAX_PTS)
	var vals := {"focus": focus, "cam_h": cam_h, "cam_d": eye_d, "turn": turn, "pitch": pitch, "spread": spread,
		"strength": strength, "hills": hills, "amps": padded, "amp_n": amp_pts.size(), "humps": hv, "flats": fv,
		"hump_r": HUMP_R, "riv_a": ra, "riv_b": rb, "riv_c": rc, "riv_road": rl, "riv_path": rp, "riv_box": rbox,
		"seams": sv, "riv_n": mini(2, rv.size())}
	# only what changed is sent (all 21 went to every material every frame, the long lists included: a few ms a
	# frame on the phone), and everything to a material that is new in the list
	var fresh: Array[ShaderMaterial] = []
	if mats != _sent_mats:
		var had := {}
		for m in _sent_mats:
			had[m] = true
		for m in mats:
			if not had.has(m):
				fresh.append(m)
		_sent_mats = mats.duplicate()
	for key: String in vals:
		var v = vals[key]
		if not _sent.has(key) or typeof(_sent[key]) != typeof(v) or _sent[key] != v:
			_sent[key] = v
			for m in mats:
				m.set_shader_parameter(key, v)
		else:
			for m in fresh:
				m.set_shader_parameter(key, v)


## Where a point at height h is drawn (world px before the camera node): the same sum as the shader's.
func seen(w: Vector2, h: float) -> Vector2:
	var d := w - focus_now
	var v := Vector2(d.x * turn.x + d.y * turn.y, d.y * turn.x - d.x * turn.y)
	var up := (h - cam_h) * strength
	var k := eye_d / maxf(eye_d - v.y * pitch.x - up * pitch.y, eye_d * 0.12)
	return focus_now + Vector2(v.x, v.y * pitch.y - up * pitch.x) * k * spread


## The place on the ground that is seen at q (the other way round of `seen`), where the ground is `up` above the camera's level.
func under(q: Vector2, up := 0.0) -> Vector2:
	var y := (q.y - focus_now.y) / spread.y
	y = (y * (eye_d - up * pitch.y) + eye_d * up * pitch.x) / maxf(pitch.y * eye_d + y * pitch.x, 0.05 * eye_d)
	var x := (q.x - focus_now.x) / spread.x * (eye_d - y * pitch.x - up * pitch.y) / eye_d
	return focus_now + Vector2(x * turn.x - y * turn.y, x * turn.y + y * turn.x)


## Where something drawn at height 0 has to be put to be seen where w, h up, is seen (the other way round of `seen`).
func put(w: Vector2, h: float) -> Vector2:
	var d := w - focus_now
	var x := d.x * turn.x + d.y * turn.y
	var y := d.y * turn.x - d.x * turn.y
	var up := (h - cam_h) * strength
	var low := -cam_h * strength
	var k := 1.0 / maxf(eye_d - y * pitch.x - up * pitch.y, eye_d * 0.12)
	var b := (y * pitch.y - up * pitch.x) * k
	y = (b * (eye_d - low * pitch.y) + low * pitch.x) / maxf(0.05, pitch.y + b * pitch.x)
	x *= k * maxf(eye_d - y * pitch.x - low * pitch.y, eye_d * 0.12)
	return focus_now + Vector2(x * turn.x - y * turn.y, x * turn.y + y * turn.x)


## How much bigger something `above` px over the camera's level is drawn (the car in the air uses it).
func scale_for(above: float) -> float:
	return cam_d / maxf(cam_d - above * strength, cam_d * 0.3)


## After each new piece of road: now and then, on a straight stretch of the highway or the pass, a short
## sharp crest (a hump in the road) where a fast car leaves the ground for a moment. Rare and small.
func on_block(from: int) -> void:
	var road: PackedVector2Array = g.road
	var lens: PackedFloat32Array = g.lens
	humps = humps.filter(func(hp): return float(hp[2]) > lens[0])
	var forced: bool = g.street.force_feature == "crest"  # (dev: one wherever it fits)
	if road.size() - from < 30 or (randf() > 0.3 and not forced):
		return
	var i := randi_range(from + 10, road.size() - 12)
	if g.street.district_at(lens[i]) not in ["highway", "pass"] or g.street._skipped(lens[i], lens[i]):
		return
	var turn := absf(wrapf(g._dir_at(i + 8) - g._dir_at(i - 8), -PI, PI))
	if turn > 0.12:
		return  # (only where the road runs straight: a crest in a bend would throw the car off it)
	for hp in humps:
		if absf(float(hp[2]) - lens[i]) < (600.0 if forced else 1500.0):
			return
	humps.append([road[i], randf_range(28.0, 40.0), lens[i]])


## How far the ground is cut down at p by the river gorges near the camera (the same sum the shader makes).
const CARVE_CELL := 160.0  # px: the squares a gorge is known by (rv["cells"]: every one it may be cut in)


func _carve(p: Vector2) -> float:
	var out := 0.0
	for r in _rv_near:
		if not (r["cells"] as Dictionary).has(Vector2i((p / CARVE_CELL).floor())):
			continue  # (out of its gorge: nothing is cut there. Measured to every bit of its course, a flyover's step took 10 to 24 ms)
		var path: PackedVector2Array = r["path"]
		var prof := 1.0 - smoothstep(float(r["hb"]), float(r["hb"]) + 110.0, _road_dist(p, path))
		if prof <= 0.0:
			continue
		var fade := smoothstep(0.0, 300.0, minf(p.distance_to(path[0]), p.distance_to(path[path.size() - 1])))
		var keep := smoothstep(float(r["road_half"]), float(r["road_half"]) + 14.0, _road_dist(p, r["line"]))
		out += float(r["depth"]) * prof * fade * keep
	return out


## Things behind the car are dropped; what is over the car fades while it is under it.
func tidy(behind: float) -> void:
	rivers = rivers.filter(func(r): return float(r["end_len"]) >= behind)
	flats = flats.filter(func(fz): return float(fz[2]) >= behind)
	spans = spans.filter(func(sp): return float(sp["end_len"]) >= behind)
	holes = holes.filter(func(hz): return float(hz[2]) >= behind)
	var keep: Array = []
	for dk in decks:
		if float(dk["end_len"]) < behind:
			(dk["node"] as Node).queue_free()
			if dk.has("mat"):
				forget(dk["mat"])
		else:
			keep.append(dk)
	decks = keep


func hole_at(car: Vector2) -> bool:
	for hz in holes:
		if car.distance_to(hz[0]) < float(hz[1]):
			return true
	return false


const PAGE := 1400.0  # (about as far as one sees up the page)


## A raised road along `line`, `half` to each side of it and `rise` up.
func add_span(line: PackedVector2Array, half: float, rise: float, end_len: float) -> void:
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	var reach := rise * 1.6 + 20.0  # (as far up the page as it can hide the ground, at the page's far edge)
	spans.append({"line": line, "half": half + 4.0, "reach": reach, "box": box.grow(half + PAGE + 10.0), "end_len": end_len})


## Whether a raised road is over p, or between p and the camera: what stands there is drawn before it.
## `far`: anywhere behind it on the page (buildings and trees: all of those go before it, so that they stay in order among themselves).
func covers(p: Vector2, far := false) -> bool:
	for sp: Dictionary in spans:
		if not (sp["box"] as Rect2).has_point(p):
			continue
		var line: PackedVector2Array = sp["line"]
		var to := p + Vector2.DOWN.rotated(g.YAW) * (PAGE if far else float(sp["reach"]))
		for k in line.size() - 1:
			var near := Geometry2D.get_closest_points_between_segments(p, to, line[k], line[k + 1])
			if near[0].distance_to(near[1]) < float(sp["half"]):
				return true
	return false


func under_something(car: Vector2) -> bool:
	for dk in decks:
		if dk.has("under") and (dk["under"] as Callable).call(car):
			return true
	return false


# ---------------------------------------------------------------- building things that stand up

## A mesh of coloured triangles whose corners carry their own height (UV.x): drawn through uvh_mat, so
## each corner is projected from where it really is. Collected with add_*, then made with build().
class Solid:
	var depth: Node
	var absolute := false  # heights are absolute (drawn through abs_mat: no hills to subtract)
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()

	func _init(d: Node, p_absolute := false) -> void:
		depth = d
		absolute = p_absolute

	## A convex polygon, each corner at its own absolute height.
	func poly(pts: PackedVector2Array, hs: Array, col: Color) -> void:
		var ups := _ups(pts, hs)
		for k in range(1, pts.size() - 1):
			for idx in [0, k, k + 1]:
				v.append(pts[idx])
				c.append(col)
				uv.append(Vector2(ups[idx], 0.0))

	## A convex polygon with a colour per corner (a fade, or shading that changes across it).
	func polyc(pts: PackedVector2Array, hs: Array, cols: Array) -> void:
		var ups := _ups(pts, hs)
		for k in range(1, pts.size() - 1):
			for idx in [0, k, k + 1]:
				v.append(pts[idx])
				c.append(cols[idx])
				uv.append(Vector2(ups[idx], 0.0))

	## A vertical face from a..b, its foot at heights ha0/hb0 and its top at ha1/hb1.
	func wall(a: Vector2, b: Vector2, ha0: float, hb0: float, ha1: float, hb1: float, col: Color) -> void:
		poly(PackedVector2Array([a, b, b, a]), [ha0, hb0, hb1, ha1], col)

	## A pencil line from a (height ha) to b (height hb), w px wide, lying flat.
	func line(a: Vector2, b: Vector2, ha: float, hb: float, w: float, col: Color) -> void:
		var n := (b - a).normalized().orthogonal() * (w * 0.85 + 0.5)
		_stroke([a - n, b - n, b + n, a + n], [ha, hb, hb, ha], [2.0, 2.0, 4.0, 4.0], col)

	## A thin upright line (a post or a cable) from (p, h0) up to (p, h1), w px wide.
	func post(p: Vector2, h0: float, h1: float, w: float, col: Color, across: Vector2) -> void:
		var n := across.normalized() * (w * 0.85 + 0.5)
		_stroke([p - n, p + n, p + n, p - n], [h0, h0, h1, h1], [2.0, 4.0, 4.0, 2.0], col)

	func _stroke(pts: Array, hs: Array, ys: Array, col: Color) -> void:
		var ups := _ups(pts, hs)
		for idx: int in [0, 1, 2, 0, 2, 3]:
			v.append(pts[idx])
			c.append(col)
			uv.append(Vector2(ups[idx], ys[idx]))

	## How far each corner is over the ground there (thousandths, for the shader): asked once a corner, not once for every triangle it is in.
	func _ups(pts: Variant, hs: Array) -> Array:
		var out: Array = []
		for k in pts.size():
			out.append((float(hs[k]) - (0.0 if absolute else depth.height_at(pts[k]))) / 1000.0)
		return out

	var stood: Array = []  # [place, height, size, picture, which one, colour]: trees and stones, drawn with the pen (ink.gd)

	func _stand(parent: Node) -> void:
		var Ink: GDScript = load("res://scripts/ink.gd")
		var pen: RefCounted = Ink.new(depth, {}, depth.g.wonders.r)
		var turned: float = (parent as Node2D).global_rotation
		var was := [Ink.across, Ink.away]
		Ink.across = (was[0] as Vector2).rotated(-turned)
		Ink.away = (was[1] as Vector2).rotated(-turned)
		stood.sort_custom(func(x: Array, y: Array) -> bool: return (x[0] as Vector2).dot(Ink.away) > (y[0] as Vector2).dot(Ink.away))
		for e: Array in stood:
			pen.level_at(float(e[1]))
			pen.sprite(e[0], 0.0, e[2], e[3], e[4], e[5])
		Ink.across = was[0]
		Ink.away = was[1]
		pen.build(parent, depth.g.towers.mat)

	## A box on footprint `foot` (4 corners), from h0 up to h1: its walls, then its top.
	func box(foot: PackedVector2Array, h0: float, h1: float, side: Color, top: Color) -> void:
		for k in 4:
			wall(foot[k], foot[(k + 1) % 4], h0, h0, h1, h1, side)
		poly(foot, [h1, h1, h1, h1], top)

	func build(parent: Node, mat: ShaderMaterial) -> MeshInstance2D:
		var mi := MeshInstance2D.new()
		if v.size() >= 3:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_COLOR] = c
			arr[Mesh.ARRAY_TEX_UV] = uv
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mi.mesh = m
		mi.material = mat
		parent.add_child(mi)
		if not stood.is_empty():
			_stand(mi)
		var ab: AABB = mi.mesh.get_aabb() if mi.mesh != null else AABB()  # (the engine has it: point by point it was a good part of a big step)
		var box := Rect2(ab.position.x, ab.position.y, ab.size.x, ab.size.y)
		RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, box.grow(box.size.length() * 0.3 + 200.0))
		mi.set_meta("box", box)
		return mi


const PENCIL := Color(0.22, 0.22, 0.26)
const CONCRETE := Color(0.86, 0.85, 0.82)
const CONCRETE_DARK := Color(0.7, 0.7, 0.72)
const DECK := Color(0.93, 0.925, 0.91)
const SUN := Vector2(0.55, 0.8)
const RED_INK := Color(0.82, 0.16, 0.14, 0.95)


## An overpass (after a real motorway flyover): a deck `rise` above the ground at c, running along u for
## 2 * half_len, the ends ramping down to the ground between retaining walls. Two lanes each way with a
## concrete median barrier, lane lines and edge lines; the deck's edge is a deep concrete girder face;
## parapet walls with a steel railing on posts; lamp posts on alternate sides; expansion joints over the
## piers; hammerhead piers (a column with a cap beam across under the deck) on the verges, never on the
## track; a direction sign; and traffic driving on it (cars, vans, buses, container lorries). Drawn over
## the car, fading while the car is under it. Returns the shade on the ground (a "shade" job: the caller bakes it).
func overpass(c: Vector2, u: Vector2, half_len: float, half_w: float, rise: float, road_half: float, end_len: float, r: RandomNumberGenerator, later := Callable()) -> Array:
	half_w = 78.0
	add_span(PackedVector2Array([c - u * half_len, c + u * half_len]), half_w, rise, end_len)
	g.towers.under_spans()
	var n := u.orthogonal()
	var top := height_at(c) + rise
	var flat := half_len - 460.0
	var hgt := func(t: float) -> float:  # the deck's height at t along it: level, then ramping to the ground
		if absf(t) <= flat:
			return top
		var q: Vector2 = c + u * t
		var f := smoothstep(flat, half_len, absf(t))
		return lerpf(top, height_at(q) + 1.0, f)
	var s := Solid.new(self)
	var piers: Array = []
	var pt := -flat + 90.0
	while pt < flat:
		if absf(pt) > road_half + 60.0:
			piers.append(pt)
		pt += 200.0
	for pp in piers:  # hammerhead piers: a column, and a cap beam under the deck
		var ph: float = hgt.call(pp)
		var pc: Vector2 = c + u * pp
		var col := PackedVector2Array([pc - u * 9 - n * 12, pc + u * 9 - n * 12, pc + u * 9 + n * 12, pc - u * 9 + n * 12])
		s.box(col, height_at(pc), ph - 24.0, CONCRETE_DARK, CONCRETE)
		var cap := PackedVector2Array([pc - u * 8 - n * (half_w - 10), pc + u * 8 - n * (half_w - 10), pc + u * 8 + n * (half_w - 10), pc - u * 8 + n * (half_w - 10)])
		s.box(cap, ph - 24.0, ph - 17.0, CONCRETE_DARK, CONCRETE)
	var spans: Array = []  # the deck, a few steps of it at a time (all at once it was 40 to 110 ms on a PC: a jolt in the drive)
	var first := -half_len
	while first < half_len - 0.01:
		spans.append([first, minf(first + 30.0 * 5.0, half_len)])
		first += 30.0 * 5.0
	var lay := func(from: float, to: float) -> void: _deck_part(s, c, u, half_len, half_w, flat, hgt, r, from, to)
	var end := func() -> void: _deck_end(s, c, u, half_w, flat, hgt, r, piers, end_len)
	if later.is_valid() and g.clock > 0.1:
		for sp: Array in spans:
			later.call(func() -> void:
				settle()
				lay.call(sp[0], sp[1]))
		later.call(func() -> void:
			settle()
			end.call())
	else:
		for sp: Array in spans:
			lay.call(sp[0], sp[1])
		end.call()
	# its shade on the ground: one even tone, thrown away from the sun by the deck's height there (so it closes up to the
	# ramps' walls as they come down) and softer along its edges the higher the deck is
	var sv := PackedVector2Array()
	var sc := PackedColorArray()
	var si := PackedInt32Array()
	var sn := int(half_len / 25.0)
	for q in sn + 1:
		var st := lerpf(-half_len, half_len, float(q) / sn)
		var at := c + u * st
		var up := maxf(float(hgt.call(st)) - height_at(at), 0.0)
		at += SUN * up * 0.55
		var soft := 3.0 + up * 0.16
		var dark := SHADE.a * smoothstep(0.0, 30.0, up)
		for e: Array in [[-half_w - soft, 0.0], [-half_w + soft, dark], [half_w - soft, dark], [half_w + soft, 0.0]]:
			sv.append(at + n * float(e[0]))
			sc.append(Color(SHADE, float(e[1])))
		if q > 0:
			var b0 := q * 4 - 4
			for w in 3:
				si.append_array([b0 + w, b0 + w + 1, b0 + w + 5, b0 + w, b0 + w + 5, b0 + w + 4])
	return ["shade", sv, sc, si]


func _deck_part(s: Solid, c: Vector2, u: Vector2, half_len: float, half_w: float, flat: float, hgt: Callable, r: RandomNumberGenerator, from: float, to: float) -> void:
	var n := u.orthogonal()
	var step := 30.0
	var t := from
	var k := roundi((from + half_len) / step)
	while t < to - 0.01:
		var t2 := minf(t + step, half_len)
		var h1: float = hgt.call(t)
		var h2: float = hgt.call(t2)
		var a := c + u * t
		var b := c + u * t2
		var ramp := absf(t) > flat
		for e in [-1.0, 1.0]:  # the deck's edge: a girder face, or on the ramps a retaining wall down to the ground
			var ea: Vector2 = a + n * e * half_w
			var eb: Vector2 = b + n * e * half_w
			var g1 := height_at(ea) if ramp else h1 - 17.0
			var g2 := height_at(eb) if ramp else h2 - 17.0
			s.wall(ea, eb, g1, g2, h1, h2, CONCRETE_DARK)
			s.line(ea, eb, lerpf(g1, h1, 0.5), lerpf(g2, h2, 0.5), 0.8, Color(PENCIL, 0.25))  # (a joint line in the concrete)
			s.line(ea, eb, h1 - 3.0, h2 - 3.0, 1.0, Color(PENCIL, 0.45))
		s.poly(PackedVector2Array([a - n * half_w, b - n * half_w, b + n * half_w, a + n * half_w]), [h1, h2, h2, h1], DECK)
		if k % 3 == 0:  # the asphalt's grain: a few faint marks
			s.line(a + n * r.randf_range(-half_w, half_w) * 0.8, a + u * 14.0 + n * r.randf_range(-half_w, half_w) * 0.8, h1 + 0.3, h1 + 0.3, 0.7, Color(PENCIL, 0.12))
		for e in [-1.0, 1.0]:
			# edge lines, lane dashes
			s.line(a + n * e * (half_w - 12.0), b + n * e * (half_w - 12.0), h1 + 0.4, h2 + 0.4, 1.4, Color(1, 1, 1, 0.95))
			if k % 2 == 0:
				s.line(a + n * e * half_w * 0.5, a + u * 16.0 + n * e * half_w * 0.5, h1 + 0.4, h1 + 0.4, 1.6, Color(1, 1, 1, 0.95))
			# the parapet: a concrete wall, and a steel railing on posts above it
			var pa: Vector2 = a + n * e * (half_w - 3.0)
			var pb: Vector2 = b + n * e * (half_w - 3.0)
			s.wall(pa, pb, h1, h2, h1 + 7.0, h2 + 7.0, CONCRETE)
			s.line(pa, pb, h1 + 7.0, h2 + 7.0, 1.3, Color(PENCIL, 0.8))
			if not ramp or absf(t) < half_len - 120.0:
				s.post(pa, h1 + 7.0, h1 + 14.0, 1.2, Color(PENCIL, 0.7), u)
				s.line(pa, pb, h1 + 14.0, h2 + 14.0, 1.2, Color(0.4, 0.42, 0.46, 0.9))
		# the median: a concrete barrier, sloped sides
		s.wall(a - n * 3.0, b - n * 3.0, h1, h2, h1 + 8.0, h2 + 8.0, CONCRETE)
		s.wall(a + n * 3.0, b + n * 3.0, h1, h2, h1 + 8.0, h2 + 8.0, CONCRETE)
		s.line(a, b, h1 + 8.0, h2 + 8.0, 2.2, CONCRETE_DARK)
		t = t2
		k += 1


func _deck_end(s: Solid, c: Vector2, u: Vector2, half_w: float, flat: float, hgt: Callable, r: RandomNumberGenerator, piers: Array, end_len: float) -> void:
	var n := u.orthogonal()
	for pp in piers:  # expansion joints over the piers: a dark line across the deck
		var ph: float = hgt.call(pp)
		var pc: Vector2 = c + u * pp
		s.line(pc - n * half_w, pc + n * half_w, ph + 0.5, ph + 0.5, 2.0, Color(0.25, 0.25, 0.28, 0.8))
	var lt := -flat + 60.0
	var side := 1.0
	while lt < flat:  # lamp posts, alternate sides, their arms over the lanes
		var lh: float = hgt.call(lt)
		lamp(s, c + u * lt + n * side * (half_w - 3.0), lh + 7.0, -n * side, 52.0, u)
		Kit.deck_lamp(c + u * lt + n * side * (half_w - 3.0), -n * side, lh, 57.0)
		side = -side
		lt += 170.0
	# a direction sign on the parapet facing the traffic: a green board on two legs
	var sg := c + u * r.randf_range(-flat * 0.6, flat * 0.6) + n * (half_w - 3.0)
	var sh0: float = hgt.call((sg - c).dot(u))
	for e in [-14.0, 14.0]:
		s.post(sg + u * e, sh0 + 7.0, sh0 + 34.0, 1.6, CONCRETE_DARK, u)
	var board := PackedVector2Array([sg - u * 22 - n * 1.5, sg + u * 22 - n * 1.5, sg + u * 22 + n * 1.5, sg - u * 22 + n * 1.5])
	s.box(board, sh0 + 24.0, sh0 + 44.0, Color(0.16, 0.42, 0.26), Color(0.2, 0.5, 0.3))
	var node := s.build(g.over_group, uvh_mat)
	var traffic := Traffic.new()
	traffic.setup(self, c, u, n, flat, hgt, half_w, r)
	traffic.material = abs_mat  # (the deck is level: its own height, not one over the ground under it)
	traffic.set_meta("box", node.get_meta("box"))  # (near only with its deck: without a box it counted as always near,
	g.over_group.add_child(traffic)  # which kept the costly layer over the car on for the whole time)
	decks.append({"node": node, "end_len": end_len, "under": func(p: Vector2) -> bool:
		return absf((p - c).dot(n)) < half_w + 30.0 and absf((p - c).dot(u)) < flat})
	decks.append({"node": traffic, "end_len": end_len})


## A street lamp standing at p (its foot at height h0): a pole, an arm reaching `toward`, the lamp head.
func lamp(s: Solid, p: Vector2, h0: float, toward: Vector2, tall: float, along: Vector2) -> void:
	s.post(p, h0, h0 + tall, 1.8, Color(0.45, 0.46, 0.5), along)
	var head := p + toward * 18.0
	s.line(p, head, h0 + tall, h0 + tall - 2.0, 1.6, Color(0.45, 0.46, 0.5))
	var lb := PackedVector2Array([head - along * 4 - toward * 2, head + along * 4 - toward * 2, head + along * 4 + toward * 3, head - along * 4 + toward * 3])
	s.box(lb, h0 + tall - 5.0, h0 + tall - 2.0, Color(0.35, 0.36, 0.4), Color(1.0, 0.92, 0.65))


## Traffic on a deck: cars, vans, buses and container lorries in two lanes each way, driving along it and
## round again. Each is drawn as boxes standing on the deck (body, cabin, windows, roof), so they have the
## deck's height and their own. Redrawn only while the car is near.
class Traffic extends Node2D:
	var depth: Node
	var c: Vector2
	var u: Vector2
	var n: Vector2
	var flat: float
	var hgt: Callable
	var vs: Array = []  # {t, lane, v, kind, col, col2, pts}
	var cols := PackedColorArray()  # of all their corners, one vehicle after the other: their colours,
	var uvs := PackedVector2Array()  # their heights (the shader's: thousands of px) and what is a line,
	var idx := PackedInt32Array()  # and their triangles

	func setup(d: Node, pc: Vector2, pu: Vector2, pn: Vector2, pflat: float, phgt: Callable, half_w: float, r: RandomNumberGenerator) -> void:
		depth = d
		c = pc
		u = pu
		n = pn
		flat = pflat
		hgt = phgt
		var cars := [Color(0.95, 0.95, 0.94), Color(0.72, 0.73, 0.75), Color(0.15, 0.15, 0.17), Color(0.72, 0.15, 0.13), Color(0.18, 0.3, 0.55), Color(0.55, 0.58, 0.6)]
		var boxes := [Color(0.78, 0.3, 0.22), Color(0.25, 0.45, 0.68), Color(0.35, 0.58, 0.4), Color(0.85, 0.65, 0.2), Color(0.55, 0.55, 0.58)]
		for lane in [-0.75, -0.27, 0.27, 0.75]:
			var t := r.randf_range(-flat, flat)
			for q in r.randi_range(1, 3):
				var roll := r.randf()
				var kind := "car" if roll < 0.55 else "van" if roll < 0.7 else "bus" if roll < 0.8 else "lorry"
				var col: Color = cars[r.randi() % cars.size()] if kind != "bus" else Color(0.85, 0.72, 0.2)
				vs.append({"t": t, "lane": lane * half_w, "v": r.randf_range(110.0, 170.0) * (1.0 if lane > 0 else -1.0) * (0.85 if kind in ["bus", "lorry"] else 1.0),
					"kind": kind, "col": col, "col2": boxes[r.randi() % boxes.size()]})
				t = wrapf(t + r.randf_range(150.0, 400.0), -flat, flat)

	func _process(delta: float) -> void:
		var g: Node = depth.g
		if g.pos.distance_to(c) > flat + 1600.0:
			return
		for v in vs:
			v["t"] = wrapf(float(v["t"]) + float(v["v"]) * delta, -flat, flat)
		queue_redraw()

	## Parts of a vehicle in its own frame (x forward, y across): boxes [x0, x1, y0, y1, h0, h1, side, top].
	func _parts(v: Dictionary) -> Array:
		var col: Color = v["col"]
		var glass := Color(0.22, 0.27, 0.35)
		match String(v["kind"]):
			"car":
				return [[-17, 17, -7.5, 7.5, 1.5, 7.0, col.darkened(0.3), col],
					[-7, 8, -6.5, 6.5, 7.0, 11.5, glass, col.lightened(0.08)],
					[5, 8, -6, 6, 11.5, 11.6, glass, glass], [-7, -4.5, -6, 6, 11.5, 11.6, glass, glass]]
			"van":
				return [[-21, 21, -8.5, 8.5, 1.5, 15.0, col.darkened(0.25), col],
					[14, 21, -8, 8, 9.0, 15.1, glass, glass]]
			"bus":
				return [[-34, 34, -8.5, 8.5, 1.5, 16.0, col.darkened(0.25), col],
					[-31, 31, -8.6, 8.6, 9.0, 13.0, glass, col],
					[-8, 8, -5, 5, 16.0, 18.0, Color(0.7, 0.7, 0.72), Color(0.85, 0.85, 0.86)]]
			_:  # a container lorry: the cab, then a 40-foot box on the trailer
				var box: Color = v["col2"]
				return [[22, 36, -8, 8, 1.5, 15.0, col.darkened(0.3), col],
					[32, 36, -7.5, 7.5, 9.0, 15.1, glass, glass],
					[-34, 20, -8.5, 8.5, 3.0, 17.0, box.darkened(0.3), box]]

	## Every vehicle's boxes, worked out once; each frame only moves them along. (All of it again every frame took 2 ms on the phone.)
	func _build() -> void:
		var deck: float = hgt.call(0.0)  # (the traffic keeps to the level part of the deck)
		var ink := Color(PENCIL, 0.9)
		for v in vs:
			var pv := PackedVector2Array()
			var put := func(p: Array, h: float, h2: float, y: Array, col: Color) -> void:
				var at := cols.size()
				for k in 4:
					pv.append(p[k])
					cols.append(col)
					uvs.append(Vector2(h if k < 2 else h2, y[k]))
				idx.append_array(PackedInt32Array([at, at + 1, at + 2, at, at + 2, at + 3]))
			var dir := 1.0 if float(v["v"]) > 0.0 else -1.0
			for pr in _parts(v):
				var pts: Array = []
				for lq: Vector2 in [Vector2(pr[0], pr[2]), Vector2(pr[1], pr[2]), Vector2(pr[1], pr[3]), Vector2(pr[0], pr[3])]:
					pts.append(u * (lq.x * dir) + n * (lq.y * dir))
				var h0 := (deck + float(pr[4])) / 1000.0
				var h1 := (deck + float(pr[5])) / 1000.0
				for e in 4:  # the sides
					put.call([pts[e], pts[(e + 1) % 4], pts[(e + 1) % 4], pts[e]], h0, h1, [0.0, 0.0, 0.0, 0.0], pr[6])
				put.call(pts, h1, h1, [0.0, 0.0, 0.0, 0.0], pr[7])
				for e in 4:  # its outline, a brush stroke a side
					var a: Vector2 = pts[e]
					var b: Vector2 = pts[(e + 1) % 4]
					var w := (b - a).normalized().orthogonal() * 1.5
					put.call([a - w, b - w, b + w, a + w], h1, h1, [2.0, 2.0, 4.0, 4.0], ink)
			if v["kind"] == "lorry":  # the container's ribs across its roof
				var hr := (deck + 17.2) / 1000.0
				for x in range(-32, 20, 6):
					var a := u * (x * dir) + n * (-8.0 * dir)
					var b := u * (x * dir) + n * (8.0 * dir)
					put.call([a, b, b + u * dir, a + u * dir], hr, hr, [2.0, 2.0, 4.0, 4.0], Color(ink, 0.5))
			v["pts"] = pv

	func _draw() -> void:
		if idx.is_empty():
			_build()
		var pv := PackedVector2Array()
		for v in vs:
			pv.append_array(Transform2D(0.0, c + u * float(v["t"]) + n * float(v["lane"])) * (v["pts"] as PackedVector2Array))
		if not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pv, cols, uvs)


## A river in a gorge across the road at c (the road runs along `along` there): the ground is cut down
## `depth` either side of the river's line (v), except under the road, which crosses on a bridge. The
## water, its banks, the gorge's sides and the bridge's parapets and piers are drawn; the water flows.
## line: the road's centre over the gorge, 16 points (the bridge, and the strip the gorge isn't cut under,
## follow it, bends and all).
func river(c: Vector2, v: Vector2, line: PackedVector2Array, road_half: float, end_len: float, parent: Node, r: RandomNumberGenerator, path: PackedVector2Array, later: Callable) -> Dictionary:
	var half_len := 3000.0
	var hb := r.randf_range(70.0, 110.0)  # half the gorge floor
	var dep := r.randf_range(110.0, 150.0)
	var rv := {"c": c, "v": v, "rn": Vector2.ZERO, "line": line, "depth": dep, "hb": hb, "road_half": road_half + 26.0, "half_len": half_len, "end_len": end_len, "path": path}
	var cells := {}
	for k in path.size() - 1:
		var bit := Rect2(path[k], Vector2.ZERO).expand(path[k + 1]).grow(hb + 111.0)  # (as far as it is cut)
		for x in range(floori(bit.position.x / CARVE_CELL), floori(bit.end.x / CARVE_CELL) + 1):
			for y in range(floori(bit.position.y / CARVE_CELL), floori(bit.end.y / CARVE_CELL) + 1):
				cells[Vector2i(x, y)] = true
	rv["cells"] = cells
	rivers.append(rv)
	_rv_near = rivers  # (so the heights below already know about it)
	var water := RiverNode.new()
	water.setup(self, rv, r)
	water.material = gorge_mat  # (the water is at the bottom under the bridge too)
	parent.add_child(water)
	decks.append({"node": water, "end_len": end_len})  # (its material is the shared gorge_mat: never forgotten)
	var s := Solid.new(self)
	var last := line.size() - 1
	for from in range(0, last, 3):  # (a few pieces of the bridge a step: with all of it the step was 8 to 12 ms)
		later.call(func() -> void:
			settle()
			_rv_near = rivers
			_river_bridge(s, c, v, line, road_half, rv, from, mini(from + 3, last))
			if from + 3 >= last:
				decks.append({"node": s.build(parent, uvh_mat), "end_len": end_len}))
	return rv


## The bridge over a gorge: its parapets along both edges of the road across it, its deck's edge and piers.
func _river_bridge(s: Solid, c: Vector2, v: Vector2, line: PackedVector2Array, road_half: float, rv: Dictionary, from: int, to: int) -> void:
	var hb: float = rv["hb"]
	var dep: float = rv["depth"]
	var vn := v.orthogonal()
	var span := hb + 150.0  # the bridge reaches this far either side of the river's line
	var nrm := func(k: int) -> Vector2:
		return (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized().orthogonal()
	for target in [-hb * 0.5, hb * 0.5] if from == 0 else []:  # piers standing on the gorge floor, under the road's edges (first: the deck hides their tops)
		var bk := 0
		for k in line.size():
			if absf((line[k] - c).dot(vn) - target) < absf((line[bk] - c).dot(vn) - target):
				bk = k
		var nk: Vector2 = nrm.call(bk)
		var tk := nk.orthogonal()
		for e in [-1.0, 1.0]:
			var pc: Vector2 = line[bk] + nk * e * (road_half - 14.0)
			var foot := PackedVector2Array([pc - tk * 10 - nk * 8, pc + tk * 10 - nk * 8, pc + tk * 10 + nk * 8, pc - tk * 10 + nk * 8])
			s.box(foot, _road_h(pc, rv) - dep * 0.98, _road_h(pc, rv) - 14.0, CONCRETE_DARK, CONCRETE)
	for k in range(from, to):
		if absf((line[k] - c).dot(vn)) > span and absf((line[k + 1] - c).dot(vn)) > span:
			continue
		var na: Vector2 = nrm.call(k)
		var nb: Vector2 = nrm.call(k + 1)
		var dk := PackedVector2Array([line[k] - na * (road_half + 10.0), line[k + 1] - nb * (road_half + 10.0), line[k + 1] + nb * (road_half + 10.0), line[k] + na * (road_half + 10.0)])
		var hs: Array = []
		for q in dk:
			hs.append(_road_h(q, rv))
		s.poly(dk, hs, Color(0.97, 0.965, 0.95))  # the deck: hides the water under the road
		for e in [-1.0, 1.0]:
			var a: Vector2 = line[k] + Vector2(nrm.call(k)) * e * (road_half + 10.0)
			var b: Vector2 = line[k + 1] + Vector2(nrm.call(k + 1)) * e * (road_half + 10.0)
			var ha := _road_h(a, rv)
			var hbb := _road_h(b, rv)
			s.wall(a, b, ha - 14.0, hbb - 14.0, ha, hbb, CONCRETE_DARK)  # the deck's edge
			var ra: Vector2 = line[k] + Vector2(nrm.call(k)) * e * road_half
			var rb: Vector2 = line[k + 1] + Vector2(nrm.call(k + 1)) * e * road_half
			s.line(ra, rb, _road_h(ra, rv) + 0.6, _road_h(rb, rv) + 0.6, 2.4, RED_INK)  # red edges: over them is a fall
			s.wall(a, b, ha, hbb, ha + 8.0, hbb + 8.0, CONCRETE)  # the parapet, a railing on posts above it
			s.line(a, b, ha + 8.0, hbb + 8.0, 1.4, Color(PENCIL, 0.85))
			s.post(a, ha + 8.0, ha + 15.0, 1.2, Color(PENCIL, 0.7), b - a)
			s.line(a, b, ha + 15.0, hbb + 15.0, 1.2, Color(0.4, 0.42, 0.46, 0.9))
			if k % 6 == 3 and e > 0.0:
				lamp(s, a, ha + 8.0, -Vector2(nrm.call(k)), 50.0, (b - a).normalized())
				Kit.deck_lamp(a, -Vector2(nrm.call(k)), ha, 56.0)


func _road_h(p: Vector2, rv: Dictionary) -> float:  # the road's level there (the gorge isn't cut under it)
	return height_at(p) + _carve_one(p, rv)


func _carve_one(p: Vector2, r: Dictionary) -> float:
	if not (r["cells"] as Dictionary).has(Vector2i((p / CARVE_CELL).floor())):
		return 0.0
	var path: PackedVector2Array = r["path"]
	var prof := 1.0 - smoothstep(float(r["hb"]), float(r["hb"]) + 110.0, _road_dist(p, path))
	var fade := smoothstep(0.0, 300.0, minf(p.distance_to(path[0]), p.distance_to(path[path.size() - 1])))
	var keep := smoothstep(float(r["road_half"]), float(r["road_half"]) + 14.0, _road_dist(p, r["line"]))
	return float(r["depth"]) * prof * fade * keep


static func _road_dist(p: Vector2, line: PackedVector2Array) -> float:
	var best := INF
	for k in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])))
	return best


## The water in a gorge, drawn on the ground (so it sits at the bottom of the cut): the river itself,
## its banks, the gorge's sides hatched from rim to floor, and flow marks drifting downstream.
class RiverNode extends Node2D:
	var depth: Node
	var rv: Dictionary
	var t := 0.0
	var path: PackedVector2Array
	var nrm := PackedVector2Array()  # the course's sideways direction at each point
	var arc := PackedFloat32Array()  # distance along the course to each point
	var hatch := PackedVector2Array()
	var rims: Array = []
	var rocks: Array = []
	var flow: Node2D  # the flow marks, redrawn each frame while near (the rest never is: on a phone a
	# whole-river redraw a frame, triangulating its water again each time, cost several ms)
	var fine_pos := PackedVector2Array()  # the course every FINE px: point, sideways, along (instant lookup)
	var fine_nrm := PackedVector2Array()
	var fine_dir := PackedVector2Array()
	const FINE := 8.0

	func setup(d: Node, river: Dictionary, r: RandomNumberGenerator) -> void:
		depth = d
		rv = river
		path = rv["path"]
		flow = (load("res://scripts/draw_node.gd") as GDScript).new()
		flow.draw_fn = _draw_flow
		add_child(flow)
		var hb: float = rv["hb"]
		var n := path.size()
		var acc := 0.0
		for k in n:
			nrm.append((path[mini(k + 1, n - 1)] - path[maxi(k - 1, 0)]).normalized().orthogonal())
			if k > 0:
				acc += path[k].distance_to(path[k - 1])
			arc.append(acc)
		for e in [-1.0, 1.0]:  # the rims
			var rim := PackedVector2Array()
			for k in n:
				rim.append(path[k] + nrm[k] * e * (hb + 110.0))
			rims.append(rim)
		for k in n - 1:  # the sides: strokes from the rim down to the floor
			var x := 0.0
			var seg := path[k].distance_to(path[k + 1])
			while x < seg:
				var f := x / seg
				var c := path[k].lerp(path[k + 1], f)
				var nv := nrm[k].lerp(nrm[k + 1], f).normalized()
				for e in [-1.0, 1.0]:
					hatch.append(c + nv * e * (hb + 110.0 + r.randf_range(-4.0, 4.0)))
					hatch.append(c + nv * e * (hb + r.randf_range(0.0, 20.0)) + nv.orthogonal() * r.randf_range(-6.0, 6.0))
				x += r.randf_range(9.0, 15.0)
		for k in 60:
			var q := r.randi_range(1, n - 2)
			rocks.append([path[q] + nrm[q] * (1.0 if r.randf() < 0.5 else -1.0) * r.randf_range(hb * 0.6, hb), r.randf_range(3.0, 7.0)])

	func _process(delta: float) -> void:
		t += delta
		var g: Node = depth.g
		if g.pos.distance_to(rv["c"]) < float(rv["half_len"]) + 1200.0:
			flow.queue_redraw()  # (only the flow marks move: the river itself was drawn once)

	## The point at distance s along the course, and the sideways direction there.
	func _at(s: float) -> Array:
		var k := 0
		while k < arc.size() - 2 and arc[k + 1] < s:
			k += 1
		var f := clampf((s - arc[k]) / maxf(0.001, arc[k + 1] - arc[k]), 0.0, 1.0)
		return [path[k].lerp(path[k + 1], f), nrm[k].lerp(nrm[k + 1], f).normalized(), (path[k + 1] - path[k]).normalized()]

	func _draw() -> void:
		var hb: float = rv["hb"]
		var ww := hb * 0.62
		var n := path.size()
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for k in n:
			left.append(path[k] + nrm[k] * (ww + sin(arc[k] * 0.01) * 8.0))
			right.append(path[k] - nrm[k] * (ww + sin(arc[k] * 0.013 + 1.0) * 8.0))
		var water := left.duplicate()
		var rr := right.duplicate()
		rr.reverse()
		water.append_array(rr)
		if Geometry2D.triangulate_polygon(water).is_empty():  # (a course that bends hard can fold its banks)
			for k in n - 1:
				draw_colored_polygon(PackedVector2Array([left[k], left[k + 1], right[k + 1], right[k]]), Color(0.74, 0.84, 0.92, 1.0))
		else:
			draw_colored_polygon(water, Color(0.74, 0.84, 0.92, 1.0))
		var bv := PackedVector2Array()
		var bc := PackedColorArray()
		var bi := PackedInt32Array()
		for e: Array in [[right, rims[0], -1.0], [left, rims[1], 1.0]]:  # the banks: earth low down, grass at the rim
			var low: PackedVector2Array = e[0]
			var rim: PackedVector2Array = e[1]
			for k in n - 1:
				var lit := clampf(0.5 - (nrm[k] * float(e[2])).dot(Vector2(0.6, 0.8)) * 0.5, 0.0, 1.0)
				var earth := Color(0.8, 0.7, 0.54).lerp(Color(0.93, 0.84, 0.66), lit)
				var grass := Color(0.62, 0.72, 0.48).lerp(Color(0.76, 0.86, 0.6), lit)
				var o := bv.size()
				bv.append_array(PackedVector2Array([low[k], low[k + 1], rim[k + 1], rim[k]]))
				bc.append_array(PackedColorArray([earth, earth, grass, grass]))
				bi.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), bi, bv, bc)  # (one drawing, not one a piece)
		_ink(left, 1.5, Color(0.28, 0.46, 0.7, 0.8))
		_ink(right, 1.5, Color(0.28, 0.46, 0.7, 0.8))
		_ink(hatch, 1.0, Color(0.15, 0.15, 0.19, 0.5), 2)
		for rim in rims:
			_ink(rim, 2.2, Color(0.15, 0.15, 0.19, 0.95))
		var stones := PackedVector2Array()
		for rk in rocks:
			for q in 8:
				stones.append(Vector2(rk[0]) + Vector2.from_angle(q * TAU / 8.0) * float(rk[1]))
				stones.append(Vector2(rk[0]) + Vector2.from_angle((q + 1) * TAU / 8.0) * float(rk[1]))
		_ink(stones, 0.9, Color(0.15, 0.15, 0.19, 0.8), 2)

	## Brush strokes (INKED draws them so where UV.y runs from 2 to 4): one line, or pieces of `step` points.
	func _ink(pts: PackedVector2Array, hw: float, col: Color, step := 1) -> void:
		var v := PackedVector2Array()
		var uv := PackedVector2Array()
		var cs := PackedColorArray()
		var id := PackedInt32Array()
		for k in range(0, pts.size() - 1, step):
			var a := pts[k]
			var b := pts[k + 1]
			var s := (b - a).orthogonal().normalized() * hw
			var o := v.size()
			v.append_array(PackedVector2Array([a - s, b - s, b + s, a + s]))
			uv.append_array(PackedVector2Array([Vector2(0, 2), Vector2(0, 2), Vector2(0, 4), Vector2(0, 4)]))
			cs.append_array(PackedColorArray([col, col, col, col]))
			id.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))
		if not id.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), id, v, cs, uv)

	## The flow: short marks drifting downstream along the course (the only part redrawn each frame).
	func _draw_flow(c: Node2D) -> void:
		var n := path.size()
		if fine_pos.is_empty():
			var s := 0.0
			while s < arc[n - 1]:
				var at: Array = _at(s)
				fine_pos.append(at[0])
				fine_nrm.append(at[1])
				fine_dir.append(at[2])
				s += FINE
		var m := fine_pos.size()
		if m < 2:
			return
		var ww := float(rv["hb"]) * 0.62
		var total: float = (m - 1) * FINE
		var segs := PackedVector2Array()
		for k in 120:
			var s := fposmod(k * 97.0 + t * 55.0, total)
			var i := mini(int(s / FINE), m - 2)
			var f := s / FINE - i
			var off := (fmod(k * 0.618, 1.0) - 0.5) * ww * 1.6
			var p: Vector2 = fine_pos[i].lerp(fine_pos[i + 1], f) + fine_nrm[i] * off
			segs.append(p)
			segs.append(p + fine_dir[i] * 14.0)
		c.draw_multiline(segs, Color(1.0, 1.0, 1.0, 0.8), 1.4)



## The page edge's step at p (the same sums the shader makes): the sheet that ends
## at an edge lies on the next one, rising gently over 300 px to its edge, then a step down.
func _paper(p: Vector2) -> float:
	var out := 0.0
	for sm in _seams_near:
		var dy := p.y - float(sm["y"])
		if p.x >= float(sm["x0"]) and p.x <= float(sm["x1"]):
			out += PAGE_STEP * smoothstep(-3.0, 3.0, dy) * (1.0 - smoothstep(0.0, 300.0, dy))
	return out
