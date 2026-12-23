class_name Livery
## Pictures stuck on cars: the owner's taxi, ambulance, police and advert liveries (assets/decals) and Uzbek number
## plates. Each picture is projected onto the car's own painted panels (or its plate mesh), triangle by triangle, so
## it follows the curve of the body and moves with a door that opens; the result is cached per mesh, so a model
## pays for it once however many of it drive about.

const DECALS := {"taxi_side": 4.6, "police_side": 2.2, "amb_side": 3.7, "omon_side": 3.41,
	"ad_nonvoy": 1.85, "ad_tezkor": 2.77, "ad_muzbek": 1.75}
const ADS := ["ad_nonvoy", "ad_tezkor", "ad_muzbek"]
const PLATES := 14
const Mounts := preload("res://scripts/plate_mounts.gd")

static var _mesh_cache := {}     ## "key|mesh id" -> ArrayMesh (or null: nothing landed on that mesh)
static var _mats := {}
static var _plate_i := 0


static func mat(name: String) -> StandardMaterial3D:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	var path := "res://textures/plates/%s.png" % name if name.begins_with("plate_") else "res://assets/decals/%s.webp" % name
	m.albedo_texture = load(path) as Texture2D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.roughness = 0.55
	m.metallic = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if name.begins_with("plate_"):
		# plates are retro-reflective: a touch of their own light so they read at night and in shade
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = Color(1, 1, 1)
		m.emission_energy_multiplier = 0.18
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	if name == "plate_tracker_redline":
		m.roughness = 0.42
		m.metallic = 0.18
		m.normal_enabled = true
		m.normal_texture = preload("res://textures/plates/plate_tracker_redline_normal.png")
		m.normal_scale = 0.8
		m.emission_energy_multiplier = 0.035
	_mats[name] = m
	return m


## the car's size in the holder's frame
static func body_box(holder: Node3D, model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in Car._meshes(model):
		var b: AABB = Car._rel_xform(mi, holder) * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


# ---------------------------------------------------------------- the liveries
## kind: "taxi", "police", "amb", or one of ADS; plates go on every car with a plate mesh
static func dress(holder: Node3D, model: Node3D, kind: String, model_key: String) -> void:
	var box := body_box(holder, model)
	if kind == "taxi":
		_sides(holder, model, model_key, "taxi_side", box, 0.36, 0.78, 0.0, 0.3)
		_roof_sign(holder, box, _roof_at(holder, model, model_key, box))
	elif kind == "police":
		_sides(holder, model, model_key, "police_side", box, 0.4, 0.86, 0.0, 0.55)
		var c := Vector3(box.get_center().x, box.end.y, box.end.z - box.size.z * 0.17)
		project(holder, model, model_key + "|police_hood", "police_hood", c, Vector3(1, 0, 0) * -1.0, Vector3(0, 0, 1),
			Vector3(0, -1, 0), Vector3(0.75, 0.58, box.size.y * 1.2), _paint_surface)
	elif kind == "amb":
		_sides(holder, model, model_key, "amb_side", box, 0.55, 0.6, -0.08, 0.32)
	elif kind in ADS:
		_sides(holder, model, model_key, kind, box, 0.56, 0.58, -0.1, 0.46)
	plates(holder, model, model_key)


## the same picture on both flanks, readable from either side
static func _sides(holder: Node3D, model: Node3D, key: String, name: String, box: AABB, fy: float, fl: float, dz: float, max_h: float) -> void:
	var aspect: float = DECALS[name]
	var w := box.size.z * fl
	var h := w / aspect
	if h > box.size.y * max_h:
		h = box.size.y * max_h
		w = h * aspect
	var y := box.position.y + box.size.y * fy
	var z := box.get_center().z + box.size.z * dz
	for sd in [1.0, -1.0]:
		var n := Vector3(-sd, 0, 0)                      # looking at the flank from outside
		var u := n.cross(Vector3.UP).normalized()          # the viewer's right
		var c := Vector3(box.get_center().x + sd * box.size.x * 0.38, y, z)
		project(holder, model, "%s|%s|%d" % [key, name, int(sd)], name, c, u, Vector3.UP, n,
			Vector3(w, h, box.size.x * 0.5), _paint_surface)


static func _paint_surface(mat_name: String) -> bool:
	return mat_name == "Body" or mat_name == "Body_Alt" or mat_name.begins_with("Skin")


static var _roofs := {}


## how high the painted roof is where the sign stands (an aerial makes the car's box taller than that)
static func _roof_at(holder: Node3D, model: Node3D, key: String, box: AABB) -> float:
	if not _roofs.has(key):
		var best := -1e9
		for mi in Car._meshes(model):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			var xf: Transform3D = Car._rel_xform(mi, holder)
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s)
				if m == null or not _paint_surface(String(m.resource_name)):
					continue
				for v in (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var p := xf * v
					if absf(p.x - box.get_center().x) < 0.35 and absf(p.z - box.get_center().z + 0.2) < 0.45:
						best = maxf(best, p.y)
		_roofs[key] = best - box.position.y if best > box.get_center().y else box.size.y
	return box.position.y + float(_roofs[key])


## the yellow TAXI sign on the roof, lit at night
static func _roof_sign(holder: Node3D, box: AABB, top: float) -> void:
	var sign := Node3D.new()
	sign.name = "TaxiSign"
	sign.position = Vector3(box.get_center().x, top, box.get_center().z - 0.2)
	holder.add_child(sign)
	var base := MeshInstance3D.new()
	base.layers = CarProbe.CAR_LAYER
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.26, 0.2)
	base.mesh = bm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.95, 0.72, 0.08)
	dark.roughness = 0.5
	base.material_override = dark
	base.position.y = 0.13
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.add_child(base)
	var face := mat("taxi_roof").duplicate() as StandardMaterial3D
	face.emission_enabled = true
	face.emission_texture = face.albedo_texture
	face.emission = Color(1, 1, 1)
	face.emission_energy_multiplier = 0.35
	for s in [1.0, -1.0]:
		var q := MeshInstance3D.new()
		q.layers = CarProbe.CAR_LAYER
		var qm := QuadMesh.new()
		qm.size = Vector2(0.66, 0.36)
		q.mesh = qm
		q.material_override = face
		q.position = Vector3(0, 0.15, s * 0.102)
		q.rotation.y = 0.0 if s > 0.0 else PI
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sign.add_child(q)


## An Uzbek plate at the front and the back, where this model carries its plates (scripts/plate_mounts.gd). A small grid, not
## one flat panel, so a dent in the bumper bends it too. A car without mounts keeps the plates it was published with.
static func plates(_holder: Node3D, model: Node3D, key: String) -> void:
	key = key.get_file()
	if not Mounts.AT.has(key):
		return
	var tracker := key == Car.TRACKER_ID
	var picture := _plate_mat("plate_tracker_redline" if tracker else "plate_%02d" % (_plate_i % PLATES))
	if not tracker:
		_plate_i += 1
	for i in 2:
		var at: Array = Mounts.AT[key][i]
		var front := i == 0
		if tracker:
			# Solid 3-D holder with a separate high-res reflective face.
			var holder := MeshInstance3D.new()
			holder.name = "TrackerPlateHolderFront" if front else "TrackerPlateHolderRear"
			holder.layers = CarProbe.CAR_LAYER
			var box := BoxMesh.new()
			box.size = Vector3(at[4], at[5], 0.012)
			holder.mesh = box
			holder.material_override = _black()
			holder.transform = plate_at(at, front, 0.005)
			holder.visibility_range_end = 75.0
			model.add_child(holder)
			_panel(model, "plate", Vector2(0.52, 0.112), at, front, 0.012, picture)
			continue
		if float(at[5]) > 0.0:
			_panel(model, "holder|%s|%s" % [at[4], at[5]], Vector2(at[4], at[5]), at, front, -0.0015, _black())
		_panel(model, "plate", Vector2(0.52, 0.112), at, front, 0.0015, picture)


## where a plate sits in the model's own frame (forward +X): x to the reader's right, y up, z out of the car
static func plate_at(at: Array, front: bool, out: float) -> Transform3D:
	var s := 1.0 if front else -1.0
	var b := Basis(Vector3.UP, s * PI / 2.0) * Basis(Vector3(1, 0, 0), deg_to_rad(float(at[2])))
	return Transform3D(b, Vector3(s * float(at[0]), at[1], at[3]) + b.z * out)


static func _panel(model: Node3D, kind: String, size: Vector2, at: Array, front: bool, out: float, m: Material) -> void:
	if not _mesh_cache.has(kind):
		var pm := PlaneMesh.new()
		pm.orientation = PlaneMesh.FACE_Z
		pm.size = size
		pm.subdivide_width = 7
		pm.subdivide_depth = 1
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pm.get_mesh_arrays())
		_mesh_cache[kind] = am
	var d := MeshInstance3D.new()
	d.layers = CarProbe.CAR_LAYER
	d.mesh = _mesh_cache[kind]
	d.material_override = m
	d.transform = plate_at(at, front, out)
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.visibility_range_end = 45.0      # a few points from further away, and the far copies have none
	model.add_child(d)


static func _black() -> ShaderMaterial:
	if not _mats.has("holder"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/plate.gdshader")
		m.set_shader_parameter("tint", Color(0.03, 0.03, 0.032))
		m.set_shader_parameter("rough", 0.6)
		m.set_shader_parameter("lift", 0.004)       # behind its plate, in front of the bumper
		m.set_shader_parameter("lift_far", 0.003)
		_mats["holder"] = m
	return _mats["holder"]


## a plate on a car: the picture of mat(name) in the shader that keeps it in front of the bumper from any distance
static func _plate_mat(name: String) -> ShaderMaterial:
	var key := "on|" + name
	if not _mats.has(key):
		var from := mat(name)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/plate.gdshader")
		m.set_shader_parameter("picture", from.albedo_texture)
		m.set_shader_parameter("glow", from.emission_energy_multiplier)
		m.set_shader_parameter("rough", from.roughness)
		m.set_shader_parameter("metal", from.metallic)
		if from.normal_enabled:
			m.set_shader_parameter("relief", from.normal_texture)
			m.set_shader_parameter("relief_depth", from.normal_scale)
		_mats[key] = m
	return _mats[key]


# ---------------------------------------------------------------- the projection
## project picture `name` onto the surfaces of `model` that `which(material name)` accepts, through the box centred
## at c (holder frame): u to the picture's right, v up, n into the surface; size = width, height, depth
static func project(holder: Node3D, model: Node3D, key: String, name: String, c: Vector3, u: Vector3, v: Vector3, n: Vector3,
		size: Vector3, which: Callable) -> void:
	var material := mat(name)
	for mi in Car._meshes(model):
		var mesh_i := mi as MeshInstance3D
		var ck := "%s|%d" % [key, mesh_i.mesh.get_instance_id()]
		var am: ArrayMesh
		if _mesh_cache.has(ck):
			am = _mesh_cache[ck]
		else:
			am = _build(mesh_i.mesh, Car._rel_xform(mesh_i, holder), c, u, v, n, size, which)
			_mesh_cache[ck] = am
		if am == null:
			continue
		var d := MeshInstance3D.new()
		d.layers = CarProbe.CAR_LAYER
		d.mesh = am
		d.material_override = material
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.visibility_range_end = mesh_i.visibility_range_end
		d.visibility_range_end_margin = mesh_i.visibility_range_end_margin
		mesh_i.add_child(d)


## the clipped, UV-mapped pieces of one mesh, in that mesh's own space
static func _build(m: Mesh, xf: Transform3D, c: Vector3, u: Vector3, v: Vector3, n: Vector3, size: Vector3, which: Callable) -> ArrayMesh:
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	var hd := size.z * 0.5
	var nb := xf.basis.inverse().transposed()
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_uv := PackedVector2Array()
	for s in m.get_surface_count():
		var sm := m.surface_get_material(s)
		if sm == null or not which.call(String(sm.resource_name)):
			continue
		var arr := m.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := idx.size() if idx.size() > 0 else vs.size()
		# every vertex once in the picture's frame
		var q := PackedVector3Array()
		q.resize(vs.size())
		for i in vs.size():
			var p := xf * vs[i] - c
			q[i] = Vector3(p.dot(u), p.dot(v), p.dot(n))
		for t in range(0, count - 2, 3):
			var i0 := idx[t] if idx.size() > 0 else t
			var i1 := idx[t + 1] if idx.size() > 0 else t + 1
			var i2 := idx[t + 2] if idx.size() > 0 else t + 2
			var a := q[i0]
			var b := q[i1]
			var d := q[i2]
			# quick rejects: all three past the same edge of the box
			if (a.x > hw and b.x > hw and d.x > hw) or (a.x < -hw and b.x < -hw and d.x < -hw):
				continue
			if (a.y > hh and b.y > hh and d.y > hh) or (a.y < -hh and b.y < -hh and d.y < -hh):
				continue
			if (a.z > hd and b.z > hd and d.z > hd) or (a.z < -hd and b.z < -hd and d.z < -hd):
				continue
			# only the side that faces the picture (its normal points back against n)
			var fn: Vector3
			if ns.size() == vs.size():
				fn = (nb * (ns[i0] + ns[i1] + ns[i2])).normalized()
			else:
				fn = -(xf.basis * (vs[i1] - vs[i0]).cross(vs[i2] - vs[i0])).normalized()
			if fn.dot(n) > -0.25:
				continue
			# clip the triangle to the picture's rectangle (Sutherland-Hodgman), carrying the mesh-space point along
			var poly := [[a, vs[i0]], [b, vs[i1]], [d, vs[i2]]]
			poly = _clip(poly, 0, hw)
			poly = _clip(poly, 0, -hw)
			poly = _clip(poly, 1, hh)
			poly = _clip(poly, 1, -hh)
			if poly.size() < 3:
				continue
			var lift := (xf.basis.inverse() * (-n)).normalized() * 0.004
			for k in range(1, poly.size() - 1):
				for e in [poly[0], poly[k], poly[k + 1]]:
					var pq: Vector3 = e[0]
					out_v.append((e[1] as Vector3) + lift)
					out_n.append((xf.basis.inverse() * (-n)).normalized())
					out_uv.append(Vector2(pq.x / size.x + 0.5, 0.5 - pq.y / size.y))
	if out_v.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_v
	arrays[Mesh.ARRAY_NORMAL] = out_n
	arrays[Mesh.ARRAY_TEX_UV] = out_uv
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


## keep the part of the polygon on the inner side of axis (0: x, 1: y) = limit
static func _clip(poly: Array, axis: int, limit: float) -> Array:
	if poly.size() < 3:
		return []
	var out := []
	var sgn := 1.0 if limit > 0.0 else -1.0
	for i in poly.size():
		var cur: Array = poly[i]
		var prv: Array = poly[i - 1]
		var cv: float = (cur[0] as Vector3)[axis] * sgn
		var pv: float = (prv[0] as Vector3)[axis] * sgn
		var lim := absf(limit)
		var cin := cv <= lim
		var pin := pv <= lim
		if cin != pin:
			var t := (lim - pv) / (cv - pv)
			out.append([(prv[0] as Vector3).lerp(cur[0], t), (prv[1] as Vector3).lerp(cur[1], t)])
		if cin:
			out.append(cur)
	return out
