extends Node
## Dev benchmark, only when user://bench.cfg exists (put there with adb). It drives runs on its own (the
## same simple autopilot as the desktop tests), staying in one district, and prints frame statistics to
## the log as "BENCH ..." lines. bench.cfg: [bench] district="downtown", bake=false, warmup=5.0, secs=40.0

const Street = preload("res://scripts/street.gd")
var main: Node
var cfg := ConfigFile.new()
var t := 0.0
var side := 1
var flip := 0.0
var frames: Array = []  # frame times (ms)
var cpu: Array = []
var draws: Array = []
var prims: Array = []
var gpu: Array = []
var vmem := 0.0
var smem := 0.0
var done := false
var quiet := 0.0  # seconds left not to count (just after a crashed run restarts: in the game that frame is under the wipe)
var restarts := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg.load("user://bench.cfg")
	Street.force = String(cfg.get_value("bench", "district", "downtown"))
	Street.bake = bool(cfg.get_value("bench", "bake", true))
	Street.spread = bool(cfg.get_value("bench", "spread", true))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("BENCH start district=%s bake=%s spread=%s" % [Street.force, Street.bake, Street.spread])
	main.start_run(false)


func _process(delta: float) -> void:
	if done:
		return
	var d: Node = main.current
	if d == null or not d.is_inside_tree() or d.get("road") == null or d.road.size() < 3:
		return
	if d.state != "play":  # crashed (or the page turned): start a fresh run and carry on
		if d.state == "crashed":
			main.start_run(false)
			quiet = 1.0
			restarts += 1
		return
	d.crash_on_hit = false
	t += delta
	flip += delta
	var i: int = mini(d.progress_i + 30, d.road.size() - 1)
	var want := 1 if Vector2.from_angle(d.vdir).cross(d.road[i] - d.pos) > 0.0 else -1
	if want != side and flip > 0.6:
		side = want
		flip = 0.0
	d.touches = {0: d.view.x * (0.9 if side > 0 else 0.1)}
	var warm := float(cfg.get_value("bench", "warmup", 5.0))
	if t < warm:
		return
	if quiet > 0.0:
		quiet -= delta
		return
	frames.append(delta * 1000.0)
	cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	vmem = maxf(vmem, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	smem = maxf(smem, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	if t >= warm + float(cfg.get_value("bench", "secs", 40.0)):
		done = true
		var slow := frames.filter(func(f): return f > 20.0).size()
		print("BENCH result district=%s bake=%s spread=%s restarts=%d frames=%d fps_avg=%.1f frame_ms median=%.2f p95=%.2f p99=%.2f max=%.1f over20ms=%d cpu_ms median=%.2f gpu_ms median=%.2f p95=%.2f draw_calls median=%d primitives median=%d video_mem_max=%.1fMB static_mem_max=%.1fMB" % [
			Street.force, Street.bake, Street.spread, restarts, frames.size(), frames.size() / maxf(0.001, _sum(frames) / 1000.0),
			_pct(frames, 0.5), _pct(frames, 0.95), _pct(frames, 0.99), _pct(frames, 1.0), slow,
			_pct(cpu, 0.5), _pct(gpu, 0.5), _pct(gpu, 0.95), int(_pct(draws, 0.5)), int(_pct(prims, 0.5)), vmem, smem])


func _sum(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += float(v)
	return s


func _pct(a: Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return float(b[clampi(int(q * (b.size() - 1)), 0, b.size() - 1)])
