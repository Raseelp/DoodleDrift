extends MeshInstance2D
## The rain and the snow of night.gd: only the drops themselves are drawn, each on a small patch of its own, all in one drawing. (They
## were worked out for every pixel of the screen, three layers deep, and nearly all of it was empty.)

## What both share: a drop is one cell of a layer's grid. VERTEX: which column and row, UV: which corner, and twice the layer in x.
const HEAD := """shader_type canvas_item;
render_mode unshaded, blend_mix, skip_vertex_transform;
uniform sampler2D light_tex : repeat_disable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float dark = 0.0;
uniform float rain = 0.0;
uniform float wet = 0.0;
uniform vec2 at = vec2(0.0);
uniform vec2 size = vec2(720.0, 1280.0);
uniform float t = 0.0;
varying vec2 f;
varying flat float big;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 light_at(vec2 uv) {  // (as in night.gd SHADE)
	vec3 light = texture(light_tex, uv).rgb;
	if (wet > 0.01) {
		float shake = (texture(noise, (uv * size + at) / 340.0).r - 0.5) * 0.02;
		vec3 low = vec3(0.0);
		for (int i = 1; i < 6; i++) {
			low += texture(light_tex, uv + vec2(shake, -0.022 * float(i))).rgb * (1.0 - float(i) * 0.15);
		}
		light += max(low * 0.2 - 0.06, vec3(0.0)) * wet * 1.5;
	}
	return 1.0 - exp(-light * 1.25);
}
"""
const RAIN := """  // short strokes of the pen, three deep
varying flat float s;
void vertex() {
	float i = floor(UV.x * 0.5);
	vec2 corner = vec2(UV.x - i * 2.0, UV.y);
	s = 1.0 + i * 0.45;
	float col = VERTEX.x;
	float fall = t * (1250.0 + 260.0 * i) * (0.85 + 0.3 * hash(vec2(col, i)));
	vec2 cell = vec2(col, floor(-fall / 190.0) + VERTEX.y);
	float h = hash(cell + i * 17.0);
	big = 0.0;
	f = vec2((corner.x - 0.5) * 0.13, corner.y * 0.25);
	vec2 p = vec2((col + 0.2 + 0.6 * fract(h * 91.0) + f.x) * 22.0, (cell.y + f.y) * 190.0 + fall);
	p.x -= p.y * 0.16;
	VERTEX = h <= rain * 0.42 ? p / s : vec2(-99.0);
}
void fragment() {
	float line = 1.0 - smoothstep(0.028, 0.062, abs(f.x));
	float len = smoothstep(0.0, 0.05, f.y) * (1.0 - smoothstep(0.16, 0.24, f.y));
	COLOR = vec4(mix(vec3(0.34, 0.38, 0.5), vec3(0.75, 0.82, 0.95), dark) + light_at(SCREEN_UV) * 0.4, line * len * 0.5 / s);
}
"""
## Soft flakes, three deep, drifting as they come down. They stay with the world as the car goes, the near ones less.
const SNOW := """
void vertex() {
	float i = floor(UV.x * 0.5);
	vec2 corner = vec2(UV.x - i * 2.0, UV.y);
	float s = 1.0 + i * 0.4;
	vec2 go = at * (0.75 - 0.15 * i) * s - vec2(0.0, t * (95.0 + 25.0 * i));  // (how far the layer has come)
	vec2 cell = floor((go - vec2(14.0, 0.0)) / 64.0) + VERTEX;
	float h = hash(mod(cell, 512.0) + i * 17.0);
	big = 2.4 + 2.6 * fract(h * 13.0);
	vec2 mid = (cell + 0.22 + 0.56 * vec2(fract(h * 91.0), fract(h * 37.0))) * 64.0;
	f = (corner * 2.0 - 1.0) * (big + 1.2);
	vec2 p = mid + f;
	p.x -= sin(t * 0.8 + i * 2.1 + p.y * 0.006) * 14.0;
	VERTEX = h <= rain * 0.62 ? (p - go) / s : vec2(-99.0);
}
void fragment() {
	COLOR = vec4(mix(vec3(1.0), vec3(0.74, 0.8, 0.94), dark) + light_at(SCREEN_UV) * 0.3, 0.85 * (1.0 - smoothstep(big - 1.2, big + 0.6, length(f))));
}
"""

var snows := false


func setup(snow: bool, view: Vector2, lean := false) -> void:
	snows = snow
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = HEAD + (SNOW if snows else RAIN)
	if lean:  # (light_tex is the light as it is laid on already: night.gd SOFT)
		m.shader.code = m.shader.code.replace("vec3 light = texture(light_tex, uv).rgb;", "return texture(light_tex, uv).rgb;\n	vec3 light = vec3(0.0);")
	material = m
	fit(view)
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))


## As many of them as the screen needs.
func fit(view: Vector2) -> void:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 3:
		var s := 1.0 + i * (0.4 if snows else 0.45)
		var cols := ceili((view.x * s + 28.0) / 64.0) + 1 if snows else ceili((view.x + view.y * 0.16) * s / 22.0) + 1
		var rows := ceili(view.y * s / (64.0 if snows else 190.0)) + 1
		for y in rows:
			for x in cols:
				var n := v.size()
				for c: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
					v.append(Vector2(x, y))
					uv.append(c + Vector2(i * 2.0, 0.0))
				idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = made
	(material as ShaderMaterial).set_shader_parameter("size", view)
