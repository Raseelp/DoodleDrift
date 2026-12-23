extends RefCounted
## The page of a car's looks (the garage's "paint"): its paints, wheels and the colour of its trail, bought with the points left
## to spend, and its special paint, won with a hard target. A tap on a colour puts it on the car at once; it is yours, and stays
## on, only once it is bought and used. Drawn on front.gd (`f`); the page is 720 wide.

const Lino = preload("res://scripts/ui/lino.gd")
const Looks = preload("res://scripts/looks.gd")
const DriftPoints = preload("res://scripts/drift_points.gd")
const LiveCar = preload("res://scripts/ui/live_car.gd")
const LAMP := Color("23212a")  # (front.gd STAGE)
const DARK := Color("3a3743")
const LIVE_PX := Vector2i(930, 571)

var f: Control
var id := ""
var kind := 0  # which of Looks.KINDS
var sel := {}  # what is tried on: kind -> name
var bought_t := -9.0  # (f.t: when something was bought)
var pts_from := 0
var waiting := true  # the car isn't built yet


func _init(front: Control, car: String, at_kind := "", at_name := "") -> void:
	f = front
	id = car
	sel = Looks.on(f.cfg, id)
	if at_kind != "":
		kind = maxi(0, Looks.KINDS.find(at_kind))
		sel[at_kind] = at_name


func _pick(name: String) -> void:
	f._tap()
	sel[Looks.KINDS[kind]] = name


func _buy(name: String) -> void:
	var cfg: ConfigFile = f.g._load()
	pts_from = Looks.left(cfg)
	if not Looks.buy(cfg, id, Looks.KINDS[kind], name):
		return
	cfg.save(f.g.SAVE)
	f.cfg = cfg
	bought_t = f.t
	Sfx.ui("ui/best", -4.0)
	Game.vibrate(25)


func _use(name: String) -> void:
	var cfg: ConfigFile = f.g._load()
	Looks.use(cfg, id, Looks.KINDS[kind], name)
	cfg.save(f.g.SAVE)
	f.cfg = cfg
	f._tap()
	if id == f._car():
		f.g._wear(id)


## Whether something on it is moving.
func moves() -> bool:
	return waiting or f.t - bought_t < 1.4 or Looks.KINDS[kind] == "smoke"


func draw(v: Vector2) -> void:
	var cfg: ConfigFile = f.cfg
	var top: float = f._top()
	var dy: float = f._bottom() - 1600.0
	var mid: float = f.mid_x
	var ku := clampf((866.0 + dy - top) / 866.0, 0.45, 1.0)
	var k_: String = Looks.KINDS[kind]
	var name: String = sel[k_]
	f.draw_rect(Rect2(Vector2(-mid, 0.0), v), LAMP)
	# the stage and the car, made smaller on a short screen
	f._tf(Vector2(360.0 * (1.0 - ku), top), 0.0, Vector2(ku, ku))
	f._stage_lamps(500.0)
	var fe := (369.0 + mid) / ku
	f.draw_colored_polygon(PackedVector2Array([Vector2(360 - fe, 503), Vector2(90, 496), Vector2(230, 503), Vector2(400, 497), Vector2(560, 504), Vector2(360 + fe, 498), Vector2(360 + fe, 866), Vector2(360 - fe, 866)]), Lino.PAPER)
	for c: Array in [[Vector2(-20, 640), Vector2(180, 560), Vector2(420, 560), Vector2(740, 700)], [Vector2(-20, 780), Vector2(240, 640), Vector2(520, 700), Vector2(740, 600)], [Vector2(60, 880), Vector2(200, 700), Vector2(500, 640), Vector2(700, 860)]]:
		var arc := PackedVector2Array()
		for i in 25:
			arc.append((c[0] as Vector2).bezier_interpolate(c[1], c[2], c[3], i / 24.0))
		f.draw_polyline(arc, Color("d5d0c4"), 16.0, true)
	if k_ == "smoke":
		var col: Color = Looks.TRAIL[id] if name == "" else Looks.color("smoke", name)
		for i in 7:
			var u := fposmod(f.t * 0.5 + i / 7.0, 1.0)
			_puff(Vector2(560 + u * 150, 700 - u * 70 + (i % 3) * 22), 24 + u * 54, i + 3, col, u)
	var at := Rect2(50, 392, 620, 620.0 * 399.0 / 650.0)
	var live: SubViewport = f._live(true)
	waiting = not live.from_side(id, sel, LIVE_PX)
	if not waiting:
		f.draw_texture_rect(live.get_texture(), at, false)
	else:
		f.draw_texture_rect(Lino.my_pic(id), at, false)  # (until it is built)
	f.draw_colored_polygon(PackedVector2Array([Vector2(360 - fe, 846), Vector2(120, 839), Vector2(300, 847), Vector2(470, 840), Vector2(620, 848), Vector2(360 + fe, 841), Vector2(360 + fe, 880), Vector2(360 - fe, 880)]), LAMP)
	var b: float = f.t - bought_t
	if b >= 0.0 and b < 1.2:
		var e := Lino.out3(minf(1.0, b / 0.7))
		Lino.chips(f, 7, Vector2(360, 560), 360, 240, 30, 0.3 + 0.9 * e, 1.0 - clampf((b - 0.6) / 0.6, 0.0, 1.0))
	f._tf(Vector2.ZERO)
	f.draw_rect(Rect2(-mid, 860.0 + dy, v.x, v.y), LAMP)
	# back, and the points left to spend
	Lino.icon(f, "back", Vector2(58 - mid, top + 86), 1.35, Lino.PAPER)
	f.hits.append([Rect2(-mid, top, 150, 160), func(): f.back()])
	var left := Looks.left(cfg)
	Lino.text(f, Lino.thousands(int(lerpf(pts_from, left, Lino.ss(0.0, 1.0, b / 0.8))) if b < 0.8 else left), Vector2(690, top + 196 * ku), 64, Lino.GOLD, 1)
	Lino.cap(f, "points", Vector2(690, top + 196 * ku + 36), 29, Lino.PALE, 1)
	# what there is to choose
	for i in Looks.KINDS.size():
		var cx := 136.0 + i * 224.0
		var word: String = Looks.KINDS[i]
		if i == kind:
			Lino.block(f, Rect2(cx - 108, 872 + dy, 216, 74), Lino.PAPER, i + 3, {"n": 0})
		Lino.text(f, word, Vector2(cx, 924 + dy), 42, Lino.INK if i == kind else Lino.PAPER, 0)
		f.hits.append([Rect2(cx - 108, 868 + dy, 216, 78), func():
			if kind != i:
				f._tap()
				sel[Looks.KINDS[kind]] = Looks.on(f.cfg, id)[Looks.KINDS[kind]]  # (what was only tried on comes off)
				kind = i])
	f.draw_rect(Rect2(28, 946 + dy, 664, 4), Lino.PAPER)
	var paint := k_ == "paint"
	var h := 90.0 if paint else 116.0
	var all := Looks.choices(id, k_)
	for i in all.size():
		_swatch(i, all[i], Vector2(34 + (i % 4) * 168, (970 if paint else 974) + dy + (i / 4) * (144 if paint else 190)), h)
	var price := 0
	for e: Array in all:
		if e[0] == name:
			price = e[2]
	if paint:
		_special(dy)
	var r := Rect2(34, 1424 + dy, 652, 144) if paint else Rect2(34, 1396 + dy, 652, 158)
	var z := 84.0 if paint else 92.0
	var down: bool = f._on_it(r)
	if name == Looks.SPECIAL and not Looks.has(cfg, id, k_, name):
		Lino.button(f, r, "beat a hard target", {"c": Lino.PALE if down else Lino.PAPER, "z": z})
		f.hits.append([r, func(): f._tap(); f._go("maps", 1)])
	elif not Looks.has(cfg, id, k_, name):
		if left < price:
			Lino.button(f, r, Lino.thousands(price - left) + " more points", {"c": LAMP, "line": Lino.PALE, "z": z})
		else:
			Lino.button(f, r, "buy, " + Lino.thousands(price), {"c": Color("a3260f") if down else Lino.RED, "z": z})
			f.hits.append([r, func(): _buy(name)])
	elif Looks.on(cfg, id)[k_] == name:
		Lino.button(f, r, "yours", {"c": LAMP, "line": Lino.PALE, "z": z})
	else:
		Lino.button(f, r, "use this", {"c": Lino.PALE if down else Lino.PAPER, "z": z})
		f.hits.append([r, func(): _use(name)])


func _swatch(i: int, e: Array, at: Vector2, h: float) -> void:
	var k_: String = Looks.KINDS[kind]
	var on: bool = sel[k_] == e[0]
	if on:
		Lino.block(f, Rect2(at - Vector2(7, 7), Vector2(160, h + 14)), Lino.PAPER, i + 2, {"n": 0})
	var smoke := k_ == "smoke"
	Lino.block(f, Rect2(at, Vector2(146, h)), DARK if smoke else e[1], i + 4, {"n": 0, "line": Lino.INK if on else Lino.PAPER, "lw": 3.0})
	if smoke:
		_puff(at + Vector2(73, 66), 46, i + 3, e[1], 0.0)
	if Looks.has(f.cfg, id, k_, e[0]):
		Lino.text(f, "yours", at + Vector2(73, h + 38), 31, Lino.GOLD, 0)
	else:
		Lino.text(f, Lino.thousands(e[2]), at + Vector2(73, h + 39), 34, Lino.PAPER, 0)
	f.hits.append([Rect2(at, Vector2(146, h + 40)), _pick.bind(e[0])])


## The wide row of the paint only this car can win.
func _special(dy: float) -> void:
	var won := Looks.has(f.cfg, id, "paint", Looks.SPECIAL)
	var r := Rect2(34, 1268 + dy, 652, 126)
	if sel["paint"] == Looks.SPECIAL:
		Lino.block(f, r.grow(10.0), Lino.PAPER, 3, {"n": 0})
	Lino.block(f, r, DARK, 4, {"n": 0})
	var pic: Texture2D = f._pic("res://art/ui/win/paint_%s.webp" % id)
	f.draw_texture_rect(pic, Rect2(44, 1274 + dy, 186, 114), false, Color.WHITE if won else Color(0.8, 0.8, 0.85))
	var word: String = DriftPoints.PAINT[id]
	Lino.text(f, word, Vector2(250, 1350 + dy), Lino.fit(word, 66, 270), Lino.PAPER if won else Lino.PALE)
	if won:
		Lino.text(f, "yours", Vector2(664, 1346 + dy), 44, Lino.GOLD, 1)
	else:
		Lino.icon(f, "lock", Vector2(638, 1331 + dy), 1.3, Lino.PALE)
	f.hits.append([r, _pick.bind(Looks.SPECIAL)])


## A cut-out puff (the design's), paler as it goes.
func _puff(at: Vector2, r: float, seed_: int, col: Color, u: float) -> void:
	var q := Lino.Rnd.new(seed_)
	var parts := [Vector3(0, 0, 0.72)]
	for i in 6:
		var a := i * 1.047 + q.f() * 0.6
		parts.append(Vector3(cos(a) * 0.56, sin(a) * 0.42, 0.34 + q.f() * 0.2))
	for p: Vector3 in parts:
		_dot(at + Vector2(p.x, p.y) * r, p.z * r + 3.0, Lino.INK.lerp(Lino.PAPER, u))
	for p: Vector3 in parts:
		_dot(at + Vector2(p.x, p.y) * r, p.z * r, col.lerp(Lino.PAPER, u))


static var discs := {}  # how many pixels across -> the picture of a round spot


## A round spot with a soft edge, from a picture about as big as it is drawn: the 140 of the smoke tab go to the screen in a
## few goes (as circles, each was built anew every frame, and that was most of the tab's work).
func _dot(at: Vector2, r: float, col: Color) -> void:
	var px := 16
	while px * 0.375 < r * f.get_viewport().get_final_transform().x.x and px < 512:
		px *= 2
	if not discs.has(px):
		var g := GradientTexture2D.new()
		g.width = px
		g.height = px
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.gradient = Gradient.new()
		g.gradient.offsets = PackedFloat32Array([0.75 - 1.8 / px, 0.75 + 1.8 / px])  # (the spot is three quarters of it across)
		g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		discs[px] = ImageTexture.create_from_image(g.get_image())
	var h := r / 0.75
	f.draw_texture_rect(discs[px], Rect2(at - Vector2(h, h), Vector2(h, h) * 2.0), false, col)
