extends RefCounted
## Shared world-space bounds and compact local origins for static scenery.
## In Compatibility the visibility-range margins are hysteresis, not an alpha
## cross-fade. Both sides of a near/far pair must measure from the SAME centre,
## regardless of the differently shaped geometry in the near and far meshes.

static func cell(p: Vector3, metres: float) -> Vector2i:
	return Vector2i(floori(p.x / metres), floori(p.z / metres))


## Union a family's meshes in its unplaced local coordinate frame, including
## any offsets shared by the model's sub-parts.
static func family_bounds(parts: Array) -> AABB:
	var box := AABB()
	var first := true
	for part in parts:
		var mesh: Mesh = part[0]
		if not mesh:
			continue
		var part_box: AABB = (part[1] as Transform3D) * mesh.get_aabb()
		box = part_box if first else box.merge(part_box)
		first = false
	return box


## All instances occupy the same positions as before; this just moves the
## MultiMesh node's pivot into the cell and supplies conservative local bounds.
static func world_bounds(local_box: AABB, xforms: Array) -> AABB:
	var box := AABB()
	for i in xforms.size():
		var transformed: AABB = (xforms[i] as Transform3D) * local_box
		box = transformed if i == 0 else box.merge(transformed)
	return box


static func local_transform(xf: Transform3D, piece: Transform3D, anchor: Vector3) -> Transform3D:
	var placed := xf * piece
	placed.origin -= anchor
	return placed


static func make_batch(mesh: Mesh, xforms: Array, box: AABB, part_xf := Transform3D.IDENTITY, custom_data: Array = []) -> MultiMeshInstance3D:
	var origin := box.get_center()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.use_custom_data = not custom_data.is_empty()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, local_transform(xforms[i], part_xf, origin))
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, custom_data[i])
	mm.custom_aabb = AABB(box.position - origin, box.size)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.position = origin
	mmi.set_meta("managed_lod", true)
	return mmi


static func fade_mode(light: bool) -> int:
	return GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED if light else GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
