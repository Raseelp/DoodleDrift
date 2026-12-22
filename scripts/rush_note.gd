extends "res://scripts/pause_note.gd"
## The end of a checkpoint rush: how it ended, the stations reached, the whole way driven as one line with each stop on it, the
## distance and the time, the best. "again" goes again, as after any run (pause_note.gd).

const WAY := Vector2(430.0, 250.0)

var line := PackedVector2Array()
var stops: Array = []  # [place on the line, name]


func setup(game: Node, instant: bool, what := "pause", details := {}) -> void:
	details["lost"] = _lost(game, details)
	super.setup(game, instant, what, details)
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
	g.carry_on()
	_count()


func _tap(what: String) -> Callable:
	if what == "continue":
		return _carry_on
	return super._tap(what)


## The page (ui/pages.gd lost) with the whole way drawn in the ink frame: from its start to where it ended, each station on it.
func _draw_page(n: Node2D, tt: float, taps: Array) -> void:
	if info.has("win"):  # (its points opened a map, and this page has grown into that map's)
		super._draw_page(n, tt, taps)
		return
	var frame := Pages.lost(n, tt, info["lost"], taps, tap)
	_draw_way(n, frame.grow(-40.0), tt)
	if g.WITH["continue"]:  # (a test switch)
		var cr := Rect2(frame.end.x - 330.0, frame.position.y + 14.0, 200.0, 72.0)
		Lino.button(n, cr, "continue", {"c": Lino.PAPER, "s": 65})
		taps.append([cr, "continue"])


static func _lost(g: Node, info: Dictionary) -> Dictionary:
	var many: int = info["stations"]
	var best: int = info["best"]
	var why := String(info["why"])
	var m := int(info["m"])
	var d := {"ink": true, "tag": why.substr(0, 1).to_upper() + why.substr(1), "bar": Pages.run_bar(g._load(), g.earned0)}
	var far: float = g.gauge.far
	if many == 0:
		d["big"] = "%s m" % Lino.thousands(m)
		d["sub"] = "first station at %s m" % Lino.thousands(int(round((m + far) / 10.0)) * 10) if far < 1e6 else "no station yet"
		return d
	d["big"] = "%d station%s" % [many, "" if many == 1 else "s"]
	if info["new_best"] or best + int(info["best_m"]) == 0:
		d["sub"] = "new best, %s m" % Lino.thousands(m)
	elif why == "out of petrol" and far < 400.0:
		d["sub"] = "%d m short of the next one" % (int(round(far / 10.0)) * 10)
	else:
		d["sub"] = "your best is %d station%s" % [best, "" if best == 1 else "s"]
	return d


func _draw_way(n: Node2D, box: Rect2, tt: float) -> void:
	if line.size() < 2 or box.size.y < 80.0:
		return
	var lb := Rect2(line[0], Vector2.ZERO)
	for q in line:
		lb = lb.expand(q)
	box.size.y -= 60.0  # (the tag at the bottom left)
	var k := minf(box.size.x / maxf(lb.size.x, 1.0), box.size.y / maxf(lb.size.y, 1.0))
	var o := box.get_center() - lb.get_center() * k
	var u := smoothstep(0.3, 1.5, tt)
	var p := PackedVector2Array()
	for i in int(line.size() * u):
		p.append(o + line[i] * k)
	if p.size() > 1:
		n.draw_polyline(p, Lino.PAPER, 34.0, true)
		n.draw_polyline(p, Lino.INK, 26.0, true)
		var dash := PackedVector2Array()  # the middle line, dashed
		var run := 0.0
		for i in range(1, p.size()):
			run += p[i].distance_to(p[i - 1])
			if fposmod(run, 30.0) < 16.0:
				dash.append(p[i - 1])
				dash.append(p[i])
		if dash.size() >= 2:
			n.draw_multiline(dash, Lino.PAPER, 3.0)
	var taken: Array = []
	for i in stops.size():
		var a := smoothstep(0.7 + i * 0.12, 0.9 + i * 0.12, tt)
		if a <= 0.0 or float(i + 1) / stops.size() > u + 0.02 and u < 1.0:
			continue
		var at: Vector2 = o + stops[i][0] * k
		n.draw_circle(at, 13.0, Color(Lino.GOLD, a))
		var nm: String = stops[i][1]
		var w := Lino.width(nm, 30)
		for spot: Vector2 in [Vector2(20, 10), Vector2(-w - 20, 10), Vector2(-w * 0.5, -22), Vector2(-w * 0.5, 46)]:  # (where it fits)
			var r := Rect2(at + spot + Vector2(0, -26), Vector2(w, 30))
			if r.position.x < box.position.x - 30 or r.end.x > box.end.x + 30 or taken.any(func(q: Rect2) -> bool: return q.intersects(r)):
				continue
			taken.append(r)
			Lino.text_edged(n, nm, at + spot, 30, Color(Lino.PAPER, a), Color(Lino.INK, a), 8)
			break
		taken.append(Rect2(at - Vector2(14, 14), Vector2(28, 28)))
	if u >= 1.0:  # where it ended
		var e := o + line[line.size() - 1] * k
		for q: float in [-1.0, 1.0]:
			n.draw_line(e + Vector2(-16, -16 * q), e + Vector2(16, 16 * q), Lino.RED, 9.0)
