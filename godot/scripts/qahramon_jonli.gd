class_name QahramonJonli
extends SkeletonModifier3D
## Each step a little different: very small, smooth random differences on the chest, head and arms, so no two
## steps are the same. 13 channels on 9 bones, a few sines each: next to nothing on a weak laptop.
var intensity := 1.0      ## the player sets it from speed: standing 0.5, walking 1.0, running 1.25
var _t := 0.0
var _ch: Array = []       # [bone, axis, amp_deg, f1, f2, f3, p1, p2, p3]
const CH := [
	["Spine2", "up", 1.6], ["Spine2", "left", 0.9], ["Neck", "up", 1.5], ["Head", "up", 2.5], ["Head", "left", 1.6],
	["LeftArm", "left", 3.5], ["RightArm", "left", 3.5], ["LeftArm", "fwd", 1.5], ["RightArm", "fwd", 1.5],
	["LeftForeArm", "left", 4.0], ["RightForeArm", "left", 4.0], ["LeftHand", "left", 3.0], ["RightHand", "left", 3.0],
]
func setup(sk: Skeleton3D) -> bool:
	var ax := QahramonAxes.of(sk)
	if ax.is_empty():
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for c in CH:
		var i := sk.find_bone(c[0])
		if i < 0:
			continue
		_ch.append([i, ax[c[1]], c[2], rng.randf_range(0.35, 0.7), rng.randf_range(0.8, 1.3), rng.randf_range(1.5, 2.2),
			rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU])
	return _ch.size() > 0
func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_t += get_process_delta_time() if Engine.get_main_loop() else 0.016
	for c in _ch:
		var n: float = (sin(TAU * c[3] * _t + c[6]) * 0.55 + sin(TAU * c[4] * _t + c[7]) * 0.35 + sin(TAU * c[5] * _t + c[8]) * 0.2) / 0.69
		QahramonAxes.turn(sk, c[0], Quaternion(c[1], deg_to_rad(c[2] * intensity * n)))
