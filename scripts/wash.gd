extends RefCounted
## The air round the cars of a race: what hangs in it (tyre smoke, the Kumo's and the Hagane's smoke, moon dust, flying leaves) parts
## in front of a car that comes through, to either side of the way it sweeps, drifts on outwards behind it, and gets thinner.
## What lies on the road (mud, rubber, the rip, the wake) is simply driven over. race.gd keeps the cars; each trail is given the same
## list (`cars`) and which of them is its own (`mine`). Without a race the list is empty, and nothing of this is worked out.

const LONG := 37.0  # px from a car's middle to its ends,
const WIDE := 16.0  # and to its sides
const FIRM := 18.0  # how quickly it makes way for a car at full speed, 1/s


class Car:
	var p := Vector2.INF  # (INF: not there)
	var f := Vector2.RIGHT  # the way it points,
	var s := Vector2.DOWN
	var t := Vector2.RIGHT  # and goes
	var n := Vector2.DOWN
	var v := 0.0
	var long := LONG  # half of what it sweeps: along the way it goes, and across it (more in a drift)
	var wide := WIDE
	var cx := INF  # the middle of what it sweeps, and how far from it something can be touched (squared, for
	var cy := INF  # something up to 20 px big): a quick test before part(), which costs a call a particle a car
	var reach2 := 0.0

	func set_to(at: Vector2, heading: float, vdir: float, speed: float) -> void:
		p = at
		f = Vector2.from_angle(heading)
		s = Vector2(-f.y, f.x)
		t = Vector2.from_angle(vdir) if speed > 30.0 else f
		n = Vector2(-t.y, t.x)
		v = speed
		long = absf(f.dot(t)) * LONG + absf(s.dot(t)) * WIDE
		wide = absf(f.dot(n)) * LONG + absf(s.dot(n)) * WIDE
		cx = at.x + t.x * speed * 0.04
		cy = at.y + t.y * speed * 0.04
		reach2 = (long + wide + 48.0) * (long + wide + 48.0)

	## As it is now (for work that goes on while the cars do: fx_thread.gd).
	func copy() -> Car:
		var c := Car.new()
		c.p = p
		c.f = f
		c.s = s
		c.t = t
		c.n = n
		c.v = v
		c.long = long
		c.wide = wide
		c.cx = cx
		c.cy = cy
		c.reach2 = reach2
		return c

	## How far a place is outside the car itself, px (less than 0: in it).
	func gap(at: Vector2) -> float:
		if p == Vector2.INF:
			return INF
		var d := at - p
		return maxf(absf(d.dot(f)) - LONG, absf(d.dot(s)) - WIDE)

	## The way something `r` px big at that place has to go to be clear of it, to the side it is on already. Zero: it is.
	func part(at: Vector2, r: float) -> Vector2:
		var d := at - p - t * v * 0.04  # (from a little in front of it)
		var u := d.dot(t) / (long + 8.0 + r)
		if absf(u) >= 1.0:
			return Vector2.ZERO
		var y := d.dot(n)
		var out := (wide + r) * sqrt(1.0 - u * u) - absf(y)
		return n * (out if y >= 0.0 else -out) if out > 0.0 else Vector2.ZERO

	## How much of that way it goes in a moment of `delta` s.
	func firm(delta: float) -> float:
		return 1.0 - exp(-delta * FIRM * minf(1.0, v / 260.0))


## Those of the cars, but for its own, that are where a trail is.
static func near(cars: Array, mine: int, box: Rect2) -> Array:
	var out := []
	var all := box.grow(80.0)
	for k in cars.size():
		if k != mine and all.has_point(cars[k].p):
			out.append(cars[k])
	return out
