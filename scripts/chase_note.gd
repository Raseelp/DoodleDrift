extends "res://scripts/rush_note.gd"
## The end of a police chase (drawings: phase5-chase, approved 2026-12-23). Caught: the picture goes grey, only the police keep their
## colour. Wrecked: the road driven, from its start to a red cross, the police on the road behind, and the car as it lies.

const Paint = preload("res://scripts/chase_paint.gd")
const PIECES := [[-64, -34, 20], [52, -46, 70], [70, 18, 120], [-46, 48, 10], [14, -78, 40], [86, -14, 0]]

var caught := false
var paint: Paint
var cop: Node2D
var mine := Color.WHITE  # your car's paint


func setup(game: Node, instant: bool, what := "pause", details := {}) -> void:
	caught = details["why"] == "caught"
	super.setup(game, instant, what, details)
	mine = _my_paint()
	if caught:
		paint = Paint.new()
		add_child(paint)
		cop = DrawNode.new()
		cop.draw_fn = _draw_cop
		cop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(cop)
		move_child(ink, -1)
	else:  # (from the bottom left up to the top right)
		if line.size() < 2:  # (over before it had begun)
			line = PackedVector2Array([Vector2.ZERO, Vector2(60, 0)])
		for i in line.size():
			line[i] = line[i].rotated(-0.95)


func _my_paint() -> Color:
	var on := String(Looks.on(g._load(), g.car_id)["paint"])
	return Looks.BODY[g.car_id] if on in ["", Looks.SPECIAL] else Looks.color("paint", on)


func _process(delta: float) -> void:
	super._process(delta)
	if paint == null:
		return
	var a := 0.0
	if not info.has("win"):  # (not on a map's page this one has grown into)
		a = 1.0 if phase != "slowing" else smoothstep(0.0, CRASH_SLOW, t)
	paint.visible = a > 0.0
	cop.visible = a > 0.0
	paint.position = g._on_screen(g.police.at())
	paint.show_at(Time.get_ticks_msec() / 1000.0, g.gauge.pale, a)
	g.police.paint.modulate.a = 1.0 - a
	cop.modulate.a = a
	cop.queue_redraw()


## The police car again, over the grey: as the road's own picture of it lies on the screen.
func _draw_cop(n: Node2D) -> void:
	var p: Vector2 = g.police.at()
	var o: Vector2 = g._on_screen(p)
	var x: Vector2 = (g._on_screen(p + Vector2(20, 0)) - o) / 20.0
	var y: Vector2 = (g._on_screen(p + Vector2(0, 20)) - o) / 20.0
	g.police.cars[0].car.draw_over(n, Transform2D(x, y, o - x * p.x - y * p.y))


func _lost(g_: Node, d: Dictionary) -> Dictionary:
	var best: int = d["best"]
	var got: bool = d["why"] == "caught"
	var sub := "%s points, %.1f km" % [Lino.thousands(int(d["points"])), int(d["m"]) / 1000.0]
	if best > 0 and not d["new_best"]:
		sub += ", best " + Lino.thousands(best)
	return {"ink": not got, "tag": "Police chase" if got else "Over the red line" if d["why"] == "over the red line" else "Off the road",
		"big": "caught" if got else "wrecked", "sub": sub, "bar": Pages.run_bar(g_._load(), g_.earned0)}


func _draw_ink(n: Node2D) -> void:
	super._draw_ink(n)
	if phase == "slowing" and caught:  # (the full ring, and the word over the car)
		g.gauge.draw(n)
		var a := smoothstep(0.1, 0.25, t)
		if a > 0.0:
			Lino.word(n, "caught", g._on_screen(g.pos) + Vector2(0, 20), Lino.INK, 56.0, a)


func _draw_page(n: Node2D, tt: float, taps: Array) -> void:
	super._draw_page(n, tt, taps)
	if info.has("win") or not info["new_best"] or tt < 0.9:
		return
	var s := Pages.sheet(n)
	Pages.put(n, Vector2(528.0 + s["m"], 872.0 - s["d"]), Lino.pop(tt - 0.9, 0.18), deg_to_rad(-7.0))
	Lino.block(n, Rect2(-122, -44, 244, 88), Lino.GOLD, 4, {"n": 3, "line": Lino.INK, "lw": 5.0})
	Lino.text(n, "new best", Vector2(0, 19), 52, Lino.INK, 0)
	Pages.done(n)


func _draw_tag(_n: Node2D, _frame: Rect2, _tt: float) -> void:  # (its page has the usual one)
	pass


func _draw_way(n: Node2D, box: Rect2, tt: float) -> void:
	if caught or line.size() < 2 or box.size.y < 80.0:
		return
	var broke: bool = g.wreck != null and g.wreck.broken
	if broke:  # (the car as it lies has its own place)
		var at := _places(n, box)
		_draw_car(n, at[1], tt)
		box = (at[0] as Rect2).grow(-20.0)
	else:
		box = box.grow_individual(-30.0, -60.0, -60.0, -70.0)  # (room for the pieces, and for the tag at the bottom)
	var lb := Rect2(line[0], Vector2.ZERO)
	for q in line:
		lb = lb.expand(q)
	var k := minf(box.size.x / maxf(lb.size.x, 1.0), box.size.y / maxf(lb.size.y, 1.0))
	var o := box.get_center() - lb.get_center() * k
	var u := smoothstep(0.3, 1.5, tt)
	var p := PackedVector2Array()
	for i in int(line.size() * u):
		p.append(o + line[i] * k)
	if p.size() < 2:
		return
	for w: Array in [[Lino.PAPER, 46.0], [Lino.INK, 36.0]]:
		n.draw_polyline(p, w[0], w[1], true)
		for e: Vector2 in [p[0], p[p.size() - 1]]:
			n.draw_circle(e, float(w[1]) * 0.5, w[0], true, -1.0, true)
	var dash := PackedVector2Array()
	var run := 0.0
	for i in range(1, p.size()):
		run += p[i].distance_to(p[i - 1])
		if fposmod(run, 30.0) < 16.0:
			dash.append(p[i - 1])
			dash.append(p[i])
	if dash.size() >= 2:
		n.draw_multiline(dash, Lino.PAPER, 3.0)
	n.draw_circle(p[0], 11.0, Lino.PAPER, true, -1.0, true)
	if u < 1.0:
		return
	var end := p[p.size() - 1]
	var a := smoothstep(1.5, 1.7, tt)
	var back := 0.0  # the police, a little way behind on that road
	for i in range(p.size() - 1, 0, -1):
		back += p[i].distance_to(p[i - 1])
		if back > 175.0 or i == 1 and back > 90.0:
			var pic := Lino.top_pic(g.police.POLICE)
			if pic != null:
				n.draw_set_transform(p[i - 1], (p[i] - p[i - 1]).angle() + PI * 0.5, Vector2.ONE * 96.0 / maxf(pic.get_width(), pic.get_height()))
				n.draw_texture(pic, -pic.get_size() * 0.5, Color(1, 1, 1, a))
				n.draw_set_transform(Vector2.ZERO)
			break
	for i in (0 if broke else PIECES.size()):
		var e: Array = PIECES[i]
		n.draw_set_transform(end + Vector2(e[0], e[1]) * lerpf(0.3, 1.0, Lino.out3(a)), deg_to_rad(float(e[2])), Vector2(1.15, 1.15))
		if i % 3 == 0:
			n.draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 20, Color(Lino.PAPER, a), 7.0, true)
		else:
			var bit := PackedVector2Array([Vector2(-15, -6), Vector2(13, -9), Vector2(16, 7), Vector2(-11, 9)]) if i % 3 == 1 else PackedVector2Array([Vector2(-19, -3), Vector2(17, -6), Vector2(19, 3), Vector2(-15, 5)])
			n.draw_colored_polygon(bit, Color(mine if i % 2 else Lino.PAPER, a))
	n.draw_set_transform(Vector2.ZERO)
	for q: float in [-1.0, 1.0]:
		n.draw_line(end + Vector2(-26, -26 * q), end + Vector2(26, 26 * q), Lino.RED, 14.0, true)
