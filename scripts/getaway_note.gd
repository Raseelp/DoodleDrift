extends "res://scripts/chase_note.gd"
## The end of a getaway (drawings: phase5-getaways): got away (ui/pages.gd win), or caught or wrecked as in the endless chase, with how far you
## came on the way to the garage over the picture, and the furthest try before that.

const Ways = preload("res://scripts/ui/getaways.gd")
const STRIP := 184.0


func setup(game: Node, instant: bool, what := "pause", details := {}) -> void:
	if details.has("win"):
		details.merge({"why": "", "new_best": false})
	super.setup(game, instant, what, details)


func _lost(g_: Node, d: Dictionary) -> Dictionary:
	if d.has("win"):
		return {}
	var got: bool = d["why"] == "caught"
	return {"ink": not got, "tag": "Getaway %d" % (int(d["which"]) + 1), "big": "caught" if got else "wrecked",
		"sub": "after %s m, %s points" % [Lino.thousands(int(d["got"])), Lino.thousands(int(d["points"]))], "bar": Pages.run_bar(g_._load(), g_.earned0),
		"over": func(n: CanvasItem, tt: float, _low: float) -> void:
			var m: float = Pages.sheet(n)["m"]
			Ways.way(n, Rect2(54.0 - m, 54.0, 540.0 + 2.0 * m, STRIP), tt, {"got": d["got"], "all": d["all"], "best": d["furthest"], "car": d["car"]})}


func _draw_way(n: Node2D, box: Rect2, tt: float) -> void:  # (the road driven, clear of that strip)
	super._draw_way(n, box.grow_individual(0.0, -STRIP + 10.0, 0.0, 0.0), tt)
