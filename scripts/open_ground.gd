extends Node
## The ground behind the first row of the open road (docs/open-road-plan.md, 1): in town back streets with rows of houses,
## along the highway fields that meet at their hedges, over low hills, in the docks and the industry paved yards with
## halls, containers, tanks and pipes, in the suburb gardens. The further from the road, the paler, until it is paper.
##
## - One patchwork lies over the whole world (corners `_node`), so neighbouring patches always meet and no bend of the road
##   folds it. A patch belongs to the place of the road nearest to it.
## - It gives way to everything: nothing is drawn on the road, in the sea, on a side road or on a plot, and a patch over
##   which something is laid later is drawn again. Nothing here is ever booked, so the road runs as it did without it.
## - Nothing that stands is nearer than SAFE to a road's edge: the car can't get there (drift.gd "Lost the road": 170).
## - A patch is worked out on another core of the phone, one at a time, once the road beyond it is laid, and comes in far
##   ahead of what is seen. It goes with the road behind the car.
## Switch: open_more.gd GROUND (HILLS for the hills).

const Ink = preload("res://scripts/ink.gd")
const More = preload("res://scripts/open_more.gd")
const S := 360.0  # px, a patch's side: two by two plots
const HALF := 180.0
const N := 4  # squares along a plot's side (its colour fades from corner to corner of these)
const ROAD_AHEAD := 3000.0  # how far ahead of the car the road is laid with it (2200 without): what stands beside it is there before it is seen
const AHEAD := 700.0  # the road laid this far past a stretch before the ground beside it is drawn
const REACH := 620.0  # px from the road's edge where it has turned to paper
const SAFE := 190.0
const PENCIL := Color(0.22, 0.22, 0.26)
## What there is of it: "from": px from the road's edge where the ground begins (past kerb and pavement).
const PLACES := {
	"downtown": {"from": 38.0},
	"docks": {"from": 24.0},
	"industrial": {"from": 10.0},
	"highway": {"from": 14.0},
	"suburb": {"from": 30.0},
}
const HILL := 74.0  # how high the highway's hills get

var g: Node
var layer: Node2D  # the ground itself: under all of the street
var stands: Node2D  # what stands on it: over the street's pictures, under everything that stands in the first row
var pending: Array = []  # [la, lb]: stretches waiting for the road beyond them
var patches := {}  # Vector2i -> {key, l, box, ground, stand, sees, again}
var queue: Array = []  # keys of those still to draw
var job := {}  # the one being worked out
var task := -1
var turn := 0
var seed_ := 0


func setup(game: Node) -> void:
	g = game
	seed_ = randi()
	layer = Node2D.new()
	g.street.layer.add_child(layer)
	g.street.layer.move_child(layer, 0)
	stands = Node2D.new()
	stands.set_meta("flat", true)  # (its meshes bring their own material)
	g.world.add_child(stands)
	g.world.move_child(stands, g.road_layer.get_index())


## After each new piece of road: the patches beside the stretches it has gone far enough past are queued, and one it
## has come through is drawn again.
func on_block(from: int) -> void:
	if not More.GROUND:
		return
	var lens: PackedFloat32Array = g.lens
	var n := lens.size()
	if n - from < 3:
		return
	pending.append([lens[from], lens[n - 1]])
	var road: PackedVector2Array = g.road
	for key: Vector2i in patches:
		var p: Dictionary = patches[key]
		if not p.has("ground") and not is_same(job.get("p"), p):  # (nor being worked out now)
			continue
		var near: Rect2 = (p["box"] as Rect2).grow(SAFE + 80.0)
		for k in range(from, n, 6):
			if near.has_point(road[k]):
				_redo(p)
				break
	while not pending.is_empty() and float(pending[0][1]) + AHEAD < lens[n - 1]:
		_ask(pending.pop_front())
	for key: Vector2i in patches.keys():
		if float(patches[key]["l"]) + 700.0 < lens[0]:
			_drop(patches[key])
			patches.erase(key)
	if g.clock < 0.1:  # the start of a run: what is on the screen from its first picture on
		for p: Dictionary in patches.values():  # (the sea came after some of them: containers stood in the water for the first seconds)
			if p.has("ground") and _count(p["box"]) > int(p["sees"]):
				_redo(p)
		var first: Array = queue.filter(func(key: Vector2i) -> bool: return (patches[key]["box"] as Rect2).grow(1000.0).has_point(g.pos))
		var jobs: Array = []  # (all at once, on as many cores as there are)
		for key: Vector2i in first:
			queue.erase(key)
			var j := _begin(key)
			jobs.append([j, WorkerThreadPool.add_task(_make.bind(j), true)])
		for e: Array in jobs:
			WorkerThreadPool.wait_for_task_completion(e[1])
			_end(e[0], false)


func _ask(st: Array) -> void:
	var a: int = g.street._at(float(st[0]))
	var b: int = g.street._at(float(st[1]))
	var most := int(ceil((REACH + 80.0) / S))
	for k in range(a, b + 1, 12):
		var c := Vector2i((g.road[k] / S).floor())
		for x in range(-most, most + 1):
			for y in range(-most, most + 1):
				var key := c + Vector2i(x, y)
				if patches.has(key):
					patches[key]["l"] = maxf(float(patches[key]["l"]), g.lens[k])
					continue
				var box := Rect2(Vector2(key) * S, Vector2(S, S))
				var near: Vector2 = g.road[k].clamp(box.position, box.end)
				if near.distance_to(g.road[k]) > REACH + 60.0:
					continue
				patches[key] = {"key": key, "l": g.lens[k], "box": box.grow(HALF * 0.3), "sees": 0}
				queue.append(key)


func _redo(p: Dictionary) -> void:
	if not queue.has(p["key"]):
		queue.push_front(p["key"])
		p["again"] = true


func _drop(p: Dictionary) -> void:
	for n: String in ["ground", "stand"]:
		if p.has(n) and is_instance_valid(p[n]):
			(p[n] as Node).queue_free()
		p.erase(n)
	queue.erase(p["key"])


func _process(_d: float) -> void:
	if patches.is_empty():
		return
	turn += 1
	if not g.street.holes.is_empty():
		_clear_off()
	if task != -1:
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1
			var j := job
			job = {}
			_end(j, true)
	elif not queue.is_empty() and not g.street.booking():
		job = _begin(queue.pop_front())
		task = WorkerThreadPool.add_task(_make.bind(job))
	elif turn % 3 == 0:
		_look_round()
	if turn % 6 == 0:
		var view := _in_view()
		for key: Vector2i in patches:
			var p: Dictionary = patches[key]
			if p.has("ground"):
				var on := _on_screen(p, view)
				(p["ground"] as Node2D).visible = on
				if p.has("stand"):
					(p["stand"] as Node2D).visible = on and not p.has("wet")


## Water or a big sight has just been booked: what stands there goes at once, and its patches are drawn again. (Found one by one as they
## are looked round, houses stood in the sea for some seconds.)
func _clear_off() -> void:
	var boxes: Array = g.street.holes.duplicate()
	g.street.holes.clear()
	for p: Dictionary in patches.values():
		if not p.has("ground") and not is_same(job.get("p"), p):
			continue
		var box: Rect2 = p["box"]
		if not boxes.any(func(b: Rect2) -> bool: return b.intersects(box)):
			continue
		for pl: Dictionary in g.street.plots:
			if pl["district"] in ["sea", "wonder", "station"] and (pl["box"] as Rect2).intersects(box) and not Geometry2D.intersect_polygons(_corners(box), pl["poly"]).is_empty():
				p["wet"] = int(p.get("wet", 0)) + 1
				if p.has("stand"):
					(p["stand"] as Node2D).visible = false
				_redo(p)
				break


## The ground the screen shows, a slanted four-sided piece of it. (Asked with an upright box round it, half of the patches drawn
## were beside the screen.) Its sides: [a corner, which way is out, and how much further out it reaches (the most, the least) for
## each px the ground is higher than the camera: on the pass the valley ahead was left blank at the top of the screen].
func _in_view() -> Array:
	var back: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
	var at := PackedVector2Array()
	var by := PackedVector2Array()
	for q: Vector2 in _corners(get_viewport().get_visible_rect()):
		at.append(g.depth.under(back * q))
		by.append((g.depth.under(back * q, 100.0) - at[-1]) * 0.01)
	var out: Array = []
	for k in 4:
		var n := (at[(k + 1) % 4] - at[k]).orthogonal().normalized()  # (outwards: the corners go round clockwise as it is seen)
		var a := by[k].dot(n)
		var b := by[(k + 1) % 4].dot(n)
		out.append([at[k], n, maxf(a, b), minf(a, b)])
	return out


## Whether some of the patch is in `view`, or will be within the next few frames: not, if all of it is beyond one of its sides.
func _on_screen(p: Dictionary, view: Array) -> bool:
	var box: Rect2 = p["box"]
	var mid := box.get_center()
	var half := box.size * 0.5
	var low: float = (float(p["low"]) - g.depth.cam_h) * g.depth.strength
	var high: float = (float(p["high"]) - g.depth.cam_h) * g.depth.strength
	for side: Array in view:
		var n: Vector2 = side[1]
		var hill := maxf(maxf(low * float(side[2]), low * float(side[3])), maxf(high * float(side[2]), high * float(side[3])))
		if (mid - (side[0] as Vector2)).dot(n) > absf(n.x) * half.x + absf(n.y) * half.y + maxf(hill, 0.0) + 180.0:  # (180: what stands there, and how far the car goes till it is asked again)
			return false
	return true


## One patch in turn: has anything been laid on it since it was drawn?
func _look_round() -> void:
	var keys := patches.keys()
	var p: Dictionary = patches[keys[(turn / 3) % keys.size()]]
	if p.has("ground"):
		var n := _count(p["box"])
		if n > int(p["sees"]):
			_redo(p)
		else:
			p["sees"] = n


func _count(box: Rect2) -> int:
	var n := 0
	for pl: Dictionary in g.street.plots:
		if (pl["box"] as Rect2).intersects(box):
			n += 1
	for sd: Dictionary in g.street.sides:
		if (sd["box"] as Rect2).grow(float(sd["w"])).intersects(box):
			n += 1
	for rr: Array in g.scrib.rects:
		if (rr[0] as Rect2).intersects(box):
			n += 1
	return n


func _exit_tree() -> void:
	if task != -1:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	job = {}


# ---------------------------------------------------------------- one patch: what it needs of the game is copied, the rest is done elsewhere

func _begin(key: Vector2i) -> Dictionary:
	var p: Dictionary = patches[key]
	var box: Rect2 = p["box"]
	var j := {"p": p, "key": key, "seed": seed_, "again": p.get("again", false)}
	j["wet"] = p.get("wet", 0)
	p.erase("again")
	p["sees"] = _count(box)
	var road: PackedVector2Array = g.road
	var near := PackedVector3Array()  # the road round it: place and half width,
	var wide := box.grow(REACH + 60.0)
	var mine := PackedFloat32Array()  # and how much of the ground is wanted beside it (none beside the mountains)
	var plain: bool = g.street.skips.is_empty() and g.street.chapters.all(func(ch: Array) -> bool: return PLACES.has(ch[1]))
	var best := INF
	var bk := -1
	var mid := box.get_center()
	for k in range(0, road.size(), 3):
		if wide.has_point(road[k]):
			near.append(Vector3(road[k].x, road[k].y, float(g.widths[k]) * 0.5))
			mine.append(1.0 if plain else _wanted(g.lens[k]))
			var d := road[k].distance_squared_to(mid)
			if d < best:
				best = d
				bk = k
	j["road"] = near
	j["mine"] = mine
	j["place"] = g.street.district_at(g.lens[bk]) if bk >= 0 else ""
	if not PLACES.has(j["place"]):
		for dl: float in [-500.0, 500.0]:  # (beside the mountains: of the place next to them)
			var o: String = g.street.district_at(g.lens[bk] + dl) if bk >= 0 else ""
			if PLACES.has(o):
				j["place"] = o
	var obs: Array = []  # [box, outline, how: 0 a plot (the ground runs under it), 1 a hole (none there), 2 a side road, 3 a note]
	for pl: Dictionary in g.street.plots:
		if not (pl["box"] as Rect2).grow(200.0).intersects(box):
			continue
		var kind := String(pl["district"])
		if kind in ["mountain", "river"]:  # (a river: up to its rim, below)
			continue
		obs.append([pl["box"], pl["poly"], 1 if kind in ["sea", "wonder", "station"] else 0, 0.0])
	for sd: Dictionary in g.street.sides:
		if (sd["box"] as Rect2).grow(float(sd["w"]) + 60.0).intersects(box):
			obs.append([(sd["box"] as Rect2).grow(float(sd["w"])), sd["pts"], 2, float(sd["w"]) * 0.5])
	for rv: Dictionary in g.depth.rivers:
		var rim: float = float(rv["hb"]) + 112.0
		var path: PackedVector2Array = rv["path"]
		var rb := Rect2(path[0], Vector2.ZERO)
		for q in path:
			rb = rb.expand(q)
		if rb.grow(rim + 60.0).intersects(box):
			obs.append([rb.grow(rim), path, 2, rim])
	for rr: Array in g.scrib.rects:
		if (rr[0] as Rect2).grow(60.0).intersects(box):
			obs.append([rr[0], _corners(rr[0]), 3, 0.0])
	for z: Rect2 in g.street.keep_clear:
		if z.grow(60.0).intersects(box):
			obs.append([z, _corners(z), 3, 0.0])
	j["obs"] = obs
	var pen := Ink.new(g.depth, {}, RandomNumberGenerator.new())  # (asks for the hills as they will be there)
	pen.r.seed = hash([key, seed_])
	pen.pale = 0.0
	j["pen"] = pen
	var level := PackedFloat32Array()  # the ground's own height, five by five over the patch
	for y in 5:
		for x in 5:
			level.append(g.depth.height_at(box.position + box.size * Vector2(x, y) / 4.0))
	j["level"] = level
	var up := Array(level)
	p["low"] = up.min()
	p["high"] = up.max()
	j["box"] = box
	j["hills"] = More.HILLS and j["place"] == "highway"
	return j


func _wanted(l: float) -> float:
	var k := 1.0
	for q: float in [0.0, -150.0, 150.0, -300.0, 300.0]:
		if not PLACES.has(g.street.district_at(l + q)):
			k = minf(k, absf(q) / 450.0)
		elif g.street._skipped(l + q, l + q):  # (a bridge: the ground runs up to the gorge under it)
			k = minf(k, absf(q) / 240.0)
	return k


static func _corners(b: Rect2) -> PackedVector2Array:
	return PackedVector2Array([b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)])


## It is worked out: put on the page (`soft`: coming in, never popping).
func _end(j: Dictionary, soft: bool) -> void:
	var p: Dictionary = j["p"]
	if not is_same(patches.get(p["key"]), p):
		return  # (the car has left it behind meanwhile)
	var old: Array = [p.get("ground"), p.get("stand")].filter(func(n: Variant) -> bool: return n != null and is_instance_valid(n))
	p.erase("ground")
	p.erase("stand")
	if p.has("wet") and p["wet"] == j["wet"]:
		p.erase("wet")  # (this one knows of it)
	var on := _on_screen(p, _in_view())
	var node := Node2D.new()
	layer.add_child(node)
	node.visible = on
	p["ground"] = node
	var v: PackedVector2Array = j["v"]
	if v.size() >= 3:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_COLOR] = j["c"]
		arr[Mesh.ARRAY_TEX_UV] = j["uv"]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance2D.new()
		mi.mesh = m
		mi.material = g.depth.uvh_mat
		node.add_child(mi)
		RenderingServer.canvas_item_set_custom_rect(mi.get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))
	var pen: RefCounted = j["pen"]
	if pen.v.size() >= 3:
		var up := Node2D.new()
		stands.add_child(up)
		up.visible = on and not p.has("wet")
		pen.build(up, g.towers.mat)
		p["stand"] = up
		_in_order()
	for n: Node2D in old:
		if soft and on:  # (the one before goes as this one comes)
			var tw := n.create_tween()
			tw.tween_property(n, "modulate:a", 0.0, 0.6)
			tw.tween_callback(n.queue_free)
		else:
			n.queue_free()
	if soft and on:
		for n: Node2D in [p["ground"], p.get("stand")]:
			if n != null:
				n.modulate.a = 0.0
				n.create_tween().tween_property(n, "modulate:a", 1.0, 0.6)


## Those further up the screen are drawn first.
func _in_order() -> void:
	var down := Vector2.DOWN.rotated(g.YAW)
	var list: Array = patches.values().filter(func(p: Dictionary) -> bool: return p.has("stand"))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["box"] as Rect2).get_center().dot(down) < (b["box"] as Rect2).get_center().dot(down))
	for k in list.size():  # (after those that are just going)
		var n: Node = list[list.size() - 1 - k]["stand"]
		var at := stands.get_child_count() - 1 - k
		if n.get_index() != at:
			stands.move_child(n, at)


# ---------------------------------------------------------------- on another core: nothing of the game is touched from here on

## The patchwork's corner (x, y), half patches apart, each pushed off its square by its own luck.
static func _node(x: int, y: int, sd: int) -> Vector2:
	var h := hash(Vector3i(x, y, sd))
	return Vector2(x + ((h & 255) / 255.0 - 0.5) * 0.34, y + ((h >> 8 & 255) / 255.0 - 0.5) * 0.34) * HALF


class Work:
	var road: PackedVector3Array
	var mine: PackedFloat32Array
	var obs: Array
	var from: float
	var hills: bool
	var box: Rect2
	var level: PackedFloat32Array
	var pen: RefCounted
	var r: RandomNumberGenerator
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var all_road: PackedVector3Array  # (all round the patch; `road`, `mine` and `obs` are those that matter to the plot being drawn)
	var all_mine: PackedFloat32Array
	var all_obs: Array
	var want := 1.0  # of the road point found last
	var own := 0  # the plot's own luck

	## From here on the luck of the plot's thing number k: what stands beside something that has to go stays as it was.
	func luck(k: int) -> void:
		r.seed = hash(Vector2i(own, k))

	## From here on about the plot round c, rad px in reach.
	func about(at_: Vector2, rad: float) -> void:
		var least := INF
		for q in all_road:
			least = minf(least, Vector2(q.x, q.y).distance_to(at_) - q.z)
		road = PackedVector3Array()
		mine = PackedFloat32Array()
		for k in all_road.size():
			var q := all_road[k]
			if Vector2(q.x, q.y).distance_to(at_) - q.z <= least + rad * 2.0:  # (no other can be the nearest from anywhere in it)
				road.append(q)
				mine.append(all_mine[k])
		var near := Rect2(at_, Vector2.ZERO).grow(rad)
		obs = all_obs.filter(func(ob: Array) -> bool: return (ob[0] as Rect2).grow(175.0 if hills else 40.0).intersects(near))

	## How far p is from the nearest road's edge.
	func off(p: Vector2) -> float:
		var best := 1e9
		for k in road.size():
			var q := road[k]
			var d := (p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y)
			var e := best + q.z
			if d < e * e:
				best = sqrt(d) - q.z
				want = mine[k]
		return best

	## [how much of the ground shows at p, how high its hill is there]
	func at(p: Vector2) -> Vector2:
		var d := off(p)
		var a := (smoothstep(from, from + 30.0, d) * 0.5 + smoothstep(from + 60.0, from + 190.0, d) * 0.4) * (1.0 - smoothstep(330.0, REACH, d)) * want
		var up := smoothstep(170.0, 420.0, d) * (1.0 - smoothstep(REACH - 150.0, REACH + 60.0, d)) * want if hills else 0.0
		if a <= 0.0 and up <= 0.0:
			return Vector2.ZERO
		for ob: Array in obs:
			var far := 170.0 if hills else 34.0
			if not (ob[0] as Rect2).grow(far).has_point(p):
				continue
			var how: int = ob[2]
			var dd := away(p, ob)
			match how:
				0:
					up *= smoothstep(10.0, 170.0, dd)
				1:
					a *= smoothstep(0.0, 30.0, dd)
					up *= smoothstep(10.0, 170.0, dd)
				2:
					a *= smoothstep(0.0, 24.0, dd)
					up *= smoothstep(10.0, 170.0, dd)
				3:
					a *= 0.25 + 0.75 * smoothstep(0.0, 34.0, dd)
		return Vector2(a, up * hill(p) if up > 0.0 else 0.0)

	func hill(p: Vector2) -> float:
		var n := 0.5 + 0.26 * sin(p.x * 0.0031 + p.y * 0.0017) + 0.16 * sin(-p.x * 0.0057 + p.y * 0.0049 + 1.7) + 0.08 * sin(p.x * 0.012 - p.y * 0.01)
		return HILL * clampf(n, 0.0, 1.0)

	## How far p is from an obstacle's edge (0: inside it).
	func away(p: Vector2, ob: Array) -> float:
		var poly: PackedVector2Array = ob[1]
		var best := INF
		if int(ob[2]) == 2:
			for k in poly.size() - 1:
				best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, poly[k], poly[k + 1])))
			return maxf(0.0, sqrt(best) - float(ob[3]))
		if Geometry2D.is_point_in_polygon(p, poly):
			return 0.0
		for k in poly.size():
			best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, poly[k], poly[(k + 1) % poly.size()])))
		return sqrt(best)

	## Nothing within `room` of p: no road within `safe`, no plot, no side road, no note.
	func roomy(p: Vector2, room: float, safe := SAFE) -> bool:
		if off(p) < safe + room or want < 0.7:
			return false
		for ob: Array in obs:
			if (ob[0] as Rect2).grow(room).has_point(p) and away(p, ob) < room:
				return false
		return true

	## Whether something h high fits on q: its corners, its sides' middles and its middle are free, and so is what it hides
	## further up the screen (it is drawn under the first row, never over it).
	func fits(q: PackedVector2Array, h: float) -> bool:
		var n := q.size()
		var mid := Vector2.ZERO
		for p in q:
			mid += p / n
		if not roomy(mid, 8.0):
			return false
		for k in n:
			if not roomy(q[k], 8.0) or not roomy((q[k] + q[(k + 1) % n]) * 0.5, 8.0):
				return false
		var up: Vector2 = Ink.away * h * 0.6
		return roomy(mid + up, 6.0, 30.0) and roomy(q[0] + up, 6.0, 30.0) and roomy(q[n / 2] + up, 6.0, 30.0)

	func ground(p: Vector2) -> float:
		var e := ((p - box.position) / box.size * 4.0).clamp(Vector2.ZERO, Vector2(3.999, 3.999))
		var x := int(e.x)
		var y := int(e.y)
		var f := e - Vector2(x, y)
		return lerpf(lerpf(level[y * 5 + x], level[y * 5 + x + 1], f.x), lerpf(level[y * 5 + x + 5], level[y * 5 + x + 6], f.x), f.y)

	## The pen stands at p from here on, as pale as the ground there. Its share of full ink comes back.
	func stand(p: Vector2) -> float:
		var e := at(p)
		pen.level_at(ground(p) + e.y)
		var d := off(p)
		pen.pale = lerpf(0.1, 0.4, smoothstep(180.0, 560.0, d))
		return e.x

	func tri(p: Array, h: Array, col: Array) -> void:
		for k in 3:
			v.append(p[k])
			c.append(col[k])
			uv.append(Vector2(float(h[k]) / 1000.0, 0.0))

	## A pencil line lying on the ground, w wide, as strong as the ground is there; broken where nothing may be drawn.
	func line(a: Vector2, b: Vector2, w: float, col: Color, step := 46.0, clear := 5.0) -> void:
		var n := maxi(1, int(ceil(a.distance_to(b) / step)))
		var s := (b - a).normalized().orthogonal() * (w * 0.85 + 0.5)
		var last := Vector2.ZERO
		var lp := a
		var was := false
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var ok := open(p, clear)
			var e := at(p) if ok else Vector2.ZERO
			if k > 0 and ok and was and (e.x > 0.03 or last.x > 0.03):
				var c0 := Color(col, minf(1.0, col.a * last.x * 1.15))
				var c1 := Color(col, minf(1.0, col.a * e.x * 1.15))
				var ps := [lp - s, p - s, p + s, lp + s]
				var hs := [last.y, e.y, e.y, last.y]
				var ys := [2.0, 2.0, 4.0, 4.0]
				var cs := [c0, c1, c1, c0]
				for q: int in [0, 1, 2, 0, 2, 3]:
					v.append(ps[q])
					c.append(cs[q])
					uv.append(Vector2((float(hs[q]) + 0.6) / 1000.0, ys[q]))
			last = e
			lp = p
			was = ok

	## Whether the ground may be drawn on at p (not on a plot, a side road, the sea or a note).
	func open(p: Vector2, room: float) -> bool:
		for ob: Array in obs:
			if (ob[0] as Rect2).grow(room).has_point(p) and away(p, ob) < room:
				return false
		return true

	## A patch of colour lying on the ground.
	func patch(q: PackedVector2Array, col: Color, lift := 0.3) -> void:
		var hs: Array = []
		var cs: Array = []
		for p in q:
			if not open(p, 4.0):
				return
			var e := at(p)
			hs.append(e.y + lift)
			cs.append(Color(col, col.a * minf(1.0, e.x * 1.1)))
		for k in range(1, q.size() - 1):
			tri([q[0], q[k], q[k + 1]], [hs[0], hs[k], hs[k + 1]], [cs[0], cs[k], cs[k + 1]])


static func _make(j: Dictionary) -> void:
	var w := Work.new()
	w.all_road = j["road"]
	w.all_mine = j["mine"]
	w.all_obs = j["obs"]
	w.box = j["box"]
	w.level = j["level"]
	w.pen = j["pen"]
	w.r = w.pen.r
	w.hills = j["hills"]
	var place: String = j["place"]
	if PLACES.has(place) and not w.all_road.is_empty():
		w.from = PLACES[place]["from"]
		var key: Vector2i = j["key"]
		var plots: Array = []
		for y in 2:
			for x in 2:
				var o := key * 2 + Vector2i(x, y)
				plots.append([o, PackedVector2Array([_node(o.x, o.y, j["seed"]), _node(o.x + 1, o.y, j["seed"]), _node(o.x + 1, o.y + 1, j["seed"]), _node(o.x, o.y + 1, j["seed"])])])
		plots.sort_custom(func(a: Array, b: Array) -> bool: return ((a[1][0] + a[1][2]) as Vector2).dot(Ink.away) > ((b[1][0] + b[1][2]) as Vector2).dot(Ink.away))
		for pl: Array in plots:
			_plot(w, place, pl[0], pl[1], j["seed"])
	j["v"] = w.v
	j["c"] = w.c
	j["uv"] = w.uv


static func _in(q: PackedVector2Array, x: float, y: float) -> Vector2:
	return q[0].lerp(q[1], x).lerp(q[3].lerp(q[2], x), y)


static func _plot(w: Work, place: String, o: Vector2i, q: PackedVector2Array, sd: int) -> void:
	var luck := hash(Vector3i(o.x, o.y, sd + 7))
	w.own = luck
	w.luck(0)
	var mid := (q[0] + q[1] + q[2] + q[3]) * 0.25
	w.about(mid, maxf(maxf(mid.distance_to(q[0]), mid.distance_to(q[1])), maxf(mid.distance_to(q[2]), mid.distance_to(q[3]))) + 90.0)
	var col := _colour(place, luck)
	# the ground: its corners, each with how much it shows, how high it is and how lit
	var P := PackedVector2Array()
	var E := PackedVector2Array()
	var any := false
	for y in N + 1:
		for x in N + 1:
			var p := _in(q, float(x) / N, float(y) / N)
			var e := w.at(p)
			any = any or e.x > 0.01
			P.append(p)
			E.append(e)
	if not any:
		return
	var L := PackedFloat32Array()
	for y in N + 1:
		for x in N + 1:
			if not w.hills:
				L.append(1.0)
				continue
			var p := P[y * (N + 1) + x]  # (of the hill as it is without its edges: neighbours agree)
			var sx := w.hill(p + Vector2(20, 0)) - w.hill(p - Vector2(20, 0))
			var sy := w.hill(p + Vector2(0, 20)) - w.hill(p - Vector2(0, 20))
			L.append(clampf(1.0 + (sx * 0.5 + sy * 0.8) * 0.012 * minf(1.0, E[y * (N + 1) + x].y / 20.0), 0.8, 1.08))
	for y in N:
		for x in N:
			var i := y * (N + 1) + x
			var ids := [i, i + 1, i + N + 2, i + N + 1]
			if E[ids[0]].x + E[ids[1]].x + E[ids[2]].x + E[ids[3]].x < 0.02:
				continue
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				var ps: Array = []
				var hs: Array = []
				var cs: Array = []
				for k: int in t:
					var id: int = ids[k]
					var l := L[id]
					ps.append(P[id])
					hs.append(E[id].y)
					cs.append(Color(minf(1.0, col.r * l), minf(1.0, col.g * l), minf(1.0, col.b * l), E[id].x))
				w.tri(ps, hs, cs)
	match place:
		"highway": _field(w, q, luck)
		"downtown": _town(w, q, luck)
		"suburb": _suburb(w, q, luck)
		"industrial": _works(w, q, o, luck)
		"docks": _port(w, q, luck)


const FIELDS := [Color(0.8, 0.88, 0.62), Color(0.95, 0.87, 0.6), Color(0.74, 0.84, 0.58), Color(0.88, 0.8, 0.66), Color(0.86, 0.9, 0.66), Color(0.93, 0.83, 0.52), Color(0.78, 0.86, 0.66)]
const LEAVES := [Color(0.42, 0.64, 0.34), Color(0.34, 0.56, 0.36), Color(0.56, 0.7, 0.32), Color(0.4, 0.62, 0.46)]
const ROOFS := [Color(0.82, 0.48, 0.36), Color(0.72, 0.42, 0.34), Color(0.52, 0.6, 0.68), Color(0.86, 0.62, 0.42), Color(0.6, 0.56, 0.54)]
const WALLS := [Color(0.95, 0.9, 0.8), Color(0.94, 0.82, 0.66), Color(0.82, 0.88, 0.92), Color(0.92, 0.78, 0.7), Color(0.88, 0.9, 0.78)]
const BOXES := [Color(0.8, 0.42, 0.34), Color(0.36, 0.56, 0.72), Color(0.42, 0.62, 0.48), Color(0.9, 0.68, 0.34), Color(0.72, 0.74, 0.76)]


static func _colour(place: String, luck: int) -> Color:
	match place:
		"highway": return FIELDS[luck % FIELDS.size()]
		"suburb": return [Color(0.83, 0.9, 0.7), Color(0.86, 0.91, 0.72), Color(0.8, 0.88, 0.7)][luck % 3]
		"downtown": return [Color(0.93, 0.9, 0.84), Color(0.9, 0.89, 0.86), Color(0.94, 0.89, 0.8), Color(0.85, 0.9, 0.76) if luck / 11 % 9 == 0 or not More.CITY else Color(0.89, 0.88, 0.89)][luck % 4]
		"industrial": return [Color(0.9, 0.86, 0.78), Color(0.87, 0.85, 0.8), Color(0.91, 0.85, 0.73)][luck % 3]
	return [Color(0.86, 0.88, 0.89), Color(0.89, 0.88, 0.85), Color(0.84, 0.87, 0.89)][luck % 3]


static func _tree(w: Work, p: Vector2, rad: float, kind := 0) -> void:
	if not w.roomy(p, rad * 0.6) or not w.roomy(p + Ink.away * rad * 1.6, rad * 0.5, 40.0):
		return
	if w.stand(p) < 0.12:
		return
	var leaf: Color = LEAVES[w.r.randi() % LEAVES.size()] if kind != 1 else Color(0.32, 0.52, 0.38)
	var pic: Array = [[12, 0], [12, 2], [13, 3]][kind]
	w.pen.sprite(p, 0.0, rad * 3.1, pic[0], pic[1], leaf)


## A field: its furrows, the hedge round it with a tree here and there, bales, a barn.
static func _field(w: Work, q: PackedVector2Array, luck: int) -> void:
	var kind := luck / 7 % 5
	var along := luck / 31 % 2 == 0
	var n := 11 if kind != 2 else 7
	if kind != 4:
		for k in range(1, n):
			var t := (k + w.r.randf_range(-0.12, 0.12)) / n
			var a := _in(q, 0.05, t) if along else _in(q, t, 0.05)
			var b := _in(q, 0.95, t) if along else _in(q, t, 0.95)
			w.line(a, b, 1.0 if kind != 2 else 2.4, Color(0.5, 0.46, 0.34, 0.34) if kind != 2 else Color(0.52, 0.66, 0.36, 0.5), 60.0)
	for e: int in [0, 3]:  # (two of its sides: the others are its neighbours')
		var a := q[e]
		var b := q[1] if e == 0 else q[0]
		w.line(a, b, 3.4, Color(0.42, 0.56, 0.34, 0.75), 36.0, 10.0)
		var many := 5
		for k in many:
			w.luck(100 + e * 10 + k)
			if w.r.randf() < 0.55:
				_tree(w, a.lerp(b, (k + w.r.randf()) / many), w.r.randf_range(7.0, 11.0) if w.r.randf() < 0.7 else w.r.randf_range(13.0, 19.0), 2 if w.r.randf() < 0.6 else 0)
	if kind == 3:
		for k in 5:
			w.luck(200 + k)
			var p := _in(q, w.r.randf_range(0.15, 0.85), w.r.randf_range(0.15, 0.85))
			if w.roomy(p, 10.0, 60.0) and w.stand(p) > 0.15:
				w.pen.sprite(p, 0.0, 20.0, Ink.THINGS, Ink.BALE, Color(0.94, 0.8, 0.46))
	if luck / 97 % 9 == 0:
		var c := _in(q, 0.5, 0.5)
		var u := (q[1] - q[0]).normalized()
		_house(w, Ink._ob(c, u, 34.0, 22.0), 22.0, 16.0, Color(0.74, 0.4, 0.34), Color(0.62, 0.56, 0.52), false)
		for k in 3:
			w.luck(430 + k)
			_tree(w, c + Vector2.from_angle(w.r.randf() * TAU) * w.r.randf_range(48.0, 62.0), w.r.randf_range(12.0, 18.0))


## A house with a pitched roof, or a flat one (rise 0), windows in its walls.
static func _house(w: Work, q: PackedVector2Array, h: float, rise: float, wall: Color, roof: Color, windows := true) -> bool:
	if not w.fits(q, h + rise):
		return false
	var mid := (q[0] + q[2]) * 0.5
	if w.stand(mid) < 0.14:
		return false
	var pen := w.pen
	var s := Ink.SUN * h * 0.5
	w.patch(PackedVector2Array([q[0] + s, q[1] + s, q[2] + s, q[3] + s]), Color(0.2, 0.2, 0.26, 0.16), 0.8)
	for k in 4:
		var a := q[k]
		var b := q[(k + 1) % 4]
		var out := (b - a).orthogonal().normalized()
		if out.dot(a - mid) < 0.0:
			out = -out
		if out.dot(Ink.away) > 0.3:
			continue
		pen.wall(a, b, 0.0, h, out, Ink.WINDOWS if windows else Ink.PLAIN, wall, false)
		pen.stroke(a, a, 0.0, h, Ink.across * 1.3, 0.0, Ink.NO_SIDE, Ink.INK, 1.0)
		pen.stroke(b, b, 0.0, h, Ink.across * 1.3, 0.0, Ink.NO_SIDE, Ink.INK, 1.0)
		pen.stroke(a, b, 0.0, 0.0, Vector2.ZERO, 1.2, Ink.NO_SIDE, Ink.INK, 1.0)
	if rise > 0.0:
		pen.pitched(q, h, rise, roof, 0.0 if w.r.randf() < 0.5 else 0.8, wall, 1.4)
	else:
		pen.quad([q[0], q[1], q[2], q[3]], [h, h, h, h], [q[0] / 200.0, q[1] / 200.0, q[2] / 200.0, q[3] / 200.0], Ink.ROOF, roof, [0.0, 0.0, 0.0, 0.0])
		for k in 4:
			pen.line(q[k], q[(k + 1) % 4], h, h, 1.6, Ink.INK, 2.0)
	return true


## The back street round a plot: half its width, up to the plot's edge.
static func _lane(w: Work, q: PackedVector2Array, half: float, col: Color, dashes := true) -> void:
	var c := (q[0] + q[2]) * 0.5
	for e in 4:
		var a := q[e]
		var b := q[(e + 1) % 4]
		var n := (b - a).orthogonal().normalized()
		if n.dot(c - a) < 0.0:
			n = -n
		var steps := 8  # (short ones: the street stops close to what it meets)
		for k in steps:
			var p0 := a.lerp(b, float(k) / steps)
			var p1 := a.lerp(b, float(k + 1) / steps)
			w.patch(PackedVector2Array([p0, p1, p1 + n * half, p0 + n * half]), col)
		w.line(a + n * half, b + n * half, 1.0, Color(PENCIL, 0.5), 24.0)
		if dashes and e < 2:
			for k in 5:
				w.line(a.lerp(b, (k + 0.3) / 5.0), a.lerp(b, (k + 0.65) / 5.0), 0.8, Color(PENCIL, 0.3), 60.0)


## A row of houses along the plot's side y (0 or 1), with their backs to its middle.
static func _row(w: Work, q: PackedVector2Array, y: float, inset: float, width: Array, deep: Array, gap: Array, make: Callable) -> void:
	var a := _in(q, 0.0, y)
	var b := _in(q, 1.0, y)
	var u := (b - a).normalized()
	var n := u.orthogonal()
	if n.dot((q[0] + q[2]) * 0.5 - a) < 0.0:
		n = -n
	var long := a.distance_to(b) - inset * 2.0
	var x := inset + w.r.randf_range(0.0, 8.0)
	var k := 0
	while x < long + inset - float(width[0]):
		k += 1
		w.luck(300 + k + int(y) * 50)
		var wide := w.r.randf_range(width[0], width[1])
		if x + wide > long + inset:
			break
		var d := w.r.randf_range(deep[0], deep[1])
		var next := x + wide + w.r.randf_range(gap[0], gap[1])
		make.call(PackedVector2Array([a + u * x + n * inset, a + u * (x + wide) + n * inset, a + u * (x + wide) + n * (inset + d), a + u * x + n * (inset + d)]))
		x = next


## The rows of a plot, the one further up the screen first.
static func _rows(q: PackedVector2Array) -> Array:
	return [0.0, 1.0] if ((q[0] + q[1]) - (q[2] + q[3])).dot(Ink.away) > 0.0 else [1.0, 0.0]


static func _town(w: Work, q: PackedVector2Array, luck: int) -> void:
	_lane(w, q, 13.0, Color(0.88, 0.88, 0.91, 0.9))
	var kind := luck / 11 % (9 if More.CITY else 6)
	if kind == 0:  # a small park
		for k in 9:
			w.luck(400 + k)
			_tree(w, _in(q, w.r.randf_range(0.16, 0.84), w.r.randf_range(0.16, 0.84)), w.r.randf_range(11.0, 19.0))
		return
	if More.CITY:  # blocks of flats, wall to wall
		for y: float in _rows(q):
			_row(w, q, y, 18.0, [44.0, 78.0], [44.0, 58.0], [0.0, 7.0], func(f: PackedVector2Array) -> void:
				_house(w, f, w.r.randf_range(42.0, 74.0), 0.0, WALLS[w.r.randi() % WALLS.size()], [Color(0.88, 0.86, 0.8), Color(0.8, 0.82, 0.85), Color(0.9, 0.83, 0.76)][w.r.randi() % 3]))
		return
	for y: float in _rows(q):
		_row(w, q, y, 22.0, [38.0, 62.0], [40.0, 54.0], [3.0, 9.0], func(f: PackedVector2Array) -> void:
			var flat := w.r.randf() < 0.4
			_house(w, f, w.r.randf_range(38.0, 74.0) if flat else w.r.randf_range(26.0, 40.0), 0.0 if flat else w.r.randf_range(15.0, 22.0), WALLS[w.r.randi() % WALLS.size()], Color(0.88, 0.86, 0.8) if flat else ROOFS[w.r.randi() % ROOFS.size()]))
		if y == _rows(q)[0]:
			for k in 3:
				w.luck(420 + k)
				_tree(w, _in(q, (k + w.r.randf_range(0.3, 0.7)) / 3.0, w.r.randf_range(0.46, 0.54)), w.r.randf_range(9.0, 13.0))


static func _suburb(w: Work, q: PackedVector2Array, luck: int) -> void:
	_lane(w, q, 10.0, Color(0.89, 0.88, 0.88, 0.9), false)
	var rows := _rows(q)
	for y: float in rows:
		_row(w, q, y, 30.0, [44.0, 56.0], [34.0, 42.0], [22.0, 34.0], func(f: PackedVector2Array) -> void:
			if _house(w, f, w.r.randf_range(18.0, 24.0), w.r.randf_range(15.0, 20.0), WALLS[w.r.randi() % WALLS.size()], ROOFS[w.r.randi() % ROOFS.size()]):
				var out := (f[0] - f[3]).normalized()
				w.patch(Ink._ob((f[0] + f[1]) * 0.5 + out * 9.0, (f[1] - f[0]).normalized(), 4.0, 9.0), Color(0.93, 0.9, 0.82, 0.9))
			w.luck(500 + int(y) * 50 + int(f[0].x) % 50)
			var side := f[1] + (f[1] - f[0]).normalized() * 14.0
			_tree(w, side.lerp(f[2] + (f[1] - f[0]).normalized() * 14.0, w.r.randf()), w.r.randf_range(8.0, 14.0), [0, 0, 2][w.r.randi() % 3]))
		if y == rows[0]:  # the gardens' hedge between the rows
			w.line(_in(q, 0.1, 0.5), _in(q, 0.9, 0.5), 3.0, Color(0.42, 0.58, 0.36, 0.8), 40.0, 8.0)
			if luck % 3 == 0:
				var p := _in(q, w.r.randf_range(0.3, 0.7), 0.42)
				w.patch(Ink._ob(p, (q[1] - q[0]).normalized(), 13.0, 8.0), Color(0.56, 0.78, 0.86, 1.0), 0.8)


## Halls, tanks and stacks on a paved yard; along every third line of the patchwork a pipe on posts, from hall to hall.
static func _works(w: Work, q: PackedVector2Array, o: Vector2i, luck: int) -> void:
	var u := (q[1] - q[0]).normalized()
	for k in range(1, 4):  # the paving's joints
		w.line(_in(q, k / 4.0, 0.0), _in(q, k / 4.0, 1.0), 0.8, Color(PENCIL, 0.24), 60.0)
		w.line(_in(q, 0.0, k / 4.0), _in(q, 1.0, k / 4.0), 0.8, Color(PENCIL, 0.24), 60.0)
	var pipe := o.y % 3 == 0
	if pipe and ((q[0] + q[1]) - (q[2] + q[3])).dot(Ink.away) > 0.0:
		_pipe(w, q[0], q[1])
	var c := _in(q, 0.5, 0.55)
	match luck / 13 % 5:
		0, 1:  # a hall, its roof in a row of ridges
			var n := 3 if w.r.randf() < 0.5 else 2
			var v := u.orthogonal()
			var order := range(n)
			if v.dot(Ink.away) < 0.0:
				order.reverse()
			var tint: Color = [Color(0.68, 0.74, 0.78), Color(0.86, 0.7, 0.52), Color(0.72, 0.78, 0.7)][w.r.randi() % 3]
			for k: int in range(n - 1, -1, -1) if v.dot(Ink.away) > 0.0 else range(n):
				_house(w, Ink._ob(c + v * (k - (n - 1) * 0.5) * 36.0, u, 62.0, 18.0), 32.0, 13.0, Color(0.88, 0.85, 0.78), tint, false)
		2:  # tanks
			for e: Vector2 in _far_first([Vector2(-34, -30), Vector2(34, -26), Vector2(-28, 34), Vector2(38, 32)], u):
				var p: Vector2 = c + u * e.x + u.orthogonal() * e.y
				if w.fits(Ink.ring(p, 25.0, 6).slice(0, 6), 40.0) and w.stand(p) > 0.14:
					w.patch(PackedVector2Array(Array(Ink.ring(p + Ink.SUN * 16.0, 24.0, 10).slice(0, 10))), Color(0.2, 0.2, 0.26, 0.16), 0.8)
					w.pen.drum(p, 23.0, 0.0, w.r.randf_range(28.0, 42.0), Color(0.9, 0.9, 0.88), Color(0.84, 0.86, 0.88), -Ink.away, 1.5)
		3:  # a chimney beside a low hall
			_stack(w, c - u * 48.0)
			_house(w, Ink._ob(c + u * 20.0, u, 48.0, 30.0), 28.0, 0.0, Color(0.86, 0.62, 0.5), Color(0.84, 0.82, 0.78), true)
		_:  # a fenced yard with containers
			_boxes(w, c, u, 2, 3)


static func _far_first(list: Array, u: Vector2) -> Array:
	list.sort_custom(func(a: Vector2, b: Vector2) -> bool: return (u * a.x + u.orthogonal() * a.y).dot(Ink.away) > (u * b.x + u.orthogonal() * b.y).dot(Ink.away))
	return list


static func _pipe(w: Work, a: Vector2, b: Vector2) -> void:
	var n := 4
	for k in n:
		var p0 := a.lerp(b, float(k) / n)
		var p1 := a.lerp(b, float(k + 1) / n)
		if not w.roomy(p0, 10.0) or not w.roomy(p1, 10.0) or not w.roomy((p0 + p1) * 0.5 + Ink.away * 18.0, 8.0, 40.0) or w.stand((p0 + p1) * 0.5) < 0.14:
			continue
		var s := (b - a).normalized().orthogonal() * 4.0
		w.pen.upright(p0, 0.0, 23.0, 1.6, Ink.across)
		w.pen.upright(p1, 0.0, 23.0, 1.6, Ink.across)
		for e: float in [-1.0, 1.0]:
			w.pen.line(p0 + s * e, p1 + s * e, 24.0, 24.0, 3.0, Color(0.35, 0.36, 0.4), 0.0)
			w.pen.line(p0 + s * e, p1 + s * e, 24.6, 24.6, 1.9, Color(0.82, 0.78, 0.66), 0.0)


static func _stack(w: Work, p: Vector2) -> void:
	if w.fits(Ink.ring(p, 11.0, 6).slice(0, 6), 110.0) and w.stand(p) > 0.14:
		w.pen.drum(p, 9.0, 0.0, 84.0, Color(0.84, 0.56, 0.44), Color(0.4, 0.38, 0.4), -Ink.away, 1.5)
		w.pen.drum(p, 9.2, 84.0, 96.0, Color(0.95, 0.94, 0.9), Color(0.4, 0.38, 0.4), -Ink.away, 1.3)


## Containers side by side, one or two high.
static func _boxes(w: Work, c: Vector2, u: Vector2, rows: int, cols: int) -> void:
	var v := u.orthogonal()
	var all: Array = []
	for y in rows:
		for x in cols:
			all.append(Vector2((x - (cols - 1) * 0.5) * 48.0, (y - (rows - 1) * 0.5) * 30.0))
	for e: Vector2 in _far_first(all, u):
		w.luck(600 + int(e.x * 7.0 + e.y))
		if w.r.randf() < 0.18:
			continue
		var p := c + u * e.x + v * e.y
		var q := Ink._ob(p, u, 21.0, 9.0)
		var high := 1 if w.r.randf() < 0.5 else 2
		if not w.fits(q, high * 18.0) or w.stand(p) < 0.14:
			continue
		w.patch(Ink._ob(p + Ink.SUN * high * 8.0, u, 21.0, 9.0), Color(0.2, 0.2, 0.26, 0.16), 0.8)
		for k in high:
			var tint: Color = BOXES[w.r.randi() % BOXES.size()]
			w.pen.small_box(q, k * 18.0, (k + 1) * 18.0, Ink.RIBS, tint, tint, 1.3)


static func _port(w: Work, q: PackedVector2Array, luck: int) -> void:
	var u := (q[1] - q[0]).normalized()
	_lane(w, q, 13.0, Color(0.76, 0.78, 0.81, 0.7), false)
	w.line(q[0], q[1], 1.6, Color(0.95, 0.8, 0.4, 0.9), 60.0)
	var c := _in(q, 0.5, 0.5)
	match luck / 13 % 4:
		0, 1:
			_boxes(w, c, u, 3, 3)
		2:  # a long shed with a round roof
			var f := Ink._ob(c, u, 62.0, 30.0)
			if w.fits(f, 50.0) and w.stand(c) > 0.14:
				w.patch(Ink._ob(c + Ink.SUN * 18.0, u, 62.0, 30.0), Color(0.2, 0.2, 0.26, 0.16), 0.8)
				w.pen.small_box(f, 0.0, 26.0, Ink.PLAIN, Color(0.86, 0.86, 0.84), Color(0.8, 0.84, 0.86), 1.4)
				w.pen.barrel(f, 26.0, 16.0, Color(0.66, 0.76, 0.82), 1.5, 3)
		_:
			_house(w, Ink._ob(c - u * 26.0, u, 32.0, 40.0), 36.0, 0.0, Color(0.9, 0.84, 0.74), Color(0.84, 0.84, 0.82), true)
			_boxes(w, c + u * 40.0, u.orthogonal(), 1, 2)
