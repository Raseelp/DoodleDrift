extends RefCounted
## The garage's close look at a car (UI phase 4): the real car, in 3D, on a drawn night meet.
##
## Tap a parked car and the page's camera starts closing in on it; the 3D car (cars/models/<id>.scn) fades
## in exactly over its sprite (same angle, same size, same flat light), then the camera keeps moving, live:
## it drops low and swings round to a three-quarter view while the meet turns into a drawn showroom floor
## (paper, graphite dark round the lamp's pool of light, old tyre rings and the crowd, drawn in pencil but
## placed in 3D, so they move as the camera does). A spotlight clacks on, a glint runs over the paint, the
## headlights flick on, the crowd's phones flash and the engine revs. The car's details are written onto
## the page around it in white pencil, the call-outs pinned to its parts. Swipe to walk round it; hold the
## line to sign for it; the circled x (or back) plays it all backwards to the meet.

const Vehicles = preload("res://scripts/vehicles.gd")
const StudioFx = preload("res://scripts/studio_fx.gd")
const Siren = preload("res://scripts/siren.gd")
const OPEN_S := 1.9  # seconds of the camera's move in (and out)
const HERO_EL := 13.0  # the low view: degrees above the floor ...
const HERO_FOV := 30.0
const HERO_AZ := 0.62  # ... and this far round from straight ahead of the nose (radians)
const SIGN_S := 1.1  # seconds to sign
const SW_S := 0.6  # seconds for one car to drive off and the next to drive in (the arrows)
const CHALK := Color(0.94, 0.93, 0.9)  # white pencil on the dark page
const GREEN := Color(0.5, 0.86, 0.52)  # coloured pencils, for the stats: more than your car
const RED := Color(0.96, 0.45, 0.4)  # ... and less
const INK := Color(0.77, 0.23, 0.2)

var g: Node  # drift.gd
var sp: Node  # start_page.gd
var gr: RefCounted  # garage.gd
var id := ""
var spot := {}  # the parked car: p, ang
var p := 0.0  # 0..1 along the move in
var opening := false
var t := 0.0  # seconds since it opened
var loading := ""  # the model's path while it loads
var ready3d := false
var az_user := 0.0  # the walk round the car (swipes), radians
var az_v := 0.0
var drag_from := Vector2.INF
var drag_last := 0.0
var drag_moved := 0.0
var signing := false
var handed := -1.0  # seconds since DRIVE filled: the game's engine has the car's voice now, this one fades
var sig := 0.0  # 0..1 of the signature
var bought_t := -1.0

# the 3D
var vp: SubViewport
var view_rect: TextureRect
var cam: Camera3D
var car_root: Node3D
var car: Node3D
var length := 4.5
var height := 1.3
var width := 1.8
var key: SpotLight3D
var sun: DirectionalLight3D  # (the sprites' own flat light, for the hand-over)
var rim: DirectionalLight3D
var glint: OmniLight3D
var heads: Array = []  # [unused, glow]
var marks: MeshInstance3D  # rubber on the floor
var cars := {}  # id -> its 3D car, made once and kept (hidden when not looked at)
static var warmed_ids := {}  # cars already drawn once this session (warm_now)
static var scenes := {}  # id -> its loaded model (kept across runs: the start page is made again after each)
var anchors3d := {}  # where the call-outs point on the car being looked at
var sw_from := ""  # the arrows: the car driving off, the one driving in, how far along (0..1), which way
var sw_to := ""
var sw_t := 0.0
var sw_screech := false
var sw_wait := 0  # an arrow pressed for a car still loading (not warmed up yet): it changes once it's in
var sw_dims := [Vector3.ZERO, Vector3.ZERO]  # (length, height, width) of each, the framing eased between them
var write_from := 0.0  # the details are written in from this moment, over write_len seconds
var write_len := 1.2
var ppm_now := 100.0  # pixels per metre at the car, as last posed
var swing_c := INF  # the camera's way round to the hero view, kept continuous
var riser: AudioStreamPlayer  # held to buy: a tone rising as the ticket fills
var puffs: Array = []  # the next car braking in: its tyre smoke, one puff each ({spr, on, p, v, age, life, s0})
var own_fx: StudioFx  # what comes off a car that has an effect of its own, in place of the smoke
var own_on := false
var own_at := Vector3.ZERO  # (its exhaust, and how wide)
var own_z := 0.3
var smoke_on := false  # (puffs are being made, at smoke_at, spread smoke_z either side)
var smoke_at := Vector3.ZERO
var smoke_z := 0.8  # (the rear tyres' half track)
var smoke_car: Node3D  # the car the smoke comes off: puffs are kept out of its body
var smoke_box := Vector3.ZERO  # (its half length, height, half width)
var puffs_on := 0  # (how many are in the air: none, and there's nothing to do)
var smoke_acc := 0.0
var grit: CPUParticles3D
var lid_done := false  # (it has had its wink, this time in)
var skids: Array = []  # four strips (rear right, rear left, front right, front left)
var skid_from := 0.0  # where along the floor the marks begin (the car's own x, at the start of its braking)
var lids: Array = [0.0, 0.0]  # pop-up headlights, on a car that has them: how far each is shut, 0 open .. 1 shut
var lid_car: Node3D  # whose they are
var wink_t := -1.0  # seconds into its wink (-1: not yet, it has only just come in)
var fx_until := -1.0  # (the 3D keeps being drawn while smoke is still in the air)
var warm: Array = []  # ids still to load and show once, so nothing is compiled when you tap
var warming := ""
var warm_frames := 0
var debug_no2d := false
var last_front: Array = []  # what the writing was last drawn from (drawn again only when it changes)
var last_back: Array = []
var last_3d: Array = []
var still_frames := 0
var still_3d := false
var lamps_last := 0.0  # the headlights as they last were while opening (closing fades from there)
var quality := 0  # 0 full; each step down draws the 3D smaller (and at the last, without anti-aliasing)
var slow_t := 0.0
var fast_t := 0.0
const SCALES := [0.75, 0.62, 0.5, 0.5]
var env: Environment
var shadow: MeshInstance3D
var pool: MeshInstance3D  # the headlights' light on the floor

# the drawing
var back_layer: CanvasLayer
var back: Node2D  # the drawn showroom: paper, night, floor rings, the crowd behind the car
var layer3d: CanvasLayer
var front_layer: CanvasLayer
var front: Node2D  # the crowd in front, the lamp's cone, the writing
var crowd: Array = []  # {a: angle round the car, r: metres, kind, phone, sd}
var fonts := {}
var night: GradientTexture2D
var hatch: ImageTexture
var audio: AudioStreamPlayer  # the car's engine, low in its revs (its own loops: sounds/engines)
var audio_hi: AudioStreamPlayer  # and high, faded in as it revs
var audio_car := ""  # (whose loops they hold)
var clack: AudioStreamPlayer
var hit := {}  # name -> Rect2 on the screen


func _init(garage: RefCounted) -> void:
	gr = garage
	g = garage.g
	sp = garage.sp
	fonts["script"] = load("res://fonts/hand/Caveat.ttf")
	fonts["hand"] = load("res://fonts/hand/PatrickHand.ttf")
	fonts["sign"] = load("res://fonts/hand/ReenieBeanie.ttf")
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# the crowd: little groups standing round the edge of the lamp's light, each person their own
	var poses := ["phone", "dslr", "crossed", "pockets", "phone_high", "crouch", "point", "drink", "cap", "hood", "phone", "dslr"]
	var groups := 6
	var k := 0
	for gi in groups:
		var ga := TAU * (gi + rng.randf_range(0.15, 0.85)) / groups
		var gr2 := rng.randf_range(7.6, 9.8)
		var count := rng.randi_range(2, 4)
		for j in count:
			var a := ga + (j - count * 0.5) * rng.randf_range(0.09, 0.14)
			var r := gr2 + rng.randf_range(-0.6, 0.6)
			crowd.append({"pos": Vector3(cos(a) * r, 0.0, sin(a) * r), "pose": poses[k % poses.size()], "sd": 3000 + k * 37,
				"h": rng.randf_range(1.6, 1.88), "sx": rng.randf_range(0.85, 1.15), "flash": rng.randf_range(2.0, 3.4) + rng.randf_range(0.0, 6.0) * float(k % 3 == 0),
				"lean": rng.randf_range(-0.05, 0.05), "flip": 1.0 if rng.randf() < 0.5 else -1.0})
			k += 1

# ---------------------------------------------------------------- open and close

func open(car_id: String, parked: Dictionary) -> void:
	id = car_id
	spot = parked
	opening = true
	if is_instance_valid(clack) and clack.has_meta("done"):
		clack.remove_meta("done")
	g._play("studio_in", -7.0, 1.0, false)  # (air rising as the camera sweeps down, a thump as the lamp takes)
	for c in crowd:
		c.erase("shot")
	lamps_last = 0.0
	last_front = []
	last_back = []
	last_3d = []
	p = 0.0
	t = 0.0
	az_user = 0.0
	az_v = 0.0
	sig = 0.0
	signing = false
	handed = -1.0
	bought_t = -1.0
	ready3d = false
	sw_from = ""
	sw_to = ""
	sw_wait = 0
	swing_c = INF
	if not puffs.is_empty():
		_clear_skids()
	write_from = OPEN_S * 0.8
	write_len = 1.2
	_build()
	_show(true)
	if cars.has(id):
		_car_ready()
	else:
		_request(id)
		loading = id


func close() -> void:
	if opening:
		g._play("studio_out", -9.0, 1.0, false)
	opening = false
	signing = false
	sw_wait = 0
	riser.stop()


func is_open() -> bool:
	return id != ""


## While the page sits at home: each parked car is loaded and drawn once, unseen, so its shaders are
## compiled and it's ready before it's tapped (the first look at a car was a long freeze).
func prepare(ids: Array) -> void:
	for i in ids:
		if not cars.has(i) and not warm.has(i):
			warm.append(i)


func _request(car_id: String) -> void:
	var path := "res://cars/models/%s.scn" % car_id
	if not scenes.has(car_id) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)


## The model loaded: made into a car once (kept, hidden).
func _take(car_id: String) -> bool:
	if cars.has(car_id):
		return true
	var path := "res://cars/models/%s.scn" % car_id
	if not scenes.has(car_id):
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		if st != ResourceLoader.THREAD_LOAD_LOADED:
			_request(car_id)
			return false
		var got := ResourceLoader.load_threaded_get(path)
		if not (got is PackedScene):
			return false
		scenes[car_id] = got  # (kept)
	var c: Node3D = (scenes[car_id] as PackedScene).instantiate()
	c.visible = false
	car_root.add_child(c)
	cars[car_id] = c
	return true


## Right as the start page is made, before its first frame is shown (behind the game's start-up screen, or
## the page turning after a run): every parked car loaded, made and drawn once together, and the writing's
## letters drawn into the font's cache at the sizes the close look uses. Done here, nothing is compiled
## or loaded later: that was the stutter when a car was tapped soon after the game opened.
func warm_now(ids: Array) -> void:
	_build()
	var made: Array = []
	for car_id in ids:  # (the models not loaded yet all start loading at once, on their own threads)
		var path := "res://cars/models/%s.scn" % car_id
		if not scenes.has(car_id) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path, "", true)
	for car_id in ids:
		var path := "res://cars/models/%s.scn" % car_id
		if not scenes.has(car_id) and ResourceLoader.exists(path):
			var got := ResourceLoader.load_threaded_get(path)  # (waits for it)
			if got is PackedScene:
				scenes[car_id] = got
		if scenes.has(car_id) and not cars.has(car_id):
			var c: Node3D = (scenes[car_id] as PackedScene).instantiate()
			car_root.add_child(c)
			cars[car_id] = c
		if cars.has(car_id):
			made.append(cars[car_id])
		warm.erase(car_id)
	# (once all of these have been drawn this session, their textures and shaders are ready: back home after
	# a run they're only made again, hidden, not drawn again, which was a ~140 ms frame each time)
	var fresh := false
	for car_id in ids:
		if not warmed_ids.has(car_id):
			fresh = true
		warmed_ids[car_id] = true
	if not fresh:
		for c in made:
			(c as Node3D).visible = false
		_textures()
		return
	for i in made.size():  # side by side in front of the camera, so each one is really drawn
		(made[i] as Node3D).position = Vector3(0, 0, (i - (made.size() - 1) * 0.5) * 2.6)
		(made[i] as Node3D).visible = true
	cam.position = Vector3(14, 6, 0)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.fov = 60.0
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	for l in [sun, key, rim, glint]:
		(l as Light3D).light_energy = 1.0
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	warming = "*"  # (put back to normal in warm_step once drawn)
	grit.emitting = true
	(puffs[0]["spr"] as Sprite3D).visible = true
	own_fx.warm()
	for sk in skids:
		(sk as MeshInstance3D).visible = true
	_textures()
	warm_frames = 0
	# the letters, at the sizes the close look writes in (as the screen draws them: scaled to its pixels)
	var over: float = clampf(float(DisplayServer.window_get_size().x) / g.view.x, 1.0, 4.0)
	var k: float = g.view.x / 720.0
	for f in [fonts["script"], fonts["hand"]]:
		if f is FontFile:
			for sz in [24, 25, 26, 28, 30, 32, 52, 72]:
				(f as FontFile).render_range(0, Vector2i(int(roundf(int(sz * k) * over)), 0), 32, 126)
	var hb: Font = (Game.heading_font as FontVariation).base_font if Game.heading_font is FontVariation else null
	if hb is FontFile:  # (the ticket's capitals)
		for sz in [34, 36, 40, 66]:
			(hb as FontFile).render_range(0, Vector2i(int(roundf(int(sz * k) * over)), 0), 32, 90)


## The night's gradient and the hatching tile, made once (the hatching is drawn pixel by pixel: slow).
func _textures() -> void:
	if night == null:
		var gr2 := Gradient.new()
		gr2.set_color(0, Color(0.11, 0.11, 0.15, 0.08))
		gr2.set_color(1, Color(0.07, 0.07, 0.1, 0.96))
		gr2.add_point(0.3, Color(0.11, 0.11, 0.15, 0.45))
		gr2.add_point(0.55, Color(0.09, 0.09, 0.13, 0.86))
		night = GradientTexture2D.new()
		night.gradient = gr2
		night.fill = GradientTexture2D.FILL_RADIAL
		night.fill_from = Vector2(0.5, 0.5)
		night.fill_to = Vector2(1.0, 0.5)
		night.width = 256
		night.height = 256
	if hatch == null:  # pencil hatching over the dark, drawn once into a tile
		var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for line in range(-256, 256, 6):
			var off := rng.randf_range(-1.5, 1.5)
			var al := rng.randf_range(0.5, 1.0)
			for yy in 256:
				var xx := int(line + off + (255 - yy) * 0.55) % 256
				if xx < 0:
					xx += 256
				img.set_pixel(xx, yy, Color(0.3, 0.3, 0.38, al))
		hatch = ImageTexture.create_from_image(img)


## Every frame while closed: the next car to warm up.
func warm_step() -> void:
	if warming == "*":  # the start's warm-up has been drawn: everything back in its place, hidden
		warm_frames += 1
		if warm_frames > 2:
			for c in cars:
				(cars[c] as Node3D).position = Vector3.ZERO
				(cars[c] as Node3D).visible = false
			grit.emitting = false
			(puffs[0]["spr"] as Sprite3D).visible = false
			own_fx.start("")
			_clear_skids()
			warming = ""
		return
	if id != "" or warm.is_empty():
		return
	_build()
	if warming == "":
		warming = warm[0]
		_request(warming)
		warm_frames = 0
		return
	if not cars.has(warming):
		if not _take(warming):
			if ResourceLoader.load_threaded_get_status("res://cars/models/%s.scn" % warming) == ResourceLoader.THREAD_LOAD_FAILED:
				warm.erase(warming)
				warming = ""
			return
	var c: Node3D = cars[warming]
	if warm_frames == 0:  # drawn once, everything lit as in the close look, off screen
		for other in cars:
			(cars[other] as Node3D).visible = other == warming
		cam.position = Vector3(4, 2, 4)
		cam.look_at(Vector3.ZERO, Vector3.UP)
		cam.fov = HERO_FOV
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		for l in [sun, key, rim, glint]:
			(l as Light3D).light_energy = 1.0
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	warm_frames += 1
	if warm_frames > 2:
		c.visible = false
		warmed_ids[warming] = true  # (drawn once: back home after a run it's only made again, not drawn)
		warm.erase(warming)
		warming = ""


## Shows or hides the close look's layers (the studio itself is kept).
func _show(on: bool) -> void:
	if on and view_rect.size != g.view:  # (the screen grew since this was made: a phone's bars hiding)
		view_rect.size = g.view
		var win := DisplayServer.window_get_size()
		vp.size = Vector2i(g.view * clampf(float(win.x) / g.view.x, 1.0, 2.0) * float(SCALES[quality]))
	back_layer.visible = on
	layer3d.visible = on
	front_layer.visible = on
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## Gone for good (the run has started): everything the close look made is let go.
func dispose() -> void:
	_world_shown(true)
	for n in [back_layer, layer3d, front_layer, audio, audio_hi, clack, riser]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	vp = null
	cars.clear()
	lid_car = null
	lids = [0.0, 0.0]
	car = null  # (gone with the 3D)
	siren_light = null
	siren_glow.clear()
	puffs.clear()
	skids.clear()
	own_fx = null
	warm.clear()
	heads.clear()
	id = ""


func _build() -> void:
	if vp != null:
		return
	back_layer = CanvasLayer.new()
	back_layer.layer = 2
	g.add_child(back_layer)
	back = sp.DrawNode.new()
	back.draw_fn = _draw_back
	back.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	back_layer.add_child(back)
	layer3d = CanvasLayer.new()
	layer3d.layer = 3
	g.add_child(layer3d)
	vp = SubViewport.new()
	var win := DisplayServer.window_get_size()
	var sc := clampf(float(win.x) / g.view.x, 1.0, 2.0) * float(SCALES[quality])  # (under the screen's own pixels: a phone's fill rate)
	vp.size = Vector2i(g.view * sc)
	vp.transparent_bg = true
	var dbg := ConfigFile.new()
	var has_dbg := dbg.load("user://debug.cfg") == OK
	vp.msaa_3d = Viewport.MSAA_2X if not has_dbg or bool(dbg.get_value("d", "msaa", true)) else Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.own_world_3d = true
	layer3d.add_child(vp)
	view_rect = TextureRect.new()
	view_rect.texture = vp.get_texture()
	view_rect.size = g.view
	view_rect.stretch_mode = TextureRect.STRETCH_SCALE
	view_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (the 3D is drawn over a clear background, so anything see-through in it, the smoke, soft edges, comes
	# out already multiplied by its own alpha: laid on the page as such, or it is multiplied twice and the
	# smoke all but vanishes)
	var premul := CanvasItemMaterial.new()
	premul.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	view_rect.material = premul
	view_rect.modulate.a = 0.0
	layer3d.add_child(view_rect)
	back_layer.visible = false
	layer3d.visible = false
	front_layer = CanvasLayer.new()
	front_layer.layer = 4
	g.add_child(front_layer)
	front = sp.DrawNode.new()
	front.draw_fn = _draw_front
	front_layer.add_child(front)
	front_layer.visible = false
	# the studio: a night sky of softboxes for the paint to mirror, the lamp, a cool rim, the flat light
	env = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY
	sm.shader = sh
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	if not has_dbg or bool(dbg.get_value("d", "sky", true)):
		env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	# no glow: on a phone's GPU (Adreno) glow together with anti-aliasing on this view leaked memory every
	# frame until the app was closed; the headlights have their own glow
	env.glow_enabled = has_dbg and bool(dbg.get_value("d", "glow", false))
	debug_no2d = has_dbg and not bool(dbg.get_value("d", "draw2d", true))
	env.glow_intensity = 0.6
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	sun = DirectionalLight3D.new()  # the sprites' light: what the car looks like parked
	sun.rotation = Vector3(deg_to_rad(-60), deg_to_rad(-35), 0)
	vp.add_child(sun)
	key = SpotLight3D.new()  # the lamp over the car: warm, from above and a little in front
	key.light_color = Color(1.0, 0.86, 0.7)
	key.spot_angle = 42.0
	key.spot_angle_attenuation = 1.6
	key.spot_range = 14.0
	key.light_specular = 1.2
	vp.add_child(key)
	rim = DirectionalLight3D.new()  # cool, from behind: the edge of the roof and the wing lit
	rim.light_color = Color(0.62, 0.74, 1.0)
	vp.add_child(rim)
	# (these four lights are always there, only their brightness changes: on a phone's GPU every new mix of
	# lights compiles every material's shaders again, which froze it and filled its memory until it closed)
	glint = OmniLight3D.new()  # a small hard light passing over the car (and a phone's flash, now and then)
	glint.light_color = Color(1, 0.97, 0.92)
	glint.omni_range = 12.0
	glint.light_specular = 3.0
	vp.add_child(glint)
	car_root = Node3D.new()
	vp.add_child(car_root)
	_make_brake_fx()
	shadow = MeshInstance3D.new()  # its shadow on the floor: soft, darkest under the wheels
	var qm := QuadMesh.new()
	qm.orientation = PlaneMesh.FACE_Y
	shadow.mesh = qm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.03, 0.03, 0.05, 0.85)
	smat.albedo_texture = _soft_disc(0.55)
	shadow.material_override = smat
	car_root.add_child(shadow)
	pool = MeshInstance3D.new()  # the headlights' light thrown on the floor ahead
	var pm := QuadMesh.new()
	pm.orientation = PlaneMesh.FACE_Y
	pool.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	pmat.albedo_texture = _soft_disc(0.0)
	pool.material_override = pmat
	car_root.add_child(pool)
	marks = MeshInstance3D.new()  # old drift marks: rubber laid on the floor
	var mq := QuadMesh.new()
	mq.orientation = PlaneMesh.FACE_Y
	mq.size = Vector2(16, 16)
	marks.mesh = mq
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_texture = load("res://cars/floor_marks.png")
	mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC  # (seen low across the floor: no shimmer, no blocks)
	mm.albedo_color = Color(0.05, 0.05, 0.06, 0.0)
	marks.material_override = mm
	marks.position.y = 0.002
	car_root.add_child(marks)  # (turns with the car, as the crowd does: changing car, nothing round it jumps)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 4000.0
	vp.add_child(cam)
	cam.current = true
	audio = AudioStreamPlayer.new()
	audio.volume_db = -80.0
	g.add_child(audio)
	audio_hi = AudioStreamPlayer.new()
	audio_hi.volume_db = -80.0
	g.add_child(audio_hi)
	clack = AudioStreamPlayer.new()
	clack.stream = load("res://sounds/ui/stamp_2.ogg")
	clack.pitch_scale = 1.6
	clack.volume_db = -6.0
	g.add_child(clack)
	riser = AudioStreamPlayer.new()
	riser.stream = load("res://sounds/ui/sign.ogg")  # (a pencil signing, as long as the hold)
	riser.volume_db = -6.0
	g.add_child(riser)


func _teardown() -> void:
	_world_shown(true)
	audio.stop()
	audio_hi.stop()
	riser.stop()
	view_rect.modulate.a = 0.0
	_show(false)
	if car != null:
		car.visible = false
	car = null
	for h in heads:
		(h[1] as Node).queue_free()
	heads.clear()
	id = ""
	loading = ""


## A soft round blot (alpha), for the shadow and the headlights' pool.
static func _soft_disc(core: float) -> Texture2D:
	var gr2 := Gradient.new()
	gr2.set_color(0, Color(1, 1, 1, 1))
	gr2.set_color(1, Color(1, 1, 1, 0))
	gr2.add_point(core, Color(1, 1, 1, 0.75))
	var tx := GradientTexture2D.new()
	tx.gradient = gr2
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 128
	tx.height = 128
	return tx


func _car_ready() -> void:
	car = cars[id]
	car.position = Vector3.ZERO
	for other in cars:
		(cars[other] as Node3D).visible = other == id
	_fit_car()
	t = 0.0
	ready3d = true


## A car's size.
static func _dims(c: Node3D) -> Vector3:
	var box := (c.get_child(0) as MeshInstance3D).get_aabb()
	return Vector3(box.size.x, box.size.y, box.size.z)


## The studio fitted to the car being looked at: its measures, where things point on it, its shadow, the
## headlights' pool and glow.
func _fit_car() -> void:
	var mi: MeshInstance3D = car.get_child(0)
	var box := mi.get_aabb()
	length = box.size.x
	height = box.size.y
	width = box.size.z
	var an: Dictionary = car.get_meta("anchors", {})
	anchors3d = {
		"wheel": an.get("wheel", Vector3(length * 0.3, height * 0.28, width * 0.42)),
		"bonnet": an.get("bonnet", Vector3(length * 0.25, height * 0.7, 0)),
		"roof": an.get("roof", Vector3(-length * 0.05, height, 0)),
		"nose": an.get("nose", Vector3(length * 0.5, height * 0.35, 0)),
		"lamp": an.get("lamp", Vector3(length * 0.45, height * 0.4, width * 0.32)),
	}
	(shadow.mesh as QuadMesh).size = Vector2(length * 1.18, width * 1.45)
	shadow.position.y = 0.005
	(pool.mesh as QuadMesh).size = Vector2(length * 1.1, width * 1.6)
	pool.position = Vector3(length * 0.95, 0.006, 0)
	for h in heads:  # (the last car's)
		(h[1] as Node).queue_free()
	heads.clear()
	for side in [-1.0, 1.0]:  # the headlights: the lamp's own glow (its light on the floor is the pool)
		var glow := Sprite3D.new()
		glow.texture = _soft_disc(0.08)
		glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		glow.pixel_size = width * 0.0011
		glow.modulate = Color(1.4, 1.45, 1.6, 0.0)
		glow.shaded = false
		glow.no_depth_test = false
		car_root.add_child(glow)
		var lamp: Vector3 = anchors3d["lamp"]
		glow.position = Vector3(lamp.x, lamp.y, side * absf(lamp.z))
		heads.append([null, glow])


# ---------------------------------------------------------------- every frame

func update(delta: float) -> void:
	if id == "":
		return
	t += delta
	if not ready3d and loading != "":
		if _take(loading):
			_car_ready()
		elif ResourceLoader.load_threaded_get_status("res://cars/models/%s.scn" % loading) == ResourceLoader.THREAD_LOAD_FAILED:
			loading = ""
			opening = false  # (no model: back to the meet rather than stuck on nothing)
			gr.close()
	if ready3d:
		# (closing plays the move backwards, onto the car. Its last stretch, where the 3D car has as good as
		# arrived on its spot and only settles, goes by three times as fast: there the 3D car sat on the spot,
		# looking not quite like its picture, for about a third of a second before the picture took over)
		var quick := 1.0 + 2.0 * (1.0 - smoothstep(0.04, 0.2, p))
		p = move_toward(p, 1.0 if opening else 0.0, delta / OPEN_S * quick)
	elif not opening:
		p = 0.0
	if not opening and (p <= 0.0 or not ready3d):
		_teardown()
		gr.showroom_closed()
		return
	# the walk round: a swipe's speed carries on and settles
	if drag_from == Vector2.INF:
		az_user += az_v * delta
		az_v *= exp(-delta * 2.6)
	if p >= 1.0:
		az_user = wrapf(az_user, -PI, PI)
	if sw_wait != 0 and sw_to == "":
		var ids: Array = Vehicles.ORDER
		if _take(ids[(ids.find(id) + sw_wait + ids.size()) % ids.size()]):
			switch_car(sw_wait)
	if sw_to != "":
		_switch_step(delta)
	if not puffs.is_empty():
		_smoke_step(delta)
		if own_on:
			own_fx.emit(delta, own_at, own_z)
		if own_fx.step(delta, cam, _clear_of_car):
			fx_until = t + 0.05
	_siren_step()
	if handed >= 0.0:
		handed += delta
	if signing:  # held: PURCHASE, or DRIVE for one that's yours
		sig = minf(1.0, sig + delta / SIGN_S)
		if sig >= 1.0:
			signing = false
			if gr.owns(id):
				gr.drive_this(id)  # (the ticket stays filled as it closes)
				g.carry_hold = true  # (still holding when it's back at the meet: it takes off straight away)
				g.launch(id)  # (its engine blips and holds, ready to pull away: the game's engine from here)
				handed = 0.0
			elif gr.buy(id):
				bought_t = 0.0
				sig = 0.0  # (from here the stamp's own sequence clears the hatching)
				g._play("cash", -9.0, 1.0, false)  # the stamp (garage), the till's ring, then the crowd
				g.get_tree().create_timer(0.3).timeout.connect(func() -> void: g._play("cheer", -11.0))
			else:
				sig = 0.0
	elif sig > 0.0 and opening:
		sig = maxf(0.0, sig - delta * 2.5)  # let go early: the pencil lifts and it's rubbed out
	if bought_t >= 0.0:
		bought_t += delta
		var jolt := 0.0
		if bought_t > 0.1 and bought_t < 0.35:
			jolt = (1.0 - (bought_t - 0.1) / 0.25) * 9.0 * g.view.x / 720.0
		var off := Vector2(sin(bought_t * 90.0), cos(bought_t * 77.0)) * jolt
		for l in [back_layer, layer3d, front_layer]:
			(l as CanvasLayer).offset = off
	if ready3d:
		_wink(delta)
		_lights()
		_adapt(delta)
	var wrote := clampf((t - write_from) / write_len, 0.0, 1.0) if opening else 1.0
	var key_f := [snappedf(p, 0.0001), snappedf(az_user, 0.0002), snappedf(wrote, 0.002), snappedf(sig, 0.002), signing, snappedf(sw_t, 0.002), id,
		snappedf(bought_t, 0.002) if bought_t < 1.7 else bought_t >= 0.0, g.view, quality]
	if key_f != last_front:
		last_front = key_f
		front.queue_redraw()
	var flash := 0
	for c in crowd:  # (a phone's flash showing)
		var ft: float = t - float(c["flash"])
		if ft > -0.05 and ft < 0.2:
			flash += 1
	var key_b := [snappedf(p, 0.0001), snappedf(az_user, 0.0002), flash, opening, g.view, snappedf(sw_t, 0.002), id]
	if key_b != last_back:
		last_back = key_b
		back.queue_redraw()


## Smooth on slower phones too: if frames keep running long the 3D is drawn at a lower resolution, a step at
## a time (the drawing and the writing stay sharp); if they're quick again for a good while, one step back.
func _adapt(delta: float) -> void:
	if p < 0.95 or delta > 0.25 or still_3d:  # (nor while the 3D isn't being drawn at all)
		return
	if delta > 1.0 / 48.0:
		slow_t += delta
		fast_t = 0.0
	else:
		fast_t += delta
		slow_t = maxf(0.0, slow_t - delta * 0.5)
	var want := quality
	if slow_t > 1.2 and quality < SCALES.size() - 1:
		want = quality + 1
	elif fast_t > 8.0 and quality > 0:
		want = quality - 1
	if want != quality:
		quality = want
		slow_t = 0.0
		fast_t = 0.0
		var win := DisplayServer.window_get_size()
		vp.size = Vector2i(g.view * clampf(float(win.x) / g.view.x, 1.0, 2.0) * float(SCALES[quality]))
		vp.msaa_3d = Viewport.MSAA_DISABLED if quality >= SCALES.size() - 1 else Viewport.MSAA_2X


func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## The 2D page's camera, as the 3D camera has to match it: pixels on the screen per metre of the car, and
## where the car's centre is on the screen.
func _sprite_match() -> Array:
	# (from the page's camera as it is this frame, after it moved: the viewport's own transform is a frame
	# behind, and while the camera zooms in fast that frame showed as the car sitting off its spot)
	# (nothing here is tied to the meet's layout or the screen: the spot is taken through whatever the parked
	# cars are drawn under, then through the camera, to the screen as it is now)
	var live: bool = spot.get("live", false)
	var cz: float = g.cam.zoom.x * g.depth.spread.x * (1.0 if live else gr.park.global_transform.get_scale().x)
	var on: Vector2 = _spot_now()[0]
	g.depth.focus_now = g.cam.get_screen_center_position()  # (this frame's: depth.gd takes it over a little later)
	var at: Vector2 = g._on_screen(on)
	# (the slant: nearer the eye it is drawn bigger)
	var dy: float = (on - g.depth.focus_now).rotated(-g.cam_rot).y
	cz *= g.depth.eye_d / maxf(g.depth.eye_d - dy * g.depth.pitch.x, 1.0)
	var sheet := String(g.CARS[id]["sheet"])
	var px := int(g.CARS[id]["px"])
	var painted: float = gr.lens.get(sheet, float(g.car_len_px.get(sheet, px * 0.8)))
	var sz: float = px * float(Vehicles.handling(id)["CAR_LEN"]) / maxf(8.0, painted)
	var world_per_m := sz / (length / 0.8)  # (a sprite's frame shows the car's length over 0.8 of it)
	return [cz * world_per_m, at]


## Every frame after the page's camera has moved (drift.gd calls it): the 3D camera follows it.
## The parked car's picture while the close look has it: fully drawn under the 3D car until that has
## faded fully in (a dissolve, nothing seen through the two), then gone before the 3D car moves off it.
func sprite_alpha() -> float:
	return 1.0 - smoothstep(0.05, 0.06, p) if id != "" else 1.0


func late_update() -> void:
	if id != "" and ready3d and vp != null:
		_pose()
		_render_if_changed()


var siren_now := Vector2.ZERO  # a patrol car's light bar: red, blue, 0..1, in steps (the 3D is drawn again only when it changes)
var siren_light: OmniLight3D  # (its light on the floor)
var siren_glow: Array = []  # the glare off each side, red and blue


## The light bar flashing, on a car that has one, whether it stands here or is on its way in or out.
func _siren_step() -> void:
	var lit: Node3D = null
	for which: String in [id, sw_to, sw_from if sw_to != "" else ""]:
		if which != "" and g.CARS[which].get("siren", false) and cars.has(which):
			lit = cars[which]
	if lit == null:
		siren_now = Vector2.ZERO
		if siren_light != null:
			siren_light.visible = false
			for s: Sprite3D in siren_glow:
				s.visible = false
		return
	var on := Siren.beat(t).snappedf(0.2)
	if on != siren_now or siren_light == null or not siren_light.visible:
		siren_now = on
		((lit.get_child(0) as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("siren", on)
		if siren_light == null:
			siren_light = OmniLight3D.new()
			siren_light.omni_range = 7.0
			siren_light.light_specular = 0.4
			car_root.add_child(siren_light)
			for k in 2:
				for size: float in [2.6, 1.0]:  # (wide and faint, and close in)
					var s := Sprite3D.new()
					s.texture = Siren._glow()
					s.pixel_size = size / 64.0
					var m := StandardMaterial3D.new()
					m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
					m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
					m.no_depth_test = true
					m.albedo_texture = s.texture
					s.material_override = m
					car_root.add_child(s)
					siren_glow.append(s)
		siren_light.visible = true
		siren_light.light_color = Siren.RED if on.x >= on.y else Siren.BLUE
		siren_light.light_energy = maxf(on.x, on.y) * 9.0
		for i in 4:
			var b := on[i / 2]
			(siren_glow[i] as Sprite3D).visible = b > 0.0
			((siren_glow[i] as Sprite3D).material_override as StandardMaterial3D).albedo_color = Color(Siren.RED if i < 2 else Siren.BLUE, b * (0.5 if i % 2 == 0 else 0.75))
	for i in 4:
		(siren_glow[i] as Sprite3D).position = lit.transform * Vector3(-0.18, 1.45, 0.4 if i < 2 else -0.4)
	siren_light.position = lit.position + Vector3(-0.2, 1.9, 0.9 if siren_now.x >= siren_now.y else -0.9)


## The 3D is drawn only while something in it changes (the camera, a light, the headlights, a fade): a
## still picture stays on screen as it was last drawn, and the phone's graphics rest.
func _render_if_changed() -> void:
	var ha := (heads[0][1] as Sprite3D).modulate.a if not heads.is_empty() else 0.0
	var key := [cam.global_transform, cam.fov, cam.h_offset, cam.v_offset, sun.light_energy, key.light_energy,
		key.global_transform, rim.light_energy, rim.global_transform, glint.light_energy, glint.position,
		env.ambient_light_energy, ha, (pool.material_override as StandardMaterial3D).albedo_color,
		(shadow.material_override as StandardMaterial3D).albedo_color.a, (marks.material_override as StandardMaterial3D).albedo_color.a,
		vp.size, vp.msaa_3d, car_root.global_transform, sw_t if sw_to != "" else -1.0, id, t if t < fx_until else -1.0, lids[0], lids[1], siren_now]
	if key == last_3d:
		still_frames += 1
	else:
		still_frames = 0
		last_3d = key
	still_3d = still_frames >= 2  # (drawn once more after the last change, then left)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if still_3d else SubViewport.UPDATE_ALWAYS


## The camera: at the start exactly the sprite's view (from overhead, 30 degrees off, almost no
## perspective, the car's centre where the sprite is); along the move, lower, round to the three-quarter
## view, closer and wider, the car settling low in the middle of the screen.
func _pose() -> void:
	var m := _sprite_match()
	var e := _ease(smoothstep(0.06, 1.0, p))
	var ang: float = _spot_now()[1] - g.cam_rot
	var nose_az := PI * 0.5 - ang  # where the nose points, as the camera's angle round the car
	var hero_az := nose_az + HERO_AZ
	# the shorter way round; kept continuous frame to frame (the car you drive turns as it goes: wrapped
	# afresh each frame, crossing round the back made the camera jump a whole turn while flying back)
	if is_inf(swing_c):
		swing_c = wrapf(hero_az, -PI, PI)
	else:
		swing_c += wrapf(hero_az - swing_c, -PI, PI)
	if p >= 1.0:
		swing_c = wrapf(swing_c, -PI, PI)  # (fully in, a whole turn either way is the same picture)
	var swing := swing_c
	var az := swing * e + az_user * smoothstep(0.85, 1.0, p)
	var el := deg_to_rad(lerpf(60.0, HERO_EL, e))
	var fov := lerpf(1.0, HERO_FOV, pow(e, 0.7))
	var ppm0: float = m[0]
	var rel := az - nose_az  # how much of its side the camera sees: the car is fitted to the screen's width
	var seen: float = maxf(absf(length * sin(rel)) + absf(width * cos(rel)), length * 0.82)  # (nose-on, the near end looms: never closer than this)
	var k: float = g.view.x / 720.0
	var free_top: float = g._top() + 320.0 * k  # (under the name and the stats)
	var free_bot: float = g.view.y - 250.0 * k - ROW_H * k  # (above the row of figures, the price and the line to sign)
	var tall: float = height + width * 0.25  # (what the camera sees of it top to bottom, from this low)
	var ppm1: float = minf(g.view.x * 0.92 / maxf(seen, width), maxf(free_bot - free_top, 160.0 * k) * 0.62 / tall)
	var ppm := exp(lerpf(log(ppm0), log(ppm1), e))  # pixels per metre at the car
	ppm_now = ppm
	arrow_y = (free_top + free_bot) * 0.5 + tall * ppm1 * 0.1
	var at0: Vector2 = m[1]
	var at1 := Vector2(g.view.x * 0.5, (free_top + free_bot) * 0.5 + tall * ppm1 * 0.42)  # (its ground, below its middle)
	var at := at0.lerp(at1, e)
	var dist: float = g.view.y / (2.0 * tan(deg_to_rad(fov) * 0.5) * ppm)
	var look := Vector3(0, height * 0.3 * e, 0)
	cam.fov = fov
	cam.near = maxf(0.05, dist - length * 3.0)
	cam.far = dist + length * 40.0
	cam.position = look + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * dist
	cam.look_at(look, Vector3.UP)
	cam.h_offset = -(at.x - g.view.x * 0.5) / ppm
	cam.v_offset = (at.y - g.view.y * 0.5) / ppm
	car_root.rotation.y = -ang
	view_rect.modulate.a = smoothstep(0.0, 0.05, p)  # (over the picture, which stays fully drawn under it: see sprite_alpha)
	_set_alpha(shadow, 0.85 * smoothstep(0.15, 0.6, p))  # (parked, the sprite has its own)


## The page under the close look, drawn or not. Set on the renderer directly: hiding the node itself made
## every drawing on the page draw itself again from scratch when shown (two long frames on closing).
var world_shown := true


func _world_shown(on: bool) -> void:
	if on == world_shown or not is_instance_valid(g.world):
		return
	world_shown = on
	RenderingServer.canvas_item_set_visible(g.world.get_canvas_item(), on)


## A fade on a material, set only when it has changed (a material changed every frame made the phone's
## graphics driver allocate memory every frame).
func _set_alpha(mi: MeshInstance3D, a: float) -> void:
	var m := mi.material_override as StandardMaterial3D
	a = snappedf(a, 0.01)
	if not is_equal_approx(m.albedo_color.a, a):
		m.albedo_color.a = a


## The light: the sprites' flat light at the hand-over, then the lamp clacks on and the studio takes over.
func _lights() -> void:
	var on := smoothstep(0.09, 0.16, p)
	var flick := 1.0
	if opening and p > 0.09 and p < 0.2:  # a lamp catching: a stutter before it holds
		flick = 0.55 + 0.45 * (1.0 if fposmod(t * 23.0, 1.0) > 0.5 else 0.0)
	if opening and p >= 0.09 and not clack.has_meta("done"):
		clack.set_meta("done", true)
		if Game.sound_on:
			clack.play()
	sun.light_energy = 1.25 * (1.0 - on)
	var amb := snappedf(lerpf(0.55, 0.16, on), 0.01)
	if not is_equal_approx(env.ambient_light_energy, amb):
		env.ambient_light_energy = amb
	# the lights stand round the camera's view, so the car is always lit for the picture
	var az := cam.global_position
	var flat := Vector3(az.x, 0, az.z).normalized()
	var side := flat.cross(Vector3.UP)
	key.position = Vector3(0, height + 3.2, 0) + flat * 1.2 - side * 0.8
	key.look_at(Vector3(0, 0.3, 0), Vector3.UP)
	key.light_energy = 7.5 * on * flick
	rim.light_energy = 1.4 * on
	rim.look_at_from_position(-flat * 6.0 + Vector3.UP * 2.0 + side * 2.0, Vector3.ZERO, Vector3.UP)
	# the glint: once the camera has arrived, a small light passes over from back to front
	var gt := clampf((t - OPEN_S * 0.75) / 1.1, 0.0, 1.0) if opening else 1.0
	glint.light_energy = 6.0 * sin(gt * PI) * on
	glint.position = Vector3(0, height + 0.9, 0) + flat.rotated(Vector3.UP, lerpf(1.6, -1.6, gt)) * length * 0.55
	# the headlights flick on, twice
	var ht := t - OPEN_S * 0.9
	var lamps := 0.0
	if opening and ht > 0.0:
		lamps = 1.0 if (ht > 0.32 or (ht > 0.0 and ht < 0.08)) else 0.0
	elif not opening:
		lamps = minf(smoothstep(0.6, 0.9, p), lamps_last)
	if sw_to != "":
		lamps = 0.0  # (off while the cars change; on again with the next one's glow)
	if opening:
		lamps_last = lamps
	var to_cam := (car_root.global_transform.affine_inverse() * cam.global_position).normalized()
	var facing := smoothstep(0.0, 0.45, to_cam.x)  # (a lamp only glows at you from in front)
	var wide: Array = [1.0, 1.0]  # (how open each lamp is: the pop-ups' light goes with them as they fold)
	if car == lid_car and car != null:
		wide = [1.0 - smoothstep(0.0, 0.7, lids[0]), 1.0 - smoothstep(0.0, 0.7, lids[1])]
	for k in heads.size():
		var h: Array = heads[k]
		var ga := snappedf(0.7 * lamps * facing * float(wide[k]), 0.02)
		if not is_equal_approx((h[1] as Sprite3D).modulate.a, ga):
			(h[1] as Sprite3D).modulate.a = ga
	var pc := Color(0.16, 0.17, 0.2) * snappedf(lamps * (float(wide[0]) + float(wide[1])) * 0.5, 0.02)
	var pm := pool.material_override as StandardMaterial3D
	if not pm.albedo_color.is_equal_approx(pc):
		pm.albedo_color = pc
	# a phone's flash from the crowd now and then (the glint's light, moved to them)
	var fl := 0.0
	for c in crowd:
		if c["pose"] in ["phone", "phone_high", "dslr", "crouch"]:
			var ft: float = t - float(c["flash"])
			if ft > 0.0 and ft < 0.12 and gt >= 1.0:
				fl = maxf(fl, 1.0 - ft / 0.12)
				if not c.has("shot") and opening:
					c["shot"] = true
					g._play("shutter", -16.0, 1.0 + randf_range(-0.12, 0.12))
				glint.position = _crowd_at(c) * 0.45 + Vector3(0, 1.6, 0)
	if fl > 0.0:
		glint.light_energy = 3.5 * fl * on
	_set_alpha(marks, 0.95 * smoothstep(0.15, 0.55, p))
	# once the drawn showroom covers the page, the page isn't drawn underneath at all
	_world_shown(p < 0.6)
	# the engine: a blip of revs as the headlights come on, then a low idle
	var rt := t - OPEN_S * 0.95
	var rpm := 900.0
	if rt > 0.0:
		rpm = 900.0 + 5200.0 * exp(-pow((rt - 0.35) / 0.22, 2.0)) + 2600.0 * exp(-pow((rt - 1.05) / 0.18, 2.0))
	var revving := false  # (held to drive: the rising tone now, not the engine; it starts when the hold fills)
	var vol := 0.0 if not Game.sound_on else maxf(smoothstep(0.0, 0.2, rt), 1.0 if revving else 0.0) * (0.45 + 0.5 * clampf((rpm - 900.0) / 5000.0, 0.0, 1.0)) * p
	if handed >= 0.0:
		vol *= 1.0 - smoothstep(0.0, 0.2, handed)  # (crossfading into the game's engine, which has its revs now)
	# the car's own engine: a loop low in its revs and one high, crossfading as it revs
	var eng: Dictionary = g.ENGINES.get(id, g.ENGINES["generic"])
	if audio_car != id:
		audio_car = id
		var lo := 2000.0
		var hi := 5000.0
		if eng.has("rpm"):
			audio.stream = load("res://sounds/engines/%s/on_%d.wav" % [eng.get("as", id), lo])
			audio_hi.stream = load("res://sounds/engines/%s/on_%d.wav" % [eng.get("as", id), hi])
		else:
			audio.stream = load("res://sounds/engine_generic/loop_5.ogg")
			audio_hi.stream = audio.stream
			lo = 3000.0
			hi = 3000.0
		audio.set_meta("base", lo)
		audio_hi.set_meta("base", hi)
		audio.stop()
		audio_hi.stop()
	var w_hi := smoothstep(2200.0, 4800.0, rpm)
	for pair in [[audio, 1.0 - w_hi], [audio_hi, w_hi]]:
		var pl: AudioStreamPlayer = pair[0]
		var gv: float = vol * sqrt(float(pair[1]))
		if gv > 0.001:
			if not pl.playing:
				pl.play()
			pl.volume_db = linear_to_db(gv) - 6.0
			pl.pitch_scale = clampf(rpm / float(pl.get_meta("base", 3000.0)), 0.4, 2.2)
		elif pl.playing:
			pl.stop()


# ---------------------------------------------------------------- a wink (pop-up headlights)

const WINK_WAIT := 0.45  # seconds it stands still before it winks
const WINK_SHUT := 0.2  # a lid going down, staying down, coming up, and the wait before the other one
const WINK_HOLD := 0.07
const WINK_OPEN := 0.34
const WINK_GAP := 0.16


## How far shut a lid is, `s` seconds into its own wink: down smoothly, a moment's rest, up again and the least bit
## past open before it settles. It starts and ends at 0, standing still.
static func _lid(s: float) -> float:
	if s <= 0.0 or s >= WINK_SHUT + WINK_HOLD + WINK_OPEN:
		return 0.0
	if s < WINK_SHUT:
		return smoothstep(0.0, WINK_SHUT, s)
	var u := clampf((s - WINK_SHUT - WINK_HOLD) / WINK_OPEN, 0.0, 1.0)
	return 1.0 - smoothstep(0.0, 0.72, u) - 0.05 * pow(sin(PI * clampf((u - 0.5) / 0.5, 0.0, 1.0)), 2.0)


## A car with pop-up headlights winks once it has come in and stopped: one eye, then the other. Sent away in the
## middle of it, its lids come up quickly from wherever they are, so they're open when its picture takes over.
func _wink(delta: float) -> void:
	var still: bool = opening and p >= 1.0 and sw_to == "" and handed < 0.0
	if still and lid_car != car:
		_set_lids(0.0, 0.0)  # (the last one's, by now out of sight)
		lid_car = car if car.has_meta("fold") else null
		wink_t = -1.0
	if lid_car == null:
		return
	if not still:
		wink_t = -1.0
		if lids[0] != 0.0 or lids[1] != 0.0:
			_set_lids(move_toward(lids[0], 0.0, delta / 0.2), move_toward(lids[1], 0.0, delta / 0.2))
		if not opening or sw_to != "":
			lid_done = false
		return
	if lid_done:
		return
	wink_t = maxf(0.0, wink_t) + minf(delta, 0.05)  # (a long frame holds it up a moment: it never skips a piece)
	var one := WINK_SHUT + WINK_HOLD + WINK_OPEN
	var s := wink_t - WINK_WAIT
	_set_lids(_lid(s), _lid(s - one - WINK_GAP))
	lid_done = s >= one * 2.0 + WINK_GAP


func _set_lids(a: float, b: float) -> void:
	lids[0] = a
	lids[1] = b
	if lid_car == null or not is_instance_valid(lid_car):
		return
	var fold: float = lid_car.get_meta("fold")
	for k in 2:
		var pod: Node3D = lid_car.get_node("LampB" if k == 0 else "LampA")  # (in the order of `heads`)
		pod.rotation.z = fold * float(lids[k])


# ---------------------------------------------------------------- changing car (the arrows)

var arrow_y := 0.0  # where the arrows sit, beside the car


## The next car (side 1) or the one before (-1), all five, the one you drive among them: this one drives
## off ahead, the next drives in from behind it and pulls up where it stood.
func switch_car(side: int) -> void:
	if not opening or p < 1.0 or sw_to != "" or signing or (bought_t >= 0.0 and bought_t < 1.6):
		sw_wait = 0  # (a waiting press is dropped, not made later by surprise)
		return
	var ids: Array = Vehicles.ORDER
	var i := ids.find(id)
	var next: String = ids[(i + side + ids.size()) % ids.size()]
	if not cars.has(next) and not _take(next):  # (most are ready by now: one still loading changes once it's in)
		_request(next)
		sw_wait = side
		return
	sw_wait = 0
	g._play("swoosh", -5.0)
	sw_from = id
	sw_to = next
	sw_screech = false
	sw_t = 0.0
	sw_dims = [_dims(cars[id]), _dims(cars[next])]
	_clear_skids()
	own_fx.start(String(g.CARS[next].get("fx", "")))
	var c: Node3D = cars[next]
	c.visible = false
	c.position = Vector3.ZERO
	c.rotation = Vector3.ZERO


## A frame of the change: the one leaving pulls away (its nose lifting as it goes), the next rolls in and
## brakes to a stop (its nose dipping), quickly; the framing eases from one car's size to the other's.
func _switch_step(delta: float) -> void:
	sw_t = minf(1.0, sw_t + delta / SW_S)
	var u := sw_t
	var out: Node3D = cars[sw_from]
	var inn: Node3D = cars[sw_to]
	var reach: float = g.view.x / maxf(ppm_now, 1.0) * 1.4 + maxf((sw_dims[0] as Vector3).x, (sw_dims[1] as Vector3).x)  # (well off the screen)
	var a := clampf(u / 0.55, 0.0, 1.0)
	out.position.x = reach * a * a * a
	out.rotation.z = 0.04 * sin(PI * a)
	out.visible = a < 1.0
	var b := clampf((u - 0.45) / 0.55, 0.0, 1.0)
	inn.visible = b > 0.0
	inn.position.x = -reach * pow(1.0 - b, 3.0)
	inn.rotation.z = -0.05 * sin(PI * b) * b
	_brake_fx(inn, b)
	if b > 0.3 and not sw_screech:
		sw_screech = true
		g._play("screech", -18.0)
	var dm: Vector3 = sw_dims[0].lerp(sw_dims[1], smoothstep(0.3, 0.7, u))
	length = dm.x
	height = dm.y
	width = dm.z
	shadow.position.x = out.position.x if u < 0.5 else inn.position.x
	pool.position.x = (out.position.x if u < 0.5 else inn.position.x) + length * 0.95
	if u >= 0.5 and id != sw_to:  # halfway: it's the next car's look now (its details, its ticket, its spot)
		id = sw_to
		spot = gr.spot_for(id)
		gr.switched_to(id)
		car = inn
		var keep := Vector3(length, height, width)
		_fit_car()
		length = keep.x
		height = keep.y
		width = keep.z
		sig = 0.0
		bought_t = -1.0
		write_from = t + 0.1
		write_len = 0.55
		last_front = []
	if sw_t >= 1.0:
		out.position = Vector3.ZERO
		out.rotation = Vector3.ZERO
		out.visible = false
		inn.position = Vector3.ZERO
		inn.rotation = Vector3.ZERO
		shadow.position.x = 0.0
		var d: Vector3 = sw_dims[1]
		length = d.x
		height = d.y
		width = d.z
		pool.position.x = length * 0.95
		sw_from = ""
		sw_to = ""
		sw_t = 0.0


## The braking: soft grey tyre smoke rolling up behind the rear tyres, little bits of rubber flicked out,
## and four dark skid marks laid on the floor, fading in from where the brakes bit to where it stops.
func _make_brake_fx() -> void:
	# the smoke: a pool of puffs, each a sprite facing the camera, moved, swelled and faded here every frame
	# (the engine's particle node, in this renderer, now and then drew one puff solid black: the black disc
	# round the rear wheel after a change of car)
	var tex := _smoke_tex()
	for i in PUFFS:
		var spr := Sprite3D.new()
		spr.texture = tex
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.shaded = false
		spr.double_sided = true
		spr.pixel_size = 1.0 / float(tex.get_width())  # (1 m across at scale 1)
		spr.render_priority = 10  # (over the floor's shadow, marks and skids)
		spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spr.visible = false
		car_root.add_child(spr)
		puffs.append({"spr": spr, "on": false, "p": Vector3.ZERO, "v": Vector3.ZERO, "age": 0.0, "life": 1.0, "s0": 1.0})
	own_fx = StudioFx.new()
	car_root.add_child(own_fx)
	var bit := StandardMaterial3D.new()
	bit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bit.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bit.albedo_color = Color(0.07, 0.07, 0.08)
	var bq := QuadMesh.new()
	bq.size = Vector2(0.035, 0.035)
	bq.material = bit
	grit = CPUParticles3D.new()
	grit.mesh = bq
	grit.emitting = false
	grit.amount = 30
	grit.lifetime = 0.7
	grit.local_coords = false
	grit.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	grit.emission_box_extents = Vector3(0.05, 0.02, 0.8)
	grit.direction = Vector3(-1, 0.5, 0)
	grit.spread = 40.0
	grit.initial_velocity_min = 1.5
	grit.initial_velocity_max = 3.5
	grit.gravity = Vector3(0, -9.8, 0)
	grit.scale_amount_min = 0.6
	grit.scale_amount_max = 1.3
	car_root.add_child(grit)
	var dark := Gradient.new()  # along each mark: faint where the brakes bit, darkest where it stopped
	dark.set_color(0, Color(0.04, 0.04, 0.05, 0.3))
	dark.set_color(1, Color(0.04, 0.04, 0.05, 0.92))
	var dt := GradientTexture2D.new()
	dt.gradient = dark
	dt.width = 64
	dt.height = 4
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = dt
	sm.disable_receive_shadows = true
	for k in 4:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.orientation = PlaneMesh.FACE_Y
		q.size = Vector2(1.0, 0.22)
		mi.mesh = q
		mi.material_override = sm if k < 2 else _lighter(sm)
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		car_root.add_child(mi)
		skids.append(mi)


## A puff of smoke: lumpy and wispy (noise, layered at two scales), thicker in the middle, fading to nothing
## at its ragged edge. Made once.
static var smoke_tex_c: Texture2D
static func _smoke_tex() -> Texture2D:
	if smoke_tex_c != null:
		return smoke_tex_c
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = 4
	nz.frequency = 0.045
	nz.seed = 11
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_LA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var r := d.length()
			var lump := 0.5 + 0.5 * nz.get_noise_2d(x, y)  # 0..1
			var edge := 1.0 - smoothstep(0.35 + 0.35 * lump, 1.0, r)  # (a ragged, lumpy edge)
			var a := clampf(edge * (0.55 + 0.75 * lump), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	smoke_tex_c = ImageTexture.create_from_image(img)
	return smoke_tex_c


## The front tyres' marks: the same, lighter (most of the braking is done by the fronts, but the locked
## rears drag darker).
static func _lighter(m: StandardMaterial3D) -> StandardMaterial3D:
	var l := m.duplicate() as StandardMaterial3D
	l.albedo_color = Color(1, 1, 1, 0.6)
	return l


func _clear_skids() -> void:
	for sk in skids:
		(sk as MeshInstance3D).visible = false
	smoke_on = false
	own_on = false
	if own_fx != null and is_instance_valid(own_fx):
		own_fx.start("")
	smoke_car = null
	puffs_on = 0
	for pf in puffs:
		pf["on"] = false
		(pf["spr"] as Sprite3D).visible = false
	if grit != null:
		grit.emitting = false


const PUFFS := 44
const PUFF_RATE := 60.0  # puffs a second while braking (about 25 in the air at most: each is a see-through layer for the phone to draw)
const PUFF_RAMP := [[0.0, 0.0], [0.06, 0.9], [0.3, 0.6], [0.7, 0.22], [1.0, 0.0]]  # (age, opacity): dense where it's made, thinning


## A puff (centre `q`, its size `r`) pushed out of the car's body, the shortest way (a side, the back, the
## front or over the top), and its drift into the car stopped: it rolls round the car, as smoke does, and
## never shows inside it (through the glass, round the seats).
func _clear_of_car(q: Vector3, v: Vector3, r: float, pf: Dictionary) -> Vector3:
	if smoke_car == null:
		return q
	var c := smoke_car.position
	var h := smoke_box + Vector3(r, r * 0.6, r)
	var d := q - Vector3(c.x, 0.0, c.z)
	if absf(d.x) >= h.x or absf(d.z) >= h.z or q.y >= h.y:
		return q
	var out_x := h.x - absf(d.x)
	var out_z := h.z - absf(d.z)
	var out_y := h.y - q.y
	if out_z <= out_x and out_z <= out_y:
		q.z += signf(d.z if d.z != 0.0 else 1.0) * out_z
		if v.z * d.z < 0.0:
			v.z = -v.z * 0.3
	elif out_x <= out_y:
		q.x += signf(d.x if d.x != 0.0 else -1.0) * out_x
		if v.x * d.x < 0.0:
			v.x = -v.x * 0.3
	else:
		q.y += out_y
		v.y = maxf(v.y, 0.2)
	pf["v"] = v
	return q


## The tyre smoke, every frame: new puffs at the rear tyres while braking; each rises (warm), slows, swells
## fast at first then slowly (billowing, not a balloon), turns from white to a light grey and fades.
func _smoke_step(delta: float) -> void:
	if not smoke_on and puffs_on == 0:
		return
	if smoke_on:
		smoke_acc += PUFF_RATE * delta
		while smoke_acc >= 1.0:
			smoke_acc -= 1.0
			var best: Dictionary = puffs[0]
			for pf in puffs:  # (a free one, else the oldest)
				if not pf["on"]:
					best = pf
					break
				if float(pf["age"]) / float(pf["life"]) > float(best["age"]) / float(best["life"]):
					best = pf
			best["on"] = true
			best["age"] = 0.0
			best["life"] = randf_range(1.3, 2.0)
			best["s0"] = randf_range(0.7, 1.1)
			var side := 1.0 if randf() < 0.5 else -1.0  # (off one of the rear tyres, at its outer edge: never from inside the car)
			best["p"] = smoke_at + Vector3(randf_range(-0.3, 0.15), randf_range(0.02, 0.12), side * (smoke_z + randf_range(0.05, 0.25)))
			best["v"] = Vector3(randf_range(-1.6, -0.5), randf_range(0.4, 1.2), side * randf_range(0.2, 0.9))  # back, up, and out from its side
			var sp3: Sprite3D = best["spr"]
			sp3.flip_h = randf() < 0.5  # (no two puffs alike)
			sp3.flip_v = randf() < 0.5
	var any := false
	puffs_on = 0
	for pf in puffs:
		if not pf["on"]:
			continue
		var age: float = float(pf["age"]) + delta
		var life: float = pf["life"]
		var spr: Sprite3D = pf["spr"]
		if age >= life:
			pf["on"] = false
			spr.visible = false
			continue
		any = true
		puffs_on += 1
		pf["age"] = age
		var v: Vector3 = pf["v"]
		v.y += 0.6 * delta
		v *= exp(-0.8 * delta)
		pf["v"] = v
		var np: Vector3 = Vector3(pf["p"]) + v * delta
		var ua := age / life
		var size0: float = float(pf["s0"]) * (lerpf(0.35, 1.4, smoothstep(0.0, 0.25, ua)) if ua < 0.25 else lerpf(1.4, 3.0, (ua - 0.25) / 0.75))
		np = _clear_of_car(np, v, size0 * 0.32, pf)
		pf["p"] = np
		var u := age / life
		var grow := lerpf(0.35, 1.4, smoothstep(0.0, 0.25, u)) if u < 0.25 else lerpf(1.4, 3.0, (u - 0.25) / 0.75)
		var a := 0.0
		for i in range(1, PUFF_RAMP.size()):
			if u <= float(PUFF_RAMP[i][0]):
				var u0: float = PUFF_RAMP[i - 1][0]
				a = lerpf(float(PUFF_RAMP[i - 1][1]), float(PUFF_RAMP[i][1]), (u - u0) / (float(PUFF_RAMP[i][0]) - u0))
				break
		spr.position = pf["p"]
		spr.scale = Vector3.ONE * float(pf["s0"]) * grow
		spr.modulate = Color(1.0, 0.99, 0.97).lerp(Color(0.84, 0.85, 0.88), u) * Color(1, 1, 1, a)
		spr.visible = true
	if any:
		fx_until = t + 0.05  # (the 3D is drawn again while any is in the air)


## A frame of the next car braking in (`b` 0..1 of its arrival): the smoke and bits come off its rear tyres
## while it's slowing hard, and the marks stretch from where the brakes bit to under its tyres.
func _brake_fx(c: Node3D, b: float) -> void:
	var an: Dictionary = c.get_meta("anchors", {})
	var dm := _dims(c)
	var wheel: Vector3 = an.get("wheel", Vector3(dm.x * 0.3, 0.3, dm.z * 0.42))
	var half_track: float = absf(wheel.z)
	var fx: float = wheel.x
	var rx: float = -wheel.x
	var braking := b > 0.3 and b < 0.97
	smoke_on = braking and own_fx.kind == ""
	own_on = braking and own_fx.kind != ""
	grit.emitting = braking and b < 0.8
	var rear := Vector3(c.position.x + rx, 0.05, 0.0)
	smoke_at = rear
	smoke_z = half_track
	if Vehicles.EXHAUST.has(sw_to):
		var ex: Vector3 = Vehicles.EXHAUST[sw_to] * (dm.x / float(Vehicles.SPECS[sw_to]["len"]))
		own_at = Vector3(c.position.x + ex.x, ex.y, 0.0)
		own_z = ex.z
	smoke_car = c
	smoke_box = Vector3(dm.x * 0.5, dm.y * 0.92, dm.z * 0.5)
	grit.position = rear
	grit.emission_box_extents = Vector3(0.05, 0.02, half_track)
	if braking:
		fx_until = t + 2.1
	if b <= 0.35:
		skid_from = c.position.x
		return
	var k := 0
	for side in [1.0, -1.0]:  # rear right, rear left
		_skid(skids[k], skid_from + rx, c.position.x + rx, side * half_track)
		k += 1
	for side in [1.0, -1.0]:
		_skid(skids[k], skid_from + fx, c.position.x + fx, side * half_track)
		k += 1


func _skid(mi: MeshInstance3D, x0: float, x1: float, z: float) -> void:
	var len := maxf(x1 - x0, 0.01)
	(mi.mesh as QuadMesh).size = Vector2(len, 0.22)
	mi.position = Vector3((x0 + x1) * 0.5, 0.004, z)
	mi.visible = true


## Where the car being looked at is on the page, and which way it faces: its parking spot (through
## whatever the parked cars are drawn under), or, for the car you drive, where it is right now.
func _spot_now() -> Array:
	if spot.get("live", false):
		# (fully in, the picture doesn't depend on which way it's facing: the whole studio turns with it.
		# Held still then, or the 3D was drawn again every frame for nothing as it drove its tricks)
		if opening and p >= 1.0 and spot.has("held"):
			return [g.pos, float(spot["held"])]
		spot["held"] = float(g.heading)
		return [g.pos, float(g.heading)]
	var xf: Transform2D = gr.park.global_transform
	return [xf * Vector2(spot["p"]), float(spot["ang"]) + xf.get_rotation()]


## The two arrows, in white pencil either side of the car.
func _arrows(n: Node2D, a: float) -> void:
	if bought_t >= 0.0 and bought_t < 1.6:
		return
	var k: float = g.view.x / 720.0
	for side in [-1, 1]:
		var x: float = 36.0 * k if side < 0 else g.view.x - 36.0 * k
		var tip := Vector2(x, arrow_y)
		var back := Vector2(x - side * 18.0 * k, arrow_y)
		sp._stroke(n, [back + Vector2(0, -26) * k, tip, back + Vector2(0, 26) * k], 3.0 * k, Color(CHALK, 0.85 * a), 3800 + side, 0.5)
		hit["arrow%d" % side] = Rect2(Vector2(x - 50.0 * k, arrow_y - 60.0 * k), Vector2(100, 120) * k)


# ---------------------------------------------------------------- input (screen points)

func press(at: Vector2) -> void:
	if not opening or p < 0.9:
		return
	for side in [-1, 1]:  # the arrows: the car before, the car after
		if (hit.get("arrow%d" % side, Rect2()) as Rect2).has_point(at):
			switch_car(side)
			return
	if (hit.get("close", Rect2()) as Rect2).has_point(at):
		gr.close()
		return
	if sw_to != "":
		return  # (the ticket is the last car's until halfway: held now, it would buy or drive the next one)
	if (hit.get("sig", Rect2()) as Rect2).has_point(at):
		if gr.owns(id):
			if bought_t >= 0.0 and bought_t < 1.6:
				return  # (the stamp is still coming down)
			if id != gr.current():
				signing = true  # (held to drive, as it was held to buy, with the same rising tone: the engine
				if Game.sound_on:  # itself is heard once it starts, as the hold fills)
					riser.play()
			return
		if gr.coins() >= int(Vehicles.PRICES[id]):
			signing = true
			if Game.sound_on:
				riser.play()
		else:
			Sfx.reject()
		return
	drag_from = at  # anywhere else: a swipe round the car
	drag_last = at.x
	drag_moved = 0.0
	az_v = 0.0


func drag(at: Vector2) -> void:
	if drag_from == Vector2.INF:
		return
	var dx := at.x - drag_last
	drag_last = at.x
	drag_moved += absf(dx)
	var turn: float = -dx / g.view.x * PI * 0.95
	az_user += turn
	az_v = lerpf(az_v, turn / maxf(g.get_process_delta_time(), 0.008), 0.5)


func release() -> void:
	if signing:
		riser.stop()  # (let go before it filled: the tone stops with the pencil)
	signing = false
	drag_from = Vector2.INF


# ---------------------------------------------------------------- drawing

## A point on the floor / in the room, on the screen.
func _scr(w: Vector3) -> Vector2:
	var vpx := Vector2(vp.size)
	return cam.unproject_position(w) / vpx * g.view


## Where one of the crowd stands: round the car's turntable, so they turn with it (and with the floor).
func _crowd_at(cr: Dictionary) -> Vector3:
	return car_root.global_transform * Vector3(cr["pos"])


func _behind(w: Vector3) -> bool:
	return cam.global_position.distance_to(w) > cam.global_position.distance_to(Vector3.ZERO)


## Behind the car: the paper, the night, the lamp's pool of light, the floor's old tyre rings, the crowd.
func _draw_back(n: Node2D) -> void:
	if debug_no2d:
		return
	if not ready3d:
		return
	var vs: Vector2 = g.view
	var a := smoothstep(0.12, 0.55, p)
	if a <= 0.0:
		return
	var paper: Texture2D = g.paper.texture
	n.draw_texture_rect_region(paper, Rect2(Vector2.ZERO, vs), Rect2(Vector2.ZERO, vs * 1.4), Color(0.93, 0.92, 0.88, a))
	# night: graphite dark round a pool of light where the car stands
	var c := _scr(Vector3.ZERO)
	var rad := clampf(length * _ppm() * 0.62, vs.x * 0.3, vs.x * 0.9)
	_dark(n, c + Vector2(0, -rad * 0.15), rad, a)
	# the crowd behind the car
	for cr in crowd:
		if _behind(_crowd_at(cr)):
			_person(n, cr, a)


func _ppm() -> float:
	var d := cam.global_position.distance_to(Vector3.ZERO)
	return g.view.y / (2.0 * d * tan(deg_to_rad(cam.fov) * 0.5))


## Graphite night, shaded by hand: the page dark all round, soft, lifting to the pool of lamp light the
## car stands in; pencil hatching over the dark, thinning out towards the light.
func _dark(n: Node2D, c: Vector2, rad: float, a: float) -> void:
	var vs: Vector2 = g.view
	_textures()
	var r := Vector2(rad * 1.5, rad * 1.1) * 2.0
	var box := Rect2(c - r, r * 2.0)
	for band in [Rect2(0, 0, vs.x, box.position.y), Rect2(0, box.end.y, vs.x, vs.y - box.end.y), Rect2(0, box.position.y, box.position.x, box.size.y), Rect2(box.end.x, box.position.y, vs.x - box.end.x, box.size.y)]:
		if band.size.x > 0.0 and band.size.y > 0.0:
			n.draw_rect(band, Color(0.07, 0.07, 0.1, 0.96 * a))  # (beyond the gradient: dark)
	# the pool: the gradient over the paper, the full dark painted round it
	n.draw_texture_rect(night, box, false, Color(1, 1, 1, a))
	n.draw_texture_rect(hatch, Rect2(Vector2.ZERO, vs), true, Color(1, 1, 1, 0.28 * a))


## One of the crowd: a quick stick figure in white pencil, standing on the floor (its little shadow under
## its feet), the size the camera sees it at. Each has their own way of standing: holding a phone up,
## a camera to the eye, crouched for a low shot, arms crossed, hands in pockets, pointing, a drink, a cap,
## a hood. Drawn twice a hair apart, as a quick sketch is.
func _person(n: Node2D, cr: Dictionary, a: float) -> void:
	var w: Vector3 = _crowd_at(cr)
	var foot := _scr(w)
	var head := _scr(w + Vector3(0, float(cr["h"]), 0))
	var hgt := foot.y - head.y
	if hgt < 8.0 or hgt > g.view.y * 0.34:
		return
	var sd: int = cr["sd"]
	var col := Color(CHALK, (0.5 + 0.35 * smoothstep(40.0, 140.0, hgt)) * a)
	var lw := maxf(1.1, hgt / 45.0)
	var sx: float = float(cr["sx"]) * float(cr["flip"])
	var lean: float = cr["lean"]
	var pt := func(x: float, y: float) -> Vector2: return foot + Vector2((x + lean * y) * sx * hgt, -y * hgt)
	# its shadow on the floor
	var sh := PackedVector2Array()
	for i in 10:
		var an := TAU * i / 10.0
		sh.append(_scr(w + Vector3(cos(an) * 0.32, 0, sin(an) * 0.2)))
	n.draw_colored_polygon(sh, Color(0.02, 0.02, 0.04, 0.35 * a))
	var pose: String = cr["pose"]
	var lines: Array = []  # polylines in the figure's own units (1 = its height, 0 = the floor)
	var crouch := pose == "crouch"
	var hip_y := 0.3 if crouch else 0.5
	var neck := Vector2(0.02, 0.62) if crouch else Vector2(0, 0.84)
	var head_c := neck + Vector2(0.01, 0.075)
	if crouch:
		lines.append([Vector2(-0.06, 0), Vector2(-0.1, 0.24), Vector2(0, hip_y)])
		lines.append([Vector2(0.08, 0), Vector2(0.14, 0.2), Vector2(0, hip_y)])
	else:
		lines.append([Vector2(-0.07, 0), Vector2(-0.04, 0.26), Vector2(0, hip_y)])
		lines.append([Vector2(0.07, 0), Vector2(0.045, 0.26), Vector2(0, hip_y)])
	lines.append([Vector2(0, hip_y), neck])
	var sh_l := neck + Vector2(-0.07, -0.04)
	var sh_r := neck + Vector2(0.07, -0.04)
	var gear: Array = []  # [kind, centre, size]
	match pose:
		"phone":
			lines.append([sh_l, sh_l + Vector2(-0.06, -0.12), head_c + Vector2(-0.04, -0.02)])
			lines.append([sh_r, sh_r + Vector2(0.06, -0.12), head_c + Vector2(0.03, -0.02)])
			gear.append(["phone", head_c + Vector2(0, -0.02), Vector2(0.06, 0.1)])
		"phone_high":
			lines.append([sh_r, sh_r + Vector2(0.06, 0.12), Vector2(0.1, 1.08)])
			lines.append([sh_l, sh_l + Vector2(-0.07, -0.14), Vector2(-0.08, 0.5)])
			gear.append(["phone", Vector2(0.1, 1.12), Vector2(0.06, 0.1)])
		"dslr", "crouch":
			lines.append([sh_l, sh_l + Vector2(-0.08, -0.1), head_c + Vector2(-0.06, -0.01)])
			lines.append([sh_r, sh_r + Vector2(0.08, -0.12), head_c + Vector2(0.05, -0.03)])
			gear.append(["camera", head_c + Vector2(0, -0.01), Vector2(0.15, 0.08)])
		"crossed":
			lines.append([sh_l, sh_l + Vector2(-0.05, -0.16), sh_r + Vector2(-0.02, -0.12)])
			lines.append([sh_r, sh_r + Vector2(0.05, -0.17), sh_l + Vector2(0.02, -0.1)])
		"pockets", "cap", "hood":
			lines.append([sh_l, sh_l + Vector2(-0.08, -0.15), Vector2(-0.07, hip_y + 0.03)])
			lines.append([sh_r, sh_r + Vector2(0.08, -0.15), Vector2(0.07, hip_y + 0.03)])
		"point":
			lines.append([sh_r, sh_r + Vector2(0.12, 0.0), sh_r + Vector2(0.27, 0.03)])
			lines.append([sh_l, sh_l + Vector2(-0.05, -0.17), Vector2(-0.08, hip_y)])
		"drink":
			lines.append([sh_r, sh_r + Vector2(0.06, -0.16), sh_r + Vector2(0.0, -0.07)])
			lines.append([sh_l, sh_l + Vector2(-0.05, -0.17), Vector2(-0.08, hip_y)])
			gear.append(["cup", sh_r + Vector2(0.0, -0.05), Vector2(0.04, 0.06)])
	lines.append([sh_l, sh_r])
	# two passes, a hair apart, wobbling a little: one batch each
	for pass_i in 2:
		var segs := PackedVector2Array()
		var off := Vector2(0.9, 0.6) * float(pass_i)
		for li in lines.size():
			var pl: Array = lines[li]
			for j in pl.size() - 1:
				var wa := Vector2(sp._n(li * 7 + j, sd), sp._n(li * 7 + j + 3, sd)) * 0.6 * float(1 + pass_i)
				var wb := Vector2(sp._n(li * 7 + j + 1, sd), sp._n(li * 7 + j + 4, sd)) * 0.6 * float(1 + pass_i)
				segs.append(pt.call(pl[j].x, pl[j].y) + off + wa)
				segs.append(pt.call(pl[j + 1].x, pl[j + 1].y) + off + wb)
		for gi in gear:
			var c: Vector2 = pt.call(gi[1].x, gi[1].y)
			var hs: Vector2 = Vector2(gi[2].x * absf(sx), gi[2].y) * hgt * 0.5
			var q := [c + Vector2(-hs.x, -hs.y), c + Vector2(hs.x, -hs.y), c + Vector2(hs.x, hs.y), c + Vector2(-hs.x, hs.y)]
			for j in 4:
				segs.append(q[j] + off)
				segs.append(q[(j + 1) % 4] + off)
		n.draw_multiline(segs, Color(col, col.a * (1.0 if pass_i == 0 else 0.4)), lw * (1.0 if pass_i == 0 else 0.7))
	var hc: Vector2 = pt.call(head_c.x, head_c.y)
	var hr := 0.065 * hgt
	n.draw_arc(hc, hr, -1.2, TAU - 1.0, 14, col, lw, true)  # (a loop that doesn't quite close)
	match pose:
		"cap":
			n.draw_line(hc + Vector2(-hr, -hr * 0.2), hc + Vector2(hr * 1.9 * signf(sx), -hr * 0.35), col, lw)
		"hood":
			n.draw_arc(hc + Vector2(0, hr * 0.15), hr * 1.45, PI * 1.05, TAU * 0.98, 12, col, lw, true)
		"dslr", "crouch":
			var lens: Vector2 = pt.call(head_c.x - 0.1, head_c.y - 0.01)
			n.draw_arc(lens, 0.035 * hgt, 0.0, TAU, 10, col, lw, true)
	# a flash going off
	var ft: float = t - float(cr["flash"])
	if pose in ["phone", "phone_high", "dslr", "crouch"] and opening and p > 0.6 and ft > 0.0 and ft < 0.16:
		var k := 1.0 - ft / 0.16
		var at: Vector2 = hc + Vector2(0, -0.02 * hgt) if pose != "phone_high" else pt.call(0.1, 1.12)
		n.draw_circle(at, 0.22 * hgt * (0.6 + k), Color(1, 1, 0.97, 0.3 * k * a))
		n.draw_circle(at, 0.05 * hgt, Color(1, 1, 1, 0.9 * k * a))


## Over the car: the crowd in front, the lamp's cone, and everything written on the page.
func _draw_front(n: Node2D) -> void:
	hit.clear()
	if debug_no2d:
		return
	if not ready3d:
		return
	var a := smoothstep(0.12, 0.55, p)
	pass  # (nobody stands between you and the car)
	# the lamp's cone, drawn: two soft pencil edges, a breath of light between them
	var on := smoothstep(0.09, 0.16, p)
	var vs: Vector2 = g.view
	var c := _scr(Vector3.ZERO)
	if on > 0.0 and a > 0.0:
		var top := Vector2(c.x, -20.0)
		var wbot := length * _ppm() * 0.75
		var pts := PackedVector2Array([top + Vector2(-vs.x * 0.07, 0), top + Vector2(vs.x * 0.07, 0), c + Vector2(wbot, length * _ppm() * 0.18), c + Vector2(-wbot, length * _ppm() * 0.18)])
		n.draw_colored_polygon(pts, Color(1.0, 0.93, 0.8, 0.05 * on * a))
		sp._stroke(n, [pts[0], pts[3]], 1.6, Color(CHALK, 0.22 * on * a), 3600, 1.2)
		sp._stroke(n, [pts[1], pts[2]], 1.6, Color(CHALK, 0.22 * on * a), 3601, 1.2)
	var ui := smoothstep(0.82, 1.0, p)
	if sw_to != "":  # (changing car: the details fade out, and the next car's are written in)
		ui *= smoothstep(0.1, 0.5, absf(sw_t - 0.5))
	if ui <= 0.0:
		return
	_writing(n, ui)
	_arrows(n, ui)


## The car's details, written on the page in white pencil.
func _writing(n: Node2D, a: float) -> void:
	var vs: Vector2 = g.view
	var top: float = g._top() + 24.0
	var scr: Font = fonts["script"]
	var hand: Font = fonts["hand"]
	var k := vs.x / 720.0  # (laid out for a 720-wide screen)
	var wrote := clampf((t - write_from) / write_len, 0.0, 1.0) if opening else 1.0  # written out, letter by letter
	var name := String(g.CARS[id]["name"])
	_say(n, scr, name, Vector2(28 * k, top + 64 * k), int(72 * k), CHALK, a, int(wrote * 40.0))
	sp._stroke(n, sp._wave(Vector2(30 * k, top + 80 * k), Vector2((40 + scr.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(72 * k)).x) * 1.0, top + 76 * k), 2.0 * k, 2.0), 2.4 * k, Color(CHALK, 0.85 * a), 3700)
	_say(n, scr, String(Vehicles.ABOUT[id]).replace("|", " "), Vector2(30 * k, top + 122 * k), int(32 * k), Color(CHALK, 0.85), a, int(wrote * 60.0))
	# close: a pencilled circle round an x
	var cx := Vector2(vs.x - 52 * k, top + 34 * k)
	sp._stroke(n, sp._ellipse(cx, 24 * k, 22 * k, 1.08, -0.6), 2.6 * k, Color(CHALK, a), 3710)
	sp._stroke(n, [cx + Vector2(-9, -9) * k, cx + Vector2(10, 9) * k], 3.0 * k, Color(CHALK, a), 3711)
	sp._stroke(n, [cx + Vector2(9, -9) * k, cx + Vector2(-9, 10) * k], 3.0 * k, Color(CHALK, a), 3712)
	hit["close"] = Rect2(cx - Vector2(44, 44) * k, Vector2(88, 88) * k)
	# the stats: the pencil bars from above the pit, the car you drive drawn thin under each
	var cur: String = gr.current()
	var hb: Dictionary = Vehicles.handling(id)
	var hc: Dictionary = Vehicles.handling(cur)
	var vb := [hb["SPEED"] / 400.0, hb["ACCEL"] / 200.0, hb["GRIP"] / 10.0, hb["FLOW_ANGLE"][1] / 70.0]
	var vc := [hc["SPEED"] / 400.0, hc["ACCEL"] / 200.0, hc["GRIP"] / 10.0, hc["FLOW_ANGLE"][1] / 70.0]
	var labels := ["top speed", "pull", "grip", "drift"]
	var y0 := top + 168 * k
	if id != cur:
		_say(n, scr, "vs your " + String(g.CARS[cur]["name"]), Vector2(392 * k, y0 + 22 * k), int(28 * k), Color(CHALK, 0.6), a, 99)
	for i in 4:
		var yy := y0 + i * 40 * k
		var bw := smoothstep(0.15 + i * 0.1, 0.55 + i * 0.1, wrote)
		_say(n, hand, labels[i], Vector2(30 * k, yy + 20 * k), int(24 * k), CHALK, a, 99)
		var b0 := 140 * k
		var b1 := 340 * k
		sp._stroke(n, [Vector2(b0, yy + 2 * k), Vector2(b1, yy + 3 * k), Vector2(b1, yy + 20 * k), Vector2(b0, yy + 19 * k), Vector2(b0 + 1, yy + 1 * k)], 1.8 * k, Color(CHALK, 0.9 * a), 3720 + i)
		# white hatching for what both cars have; past that, coloured pencil: green where this car has more
		# than yours, red for what you'd give up; a notch where your car's value is, the difference beside
		var fb: float = clampf(float(vb[i]), 0.0, 1.0) * (b1 - b0) * bw
		var fc: float = clampf(float(vc[i]), 0.0, 1.0) * (b1 - b0) * bw if id != cur else fb
		var shared := minf(fb, fc)
		var more := fb > fc
		var col := GREEN if more else RED
		# one run of strokes along the bar, the same as ever: white where both cars reach, and past that
		# the same strokes in coloured pencil (green: this car has more; red: what you'd give up)
		var white := PackedVector2Array()
		var tint := PackedVector2Array()
		var kx := 0.0
		var reach := maxf(fb, fc)
		while kx < reach - 5.0 * k:
			var seg := [Vector2(b0 + kx + 2 * k, yy + 18 * k), Vector2(b0 + kx + 9 * k, yy + 4 * k)]
			if kx + 5.0 * k <= shared or id == cur:
				white.append_array(seg)
			else:
				tint.append_array(seg)
			kx += 6.0 * k
		if white.size() > 1:
			n.draw_multiline(white, Color(CHALK, 0.75 * a), 1.6 * k)
		if tint.size() > 1:
			n.draw_multiline(tint, Color(col, 0.95 * a), 1.6 * k)
		if id != cur and absf(fb - fc) > 1.0:
			if bw > 0.9:
				var pct: float = (float(vb[i]) - float(vc[i])) / maxf(float(vc[i]), 0.01) * 100.0
				var txt := ("+%d%%" if pct > 0.0 else "%d%%") % int(roundf(pct))
				if absf(pct) >= 1.0:
					_say(n, scr, txt, Vector2(b1 + 12 * k, yy + 19 * k), int(25 * k), col, a, 99)
	_spec_row(n, a, smoothstep(0.25, 0.95, wrote), k)
	_price(n, a, k)


## Pencil hatching across a bar, from x0 to x1 (one batch of strokes).
func _hatch(n: Node2D, x0: float, x1: float, yy: float, k: float, col: Color, step: float, w := 1.6) -> void:
	var hl := PackedVector2Array()
	var kx := 0.0
	while kx < x1 - x0 - 4.0 * k:
		hl.append_array([Vector2(x0 + kx + 2 * k, yy + 18 * k), Vector2(x0 + kx + 9 * k, yy + 4 * k)])
		kx += step * k
	if hl.size() > 1:
		n.draw_multiline(hl, col, w * k)


## Handwriting in white pencil: the hand font, each letter set a little differently, up to `upto` letters.
func _say(n: Node2D, font: Font, s: String, at: Vector2, size: int, col: Color, a: float, upto: int) -> void:
	var x := 0.0
	for i in mini(s.length(), upto):
		var q := at + Vector2(x, 0) + Vector2(sp._n(i, size), sp._n(i + 30, size)) * 0.6
		n.draw_set_transform(q, sp._n(i + 60, size) * 0.03)
		n.draw_char(font, Vector2.ZERO, s[i], size, Color(col, col.a * a))
		x += font.get_char_size(s.unicode_at(i), size).x
	n.draw_set_transform(Vector2.ZERO)


const ROW_H := 150.0  # the row of figures under the car (in 720-wide units)
## The icons, drawn in a 48-unit box: polylines (a circle is [centre, radius, from, to] instead of points).
const ICONS := {
	"power": [[Vector2(14, 7), Vector2(34, 7), Vector2(34, 22), Vector2(14, 22), Vector2(14, 7)], [Vector2(14, 12), Vector2(34, 12)],
		[Vector2(14, 16.5), Vector2(34, 16.5)], ["o", Vector2(24, 27), 3.0, 0.0, TAU], [Vector2(24, 30), Vector2(20, 42)], [Vector2(15, 42.5), Vector2(27, 42)]],
	"weight": [["o", Vector2(24, 17), 7.0, PI, TAU], [Vector2(13, 23), Vector2(11, 33), Vector2(15, 40), Vector2(24, 42), Vector2(33, 40), Vector2(37, 33), Vector2(35, 23), Vector2(24, 20), Vector2(13, 23)], [Vector2(20, 31), Vector2(28, 31)]],
	"drive": [["o", Vector2(24, 24), 14.0, 0.0, TAU], ["o", Vector2(24, 24), 5.0, 0.0, TAU], [Vector2(24, 10), Vector2(24, 19)], [Vector2(24, 29), Vector2(24, 38)],
		[Vector2(10, 24), Vector2(19, 24)], [Vector2(29, 24), Vector2(38, 24)]],
	"time": [["o", Vector2(24, 27), 15.0, 0.0, TAU], [Vector2(20, 6), Vector2(28, 6)], [Vector2(24, 6), Vector2(24, 12)], [Vector2(36, 13), Vector2(39, 10)], [Vector2(24, 27), Vector2(30, 20)]],
}


## The car's figures in a row of their own under it, between it and the price: a little pencil drawing
## each (a piston, a kettlebell, a wheel, a stopwatch) with its figure under it. They draw themselves
## stroke by stroke as the car settles; nothing sits on the car, so they read the same from any angle.
func _spec_row(n: Node2D, a: float, drawn: float, k: float) -> void:
	if a <= 0.0 or drawn <= 0.0:
		return
	var v: Dictionary = Vehicles.SPECS[id]
	var vs: Vector2 = g.view
	var drive := String(Vehicles.DRIVE_NAMES[v["drive"]]).replace(" drive", "")
	var items := [["power", "%d hp" % int(v["hp"]), "power"], ["weight", "%s kg" % Vehicles.thousands(int(v["mass"])), "weight"],
		["drive", drive, "drive"], ["time", "%.1f s" % float(v["t100"]), "0-100"]]
	var top: float = vs.y - 250.0 * k - ROW_H * k + 6.0 * k
	var hand: Font = fonts["hand"]
	var scr: Font = fonts["script"]
	# a faint pencil line above the row
	var rl: Array = sp._wave(Vector2(40 * k, top), Vector2(vs.x - 40 * k, top - 2 * k), 1.5 * k, 1.5)
	sp._stroke(n, rl, 1.2 * k, Color(CHALK, 0.35 * a * drawn), 3800)
	var col_w: float = (vs.x - 64 * k) / 4.0
	var s := 62.0 * k / 48.0  # icon units to the screen
	for i in items.size():
		var cx: float = 32 * k + col_w * (i + 0.5)
		var o: Vector2 = Vector2(cx - 24.0 * s, top + 14 * k)
		var own := clampf(drawn * 4.0 - i * 0.6, 0.0, 1.0)  # (one after another, left to right)
		if own <= 0.0:
			continue
		var lines: Array = ICONS[items[i][0]]
		var total := lines.size()
		for li in total:
			var part := clampf(own * total - li, 0.0, 1.0)
			if part <= 0.0:
				break
			var src: Array = lines[li]
			var pts := PackedVector2Array()
			if src.size() > 0 and str(src[0]) == "o":
				var steps := 18
				for st in steps + 1:
					var an: float = lerpf(src[3], src[4], float(st) / steps)
					pts.append(src[1] + Vector2(cos(an), sin(an)) * float(src[2]))
			else:
				for q in src:
					pts.append(q)
			var keep := maxi(2, int(ceil(pts.size() * part)))
			var draw := PackedVector2Array()
			for pi in mini(keep, pts.size()):
				draw.append(o + pts[pi] * s + Vector2(sp._n(pi + li * 9, 3810 + i), sp._n(pi + li * 9 + 4, 3810 + i)) * 0.7)
			if draw.size() > 1:
				n.draw_polyline(draw, Color(CHALK, 0.92 * a), 2.2 * k, true)
				var ghost := PackedVector2Array()
				for q in draw:
					ghost.append(q + Vector2(0.9, 0.6))
				n.draw_polyline(ghost, Color(CHALK, 0.28 * a), 1.3 * k, true)
		if own >= 0.6:  # its figure written under it
			var ta := a * smoothstep(0.6, 1.0, own)
			var val: String = items[i][1]
			var vw := hand.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * k)).x
			_say(n, hand, val, Vector2(cx - vw * 0.5, top + 108 * k), int(30 * k), CHALK, ta, 99)
			var lab: String = items[i][2]
			var lw := scr.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, int(24 * k)).x
			_say(n, scr, lab, Vector2(cx - lw * 0.5, top + 133 * k), int(24 * k), Color(CHALK, 0.7), ta, 99)


## The buying: a ticket drawn in white pencil. The price on its stub, PURCHASE on the main part, a dashed
## tear line between, half-round notches at its ends. Hold it and it hatches in from the left. Bought: a big
## OWNED stamp slams down across the screen (the picture jolts, ink spatters), PURCHASE is scribbled out and
## DRIVE is written in its place, and the stamp comes down onto the stub where the price was. From then on
## the ticket stays like that: OWNED on the stub, DRIVE on the main part (tap it). For the car you already
## drive, the ticket is greyed, a tick on the stub, IN USE.
func _price(n: Node2D, a: float, k: float) -> void:
	var vs: Vector2 = g.view
	var hand: Font = fonts["hand"]
	var scr: Font = fonts["script"]
	var hf: Font = Game.heading_font
	var price := int(Vehicles.PRICES[id])
	var owned: bool = gr.owns(id)
	var in_use: bool = id == gr.current() and bought_t < 0.0
	var tk := Rect2(30 * k, vs.y - 236 * k, vs.x - 60 * k, 126 * k)
	hit["sig"] = tk.grow(10 * k)
	var bt := bought_t
	var fresh := bt >= 0.0  # bought just now: the sequence plays
	var short: int = price - gr.coins() if not owned else 0
	var dim := 0.45 if short > 0 or in_use else 1.0
	var cut := tk.position.x + tk.size.x * 0.3
	var stub_c := Vector2((tk.position.x + cut) * 0.5, tk.get_center().y)
	var mid := (cut + tk.end.x) * 0.5
	# the ticket (the hold's hatching clears away after it's bought)
	var fill := sig if not owned else maxf(sig, (1.0 - smoothstep(0.5, 1.1, bt)) if fresh else 0.0)
	_ticket_part(n, tk, cut, true, Transform2D.IDENTITY, fill, a * dim, k)
	_ticket_part(n, tk, cut, false, Transform2D.IDENTITY, fill, a * dim, k)
	# the stub: the price (until the stamp lands on it), or a tick for the car you drive
	var landed := smoothstep(1.15, 1.55, bt) if fresh else (1.0 if owned else 0.0)
	if in_use:
		sp._stroke(n, [stub_c + Vector2(-16, 2) * k, stub_c + Vector2(-4, 14) * k, stub_c + Vector2(18, -14) * k], 3.2 * k, Color(CHALK, a), 3796, 0.4)
	elif landed < 1.0:
		var pa := a * dim * (1.0 - landed)
		var pt := Vehicles.thousands(price)
		var pw := hand.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(52 * k)).x
		_say(n, hand, pt, Vector2(stub_c.x - pw * 0.5, tk.position.y + 62 * k), int(52 * k), CHALK, pa, 99)
		icon(n, Vector2(stub_c.x, tk.position.y + 92 * k), 34 * k, pa)
	# the main part: PURCHASE; once it's yours, DRIVE (just bought: PURCHASE scribbled out, DRIVE written in)
	var word_a := a * dim
	if in_use:
		_spaced(n, hf, "IN USE", Vector2(mid, tk.position.y + 74 * k), int(34 * k), 7.0 * k, Color(CHALK, a * 0.6), 99)
	elif owned and not fresh:
		_spaced(n, hf, "DRIVE  >", Vector2(mid, tk.position.y + 64 * k), int(40 * k), 9.0 * k, Color(CHALK, a), 99)
		_drive_sub(n, scr, mid, tk, k, a)
	else:
		var gone := smoothstep(0.55, 0.85, bt) if fresh else 0.0
		if gone < 1.0:
			_spaced(n, hf, "PURCHASE", Vector2(mid, tk.position.y + 64 * k), int(36 * k), 7.0 * k, Color(CHALK, word_a * (1.0 - gone)), 99)
			if fresh and bt > 0.35:  # scribbled through, quickly, back and forth
				var sc := smoothstep(0.35, 0.6, bt)
				var pts := PackedVector2Array()
				var steps := int(24 * sc)
				for q in steps:
					var u := float(q) / 23.0
					pts.append(Vector2(mid - 120 * k + u * 240 * k, tk.position.y + 52 * k + (10 if q % 2 == 0 else -6) * k + sp._n(q, 3797) * 4 * k))
				if pts.size() > 1:
					n.draw_polyline(pts, Color(CHALK, 0.85 * a * (1.0 - gone)), 2.4 * k, true)
			if not fresh:
				var sub := ("%s more to go" % Vehicles.thousands(short)) if short > 0 else "hold to purchase"
				var sw2 := scr.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * k)).x
				var extra := 34 * k if short > 0 else 0.0
				var sx := mid - (sw2 + extra) * 0.5
				_say(n, scr, sub, Vector2(sx, tk.position.y + 98 * k), int(26 * k), Color(CHALK, 0.72), a * (1.0 if short <= 0 else 0.8), 99)
				if short > 0:
					icon(n, Vector2(sx + sw2 + 20 * k, tk.position.y + 89 * k), 26 * k, a * dim)
		if fresh and bt > 0.75:  # DRIVE, written in letter by letter
			var letters := int(clampf((bt - 0.75) / 0.45, 0.0, 1.0) * 8.0)
			_spaced(n, hf, "DRIVE  >", Vector2(mid, tk.position.y + 64 * k), int(40 * k), 9.0 * k, Color(CHALK, a), letters)
			if bt > 1.25:
				_drive_sub(n, scr, mid, tk, k, a * smoothstep(1.25, 1.6, bt))
	# the stamp: big across the screen as it slams down, then down onto the stub
	if fresh and bt < 1.6:
		var hit_t := 0.1
		var slam := smoothstep(0.0, hit_t, bt)
		var big_at := Vector2(vs.x * 0.5, vs.y * 0.5)
		var move := smoothstep(1.15, 1.55, bt)
		var at := big_at.lerp(stub_c, move)
		var scale: float = lerpf(2.4, 1.0, slam) * lerpf(1.0, 0.34, move)
		_stamp(n, at, 3.0 * k * scale, lerpf(-0.22, -0.16, move), a * slam, bt >= hit_t, 4100, false)
	elif owned and not in_use:
		_stamp(n, stub_c, 3.0 * k * 0.34, -0.16, a * landed, true, 4100)
	# what you have, under the ticket
	if not owned or fresh:
		var have: int = gr.coins() + (int(price * (1.0 - smoothstep(0.15, 0.85, bt))) if fresh else 0)
		var y2 := tk.end.y + 36 * k
		_say(n, scr, "you have", Vector2(tk.position.x + 6 * k, y2), int(26 * k), Color(CHALK, 0.7), a, 99)
		var hw := scr.get_string_size("you have", HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * k)).x
		icon(n, Vector2(tk.position.x + 6 * k + hw + 20 * k, y2 - 8 * k), 26 * k, a)
		_say(n, hand, Vehicles.thousands(have), Vector2(tk.position.x + hw + 46 * k, y2), int(26 * k), Color(CHALK, 0.85), a, 99)


## Under DRIVE, as under PURCHASE: how to use it.
func _drive_sub(n: Node2D, scr: Font, mid: float, tk: Rect2, k: float, a: float) -> void:
	var sub := "hold to drive"
	var sw2 := scr.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * k)).x
	_say(n, scr, sub, Vector2(mid - sw2 * 0.5, tk.position.y + 98 * k), int(26 * k), Color(CHALK, 0.72), a, 99)


## Capitals with space between them, centred on `c` (baseline), the first `upto` letters.
func _spaced(n: Node2D, f: Font, word: String, c: Vector2, size: int, spacing: float, col: Color, upto: int) -> void:
	var ww := -spacing
	for ch in word:
		ww += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing
	var x := c.x - ww * 0.5
	for q in mini(word.length(), upto):
		var ch := word[q]
		n.draw_string(f, Vector2(x, c.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing


## A rubber stamp's mark, OWNED, in white ink: a thick border and a thin one inside it, the letters spaced,
## the ink uneven (heavier along one edge, gaps where it didn't take, a faint second strike a hair off) and,
## once it has hit the page, a few spatters round it. `u` is a size: 1 = the stamp on the stub.
func _stamp(n: Node2D, c: Vector2, u: float, ang: float, a: float, landed: bool, sd: int, still := true) -> void:
	if a <= 0.0:
		return
	var hf: Font = Game.heading_font
	var half := Vector2(62, 21) * u
	var ink := Color(0.95, 0.93, 0.88)
	var xf := Transform2D(ang, c)
	for strike in 2:  # the faint second strike, a hair off
		var off := Vector2(1.2, 0.8) * u if strike == 1 else Vector2.ZERO
		var sa := a * (0.22 if strike == 1 else 0.92)
		n.draw_set_transform_matrix(xf * Transform2D(0.0, off))
		var outer := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y), Vector2(-half.x, -half.y)]
		n.draw_polyline(PackedVector2Array(outer), Color(ink, sa), 2.6 * u, true)
		var ih := half - Vector2(4, 4) * u
		var inner := [Vector2(-ih.x, -ih.y), Vector2(ih.x, -ih.y), Vector2(ih.x, ih.y), Vector2(-ih.x, ih.y), Vector2(-ih.x, -ih.y)]
		n.draw_polyline(PackedVector2Array(inner), Color(ink, sa * 0.8), 1.0 * u, true)
		var fu: float = u if still else 3.0 * g.view.x / 720.0  # (the size the letters are made at)
		n.draw_set_transform_matrix(xf * Transform2D(0.0, off) * Transform2D(0.0, Vector2.ONE * (u / fu), 0.0, Vector2.ZERO))
		var size := int(22 * fu)
		var spacing := 4.0 * fu
		var ww := -spacing
		for ch in "OWNED":
			ww += hf.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing
		var x := -ww * 0.5
		for ch in "OWNED":
			n.draw_string(hf, Vector2(x, 8 * fu), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(ink, sa))
			x += hf.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing
	n.draw_set_transform_matrix(xf)
	# where the ink didn't take: little gaps of the dark page showing through, more towards one edge
	var page := Color(0.12, 0.12, 0.16)
	for q in 46:
		var px: float = sp._n(q, sd) * half.x
		var py: float = sp._n(q + 50, sd) * half.y
		var heavy: float = 0.5 + 0.5 * (px / half.x)  # (lighter pressure on the right)
		n.draw_circle(Vector2(px, py), (0.5 + 0.9 * absf(sp._n(q + 90, sd))) * u * (0.6 + heavy), Color(page, 0.55 * a * heavy))
	if landed:  # spatter where it hit
		for q in 10:
			var an: float = TAU * (q + 0.3 * sp._n(q, sd + 3)) / 10.0
			var r: Vector2 = Vector2(half.x * (1.08 + 0.12 * absf(sp._n(q, sd + 4))), half.y * (1.3 + 0.4 * absf(sp._n(q, sd + 5))))
			n.draw_circle(Vector2(cos(an) * r.x, sin(an) * r.y), (0.4 + 0.7 * absf(sp._n(q, sd + 6))) * u, Color(ink, 0.6 * a))
	n.draw_set_transform(Vector2.ZERO)


## One part of the ticket (the stub, or the main part, placed by `xf`): its outline in pencil with the
## half-round notches at the ends of the tear line, a breath of paper inside, the dashed tear line on the
## stub, and the hatching of your hold, which runs across the whole ticket from its left edge.
func _ticket_part(n: Node2D, tk: Rect2, cut: float, is_stub: bool, xf: Transform2D, fill: float, a: float, k: float) -> void:
	var nr := 9.0 * k
	var y0 := tk.position.y
	var y1 := tk.end.y
	var pts := PackedVector2Array()
	if is_stub:
		pts.append_array([Vector2(tk.position.x, y0), Vector2(cut - nr, y0)])
		for q in range(1, 7):  # the notch at the top of the tear line, then down it, the notch at the bottom
			var an := PI - PI * 0.5 * q / 6.0
			pts.append(Vector2(cut, y0) + Vector2(cos(an), sin(an)) * nr)
		pts.append(Vector2(cut, y1 - nr))
		for q in range(1, 7):
			var an := -PI * 0.5 - PI * 0.5 * q / 6.0
			pts.append(Vector2(cut, y1) + Vector2(cos(an), sin(an)) * nr)
		pts.append(Vector2(tk.position.x, y1))
	else:
		pts.append_array([Vector2(cut + nr, y0), Vector2(tk.end.x, y0), Vector2(tk.end.x, y1), Vector2(cut + nr, y1)])
		for q in range(1, 7):
			var an := -PI * 0.5 * q / 6.0
			pts.append(Vector2(cut, y1) + Vector2(cos(an), sin(an)) * nr)
		pts.append(Vector2(cut, y0 + nr))
		for q in range(1, 7):
			var an := PI * 0.5 - PI * 0.5 * q / 6.0
			pts.append(Vector2(cut, y0) + Vector2(cos(an), sin(an)) * nr)
	var world := PackedVector2Array()
	for q in pts:
		world.append(xf * q)
	if Geometry2D.triangulate_polygon(world).size() > 0:
		n.draw_colored_polygon(world, Color(CHALK, 0.05 * a))
	# the hold's hatching: diagonal strokes from the ticket's left edge to where your hold has reached
	var x_from := tk.position.x if is_stub else cut
	var x_to := minf(tk.position.x + tk.size.x * fill, cut if is_stub else tk.end.x)
	if x_to > x_from:
		var hl := PackedVector2Array()
		var h := y1 - y0 - 8 * k
		var x := tk.position.x - h * 0.5
		while x < x_to:
			var ax := maxf(x, x_from)
			var bx := minf(x + h * 0.5, x_to)
			if bx > ax + 0.5:
				var ay := y1 - 4 * k - (ax - x) * 2.0
				var by := y1 - 4 * k - (bx - x) * 2.0
				hl.append_array([xf * Vector2(ax, ay), xf * Vector2(bx, by)])
			x += 7.0 * k
		if hl.size() > 1:
			n.draw_multiline(hl, Color(CHALK, 0.45 * a), 1.6 * k)
	var line := PackedVector2Array()
	for i in world.size():
		line.append(world[i] + Vector2(sp._n(i, 3780), sp._n(i + 30, 3780)) * 0.6)
	line.append(line[0])
	n.draw_polyline(line, Color(CHALK, 0.9 * a), 2.0 * k, true)
	if is_stub:  # the tear line
		var y := y0 + nr + 6 * k
		var dl := PackedVector2Array()
		while y < y1 - nr - 6 * k:
			dl.append_array([Vector2(cut, y), Vector2(cut, y + 6 * k)])
			y += 12 * k
		if dl.size() > 1:
			n.draw_multiline(dl, Color(CHALK, 0.8 * a), 1.6 * k)


## The confetti icon (the handful from the run's counter), centred on `at`, `size` across.
func icon(n: Node2D, at: Vector2, size: float, a: float) -> void:
	n.draw_texture_rect(g._tex("handful"), Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), false, Color(1, 1, 1, a))


const SKY := """
shader_type sky;
// A night studio for the paint to mirror: long soft boxes overhead (warm, the meet's lamps), a cool strip
// either side, a faint horizon and a dark floor. What car photographers light a car with.
float box(vec2 q, vec2 half_size, float soft) {
	vec2 d = abs(q) - half_size;
	return 1.0 - smoothstep(0.0, soft, max(d.x, d.y));
}
void sky() {
	vec3 d = EYEDIR;
	vec3 col = vec3(0.012, 0.012, 0.016);
	if (d.y > 0.02) {
		vec2 c = d.xz / d.y;  // where the ray meets the ceiling
		col += vec3(1.0, 0.86, 0.68) * 3.2 * box(c - vec2(0.0, 0.0), vec2(0.38, 1.35), 0.12);
		col += vec3(1.0, 0.9, 0.78) * 1.4 * box(c - vec2(0.0, 2.1), vec2(0.9, 0.18), 0.1);
	}
	float strip = (1.0 - smoothstep(0.0, 0.05, abs(d.y - 0.22))) * smoothstep(0.55, 0.7, abs(d.x));
	col += vec3(0.62, 0.74, 1.0) * 1.3 * strip;
	col += vec3(0.05, 0.05, 0.06) * (1.0 - smoothstep(0.0, 0.25, abs(d.y)));
	COLOR = col;
}
"""
