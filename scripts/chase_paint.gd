extends Node2D
## The police siren as paint on the road: red to the left of the car and blue to its right, stronger by turns, slowly and softly
## (never a flash). By night the paint is light. Placed by where it is on the screen, so that it can shine in at an edge.

const BIG := [330.0, 430.0]  # px on the screen: by day, by night
const APART := 74.0
const Depth = preload("res://scripts/depth.gd")
const WARM := 0.5  # s from the start in which all four are drawn, unseen: their shaders are ready before the first dusk
const MUL := "shader_type canvas_item;\nrender_mode blend_mul, unshaded;\nvoid fragment() {\n\tvec4 c = COLOR;\n\tCOLOR = vec4(mix(vec3(1.0), c.rgb, c.a), 1.0);\n}"
const LIT := "shader_type canvas_item;\nrender_mode blend_premul_alpha, unshaded;\nvoid fragment() {\n\tvec3 c = COLOR.rgb * COLOR.a;\n\tCOLOR = vec4(c, max(c.r, max(c.g, c.b)));\n}"

static var _shaders: Array = []
var pics: Array[Sprite2D] = []  # red, blue by day, red, blue by night


var age := 0.0


## On the road (`depth`: it lies on the ground as everything there does), or on a page over it (none).
func _init(depth: Node = null) -> void:
	if _shaders.is_empty():
		for code: String in [MUL, LIT]:
			var sh := Shader.new()
			sh.code = code
			_shaders.append(sh)
			var on := Shader.new()
			var ground := Depth.shader_code(false, "ground")
			on.code = ground.replace("render_mode blend_mix;", code.get_slice("\n", 1)) + code.substr(code.find("void fragment"))
			_shaders.append(on)
	var mats: Array = []
	for k in 2:
		if depth == null:
			var m := ShaderMaterial.new()
			m.shader = _shaders[k * 2]
			mats.append(m)
		else:
			var m: ShaderMaterial = depth.make_material(false, "ground")
			m.shader = _shaders[k * 2 + 1]
			mats.append(m)
	age = 0.0 if depth != null else WARM
	for n: String in ["red", "blue", "red_night", "blue_night"]:
		var s := Sprite2D.new()
		s.texture = load("res://art/ui/chase/%s.webp" % n)
		s.material = mats[0 if pics.size() < 2 else 1]
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		s.visible = false
		pics.append(s)
		add_child(s)


## t: s, dark: 0 day .. 1 night, a: how much of it is seen. `scale` and place are the node's own.
func show_at(t: float, dark: float, a: float) -> void:
	age += get_process_delta_time()
	var beat := 0.5 + 0.5 * sin(t * 5.6)
	for k in 4:
		var night := k >= 2
		var v: float = (0.35 + 0.6 * beat if k % 2 == 0 else 0.95 - 0.6 * beat) * a * (dark if night else 1.0 - dark)
		pics[k].visible = v > 0.01 or age < WARM
		pics[k].self_modulate.a = maxf(v, 0.004) if age < WARM else v
		pics[k].position.x = -APART if k % 2 == 0 else APART
		pics[k].scale = Vector2.ONE * float(BIG[1 if night else 0]) / 460.0
