extends RefCounted
## FPS = completed frames / elapsed time, not the mean of instantaneous FPS.
## Two bad windows avoid changing graphics for one asset/shader hitch.
const WINDOW_S := 4.0
const MIN_FPS := 27.0
var elapsed := 0.0
var frames := 0
var slow_windows := 0

func reset() -> void:
	elapsed = 0.0
	frames = 0
	slow_windows = 0

func step(dt: float) -> bool:
	if dt <= 0.0:
		return false
	# Cap one suspension or window move, but count sustained slow frames.
	elapsed += minf(dt, 0.4)
	frames += 1
	if elapsed < WINDOW_S:
		return false
	var fps := frames / elapsed
	elapsed = 0.0
	frames = 0
	slow_windows = slow_windows + 1 if fps < MIN_FPS else 0
	return slow_windows >= 2
