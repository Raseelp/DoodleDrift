extends Node2D
## A small frames-a-second meter at the bottom left, over every page (main.gd puts it on its own top layer). Switched in
## the menu's test switches ("fps meter", the save's dev/fps); drift.gd apply_dev("fps") sets `on`.
## The number is the average of the last half second; the slowest frame in it shows beside it in red when it is long.

static var on := false
var acc := 0.0
var frames := 0
var worst := 0.0
var shown := 0
var shown_worst := 0.0
var last_us := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	visible = on
	var now := Time.get_ticks_usec()  # (real time: the game's delta is scaled in slow motion and the pause)
	var dt := (now - last_us) / 1000000.0 if last_us > 0 else 0.0
	last_us = now if on else 0
	if not on:
		acc = 0.0
		frames = 0
		worst = 0.0
		shown = 0
		queue_redraw()
		return
	if dt <= 0.0:
		return
	acc += dt
	frames += 1
	worst = maxf(worst, dt)
	if acc >= 0.5:
		shown = roundi(frames / acc)
		shown_worst = worst
		acc = 0.0
		frames = 0
		worst = 0.0
		queue_redraw()


func _draw() -> void:
	if shown <= 0:
		return
	var s := "%d fps" % shown
	var y: float = get_viewport_rect().size.y  # (tucked into the bottom corner, under the buttons' edge: a test tool)
	var w := Lino.width(s, 22, true) + 16.0
	var slow := shown_worst > 0.05
	var ms := "%d ms" % roundi(shown_worst * 1000.0)
	var w2 := Lino.width(ms, 20, true) + 12.0 if slow else 0.0
	draw_rect(Rect2(0, y - 30, w + w2, 30), Color(Lino.INK, 0.7))
	Lino.cap(self, s, Vector2(8, y - 8), 22, Lino.PAPER)
	if slow:
		Lino.cap(self, ms, Vector2(8 + w, y - 8), 20, Lino.SOFT_RED)
