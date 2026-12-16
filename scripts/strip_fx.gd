extends Node2D
## What the tyres lay on the road in long strips (the Doro's mud: mud_fx.gd, the Hayate's rubber: slick_fx.gd). Kept in
## short lengths, each a drawing of its own: every frame only the newest is drawn again, and two of the older ones in
## turn (they change slowly), so a long trail costs no more than a short one.

const LENGTH := 10  # places in one length
const FAR := 640.0

var g: Node
var lengths: Array = []  # {item, row: its places, far: cleared, being off the screen}, oldest first
var head := {}  # the newest end, at the car: a place not laid yet
var run := {}  # the slide being laid: {t: when it last was, long: how long it is, ends: where each strip of it starts and stops}
var head_w := 0.0
var head_t := -1.0
var now := 0.0
var density := 1.0
var turn := 0
var made := 0


## A trail's own: how long a place lasts, how far apart they are, and its picture of one length.
func _life() -> float:
	return 1.0


func _gap() -> float:
	return 10.0


func _ends() -> PackedFloat32Array:
	return PackedFloat32Array()


func _lay(_item: RID, _row: Array) -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for s: Dictionary in lengths:
			RenderingServer.free_rid(s["item"])
		lengths.clear()


func _new_item(order: int) -> RID:
	var item := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, get_canvas_item())
	RenderingServer.canvas_item_set_use_parent_material(item, true)  # (the road's: it follows the hills)
	RenderingServer.canvas_item_set_default_texture_repeat(item, RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_ENABLED)
	RenderingServer.canvas_item_set_draw_index(item, order)
	return item


func places() -> int:
	var n := 0
	for s: Dictionary in lengths:
		n += (s["row"] as Array).size()
	return n


## A step further: its two rear tyres (right, left), the way it goes, how strong the mark is (0..1).
func _on(vdir: float, tyres: Array, strong: float, quick: float) -> void:
	var at: Vector2 = (tyres[0] as Vector2).lerp(tyres[1], 0.5)
	var fresh := now - head_t > 0.12 or lengths.is_empty()  # (a new one: not joined to the last)
	head_t = now
	if fresh:
		run = {"long": 0.0, "ends": _ends()}
	run["t"] = now
	var last: Dictionary = {} if fresh else lengths[-1]["row"][-1]
	var gone := 0.0 if fresh else at.distance_to(last["p"])
	var d := 0.0 if fresh else float(last["d"]) + gone
	run["long"] = d
	var n := Vector2.from_angle(vdir).orthogonal()
	if gone > 2.0:
		n = (at - (last["p"] as Vector2)).normalized().orthogonal()
	elif not fresh:
		n = last["n"]
	head = {"p": at, "r": tyres[0], "l": tyres[1], "n": n, "born": now, "w": head_w, "at": randf() * 256.0 if fresh else float(last["at"]) + gone, "run": run, "d": d}
	if not fresh and gone < _gap() / maxf(density, 0.7):
		return
	head_w = 0.0 if fresh else move_toward(head_w, strong, quick)
	head["w"] = head_w
	if fresh or (lengths[-1]["row"] as Array).size() > LENGTH:
		made += 1
		lengths.append({"item": _new_item(made), "row": [] if fresh else [last], "far": false})
	(lengths[-1]["row"] as Array).append(head)


func step(delta: float) -> void:
	now += delta
	while not lengths.is_empty() and now - float(lengths[0]["row"][-1]["born"]) >= _life():
		RenderingServer.free_rid(lengths[0]["item"])
		lengths.pop_front()
	if lengths.is_empty():
		return
	var old := lengths.size() - 1
	_again(lengths[old], now - head_t < 0.05)
	for k in mini(2, old):
		turn = (turn + 1) % old
		_again(lengths[turn], false)


func _again(s: Dictionary, live: bool) -> void:
	var row: Array = s["row"]
	var far := minf((row[0]["p"] as Vector2).distance_squared_to(g.pos), (row[-1]["p"] as Vector2).distance_squared_to(g.pos)) > FAR * FAR
	if far and s["far"]:
		return
	s["far"] = far
	RenderingServer.canvas_item_clear(s["item"])
	if far:
		return
	if live and (row[-1]["p"] as Vector2).distance_to(head["p"]) > 0.5:
		row = row.duplicate()
		row.append(head)
	if row.size() > 1:
		_lay(s["item"], row)


## How strong it is `d` px from one of its ends, that starts `from` px in and takes `over` px to come up.
func _end(d: float, from: float, over: float, reach: float) -> float:
	return smoothstep(from * reach, (from + over) * reach + 1.0, d)
