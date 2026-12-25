extends RefCounted
## How a car breaks (crash_view.gd), stepped. In metres, the ground is y = 0. The car is a body with a weight that turns about all three axes: it
## stands on four springs, its tyres hold sideways and roll forwards, and its metal gives way as it is pushed in. Round it stands whatever is
## there (`things`), and off the road the ground is soft: sliding sideways the wheels dig themselves in, and it trips over them.
## Nothing here is played back: speed, direction and the spot decide what gives way, how it turns, rolls or bounces, and where the parts fly.

const FIRM := {"bumper_f": 7.0, "bumper_r": 7.0, "mirror_l": 5.5, "mirror_r": 5.5, "wing": 9.0, "bonnet": 13.0, "boot": 13.0, "door_l": 13.0, "door_r": 13.0,
	"wheel_fl": 14.0, "wheel_fr": 14.0, "wheel_rl": 14.0, "wheel_rr": 14.0}  # m/s of jolt at its own spot that tears it off,
const LATCH := {"bonnet": 4.0, "boot": 5.0, "door_l": 6.0, "door_r": 6.0}  # and that springs it open
const G := 9.81
const HIGH := 0.5  # m over the ground its weight sits
const TURNS := Vector3(0.42, 1.9, 1.75)  # how hard it is to roll, to turn round and to nose over (over its weight, m2)
const SPRING := 48.0  # of each wheel, for its share of the weight (1/s2),
const DAMP := 2.6
const SAG := G * 0.25 / SPRING  # m it sits down by its own weight
const METAL := 620.0  # how hard the metal pushes back for each m it is pushed in (1/s2)
const GIVES := 0.95  # m, and from here on hardly any more
const BACK := 0.05  # m of it springs back
const RUBS := 0.42  # along what it is pushed against
const MOST_BITS := 210
var kit
var rng := RandomNumberGenerator.new()
var pos := Vector3.ZERO  # its weight's middle
var rot := Basis.IDENTITY
var vel := Vector3.ZERO
var w := Vector3.ZERO  # rad/s it turns
var things: Array = []  # {foot: its corners (x, z), n: each side's way out, d: how far out, h: how high, post: a round one's radius or 0, c: its middle, r: how far it reaches}
var soft_at := INF  # m from here on the ground is soft
var soil := 1.0  # how soft (a little different every time)
var bumps := [0.0, 0.0, 0.0]
var t := 0.0
var hit_t := -1.0  # when it first hit something or dug in
var last_t := -9.0  # and when it last hit hard,
var last_hard := 0.0  # how hard (m/s)
var hard := 0  # how many times
var hardest := 0.0
var front := false  # its front was hit hard: its lamps are out
var dents: Array = []  # {n: into the car, d, lat, wide, zone, in: m, at: the spot, all in the car's own space}
var roof := 0.0  # m the roof is pressed in
var rut := [0.0, 0.0, 0.0, 0.0]  # how deep each wheel has dug itself in
var jam := [0.0, 0.0, 0.0, 0.0]  # how much each wheel is stuck,
var bent := [0.0, 0.0, 0.0, 0.0]  # and how it stands now (rad)
var jolts := {}  # part -> what has just gone through it
var loose := {}
var hinge := {}
var bits: Array = []
var glass_node: MultiMeshInstance3D
var quiet := 0.0  # s it has hardly moved
var points: Array = []  # where its body can touch: [place, how high up on the car]
var hubs: Array = []
var torn_up := 0.0
var wall_n := Vector3.ZERO  # the last wall hit, for what flies about
var wall_at := Vector3.ZERO
var wall_wide := Vector2.ZERO
var force := Vector3.ZERO
var twist := Vector3.ZERO
var pushed := false
var ahead := 0.0  # m gone
var dirty := true


func begin(yaw: float, turn: float) -> void:
	rot = Basis(Vector3.UP, yaw)
	w = Vector3(0, turn, 0)
	var a: float = kit.hi.x - 0.04
	var b: float = kit.lo.x + 0.04
	var s: float = kit.half_w
	var top := minf(kit.hi.y, 1.32) - 0.04
	for e: float in [-1.0, 1.0]:
		points += [Vector3(a, 0.24, e * s * 0.7), Vector3(a, 0.62, e * s * 0.72), Vector3(a - 0.38, 0.3, e * s), Vector3(b, 0.26, e * s * 0.76), Vector3(b, 0.72, e * s * 0.78), Vector3(b + 0.32, 0.32, e * s),
			Vector3(0.0, 0.2, e * s * 0.96), Vector3(0.0, 0.8, e * s), Vector3(0.45, top, e * s * 0.6), Vector3(-0.85, top, e * s * 0.6)]
	for k in 4:
		hubs.append(Vector3(kit.DIM[kit.id][0 if k < 2 else 1], 0.0, (s - 0.12) * (-1.0 if k % 2 == 0 else 1.0)))
	for k in 3:
		bumps[k] = rng.randf() * TAU
	soil = rng.randf_range(0.8, 1.3)


## One more thing that stands there. `foot`: its corners (x, z), going round either way.
func stands(foot: PackedVector2Array, h: float, post := 0.0) -> void:
	var c := Vector2.ZERO
	for q in foot:
		c += q / foot.size()
	var o := {"foot": foot, "n": [], "d": [], "h": h, "post": post, "c": c, "r": post, "from": 0.0}
	for i in foot.size():
		o["r"] = maxf(o["r"], foot[i].distance_to(c))
		var n := (foot[(i + 1) % foot.size()] - foot[i]).orthogonal().normalized()
		if n == Vector2.ZERO:
			continue
		if n.dot(foot[i] - c) < 0.0:
			n = -n
		o["n"].append(n)
		o["d"].append(n.dot(foot[i]))
	var touch := _touch(o)
	if not touch.is_empty():  # (it stood in it already as it left the road)
		o["from"] = touch["in"]
	things.append(o)


## From the car's own space (the model's) to the world.
func out(p: Vector3) -> Vector3:
	return pos + rot * (p - Vector3(0, HIGH, 0))


func own(p: Vector3) -> Vector3:
	return rot.transposed() * (p - pos) + Vector3(0, HIGH, 0)


func place() -> Transform3D:
	return Transform3D(rot, pos - rot * Vector3(0, HIGH, 0))


func at_speed(p: Vector3) -> Vector3:
	return vel + w.cross(p - pos)


## Everything lies still.
func rests() -> bool:
	return hit_t >= 0.0 and (quiet > 0.5 and loose.values().all(func(o: Dictionary) -> bool: return (o["v"] as Vector3).length() < 0.15) or t - hit_t > 9.0)


## The ground there: rough where it is soft.
func ground(x: float, z: float) -> float:
	if ahead < soft_at:
		return 0.0
	return 0.05 * smoothstep(0.0, 1.5, ahead - soft_at) * (sin(x * 1.9 + bumps[0]) + sin(z * 2.3 + bumps[1]) + sin((x + z) * 1.1 + bumps[2]))


# ---------------------------------------------------------------- a step

func _turns(v: Vector3) -> Vector3:
	return rot * ((rot.transposed() * v) / TURNS)


## What there is in it of speed and turning.
func _moves(v: Vector3, turn: Vector3) -> float:
	var i := rot.transposed() * turn
	return v.length_squared() + i.dot(i * TURNS)


func _push(f: Vector3, p: Vector3) -> void:
	force += f
	twist += (p - pos).cross(f)


func _knock(j: Vector3, p: Vector3) -> void:
	vel += j
	w += _turns((p - pos).cross(j))


func step(d: float) -> void:
	t += d
	var v0 := vel
	var turn0 := w
	force = Vector3(0, -G, 0)
	twist = Vector3.ZERO
	pushed = false
	_wheels(d)
	for o: Dictionary in things:
		if Vector2(pos.x, pos.z).distance_to(o["c"]) < float(o["r"]) + 3.2:
			_against(o, d)
	vel += force * d
	w += _turns(twist) * d
	if pushed:  # (bending metal only ever takes speed away, however many things it is caught between)
		var had := _moves(v0, turn0)
		var has := _moves(vel, w)
		if has > had:
			var k := sqrt(had / has)
			vel *= k
			w *= k
	_on_ground(d)
	w *= exp(-0.3 * d)
	if w.length() > 14.0:
		w = w.normalized() * 14.0
	pos += vel * d
	ahead += vel.length() * d
	if w.length() > 0.0005:
		rot = (Basis(w.normalized(), w.length() * d) * rot).orthonormalized()
	if hit_t < 0.0 and ahead >= soft_at:
		_first(minf(vel.length() * 0.35, 6.0))
		_plough()
	if vel.length() < 0.25 and w.length() < 0.25:
		quiet += d
		if quiet > 0.15:
			vel *= exp(-9.0 * d)
			w *= exp(-9.0 * d)
	else:
		quiet = 0.0
	if hit_t < 0.0:
		return
	_feel(d, vel - v0 + Vector3(0, G * d, 0), w - turn0)
	_swing(d, (vel - v0) / d, (w - turn0) / d)
	for p: String in loose:
		_fly(loose[p], d)


## Where the ground gets soft: the end that goes first ploughs into it. It is pressed in, the car turns about it, and what sits there springs open.
func _plough() -> void:
	var fast := vel.length()
	var i := rot.transposed() * vel
	var endways := absf(i.x) > absf(i.z)
	var n := Vector3(-signf(i.x), 0, 0) if endways else Vector3(0, 0, -signf(i.z))
	var side := rng.randf_range(-0.8, 0.8)  # (one corner deeper than the other)
	var at := Vector3(kit.hi.x if i.x > 0.0 else kit.lo.x, 0.3, side * kit.half_w) if endways else Vector3(side * 1.4, 0.3, signf(i.z) * kit.half_w)
	var p := out(at)
	_earth(p, vel, int(clampf(fast * 2.5, 8.0, 40.0)))
	var least := INF
	for c: Vector3 in points:
		least = minf(least, c.dot(n))
	dents.append({"n": n, "d": least, "lat": Vector3(-n.z, 0, n.x).dot(at), "wide": 1.1, "zone": 0.7, "in": clampf(0.016 * fast * soil, 0.05, 0.3), "at": at, "told": true})
	dirty = true
	_knock((-vel * 0.16 * soil + Vector3(0, fast * 0.07, 0)), p)
	for q: String in FIRM:
		if kit.parts.has(q) and at.distance_to(kit.parts[q]["mid"]) < 1.5:
			jolts[q] = fast * rng.randf_range(0.35, 0.75)


func _first(how: float) -> void:
	if hit_t < 0.0:
		hit_t = t
		last_t = t
		last_hard = how
		hardest = maxf(hardest, how)
		hard = 1


## It has hit something this hard.
func _hard(how: float) -> void:
	hardest = maxf(hardest, how)
	if hit_t < 0.0:
		_first(how)
	elif how > 3.0 and t - last_t > 0.18:
		last_t = t
		last_hard = how
		hard += 1


## Its springs, and what the tyres hold: a lot sideways, little forwards. On soft ground they dig in as they are dragged sideways.
func _wheels(d: float) -> void:
	var up := rot.y
	if up.y < 0.25:
		return
	for k in 4:
		if loose.has(WHEELS[k]):
			continue
		var p := out(hubs[k] - Vector3(0, SAG, 0))
		var down := ground(p.x, p.z) - p.y
		if down <= 0.0:
			continue
		var v := at_speed(p)
		var n := clampf(SPRING * down - DAMP * v.y, 0.0, 30.0)
		if down > 0.14:  # (all the way in)
			n += 260.0 * (down - 0.14)
		var fore := rot.x.rotated(up, bent[k])
		fore = Vector3(fore.x, 0, fore.z).normalized()
		var side := Vector3(-fore.z, 0, fore.x)
		var vs := v.dot(side)
		var vf := v.dot(fore)
		var holds := 0.8
		var rolls := 0.06 if hit_t < 0.0 else lerpf(0.3, 0.8, jam[k])
		if ahead > soft_at:
			if absf(vs) > 1.0:
				rut[k] = minf(1.0, rut[k] + absf(vs) * d * 1.1 * soil)
			holds = 0.75 + 1.7 * rut[k] * soil
			rolls += 0.22 * soil
			torn_up += absf(vs) * n * d * 0.5
		var f := side * -clampf(vs * 22.0, -holds * n, holds * n) + fore * -clampf(vf * 22.0, -rolls * n, rolls * n)
		_push(Vector3(0, n, 0) + f, Vector3(p.x, p.y + 0.02, p.z))
		if torn_up > 1.1 and hit_t >= 0.0:
			torn_up = 0.0
			_earth(p, v, 2)


## Where it is pushed into one of the things: {in: m, p: where, n: out of the thing}. Empty: nowhere.
func _touch(o: Dictionary) -> Dictionary:
	var most := 0.0
	var p := Vector3.ZERO
	var n := Vector3.ZERO
	var many := 0.0
	var post: float = o["post"]
	if post <= 0.0:
		for one: Vector3 in points:
			var q := out(one)
			if q.y > float(o["h"]):
				continue
			var best := INF
			var by := Vector2.ZERO
			var inside := true
			var at := Vector2(q.x, q.z)
			for i in (o["n"] as Array).size():
				var m: Vector2 = o["n"][i]
				var deep: float = o["d"][i] - at.dot(m)
				if deep <= 0.0:
					inside = false
					break
				if deep + (2.0 if m.dot(Vector2(vel.x, vel.z)) > 1.0 else 0.0) < best:  # (not out of the far side)
					best = deep
					by = m
			if not inside:
				continue
			most = maxf(most, best)
			p += q * best
			n += Vector3(by.x, 0, by.y) * best
			many += best
	# its corners, or a post, in the car
	if pos.y - HIGH < float(o["h"]) and rot.y.y > 0.3:
		for q: Vector2 in ([o["c"]] if post > 0.0 else o["foot"]):
			var i := own(Vector3(q.x, pos.y, q.y))
			var a: float = kit.hi.x - 0.04
			var b: float = kit.lo.x + 0.04
			var s: float = kit.half_w
			var near := Vector3(clampf(i.x, b, a), 0.45, clampf(i.z, -s, s))
			var off := Vector2(i.x - near.x, i.z - near.z)
			var deep := 0.0
			var way := Vector3.ZERO  # into the car
			if off.length() > 0.0001:
				deep = post - off.length()
				way = Vector3(-off.x, 0, -off.y).normalized()
			else:
				var ex := a - i.x if vel.dot(rot.x) >= 0.0 else i.x - b
				var ez := s - absf(i.z)
				if ex < ez + 0.5 * absf(Vector2(vel.dot(rot.x), 0.0).x) / maxf(vel.length(), 0.1):
					deep = post + ex
					way = Vector3(-1.0 if vel.dot(rot.x) >= 0.0 else 1.0, 0, 0)
					near.x = a if way.x < 0.0 else b
				else:
					deep = post + ez
					way = Vector3(0, 0, -signf(i.z) if i.z != 0.0 else 1.0)
					near.z = -way.z * s
			if deep <= 0.0:
				continue
			most = maxf(most, deep)
			p += out(near) * deep
			var m := rot * way
			n += Vector3(m.x, 0, m.z).normalized() * deep
			many += deep
	if many <= 0.0 or n.length() < 0.0001:
		return {}
	return {"in": most, "p": p / many, "n": n.normalized()}


## Pushed against one of the things: the metal gives way and pushes back, and stays pushed in.
func _against(o: Dictionary, d: float) -> void:
	var touch := _touch(o)
	if touch.is_empty():
		o["from"] = 0.0
		o["fast"] = 0.0
		return
	var deep: float = float(touch["in"]) - float(o["from"])
	if deep <= 0.0:
		return
	var n: Vector3 = touch["n"]
	var p: Vector3 = touch["p"]
	p.y = clampf(p.y, 0.3, 0.75) if rot.y.y > 0.7 else p.y
	var v := at_speed(p)
	var into := -v.dot(n)
	var dent := _dent(n, p, float(o["post"]) > 0.0, deep, into)
	var had: float = dent["in"]
	o["fast"] = maxf(o.get("fast", 0.0), into)
	if into < -0.3 - 0.14 * float(o["fast"]):  # (metal stays bent: it never throws the car back)
		return
	var give := METAL * (0.62 if float(o["post"]) > 0.0 else 0.85 if absf((dent["n"] as Vector3).z) > 0.7 else 1.0)
	var f := 0.0
	if deep >= had:
		dent["in"] = deep
		dirty = true
		f = give * deep + (give * 6.0 * (deep - GIVES) if deep > GIVES else 0.0)
	else:
		f = give * had * maxf(0.0, 1.0 - (had - deep) / BACK)
	if f <= 0.0:
		return
	var along := v + n * into
	var rub := -along.normalized() * minf(along.length() * 30.0, RUBS * f) if along.length() > 0.01 else Vector3.ZERO
	_push(n * f + rub, p)
	pushed = true
	if not dent["told"] and into > 1.5:
		dent["told"] = true
		_hard(into)
		_glass(p, n, into)
		if (dent["n"] as Vector3).x < -0.5 and into > 5.0:
			front = true
		if float(o["post"]) <= 0.0:
			wall_n = n
			wall_at = p - n * deep
			var s := Vector2(-n.z, n.x)
			wall_wide = Vector2(INF, -INF)
			for q: Vector2 in o["foot"]:
				var far := (q - Vector2(wall_at.x, wall_at.z)).dot(s)
				wall_wide = Vector2(minf(wall_wide.x, far), maxf(wall_wide.y, far))


## The dent this belongs to, or a new one.
func _dent(n: Vector3, p: Vector3, post: bool, deep: float, into: float) -> Dictionary:
	var i := rot.transposed() * n
	i = Vector3(i.x, 0, i.z).normalized() if Vector2(i.x, i.z).length() > 0.01 else Vector3(-1, 0, 0)
	var at := own(p)
	for one: Dictionary in dents:
		if (one["n"] as Vector3).dot(i) > 0.6 and Vector2(at.x - one["at"].x, at.z - one["at"].z).length() < (0.9 if post else 1.6):
			return one
	var least := INF
	for c: Vector3 in points:
		least = minf(least, c.dot(i))
	var new := {"n": i, "d": least, "lat": Vector3(-i.z, 0, i.x).dot(at), "wide": 0.62 if post else 99.0, "zone": 0.8 if absf(i.z) > 0.7 else 1.15, "in": 0.0, "at": at, "told": false}
	if dents.size() < 3:
		dents.append(new)
	else:  # (the smallest gives its place up, if this one is harder)
		var small: Dictionary = dents[0]
		for one: Dictionary in dents:
			if float(one["in"]) < float(small["in"]):
				small = one
		if into < 2.0 or float(small["in"]) > deep + 0.08:
			return new
		dents[dents.find(small)] = new
	return new


## Its body on the ground: sills, bumpers, the roof.
func _on_ground(d: float) -> void:
	var up := 0.0
	for one: Vector3 in points:
		var p := pos + rot * (one - Vector3(0, HIGH, 0))
		if p.y > 0.16:  # (no ground is that high)
			continue
		var deep := ground(p.x, p.z) - p.y
		if deep <= 0.0:
			continue
		up = maxf(up, deep)
		var v := at_speed(p)
		if v.y >= 0.0:
			continue
		var r := p - pos
		var e := 0.12 if v.y < -1.5 else 0.0
		var j := -(1.0 + e) * v.y / (1.0 + _turns(r.cross(Vector3.UP)).cross(r).y)
		_knock(Vector3(0, j, 0), p)
		v = at_speed(p)
		var along := Vector3(v.x, 0, v.z)
		var fast := along.length()
		if fast > 0.02:
			var s := along / fast
			var digs := (0.85 if ahead > soft_at else 0.55) * soil
			_knock(-s * minf(digs * j, fast / (1.0 + _turns(r.cross(s)).cross(r).dot(s))), p)
		if j > 0.5 and hit_t >= 0.0:
			var how := -v.y + j
			if one.y > 1.0 and rot.y.y < 0.2:
				roof = minf(0.3, roof + 0.05 * j)
				dirty = true
			elif j > 0.8 and absf(one.z) > kit.half_w * 0.9 and one.y > 0.5:  # (it rolls over its side)
				_scuff(one, 0.05 * j)
			if j > 1.6:
				_hard(j * 2.2)
				_glass(p, Vector3.UP, j * 1.6)
				_earth(p, vel, int(clampf(j * 4.0, 3.0, 14.0)))
				for q: String in FIRM:
					if kit.parts.has(q) and not loose.has(q) and own(p).distance_to(kit.parts[q]["mid"]) < 0.95:
						jolts[q] = jolts.get(q, 0.0) + how * 2.6
	if up > 0.0:
		pos.y += minf(up, 0.05) * minf(1.0, d * 60.0)


## Its side pressed in by the ground as it rolls.
func _scuff(one: Vector3, by: float) -> void:
	var n := Vector3(0, 0, -signf(one.z))
	for o: Dictionary in dents:
		if (o["n"] as Vector3).dot(n) > 0.6:
			o["in"] = maxf(o["in"], minf(0.28, float(o["in"]) + by))
			dirty = true
			return
	if dents.size() < 3:
		dents.append({"n": n, "d": -kit.half_w, "lat": 0.0, "wide": 99.0, "zone": 0.6, "in": by, "at": Vector3(0, 0.6, one.z), "told": true})
		dirty = true


const WHEELS := ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]


## What goes through each part, and what gives way.
func _feel(d: float, dv: Vector3, dw: Vector3) -> void:
	var fades := exp(-d / 0.06)
	for p: String in FIRM:
		if not kit.parts.has(p) or loose.has(p):
			continue
		var mid: Vector3 = kit.parts[p]["mid"]
		var arm := rot * (mid - Vector3(0, HIGH, 0))
		var felt := (dv + dw.cross(arm)).length()
		var j: float = jolts.get(p, 0.0) * fades
		if felt < G * d * 2.5 and j <= float(LATCH.get(p, FIRM[p])):  # (nothing goes through it: most of the time)
			jolts[p] = j
			continue
		var near := INF
		for one: Dictionary in dents:
			near = minf(near, Vector2(mid.x - one["at"].x, mid.z - one["at"].z).length())
		if felt >= G * d * 2.5:
			j += felt * (0.3 + 1.1 * exp(-near / 1.25))
		jolts[p] = j
		if j > float(FIRM[p]) and not (p.begins_with("wheel") and near > 1.4):
			_tear(p, arm)
		elif LATCH.has(p) and not hinge.has(p) and j > float(LATCH[p]):
			hinge[p] = {"a": 0.02, "w": (1.2 + 5.0 * minf(1.2, j / float(LATCH[p]) - 1.0)) * rng.randf_range(0.85, 1.15), "top": rng.randf_range(1.1, 1.3)}
	for k in 4:  # (the metal is pushed against a wheel: it sticks, and stands askew)
		for one: Dictionary in dents:
			var deep := float(one["in"]) - ((hubs[k] as Vector3).dot(one["n"]) - float(one["d"])) + 0.55
			if deep > 0.2 and jam[k] < 1.0 and Vector2(hubs[k].x - one["at"].x, hubs[k].z - one["at"].z).length() < 1.5:
				var was: float = jam[k]
				jam[k] = maxf(was, clampf((deep - 0.2) * 2.2, 0.0, 1.0))
				bent[k] += (jam[k] - was) * rng.randf_range(0.1, 0.65) * (signf(one["at"].z) if k < 2 and absf(one["at"].z) > 0.1 else 1.0 if rng.randf() < 0.5 else -1.0)


# ---------------------------------------------------------------- what flies about

func _glass(p: Vector3, n: Vector3, into: float) -> void:
	var s := Vector3(-n.z, 0, n.x) if absf(n.y) < 0.5 else rot.x
	for i in int(clampf(into * 4.0, 4.0, 70.0)):
		if bits.size() >= MOST_BITS:
			return
		var v := vel * rng.randf_range(0.1, 0.7) + n * into * rng.randf_range(0.05, 0.5) + Vector3(rng.randfn() * 0.16, rng.randf_range(0.05, 0.4), rng.randfn() * 0.16) * into
		bits.append([p + s * rng.randf_range(-0.8, 0.8) + Vector3(0, rng.randf_range(0.0, 0.4), 0), v, Vector3(rng.randf(), rng.randf(), rng.randf()) * 6.0,
			Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 14.0, rng.randf_range(0.03, 0.1), rng.randi() % 4])


func _earth(p: Vector3, v: Vector3, many: int) -> void:
	for i in many:
		if bits.size() >= MOST_BITS:
			return
		var fast := minf(v.length(), 14.0)
		bits.append([Vector3(p.x + rng.randfn() * 0.25, 0.05, p.z + rng.randfn() * 0.25), v * rng.randf_range(0.2, 0.7) + Vector3(rng.randfn() * 0.12, rng.randf_range(0.08, 0.32), rng.randfn() * 0.12) * fast,
			Vector3(rng.randf(), rng.randf(), rng.randf()) * 6.0, Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 9.0, rng.randf_range(0.05, 0.16), 4 + rng.randi() % 2])


## The bits of glass and earth, once a frame.
func scatter(d: float) -> void:
	for b: Array in bits:
		var v: Vector3 = b[1]
		var p: Vector3 = b[0]
		if p.y <= 0.02 and v.length_squared() < 0.0025:  # (it lies)
			continue
		v.y -= G * d
		p += v * d
		if _in_wall(p) < 0.0 and v.dot(wall_n) < 0.0:
			v -= wall_n * v.dot(wall_n) * 1.3
		if p.y < 0.02:
			p.y = 0.02
			v = Vector3(v.x * 0.5, absf(v.y) * 0.25 if v.y < -0.4 else 0.0, v.z * 0.5)
			b[3] *= 0.5
		b[0] = p
		b[1] = v
		b[2] += b[3] * d


## How far in front of the wall a spot is (behind it: under 0). Past its ends there is none.
func _in_wall(p: Vector3) -> float:
	if wall_n == Vector3.ZERO:
		return INF
	var s := (p - wall_at).dot(Vector3(-wall_n.z, 0, wall_n.x))
	return (p - wall_at).dot(wall_n) if s > wall_wide.x and s < wall_wide.y else INF


func _tear(p: String, arm: Vector3) -> void:
	kit.root.transform = place()
	var node: Node3D = kit.parts[p]["node"]
	var v := vel + w.cross(arm)
	var kick: float = minf(jolts.get(p, 0.0), 16.0)
	v += Vector3(0, rng.randf_range(0.08, 0.22) * kick, 0) + arm.normalized() * kick * rng.randf_range(0.03, 0.16)
	if wall_n != Vector3.ZERO and v.dot(wall_n) < 0.0:
		v -= wall_n * v.dot(wall_n) * 1.2
	var com: Vector3 = node.global_transform * (kit.parts[p]["mid"] - kit.parts[p]["pivot"])
	var turn := w + Vector3(rng.randfn(), rng.randfn() * 1.4, rng.randfn()) * kick * 0.16
	if p.begins_with("wheel"):  # (it rolls on)
		turn += (rot * Vector3(0, 0, -1)) * vel.length() * 0.8
	loose[p] = {"p": com, "q": node.global_transform.basis.get_rotation_quaternion(), "v": v, "w": turn,
		"half": kit.parts[p]["half"], "off": kit.parts[p]["pivot"] - kit.parts[p]["mid"], "node": node, "wheel": p.begins_with("wheel"), "from": t}
	hinge.erase(p)


## Doors, bonnet and boot on their hinges: their own weight stays behind when the car is jerked, and hangs down when it lies over.
func _swing(d: float, pull: Vector3, turn: Vector3) -> void:
	if hinge.is_empty():
		return
	var here := rot.transposed() * (pull + Vector3(0, G, 0))
	var yaws := (rot.transposed() * turn).y
	for p: String in hinge:
		var h: Dictionary = hinge[p]
		var node: Node3D = kit.parts[p]["node"]
		if p.begins_with("door"):
			var e := -1.0 if p == "door_l" else 1.0
			var o := Vector3(sin(h["a"]), 0, e * cos(h["a"]))
			h["w"] += (-here.dot(o) * 1.3 - e * yaws) * d * (0.35 if here.length() > 40.0 else 1.0)
			h["w"] = clampf(h["w"] * exp(-1.1 * d), -9.0, 11.0)
			h["a"] += h["w"] * d
			if h["a"] > h["top"]:
				h["a"] = h["top"]
				h["w"] = -absf(h["w"]) * 0.32
			elif h["a"] < 0.12 and h["w"] < 0.0:  # (its latch is broken: it doesn't shut again)
				h["a"] = 0.12
				h["w"] = absf(h["w"]) * 0.25
			node.rotation = Vector3(0, -e * h["a"], 0)
		else:
			var e := 1.0 if p == "bonnet" else -1.0
			var low := 0.1
			for one: Dictionary in dents:
				if (one["n"] as Vector3).x * e < -0.5:
					low += float(one["in"]) * 0.65
			var len: float = maxf(0.5, kit.parts[p]["half"].x * 2.0)
			h["w"] -= 1.2 / len * (cos(h["a"]) * here.y - e * sin(h["a"]) * here.x) * d * (0.35 if here.length() > 40.0 else 1.0)
			h["w"] = clampf(h["w"], -12.0, 12.0)
			h["a"] += h["w"] * d
			if h["a"] < low:
				h["a"] = low
				h["w"] = absf(h["w"]) * 0.25
			elif h["a"] > 1.25:
				h["a"] = 1.25
				h["w"] = -absf(h["w"]) * 0.3
			node.rotation = Vector3(0, 0, h["a"] * e)


func _fly(o: Dictionary, d: float) -> void:
	o["v"].y -= G * d
	o["p"] += o["v"] * d
	var w1: Vector3 = o["w"]
	if w1.length() > 0.001:
		o["q"] = (Quaternion(w1.normalized(), w1.length() * d) * (o["q"] as Quaternion)).normalized()
	var b := Basis(o["q"])
	var half: Vector3 = o["half"]
	var tall: float = absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z
	if o["p"].y < tall:
		o["p"].y = tall
		var fell: float = -o["v"].y
		if fell > 0.0:
			o["v"].y = fell * 0.3 if fell > 0.8 else 0.0
			var side := Vector3(o["v"].x, 0, o["v"].z)
			var stands: bool = o["wheel"] and absf(b.z.y) < 0.4  # (a wheel on its tread goes on rolling)
			var keep := maxf(0.0, side.length() - (0.35 * fell * 1.3 + (1.2 if stands else 4.5) * d))
			var s2 := side.normalized() * keep
			o["v"].x = s2.x
			o["v"].z = s2.z
			o["w"] = w1 * (0.72 if fell > 0.8 else exp((-1.2 if stands else -5.0) * d))
		# it falls over onto its flat side
		var flat := 0 if half.x < half.y and half.x < half.z else 1 if half.y < half.z else 2
		var up: Vector3 = b[flat]
		if up.y < 0.0:
			up = -up
		o["w"] += up.cross(Vector3.UP) * (34.0 if not o["wheel"] or o["v"].length() < 3.0 else 4.0) * d
	# never through the car itself: out over its nearest side
	var q: Vector3 = own(o["p"])
	var room := minf(half.x, minf(half.y, half.z)) + 0.05
	if q.y < 0.95 and q.y > -0.2 and absf(q.x) < kit.hi.x - 0.25 + room and absf(q.z) < kit.half_w + room and t - float(o["from"]) > 0.12:
		var dx: float = kit.hi.x - 0.25 + room - absf(q.x)
		var dz: float = kit.half_w + room - absf(q.z)
		var way := rot * (Vector3(signf(q.x) * dx, 0, 0) if dx < dz else Vector3(0, 0, signf(q.z) * dz))
		o["p"] += way * minf(1.0, d * 14.0)
		var inward: float = (o["v"] - vel).dot(way.normalized())
		if inward < 0.0:
			o["v"] -= way.normalized() * inward * 1.2
	var in_wall: float = _in_wall(o["p"])
	if in_wall < INF:
		in_wall -= absf(b.x.dot(wall_n)) * half.x + absf(b.y.dot(wall_n)) * half.y + absf(b.z.dot(wall_n)) * half.z
		if in_wall < 0.0 and in_wall > -1.5 and o["v"].dot(wall_n) < 0.0:
			o["v"] -= wall_n * o["v"].dot(wall_n) * 1.3
			o["p"] -= wall_n * in_wall


# ---------------------------------------------------------------- how it is shown

static var _bit: ArrayMesh


## One bit of glass (kept: let go with the last crash, its shader was built again at the next blow).
static func bit() -> ArrayMesh:
	if _bit == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in [Vector3(-0.6, 0, -0.5), Vector3(0.7, 0, -0.2), Vector3(0, 0, 0.7)]:
			st.add_vertex(q)
		_bit = st.commit()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bit.surface_set_material(0, m)
	return _bit


## The parts put where they are now, and the metal bent as far as it is.
func show() -> void:
	if dirty:
		dirty = false
		var ways := PackedVector4Array()
		var spots := PackedVector4Array()
		var most := 0.0
		for k in 3:
			var one: Dictionary = dents[k] if k < dents.size() else {}
			var n: Vector3 = one.get("n", Vector3(-1, 0, 0))
			var deep := clampf(float(one.get("in", 0.0)) - BACK * 0.5, 0.0, GIVES)
			most = maxf(most, deep)
			ways.append(Vector4(n.x, n.y, n.z, deep))
			spots.append(Vector4(one.get("d", -9.0), one.get("lat", 0.0), one.get("wide", 99.0), one.get("zone", 1.1)))
		for p: String in kit.parts:
			if loose.has(p) or p.begins_with("wheel"):
				continue
			for m: ShaderMaterial in kit.parts[p]["mats"]:
				m.set_shader_parameter("dents", ways)
				m.set_shader_parameter("spots", spots)
				m.set_shader_parameter("crush", maxf(most, roof * 2.0))
				m.set_shader_parameter("pressed", roof)
	for k in 4:  # (the wheels go in with the metal round them)
		var p: String = WHEELS[k]
		if not kit.parts.has(p) or loose.has(p):
			continue
		var mid: Vector3 = kit.parts[p]["mid"]
		var by := Vector3.ZERO
		for one: Dictionary in dents:
			var n: Vector3 = one["n"]
			var lat: float = Vector3(-n.z, 0, n.x).dot(mid) - float(one["lat"])
			var deep: float = minf(GIVES, one["in"]) * (exp(-lat * lat / 0.38) if float(one["wide"]) < 50.0 else 1.0)
			var zone := maxf(one["zone"], deep * 1.7)
			by += n * deep * clampf(1.0 - (mid.dot(n) - float(one["d"])) / zone, 0.0, 1.0)
		var node: Node3D = kit.parts[p]["node"]
		node.position = kit.parts[p]["pivot"] + by
		node.rotation = Vector3(0, bent[k], 0)
	kit.root.transform = place()
	for p: String in loose:
		var o: Dictionary = loose[p]
		var b := Basis(o["q"])
		(o["node"] as Node3D).global_transform = Transform3D(b, o["p"] + b * (o["off"] as Vector3))
	if glass_node == null:
		glass_node = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = bit()
		mm.instance_count = MOST_BITS
		mm.visible_instance_count = 0
		glass_node.multimesh = mm
		kit.root.get_parent().add_child(glass_node)
	var mm := glass_node.multimesh
	mm.visible_instance_count = bits.size()
	for i in bits.size():
		var b: Array = bits[i]
		if b.size() > 6 and (b[1] as Vector3).length_squared() < 0.0025:  # (it lies, and has been put there)
			continue
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(b[2]).scaled(Vector3.ONE * b[4]), b[0]))
		mm.set_instance_color(i, COLS[b[5]])
		if b.size() == 6 and (b[1] as Vector3).length_squared() < 0.0025:
			b.append(true)
	glass_node.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 12, 80))


const COLS := [Color("bcd3dc"), Color("2a2a33"), Color("e8eef0"), Color("d9553a"), Color("6b5140"), Color("8a7a4e")]
