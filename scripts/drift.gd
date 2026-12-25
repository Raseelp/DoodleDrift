extends Node2D
const FxLight = preload("res://scripts/fx_light.gd")
const PerfDrive = preload("res://scripts/perf_drive.gd")
const SafetyNet = preload("res://scripts/safety_net.gd")
## Doodle Drift (prototype). A toy car drifts down an endless hand-drawn road on a sheet of paper, seen from
## above. There is no ordinary steering: hold the left or right half of the screen and, after a short hold
## (dev setting), the car flicks into a drift that way; let go and the tyres grip and it straightens. Hard
## drifts scuff and then rip the paper. Stay between the lines for combos.
##
## Drawing is split so little is redrawn each frame: each stretch of road, and each finished skid or tear,
## is drawn once into its own node; only the marks still being made, the car and the words redraw.

signal home_requested
signal again_requested
signal map_requested(event: String)  # a map against the clock: "city", "mall", "airport" or "winter" (main.gd)

const DrawNode = preload("res://scripts/draw_node.gd")
const Radio = preload("res://scripts/radio.gd")
const Scribbles = preload("res://scripts/scribbles.gd")
const Inks = preload("res://scripts/inks.gd")
const Street = preload("res://scripts/street.gd")
const Spectators = preload("res://scripts/spectators.gd")
const Depth = preload("res://scripts/depth.gd")
const Towers = preload("res://scripts/towers.gd")
const FpsMeter = preload("res://scripts/ui/fps_meter.gd")
const Wonders = preload("res://scripts/wonders.gd")
const Mountains = preload("res://scripts/mountains.gd")
const OpenGround = preload("res://scripts/open_ground.gd")
const RoadsideLife = preload("res://scripts/roadside_life.gd")
const TyreFx = preload("res://scripts/tyre_fx.gd")
const WindFx = preload("res://scripts/wind_fx.gd")
const SmokeFx = preload("res://scripts/smoke_fx.gd")
const LeafFx = preload("res://scripts/leaf_fx.gd")
const DustFx = preload("res://scripts/dust_fx.gd")
const WakeFx = preload("res://scripts/wake_fx.gd")
const TearFx = preload("res://scripts/tear_fx.gd")
const MudFx = preload("res://scripts/mud_fx.gd")
const SlickFx = preload("res://scripts/slick_fx.gd")
const Roadside = preload("res://scripts/roadside.gd")
const Hydrants = preload("res://scripts/hydrants.gd")
const Siren = preload("res://scripts/siren.gd")
const StartPage = preload("res://scripts/start_page.gd")
const PauseNote = preload("res://scripts/pause_note.gd")

## Cars: a sheet of 64 baked headings (8 x 8, first picture facing right, then clockwise).
## "painted": the car's length in the first picture, px (measured from the sheet: the sheets are kept
## compressed on the graphics chip, so they're never read back to measure them in the game).
const CARS := {
	"evo": {"name": "Inazuma", "sheet": "res://cars/inazuma.png", "px": 192, "painted": 154, "fx": "leaves"},  # (our own car: tools/make_car.gd)
	"s14": {"name": "Kaze S2", "sheet": "res://cars/kaze.png", "px": 192, "painted": 154, "fx": "wind"},  # (our own car: tools/make_car.gd)
	"r34": {"name": "Tsuki", "sheet": "res://cars/tsuki.png", "px": 192, "painted": 154, "fx": "dust"},  # (our own car: tools/make_car.gd)
	"polestar": {"name": "Nishiki", "sheet": "res://cars/nishiki.png", "px": 192, "painted": 154, "fx": "wake"},  # (our own car: tools/make_car.gd)
	"mustang": {"name": "Hagane", "sheet": "res://cars/hagane.png", "px": 192, "painted": 154, "fx": "forge"},  # (our own car: tools/make_car.gd)
	"shelby": {"name": "Okami", "sheet": "res://cars/okami.png", "px": 192, "painted": 154, "siren": true, "fx": "tear"},  # (our own car: tools/make_car.gd)
	"pickup": {"name": "Doro", "sheet": "res://cars/doro.png", "px": 192, "painted": 154, "fx": "mud"},  # (our own car: tools/make_car.gd)
	"buggy": {"name": "Hayate", "sheet": "res://cars/hayate.png", "px": 192, "painted": 138, "fx": "slick"},  # (our own car: tools/make_car.gd)
	"datsun": {"name": "Kumo", "sheet": "res://cars/kumo.png", "px": 192, "painted": 154, "fx": "smoke"},  # (our own car: tools/make_car.gd)
}
const Vehicles = preload("res://scripts/vehicles.gd")
const Ladder = preload("res://scripts/ladder.gd")
const DriftPoints = preload("res://scripts/drift_points.gd")
## Papers: seamless textures, no printed lines.
const PAPERS := {
	"white": {"name": "White printer", "tex": "res://paper/white.jpg"},
	"sketch": {"name": "Cream sketch", "tex": "res://paper/sketch.jpg"},
	"kraft": {"name": "Kraft brown", "tex": "res://paper/kraft.jpg"},
	"recycled": {"name": "Recycled grey", "tex": "res://paper/recycled.jpg"},
}
## Dev: a rival to watch driving the city by itself (city_map.gd _watch).
const WATCH := {"off": {"name": "Off"}, "pickup": {"name": "Doro"}}
## Dev: how high the camera sits above the car (lower: the hills, bridges and decks feel stronger). In
## the order of their heights: the settings show one bar more for each.
const DEPTHS := {"off": {"name": "Off (flat)", "d": 0.0}, "strong": {"name": "Strong", "d": 750.0}, "normal": {"name": "Normal", "d": 1100.0}, "gentle": {"name": "Gentle", "d": 1600.0}}
## Dev: start the run where something new is, so it can be seen at once. The run is held in that district,
## and the thing turns up early and often (every time it's due). Applies when the settings close.
const JUMPS := {
	"off": {"name": "Off (normal run)"},
	"downtown": {"name": "Downtown", "district": "downtown"},
	"docks": {"name": "Docks (sea, ships)", "district": "docks"},
	"industrial": {"name": "Industrial", "district": "industrial"},
	"suburb": {"name": "Suburb", "district": "suburb"},
	"pass": {"name": "Mountain pass (hills)", "district": "pass"},
	"highway": {"name": "Highway (farms)", "district": "highway"},
	"overpass": {"name": "Overpass", "district": "highway", "feature": "overpass"},
	"river": {"name": "River gorge and bridge", "district": "pass", "feature": "river"},
	"crest": {"name": "Crest (car leaves the ground)", "district": "highway", "feature": "crest"},
	"skyscraper": {"name": "Skyscrapers", "district": "downtown", "landmark": "skyscraper"},
	"football": {"name": "Football stadium", "district": "downtown", "landmark": "football"},
	"american": {"name": "American football", "district": "downtown", "landmark": "american"},
	"cricket": {"name": "Cricket ground", "district": "highway", "landmark": "cricket"},
	"airport": {"name": "Airport", "district": "highway", "landmark": "airport"},
	"railway": {"name": "Railway", "district": "industrial", "landmark": "railway"},
	"station": {"name": "Railway station", "district": "industrial", "landmark": "railway", "feature": "station"},
	"crane": {"name": "Dock crane", "district": "docks", "landmark": "crane"},
	"bigbridge": {"name": "Big bridge over a wide river", "district": "highway", "feature": "bigbridge"},
	"dam": {"name": "Dam", "district": "pass", "feature": "dam"},
	# what fills the plots, every plot that has room for it
	"block": {"name": "Town buildings", "district": "downtown", "plot": "block"},
	"shops": {"name": "Shops", "district": "downtown", "plot": "shops"},
	"homes": {"name": "Homes and garages", "district": "downtown", "plot": "homes"},
	"tower": {"name": "City towers", "district": "downtown", "plot": "tower"},
	"garage": {"name": "Multi-storey car park", "district": "downtown", "plot": "garage"},
	"carpark": {"name": "Car park", "district": "downtown", "plot": "carpark"},
	"park": {"name": "Park", "district": "downtown", "plot": "park"},
	"petrol": {"name": "Petrol station", "district": "downtown", "plot": "petrol"},
	"roadblock": {"name": "Side roads and roadblocks", "district": "industrial"},
	"containers": {"name": "Container stacks", "district": "docks", "plot": "containers"},
	"warehouse": {"name": "Warehouses", "district": "docks", "plot": "warehouse"},
	"yard": {"name": "Fenced yards", "district": "industrial", "plot": "yard"},
	"shed": {"name": "Factory sheds", "district": "industrial", "plot": "shed"},
	"factory": {"name": "Brick factory", "district": "industrial", "plot": "factory"},
	"tanks": {"name": "Storage tanks", "district": "industrial", "plot": "tanks"},
	"forest": {"name": "Woods", "district": "pass", "plot": "forest"},
	"rocks": {"name": "Rocks", "district": "pass", "plot": "rocks"},
	"farm": {"name": "Farmyard", "district": "highway", "plot": "farm"},
	"market": {"name": "Market street", "district": "downtown", "plot": "market"},
	"burger": {"name": "Burger place", "district": "downtown", "plot": "burger"},
	"hotel": {"name": "Hotel", "district": "downtown", "plot": "hotel"},
	"fair": {"name": "Funfair", "district": "downtown", "landmark": "fair"},
	"buses": {"name": "Bus station", "district": "downtown", "landmark": "buses"},
	"playground": {"name": "Playground", "district": "downtown", "landmark": "playground"},
	"school": {"name": "School", "district": "suburb", "landmark": "school"},
	"church": {"name": "Church", "district": "suburb", "plot": "church"},
	"allotments": {"name": "Allotments", "district": "suburb", "plot": "allotments"},
	"fishing": {"name": "Fishing quay", "district": "docks", "plot": "fishing"},
	"pipeway": {"name": "Pipes", "district": "industrial", "plot": "pipeway"},
	"goods": {"name": "Goods siding", "district": "industrial", "landmark": "goods"},
	"turbines": {"name": "Wind turbines", "district": "highway", "landmark": "turbines"},
	"sheep": {"name": "Sheep", "district": "highway", "plot": "sheep"},
	"tractor": {"name": "Tractor at work", "district": "highway", "plot": "tractor"},
	"ploughed": {"name": "Ploughed fields", "district": "highway", "plot": "fields", "field": 0},
	"crops": {"name": "Crop rows", "district": "highway", "plot": "fields", "field": 1},
	"meadow": {"name": "Meadow", "district": "highway", "plot": "fields", "field": 2},
	"stubble": {"name": "Stubble and bales", "district": "highway", "plot": "fields", "field": 3},
	"orchard": {"name": "Orchard", "district": "highway", "plot": "fields", "field": 4},
	"vineyard": {"name": "Vineyard", "district": "highway", "plot": "fields", "field": 5},
	"polytunnels": {"name": "Polytunnels", "district": "highway", "plot": "fields", "field": 6},
	"pond": {"name": "Pond", "district": "highway", "plot": "fields", "field": 7},
	"pivot": {"name": "Round irrigated field", "district": "highway", "plot": "fields", "field": 8},
}
static var jump_forced := false  # a jump held the district last run (so turning it off lets go of it)
const SLOPE_K := 700.0  # speed (px/s) gained or lost per unit of slope (downhill faster, uphill slower)
const GRAVITY := 300.0  # px/s²: pulls the car back down after a crest throws it
const FLOW_ROAD := 1.45  # how much wider and rounder the road is (made for the always-sliding handling)

const SPEED := 330.0  # top speed: only reached on a long straight (the pull fades above STRONG_PULL)
const STRONG_PULL := 250.0  # full acceleration up to here ...
const TOP_EASE := 0.45  # ... then it creeps towards the top (1/s): about 4 s of straight to get near 280
const OFF_SPEED := 140.0  # across the line
const ACCEL := 140.0  # pulling away (px/s²): from a standstill at the start, and back up after leaving the line
const SCRUB := 220.0  # sliding sideways bleeds speed (px/s² at a full sideways slide), as a real drift does ...
const DRIFT_FLOOR := 140.0  # ... but never below this; let go and the car pulls back up through the gears
## Automatic gearbox: the speed (px/s) at which each gear runs out; a long straight reaches 5th.
const GEAR_TOP := [80.0, 145.0, 210.0, 280.0, 360.0]
const IDLE_RPM := 1000.0
const SHIFT_RPM := 7000.0  # changes up here ...
const PULL_RPM := 3600.0  # ... and lands about here in the next gear
const CAR_LEN := 76.0
const CAR_R := 17.0
const STEP := 8.0  # road centre points this far apart
var first_straight := 160.0  # px of straight road a run begins on
const R_MIN := 120.0  # the tightest corner (centre line): the car's own drift circle (~85-107 px) plus room
const SAVE := "user://drift.cfg"
## Real recordings (sounds/CREDITS.txt). Each kind has one or more takes, picked at random.
const SOUNDS := {
	"rip": ["res://sounds/rip_a.ogg", "res://sounds/rip_b.ogg"],
	"coin": ["res://sounds/coin_1.ogg", "res://sounds/coin_2.ogg"],
	"can": ["res://sounds/rush/can_1.ogg", "res://sounds/rush/can_2.ogg"],
	"bump": ["res://sounds/bump.ogg"],
	"crash": ["res://sounds/crash.ogg"],
	"stamp": ["res://sounds/ui/stamp_1.ogg", "res://sounds/ui/stamp_2.ogg", "res://sounds/ui/stamp_3.ogg"],
	"combo": ["res://sounds/ui/combo.ogg"],
	"clip": ["res://sounds/ui/clip.ogg"],
	"circle": ["res://sounds/ui/circle.ogg"],
	"sign": ["res://sounds/ui/sign.ogg"],
	"penalty": ["res://sounds/ui/penalty.ogg"],
	"start": ["res://sounds/ui/start.ogg"],
	"finish": ["res://sounds/ui/finish.ogg"],
	"best": ["res://sounds/ui/best.ogg"],
	"medal": ["res://sounds/ui/medal.ogg"],
	"cheer_small": ["res://sounds/crowd/cheer_small.ogg"],
	"pop": ["res://sounds/ui/popper_1.ogg", "res://sounds/ui/popper_2.ogg", "res://sounds/ui/popper_3.ogg", "res://sounds/ui/popper_4.ogg"],
	"rustle": ["res://sounds/ui/rustle.ogg"],
	"cheer_big": ["res://sounds/crowd/cheer_big.ogg"],
	"plane_land": ["res://sounds/amb/plane_land.ogg"],
	"plane_slow": ["res://sounds/amb/plane_slow.ogg"],
	"runway": ["res://sounds/amb/runway.ogg"],
	"siren": ["res://sounds/amb/siren.ogg"],
	"train": ["res://sounds/amb/train.ogg"],
	"train_horn": ["res://sounds/amb/train_horn.ogg"],
	# the garage: real recordings (BigSoundBank, CC0; cut for the game by tools/real_sounds.py)
	"studio_in": ["res://sounds/studio_in.ogg"],
	"studio_out": ["res://sounds/studio_out.ogg"],
	"swoosh": ["res://sounds/swoosh.ogg"],
	"screech": ["res://sounds/screech.ogg"],
	"cheer": ["res://sounds/cheer.ogg"],
	"shutter": ["res://sounds/shutter.ogg"],
}
## Real recordings in numbered sets, sounds/<path>_1.ogg, _2... (tools/pack_sounds.py, sounds/CREDITS.txt): [path, how many].
const SETS := {
	"tree": ["hit/tree", 5], "twig": ["hit/twig", 3], "leaves": ["hit/leaves", 4], "wood": ["hit/wood", 9], "wood_big": ["hit/wood_big", 1],
	"soft": ["hit/soft", 6], "wall": ["hit/wall", 6], "metal": ["hit/metal", 5], "plate": ["hit/plate", 5], "pole": ["hit/pole", 5],
	"rattle": ["hit/rattle", 5], "plastic": ["hit/plastic", 6], "snow": ["hit/snow", 5], "scrape": ["hit/scrape", 1],
	"land": ["car/land", 2], "splash": ["car/splash", 2], "burst": ["hit/burst", 2], "wade": ["car/wade", 3], "horn": ["car/horn", 4],
	"whoa": ["voice/whoa", 12], "oof": ["voice/oof", 6], "wow": ["voice/wow", 3], "ooh_crowd": ["crowd/ooh", 7],
	"moo": ["amb/moo", 3], "roar": ["crowd/roar", 5], "announce": ["crowd/announce", 11],
}
## What each kind of thing sounds like when the car hits it: [set, dB, pitch], played together.
const HIT := {
	"tree": [["tree", 0.0, 1.0], ["leaves", -3.0, 1.0], ["twig", -7.0, 1.0]],
	"bush": [["leaves", 0.0, 1.0], ["twig", -9.0, 1.2]],
	"wood": [["wood", 0.0, 1.0]],
	"crate": [["wood_big", 0.0, 1.0], ["wood", -5.0, 1.1]],
	"wall": [["wall", 0.0, 1.0]],
	"stone": [["wall", 0.0, 0.85]],
	"car": [["metal", 0.0, 1.0], ["plate", -2.0, 1.0]],
	"pole": [["pole", 0.0, 1.0]],
	"metal": [["metal", 0.0, 1.15], ["pole", -6.0, 0.9]],
	"fence": [["rattle", 0.0, 1.0]],
	"rail": [["rattle", -1.0, 0.9], ["scrape", -4.0, 1.0]],
	"plastic": [["plastic", 0.0, 1.0]],
	"snow": [["snow", 0.0, 1.0]],
	"hay": [["snow", -1.0, 0.75], ["leaves", -5.0, 0.8]],
	"tyre": [["soft", 0.0, 0.8]],
	"person": [["soft", 0.0, 1.1]],
	"case": [["soft", 0.0, 0.95], ["plastic", -6.0, 0.8]],
}
## Background music (music/CREDITS.txt). The dev setting picks one, shuffles them, or turns it off.
const TRACKS := {
	"black_diamond": {"name": "Black Diamond (drum & bass)", "path": "res://music/black_diamond.ogg"},
	"space_city": {"name": "Space City (synthwave)", "path": "res://music/space_city.ogg"},
	"awake": {"name": "Awake! (breakbeat)", "path": "res://music/awake.ogg"},
	"the_rush": {"name": "The Rush (electronic)", "path": "res://music/the_rush.ogg"},
	"midnight_cruiser": {"name": "Midnight Cruiser (groove)", "path": "res://music/midnight_cruiser.ogg"},
}
const MUSIC_CHOICES := {
	"shuffle": {"name": "Shuffle"},
	"black_diamond": {"name": "Black Diamond (drum & bass)"},
	"space_city": {"name": "Space City (synthwave)"},
	"awake": {"name": "Awake! (breakbeat)"},
	"the_rush": {"name": "The Rush (electronic)"},
	"midnight_cruiser": {"name": "Midnight Cruiser (groove)"},
}
## Engine sounds, each car its own (rendered with Engine Simulator from an engine like its real one:
## tools/engines). Loops at full throttle (on_<rpm>) and with the throttle shut (off_<rpm>), at each of these
## revs; they cross-fade as the revs climb, and between on and off as the throttle lifts for a change.
## "generic" is the old single loop, for a car without its own.
const ENGINES := {
	"evo": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 7000, 7500]},  # 4G63T: 2.0 turbo four
	"s14": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 7000]},  # SR20DET: 2.0 turbo four
	"r34": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 7000, 8000]},  # RB26DETT: 2.6 twin turbo six
	"polestar": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 6500]},  # 2.0 turbo four with an electric motor's whine
	"mustang": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 6500]},  # a big cross-plane V8
	"shelby": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 6500]},  # the same V8, supercharged
	"datsun": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 6500]},  # a straight six
	"pickup": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 6500]},  # a big-block truck V8 (Chevrolet 454)
	"buggy": {"rpm": [1000, 2000, 3000, 4000, 5000, 6000, 7000, 8000]},  # a high-revving VTEC four (Honda B18C)
	"generic": {"layers": [["res://sounds/engine_generic/loop_5.ogg", 3000.0]]},
}
## The road's ink, per drawing style: texture, colour, width, chance a stroke is gone over again, chance of
## a hand smudge. 0 pencil, 1 blue ballpoint, 2 black marker, 3 soft 4B pencil, 4 pencil with centre dashes.
const INK := {
	0: ["pencil", Color(0.17, 0.17, 0.2, 0.95), 4.4, 0.4, 0.35],
	1: ["ballpoint", Color(0.12, 0.2, 0.55, 0.95), 2.8, 0.1, 0.0],
	2: ["marker", Color(0.08, 0.08, 0.1, 0.92), 5.0, 0.0, 0.0],
	3: ["pencil_soft", Color(0.13, 0.13, 0.15, 0.95), 5.6, 0.3, 0.6],
	4: ["pencil", Color(0.17, 0.17, 0.2, 0.95), 4.2, 0.4, 0.3],
}
const HAZE := {"tear": 0.2, "mud": 0.2, "slick": 0.3}  # how much tyre smoke, where a car's own trail has to be seen through it
const MARK_POINTS := 28  # a skid or tear being drawn is handed to a still node after this many points

## Kept for the whole session: the 3D car model (slow to load) and each car sheet's measured length.
static var model_cache := {}
static var page_tex := {}  # page and stroke textures, the hand font
static var car_len_px := {}
const SHEET_TILT_COS := 0.8660254  # the cars' pictures are drawn from 30 degrees off overhead (tools/render_cars.gd)
var car_spec: Dictionary = {}  # the driven car's real measures (vehicles.gd SPECS), for where its tyres are
var car_pipe := Vector3.ZERO  # (where its exhaust is: vehicles.gd EXHAUST)
var car_fade := 1.0  # the car's picture, faded while the garage's close look has it (garage.gd)

var rng := RandomNumberGenerator.new()
var view := Vector2.ZERO
var clock := 0.0
var state := "play"  # home, play, crashed, summary
var start_home := false  # set before adding: begin parked at the start line, the home screen (start_page.gd)
var start_page: StartPage
var no_road: Array = []  # world rects the road must not run through (the start page's gear and settings)
var steer_hint := preload("res://scripts/ui/steer_hint.gd").new(self)  # how to steer, on the first drive of all
var hud_foot := 0.0  # what stands at the foot of the screen already (the rush's dial): lessons keep above it
var earned0 := 0  # the points earned in all before this run
var hold_lock := false  # the start hold is being ignored (see _input_side)
var carry_hold := false  # a finger still down from holding DRIVE in the garage: it counts as a hold to start
var map_cover: ColorRect  # the paper coming over the pit as the car leaves for another map
var off_line := false
var home_hold := 0.0  # how long a side has been held on the start page (a short hold starts the run)
const HOLD_TO_START := 0.25
var pause_btn: Button

# The car
var pos := Vector2.ZERO
var heading := -PI * 0.5
var vdir := -PI * 0.5  # the way it is actually travelling
var yaw := 0.0
var speed := 0.0  # each run pulls away from a standstill
var slip := 0.0
var road_k := FLOW_ROAD  # road size factor
var slip_v := 0.0  # how fast the slide angle is swinging (rad/s)
var slide := Vehicles.new_slide()  # the drift's state (vehicles.gd slide_step)
var held_side := 0
var steer := 0.0  # the held side, eased: -1 left .. 1 right
var drift_amt := 0.0  # 0 gripping .. 1 full drift, eased in and out
var spin := 0.0
var crash_t := 0.0
var prev_best := 0  # best score before this run
var hud_best := -1
var best_flip := -1.0  # clock when the total went past your best (RaceFx: chips and "new best")
var fx_zoom := 1.0  # a moment pushing the camera in (RaceFx.thrown)
var fx_shake := Vector2.ZERO
var hud_style := "free"  # "lap": the maps against the clock draw their own top (timed_map._lap_hud)  # the best total, read once when the screen is first drawn (redesign: the bar to your best)
var car_tex: Texture2D
var car_px := 192
var car_scale := 1.0
var hd: Dictionary = Vehicles.handling(Vehicles.STARTER)  # the driven car's handling, from its real specs (vehicles.gd)

# The road: centre points, their widths, running length
var roams := false  # (a place to drive about in, not one road: city_map.gd)
var edge_sides: Array = [-1.0, 1.0]  # which of its edges _chunk strokes
var road := PackedVector2Array()
var widths := PackedFloat32Array()
var lens := PackedFloat32Array()
var road_dir := -PI * 0.5
var progress_i := 0
var history: Array = []  # the last few pieces, so none repeats too soon
var phase := -1  # which phrase of the rhythm: calm, build, peak, release (PHRASES)
var phrase_left := 0  # blocks left in this phrase
var pending_corners: Array = []  # corners of the block being tried
var corners: Array = []  # every drift corner ahead: {apex, len, side, r, kind}, for scoring later
var last_side := 1.0
var same_run := 0
var fallbacks := 0  # blocks that could not fit (for tuning)
var style := 0  # how the edges are drawn: pencil, ballpoint, marker, crayon, dashed
var piece_w := 1.0  # the width this piece wants, against the normal width
var page_under: Node2D  # show-through and page edges, under the road ink
var page_over: Node2D  # staples, over it
var page_bits: Array = []  # {node, len}
var next_page := 2500.0
var next_decor := 600.0
var page_no := 0
var scrib: Scribbles  # notes, doodles, abandoned roads, sticky notes (scribbles.gd)
var street: Street  # districts and the street around the road (street.gd)
var crowd: Spectators  # people watching at corners and walking downtown (spectators.gd)
var depth: Depth  # real height: the world drawn as a camera above the car sees it (depth.gd)
var wonders: Wonders  # the big set pieces: the big bridge, the dam (wonders.gd)
var moving: RoadsideLife  # what moves beside the open road (roadside_life.gd)
var open_ground: OpenGround  # the ground behind the first row (open_ground.gd)
var mountains: Mountains  # the pass's hand-drawn mountains either side of the road (mountains.gd)
var car_z := 0.0  # the car's height (on the ground: the ground's)
var over_group: CanvasGroup  # raised things drawn over the car (decks, the upper road): fades while the car is under them
var crossings: Array = []  # where the track crosses itself: {x, h, r0, r1, up_a, up_b, low_a, low_b (lengths), mat}
var wreck: Node  # the car breaking at the end of a run (rush.gd, crash_view.gd)
var on_upper: Dictionary = {}  # the crossing whose upper road the car is on now (empty: none)
var car_vz := 0.0
var airborne := false
var inks: Inks  # what the pens mean: red edges, highlighter, dots, crayon, ink (inks.gd)
var seams: Array = []  # page edges ahead: {y, x0, x1, hit, len}
var jolt_t := -9.0
var jolt_k := 0.0  # how hard the last bump was (0.5 a page edge)
var prev_y := 0.0
var walls := false  # every edge of the road is a red line (rush.gd)
var chunks: Array = []  # {node, end_len}: each piece of road drawn once

# On the paper
var live_skid := [null, null, null, null]  # the skid each tyre is drawing (rears, then fronts): {pts, a, col, w}
var skid_on := [false, false]  # rears, fronts: marking now
var skid_tip := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]  # where each tyre is now: the live line always reaches it
var skid_quiet := 0.0  # how long the car has been gripping with no side held; the marks stop after SKID_GRACE
const SKID_GRACE := 0.6
var live_tear := [null, null]  # {pts, w, seed}
var mark_group := 24  # how many finished marks share a node (timed_map.gd has fewer, so that they fade bit by bit)
var still_marks: Array = []
var prune_jobs: Array = []  # (the clean-up behind the car still to do: _track does one a frame)
var mark_bucket: Node2D
var bucket: Array = []  # the triangles of the group being filled (_mark_parts), and how many marks are in it
var bucket_n := 0
var tri_idx := PackedInt32Array()
var towers: Towers  # the tall buildings that really stand up (towers.gd)
var world: Node2D  # everything on the paper (the 3D cameras film it; the screen hides it then)
const PACE := 1.18  # how much quicker than vehicles.gd's numbers everything about the car's speed is, everywhere
## The camera while driving, measured from Absolute Drift's own play (frame by frame): it looks down from a slant,
## with the whole place turned a little on the screen, and neither ever changes. Only where it looks moves.
const YAW := 0.646  # 37 degrees: how far the place is turned on the screen
const PITCH := 1.117  # 64 degrees down from level (straight down would be 90)
const LENS := 0.852  # how far the eye is, in screen heights (60 degrees up and down)
const PIT_PITCH := 1.03  # in the pit, before a run: lower and closer, with a wider lens, so the pit and all in it stand up
const PIT_LENS := 0.68  # (it eases into the drive's own as the car pulls away)
const ZOOM := 1.12
const LEAD := Vector2(0.12, 0.11)  # the furthest it looks ahead of the car, as a part of the screen's width and height
const TILT_SECS := 2.2  # from the start page's view into the drive's
const START_JOIN := 26  # the road point the car comes out of the pit to
var flow := Vector2.ZERO  # the car's velocity, smoothed: what the camera goes by (never the drift's swing)
var lead := Vector2.ZERO  # how far ahead of the car the camera looks, eased
var tilt_t := 1.0  # 0: the start page, seen straight down .. 1: the drive's slant
var home_at := Vector2.ZERO  # where the start page's view was when the drive began
var home_z := 1.0
var page_at := Vector2.ZERO  # on the start page: what the camera looks at, how close, and how far it leans over (0: straight
var page_z := 1.0  # down on the sheet .. 1: the drive's own slant, in the pit)
var page_lean := 0.0
var cam_rot := 0.0
var car_tall := 1.0  # the car stretched up the screen, where the ground is seen at a slant
var car_off := Vector2.ZERO  # and shown higher by this, when it is off the ground or up a ramp there
var cam_goal_zoom := 1.0
var cam_goal_pos := Vector2.ZERO
var eye := Vector2.INF  # see _ease_eye
var eye_v := Vector2.ZERO
var eye_was := Vector2.ZERO
var car_model := ""
var flakes: Array = []  # torn paper bits flying
var car_siren := false  # it has a light bar, flashing (siren.gd)
var car_fx := ""  # the car's own effect, if it has one ("wind": the Kaze, "smoke": the Kumo, "leaves": the Inazuma, "dust": the Tsuki, "forge": the Hagane, "wake": the Nishiki, "tear": the Okami, "mud": the Doro, "slick": the Hayate)
var wind: WindFx  # the Kaze's own trail: flecks of its paint (wind_fx.gd)
var smoke: SmokeFx  # the Kumo's: one drawn bank of smoke (smoke_fx.gd)
var leaves: LeafFx  # the Inazuma's: maple leaves blown up off the road (leaf_fx.gd)
var wake: WakeFx  # the Nishiki's: a wake on the road (wake_fx.gd)
var roadside: Roadside  # what the car runs into beside the road (roadside.gd)
var hydrants: Hydrants  # the fire hydrants, their water, and who slides in it
var tear: TearFx  # the Okami's: the page ripped open (tear_fx.gd)
var mud: MudFx  # the Doro's: thin mud with its tread in it (mud_fx.gd)
var slick: SlickFx  # the Hayate's: wide marks of rubber, bits of it, sparks (slick_fx.gd)
var dust: DustFx  # the Tsuki's: moon dust with stars in it (dust_fx.gd)
var fx: TyreFx  # smoke and rubber while sliding, graphite and eraser crumbs while tearing (tyre_fx.gd)
var words: Array = []

# The run
var score := 0.0
var mult := 1
## Points (2026-11-26, after Absolute Drift, Forza and real drift judging): only drifting scores.
## A chain runs while the car drifts past CHAIN_DEG: points per second from the slide's angle (40% just
## above it, full from 65, nothing past 90), more along the edge of the line, plus clips.
## The chain gathers them before the combo (as Forza does); the combo multiplies the whole chain when it
## is stamped. A switch of sides raises the combo (up to x9) once the meter
## (side_pts) has SWITCH_PTS in it. A short grace (longer while swapping) carries the chain over a dip;
## when it runs out, or on the line, a bump or a crash, the whole chain is banked: stamped in red ink and
## counted into the total.
## Since 2026-12-22 the combo no longer multiplies the whole chain: drift_points.gd SCORE_V2 (false: as above).
var flights: Array = []  # clip points flying up to the chain: {pts, from (screen), t, col}
const FLIGHT := 0.55  # how long they take to reach it
var live_t := -9.0  # when clip points last landed in the chain (its pulse)
var mult_t := -9.0  # when the combo last went up (its pulse)
var total_t := -9.0  # when a stamp last landed in the total (its pulse)
var swap_wait := false  # this low-angle moment already got the longer swap wait
var side_pts := 0.0  # the combo meter: points (as shown, before the combo) since it last cashed in; a swap before it is full carries it over
var chain_mile := 0  # how many 500s the chain has passed (one ping each)
var chain_on := false
var chain_pts := 0.0
var chain_side := 0.0
var chain_grace := 0.0  # seconds left before an idle chain is banked
const CHAIN_GRACE := 0.6  # just long enough to swing through a side switch
var bend_pay := 0.0  # how much a drift pays here, 0 to 1, eased (drift_points.gd BEND)
var worth := 1.0  # what a drift is worth on this map (drift_points.gd WORTH)
var quiet := false  # the points are counted but never shown or heard (a race, the checkpoint rush)
var paid := 0  # of this run's points, how many are in the points total already (_pay)
const SWITCH_PTS := 80.0  # a side switch only raises the combo once the meter has this many points (as shown, before the combo)
const SWAP_GRACE := 1.4  # ... but swinging over to the other side (holding it) may take this long in all
const CHAIN_DEG := 25.0  # below this angle the chain is not being kept up
var stamps: Array = []  # {pts, t, rot}: banked, flying up, not yet counted into the total
var merged_t := -9.0  # when the last stamp was counted in (the old total is crossed out)
var merged_from := 0
const STAMP_HOLD := 0.8  # a stamp sits this long, then slides into the total
var best_combo := 1
var dist := 0.0
var on_road := true
var touches := {}
var cam: Camera2D
var paper: Polygon2D
var paper_at := Vector2(INF, INF)
var road_layer: Node2D
var marks_layer: Node2D
var live: Node2D  # marks still being drawn
var top: Node2D  # car, flakes, words
var hud: Node2D
var ui: CanvasLayer
var overlay: Control
var front: Front  # the pages over the pit (redesign), or null
var squeal: AudioStreamPlayer  # loops all run; its volume and pitch follow the slide
var squeal_vol := 0.0
## Tyre sound: the one squeal loop follows the slide. Two extra layers (a light-slide scrub and a start chirp)
## are kept behind USE_SCRUB / USE_CHIRP but switched off: they didn't sound right.
var scrub: AudioStreamPlayer
var scrub_vol := 0.0
var chirp: AudioStreamPlayer
var chirp_left := 0.0
var chirp_t := -10.0
var chirp_slip := 0.0  # last frame's slip, to catch the moment it lets go
var wob := 0.0
const CHIRP_LEN := 0.22
const USE_CHIRP := false  # the start chirp sounded like a screech: off
const USE_SCRUB := false  # the extra light-slide layer: off, back to the one original squeal
var shots: Array[AudioStreamPlayer] = []  # a few players for one-off sounds
var near_shots: Array[AudioStreamPlayer2D] = []  # and for those that happen somewhere: heard from where they are
var near_i := 0
var ears: AudioListener2D  # where the positioned sounds are heard from: the car, turned as the screen is
var last_take := {}  # set -> the take played last (never the same twice in a row)
var voice_t := -9.0  # when someone last called out (one at a time)
var voice_p: AudioStreamPlayer2D  # and the player saying it
var said_kind := {}  # call -> when it was last heard
const SAME_CALL := 5.0
const CRY_REST := {"oof": 3.0, "ooh_crowd": 6.0}  # s of quiet before it may be heard again (see _may_cry)
const CRY_ANY := 14.0  # s by the clock on the wall between any two voices, in every mode, whoever it is and whatever happened to them,
const CRY_SAME := 40.0  # and until the same call is heard again: people call out all along a pursuit, and it was one person screaming on and on
const CRY_END := 5.0  # (the crowd's "ooh!" as a run ends)
static var cried := {}  # call -> when it was heard ("" for any), ms. Kept over a new start: each run began with one
var asked_kind := {}  # when each was last asked for, heard or not
var ooh_t := -9.0
var amb: AudioStreamPlayer  # the place's own background (a loop)
var amb_name := ""
var amb_vol := 0.0
var loops: Array = []  # sounds that go on at a place (a helicopter's rotors, a fire, a car's engine): {p, db, want, vol}, see loop_at
var surf: AudioStreamPlayer  # the tyres on a loose surface off the road (gravel, snow): a loop
var surf_name := ""
var surf_vol := 0.0
var shot_i := 0
var snd := {}
var rip_t := -9.0
var engine_layers: Array = []  # [full throttle player, throttle shut player (or null), rpm it was recorded at]
var engine_top := 7800.0  # the car's own top revs, that the game's revs (1000 to 7800) are spread over
var engine_bov := false
var gear := 1
var rpm := IDLE_RPM
var shift_t := -9.0
var engine_id := ""  # whose engine is loaded (reloading the same one would restart its loops)
## DRIVE held in the close look: from the moment it fills, the car's engine (here, not the close look's own)
## blips and holds its revs ready to launch, through the camera flying back, until the car pulls away; then
## the revs ease down into the car's own as it gets going.
var launch_t := -1.0  # seconds since DRIVE filled, while it waits to pull away (-1: not waiting)
var launch_go := -1.0  # seconds since it pulled away, while the held revs hand over (-1: done)
const LAUNCH_RPM := 4300.0
const START_CATCH := 0.75  # in the car's start sound, when the engine catches (tools/engines/install_starts.py)
var starter: AudioStreamPlayer  # the car's engine starting: the starter cranking, then it catching
var drive_carry := false  # DRIVE filled and still held: that finger steers once the run is yours
var fingers := {}  # every finger down and where (x), even one the page took (the DRIVE button)


func _ready() -> void:
	rng.randomize()
	SafetyNet.reset()  # (a new map: the last one's slow moments aren't carried over)
	view = get_viewport_rect().size
	# (on a phone the screen grows once the system bars hide, after this: kept up to date, or anything placed
	# from it, like the close look's car over its parked sprite, sits off by the difference)
	get_viewport().size_changed.connect(func() -> void: view = get_viewport_rect().size)
	var cfg := _load()
	_retired(cfg)
	for k in CARS:
		if not car_len_px.has(CARS[k]["sheet"]):
			car_len_px[CARS[k]["sheet"]] = float(CARS[k]["painted"])
	var car_id := String(cfg.get_value("dev", "car", Vehicles.STARTER))
	if not CARS.has(car_id):
		car_id = Vehicles.STARTER
	var car: Dictionary = CARS[car_id]
	hd = Vehicles.handling(car_id)
	_quicken()
	car_spec = Vehicles.SPECS[car_id]
	car_pipe = Vehicles.EXHAUST.get(car_id, Vector3(-2.2, 0.3, 0.3))
	var pap: Dictionary = PAPERS.get(String(cfg.get_value("dev", "paper", "white")), PAPERS["white"])
	var jump: Dictionary = JUMPS.get(String(cfg.get_value("dev", "jump", "off")), JUMPS["off"])
	if jump.has("district"):
		Street.force = jump["district"]
		jump_forced = true
	elif jump_forced:
		Street.force = ""
		jump_forced = false
	car_tex = load(car["sheet"])
	car_fx = String(car.get("fx", ""))
	car_siren = car.get("siren", false)
	car_model = String(car.get("model", ""))
	car_px = int(car["px"])
	if not car_len_px.has(car["sheet"]):
		car_len_px[car["sheet"]] = _painted_width(car_tex.get_image(), car_px)
	car_scale = hd["CAR_LEN"] / maxf(8.0, float(car_len_px[car["sheet"]]))
	_build(load(pap["tex"]))
	_weather("drive" if _just_drive() and not start_home else "")
	street.force_feature = String(jump.get("feature", ""))
	street.force_landmark = String(jump.get("landmark", ""))
	street.force_plot = String(jump.get("plot", ""))
	Street.Kit3.force_field = int(jump.get("field", -1))
	if street.force_feature == "overpass":
		street.next_over = 0.0
	elif street.force_feature == "river":
		street.next_river = 0.0
	if street.force_landmark != "":
		street.next_landmark = 500.0
	_sound_setup()
	if start_home:  # the start page's layout first: the road keeps clear of its gear and settings
		start_page = StartPage.new()
		start_page.layout(self)
		no_road = start_page.keep_clear()
		street.keep_clear = no_road
	road.append(Vector2.ZERO)
	widths.append(150.0 * road_k)
	lens.append(0.0)
	_extend(-PI * 0.5, first_straight if start_page == null else StartPage.MOUTH_S + 30.0, 0.0)  # a straight start (longer out of the pit: the car turns onto it)
	_chunk(0)
	_grow_road()
	pos = road[2]
	prev_y = pos.y
	cam_goal_pos = pos
	if not start_home:  # a quick restart: no empty paper below the start line, it begins at the screen's bottom
		_aim(pos, _drive_zoom(), 1.0)
	if start_home:
		state = "home"
		pause_btn.visible = false
		add_child(start_page)
		start_page.setup(self)  # puts the car into its tricks at the meet
		if Front.ON:  # the redesign's pages over it (scripts/ui/front.gd)
			var layer := CanvasLayer.new()
			layer.layer = 7
			add_child(layer)
			front = Front.new()
			layer.add_child(front)
			front.setup(self)
		prev_y = pos.y
		page_z = start_page.start_zoom  # the settings view after a rebuild, else the page
		page_at = start_page.start_cam
		page_lean = start_page.start_lean
		_aim(page_at, page_z, page_lean)


# ---------------------------------------------------------------- nodes

func _build(paper_tex: Texture2D) -> void:
	world = Node2D.new()
	world.visibility_layer = 2
	depth = Depth.new()
	add_child(depth)
	depth.setup(self)
	_set_depth(String(_load().get_value("dev", "depth", "normal")))
	world.material = depth.ground_mat  # everything on the paper is drawn through it (see _on_node_added)
	get_tree().node_added.connect(_on_node_added)
	add_child(world)
	paper = Polygon2D.new()
	paper.texture = paper_tex
	paper.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	world.add_child(paper)
	page_under = Node2D.new()
	world.add_child(page_under)
	var street_layer := Node2D.new()  # kerbs, lines and the rest of the street: under the road's pencil edges
	world.add_child(street_layer)
	roadside = Roadside.new()
	add_child(roadside)
	street = Street.new()
	add_child(street)
	street.setup(self, street_layer)
	road_layer = Node2D.new()
	world.add_child(road_layer)
	crowd = Spectators.new()  # over the road's edges, under the car
	world.add_child(crowd)
	crowd.setup(self)
	page_over = Node2D.new()
	world.add_child(page_over)
	scrib = Scribbles.new()
	add_child(scrib)
	scrib.setup(self, page_under, page_over)
	inks = Inks.new()
	add_child(inks)
	inks.setup(self, page_over)
	marks_layer = Node2D.new()
	world.add_child(marks_layer)
	live = DrawNode.new()
	live.draw_fn = _draw_live
	world.add_child(live)
	fx = TyreFx.new()
	world.add_child(fx)
	fx.density = 1.0  # (the effects are lighter for all: fx_light.gd)
	top = DrawNode.new()
	top.draw_fn = _draw_top
	top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	world.add_child(top)
	over_group = CanvasGroup.new()
	over_group.set_meta("flat", true)  # (its children bring their own height materials)
	over_group.material = depth.hole_mat  # (a see-through patch round the car while it is under a big bridge's towers)
	world.add_child(over_group)
	towers = Towers.new()
	add_child(towers)
	towers.setup(self)
	inks.guide_node.z_index = 0  # (a teaching note: over the car and its marks, but under what stands up)
	world.move_child(inks.guide_node, towers.layer.get_index())
	world.add_child(fx.over)
	wind = WindFx.new()
	wind.density = fx.density
	world.add_child(wind)
	smoke = SmokeFx.new()
	smoke.g = self
	smoke.density = fx.density
	world.add_child(smoke)
	leaves = LeafFx.new()
	leaves.g = self
	leaves.density = fx.density
	world.add_child(leaves)
	dust = DustFx.new()
	dust.g = self
	dust.density = fx.density
	world.add_child(dust)
	wake = WakeFx.new()
	wake.g = self
	wake.density = fx.density
	world.add_child(wake)
	tear = TearFx.new()
	tear.g = self
	tear.density = fx.density
	world.add_child(tear)
	mud = MudFx.new()
	mud.g = self
	mud.density = fx.density
	world.add_child(mud)
	slick = SlickFx.new()
	slick.g = self
	slick.density = fx.density
	world.add_child(slick)
	_wear(_my_car())
	roadside.setup(self, top)
	hydrants = Hydrants.new()
	add_child(hydrants)
	hydrants.setup(self)
	wonders = Wonders.new()
	add_child(wonders)
	wonders.setup(self)
	mountains = Mountains.new()
	add_child(mountains)
	mountains.setup(self)
	_tex_soon()
	open_ground = OpenGround.new()
	add_child(open_ground)
	open_ground.setup(self)
	moving = RoadsideLife.new()
	add_child(moving)
	moving.setup(self)
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	var root := Control.new()
	root.theme = Game.ui_theme
	root.size = view
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	hud = DrawNode.new()
	hud.draw_fn = _draw_hud
	root.add_child(hud)
	pause_btn = PauseSign.new()
	pause_btn.position = Vector2(view.x - 24 - 84, _top() + 8)
	pause_btn.pressed.connect(_pause)
	root.add_child(pause_btn)


## The time of day and the weather of this way to play (map_weather.gd; "": a dry day). Before any house is made.
var night: Node
var weather: RefCounted


func _weather(way: String, snow := false) -> void:
	Street.Kit.lit = null  # (another map's, that is only just going)
	Towers.Ink.lit = null
	var w: GDScript = preload("res://scripts/map_weather.gd")
	if w.of(way) != "":
		weather = w.new()
		weather.begin(self, way, snow)


## Everything added to the world is drawn through the world's height projection, unless it brings its own
## material (baked pictures bring theirs) or sits in something marked flat.
func _on_node_added(n: Node) -> void:
	if not (n is CanvasItem) or n == world or not world.is_ancestor_of(n):
		return
	var ci := n as CanvasItem
	if ci.material != null:
		return
	var up := n
	while up != world:
		if up.has_meta("flat"):
			return
		up = up.get_parent()
	ci.use_parent_material = true


func _set_depth(key: String) -> void:
	var d := float(DEPTHS.get(key, DEPTHS["normal"])["d"])
	depth.strength = 1.0 if d > 0.0 else 0.0
	depth.cam_d = d if d > 0.0 else 1100.0


func _top() -> float:
	var win := Lino.window()
	if win.y <= 0:
		return 0.0
	return maxf(0.0, float(Lino.safe_area().position.y) * view.y / float(win.y))


## The paper is one big tiled quad, moved only when the camera has gone a long way.
func _place_paper() -> void:
	if cam.position.distance_to(paper_at) < 1200.0:
		return
	paper_at = cam.position.snapped(Vector2(1024, 1024))
	# a grid, not one quad: the hills bend the sheet, and a quad's four corners can't follow them
	var n := 16
	var pts := PackedVector2Array()
	for y in n + 1:
		for x in n + 1:
			pts.append(paper_at + (Vector2(x, y) / n * 2.0 - Vector2.ONE) * 4096.0)
	var polys: Array = []
	for y in n:
		for x in n:
			var a := y * (n + 1) + x
			polys.append(PackedInt32Array([a, a + 1, a + n + 2, a + n + 1]))
	paper.polygon = pts
	paper.uv = pts  # one texel per world pixel, so the grain stays put while the sheet moves
	paper.polygons = polys


# ---------------------------------------------------------------- the road

## The road is laid from a tightness profile: each segment is (length, start curvature, end curvature), with
## curvature in 1/px (+ turns right). Points every STEP follow it, so corners ease in and out instead of
## snapping from straight to full curve. Width eases towards what the block wants (piece_w).
func _lay(segs: Array) -> void:
	var dir := road_dir
	var w := widths[widths.size() - 1]
	var want := _width_now() * piece_w
	for sg in segs:
		var n := maxi(1, int(float(sg[0]) / STEP))
		for k in n:
			dir += lerpf(float(sg[1]), float(sg[2]), (k + 0.5) / n) * STEP
			road.append(road[road.size() - 1] + Vector2.from_angle(dir) * STEP)
			w = move_toward(w, want, 2.5)
			widths.append(w)
			lens.append(lens[lens.size() - 1] + STEP)
	road_dir = dir


## A straight (kept for the start and the fallback).
func _extend(dir: float, length: float, turn: float) -> void:
	road_dir = dir
	_lay([[length, turn / length, turn / length]])


func _width_now() -> float:
	return clampf(150.0 - lens[lens.size() - 1] / 400.0, 100.0, 150.0) * road_k  # it narrows slowly, never speeds up


## How far into the run (0..1): corners tighten, links shorten and peaks come more often with it.
func _difficulty() -> float:
	return clampf(lens[lens.size() - 1] / 16000.0, 0.0, 1.0)


## One corner: ease in, hold the radius, ease out, turning `angle` in all towards `side` (-1 left, 1 right).
## Entry eases are longer than exits, so a corner announces itself. `r2` > 0 makes it tighten half way
## (a decreasing-radius corner). The apex is recorded for scoring later.
func _corner(side: float, r: float, angle: float, kind: String, r2 := 0.0) -> Array:
	r = maxf(r, R_MIN) * road_k
	var k := side / r
	var ein := r * 0.35
	var eout := r * 0.22
	var arc := angle * r - (ein + eout) * 0.5
	if arc < r * 0.2:  # short corner: shrink the eases to fit
		var f := angle * r / ((ein + eout) * 0.5 + r * 0.2)
		ein *= f
		eout *= f
		arc = r * 0.2
	var segs := [[ein, 0.0, k]]
	if r2 > 0.0:
		var k2 := side / (maxf(r2, R_MIN) * road_k)
		segs += [[arc * 0.45, k, k], [r * 0.3, k, k2], [arc * 0.4, k2, k2], [eout, k2, 0.0]]
	else:
		segs += [[arc, k, k], [eout, k, 0.0]]
	pending_corners.append({"side": side, "r": r, "kind": kind, "at": ein + arc * 0.5})
	return segs


## Run-up before a drift corner: long enough to see it coming and set up (about a second, more for hairpins).
func _runup(secs: float) -> Array:
	return [[maxf(60.0, secs * 0.4 * 240.0 * lerpf(1.0, 0.85, _difficulty())) * road_k, 0.0, 0.0]]


## The building blocks. Each returns its segments; sizes come from the car's drift circle (see report).
func _block(kind: String, side: float) -> Array:
	var d := _difficulty()
	var drift_r := func(): return lerpf(rng.randf_range(180.0, 260.0), rng.randf_range(150.0, 200.0), d)
	var link := lerpf(rng.randf_range(60.0, 90.0), rng.randf_range(35.0, 60.0), d) * road_k
	match kind:
		"constant":  # the signature corner: long and steady
			return _runup(1.0) + _corner(side, drift_r.call(), rng.randf_range(1.7, 2.6), kind) + [[50.0, 0.0, 0.0]]
		"hairpin":
			return _runup(1.3) + _corner(side, lerpf(160.0, R_MIN, d), rng.randf_range(2.4, deg_to_rad(160.0)), kind) + [[60.0, 0.0, 0.0]]
		"switchback":  # a drift flicked into the counter-drift
			var a := rng.randf_range(1.2, 1.8)
			return _runup(1.0) + _corner(side, drift_r.call(), a, kind) + [[link, 0.0, 0.0]] + _corner(-side, drift_r.call(), a * rng.randf_range(0.9, 1.1), kind) + [[50.0, 0.0, 0.0]]
		"esses":
			var segs := _runup(0.9)
			var s := side
			for i in rng.randi_range(3, 4):
				segs += _corner(s, lerpf(rng.randf_range(170.0, 240.0), rng.randf_range(150.0, 190.0), d), rng.randf_range(1.0, 1.4), kind) + [[link * 0.7, 0.0, 0.0]]
				s = -s
			return segs
		"double_apex":  # same way twice, with a short breath between
			var r: float = drift_r.call()
			return _runup(1.0) + _corner(side, r, rng.randf_range(1.0, 1.4), kind) + [[link * 0.6, 0.0, 0.0]] + _corner(side, r * rng.randf_range(0.85, 1.0), rng.randf_range(1.0, 1.4), kind) + [[50.0, 0.0, 0.0]]
		"sweeper":  # a breather, taken flat
			return _corner(side, rng.randf_range(500.0, 900.0), rng.randf_range(0.4, 0.9), kind)
		"pad":  # wide open with one long turn
			piece_w = rng.randf_range(1.5, 1.8)
			return [[70.0, 0.0, 0.0]] + _corner(side, rng.randf_range(220.0, 300.0), rng.randf_range(2.0, 2.6), kind) + [[70.0, 0.0, 0.0]]
		"squeeze":  # narrow, gentle, a control test
			piece_w = rng.randf_range(0.6, 0.7)
			return _corner(side, rng.randf_range(450.0, 700.0), rng.randf_range(0.3, 0.6), kind) + [[90.0, 0.0, 0.0]]
		"loop":  # a long loop of about 300 degrees: the road comes round and crosses over itself on a bridge
			var k := side / 330.0
			return [[240.0, 0.0, 0.0], [90.0, 0.0, k], [1570.0, k, k], [90.0, k, 0.0], [760.0, 0.0, 0.0]]
		"bigbridge":  # a long straight: the big bridge goes across a wide river on it
			return [[4400.0, 0.0, 0.0]]
		"dam":  # the dam's arch: the road follows its crest round (a long, steady curve to drift)
			var k := side / Wonders.DAM_RAD
			return [[260.0, 0.0, 0.0], [90.0, 0.0, k], [Wonders.DAM_RAD * Wonders.DAM_ARC, k, k], [90.0, k, 0.0], [260.0, 0.0, 0.0]]
		"kink":  # keeps a straight alive
			return [[rng.randf_range(120.0, 220.0), 0.0, 0.0]] + _corner(side, 800.0, rng.randf_range(0.12, 0.25), kind) + [[rng.randf_range(100.0, 180.0), 0.0, 0.0]]
		"decreasing":  # late and rare: it tightens half way
			var r := rng.randf_range(220.0, 280.0)
			return _runup(1.2) + _corner(side, r, rng.randf_range(1.8, 2.4), kind, r * 0.6) + [[50.0, 0.0, 0.0]]
		_:  # "straight": a release where speed builds towards the top
			return [[rng.randf_range(120.0, 220.0), 0.0, 0.0]]


## The road's rhythm, as phrases of blocks: calm, build, peak, release. Weights move towards the peaks
## as the run goes on. Corners are linked left-right by rule; no block repeats right after itself.
const PHRASES := [
	{"name": "calm", "n": [2, 3], "w": {"constant": 5.0, "switchback": 2.0, "double_apex": 1.0, "pad": 1.0, "sweeper": 0.3}},
	{"name": "build", "n": [3, 4], "w": {"constant": 4.0, "switchback": 3.0, "double_apex": 1.5, "esses": 0.6}},
	{"name": "peak", "n": [3, 5], "w": {"hairpin": 2.2, "esses": 1.0, "switchback": 2.0, "constant": 2.5, "squeeze": 1.2, "decreasing": 0.6}},
	{"name": "release", "n": [2, 2], "w": {"pad": 2.5, "constant": 3.0, "straight": 0.5, "kink": 0.3}},
]


var dbg := {"grow": 0, "grow_us": 0, "marks_us": 0, "rushed": 0}  # benchmark counters (scripts/bench.gd reads them)


func _grow_road(ahead := 2200.0) -> void:
	if OpenGround.More.GROUND:
		ahead = maxf(ahead, OpenGround.ROAD_AHEAD)
	var t0 := Time.get_ticks_usec()
	var grown := 0
	while lens[lens.size() - 1] < _progress_len() + ahead:
		if grown >= 1 and clock > 0.1 and Street.spread:
			break  # one piece a frame while driving (it's laid far ahead), so a frame never does several
		if street.booking() and lens[lens.size() - 1] > _progress_len() + 900.0:
			break  # the pieces before still have ground to book (their sea, side roads, landmarks, plots): the next
			# one waits for it, so its checks see all of it. Laid before, the road could end aimed at ground booked a
			# moment later, boxed in (in the docks, by its own sea) and wind round in fallbacks. (Never so long the
			# car could reach the end: 900 px ahead it goes on regardless, counted in dbg.)
		if street.booking():
			dbg["rushed"] += 1
		grown += 1
		if phrase_left <= 0:
			phase = (phase + 1) % PHRASES.size()
			var ph: Dictionary = PHRASES[phase]
			phrase_left = rng.randi_range(ph["n"][0], ph["n"][1])
			if phase == 0 and lens[lens.size() - 1] > 400.0:
				var s := rng.randi_range(0, 3)
				style = s if s < style else s + 1  # each lap of the rhythm gets a new drawing style
		var start := road.size() - 1
		var c0 := corners.size()
		var sight := _sight_now()
		var placed := sight != "" and _try_sight(sight)
		for attempt in 0 if placed else 8:
			var kind := _pick_block()
			if history.size() > 0 and kind == history[history.size() - 1]:
				continue
			if _try_block(kind, attempt):
				history.append(kind)
				if history.size() > 4:
					history.pop_front()
				placed = true
				break
		if not placed:
			fallbacks += 1
			piece_w = 1.0
			pending_corners.clear()
			_fallback()
		phrase_left -= 1
		if placed and history[history.size() - 1] in ["bigbridge", "dam"] and street.pending_wonder.is_empty():  # (dev: the forced ones)
			_wonder(history[history.size() - 1], start)
		var cr := _crossing(start) if placed and history[history.size() - 1] == "loop" else {}
		if cr.is_empty():
			_chunk(start)
		else:  # the raised stretch is drawn on its own, over the car, through the crossing's lift
			var ua := int((float(cr["up_a"]) - lens[0]) / STEP)
			var ub := int((float(cr["up_b"]) - lens[0]) / STEP)
			_chunk(start, ua)
			_crossing_deck(cr, ua, ub)
			_chunk(ub)
		_page_things(start)
		street.on_block(start)
		mountains.on_block(start)
		open_ground.on_block(start)
		moving.on_block(start)
		depth.on_block(start)
		crowd.on_block(start)
		scrib.on_block(start)
		inks.on_block(start, corners.slice(c0))
		dbg["grow"] += 1
	dbg["grow_us"] += Time.get_ticks_usec() - t0


## The big sights of the open road: the red bridge on the highway, the dam in the mountains. The first time a run comes to such a place it
## has its sight; after that now and then, never two close together.
const SIGHT_OF := {"highway": "bigbridge", "pass": "dam"}
const SIGHT_FROM := 5000.0  # px: none before that,
const SIGHT_GAP := 14000.0  # px between two of them,
const SIGHT_AGAIN := 0.6  # and how often a place has its own again
const SIGHT_TRIES := 7  # pieces of road before it is given up for this time (its ground has to be free)
var sights_at: Array = []  # [length a, length b, kind] of each
var sights_had := {}
var sight_ch := 0.0  # where the place it was last asked for begins,
var sight_tries := 0  # and how many tries are left there


## The sight that should come now ("": none).
func _sight_now() -> String:
	if not Street.More.SIGHTS or street.force_feature != "" or start_page != null and state != "play":
		return ""
	var ch: Array = street.chapters[-1]
	var at := lens[lens.size() - 1]
	var kind: String = SIGHT_OF.get(ch[1], "")
	if kind == "" or at < maxf(SIGHT_FROM, float(ch[0]) + 350.0):  # (a bit of the place itself first)
		return ""
	if sight_ch != float(ch[0]):
		sight_ch = float(ch[0])
		var free: bool = sights_at.is_empty() or at - float(sights_at[-1][1]) > SIGHT_GAP
		sight_tries = SIGHT_TRIES if not sights_had.has(kind) or free and rng.randf() < SIGHT_AGAIN else 0
	return kind if sight_tries > 0 else ""


## The road for it, if its ground is free; else none of it stays.
func _try_sight(kind: String) -> bool:
	sight_tries -= 1
	var keep := road.size()
	var dir0 := road_dir
	var c0 := corners.size()
	var turns := [last_side, same_run]
	if not _try_block(kind, 0):
		return false
	if not _wonder(kind, keep - 1):
		road.resize(keep)
		widths.resize(keep)
		lens.resize(keep)
		road_dir = dir0
		corners.resize(c0)
		last_side = turns[0]
		same_run = turns[1]
		return false
	sight_tries = 0
	sights_had[kind] = true
	sights_at.append([lens[keep - 1], lens[lens.size() - 1], kind])
	next_page += lens[lens.size() - 1] - lens[keep - 1]  # (the place itself is as long as ever)
	history.append(kind)
	if history.size() > 4:
		history.pop_front()
	return true


## Whether that place on the road is on a big sight's own straight or curve.
func on_sight(l: float) -> bool:
	return not sights_at.is_empty() and sights_at.any(func(s: Array) -> bool: return l >= float(s[0]) and l <= float(s[1]))


## When no block fits: a short, gentle piece. It never runs over the road already laid and never turns the
## road back down the page, so a run of them can't wind into a knot. Best a way clear of anything built with
## room to carry on, then any way clear of what's built, and only if every way is blocked the one over the
## least of it. (It used to bend as tight as 40 px, check neither, and take the tightest bend when all were
## blocked: in the docks each piece's own sea then blocked the next, and the road wound into a ball.)
const FALL_LEN := 200.0
const FALL_TURN := 1.0  # the most it turns over FALL_LEN (a radius of 200: hairpin tight, still drivable)


func _fallback() -> void:
	var keep := road.size()
	var dir0 := road_dir
	var up := wrapf(-PI * 0.5 - road_dir, -PI, PI)
	var away := _away_from_no_road()
	var turns := [clampf(up * 0.6, -FALL_TURN, FALL_TURN), 0.0, away * 0.5, -away * 0.5, away * FALL_TURN, -away * FALL_TURN]
	var pick := 0
	var best := INF
	for k in turns.size():
		_lay([[FALL_LEN, 0.0, float(turns[k]) / FALL_LEN]])
		var cost := float(k)
		if _hits_old_road(keep) or absf(wrapf(road_dir + PI * 0.5, -PI, PI)) > 1.9:
			cost += 3e6
		else:
			var over := 0
			for q in range(keep, road.size(), 3):
				if street.blocks(road[q], widths[q] * 0.5):
					over += 1
			if over > 0:
				cost += 2e6 + over * 10.0
			elif _crosses_no_road(keep) or _heads_into_no_road() or _heads_into_built():
				cost += 1e6
		road.resize(keep)
		widths.resize(keep)
		lens.resize(keep)
		road_dir = dir0
		if cost < best:
			best = cost
			pick = k
	_lay([[FALL_LEN, 0.0, float(turns[pick]) / FALL_LEN]])


func _pick_block() -> String:
	if street != null and street.force_feature in ["bigbridge", "dam"] and lens[lens.size() - 1] > 400.0 and rng.randf() < 0.6:
		return street.force_feature  # (dev: the set piece, as often as it fits)
	var w: Dictionary = PHRASES[phase]["w"]
	var d := _difficulty()
	var total := 0.0
	for k in w:
		total += _block_weight(k, w[k], d)
	var r := rng.randf() * total
	for k in w:
		r -= _block_weight(k, w[k], d)
		if r <= 0.0:
			return k
	return "constant"


func _block_weight(kind: String, base: float, d: float) -> float:
	if street != null:
		base *= street.block_mul(kind)  # the district shapes the road
	if kind == "decreasing":
		return base * smoothstep(0.5, 0.9, d)  # late in a run only, and rare
	if kind == "hairpin":
		return base * 0.4 * lerpf(0.6, 1.3, d)  # flow wants big sweepers; hairpins stay a rare treat
	if kind in ["hairpin", "esses", "squeeze"]:
		return base * lerpf(0.6, 1.3, d)
	return base


## Which way the next block turns: back towards "up" if the road has wandered, otherwise the opposite of
## the last corner (left-right links), and never three the same way running.
func _next_side() -> float:
	var off_up := wrapf(road_dir - (-PI * 0.5), -PI, PI)
	if absf(off_up) > 0.7:
		return -signf(off_up)
	if same_run >= 2:
		return -last_side
	return -last_side if rng.randf() < 0.75 else last_side


## Whether road laid from `keep` on comes too close to the road before it (its own width apart).
func _hits_old_road(keep: int) -> bool:
	var lo := maxi(0, keep - 700)
	var near_len := lens[keep - 1] - 500.0
	# only the older points that could be near the new piece at all (its box, grown by the widest gap)
	var nb := Rect2(road[keep], Vector2.ZERO)
	var wmax := 0.0
	for i in range(keep, road.size(), 2):
		nb = nb.expand(road[i])
		wmax = maxf(wmax, widths[i])
	for j in range(lo, keep, 3):
		wmax = maxf(wmax, widths[j])
	nb = nb.grow(wmax * 1.95)  # the largest gap two points can need
	var cand: Array[int] = []
	for j in range(lo, keep, 3):
		if lens[j] > near_len:
			break
		if nb.has_point(road[j]):
			cand.append(j)
	for i in range(keep, road.size(), 2):
		var p := road[i]
		for j in cand:
			var gap := (widths[j] + widths[i]) * 0.95
			if p.distance_squared_to(road[j]) < gap * gap:
				return true
	return false


## Builds a block and keeps it only if it stays clear of the road already laid and keeps heading up the
## page. A failed try is rolled back; later tries use gentler sizes.
## Whether the road from index `from` on runs through any no-go area (grown by half the road's width).
## Whether road laid from `from` on runs over something built or booked (a river, a bridge, a building).
func _over_built(from: int) -> bool:
	for k in range(from, road.size(), 3):
		if street.blocks(road[k], widths[k] * 0.5):
			return true
	return false


func _crosses_no_road(from: int) -> bool:
	for i in range(from, road.size(), 2):
		for r in no_road:
			if (r as Rect2).grow(widths[i] * 0.5 + 20.0).has_point(road[i]):
				return true
	return false


## Whether the road's end is aimed at a no-go area not far ahead (so the next piece couldn't miss it).
func _heads_into_no_road() -> bool:
	var end := road[road.size() - 1]
	var d := Vector2.from_angle(road_dir)
	for r in no_road:
		var to: Vector2 = (r as Rect2).get_center() - end
		if to.length() < 520.0 + (r as Rect2).size.length() * 0.5 and d.dot(to.normalized()) > 0.45:
			return true
	return false


## Whether the road's end points straight into something built or booked close ahead (a dam's canyon, a
## river, a building). Every piece starts with a straight run, so from there nothing could follow: the
## road curled round in fallback pieces, and once ran through a canyon.
func _heads_into_built() -> bool:
	return not _has_way_out()


## Whether the road's end has a way on: straight ahead or turning up to about 29 degrees either way, clear
## of buildings, booked ground and other road for 600 px. A piece leaving the road in a pocket (between a
## side road and buildings, say) is refused: from there nothing could follow and it curled round in circles.
func _has_way_out() -> bool:
	var end := road[road.size() - 1]
	var hw := widths[widths.size() - 1] * 0.5
	for da in [0.0, 0.5, -0.5]:  # (no sharper: every piece starts with a straight run, it can't turn harder at once)
		var d := Vector2.from_angle(road_dir + da)
		var clear := true
		for t in [150.0, 300.0, 450.0, 600.0]:
			var p: Vector2 = end + d * float(t)
			if street.blocks(p, hw) or not street._clear(p, 1e9, 50.0):
				clear = false
				break
		if clear:
			return true
	return false


## Which way to turn (+1 or -1, as the road's curvature) to steer away from the nearest no-go area.
func _away_from_no_road() -> float:
	var end := road[road.size() - 1]
	var d := Vector2.from_angle(road_dir)
	var best := INF
	var side := 1.0
	for r in no_road:
		var to: Vector2 = (r as Rect2).get_center() - end
		if to.length() < best:
			best = to.length()
			side = -signf(d.cross(to)) if d.cross(to) != 0.0 else 1.0
	return side


func _try_block(kind: String, attempt: int) -> bool:
	var keep := road.size()
	var start_dir := road_dir
	var side := _next_side()
	if kind == "loop":  # it turns about 300 degrees: the way that leaves it heading up the page again
		side = 1.0 if wrapf(road_dir + PI * 0.5, -PI, PI) > 0.0 else -1.0
	elif kind == "dam":  # it turns about 75 degrees: towards straight up the page
		side = -1.0 if wrapf(road_dir + PI * 0.5, -PI, PI) > 0.0 else 1.0
	piece_w = 1.0
	pending_corners.clear()
	var segs := _block(kind, side)
	if attempt >= 4:  # gentler retry: open every corner up a little
		for sg in segs:
			sg[1] = float(sg[1]) * 0.75
			sg[2] = float(sg[2]) * 0.75
	_lay(segs)
	piece_w = 1.0
	var ok := absf(wrapf(road_dir - (-PI * 0.5), -PI, PI)) < 1.9
	if ok and (_crosses_no_road(keep) or _heads_into_no_road()):  # never through the gear or the settings
		ok = false  # writing (close by is fine); and not aimed straight at them, so it turns away in time
	if ok and _hits_old_road(keep):
		ok = false
	if ok and street != null:  # never over a side road
		for i in range(keep, road.size(), 3):
			if street.blocks(road[i], widths[i] * 0.5):
				ok = false
				break
	if ok and street != null and _heads_into_built():
		ok = false  # (it would leave the road with nowhere to go: the next pieces curled round in fallbacks)
	if not ok:
		road.resize(keep)
		widths.resize(keep)
		lens.resize(keep)
		road_dir = start_dir
		pending_corners.clear()
		return false
	# Record the corners (apex point, which way, how tight) for scoring later; track the left-right links.
	for c in pending_corners:
		if c["r"] >= 450.0 * road_k:
			continue  # sweepers and kinks are taken flat: not drift corners
		var i := clampi(keep + int(float(c["at"]) / STEP), 0, road.size() - 1)
		corners.append({"apex": road[i], "len": lens[i], "side": c["side"], "r": c["r"], "kind": c["kind"]})
		same_run = same_run + 1 if c["side"] == last_side else 1
		last_side = c["side"]
	pending_corners.clear()
	return true


## Draws the road from point `from` to the end once, as real strokes: the hand moves the pen a few hundred
## pixels at a time, pressing harder in the bends (darker, wider), lifting at the ends (thinner), sometimes
## leaving a little gap or overshooting, going back over some strokes, and a pencil hand smears beside them.
func _chunk(from: int, to := -1, parent: Node = null) -> Node2D:
	var end := road.size() if to < 0 else to + 1
	var pts := road.slice(from, end)
	var ws := widths.slice(from, end)
	var ls := lens.slice(from, end)
	var m := pts.size()
	if m < 2:
		return null
	var st := style
	var holder := Node2D.new()
	(road_layer if parent == null else parent).add_child(holder)
	chunks.append({"node": holder, "end_len": ls[m - 1]})
	var nrm := PackedVector2Array()
	nrm.resize(m)
	var bend := PackedFloat32Array()
	bend.resize(m)
	for i in m:
		nrm[i] = (pts[mini(m - 1, i + 1)] - pts[maxi(0, i - 1)]).normalized().orthogonal()
		if i > 0 and i < m - 1:
			bend[i] = absf((pts[i] - pts[i - 1]).angle_to(pts[i + 1] - pts[i])) / STEP
	var ink: Array = INK[st]
	var red_ink: Array = inks.edge_ink(ls[0])
	if not red_ink.is_empty():  # a red-ink chapter: the edges are walls
		ink = red_ink
	for side: float in edge_sides:
		var edge := PackedVector2Array()
		edge.resize(m)
		for i in m:
			var wob := sin(ls[i] * 0.021 + side * 3.0) * 1.4 + sin(ls[i] * 0.07) * 0.6
			edge[i] = pts[i] + nrm[i] * side * (ws[i] * 0.5 + wob)
		var i := 0
		while i < m - 1:
			var j := mini(m - 1, i + rng.randi_range(35, 90))
			if m - 1 - j < 14:
				j = m - 1
			_stroke(holder, edge, bend, nrm, side, i, j, ink)
			if walls and j == m - 1:
				break
			i = j + (1 if rng.randf() < 0.15 and not walls else -1)  # pencil lifted: a small gap, or the next stroke overlaps
			i = maxi(i, 0)
		# A palm dragged through fresh graphite smears it, on the side the hand rests (screen right).
		if ink[4] > 0.0 and rng.randf() < ink[4]:
			var out: float = (nrm[m / 2] * side).x
			if out > 0.2:
				var a := rng.randi_range(0, m / 3)
				var b := mini(m - 1, a + rng.randi_range(m / 3, m - 1))
				var sm := PackedVector2Array()
				for k in range(a, b + 1):
					sm.append(edge[k] + nrm[k] * side * 9.0)
				_road_line(holder, sm, "smudge", Color(0.25, 0.25, 0.28, 0.09), rng.randf_range(18.0, 26.0))
	if ROAD_MESH:
		_flush_strips(holder)
	if st == 4:  # dashes down the middle
		var dn := DrawNode.new()
		dn.draw_fn = func(c: Node2D): _draw_road(c, pts, ls)
		holder.add_child(dn)
	return holder


## A big bridge or a dam on the piece just laid (from `start`): placed if its ground is free (no other
## road, plot or keep-clear area in the river, the lake or the canyon); else false.
func _wonder(kind: String, start: int) -> bool:
	var n := road.size()
	var bands: Array = []  # booked (the set piece's ground, with the land round it)
	var checks: Array = []  # must be clear of other road and of plots (the water and the canyon themselves)
	var la := 0.0
	var lb := 0.0
	var own_a := start - 20  # the set piece's own road (it may be in its ground)
	var own_b := n - 1
	var build: Callable
	var end_len := lens[n - 1] + 3200.0
	if kind == "bigbridge":
		var mid := (start + n - 1) / 2
		var c := road[mid]
		var ang := _dir_at(mid)
		bands = [wonders.bridge_band(c, ang)]
		checks = [wonders.bridge_band(c, ang, false)]
		la = lens[mid] - Wonders.BR_HALF
		lb = lens[mid] + Wonders.BR_HALF
		build = func(layer: Node, later: Callable): wonders.big_bridge(c, ang, end_len, layer, later)
	else:
		var a0 := start + int((260.0 + 90.0) / STEP)
		var a1 := a0 + int(Wonders.DAM_RAD * Wonders.DAM_ARC / STEP)
		var mid := (a0 + a1) / 2
		var ang := _dir_at(mid)
		var turn := signf(wrapf(_dir_at(a1) - _dir_at(a0), -PI, PI))
		var centre := road[mid] + Vector2.from_angle(ang + PI * 0.5) * turn * Wonders.DAM_RAD
		# (the road's ways on and off the crest: the hills' booking keeps clear of them)
		var ways := [road.slice(maxi(0, a0 - 50), a0 + 1), road.slice(mini(a1, n - 1), mini(n, a1 + 51))]
		var ar: Dictionary = wonders.dam_areas(centre, ang, turn, ways)
		bands = ar["bands"]
		checks = ar["checks"]
		own_a = a0 - 12  # only the crest itself: the road on either side of it must keep out of it too
		own_b = a1 + 12
		la = lens[a0]
		lb = lens[mini(a1, n - 1)]
		var mid_p := road[mid]  # (now: the build runs frames later, after the road may have been trimmed)
		build = func(layer: Node, later: Callable): wonders.dam(mid_p, ang, turn, end_len, layer, later)
	for band in checks:  # nothing else may be in its ground
		for k in range(0, n, 3):
			if (k < own_a or k > own_b) and Geometry2D.is_point_in_polygon(road[k], band):
				return false
		var bb := Rect2(band[0], Vector2.ZERO)
		for q in band:
			bb = bb.expand(q)
		for pl in street.plots:
			if pl["district"] in ["pass", "highway"]:
				continue  # (woods, rocks and fields: the set piece is drawn over them)
			if (pl["box"] as Rect2).intersects(bb) and not Geometry2D.intersect_polygons(band, pl["poly"]).is_empty():
				return false
		for z in street.keep_clear:
			if (z as Rect2).intersects(bb):
				return false
	street.pending_wonder = {"la": la, "lb": lb, "bands": bands, "end_len": end_len, "build": build}
	return true


## The loop just laid: where its way out crosses its way in. The way out is lifted onto a bridge round that
## point (rising over r1..r0 to h); the stretches are kept as road lengths (the arrays are trimmed later).
func _crossing(start: int) -> Dictionary:
	var n := road.size()
	var best := INF
	var bi := -1
	var bj := -1
	for i in range(start, mini(n, start + 40)):
		for j in range(maxi(start + 60, n - 100), n):
			var dd := road[i].distance_squared_to(road[j])
			if dd < best:
				best = dd
				bi = i
				bj = j
	if bi < 0 or best > 30.0 * 30.0:
		return {}
	var x := road[bj]
	var r1 := 620.0
	var ka := bj
	while ka > start + 1 and road[ka - 1].distance_to(x) < r1:
		ka -= 1
	var kb := bj
	while kb < n - 1 and road[kb + 1].distance_to(x) < r1:
		kb += 1
	var cr := {"x": x, "h": 72.0, "r0": 190.0, "r1": r1,
		"up_a": lens[ka], "up_b": lens[kb],
		"low_a": lens[maxi(start, bi - 40)], "low_b": lens[mini(n - 1, bi + 40)]}
	var mat: ShaderMaterial = depth.make_material(false, "lift")
	mat.set_shader_parameter("lift_c", x)
	mat.set_shader_parameter("lift_h", cr["h"])
	mat.set_shader_parameter("lift_r0", cr["r0"])
	mat.set_shader_parameter("lift_r1", r1)
	cr["mat"] = mat
	crossings.append(cr)
	var over := PackedVector2Array()  # (what stands under it or behind it is drawn before it: depth.gd covers)
	for k in range(ka, kb, 6):
		over.append(road[k])
	over.append(road[kb])
	depth.add_span(over, widths[bj] * 0.5 + 12.0, float(cr["h"]), float(cr["up_b"]) + 900.0)
	towers.under_spans()
	street.skips.append([cr["up_a"], cr["up_b"]])  # the street doesn't draw that stretch at ground level
	var ra := INF
	var rb := -INF
	for k in range(ka, kb + 1):  # the raised part (over 8 px up) has red edges: off it, the car falls
		if float(cr["h"]) * (1.0 - smoothstep(float(cr["r0"]), r1, road[k].distance_to(x))) > 8.0:
			ra = minf(ra, lens[k])
			rb = maxf(rb, lens[k])
	if ra < rb:
		street.red_spans.append([ra, rb])
	return cr


## How much the crossing lifts the upper road at p.
func _lift(cr: Dictionary, p: Vector2) -> float:
	return float(cr["h"]) * (1.0 - smoothstep(float(cr["r0"]), float(cr["r1"]), p.distance_to(cr["x"])))


## The bridge where the track crosses itself: the raised road's surface (paper, hiding what's under it),
## its edges (the road's own pencil strokes, drawn through the lift), parapets along both sides with
## the deck's concrete edge under them, and piers either side of the road below.
func _crossing_deck(cr: Dictionary, ua: int, ub: int) -> void:
	var s := Depth.Solid.new(depth)
	var x: Vector2 = cr["x"]
	for i in range(ua, ub):
		var a := road[i]
		var b := road[i + 1]
		var la := _lift(cr, a)
		var lb := _lift(cr, b)
		if la < 1.0 and lb < 1.0:
			continue
		var na := Vector2.from_angle(_dir_at(i) + PI * 0.5)
		var nb := Vector2.from_angle(_dir_at(i + 1) + PI * 0.5)
		var wa := widths[i] * 0.5 + 12.0
		var wb := widths[i + 1] * 0.5 + 12.0
		var ha := depth.height_at(a) + la
		var hb := depth.height_at(b) + lb
		# the deck's surface fades in from the road as it starts to climb (no hard edge where it begins)
		var fa := smoothstep(0.0, 26.0, la)
		var fb := smoothstep(0.0, 26.0, lb)
		s.polyc(PackedVector2Array([a - na * wa, b - nb * wb, b + nb * wb, a + na * wa]), [ha, hb, hb, ha], [Color(Depth.DECK, fa), Color(Depth.DECK, fb), Color(Depth.DECK, fb), Color(Depth.DECK, fa)])
		for e in [-1.0, 1.0]:  # the road's edges in red where it is raised (off them is a fall)
			if la > 8.0 or lb > 8.0:
				s.line(a + na * e * widths[i] * 0.5, b + nb * e * widths[i + 1] * 0.5, ha + 0.5, hb + 0.5, 2.4, Depth.RED_INK)
			else:
				s.line(a + na * e * (wa - 16.0), b + nb * e * (wb - 16.0), ha + 0.4, hb + 0.4, 1.4, Color(1, 1, 1, 0.95))
		var ramp := la < float(cr["h"]) - 2.0  # (climbing: an embankment between retaining walls, not open deck)
		for e in [-1.0, 1.0]:
			var pa: Vector2 = a + na * e * wa
			var pb: Vector2 = b + nb * e * wb
			var ga := depth.height_at(pa) if ramp else ha - 16.0
			var gb := depth.height_at(pb) if ramp else hb - 16.0
			s.wall(pa, pb, ga, gb, ha, hb, Depth.CONCRETE_DARK)  # a retaining wall up the ramp, the girder's face over the road
			s.line(pa, pb, lerpf(ga, ha, 0.5), lerpf(gb, hb, 0.5), 0.8, Color(Depth.PENCIL, 0.25))
			var pha := 7.0 * fa  # the parapet grows out of the road at the foot of the ramp
			var phb := 7.0 * fb
			s.wall(pa, pb, ha, hb, ha + pha, hb + phb, Depth.CONCRETE)  # the parapet, a railing on posts above it
			s.line(pa, pb, ha + pha, hb + phb, 1.4, Color(Depth.PENCIL, 0.85 * maxf(fa, 0.3)))
			if fa > 0.6:
				if i % 4 == 0:
					s.post(pa, ha + pha, ha + pha + 7.0, 1.2, Color(Depth.PENCIL, 0.7), b - a)
				s.line(pa, pb, ha + pha + 7.0, hb + phb + 7.0, 1.2, Color(0.4, 0.42, 0.46, 0.9))
			if i % 24 == 12 and e > 0.0:
				depth.lamp(s, pa, ha + 7.0, -na, 50.0, (b - a).normalized())
				preload("res://scripts/street_kit.gd").deck_lamp(pa, -na, ha, 55.0)
		# expansion joints where the climb starts and where the deck levels out (the bump you feel)
		var top_h: float = cr["h"]
		if (la < 2.0) != (lb < 2.0) or (la < top_h - 2.0) != (lb < top_h - 2.0):
			s.line(a - na * wa, a + na * wa, ha + 0.4, ha + 0.4, 2.4, Color(0.25, 0.25, 0.28, 0.85))
			s.line(a - na * wa + (b - a).normalized() * 4.0, a + na * wa + (b - a).normalized() * 4.0, ha + 0.4, ha + 0.4, 1.0, Color(0.25, 0.25, 0.28, 0.6))
		if (la < 2.0) != (lb < 2.0) and i % 2 == 0:  # a sign at the foot of the bridge: a white board with a red border
			var sp := a + na * (wa + 16.0)
			var g0 := depth.height_at(sp)
			s.post(sp, g0, g0 + 30.0, 1.5, Color(0.45, 0.46, 0.5), b - a)
			var bd := PackedVector2Array([sp - na * 9 - (b - a).normalized(), sp + na * 9 - (b - a).normalized(), sp + na * 9 + (b - a).normalized(), sp - na * 9 + (b - a).normalized()])
			s.box(bd, g0 + 22.0, g0 + 36.0, Color(0.8, 0.2, 0.18), Color(0.97, 0.97, 0.95))
		if i % 22 == 0 and la > 30.0 and a.distance_to(x) > widths[i] * 0.5 + 60.0:  # piers, clear of the road below
			for e in [-1.0, 1.0]:
				var pc: Vector2 = a + na * e * (wa - 14.0)
				var foot := PackedVector2Array([pc - na * 8 - na.orthogonal() * 8, pc + na * 8 - na.orthogonal() * 8, pc + na * 8 + na.orthogonal() * 8, pc - na * 8 + na.orthogonal() * 8])
				s.box(foot, depth.height_at(pc), ha - 13.0, Depth.CONCRETE_DARK, Depth.CONCRETE)
	var end_len := float(cr["up_b"]) + 900.0
	var deck := s.build(over_group, depth.uvh_mat)
	var holder := _chunk(ua, ub, over_group)
	if holder != null:
		holder.material = cr["mat"]
		holder.set_meta("part", true)  # (its deck says when it is near)
		_inherit(holder)
		chunks.append({"node": holder, "end_len": float(cr["up_b"])})
	var low_a: float = cr["low_a"]
	var low_b: float = cr["low_b"]
	depth.decks.append({"node": deck, "end_len": end_len, "mat": cr["mat"], "under": func(p: Vector2) -> bool:
		var l := lens[mini(progress_i, lens.size() - 1)]
		return l >= low_a and l <= low_b and p.distance_to(x) < float(cr["r0"]) + 160.0})


func _wide(n: Node) -> void:
	n.set_meta("wide", true)
	if n is CanvasItem:
		RenderingServer.canvas_item_set_custom_rect((n as CanvasItem).get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))
	for ch in n.get_children():
		_wide(ch)


func _inherit(n: Node) -> void:  # everything under n draws with n's material
	for ch in n.get_children():
		if ch is CanvasItem:
			(ch as CanvasItem).use_parent_material = true
		_inherit(ch)


## The ground under the car, with the upper road's lift if it is on one.
func _ground(p: Vector2) -> float:
	var h := depth.height_at(p)
	if not on_upper.is_empty():
		h += _lift(on_upper, p)
	return h


## Which level the car is on (the upper road of a crossing, or the ground), the car drawn through that
## level's projection, over or under the bridge as it should be; and the bridge faded while it is under it.
func _levels(delta: float) -> void:
	var l := lens[mini(progress_i, lens.size() - 1)]
	var now: Dictionary = {}
	for cr in crossings:
		if l >= float(cr["up_a"]) and l <= float(cr["up_b"]):
			now = cr
	crossings = crossings.filter(func(cr): return float(cr["up_b"]) >= lens[0])
	if now != on_upper:
		on_upper = now
		if on_upper.is_empty():
			top.material = null
			top.use_parent_material = true
			world.move_child(top, over_group.get_index() - 1 if top.get_index() > over_group.get_index() else top.get_index())
			# the live mark and the smoke back under the bridges, where they belong on the ground
			live.material = null
			live.use_parent_material = true
			world.move_child(live, marks_layer.get_index() + 1)
			world.move_child(fx, live.get_index() + 1)
			fx.material = null
			fx.use_parent_material = true
		else:
			top.use_parent_material = false
			top.material = on_upper["mat"]
			world.move_child(top, over_group.get_index())  # (after the bridge: on it, the car is drawn over it)
			# on the bridge, the mark being drawn and the smoke are on it too (they went under its deck)
			live.use_parent_material = false
			live.material = on_upper["mat"]
			world.move_child(live, top.get_index())
			world.move_child(fx, top.get_index())
			fx.use_parent_material = false
			fx.material = on_upper["mat"]
			if not on_upper.has("marks"):  # finished marks made up here stay on the deck, at its height
				var mk := Node2D.new()
				mk.material = on_upper["mat"]
				mk.set_meta("part", true)
				over_group.add_child(mk)
				on_upper["marks"] = mk
				chunks.append({"node": mk, "end_len": float(on_upper["up_b"]) + 900.0})
		_trails_under()
	var under := on_upper.is_empty() and depth.under_something(pos)  # (never faded while on top of it)
	var a := over_group.self_modulate.a
	# raised things are drawn as one group, whose size goes by their plain places, not where the slant shows them:
	# so each counts as everywhere, and the group is drawn only with one of them near
	var near := _view_rect().grow(500.0)
	var any := false
	for ch in over_group.get_children():
		if ch is CanvasItem and not ch.has_meta("wide"):
			_wide(ch)
		if not any:
			any = near.intersects(ch.get_meta("box")) if ch.has_meta("box") else not ch.has_meta("part")
	over_group.visible = any
	over_group.self_modulate.a = a + ((0.45 if under else 1.0) - a) * (1.0 - exp(-delta * 6.0))
	# the patch round the car under a big bridge's towers: where the car is on screen, about a car and a
	# half across, easing in and out
	var to_screen := preload("res://scripts/graphics.gd").to_px(get_viewport())
	var px: float = to_screen.get_scale().x * depth.spread.x
	var hm: ShaderMaterial = depth.hole_mat
	var stv = hm.get_shader_parameter("strength")
	var st: float = 0.0 if stv == null else float(stv)
	hm.set_shader_parameter("strength", st + ((1.0 if depth.hole_at(pos) else 0.0) - st) * (1.0 - exp(-delta * 5.0)))
	hm.set_shader_parameter("hole", to_screen * depth.seen(pos, _ground(pos)))
	hm.set_shader_parameter("r0", 55.0 * px)
	hm.set_shader_parameter("r1", 125.0 * px)


## One stroke over edge points a..b, with pressure from the bend and tapered ends, landing a touch early and
## overshooting a touch at the end; sometimes traced over again, slightly off.
func _stroke(holder: Node2D, edge: PackedVector2Array, bend: PackedFloat32Array, nrm: PackedVector2Array, side: float, a: int, b: int, ink: Array) -> void:
	if b - a < 2:
		return
	var p := edge.slice(a, b + 1)
	var t0 := (p[1] - p[0]).normalized()
	var t1 := (p[p.size() - 1] - p[p.size() - 2]).normalized()
	p.insert(0, p[0] - t0 * rng.randf_range(2.0, 6.0))
	p.append(p[p.size() - 1] + t1.rotated(rng.randf_range(-0.08, 0.08)) * rng.randf_range(4.0, 12.0))
	var n := p.size()
	var curve := Curve.new()
	var grad := Gradient.new()
	grad.remove_point(1)
	var col: Color = ink[1]
	var seed := rng.randf() * 10.0
	var samples := clampi(n / 5, 4, 24)
	for s in samples + 1:
		var t := float(s) / samples
		var k := clampi(a + int(t * (b - a)), a, b)
		var press := 0.78 + 0.42 * smoothstep(1.0 / 700.0, 1.0 / 160.0, bend[k]) + 0.07 * sin(t * 9.0 + seed)
		press *= lerpf(0.45, 1.0, smoothstep(0.0, 0.06, t)) * lerpf(0.4, 1.0, smoothstep(1.0, 0.9, t))  # lift at the ends
		curve.add_point(Vector2(t, clampf(press, 0.0, 1.0)))
		var c := col
		c.a = col.a * clampf(0.55 + 0.45 * press, 0.0, 1.0)
		if s == 0:
			grad.set_color(0, c)
		else:
			grad.add_point(t, c)
	if ROAD_MESH:
		_strip(holder, p, ink[0], ink[2], curve, grad, col)
	else:
		var l := _line(holder, p, ink[0], col, ink[2])
		l.width_curve = curve
		l.gradient = grad
	if rng.randf() < ink[3]:  # gone over again, a little off the first line
		var q := PackedVector2Array()
		var off := rng.randf_range(0.8, 1.8) * (1.0 if rng.randf() < 0.5 else -1.0)
		var qa := rng.randi_range(0, n / 4)
		var qb := n - 1 - rng.randi_range(0, n / 4)
		for k in range(qa, qb + 1):
			var e := clampi(a + k - 1, a, b)
			q.append(p[k] + nrm[e] * side * off * (0.6 + 0.4 * sin(k * 0.2 + seed)))
		var c2 := col
		c2.a *= 0.38
		_road_line(holder, q, ink[0], c2, ink[2] * 0.7)


## Speed switch (docs/perf-60fps-plan.md): a road piece's pencil strokes are built as one mesh per picture (one draw
## call a piece instead of one a stroke: ~75 of a city frame's draw calls), shaped as Line2D shapes them (its width
## along the stroke, its colours along it, the picture tiled along it, sharp joins). False: a Line2D a stroke.
const ROAD_MESH := true


func _road_line(holder: Node2D, p: PackedVector2Array, tex_name: String, col: Color, w: float) -> void:
	if ROAD_MESH:
		_strip(holder, p, tex_name, w, null, null, col)
	else:
		_line(holder, p, tex_name, col, w)


## One stroke into the piece's meshes (see ROAD_MESH): as a Line2D of these points, width, width curve and gradient.
func _strip(holder: Node2D, p: PackedVector2Array, tex_name: String, w: float, curve: Curve, grad: Gradient, col: Color) -> void:
	var n := p.size()
	if n < 2:
		return
	var all: Dictionary = holder.get_meta("strips", {})
	if not all.has(tex_name):
		all[tex_name] = [PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
		holder.set_meta("strips", all)
	var arr: Array = all[tex_name]
	var vs: PackedVector2Array = arr[0]
	var uvs: PackedVector2Array = arr[1]
	var cs: PackedColorArray = arr[2]
	var ids: PackedInt32Array = arr[3]
	arr[0] = PackedVector2Array()  # (held only here while written: no copies)
	arr[1] = PackedVector2Array()
	arr[2] = PackedColorArray()
	arr[3] = PackedInt32Array()
	var total := 0.0
	for i in range(1, n):
		total += p[i].distance_to(p[i - 1])
	var tex := _tex(tex_name)
	var tile := w * (float(tex.get_width()) / float(tex.get_height()))
	var base := vs.size()
	var at := 0.0
	for i in n:
		if i > 0:
			at += p[i].distance_to(p[i - 1])
		var t := at / total if total > 0.0 else 0.0
		var u: Vector2
		if i == 0:
			u = (p[1] - p[0]).normalized().orthogonal()
		elif i == n - 1:
			u = (p[i] - p[i - 1]).normalized().orthogonal()
		else:
			var u0 := (p[i] - p[i - 1]).normalized().orthogonal()
			var u1 := (p[i + 1] - p[i]).normalized().orthogonal()
			u = (u0 + u1).normalized()
			if u == Vector2.ZERO:
				u = u1
			u /= maxf(u.dot(u1), 0.5)  # (a sharp join: out to where the two edges meet, no further than twice)
		var hw := w * 0.5 * (curve.sample_baked(t) if curve != null else 1.0)
		vs.append(p[i] + u * hw)
		vs.append(p[i] - u * hw)
		var uvx := at / tile
		uvs.append(Vector2(uvx, 0.0))
		uvs.append(Vector2(uvx, 1.0))
		var c := grad.sample(t) if grad != null else col
		cs.append(c)
		cs.append(c)
		if i > 0:
			var a := base + (i - 1) * 2
			ids.append_array(PackedInt32Array([a, a + 1, a + 3, a, a + 3, a + 2]))
	arr[0] = vs
	arr[1] = uvs
	arr[2] = cs
	arr[3] = ids


## The piece's strokes, one mesh per picture (see ROAD_MESH).
func _flush_strips(holder: Node2D) -> void:
	var all: Dictionary = holder.get_meta("strips", {})
	holder.remove_meta("strips")
	for tex_name: String in all:
		var arr: Array = all[tex_name]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = arr[0]
		a[Mesh.ARRAY_TEX_UV] = arr[1]
		a[Mesh.ARRAY_COLOR] = arr[2]
		a[Mesh.ARRAY_INDEX] = arr[3]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance2D.new()
		mi.mesh = mesh
		mi.texture = _tex(tex_name)
		mi.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		mi.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		holder.add_child(mi)


func _line(holder: Node2D, p: PackedVector2Array, tex_name: String, col: Color, w: float) -> Line2D:
	var l := Line2D.new()
	l.points = p
	l.width = w
	l.default_color = col
	l.texture = _tex(tex_name)
	l.texture_mode = Line2D.LINE_TEXTURE_TILE
	l.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	holder.add_child(l)
	return l


static func _tex(tex_name: String) -> Texture2D:
	if not page_tex.has(tex_name):
		var path := "res://art/page/%s.png" % tex_name
		page_tex[tex_name] = ResourceLoader.load_threaded_get(path) if tex_asked.has(tex_name) else load(path)
		tex_asked.erase(tex_name)
	return page_tex[tex_name]


static var tex_asked := {}


## What the page will need on the way, read behind the start (read when it was first there, each was a stop of 12 to 15 ms).
static func _tex_soon() -> void:
	for n: String in ["staple", "showthrough_0", "showthrough_1", "showthrough_2"]:
		if not page_tex.has(n) and not tex_asked.has(n) and ResourceLoader.load_threaded_request("res://art/page/%s.png" % n) == OK:
			tex_asked[n] = true


## The notebook itself, along the run: where one page ends and the next starts (torn binding edge,
## the page number), a stray staple, and writing from the other
## side of the page showing through.
func _page_things(from: int) -> void:
	var L := lens[lens.size() - 1]
	var mid := road[clampi((from + road.size()) / 2, 0, road.size() - 1)]
	if L >= next_page:
		next_page = L + rng.randf_range(4500.0, 6500.0)
		page_no += 1
		var under := Node2D.new()
		page_under.add_child(under)
		var y := mid.y
		# The torn edge wanders and thickens and thins, as a real rip does.
		var tp := PackedVector2Array()
		var sd := rng.randf() * 10.0
		var x := mid.x - 2200.0
		while x <= mid.x + 2200.0:
			tp.append(Vector2(x, y + 6.0 * sin(x * 0.004 + sd) + 3.0 * sin(x * 0.013 + sd * 2.0) + rng.randf_range(-1.5, 1.5)))
			x += 40.0
		var tl := _line(under, tp, "torn", Color.WHITE, 36.0)
		var tc := Curve.new()
		for k in 11:
			tc.add_point(Vector2(k / 10.0, rng.randf_range(0.7, 1.25)))
		tl.width_curve = tc
		inks.new_page(lens[lens.size() - 1])
		street.new_page(lens[lens.size() - 1])  # districts change at page edges too  # from the next stretch: it is drawn in the new pen from its first point, so ink and rule match
		seams.append({"y": y + 15.0, "x0": mid.x - 2200.0, "x1": mid.x + 2200.0, "hit": false, "len": L + 2600.0})
		var num := DrawNode.new()
		var txt: String = String(["p. %d", "%d", "pg %d", "- %d -"][rng.randi() % 4]) % page_no
		var at := Vector2(mid.x + rng.randf_range(130.0, 230.0) * (1.0 if rng.randf() < 0.5 else -1.0), y + 95)
		var tilt := rng.randf_range(-0.12, 0.12)
		num.draw_fn = func(c: Node2D):
			c.draw_set_transform(at, tilt)
			c.draw_string(hand_font(), Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.2, 0.22, 0.3, 0.75))
		under.add_child(num)
		page_bits.append({"node": under, "len": L + 2600.0})
	if L >= next_decor:
		next_decor = L + rng.randf_range(900.0, 1900.0)
		var i := rng.randi_range(from, road.size() - 1)
		var c := road[i]
		var nn := Vector2.from_angle(_dir_at(i) + PI * 0.5) * (1.0 if rng.randf() < 0.5 else -1.0)
		var roll := rng.randf_range(0.62, 1.0)  # (coffee rings and fold creases were below 0.62: removed)
		var node: Node2D
		if roll < 0.75:  # a stray staple
			var s := Sprite2D.new()
			s.texture = _tex("staple")
			s.rotation = rng.randf() * TAU
			s.scale = Vector2.ONE * 0.8
			s.position = c + nn * (widths[i] * 0.5 + rng.randf_range(60.0, 220.0))
			page_over.add_child(s)
			node = s
		else:  # writing on the back of the page shows through
			var s := Sprite2D.new()
			s.texture = _tex("showthrough_%d" % (rng.randi() % 3))
			s.rotation = rng.randf_range(-0.05, 0.05)
			s.position = c + nn * (widths[i] * 0.5 + rng.randf_range(220.0, 380.0))
			page_under.add_child(s)
			node = s
		page_bits.append({"node": node, "len": L + 2600.0})


## The game's own writing (points, pause and crash notes, tutorial notes): Itim, upright and quick to read.
static func ui_font() -> Font:
	if not page_tex.has("ui_font"):
		page_tex["ui_font"] = load("res://fonts/hand/Itim.ttf")
	return page_tex["ui_font"]


static func hand_font() -> Font:
	if not page_tex.has("font"):
		page_tex["font"] = load("res://fonts/hand/Caveat.ttf")
	return page_tex["font"]


func _dir_at(i: int) -> float:
	var a := road[maxi(0, i - 1)]
	var b := road[mini(road.size() - 1, i + 1)]
	return (b - a).angle()


func _progress_len() -> float:
	return lens[mini(progress_i, lens.size() - 1)]


## What the camera shows now, in world space.
func _view_rect() -> Rect2:
	var size := view / cam.zoom
	return Rect2(cam.get_screen_center_position() - size * 0.5, size)


## Is the place p on the page, or near enough to it that something standing there could show? (However the page is turned.)
func on_page(p: Vector2) -> bool:
	var half := view / cam.zoom * 0.5
	var d := (p - cam.get_screen_center_position()).rotated(-cam_rot)
	return absf(d.x) < half.x + 170.0 and d.y > -half.y - 260.0 and d.y < half.y + 170.0


## The nearest road point to the car, searched near where it was; what's far behind is dropped.
func _track() -> void:
	var best := progress_i
	var bd := INF
	for i in range(maxi(0, progress_i - 20), mini(road.size(), progress_i + 60)):
		var d := pos.distance_squared_to(road[i])
		if d < bd:
			bd = d
			best = i
	progress_i = best
	dist = maxf(dist, lens[best] / 10.0)
	var drop := progress_i - 180
	if drop > 60:
		road = road.slice(drop)
		widths = widths.slice(drop)
		lens = lens.slice(drop)
		progress_i -= drop
		var behind := lens[0]
		while not corners.is_empty() and float(corners[0]["len"]) < behind:
			corners.pop_front()
		# the rest of the clean-up behind the car, one part a frame (all in one frame it stuttered the ride)
		prune_jobs = [scrib.prune.bind(behind), inks.prune.bind(behind), street.prune.bind(behind), _prune_pages.bind(behind), _prune_marks]
	if not prune_jobs.is_empty():
		(prune_jobs.pop_front() as Callable).call()


func _prune_pages(behind: float) -> void:
	while not seams.is_empty() and float(seams[0]["len"]) < behind:
		seams.pop_front()
	while not page_bits.is_empty() and float(page_bits[0]["len"]) < behind:
		(page_bits.pop_front()["node"] as Node).queue_free()
	while not chunks.is_empty() and float(chunks[0]["end_len"]) < behind:
		(chunks.pop_front()["node"] as Node).queue_free()


func _prune_marks() -> void:
	var keep: Array = []
	var seen := _view_rect().grow(400.0)
	for m in still_marks:
		if not is_instance_valid(m["node"]):  # (gone with the bridge it was on)
			continue
		if seen.intersects(m["box"]):
			keep.append(m)
		else:
			if m["node"] == mark_bucket:
				mark_bucket = null
			(m["node"] as Node).queue_free()
	still_marks = keep


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	clock += delta
	SafetyNet.step(delta)
	match state:
		"home":
			start_page.update(delta)
			if _input_side() != 0 and start_page.mode == "swap" and overlay == null:
				start_page.garage.hurry()  # held during a swap: the new car is yours at once
			home_hold = home_hold + delta if _input_side() != 0 and start_page.mode == "home" and overlay == null else 0.0
			if home_hold > 0.0 and launch_t >= 0.0:
				home_hold = HOLD_TO_START  # (DRIVE still held from the close look: it pulls away at once, no wait)
			elif launch_t >= START_CATCH + 0.3 and not carry_hold and touches.is_empty() and overlay == null:
				_launch_end()  # (let go before it pulled away: the revs fall away)
				drive_carry = false
			if home_hold >= HOLD_TO_START:  # held a side: the car breaks off its tricks for the start line
				state = "intro"
				start_page.begin_exit(road[START_JOIN])
				_launch_end()
				launch_go = 0.0  # (pulling away: the engine revs up and eases into the car's own, no tyre chirp)
		"intro":
			_intro(delta)
		"play":
			FpsMeter.begin()
			_drive(delta)
			FpsMeter.end("drive")
			_track()
			FpsMeter.end("track")
			_grow_road()
			FpsMeter.end("grow_road")
			_marks()
			FpsMeter.end("marks")
			_score(delta)
			FpsMeter.end("score")
		"crashed", "summary" when wreck != null and wreck.on:
			wreck.step(delta)
		"crashed", "summary":
			spin *= exp(-2.0 * delta)
			heading += spin * delta
			speed = move_toward(speed, 0.0, 300.0 * delta)
			pos += Vector2.from_angle(vdir) * speed * delta
			roadside.meet()
	if weather != null:
		weather.step(delta)
	FpsMeter.begin()
	_effects(delta)
	FpsMeter.end("effects")
	_amb_step(delta)
	crowd.update(delta)
	FpsMeter.end("amb_crowd")
	if start_page != null and start_page.mode == "gone":
		start_page.after(delta)  # the drone heads back to the pit
	fx.step(delta)
	FpsMeter.end("tyre_fx")
	wind.step(delta)
	smoke.step(delta)
	leaves.step(delta)
	dust.step(delta)
	wake.step(delta)
	tear.step(delta)
	mud.step(delta)
	slick.step(delta)
	FpsMeter.end("trails")
	roadside.step(delta)
	FpsMeter.end("roadside")
	hydrants.step(delta)
	FpsMeter.end("hydrants")
	inks.update()
	FpsMeter.end("inks")
	_squeal(delta)
	_engine(delta)
	FpsMeter.end("sound")
	_follow(delta)
	if state == "home" and start_page != null and start_page.garage != null:
		start_page.garage.showroom.late_update()  # (the close look's 3D camera, after the page's camera has moved)
	_levels(delta)
	cam.force_update_scroll()  # (a new offset left the old centre standing for a frame: the whole world stopped and then jumped)
	FpsMeter.end("camera")
	depth.update(delta, cam.get_screen_center_position(), _ground(pos))
	FpsMeter.end("depth")
	depth.tidy(lens[0] - 600.0)
	towers.update(delta)
	FpsMeter.end("towers")
	_place_paper()
	live.queue_redraw()
	top.queue_redraw()
	hud.queue_redraw()


func _input_side() -> int:
	var t := 0
	if Input.is_action_pressed("ui_left"):
		t -= 1
	if Input.is_action_pressed("ui_right"):
		t += 1
	for id in touches:
		t += -1 if float(touches[id]) < view.x * 0.5 else 1
	if carry_hold and touches.is_empty():
		t += 1
	if hold_lock:  # the hold that started the run is not steering: ignored until it is let go
		if t != 0:
			return 0
		hold_lock = false
	return clampi(t, -1, 1)


func _unhandled_input(event: InputEvent) -> void:
	var page := state == "home" and start_page != null
	if page and not Front.ON and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		if start_page.menu.finger(event.index, event is InputEventScreenDrag or event.pressed, event.position):
			touches.clear()  # (two fingers on the paper: pinching, not holding a side)
			fingers.erase(event.index)
			return
	if page and front != null and (event is InputEventScreenDrag or (event is InputEventScreenTouch and event.pressed)) and not front.lets_through(event.position):
		return  # (on one of the pages, or a button over the pit: front.gd has it, it is not a hold)
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position.x
		else:
			fingers.erase(event.index)
		if event.pressed:
			if page and start_page.tap(_on_ground(event.position), event.position):
				return  # the gear or a setting: not a hold to start
			touches[event.index] = event.position.x
		else:
			touches.erase(event.index)
			carry_hold = false
			if page:
				start_page.release()
	elif event is InputEventScreenDrag:
		if page:
			start_page.drag(_on_ground(event.position), event.position)
		if touches.has(event.index):
			touches[event.index] = event.position.x
		if fingers.has(event.index):
			fingers[event.index] = event.position.x


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		if state == "home" and start_page != null:
			start_page.release()  # (a hold on the garage's stub ends when the app is left)
		carry_hold = false  # (a finger held from DRIVE: its lift may never arrive once the app is left)
		fingers.clear()
		if state == "play" and overlay == null:
			_pause(true)
		elif state == "play" and overlay is PauseNote and overlay.phase in ["slowing", "counting", "resuming"]:
			overlay._freeze()  # leaving mid-way: frozen there and then, not left running
		if scrib:
			scrib.save_seen()  # the app may be closed from here
			inks.save()


## The car's handling: the car is always loose, a held side swings it into a drift that settles at its angle
## and carries the car round (deeper the longer it's held); letting go or switching sides swings it back like a
## pendulum. How easily depends on the car (vehicles.gd: its tier and its character).
func _drive(delta: float) -> void:
	if back_t >= 0.0:
		_turning_back(delta)
		return
	back_safe = maxf(0.0, back_safe - delta)
	_steer(delta)
	_move(delta)


## Just drive (drift_points.gd JUST_DRIVE): over a red line, or far off the road, the car is carried back to the road's middle
## and set going along it. It eases from the way it was going into the road's, with no stop and no spin.
const BACK_LEN := 0.9  # s it takes
const BACK_SPEED := 170.0  # the speed it comes back at, at most
const BACK_SAFE := 1.0  # s after it in which no line counts, so one slide isn't turned back twice
var back_t := -1.0  # s since it began (-1: not now)
var back_safe := 0.0
var back_pos := Vector2.ZERO  # where it would have gone on to,
var back_dir := 0.0  # which way,
var back_slip := 0.0  # how far round it was,
var back_l := 0.0  # and how far along the road it is
var back_off := Vector2.ZERO  # how far a building in the way has pushed it aside


func _turn_back() -> void:
	if back_t >= 0.0 or back_safe > 0.0:
		return
	back_t = 0.0
	back_pos = pos
	back_dir = vdir
	back_slip = wrapf(heading - vdir, -PI, PI)
	back_l = lens[progress_i]
	back_off = Vector2.ZERO
	chain_on = false


func _turning_back(delta: float) -> void:
	back_t += delta
	var u := smoothstep(0.0, BACK_LEN, back_t)
	speed = move_toward(speed, minf(speed, BACK_SPEED), 260.0 * delta)
	back_pos += Vector2.from_angle(back_dir) * speed * (1.0 - u) * delta
	back_l += speed * delta
	var f := clampf((back_l - lens[0]) / STEP, 0.0, road.size() - 2.0)
	var i := int(f)
	back_off *= exp(-delta * 5.0)
	pos = back_pos.lerp(road[i].lerp(road[i + 1], f - i), u) + back_off
	vdir = lerp_angle(back_dir, _dir_at(i), u)
	heading = vdir + back_slip * (1.0 - u)
	var aside := roadside.way_out().limit_length(600.0 * delta)  # (round the corner of a building, not through it; a little each frame, no jump)
	pos += aside
	back_off += aside
	slip = absf(back_slip) * (1.0 - u)
	drift_amt = clampf(slip / 0.7, 0.0, 1.0)
	yaw = 0.0
	on_road = true
	_input_side()  # (a hold let go of meanwhile)
	airborne = false
	car_vz = 0.0
	car_z = _ground(pos)
	prev_y = pos.y
	if back_t >= BACK_LEN:
		back_t = -1.0
		back_safe = BACK_SAFE
		slide = Vehicles.new_slide()
		slip_v = 0.0
		steer = 0.0
		shove = Vector2.ZERO
		wall_t = 0.0
		wall_w = 0.0
		wall_v = INF


func _steer(delta: float) -> void:
	var side := _input_side()
	steer += (side - steer) * (1.0 - exp(-delta * (8.0 if side != 0 else 4.0)))
	held_side = side
	var grip: float = inks.grip_mul(pos)
	var slides := hydrants.mine_now(delta)  # (wet tyres: hydrants.gd)
	var h := hydrants.handling(hd) if slides > 0.0 else hd
	var pace := smoothstep(0.0, 90.0, speed)  # (no swinging the nose round standing still)
	var b := wrapf(heading - vdir, -PI, PI)
	var old := heading
	slide["b"] = b
	slide["w"] = slip_v  # (a bump's kick, if one came)
	var n := maxi(1, ceili(delta * 120.0))
	var dt := delta / n
	for k in n:
		Vehicles.slide_step(h, slide, side, pace, dt)
		b = slide["b"]
		# the drift bends the travel: the more sideways, the tighter the line (never pivoting on the spot)
		vdir += h["FLOW_TURN"] * sin(b) * grip * minf(1.0, speed / 150.0) * dt
	slip_v = slide["w"]
	heading = vdir + b
	yaw = wrapf(heading - old, -PI, PI) / maxf(delta, 0.0001)
	slip = absf(b)
	drift_amt = clampf(slip / 0.7, 0.0, 1.0)
	if slip > 0.15 and speed > hd["FLOOR"]:  # a drift scrubs speed (deeper, more); let go and it pulls back up
		speed = maxf(hd["FLOOR"], speed - h["SCRUB"] * sin(minf(slip, 1.4)) * delta)


## How far a point is from the road's centre line (nearest centre point around index i).
func _off_line(p: Vector2, i: int) -> float:
	var best := INF
	for j in range(maxi(0, i - 4), mini(road.size(), i + 5)):
		best = minf(best, p.distance_squared_to(road[j]))
	return sqrt(best)


## The car's numbers, PACE times as quick, turning as much quicker so it holds the same curves.
func _quicken() -> void:
	hd = hd.duplicate(true)
	for k in ["SPEED", "STRONG_PULL", "ACCEL", "SCRUB", "FLOOR", "FLOW_TURN"]:
		hd[k] = float(hd[k]) * PACE


## A dev setting changed on the start page: applied straight away (handling waits for the page to be redrawn).
func apply_dev(key: String, value: Variant) -> void:
	match key:
		"paper":
			paper.texture = load(PAPERS.get(String(value), PAPERS["white"])["tex"])
		"car":
			var cid := String(value) if CARS.has(String(value)) else Vehicles.STARTER
			var car: Dictionary = CARS[cid]
			hd = Vehicles.handling(cid)
			_quicken()
			car_spec = Vehicles.SPECS[cid]
			car_pipe = Vehicles.EXHAUST.get(cid, Vector3(-2.2, 0.3, 0.3))
			car_tex = load(car["sheet"])
			car_fx = String(car.get("fx", ""))
			car_siren = car.get("siren", false)
			_load_engine(cid)
			car_px = int(car["px"])
			if not car_len_px.has(car["sheet"]):
				car_len_px[car["sheet"]] = _painted_width(car_tex.get_image(), car_px)
			car_scale = hd["CAR_LEN"] / maxf(8.0, float(car_len_px[car["sheet"]]))
			_wear(cid)
		"depth":
			_set_depth(String(value))
		"music":
			_radio()
		"fps":
			FpsMeter.on = bool(value)  # (the meter itself is main.gd's, over every page)
		"autodrive":
			PerfDrive.on = bool(value)


## What both handling models share: staying on the line, speed, moving, page edges and the ways out.
func _move(delta: float) -> void:
	var i := progress_i
	var half := widths[i] * 0.5
	var off := pos.distance_to(road[i])  # the car itself: red lines and losing the road go by this
	# The meet below the start line is open ground: coming out of it under your own control is no penalty.
	var in_lot := start_page != null and progress_i < 30 and start_page.in_lot(pos)
	# Only the rear tyres count for slowing: the paper drags once both of them are past the edge.
	var wh := _wheels()
	var was := on_road
	on_road = in_lot or _off_line(wh[0], i) < half or _off_line(wh[1], i) < half
	if was and not on_road:
		if not _just_drive():
			_word("line", pos, Lino.INK)
		_bank_chain()  # a broken chain still counts
	# Off the line the paper drags: the car eases down (never stops) so it can be steered back, and picks up
	# again gently once it's back between the lines.
	var cruise: float = hd["SPEED"] if on_road else OFF_SPEED
	if on_road and not airborne:  # downhill a little faster, uphill a little slower
		var fwd := Vector2.from_angle(vdir)
		var grade := (_ground(pos + fwd * 16.0) - _ground(pos - fwd * 16.0)) / 32.0
		cruise = maxf(OFF_SPEED, cruise - grade * SLOPE_K)
	if speed < cruise:
		if speed < hd["STRONG_PULL"] or not on_road:
			speed = move_toward(speed, minf(cruise, hd["STRONG_PULL"]) if on_road else cruise, hd["ACCEL"] * delta)
		if on_road and speed >= hd["STRONG_PULL"] - 0.01:
			speed += (cruise - speed) * (1.0 - exp(-delta * TOP_EASE))
	else:
		speed += (cruise - speed) * (1.0 - exp(-delta * 0.7))
	_roll(delta)
	roadside.meet()
	_air(delta)
	_seam_bump()
	if in_lot:
		return
	var out_side := signf((pos - road[i]).dot(Vector2.from_angle(_dir_at(i) + PI * 0.5)))
	if off > half + 34.0 and not _open_edge(lens[i], out_side) and (inks.red_here(lens[i]) or street.red_side_at(lens[i], out_side)):  # fully over a red line (a bridge's, or one beside a building)
		if not _just_drive():
			inks.mark_out(pos)
		_crash("Over the red line")
	if off > half + 170.0:
		_crash("Lost the road")


## Where the road has no edge on that side (rush.gd: a station's way in and out).
func _open_edge(_l: float, _side: float) -> bool:
	return false


var wall_hit := -9.0  # when it last struck something solid


var wall_n := Vector2.ZERO  # the way out of it
var wall_m := Vector2.ZERO  # and out of the one it struck just before
var wall_w := 0.0  # how fast it is being turned (rad/s)
var pressed := 0.0  # px it was moved out of things in this frame
var wall_aim := Vector2.ZERO  # where the car is turned to, until it runs free of it
var wall_t := 0.0  # s left of that turn
var wall_v := INF  # the speed it has left, reached within a moment
var shove := Vector2.ZERO  # what throws it back, dying away
const KNOCK_REST := 1.5  # s two have to be apart before the next light touch is heard
var knocks := {}  # who -> see fresh_knock


## Against something solid. Nothing jumps: the car is pressed out of it (`way`) and thrown back a little, it keeps the speed it
## had along it, and over the next moments (_roll) its travel and its nose turn together until it runs along it and away. The more
## straight into it, the more is lost. `rail`: a crash barrier, which gives: it only scrapes.
func _against(way: Vector2, rail: bool, mat := "") -> void:
	var nrm := way.normalized()
	var out := clampf(maxf(2.5, way.length() * 0.45), 0.0, minf(way.length(), maxf(0.0, 6.5 - pressed)))
	pressed += out
	pos += nrm * out
	var d := Vector2.from_angle(vdir)
	var into := -d.dot(nrm)
	if into <= 0.02:
		return  # (already coming away from it)
	var since := clock - wall_hit
	var fresh := since > 0.2 or nrm.dot(wall_n) < 0.5
	wall_hit = clock
	if fresh and since > 0.2:
		wall_m = Vector2.ZERO
	elif nrm.dot(wall_n) < 0.5:
		wall_m = wall_n
	if not fresh:  # (still leaning on it)
		wall_n = nrm
		wall_t = maxf(wall_t, 0.25)
		if knocks.has("wall"):
			knocks["wall"][0] = clock
		return
	var along := nrm.orthogonal()
	var lean := d.dot(along)
	if absf(lean) < 0.25:  # nearly straight in: to the side being held, or where its nose points, or the way the road goes
		var nose := Vector2.from_angle(heading).dot(along)
		if held_side != 0:
			lean = -d.orthogonal().dot(along) * held_side
		elif absf(nose) > 0.12:
			lean = nose
		else:
			lean = _way_on().dot(along)
	wall_aim = (along * (1.0 if lean >= 0.0 else -1.0) + nrm * (0.05 if rail else 0.08 + 0.14 * into)).normalized()
	if since < 0.35 and nrm.dot(wall_n) < 0.5 and (nrm + wall_n).length() > 0.3:  # in a corner between two things: out of both
		wall_aim = (nrm + wall_n).normalized()
	wall_n = nrm
	wall_t = 0.7
	var kept := sqrt(maxf(0.0, 1.0 - into * into))
	wall_v = minf(wall_v, maxf(speed * (kept - (0.08 if rail else 0.25) * into), minf(speed, 70.0)))
	shove = (shove + nrm * speed * into * (0.14 if rail else 0.26)).limit_length(80.0)
	# struck ahead of its middle the nose is pushed off, struck behind it the tail
	var deep := Vector2.ZERO
	for q: Vector2 in roadside.car:
		if deep == Vector2.ZERO or q.dot(nrm) < (pos + deep).dot(nrm):
			deep = q - pos
	slip_v = slip_v * 0.5 + clampf(deep.cross(nrm) * speed * into * 0.0003, -1.3, 1.3)
	if fresh_knock("wall", into):
		var at := pos - nrm * 16.0
		hit_sound(mat if mat != "" else ("rail" if rail else "wall"), at, into)
		if into > 0.6 and not rail:
			crowd_ooh(at)
		Game.vibrate(int(lerpf(8.0, 45.0, into)))
		jolt_t = clock
		jolt_k = lerpf(0.06, 0.5, into)
		if into > 0.5 and state == "play":
			_bank_chain()


## The way the road goes here.
func _way_on() -> Vector2:
	return Vector2.from_angle(_dir_at(progress_i))


## The car moves on. Just after a crash it doesn't drive into what it struck, but slides along it while it turns away.
func _roll(delta: float) -> void:
	pressed = 0.0
	if wall_v < INF:
		speed += (wall_v - speed) * (1.0 - exp(-delta * 18.0)) if speed > wall_v else 0.0
		if speed <= wall_v + 4.0 or wall_t <= 0.0:
			wall_v = INF
	var go := Vector2.from_angle(vdir) * speed
	if wall_t > 0.0:
		wall_t -= delta
		var left := wrapf(wall_aim.angle() - vdir, -PI, PI)
		if go.dot(wall_n) >= speed * 0.04 or absf(left) < 0.03:
			wall_t = 0.0  # (clear of it)
			wall_w = 0.0
		else:
			wall_w = move_toward(wall_w, clampf(left * 9.0, -4.8, 4.8), 45.0 * delta)
			vdir += wall_w * delta
			heading += wall_w * delta
			go = Vector2.from_angle(vdir) * speed
			go -= wall_n * minf(0.0, go.dot(wall_n))
			if wall_m != Vector2.ZERO:
				go -= wall_m * minf(0.0, go.dot(wall_m))
	if shove != Vector2.ZERO:
		go += shove
		shove *= exp(-delta * 7.0)
		if shove.length_squared() < 4.0:
			shove = Vector2.ZERO
	pos += go * delta


## The car's height: on the ground it follows the ground; over a sharp crest at speed the ground falls away
## faster than gravity can pull the car down, so it leaves it for a moment and lands with a thump.
func _air(delta: float) -> void:
	if delta <= 0.0:
		return
	var gh := _ground(pos)
	if airborne:
		car_vz -= GRAVITY * delta
		car_z += car_vz * delta
		if car_z <= gh:
			airborne = false
			car_z = gh
			jolt_t = clock
			jolt_k = clampf(-car_vz / 160.0, 0.25, 0.8)
			_play("land", lerpf(-12.0, -4.0, jolt_k), 1.0)
			Game.vibrate(20)
		return
	var vz := (gh - car_z) / delta
	if absf(vz) > 600.0:  # the ground under the car jumped (a run starting on a hill, a level changing): just follow it
		car_z = gh
		car_vz = 0.0
		return
	if speed > 200.0 and car_vz > 0.0 and vz < car_vz - GRAVITY * delta * 1.2 and depth.strength > 0.0:
		airborne = true  # (keeps its upward speed off the crest)
		car_vz = minf(car_vz, 90.0)  # (a hop, never a launch: a step can kick hard)
		car_z += car_vz * delta
		return
	car_vz = vz
	car_z = gh


## Over a page edge the car thumps down the step onto the next sheet: a small knock, a little speed lost.
func _seam_bump() -> void:
	for sm in seams:
		if sm["hit"] or pos.x < sm["x0"] or pos.x > sm["x1"]:
			continue
		if signf(prev_y - sm["y"]) != signf(pos.y - sm["y"]):
			sm["hit"] = true
			if depth.flat_k(pos) < 0.5:
				continue  # (on a big set piece's level ground there is no step to feel)
			jolt_t = clock
			jolt_k = 0.5 if get("plan") == null else 0.0  # (the checkpoint rush crosses one every few seconds)
			speed *= 0.97
			slip_v += rng.randf_range(-1.0, 1.0) * jolt_k * 1.5  # (a kick to the body's swing)
			_play("land", -10.0, 1.1)
			Game.vibrate(15)
	prev_y = pos.y


## How far the car is sunk in a bump right now (0..1), for the squash and the camera shake.
func _jolt() -> float:
	var t := clock - jolt_t
	return jolt_k * exp(-t * 9.0) if t >= 0.0 else 0.0


# ---------------------------------------------------------------- the paper

## Where the tyres touch the page (rear right, rear left, front right, front left): from the car's own
## measures, and seen as its picture is, from 30 degrees off overhead (the ground squeezed to cos 30 up and
## down the screen), so the marks run right under the tyres drawn, whichever way it faces.
func _wheels() -> Array:
	var m: float = hd["CAR_LEN"] / float(car_spec.get("len", 4.5))  # (page units per metre)
	var tr: float = float(car_spec.get("tr", 0.73)) * m
	var ftr: float = float(car_spec.get("ftr", car_spec.get("tr", 0.73))) * m  # (the fronts, where they stand wider or closer)
	var fa: float = float(car_spec.get("fa", 1.27)) * m
	var ra: float = float(car_spec.get("ra", -1.31)) * m
	var f := Vector2.from_angle(heading)
	var r := f.orthogonal()
	var out := []
	for o in [f * ra + r * tr, f * ra - r * tr, f * fa + r * ftr, f * fa - r * ftr]:
		var v: Vector2 = (o as Vector2).rotated(-cam_rot)
		v.y *= SHEET_TILT_COS
		out.append(pos + v.rotated(cam_rot))
	return out


## The two ends of its exhaust on the page, seen as its picture is (higher up is further up the screen): where its own
## effect comes out.
func _pipes() -> Array:
	var m: float = hd["CAR_LEN"] / float(car_spec.get("len", 4.5))
	var ex: Vector3 = car_pipe * m
	var out := []
	for e: float in [1.0, -1.0]:
		var v := Vector2(ex.x, ex.z * e).rotated(heading - cam_rot)
		v.y = v.y * SHEET_TILT_COS - ex.y * 0.5
		out.append(pos + v.rotated(cam_rot))
	return out


## The cars' own effects are drawn just under the car, so nothing that comes out of it shows over it, and the tyre smoke
## just over it: all of it under whatever the car is under (a bridge, an upper road, a building), and seen through that
## only as much as the car is.
## The look your car was given in the garage (looks.gd): its pictures, made on the phone (car_bake.gd; its own until they are there),
## and its trail's colour.
func _wear(id: String) -> void:
	worn = id
	var cfg := _load()
	var mine := _my_car() == id  # (a rival shown driving stays as it is)
	var how := Looks.on(cfg, id)
	car_tex = load(CARS[id]["sheet"])
	if mine:
		CarBake.ask(get_tree(), cfg, id, func():
			var made := CarBake.sheet_of(id)
			if worn == id and made != null:
				car_tex = made)
	trail_mat = _trail_mat(id, how["smoke"] if mine else "")
	_trails_under()


func _my_car() -> String:
	var id := String(_load().get_value("dev", "car", Vehicles.STARTER))
	return id if CARS.has(id) else Vehicles.STARTER


func _trail_mat(id: String, smoke: String) -> ShaderMaterial:
	if smoke == "":
		return null
	var m: ShaderMaterial = trail_kept
	if m == null:
		m = depth.make_material(false, "trail")
		trail_kept = m
		var warm := Node2D.new()  # (drawn through once from the start, too faint to see: made ready at the first drift it was a jolt)
		warm.material = m
		warm.draw.connect(func() -> void: warm.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(2, 0), Vector2(0, 2)]), Color(1, 1, 1, 0.004)))
		world.add_child(warm)
		RenderingServer.canvas_item_set_custom_rect(warm.get_canvas_item(), true, Rect2(-1e7, -1e7, 2e7, 2e7))
	Looks.tint_mat(m, id, smoke)
	return m


const Looks = preload("res://scripts/looks.gd")
const CarBake = preload("res://scripts/car_bake.gd")
var worn := ""  # the car whose look is on
var trail_kept: ShaderMaterial
var trail_mat: ShaderMaterial  # its trail in a colour that was bought (null: its own)


func _trails_under() -> void:
	if trail_mat != null:  # (the same height as the crossing's own material, or as the ground's)
		for key: String in ["lift_c", "lift_h", "lift_r0", "lift_r1"]:
			trail_mat.set_shader_parameter(key, (on_upper["mat"] as ShaderMaterial).get_shader_parameter(key) if not on_upper.is_empty() else (Vector2.ZERO if key == "lift_c" else 1.0 if key == "lift_r1" else 0.0))
	for n: Node2D in [wind, smoke, leaves, dust, wake, tear, mud, slick, fx.over]:
		var at := top.get_index() + (1 if n == fx.over else 0)
		world.move_child(n, at - (1 if n.get_index() < top.get_index() else 0))
		n.use_parent_material = on_upper.is_empty()  # (up on a bridge, they're at its height too)
		n.material = null if on_upper.is_empty() else on_upper["mat"]
		if trail_mat != null and n != fx.over:
			n.use_parent_material = false
			n.material = trail_mat


## Graphite skids whenever it slides; past a hard slide the tyres start ripping the paper itself.
func _marks() -> void:
	var wheels := _wheels()
	# The rears mark as soon as the car slides; the fronts only in a real drift (the whole car going
	# sideways drags them too), and lighter. Each has a higher slip to start than to stop, so no gaps.
	# Once on, a mark only stops when the car has been gripping with no side held for a while, so a quick
	# lift between corners never breaks the line.
	var quiet := _input_side() == 0 and slip < 0.12 or speed < 40.0
	skid_quiet = skid_quiet + get_process_delta_time() if quiet else 0.0
	var stop := skid_quiet > SKID_GRACE
	skid_on[0] = not stop if skid_on[0] else slip > 0.18 and speed > 40.0
	skid_on[1] = not stop if skid_on[1] else slip > 0.30 and speed > 40.0
	var swims: bool = hydrants.mine["in"]  # (in a puddle: no marks there, and wet tracks out of it)
	var wet := hydrants.track(hydrants.mine)
	var ripping := slip > 0.75 and speed > 110.0 and not swims and wet.a <= 0.0  # anywhere on the sheet: off the track is the same paper
	for k in 4:
		var w: Vector2 = wheels[k]
		skid_tip[k] = w
		var front := k >= 2
		if live_skid[k] != null and (live_skid[k] as Dictionary).has("wet") != (wet.a > 0.0):
			_still_skid(k)
		if wet.a > 0.0 and not swims and not front and speed > 20.0:
			if live_skid[k] == null:
				live_skid[k] = {"pts": PackedVector2Array([w]), "a": 1.0, "col": wet, "w": 4.8, "wet": true}
			var wp: PackedVector2Array = live_skid[k]["pts"]
			if wp[wp.size() - 1].distance_to(w) > 5.0:
				wp.append(w)
				live_skid[k]["pts"] = wp
				if wp.size() >= 12:  # (short pieces, each a little drier)
					_still_skid(k)
					live_skid[k] = {"pts": PackedVector2Array([w]), "a": 1.0, "col": wet, "w": 4.8, "wet": true}
		elif skid_on[1 if front else 0] and not swims and wet.a <= 0.0:
			if live_skid[k] == null:
				live_skid[k] = {"pts": PackedVector2Array([w]), "a": 0.6 if front else 0.35 if car_fx in ["mud", "slick"] else 1.0, "col": inks.skid_col(), "w": 4.5 if front else 6.0}
			var sk: Dictionary = live_skid[k]
			var pts: PackedVector2Array = sk["pts"]
			if pts[pts.size() - 1].distance_to(w) > 5.0:
				pts.append(w)
				sk["pts"] = pts
				if pts.size() >= MARK_POINTS:
					_still_skid(k)
					live_skid[k] = {"pts": PackedVector2Array([w]), "a": sk["a"], "col": inks.skid_col(), "w": sk["w"]}
		elif live_skid[k] != null:
			_still_skid(k)
		if front:
			continue  # only the driven rears tear the paper
		if ripping:
			if live_tear[k] == null:
				live_tear[k] = {"pts": PackedVector2Array([w]), "w": PackedFloat32Array([2.0]), "seed": rng.randf() * 100.0}
			var t: Dictionary = live_tear[k]
			var tp: PackedVector2Array = t["pts"]
			if tp[tp.size() - 1].distance_to(w) > 6.0:
				tp.append(w)
				var ww: PackedFloat32Array = t["w"]
				ww.append(clampf(4.0 + (slip - 0.75) * 18.0, 3.0, 11.0))
				t["pts"] = tp
				t["w"] = ww
				if clock - rip_t > 0.3:  # the paper keeps tearing: a fresh rip every so often
					rip_t = clock
					_play("rip", -13.0, rng.randf_range(0.82, 0.9))  # low and steady: a higher pitch screeched
				if rng.randf() < 0.6:  # torn bits of paper kick up
					flakes.append({"p": w, "v": Vector2.from_angle(vdir + PI + rng.randf_range(-1.0, 1.0)) * rng.randf_range(40, 120), "t": clock, "a": rng.randf() * TAU, "s": rng.randf_range(2.5, 5.0)})
				if tp.size() >= MARK_POINTS:  # carry on seamlessly in a fresh piece
					_still_tear(k, false)
					live_tear[k] = {"pts": PackedVector2Array([tp[tp.size() - 2], w]), "w": PackedFloat32Array([ww[ww.size() - 2], ww[ww.size() - 1]]), "seed": t["seed"] + 7.0, "joined": true}
		elif live_tear[k] != null:
			_still_tear(k, true)
	var wets := swims or wet.a > 0.0  # (nor smoke or anything else behind it, until its tyres are dry)
	var smears := 0.0 if wets else slip
	fx.haze = HAZE.get(car_fx, 1.0)
	fx.emit(get_process_delta_time(), [wheels[0], wheels[1]], vdir, speed, smears, hd["SPEED"], skid_on[0] and not wets, ripping)
	if car_fx == "wind":
		wind.emit(get_process_delta_time(), vdir, speed, smears, hd["SPEED"], _pipes())
	elif car_fx == "smoke" or car_fx == "forge":
		smoke.forge = car_fx == "forge"
		smoke.emit(get_process_delta_time(), vdir, speed, smears, hd["SPEED"], _pipes())
	elif car_fx == "leaves":
		leaves.emit(get_process_delta_time(), vdir, speed, smears, hd["SPEED"], _pipes())
	elif car_fx == "wake":
		wake.emit(get_process_delta_time(), vdir, speed, smears, hd["SPEED"], _pipes())
	elif car_fx == "tear":
		tear.emit(get_process_delta_time(), vdir, speed, smears, hd["SPEED"], _pipes())
	elif car_fx == "mud":
		mud.emit(get_process_delta_time(), vdir, speed, smears, hd["SPEED"], [wheels[0], wheels[1]])
	elif car_fx == "slick":
		slick.emit(get_process_delta_time(), vdir, speed, smears, hd["SPEED"], [wheels[0], wheels[1]])
	elif car_fx == "dust":
		dust.emit(get_process_delta_time(), vdir, speed, smears, hd["SPEED"], _pipes())


func _still_skid(k: int) -> void:
	var sk: Dictionary = live_skid[k]
	live_skid[k] = null
	if (sk["pts"] as PackedVector2Array).size() < 2:
		return
	var parts := _mark_parts()
	_skid_tris(sk, parts)
	_still(parts, sk["pts"])


func _still_tear(k: int, ends: bool) -> void:
	var t: Dictionary = live_tear[k]
	live_tear[k] = null
	if (t["pts"] as PackedVector2Array).size() < 2:
		return
	t["end"] = ends
	var parts := _mark_parts()
	_tear_tris(t, parts)
	_still(parts, t["pts"])


## Finished marks are drawn in groups of up to 24 per node (one node each cost the phone hundreds of draw
## calls on a drifty run). A group is redrawn when a mark joins it, then stays still.
func _still(parts: Array, pts: PackedVector2Array) -> void:
	var box := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		box = box.expand(q)
	box = box.grow(16.0)
	var parent: Node = on_upper["marks"] if on_upper.has("marks") and is_instance_valid(on_upper["marks"]) else marks_layer
	if mark_bucket == null or not is_instance_valid(mark_bucket) or bucket_n >= mark_group or mark_bucket.get_parent() != parent:
		var all := _mark_parts()
		bucket = all
		bucket_n = 0
		mark_bucket = DrawNode.new()
		mark_bucket.draw_fn = func(c: Node2D):
			_draw_parts(c, all)
		parent.add_child(mark_bucket)
		if parent != marks_layer:
			mark_bucket.use_parent_material = true  # (drawn through the bridge's lift, on its deck)
		still_marks.append({"node": mark_bucket, "box": box})
	for k in parts.size():  # (only the new mark's triangles are worked out; the rest are kept)
		_add_tris(bucket[k], parts[k][0], parts[k][1])
	bucket_n += 1
	var last: Dictionary = still_marks[still_marks.size() - 1]
	last["box"] = (last["box"] as Rect2).merge(box)  # a group is dropped only once all of it is off screen
	mark_bucket.queue_redraw()


# ---------------------------------------------------------------- sound

func _sound_setup() -> void:
	# (sounds cut from Mixkit recordings are not in the repo, sounds/.gitignore: a copy without them plays the rest)
	for k in SOUNDS:
		var takes: Array = (SOUNDS[k] as Array).filter(func(p): return ResourceLoader.exists(p)).map(func(p): return load(p))
		if not takes.is_empty():
			snd[k] = takes
	for k in SETS:
		var takes: Array = []
		for i in int(SETS[k][1]):
			var path := "res://sounds/%s_%d.ogg" % [SETS[k][0], i + 1]
			if ResourceLoader.exists(path):
				takes.append(load(path))
		if not takes.is_empty():
			snd[k] = takes
	ears = AudioListener2D.new()
	world.add_child(ears)
	ears.make_current()
	for i in 12:
		var q := AudioStreamPlayer2D.new()
		q.max_distance = 1600.0
		q.attenuation = 1.4
		q.panning_strength = 0.55  # (near the car: never all from one side)
		world.add_child(q)
		near_shots.append(q)
	amb = AudioStreamPlayer.new()
	amb.volume_db = -80.0
	add_child(amb)
	surf = AudioStreamPlayer.new()
	surf.volume_db = -80.0
	add_child(surf)
	squeal = AudioStreamPlayer.new()
	var loop: AudioStreamOggVorbis = (load("res://sounds/squeal_loop.ogg") as AudioStreamOggVorbis).duplicate()
	loop.loop = true
	squeal.stream = loop
	squeal.volume_db = -80.0
	add_child(squeal)
	squeal.play(rng.randf() * loop.get_length())
	scrub = AudioStreamPlayer.new()  # silent unless USE_SCRUB (its sound file was removed)
	scrub.volume_db = -80.0
	add_child(scrub)
	chirp = AudioStreamPlayer.new()
	chirp.stream = loop
	chirp.volume_db = -80.0
	add_child(chirp)
	for i in 7:
		var p := AudioStreamPlayer.new()
		add_child(p)
		shots.append(p)
	_load_engine(String(_load().get_value("dev", "car", Vehicles.STARTER)))
	_radio()


## The engine sound for a car: its own loops (players only play while they're heard: see _engine).
## DRIVE has filled in the close look: that car's engine takes over here, blipping and holding its revs.
func launch(car_id: String) -> void:
	_load_engine(car_id)
	if starter == null:
		starter = AudioStreamPlayer.new()
		add_child(starter)
	var start := "res://sounds/engines/%s/start.wav" % ENGINES.get(car_id, {}).get("as", car_id)
	if Game.sound_on and ResourceLoader.exists(start):  # (a car without one: its engine just comes in)
		starter.stream = load(start)
		starter.volume_db = -6.0
		starter.play()
	drive_carry = true
	launch_t = 0.0
	launch_go = -1.0
	shift_t = -9.0  # (on the throttle)


func _launch_end() -> void:
	if launch_t >= 0.0:
		launch_t = -1.0
		launch_go = 0.0


func _load_engine(car_id: String) -> void:
	if car_id == engine_id and not engine_layers.is_empty():
		return  # (already this car's: its loops play on without a break)
	engine_id = car_id
	for l in engine_layers:
		for k in 2:
			if l[k] != null:
				(l[k] as Node).queue_free()
	engine_layers.clear()
	var eng: Dictionary = ENGINES.get(car_id, ENGINES["generic"])
	if eng.has("rpm"):
		for r in eng["rpm"]:
			var on := AudioStreamPlayer.new()
			on.stream = load("res://sounds/engines/%s/on_%d.wav" % [eng.get("as", car_id), r])
			add_child(on)
			var off := AudioStreamPlayer.new()
			off.stream = load("res://sounds/engines/%s/off_%d.wav" % [eng.get("as", car_id), r])
			add_child(off)
			engine_layers.append([on, off, float(r)])
		engine_top = float(eng["rpm"][eng["rpm"].size() - 1])
	else:
		for layer in eng["layers"]:
			var p := AudioStreamPlayer.new()
			var st: AudioStreamOggVorbis = (load(layer[0]) as AudioStreamOggVorbis).duplicate()
			st.loop = true
			p.stream = st
			add_child(p)
			engine_layers.append([p, null, float(layer[1])])
		engine_top = 7800.0


## The music is a session-long radio (radio.gd) on the root, so it carries on across runs.
func _radio() -> void:
	var cfg := _load()
	var pick := String(cfg.get_value("dev", "music", "shuffle"))
	if pick == "off":  # (2026-12-22) "off" left the list of tracks: who had chosen it has the music switched off instead
		pick = "shuffle"
		cfg.set_value("dev", "music", pick)
		cfg.save(SAVE)
		Game.set_setting("music", false)
	var r: Node = get_tree().root.get_node_or_null("Radio")
	if r == null:
		r = Radio.new()
		r.name = "Radio"
		get_tree().root.add_child(r)
		var paths := {}
		for k in TRACKS:
			paths[k] = TRACKS[k]["path"]
		r.off = not Game.music_on
		r.setup(paths, pick)
	else:
		r.choose(pick)


func _play(kind: String, db: float, pitch := 1.0, vary := true) -> void:
	if not Game.sound_on or not snd.has(kind):
		return
	var p: AudioStreamPlayer = _free(shots, shot_i)
	shot_i = (shots.find(p) + 1) % shots.size()
	p.stream = _take(kind)
	p.volume_db = db
	p.pitch_scale = pitch * (rng.randf_range(0.94, 1.06) if vary else 1.0)  # never quite the same twice
	p.play()


## The next player in a pool that is not still playing something (a long one isn't cut off); the next in turn if all are.
func _free(pool: Array, from: int) -> Node:
	for k in pool.size():
		var p = pool[(from + k) % pool.size()]
		if not p.playing:
			return p
	return pool[from]


## One of a set's takes, never the one played last.
func _take(kind: String) -> AudioStream:
	var takes: Array = snd[kind]
	var k := rng.randi() % takes.size()
	if takes.size() > 1 and k == int(last_take.get(kind, -1)):
		k = (k + 1 + rng.randi() % (takes.size() - 1)) % takes.size()
	last_take[kind] = k
	return takes[k]


## A sound that happens at a place on the page: quieter further off, a little to that side.
func _play_at(kind: String, at: Vector2, db: float, pitch := 1.0, vary := true) -> AudioStreamPlayer2D:
	if not Game.sound_on or not snd.has(kind) or near_shots.is_empty():
		return null
	var p: AudioStreamPlayer2D = _free(near_shots, near_i)
	near_i = (near_shots.find(p) + 1) % near_shots.size()
	p.stream = _take(kind)
	p.position = at
	p.volume_db = db
	p.pitch_scale = pitch * (rng.randf_range(0.94, 1.06) if vary else 1.0)
	p.play()
	return p


## Something the car leans on or bounces along is heard (and felt) once, not over and over: again only after they have been apart
## for a while, or when it is plainly a harder knock. Asked on every frame of the touch, by every mode (race.gd, rush_rival.gd, _against).
func fresh_knock(who: String, heavy: float) -> bool:
	var was: Array = knocks.get(who, [-9.0, -1.0, -9.0])  # [when they last touched, how hard the one heard was, when that was]
	var loud: float = was[1] if clock - float(was[0]) < KNOCK_REST else -1.0
	var fresh := heavy > 0.045 and heavy >= minf(loud + 0.2, 0.8) and clock - float(was[2]) > 0.6  # (a mere lean makes no sound; a full hit always does)
	knocks[who] = [clock, heavy if fresh else loud, clock if fresh else was[2]]
	return fresh


## The car hitting something: what it is made of (HIT), how hard (0..1).
func hit_sound(mat: String, at: Vector2, heavy: float) -> void:
	for l: Array in HIT.get(mat, HIT["wall"]):
		_play_at(l[0], at, lerpf(-15.0, -3.0, heavy) + float(l[1]), float(l[2]) * lerpf(1.12, 0.88, heavy))


## Every human voice in the game goes through here (say, crowd_ooh): a cry is heard once, and not again until nobody has asked for it
## for CRY_REST s. What goes on (a row of people, somebody pushed along, a wall leant on) asks again and again, and is heard once.
func _may_cry(kind: String) -> bool:
	var last: float = asked_kind.get(kind, -99.0)
	asked_kind[kind] = clock
	if clock >= last and clock - last <= float(CRY_REST.get(kind, 0.0)):
		return false
	var now := Time.get_ticks_msec()
	var end: bool = kind == "ooh_crowd" and state == "crashed"
	if now - int(cried.get("", -99999)) < (CRY_END if end else CRY_ANY) * 1000.0 or not end and now - int(cried.get(kind, -99999)) < CRY_SAME * 1000.0:
		return false
	return true


## A voice is heard now.
func _cried(kind: String) -> void:
	cried[""] = Time.get_ticks_msec()
	cried[kind] = cried[""]


## Someone calling out (whoa, oof, wow): one voice at a time, and a pause between them. A hit (cut_in) doesn't wait for that
## pause: it cuts off whatever was being said (a "yeah!" for the drift that ended in them).
## The same call is not heard again within SAME_CALL s (driving along a row of people, one after another called out).
func say(kind: String, at: Vector2, gap := 1.6, cut_in := false) -> void:
	if not _may_cry(kind):
		return
	if not cut_in and (clock - voice_t < gap or clock - float(said_kind.get(kind, -99.0)) < SAME_CALL):
		return
	if cut_in and voice_p != null and voice_p.playing:
		voice_p.stop()
	voice_t = clock
	_cried(kind)
	said_kind[kind] = clock
	voice_p = _play_at(kind, at, -5.0, rng.randf_range(0.96, 1.08), false)


## The crowd's "ooh!" when the car crashes near people watching.
func crowd_ooh(at: Vector2) -> void:
	if crowd == null or not crowd.watching(at, 600.0) or not _may_cry("ooh_crowd"):  # (asked last: it starts the wait until the next one)
		return
	ooh_t = clock
	_cried("ooh_crowd")
	_play_at("ooh_crowd", at, -6.0, 1.0)


## The place's background sound (sounds/amb/<name>.ogg, a loop); "" for none. Faded in and out by _amb_step.
func ambience(name_: String) -> void:
	if name_ == amb_name:
		return
	amb_name = name_
	if name_ == "" or not ResourceLoader.exists("res://sounds/amb/%s.ogg" % name_):
		amb.stop()
		return
	var st: AudioStreamOggVorbis = (load("res://sounds/amb/%s.ogg" % name_) as AudioStreamOggVorbis).duplicate()
	st.loop = true
	amb.stream = st
	amb_vol = 0.0
	amb.volume_db = -80.0
	amb.play(rng.randf() * st.get_length())


## Which background this place has (each map says its own); the open road's goes by district.
func _ambience_here() -> String:
	if street == null or state == "home" or road.is_empty():
		return ""
	var d := street.district_at(lens[progress_i])
	if weather != null and night.dark > 0.55 and d in ["highway", "pass", "industrial", "suburb"]:
		return "night"  # (crickets, as in the checkpoint rush)
	return "docks" if d == "docks" else "city" if d == "downtown" else "country"


func _amb_step(delta: float) -> void:
	if amb == null:
		return
	ears.position = pos
	_loops_step(delta)
	ears.rotation = cam_rot  # (left and right as on screen: the view turns by cam_rot, as the people's bounce does, spectators.gd)
	var want_name := _ambience_here()
	if want_name != amb_name:
		amb_vol = move_toward(amb_vol, 0.0, delta * 0.8)  # the old one fades out before the new one comes in
		if amb_vol == 0.0:
			ambience(want_name)
	else:
		amb_vol = move_toward(amb_vol, 1.0 if amb_name != "" and Game.sound_on else 0.0, delta * 0.5)
	amb.volume_db = linear_to_db(maxf(amb_vol, 0.0001)) - 4.0
	amb.stream_paused = amb_vol <= 0.0
	# the tyres off the road
	var sname := _surface() if Game.sound_on else ""
	if sname != "" and sname != surf_name:
		var st: AudioStreamOggVorbis = (load("res://sounds/car/%s.ogg" % sname) as AudioStreamOggVorbis).duplicate()
		st.loop = true
		surf.stream = st
		surf.play(rng.randf() * st.get_length())
		surf_name = sname
	surf_vol = move_toward(surf_vol, 1.0 if sname != "" else 0.0, delta * 5.0)
	surf.volume_db = linear_to_db(maxf(surf_vol * clampf(speed / 300.0, 0.3, 1.0), 0.0001)) - 3.0
	surf.pitch_scale = lerpf(0.85, 1.15, clampf(speed / 500.0, 0.0, 1.0))
	surf.stream_paused = surf_vol <= 0.0


## A sound that goes on at a place (sounds/<path>, a loop), heard from there: quieter with distance, to the side it is on.
## Its "want" (0 to 1) says how loud it should be; it never jumps there, and out of hearing it pauses. {} if the file isn't here.
func loop_at(path: String, at: Vector2, far: float, db: float, want := 1.0) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {}
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		(st as AudioStreamOggVorbis).loop = true
	var q := AudioStreamPlayer2D.new()
	q.stream = st
	q.position = at
	q.max_distance = far
	q.attenuation = 1.3
	q.panning_strength = 0.8
	q.volume_db = -80.0
	world.add_child(q)
	q.play(rng.randf() * st.get_length())
	q.stream_paused = true
	var l := {"p": q, "db": db, "want": want, "vol": 0.0}
	loops.append(l)
	return l


func _loops_step(delta: float) -> void:
	var on := Game.sound_on and state != "home"
	for l: Dictionary in loops:
		var q: AudioStreamPlayer2D = l["p"]
		l["vol"] = move_toward(float(l["vol"]), float(l["want"]) if on else 0.0, delta * 1.5)
		q.volume_db = linear_to_db(maxf(float(l["vol"]), 0.0001)) + float(l["db"])
		# (past its edge it is silent anyway, Godot's own fade: there it stops decoding, and starts again unheard)
		q.stream_paused = float(l["vol"]) <= 0.0 or q.position.distance_to(pos) > q.max_distance * 1.05


## The loose ground under the car, for its sound ("" for none): off the open road it is gravel and grass.
func _surface() -> String:
	return "gravel" if state == "play" and not on_road and not airborne and speed > 60.0 else ""


## Tyres: silent while gripping, rising in and out with the slide (and softer as the car slows). Higher
## pitched the harder it slides.
func _squeal(delta: float) -> void:
	var on := (_driving() or state == "home") and Game.sound_on
	var spd := clampf(speed / hd["SPEED"], 0.3, 1.0)
	wob += delta
	var w := sin(wob * 1.7) * 0.025 + sin(wob * 4.3 + 1.0) * 0.015
	# The scrub: tyres just starting to slide, a rubbery skid; it steps back as the squeal takes over.
	var sw := smoothstep(0.06, 0.3, slip) * (1.0 - 0.6 * smoothstep(0.4, 0.9, slip)) * spd if on and USE_SCRUB else 0.0
	scrub_vol = move_toward(scrub_vol, sw, delta * 4.0)
	scrub.volume_db = linear_to_db(maxf(scrub_vol, 0.0001)) - 15.0
	scrub.pitch_scale = 0.9 + 0.15 * clampf(speed / hd["SPEED"], 0.0, 1.0) + w
	# The squeal: a real drift. It comes in at the pace of the slide and tails off slower as grip returns.
	var want := smoothstep(0.15, 0.9, slip) * spd if on else 0.0  # the original squeal, at the quieter level
	if state == "home":
		want *= 0.5  # the tricks at the meet, a little further off
	squeal_vol = move_toward(squeal_vol, want, delta * 3.0)
	squeal.volume_db = linear_to_db(maxf(squeal_vol, 0.0001)) - 16.0
	squeal.pitch_scale = 0.85 + 0.3 * clampf(slip / 1.2, 0.0, 1.0)
	# The chirp: the moment the tyres let go, a short bark from a random bit of the recording.
	if USE_CHIRP and on and chirp_slip < 0.28 and slip >= 0.28 and speed > 100.0 and clock - chirp_t > 0.8:
		chirp_t = clock
		chirp_left = CHIRP_LEN
		chirp.pitch_scale = rng.randf_range(1.15, 1.3)
		chirp.play(rng.randf() * (chirp.stream as AudioStreamOggVorbis).get_length() * 0.8)
	chirp_slip = slip
	if chirp_left > 0.0:
		chirp_left -= delta
		chirp.volume_db = linear_to_db(maxf(chirp_left / CHIRP_LEN, 0.0001)) - 18.0
		if chirp_left <= 0.0:
			chirp.stop()


## An automatic gearbox: the revs climb through each gear with speed, it changes up near the top and down
## when the car slows (off the line), and in a drift the revs flare because the rear wheels spin. The rev
## needle eases rather than jumps, so a change up is a quick fall and a change down a quick rise; the
## throttle lifts for a moment at each change. One engine recording is pitched to the revs.
func _engine(delta: float) -> void:
	var lo := 0.0 if gear == 1 else float(GEAR_TOP[gear - 2])
	var hi := float(GEAR_TOP[gear - 1])
	if speed > hi and gear < GEAR_TOP.size():
		gear += 1
		shift_t = clock
		if engine_bov and _driving():
			_play("bov", -8.0)  # the turbo dumps its boost as the throttle lifts for the change
	elif gear > 1 and speed < lo - 12.0:
		gear -= 1
		shift_t = clock
	lo = 0.0 if gear == 1 else float(GEAR_TOP[gear - 2])
	hi = float(GEAR_TOP[gear - 1])
	var t := clampf((speed - lo) / (hi - lo), 0.0, 1.0)
	var want := lerpf(IDLE_RPM * 1.6 if gear == 1 else PULL_RPM, SHIFT_RPM, t)
	if _driving() or state == "home":  # the tricks on the start page rev it too
		want += drift_amt * clampf(slip / 0.8, 0.0, 1.0) * 1800.0  # wheelspin in the slide
	else:
		want = IDLE_RPM * 1.2  # crashed: off the throttle, settling to idle
	want = minf(want, 7800.0)
	if launch_t >= 0.0:  # the starter cranks (its own sound), it catches: a blip, then held ready to launch
		launch_t += delta
		var lt := launch_t - START_CATCH
		want = IDLE_RPM if lt < 0.0 else maxf(want, LAUNCH_RPM + 1900.0 * exp(-pow((lt - 0.18) / 0.12, 2.0)))
	elif launch_go >= 0.0:  # pulling away: the held revs ease into the car's own
		launch_go += delta
		var k := 1.0 - smoothstep(0.0, 1.0, launch_go)
		want = maxf(want, LAUNCH_RPM * k)
		if k <= 0.0:
			launch_go = -1.0
	rpm += (want - rpm) * (1.0 - exp(-delta * 9.0))
	var lift := smoothstep(0.0, 0.18, clock - shift_t)  # throttle lifts for the change, then back on
	var load_k := 1.0 if _driving() else (0.6 if state == "home" else 0.5)
	if state == "home" and start_page != null and start_page.mode == "look":
		load_k *= 0.25  # (the trick car goes quiet while you look at a car close up: its own engine revs)
	if state == "home" and start_page != null:
		load_k *= start_page.menu.hear()  # (out of earshot down at the maps)
	if launch_t >= 0.0 or launch_go >= 0.0:
		load_k = 1.0  # (the car you're about to drive: full voice, from the close look to the line)
	var vol := (0.55 + 0.45 * clampf((rpm - IDLE_RPM) / (SHIFT_RPM - IDLE_RPM), 0.0, 1.0)) * lerpf(0.55, 1.0, lift) * load_k
	if launch_t >= 0.0:
		vol *= smoothstep(0.0, 0.12, launch_t - START_CATCH)  # (silent while the starter cranks: it comes in as it catches)
	if not Game.sound_on:
		vol = 0.0
	# The car's own revs: the game's 1000 to 7800 spread over its range (the R34 screams higher than the 2JZ).
	var er := 1000.0 + (rpm - 1000.0) * (engine_top - 1000.0) / 6800.0
	# On the throttle, or off it (lifting for a change, crashed): its full-throttle and throttle-shut loops
	var on_k := lift if (_driving() or state == "home") else 0.0
	# Each layer plays nearest the revs it was recorded at, fading into its neighbours (equal power); only the
	# ones heard are playing (two at most at any revs, each on and off).
	var n := engine_layers.size()
	for k in n:
		var base: float = engine_layers[k][2]
		var w := 1.0
		if n > 1:
			var below: float = engine_layers[k - 1][2] if k > 0 else -INF
			var above: float = engine_layers[k + 1][2] if k < n - 1 else INF
			if er < base and k > 0:
				w = clampf((er - below) / (base - below), 0.0, 1.0)
			elif er > base and k < n - 1:
				w = clampf((above - er) / (above - base), 0.0, 1.0)
		for side in 2:
			var p: AudioStreamPlayer = engine_layers[k][side]
			if p == null:
				continue
			var t_k: float = (on_k if side == 0 else 1.0 - on_k) if engine_layers[k][1] != null else 1.0
			var g := vol * sqrt(w) * sqrt(t_k)
			if g < 0.003:
				if p.playing:
					p.stop()
				continue
			if not p.playing:
				p.play(randf() * p.stream.get_length())  # (layers never start in step: no phasing)
			p.volume_db = linear_to_db(g) - 10.0
			p.pitch_scale = clampf(er / base, 0.5, 2.0)


# ---------------------------------------------------------------- scoring and hits

## How far the road turns round the car, from a little behind it to well ahead (rad; +: to the right).
func _road_turn() -> float:
	return wrapf(_dir_at(mini(road.size() - 1, progress_i + 28)) - _dir_at(maxi(0, progress_i - 10)), -PI, PI)


func _just_drive() -> bool:
	return DriftPoints.JUST_DRIVE


## The people at the road see a drift.
func cheered() -> bool:
	return chain_on


## The chain's points as they stand.
func _chain_now() -> float:
	return (chain_pts if DriftPoints.SCORE_V2 else chain_pts * mult) if chain_on else 0.0


func _score(delta: float) -> void:
	if _just_drive():
		chain_on = on_road and speed > 60.0 and rad_to_deg(slip) > CHAIN_DEG  # (the people at the road still go by it)
		return
	var side := signf(wrapf(heading - vdir, -PI, PI))
	var v2 := DriftPoints.SCORE_V2
	if rad_to_deg(slip) > CHAIN_DEG and on_road:
		if not chain_on:  # a new chain
			for st in stamps:  # a stamp still sitting where the chain is shown flies off now, out of its way
				st["t"] = minf(float(st["t"]), clock - STAMP_HOLD)
			chain_on = true
			chain_pts = 0.0
			chain_mile = 0
			side_pts = 0.0
			mult = 1
			chain_side = side
		elif side != chain_side:  # linked from one side to the other: the combo goes up if that drift was a real one
			chain_side = side
			var earned := side_pts >= SWITCH_PTS
			if earned:  # cashed in: the meter starts again; not full yet, it carries over to the new side
				side_pts = 0.0
			if earned and mult < (DriftPoints.TOP if v2 else 9):
				mult += 1
				mult_t = clock
				best_combo = maxi(best_combo, mult)
				if not quiet:
					_word("×%d" % mult, pos + Vector2(0, -40), Lino.INK)
					_play("combo", -4.0, pow(2.0, (mult - 2) / 6.0), false)  # a whole tone higher with each combo step
		chain_grace = CHAIN_GRACE
		swap_wait = false
		var deg := rad_to_deg(slip)
		var steep := smoothstep(CHAIN_DEG, 65.0, deg)  # drifts settle at 30-60 and deepen when held
		var angle := lerpf(0.4, 1.0, steep) * (1.0 - smoothstep(85.0, 100.0, deg))  # a shallow slide still pays 40%, most from 65; past 90 is a spin
		var pace := clampf(speed / DRIFT_FLOOR, 0.2, 1.0)  # full pay at drift speed (a drift scrubs the car down to DRIFT_FLOOR); less only when crawling
		var edge := absf(widths[progress_i] * 0.5 - pos.distance_to(road[progress_i]))
		var close := 1.6 if edge < 26.0 and hud_style != "lap" and not v2 else 1.0  # drifting along the edge of the line pays more (not on the laps: they don't follow road[] there, timed_map._track)
		var got := 120.0 * angle * pace * close * inks.score_mul(lens[progress_i], pos) * delta  # before the combo
		if v2:
			var pays := 1.0
			if DriftPoints.BENDS_ONLY:
				var bend := _road_turn()
				pays = smoothstep(DriftPoints.BEND[0], DriftPoints.BEND[1], absf(bend)) if signf(bend) == side else 0.0
			bend_pay = move_toward(bend_pay, pays, delta / DriftPoints.EASE)
			var slow := DRIFT_FLOOR * 0.75
			got *= bend_pay * 2.0 * pow(clampf((speed - slow) / (float(hd["SPEED"]) * 0.9 - slow), 0.0, 1.2), 1.5)
		side_pts += got
		chain_pts += got * (mult * worth if v2 else 1.0)
		if int(chain_pts / 500.0) > chain_mile:  # every 500 points in the chain
			chain_mile = int(chain_pts / 500.0)
			if not quiet:
				_play("coin", -3.0, 1.45)
	elif chain_on:
		# Holding the other side (straight away, or pressed again before the short wait ran out after letting
		# go): it's a swap, so the chain waits for the car to swing through. Just straightening up does not.
		var inp := signi(_input_side())
		if not swap_wait and inp != 0 and float(inp) != chain_side:
			swap_wait = true
			chain_grace += SWAP_GRACE - CHAIN_GRACE
		chain_grace -= delta
		if chain_grace <= 0.0:
			_bank_chain()
	if not quiet:
		_clips()


## Cones and boxes (inks.gd): the nose near the cone, the tail in the box, while drifting. CLIP 150, PERFECT
## 300 into the chain (the combo multiplies it at the stamp); the points fly from the clip up to the chain
## (they count straight away). Any corner or side of the car touching a cone tips it over.
func _clips() -> void:
	var f := Vector2.from_angle(heading)
	var r := f.orthogonal()
	var front: Vector2 = pos + f * hd["CAR_LEN"] * 0.5
	var back: Vector2 = pos - f * hd["CAR_LEN"] * 0.5
	var nose := [front, front + r * 13.0, front - r * 13.0]
	var tails := [back + r * 13.0, back - r * 13.0]
	var body := nose + tails + [pos + r * 13.0, pos - r * 13.0]  # anything of the car touching a cone tips it
	var drifting := rad_to_deg(slip) > CHAIN_DEG and on_road
	for ev in inks.clip_check(nose, tails, body, lens[progress_i], drifting):
		var perfect := int(ev["grade"]) == 2
		var pts := 300 if perfect else 150  # before the combo, like everything in the chain
		var col := Lino.RED if perfect else Lino.INK
		_word(("perfect +%d" if perfect else "clip +%d") % pts, Vector2(ev["p"]) + Vector2(0, -36), col)
		_play("clip", -3.0, 1.3 if perfect else 1.0, false)
		if chain_on:
			chain_pts += pts
			side_pts += pts
			var sp := _on_screen(Vector2(ev["p"]))
			flights.append({"pts": pts, "from": sp, "t": clock, "col": col})
		else:
			_stamp_points(pts, mult, "PERFECT" if perfect else "CLIP")


## The chain is over: it's banked, stamped in red ink and counted into the total.
func _bank_chain() -> void:
	flights.clear()
	if chain_on and chain_pts >= 5.0:
		_stamp_points(int(_chain_now()), mult)
	chain_on = false
	chain_pts = 0.0
	mult = 1


func _stamp_points(pts: int, combo := 1, label := "") -> void:
	score += pts
	if quiet:
		return
	if label == "":
		label = "BIG DRIFT" if pts > 1500 else "DRIFT"
	stamps.append({"pts": pts, "t": clock, "rot": rng.randf_range(-0.22, 0.22), "seed": rng.randi() % 100000, "combo": combo, "label": label})
	_play("stamp", -2.0 if pts > 1500 else -4.0, 0.9 if pts > 1500 else 1.0)  # the stamp thumping down (a big one deeper)
	Game.vibrate(12)


## The points this run has made so far that belong in the points total (ladder.gd): the maps, a race and the rush say theirs.
func _run_points() -> float:
	return 0.0


## This run's points that aren't in the total yet, and `more` besides, into it. The caller saves.
func _pay(cfg: ConfigFile, more := 0) -> void:
	var p := int(_run_points())
	Ladder.add_points(cfg, maxi(0, p - paid) + more)
	paid = maxi(paid, p)


## What the run has made is kept, however it is left from here (pause_note.gd, once it stands still; out of time; the end).
func keep_run(more := 0) -> void:
	var cfg := _load()
	if _keep(cfg, more):
		cfg.save(SAVE)


## The same into a save that is open already (a write takes some ms: one a frame, however much there is to keep). True: there was something.
func _keep(cfg: ConfigFile, more := 0) -> bool:
	if more <= 0 and int(_run_points()) <= paid:
		return false
	var before := Ladder.opened(cfg)
	_pay(cfg, more)
	Ladder.news(cfg, before)
	return true


func _crash(why: String) -> void:
	if state != "play":
		return
	if _just_drive():
		_turn_back()
		return
	_bank_chain()  # a broken chain still counts
	for st in stamps:  # the slow-motion freezes before a stamp could fly: count it into the total now
		st["t"] = clock - STAMP_HOLD - 0.45
	state = "crashed"
	crash_t = clock
	spin = 9.0 * (1.0 if rng.randf() < 0.5 else -1.0)
	_play("crash", 0.0)
	crowd_ooh(pos)
	Game.vibrate(70)
	prev_best = int(_load().get_value("best", "score", 0))
	scrib.save_seen()
	_save()
	# the spin-out in slow motion as the colour drains, then the run written up on the paper (pause_note.gd)
	if overlay != null and overlay is PauseNote:  # crashed while a pause was still easing back: it gives way
		overlay.queue_free()
		overlay = null
	if overlay == null:
		var note := PauseNote.new()
		overlay = note
		ui.add_child(note)
		note.setup(self, false, "crash", {"why": why, "score": int(score), "best": prev_best, "new_best": int(score) > prev_best,
			"dist": int(dist), "combo": best_combo})
		pause_btn.visible = false


func _word(text: String, p: Vector2, col: Color) -> void:
	words = [{"text": text, "p": p, "t": clock, "col": col}]


func _effects(delta: float) -> void:
	var keep: Array = []
	for f in flakes:
		if clock - float(f["t"]) < 0.9:
			f["p"] = Vector2(f["p"]) + Vector2(f["v"]) * delta
			f["v"] = Vector2(f["v"]) * exp(-4.0 * delta)
			f["a"] = float(f["a"]) + delta * 6.0
			keep.append(f)
	flakes = keep
	if not words.is_empty() and clock - float(words[0]["t"]) > 1.5:
		words.clear()


## The one camera: top down, north up, a little ahead of the car, zoomed to show the road coming up. If a
## note or drawing sits beside that stretch, it zooms out enough to show all of it rather than cut it off.
## Driving: the run itself, or the drive out of the bay before it.
func _driving() -> bool:
	return state == "play" or state == "intro"


## The car breaks off its tricks and sweeps to the start line (start_page.gd drives it), then the run is
## the player's: it carries on exactly as it is moving, the slide's swing included.
func _intro(delta: float) -> void:
	if map_cover != null and off_line:  # (past the line, on its way to the other map)
		pos += Vector2.from_angle(vdir) * speed * delta
	var done := off_line or start_page.drive_exit(delta)
	_marks()
	if start_page.menu.mode_id() != "endless":
		off_line = done
		if map_cover == null and (done or start_page.driver.s > start_page.driver.total * 0.5):
			map_cover = ColorRect.new()
			map_cover.color = Color(0.97, 0.965, 0.95, 0.0)  # (the cover the map itself starts under: city_map.gd)
			map_cover.size = get_viewport_rect().size
			map_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ui.add_child(map_cover)
		elif map_cover != null and map_cover.color.a < 1.0:
			map_cover.color.a = minf(1.0, map_cover.color.a + delta / 0.45)
			if map_cover.color.a >= 1.0:
				map_requested.emit(start_page.menu.mode_id())
		return
	if start_page.driver.s > 250.0:  # (well under way)
		_grow_road(3200.0)  # further than the run needs at first: built now, not just as the road becomes yours
	if done or start_page.can_take_over(road[START_JOIN]):  # as soon as it has turned onto the road, it's yours
		state = "play"
		slip_v = start_page.driver.slip_v
		hold_lock = true  # still holding from the start: no drift (and no scrub) until that hold is let go
		if drive_carry and carry_hold:  # (but DRIVE held all the way from the close look: that finger steers now,
			for i in fingers:  # as any hold in the run does; it was never a hold on the page)
				touches[i] = fingers[i]
			carry_hold = false
			hold_lock = false
		drive_carry = false
		prev_y = pos.y
		pause_btn.visible = true
		start_page.leave()


func _follow(delta: float) -> void:
	cam_rot = 0.0
	if state == "home":
		# the start page (or its settings), eased (between two parts home_menu.gd flies it); from the drive out on, the
		# follow below eases on from it. The sheet lies turned as the drive sees the place, so it is straight on the screen
		if start_page.mode != "fly":
			var k := 1.0 - exp(-delta * 3.5)
			page_at = page_at.lerp(start_page.cam_pos, k)
			page_z += (start_page.cam_zoom - page_z) * k
			page_lean = lerpf(page_lean, 1.0 if start_page.mode in ["home", "look", "swap"] else 0.0, k)
		_aim(page_at, page_z, page_lean, start_page.menu.turn, PIT_PITCH, PIT_LENS)
		tilt_t = 0.0
		return
	if tilt_t < 1.0:
		if tilt_t == 0.0:
			home_at = cam.position
			home_z = page_z
		tilt_t = minf(1.0, tilt_t + delta / TILT_SECS)
	var u := smoothstep(0.0, 1.0, tilt_t)
	var z := _drive_zoom()
	_look_ahead(delta, z)
	z = exp(lerpf(log(home_z), log(z), u)) * fx_zoom
	_ease_eye(delta)
	_aim(home_at.lerp(eye + lead, u), z, lerpf(page_lean, 1.0, u), 0.0, lerpf(PIT_PITCH, PITCH, u), lerpf(PIT_LENS, LENS, u))
	cam.offset = Vector2(0.25, 1.0) * 6.0 * _jolt() * sin((clock - jolt_t) * 34.0) + fx_shake / maxf(z, 0.01)  # (one soft bob: thrown about at random it looked like stutter)


## What the camera follows: the car as it travels, but where the car is pushed aside all at once (out of a wall, off another
## car) the view comes after it softly, instead of the whole world jumping by that much.
func _ease_eye(delta: float) -> void:
	if eye.distance_squared_to(pos) > 200.0 * 200.0 or delta <= 0.0:  # (just put there)
		eye = pos
		eye_was = pos
		eye_v = Vector2.from_angle(vdir) * speed
		return
	eye_v = eye_v.lerp((pos - eye_was) / delta, 1.0 - exp(-delta * 14.0))
	eye_was = pos
	eye = (eye + eye_v * delta).lerp(pos, 1.0 - exp(-delta * 9.0))


func _drive_zoom() -> float:
	return ZOOM * minf(view.x / 720.0, view.y / 1280.0)


## The car is in the middle of the screen when slow, and a little behind it when quick, by where it is
## travelling (smoothed past the swing of a drift).
func _look_ahead(delta: float, z: float) -> void:
	flow = flow.lerp(Vector2.from_angle(vdir) * speed, 1.0 - exp(-delta * 2.4))
	var want := (flow / 300.0).limit_length(1.0).rotated(-YAW) * LEAD * view / z
	want.y /= sin(PITCH)
	lead = lead.lerp(want.rotated(YAW), 1.0 - exp(-delta * 2.4))


## The camera looks at `at`, z times the size, u of the way from straight down to the drive's slant. The slant is
## drawn by the shaders (depth.gd SEEN). The camera node itself is zoomed out to take in all the ground that is seen
## through it (what is outside the node's view isn't drawn), and the shaders draw it as much bigger.
func _aim(at: Vector2, z: float, u: float, sway := 0.0, pitch := PITCH, lens := LENS) -> void:
	var p := lerpf(PI * 0.5, pitch, u)
	cam_rot = YAW + sway
	car_tall = 1.0 / sin(p)  # (the car's pictures are already drawn at the slant)
	depth.eye_d = lens * view.y / z
	depth.turn = Vector2(cos(cam_rot), sin(cam_rot))
	depth.pitch = Vector2(cos(p), sin(p))
	var half := view * 0.5 / z
	var far := Vector2.ZERO
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:  # the ground at the screen's corners
		var s: Vector2 = c * half
		var y: float = s.y / (sin(p) + s.y * cos(p) / depth.eye_d)
		var g0 := Vector2(s.x * (1.0 - y * cos(p) / depth.eye_d), y).rotated(cam_rot)
		far = far.max(g0.abs())
	depth.spread = Vector2.ONE.max(far / half * lerpf(1.0, 1.06, u))
	cam.zoom = Vector2.ONE * z / depth.spread
	cam.position = at
	cam_goal_pos = at


## Where a point of the world shows on the screen.
func _on_screen(p: Vector2) -> Vector2:
	return (depth.seen(p, _ground(p)) - cam.get_screen_center_position()) * cam.zoom + view * 0.5


## Where on the ground a point of the screen is.
func _on_ground(p: Vector2) -> Vector2:
	var s := (p - view * 0.5) / (cam.zoom.x * depth.spread.x)
	var y: float = s.y / (depth.pitch.y + s.y * depth.pitch.x / depth.eye_d)
	return cam.get_screen_center_position() + Vector2(s.x * (1.0 - y * depth.pitch.x / depth.eye_d), y).rotated(cam_rot)


# ---------------------------------------------------------------- drawing

## Dashes down the middle of a dashed-style stretch.
func _draw_road(n: Node2D, pts: PackedVector2Array, ls: PackedFloat32Array) -> void:
	var m := pts.size()
	for i in range(0, m - 3, 6):
		if int(ls[i] / 48.0) % 2 == 0:
			n.draw_line(pts[i], pts[i + 3], Color(0.25, 0.25, 0.28, 0.4), 2.2, true)


## Marks are kept as triangles, in the order they lie on each other: the skids, then each part of the rips (its
## shadow, edge and hole, the wood's grain, its flaps, their creases). Each part is [points, colours].
func _mark_parts() -> Array:
	var out: Array = []
	for k in 5:
		out.append([PackedVector2Array(), PackedColorArray()])
	return out


## All of them in one draw call. (Drawn as lines, every mark was a call of its own: hundreds in a long drift.)
func _draw_parts(n: Node2D, parts: Array) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for p: Array in parts:
		pts.append_array(p[0])
		cols.append_array(p[1])
	_tris(n, pts, cols)


## A line along the points as triangles, added to a part.
func _line_tris(pts: PackedVector2Array, col: Color, wide: float, part: Array) -> void:
	var m := pts.size()
	if m < 2:
		return
	var v := PackedVector2Array()
	v.resize((m - 1) * 6)
	var l0 := Vector2.ZERO
	var r0 := Vector2.ZERO
	for i in m:
		var side := (pts[mini(m - 1, i + 1)] - pts[maxi(0, i - 1)]).normalized().orthogonal() * wide * 0.5
		var l1 := pts[i] + side
		var r1 := pts[i] - side
		if i > 0:
			var o := (i - 1) * 6
			v[o] = l0
			v[o + 1] = l1
			v[o + 2] = r1
			v[o + 3] = l0
			v[o + 4] = r1
			v[o + 5] = r0
		l0 = l1
		r0 = r1
	var c := PackedColorArray()
	c.resize(v.size())
	c.fill(col)
	_add_tris(part, v, c)


## More triangles for a part. (Put back into it: what comes out of an array may be a copy.)
func _add_tris(part: Array, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	var v: PackedVector2Array = part[0]
	var c: PackedColorArray = part[1]
	v.append_array(pts)
	c.append_array(cols)
	part[0] = v
	part[1] = c


func _skid_tris(sk: Dictionary, parts: Array) -> void:
	var col: Color = sk.get("col", Color(0.2, 0.2, 0.22, 0.45))
	_line_tris(sk["pts"], Color(col, col.a * float(sk["a"]) * FxLight.marks()), float(sk.get("w", 5.0)), parts[0])  # (lighter tyre marks, not the rips: fx_light.gd)


func _draw_live(n: Node2D) -> void:
	var parts := _mark_parts()
	for k in 4:
		if LIVE_KEPT and live_skid[k] != null:
			_skid_live(live_skid[k], skid_tip[k], parts[0])
		elif live_skid[k] != null:  # drawn on to the tyre itself, so the end doesn't jump as points are added
			var tip: Dictionary = (live_skid[k] as Dictionary).duplicate()
			var pts: PackedVector2Array = (tip["pts"] as PackedVector2Array).duplicate()
			if pts[pts.size() - 1].distance_to(skid_tip[k]) > 0.5:
				pts.append(skid_tip[k])
			tip["pts"] = pts
			if pts.size() >= 2:
				_skid_tris(tip, parts)
	for k in 2:
		if live_tear[k] != null:
			_tear_live(live_tear[k], parts)
	_draw_parts(n, parts)


## Speed switch (docs/perf-60fps-plan.md): of a mark or a rip that is still being laid, only what is new is worked out; the triangles
## behind it are kept as they are. False: all of it anew every frame.
const LIVE_KEPT := true


## As _skid_tris of the points and then the tyre itself: every triangle but the last two pieces' is kept (sk "kv", up to point "kn").
func _skid_live(sk: Dictionary, tyre: Vector2, part: Array) -> void:
	var pts: PackedVector2Array = sk["pts"]
	var m := pts.size()
	var on := pts[m - 1].distance_to(tyre) > 0.5
	if m < 2 and not on:
		return
	var half := float(sk.get("w", 5.0)) * 0.5
	var kept: PackedVector2Array = sk.get("kv", PackedVector2Array())
	var have: int = sk.get("kn", 0)
	sk["kv"] = null  # (let go of, so that adding to it isn't a copy)
	while have < m - 2:  # (from here to the next point: neither moves any more)
		_piece(kept, pts[have], (pts[have + 1] - pts[maxi(0, have - 1)]).normalized().orthogonal() * half,
			pts[have + 1], (pts[have + 2] - pts[have]).normalized().orthogonal() * half)
		have += 1
	sk["kv"] = kept
	sk["kn"] = have
	var v: PackedVector2Array = part[0]
	var c: PackedColorArray = part[1]
	part[0] = null
	part[1] = null
	v.append_array(kept)
	var end := tyre if on else pts[m - 1]
	var s1 := Vector2.ZERO
	if m > 1:
		s1 = (end - pts[m - 2]).normalized().orthogonal() * half
		_piece(v, pts[m - 2], (pts[m - 1] - pts[maxi(0, m - 3)]).normalized().orthogonal() * half, pts[m - 1], s1)
	else:
		s1 = (end - pts[0]).normalized().orthogonal() * half
	if on:
		_piece(v, pts[m - 1], s1, end, (end - pts[m - 1]).normalized().orthogonal() * half)
	var col: Color = sk.get("col", Color(0.2, 0.2, 0.22, 0.45))
	var one := PackedColorArray()
	one.resize(v.size() - c.size())
	one.fill(Color(col, col.a * float(sk["a"]) * FxLight.marks()))
	c.append_array(one)
	part[0] = v
	part[1] = c


static func _piece(v: PackedVector2Array, a: Vector2, s0: Vector2, b: Vector2, s1: Vector2) -> void:
	v.append(a + s0)
	v.append(b + s1)
	v.append(b - s1)
	v.append(a + s0)
	v.append(b - s1)
	v.append(a - s0)


## As _tear_tris of a rip whose end is still going on: kept are its three layers up to the last point but one, and its flaps.
func _tear_live(t: Dictionary, parts: Array) -> void:
	var pts: PackedVector2Array = t["pts"]
	var m := pts.size()
	if not LIVE_KEPT:
		_tear_tris(t, parts)
		return
	if m < 2:
		return
	var ww: PackedFloat32Array = t["w"]
	var sd := float(t["seed"])
	if not t.has("kept"):  # [shadow, white edge, hole, flaps, creases, points done, the last edge kept, flaps looked for up to]
		t["kept"] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), [PackedVector2Array(), PackedColorArray()], [PackedVector2Array(), PackedColorArray()], 0, [], 2]
	var kept: Array = t["kept"]
	var taper: bool = not t.get("joined", false)
	var done: int = kept[5]
	var was: Array = kept[6]
	var new_: Array = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	var last_: Array = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for i in range(done, m):
		var nrm := (pts[mini(m - 1, i + 1)] - pts[maxi(0, i - 1)]).normalized().orthogonal()
		var now := _torn_edge(pts[i], nrm, ww[i] * (0.4 if i == 0 and taper else 1.0), i, sd)
		if i > 0:
			_torn_piece(new_ if i <= m - 2 else last_, was, now)
		if i <= m - 2:
			kept[5] = i + 1
			kept[6] = now
		was = now
	var tp := PackedVector2Array()
	var tc := PackedColorArray()
	for k in 3:
		var of_it: PackedVector2Array = kept[k]
		kept[k] = null  # (let go of, so that adding to it isn't a copy)
		of_it.append_array(new_[k])
		kept[k] = of_it
		tp.append_array(of_it)
		tp.append_array(last_[k])
		var one := PackedColorArray()
		one.resize(tp.size() - tc.size())
		one.fill([Color(0, 0, 0, 0.14), Color(0.995, 0.99, 0.975), Color(0.45, 0.3, 0.18)][k])
		tc.append_array(one)
	_line_tris(pts, Color(0.32, 0.2, 0.11, 0.55), maxf(1.0, ww[m / 2] * 0.22), parts[2])  # wood grain (as wide as the rip is in its middle: all of it changes)
	_add_tris(parts[1], tp, tc)
	var i: int = kept[7]
	while i < m - 1:
		_flap(pts, ww, i, sd, kept[3], kept[4])
		i += 4
	kept[7] = i
	_add_tris(parts[3], kept[3][0], kept[3][1])
	_add_tris(parts[4], kept[4][0], kept[4][1])


## [outer left, outer right, hole left, hole right] at one place of a rip.
static func _torn_edge(p: Vector2, nrm: Vector2, w: float, i: int, sd: float) -> Array:
	var j1 := sin(i * 2.7 + sd) * 1.5 + sin(i * 7.1 + sd * 2.0) * 1.0  # torn paper is ragged
	var j2 := sin(i * 3.3 + sd * 1.3) * 1.5 + sin(i * 6.4 + sd) * 1.0
	return [p + nrm * (w * 0.5 + j1 + 2.2 + absf(sin(i * 5.0 + sd)) * 1.6), p - nrm * (w * 0.5 + j2 + 2.2 + absf(sin(i * 4.3 + sd)) * 1.6),
		p + nrm * (w * 0.5 + j1), p - nrm * (w * 0.5 + j2)]


static func _torn_piece(into: Array, a: Array, b: Array) -> void:
	var sh := Vector2(1.5, 2.0)
	var l0: Vector2 = a[0]
	var r0: Vector2 = a[1]
	var l1: Vector2 = b[0]
	var r1: Vector2 = b[1]
	into[0].append_array([l0 + sh, l1 + sh, r1 + sh, l0 + sh, r1 + sh, r0 + sh])
	into[1].append_array([l0, l1, r1, l0, r1, r0])
	into[2].append_array([a[2], b[2], b[3], a[2], b[3], a[3]])


## A curled flap of paper along a rip, and its crease.
func _flap(pts: PackedVector2Array, ww: PackedFloat32Array, i: int, sd: float, flaps: Array, creases: Array) -> void:
	var along := (pts[i + 1] - pts[i - 1]).normalized()
	var nrm := along.orthogonal() * (1.0 if int(i / 4) % 2 == 0 else -1.0)
	var base := pts[i] + nrm * ww[i] * 0.5
	var tip := base + nrm * (3.0 + absf(sin(i + sd)) * 4.0) + along * 3.0
	var col := Color(0.97, 0.96, 0.93)
	_add_tris(flaps, PackedVector2Array([base - along * 3.5, tip, base + along * 3.5]), PackedColorArray([col, col, col]))
	_line_tris(PackedVector2Array([base, tip]), Color(0, 0, 0, 0.1), 1.0, creases)


## A rip: a soft shadow where the torn edge lifts, the white fibrous core of the paper, the wooden desk
## through the hole, and little curled flaps along it.
func _tear_tris(t: Dictionary, parts: Array) -> void:
	var pts: PackedVector2Array = t["pts"]
	var ww: PackedFloat32Array = t["w"]
	var m := pts.size()
	if m < 2:
		return
	var sd := float(t["seed"])
	var taper_start: bool = not t.get("joined", false)
	var taper_end: bool = t.get("end", false)
	var outer_l := PackedVector2Array()
	var outer_r := PackedVector2Array()
	var hole_l := PackedVector2Array()
	var hole_r := PackedVector2Array()
	for i in m:
		var a := pts[maxi(0, i - 1)]
		var b := pts[mini(m - 1, i + 1)]
		var nrm := (b - a).normalized().orthogonal()
		var w := ww[i]
		if (i == 0 and taper_start) or (i == m - 1 and taper_end):
			w *= 0.4
		var j1 := sin(i * 2.7 + sd) * 1.5 + sin(i * 7.1 + sd * 2.0) * 1.0  # torn paper is ragged
		var j2 := sin(i * 3.3 + sd * 1.3) * 1.5 + sin(i * 6.4 + sd) * 1.0
		hole_l.append(pts[i] + nrm * (w * 0.5 + j1))
		hole_r.append(pts[i] - nrm * (w * 0.5 + j2))
		outer_l.append(pts[i] + nrm * (w * 0.5 + j1 + 2.2 + absf(sin(i * 5.0 + sd)) * 1.6))
		outer_r.append(pts[i] - nrm * (w * 0.5 + j2 + 2.2 + absf(sin(i * 4.3 + sd)) * 1.6))
	# One batch of triangles for the whole rip (shadow, torn white edge, the desk through the hole): drawn as
	# separate pieces it cost the phone hundreds of draw calls on a drifty run.
	var sh := Vector2(1.5, 2.0)
	var tp := PackedVector2Array()
	var tc := PackedColorArray()
	tp.resize((m - 1) * 18)
	var at := 0
	var layers := [[outer_l, outer_r, sh, Color(0, 0, 0, 0.14)], [outer_l, outer_r, Vector2.ZERO, Color(0.995, 0.99, 0.975)], [hole_l, hole_r, Vector2.ZERO, Color(0.45, 0.3, 0.18)]]
	for ly in layers:
		var L: PackedVector2Array = ly[0]
		var R: PackedVector2Array = ly[1]
		var o: Vector2 = ly[2]
		for i in m - 1:
			tp[at] = L[i] + o
			tp[at + 1] = L[i + 1] + o
			tp[at + 2] = R[i + 1] + o
			tp[at + 3] = tp[at]
			tp[at + 4] = tp[at + 2]
			tp[at + 5] = R[i] + o
			at += 6
		var one := PackedColorArray()
		one.resize((m - 1) * 6)
		one.fill(ly[3])
		tc.append_array(one)
	_line_tris(pts, Color(0.32, 0.2, 0.11, 0.55), maxf(1.0, ww[m / 2] * 0.22), parts[2])  # wood grain
	_add_tris(parts[1], tp, tc)
	var fp := PackedVector2Array()
	var fc := PackedColorArray()
	for i in range(2, m - 1, 4):  # curled flaps of paper along the rip
		var a := pts[i - 1]
		var b := pts[i + 1]
		var along := (b - a).normalized()
		var nrm := along.orthogonal() * (1.0 if int(i / 4) % 2 == 0 else -1.0)
		var base := pts[i] + nrm * ww[i] * 0.5
		var tip := base + nrm * (3.0 + absf(sin(i + sd)) * 4.0) + along * 3.0
		fp.append_array([base - along * 3.5, tip, base + along * 3.5])
		for k in 3:
			fc.append(Color(0.97, 0.96, 0.93))
		_line_tris(PackedVector2Array([base, tip]), Color(0, 0, 0, 0.1), 1.0, parts[4])
	_add_tris(parts[3], fp, fc)


## Plain triangles (3 points each) in one draw call.
func _tris(n: Node2D, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	if pts.size() < 3:
		return
	var had := tri_idx.size()
	if had < pts.size():  # (0, 1, 2...: kept, and only ever made longer)
		tri_idx.resize(pts.size() * 2)
		for k in range(had, tri_idx.size()):
			tri_idx[k] = k
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), tri_idx.slice(0, pts.size()), pts, cols)


## How wide the solid part of the first picture on a car sheet is (faint edge pixels don't count). It faces
## right, so that width is the car's length.
func _painted_width(img: Image, px: int) -> float:
	if img.is_compressed():
		img.decompress()
	var lo := px
	var hi := -1
	for y in range(0, px, 2):
		for x in px:
			if img.get_pixel(x, y).a > 0.5:
				lo = mini(lo, x)
				hi = maxi(hi, x)
	return float(hi - lo + 1)


## Two triangles, drawn without triangulating (a thin or twisted quad would refuse to draw).
func _quad(n: Node2D, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	var cols := PackedColorArray([col])
	n.draw_primitive(PackedVector2Array([a, b, c]), cols, PackedVector2Array())
	n.draw_primitive(PackedVector2Array([a, c, d]), cols, PackedVector2Array())


## Off the ground, the car shows that much further up the screen.
func _lift_car(up: float) -> void:
	car_off = Vector2(0.0, -up * depth.pitch.x / depth.pitch.y).rotated(cam_rot)


func _draw_top(n: Node2D) -> void:
	if not flakes.is_empty():  # (all in one draw)
		var fp := PackedVector2Array()
		var fc := PackedColorArray()
		for f in flakes:
			var s := float(f["s"])
			var u := Vector2.from_angle(float(f["a"])) * s
			var w := u.orthogonal() * -1.0
			var at: Vector2 = f["p"]
			var a := at - u - w * 0.6
			var c := at + u * 0.4 + w
			fp.append_array([a, at + u - w * 0.3, c, a, c, at - u * 0.8 + w * 0.5])
			var col := Color(0.98, 0.97, 0.94, 1.0 - (clock - float(f["t"])) / 0.9)
			fc.append_array([col, col, col, col, col, col])
		_tris(n, fp, fc)
	# The car: its shadow on the paper, then the car itself.
	# The nearest of the 64 baked angles, turned the last few degrees so the car rotates smoothly instead of
	# stepping from picture to picture.
	var rel := heading - cam_rot  # the picture is picked as the camera sees the car
	var i := int(roundf(fposmod(rel, TAU) / TAU * 64.0)) % 64
	var rest := wrapf(rel - TAU * i / 64.0, -PI, PI) + cam_rot
	var src := Rect2((i % 8) * car_px, (i / 8) * car_px, car_px, car_px)
	var up := clampf(car_z - _ground(pos), 0.0, 30.0) if airborne else 0.0  # off the ground over a crest (never more than a hop)
	_lift_car(up)
	var sz := Vector2.ONE * car_px * car_scale * (1.0 - 0.07 * _jolt()) * depth.scale_for(up * 3.0)
	n.draw_set_transform(pos + (Vector2.ZERO if airborne else car_off) + Vector2(-6, 8).rotated(cam_rot) + Vector2(0.55, 0.8) * up * 2.5, rest, Vector2(1.0, car_tall))
	n.draw_texture_rect_region(car_tex, Rect2(-sz * 0.5, sz), src, Color(0.1, 0.08, 0.05, 0.28 / (1.0 + up * 0.05) * car_fade))
	if car_siren:
		n.draw_set_transform(pos + car_off, cam_rot, Vector2(1.0, car_tall))
		Siren.road(n, clock, rel, hd["CAR_LEN"], SHEET_TILT_COS, car_fade)
	n.draw_set_transform(pos + car_off, rest, Vector2(1.0, car_tall))
	n.draw_texture_rect_region(car_tex, Rect2(-sz * 0.5, sz), src, Color(1, 1, 1, car_fade))
	if car_siren:
		n.draw_set_transform(pos + car_off, cam_rot, Vector2(1.0, car_tall))
		Siren.lamps(n, clock, rel, hd["CAR_LEN"] * sz.x / (car_px * car_scale), SHEET_TILT_COS, car_fade)
	n.draw_set_transform(Vector2.ZERO)
	for w in words:  # the little tags over the car (×2, clip): upright on screen whichever way the camera has turned
		var age := clock - float(w["t"])
		var a := minf(1.0, age * 8.0) * (1.0 - smoothstep(1.0, 1.5, age))
		n.draw_set_transform(w["p"] + Vector2(0, -20.0 * age).rotated(cam_rot), cam_rot, Vector2(0.62, 0.62 * car_tall) * Lino.pop(age, 0.15, 0.3))
		Lino.word(n, w["text"], Vector2(0, 112), w["col"], 42.0, a)
	n.draw_set_transform(Vector2.ZERO)


func _draw_hud(n: Node2D) -> void:
	if state in ["home", "intro"]:
		return
	if _just_drive():
		_draw_lesson(n)
		steer_hint.draw(n)
		return
	if hud_best < 0:
		hud_best = int(_load().get_value("best", "score", 0))
	var t0 := _top()
	var live := Vector2(view.x * 0.5, t0 + 166.0)  # the chain being driven: top centre, where a glance reaches
	# stamps that have flown up are counted into the total
	var keep: Array = []
	var counted_in := 0
	for st in stamps:
		if clock - float(st["t"]) >= STAMP_HOLD + 0.45:
			counted_in += int(st["pts"])
		else:
			keep.append(st)
	stamps = keep
	var total := int(score - _stamped(stamps))
	if counted_in > 0:
		merged_from = total - counted_in
		merged_t = clock
		total_t = clock
		if state == "play":
			_play("coin", -4.0, 1.15)  # counted in
	if hud_style == "lap":
		_draw_lesson(n)
		return
	# the total, top left: its row of cuts runs towards your best; past it the block turns gold
	var past := hud_best > 0 and total >= hud_best
	var tr := Rect2(24, t0 + 24, 204, 122 if hud_best > 0 else 84)
	if past and best_flip < 0.0 and RaceFx.ON and state == "play":
		best_flip = clock
		total_t = clock
		Sfx.ui("ui/best", -6.0)
	if best_flip >= 0.0:
		RaceFx.best_chips(n, clock - best_flip, tr)
	var k := Lino.pop(clock - total_t, 0.22, 0.12)
	n.draw_set_transform(tr.position + Vector2(0, 0) + tr.size * (1.0 - k) * 0.5, 0.0, Vector2(k, k))
	tr.position = Vector2.ZERO
	Lino.block(n, tr, Lino.GOLD if past else Lino.INK, 2)
	var tc := Lino.INK if past else Lino.PAPER
	var ts := Lino.thousands(total)
	Lino.text(n, ts, Vector2(18, 55), Lino.fit(ts, 54, 172), tc)
	if hud_best > 0:
		Lino.cuts(n, 18, 68, 168, 12, 10, 10.0 * clampf(float(total) / hud_best, 0.0, 1.0), tc, Color("b98a1c") if past else Lino.DIM)
		if past:
			Lino.text(n, "new best", Vector2(19, 109), 25, tc)
		else:
			Lino.cap(n, "best " + Lino.thousands(hud_best), Vector2(19, 108), 23, Lino.PALE)
	n.draw_set_transform(Vector2.ZERO)
	# the chain being driven, top centre: its points, the combo, and the combo's row of cuts
	if chain_on and chain_pts >= 1.0:
		var flying := 0
		var still: Array = []
		for fl in flights:
			if clock - float(fl["t"]) < FLIGHT:
				flying += int(fl["pts"])
				still.append(fl)
			else:
				live_t = clock  # landed: the chain number pops
		flights = still
		var txt := "+" + Lino.thousands(int(chain_pts - flying))
		var most := DriftPoints.TOP if DriftPoints.SCORE_V2 else 9
		var mx := mult >= most
		var q := "MAX" if mx else "×%d" % mult
		var w := maxf(292.0, Lino.width(txt, 100) + Lino.width(q, 52) + 70.0)
		var kk := Lino.pop(clock - live_t, 0.2, 0.1)
		n.draw_set_transform(live + Vector2(0, 74) * (1.0 - kk), 0.0, Vector2(kk, kk))
		var f := 1.0 if mx else clampf(side_pts / SWITCH_PTS, 0.0, 1.0)
		Lino.block(n, Rect2(-w / 2, 0, w, 148), Lino.RED if mx else Lino.INK, 3)
		Lino.text(n, txt, Vector2(-w / 2 + 22, 92), 100)
		var mk := Lino.pop(clock - mult_t, 0.25, 0.35)
		n.draw_set_transform(live + Vector2(0, 74) * (1.0 - kk) + Vector2(w / 2 - 22, 92 - 18) * kk, 0.0, Vector2(kk * mk, kk * mk))
		Lino.text(n, q, Vector2(0, 18), 52, Lino.PAPER if mx else (Color("ff8a6e") if f >= 1.0 else Lino.PAPER), 1)
		n.draw_set_transform(live + Vector2(0, 74) * (1.0 - kk), 0.0, Vector2(kk, kk))
		Lino.cuts(n, -w / 2 + 22, 108, w - 44, 24, most, float(most) if mx else mult + f * 0.98, Lino.PAPER, Lino.DEEP_RED if mx else Lino.DIM)
		var g := clampf(chain_grace / (SWAP_GRACE if swap_wait else CHAIN_GRACE), 0.0, 1.0)  # the time left to keep the chain
		n.draw_line(Vector2(-w / 2 + 22, 140), Vector2(-w / 2 + 22 + (w - 44) * g, 140), Color(Lino.PAPER, 0.55), 3.0)
		n.draw_set_transform(Vector2.ZERO)
		for fl in flights:  # clip points arcing up from the cone or box to the chain
			var u := clampf((clock - float(fl["t"])) / FLIGHT, 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			var from: Vector2 = fl["from"]
			var to := live + Vector2(0, 40)
			var mid := from.lerp(to, 0.5) + Vector2((to.x - from.x) * 0.15 + 60.0, -40.0)
			var at := from.lerp(mid, e).lerp(mid.lerp(to, e), e)
			Lino.text_edged(n, "+%d" % int(fl["pts"]), at, lerpf(44.0, 30.0, e), Lino.GOLD, Lino.INK, 8, 0)
	_draw_lesson(n)
	# the banked drift: slammed down where the chain was, then flown up into the total
	for i in stamps.size():
		var st: Dictionary = stamps[i]
		var sa := clock - float(st["t"])
		var fly := smoothstep(STAMP_HOLD, STAMP_HOLD + 0.45, sa)
		var p := int(st["pts"])
		var big := p >= 1000
		var bt := "+" + Lino.thousands(p)
		var z := 164.0 if big else 104.0
		var bw := Lino.width(bt, z) + (84.0 if big else 64.0)
		var bh := 250.0 if big else 138.0
		var home := Vector2(view.x * 0.5 + i * 22.0, t0 + (262.0 if big else 236.0) + i * 12.0)
		var at := home.lerp(Vector2(150, t0 + 85), fly)
		var sk := (0.78 if big else 0.92) * Lino.pop(sa, 0.14, 0.4) * lerpf(1.0, 0.25, fly)
		var a := 1.0 - smoothstep(0.7, 1.0, fly)
		n.draw_set_transform(at, 0.0, Vector2(sk, sk))
		if big:
			Lino.block(n, Rect2(-bw / 2 + 12, -bh / 2 + 14, bw, bh), Color(Lino.INK, a), 6)
		Lino.block(n, Rect2(-bw / 2, -bh / 2, bw, bh), Color(Lino.RED if big else Lino.INK, a), 5)
		Lino.text(n, bt, Vector2(0, 28.0 if big else 36.0), z, Color(Lino.PAPER, a), 0)
		if big:
			Lino.text(n, "×%d" % int(st.get("combo", 1)), Vector2(0, 94), 56, Color(Lino.PAPER, a), 0)
		n.draw_set_transform(Vector2.ZERO)
	if best_flip >= 0.0:  # (over the drift being driven: it lands where that is)
		RaceFx.best_tag(n, clock - best_flip, t0)


## The lesson at the bottom: a block with a small picture and a few words (redesign; inks.LESSON_ON_SCREEN).
func _draw_lesson(n: Node2D) -> void:
	if inks == null or inks.guide.is_empty() or not inks.LESSON_ON_SCREEN or inks.guide_a <= 0.01:
		return
	var kind := String(inks.guide.get("kind", ""))
	var t := String(inks.LESSON.get(kind, ""))
	if t == "":
		return
	var a: float = inks.guide_a
	if a > 0.5:
		inks.taught[kind] = true  # (seen: not said again)
	var w := Lino.width(t, 40) + 170.0
	var y := view.y - 270.0 - _low_safe() - hud_foot
	var x := view.x * 0.5 - w * 0.5
	Lino.block(n, Rect2(x, y, w, 104), Color(Lino.INK, a), 8)
	var c := Vector2(x + 68, y + 52)
	if kind in ["red", "over"]:
		n.draw_polyline(PackedVector2Array([c + Vector2(-26, 30), c + Vector2(-23, 0), c + Vector2(-30, -32)]), Color(Lino.PAPER, a), 4.0, true)
		n.draw_polyline(PackedVector2Array([c + Vector2(14, 32), c + Vector2(19, 0), c + Vector2(10, -32)]), Color(Lino.SOFT_RED, a), 9.0, true)
	else:
		n.draw_colored_polygon(PackedVector2Array([c + Vector2(22, 26), c + Vector2(10, -22), c + Vector2(4, -22), c + Vector2(-8, 26)]), Color(Lino.GOLD, a))
		n.draw_rect(Rect2(c + Vector2(-14, 22), Vector2(42, 8)), Color(Lino.GOLD, a))
	n.draw_set_transform(c + Vector2(-8 if kind in ["red", "over"] else -24, 2), deg_to_rad(10 if kind in ["red", "over"] else -12))
	Lino.icon(n, "car", Vector2.ZERO, 0.95, Color(Lino.PAPER, a))
	n.draw_set_transform(Vector2.ZERO)
	Lino.text(n, t, Vector2(x + 126, y + 66), 40, Color(Lino.PAPER, a))


func _low_safe() -> float:
	return Lino.safe_bottom(self)


func _stamped(list: Array) -> float:
	var t := 0.0
	for st in list:
		t += float(st["pts"])
	return t


## A rubber stamp in red ink: a double rough border and the number, the ink a little patchy.
## A rubber stamp pressed by hand: a wobbly double frame with rounded corners, the ink heavier on the side
## pressed hardest and broken where the rubber missed, small caps above and below the number, the number
## struck a touch double, paper specks showing through and a few spatters. Each stamp has its own seed.
func _stamp(n: Node2D, font: Font, st: Dictionary, at: Vector2, k: float, a: float) -> void:
	var sd := int(st.get("seed", 0))
	var big := int(st["pts"]) > 1500
	var text := "+%d" % int(st["pts"])
	var red := Color(0.72, 0.13, 0.12, 0.9 * a)
	var size_px := 58 if big else 50
	var small := 20 if big else 18
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var label := String(st.get("label", "DRIFT"))
	var foot := "x%d COMBO" % int(st.get("combo", 1)) if int(st.get("combo", 1)) > 1 else ""
	w = maxf(w, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + 10.0)
	n.draw_set_transform(at, float(st["rot"]), Vector2(k, k))
	var r := Rect2(-w * 0.5 - 20.0, -size_px * 0.62 - small - 8.0, w + 40.0, size_px * 1.05 + small * (2.0 if foot != "" else 1.0) + 22.0)
	var press := Vector2.from_angle(_h(sd, 1) * TAU)  # the side pressed hardest gets the most ink
	_stamp_frame(n, r, 9.0, 3.6, red, press, sd)
	_stamp_frame(n, r.grow(-6.5), 5.0, 1.6, Color(red, red.a * 0.75), press, sd + 7)
	var ink := func(p: Vector2) -> Color:  # heavier towards the pressed side
		var d := clampf(p.dot(press) / (r.size.x * 0.5), -1.0, 1.0)
		return Color(red, red.a * (0.78 + 0.22 * d))
	# small caps above and below the number
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
	n.draw_string(font, Vector2(-lw * 0.5, r.position.y + small + 7.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, small, ink.call(Vector2(0, r.position.y)))
	if foot != "":
		var fw := font.get_string_size(foot, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		n.draw_string(font, Vector2(-fw * 0.5, r.end.y - 12.0), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, small, ink.call(Vector2(0, r.end.y)))
	# the number: struck slightly double where the stamp rocked
	var tp := Vector2(-w * 0.5 + (w - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x) * 0.5, size_px * 0.28)
	n.draw_string(font, tp + press * 1.6, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(red, red.a * 0.28))
	n.draw_string(font, tp, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, ink.call(-press * 10.0))
	# paper showing through where the rubber didn't take ink, more on the light side
	var paper := Color(0.97, 0.965, 0.95, 0.8 * a)
	for i in 34:  # soft round flecks, a few streaked along the press
		var p := r.position + Vector2(_h(sd, 10 + i) * r.size.x, _h(sd, 50 + i) * r.size.y)
		if p.dot(press) > 0.0 and _h(sd, 90 + i) < 0.6:
			continue
		var sz := 0.6 + _h(sd, 130 + i) * _h(sd, 140 + i) * 2.4
		if _h(sd, 150 + i) < 0.2:
			n.draw_line(p, p + press.orthogonal() * (3.0 + sz * 2.0), paper, sz, true)
		else:
			n.draw_circle(p, sz, paper)
	# a few spatters just outside, on the pressed side
	for i in 5:
		var ang := press.angle() + (_h(sd, 170 + i) - 0.5) * 1.6
		var dist := r.size.x * 0.5 + 6.0 + _h(sd, 180 + i) * 14.0
		var p := Vector2.from_angle(ang) * Vector2(dist, dist * r.size.y / r.size.x)
		n.draw_circle(p, 0.8 + _h(sd, 190 + i) * 1.6, Color(red, red.a * 0.7))
	n.draw_set_transform(Vector2.ZERO)


## A stamp's frame: a rounded rectangle traced in short pieces that wobble a little, thicker and darker
## on the pressed side, with small gaps where the rubber didn't print.
func _stamp_frame(n: Node2D, r: Rect2, rad: float, width: float, col: Color, press: Vector2, sd: int) -> void:
	var pts := PackedVector2Array()
	var c := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	for q in 4:  # each corner's arc, then the straight run to the next one
		for j in 5:
			var ang := PI + q * PI * 0.5 + j * PI * 0.125
			pts.append(c[q] + Vector2.from_angle(ang) * rad)
		var nxt: Vector2 = c[(q + 1) % 4] + Vector2.from_angle(PI + (q + 1) * PI * 0.5) * rad
		var last := pts[pts.size() - 1]
		var steps := int(last.distance_to(nxt) / 9.0)
		for j in range(1, steps):
			pts.append(last.lerp(nxt, float(j) / steps))
	var m := pts.size()
	for i in m:
		var p0 := pts[i] + Vector2(sin(i * 0.9 + sd), cos(i * 0.7 + sd * 0.3)) * 0.9
		var p1 := pts[(i + 1) % m] + Vector2(sin((i + 1) * 0.9 + sd), cos((i + 1) * 0.7 + sd * 0.3)) * 0.9
		if _h(sd, 300 + i) < 0.07:
			continue  # the rubber missed here
		var d := clampf(p0.dot(press) / (r.size.x * 0.5), -1.0, 1.0)
		n.draw_line(p0, p1, Color(col, col.a * (0.7 + 0.3 * d)), width * (0.8 + 0.35 * d), true)


## A steady hash in 0..1 for (seed, i): the same stamp always looks the same.
func _h(sd: int, i: int) -> float:
	var f := sin(float(sd) * 12.9898 + float(i) * 78.233) * 43758.5453
	return f - floorf(f)


## Text that pops when something just happened (`age` seconds ago): swells and settles in 0.35 s, a little
## overshoot, scaled around `pivot_x` along its baseline.
func _text_pulse(n: Node2D, font: Font, s: String, p: Vector2, size: int, col: Color, age: float, pivot_x: float) -> void:
	if age < 0.0 or age > 0.35:
		_text(n, font, s, p, size, col)
		return
	var k := 1.0 + 0.55 * sin(age / 0.35 * PI) * (1.0 - age / 0.35 * 0.5)
	var o := p + Vector2(pivot_x, -size * 0.35)
	n.draw_set_transform(o, 0.0, Vector2(k, k))
	_text(n, font, s, p - o, size, col)
	n.draw_set_transform(Vector2.ZERO)


func _text(n: Node2D, font: Font, s: String, p: Vector2, size: int, col: Color) -> void:
	n.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(1, 1, 1, 0.7))
	n.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


# ---------------------------------------------------------------- pause and summary

## The phone's back button: in a run it pauses (paused, hold to start again); on the start page it closes
## the settings if they are open, else asks before quitting. (The proper screens come with the UI phases.)
func _back() -> void:
	if overlay is PauseNote and is_instance_valid(overlay.settings):  # (the settings sheet over the pause or the end page: back closes it)
		overlay.settings.queue_free()
		return
	match state:
		"play":
			if overlay is PauseNote and overlay.kind != "pause":  # (a race's end page: back goes home, as on the other end pages)
				_home()
			else:
				_pause()
		"crashed", "summary":
			_home()
		"home":
			if overlay != null:  # back again on the question: stay
				_stay()
			elif front != null and front.back():
				pass
			elif start_page.mode == "settings":
				start_page._close()
			elif start_page.mode == "look":
				start_page.garage.close()
			elif start_page.menu.back():
				pass
			else:
				overlay = _panel("QUIT?", ["Do you want to quit?"], [["Quit", func(): get_tree().quit()], ["Stay", _stay]])


func _stay() -> void:
	if overlay:
		overlay.queue_free()
	overlay = null


## Pause (the drawn sign, the back button): slow motion into a frozen pencil sketch of the moment, with
## the pause written beside the car (pause_note.gd). `instant` when the app is being left: straight to frozen.
func _pause(instant := false) -> void:
	if overlay != null or state != "play":
		return
	touches.clear()
	var note := PauseNote.new()
	overlay = note
	ui.add_child(note)
	note.setup(self, instant)
	pause_btn.visible = false


## The pause note has eased time back up: the run carries on.
## The pause sign: two bars in a ring, drawn in pencil (a button, at least 48 dp to tap).
class PauseSign extends Button:
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(84, 84)
		size = Vector2(84, 84)

	func _draw() -> void:
		Lino.pause_button(self, Vector2(size.x - 10, 10))


func pause_done(note: Node) -> void:
	note.queue_free()
	if overlay == note:  # (not when the end of the run has taken its place meanwhile)
		overlay = null
		pause_btn.visible = true


func pause_start_over() -> void:
	again_requested.emit()  # main.gd turns the page to a fresh run


func drive_again() -> void:
	again_requested.emit()


func _resume() -> void:
	get_tree().paused = false
	touches.clear()
	if overlay:
		overlay.queue_free()
	overlay = null


func _home() -> void:
	get_tree().paused = false
	home_requested.emit()


func _panel(title: String, lines: Array, buttons: Array) -> Control:
	var o := Control.new()
	o.process_mode = Node.PROCESS_MODE_ALWAYS
	o.theme = Game.ui_theme
	o.size = view
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.06, 0.6)
	dim.size = view
	o.add_child(dim)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	box.size = view
	o.add_child(box)
	var t := Label.new()
	t.text = title
	t.add_theme_font_override("font", Game.title_font)
	t.add_theme_font_size_override("font_size", 60)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	for l in lines:
		var lb := Label.new()
		lb.text = l
		lb.add_theme_font_size_override("font_size", 28)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(lb)
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(320, 84)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.add_theme_font_size_override("font_size", 30)
		btn.pressed.connect(func():
			Sfx.tap()
			b[1].call())
		box.add_child(btn)
	ui.add_child(o)
	return o


## The Supra left the garage (2026-12) and the Mustang took its place: a Supra you had (driving it, owning it,
## parked) is the Mustang now, so nothing bought is lost.
static func _retired(cfg: ConfigFile) -> void:
	var changed := false
	if String(cfg.get_value("dev", "car", "")) == "supra":
		cfg.set_value("dev", "car", "mustang")
		changed = true
	for key in ["owned", "parked"]:
		var arr: Array = (cfg.get_value("garage", key, []) as Array).duplicate()
		var i := arr.find("supra")
		if i < 0:
			continue
		if arr.has("mustang"):
			arr.remove_at(i)
		else:
			arr[i] = "mustang"
		cfg.set_value("garage", key, arr)
		changed = true
	# (2026-12) a cheaper car became the first car, free (the Polo, now the Datsun), and the Evo one to buy. A save
	# from before (anything in it at all) started with the Evo: it keeps it, and drives it still if it never chose another
	if not cfg.has_section_key("garage", "starter"):
		if not cfg.get_sections().is_empty():
			var owned: Array = (cfg.get_value("garage", "owned", []) as Array).duplicate()
			if not owned.has("evo"):
				owned.append("evo")
			cfg.set_value("garage", "owned", owned)
			if not cfg.has_section_key("dev", "car"):
				cfg.set_value("dev", "car", "evo")
		cfg.set_value("garage", "starter", Vehicles.STARTER)
		changed = true
	# (2026-12) the Polo and the Tiida left the garage: a save driving one drives the first car now, and they're
	# struck off what it owns and where it parks
	if String(cfg.get_value("dev", "car", "")) in ["polo", "tiida"]:
		cfg.set_value("dev", "car", Vehicles.STARTER)
		changed = true
	for key in ["owned", "parked"]:
		var arr: Array = cfg.get_value("garage", key, [])
		var kept: Array = arr.filter(func(x) -> bool: return x != "polo" and x != "tiida")
		if kept.size() != arr.size():
			cfg.set_value("garage", key, kept)
			changed = true
	# (2026-12-19) confetti and car prices left the game: what was saved of it goes, with its dev switch
	for old in [["total", "coins"], ["dev", "own_all"]]:
		if cfg.has_section_key(old[0], old[1]):
			cfg.erase_section_key(old[0], old[1])
			changed = true
	# (one dev switch opens everything now, there were two)
	for old in ["all_cars", "all_maps"]:
		if cfg.has_section_key("dev", old):
			if cfg.get_value("dev", old):
				cfg.set_value("dev", "unlock_all", true)
			cfg.erase_section_key("dev", old)
			changed = true
	# (cars are won in duels now: a save driving one that isn't won drives the first car)
	if not Vehicles.owns(cfg, String(cfg.get_value("dev", "car", Vehicles.STARTER))):
		cfg.set_value("dev", "car", Vehicles.STARTER)
		changed = true
	if changed:
		cfg.save(SAVE)


static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	return cfg


func _save() -> void:
	var cfg := _load()
	cfg.set_value("best", "score", maxi(int(cfg.get_value("best", "score", 0)), int(score)))
	cfg.set_value("best", "combo", maxi(int(cfg.get_value("best", "combo", 0)), best_combo))
	cfg.set_value("best", "dist", maxi(int(cfg.get_value("best", "dist", 0)), int(dist)))
	cfg.save(SAVE)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	get_tree().paused = false
	Engine.time_scale = 1.0  # never leave the game slowed or muffled (a pause may be mid-way)
	AudioServer.playback_speed_scale = 1.0
	if scrib:
		scrib.save_seen()  # remember the notes seen, however the run ended
		inks.save()
	get_viewport().canvas_cull_mask = 0xFFFFFFFF  # a 3D camera hid the flat world; the title screen needs it back
