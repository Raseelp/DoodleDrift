extends Node
## The time of day and the weather over a map: the colour of the hour laid over the whole drawing, and what is lit in it.
## One small picture of all the light (a quarter of the screen each way) is drawn with the lamps, the cars' lights and the
## rest (night_glow.gd), SHADE puts drawing, hour and light together, and rain or snow falls over it (night_falls.gd). Windows and lamps that the building pen has painted in
## LIT (a colour nothing else has) are left shining. In plain daylight nothing of it runs.
## Any map can have it: make one, setup(map), then set `hour` (and `rain`, `mist`) as it goes: the checkpoint rush (rush_sky.gd), and
## the races and just drive (map_weather.gd). With `town` its windows, signs and screens have colours of their own: the pen paints each
## in a KEY (red full, no green, and how much blue says which colour of Ink.GLOW), and it is turned into that colour here.

const DrawNode = preload("res://scripts/draw_node.gd")
const Kit = preload("res://scripts/street_kit.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const Ink = preload("res://scripts/ink.gd")
const Glow = preload("res://scripts/night_glow.gd")
const Falls = preload("res://scripts/night_falls.gd")
const PART := 4.0  # the light's picture is this much smaller than the screen
const ROUND := 7.0  # hours (of its own) in a day
## The light through one round: [hour, its colour]. 0 is a clear morning.
const HOURS := [
	[0.0, Color(1.0, 1.0, 1.0)], [1.2, Color(1.0, 1.0, 1.0)], [1.75, Color(1.0, 0.975, 0.93)], [2.3, Color(1.0, 0.915, 0.8)],
	[2.75, Color(0.95, 0.81, 0.765)], [3.1, Color(0.69, 0.64, 0.75)], [3.5, Color(0.39, 0.41, 0.57)], [4.0, Color(0.27, 0.3, 0.47)],
	[4.7, Color(0.26, 0.295, 0.46)], [5.15, Color(0.4, 0.46, 0.6)], [5.6, Color(0.74, 0.82, 0.91)], [6.2, Color(0.93, 0.965, 1.0)],
	[7.0, Color(1.0, 1.0, 1.0)]]
## How much of itself the red ink keeps after dark (0: none, as it was; the line that ends a run was hard to see). The ink alone, no light round it.
const RED_K := 0.16
## Speed switch (docs/perf-60fps-plan.md): before it is dark, wet or misty the glass only multiplies the page by the hour's colour. A plain
## tint does the same, without the copy of the whole screen that the glass reads (4 ms a frame on the phone). False: always the glass.
const THIN := true
## Speed switch: the lamps' light with its reflections on a wet road is worked out in a picture as small as the light's own (SOFT), and
## the glass (LEAN_SHADE: otherwise the same as SHADE) only lays it on; so do the drops (night_falls.gd). It is soft everywhere, and
## for each pixel of the screen it took the phone 3 ms a frame. False: SHADE.
const LEAN := true
const SOFT := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D light_tex : repeat_disable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float wet = 0.0;
uniform vec2 at = vec2(0.0);
uniform vec2 size = vec2(720.0, 1280.0);
void fragment() {
	vec3 light = texture(light_tex, UV).rgb;
	if (wet > 0.01) {
		float shake = (texture(noise, (UV * size + at) / 340.0).r - 0.5) * 0.02;
		vec3 low = vec3(0.0);
		for (int i = 1; i < 6; i++) {
			low += texture(light_tex, UV + vec2(shake, -0.022 * float(i))).rgb * (1.0 - float(i) * 0.15);
		}
		light += max(low * 0.2 - 0.06, vec3(0.0)) * wet * 1.5;
	}
	COLOR = vec4(1.0 - exp(-light * 1.25), 1.0);
}
"""
const LEAN_SHADE := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform float sea = 1.0;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D light_tex : repeat_disable, filter_linear;
uniform sampler2D soft_tex : repeat_disable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 hour = vec3(1.0);
uniform float dark = 0.0;
uniform float wet = 0.0;
uniform float mist = 0.0;
uniform vec2 at = vec2(0.0);
uniform vec2 size = vec2(720.0, 1280.0);
uniform float t = 0.0;
uniform float red_k = 0.0;
void fragment() {
	mediump vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	mediump vec3 light = textureLod(soft_tex, SCREEN_UV, 0.0).rgb;
	mediump float blue = c.b - c.r;
	if (blue > 0.1 && sea * dark > 0.0) {  // water: it mirrors more than the wet road does
		mediump float water = smoothstep(0.1, 0.26, blue) * dark * sea;
		if (water > wet && water > 0.01) {
			float shake = (textureLod(noise, (SCREEN_UV * size + at) / 340.0, 0.0).r - 0.5) * 0.02;
			mediump vec3 low = vec3(0.0);
			for (int i = 1; i < 6; i++) {
				low += textureLod(light_tex, SCREEN_UV + vec2(shake, -0.022 * float(i)), 0.0).rgb * (1.0 - float(i) * 0.15);
			}
			light = 1.0 - exp(-(textureLod(light_tex, SCREEN_UV, 0.0).rgb + max(low * 0.2 - 0.06, vec3(0.0)) * water * 1.5) * 1.25);
		}
	}
	mediump float lit = 0.0;
	mediump float key = 0.0;
	mediump vec3 glow = vec3(0.0);
	mediump vec3 bulb = vec3(0.0);
	if (c.r > 0.94 && min(c.g, c.b) < 0.15) {  // (only paint that shines is so pure)
		//KEY
		lit = smoothstep(0.965, 0.995, c.r) * (1.0 - smoothstep(0.02, 0.14, c.b)) * smoothstep(0.3, 0.45, c.g);
		bulb = mix(vec3(1.0, 0.66, 0.3), vec3(1.0, 0.93, 0.74), clamp(c.g * 2.0 - 1.0, 0.0, 1.0));
	}
	mediump vec3 shown = c * (hour + light * max(vec3(0.0), vec3(1.04) - hour)) + light * light * 0.1 * dark;
	shown = mix(shown, bulb, lit * dark);
	if (c.r > 0.6 && c.g < 0.96 && abs(c.g - c.b) < 0.1) {
		mediump float ink = clamp((0.96 - c.g) / 0.79, 0.0, 1.0);
		ink *= 1.0 - smoothstep(0.04, 0.1, abs(c.r - 0.97 + 0.21 * ink) + abs(c.g - c.b));
		shown.r += ink * red_k * dark;
	}
	shown = mix(shown, glow, key * dark);
	if (mist > 0.01) {
		vec2 w = (SCREEN_UV * size + at) / vec2(2600.0, 1900.0);
		float m = texture(noise, w + vec2(t * 0.0035, 0.0)).r * 0.5 + texture(noise, w * 1.7 - vec2(t * 0.005, t * 0.002)).r * 0.5;
		vec3 veil = mix(vec3(0.97, 0.975, 0.98), hour * 1.12, 0.7) + light * 0.45;
		float far = 1.0 - SCREEN_UV.y;
		shown = mix(shown, veil, clamp((0.18 + 0.5 * smoothstep(0.2, 0.8, m)) * (0.55 + 0.75 * far) * mist, 0.0, 0.62));
	}
	COLOR = vec4(shown, 1.0);
}
"""
const SHADE := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform float sea = 1.0;  // whether what is painted blue here is water (the airport's tarmac isn't)
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D light_tex : repeat_disable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 hour = vec3(1.0);
uniform float dark = 0.0;
uniform float wet = 0.0;
uniform float mist = 0.0;
uniform vec2 at = vec2(0.0);
uniform vec2 size = vec2(720.0, 1280.0);
uniform float t = 0.0;
uniform float red_k = 0.0;
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	vec2 q = SCREEN_UV * size;
	vec3 light = texture(light_tex, SCREEN_UV).rgb;
	float water = smoothstep(0.1, 0.26, c.b - c.r) * dark * sea;  // (and on the sea, always)
	//KEY
	float mirror = max(wet, water);
	if (mirror > 0.01) {  // a wet road: every lamp again below itself, drawn out long
		float shake = (texture(noise, (q + at) / 340.0).r - 0.5) * 0.02;
		vec3 low = vec3(0.0);
		for (int i = 1; i < 6; i++) {
			low += texture(light_tex, SCREEN_UV + vec2(shake, -0.022 * float(i))).rgb * (1.0 - float(i) * 0.15);
		}
		light += max(low * 0.2 - 0.06, vec3(0.0)) * mirror * 1.5;
	}
	light = 1.0 - exp(-light * 1.25);  // (many lamps in one place don't burn the paper out)
	float lit = smoothstep(0.965, 0.995, c.r) * (1.0 - smoothstep(0.02, 0.14, c.b)) * smoothstep(0.3, 0.45, c.g);
	vec3 bulb = mix(vec3(1.0, 0.66, 0.3), vec3(1.0, 0.93, 0.74), clamp(c.g * 2.0 - 1.0, 0.0, 1.0));
	vec3 shown = c * (hour + light * max(vec3(0.0), vec3(1.04) - hour));
	shown += light * light * 0.1 * dark;  // (the air itself, close to a lamp)
	shown = mix(shown, bulb, lit * dark);
	float ink = clamp((0.96 - c.g) / 0.79, 0.0, 1.0);  // (red ink over paper, thin or full: inks.gd RED)
	ink *= 1.0 - smoothstep(0.04, 0.1, abs(c.r - 0.97 + 0.21 * ink) + abs(c.g - c.b));
	shown.r += ink * red_k * dark;
	//LIT
	if (mist > 0.01) {
		vec2 w = (q + at) / vec2(2600.0, 1900.0);
		float m = texture(noise, w + vec2(t * 0.0035, 0.0)).r * 0.5 + texture(noise, w * 1.7 - vec2(t * 0.005, t * 0.002)).r * 0.5;
		vec3 veil = mix(vec3(0.97, 0.975, 0.98), hour * 1.12, 0.7) + light * 0.45;
		float far = 1.0 - SCREEN_UV.y;  // (thicker further off)
		shown = mix(shown, veil, clamp((0.18 + 0.5 * smoothstep(0.2, 0.8, m)) * (0.55 + 0.75 * far) * mist, 0.0, 0.62));
	}
	COLOR = vec4(shown, 1.0);
}
"""
## What the picture does more with coloured lights (`town`): the KEY is its colour before anything else is worked out from it.
const KEY := """float key = smoothstep(0.95, 0.985, c.r) * (1.0 - smoothstep(0.03, 0.1, c.g));
	vec3 glow = textureLod(glows, vec2(c.b, 0.5), 0.0).rgb;
	c = mix(c, glow, key);"""
const KEY_LEAN := """key = smoothstep(0.95, 0.985, c.r) * (1.0 - smoothstep(0.03, 0.1, c.g));
		glow = textureLod(glows, vec2(c.b, 0.5), 0.0).rgb;
		c = mix(c, glow, key);"""
## The same for the building pen in a town: each house has its own light (old yellow, white, or both; a blue screen or a pink one here and
## there), and what is painted as a sign (shade 4 and up: ink.gd _lit) is lit in its colour. It goes on house by house as it gets dark.
const TOWN := """
	if (shade > 3.5) {
		float which = floor(shade - 3.5);
		COLOR.rgb = mix(COLOR.rgb, vec3(0.978, 0.973, 0.957), 0.4);  // (by day a painted board)
		if (night > 0.1 + 0.4 * fract(which * 0.37) && COLOR.a > 0.9) COLOR.rgb = vec3(1.0, 0.0, (which + 0.5) / GLOWS);
	} else if (night > 0.0 && COLOR.a > 0.9) {
		vec2 n = vec2(0.0);
		float share = 0.0;
		if (pic < 0.5) { n = vec2(14.0, 12.0); share = 0.5; }
		else if (pic < 1.5) { n = vec2(12.0, 12.0); share = 0.45; }
		else if (pic < 2.5) { n = vec2(14.0, 12.0); share = 0.3; }
		else if (pic > 4.5 && pic < 5.5) { n = vec2(8.0, 6.0); share = 0.8; }
		else if (pic > 7.5 && pic < 8.5) { n = vec2(8.0, 4.0); share = 0.55; }
		if (n.x > 0.0 && t.r > 0.4) {
			float h = fract(sin(dot(floor(UV * n), vec2(12.9898, 78.233))) * 43758.5453);
			if (h < share * night) {
				vec3 own = floor(c.rgb * 50.0 + 0.5);
				float who = fract(dot(own, vec3(0.173, 0.419, 0.297)));
				float odd = fract(h * 5227.3);
				float old = odd < 0.5 ? 0.0 : 1.0;
				float which = who < 0.4 ? old : (who < 0.72 ? 2.0 + old : (fract(odd * 7.0) < 0.5 ? old : 2.0 + old));
				if (odd > 0.955) which = 4.0;
				else if (odd > 0.925) which = 5.0;
				COLOR.rgb = vec3(1.0, 0.0, (which + 0.5) / GLOWS);
			}
		} else if (pic > 8.5 && pic < 10.5 && raw.r > 0.965 && raw.g > 0.82 && raw.g < 0.965 && raw.b < 0.79 && night > 0.25) {
			COLOR.rgb = vec3(1.0, 0.95, 0.0);  // (a street lamp's head)
		}
	}
"""
## What the building pen (ink.gd CODE) does more at night: some panes, and what is painted lamp yellow, come out in LIT.
const PANES := """
	if (night > 0.0) {
		float on = 0.0;
		float warm = 0.75;
		vec2 n = vec2(0.0);
		float share = 0.0;
		if (pic < 0.5) { n = vec2(14.0, 12.0); share = 0.42; }
		else if (pic < 1.5) { n = vec2(12.0, 12.0); share = 0.34; }
		else if (pic > 4.5 && pic < 5.5) { n = vec2(8.0, 6.0); share = 0.8; }
		if (n.x > 0.0) {
			vec2 id = floor(UV * n);
			float h = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
			warm = 0.55 + 0.45 * fract(h * 57.3);
			on = step(h, share * night) * smoothstep(0.35, 0.6, t.r);
		} else if (pic > 8.5 && pic < 10.5 && c.r > 0.965 && c.g > 0.82 && c.g < 0.965 && c.b < 0.79) {
			on = step(0.25, night);
			warm = 0.95;
		}
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, warm, 0.0), on);
	}
"""

var g: Node  # the map
var hour := 0.0
var rain := 0.0  # how hard it rains (0..1),
var mist := 0.0  # how thick the mist is
var flash := 0.0  # lightning: the page as by day, for a moment
var wet := 0.0  # how wet the road is: after the rain, for a while
var tint := Color.WHITE  # the light of this hour
var dark := 0.0  # 0 day .. 1 night: how much what is lit shows
var shown := 1.0  # (0 under a note: that is written on white paper)
var lamps: Array = []  # {p, h, col, reach, odd, end, kind}
var flies: Array = []
var vp: SubViewport
var soft: SubViewport  # (LEAN)
var soft_mat: ShaderMaterial
var soft_rect: ColorRect
var pool: DrawNode
var glass: ColorRect
var unseen := 4  # frames at the start in which the glass and the drops are drawn whatever the hour (by day they change nothing): made ready at the first dusk or rain, their shaders were a stop of 15 to 280 ms in the drive
var thin: ColorRect  # (THIN)
var layer: CanvasLayer
var mat: ShaderMaterial
var spot: GradientTexture2D
var beam: ImageTexture
var tail := 0.0
var was_speed := 0.0
var black: ColorRect
var tended := 0.0
var cars: Array = []  # other cars' [place, heading, which car] this frame
var mine_out := 0.0  # how far your car's lights are out (inside a garage: getaway.gd)
var mine := ""  # the car you drive, if the map doesn't say (just drive)
var town := false  # coloured windows and signs, and lamps of two kinds (set before setup)
var always := false  # it is shown whatever the map is doing (set before setup): the rush turns it to day under its notes
var snows := false  # what falls is snow (set before setup)
var phones: Array = []  # the people near the car who hold one up
var glow: Glow
var falls: Falls
var drew := false  # the last picture had something in it that moves by itself (_draw_light)


func setup(game: Node) -> void:
	g = game
	process_mode = Node.PROCESS_MODE_ALWAYS
	var view := g.get_viewport().get_visible_rect().size
	vp = SubViewport.new()
	vp.size = Vector2i(view / PART)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if LEAN:
		soft = SubViewport.new()
		soft.size = vp.size
		soft.disable_3d = true
		soft.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(soft)
		soft.add_child(vp)  # (one inside the other: the light's is drawn first)
		soft_mat = ShaderMaterial.new()
		soft_mat.shader = Shader.new()
		soft_mat.shader.code = SOFT
		soft_mat.set_shader_parameter("light_tex", vp.get_texture())
		soft_mat.set_shader_parameter("noise", g.depth.noise_tex)
		soft_mat.set_shader_parameter("size", view)
		soft_rect = ColorRect.new()
		soft_rect.material = soft_mat
		soft_rect.size = soft.size
		soft.add_child(soft_rect)
	else:
		add_child(vp)
	black = ColorRect.new()
	black.color = Color.BLACK
	black.size = view
	vp.add_child(black)
	pool = DrawNode.new()
	pool.draw_fn = _draw_light
	pool.scale = Vector2.ONE / PART
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	pool.material = add
	vp.add_child(pool)
	spot = GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color.WHITE)
	gr.set_color(1, Color.BLACK)
	gr.add_point(0.3, Color(0.62, 0.62, 0.62))
	gr.add_point(0.65, Color(0.16, 0.16, 0.16))
	spot.gradient = gr
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	spot.width = 64
	spot.height = 64
	beam = _beam()
	glow = Glow.new()
	vp.add_child(glow)
	glow.setup(self)
	layer = CanvasLayer.new()
	layer.layer = 3  # (over the drawing, under the gauge)
	var over := preload("res://scripts/graphics.gd").over_world()
	if over != null:
		layer.custom_viewport = over
	add_child(layer)
	glass = ColorRect.new()
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.size = view
	mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADE
	if town:
		sh.code = SHADE.replace("//KEY", KEY).replace("//LIT", "shown = mix(shown, glow, key * dark);").replace("uniform vec3 hour", "uniform sampler2D glows : repeat_disable, filter_nearest;\nuniform vec3 hour")
		mat.set_shader_parameter("glows", Ink.glows())
	if LEAN:
		sh.code = LEAN_SHADE
		if town:
			sh.code = LEAN_SHADE.replace("//KEY", KEY_LEAN).replace("uniform vec3 hour", "uniform sampler2D glows : repeat_disable, filter_nearest;\nuniform vec3 hour")
		mat.set_shader_parameter("soft_tex", soft.get_texture())
	mat.shader = sh
	mat.set_shader_parameter("light_tex", vp.get_texture())
	mat.set_shader_parameter("red_k", RED_K)
	mat.set_shader_parameter("noise", g.depth.noise_tex)
	mat.set_shader_parameter("size", view)
	glass.material = mat
	glass.visible = false
	layer.add_child(glass)
	thin = ColorRect.new()
	thin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thin.size = view
	thin.material = CanvasItemMaterial.new()
	thin.material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	thin.visible = false
	layer.add_child(thin)
	falls = Falls.new()
	falls.setup(snows, view, LEAN)
	falls.visible = false
	falls.material.set_shader_parameter("light_tex", soft.get_texture() if LEAN else vp.get_texture())
	falls.material.set_shader_parameter("noise", g.depth.noise_tex)
	layer.add_child(falls)
	var ink: ShaderMaterial = g.towers.mat  # (this map's own: the others' pen stays as it is)
	var pen := ink.shader.code.replace("varying flat float pic;", "uniform float night = 0.0;\nvarying flat float pic;")
	if town:  # (last of all: a map that makes what stands there paler must not pale the lights)
		pen = pen.replace("	vec4 c = ", "	vec3 raw = COLOR.rgb;  // (as it was painted: the airport's pens change it)\n	vec4 c = ")
		ink.shader.code = pen.substr(0, pen.rfind("}")) + TOWN.replace("GLOWS", "%.1f" % Ink.GLOW.size()) + "}\n"
		Ink.lit = lamps
	else:
		ink.shader.code = pen.replace("	COLOR.a *= step(back", PANES + "	COLOR.a *= step(back")
	Kit.lit = lamps


func _exit_tree() -> void:
	if is_same(Kit.lit, lamps):  # (the next run may have put its own there already)
		Kit.lit = null
	if is_same(Ink.lit, lamps):
		Ink.lit = null


## One lamp's beam: it opens out, soft at its edges, brightest near the car. Forward is +x, its middle is y 0.5. The widening
## is in the picture, not in the shape it is drawn on (a picture stretched on a shape with a wide end comes out bent).
func _beam() -> ImageTexture:
	var w := 96
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var fx := (x + 0.5) / w
			var fy := (y + 0.5) / h * 2.0 - 1.0
			var wide := lerpf(0.07, 0.72, pow(fx, 0.8))
			var a := exp(-pow(fy / wide, 2.0) * 2.2) * 0.72 * lerpf(1.25, 0.9, fx)
			a *= smoothstep(0.0, 0.03, fx) * pow(1.0 - fx, 1.15) * smoothstep(1.0, 0.75, absf(fy))
			a = clampf(a, 0.0, 1.0)
			img.set_pixel(x, y, Color(a, a, a))
	return ImageTexture.create_from_image(img)


static func light_at(at_hour: float) -> Color:
	var t := fposmod(at_hour, ROUND)
	for k in HOURS.size() - 1:
		if t <= float(HOURS[k + 1][0]):
			return (HOURS[k][1] as Color).lerp(HOURS[k + 1][1], smoothstep(0.0, 1.0, (t - float(HOURS[k][0])) / (float(HOURS[k + 1][0]) - float(HOURS[k][0]))))
	return Color.WHITE


## A lamp at p, h up, that shines `reach` px round itself on the ground. `kind`: "lamp", "sign" (glows, hardly reaches the
## ground), "house" (its windows' light on the ground before it) or "blink". It goes when the road behind the car has passed `end`.
func lamp(p: Vector2, h: float, col: Color, reach: float, end: float, kind := "lamp") -> void:
	lamps.append({"p": p, "h": h, "col": col, "reach": reach, "end": end, "kind": kind})


## A lamp that is there already has another colour now: its light is kept drawn, and stayed as it was.
func relight(l: Dictionary) -> void:
	var key := Vector2i(((l["p"] as Vector2) / Glow.PATCH).floor())
	if glow.patches.has(key):
		glow.patches[key]["stale"] = true


func _process(delta: float) -> void:
	if glass.size != g.view:  # (the window has another shape: split screen, a foldable)
		glass.size = g.view
		thin.size = g.view
		black.size = g.view
		vp.size = Vector2i(g.view / PART)
		if LEAN:
			soft.size = vp.size
			soft_rect.size = soft.size
			soft_mat.set_shader_parameter("size", g.view)
		mat.set_shader_parameter("size", g.view)
		falls.fit(g.view)
	tended += delta
	if tended > 0.5:  # (by day too: they would pile up)
		tended = 0.0
		_prune()
	glow.tend()
	var want: float = 1.0 if always or g.state in ["play", "rest", "crashed"] else 0.0  # (also under a pause: turned to day there, the time seemed to have gone on)
	shown = move_toward(shown, want, delta / 0.5)
	var e := smoothstep(0.0, 1.0, shown)
	tint = Color.WHITE.lerp(light_at(hour).lerp(Color(0.62, 0.67, 0.74) * light_at(hour).get_luminance(), rain * 0.35), e)
	tint.a = 1.0
	dark = smoothstep(0.8, 0.46, tint.get_luminance())
	if not get_tree().paused:  # (the road doesn't get wet or dry while the game is held)
		wet = move_toward(wet, 0.0 if snows else clampf(rain * 1.25, 0.0, 1.0), delta / (5.0 if rain > 0.25 else 22.0))
	var on: bool = (unseen > 0 or tint.get_luminance() < 0.995 or rain * e > 0.01 or mist * e > 0.01 or wet * e > 0.01) and g.world.is_visible_in_tree()  # (a map hidden behind a page costs nothing)
	var plain := THIN and unseen <= 0 and dark <= 0.0 and mist * e <= 0.01 and wet * e <= 0.01 and flash * e <= 0.0
	glass.visible = on and not plain
	thin.visible = on and plain
	falls.visible = on and (unseen > 0 or rain * e > 0.01)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on and (unseen > 0 or dark > 0.0) else SubViewport.UPDATE_DISABLED
	if LEAN:
		soft.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on and not plain else SubViewport.UPDATE_DISABLED
	g.towers.mat.set_shader_parameter("night", dark)
	if not on:
		return
	if unseen > 0:
		unseen -= 1
		if unseen == 0:
			for mi in glow.firsts:
				mi.queue_free()
			glow.firsts.clear()
	var now := tint.lerp(Color(1.06, 1.08, 1.16), flash * e * 0.75)
	thin.color = now
	mat.set_shader_parameter("hour", Vector3(now.r, now.g, now.b))
	mat.set_shader_parameter("mist", mist * e)
	var at: Vector2 = (g.cam.get_screen_center_position() as Vector2).rotated(-g.cam_rot) * g.cam.zoom.x * g.depth.spread.x
	for m: ShaderMaterial in [mat, falls.material] if falls.visible else [mat]:
		m.set_shader_parameter("dark", dark)
		m.set_shader_parameter("wet", wet * e)
		m.set_shader_parameter("t", fmod(g.clock, 600.0))
		m.set_shader_parameter("at", at)
	if LEAN and not plain:
		soft_mat.set_shader_parameter("wet", wet * e)
		soft_mat.set_shader_parameter("at", at)
	if falls.visible:
		falls.material.set_shader_parameter("rain", rain * e)
	var braking: float = (was_speed - g.speed) / maxf(delta, 0.001)
	was_speed = g.speed
	tail = lerpf(tail, 1.0 if braking > 60.0 or g.speed < 20.0 else 0.0, 1.0 - exp(-delta * 9.0))
	if dark > 0.0:
		if not get_tree().paused:
			_tend(delta)
		glow.show_now()
		if Engine.get_process_frames() % 10 == 0:
			_find_phones()
		if drew or not flies.is_empty() or not phones.is_empty():
			pool.queue_redraw()


func _prune() -> void:
	var behind: float = g.lens[0]
	if behind <= 0.0:  # (a lap: the road stays, and a city has hundreds of them)
		return
	var gone := []
	for k in range(lamps.size() - 1, -1, -1):
		var l: Dictionary = lamps[k]
		if not l.has("end"):  # (a street lamp: street_kit.gd only says where)
			l["end"] = g.lens[g.lens.size() - 1] + 1800.0
		if float(l["end"]) < behind:
			lamps.remove_at(k)
			if k < glow.taken:
				gone.append(l)
	if not gone.is_empty():
		glow.drop(gone)


func _tend(delta: float) -> void:
	# fireflies, where there are fields and trees
	var place: String = g.street.district_at(g._progress_len()) if g.street.has_method("district_at") else ""
	if dark > 0.8 and rain < 0.1 and place in ["highway", "pass"] and flies.size() < 14 and randf() < delta * 5.0:
		var i: int = mini(g.road.size() - 1, g.progress_i + 30 + randi() % 60)
		var side := 1.0 if randf() < 0.5 else -1.0
		flies.append([g.road[i] + Vector2.from_angle(g._dir_at(i)).orthogonal() * side * (g.widths[i] * 0.5 + randf_range(30.0, 190.0)), randf() * TAU, 0.0])
	for f: Array in flies:
		f[2] += delta
		f[0] += Vector2(cos(f[1] + f[2] * 1.3), sin(f[1] * 1.7 + f[2] * 0.9)) * 22.0 * delta
	flies = flies.filter(func(f: Array) -> bool: return f[2] < 9.0)


# ---------------------------------------------------------------- the light's picture

## Where a point h over the ground is on the screen.
func _seen(p: Vector2, h: float) -> Vector2:
	return _seen_at(p, g._ground(p) + h)


func _seen_at(p: Vector2, h: float) -> Vector2:
	return (g.depth.seen(p, h) - g.cam.get_screen_center_position()) * g.cam.zoom + g.view * 0.5


## A lamp seen for the first time: when it goes on, and in a town the lamps of some streets are orange, of others white.
func _first(l: Dictionary) -> void:
	l["odd"] = randf()
	var col: Color = l["col"]
	if town and l["kind"] == "lamp" and col.r > col.b:
		var q := ((l["p"] as Vector2) / 640.0).floor()
		var h := fposmod(sin(q.x * 12.9 + q.y * 78.2) * 43758.5, 1.0)
		l["col"] = (Color(1.0, 0.62, 0.26) if h < 0.45 else Color(0.78, 0.9, 1.0) if h < 0.8 else Color(1.0, 0.86, 0.62)) * col.get_luminance() * 1.15


func _spot(n: Node2D, at: Vector2, rad: float, col: Color, flat := 1.0) -> void:
	n.draw_texture_rect(spot, Rect2(at - Vector2(rad, rad * flat), Vector2(rad * 2.0, rad * 2.0 * flat)), false, Color(col.r, col.g, col.b, 1.0))  # (a Color times a number takes its alpha down with it)


## How far off the furthest corner of what is seen is, px (measured: 0.75; a tablet and a phone on its side see much further).
func _far() -> float:
	return g.view.length() * 0.8 / minf(g.view.x / 720.0, g.view.y / 1280.0)


## What moves by itself: fireflies, and a phone held up here and there. (All that stays where it is, and the cars: night_glow.gd.)
func _draw_light(n: Node2D) -> void:
	var z: float = g.cam.zoom.x * g.depth.spread.x
	drew = not flies.is_empty()
	for f: Array in flies:
		var a := smoothstep(0.0, 1.0, f[2]) * (1.0 - smoothstep(7.5, 9.0, f[2])) * smoothstep(-0.1, 0.8, sin(f[2] * 2.4 + f[1]))
		_spot(n, _seen(f[0], 14.0), 13.0 * z, Color(0.75, 0.95, 0.35) * a)
	for p: Dictionary in phones:
		drew = true
		_spot(n, _seen(p["p"], 20.0), 15.0 * z, Color(0.8, 0.9, 1.0) * (0.55 * smoothstep(0.3, 0.6, dark)))


## Who near the car holds a phone up (looked through only now and then: a city has 150 people).
func _find_phones() -> void:
	phones.clear()
	var far := pow(_far(), 2.0)
	for p: Dictionary in g.crowd.people:
		if (p["p"] as Vector2).distance_squared_to(g.pos) < far and fposmod(float(p["rate"]) * 37.0, 1.0) < 0.4:
			phones.append(p)
