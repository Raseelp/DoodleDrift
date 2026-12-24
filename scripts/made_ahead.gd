extends "res://scripts/fx_thread.gd"
## Small things drawn in many strokes (the crowd, the fountain and the pigeons), worked out on another core of the phone and
## drawn in one go in the next frame (docs/perf-60fps-plan.md): draw_multiline is a thing of its own for the engine per stroke.
## The work gets this node and calls shapes() and lines() on it as it would on a canvas; it may only read what the game
## doesn't write meanwhile. Whoever writes to it calls join() first.

const Brush = preload("res://scripts/brush.gd")

var pts := PackedVector2Array()
var cols := PackedColorArray()


func start(work: Callable) -> void:
	join()
	pts = PackedVector2Array()
	cols = PackedColorArray()
	_go(_make.bind(work), true)


func _make(work: Callable) -> void:
	work.call(self)
	made_ = [pts, cols]


## What was worked out last, on c.
func hand(c: CanvasItem) -> void:
	if task_ != -1 and WorkerThreadPool.is_task_completed(task_):
		join()
	if shown_.size() == 2 and (shown_[0] as PackedVector2Array).size() > 2:
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), Brush._count((shown_[0] as PackedVector2Array).size()), shown_[0], shown_[1])


## As Brush.shapes.
func shapes(list: Array) -> void:
	for e: Array in list:
		var p: PackedVector2Array = e[0]
		for k in range(1, p.size() - 1):
			pts.append(p[0])
			pts.append(p[k])
			pts.append(p[k + 1])
			cols.append(e[1])
			cols.append(e[1])
			cols.append(e[1])


## As CanvasItem.draw_multiline.
func lines(segs: PackedVector2Array, col: Color, w: float) -> void:
	add(Brush.line_quads(segs, w), col)


func add(more: PackedVector2Array, col: Color) -> void:
	var same := PackedColorArray()
	same.resize(more.size())
	same.fill(col)
	pts.append_array(more)
	cols.append_array(same)
