extends RefCounted
## What opens what, worked out from the save. The maps open in order. On each, the time attack comes first; its medals open
## the duel, winning the duel opens the elimination, and coming first or second in that opens the next map. A map without
## races yet opens the next one by its medals alone.
## The dev switch that opens everything is [dev] unlock_all (the cars too: vehicles.gd).

const Vehicles = preload("res://scripts/vehicles.gd")
const ORDER := ["city", "airport", "mall", "winter"]  # (the open road is always open)
const KEPT := {"city": "map_city_lap2", "airport": "map_airport4", "mall": "map_mall2", "winter": "map_winter2"}  # where each keeps its times (timed_map.gd)
const PRIZE := {"city": "pickup", "airport": "evo", "mall": "s14", "winter": "r34"}  # the maps with a duel and an elimination, and the car the duel is for
const MEDALS := 3  # a bronze is one, a silver two, a gold three; those of different cars add up
const THROUGH := 2  # an elimination: this place or better opens the next map
const TEXT := {"airport": "The airport is open now.", "mall": "The parking lot is open now.", "winter": "The winter village is open now.",
	"city_duel": "The duel is open now.", "city_knockout": "The elimination is open now.",
	"airport_duel": "The duel is open now.", "airport_knockout": "The elimination is open now.",
	"mall_duel": "The duel is open now.", "mall_knockout": "The elimination is open now.",
	"winter_duel": "The duel is open now.", "winter_knockout": "The elimination is open now."}
const PLACE := {"city": "in the city", "airport": "at the airport", "mall": "in the parking lot", "winter": "in the village"}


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
	return medals(cfg, map) >= MEDALS


## Whether a map ("airport") or a way to play it ("city_duel") has been opened by playing.
static func _earned(cfg: ConfigFile, id: String) -> bool:
	var map := id.get_slice("_", 0)
	match id.trim_prefix(map):
		"_duel":
			return medals(cfg, map) >= MEDALS or Vehicles.won(cfg, PRIZE[map])
		"_knockout":
			return Vehicles.won(cfg, PRIZE[map])
	var k := ORDER.find(id)
	return k <= 0 or _earned(cfg, ORDER[k - 1]) and _done(cfg, ORDER[k - 1])


static func is_open(cfg: ConfigFile, id: String) -> bool:
	return bool(cfg.get_value("dev", "unlock_all", false)) or _earned(cfg, id)


## All that has been opened so far (asked before a result is saved and after, to tell what it opened).
static func opened(cfg: ConfigFile) -> Array:
	return TEXT.keys().filter(func(id: String) -> bool: return _earned(cfg, id))


## The line for what is open now and wasn't `before`; "" if nothing is. It is kept ([news] open) until the menu has shown its
## lock opening (home_menu.gd).
static func news(cfg: ConfigFile, before: Array) -> String:
	var now := opened(cfg)
	for id: String in now:
		if not before.has(id) and not (id.ends_with("_duel") and now.has(id.get_slice("_", 0) + "_knockout")):  # (not a duel that is won already)
			cfg.set_value("news", "open", due(cfg, "open") + [id])
			return TEXT[id]
	return ""


## What opens it: two lines, and how far you have got ("" if there is nothing to count).
static func wants(cfg: ConfigFile, id: String) -> Array:
	var map := id.get_slice("_", 0)
	if id.ends_with("_knockout"):
		return ["Win the duel to open it.", "", ""]
	if not id.ends_with("_duel"):
		map = ORDER[ORDER.find(id) - 1]
		if PRIZE.has(map):
			return ["Finish 1st or 2nd in the elimination", "%s to open it." % PLACE[map], ""]
	return ["Get 3 medals %s to open it." % PLACE[map], "A silver counts as 2, a gold as 3.", "%d of 3 medals so far" % mini(medals(cfg, map), MEDALS)]


## What has been won and not been shown yet: "open" (maps and ways to play) or "cars".
static func due(cfg: ConfigFile, kind: String) -> Array:
	return (cfg.get_value("news", kind, []) as Array).duplicate()


## Dev: as if nothing had been won yet (the medals, the cars, the places). The times and the ghosts stay.
static func forget(cfg: ConfigFile) -> void:
	for section: String in KEPT.values():
		if cfg.has_section(section):
			for key in cfg.get_section_keys(section):
				if key.begins_with("medal_"):
					cfg.erase_section_key(section, key)
	for section in ["knockout", "news"]:
		if cfg.has_section(section):
			cfg.erase_section(section)
	cfg.set_value("garage", "won", [])
