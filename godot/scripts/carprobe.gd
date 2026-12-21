class_name CarProbe
extends ReflectionProbe
## Real reflections in the cars: a reflection probe kept over the part of town the camera looks at, so the paint,
## the chrome and the windows mirror the actual buildings, trees and sky around them (on top of the lacquer's
## panorama, CarGloss). The cars themselves are left out of it (CAR_LAYER), so a car never mirrors its own inside.
## It is taken again, spread over six frames (UPDATE_ONCE), only after the camera has moved on or a while has passed,
## so a weak graphics chip pays for it now and then, not every frame. Off on the compatibility renderer.

const CAR_LAYER := 1 << 16
const STEP := 18.0          ## metres the view may move before the reflection is taken again
const EVERY := 25.0         ## and seconds, for the sun and the street lamps to change in it

var _at := Vector3(0, -9999, 0)
var _t := 0.0


func _init() -> void:
	size = Vector3(110.0, 46.0, 110.0)
	max_distance = 170.0
	intensity = 1.0
	interior = false
	box_projection = false
	enable_shadows = false
	ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	update_mode = ReflectionProbe.UPDATE_ONCE
	cull_mask = 0xFFFFF & ~CAR_LAYER & ~(1 << 17) & ~(1 << 18) & ~(1 << 19)
	mesh_lod_threshold = 4.0


## focus: where the camera looks (the player's car, or the hero on foot)
func step(dt: float, focus: Vector3) -> void:
	_t += dt
	var flat := Vector2(focus.x - _at.x, focus.z - _at.z).length()
	if flat > STEP or absf(focus.y - _at.y) > 6.0 or _t > EVERY:
		_t = 0.0
		_at = focus
		# the eye of the probe at about a car's roof height, above the street
		global_position = focus + Vector3(0, 1.6, 0)
		update_mode = ReflectionProbe.UPDATE_ALWAYS
		update_mode = ReflectionProbe.UPDATE_ONCE
