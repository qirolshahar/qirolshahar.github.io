class_name BldGen
extends RefCounted
## Procedural city blocks with real 3D facades: the mass is a box whose wall material paints the window grid for the
## distance, and near the camera every window is a 3D module (projecting frame, sill, deep glass with a fake room
## behind it), with balconies, shopfronts under awnings, floor bands, corner pilasters, a parapet and roof plant.
## Everything is instanced (MultiMesh per style and area), so a street of tower blocks costs a few dozen draws.

var DETAIL_RANGE := 140.0     ## 3D windows/balconies are drawn up to here; further away the wall paints them

## Styles. Colours are sRGB. bay: window spacing, win: window w/h, sill: height of the sill above the floor.
const STYLES := {
	"modern": {"kind": 0.0, "floor": 3.1, "ground": 4.6, "bay": 3.6, "win": Vector2(1.8, 1.75), "sill": 0.85,
		"frame": Color("2b2d30"), "frame_w": 0.09, "balcony": 0.45, "rail": "glass", "band": true, "pilaster": false,
		"walls": ["d9d2c4", "cbbfa9", "b98a72", "a9adab", "b4ad9a", "c49a7e", "d2c6a6", "e2ddd3", "a39d96", "bfc3c4"],
		"trim": ["f4f1ea", "3a3d42", "f4f1ea"]},
	"classic": {"kind": 0.0, "floor": 3.4, "ground": 4.8, "bay": 3.3, "win": Vector2(1.25, 2.05), "sill": 0.7,
		"frame": Color("f2efe8"), "frame_w": 0.16, "balcony": 0.22, "rail": "iron", "band": true, "pilaster": true,
		"walls": ["e6d8bd", "efe2c4", "e9cfa9", "dcc6a8", "e8d3c8", "d8d2c4", "f0e6cc", "cfd8d2"],
		"trim": ["f5f0e4", "efe7d6"]},
	"brick": {"kind": 0.33, "floor": 3.6, "ground": 4.8, "bay": 3.8, "win": Vector2(2.1, 2.3), "sill": 0.7,
		"frame": Color("1d1f22"), "frame_w": 0.08, "balcony": 0.0, "rail": "iron", "band": true, "pilaster": false,
		"walls": ["9a4a36", "8a3f2e", "a65a3f", "7a4434", "b06a4e"],
		"trim": ["d9d2c3", "cfc8b8"]},
	"office": {"kind": 0.66, "floor": 3.7, "ground": 5.2, "bay": 1.9, "win": Vector2(1.78, 2.7), "sill": 0.35,
		"frame": Color("a7adb3"), "frame_w": 0.06, "balcony": 0.0, "rail": "glass", "band": false, "pilaster": false,
		"walls": ["5d7486", "6f8a8f", "8a929c", "4f6a7d", "7d8f86", "a3a9ae", "c2b8a8", "3f5566"],
		"trim": ["b9c0c6", "8e969d"]},
	"fins": {"kind": 0.0, "floor": 3.3, "ground": 5.0, "bay": 2.6, "win": Vector2(1.9, 2.35), "sill": 0.45,
		"frame": Color("4a3a2c"), "frame_w": 0.07, "balcony": 0.0, "rail": "glass", "band": false, "pilaster": true,
		"walls": ["f2ede4", "e3d5c0", "d8d0c6", "c9c2b8"],
		"trim": ["b8643c", "9c6b43", "c7a37a", "6e7f63", "3f4b5c"]},
	"uzbek": {"kind": 0.0, "floor": 3.25, "ground": 5.0, "bay": 3.15, "win": Vector2(1.55, 2.0), "sill": 0.65,
		"frame": Color("31576a"), "frame_w": 0.13, "balcony": 0.18, "rail": "iron", "band": true, "pilaster": true,
		"walls": ["e8dcc6", "d9c8aa", "f0e6d2", "c9b99c", "e2d6c0"],
		"trim": ["1d7183", "c39a52", "28586b", "efe4d0"]},
}
const ZONE_STYLES := {
	"down": ["office", "office", "fins", "modern", "office", "brick", "uzbek"],
	"mid": ["modern", "classic", "brick", "fins", "modern", "office", "uzbek", "uzbek"],
	"out": ["modern", "classic", "modern", "classic", "brick", "modern", "uzbek"],
}
const FLOORS := {"down": Vector2i(14, 26), "mid": Vector2i(7, 13), "out": Vector2i(4, 8)}

var city: Node3D
var light := false
var night := 0.0
var _walls := {}      ## "style|chunk" -> Array of [Transform3D, Color custom]
var _mods := {}       ## "style|module|chunk" -> Array of [Transform3D, Color custom]
var _mesh := {}       ## "style|module" -> Mesh
var _wall_mat := {}   ## style -> ShaderMaterial
var _mod_mat: ShaderMaterial
var _unit_box: ArrayMesh
var bodies: StaticBody3D


func _init(c: Node3D, is_light: bool) -> void:
	city = c
	light = is_light
	if light:
		DETAIL_RANGE = 105.0
	bodies = StaticBody3D.new()
	city.add_child(bodies)
	_unit_box = _box_mesh()


static func _lin(hex: String) -> Color:
	return Color(hex).srgb_to_linear()


## pulls a colour towards its own grey by amount and scales its brightness
static func _muted(c: Color, amount: float, bright: float) -> Color:
	var g := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	return Color(lerpf(c.r, g, amount) * bright, lerpf(c.g, g, amount) * bright, lerpf(c.b, g, amount) * bright)


# ---------------------------------------------------------------- one building
## x0..x1, z0..z1: the lot; zone: down / mid / out; seed: the lot's random seed
func building(x0: float, z0: float, x1: float, z1: float, zone: String, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var styles: Array = ZONE_STYLES.get(zone, ZONE_STYLES.out)
	var sname: String = styles[rng.randi() % styles.size()]
	var st: Dictionary = STYLES[sname]
	var fr: Vector2i = FLOORS.get(zone, FLOORS.out)
	var floors := rng.randi_range(fr.x, fr.y)
	if sname == "classic" or sname == "uzbek":
		floors = mini(floors, 7)
	var fh: float = st.floor
	var gh: float = st.ground
	var bay: float = st.bay
	# footprint: whole bays plus a margin at each corner
	var W := x1 - x0 - 1.0
	var D := z1 - z0 - 1.0
	var nx := maxi(2, int((W - 1.2) / bay))
	var nz := maxi(2, int((D - 1.2) / bay))
	W = nx * bay + 1.2
	D = nz * bay + 1.2
	var H := gh + floors * fh + 0.35
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var base := Vector3(cx, City.SIDEWALK_H, cz)
	var chunk := _chunk(base, 2)
	# real facades are muted and slightly grimy: the colours are pulled towards grey and a touch darker
	var wall_col := _muted(_lin(st.walls[rng.randi() % st.walls.size()]), 0.3, 0.9)
	var trim_col := _muted(_lin(st.trim[rng.randi() % st.trim.size()]), 0.25, 0.92)
	var shops := true
	# the mass (kind 0.1: the wall paints windows where the 3D ones fade out)
	_wall(sname, chunk, base, Vector3(W, H, D), Color(wall_col.r, wall_col.g, wall_col.b, 0.1))
	# ground floor plinth in trim colour, a little proud of the wall
	_wall(sname, chunk, base, Vector3(W + 0.16, 0.35, D + 0.16), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	# fascia over the shopfronts
	_wall(sname, chunk, base + Vector3(0, gh - 0.55, 0), Vector3(W + 0.2, 0.55, D + 0.2), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	# cornice and parapet
	_wall(sname, chunk, base + Vector3(0, H, 0), Vector3(W + 0.5, 0.35, D + 0.5), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	for s in [-1.0, 1.0]:
		_wall(sname, chunk, base + Vector3(s * (W / 2.0 - 0.1), H + 0.35, 0), Vector3(0.2, 0.9, D), Color(wall_col.r, wall_col.g, wall_col.b, 0.5))
		_wall(sname, chunk, base + Vector3(0, H + 0.35, s * (D / 2.0 - 0.1)), Vector3(W, 0.9, 0.2), Color(wall_col.r, wall_col.g, wall_col.b, 0.5))
	# roof: stair and lift housing, plant boxes
	var roof := Color(0.32, 0.32, 0.33, 0.9)
	_wall(sname, chunk, base + Vector3(rng.randf_range(-W, W) * 0.2, H + 0.35, rng.randf_range(-D, D) * 0.2), Vector3(4.0, 3.0, 3.2), roof)
	for k in rng.randi_range(2, 5):
		var p := base + Vector3(rng.randf_range(-W / 2 + 2, W / 2 - 2), H + 0.35, rng.randf_range(-D / 2 + 2, D / 2 - 2))
		_wall(sname, chunk, p, Vector3(rng.randf_range(1.2, 2.4), rng.randf_range(0.8, 1.5), rng.randf_range(1.0, 2.0)), Color(0.55, 0.56, 0.57, 0.9))
	# floor bands between storeys (only on lower styles: they are extra geometry)
	if st.band and floors <= 13:
		for k in range(1, floors + 1):
			var y := gh + k * fh - 0.12
			_wall(sname, chunk, base + Vector3(0, y, 0), Vector3(W + 0.14, 0.18, D + 0.14), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	# corner pilasters
	if st.pilaster:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_wall(sname, chunk, base + Vector3(sx * W / 2.0, gh, sz * D / 2.0), Vector3(0.7, H - gh, 0.7), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	# collision
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(W + 0.2, H + 1.3, D + 0.2)
	cs.shape = sh
	cs.position = base + Vector3(0, (H + 1.3) / 2.0, 0)
	bodies.add_child(cs)
	# occluder: a slightly smaller solid box, so whatever stands behind the building is not drawn at all
	var oc := OccluderInstance3D.new()
	var ob := BoxOccluder3D.new()
	ob.size = Vector3(maxf(W - 1.0, 1.0), maxf(H - 0.5, 1.0), maxf(D - 1.0, 1.0))
	oc.occluder = ob
	oc.position = base + Vector3(0, (H - 0.5) / 2.0, 0)
	city.add_child(oc)
	# facades: each side's frame (corner where u = 0, right along the wall, out of the wall)
	var mchunk := _chunk(base, 1)
	var faces := [
		[base + Vector3(-W / 2, 0, D / 2), Vector3(1, 0, 0), Vector3(0, 0, 1), W, nx],
		[base + Vector3(W / 2, 0, -D / 2), Vector3(-1, 0, 0), Vector3(0, 0, -1), W, nx],
		[base + Vector3(W / 2, 0, D / 2), Vector3(0, 0, -1), Vector3(1, 0, 0), D, nz],
		[base + Vector3(-W / 2, 0, -D / 2), Vector3(0, 0, 1), Vector3(-1, 0, 0), D, nz],
	]
	var awning := _lin(["c0392b", "1f6f8b", "2e8b57", "d35400", "7d3c98", "34495e", "b7950b", "a93226"][rng.randi() % 8])
	for f in faces:
		var corner: Vector3 = f[0]
		var right: Vector3 = f[1]
		var out: Vector3 = f[2]
		var fw: float = f[3]
		var n: int = f[4]
		var margin := (fw - n * bay) / 2.0
		var basis := Basis(right, Vector3.UP, out)
		for i in n:
			var u := margin + (i + 0.5) * bay
			var at := corner + right * u
			# ground floor: a shopfront every bay
			if shops:
				_mod(sname, "shop", mchunk, Transform3D(basis, at), Color(float(rng.randi() % 14) / 14.0, awning.r, awning.g, awning.b))
			# a balcony column on some bays, the same all the way up (as real blocks are)
			var bal: bool = st.balcony > 0.0 and (i % 2 == 1) and rng.randf() < st.balcony * 2.0
			for k in floors:
				var y := gh + k * fh
				var xf := Transform3D(basis, at + Vector3(0, y, 0))
				var cust := Color(rng.randf(), rng.randf(), 0, 0)
				if bal:
					_mod(sname, "door", mchunk, xf, cust)
					_mod(sname, "balcony", mchunk, xf, cust)
				else:
					_mod(sname, "window", mchunk, xf, cust)
			# vertical fins between bays
			if sname == "fins" and i > 0:
				var fx := corner + right * (margin + i * bay) + out * 0.25
				_wall(sname, chunk, fx + Vector3(0, gh, 0), (right.abs() * 0.18 + out.abs() * 0.5) + Vector3(0, H - gh, 0), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))


static func _chunk(p: Vector3, size: int) -> Vector2i:
	return Vector2i(int(floor((p.x - City.ORG) / (City.PITCH * size))), int(floor((p.z - City.ORG) / (City.PITCH * size))))


## a box of the wall material: base centre, size; custom: rgb colour (linear), a: 0.1 wall with windows, 0.5 trim,
## 0.9 roof plant
func _wall(sname: String, chunk: Vector2i, base: Vector3, size: Vector3, custom: Color) -> void:
	var key := "%s|%d|%d" % [sname, chunk.x, chunk.y]
	if not _walls.has(key):
		_walls[key] = []
	(_walls[key] as Array).append([Transform3D(Basis.from_scale(size), base), custom])


func _mod(sname: String, module: String, chunk: Vector2i, xf: Transform3D, custom: Color) -> void:
	var key := "%s|%s|%d|%d" % [sname, module, chunk.x, chunk.y]
	if not _mods.has(key):
		_mods[key] = []
	(_mods[key] as Array).append([xf, custom])


# ---------------------------------------------------------------- drawing
func flush(building_range: float) -> void:
	for key in _walls:
		var sname := String(key).get_slice("|", 0)
		_multimesh(_unit_box, _wall_material(sname), _walls[key], building_range)
	for key in _mods:
		var sname := String(key).get_slice("|", 0)
		var module := String(key).get_slice("|", 1)
		var mesh := _module(sname, module)
		if mesh:
			_multimesh(mesh, _module_material(), _mods[key], DETAIL_RANGE if module != "shop" else DETAIL_RANGE * 1.3)
	_walls.clear()
	_mods.clear()


func _multimesh(mesh: Mesh, mat: Material, items: Array, range_end: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		mm.set_instance_custom_data(i, items[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_end = range_end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	city.add_child(mmi)


func _wall_material(sname: String) -> ShaderMaterial:
	if _wall_mat.has(sname):
		return _wall_mat[sname]
	var st: Dictionary = STYLES[sname]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bld_wall.gdshader")
	m.set_shader_parameter("kind", st.kind)
	m.set_shader_parameter("floor_h", st.floor)
	m.set_shader_parameter("ground_h", st.ground)
	m.set_shader_parameter("bay", st.bay)
	m.set_shader_parameter("win", st.win)
	m.set_shader_parameter("sill", st.sill)
	m.set_shader_parameter("frame_col", (st.frame as Color).srgb_to_linear())
	m.set_shader_parameter("detail_range", DETAIL_RANGE)
	# Real photographed facade PBR sets are staged by tools/prep.mjs from the HD asset pack.
	# Each family gets a matching colour, emission and tangent-space normal map.
	var facade_sets := {
		"uzbek": ["uz0", "uz1"], "classic": ["f1", "f2"],
		"modern": ["gl0", "gl1"], "office": ["of5", "of6"],
		"brick": ["bk0", "rs0"], "fins": ["tc0", "lf0"]
	}
	var variants: Array = facade_sets.get(sname, ["uz0"])
	var variant: String = variants[absi(sname.hash()) % variants.size()]
	var albedo := load("res://assets/tex/" + variant + "_c.jpg") as Texture2D
	var emission := load("res://assets/tex/" + variant + "_e.jpg") as Texture2D
	var normal := load("res://assets/tex/" + variant + "_n.jpg") as Texture2D
	if albedo:
		m.set_shader_parameter("facade_albedo", albedo)
		m.set_shader_parameter("use_facade_texture", true)
	if emission:
		m.set_shader_parameter("facade_emission", emission)
	if normal:
		m.set_shader_parameter("facade_normal", normal)
	_wall_mat[sname] = m
	return m


func _module_material() -> ShaderMaterial:
	if _mod_mat == null:
		_mod_mat = ShaderMaterial.new()
		_mod_mat.shader = load("res://shaders/bld_module.gdshader")
		var shop := load("res://assets/tex/shops_c.jpg") as Texture2D
		var shop_e := load("res://assets/tex/shops_e.jpg") as Texture2D
		if shop:
			_mod_mat.set_shader_parameter("shop_c", shop)
		if shop_e:
			_mod_mat.set_shader_parameter("shop_e", shop_e)
	return _mod_mat


func set_night(k: float) -> void:
	night = k
	if _mod_mat:
		_mod_mat.set_shader_parameter("night", k)
	for s in _wall_mat:
		(_wall_mat[s] as ShaderMaterial).set_shader_parameter("night", k)


# ---------------------------------------------------------------- meshes
## unit box: x, z in -0.5..0.5, y in 0..1, no bottom face
static func _box_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0.5, 0), Vector3(1, 1, 1), Color.WHITE, 0.0, false)
	return st.commit()


## adds a box to a SurfaceTool; code goes to UV.x (0 solid, 0.15 clear glass, 0.25 metal, 0.5 window glass,
## 0.75 shop photo, 0.9 awning)
static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, code: float, bottom := true, back := true) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		if not bottom and n.y < -0.5:
			continue
		if not back and n.z < -0.5:
			continue
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var o := c + n * h
		var ea := a * h
		var eb := b * h
		var p := [o - ea - eb, o + ea - eb, o + ea + eb, o - ea + eb]
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_color(col)
			st.set_normal(n)
			st.set_uv(Vector2(code, 0))
			st.add_vertex(p[idx])


## a flat quad facing +Z (Godot: clockwise = front)
static func _quad(st: SurfaceTool, c: Vector3, w: float, h: float, col: Color, code: float) -> void:
	var p := [c + Vector3(-w / 2, -h / 2, 0), c + Vector3(w / 2, -h / 2, 0), c + Vector3(w / 2, h / 2, 0), c + Vector3(-w / 2, h / 2, 0)]
	for idx in [0, 2, 1, 0, 3, 2]:
		st.set_color(col)
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(code, 0))
		st.add_vertex(p[idx])


## module meshes, in the bay's frame: x along the wall, y up from the floor, +z out of the wall (wall face at z = 0)
func _module(sname: String, module: String) -> Mesh:
	var key := sname + "|" + module
	if _mesh.has(key):
		return _mesh[key]
	var s: Dictionary = STYLES[sname]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := (s.frame as Color).srgb_to_linear()
	var fw: float = s.frame_w
	var win: Vector2 = s.win
	var sill: float = s.sill
	match module:
		"window", "door":
			var w := win.x
			var h := win.y if module == "window" else (win.y + sill - 0.05)
			var y0 := sill if module == "window" else 0.05
			var cy := y0 + h / 2.0
			# deep glass (fake room behind it in the shader), set back behind the frame
			_quad(st, Vector3(0, cy, 0.02), w, h, Color(1, 1, 1), 0.5)
			# frame: four bars standing proud of the wall
			var d := 0.16
			_box(st, Vector3(0, y0 + h + fw / 2, d / 2), Vector3(w + 2 * fw, fw, d), frame, 0.25, false, false)
			_box(st, Vector3(0, y0 - fw / 2, d / 2), Vector3(w + 2 * fw, fw, d), frame, 0.25, false, false)
			_box(st, Vector3(-w / 2 - fw / 2, cy, d / 2), Vector3(fw, h, d), frame, 0.25, false, false)
			_box(st, Vector3(w / 2 + fw / 2, cy, d / 2), Vector3(fw, h, d), frame, 0.25, false, false)
			# mullion and transom
			if w > 1.4:
				_box(st, Vector3(0, cy, 0.05), Vector3(0.05, h, 0.06), frame, 0.25, false, false)
			if sname != "office":
				_box(st, Vector3(0, y0 + h * 0.72, 0.05), Vector3(w, 0.05, 0.06), frame, 0.25, false, false)
			# sill
			if module == "window":
				_box(st, Vector3(0, y0 - fw - 0.03, 0.12), Vector3(w + 0.3, 0.06, 0.24), _lin("d9d6cf"), 0.0, false, false)
			# classic surround and pediment
			if sname == "classic":
				var sc := _lin("f3eee3")
				_box(st, Vector3(0, y0 + h + 0.3, 0.1), Vector3(w + 0.6, 0.14, 0.2), sc, 0.0, false, false)
				_box(st, Vector3(0, y0 + h + 0.18, 0.05), Vector3(w + 0.44, 0.12, 0.1), sc, 0.0, false, false)
		"balcony":
			var bw: float = s.bay - 0.3
			var dep := 1.3
			_box(st, Vector3(0, -0.09, dep / 2), Vector3(bw, 0.18, dep), _lin("dedad2"), 0.0, false, false)
			if s.rail == "glass":
				# glass panes on slim posts, a steel handrail
				var rail := Color(0.7, 0.8, 0.85)
				st.set_color(rail)
				_quad(st, Vector3(0, 0.55, dep - 0.02), bw - 0.1, 1.0, rail, 0.15)
				_box(st, Vector3(0, 1.08, dep - 0.02), Vector3(bw, 0.05, 0.06), _lin("8d9399"), 0.25, false, false)
				for sx in [-1.0, 1.0]:
					_box(st, Vector3(sx * (bw / 2 - 0.03), 0.55, dep / 2), Vector3(0.05, 1.1, dep), _lin("8d9399"), 0.25, false, false)
			else:
				# wrought iron railing
				var iron := _lin("202224")
				_box(st, Vector3(0, 1.0, dep - 0.03), Vector3(bw, 0.05, 0.05), iron, 0.25, false, false)
				_box(st, Vector3(0, 0.12, dep - 0.03), Vector3(bw, 0.04, 0.04), iron, 0.25, false, false)
				_quad(st, Vector3(0, 0.56, dep - 0.03), bw, 0.88, iron, 0.05)
				for sx in [-1.0, 1.0]:
					_box(st, Vector3(sx * (bw / 2 - 0.03), 0.56, dep / 2), Vector3(0.04, 0.9, dep), iron, 0.25, false, false)
		"shop":
			var gh: float = s.ground
			var bw: float = s.bay - 0.25
			var sh := gh - 1.4
			# shop photo (the storefront) set back in a dark frame, a sign band and an awning
			_quad(st, Vector3(0, sh / 2 + 0.1, 0.03), bw, sh, Color(1, 1, 1), 0.75)
			var dark := _lin("1e2124")
			_box(st, Vector3(0, sh + 0.15, 0.08), Vector3(bw + 0.1, 0.1, 0.16), dark, 0.25, false, false)
			_box(st, Vector3(-bw / 2, sh / 2 + 0.1, 0.08), Vector3(0.1, sh, 0.16), dark, 0.25, false, false)
			_box(st, Vector3(bw / 2, sh / 2 + 0.1, 0.08), Vector3(0.1, sh, 0.16), dark, 0.25, false, false)
			_box(st, Vector3(0, 0.05, 0.1), Vector3(bw + 0.1, 0.1, 0.2), _lin("8a8a86"), 0.0, false, false)
			# awning: sloped, its colour comes from the instance (code 0.9)
			var a0 := Vector3(0, sh + 0.55, 0.0)
			var a1 := Vector3(0, sh + 0.05, 1.3)
			var hw := bw / 2.0
			var pts := [a0 + Vector3(-hw, 0, 0), a0 + Vector3(hw, 0, 0), a1 + Vector3(hw, 0, 0), a1 + Vector3(-hw, 0, 0)]
			var nrm: Vector3 = ((pts[1] as Vector3) - (pts[0] as Vector3)).cross((pts[3] as Vector3) - (pts[0] as Vector3)).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color.WHITE)
				st.set_normal(nrm)
				st.set_uv(Vector2(0.9, 0))
				st.add_vertex(pts[idx])
			_box(st, Vector3(0, sh + 0.0, 1.3), Vector3(bw, 0.22, 0.03), Color.WHITE, 0.9, false, false)
	var mesh := st.commit()
	_mesh[key] = mesh
	return mesh
