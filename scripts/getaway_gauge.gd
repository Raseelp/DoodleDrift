extends "res://scripts/chase_gauge.gd"
## The police chase's screen in a getaway (drawings: phase5-getaways): under the points a small garage, how many metres it still is, and how much
## of the way is behind you, instead of the distance and the time.

const Ways = preload("res://scripts/ui/getaways.gd")
const CUTS := 12


func step(delta: float) -> void:
	super.step(delta)
	if not g.got_in:
		return
	for k: String in parts:  # (the ring has nothing more to say; the points stay until the door is down)
		(parts[k][0] as Node2D).visible = k in ["head", "points"] and g.shut_t <= 0.0


func _under() -> Array:
	return [g.left_m(), roundi(100.0 * g.far_m() / float(g.all_m()))]


func _draw_under(n: Node2D, t: float) -> void:
	Ways.door(n, Vector2(44, t + 148), 38, 1)
	Lino.text(n, Lino.thousands(g.left_m()) + " m", Vector2(94, t + 182), 38)
	Lino.cuts(n, 254, t + 154, 180, 24, CUTS, CUTS * g.far_m() / float(g.all_m()), Lino.GOLD)
