extends "res://scripts/drift.gd"
## The car park: the first fixed map (docs/gameplay-loop-plan.md). The same car, marks, smoke and sound as the
## endless run (drift.gd), on a walled lot instead of a road: no road is laid, nothing is made up as it goes.
## ROUGH VERSION 4 (2026-12-12). The whole lot is open: drive anywhere, with things to try written on the ground
## (as Absolute Drift does) and ticked off as you do them. Crossing the start line the right way starts a timed
## run of three laps through the gates; leaving the course just drops it. Loose things fly when hit (a gate's cone in a lap: a
## second); a wall or a parked car knocks the car aside and slows it.
## The lot is tall, with its long runs up and down, because the phone shows far more that way than sideways.
## The full drawing and the final medal times come after. From the dev settings; main.gd start_map.

const Brush = preload("res://scripts/brush.gd")
const Ink = preload("res://scripts/ink.gd")
const Kit = preload("res://scripts/street_kit.gd")
const Land = preload("res://scripts/car_park_land.gd")
const LOT := Rect2(0, 0, 2000, 3000)  # world px (a car is 76 long)
const START := Vector2(1700, 2500)  # the car waits here, facing up, a little before the line
const GYM_START := Vector2(1745, 1935)  # and for the gymkhana here, facing left, before its line
const CONE_R := 9.0
const LAPS := 3  # a timed run
const GATE_EASE := 70.0  # a gate still counts this far outside its cones
const CONE_SECS := 1.0
const RED_INK := Color(0.75, 0.16, 0.15, 0.9)
const PEN := Color(0.15, 0.15, 0.19, 0.92)
## The lap: corner points, rounded by CORNER. Only a guide (drawn faintly on the ground); the gates decide.
const LAP := [Vector2(1700, 300), Vector2(1150, 300), Vector2(1150, 1250), Vector2(300, 1250), Vector2(300, 1800),
	Vector2(850, 1800), Vector2(850, 2300), Vector2(300, 2300), Vector2(300, 2700), Vector2(1700, 2700)]
const MARKS_FADE := 0.6  # tyre marks and rips start to fade this many laps after they were made
const MARKS_GONE := 1.0  # and are gone by this many
const CORNER := 198.0
## Each gate: its two cones and the way through it. The first is the start and finish line.
const GATES := [
	[Vector2(1570, 2380), Vector2(1780, 2380), Vector2.UP],
	[Vector2(1580, 1300), Vector2(1800, 1300), Vector2.UP],
	[Vector2(1425, 180), Vector2(1425, 420), Vector2.LEFT],
	[Vector2(1030, 800), Vector2(1260, 800), Vector2.DOWN],
	[Vector2(720, 1130), Vector2(720, 1370), Vector2.LEFT],
	[Vector2(180, 1525), Vector2(420, 1525), Vector2.DOWN],
	[Vector2(740, 2050), Vector2(960, 2050), Vector2.DOWN],
	[Vector2(180, 2500), Vector2(420, 2500), Vector2.DOWN],
	[Vector2(1000, 2590), Vector2(1000, 2810), Vector2.RIGHT],
]
## Things to try: id: [the words on the ground, where (their middle)].
const TASKS := {
	"right": ["donut to the right|two times round", Vector2(1290, 1440)],
	"left": ["donut to the left|two times round", Vector2(1290, 2372)],
	"eight": ["figure of eight|round both tyres", Vector2(1085, 1895)],
	"fuel": ["drift all the way|round the fuel stop", Vector2(520, 1010)],
	"gap": ["drift|through|the gap", Vector2(1425, 862)],
	"slalom": ["weave through|the cones", Vector2(1860, 2560)],
	"wall": ["drift along the wall|for 2 seconds", Vector2(700, 2915)],
	"boxes": ["knock over|all the boxes", Vector2(140, 2050)],
	"long": ["hold one drift|for 8 seconds", Vector2(640, 130)],
	"jump": ["jump over|the two cars", Vector2(1880, 1110)],
	"close": ["slide close past 5 cars|in one combo", Vector2(1425, 440)],
	"combo": ["reach a x5 combo", Vector2(1330, 2890)],
}
const TYRE_A := Vector2(1290, 1660)
const TYRE_B := Vector2(1290, 2130)
const FUEL := Rect2(430, 480, 180, 260)
const SLALOM_X := 1860.0
const SLALOM := [2380.0, 2170.0, 1960.0, 1750.0, 1540.0]
## The ramp: drive up it (towards the top of the page) and fly off its far edge.
const RAMP := Rect2(1825, 945, 110, 110)
const RAMP_H := 26.0
## The gymkhana: from its line through these in order, then back over the line: [what to do, where].
const GYMKHANA := false  # put away for now (2026-12-16): its line isn't painted and starts nothing; the menu leaves it out too (home_menu.gd MAPS)
const GYM_LINE := [Vector2(1560, 1835), Vector2(1560, 2035)]
const GYM := [
	["donut to the right round the top tyres", TYRE_A],
	["donut to the left round the bottom tyres", TYRE_B],
	["drift through the gap", Vector2(1425, 872)],
	["drift all the way round the fuel stop", Vector2(520, 610)],
	["knock over 6 boxes", Vector2(450, 2050)],
	["back over the line", Vector2(1560, 1935)],
]
## Gold, silver, bronze times (s) for each car: the timed run, then the gymkhana. (First guesses, set from a test
## driver's times: to be set again from real ones.)
const MEDALS := {
	"run": {"datsun": 98.5, "pickup": 95.0, "evo": 84.2, "s14": 75.3, "r34": 73.0, "mustang": 69.4, "buggy": 70.5, "polestar": 73.6, "shelby": 62.3},
	"gym": {"datsun": 49.8, "pickup": 49.2, "evo": 47.5, "s14": 45.1, "r34": 45.1, "mustang": 43.9, "buggy": 43.6, "polestar": 46.3, "shelby": 41.5},
}
const MEDAL_NAMES := ["", "bronze", "silver", "gold"]
const MEDAL_PAY := [0, 50, 100, 200]  # confetti, the first time each is won
const TASK_PAY := 50
const HEIGHTS := {"fuel": 46.0, "wall": 15.0}
const READY := 0.6  # a retry pulls away by itself after this long
const FADE := 0.22

static var baked_lot := [{}, {}, {}, {}]

var pen: StartPage  # its pencil and its parked cars, van and lamps (never shown as a page itself)
var solids: Array = []  # what stops the car: {poly, box}
var cars_at: Array = []  # [place, angle]
var loose: Array = []  # what flies when hit: {kind (cone, box), gate, home, p, hit, t, body: what it is while it lies about (roadside.gd)}
var cone_layer: Node2D
var gate_layer: Node2D
var ink_mat: ShaderMaterial  # what stands, in ink and brush (ink.gd), through the same camera
var load_line: Node2D  # on the cover: a pencil line filling while the land is drawn
var land: Land  # everything outside the wall
var slant_pic: ShaderMaterial  # the same camera for pictures with nothing behind them (their colour already multiplied by how solid it is)
var slant: ShaderMaterial  # draws everything on the ground as the slanted camera sees it
var stands: Array = []  # what stands up off the ground: {node, at, r}
var lot_pics: Array[Sprite2D] = []
var fade_rect: ColorRect
var event := "run"  # what was chosen on the way here: "run" (time attack) or "gym"; both can be driven either way
var gone := 0.0  # how far the car has driven since the map was opened
var lap_long := 1.0  # once round the lap
var first := true  # the first go waits for a hold
var ready_t := 0.0
var next_gate := 0
var lap_on := false
var run_t := 0.0
var lap_no := 1
var cones_hit := 0
var final_t := 0.0
var best_t := 0.0  # 0: none yet
var last_best := 0.0  # the best before this lap
var lap_done := -9.0  # when the last lap ended (its time shows for a while)
var knock_t := -9.0
# the things to try
var did := {}
var did_t := -9.0
var did_last := ""
var round_a := 0.0  # how far round each has been drifted in one go (radians, + to the right)
var round_b := 0.0
var round_f := 0.0
var loose_t := 0.0  # since the car last slid
var slide_t := 0.0  # this drift so far
var slide_side := 0.0
var wall_t := 0.0
var gym := -1  # the gymkhana's step (-1: not on)
var gym_round := 0.0
var close_by := {}  # solids the car is sliding close past now
var close_n := 0
var car_id := ""
var res := {}  # the last event's result, shown for a while: {t, last, medal, from}
var rec := PackedVector3Array()  # this run so far, every REC s: (x, y, heading)
var ghost := PackedVector3Array()  # the best run like it, driven beside you
var ghost_layer: Node2D
var folk: Array = []  # the people standing about: {p, segs, rate, len, hit}
var folk_layer: Node2D
const REC := 0.1
var save_as := "car_park"  # (the name its times and ghosts are kept under)
var eight := []  # [which tyres, which way, when]: the first half of a figure of eight
var weave := 0
var weave_side := 0.0


func _ready() -> void:
	super._ready()
	depth.strength = 0.0  # level ground
	if _elsewhere():
		return
	pen = StartPage.new()
	pen.g = self
	pen.mips = true
	pen.art_scale = 1.6  # (as sharp as the phone shows it)
	add_child(pen)
	_lay_out()
	var pic: Sprite2D
	var all := LOT.grow(60.0)
	for k in 4:  # (in four pictures: one would be over some phones' largest)
		var part := Rect2(all.position + all.size * 0.5 * Vector2(k % 2, k / 2), all.size * 0.5)
		pic = Sprite2D.new()
		pic.centered = false
		pic.position = part.position
		pic.scale = Vector2.ONE / pen.art_scale
		world.add_child(pic)
		world.move_child(pic, road_layer.get_index() + 1)
		pic.visible = false  # (it only holds the picture: shown on a fine grid, so the slant bends it evenly)
		var flat := _grid(part, 50.0, Vector2.ONE / part.size, part.position)
		flat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		world.add_child(flat)
		world.move_child(flat, road_layer.get_index() + 1)
		pic.texture_changed.connect(func() -> void: flat.texture = pic.texture)
		lot_pics.append(pic)
		pen._bake(pic, part, _draw_lot, func() -> String: return "lot8", baked_lot[k])
	paper.visible = false
	var sheet := _grid(LOT.grow(1300.0), 100.0, Vector2.ONE / paper.texture.get_size(), Vector2.ZERO)
	sheet.texture = paper.texture
	sheet.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	world.add_child(sheet)
	world.move_child(sheet, 0)
	gate_layer = DrawNode.new()
	gate_layer.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	gate_layer.draw_fn = _draw_gates
	world.add_child(gate_layer)
	world.move_child(gate_layer, road_layer.get_index() + 5)
	cone_layer = DrawNode.new()
	cone_layer.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	cone_layer.draw_fn = _draw_cones
	world.add_child(cone_layer)
	world.move_child(cone_layer, top.get_index())
	folk_layer = DrawNode.new()
	folk_layer.draw_fn = _draw_folk
	world.add_child(folk_layer)
	world.move_child(folk_layer, cone_layer.get_index())
	_people()
	var cfg := _load()
	car_id = String(cfg.get_value("dev", "car", Vehicles.STARTER))
	if not CARS.has(car_id):
		car_id = Vehicles.STARTER
	ghost_layer = DrawNode.new()
	ghost_layer.draw_fn = _draw_ghost
	ghost_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	world.add_child(ghost_layer)
	world.move_child(ghost_layer, top.get_index())
	for id in cfg.get_value("map_" + save_as, "tasks", []):
		did[id] = true
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.97, 0.965, 0.95, 0.0)
	fade_rect.size = view
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade_rect)
	ui.move_child(fade_rect, 0)  # (under the writing)
	get_viewport().size_changed.connect(_fit)
	_stand_up()
	_slant_all()
	mark_group = 6
	var way := _lap_line()
	lap_long = 0.0
	for k in way.size() - 1:
		lap_long += way[k].distance_to(way[k + 1])
	land = Land.new(self)
	land.setup(1)
	load_line = StartPage.DrawNode.new()
	load_line.draw_fn = _draw_load
	fade_rect.add_child(load_line)
	fade_rect.color.a = 1.0
	world.move_child(land.far_group, (stands[0]["node"] as Node).get_index())
	world.move_child(land.near_group, cone_layer.get_index())
	_reset()


## Another map built on this one says true, and lays itself out.
func _elsewhere() -> bool:
	return false


## Draws a little more of the place; true while there is more to do. Never while driving.
func _laying() -> bool:
	if land.queue.is_empty():
		return false
	land.build()
	return true


func _laid() -> float:
	return land.got()


func _fit() -> void:
	fade_rect.size = get_viewport_rect().size


# ---------------------------------------------------------------- none of the endless road

func _grow_road(_ahead := 0.0) -> void:
	pass


func _chunk(from: int, to := -1, parent: Node = null) -> Node2D:
	return super._chunk(from, to, parent) if _elsewhere() else null


func _ground(p: Vector2) -> float:
	if RAMP.has_point(p) and sin(vdir) < -0.5:
		return RAMP_H * (RAMP.end.y - p.y) / RAMP.size.y
	return 0.0


## Off the ramp's far edge the car flies, further the faster it goes; nothing on the ground touches it up there.
func _fly(was: Vector2, delta: float) -> void:
	if airborne:
		car_vz -= GRAVITY * delta
		car_z += car_vz * delta
		if car_z <= 0.0:
			airborne = false
			car_z = 0.0
			jolt_t = clock
			jolt_k = 0.6
			_play("bump", -6.0, 0.8)
			Game.vibrate(30)
			if was.y < 800.0 and absf(pos.x - 1880.0) < 110.0 and _touching(_car_poly()).is_empty():
				_done("jump")
		return
	if RAMP.has_point(was) and pos.y < RAMP.position.y and sin(vdir) < -0.5:
		airborne = true
		car_vz = speed * 0.25
		car_z = RAMP_H
		return
	car_z = _ground(pos)


func _marks() -> void:
	if airborne:
		_end_marks()
	else:
		super._marks()


## Tyre marks and rips last about a lap: each bit is stamped with how far the car had gone when it was made.
func _still(parts: Array, pts: PackedVector2Array) -> void:
	if mark_bucket != null and not still_marks.is_empty() and gone - float(still_marks[-1]["from"]) > 200.0:
		mark_bucket = null  # (not in with much older marks, which go sooner)
	super._still(parts, pts)
	var last: Dictionary = still_marks[-1]
	if not last.has("from"):
		last["from"] = gone
	last["at"] = gone


func _track() -> void:
	gone += speed * get_process_delta_time()
	while not still_marks.is_empty() and gone - float(still_marks[0]["at"]) > lap_long * MARKS_GONE:
		var old: Dictionary = still_marks.pop_front()
		if old["node"] == mark_bucket:
			mark_bucket = null
		(old["node"] as Node).queue_free()
	for m in still_marks:  # oldest first
		var a := 1.0 - smoothstep(MARKS_FADE, MARKS_GONE, (gone - float(m["at"])) / lap_long)
		if a >= 1.0:
			break
		(m["node"] as Node2D).modulate.a = a


# ---------------------------------------------------------------- the lot

const LAMPS := [Vector2(60, 60), Vector2(1940, 60), Vector2(1940, 2940), Vector2(60, 2940), Vector2(60, 1500), Vector2(1940, 1400)]
const VAN := Vector2(1300, 2490)

func _lay_out() -> void:
	# two double rows of parked cars inside the top loop, with a gap between them to drift through
	for y0 in [585.0, 985.0]:
		for k in 4:
			if y0 > 900.0 and k == 2:
				cars_at.append([Vector2(1376, y0 + k * 50.0), PI])
				continue  # (an empty bay)
			cars_at.append([Vector2(1376, y0 + k * 50.0), PI])
			cars_at.append([Vector2(1474, y0 + k * 50.0), 0.0])
	# the meet by the bottom straight, round the coffee van
	for x in [1110.0, 1170.0, 1430.0, 1490.0]:
		cars_at.append([Vector2(x, 2480), PI * 0.5 + (x - 1300.0) * 0.001])
	# a few friends parked nose to nose inside the left-hand bends
	cars_at.append([Vector2(540, 1480), 0.5])
	cars_at.append([Vector2(615, 1480), PI - 0.5])
	cars_at.append([Vector2(540, 1570), -0.5])
	cars_at.append([Vector2(615, 1570), PI + 0.5])
	# the two cars to jump, parked across the way off the ramp
	cars_at.append([Vector2(1880, 888), 0.0])
	cars_at.append([Vector2(1880, 846), PI])
	for c in cars_at:
		_solid_box(c[0], Vector2(36, 14), c[1])
	_solid_box(Vector2(1300, 2490), Vector2(48, 22), 0.0)  # the coffee van
	_solid_box(FUEL.get_center(), FUEL.size * 0.5, 0.0)
	for p in _tyres():
		var ring := PackedVector2Array()
		for i in 10:
			ring.append(p + Vector2.from_angle(TAU * i / 10.0) * 20.0)
		_solid(ring)
	for g in GATES:
		for k in 2:
			_loose("cone", g[k], true)
	for y in SLALOM:
		_loose("cone", Vector2(SLALOM_X, y))
	for k in 12:  # a wall of cardboard boxes
		_loose("box", Vector2(330 + (k % 6) * 46.0 + (k / 6) * 12.0, 2030 + (k / 6) * 42.0))


func _loose(kind: String, at: Vector2, gate := false) -> void:
	loose.append({"kind": kind, "gate": gate, "home": at, "p": at, "hit": false, "t": 0.0, "body": {}})


## Stacks of tyres: a pillar in the middle of each donut pad, and one at each end of the parked rows.
func _tyres() -> Array:
	return [TYRE_A, TYRE_B, Vector2(1425, 525), Vector2(1425, 1195)]


func _solid_box(c: Vector2, half: Vector2, ang: float) -> void:
	var p := PackedVector2Array()
	for v in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		p.append(c + (v * half).rotated(ang))
	_solid(p)


func _solid(p: PackedVector2Array) -> void:
	var box := Rect2(p[0], Vector2.ZERO)
	for q in p:
		box = box.expand(q)
	solids.append({"poly": p, "box": box})


func _lap_line() -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := LAP.size()
	for i in n:
		var c: Vector2 = LAP[i]
		var a: Vector2 = (LAP[(i + n - 1) % n] - c).normalized() * CORNER
		var b: Vector2 = (LAP[(i + 1) % n] - c).normalized() * CORNER
		for k in 13:
			out.append(c + a + b - a * sin(k / 12.0 * PI * 0.5) - b * cos(k / 12.0 * PI * 0.5))
	out.append(out[0])
	return out


func _draw_lot(n: Node2D) -> void:
	var font: Font = ui_font()
	var white := Color(0.99, 0.985, 0.97, 0.95)
	var yellow := Color(0.94, 0.74, 0.26, 0.9)
	var jobs: Array = []  # (what street_kit.gd also draws, painted the same way: street.gd _paint)
	Brush.tarmac(n, LOT.grow(10.0), Color(0.79, 0.79, 0.8), 100.0)
	var line := _lap_line()
	for e: Array in [[150.0, 0.035], [90.0, 0.05], [46.0, 0.05]]:  # rubbered in where everyone drives
		_soft_band(n, line, e[0], Color(0.16, 0.16, 0.2, e[1]))
	for e in 4:  # and dirt blown up against the walls
		var side := _corners(LOT.grow(10.0))
		var d0 := side[e]
		var d1 := side[(e + 1) % 4]
		var inn := (LOT.get_center() - (d0 + d1) * 0.5).normalized() * 70.0
		n.draw_polygon(PackedVector2Array([d0, d1, d1 + inn, d0 + inn]), PackedColorArray([Color(0.45, 0.4, 0.3, 0.2), Color(0.45, 0.4, 0.3, 0.2), Color(0.45, 0.4, 0.3, 0.0), Color(0.45, 0.4, 0.3, 0.0)]))
	var joins := PackedVector2Array()  # the seams between the lanes it was laid in
	for k in range(1, 8):
		for q in 30:
			joins.append_array([Vector2(k * 250.0, q * 100.0), Vector2(k * 250.0, q * 100.0 + 94.0)])
	Brush.strokes(n, joins, 1.1, Color(0.25, 0.25, 0.3, 0.22))
	var wr := RandomNumberGenerator.new()
	wr.seed = 17
	Brush.worn(n, LOT.grow(-50.0), wr, 0.8)
	# the way round: chevrons painted on the ground
	var run := 0.0
	var arrows: Array = []
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var d := (b - a).normalized()
		var l := a.distance_to(b)
		while run < l:
			var p := a + d * run
			var s := d.orthogonal()
			for e: float in [-1.0, 1.0]:
				arrows.append([PackedVector2Array([p - d * 11 + s * 15 * e, p + d * 5, p + d * 12, p - d * 5 + s * 16.5 * e]), white])
			run += 92.0
		run -= l
	Brush.shapes(n, arrows)
	# the parked rows' bays
	var bays := PackedVector2Array()
	for y0 in [560.0, 960.0]:
		n.draw_colored_polygon(_corners(Rect2(1326, y0, 198, 200)), Color(0.3, 0.32, 0.4, 0.07))
		for k in 5:
			bays.append_array([Vector2(1326, y0 + k * 50.0), Vector2(1524, y0 + k * 50.0)])
		bays.append_array([Vector2(1425, y0 - 5), Vector2(1425, y0 + 205)])
	Brush.strokes(n, bays, 3.4, white)
	# the donut pads
	for c: Vector2 in [TYRE_A, TYRE_B]:
		var tint := Color(0.94, 0.6, 0.34) if c == TYRE_A else Color(0.42, 0.64, 0.86)
		n.draw_colored_polygon(Brush.circle(c, 154.0), Color(tint, 0.3))
		Brush.line(n, Brush.circle(c, 154.0), 6.0, Color(tint, 0.9))
		Brush.line(n, Brush.circle(c, 162.0), 1.8, Color(PEN, 0.7))
		pen._donut(n, c + Vector2(6, -4), 120.0, 5, 33 + int(c.y), 0.6)
	# the box corner's ground, the gymkhana's line, the start and finish line
	n.draw_colored_polygon(_corners(Rect2(296, 1996, 290, 112)), Color(0.9, 0.74, 0.5, 0.22))
	if GYMKHANA:
		Brush.line(n, PackedVector2Array([GYM_LINE[0], GYM_LINE[1]]), 7.0, RED_INK)
		Brush.line(n, PackedVector2Array([GYM_LINE[0] + Vector2(13, 0), GYM_LINE[1] + Vector2(13, 0)]), 2.6, RED_INK)
		pen._write(n, font, "gymkhana", Vector2(1550, 2074), 28, 0.0, 167)
	var squares: Array = []  # chequered
	for k in 20:
		for row in 2:
			squares.append([_corners(Rect2(1575 + k * 10, 2374 + row * 10, 10, 10)), Color(PEN, 0.86) if (k + row) % 2 == 0 else white])
	Brush.shapes(n, squares)
	pen._write(n, font, "timed run, 3 laps", Vector2(1675, 2425), 28, 0.0, 142)
	# the shadows of what stands
	for c in cars_at:
		Kit.shadow(jobs, Kit._obox(c[0], Vector2.from_angle(c[1]), Vector2(37, 15)), 13.0)
	Kit.shadow(jobs, Kit._obox(VAN, Vector2.RIGHT, Vector2(48, 19)), 30.0)
	Kit.shadow(jobs, _corners(FUEL), 46.0)
	Kit.shadow(jobs, _corners(RAMP), 14.0)
	for p in _tyres():
		jobs.append(["disc", p + Kit.SUN * 8.0, 20.0, Color(0.12, 0.12, 0.16, 0.12)])
	var a := LOT.grow(8.0)
	for e in [Rect2(a.position.x, a.position.y, a.size.x, 12), Rect2(a.position.x, a.position.y, 10, a.size.y)]:  # (the far walls' fall inside)
		jobs.append(["fill", _corners(e), Color(0.12, 0.12, 0.16, 0.1)])
	street._paint(n, jobs)
	# the things to try, written on the ground
	for id in TASKS:
		var lines: PackedStringArray = String(TASKS[id][0]).split("|")
		for k in lines.size():
			pen._write(n, font, lines[k], TASKS[id][1] + Vector2(0, k * 32), 28, 0.0, 900 + k)


## People: round the van and the parked friends. (Drawn by themselves: the car may hit one, roadside.gd.)
func _people() -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = 11
	for sp in [[Vector2(1250, 2436), 7], [Vector2(1345, 2438), 6], [Vector2(577, 1525), 6], [Vector2(1425, 700), 3], [Vector2(1425, 1100), 3]]:
		for k in sp[1]:
			var at: Vector2 = sp[0] + Vector2(r2.randf_range(-34, 34), r2.randf_range(-9, 9))
			folk.append({"p": at, "segs": StartPage._segments(pen._doodle(StartPage.DOODLE_KINDS[r2.randi() % StartPage.DOODLE_KINDS.size()], r2)), "rate": folk.size() * 0.07 + (folk.size() / 5) * 0.01, "len": INF, "hit": -1.0})


func _draw_folk(n: Node2D) -> void:
	var list: Array = []
	for p in folk:
		if float(p["hit"]) < 0.0:
			list.append([p["p"], 1.0, p["segs"], int(float(p["rate"]) * 100.0)])
	Brush.people(n, list, YAW)


## A wide band along a closed line, strongest in its middle and gone at its edges.
static func _soft_band(n: Node2D, pts: PackedVector2Array, half: float, col: Color) -> void:
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var m := pts.size()
	for k in m:
		var t := (pts[(k + 1) % (m - 1)] - pts[(k + m - 2) % (m - 1)]).normalized().orthogonal() * half
		v.append_array([pts[k] - t, pts[k], pts[k] + t])
		c.append_array([Color(col, 0.0), col, Color(col, 0.0)])
		if k > 0:
			var i := k * 3 - 3
			idx.append_array([i, i + 1, i + 4, i, i + 4, i + 3, i + 1, i + 2, i + 5, i + 1, i + 5, i + 4])
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, v, c)


static func _corners(q: Rect2) -> PackedVector2Array:
	return PackedVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)])


## A thing to try that's done: a red tick over its words.
func _draw_ticks(n: Node2D) -> void:
	for id in did:
		if TASKS.has(id):
			var c: Vector2 = TASKS[id][1]
			Brush.line(n, PackedVector2Array([c + Vector2(-34, 2), c + Vector2(-12, 30), c + Vector2(40, -36)]), 8.0, RED_INK)


## The line of the gate that comes next in red pen, the others faint.
func _draw_gates(n: Node2D) -> void:
	_draw_ticks(n)
	if not lap_on:
		return
	for i in range(1, GATES.size()):
		var on := i == next_gate
		var a: Vector2 = GATES[i][0]
		var b: Vector2 = GATES[i][1]
		Brush.strokes(n, _dashes(a, b), 6.0 if on else 3.0, Color(RED_INK, 0.85) if on else Color(PEN, 0.2))
	if next_gate == 0 and lap_on:
		Brush.strokes(n, _dashes(GATES[0][0] + Vector2(0, -9), GATES[0][1] + Vector2(0, -9)), 6.0, Color(RED_INK, 0.85))


static func _dashes(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := maxi(1, int(a.distance_to(b) / 32.0))
	for k in n:
		out.append(a.lerp(b, (k + 0.15) / n))
		out.append(a.lerp(b, (k + 0.75) / n))
	return out


## The loose cones and boxes: flat colours in one drawing and ink strokes in another, for each.
func _draw_cones(n: Node2D) -> void:
	var down := Vector2.DOWN.rotated(YAW)
	var order := loose.duplicate()
	order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return (x["p"] as Vector2).dot(down) < (y["p"] as Vector2).dot(down))
	for c in order:
		if c["hit"]:
			continue  # (a body of its own now: roadside.gd)
		var p: Vector2 = c["p"]
		var fills: Array = []
		var ink := PackedVector2Array()
		if c["kind"] == "box":
			var up := _up(24.0)
			var b := PackedVector2Array()
			var shade := PackedVector2Array()
			for q in [Vector2(-19, -17), Vector2(19, -17), Vector2(19, 17), Vector2(-19, 17)]:
				b.append(p + (q as Vector2))
				shade.append(p + Kit.SUN * 9.0 + (q as Vector2))
			fills.append([shade, Color(0.2, 0.22, 0.34, 0.2)])
			var lid := PackedVector2Array([b[0] + up, b[1] + up, b[2] + up, b[3] + up])
			for i in 4:
				var k := (i + 1) % 4
				var out := ((b[i] + b[k]) * 0.5 - p).normalized()
				if out.dot(down) < 0.04:
					continue
				var dark := out.dot(Kit.SUN.normalized()) * 0.5 + 0.5
				fills.append([PackedVector2Array([b[i], b[k], lid[k], lid[i]]), Color(0.9, 0.74, 0.5).lerp(Color(0.72, 0.54, 0.36), dark)])
				ink.append_array([b[i], b[k], b[i], lid[i], b[k], lid[k]])
				if dark > 0.5:  # hatched in the shade
					for q in 5:
						var f := (q + 0.6) / 5.5
						ink.append_array([b[i].lerp(b[k], f), lid[i].lerp(lid[k], f - 0.1)])
			fills.append([lid, Color(0.95, 0.84, 0.64)])
			fills.append([PackedVector2Array([lid[0].lerp(lid[1], 0.38), lid[0].lerp(lid[1], 0.62), lid[3].lerp(lid[2], 0.62), lid[3].lerp(lid[2], 0.38)]), Color(0.86, 0.68, 0.42)])  # (its tape)
			Brush.edges(lid, ink)
		else:
			Brush.cone(n, p, _up(1.0))
			continue
		Brush.shapes(n, fills)
		Brush.strokes(n, ink, 1.5, PEN)


# ---------------------------------------------------------------- a try, from the line

func _reset() -> void:
	_end_marks()
	pos = GYM_START if event == "gym" else START
	prev_y = pos.y
	heading = PI if event == "gym" else -PI * 0.5
	vdir = heading
	speed = 0.0
	slip = 0.0
	slip_v = 0.0
	steer = 0.0
	spin = 0.0
	drift_amt = 0.0
	slide = Vehicles.new_slide()
	car_z = 0.0
	_bank_chain()
	for c in loose:
		_stand(c)
	_tasks_fresh()
	gym = -1
	airborne = false
	close_by.clear()
	close_n = 0
	next_gate = 0
	lap_on = false
	run_t = 0.0
	cones_hit = 0
	words.clear()
	ready_t = 0.0
	state = "ready"
	pause_btn.visible = false
	cam_rot = YAW
	flow = Vector2.ZERO
	lead = Vector2.ZERO
	cone_layer.queue_redraw()
	gate_layer.queue_redraw()


## The marks being drawn are finished where they are.
func _end_marks() -> void:
	for k in 4:
		if live_skid[k] != null:
			_still_skid(k)
	for k in 2:
		if live_tear[k] != null:
			_still_tear(k, true)
	skid_on = [false, false]


## The same pencil line as the game's first loading page (main.gd).
func _draw_load(n: Node2D) -> void:
	var a := Vector2(view.x * 0.25, view.y * 0.5)
	var b := Vector2(view.x * 0.75, view.y * 0.5)
	n.draw_line(a, b, Color(0.2, 0.2, 0.24, 0.12), 3.0)
	var pts := PackedVector2Array()
	for i in 25:
		pts.append(a.lerp(a.lerp(b, maxf(0.01, _laid())), i / 24.0) + Vector2(0, sin(i * 1.7) * 0.8))
	n.draw_polyline(pts, Color(0.2, 0.2, 0.24, 0.85), 3.0, true)


func _go() -> void:
	first = false
	state = "play"
	pause_btn.visible = true


func _process(delta: float) -> void:
	match state:
		"ready":
			if _laying():  # (still drawing it, under the cover)
				load_line.queue_redraw()
			else:
				ready_t += delta
			if not first and ready_t >= READY:
				_go()
			elif first and ready_t > 0.3 and _input_side() != 0:
				_go()
				hold_lock = true  # (the hold that starts it doesn't steer)
	super._process(delta)
	var want := 0.0
	if state == "ready":
		want = 1.0 - smoothstep(0.0, FADE, ready_t)
	fade_rect.color.a = want
	load_line.modulate.a = want if first else 0.0
	_roll(delta)
	if state == "play":
		_tasks(delta)


func _move(delta: float) -> void:
	on_road = true
	var cruise: float = hd["SPEED"]
	if speed < cruise:
		if speed < hd["STRONG_PULL"]:
			speed = move_toward(speed, minf(cruise, hd["STRONG_PULL"]), hd["ACCEL"] * delta)
		if speed >= hd["STRONG_PULL"] - 0.01:
			speed += (cruise - speed) * (1.0 - exp(-delta * TOP_EASE))
	else:
		speed += (cruise - speed) * (1.0 - exp(-delta * 0.7))
	var was := pos
	pos += Vector2.from_angle(vdir) * speed * delta
	if lap_on or gym >= 0:
		run_t += delta
	_gates(was, delta)
	if GYMKHANA:
		_gym_line(was, delta)
	if lap_on or gym >= 0:
		while rec.size() * REC <= run_t:
			rec.append(Vector3(pos.x, pos.y, heading))
	_fly(was, delta)
	if not airborne:
		_hits(was)
	_weave(was)


func _gates(was: Vector2, delta: float) -> void:
	for i in GATES.size():
		var gt: Array = GATES[i]
		if (pos - was).dot(gt[2]) <= 0.0:
			continue
		var g_dir: Vector2 = (gt[1] - gt[0]).normalized()
		var at = Geometry2D.segment_intersects_segment(was, pos, gt[0] - g_dir * GATE_EASE, gt[1] + g_dir * GATE_EASE)
		if at == null:
			continue
		var late := delta * (1.0 - was.distance_to(at) / maxf(was.distance_to(pos), 0.001))  # (time since the line itself)
		if i == 0 and (gym in [0, 1] or gym == GYM.size() - 1):
			return  # (swinging wide round the tyres, or on the way back to the gymkhana's line)
		if i == 0:  # the line: the next lap, the end of the run (and a new one), or the start
			if lap_on and next_gate == 0 and lap_no < LAPS:
				lap_no += 1
				_word("lap %d of %d" % [lap_no, LAPS], pos + Vector2(0, -50).rotated(cam_rot), RED_INK)
			else:
				if lap_on and next_gate == 0:
					run_t -= late
					_finish("run")
				gym = -1
				lap_on = true
				_begin("run")
				lap_no = 1
				run_t = late
				cones_hit = 0
			next_gate = 1
			for c in loose:
				if c["gate"]:
					_stand(c)
			_play("clip", -8.0, 1.0, false)
		elif i == next_gate and lap_on:
			next_gate = (i + 1) % GATES.size()
			_play("clip", -6.0, 1.0 + i * 0.05, false)
		elif lap_on and i != next_gate - 1:  # somewhere else on the course: the lap is dropped (never mind, drive on)
			lap_on = false
		gate_layer.queue_redraw()
		return
	if lap_on and run_t > 300.0:
		lap_on = false  # (off doing something else)
		gate_layer.queue_redraw()


func _car_poly() -> PackedVector2Array:
	var f: Vector2 = Vector2.from_angle(heading) * hd["CAR_LEN"] * 0.46
	var s: Vector2 = Vector2.from_angle(heading).orthogonal() * hd["CAR_R"] * 0.82
	return PackedVector2Array([pos + f + s, pos + f - s, pos - f - s, pos - f + s])


func _touching(car: PackedVector2Array) -> Dictionary:
	var box := Rect2(car[0], Vector2.ZERO)
	for q in car:
		box = box.expand(q)
	if not LOT.encloses(box):
		var nrm := Vector2(float(box.position.x < LOT.position.x) - float(box.end.x > LOT.end.x),
			float(box.position.y < LOT.position.y) - float(box.end.y > LOT.end.y))
		return {"n": nrm.normalized()}
	for s in solids:
		if box.intersects(s["box"]) and not Geometry2D.intersect_polygons(car, s["poly"]).is_empty():
			# out through the side the car is nearest
			var poly: PackedVector2Array = s["poly"]
			var mid := Vector2.ZERO
			for q in poly:
				mid += q / poly.size()
			var best := Vector2.INF
			for k in poly.size():
				var c := Geometry2D.get_closest_point_to_segment(pos, poly[k], poly[(k + 1) % poly.size()])
				if c.distance_squared_to(pos) < best.distance_squared_to(pos) or best == Vector2.INF:
					best = c
			var away := pos - best if not Geometry2D.is_point_in_polygon(pos, poly) else pos - mid
			return {"n": away.normalized() if away.length() > 0.5 else (pos - mid).normalized()}
	return {}


func _hits(was: Vector2) -> void:
	var hl: float = hd["CAR_LEN"] * 0.46
	var hw: float = hd["CAR_R"] * 0.82
	for c in loose:
		if c["hit"] or pos.distance_to(c["p"]) > 80.0:
			continue
		var r := CONE_R if c["kind"] == "cone" else 17.0
		var o: Vector2 = (c["p"] - pos).rotated(-heading)
		var near := Vector2(clampf(o.x, -hl, hl), clampf(o.y, -hw, hw))
		if o.distance_to(near) >= r:
			continue
		c["hit"] = true
		c["t"] = clock
		var p: Vector2 = c["p"]
		if c["kind"] == "cone":
			c["body"] = roadside.toss(Ink._ob(p, Vector2.RIGHT, CONE_R, CONE_R), 20.0, func(ink: Ink) -> void: ink.round_cone(p, CONE_R, 19.0))
		else:
			c["body"] = roadside.toss(Ink._ob(p, Vector2.RIGHT, 19.0, 17.0), 24.0, _cardboard.bind(p))
		cone_layer.queue_redraw()
		if lap_on and c["gate"]:
			cones_hit += 1
			_word("+1 s", c["p"] + Vector2(0, -20).rotated(cam_rot), RED_INK)
	for p in folk:
		if float(p["hit"]) < 0.0 and pos.distance_squared_to(p["p"]) < 3000.0 and roadside.person(p):
			p["hit"] = clock
			folk_layer.queue_redraw()
	roadside.meet()  # (the lamps)
	var hit := _touching(_car_poly())
	if hit.is_empty():
		return
	_knock(hit["n"], was)


## Off a wall or a parked car the car is knocked aside along it and slowed, and carries on.
func _knock(nrm: Vector2, was: Vector2) -> void:
	var d := Vector2.from_angle(vdir)
	var into := clampf(-d.dot(nrm), 0.0, 1.0)  # 0 brushing along it .. 1 straight in
	pos = was
	for k in 24:
		if _touching(_car_poly()).is_empty():
			break
		pos += nrm * 3.0
	for k in 3:  # and wholly clear of whatever else is there (parked close together, there's another car behind the first)
		var clear := true
		for s in solids:
			if pos.distance_squared_to((s["box"] as Rect2).get_center()) < 90000.0:
				var out: Vector2 = Roadside.apart(_car_poly(), s["poly"])
				if out != Vector2.ZERO:
					pos += out * 1.02
					clear = false
		if clear:
			break
	var along := d - nrm * d.dot(nrm)
	if along.length() < 0.15:  # straight in: off to the side being held
		along = nrm.orthogonal() * (-1.0 if held_side > 0 else 1.0)
	vdir = (along.normalized() + nrm * 0.3).angle()
	slide["b"] = clampf(wrapf(heading - vdir, -PI, PI), -1.2, 1.2)
	slide["w"] = 0.0
	slip_v = 0.0
	heading = vdir + slide["b"]
	if clock - knock_t > 0.25:
		_play("crash" if into > 0.5 else "bump", lerpf(-14.0, -5.0, into), 1.0)
		Game.vibrate(int(lerpf(15.0, 45.0, into)))
		jolt_t = clock
		jolt_k = lerpf(0.2, 0.8, into)
		speed *= lerpf(0.85, 0.3, into)
		if into > 0.5:
			_bank_chain()
	knock_t = clock


## A cardboard box, taped shut.
func _cardboard(ink: Ink, p: Vector2) -> void:
	ink.small_box(Ink._ob(p, Vector2.RIGHT, 19.0, 17.0), 0.0, 24.0, Ink.PLAIN, Color(0.76, 0.5, 0.2), Color(0.93, 0.74, 0.4), 1.6)  # (the wash comes out paler: as the standing ones)
	ink.line(p - Vector2(0.0, 16.0), p + Vector2(0.0, 16.0), 24.2, 24.2, 3.0, Color(0.8, 0.58, 0.3), 0.0)


func _stand(c: Dictionary) -> void:
	if c["hit"]:
		roadside.take_back(c["body"])
	c["hit"] = false
	cone_layer.queue_redraw()


func _roll(_delta: float) -> void:
	for c in loose:  # (how they fly: roadside.gd)
		if c["hit"] and clock - float(c["t"]) > 8.0 and pos.distance_to(c["home"]) > 1000.0:
			var b: Dictionary = c["body"]
			if b.is_empty() or pos.distance_to(Vector2(b["p"].x, b["p"].y)) > 1000.0:
				_stand(c)  # put back while nobody is looking
	for p in folk:
		if float(p["hit"]) >= 0.0 and clock - float(p["hit"]) > 12.0 and pos.distance_to(p["p"]) > 1000.0:
			p["hit"] = -1.0  # (up again, and back where they were)
			folk_layer.queue_redraw()


# ---------------------------------------------------------------- the things to try

func _tasks_fresh() -> void:
	round_a = 0.0
	round_b = 0.0
	round_f = 0.0
	slide_t = 0.0
	wall_t = 0.0
	eight = []
	weave = 0


func _done(id: String) -> void:
	if did.has(id):
		return
	did[id] = true
	did_t = clock
	did_last = id
	var cfg := _load()
	cfg.set_value("map_" + save_as, "tasks", did.keys())
	cfg.save(SAVE)
	_pay(TASK_PAY)
	_play("stamp", -2.0, 0.9)
	Game.vibrate(25)
	gate_layer.queue_redraw()


func _round(c: Vector2, reach: float, was: Vector2) -> float:
	return wrapf((pos - c).angle() - (was - c).angle(), -PI, PI) if pos.distance_to(c) < reach else INF


func _tasks(delta: float) -> void:
	var was := pos - Vector2.from_angle(vdir) * speed * delta
	loose_t = 0.0 if rad_to_deg(slip) > 18.0 else loose_t + delta
	var sliding := loose_t < 1.0  # (swinging from one side to the other counts as still drifting)
	var ga := _round(TYRE_A, 270.0, was)
	var gb := _round(TYRE_B, 270.0, was)
	var gf := _round(FUEL.get_center(), 460.0, was)
	round_a = round_a + ga if sliding and ga != INF else 0.0
	round_b = round_b + gb if sliding and gb != INF else 0.0
	round_f = round_f + gf if sliding and gf != INF else 0.0
	if round_a >= TAU * 2.0 or round_b >= TAU * 2.0:
		_done("right")
	if round_a <= -TAU * 2.0 or round_b <= -TAU * 2.0:
		_done("left")
	if absf(round_f) >= TAU:
		_done("fuel")
	for h in [["a", round_a], ["b", round_b]]:  # round one, then the other the other way
		if absf(h[1]) >= TAU * 0.85:
			if not eight.is_empty() and eight[0] != h[0] and eight[1] != signf(h[1]) and clock - float(eight[2]) < 9.0:
				_done("eight")
			eight = [h[0], signf(h[1]), clock]
	var side := signf(wrapf(heading - vdir, -PI, PI))
	slide_t = slide_t + delta if rad_to_deg(slip) > 18.0 and side == slide_side else 0.0  # (one drift: no swapping sides)
	slide_side = side
	if slide_t >= 8.0:
		_done("long")
	var edge := minf(minf(pos.x, LOT.end.x - pos.x), minf(pos.y, LOT.end.y - pos.y))
	wall_t = wall_t + delta if sliding and edge < 120.0 else 0.0
	if wall_t >= 2.0:
		_done("wall")
	if _through_gap(was):
		_done("gap")
	if gym >= 0:
		_gym_step(was, sliding)
	if mult >= 5:
		_done("combo")
	_close_by()
	ghost_layer.queue_redraw()
	var up := 0
	for c in loose:
		if c["kind"] == "box" and not c["hit"]:
			up += 1
	if up == 0:
		_done("boxes")


## Sliding close past something solid without touching it: points into the drift.
func _close_by() -> void:
	if not chain_on:
		close_n = 0
	for i in solids.size():
		var b: Rect2 = solids[i]["box"]
		var gap := pos.distance_to(pos.clamp(b.position, b.end))
		if gap < 52.0 and chain_on and not airborne and rad_to_deg(slip) > 18.0:
			close_by[i] = true
		elif gap > 75.0 and close_by.has(i):
			close_by.erase(i)
			if chain_on and clock - knock_t > 1.0:
				close_n += 1
				chain_pts += 100
				side_pts += 100
				live_t = clock
				_word("close +100", pos + Vector2(0, -45).rotated(cam_rot), Color(0.15, 0.25, 0.65))
				_play("clip", -8.0, 1.0 + 0.06 * minf(close_n, 8.0), false)
				if close_n >= 5:
					_done("close")


## The slalom: past each cone of the line in turn, on the other side from the last, none knocked over.
func _weave(was: Vector2) -> void:
	if absf(pos.x - SLALOM_X) > 130.0:
		weave = 0
		return
	for k in SLALOM.size():
		var y: float = SLALOM[k]
		if signf(was.y - y) == signf(pos.y - y):
			continue
		var side := signf(pos.x - SLALOM_X)
		weave = weave + 1 if weave > 0 and side != weave_side else 1
		weave_side = side
		for c in loose:
			if c["kind"] == "cone" and absf(float(c["home"].x) - SLALOM_X) < 1.0 and c["hit"]:
				weave = 0
		if weave >= SLALOM.size():
			_done("slalom")


## The gymkhana's line: in to the left starts it; back over it, either way, once everything is done, ends it.
func _gym_line(was: Vector2, delta: float) -> void:
	var at = Geometry2D.segment_intersects_segment(was, pos, GYM_LINE[0], GYM_LINE[1])
	if at == null:
		return
	var late := delta * (1.0 - was.distance_to(at) / maxf(was.distance_to(pos), 0.001))
	if gym == GYM.size() - 1:
		run_t -= late
		_finish("gym")
		gym = -1
	elif pos.x < was.x and gym <= 0:
		lap_on = false
		gym = 0
		gym_round = 0.0
		cones_hit = 0
		run_t = late
		for c in loose:
			_stand(c)
		_begin("gym")
		_play("clip", -8.0, 1.0, false)
	gate_layer.queue_redraw()


func _gym_step(was: Vector2, sliding: bool) -> void:
	var ok := false
	match gym:
		0, 1, 3:
			var turn := _round(GYM[gym][1], 460.0 if gym == 3 else 270.0, was)
			if turn == INF:  # (too far off: from the start again. Straightening up only stops the count)
				gym_round = 0.0
			elif sliding:
				gym_round += turn
			ok = gym_round >= TAU if gym == 0 else (gym_round <= -TAU if gym == 1 else absf(gym_round) >= TAU)
		2:
			ok = _through_gap(was)
		4:
			var down := 0
			for c in loose:
				if c["kind"] == "box" and c["hit"]:
					down += 1
			ok = down >= 6
	if ok:
		gym += 1
		gym_round = 0.0
		_play("clip", -4.0, 1.0 + gym * 0.08, false)
		Game.vibrate(15)
	elif run_t > 300.0:
		gym = -1


func _through_gap(was: Vector2) -> bool:
	return absf(pos.y - 872.0) < 85.0 and signf(pos.x - 1425.0) != signf(was.x - 1425.0) and rad_to_deg(slip) > 20.0


# ---------------------------------------------------------------- times, medals and the ghost

func _ghost_file(kind: String) -> String:
	return "user://ghost_%s_%s_%s.dat" % [save_as, kind, car_id]


## An event starts: its best time and that run's ghost, in this car.
func _begin(kind: String) -> void:
	rec = PackedVector3Array()
	ghost = PackedVector3Array()
	best_t = float(_load().get_value("map_" + save_as, "%s_%s" % [kind, car_id], 0.0))
	if best_t > 0.0 and FileAccess.file_exists(_ghost_file(kind)):
		var f := FileAccess.open(_ghost_file(kind), FileAccess.READ)
		var got = f.get_var() if f != null else null
		if got is PackedVector3Array:
			ghost = got


## Gold, silver and bronze for this car.
func _targets(kind: String) -> Array:
	var all: Dictionary = MEDALS[kind]
	var gold: float = all.get(car_id, all[Vehicles.STARTER])
	return [gold, gold * 1.12, gold * 1.35]


func _finish(kind: String) -> void:
	final_t = run_t + cones_hit * CONE_SECS
	last_best = best_t
	var cfg := _load()
	if best_t <= 0.0 or final_t < best_t:
		best_t = final_t
		cfg.set_value("map_" + save_as, "%s_%s" % [kind, car_id], best_t)
		var f := FileAccess.open(_ghost_file(kind), FileAccess.WRITE)
		if f != null:
			f.store_var(rec)
	var tg := _targets(kind)
	var medal := 3 if final_t <= tg[0] else (2 if final_t <= tg[1] else (1 if final_t <= tg[2] else 0))
	var had := int(cfg.get_value("map_" + save_as, "medal_" + kind, 0))
	if medal > had:
		cfg.set_value("map_" + save_as, "medal_" + kind, medal)
		var pay := 0
		for k in range(had + 1, medal + 1):
			pay += MEDAL_PAY[k]
		_pay(pay)
	cfg.save(SAVE)
	var next := "" if medal == 3 else "%.2f s from %s" % [final_t - float(tg[2 - medal]), MEDAL_NAMES[medal + 1]]
	res = {"t": final_t, "last": last_best, "medal": medal, "from": next}
	lap_done = clock
	_play("stamp", -2.0, 0.9)
	Game.vibrate(25)


func _pay(n: int) -> void:
	coins_got += n  # (banked with the rest, drift.gd _bank_coins)
	pop_t = clock
	_play("coin", -3.0, 1.1)


func _draw_ghost(n: Node2D) -> void:
	if ghost.size() < 2 or not (lap_on or gym >= 0):
		return
	var at := run_t / REC
	var i := int(at)
	if i + 1 >= ghost.size():
		return
	var a := ghost[i]
	var b := ghost[i + 1]
	var p := Vector2(a.x, a.y).lerp(Vector2(b.x, b.y), at - i)
	var ang := lerp_angle(a.z, b.z, at - i)
	var rel := ang - cam_rot
	var k := int(roundf(fposmod(rel, TAU) / TAU * 64.0)) % 64
	var sz := Vector2.ONE * car_px * car_scale
	var fade := 0.55 * smoothstep(40.0, 130.0, p.distance_to(pos))  # (never hiding your own car)
	n.draw_set_transform(p, wrapf(rel - TAU * k / 64.0, -PI, PI) + cam_rot, Vector2(1.0, car_tall))
	n.draw_texture_rect_region(car_tex, Rect2(-sz * 0.5, sz), Rect2((k % 8) * car_px, (k / 8) * car_px, car_px, car_px), Color(0.75, 0.8, 0.95, fade))
	n.draw_set_transform(Vector2.ZERO)


## An arrow by the car to where the event goes next, when that is out of sight.
func _draw_top(n: Node2D) -> void:
	super._draw_top(n)
	if state != "play" or not (lap_on or gym >= 0):
		return
	if _elsewhere():
		return
	var to: Vector2 = GYM[gym][1] if gym >= 0 else (GATES[next_gate][0] + GATES[next_gate][1]) * 0.5
	var d := to - pos
	var fade := smoothstep(330.0, 480.0, d.length()) * 0.8
	if fade <= 0.0:
		return
	d = d.normalized()
	var p := pos + d * 105.0
	var s := d.orthogonal()
	n.draw_polyline(PackedVector2Array([p - d * 14 + s * 13, p + d * 7, p - d * 14 - s * 13]), Color(RED_INK, fade), 5.0, true)
	n.draw_line(p - d * 24, p + d * 3, Color(RED_INK, fade), 4.0, true)


func pause_start_over() -> void:
	get_tree().paused = false
	overlay.queue_free()
	overlay = null
	touches.clear()
	_reset()


func _back() -> void:
	if state == "ready":
		_home()
	else:
		super._back()


# ---------------------------------------------------------------- the camera

const SLANT := """shader_type canvas_item;
render_mode skip_vertex_transform;
uniform vec2 focus;
uniform vec2 turn;  // cos and sin of the place's turn
uniform vec2 pitch;  // cos and sin of how steeply the camera looks down
uniform float dist = 1000.0;
void vertex() {
	vec2 d = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - focus;
	vec2 v = vec2(d.x * turn.x + d.y * turn.y, d.y * turn.x - d.x * turn.y);  // as on the screen, seen from straight above
	float near = 1.0 / max(1.0 - v.y * pitch.x / dist, 0.2);
	v = vec2(v.x, v.y * pitch.y) * near;
	VERTEX = focus + vec2(v.x * turn.x - v.y * turn.y, v.x * turn.y + v.y * turn.x);
}
"""


## A rectangle of the ground as a fine grid, its picture's place from uv0 at uv_scale a px.
func _grid(rect: Rect2, cell: float, uv_scale: Vector2, uv0: Vector2) -> MeshInstance2D:
	var nx := int(ceilf(rect.size.x / cell))
	var ny := int(ceilf(rect.size.y / cell))
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in ny + 1:
		for x in nx + 1:
			var p := rect.position + rect.size * Vector2(float(x) / nx, float(y) / ny)
			v.append(p)
			uv.append((p - uv0) * uv_scale)
			if x < nx and y < ny:
				var a := y * (nx + 1) + x
				idx.append_array([a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var n := MeshInstance2D.new()
	n.mesh = m
	return n


func _slant_all() -> void:
	slant = ShaderMaterial.new()
	slant.shader = Shader.new()
	slant.shader.code = SLANT
	slant.set_shader_parameter("turn", Vector2(cos(YAW), sin(YAW)))
	slant.set_shader_parameter("pitch", Vector2(cos(PITCH), sin(PITCH)))
	world.material = slant
	slant_pic = slant.duplicate()
	slant_pic.shader = Shader.new()
	slant_pic.shader.code = SLANT.replace("render_mode ", "render_mode blend_premul_alpha, ")
	_slant_in(world)
	car_tall = 1.0 / sin(PITCH)  # (the car's pictures are already drawn at the slant)


func _lift_car(up_by: float) -> void:
	if _elsewhere():
		super._lift_car(up_by)  # (_follow does it: up the ramp too)


func _slant_in(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasItem:
			_slanted(c)
		_slant_in(c)


## Drawn through the slant, and never left out for being off a straight-down view.
func _slanted(c: CanvasItem) -> void:
	if c.material != null and (c.material in [ink_mat, slant_pic] or c.material.has_meta("own")):
		RenderingServer.canvas_item_set_custom_rect(c.get_canvas_item(), true, Rect2(-1e6, -1e6, 2e6, 2e6))
		return  # (drawn at its real height, by the same camera)
	c.material = null
	c.use_parent_material = true
	RenderingServer.canvas_item_set_custom_rect(c.get_canvas_item(), true, Rect2(-1e6, -1e6, 2e6, 2e6))


func _on_node_added(n: Node) -> void:
	if slant != null and n is CanvasItem and n != world and world.is_ancestor_of(n):
		_slanted(n)
	else:
		super._on_node_added(n)


## How far up the screen something h px off the ground shows, as a step on the ground.
static func _up(h: float) -> Vector2:
	return Vector2(0.0, -h / tan(PITCH)).rotated(YAW)


## The parked cars, the van, the fuel stop, the tyres, the ramp, the lamps and the wall stand up off the ground, each a
## mesh in ink and brush at its real height, the furthest up the screen first.
func _stand_up() -> void:
	ink_mat = Ink.material(depth)
	var flat_end := "return focus + vec2(v.x, v.y * pitch.y - up * pitch.x) * k * spread;"  # (here the camera itself is turned, so what it
	ink_mat.shader.code = ink_mat.shader.code.replace(flat_end, "v = vec2(v.x, v.y * pitch.y - up * pitch.x) * k; return focus + vec2(v.x * turn.x - v.y * turn.y, v.x * turn.y + v.y * turn.x);")  # sees is turned back)
	depth.mats.erase(ink_mat)  # (this place has its own camera: _follow)
	ink_mat.set_shader_parameter("turn", Vector2(cos(YAW), sin(YAW)))
	ink_mat.set_shader_parameter("pitch", Vector2(cos(PITCH), sin(PITCH)))
	ink_mat.set_shader_parameter("cam_h", 0.0)
	ink_mat.set_shader_parameter("strength", 1.0)
	ink_mat.set_shader_parameter("spread", Vector2.ONE)
	roadside.look_through(ink_mat, flat_end, "v = vec2(v.x, v.y * pitch.y - up * pitch.x) * k; return focus + vec2(v.x * turn.x - v.y * turn.y, v.x * turn.y + v.y * turn.x);")
	roadside.own_walls = true
	roadside.max_bodies = 24
	for s in solids:
		roadside.add(s["poly"], HEIGHTS["fuel"] if FUEL.encloses(s["box"]) else 16.0, INF)
	for q: Rect2 in [Rect2(LOT.position - Vector2(30, 30), Vector2(LOT.size.x + 60, 30)), Rect2(Vector2(LOT.position.x - 30, LOT.end.y), Vector2(LOT.size.x + 60, 30)), Rect2(LOT.position - Vector2(30, 0), Vector2(30, LOT.size.y)), Rect2(Vector2(LOT.end.x, LOT.position.y), Vector2(30, LOT.size.y))]:
		roadside.add(_corners(q), HEIGHTS["wall"], INF)
	var list: Array = []  # [shape on the ground, what draws it]
	for i in cars_at.size():
		list.append([solids[i]["poly"], func(ink: Ink) -> void: ink.show_car(cars_at[i][0], cars_at[i][1], StartPage.CAR_TINTS[(i * 5 + i / 3) % StartPage.CAR_TINTS.size()], {"hood": i % 9 == 4, "boot": i % 11 == 7})])
	list.append([solids[cars_at.size()]["poly"], func(ink: Ink) -> void: ink.van(VAN, 0.0)])
	list.append([_corners(FUEL), _fuel_stop])
	for p: Vector2 in _tyres():
		list.append([_corners(Rect2(p - Vector2.ONE * 18.0, Vector2.ONE * 36.0)), func(ink: Ink) -> void: ink.tyres(p, 20.0, 18.0)])
	list.append([_corners(RAMP), _ramp])
	for p: Vector2 in LAMPS:
		list.append([_corners(Rect2(p - Vector2.ONE * 4.0, Vector2.ONE * 8.0)), func(ink: Ink) -> void: ink.lamp(p, (LOT.get_center() - p).normalized(), 64.0)])
	# the wall, in short lengths so the car can go behind each
	var a := LOT.grow(8.0)
	var b := LOT.grow(22.0)
	for side in [[b.position, Vector2(b.end.x, a.position.y)], [Vector2(b.position.x, a.end.y), b.end],
			[Vector2(b.position.x, a.position.y), Vector2(a.position.x, a.end.y)], [Vector2(a.end.x, a.position.y), Vector2(b.end.x, a.end.y)]]:
		var box := Rect2(side[0], side[1] - side[0])
		var along := 0 if box.size.x > box.size.y else 1
		var parts := 10
		for k in parts:
			var c := box
			c.size[along] = box.size[along] / parts
			c.position[along] += c.size[along] * k
			list.append([_corners(c), _wall.bind(c, along, k)])
	var deep := Vector2.DOWN.rotated(YAW)
	for it in list:
		var mid := Vector2.ZERO
		for q in it[0]:
			mid += q / it[0].size()
		it.append(mid)
	list.sort_custom(func(x: Array, y: Array) -> bool: return (x[2] as Vector2).dot(deep) < (y[2] as Vector2).dot(deep))
	var r2 := RandomNumberGenerator.new()
	r2.seed = 21
	for it in list:
		var ink := Ink.new(depth, {}, r2)
		ink.level_at(0.0)
		(it[1] as Callable).call(ink)
		var n := Node2D.new()
		world.add_child(n)
		world.move_child(n, cone_layer.get_index())
		ink.build(n, ink_mat)
		stands.append({"node": n, "at": it[2], "poly": it[0]})
		if LAMPS.any(func(q: Vector2) -> bool: return q.distance_to(it[2]) < 1.0):  # (a lamp post goes over when it is hit)
			roadside.add(it[0], 60.0, INF, ["stand", it[0], 60.0, it[1], "level"], {"node": n, "ready": true}, 0, ink.v.size(), 21, {"solid": false})


## A length of the wall: painted blocks, red and white in turn.
func _wall(ink: Ink, c: Rect2, along: int, k: int) -> void:
	var n := maxi(2, roundi(c.size[along] / 66.0))
	var order := range(n)
	var step := Vector2.ZERO
	step[along] = c.size[along] / n
	if step.dot(Ink.away) > 0.0:
		order.reverse()
	for q: int in order:
		var tint := Color(0.9, 0.42, 0.36) if (q + k * n) % 2 == 0 else Color(0.96, 0.95, 0.91)
		var bit := c
		bit.size[along] = step[along]
		bit.position += step * q
		ink.small_box(_corners(bit), 0.0, HEIGHTS["wall"], Ink.PLAIN, tint, tint, 1.9)


## The fuel stop: a shop under a wide flat roof with a red band, its name on top.
func _fuel_stop(ink: Ink) -> void:
	var h: float = HEIGHTS["fuel"]
	ink.box(_corners(FUEL.grow(-6.0)), 0.0, h - 12.0, Ink.SHOPS, Color(0.94, 0.84, 0.62), Color(0.9, 0.88, 0.82), 2.4)
	ink.small_box(_corners(FUEL), h - 12.0, h, Ink.PLAIN, Color(0.88, 0.34, 0.28), Color(0.95, 0.93, 0.87), 2.6)
	for k in 4:
		var y := FUEL.position.y + 30.0 + k * 66.0
		if k != 2:
			ink.line(Vector2(FUEL.position.x + 12, y), Vector2(FUEL.end.x - 12, y), h + 0.2, h + 0.2, 1.1)
	ink.word("FUEL", FUEL.get_center() + Vector2(0, 2), Vector2.RIGHT, 44.0, h + 0.4, 3.2, Color(0.86, 0.28, 0.22))
	ink.small_box(_corners(Rect2(FUEL.position + Vector2(24, 40), Vector2(34, 26))), h, h + 11.0, Ink.PLAIN, Color(0.7, 0.74, 0.78), Color(0.84, 0.86, 0.88), 1.6)


## The ramp: planks rising to the top of the page, with arrows up it.
func _ramp(ink: Ink) -> void:
	var l := RAMP.position.x
	var rr := RAMP.end.x
	var lo := RAMP.end.y
	var hi := RAMP.position.y
	var wood := Color(0.9, 0.7, 0.46)
	ink.panel(Vector2(l, hi), Vector2(rr, hi), 0.0, RAMP_H, Vector2.UP, wood.darkened(0.2), 0.5, 1.8)
	for e: Array in [[l, Vector2.LEFT], [rr, Vector2.RIGHT]]:  # its sides: wedges
		var sd: float = (e[1] as Vector2).angle()
		for q: Array in [[Vector2(e[0], lo), 0.0], [Vector2(e[0], hi), 0.0], [Vector2(e[0], hi), RAMP_H]]:
			ink._corner(q[0], q[1], Vector2((q[0] as Vector2).y, -float(q[1])) / 200.0, Ink.PLAIN, wood.darkened(0.15), 0.55, sd)
		ink.stroke(Vector2(e[0], lo), Vector2(e[0], hi), 0.0, 0.0, Vector2.ZERO, 1.2, sd)
	var n := 7
	for k in n:
		var y0 := lerpf(lo, hi, float(k) / n)
		var y1 := lerpf(lo, hi, float(k + 1) / n)
		var h0 := RAMP_H * k / n
		var h1 := RAMP_H * (k + 1) / n
		ink.quad([Vector2(l, y0), Vector2(rr, y0), Vector2(rr, y1), Vector2(l, y1)], [h0, h0, h1, h1], [Vector2(0, 0.1 * k), Vector2(0.5, 0.1 * k), Vector2(0.5, 0.1 * k + 0.08), Vector2(0, 0.1 * k + 0.08)], Ink.ROOF, wood if k % 2 == 0 else wood.lightened(0.18), [0.05, 0.05, 0.05, 0.05])
		ink.line(Vector2(l, y1), Vector2(rr, y1), h1, h1, 1.0 if k < n - 1 else 2.2)
	for x: float in [l, rr]:
		ink.line(Vector2(x, lo), Vector2(x, hi), 0.0, RAMP_H, 1.9)
	ink.line(Vector2(l, lo), Vector2(rr, lo), 0.0, 0.0, 1.9)
	var at := func(x: float, y: float) -> Array: return [Vector2(x, y), RAMP_H * (lo - y) / RAMP.size.y + 0.4]
	for k in 2:
		var y := 985.0 + k * 34.0
		for e: float in [-16.0, 16.0]:
			var p0: Array = at.call(1880.0 + e, y + 12.0)
			var p1: Array = at.call(1880.0, y)
			ink.line(p0[0], p1[0], p0[1], p1[1], 3.2, Color(0.86, 0.28, 0.22), 1.0)


## The car is in the middle of the screen when slow, and a little behind it when quick, by where it is
## travelling (smoothed past the swing of a drift). Nothing turns and nothing zooms.
func _follow(delta: float) -> void:
	if _elsewhere():  # (the endless road's own camera)
		super._follow(delta)
		return
	cam_rot = YAW
	cam.ignore_rotation = false
	var z := _drive_zoom()
	_look_ahead(delta, z)
	cam.zoom = Vector2.ONE * z
	cam.rotation = YAW
	cam.position = pos + lead
	cam_goal_pos = cam.position
	var shake := 5.0 * _jolt()
	cam.offset = Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake))
	slant.set_shader_parameter("focus", cam.position)
	slant.set_shader_parameter("dist", LENS * view.y / z)
	slant_pic.set_shader_parameter("focus", cam.position)
	slant_pic.set_shader_parameter("dist", LENS * view.y / z)
	land.step(cam.position, view / z * 0.5)
	ink_mat.set_shader_parameter("focus", cam.position)
	ink_mat.set_shader_parameter("cam_d", LENS * view.y / z)
	for m: ShaderMaterial in roadside.live:
		m.set_shader_parameter("focus", cam.position)
		m.set_shader_parameter("cam_d", LENS * view.y / z)
	car_off = _up(car_z)
	# what stands nearer the camera than the car is drawn over it (not while it's up the ramp or in the air)
	var deep := Vector2.DOWN.rotated(YAW)
	for st in stands:
		var off: Vector2 = Vector2(st["at"]) - pos
		st["node"].z_index = 1 if car_z <= 0.0 and off.length_squared() < 90000.0 and _nearer(st["poly"], deep) else 0


## Whether this shape is wholly on the camera's side of the car's middle, straight down the screen from it.
func _nearer(poly: PackedVector2Array, deep: Vector2) -> bool:
	var hit := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([pos, pos + deep * 260.0]), poly)
	return not hit.is_empty()


# ---------------------------------------------------------------- on the screen

static func clock_text(t: float) -> String:
	var c := int(roundf(t * 100.0))
	var s := "%02d.%02d" % [c / 100 % 60, c % 100]
	return "%d:%s" % [c / 6000, s] if c >= 6000 else s


func _mid(n: Node2D, s: String, y: float, size: int, col: Color) -> void:
	var font: Font = ui_font()
	_text(n, font, s, Vector2((view.x - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) * 0.5, y), size, col)


func _draw_hud(n: Node2D) -> void:
	if fade_rect == null:
		return
	super._draw_hud(n)  # the points, the combo and the stamps, as in the endless run
	if _elsewhere():
		_own_hud(n)
		_draw_result(n, view.y * 0.24)
		return
	var font: Font = ui_font()
	var y := _top() + 70.0
	_text(n, font, "%d of %d things done" % [did.size(), TASKS.size()], Vector2(30, y + 68), 24, Color(PEN, 0.7))
	if lap_on or gym >= 0:
		var t := clock_text(run_t)
		_mid(n, "lap %d of %d" % [lap_no, LAPS] if lap_on else "%d of %d" % [gym + 1, GYM.size()], y + 6, 24, Color(PEN, 0.7))
		_mid(n, t + ("  +%d" % cones_hit if cones_hit > 0 else ""), y - 24, 44, RED_INK if cones_hit > 0 else PEN)
	if gym >= 0:
		_mid(n, GYM[gym][0], view.y * 0.86, 34, PEN)
	if state == "ready" and first:
		_mid(n, "hold to go", view.y * 0.3, 60, PEN)
		_mid(n, "Over the line starts the gymkhana." if event == "gym" else "Over the line starts the clock, for %d laps." % LAPS, view.y * 0.3 + 52, 28, Color(PEN, 0.8))
		_mid(n, "Or drive anywhere: things to try are on the ground.", view.y * 0.3 + 88, 28, Color(PEN, 0.8))
	var h := view.y * 0.24
	_draw_result(n, h)
	if clock - lap_done >= 4.0 and clock - did_t < 2.6:
		var a := smoothstep(0.0, 0.15, clock - did_t) * (1.0 - smoothstep(2.1, 2.6, clock - did_t))
		_mid(n, String(TASKS[did_last][0]).replace("|", " "), h, 40, Color(PEN, a))
		_mid(n, "done, %d of %d" % [did.size(), TASKS.size()], h + 46, 34, Color(RED_INK, a))


func _own_hud(_n: Node2D) -> void:
	pass


## The last run's time, its medal, and how it compares.
func _draw_result(n: Node2D, h: float) -> void:
	if clock - lap_done < 4.0:
		var a := 1.0 - smoothstep(3.5, 4.0, clock - lap_done)
		_mid(n, clock_text(res["t"]), h, 84, Color(PEN, a))
		var yy := h + 50.0
		if int(res["medal"]) > 0:
			_mid(n, MEDAL_NAMES[res["medal"]] + " medal", yy, 46, Color(RED_INK, a))
			yy += 44.0
		if res["from"] != "":
			_mid(n, res["from"], yy, 34, Color(PEN, a))
			yy += 38.0
		var lb: float = res["last"]
		if lb > 0.0:
			_mid(n, ("new best, %.2f s quicker" if float(res["t"]) < lb else "%.2f s from your best") % absf(float(res["t"]) - lb), yy, 28, Color(PEN, 0.75 * a))
