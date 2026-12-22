extends RefCounted
## The "graphics" setting (docs/perf-60fps-plan.md, fix 17): how sharp the game is drawn. "1080": at the screen's own
## sharpness. "720": drawn 720 pixels across and stretched to the screen (less for the graphics chip to fill: for
## phones that can't keep up). Saved as the save's dev/graphics; the old "low" reads as "720", "high" as "1080".

const CHOICES := ["1080", "720"]
const LABELS := {"1080": "1080p", "720": "720p"}


static func pick(cfg: ConfigFile) -> String:
	var v := String(cfg.get_value("dev", "graphics", "1080"))
	if v == "low":
		return "720"
	return v if v in CHOICES else "1080"


static func apply(tree: SceneTree, choice: String) -> void:
	if tree == null or tree.root == null:
		return
	var low := choice == "720" or choice == "low"
	if DisplayServer.window_get_size().x <= 720:
		low = false  # (a screen 720 across or less: drawn at its own size, which is already no more)
	var want := Window.CONTENT_SCALE_MODE_VIEWPORT if low else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if tree.root.content_scale_mode != want:
		tree.root.content_scale_mode = want
