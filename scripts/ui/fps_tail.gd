extends Node
## The last thing in a frame's _process (fps_meter.gd): how long all the scripts' _process took, for the frame report.

var meter: Node


func _process(_delta: float) -> void:
	if meter != null and meter.on and meter.first_us > 0:
		meter.span += float(Time.get_ticks_usec() - meter.first_us)
