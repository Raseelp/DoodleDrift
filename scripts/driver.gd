extends RefCounted
## A rival at the wheel. It has the car a player has (vehicles.gd: the same swing, the same turning in a drift), but steadier
## hands: it throws its tail out on the way in to a bend, so that the slide itself takes the speed off, holds it there as deep as
## the bend is worth (a hairpin the deepest) and catches it on the way out. On a straight it drives straight. It follows one way
## round the lap (lines/<map>/path.json, tools/race_path.py), moves over for other cars, and a knock is simply steered out of.
## Nothing is drawn here (rival.gd does that).

const Vehicles = preload("res://scripts/vehicles.gd")
const SOAKED := preload("res://scripts/rush_sky.gd").SOAKED
## Tyres wet from a puddle (hydrants.gd), yours and everybody's, times what they do dry: how the drift bends the line, what pulls the tail
## round, what steadies it, what the drift costs in speed; and how many degrees deeper it goes. (Tried on the city's laps: about a fifth
## faster than on dry tyres, and into the walls no more often.)
const SPLASHED := {"FLOW_TURN": 1.3, "SPRING": 1.2, "DAMP": 1.4, "SCRUB": 0.55, "deeper": 5.0}
const SPLASHED_TOP := 1.12  # and how much quicker a driver goes through a bend for it
const STEP := 14.0  # px between the points of a lap
const DEEPEST := 1.12  # rad: the furthest it lets the tail out
const ROOM := 62.0  # px from the road's middle it keeps within
const APART := 44.0  # px between the middles of two cars side by side
const BRAKE := 200.0  # px/s a slide takes off a second, coming in to a bend
const BEND := 0.82  # (the sine of) the angle that has to turn it, at most
const SWEEP := 650.0  # px: a bend wider than this round is none: it isn't drifted
const CARRY := 1.22  # how much quicker it is on a straight than in a tight bend, when it isn't giving all it has
const SLACK := 0.25  # rad/s it can turn by its steering alone, whatever its tail does
## Each one's hands. soon: s ahead it steers. calm: how far ahead it gathers itself up, s. still: how settled its tail is (1: no
## swinging back at all): the better the car, the smoother. laps: s round the city that is a good lap in it, and the
## best it is asked for (what holding back is worked out from).
const HANDS := {
	"datsun": {"soon": 0.50, "calm": 0.95, "still": 0.80, "laps": [99.9, 98.4]},
	"pickup": {"soon": 0.50, "calm": 1.00, "still": 0.80, "laps": [100.4, 98.5]},
	"evo": {"soon": 0.44, "calm": 0.88, "still": 0.90, "laps": [85.2, 83.3]},
	"s14": {"soon": 0.44, "calm": 0.88, "still": 0.90, "laps": [81.2, 79.1]},
	"r34": {"soon": 0.44, "calm": 0.88, "still": 0.95, "laps": [82.9, 81.0]},
	"mustang": {"soon": 0.44, "calm": 0.88, "still": 0.95, "laps": [78.8, 76.8]},
	"buggy": {"soon": 0.42, "calm": 0.88, "still": 1.0, "laps": [71.1, 69.2]},
	"polestar": {"soon": 0.44, "calm": 0.88, "still": 1.0, "laps": [79.9, 77.7]},
	"shelby": {"soon": 0.42, "calm": 0.88, "still": 1.0, "laps": [66.8, 65.1]},
}

## How long a lap of each map is against the city's (timed with tools/racing_line.gd: much the same for every car, but for the village with its snow and ice).
const ROUND := {"city": 1.0, "airport": 1.0, "mall": 1.14,
	"winter": {"datsun": 1.22, "pickup": 1.243, "evo": 1.209, "s14": 1.257, "r34": 1.206, "mustang": 1.232, "buggy": 1.297, "polestar": 1.266, "shelby": 1.281}}

## How much longer a lap takes on a soaked road (tools/wet_laps.gd). The winter village has snow, never rain.
const WET := {
	"city": {"datsun": 1.033, "pickup": 1.035, "evo": 1.030, "s14": 1.031, "r34": 1.027, "mustang": 1.026, "buggy": 1.020, "polestar": 1.030, "shelby": 1.029},
	"airport": {"datsun": 1.031, "pickup": 1.033, "evo": 1.031, "s14": 1.028, "r34": 1.029, "mustang": 1.026, "buggy": 1.018, "polestar": 1.028, "shelby": 1.030},
	"mall": {"datsun": 1.028, "pickup": 1.029, "evo": 1.034, "s14": 1.031, "r34": 1.035, "mustang": 1.033, "buggy": 1.016, "polestar": 1.030, "shelby": 1.037},
}

static var _ways := {}  # map -> the way round it, worked out once: {off, p, ang, kap, ds}

var hd: Dictionary
var pos := Vector2.ZERO
var vdir := 0.0  # the way it travels
var heading := 0.0  # and the way it points
var speed := 0.0
var slip := 0.0
var slide := Vehicles.new_slide()
var side := 0  # which way it steers (0: straight on)
var shove := Vector2.ZERO  # what a knock throws it aside with, dying away (as drift.gd's)
var lap := 0  # how many times it has come round
var k := 0  # the point of the way it is at, laps and all
var far := 0.0  # and how far past it
var ease := 1.0  # its speed, against what it could (race.gd: waiting a little for you)
var stopping := false  # out of the race: it rolls to a stop at the side
var lane := 0.0  # px it keeps to the right of its way, for another car
var lane_to := 0.0
var held_to := INF  # no quicker than this: there is a car in front
var way := {}
var n := 0
var top_at := PackedFloat32Array()  # how fast it wants to be at each point
var show := PackedFloat32Array()  # and how far out its tail is to be there
var hands: Dictionary
# the ground at each point, against a dry road (winter_land.gd GRIP): how hard it turns, how much further the tail comes round
# (degrees), how soon that settles, how much a slide slows it, and its speed
var g_turn := PackedFloat32Array()
var g_out := PackedFloat32Array()
var g_calm := PackedFloat32Array()
var g_slow := PackedFloat32Array()
var g_top := PackedFloat32Array()
var ask := 0.0  # the angle it is asking for
var off_by := 0.0  # px right of its way


## [a good lap, the best one] of `car` round `map`, s.
static func laps(car: String, map: String, soaked := false) -> Array:
	var as_long: float = ROUND[map][car] if ROUND[map] is Dictionary else ROUND[map]
	if soaked and WET.has(map):
		as_long *= float(WET[map][car])
	return (HANDS[car]["laps"] as Array).map(func(s: float) -> float: return s * as_long)


## `car` as the game drives it: hd as drift.gd _quicken leaves it. `lap`: s it is to take for a lap (0: as little as it can).
## `ground`: what the road is like at each point ([]: dry all the way). `carry`: how much quicker it is on a straight than in
## a tight bend, for that same lap. False if there is no way round this map.
func setup(handling: Dictionary, map: String, car: String, points: PackedVector2Array, lap_s := 0.0, ground := [], carry := CARRY) -> bool:
	hd = handling
	hands = HANDS[car]
	if not _ways.has(map) or (_ways[map]["off"] as PackedFloat32Array).size() != points.size():
		if not _read(map, points):
			return false
	way = _ways[map]
	n = points.size()
	if ground.is_empty():
		for one: PackedFloat32Array in [g_turn, g_calm, g_slow, g_top]:
			one.resize(n)
			one.fill(1.0)
		g_out.resize(n)
		g_out.fill(0.0)
	else:
		g_turn = ground[0]
		g_out = ground[1]
		g_calm = ground[2]
		g_slow = ground[3]
		g_top = ground[4]
	return _pace(lap_s, carry)


func _pace(lap_s: float, carry: float) -> bool:
	var least := _speeds(INF)
	lap_s *= 1.008  # (it is that much quicker than worked out)
	if lap_s > least:
		var bend := float(hd["SPEED"]) / CARRY  # (the speed it keeps to in a tight bend, found by trying)
		for q in 8:
			bend *= _speeds(bend, carry) / lap_s
		_speeds(bend, carry)
	_angles()
	return true


# the same on a soaked road, for a race that gets wet: it goes from one to the other as the road does
var wet := 0.0  # how wet the road is now (0..1)
var slides := 0.0  # how wet a puddle has left its tyres (0..1)
var top_wet := PackedFloat32Array()  # ([]: it never rains here)
var show_wet := PackedFloat32Array()


## Works out the soaked lap too, of `lap_s` s. (After setup.)
func soak(lap_s: float, carry := CARRY) -> void:
	var dry := [g_turn, g_out, g_calm, g_slow, g_top, top_at, show]
	g_turn = _more(g_turn, SOAKED[0], 0.0)
	g_out = _more(g_out, 1.0, SOAKED[1])
	g_calm = _more(g_calm, SOAKED[2], 0.0)
	g_slow = _more(g_slow, SOAKED[3], 0.0)
	g_top = _more(g_top, SOAKED[4], 0.0)
	top_at = PackedFloat32Array()
	show = PackedFloat32Array()
	_pace(lap_s, carry)
	top_wet = top_at
	show_wet = show
	g_turn = dry[0]
	g_out = dry[1]
	g_calm = dry[2]
	g_slow = dry[3]
	g_top = dry[4]
	top_at = dry[5]
	show = dry[6]


static func _more(of: PackedFloat32Array, times: float, plus: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(of.size())
	for q in of.size():
		out[q] = of[q] * times + plus
	return out


## A number of the lap, on the road as wet as it is now.
func _now(dry: PackedFloat32Array, soaked: PackedFloat32Array, q: int) -> float:
	q = posmod(q, n)
	return lerpf(dry[q], soaked[q], wet) if wet > 0.0 and not soaked.is_empty() else dry[q]


static func _read(map: String, points: PackedVector2Array) -> bool:
	var path := "res://lines/%s/path.json" % map
	if not FileAccess.file_exists(path):
		return false
	var off := PackedFloat32Array(JSON.parse_string(FileAccess.get_file_as_string(path))["off"])
	var m := points.size()
	if off.size() != m:
		return false
	var p := PackedVector2Array()
	for q in m:
		p.append(points[q] + (points[(q + 1) % m] - points[(q - 1 + m) % m]).normalized().rotated(PI * 0.5) * off[q])
	var ang := PackedFloat32Array()
	var ds := PackedFloat32Array()
	for q in m:
		var d := p[(q + 1) % m] - p[(q - 1 + m) % m]
		ang.append(d.angle())
		ds.append(d.length() * 0.5)
	var raw := PackedFloat32Array()
	for q in m:
		raw.append(wrapf(ang[(q + 1) % m] - ang[(q - 1 + m) % m], -PI, PI) / (2.0 * ds[q]))
	var kap := PackedFloat32Array()
	for q in m:  # (evened out over a car's length or so)
		var sum := 0.0
		var w := 0.0
		for e in range(-4, 5):
			var one := 0.5 + 0.5 * cos(PI * e / 5.0)
			sum += raw[(q + e + m) % m] * one
			w += one
		kap.append(sum / w)
	_ways[map] = {"off": off, "p": p, "ang": ang, "kap": kap, "ds": ds}
	return true


## How fast it wants to be all the way round: what a bend lets it hold, and no more than `most` there (a little more where it is
## straighter), slowing down in time for it, and as it can pull away out of it. Returns how long a lap that makes, s.
func _speeds(most: float, carry := CARRY) -> float:
	var kap: PackedFloat32Array = way["kap"]
	var ds: PackedFloat32Array = way["ds"]
	top_at.resize(n)
	for q in n:
		var k_ := maxf(absf(kap[q]), 0.00001)
		top_at[q] = minf(float(hd["SPEED"]) * g_top[q], minf(BEND * float(hd["FLOW_TURN"]) * g_turn[q] / k_, most * lerpf(carry, 1.0, smoothstep(0.0, 0.005, k_))))
	for q in range(n * 2 - 1, -1, -1):
		var next := top_at[(q + 1) % n]
		top_at[q % n] = minf(top_at[q % n], sqrt(next * next + 2.0 * BRAKE * g_slow[q % n] * ds[q % n]))
	var v := top_at[n - 1]
	var sum := 0.0
	for q in n * 2:
		var i := q % n
		var dt := ds[i] / maxf(v, 60.0)
		v = minf(top_at[i], v + _pull(v) * dt)
		if q >= n:
			sum += dt
	return sum


## How quickly it picks up speed (timed_map.gd _move).
func _pull(v: float) -> float:
	return hd["ACCEL"] if v < hd["STRONG_PULL"] else (float(hd["SPEED"]) - v) * 0.45


## How far out its tail is to be all the way round: for each bend one angle, from where it starts to slow down for it to its end.
func _angles() -> void:
	var kap: PackedFloat32Array = way["kap"]
	var ds: PackedFloat32Array = way["ds"]
	var flat := PackedFloat32Array()
	flat.resize(n)
	var from := 0
	while absf(kap[from]) > 1.0 / SWEEP and from < n - 1:  # (not in the middle of a bend)
		from += 1
	var own := clampf(float(hd["FLOW_ANGLE"][1]) + 4.0, 50.0, 58.0)  # (a car that likes to hang out does it here too)
	var q := from
	while q < from + n:
		if absf(kap[q % n]) <= 1.0 / SWEEP:
			q += 1
			continue
		var right := signf(kap[q % n])
		var end := q
		var turn := 0.0
		while end < from + n and kap[end % n] * right > 1.0 / SWEEP:
			turn += absf(kap[end % n]) * ds[end % n]
			end += 1
		if turn > 0.3:
			var deep := deg_to_rad(lerpf(24.0, own, smoothstep(0.3, 1.5, turn)) + 7.0 * smoothstep(1.9, 2.8, turn))
			var start_ := q - 2
			while start_ > q - 12 and top_at[posmod(start_ - 1, n)] > top_at[posmod(start_, n)] + 0.5 and flat[posmod(start_ - 3, n)] == 0.0:
				start_ -= 1
			for i in range(start_, end - 2):
				flat[posmod(i, n)] = right * minf(DEEPEST, deep + deg_to_rad(g_out[posmod(i, n)]))
		q = end
	q = 0
	while q < n:  # (two bends the same way, close together: one drift)
		if flat[q] != 0.0 and flat[(q + 1) % n] == 0.0:
			for e in range(2, 16):
				var next := flat[(q + e) % n]
				if next != 0.0:
					if next * flat[q] > 0.0:
						for i in range(1, e):
							flat[(q + i) % n] = lerpf(flat[q], next, float(i) / e) * 0.85
					break
		q += 1
	show.resize(n)
	for i in n:  # (let out and caught over a few points, and never less than the bend needs)
		var sum := 0.0
		for e in range(-3, 4):
			sum += flat[posmod(i + e, n)]
		sum /= 7.0
		var need := asin(clampf(top_at[i] * kap[i] / (float(hd["FLOW_TURN"]) * g_turn[i]), -0.9, 0.9))
		show[i] = need if need * sum > 0.0 and absf(need) > absf(sum) else sum


## Put on the grid, standing, `behind` points before the line.
func start(p: Vector2, facing: float, behind := 17) -> void:
	pos = p
	vdir = facing
	heading = facing
	speed = 0.0
	slip = 0.0
	slide = Vehicles.new_slide()
	side = 0
	shove = Vector2.ZERO
	lap = 0
	k = -behind
	ask = 0.0
	ease = 1.0
	stopping = false
	held_to = INF
	_where()
	lane = off_by  # (it moves over to its way bit by bit)
	lane_to = 0.0


## The nearest point of the way, looked for round where it was.
func _where() -> void:
	var p: PackedVector2Array = way["p"]
	var best := INF
	var to := k
	for q in range(k - 3, k + 9):
		var d := p[posmod(q, n)].distance_squared_to(pos)
		if d < best:
			best = d
			to = q
	k = to
	if best > 200.0 * 200.0:  # (thrown right off it: further on, if it comes back to it there)
		for q in range(to, to + 60, 2):
			var d := p[posmod(q, n)].distance_squared_to(pos)
			if d < best:
				best = d
				k = q
	var i := posmod(k, n)
	var on := pos - p[i]
	var a: float = way["ang"][i]
	far = clampf(on.dot(Vector2.from_angle(a)) / float(way["ds"][i]), -1.0, 1.0)
	a += float(way["kap"][i]) * far * float(way["ds"][i])
	off_by = on.dot(Vector2.from_angle(a + PI * 0.5))
	lap = maxi(lap, floori(float(k) / n))


## How far it has come, in points of the lap, laps and all.
func come() -> float:
	return k + far


## Where it makes for when it is off its way.
func home_to() -> Vector2:
	return way["p"][posmod(k + 10, n)]


## Back on its way where it left it, rolling (race.gd: when it can't get there by itself).
func put_back() -> void:
	pos = way["p"][posmod(k, n)]
	vdir = way["ang"][posmod(k, n)]
	heading = vdir
	speed = minf(speed, 120.0)
	slide = Vehicles.new_slide()
	shove = Vector2.ZERO
	ask = 0.0
	lane = 0.0
	_where()


## How far right of the road's middle it is, px.
func wide() -> float:
	return off_by + float(way["off"][posmod(k, n)])


## The other cars, [how far each has come, how far right of the middle, speed]: round the nearest one that is in the way, on the
## side with more room, and clear of one alongside.
func mind(others: Array) -> void:
	var off: float = way["off"][posmod(k, n)]
	var me := wide()
	var want := off
	var near := INF
	held_to = INF
	for o: Array in others:
		var d := (float(o[0]) - come()) * STEP
		if d < -80.0 or d > 230.0 or absf(d) > near:
			continue
		var its: float = o[1]
		if d > 80.0 and (float(o[2]) > speed + 15.0 or absf(off + lane - its) > APART and absf(me - its) > APART):
			continue  # (getting away, or not in the way)
		near = absf(d)
		var go_right := me >= its
		if its + APART > ROOM:
			go_right = false
		elif its - APART < -ROOM:
			go_right = true
		want = maxf(off, its + APART) if go_right else minf(off, its - APART)
		if d > 0.0 and d < 105.0 and absf(me - its) < 34.0:  # (right behind it, and no way past yet)
			held_to = maxf(60.0, float(o[2]) - 8.0)
	lane_to = clampf(want, -ROOM, ROOM) - off


func step(delta: float) -> void:
	_where()
	if stopping:
		lane_to = (60.0 if wide() >= 0.0 else -60.0) - float(way["off"][posmod(k, n)])
	lane += clampf((lane_to - lane) * (1.0 - exp(-delta * 1.8)), -70.0 * delta, 70.0 * delta)
	# the angle to ask for: what the way ahead bends by, and back to it gently
	var kap: PackedFloat32Array = way["kap"]
	var i := posmod(k, n)
	var ahead := come() + speed * float(hands["soon"]) / STEP
	var j := floori(ahead)
	var bend := lerpf(kap[posmod(j, n)], kap[posmod(j + 1, n)], ahead - j)
	var turned := wrapf(vdir - float(way["ang"][i]) - kap[i] * far * float(way["ds"][i]), -PI, PI)
	var reach := maxf(110.0, speed * float(hands["calm"]))
	var back := -clampf(off_by - lane, -80.0, 80.0) / (reach * reach) - 1.6 * sin(turned) / reach
	back -= signf(wide()) * clampf(absf(wide()) - ROOM - 4.0, 0.0, 40.0) * 3.0 / (reach * reach)  # (pressed out to the edge: firmer)
	# thrown right off its way: it makes straight for it, a little further on
	var astray := smoothstep(90.0, 160.0, absf(off_by - lane))
	var home := clampf(3.0 * wrapf((home_to() - pos).angle() - vdir, -PI, PI), -3.0, 3.0)
	var turns := float(hd["FLOW_TURN"]) * g_turn[i] * lerpf(1.0, SOAKED[0], wet) * lerpf(1.0, SPLASHED["FLOW_TURN"], slides)
	var grip := turns * maxf(0.15, minf(1.0, speed / 150.0))
	var most := sin(DEEPEST)
	var want := asin(clampf(lerpf(speed * (bend + back), home, astray) / grip, -most, most)) * smoothstep(0.0, 90.0, speed)  # (what it needs)
	var out := lerpf(_now(show, show_wet, j), _now(show, show_wet, j + 1), ahead - j) * smoothstep(60.0, 170.0, speed) * (1.0 - astray)  # (and what it likes)
	out = clampf(out + signf(out) * deg_to_rad(SPLASHED["deeper"]) * slides * smoothstep(0.1, 0.4, absf(out)), -DEEPEST, DEEPEST)
	var way_out := signf(out)
	want = lerpf(want, way_out * maxf(absf(out), want * way_out), smoothstep(0.0, 0.3, absf(out)) * (1.0 - smoothstep(0.25, 0.6, -want * way_out)))
	ask += (want - ask) * (1.0 - exp(-delta / 0.08))
	side = 0 if absf(ask) < 0.1 else (1 if ask > 0.0 else -1)
	# the car: drift.gd _steer and vehicles.gd slide_step, the tail caught as it comes back. A tail further out than the bend needs
	# slides on: it turns as the road does, never more than that angle could turn it
	var go := come() + speed * 0.05 / STEP
	j = floori(go)
	var turn := speed * (lerpf(kap[posmod(j, n)], kap[posmod(j + 1, n)], go - j) + back)
	turn = lerpf(turn, home, astray)
	var b := wrapf(heading - vdir, -PI, PI)
	var w: float = slide["w"]
	var spring: float = float(hd["SPRING"]) * lerpf(1.0, SPLASHED["SPRING"], slides)
	var damp := maxf(hd["DAMP"], 2.0 * float(hands["still"]) * sqrt(spring)) * lerpf(1.0, g_calm[i] * lerpf(1.0, SOAKED[2], wet), 0.5) * lerpf(1.0, SPLASHED["DAMP"], slides)
	var m := maxi(1, ceili(delta * 120.0))
	var dt := delta / m
	for q in m:
		w += ((ask - b) * spring - w * damp) * dt
		b = clampf(b + w * dt, -1.25, 1.25)
		var can := turns * sin(b)
		vdir += clampf(turn, minf(0.0, can) - SLACK, maxf(0.0, can) + SLACK) * minf(1.0, speed / 150.0) * dt
	slide["b"] = b
	slide["w"] = w
	heading = vdir + b
	slip = absf(b)
	# its speed: up to what it wants here, or down to it by sliding
	var to := 0.0 if stopping else minf(_now(top_at, top_wet, k + 1) * ease * lerpf(1.0, SPLASHED_TOP, slides), held_to)
	to = minf(to, lerpf(hd["SPEED"], 170.0, astray))
	if speed < to:
		speed = minf(speed + _pull(speed) * delta, to)
	else:
		speed = maxf(to, speed - BRAKE * g_slow[i] * lerpf(1.0, SOAKED[3], wet) * lerpf(1.0, SPLASHED["SCRUB"], slides) * delta)
	pos += (Vector2.from_angle(vdir) * speed + shove) * delta
	if shove != Vector2.ZERO:
		shove *= exp(-delta * 7.0)
		if shove.length_squared() < 4.0:
			shove = Vector2.ZERO
