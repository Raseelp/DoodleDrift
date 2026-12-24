extends RefCounted
## The way into the game, on the same big sheet as the meet (start_page.gd): choose a map, choose how to play it, then
## the drift pit, where you pick a car and hold to drive. The three lie one under the other, 1, 2, 3 from the top; the
## camera lifts off and settles on the next. Pinch, or tap the little map, to see the whole sheet lying on the desk ("all").
## The endless road begins just above the pit, under the first two: while the menu is up it is covered with paper (veil).

const DrawNode = preload("res://scripts/draw_node.gd")
const Brush = preload("res://scripts/brush.gd")
const Ladder = preload("res://scripts/ladder.gd")
const PrizeTrail = preload("res://scripts/prize_trail.gd")
const SHEET := Color(0.45, 0.45, 0.5, 0.95)  # the smaller writing
const RED := Color(0.76, 0.2, 0.17, 0.95)
const FLY := 1.35  # seconds from one part to the next
const LIFT := 0.36  # how much further away the paper is half way
const SWAY := 0.05  # and how far it turns
const CARD_GAP := 500.0  # from one map to the next
const PIC := 430.0  # a map's picture
const ROW := 250.0  # one way to play
const CHOSEN := 0.42  # seconds the red ring is drawn for before the camera leaves
## Only what can be played now. `best` is worked out from the save (_best_of).
## The maps to choose from. Each says in a line or two how it came to be drawn as far as it is, and shows what with
## ("kit": tools/map_kit_art.py, map_kit_road.py).
const MAPS := [
	{"id": "city", "name": "The city", "short": "city", "sub": "match day, one lap", "pic": preload("res://art/menu/city.png"), "modes": ["city", "city_duel", "city_knockout"],
		"story": ["I coloured the houses first, and then the road.", "After that I ran out of paint."], "kit": preload("res://art/menu/kit_city.png")},
	{"id": "airport", "name": "The airport", "short": "airport", "sub": "flight day, one lap", "pic": preload("res://art/menu/airport.png"), "modes": ["airport", "airport_duel", "airport_knockout"],
		"story": ["I drew this while I waited for my plane.", "I had a blue pen, a red one and a yellow marker."], "kit": preload("res://art/menu/kit_airport.png")},
	{"id": "mall", "name": "The parking lot", "short": "parking lot", "sub": "mall day, one lap", "pic": preload("res://art/menu/mall.png"), "modes": ["mall", "mall_duel", "mall_knockout"],
		"story": ["I got a new box of paints for my birthday.", "I used all of it here."], "kit": preload("res://art/menu/kit_mall.png")},
	{"id": "winter", "name": "The last week of winter", "short": "winter", "sub": "thaw day, one lap", "pic": preload("res://art/menu/winter.png"), "modes": ["winter", "winter_duel", "winter_knockout"],
		"story": ["I started this in the snow.", "By the time I finished, most of it was gone."], "kit": preload("res://art/menu/kit_winter.png")},
	{"id": "open_road", "name": "The open road", "short": "open road", "sub": "a new road every time", "pic": preload("res://art/menu/open_road.png"), "modes": ["endless", "rush", "chase"],
		"story": ["This road never ends, and I tried to draw all of it.", "There was no time left to colour it."], "kit": preload("res://art/menu/kit_open_road.png")},
]
const MODES := {
	"city": {"name": "Drift trial", "lines": ["Once round the whole city,", "drifting for points."]},
	"city_duel": {"name": "Duel", "lines": ["Two laps against the Doro.", "The first over the line wins."], "wins": "pickup"},
	"city_knockout": {"name": "Elimination", "lines": ["Five cars, and the last drop out.", "Finish 1st or 2nd to get through."]},
	"mall": {"name": "Drift trial", "lines": ["Once round the whole parking lot,", "with other cars driving about."]},
	"mall_duel": {"name": "Duel", "lines": ["Two laps against the Kaze S2.", "The first over the line wins."], "wins": "s14"},
	"mall_knockout": {"name": "Elimination", "lines": ["Five cars, and the last drop out.", "Finish 1st or 2nd to get through."]},
	"airport": {"name": "Drift trial", "lines": ["Once round the whole airport,", "while the planes come in to land."]},
	"airport_duel": {"name": "Duel", "lines": ["Two laps against the Inazuma.", "The first over the line wins."], "wins": "evo"},
	"airport_knockout": {"name": "Elimination", "lines": ["Five cars, and the last drop out.", "Finish 1st or 2nd to get through."]},
	"winter": {"name": "Drift trial", "lines": ["Once round the whole village.", "The snow and the ice are slippery."]},
	"winter_duel": {"name": "Duel", "lines": ["Two laps against the Tsuki.", "The first over the line wins."], "wins": "r34"},
	"winter_knockout": {"name": "Elimination", "lines": ["Five cars, and the last drop out.", "Finish 1st or 2nd to get through."]},
	"endless": {"name": "Just drive", "lines": ["One road with no end.", "No clock, no points."]},
	"rush": {"name": "Checkpoint rush", "lines": ["Get to the next petrol station", "before the tank is empty."]},
	"chase": {"name": "Police chase", "lines": ["Stay in front of the police.", "Drifts close to them pay more."]},
}

static var map_i := 0  # what was chosen last, kept between visits to this page
static var mode_i := 0
static var last_map := 0  # the last one gone into (the one in the middle may be locked)
static var seen := false  # the game has been opened: later visits start in the pit

## What has just been won is shown opening, the first time its page is there: the lock rattles, springs open and falls off, and
## what was under it comes into its colours. s, from when the page has settled:
const WAIT := 0.5
const SPRUNG := 0.45  # (the rattle before it)
const DROPS := 0.72
const INKS := [0.8, 1.7]
const SHOWN := 1.8
static var arrive := ""  # the part to open at, sent there by a win (pause_note.gd _on_to)
## The next time home opens, it is at this map.
static func go_to(map: String, at: String) -> void:
	for i in MAPS.size():
		if MAPS[i]["id"] == map:
			map_i = i
			last_map = i
	arrive = at


var due: Array = []  # what is still to be shown (ladder.gd news)
var show := {}  # {id, part, i, t, cfg}: what is being shown now
var lock_node: Node2D  # the lock coming off
var icon_node: Node2D  # and the little drawing in its place
var cover: ColorRect  # the paper the last page ended under, drawn away
var cover_t := 0.0

var sp: Node  # start_page.gd
var g: Node  # drift.gd
var half := Vector2(350, 700)  # half of what the screen shows
## The desk and what lies on it, painted with the buildings' own marks (tools/desk_art.py).
const DESK = preload("res://art/menu/desk.png")
const CREASE = preload("res://art/menu/crease.png")
const THINGS := {"tin": preload("res://art/menu/tin.png"), "cup": preload("res://art/menu/cup.png"), "pencil": preload("res://art/menu/pencil.png"),
	"rubber": preload("res://art/menu/rubber.png"), "ink": preload("res://art/menu/ink.png")}
const BOARDS := 2300.0  # how much of the desk its picture shows
var at := {}  # where the camera looks for each part
var maps_node: Node2D
var cards: Array = []  # a node for each map
var notes: Array = []  # and one for its story, under it
var ring_map: Node2D
var modes_node: Node2D
var ring_mode: Node2D
var trail: PrizeTrail  # what comes off the tyres of the car a duel is for
var prize: Node2D  # and the car, over the red ring: it moves
var label: Node2D  # over the pit, in the corners of the screen: what was chosen, the way back, the sheet, the settings
var solid := 1.0  # how far the maps and the modes (and the paper they are on) are there: not while the camera leans over the pit
var ring := {"map": 1.0, "mode": 1.0}  # how far each red ring is drawn
var fly := {}  # {from, to, z0, z1, t, then, ink, back}
var turn := 0.0  # how far the paper is turned on the way
var sheet := Rect2()  # the whole sheet, its three parts and the margin round them
var all_zoom := 0.4  # how close the camera is with the whole sheet in view
var came := "maps"  # where the whole sheet was opened from (the back button goes there again)
var whole: Node2D  # the desk round the sheet, its folds, and a note on each part: only there when it is all in view
var veil: Node2D  # bare paper over where the road will be, until the car leaves for it
var wide := 0.0  # how far the whole sheet is in view (0..1)
var pinch := {}  # two fingers on the paper: how far apart they started
var tips := {}  # every finger on the page
var leave := -1.0  # seconds left before the camera goes on to `leave_to`
var leave_to := ""
var slide := 0.0  # which map is in the middle, sliding
var slide_from := 0.0
var down := Vector2.INF
var moved := 0.0
var pace := 0.0  # how fast the finger slides the maps
var shake := 0.0  # seconds left of a lock rattling, after a tap on what isn't open
var shaken := 0  # which way to play it is on


func _init(page: Node) -> void:
	sp = page
	g = page.g
	half = g.view / sp.home_zoom * 0.5
	at = {"home": sp.home_cam,
		"modes": sp.home_cam - Vector2(0.0, half.y * 2.0 + sp.GAP),
		"maps": sp.home_cam - Vector2(0.0, half.y * 4.0 + sp.GAP * 2.0)}
	var top: float = (at["maps"] as Vector2).y - half.y - 250.0  # the sheet's edges
	var low: float = sp.lot.end.y + 130.0
	var wing: float = maxf(CARD_GAP + PIC * 0.6 + 40.0, sp.panel_x + sp.PANEL_W + 70.0)  # (both maps side by side, the settings by the pit)
	sheet = Rect2(-wing, top, wing * 2.0, low - top)
	at["all"] = sheet.get_center()
	all_zoom = minf(g.view.x / (sheet.size.x + 90.0), g.view.y / (sheet.size.y + 150.0 + g._top() / sp.home_zoom * 4.0))
	slide = map_i


func map_id() -> String:
	return MAPS[map_i]["id"]


func mode_id() -> String:
	return MAPS[map_i]["modes"][mode_i]


## The save: read once a frame at most, and once for the whole of a showing.
func _cfg() -> ConfigFile:
	return show["cfg"] if not show.is_empty() else sp.garage._cfg_now()


func _open(id: String) -> bool:
	return Ladder.is_open(_cfg(), id)


## Drawn with its lock on: it is locked, or its opening is still to be shown.
func _shut(id: String) -> bool:
	return not _open(id) or due.has(id) or show.get("id", "") == id


## How far what is being shown has come into its colours (1: whatever isn't).
func _inked(id: String) -> float:
	return smoothstep(INKS[0], INKS[1], float(show["t"])) if show.get("id", "") == id else 1.0


## Nothing locked is ever what a hold in the pit would start: back to the map last gone into, and its first way to play.
func _only_open() -> void:
	if not _open(map_id()):
		_pick_map(last_map if _open(MAPS[last_map]["id"]) else 0)
	if not _open(mode_id()):
		mode_i = 0
		ring_mode.queue_redraw()
		label.queue_redraw()


## Something may have opened, or been locked again (the dev switch).
func fresh() -> void:
	due = Ladder.due(sp._cfg(), "open")
	for n: Node2D in [ring_map, modes_node, ring_mode] + cards:
		n.queue_redraw()


func setup() -> void:
	veil = _node(_draw_veil)
	g.depth.hills = 0.0
	maps_node = _node(_draw_maps)
	for i in MAPS.size():
		var card := _node(_draw_card.bind(i))
		card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cards.append(card)
		var note := _node(_draw_note.bind(i))
		note.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		notes.append(note)
	ring_map = _node(_draw_ring_map)
	trail = PrizeTrail.new()  # (under the writing)
	trail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	g.world.add_child(trail)
	modes_node = _node(_draw_modes)
	ring_mode = _node(_draw_ring_mode)
	prize = _node(_draw_prize)
	prize.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon_node = _node(func(n: Node2D) -> void: if show.get("part", "") == "modes": _icon(n, show["id"], Vector2.ZERO))
	lock_node = _node(_draw_lock)
	icon_node.hide()
	lock_node.hide()
	for n: Node2D in [veil, maps_node, ring_map, trail, modes_node, ring_mode, prize, icon_node, lock_node] + cards + notes:
		n.z_index = 2  # (over the people by the road too: spectators.gd)
	label = DrawNode.new()  # (on the screen itself: the pit is seen at a slant)
	label.draw_fn = _draw_label
	g.hud.get_parent().add_child(label)
	g.hud.get_parent().move_child(label, g.hud.get_index())
	sp.panel.z_index = 2
	g.world.move_child(sp.panel, ring_mode.get_index() + 1)
	whole = sp._layer(_draw_whole)  # (last: over everything on the sheet)
	whole.z_index = 3
	whole.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	due = Ladder.due(sp._cfg(), "open")
	label.visible = not Front.ON
	if arrive != "" and not Front.ON:
		cover = ColorRect.new()
		cover.color = Color(0.97, 0.965, 0.95)
		cover.size = g.view
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.hud.get_parent().add_child(cover)
	_only_open()
	slide = map_i
	whole.modulate.a = 0.0  # (not seen, but drawn once now: its big letters took a slow frame the first time)
	_see()


func _node(fn: Callable) -> Node2D:
	var n := DrawNode.new()
	n.draw_fn = fn
	n.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # (the brush, the paper)
	n.transform = sp.frame
	g.world.add_child(n)  # (over the road and its street: the veil first, then what is written on it)
	return n


## Where the page opens: the maps the first time, after that the pit, with what you last played.
func first() -> String:
	if Front.ON:  # (the new pages are in front: the camera stays on the pit, and they read arrive themselves)
		seen = true
		return "home"
	if arrive != "":
		var to := arrive
		arrive = ""
		seen = true
		return to
	if seen:
		return "home"
	seen = true
	return "maps"


## The car is leaving: what is written in the corners fades.
func hide_label() -> void:
	var tw: Tween = label.create_tween()
	tw.tween_property(label, "modulate:a", 0.0, 0.4)
	tw.tween_callback(label.hide)


## The run is off: nothing here moves any more, and it is let go once it is out of sight.
func gone() -> void:
	g.depth.hills = 1.0
	for n: Node2D in [veil, maps_node, ring_map, trail, modes_node, ring_mode, prize, icon_node, lock_node, whole, label] + cards:
		n.queue_free()
	cards.clear()


# ---------------------------------------------------------------- moving

func go(to: String) -> void:
	_end_show()
	if to in ["modes", "home", "all"]:
		_only_open()
	var pos: Vector2 = sp.settings_cam if to == "settings" else (sp.pit_cam if to == "home" else at[to])
	var now: Vector2 = sp.unframe * (g.page_at as Vector2)
	var z: float = sp._settings_zoom() if to == "settings" else (all_zoom if to == "all" else (sp.pit_zoom if to == "home" else sp.home_zoom))
	if to == "all" and sp.mode != "settings":
		came = sp.mode
	fly = {"from": now, "to": pos, "z0": g.page_z, "z1": z, "t": 0.0, "then": to, "lean0": g.page_lean, "lean1": 1.0 if to == "home" else 0.0,
		"way": signf(pos.x - now.x + pos.y - now.y)}
	var dist: float = (pos - now).length()
	fly["far"] = 0.0 if to == "all" or sp.mode == "all" else clampf(dist / half.y, 0.25, 1.0)  # (it lifts off between two parts)
	fly["secs"] = FLY * clampf(dist / half.y, 0.75, 1.0) * (1.3 if fly["lean0"] != fly["lean1"] else 1.0)  # (time to lean over)
	if to in ["all", "settings"]:  # (the car may have changed since they were drawn)
		sp.panel.queue_redraw()
		whole.queue_redraw()
	sp.mode = "fly"
	g._play("swoosh", -16.0, 0.8, false)


func back() -> bool:
	if sp.mode == "fly" or leave >= 0.0:
		return true
	if sp.mode == "all":
		go(came)
	elif sp.mode == "home":
		go("modes")
	elif sp.mode == "modes":
		go("maps")
	else:
		return false
	Sfx.tap()
	return true


func update(delta: float) -> void:
	if cover != null:
		cover_t += minf(delta, 0.05)
		cover.color.a = 1.0 - smoothstep(0.05, 0.45, cover_t)
		if cover_t >= 0.45:
			cover.queue_free()
			cover = null
	if leave >= 0.0:
		leave -= delta
		if leave < 0.0:
			go(leave_to)
	for k: String in ring:
		if ring[k] < 1.0:
			ring[k] = minf(1.0, float(ring[k]) + delta / CHOSEN)
			(ring_map if k == "map" else ring_mode).queue_redraw()
	if shake > 0.0:
		shake = maxf(0.0, shake - delta)
		(cards[map_i] if sp.mode == "maps" else modes_node).queue_redraw()
	if down == Vector2.INF and absf(slide - map_i) > 0.0005:
		slide = lerpf(slide, map_i, 1.0 - exp(-delta * 11.0))
		_lay_cards()
	_show_step(minf(delta, 0.05))
	_trail_step(minf(delta, 0.05))
	if fly.is_empty():
		_see()
		return
	fly["t"] = minf(1.0, float(fly["t"]) + minf(delta, 0.05) / float(fly["secs"]))
	var t: float = fly["t"]
	var e := t * t * t * (t * (t * 6.0 - 15.0) + 10.0)  # (sets off and settles without a jolt)
	var mid := sin(PI * e) * float(fly["far"])
	turn = SWAY * mid * float(fly["way"])
	g.page_at = sp.frame * (fly["from"] as Vector2).lerp(fly["to"], e)
	g.page_z = exp(lerpf(log(fly["z0"]), log(fly["z1"]), e)) * (1.0 - LIFT * mid)
	# it leans over as it comes down to the pit, and is straight over the sheet again before the whole of it is seen
	var l := smoothstep(0.3, 1.0, t) if fly["lean1"] > fly["lean0"] else smoothstep(0.0, 0.6, t)
	g.page_lean = lerpf(fly["lean0"], fly["lean1"], l)
	_see()
	g.page_lean *= 1.0 - smoothstep(0.0, 0.2, wide)
	if t >= 1.0:
		sp.mode = fly["then"]
		sp.cam_pos = sp.frame * (fly["to"] as Vector2)
		sp.cam_zoom = fly["z1"]
		turn = 0.0
		fly = {}


## The trail of the car this map's duel is for, while its page is on the screen.
func _trail_step(delta: float) -> void:
	var off: float = ((sp.unframe * (g.page_at as Vector2)) - (at["modes"] as Vector2)).length()
	trail.visible = solid > 0.0 and off < half.y + g.view.y / g.page_z * 0.5
	prize.visible = trail.visible
	# heard only from its own page, quieter while it is locked
	var near := (1.0 - smoothstep(half.y * 0.4, half.y * 1.3, off)) * (1.0 - wide) if trail.visible else 0.0
	trail.sound(delta, near * lerpf(0.45, 1.0, clampf((trail.modulate.a - 0.6) / 0.4, 0.0, 1.0)))
	if not trail.visible:
		return
	var was := trail.id
	var ids: Array = MAPS[map_i]["modes"]
	for i in ids.size():
		if MODES[ids[i]].has("wins"):
			trail.put(g, MODES[ids[i]]["wins"])
			trail.transform = sp.frame * Transform2D(0.0, _prize_at(i))
			trail.modulate.a = solid * lerpf(0.6, 1.0, 0.0 if _shut(ids[i]) and show.get("id", "") != ids[i] else _inked(ids[i]))
			trail.step(delta)
			prize.transform = trail.transform * trail.pose
			prize.modulate.a = trail.modulate.a
			if trail.id != was:
				prize.queue_redraw()
			return
	trail.put(g, "")
	prize.hide()


## What has been won and not seen yet is shown as soon as its page is there and still.
func _show_step(delta: float) -> void:
	if show.is_empty():
		if due.is_empty() or sp.mode not in ["maps", "modes"] or leave >= 0.0 or g.overlay != null or sp.garage.booting or cover != null:
			return
		var mine := due.filter(func(id: String) -> bool: return not id.contains("_") if sp.mode == "maps" else id.begins_with(map_id() + "_"))
		if mine.is_empty():
			return
		var id: String = mine[-1]  # (the last of them: what came before it has been played)
		due = due.filter(func(x: String) -> bool: return not mine.has(x))
		var cfg: ConfigFile = sp._cfg()
		cfg.set_value("news", "open", due)
		cfg.save(sp._c("SAVE"))
		sp.garage._saved()
		var i: int = MAPS[map_i]["modes"].find(id)
		if sp.mode == "maps":
			for k in MAPS.size():
				if MAPS[k]["id"] == id:
					i = k
		show = {"id": id, "part": sp.mode, "i": i, "t": -WAIT, "cfg": cfg}
		down = Vector2.INF
		if sp.mode == "maps":
			_pick_map(i)  # (the paper slides there)
			(cards[i] as Node2D).queue_redraw()  # (its lock is the one that comes off now)
		modes_node.queue_redraw()
		lock_node.queue_redraw()
		icon_node.queue_redraw()
	var was: float = show["t"]
	var here := _lock_at()
	if show["part"] == "maps" and absf(slide - map_i) > 0.01:
		lock_node.transform = here
		lock_node.modulate.a = (cards[show["i"]] as Node2D).modulate.a
		lock_node.show()
		return
	var t := was + delta
	show["t"] = t
	if was < 0.0 and t >= 0.0:
		g._play("rattle", -12.0, 1.5)
	if was < SPRUNG and t >= SPRUNG:
		g._play("clip", -3.0, 1.15, false)
	if was < INKS[0] and t >= INKS[0]:
		g._play("best", -7.0, 1.0, false)
	if t >= SHOWN:
		g._play("circle", -8.0, 1.0)
		_end_show()
		return
	# the lock: it rattles harder and harder, springs up, hangs open for a moment, and falls
	var shiver := sin(t * 55.0) * 5.0 * smoothstep(0.0, SPRUNG, t) * (1.0 - smoothstep(SPRUNG, SPRUNG + 0.08, t)) if t > 0.0 else 0.0
	var f := maxf(0.0, t - DROPS)
	lock_node.transform = here * Transform2D(shiver * 0.03 + f * 1.9, Vector2(shiver + f * 46.0, -130.0 * f + 900.0 * f * f))
	lock_node.modulate.a = 1.0 - smoothstep(0.25, 0.6, f)
	lock_node.show()
	if t > SPRUNG and was < DROPS:
		lock_node.queue_redraw()
	if t > INKS[0]:
		var u := _inked(show["id"])
		if show["part"] == "modes":
			var r := _mode_rect(show["i"])
			var big := 1.0 + 0.35 * sin(PI * minf(1.0, u * 1.4)) * (1.0 - u) - 0.3 * (1.0 - u)
			icon_node.transform = sp.frame * Transform2D(0.0, Vector2.ONE * big, 0.0, Vector2(r.position.x + 82.0, r.get_center().y - 8.0))
			icon_node.modulate.a = smoothstep(0.0, 0.5, u)
			icon_node.show()
			modes_node.queue_redraw()
		else:
			(cards[show["i"]] as Node2D).queue_redraw()


## Where the lock hangs: on its row, or over its map.
func _lock_at() -> Transform2D:
	if show["part"] == "maps":
		return (cards[show["i"]] as Node2D).transform * Transform2D(0.0, Vector2(0.0, -20.0))
	var r := _mode_rect(show["i"])
	return sp.frame * Transform2D(0.0, Vector2(r.position.x + 82.0, r.get_center().y - 12.0))


func _draw_lock(n: Node2D) -> void:
	if not show.is_empty():
		_lock(n, Vector2.ZERO, 2.1 if show["part"] == "maps" else 1.25, smoothstep(SPRUNG, SPRUNG + 0.12, float(show["t"])))


## Shown to the end, or cut short (a tap, or going somewhere else): it is open, and the red pen goes round it.
func _end_show() -> void:
	if show.is_empty():
		return
	var part: String = show["part"]
	if part == "modes":
		mode_i = show["i"]
	elif absf(slide - map_i) > 0.5:
		slide = map_i + signf(slide - map_i) * 0.5
	ring["map" if part == "maps" else "mode"] = 0.0
	show = {}
	lock_node.hide()
	icon_node.hide()
	for n: Node2D in [ring_map, modes_node, ring_mode, label] + cards:
		n.queue_redraw()


## Whether the pit is anywhere near the screen (else its driver waits).
func pit_near() -> bool:
	var see: float = g.view.y / g.page_z * 0.5
	return (sp.unframe * (g.page_at as Vector2)).distance_to(sp.home_cam) < see + half.y + 150.0


## What only shows from some way off: the desk, the folds and the notes.
func _see() -> void:
	var k: float = g.page_z / sp.home_zoom
	var far: float = all_zoom / sp.home_zoom
	wide = 1.0 - smoothstep(far * 1.06, minf(far * 1.5, 0.63), k)
	whole.visible = wide > 0.0
	whole.modulate.a = wide
	solid = 1.0 - smoothstep(0.2, 0.9, g.page_lean)
	g.depth.hills = 1.0 - solid  # (the road's own hills, once it is the road that is seen)
	for n: Node2D in [veil, maps_node, ring_map, modes_node, ring_mode, sp.panel]:
		n.modulate.a = solid
		n.visible = solid > 0.0
	var want := smoothstep(0.75, 1.0, g.page_lean) if sp.mode in ["home", "fly", "swap"] else 0.0
	label.modulate.a = move_toward(label.modulate.a, want, 4.8 * g.get_process_delta_time())  # (over about 0.2 s, at any frame rate)
	label.visible = label.modulate.a > 0.0 and not Front.ON
	_lay_cards()


## How well the pit is heard from where the camera is.
func hear() -> float:
	return 1.0 - smoothstep(half.y * 0.6, half.y * 2.2, (sp.unframe * (g.page_at as Vector2)).distance_to(sp.home_cam))


# ---------------------------------------------------------------- touch

func press(wp: Vector2) -> bool:
	if sp.mode == "fly" or leave >= 0.0:
		return true
	if not show.is_empty():  # (seen enough)
		_end_show()
		return true
	down = wp
	moved = 0.0
	pace = 0.0
	slide_from = slide
	return true


## A tap in the pit: the way back, the sheet or the settings, in the corners of the screen. True if it was on one.
func press_corner(p: Vector2) -> bool:
	if _corner_back().grow(14.0).has_point(p):
		return back()
	for what: String in ["map", "gear"]:
		if _corner(what).grow(12.0).has_point(p):
			Sfx.tap()
			if what == "map":
				go("all")
			else:
				sp.open_settings("home")
			return true
	return false


func drag(wp: Vector2) -> void:
	if down == Vector2.INF:
		return
	var dx := wp.x - down.x
	moved = maxf(moved, wp.distance_to(down))
	if sp.mode == "maps" and (absf(dx) > 14.0 or slide != slide_from):
		var was := slide
		slide = slide_from - dx / CARD_GAP
		var top := MAPS.size() - 1.0
		if slide < 0.0:  # past the last one it gives less and less
			slide = -0.35 * (1.0 - exp(slide * 2.0))
		elif slide > top:
			slide = top + 0.35 * (1.0 - exp((top - slide) * 2.0))
		pace = lerpf(pace, slide - was, 0.5)
		_lay_cards()


func release() -> void:
	if down == Vector2.INF:
		return
	var p := down
	down = Vector2.INF
	if moved < 16.0:
		_tap(p)
	elif sp.mode == "maps":
		var to := clampi(roundi(clampf(slide + pace * 8.0, slide_from - 1.0, slide_from + 1.0)), 0, MAPS.size() - 1)
		if to != map_i:
			Sfx.tap()
			_pick_map(to)


func _pick_map(i: int) -> void:
	if i != map_i:
		map_i = i
		mode_i = 0
		modes_node.queue_redraw()
		ring_mode.queue_redraw()
		label.queue_redraw()
		maps_node.queue_redraw()
		ring_map.queue_redraw()


## Two fingers on the paper: pinching it away shows the whole sheet, spreading them on that goes in to the part under
## them. True while two are down (so neither counts as a hold or a swipe).
func finger(index: int, on: bool, p: Vector2) -> bool:
	if on:
		tips[index] = p
	else:
		tips.erase(index)
	if tips.size() != 2 or sp.mode not in ["home", "maps", "modes", "all"] or leave >= 0.0:
		var was := not pinch.is_empty()
		if tips.size() < 2:
			pinch = {}
		return was
	var v: Array = tips.values()
	var d := (v[0] as Vector2).distance_to(v[1])
	if pinch.is_empty():
		pinch = {"d": maxf(d, 60.0), "done": false}
		down = Vector2.INF
		return true
	var k: float = d / float(pinch["d"])
	if not pinch["done"]:
		if k < 0.78 and sp.mode != "all":
			pinch["done"] = true
			go("all")
		elif k > 1.25 and sp.mode == "all":
			pinch["done"] = true
			_go_in(sp.unframe * (g._on_ground(((v[0] as Vector2) + (v[1] as Vector2)) * 0.5) as Vector2))
	return true


## From the whole sheet, in to the part that was touched.
func _go_in(p: Vector2) -> void:
	Sfx.tap()
	var near := "maps"
	for part: String in ["modes", "home"]:
		if absf(p.y - (at[part] as Vector2).y) < absf(p.y - (at[near] as Vector2).y):
			near = part
	if near == "home" and p.x > half.x + sp.EDGE * 0.6:
		sp.open_settings("all")
	else:
		go(near)


func _tap(p: Vector2) -> void:
	if sp.mode == "all":
		_go_in(p)
		return
	if sp.mode in ["maps", "modes"] and p.distance_to(_map_at(sp.mode)) < 50.0:
		Sfx.tap()
		go("all")
		return
	if sp.mode == "maps":
		if p.distance_to(_gear_at()) < 70.0:
			Sfx.tap()
			sp.open_settings("maps")
			return
		for i in MAPS.size():
			if absf(p.x - _card_x(i)) < PIC * 0.55 * _fit() and absf(p.y - _card_y()) < PIC * 0.82 * _fit():
				Sfx.tap()
				_pick_map(i)
				if not _open(map_id()):
					shake = 0.4
					return
				last_map = i
				ring["map"] = 0.0
				_leave("modes")
				return
	elif sp.mode == "modes":
		if _back_rect("modes").has_point(p):
			back()
			return
		var ids: Array = MAPS[map_i]["modes"]
		for i in ids.size():
			if _mode_rect(i).has_point(p):
				Sfx.tap()
				if not _open(ids[i]):
					shake = 0.4
					shaken = i
					return
				mode_i = i
				ring["mode"] = 0.0
				label.queue_redraw()
				_leave("home")
				return


func _leave(to: String) -> void:
	leave = CHOSEN + 0.08
	leave_to = to


# ---------------------------------------------------------------- where things are

func _top(part: String) -> float:
	return (at[part] as Vector2).y - half.y + g._top() / sp.home_zoom


## On a tall screen what is in the middle sits a little lower.
func _spare() -> float:
	return maxf(0.0, half.y * 2.0 - 1190.0)


## The maps page from its top down: the title, the map in its ring, its story, what it was drawn with, the dots. On a
## short screen the map gets smaller first, then what it was drawn with; what finds no room at all is left out.
func _fit() -> float:
	return clampf((half.y * 2.0 - 691.0) / 680.0, 0.8, 1.0)


func _under_ring() -> float:  # what is left for the drawing of the kit
	return half.y * 2.0 - 278.0 - 680.0 * _fit() - 248.0


func _loose() -> float:  # and what is left over then
	return maxf(0.0, _under_ring() - 178.0)


func _kit_h() -> float:
	var h := clampf(_under_ring(), 0.0, 178.0)
	return h if h > 70.0 else 0.0


func _card_y() -> float:
	return _top("maps") + 278.0 + 282.0 * _fit() + _loose() * 0.4


func _note_y() -> float:
	return _card_y() + 398.0 * _fit() + 44.0 + _loose() * 0.12


func _card_x(i: int) -> float:
	return (at["maps"] as Vector2).x + (i - slide) * CARD_GAP


func _lay_cards() -> void:
	for i in cards.size():
		(cards[i] as Node2D).transform = sp.frame * Transform2D(0.0, Vector2.ONE * _fit(), 0.0, Vector2(_card_x(i), _card_y()))
		(notes[i] as Node2D).transform = sp.frame * Transform2D(0.0, Vector2((at["maps"] as Vector2).x + (i - slide) * 90.0, _note_y()))
		(notes[i] as Node2D).modulate.a = solid * clampf(1.0 - absf(i - slide) * 2.4, 0.0, 1.0)  # (one at a time: it goes as its map goes)
		(notes[i] as Node2D).visible = (notes[i] as Node2D).modulate.a > 0.0
		(cards[i] as Node2D).visible = solid > 0.0
		# the ones at the side sit back a little, and are only there while you choose (the next part of the sheet is
		# where they would be)
		var here := 1.0 - smoothstep(half.x * 0.2, half.x * 0.9, (sp.unframe * (g.page_at as Vector2)).distance_to(at["maps"]))
		(cards[i] as Node2D).modulate.a = solid * lerpf(1.0, 0.45 * maxf(here, wide), clampf(absf(i - slide), 0.0, 1.0))
	if ring_map != null:
		ring_map.transform = sp.frame * Transform2D(0.0, Vector2.ONE * _fit(), 0.0, Vector2(_card_x(map_i), _card_y()))


func _gear_at() -> Vector2:
	return (at["maps"] as Vector2) + Vector2(half.x - 58.0, -half.y + (g._top() + 60.0) / sp.home_zoom)


## The little folded map at the top of each part, which opens the whole sheet.
func _map_at(part: String) -> Vector2:
	return (at[part] as Vector2) + Vector2(half.x - (62.0 if part == "modes" else 146.0), -half.y + (g._top() + 60.0) / sp.home_zoom)


func _mode_rect(i: int) -> Rect2:
	var b: Vector2 = at["modes"]
	return Rect2(b.x - half.x + 30.0, _top("modes") + 300.0 + _spare() * 0.32 + i * ROW, half.x * 2.0 - 60.0, ROW - 20.0)


## Where the car a duel is for stands: at the far end of its name's line, clear of the red ring.
func _prize_at(i: int) -> Vector2:
	var r := _mode_rect(i)
	return Vector2(minf(r.position.x + 526.0, r.end.x - 120.0), r.position.y + 55.0)


func _back_rect(part: String) -> Rect2:
	var c: Vector2 = at[part]
	return Rect2(c.x - half.x, _top(part) + 12.0, 200.0, 96.0)


# ---------------------------------------------------------------- what has been won

## The line in red under a map or a way to play: the best so far, or nothing.
func _best_of(id: String) -> String:
	var cfg: ConfigFile = _cfg()
	match id:
		"city", "mall", "airport", "winter":
			var kept: String = Ladder.KEPT[id]
			var pts: bool = preload("res://scripts/drift_points.gd").ON  # (the drift trial keeps its best points apart: timed_map.gd)
			var best := float(cfg.get_value(kept, ("pts2_run_%s" if pts else "run_%s") % String(cfg.get_value("dev", "car", "datsun")), 0.0))
			var said := PackedStringArray()
			if Ladder.reached(cfg, id):
				said.append("target reached")
			if best > 0.0 and pts:
				said.append("best %s points in this car" % Lino.thousands(roundi(best)))
			elif best > 0.0:
				said.append("best %d:%05.2f in this car" % [int(best / 60.0), fmod(best, 60.0)])
			return ", ".join(said)
		"city_knockout", "airport_knockout", "mall_knockout", "winter_knockout":
			return ["", "won", "came 2nd"][int(cfg.get_value("knockout", id.get_slice("_", 0), 0))]
		"city_duel", "airport_duel", "mall_duel", "winter_duel":
			var car: String = MODES[id]["wins"]
			if not sp.garage.Vehicles.won(cfg, car):
				return ""
			return "won" if Ladder.due(cfg, "cars").has(car) else "won, the %s is yours" % g.CARS[car]["name"]  # (it is told in the pit first)
		"rush":
			var car := String(cfg.get_value("dev", "car", "datsun"))
			var n := int(cfg.get_value("rush", "stations_" + car, 0))
			var m := int(cfg.get_value("rush", "metres_" + car, 0))
			return ("best %d station%s, %d m in this car" % [n, "" if n == 1 else "s", m] if n > 0 else "best %d m in this car" % m) if m > 0 else ""
		"open_road", "endless":
			var s := int(cfg.get_value("best", "score", 0))
			return "best %d" % s if s > 0 and not g._just_drive() else ""
	return ""


# ---------------------------------------------------------------- drawing

func _font() -> Font:
	return g.ui_font()


func _words(n: Node2D, s: String, p: Vector2, size: int, col: Color, centred := false) -> void:
	var font := _font()
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	n.draw_string(font, p - Vector2(w * 0.5 if centred else 0.0, 0.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _arrow(n: Node2D, p: Vector2) -> void:
	sp._stroke(n, [p + Vector2(30, 1), p + Vector2(14, -1), p], 2.6, sp.PENCIL, 901)
	sp._stroke(n, [p + Vector2(11, -10), p, p + Vector2(11, 10)], 2.6, sp.PENCIL, 902)


func _draw_maps(n: Node2D) -> void:
	var c: Vector2 = at["maps"]
	var y := _top("maps")
	sp._write(n, _font(), "Doodle Drift", Vector2(c.x, y + 170.0 + _loose() * 0.12), 96, -0.03, 3)
	sp._stroke(n, sp._wave(Vector2(c.x - 215, y + 194 + _loose() * 0.12), Vector2(c.x + 215, y + 188 + _loose() * 0.12), 5.0, 3.0), 2.6, sp.PENCIL, 4)
	sp._write(n, _font(), "choose a map", Vector2(c.x, y + 256.0 + _loose() * 0.2), 40, -0.01, 910)
	var low := _note_y() + 38.0 + (22.0 + _kit_h() if _kit_h() > 0.0 else 0.0) + 36.0 + _loose() * 0.2
	for i in MAPS.size():
		var p := Vector2(c.x + (i - (MAPS.size() - 1) * 0.5) * 40.0, low)
		if i == map_i:
			n.draw_circle(p, 8.0, Color(sp.PENCIL, 0.9), true, -1.0, true)
		else:
			n.draw_arc(p, 7.0, 0.0, TAU, 20, Color(sp.PENCIL, 0.6), 1.8, true)
	_words(n, "Swipe to see the other maps. Tap one to choose it.", Vector2(c.x, low + 54.0), 25, SHEET, true)
	var gear: Vector2 = sp.gear
	sp.gear = _gear_at()
	_scrap(n, Rect2(_gear_at() - Vector2(41, 41), Vector2(82, 82)), 13, 1.0)  # (each on its scrap of paper, as over the pit)
	sp._gear(n)
	sp.gear = gear
	_scrap(n, Rect2(_map_at("maps") - Vector2(41, 41), Vector2(82, 82)), 12, 1.0)
	_map_icon(n, _map_at("maps"))


## A map's story, in its artist's words, and what it was drawn with.
func _draw_note(n: Node2D, i: int) -> void:
	var m: Dictionary = MAPS[i]
	for k in 2:
		_words(n, m["story"][k], Vector2(0, 10.0 + k * 38.0), 28, sp.PENCIL, true)
	var h := _kit_h()
	if h > 0.0:
		var tex: Texture2D = m["kit"]
		var w := h * tex.get_width() / tex.get_height()
		n.draw_texture_rect(tex, Rect2(-w * 0.5, 60.0, w, h), false)


func _draw_card(n: Node2D, i: int) -> void:
	var m: Dictionary = MAPS[i]
	var id: String = m["id"]
	var shut := _shut(id)
	var u := 0.0 if shut else 1.0
	if show.get("id", "") == id:
		u = _inked(id)
	n.draw_texture_rect(m["pic"], Rect2(-Vector2.ONE * PIC * 0.6, Vector2.ONE * PIC * 1.2), false, Color(1, 1, 1, 0.3 if u < 1.0 else 1.0))
	if u > 0.0 and u < 1.0:
		_wash_in(n, m["pic"], u)
	var y := PIC * 0.5 + 42.0
	sp._write(n, _font(), m["name"], Vector2(0, y), 46 if m["name"].length() < 20 else 36, -0.015, 920 + i * 5)
	if shut and u < 0.5:
		if show.get("id", "") != id:  # (else it is the one coming off: _draw_lock)
			_lock(n, Vector2(_rattle() if i == map_i else 0.0, -20.0), 2.1)
		var a := 1.0 - smoothstep(0.0, 0.5, u)
		var wants := Ladder.wants(_cfg(), id)
		_words(n, wants[0], Vector2(0, y + 42.0), 27, Color(SHEET, SHEET.a * a), true)
		_words(n, wants[2] if wants[2] != "" else wants[1], Vector2(0, y + 80.0), 27, Color(RED, RED.a * a) if wants[2] != "" else Color(SHEET, SHEET.a * a), true)
		return
	var a := smoothstep(0.5, 1.0, u)
	_words(n, m["sub"], Vector2(0, y + 42.0), 27, Color(SHEET, SHEET.a * a), true)
	var best := _best_of(id)
	if best != "":
		_words(n, best, Vector2(0, y + 80.0), 27, Color(RED, RED.a * a), true)


## A picture's colours spreading over its pale self from the middle, as wet paint does: soft at the edge, and not quite round.
func _wash_in(n: Node2D, tex: Texture2D, u: float) -> void:
	var h := PIC * 0.6
	var far := u * h * 2.0
	var pts := PackedVector2Array([Vector2.ZERO])
	var cols := PackedColorArray([Color(1, 1, 1, smoothstep(0.0, 0.1, u))])
	var idx := PackedInt32Array()
	const N := 72
	for ring_ in 2:
		for k in N:
			var a := k * TAU / N
			var r := far * (1.0 + 0.07 * sin(a * 3.0 + 0.6) + 0.05 * sin(a * 7.0)) - (110.0 if ring_ == 0 else 0.0)
			var p := Vector2.from_angle(a) * maxf(r, 0.0)
			pts.append(p.clamp(Vector2(-h, -h), Vector2(h, h)))
			cols.append(Color(1, 1, 1, cols[0].a if ring_ == 0 else 0.0))
	for k in N:
		var q := (k + 1) % N
		idx.append_array([0, 1 + k, 1 + q, 1 + k, 1 + N + k, 1 + N + q, 1 + k, 1 + N + q, 1 + q])
	var uv := PackedVector2Array()
	for p in pts:
		uv.append((p / h + Vector2.ONE) * 0.5)
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, pts, cols, uv, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## A ring drawn round something in red ink, as far as `upto`.
func _ring(n: Node2D, c: Vector2, rx: float, ry: float, upto: float) -> void:
	var pts := PackedVector2Array()
	var steps := 84
	for k in int(steps * upto) + 1:
		var a := -2.2 + TAU * 1.07 * k / steps
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry) * (0.98 + 0.045 * k / steps + 0.008 * sin(k * 0.9)))
	if pts.size() > 1:
		Brush.line(n, pts, 5.0, RED)


func _rattle() -> float:
	return sin(shake * 50.0) * 14.0 * shake / 0.4


## A padlock, shut (or sprung `open`: its bow up and swung round on its right leg).
func _lock(n: Node2D, c: Vector2, k: float, open := 0.0) -> void:
	var bow := PackedVector2Array([c + Vector2(-17, 24) * k, c + Vector2(-17, 0) * k])  # (its ends, where the brush thins, go in behind the body)
	for i in 15:
		bow.append(c + (Vector2(0, -19) + Vector2.from_angle(PI + PI * i / 14.0) * 17.0) * k)
	bow.append(c + Vector2(17, 0) * k)
	bow.append(c + Vector2(17, 24) * k)
	if open > 0.0:
		var leg := c + Vector2(17, 10) * k
		for i in bow.size():
			bow[i] = leg + (bow[i] - leg).rotated(0.42 * open) + Vector2(0, -13.0 * k * open)
	Brush.line(n, bow, 7.0 * k, sp.PENCIL)
	var body := PackedVector2Array()
	for q: Vector2 in [Vector2(-27, 1), Vector2(-25, -2), Vector2(25, -3), Vector2(28, 0), Vector2(27, 37), Vector2(24, 40), Vector2(-24, 41), Vector2(-27, 38)]:
		body.append(c + q * k)
	n.draw_colored_polygon(body, Color(0.98, 0.975, 0.955))
	Brush.wash(n, body, Color(0.95, 0.78, 0.36, 0.75))
	body.append_array([body[0], body[1]])
	Brush.line(n, body, 4.0 * k, sp.PENCIL)
	n.draw_circle(c + Vector2(0, 14) * k, 4.6 * k, sp.PENCIL, true, -1.0, true)
	Brush.line(n, PackedVector2Array([c + Vector2(0, 14) * k, c + Vector2(0, 21) * k, c + Vector2(0, 28) * k]), 4.6 * k, sp.PENCIL)


func _draw_ring_map(n: Node2D) -> void:
	if _shut(map_id()):
		return
	_ring(n, Vector2(0, 58.0), PIC * 0.63, PIC * 0.79, ring["map"])


func _draw_modes(n: Node2D) -> void:
	var c: Vector2 = at["modes"]
	var x := c.x - half.x + 44.0
	var y := _top("modes")
	_scrap(n, Rect2(x - 26.0, y + 28.0, 148.0, 64.0), 11, 1.0)
	_arrow(n, Vector2(x - 8.0, y + 60.0))
	_words(n, "maps", Vector2(x + 34.0, y + 70.0), 32, SHEET)
	_scrap(n, Rect2(_map_at("modes") - Vector2(41, 41), Vector2(82, 82)), 12, 1.0)
	_map_icon(n, _map_at("modes"))
	sp._write_left(n, _font(), MAPS[map_i]["name"], Vector2(x, y + 186.0 + _spare() * 0.12), 62, -0.02, 940)
	_words(n, "Choose how to play.", Vector2(x, y + 236.0 + _spare() * 0.12), 30, SHEET)
	var ids: Array = MAPS[map_i]["modes"]
	for i in ids.size():
		var r := _mode_rect(i)
		var d: Dictionary = MODES[ids[i]]
		var spot := Vector2(r.position.x + 82.0, r.get_center().y - 8.0)
		var showing: bool = show.get("id", "") == ids[i]
		var u := _inked(ids[i])  # (being shown: what opens it fades out, then what it is fades in)
		var wants: Array = Ladder.wants(_cfg(), ids[i]) if _shut(ids[i]) and (u < 0.5 or not showing) else []
		var a := 1.0 - smoothstep(0.0, 0.5, u) if showing and u < 0.5 else smoothstep(0.5, 1.0, u)
		if showing:
			pass  # (_show_step)
		elif wants.is_empty():
			_icon(n, ids[i], spot)
		else:
			_lock(n, spot + Vector2(_rattle() if i == shaken else 0.0, -4.0), 1.25)
		var tx := r.position.x + 172.0
		sp._write_left(n, _font(), d["name"], Vector2(tx, r.position.y + 70.0), 50, -0.01, 950 + i * 6)
		var lines: Array = d["lines"]
		if d.has("wins") and not sp.garage.Vehicles.won(_cfg(), d["wins"]):
			lines = [lines[0], "Win, and the %s is yours." % g.CARS[d["wins"]]["name"]]
		if not wants.is_empty():
			lines = wants.slice(0, 2)
		for k in lines.size():
			_words(n, lines[k], Vector2(tx, r.position.y + 112.0 + k * 32.0), 26, Color(SHEET, SHEET.a * a))
		var best: String = _best_of(ids[i]) if wants.is_empty() else wants[2]
		if best != "":
			_words(n, best, Vector2(tx, r.position.y + 186.0), 26, Color(RED, RED.a * a))
		if d.has("wins"):
			sp._write_left(n, _font(), "vs", Vector2(tx + 128.0, r.position.y + 69.0), 36, -0.03, 975)
			_prize(n, _prize_at(i), u if showing else (1.0 if wants.is_empty() else 0.0))
		if i < ids.size() - 1:
			sp._stroke(n, sp._wave(Vector2(r.position.x + 14, r.end.y + 10), Vector2(r.end.x - 14, r.end.y + 7), 2.0, 1.5), 1.3, sp.SOFT, 980 + i)


func _draw_ring_mode(n: Node2D) -> void:
	var r := _mode_rect(mode_i)
	_ring(n, r.get_center(), r.size.x * 0.5 + 4.0, r.size.y * 0.5 + 8.0, ring["mode"])


## Under the car a duel is for: a wash of paint like the little drawings, and its tyre marks (the car itself: _draw_prize). Paler
## while the duel is locked (`open`: 0 to 1).
func _prize(n: Node2D, c: Vector2, open: float) -> void:
	var a := lerpf(0.6, 1.0, open)
	var pool := PackedVector2Array()
	for k in 40:  # (a puddle of paint, not a clean oval)
		var t := k * TAU / 40.0
		pool.append(c + Vector2(cos(t) * 88.0, sin(t) * 33.0).rotated(0.06) * (1.0 + 0.05 * sin(t * 3.0 + 1.0) + 0.04 * sin(t * 5.0)))
	Brush.wash(n, pool, Color(0.95, 0.78, 0.36, 0.42 * a))
	for e: float in [-12.0, 13.0]:  # (down from the left, as it came)
		var mark := PackedVector2Array()
		for k in 15:
			var t := k / 14.0
			mark.append(c + Vector2(lerpf(-102.0, -40.0, t), e - 10.0 * (1.0 - t) - 1.0))
		Brush.line(n, mark, 4.0, Color(sp.PENCIL, 0.5 * a))


func _draw_prize(n: Node2D) -> void:
	if trail.id == "":
		return
	var car: Dictionary = g.CARS[trail.id]
	var tex: Texture2D = sp.garage.sheets.get(trail.id)
	if tex == null:
		tex = load(String(car["sheet"]))
	var px := float(car["px"])
	var f := PrizeTrail.FRAME
	var src := Rect2((f % 8) * px, (f / 8) * px, px, px)
	var box := Vector2.ONE * px * PrizeTrail.LONG / float(car["painted"])
	n.draw_texture_rect_region(tex, Rect2(box * -0.5 + Vector2(-5, 7), box), src, Color(0.1, 0.08, 0.05, 0.28))
	n.draw_texture_rect_region(tex, Rect2(box * -0.5, box), src)


func _icon(n: Node2D, id: String, c: Vector2) -> void:
	match id:
		"city", "airport", "mall", "winter":  # a stopwatch
			var rim := Brush.circle(c + Vector2(0, 6), 42.0, 40)
			Brush.wash(n, rim, Color(0.95, 0.78, 0.36, 0.5))
			rim.append_array([rim[0], rim[1]])
			Brush.line(n, rim, 4.5, sp.PENCIL)
			Brush.strokes(n, PackedVector2Array([c + Vector2(0, -36), c + Vector2(0, -50), c + Vector2(-13, -52), c + Vector2(13, -52), c + Vector2(31, -30), c + Vector2(39, -38)]), 5.0, sp.PENCIL)
			Brush.strokes(n, PackedVector2Array([c + Vector2(0, 6), c + Vector2(19, -17)]), 5.0, RED)
			for k in 12:
				var d := Vector2.from_angle(k * TAU / 12.0)
				n.draw_line(c + Vector2(0, 6) + d * 33.0, c + Vector2(0, 6) + d * 37.0, sp.PENCIL, 2.0, true)
		"city_duel", "airport_duel", "mall_duel", "winter_duel":  # two cars sliding round one another, each on its own black marks
			for s: float in [1.0, -1.0]:
				for e: float in [38.0, 49.0]:
					var mark := PackedVector2Array()
					for k in 17:
						var a := lerpf(2.75, 0.75, k / 16.0)
						mark.append(c + (Vector2(cos(a), sin(a)) * e + Vector2(0, 4)) * s)
					Brush.line(n, mark, 4.2, Color(sp.PENCIL, 0.55))
				var f := Vector2.from_angle(-0.3) * s  # (its nose turned in from the way it goes)
				var r := f.orthogonal()
				var at_ := c + (Vector2(cos(0.5), sin(0.5)) * 44.0 + Vector2(0, 2)) * s
				var shell := PackedVector2Array()
				for q: Vector2 in [Vector2(-25, -9), Vector2(-22, -12), Vector2(16, -12), Vector2(25, -8), Vector2(26, 0), Vector2(25, 8), Vector2(16, 12), Vector2(-22, 12), Vector2(-25, 9)]:
					shell.append(at_ + f * q.x + r * q.y)
				n.draw_colored_polygon(shell, SHEET.lerp(Color(0.97, 0.965, 0.95, 1.0), 0.96))
				Brush.wash(n, shell, Color(0.84, 0.3, 0.26, 0.7) if s > 0.0 else Color(0.36, 0.52, 0.86, 0.7))
				shell.append_array([shell[0], shell[1]])
				Brush.line(n, shell, 3.6, sp.PENCIL)
				var glass := PackedVector2Array()
				for q: Vector2 in [Vector2(9, -9), Vector2(2, -8), Vector2(2, 8), Vector2(9, 9), Vector2(9, -9)]:
					glass.append(at_ + f * q.x + r * q.y)
				Brush.line(n, glass, 2.8, sp.PENCIL)
				Brush.strokes(n, PackedVector2Array([at_ - f * 13.0 - r * 8.0, at_ - f * 13.0 + r * 8.0]), 2.8, sp.PENCIL)
		"city_knockout", "airport_knockout", "mall_knockout", "winter_knockout":  # a row of five, the last one crossed out
			for k in 5:
				var x := c.x - 52.0 + k * 26.0
				var y := c.y + 22.0 - k * 11.0
				var shell := PackedVector2Array()
				for q: Vector2 in [Vector2(-9, 20), Vector2(-10, -14), Vector2(-6, -21), Vector2(6, -21), Vector2(10, -14), Vector2(9, 20)]:
					shell.append(Vector2(x, y) + q)
				Brush.wash(n, shell, [Color(0.5, 0.5, 0.5, 0.35), Color(0.95, 0.78, 0.36, 0.7), Color(0.36, 0.62, 0.5, 0.65), Color(0.36, 0.52, 0.86, 0.7), Color(0.84, 0.3, 0.26, 0.7)][k])
				shell.append_array([shell[0], shell[1]])
				Brush.line(n, shell, 3.4, sp.PENCIL)
				Brush.strokes(n, PackedVector2Array([Vector2(x - 7, y - 8), Vector2(x + 7, y - 8), Vector2(x - 6, y + 12), Vector2(x + 6, y + 12)]), 2.6, sp.PENCIL)
			Brush.strokes(n, PackedVector2Array([c + Vector2(-70, -4), c + Vector2(-34, 48), c + Vector2(-34, -3), c + Vector2(-70, 49)]), 5.0, RED)
		"rush":  # a petrol pump
			var body := PackedVector2Array([c + Vector2(-32, 48), c + Vector2(-30, -42), c + Vector2(-24, -48), c + Vector2(12, -48), c + Vector2(18, -42), c + Vector2(19, 48)])
			Brush.wash(n, body, Color(0.84, 0.3, 0.26, 0.6))
			body.append_array([body[0], body[1]])
			Brush.line(n, body, 4.5, sp.PENCIL)
			var glass := PackedVector2Array([c + Vector2(-20, -10), c + Vector2(-19, -34), c + Vector2(8, -34), c + Vector2(9, -10), c + Vector2(-20, -10), c + Vector2(-19, -20)])
			Brush.wash(n, glass.slice(0, 4), Color(0.97, 0.965, 0.95, 1.0))
			Brush.line(n, glass, 3.4, sp.PENCIL)
			Brush.strokes(n, PackedVector2Array([c + Vector2(-42, 50), c + Vector2(30, 50), c + Vector2(-13, -16), c + Vector2(-1, -28)]), 4.5, sp.PENCIL)
			Brush.line(n, PackedVector2Array([c + Vector2(19, 4), c + Vector2(29, 5), c + Vector2(31, 14), c + Vector2(32, 30), c + Vector2(39, 35), c + Vector2(46, 28), c + Vector2(45, -14), c + Vector2(42, -26), c + Vector2(30, -38)]), 4.0, sp.PENCIL)
			Brush.strokes(n, PackedVector2Array([c + Vector2(39, -22), c + Vector2(47, -22)]), 6.0, sp.PENCIL)
		"endless":  # a road winding away
			var l := PackedVector2Array()
			var r := PackedVector2Array()
			var mid := PackedVector2Array()
			for k in 25:
				var t := k / 24.0
				var p := c + Vector2(sin(t * 5.2) * lerpf(26.0, 8.0, t), lerpf(54.0, -54.0, t))
				var w := lerpf(26.0, 6.0, t)
				l.append(p - Vector2(w, 0))
				r.append(p + Vector2(w, 0))
				if k % 4 < 2:
					mid.append(p)
			var road := l.duplicate()
			var other := r.duplicate()
			other.reverse()
			road.append_array(other)
			Brush.wash(n, road, Color(0.5, 0.52, 0.58, 0.4))
			Brush.line(n, l, 4.0, sp.PENCIL)
			Brush.line(n, r, 4.0, sp.PENCIL)
			Brush.strokes(n, mid, 3.0, sp.PENCIL)


## The scraps of paper in the corners of the screen, over the pit.
func _scale() -> float:
	return minf(g.view.x / 700.0, g.view.y / 1150.0)


func _corner_back() -> Rect2:
	var k := _scale()
	return Rect2(Vector2(16.0 * k, g._top() + 16.0 * k), Vector2(maxf(236.0, _font().get_string_size(MODES[mode_id()]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 38.0), 148.0) * k)


func _corner(what: String) -> Rect2:
	var k := _scale()
	return Rect2(Vector2(g.view.x - (194.0 if what == "map" else 98.0) * k, g._top() + 18.0 * k), Vector2(82.0, 82.0) * k)


## Over the pit: the way back and what a hold will start, the whole sheet, the settings, each on a torn scrap of paper.
func _draw_label(n: Node2D) -> void:
	var k := _scale()
	for r: Array in [[_corner_back(), 11], [_corner("map"), 12], [_corner("gear"), 13]]:
		_scrap(n, r[0], int(r[1]), k)
	var o := _corner_back().position
	n.draw_set_transform(o, -0.012, Vector2.ONE * k)
	_arrow(n, Vector2(18.0, 34.0))
	_words(n, "modes", Vector2(56.0, 44.0), 30, sp.PENCIL)
	sp._stroke(n, [Vector2(18, 58), Vector2(120, 57), Vector2(214, 59)], 1.2, sp.SOFT, 991)
	_words(n, MODES[mode_id()]["name"], Vector2(18.0, 94.0), 34, RED)
	_words(n, "on the " + String(MAPS[map_i]["short"]) if map_id() == "open_road" else "in the " + String(MAPS[map_i]["short"]), Vector2(18.0, 126.0), 24, sp.PENCIL)
	n.draw_set_transform(_corner("map").get_center(), 0.0, Vector2.ONE * k)
	_map_icon(n, Vector2.ZERO)
	n.draw_set_transform(_corner("gear").get_center(), 0.0, Vector2.ONE * k * 0.92)
	var gear: Vector2 = sp.gear
	sp.gear = Vector2.ZERO
	sp._gear(n)
	sp.gear = gear
	n.draw_set_transform(Vector2.ZERO)


## A torn scrap of paper lying over the picture.
func _scrap(n: Node2D, r: Rect2, sd: int, k: float) -> void:
	var rim := PackedVector2Array()
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for e in 4:
		var a: Vector2 = c[e]
		var b: Vector2 = c[(e + 1) % 4]
		var m := maxi(3, int(a.distance_to(b) / (9.0 * k)))
		for i in m:
			rim.append(a.lerp(b, float(i) / m) + Vector2(sp._n(i + e * 40, sd), sp._n(i + e * 40, sd + 5)) * 2.2 * k)
	for i in 3:
		n.draw_colored_polygon(Transform2D(0.0, Vector2(2.0, 3.0) * k * (i + 1)) * rim, Color(0.1, 0.1, 0.16, 0.08))
	n.draw_colored_polygon(rim, Color(0.985, 0.98, 0.962))
	rim.append(rim[0])
	n.draw_polyline(rim, Color(sp.PENCIL, 0.4), 1.3 * k, true)


## A folded map, with a route and a cross on it.
func _map_icon(n: Node2D, c: Vector2) -> void:
	var x := [-29.0, -10.0, 10.0, 29.0]
	var top := []
	var low := []
	for k in 4:
		var e := -4.0 if k % 2 == 0 else 4.0
		top.append(c + Vector2(x[k], -21.0 + e))
		low.append(c + Vector2(x[k], 19.0 + e))
	var paper := PackedVector2Array(top)
	for k in [3, 2, 1, 0]:
		paper.append(low[k])
	n.draw_colored_polygon(paper, Color(0.98, 0.975, 0.955, 0.9))
	var rim: Array = Array(paper)
	rim.append(paper[0])
	sp._stroke(n, rim, 2.4, sp.PENCIL, 930)
	for k in [1, 2]:
		sp._stroke(n, [top[k], low[k]], 1.6, sp.SOFT, 932 + k)
	sp._stroke(n, [c + Vector2(-21, 11), c + Vector2(-13, 3), c + Vector2(-3, 6), c + Vector2(6, -1)], 1.9, RED, 936)
	sp._stroke(n, [c + Vector2(13, -11), c + Vector2(21, -3)], 2.2, RED, 937)
	sp._stroke(n, [c + Vector2(21, -11), c + Vector2(13, -3)], 2.2, RED, 938)


## Paper over everything round the pit (the road and its street), soft where the pit's asphalt begins; in pieces, so that
## it lies right while the camera leans over.
func _draw_veil(n: Node2D) -> void:
	var tex: Texture2D = g.paper.texture
	var y: float = sp.lot.position.y - sp.EDGE - 30.0
	var x: float = half.x + sp.EDGE + 12.0
	var out := sheet.grow_individual(1500.0, 1500.0, 1500.0, 1200.0)
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var size := tex.get_size()
	var lay := func(r: Rect2, a: Array) -> void:  # a: how solid it is at its four corners
		var nx := maxi(1, ceili(r.size.x / 400.0))
		var ny := maxi(1, ceili(r.size.y / 400.0))
		for j in ny:
			for i in nx:
				for f: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					var u := f / Vector2(nx, ny)
					var p := r.position + r.size * u
					v.append(p)
					uv.append(p / size)
					col.append(Color(1, 1, 1, lerpf(lerpf(a[0], a[1], u.x), lerpf(a[3], a[2], u.x), u.y)))
	lay.call(Rect2(out.position, Vector2(out.size.x, y - out.position.y)), [1.0, 1.0, 1.0, 1.0])
	lay.call(Rect2(-x, y, x * 2.0, 60.0), [1.0, 1.0, 0.0, 0.0])
	for e: float in [-1.0, 1.0]:
		var a := minf(e * x, e * (x + 40.0))
		lay.call(Rect2(a, y + 60.0, 40.0, out.end.y - y - 60.0), [1.0, 0.0, 0.0, 1.0] if e < 0.0 else [0.0, 1.0, 1.0, 0.0])
		lay.call(Rect2(a, y, 40.0, 60.0), [1.0, 1.0, 0.0, 1.0] if e < 0.0 else [1.0, 1.0, 1.0, 0.0])
		lay.call(Rect2(out.position.x if e < 0.0 else x + 40.0, y, out.end.x - x - 40.0, out.end.y - y), [1.0, 1.0, 1.0, 1.0])
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), PackedInt32Array(range(v.size())), v, col, uv, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## The whole sheet, seen from above the desk: the desk round it with a few things left on it, how the light falls on the
## handled paper, the folds between its parts, a note on each with what you chose there.
func _draw_whole(n: Node2D) -> void:
	var see: Vector2 = g.view / all_zoom * 0.5
	var c := sheet.get_center()
	var big := Rect2(c - see * 2.2, see * 4.4)
	for r: Rect2 in [Rect2(big.position, Vector2(big.size.x, sheet.position.y - big.position.y)), Rect2(Vector2(big.position.x, sheet.end.y), Vector2(big.size.x, big.end.y - sheet.end.y)),
			Rect2(Vector2(big.position.x, sheet.position.y), Vector2(sheet.position.x - big.position.x, sheet.size.y)), Rect2(Vector2(sheet.end.x, sheet.position.y), Vector2(big.end.x - sheet.end.x, sheet.size.y))]:
		_lay_on(n, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), DESK, BOARDS, Color.WHITE)
	# its shadow falls the way every shadow does in the drive
	for k in 9:
		var d := Vector2(7.0, 3.4) * (k + 1)
		n.draw_rect(Rect2(sheet.end.x, sheet.position.y + d.y, d.x, sheet.size.y), Color(0.16, 0.1, 0.12, 0.07))
		n.draw_rect(Rect2(sheet.position.x + d.x, sheet.end.y, sheet.size.x, d.y), Color(0.16, 0.1, 0.12, 0.07))
	var hatch := PackedVector2Array()
	for k in int(sheet.size.y / 24.0):
		var y := sheet.position.y + 30.0 + k * 24.0
		hatch.append_array([Vector2(sheet.end.x + 8.0, y + 26.0 + sp._n(k, 43) * 6.0), Vector2(sheet.end.x + 54.0 + sp._n(k, 44) * 12.0, y + sp._n(k, 45) * 5.0)])
	for k in int(sheet.size.x / 24.0):
		var x := sheet.position.x + 34.0 + k * 24.0
		hatch.append_array([Vector2(x, sheet.end.y + 24.0 + sp._n(k, 46) * 6.0), Vector2(x + 22.0, sheet.end.y + 6.0)])
	Brush.strokes(n, hatch, 5.0, Color(0.16, 0.12, 0.14, 0.5))
	var rim := _rag(n)  # (its edge, cut by hand)
	# the light on it: it has been crumpled and folded, and each part leans its own way
	_lay_on(n, PackedVector2Array([sheet.position, Vector2(sheet.end.x, sheet.position.y), sheet.end, Vector2(sheet.position.x, sheet.end.y)]), CREASE, 1500.0, Color(1, 1, 1, 0.46))
	var ys := [sheet.position.y, (at["modes"] as Vector2).y - half.y - sp.GAP * 0.5, (at["home"] as Vector2).y - half.y - sp.GAP * 0.5, sheet.end.y]
	for k in 3:
		for e: float in [0.0, 1.0]:
			var x0 := sheet.position.x if e == 0.0 else c.x
			var x1 := c.x if e == 0.0 else sheet.end.x
			var deep := Color(0.34, 0.27, 0.24, 0.17 if (k + int(e)) % 2 == 0 else 0.05)
			var none := Color(deep, 0.0)
			var lit := Color(1.0, 0.99, 0.95, 0.16)
			n.draw_polygon(PackedVector2Array([Vector2(x0, ys[k]), Vector2(x1, ys[k]), Vector2(x1, ys[k + 1]), Vector2(x0, ys[k + 1])]),
				PackedColorArray([lit, none, deep, none] if (k + int(e)) % 2 == 0 else [none, lit, none, deep]))
	# age: the edges a little browner
	for e: Array in [[sheet.position, Vector2(sheet.end.x, sheet.position.y), Vector2.DOWN], [Vector2(sheet.position.x, sheet.end.y), sheet.end, Vector2.UP], [sheet.position, Vector2(sheet.position.x, sheet.end.y), Vector2.RIGHT], [Vector2(sheet.end.x, sheet.position.y), sheet.end, Vector2.LEFT]]:
		var old := Color(0.66, 0.5, 0.3, 0.2)
		n.draw_polygon(PackedVector2Array([e[0], e[1], e[1] + e[2] * 110.0, e[0] + e[2] * 110.0]), PackedColorArray([old, old, Color(old, 0.0), Color(old, 0.0)]))
	var line := rim.duplicate()
	line.append(rim[0])
	line.append(rim[1])
	Brush.line(n, line, 5.0, Color(sp.PENCIL, 0.8))
	# folded between its parts, and once down the middle: a valley in shade, a worn ridge beside it, ink where it cracked
	_fold(n, Vector2(c.x, sheet.position.y), Vector2(c.x, sheet.end.y), 51)
	for k in [1, 2]:
		_fold(n, Vector2(sheet.position.x, ys[k]), Vector2(sheet.end.x, ys[k]), 52 + k)
		for q in 7:  # worn through a little where two folds cross
			var d := Vector2.from_angle(q * 0.9 + k) * (6.0 + 5.0 * absf(sp._n(q, 47 + k)))
			Brush.strokes(n, PackedVector2Array([Vector2(c.x, ys[k]), Vector2(c.x, ys[k]) + d * 3.2]), 3.0, Color(0.3, 0.24, 0.22, 0.5))
	_dog_ear(n)
	var stain := Vector2(sheet.end.x - 190.0, (at["modes"] as Vector2).y + half.y * 0.62)  # where the cup stood before
	for k in 3:
		sp._stroke(n, sp._circle(stain, 150.0 - k * 5.0, 0.93 + k * 0.04, 2.2 + k * 1.3), 8.0 - k, Color(0.5, 0.32, 0.16, 0.2), 970 + k)
	# what is left on the desk, either side
	var side := see.x - sheet.size.x * 0.5
	var k := clampf(side / 470.0, 0.0, 1.35)
	if k > 0.45:
		var lx := sheet.position.x - side * 0.52
		var rx := sheet.end.x + side * 0.54
		_thing(n, "tin", Vector2(lx, (at["maps"] as Vector2).y + half.y * 0.05), 0.04, 1.02 * k)
		_thing(n, "pencil", Vector2(lx - 30.0 * k, (at["home"] as Vector2).y - half.y * 0.15), 0.1, 1.15 * k)
		_thing(n, "rubber", Vector2(rx, (at["maps"] as Vector2).y - half.y * 0.45), 0.5, 1.0 * k)
		_thing(n, "cup", Vector2(rx, (at["modes"] as Vector2).y - half.y * 0.3), 0.0, 0.74 * k)
		_thing(n, "ink", Vector2(rx, (at["home"] as Vector2).y + half.y * 0.25), 0.12, 0.98 * k)
	_note(n, "maps", 1, "the map", MAPS[map_i]["name"], -0.02)
	_note(n, "modes", 2, "how to play", MODES[mode_id()]["name"], 0.015)
	_note(n, "home", 3, "your car", String(g.CARS[sp.garage.current()]["name"]), -0.012)
	_words(n, "Tap a part to go there.", Vector2(c.x, sheet.position.y + 74.0), 58, SHEET, true)


## A shape covered with a repeating picture, `size` of the sheet for one of it.
func _lay_on(n: Node2D, poly: PackedVector2Array, tex: Texture2D, size: float, col: Color) -> void:
	var uv := PackedVector2Array()
	for p in poly:
		uv.append(p / size)
	n.draw_colored_polygon(poly, col, uv, tex)


## The sheet's edge as scissors left it: a little paper past the straight line, here more and there less. Gives its outline.
func _rag(n: Node2D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var q := [sheet.position, Vector2(sheet.end.x, sheet.position.y), sheet.end, Vector2(sheet.position.x, sheet.end.y)]
	for e in 4:
		var a: Vector2 = q[e]
		var b: Vector2 = q[(e + 1) % 4]
		var o := -(b - a).normalized().orthogonal() * (1.0 if (b - a).orthogonal().dot(sheet.get_center() - a) > 0.0 else -1.0)
		var m := int(a.distance_to(b) / 60.0)
		var was := a
		for i in range(1, m + 1):
			var at_ := a.lerp(b, float(i) / m)
			var p: Vector2 = at_ + o * (0.0 if i == m else 6.0 + 4.0 * sp._n(i, 60 + e) + 4.0 * sin(i * 0.4 + e))
			out.append(was)
			n.draw_primitive(PackedVector2Array([a.lerp(b, (i - 1.0) / m), was, p, at_]), PackedColorArray([Color(0.965, 0.957, 0.935)]), PackedVector2Array())
			was = p
	return out


## A fold from a to b: a valley in shade with a lit, worn ridge beside it, and cracks along it.
func _fold(n: Node2D, a: Vector2, b: Vector2, sd: int) -> void:
	var u := (b - a).normalized()
	var o := u.orthogonal()
	if o.dot(Vector2(0.92, 0.31)) < 0.0:
		o = -o
	for e: Array in [[-1.0, 64.0, Color(0.3, 0.25, 0.26, 0.2)], [1.0, 48.0, Color(1.0, 1.0, 0.98, 0.5)]]:
		var w: Vector2 = o * float(e[0]) * float(e[1])
		var col: Color = e[2]
		n.draw_polygon(PackedVector2Array([a, b, b + w, a + w]), PackedColorArray([col, col, Color(col, 0.0), Color(col, 0.0)]))
	var l := a.distance_to(b)
	var crack := PackedVector2Array()
	var hatch := PackedVector2Array()
	for k in int(l / 46.0):
		var p: Vector2 = a + u * (k * 46.0 + 20.0 * sp._n(k, sd))
		if sp._n(k, sd + 1) > -0.35:
			crack.append_array([p + o * sp._n(k, sd + 2) * 2.0, p + u * (26.0 + 18.0 * sp._n(k, sd + 3)) + o * sp._n(k + 1, sd + 2) * 2.0])
		if sp._n(k, sd + 4) > 0.1:
			hatch.append_array([p - o * 3.0, p - o * (22.0 + 12.0 * sp._n(k, sd + 5)) + u * 12.0])
	Brush.strokes(n, crack, 3.4, Color(0.26, 0.21, 0.22, 0.55))
	Brush.strokes(n, hatch, 2.6, Color(0.26, 0.21, 0.22, 0.3))


## The corner that has been turned over once too often.
func _dog_ear(n: Node2D) -> void:
	var e := sheet.end
	var d := 170.0
	var a := e - Vector2(d, 0.0)
	var b := e - Vector2(0.0, d * 0.86)
	_lay_on(n, PackedVector2Array([a, b, b + Vector2(16, 0), e + Vector2(16, 16), a + Vector2(0, 16)]), DESK, BOARDS, Color.WHITE)
	for k in 6:
		var s := Vector2(8.0, 6.0) * (k + 1)
		n.draw_colored_polygon(PackedVector2Array([a, b, b + s, a + s]), Color(0.16, 0.1, 0.12, 0.09))
	var tip := e - Vector2(d * 0.93, d * 0.8)
	for k in 4:
		n.draw_colored_polygon(PackedVector2Array([a, b, tip - Vector2(6.0, 4.0) * (k + 1)]), Color(0.16, 0.12, 0.14, 0.07))
	n.draw_polygon(PackedVector2Array([a, b, tip]), PackedColorArray([Color(0.87, 0.85, 0.81), Color(0.87, 0.85, 0.81), Color(0.975, 0.97, 0.95)]))
	var h := PackedVector2Array()
	for k in 9:
		var p := a.lerp(b, (k + 0.6) / 9.6)
		h.append_array([p, p.lerp(tip, 0.3 + 0.12 * sp._n(k, 81))])
	Brush.strokes(n, h, 3.0, Color(sp.PENCIL, 0.5))
	Brush.line(n, PackedVector2Array([a, tip, b]), 4.6, Color(sp.PENCIL, 0.9))
	Brush.line(n, PackedVector2Array([a, b]), 4.0, Color(sp.PENCIL, 0.9))


func _thing(n: Node2D, what: String, p: Vector2, ang: float, k: float) -> void:
	var tex: Texture2D = THINGS[what]
	n.draw_set_transform(p, ang, Vector2.ONE * k)
	n.draw_texture(tex, -tex.get_size() * 0.5)
	n.draw_set_transform(Vector2.ZERO)


## A note taped at the top of one of the parts: its number, what is chosen there, and what you chose.
func _note(n: Node2D, part: String, no: int, title: String, choice: String, tilt: float) -> void:
	var font := _font()
	var c: Vector2 = at[part]
	var p := Vector2(c.x, c.y - half.y - 34.0)
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 94).x + 122.0
	var cw := font.get_string_size(choice, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	var hs := Vector2(maxf(maxf(tw, cw) * 0.5 + 60.0, 270.0), 118.0)
	var xf := Transform2D(tilt, p)
	var page := PackedVector2Array([Vector2(-hs.x, -hs.y), Vector2(hs.x, -hs.y + 4), Vector2(hs.x - 3, hs.y), Vector2(-hs.x + 4, hs.y - 3)])
	for k in 4:
		n.draw_colored_polygon(Transform2D(tilt, p + Vector2(-7.0, 11.0) * (0.6 + k * 0.5)) * page, Color(0.1, 0.1, 0.16, 0.08))
	n.draw_colored_polygon(xf * page, Color(0.995, 0.955, 0.74))
	var rim: Array = Array(xf * page)
	rim.append(rim[0])
	sp._stroke(n, rim, 3.4, sp.SOFT, 970 + no)
	n.draw_colored_polygon(Transform2D(tilt - 0.06, xf * Vector2(0, -hs.y)) * PackedVector2Array([Vector2(-84, -21), Vector2(84, -21), Vector2(84, 21), Vector2(-84, 21)]), Color(0.9, 0.9, 0.86, 0.75))
	var o: Vector2 = xf * Vector2(-tw * 0.5 + 40.0, -48.0)
	sp._stroke(n, sp._circle(o, 46.0, 1.12, -0.8), 6.4, RED, 975 + no)
	_words(n, str(no), o + Vector2(0, 26.0), 72, RED, true)
	sp._write_left(n, font, title, xf * Vector2(-tw * 0.5 + 122.0, -17.0), 94, tilt, 980 + no * 4)
	_words(n, choice, xf * Vector2(0, 80.0), 72, RED, true)
