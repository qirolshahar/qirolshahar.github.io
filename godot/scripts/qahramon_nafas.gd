class_name QahramonNafas
extends SkeletonModifier3D
## Breathing: the chest (Spine2) and the collarbones rise and settle slowly. Three bones.
var rate := 0.28          ## breaths a second at rest; the player raises it with speed
var amount_deg := 0.9
var _t := 0.0
var _ph := 0.0            ## v135: the breath's own phase, so a change of rate never jumps the chest
var _ax := {}
var _sp := -1
var _cl := -1
var _cr := -1
func setup(sk: Skeleton3D) -> bool:
	_ax = QahramonAxes.of(sk)
	_sp = sk.find_bone("Spine2"); _cl = sk.find_bone("LeftShoulder"); _cr = sk.find_bone("RightShoulder")
	return _sp >= 0 and not _ax.is_empty()
func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _sp < 0:
		return
	var dt := get_process_delta_time() if Engine.get_main_loop() else 0.016
	_t += dt
	_ph = fmod(_ph + TAU * rate * dt, TAU)
	# a breath in is quicker than the breath out
	var s := sin(_ph) + 0.18 * sin(2.0 * _ph)
	QahramonAxes.turn(sk, _sp, Quaternion(_ax.left, -deg_to_rad(amount_deg) * s))
	if _cl >= 0:
		QahramonAxes.turn(sk, _cl, Quaternion(_ax.fwd, deg_to_rad(amount_deg * 1.2) * s))
	if _cr >= 0:
		QahramonAxes.turn(sk, _cr, Quaternion(_ax.fwd, -deg_to_rad(amount_deg * 1.2) * s))
