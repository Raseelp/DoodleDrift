extends Node2D
## A small frames-a-second meter at the bottom left, over every page (main.gd puts it on its own top layer). Switched in
## the menu's test switches ("fps meter", the save's dev/fps); drift.gd apply_dev("fps") sets `on`.
## The number is the average of the last half second; the slowest frame in it shows beside it in red when it is long.

static var on := false
## Section timings for the frame report (a test tool): begin() at the start of a section of work, end(name) after
## it; the totals are averaged and printed with the report. Nothing is timed while the meter is off.
static var parts := {}
static var peaks := {}  # the longest single time of each, in the half second
static var _t0 := 0


static func begin() -> void:
	if on:
		_t0 = Time.get_ticks_usec()


static func end(name: String) -> void:
	if on:
		var now := Time.get_ticks_usec()
		parts[name] = float(parts.get(name, 0.0)) + float(now - _t0)
		peaks[name] = maxf(float(peaks.get(name, 0.0)), float(now - _t0))
		_t0 = now
var acc := 0.0
var frames := 0
var worst := 0.0
var shown := 0
var shown_worst := 0.0
var last_us := 0
var proc := 0.0  # the frame report, averaged over the same half second: script time (s),
var calls := 0.0  # draw calls,
var items := 0.0  # and things drawn, a frame
var rep := ""
var rcpu := 0.0  # the engine's own timings (ms a frame summed): sending the drawing, the graphics chip, and setting up
var rgpu := 0.0
var setup := 0.0


var first_us := 0  # when this frame's scripts began (this node goes first, `tail` last)
static var THREADED: bool = int(ProjectSettings.get_setting("rendering/driver/threads/thread_model", 1)) == 2
var rep2 := ""  # the frame report's second line: the engine's drawing time and the dearest parts (ms)
var span := 0.0  # all the frame's _process, summed over the half second (us)
var tail := Node.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000000
	tail.process_priority = 1000000
	tail.process_mode = Node.PROCESS_MODE_ALWAYS
	tail.set_script(_TAIL)
	tail.set("meter", self)
	add_child(tail)


const _TAIL := preload("res://scripts/ui/fps_tail.gd")


var _measuring := false


## The screen, and the driven world's own picture under it (graphics.gd).
func _views() -> Array[RID]:
	var all: Array[RID] = [get_viewport().get_viewport_rid()]
	var sharp = preload("res://scripts/graphics.gd").it
	if sharp != null and (sharp.low or not on):
		all.append(sharp.sub.get_viewport_rid())
	return all


func _process(_delta: float) -> void:
	visible = on
	if _measuring != on:  # (the engine times its drawing only while the meter shows: it costs a little each frame)
		_measuring = on
		for v in _views():
			RenderingServer.viewport_set_measure_render_time(v, on)
	first_us = Time.get_ticks_usec()
	var now := first_us  # (real time: the game's delta is scaled in slow motion and the pause)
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
	proc += Performance.get_monitor(Performance.TIME_PROCESS)
	if not THREADED:  # (with the drawing on its own thread, asking it makes the game wait for it: not asked then)
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		items += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		for v in _views():
			rcpu += RenderingServer.viewport_get_measured_render_time_cpu(v)
			rgpu += RenderingServer.viewport_get_measured_render_time_gpu(v)
		setup += RenderingServer.get_frame_setup_time_cpu()
	if acc >= 0.5:
		shown = roundi(frames / acc)
		shown_worst = worst
		rep = "scripts %.1f ms  " % (span / frames / 1000.0) + "proc %.1f ms  draws %d  items %d" % [proc / frames * 1000.0, roundi(calls / frames), roundi(items / frames)]
		print("FPSENG render-cpu %.1f ms  gpu %.1f ms  setup %.1f ms" % [rcpu / frames, rgpu / frames, setup / frames])
		rep2 = "render %.1f" % (rcpu / frames)
		rcpu = 0.0
		rgpu = 0.0
		setup = 0.0
		print("FPSREP %d fps  worst %d ms  %s  nodes %d" % [shown, roundi(worst * 1000.0), rep, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		if not parts.is_empty():
			var keys := parts.keys()
			keys.sort_custom(func(x, y): return float(parts[x]) > float(parts[y]))
			var line := "FPSPARTS"
			var dsum := 0.0  # (all drawing callbacks together, and all the rest)
			var osum := 0.0
			for k in keys:
				if String(k).begins_with("draw:"):
					dsum += float(parts[k])
				else:
					osum += float(parts[k])
			line += "  [draws %.2f others %.2f]" % [dsum / frames / 1000.0, osum / frames / 1000.0]
			for k in keys.slice(0, 24):
				line += "  %s %.2f" % [k, float(parts[k]) / frames / 1000.0]
			for k in keys.slice(0, 6):  # (on screen too: Android sometimes drops the printed lines)
				rep2 += "  %s %.1f" % [String(k).trim_prefix("draw:").left(10), float(parts[k]) / frames / 1000.0]
			print(line)
			var pk := peaks.keys()
			pk.sort_custom(func(x, y): return float(peaks[x]) > float(peaks[y]))
			var line2 := "FPSPEAKS"
			for k in pk.slice(0, 8):
				line2 += "  %s %.1f" % [k, float(peaks[k]) / 1000.0]
			print(line2)
			parts.clear()
			peaks.clear()
		span = 0.0
		proc = 0.0
		calls = 0.0
		items = 0.0
		acc = 0.0
		frames = 0
		worst = 0.0
		queue_redraw()


func _draw() -> void:
	if shown <= 0:
		return
	draw_set_transform(Vector2(48, -64))  # (in from the rounded corner and a screen guard's edge)
	var s := "%d fps" % shown
	var y: float = get_viewport_rect().size.y  # (tucked into the bottom corner, under the buttons' edge: a test tool)
	var w := Lino.width(s, 22, true) + 16.0
	var slow := shown_worst > 0.05
	var ms := "%d ms" % roundi(shown_worst * 1000.0)
	var w2 := Lino.width(ms, 20, true) + 12.0 if slow else 0.0
	draw_rect(Rect2(0, y - 30, w + w2, 30), Color(Lino.INK, 0.7))
	if rep != "":  # (the frame report above it: what a frame costs)
		var w3 := Lino.width(rep, 18, true) + 16.0
		draw_rect(Rect2(0, y - 56, w3, 26), Color(Lino.INK, 0.7))
		Lino.cap(self, rep, Vector2(8, y - 36), 18, Lino.PAPER)
	if rep2 != "":
		var w4 := Lino.width(rep2, 18, true) + 16.0
		draw_rect(Rect2(0, y - 82, w4, 26), Color(Lino.INK, 0.7))
		Lino.cap(self, rep2, Vector2(8, y - 62), 18, Lino.PAPER)
	Lino.cap(self, s, Vector2(8, y - 8), 22, Lino.PAPER)
	if slow:
		Lino.cap(self, ms, Vector2(8 + w, y - 8), 20, Lino.SOFT_RED)
