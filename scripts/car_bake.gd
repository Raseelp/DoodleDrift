extends Node
## Draws the pictures of a car in the look you gave it (looks.gd), from its 3D model, a part a frame: the sheet of its 64 turns
## that the road shows (as tools/render_cars.gd drew the ones in the game), and the one from the side that the pages show.
## Kept for as long as the game runs, for the car you drive only.

const Looks = preload("res://scripts/looks.gd")
const PX := 192  # a turn's cell in the sheet
const TILT := 30.0  # degrees off overhead
const SIDE := Vector2i(650, 399)
const TOP_TURN := 48  # the turn of the small picture from above (art/ui/top): its nose up
const FILM := Vector2(620, 649)  # a frame of the garage's film (art/ui/roll)
## Where a car's own picture from the side (art/ui/cars) lies against its film's last frame: how much bigger, and where the
## frame's middle falls in it (worked out from the pictures).
const SIDE_AT := {"datsun": Vector3(1.1498, 347.3, 159.3), "pickup": Vector3(1.1504, 347.2, 155.0), "evo": Vector3(1.1511, 345.3, 148.6), "s14": Vector3(1.1507, 323.8, 188.9), "r34": Vector3(1.1474, 336.4, 166.1),
	"mustang": Vector3(1.1502, 310.6, 177.1), "buggy": Vector3(1.1508, 347.4, 137.3), "polestar": Vector3(1.1473, 311.4, 183.0), "shelby": Vector3(1.1503, 331.4, 146.8)}

static var key := ""  # what the pictures show (Looks.key; "": none are made)
static var car_id := ""
static var sheet: Texture2D
static var side: Texture2D
static var top: Texture2D  # small, from above
static var soon := {}  # car -> a picture from the side that stands in until its own is made (pause_note.gd)
static var busy: Node  # the one at work
static var jobs: Array = []  # its work on other threads (WorkerThreadPool), until it is known to be done

var id := ""
var look := {}
var want := ""


## The pictures of this car in the look the save says, made if they aren't there yet. `then` is called once they are (at once if they
## are, or if the car is as it was: sheet_of and side_of give nothing then).
static func ask(tree: SceneTree, cfg: ConfigFile, car: String, then := Callable()) -> void:
	var how := Looks.on(cfg, car)
	var k := "" if Looks.plain(how) else Looks.key(car, how)
	soon.clear()
	if is_instance_valid(busy):
		if busy.want == k and k != "":
			if then.is_valid():
				busy.finished.connect(then)
			return
		for m: MeshInstance3D in busy.find_children("*", "MeshInstance3D", true, false):
			m.set_surface_override_material(0, null)  # (freed with it on, one not drawn yet asked for a paint that was gone)
		busy.free()  # (another look was chosen meanwhile)
	if k == key:
		if then.is_valid():
			then.call()
		return
	key = ""
	car_id = ""
	sheet = null
	side = null
	top = null
	if k == "":
		if then.is_valid():
			then.call()
		return
	var one: Node = load("res://scripts/car_bake.gd").new()
	one.id = car
	one.look = how
	one.want = k
	busy = one
	if then.is_valid():
		one.finished.connect(then)
	tree.root.add_child.call_deferred(one)


static func sheet_of(car: String) -> Texture2D:
	return sheet if car == car_id else null


static func side_of(car: String) -> Texture2D:
	return side if car == car_id else soon.get(car)


static func top_of(car: String) -> Texture2D:
	return top if car == car_id else null


signal finished


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make()


func _make() -> void:
	var path := "res://cars/models/%s.scn" % id
	ResourceLoader.load_threaded_request(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var model := ResourceLoader.load_threaded_get(path) as PackedScene
	if model == null:
		queue_free()
		return
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(PX * 2 * 8, PX * 2)  # (a row of eight turns at a time, at twice the size)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var row: Array = []
	var box := AABB()
	for i in 8:
		var pivot := Node3D.new()
		vp.add_child(pivot)
		var c := model.instantiate() as Node3D
		pivot.add_child(c)
		Looks.dress(c, id, look)
		if i == 0:
			box = _box(c)
		var mid := box.get_center()
		c.position = -Vector3(mid.x, box.position.y, mid.z)
		row.append(pivot)
		await get_tree().process_frame  # (one a frame)
	var cell: float = box.size.x / float((row[0] as Node3D).get_child(0).get_meta("fill", 0.8))
	var tilt := deg_to_rad(TILT)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cell
	cam.position = Vector3(0, cos(tilt), sin(tilt)) * box.size.x * 4.0
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.current = true
	for i in 8:
		(row[i] as Node3D).position.x = (i - 3.5) * cell
	var all := Image.create(PX * 8, PX * 8, false, Image.FORMAT_RGBA8)
	for r in 8:
		for i in 8:
			(row[i] as Node3D).rotation.y = -TAU * (r * 8 + i) / 64.0
		var img: Image = await _shot(vp)
		await _aside(get_tree(), _row_in.bind(img, all, r))
	for i in range(1, 8):
		(row[i] as Node3D).queue_free()
	var one := row[0] as Node3D
	one.position = Vector3.ZERO
	one.rotation = Vector3.ZERO
	(one.get_child(0) as Node3D).position = Vector3.ZERO
	vp.size = SIDE * 2
	side_pose(cam, id, box.size)
	Looks.dress(one.get_child(0), id, look, true)
	var flat: Image = await _shot(vp)
	var small := Image.new()
	await _aside(get_tree(), _finish.bind(all, flat, small))
	var made := ImageTexture.create_from_image(all)
	await get_tree().process_frame
	sheet = made
	top = ImageTexture.create_from_image(small)
	side = ImageTexture.create_from_image(flat)
	key = want
	car_id = id
	soon.clear()
	finished.emit()
	queue_free()


## Work on the pictures away from the game's own thread (docs/perf-60fps-plan.md): on it, each row stopped the game for a moment
## and the end for a long one. The work is static and holds what it needs, so what asked for it can be freed meanwhile.
static func _aside(tree: SceneTree, what: Callable) -> void:
	var job := WorkerThreadPool.add_task(what)
	jobs.append(job)
	while not WorkerThreadPool.is_task_completed(job):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	jobs.erase(job)


## `pic`, the car from the side drawn live in the look being made, stands in for its own picture until that is there.
static func stand_in(tree: SceneTree, car: String, pic: Image) -> void:
	if not is_instance_valid(busy):
		return
	var k: String = busy.want
	await _aside(tree, _to_side.bind(pic))
	if is_instance_valid(busy) and busy.want == k:  # (not made meanwhile, and no other look chosen)
		soon[car] = ImageTexture.create_from_image(pic)


static func _to_side(pic: Image) -> void:
	pic.resize(SIDE.x, SIDE.y, Image.INTERPOLATE_LANCZOS)
	pic.fix_alpha_edges()


static func _row_in(img: Image, all: Image, r: int) -> void:
	img.resize(PX * 8, PX, Image.INTERPOLATE_LANCZOS)
	all.blit_rect(img, Rect2i(0, 0, PX * 8, PX), Vector2i(0, r * PX))


static func _finish(all: Image, flat: Image, small: Image) -> void:
	all.fix_alpha_edges()
	all.generate_mipmaps()
	_to_side(flat)
	var cut := all.get_region(Rect2i(TOP_TURN % 8 * PX, TOP_TURN / 8 * PX, PX, PX))
	cut.resize(130, 130, Image.INTERPOLATE_LANCZOS)
	small.copy_from(cut.get_region(Rect2i(1, 1, 128, 128)))
	small.generate_mipmaps()  # (get_region leaves them empty: drawn small, the car was not there)


## The garage film's camera (showroom.gd _pose, as the film was made) on a car of this size: the frame is FILM's shape.
static func film_pose(cam: Camera3D, box: Vector3) -> void:
	var el := deg_to_rad(13.0)
	var az := PI * 0.5 + 0.62
	var seen := maxf(box.x * sin(0.62) + box.z * cos(0.62), box.x * 0.82)
	var out := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
	var look := Vector3(0, box.y * 0.3, 0)
	cam.position = look + out * 4.505 * seen
	cam.look_at(look, Vector3.UP)
	cam.position += cam.basis.y * (0.42 * (box.y + box.z * 0.25) - 40.0 * seen / 662.4)
	cam.far = 100.0
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = rad_to_deg(2.0 * atan(HALF))
	if cam.environment == null:  # (the garage's tones: showroom.gd env)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		cam.environment = env


const HALF := 0.12504367  # tan of half the film frame's height: tan(15 degrees) * 1120 / 2400


## The same camera, looking at the part of its picture that a car's own picture from the side shows.
static func side_pose(cam: Camera3D, car: String, box: Vector3) -> void:
	film_pose(cam, box)
	var at: Vector3 = SIDE_AT[car]
	var px: float = cam.near * HALF * 2.0 / (FILM.y * at.x)  # (one of the picture's pixels, on the near plane)
	cam.set_frustum(SIDE.y * px, Vector2(SIDE.x * 0.5 - at.y, at.z - SIDE.y * 0.5) * px, cam.near, 100.0)


func _shot(vp: SubViewport) -> Image:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await get_tree().process_frame  # (a frame for the graphics chip to finish it: read at once, the game waited for that)
	return vp.get_texture().get_image()


static func _box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b := m.transform * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
