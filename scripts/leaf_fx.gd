extends "res://scripts/fx_thread.gd"
## The Inazuma's own trail: maple leaves. The sliding rears blow them up off the road in gusts; each is thrown back,
## turns over and over as it comes down, settles flat on the page, lies there a moment and fades. The leaves are one
## picture (art/ink/leaves.png, made by tools/leaf_texture.py) and they and their shadows are one draw.

const COLS := [Color(0.82, 0.2, 0.19), Color(0.93, 0.4, 0.2), Color(0.97, 0.71, 0.27), Color(0.66, 0.13, 0.19)]
const MIX := [0, 0, 0, 1, 1, 1, 2, 2, 3]  # how often each colour comes
const SHADOW := Color(0.12, 0.1, 0.14, 0.26)
const FULL := 47.0 / 64.0  # how much of its cell a leaf fills
const MAX_LEAVES := 110

var g: Node  # the drive (how the camera is turned: up is up the screen)
var tex: Texture2D = preload("res://art/ink/leaves.png")
var leaves: Array = []  # {p, v, h, vh, born, life, r, turn, spin, flip, roll, kind, col, down}
var idx := PackedInt32Array()  # (two triangles a quad: kept, and only ever made longer)
var now := 0.0
var lacc := 0.0
var density := 1.0  # the graphics setting: half on Low
var cars := []  # in a race: all of them (wash.gd),
var mine := 0  # and which is its own
var rng := RandomNumberGenerator.new()


## Called every frame while it drives: the rears' contact points, how fast and how sideways.
func emit(delta: float, vdir: float, speed: float, slip: float, top: float, rears: Array) -> void:
	join()
	var go := clampf(speed / maxf(1.0, top * 0.45), 0.0, 1.0)
	var drift := clampf((slip - 0.15) / 0.45, 0.0, 1.0) * go
	if drift <= 0.0:
		return
	var gust := 0.6 + 1.2 * maxf(0.0, sin(now * 9.0) * 0.6 + sin(now * 5.3 + 1.0) * 0.6)  # (in gusts, not a steady stream)
	lacc += delta * density * drift * gust * 52.0
	while lacc >= 1.0:
		lacc -= 1.0
		if leaves.size() >= MAX_LEAVES:
			lacc = 0.0
			break
		var away := Vector2.from_angle(vdir + PI + rng.randf_range(-1.1, 1.1))
		leaves.append({"p": (rears[rng.randi() % rears.size()] as Vector2) + away * rng.randf_range(0.0, 6.0), "v": away * rng.randf_range(30.0, 150.0),
			"h": 0.0, "vh": rng.randf_range(45.0, 115.0), "born": now, "life": rng.randf_range(2.0, 3.2), "r": rng.randf_range(5.5, 9.5),
			"turn": rng.randf() * TAU, "spin": rng.randf_range(-5.0, 5.0), "flip": rng.randf() * TAU, "roll": rng.randf_range(6.0, 12.0),
			"kind": rng.randi() % 4, "col": COLS[MIX[rng.randi() % MIX.size()]], "down": false})


func step(delta: float) -> void:
	join()
	now += delta
	if leaves.is_empty():
		catch_up()  # (they all went at once, and that wasn't ready to be drawn)
		return
	_look(cars, mine)
	rot_ = g.cam_rot
	_go(_work.bind(delta), leaves.size() > 12)
	queue_redraw()  # (once more after the last one goes, so it's wiped)


func _draw() -> void:
	_put(tex)


func _work(delta: float) -> void:
	var air := exp(-delta * 2.6)
	var ground := exp(-delta * 9.0)
	var near := near_
	var i := leaves.size() - 1
	while i >= 0:
		var l: Dictionary = leaves[i]
		if now - float(l["born"]) >= float(l["life"]):
			leaves.remove_at(i)  # (in order: the newest stay on top)
			i -= 1
			continue
		l["p"] += l["v"] * delta
		for c: Wash.Car in near:
			var lp: Vector2 = l["p"]
			if c.v <= 60.0 or (lp.x - c.cx) * (lp.x - c.cx) + (lp.y - c.cy) * (lp.y - c.cy) > c.reach2:
				continue  # (too slow to stir it, or clearly too far to touch it)
			var way := c.part(lp, 4.0)
			if way != Vector2.ZERO:  # (a car comes through: blown aside, and up off the road again)
				var k := c.firm(delta)
				l["p"] += way * k
				l["v"] += (way * 5.0 + c.t * c.v * 0.2) * k
				if l["down"]:
					l["down"] = false
					l["vh"] = rng.randf_range(0.12, 0.3) * c.v
		if l["down"]:
			l["v"] *= ground
			l["flip"] = lerpf(0.0, l["flip"], ground)  # (lays itself flat)
		else:
			l["v"] = l["v"] * air + (l["v"] as Vector2).orthogonal() * sin(l["flip"]) * delta * 1.6  # (sways as it turns over)
			l["vh"] = maxf(l["vh"] - 230.0 * delta, -34.0)  # (it floats down: the air holds it)
			l["h"] += l["vh"] * delta
			l["turn"] += l["spin"] * delta
			l["flip"] += l["roll"] * delta
			if l["h"] <= 0.0 and l["vh"] < 0.0:
				l["h"] = 0.0
				l["down"] = true
				l["flip"] = wrapf(l["flip"], -PI, PI)
				if absf(l["flip"]) > PI * 0.5:  # (lands on the side that's nearer the ground)
					l["flip"] -= signf(l["flip"]) * PI
		i -= 1
	_make()


func _make() -> void:
	made_ = []
	var n := leaves.size()
	if n == 0:
		box_ = Rect2()
		return
	box_ = Rect2(leaves[-1]["p"], Vector2.ONE)
	for k in range(0, n, 6):
		box_ = box_.expand(leaves[k]["p"])
	var up := Vector2.UP.rotated(rot_)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	pts.resize(n * 8)
	cols.resize(n * 8)
	uvs.resize(n * 8)
	for k in n:
		var l: Dictionary = leaves[k]
		var t := (now - float(l["born"])) / float(l["life"])
		var fade := 1.0 - smoothstep(0.78, 1.0, t)
		var h: float = l["h"]
		var size := float(l["r"]) / FULL * minf(1.0, 0.45 + t * 12.0) * (1.0 + h * 0.006)
		var face := cos(l["flip"])
		var x := Vector2.from_angle(l["turn"]) * size
		var y := x.orthogonal() * (signf(face) * maxf(absf(face), 0.16))
		var col: Color = l["col"]
		if face < 0.0:
			col = col.lightened(0.28)  # (its back is paler)
		col.a = fade
		var dark := Color(SHADOW, SHADOW.a * fade * (1.0 - minf(0.6, h * 0.012)))
		var at: Vector2 = l["p"]
		var u := float(l["kind"]) * 0.25
		for pass_i in 2:  # all the shadows first, then the leaves
			var o := (k + pass_i * n) * 4
			var c: Vector2 = at + up * h if pass_i == 1 else at - up * (1.2 + h * 0.12)
			pts[o] = c - x - y
			pts[o + 1] = c + x - y
			pts[o + 2] = c + x + y
			pts[o + 3] = c - x + y
			uvs[o] = Vector2(u, 0.0)
			uvs[o + 1] = Vector2(u + 0.25, 0.0)
			uvs[o + 2] = Vector2(u + 0.25, 1.0)
			uvs[o + 3] = Vector2(u, 1.0)
			for q in 4:
				cols[o + q] = col if pass_i == 1 else dark
	while idx.size() < n * 12:
		var q := idx.size() / 6 * 4
		idx.append_array(PackedInt32Array([q, q + 1, q + 2, q, q + 2, q + 3]))
	made_ = [idx.slice(0, n * 12), pts, cols, uvs]
