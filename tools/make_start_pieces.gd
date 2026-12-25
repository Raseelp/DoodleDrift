extends SceneTree
## Makes scripts/start_pieces.gd: what the game needs at start, in an order that loads each piece alone (what it needs
## first), so the start-up page can load them a few a frame and its dots keep pulsing (main.gd). Make it again after
## adding a preload or a script:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/make_start_pieces.gd
## (Scripts that need each other, a loop, can only load together: the longest wait left.)


const MAPS := {"city": "city_map", "mall": "mall_map", "airport": "air_map", "winter": "winter_map", "rush": "rush", "chase": "chase", "getaway": "getaway"}  # (main.gd _make_map)


func _initialize() -> void:
	var list := order(["res://scripts/drift.gd", "res://scripts/garage.gd"])
	var out := "extends RefCounted\n## Made by tools/make_start_pieces.gd: do not edit by hand.\n\nconst LIST := [\n"
	for p in list:
		out += "\t\"%s\",\n" % p
	out += "]\n\n## What each map needs over that (read behind its loading page: ui/go_page.gd).\nconst MAPS := {\n"
	for kind: String in MAPS:
		var more := order(["res://scripts/%s.gd" % MAPS[kind]]).filter(func(p: String) -> bool: return not list.has(p))
		out += "\t\"%s\": [\n" % kind
		for p: String in more:
			out += "\t\t\"%s\",\n" % p
		out += "\t],\n"
	out += "}\n"
	var f := FileAccess.open("res://scripts/start_pieces.gd", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("start_pieces.gd: ", list.size(), " pieces")
	quit()


static func order(roots: Array) -> Array:
	var re := RegEx.create_from_string("(?m)(?:preload\\(|^extends )\"(res://[^\"]+)\"")
	var named := {}
	for c in ProjectSettings.get_global_class_list():
		named[String(c["class"])] = String(c["path"])
	var word := RegEx.create_from_string("\\b[A-Z][A-Za-z0-9_]*\\b")
	var edges := {}
	var todo: Array = roots.duplicate()
	while not todo.is_empty():
		var p: String = todo.pop_back()
		if edges.has(p):
			continue
		var out: Array = []
		if p.ends_with(".gd") and FileAccess.file_exists(p):
			var src := FileAccess.get_file_as_string(p)
			for m in re.search_all(src):
				if not out.has(m.get_string(1)):
					out.append(m.get_string(1))
			var words := {}
			for m in word.search_all(src):
				words[m.get_string()] = true
			for w in words:
				if named.has(w) and named[w] != p and not out.has(named[w]):
					out.append(named[w])
		edges[p] = out
		todo.append_array(out)
	# loops (Tarjan), then each one after everything it needs
	var index := {}
	var low := {}
	var on := {}
	var stack: Array = []
	var comp := {}
	var n := [0, 0]
	var result: Array = []
	var strong := func(self_fn: Callable, v: String) -> void:
		index[v] = n[0]
		low[v] = n[0]
		n[0] += 1
		stack.append(v)
		on[v] = true
		for w in edges[v]:
			if not index.has(w):
				self_fn.call(self_fn, w)
				low[v] = mini(low[v], low[w])
			elif on.get(w, false):
				low[v] = mini(low[v], index[w])
		if low[v] == index[v]:
			var group: Array = []
			while true:
				var w: String = stack.pop_back()
				on[w] = false
				comp[w] = n[1]
				group.append(w)
				if w == v:
					break
			n[1] += 1
			result.append_array(group)  # (a group comes out after every group it needs)
	for r in roots:
		if not index.has(r):
			strong.call(strong, r)
	var pics := result.filter(func(q: String) -> bool: return not q.ends_with(".gd"))
	var code := result.filter(func(q: String) -> bool: return q.ends_with(".gd"))
	return pics + code
