extends RefCounted
## The safety net (docs/perf-60fps-plan.md fix 18; Raseel: yes). When the frames of the last half second ran late
## (a slow phone, a hot one, a low battery that slows its processor), the rivals' smoke and trails are worked out less
## often and make fewer puffs, until the frames have been on time for two seconds again. The player's own car is
## never touched. ON false: off.

const ON := true
const LATE := 1.0 / 56.0  # s: a half second whose frames average longer than this is late
const BACK_AFTER := 2.0  # s on time before it lets go
const EVERY := 3  # the rivals' effects every this many frames while it holds (2 as usual)
const PUFFS := 0.7  # and this share of their puffs

static var on_now := false
static var _sum := 0.0
static var _n := 0
static var _calm := 0.0


## A map starts afresh (drift.gd _ready): what the last one went through isn't carried over.
static func reset() -> void:
	on_now = false
	_sum = 0.0
	_n = 0
	_calm = 0.0


## Every frame (drift.gd, every mode), with the frame's delta.
static func step(delta: float) -> void:
	if not ON:
		return
	delta /= maxf(Engine.time_scale, 0.01)  # (real time: the slow-motion moments slow the game's clock)
	if delta > 0.25:
		return  # (a single stall, as when something loads: not a slow phone)
	_sum += delta
	_n += 1
	if _sum < 0.5:
		return
	var late := _sum / _n > LATE
	if late:
		on_now = true
		_calm = 0.0
	elif on_now:
		_calm += _sum
		if _calm >= BACK_AFTER:
			on_now = false
	_sum = 0.0
	_n = 0


static func every() -> int:
	return EVERY if on_now else 2


static func puffs() -> float:
	return PUFFS if on_now else 1.0
