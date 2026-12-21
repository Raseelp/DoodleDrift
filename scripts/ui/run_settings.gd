extends Control
## Settings from the pause and the end of a run (pause_note.gd): the menu's settings page (front.gd _settings), with
## only what can change mid-run: sound, music, vibration, the track, the camera height and the graphics. Each is
## saved as the menu saves it and put in at once (Game.set_setting, the game's apply_dev). "done" goes back.
## Switch: pause_note.gd RUN_SETTINGS (false: no settings button on those pages).

var g: Node  # drift.gd, or a map built on it
var hits: Array = []  # [Rect2, Callable]
var t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	t += delta
	if t < 0.3:
		queue_redraw()


func _cfg() -> ConfigFile:
	return g._load()


func _put(key: String, value: Variant) -> void:
	var cfg := _cfg()
	cfg.set_value("dev", key, value)
	cfg.save(g.SAVE)
	var keep: float = g.depth.strength
	g.apply_dev(key, value)
	if key == "depth" and "lap_on" in g:
		g.depth.strength = keep  # (the maps always stand up (city_map.gd _ready): "off" there only sets the height, as from the menu)
	queue_redraw()


func _tap() -> void:
	Sfx.tap()


func _draw() -> void:
	hits.clear()
	var v := size
	var a := smoothstep(0.0, 0.2, t)
	var top := Lino.safe_top(self)
	var bottom := v.y - Lino.safe_bottom(self)
	draw_rect(Rect2(Vector2.ZERO, v), Color(Lino.PAPER, a))
	if a < 1.0:
		modulate.a = a
	else:
		modulate.a = 1.0
	Lino.text(self, "settings", Vector2(28, top + 104), 84, Lino.INK)
	var cfg := _cfg()
	var y := top + 150.0
	var rh := 84.0
	var rows := [["sound", "sound"], ["music", "music"], ["vibration", "vibration"], ["track", "music_pick"], ["camera height", "depth"], ["graphics", "graphics"]]
	for e: Array in rows:
		var r := Rect2(24, y, v.x - 48, rh)
		Lino.text(self, e[0], Vector2(28, y + 54), 40, Lino.INK)
		draw_rect(Rect2(24, y + rh - 3, v.x - 48, 2), Lino.PALE)
		var key: String = e[1]
		match key:
			"sound", "music", "vibration":
				var on := _on(key)
				_switch(Vector2(v.x - 32, y + 42), on)
				hits.append([r, func():
					_tap()
					Game.set_setting(key, not _on(key))
					if key == "music":
						g._radio()
					queue_redraw()])
			"music_pick":
				var opts: Dictionary = g.MUSIC_CHOICES
				var ids := opts.keys()
				var cur := String(cfg.get_value("dev", "music", "shuffle"))
				var name := String((opts.get(cur, opts[ids[0]]) as Dictionary)["name"]).get_slice(" (", 0).to_lower()
				Lino.text(self, name, Vector2(r.end.x - 4, y + 54), Lino.fit(name, 34, 300), Lino.MUT, 1)
				hits.append([r, func(): _tap(); _put("music", ids[(ids.find(cur) + 1) % ids.size()])])
			"depth":
				var depths: Dictionary = g.DEPTHS
				var cur := String(cfg.get_value("dev", "depth", "normal"))
				var ids := depths.keys()
				var at := ids.find(cur)
				for i in ids.size():
					draw_rect(Rect2(v.x - 32 - (ids.size() - i) * 34 + 6, y + 26, 24, 34), Lino.INK if i <= at and at > 0 else Lino.PALE)
				hits.append([r, func(): _tap(); _put("depth", ids[(at + 1) % ids.size()])])
			"graphics":
				var cur := String(cfg.get_value("dev", "graphics", "high"))
				var lo := Rect2(v.x - 32 - 184, y + 18, 90, 52)
				var hi := Rect2(v.x - 32 - 92, y + 18, 92, 52)
				Lino.block(self, lo, Lino.INK if cur == "low" else Lino.PAPER, 191, {"line": Lino.INK, "n": 0})
				Lino.block(self, hi, Lino.INK if cur == "high" else Lino.PAPER, 192, {"line": Lino.INK, "n": 0})
				Lino.text(self, "low", lo.get_center() + Vector2(0, 12), 32, Lino.PAPER if cur == "low" else Lino.INK, 0)
				Lino.text(self, "high", hi.get_center() + Vector2(0, 12), 32, Lino.PAPER if cur == "high" else Lino.INK, 0)
				hits.append([lo, func(): _tap(); _put("graphics", "low")])
				hits.append([hi, func(): _tap(); _put("graphics", "high")])
		y += rh
	var done := Rect2(24, bottom - 24 - 120, v.x - 48, 120)
	Lino.button(self, done, "done", {"c": Lino.INK, "z": 80, "s": 199})
	hits.append([done, func(): _tap(); queue_free()])


func _on(key: String) -> bool:
	match key:
		"sound": return Game.sound_on
		"music": return Game.music_on
	return Game.vibration_on


## As the menu's: a block that is ink when on.
func _switch(right_mid: Vector2, on: bool) -> void:
	var r := Rect2(right_mid - Vector2(96, 26), Vector2(96, 52))
	draw_rect(r, Lino.INK if on else Lino.PALE)
	draw_rect(Rect2(r.position + Vector2(56 if on else 6, 8), Vector2(34, 36)), Lino.PAPER)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		accept_event()  # (a touch comes as a mouse click as well: only the touch is used, or each tap would count twice)
		return
	var at := Vector2.INF
	if e is InputEventScreenTouch and e.pressed and e.index == 0:
		at = e.position
	accept_event()
	if at == Vector2.INF:
		return
	for h: Array in hits:
		if (h[0] as Rect2).has_point(at):
			h[1].call()
			return
