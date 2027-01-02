class_name Shirin
extends Node3D
## The centre of Shirin as in the project's film (models/shirin/core.res): island park and lagoon, the axis park with its orange
## walk, the raised line with the domed station, the round park, the glass skyline with the golden tower, white quarters.
const FILE := "res://models/shirin/core.res"
const REACH := {"mass": [3600.0, 2400.0], "mid": [900.0, 450.0], "near": [330.0, 170.0], "deck": [2400.0, 1400.0], "ground": [3600.0, 2400.0], "water": [3600.0, 2400.0],
	"train0": [2600.0, 1600.0], "train1": [2600.0, 1600.0], "wheel": [3000.0, 1800.0]}

var _r: SamData
var _m := {}
var wall: ShaderMaterial
var ground: ShaderMaterial
var water: Array[ShaderMaterial] = []
var life: ShirinLife
var _args := {}


## where cars stand along its streets, as City.parking_spots
static func spots() -> Array:
	var o := []
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://models/shirin/spots.json"))
	if j is Dictionary:
		for s: Array in j.spots:
			o.append([Vector3(s[0], float(j.y), s[1]), float(s[2])])
	return o


static func local(m: Dictionary, x: float, z: float) -> Vector2:
	## a place of the world in the plan: metres to the right, metres north of the river
	var q := Vector2(x - 342.8, z + 6769.3)
	return Vector2(m.iu[0] * q.x + m.iu[1] * q.y + m.iu[2], m.iv[0] * q.x + m.iv[1] * q.y + m.iv[2])


## the ring of streets round the middle lies in the same light (scripts/mountain.gd)
func dress_road(m: ShaderMaterial) -> void:
	for k in _args_road:
		m.set_shader_parameter(k, _args_road[k])


var _args_road := {}


func inside(x: float, z: float) -> bool:
	var p := local(_m, x, z)
	return p.x > -640.0 and p.x < 1740.0 and p.y > -10.0 and p.y < 1290.0


## down in the lagoon or a pond
func in_water(p: Vector3) -> bool:
	return p.y < global_position.y + 0.75 and inside(p.x, p.z) and local(_m, p.x, p.z).y > 60.0


func build(r: SamData, city: City, phone: bool) -> void:
	_r = r
	_m = r.more
	var m := _m
	var noise := load("res://models/samarkand/noise.webp")
	var span := func(a: PackedFloat32Array, k: int) -> Vector4: return Vector4(a[0], a[1], a[2], m.lo[k])
	var deep: Image = m.sun
	var deep_w := float(m.w)
	if phone:                                     # (v166: 8 MB of a phone's memory and not 32)
		deep = deep.duplicate() as Image
		deep.resize(deep.get_width() / 2, deep.get_height() / 2, Image.INTERPOLATE_NEAREST)
		deep_w *= 0.5
	var sun := ImageTexture.create_from_image(deep)
	var args := {"noise": noise, "sun_deep": sun, "s_x": span.call(m.rt, 0), "s_y": span.call(m.up, 1), "s_z": span.call(m.to, 2), "s_w": deep_w}
	_args = args.duplicate()
	args.names = load("res://models/shirin/names.webp")
	wall = _mat("shr_wall", args)
	args.tex = load("res://models/samarkand/ground.webp")
	args.amb = ImageTexture.create_from_image(m.sky)
	if phone:
		m.erase("sun")                            # (the chip has its own copies: 40 MB less)
		m.erase("sky")
	args.amb_area = Vector4(m.amb[0], m.amb[1], m.amb[2], m.amb[3])
	args.to_u = Vector3(m.iu[0], m.iu[1], m.iu[2])
	args.to_v = Vector3(m.iv[0], m.iv[1], m.iv[2])
	ground = _mat("shr_ground", args)
	_args_road = args
	var lake := _mat("north_water", {"noise": noise, "deep": Vector3(0.018, 0.092, 0.125), "rough": 1.0})
	water.append(lake)
	for i in r.meshes.size():
		var k: String = r.kinds[i]
		_piece(r.meshes[i], k, i, ground if k == "ground" else lake if k == "water" else wall, phone)
	for l: Array in m.get("loose", []):
		_loose.append({"i": l[0], "kind": l[1], "c": l[2], "node": null, "asked": false})
	set_process(not _loose.is_empty())
	if city:
		for o: ShaderMaterial in [wall, lake]:
			city.adopt(o)
		city.adopt(ground, true)
		city.grass.shirin = ground
		_plant(city)
		City.shirin = PackedFloat32Array([m.iu[0], m.iu[1], m.iu[2] - m.iu[0] * global_position.x - m.iu[1] * global_position.z,
			m.iv[0], m.iv[1], m.iv[2] - m.iv[0] * global_position.x - m.iv[1] * global_position.z, global_position.y + 2.46])
		life = ShirinLife.new()
		add_child(life)
		life.setup(self, city, phone)


func _piece(mesh: Mesh, k: String, i: int, mat: Material, phone: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = REACH[k][1 if phone else 0]
	mi.name = "%s_%d" % [k, i]
	add_child(mi)
	return mi


## v166, phones: what is drawn from near by only comes when the eye is nearly there and goes again (tools/phone_cells.gd)
var _loose: Array[Dictionary] = []

static func file(phone: bool) -> String:
	var cut := FILE.get_base_dir() + "/cells/core.res"
	return cut if phone and ResourceLoader.exists(cut) else FILE


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := to_local(cam.global_position)
	var busy := 0
	var placed := false
	for l in _loose:
		var d := eye.distance_to(l.c)
		var end: float = REACH[l.kind][1]
		if l.node:
			if d > end + 160.0:
				(l.node as Node).queue_free()
				l.node = null
		elif l.asked or d < end + 70.0:
			var path := FILE.get_base_dir() + "/cells/%d.res" % l.i
			if not l.asked:
				if busy < 3:
					ResourceLoader.load_threaded_request(path, "", false, ResourceLoader.CACHE_MODE_IGNORE)
					l.asked = true
			elif not placed and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				placed = true
				l.asked = false
				var r := ResourceLoader.load_threaded_get(path) as SamData
				if r:
					l.node = _piece(r.meshes[0], l.kind, l.i, wall, true)
			busy += int(l.asked)


## what the light cars and people are painted with
func life_mat(folk: bool) -> ShaderMaterial:
	var o := _mat("shr_life", _args)
	o.set_shader_parameter("folk", folk)
	life.city.adopt(o)
	return o


## the parks' trees: the city's own kinds, real ones near by and their pictures further off
func _plant(city: City) -> void:
	var a: PackedFloat32Array = _m.trees
	var shapes: Dictionary = city._res("trees").shapes
	var white := Image.create(1, 1, false, Image.FORMAT_RGB8)
	white.fill(Color(0.8, 0.8, 0.8))
	var plain := ImageTexture.create_from_image(white)
	var wood := {}
	for k: String in City.BARK:
		var c: Color = City.BARK[k]
		wood[k] = city._mat("wood", {"bark": city._tex("bark"), "sun_map": plain, "amb_map": plain, "area": Vector4(0, 0, 1, 1), "tint": Vector3(c.r, c.g, c.b), "lime": 0.0})
	var near := {}
	var far := {}
	var trunks := {}
	var round_ := {}
	for i in range(0, a.size(), 9):
		var v := int(a[i])
		var p := Vector3(a[i + 1], a[i + 2], a[i + 3]) + global_position
		var k := int(a[i + 4])
		var gold := a[i + 7] >= 2.0
		var hue := fposmod(a[i + 7], 1.0)
		var sun := (0.6 + 0.4 * a[i + 8]) * (1.05 if v < 6 else 1.35 if v < 8 else 1.15 if v == 15 else 1.9)
		var cell := Vector3i(floori(p.x / City.TREE_CELL), floori(p.z / City.TREE_CELL), v)
		var o := Vector3((cell.x + 0.5) * City.TREE_CELL, 0, (cell.y + 0.5) * City.TREE_CELL)
		if not near.has(cell):
			near[cell] = PackedFloat32Array()
		var yaw := k * PI / 8.0
		var c := cos(yaw) * a[i + 5]
		var s := sin(yaw) * a[i + 5]
		near[cell].append_array([c, 0.0, s, p.x - o.x, 0.0, a[i + 6], 0.0, p.y, -s, 0.0, c, p.z - o.z, 1.0, 1.0, 1.0, 1.0, float(k), hue + (2.0 if gold else 0.0), sun, 2.25])
		var fk := Vector2i(floori(p.x / 240.0), floori(p.z / 240.0))
		if not far.has(fk):
			far[fk] = PackedFloat32Array()
		var fo := Vector3((fk.x + 0.5) * 240.0, 0, (fk.y + 0.5) * 240.0)
		far[fk].append_array(City.far_tree(v, Vector3(p.x - fo.x, p.y, p.z - fo.z), yaw, Vector2(a[i + 5], a[i + 6]), hue + (2.0 if gold else 0.0), sun, 2.25, 1.0, 0.0))
		if v == 15 or p.y > global_position.y + 6.0:
			continue                                # (one walks through a bush; and nobody runs into a tree on a roof)
		var thick := snappedf(clampf(0.22 * a[i + 5] * (1.25 if v < 6 else 1.0), 0.1, 0.42), 0.04)
		if not round_.has(thick):
			var cy := CylinderShape3D.new()
			cy.radius = thick
			cy.height = 3.0
			round_[thick] = cy
		City._solid_at(trunks, round_[thick], p + Vector3.UP * 1.4)
		City._post(p.x, p.z, thick)
	city._stand(trunks, "ShirinTrunks")
	var root := Node3D.new()
	root.name = "Trees"
	root.top_level = true
	add_child(root)
	for cell: Vector3i in near:
		var kind: String = City.TREES[cell.z].rstrip("012")
		var o := Vector3((cell.x + 0.5) * City.TREE_CELL, 0, (cell.y + 0.5) * City.TREE_CELL)
		var c: Dictionary = city._cell(city._tree_cells, o.x, o.z, City.TREE_CELL)
		for w in ["wood", "leaf"]:
			var m: Mesh = shapes.get("%s_%s" % [City.TREES[cell.z], w])
			if m:
				c.near.append(city._asleep(root, m, near[cell], near[cell].size() / 20, o, city.mats.leaf[kind] if w == "leaf" else wood[kind]))
	for fk: Vector2i in far:
		var mi := city._many(root, city._card, far[fk], far[fk].size() / 20, Vector3((fk.x + 0.5) * 240.0, 0, (fk.y + 0.5) * 240.0), city.mats.far)
		mi.custom_aabb = AABB(Vector3(-140, -80, -140), Vector3(280, 210, 280))


## what one stands on and runs into: the ground itself, the orange walk, houses as blocks
func solids(body: StaticBody3D) -> void:
	var at := global_position
	var f := PackedVector3Array()
	for i in _r.meshes.size():
		if _r.kinds[i] != "ground" and _r.kinds[i] != "deck":
			continue
		var a := _r.meshes[i].surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var k: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for q in range(0, t.size(), 3):
			var w := int(k[t[q]].x)
			if w != 4 and w != 5:
				f.append(v[t[q]] + at)
				f.append(v[t[q + 1]] + at)
				f.append(v[t[q + 2]] + at)
	for s: Array in _m.solid:
		var p: PackedFloat32Array = s[0]
		var n := p.size() / 2
		for i in n:
			var j := (i + 1) % n
			var a := Vector3(p[i * 2], s[1], p[i * 2 + 1]) + at
			var b := Vector3(p[j * 2], s[1], p[j * 2 + 1]) + at
			var up := Vector3.UP * (float(s[2]) - float(s[1]))
			f.append_array([a, b, b + up, a, b + up, a + up])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(f)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)


func _mat(shader: String, args: Dictionary) -> ShaderMaterial:
	var o := ShaderMaterial.new()
	o.shader = load("res://shaders/%s.gdshader" % shader)
	for k in args:
		o.set_shader_parameter(k, args[k])
	return o
