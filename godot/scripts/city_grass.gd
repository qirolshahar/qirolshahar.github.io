class_name CityGrass
extends Node3D
## Blades of grass round the player on every lawn of the city and along its yards, on computers strong enough for them
## (graphics "Yuqori" and above). Where they stand is worked out from the ground itself: tools/samarkand/blender/north/
## grass.py. One instance is a square metre; the shader thins the blades with the distance and widens those that stay.

const FILE := "res://models/samarkand3/grass.dat"
const CELL := 10.0
const REACH := [0.0, 0.0, 34.0, 55.0, 80.0]        ## how far they stand, by the graphics level
const FULL := [1.0, 1.0, 3.2, 5.0, 7.0]            ## up to where every one of them stands
const BLADES := 900
const A_MOST := 0.34                                ## the share of the blades in the middle mesh, and in the far one
const A_FAR := 0.105

var level := 0
var at_once := false                                ## for pictures: all of it in the first moment
var shirin: ShaderMaterial                          ## the ground of Shirin massivi, once it stands
var _city: City
var _f: FileAccess
var _index := {}                                    ## cell -> [[first, number, base], ...]
var _start := 0
var _live := {}                                     ## cell -> MultiMeshInstance3D
var _mesh: Array[ArrayMesh] = []
var _mats := {}
var _wait: Array[Vector2i] = []
var _at := Vector2(1e9, 1e9)


func setup(city: City) -> void:
	_city = city


func set_level(q: int) -> void:
	q = clampi(q, 0, 4)
	if q == level:
		return
	level = q
	for k in _live:
		_live[k].queue_free()
	_live.clear()
	_wait.clear()
	_at = Vector2(1e9, 1e9)
	if REACH[level] > 0.0 and _index.is_empty():
		_open()
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("full", FULL[level])
		m.set_shader_parameter("reach", REACH[level])


func _open() -> void:
	_f = FileAccess.open(FILE, FileAccess.READ)
	if _f == null or _f.get_buffer(4).get_string_from_ascii() != "GRAS":
		return
	var n := _f.get_32()
	var b := _f.get_buffer(n * 20)
	_start = 8 + n * 20
	for i in n:
		var k := Vector2i(roundi(b.decode_s32(i * 20) / CELL), roundi(b.decode_s32(i * 20 + 4) / CELL))
		if not _index.has(k):
			_index[k] = []
		_index[k].append([b.decode_s32(i * 20 + 8), b.decode_s32(i * 20 + 12), b.decode_float(i * 20 + 16)])
	_mesh = [_blades(BLADES, 2), _blades(int(BLADES * A_MOST), 1), _blades(int(BLADES * A_FAR), 1)]


## a square metre of blades; every beginning of the list is spread evenly over it
func _blades(n: int, joints: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ed := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in n:
		var root := Vector2(fposmod(0.5 + 0.7548776662 * i, 1.0), fposmod(0.5 + 0.5698402910 * i, 1.0))
		var turn := r.randf()
		var big := r.randf()
		var first := v.size()
		for j in joints:
			for s in [-0.5, 0.5]:
				v.append(Vector3(s, 0.3 * (i % 2), s))
				uv.append(root)
				ed.append(Vector2(s * 2.0, 0))
				c.append(Color(float(j) / joints * 0.9, float(i) / BLADES, turn, big))
		v.append(Vector3(0, 0.3, 0))
		uv.append(root)
		ed.append(Vector2.ZERO)
		c.append(Color(1.0, float(i) / BLADES, turn, big))
		for j in joints - 1:
			ix.append_array([first + j * 2, first + j * 2 + 1, first + j * 2 + 2, first + j * 2 + 1, first + j * 2 + 3, first + j * 2 + 2])
		var l := first + (joints - 1) * 2
		ix.append_array([l, l + 1, l + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = ed
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _material(x: float, z: float) -> ShaderMaterial:
	var there := z < -4800.0
	var of: ShaderMaterial = shirin if there else _city._sheet_at(x, z).ground
	if not _mats.has(of):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/shr_grass.gdshader" if there else "res://shaders/sam_grass.gdshader")
		for p: Dictionary in m.shader.get_shader_uniform_list():
			var v: Variant = of.get_shader_parameter(p.name)
			if v != null:
				m.set_shader_parameter(p.name, v)
		m.set_shader_parameter("full", FULL[level])
		m.set_shader_parameter("reach", REACH[level])
		_city.adopt(m, true)
		_mats[of] = m
	return _mats[of]


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if REACH[level] <= 0.0 or cam == null or _index.is_empty() or not is_visible_in_tree():
		return
	var p := Vector2(cam.global_position.x, cam.global_position.z)
	if p.distance_squared_to(_at) > 4.0:
		_at = p
		_look()
	var till := Time.get_ticks_usec() + 1200
	while not _wait.is_empty():
		_grow(_wait.pop_front())
		if not at_once and Time.get_ticks_usec() > till:
			break


func _far(k: Vector2i) -> float:
	var c := Vector2(k) * CELL
	return _at.distance_to(_at.clamp(c, c + Vector2(CELL, CELL)))


func _look() -> void:
	var r: float = REACH[level]
	for k: Vector2i in _live.keys():
		var d := _far(k)
		if d > r + 12.0:
			_live[k].queue_free()
			_live.erase(k)
		else:
			_shape(_live[k], d)
	_wait.clear()
	var a := Vector2i(((_at - Vector2(r, r)) / CELL).floor())
	var b := Vector2i(((_at + Vector2(r, r)) / CELL).floor())
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var k := Vector2i(x, z)
			if _index.has(k) and not _live.has(k) and _far(k) < r and (shirin or z * CELL > -4800.0):
				_wait.append(k)
	_wait.sort_custom(func(m: Vector2i, n: Vector2i) -> bool: return _far(m) < _far(n))


func _shape(mi: MultiMeshInstance3D, d: float) -> void:
	var f: float = FULL[level]
	var l := 0 if d < f / pow(A_MOST, 1.0 / 1.5) else 1 if d < f / pow(A_FAR, 1.0 / 1.5) else 2
	if mi.multimesh.mesh != _mesh[l]:
		mi.multimesh.mesh = _mesh[l]


func _grow(k: Vector2i) -> void:
	var n := 0
	for s: Array in _index[k]:
		n += s[1]
	var buf := PackedFloat32Array()
	buf.resize(n * 20)                              # (colours too, though all white: without them the light renderer loses its place)
	var o := 0
	var base: float = _index[k][0][2]
	for s: Array in _index[k]:
		_f.seek(_start + int(s[0]) * 8)
		var b := _f.get_buffer(int(s[1]) * 8)
		for i in range(0, b.size(), 8):
			var x := b[i]
			buf[o] = 1.0
			buf[o + 3] = (x & 127) + 0.5
			buf[o + 4] = b.decode_s8(i + 6) / 127.0
			buf[o + 5] = 1.0
			buf[o + 6] = b.decode_s8(i + 7) / 127.0
			buf[o + 7] = b.decode_u16(i + 4) / 500.0 + s[2] - base
			buf[o + 10] = 1.0
			buf[o + 11] = b[i + 1] + 0.5
			buf[o + 12] = 1.0
			buf[o + 13] = 1.0
			buf[o + 14] = 1.0
			buf[o + 15] = 1.0
			buf[o + 16] = b[i + 2]
			buf[o + 17] = b[i + 3]
			buf[o + 18] = x >> 7
			o += 20
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _mesh[2]
	mm.instance_count = n
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = Vector3(k.x * CELL, base, k.y * CELL)
	mi.material_override = _material((k.x + 0.5) * CELL, (k.y + 0.5) * CELL)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.set_meta("keep", true)
	_shape(mi, _far(k))
	add_child(mi)
	_live[k] = mi
