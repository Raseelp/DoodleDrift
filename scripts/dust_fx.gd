extends "res://scripts/fx_thread.gd"
## The Tsuki's own trail: moon dust. Fine grains of gold, violet and indigo puff out behind the sliding rears and
## hang there, thinning out, with small stars opening and closing among them. Where each grain is now is worked out
## from where it started (nothing is kept up every frame), and they all go in one draw, from one picture
## (art/ink/dust.png, made by tools/dust_texture.py).

const GRAINS := [Color(0.53, 0.48, 0.79), Color(0.22, 0.23, 0.46), Color(0.95, 0.72, 0.27), Color(0.83, 0.63, 0.25)]
const STARS := [Color(1.0, 0.9, 0.6), Color(1.0, 0.9, 0.6), Color(0.72, 0.67, 0.95)]
const MAX_GRAINS := 300
const DRAG := 3.4

var g: Node  # the drive (how the camera is turned: up is up the screen)
var tex: Texture2D = preload("res://art/ink/dust.png")
var grains: Array = []  # [from, throw, born, life, size, cell, colour, rise, phase]
var idx := PackedInt32Array()  # (two triangles a quad: kept, and only ever made longer)
var now := 0.0
var dacc := 0.0
var count := 0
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
	var puff := 0.55 + 0.9 * maxf(0.0, sin(now * 11.0))  # (in puffs, not a steady stream)
	dacc += delta * density * drift * puff * 255.0
	var back := Vector2.from_angle(vdir + PI)
	while dacc >= 1.0:
		dacc -= 1.0
		if grains.size() >= MAX_GRAINS:
			dacc = 0.0
			break
		count += 1
		var at: Vector2 = (rears[count % rears.size()] as Vector2) + back * rng.randf() * speed * delta
		var away := back.rotated(rng.randfn(0.0, 0.75))
		if count % 10 == 0:
			grains.append([at, away * rng.randf_range(25.0, 95.0), now, rng.randf_range(1.2, 2.1), rng.randf_range(10.0, 17.0), 2 + rng.randi() % 2, STARS[rng.randi() % STARS.size()], rng.randf_range(4.0, 12.0), rng.randf() * TAU])
		else:
			var fine := rng.randf()
			grains.append([at, away * rng.randf_range(15.0, 120.0), now, rng.randf_range(0.8, 1.9), lerpf(1.9, 5.3, fine * fine), rng.randi() % 2, GRAINS[rng.randi() % GRAINS.size()], rng.randf_range(0.0, 9.0), 0.0])


func step(delta: float) -> void:
	join()
	now += delta
	if grains.is_empty():
		catch_up()  # (they all went at once, and that wasn't ready to be drawn)
		return
	_look(cars, mine)
	if own_ != null and mine == 0:
		own_.set_to(g.pos, g.heading, g.vdir, g.speed)  # (your own car: where it is by now)
	rot_ = g.cam_rot
	_go(_work.bind(delta), grains.size() > 20)
	queue_redraw()  # (once more after the last one goes, so it's wiped)


func _draw() -> void:
	_put(tex)


func _work(delta: float) -> void:
	for i in range(grains.size() - 1, -1, -1):
		if now - float(grains[i][2]) >= float(grains[i][3]):
			grains[i] = grains[-1]
			grains.pop_back()
	if not near_.is_empty() and not grains.is_empty():
		_part(delta)
	_make()


## Where a grain is (but for how far it has risen).
func _at(d: Array) -> Vector2:
	return (d[0] as Vector2) + (d[1] as Vector2) * ((1.0 - exp(-DRAG * (now - float(d[2])))) / DRAG)


## It makes way for the cars that come through it.
func _part(delta: float) -> void:
	for c: Wash.Car in near_:
		var k := c.firm(delta)
		for d: Array in grains:
			var at := _at(d)
			if (at.x - c.cx) * (at.x - c.cx) + (at.y - c.cy) * (at.y - c.cy) > c.reach2:
				continue  # (clearly too far to be touched)
			var way := c.part(at, 5.0)
			if way != Vector2.ZERO:
				d[0] += way * k + c.t * c.v * 0.1 * k * delta


func _make() -> void:
	made_ = []
	var n := grains.size()
	if n == 0:
		box_ = Rect2()
		return
	box_ = Rect2(_at(grains[0]), Vector2.ONE)
	for k in range(0, n, 12):
		box_ = box_.expand(_at(grains[k]))
	var own := own_  # (drawn over the cars then: none of it over its own)
	var up := Vector2.UP.rotated(rot_)
	var side := Vector2.RIGHT.rotated(rot_)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	pts.resize(n * 4)
	cols.resize(n * 4)
	uvs.resize(n * 4)
	for k in n:
		var d: Array = grains[k]
		var age: float = now - float(d[2])
		var t := age / float(d[3])
		var at: Vector2 = (d[0] as Vector2) + (d[1] as Vector2) * ((1.0 - exp(-DRAG * age)) / DRAG) + up * (float(d[7]) * age)
		var s: float = d[4]
		var col: Color = d[6]
		var cell: int = d[5]
		if cell >= 2:
			s *= sin(PI * minf(1.0, t * 1.02)) * (0.7 + 0.3 * sin(float(d[8]) + age * 13.0))  # (opens, twinkles, closes)
		else:
			s *= 1.15 * (1.0 - 0.5 * t)
			col.a = 0.92 * (1.0 - smoothstep(0.5, 1.0, t))
		if own != null:
			s *= smoothstep(-2.0, 8.0, own.gap(at))
		var x := side * s
		var y := up * s
		var o := k * 4
		pts[o] = at - x + y
		pts[o + 1] = at + x + y
		pts[o + 2] = at + x - y
		pts[o + 3] = at - x - y
		var u := cell * 0.25
		uvs[o] = Vector2(u, 0.0)
		uvs[o + 1] = Vector2(u + 0.25, 0.0)
		uvs[o + 2] = Vector2(u + 0.25, 1.0)
		uvs[o + 3] = Vector2(u, 1.0)
		for q in 4:
			cols[o + q] = col
	while idx.size() < n * 6:
		var q := idx.size() / 6 * 4
		idx.append_array(PackedInt32Array([q, q + 1, q + 2, q, q + 2, q + 3]))
	made_ = [idx.slice(0, n * 6), pts, cols, uvs]
