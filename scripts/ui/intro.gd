extends Control
## C1, the opening when the app starts (the design's V4.MO.s1): on ink, "Doodle Drift" fills from the left with the film,
## the camera goes in through the "l" until the film is the whole screen, the ink closes over it, and then front.gd tears
## the road open on the home page (its tear). A touch skips it once the letters are full.
## The letters fill as the frames come: a slow first second (shaders, the pit being laid) holds the fill instead of
## skipping it, so it does not finish before the game is ready to be seen.

const FILL := 1.9
const IN_AT := 2.35  # through the "l"
const IN_LEN := 1.05
const CLOSE_AT := 3.9  # the ink closes
const CLOSE_LEN := 0.4

var front: Control
var t := 0.0
var fill := 0.0
var mask: Node2D  # the letters; what is under it shows only through them
var film_in: TextureRect  # the film, inside the letters
var grey: ColorRect  # the part of the letters not filled yet
var film_full: TextureRect  # the film on the whole screen, after the "l"
var shut: Control  # the ink closing
var z1 := 0.0
var z2 := 0.0
var at := Vector2.ZERO  # where the words start
var l_at := Vector2.ZERO  # the middle of the "l"
var swooshed := false


func setup(f: Control, film: Texture2D) -> void:
	front = f
	size = f.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Lino.INK
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	z1 = Lino.fit("Doodle", 300, size.x - 60)
	z2 = z1 * 1.04
	var w1 := Lino.width("Doodle", z1)
	at = Vector2((size.x - w1) / 2.0, size.y * 0.36)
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
	grey = ColorRect.new()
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
	_lay()


func _letters() -> void:
	Lino.text(mask, "Doodle", at, z1, Color.WHITE)
	Lino.text(mask, "Drift", at + Vector2(0, z2 * 0.9), z2, Color.WHITE)


func _shut() -> void:
	var u := Lino.out3(clampf((t - CLOSE_AT) / CLOSE_LEN, 0.0, 1.0))
	if u <= 0.0:
		return
	var h := size.y * 0.5 * u
	shut.draw_rect(Rect2(0, 0, size.x, h), Lino.INK)
	shut.draw_rect(Rect2(0, size.y - h, size.x, h), Lino.INK)


func _process(delta: float) -> void:
	size = front.size
	if fill < 1.0:
		fill = minf(1.0, fill + minf(delta, 1.0 / 30.0) / FILL)  # (a long frame does not jump it on)
		t = fill * FILL
	else:
		t += delta
	if t >= IN_AT and not swooshed:
		swooshed = true
		Sfx.ui("swoosh", -6.0, 0.8)
	_lay()
	if t >= CLOSE_AT + CLOSE_LEN:
		front.end_intro(false)


func _lay() -> void:
	var u := clampf((t - IN_AT) / IN_LEN, 0.0, 1.0)
	var s := exp(log(70.0) * u * u * u)  # (slow, then fast: the stem of the "l" fills the screen)
	mask.transform = Transform2D(0.0, Vector2(s, s), 0.0, l_at - l_at * s)
	var inv := mask.transform.affine_inverse()
	film_in.position = inv * Vector2.ZERO
	film_in.scale = Vector2.ONE / s
	var x0 := at.x - 10.0 + (size.x - 2.0 * at.x + 20.0) * fill
	grey.position = Vector2(x0, 0)
	grey.size = Vector2(size.x * 2.0, size.y)
	var full := u >= 1.0
	mask.visible = not full
	film_full.visible = full and t < CLOSE_AT + CLOSE_LEN
	film_full.size = size
	shut.queue_redraw()


func _gui_input(e: InputEvent) -> void:
	accept_event()
	if e is InputEventScreenTouch and e.pressed and fill >= 1.0:
		front.end_intro(true)
