extends Node
## Drives the real game by the left and right hold alone, with a person's late and unsteady hands, and says what it scored.
## For setting the numbers in drift_points.gd (docs/scoring.md). Needs a save folder of its own (APPDATA), as it writes a save.
##   MAP=city WHO=ordinary CAR=datsun SEED=1 SECS=300 godot --headless --fixed-fps 60 --audio-driver Dummy --path . res://tools/score_bot.tscn
## MAP: city, airport, mall, winter; city_duel, city_knockout ...; free, rush. NOLIM=1: no time limit.

const MAPS := {"city": "city_map", "mall": "mall_map", "airport": "air_map", "winter": "winter_map", "free": "drift", "rush": "rush"}
## How late it sees (s), how unsteady its eye is (rad), how much it likes to slide, and for how much of each second pair it
## swings from side to side whatever the road does (s to a side; 0: never) and how much it wants to.
const WHO := {
	"slow": [0.33, 0.12, 0.0, 0.0, 0.0],
	"ordinary": [0.22, 0.06, 0.2, 0.0, 0.0],
	"good": [0.15, 0.03, 0.3, 0.0, 0.0],
	"sharp": [0.12, 0.02, 0.8, 0.0, 0.0],
	"keen": [0.12, 0.02, 0.5, 0.0, 0.0],
	"no_drift": [0.15, 0.03, -0.6, 0.0, 0.0],
	"wiggle_bit": [0.15, 0.03, 0.3, 0.7, 1.0],
	"wiggle": [0.15, 0.03, 0.3, 0.7, 3.0],
}
var map := OS.get_environment("MAP")
var who := OS.get_environment("WHO")
var car := OS.get_environment("CAR")
var secs := float(OS.get_environment("SECS"))
var c: Node
var open_ := false  # the open road: no lap
var rng := RandomNumberGenerator.new()
var wob := 0.0
var n := 0
var played := 0.0
var going := false
var laps: Array = []
var last_done := -1.0
var was_late := -9.0
var best_run := 0.0
var backs := 0
var was_back := false
var choice := 0
var queue: Array = []


func _ready() -> void:
	if not "ddt" in OS.get_user_data_dir():
		print("BOT needs a save folder of its own")
		get_tree().quit()
		return
	rng.seed = int(OS.get_environment("SEED"))
	seed(rng.seed)
	var cfg := ConfigFile.new()
	cfg.set_value("garage", "starter", "datsun")
	cfg.set_value("dev", "car", car)
	cfg.set_value("dev", "unlock_all", true)
	cfg.save("user://drift.cfg")
	open_ = map in ["free", "rush"]
	c = load("res://scripts/%s.gd" % MAPS[map.get_slice("_", 0)]).new()
	if map == "free":
		c.start_home = false
	else:
		c.event = map
	add_child(c)


func _process(_d: float) -> void:
	if c == null:
		return
	if not open_ and (c.get("city") == null or c._laying() or c.ready_t < 0.5 and not going):
		return
	c.set_process(false)
	for q in 20:
		if not going:
			going = true
			if not open_ and not map.contains("_"):
				c._go()
			if not open_:
				c.first = false
			c.hold_lock = false
		_step()
		if c == null:
			return


func _step() -> void:
	n += 1
	if c.state != "play":
		if c.state == "crashed":
			_end("crashed: " + String(c.get("why_over")))
			return
		c.touches = {0: 100.0} if n < 10 else {}
		c._process(1.0 / 60.0)
		if map == "rush":
			played += 1.0 / 60.0
		return
	played += 1.0 / 60.0
	if not open_ and OS.get_environment("NOLIM") != "":
		c.lap_limit = 0.0
	var p: Array = WHO[who]
	wob = lerpf(wob, rng.randfn(0.0, 1.0) * 3.0, 0.05)
	if n % 5 == 0:
		_choose(p)
	queue.append(choice)
	var side: int = queue.pop_front() if queue.size() > int(float(p[0]) * 60.0) else 0
	c.touches = {} if side == 0 else {0: c.view.x * (0.25 if side < 0 else 0.75)}
	var was_t: float = 0.0 if open_ else c.run_t
	c._process(1.0 / 60.0)
	if open_:
		var b: bool = c.back_t >= 0.0
		if b and not was_back:
			backs += 1
		was_back = b
	else:
		if c.late_at > 0.0 and c.late_at != was_late:
			was_late = c.late_at
			laps.append("OUT OF TIME at %d%%" % int(c._lap_frac() * 100.0))
		if c.lap_done != last_done and not c.res.is_empty():
			last_done = c.lap_done
			laps.append("%d in %.0f s (%d left)%s" % [int(c.res["t"]), was_t, int(c.res["left"]), " HIT" if c.res["hit"] else ""])
		if c.over_t >= 0.0:  # (it would stop to show what opened)
			c.over_t = -1.0
			c._set_off()
		if c.race != null and c.race.phase == "over":
			_end("place %d of %d, out on lap %d, gap %.1f s, best lap %.1f" % [c.race.place, c.race.rivals.size() + 1, c.race.fell, c.race.gap, c.race.best_lap])
			return
	if played >= secs or not laps.is_empty() and laps.size() >= int(OS.get_environment("LAPS")) and OS.get_environment("LAPS") != "":
		_end("")


func _end(why: String) -> void:
	c.keep_run()
	var cfg := ConfigFile.new()
	cfg.load("user://drift.cfg")
	var all := int(cfg.get_value("points", "earned", 0))
	if map == "rush":
		print("BOT rush kept: ", cfg.get_value("rush", "stations_" + car, -1), " stations, ", cfg.get_value("rush", "metres_" + car, -1), " m")
	print("BOT %s %s %s seed %s: %s %s| %d points in %.0f s, %d a minute%s" % [map, who, car, OS.get_environment("SEED"), laps, why, all, played, all / played * 60.0,
		", %d m, turned back %d times" % [int(c.dist), backs] if open_ else ""])
	c.queue_free()
	c = null
	get_tree().quit()


func _way(i: int) -> Vector2:
	if open_:
		return c.road[mini(i, c.road.size() - 1)]
	return c.city.way[i % c.city.way.size()]


## Tries 27 ways of holding for the next 0.9 s on a copy of the car, and takes the first hold of the best.
func _choose(p: Array) -> void:
	var step_px := 8.0 if open_ else 14.0
	var at0: int = c.progress_i if open_ else c.at_i
	var look := int(196.0 / step_px)
	var best := -1e9
	for q in 27:
		var acts := [q % 3 - 1, (q / 3) % 3 - 1, q / 9 - 1]
		var sl: Dictionary = c.slide.duplicate()
		sl["b"] = wrapf(c.heading - c.vdir, -PI, PI)
		sl["w"] = c.slip_v
		var v: float = c.vdir + wob * float(p[1])
		var at: Vector2 = c.pos
		var sp: float = c.speed
		var i := at0
		var sc := 0.0
		for h in 18:
			c.Vehicles.slide_step(c.hd, sl, acts[h / 6], 1.0, 0.025)
			c.Vehicles.slide_step(c.hd, sl, acts[h / 6], 1.0, 0.025)
			var b: float = sl["b"]
			v += float(c.hd["FLOW_TURN"]) * sin(b) * minf(1.0, sp / 150.0) * 0.05
			if absf(b) > 0.15:
				sp = maxf(c.hd["FLOOR"], sp - float(c.hd["SCRUB"]) * sin(minf(absf(b), 1.4)) * 0.05)
			sp = move_toward(sp, c.hd["SPEED"], float(c.hd["ACCEL"]) * 0.03)
			at += Vector2.from_angle(v) * sp * 0.05
			while at.distance_squared_to(_way(i + 1)) < at.distance_squared_to(_way(i)):
				i += 1
			var half: float = c.widths[c.progress_i] * 0.5 - 14.0 if open_ else 84.0
			var d := at.distance_to(_way(i))
			if d > half:
				sc -= (d - half) * 0.25
			if absf(b) > 0.47:
				sc += float(p[2])
			if float(p[3]) > 0.0 and absf(b) > 0.4 and signf(b) == signf(sin((n / 60.0 + h * 0.05) * PI / float(p[3]))):
				sc += float(p[4])
		sc += (i - at0) * step_px / 14.0 + sp * 0.02
		sc -= absf(wrapf(v - (_way(i + look) - at).angle(), -PI, PI)) * 9.0
		if sc > best:
			best = sc
			choice = acts[0]
