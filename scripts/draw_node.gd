extends Node2D
## A Node2D whose drawing is done by a callback, so one script can draw several layers.

const FpsMeter = preload("res://scripts/ui/fps_meter.gd")

var draw_fn: Callable


func _draw() -> void:
	if draw_fn.is_valid():
		FpsMeter.begin()
		draw_fn.call(self)
		if FpsMeter.on:  # (the frame report's timings: a test tool; no name made when it is off)
			FpsMeter.end("draw:" + String(draw_fn.get_method()))
