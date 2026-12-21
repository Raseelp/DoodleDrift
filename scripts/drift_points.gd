extends RefCounted
## Time attack scores drift points instead of time (Raseel, 2026-12-21): the switch, the medal targets and the lap's time
## limit, read by timed_map.gd (the laps) and ui/front.gd (the map page). ON false: the timed laps as they were.

const ON := true
const RATE := 170.0  # gold points for each second of the map's gold time (hard on purpose)
const MEDALS := [1.0, 0.6, 0.35]  # gold, silver, bronze as parts of gold
## Each map's share of RATE, so gold is as hard everywhere: about 3 times what a test bot drifting the whole lap
## scored there (city 5,800, airport 3,700, parking lot 3,900, winter 8,900 with the starter car, 2026-12-21). The
## airport and the parking lot have fewer corners to drift; the winter village's ice keeps the car sliding.
const MAP_K := {"city": 1.0, "airport": 0.6, "mall": 0.55, "winter": 1.12}
## The time a lap must be done in, as a part of the map's gold time: strict, a little over what the bot took drifting
## the whole lap (city 114 s, airport 109, parking lot 122, winter 151 with the starter car), so gold has to be won
## in about as long as a clean drifting lap takes. Faster cars get less time, as they get lower targets.
const LIMIT := true
const LIMIT_K := {"city": 1.25, "airport": 1.1, "mall": 1.1, "winter": 1.2}


## Gold in points for a gold time on a map.
static func gold(gold_time: float, map := "") -> float:
	return snappedf(gold_time * RATE * float(MAP_K.get(map, 1.0)), 100.0)


## The seconds a lap may take on a map (0: no limit).
static func limit(gold_time: float, map := "") -> float:
	if not (ON and LIMIT):
		return 0.0
	return snappedf(gold_time * float(LIMIT_K.get(map, 1.2)), 5.0)
