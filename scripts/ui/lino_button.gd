class_name LinoButton
extends Control
## One way for every button of the Linocut look (docs/redesign-plan.md, part 1): what is pressed, its sound, its size
## for a thumb. A tap presses it on release (a finger that slides off doesn't). With hold_time > 0 it has to be held:
## it fills from the left while held and presses when full; letting go early empties it again.

signal pressed

var label := ""
var color := Lino.INK
var icon_kind := ""  # drawn instead of the word
var hold_ring := false  # the ring before the word ("hold to start")
var hold_time := 0.0
var locked := false  # a dull knock instead of the press
var seed_ := 4
var size_z := 0.0  # letter size (0: 60 % of the height)
var sound := "ui/tap"
var sound_db := -12.0
var enabled := true

var _down := false
var _inside := false
var _fill := 0.0
var _press_t := 0.0  # a short sink after a press


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


static func make(t: String, col := Lino.INK, sz := Vector2(528, 150)) -> LinoButton:
	var b := LinoButton.new()
	b.label = t
	b.color = col
	b.size = sz
	b.custom_minimum_size = sz
	return b


func _process(delta: float) -> void:
	var busy := false
	if hold_time > 0.0:
		var want := 1.0 if (_down and _inside and enabled and not locked) else 0.0
		var was := _fill
		_fill = move_toward(_fill, want, delta / (hold_time if want > 0.0 else 0.25))
		busy = _fill != was
		if _fill >= 1.0 and _down:
			_down = false
			_fire()
	if _press_t > 0.0:
		_press_t = maxf(0.0, _press_t - delta)
		busy = true
	if busy:
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if not enabled:
		return
	var pressed_now := false
	var released := false
	var pos := Vector2.ZERO
	if e is InputEventScreenTouch:
		pressed_now = e.pressed
		released = not e.pressed
		pos = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pressed_now = e.pressed
		released = not e.pressed
		pos = e.position
	elif e is InputEventScreenDrag or e is InputEventMouseMotion:
		_inside = Rect2(Vector2.ZERO, size).grow(24).has_point(e.position)
		return
	else:
		return
	accept_event()
	if pressed_now:
		_down = true
		_inside = true
		queue_redraw()
	elif released and _down:
		_down = false
		_inside = Rect2(Vector2.ZERO, size).grow(24).has_point(pos)
		if hold_time <= 0.0 and _inside:
			_fire()
		queue_redraw()


func _fire() -> void:
	if locked:
		Sfx.ui("ui/reject", -12.0)
		Game.vibrate(12)
		_press_t = 0.12
		queue_redraw()
		return
	if sound != "":
		Sfx.ui(sound, sound_db, randf_range(0.95, 1.05))
	Game.vibrate(8)
	_press_t = 0.12
	_fill = 0.0
	queue_redraw()
	pressed.emit()


## Pressed from outside (the phone's back button, a key).
func press() -> void:
	_fire()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var sink := 3.0 * (_press_t / 0.12) + (2.0 if _down and hold_time <= 0.0 else 0.0)
	r.position.y += sink
	var o := {"c": color, "s": seed_, "hold": hold_ring, "fill": _fill}
	if size_z > 0.0:
		o["z"] = size_z
	if icon_kind != "":
		o["icon"] = icon_kind
	Lino.button(self, r, label, o)
