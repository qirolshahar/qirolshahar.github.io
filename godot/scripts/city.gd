class_name City
extends Node3D
## Builds the city from the same grid as the web game (index.html): 12x12 blocks of 72 m with 18 m roads,
## four lots per block, the same seeded choice of building model per lot, parks and the stadium block.

const PITCH := 90.0
const NB := 12
const ORG := -540.0
const RH := 9.0
const END := ORG + NB * PITCH
const BOFF := 2
const STADIUM := Vector2i(9, 6)
const SIDEWALK_H := 0.18
const ROAD_Y := 0.0
## light = the OpenGL renderer for PCs without a graphics card: shorter draw distances
var light := false
var TREE_RANGE := 260.0
var BUILDING_RANGE := 950.0
var PROP_RANGE := 110.0

const MODELS := {
	"apartment": "modern_apartment_building.glb", "tower": "apartment_tower_block.glb",
	"villa": "modern_villa_apartment.glb", "office": "modern_office_building.glb",
	"commercial": "modern_commercial_building.glb", "mall": "modern_shopping_mall.glb",
	"university": "modern_university_building.glb", "police": "modern_police_station.glb",
	"cinema": "modern_multiplex_cinema.glb", "hospital": "large_city_hospital.glb",
	"gas": "modern_gas_station.glb",
}
const POOLS := {
	"down": ["tower", "tower", "office", "apartment", "mall", "office", "tower", "commercial", "cinema"],
	"mid": ["office", "apartment", "commercial", "university", "cinema", "mall", "villa", "office", "tower"],
	"out": ["apartment", "villa", "commercial", "university", "apartment", "villa", "office", "commercial"],
}
## special lots of the web game: [bx, bz, la, lb] -> model
const SPECIAL_LOTS := {
	Vector4i(5, 5, 0, 0): "police", Vector4i(6, 5, 1, 0): "hospital", Vector4i(5, 6, 0, 1): "shop",
	Vector4i(6, 6, 1, 1): "mall", Vector4i(5, 4, 0, 1): "commercial", Vector4i(6, 4, 1, 0): "bank",
	Vector4i(4, 5, 1, 1): "commercial", Vector4i(4, 6, 0, 0): "commercial",
	Vector4i(3, 8, 0, 0): "gas", Vector4i(8, 3, 1, 1): "gas", Vector4i(8, 8, 1, 0): "gas",
}

var blocks: Array = []          ## {bx, bz, x0, z0, type}
var parking_spots: Array = []   ## [Vector3 position, float yaw]
var spawn_point := Vector3.ZERO
var lamp_heads := PackedVector3Array()   ## where each street lamp's light is, for the night lights near the player
var special_places: Array = []  ## [kind, x0, z0, x1, z1, front (+1 / -1 along z)] for buildings you can enter
var _templates := {}            ## file -> {aabb, big, small}
var _bld_xf := {}               ## "file|chunk" -> Array of Transform3D
var _rng := RandomNumberGenerator.new()
var _mats := {}


static func gl(i: int) -> float:
	return ORG + i * PITCH


## 32-bit multiply with wrap-around, like JavaScript's Math.imul (kept unsigned)
static func imul(a: int, b: int) -> int:
	a &= 0xFFFFFFFF
	b &= 0xFFFFFFFF
	var lo := (a & 0xFFFF) * b
	var hi := ((a >> 16) * b) & 0xFFFFFFFF
	return (lo + (hi << 16)) & 0xFFFFFFFF


static func lot_seed(bx: int, bz: int, la: int, lb: int) -> int:
	var v := (imul(bx + 11, 73856093) ^ imul(bz + 17, 19349663) ^ imul(la + 23, 83492791) ^ imul(lb + 31, 2654435761)) & 0xFFFFFFFF
	v ^= v >> 13
	v = imul(v, 1274126177)
	return (v ^ (v >> 16)) & 0xFFFFFFFF


func build() -> void:
	if light:
		TREE_RANGE = 150.0
		BUILDING_RANGE = 620.0
		PROP_RANGE = 60.0
	_rng.seed = 4242
	_make_materials()
	for bx in NB:
		for bz in NB:
			var d := Vector2(bx - (NB / 2.0 - 0.5), bz - (NB / 2.0 - 0.5)).length()
			var park := (bx == 2 + BOFF and bz == 5 + BOFF) or (bx == 5 + BOFF and bz == 2 + BOFF) \
				or (bx == 1 and bz == 9) or (bx == 10 and bz == 2) or (bx == 9 and bz == 10)
			var t := "park" if park else ("stadium" if Vector2i(bx, bz) == STADIUM else ("down" if d < 1.9 else ("mid" if d < 3.3 else "out")))
			blocks.append({"bx": bx, "bz": bz, "x0": gl(bx) + RH, "z0": gl(bz) + RH, "type": t})
	_build_ground()
	_build_markings()
	_build_buildings()
	_flush_buildings()
	_build_parks()
	_build_uzbek_landmarks()
	_build_street_dressing()
	_flush_trees()
	_flush_props()
	spawn_point = Vector3(gl(6) + RH + 2.0, SIDEWALK_H, gl(6) + 30.0)


# ---------------------------------------------------------------- materials
func _tex(name: String) -> Texture2D:
	return load("res://assets/tex/" + name) as Texture2D


func _make_materials() -> void:
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_texture = _tex("asphalt_c.jpg")
	asphalt.normal_enabled = true
	asphalt.normal_texture = _tex("asphalt_n.jpg")
	asphalt.normal_scale = 0.7
	asphalt.albedo_color = Color(0.78, 0.78, 0.8)
	asphalt.roughness = 0.92
	asphalt.uv1_triplanar = true
	asphalt.uv1_world_triplanar = true
	asphalt.uv1_scale = Vector3(1, 1, 1) / 6.0
	asphalt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats["asphalt"] = asphalt

	var pave := StandardMaterial3D.new()
	pave.albedo_texture = _tex("pave_c.jpg")
	pave.normal_enabled = true
	pave.normal_texture = _tex("pave_n.jpg")
	# the paving photo is very light; real pavement is a mid grey that has seen some dirt
	pave.albedo_color = Color(0.8, 0.79, 0.76)
	pave.roughness = 0.85
	pave.uv1_triplanar = true
	pave.uv1_world_triplanar = true
	pave.uv1_scale = Vector3(1, 1, 1) / 4.0
	pave.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats["pave"] = pave

	var grass := StandardMaterial3D.new()
	grass.albedo_texture = _tex("grass_c.jpg")
	grass.albedo_color = Color(0.82, 0.9, 0.78)
	grass.roughness = 0.95
	grass.uv1_triplanar = true
	grass.uv1_world_triplanar = true
	grass.uv1_scale = Vector3(1, 1, 1) / 5.0
	grass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats["grass"] = grass

	var curb := StandardMaterial3D.new()
	curb.albedo_color = Color(0.62, 0.62, 0.6)
	curb.roughness = 0.8
	_mats["curb"] = curb

	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.92, 0.92, 0.88)
	paint.roughness = 0.7
	_mats["paint"] = paint
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color(0.95, 0.75, 0.15)
	yellow.roughness = 0.7
	_mats["yellow"] = yellow

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.22, 0.23, 0.25)
	metal.metallic = 0.6
	metal.roughness = 0.45
	_mats["metal"] = metal
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1, 0.95, 0.85)
	lamp.emission_enabled = true
	lamp.emission = Color(1, 0.9, 0.7)
	lamp.emission_energy_multiplier = 0.0
	_mats["lamp"] = lamp


# ---------------------------------------------------------------- ground
func _static_box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.position = pos
	body.add_child(cs)
	add_child(body)


func _build_ground() -> void:
	var size := END - ORG + 400.0
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	ground.mesh = pm
	ground.material_override = _mats["asphalt"]
	ground.position = Vector3((ORG + END) / 2.0, 0, (ORG + END) / 2.0)
	add_child(ground)
	_static_box(Vector3(ground.position.x, -1.0, ground.position.z), Vector3(size, 2.0, size))

	# one raised slab per block. The collision is a low frustum so feet and wheels roll up the curb instead of hitting a wall.
	var w := PITCH - 2.0 * RH
	var slab := BoxMesh.new()
	slab.size = Vector3(w, SIDEWALK_H, w)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = slab
	mm.instance_count = blocks.size()
	var curb_shape := ConvexPolygonShape3D.new()
	var h := w / 2.0
	var top := h - 0.35
	curb_shape.points = PackedVector3Array([
		Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h),
		Vector3(-top, SIDEWALK_H, -top), Vector3(top, SIDEWALK_H, -top), Vector3(top, SIDEWALK_H, top), Vector3(-top, SIDEWALK_H, top)])
	var body := StaticBody3D.new()
	add_child(body)
	for i in blocks.size():
		var b: Dictionary = blocks[i]
		var c: Vector3 = Vector3(b.x0 + w / 2.0, SIDEWALK_H / 2.0, b.z0 + w / 2.0)
		mm.set_instance_transform(i, Transform3D(Basis(), c))
		var cs := CollisionShape3D.new()
		cs.shape = curb_shape
		cs.position = Vector3(c.x, 0.0, c.z)
		body.add_child(cs)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mats["pave"]
	add_child(mmi)


func _quad_mm(mat: Material, xforms: Array, size: Vector2) -> void:
	var q := PlaneMesh.new()
	q.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_markings() -> void:
	var dashes: Array = []
	var stripes: Array = []
	var stops: Array = []
	var y := 0.012
	for i in NB + 1:
		var c := gl(i)
		for j in NB:
			var a := gl(j) + RH + 6.0
			var e := gl(j + 1) - RH - 6.0
			var t := a
			while t < e:
				# dashed centre line along z (road at x = c) and along x (road at z = c)
				dashes.append(Transform3D(Basis(), Vector3(c, y, t + 1.5)))
				dashes.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(t + 1.5, y, c)))
				t += 7.0
		# zebra crossings on all four arms of every crossing, plus stop lines
		for j in NB + 1:
			var x := gl(i)
			var z := gl(j)
			for s in [-1.0, 1.0]:
				for k in range(-3, 4):
					var off: float = k * 1.2
					stripes.append(Transform3D(Basis(), Vector3(x + off, y, z + s * (RH + 2.2))))
					stripes.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x + s * (RH + 2.2), y, z + off)))
				stops.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x - s * RH / 2.0, y, z + s * (RH + 4.2))))
				stops.append(Transform3D(Basis(), Vector3(x + s * (RH + 4.2), y, z + s * RH / 2.0)))
	_quad_mm(_mats["paint"], dashes, Vector2(0.16, 3.0))
	_quad_mm(_mats["paint"], stripes, Vector2(0.6, 3.6))
	_quad_mm(_mats["paint"], stops, Vector2(RH - 0.4, 0.4))


# ---------------------------------------------------------------- buildings
func _template(file: String) -> Dictionary:
	if _templates.has(file):
		return _templates[file]
	var scene := load("res://assets/buildings/" + file) as PackedScene
	var t := {}
	if scene:
		var inst := scene.instantiate() as Node3D
		var box := _scene_aabb(inst)
		# the model's 13 or so parts are baked into two meshes (big shell, small rooftop bits) with one surface per
		# material: plain-coloured parts share one vertex-coloured material, so a building is 3-4 draws, not 13
		var big := {}
		var small := {}
		for mi in Car._meshes(inst):
			var m: Mesh = (mi as MeshInstance3D).mesh
			var xf := Car._rel_xform(mi, inst)
			var sz := (xf * m.get_aabb()).size
			var groups: Dictionary = small if maxf(sz.x, maxf(sz.y, sz.z)) < 6.0 else big
			for si in m.get_surface_count():
				_bake_add(groups, m, si, (mi as MeshInstance3D).get_active_material(si), xf, String(mi.name))
		inst.free()
		t = {"aabb": box, "big": _bake_mesh(big), "small": _bake_mesh(small)}
	_templates[file] = t
	return t


func _bake_add(groups: Dictionary, m: Mesh, si: int, mat: Material, xf: Transform3D, part := "") -> void:
	var bm := mat as BaseMaterial3D
	var plain := bm == null or (bm.albedo_texture == null and not bm.emission_enabled
		and bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED) or part == "glass" or part.ends_with("_textured_panels")
	var key: Variant = "vc" if plain else mat
	if not groups.has(key):
		groups[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
			"c": PackedColorArray(), "i": PackedInt32Array()}
	var g: Dictionary = groups[key]
	var a := m.surface_get_arrays(si)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var norms = a[Mesh.ARRAY_NORMAL]
	var uvs = a[Mesh.ARRAY_TEX_UV]
	var idx = a[Mesh.ARRAY_INDEX]
	# packed arrays are copied on write: work on locals and store them back
	var gv: PackedVector3Array = g.v
	var gn: PackedVector3Array = g.n
	var guv: PackedVector2Array = g.uv
	var gc: PackedColorArray = g.c
	var gi: PackedInt32Array = g.i
	g.v = PackedVector3Array()
	g.n = PackedVector3Array()
	g.uv = PackedVector2Array()
	g.c = PackedColorArray()
	g.i = PackedInt32Array()
	var base := gv.size()
	var col := (bm.albedo_color if bm else Color(0.7, 0.7, 0.7)).srgb_to_linear()
	# walls and panels take the building's colour, frames and fins its trim colour, windows are tinted glass
	col.a = 1.0 if part in ["interior_core", "roof_penthouse", "concrete_edge", "stone_column", "metal_fin"] else \
		(0.5 if part in ["metal", "bronze"] or part.ends_with("_textured_panels") else (0.25 if part == "glass" else 0.0))
	var nb := xf.basis.inverse().transposed()
	for k in verts.size():
		gv.append(xf * verts[k])
		gn.append((nb * (norms[k] as Vector3)).normalized() if norms != null else Vector3.UP)
		# plain parts carry their colour mask in UV.x (vertex colour alpha does not reach the shader)
		guv.append(Vector2(col.a, 0.0) if plain else (uvs[k] if uvs != null else Vector2.ZERO))
		if plain:
			gc.append(col)
	if idx != null and (idx as PackedInt32Array).size() > 0:
		for k in (idx as PackedInt32Array):
			gi.append(base + k)
	else:
		for k in verts.size():
			gi.append(base + k)
	g.v = gv
	g.n = gn
	g.uv = guv
	g.c = gc
	g.i = gi


func _bake_mesh(groups: Dictionary) -> Mesh:
	if groups.is_empty():
		return null
	var im := ImporterMesh.new()
	for key in groups:
		var g: Dictionary = groups[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g.v
		arr[Mesh.ARRAY_NORMAL] = g.n
		arr[Mesh.ARRAY_TEX_UV] = g.uv
		arr[Mesh.ARRAY_INDEX] = g.i
		var mat: Material
		if key is String:
			arr[Mesh.ARRAY_COLOR] = g.c
			mat = _building_vc_mat()
		else:
			mat = key
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).normal_enabled:
				mat = mat.duplicate()
				(mat as BaseMaterial3D).normal_enabled = false
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat)
	# lower detail versions for distance (the window grids are most of the triangles)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


func _building_vc_mat() -> Material:
	if not _mats.has("bld_vc"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/building.gdshader")
		_mats["bld_vc"] = m
	return _mats["bld_vc"]


## facade colours (sRGB): concrete, limestone, sandstone, brick, render and dark glass-panel greys. Real streets are
## muted; the bright mint, coral and purple there were before made the city look like a cartoon.
const FACADES := {
	"down": [Color("c9ccce"), Color("7d8a96"), Color("a88a72"), Color("5d6b74"), Color("cfc4ae"), Color("9aa1a8"),
		Color("767d7a"), Color("e1ddd5"), Color("94604f"), Color("66717b"), Color("b8a27a")],
	"mid": [Color("cfb48f"), Color("a8664f"), Color("9fa9ab"), Color("ddd4c3"), Color("a3a690"), Color("b98a6a"),
		Color("c4ad7c"), Color("8c4c40"), Color("8496a8"), Color("e6e1d6"), Color("8a8290")],
	"out": [Color("dcc39a"), Color("b9735a"), Color("a8b5ae"), Color("e3d6b8"), Color("b2b38f"), Color("c8955c"),
		Color("b07c78"), Color("9aa8b8"), Color("a8714f"), Color("ebe6dc"), Color("9d93a6"), Color("8aa59c")],
}


func _facade(zone: String, seed: int) -> Color:
	var pal: Array = FACADES.get(zone, FACADES.out)
	var c: Color = BldGen._muted((pal[absi(seed >> 3) % pal.size()] as Color).srgb_to_linear(), 0.2, 0.92)
	c.a = [0.8, 0.8, 0.45, 0.1][absi(seed >> 11) & 3]   # trim: light, light, anthracite, deeper shade
	return c


static func _scene_aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [[root, Transform3D()]]
	while stack.size() > 0:
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		if n != root and n is Node3D:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var b := xf * (n as MeshInstance3D).mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		for ch in n.get_children():
			stack.append([ch, xf])
	return box


func _place_building(model: String, x0: float, z0: float, x1: float, z1: float, rot: float, target_h: float,
		colour := Color(0.8, 0.8, 0.8, 0.12)) -> void:
	var t := _template(MODELS[model])
	if t.is_empty():
		return
	var box: AABB = t.aabb
	var ca := absf(cos(rot))
	var sa := absf(sin(rot))
	var rw := ca * box.size.x + sa * box.size.z
	var rd := sa * box.size.x + ca * box.size.z
	var max_w := minf(27.5, x1 - x0)
	var max_d := minf(27.5, z1 - z0)
	var s := minf(target_h / maxf(box.size.y, 0.001), minf(max_w / maxf(rw, 0.001), max_d / maxf(rd, 0.001)))
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	var c := box.get_center()
	var at := Transform3D(Basis(Vector3.UP, rot), Vector3(cx, SIDEWALK_H, cz))
	var xf := at * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(-c.x * s, -box.position.y * s, -c.z * s))
	var key: String = MODELS[model] + "|" + str(Vector2i(int(floor((cx - ORG) / (PITCH * 2.0))), int(floor((cz - ORG) / (PITCH * 2.0)))))
	if not _bld_xf.has(key):
		_bld_xf[key] = []
	(_bld_xf[key] as Array).append([xf, colour])
	# collision: the model's footprint, rotated like the model
	var body := StaticBody3D.new()
	body.transform = at
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(box.size.x * s, box.size.y * s, box.size.z * s)
	cs.shape = sh
	cs.position = Vector3(0, box.size.y * s / 2.0, 0)
	body.add_child(cs)
	# occluder: the core of the model (models have setbacks and balconies, so well inside its box)
	var oc := OccluderInstance3D.new()
	var ob := BoxOccluder3D.new()
	ob.size = Vector3(box.size.x * s * 0.7, box.size.y * s * 0.75, box.size.z * s * 0.7)
	oc.occluder = ob
	oc.position = Vector3(0, box.size.y * s * 0.375, 0)
	body.add_child(oc)
	add_child(body)


## Buildings of one model within 2x2 blocks are one MultiMesh: a handful of draws per area instead of hundreds.
## The small rooftop parts are not drawn from far away.
func _flush_buildings() -> void:
	for key in _bld_xf:
		var t: Dictionary = _templates[String(key).get_slice("|", 0)]
		var xfs: Array = _bld_xf[key]
		for part in ["big", "small"]:
			if t[part] == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = t[part]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, xfs[i][0])
				mm.set_instance_custom_data(i, xfs[i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.visibility_range_end = BUILDING_RANGE if part == "big" else (140.0 if light else 220.0)
			add_child(mmi)
	_bld_xf.clear()


## small parts of a building (rooftop units, planters, window frames...) are not drawn from far away: they are
## most of a building's draw calls and invisible at that distance
func _cull_small_parts(n: Node, s: float) -> void:
	for mi in Car._meshes(n):
		var sz: Vector3 = (mi as MeshInstance3D).mesh.get_aabb().size * s
		if maxf(sz.x, maxf(sz.y, sz.z)) < 9.0:
			(mi as GeometryInstance3D).visibility_range_end = 140.0 if light else 220.0


func _set_visibility(n: Node, dist: float) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).visibility_range_end = dist
		(n as GeometryInstance3D).visibility_range_end_margin = 40.0
		(n as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for ch in n.get_children():
		_set_visibility(ch, dist)


var _gen: BldGen


func _build_buildings() -> void:
	_gen = BldGen.new(self, light)
	var rotations := [0.0, PI / 2.0, PI, PI * 1.5]
	for b in blocks:
		if b.type == "park" or b.type == "stadium":
			continue
		for la in 2:
			for lb in 2:
				var lx0: float = b.x0 + 4.0 + la * 34.0
				var lz0: float = b.z0 + 4.0 + lb * 34.0
				var x0 := lx0 + _rng.randf() * 2.5
				var z0 := lz0 + _rng.randf() * 2.5
				var x1 := lx0 + 30.0 - _rng.randf() * 2.5
				var z1 := lz0 + 30.0 - _rng.randf() * 2.5
				var key := Vector4i(b.bx, b.bz, la, lb)
				var seed := lot_seed(b.bx, b.bz, la, lb)
				var zone: String = b.type
				var model: String
				var th: float
				if SPECIAL_LOTS.has(key) and SPECIAL_LOTS[key] in ["bank", "shop"]:
					special_places.append([SPECIAL_LOTS[key], lx0, lz0, lx0 + 30.0, lz0 + 30.0, -1 if lb == 0 else 1])
					continue
				if SPECIAL_LOTS.has(key):
					model = SPECIAL_LOTS[key]
					th = {"police": 16.0, "hospital": 25.0, "gas": 15.0}.get(model, 14.0)
				else:
					var pool: Array = POOLS.get(zone, POOLS.out)
					model = pool[seed % pool.size()]
					th = 76.0 + seed % 29 if zone == "down" else (39.0 + seed % 22 if zone == "mid" else 24.0 + seed % 13)
					# Mix detailed imported GLB architecture with procedural facade blocks.
					# One in three ordinary lots uses a detailed GLB building; procedural blocks preserve
					# street density and keep rendering practical on mid-range hardware.
					var use_imported_model := model in ["mall", "cinema", "university"] or (seed % 3 == 0)
					if not use_imported_model:
						_gen.building(x0, z0, x1, z1, zone, absi(seed))
						continue
				_place_building(model, x0, z0, x1, z1, rotations[(seed >> 7) & 3], th, _facade(zone, seed))
	_gen.flush(BUILDING_RANGE)


# ---------------------------------------------------------------- parks, trees, props
## Trees are drawn as MultiMeshes, one set per 3x3 blocks so the far ones can be culled.
var _tree_parts := {}      ## kind -> Array of [Mesh, Transform3D, Material]
var _tree_xf := {}         ## "kind|chunk" -> Array of Transform3D


func _tree_kind(kind: String) -> Array:
	if _tree_parts.has(kind):
		return _tree_parts[kind]
	var parts: Array = []
	if kind == "chinar":
		var bark := StandardMaterial3D.new()
		bark.albedo_color = Color("78604a")
		bark.roughness = 0.96
		var leaf := StandardMaterial3D.new()
		leaf.albedo_color = Color("4c7545")
		leaf.roughness = 0.92
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.16
		trunk.bottom_radius = 0.34
		trunk.height = 5.4
		trunk.radial_segments = 9
		parts.append([trunk, Transform3D(Basis(), Vector3(0, 2.7, 0)), bark])
		var crown := SphereMesh.new()
		crown.radial_segments = 10
		crown.rings = 6
		crown.radius = 1.0
		crown.height = 1.35
		for p in [Vector3(0, 5.25, 0), Vector3(-0.95, 4.85, 0.15), Vector3(0.9, 4.9, -0.2),
			Vector3(0.1, 5.45, 0.9), Vector3(-0.2, 5.35, -0.9)]:
			parts.append([crown, Transform3D(Basis().scaled(Vector3(1.55, 1.0, 1.45)), p), leaf])
		_tree_parts[kind] = parts
		return parts
	var sc := load("res://assets/trees/" + kind + ".glb") as PackedScene
	if sc:
		var bark := StandardMaterial3D.new()
		bark.albedo_texture = load("res://assets/trees/" + kind + "_bark.jpg")
		bark.roughness = 0.95
		var leaf := StandardMaterial3D.new()
		leaf.albedo_texture = load("res://assets/trees/" + kind + "_leaf.webp")
		leaf.albedo_color = Color(0.85, 0.89, 0.78)
		leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		leaf.alpha_scissor_threshold = 0.5
		leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaf.roughness = 0.8
		leaf.backlight_enabled = true
		leaf.backlight = Color(0.35, 0.4, 0.2)
		var holder := Node3D.new()
		var root := sc.instantiate() as Node3D
		holder.add_child(root)
		for mi in Car._meshes(root):
			var nm := (String(mi.name) + String(mi.get_parent().name)).to_lower()
			parts.append([(mi as MeshInstance3D).mesh, Car._rel_xform(mi, holder), leaf if nm.contains("leaf") else bark])
		holder.free()
	_tree_parts[kind] = parts
	return parts


func _leaf_mat_of(kind: String) -> Material:
	for part in _tree_kind(kind):
		if (part[2] as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return part[2]
	return null


static func _chunk(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor((pos.x - ORG) / PITCH)), int(floor((pos.z - ORG) / PITCH)))


func _tree(pos: Vector3, s: float, kind := "") -> void:
	if kind == "":
		kind = "poplar" if _rng.randf() < 0.5 else "linden"
	var base := 0.8 if kind == "poplar" else 0.82
	var chunk := _chunk(pos)
	var key := kind + "|" + str(chunk)
	if not _tree_xf.has(key):
		_tree_xf[key] = []
	(_tree_xf[key] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s * base), pos))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.25
	sh.height = 4.0
	cs.shape = sh
	cs.position = Vector3(0, 2, 0)
	body.add_child(cs)
	body.position = pos
	add_child(body)


func _flush_trees() -> void:
	for key in _tree_xf:
		var kind: String = String(key).get_slice("|", 0)
		var xfs: Array = _tree_xf[key]
		for part in _tree_kind(kind):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, (xfs[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = part[2]
			if part[2] == _leaf_mat_of(kind):
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = TREE_RANGE
			mmi.visibility_range_end_margin = 30.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
	_tree_xf.clear()


func _build_parks() -> void:
	var w := PITCH - 2.0 * RH
	for b in blocks:
		if b.type != "park" and b.type != "stadium":
			continue
		var lawn := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w - 8.0, 0.04, w - 8.0)
		lawn.mesh = bm
		lawn.material_override = _mats["grass"]
		lawn.position = Vector3(b.x0 + w / 2.0, SIDEWALK_H + 0.02, b.z0 + w / 2.0)
		add_child(lawn)
		if b.type == "park":
			for k in 22:
				var kinds := ["chinar", "linden", "poplar"]
				var kind: String = kinds[(k + b.bx * 3 + b.bz) % kinds.size()]
				var edge := 7.0 if k % 2 == 0 else 13.0
				var px := b.x0 + edge + _rng.randf() * (w - edge * 2.0)
				var pz := b.z0 + edge + _rng.randf() * (w - edge * 2.0)
				_tree(Vector3(px, SIDEWALK_H, pz), _rng.randf_range(0.95, 1.35), kind)



# ---------------------------------------------------------------- Uzbek city identity
## A tiled-dome mahalla pavilion and four small minarets in two central parks.
func _build_uzbek_landmarks() -> void:
	var dome_mat := StandardMaterial3D.new()
	dome_mat.albedo_color = Color("167b91")
	dome_mat.metallic = 0.12
	dome_mat.roughness = 0.32
	var tile_mat := StandardMaterial3D.new()
	tile_mat.albedo_color = Color("d9c6a1")
	tile_mat.roughness = 0.78
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("e4d5bb")
	wall_mat.roughness = 0.9
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color("27475a")
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("c69b4c")
	gold_mat.metallic = 0.55
	gold_mat.roughness = 0.3
	var chosen := [Vector2i(4, 7), Vector2i(7, 4)]
	for b in blocks:
		if b.type != "park" or not chosen.has(Vector2i(b.bx, b.bz)):
			continue
		var root := Node3D.new()
		root.position = Vector3(b.x0 + 36.0, SIDEWALK_H + 0.03, b.z0 + 36.0)
		add_child(root)
		var platform := MeshInstance3D.new()
		var slab := BoxMesh.new()
		slab.size = Vector3(23.0, 0.35, 17.0)
		platform.mesh = slab
		platform.material_override = tile_mat
		platform.position = Vector3(0, 0.18, 0)
		root.add_child(platform)
		var hall := MeshInstance3D.new()
		var body := BoxMesh.new()
		body.size = Vector3(17.0, 5.4, 11.0)
		hall.mesh = body
		hall.material_override = wall_mat
		hall.position = Vector3(0, 3.05, 0)
		root.add_child(hall)
		var portal := MeshInstance3D.new()
		var door := BoxMesh.new()
		door.size = Vector3(4.2, 3.7, 0.16)
		portal.mesh = door
		portal.material_override = dark_mat
		portal.position = Vector3(0, 2.25, 5.58)
		root.add_child(portal)
		for side in [-1.0, 1.0]:
			var pilaster := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.42, 4.2, 0.55)
			pilaster.mesh = pm
			pilaster.material_override = dome_mat
			pilaster.position = Vector3(side * 2.45, 2.4, 5.6)
			root.add_child(pilaster)
		var drum := MeshInstance3D.new()
		var drum_mesh := CylinderMesh.new()
		drum_mesh.top_radius = 3.2
		drum_mesh.bottom_radius = 3.5
		drum_mesh.height = 1.0
		drum.mesh = drum_mesh
		drum.material_override = dome_mat
		drum.position = Vector3(0, 6.25, 0)
		root.add_child(drum)
		var dome := MeshInstance3D.new()
		var dome_mesh := SphereMesh.new()
		dome_mesh.radius = 3.35
		dome_mesh.height = 5.0
		dome.mesh = dome_mesh
		dome.material_override = dome_mat
		dome.scale = Vector3(1.0, 0.82, 1.0)
		dome.position = Vector3(0, 8.55, 0)
		root.add_child(dome)
		var finial := MeshInstance3D.new()
		var fin := CylinderMesh.new()
		fin.top_radius = 0.0
		fin.bottom_radius = 0.16
		fin.height = 1.0
		finial.mesh = fin
		finial.material_override = gold_mat
		finial.position = Vector3(0, 11.25, 0)
		root.add_child(finial)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var shaft := MeshInstance3D.new()
				var sm := CylinderMesh.new()
				sm.top_radius = 0.28
				sm.bottom_radius = 0.42
				sm.height = 5.5
				shaft.mesh = sm
				shaft.material_override = wall_mat
				shaft.position = Vector3(sx * 7.7, 2.95, sz * 4.8)
				root.add_child(shaft)
				var cap := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.52
				cm.height = 1.4
				cap.mesh = cm
				cap.material_override = dome_mat
				cap.position = Vector3(sx * 7.7, 6.35, sz * 4.8)
				root.add_child(cap)
		for k in 18:
			var band := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.72, 0.16, 0.08)
			band.mesh = bm
			band.material_override = dome_mat
			var a := TAU * float(k) / 18.0
			band.position = Vector3(cos(a) * 8.65, 5.2, sin(a) * 5.7)
			band.rotation.y = -a
			root.add_child(band)
		var plaque := Label3D.new()
		plaque.text = "MAHALLA MARKAZI"
		plaque.font_size = 44
		plaque.pixel_size = 0.012
		plaque.modulate = Color("f4e4bd")
		plaque.position = Vector3(0, 4.8, 5.72)
		root.add_child(plaque)

## Street props are batched too: one MultiMesh per prop part and block, keeping the GLB's own materials.
var _prop_parts := {}   ## file -> Array of [Mesh, Transform3D]
var _prop_xf := {}      ## "file|chunk" -> Array of Transform3D
var _prop_body: StaticBody3D


func _prop_kind(file: String) -> Array:
	if _prop_parts.has(file):
		return _prop_parts[file]
	var parts: Array = []
	var sc := load("res://assets/props/" + file) as PackedScene
	if sc:
		var holder := Node3D.new()
		holder.add_child(sc.instantiate())
		for mi in Car._meshes(holder):
			parts.append([(mi as MeshInstance3D).mesh, Car._rel_xform(mi, holder)])
		holder.free()
	_prop_parts[file] = parts
	return parts


func _prop(file: String, pos: Vector3, yaw: float, solid_r := 0.0) -> void:
	var key := file + "|" + str(_chunk(pos))
	if not _prop_xf.has(key):
		_prop_xf[key] = []
	(_prop_xf[key] as Array).append(Transform3D(Basis(Vector3.UP, yaw), pos))
	if solid_r > 0.0:
		if _prop_body == null:
			_prop_body = StaticBody3D.new()
			add_child(_prop_body)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = solid_r
		sh.height = 1.2
		cs.shape = sh
		cs.position = pos + Vector3(0, 0.6, 0)
		_prop_body.add_child(cs)


func _flush_props() -> void:
	for key in _prop_xf:
		var xfs: Array = _prop_xf[key]
		for part in _prop_kind(String(key).get_slice("|", 0)):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, (xfs[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = PROP_RANGE
			mmi.visibility_range_end_margin = 15.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
	_prop_xf.clear()


func _part(am: ArrayMesh, prim: PrimitiveMesh, off: Vector3, mat: Material) -> void:
	var arr := prim.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] += off
	arr[Mesh.ARRAY_VERTEX] = v
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(am.get_surface_count() - 1, mat)


func _lamp_mesh() -> Mesh:
	return StreetKit.street_light_mesh(_mats["lamp"])


var _shelters: Array = []     ## [Transform3D, ad index]
var bus_stops: Array = []     ## Transform3D of every shelter (+Z faces the road)
var _drains: Array = []       ## Transform3D of kerb drain grates


func _chunked_mm(mesh: Mesh, xfs: Array, range_end: float) -> void:
	var by_chunk := {}
	for xf in xfs:
		var k := _chunk((xf as Transform3D).origin)
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(xf)
	for k in by_chunk:
		var list: Array = by_chunk[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = range_end
		mmi.visibility_range_end_margin = 15.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _flush_street_kit() -> void:
	var ads := ["ad_muzbek", "ad_nonvoy", "ad_tezkor"]
	for ai in ads.size():
		var list: Array = []
		for sh in _shelters:
			if sh[1] == ai:
				list.append(sh[0])
		if list.is_empty():
			continue
		var tex := load("res://assets/decals/%s.webp" % ads[ai]) as Texture2D
		_chunked_mm(StreetKit.shelter_mesh(StreetKit.ad_material(tex)), list, 120.0 if light else 200.0)
	_chunked_mm(StreetKit.drain_mesh(), _drains, PROP_RANGE)
	_shelters.clear()
	_drains.clear()


func _build_street_dressing() -> void:
	var w := PITCH - 2.0 * RH
	var lamps: Array = []
	var lamp_body := StaticBody3D.new()
	add_child(lamp_body)
	for b in blocks:
		var x0: float = b.x0
		var z0: float = b.z0
		var x1: float = x0 + w
		var z1: float = z0 + w
		# each side: [start, direction along the kerb, outward normal]
		var sides := [
			[Vector3(x0, 0, z0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
			[Vector3(x1, 0, z0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
			[Vector3(x1, 0, z1), Vector3(-1, 0, 0), Vector3(0, 0, 1)],
			[Vector3(x0, 0, z1), Vector3(0, 0, -1), Vector3(-1, 0, 0)],
		]
		for sd in sides:
			var o: Vector3 = sd[0]
			var dir: Vector3 = sd[1]
			var nrm: Vector3 = sd[2]
			var yaw := atan2(-nrm.x, -nrm.z)
			# street lamps every 24 m, 0.6 m in from the kerb, arm reaching over the road
			for t in [12.0, 36.0, 60.0]:
				var p: Vector3 = o + dir * t - nrm * 0.6 + Vector3(0, SIDEWALK_H, 0)
				lamps.append(Transform3D(Basis(Vector3.UP, yaw + PI), p))
				lamp_heads.append(Transform3D(Basis(Vector3.UP, yaw + PI), p) * Vector3(0, 8.45, 2.55))
				var cs := CollisionShape3D.new()
				var sh := CylinderShape3D.new()
				sh.radius = 0.15
				sh.height = 7.0
				cs.shape = sh
				cs.position = p + Vector3(0, 3.5, 0)
				lamp_body.add_child(cs)
			if b.type == "park" or b.type == "stadium":
				continue
			# Mixed Uzbek street canopy: chinor, linden and poplar, staggered between lamp posts.
			var tree_roll := (b.bx * 11 + b.bz * 7 + int(o.x + o.z)) % 3
			var tree_kind: String = ["chinar", "linden", "poplar"][tree_roll]
			for t in [24.0, 54.0]:
				if t == 54.0 and (b.bx + b.bz) % 3 == 0:
					continue
				var tree_scale := _rng.randf_range(0.9, 1.2) if tree_kind != "chinar" else _rng.randf_range(0.85, 1.08)
				_tree(o + dir * t - nrm * 1.45 + Vector3(0, SIDEWALK_H, 0), tree_scale, tree_kind)
			# manhole covers and drain grates on the road beside this kerb
			if _rng.randf() < 0.6:
				_prop("water_manhole_cover.glb", o + dir * (14.0 + _rng.randf() * 44.0) + nrm * (2.0 + _rng.randf() * 4.5) + Vector3(0, 0.012, 0), _rng.randf() * TAU)
			for t in [20.0, 52.0]:
				_drains.append(Transform3D(Basis(Vector3.UP, yaw), o + dir * t + nrm * 0.32 + Vector3(0, 0.006, 0)))
			# a bus stop on some sides of the busier blocks
			var stop_here: bool = b.type != "out" and _rng.randf() < 0.28
			if stop_here:
				var sp: Vector3 = o + dir * 47.0 - nrm * 2.4 + Vector3(0, SIDEWALK_H, 0)
				_shelters.append([Transform3D(Basis.looking_at(-nrm, Vector3.UP), sp), _rng.randi() % 3])
				bus_stops.append(Transform3D(Basis.looking_at(-nrm, Vector3.UP), sp))
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				sh.size = Vector3(4.6, 2.6, 0.3)
				cs.shape = sh
				cs.transform = Transform3D(Basis.looking_at(-nrm, Vector3.UP), sp - nrm * 0.0 + Vector3(0, 1.3, 0)).translated_local(Vector3(0, 0, -0.74))
				lamp_body.add_child(cs)
				continue
			# hydrants, bins and benches
			var r := _rng.randf()
			if r < 0.35:
				_prop("fire_hydrant.glb", o + dir * (16.0 + _rng.randf() * 40.0) - nrm * 0.7 + Vector3(0, SIDEWALK_H, 0), yaw, 0.2)
			elif r < 0.7:
				var bp: Vector3 = o + dir * (18.0 + _rng.randf() * 36.0) - nrm * 0.8 + Vector3(0, SIDEWALK_H, 0)
				_prop("metal_trash_can.glb", bp, yaw, 0.3)
				# bags and boxes waiting for the bin men
				for k in _rng.randi_range(1, 3):
					_prop("trashbag.glb", bp + dir * (0.6 + k * 0.45) - nrm * _rng.randf() * 0.4, _rng.randf() * TAU)
				if _rng.randf() < 0.5:
					_prop("cardboard_box_01.glb", bp - dir * (0.8 + _rng.randf() * 0.3) - nrm * 0.2, _rng.randf() * TAU)
			else:
				_prop("painted_wooden_bench.glb", o + dir * (28.0 + _rng.randf() * 16.0) - nrm * 2.2 + Vector3(0, SIDEWALK_H, 0), yaw + PI)
			# parking spots along the kerb on the road side
			for t in [8.0, 30.0, 52.0]:
				if _rng.randf() < 0.45:
					var pp: Vector3 = o + dir * (t + _rng.randf() * 6.0) + nrm * 2.2
					parking_spots.append([pp, atan2(dir.x, dir.z) + (PI if _rng.randf() < 0.0 else 0.0)])
	# utility cabinets by the signal poles on some corners
	for i in NB + 1:
		for j in NB + 1:
			if (i * 7 + j * 3) % 4 == 0:
				var c := Vector3(gl(i), SIDEWALK_H, gl(j))
				_prop("utility_box_01.glb" if (i + j) % 2 == 0 else "utility_box_02.glb", c + Vector3(RH + 2.6, 0, -RH - 0.9), PI * 0.5, 0.4)
	_flush_street_kit()
	# one MultiMesh per block so only the nearby lamps are drawn
	var lamp_mesh := _lamp_mesh()
	var by_chunk := {}
	for xf in lamps:
		var k := _chunk((xf as Transform3D).origin)
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(xf)
	for k in by_chunk:
		var list: Array = by_chunk[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = lamp_mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 220.0 if light else 400.0
		mmi.visibility_range_end_margin = 20.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## night factor 0..1 lights the lamp heads
func set_night(k: float) -> void:
	(_mats["lamp"] as StandardMaterial3D).emission_energy_multiplier = k * 6.0
	if _gen:
		_gen.set_night(k)
