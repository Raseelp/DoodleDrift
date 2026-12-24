extends Node2D
## What a trail or the tyres' smoke works out each frame, done on another core of the phone while the game goes on
## (docs/perf-60fps-plan.md): moving what is in the air, and making the triangles. The drawing itself only hands them over.
##
## step() on the game's own thread starts it (_go); whatever touches the effect next (emit, step) waits for it first (join). If it
## isn't ready when the frame is drawn, the last one is drawn once more and nobody waits.
## What the work reads of the game (the camera's turn, the cars) is copied before it starts, so that it never changes under it.

const Wash = preload("res://scripts/wash.gd")
## Speed switch. False: all of it on the game's own thread, as it was.
const THREAD := true

var task_ := -1
var late_ := false  # it wasn't ready when it was to be drawn
var made_: Array = []  # what the work has made,
var shown_: Array = []  # and what is drawn: [indices, points, colours, picture places]
var box_ := Rect2()  # where its things were when they were last moved (no size: nowhere yet)
var near_: Array = []  # the cars that come through them now,
var own_: Wash.Car  # and its own (null: no race)
var rot_ := 0.0  # how the camera is turned


func _go(work: Callable, much: bool) -> void:
	if THREAD and much:
		task_ = WorkerThreadPool.add_task(work, true)
	else:
		work.call()
		_done()


## Nothing of it is being worked on any more.
func join() -> void:
	if task_ != -1:
		WorkerThreadPool.wait_for_task_completion(task_)
		task_ = -1
		_done()


## The work is there: from now on it is what is drawn.
func _done() -> void:
	shown_ = made_


## Before it is drawn: taken if it is ready.
func _arrive() -> void:
	if task_ != -1:
		if WorkerThreadPool.is_task_completed(task_):
			join()
		else:
			late_ = true


## In a frame in which it isn't stepped (rival.gd: every other one): what wasn't ready is drawn now.
func catch_up() -> void:
	if late_:
		late_ = false
		queue_redraw()


func _look(cars: Array, mine: int) -> void:
	near_ = []
	own_ = null
	if cars.is_empty():
		return
	own_ = cars[mine].copy()
	var box := box_
	if own_.p != Vector2.INF:  # (what is new since then is behind its own car)
		box = Rect2(own_.p, Vector2.ONE) if box == Rect2() else box.expand(own_.p)
	if box != Rect2():
		for c: Wash.Car in Wash.near(cars, mine, box.grow(40.0)):  # (they have moved on a little since)
			near_.append(c.copy())


func _put(tex: Texture2D) -> void:
	_arrive()
	if shown_.size() == 4 and not (shown_[1] as PackedVector2Array).is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), shown_[0], shown_[1], shown_[2], shown_[3], PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


func _exit_tree() -> void:
	join()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and task_ != -1:
		WorkerThreadPool.wait_for_task_completion(task_)
		task_ = -1
