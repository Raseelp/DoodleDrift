extends "res://scripts/mall_land.gd"
## The rest of the parking lot: one long lap goes all the way round the mall and over the street (docs/car_park/longer_plan.png).
## East: the bus station, the furniture warehouse. North: the lorry yard behind the mall. West: a hotel, a car dealer, the big
## market. South, over the street: shops, a drive-in cinema, caravans, a park. Rules for all of it: as such places really are
## (signs on walls, boards and poles, never on a roof); every paved piece goes through _pave, so that its kerb follows the road.

const CONCRETE := Color(0.86, 0.86, 0.85, 0.9)
const PAVING := Color(0.95, 0.91, 0.83, 1.0)
const LAWN := Color(0.5, 0.72, 0.38, 0.62)
## What the lot takes in beyond the road's own surroundings.
const MORE := [[3560, 420, 4640, 1400], [3860, -1120, 5060, 560], [2760, 1150, 3560, 2760], [-780, 3380, 460, 4010], [1240, 3380, 2900, 4130], [2760, 2960, 3640, 3700], [-640, -700, 3500, 300]]

var yard := PackedVector2Array()  # the whole lot
var loops: Array = []  # what drives round and round in a place of its own: [kind, colour, its way, how fast] (mall_map.gd)


func _lay() -> void:
	super._lay()
	var ring := PackedVector2Array()
	for k in range(0, way.size(), 3):
		ring.append(way[k])
	yard = _largest(Geometry2D.offset_polygon(ring, 172.0, Geometry2D.JOIN_ROUND))
	for e: Array in MORE:
		yard = _largest(Geometry2D.merge_polygons(yard, _box(e[0], e[1], e[2], e[3])))
	yard = _largest(Geometry2D.offset_polygon(_largest(Geometry2D.offset_polygon(yard, 70.0, Geometry2D.JOIN_ROUND)), -140.0, Geometry2D.JOIN_ROUND))
	yard = _largest(Geometry2D.offset_polygon(yard, 70.0, Geometry2D.JOIN_ROUND))


func _ground_lots() -> Array:
	var all_: Array = [yard]
	for q: PackedVector2Array in Geometry2D.clip_polygons(_street_box(), yard):  # (the street goes on outside)
		all_.append(q)
	return all_


func _street_box() -> PackedVector2Array:
	var box := _bounds(yard).grow(640.0)
	return _box(box.position.x, STREET - 82.0, box.end.x, STREET + 82.0)


func start() -> void:
	super.start()
	var last: Array = todo.slice(todo.find(_median) + 1)
	todo = todo.slice(0, todo.find(_median) + 1)
	todo.append_array([_street_over, _bus_station, _warehouse, _pocket_e, _coffee, _yard_back, _substation, _pond, _hotel, _market_big, _dealer, _field_w, _shops_south, _drive_in, _learners, _caravans, _park_s, _lorry_park])
	todo.append_array(last)
	todo.append(_beside_road)
	all = todo.size()


func _crossings() -> Array:
	return super._crossings() + [Vector2(2900, 1250), Vector2(3960, 100), Vector2(1400, -1150), Vector2(-760, 1060), Vector2(-400, 3500), Vector2(1900, 3500), Vector2(2800, 2700)]


# ---------------------------------------------------------------- the edge of it all

func _outskirts() -> void:
	var box := _bounds(yard).grow(640.0)
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		var jobs: Array = []
		while x < box.end.x:
			for q: PackedVector2Array in Geometry2D.clip_polygons(_box(x, y, minf(x + 520.0, box.end.x), minf(y + 520.0, box.end.y)), yard):
				if _area(q) < 900.0 or Geometry2D.is_polygon_clockwise(q) != Geometry2D.is_polygon_clockwise(_box(0, 0, 1, 1)):
					continue
				for bare: PackedVector2Array in Geometry2D.clip_polygons(q, _street_box()):
					jobs.append(["fill", bare, Color(0.55, 0.74, 0.42, 0.5)])
				var b := _bounds(q)
				for k in int(_area(q) / 30000.0):
					var at := Vector2(rng.randf_range(b.position.x, b.end.x), rng.randf_range(b.position.y, b.end.y))
					if Geometry2D.is_point_in_polygon(at, q) and absf(at.y - STREET) > 105.0:
						Kit.tree(jobs, at, rng.randf_range(20.0, 30.0), rng)
			x += 520.0
		_put(jobs, true)
		y += 520.0


## The hedge round the lot; barriers where the street goes out of it.
func _walls() -> void:
	var line := _even(yard + PackedVector2Array([yard[0]]), 88.0)
	var jobs: Array = []
	for k in line.size():
		var a := line[k]
		var b := line[(k + 1) % line.size()]
		if a.distance_to(b) < 4.0:
			continue
		var m := (a + b) * 0.5
		var u := (b - a).normalized()
		var out := u.orthogonal()
		if Geometry2D.is_point_in_polygon(m + out * 12.0, yard):
			out = -out
		g.roadside.add(Ink._ob(m + out * 34.0, u, a.distance_to(b) * 0.5 + 14.0, 34.0), 18.0, INF)
		if absf(m.y - STREET) < 100.0:
			if absf(a.y - STREET) < 48.0:
				for e: float in [-1.0, 0.0, 1.0]:
					_barrier(jobs, Vector2(m.x, STREET + e * 54.0))
			continue
		Kit.stand(jobs, Ink._ob(m, u, 45.0, 6.0), 16.0, func(pen) -> void: pen.hedge(a, b, 12.0, 16.0, Kit.LEAVES[1]))
	_put(jobs, true)
	g.roadside.add(_box(-300, -300, 2420, -2), 18.0, INF)


func _barrier(jobs: Array, at: Vector2) -> void:
	Kit.stand(jobs, Ink._ob(at, Vector2.DOWN, 24.0, 4.0), 18.0, func(pen) -> void:
		pen.small_box(Ink._ob(at, Vector2.DOWN, 24.0, 5.0), 0.0, 16.0, Ink.PLAIN, RED, RED, 1.4)
		for k in 2:
			pen.small_box(Ink._ob(at + Vector2(0, -12 + k * 24), Vector2.DOWN, 6.0, 5.4), 0.0, 16.2, Ink.PLAIN, WHITE, WHITE, 1.0))


## The street through the lot: its kerbs, its dashes, the lights where the lap goes over it, the hedge on its north side.
func _street_over() -> void:
	var jobs: Array = []
	for k in 72:
		var p := Vector2(-2400 + k * 120, STREET)
		if off_lap(p) > 150.0 and off_lap(p + Vector2(58, 0)) > 150.0:
			jobs.append(["poly_c", PackedVector2Array([p, p + Vector2(58, 0)]), 4.0, Color(1, 1, 0.99, 0.85)])
	for e: Array in [[-655.0, WAY_IN - 108.0], [WAY_IN + 108.0, 2695.0]]:  # the green between it and the lot
		_lawn(jobs, _box(e[0], 2738, e[1], 2814), 16.0)
		var x: float = e[0] + 60.0
		while x < float(e[1]) - 40.0:
			if absf(x - 2060.0) > 110.0:
				Kit.tree(jobs, Vector2(x, 2776 + rng.randf_range(-6, 6)), rng.randf_range(18.0, 24.0), rng, [0, 0, 2, 4][rng.randi() % 4])
			x += rng.randf_range(90.0, 150.0)
	for y: float in [STREET + 82.0]:
		for e: Array in [[-1500.0, -880.0], [-640.0, 2680.0], [2920.0, 4400.0]]:
			jobs.append(["poly_c", PackedVector2Array([Vector2(e[0], y), Vector2(e[1], y)]), 2.0, Color(Kit.PENCIL, 0.85)])
	for s: Array in [[Vector2(-880, 2806), Vector2.DOWN], [Vector2(-640, 2996), Vector2.UP], [Vector2(2680, 2996), Vector2.UP], [Vector2(2920, 2806), Vector2.DOWN]]:
		_lights(jobs, s[0], s[1])
	for s: Array in [[-905.0, 1.0], [-615.0, -1.0], [2655.0, 1.0], [2945.0, -1.0]]:  # where the street's cars stop
		jobs.append(["fill", _box(s[0] - 4.0, STREET - 78.0 if float(s[1]) > 0.0 else STREET + 4.0, s[0] + 4.0, STREET - 4.0 if float(s[1]) > 0.0 else STREET + 78.0), Color(1, 1, 0.99, 0.9)])
	var stop := Vector2(2060, 2776)
	_car(jobs, "bus", Vector2(2100, 2856), PI, RED)
	_car(jobs, "sedan", Vector2(900, 2940), 0.0, BLUE)
	_car(jobs, "lorry", Vector2(2500, 2940), 0.0, LEAF)
	_car(jobs, "van", Vector2(420, 2858), PI, WHITE)
	_car(jobs, "hatch", Vector2(-480, 2858), PI, GOLD)
	_shelter(jobs, stop, 52.0)
	for k in 6:
		person(stop + Vector2(-50 + k * 20, 25))
	_put(jobs, true)


## A roof on posts with glass behind and a bench under it, for who waits.
func _shelter(jobs: Array, at: Vector2, half: float) -> void:
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, half, 12.0), 46.0, func(pen) -> void:
		for e: float in [-half + 4.0, 0.0, half - 4.0]:
			pen.upright(at + Vector2(e, -9), 0.0, 42.0, 1.6, pen.across)
		_flat(pen, at + Vector2(-half + 5.0, -8.6), at + Vector2(half - 5.0, -8.6), 10.0, 36.0, GLASSY)
		_flat(pen, at + Vector2(-half + 12.0, 4.0), at + Vector2(half - 12.0, 4.0), 8.0, 11.0, GOLD)
		_plate(pen, [at + Vector2(-half - 2.0, -14), at + Vector2(half + 2.0, -14), at + Vector2(half + 2.0, 14), at + Vector2(-half - 2.0, 14)], [45.0, 45.0, 42.0, 42.0], TEAL, 1.8))


## A plain building with a flat roof as they are: felt, an edge, the air's machines. `fn` draws its walls' own things.
func _block_of(x0: float, y0: float, x1: float, y1: float, h: float, tint: Color, roof: Color, fn: Callable, pic := Ink.PLAIN) -> void:
	_big(_box(x0, y0, x1, y1), h, func(pen) -> void:
		pen.box(_box(x0, y0, x1, y1), 0.0, h, pic, tint, roof, 3.0)
		_felt(pen, x0, y0, x1, y1, h, roof)
		_rim(pen, x0, y0, x1, y1, h, COPE)
		var w := x1 - x0
		var d := y1 - y0
		if w > 170.0 and d > 90.0:
			_roof_things(pen, x0 + 40.0, y0 + d * 0.22, x1 - 40.0, y0 + d * 0.3, h, clampi(int(w / 110.0), 2, 9))
		if w > 260.0 and d > 130.0:
			_duct(pen, [Vector2(x0 + 40.0, y0 + d * 0.58), Vector2(x0 + w * 0.45, y0 + d * 0.58), Vector2(x0 + w * 0.45, y0 + d * 0.72), Vector2(x0 + w * 0.72, y0 + d * 0.72)], h)
			_hut(pen, Vector2(x1 - 60.0, y0 + d * 0.62), 34.0, 22.0, h)
		fn.call(pen))


## Glass along a south front, post by post.
func _glazed(pen, x0: float, x1: float, y: float, h0: float, h1: float, lit := 3) -> void:
	_flat(pen, Vector2(x0, y + 0.6), Vector2(x1, y + 0.6), h0, h1, Color(0.36, 0.5, 0.62))
	var n := maxi(2, int((x1 - x0) / 34.0))
	for k in n:
		_flat(pen, Vector2(lerpf(x0, x1, (k + 0.08) / n), y + 0.8), Vector2(lerpf(x0, x1, (k + 0.92) / n), y + 0.8), h0 + 2.0, h1 - 2.0, LIT if k % lit == 0 else GLASSY)
		pen.upright(Vector2(lerpf(x0, x1, float(k) / n), y + 1.0), h0, h1, 1.0, Vector2.RIGHT)


func _signboard(pen, text: String, at: Vector2, half: float, h0: float, h1: float, tint: Color, ink := Color(0.975, 0.97, 0.95)) -> void:
	_flat(pen, at + Vector2(-half, 1.0), at + Vector2(half, 1.0), h0, h1, tint)
	for e: float in [h0, h1]:
		pen.level(at + Vector2(-half, 1.4), at + Vector2(half, 1.4), e, 1.2)
	_say(pen, text, at + Vector2(0, 1.8), Vector2.RIGHT, (h0 + h1) * 0.5, minf((h1 - h0) * 0.72, half * 1.8 / (text.length() * 0.86)), ink, 0.09)


func _flagpole(jobs: Array, at: Vector2, h: float, tint: Color, wide := 34.0) -> void:
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 3.0, 3.0), h, func(pen) -> void:
		pen.drum(at, 4.0, 0.0, 4.0, WHITE, GREY, -pen.away, 1.0)
		pen.upright(at, 4.0, h, 1.5, pen.across))
	moving.append(["flag", at, h - 2.0, tint, wide])


func _lawn(jobs: Array, p: PackedVector2Array, soft := 34.0) -> PackedVector2Array:
	return _pave(jobs, p, PAVING, soft, LAWN)


func _some(q: PackedVector2Array, many: int, fn: Callable) -> void:  # `many` places on q
	if q.size() < 3:
		return
	var b := _bounds(q)
	for k in many:
		for tries in 6:
			var at := Vector2(rng.randf_range(b.position.x + 14.0, b.end.x - 14.0), rng.randf_range(b.position.y + 14.0, b.end.y - 14.0))
			if Geometry2D.is_point_in_polygon(at, q):
				fn.call(at)
				break


# ---------------------------------------------------------------- east

## Platforms side by side under long roofs, buses drawn up to them, two more on their way round; the hall with its clock.
func _bus_station() -> void:
	var jobs: Array = []
	_pave(jobs, _box(3664, 470, 4600, 1372), CONCRETE, 40.0)
	for k in 4:
		var y := 600.0 + k * 170.0
		var q := _pave(jobs, _box(3760, y - 20, 4290, y + 20), PAVING, 18.0)
		for j in 6:
			_some(q, 1, person)
		jobs.append(["fill", _box(3762, y + 24, 4288, y + 27), Color(YELLOW, 0.95)])
		jobs.append(["fill", _box(3762, y - 27, 4288, y - 24), Color(YELLOW, 0.95)])
		for j in 2:
			var x := 3890.0 + j * 270.0
			Kit.stand(jobs, _box(x - 118, y - 13, x + 118, y + 13), 50.0, func(pen) -> void:
				for i in 5:
					pen.upright(Vector2(x - 108 + i * 54, y), 0.0, 45.0, 2.0, pen.across)
				for i in 3:
					_flat(pen, Vector2(x - 84 + i * 72, y + 4), Vector2(x - 54 + i * 72, y + 4), 8.0, 11.0, BLUE)
				_plate(pen, [Vector2(x - 122, y - 19), Vector2(x + 122, y - 19), Vector2(x + 122, y), Vector2(x - 122, y)], [52.0, 52.0, 47.0, 47.0], Color(0.82, 0.86, 0.9), 1.8)
				_plate(pen, [Vector2(x - 122, y), Vector2(x + 122, y), Vector2(x + 122, y + 19), Vector2(x - 122, y + 19)], [47.0, 47.0, 52.0, 52.0], Color(0.9, 0.93, 0.95), 1.8)
				for i in range(1, 6):
					pen.line(Vector2(x - 122 + i * 40.6, y - 19), Vector2(x - 122 + i * 40.6, y + 19), 52.4, 52.4, 0.7))
		var post := Vector2(3752, y)
		Kit.stand(jobs, Ink._ob(post, Vector2.RIGHT, 4.0, 4.0), 56.0, func(pen) -> void:  # its number
			pen.upright(post, 0.0, 54.0, 1.7, pen.across)
			_flat(pen, post - pen.across * 10.0, post + pen.across * 10.0, 38.0, 57.0, NAVY)
			_say(pen, str(k + 1), post - pen.away * 0.6, pen.across, 47.5, 13.0, WHITE))
	var fleet := [RED, BLUE, WHITE, LEAF, GOLD]
	for e: Array in [[3890, 644, 0], [4150, 726, 1], [3920, 814, 2], [4160, 984, 3], [3880, 1066, 4]]:
		_car(jobs, "bus", Vector2(e[0], e[1]), 0.0 if int(e[2]) % 2 == 0 else PI, fleet[e[2]])
	_arrows(jobs, [[Vector2(4000, 552), 0.0], [Vector2(4340, 900), PI * 0.5], [Vector2(4000, 1286), PI]])
	for k in 3:
		Kit.bench(jobs, Vector2(4600, 640 + k * 150), PI, rng)
	_put(jobs, true)
	_block_of(4390, 560, 4570, 1080, 72.0, Color(0.86, 0.62, 0.46), SAND, func(pen) -> void:
		_glazed(pen, 4400, 4560, 1080, 2.0, 34.0)
		_signboard(pen, "BUSES", Vector2(4480, 1080), 62.0, 42.0, 66.0, NAVY)
		for k in 8:  # the side to the platforms
			_flat(pen, Vector2(4389.4, 580 + k * 62), Vector2(4389.4, 622 + k * 62), 4.0, 34.0, LIT if k % 3 != 1 else GLASSY)
			pen.upright(Vector2(4389, 601 + k * 62), 4.0, 34.0, 0.9, Vector2.DOWN), Ink.BRICK)
	var clock := Vector2(4480, 1150)
	jobs = []
	Kit.stand(jobs, Ink._ob(clock, Vector2.RIGHT, 8.0, 8.0), 92.0, func(pen) -> void:
		pen.small_box(Ink._ob(clock, Vector2.RIGHT, 4.0, 4.0), 0.0, 68.0, Ink.PLAIN, GREY, GREY, 1.4)
		pen.small_box(Ink._ob(clock, Vector2.RIGHT, 13.0, 13.0), 66.0, 92.0, Ink.PLAIN, WHITE, GREY, 1.8)
		_flat(pen, clock + Vector2(-0.8, 13.6), clock + Vector2(0.8, 13.6), 79.0, 88.0, PEN)
		_flat(pen, clock + Vector2(0, 13.6), clock + Vector2(7, 13.6), 78.2, 79.8, PEN))
	_put(jobs)
	var round_ := PackedVector2Array([Vector2(3724, 640), Vector2(3790, 554), Vector2(4040, 552), Vector2(4280, 554), Vector2(4340, 640), Vector2(4340, 920), Vector2(4340, 1200), Vector2(4280, 1284), Vector2(4040, 1286), Vector2(3790, 1284), Vector2(3724, 1200), Vector2(3724, 920)])
	loops.append(["bus", RED, round_, 78.0])
	loops.append(["bus", TEAL, round_, 78.0])


## The furniture warehouse: a great blue shed with its flags, people getting boxes into their cars at its door.
func _warehouse() -> void:
	var wall := Color(0.26, 0.42, 0.62)
	_block_of(4190, -980, 4960, 250, 136.0, wall, STONE, func(pen) -> void:
		for k in 40:  # ribbed sheet
			pen.upright(Vector2(4198 + k * 19.4, 250.6), 0.0, 136.0, 0.5, Vector2.RIGHT)
		for k in 62:
			pen.upright(Vector2(4189.4, -972 + k * 19.6), 0.0, 136.0, 0.5, Vector2.DOWN)
		_signboard(pen, "FURNITURE", Vector2(4560, 250), 210.0, 74.0, 122.0, GOLD, NAVY)
		_flat(pen, Vector2(4189.0, -640), Vector2(4189.0, -110), 72.0, 122.0, GOLD)
		_say(pen, "FURNITURE", Vector2(4188.4, -375), Vector2.DOWN, 97.0, 42.0, NAVY, 0.09)
		_glazed(pen, 4330, 4790, 250, 2.0, 46.0, 2)
		_plate(pen, [Vector2(4310, 250), Vector2(4810, 250), Vector2(4810, 296), Vector2(4310, 296)], [56.0, 56.0, 52.0, 52.0], GOLD, 2.2)
		for k in 6:
			pen.upright(Vector2(4320 + k * 96, 293), 0.0, 52.0, 2.0, pen.across)
		for row in 5:
			for k in 6:
				_tile(pen, Vector2(4270 + k * 122, -880 + row * 150), 24.0, 13.0, 137.0, COPE)
				_tile(pen, Vector2(4270 + k * 122, -880 + row * 150), 20.0, 9.5, 137.4, GLASSY))
	var jobs: Array = []
	_pave(jobs, _box(4064, -1010, 4182, 320), PAVING, 30.0)
	_pave(jobs, _box(4064, 258, 4980, 330), PAVING, 22.0)
	for k in 7:
		_flagpole(jobs, Vector2(4118, -900 + k * 150), 96.0, [GOLD, BLUE][k % 2], 42.0)
		Kit.tree(jobs, Vector2(4150, -826 + k * 150), 21.0, rng, 1)
	for k in 5:
		_car(jobs, ["van", "estate", "minivan", "pickup", "hatch"][k], Vector2(4380 + k * 104, 372), PI if k % 2 == 0 else 0.0, Cars.PAINTS[chance.randi() % Cars.PAINTS.size()], {"boot": true} if k in [1, 4] else {})
		_boxes(jobs, Vector2(4336 + k * 104, 322), 3)
		person(Vector2(4356 + k * 104, 340))
		person(Vector2(4366 + k * 104, 312))
	for k in 5:
		_trolley(jobs, Vector2(4120 + k * 12, 300), 0.0)
	_put(jobs, true)
	jobs = []
	_bays(jobs, Vector2(4090, 486), Vector2.RIGHT, Vector2.UP, 18, {"some": 0.7, "name": "W", "tint": BLUE})
	_put(jobs, true)


## Cardboard boxes, piled.
func _boxes(jobs: Array, at: Vector2, many: int) -> void:
	for k in many:
		var p := at + Vector2((k % 2) * 15.0, (k / 2) * 12.0)
		var tall := rng.randf_range(9.0, 19.0)
		Kit.stand(jobs, Ink._ob(p, Vector2.RIGHT, 7.0, 5.0), tall, func(pen) -> void:
			pen.small_box(Ink._ob(p, Vector2.RIGHT, 7.0, 5.0), 0.0, tall, Ink.PLAIN, Color(0.82, 0.64, 0.45), Color(0.86, 0.7, 0.52), 1.1)
			pen.line(p - Vector2(7, 0), p + Vector2(7, 0), tall + 0.2, tall + 0.2, 1.4, Color(0.95, 0.88, 0.74), 0.0))
		(jobs[-1] as Array).append("loose")


## Between the supermarket and the road's loop: more parking.
func _pocket_e() -> void:
	var jobs: Array = []
	_double(jobs, 3430, -110, 8, "M", TEAL, {"some": 0.7}, {"some": 0.6})
	_bays(jobs, Vector2(3430, 222), Vector2.RIGHT, Vector2.DOWN, 8, {"live": true, "some": 0.6})
	_trolleys(jobs, 3600, 146, 5)
	for k in 5:
		person(Vector2(rng.randf_range(3430, 3800), rng.randf_range(110, 180)))
	_put(jobs, true)


## Where the old way down was: a coffee house one drives through, food to eat in the car, bays, trees.
func _coffee() -> void:
	var jobs: Array = []
	_pave(jobs, _box(3110, 1372, 3520, 1900), Color(0.9, 0.82, 0.72, 0.8), 40.0)
	var lane := Kit2._round_rect(Vector2(3316, 1600), Vector2.RIGHT, Vector2.DOWN, 148.0, 132.0, 80.0)
	jobs.append(["poly_c", closed_(lane), 54.0, Color(0.36, 0.38, 0.44, 0.2)])
	for s: float in [-1.0, 1.0]:
		jobs.append(["poly_c", closed_(Kit2._round_rect(Vector2(3316, 1600), Vector2.RIGHT, Vector2.DOWN, 148.0 + 27.0 * s, 132.0 + 27.0 * s, 80.0 + 27.0 * s)), 1.8, Color(WHITE, 0.9)])
	for e: Array in [["suv", Vector2(3464, 1570), -PI * 0.5], ["hatch", Vector2(3464, 1672), -PI * 0.5], ["sedan", Vector2(3330, 1468), PI], ["classic", Vector2(3168, 1600), PI * 0.5]]:
		_car(jobs, e[0], e[1], e[2], Cars.PAINTS[chance.randi() % Cars.PAINTS.size()])
	_board_up(jobs, Vector2(3418, 1650), Color(0.4, 0.28, 0.22))
	for k in 5:
		_table(jobs, Vector2(3170 + k * 72, 1812), [TEAL, CREAM][k % 2])
	var post := Vector2(3150, 1420)
	Kit.stand(jobs, Ink._ob(post, Vector2.RIGHT, 22.0, 4.0), 128.0, func(pen) -> void:  # its sign: a cup
		pen.small_box(Ink._ob(post, Vector2.RIGHT, 4.0, 4.0), 0.0, 72.0, Ink.PLAIN, GREY, GREY, 1.4)
		pen.small_box(Ink._ob(post, Vector2.RIGHT, 30.0, 4.5), 70.0, 128.0, Ink.PLAIN, Color(0.36, 0.25, 0.2), Color(0.36, 0.25, 0.2), 1.8)
		_flat(pen, post + Vector2(-26, 5), post + Vector2(26, 5), 86.0, 125.0, CREAM)
		_flat(pen, post + Vector2(-9, 5.4), post + Vector2(9, 5.4), 91.0, 112.0, WHITE)
		_flat(pen, post + Vector2(-9, 5.6), post + Vector2(9, 5.6), 97.0, 106.0, TEAL)
		_flat(pen, post + Vector2(-11, 5.6), post + Vector2(11, 5.6), 112.0, 116.0, Color(0.36, 0.25, 0.2))
		_say(pen, "COFFEE", post + Vector2(0, 5.4), Vector2.RIGHT, 78.0, 10.0, WHITE, 0.11))
	_put(jobs, true)
	_block_of(3246, 1538, 3390, 1652, 46.0, Color(0.56, 0.4, 0.32), SAND, func(pen) -> void:
		_glazed(pen, 3254, 3382, 1652, 3.0, 28.0, 2)
		_signboard(pen, "COFFEE", Vector2(3318, 1652), 46.0, 32.0, 44.0, TEAL)
		for k in 5:
			pen.quad([Vector2(3250 + k * 27, 1653), Vector2(3277 + k * 27, 1653), Vector2(3277 + k * 27, 1668), Vector2(3250 + k * 27, 1668)], [31.0, 31.0, 25.0, 25.0], [Vector2.ZERO, Vector2(0.06, 0), Vector2(0.06, 0.08), Vector2(0, 0.08)], Ink.PLAIN, TEAL if k % 2 == 0 else CREAM, [0.05, 0.05, 0.1, 0.1]))
	jobs = []
	_double(jobs, 3140, 1990, 8, "N", ROSE, {"some": 0.55}, {"some": 0.6})
	_double(jobs, 3140, 2300, 8, "O", BLUE, {"some": 0.5}, {"some": 0.42})
	_trolleys(jobs, 3300, 2234, 4)
	var green := _lawn(jobs, _box(2900, 2520, 3500, 2740))
	_some(green, 9, func(at: Vector2) -> void: Kit.tree(jobs, at, rng.randf_range(20.0, 27.0), rng))
	_some(green, 4, func(at: Vector2) -> void: Kit.bench(jobs, at, rng.randf() * TAU, rng))
	for k in 8:
		person(Vector2(rng.randf_range(3130, 3500), [1930.0, 2230.0, 1870.0][k % 3]))
	_put(jobs, true)


# ---------------------------------------------------------------- north

## Behind the mall, where the goods come in: lorries backed to the docks, pallets, bins, cages, fork-lifts going to and fro.
func _yard_back() -> void:
	var jobs: Array = []
	_pave(jobs, _box(-410, -1042, 3440, -600), CONCRETE, 30.0)
	for k in 30:  # a dock each 92 px: its lines, its number, often a lorry
		var x := 10.0 + k * 92.0
		if x > 2300.0 and x < 2440.0:
			continue
		var y := -640.0 if x < 2330.0 else -580.0
		jobs.append(["poly_c", PackedVector2Array([Vector2(x - 34, y), Vector2(x - 34, y - 170)]), 3.0, Color(YELLOW, 0.95)])
		jobs.append(["poly_c", PackedVector2Array([Vector2(x + 34, y), Vector2(x + 34, y - 170)]), 3.0, Color(YELLOW, 0.95)])
		_ground_text(jobs, str(k + 1), Vector2(x, y - 190), Vector2.RIGHT, 20.0, Color(YELLOW, 0.95), 2.6)
		var luck := chance.randf()
		if luck < 0.42:
			_car(jobs, "lorry", Vector2(x, y - 88), -PI * 0.5, [RED, BLUE, GOLD, LEAF, WHITE, TEAL][chance.randi() % 6])
		elif luck < 0.54:
			_car(jobs, "van", Vector2(x, y - 62), -PI * 0.5, [WHITE, GOLD][chance.randi() % 2])
		elif luck < 0.8:
			_pallets(jobs, Vector2(x, y - 40))
	for k in 7:  # the skips, one for each kind of waste
		_skip(jobs, Vector2([170, 480, 790, 1950, 2200, 2450, 2680][k], -1012), [LEAF, BLUE, GREY, GOLD][k % 4])
	for k in 34:  # goods put down in rows down the middle of the yard
		var x := -330.0 + k * 108.0
		if k % 5 == 4:
			continue
		jobs.append(["poly_c", closed_(_box(x - 38, -838, x + 38, -786)), 2.0, Color(1, 1, 0.99, 0.7)])
		for j in rng.randi_range(1, 3):
			var at := Vector2(x - 24 + j * 24, -826 + (j % 2) * 24)
			if rng.randf() < 0.6:
				_pallets(jobs, at)
			else:
				_boxes(jobs, at - Vector2(8, 4), 3)
	for k in 6:  # cages on wheels, pushed together
		var x: float = [290.0, 600.0, 900.0, 2060.0, 2310.0, 2550.0][k]
		for j in 5:
			_cage(jobs, Vector2(x + j * 15, -1000))
	for k in 12:
		person(Vector2(rng.randf_range(-300, 3300), rng.randf_range(-1000, -850)))
	for k in 5:
		_tall_lamp(jobs, Vector2([110, 985, 1880, 2730, 3415][k], -1020))
	_put(jobs, true)
	for k in 3:
		var x := 420.0 + k * 1000.0
		loops.append(["forklift", [GOLD, Color(0.93, 0.56, 0.22), GOLD][k], PackedVector2Array([Vector2(x, -926), Vector2(x + 260, -928), Vector2(x + 520, -926), Vector2(x + 545, -890), Vector2(x + 520, -858), Vector2(x + 260, -856), Vector2(x, -858), Vector2(x - 24, -892)]), 46.0])
	jobs = []
	_bays(jobs, Vector2(-250, -955), Vector2.RIGHT, Vector2.UP, 7, {"live": true, "some": 0.7})
	_bays(jobs, Vector2(1010, -955), Vector2.RIGHT, Vector2.UP, 18, {"live": true, "some": 0.62})
	_bays(jobs, Vector2(2740, -955), Vector2.RIGHT, Vector2.UP, 14, {"live": true, "some": 0.58})
	_put(jobs, true)


## A tall cage on wheels that goods are brought in with.
func _cage(jobs: Array, at: Vector2) -> void:
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 6.0, 8.0), 28.0, func(pen) -> void:
		var q := Ink._ob(at, Vector2.RIGHT, 6.0, 8.0)
		pen.small_box(Ink._ob(at, Vector2.RIGHT, 5.0, 7.0), 2.0, 9.0 + rng.randf() * 10.0, Ink.PLAIN, [Color(0.82, 0.64, 0.45), GLASSY, GOLD][int(at.x) % 3], WHITE, 0.8)
		for p in q:
			pen.stroke(p, p, 0.0, 28.0, pen.across * 0.8, 0.0, Ink.NO_SIDE, Color(0.42, 0.46, 0.52), 0.0)
		for h: float in [10.0, 19.0, 28.0]:
			for k in 4:
				pen.line(q[k], q[(k + 1) % 4], h, h, 0.7, Color(0.42, 0.46, 0.52), 0.0))
	(jobs[-1] as Array).append("loose")


## Lorries waiting for their turn, in the corner by the warehouse.
func _lorry_park() -> void:
	var jobs: Array = []
	for k in 7:
		var y := -930.0 + k * 92.0
		jobs.append(["poly_c", PackedVector2Array([Vector2(3745, y - 44), Vector2(3950, y - 18)]), 2.6, Color(1, 1, 0.99, 0.85)])
		if k in [0, 1, 3, 4, 6]:
			_car(jobs, "tanker" if k == 4 else "lorry", Vector2(3846, y + 14), PI + 0.126, [BLUE, RED, LEAF, GOLD, TEAL, RED, WHITE][k])
	for k in 3:
		person(Vector2(3990, -960 + k * 220))
	_tall_lamp(jobs, Vector2(3990, -640))
	_put(jobs, true)


## Last of all, along the whole road: wherever there is bare ground beside it, a planted island or a lamp.
func _beside_road() -> void:
	var jobs: Array = []
	var put: Array = []
	var k := 8
	while k < way.size() - 8:
		for side: float in [-1.0, 1.0]:
			for far: float in [148.0, 250.0]:
				var at := _at(k) + _dir(k).orthogonal() * side * far
				if not Geometry2D.is_point_in_polygon(at, yard) or absf(at.y - STREET) < 130.0 or absf(at.x - WAY_IN) < 130.0 and at.y > 2400.0 and at.y < 3000.0:
					continue
				if put.any(func(p: Vector2) -> bool: return p.distance_to(at) < 215.0) or off_lap(at) < ROAD + 44.0:
					continue
				if zebras.any(func(z: int) -> bool: return _at(z).distance_to(at) < 210.0) or open_bays.any(func(b: Dictionary) -> bool: return (b["at"] as Vector2).distance_to(at) < 170.0):
					continue
				if paved.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(at, p)) or _near_edge(at, 62.0) or _near_paving(at, 60.0):
					continue
				if not (g.roadside._around(at, 74.0) as Array).is_empty():
					continue
				put.append(at)
				if put.size() % 3 == 2:
					_tall_lamp(jobs, at)
				else:
					_strip_of_green(jobs, at, _dir(k))
		k += 7
	_put(jobs, true)


func _near_edge(at: Vector2, far: float) -> bool:
	for j in yard.size():
		if Geometry2D.get_closest_point_to_segment(at, yard[j], yard[(j + 1) % yard.size()]).distance_squared_to(at) < far * far:
			return true
	return false


func _near_paving(at: Vector2, far: float) -> bool:
	for p: PackedVector2Array in paved:
		if not _bounds(p).grow(far).has_point(at):
			continue
		for j in p.size():
			if Geometry2D.get_closest_point_to_segment(at, p[j], p[(j + 1) % p.size()]).distance_squared_to(at) < far * far:
				return true
	return false


## An island that lies along the road: a kerb, grass, two trees, flowers.
func _strip_of_green(jobs: Array, at: Vector2, u: Vector2) -> void:
	var v := u.orthogonal()
	var q := PackedVector2Array()
	for e: Array in [[1.0, -PI * 0.5], [-1.0, PI * 0.5]]:
		for j in 9:
			var a := float(e[1]) + j * PI / 8.0
			q.append(at + u * 40.0 * float(e[0]) + (u * cos(a) + v * sin(a)) * 25.0)
	if Geometry2D.triangulate_polygon(q).is_empty():
		return
	jobs.append(["fill", q, Color(0.93, 0.92, 0.88, 1.0)])
	jobs.append(["fill", _largest(Geometry2D.offset_polygon(q, -4.5, Geometry2D.JOIN_ROUND)), Color(0.56, 0.74, 0.42, 0.6)])
	jobs.append(["poly_c", closed_(q), 1.6, Color(Kit.PENCIL, 0.85)])
	for e: float in [-1.0, 1.0]:
		Kit.tree(jobs, at + u * 27.0 * e, rng.randf_range(19.0, 25.0), rng, [0, 0, 1, 2, 4][rng.randi() % 5])
	for j in 5:
		jobs.append(["disc", at + u * rng.randf_range(-48, 48) + v * rng.randf_range(-15, 15), rng.randf_range(2.0, 3.4), [Color(0.93, 0.5, 0.56, 0.9), Color(0.98, 0.82, 0.4, 0.9), Color(1, 1, 1, 0.95)][j % 3]])


func _pallets(jobs: Array, at: Vector2) -> void:
	var tall := rng.randi_range(2, 5)
	var wrapped := rng.randf() < 0.5
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 13.0, 11.0), tall * 5.0 + (20.0 if wrapped else 0.0), func(pen) -> void:
		var wood := Color(0.8, 0.62, 0.43)
		for k in (1 if wrapped else tall):
			pen.small_box(Ink._ob(at, Vector2.RIGHT, 13.0, 11.0), k * 5.0, k * 5.0 + 4.0, Ink.PLAIN, wood, wood, 1.0)
		if wrapped:  # goods under film
			pen.small_box(Ink._ob(at, Vector2.RIGHT, 12.0, 10.0), 4.0, 26.0, Ink.PLAIN, Color(0.82, 0.88, 0.92), Color(0.88, 0.92, 0.95), 1.3)
			for k in 2:
				pen.level(at + Vector2(-12, 10.4), at + Vector2(12, 10.4), 11.0 + k * 8.0, 0.7)
		else:
			for k in 4:
				pen.line(at + Vector2(-13, -9 + k * 6), at + Vector2(13, -9 + k * 6), tall * 5.0 - 0.6, tall * 5.0 - 0.6, 0.8, Ink.INK, 0.0))
	(jobs[-1] as Array).append("loose")


func _skip(jobs: Array, at: Vector2, tint: Color) -> void:
	Kit.shadow(jobs, Ink._ob(at, Vector2.RIGHT, 40.0, 16.0), 22.0)
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 40.0, 16.0), 26.0, func(pen) -> void:
		pen.small_box(Ink._ob(at, Vector2.RIGHT, 40.0, 16.0), 2.0, 25.0, Ink.PLAIN, tint, Color(0.3, 0.32, 0.36), 1.8)
		for k in 7:
			pen.upright(at + Vector2(-36 + k * 12, 16.5), 2.0, 25.0, 0.9, Vector2.RIGHT)
		for k in 9:  # what is in it
			var p := at + Vector2(-32 + k * 8, (k % 3 - 1) * 7.0)
			_tile(pen, p, 6.0, 4.0, 25.4 + k % 2, [Color(0.82, 0.64, 0.45), WHITE, GREY, Color(0.82, 0.64, 0.45)][k % 4]))


## The first pocket of the north road: the lot's power, behind its fence.
func _substation() -> void:
	var jobs: Array = []
	var q := _lawn(jobs, _box(170, -1480, 830, -1070), 40.0)
	var yard_ := _box(330, -1400, 680, -1180)
	jobs.append(["fill", yard_, Color(0.82, 0.8, 0.77, 1.0)])
	for k in 3:
		var at := Vector2(400 + k * 104, -1300)
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 30.0, 20.0), 62.0, func(pen) -> void:
			pen.small_box(Ink._ob(at, Vector2.RIGHT, 30.0, 20.0), 0.0, 36.0, Ink.PLAIN, Color(0.62, 0.68, 0.64), GREY, 1.8, Ink.RIBS)
			for e: float in [-34.0, 34.0]:
				pen.small_box(Ink._ob(at + Vector2(e, 0), Vector2.RIGHT, 4.0, 16.0), 4.0, 32.0, Ink.PLAIN, Color(0.54, 0.6, 0.57), Color(0.54, 0.6, 0.57), 1.0)
			for e: float in [-16.0, 0.0, 16.0]:
				for j in 3:
					pen.drum(at + Vector2(e, 0), 4.6 - j, 36.0 + j * 7.0, 43.0 + j * 7.0, Color(0.66, 0.42, 0.34), Color(0.66, 0.42, 0.34), -pen.away, 0.9))
	for x: float in [366.0, 505.0, 644.0]:  # the frames the wires hang from
		Kit.stand(jobs, Ink._ob(Vector2(x, -1364), Vector2.RIGHT, 5.0, 5.0), 104.0, func(pen) -> void:
			for e: float in [-5.0, 5.0]:
				pen.stroke(Vector2(x + e, -1364), Vector2(x + e * 0.3, -1364), 0.0, 100.0, pen.across * 1.4, 0.0)
			for k in 6:
				pen.stroke(Vector2(x - 4.4 + k * 0.5, -1364), Vector2(x + 4.0 - k * 0.5, -1364), k * 16.0, k * 16.0 + 14.0, pen.across * 0.7, 0.0)
			if x < 640.0:
				for y: float in [78.0, 92.0]:
					pen.trace(PackedVector2Array([Vector2(x, -1364), Vector2(x + 46, -1364), Vector2(x + 93, -1364), Vector2(x + 139, -1364)]), [y, y - 9.0, y - 9.0, y], 0.8))
	for s: Array in [[yard_[0], yard_[1]], [yard_[1], yard_[2]], [yard_[2], yard_[3]], [yard_[3], yard_[0]]]:
		for part: Array in Kit.cut(s[0], s[1], 56.0):
			Kit.stand(jobs, PackedVector2Array([part[0], part[1], part[1] + Vector2.ONE, part[0] + Vector2.ONE]), 24.0, func(pen) -> void: pen.fence(part[0], part[1], 24.0, 18.0, 2))
	_some(q, 14, func(at: Vector2) -> void:
		if not Rect2(300, -1430, 410, 290).has_point(at):
			Kit.tree(jobs, at, rng.randf_range(18.0, 25.0), rng))
	_put(jobs, true)


## The second: a pond that takes the rain off all these roofs, reeds round it, ducks on it.
func _pond() -> void:
	var jobs: Array = []
	var q := _lawn(jobs, _box(2030, -1490, 2570, -1070), 60.0)
	var c := Vector2(2300, -1270)
	_water(jobs, c, Vector2(176, 108), 3)
	_some(q, 15, func(at: Vector2) -> void:
		if ((at - c) / Vector2(205, 138)).length() > 1.0:
			Kit.tree(jobs, at, rng.randf_range(19.0, 27.0), rng))
	for k in 3:
		Kit.bench(jobs, c + Vector2.from_angle(0.6 + k * 1.1) * Vector2(204, 134), 0.6 + k * 1.1, rng)
		person(c + Vector2.from_angle(1.0 + k * 1.1) * Vector2(214, 146))
	_put(jobs, true)
	for k in 5:
		moving.append(["duck", c + Vector2(-90 + k * 42, (k % 2) * 40.0 - 20.0), 0.0])
	for k in 4:
		moving.append(["butterfly", c + Vector2.from_angle(k * 1.6) * Vector2(210, 150), 4.0, [GOLD, ROSE, WHITE][k % 3]])


func _water(jobs: Array, c: Vector2, r: Vector2, seed_: int) -> void:
	var edge := PackedVector2Array()
	for k in 44:
		var a := k * TAU / 44.0
		edge.append(c + Vector2.from_angle(a) * r * (1.0 + 0.09 * sin(a * 3.0 + seed_) + 0.05 * sin(a * 5.0 + seed_ * 2.0)))
	var bank := _largest(Geometry2D.offset_polygon(edge, 9.0, Geometry2D.JOIN_ROUND))
	jobs.append(["fill", bank, Color(0.86, 0.79, 0.64, 1.0)])
	jobs.append(["fill", edge, Color(0.94, 0.96, 0.97, 1.0)])
	jobs.append(["fill", edge, Color(0.46, 0.7, 0.86, 0.7)])
	jobs.append(["poly_c", closed_(edge), 1.8, Color(Kit.PENCIL, 0.85)])
	for k in 3:
		var inner := _largest(Geometry2D.offset_polygon(edge, -12.0 - k * 15.0, Geometry2D.JOIN_ROUND))
		if inner.size() > 8:
			for j in 5:
				var from := (j * 9 + k * 5) % inner.size()
				var part := PackedVector2Array()
				for i in 6:
					part.append(inner[(from + i) % inner.size()])
				jobs.append(["poly_c", part, 1.0, Color(1, 1, 1, 0.8)])
	for k in 16:
		var at := edge[(k * 11) % edge.size()]
		Kit.prop(jobs, at, 26.0, Ink.THINGS, Ink.TUFT, Color(0.5, 0.66, 0.36))


# ---------------------------------------------------------------- west

## The hotel: ten floors of balconies, its door under a canopy, the pool before it.
func _hotel() -> void:
	var jobs: Array = []
	var q := _pave(jobs, _box(-1086, -6, -440, 528), PAVING, 40.0)
	_pave(jobs, _box(-430, 160, -30, 528), Color(0.84, 0.84, 0.86, 0.5), 24.0)
	for part: PackedVector2Array in Geometry2D.intersect_polygons(_box(-1070, 250, -600, 520), q):
		jobs.append(["fill", part, Color(0.5, 0.72, 0.38, 0.5)])
	var pool := Kit2._round_rect(Vector2(-830, 384), Vector2.RIGHT, Vector2.DOWN, 132.0, 56.0, 46.0)
	jobs.append(["fill", _largest(Geometry2D.offset_polygon(pool, 22.0, Geometry2D.JOIN_ROUND)), Color(0.96, 0.93, 0.86, 1.0)])
	jobs.append(["fill", pool, Color(0.95, 0.98, 0.99, 1.0)])
	jobs.append(["fill", pool, Color(0.32, 0.72, 0.88, 0.75)])
	jobs.append(["poly_c", closed_(pool), 2.2, Color(Kit.PENCIL, 0.9)])
	for k in 5:
		jobs.append(["poly_c", PackedVector2Array([Vector2(-930 + k * 46, 352), Vector2(-912 + k * 46, 357), Vector2(-894 + k * 46, 352)]), 1.4, Color(1, 1, 1, 0.9)])
		jobs.append(["poly_c", PackedVector2Array([Vector2(-918 + k * 46, 404), Vector2(-900 + k * 46, 409), Vector2(-882 + k * 46, 404)]), 1.4, Color(1, 1, 1, 0.9)])
	for k in 7:  # loungers, umbrellas between them
		for e: float in [-1.0, 1.0]:
			var at := Vector2(-960 + k * 43, 384 + 92 * e)
			if k % 3 == 2:
				_table(jobs, at, [TEAL, WHITE, GOLD][k % 3])
			else:
				Kit.stand(jobs, Ink._ob(at, Vector2.DOWN, 15.0, 6.0), 9.0, func(pen) -> void:
					pen.small_box(Ink._ob(at, Vector2.DOWN, 15.0, 6.0), 3.0, 6.0, Ink.PLAIN, WHITE, [WHITE, GLASSY][k % 2], 1.1)
					_plate(pen, [at + Vector2(-6, -8), at + Vector2(6, -8), at + Vector2(6, -16), at + Vector2(-6, -16)], [6.0, 6.0, 13.0, 13.0], WHITE, 1.0))
				(jobs[-1] as Array).append("loose")
	for k in 7:
		Kit.tree(jobs, Vector2(-1000 + k * 66, 500), rng.randf_range(20.0, 25.0), rng, 3)
	for k in 8:
		person(Vector2(-980 + rng.randf() * 300.0, 300.0 + (k % 2) * 166.0 + rng.randf_range(-8, 8)))
	_bays(jobs, Vector2(-420, 436), Vector2.RIGHT, Vector2.DOWN, 8, {"live": true, "some": 0.7})
	_bays(jobs, Vector2(-420, 270), Vector2.RIGHT, Vector2.UP, 8, {"some": 0.66})
	_car(jobs, "taxi", Vector2(-560, 262), 0.0, GOLD)
	_put(jobs, true)
	_big(_box(-1030, 30, -500, 178), 236.0, func(pen) -> void:
		var tint := Color(0.94, 0.88, 0.78)
		pen.box(_box(-1030, 30, -500, 178), 0.0, 236.0, Ink.PLAIN, tint, STONE, 3.2)
		for y in 9:
			var h := 34.0 + y * 21.0
			for k in 13:
				var x := -1018.0 + k * 39.6
				_flat(pen, Vector2(x, 178.6), Vector2(x + 30, 178.6), h + 2.0, h + 16.0, LIT if (k * 5 + y * 3) % 7 == 0 else Color(0.5, 0.64, 0.74))
				pen.upright(Vector2(x + 15, 179), h + 2.0, h + 16.0, 0.7, Vector2.RIGHT)
				_plate(pen, [Vector2(x - 2, 178), Vector2(x + 32, 178), Vector2(x + 32, 187), Vector2(x - 2, 187)], [h, h, h, h], WHITE, 0.8)
				_flat(pen, Vector2(x - 2, 187.2), Vector2(x + 32, 187.2), h, h + 7.0, [TEAL, WHITE][y % 2])
			for k in 3:  # its west end
				_flat(pen, Vector2(-1030.6, 48 + k * 42), Vector2(-1030.6, 74 + k * 42), h + 2.0, h + 16.0, Color(0.5, 0.64, 0.74))
		_felt(pen, -1030, 30, -500, 178, 236.0, STONE)
		_rim(pen, -1030, 30, -500, 178, 236.0, COPE)
		_roof_things(pen, -990, 70, -700, 84, 236.0, 4)
		_hut(pen, Vector2(-610, 104), 50.0, 32.0, 236.0)
		pen.drum(Vector2(-960, 130), 22.0, 236.0, 262.0, GREY, GREY, -pen.away, 1.8)
		_glazed(pen, -720, -560, 178, 2.0, 28.0, 2)
		_plate(pen, [Vector2(-740, 178), Vector2(-540, 178), Vector2(-540, 226), Vector2(-740, 226)], [34.0, 34.0, 32.0, 32.0], WHITE, 2.2)
		for x: float in [-732.0, -548.0]:
			pen.upright(Vector2(x, 222), 0.0, 32.0, 2.2, pen.across)
		_signboard(pen, "HOTEL", Vector2(-640, 226), 70.0, 30.0, 48.0, NAVY))


## The big market, and beside it those who sell out of the boots of their cars.
func _market_big() -> void:
	var jobs: Array = []
	_pave(jobs, _box(-648, 730, -24, 1408), Color(0.95, 0.9, 0.8, 0.85), 40.0)
	for row in 4:
		for k in 7:
			_stall(jobs, Vector2(-584 + k * 46, 792 + row * 78), rng.randf_range(-0.05, 0.05))
		for k in 6:
			person(Vector2(-590 + k * 52 + rng.randf() * 26.0, 832 + row * 78 + rng.randf_range(-5, 5)))
	for k in 3:  # big tents
		var c := Vector2(-200 + (k % 2) * 110, 800 + k * 98)
		Kit.stand(jobs, Ink._ob(c, Vector2.RIGHT, 42.0, 34.0), 62.0, func(pen) -> void:
			for e: Vector2 in [Vector2(-40, -32), Vector2(40, -32), Vector2(-40, 32), Vector2(40, 32)]:
				pen.upright(c + e, 0.0, 32.0, 1.8, pen.across)
			for j in 3:
				pen.small_box(Ink._ob(c + Vector2(-24 + j * 24, 14), Vector2.RIGHT, 10.0, 6.0), 0.0, 10.0, Ink.PLAIN, Color(0.82, 0.64, 0.45), [RED, GOLD, LEAF][j], 1.0)
			pen.pitched(Ink._ob(c, Vector2.RIGHT, 45.0, 37.0), 32.0, 28.0, [WHITE, ROSE, CREAM][k], 1.0, WHITE, 1.9, Ink.PLAIN))
		for j in 3:
			person(c + Vector2(-30 + j * 28, 50))
	for row in 2:  # boots open, a table behind each
		for k in 9:
			var at := Vector2(-590 + k * 62, 1180 + row * 136)
			var kind: String = ["hatch", "estate", "suv", "estate", "hatch"][(k + row * 2) % 5]
			_car(jobs, kind, at, -PI * 0.5, Cars.PAINTS[chance.randi() % Cars.PAINTS.size()], {"boot": true})
			var t := at + Vector2(0, 62)
			Kit.stand(jobs, Ink._ob(t, Vector2.RIGHT, 18.0, 7.0), 14.0, func(pen) -> void:
				for e: float in [-15.0, 15.0]:
					pen.upright(t + Vector2(e, 0), 0.0, 10.0, 1.0, pen.across)
				_plate(pen, [t + Vector2(-19, -7), t + Vector2(19, -7), t + Vector2(19, 7), t + Vector2(-19, 7)], [10.0, 10.0, 10.0, 10.0], [CREAM, TEAL, ROSE][k % 3], 1.2)
				for j in 5:
					pen.small_box(Ink._ob(t + Vector2(-14 + j * 7, (j % 2) * 5.0 - 2.5), Vector2.RIGHT, 2.4, 2.0), 10.0, 13.0 + j % 3 * 2.0, Ink.PLAIN, [RED, GOLD, BLUE, LEAF, WHITE][(j + k) % 5], WHITE, 0.6))
			(jobs[-1] as Array).append("loose")
			if k % 3 != 1:
				person(t + Vector2(rng.randf_range(-16, 16), 14))
	_put(jobs, true)
	moving.append(["balloons", Vector2(-60, 1130), 16.0])


## New cars in rows, all shining, under strings of little flags; the glass hall, one up on a ramp.
func _dealer() -> void:
	var jobs: Array = []
	_pave(jobs, _box(-1086, 1592, -440, 2166), Color(0.9, 0.9, 0.89, 1.0), 44.0)
	_pave(jobs, _box(-430, 1592, -24, 2166), PAVING, 30.0)
	var kinds := ["suv", "sedan", "hatch", "sport"]
	for row in 4:
		for k in 8:
			var at := Vector2(-1010 + k * 66, 1672 + row * 128)
			if Geometry2D.is_point_in_polygon(at, _clear(_box(-1086, 1592, -440, 2166), 0.0)):
				_car(jobs, kinds[row], at, -PI * 0.5 + 0.24, [RED, WHITE, BLUE, Color(0.46, 0.48, 0.53), GOLD, Color(0.27, 0.28, 0.33)][(k + row) % 6])
	for row in 3:
		var y := 1736.0 + row * 128.0
		for x: float in [-1040.0, -500.0]:
			Kit.stand(jobs, Ink._ob(Vector2(x, y), Vector2.RIGHT, 3.0, 3.0), 60.0, func(pen) -> void: pen.upright(Vector2(x, y), 0.0, 60.0, 1.5, pen.across))
		Kit.stand(jobs, Ink._ob(Vector2(-1036, y), Vector2.RIGHT, 2.0, 2.0), 59.0, func(pen) -> void:
			var last := Vector2(-1040, y)
			var lh := 58.0
			for j in range(1, 28):
				var now := Vector2(-1040 + j * 20, y)
				var nh := 58.0 - sin(fmod(j, 9.0) / 9.0 * PI) * 10.0
				pen.line(last, now, lh, nh, 0.6, Ink.INK, 0.0)
				_flat(pen, last + Vector2(6, 0), now - Vector2(6, 0), minf(lh, nh) - 8.0, minf(lh, nh) - 0.5, [RED, WHITE, BLUE][j % 3])
				last = now
				lh = nh)
	var ramp := Vector2(-130, 2040)
	Kit.stand(jobs, Ink._ob(ramp, Vector2.RIGHT, 46.0, 22.0), 44.0, func(pen) -> void:
		pen.small_box(Ink._ob(ramp, Vector2.RIGHT, 46.0, 22.0), 0.0, 17.0, Ink.PLAIN, GREY, STONE, 1.8)
		pen.level_at(17.0)
		Cars.draw(pen, "sport", ramp, PI - 0.15, GOLD, {"wing": true})
		pen.level_at(0.0))
	for k in 5:
		person(Vector2(-380 + k * 62, 1900 + (k % 2) * 30))
		_flagpole(jobs, Vector2(-400 + k * 78, 2136), 84.0, [RED, WHITE, BLUE][k % 3], 32.0)
	for k in 5:
		person(Vector2(-980 + k * 110, 1736 + (k % 3) * 128))
	_put(jobs, true)
	_block_of(-400, 1636, -60, 1840, 64.0, Color(0.9, 0.92, 0.94), STONE, func(pen) -> void:
		_flat(pen, Vector2(-392, 1840.6), Vector2(-68, 1840.6), 3.0, 40.0, Color(0.36, 0.5, 0.62))
		for k in 8:
			_flat(pen, Vector2(-389 + k * 40.6, 1840.8), Vector2(-352 + k * 40.6, 1840.8), 5.0, 38.0, Color(0.74, 0.87, 0.94))
			if k % 2 == 0:  # one behind the glass
				_flat(pen, Vector2(-384 + k * 40.6, 1841.0), Vector2(-356 + k * 40.6, 1841.0), 6.0, 13.0, [RED, BLUE, GOLD, WHITE][k / 2])
				_flat(pen, Vector2(-378 + k * 40.6, 1841.0), Vector2(-362 + k * 40.6, 1841.0), 13.0, 18.0, Color(0.3, 0.4, 0.5))
			pen.upright(Vector2(-391 + k * 40.6, 1841.2), 3.0, 40.0, 1.1, Vector2.RIGHT)
		_signboard(pen, "NEW CARS", Vector2(-230, 1840), 104.0, 43.0, 62.0, RED))


## Plain parking south of the dealer.
func _field_w() -> void:
	var jobs: Array = []
	_double(jobs, -470, 2240, 8, "P", LEAF, {"some": 0.7}, {"some": 0.64})
	_bays(jobs, Vector2(-466, 2690), Vector2.RIGHT, Vector2.UP, 12, {"some": 0.5})
	_bays(jobs, Vector2(-570, 2330), Vector2.DOWN, Vector2.LEFT, 8, {"live": true, "some": 0.6})
	for k in 4:  # bottles, paper, clothes, tins
		var at := Vector2(-62, 2462 + k * 42)
		var tint: Color = [LEAF, BLUE, WHITE, GOLD][k]
		Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 17.0, 17.0), 36.0, func(pen) -> void:
			pen.drum(at, 18.0, 0.0, 30.0, tint, tint, -pen.away, 1.8)
			pen.drum(at, 12.0, 30.0, 36.0, tint, tint, -pen.away, 1.2)
			pen.disc(at + Vector2(0, 0), 5.0, 36.3, Color(0.24, 0.25, 0.3)))
	_trolleys(jobs, -250, 2500, 5)
	for k in 8:
		person(Vector2(rng.randf_range(-460, -90), rng.randf_range(2470, 2560)))
	_tall_lamp(jobs, Vector2(-500, 2520))
	_tall_lamp(jobs, Vector2(-30, 2440))
	_put(jobs, true)


# ---------------------------------------------------------------- south

## Over the street: a row of ordinary shops.
func _shops_south() -> void:
	var jobs: Array = []
	_pave(jobs, _box(-640, 3288, 2686, 3400), PAVING, 20.0)
	for x in 26:
		var at := Vector2(-590 + x * 126, 3376)
		if off_lap(at) > 112.0:
			if x % 3 == 0:
				Kit.tree(jobs, at, rng.randf_range(19.0, 24.0), rng, 0)
			elif x % 3 == 1:
				_planter(jobs, at)
			else:
				Kit.bench(jobs, at, PI * 0.5, rng)
		for k in 2:
			person(Vector2(-600 + x * 126 + rng.randf() * 100.0, rng.randf_range(3322, 3358)))
	_put(jobs, true)
	var row := [[-620, 180, 84.0, Color(0.9, 0.82, 0.7), ["SPORTS", "BIKES", "PETS"]], [200, 900, 70.0, Color(0.82, 0.56, 0.44), ["BAKERY", "CHEMIST", "TEA", "FLOWERS"]],
		[930, 1800, 96.0, Color(0.86, 0.88, 0.9), ["PHONES", "TVS", "GAMES", "MUSIC"]], [1830, 2660, 78.0, Color(0.88, 0.74, 0.6), ["PIZZA", "NOODLES", "SHOES", "TOOLS"]]]
	for k in row.size():
		var e: Array = row[k]
		_block_of(e[0], 3056, e[1], 3288, e[2], e[3], [SAND, STONE, SLATE, SAND][k], func(pen) -> void:
			_shops(pen, float(e[0]) + 12.0, float(e[1]) - 12.0, 3288.0, e[4]), Ink.BRICK if k == 1 else Ink.PLAIN)


## The drive-in: a white screen on its scaffold, rows of cars before it, the hut with the popcorn.
func _drive_in() -> void:
	var jobs: Array = []
	_pave(jobs, _box(588, 3436, 1162, 3838), Color(0.8, 0.8, 0.8, 0.75), 44.0)
	var at := Vector2(875, 3470)
	Kit.shadow(jobs, Ink._ob(at, Vector2.RIGHT, 150.0, 6.0), 80.0)
	Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 150.0, 8.0), 168.0, func(pen) -> void:
		for k in 7:
			pen.upright(at + Vector2(-144 + k * 48, 0), 0.0, 166.0, 2.0, pen.across)
			if k < 6:
				for j in 2:
					pen.stroke(at + Vector2(-144 + k * 48, 0), at + Vector2(-96 + k * 48, 0), j * 18.0, j * 18.0 + 18.0, pen.across * 0.8, 0.0)
		_flat(pen, at + Vector2(-146, 4), at + Vector2(146, 4), 38.0, 166.0, NAVY)
		_flat(pen, at + Vector2(-139, 4.4), at + Vector2(139, 4.4), 44.0, 160.0, Color(0.93, 0.78, 0.55))  # the film: a road, hills, a sun going down
		_flat(pen, at + Vector2(-139, 4.6), at + Vector2(139, 4.6), 44.0, 82.0, Color(0.62, 0.42, 0.42))
		_round_up(pen, at + Vector2(44, 4.8), 92.0, 20.0, Color(0.96, 0.55, 0.3))
		pen.bold = true
		for tri: Array in [[[-139, 82], [-60, 82], [-102, 118]], [[-80, 82], [10, 82], [-34, 106]], [[60, 82], [139, 82], [108, 112]], [[-30, 44], [40, 44], [3, 82]]]:
			for q: Array in tri:
				pen._corner(at + Vector2(q[0], 5.0), float(q[1]), Vector2(0.1, 0.1), Ink.PLAIN, Color(0.42, 0.3, 0.38) if tri[0][1] == 82 else Color(0.3, 0.28, 0.34), 3.0, Ink.NO_SIDE)
		pen.bold = false
		pen.level(at + Vector2(-146, 5), at + Vector2(146, 5), 166.0, 2.0)
		pen.level(at + Vector2(-146, 5), at + Vector2(146, 5), 38.0, 2.0))
	for row in 3:
		for k in 8:
			var p := Vector2(684 + k * 54, 3600 + row * 94)
			if off_lap(p) > 150.0 and chance.randf() < 0.82:
				var c: Array = Cars.any(chance)
				if c[0] in ["camper", "van"]:
					c[0] = "sedan"
				_car(jobs, c[0], p, -PI * 0.5, c[1], {})
	var hut := Vector2(640, 3660)
	Kit.stand(jobs, Ink._ob(hut, Vector2.RIGHT, 20.0, 24.0), 48.0, func(pen) -> void:
		pen.small_box(Ink._ob(hut, Vector2.RIGHT, 18.0, 22.0), 0.0, 32.0, Ink.PLAIN, RED, WHITE, 1.8)
		_flat(pen, hut + Vector2(-13, 22.6), hut + Vector2(13, 22.6), 13.0, 27.0, LIT)
		pen.small_box(Ink._ob(hut, Vector2.RIGHT, 21.0, 25.0), 32.0, 36.0, Ink.PLAIN, WHITE, WHITE, 1.6))
	for k in 5:
		person(hut + Vector2(6 + k * 4, 38 + k * 12))
	_put(jobs, true)


## Learner drivers among their cones.
func _learners() -> void:
	var jobs: Array = []
	_pave(jobs, _box(-720, 3604, 400, 3960), Color(0.84, 0.85, 0.88, 0.6), 44.0)
	var s := PackedVector2Array()
	for k in 60:
		s.append(Vector2(-560 + k * 12.5, 3772 + sin(k * 0.21) * 70.0))
	for e: float in [-34.0, 34.0]:
		var side := PackedVector2Array()
		for k in s.size() - 1:
			side.append(s[k] + (s[k + 1] - s[k]).orthogonal().normalized() * e)
		jobs.append(["poly_c", side, 2.0, Color(1, 1, 0.99, 0.8)])
		for k in range(2, side.size(), 5):
			var at := side[k]
			Kit.stand(jobs, Ink._ob(at, Vector2.RIGHT, 5.0, 5.0), 16.0, func(pen) -> void: pen.round_cone(at, 6.0, 16.0))
			(jobs[-1] as Array).append("loose")
	_car(jobs, "hatch", s[14], (s[15] - s[14]).angle(), RED, {"learner": true})
	_car(jobs, "hatch", s[38], (s[39] - s[38]).angle(), WHITE, {"learner": true})
	for p: Vector2 in [Vector2(-600, 3690), Vector2(-574, 3694), Vector2(60, 3880), Vector2(230, 3700)]:
		person(p)
	_bays(jobs, Vector2(250, 3930), Vector2.RIGHT, Vector2.UP, 3, {"some": 0.6})
	var hut := Vector2(-640, 3860)
	Kit.stand(jobs, Ink._ob(hut, Vector2.RIGHT, 34.0, 18.0), 34.0, func(pen) -> void:
		pen.small_box(Ink._ob(hut, Vector2.RIGHT, 34.0, 18.0), 3.0, 32.0, Ink.PLAIN, CREAM, STONE, 1.8)
		_flat(pen, hut + Vector2(-26, 18.6), hut + Vector2(-8, 18.6), 13.0, 26.0, GLASSY)
		_flat(pen, hut + Vector2(6, 18.6), hut + Vector2(18, 18.6), 3.0, 26.0, BLUE))
	_put(jobs, true)


## The second lot: caravans and campers at one end, plain bays at the other.
func _caravans() -> void:
	var jobs: Array = []
	_bays(jobs, Vector2(1400, 3700), Vector2.RIGHT, Vector2.UP, 26, {"live": true, "some": 0.6})
	var green := _lawn(jobs, _box(1390, 3800, 2120, 4080), 40.0)
	for k in 6:
		var at := Vector2(1470 + k * 112, 3906 + (k % 2) * 70)
		var ang := -PI * 0.5 + rng.randf_range(-0.2, 0.2)
		jobs.append(["fill", Ink._ob(at + Kit.SUN * 7.0, Vector2.from_angle(ang), 46.0, 20.0), Color(0.12, 0.12, 0.16, 0.2)])
		if k % 2 == 0:
			_car(jobs, "camper", at, ang, CREAM)
		else:
			Kit.stand(jobs, Ink._ob(at, Vector2.from_angle(ang), 42.0, 18.0), 38.0, _caravan.bind(at, ang, [ROSE, TEAL, GOLD][k / 2]))
		_table(jobs, at + Vector2(50, 10), [RED, TEAL, GOLD][k % 3])
	_some(green, 5, func(at: Vector2) -> void: Kit.tree(jobs, at, rng.randf_range(20.0, 26.0), rng))
	_double(jobs, 2220, 3850, 10, "R", RED, {"some": 0.5}, {"some": 0.4})
	for k in 8:
		person(Vector2(rng.randf_range(1420, 2650), 3770))
	_tall_lamp(jobs, Vector2(2160, 3770))
	_tall_lamp(jobs, Vector2(1380, 3770))
	_put(jobs, true)


func _caravan(pen, at: Vector2, ang: float, tint: Color) -> void:
	var u := Vector2.from_angle(ang)
	for e: float in [-1.0, 1.0]:
		Cars._wheel(pen, at - u * 4.0 + u.orthogonal() * e * 18.2, u, u.orthogonal() * e, 6.5)
	pen.line(at + u * 40.0, at + u * 58.0, 8.0, 8.0, 1.8)
	Cars._crate(pen, at, ang, 0.0, 0.0, 41.0, 18.0, 6.0, 36.0, WHITE, 1.7)
	for e: float in [-1.0, 1.0]:
		var v := u.orthogonal() * e
		Cars._flat(pen, [at + u * 40.0 + v * 18.3, at - u * 40.0 + v * 18.3], 12.0, 17.0, tint, v.angle())
		for x: float in [22.0, -20.0]:
			Cars._flat(pen, [at + u * (x + 9.0) + v * 18.3, at + u * (x - 9.0) + v * 18.3], 21.0, 31.0, Color(0.5, 0.64, 0.74), v.angle())
	Cars._lid(pen, at, u, 10.0, -6.0, 8.0, 36.4, GLASSY)


## The park at the end of the road: a lake, a bowl for skaters, paths.
func _park_s() -> void:
	var jobs: Array = []
	var q := _lawn(jobs, _box(2904, 2998, 3600, 3660), 60.0)
	var c := Vector2(3330, 3190)
	var path := PackedVector2Array()
	for k in 41:
		path.append(Vector2(3240, 3330) + Vector2.from_angle(k * TAU / 40.0) * Vector2(268, 262))
	jobs.append(["poly_c", path, 24.0, Color(0.95, 0.9, 0.8, 1.0)])
	for s: float in [-1.0, 1.0]:
		var side := PackedVector2Array()
		for p in path:
			side.append(p + (p - Vector2(3240, 3330)).normalized() * 12.5 * s)
		jobs.append(["poly_c", side, 1.2, Color(Kit.PENCIL, 0.6)])
	_water(jobs, c, Vector2(132, 92), 5)
	var bowl := Vector2(3150, 3470)  # concrete, deeper ring on ring
	for k in 5:
		var ring := PackedVector2Array()
		for j in 40:
			var a := j * TAU / 40.0
			ring.append(bowl + Vector2.from_angle(a) * Vector2(104, 72) * (1.0 - k * 0.16) * (1.0 + 0.08 * sin(a * 2.0)))
		jobs.append(["fill", ring, Color(0.9, 0.9, 0.89, 1.0) if k == 0 else Color(0.4, 0.43, 0.5, 0.15)])
		jobs.append(["poly_c", closed_(ring), 2.2 if k == 0 else 0.8, Color(Kit.PENCIL, 0.9 if k == 0 else 0.4)])
	_some(q, 20, func(at: Vector2) -> void:
		if ((at - c) / Vector2(158, 120)).length() > 1.0 and ((at - bowl) / Vector2(128, 98)).length() > 1.0:
			Kit.tree(jobs, at, rng.randf_range(20.0, 28.0), rng))
	for k in 7:
		person(bowl + Vector2.from_angle(k * 0.9) * Vector2(118, 86))
		person(path[(k * 6) % path.size()])
	for k in 3:
		Kit.bench(jobs, path[(k * 13 + 4) % path.size()] + Vector2(0, 20), k * 2.0, rng)
	_put(jobs, true)
	for k in 4:
		moving.append(["duck", c + Vector2(-60 + k * 38, (k % 2) * 30.0 - 14.0), 0.0])
	flocks.append(Vector2(3000, 3240))
