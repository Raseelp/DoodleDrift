extends RefCounted
## Every vehicle described by its real specs, and the game's handling numbers worked out from them. The
## numbers are scaled from the Evo's, so with the Evo's own specs every formula gives exactly the numbers it
## has always driven with (the constants in drift.gd). A heavier, longer vehicle swings slower and wider; more
## power for its weight pulls harder; rear drive slides deeper and lets go more easily than all-wheel drive.
## A vehicle that isn't a car (a bus, later) is just another line here.

## mass kg, power hp, drive ("rwd", "awd", "fwd"; "awd_r" = rear-biased all-wheel), length / width /
## wheelbase m, top speed km/h, 0-100 km/h s, share of the weight on the front axle.
## Measured from each car's own model (where its tyres touch the ground), for its tyre marks: "tr" the
## tyres' centre lines either side of the middle, "fa" / "ra" the front and rear axles from the centre, m.
const SPECS := {
	"evo": {"mass": 1420.0, "hp": 280.0, "drive": "awd", "len": 4.50, "wid": 1.81, "wb": 2.65, "top": 250.0, "t100": 5.0, "front": 0.60, "tr": 0.734, "fa": 1.269, "ra": -1.308},
	"s14": {"mass": 1240.0, "hp": 300.0, "drive": "rwd", "len": 4.50, "wid": 1.73, "wb": 2.525, "top": 245.0, "t100": 5.2, "front": 0.55, "tr": 0.853, "fa": 1.335, "ra": -1.292},
	"r34": {"mass": 1560.0, "hp": 330.0, "drive": "awd_r", "len": 4.60, "wid": 1.785, "wb": 2.665, "top": 250.0, "t100": 4.9, "front": 0.56, "tr": 0.747, "fa": 1.326, "ra": -1.301},
	"supra": {"mass": 1570.0, "hp": 320.0, "drive": "rwd", "len": 4.52, "wid": 1.81, "wb": 2.55, "top": 250.0, "t100": 4.6, "front": 0.53, "tr": 0.851, "fa": 1.297, "ra": -1.261},
	"polestar": {"mass": 2350.0, "hp": 600.0, "drive": "awd", "len": 4.585, "wid": 1.958, "wb": 2.742, "top": 250.0, "t100": 4.2, "front": 0.50, "tr": 0.918, "fa": 1.319, "ra": -1.153},
}

## The garage: what each costs in confetti (placeholders until the gameplay plan sets them) and how it is
## described on its note at the meet. The Evo is everyone's first car.
const ORDER := ["evo", "s14", "r34", "supra", "polestar"]
const PRICES := {"evo": 0, "s14": 600, "r34": 1500, "supra": 1400, "polestar": 2400}
const ABOUT := {
	"evo": "sharp and steady,|grips the moment you let go",
	"s14": "light and loose,|the easiest to swing round",
	"r34": "grippy and quick,|harder to hold sideways",
	"supra": "big power, long fast slides,|a heavy nose",
	"polestar": "huge pull, very heavy,|slow to swing",
}
const DRIVE_NAMES := {"rwd": "rear drive", "awd": "all-wheel drive", "awd_r": "all-wheel drive", "fwd": "front drive"}


## "rear drive, 300 hp, 1,240 kg"
static func spec_line(id: String) -> String:
	var v: Dictionary = SPECS.get(id, SPECS["evo"])
	return "%s, %d hp, %s kg" % [DRIVE_NAMES.get(v["drive"], ""), int(v["hp"]), thousands(int(v["mass"]))]


static func thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## The Evo's numbers (the same as drift.gd's constants).
const BASE := {
	"SPEED": 330.0, "STRONG_PULL": 250.0, "ACCEL": 140.0, "SCRUB": 220.0,
	"TURN": 2.7, "GRIP": 6.0, "ALIGN": 2.2, "YAW_LAG": 6.0, "DRIFT_IN": 4.5, "DRIFT_OUT": 1.4,
	"FLOW_ANGLE": [32.0, 50.0], "FLOW_SPRING": 22.0, "FLOW_DAMP": 6.5, "FLOW_TURN": 1.35,
	"CAR_LEN": 76.0, "CAR_R": 17.0,
}

## How loose the rear is, by drive: 0 = all-wheel (the Evo), 1 = rear drive.
const LOOSE := {"awd": 0.0, "awd_r": 0.35, "rwd": 1.0, "fwd": -0.5}

static var _cache := {}


static func handling(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var e: Dictionary = SPECS["evo"]
	var v: Dictionary = SPECS.get(id, e)
	var h := BASE.duplicate(true)
	var m: float = v["mass"] / e["mass"]
	var inertia: float = m * pow(v["wb"] / e["wb"], 2.0)  # how hard it is to swing round (mass x wheelbase²)
	var pw: float = (v["hp"] / v["mass"]) / (e["hp"] / e["mass"])  # power for its weight, against the Evo's
	var loose: float = LOOSE.get(v["drive"], 0.0)
	h["SPEED"] = BASE["SPEED"] * pow(v["top"] / e["top"], 0.6)
	h["ACCEL"] = BASE["ACCEL"] * sqrt(pw * e["t100"] / v["t100"])  # pulling: power for its weight, and its launch
	h["STRONG_PULL"] = minf(h["SPEED"] - 30.0, BASE["STRONG_PULL"] * sqrt(pw))
	h["SCRUB"] = BASE["SCRUB"] / pow(m, 0.25)  # heavy cars carry a little more speed through a slide
	var swing := 1.0 / sqrt(inertia)
	h["TURN"] = BASE["TURN"] * swing
	h["YAW_LAG"] = BASE["YAW_LAG"] * swing
	h["FLOW_SPRING"] = BASE["FLOW_SPRING"] * swing
	h["FLOW_DAMP"] = BASE["FLOW_DAMP"] * sqrt(swing)  # (the same settling: damping goes with the spring's root)
	h["FLOW_TURN"] = BASE["FLOW_TURN"] * maxf(0.9, pow(m, -0.25))  # heavy: a wider line (never so wide it misses the corners)
	h["GRIP"] = BASE["GRIP"] * pow(m, -0.3) * (1.0 - 0.1 * loose)
	h["ALIGN"] = BASE["ALIGN"] * (1.0 - 0.15 * loose) * sqrt(v["front"] / e["front"])
	h["DRIFT_IN"] = BASE["DRIFT_IN"] * (1.0 + 0.15 * loose)
	h["DRIFT_OUT"] = BASE["DRIFT_OUT"] * (1.0 - 0.15 * loose)
	var deep := 1.0 + 0.08 * loose  # rear drive holds a deeper angle
	h["FLOW_ANGLE"] = [BASE["FLOW_ANGLE"][0] * deep, BASE["FLOW_ANGLE"][1] * deep]
	h["CAR_LEN"] = BASE["CAR_LEN"] * v["len"] / e["len"]
	h["CAR_R"] = BASE["CAR_R"] * v["wid"] / e["wid"]
	_cache[id] = h
	return h
