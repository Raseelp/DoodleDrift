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

const R := 74.0
const SKY := 108.0  # how far from the gauge's middle the sun goes
const ROOM := 200.0  # px at the bottom of the screen that are the gauge's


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
	var font: Font = g.ui_font()
	var low: bool = g.fuel < g.LOW and g.state == "play"
	var beat := 0.5 + 0.5 * sin(g.clock * lerpf(13.0, 6.0, clampf(g.fuel / g.LOW, 0.0, 1.0)))
	var c := Vector2(g.view.x * 0.5, g.view.y - _low() - 70.0)
	var r := R
	_patch(n, c + Vector2(0.0, -22.0), Vector2(108.0, 88.0), 1.0)
	var arc := PackedVector2Array()
	for i in 25:
		var a := lerpf(FROM, TO, i / 24.0)
		arc.append(c + Vector2.from_angle(a) * (r + sin(i * 1.9) * 0.7))
	n.draw_arc(c, r - 7.0, FROM, lerpf(FROM, TO, g.LOW), 10, Color(RED, lerpf(0.35, 1.0, beat) if low else 0.75), 10.0, true)
	n.draw_polyline(arc, PEN, 3.4, true)
	for i in 5:
		var d := Vector2.from_angle(lerpf(FROM, TO, i / 4.0))
		n.draw_line(c + d * (r - (15.0 if i % 2 == 0 else 10.0)), c + d * (r + 1.0), PEN, 3.0 if i % 2 == 0 else 2.0, true)
	for e: Array in [["E", FROM, RED], ["F", TO, PEN]]:
		var d := Vector2.from_angle(e[1])
		n.draw_string(font, c + d * (r - 29.0) + Vector2(-7.0, 7.0), e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, e[2])
	var shake := sin(g.clock * 61.0) * 0.012 * (1.0 if g.state == "play" and g.fuel > 0.0 else 0.0)
	var d := Vector2.from_angle(lerpf(FROM, TO, needle) + shake)
	n.draw_line(c - d * 10.0, c + d * (r - 10.0), RED, 4.0, true)
	n.draw_circle(c, 7.0, PEN)
	_pump(n, c + Vector2(0.0, -30.0), 0.7, Color(RED if low else PEN, 0.85))
	# the stations reached
	if g.passed > 0:
		var s := str(g.passed)
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		g._text(n, font, s, c + Vector2(-w * 0.5, 50.0), 40, PEN)
	if g.night != null and g.WITH["sky_picture"]:
		_sky(n, c)
	_race(n, font)
	_tag(n, font, low, beat)


## A petrol pump, small, its foot at p.
func _pump(n: Node2D, p: Vector2, k: float, col: Color) -> void:
	n.draw_rect(Rect2(p + Vector2(-8, -22) * k, Vector2(16, 22) * k), col, false, 2.6 * k + 0.6)
	n.draw_rect(Rect2(p + Vector2(-5, -19) * k, Vector2(10, 7) * k), col, true)
	n.draw_line(p + Vector2(-11, 0) * k, p + Vector2(11, 0) * k, col, 3.0 * k, true)
	n.draw_polyline(PackedVector2Array([p + Vector2(8, -8) * k, p + Vector2(13, -8) * k, p + Vector2(13, -2) * k, p + Vector2(17, -2) * k, p + Vector2(17, -16) * k, p + Vector2(12, -21) * k]), col, 2.0 * k + 0.4, true)


## How far it still is, at the edge of the screen on the side it lies. Gone once the station is in sight.
func _tag(n: Node2D, font: Font, low: bool, beat: float) -> void:
	var st: Dictionary = g.stops.ahead()
	var aim: Vector2 = st["c"] if not st.is_empty() else g.road[g.road.size() - 1]
	var d: Vector2 = (aim - g.cam.get_screen_center_position()).rotated(-g.cam_rot)
	d.y *= sin(g.PITCH)
	d *= g._drive_zoom()
	var half: Vector2 = g.view * 0.5
	var seen := absf(d.x) < half.x - 40.0 and absf(d.y) < half.y - 120.0 and not st.is_empty()
	tag_a = move_toward(tag_a, 0.0 if seen or g.state != "play" or told > 0.0 else 1.0, g.get_process_delta_time() * 4.0)
	if tag_a <= 0.0:
		tag = Vector2.ZERO
		return
	var top: float = g._top() + 130.0
	var box := Rect2(Vector2(112.0, top), Vector2(g.view.x - 224.0, g.view.y - top - _low() - 250.0))
	var c := box.get_center()
	var way := d.normalized()
	var want := c + way * minf(box.size.x * 0.5 / maxf(absf(way.x), 0.001), box.size.y * 0.5 / maxf(absf(way.y), 0.001))
	tag = want if tag == Vector2.ZERO else tag.lerp(want, 1.0 - exp(-g.get_process_delta_time() * 4.0))
	var col := Color(RED if low else PEN, tag_a * (lerpf(0.6, 1.0, beat) if low else 1.0))
	var text := "%d m" % (maxi(0, roundi(far / 10.0)) * 10)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	_patch(n, tag, Vector2(66.0, 40.0), tag_a)
	var next: String = g.rival.event_at(g.passed + 1) if g.rival != null else ""
	if next != "":  # (who waits there)
		_patch(n, tag + Vector2(0.0, 40.0), Vector2(50.0, 26.0), tag_a)
		if next == "race":
			_flag(n, tag + Vector2(-17.0, 54.0), 1.0, col)
		else:
			g._text(n, font, "VS", tag + Vector2(-font.get_string_size("VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x * 0.5, 52.0), 34, Color(RED, tag_a))
	_pump(n, tag + Vector2(-w * 0.5 - 6.0, 10.0), 0.95, col)
	g._text(n, font, text, tag + Vector2(-w * 0.5 + 18.0, 10.0), 34, col)
	var room := Vector2(w * 0.5 + 34.0, 34.0 if next == "" or way.y < 0.0 else 72.0)
	var tip := tag + way * minf(room.x / maxf(absf(way.x), 0.001), room.y / maxf(absf(way.y), 0.001))
	var side := way.orthogonal() * 10.0
	n.draw_polyline(PackedVector2Array([tip - way * 13.0 + side, tip, tip - way * 13.0 - side]), col, 4.0, true)


## The screen's lower edge that is not ours (a phone's rounded corners, its home bar).
func _low() -> float:
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0.0
	return clampf(float(win.y - DisplayServer.get_display_safe_area().end.y) * g.view.y / float(win.y), 0.0, 90.0)


## A chequered flag, its foot at p.
func _flag(n: Node2D, p: Vector2, k: float, col: Color) -> void:
	n.draw_line(p, p + Vector2(0, -32) * k, col, 3.0 * k, true)
	for y in 3:
		for x in 5:
			if (x + y) % 2 == 0:
				var o := p + Vector2(1.5 + x * 6.5, -32.0 + y * 6.5 + sin(x * 1.1) * 1.6) * k
				n.draw_rect(Rect2(o, Vector2(6.5, 6.5) * k), col, true)
	n.draw_rect(Rect2(p + Vector2(1.5, -32.0) * k, Vector2(32.5, 19.5) * k), Color(col, col.a * 0.6), false, 1.4 * k)


## Your place in a duel or a race, large for a moment when it changes; and at its start who it is against and what is to be won.
func _race(n: Node2D, font: Font) -> void:
	var rv: Variant = g.rival
	if rv == null or not rv.racing() or g.state != "play" and rv.t > 3.0:
		place = 0
		told = 0.0
		return
	var at: int = rv.place()
	if at != place:
		place = at
		place_t = g.clock
	var top: float = g._top()
	var pop := 1.0 + 0.35 * exp(-(g.clock - place_t) * 5.0)
	var size := int(64.0 * pop)
	_patch(n, Vector2(78.0, top + 62.0), Vector2(62.0, 46.0), 1.0)
	g._text(n, font, str(at), Vector2(38.0, top + 84.0), size, RED if at == 1 else PEN)
	var w := font.get_string_size(str(at), HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	g._text(n, font, "/%d" % (rv.field.size() + 1), Vector2(40.0 + w, top + 84.0), 34, PEN)
	told = maxf(0.0, 6.0 - rv.t)
	var named: float = smoothstep(0.1, 0.5, rv.t) * (1.0 - smoothstep(3.8, 4.6, rv.t))
	if named > 0.0:  # their names beside them for the first few seconds
		var big := 28 if rv.kind == "duel" else 23
		for one: Variant in rv.cars:
			var p: Vector2 = g._on_screen(one.hands.pos) + Vector2(-font.get_string_size(one.car.title, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x * 0.5, -34.0)
			g._text(n, font, one.car.title, p, big, Color(PEN, named))
	var a: float = smoothstep(1.9, 2.3, rv.t) * (1.0 - smoothstep(5.4, 6.2, rv.t))  # (once the station is behind)
	if a <= 0.0:
		return
	var c := Vector2(g.view.x * 0.5, top + 196.0)
	_patch(n, c + Vector2(0.0, -6.0), Vector2(150.0, 60.0), a)
	var line: Array = [["VS", RED], [rv.cars[0].car.title, PEN]] if rv.kind == "duel" else []
	var full := -14.0
	for e: Array in line:
		full += font.get_string_size(e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x + 14.0
	var x := c.x - full * 0.5
	for e: Array in line:
		g._text(n, font, e[0], Vector2(x, c.y), 46, Color(e[1], a))
		x += font.get_string_size(e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x + 14.0
	if line.is_empty():
		_flag(n, c + Vector2(-28.0, 8.0), 1.7, Color(PEN, a))
	var won: String = "+%d%%" % roundi(rv.WIN * 100.0) if rv.kind == "duel" else "1st +%d%%   2nd 3rd +%d%%" % [roundi(rv.PRIZES[0] * 100.0), roundi(rv.PRIZES[1] * 100.0)]
	var ww := font.get_string_size(won, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_pump(n, c + Vector2(-ww * 0.5 - 12.0, 46.0), 0.85, Color(PEN, a))
	g._text(n, font, won, c + Vector2(-ww * 0.5 + 12.0, 46.0), 30, Color(PEN, a))


# ---------------------------------------------------------------- the sky

## The sun's way over the gauge from morning to evening and the moon's through the night, with what comes out of the clouds.
func _sky(n: Node2D, c: Vector2) -> void:
	var night: Node = g.night
	var faint := Color(PEN, 0.35)
	for i in 17:
		if i % 2 == 0:
			n.draw_arc(c, SKY, lerpf(FROM, TO, i / 17.0), lerpf(FROM, TO, (i + 1) / 17.0), 4, faint, 2.0, true)
	var h := fposmod(night.hour, night.ROUND)
	const RISE := 5.6  # (night.gd HOURS: the sun is up from here to dusk)
	const SET := 3.1
	var day: float = fposmod(h - RISE, night.ROUND) / fposmod(SET - RISE, night.ROUND)
	var sun := day <= 1.0
	var u: float = day if sun else (h - SET) / (RISE - SET)
	var p := c + Vector2.from_angle(lerpf(FROM, TO, u)) * SKY
	var edge := smoothstep(0.0, 0.07, u) * (1.0 - smoothstep(0.93, 1.0, u))  # (it comes up and goes down)
	if sun:
		var col := Color(Color(0.9, 0.55, 0.12).lerp(Color(0.86, 0.3, 0.16), smoothstep(0.75, 0.95, u)), edge)
		n.draw_circle(p, 12.0, Color(1.0, 0.82, 0.32, edge))
		n.draw_arc(p, 12.0, 0.0, TAU, 20, col, 2.6, true)
		for k in 8:
			var d := Vector2.from_angle(k * TAU / 8.0 + g.clock * 0.12)
			n.draw_line(p + d * 16.0, p + d * 22.0, col, 2.4, true)
	else:
		var m := PackedVector2Array()
		for k in 15:
			m.append(p + Vector2.from_angle(lerpf(-2.2, 1.4, k / 14.0)) * 14.0)
		for k in 11:
			m.append(p + Vector2(-5.5, 3.5) + Vector2.from_angle(lerpf(1.05, -1.85, k / 10.0)) * 11.5)
		n.draw_colored_polygon(m, Color(0.98, 0.93, 0.72, edge))
		m.append(m[0])
		n.draw_polyline(m, Color(PEN, edge), 2.0, true)
	var rain := smoothstep(0.05, 0.3, night.rain)
	var mist := smoothstep(0.05, 0.4, night.mist)
	var q := p + Vector2(0.0, 8.0)
	if rain > 0.0:
		var storm: bool = g.sky != null and g.sky.storm
		var drops := 2 if night.rain < 0.55 else 4
		for k in drops:
			var f := fposmod(g.clock * 1.5 + k * 0.37, 1.0)
			var o := q + Vector2((k - (drops - 1) * 0.5) * 9.0 - f * 3.0, 10.0 + f * 15.0)
			n.draw_line(o, o + Vector2(-2.0, 7.0), Color(Color(0.25, 0.45, 0.85).lerp(Color(0.6, 0.78, 1.0), pale), rain * (1.0 - f)), 2.6, true)
		if storm:
			var lit := clampf(0.75 + g.night.flash, 0.0, 1.0)
			n.draw_polyline(PackedVector2Array([q + Vector2(3, 4), q + Vector2(-4, 16), q + Vector2(3, 16), q + Vector2(-3, 29)]), Color(0.95, 0.68, 0.1, rain * lit), 3.6, true)
		var body := PackedVector2Array()
		for e: Array in [[Vector2(-15, 2), 9.0, 1.7, 4.7], [Vector2(-3, -5), 12.0, 3.5, 5.9], [Vector2(13, 1), 10.0, 4.5, 7.8]]:
			for k in 8:
				body.append(q + e[0] + Vector2.from_angle(lerpf(e[2], e[3], k / 7.0)) * float(e[1]))
		n.draw_colored_polygon(body, Color(Color(0.8, 0.83, 0.88).lerp(Color(0.42, 0.46, 0.56), 0.75 if storm else pale * 0.6), rain))
		body.append(body[0])
		n.draw_polyline(body, Color(PEN, rain), 2.4, true)
	if mist > 0.0:
		for k in 3:
			var y := k * 8.0 - 2.0
			var x0 := sin(g.clock * 0.8 + k * 1.7) * 4.0
			n.draw_polyline(PackedVector2Array([q + Vector2(x0 - 22, y), q + Vector2(x0 - 8, y - 3), q + Vector2(x0 + 7, y + 2), q + Vector2(x0 + 22, y - 1)]), Color(Color(0.55, 0.6, 0.68).lerp(PEN, pale), mist), 3.6, true)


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
