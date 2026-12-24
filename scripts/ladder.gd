extends RefCounted
## What opens what, worked out from the save. On each map the drift trial comes first; reaching its target opens the duel,
## and winning the duel opens the elimination. The next map opens by coming first or second in that, or by the drift points
## earned in all (GOAL), whichever comes first.
## The save keeps the points twice: [points] earned only grows and opens the maps, [points] left is there to be spent.
## The dev switch that opens everything is [dev] unlock_all (the cars too: vehicles.gd).

const Vehicles = preload("res://scripts/vehicles.gd")
const ORDER := ["city", "airport", "mall", "winter"]  # (the open road is always open)
const KEPT := {"city": "map_city_lap2", "airport": "map_airport4", "mall": "map_mall2", "winter": "map_winter2"}  # where each keeps its times (timed_map.gd)
const PRIZE := {"city": "pickup", "airport": "evo", "mall": "s14", "winter": "r34"}  # the maps with a duel and an elimination, and the car the duel is for
const GOAL := {"airport": 350000, "mall": 850000, "winter": 1700000}  # the points earned in all that open each map
const MEDALS := 3  # the target reached is kept as this many (it was a gold medal); an older save's bronze and silver still add up to it
const THROUGH := 2  # an elimination: this place or better opens the next map
const TEXT := {"airport": "The airport is now open.", "mall": "The parking lot is now open.", "winter": "The winter village is now open.",
	"city_duel": "The duel is now open.", "city_knockout": "The elimination is now open.",
	"airport_duel": "The duel is now open.", "airport_knockout": "The elimination is now open.",
	"mall_duel": "The duel is now open.", "mall_knockout": "The elimination is now open.",
	"winter_duel": "The duel is now open.", "winter_knockout": "The elimination is now open."}
const PLACE := {"city": "in the city", "airport": "at the airport", "mall": "in the parking lot", "winter": "in the village"}


## Whether the drift trial's target has been reached on a map, with any car.
static func reached(cfg: ConfigFile, map: String) -> bool:
	return medals(cfg, map) >= MEDALS


static func medals(cfg: ConfigFile, map: String) -> int:
	var sum := 0
	if cfg.has_section(KEPT[map]):
		for key in cfg.get_section_keys(KEPT[map]):
			if key.begins_with("medal_run_"):  # (one for each car)
				sum += int(cfg.get_value(KEPT[map], key))
	return maxi(sum, int(cfg.get_value(KEPT[map], "medal_run", 0)))  # (the best of them all: an older save has only that)


static func _done(cfg: ConfigFile, map: String) -> bool:
	if PRIZE.has(map):
		return int(cfg.get_value("knockout", map, 9)) <= THROUGH
	return reached(cfg, map)


## Points earned in a run: into both counts. A map whose goal is passed stays open for good, whatever the goals become later.
static func add_points(cfg: ConfigFile, pts: int) -> void:
	if pts <= 0:
		return
	var all := int(cfg.get_value("points", "earned", 0)) + pts
	cfg.set_value("points", "earned", all)
	cfg.set_value("points", "left", int(cfg.get_value("points", "left", 0)) + pts)
	var by: Array = (cfg.get_value("ladder", "by_points", []) as Array).duplicate()
	for map: String in GOAL:
		if all >= int(GOAL[map]) and not by.has(map):
			by.append(map)
	cfg.set_value("ladder", "by_points", by)


## The points earned in all, and how many open this map.
static func toward(cfg: ConfigFile, map: String) -> Vector2i:
	return Vector2i(int(cfg.get_value("points", "earned", 0)), int(GOAL.get(map, 0)))


## Whether a map ("airport") or a way to play it ("city_duel") has been opened by playing.
static func _earned(cfg: ConfigFile, id: String) -> bool:
	var map := id.get_slice("_", 0)
	match id.trim_prefix(map):
		"_duel":
			return reached(cfg, map) or Vehicles.won(cfg, PRIZE[map])
		"_knockout":
			return Vehicles.won(cfg, PRIZE[map])
	var k := ORDER.find(id)
	return k <= 0 or (cfg.get_value("ladder", "by_points", []) as Array).has(id) or _earned(cfg, ORDER[k - 1]) and _done(cfg, ORDER[k - 1])


static func is_open(cfg: ConfigFile, id: String) -> bool:
	return bool(cfg.get_value("dev", "unlock_all", false)) or _earned(cfg, id)


## All that has been opened so far (asked before a result is saved and after, to tell what it opened).
static func opened(cfg: ConfigFile) -> Array:
	return TEXT.keys().filter(func(id: String) -> bool: return _earned(cfg, id))


## The line for what is open now and wasn't `before`; "" if nothing is. It is kept ([news] open) until the menu has shown its
## lock opening (home_menu.gd).
static func news(cfg: ConfigFile, before: Array) -> String:
	var got := fresh(cfg, before)
	if got.is_empty():
		return ""
	cfg.set_value("news", "open", due(cfg, "open") + got)
	return TEXT[got[0]]


## What is open now and wasn't `before` (one run's points may open a map as well as what the run itself opened).
static func fresh(cfg: ConfigFile, before: Array) -> Array:
	var now := opened(cfg)
	return now.filter(func(id: String) -> bool:
		return not before.has(id) and not (id.ends_with("_duel") and now.has(id.get_slice("_", 0) + "_knockout")))  # (not a duel that is won already)


## What opens it: two lines, and how far you have got ("" if there is nothing to count).
static func wants(cfg: ConfigFile, id: String) -> Array:
	var map := id.get_slice("_", 0)
	if id.ends_with("_knockout"):
		return ["Win the duel to open it.", "", ""]
	if id.ends_with("_duel"):
		return ["Reach the target in the drift trial", "%s to open it." % PLACE[map], ""]
	var far := toward(cfg, id)
	return ["Earn %s drift points, or finish 1st or 2nd" % Lino.thousands(far.y), "in the elimination %s." % PLACE[ORDER[ORDER.find(id) - 1]], "%s so far" % Lino.thousands(far.x)]


## What has been won and not been shown yet: "open" (maps and ways to play) or "cars".
static func due(cfg: ConfigFile, kind: String) -> Array:
	return (cfg.get_value("news", kind, []) as Array).duplicate()


## A car's special paint: won by beating any map's hard target with it.
static func skin(cfg: ConfigFile, car: String) -> bool:
	return bool(cfg.get_value("skins", "won_" + car, false))


static func win_skin(cfg: ConfigFile, car: String) -> void:
	cfg.set_value("skins", "won_" + car, true)


## These have been shown on the page of the run that won them (a map or a way to play as "open" keeps it, a car by its id).
static func shown(cfg: ConfigFile, ids: Array) -> void:
	for kind: String in ["open", "cars"]:
		var had := due(cfg, kind)
		var keep := had.filter(func(id: String) -> bool: return not ids.has(id))
		if keep.size() != had.size():
			cfg.set_value("news", kind, keep)


## Dev: as if nothing had been won yet (the targets, the points, the cars, the places). The times and the ghosts stay.
static func forget(cfg: ConfigFile) -> void:
	for section: String in KEPT.values():
		if cfg.has_section(section):
			for key in cfg.get_section_keys(section):
				if key.begins_with("medal_") or key.begins_with("hard_"):
					cfg.erase_section_key(section, key)
	for section in ["knockout", "elimination_lost", "news", "points", "ladder", "skins", "looks"]:
		if cfg.has_section(section):
			cfg.erase_section(section)
	for k in range(1, 6):  # (the getaways: ui/getaways.gd)
		if cfg.has_section_key("chase", "far_%d" % k):
			cfg.erase_section_key("chase", "far_%d" % k)
	if cfg.has_section_key("chase", "got"):
		cfg.erase_section_key("chase", "got")
	cfg.set_value("garage", "won", [])
