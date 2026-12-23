extends SubViewport
## A car in a look that was bought or won (looks.gd), drawn live from its 3D model where the garage shows its film
## (front.gd _show), and from the side where its paint is chosen (paint_page.gd). Drawn again only when something about it changes.

const Looks = preload("res://scripts/looks.gd")
const Bake = preload("res://scripts/car_bake.gd")
const StudioFx = preload("res://scripts/studio_fx.gd")
const Vehicles = preload("res://scripts/vehicles.gd")
const KEPT := 3  # cars kept built at once
const OUT := 0.33  # s a car takes to drive off, and one to drive in (showroom.gd SW_S, as filmed)

var cars := {}  # id -> {node, box, key}
static var asked := {}  # id -> true: being read (for all of these: one that goes before it is there leaves it to the next)
static var ink: Shader  # the cars' own, kept: let go with the last car, it was compiled again at each visit to the page
var cam: Camera3D
var fx: MeshInstance3D
var fx_of := ""
var shown := ""  # what the picture in it shows
var last_b := 99.0
var todo := 0
var good := ""  # the car that can be seen in it


func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	handle_input_locally = false
	gui_disable_input = true
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	var root := Node3D.new()
	add_child(root)
	fx = StudioFx.new()
	root.add_child(fx)
	if ink == null:
		ink = load("res://cars/ink_car.gdshader")


## The car is built and wears this look (asked for in the background the first time: false until it is there).
func ready_with(id: String, look: Dictionary) -> bool:
	if not cars.has(id):
		var path := "res://cars/models/%s.scn" % id
		if not asked.has(id):
			asked[id] = true
			ResourceLoader.load_threaded_request(path)
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
			return false
		asked.erase(id)
		if cars.size() >= KEPT:
			var first: String = cars.keys()[0]
			(cars[first]["node"] as Node3D).queue_free()
			cars.erase(first)
		var n := (ResourceLoader.load_threaded_get(path) as PackedScene).instantiate() as Node3D
		n.visible = false
		add_child(n)
		cars[id] = {"node": n, "box": Bake._box(n).size, "key": "-"}
	var c: Dictionary = cars[id]
	var k := Looks.key(id, look)
	if c["key"] != k:
		c["key"] = k
		Looks.dress(c["node"], id, look, true)
	return true


func _only(id: String) -> Node3D:
	for k: String in cars:
		(cars[k]["node"] as Node3D).visible = k == id
	return cars[id]["node"]


func _again(what: String, px: Vector2i) -> void:
	if what == shown and size == px:
		return
	shown = what
	size = px
	todo = 2
	render_target_update_mode = SubViewport.UPDATE_ONCE


## Drawn once more the frame after: what was placed while the page was being drawn is only in its place then.
func _process(_d: float) -> void:
	if todo > 0:
		todo -= 1
		render_target_update_mode = SubViewport.UPDATE_ONCE
		for k: String in cars:
			if (cars[k]["node"] as Node3D).visible:
				good = k


## As the garage's film shows it: b s since it began to drive in, or out s since it began to drive off (out >= 0).
func stage(id: String, look: Dictionary, b: float, out: float, px: Vector2i, delta: float) -> void:
	if not ready_with(id, look):
		return
	var car := _only(id)
	var box: Vector3 = cars[id]["box"]
	Bake.film_pose(cam, box)
	var reach := 2.0 * Bake.HALF * cam.position.length() * Bake.FILM.x / Bake.FILM.y * 1.4 + box.x
	var u := clampf(b / OUT, 0.0, 1.0)
	if out >= 0.0:
		var a := clampf(out / OUT, 0.0, 1.0)
		car.position.x = reach * a * a * a
		car.rotation.z = 0.04 * sin(PI * a)
	else:
		car.position.x = -reach * pow(1.0 - u, 3.0)
		car.rotation.z = -0.05 * sin(PI * u) * u
	var braking := out < 0.0 and u > 0.3 and u < 0.97
	if braking and (fx_of != id or b < last_b):
		var what: Dictionary = (load("res://scripts/drift.gd") as Script).get_script_constant_map()["CARS"][id]
		fx.start(String(what.get("fx", "")))
		var smoke: String = look.get("smoke", "")
		fx.tint = Callable() if smoke == "" else Looks.tinted.bind(id, Looks.color("smoke", smoke))
		fx_of = id
	last_b = b
	if braking and Vehicles.EXHAUST.has(id):
		var ex: Vector3 = Vehicles.EXHAUST[id] * (box.x / float(Vehicles.SPECS[id]["len"]))
		fx.emit(delta, Vector3(car.position.x + ex.x, ex.y, 0.0), ex.z)
	var half := Vector3(box.x * 0.5, box.y * 0.92, box.z * 0.5)
	var moving: bool = fx.step(delta, cam, func(q: Vector3, v: Vector3, r: float, bit: Dictionary) -> Vector3: return _clear(q, v, r, bit, car.position.x, half))
	_again("stage %s %.4f %s" % [cars[id]["key"], car.position.x, Time.get_ticks_usec() if moving else 0], px)


## A bit of the trail kept out of the car's body (showroom.gd _clear_of_car).
func _clear(q: Vector3, v: Vector3, r: float, bit: Dictionary, x: float, half: Vector3) -> Vector3:
	var h := half + Vector3(r, r * 0.6, r)
	var d := q - Vector3(x, 0, 0)
	if absf(d.x) >= h.x or absf(d.z) >= h.z or q.y >= h.y:
		return q
	var by := Vector3(h.x - absf(d.x), h.y - q.y, h.z - absf(d.z))
	if by.z <= by.x and by.z <= by.y:
		q.z += (1.0 if d.z >= 0.0 else -1.0) * by.z
		if v.z * d.z < 0.0:
			v.z *= -0.3
	elif by.x <= by.y:
		q.x += (1.0 if d.x > 0.0 else -1.0) * by.x
		if v.x * d.x < 0.0:
			v.x *= -0.3
	else:
		q.y += by.y
		v.y = maxf(v.y, 0.2)
	bit["v"] = v
	return q


## From the side, as the cars' own pictures. False: it isn't built yet.
func from_side(id: String, look: Dictionary, px: Vector2i) -> bool:
	if not ready_with(id, look):
		return false
	var car := _only(id)
	car.position = Vector3.ZERO
	car.rotation = Vector3.ZERO
	fx.start("")
	fx_of = ""
	Bake.side_pose(cam, id, cars[id]["box"])
	_again("side " + String(cars[id]["key"]), px)
	return good == id
