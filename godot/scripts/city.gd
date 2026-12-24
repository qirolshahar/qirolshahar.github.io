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
const Batch = preload("res://scripts/geometry_batches.gd")
const TREE_CELL := 30.0
const SMALL_PROP_CELL := 30.0
const LAMP_CELL := 45.0
## light = the OpenGL renderer for PCs without a graphics card: shorter draw distances
var light := false
var TREE_RANGE := 260.0
var BUILDING_RANGE := 1450.0   ## the city-wide building meshes: far enough to see the skyline from the hills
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
	Vector4i(4, 5, 1, 1): "clothes", Vector4i(4, 6, 0, 0): "commercial",
	Vector4i(3, 8, 0, 0): "gas", Vector4i(8, 3, 1, 1): "gas", Vector4i(8, 8, 1, 0): "gas",
	Vector4i(6, 5, 0, 1): "dealer", Vector4i(6, 6, 0, 0): "cafe", Vector4i(5, 5, 1, 1): "restaurant",
	Vector4i(6, 7, 0, 0): "home", Vector4i(6, 7, 1, 0): "podyezd",
}

var blocks: Array = []          ## {bx, bz, x0, z0, type}
var parking_spots: Array = []   ## [Vector3 position, float yaw]
var deliveries: Array = []      ## [Vector3 position, Vector3 along the kerb] of the crates waiting outside shops
var spawn_point := Vector3.ZERO
var lamp_heads := PackedVector3Array()   ## where each street lamp's light is, for the night lights near the player
var relief: Relief
var landmarks: Array = []       ## centres of the madrasas and mosques, for the minimap
var landmark_fronts: Array = [] ## the way each one faces
var repair_spots: Array = []  ## Vector3 on the road in front of each petrol station: the car workshop marker
var dealer_lot: Array = []     ## [x0, z0, x1, z1, front (+1 / -1 along z)] of the car dealer's open lot
var special_places: Array = []  ## [kind, x0, z0, x1, z1, front (+1 / -1 along z)] for buildings you can enter
var _templates := {}            ## file -> {aabb, big, small}
var _bld_xf := {}               ## "file|chunk" -> Array of Transform3D
var _plinths: Array = []
var _large_building_batches: Array[GeometryInstance3D] = []
var _small_building_batches: Array[GeometryInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _deco_rng := RandomNumberGenerator.new()   ## its own dice for grass clumps and cafes, so the city's layout stays as it was
var _kit_rng := RandomNumberGenerator.new()    ## and its own for the crates outside shops (v65), for the same reason
var _v68_rng := RandomNumberGenerator.new()    ## and for the street things of v68 (coffee carts, chairs, picnic tables)
var street_spots: Array = []    ## [position, along the kerb, kind] of the v68 street things, for tests and pictures
var _mats := {}


static func gl(i: int) -> float:
	return ORG + i * PITCH


# ---------------------------------------------------------------- the lie of the land
## The city's ground rises and falls: its height is HF along x plus HG along z, each straight between one street and the
## next. So every block and every stretch of street between two crossings is a flat, tilted plane, the streets bend
## only in the middle of the crossings, and the land outside blends into whatever height the edge has.
## street heights at each street line, across x and across z: hills around a level downtown (blocks 5 and 6 across x,
## 4 to 6 across z), where the bank, the shop and the big public buildings stand
const HF := [0.0, 3.0, 7.5, 12.0, 10.5, 6.0, 6.0, 6.0, 3.0, 7.5, 11.0, 5.0, 0.0]
const HG := [0.0, 4.5, 9.0, 10.0, 4.5, 4.5, 4.5, 4.5, 7.5, 10.5, 12.0, 6.0, 0.0]
const LAND_EDGE := END + RH + 3.0


static func _knot(k: Array, v: float) -> float:
	var t := clampf((v - ORG) / PITCH, 0.0, float(NB))
	var i := mini(int(t), NB - 1)
	return lerpf(k[i], k[i + 1], t - i)


static func _knot_slope(k: Array, v: float) -> float:
	var t := (v - ORG) / PITCH
	if t < 0.0 or t > float(NB):
		return 0.0
	var i := mini(int(t), NB - 1)
	return (float(k[i + 1]) - float(k[i])) / PITCH


## the street level (road surface) at a point of the city
static func hy(x: float, z: float) -> float:
	return _knot(HF, x) + _knot(HG, z)


## the ground's rise per metre along x and along z at a point
static func slope_at(x: float, z: float) -> Vector2:
	return Vector2(_knot_slope(HF, x), _knot_slope(HG, z))


## a shear that lays anything flat onto the tilted ground at a point (its verticals stay vertical)
static func ground_basis(x: float, z: float) -> Basis:
	var s := slope_at(x, z)
	return Basis(Vector3(1, s.x, 0), Vector3(0, 1, 0), Vector3(0, s.y, 1))


## a flat thing (a painted line, a slab, a strip of grass) laid on the ground: tilted and lifted
static func on_ground(xf: Transform3D) -> Transform3D:
	var o := xf.origin
	return Transform3D(ground_basis(o.x, o.z) * xf.basis, o + Vector3(0, hy(o.x, o.z), 0))


## how far up the ground is under a point inside the city (nothing outside it, where the land has its own heights)
static func rise(p: Vector3) -> float:
	if p.x > MountainRoad.EDGE:
		return MountainRoad.ground(p) - ROAD_Y      # the film's mountain road, a place of its own far to the east
	if maxf(absf(p.x), absf(p.z)) > LAND_EDGE:
		return 0.0
	return hy(p.x, p.z)


## a point lifted onto the ground
static func lift(p: Vector3) -> Vector3:
	return p + Vector3(0, rise(p), 0)


## a standing thing (a lamp, a tree) lifted onto the ground, still upright
static func lift_xf(xf: Transform3D) -> Transform3D:
	return Transform3D(xf.basis, lift(xf.origin))


## the lowest and highest street level under a rectangle (each lot lies in one block, so its corners say it all)
static func level_range(x0: float, z0: float, x1: float, z1: float) -> Vector2:
	var a := hy(x0, z0)
	var b := hy(x1, z0)
	var c := hy(x0, z1)
	var d := hy(x1, z1)
	return Vector2(minf(minf(a, b), minf(c, d)), maxf(maxf(a, b), maxf(c, d)))


## the ground a walker stands on: the pavement on the blocks, the road between them
static func on_pavement(x: float, z: float) -> bool:
	var fx := fposmod(x - ORG, PITCH)
	var fz := fposmod(z - ORG, PITCH)
	return fx > RH and fx < PITCH - RH and fz > RH and fz < PITCH - RH and absf(x) < END and absf(z) < END


static func walk_y(x: float, z: float) -> float:
	return hy(x, z) + (SIDEWALK_H if on_pavement(x, z) else ROAD_Y)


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
		SHRUB_RANGE = 35.0
		BUILDING_RANGE = 940.0
		PROP_RANGE = 60.0
	_rng.seed = 4242
	_deco_rng.seed = 777
	_kit_rng.seed = 6565
	_v68_rng.seed = 6868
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
	_build_street_dressing()
	relief = Relief.new()
	relief.light = light
	add_child(relief)
	relief.build(self)
	lamp_heads.append_array(relief.lamp_heads)
	_flush_trees()
	_flush_bushes()
	_flush_props()
	spawn_point = lift(Vector3(gl(6) + RH + 2.0, SIDEWALK_H, gl(6) + 30.0))


# ---------------------------------------------------------------- materials
func _tex(name: String) -> Texture2D:
	return load("res://assets/tex/" + name) as Texture2D


func _make_materials() -> void:
	for key in ["asphalt","pave"]:
		var surface:=ShaderMaterial.new()
		surface.shader=preload("res://shaders/street_surface.gdshader")
		surface.set_shader_parameter("stone",_tex("ph_%s_c.jpg"%key))
		surface.set_shader_parameter("relief",_tex("ph_%s_n.jpg"%key))
		surface.set_shader_parameter("detail_normal",_tex("asphalt_n.jpg"))
		surface.set_shader_parameter("grain",_tex("track_grain.png"))
		surface.set_shader_parameter("paved",key=="pave")
		surface.set_shader_parameter("pitch_m",PITCH)
		surface.set_shader_parameter("half_road",RH)
		_mats[key]=surface

	# Photographed lawn surface, roughness and real micro-relief. The grass itself uses scanned 3D geometry nearby.
	var grass := StandardMaterial3D.new()
	grass.albedo_texture = _tex("landscape_grass_c.jpg")
	grass.albedo_color = Color(0.46, 0.49, 0.31)
	grass.metallic_specular = 0.03
	grass.roughness = 0.98
	grass.roughness_texture = _tex("landscape_grass_r.jpg")
	grass.normal_enabled = true
	grass.normal_texture = _tex("landscape_grass_n.jpg")
	grass.normal_scale = 0.42
	grass.uv1_triplanar = true
	grass.uv1_world_triplanar = true
	grass.uv1_scale = Vector3.ONE / 1.8
	grass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats["grass"] = grass

	var curb := StandardMaterial3D.new()
	curb.albedo_color = Color(0.86, 0.86, 0.83)
	curb.roughness = 0.84
	curb.albedo_texture = _tex("pave_c.jpg")
	curb.normal_enabled = true
	curb.normal_texture = _tex("pave_n.jpg")
	curb.normal_scale = 0.32
	curb.uv1_triplanar = true
	curb.uv1_world_triplanar = true
	curb.uv1_scale = Vector3.ONE / 1.6
	curb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats["curb"] = curb

	for line in [["paint", Color(0.92, 0.92, 0.88)], ["yellow", Color(0.90, 0.69, 0.20)]]:
		var stripe := ShaderMaterial.new()
		stripe.shader = load("res://shaders/road_paint.gdshader")
		stripe.set_shader_parameter("paint", line[1])
		stripe.set_shader_parameter("stone", _tex("ph_asphalt_c.jpg"))
		stripe.set_shader_parameter("relief", _tex("ph_asphalt_n.jpg"))
		_mats[line[0]] = stripe

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.22, 0.23, 0.25)
	metal.metallic = 0.6
	metal.roughness = 0.45
	# Surface wear stays fixed in metres across road markings and street furniture.
	metal.uv1_triplanar = true
	metal.uv1_world_triplanar = true
	metal.uv1_scale = Vector3.ONE / 2.7
	var wear := _tex("track_grain.png")
	for material in [metal]:
		material.roughness_texture = wear
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		material.roughness = 0.78 if material == metal else 1.0
	_mats["metal"] = metal
	var lamp := ShaderMaterial.new()
	lamp.shader = preload("res://shaders/street_lamp.gdshader")
	_mats["lamp"] = lamp

	var bush := ShaderMaterial.new()
	bush.shader = load("res://shaders/bush.gdshader")
	bush.set_shader_parameter("leaves", load("res://textures/plants/hedge_c.jpg"))
	bush.set_shader_parameter("leaves_n", load("res://textures/plants/hedge_n.jpg"))
	_mats["bush"] = bush
	var bush_fl := ShaderMaterial.new()
	bush_fl.shader = bush.shader
	bush_fl.set_shader_parameter("leaves", load("res://textures/plants/hedge_c.jpg"))
	bush_fl.set_shader_parameter("leaves_n", load("res://textures/plants/hedge_n.jpg"))
	bush_fl.set_shader_parameter("flowers", 1.0)
	_mats["bush_fl"] = bush_fl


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
	# the city's own ground reaches just past its last road; the hills, canal and ring road beyond are Relief's.
	# It is cut along every street's middle and both kerbs, where the slope may change, so each cell is one flat plane.
	var cuts := PackedFloat32Array([ORG - RH - 3.0])
	for i in NB + 1:
		cuts.append_array([gl(i) - RH, gl(i), gl(i) + RH])
	cuts.append(END + RH + 3.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for a in cuts.size() - 1:
		for b in cuts.size() - 1:
			var x0 := cuts[a]
			var x1 := cuts[a + 1]
			var z0 := cuts[b]
			var z1 := cuts[b + 1]
			var p00 := Vector3(x0, hy(x0, z0), z0)
			var p10 := Vector3(x1, hy(x1, z0), z0)
			var p01 := Vector3(x0, hy(x0, z1), z1)
			var p11 := Vector3(x1, hy(x1, z1), z1)
			var sl := slope_at((x0 + x1) * 0.5, (z0 + z1) * 0.5)
			var n := Vector3(-sl.x, 1.0, -sl.y).normalized()
			for v in [p00, p10, p11, p00, p11, p01]:
				st.set_normal(n)
				st.add_vertex(v)
				faces.append(v)
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	ground.material_override = _mats["asphalt"]
	add_child(ground)
	var gbody := StaticBody3D.new()
	var gcs := CollisionShape3D.new()
	var gsh := ConcavePolygonShape3D.new()
	gsh.set_faces(faces)
	gcs.shape = gsh
	gbody.add_child(gcs)
	add_child(gbody)

	# one raised slab per block, tilted with its block. The collision is a low frustum so feet and wheels roll up the
	# curb instead of hitting a wall.
	var w := PITCH - 2.0 * RH
	var slab := BoxMesh.new()
	slab.size = Vector3(w, SIDEWALK_H, w)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = slab
	mm.instance_count = blocks.size()
	var h := w / 2.0
	var top := h - 0.35
	var body := StaticBody3D.new()
	add_child(body)
	for i in blocks.size():
		var b: Dictionary = blocks[i]
		var c: Vector3 = Vector3(b.x0 + w / 2.0, SIDEWALK_H / 2.0, b.z0 + w / 2.0)
		mm.set_instance_transform(i, on_ground(Transform3D(Basis(), c)))
		var pts := PackedVector3Array()
		for q in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]:
			pts.append(Vector3(q.x, hy(c.x + q.x, c.z + q.y) - 0.05, q.y))
		for q in [Vector2(-top, -top), Vector2(top, -top), Vector2(top, top), Vector2(-top, top)]:
			pts.append(Vector3(q.x, hy(c.x + q.x, c.z + q.y) + SIDEWALK_H, q.y))
		var curb_shape := ConvexPolygonShape3D.new()
		curb_shape.points = pts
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
	var yel: Array = []
	var edges: Array = []
	var stripes: Array = []
	var stops: Array = []
	var y := 0.012
	for i in NB + 1:
		var c := gl(i)
		var avenue := AVENUES.has(i)
		for j in NB:
			var a := gl(j) + RH + 5.0
			var e := gl(j + 1) - RH - 5.0
			var L := e - a
			var m := (a + e) * 0.5
			# the middle: two solid yellow lines, or on the boulevards a yellow line along each side of the planted strip
			for off in ([-1.15, 1.15] if avenue else [-0.14, 0.14]):
				yel.append(Transform3D(Basis().scaled(Vector3(0.12, 1, L)), Vector3(c + off, y, m)))
				yel.append(Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(0.12, 1, L)), Vector3(m, y, c + off)))
			# solid white lines along both kerbs
			for off in [-(RH - 0.55), RH - 0.55]:
				edges.append(Transform3D(Basis().scaled(Vector3(0.14, 1, L)), Vector3(c + off, y, m)))
				edges.append(Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(0.14, 1, L)), Vector3(m, y, c + off)))
		# zebra crossings across the whole road on all four arms of every crossing, plus stop lines
		for j in NB + 1:
			var x := gl(i)
			var z := gl(j)
			for s in [-1.0, 1.0]:
				for k in range(-6, 7):
					var off: float = k * 1.3
					stripes.append(Transform3D(Basis(), Vector3(x + off, y, z + s * (RH + 2.2))))
					stripes.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x + s * (RH + 2.2), y, z + off)))
				stops.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(x - s * RH / 2.0, y, z + s * (RH + 4.4))))
				stops.append(Transform3D(Basis(), Vector3(x + s * (RH + 4.4), y, z + s * RH / 2.0)))
	_quad_mm(_mats["yellow"], yel.map(on_ground), Vector2(1, 1))
	_quad_mm(_mats["paint"], edges.map(on_ground), Vector2(1, 1))
	_quad_mm(_mats["paint"], stripes.map(on_ground), Vector2(0.65, 3.6))
	_quad_mm(_mats["paint"], stops.map(on_ground), Vector2(RH - 0.4, 0.45))
	_build_medians()


## The boulevards' middle strips: a low kerb with grass on top, trees and clipped shrubs, broken at each crossing.
func _build_medians() -> void:
	var kerbs: Array = []
	var tops: Array = []
	for i in AVENUES:
		var c := gl(i)
		for j in NB:
			var a := gl(j) + RH + 6.0
			var e := gl(j + 1) - RH - 6.0
			var L := e - a
			var m := (a + e) * 0.5
			for ax in 2:
				var rot := Basis() if ax == 0 else Basis(Vector3.UP, PI / 2.0)
				var at := Vector3(c, 0, m) if ax == 0 else Vector3(m, 0, c)
				kerbs.append(on_ground(Transform3D(rot * Basis.from_scale(Vector3(1.9, 0.16, L)), at + Vector3(0, 0.08, 0))))
				tops.append(on_ground(Transform3D(rot * Basis.from_scale(Vector3(1.6, 1, L - 0.3)), at + Vector3(0, 0.165, 0))))
				var along := Vector3(0, 0, 1) if ax == 0 else Vector3(1, 0, 0)
				var t := 4.0
				while t < L - 3.0:
					var p := at + along * (t - L * 0.5) + Vector3(0, 0.16, 0)
					if int(t) % 12 == 4:
						_tree(p, 0.8 + _rng.randf() * 0.2, "linden" if (i + j) % 2 == 0 else "poplar")
					else:
						_bush(p + along * (_rng.randf() - 0.5), Vector3(1.5 + _rng.randf() * 0.6, 0.7 + _rng.randf() * 0.4, 1.3), _rng.randf() < 0.25)
					t += 4.0
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = kerbs.size()
	for k in kerbs.size():
		mm.set_instance_transform(k, kerbs[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mats["curb"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_quad_mm(_mats["grass"], tops, Vector2(1, 1))
	for tp in tops:
		_scatter_tufts(tp, 2.2)


static var _bush_mesh_cache: Mesh

## a lumpy shrub: a few squashed spheres, their surfaces pushed in and out a little, baked into one mesh of unit size
static var _bush_lo_cache: Mesh

static func _bush_mesh(lo := false) -> Mesh:
	if lo and _bush_lo_cache:
		return _bush_lo_cache
	if not lo and _bush_mesh_cache:
		return _bush_mesh_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lumps := [[Vector3(0, 0.42, 0), 0.5], [Vector3(0.28, 0.36, 0.1), 0.36], [Vector3(-0.26, 0.34, -0.08), 0.36],
		[Vector3(0.05, 0.6, -0.05), 0.32], [Vector3(-0.08, 0.3, 0.26), 0.3]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for l in lumps:
		var sm := SphereMesh.new()
		sm.radius = l[1]
		sm.height = l[1] * 1.6
		sm.radial_segments = 6 if lo else 12
		sm.rings = 3 if lo else 6
		var arr := sm.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for k in v.size():
			var d := 1.0 + (sin(v[k].x * 17.0 + v[k].z * 11.0) * 0.5 + 0.5) * 0.12
			v[k] = (l[0] as Vector3) + v[k] * d
			v[k].y = maxf(v[k].y, 0.0)
		for k in idx:
			st.set_normal(n[k])
			st.add_vertex(v[k])
	if lo:
		_bush_lo_cache = st.commit()
		return _bush_lo_cache
	_bush_mesh_cache = st.commit()
	return _bush_mesh_cache


func _bush(pos: Vector3, size: Vector3, flowering := false, rng: RandomNumberGenerator = null) -> void:
	# small shrubs (in planters) cast no shadow: one more shadow draw each for a shadow nobody sees
	pos = lift(pos)
	var key := ("bush_fl" if flowering else "bush") + "|" + str(Batch.cell(pos, SMALL_PROP_CELL)) + ("|ns" if size.y < 0.6 else "")
	if not _bush_xf.has(key):
		_bush_xf[key] = []
	var xf := Transform3D(Basis(Vector3.UP, (rng if rng else _rng).randf() * TAU).scaled(size), pos)
	if clear_at(pos):
		return
	(_bush_xf[key] as Array).append(xf)
	var cell := Batch.cell(pos, SMALL_PROP_CELL)
	if not _shell_xf.has(cell):
		_shell_xf[cell] = []
	(_shell_xf[cell] as Array).append(xf)


## Near the camera each shrub also gets a shell of leafy twig cards (the poplar's photographed leaf spray), so it
## reads as foliage rather than a smooth mound; further away the mound alone is drawn.
var SHRUB_RANGE := 50.0
const LAMP_NEAR := 110.0   ## street lights past this are drawn as a plain ~40-triangle copy
const BUSH_NEAR := 45.0    ## shrubs past this are drawn as a coarser mound (about a quarter of the triangles)
var _shell_xf := {}        ## 30 m cell -> Array of Transform3D (the shrub's own transform)
var _tufts: Array = []     ## grass tuft transforms (custom data picks the clump)
static var _shell_mesh_cache: Mesh

static func _shell_mesh() -> Mesh:
	if _shell_mesh_cache:
		return _shell_mesh_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	# the same lumps as the mound
	var lumps := [[Vector3(0, 0.42, 0), 0.5], [Vector3(0.28, 0.36, 0.1), 0.36], [Vector3(-0.26, 0.34, -0.08), 0.36],
		[Vector3(0.05, 0.6, -0.05), 0.32], [Vector3(-0.08, 0.3, 0.26), 0.3]]
	for k in 62:
		var l: Array = lumps[k % lumps.size()]
		# a point on the lump's upper surface
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.15, 1), rng.randf_range(-1, 1)).normalized()
		var r: float = l[1]
		var c: Vector3 = (l[0] as Vector3) + Vector3(d.x * r, d.y * r * 0.8, d.z * r) * 0.92
		if c.y < 0.05:
			c.y = 0.05 + rng.randf() * 0.08
		# the card leans out from the surface, twig pointing up and outwards
		var up := (d + Vector3(0, 0.9, 0)).normalized()
		var side := up.cross(d).normalized()
		if side.length() < 0.1:
			side = Vector3(1, 0, 0)
		side = side.rotated(up, rng.randf_range(-0.6, 0.6))
		var sz := rng.randf_range(0.22, 0.32)
		var n := side.cross(up).normalized()
		if n.dot(d) < 0.0:
			n = -n
		var p0 := c - side * sz * 0.5 - up * sz * 0.35
		var p1 := c + side * sz * 0.5 - up * sz * 0.35
		var p2 := c + side * sz * 0.5 + up * sz * 0.65
		var p3 := c - side * sz * 0.5 + up * sz * 0.65
		# leaf normals point away from the shrub's middle so the shell is lit like one rounded crown
		var nn := (n * 0.4 + d).normalized()
		var verts := [p0, p1, p2, p3]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		if rng.randf() < 0.5:
			uvs = [Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)]
		for t in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nn)
			st.set_uv(uvs[t])
			st.add_vertex(verts[t])
	_shell_mesh_cache = st.commit()
	return _shell_mesh_cache


func _flush_shells() -> void:
	var mesh := _shell_mesh()
	var original := _leaf_mat_of("poplar") as StandardMaterial3D
	if not original: return
	var mat := original.duplicate() as StandardMaterial3D
	mat.albedo_color *= Color(0.68,0.72,0.55)
	mat.metallic_specular = 0.0
	mat.roughness = 0.98
	for cell in _shell_xf:
		var xfs: Array = _shell_xf[cell]
		var mmi := Batch.make_batch(mesh, xfs, Batch.world_bounds(mesh.get_aabb(), xfs))
		mmi.material_override = mat
		mmi.visibility_range_end = SHRUB_RANGE + 22.0
		mmi.visibility_range_fade_mode = Batch.fade_mode(light)
		mmi.visibility_range_end_margin = 4.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_shell_xf.clear()


## Grass clumps (cards cut from Poly Haven "Grass Medium 01") scattered on the lawn strips, only near the camera.
func _scatter_tufts(strip: Transform3D, per_m2: float) -> void:
	var w := strip.basis.x.length()
	var l := strip.basis.z.length()
	var n := int(w * l * per_m2 * (1.30 if light else 2.1))
	for k in n:
		var p := strip.origin + strip.basis.x * (_deco_rng.randf() - 0.5) * 0.92 + strip.basis.z * (_deco_rng.randf() - 0.5) * 0.98
		var s := 0.78 + _deco_rng.randf() * 0.44
		_tufts.append([Transform3D(Basis(Vector3.UP, _deco_rng.randf() * TAU).scaled(Vector3(s,s,s)), p + Vector3(0, -0.005, 0)),
			_deco_rng.randi() % 4])


func _flush_tufts() -> void:
	if _tufts.is_empty():
		return
	# Real CC0 Bermuda blade geometry, a small native-size tuft with its original albedo, normal and roughness.
	var scene := load("res://assets/trees/real_bermuda.glb") as PackedScene
	if not scene:
		return
	var holder := scene.instantiate() as Node3D
	var meshes := Car._meshes(holder)
	if meshes.is_empty():
		holder.free()
		return
	var mesh: Mesh = _leaf_mesh_with_lods((meshes[0] as MeshInstance3D).mesh, "res://landscape_grass_lods.dat")
	for i in mesh.get_surface_count():
		var src := mesh.surface_get_material(i) as StandardMaterial3D
		if src:
			mesh.surface_set_material(i, _actual_leaf_material(src, true))
	holder.free()
	var by_chunk := {}
	for e in _tufts:
		var pos := (e[0] as Transform3D).origin
		# The previous 90 m chunk centre could cull grass at the player's feet.
		var k := Vector2i(floori(pos.x / 20.0), floori(pos.z / 20.0))
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(e)
	for k in by_chunk:
		var list: Array = by_chunk[k]
		var xfs: Array = list.map(func(e): return e[0])
		var bounds := Batch.world_bounds(mesh.get_aabb(), xfs)
		var mmi := Batch.make_batch(mesh, xfs, bounds)
		mmi.visibility_range_end = 32.0 if light else 58.0
		mmi.visibility_range_end_margin = 6.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED if light else GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.extra_cull_margin = 0.04 # the original centimetre-scale blade sway
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_landscape_grass_batches.append(mmi)
	_tufts.clear()


func _flush_bushes() -> void:
	_flush_shells()
	for v in _verges:
		_scatter_tufts(v, 2.2)
	_flush_tufts()
	var mesh := _bush_mesh()
	var lo_mesh: Mesh = null if OS.get_environment("LOD_OLD") in ["1", "bush"] else _bush_mesh(true)
	for key in _bush_xf:
		var xfs: Array = _bush_xf[key]
		if xfs.is_empty(): continue
		var local_box := mesh.get_aabb().merge(lo_mesh.get_aabb()) if lo_mesh else mesh.get_aabb()
		var bounds := Batch.world_bounds(local_box, xfs)
		var mmi := Batch.make_batch(mesh, xfs, bounds)
		mmi.material_override = _mats[String(key).get_slice("|", 0)]
		mmi.visibility_range_end = TREE_RANGE * 0.7
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = Batch.fade_mode(light)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not light and not String(key).ends_with("|ns") \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		var lmmi: MultiMeshInstance3D
		if lo_mesh != null:
			# both ranges are measured from the exact same batch centre in either renderer
			mmi.visibility_range_end = BUSH_NEAR
			mmi.visibility_range_end_margin = 8.0
			lmmi = Batch.make_batch(lo_mesh, xfs, bounds)
			lmmi.material_override = mmi.material_override
			lmmi.visibility_range_begin = BUSH_NEAR
			lmmi.visibility_range_begin_margin = 8.0
			lmmi.visibility_range_end = TREE_RANGE * 0.7
			lmmi.visibility_range_end_margin = 20.0
			lmmi.visibility_range_fade_mode = Batch.fade_mode(light)
			lmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(lmmi)
		_bush_pairs.append([mmi, lmmi])

	_bush_xf.clear()
	if not _verges.is_empty():
		_quad_mm(_mats["grass"], _verges, Vector2(1, 1))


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
		m.set_shader_parameter("skyline",load("res://textures/env/city_refl.jpg"))
		m.set_shader_parameter("wall_detail",load("res://assets/tex/track_grain.png"))
		m.set_shader_parameter("rooms",load("res://assets/tex/gl1_c.jpg"))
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
	# on a slope the model stands on the high side of its ground, on a stone plinth down to the low side
	var lv := level_range(x0, z0, x1, z1)
	var at := Transform3D(Basis(Vector3.UP, rot), Vector3(cx, SIDEWALK_H + lv.y, cz))
	if lv.y - lv.x > 0.05:
		var ps := Vector3(box.size.x * s + 0.3, lv.y - lv.x + 0.5, box.size.z * s + 0.3)
		_plinths.append(Transform3D(at.basis * Basis.from_scale(ps), at.origin - Vector3(0, ps.y * 0.5 - 0.2, 0)))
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
	if lv.y - lv.x > 0.05:
		var pcs := CollisionShape3D.new()
		var psh := BoxShape3D.new()
		psh.size = Vector3(box.size.x * s, lv.y - lv.x + 0.5, box.size.z * s)
		pcs.shape = psh
		pcs.position = Vector3(0, -psh.size.y * 0.5 + 0.2, 0)
		body.add_child(pcs)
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
	# their stone plinths are plain boxes: one draw for the whole city (it was one each)
	if not _plinths.is_empty():
		var unit := BoxMesh.new()
		unit.size = Vector3.ONE
		var pmm := MultiMesh.new()
		pmm.transform_format = MultiMesh.TRANSFORM_3D
		pmm.mesh = unit
		pmm.instance_count = _plinths.size()
		for i in _plinths.size():
			pmm.set_instance_transform(i, _plinths[i])
		var pmi := MultiMeshInstance3D.new()
		pmi.multimesh = pmm
		pmi.material_override = _mats["curb"]
		add_child(pmi)
		_plinths.clear()
	for key in _bld_xf:
		var t: Dictionary = _templates[String(key).get_slice("|", 0)]
		var xfs: Array = _bld_xf[key]
		for part in ["big", "small"]:
			if t[part] == null:
				continue
			var mesh: Mesh = t[part]
			var groups: Array = [xfs]
			if part == "small":
				# Roof plant/railings are local detail, not the building mass.
				# A whole two-block batch could disappear while the player was beside its edge.
				var by_cell := {}
				for item in xfs:
					var cell := Batch.cell((item[0] as Transform3D).origin, PITCH)
					if not by_cell.has(cell): by_cell[cell] = []
					by_cell[cell].append(item)
				groups = by_cell.values()
			for group in groups:
				var placements: Array = group.map(func(item): return item[0])
				var custom: Array = group.map(func(item): return item[1])
				var mmi := Batch.make_batch(mesh, placements, Batch.world_bounds(mesh.get_aabb(), placements), Transform3D.IDENTITY, custom)
				mmi.visibility_range_end = BUILDING_RANGE if part == "big" else (140.0 if light else 220.0)
				mmi.visibility_range_end_margin = 12.0 if part == "small" else 24.0
				mmi.visibility_range_fade_mode = Batch.fade_mode(light)
				if part == "big": _large_building_batches.append(mmi)
				else: _small_building_batches.append(mmi)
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
				if SPECIAL_LOTS.has(key) and SPECIAL_LOTS[key] == "dealer":
					dealer_lot = [lx0, lz0, lx0 + 30.0, lz0 + 30.0, -1 if lb == 0 else 1]
					continue
				if SPECIAL_LOTS.has(key) and SPECIAL_LOTS[key] in ["bank", "shop", "cafe", "restaurant", "clothes", "home", "podyezd"]:
					special_places.append([SPECIAL_LOTS[key], lx0, lz0, lx0 + 30.0, lz0 + 30.0, -1 if lb == 0 else 1])
					continue
				if SPECIAL_LOTS.has(key):
					model = SPECIAL_LOTS[key]
					if model == "gas":
						repair_spots.append(lift(Vector3(lx0 + 15.0, ROAD_Y, lz0 - 7.0 if lb == 0 else lz0 + 37.0)))
					th = {"police": 16.0, "hospital": 25.0, "gas": 15.0}.get(model, 14.0)
				else:
					var pool: Array = POOLS.get(zone, POOLS.out)
					model = pool[seed % pool.size()]
					th = 76.0 + seed % 29 if zone == "down" else (39.0 + seed % 22 if zone == "mid" else 24.0 + seed % 13)
					# most lots: a generated block with real 3D facades; the landmark models stay for variety
					if not (model in ["mall", "cinema", "university"]):
						_gen.building(x0, z0, x1, z1, zone, absi(seed))
						continue
				_place_building(model, x0, z0, x1, z1, rotations[(seed >> 7) & 3], th, _facade(zone, seed))
	_gen.flush(BUILDING_RANGE)


# ---------------------------------------------------------------- parks, trees, props
## Trees are instanced in compact cells so own LOD and view distance remain local.
var _canopies := {}
var _landscape_tree_batches: Array[MultiMeshInstance3D] = []
var _tree_pairs: Array = [] # [near detail batches, far proxy]
var _bush_pairs: Array = [] # [near detail, optional far]
var _landscape_prop_batches: Array = [] # [mesh, type: 0=prop, 1=shelter]
var _lamp_pairs: Array = [] # [near detail, optional far]
var _landscape_grass_batches: Array[MultiMeshInstance3D] = []
var _tree_parts := {}      ## kind -> Array of [Mesh, Transform3D, Material]
var _tree_imp := {}        ## kind -> the tree's picture on crossed cards (v71), drawn past TREE_NEAR
var TREE_NEAR := 135.0     ## cells of trees whose centre is nearer than this use the full tree geometry
var _tree_xf := {}         ## "kind|chunk" -> Array of Transform3D
var _tree_body: StaticBody3D
var _tree_shape: CylinderShape3D
var _bush_xf := {}         ## "mat|chunk" -> Array of Transform3D
var _verges: Array = []    ## Transform3D of the grass strips (a unit quad scaled to size)
const AVENUES := [3, 6, 9] ## the grid lines that are boulevards with a planted middle strip


func _tree_kind(kind: String) -> Array:
	if _tree_parts.has(kind):
		return _tree_parts[kind]
	var parts: Array = []
	if kind == "linden" and ResourceLoader.exists("res://assets/trees/real_broadleaf.glb"):
		# Actual source broadleaf, with botanical branch/trunk geometry and individually modellled leaves.
		# It replaces the linden placeholder; not a claim that this species is a literal linden or chinor.
		var actual := load("res://assets/trees/real_broadleaf.glb") as PackedScene
		var holder := Node3D.new()
		var root := actual.instantiate() as Node3D
		holder.add_child(root)
		for mi in Car._meshes(root):
			var real_mesh: Mesh = (mi as MeshInstance3D).mesh
			for i in real_mesh.get_surface_count():
				var src := real_mesh.surface_get_material(i) as StandardMaterial3D
				if src and String(src.resource_name).containsn("leaves"):
					# Godot's automatic simplifier cannot reduce the disconnected botanical leaves.
					# Use the verified, same-vertex index LODs of complete original leaf islands.
					real_mesh = _leaf_mesh_with_lods(real_mesh)
					real_mesh.surface_set_material(i, _actual_leaf_material(src, false))
			parts.append([real_mesh, Car._rel_xform(mi, holder), null])
		holder.free()
		_tree_parts[kind] = parts
		return parts
	var source := "res://assets/trees/" + kind + ".glb"
	var lite := "res://props_lite/tree_" + kind + "_"
	var use_lite := OS.get_environment("TREES_OLD") != "1" and ResourceLoader.exists(lite + "bark.res") \
		and ResourceLoader.exists(lite + "leaf.res") and ResourceLoader.exists(lite + "imp.res")
	# Don't load/instantiate the heavy source GLB just to discover the lite
	# geometry is already available (as it is that way in the shipping game).
	if use_lite or ResourceLoader.exists(source):
		var bark := StandardMaterial3D.new()
		bark.albedo_texture = load("res://assets/trees/" + kind + "_bark.jpg")
		bark.roughness = 0.95
		bark.cull_mode = BaseMaterial3D.CULL_DISABLED   # cut-off boughs are open at the end
		bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var leaf := StandardMaterial3D.new()
		leaf.albedo_texture = load("res://assets/trees/" + kind + "_leaf.webp")
		leaf.albedo_color = Color(0.55, 0.7, 0.42)
		leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		leaf.alpha_scissor_threshold = 0.5
		leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaf.roughness = 0.8
		leaf.backlight_enabled = true
		leaf.backlight = Color(0.24, 0.28, 0.13)
		# v71: lighter copies (tools/make_lite_trees.gd): a simpler trunk, half the leaf cards made bigger, and a
		# picture of the tree on two crossed cards for the trees further away
		if use_lite:
			parts.append([load(lite + "bark.res"), Transform3D(), bark])
			parts.append([load(lite + "leaf.res"), Transform3D(), leaf])
			_tree_imp[kind] = load(lite + "imp.res")
		else:
			var sc := load(source) as PackedScene
			if not sc:
				_tree_parts[kind] = parts
				return parts
			var holder := Node3D.new()
			var root := sc.instantiate() as Node3D
			holder.add_child(root)
			for mi in Car._meshes(root):
				var nm := (String(mi.name) + String(mi.get_parent().name)).to_lower()
				parts.append([(mi as MeshInstance3D).mesh, Car._rel_xform(mi, holder), leaf if nm.contains("leaf") else bark])
			holder.free()
	_tree_parts[kind] = parts
	return parts


## Leaf index LODs generated from the exact imported mesh. Each key is a conservative
## maximum missing island diameter in metres, so Godot selects it by projected pixel error.
## All levels keep the original positions/UVs/normals and representative islands in every
## occupied crown cell. No billboard or substitute silhouette is involved.
static func _leaf_mesh_with_lods(source: Mesh, table := "res://landscape_leaf_lods.dat") -> Mesh:
	if source.get_surface_count() != 1:
		return source
	var f := FileAccess.open(table, FileAccess.READ)
	if not f or f.get_buffer(4).get_string_from_ascii() != "QLOD" or f.get_32() != 1:
		return source
	var nv := f.get_32()
	var ni := f.get_32()
	var signature := f.get_buffer(32)
	var data := source.surface_get_arrays(0)
	var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if verts.size() != nv or indices.size() != ni:
		push_warning("Foliage import changed; using intact source geometry instead of mismatched LOD indices.")
		return source
	# A different importer version may reorder vertices even when counts match. Never attach mismatched indices.
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(verts.to_byte_array())
	h.update(indices.to_byte_array())
	if h.finish() != signature:
		push_warning("Foliage vertex order changed; using intact source geometry instead of mismatched LOD indices.")
		return source
	var count := f.get_32()
	if count < 1 or count > 12:
		return source
	var lods := {}
	var previous := 0.0
	for i in count:
		var edge := f.get_float()
		var n := f.get_32()
		if edge <= previous or n < 3 or n > ni or n % 3 != 0 or f.get_position() + n * 4 > f.get_length():
			return source
		var subset := f.get_buffer(n * 4).to_int32_array()
		if subset.size() != n:
			return source
		lods[edge] = subset
		previous = edge
	var mesh := ArrayMesh.new()
	mesh.resource_name = source.resource_name + "_projected_leaf_lods"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], lods)
	mesh.surface_set_material(0, source.surface_get_material(0))
	return mesh


func _actual_leaf_material(src: StandardMaterial3D, is_grass: bool) -> ShaderMaterial:
	var key := "real_grass" if is_grass else "real_broadleaf"
	if not _canopies.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/landscape_leaf.gdshader")
		m.set_shader_parameter("leaf_map", src.albedo_texture)
		m.set_shader_parameter("leaf_normal", src.normal_texture)
		m.set_shader_parameter("grass", is_grass)
		_canopies[key] = m
	return _canopies[key]


func _leaf_mat_of(kind: String) -> Material:
	for part in _tree_kind(kind):
		if part[2] is StandardMaterial3D and (part[2] as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return part[2]
	return null


static func _chunk(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor((pos.x - ORG) / PITCH)), int(floor((pos.z - ORG) / PITCH)))


func _tree(pos: Vector3, s: float, kind := "") -> Array:
	if kind == "":
		kind = "poplar" if _rng.randf() < 0.5 else "linden"
	var base := 0.8 if kind == "poplar" else 0.82
	# Godot computes one LOD from each MultiMesh's closest AABB point. A 90 m block can
	# otherwise force dozens of distant leaf meshes to the detail of the nearest tree.
	var chunk := Batch.cell(pos, TREE_CELL)
	var key := kind + "|" + str(chunk)
	if not _tree_xf.has(key):
		_tree_xf[key] = []
	pos = lift(pos)
	(_tree_xf[key] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s * base), pos))
	if _tree_body == null:
		_tree_body = StaticBody3D.new()
		add_child(_tree_body)
		_tree_shape = CylinderShape3D.new()
		_tree_shape.radius = 0.25
		_tree_shape.height = 4.0
	var cs := CollisionShape3D.new()
	cs.shape = _tree_shape
	cs.position = pos + Vector3(0, 2, 0)
	_tree_body.add_child(cs)
	return [key, cs]


## takes back the tree _tree() just planted (its record), e.g. where a bus shelter turns out to stand
func _untree(rec: Array) -> void:
	var list: Array = _tree_xf.get(rec[0], [])
	if not list.is_empty():
		list.pop_back()
	(rec[1] as CollisionShape3D).free()


func _flush_trees() -> void:
	for key in _tree_xf:
		var kind: String = String(key).get_slice("|", 0)
		var xfs: Array = _tree_xf[key]
		var parts := _tree_kind(kind)
		if parts.is_empty() or xfs.is_empty():
			continue
		var near := minf(TREE_NEAR, TREE_RANGE * 0.7)
		var imp: Mesh = _tree_imp.get(kind)
		# Equal centres for all parts and both sides of a near/far handoff.
		# A cropped crown or a narrower proxy must not shift the switch plane.
		var family := parts.duplicate()
		if imp:
			family.append([imp, Transform3D.IDENTITY])
		var bounds := Batch.world_bounds(Batch.family_bounds(family), xfs).grow(0.15) # foliage shader sway
		var proxy: MultiMeshInstance3D
		if imp != null:
			proxy = Batch.make_batch(imp, xfs, bounds)
			proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			proxy.visibility_range_begin = near
			proxy.visibility_range_begin_margin = 20.0
			proxy.visibility_range_end = TREE_RANGE
			proxy.visibility_range_end_margin = 30.0
			proxy.visibility_range_fade_mode = Batch.fade_mode(light)
			add_child(proxy)
		var detail: Array[MultiMeshInstance3D] = []
		for part in parts:
			var mmi := Batch.make_batch(part[0], xfs, bounds, part[1])
			var material := part[2] as StandardMaterial3D
			if material and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				if not _canopies.has(kind):
					var crown := ShaderMaterial.new()
					crown.shader = preload("res://shaders/canopy.gdshader")
					var local := (part[0] as Mesh).get_aabb()
					crown.set_shader_parameter("leaf_map", material.albedo_texture)
					crown.set_shader_parameter("centre", local.get_center())
					crown.set_shader_parameter("extent", local.size * 0.5)
					_canopies[kind] = crown
				mmi.material_override = _canopies[kind]
			elif material:
				mmi.material_override = material
			if not material:
				# Preserve real canopy silhouettes and their existing projected-size index LODs.
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mmi.lod_bias = 0.72 if light else 1.4
				_landscape_tree_batches.append(mmi)
				mmi.set_meta("tree_projected_lod", true)
			mmi.visibility_range_end = near if imp != null else TREE_RANGE
			mmi.visibility_range_end_margin = 20.0 if imp != null else 30.0
			mmi.visibility_range_fade_mode = Batch.fade_mode(light)
			add_child(mmi)
			detail.append(mmi)
		_tree_pairs.append([detail, proxy])
	_tree_xf.clear()


## The menu's graphics setting affects projected geometry detail and natural grass
## draw range, not the identity of the source tree or any fixed count of nearby objects.
func set_landscape_quality(level: int) -> void:
	var q := clampi(level, 0, 4)
	var bias: float = [0.58, 0.76, 1.0, 1.25, 1.45][q]
	var tree_range: float = [135.0, 150.0, 185.0, 220.0, 260.0][q] if light else [220.0, 260.0, 280.0, 310.0, 340.0][q]
	var grass_range: float = [26.0, 32.0, 45.0, 58.0, 72.0][q] if light else [40.0, 58.0, 65.0, 80.0, 95.0][q]
	var prop_range: float = [52.0, 60.0, 80.0, 100.0, 110.0][q] if light else [90.0, 110.0, 125.0, 145.0, 165.0][q]
	var building_range: float = [900.0, 940.0, 1100.0, 1275.0, 1450.0][q] if light else [1100.0, 1450.0, 1450.0, 1650.0, 1800.0][q]
	var small_range: float = [120.0, 140.0, 170.0, 200.0, 220.0][q] if light else [180.0, 220.0, 240.0, 270.0, 300.0][q]
	var lamp_range: float = [180.0, 220.0, 270.0, 330.0, 400.0][q] if light else [330.0, 400.0, 440.0, 480.0, 530.0][q]
	for pair in _tree_pairs:
		var proxy: MultiMeshInstance3D = pair[1]
		var near := minf(TREE_NEAR, tree_range * 0.7)
		if proxy:
			proxy.visibility_range_begin = near
			proxy.visibility_range_end = tree_range
		for mmi in pair[0]:
			if mmi.has_meta("tree_projected_lod"):
				mmi.lod_bias = bias
			mmi.visibility_range_end = near if proxy else tree_range
	for mmi in _landscape_grass_batches:
		mmi.lod_bias = bias
		mmi.visibility_range_end = grass_range
	for pair in _bush_pairs:
		var far: MultiMeshInstance3D = pair[1]
		var last := tree_range * 0.7
		(pair[0] as MultiMeshInstance3D).visibility_range_end = BUSH_NEAR if far else last
		if far: far.visibility_range_end = last
	for entry in _landscape_prop_batches:
		(entry[0] as MultiMeshInstance3D).visibility_range_end = prop_range * (2.0 if int(entry[1]) == 1 else 1.0)
	for pair in _lamp_pairs:
		var far: MultiMeshInstance3D = pair[1]
		(pair[0] as MultiMeshInstance3D).visibility_range_end = LAMP_NEAR if far else lamp_range
		if far: far.visibility_range_end = lamp_range
	for g in _large_building_batches:
		g.visibility_range_end = building_range
	for g in _small_building_batches:
		g.visibility_range_end = small_range
	if _gen:
		_gen.set_landscape_quality(q, building_range)


func _build_parks() -> void:
	var w := PITCH - 2.0 * RH
	var lawns: Array = []
	for b in blocks:
		if b.type != "park" and b.type != "stadium":
			continue
		lawns.append(on_ground(Transform3D(Basis(), Vector3(b.x0 + w / 2.0, SIDEWALK_H + 0.02, b.z0 + w / 2.0))))
		if b.type == "park":
			# some parks hold a madrasa or a mosque in the middle, with the trees round it
			var centre := Vector3(b.x0 + w / 2.0, SIDEWALK_H, b.z0 + w / 2.0)
			# a big building sits at the lowest corner of its ground; its plinth goes into the slope above
			centre.y += level_range(centre.x - 28.0, centre.z - 28.0, centre.x + 28.0, centre.z + 28.0).x
			var key := Vector2i(b.bx, b.bz)
			var clear := 0.0
			var rng_end := 600.0 if light else 1100.0
			var face := 0.0
			if key == Vector2i(4, 7) or key == Vector2i(7, 4):
				face = 0.0 if key.x == 4 else PI * 0.5
				Landmarks.madrasa(self, Transform3D(Basis(Vector3.UP, face), centre), rng_end)
				clear = 27.0
			elif key == Vector2i(1, 9) or key == Vector2i(10, 2):
				face = PI if key.x == 1 else -PI * 0.5
				Landmarks.mosque(self, Transform3D(Basis(Vector3.UP, face), centre), rng_end)
				clear = 17.0
			if clear > 0.0:
				landmarks.append(centre)
				landmark_fronts.append(Basis(Vector3.UP, face) * Vector3(0, 0, 1))
			# v68: picnic tables on the lawn (CC0 Poly Haven), near the corners clear of the madrasa or mosque
			var picnics: Array = []
			for c in [Vector2(14.0, 14.0), Vector2(w - 14.0, w - 14.0), Vector2(14.0, w - 14.0)]:
				if _v68_rng.randf() < 0.75:
					var pp := Vector3(b.x0 + c.x, SIDEWALK_H, b.z0 + c.y)
					if clear > 0.0 and absf(pp.x - centre.x) < clear + 2.0 and absf(pp.z - centre.z) < clear + 2.0:
						continue
					var pyaw := _v68_rng.randf() * PI
					_prop("wooden_picnic_table.glb", pp, pyaw, 0.0)
					_solid_box(pp, pyaw, Vector3(2.1, 0.8, 2.9))
					picnics.append(pp)
					street_spots.append([lift(pp), Vector3(cos(pyaw), 0, -sin(pyaw)), "picnic", Vector3(sin(pyaw), 0, cos(pyaw))])
			var placed := 0
			var tries := 0
			while placed < (12 if clear == 0.0 else 9) and tries < 60:
				tries += 1
				var tp := Vector3(b.x0 + 8.0 + _rng.randf() * 56.0, SIDEWALK_H, b.z0 + 8.0 + _rng.randf() * 56.0)
				if clear > 0.0 and absf(tp.x - centre.x) < clear and absf(tp.z - centre.z) < clear:
					continue
				for q in picnics:
					var away := Vector2(tp.x - q.x, tp.z - q.z)
					if away.length() < 3.5:
						away = away.normalized() * 3.6 if away.length() > 0.01 else Vector2(3.6, 0)
						tp = Vector3(q.x + away.x, tp.y, q.z + away.y)
				_tree(tp, 0.9 + _rng.randf() * 0.5, "linden")
				placed += 1
	# every park's lawn is the same box: one draw
	if not lawns.is_empty():
		var bm := BoxMesh.new()
		bm.size = Vector3(w - 8.0, 0.04, w - 8.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bm
		mm.instance_count = lawns.size()
		for i in lawns.size():
			mm.set_instance_transform(i, lawns[i])
		var lawn := MultiMeshInstance3D.new()
		lawn.multimesh = mm
		lawn.material_override = _mats["grass"]
		add_child(lawn)


## Street props are batched too: one MultiMesh per prop part and block, keeping the GLB's own materials.
var _prop_parts := {}   ## file -> Array of [Mesh, Transform3D]
var _prop_xf := {}      ## "file|chunk" -> Array of Transform3D
var _prop_body: StaticBody3D


# The simplified street meshes predate the external texture pack. Bind their
# original UVs to the same albedo, normal and packed AO/roughness/metal maps.
static func _restore_prop(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var src := mesh.surface_get_material(i) as StandardMaterial3D
		if not src or src.albedo_texture:
			continue
		var key := src.resource_name
		if key == "wooden_picnic_table_table":
			key = "wooden_picnic_table_top"
		var prefix := "res://assets/props/textures/" + key
		if not ResourceLoader.exists(prefix + "_diff_1k.jpg"):
			continue
		var mat := src.duplicate() as StandardMaterial3D
		mat.albedo_texture = load(prefix + "_diff_1k.jpg")
		mat.normal_enabled = true
		mat.normal_texture = load(prefix + "_nor_gl_1k.jpg")
		var arm := load(prefix + "_arm_1k.jpg") as Texture2D
		mat.ao_enabled = true
		mat.ao_texture = arm
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.roughness = 1.0
		mat.roughness_texture = arm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic = 1.0
		mat.metallic_texture = arm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mesh.surface_set_material(i, mat)


func _prop_kind(file: String) -> Array:
	if _prop_parts.has(file):
		return _prop_parts[file]
	var parts: Array = []
	# v69: a lighter copy of the model (tools/make_lite_props.gd: same look, far fewer triangles) when there is one
	var lite := "res://props_lite/" + file.get_basename() + ".scn"
	var sc := load(lite if light and ResourceLoader.exists(lite) else "res://assets/props/" + file) as PackedScene
	if sc:
		var holder := Node3D.new()
		holder.add_child(sc.instantiate())
		for mi in Car._meshes(holder):
			_restore_prop((mi as MeshInstance3D).mesh)
			parts.append([(mi as MeshInstance3D).mesh, Car._rel_xform(mi, holder)])
		holder.free()
	_prop_parts[file] = parts
	return parts


func _prop(file: String, pos: Vector3, yaw: float, solid_r := 0.0) -> void:
	pos = lift(pos)
	if clear_at(pos):
		return
	var key := file + "|" + str(Batch.cell(pos, SMALL_PROP_CELL))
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


## a box that you and the cars bump into, for a street thing too long for one round post (a coffee cart)
func _solid_box(pos: Vector3, yaw: float, size: Vector3) -> void:
	if _prop_body == null:
		_prop_body = StaticBody3D.new()
		add_child(_prop_body)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), lift(pos) + Vector3(0, size.y * 0.5, 0))
	_prop_body.add_child(cs)


func _flush_props() -> void:
	for key in _prop_xf:
		var xfs: Array = _prop_xf[key]
		var parts := _prop_kind(String(key).get_slice("|", 0))
		if parts.is_empty() or xfs.is_empty(): continue
		var bounds := Batch.world_bounds(Batch.family_bounds(parts), xfs)
		for part in parts:
			var mmi := Batch.make_batch(part[0], xfs, bounds, part[1])
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = PROP_RANGE
			mmi.visibility_range_end_margin = 15.0
			mmi.visibility_range_fade_mode = Batch.fade_mode(light)
			add_child(mmi)
			_landscape_prop_batches.append([mmi, 0])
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


var bakery_stops: Array[Transform3D] = []
var _shelters: Array = []     ## [Transform3D, ad index]
var bus_stops: Array = []     ## Transform3D of every shelter (+Z faces the road)
var cafes: Array = []         ## [table position, pavement direction] of each pavement cafe
var _drains: Array = []       ## Transform3D of kerb drain grates


func _chunked_mm(mesh: Mesh, xfs: Array, range_end: float) -> void:
	var by_chunk := {}
	for xf in xfs:
		var k := Batch.cell((xf as Transform3D).origin, minf(LAMP_CELL, range_end * 0.5))
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(xf)
	for k in by_chunk:
		var list: Array = by_chunk[k]
		var mmi := Batch.make_batch(mesh, list, Batch.world_bounds(mesh.get_aabb(), list))
		mmi.visibility_range_end = range_end
		mmi.visibility_range_end_margin = 15.0
		mmi.visibility_range_fade_mode = Batch.fade_mode(light)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if range_end>=120.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_landscape_prop_batches.append([mmi, 1 if range_end >= 120.0 else 0])


func _flush_street_kit() -> void:
	var ads := ["samarqand_non", "ad_nonvoy", "ad_tezkor"]
	for ai in ads.size():
		var list: Array = []
		for sh in _shelters:
			if sh[1] == ai:
				list.append(sh[0])
				if ai == 0: bakery_stops.append(sh[0])
		if list.is_empty():
			continue
		var tex := load("res://assets/decals/%s.webp" % ads[ai]) as Texture2D
		_chunked_mm(StreetKit.shelter_mesh(StreetKit.ad_material(tex)), list, 120.0 if light else 200.0)
	_chunked_mm(StreetKit.drain_mesh(), _drains, PROP_RANGE)
	_shelters.clear()
	_drains.clear()


## kept free of street furniture and parked cars: the way out of the flat's garage to the road
var clear_rects: Array = []      ## Rect2 in x/z


func clear_at(p: Vector3) -> bool:
	for r in clear_rects:
		if (r as Rect2).has_point(Vector2(p.x, p.z)):
			return true
	return false


func _find_clear_rects() -> void:
	clear_rects.clear()
	for key in SPECIAL_LOTS:
		if SPECIAL_LOTS[key] != "home":
			continue
		for b in blocks:
			if b.bx != key.x or b.bz != key.y:
				continue
			var lx0: float = b.x0 + 4.0 + key.z * 34.0
			var lz0: float = b.z0 + 4.0 + key.w * 34.0
			var front := -1 if key.w == 0 else 1
			var c := Vector3(lx0 + 15.0, 0, lz0 + 15.0 + front * 5.0)
			var bs := Basis(Vector3.UP, 0.0 if front > 0 else PI)
			# the garage stands at local x 10..15 beside the flat; its drive runs out over the pavement to the road
			var r := Rect2()
			var first := true
			for lx in [9.4, 15.6]:
				for lz in [6.5, 19.5]:
					var w := c + bs * Vector3(lx, 0, lz)
					if first:
						r = Rect2(Vector2(w.x, w.z), Vector2.ZERO)
						first = false
					else:
						r = r.expand(Vector2(w.x, w.z))
			clear_rects.append(r)


func _build_street_dressing() -> void:
	_find_clear_rects()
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
				p = lift(p)
				lamps.append(Transform3D(Basis(Vector3.UP, yaw + PI), p))
				lamp_heads.append(Transform3D(Basis(Vector3.UP, yaw + PI), p) * StreetKit.LAMP_EMITTER)
				var cs := CollisionShape3D.new()
				var sh := CylinderShape3D.new()
				sh.radius = 0.15
				sh.height = 7.0
				cs.shape = sh
				cs.position = p + Vector3(0, 3.5, 0)
				lamp_body.add_child(cs)
			if b.type == "park" or b.type == "stadium":
				continue
			# a grass strip along the kerb between the lamps, planted with plane trees and shrubs
			var verge_tree: Array = []
			for seg in [[15.0, 33.0], [39.0, 57.0]]:
				var sa: float = seg[0]
				var se: float = seg[1]
				var mid: Vector3 = o + dir * ((sa + se) * 0.5) - nrm * 1.05 + Vector3(0, SIDEWALK_H + 0.012, 0)
				var yaw_b := Basis(Vector3.UP, atan2(dir.x, dir.z))
				_verges.append(on_ground(Transform3D(yaw_b * Basis.from_scale(Vector3(1.4, 1, se - sa)), mid)))
				verge_tree = _tree(o + dir * ((sa + se) * 0.5) - nrm * 1.05 + Vector3(0, SIDEWALK_H, 0), 0.72 + _rng.randf() * 0.15, "linden")
				for bt in [sa + 2.5, se - 2.5]:
					if _rng.randf() < 0.75:
						_bush(o + dir * bt - nrm * 1.05 + Vector3(0, SIDEWALK_H, 0), Vector3(1.4, 0.8 + _rng.randf() * 0.3, 1.1), _rng.randf() < 0.3)
			# manhole covers and drain grates on the road beside this kerb
			if _rng.randf() < 0.6:
				_prop("water_manhole_cover.glb", o + dir * (14.0 + _rng.randf() * 44.0) + nrm * (2.0 + _rng.randf() * 4.5) + Vector3(0, 0.025, 0), _rng.randf() * TAU)
			for t in [20.0, 52.0]:
				_drains.append(on_ground(Transform3D(Basis(Vector3.UP, yaw), o + dir * t + nrm * 0.32 + Vector3(0, 0.006, 0))))
			# a bus stop on some sides of the busier blocks
			var stop_here: bool = b.type != "out" and _rng.randf() < 0.28
			if stop_here:
				# the shelter stands where the second verge tree was: no tree growing through its roof
				if not verge_tree.is_empty():
					_untree(verge_tree)
				# Cut out the boarding area, including the grass tuft instances.
				_verges.pop_back()
				for bounds in [Vector2(39,43.65),Vector2(50.35,57)]:
					var mid_stop:Vector3=o+dir*(bounds.x+bounds.y)*0.5-nrm*1.05+Vector3.UP*(SIDEWALK_H+0.012)
					var side_basis:=Basis(Vector3.UP,atan2(dir.x,dir.z))
					_verges.append(on_ground(Transform3D(side_basis*Basis.from_scale(Vector3(1.4,1,bounds.y-bounds.x)),mid_stop)))
				var sp: Vector3 = lift(o + dir * 47.0 - nrm * 2.4 + Vector3(0, SIDEWALK_H, 0))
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
			# pavement cafes in the busy part of town: a table with chairs, potted plants either side
			if (b.type == "down" or b.type == "mid") and _deco_rng.randf() < 0.55:
				var ct: float = 4.0 + _deco_rng.randf() * 5.0 if _deco_rng.randf() < 0.5 else 49.0 + _deco_rng.randf() * 5.0
				for k in 1 + int(_deco_rng.randf() < 0.5):
					var cp: Vector3 = o + dir * (ct + k * 2.6) - nrm * 3.0 + Vector3(0, SIDEWALK_H, 0)
					_prop("outdoor_table_chair_set_01.glb", cp, yaw + PI * 0.5 + (_deco_rng.randf() - 0.5) * 0.3, 0.6)
					if k == 0:
						cafes.append([lift(cp), dir, nrm])
				for e in [-1.7, 4.3]:
					var pp: Vector3 = o + dir * (ct + e) - nrm * 3.4 + Vector3(0, SIDEWALK_H, 0)
					_prop("planter_box_02.glb" if e > 0.0 and b.type == "mid" else "planter_box_01.glb", pp, atan2(dir.x, dir.z) + PI * 0.5, 0.45)
					_bush(pp + Vector3(0, 0.36, 0), Vector3(0.78, 0.5, 0.34), _deco_rng.randf() < 0.6, _deco_rng)
			# a shop's delivery waiting by its door in town: stacked plastic crates (drinks, fruit), a wooden crate or two
			if (b.type == "down" or b.type == "mid") and _kit_rng.randf() < 0.4:
				var dt0: float = 35.0 + _kit_rng.randf() * 7.0
				var dp: Vector3 = o + dir * dt0 - nrm * 3.7 + Vector3(0, SIDEWALK_H, 0)
				var dyaw := atan2(dir.x, dir.z)
				deliveries.append([lift(dp), dir])
				for col in _kit_rng.randi_range(1, 3):
					var cp: Vector3 = dp + dir * (col * 0.56)
					var tall := _kit_rng.randi_range(1, 4)
					# v69: all stacks use the lighter crate (the other one costs five times the triangles); the draw stays
					# so the street layout comes out the same
					_kit_rng.randf()
					var kind := "plastic_crate_02.glb"
					for lv in tall:
						_prop(kind, cp + Vector3(0, lv * 0.25, 0), dyaw + (_kit_rng.randf() - 0.5) * 0.12, 0.3 if lv == 0 else 0.0)
				if _kit_rng.randf() < 0.5:
					_prop("wooden_crate_02.glb", dp - dir * 0.9, dyaw + PI * 0.5 + (_kit_rng.randf() - 0.5) * 0.2, 0.4)
			# v68: more real street things (CC0 Poly Haven models): a coffee cart on some busy pavements, a shopkeeper's
			# plastic chairs by the door, and a hand truck left by a shop's delivery
			var syaw := atan2(dir.x, dir.z)
			# (the cart stands in the gap between the two verge trees, where no delivery is waiting)
			var kp: Vector3 = o + dir * 36.0 - nrm * 3.5 + Vector3(0, SIDEWALK_H, 0)
			var deliv_here: bool = not deliveries.is_empty() and (deliveries[deliveries.size() - 1][0] as Vector3).distance_to(lift(kp)) < 9.0
			if (b.type == "down" or b.type == "mid") and _v68_rng.randf() < 0.22:
				if not clear_at(kp) and not deliv_here:
					_prop("CoffeeCart_01.glb", kp, syaw + PI * 0.5, 0.0)
					_solid_box(kp, syaw, Vector3(0.9, 1.6, 2.1))
					street_spots.append([lift(kp), dir, "kiosk", nrm])
			if b.type != "down" and _v68_rng.randf() < 0.15:
				var cp0: Vector3 = o + dir * 16.2 - nrm * 3.7 + Vector3(0, SIDEWALK_H, 0)
				if not clear_at(cp0):
					for k in 2:
						_prop("plastic_monobloc_chair_01.glb", cp0 + dir * (k * 0.85), syaw + PI + (_v68_rng.randf() - 0.5) * 0.7, 0.25)
					street_spots.append([lift(cp0), dir, "chairs", nrm])
			if not deliveries.is_empty() and _v68_rng.randf() < 0.5:
				var dv: Array = deliveries[deliveries.size() - 1]
				if (dv[0] as Vector3).distance_to(lift(o + dir * 38.0 - nrm * 3.7 + Vector3(0, SIDEWALK_H, 0))) < 6.0:
					var hp: Vector3 = (dv[0] as Vector3) + dir * 2.6
					_prop("hand_truck.glb", hp, syaw + PI * 0.5 + (_v68_rng.randf() - 0.5) * 0.4, 0.3)
					street_spots.append([hp, dir, "handtruck", nrm])
			# parking spots along the kerb on the road side
			for t in [8.0, 30.0, 52.0]:
				if _rng.randf() < 0.45:
					var pp: Vector3 = o + dir * (t + _rng.randf() * 6.0) + nrm * 2.2
					var pyaw := atan2(dir.x, dir.z) + (PI if _rng.randf() < 0.0 else 0.0)
					if not clear_at(pp):
						parking_spots.append([lift(pp), pyaw])
	# utility cabinets by the signal poles on some corners
	for i in NB + 1:
		for j in NB + 1:
			if (i * 7 + j * 3) % 4 == 0:
				var c := Vector3(gl(i), SIDEWALK_H, gl(j))
				_prop("utility_box_01.glb" if (i + j) % 2 == 0 else "utility_box_02.glb", c + Vector3(RH + 2.6, 0, -RH - 0.9), PI * 0.5, 0.4)
	_flush_street_kit()
	# one MultiMesh per block so only the nearby lamps are drawn
	var lamp_mesh := _lamp_mesh()
	var lamp_far_mesh: Mesh = null if OS.get_environment("LOD_OLD") in ["1", "lamp"] else StreetKit.street_light_far_mesh(_mats["lamp"])
	var by_chunk := {}
	for xf in lamps:
		var k := Batch.cell((xf as Transform3D).origin, LAMP_CELL)
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(xf)
	for k in by_chunk:
		var list: Array = by_chunk[k]
		var local_box := lamp_mesh.get_aabb().merge(lamp_far_mesh.get_aabb()) if lamp_far_mesh else lamp_mesh.get_aabb()
		var bounds := Batch.world_bounds(local_box, list)
		var mmi := Batch.make_batch(lamp_mesh, list, bounds)
		var lamp_end := 220.0 if light else 400.0
		mmi.visibility_range_end = lamp_end
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = Batch.fade_mode(light)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		var fmmi: MultiMeshInstance3D
		if lamp_far_mesh != null:
			mmi.visibility_range_end = LAMP_NEAR
			mmi.visibility_range_end_margin = 10.0
			fmmi = Batch.make_batch(lamp_far_mesh, list, bounds)
			fmmi.visibility_range_begin = LAMP_NEAR
			fmmi.visibility_range_begin_margin = 10.0
			fmmi.visibility_range_end = lamp_end
			fmmi.visibility_range_end_margin = 20.0
			fmmi.visibility_range_fade_mode = Batch.fade_mode(light)
			fmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(fmmi)
		_lamp_pairs.append([mmi, fmmi])


## night factor 0..1 lights the lamp heads
func set_night(k: float) -> void:
	if _mats.has("bld_vc"):
		(_mats["bld_vc"] as ShaderMaterial).set_shader_parameter("night", k)
	for crown in _canopies.values():
		(crown as ShaderMaterial).set_shader_parameter("night", k)
	for kind in _tree_parts:
		var leaf := _leaf_mat_of(kind) as StandardMaterial3D
		if leaf:
			leaf.albedo_color = Color(0.55, 0.7, 0.42).lerp(Color(0.36, 0.45, 0.34), k)
			leaf.backlight = Color(0.24, 0.28, 0.13).lerp(Color(0.065, 0.08, 0.05), k)
	(_mats["lamp"] as ShaderMaterial).set_shader_parameter("night",k)
	if _mats.has("bush"):
		(_mats["bush"] as ShaderMaterial).set_shader_parameter("night", k)
	Landmarks.set_night(k)
	if _gen:
		_gen.set_night(k)
	if relief:
		relief.set_night(k)
