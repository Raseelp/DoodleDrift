extends RefCounted
## How to steer, once: on the first drive a line and a fingertip on each side with an arrow outwards, breathing by turns. The
## first touch on either side and it is gone for good ([ui] hint_done in the save). The settings' "how to steer" brings it
## back for the next drive. The lap never waits for it.

var g: Node2D  # drift.gd
var on := false  # still to be shown
var asked := false  # (the save has been read)
var from := -1.0  # when the drive began
var touched := -1.0  # the first touch,
var side := -1  # and its side


func _init(game: Node2D) -> void:
	g = game


static func again(cfg: ConfigFile) -> void:
	cfg.set_value("ui", "hint_done", false)


func draw(n: Node2D) -> void:
	if g.state != "play" or asked and not on:
		return
	if not asked:
		asked = true
		var cfg: ConfigFile = g._load()
		# (a save from before this hint that has points in it: they know how to steer)
		on = not bool(cfg.get_value("ui", "hint_done", int(cfg.get_value("points", "earned", 0)) > 0))
		from = g.clock
		if not on:
			return
	var t: float = g.clock - from
	if touched < 0.0 and t > 0.4 and g.overlay == null:
		var s: int = g._input_side()
		if s != 0:
			touched = g.clock
			side = s
			var cfg: ConfigFile = g._load()
			cfg.set_value("ui", "hint_done", true)
			cfg.save(g.SAVE)
	var a := Lino.out3((t - 0.4) / 0.4)
	if touched >= 0.0:
		var gone: float = g.clock - touched
		if gone > 0.6:
			on = false
			return
		a *= 1.0 - clampf((gone - 0.25) / 0.35, 0.0, 1.0)
	if a <= 0.0:
		return
	var v: Vector2 = g.view
	var d: float = 1600.0 - (v.y - Lino.safe_bottom(n)) + float(g.hud_foot)
	var x := v.x * 0.5 - 360.0
	Lino.block(n, Rect2(x + 110, 1064 - d, 500, 92), Color(Lino.PAPER, a), 5, {"line": Color(Lino.INK, a), "lw": 5.0, "n": 0})
	Lino.text(n, "hold a side to steer", Vector2(x + 360, 1127 - d), Lino.fit("hold a side to steer", 54, 440), Color(Lino.INK, a), 0)
	_finger(n, Vector2(minf(x + 196, v.x * 0.27), 1360 - d), -1, t, a)
	_finger(n, Vector2(maxf(x + 524, v.x * 0.73), 1360 - d), 1, t + 0.9, a)


func _finger(n: Node2D, c: Vector2, d: int, t: float, a: float) -> void:
	var b := fposmod(t, 1.8) / 1.8
	var q := 0.5 - 0.5 * cos(t * 3.49)
	var held := touched >= 0.0 and side == d
	var o := a * 0.86
	n.draw_arc(c, 44.0 + 46.0 * Lino.out3(b), 0.0, TAU, 40, Color(Lino.INK, 0.6 * (1.0 - b) * a), 5.0, true)
	n.draw_circle(c, 44.0, Color(Lino.PAPER, 0.6 * o), true, -1.0, true)
	n.draw_arc(c, 44.0, 0.0, TAU, 40, Color(Lino.PAPER, o), 13.0, true)
	n.draw_arc(c, 44.0, 0.0, TAU, 40, Color(Lino.INK, o), 6.0, true)
	n.draw_circle(c, 17.0 if held else 19.0 + 5.0 * q, Color(Lino.RED if held else Lino.INK, o), true, -1.0, true)
	# the curved arrow outwards
	var s := c + Vector2(d * (26.0 + 8.0 * q), -88.0)
	var e := s + Vector2(d * 86.0, -80.0)
	var m := s + Vector2(d * 8.0, -74.0)
	var p := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		p.append(s.lerp(m, u).lerp(m.lerp(e, u), u))
	var h := PackedVector2Array([e + Vector2(-d * 8.0, -34.0), e + Vector2(d * 30.0, -2.0), e + Vector2(0, 38.0)])
	for l: Array in [[Lino.PAPER, 24.0], [Lino.INK, 11.0]]:
		for pts: PackedVector2Array in [p, h]:
			n.draw_polyline(pts, Color(l[0], o), l[1], true)
			for end: Vector2 in [pts[0], pts[pts.size() - 1]]:
				n.draw_circle(end, float(l[1]) * 0.5, Color(l[0], o), true, -1.0, true)
