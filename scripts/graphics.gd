extends CanvasLayer
## How sharp the game is drawn (Raseel, 2026-12-25: no choice in the settings any more). While you drive the world is drawn 720 pixels across
## and stretched to the screen, which is less for the graphics chip to fill. The gauges, buttons and every page are drawn over it at the
## screen's own sharpness, and so are the home and the garage.
## How: `sub` draws the same world (the same canvas, seen by the same camera) a second time, the screen leaves it out and shows
## sub's picture, under everything else. Nothing in the game is moved for it: touches, sounds and places are as they were.
## A child of main.gd. What lies over the world as a layer and belongs to it (night.gd's glass) is drawn in there too.

const ON := true  # false: all of it at the screen's own
const BIT := 10  # (2 is the 3D floor's, drift.gd)
const WORLD := 1 << BIT  # the layer the driven map is on: the screen itself leaves that one out
const PLAIN := "shader_type canvas_item;\nrender_mode unshaded, blend_disabled;"

static var it: CanvasLayer  # the one there is
var main: Node
var sub: SubViewport
var pic: TextureRect
var low := false  # the world is drawn in sub now
var seen := true
var of := 0  # the map it was settled for
var less := false


func _init() -> void:
	it = self
	layer = -100
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000  # (after the game's own frame)


func _ready() -> void:
	var root := get_tree().root
	sub = SubViewport.new()
	sub.world_2d = root.world_2d
	sub.disable_3d = true
	sub.handle_input_locally = false
	sub.gui_disable_input = true
	sub.canvas_item_default_texture_filter = root.canvas_item_default_texture_filter
	sub.canvas_item_default_texture_repeat = root.canvas_item_default_texture_repeat
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sub)
	pic = TextureRect.new()
	pic.texture = sub.get_texture()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.material = ShaderMaterial.new()
	pic.material.shader = Shader.new()
	pic.material.shader.code = PLAIN
	pic.visible = false
	add_child(pic)
	get_tree().node_added.connect(_before)
	RenderingServer.frame_pre_draw.connect(_follow)


## Other pictures drawn for the world (the night's light, the breaking car) are drawn before it: they are in it.
func _before(n: Node) -> void:
	if n is SubViewport and n != sub and n.get_parent().get_viewport() == get_tree().root:
		RenderingServer.viewport_set_parent_viewport(n.get_viewport_rid(), sub.get_viewport_rid())


func _process(_d: float) -> void:
	var d: Node = main.current
	if d == null or not is_instance_valid(d) or not d.is_node_ready():  # (one map goes, the next is made: as it was)
		return
	var view := pic.get_viewport_rect().size
	if of != d.get_instance_id():  # (settled once for each map: what lies over it was put where it is drawn then)
		of = d.get_instance_id()
		less = _less()
	_set_low(less and not d.state in ["home", "intro"])
	if low and d.visibility_layer != WORLD:
		d.visibility_layer = WORLD
	if low and pic.size != view:
		pic.size = view
		sub.size = Vector2i(view)
	if low and seen != d.visible:  # (a page that covers all of it: nothing to draw)
		seen = d.visible
		pic.visible = seen
		sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED


## Whether 720 across is less than the screen has itself.
func _less() -> bool:
	return ON and DisplayServer.window_get_size().x > pic.get_viewport_rect().size.x * 1.02


## Where a layer goes that lies over the driven world and belongs to it (null: on the screen). To be set before the layer comes into the tree.
static func over_world() -> Viewport:
	return it.sub if it != null and it._less() else null


func _set_low(to: bool) -> void:
	if to == low:
		return
	low = to
	seen = true
	pic.visible = low
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if low else SubViewport.UPDATE_DISABLED
	get_tree().root.set_canvas_cull_mask_bit(BIT, not low)
	if not low and main.current is CanvasItem:
		main.current.visibility_layer = 1


## The camera has been moved for this frame by now.
func _follow() -> void:
	if low:
		var root := get_tree().root
		sub.canvas_transform = root.canvas_transform
		if root.get_canvas_cull_mask_bit(BIT):  # (a map that goes puts the whole mask back, drift.gd _exit_tree: the next one would be drawn twice)
			root.set_canvas_cull_mask_bit(BIT, false)


## From a place in the world to the pixels it is drawn with (for shaders that go by those).
static func to_px(vp: Viewport) -> Transform2D:
	return vp.get_canvas_transform() if it != null and it.low else vp.get_screen_transform() * vp.get_canvas_transform()
