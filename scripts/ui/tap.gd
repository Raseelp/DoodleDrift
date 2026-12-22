extends RefCounted
## A tap on a button: the finger goes down on it and comes up on it, having hardly moved. Every page's buttons go by this
## (Raseel, 2026-12-22: taps only, nothing is held but the steering).

const MOVED := 24.0  # px a finger may wander and still be tapping

var finger := -1
var from := Vector2.ZERO
var on := Rect2()  # the button it went down on


## A touch, with the buttons as they are now ([Rect2, Callable], the last one drawn on top). What to call, if that was a tap.
func event(e: InputEvent, hits: Array, grow := 10.0) -> Callable:
	if e is InputEventScreenTouch:
		if e.pressed:
			if finger < 0:
				var h := at(hits, e.position, grow)
				if not h.is_empty():
					finger = e.index
					from = e.position
					on = h[0]
		elif e.index == finger:
			finger = -1
			if e.canceled or e.position.distance_to(from) > MOVED:
				return Callable()
			var h := at(hits, e.position, grow)
			if not h.is_empty() and (h[0] as Rect2).get_center().distance_to(on.get_center()) < 60.0:
				return h[1]
	elif e is InputEventScreenDrag and e.index == finger and e.position.distance_to(from) > MOVED:
		finger = -1
	return Callable()


## Whether a finger is on this button now (it is drawn darker).
func holds(r: Rect2) -> bool:
	return finger >= 0 and r.get_center().distance_to(on.get_center()) < 60.0


func drop() -> void:
	finger = -1


static func at(hits: Array, p: Vector2, grow := 10.0) -> Array:
	for i in range(hits.size() - 1, -1, -1):
		if (hits[i][0] as Rect2).grow(grow).has_point(p):
			return hits[i]
	return []
