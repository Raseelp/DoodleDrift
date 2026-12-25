extends Control
## The loading page after "drive" (on the map's cover, city_map.gd): the opening's "Doodle Drift" letters
## (intro.gd, still), holding the chosen map in pencil, its painted picture running in from the left as the map is
## drawn behind it (the host's _laid()), and the opening's pulsing dots. It shows and fades with the cover.
## Switch: city_map.gd MAP_LOAD (false: the old pencil line on paper).

const Intro = preload("res://scripts/ui/intro.gd")
const HOLD_AT := 0.9  # the fill waits here while the map is still being drawn
const FILL := 1.2  # s for a steady fill from empty to full, at the least
const REST := 0.35  # s for the last part, once all is drawn
const CREEP_TO := 0.97  # waiting at HOLD_AT, it creeps on towards this

var host: Node  # the map (timed_map.gd): _laid(), first, fade_rect
var page: Control  # the letters
var fill := 0.0
var held := false  # all drawn: the rest fills
var pct: Node2D
static var on_from := [0.0, 0.0]  # where go_page.gd leaves off: how full, and its dots


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = get_viewport_rect().size
	var id: String = String(host._lines()) if host.has_method("_lines") else String(host.event).get_slice("_", 0)  # (a map's own name: its event is "run" on the timed laps)
	if id not in Intro.MAPS:
		id = "city"
	page = Intro.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	page.setup(null, load("res://art/ui/home/s_%s.webp" % id), load("res://art/ui/home/p_%s.webp" % id), size)
	_no_touch(page)
	fill = on_from[0]
	page.fill = fill
	page._lay()
	page.dots_t = on_from[1]
	on_from = [0.0, 0.0]
	pct = Node2D.new()
	pct.draw.connect(_pct)
	add_child(pct)


func _no_touch(n: Node) -> void:  # (the cover lets touches through to the map: "hold to start")
	for c in n.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_no_touch(c)


func _process(delta: float) -> void:
	if not host.first:  # (driving: never shown again on this map: gone, with its pictures)
		queue_free()
		set_process(false)
		return
	var cover: ColorRect = host.fade_rect
	modulate.a = cover.color.a if host.first else 0.0
	visible = modulate.a > 0.0
	page.set_process(visible)  # (hidden behind "hold to start": its dots stop)
	if not visible:
		return
	# the fill follows how much of the map is really drawn, up to HOLD_AT, smoothly (never faster than FILL);
	# at HOLD_AT it creeps on slowly while the drawing goes on; when all is drawn the rest fills quickly, and only
	# then does the cover lift (the map's ready_t is held at nought until the fill is full)
	var done := float(host._laid()) >= 1.0 or float(host.ready_t) > 0.0 or held  # (ready_t: all drawn; city_land.got() stops at 0.9)
	if done:
		held = true
		fill = minf(1.0, fill + minf(delta, 1.0 / 20.0) / REST)
	else:
		var goal := HOLD_AT * clampf(float(host._laid()) / 0.9, 0.0, 1.0)
		if fill < goal:
			fill = minf(goal, fill + minf(delta, 1.0 / 20.0) / FILL)
		elif fill >= HOLD_AT - 0.005:
			fill = minf(CREEP_TO, fill + (CREEP_TO - fill) * minf(delta, 1.0 / 20.0) * 0.25)  # (slower and slower, never full)
	if fill < 1.0 and host.first:
		host.ready_t = 0.0
	page.fill = fill
	page._lay()
	pct.queue_redraw()


## The percentage, under the dots.
func _pct() -> void:
	percent(pct, page, fill)


static func percent(n: Node2D, letters: Control, full: float) -> void:
	var k: float = letters.size.x / 720.0
	var y: float = letters.at.y + letters.z2 * 0.9 + letters.z2 * 0.42 + 52.0 * k
	Lino.cap(n, "%d%%" % floori(full * 100.0), Vector2(letters.size.x * 0.5, y), 26.0 * k, Lino.PALE, 0)
