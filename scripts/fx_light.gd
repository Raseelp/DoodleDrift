extends RefCounted
## Lighter smoke and tyre marks (docs/perf-60fps-plan.md, "Lighter effects preview"; Raseel: "60% is good"). Every
## car's tyre smoke, rubber bits and exhaust smoke are fewer and a little fainter, about 60% of before together, and
## the tyre marks are drawn at 60%. Fewer puffs is also less to work out and draw each frame.
## ON false: all as before.

const ON := true
const RATE := 0.7  # puffs made, of before
const ALPHA := 0.85  # how strong each puff is, of before
const MARKS := 0.6  # how dark the tyre marks are, of before
## In a bunch (a rival with two or more other cars close by): each rival makes this share of its puffs (the bunch
## still fills the air; each car's puffs are worked out by script every frame, so five cars together cost the most).
## 1.0: as alone.
const PACK := 0.5
const PACK_NEAR := 700.0  # px: how close the others are for a bunch


static func rate() -> float:
	return RATE if ON else 1.0


static func alpha() -> float:
	return ALPHA if ON else 1.0


static func pack() -> float:
	return PACK if ON else 1.0


static func marks() -> float:
	return MARKS if ON else 1.0
