extends Node3D
## Gate of the separate crash-test zone, at the west end of Firdavsiy street. Tracks the player only, not
## passing AI traffic. Crossing is swept so fast cars cannot skip the line.
const SPAN := 6.55
const REARM := 2.6
var _previous := Vector3.INF
var _armed := false

static func crossed(from: Vector3, to: Vector3) -> bool:
	if from.z <= 0.0 or to.z > 0.0:
		return false
	var f := from.z / (from.z - to.z)
	var at := from.lerp(to, f)
	return absf(at.x) <= SPAN and at.y >= -0.85 and at.y <= 3.8

func reset_tracking() -> void:
	_previous = Vector3.INF
	_armed = false

func track(world: Vector3) -> bool:
	var next := to_local(world)
	var result := _armed and _previous.is_finite() and _previous.distance_to(next) < 42.0 and crossed(_previous, next)
	if result:
		_armed = false
	elif next.z >= REARM:
		_armed = true
	elif next.z < -2.0:
		_armed = false
	_previous = next
	return result

func _ready() -> void:
	var wall := _mat(Color("303b45"), 0.18, 0.8)
	var trim := _mat(Color("566476"), 0.63, 0.5)
	var panel := _mat(Color("101c2b"), 0.25, 0.62)
	var amber := _mat(Color("de9b39"), 0.34, 0.64)
	var warm := _mat(Color("ffd58a"), 0.05, 0.43, 1.1)
	var road := _mat(Color("38434a"), 0.03, 0.89)
	var stripe := _mat(Color("dda851"), 0.04, 0.72)
	for side in [-1.0, 1.0]:
		var x: float = 7.12 * side
		_box(Vector3(x, 0.45, 0.0), Vector3(1.44, 0.9, 1.58), wall, true)
		_box(Vector3(x, 2.5, 0.0), Vector3(0.78, 4.8, 0.92), trim, true)
		_box(Vector3(x, 2.75, 0.47), Vector3(0.66, 3.7, 0.077), panel)
		_box(Vector3(x + side * 0.22, 2.61, 0.532), Vector3(0.073, 3.25, 0.042), warm)
		_box(Vector3(x, 5.04, 0.0), Vector3(1.00, 0.36, 1.1), trim)
		for j in 3:
			_box(Vector3(x, 0.50 + float(j) * 0.14, 0.81), Vector3(1.13, 0.064, 0.035), amber)
	_box(Vector3(0.0, 4.88, 0.0), Vector3(14.7, 0.58, 0.85), trim)
	_box(Vector3(0.0, 5.15, 0.40), Vector3(10.0, 1.32, 0.23), panel)
	_box(Vector3(0.0, 4.48, 0.53), Vector3(10.0, 0.052, 0.045), warm)
	_box(Vector3(0.0, 5.82, 0.54), Vector3(10.0, 0.047, 0.045), amber)
	_sign("AVTOPOLIGON", Vector3(0.0, 5.35, 0.56), 0.016, 56, Color("fff0cc"))
	_sign("Q I R O L    /    C R A S H   T E S T", Vector3(0.0, 4.91, 0.56), 0.012, 24, Color("d9a454"))
	# Ground graphics lie on the level road before it, with no raised collision.
	for lane in range(-5, 6):
		_panel(Vector2(float(lane) * 1.12, 0.03), Vector2(0.72,0.36), stripe, 0.018)
	for side in [-1.0,1.0]:
		for idx in 4:
			_panel(Vector2(side * 5.92, 1.5 + 2.4 * idx), Vector2(0.13,1.3), stripe, 0.016)
	_panel(Vector2(0.0,0.35),Vector2(12.7, 6.7),road,0.010)
	_finish()

func build_facility() -> void:
	var campus := preload("res://scripts/crash_facility.gd").new()
	add_child(campus)


func _mat(col: Color, metal: float, rough: float, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

## v117: boxes and road paint are gathered per material and drawn as one mesh each (_finish), not one by one
var _kit := {}

func _tool(mat: Material) -> SurfaceTool:
	if not _kit.has(mat):
		_kit[mat] = SurfaceTool.new()
		(_kit[mat] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	return _kit[mat]

func _finish() -> void:
	var am := ArrayMesh.new()
	for mat in _kit:
		(_kit[mat] as SurfaceTool).commit(am)
		am.surface_set_material(am.get_surface_count() - 1, mat)
	_kit.clear()
	var item := MeshInstance3D.new()
	item.mesh = am
	add_child(item)

func _box(at: Vector3, size: Vector3, mat: Material, solid := false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_tool(mat).append_from(mesh, 0, Transform3D(Basis(), at))
	if solid:
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		body.position = at
		add_child(body)

func _sign(value: String, at: Vector3, px: float, font: int, color: Color) -> void:
	# raised letters, lit from within
	var t := TextMesh.new()
	t.text = value
	t.font = preload("res://fonts/Montserrat-ExtraBold.ttf")
	t.font_size = font
	t.pixel_size = px * 0.92
	t.depth = 0.07
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.45
	t.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.position = at
	add_child(mi)

func _panel(p: Vector2, sz: Vector2, mat: Material, height: float) -> void:
	var st := _tool(mat)
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]
	for i in [0,1,2,1,3,2]:
		var at: Vector2 = p + (corners[i] as Vector2) * sz * 0.5
		var y := 0.0           # the road is level before the gate (City._way_out)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(at.x,y+height,at.y))
