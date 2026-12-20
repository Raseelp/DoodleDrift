extends "res://scripts/pause_note.gd"
## The end of a checkpoint rush: how it ended, the stations reached, the whole way driven as one line with each stop on it, the
## distance and the time, the best. Holding goes again, as after any run (pause_note.gd).

const WAY := Vector2(430.0, 250.0)

var line := PackedVector2Array()
var stops: Array = []  # [place on the line, name]


func setup(game: Node, instant: bool, what := "pause", details := {}) -> void:
	super.setup(game, instant, what, details)
	note = Vector2(minf(560.0, size.x - 60.0), 870.0 if g.WITH["continue"] else 800.0)
	var way: PackedVector2Array = g.whole
	if way.size() < 2:
		return
	# turned so that it runs from left to right, then made to fit
	var turn := -(way[way.size() - 1] - way[0]).angle()
	var p := PackedVector2Array()
	var every := maxi(1, way.size() / 260)
	for i in range(0, way.size(), every):
		p.append(way[i].rotated(turn))
	p.append(way[way.size() - 1].rotated(turn))
	var box := Rect2(p[0], Vector2.ZERO)
	for q in p:
		box = box.expand(q)
	var k := minf(minf(WAY.x, note.x - 60.0) / maxf(box.size.x, 1.0), WAY.y / maxf(box.size.y, 1.0))
	for q in p:
		line.append((q - box.get_center()) * k)
	for i in g.legs.size():
		stops.append([line[clampi(int(g.whole_at[i] / float(every)), 0, line.size() - 1)], g.legs[i]["name"]])


func _carry_on() -> void:
	if phase != "frozen" or t < CRASH_WAIT:
		return
	fingers.clear()
	g.carry_on()
	_resume()
	g.hold_lock = true


func _draw_crash(n: Node2D, tt: float) -> void:
	n.modulate.a = 1.0 - smoothstep(0.0, 0.25, t) if phase == "resuming" else 1.0  # (going on)
	var font: Font = g.ui_font()
	var cx := note_at.x + note.x * 0.5
	var y0 := note_at.y
	var grey := Color(PENCIL, 0.55)
	_centred(n, font, info["why"], cx, y0 + 46.0, 30, smoothstep(0.1, 0.45, tt), grey)
	var many: int = info["stations"]
	var s := str(many)
	_centred(n, font, s, cx, y0 + 152.0, 108, smoothstep(0.3, 0.6, tt), PENCIL)
	_centred(n, font, "station" if many == 1 else "stations", cx, y0 + 190.0, 30, smoothstep(0.45, 0.75, tt), grey)
	if info["new_best"]:
		var u := smoothstep(0.8, 1.15, tt)
		var ring := PackedVector2Array()
		for i in int(1 + 36 * u):
			var a := -2.6 + TAU * 1.08 * i / 36.0
			ring.append(Vector2(cx, y0 + 116.0) + Vector2(cos(a) * 84.0, sin(a) * 62.0) * (1.0 + 0.04 * i / 36.0))
		if ring.size() > 1:
			n.draw_polyline(ring, RED, 3.0, true)
		_centred(n, font, "new best!", cx, y0 + 234.0, 32, u, RED)
	elif int(info["best"]) + int(info["best_m"]) > 0:
		_centred(n, font, ("best %d, " % int(info["best"]) if int(info["best"]) > 0 else "best ") + _thousands(int(info["best_m"])) + " m", cx, y0 + 232.0, 28, smoothstep(0.7, 1.0, tt), grey)
	# the way, drawn from its start to where it ended
	var o := Vector2(cx, y0 + 392.0)
	var u := smoothstep(0.5, 1.7, tt)
	var p := PackedVector2Array()
	for i in int(line.size() * u):
		p.append(o + line[i])
	if p.size() > 1:
		n.draw_polyline(p, Color(0.36, 0.52, 0.86, 0.25), 11.0, true)
		n.draw_polyline(p, PENCIL, 3.0, true)
		n.draw_arc(p[0], 5.0, 0.0, TAU, 16, PENCIL, 2.4, true)
	var taken: Array = []
	for i in stops.size():
		var a := smoothstep(0.7 + i * 0.12, 0.9 + i * 0.12, tt)
		if a <= 0.0:
			continue
		var at: Vector2 = o + stops[i][0]
		n.draw_circle(at, 7.0, Color(RED, a))
		n.draw_arc(at, 7.0, 0.0, TAU, 18, Color(PENCIL, a), 1.8, true)
		var w := font.get_string_size(stops[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		for spot: Vector2 in [Vector2(-w * 0.5, -14.0), Vector2(-w * 0.5, 30.0), Vector2(13.0, 7.0), Vector2(-w - 13.0, 7.0)]:  # (where it fits)
			var r := Rect2(at + spot + Vector2(0.0, -18.0), Vector2(w, 22.0))
			if r.position.x < note_at.x or r.end.x > note_at.x + note.x or taken.any(func(q: Rect2) -> bool: return q.intersects(r)):
				continue
			taken.append(r)
			n.draw_string_outline(font, at + spot, stops[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(PAPER, 0.8 * a))
			n.draw_string(font, at + spot, stops[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(PENCIL, 0.85 * a))
			break
		taken.append(Rect2(at - Vector2(8, 8), Vector2(16, 16)))
	if u >= 1.0 and line.size() > 1:  # where it ended
		var e := o + line[line.size() - 1]
		for q: float in [-1.0, 1.0]:
			n.draw_line(e + Vector2(-7, -7 * q), e + Vector2(7, 7 * q), RED, 3.4, true)
	var secs: float = info["t"]
	var stats := [[_thousands(int(info["m"])) + " m", "distance"], ["%d:%02d" % [int(secs / 60.0), int(secs) % 60], "time"]]
	var rv := smoothstep(1.0, 1.4, tt)
	for k in 2:
		var sx := cx + (k - 0.5) * 210.0
		_centred(n, font, stats[k][0], sx, y0 + 594.0, 38, rv, PENCIL)
		_centred(n, font, stats[k][1], sx, y0 + 622.0, 20, rv, grey)
	var hy := y0 + 704.0
	var hold_text := "hold to drive again"
	var hw := font.get_string_size(hold_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	_centred(n, font, hold_text, cx, hy, 44, smoothstep(1.1, 1.5, tt), PENCIL if tt >= CRASH_WAIT else Color(PENCIL, 0.5))
	if held > 0.0:
		var h := held / HOLD
		_pencil(n, [Vector2(cx - hw * 0.5 - 2, hy + 10), Vector2(cx - hw * 0.5 + hw * h * 0.5, hy + 13), Vector2(cx - hw * 0.5 + hw * h, hy + 9)], 3.4, 1.0, 40)
	if g.WITH["continue"]:
		var cy := y0 + 840.0
		var cv := smoothstep(1.3, 1.7, tt)
		var cw := font.get_string_size("continue", HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		_centred(n, font, "continue", cx, cy, 34, cv, Color(PENCIL, 0.8))
		_pencil(n, [Vector2(cx - cw * 0.5, cy + 8), Vector2(cx + cw * 0.5, cy + 6)], 2.0, cv * 0.7, 43)
		if cv > 0.0:
			words.append([Rect2(cx - cw * 0.5 - 30.0, cy - 42.0, cw + 60.0, 64.0), _carry_on])
	var my := y0 + 772.0
	var hv := smoothstep(1.3, 1.7, tt)
	if hv > 0.0:
		var mw := font.get_string_size("home", HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		_centred(n, font, "home", cx, my, 34, hv, Color(PENCIL, 0.8))
		_pencil(n, [Vector2(cx - mw * 0.5, my + 8), Vector2(cx + mw * 0.5, my + 6)], 2.0, hv * 0.7, 41)
		words.append([Rect2(cx - mw * 0.5 - 30.0, my - 46.0, mw + 60.0, 70.0), func(): g._home()])
