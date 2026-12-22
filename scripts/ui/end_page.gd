class_name EndPage
## The page a run, a lap or a race ends on (the "N" drawings): the stopped game, greyed, in an ink frame at the top with what
## happened on a tag; under it on paper the big result, a strip that says what it means, three numbers, a row of cuts (or of
## what was won), and the buttons. Every mode fills the same dictionary; this only lays it out.
##
## d: tag, title, title_col, medal (0-3), strip [left, right, colour], stats [[caption, value, colour?]],
##    row {n, u, col, cap, mark (index of the cut the gold mark is under, -1: none)}, wins [[kind, caption]],
##    next (label of the red button; "" for the plain "again"), hold_col (the colour of "again"), ink_top (the frame filled with ink)
## Returns the frame's inside (to draw a map in), and fills `taps` with [Rect2, name] for home, again, next,
## start over, continue.

const M := 24.0
const Pages = preload("res://scripts/ui/pages.gd")


static func draw(n: CanvasItem, view: Vector2, d: Dictionary, tt: float, tap: Variant, taps: Array) -> Rect2:
	var W := view.x
	var st := Lino.safe_top(n)
	var vb := view.y - Lino.safe_bottom(n)
	var short := view.y < 1180.0  # (short screens: the picture shrinks first, then the gaps)
	var gap := 0.7 if short else 1.0
	var btn_h := 124.0
	var by := vb - M - btn_h
	var y := by - 30.0 * gap
	var wins: Array = d.get("wins", [])
	var row: Dictionary = d.get("row", {})
	var stats: Array = d.get("stats", [])
	var y_wins := 0.0
	var y_row := 0.0
	if not wins.is_empty():
		y_wins = y
		y -= 112.0 * gap
	elif not row.is_empty():
		y_row = y
		y -= 84.0 * gap
	var y_stats := y
	if not stats.is_empty():
		y -= 96.0 * gap
	var y_strip := y
	if d.has("strip"):
		y -= 84.0 * gap
	var title_z := 172.0 if not short else 150.0
	var y_title := y - 6.0
	var top := y_title - title_z * 0.76 - 24.0 * gap
	var ink_top: bool = d.get("ink_top", false)
	# paper over everything but the picture's frame
	var a := smoothstep(0.0, 0.25, tt)
	var frame := Rect2(M, st + M, W - 2.0 * M, maxf(120.0, top - 14.0 - st - M))
	var paper := Color(Lino.PAPER, a)
	n.draw_rect(Rect2(0, 0, W, frame.position.y), paper)
	n.draw_rect(Rect2(0, frame.end.y, W, view.y - frame.end.y), paper)
	n.draw_rect(Rect2(0, frame.position.y, frame.position.x, frame.size.y), paper)
	n.draw_rect(Rect2(frame.end.x, frame.position.y, W - frame.end.x, frame.size.y), paper)
	if ink_top:
		n.draw_rect(frame, Color(Lino.INK, a))
	n.draw_rect(frame.grow(-5.0), Color(Lino.INK, a), false, 10.0)
	var tag: String = d.get("tag", "")
	if tag != "":
		var tz := 38.0
		var tw := Lino.width(tag, tz) + 40.0
		Lino.block(n, Rect2(frame.position.x, frame.end.y - 64.0, tw, 64.0), Color(Lino.PAPER if ink_top else Lino.INK, a), 41, {"n": 0})
		Lino.text(n, tag, Vector2(frame.position.x + 20.0, frame.end.y - 18.0), tz, Color(Lino.INK if ink_top else Lino.PAPER, a))
	# the result, popping in
	var title: String = d.get("title", "")
	var medal: int = d.get("medal", 0)
	var room := W - 2.0 * M - (150.0 if medal > 0 else 0.0)
	var z := Lino.fit(title, title_z, room)
	var k := Lino.pop(tt - 0.15, 0.18, 0.2) if tt > 0.15 else 0.0
	if k > 0.0:
		var c := Vector2(M, y_title)
		n.draw_set_transform(c * (1.0 - k), 0.0, Vector2(k, k))
		Lino.text(n, title, c, z, d.get("title_col", Lino.INK))
		n.draw_set_transform(Vector2.ZERO)
		if medal > 0:
			var mc := Vector2(M + Lino.width(title, z) + 80.0, y_title - z * 0.36)
			Lino.big_medal(n, medal, mc, 56.0 * k)
	# the strip
	var sa := smoothstep(0.35, 0.55, tt)
	if d.has("strip") and sa > 0.0:
		var s: Array = d["strip"]
		var col: Color = s[2]
		var tc := Lino.INK if col == Lino.GOLD else Lino.PAPER
		var r := Rect2(M, y_strip - 72.0, W - 2.0 * M, 62.0)
		Lino.block(n, Rect2(r.position, Vector2(r.size.x * Lino.out3(sa), r.size.y)), col, 51, {"n": 2})
		var lz := Lino.fit(s[0], 40.0, r.size.x - 40.0 - Lino.width(s[1], 40.0))
		Lino.text(n, s[0], r.position + Vector2(20, 45), lz, Color(tc, sa))
		Lino.text(n, s[1], Vector2(r.end.x - 20, r.position.y + 45), 40.0, Color(tc, sa), 1)
	# the numbers
	var na := smoothstep(0.5, 0.75, tt)
	for i in stats.size():
		var e: Array = stats[i]
		var x: float = [M, W * 0.5 - 80.0, W - M][i] if stats.size() == 3 else M + i * (W - 2.0 * M) / stats.size()
		var al := 1 if i == 2 and stats.size() == 3 else -1
		Lino.cap(n, e[0], Vector2(x, y_stats - 58.0), 24, Color(Lino.MUT, na), al)
		var vz := Lino.fit(e[1], 46.0, (W - 2.0 * M) / 3.0 - 8.0)
		Lino.text(n, e[1], Vector2(x, y_stats - 10.0), vz, Color(e[2] if e.size() > 2 else Lino.INK, na), al)
	# the row of cuts, or of what was won
	var ra := smoothstep(0.65, 0.9, tt)
	if not row.is_empty() and ra > 0.0:
		var cn: int = row.get("n", 16)
		var cw := W - 2.0 * M
		Lino.cuts(n, M, y_row - 66.0, cw, 26.0, cn, float(row.get("u", 0.0)) * ra, row.get("col", Lino.INK), Color(Lino.PALE, ra))
		var mk: int = row.get("mark", -1)
		if mk >= 0:
			var mx := M + (mk + 0.5) * cw / cn
			n.draw_colored_polygon(PackedVector2Array([Vector2(mx - 10, y_row - 32), Vector2(mx + 10, y_row - 32), Vector2(mx, y_row - 18)]), Color(Lino.GOLD, ra))
		if row.get("cap", "") != "":
			Lino.cap(n, row["cap"], Vector2(M, y_row - 4.0), 24, Color(Lino.MUT, ra))
	for i in wins.size():
		var e: Array = wins[i]
		var c := Vector2(M + 60.0 + i * (W - 2.0 * M - 120.0) / maxf(1.0, wins.size() - 1.0), y_wins - 62.0)
		var wa := smoothstep(0.65 + i * 0.12, 0.85 + i * 0.12, tt)
		if wa <= 0.0:
			continue
		var kind: String = e[0]
		if kind.begins_with("medal"):
			Lino.ribbon(n, c + Vector2(0, -6), 22.0 * wa)
			Lino.medal(n, int(kind.substr(5)), c + Vector2(0, 8), 24.0 * wa, Lino.INK)
		elif kind.begins_with("car:"):
			var pic := Lino.car_pic(kind.substr(4))
			if pic != null:
				n.draw_texture_rect(pic, Rect2(c - Vector2(62, 38) * wa, Vector2(124, 76) * wa), false)
		elif kind == "lock":
			Lino.icon(n, "lock", c, 1.0 * wa, Lino.MUT)
		elif kind.begins_with("podium"):
			_podium(n, c + Vector2(-48, 26), 1.4 * wa, int(kind.substr(6)))
		Lino.cap(n, e[1], Vector2(c.x, y_wins - 6.0), 24, Color(Lino.MUT, wa), 0)
	# the buttons
	var ba := smoothstep(0.8, 1.05, tt)
	if ba <= 0.0:
		return frame
	var off := (1.0 - Lino.out3(ba)) * 60.0
	var home := Rect2(M, by + off, 150.0, btn_h)
	Lino.button(n, home, "", {"c": Lino.INK, "icon": "home", "s": 61})
	taps.append([home, "home"])
	var nxt: String = d.get("next", "")
	var hold_col: Color = d.get("hold_col", Lino.INK)
	if nxt == "":
		var ar := Rect2(M + 166.0, by + off, W - 2.0 * M - 166.0, btn_h)
		Lino.button(n, ar, "again", {"c": _down(hold_col, ar, tap), "s": 62})
		taps.append([ar, "again"])
	else:
		var again := Rect2(M + 166.0, by + off, 124.0, btn_h)
		Lino.button(n, again, "", {"c": Lino.PAPER, "icon": "again", "s": 63})
		taps.append([again, "again"])
		var nr := Rect2(M + 306.0, by + off, W - 2.0 * M - 306.0, btn_h)
		Lino.button(n, nr, nxt, {"c": _down(Lino.RED, nr, tap), "s": 64})
		taps.append([nr, "next"])
	if d.get("continue", false):
		var cr := Rect2(W - M - 330.0, frame.position.y + 20.0, 200.0, 72.0)  # (left of the settings gear: pause_note.gd)
		Lino.button(n, cr, "continue", {"c": Lino.PAPER, "s": 65})
		taps.append([cr, "continue"])
	return frame


## A button's colour, darker while a finger is on it.
static func _down(col: Color, r: Rect2, tap: Variant) -> Color:
	if tap == null or not tap.holds(r):
		return col
	return Pages.PRESSED if col == Lino.RED else (Lino.DIM if col == Lino.INK else Lino.PALE)


## The pause: the game stays as it is above (greyed); on paper below "paused", three numbers of the run, the red "go on", and
## start over and home, which ask once more (asked: the one that does).
static func pause(n: CanvasItem, stats: Array, tt: float, fade: float, taps: Array, tap: Variant, asked: String) -> void:
	var s := Pages.sheet(n)
	var m: float = s["m"]
	var up := (1.0 - Lino.out3(smoothstep(0.0, 0.3, tt))) * 80.0 + (1.0 - fade) * 200.0 - float(s["d"])
	var a := smoothstep(0.0, 0.2, tt) * fade
	n.draw_rect(Rect2(-m, 930.0 + up, s["w"], 1000.0), Color(Lino.PAPER, a))
	n.draw_rect(Rect2(-m, 924.0 + up, s["w"], 6.0), Color(Lino.INK, a))
	Lino.text(n, "paused", Vector2(36, 1062.0 + up), 118, Color(Lino.INK, a))
	for i in stats.size():
		var e: Array = stats[i]
		var x: float = [38.0, 290.0, 684.0][i]
		var al := 1 if i == 2 else -1
		Lino.cap(n, e[0], Vector2(x, 1120.0 + up), 29, Color(Lino.MUT, a), al)
		Lino.text(n, e[1], Vector2(x, 1170.0 + up), Lino.fit(e[1], 48.0, 230.0), Color(e[2] if e.size() > 2 else Lino.INK, a), al)
	var go := Rect2(34, 1204.0 + up, 652, 164)
	Lino.button(n, go, "go on", {"c": Color(_down(Lino.RED, Pages.on_screen(go), tap), a), "z": 100.0, "s": 71})
	taps.append([Pages.on_screen(go), "go on"])
	for i in 2:
		var what: String = ["start over", "home"][i]
		var r := Rect2(34.0 + i * 334.0, 1386.0 + up, 318, 140)
		if asked == what:
			Lino.button(n, r, "leave?", {"c": Color(_down(Lino.INK, Pages.on_screen(r), tap), a), "s": 74, "z": 72.0})
		else:
			Lino.block(n, r, Color(_down(Lino.PAPER, Pages.on_screen(r), tap), a), 72 + i, {"line": Color(Lino.INK, a), "n": 0})
			Lino.text(n, what, r.get_center() + Vector2(0, 21), Lino.fit(what, 58.0, 278.0), Color(Lino.INK, a), 0)
		taps.append([Pages.on_screen(r), what])
	Pages.done(n)


## A small podium: 2, 1, 3, with the place that was won in gold.
static func _podium(n: CanvasItem, at: Vector2, k: float, won: int) -> void:
	var steps := [[Vector2(0, -26), Vector2(30, 26), 2], [Vector2(32, -40), Vector2(32, 40), 1], [Vector2(66, -14), Vector2(30, 14), 3]]
	for s in steps:
		var r := Rect2(at + (s[0] as Vector2) * k, (s[1] as Vector2) * k)
		n.draw_rect(r, Lino.GOLD if s[2] == won else Lino.PAPER)
		n.draw_rect(r, Lino.INK, false, 2.0)
		if r.size.y > 24:
			Lino.text(n, str(s[2]), Vector2(r.get_center().x, r.end.y - 5), 20 * k, Lino.INK, 0)
