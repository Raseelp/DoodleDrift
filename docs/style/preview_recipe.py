p='scripts/lot_land.gd'; s=open(p,encoding='utf8').read()
s=s.replace('\n# ---------------------------------------------------------------- the edge of it all','''

func _put(jobs: Array, apart := false) -> void:
	var out: Array = []
	for jb: Array in jobs:
		var kind := String(jb[0])
		if kind == "fill":
			var col: Color = jb[2]
			var big := _area(jb[1])
			var blue := col.b > col.r + 0.14
			var green := col.g > col.r + 0.06 and col.g > col.b + 0.06
			if big > 2600.0 and not (blue and col.b > 0.8 and col.s > 0.35):
				if green:
					jb = ["fill", jb[1], Color(col, col.a * 0.42)]
				elif col.s < 0.06 or col.s < 0.28 and not blue:
					continue
				else:
					jb = ["fill", jb[1], Color(col, col.a * 0.45)]
		elif kind == "poly_c" and (jb[3] as Color).get_luminance() > 0.9:
			jb = ["poly_c", jb[1], 1.3, Color(Kit.PENCIL, 0.55)]
		out.append(jb)
	super._put(out, apart)


# ---------------------------------------------------------------- the edge of it all''',1)
open(p,'w',encoding='utf8',newline='').write(s)
p='scripts/mall_land.gd'; s=open(p,encoding='utf8').read()
a='	for y in range(y0 + (y1 - y0) * part_ / 4,'; assert s.count(a)==1
s=s.replace(a,'	if part_ >= 0:\n		return\n'+a); open(p,'w',encoding='utf8',newline='').write(s)
p='scripts/mall_map.gd'; s=open(p,encoding='utf8').read()
s=s.replace('	return 0.14\n','	return 0.2\n'); s=s.replace('clamp(0.37 + t.g * 0.52 + shade * 0.28','clamp(0.32 + t.g * 0.5 + shade * 0.3'); open(p,'w',encoding='utf8',newline='').write(s)
