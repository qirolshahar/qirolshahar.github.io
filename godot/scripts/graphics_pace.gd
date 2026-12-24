extends RefCounted
## Frame rate is total frames / total time, not the arithmetic mean of each
## individual 1/delta. The latter can badly overstate smoothness in a hilly
## open world with alternating fast and slow frames.
const WINDOW := 5.0
const MAX_SAMPLE := 0.25

static func sample_time(dt: float) -> float:
	# Limit a solitary shader/load hitch, without ignoring sustained <5 FPS.
	return clampf(dt, 0.0001, MAX_SAMPLE)


static func rate(frames: int, seconds: float) -> float:
	return float(frames) / maxf(seconds, 0.0001)


static func label(scale: float, samples: int) -> String:
	var aa := ["o‘chiq", "2×", "4×", "8×"]
	return "3D: %d%% · MSAA: %s" % [roundi(scale * 100.0), aa[clampi(samples, 0, aa.size() - 1)]]


## A fixed preset is respected, even if the GPU is slow. Lower carefully at
## the explicit low preset; keep O'rta and above at full window resolution.
static func fixed_compatibility(quality: int, software: bool) -> Array:
	if quality <= 0:
		return [0.85 if software else 0.88, Viewport.MSAA_DISABLED if software else Viewport.MSAA_2X]
	return [1.0, Viewport.MSAA_DISABLED if software else Viewport.MSAA_4X]


static func ultra_scale(height: float) -> float:
	return clampf(2160.0 / maxf(height, 1.0), 1.0, 2.0)
