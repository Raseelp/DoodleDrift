extends RefCounted
## Every vehicle: its real specs (for its speed, its pull, its size and where its tyres are), and the game's
## numbers worked out from them. Speed and pull are scaled from the Evo's (the constants in drift.gd), squeezed
## into a band every car can drift in. How it drifts goes by its tier (its place in ORDER) and its own
## character (IDENTITY): every car drifts, a dearer one more easily (DRIFT, below).

## mass kg, power hp, drive ("rwd", "awd", "fwd"; "awd_r" = rear-biased all-wheel), length / width /
## wheelbase m, top speed km/h, 0-100 km/h s, share of the weight on the front axle.
## Measured from each car's own model (where its tyres touch the ground), for its tyre marks: "tr" the
## tyres' centre lines either side of the middle, "fa" / "ra" the front and rear axles from the centre, m.
const SPECS := {
	"evo": {"mass": 1420.0, "hp": 280.0, "drive": "awd", "len": 4.50, "wid": 1.81, "wb": 2.65, "top": 250.0, "t100": 5.0, "front": 0.60, "tr": 0.775, "fa": 1.3, "ra": -1.31},
	"s14": {"mass": 1240.0, "hp": 300.0, "drive": "rwd", "len": 4.75, "wid": 1.85, "wb": 2.51, "top": 245.0, "t100": 5.2, "front": 0.55, "tr": 0.766, "fa": 1.43, "ra": -1.076},
	"r34": {"mass": 1560.0, "hp": 330.0, "drive": "awd_r", "len": 4.60, "wid": 1.785, "wb": 2.665, "top": 250.0, "t100": 4.9, "front": 0.56, "tr": 0.82, "fa": 1.326, "ra": -1.301},
	"polestar": {"mass": 2350.0, "hp": 600.0, "drive": "awd", "len": 5.0, "wid": 1.958, "wb": 2.742, "top": 250.0, "t100": 4.2, "front": 0.50, "tr": 0.818, "fa": 1.567, "ra": -1.046},
	# (2026-12) the Mustang GT drift build took the Supra's place; the others joined the garage
	"mustang": {"mass": 1745.0, "hp": 460.0, "drive": "rwd", "len": 4.79, "wid": 1.916, "wb": 2.72, "top": 250.0, "t100": 4.3, "front": 0.53, "tr": 0.79, "fa": 1.332, "ra": -1.143},
	"shelby": {"mass": 1747.0, "hp": 662.0, "drive": "rwd", "len": 4.78, "wid": 1.877, "wb": 2.72, "top": 325.0, "t100": 3.7, "front": 0.57, "tr": 0.818, "fa": 1.335, "ra": -1.26},
	"pickup": {"mass": 1300.0, "hp": 150.0, "drive": "rwd", "len": 4.75, "wid": 1.8, "wb": 2.8, "top": 165.0, "t100": 10.5, "front": 0.58, "tr": 0.751, "fa": 1.408, "ra": -1.277},
	# (its front wheels stand wider apart than its rears: "ftr")
	"buggy": {"mass": 680.0, "hp": 225.0, "drive": "rwd", "len": 4.5, "wid": 2.4, "wb": 2.86, "top": 235.0, "t100": 3.9, "front": 0.42, "tr": 0.985, "ftr": 1.054, "fa": 1.609, "ra": -1.248},
	"datsun": {"mass": 1140.0, "hp": 130.0, "drive": "rwd", "len": 4.46, "wid": 1.66, "wb": 2.61, "top": 170.0, "t100": 11.0, "front": 0.54, "tr": 0.74, "fa": 1.384, "ra": -1.232},
}

## Where each car's own effect comes out of it: how far behind its middle, how high, how far out to either side, m.
## (The pipes' ends; the Kumo's and the Inazuma's are spread across the tail.)
const EXHAUST := {
	"datsun": Vector3(-2.2, 0.26, 0.32),
	"evo": Vector3(-2.2, 0.26, 0.45),
	"s14": Vector3(-2.19, 0.39, 0.2),
	"r34": Vector3(-2.25, 0.3, 0.2),
	"mustang": Vector3(-2.06, 0.31, 0.24),
	"polestar": Vector3(-1.98, 0.2, 0.4),  # (no pipes: the water opens behind it)
	"shelby": Vector3(-2.28, 0.25, 0.5),
	"buggy": Vector3(-1.4, 0.1, 0.985),  # (its rear tyres: the rubber comes off them)
	"pickup": Vector3(-1.6, 0.12, 0.76),  # (not its pipes: the mud comes off its rear tyres)
}

## Where the right headlamp is on each car's own model (cars/models, "anchors"): ahead of the middle, up, out to the side, m.
const LAMPS := {
	"datsun": Vector3(2.2, 0.56, 0.49),
	"evo": Vector3(2.2, 0.63, 0.61),
	"s14": Vector3(1.987, 0.668, 0.613),
	"r34": Vector3(2.106, 0.87, 0.6),
	"mustang": Vector3(2.07, 0.6, 0.72),
	"polestar": Vector3(2.112, 0.66, 0.68),
	"shelby": Vector3(2.162, 0.62, 0.583),
	"pickup": Vector3(2.3, 0.657, 0.657),
	"buggy": Vector3(0.21, 1.005, 0.453),
}

## The garage: the cars by rank, weakest first (the order they will be won in), and how each is described on its
## note at the meet. The Datsun is everyone's first car (the Evo was until 2026-12).
const STARTER := "datsun"
const ORDER := ["datsun", "pickup", "evo", "s14", "r34", "mustang", "buggy", "polestar", "shelby"]
## Where each car is won, by beating it (a car that isn't here has no duel yet).
const WON_IN := {"pickup": "the city", "evo": "the airport", "s14": "the parking lot", "r34": "the village"}
const ABOUT := {  # (its strength, then its weakness: IDENTITY below)
	"datsun": "big floaty angles,|but slow to settle",
	"pickup": "swings its tail right out,|but runs wide",
	"evo": "a tight, precise line,|but a shallow drift",
	"s14": "quick and deep,|a little lively",
	"r34": "very steady, a tight line,|but slow to change sides",
	"mustang": "huge angles,|but slow to switch",
	"buggy": "darts from side to side,|but a shallow drift",
	"polestar": "rock steady,|but the widest line",
	"shelby": "the deepest angles, the quickest,|a touch of overshoot",
}
const DRIVE_NAMES := {"rwd": "rear drive", "awd": "all-wheel drive", "awd_r": "all-wheel drive", "fwd": "front drive"}


## "rear drive, 300 hp, 1,240 kg"
static func spec_line(id: String) -> String:
	var v: Dictionary = SPECS.get(id, SPECS[STARTER])
	return "%s, %d hp, %s kg" % [DRIVE_NAMES.get(v["drive"], ""), int(v["hp"]), thousands(int(v["mass"]))]


## Whether a car is yours: the first one always is, the rest are won in duels. Saved in drift.cfg: [garage] won; the dev
## switch that opens them all is [dev] unlock_all (the maps and races too: ladder.gd).
static func owns(cfg: ConfigFile, id: String) -> bool:
	return id == STARTER or bool(cfg.get_value("dev", "unlock_all", false)) or won(cfg, id)


static func won(cfg: ConfigFile, id: String) -> bool:
	return (cfg.get_value("garage", "won", []) as Array).has(id)


static func thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## The Evo's road numbers (speed, pull, size), as drift.gd's constants.
const BASE := {
	"SPEED": 330.0, "STRONG_PULL": 250.0, "ACCEL": 140.0, "SCRUB": 220.0, "FLOOR": 140.0,
	"FLOW_TURN": 1.35, "CAR_LEN": 76.0, "CAR_R": 17.0,
}

## The drift: every car drifts when a side is held (the angle swinging towards the one asked for, deeper the
## longer it's held; let go and it straightens). What differs is how easy that is (docs/handling-research.md,
## section 10). The cars go by tier (their place in ORDER, cheapest to dearest): a dearer car answers quicker,
## holds its angle steadier (no overshoot on a switch or a release), drifts deeper and keeps a tighter line; a
## cheaper one is a little slower to answer, swings past the angle and back and runs a little wider: still
## drifting all the way, it just takes more feel. A drift costs every car the same speed.
const DRIFT := {
	"K": [15.0, 26.0],  # how hard it swings towards the angle asked for: cheapest .. dearest
	"zeta": [0.48, 0.92],  # how settled the swing is (lower overshoots and swings back)
	"angle": [[30.0, 46.0], [34.0, 52.0]],  # the angle asked for: a light hold .. held on (degrees)
	"deep": 16.0,  # held on the same side, it keeps deepening by up to this many degrees
	"turn": [0.88, 1.08],  # how tightly the drift bends the line
}
## The cars that came later, each one's tier given here: its place in ORDER leaves the other cars' tiers (how they drive) alone.
const TIERS := {"pickup": 0.08, "buggy": 0.72}
## Each car's own character on top of its tier: a strength and a weakness (ABOUT says them). k: how quickly it
## answers (x); zeta: how settled (+, lower bounces); angle: degrees deeper (+) or shallower; turn: how tight
## its line (x).
const IDENTITY := {
	"datsun": {"angle": 5.0, "zeta": -0.08, "k": 0.92},  # big floaty angles; slow to settle
	"pickup": {"angle": 7.0, "turn": 0.94, "k": 0.97},  # its light tail swings right out; a wide line
	"evo": {"turn": 1.08, "angle": -5.0},  # a tight, precise line; a shallow drift
	"s14": {"k": 1.12, "angle": 3.0, "zeta": -0.1},  # quick and deep; a little lively
	"r34": {"zeta": 0.05, "turn": 1.05, "k": 0.85},  # very steady, tight; slow to change sides
	"mustang": {"angle": 6.0, "k": 0.82},  # huge angles; slow to switch
	"buggy": {"k": 1.2, "angle": -4.0, "turn": 1.05, "zeta": -0.05},  # light: the quickest to change sides; a shallow drift
	"polestar": {"zeta": 0.05, "turn": 0.9},  # rock steady; the widest line
	"shelby": {"angle": 7.0, "k": 1.12, "zeta": -0.16},  # deepest and quickest; a touch of overshoot
}
## Real speed differences squeezed into a band every car can drift in (the weakest still pulls about three
## quarters as hard as the Evo, top speeds within about 15%).
const BAND := 0.46

static var _cache := {}


static func handling(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var e: Dictionary = SPECS["evo"]
	var v: Dictionary = SPECS.get(id, e)
	var h := BASE.duplicate(true)
	var pw: float = (v["hp"] / v["mass"]) / (e["hp"] / e["mass"])  # power for its weight, against the Evo's
	var launch := sqrt(pw * e["t100"] / v["t100"])
	var pull := 1.0 + (sqrt(pw) - 1.0) * BAND
	# its tier: 0 the cheapest car .. 1 the dearest
	var ranked := ORDER.filter(func(c: String) -> bool: return not TIERS.has(c))
	var tier: float = TIERS.get(id, float(ranked.find(id)) / float(ranked.size() - 1) if ranked.has(id) else 0.5)
	h["TIER"] = tier
	h["SPEED"] = BASE["SPEED"] * clampf(pow(v["top"] / e["top"], 0.6), 0.85, 1.15)
	h["ACCEL"] = BASE["ACCEL"] * maxf(0.75, 1.0 + (launch - 1.0) * BAND)
	h["STRONG_PULL"] = minf(h["SPEED"] - 30.0, BASE["STRONG_PULL"] * pull)
	h["SCRUB"] = BASE["SCRUB"]  # (a drift costs every car the same speed)
	h["FLOOR"] = BASE["FLOOR"]
	# (a faster car's drift bends its line faster too, so at its own speed it holds the same road)
	h["FLOW_TURN"] = BASE["FLOW_TURN"] * lerpf(DRIFT["turn"][0], DRIFT["turn"][1], tier) * h["STRONG_PULL"] / BASE["STRONG_PULL"]
	h["CAR_LEN"] = BASE["CAR_LEN"] * v["len"] / e["len"]
	h["CAR_R"] = BASE["CAR_R"] * v["wid"] / e["wid"]
	# the drift's swing: its spring and how settled it is
	var me: Dictionary = IDENTITY.get(id, {})
	var k: float = lerpf(DRIFT["K"][0], DRIFT["K"][1], tier) * float(me.get("k", 1.0))
	h["SPRING"] = k
	h["DAMP"] = 2.0 * clampf(lerpf(DRIFT["zeta"][0], DRIFT["zeta"][1], tier) + float(me.get("zeta", 0.0)), 0.3, 1.0) * sqrt(k)
	var a0: Array = DRIFT["angle"][0]
	var a1: Array = DRIFT["angle"][1]
	var more: float = me.get("angle", 0.0)
	h["FLOW_ANGLE"] = [lerpf(a0[0], a1[0], tier) + more, lerpf(a0[1], a1[1], tier) + more]
	h["FLOW_TURN"] = float(h["FLOW_TURN"]) * float(me.get("turn", 1.0))
	# what the stats show: grip (how tight and steady it holds a line)
	h["GRIP"] = lerpf(4.5, 8.0, tier)
	_cache[id] = h
	return h


## A drift's state for slide_step: the body's angle to its travel (b) and how fast it's swinging (w), and how
## long a side, and that same side, have been held.
static func new_slide() -> Dictionary:
	return {"b": 0.0, "w": 0.0, "hold": 0.0, "same": 0.0, "prev": 0}


## One step of the drift, `dt` seconds on: the angle swings towards the one asked for (none when let go),
## springy and damped as the car's tier says. side: the side held (-1, 0, 1); pace: 0..1 how much it has to
## swing with (nothing standing still).
static func slide_step(h: Dictionary, st: Dictionary, side: int, pace: float, dt: float) -> void:
	st["hold"] = float(st["hold"]) + dt if side != 0 else 0.0
	st["same"] = float(st["same"]) + dt if side != 0 and side == int(st["prev"]) else 0.0
	st["prev"] = side
	var ang: Array = h["FLOW_ANGLE"]
	var want := 0.0
	if side != 0:
		var deg := lerpf(ang[0], ang[1], smoothstep(0.0, 1.2, float(st["hold"])))
		deg += DRIFT["deep"] * smoothstep(1.2, 3.5, float(st["same"]))
		want = side * deg_to_rad(deg) * pace
	var b: float = st["b"]
	var w: float = st["w"]
	w += ((want - b) * h["SPRING"] - w * h["DAMP"]) * dt
	b = clampf(b + w * dt, -1.25, 1.25)
	if absf(b) >= 1.25:
		w = 0.0
	st["b"] = b
	st["w"] = w
