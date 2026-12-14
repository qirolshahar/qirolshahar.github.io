extends RefCounted
## Alarm beacons and bells: proper little 3D fittings, there all the time and dark until the alarm goes. A beacon is a
## metal base, a red glass dome and a mirror inside it that spins round a bright lamp; a bell is a red dome with a
## hammer that shakes while it rings.

static var _m_metal: StandardMaterial3D
static var _m_chrome: StandardMaterial3D
static var _m_glass_off: StandardMaterial3D
static var _m_glass_on: StandardMaterial3D
static var _m_lamp_off: StandardMaterial3D
static var _m_lamp_on: StandardMaterial3D
static var _m_bell: StandardMaterial3D
static var _m_halo: StandardMaterial3D
static var _meshes := {}


static func _mats() -> void:
	if _m_metal:
		return
	_m_metal = StandardMaterial3D.new()
	_m_metal.albedo_color = Color(0.16, 0.17, 0.18)
	_m_metal.metallic = 0.8
	_m_metal.roughness = 0.4
	_m_chrome = StandardMaterial3D.new()
	_m_chrome.albedo_color = Color(0.85, 0.86, 0.88)
	_m_chrome.metallic = 1.0
	_m_chrome.roughness = 0.12
	_m_chrome.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m_glass_off = StandardMaterial3D.new()
	_m_glass_off.albedo_color = Color(0.55, 0.05, 0.04, 0.82)
	_m_glass_off.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_m_glass_off.roughness = 0.08
	_m_glass_off.metallic_specular = 0.9
	_m_glass_on = StandardMaterial3D.new()
	_m_glass_on.albedo_color = Color(1.0, 0.18, 0.12, 0.9)
	_m_glass_on.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_m_glass_on.roughness = 0.08
	_m_glass_on.emission_enabled = true
	_m_glass_on.emission = Color(1.0, 0.1, 0.06)
	_m_glass_on.emission_energy_multiplier = 2.0
	_m_lamp_off = StandardMaterial3D.new()
	_m_lamp_off.albedo_color = Color(0.5, 0.45, 0.4)
	_m_lamp_off.roughness = 0.3
	_m_lamp_on = StandardMaterial3D.new()
	_m_lamp_on.albedo_color = Color(1.0, 0.9, 0.8)
	_m_lamp_on.emission_enabled = true
	_m_lamp_on.emission = Color(1.0, 0.55, 0.4)
	_m_lamp_on.emission_energy_multiplier = 6.0
	_m_lamp_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_m_bell = StandardMaterial3D.new()
	_m_bell.albedo_color = Color(0.72, 0.05, 0.04)
	_m_bell.metallic = 0.35
	_m_bell.roughness = 0.25
	_m_halo = StandardMaterial3D.new()
	_m_halo.albedo_color = Color(1.0, 0.15, 0.08, 0.55)
	_m_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_m_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_m_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_m_halo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_m_halo.no_depth_test = false
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_m_halo.albedo_texture = gt
	var base := CylinderMesh.new()
	base.top_radius = 0.075
	base.bottom_radius = 0.09
	base.height = 0.05
	base.radial_segments = 20
	base.rings = 1
	_meshes.base = base
	var collar := CylinderMesh.new()
	collar.top_radius = 0.07
	collar.bottom_radius = 0.07
	collar.height = 0.08
	collar.radial_segments = 20
	collar.rings = 1
	_meshes.collar = collar
	var dome := SphereMesh.new()
	dome.radius = 0.07
	dome.height = 0.07
	dome.is_hemisphere = true
	dome.radial_segments = 20
	dome.rings = 6
	_meshes.dome = dome
	var lamp := CylinderMesh.new()
	lamp.top_radius = 0.018
	lamp.bottom_radius = 0.018
	lamp.height = 0.07
	lamp.radial_segments = 8
	lamp.rings = 1
	_meshes.lamp = lamp
	# the mirror: a curved half shell behind the lamp
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 8
	for k in seg:
		var a0 := PI * 0.5 + PI * k / seg
		var a1 := PI * 0.5 + PI * (k + 1) / seg
		var p0 := Vector3(cos(a0) * 0.05, -0.04, sin(a0) * 0.05)
		var p1 := Vector3(cos(a1) * 0.05, -0.04, sin(a1) * 0.05)
		var q0 := p0 + Vector3(0, 0.085, 0)
		var q1 := p1 + Vector3(0, 0.085, 0)
		for v in [p0, q0, q1, p0, q1, p1]:
			st.set_normal(-Vector3((v as Vector3).x, 0, (v as Vector3).z).normalized())
			st.add_vertex(v)
	_meshes.mirror = st.commit()
	var arm := BoxMesh.new()
	arm.size = Vector3(0.05, 0.035, 0.16)
	_meshes.arm = arm
	var bell := SphereMesh.new()
	bell.radius = 0.15
	bell.height = 0.09
	bell.is_hemisphere = true
	bell.radial_segments = 24
	bell.rings = 6
	_meshes.bell = bell
	var plate := CylinderMesh.new()
	plate.top_radius = 0.09
	plate.bottom_radius = 0.09
	plate.height = 0.04
	plate.radial_segments = 16
	plate.rings = 1
	_meshes.plate = plate
	var bolt := SphereMesh.new()
	bolt.radius = 0.022
	bolt.height = 0.044
	bolt.radial_segments = 8
	bolt.rings = 4
	_meshes.bolt = bolt
	var halo := QuadMesh.new()
	halo.size = Vector2(0.9, 0.9)
	_meshes.halo = halo


static func _mi(mesh: Mesh, mat: Material, at: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	parent.add_child(mi)
	return mi


## a beacon at local pos (its base there, standing up). out: the way the wall faces, to hang it out from the wall on
## a short arm, or ZERO to stand it on whatever is under it. Returns what the alarm drives.
static func beacon(root: Node3D, pos: Vector3, out: Vector3) -> Dictionary:
	_mats()
	var n := Node3D.new()
	n.position = pos
	root.add_child(n)
	var at := Vector3.ZERO
	if out != Vector3.ZERO:
		# a wall plate and an arm out to where the beacon stands
		var arm := _mi(_meshes.arm, _m_metal, out * 0.08 + Vector3(0, -0.03, 0), n)
		arm.basis = Basis.looking_at(-out, Vector3.UP)
		at = out * 0.15 + Vector3(0, -0.01, 0)
	_mi(_meshes.base, _m_metal, at + Vector3(0, 0.025, 0), n)
	var collar := _mi(_meshes.collar, _m_glass_off, at + Vector3(0, 0.09, 0), n)
	var dome := _mi(_meshes.dome, _m_glass_off, at + Vector3(0, 0.13, 0), n)
	var lamp := _mi(_meshes.lamp, _m_lamp_off, at + Vector3(0, 0.1, 0), n)
	var spin := Node3D.new()
	spin.position = at + Vector3(0, 0.1, 0)
	n.add_child(spin)
	_mi(_meshes.mirror, _m_chrome, Vector3.ZERO, spin)
	var halo := _mi(_meshes.halo, _m_halo, at + Vector3(0, 0.12, 0), n)
	halo.visible = false
	return {"node": n, "glass": [collar, dome], "lamp": lamp, "spin": spin, "halo": halo}


## a round alarm bell on a wall at local pos, facing out
static func bell(root: Node3D, pos: Vector3, out: Vector3) -> Dictionary:
	_mats()
	var n := Node3D.new()
	n.position = pos
	n.basis = Basis.looking_at(out, Vector3.UP) * Basis(Vector3.RIGHT, -PI * 0.5)
	root.add_child(n)
	# after the turn local +Y points out of the wall
	_mi(_meshes.plate, _m_metal, Vector3(0, 0.02, 0), n)
	_mi(_meshes.bell, _m_bell, Vector3(0, 0.04, 0), n)
	_mi(_meshes.bolt, _m_chrome, Vector3(0, 0.135, 0), n)
	var hammer := Node3D.new()
	hammer.position = Vector3(0, 0.05, -0.17)
	n.add_child(hammer)
	var stem := _mi(_meshes.lamp, _m_chrome, Vector3(0, 0.0, 0.035), hammer)
	stem.basis = Basis(Vector3.RIGHT, PI * 0.5)
	_mi(_meshes.bolt, _m_chrome, Vector3(0, 0.0, 0.075), hammer)
	return {"node": n, "hammer": hammer}


## each frame: on or off, t a running clock
static func drive(beacons: Array, bells: Array, on: bool, t: float, dt: float) -> void:
	_mats()
	var glass: Material = _m_glass_on if on else _m_glass_off
	var lamp: Material = _m_lamp_on if on else _m_lamp_off
	var pulse := 0.5 + 0.5 * sin(t * TAU * 1.6)
	if on:
		_m_glass_on.emission_energy_multiplier = 1.2 + 2.6 * pulse
		_m_halo.albedo_color.a = 0.2 + 0.5 * pulse
	for b in beacons:
		for g in b.glass:
			(g as GeometryInstance3D).material_override = glass
		(b.lamp as GeometryInstance3D).material_override = lamp
		(b.halo as Node3D).visible = on
		if on:
			(b.spin as Node3D).rotation.y += dt * TAU * 1.6
	for bl in bells:
		(bl.hammer as Node3D).rotation.x = sin(t * 90.0) * 0.18 if on else 0.0
