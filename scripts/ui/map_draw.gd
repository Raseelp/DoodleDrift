extends RefCounted
## A map drawing itself the first time its page is open (the design's V5.MO.t4, made simpler): its first tool draws the
## lines from left to right, then each of the others lays its colour over one band of it, the tool riding the edge; then the
## name turns gold. A touch finishes it smoothly in RUSH s (V5.MO.t6): the finished picture runs down over what is there.

const TOOLS := {"city": ["pen", "brush"], "airport": ["pen", "red", "marker"], "mall": ["brush", "brush"],
	"winter": ["blue", "green", "light", "red", "yellow"], "open_road": ["pen"]}
const LINE := 1.4  # s the lines take
const COLOUR := 3.0  # s all the colour takes, shared between its tools
const RUSH := 0.7
const GOLD := 0.5

var id := ""
var t := 0.0
var rush := -1.0
var gold := 0.0
var done := false
var lines: Texture2D
var full: Texture2D
var tools: Array[Texture2D] = []


func _init(map: String) -> void:
	id = map
	lines = load("res://art/ui/maps/ln_%s.webp" % map)
	full = load("res://art/ui/maps/m_%s.webp" % map)
	for k: String in TOOLS.get(map, ["pen"]):
		var f := "res://art/ui/maps/t_%s_%s.webp" % ["open" if map == "open_road" else map, k]
		if ResourceLoader.exists(f):
			tools.append(load(f))


func _bands() -> int:
	return maxi(1, tools.size() - 1)


func _end() -> float:
	return LINE + COLOUR


func step(delta: float) -> void:
	if rush >= 0.0:
		rush += delta
	else:
		t += delta
	var finished := t >= _end() or rush >= RUSH
	if finished:
		gold = minf(1.0, gold + delta / GOLD)
		if gold >= 1.0:
			done = true


func hurry() -> void:
	if rush < 0.0 and t < _end():
		rush = 0.0


func draw(ci: CanvasItem, r: Rect2) -> void:
	var w := float(full.get_width())
	var h := float(full.get_height())
	var k := r.size.x / w
	var tool_at := Vector2(-1, -1)
	var tool_i := 0
	# the lines
	var u := clampf(t / LINE, 0.0, 1.0)
	_reveal(ci, lines, r, Rect2(0, 0, w, h), u, false)
	if u < 1.0:
		tool_at = r.position + Vector2(u * r.size.x, r.size.y * (0.5 + 0.3 * sin(t * 9.0)))
	# the colour, a band for each tool after the first (all of it with one tool)
	var n := _bands()
	var each := COLOUR / n
	for i in n:
		var ui := clampf((t - LINE - i * each) / each, 0.0, 1.0)
		if ui <= 0.0:
			continue
		var src := Rect2(0, h * i / n, w, h / n)
		var dst := Rect2(r.position + src.position * k, src.size * k)
		_reveal(ci, full, dst, src, ui, i % 2 == 1)
		if ui < 1.0:
			var fx := ui if i % 2 == 0 else 1.0 - ui
			tool_at = dst.position + Vector2(fx * dst.size.x, dst.size.y * (0.5 + 0.35 * sin(t * 11.0)))
			tool_i = mini(i + (1 if tools.size() > 1 else 0), tools.size() - 1)
	# a touch: the finished picture runs down over it, soft edged
	if rush >= 0.0:
		var q := clampf(rush / RUSH, 0.0, 1.0)
		var y := q * (r.size.y + 40.0)
		for s in 4:
			var yy := maxf(0.0, y - s * 10.0)
			if yy <= 0.0:
				continue
			ci.draw_texture_rect_region(full, Rect2(r.position, Vector2(r.size.x, minf(yy, r.size.y))), Rect2(0, 0, w, minf(yy, r.size.y) / k), Color(1, 1, 1, 0.25 + 0.25 * s))
		if q < 1.0 and tool_at.x >= 0.0:
			tool_at = tool_at.lerp(r.end + Vector2(40, 40), q)
	if tool_at.x >= 0.0 and not tools.is_empty() and (rush < 0.0 or rush < RUSH):
		var tex := tools[tool_i]
		var s := r.size.x * 0.6 / tex.get_width()
		ci.draw_set_transform(tool_at, deg_to_rad(-28.0), Vector2(s, s))
		ci.draw_texture(tex, Vector2(0, -tex.get_height() * 0.5), Color(0, 0, 0, 0.2))  # (its shadow)
		ci.draw_texture(tex, Vector2(-6, -tex.get_height() * 0.5 - 12))
		ci.draw_set_transform(Vector2.ZERO)


## Part of a picture, uncovered from one side to u (0-1), with a soft edge.
func _reveal(ci: CanvasItem, tex: Texture2D, dst: Rect2, src: Rect2, u: float, from_right: bool) -> void:
	if u >= 1.0:
		ci.draw_texture_rect_region(tex, dst, src)
		return
	for s in 3:
		var f := clampf(u - s * 0.02, 0.0, 1.0)
		if f <= 0.0:
			continue
		var sw := src.size.x * f
		var dw := dst.size.x * f
		var sr := Rect2(src.position.x + (src.size.x - sw if from_right else 0.0), src.position.y, sw, src.size.y)
		var dr := Rect2(dst.position.x + (dst.size.x - dw if from_right else 0.0), dst.position.y, dw, dst.size.y)
		ci.draw_texture_rect_region(tex, dr, sr, Color(1, 1, 1, 0.4 + 0.3 * s))
