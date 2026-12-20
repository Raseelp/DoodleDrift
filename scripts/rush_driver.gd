extends "res://scripts/driver.gd"
## The other car's hands on the open road (the checkpoint rush): driver.gd goes round a lap, this one learns the road as it is
## laid ahead of it. How fast it takes each bit is a clean drive in your own car (rush_road.gd par), a little slower.

const ENTRY := 14  # points before a bend it can already be sideways (it slides the speed off, it doesn't brake),
const FLICK := -0.34  # rad: the swing the other way that throws it in to a tight one
const TAIL := 8  # the last points of what it knows, which still change when more road comes
const KEYS := ["off", "ang", "kap", "ds"]

var g: Node  # rush.gd
var from_l := 0.0  # the road's length at its first point
var factor := 1.2  # how much longer than that clean drive it takes
var pts := PackedVector2Array()
var times := PackedFloat32Array()


func learn(game: Node, handling: Dictionary, at_len: float, slower: float) -> void:
	g = game
	hd = handling
	hands = {"soon": 0.46, "calm": 0.9, "still": 0.92}
	from_l = at_len
	factor = slower
	way = {"p": pts, "off": PackedFloat32Array(), "ang": PackedFloat32Array(), "kap": PackedFloat32Array(), "ds": PackedFloat32Array()}
	n = 0
	grow()


## The road that has been laid since it last looked.
func grow() -> void:
	var l0: float = g.lens[0]
	var had := pts.size()
	while true:
		var at := (from_l + pts.size() * STEP - l0) / 8.0
		var i := int(at)
		if i < 0 or i + 1 >= mini(g.road.size(), g.plan.par.size()):
			break
		pts.append((g.road[i] as Vector2).lerp(g.road[i + 1], at - i))
		times.append(lerpf(g.plan.par[i], g.plan.par[i + 1], at - i))
	var m := pts.size()
	if m == had or m < 30:
		return
	var off: PackedFloat32Array = way["off"]
	var ang: PackedFloat32Array = way["ang"]
	var kap: PackedFloat32Array = way["kap"]
	var ds: PackedFloat32Array = way["ds"]
	var a := maxi(0, had - TAIL)
	for one: PackedFloat32Array in [off, ang, kap, ds, g_turn, g_calm, g_slow, g_top, g_out, top_at, show]:
		one.resize(m)
	for q in range(a, m):
		var d := pts[mini(m - 1, q + 1)] - pts[maxi(0, q - 1)]
		off[q] = 0.0
		ang[q] = d.angle()
		ds[q] = STEP
		g_turn[q] = 1.0
		g_calm[q] = 1.0
		g_slow[q] = 1.0
		g_top[q] = 1.0
		g_out[q] = 0.0
	for q in range(a, m):
		kap[q] = wrapf(ang[mini(m - 1, q + 3)] - ang[maxi(0, q - 3)], -PI, PI) / (STEP * float(mini(m - 1, q + 3) - maxi(0, q - 3)))
		var dt := maxf(0.005, times[mini(m - 1, q + 1)] - times[maxi(0, q - 1)])
		top_at[q] = minf(hd["SPEED"], STEP * (mini(m - 1, q + 1) - maxi(0, q - 1)) / dt / factor)
	way = {"p": pts, "off": off, "ang": ang, "kap": kap, "ds": ds}
	n = m
	_drifts(clampi(a - 110, maxi(0, k + 4), m))


## How far out its tail is to be from point `a` on: one long drift for each bend, held at one angle from well before it, where it
## comes in too fast, to where the road is straight again; into a tight one it is thrown by a swing the other way. (As driver.gd
## _angles goes round a lap.)
func _drifts(a: int) -> void:
	var kap: PackedFloat32Array = way["kap"]
	var bend := 1.0 / 560.0
	while a < n and a > 0 and absf(kap[a]) > bend and a > k + 4:  # (not from the middle of a bend)
		a -= 1
	var flat := PackedFloat32Array()
	flat.resize(n - a)
	var q := a
	while q < n:
		if absf(kap[q]) <= bend:
			q += 1
			continue
		var right := signf(kap[q])
		var end := q
		var turn := 0.0
		while end < n and kap[end] * right > bend:
			turn += absf(kap[end]) * STEP
			end += 1
		if turn > 0.25:
			var deep := deg_to_rad(lerpf(32.0, 55.0, smoothstep(0.25, 1.3, turn)) + 8.0 * smoothstep(1.7, 2.6, turn))
			var from := q - 4
			while from > q - ENTRY and from > a and top_at[from - 1] > top_at[from] + 0.5:
				from -= 1
			from = maxi(a, from)
			var free := from - 6 > a
			for i in range(maxi(a, from - 9), from):
				free = free and flat[i - a] == 0.0
			for i in range(from, maxi(from, end - 2)):
				flat[i - a] = right * minf(DEEPEST, deep)
			if free and turn > 1.1:
				for i in range(from - 5, from):
					flat[i - a] = right * FLICK
		q = end
	for i in range(1, n - a):  # (two bends the same way, close together: one drift)
		if flat[i] == 0.0 and flat[i - 1] != 0.0:
			for e in range(1, 14):
				if i + e < n - a and flat[i + e] != 0.0:
					if flat[i + e] * flat[i - 1] > 0.0:
						flat[i] = flat[i - 1]
					break
	for i in range(a, n):
		var sum := 0.0
		var w := 0
		for e in range(-2, 3):
			if i + e >= a and i + e < n:
				sum += flat[i + e - a]
				w += 1
		sum /= w
		var need := asin(clampf(top_at[i] * kap[i] / float(hd["FLOW_TURN"]), -0.9, 0.9))
		show[i] = need if need * sum > 0.0 and absf(need) > absf(sum) else sum


## How much road it still has in front of it, px.
func left() -> float:
	return (n - k) * STEP


## The road's length where it is.
func at_length() -> float:
	return from_l + come() * STEP
