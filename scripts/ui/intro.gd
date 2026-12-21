extends Control
## C1, the opening when the app starts (the design's V4.MO.s1): on ink, "Doodle Drift" fills from the left with the film,
## the camera goes in through the "l" until the film is the whole screen, the ink closes over it, and then front.gd tears
## the road open on the home page (its tear). A touch skips it once the letters are full.
## The letters fill with the real loading (the cars made ready behind it), never faster than FILL, and wait if it is slow.
## L1 (the design's V5.MO.l5): a different map each start. The letters hold its pencil picture and its painted one runs in
## from the left with the loading, under a slanted edge; through the "l" the painted map fills the screen, and the home
## page opens on the same map (front.gd slides). `pencil`/`paint` come from setup; without a pencil one, the old grey fill.

const FILL := 1.9
## The opening's map, one after another each start (the home page's pictures start on it too: front.gd SLIDE_MAPS, same order).
## Here, not in front.gd, so the start-up page can show it before the rest of the game is even read (main.gd).
const MAPS := ["city", "airport", "mall", "winter"]
static var boot_map := -1  # the map the start-up page already shows in the letters; -1: none chosen yet


static func next_map() -> int:
	var cfg := ConfigFile.new()
	cfg.load("user://drift.cfg")
	var i := (int(cfg.get_value("ui", "intro_map", -1)) + 1) % MAPS.size()
	cfg.set_value("ui", "intro_map", i)
	cfg.save("user://drift.cfg")
	return i

const HOLD_AT := 0.9  # the fill waits here while the game is still loading
const IN_AT := 2.35  # through the "l"
const IN_LEN := 1.05
const CLOSE_AT := 3.9  # the ink closes
const CLOSE_LEN := 0.4

var front: Control
var t := 0.0
var fill := 0.0
var dots: Node2D  # the start-up page's pulsing dots (no front only)
var dots_t := 0.0
var mask: Node2D  # the letters; what is under it shows only through them
var film_in: TextureRect  # the film, inside the letters
var grey: ColorRect  # the part of the letters not filled yet (no pencil picture: the old C1)
var pencil: Texture2D  # L1: the map in pencil, and in paint
var paint: Texture2D
var pic: Node2D  # L1: both, inside the letters (drawn in screen space)
var film_full: TextureRect  # the film on the whole screen, after the "l"
var shut: Control  # the ink closing
var z1 := 0.0
var z2 := 0.0
var at := Vector2.ZERO  # where the words start
var l_at := Vector2.ZERO  # the middle of the "l"
var swooshed := false


func setup(f: Control, film: Texture2D, pencil_pic: Texture2D = null, still_size := Vector2.ZERO) -> void:
	pencil = pencil_pic
	paint = film
	front = f
	size = f.size if f != null else still_size  # (no front: only its first frame, still, on the start-up page: main.gd)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Lino.INK
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	z1 = Lino.fit("Doodle", 300, size.x - 60)
	z2 = z1 * 1.04
	var w1 := Lino.width("Doodle", z1)
	at = Vector2((size.x - w1) / 2.0, size.y * 0.5 + (z1 * 0.74 - z2 * 0.9) / 2.0)  # (the two words as one block, in the middle: "Doodle"'s capitals to "Drift"'s line)
	l_at = at + Vector2(Lino.width("Dood", z1) + Lino.width("l", z1) * 0.5, -z1 * 0.32)
	mask = Node2D.new()
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.draw.connect(_letters)
	add_child(mask)
	film_in = TextureRect.new()
	film_in.texture = film
	film_in.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	film_in.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	film_in.size = size
	film_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(film_in)
	if pencil != null:
		film_in.visible = false
		pic = Node2D.new()
		pic.draw.connect(_pics)
		mask.add_child(pic)
	grey = ColorRect.new()
	grey.visible = pencil == null
	grey.color = Color("4a4750")
	grey.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(grey)
	film_full = film_in.duplicate()
	film_full.visible = false
	add_child(film_full)
	shut = Control.new()
	shut.size = size
	shut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shut.draw.connect(_shut)
	add_child(shut)
	if f == null:
		dots = Node2D.new()
		dots.draw.connect(_dots)
		add_child(dots)
	_lay()


## Under the words on the start-up page: three dots pulsing one after another, while the game is read.
func _dots() -> void:
	var k := size.x / 720.0
	var y := at.y + z2 * 0.9 + z2 * 0.42
	var come := smoothstep(0.0, 0.4, dots_t)  # (they fade in, not pop)
	for i in 3:
		var p := 0.5 + 0.5 * sin(dots_t * TAU * 0.8 - i * 0.9)
		dots.draw_circle(Vector2(size.x * 0.5 + (i - 1) * 30.0 * k, y), (5.0 + 2.0 * p) * k, Color(Lino.PAPER, (0.25 + 0.65 * p) * come), true, -1.0, true)


func _letters() -> void:
	Lino.text(mask, "Doodle", at, z1, Color.WHITE)
	Lino.text(mask, "Drift", at + Vector2(0, z2 * 0.9), z2, Color.WHITE)


## L1: the pencil map, and the painted one under a slanted edge that runs right as it loads.
func _pics() -> void:
	var r := cover(pencil, size)
	pic.draw_texture_rect(pencil, r, false)
	var x := lerpf(-20.0, size.x + 40.0, fill)
	if fill <= 0.0:
		return
	var pts := PackedVector2Array([Vector2(-20, -20), Vector2(x + 26.0, -20), Vector2(maxf(-19.0, x - 26.0), size.y + 20.0), Vector2(-20, size.y + 20.0)])
	var uvs := PackedVector2Array()
	for q in pts:
		uvs.append((q - r.position) / r.size)
	pic.draw_colored_polygon(pts, Color.WHITE, uvs, paint)


## Where a picture lies to cover the screen, its middle in the middle (as STRETCH_KEEP_ASPECT_COVERED).
static func cover(tex: Texture2D, v: Vector2) -> Rect2:
	var ts := tex.get_size()
	var sc := maxf(v.x / ts.x, v.y / ts.y)
	return Rect2((v - ts * sc) / 2.0, ts * sc)


func _shut() -> void:
	var u := Lino.out3(clampf((t - CLOSE_AT) / CLOSE_LEN, 0.0, 1.0))
	if u <= 0.0:
		return
	var h := size.y * 0.5 * u
	shut.draw_rect(Rect2(0, 0, size.x, h), Lino.INK)
	shut.draw_rect(Rect2(0, size.y - h, size.x, h), Lino.INK)


func _process(delta: float) -> void:
	if front == null:  # (the start-up page's letters while the game is read: only the dots move; the opening proper takes over)
		dots_t += delta
		dots.queue_redraw()
		return
	size = front.size
	if fill < 1.0:
		var gs: GDScript = load("res://scripts/garage.gd")
		var gr: RefCounted = front.sp.garage if front.sp != null else null
		var ready: float = 1.0 if not gs.started else gs.boot_progress(gr)  # (the real loading: the letters wait for it)
		if front.live != null:  # (and the city that is to be shown live behind the home page: live_home.gd)
			ready = minf(ready, front.live.progress())
		# (a steady fill whatever the loading does in steps; it eases into HOLD_AT and waits there until all is loaded)
		var cap := 1.0 if ready >= 1.0 else HOLD_AT
		var speed := 1.0 / FILL
		if cap < 1.0:
			speed *= clampf((cap - fill) / 0.2, 0.0, 1.0)
		fill = minf(cap, fill + minf(delta, 1.0 / 20.0) * speed)  # (a long frame does not jump it on)
		t = fill * FILL
	else:
		t += delta
	if t >= IN_AT and not swooshed:
		swooshed = true
		Sfx.ui("swoosh", -6.0, 0.8)
	_lay()
	if t >= CLOSE_AT + CLOSE_LEN or pencil != null and t >= IN_AT + IN_LEN:  # (L1: no closing ink; the home page's sheets come in over the picture)
		front.end_intro(false)


func _lay() -> void:
	var u := clampf((t - IN_AT) / IN_LEN, 0.0, 1.0)
	var s := exp(log(70.0) * u * u * u)  # (slow, then fast: the stem of the "l" fills the screen)
	mask.transform = Transform2D(0.0, Vector2(s, s), 0.0, l_at - l_at * s)
	var inv := mask.transform.affine_inverse()
	film_in.position = inv * Vector2.ZERO
	film_in.scale = Vector2.ONE / s
	if pic != null:
		pic.transform = inv
		pic.queue_redraw()
	var x0 := at.x - 10.0 + (size.x - 2.0 * at.x + 20.0) * fill
	grey.position = Vector2(x0, 0)
	grey.size = Vector2(size.x * 2.0, size.y)
	var full := u >= 1.0
	mask.visible = not full
	film_full.visible = full and t < CLOSE_AT + CLOSE_LEN
	if pencil != null and u > 0.88:  # (L1: the true picture fades over the last of the zoom, which the clip draws a little off, so
		film_full.visible = true  # the home page takes over from the very same picture)
		film_full.modulate.a = clampf((u - 0.88) / 0.1, 0.0, 1.0)
	film_full.size = size
	shut.queue_redraw()


func _gui_input(e: InputEvent) -> void:
	accept_event()
	if front == null:
		return
	if e is InputEventScreenTouch and e.pressed and fill >= 1.0:
		front.end_intro(true)
