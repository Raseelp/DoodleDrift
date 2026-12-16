extends SceneTree
## Renders a .glb car into a 64-angle sprite sheet like cars/evo.png (8 x 8 frames of 192 px, frame i
## facing i * 360/64 degrees on screen, 0 = right, clockwise; camera above, tilted from the screen's bottom).
## args: <glb path> <out png> <tilt deg> <flip 0/1> [light gain] [lift: dark tones lifted, 0..1] [paint: black paint shown as this grey, 0 = as modelled]
##   [frame px] [frames: "14,18,30" = only these frames, in a strip (the garage's sharp close-ups)]
var vp: SubViewport
var cam: Camera3D
var pivot: Node3D

func _init():
	var a := OS.get_cmdline_user_args()
	var skip := drop_parts(a)
	var src: String = a[0]
	var out: String = a[1]
	var tilt := deg_to_rad(float(a[2]))
	var flip := int(a[3]) == 1
	var gain := float(a[4]) if a.size() > 4 else 1.0  # (a dark car needs more light to show its shape)
	var lift := float(a[5]) if a.size() > 5 else 0.0
	var paint := float(a[6]) if a.size() > 6 else 0.0  # (pure black paint has no shading at all: no shape)
	var px := int(a[7]) if a.size() > 7 else 192
	var only: Array = []
	if a.size() > 8:
		for f in String(a[8]).split(","):
			only.append(int(f))
	vp = SubViewport.new()
	vp.size = Vector2i(px * 2, px * 2)  # rendered at twice the size, then scaled down (smoother edges)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.55 * gain
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.25 * gain
	sun.rotation = Vector3(deg_to_rad(-60), deg_to_rad(-35), 0)
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.35 * gain
	fill.rotation = Vector3(deg_to_rad(-40), deg_to_rad(150), 0)
	vp.add_child(fill)
	# the model
	var model: Node3D
	if src.ends_with(".scn") or src.ends_with(".tscn"):  # (one of the game's own cars: tools/make_car.gd)
		model = (load(src) as PackedScene).instantiate()
	else:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(src, st) != OK:
			print("FAIL load ", src)
			quit()
			return
		model = doc.generate_scene(st)
	remove_parts(model, skip)
	pivot = Node3D.new()
	vp.add_child(pivot)
	var holder := Node3D.new()
	pivot.add_child(holder)
	holder.add_child(model)
	await process_frame
	if paint > 0.0:
		_paint(model, paint)
	var box := _aabb(model)
	# length along x or z (the longer one); centre it, put its wheels on y = 0
	var along_x := box.size.x >= box.size.z
	var c := box.get_center()
	model.position = -Vector3(c.x, box.position.y, c.z)
	# face +x (screen right at angle 0): if it lies along z, turn it a quarter
	if not along_x:
		holder.rotation.y = PI * 0.5
	if flip:
		holder.rotation.y += PI
	var length: float = maxf(box.size.x, box.size.z)
	var width: float = minf(box.size.x, box.size.z)
	print("SIZE length=", length, " width=", width, " height=", box.size.y)
	# camera: orthographic, looking down tilted from the screen's bottom (+z)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = length / float(model.get_meta("fill", 0.80))  # the car's length fills about 80% of a frame (less for one with a tall wing: its "painted" in drift.gd goes with it)
	vp.add_child(cam)
	var dist := length * 4.0
	cam.position = Vector3(0, cos(tilt), sin(tilt)) * dist
	cam.look_at(Vector3.ZERO, Vector3(0, 0, -1) if tilt < 0.01 else Vector3.UP)
	cam.current = true
	var sheet := Image.create(px * (only.size() if only.size() > 0 else 8), px * (1 if only.size() > 0 else 8), false, Image.FORMAT_RGBA8)
	for i in 64:
		if only.size() > 0 and not only.has(i):
			continue
		var ang := TAU * i / 64.0
		pivot.rotation.y = -ang  # screen clockwise = world rotation about y the other way (z is screen down)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
		if lift > 0.0:  # dark tones lifted (black paint reads as dark grey with its shading still there)
			for y in px:
				for x in px:
					var pc := img.get_pixel(x, y)
					if pc.a > 0.0:
						img.set_pixel(x, y, Color(lift + pc.r * (1.0 - lift), lift + pc.g * (1.0 - lift), lift + pc.b * (1.0 - lift), pc.a))
		var cell := Vector2i(only.find(i) * px, 0) if only.size() > 0 else Vector2i((i % 8) * px, (i / 8) * px)
		sheet.blit_rect(img, Rect2i(0, 0, px, px), cell)
	sheet.save_png(out)
	print("DONE ", out)
	quit()


## Black, untextured paint drawn as a glossy dark grey, so the light and its sheen show the body's shape.
func _paint(n: Node, grey: float) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var mat = mesh.surface_get_material(si)
			if mat is BaseMaterial3D and mat.albedo_texture == null and mat.albedo_color.a > 0.9 and mat.albedo_color.get_luminance() < grey:
				mat.albedo_color = Color(grey, grey, grey)
				mat.metallic = minf(mat.metallic, 0.3)
				mat.roughness = clampf(mat.roughness, 0.25, 0.5)
				mat.clearcoat_enabled = true
				mat.clearcoat = 0.8


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


## Parts of a model left out (`skip=a,b` among the args: any part whose path holds one of these), e.g. a floor
## slab a model was posed on. Takes the skip= arg out of the list, so the others keep their places.
static func drop_parts(a: PackedStringArray) -> Array:
	var out: Array = []
	for i in range(a.size() - 1, -1, -1):
		if a[i].begins_with("skip="):
			out = Array(a[i].substr(5).split(",", false))
			a.remove_at(i)
	return out


static func remove_parts(model: Node, skip: Array) -> void:
	if skip.is_empty():
		return
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var path := String(model.get_path_to(m))
		for s in skip:
			if path.contains(String(s)):
				m.get_parent().remove_child(m)
				m.free()
				print("SKIPPED ", path)
				break

