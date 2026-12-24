extends "res://scripts/city_land.gd"
## The winter lap's land. It is painted beforehand (docs/style/concepts/source: lap_scene.py, lap_paint.py, lap_pack.py) in
## coloured pencil and kept in one file: the ground and what stands on it as two sheets of small pictures, how far it is from
## anywhere to the nearest solid thing, and everything that moves. Only the pictures round the car are in memory: they are
## unpacked on other threads, and at most one is handed to the screen in a frame.

const FILE := "res://art/winter/lap.bin"
const READY := 14.0  # m: a picture is fetched when it comes this near the edge of the screen (however far the camera is drawn back),
const FAR := 2.0  # and let go when it is so many times as far off
const STANDS_UP := 14.0  # m: what stands at the foot of the screen reaches up into it
const FETCH := 4  # at once
const CUTS := 4  # each picture is a net of this many squares a side (the slant bends it)
const LAP_OVER := 0.5  # of a picture's pixels
const CELL := 0.25  # m, a square of the grid
## Dry road, wet, packed snow, slush, ice: how hard it turns, how much further its tail comes round (degrees), how soon the
## swing settles, how much a drift slows it, and its speed, each against a dry road's.
const GRIP := [[1.0, 0.0, 1.0, 1.0, 1.0], [0.96, 3.0, 0.94, 0.9, 1.0], [0.9, 8.0, 0.84, 0.72, 1.0], [0.92, 4.0, 0.92, 1.25, 0.9], [0.82, 13.0, 0.74, 0.5, 1.02]]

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
## Speed (docs/perf-60fps-plan.md): the small things' sheets, a soft shadow and a round dot joined into one picture, so that a
## square's rocks, posts and their shadows are one draw (each change of picture was one: 250 to 350 a frame).
const JOIN := ["a", "l0", "l1", "l2", "l3", "l4", "l5", "l6", "l7"]
const GAP := 2  # px between them, clear
var joined: Image
var apart := {}  # those not in it (handed over with it: until then nothing is drawn)
var shift := {}  # a sheet -> where it lies in the joined one
var spots := {}  # a small picture's name -> [its sheet, where on it, its foot]
var blob_at := Rect2()
var disc_at := Rect2()
## And the painted pieces that are off the screen are not drawn (all that were in memory were: four of five for nothing).
const HIDE_FAR := true
const EDGE := 70.0  # px beyond the screen: each piece is looked at every third frame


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


## What the ground does to a car all round the lap (GRIP), one list for each of its numbers: the grip is eased from
## one ground to the next as it is for the player (_feel), at the speed the lap is mostly driven at.
static func feel(kinds_: PackedInt32Array) -> Array:
	var out := []
	var n := kinds_.size()
	for j in 5:
		var list := PackedFloat32Array()
		list.resize(n)
		var v: float = GRIP[kinds_[n - 30]][j]
		for k in range(n - 30, n * 2):
			v = lerpf(v, GRIP[kinds_[k % n]][j], 0.2)
			list[k % n] = v
		out.append(list)
	return out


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
	todo = [_read_grid]
	for k: String in head["sheets"]:  # (a and b; and the pieces that can be knocked about, l0, l1...: lap_loose.py)
		todo.append(_read_sheet.bind(k))
	todo.append(_join_sheets)
	todo.append(_read_tiles)
	g.get_viewport().size_changed.connect(_show_all)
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
	var k := JOIN.find(name_)
	if k < 0:
		shift[name_] = Vector2.ZERO
		apart[name_] = ImageTexture.create_from_image(img)
		return
	img.convert(Image.FORMAT_RGBA8)
	var step := img.get_width() + GAP
	if joined == null:  # (three across and three down: no bigger than the oldest phones take)
		joined = Image.create_empty(step * 3, step * 3 + 64 + GAP, false, Image.FORMAT_RGBA8)
	var to := Vector2i(k % 3, k / 3) * step
	joined.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), to)
	shift[name_] = Vector2(to)


func _join_sheets() -> void:
	var y := joined.get_height() - 64 - GAP
	var blob := _blob()
	joined.blit_rect(blob, Rect2i(0, 0, 64, 64), Vector2i(0, y))
	blob_at = Rect2(0, y, 64, 64)
	joined.blit_rect(_disc(), Rect2i(0, 0, 64, 64), Vector2i(64 + GAP, y))
	disc_at = Rect2(64 + GAP, y, 64, 64)
	var t := ImageTexture.create_from_image(joined)
	joined = null
	sheet = apart
	for k: String in JOIN:
		sheet[k] = t
	for name_: String in head["sprites"]:  # (worked out once: hundreds are drawn a frame)
		var e: Array = head["sprites"][name_]
		spots[name_] = [sheet[e[0]], Rect2(Vector2(e[1], e[2]) + (shift[e[0]] as Vector2), Vector2(e[3], e[4])), Vector2(e[5], e[6])]


## A soft round shadow.
func _blob() -> Image:
	var gr := Gradient.new()
	gr.set_color(0, Color(0.3, 0.33, 0.55, 1.0))
	gr.set_color(1, Color(0.3, 0.33, 0.55, 0.0))
	gr.add_point(0.7, Color(0.3, 0.33, 0.55, 0.85))
	var t := GradientTexture2D.new()
	t.gradient = gr
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var img := t.get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _disc() -> Image:
	var im := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			im.set_pixel(x, y, Color(1, 1, 1, clampf(32.0 - Vector2(x + 0.5, y + 0.5).distance_to(Vector2(32, 32)), 0.0, 1.0)))
	return im


func _read_tiles() -> void:
	var size: float = float(head["piece"]) / float(head["texel"])  # m
	for e: Array in head["tiles"]:
		for part in 2:
			if int(e[2 + part]) < 0:
				continue
			mids.append(Vector2(float(e[0]) + size * 0.5, float(e[1]) - size * 0.5))
			stood.append(part)
			up.append(0)
			tiles.append({"x": float(e[0]), "y": float(e[1]), "size": size, "mid": Vector2(float(e[0]) + size * 0.5, float(e[1]) - size * 0.5), "part": part, "k": int(e[2 + part]), "state": 0})


## How far off a picture is, 1 where it comes to be needed: how far it is outside the screen (seen from m, in metres across and up
## it), in READYs.
func _off(t: Dictionary, m: Vector2) -> float:
	var half: Vector2 = g.view / g.cam.zoom * 0.5 / px + Vector2.ONE * (float(t["size"]) * 0.5 + 3.0)  # (3: the camera's sway)
	var d: Vector2 = (t["mid"] as Vector2) - m
	if int(t["part"]) == 1 and d.y < 0.0:
		d.y = minf(0.0, d.y + STANDS_UP)
	var out := (d.abs() - half).max(Vector2.ZERO)
	return maxf(out.x, out.y) / READY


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
var scan_ := 0


## Speed switch (docs/perf-60fps-plan.md): the quarters of what has been left behind get the next pictures (to fill a picture that is
## there takes the phone 0.5 ms, to make one 1.3; one comes up nearly every frame), and all lie on the same few nets. False: a new
## one each time. (All of them in one texture array, drawn in one go, was tried: to write in one that is on the screen took 10 ms.)
const REUSE := true
var spare: Array = []  # [quarter, the frame it was last there]
var nets := {}  # part * 4 + quarter -> [its net, the box it is looked for in], both from the picture's corner
var ups: Array = []  # [tile, quarter, its picture]: put up one a frame
var mids := PackedVector2Array()  # of each tile, what is asked of all of them every frame: its middle,
var stood := PackedByteArray()  # its part,
var up := PackedByteArray()  # and whether any of it is here or on its way


func show_at(p: Vector2) -> void:
	var t0 := Time.get_ticks_usec()
	var sent := 0
	var most := 1 if ups.size() <= 2 else 2 if ups.size() <= 4 else 3  # (while driving: one a frame, two or three if they pile up: at 30 frames a second two came too late)
	while not ups.is_empty():  # (a whole picture sent to the graphics chip at once cost the phone 7 ms: a quarter is 1 to 2)
		var u: Array = ups.pop_front()
		_show(u[0], u[1], u[2])
		if u[2] == null:
			continue  # (nothing on it: nothing sent)
		sent += 1
		if sent >= most if g.state == "play" else Time.get_ticks_usec() - t0 > 8000:
			break
	for k: int in busy.keys():
		if WorkerThreadPool.is_task_completed(busy[k]):
			WorkerThreadPool.wait_for_task_completion(busy[k])
			busy.erase(k)
			lock.lock()
			var imgs: Array = got_[k]
			got_.erase(k)
			lock.unlock()
			for q in 4:
				ups.append([tiles[k], q, imgs[q]])
			break
	scan_ = (scan_ + 1) % 3  # (looking over every tile each frame cost the phone too much: a third of them each frame, so every frame costs the same)
	var best := -1
	var best_d := INF
	var m := metres(p)
	_window()
	var half: Vector2 = g.view / g.cam.zoom * 0.5 / px + Vector2.ONE * (float(tiles[0]["size"]) * 0.5 + 3.0) if not tiles.is_empty() else Vector2.ZERO
	for k in range(scan_, tiles.size(), 3):
		var c := mids[k] - m  # (_off, worked out here: over a hundred of them a frame)
		if stood[k] == 1 and c.y < 0.0:
			c.y = minf(0.0, c.y + STANDS_UP)
		var d := maxf(maxf(absf(c.x) - half.x, absf(c.y) - half.y), 0.0) / READY
		if d >= 1.0 and up[k] == 0:
			continue  # (far off, and nothing of it here)
		var t: Dictionary = tiles[k]
		if int(t["state"]) == 2 and d > FAR:  # (and the screen moves on)
			for old: Node in (t["node"] as Node).get_children():
				if REUSE and spare.size() < 80:
					(t["node"] as Node).remove_child(old)
					spare.append([old, Engine.get_process_frames()])
			(t["node"] as Node).queue_free()
			t.erase("node")
			t.erase("ups")
			t["state"] = 0
			up[k] = 0
		elif int(t["state"]) == 0 and d < 1.0:
			d += 0.04 * int(t["part"])  # (the ground first)
			if d < best_d:
				best_d = d
				best = k
		elif int(t["state"]) == 2:
			_hide_far(t, m)
	if best >= 0 and busy.size() < FETCH and ups.size() < 8:
		tiles[best]["state"] = 1
		up[best] = 1
		busy[best] = WorkerThreadPool.add_task(_unpack.bind(best, tiles[best]))


## On another thread: its picture in quarters.
func _unpack(k: int, t: Dictionary) -> void:
	var img := Image.new()
	img.load_webp_from_buffer(_part(head, from, int(t["k"])))
	var h := int(head["piece"]) / 2
	var quarters: Array = []
	for q in 4:  # (each with a pixel of its neighbour all round it, as the whole has)
		var part_ := img.get_region(Rect2i((q % 2) * h, (q / 2) * h, h + 2, h + 2))
		quarters.append(null if part_.is_invisible() else part_)  # (nothing stands there: nothing to draw)
	lock.lock()
	got_[k] = quarters
	lock.unlock()


## What of the page is on the screen, from its middle, in metres: how far up and down, how far to each side in the middle, and how
## much further each metre up. (What the camera node takes in is a good deal more: the slant.)
var top_ := -INF
var foot_ := INF
var side_ := INF
var more_ := 0.0


func _window() -> void:
	top_ = -INF
	foot_ = INF
	side_ = INF
	more_ = 0.0
	if not HIDE_FAR or absf(g.cam_rot - g.YAW) > 0.001:  # (turned: not worked out for that)
		return
	var z: float = g.cam.zoom.x * g.depth.spread.x
	var half: Vector2 = (g.view * 0.5 + Vector2.ONE * EDGE) / z
	var pitch: Vector2 = g.depth.pitch
	var eye: float = g.depth.eye_d
	top_ = -half.y / maxf(0.05, pitch.y - half.y * pitch.x / eye) / px
	foot_ = half.y / (pitch.y + half.y * pitch.x / eye) / px
	side_ = half.x / px
	more_ = half.x * pitch.x / eye


## Which quarters of a picture are on the screen, seen from m.
func _hide_far(t: Dictionary, m: Vector2) -> void:
	var half := float(t["size"]) * 0.5
	var x := float(t["x"]) - m.x
	var y := m.y - float(t["y"])  # (down the screen from here)
	if y >= foot_ or y + half * 2.0 <= top_ or x >= side_ - more_ * top_ or x + half * 2.0 <= -(side_ - more_ * top_):  # (all of it off the screen, as it was)
		if t.has("hid"):
			return
		t["hid"] = true
	else:
		t.erase("hid")
	for node: Node2D in (t["node"] as Node).get_children():
		var q: int = node.get_meta("q")
		var x0 := x + (q % 2) * half
		var y0 := y + (q / 2) * half
		var wide := side_ - more_ * maxf(y0, top_)  # (widest at its upper edge)
		node.visible = y0 < foot_ and y0 + half > top_ and x0 < wide and x0 + half > -wide


## The screen has another shape now (and in a pause nothing is looked at): all of them, until they are looked at again.
func _show_all() -> void:
	for t: Dictionary in tiles:
		if t.has("node"):
			t.erase("hid")
			for node: Node2D in (t["node"] as Node).get_children():
				node.visible = true


## One quarter of a picture (null: an empty one); the picture is up once all four are.
func _show(t: Dictionary, q: int, img: Image) -> void:
	if not t.has("node"):
		var holder := Node2D.new()
		holder.use_parent_material = true
		(stands if int(t["part"]) == 1 else ground).add_child(holder)
		t["node"] = holder
		t["ups"] = 0
	t["ups"] = int(t["ups"]) + 1
	if int(t["ups"]) == 4:
		t["state"] = 2
	if img == null:
		return
	t.erase("hid")
	var node: MeshInstance2D = null
	if not spare.is_empty() and Engine.get_process_frames() - int(spare[0][1]) > 4:  # (drawn no more)
		node = spare.pop_front()[0]
		var old := node.texture as ImageTexture
		if old.get_size() == Vector2(img.get_size()) and old.get_format() == img.get_format():
			old.update(img)
			node.visible = true
		else:
			node.free()
			node = null
	if node == null:
		node = MeshInstance2D.new()
		node.texture = ImageTexture.create_from_image(img)
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		node.use_parent_material = true
	var net := _net(int(t["part"]), q, float(t["size"]))
	node.mesh = net[0]
	node.position = at(float(t["x"]), float(t["y"]))
	node.set_meta("q", q)
	(t["node"] as Node).add_child(node)
	RenderingServer.canvas_item_set_custom_rect(node.get_canvas_item(), true, net[1])


## [the net a quarter of a picture lies on, the box it is looked for in].
func _net(part: int, q: int, size: float) -> Array:
	if nets.has(part * 4 + q):
		return nets[part * 4 + q]
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var n := float(head["piece"])
	const HALF := CUTS / 2
	var from_ := Vector2((q % 2) * n * 0.5, (q / 2) * n * 0.5)  # (the quarter's corner in the whole picture, pixels)
	for j in HALF + 1:
		for i in HALF + 1:
			var u := Vector2(i + (q % 2) * HALF, j + (q / 2) * HALF) / CUTS
			var e := (u - Vector2(0.5, 0.5)) * (2.0 * LAP_OVER / n) if part == 0 else Vector2.ZERO
			u += e  # (the ground's lie a little over each other, so that no paper shows between them)
			pts.append(at(u.x * size, -u.y * size))
			uvs.append((u * n + Vector2.ONE - from_) / (n * 0.5 + 2.0))  # (a pixel of its neighbour lies all round it)
			if i < HALF and j < HALF:
				var a := j * (HALF + 1) + i
				idx.append_array([a, a + 1, a + HALF + 1, a + 1, a + HALF + 2, a + HALF + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var box_ := Rect2(Vector2.ZERO, Vector2.ZERO)  # (the slant moves what is drawn off where its net lies: it is looked
	for c_ in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:  # for on the screen as the whole picture, and more, not as its own quarter)
		box_ = box_.expand(at(c_.x * size, -c_.y * size))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	nets[part * 4 + q] = [mesh, box_.grow(400.0)]
	return nets[part * 4 + q]


## Every thread is done before the map is gone.
func stop() -> void:
	for k: int in busy:
		WorkerThreadPool.wait_for_task_completion(busy[k])
	busy.clear()
	for e: Array in spare:
		(e[0] as Node).free()
	spare.clear()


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
