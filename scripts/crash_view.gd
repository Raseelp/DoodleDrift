extends Node
## The crash that ends a run in the rush and in a police chase (docs/phase-5-plan.md part 2; drawings: phase5-breaking-car, approved
## 2026-12-24): over the line the car goes on, and breaks on what really stands there, or digs into the ground. Its picture becomes the
## car's own 3D model at that moment (crash_kit.gd), which breaks as the blow has it (crash_break.gd) while time runs slow and the camera
## moves in. pause_note.gd goes by it for how long that takes; the page after it shows the car as it lies.

const Kit = preload("res://scripts/crash_kit.gd")
const Break = preload("res://scripts/crash_break.gd")
const Looks = preload("res://scripts/looks.gd")
const Graphics = preload("res://scripts/graphics.gd")
const DrawNode = preload("res://scripts/draw_node.gd")
const TILT := 30.0  # degrees off overhead, as its pictures (car_bake.gd)
const SECS := 2.2  # s the breaking is watched,
const AT_MOST := 3.8  # or until it has all but come to rest
const SLOW := [0.16, 0.8]  # how fast time runs: as it hits, and later
const SLOW_TO := [0.3, 0.9]  # (that long after)
const PUSH := 4.6  # the camera moves in so many times,
const PUSH_IN := 0.55  # within s
const LOOKS := 160.0  # px ahead something it hits before it can dig in is looked for,
const ROUND := 26.0  # m round it what stands there is known to it,
const DIGS := [42.0, 80.0]  # and px it goes before it digs in where there is nothing
const LEAST := 7.0  # m/s: a car that is nearly standing still breaks nothing (hardly felt from 15 on)
const TREE := 30.0  # px high: from here a tree stops it (a smaller one goes over)
const MOST := 1100  # px of the picture

var g: Node  # rush.gd
var kit: Kit
var body: Break
var vp: SubViewport
var eye: Camera3D
var page_vp: SubViewport  # the picture on the page is one of its own: with one for both, the car in the street was pulled out of shape as the page came
var page_eye: Camera3D
var shape: Node3D
var pic: Node2D
static var busy := {}  # {kit, job}: being cut on another thread (a run that is left meanwhile doesn't wait for it: the next one does)
var path := ""
var step_at := ""  # loading, cutting, building, ready
var on := false  # it is crashing
var broken := false  # and has hit
var since := 0.0  # s since it hit, by the clock on the wall
var on_t := 0.0  # and since it left the road
var px := 17.0  # px of the road to a metre
var zero := Vector2.ZERO  # the place that the metres are counted from
var spin := 0.0  # rad/s it turned at last
var was_heading := 0.0
var z0 := 1.0
var at0 := Vector2.ZERO
var eye0 := 1.0
var off0 := Vector2.ZERO
var look_at := Vector2.ZERO
var hits := 0  # hard blows seen,
var hit_since := 9.0  # s since the last,
var hit_k := 0.0  # and how hard it was, 0 .. 1
var ends := AT_MOST
var skipped := false
var drawn := 1.0  # px of the picture to one of the road
var page_px := Vector2i.ZERO
var sized := false  # the street's picture has its size (_size)
var warm: Node3D  # what is drawn unseen for its shaders (_warm)


func setup(game: Node) -> void:
	g = game
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	vp.size = Vector2i(64, 64)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	eye = Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(eye)
	eye.current = true
	shape = Node3D.new()
	vp.add_child(shape)
	page_vp = SubViewport.new()
	page_vp.transparent_bg = true
	page_vp.msaa_3d = Viewport.MSAA_2X
	page_vp.handle_input_locally = false
	page_vp.gui_disable_input = true
	page_vp.size = Vector2i(64, 64)
	page_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	page_vp.world_3d = vp.find_world_3d()  # (its own: `world_3d` is empty for one of those, and the page showed no car)
	add_child(page_vp)
	page_eye = Camera3D.new()
	page_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	page_vp.add_child(page_eye)
	page_eye.current = true
	pic = DrawNode.new()
	pic.draw_fn = _draw
	pic.visible = false
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	pic.material = m
	g.top.add_child(pic)
	path = "res://cars/models/%s.scn" % g.car_id
	ResourceLoader.load_threaded_request(path)
	step_at = "loading"
	_warm()


static var warmed := {}  # the paints whose shaders are built


## The shaders of the breaking, built in the first frame, under the cover: a small triangle in each, drawn unseen. (Built once the car was
## cut, the opening stood still for it; the glass's, at the first blow.)
func _warm() -> void:
	var look := Looks.on(g._load(), g.car_id)
	var of: Shader = load("res://cars/ink_car.gdshader") if Looks.plain(look) or Looks.shader() == null else Looks.shader()
	if warmed.has(of):
		return
	warmed[of] = true
	var from := ShaderMaterial.new()
	from.shader = of
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [Vector3(-0.6, 0, -0.5), Vector3(0.7, 0, -0.2), Vector3(0, 0, 0.7)]:
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(q)
	var tri := st.commit()
	warm = Node3D.new()
	for m: ShaderMaterial in Kit.shaders(from):
		var mi := MeshInstance3D.new()
		mi.mesh = tri
		mi.material_override = m
		warm.add_child(mi)
	var glass := MultiMeshInstance3D.new()
	glass.multimesh = MultiMesh.new()
	glass.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	glass.multimesh.use_colors = true
	glass.multimesh.mesh = Break.bit()
	glass.multimesh.instance_count = 1
	glass.multimesh.set_instance_transform(0, Transform3D())
	glass.multimesh.set_instance_color(0, Color.WHITE)
	warm.add_child(glass)
	shape.add_child(warm)
	eye.size = 8.0
	_look(eye, Vector3.ZERO)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## The car taken apart before it is needed, a piece of the work at a time.
func _process(_d: float) -> void:
	if not busy.is_empty() and WorkerThreadPool.is_task_completed(busy["job"]):
		WorkerThreadPool.wait_for_task_completion(busy["job"])
		busy = {}
	match step_at:
		"loading":
			if not busy.is_empty():
				return
			var how := ResourceLoader.load_threaded_get_status(path)
			if how == ResourceLoader.THREAD_LOAD_FAILED or how == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				step_at = "none"
			if how != ResourceLoader.THREAD_LOAD_LOADED:
				return
			var model := (ResourceLoader.load_threaded_get(path) as PackedScene).instantiate() as Node3D
			kit = Kit.new()
			kit.read(g.car_id, model, Looks.on(g._load(), g.car_id))
			model.free()
			if not kit.from.is_empty():
				busy = {"kit": kit, "job": WorkerThreadPool.add_task(kit.cut, false, "crash_kit")}
			step_at = "cutting"
		"cutting":
			if busy.is_empty():
				kit.build()
				shape.add_child(kit.root)
				step_at = "building"
		"building":
			if not kit.build_one():
				if warm != null:
					warm.queue_free()
					warm = null
				px = float(g.car_px) * g.car_scale * kit.fill / (kit.hi.x - kit.lo.x)
				shape.position.y = -kit.lo.y
				eye.size = 8.0
				_look(eye, Vector3.ZERO)
				vp.render_target_update_mode = SubViewport.UPDATE_ONCE  # (once unseen: its shaders are built now)
				step_at = "ready"


## Each frame of the drive: how fast it turns.
func note(delta: float) -> void:
	if delta > 0.0:
		spin = clampf(wrapf(g.heading - was_heading, -PI, PI) / delta, -2.5, 2.5)
	was_heading = g.heading


func ready_now() -> bool:
	return step_at == "ready"


# ---------------------------------------------------------------- the road's places and the metres of the breaking

func _m(p: Vector2) -> Vector3:
	var q: Vector2 = (p - zero).rotated(-g.YAW) / px
	return Vector3(q.x, 0.0, q.y)


func _dir(v: Vector2) -> Vector3:
	var q: Vector2 = v.rotated(-g.YAW)
	return Vector3(q.x, 0.0, q.y)


func _p(v: Vector3) -> Vector2:
	return zero + (Vector2(v.x, v.z) * px).rotated(g.YAW)


## Where the car's middle is over the ground (the model's own zero isn't it).
func _mid() -> Vector3:
	var m := body.out(kit.middle() + Vector3(0, Break.HIGH, 0))
	return Vector3(m.x, 0.0, m.z)


## Over the line.
func begin() -> void:
	on = true
	on_t = 0.0
	since = 0.0
	zero = g.pos
	z0 = g.cam.zoom.x * g.depth.spread.x
	at0 = g.cam.position
	eye0 = g.depth.eye_d
	off0 = g.cam.offset * g.cam.zoom.x
	look_at = at0
	body = Break.new()
	body.kit = kit
	body.rng.randomize()
	hits = 0
	hit_since = 9.0
	ends = AT_MOST
	body.vel = _dir(Vector2.from_angle(g.vdir)) * Vector2(g.speed / px, LEAST).length()
	body.begin(g.YAW - g.heading, -spin)
	body.pos = Vector3(0, Break.HIGH, 0)
	body.pos -= _mid()
	body.soft_at = g.rng.randf_range(DIGS[0], DIGS[1]) / px
	_ahead()
	sized = false
	page_px = Vector2i.ZERO
	page_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Its picture gets its size in the frame after (some ms, and the one before has the saving and the page), not as it hits.
func _size() -> void:
	sized = true
	var win := _across()
	var wide := mini(MOST, mini(win.x, int(win.y * 0.7)))
	vp.size = Vector2i(wide, mini(win.y, int(wide * 1.5)))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## Everything round it that would stop a car, put up for its body. What it hits before it could dig in comes first.
func _ahead() -> void:
	var way := Vector2.from_angle(g.vdir)
	var side: Node = g.roadside
	side._car_at()
	var edge := _no_ground()
	if edge == 0.0:  # (the sea, a drop: what stands at the edge stops it)
		var i: int = g.progress_i
		var out: Vector2 = Vector2.from_angle(g._dir_at(i) + PI * 0.5)
		out *= signf((g.pos - g.road[i]).dot(out))
		var most := -INF
		for q: Vector2 in side.car:
			most = maxf(most, (q - g.pos).dot(out))
		_edge(out, g.pos + out * (most + 5.0))
		body.soft_at = INF
		return
	if edge < INF:
		_edge(way, g.pos + way * edge)
	var car: PackedVector2Array = side.car
	for it: Dictionary in side._around(g.pos + way * ROUND * 0.4 * px, ROUND * px):
		var tree: bool = it.get("tree", false) and float(it["h"]) >= TREE
		if not it["solid"] and not tree:
			continue
		var foot: PackedVector2Array = it["foot"]
		var box: Rect2 = it["box"]
		if tree or maxf(box.size.x, box.size.y) < 1.2 * px:
			var c := _m(box.get_center())
			body.stands(PackedVector2Array([Vector2(c.x, c.z)]), 6.0 if tree else float(it["h"]) / px, clampf(minf(box.size.x, box.size.y) * 0.5 / px, 0.14, 0.7))
		else:
			_put(foot, maxf(0.5, float(it["h"]) / px))
		if body.soft_at == INF:
			continue
		for far in range(0, int(LOOKS), 8):
			var now := PackedVector2Array()
			for q in car:
				now.append(q + way * far)
			if side.apart(now, foot) != Vector2.ZERO:
				body.soft_at = maxf(body.soft_at, far / px + 1.5)
				break


func _put(foot: PackedVector2Array, h: float) -> void:
	var to := PackedVector2Array()
	for q in foot:
		var c := _m(q)
		to.append(Vector2(c.x, c.z))
	body.stands(to, h)


## Here the ground ends: nothing gets past it.
func _edge(out: Vector2, at: Vector2) -> void:
	var t := out.orthogonal() * 60.0 * px
	_put(PackedVector2Array([at - t, at + t, at + t + out * 8.0 * px, at - t + out * 8.0 * px]), 9.0)


## px ahead the ground ends (the big bridge, the dam, a river's gorge): 0 right here, INF nowhere near.
func _no_ground() -> float:
	if not g.on_upper.is_empty():
		return 0.0
	var here: float = g.depth.height_at(g.pos)
	var far := 0.0
	while far <= ROUND * px:
		var p: Vector2 = g.pos + Vector2.from_angle(g.vdir) * far
		if g.wonders.wet(p) or g.depth.height_at(p) < here - 40.0:
			return 0.0 if far <= 105.0 else far - 50.0
		far += 35.0
	return INF


## A frame of it (delta: the game's own, slowed).
func step(delta: float) -> void:
	if not sized:
		_size()
	var real := delta / maxf(Engine.time_scale, 0.01)
	on_t += real
	if on_t > 1.5 and not broken:  # (it went past what it was to hit)
		body.soft_at = 0.0
	_go(delta)
	hit_since += real
	if body.hit_t >= 0.0:
		if body.hard > hits:
			_struck()
		since += real
		if ends == AT_MOST and since > SECS - FADE and (since > AT_MOST - FADE or body.vel.length() < 1.2 and body.w.length() < 0.8):
			ends = since + FADE
		if g.night != null and (body.front or body.hardest > 11.0 or body.roof > 0.05):  # (its lamps go out)
			g.night.mine_out = 0.0 if since < 0.2 and int(since * 24.0) % 2 == 0 else 1.0
	g.pos = _p(_mid())
	if absf(body.rot.x.y) < 0.9:
		g.heading = g.YAW - atan2(-body.rot.x.z, body.rot.x.x)
	g.speed = Vector2(body.vel.x, body.vel.z).length() * px
	_light_things()


const FADE := 0.8  # s the colour takes to go


func _go(left: float) -> void:
	var long := left
	while left > 0.0:
		var hit := body.hit_t >= 0.0 and body.t - body.last_t < 0.15
		var d := minf(left, 1.0 / 480.0 if hit else 1.0 / 240.0)
		var before := body.hit_t < 0.0
		body.step(d)
		left -= d
		if before and body.hit_t >= 0.0:
			return  # (from here on time runs slow)
	body.scatter(long)


## A hard blow: the first, or one more as it goes on.
func _struck() -> void:
	hits = body.hard
	hit_since = 0.0
	hit_k = smoothstep(2.0, 16.0, body.last_hard)
	if hits > 1:
		g._play("crash", lerpf(-16.0, -5.0, hit_k), 1.15)
		Game.vibrate(int(lerpf(15.0, 50.0, hit_k)))
		return
	broken = true
	g._play("crash", lerpf(-9.0, 0.0, hit_k))
	g.crowd_ooh(g.pos)
	Game.vibrate(int(lerpf(35.0, 90.0, hit_k)))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## Cones, signs and small trees go over as they do under a car that drives.
func _light_things() -> void:
	if not g.on_upper.is_empty() or g.speed < 30.0:
		return
	var side: Node = g.roadside
	side._car_at()
	for it: Dictionary in side._around(g.pos, 60.0):
		if not it["solid"] and not (it.get("tree", false) and float(it["h"]) >= TREE) and side.apart(side.car, it["foot"]) != Vector2.ZERO:
			side._send(it)


## How fast time runs now, for how long it is watched (pause_note.gd), and how grey the picture is.
func time_now() -> float:
	return lerpf(SLOW[0], SLOW[1], smoothstep(SLOW_TO[0], SLOW_TO[1], since)) if broken else 1.0


func over() -> bool:
	return skipped or since >= ends


func grey() -> float:
	return smoothstep(ends - FADE, ends, since)


## A new tap: enough of it.
func skip() -> void:
	skipped = skipped or since > 0.35


# ---------------------------------------------------------------- how it is seen

func camera(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	var u := smoothstep(0.0, 1.0, clampf(since / PUSH_IN, 0.0, 1.0))
	var z := exp(lerpf(log(z0), log(g._drive_zoom() * PUSH), u))
	look_at = look_at.lerp(g.pos, 1.0 - exp(-real * lerpf(1.5, 9.0, u)))
	g.cam_rot = 0.0
	g._aim(look_at, z, 1.0, 0.0, g.PITCH, eye0 * z / g.view.y)  # (magnified, not nearer: the houses would tower over it)
	var shake := Vector2.ZERO
	if broken and hit_since < 0.3:
		shake = Vector2(sin(hit_since * 91.0), sin(hit_since * 77.0 + 1.0)) * 13.0 * hit_k * (1.0 - hit_since / 0.3)
	g.cam.offset = (off0 * (1.0 - u) + shake) / g.cam.zoom.x


## The pixels the street is drawn with (graphics.gd): its picture there needs no more.
func _across() -> Vector2i:
	return Vector2i(g.view) if Graphics.it != null and Graphics.it.low else Lino.window()


## After the camera has moved (rush.gd).
func place() -> void:
	pic.visible = broken
	g.car_fade = 0.0 if broken else 1.0
	if not broken:
		return
	body.show()
	var real: float = float(_across().x) / g.view.x
	var z: float = g.cam.zoom.x * g.depth.spread.x
	eye.size = vp.size.y / (px * z * real)
	_look(eye, _mid())
	pic.position = g.depth.seen(g.pos, g._ground(g.pos))
	pic.scale = Vector2.ONE / (g.cam.zoom * real)
	drawn = z * real
	pic.queue_redraw()


func _look(from: Camera3D, at: Vector3) -> void:
	var a := deg_to_rad(TILT)
	from.position = at + Vector3(0, cos(a), sin(a)) * 30.0
	from.look_at(at, Vector3.UP)


func _draw(n: Node2D) -> void:
	var t := vp.get_texture()
	var s := Vector2(vp.size)
	var up := maxf(0.0, body.pos.y - Break.HIGH) if body != null else 0.0  # (its shadow stays on the ground)
	n.draw_texture_rect(t, Rect2(-s * 0.5 + (Vector2(-6, 8) + Vector2(-0.3, 0.8) * px * up) * drawn, s), false, Color(0.1, 0.08, 0.05, 0.28))
	n.draw_texture_rect(t, Rect2(-s * 0.5, s), false)


# ---------------------------------------------------------------- on the page

## The car as it lies, for the end's page: `at` px big, `wide` m of it across. It comes to rest there.
func on_page(at: Vector2i, wide: float, dt: float) -> Texture2D:
	if not broken:
		return null
	var most := maxi(at.x, at.y)
	if most > MOST:
		at = Vector2i(at * (float(MOST) / most))
	if page_px != at:
		page_px = at
		page_vp.size = at
		page_eye.size = wide * at.y / at.x
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # (the one in the street stays as it was)
	elif body.rests():
		page_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return page_vp.get_texture()
	_go(minf(dt, 0.05) * SLOW[1])
	body.show()
	_look(page_eye, _mid() + Vector3(0, 0.3, 0))
	page_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return page_vp.get_texture()


## Another page covers it.
func sleep() -> void:
	page_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Whole again ("continue", a test switch).
func whole() -> void:
	on = false
	broken = false
	skipped = false
	g.car_fade = 1.0
	if g.night != null:
		g.night.mine_out = 0.0
	pic.visible = false
	kit.root.queue_free()
	if body.glass_node != null:
		body.glass_node.queue_free()
	kit.parts.clear()
	kit.build()
	while kit.build_one():
		pass
	shape.add_child(kit.root)
	page_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
