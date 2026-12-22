extends "res://scripts/strip_fx.gd"
## The Doro's own trail: thin wet mud wiped over the road by the slide, with its rear tyres' tread printed in it. The
## road shows through; the mud wears off in patches as it dries.
## A wide strip behind the car and a narrow one behind each rear tyre, each laid three times, once for each third of
## the mud's patches (art/ink/mud.png, made by tools/mud_texture.py), and the thirds go one after another.

const MUD := preload("res://art/ink/mud.png")
const WET := Color(0.384, 0.278, 0.184)  # (the picture's own colours, for the studio: studio_fx.gd)
const DEEP := Color(0.243, 0.176, 0.122)
const DRY := Color(0.588, 0.47, 0.345)
const LIFE := 3.2
const LONG := 256.0  # px of road before the picture repeats
const HALF := 25.0  # the smear's half width, px
const TYRE := 6.6  # the print's
const TALL := 640.0  # the picture's height, and its strips' (two heights, a gap between)
const SMEAR := 152.0
const TREAD := 44.0
const PAD := 8.0
const GOES := [0.3, 0.52, 0.74]  # when each third starts to go, of its life
const GOING := 0.26
const ENDS := 18  # 3 strips, 3 thirds, 2 edges


func _life() -> float:
	return LIFE


func _ends() -> PackedFloat32Array:
	var ends := PackedFloat32Array()
	for k in ENDS * 2:  # (the thirds stop one after another, and no two edges together: never a line across)
		ends.append(randf_range(0.0, 14.0) + 8.0 * (k / 2 % 3))
	return ends


## Called every frame while it drives: its two rear tyres, how fast and how sideways.
func emit(_delta: float, vdir: float, speed: float, slip: float, top: float, tyres: Array) -> void:
	var drift := clampf((slip - 0.15) / 0.4, 0.0, 1.0) * clampf(speed / maxf(1.0, top * 0.45), 0.0, 1.0)
	if drift > 0.0:
		_on(vdir, tyres, minf(1.0, drift * 4.0), 0.34)  # (thinner as it straightens up)


## Speed switch (docs/perf-60fps-plan.md): a place away from either end is put in whole (its picture rows and
## colours in a call each). False: point by point, as the ends are.
const PACKED := true
static var _uv_row := PackedVector2Array()


func _lay(item: RID, row: Array) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var tops := PackedFloat32Array()
	for e in 9:
		tops.append((float(e % 3) * (SMEAR + PAD) if e < 3 else 3.0 * (SMEAR + PAD) + float(e % 3) * (TREAD + PAD)) / TALL)
	for i in row.size():
		var s: Dictionary = row[i]
		var t: float = (now - float(s["born"])) / LIFE
		var r: Dictionary = s["run"]
		var ends: PackedFloat32Array = r["ends"]
		var d: float = s["d"]
		var to_end: float = float(r["long"]) - d
		var reach := minf(1.0, float(r["long"]) / 200.0)  # (a short flick has short ends)
		var left := smoothstep(0.03, 0.4, now - float(r["t"]))  # (its end wears ragged once it stops, and stays so)
		var whole := d > 60.0 and (left <= 0.0 or to_end > 60.0)  # (nowhere near either end)
		var wide := HALF * lerpf(0.78, 1.0, minf(1.0, t * 5.0))
		if not whole:
			wide *= lerpf(0.45, 1.0, smoothstep(0.0, 42.0 * reach + 1.0, d)) * lerpf(1.0, lerpf(0.45, 1.0, smoothstep(0.0, 42.0 * reach + 1.0, to_end)), left)
		var n: Vector2 = s["n"]
		var off := n * wide
		var thin := n * TYRE
		var p: Vector2 = s["p"]
		var pl: Vector2 = s["l"]
		var pr: Vector2 = s["r"]
		pts.append_array([p + off, p - off, p + off, p - off, p + off, p - off, pl + thin, pl - thin, pl + thin, pl - thin, pl + thin, pl - thin, pr + thin, pr - thin, pr + thin, pr - thin, pr + thin, pr - thin])
		var u: float = float(s["at"]) / LONG
		var tone := [Color.WHITE, Color.WHITE, Color.WHITE]
		for part in 3:
			tone[part].a = float(s["w"]) * (1.0 - smoothstep(GOES[part], GOES[part] + GOING, t))
		if PACKED and whole:  # (the same as below, in three calls instead of fifty-four)
			if _uv_row.is_empty():
				for e in 9:
					_uv_row.append(Vector2(0.0, tops[e]))
					_uv_row.append(Vector2(0.0, tops[e] + (SMEAR if e < 3 else TREAD) / TALL))
			uvs.append_array(Transform2D(0.0, Vector2(u, 0.0)) * _uv_row)
			var t0: Color = tone[0]
			var t1: Color = tone[1]
			var t2: Color = tone[2]
			cols.append_array([t0, t0, t1, t1, t2, t2, t0, t0, t1, t1, t2, t2, t0, t0, t1, t1, t2, t2])
			continue
		for e in 9:
			var v0 := tops[e]
			uvs.append(Vector2(u, v0))
			uvs.append(Vector2(u, v0 + (SMEAR if e < 3 else TREAD) / TALL))
			var c: Color = tone[e % 3]
			if whole:
				cols.append(c)
				cols.append(c)
			else:
				for k in 2:
					var q := e * 2 + k
					cols.append(Color(c, c.a * _end(d, ends[q], 26.0, reach) * lerpf(1.0, _end(to_end, ends[ENDS + q], 26.0, reach), left)))
	for e in 9:  # (the smear first, the prints over it)
		for i in range(1, row.size()):
			var b := i * 18 + e * 2
			if cols[b].a + cols[b + 1].a + cols[b - 18].a + cols[b - 17].a > 0.004:
				idx.append_array([b - 18, b - 17, b + 1, b - 18, b + 1, b])
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(item, idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), MUD.get_rid())
