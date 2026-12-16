extends Node2D
## The Kaze's own trail: as it slides, flecks of its own paint (teal, cream, coral, now and then a dot of ink)
## flick off the rear tyres, skid along the page and fade.

const TyreFx = preload("res://scripts/tyre_fx.gd")
const INK := Color(0.15, 0.15, 0.19)
const PAINTS := [Color(0.15, 0.42, 0.5), Color(0.95, 0.9, 0.78), Color(0.94, 0.42, 0.3)]
const MAX_FLECKS := 90

var flecks: Array = []  # {p, v, born, life, r, col}
var now := 0.0
var facc := 0.0
var density := 1.0  # the graphics setting: half on Low
var rng := RandomNumberGenerator.new()


## Called every frame while it drives: the rears' contact points, how fast and how sideways.
func emit(delta: float, vdir: float, speed: float, slip: float, top: float, rears: Array) -> void:
	var go := clampf(speed / maxf(1.0, top * 0.45), 0.0, 1.0)
	var drift := clampf((slip - 0.15) / 0.5, 0.0, 1.0) * go
	facc += delta * density * drift * 46.0
	while facc >= 1.0:
		facc -= 1.0
		if flecks.size() >= MAX_FLECKS:
			facc = 0.0
			break
		var w: Vector2 = rears[rng.randi() % rears.size()]
		flecks.append({"p": w, "v": Vector2.from_angle(vdir + PI + rng.randf_range(-0.9, 0.9)) * rng.randf_range(60.0, 170.0),
			"born": now, "life": rng.randf_range(0.8, 1.5), "r": rng.randf_range(2.0, 4.6), "col": PAINTS[rng.randi() % 3] if rng.randf() < 0.85 else INK})


func step(delta: float) -> void:
	now += delta
	if flecks.is_empty():
		return
	var stop := exp(-delta * 6.0)  # (they skid to a stop on the page)
	var i := flecks.size() - 1
	while i >= 0:
		var p: Dictionary = flecks[i]
		if now - float(p["born"]) >= float(p["life"]):
			flecks[i] = flecks[-1]
			flecks.pop_back()
		else:
			p["p"] += p["v"] * delta
			p["v"] *= stop
		i -= 1
	queue_redraw()  # (once more after the last one goes, so it's wiped)


func _draw() -> void:
	var dot: Texture2D = TyreFx.sprites["rubber"]  # (a picture, so that all the flecks go in one draw: circles took one each)
	for p in flecks:
		var t := (now - float(p["born"])) / float(p["life"])
		var col: Color = p["col"]
		col.a = 0.85 * (1.0 - smoothstep(0.55, 1.0, t))
		var r: float = p["r"]
		var at: Vector2 = p["p"]
		var half := Vector2.ONE * r * 1.15  # (its edge is soft)
		draw_texture_rect(dot, Rect2(at - half, half * 2.0), false, col)
		at += Vector2(r * 0.3, -r * 0.3)
		draw_texture_rect(dot, Rect2(at - half * 0.45, half * 0.9), false, Color(col.lightened(0.35), col.a * 0.7))  # (the wash lighter where it's thin)
