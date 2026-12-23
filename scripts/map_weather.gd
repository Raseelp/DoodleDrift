extends "res://scripts/rush_sky.gd"
## The time of day and the weather of each way to play (docs/weather.md): the drift trial by day (nothing of this runs), the duel
## at night, the elimination from the evening through the first rain into a night of rain and thunder (snow in the winter
## village, never rain), and just drive through day and night, over and over. Shown by night.gd, as in the checkpoint rush.
## Everything here can be switched off on its own.

const ON := {
	"duel": true,  # night in the duel
	"knockout": true,  # evening, rain and storm in the elimination
	"drive": true,  # day and night in just drive
	"signs": true,  # the city's coloured windows, signs, screens and billboards
	"slippery": true,  # a wet road slides more, for you and for the rivals
	"thunder": true,
}
const DAY := 10.0 * 60.0  # s of driving that one whole round takes in just drive: day, evening, night and morning again
const AT_NIGHT := 4.3  # the hour of a duel (night.gd HOURS)
## The elimination, by laps driven: [laps, the hour, how hard it rains]. Between two it goes over smoothly.
const STORM := [[0.0, 2.45, 0.0], [0.8, 2.72, 0.0], [1.05, 2.86, 0.0], [1.45, 3.12, 0.6], [2.0, 3.55, 0.75], [2.4, 4.15, 1.0], [3.0, 4.3, 1.0]]
const THUNDERS := 1.9  # laps driven when the thunder may begin
const HASTE := 0.06  # hours, and rain, a second at most: never a jump, whatever the driving does

var kind := ""  # duel, knockout, drive
var snows := false  # what falls is snow: it changes the look, not the road
var grips := false  # the road gets wet, and slides


## What a way to play has: "" for a dry day.
static func of(way: String) -> String:
	return way if ON.get(way, false) else ""


## Before the map's houses are made: they take their lamps and signs from here on.
func begin(game: Node, way: String, snow := false) -> void:
	g = game
	kind = way
	snows = snow
	grips = kind == "knockout" and not snows and ON["slippery"]
	r.randomize()
	var night := Night.new()
	night.town = ON["signs"]
	if kind == "drive":
		night.mine = String(g._load().get_value("dev", "car", Night.Vehicles.STARTER))
		if not Night.Vehicles.SPECS.has(night.mine):
			night.mine = Night.Vehicles.STARTER
	night.always = true
	night.snows = snows
	g.night = night
	g.add_child(night)
	night.setup(g)
	if kind == "knockout" and not snows and ON["thunder"]:
		speaker = AudioStreamPlayer.new()
		speaker.max_polyphony = 3
		g.add_child(speaker)
	again()


## Everyone on the grid (again): as it was at the start.
func again() -> void:
	var night: Night = g.night
	night.hour = 0.0
	night.rain = 0.0
	night.wet = 0.0
	night.flash = 0.0
	if kind == "duel":
		night.hour = AT_NIGHT
	elif kind == "knockout":
		night.hour = STORM[0][1]
	storm = false
	next = 4.0
	lit = -9.0
	rolls.clear()
	if grips:
		_grip()


## [the hour, the rain] after so many laps.
static func storm_at(laps: float) -> Array:
	for k in STORM.size() - 1:
		if laps <= STORM[k + 1][0]:
			var u := smoothstep(0.0, 1.0, (laps - STORM[k][0]) / (STORM[k + 1][0] - STORM[k][0]))
			return [lerpf(STORM[k][1], STORM[k + 1][1], u), lerpf(STORM[k][2], STORM[k + 1][2], u)]
	return [STORM[-1][1], STORM[-1][2]]


func step(delta: float) -> void:
	var night: Night = g.night
	if kind == "drive":
		if g.state == "play":
			night.hour = fposmod(night.hour + delta * Night.ROUND / DAY, Night.ROUND)
		return
	night.cars.clear()
	for one: RefCounted in g.race.rivals if g.race != null else []:
		if one.rival.visible:
			night.cars.append([one.rival.at.pos, one.rival.at.heading, one.id])
	if kind != "knockout" or g.race == null:
		return
	var laps := clampf(g.race.you.far / g.race._round(), 0.0, 3.0)
	if g.race.phase == "race":
		var want := storm_at(laps)
		night.hour = maxf(night.hour, move_toward(night.hour, want[0], delta * HASTE))  # (the day never runs back)
		night.rain = maxf(night.rain, move_toward(night.rain, want[1], delta * HASTE))
	if speaker != null:
		storm = laps > THUNDERS and night.rain > 0.5
		_thunder(delta)
	if grips:
		_grip()


## Your car on the road as wet as it is now.
func _grip() -> void:
	if g.night.wet <= 0.0 and dry.is_empty():
		return
	if dry.is_empty():
		dry = (g.hd as Dictionary).duplicate(true)
		g.hd = dry.duplicate(true)
	slip(g.hd, dry)
