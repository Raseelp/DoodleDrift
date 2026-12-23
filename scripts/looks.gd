extends RefCounted
## How your cars look: the plain paints, wheels and trail colours that points buy, and the special paint each car can win. What
## you have and what is on is in drift.cfg [looks]. dress() puts a look on a 3D car (cars/models); car_bake.gd draws the pictures
## of it that the road and the pages show. A car nothing was ever put on is drawn as before, from the pictures in the game.

const Vehicles = preload("res://scripts/vehicles.gd")
const ON := true  # false: no paint button, and every car as it was

## name, colour, the cars it is left out for (their own paint is that colour already). With the car's own one first, eight each.
const PAINTS := [
	["orange", Color("e2993f"), ["datsun"]], ["red", Color("b9301f"), ["evo"]], ["blue", Color("2f66b8"), ["r34"]],
	["green", Color("3f8f5a"), ["s14"]], ["white", Color("ece6d8"), ["buggy", "polestar"]], ["black", Color("34323c"), ["mustang", "shelby"]],
	["pink", Color("d9698c"), []], ["mustard", Color("c9961c"), ["pickup"]]]
const WHEELS := [["black", Color("45434e"), ["shelby"]], ["gold", Color("d8a73a"), ["evo"]], ["red", Color("c23a28"), ["buggy"]]]
const SMOKES := [["grey", Color("8d8a92"), ["mustang"]], ["red", Color("cf5a48"), []], ["blue", Color("7ba3dc"), []]]
const PRICE := {"paint": 40000, "wheels": 25000, "smoke": 15000}  # (docs/scoring.md: about 9, 6 and 3 minutes of driving)
const KINDS := ["paint", "wheels", "smoke"]
const SPECIAL := "special"  # the paint's name in the save when the special one is on

## Each car's own body colour (its model's), wheels and trail, as their swatches show them.
const BODY := {"datsun": Color("e08433"), "pickup": Color("e2ad21"), "evo": Color("bc2128"), "s14": Color("217084"), "r34": Color("3f4477"),
	"mustang": Color("3b3a3d"), "buggy": Color("edefed"), "polestar": Color("f2efea"), "shelby": Color("26272f")}
const RIM := {"datsun": Color("ccccd1"), "pickup": Color("bcbfc4"), "evo": Color("d6a342"), "s14": Color("ede0c4"), "r34": Color("fce29e"),
	"mustang": Color("dee1e3"), "buggy": Color("d92b2b"), "polestar": Color("e5e5ea"), "shelby": Color("444751")}
const TRAIL := {"datsun": Color("fcf6e8"), "pickup": Color("7a5636"), "evo": Color("d9772e"), "s14": Color("217084"), "r34": Color("fce29e"),
	"mustang": Color("6b6770"), "buggy": Color("3a3a42"), "polestar": Color("a9d3e6"), "shelby": Color("f2efe5")}


# ---------------------------------------------------------------- what there is, what is yours, what is on

## What can be put on this car: [name, colour, price], its own first ("" costs nothing).
static func choices(id: String, kind: String) -> Array:
	var out := [["", {"paint": BODY, "wheels": RIM, "smoke": TRAIL}[kind][id], 0]]
	for e: Array in {"paint": PAINTS, "wheels": WHEELS, "smoke": SMOKES}[kind]:
		if not (e[2] as Array).has(id):
			out.append([e[0], e[1], PRICE[kind]])
	return out


static func color(kind: String, name: String) -> Color:
	for e: Array in {"paint": PAINTS, "wheels": WHEELS, "smoke": SMOKES}[kind]:
		if e[0] == name:
			return e[1]
	return Color.WHITE


static func has(cfg: ConfigFile, id: String, kind: String, name: String) -> bool:
	if name == "":
		return true
	if name == SPECIAL:
		return bool(cfg.get_value("skins", "won_" + id, false))
	return (cfg.get_value("looks", "%s_%s" % [kind, id], []) as Array).has(name)


## What is on: {paint, wheels, smoke}, "" its own. Only what is yours counts.
static func on(cfg: ConfigFile, id: String) -> Dictionary:
	var out := {}
	for kind: String in KINDS:
		var name := String(cfg.get_value("looks", "on_%s_%s" % [kind, id], "")) if ON else ""
		out[kind] = name if has(cfg, id, kind, name) else ""
	return out


static func left(cfg: ConfigFile) -> int:
	return int(cfg.get_value("points", "left", 0))


## Paid with the points left to spend; what they opened (earned) stays. False, and nothing is changed, if they don't reach.
static func buy(cfg: ConfigFile, id: String, kind: String, name: String) -> bool:
	if has(cfg, id, kind, name) or left(cfg) < int(PRICE[kind]) or name == SPECIAL:
		return false
	var had: Array = (cfg.get_value("looks", "%s_%s" % [kind, id], []) as Array).duplicate()
	had.append(name)
	cfg.set_value("looks", "%s_%s" % [kind, id], had)
	cfg.set_value("points", "left", left(cfg) - int(PRICE[kind]))
	return true


static func use(cfg: ConfigFile, id: String, kind: String, name: String) -> void:
	if has(cfg, id, kind, name):
		cfg.set_value("looks", "on_%s_%s" % [kind, id], name)


## The cheapest thing there still is to buy for this car: [kind, name, colour, price] ([]: it has everything).
static func next(cfg: ConfigFile, id: String) -> Array:
	var best := []
	for kind: String in KINDS:
		for e: Array in choices(id, kind):
			if not has(cfg, id, kind, e[0]):
				if best.is_empty() or int(e[2]) < int(best[3]):
					best = [kind, e[0], e[1], e[2]]
				break
	return best


## Whether anything but its own is on the body (its trail is coloured where it is drawn: tinted, tint_mat).
static func plain(look: Dictionary) -> bool:
	return look.get("paint", "") == "" and look.get("wheels", "") == ""


static func key(id: String, look: Dictionary) -> String:
	return "%s|%s|%s" % [id, look.get("paint", ""), look.get("wheels", "")]


# ---------------------------------------------------------------- the trail's colour

const INK := Color(0.09, 0.09, 0.1)


static func _lum(c: Color) -> float:
	return c.r * 0.3 + c.g * 0.59 + c.b * 0.11


## How light its own trail is: what is as light takes the chosen colour whole. (Okami's is by the siren's colours in its tear,
## not by the torn paper's white edge: by that one the inside of the tear went black.)
static func _own(id: String) -> float:
	return 0.24 if id == "shelby" else _lum(TRAIL[id])


## A colour of the trail this car is drawn with, in the one chosen for it: as dark or light against it as it was against its own.
static func tinted(c: Color, id: String, to: Color) -> Color:
	var own := _own(id)
	var l := _lum(c)
	var o := INK.lerp(to, clampf(l / own, 0.0, 1.0)).lerp(Color.WHITE, clampf((l - own) / maxf(1.0 - own, 0.05), 0.0, 1.0) * 0.45)
	return Color(o.r, o.g, o.b, c.a)


## The same as the last lines of a shader (depth.gd "trail").
const TINT_CODE := """
uniform vec3 trail_col = vec3(1.0);
uniform float trail_own = 1.0;
void fragment() {
	float l = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	COLOR.rgb = mix(mix(vec3(0.09, 0.09, 0.1), trail_col, clamp(l / trail_own, 0.0, 1.0)), vec3(1.0), clamp((l - trail_own) / max(1.0 - trail_own, 0.05), 0.0, 1.0) * 0.45);
}
"""


static func tint_mat(mat: ShaderMaterial, id: String, smoke: String) -> void:
	mat.set_shader_parameter("trail_col", _rgb(color("smoke", smoke)))
	mat.set_shader_parameter("trail_own", _own(id))


# ---------------------------------------------------------------- on the 3D car

static var _shader: Shader


## The cars' own shader with the paints put in: kept apart, so a car as it was is drawn by the shader it always had.
static func shader() -> Shader:
	if _shader == null:
		var s := (load("res://cars/ink_car.gdshader") as Shader).code.replace("\r", "")
		var parts := [
			["void vertex() {", "#include \"res://cars/skins.gdshaderinc\"\nuniform bool painted = false;\nuniform vec3 body_col = vec3(1.0);\nuniform vec3 coat_col = vec3(1.0);\n"
				+ "uniform bool rims = false;\nuniform vec3 rim_col = vec3(1.0);\nuniform vec2 axles = vec2(1.3, -1.3);\n", true],
			["	vec3 base = COLOR.rgb;\n", "	if (painted && k == 0 && distance(base, body_col) < 0.06) {\n		base = coat_col;\n	}\n	vec3 body = base;\n", false],
			["	vec3 cast = vec3(0.0);", """	if (skin > 0) {
		if (k == 0) {
			bare = 0.0;
			own = 0.0;
			base = skinned(obj, normalize(on), own);
		} else if (k == 4 && obj.y < 0.8 && abs(obj.z) > 0.6) {
			base = RIMS[skin] * (0.75 + 0.25 * dot(COLOR.rgb, vec3(0.34)));
		} else if (skin == 7 && (k == 2 || k == 4 || k == 5) && COLOR.r > 0.5 && COLOR.g < 0.6 && obj.x > -2.1) {
			base = vec3(0.98, 0.76, 0.12);
		} else if (skin == 5 && k == 5 && COLOR.b > COLOR.r * 1.05) {  // (its mist, darker)
			base = vec3(0.3, 0.33, 0.47);
		}
		if (skin == 9 && k == 5 && abs(obj.z) > 0.7 && obj.y > 0.25 && obj.y < 1.1 && obj.x < 0.78 && obj.x > -1.1 && COLOR.r < 0.3) {  // (its letters, pale on the night)
			base = vec3(0.97, 0.95, 0.9);
			k = 5;
		}
	}
	if (rims && (k == 4 && abs(obj.z) > 0.55 || (k == 2 || k == 5) && abs(obj.z) > 0.7 && max(COLOR.r, COLOR.g) > 0.35) && min(distance(obj.xy, vec2(axles.x, 0.34)), distance(obj.xy, vec2(axles.y, 0.34))) < 0.36) {
		base = rim_col * (0.75 + 0.25 * dot(COLOR.rgb, vec3(0.34)));
	}
""", true]]
		for p: Array in parts:
			if s.count(p[0]) != 1:
				push_error("looks.gd: ink_car.gdshader has changed at: " + p[0])
				return null
			s = s.replace(p[0], p[1] + p[0] if p[2] else p[0] + p[1])
		# (what these ask of the body's colour goes by the colour it was built in, not the one put on it)
		s = s.replace("!roof && base.r > 0.5", "!roof && COLOR.r > 0.5").replace("} else if (base.b > 0.5) {", "} else if (COLOR.b > 0.5) {").replace("(f.y < 0.58 ? COLOR.rgb", "(f.y < 0.58 ? body")
		_shader = Shader.new()
		_shader.code = s
	return _shader


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## Where the light comes from in the garage's film and the cars' pictures from the side, turned from the road's (degrees; worked
## out from the pictures: each was filmed parked its own way).
const LIT_FROM := {"datsun": 231.0, "pickup": 81.0, "evo": 99.0, "s14": 168.0, "r34": 5.0, "mustang": 15.0, "buggy": 161.0, "polestar": 14.0, "shelby": 279.0}
const SUN := Vector3(-0.5, 1.15, -0.72)  # (ink_car.gdshader's)


## A look on a 3D car (an instance of cars/models/<id>.scn; the model itself stays as it is). garage: lit as in the garage.
static func dress(car: Node3D, id: String, look: Dictionary, garage := false) -> void:
	var paint: String = look.get("paint", "")
	var wheels: String = look.get("wheels", "")
	for m: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		var from := m.mesh.surface_get_material(0) as ShaderMaterial
		if from == null:
			continue
		var mat := from.duplicate() as ShaderMaterial
		m.set_surface_override_material(0, mat)
		if garage:
			mat.set_shader_parameter("sun", SUN.rotated(Vector3.UP, deg_to_rad(LIT_FROM[id])))
		if plain(look) or shader() == null:
			continue
		mat.shader = shader()
		mat.set_shader_parameter("skin", Vehicles.ORDER.find(id) + 1 if paint == SPECIAL else 0)
		mat.set_shader_parameter("painted", paint != "" and paint != SPECIAL)
		mat.set_shader_parameter("body_col", _rgb(BODY[id]))
		mat.set_shader_parameter("coat_col", _rgb(color("paint", paint)))
		mat.set_shader_parameter("rims", wheels != "")
		mat.set_shader_parameter("rim_col", _rgb(color("wheels", wheels)))
		mat.set_shader_parameter("axles", Vector2(Vehicles.SPECS[id]["fa"], Vehicles.SPECS[id]["ra"]))
