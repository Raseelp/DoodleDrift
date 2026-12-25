extends RefCounted
## Cuts a car's own 3D model into the parts it breaks into (crash_view.gd): every triangle goes to exactly one, along the panels' edges.
## No file of its own: the model is the one the garage shows. read() on the main thread, cut() on another, build() on the main one.

const Looks = preload("res://scripts/looks.gd")
## Per car: where its axles are, and how big its wheels (m).
const DIM := {"datsun": [1.384, -1.232, 0.32], "evo": [1.3, -1.31, 0.335], "s14": [1.4, -1.37, 0.345], "r34": [1.326, -1.301, 0.335], "mustang": [1.42, -1.3, 0.365],
	"pickup": [1.5, -1.45, 0.36], "buggy": [1.68, -1.4, 0.43], "polestar": [1.42, -1.4, 0.36], "shelby": [1.42, -1.34, 0.37]}
var parts := {}  # name -> {node, pivot, half, mats}
var root: Node3D
var lo: Vector3
var hi: Vector3
var id := ""
var fill := 0.8
var from: Array = []  # [surface, mesh, where it stands]
var paints: Array = [null, null]
var pools := {}  # name -> {piv, mid, half, arrs: its two surfaces, ready to be a mesh}
var sh: Array = []
var todo: Array = []  # the parts still to be made
static var made := {}  # the last car cut, so that "again" doesn't cut it again: {id, pools, lo, hi, ...}
const KEEP := ["pools", "lo", "hi", "fill", "half_w"]
static var codes := {}  # shaders by the one they are made from


func _wheel(z: float, p0: Vector3, p1: Vector3, p2: Vector3) -> String:
	var r: float = DIM[id][2]
	for k in 2:
		var ax: float = DIM[id][k]
		if maxf(Vector2(p0.x - ax, p0.y - r).length(), maxf(Vector2(p1.x - ax, p1.y - r).length(), Vector2(p2.x - ax, p2.y - r).length())) <= r + 0.045:
			return "wheel_%s%s" % ["f" if k == 0 else "r", "l" if z < 0.0 else "r"]
	return ""


func _name(c: Vector3, belt: float) -> String:
	var ra: float = DIM[id][1]
	var side := "l" if c.z < 0.0 else "r"
	if id == "buggy":
		return "bumper_f" if c.x > hi.x - 0.45 else "wing" if c.y > 1.15 and c.x < -0.6 else "body"
	if c.y > belt + 0.12 and c.x < ra + 0.15:
		return "wing"
	if absf(c.z) > hi.z * 0.9 and c.x > 0.3 and c.x < 1.15 and c.y > belt - 0.02 and c.y < belt + 0.32:
		return "mirror_" + side
	if c.x > hi.x - 0.36 and c.y < belt - 0.22:
		return "bumper_f"
	if c.x < lo.x + 0.36 and c.y < belt - 0.22:
		return "bumper_r"
	if absf(c.z) > half_w - 0.24 and c.x < 0.72 and c.x > -0.5 and c.y > 0.26 and c.y < belt_y:
		return "door_" + side
	if c.y > belt - 0.16 and c.x > screen and c.x < hi.x - 0.2 and absf(c.z) < half_w - 0.16:
		return "bonnet"
	if c.y > belt - 0.14 and c.x < rear and c.x > lo.x + 0.1 and absf(c.z) < half_w - 0.18 and id != "pickup":
		return "boot"
	return "body"


## A triangle cut along the panels' edges: a list of triangles, each a list of three [point, normal, colour].
func _slice(tri: Array, planes: Array) -> Array:
	var out := [tri]
	for pl: Array in planes:
		var ax: int = pl[0]
		var at: float = pl[1]
		var next := []
		for t: Array in out:
			var over := 0
			var under := 0
			for q: Array in t:
				if q[0][ax] > at + 0.0005: over += 1
				elif q[0][ax] < at - 0.0005: under += 1
			if over == 0 or under == 0:
				next.append(t)
				continue
			for sgn: float in [1.0, -1.0]:
				var poly := []
				for k in 3:
					var a: Array = t[k]
					var b: Array = t[(k + 1) % 3]
					var da: float = (a[0][ax] - at) * sgn
					var db: float = (b[0][ax] - at) * sgn
					if da >= 0.0: poly.append(a)
					if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
						var u := da / (da - db)
						poly.append([a[0].lerp(b[0], u), a[1].lerp(b[1], u), a[2].lerp(b[2], u)])
				for k in range(1, poly.size() - 1):
					next.append([poly[0], poly[k], poly[k + 1]])
		out = next
	return out

var half_w := 0.9
var belt_y := 0.8
var screen := 0.86
var rear := -1.55
var deck_at := {}


func read(car: String, model: Node3D, look: Dictionary) -> void:
	id = car
	Looks.dress(model, id, look)
	var known: bool = made.get("id", "") == id
	if known:
		for q: String in KEEP:
			set(q, made[q])
	else:
		fill = model.get_meta("fill", 0.8)
		half_w = model.get_meta("anchors")["wheel"].z
		lo = Vector3(9, 9, 9)
		hi = -lo
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in 2:
			if paints[s] == null:
				paints[s] = m.get_active_material(s)
			if not known:
				from.append([s, m.mesh, m.transform])


func cut() -> void:
	if from.is_empty():
		return
	var sets: Array = []
	for f: Array in from:
		var a: Array = (f[1] as Mesh).surface_get_arrays(f[0])
		var v: PackedVector3Array = f[2] * (a[0] as PackedVector3Array)
		if f[0] == 0:
			for p in v:
				lo = lo.min(p)
				hi = hi.max(p)
		sets.append([f[0], a, v])
	# how high the deck is along the car, near its middle line
	for st: Array in sets:
		if st[0] == 0:
			for p: Vector3 in st[2]:
				if absf(p.z) > half_w * 0.72 and absf(p.z) < half_w * 0.95:
					var q := int(floor(p.x * 5.0))
					if p.y < 1.02:
						deck_at[q] = maxf(deck_at.get(q, 0.0), p.y)
	belt_y = 9.0
	for q in range(-2, 4):
		belt_y = minf(belt_y, deck_at.get(q, 0.85) - 0.05)
	var planes := [[0, hi.x - 0.36], [0, lo.x + 0.36], [0, 0.72], [0, -0.5], [0, screen], [0, rear], [0, hi.x - 0.2], [0, lo.x + 0.1], [1, belt_y], [1, 0.26],
		[2, half_w - 0.16], [2, 0.16 - half_w]]
	for st: Array in sets:
		var a: Array = st[1]
		var v: PackedVector3Array = st[2]
		var has_n: bool = st[0] == 0
		var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if has_n else PackedVector3Array()
		var cols: PackedColorArray = a[Mesh.ARRAY_COLOR] if has_n else PackedColorArray()
		var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if has_n else PackedVector2Array()
		for t in range(0, v.size(), 3):
			var p0 := v[t]
			var p1 := v[t + 1]
			var p2 := v[t + 2]
			var kind := int(uvs[t].x + 0.5) if has_n else 9
			var whole := (p0 + p1 + p2) / 3.0
			var n := ""
			if kind != 0 and kind != 1 and absf(whole.z) > hi.z * 0.62:
				n = _wheel(whole.z, p0, p1, p2)
			var over: Array = []  # the edges it lies across
			if n == "":
				var a0 := p0.min(p1).min(p2)
				var a1 := p0.max(p1).max(p2)
				for pl: Array in planes:
					var ax: int = pl[0]
					var at: float = pl[1]
					if a0[ax] < at - 0.0005 and a1[ax] > at + 0.0005:
						over.append(pl)
			if over.is_empty():
				if n == "":
					n = _name(whole, deck_at.get(int(floor(whole.x * 5.0)), 0.85))
				var to: Array = _pool(n)[st[0]]
				to[0].append(p0)
				to[0].append(p1)
				to[0].append(p2)
				if has_n:
					for j in 3:
						to[1].append(norms[t + j])
						to[2].append(cols[t + j])
						to[3].append(Vector2(kind, 0))
				continue
			var tri := []
			for j in 3:
				tri.append([v[t + j], norms[t + j] if has_n else Vector3.UP, cols[t + j] if has_n else Color.BLACK])
			for one: Array in _slice(tri, over):
				var c: Vector3 = (one[0][0] + one[1][0] + one[2][0]) / 3.0
				var to: Array = _pool(_name(c, deck_at.get(int(floor(c.x * 5.0)), 0.85)))[st[0]]
				for q: Array in one:
					to[0].append(q[0])
					if has_n:
						to[1].append(q[1])
						to[2].append(q[2])
						to[3].append(Vector2(kind, 0))
	for n: String in pools:
		_finish(n)
	made = {"id": id}
	for q: String in KEEP:
		made[q] = get(q)
	from.clear()


## Where the middle of the car as its pictures show it lies in the model (they stand on their lowest point).
func middle() -> Vector3:
	return Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)


func build() -> void:
	root = Node3D.new()
	sh = shaders(paints[0])
	_inside(sh[0])
	todo = pools.keys()


## One more part made a mesh of. False: that was all.
func build_one() -> bool:
	if todo.is_empty():
		return false
	var n: String = todo.pop_back()
	var p: Dictionary = pools[n]
	var am := ArrayMesh.new()
	var used: Array = []
	for s in 2:
		if (p["arrs"][s] as Array).is_empty():
			continue
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p["arrs"][s])
		var mt: ShaderMaterial = (sh[s] as ShaderMaterial).duplicate()
		mt.set_shader_parameter("part_at", p["piv"])
		am.surface_set_material(am.get_surface_count() - 1, mt)
		used.append(mt)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.position = p["piv"]
	mi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	root.add_child(mi)
	parts[n] = {"node": mi, "pivot": p["piv"], "mid": p["mid"], "half": p["half"], "mats": used}
	return not todo.is_empty()


func _pool(n: String) -> Array:
	if not pools.has(n):
		pools[n] = [[PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()], [PackedVector3Array()]]
	return pools[n]


## Where a part turns, and its surfaces from there.
func _finish(n: String) -> void:
	var p: Array = pools[n]
	var a0 := Vector3(9, 9, 9)
	var a1 := -a0
	for q: Vector3 in (p[0][0] if not p[0][0].is_empty() else p[1][0]):
		a0 = a0.min(q)
		a1 = a1.max(q)
	var piv := (a0 + a1) * 0.5
	if n.begins_with("door"):
		piv = Vector3(a1.x, (a0.y + a1.y) * 0.5, piv.z)
	elif n == "bonnet":
		piv = Vector3(a0.x, a1.y - 0.03, 0)
	elif n == "boot":
		piv = Vector3(a1.x, a1.y - 0.03, 0)
	elif n == "body":
		piv = Vector3.ZERO
	var arrs: Array = [[], []]
	for s in 2:
		if p[s][0].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[0] = Transform3D(Basis(), -piv) * (p[s][0] as PackedVector3Array)
		if s == 0:
			arr[1] = p[s][1]
			arr[Mesh.ARRAY_COLOR] = p[s][2]
			arr[Mesh.ARRAY_TEX_UV] = p[s][3]
		arrs[s] = arr
	pools[n] = {"piv": piv, "mid": (a0 + a1) * 0.5, "half": (a1 - a0) * 0.5, "arrs": arrs}


## What stands behind the panels: an engine, the dark cabin with two empty seats, the floor.
func _inside(mat: ShaderMaterial) -> void:
	if id == "buggy":  # (open: all of it is seen as it is)
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := half_w - 0.14
	var fa: float = DIM[id][0]
	var ra: float = DIM[id][1]
	var items := [[Vector3(0, 0.27, 0), Vector3(hi.x - 0.45, 0.04, w), Color(0.13, 0.13, 0.16)]]
	items += [[Vector3(fa + 0.05, 0.5, 0), Vector3(0.34, 0.16, 0.26), Color(0.42, 0.43, 0.46)], [Vector3(fa + 0.05, 0.68, 0), Vector3(0.27, 0.035, 0.16), Color(0.7, 0.24, 0.18)],
			[Vector3(fa - 0.02, 0.55, 0.5), Vector3(0.13, 0.12, 0.09), Color(0.2, 0.2, 0.24)], [Vector3(hi.x - 0.42, 0.5, 0), Vector3(0.03, 0.17, 0.5), Color(0.3, 0.31, 0.34)],
			[Vector3(-0.25, 0.45, -0.38), Vector3(0.24, 0.07, 0.2), Color(0.27, 0.27, 0.31)], [Vector3(-0.25, 0.45, 0.38), Vector3(0.24, 0.07, 0.2), Color(0.27, 0.27, 0.31)],
			[Vector3(-0.5, 0.68, -0.38), Vector3(0.05, 0.22, 0.2), Color(0.3, 0.3, 0.35)], [Vector3(-0.5, 0.68, 0.38), Vector3(0.05, 0.22, 0.2), Color(0.3, 0.3, 0.35)]]
	for it: Array in items:
		var c: Vector3 = it[0]
		var h: Vector3 = it[1]
		for ax in 3:
			for e: float in [-1.0, 1.0]:
				var o := Vector3.ZERO
				o[ax] = e
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 1.0
				var v := Vector3.ZERO
				v[(ax + 2) % 3] = 1.0
				var q := [c + h * (o - u - v), c + h * (o + u - v), c + h * (o + u + v), c + h * (o - u + v)]
				for k: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(o)
					st.set_color(it[2])
					st.set_uv(Vector2(5, 0))
					st.add_vertex(q[k])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mt := mat.duplicate() as ShaderMaterial
	mt.set_shader_parameter("part_at", Vector3.ZERO)
	mi.material_override = mt
	mi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	root.add_child(mi)
	parts["inside"] = {"node": mi, "pivot": Vector3.ZERO, "mid": Vector3.ZERO, "half": Vector3.ONE, "mats": [mt]}


const BEND := """
uniform vec4 dents[3];  // into the car (xyz), and how deep
uniform vec4 spots[3];  // how far along that its skin is, how far to the side, how wide, how far in it goes
uniform float crush = 0.0;  // the deepest of them
uniform float pressed = 0.0;  // m it is pressed in from above
float bh(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float bn(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(bh(i), bh(i + vec3(1,0,0)), f.x), mix(bh(i + vec3(0,1,0)), bh(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(bh(i + vec3(0,0,1)), bh(i + vec3(1,0,1)), f.x), mix(bh(i + vec3(0,1,1)), bh(i + vec3(1,1,1)), f.x), f.y), f.z); }
vec3 bent(vec3 p, inout vec3 nn) {
	if (crush < 0.002) return p;
	vec3 o = p;
	float w1 = bn(vec3(o.x * 2.3, o.y * 2.0, o.z * 2.3) + 7.0);
	for (int i = 0; i < 3; i++) {
		if (dents[i].w < 0.002) continue;
		vec3 hn = dents[i].xyz;
		vec3 t = vec3(-hn.z, 0.0, hn.x);
		float s = dot(hn, o) - spots[i].x;
		float lat = dot(t, o) - spots[i].y;
		float c = dents[i].w * (spots[i].z > 50.0 ? 1.0 : exp(-lat * lat / (spots[i].z * spots[i].z)));
		float z = max(spots[i].w, c * 1.7);
		if (c < 0.002 || s > z) continue;
		float a = c * clamp(1.0 - s / z, 0.0, 1.0);
		p += hn * (c + max(s, 0.0) * (z - c) / z - max(s, 0.0));
		float ph = s * 13.0 + w1 * 6.0;
		float ridge = 1.0 - 2.0 * abs(fract(ph / 6.2832) - 0.5) * 2.0;
		p.y += a * (ridge * 0.34 + smoothstep(0.35, 0.9, o.y) * 0.5 * w1);
		p += t * a * (w1 - 0.5) * 0.7;
		float sl = fract(ph / 6.2832) < 0.5 ? 1.0 : -1.0;
		nn = normalize(nn + (hn * sl * 1.5 + t * (w1 - 0.5) * 2.2) * min(1.0, a * 3.2));
	}
	float top = pressed * smoothstep(0.7, 1.15, o.y);
	p.y -= top * (0.6 + 0.8 * w1);
	nn = normalize(nn + vec3(w1 - 0.5, 0.0, 0.5 - w1) * min(1.0, top * 7.0));
	p.y = max(p.y, 0.03);
	return p;
}
"""

## Its own paint, made to bend, and the ink line round it.
static func shaders(from: ShaderMaterial) -> Array:
	var a := from.duplicate() as ShaderMaterial
	var b := ShaderMaterial.new()
	if codes.has(from.shader):
		a.shader = codes[from.shader]
		b.shader = codes["line"]
		return [a, b]
	var code := from.shader.code.replace("\r", "")
	code = code.replace("void vertex() {", BEND + "varying float inner;\nvoid vertex() {")
	var i := code.find("void vertex() {")
	var e := code.find("\n}", i)
	code = code.substr(0, e) + "\n	vec3 nb = NORMAL;\n	vec3 b = bent(VERTEX + part_at, nb);\n	VERTEX = b - part_at;\n	NORMAL = nb;\n	on = NORMAL;\n	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);\n	inner = dot(wn, vec3(0.0, 0.866, 0.5));" + code.substr(e)
	var f := code.rfind("}")
	code = code.substr(0, f) + "	if (k == 1 && crush > 0.4) { float n1 = abs(bn(obj * vec3(9.0, 5.0, 9.0)) - 0.5); float n2 = abs(bn(obj * vec3(17.0, 9.0, 15.0) + 31.0) - 0.5); float cr = max(1.0 - smoothstep(0.012, 0.03, n1), 0.7 * (1.0 - smoothstep(0.012, 0.035, n2))); ALBEDO = mix(ALBEDO, vec3(0.86, 0.92, 0.95), cr * smoothstep(0.4, 0.6, crush) * 0.85); }\n	if (inner < -0.12) { ALBEDO = mix(vec3(0.13, 0.13, 0.16), ALBEDO, 0.12); }\n}\n"
	a.shader = Shader.new()
	a.shader.code = code
	b.shader = Shader.new()
	b.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_front;\nuniform vec3 part_at = vec3(0.0);\n" + BEND + "void vertex() { vec3 nb = vec3(0.0, 1.0, 0.0); VERTEX = bent(VERTEX + part_at, nb) - part_at; }\nvoid fragment() { ALBEDO = vec3(0.11, 0.11, 0.14); }\n"
	codes[from.shader] = a.shader  # (each paint's: with only the last one's kept, the one before was built again on the road)
	codes["line"] = b.shader
	return [a, b]
