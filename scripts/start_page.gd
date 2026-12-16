extends Node
## The drift pit: a night car meet on a lot that fills the screen, with its own way out at the top (the start of the road
## lies just past it, off the screen). The chosen car's stats lie on a sheet of paper at the bottom; how to choose a car
## and how to start are written on the ground.
## The meet: show cars parked at angles (hoods popped, doors open, a boot speaker, headlights on), a crowd
## drawn from above at true size, a coffee van, chairs, a camera on a tripod, lamp posts, a MEET sign, old
## donut marks, a drone, and the whole lot shaded for night except where the lights fall. The chosen car
## never stops: it runs a figure of eight with donut laps and a 360 spin through the middle, the crowd
## turning to watch. Holding a side sends it from wherever it is straight to the start line, then it's yours.
## The settings are written on the paper to the right, beside the gear; the gear moves the camera there,
## any other tap back.

const Vehicles = preload("res://scripts/vehicles.gd")
const DrawNode = preload("res://scripts/draw_node.gd")
const Garage = preload("res://scripts/garage.gd")
const HomeMenu = preload("res://scripts/home_menu.gd")
const BEAM = preload("res://art/ink/beam.png")
const Brush = preload("res://scripts/brush.gd")
const Ink = preload("res://scripts/ink.gd")
const Roadside = preload("res://scripts/roadside.gd")
const Kit = preload("res://scripts/street_kit.gd")
const CAR_TINTS := [Color(0.9, 0.42, 0.34), Color(0.46, 0.66, 0.86), Color(0.95, 0.78, 0.36), Color(0.94, 0.93, 0.88), Color(0.52, 0.72, 0.54), Color(0.7, 0.58, 0.8), Color(0.64, 0.68, 0.74), Color(0.94, 0.62, 0.36)]
const PENCIL := Color(0.19, 0.19, 0.24, 0.88)
const SOFT := Color(0.19, 0.19, 0.24, 0.45)
const RED := Color(0.78, 0.2, 0.17, 0.9)
const RUBBER := Color(0.08, 0.08, 0.1)
const HINT_LOOP := 4.4  # seconds each line of the hint at the bottom stays (two take turns)
const M := 76.0 / 4.5  # one metre: the Evo is 76 long

## The layout, relative to the start of the road (road[0] is (0, 0) and the road heads up, -y).
const FRONT := 45.0  # the kerb along the top of the lot; the way out opens in it onto the road
const GATE_S := 215.0  # how far up the road the meet's gate stands over it
const GATE_W := 98.0  # its towers this far either side of the road's middle
const MOUTH_S := 410.0  # how far up the road the pit's asphalt runs, wearing away into the road's own paper
const PAGE_W := 700.0  # how much of the page the home camera shows across
const MEET_TOP := 90.0  # the top of the screen at the pit; the lot runs on a little past the screen, all round
const MEET_MIN := 1150.0  # the pit needs this much height; a short, wide screen sees more at its sides instead
const EDGE := 100.0  # how far past the screen the lot goes, wearing away into the paper
const GAP := 200.0  # the paper between the four parts of the sheet (the maps, the modes, the pit; the settings beside it)
const GEAR_R := 30.0
const PANEL_W := 255.0  # the settings, written to the right of the page, beside the gear
const ROW := 64.0  # a settings row (about 48 dp to tap on a phone at the settings zoom)
const MAX_MARKS := 700  # trick marks kept per tyre (about two laps); past that the oldest wear away
const MARK_FADE := 350.0  # the oldest this many points of a tyre's marks fade in, so they wear away softly
const MARK_TONE := 0.6  # the trick marks a little lighter than the run's skids (the drawn rings under them stay)

## Set when the page is drawn again after a change in the settings, so the new page starts where the old
## one was looking (the settings) and pans home: no visible jump.
static var reopen_from_settings := false

var g: Node  # drift.gd
var stats_shown: MeshInstance2D  # the car's name and stats, drawn once into their own small image (they change with the car)
var art_rect := Rect2()
var art_scale := 1.5  # image pixels per world unit: the screen's own, so it is as sharp on every phone
var shown: MeshInstance2D
## Finished images of the still drawing, kept between visits to the start page: it is only drawn again when
## something on it changes (the car, the best run, the screen's shape).
static var baked := {}
static var baked_stats := {}
var trick_marks: Node2D  # the chosen car's fresh tyre marks
var crowd: Node2D  # the people (they turn to watch)
var shade: Node2D  # night
var hint: Node2D  # the "hold" handwriting
var panel: Node2D  # the settings
var sky: Node2D  # the drone, above everything
var hint_t := 0.0
var gone_t := 0.0  # how long since the run began
var mode := "home"  # home (the pit), maps, modes, fly (the camera on its way between them), settings, look (a garage car's note), swap (cars changing places), exit, gone
var menu: HomeMenu  # the maps and the ways to play them, further up the sheet (home_menu.gd)
var settings_from := "home"  # where the settings go back to
var garage: RefCounted  # the cars parked at the meet, to look at, buy and drive (garage.gd)
var home_cam := Vector2(0, 70)
var settings_cam := Vector2(370, 300)
var panel_top := 0.0  # the "settings" heading, level with the gear
var panel_x := 395.0  # its left edge: just past the right edge of the screen at home
var picking := false  # the settings show the "jump to" list instead (a page of it at a time)
var pick_page := 0
const PICK_ROWS := 11  # places on one page of the list
var cam_pos := Vector2(0, 70)  # where the camera eases to
var cam_zoom := 1.0
var start_cam := Vector2(0, 70)  # where it starts
var start_zoom := 1.0
var home_zoom := 1.0
## The whole sheet (the maps, the modes, the pit) lies turned the way the drive sees the place, so that the pit is seen
## just as the drive is, before it starts. Places in this file are on the sheet, upright as you read it; `frame` puts them
## into the world (the cars, the people and the driver's path are kept as they are in the world).
var frame := Transform2D.IDENTITY
var unframe := Transform2D.IDENTITY
var pit_cam := Vector2.ZERO  # where the camera looks in the pit, leaning over
var pit_zoom := 1.0
var start_lean := 0.0
var shade_at: MeshInstance2D
var hits: Array = []  # settings rows: {rect, kind, key, opts, def}
var rebuild := false  # a change that needs the page drawn again (a jump: the road itself changes)
var stats_rect := Rect2()  # the sheet of paper with the car's stats (its own picture)
var half := Vector2(350, 700)  # half of what the screen shows
var lot := Rect2()  # what the screen shows of the pit
var lobe := 72.0  # the radius of each donut / figure-of-eight loop
var lobe_at := Vector2(0, 130)  # from the middle to the lower loop (the upper one is the other way)
var low := 0.0  # how far the phone's bar or camera reaches down from the top
var meet_bot := 600.0
var van_at := Vector2.ZERO
var tent_at := Vector2.ZERO
var bulbs: Array = []  # where the string of bulbs lights the ground
var hint_on := 1.0  # how far the writing at the bottom is there
var pad := Vector2.ZERO  # the middle of the figure of eight
var gear := Vector2(290, -480)
var driver := Driver.new()
var people: Array = []  # {p, ang, look, kind, sd, rate}
var cars: Array = []  # {p, ang, opts}
var lights: Array = []  # world points the night shading leaves lit
var lamps: Array = []  # the lamp posts
var mips := false  # pictures seen at a slant are kept in smaller sizes too, so that fine grain never shimmers (car_park.gd)
var beams: Node2D  # the light the headlights throw on the ground
var glints: Node2D  # the lit lamps themselves
var lit := {}  # each garage car: how far its headlights are on (0..1)
var me_lit := 1.0  # the same for the car doing the tricks
var marks := [[], [], [], []]  # per tyre (rears, then fronts): runs (PackedVector2Array) of marks, oldest first
var drone := Vector2.ZERO
var shade_tex: Texture2D
var shade_rect := Rect2()


## Where everything on the page goes (the camera, the title, the meet, the gear and the settings),
## worked out before the road is drawn so the road can keep clear of the gear and the settings.
func layout(game: Node) -> void:
	g = game
	home_zoom = minf(g.view.x / PAGE_W, g.view.y / MEET_MIN)
	half = g.view / home_zoom * 0.5
	low = g._top() / home_zoom
	home_cam = Vector2(0, MEET_TOP + half.y)
	meet_bot = MEET_TOP + half.y * 2.0
	lot = Rect2(-half.x, MEET_TOP, half.x * 2.0, half.y * 2.0)
	stats_rect = Rect2(-PAGE_W * 0.5, meet_bot - 216.0, PAGE_W, 206.0)
	frame = Transform2D(g.YAW, Vector2(24.0, -90.0))  # (the gate at its top is on the road, a little past its start)
	unframe = frame.affine_inverse()
	pit_zoom = home_zoom * 0.86  # (a little further back: the gate over the road shows above the pit)
	var tall: float = g.view.y / pit_zoom  # the bottom of the pit at the bottom of the screen; past the gate, the road
	pit_cam = Vector2(0.0, meet_bot - 0.5 * tall / (sin(g.PIT_PITCH) + 0.5 * cos(g.PIT_PITCH) / g.PIT_LENS))
	# the figure of eight stands upright in the room between what is written at the top and at the bottom
	var from := MEET_TOP + low + 300.0
	var to := meet_bot - 375.0
	pad = Vector2(0, (from + to) * 0.5)
	lobe = clampf((to - from) * 0.1 + 20.0, 70.0, 88.0)
	lobe_at = Vector2(0, clampf((to - from) * 0.5 - lobe - 52.0, 118.0, 205.0)).rotated(0.13)
	gear = Vector2(half.x - 58.0, MEET_TOP + low + 60.0)  # the screen's top right
	panel_top = gear.y + 10.0
	panel_x = half.x + EDGE + 40.0
	settings_cam = Vector2(panel_x + PANEL_W * 0.5, panel_top + 470.0)


## The places the road and the street keep out of (world rects): the lot and the settings.
func keep_clear() -> Array:
	# (the lot lies turned: cut in strips across the world)
	var area := Rect2(lot.position + Vector2(-EDGE, -EDGE * 0.4), lot.size + Vector2(EDGE * 2.0, EDGE * 1.4))
	var q := frame * PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	var y0 := INF
	var y1 := -INF
	for p in q:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	var out: Array = []
	for e: float in [-1.0, 1.0]:  # (and the grass and the hedges either side of the way out: no buildings there)
		var m: Array = _mouth(e)
		var pts: PackedVector2Array = m[0]
		for i in range(0, pts.size(), 4):
			if float(m[1][i]) > 0.3:
				out.append(Rect2(frame * (pts[i] + _out(pts, i, e) * 50.0) - Vector2(60, 60), Vector2(120, 120)))
	var n := 14
	for k in n:
		var a := lerpf(y0, y1, float(k) / n)
		var b := lerpf(y0, y1, (k + 1.0) / n)
		var x0 := INF
		var x1 := -INF
		for part in Geometry2D.intersect_polygons(q, PackedVector2Array([Vector2(-9999, a), Vector2(9999, a), Vector2(9999, b), Vector2(-9999, b)])):
			for p: Vector2 in part:
				x0 = minf(x0, p.x)
				x1 = maxf(x1, p.x)
		if x1 > x0:
			out.append(Rect2(x0, a, x1 - x0, b - a))
	return out


## The meet's gate over the road, where the asphalt runs out: two lattice towers with a truss across, a chequered banner
## hung under it and the meet's flags on top; on the right a taller tower with a stair up to the commentators' box.
## Something tall at the start of the road, so the place has a far end to it.
func _gate(ink: Ink) -> void:
	var w := func(x: float, s: float) -> Vector2: return Vector2(x, -s)  # (on the road: it runs straight up from the start)
	var red := Color(0.86, 0.3, 0.24)
	var tower := func(x: float, top: float) -> void:
		var c: Vector2 = w.call(x, GATE_S)
		var q := [c + Vector2(-7, -7), c + Vector2(7, -7), c + Vector2(7, 7), c + Vector2(-7, 7)]
		ink.small_box(Ink._ob(c, Vector2.RIGHT, 13.0, 13.0), 0.0, 9.0, Ink.PLAIN, Color(0.84, 0.82, 0.78), Color(0.9, 0.88, 0.84), 1.4)  # its weight
		for k in 4:
			ink.upright(q[k], 9.0, top, 1.3, ink.across)
		var h := 9.0
		var k := 0
		while h < top - 1.0:  # rings and zigzag bracing up each face
			var h2 := minf(h + 18.0, top)
			for f in 4:
				var a: Vector2 = q[f]
				var b: Vector2 = q[(f + 1) % 4]
				ink.line(a, b, h2, h2, 0.8)
				ink.line(a if (k + f) % 2 == 0 else b, b if (k + f) % 2 == 0 else a, h, h2, 0.7, Color(Ink.INK, 0.7))
			h = h2
			k += 1
	var tall := 170.0
	var top := 128.0
	tower.call(-GATE_W, top + 16.0)
	tower.call(GATE_W, tall)
	for e: float in [-1.0, 1.0]:  # the truss across: two deep, zigzag between
		var a: Vector2 = w.call(-GATE_W + 7.0, GATE_S + e * 6.0)
		var b: Vector2 = w.call(GATE_W - 7.0, GATE_S + e * 6.0)
		ink.line(a, b, top, top, 1.2)
		ink.line(a, b, top + 16.0, top + 16.0, 1.2)
		var n := 12
		for k in n:
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, (k + 1.0) / n)
			ink.line(p0, p1, top if k % 2 == 0 else top + 16.0, top + 16.0 if k % 2 == 0 else top, 0.7, Color(Ink.INK, 0.7))
	# the banner: a chequer, two rows, facing the pit
	var b0: Vector2 = w.call(-GATE_W + 16.0, GATE_S - 7.0)
	var b1: Vector2 = w.call(GATE_W - 16.0, GATE_S - 7.0)
	var cols := 14
	for k in cols:
		for row in 2:
			var h0 := top - 26.0 + row * 13.0
			ink.panel(b0.lerp(b1, float(k) / cols), b0.lerp(b1, (k + 1.0) / cols), h0, h0 + 13.0, Vector2.DOWN,
				Color(0.2, 0.2, 0.24) if (k + row) % 2 == 0 else Color(0.97, 0.96, 0.93), 0.1, 0.0)
	ink.upright(b0, top - 26.0, top, 1.3, Vector2.RIGHT)
	ink.upright(b1, top - 26.0, top, 1.3, Vector2.RIGHT)
	ink.line(b0, b1, top - 26.0, top - 26.0, 1.3)
	ink.line(b0, b1, top, top, 1.3)
	var pole: Vector2 = w.call(-GATE_W, GATE_S)  # a flag on the low tower
	ink.upright(pole, top + 16.0, top + 44.0, 0.9, ink.across)
	ink.quad([pole, pole + Vector2(18.0, 1.0), pole + Vector2(18.0, 1.0), pole], [top + 44.0, top + 40.0, top + 36.0, top + 32.0],
		[Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.03), Vector2(0, 0.03)], Ink.ROOF, Color(0.96, 0.8, 0.3), [0.1, 0.1, 0.1, 0.1])
	# the commentators' box on the tall tower, its stair up the side
	var c: Vector2 = w.call(GATE_W, GATE_S)
	ink.small_box(Ink._ob(c, Vector2.RIGHT, 15.0, 13.0), tall, tall + 26.0, Ink.PLAIN, Color(0.93, 0.9, 0.84), Color(0.93, 0.9, 0.84), 1.5)
	ink.panel(c + Vector2(-13.0, 13.0), c + Vector2(13.0, 13.0), tall + 9.0, tall + 21.0, Vector2.DOWN, Color(0.4, 0.52, 0.66), 0.3, 1.0)  # its window
	ink.pitched(Ink._ob(c, Vector2.RIGHT, 18.0, 16.0), tall + 26.0, 10.0, red, 0.0, Color(0.93, 0.9, 0.84), 1.6)
	ink.upright(c + Vector2(14.0, -12.0), tall + 36.0, tall + 70.0, 0.9, ink.across)  # its aerial and pennant
	ink.quad([c + Vector2(14.0, -12.0), c + Vector2(34.0, -11.0), c + Vector2(34.0, -11.0), c + Vector2(14.0, -12.0)], [tall + 70.0, tall + 66.0, tall + 60.0, tall + 56.0],
		[Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.03), Vector2(0, 0.03)], Ink.ROOF, red, [0.1, 0.1, 0.1, 0.1])
	var st := 9.0
	while st < tall - 8.0:  # the stair, zigzag up the outside
		var side := 1.0 if int(st / 32.0) % 2 == 0 else -1.0
		ink.line(c + Vector2(11.0, -9.0 * side), c + Vector2(11.0, 9.0 * side), st, st + 32.0, 1.0)
		ink.line(c + Vector2(16.0, -9.0 * side), c + Vector2(16.0, 9.0 * side), st + 6.0, st + 38.0, 0.7, Color(Ink.INK, 0.6))
		st += 32.0
	for e: float in [-1.0, 1.0]:  # tyres stacked at their feet
		ink.tyres(w.call(e * (GATE_W + 2.0), GATE_S + 26.0), 9.0, 24.0)


## A way bent in one long, gentle curve to pass what stands at c (the tyres and the cone the loops go round).
static func _swing(path: PackedVector2Array, c: Vector2, need: float) -> PackedVector2Array:
	var far := PackedFloat32Array([0.0])
	var best := 0
	for i in range(1, path.size()):
		far.append(far[i - 1] + path[i].distance_to(path[i - 1]))
		if path[i].distance_to(c) < path[best].distance_to(c):
			best = i
	var d := path[best].distance_to(c)
	if best == 0 or best == path.size() - 1 or d >= need:
		return path
	var side := (path[best + 1] - path[best - 1]).normalized().orthogonal()
	if side.dot(path[best] - c) < 0.0:
		side = -side
	var out := path.duplicate()
	for i in path.size():
		var ends := smoothstep(0.0, 120.0, far[i]) * smoothstep(0.0, 160.0, far[far.size() - 1] - far[i])
		out[i] += side * (need - d) * exp(-pow((far[i] - far[best]) / 120.0, 2.0)) * ends
	return out


## Whether a place in the world is on the pit's asphalt.
func in_lot(p: Vector2) -> bool:
	return lot.grow(EDGE * 0.7).has_point(unframe * p)


## A picture lying on the sheet, in small pieces: the slant is worked out at the corners only, and one big picture was bent
## out of line with everything on it.
static func _grid(r: Rect2, cell: float) -> ArrayMesh:
	var nx := maxi(1, ceili(r.size.x / cell))
	var ny := maxi(1, ceili(r.size.y / cell))
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in ny + 1:
		for x in nx + 1:
			var f := Vector2(float(x) / nx, float(y) / ny)
			v.append(r.position + r.size * f)
			uv.append(f)
			if x < nx and y < ny:
				var i := y * (nx + 1) + x
				idx.append_array([i, i + 1, i + nx + 2, i, i + nx + 2, i + nx + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func setup(game: Node) -> void:
	layout(game)
	_build_meet()
	# The still drawing is thousands of pencil strokes: drawn once into an image, which the page shows.
	art_rect = lot.grow(EDGE + 6.0)
	var top := art_rect.position.y
	for e: float in [-1.0, 1.0]:
		for p: Vector2 in _mouth(e)[0]:
			top = minf(top, p.y - 110.0)
	art_rect = art_rect.grow_side(SIDE_TOP, art_rect.position.y - top)  # (and the way out onto the road)
	var win := DisplayServer.window_get_size()
	art_scale = clampf(float(win.x) / g.view.x * home_zoom, 1.0, 2.5) if win.x > 0 else 1.5
	shown = MeshInstance2D.new()
	shown.mesh = _grid(art_rect, 60.0)
	shown.transform = frame
	mips = true  # (the whole sheet is seen from further away)
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shown.material = g.depth.premul_mat  # (a picture's see-through parts already have their colour multiplied in: shown the plain way they came out dark)
	g.world.add_child(shown)
	g.world.move_child(shown, g.road_layer.get_index() + 1)  # pencil on the page, under skids and the car
	stats_shown = MeshInstance2D.new()
	stats_shown.mesh = _grid(stats_rect, 50.0)
	var foot := Vector2(0.0, meet_bot)  # (a little smaller: near the eye it is drawn bigger)
	stats_shown.transform = frame * Transform2D(0.0, Vector2.ONE * 0.74, 0.0, foot * 0.26 + Vector2(0.0, -4.0))
	stats_shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stats_shown.material = g.depth.premul_mat
	g.world.add_child(stats_shown)
	g.world.move_child(stats_shown, shown.get_index() + 1)
	_bake_art()
	_bake_stats()
	trick_marks = _world_layer(_draw_marks)
	g.world.move_child(trick_marks, shown.get_index() + 1)
	var standing := _stand_meet()
	g.world.move_child(standing, trick_marks.get_index() + 1)
	beams = _world_layer(_draw_beams)
	g.world.move_child(beams, trick_marks.get_index() + 1)  # (over the marks, under whatever stands)
	crowd = _world_layer(_draw_crowd)
	g.world.move_child(crowd, standing.get_index() + 1)
	shade_at = MeshInstance2D.new()
	g.world.add_child(shade_at)
	g.world.move_child(shade_at, crowd.get_index() + 1)
	shade = _layer(_draw_shade)
	g.world.move_child(shade, shade_at.get_index() + 1)
	hint = _layer(_draw_hint)
	g.world.move_child(hint, shade.get_index() + 1)
	panel = _layer(_panel)
	panel.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # for the rubbed-out patch of paper behind it
	g.world.move_child(panel, hint.get_index() + 1)
	sky = _world_layer(_draw_sky)  # last: above the car
	glints = _world_layer(_draw_glints)
	garage = Garage.new()
	garage.setup(self)
	_make_shade()
	menu = HomeMenu.new(self)
	menu.setup()
	_light_step(INF)
	driver.set_path(_trick_path(), true)
	driver.spins = _spins
	driver.stops = _stops
	driver.s = driver.total * 0.62  # somewhere in the loop, already moving
	drone = frame * (pad + Vector2(90, -110))
	cam_pos = frame * pit_cam
	cam_zoom = pit_zoom
	start_lean = 1.0
	if not reopen_from_settings:
		mode = menu.first()
		if mode != "home":
			cam_pos = frame * (menu.at[mode] as Vector2)
			cam_zoom = home_zoom
			start_lean = 0.0
	start_cam = cam_pos
	start_zoom = cam_zoom
	if reopen_from_settings:
		reopen_from_settings = false
		mode = "home"
		start_lean = 0.0
		start_cam = frame * settings_cam
		start_zoom = _settings_zoom()
	_place_car(0.0)


## Something drawn on the sheet.
func _layer(fn: Callable) -> Node2D:
	var n := _world_layer(fn)
	n.transform = frame
	return n


## Something drawn where it is in the world.
func _world_layer(fn: Callable) -> Node2D:
	var n := DrawNode.new()
	n.draw_fn = fn
	g.world.add_child(n)
	return n


func _settings_zoom() -> float:
	return minf(g.view.x / 560.0, g.view.y / 1260.0)  # (room for every row on a 16:9 screen too)


## Every frame on the start page: the car keeps doing tricks, the crowd watches, the hint writes itself.
func update(delta: float) -> void:
	if mode == "gone":
		return
	hint_t += delta
	menu.update(delta)
	if not menu.pit_near():  # (choosing a map, far up the sheet: the meet waits, and is quiet)
		g.slip = 0.0
		g.speed = 0.0
		garage.update(delta)
		return
	if not garage.swap.is_empty():
		garage.swap_step(delta)  # (it drives the cars itself; also once you've taken over, until you drive off)
	else:
		driver.step(delta)
		_place_car(delta)
	hint.queue_redraw()
	garage.update(delta)
	_light_step(delta)


## Hold: from wherever it is, the car heads for the start line on one sweeping line through the stats.
func begin_exit(line: Vector2) -> void:
	mode = "exit"
	menu.hide_label()
	garage.end_swap()  # (taken over mid-swap: the run's drive out drives the car from here)
	var p := driver.at(driver.s)
	var d := Vector2.from_angle(driver.dir(driver.s))
	var far := p.distance_to(line)
	var reach := clampf(far * 0.45, 90.0, 220.0)
	var path := PackedVector2Array()
	# straight out between the cars at the top and through the gate, then round onto the road
	var gate := frame * Vector2(0.0, MEET_TOP + 70.0)
	var out := -frame.y
	var c1 := p + d * reach
	var c2 := gate - out * clampf(p.distance_to(gate) * 0.5, 120.0, 420.0)
	for i in 110:
		path.append(p.bezier_interpolate(c1, c2, gate, i / 110.0))
	var r2 := gate.distance_to(line) * 0.42
	for i in 41:
		path.append(gate.bezier_interpolate(gate + out * r2, line + Vector2(0.0, r2), line, i / 40.0))
	for c: Vector2 in [frame * (pad - lobe_at), frame * (pad + lobe_at)]:
		path = _swing(path, c, 44.0)
	path = avoid_path(path, garage.obstacles(), 3, 24)  # (round the parked cars, not over them)
	driver.set_path(path, false)
	driver.extra_goal = driver.settle_goal()  # (part way through a spin: it carries on round, then settles)
	driver.vmax = 400.0
	driver.grip = 650.0  # throws it through the turn out of the meet sideways rather than braking for it
	driver.end_speed = -1.0  # no lifting at the end: it reaches the line flat out and the run carries that on
	driver.accel = 420.0  # it means it: hard on the throttle out of the meet
	driver.spins = []
	driver.stops = []
	driver.hold = 0.0


## A way bent round other cars: every point (but the first few, which keep the car's own direction, and the
## last few, where it's headed) is pushed out of the cars' outlines and smoothed with its neighbours, over and
## over, until the way curves round them in one easy line. Nothing turns at once: the car follows the curve,
## and the tighter it is, the more the driver slows for it. `obst`: [centre, radius] circles (garage.obstacles).
static func avoid_path(pts: PackedVector2Array, obst: Array, keep_start: int, keep_end: int, clear := 24.0) -> PackedVector2Array:
	if obst.is_empty() or pts.size() < keep_start + keep_end + 3:
		return pts
	var p := pts.duplicate()
	var n := p.size()
	# a car it starts among (its own spot it's leaving, one it's touching) is driven out of, not swerved
	# round: pushing the way out of it right at the car bent the way sharply, and the car whipped round
	var live: Array = []
	for o in obst:
		if pts[0].distance_to(o[0]) >= float(o[1]) + 4.0:
			live.append(o)
	if live.is_empty():
		return pts
	# and near the car a point may move only as far as a turn no tighter than about 90 px round allows
	var room := PackedFloat32Array()
	room.resize(n)
	var along := 0.0
	for i in n:
		if i > 0:
			along += pts[i].distance_to(pts[i - 1])
		room[i] = along * along / 180.0
	# (each point looks only at the cars near it: every point against every car, 90 times over, took about
	# 15 ms on a PC, a hitch on a phone right as the car takes off)
	var near: Array = []
	near.resize(n)
	for i in n:
		var mine: Array = []
		for o in live:
			if pts[i].distance_to(o[0]) < float(o[1]) + clear + 90.0:
				mine.append(o)
		near[i] = mine
	for it in 90:
		var shift := 0.0  # (how far any point moved this time round: once nothing moves, it's done)
		for i in range(keep_start, n - keep_end):
			var q := p[i]
			for o in near[i]:
				var c: Vector2 = o[0]
				var need: float = float(o[1]) + clear
				var dv := q - c
				var l := dv.length()
				if l < need:
					var away := dv / l if l > 0.01 else (p[i + 1] - p[i - 1]).orthogonal().normalized()
					q += away * (need - l) * 0.6
			q = pts[i] + (q - pts[i]).limit_length(room[i])
			shift = maxf(shift, q.distance_squared_to(p[i]))
			p[i] = q
		for i in range(keep_start, n - keep_end):  # smoothed with its neighbours: no kinks
			var q := p[i].lerp((p[i - 1] + p[i + 1]) * 0.5, 0.5)
			q = pts[i] + (q - pts[i]).limit_length(room[i])
			shift = maxf(shift, q.distance_squared_to(p[i]))
			p[i] = q
		if shift < 0.0025 and it > 10:  # (under 0.05 px)
			break
	return p


## Whether the player can take over: the car has turned out of the donuts and is pointing at the road.
func can_take_over(line: Vector2) -> bool:
	if driver.s < 40.0 or driver.at(driver.s).distance_to(line) > 200.0:
		return false  # (still among the cars, or turning out of the gate: it finds its own way)
	return absf(wrapf(driver.dir(driver.s) + PI * 0.5, -PI, PI)) < deg_to_rad(9.0)


## After the run has started: the drone that was filming flies back to the pit and hovers there.
func after(delta: float) -> void:
	if gone_t < 0.8:
		gone_t += delta
		if gone_t >= 0.8:
			garage.showroom.dispose()  # (the close look's 3D, let go for the run: not in the very frame the road becomes yours)
	garage.parking_step(delta)
	if g.state == "play" and in_lot(g.pos):
		_pit_hits(delta)
	var home := frame * (pad + Vector2(90, -110))
	if drone.distance_to(home) < 0.5:
		return
	drone = drone.move_toward(home, minf(220.0, 40.0 + drone.distance_to(home) * 1.6) * delta)
	sky.queue_redraw()


## The run out to the line, every frame; true once the car is on it.
func drive_exit(delta: float) -> bool:
	hint_t += delta
	driver.step(delta)
	_place_car(delta)
	garage.parking_step(delta)  # (an old car still parking itself)
	garage.contacts()
	return driver.s >= driver.total - 0.5


func _redraw_art() -> void:
	_bake_art()


## The stats, for the car you drive now: only their small picture is drawn again (the whole page's took
## a slow frame, about 50 ms on a PC, right as the cars changed places).
func _redraw_stats() -> void:
	_bake_stats()


## What the still drawing shows, so a kept image is only reused when it would look the same.
func _art_key() -> String:
	# (not the screen's size itself: on a phone it changes once the bars hide, maybe while this is drawn,
	# and the drawing doesn't depend on it; art_rect, made from it, is here)
	return "%s|%s" % [art_rect, low]


func _stats_key() -> String:
	return "%s|%s|%s" % [art_scale, stats_rect, String(_cfg().get_value("dev", "car", Vehicles.STARTER))]


## Shows the still drawing: a kept image if there is one, else draws it once into an image (a frame later
## the image is copied out and kept, and the drawing setup is let go).
func _bake_art() -> void:
	_bake(shown, art_rect, _draw_art, _art_key, baked)


func _bake_stats() -> void:
	_bake(stats_shown, stats_rect, func(n: Node2D) -> void: _stats(n, g.ui_font()), _stats_key, baked_stats)


func _bake(sprite: Node2D, rect: Rect2, fn: Callable, key_fn: Callable, cache: Dictionary) -> void:
	var key: String = key_fn.call()
	if cache.has(key):
		sprite.texture = cache[key]
		return
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.size = Vector2i(rect.size * art_scale)
	add_child(vp)  # in the tree first: its canvas exists only from then
	vp.canvas_transform = Transform2D(0.0, Vector2.ONE * art_scale, 0.0, -rect.position * art_scale)
	var dn := DrawNode.new()
	dn.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # (the brush's washes)
	dn.draw_fn = fn
	vp.add_child(dn)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	sprite.texture = vp.get_texture()
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or not is_instance_valid(vp):
		return  # (the page has gone, taking it with it)
	if sprite.texture == vp.get_texture():  # (not if a newer drawing has replaced it meanwhile)
		var img := vp.get_texture().get_image()
		if mips:
			img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		if key == key_fn.call():
			cache.clear()  # keep only the latest: each is several MB of graphics memory
			cache[key] = tex
		sprite.texture = tex
	dn.queue_free()  # let go of the drawing setup: the drawing first, the image surface a frame later
	await get_tree().process_frame
	if is_instance_valid(vp):
		vp.queue_free()


## The page is going (a run, a rebuild): the garage and its close look hold each other, so the link is
## broken here or neither would ever be let go (with the close look's sky, textures and crowd).
func _exit_tree() -> void:
	if garage != null:
		garage.showroom = null


## The run has started properly: the page stops moving and stays on the paper.
func leave() -> void:
	mode = "gone"
	me_lit = 0.0
	_light_step(0.0)
	_set_coins()
	menu.gone()
	panel.hide()
	panel.queue_redraw()
	hint.queue_redraw()
	crowd.queue_redraw()


## Puts the game's car where the driver is, with its slide, smoke and fresh marks; the crowd and the
## drone follow it.
func _place_car(delta: float) -> void:
	var s := driver.s
	g.pos = driver.at(s)
	g.vdir = driver.dir(s)
	g.heading = g.vdir + driver.slip + driver.extra
	g.speed = driver.v
	g.slip = absf(wrapf(g.heading - g.vdir, -PI, PI))
	var burn := driver.burnout
	if burn:  # standing on the brakes, rear tyres spinning: the car shudders and the tyres scream
		g.heading += sin(hint_t * 47.0) * 0.035
		g.slip = 0.9
	g.drift_amt = clampf(g.slip / 0.7, 0.0, 1.0)
	if delta <= 0.0:
		return
	var wh: Array = g._wheels()
	var sliding: bool = burn or (g.slip > 0.14 and g.speed > 30.0)
	if mode in ["home", "maps", "modes", "fly", "all"]:  # the trick marks (the run itself lays the game's own skids)
		var along := Vector2.from_angle(g.vdir)
		for k in 4:  # the rears mark as soon as it slides, the fronts in a real drift (as in the run)
			if burn:  # a burnout scrubs black rubber on the spot under the rear tyres
				if k < 2:
					_mark(k, wh[k] + along * randf_range(-6.0, 6.0), true)
			else:
				_mark(k, wh[k], sliding if k < 2 else (g.slip > 0.3 and g.speed > 30.0))
		trick_marks.queue_redraw()
	g.fx.haze = g.HAZE.get(g.car_fx, 1.0)
	g.fx.emit(delta, [wh[0], wh[1]], g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, sliding, false)
	if g.car_fx == "wind":
		g.wind.emit(delta, g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, g._pipes())
	elif g.car_fx == "smoke" or g.car_fx == "forge":
		g.smoke.forge = g.car_fx == "forge"
		g.smoke.emit(delta, g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, g._pipes())
	elif g.car_fx == "leaves":
		g.leaves.emit(delta, g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, g._pipes())
	elif g.car_fx == "wake":
		g.wake.emit(delta, g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, g._pipes())
	elif g.car_fx == "tear":
		g.tear.emit(delta, g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, g._pipes())
	elif g.car_fx == "mud":
		g.mud.emit(delta, g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, [wh[0], wh[1]])
	elif g.car_fx == "slick":
		g.slick.emit(delta, g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, [wh[0], wh[1]])
	elif g.car_fx == "dust":
		g.dust.emit(delta, g.vdir, 230.0 if burn else g.speed, g.slip, 330.0, g._pipes())
	for p in people:
		var want: float = (g.pos - p["p"]).angle()
		p["look"] = p["look"] + wrapf(want - p["look"], -PI, PI) * (1.0 - exp(-delta * p["rate"]))
	crowd.queue_redraw()
	drone = drone.lerp(g.pos + frame.basis_xform(Vector2(70, -80)), 1.0 - exp(-delta * 0.9))
	sky.queue_redraw()


func _mark(k: int, w: Vector2, on: bool) -> void:
	var runs: Array = marks[k]
	if not on:
		if not runs.is_empty() and (runs[runs.size() - 1] as PackedVector2Array).size() > 0:
			runs.append(PackedVector2Array())  # lift: the next slide starts a new mark
		return
	if runs.is_empty():
		runs.append(PackedVector2Array())
	var cur: PackedVector2Array = runs[runs.size() - 1]
	if cur.size() == 0 or cur[cur.size() - 1].distance_to(w) > 5.0:
		cur.append(w)
		runs[runs.size() - 1] = cur
	var total := 0
	for r in runs:
		total += (r as PackedVector2Array).size()
	while total > MAX_MARKS and not runs.is_empty():  # the oldest marks wear away
		var first: PackedVector2Array = runs[0]
		if first.size() <= 1:
			runs.pop_front()
			total -= first.size()
		else:
			first.remove_at(0)
			runs[0] = first
			total -= 1


# ---------------------------------------------------------------- the trick loop

var _spins: Array = []  # [from, to, turn]: the body turning round on its own (the 360, the moonwalk)
var _stops: Array = []  # [at, seconds]: a stop before launching off again (the burnout)
var slalom_cones: Array = []


## A figure of eight: one and a half donut laps round the left loop, across the middle (with a full
## 360 spin of the body on the way), one and a half laps the other way round the right loop, and back.
func _trick_path() -> PackedVector2Array:
	var a := Vector2(-lobe_at.length(), 0)  # (worked out lying down, then stood up)
	var b := -a
	var r := lobe
	var out := PackedVector2Array()
	out.append_array(_arc(a, r, PI * 0.5, PI * 0.5 + PI * 3.0))  # round the first loop, clockwise
	var i_cross := out.size()
	out.append_array(_cross(a + Vector2(0, -r), b + Vector2(0, r), Vector2.RIGHT))
	var i_cross_end := out.size()
	out.append_array(_arc(b, r, PI * 0.5, PI * 0.5 - PI * 3.0))  # round the other, anticlockwise
	out.append_array(_cross(b + Vector2(0, -r), a + Vector2(0, r), Vector2.LEFT))
	out = frame * Transform2D(lobe_at.angle(), pad) * out
	var acc := _lengths(out)
	var c0: float = acc[i_cross]
	var c1: float = acc[i_cross_end]
	_spins = [[lerpf(c0, c1, 0.22), lerpf(c0, c1, 0.78), TAU]]  # the 360 through the middle
	_stops = []
	slalom_cones.clear()
	return out


static func _lengths(p: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(p.size())
	for i in range(1, p.size()):
		out[i] = out[i - 1] + p[i].distance_to(p[i - 1])
	return out


static func _arc(c: Vector2, r: float, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := int(absf(to - from) * r / 4.0)
	for i in steps:
		var t := from + (to - from) * i / float(steps)
		out.append(c + Vector2(cos(t), sin(t)) * r)
	return out


static func _cross(p0: Vector2, p3: Vector2, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 60:
		out.append(p0.bezier_interpolate(p0 + d * 110.0, p3 - d * 110.0, p3, i / 60.0))
	return out


## A smooth curve from p0 (heading d0) to p3 (arriving heading d3), the end point left for what follows.
static func _link(p0: Vector2, d0: Vector2, p3: Vector2, d3: Vector2, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var dist := p0.distance_to(p3)
	var h := maxf(40.0, dist * k)
	var n := maxi(8, int(dist / 4.0))
	for i in n:
		out.append(p0.bezier_interpolate(p0 + d0 * h, p3 - d3 * h, p3, i / float(n)))
	return out


## Follows a path the way a driver would: brakes for tight turns before reaching them, lets the tail swing
## out with the speed and the tightness of the turn (a damped pendulum, so it flicks from one way to the
## other naturally), can throw the body round on its own (spins, a backwards slide), and can stop dead for
## a burnout and launch off again with the tail kicking out.
class Driver:
	var pts := PackedVector2Array()
	var acc := PackedFloat32Array()
	var total := 0.0
	var closed := true
	var s := 0.0
	var v := 110.0
	var slip := 0.0
	var slip_v := 0.0
	var extra := 0.0  # the body's own turn on top of the slide (spins, the moonwalk)
	var extra_v := 0.0  # how fast that turn is going (rad/s): carried on when it's broken off, never stopped dead
	var extra_goal := 0.0  # on an open path: the whole turn it settles on
	var spins: Array = []  # [from, to, turn]
	var stops: Array = []  # [at, seconds]
	var hold := 0.0  # seconds left standing at a stop
	var stop_done := -1  # the stop already made this lap
	var burnout := false
	var launch := 0.0  # seconds of hard throttle after a stop
	var vmax := 200.0
	var grip := 220.0  # how hard it may corner: speed = sqrt(grip * radius)
	var end_speed := -1.0  # an open path is arrived at about this fast
	var accel := 150.0
	var slide_k := 1.0  # how much the turns swing the tail out (less pulling away from a standstill)

	func set_path(p: PackedVector2Array, loop: bool) -> void:
		pts = p
		closed = loop
		acc = PackedFloat32Array()
		acc.resize(p.size())
		var t := 0.0
		for i in range(1, p.size()):
			t += p[i].distance_to(p[i - 1])
			acc[i] = t
		total = t + (p[p.size() - 1].distance_to(p[0]) if loop else 0.0)
		s = 0.0

	func at(d: float) -> Vector2:
		d = fposmod(d, total) if closed else clampf(d, 0.0, acc[acc.size() - 1])
		var hi := acc.size() - 1
		if d >= acc[hi]:
			if not closed:
				return pts[hi]
			return pts[hi].lerp(pts[0], (d - acc[hi]) / maxf(total - acc[hi], 0.001))
		var lo := 0
		while hi - lo > 1:
			var mid := (lo + hi) / 2
			if acc[mid] <= d:
				lo = mid
			else:
				hi = mid
		return pts[lo].lerp(pts[hi], (d - acc[lo]) / maxf(acc[hi] - acc[lo], 0.001))

	func dir(d: float) -> float:
		if not closed:  # near the ends of an open path, look along its last (or first) stretch, never past it
			d = clampf(d, 4.0, total - 4.0)
		return (at(d + 4.0) - at(d - 4.0)).angle()

	func curv(d: float) -> float:
		if not closed:
			d = clampf(d, 18.0, total - 18.0)
		return wrapf(dir(d + 14.0) - dir(d - 14.0), -PI, PI) / 28.0

	func _turn_at(d: float) -> float:
		var e := 0.0
		for sp in spins:
			e += float(sp[2]) * smoothstep(sp[0], sp[1], d)
		return e

	func _slow(d: float) -> bool:
		for sp in spins:
			if d >= float(sp[0]) - 30.0 and d <= float(sp[1]) + 10.0:
				return true
		return false

	## In small slices, so a slow frame never makes the slide's spring overshoot.
	func step(delta: float) -> void:
		var n := maxi(1, ceili(delta * 120.0))
		for i in n:
			_step(delta / n)

	func _step(delta: float) -> void:
		burnout = false
		if hold > 0.0:  # stopped: the burnout
			hold -= delta
			v = 0.0
			burnout = true
			extra_v = 0.0
			if hold <= 0.0:  # let go: it launches, the tail kicking out as the tyres bite
				launch = 0.9
				slip_v += 2.4 if randf() < 0.5 else -2.4
			slip_v += ((0.0 - slip) * 24.0 - slip_v * 7.0) * delta
			slip += slip_v * delta
			return
		var k := maxf(absf(curv(s)), absf(curv(s + maxf(v, 40.0) * 0.45)))
		var vt := clampf(sqrt(grip / maxf(k, 0.0005)), 60.0, vmax)
		if _slow(s + v * 0.5):
			vt = minf(vt, 95.0)
		for i in stops.size():  # braking to stop on the mark
			var ahead: float = float(stops[i][0]) - s
			if i != stop_done and ahead > -1.0 and ahead < 240.0:
				vt = minf(vt, sqrt(2.0 * 240.0 * maxf(ahead, 0.0)) + 1.0)
		if not closed and end_speed > 0.0:
			vt = minf(vt, end_speed + (total - s) * 0.9)
		launch = maxf(0.0, launch - delta)
		var up := 330.0 if launch > 0.0 else accel
		v = move_toward(v, vt, (up if vt > v else 280.0) * delta)
		var before := s
		s += v * delta
		if closed and s >= total:
			s -= total
			before -= total
			stop_done = -1
		for i in stops.size():
			var at_s: float = stops[i][0]
			if i != stop_done and before < at_s and s >= at_s - 0.5:
				stop_done = i
				s = at_s
				v = 0.0
				hold = stops[i][1]
		var want := clampf(curv(s) * v * 0.55 * slide_k, -1.15, 1.15)
		slip_v += ((want - slip) * 24.0 - slip_v * 7.0) * delta
		slip += slip_v * delta
		if closed:
			var e := _turn_at(s)
			extra_v = wrapf(e - extra, -PI, PI) / maxf(delta, 0.0001)  # (wrapped: a new lap starts the turn over)
			extra = e
		else:  # off the loop: it settles on a whole turn, carrying on as it was turning (a spring, no snap)
			extra_v += ((extra_goal - extra) * 30.0 - extra_v * 11.0) * delta
			extra += extra_v * delta

	## The whole turn to settle on when it leaves the loop: the next one the way it's turning, if it's in a
	## spin (turning back from part way round looked like a snap), else the nearest.
	func settle_goal() -> float:
		if extra_v > 0.5:
			return ceilf(extra / TAU - 0.02) * TAU
		if extra_v < -0.5:
			return floorf(extra / TAU + 0.02) * TAU
		return roundf(extra / TAU) * TAU


# ---------------------------------------------------------------- input

## A tap on the page (world position). True when it was meant for the page (gear, settings), so it must
## not count as holding a side.
func tap(wp: Vector2, screen: Vector2) -> bool:
	if mode in ["maps", "modes", "fly", "all"]:
		return menu.press(unframe * wp)
	if mode == "home":
		return menu.press_corner(screen) or garage.tap_home(wp)
	if mode == "look":
		garage.tap_look(screen)
		return true  # while a note is open, nothing starts a run
	if mode == "swap":
		return false  # (a hold now takes the new car straight away: drift.gd, garage.hurry)
	if mode != "settings":
		return false
	wp = unframe * wp
	for h in hits:
		if (h["rect"] as Rect2).has_point(wp):
			_use(h, wp)
			return true
	if not _panel_rect().has_point(wp):
		_close()  # a tap anywhere else goes back
	return true  # while the settings are open, nothing starts a run


## The settings: the camera flies to them, and back there after.
func open_settings(from: String) -> void:
	settings_from = from
	menu.go("settings")


func drag(wp: Vector2, screen: Vector2) -> void:
	menu.drag(unframe * wp)
	if mode == "look":
		garage.drag(screen)  # (a swipe round the car)
		return


func release() -> void:
	if menu:
		menu.release()
	if garage:
		garage.release()


func _panel_rect() -> Rect2:
	return Rect2(panel_x - 30.0, panel_top - 70.0, PANEL_W + 60.0, ROW * 14.0 + 160.0)  # (every row, and the two-line ones' extra)


## Back to the start page: the writing stays and the camera pans home. A handling change needs the road
## drawn again, so then the page is rebuilt, starting from this same view.
func _close() -> void:
	Sfx.tap()
	picking = false
	_set_coins()  # (a typed amount is kept, and its box goes, however the settings are left)
	if rebuild:
		reopen_from_settings = true
		g.home_requested.emit()
		return
	menu.go(settings_from)


func _use(h: Dictionary, wp: Vector2) -> void:
	var key: String = h["key"]
	match h["kind"]:
		"toggle":
			Sfx.tap()
			if key in ["sound", "music", "vibration"]:
				Game.set_setting(key, not _game_on(key))
				if key == "music":
					g._radio()
			else:
				_set_dev(key, not bool(_cfg().get_value("dev", key, key != "own_all")))
		"cycle":
			Sfx.tap()
			if key == "jump":  # too many to step through: open the list
				picking = true
				pick_page = 0
				panel.queue_redraw()
				return
			var opts: Dictionary = _c(h["opts"])
			var ids := opts.keys()
			var cur := ids.find(String(_cfg().get_value("dev", key, h["def"])))
			_set_dev(key, ids[(cur + 1) % ids.size()])
		"input":
			Sfx.tap()
			_type_coins()
		"pick":
			Sfx.tap()
			_set_dev("jump", key)
			picking = false
		"pick_more":
			Sfx.tap()
			pick_page += 1
			if pick_page * PICK_ROWS >= (_c("JUMPS") as Dictionary).size():
				pick_page = 0
		"pick_back":
			Sfx.tap()
			picking = false
	panel.queue_redraw()


## Dev: the confetti you have, typed in (the phone's number pad comes up); saved when you press done or
## tap away.
var coin_edit: LineEdit


func _type_coins() -> void:
	if coin_edit != null and is_instance_valid(coin_edit):
		return
	coin_edit = LineEdit.new()
	coin_edit.text = str(int(_cfg().get_value("total", "coins", 0)))
	coin_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	coin_edit.select_all_on_focus = true
	coin_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	coin_edit.placeholder_text = "0"
	coin_edit.add_theme_font_size_override("font_size", 44)
	coin_edit.size = Vector2(g.view.x * 0.6, 84)
	coin_edit.position = Vector2(g.view.x * 0.2, g._top() + 120.0)
	g.ui.add_child(coin_edit)
	coin_edit.grab_focus()
	coin_edit.text_submitted.connect(func(_t): _set_coins())
	coin_edit.focus_exited.connect(_set_coins)


func _set_coins() -> void:
	if coin_edit == null or not is_instance_valid(coin_edit):
		return
	var digits := ""
	for ch in coin_edit.text:
		if ch >= "0" and ch <= "9":
			digits += ch
	var e := coin_edit
	coin_edit = null
	e.queue_free()
	if digits == "":
		return
	var cfg := _cfg()
	cfg.set_value("total", "coins", clampi(int(digits.left(9)), 0, 999999999))
	cfg.save(_c("SAVE"))
	panel.queue_redraw()


func _game_on(key: String) -> bool:
	match key:
		"sound": return Game.sound_on
		"music": return Game.music_on
	return Game.vibration_on


func _cfg() -> ConfigFile:
	return g._load()


## Saved straight away and applied live where the page allows (drift.gd apply_dev); handling waits for
## the page to be drawn again.
func _set_dev(key: String, value: Variant, art_now := true) -> void:
	var cfg := _cfg()
	cfg.set_value("dev", key, value)
	cfg.save(_c("SAVE"))
	if garage:
		garage._saved()  # (what it remembers of the save, the car you drive among it, is out of date now)
	if key == "jump":
		rebuild = true
	else:
		g.apply_dev(key, value)
	if key == "car" and art_now:
		_redraw_stats()  # the stats belong to the car
	if (key == "car" or key == "own_all") and garage:
		garage.refresh()


## One of drift.gd's constants (read through its script, not the node).
func _c(name: String) -> Variant:
	return g.get_script().get_script_constant_map()[name]


# ---------------------------------------------------------------- the meet: where everything stands

func _build_meet() -> void:
	var t := MEET_TOP + low
	var b := meet_bot
	var sx := half.x - 62.0
	var y0 := t + 330.0  # the cars down each side
	var y1 := b - 440.0
	var side := func(k: int) -> float: return lerpf(y0, y1, k / 3.0)
	# (the garage's own cars take spots 1, 2, 5, 8, 0, 3, 4 and 10: garage.gd SPOTS)
	var spots := [
		[-sx, side.call(0), 0.3, {"hood": true}], [-146, t + 206, 1.42, {}], [146, t + 206, 1.74, {}], [sx, side.call(0), PI - 0.32, {"hood": true}],
		[-sx, side.call(1), 0.22, {"lights": true}], [sx, side.call(1), PI - 0.2, {"doors": true}],
		[sx, side.call(2), 0.16, {"boot": true}], [-sx, side.call(3), -0.3, {"hood": true}], [-sx, side.call(2), 0.08, {"lights": true}],
		[sx, side.call(3), PI + 0.3, {"hood": true}], [-92, b - 326, -1.42, {}], [92, b - 326, -1.74, {"hood": true}],
	]
	for sp in spots:
		cars.append({"p": frame * Vector2(sp[0], sp[1]), "ang": sp[2] + frame.get_rotation(), "at": Vector2(sp[0], sp[1]), "lies": sp[2], "opts": sp[3]})
	lights.append_array([pad - lobe_at, pad, pad + lobe_at])
	lamps = [Vector2(-sx - 22.0, t + 232.0), Vector2(sx + 22.0, t + 232.0), Vector2(-sx - 22.0, b - 388.0), Vector2(sx + 22.0, b - 388.0)]
	lights.append_array(lamps)
	van_at = Vector2(-sx + 28.0, b - 318.0)
	tent_at = Vector2(sx - 22.0, b - 322.0)
	# the crowd: all round the loops, round the popped hoods, by the van and the tent, on chairs, behind the tripod
	var quiet := [Rect2(-190, t + 252.0, 380, 52), Rect2(-330, b - 276.0, 660, 62), Rect2(-62, MEET_TOP - 60.0, 124, low + 330.0)]  # (the writing, and the way out)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var kinds := ["phone", "cap", "hands", "phone", "hood", "hands", "cap", "phone", "kid", "hands"]
	var n := int(34.0 + lobe_at.length() * 0.1)
	for i in n:
		# along a track round both loops: its straight sides, then its round ends
		var r := lobe + 62.0 + rng.randf_range(0.0, 20.0)
		var d := lobe_at.length()
		var at := (i + rng.randf_range(-0.25, 0.25)) / n * (4.0 * d + TAU * r)
		var q := Vector2.ZERO
		if at < 2.0 * d:
			q = Vector2(at - d, -r)
		elif at < 2.0 * d + PI * r:
			q = Vector2(d, 0) + Vector2.from_angle(-PI * 0.5 + (at - 2.0 * d) / r) * r
		elif at < 4.0 * d + PI * r:
			q = Vector2(d - (at - 2.0 * d - PI * r), r)
		else:
			q = Vector2(-d, 0) + Vector2.from_angle(PI * 0.5 + (at - 4.0 * d - PI * r) / r) * r
		_person(pad + q.rotated(lobe_at.angle()), kinds[i % kinds.size()], rng)
	for c in cars:  # two or three people round each popped hood, looking in
		var o: Dictionary = c["opts"]
		if not (o.get("hood", false) or o.get("doors", false) or o.get("boot", false)):
			continue
		var front: Vector2 = c["at"] + Vector2.from_angle(c["lies"]) * (54.0 if not o.get("boot", false) else -54.0)
		for j in 2 + int(o.get("hood", false)):
			_person(front + Vector2(rng.randf_range(-13, 13), rng.randf_range(-15, 15)), kinds[(j * 3 + int(absf(c["at"].y))) % kinds.size()], rng)
	for p in [van_at + Vector2(22, -44), van_at + Vector2(42, -38), van_at + Vector2(4, -50), tent_at + Vector2(-46, 6), tent_at + Vector2(-54, -16), tent_at + Vector2(-38, 28)]:
		_person(p, "hands", rng)
	var sit: float = lerpf(side.call(1), side.call(2), 0.5)
	_person(Vector2(sx - 14.0, sit), "chair", rng)
	_person(Vector2(sx + 16.0, sit - 5.0), "chair", rng)
	_person(Vector2(-sx + 30.0, sit + 8.0), "cheer", rng)  # by the speakers
	_person(Vector2(-sx + 48.0, sit - 14.0), "drink", rng)
	_person(_tripod() + Vector2(14.0, -6.0), "camera", rng)
	_person(Vector2(84, t + 112.0), "torch", rng)  # the marshal at the way out
	_person(Vector2(-lobe - 100.0, pad.y + lobe_at.y + lobe * 0.6), "dog", rng)  # someone brought the dog
	people = people.filter(func(x: Dictionary) -> bool:
		for q: Rect2 in quiet:
			if q.has_point(x["at"]):
				return false
		return true)
	people.sort_custom(func(x, y): return x["at"].y < y["at"].y)  # back to front


func _tripod() -> Vector2:
	return Vector2(lobe + 92.0, pad.y - lobe_at.y - lobe * 0.8)


const DOODLE := Color(0.2, 0.2, 0.25, 0.85)
## The kinds of people at the meet, as doodles: chosen by what they're doing, with a few just there.
const DOODLE_KINDS := ["stick", "blob", "cap", "hoodie", "stick", "hips", "cheer", "drink", "blob", "stick"]


func _person(p: Vector2, kind: String, rng: RandomNumberGenerator) -> void:
	var a := (pad - p).angle() + frame.get_rotation()
	var look := kind
	if kind in ["hands", "hood"]:
		look = DOODLE_KINDS[rng.randi() % DOODLE_KINDS.size()]
	people.append({"p": frame * p, "at": p, "ang": a, "look": a, "kind": kind, "len": 0.0, "rate": rng.randf_range(2.0, 4.5),
		"segs": _segments(_doodle(look, rng))})


## A doodle's lines as pairs of points, so the whole crowd draws in one batch.
static func _segments(lines: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for l in lines:
		var pts: PackedVector2Array = l
		for i in pts.size() - 1:
			out.append(pts[i])
			out.append(pts[i + 1])
	return out


## One careless pencil person, feet at (0, 0), about 19 tall, facing right (+x). Each line wobbles and
## overshoots a little; nothing is quite closed.
static func _doodle(kind: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var k := 0.72 if kind == "kid" else rng.randf_range(0.9, 1.08)
	var j := func(pts: Array) -> PackedVector2Array:  # the hand's wobble
		var o := PackedVector2Array()
		for v in pts:
			o.append((v + Vector2(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.45, 0.45))) * k)
		return o
	var head := func(c: Vector2, r: float) -> PackedVector2Array:  # a quick loop, a little more than round
		var pts: Array = []
		var a0 := rng.randf() * TAU
		for i in 11:
			var t := a0 + TAU * 1.12 * i / 10.0
			pts.append(c + Vector2(cos(t) * r * (1.0 + 0.08 * i / 10.0), sin(t) * r * 1.08))
		return j.call(pts)
	var hip := Vector2(rng.randf_range(-0.4, 0.4), -7.5)
	var neck := Vector2(rng.randf_range(-0.3, 0.6), -14.0)
	var crown := neck + Vector2(0.4, -3.0)
	match kind:
		"blob":  # a round sack of a body, little legs
			var body: Array = []
			for i in 12:
				var t := TAU * 1.05 * i / 11.0 + 0.3
				body.append(Vector2(cos(t) * 3.8, -10.5 + sin(t) * 4.2))
			out.append(j.call(body))
			out.append(j.call([Vector2(-1.5, -6.5), Vector2(-1.8, 0.2)]))
			out.append(j.call([Vector2(1.5, -6.5), Vector2(1.9, 0.2)]))
			out.append(head.call(Vector2(0.3, -17.2), 2.6))
			return out
		"hoodie":  # a pointed hood, a boxy body, hands in the front pocket
			out.append(j.call([Vector2(-3.4, -7.2), Vector2(-3.6, -13.2), Vector2(-1.2, -18.6), Vector2(1.8, -18.2), Vector2(3.6, -13.0), Vector2(3.3, -7.0), Vector2(-3.2, -7.2)]))
			out.append(head.call(Vector2(0.6, -15.4), 1.8))
			out.append(j.call([Vector2(-1.8, -9.8), Vector2(1.9, -9.9)]))
			out.append(j.call([Vector2(-1.3, -7.2), Vector2(-1.6, 0.2)]))
			out.append(j.call([Vector2(1.3, -7.2), Vector2(1.7, 0.2)]))
			return out
		"chair":  # sitting back in a camping chair, legs stuck out
			out.append(j.call([Vector2(-4.5, -4.5), Vector2(-4.0, -12.0)]))
			out.append(j.call([Vector2(-4.6, -5.0), Vector2(3.5, -4.6), Vector2(4.2, 0.2)]))
			out.append(j.call([Vector2(-4.0, -4.6), Vector2(-4.6, 0.2)]))
			out.append(j.call([Vector2(-1.5, -5.2), Vector2(-2.2, -11.6)]))
			out.append(j.call([Vector2(-1.4, -5.0), Vector2(4.6, -4.2), Vector2(5.6, -0.4)]))
			out.append(j.call([Vector2(-2.0, -10.4), Vector2(1.6, -7.2)]))
			out.append(head.call(Vector2(-2.2, -14.2), 2.4))
			return out
		"dog":  # someone brought the dog
			out.append(j.call([Vector2(-4.0, -4.0), Vector2(2.6, -4.4), Vector2(3.6, -6.4), Vector2(5.4, -6.2), Vector2(5.0, -4.2), Vector2(3.4, -3.6)]))
			out.append(j.call([Vector2(-3.4, -4.0), Vector2(-3.6, 0.2)]))
			out.append(j.call([Vector2(-1.6, -4.0), Vector2(-1.4, 0.2)]))
			out.append(j.call([Vector2(1.4, -4.2), Vector2(1.2, 0.2)]))
			out.append(j.call([Vector2(2.6, -4.2), Vector2(2.9, 0.2)]))
			out.append(j.call([Vector2(-4.0, -4.0), Vector2(-5.6, -6.6)]))
			return out
	# the stick-figure family: body, arms by what they're doing, legs
	out.append(head.call(crown + Vector2(0, -1.2), 2.5))
	out.append(j.call([neck, hip]))
	match kind:
		"phone", "camera":  # one arm up, filming
			out.append(j.call([neck + Vector2(0, 1.2), neck + Vector2(4.2, -0.4), neck + Vector2(5.6, -3.2)]))
			var sz := 2.8 if kind == "camera" else 1.8
			out.append(j.call([neck + Vector2(5.0, -3.2), neck + Vector2(5.0 + sz, -3.4), neck + Vector2(5.0 + sz, -3.2 - sz * 1.5), neck + Vector2(5.0, -3.0 - sz * 1.5), neck + Vector2(5.0, -3.2)]))
			out.append(j.call([neck + Vector2(0, 1.2), neck + Vector2(-2.6, 4.8)]))
		"cheer":  # both arms up
			out.append(j.call([neck + Vector2(-3.6, -4.6), neck + Vector2(0, 1.0), neck + Vector2(3.8, -4.4)]))
		"hips":  # hands on hips
			out.append(j.call([neck + Vector2(0, 1.0), neck + Vector2(-3.2, 3.4), hip + Vector2(-0.4, -0.6)]))
			out.append(j.call([neck + Vector2(0, 1.0), neck + Vector2(3.2, 3.4), hip + Vector2(0.5, -0.6)]))
		"drink":  # holding a coffee
			out.append(j.call([neck + Vector2(0, 1.2), neck + Vector2(2.8, 4.0), neck + Vector2(4.0, 2.4)]))
			out.append(j.call([neck + Vector2(3.6, 2.6), neck + Vector2(3.8, 0.4), neck + Vector2(5.4, 0.4), neck + Vector2(5.2, 2.6)]))
			out.append(j.call([neck + Vector2(0, 1.2), neck + Vector2(-2.6, 5.2)]))
		"torch":  # the marshal, torch out
			out.append(j.call([neck + Vector2(0, 1.4), neck + Vector2(6.0, 2.0)]))
			out.append(j.call([neck + Vector2(6.0, 1.0), neck + Vector2(8.5, 1.4)]))
			for r in [-1.0, 0.0, 1.0]:
				out.append(j.call([neck + Vector2(9.5, 1.4), neck + Vector2(34.0, 1.4 + r * 6.0)]))
			out.append(j.call([neck + Vector2(0, 1.2), neck + Vector2(-2.6, 5.2)]))
		_:  # arms hanging, a little bent
			out.append(j.call([neck + Vector2(-2.8, 5.4), neck + Vector2(0, 1.0), neck + Vector2(2.9, 5.2)]))
	if kind == "cap":
		out.append(j.call([crown + Vector2(-2.4, -1.6), crown + Vector2(0.0, -3.2), crown + Vector2(2.4, -1.6), crown + Vector2(4.6, -1.3)]))
	var stride := rng.randf_range(1.0, 2.6)
	out.append(j.call([Vector2(-stride, 0.2), hip, Vector2(stride, 0.2)]))
	return out


# ---------------------------------------------------------------- drawing

func _draw_art(n: Node2D) -> void:
	_meet(n)
	# how to choose a car, with an arrow to the two nearest
	var y := MEET_TOP + low + 288.0
	_write(n, g.ui_font(), "tap a car to choose it", Vector2(0, y), 30, -0.012, 640)
	for e: float in [-1.0, 1.0]:
		var tip := Vector2(e * 148.0, y - 36.0)
		var from := Vector2(e * 170.0, y - 8.0)
		_stroke(n, [from, from.lerp(tip, 0.5) + Vector2(e * 6.0, 2.0), tip], 2.0, PENCIL, 645 + int(e))
		_stroke(n, [tip + Vector2(e * 12.0, 2.0), tip, tip + Vector2(e * 1.0, 13.0)], 2.0, PENCIL, 648 + int(e))


## The chosen car's name, and its stats as pencil bars in two columns, hatched in, on a sheet of paper taped to the ground.
func _stats(n: Node2D, font: Font) -> void:
	var cars_c: Dictionary = _c("CARS")
	var car_id := String(_cfg().get_value("dev", "car", Vehicles.STARTER))
	if not cars_c.has(car_id):
		car_id = Vehicles.STARTER
	var car: Dictionary = cars_c[car_id]
	var h: Dictionary = load("res://scripts/vehicles.gd").handling(car_id)
	var r := Rect2(stats_rect.position + Vector2(26.0, 14.0), stats_rect.size - Vector2(52.0, 34.0))
	var page := PackedVector2Array([r.position + Vector2(2, 3), Vector2(r.end.x - 1, r.position.y - 2), r.end + Vector2(2, -2), Vector2(r.position.x - 2, r.end.y + 2)])
	for k in 4:  # (its shadow, soft)
		n.draw_colored_polygon(Transform2D(0.0, Vector2(-3.0 - k * 1.5, 4.0 + k * 2.0)) * page, Color(0.1, 0.1, 0.16, 0.07))
	n.draw_colored_polygon(page, Color(0.982, 0.977, 0.96))
	for k in 5:  # faint ruled lines
		var ly := r.position.y + 26.0 + k * 28.0
		n.draw_line(Vector2(r.position.x + 6, ly), Vector2(r.end.x - 6, ly), Color(0.45, 0.6, 0.8, 0.16), 1.2, true)
	var rim: Array = Array(page)
	rim.append(page[0] + Vector2(0, -1))
	_stroke(n, rim, 1.5, SOFT, 58)
	for c: Array in [[r.position, -0.75], [Vector2(r.end.x, r.position.y), 0.75], [r.end, -0.75], [Vector2(r.position.x, r.end.y), 0.75]]:
		n.draw_colored_polygon(Transform2D(c[1], c[0]) * PackedVector2Array([Vector2(-27, -8), Vector2(27, -8), Vector2(27, 8), Vector2(-27, 8)]), Color(0.93, 0.87, 0.66, 0.82))
	var x0 := r.position.x + 26.0
	var top := r.position.y
	_write_left(n, font, String(car["name"]), Vector2(x0, top + 46.0), 40, -0.012, 60)
	var nw := font.get_string_size(String(car["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	_stroke(n, _wave(Vector2(x0, top + 57.0), Vector2(x0 + nw, top + 54.0), 2.0, 2.0), 1.8, RED, 59)
	var rows := [
		["top speed", float(h["SPEED"]) / 400.0],
		["pull", float(h["ACCEL"]) / 200.0],
		["grip", float(h["GRIP"]) / 10.0],
		["drift", float(h["FLOW_ANGLE"][1]) / 70.0],
	]
	for i in rows.size():
		var cx := x0 + (i % 2) * 318.0
		var ry := top + 98.0 + (i / 2) * 42.0
		_write_left(n, font, rows[i][0], Vector2(cx, ry), 23, 0.0, 61 + i)
		var lw := 112.0 if i % 2 == 0 else 64.0
		var b := Rect2(cx + lw, ry - 16.0, 284.0 - lw, 15.0)
		_stroke(n, [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y), b.position + Vector2(0, -1)], 1.6, PENCIL, 70 + i)
		var fill: float = clampf(rows[i][1], 0.0, 1.0) * b.size.x
		var k := 0.0
		while k < fill - 3.0:
			_stroke(n, [Vector2(b.position.x + k + 2.0, b.end.y - 1.5), Vector2(b.position.x + k + 9.0, b.position.y + 1.5)], 1.3, PENCIL, 80 + i * 40 + int(k))
			k += 4.5


## What is on the ground of the pit: the asphalt, its paint, old donut marks, chalk, puddles, shadows.
func _meet(n: Node2D) -> void:
	var a := pad - lobe_at
	var b := pad + lobe_at
	# the asphalt: solid over the whole screen, wearing away into the bare page past its edges, as if the brush had run dry
	var area := lot.grow(EDGE)
	area = area.grow_side(SIDE_TOP, area.position.y - FRONT)  # (to the kerb at the top, sharp: the way out runs on from it)
	var fn := FastNoiseLite.new()
	fn.seed = 4
	fn.frequency = 0.016
	fn.fractal_octaves = 4
	var solid := func(p: Vector2) -> float:
		var e := minf(minf(p.x - area.position.x, area.end.x - p.x), area.end.y - p.y)
		return smoothstep(0.0, EDGE * 0.95, e + fn.get_noise_2dv(p) * 26.0 * smoothstep(0.0, 40.0, e) * (1.0 - smoothstep(60.0, 110.0, e))) if e > 0.0 else 0.0
	Brush.tarmac(n, area, Color(0.79, 0.79, 0.8), 13.0, solid)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	_way_out(n, r)
	Brush.worn(n, lot.grow(-20.0), r, 1.0)
	var dry := PackedVector2Array()  # the last dry strokes of the brush, out past the edge
	for k in 700:
		var p := area.position + area.size * Vector2(r.randf(), r.randf())
		var e: float = solid.call(p)
		if e > 0.05 and e < 0.7:
			dry.append_array([p, p + Vector2(r.randf_range(16.0, 46.0), r.randf_range(-2.5, 2.5))])
	Brush.strokes(n, dry, 5.0, Color(0.5, 0.51, 0.55, 0.1))
	_paint_lines(n)
	_ground_bits(n, r)
	_donut(n, a + Vector2(-4, 4), lobe + 4.0, 7, 3, 1.0)
	_donut(n, b + Vector2(4, -3), lobe + 2.0, 6, 17, 0.85)
	_donut(n, pad + Vector2(-lobe - 66.0, 8), 34.0, 2, 29, 0.4)
	for e: float in [-1.0, 1.0]:  # a burnout strip: two straight black bars where someone sat and spun the tyres
		var o := Vector2(lobe + 104.0, pad.y + lobe_at.y * 0.5)
		Brush.line(n, PackedVector2Array([o + Vector2(e * 11.0, -62), o + Vector2(e * 11.0 + 1.0, 0), o + Vector2(e * 11.0, 62)]), 4.6, Color(RUBBER, 0.42))
	var jobs: Array = []
	for i in cars.size():
		var c: Dictionary = cars[i]
		if i not in Garage.SPOTS:
			Kit.shadow(jobs, Kit._obox(c["p"], Vector2.from_angle(c["ang"]), Vector2(37, 15)), 13.0)
	var yaw := frame.get_rotation()
	Kit.shadow(jobs, Kit._obox(frame * van_at, Vector2.from_angle(0.04 + yaw), Vector2(48, 19)), 30.0)
	Kit.shadow(jobs, Kit._obox(frame * tent_at, Vector2.from_angle(yaw), Vector2(32, 27)), 26.0)
	# the light comes from where it does in the drive, so the shadows are worked out in the world. Everyone has one, and
	# everything that stands: without it they float once the camera leans over
	var small: Array = []
	var cast := func(at: Vector2, wide: float, h: float, a0: float) -> void:
		var p := frame * at
		var s := Kit.SUN.normalized()
		var e := s.orthogonal() * wide
		small.append([PackedVector2Array([p - e, p - s * wide * 0.8, p + e, p + s * h + e * 0.6, p + s * (h + wide * 0.7), p + s * h - e * 0.6]), Color(0.14, 0.15, 0.22, a0)])
	for who: Dictionary in people:
		cast.call(who["at"], 2.6, 12.0, 0.2)
	for lp: Vector2 in lamps:
		cast.call(lp, 2.0, 84.0, 0.16)
	for e: float in [-1.0, 1.0]:
		cast.call(Vector2(e * 96.0, MEET_TOP + 18.0), 13.0, 14.0, 0.2)
		for k in 3:
			cast.call(Vector2(e * 66.0, MEET_TOP + low + 40.0 + k * 46.0), 4.5, 9.0, 0.2)
	cast.call(a, 13.0, 13.0, 0.2)
	cast.call(b, 6.0, 11.0, 0.2)
	cast.call(_tripod(), 3.0, 14.0, 0.18)
	n.draw_set_transform_matrix(unframe)
	Brush.shapes(n, small)
	g.street._paint(n, jobs)
	n.draw_set_transform_matrix(Transform2D.IDENTITY)


## The kerb along the top of the lot on one side (e: -1 left, 1 right) and on round the corner, up the side of the road
## as far as the asphalt runs: [the points (on the sheet), how much of it is there at each (it wears away at the ends)].
func _mouth(e: float) -> Array:
	var hw: float = 75.0
	var p0 := unframe * Vector2(e * hw, 0.0)
	var u := unframe.basis_xform(Vector2.UP)  # (up the road)
	var sc := (FRONT - p0.y) / u.y
	var corner := p0 + u * sc  # where the road's edge would meet the kerb
	var t := 110.0 if e < 0.0 else 100.0  # (how far round the corner is rounded)
	var a := corner + Vector2(e * t, 0.0)
	var b := corner + u * t
	var pts := PackedVector2Array()
	var f := PackedFloat32Array()
	var x := e * (half.x + EDGE)
	while (x - a.x) * e > 0.0:
		pts.append(Vector2(x, FRONT))
		f.append(1.0 - smoothstep(half.x - 30.0, half.x + 60.0, absf(x)))
		x -= e * 26.0
	for i in 17:
		pts.append(a.bezier_interpolate(a.lerp(corner, 0.56), b.lerp(corner, 0.56), b, i / 16.0))
		f.append(1.0)
	var s := sc + t + 16.0
	while s <= MOUTH_S:
		pts.append(p0 + u * s)
		f.append(1.0 - smoothstep(MOUTH_S - 170.0, MOUTH_S, s))
		s += 16.0
	return [pts, f]


## Which way is away from the asphalt at point i of a kerb from _mouth.
static func _out(pts: PackedVector2Array, i: int, e: float) -> Vector2:
	return (pts[mini(pts.size() - 1, i + 1)] - pts[maxi(0, i - 1)]).normalized().orthogonal() * -e


## A band beside a kerb from _mouth, from `from` to `to` out from it, in a colour that fades at the ends as the kerb does
## (`soft`: it fades to nothing at its far side too).
func _band(n: Node2D, m: Array, e: float, from: float, to: float, col: Color, tex: Texture2D, soft: bool, sd: int) -> void:
	var pts: PackedVector2Array = m[0]
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in pts.size():
		var o := _out(pts, i, e)
		var far := to + (_n(i, sd) * 9.0 + _n(i * 3, sd + 1) * 5.0 if soft else 0.0)
		for q: Vector2 in [pts[i] + o * from, pts[i] + o * far]:
			v.append(q)
			uv.append(q / 210.0)
		c.append(Color(col, col.a * float(m[1][i])))
		c.append(Color(col, col.a * float(m[1][i]) * (0.0 if soft else 1.0)))
		if i > 0:
			var k := i * 2
			idx.append_array([k - 2, k, k + 1, k - 2, k + 1, k - 1])
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, v, c, uv, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## The way out of the pit onto the road: the lot's asphalt runs on round two kerbed corners and up the road, wearing away into
## the road's paper as the brush runs dry; a pavement and a grass verge either side, and old tyre marks of everyone who left.
func _way_out(n: Node2D, r: RandomNumberGenerator) -> void:
	var ml: Array = _mouth(-1.0)
	var mr: Array = _mouth(1.0)
	var lp: PackedVector2Array = ml[0]
	var rp: PackedVector2Array = mr[0]
	# the asphalt between the two kerbs, from a little inside the lot (it lies over the lot's own, matching it) to where it ends
	var poly := PackedVector2Array()
	var fades := PackedFloat32Array()
	var first := func(m: Array) -> int:
		var i := 0
		while (m[0][i] as Vector2).y >= FRONT - 0.5 and i < (m[0] as PackedVector2Array).size() - 1 and (m[0][i + 1] as Vector2).y >= FRONT - 0.5:
			i += 1
		return i
	var il: int = first.call(ml)
	var ir: int = first.call(mr)
	poly.append(lp[il] + Vector2(0, 14))
	fades.append(1.0)
	for i in range(il, lp.size()):
		poly.append(lp[i] + _out(lp, i, -1.0) * -1.5)
		fades.append(float(ml[1][i]))
	for i in range(rp.size() - 1, ir - 1, -1):
		poly.append(rp[i] + _out(rp, i, 1.0) * -1.5)
		fades.append(float(mr[1][i]))
	poly.append(rp[ir] + Vector2(0, 14))
	fades.append(1.0)
	var tri := Geometry2D.triangulate_polygon(poly)
	var cols := PackedColorArray()
	var uv := PackedVector2Array()
	for i in poly.size():
		cols.append(Color(0.79, 0.79, 0.8, fades[i]))
		uv.append(poly[i] / 340.0)
	if not tri.is_empty():
		RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), tri, poly, cols, uv, PackedInt32Array(), PackedFloat32Array(), Brush.TARMAC.get_rid())
	# where it wears away: the last strokes of the dry brush, along the road
	var u := unframe.basis_xform(Vector2.UP)
	var dry := PackedVector2Array()
	for k in 150:
		var s := r.randf_range(MOUTH_S - 190.0, MOUTH_S + 20.0)
		var p := unframe * Vector2(r.randf_range(-68.0, 68.0), -s)
		var a := 1.0 - smoothstep(MOUTH_S - 200.0, MOUTH_S + 20.0, s)
		if r.randf() < a + 0.25:
			dry.append_array([p, p + u * r.randf_range(18.0, 52.0) + u.orthogonal() * r.randf_range(-1.5, 1.5)])
	Brush.strokes(n, dry, 6.0, Color(0.52, 0.53, 0.57, 0.13))
	Brush.worn(n, Rect2(-120.0, FRONT - 140.0, 220.0, 130.0), r, 0.5)
	# tyre marks: everyone who left in a hurry, from the gate round onto the road, fading as the rubber did
	for k in 5:
		var x0 := r.randf_range(-40.0, 40.0)
		var w := Vector2(r.randf_range(-36.0, 36.0), 0.0)
		var p0 := Vector2(x0, MEET_TOP + 120.0)
		var p3 := unframe * (Vector2(w.x, -MOUTH_S + r.randf_range(0.0, 80.0)))
		var c1 := Vector2(x0 + r.randf_range(-20.0, 20.0), FRONT - 40.0)
		var c2 := p3 - u * r.randf_range(120.0, 200.0)
		for e: float in [-1.0, 1.0]:
			var line := PackedVector2Array()
			var fd := PackedFloat32Array()
			for i in 25:
				var t := i / 24.0
				var q := p0.bezier_interpolate(c1, c2, p3, t)
				var d := p0.bezier_derivative(c1, c2, p3, t).normalized().orthogonal()
				line.append(q + d * e * 8.5)
				fd.append(smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.5, 1.0, t)))
			Brush.line(n, line, 2.6, Color(RUBBER, 0.2 if k < 3 else 0.12), fd)
	for e: float in [-1.0, 1.0]:  # grass down the sides, beyond the fence, under the trees
		var side := PackedVector2Array()
		var sf := PackedFloat32Array()
		var y := FRONT
		while y < lot.end.y + EDGE:
			side.append(Vector2(e * (half.x + 22.0), y))
			sf.append(smoothstep(FRONT - 10.0, FRONT + 30.0, y) * (1.0 - smoothstep(lot.end.y + 20.0, lot.end.y + EDGE, y)))
			y += 24.0
		_band(n, [side, sf], -e, 0.0, 74.0, Color(0.6, 0.74, 0.44, 0.75), Brush.WASH, true, 150 + int(e))
	for m: Array in [ml, mr]:
		var e := -1.0 if m == ml else 1.0
		var pts: PackedVector2Array = m[0]
		_band(n, m, e, 26.0, 70.0, Color(0.6, 0.74, 0.44, 0.75), Brush.WASH, true, 120 + int(e))  # the grass verge
		_band(n, m, e, 7.0, 26.0, Color(0.9, 0.88, 0.83, 0.95), Brush.WASH, false, 130 + int(e))  # the pavement
		_band(n, m, e, 0.0, 7.0, Color(0.82, 0.81, 0.8, 1.0), Brush.WASH, false, 140 + int(e))  # the kerb stones
		var f: PackedFloat32Array = m[1]
		var near := PackedVector2Array()
		var kerb := PackedVector2Array()
		var back := PackedVector2Array()
		var ticks := PackedVector2Array()
		var tufts := PackedVector2Array()
		for i in pts.size():
			var o := _out(pts, i, e)
			near.append(pts[i])
			kerb.append(pts[i] + o * 7.0)
			back.append(pts[i] + o * 26.0)
			if f[i] > 0.4 and i % 2 == 0:  # the slabs' joints
				ticks.append_array([pts[i] + o * 8.5, pts[i] + o * 24.5])
			if f[i] > 0.3:
				for k in 3:
					var q := pts[i] + o * r.randf_range(30.0, 64.0) + o.orthogonal() * r.randf_range(-8.0, 8.0)
					var h := Vector2.from_angle(r.randf_range(-PI * 0.75, -PI * 0.25)) * r.randf_range(3.0, 6.0)
					tufts.append_array([q, q + h, q, q + h.rotated(0.5) * 0.8])
		Brush.line(n, near, 2.6, Color(PENCIL, 0.85), f)
		Brush.line(n, kerb, 1.4, Color(PENCIL, 0.55), f)
		Brush.line(n, back, 1.2, Color(PENCIL, 0.35), f)
		Brush.strokes(n, ticks, 1.1, Color(PENCIL, 0.28))
		Brush.strokes(n, tufts, 1.2, Color(0.3, 0.44, 0.26, 0.5))
		for k in 10:  # a few flowers in the grass
			var i := r.randi_range(0, pts.size() - 1)
			if f[i] > 0.5:
				Brush.disc(n, pts[i] + _out(pts, i, e) * r.randf_range(34.0, 60.0), 2.2, [Color(0.96, 0.84, 0.4), Color(0.95, 0.95, 0.92), Color(0.9, 0.55, 0.62)][k % 3])
	# the gate: a give-way line across it
	var gw := PackedVector2Array()
	var x := -64.0
	while x < 60.0:
		gw.append_array([Vector2(x, FRONT + 14.0), Vector2(x + 13.0, FRONT + 14.5)])
		x += 21.0
	Brush.strokes(n, gw, 3.6, Color(0.99, 0.985, 0.97, 0.75))


## White paint on the asphalt: a bay round everyone who is parked, the arrows to the way out, the gate's lines.
func _paint_lines(n: Node2D) -> void:
	var segs := PackedVector2Array()
	for c: Dictionary in cars:
		var u := Vector2.from_angle(c["lies"])
		for e: float in [-1.0, 1.0]:
			var o: Vector2 = c["at"] + u.orthogonal() * e * 25.0
			segs.append_array([o - u * 45.0, o + u * 40.0])
	var t := MEET_TOP + low
	for y: float in [t + 236.0, t + 146.0]:  # the way out, straight up
		segs.append_array([Vector2(0, y), Vector2(0, y - 46), Vector2(-13, y - 30), Vector2(0, y - 50), Vector2(13, y - 30), Vector2(0, y - 50)])
	for e: float in [-1.0, 1.0]:
		var x := e * 66.0
		segs.append_array([Vector2(x, FRONT + 6.0), Vector2(x, t + 150.0)])
		for k in 4:  # hatched beside it: nobody parks here
			var y := t + 64.0 + k * 22.0
			segs.append_array([Vector2(x, y), Vector2(x + e * 24.0, y + 18.0)])
	Brush.strokes(n, segs, 3.0, Color(0.99, 0.985, 0.97, 0.75))


## Small things on the ground: drains, a puddle, chalk by the youngest at the meet, leaves.
func _ground_bits(n: Node2D, r: RandomNumberGenerator) -> void:
	for p: Vector2 in [Vector2(-lobe - 84.0, pad.y - lobe_at.y - lobe * 0.2), Vector2(lobe + 78.0, pad.y + lobe_at.y + lobe + 18.0)]:
		Brush.disc(n, p, 15.0, Color(0.42, 0.43, 0.48, 0.8))
		Brush.ring(n, p, 15.0, 2.2, Color(PENCIL, 0.7))
		Brush.ring(n, p, 11.0, 1.2, Color(PENCIL, 0.5))
		for k in 5:
			n.draw_line(p + Vector2(-7, -6 + k * 3), p + Vector2(7, -6 + k * 3), Color(PENCIL, 0.55), 1.1, true)
	var pool := PackedVector2Array()  # last night's rain
	var pc := Vector2(-lobe - 70.0, pad.y + lobe_at.y * 0.45)
	for k in 22:
		var a := k * TAU / 22.0
		pool.append(pc + Vector2(cos(a) * 34.0, sin(a) * 19.0) * (1.0 + 0.16 * sin(a * 3.0 + 1.0) + 0.08 * cos(a * 5.0)))
	Brush.wash(n, pool, Color(0.5, 0.66, 0.84, 0.34))
	_stroke(n, [pc + Vector2(-18, -5), pc + Vector2(-2, -8), pc + Vector2(12, -7)], 1.8, Color(1, 1, 1, 0.7), 3010)
	_stroke(n, [pc + Vector2(-4, 6), pc + Vector2(10, 5)], 1.5, Color(1, 0.93, 0.7, 0.8), 3011)
	var chalk := PackedVector2Array()  # hopscotch, and a little chalk car
	var hp := Transform2D(0.16, Vector2(lobe + 66.0, pad.y - 18.0))
	for k in 5:
		for e: float in ([0.0] if k % 2 == 0 else [-8.0, 8.0]):
			Brush.edges(hp * PackedVector2Array([Vector2(e - 8, -k * 16), Vector2(e + 8, -k * 16), Vector2(e + 8, -k * 16 - 16), Vector2(e - 8, -k * 16 - 16)]), chalk)
	Brush.strokes(n, chalk, 1.7, Color(0.97, 0.8, 0.86, 0.85))
	var cc := Vector2(-lobe - 74.0, pad.y - lobe_at.y * 0.55)
	var blue := Color(0.72, 0.9, 1.0, 0.9)
	_stroke(n, [cc + Vector2(-20, 0), cc + Vector2(-19, -8), cc + Vector2(-9, -9), cc + Vector2(-4, -16), cc + Vector2(8, -16), cc + Vector2(13, -8), cc + Vector2(21, -6), cc + Vector2(21, 0), cc + Vector2(-20, 0)], 1.8, blue, 3020)
	for e: float in [-10.0, 11.0]:
		_stroke(n, _circle(cc + Vector2(e, 1), 4.5, 1.1, 0.3), 1.8, blue, 3021)
	for k in 60:  # leaves blown in from the trees, mostly along the sides
		var e := 1.0 if r.randf() < 0.5 else -1.0
		var p := Vector2(e * (half.x + 20.0 - absf(r.randfn(0.0, 46.0))), r.randf_range(lot.position.y + 180.0, lot.end.y - 240.0))
		var u := Vector2.from_angle(r.randf() * TAU) * r.randf_range(2.4, 4.0)
		n.draw_colored_polygon(PackedVector2Array([p - u, p + u.orthogonal() * 0.5, p + u, p - u.orthogonal() * 0.5]), [Color(0.86, 0.6, 0.24, 0.85), Color(0.76, 0.42, 0.26, 0.85), Color(0.56, 0.66, 0.34, 0.85)][r.randi() % 3])


## What stands at the pit, in ink at its real height (ink.gd), so it stands up when the camera leans over for a run:
## the meet's own cars, the gate, the trees and fence round it, the van, the tent, the music, the lamps and bulbs.
func _stand_meet() -> Node2D:
	var node := Node2D.new()
	node.set_meta("flat", true)  # (its mesh brings its own material)
	g.world.add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ink := Ink.new(g.depth, {}, RandomNumberGenerator.new())
	ink.level_at(0.0)
	var yaw := frame.get_rotation()
	var right := frame.x
	var t := MEET_TOP + low
	var sx := half.x - 62.0
	var all: Array = []  # [how far down the sheet, how to draw it]: the furthest away first, so that what is nearer stands in front
	# (what it is for the car that runs into it, roadside.gd: the ground it takes, its height, and whether it is solid)
	var stand := func(y: float, fn: Callable, foot := PackedVector2Array(), h := 0.0, solid := false) -> void: all.append([y, fn, foot, h, solid])
	var ob := func(p: Vector2, ang: float, hx: float, hy: float) -> PackedVector2Array: return Ink._ob(frame * p, Vector2.from_angle(ang + yaw), hx, hy)
	var thin := func(a: Vector2, b: Vector2, wide: float) -> PackedVector2Array: return Ink._ob(frame * ((a + b) * 0.5), (frame * b - frame * a).normalized(), a.distance_to(b) * 0.5, wide)
	var trees: Array = []  # round the lot: a planted row that has grown up as trees do
	# (each its own shape and green, its own size: some old and spreading, some young, one gone and replaced, a poplar or two)
	var greens := [Color(0.42, 0.64, 0.34), Color(0.34, 0.56, 0.36), Color(0.5, 0.68, 0.32), Color(0.4, 0.62, 0.46), Color(0.3, 0.52, 0.34)]
	var plant := func(p: Vector2, rad: float, kind: int) -> void:
		var look: Array = [[12, 0], [12, 1], [13, 0], [13, 3], [12, 0], [13, 3]][rng.randi() % 6]
		if kind == 1:
			look = [13, 1]  # a poplar
		var leaf: Color = greens[rng.randi() % greens.size()]
		leaf = leaf.lightened(rng.randf_range(0.0, 0.1)) if rng.randf() < 0.5 else leaf.darkened(rng.randf_range(0.0, 0.12))
		Kit.prop(trees, p, rad * 4.4, look[0], look[1], leaf)  # (as tall as trees are beside cars)
	var row := func(a: Vector2, b: Vector2, out: Vector2) -> void:
		var l := a.distance_to(b)
		var d := rng.randf_range(0.0, 30.0)
		while d < l:
			var p := a.lerp(b, d / l) + out * rng.randf_range(-10.0, 14.0)
			var big := rng.randf()
			if big < 0.12:
				plant.call(p, rng.randf_range(9.0, 11.0), 0)  # a young one
				d += rng.randf_range(40.0, 52.0)
			elif big < 0.22:
				plant.call(p, rng.randf_range(12.0, 14.0), 1)
				plant.call(p + (b - a).normalized() * 24.0 + out * 6.0, rng.randf_range(11.0, 13.0), 1)
				d += rng.randf_range(70.0, 84.0)
			else:
				plant.call(p, rng.randf_range(13.5, 19.0) * (1.15 if big > 0.92 else 1.0), 0)
				d += rng.randf_range(56.0, 92.0)
			if rng.randf() < 0.3:  # a bush grown up against the fence
				var q := a.lerp(b, minf(d - 20.0, l) / l) - out * rng.randf_range(14.0, 22.0)
				plant.call(q, rng.randf_range(5.5, 7.5), 0)
	for e: float in [-1.0, 1.0]:  # down the sides, on the grass beyond the fence
		row.call(Vector2(e * (half.x + 52.0), FRONT + 40.0), Vector2(e * (half.x + 52.0), lot.end.y + 60.0), Vector2(e, 0.0))
		var fx := e * (half.x + 16.0)
		var fy := lot.position.y - 30.0
		while fy < lot.end.y + 50.0:
			var a := Vector2(fx, fy)
			var b := Vector2(fx, minf(fy + 80.0, lot.end.y + 50.0))
			for c: Array in Kit.cut(a, b, 40.0):
				stand.call(c[0].y, func(q: Ink) -> void: q.fence(frame * c[0], frame * c[1], 20.0, 40.0, 2), thin.call(c[0], c[1], 1.5), 20.0)
			fy += 80.0
	row.call(Vector2(-half.x, lot.end.y + 54.0), Vector2(half.x, lot.end.y + 54.0), Vector2.DOWN)  # along the bottom
	for e: float in [-1.0, 1.0]:  # either side of the way out: a hedge along the top of the lot, trees on the verge up the road
		var m: Array = _mouth(e)
		var pts: PackedVector2Array = m[0]
		var f: PackedFloat32Array = m[1]
		var run := PackedVector2Array()
		for i in pts.size():
			var o := _out(pts, i, e)
			if f[i] > 0.5 and absf(o.y) > 0.95 and absf(pts[i].x) > 150.0:
				run.append(pts[i] + o * 48.0)
			elif f[i] > 0.35 and absf(o.y) < 0.7 and i % 5 == 2:  # street trees up the road, smaller, all alike
				plant.call(pts[i] + o * rng.randf_range(42.0, 54.0) + o.orthogonal() * rng.randf_range(-10.0, 10.0), rng.randf_range(10.5, 14.0), 0)
		for i in run.size() - 1:
			var a := run[i]
			var b := run[i + 1]
			stand.call(a.y, func(q: Ink) -> void: q.hedge(frame * a, frame * b, 13.0, 9.0, Color(0.4, 0.6, 0.36)), thin.call(a, b, 6.5), 9.0)
	for jb: Array in trees:
		if String(jb[0]).ends_with("prop"):
			all.append([(jb[1] as Vector2).y, ["prop", frame * (jb[1] as Vector2), jb[2], jb[3], jb[4], jb[5], "level"]])
	var tyres := func(p: Vector2, rad: float, h: float) -> void:  # (one by one: hit, they all go their own ways)
		var many := maxi(2, roundi(h / 9.5))
		for k in many:
			var lo := h * k / many
			stand.call(p.y + k * 0.01, func(q: Ink) -> void: q.tyre(frame * p, rad, lo, lo + h / many), ob.call(p, 0.0, rad, rad), lo + h / many)
	var cone := func(p: Vector2, rad: float, h: float) -> void: stand.call(p.y, func(q: Ink) -> void: q.round_cone(frame * p, rad, h), ob.call(p, 0.0, rad, rad), h)
	var crate := func(p: Vector2, ang: float, hx: float, hy: float, h0: float, h1: float, tint: Color, roof: Color, w: float) -> void:
		stand.call(p.y + h0 * 0.1, func(q: Ink) -> void: q.small_box(ob.call(p, ang, hx, hy), h0, h1, Ink.PLAIN, tint, roof, w), ob.call(p, ang, hx, hy), h1)
	# the gate: tyres either side, cones leading out
	for e: float in [-1.0, 1.0]:
		tyres.call(Vector2(e * 96.0, MEET_TOP + 18.0), 13.0, 30.0)
		for k in 3:
			cone.call(Vector2(e * 66.0, t + 40.0 + k * 46.0), 5.0, 12.0)
	tyres.call(pad - lobe_at, 14.0, 38.0)  # one in each loop, the way drifters circle one
	cone.call(pad + lobe_at, 6.5, 16.0)
	for i in cars.size():
		if i not in Garage.SPOTS:  # (the garage's cars park there: garage.gd)
			stand.call((cars[i]["at"] as Vector2).y, func(q: Ink) -> void: q.show_car(cars[i]["p"], cars[i]["ang"], CAR_TINTS[i % CAR_TINTS.size()], cars[i]["opts"]), Ink._ob(cars[i]["p"], Vector2.from_angle(cars[i]["ang"]), 36.0, 14.0), 14.0, true)
	# between the cars down each side
	var gap := func(a: int, b: int) -> float: return lerpf((cars[a]["at"] as Vector2).y, (cars[b]["at"] as Vector2).y, 0.5)
	var metal := Color(0.86, 0.36, 0.3)
	var y0: float = gap.call(0, 4)
	tyres.call(Vector2(-sx - 22.0, y0 - 8.0), 11.0, 30.0)
	tyres.call(Vector2(-sx + 4.0, y0 + 8.0), 11.0, 15.0)
	crate.call(Vector2(-sx + 34.0, y0 + 2.0), 0.3, 11.0, 6.0, 0.0, 10.0, metal, metal.lightened(0.15), 1.2)  # a toolbox
	var y1: float = gap.call(4, 8)
	for k in 2:  # the music: two big speakers and a little one on top
		crate.call(Vector2(-sx - 18.0 + k * 27.0, y1), 0.1, 11.0, 9.0, 0.0, 30.0, Color(0.34, 0.35, 0.42), Color(0.42, 0.43, 0.5), 1.5)
	crate.call(Vector2(-sx - 4.0, y1), -0.1, 12.0, 6.0, 30.0, 39.0, Color(0.94, 0.72, 0.3), Color(0.96, 0.8, 0.44), 1.2)
	var y2: float = gap.call(3, 5)
	var wood := Color(0.8, 0.62, 0.4)
	crate.call(Vector2(sx + 16.0, y2 - 6.0), 0.2, 13.0, 10.0, 0.0, 14.0, wood, wood.lightened(0.18), 1.3)  # crates
	crate.call(Vector2(sx - 14.0, y2 + 6.0), -0.15, 10.0, 9.0, 0.0, 10.0, wood, wood.lightened(0.18), 1.3)
	crate.call(Vector2(sx + 14.0, y2 - 6.0), 0.5, 8.0, 7.0, 14.0, 24.0, Color(0.5, 0.68, 0.86), Color(0.6, 0.76, 0.9), 1.2)
	crate.call(Vector2(sx + 2.0, gap.call(5, 6) + 16.0), 0.0, 8.0, 5.5, 0.0, 9.0, Color(0.4, 0.62, 0.84), Color(0.95, 0.95, 0.92), 1.3)  # the cooler, by the chairs
	stand.call(van_at.y, func(q: Ink) -> void: q.van(frame * van_at, 0.04 + yaw), ob.call(van_at, 0.04, 48.0, 22.0), 30.0, true)
	stand.call(tent_at.y, func(pen: Ink) -> void:  # the tent with the parts for sale
		var foot: PackedVector2Array = ob.call(tent_at, 0.0, 32.0, 27.0)
		pen.small_box(ob.call(tent_at + Vector2(-30.0, 0.0), 0.0, 7.0, 24.0), 0.0, 12.0, Ink.PLAIN, Color(0.95, 0.93, 0.87), Color(0.97, 0.95, 0.9), 1.2)
		for q: Vector2 in foot:
			pen.upright(q, 0.0, 34.0, 1.4, pen.across)
		pen.pitched(foot, 34.0, 20.0, Color(0.9, 0.42, 0.36), 0.0, Color(0.97, 0.96, 0.92), 1.8, Ink.PLAIN), ob.call(tent_at, 0.0, 32.0, 27.0), 50.0, true)
	for lp: Vector2 in lamps:
		stand.call(lp.y, func(q: Ink) -> void: q.lamp(frame * lp, right * -signf(lp.x), 96.0), ob.call(lp, 0.0, 4.0, 4.0), 96.0)
	var tp := _tripod()
	stand.call(tp.y, func(pen: Ink) -> void:
		for k in 3:
			pen.line(frame * (tp + Vector2.from_angle(0.6 + k * 2.1) * 9.0), frame * tp, 0.0, 14.0, 1.0)
		pen.small_box(ob.call(tp, 0.0, 3.4, 2.6), 14.0, 18.0, Ink.PLAIN, Color(0.3, 0.3, 0.36), Color(0.4, 0.4, 0.46), 1.1), ob.call(tp, 0.0, 6.0, 6.0), 18.0)
	stand.call((unframe * Vector2(0.0, -GATE_S)).y, func(q: Ink) -> void: _gate(q))
	all.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var tw := {"node": node}
	var hung: Array = []  # (the two posts the bulbs hang from)
	for e: Array in all:
		var from := ink.v.size()
		var sd := rng.randi()
		ink.r.seed = sd
		var jb: Array = e[1] if e[1] is Array else ["stand", e[2], e[3], e[1], "level"]
		Roadside.draw_one(ink, jb)
		if e[1] is Array:
			g.roadside.add(PackedVector2Array(), 0.0, 0.0, jb, tw, from, ink.v.size(), sd)
		elif not (e[2] as PackedVector2Array).is_empty():
			var more := {"solid": e[4]}
			if float(e[3]) == 96.0 and float(e[0]) == lamps[2].y:
				more["also"] = []
				more["then"] = _bulbs_down
				hung.append(more)
			g.roadside.add(e[2], e[3], 0.0, jb, tw, from, ink.v.size(), sd, more)
	for e: float in [-1.0, 1.0]:  # (the gate's two towers)
		g.roadside.add(Ink._ob(Vector2(e * GATE_W, -GATE_S), Vector2.RIGHT, 13.0, 13.0), 200.0, 0.0)
	ink.r.seed = 5
	ink.level_at(0.0)
	var from := ink.v.size()
	# a string of bulbs from lamp to lamp, above the cars at the bottom
	var l0: Vector2 = lamps[2]
	var l1: Vector2 = lamps[3]
	bulbs.clear()
	var last := l0
	var lh := 92.0
	for k in range(1, 25):
		var f := k / 24.0
		var p := l0.lerp(l1, f) + Vector2(0, sin(f * PI) * 16.0)
		var h := 92.0 - sin(f * PI) * 30.0
		ink.line(frame * last, frame * p, lh, h, 0.9)
		if k % 2 == 1:
			bulbs.append(p)
			ink.disc(frame * p, 2.8, h - 1.5, [Color(1.0, 0.85, 0.4), Color(0.96, 0.5, 0.4), Color(0.55, 0.78, 0.95)][(k / 2) % 3])
		last = p
		lh = h
	for m: Dictionary in hung:
		(m["also"] as Array).append([from, ink.v.size()])
	ink.build(node, g.towers.mat)
	tw["ready"] = true
	return node


func _bulbs_down() -> void:
	bulbs.clear()
	sky.queue_redraw()


var run_into := false  # (the garage's parked cars are solid from here on)


## Driving about in the pit once the run has begun: its parked cars stop the car, and its people had better look out.
func _pit_hits(delta: float) -> void:
	if not run_into:
		run_into = true
		var xf: Transform2D = garage.park.global_transform
		for k in garage.parked.size():
			var s: Dictionary = garage._spot(k)
			var h: Array = garage._half(garage.parked[k])
			g.roadside.add(Ink._ob(xf * Vector2(s["p"]), Vector2.from_angle(float(s["ang"]) + xf.get_rotation()), h[0], h[1]), 16.0, 0.0)
	var keep: Array = []
	for p in people:
		var d: Vector2 = p["p"] - g.pos
		if d.length_squared() < 4900.0:
			if p["kind"] == "dog":  # (the dog is quicker than the car)
				p["p"] += d.normalized() * 330.0 * delta
				crowd.queue_redraw()
			elif g.roadside.person(p):
				crowd.queue_redraw()
				continue
		keep.append(p)
	people = keep


func _donut(n: Node2D, c: Vector2, r: float, laps: int, sd: int, strength: float) -> void:
	# two rings a lap (one per rear tyre, 1.5 m apart), laid again and again with the centre wandering,
	# each ring made of thin rubber streaks so it darkens where laps cross, and the run-in
	for l in laps:
		var cc := c + Vector2(cos(l * 1.7 + sd) * 7.0, sin(l * 1.3 + sd) * 5.0)
		for off in [0.0, -1.5 * M]:
			var rr: float = r + off + _n(l, sd) * 3.0
			var a0 := _n(l + 9, sd) * PI
			var span := PI * (1.6 + 0.35 * absf(_n(l + 3, sd)))
			for st in 3:
				var pts: Array = []
				for i in 37:
					var ang := a0 + span * i / 36.0
					var rj := rr + _n(i + st * 40, sd + l) * 1.2 + st * 1.1
					pts.append(cc + Vector2(cos(ang) * rj, sin(ang) * rj * 0.97))
				Brush.line(n, PackedVector2Array(pts), 1.6 + st * 0.4, Color(RUBBER, 0.11 * strength))
	var e := c + Vector2(r + 10.0, 0)
	for off in [-12.0, 12.0]:
		Brush.line(n, PackedVector2Array([e + Vector2(90, 70 + off), e + Vector2(50, 30 + off * 0.6), e + Vector2(12, 6 + off * 0.3), e + Vector2(-4, -10 + off * 0.2)]), 2.6, Color(RUBBER, 0.13 * strength))


func _sign(n: Node2D, font: Font, c: Vector2, sd: int) -> void:
	var r := Rect2(c - Vector2(32, 15), Vector2(64, 30))
	_stroke(n, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position + Vector2(1, -1)], 1.5, PENCIL, sd)
	_write(n, font, "MEET", c + Vector2(0, 4), 20, -0.06, sd + 1)
	_write(n, font, "11 pm", c + Vector2(20, 21), 12, -0.06, sd + 2)
	for s in [-1.0, 1.0]:  # tape at the top corners
		_stroke(n, [c + Vector2(s * 30, -16), c + Vector2(s * 22, -10)], 3.5, Color(0.86, 0.82, 0.67, 0.8), sd + 3 + int(s), 0.2)


## The chosen car's marks, drawn the way the run draws its skids: dark graphite, the rears full and wide,
## the fronts lighter; they build up darker where laps cross, and only the very oldest wear away.
func _draw_marks(n: Node2D) -> void:
	var col: Color = g.inks.skid_col()
	for k in 4:
		var runs: Array = marks[k]
		var strength := (1.0 if k < 2 else 0.6) * MARK_TONE
		var w := 6.0 if k < 2 else 4.5
		var idx := 0
		for r in runs:
			var pts: PackedVector2Array = r
			if pts.size() < 2:
				idx += pts.size()
				continue
			var fade_n := clampi(int(MARK_FADE) - idx + 1, 0, pts.size())  # (only the part still fading in needs its own colours)
			if fade_n > 1:
				var head := pts.slice(0, fade_n)
				var cols := PackedColorArray()
				cols.resize(head.size())
				for i in head.size():
					cols[i] = Color(col, col.a * strength * smoothstep(0.0, MARK_FADE, float(idx + i)))
				n.draw_polyline_colors(head, cols, w, false)
			if fade_n < pts.size():
				n.draw_polyline(pts.slice(maxi(fade_n - 1, 0)), Color(col, col.a * strength), w, false)
			idx += pts.size()


## The people: quick pencil doodles, the kind scribbled in a margin without much care, each made once
## (wobbly lines that overshoot, heads that are a loop that doesn't quite close) in a mix of types. To watch
## the car they turn like a paper cut-out, flipping round through edge-on.
func _draw_crowd(n: Node2D) -> void:
	var list: Array = []
	for p in people:
		var c := cos(float(p["look"]) - float(g.cam_rot))
		list.append([p["p"], signf(c) * maxf(0.75, minf(1.0, absf(c) * 2.2)) if c != 0.0 else 1.0, p["segs"]])  # (never thinner than this)
	Brush.people(n, list, g.cam_rot)  # (upright on the screen, as in the drive)


## The headlights: on in the car doing the tricks and in any car on the move, and in the parked cars that keep theirs on.
## They come on and go off softly, and once the run is under way its car needs none.
func _light_step(delta: float) -> void:
	me_lit = move_toward(me_lit, 1.0 if mode in ["home", "swap", "fly", "all"] else 0.0, delta * 1.2)
	for k in garage.parked.size():
		var id: String = garage.parked[k]
		var moving: bool = (not garage.swap.is_empty() and garage.swap["phase"] == "out" and k == int(garage.swap["k"])) or (not garage.parking.is_empty() and k == int(garage.parking["k"]))
		var want := 1.0 if moving or cars[Garage.SPOTS[k]]["opts"].get("lights", false) else 0.0
		lit[id] = move_toward(float(lit.get(id, 1.0)), want, delta * 1.6)  # (one just parked had them on)
	beams.queue_redraw()
	glints.queue_redraw()


## Every lit lamp: [where it is over the ground, where its glass is drawn, the way it points, how bright, page px a metre].
## Where a car's lamps are comes from its own 3D model (vehicles.gd LAMPS), seen as its picture is: from 30 degrees off
## overhead, the ground squeezed up and down the screen and height showing as a step up it.
func _lamps_on() -> Array:
	var out: Array = []
	var me: String = garage.driven()
	if me_lit > 0.0:
		_car_lamps(out, me, g.pos, g.heading, g.cam_rot, me_lit * float(g.car_fade))
	for k in garage.parked.size():
		var id: String = garage.parked[k]
		var on: float = float(lit.get(id, 0.0)) * (garage.showroom.sprite_alpha() if id == garage.look else 1.0)
		if on > 0.0 and id != me:
			var at: Dictionary = garage.place(k)
			_car_lamps(out, id, at["p"], at["ang"], g.cam_rot, on)
	for i in cars.size():  # the meet's own (drawn with the pen: ink.gd show_car)
		if i not in Garage.SPOTS and (cars[i]["opts"] as Dictionary).get("lights", false):
			for e: float in [-1.0, 1.0]:
				var p: Vector2 = cars[i]["p"] + Vector2(36.0, e * 8.5).rotated(cars[i]["ang"])
				out.append([p, p + _up(8.0), Vector2.from_angle(cars[i]["ang"]), 1.0, 17.0])
	return out


## How far up the screen something h over the ground shows, as a way along the ground.
func _up(h: float) -> Vector2:
	return Vector2(0.0, -h * g.depth.pitch.x / g.depth.pitch.y).rotated(g.cam_rot)


func _car_lamps(out: Array, id: String, p: Vector2, ang: float, turn: float, on: float) -> void:
	var m: float = float(Vehicles.handling(id)["CAR_LEN"]) / float(Vehicles.SPECS[id]["len"])
	var lamp: Vector3 = Vehicles.LAMPS[id] * m
	var seen := func(v: Vector2) -> Vector2:
		v = v.rotated(ang - turn)
		v.y *= g.SHEET_TILT_COS * g.car_tall
		return v.rotated(turn)
	var way: Vector2 = (seen.call(Vector2.RIGHT) as Vector2).normalized()
	for e: float in [-1.0, 1.0]:
		var foot: Vector2 = p + seen.call(Vector2(lamp.x, lamp.z * e))
		out.append([foot, foot + Vector2(0.0, -lamp.y * 0.5 * g.car_tall).rotated(turn), way, on, m])


## Each lamp's own pool of light (art/ink/beam.png, tools/beam_texture.py): brightest a little way ahead, spreading and
## thinning out with distance; the two of a car run together where they cross.
func _draw_beams(n: Node2D) -> void:
	for l: Array in _lamps_on():
		n.draw_set_transform(l[0], (l[2] as Vector2).angle())
		var m: float = l[4]
		n.draw_texture_rect(BEAM, Rect2(0.0, -4.0 * m, 11.0 * m, 8.0 * m), false, Color(1, 1, 1, float(l[3])))
	n.draw_set_transform(Vector2.ZERO)


## The lamps' glass, glowing: bright when it faces the eye, hidden when the car points away.
func _draw_glints(n: Node2D) -> void:
	for l: Array in _lamps_on():
		var on: float = float(l[3]) * smoothstep(-0.75, 0.35, (l[2] as Vector2).rotated(-g.cam_rot).y)
		if on > 0.01:
			Brush.glow(n, l[1], Brush.circle(l[1], 9.0, 16), Color(1.0, 0.95, 0.72, 0.6 * on))
			Brush.glow(n, l[1], Brush.circle(l[1], 3.4, 12), Color(1.0, 1.0, 0.96, on))


## Night over the meet: a soft graphite shade, lifted where the lamps, the headlights and the pad are lit.
func _make_shade() -> void:
	var x0 := art_rect.position.x
	var y0 := art_rect.position.y
	var w := art_rect.size.x
	var h := art_rect.size.y
	shade_rect = Rect2(x0, y0, w, h)
	var k := 10.0
	var iw := int(w / k)
	var ih := int(h / k)
	var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	for y in ih:
		for x in iw:
			var wp := Vector2(x0 + (x + 0.5) * k, y0 + (y + 0.5) * k)
			var lit := 0.0
			for l in lights:
				lit = maxf(lit, 1.0 - smoothstep(20.0, 120.0, wp.distance_to(l)))
			var edge := smoothstep(FRONT + 5.0, FRONT + 90.0, wp.y) * smoothstep(0.0, 130.0, y0 + h - wp.y) * smoothstep(0.0, 110.0, wp.x - x0) * smoothstep(0.0, 110.0, x0 + w - wp.x)
			img.set_pixel(x, y, Color(0.14, 0.14, 0.2, 0.11 * (1.0 - lit * 0.9) * edge))  # (light: heavier sat apart from the page)
	shade_tex = ImageTexture.create_from_image(img)
	shade_at.mesh = _grid(shade_rect, 90.0)
	shade_at.texture = shade_tex
	shade_at.transform = frame


func _draw_shade(n: Node2D) -> void:
	for l: Vector2 in lamps:
		Brush.glow(n, l, Brush.circle(l, 70.0, 32), Color(1.0, 0.84, 0.4, 0.45))
	for l: Vector2 in bulbs:
		Brush.glow(n, l, Brush.circle(l, 20.0, 14), Color(1.0, 0.86, 0.5, 0.3))


## The drone: above everything, drifting after the car to film it.
func _draw_sky(n: Node2D) -> void:
	n.draw_circle(drone + Kit.SUN * 26.0, 9.0, Color(0, 0, 0, 0.07))
	var o := drone + _up(60.0)
	_stroke(n, [o + Vector2(-9, -9), o + Vector2(9, 9)], 1.3, PENCIL, 2000, 0.3)
	_stroke(n, [o + Vector2(-9, 9), o + Vector2(9, -9)], 1.3, PENCIL, 2001, 0.3)
	for v in [Vector2(-9, -9), Vector2(9, 9), Vector2(-9, 9), Vector2(9, -9)]:
		n.draw_arc(o + v, 4.5, 0.0, TAU, 12, Color(PENCIL, 0.6), 0.9, true)


## A pencilled gear: a ring of teeth and a hub. On the page, so it scrolls away with it.
func _gear(n: Node2D) -> void:
	var pts: Array = []
	var teeth := 8
	for i in teeth * 4 + 1:
		var a := 0.2 + TAU * i / (teeth * 4.0)
		var r := GEAR_R if (i % 4) in [1, 2] else GEAR_R * 0.74
		pts.append(gear + Vector2.from_angle(a) * r)
	_stroke(n, pts, 2.6, PENCIL, 90)
	_stroke(n, _circle(gear, GEAR_R * 0.32, 1.1, 0.2), 2.2, PENCIL, 91)


## How to start, at the bottom of the pit, above the car's sheet: a fingertip pressing, a ring closing round it as it holds,
## and what it does; every other time, which side drifts which way. It fades off as the car leaves.
func _draw_hint(n: Node2D) -> void:
	hint_on = move_toward(hint_on, 1.0 if mode in ["home", "fly", "all", "settings"] else 0.0, 2.4 * get_process_delta_time())  # (over about 0.4 s, at any frame rate)
	if hint_on <= 0.0 or mode == "gone":
		return
	var font: Font = g.ui_font()
	var t := fposmod(hint_t, HINT_LOOP * 2.0)
	var u := fposmod(t, HINT_LOOP)
	var at := Vector2(0, meet_bot - 238.0)
	var a := smoothstep(0.0, 0.5, u) * (1.0 - smoothstep(HINT_LOOP - 0.5, HINT_LOOP, u)) * hint_on
	if t < HINT_LOOP:
		var s := "hold the screen to start"
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var c := at + Vector2(-w * 0.5 - 14.0, -11.0)
		_write(n, font, s, at + Vector2(22, 0), 34, -0.01, 760, a)
		var v := fposmod(u, 2.2)
		var press := smoothstep(0.5, 0.75, v) * (1.0 - smoothstep(1.8, 2.0, v))
		n.draw_circle(c, lerpf(9.0, 6.5, press), Color(PENCIL, 0.75 * a), true, -1.0, true)
		n.draw_arc(c, 16.0, 0.0, TAU, 32, Color(PENCIL, 0.25 * a), 1.6, true)
		var turn := smoothstep(0.7, 1.6, v)
		if turn > 0.02:
			n.draw_arc(c, 16.0, -PI * 0.5, -PI * 0.5 + TAU * turn, 32, Color(RED, 0.9 * a * press), 3.2, true)
	else:
		_write(n, font, "left side drifts left, right side drifts right", at, 27, -0.01, 780, a)


## The settings, written on the paper to the right of the page, beside the gear: ticks, and choices you tap
## through.
## Always there; drawn again only when something changes.
func _panel(n: Node2D) -> void:
	var font: Font = g.ui_font()
	hits.clear()
	if mode != "gone":  # on the start page, the paper behind the settings is rubbed clean so the road
		# never runs through the writing (the same grain as the sheet, soft at the edges); the run brings it back
		var tex: Texture2D = g.paper.texture
		var r := _panel_rect().grow(-10.0)
		for k in 4:
			var rr := r.grow(18.0 - k * 6.0)
			n.draw_texture_rect_region(tex, rr, rr, Color(1, 1, 1, 0.35 + k * 0.22))
	var x0: float = panel_x
	var x1: float = panel_x + PANEL_W
	var y := panel_top
	if picking:
		_pick_list(n, font, x0, x1, y)
		return
	_write_left(n, font, "settings", Vector2(x0, y), 45, -0.02, 300)
	_stroke(n, _wave(Vector2(x0, y + 12), Vector2(x0 + 150, y + 9), 2.5, 2.0), 2.2, PENCIL, 301)
	y += ROW + 8.0
	var cfg := _cfg()
	var rows := [
		["toggle", "sound", "sound", _game_on("sound")],
		["toggle", "music", "music", _game_on("music")],
		["toggle", "vibration", "vibration", _game_on("vibration")],
		["cycle", "car", "car", "CARS", Vehicles.STARTER],
		["toggle", "own all cars", "own_all", bool(cfg.get_value("dev", "own_all", false))],
		["input", "tap to type", "coins"],
		["cycle", "paper", "paper", "PAPERS", "white"],
		["cycle", "music track", "music", "MUSIC_CHOICES", "shuffle"],
		["cycle", "depth (camera height)", "depth", "DEPTHS", "normal"],
		["cycle", "graphics", "graphics", "GRAPHICS", "high"],
		["cycle", "jump to (applies when you close)", "jump", "JUMPS", "off"],
	]
	for i in rows.size():
		var r: Array = rows[i]
		var sd := 310 + i * 10
		var rect := Rect2(x0 - 10.0, y - 38.0, x1 - x0 + 20.0, ROW)
		match r[0]:
			"toggle":
				var box := Rect2(x0, y - 24.0, 24.0, 24.0)
				_stroke(n, [box.position, Vector2(box.end.x + 1, box.position.y), box.end, Vector2(box.position.x, box.end.y + 1), box.position + Vector2(1, -2)], 1.9, PENCIL, sd)
				if r[3]:
					_stroke(n, [box.position + Vector2(3, 12), box.position + Vector2(10, 21), box.position + Vector2(30, -6)], 2.6, PENCIL, sd + 1)
				_write_left(n, font, r[1], Vector2(x0 + 40.0, y), 28, 0.0, sd + 2)
			"cycle":
				var opts: Dictionary = _c(r[3])
				var cur: Dictionary = opts.get(String(cfg.get_value("dev", r[2], r[4])), opts[r[4]])
				_write_left(n, font, r[1], Vector2(x0, y - 22.0), 18, 0.0, sd)
				_write_left(n, font, String(cur["name"]), Vector2(x0 + 6.0, y + 6.0), 23, -0.01, sd + 1)
				var ax := Vector2(x1 - 6.0, y - 4.0)
				_stroke(n, [ax + Vector2(-8, -9), ax, ax + Vector2(-8, 9)], 2.2, PENCIL, sd + 2)
				rect = Rect2(x0 - 10.0, y - 44.0, x1 - x0 + 20.0, ROW + 6.0)
				y += 10.0
			"input":
				_write_left(n, font, r[1], Vector2(x0, y - 22.0), 18, 0.0, sd)
				n.draw_texture_rect(g._tex("handful"), Rect2(Vector2(x0 + 2.0, y - 16.0), Vector2(26, 26)), false)  # (the confetti icon)
				_write_left(n, font, "%d" % int(cfg.get_value("total", "coins", 0)), Vector2(x0 + 34.0, y + 6.0), 23, -0.01, sd + 1)
				var bx := Rect2(x1 - 34.0, y - 16.0, 28.0, 22.0)  # a little pencilled box: you write in it
				_stroke(n, [bx.position, Vector2(bx.end.x, bx.position.y), bx.end, Vector2(bx.position.x, bx.end.y), bx.position + Vector2(1, -1)], 1.6, PENCIL, sd + 2)
				_stroke(n, [bx.position + Vector2(6, 15), bx.position + Vector2(22, 5)], 1.4, PENCIL, sd + 3)
				rect = Rect2(x0 - 10.0, y - 44.0, x1 - x0 + 20.0, ROW + 6.0)
				y += 10.0
		hits.append({"rect": rect, "kind": r[0], "key": r[2], "opts": r[3] if r[0] == "cycle" else "", "def": r[4] if r[0] == "cycle" else ""})
		y += ROW


## The "jump to" list (dev): a page of places, the chosen one ticked; "more" turns the page, "back" returns
## to the settings. Choosing one goes back too (it applies when the settings close).
func _pick_list(n: Node2D, font: Font, x0: float, x1: float, y: float) -> void:
	_write_left(n, font, "jump to", Vector2(x0, y), 45, -0.02, 300)
	_stroke(n, _wave(Vector2(x0, y + 12), Vector2(x0 + 140, y + 9), 2.5, 2.0), 2.2, PENCIL, 301)
	var all: Dictionary = _c("JUMPS")
	var ids: Array = all.keys()
	var cur := String(_cfg().get_value("dev", "jump", "off"))
	var pages := ceili(float(ids.size()) / PICK_ROWS)
	_write_left(n, font, "page %d of %d" % [pick_page + 1, pages], Vector2(x0 + 168.0, y - 4.0), 15, 0.0, 302)
	y += ROW
	var step := 52.0
	for k in range(pick_page * PICK_ROWS, mini(ids.size(), (pick_page + 1) * PICK_ROWS)):
		var id: String = ids[k]
		var sd := 400 + k * 7
		if id == cur:
			_stroke(n, [Vector2(x0 - 4, y - 8), Vector2(x0 + 3, y), Vector2(x0 + 16, y - 18)], 2.4, PENCIL, sd)
		_write_left(n, font, String(all[id]["name"]), Vector2(x0 + 24.0, y), 22, -0.01, sd + 1)
		hits.append({"rect": Rect2(x0 - 10.0, y - 34.0, x1 - x0 + 20.0, step), "kind": "pick", "key": id, "opts": "", "def": ""})
		y += step
	y += 14.0
	_write_left(n, font, "more  >", Vector2(x0 + 24.0, y), 24, 0.0, 380)
	hits.append({"rect": Rect2(x0 - 10.0, y - 34.0, (x1 - x0) * 0.5, step), "kind": "pick_more", "key": "", "opts": "", "def": ""})
	_write_left(n, font, "back", Vector2(x0 + (x1 - x0) * 0.62, y), 24, 0.0, 381)
	hits.append({"rect": Rect2(x0 + (x1 - x0) * 0.5, y - 34.0, (x1 - x0) * 0.5 + 10.0, step), "kind": "pick_back", "key": "", "opts": "", "def": ""})


# ---------------------------------------------------------------- pencil

## A small fixed random number in -1..1 for a point of a stroke.
func _n(i: int, sd: int) -> float:
	var f := sin(float(i) * 12.9898 + float(sd) * 78.233) * 43758.5453
	return (f - floorf(f)) * 2.0 - 1.0


## A pencil stroke through `pts`: it wobbles, overshoots its ends a little, is pressed harder in the middle
## than at the ends, and a lighter second pass goes over most of it.
func _stroke(n: Node2D, pts: Array, w: float, col: Color, sd: int, wob := 0.85) -> void:
	var m := pts.size()
	if m < 2:
		return
	var p := PackedVector2Array()
	var over := (2.0 + 2.5 * absf(_n(0, sd + 7))) * minf(1.0, w / 2.0)
	var d0: Vector2 = (pts[0] - pts[1]).normalized()
	p.append(pts[0] + d0 * over)
	for i in m:
		p.append(pts[i] + Vector2(_n(i, sd), _n(i + 50, sd)) * wob)
	var d1: Vector2 = (pts[m - 1] - pts[m - 2]).normalized()
	p.append(pts[m - 1] + d1 * over * 0.7)
	var k := p.size()
	var cuts := [0, maxi(1, k / 4), maxi(2, k - 1 - k / 4), k - 1]
	var press := [0.62, 1.0, 0.7]
	for r in 3:
		var a: int = cuts[r]
		var b: int = cuts[r + 1]
		if b <= a:
			continue
		n.draw_polyline(p.slice(a, b + 1), col, w * press[r] * (0.9 + 0.12 * _n(r, sd + 3)), true)
	if w < 1.2:
		return
	var q := PackedVector2Array()  # the second, lighter pass: a hair off, over the middle of the stroke
	for i in range(k / 6, k - k / 6):
		q.append(p[i] + Vector2(0.9 + 0.5 * _n(i, sd + 11), 0.7 + 0.5 * _n(i, sd + 13)))
	if q.size() > 1:
		n.draw_polyline(q, Color(col, col.a * 0.32), w * 0.6, true)


## Handwriting: the hand font letter by letter, each set a little differently, with a faint second pass.
## `upto` writes only the first letters (for writing it out); centred on the whole word, so nothing shifts.
func _write(n: Node2D, font: Font, s: String, at: Vector2, size: int, tilt: float, sd: int, alpha := 1.0, upto := 999) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_letters(n, font, s, at + Vector2(-w * 0.5, 0).rotated(tilt), size, tilt, sd, alpha, upto)


func _write_left(n: Node2D, font: Font, s: String, at: Vector2, size: int, tilt: float, sd: int) -> void:
	_letters(n, font, s, at, size, tilt, sd, 1.0, 999)


func _letters(n: Node2D, font: Font, s: String, at: Vector2, size: int, tilt: float, sd: int, alpha: float, upto: int) -> void:
	var x := 0.0
	var wob := size / 60.0
	for i in mini(s.length(), upto):
		var p := at + Vector2(x, 0).rotated(tilt) + Vector2(_n(i, sd), _n(i + 30, sd)) * 0.7 * wob
		n.draw_set_transform(p, tilt + _n(i + 60, sd) * 0.035)
		n.draw_char(font, Vector2(1.1, 0.8), s[i], size, Color(PENCIL, 0.22 * alpha))
		n.draw_char(font, Vector2.ZERO, s[i], size, Color(PENCIL, PENCIL.a * alpha))
		x += font.get_char_size(s.unicode_at(i), size).x
	n.draw_set_transform(Vector2.ZERO)


## A hand-drawn circle: a little more than one turn, so the ends overlap as a quick circle does.
func _circle(c: Vector2, r: float, turns: float, start: float) -> Array:
	return _ellipse(c, r, r, turns, start)


func _ellipse(c: Vector2, rx: float, ry: float, turns: float, start: float) -> Array:
	var out: Array = []
	var steps := maxi(8, int(24 * turns))
	for i in steps + 1:
		var a := start + TAU * turns * i / steps
		var grow := 1.0 + 0.06 * float(i) / steps  # the pen drifts outwards as it comes round
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry) * grow)
	return out


static func _wave(from: Vector2, to: Vector2, amp: float, waves: float) -> Array:
	var out: Array = []
	for i in 25:
		var t := i / 24.0
		out.append(from.lerp(to, t) + Vector2(0, sin(t * TAU * waves) * amp * (0.6 + 0.4 * sin(t * 9.0))))
	return out
