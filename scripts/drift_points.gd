extends RefCounted
## Drift points: how they are counted, each map's target and time limit, what is paid besides, and what the points open. Read
## by drift.gd (the scoring), timed_map.gd (the laps), race.gd (the bonus for winning), ladder.gd (the maps) and ui/front.gd.
## Every number here was measured with tools/score_bot.gd (docs/scoring.md says how, and what came out).

const ON := true  # the drift trial scores drift points. false: a lap against the clock, its time limit the time to beat
## A drift pays more the faster it goes. A change of sides raises the multiplier
## only if the drift before it earned something, and the higher multiplier pays from then on, not for what was driven
## before. false: every slide pays, and the whole chain is multiplied at its end.
const SCORE_V2 := true
## Whether a drift pays only where the road bends to its side (on a straight the number just stops climbing). Tried, and too hard to
## reach a target with (Raseel, 2026-12-22): a drift pays anywhere on the road.
const BENDS_ONLY := false
const TOP := 4  # the highest multiplier (SCORE_V2)
const BEND := [0.10, 0.34]  # (BENDS_ONLY) rad the road turns round the car: from here a drift pays, and here it pays all
const EASE := 0.3  # s it takes to pay fully, or to stop paying
## The open road's free run is "just drive": no points, no end. Over a red line the car is turned back onto the road.
## false: the free run as it was (points, a best, and a crash that ends it).
const JUST_DRIVE := true

## One target for each map, the same for every car (Raseel, 2026-12-22): a bit hard with the car a player has by then (city
## Kumo, airport Doro, parking lot Inazuma, winter village Kaze S2). Reaching it opens the duel.
const TARGET := {"city": 8500, "airport": 9500, "mall": 10500, "winter": 12500}
const HARD := {"city": 11500, "airport": 13000, "mall": 14500, "winter": 17000}  # beating it wins the special paint of the car you drive (ladder.gd skin): a first guess
## What a drift is worth on each map. As driven, the parking lot's few bends gave the least of all and the village's ice three
## times the city's; so the targets rise from map to map, and no map is the one to earn points on.
const WORTH := {"city": 1.0, "airport": 1.0, "mall": 1.5, "winter": 0.5}
const LIMIT := {"city": 125, "airport": 120, "mall": 120, "winter": 120}  # s a lap may take
const LEFT_PTS := 150  # points for each second left at the line
const WIN := {"duel": 3000, "1": 4000, "2": 3000}  # for winning a duel, and for 1st and 2nd in an elimination


static func target(map: String) -> float:
	return float((TARGET if ON else LIMIT).get(map, 0))


## The seconds a lap may take (0: no limit).
static func limit(map: String) -> float:
	return float(LIMIT.get(map, 0)) if ON else 0.0


static func hard(map: String) -> float:
	return float(HARD.get(map, INF)) if ON else INF


## Each car's special paint (the pictures: art/ui/win/paint_*).
const PAINT := {"datsun": "web", "pickup": "flames", "evo": "tiger", "s14": "blossom", "r34": "eclipse", "mustang": "hot steel", "buggy": "hornet",
	"polestar": "dragon", "shelby": "northern lights"}
