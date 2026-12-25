extends RefCounted
## The switches of the fuller open road (docs/open-road-plan.md): one for each thing. All of them false is the road as it was
## before. (static var, not const: a test run can turn one off without touching this file.)

static var GROUND := true  # the ground goes on behind the first row (open_ground.gd)
static var HILLS := true  # and rises in green hills along the highway
static var SEA_WHOLE := true  # no white wedges in the docks' sea beside a sharp bend (street.gd _sea)
static var SUBURB := true  # the suburb, a sixth place: homes with gardens, a church, allotments, a school (street.gd DISTRICTS)
static var CITY := true  # the town is a city: blocks with flat roofs behind the first row, more towers, hardly a house with a garden
static var CHANGES := true  # places that look alike never follow each other, each comes round in turn, and a long stretch of the rush and the chase has two
static var SIGHTS := true  # the big bridge and the dam come in every mode (drift.gd _sight_now)
# in town
static var MARKET := true
static var BURGER := true
static var HOTEL := true
static var FAIR := true  # the funfair with its big wheel
static var BUSES := true  # the bus station
static var PLAYGROUND := true
static var STROLLERS := true  # people with a dog or on a bike, well back on the pavement
# the docks
static var FISHING := true  # the fishermen's quay and their boats
static var LIGHTHOUSE := true
static var BOATS := true  # boats and a ferry under way
# the highway
static var TURBINES := true
static var SHEEP := true
static var TRACTOR := true
static var PLANE := true  # lands at the airport as you come by
# the industry
static var GOODS := true  # the goods siding
static var PIPES := true
static var YARDS := true  # fuller yards
static var SMOKE := true  # rises from the chimneys (off: drawn on, as before)
# the mountains
static var LOOKS := true  # five looks of the pass (mountains.gd)
static var COPTER := true
# anywhere
static var TREES := true  # each place its own trees (no palms beside firs)
static var TRAINS := true
static var BIRDS := true
static var FLAGS := true
static var SOUNDS := true  # a train and the plane, quiet, under the engine
