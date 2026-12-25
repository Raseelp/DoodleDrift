extends RefCounted
## What is on the screen in the checkpoint rush: the petrol gauge at the bottom, with the number of stations reached under its
## needle and the sky of this hour over it, and a tag at the screen's edge that says how far the next station is, which way, and
## whether someone is waiting there. In a race, also your place.

const INK := Color(0.15, 0.15, 0.19, 0.92)
const SORE := Color(0.78, 0.17, 0.14, 0.95)
const FROM := PI * 1.12  # where the needle lies empty,
const TO := PI * 1.88  # and full

var g: Node  # rush.gd
var pale := 0.0  # at night it is drawn in light ink on dark
var hour := Color.WHITE  # the light of the day on the paper
var PEN := INK
var RED := SORE
var needle := 0.0  # (it swings up as the run starts)
var swing := 0.0
var dry := -9.0
var far := INF  # m to the next station, as it is shown
var tag := Vector2.ZERO
var tag_a := 0.0
var patch: GradientTexture2D
var place := 0  # yours, as it is shown,
var place_t := -9.0  # and when it last changed
var told := 0.0  # s more that who it is against is shown (the tag waits until then)
var res_a := 0.0  # the duel's or race's result at the station: how much it is shown,
var res_t := -9.0  # and since when
var res_leg := -1  # (for which station)

const R := 74.0
const SKY := 108.0  # how far from the gauge's middle the sun goes
const ROOM := 222.0  # px at the bottom of the screen that are the gauge's
const RESULT_H := 150.0  # and over it, at a station a duel or race ended at, its result (_result)


func setup(game: Node) -> void:
	g = game


func ran_dry() -> void:
	dry = g.clock


func step(delta: float) -> void:
	# a real needle: it has some weight
	swing += ((g.fuel - needle) * 90.0 - swing * 13.0) * delta
	needle = clampf(needle + swing * delta, -0.04, 1.33)
	var st: Dictionary = g.stops.ahead()
	var m: float
	if st.is_empty():
		m = (g.lens[g.lens.size() - 1] - g._progress_len()) / 17.0 + maxf(0.0, g.plan._due() - g.plan._since()) * g.plan.pace / 17.0
	else:
		m = (float(st["at"]) - g._progress_len()) / 17.0
	# (a guess until it is laid: it is only ever brought down, or quickly right when it is far out)
	if far == INF or m > far + 60.0 and g.state == "play" and st.has("at") or g.state == "rest":
		far = m
	else:
		far = minf(far, lerpf(far, m, 1.0 - exp(-delta * 3.0)))


func draw(n: Node2D) -> void:
	PEN = INK.lerp(Color(0.96, 0.94, 0.87, 0.95), pale)
	RED = SORE.lerp(Color(1.0, 0.42, 0.33), pale)
	Lino.night = pale > 0.5
	var low: bool = g.fuel < g.LOW and g.state == "play"
	var beat := 0.5 + 0.5 * sin(g.clock * lerpf(13.0, 6.0, clampf(g.fuel / g.LOW, 0.0, 1.0)))
	var top: float = g._top()
	var racing: bool = g.rival != null and g.rival.racing() and (g.state == "play" or g.rival.t <= 3.0)
	if RaceFx.ON:  # the paint thrown over the road when a race begins: under everything else
		var fx: Array = [1.0, Vector2.ZERO]
		if racing:
			var rv: Variant = g.rival
			var ids: Array = []
			for one: Variant in rv.cars:
				ids.append(String(one.car.id))
			ids.append(g.car_id)
			var pr: Array = [roundi(rv.WIN * 100.0)] if rv.kind == "duel" else [roundi(rv.PRIZES[0] * 100.0), roundi(rv.PRIZES[1] * 100.0)]
			fx = RaceFx.thrown(n, rv.t, top, g.view, "duel" if rv.kind == "duel" else "six", String(rv.cars[0].car.id), String(rv.cars[0].car.title), ids, pr)
		g.fx_zoom = fx[0]
		g.fx_shake = fx[1]
	_dial(n, low, beat, smoothstep(0.0, 1.0, g.cops.show_k) if g.cops != null else 0.0)
	var sy := top + 24.0
	if racing:
		var paint: bool = RaceFx.ON and g.rival.t < RaceFx.THROWN_END.get("duel" if g.rival.kind == "duel" else "six", 3.7) + 0.6
		_race(n, not paint)  # (while the paint is up, only the stations stay at the top, as drawn)
		if not paint:
			sy = top + 210.0
	else:
		place = 0
		told = 0.0
	# the stations reached, top left
	Lino.block(n, Rect2(24, sy, 128, 112), Lino.INK, 2, {"n": 2})
	Lino.text(n, str(g.passed), Vector2(88, sy + 68), 66, Lino.PAPER, 0)
	Lino.cap(n, "station" if g.passed == 1 else "stations", Vector2(88, sy + 98), 26, Lino.PALE, 0)
	if racing and not RaceFx.ON:
		_race_card(n)  # (after the stations block, so the card lies over it and "vs" is not covered)
	_tag(n, low, beat)
	_result(n)
	_police(n)
	Lino.night = false


## The round dial at the foot of the screen: E to F, the red under a quarter (the whole face dark red once the needle is in it),
## the pump in the middle, and round its paper rim the sun or the moon and what the sky is doing.
## With the police behind you (k 0 .. 1) it steps up and opens, and their ring stands in it: petrol is always a needle that points, the
## police always a ring that fills.
func _dial(n: Node2D, low: bool, beat: float, k := 0.0) -> void:
	if k > 0.0:
		_dial_open(n, low, beat, k)
		return
	var c := Vector2(g.view.x * 0.5, g.view.y - _low() - 6.0)
	var face := Lino.DEEP_RED.lerp(Lino.RED, 0.25 * beat) if low else Lino.INK
	var rim := PackedVector2Array()
	for i in 33:
		rim.append(c + Vector2.from_angle(PI + i * PI / 32.0) * 212.0)
	n.draw_colored_polygon(rim, Lino.PAPER)
	rim.append(rim[0])
	n.draw_polyline(rim, Lino.INK, 5.0, true)
	var f2 := PackedVector2Array()
	for i in 33:
		f2.append(c + Vector2.from_angle(PI + i * PI / 32.0) * 168.0)
	n.draw_colored_polygon(f2, face)
	var a0 := PI * 1.1
	var a1 := PI * 1.9
	n.draw_arc(c, 128.0, a0, lerpf(a0, a1, g.LOW), 12, Lino.RED, 30.0, true)
	for i in 21:  # the ticks: every other one long
		var d := Vector2.from_angle(lerpf(a0, a1, i / 20.0))
		n.draw_line(c + d * (148.0 if i % 2 else 138.0), c + d * 160.0, Lino.PAPER, 6.0 if i % 2 == 0 else 4.0)
	Lino.text(n, "E", c + Vector2.from_angle(a0 + 0.22) * 98.0 + Vector2(0, 14), 40, Lino.PAPER, 0)
	Lino.text(n, "F", c + Vector2.from_angle(a1 - 0.22) * 98.0 + Vector2(0, 14), 40, Lino.PAPER, 0)
	Lino.icon(n, "pump", c + Vector2(0, -78), 1.3, Lino.PAPER)
	var shake := sin(g.clock * 61.0) * 0.012 * (1.0 if g.state == "play" and g.fuel > 0.0 else 0.0)
	var d := Vector2.from_angle(lerpf(a0, a1, needle) + shake)
	n.draw_colored_polygon(PackedVector2Array([c + d.orthogonal() * 7.0, c + d * 150.0, c - d.orthogonal() * 7.0]), Lino.RED)
	n.draw_circle(c, 13.0, Lino.PAPER)
	n.draw_circle(c, 6.0, Lino.INK)
	if g.night != null and g.WITH["sky_picture"]:
		_sky(n, c)


const STEPS_UP := 104.0  # px the dial steps up with the police behind you


## The top of the dial with the ring in it.
func dial_top() -> float:
	return g.view.y - _low() - 6.0 - STEPS_UP - 184.0


func _half(n: Node2D, c: Vector2, r: float, foot: float, col: Color, line := 0.0) -> void:
	var p := PackedVector2Array([c + Vector2(-r, foot)])
	for i in 33:
		p.append(c + Vector2.from_angle(PI + i * PI / 32.0) * r)
	p.append(c + Vector2(r, foot))
	n.draw_colored_polygon(p, col)
	if line > 0.0:
		p.append(p[0])
		n.draw_polyline(p, Lino.INK, line, true)


func _dial_open(n: Node2D, low: bool, beat: float, k: float) -> void:
	var c := Vector2(g.view.x * 0.5, g.view.y - _low() - 6.0 - STEPS_UP * k)
	var foot := lerpf(1.0, 130.0 + _low(), k)
	_half(n, c, lerpf(212.0, 184.0, k), foot, Lino.PAPER, 5.0)
	_half(n, c, lerpf(168.0, 147.0, k), foot, Lino.DEEP_RED.lerp(Lino.RED, 0.25 * beat) if low else Lino.INK)
	var a0 := PI * 1.1
	var a1 := PI * 1.9
	n.draw_arc(c, lerpf(128.0, 127.0, k), a0, lerpf(a0, a1, g.LOW), 12, Lino.RED, lerpf(30.0, 24.0, k), true)
	for i in 21:
		var d := Vector2.from_angle(lerpf(a0, a1, i / 20.0))
		n.draw_line(c + d * (lerpf(148.0, 126.0, k) if i % 2 else lerpf(138.0, 117.0, k)), c + d * lerpf(160.0, 140.0, k), Lino.PAPER, 6.0 if i % 2 == 0 else 4.0)
	var e0 := Vector2.from_angle(a0 + 0.22) * 98.0 + Vector2(0, 14)
	var f0 := Vector2.from_angle(a1 - 0.22) * 98.0 + Vector2(0, 14)
	Lino.text(n, "E", c + e0.lerp(Vector2(-121, 46), k), lerpf(40.0, 34.0, k), Lino.PAPER, 0)
	Lino.text(n, "F", c + f0.lerp(Vector2(121, 46), k), lerpf(40.0, 34.0, k), Lino.PAPER, 0)
	Lino.icon(n, "pump", c + Vector2(0, -78).lerp(Vector2(-116, 80), k), lerpf(1.3, 0.95, k), Lino.PAPER)
	var shake := sin(g.clock * 61.0) * 0.012 * (1.0 if g.state == "play" and g.fuel > 0.0 else 0.0)
	var d := Vector2.from_angle(lerpf(a0, a1, needle) + shake)
	var wide := d.orthogonal() * lerpf(7.0, 13.0, k)
	var tri := PackedVector2Array([c + d * 99.0 * k + wide, c + d * lerpf(150.0, 146.0, k), c + d * 99.0 * k - wide])
	n.draw_colored_polygon(tri, Lino.RED.lerp(Color("ff5a3c"), k))
	tri.append(tri[0])
	n.draw_polyline(tri, Color(Lino.PAPER, k), 4.0, true)
	n.draw_circle(c, 13.0 * (1.0 - k), Lino.PAPER)
	n.draw_circle(c, 6.0 * (1.0 - k), Lino.INK)
	if g.night != null and g.WITH["sky_picture"]:
		_sky(n, c, lerpf(190.0, 165.5, k))
	_ring_in(n, c + Vector2(0, 240.0 * (1.0 - k)), lerpf(0.8, 1.0, k))


func _ring_in(n: Node2D, c: Vector2, k: float) -> void:
	var u: float = g.cops.caught
	var hot := u >= 0.75
	var face := Lino.RED if hot else Lino.INK
	if hot and g.state == "play":
		k *= 1.0 + 0.035 * sin(g.clock * 9.0)
	n.draw_set_transform(c, 0.0, Vector2(k, k))
	n.draw_circle(Vector2.ZERO, 99.0, Lino.PAPER, true, -1.0, true)
	n.draw_circle(Vector2.ZERO, 93.0, face, true, -1.0, true)
	n.draw_arc(Vector2.ZERO, 68.0, 0.0, TAU, 48, Color("8f2010") if hot else Color("4a4754"), 26.0, true)
	if u > 0.005:
		n.draw_arc(Vector2.ZERO, 68.0, -PI * 0.5, -PI * 0.5 + TAU * u, maxi(3, int(48.0 * u)), Lino.PAPER if hot else Lino.RED, 26.0, true)
	for i in 4:
		var d := Vector2.from_angle(i * PI * 0.5)
		n.draw_line(d * 53.0, d * 83.0, face, 5.0)
	var pic := Lino.top_pic(g.cops.POLICE)
	if pic != null:
		n.draw_set_transform(c + Vector2(0, -22) * k, PI * 0.5, Vector2(k, k) * 62.0 / maxf(pic.get_width(), pic.get_height()))
		n.draw_texture(pic, -pic.get_size() * 0.5)
		n.draw_set_transform(c, 0.0, Vector2(k, k))
	var m := maxi(0, roundi(g.cops.gap / 17.0))
	Lino.text(n, "%d m" % m, Vector2(0, 28), 28 if m > 99 else 34, Lino.PAPER, 0)
	n.draw_set_transform(Vector2.ZERO)


## A cut block, red on its left and blue on its right: whatever says "police".
static func two(n: CanvasItem, r: Rect2, s: int, a := 1.0) -> void:
	Lino.block(n, r, Color(Lino.RED, a), s, {"n": 2})
	var x0 := r.position.x + r.size.x * 0.54
	var x1 := r.position.x + r.size.x * 0.48
	n.draw_colored_polygon(PackedVector2Array([Vector2(x0, r.position.y + 1.0), r.position + Vector2(r.size.x - 1.0, 2.0), r.end - Vector2(3.0, 2.0), Vector2(x1, r.end.y - 1.0)]), Color(BLUE, a))


const BLUE := Color("2c5bb8")


## A small siren: its light and the strokes round it, standing on c.
static func lamp(n: CanvasItem, c: Vector2, k: float, a := 1.0) -> void:
	for half: Array in [[PI, PI * 1.5, Color("ff5a3c")], [PI * 1.5, TAU, Color("7fa6f5")]]:
		var p := PackedVector2Array([c + Vector2(0, -4) * k])
		for i in 9:
			p.append(c + (Vector2.from_angle(lerpf(half[0], half[1], i / 8.0)) * 19.0 + Vector2(0, -4)) * k)
		n.draw_colored_polygon(p, Color(half[2], a))
	n.draw_rect(Rect2(c + Vector2(-25, -4) * k, Vector2(50, 7) * k), Color(Lino.PAPER, a))
	for i in 5:
		var d := Vector2.from_angle(PI * (1.1 + 0.2 * i))
		n.draw_line(c + (d * 27.0 + Vector2(0, -4)) * k, c + (d * 39.0 + Vector2(0, -4)) * k, Color(Lino.PAPER, a), 4.0 * k, true)


var side_a := 0.0  # the siren at the screen's edge, when they can't be seen
var side_at := Vector2.ZERO
var card_a := 0.0
var card_t := -9.0
var card := {}


## While they are after you and off the screen: a siren at the edge where they are. (Behind you, below the picture, the metres are enough.)
## At the stations before and after: what is coming, and what you got.
func _police(n: Node2D) -> void:
	if g.cops == null:
		return
	var dt: float = g.get_process_delta_time()
	var on := false
	if g.cops.phase == "hunt" and g.state == "play" and not g.cops.seen():
		var p: Vector2 = g._on_screen(g.cops.at())
		if p.y < g.view.y - 330.0 or p.x < 0.0 or p.x > g.view.x:
			if p.x < 0.0 or p.x > g.view.x:  # (where the way to it leaves the screen)
				var me: Vector2 = g._on_screen(g.pos)
				var edge: float = 0.0 if p.x < 0.0 else g.view.x
				p = me.lerp(p, clampf((edge - me.x) / (p.x - me.x), 0.0, 1.0)) if absf(p.x - me.x) > 1.0 else p
			on = p.y < dial_top() + 120.0
			var box := Rect2(Vector2(62, g._top() + 220.0), Vector2(g.view.x - 124.0, dial_top() - 60.0 - g._top() - 220.0))
			if on:
				side_at = p.clamp(box.position, box.end)
	side_a = move_toward(side_a, 1.0 if on else 0.0, dt * 5.0)
	if side_a > 0.0:
		var to: Vector2 = Vector2.LEFT if side_at.x <= 63.0 else Vector2.RIGHT if side_at.x >= g.view.x - 63.0 else Vector2.UP
		var tip := side_at + to * 52.0
		var q := to.orthogonal() * 34.0
		var tri := PackedVector2Array([tip, side_at + to * 14.0 + q, side_at + to * 14.0 - q])
		n.draw_colored_polygon(tri, Color(Lino.INK, side_a))
		tri.append(tri[0])
		n.draw_polyline(tri, Color(Lino.PAPER, side_a), 5.0, true)
		var c := side_at - to * 34.0
		two(n, Rect2(c - Vector2(46, 40), Vector2(92, 80)), 4, side_a)
		lamp(n, c + Vector2(0, 16), 0.85, side_a)
	if g.legs.is_empty():
		return
	var now: Dictionary = g.legs[g.legs.size() - 1]["police"]
	var want: bool = not now.is_empty() and g.state == "rest" and (g.stop.phase == "out" or g.stop.phase == "stand" and g.stop.t > (1.1 if now["kind"] == "police" else 0.4))
	if want and card != now:
		card = now
		card_t = g.clock
	card_a = move_toward(card_a, 1.0 if want else 0.0, dt * (4.0 if want else 2.0))
	if card_a <= 0.0 or card.is_empty():
		return
	var pol: bool = card["kind"] == "police"
	var wide := minf(g.view.x - 80.0, 720.0)
	var r := Rect2((g.view.x - wide) * 0.5, g.view.y - _low() - ROOM - RESULT_H, wide, RESULT_H - 14.0)
	var k := Lino.pop(g.clock - card_t, 0.2, 0.3)
	n.draw_set_transform(r.get_center() * (1.0 - k), 0.0, Vector2(k, k))
	if pol:
		two(n, r, 5, card_a)
		lamp(n, r.position + Vector2(64, 92), 1.35, card_a)
	else:
		Lino.block(n, r, Color(Lino.RED, card_a), 5, {"n": 2})
	var x := 128.0 if pol else 26.0
	var half := r.size.x * 0.54
	var head := "police" if pol else "got away"
	var line := "reach the next station" if pol else "the police drove past"
	Lino.text(n, head, r.position + Vector2(x, 80), Lino.fit(head, 84, half - x - 40.0), Color(Lino.PAPER, card_a))
	Lino.cap(n, line, r.position + Vector2(x + 2.0, 114), Lino.fit(line, 26, half + 26.0 - x - 10.0, true), Color(Lino.PAPER, card_a))
	var x2 := r.position.x + half + 26.0
	Lino.icon(n, "pump", Vector2(x2 + 24, r.position.y + 54), 1.3, Color(Lino.PAPER, card_a))
	var big := "+%d%%" % roundi(g.cops.MORE * 100.0)
	Lino.text(n, big, Vector2(x2 + 58, r.position.y + 78), Lino.fit(big, 70, r.end.x - x2 - 76.0), Color(Lino.PAPER, card_a))
	Lino.cap(n, "petrol, over full", Vector2(x2 + 6, r.position.y + 114), Lino.fit("petrol, over full", 26, r.end.x - x2 - 24.0, true), Color(Lino.PAPER, card_a))
	n.draw_set_transform(Vector2.ZERO)


## How far it still is: at the top, in the middle, with an arrow that turns to where it lies; gold once it is near. Under it,
## in red, what waits there (a duel, a race).
func _tag(n: Node2D, low: bool, beat: float) -> void:
	var st: Dictionary = g.stops.ahead()
	var aim: Vector2 = st["c"] if not st.is_empty() else g.road[g.road.size() - 1]
	var d: Vector2 = (aim - g.cam.get_screen_center_position()).rotated(-g.cam_rot)
	d.y *= sin(g.PITCH)
	var seen: bool = absf(d.x * g._drive_zoom()) < g.view.x * 0.5 - 40.0 and absf(d.y * g._drive_zoom()) < g.view.y * 0.5 - 120.0 and not st.is_empty()
	tag_a = move_toward(tag_a, 0.0 if seen or g.state != "play" or told > 0.0 else 1.0, g.get_process_delta_time() * 4.0)
	if tag_a <= 0.0:
		return
	var a := tag_a
	var m := maxi(0, roundi(far / 10.0)) * 10
	var t := Lino.thousands(m) + " m"
	var w := Lino.width(t, 62) + 150
	var x: float = g.view.x * 0.5 - w * 0.5
	var y: float = g._top() + 24.0
	var near := m < 250
	var col := Lino.GOLD if near else Lino.INK
	if low and not near:
		col = Lino.INK.lerp(Lino.DEEP_RED, beat * 0.6)
	var k := Lino.INK if near else Lino.PAPER
	Lino.block(n, Rect2(x, y, w, 84), Color(col, a), 3, {"n": 3})
	Lino.icon(n, "pump", Vector2(x + 42, y + 42), 1.2, Color(k, a))
	Lino.text(n, t, Vector2(x + 74, y + 64), 62, Color(k, a))
	tag = tag.lerp(d, 1.0 - exp(-g.get_process_delta_time() * 6.0)) if tag != Vector2.ZERO else d
	n.draw_set_transform(Vector2(x + w - 34, y + 42), tag.angle() + PI * 0.5)
	n.draw_colored_polygon(PackedVector2Array([Vector2(0, -18), Vector2(15, 14), Vector2(0, 6), Vector2(-15, 14)]), Color(k, a))
	n.draw_set_transform(Vector2.ZERO)
	var next: String = g.rival.event_at(g.passed + 1) if g.rival != null else ""
	if next == "police":
		two(n, Rect2(g.view.x * 0.5 - 112.0, y + 94, 224, 66), 5, a)
		lamp(n, Vector2(g.view.x * 0.5 - 70.0, y + 142), 0.75, a)
		Lino.text(n, next, Vector2(g.view.x * 0.5 - 32.0, y + 142), 46, Color(Lino.PAPER, a))
	elif next != "":
		var ew := 150.0 if next == "duel" else 140.0
		Lino.block(n, Rect2(g.view.x * 0.5 - ew * 0.5, y + 94, ew, 62), Color(Lino.RED, a), 5, {"n": 2})
		Lino.text(n, next, Vector2(g.view.x * 0.5, y + 140), 46, Color(Lino.PAPER, a), 0)


## At the station a duel or race ended at: won or lost, against whom, and the petrol it was worth. Shown while the tank fills,
## gone soon after you drive on.
func _result(n: Node2D) -> void:
	if g.legs.is_empty():
		return
	var race: Dictionary = g.legs[g.legs.size() - 1]["race"]
	var dt: float = g.get_process_delta_time()
	var want: bool = not race.is_empty() and g.state == "rest" and (g.stop.phase != "in" or g.stop.t > 0.5)
	if want and res_leg != g.legs.size():
		res_leg = g.legs.size()
		res_t = g.clock
	res_a = move_toward(res_a, 1.0 if want else 0.0, dt * (4.0 if want else 2.0))
	if res_a <= 0.0 or race.is_empty():
		return
	var won: bool = race["won"]
	var duel: bool = race["kind"] == "duel"
	var r := Rect2(40, g.view.y - _low() - ROOM - RESULT_H, g.view.x - 80, RESULT_H - 14.0)  # (over the dial; the station's view leaves it room: rush_stop.gd)
	var k := Lino.pop(g.clock - res_t, 0.2, 0.3)
	n.draw_set_transform(r.get_center() * (1.0 - k), 0.0, Vector2(k, k))
	Lino.block(n, r, Color(Lino.RED if won else Lino.INK, res_a), 5, {"n": 2})
	var head: String = ("won" if won else "lost") if duel else str(race["place"]) + Lino.ordinal(int(race["place"]))
	var half := r.size.x * 0.5
	Lino.text(n, head, r.position + Vector2(26, 80), Lino.fit(head, 84, half - 40), Color(Lino.PAPER, res_a))
	var line: String
	if duel:
		line = ("the duel with the " + String(race["against"])) if won else ("the " + String(race["first"]) + " got here first")
	else:
		line = "of %d in the race" % int(race["of"])
	Lino.cap(n, line, r.position + Vector2(28, 112), Lino.fit(line, 24, half - 30), Color(Lino.PAPER, 0.85 * res_a))
	var more: float = race["more"]
	var x := r.position.x + half + 10.0
	Lino.icon(n, "pump", Vector2(x + 24, r.position.y + 58), 1.0, Color(Lino.PAPER, res_a))
	var big := ("+%d%%" % roundi(more * 100.0)) if more > 0.0 else "none"
	Lino.text(n, big, Vector2(x + 56, r.position.y + 80), Lino.fit(big, 72, half - 80), Color(Lino.PAPER, res_a))
	Lino.cap(n, "petrol, over full" if more > 0.0 else "no more petrol", Vector2(x + 2, r.position.y + 112), 24, Color(Lino.PAPER, 0.85 * res_a))
	n.draw_set_transform(Vector2.ZERO)


## The screen's lower edge that is not ours (a phone's rounded corners, its home bar).
func _low() -> float:
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0.0
	return clampf(float(win.y - Lino.safe_area().end.y) * g.view.y / float(win.y), 0.0, 90.0)


## Your place in a duel or a race; at its start who it is against and what is to be won, in a red card.
func _race(n: Node2D, show_place := true) -> void:
	var rv: Variant = g.rival
	var at: int = rv.place()
	if at != place:
		place = at
		place_t = g.clock
	var top: float = g._top()
	var of: int = rv.field.size() + 1
	var dw := Lino.width(str(at), 150)
	var k := Lino.pop(g.clock - place_t, 0.2, 0.25)
	if show_place:
		n.draw_set_transform(Vector2(24, top + 24) * (1.0 - k), 0.0, Vector2(k, k))
		Lino.block(n, Rect2(24, top + 24, maxf(150.0, dw + 80), 172), Lino.RED if at == of and of > 1 else Lino.INK, 2)
		Lino.text(n, str(at), Vector2(40, top + 160), 150)
		Lino.text(n, Lino.ordinal(at), Vector2(46 + dw, top + 80), 40)
		Lino.cap(n, "of %d" % of, Vector2(46 + dw, top + 158), 26, Lino.PALE)
		n.draw_set_transform(Vector2.ZERO)
	else:
		place = 0  # (so that it pops in once the paint is gone, not appears all at once)
	told = maxf(0.0, 6.0 - rv.t)
	var named: float = smoothstep(0.1, 0.5, rv.t) * (1.0 - smoothstep(3.8, 4.6, rv.t))
	if named > 0.0:  # their names beside them for the first few seconds
		for one: Variant in rv.cars:
			Lino.text_edged(n, one.car.title, g._on_screen(one.hands.pos) + Vector2(0, -40), 30, Color(Lino.PAPER, named), Color(Lino.INK, named), 10, 0)


## At a race's start (RaceFx.ON false): who it is against and what is to be won, in a red card.
func _race_card(n: Node2D) -> void:
	var rv: Variant = g.rival
	var top: float = g._top()
	var a: float = smoothstep(1.9, 2.3, rv.t) * (1.0 - smoothstep(5.4, 6.2, rv.t))  # (once the station is behind)
	if a <= 0.0:
		return
	var cy := top + 226.0
	var cx: float = g.view.x * 0.5
	if rv.kind == "duel":
		var r := Rect2(cx - 326, cy, 652, 262)
		Lino.block(n, r, Color(Lino.RED, a), 6)
		var pic := Lino.car_pic(String(rv.cars[0].car.id))
		if pic != null:
			n.draw_texture_rect(pic, Rect2(r.position + Vector2(296, 4), Vector2(370, 228)), false, Color(1, 1, 1, a))
		var nm: String = rv.cars[0].car.title
		Lino.text(n, "vs", r.position + Vector2(28, 78), 56, Color(Color("ffd9cf"), a))
		Lino.text(n, nm, r.position + Vector2(28, 158), Lino.fit(nm, 92, 330), Color(Lino.PAPER, a))
		Lino.icon(n, "pump", r.position + Vector2(46, 214), 1.1, Color(Lino.PAPER, a))
		Lino.text(n, "+%d%%" % roundi(rv.WIN * 100.0), r.position + Vector2(74, 234), 52, Color(Lino.PAPER, a))
	else:
		var r := Rect2(cx - 326, cy, 652, 284)
		Lino.block(n, r, Color(Lino.RED, a), 6)
		Lino.text(n, "%s cars" % ["", "one", "two", "three", "four", "five", "six", "seven"][mini(rv.cars.size() + 1, 7)], r.position + Vector2(28, 80), 74, Color(Lino.PAPER, a))
		var ids: Array = []
		for one: Variant in rv.cars:
			ids.append(String(one.car.id))
		ids.append(g.car_id)
		for i in ids.size():
			var p := Lino.top_pic(ids[i])
			if p != null:
				n.draw_texture_rect(p, Rect2(r.position + Vector2(314 + i * 56, 26), Vector2(56, 56)), false, Color(1, 1, 1, a))
			if i == ids.size() - 1:
				n.draw_rect(Rect2(r.position + Vector2(318 + i * 56, 86), Vector2(48, 7)), Color(Lino.INK, a))
		var rows := [["1st", "+%d%%" % roundi(rv.PRIZES[0] * 100.0)], ["2nd, 3rd", "+%d%%" % roundi(rv.PRIZES[1] * 100.0)]]
		for i in 2:
			Lino.text(n, rows[i][0], r.position + Vector2(28, 170 + i * 66), 50, Color(Lino.PAPER, a))
			Lino.icon(n, "pump", r.position + Vector2(466, 154 + i * 66), 1.1, Color(Lino.PAPER, a))
			Lino.text(n, rows[i][1], r.position + Vector2(624, 170 + i * 66), 50, Color(Lino.PAPER, a), 1)


# ---------------------------------------------------------------- the sky

## The sun's way round the dial's rim from morning to evening and the moon's through the night, with what comes out of the clouds.
func _sky(n: Node2D, c: Vector2, rim := 190.0) -> void:
	var night: Node = g.night
	var h := fposmod(night.hour, night.ROUND)
	const RISE := 5.6  # (night.gd HOURS: the sun is up from here to dusk)
	const SET := 3.1
	var day: float = fposmod(h - RISE, night.ROUND) / fposmod(SET - RISE, night.ROUND)
	var sun := day <= 1.0
	var u: float = day if sun else (h - SET) / (RISE - SET)
	var p := c + Vector2.from_angle(lerpf(PI * 1.06, PI * 1.94, u)) * rim
	var edge := smoothstep(0.0, 0.07, u) * (1.0 - smoothstep(0.93, 1.0, u))
	if sun:
		n.draw_circle(p, 16.0, Color(Lino.GOLD, edge))
		n.draw_arc(p, 16.0, 0.0, TAU, 20, Color(Lino.INK, edge), 3.0, true)
	else:
		var m := PackedVector2Array()
		for k in 15:
			m.append(p + Vector2.from_angle(lerpf(-2.2, 1.4, k / 14.0)) * 16.0)
		for k in 11:
			m.append(p + Vector2(-6, 4) + Vector2.from_angle(lerpf(1.05, -1.85, k / 10.0)) * 13.0)
		n.draw_colored_polygon(m, Color(Lino.INK, edge))
	var rain := smoothstep(0.05, 0.3, night.rain)
	var mist := smoothstep(0.05, 0.4, night.mist)
	var q := c + Vector2(0, -rim) + Vector2((70.0 if u < 0.5 else -70.0), 0)  # the weather keeps clear of the sun
	if rain > 0.0 or mist > 0.0:
		var storm: bool = g.sky != null and g.sky.storm
		var body := PackedVector2Array()
		for e: Array in [[Vector2(-15, 2), 9.0, 1.7, 4.7], [Vector2(-3, -5), 12.0, 3.5, 5.9], [Vector2(13, 1), 10.0, 4.5, 7.8]]:
			for k in 8:
				body.append(q + e[0] + Vector2.from_angle(lerpf(e[2], e[3], k / 7.0)) * float(e[1]))
		n.draw_colored_polygon(body, Color(Lino.PALE.darkened(0.25), maxf(rain, mist)))
		if rain > 0.0:
			var drops := 2 if night.rain < 0.55 else 4
			for k in drops:
				var f := fposmod(g.clock * 1.5 + k * 0.37, 1.0)
				var o := q + Vector2((k - (drops - 1) * 0.5) * 9.0 - f * 3.0, 12.0 + f * 12.0)
				n.draw_line(o, o + Vector2(-3.0, 8.0), Color(Lino.INK, rain * (1.0 - f)), 3.0, true)
		if storm:
			n.draw_colored_polygon(PackedVector2Array([q + Vector2(2, 6), q + Vector2(-10, 22), q + Vector2(-1, 22), q + Vector2(-6, 36), q + Vector2(11, 17), q + Vector2(2, 17), q + Vector2(9, 6)]), Color(Lino.GOLD, rain))


func _patch(n: Node2D, at: Vector2, half: Vector2, a: float) -> void:
	if patch == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(0.98, 0.975, 0.96, 0.9))
		gr.set_color(1, Color(0.98, 0.975, 0.96, 0.0))
		gr.add_point(0.6, Color(0.98, 0.975, 0.96, 0.78))
		patch = GradientTexture2D.new()
		patch.gradient = gr
		patch.fill = GradientTexture2D.FILL_RADIAL
		patch.fill_from = Vector2(0.5, 0.5)
		patch.fill_to = Vector2(1.0, 0.5)
		patch.width = 128
		patch.height = 128
	n.draw_texture_rect(patch, Rect2(at - half * 1.5, half * 3.0), false, Color(hour, a).lerp(Color(0.1, 0.12, 0.22, a * 0.5), pale))
