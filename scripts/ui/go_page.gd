extends Control
## The loading page the moment a button that loads is tapped (main.gd _with_page). What the button opens is read and made behind it;
## before, the page with the button stood still until all of that was done. It looks as map_load.gd does, which goes on from it on the
## maps with laps; everywhere else it fades when what was asked for is there.
## Switch: main.gd AT_ONCE.

const Intro = preload("res://scripts/ui/intro.gd")
const MapLoad = preload("res://scripts/ui/map_load.gd")
const PICS := {"rush": "rush_run", "chase": "chase", "getaway": "chase", "endless": "open_road"}  # (these have no pencil picture: the letters fill from grey)
const FADE := 0.35
const SLICE := 12000  # microseconds of reading a frame

var what := ""  # the map ("city", "rush" ..)
var whole := false  # nothing to be read, so nothing to count: the letters are full, and only the dots go
var most := 0.85  # how full the letters are when all is read
var page: Control
var pct: Node2D
var fill := 0.0
var goal := 0.0
var going := -1.0  # s since it began to fade
var last := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP  # (nothing under it can be tapped meanwhile)
	size = get_viewport_rect().size
	page = Intro.new()
	add_child(page)
	if what in Intro.MAPS and not whole:
		page.setup(null, null, load("res://art/ui/home/p_%s.webp" % what), size)
	else:
		page.setup(null, load("res://art/ui/home/s_%s.webp" % what if what in Intro.MAPS else "res://art/ui/maps/m_%s.webp" % PICS.get(what, "open_road")), null, size)
	if whole:
		fill = 1.0
		goal = 1.0
		page.fill = 1.0
		page._lay()
	page.set_process(false)  # (its dots go by the real clock here)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pct = Node2D.new()
	pct.draw.connect(func() -> void: MapLoad.percent(pct, page, fill))
	pct.visible = not whole
	add_child(pct)
	last = Time.get_ticks_usec()


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf(0.05, (now - last) / 1000000.0)
	last = now
	page.dots_t += dt
	page.dots.queue_redraw()
	fill = move_toward(fill, goal, dt * (4.0 if going >= 0.0 else 1.2))
	page.fill = fill
	page._lay()
	pct.queue_redraw()
	if going >= 0.0:
		going += dt
		modulate.a = 1.0 - smoothstep(0.0, FADE, going)
		if going >= FADE:
			get_parent().queue_free()


## Reads what is needed, a few pieces a frame, so that the dots go on. What it gives back is to be held until it is used.
func read(list: Array) -> Array:
	var keep: Array = []
	if what in Intro.MAPS and not whole:
		page.paint = load("res://art/ui/home/s_%s.webp" % what)
	var from := Time.get_ticks_usec()
	for k in list.size():
		if ResourceLoader.exists(list[k]):
			keep.append(load(list[k]))
		goal = most * (k + 1.0) / list.size()
		if Time.get_ticks_usec() - from > SLICE:
			await get_tree().process_frame
			from = Time.get_ticks_usec()
	return keep


func leave() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal = 1.0
	going = 0.0
