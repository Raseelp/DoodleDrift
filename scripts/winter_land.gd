extends "res://scripts/city_land.gd"
## The winter lap's land. It is painted beforehand (docs/style/concepts/source: lap_scene.py, lap_paint.py, lap_pack.py) in
## coloured pencil and kept in one file: the ground and what stands on it as two sheets of small pictures, how far it is from
## anywhere to the nearest solid thing, and everything that moves. Only the pictures round the car are in memory: they are
## unpacked on other threads, and at most one is handed to the screen in a frame.

const FILE := "res://art/winter/lap.bin"
const SEES := Vector2(50.0, 84.0)  # m from the car, across and up the screen: a picture whose middle is this near is fetched,
const FAR := 1.2  # and one so many times as far away is let go
const FETCH := 4  # at once
const CUTS := 4  # each picture is a net of this many squares a side (the slant bends it)
const LAP_OVER := 0.5  # of a picture's pixels
const CELL := 0.25  # m, a square of the grid

var head := {}
var from := 0  # where the pictures begin in the file
var px := 15.79  # page px to the metre
var lift := 0.75  # how far up the page something shows for each metre of its height
var box: Array = []
var kinds := PackedInt32Array()  # the road's ground at each point of the lap: 0 dry, 1 wet, 2 snow, 3 slush, 4 ice
var wides := PackedFloat32Array()  # and half its width, page px
var grid := PackedByteArray()
var grid_w := 0
var grid_h := 0
var tiles: Array = []  # {box (page), mid (world), part (0 ground, 1 what stands), k (its picture), node, state}
var busy := {}  # a tile's number -> its task
var got_ := {}  # and its picture, once unpacked
var lock := Mutex.new()
var ground: Node2D
var stands: Node2D
var sheet := {}  # the moving things' pictures


func _lay() -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	var n := f.get_32()
	head = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	from = 4 + n
	f.close()
	px = head["px"]
	lift = head["k"]
	box = head["box"]
	for e: Array in head["way"]:
		way.append(at(e[0], e[1]))
	for k in way.size():
		kinds.append(int(head["kind"][k]))
		wides.append(float(head["wide"][k]) * 0.5 * px)
	_find_bends()


## A place in metres (x to the right on the screen, y up it), so high, as a point of the page.
func at(x: float, y: float, z := 0.0) -> Vector2:
	return (Vector2(x, -y - lift * z) * px).rotated(g.YAW)


func metres(p: Vector2) -> Vector2:
	var q := p.rotated(-g.YAW) / px
	return Vector2(q.x, -q.y)


static func _part(head_: Dictionary, from_: int, k: int) -> PackedByteArray:
	var f := FileAccess.open(FILE, FileAccess.READ)
	f.seek(from_ + int(head_["parts"][k][0]))
	return f.get_buffer(int(head_["parts"][k][1]))


func start() -> void:
	ground = Node2D.new()
	ground.material = g.flat_mat
	stands = Node2D.new()
	stands.material = g.stand_mat
	g.world.add_child(ground)
	g.world.move_child(ground, g.paper.get_index() + 1)
	g.world.add_child(stands)
	g.world.move_child(stands, g.towers.layer.get_index())
	todo = [_read_grid, _read_sheet.bind("a"), _read_sheet.bind("b"), _read_tiles]
	all = 40


func _read_grid() -> void:
	var img := Image.new()
	img.load_png_from_buffer(_part(head, from, int(head["grid"])))
	img.convert(Image.FORMAT_RGB8)
	grid_w = img.get_width()
	grid_h = img.get_height()
	grid = img.get_data()


func _read_sheet(name_: String) -> void:
	var img := Image.new()
	img.load_webp_from_buffer(_part(head, from, int(head["sheets"][name_])))
	sheet[name_] = ImageTexture.create_from_image(img)


func _read_tiles() -> void:
	var size: float = float(head["piece"]) / float(head["texel"])  # m
	for e: Array in head["tiles"]:
		for part in 2:
			if int(e[2 + part]) < 0:
				continue
			tiles.append({"x": float(e[0]), "y": float(e[1]), "size": size, "mid": Vector2(float(e[0]) + size * 0.5, float(e[1]) - size * 0.5), "part": part, "k": int(e[2 + part]), "state": 0})


## How far off a picture is, 1 where it comes to be needed.
func _off(t: Dictionary, m: Vector2) -> float:
	var d: Vector2 = ((t["mid"] as Vector2) - m).abs() / SEES
	return maxf(d.x, d.y)


func got() -> float:
	var m := metres(g.pos)
	var near := 0
	var done := 0
	for t: Dictionary in tiles:
		if _off(t, m) < 1.0:
			near += 1
			done += int(int(t["state"]) == 2)
	return 0.1 + 0.85 * done / near if near > 0 else 0.05


func build() -> bool:
	if not todo.is_empty():
		(todo.pop_front() as Callable).call()
		return true
	for k in 3:  # (only the loading line is to be seen: quicker than while driving)
		show_at(g.pos)
	var m := metres(g.pos)
	for t: Dictionary in tiles:
		if int(t["state"]) != 2 and _off(t, m) < 1.0:
			return true
	return false


func show_round(_seen: Rect2) -> void:
	pass


## Fetches what comes near, lets go of what is left behind, and puts up one that is ready.
func show_at(p: Vector2) -> void:
	for k: int in busy.keys():
		if WorkerThreadPool.is_task_completed(busy[k]):
			WorkerThreadPool.wait_for_task_completion(busy[k])
			busy.erase(k)
			lock.lock()
			var img: Image = got_[k]
			got_.erase(k)
			lock.unlock()
			_show(tiles[k], img)
			break
	var best := -1
	var best_d := INF
	var m := metres(p)
	for k in tiles.size():
		var t: Dictionary = tiles[k]
		var d := _off(t, m)
		if int(t["state"]) == 2 and d > FAR:
			(t["node"] as Node).queue_free()
			t.erase("node")
			t["state"] = 0
		elif int(t["state"]) == 0 and d < 1.0:
			d += 0.04 * int(t["part"])  # (the ground first)
			if d < best_d:
				best_d = d
				best = k
	if best >= 0 and busy.size() < FETCH:
		tiles[best]["state"] = 1
		busy[best] = WorkerThreadPool.add_task(_unpack.bind(best, int(tiles[best]["k"])))


func _unpack(k: int, part: int) -> void:
	var img := Image.new()
	img.load_webp_from_buffer(_part(head, from, part))
	lock.lock()
	got_[k] = img
	lock.unlock()


func _show(t: Dictionary, img: Image) -> void:
	var mesh := ArrayMesh.new()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var n := float(head["piece"])
	for j in CUTS + 1:
		for i in CUTS + 1:
			var u := Vector2(i, j) / CUTS
			var e := (u - Vector2(0.5, 0.5)) * (2.0 * LAP_OVER / n) if int(t["part"]) == 0 else Vector2.ZERO
			u += e  # (the ground's lie a little over each other, so that no paper shows between them)
			pts.append(at(float(t["x"]) + u.x * float(t["size"]), float(t["y"]) - u.y * float(t["size"])))
			uvs.append((u * n + Vector2.ONE) / (n + 2.0))  # (a pixel of its neighbour lies all round it)
			if i < CUTS and j < CUTS:
				var a := j * (CUTS + 1) + i
				idx.append_array([a, a + 1, a + CUTS + 1, a + 1, a + CUTS + 2, a + CUTS + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var node := MeshInstance2D.new()
	node.mesh = mesh
	node.texture = ImageTexture.create_from_image(img)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.use_parent_material = true
	(stands if int(t["part"]) == 1 else ground).add_child(node)
	t["node"] = node
	t["state"] = 2


## Every thread is done before the map is gone.
func stop() -> void:
	for k: int in busy:
		WorkerThreadPool.wait_for_task_completion(busy[k])
	busy.clear()


# ---------------------------------------------------------------- the grid

func _cell(p: Vector2, c: int) -> int:
	var m := metres(p)
	var i := clampi(int((m.x - float(box[0])) / CELL), 0, grid_w - 1)
	var j := clampi(int((m.y - float(box[1])) / CELL), 0, grid_h - 1)
	return grid[(j * grid_w + i) * 3 + c]


## How far p is from the nearest solid thing, page px (below 0: inside it).
func room(p: Vector2) -> float:
	var m := (metres(p) - Vector2(box[0], box[1])) / CELL - Vector2(0.5, 0.5)
	var i := clampi(int(floorf(m.x)), 0, grid_w - 2)
	var j := clampi(int(floorf(m.y)), 0, grid_h - 2)
	var u := clampf(m.x - i, 0.0, 1.0)
	var v := clampf(m.y - j, 0.0, 1.0)
	var a := (j * grid_w + i) * 3
	var b := a + grid_w * 3
	return (lerpf(lerpf(grid[a], grid[a + 3], u), lerpf(grid[b], grid[b + 3], u), v) - 128.0) * 0.1 * px


## The way out of it.
func out_of(p: Vector2) -> Vector2:
	var e := 6.0
	return Vector2(room(p + Vector2(e, 0)) - room(p - Vector2(e, 0)), room(p + Vector2(0, e)) - room(p - Vector2(0, e))).normalized()


## Whether something stands between the eye and the page at p.
func hidden(p: Vector2) -> bool:
	return _cell(p, 1) > 110


## 0 the road, 1 snow, 2 grass, 3 paving and water.
func lies(p: Vector2) -> int:
	return int(roundf(_cell(p, 2) / 40.0))
