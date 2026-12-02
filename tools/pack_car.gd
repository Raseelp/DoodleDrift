extends SceneTree
## Packs a car model (.glb) small enough to ship, for the garage's live 3D view (cars/models/<id>.scn):
## every part baked into one mesh per material, simplified to a triangle budget (Godot's mesh optimizer),
## textures shrunk and stored as lossy WebP, the car turned to face +x, its wheels on y = 0, centred, and
## scaled to its real length in metres.
## args: <glb path> <out .scn> <real length m> [triangle budget] [paint grey: black paint shown as this]
## (and anywhere among them, skip=a,b: parts whose path holds one of these are left out, e.g. a floor slab;
## flip: the model's nose points the other way, so it's turned round to face +x like the rest)

var fills: Array = []
var packed := {}  # source texture (and how it's used) -> its packed copy
var atlas := false  # the whole car on one texture sheet: kept large, or the car blurs


func _init():
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)  # (outside the editor the WebP data is dropped after use: it wasn't saved)
	var a := OS.get_cmdline_user_args()
	var skip := drop_parts(a)
	var flip := a.has("flip")  # (a model whose nose points the other way: turned round)
	if flip:
		a.remove_at(a.find("flip"))
	var src: String = a[0]
	var out: String = a[1]
	var real_len := float(a[2])
	var budget := int(a[3]) if a.size() > 3 else 110000
	var paint := float(a[4]) if a.size() > 4 else 0.0
	# areas of the colour texture painted over with the colour round them ("x,y,w,h|..."): something
	# painted into a model's texture that shouldn't be there
	if a.size() > 5:
		for r in String(a[5]).split("|", false):
			var v := r.split(",")
			fills.append(Rect2i(int(v[0]), int(v[1]), int(v[2]), int(v[3])))
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(src, st) != OK:
		print("FAIL load")
		quit()
		return
	var model: Node3D = doc.generate_scene(st)
	remove_parts(model, skip)
	root.add_child(model)
	await process_frame
	var mis: Array = model.find_children("*", "MeshInstance3D", true, false)
	var box := AABB()
	var first := true
	for m in mis:
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var along_x := box.size.x >= box.size.z
	var length: float = maxf(box.size.x, box.size.z)
	var k := real_len / length
	var c := box.get_center()
	# centre, wheels on the ground, face +x, real size
	var fix := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3.ZERO)
	if not along_x:
		fix = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO) * fix
	if flip:
		fix = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * fix
	fix = fix * Transform3D(Basis.IDENTITY, -Vector3(c.x, box.position.y, c.z))
	# group every part's surfaces by material, baked into place
	var groups := {}  # material -> SurfaceTool
	var total := 0
	for m in mis:
		var mi := m as MeshInstance3D
		if not mi.visible or mi.mesh == null:
			continue
		var xf: Transform3D = fix * mi.global_transform
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = StandardMaterial3D.new()
			if not groups.has(mat):
				var t := SurfaceTool.new()
				t.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[mat] = t
			(groups[mat] as SurfaceTool).append_from(mi.mesh, s, xf)
	var meshes := []
	for mat in groups:
		var t: SurfaceTool = groups[mat]
		t.index()
		var arr := t.commit_to_arrays()
		for slot in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			arr[slot] = null  # (only what a car needs: position, normal, tangent, uv, colour)
		total += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		meshes.append([arr, mat])
	var ratio := minf(1.0, float(budget) / maxf(1.0, total))
	print("PACK parts=", mis.size(), " materials=", groups.size(), " tris=", total, " keep=", ratio)
	var am := ArrayMesh.new()
	var kept := 0
	for pair in meshes:
		var arr: Array = pair[0]
		var mat: Material = pair[1]
		if ratio < 0.98:
			arr = _simplify(arr, ratio)
		kept += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		if (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() < 3:
			continue
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		atlas = groups.size() <= 2
		am.surface_set_material(am.get_surface_count() - 1, _shrink(mat, paint))
	var mi := MeshInstance3D.new()
	mi.name = "Car"
	var anchors := _anchors(meshes, am.get_aabb())
	mi.mesh = am
	var top := Node3D.new()
	top.name = String(out.get_file().get_basename())
	top.add_child(mi)
	mi.owner = top
	top.set_meta("anchors", anchors)  # (the garage's call-outs point at these)
	var ps := PackedScene.new()
	ps.pack(top)
	var err := ResourceSaver.save(ps, out, ResourceSaver.FLAG_COMPRESS)
	print("ANCHORS ", anchors)
	print("DONE ", out, " err=", err, " surfaces=", am.get_surface_count(), " tris=", kept, " aabb=", am.get_aabb())
	quit()


## Where the call-outs point, measured from the car itself (front +x, ground y = 0): the front wheel's
## hub (on the +z side), the bonnet's top over the front axle, the roof's highest point, the nose.
func _anchors(meshes: Array, box: AABB) -> Dictionary:
	var L := box.size.x
	var H := box.size.y
	var W := box.size.z
	var low_front := []
	var low_rear := []
	var all := PackedVector3Array()
	for pair in meshes:
		var v: PackedVector3Array = pair[0][Mesh.ARRAY_VERTEX]
		all.append_array(v)
	for q in all:
		if q.y < H * 0.05 and absf(q.z) > W * 0.22:  # where the tyres meet the ground
			if q.x > 0.0:
				low_front.append(q)
			else:
				low_rear.append(q)
	var fx := _median(low_front.map(func(q): return q.x)) if low_front.size() > 0 else L * 0.32
	var fz := _median(low_front.map(func(q): return absf(q.z))) if low_front.size() > 0 else W * 0.4
	# the tyre's radius: how high the tyre's own outline reaches above its contact, at the hub's x
	var tyre_top := 0.0
	for q in all:
		if absf(q.x - fx) < L * 0.012 and absf(absf(q.z) - fz) < W * 0.06 and q.y < H * 0.6:
			tyre_top = maxf(tyre_top, q.y)
	var r := clampf(tyre_top * 0.5, H * 0.18, H * 0.32)
	var bx := fx - L * 0.06
	var bonnet := 0.0
	var roof := Vector3(0, 0, 0)
	var nose_ys := []
	var maxx := box.end.x
	for q in all:
		if absf(q.z) < W * 0.18:
			if absf(q.x - bx) < L * 0.04:
				bonnet = maxf(bonnet, q.y)
			if q.x > -L * 0.17 and q.x < L * 0.12 and q.y > roof.y:
				roof = Vector3(q.x, q.y, 0)
			if q.x > maxx - L * 0.03:
				nose_ys.append(q.y)
	var ny := _median(nose_ys) if nose_ys.size() > 0 else H * 0.35
	return {"wheel": Vector3(fx, r, fz), "bonnet": Vector3(bx, bonnet, 0), "roof": roof, "nose": Vector3(maxx, ny, 0),
		"lamp": Vector3(maxx - L * 0.05, clampf(ny + H * 0.1, H * 0.3, H * 0.55), W * 0.33)}


static func _median(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2])


## Simplified to about `ratio` of its triangles (the mesh optimizer's level of detail nearest to it), the
## vertices it no longer uses dropped.
func _simplify(arr: Array, ratio: float) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	var want := int((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * ratio)
	var best: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in im.get_surface_lod_count(0):
		var idx: PackedInt32Array = im.get_surface_lod_indices(0, i)
		if idx.size() >= mini(want, 36) and absi(idx.size() - want) < absi(best.size() - want):
			best = idx
	# drop unused vertices
	var remap := PackedInt32Array()
	remap.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	remap.fill(-1)
	var order := PackedInt32Array()
	var ni := PackedInt32Array()
	ni.resize(best.size())
	for i in best.size():
		var v := best[i]
		if remap[v] < 0:
			remap[v] = order.size()
			order.append(v)
		ni[i] = remap[v]
	var outa := []
	outa.resize(Mesh.ARRAY_MAX)
	for t in Mesh.ARRAY_MAX:
		var src = arr[t]
		if src == null or t == Mesh.ARRAY_INDEX:
			continue
		var per := 1
		if t == Mesh.ARRAY_TANGENT:
			per = 4
		var dst = src.duplicate()
		dst.resize(order.size() * per)
		for i in order.size():
			for j in per:
				dst[i * per + j] = src[order[i] * per + j]
		outa[t] = dst
	outa[Mesh.ARRAY_INDEX] = ni
	return outa


## Its textures shrunk (1024 px for colour, 512 for the rest) and stored as ETC2 (kept compressed on the phone); black paint shown
## as a glossy grey when asked (a pure black body has no shading to show its shape).
func _shrink(m: Material, paint: float) -> Material:
	if not (m is BaseMaterial3D):
		return m
	var b := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
	for slot in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_ORM if b is ORMMaterial3D else BaseMaterial3D.TEXTURE_ROUGHNESS,
			BaseMaterial3D.TEXTURE_METALLIC, BaseMaterial3D.TEXTURE_EMISSION, BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION]:
		var tex: Texture2D = b.get_texture(slot)
		if tex == null:
			continue
		# the same picture used again (one image for both metallic and roughness, an atlas shared by several
		# materials): packed once and shared, or each use was its own copy in graphics memory
		var key := "%d|%s" % [tex.get_instance_id(), slot == BaseMaterial3D.TEXTURE_NORMAL or slot == BaseMaterial3D.TEXTURE_ALBEDO]
		if slot == BaseMaterial3D.TEXTURE_ALBEDO:
			key += "|albedo"
		if packed.has(key):
			b.set_texture(slot, packed[key])
			continue
		var img := tex.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		var cap := 1024 if slot == BaseMaterial3D.TEXTURE_ALBEDO else 512
		if atlas:
			cap = 2048 if slot == BaseMaterial3D.TEXTURE_ALBEDO else 1024
		if slot == BaseMaterial3D.TEXTURE_ALBEDO and not fills.is_empty():
			for r in fills:
				var ring: Array = []
				for x in range(r.position.x - 6, r.end.x + 6, 3):
					for y in [r.position.y - 6, r.end.y + 5]:
						ring.append(img.get_pixel(clampi(x, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1)))
				ring.sort_custom(func(c1, c2): return c1.get_luminance() < c2.get_luminance())
				img.fill_rect(r, ring[ring.size() / 2])
		var s := minf(1.0, float(cap) / maxf(img.get_width(), img.get_height()))
		if s < 1.0:
			img.resize(maxi(4, int(img.get_width() * s)), maxi(4, int(img.get_height() * s)), Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps(slot == BaseMaterial3D.TEXTURE_NORMAL)  # (without them fine detail shimmers and sparkles at a distance)
		var p := PortableCompressedTexture2D.new()
		# ETC2: what the phone's graphics read natively, kept compressed in its memory (4 to 8 times smaller than
		# the WebP pictures were once decoded there; those were about 300 MB for the five cars)
		p.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_ETC2, slot == BaseMaterial3D.TEXTURE_NORMAL)
		b.set_texture(slot, p)
		packed[key] = p
	if paint > 0.0 and b.albedo_texture == null and b.albedo_color.a > 0.9 and b.albedo_color.get_luminance() < paint:
		b.albedo_color = Color(paint, paint, paint)
		b.metallic = minf(b.metallic, 0.3)
		b.roughness = clampf(b.roughness, 0.25, 0.5)
	if b.albedo_texture == null and b.albedo_color.a > 0.9 and b.roughness < 0.6 and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		b.clearcoat_enabled = true  # the paint's clear coat: the lacquer the studio lights reflect in
		b.clearcoat = 0.9
		b.clearcoat_roughness = 0.06
	return b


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

