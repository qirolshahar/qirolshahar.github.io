class_name BakedRoom
extends Node3D
## A room from Blender (models/rooms/NAME): loaded when someone comes near its building and let go again far away. It hangs
## under the building's own node, so its frame is the building's. tools/rooms holds the scripts that make it.

const DIR := "res://models/rooms/"
const NEAR := 75.0             ## metres from the building's middle at which its inside is fetched
const FAR := 130.0             ## and at which it is let go
static var hold := false      ## the eye only passes by (a look at every room while loading): nothing is fetched for it
const SEEN := 60.0             ## it is drawn within this distance (through the windows)

static var all: Array[BakedRoom] = []
static var _day := Vector3.ONE        ## strength and colour of the daylight; 1 = a clear noon
static var expo := 0.52                ## the engine's exposure now; the rooms' surfaces undo it
static var _dark := 0.0               ## 1: evening, the lamps are lit

var kind := ""
var data: RoomData
var mats: Array[ShaderMaterial] = []
var ready_ := false
var _paths: PackedStringArray = []
var _asked := false
var _box := AABB()
var _step := 0


static func has(name_: String) -> bool:
	return ResourceLoader.exists(DIR + name_ + ".res")


static func add(under: Node3D, name_: String, half: Vector3) -> BakedRoom:
	var r := BakedRoom.new()
	r.kind = name_
	r.name = "Baked"
	r._box = AABB(Vector3(-half.x, -1.0, -half.z), Vector3(half.x * 2.0, half.y + 2.0, half.z * 2.0))
	under.add_child(r)
	all.append(r)
	return r


func _exit_tree() -> void:
	all.erase(self)


## the hour, told once a frame by the day and night: what the open sky and the sun give now
static func hour(sun: Color, sky: Color) -> void:
	var s := Vector3(sun.r, sun.g, sun.b) * 0.55 + Vector3(sky.r, sky.g, sky.b)
	var noon := Vector3(0.93, 0.88, 0.84)
	var k := s.dot(Vector3(0.3, 0.55, 0.15)) / noon.dot(Vector3(0.3, 0.55, 0.15))
	var hue := (s / noon) / maxf(k, 0.0001)
	_day = Vector3.ONE.lerp(hue, 0.55) * k
	_dark = 1.0 - smoothstep(0.22, 0.55, k)


func distance(p: Vector3) -> float:
	var l := to_local(p)
	return l.distance_to(l.clamp(_box.position, _box.end))


## how far inside a room a point is: 0 at its walls and outdoors, 1 a step further in
static func within(p: Vector3) -> float:
	var k := 0.0
	for r in all:
		if not r.ready_ or not r.visible:
			continue
		var l := (r.to_local(p) - r._box.get_center()).abs()
		var d := r._box.size * 0.5 - l
		k = maxf(k, smoothstep(0.0, 1.2, minf(d.x, minf(d.y, d.z))))
	return k


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := distance(cam.global_position)
	if data == null:
		# (v166: what was asked for is taken in even when the eye has gone again, and then let go below: 250 MB of it stayed)
		if _asked or d < (Phone.ROOM_NEAR if Phone.on() else NEAR) and not hold:
			_fetch()
		return
	if d > (Phone.ROOM_FAR if Phone.on() else FAR):
		_drop()
		return
	visible = d < SEEN
	if not ready_:
		_build()
	elif visible:
		_light()


## everything at once, for pictures and tests
func now() -> void:
	while not ready_:
		if data == null:
			_fetch()
			if data == null:
				OS.delay_msec(5)
		else:
			_build()
	_light()


func _fetch() -> void:
	if not _asked:
		_asked = true
		_paths = PackedStringArray([DIR + kind + ".res", DIR + kind + "_t.webp", DIR + kind + "_n.webp"])
		for p in _paths:
			ResourceLoader.load_threaded_request(p, "", false, ResourceLoader.CACHE_MODE_REUSE)
		return
	for p in _paths:
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if st != ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			return
	data = ResourceLoader.load_threaded_get(_paths[0]) as RoomData
	_step = 0
	mats.clear()
	var shared := {"tex": ResourceLoader.load_threaded_get(_paths[1]), "rel": ResourceLoader.load_threaded_get(_paths[2])}
	for n in ["flat", "solid", "leaf", "glass"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/room_%s.gdshader" % n)
		for k in shared:
			m.set_shader_parameter(k, shared[k])
		mats.append(m)
	var lo := PackedVector3Array()
	var hi := PackedVector3Array()
	var eye := PackedVector3Array()
	for z: Dictionary in data.more.zones:
		lo.append(Vector3(z.lo[0], z.lo[1], z.lo[2]))
		hi.append(Vector3(z.hi[0], z.hi[1], z.hi[2]))
		eye.append(Vector3(z.eye[0], z.eye[1], z.eye[2]))
	for a: PackedVector3Array in [lo, hi, eye]:
		a.resize(14)
	_tell(&"zone_lo", lo)
	_tell(&"zone_hi", hi)
	_tell(&"zone_eye", eye)


func _tell(k: StringName, v: Variant) -> void:
	for m in mats:
		m.set_shader_parameter(k, v)


## the light is packed the way a computer's graphics read it as it is (BC6H); phones cannot, and get it unpacked
static func _fit(im: Image) -> Image:
	if im.get_format() != Image.FORMAT_BPTC_RGBFU or RenderingServer.has_os_feature("bptc"):
		return im
	im = im.duplicate() as Image
	im.decompress()
	im.convert(Image.FORMAT_RGBE9995)
	return im


## a piece a frame, so that nothing stutters on the way to the door
func _build() -> void:
	match _step:
		0:
			mats[0].set_shader_parameter("light_day", ImageTexture.create_from_image(_fit(data.light[0])))
		1:
			mats[0].set_shader_parameter("light_lamp", ImageTexture.create_from_image(_fit(data.light[1])))
		2:
			for i in 2:
				var t := Texture2DArray.new()
				var of: Array[Image] = []
				for q in (data.refl_day if i == 0 else data.refl_lamp):
					of.append(_fit(q))
				t.create_from_images(of)
				_tell([&"refl_day", &"refl_lamp"][i], t)
			data.light.clear()
			data.refl_day.clear()
			data.refl_lamp.clear()
		_:
			var i := _step - 3
			if i >= data.meshes.size():
				ready_ = true
				_wear()
				_light()
				return
			var mi := MeshInstance3D.new()
			mi.mesh = data.meshes[i]
			var k := "LVCA".find(data.kinds[i])
			mi.material_override = mats[k]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.set_meta("keep", true)
			mi.set_meta("shell", true)
			mi.set_meta("zone", data.zones[i])
			add_child(mi)
	_step += 1


## what the game itself puts in the room and moves (the vault's door, the lift, the doors) takes the room's light too
var _worn: Array = []


func _wear() -> void:
	var kit := StreetKit.kit_mat()
	var clear := StreetKit.mat("glass")
	var pair: Array[ShaderMaterial] = []
	for n in ["", "_glass"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/room_thing%s.gdshader" % n)
		for k: StringName in [&"refl_day", &"refl_lamp", &"zone_lo", &"zone_hi", &"zone_eye"]:
			m.set_shader_parameter(k, mats[0].get_shader_parameter(k))
		m.set_shader_parameter(&"to_room", Projection(global_transform.affine_inverse()))
		pair.append(m)
	mats.append_array(pair)
	var inner := AABB(_box.position, _box.size).grow(-0.35)
	for g: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false):
		if g.get_parent() == self or g.mesh == null or not inner.has_point(to_local(g.global_position)):
			continue
		for i in g.mesh.get_surface_count():
			var was := g.mesh.surface_get_material(i)
			if was == kit or was == clear:
				g.set_surface_override_material(i, pair[0 if was == kit else 1])
				_worn.append([g, i])


func _drop() -> void:
	for w: Array in _worn:
		if is_instance_valid(w[0]):
			(w[0] as MeshInstance3D).set_surface_override_material(w[1], null)
	_worn.clear()
	for ch in get_children():
		ch.queue_free()
	data = null
	mats.clear()
	ready_ = false
	_asked = false


## the eye gets used to a room: by day to what its windows let in, in the evening to its lamps
func _light() -> void:
	var typ: Array = data.more.typ
	var day := _day * (0.42 / maxf(float(typ[0]), 0.01))
	# the eye makes up for part of a dull sky
	day *= pow(clampf(_day.y, 0.02, 1.0), -0.35)
	_tell(&"day_k", day)
	_tell(&"expo", expo)
	_tell(&"lamp_k", Vector3.ONE * (0.40 / maxf(float(typ[1]), 0.01) * _dark))
	_tell(&"typ", lerpf(0.42, 0.40, _dark))


## where people stand (world), for the soft shade under them
static func people(at: Array) -> void:
	for r in all:
		if not r.ready_ or not r.visible:
			continue
		var f := []
		for p: Vector3 in at:
			var l := r.to_local(p)
			f.append(Vector4(l.x, l.y, l.z, 0.34))
		f.resize(6)
		for i in 6:
			if f[i] == null:
				f[i] = Vector4.ZERO
		r._tell(&"feet", f)
