extends "res://scripts/pause_note.gd"
## The end of a checkpoint rush (drawings: phase5-rush, approved 2026-12-24): how it ended as a big tag, the stations reached, the whole way
## driven as one line with each stop on it, the car as it lies when it broke, the distance and the best. "again" goes again, as after any run (pause_note.gd).

const Gauge = preload("res://scripts/rush_gauge.gd")
const WAY := Vector2(430.0, 250.0)
const TO_FIRST := true

var line := PackedVector2Array()
var stops: Array = []  # places on the line, by their number in it
var ahead := PackedVector2Array()  # the road from there to the first station
var glow: GradientTexture2D


func setup(game: Node, instant: bool, what := "pause", details := {}) -> void:
	details["lost"] = _lost(game, details)
	super.setup(game, instant, what, details)
	var way: PackedVector2Array = g.whole.duplicate()
	if way.size() < 2:
		way = PackedVector2Array([g.pos - Vector2.from_angle(g.vdir) * 60.0, g.pos])
	var next := PackedVector2Array()  # (no station reached: the road on to the first is drawn too)
	if info.get("stations", 1) == 0 and TO_FIRST and g.WITH["stations"]:
		var st: Dictionary = g.stops.ahead()
		var to: float = float(st["at"]) if not st.is_empty() else g.lens[-1]
		for i in range(g.progress_i, g.road.size(), 6):
			if g.lens[i] > to:
				break
			next.append(g.road[i])
	# turned so that it runs from left to right, then made to fit
	var last: Vector2 = next[next.size() - 1] if next.size() > 1 else way[way.size() - 1]
	var turn := -(last - way[0]).angle()
	var p := PackedVector2Array()
	var every := maxi(1, way.size() / 260)
	for i in range(0, way.size(), every):
		p.append(way[i].rotated(turn))
	p.append(way[way.size() - 1].rotated(turn))
	var q := PackedVector2Array()
	for at in next:
		q.append(at.rotated(turn))
	var box := _box(p + q)
	var k := minf(WAY.x / maxf(box.size.x, 1.0), WAY.y / maxf(box.size.y, 1.0))
	for at in p:
		line.append((at - box.get_center()) * k)
	for at in q:
		ahead.append((at - box.get_center()) * k)
	for i in g.legs.size():
		stops.append(clampi(int(g.whole_at[i] / float(every)), 0, line.size() - 1))


static func _box(p: PackedVector2Array) -> Rect2:
	var b := Rect2(p[0], Vector2.ZERO)
	for q in p:
		b = b.expand(q)
	return b


func _carry_on() -> void:
	if phase != "frozen" or t < CRASH_WAIT:
		return
	var broke: bool = g.wreck != null and g.wreck.on
	g.carry_on()
	if broke:
		base_zoom = g.cam.zoom
	_count()


func _tap(what: String) -> Callable:
	if what == "continue":
		return _carry_on
	return super._tap(what)


## The page (ui/pages.gd lost) with the whole way drawn in the ink frame: from its start to where it ended, each station on it.
func _draw_page(n: Node2D, tt: float, taps: Array) -> void:
	if info.has("win"):  # (its points opened a map, and this page has grown into that map's)
		if g.wreck != null and g.wreck.broken:
			g.wreck.sleep()
		super._draw_page(n, tt, taps)
		return
	var frame := Pages.lost(n, tt, info["lost"], taps, tap)
	_draw_way(n, frame.grow(-40.0), tt)
	_draw_tag(n, frame, tt)
	if g.WITH["continue"]:  # (a test switch)
		var cr := Rect2(frame.end.x - 330.0, frame.position.y + 14.0, 200.0, 72.0)
		Lino.button(n, cr, "continue", {"c": Lino.PAPER, "s": 65})
		taps.append([cr, "continue"])


func _lost(g: Node, info: Dictionary) -> Dictionary:
	var many: int = info["stations"]
	var best: int = info["best"]
	var why := String(info["why"])
	var m := int(info["m"])
	var long := "%.1f km" % (m / 1000.0) if m >= 1000 else "%d m" % m
	var d := {"ink": true, "tag": "", "from": why.substr(0, 1).to_upper() + why.substr(1), "bar": Pages.run_bar(g._load(), g.earned0)}
	var far: float = g.gauge.far
	if many == 0:
		d["big"] = "%s m" % Lino.thousands(m)
		d["sub"] = "first station at %s m" % Lino.thousands(int(round((m + far) / 10.0)) * 10) if far < 1e6 else "no station yet"
		return d
	d["big"] = "%d station%s" % [many, "" if many == 1 else "s"]
	if info["new_best"] or best + int(info["best_m"]) == 0:
		d["sub"] = "new best, " + long
	elif why == "out of petrol" and far < 400.0:
		d["sub"] = "%d m short of the next one" % (int(round(far / 10.0)) * 10)
	else:
		d["sub"] = "%s, your best is %d station%s" % [long, best, "" if best == 1 else "s"]
	return d


## px of the screen to one of the drawings'.
func _unit(n: CanvasItem) -> float:
	var w: float = Pages.sheet(n)["w"]
	Pages.done(n)
	return size.x / w


## What ended it, in the frame's corner.
func _draw_tag(n: Node2D, frame: Rect2, tt: float) -> void:
	var a := smoothstep(0.0, 0.25, tt)
	var why := String(info["why"])
	var police := why == "caught"
	var s := why if police or why == "out of petrol" else "wrecked"
	var u := _unit(n)
	var r := Rect2(0, 0, Lino.width(s, 92) + 56.0, 122)
	n.draw_set_transform(Vector2(frame.position.x - 10.0 * u, frame.end.y + 10.0 * u - r.size.y * u), 0.0, Vector2(u, u))
	if police:
		Gauge.two(n, r, 4, a)
	else:
		Lino.block(n, r, Color(Lino.RED, a), 4, {"n": 0})
	Lino.text(n, s, Vector2(28, 92), 92, Color(Lino.PAPER, a))
	n.draw_set_transform(Vector2.ZERO)


## Where the road and the broken car stand in the frame: under each other, or side by side where it is wide.
func _places(n: CanvasItem, box: Rect2) -> Array:
	var u := _unit(n)
	if g.wreck == null or not g.wreck.broken:
		box.size.y -= 82.0 * u
		return [box, Rect2()]
	if box.size.x > box.size.y * 1.3:
		return [Rect2(box.position, Vector2(box.size.x * 0.42, box.size.y - 82.0 * u)), Rect2(box.position + Vector2(box.size.x * 0.46, 40.0 * u), Vector2(box.size.x * 0.54, box.size.y - 40.0 * u))]
	box.size.y -= 82.0 * u
	var h := box.size.y * 0.5
	return [Rect2(box.position, Vector2(box.size.x - 60.0 * u, h - 24.0 * u)), Rect2(box.position + Vector2(0, h), Vector2(box.size.x, h))]


var car_us := 0


## The car as it lies.
func _draw_car(n: Node2D, r: Rect2, tt: float) -> void:
	if r.size.y < 60.0:
		return
	var now := Time.get_ticks_usec()
	var dt := (now - car_us) / 1000000.0 if car_us > 0 else 0.0
	car_us = now
	var real := float(Lino.window().x) / size.x
	var pic: Texture2D = g.wreck.on_page(Vector2i(r.size * real), maxf(7.0, 5.6 * r.size.x / r.size.y), dt)
	if pic != null:
		n.draw_texture_rect(pic, r, false, Color(1, 1, 1, smoothstep(0.1, 0.4, tt)))


func _road(n: Node2D, p: PackedVector2Array, u: float) -> void:
	for w: Array in [[Lino.PAPER, 38.0], [Lino.INK, 28.0]]:
		n.draw_polyline(p, w[0], float(w[1]) * u, true)
		for e: Vector2 in [p[0], p[p.size() - 1]]:
			n.draw_circle(e, float(w[1]) * 0.5 * u, w[0], true, -1.0, true)
	var dash := PackedVector2Array()  # the middle line, dashed
	var run := 0.0
	for i in range(1, p.size()):
		run += p[i].distance_to(p[i - 1])
		if fposmod(run, 30.0 * u) < 16.0 * u:
			dash.append(p[i - 1])
			dash.append(p[i])
	if dash.size() >= 2:
		n.draw_multiline(dash, Lino.PAPER, 3.0 * u)


var shown := PackedVector2Array()  # the line as it is drawn: no bend tighter than the road is wide
var way_on := PackedVector2Array()  # and on to the pump
var runs := PackedFloat32Array()  # how far along each of the line's places is
var way_k := 0.0


## How far along the line place `i` is, 0 to 1.
func stop_at(i: int) -> float:
	return runs[i] / maxf(runs[line.size() - 1], 0.001)


var tilted := false


## Alone in the frame the road rises to the right as steeply as makes it biggest there.
func _tilt(room: Vector2) -> void:
	if tilted:
		return
	tilted = true
	var all := line + ahead
	var best := 0.0
	var by := 0.0
	for q in 13:
		var a := -q * PI / 30.0
		var b := _box(Transform2D(a, Vector2.ZERO) * all).size
		var k := minf(room.x / maxf(b.x, 1.0), room.y / maxf(b.y, 1.0))
		if k > best * 1.01:
			best = k
			by = a
	line = Transform2D(by, Vector2.ZERO) * line
	ahead = Transform2D(by, Vector2.ZERO) * ahead


## Both parts as one line, a point every so often, each the mean of those around it.
func _smooth(k: float, wide: float) -> void:
	if is_equal_approx(k, way_k):
		return
	way_k = k
	var all := line + ahead
	runs = PackedFloat32Array([0.0])
	for i in range(1, all.size()):
		runs.append(runs[i - 1] + all[i].distance_to(all[i - 1]) * k)
	var every := wide / 9.0
	var p := PackedVector2Array()
	var i := 1
	var many := maxi(2, int(runs[-1] / every))
	for q in many + 1:
		var at := runs[-1] * q / many
		while i < all.size() - 1 and runs[i] < at:
			i += 1
		p.append(all[i - 1].lerp(all[i], clampf((at - runs[i - 1]) / maxf(runs[i] - runs[i - 1], 0.001), 0.0, 1.0)) * k)
	for turn in 3:
		var sums := PackedVector2Array([Vector2.ZERO])
		for q in p:
			sums.append(sums[-1] + q)
		for q in p.size():
			var w := mini(8, mini(q, p.size() - 1 - q))  # (the ends stay where they are)
			p[q] = (sums[q + w + 1] - sums[q - w]) / (2 * w + 1)
	var cut := clampi(roundi(runs[line.size() - 1] / maxf(runs[-1], 0.001) * many), 1, many)
	shown = p.slice(0, cut + 1)
	way_on = p.slice(cut)


func _draw_way(n: Node2D, box: Rect2, tt: float) -> void:
	if line.size() < 2 or box.size.y < 80.0:
		return
	var inside := box.grow(35.0)
	var unit := _unit(n)
	var at := _places(n, box)
	if (at[1] as Rect2).has_area():
		_draw_car(n, at[1], tt)
	var u := unit * (0.8 if (at[1] as Rect2).has_area() else 1.0)
	var caught := String(info["why"]) == "caught"
	box = (at[0] as Rect2).grow(-24.0 * u)
	if caught:  # (room for the two cars)
		box = box.grow_individual(0.0, -60.0 * u, -90.0 * u, -20.0 * u)
	if ahead.size() > 1:
		box = box.grow_individual(0.0, -20.0 * u, -40.0 * u, -60.0 * u)
	if not (at[1] as Rect2).has_area():
		_tilt(box.size)
	var lb := _box(line + ahead)
	var k := minf(box.size.x / maxf(lb.size.x, 1.0), box.size.y / maxf(lb.size.y, 1.0))
	_smooth(k, 38.0 * u)
	var o := box.get_center() - lb.get_center() * k
	if way_on.size() > 1:
		var on := PackedVector2Array()
		for q in way_on:
			on.append(o + q)
		var a := smoothstep(0.2, 0.5, tt)
		var bits: Array = [PackedVector2Array()]
		var run := -10.0 * u  # (a gap first, and one before the pump)
		var all := 0.0
		for i in range(1, on.size()):
			all += on[i].distance_to(on[i - 1])
		all -= 46.0 * u
		var each := all / maxf(1.0, roundf(all / (36.0 * u)))
		for i in range(1, on.size()):
			var long := on[i].distance_to(on[i - 1])
			var cut := maxi(1, int(long / (4.0 * u)))
			for c in cut:
				var far := run + long * c / cut
				if far >= 0.0 and far < all - 10.0 * u and fposmod(far, each) < each * 0.55:
					bits[-1].append(on[i - 1].lerp(on[i], float(c) / cut))
				elif not bits[-1].is_empty():
					bits.append(PackedVector2Array())
			run += long
		for one: PackedVector2Array in bits:
			if one.size() >= 2:
				n.draw_polyline(one, Color(Color("6d6975"), a), 30.0 * u, true)
		var e := on[on.size() - 1]
		n.draw_set_transform(e, 0.0, Vector2(u, u))
		Lino.block(n, Rect2(-34, -38, 68, 76), Color(Lino.GOLD, a), 5, {"n": 0})
		Lino.icon(n, "pump", Vector2(0, 2), 1.35, Color(Lino.INK, a))
		if String(info["lost"]["sub"]).begins_with("first"):
			Lino.text(n, String(info["lost"]["sub"]).trim_prefix("first station at "), Vector2(0, 88), 44, Color(Lino.PAPER, a), 0)
		n.draw_set_transform(Vector2.ZERO)
	var v := smoothstep(0.3, 1.5, tt)
	var p := PackedVector2Array()
	for i in maxi(2, int(shown.size() * v)):
		p.append(o + shown[i])
	var end := o + shown[shown.size() - 1]
	if caught and v >= 1.0:
		_glow(n, end, smoothstep(1.5, 1.8, tt), u, inside)
	_road(n, p, u)
	for i: int in stops:  # (each one as the line gets there)
		var a := 1.0 if v >= 1.0 else smoothstep(0.0, 0.06, v - stop_at(i))
		if a > 0.0:
			n.draw_circle(o + shown[int(stop_at(i) * (shown.size() - 1))], 15.5 * u, Color(Lino.INK, a), true, -1.0, true)
			n.draw_circle(o + shown[int(stop_at(i) * (shown.size() - 1))], 12.5 * u, Color(Lino.GOLD, a), true, -1.0, true)
	if v < 1.0:
		return
	if caught:
		_two_cars(n, p, smoothstep(1.5, 1.7, tt), u)
		return
	for q: float in [-1.0, 1.0]:  # where it ended
		n.draw_line(end + Vector2(-17, -17 * q) * u, end + Vector2(17, 17 * q) * u, Lino.RED, 10.0 * u, true)


## The siren's light round the two cars.
func _glow(n: Node2D, at: Vector2, a: float, u: float, inside: Rect2) -> void:
	if glow == null:
		glow = GradientTexture2D.new()
		glow.fill = GradientTexture2D.FILL_RADIAL
		glow.fill_from = Vector2(0.5, 0.5)
		glow.fill_to = Vector2(1.0, 0.5)
		glow.gradient = Gradient.new()
		glow.gradient.set_color(0, Color.WHITE)
		glow.gradient.set_color(1, Color(1, 1, 1, 0))
	var beat := 0.5 + 0.5 * sin(t * 5.0)
	for e: Array in [[Vector2(-120, 20), Lino.RED, 0.75 - 0.3 * beat], [Vector2(50, 0), Gauge.BLUE, 0.6 + 0.35 * beat]]:
		var r := Rect2(at + (e[0] - Vector2(140, 140)) * u, Vector2(280, 280) * u)
		var c := r.intersection(inside)  # (not out over the paper)
		if c.has_area():
			var k := glow.get_size() / r.size
			n.draw_texture_rect_region(glow, c, Rect2((c.position - r.position) * k, c.size * k), Color(e[1], a * float(e[2])))


## Yours at the road's end, the police right behind.
func _two_cars(n: Node2D, p: PackedVector2Array, a: float, u: float) -> void:
	var end := p[p.size() - 1]
	var way := (end - p[maxi(0, p.size() - 4)]).angle()
	for e: Array in [[Lino.my_top(g.car_id), end + Vector2.from_angle(way) * 44.0 * u, way], [Lino.top_pic(g.cops.POLICE), end - Vector2.from_angle(way) * 44.0 * u, way]]:
		var pic: Texture2D = e[0]
		if pic == null:
			continue
		n.draw_set_transform(e[1], float(e[2]) + PI * 0.5, Vector2.ONE * 88.0 * u / maxf(pic.get_width(), pic.get_height()))
		n.draw_texture(pic, -pic.get_size() * 0.5, Color(1, 1, 1, a))
	n.draw_set_transform(Vector2.ZERO)
