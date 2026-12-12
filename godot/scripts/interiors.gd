class_name Interiors
extends Node3D
## Buildings you can walk into: a classical bank with a marble hall, a teller counter behind glass, a vault, ATMs
## and people working and queueing; and a 24/7 corner shop with shelves of goods, fridges and a cashier.
## Glass doors slide open as you come up to them. Point a gun at the staff long enough and it is a robbery.

signal robbed(kind: String, amount: int)
signal message(text: String)

const K := preload("res://scripts/meshkit.gd")

var main: Node
var places: Array = []        ## Dictionary per building
var _marble: StandardMaterial3D
var _wood: StandardMaterial3D
var _staff: Array = []
var _people: Array = []


func setup(m: Node) -> void:
	main = m
	_marble = _tex_mat(_marble_img(), 0.12, 0.0, 0.35)
	_wood = _tex_mat(_wood_img(), 0.45, 0.0, 0.5)
	for n in ["rb_f02", "rb_m03", "rb_f05", "rb_m10", "rb_f07"]:
		var sc := load("res://assets/people_sd/%s.glb" % n) as PackedScene
		if sc:
			_staff.append(sc)
	for n in ["rb_m02", "rb_f09", "rb_m14", "rb_f11", "rb_m05", "rb_f06"]:
		var sc2 := load("res://assets/people_sd/%s.glb" % n) as PackedScene
		if sc2:
			_people.append(sc2)


# ---------------------------------------------------------------- materials
func _tex_mat(img: Image, rough: float, metal: float, scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	img.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.vertex_color_use_as_albedo = true
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = rough
	m.metallic = metal
	return m


func _marble_img() -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 5
	n.seed = 7
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			# veins: where a warped sine crosses zero
			var v := n.get_noise_2d(x, y)
			var vein := 1.0 - clampf(absf(sin((x * 0.03 + y * 0.02) + v * 9.0)) * 6.0, 0.0, 1.0)
			var c := 0.93 - vein * 0.35 + v * 0.05
			# 1 m tiles: a fine joint line every 128 px
			if x % 128 < 1 or y % 128 < 1:
				c *= 0.75
			img.set_pixel(x, y, Color(c, c * 0.985, c * 0.96))
	return img


func _wood_img() -> Image:
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	n.seed = 3
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var g := sin(y * 0.35 + n.get_noise_2d(x * 0.15, y) * 6.0) * 0.5 + 0.5
			var c := 0.75 + g * 0.25
			img.set_pixel(x, y, Color(c, c, c))
	return img


# ---------------------------------------------------------------- building helpers
class Build:
	var ext := {}       ## material name -> SurfaceTool, the outside (seen from afar)
	var inn := {}       ## the inside (drawn near only)
	var body: StaticBody3D
	var root: Node3D

	func st(inside: bool, name: String) -> SurfaceTool:
		var d: Dictionary = inn if inside else ext
		if not d.has(name):
			d[name] = MeshKit.begin()
		return d[name]

	## a box that is also solid
	func solid(inside: bool, name: String, c: Vector3, s: Vector3, col: Color) -> void:
		MeshKit.box(st(inside, name), c, s, col)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = s
		cs.shape = sh
		cs.position = c
		body.add_child(cs)

	func box(inside: bool, name: String, c: Vector3, s: Vector3, col: Color) -> void:
		MeshKit.box(st(inside, name), c, s, col)


func _finish(b: Build, extra: Dictionary) -> void:
	for pair in [[b.ext, 450.0], [b.inn, 70.0]]:
		var parts: Dictionary = pair[0]
		if parts.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = StreetKit.finish(parts, extra)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = pair[1]
		mi.visibility_range_end_margin = 10.0
		b.root.add_child(mi)


func _label(root: Node3D, text: String, pos: Vector3, size: int, col: Color, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false
	l.shaded = false
	root.add_child(l)
	return l


func _light(root: Node3D, pos: Vector3, rng: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = rng
	l.light_energy = energy
	l.light_color = Color(1.0, 0.92, 0.8)
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_length = 15.0
	root.add_child(l)
	return l


## a pair of sliding glass doors in an opening of width w centred at local c (in the front wall, facing +Z)
func _doors(b: Build, c: Vector3, w: float, h: float) -> Array:
	var leaves: Array = []
	var glass := StreetKit.mat("glass")
	var steel := StreetKit.mat("steel")
	for s in [-1.0, 1.0]:
		var leaf := AnimatableBody3D.new()
		leaf.sync_to_physics = false
		leaf.position = c + Vector3(s * w * 0.25, h * 0.5, 0)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(w * 0.5, h, 0.06)
		cs.shape = sh
		leaf.add_child(cs)
		var st := K.begin()
		K.box(st, Vector3.ZERO, Vector3(w * 0.5 - 0.08, h - 0.08, 0.03), K.lin("c9dde6"))
		var am := ArrayMesh.new()
		st.commit(am)
		am.surface_set_material(0, glass)
		var st2 := K.begin()
		var fc := K.lin("9aa3ab")
		K.box(st2, Vector3(0, h * 0.5 - 0.03, 0), Vector3(w * 0.5, 0.06, 0.06), fc)
		K.box(st2, Vector3(0, -h * 0.5 + 0.05, 0), Vector3(w * 0.5, 0.1, 0.06), fc)
		K.box(st2, Vector3(-w * 0.25 + 0.03, 0, 0), Vector3(0.06, h, 0.06), fc)
		K.box(st2, Vector3(w * 0.25 - 0.03, 0, 0), Vector3(0.06, h, 0.06), fc)
		# a bar handle
		K.box(st2, Vector3(-s * (w * 0.25 - 0.18), 0, 0.06), Vector3(0.04, 1.0, 0.04), fc)
		st2.commit(am)
		am.surface_set_material(1, steel)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.add_child(mi)
		b.root.add_child(leaf)
		leaves.append([leaf, leaf.position, s * w * 0.5])
	return leaves


func _npc(root: Node3D, scene: PackedScene, local: Vector3, yaw: float, loop: Array = []) -> Npc:
	var n := Npc.new()
	add_child(n)
	n.global_position = root.to_global(local)
	n.setup(scene, yaw + root.rotation.y)
	for p in loop:
		n.points.append(root.to_global(p))
	return n


# ---------------------------------------------------------------- the bank
func add_bank(x0: float, z0: float, x1: float, z1: float, front_z: int) -> void:
	var b := Build.new()
	b.root = Node3D.new()
	b.root.position = Vector3((x0 + x1) * 0.5, City.SIDEWALK_H, (z0 + z1) * 0.5)
	b.root.position = City.lift(b.root.position)   # downtown is level, so one lift suits the whole building
	b.root.rotation.y = 0.0 if front_z > 0 else PI
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	var W := 22.0
	var D := 19.0
	var H := 9.0
	var F := 0.15                         # floor height above the pavement
	var stone := K.lin("ddd3c1")
	var stone2 := K.lin("c9bea9")
	var white := K.lin("f1ede4")
	var cream := K.lin("efe6d4")
	var gold := K.lin("c9a24a")
	var wood := K.lin("8a5a36")
	# floor (marble) and a porch with steps
	b.solid(true, "marble", Vector3(0, F * 0.5, 0), Vector3(W, F, D), K.lin("f2ece0"))
	b.box(true, "marble", Vector3(0, F + 0.002, 0), Vector3(W - 2.0, 0.004, D - 2.0), K.lin("e9e2d4"))
	b.box(true, "marble", Vector3(0, F + 0.004, 2.0), Vector3(3.0, 0.004, D - 6.0), K.lin("8c3b2e"))   # a red runner
	b.solid(false, "marble", Vector3(0, F * 0.5, D * 0.5 + 1.8), Vector3(W, F, 3.6), stone)
	b.solid(false, "matte", Vector3(0, 0.04, D * 0.5 + 3.8), Vector3(W, 0.08, 0.5), stone2)
	# walls
	var t := 0.45
	b.solid(false, "matte", Vector3(0, H * 0.5, -D * 0.5), Vector3(W, H, t), stone)
	b.solid(false, "matte", Vector3(-W * 0.5, H * 0.5, 0), Vector3(t, H, D), stone)
	b.solid(false, "matte", Vector3(W * 0.5, H * 0.5, 0), Vector3(t, H, D), stone)
	# front wall: the door in the middle, two tall windows each side
	var fz := D * 0.5
	var spans := [[-11.0, -8.5], [-6.5, -4.5], [-2.5, -1.7], [1.7, 2.5], [4.5, 6.5], [8.5, 11.0]]
	for sp in spans:
		var a: float = sp[0]
		var c: float = sp[1]
		b.solid(false, "matte", Vector3((a + c) * 0.5, H * 0.5, fz), Vector3(c - a, H, t), stone)
	for wx in [[-8.5, -6.5], [-4.5, -2.5], [2.5, 4.5], [6.5, 8.5]]:
		var a2: float = wx[0]
		var c2: float = wx[1]
		var mid := (a2 + c2) * 0.5
		b.solid(false, "matte", Vector3(mid, 0.6, fz), Vector3(c2 - a2, 1.2, t), stone)
		b.solid(false, "matte", Vector3(mid, (6.8 + H) * 0.5, fz), Vector3(c2 - a2, H - 6.8, t), stone)
		b.box(false, "glass", Vector3(mid, 4.0, fz), Vector3(c2 - a2, 5.6, 0.04), K.lin("b9ccd4"))
		# bronze glazing bars
		b.box(false, "steel", Vector3(mid, 4.0, fz + 0.03), Vector3(0.05, 5.6, 0.05), K.lin("6e5434"))
		for yy in [2.6, 4.6]:
			b.box(false, "steel", Vector3(mid, yy, fz + 0.03), Vector3(c2 - a2, 0.05, 0.05), K.lin("6e5434"))
		b.box(false, "matte", Vector3(mid, 1.15, fz + 0.3), Vector3(c2 - a2 + 0.3, 0.12, 0.25), white)
	b.solid(false, "matte", Vector3(0, (3.8 + H) * 0.5, fz), Vector3(3.4, H - 3.8, t), stone)
	# door surround
	b.box(false, "matte", Vector3(0, 3.95, fz + 0.26), Vector3(4.0, 0.3, 0.1), white)
	for s in [-1.0, 1.0]:
		b.box(false, "matte", Vector3(s * 1.85, 1.95, fz + 0.26), Vector3(0.3, 3.9, 0.1), white)
	# rusticated base courses on the outside
	for y in [1.4, 2.8]:
		b.box(false, "matte", Vector3(0, y, fz + 0.24), Vector3(W, 0.05, 0.04), stone2)
	# roof, cornice and parapet
	b.solid(false, "matte", Vector3(0, H + 0.15, 0), Vector3(W + 0.2, 0.3, D + 0.2), stone2)
	b.box(false, "matte", Vector3(0, H + 0.45, fz + 0.15), Vector3(W + 0.6, 0.3, 0.7), white)
	b.box(false, "matte", Vector3(0, H + 0.9, 0), Vector3(W, 0.6, D), stone)
	# portico: six columns, an entablature, a pediment
	var pz := fz + 2.6
	for cx in [-8.2, -5.0, -2.4, 2.4, 5.0, 8.2]:
		var p := Vector3(cx, F, pz)
		K.tube(b.st(false, "matte"), p + Vector3(0, 0.45, 0), p + Vector3(0, 7.4, 0), 0.42, 0.36, 14, white, 0.0)
		b.box(false, "matte", p + Vector3(0, 0.22, 0), Vector3(1.1, 0.45, 1.1), white)
		b.box(false, "matte", p + Vector3(0, 7.55, 0), Vector3(1.0, 0.3, 1.0), white)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.45
		sh.height = 7.5
		cs.shape = sh
		cs.position = p + Vector3(0, 3.75, 0)
		b.body.add_child(cs)
	b.box(false, "matte", Vector3(0, 8.25, pz - 0.6), Vector3(W - 1.0, 1.1, 2.6), white)
	b.box(false, "matte", Vector3(0, 8.85, pz - 0.6), Vector3(W - 0.6, 0.12, 2.8), stone2)
	var pst := b.st(false, "matte")
	var pa := Vector3(-W * 0.5 + 0.3, 8.9, pz + 0.7)
	var pb := Vector3(W * 0.5 - 0.3, 8.9, pz + 0.7)
	var pc := Vector3(0, 11.0, pz + 0.7)
	K.tri(pst, pa, pb, pc, Vector3.BACK, white, 0.0)
	var pa2 := pa - Vector3(0, 0, 2.6)
	var pb2 := pb - Vector3(0, 0, 2.6)
	var pc2 := pc - Vector3(0, 0, 2.6)
	K.quad(pst, pa, pc, pc2, pa2, Vector3(-0.7, 0.7, 0).normalized(), stone2)
	K.quad(pst, pc, pb, pb2, pc2, Vector3(0.7, 0.7, 0).normalized(), stone2)
	K.tri(pst, pa + Vector3(0.6, 0.3, -0.05), pb + Vector3(-0.6, 0.3, -0.05), pc + Vector3(0, -0.4, -0.05), Vector3.BACK, K.lin("e4dccb"), 0.0)
	# name in bronze letters over the columns
	_label(b.root, "MILLIY BANK", Vector3(0, 8.25, pz + 0.72), 96, Color(0.75, 0.58, 0.28))
	# --- the hall
	var ci := 8.2
	b.box(true, "matte", Vector3(0, ci + 0.05, 0), Vector3(W - 0.9, 0.1, D - 0.9), cream)
	# coffered ceiling: glowing panels in a grid
	for ix in 5:
		for iz in 4:
			var cp := Vector3(-8.0 + ix * 4.0, ci - 0.02, -6.0 + iz * 4.0)
			b.box(true, "matte", cp + Vector3(0, -0.12, 0), Vector3(3.6, 0.2, 3.6), K.lin("e8dcc4"))
			b.box(true, "glow", cp + Vector3(0, -0.23, 0), Vector3(2.4, 0.02, 2.4), K.lin("fff2d8"))
	# inner wall panelling: a wood wainscot and a gold band
	for side in [-1.0, 1.0]:
		b.box(true, "wood", Vector3(side * (W * 0.5 - 0.26), 0.75, 0), Vector3(0.05, 1.2, D - 1.0), wood)
		b.box(true, "steel", Vector3(side * (W * 0.5 - 0.26), 1.38, 0), Vector3(0.05, 0.05, D - 1.0), gold)
	b.box(true, "wood", Vector3(0, 0.75, -D * 0.5 + 0.26), Vector3(W - 1.0, 1.2, 0.05), wood)
	# teller counter behind glass
	var cz := -3.6
	b.solid(true, "wood", Vector3(0, F + 0.55, cz), Vector3(16.0, 1.1, 0.9), wood)
	b.box(true, "marble", Vector3(0, F + 1.13, cz + 0.05), Vector3(16.2, 0.06, 1.05), K.lin("2b2b2e"))
	b.solid(true, "glass", Vector3(0, F + 1.8, cz - 0.2), Vector3(16.0, 1.3, 0.03), K.lin("d5e4ea"))
	for i in 5:
		var gx := -8.0 + i * 4.0
		b.box(true, "steel", Vector3(gx, F + 1.8, cz - 0.2), Vector3(0.06, 1.3, 0.06), gold)
	b.box(true, "steel", Vector3(0, F + 2.47, cz - 0.2), Vector3(16.0, 0.06, 0.08), gold)
	for i in 3:
		var tx := -5.0 + i * 5.0
		# window number, a monitor and a card reader for each teller
		_label(b.root, str(i + 1), Vector3(tx, F + 2.75, cz - 0.15), 64, Color(0.95, 0.85, 0.55))
		b.box(true, "glow", Vector3(tx, F + 2.75, cz - 0.2), Vector3(0.5, 0.4, 0.02), K.lin("1c2a3a"))
		b.box(true, "paint", Vector3(tx + 0.4, F + 1.42, cz - 0.4), Vector3(0.5, 0.34, 0.04), K.lin("15171a"))
		b.box(true, "glow", Vector3(tx + 0.4, F + 1.42, cz - 0.37), Vector3(0.44, 0.28, 0.01), K.lin("3a6ea8"))
		b.box(true, "paint", Vector3(tx - 0.5, F + 1.2, cz + 0.3), Vector3(0.1, 0.06, 0.16), K.lin("202226"))
	# staff side: desks and the vault in the back wall
	b.solid(true, "wood", Vector3(-6.0, F + 0.38, -7.6), Vector3(2.4, 0.76, 1.1), wood)
	b.solid(true, "wood", Vector3(-1.5, F + 0.38, -7.6), Vector3(2.4, 0.76, 1.1), wood)
	var vc := Vector3(6.5, F + 1.7, -D * 0.5 + 0.3)
	K.disc(b.st(true, "steel"), vc + Vector3(0, 0, 0.12), Vector3.BACK, 1.55, 28, K.lin("8d9196"))
	K.tube(b.st(true, "steel"), vc, vc + Vector3(0, 0, 0.12), 1.55, 1.55, 28, K.lin("6c7075"), 0.25, false)
	K.disc(b.st(true, "steel"), vc + Vector3(0, 0, 0.16), Vector3.BACK, 1.2, 24, K.lin("a3a8ad"))
	for k in 6:
		var ang := TAU * k / 6.0
		var tip := vc + Vector3(cos(ang) * 0.55, sin(ang) * 0.55, 0.3)
		K.tube(b.st(true, "steel"), vc + Vector3(0, 0, 0.3), tip, 0.03, 0.03, 6, K.lin("c9ccd0"))
	K.tube(b.st(true, "steel"), vc + Vector3(0, 0, 0.16), vc + Vector3(0, 0, 0.32), 0.12, 0.12, 12, K.lin("c9ccd0"))
	for k in 8:
		var a3 := TAU * k / 8.0
		b.box(true, "steel", vc + Vector3(cos(a3) * 1.38, sin(a3) * 1.38, 0.2), Vector3(0.12, 0.12, 0.1), K.lin("b5b9bd"))
	# ATMs on the left wall
	for z in [1.0, 3.2]:
		var ap := Vector3(-W * 0.5 + 0.6, F, z)
		b.solid(true, "paint", ap + Vector3(0, 0.85, 0), Vector3(0.7, 1.7, 0.9), K.lin("2a4d7a"))
		b.box(true, "glow", ap + Vector3(0.36, 1.25, 0), Vector3(0.01, 0.32, 0.42), K.lin("63a7e8"))
		b.box(true, "steel", ap + Vector3(0.38, 0.95, 0), Vector3(0.06, 0.2, 0.36), K.lin("aeb3b8"))
		b.box(true, "glow", ap + Vector3(0.36, 1.62, 0), Vector3(0.01, 0.1, 0.6), K.lin("f2c94c"))
	# waiting benches, plants and queue posts
	for bx in [-6.0, 6.0]:
		for i in 2:
			var bp := Vector3(bx, F, 2.0 + i * 2.4)
			b.solid(true, "wood", bp + Vector3(0, 0.44, 0), Vector3(2.6, 0.08, 0.6), K.lin("6b3f22"))
			b.box(true, "wood", bp + Vector3(0, 0.75, -0.28), Vector3(2.6, 0.5, 0.06), K.lin("6b3f22"))
			for s in [-1.1, 1.1]:
				b.box(true, "steel", bp + Vector3(s, 0.2, 0), Vector3(0.06, 0.4, 0.5), K.lin("aeb3b8"))
	for p in [Vector3(-9.8, F, -1.5), Vector3(9.8, F, -1.5), Vector3(-9.8, F, 7.6), Vector3(9.8, F, 7.6)]:
		K.tube(b.st(true, "matte"), p, p + Vector3(0, 0.7, 0), 0.32, 0.4, 12, K.lin("3a3a3c"), 0.0)
		var leaf := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.65
		sm.height = 1.5
		sm.radial_segments = 10
		sm.rings = 6
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color(0.12, 0.32, 0.1)
		lm.roughness = 0.8
		sm.material = lm
		leaf.mesh = sm
		leaf.position = p + Vector3(0, 1.35, 0)
		leaf.visibility_range_end = 70.0
		b.root.add_child(leaf)
	for i in 6:
		var qp := Vector3(-3.0 + i * 1.2, F, -1.6)
		K.tube(b.st(true, "steel"), qp, qp + Vector3(0, 0.95, 0), 0.03, 0.03, 8, gold)
		K.disc(b.st(true, "steel"), qp + Vector3(0, 0.01, 0), Vector3.UP, 0.16, 10, gold)
		if i < 5:
			var a4 := qp + Vector3(0, 0.88, 0)
			var b4 := qp + Vector3(1.2, 0.88, 0)
			K.tube(b.st(true, "paint"), a4, a4.lerp(b4, 0.5) + Vector3(0, -0.12, 0), 0.025, 0.025, 6, K.lin("8a1c1c"), 0.0, false)
			K.tube(b.st(true, "paint"), a4.lerp(b4, 0.5) + Vector3(0, -0.12, 0), b4, 0.025, 0.025, 6, K.lin("8a1c1c"), 0.0, false)
	# chandeliers
	for x in [-5.5, 5.5]:
		var cp2 := Vector3(x, ci - 1.6, 3.0)
		K.tube(b.st(true, "steel"), cp2 + Vector3(0, 1.4, 0), cp2 + Vector3(0, 0.2, 0), 0.03, 0.03, 6, gold)
		K.tube(b.st(true, "steel"), cp2, cp2 + Vector3(0, 0.25, 0), 0.7, 0.5, 16, gold)
		K.disc(b.st(true, "glow"), cp2 + Vector3(0, -0.01, 0), Vector3.DOWN, 0.66, 16, K.lin("fff0c8"))
	_label(b.root, "KASSA", Vector3(0, F + 3.3, cz - 0.15), 72, Color(0.95, 0.85, 0.55))
	_finish(b, {"marble": _marble, "wood": _wood})
	_light(b.root, Vector3(-5.0, 6.5, 1.0), 14.0, 1.1)
	_light(b.root, Vector3(5.0, 6.5, 1.0), 14.0, 1.1)
	_light(b.root, Vector3(0.0, 4.5, -6.5), 9.0, 0.8)
	var place := {"kind": "bank", "root": b.root, "doors": _doors(b, Vector3(0, F, fz), 3.4, 3.6),
		"half": Vector3(W * 0.5, H, D * 0.5), "staff": [], "people": [], "robbed": 0.0, "fear": 0.0}
	# people: three tellers, a guard by the door, customers going between the queue, the ATMs and the benches
	if not _staff.is_empty():
		for i in 3:
			place.staff.append(_npc(b.root, _staff[i % _staff.size()], Vector3(-5.0 + i * 5.0, F, cz - 1.0), 0.0))
		place.staff.append(_npc(b.root, _staff[3 % _staff.size()], Vector3(-6.0, F, -8.6), 0.0))
	if not _people.is_empty():
		var g := _npc(b.root, _people[0], Vector3(3.0, F, fz - 1.4), PI)
		place.people.append(g)
		var loops := [
			[Vector3(-5.0, F, -2.6), Vector3(-6.0, F, 2.6), Vector3(-W * 0.5 + 1.5, F, 1.0)],
			[Vector3(0.0, F, -2.6), Vector3(2.0, F, 5.0), Vector3(6.0, F, 4.8)],
			[Vector3(5.0, F, -2.6), Vector3(-W * 0.5 + 1.5, F, 3.2), Vector3(-2.0, F, 6.5)],
			[Vector3(-1.5, F, 7.0), Vector3(1.5, F, -2.0), Vector3(7.5, F, 0.5)],
		]
		for i in loops.size():
			var lp: Array = loops[i]
			var n := _npc(b.root, _people[(i + 1) % _people.size()], lp[0], 0.0, lp)
			place.people.append(n)
	places.append(place)


# ---------------------------------------------------------------- the shop
func add_shop(x0: float, z0: float, x1: float, z1: float, front_z: int) -> void:
	var b := Build.new()
	b.root = Node3D.new()
	b.root.position = Vector3((x0 + x1) * 0.5, City.SIDEWALK_H, (z0 + z1) * 0.5 + front_z * 6.0)
	b.root.position = City.lift(b.root.position)   # downtown is level, so one lift suits the whole building
	b.root.rotation.y = 0.0 if front_z > 0 else PI
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	var W := 16.0
	var D := 12.0
	var H := 4.6
	var F := 0.12
	var brick := K.lin("9c4a35")
	var dark := K.lin("2a2d31")
	var green := K.lin("1f8a4c")
	var fz := D * 0.5
	# floor: light tiles; walls: brick outside
	b.solid(true, "marble", Vector3(0, F * 0.5, 0), Vector3(W, F, D), K.lin("e3e5e6"))
	b.solid(false, "matte", Vector3(0, H * 0.5, -fz), Vector3(W, H, 0.35), brick)
	b.solid(false, "matte", Vector3(-W * 0.5, H * 0.5, 0), Vector3(0.35, H, D), brick)
	b.solid(false, "matte", Vector3(W * 0.5, H * 0.5, 0), Vector3(0.35, H, D), brick)
	b.solid(false, "matte", Vector3(0, H + 0.15, 0), Vector3(W + 0.2, 0.3, D + 0.2), K.lin("6f6a64"))
	# shopfront: a glass wall with a dark aluminium frame, the door in the middle
	b.solid(false, "matte", Vector3(-5.0, 0.25, fz), Vector3(6.0, 0.5, 0.3), dark)
	b.solid(false, "matte", Vector3(5.0, 0.25, fz), Vector3(6.0, 0.5, 0.3), dark)
	for sx in [-1.0, 1.0]:
		b.solid(false, "glass", Vector3(sx * 5.0, 1.9, fz), Vector3(6.0, 2.8, 0.04), K.lin("c6d8df"))
		for k in 4:
			b.box(false, "steel", Vector3(sx * (2.0 + k * 2.0), 1.9, fz + 0.03), Vector3(0.08, 2.8, 0.08), dark)
		# posters in the windows
		b.box(false, "glow", Vector3(sx * 4.5, 2.0, fz - 0.03), Vector3(1.0, 1.4, 0.01), K.lin("f2c94c") if sx < 0 else K.lin("e8553d"))
	b.solid(false, "matte", Vector3(0, 3.95, fz), Vector3(W, 1.3, 0.35), dark)
	b.box(false, "steel", Vector3(-1.1, 1.65, fz + 0.03), Vector3(0.1, 3.3, 0.1), dark)
	b.box(false, "steel", Vector3(1.1, 1.65, fz + 0.03), Vector3(0.1, 3.3, 0.1), dark)
	# lit sign and a green awning
	b.box(false, "glow", Vector3(0, 3.95, fz + 0.2), Vector3(7.0, 0.9, 0.06), green)
	_label(b.root, "DO'KON 24/7", Vector3(0, 3.93, fz + 0.24), 80, Color(1, 1, 1))
	var ast := b.st(false, "paint")
	K.quad(ast, Vector3(-W * 0.5, 3.25, fz + 0.2), Vector3(W * 0.5, 3.25, fz + 0.2), Vector3(W * 0.5, 2.85, fz + 1.4),
		Vector3(-W * 0.5, 2.85, fz + 1.4), Vector3(0, 0.95, 0.3).normalized(), green)
	K.quad(ast, Vector3(-W * 0.5, 2.85, fz + 1.4), Vector3(W * 0.5, 2.85, fz + 1.4), Vector3(W * 0.5, 2.6, fz + 1.4),
		Vector3(-W * 0.5, 2.6, fz + 1.4), Vector3.BACK, K.lin("e9efe9"))
	# inside: white walls, ceiling with light strips
	b.box(true, "matte", Vector3(0, H - 0.05, 0), Vector3(W - 0.7, 0.1, D - 0.7), K.lin("f0f0ee"))
	for i in 4:
		b.box(true, "glow", Vector3(0, H - 0.12, -4.0 + i * 2.6), Vector3(W - 3.0, 0.03, 0.3), K.lin("ffffff"))
	for sx in [-1.0, 1.0]:
		b.box(true, "matte", Vector3(sx * (W * 0.5 - 0.19), H * 0.5, 0), Vector3(0.02, H, D - 0.4), K.lin("ecebe6"))
	b.box(true, "matte", Vector3(0, H * 0.5, -fz + 0.19), Vector3(W - 0.4, H, 0.02), K.lin("ecebe6"))
	# shelves: three gondolas of goods: boxes, packets and cans with printed labels, price tags on the shelf edges
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var goods := ["e63946", "f1c40f", "2a9d8f", "3a86ff", "ff7f11", "8338ec", "06d6a0", "ef476f", "ffffff", "264653", "b5651d"]
	var packs: Array = []    ## [Transform3D, Color]
	var cans: Array = []
	var bottles: Array = []
	var sections := ["SHIRINLIKLAR", "NON VA YORMA", "MAISHIY"]
	for gi in 3:
		var gx := -3.5 + gi * 3.5
		var gc := Vector3(gx, F, -0.8)
		b.solid(true, "paint", gc + Vector3(0, 0.85, 0), Vector3(0.7, 1.7, 5.6), K.lin("2f7a80"))
		for lv in 4:
			var y := 0.18 + lv * 0.42
			for side in [-1.0, 1.0]:
				b.box(true, "paint", gc + Vector3(side * 0.42, y, 0), Vector3(0.18, 0.03, 5.6), K.lin("e9e4da"))
				# the price strip along the shelf edge, a yellow tag under each product group
				b.box(true, "paint", gc + Vector3(side * 0.515, y - 0.01, 0), Vector3(0.01, 0.045, 5.6), K.lin("f4f4f2"))
				var z := -2.65
				while z < 2.55:
					var design := rng.randi() % 64
					var col := Color(goods[rng.randi() % goods.size()])
					var use_can := gi == 1 and lv == 0 or (gi == 2 and lv >= 2) or rng.randf() < 0.12
					var w := rng.randf_range(0.14, 0.26) if not use_can else 0.09
					var h := rng.randf_range(0.18, 0.32) if not use_can else 0.13
					var count := rng.randi_range(2, 4)
					b.box(true, "glow", gc + Vector3(side * 0.522, y - 0.01, z + 0.06), Vector3(0.01, 0.04, 0.08), K.lin("ffd84a"))
					for k in count:
						if z >= 2.6:
							break
						var at := gc + Vector3(side * 0.43, y + 0.015 + h * 0.5, z + w * 0.5)
						var yaw := 0.0 if side > 0 else PI
						if use_can:
							cans.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w)), at), col, design])
						else:
							packs.append([Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.15, h, w - 0.012)), at), col, design])
						z += w + 0.004
					z += 0.02
		b.box(true, "glow", gc + Vector3(0, 1.95, 2.85), Vector3(0.7, 0.3, 0.04), K.lin(goods[gi * 3]))
		_label(b.root, sections[gi], gc + Vector3(0, 1.95, 2.88), 9, Color(1, 1, 1))
	# fridges along the back wall: glass doors, lit inside, rows of drinks
	for fi in 5:
		var fc := Vector3(-6.0 + fi * 2.0, F, -fz + 0.65)
		b.solid(true, "paint", fc + Vector3(0, 1.05, 0), Vector3(1.9, 2.1, 0.9), K.lin("d9dde0"))
		b.box(true, "glow", fc + Vector3(0, 1.05, 0.3), Vector3(1.7, 1.8, 0.02), K.lin("eef6fb"))
		for lv in 4:
			var col := Color(goods[(fi * 3 + lv) % goods.size()])
			var design := (fi * 7 + lv * 3) % 64
			for k in 9:
				var bp := fc + Vector3(-0.75 + k * 0.19, 0.3 + lv * 0.45, 0.36)
				if (fi + lv) % 3 == 0:
					cans.append([Transform3D(Basis().scaled(Vector3(0.07, 0.13, 0.07)), bp + Vector3(0, 0.065, 0)), col, design])
				else:
					bottles.append([Transform3D(Basis().scaled(Vector3(0.075, 0.24, 0.075)), bp + Vector3(0, 0.12, 0)), col, design])
		b.box(true, "glass", fc + Vector3(0, 1.05, 0.46), Vector3(1.8, 1.9, 0.02), K.lin("dfeef5"))
		b.box(true, "steel", fc + Vector3(0, 1.05, 0.48), Vector3(0.04, 1.9, 0.04), K.lin("9aa1a8"))
	_label(b.root, "ICHIMLIKLAR", Vector3(0, 2.45, -fz + 0.25), 30, Color(0.12, 0.35, 0.6))
	# a fruit stand by the window: pomegranates, apples and melons in wooden crates
	var fruit: Array = []
	for ci in 3:
		var cp := Vector3(-6.4 + ci * 1.0, F, fz - 1.3)
		b.solid(true, "wood", cp + Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.7), K.lin("8a6240"))
		var fcol: Color = [Color("8e1b24"), Color("c8d64a"), Color("e8c04a")][ci]
		var r: float = [0.05, 0.045, 0.11][ci]
		var n: int = [5, 5, 3][ci]
		for ix in n:
			for iz in (4 if ci < 2 else 2):
				var fp := cp + Vector3(-0.36 + (ix + 0.5) * 0.72 / n + rng.randf_range(-0.01, 0.01), 0.72 + r, -0.26 + (iz + 0.5) * 0.52 / (4 if ci < 2 else 2))
				var sc := Vector3(r, r, r) * 2.0 * (Vector3(1.0, 1.0, 1.35) if ci == 2 else Vector3.ONE)
				fruit.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(sc), fp), fcol.lerp(Color(0.3, 0.6, 0.1), rng.randf() * (0.15 if ci == 1 else 0.05))])
	_label(b.root, "MEVALAR", Vector3(-5.4, 0.45, fz - 1.67), 20, Color(1.0, 0.95, 0.8), PI)
	_goods_mm(b.root, packs, 0)
	_goods_mm(b.root, cans, 1)
	_goods_mm(b.root, bottles, 2)
	_fruit_mm(b.root, fruit)
	# cashier's counter by the window, with the till, a screen and racks of sweets
	var cc := Vector3(5.6, F, 3.0)
	b.solid(true, "wood", cc + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 3.2), K.lin("5b4636"))
	b.box(true, "marble", cc + Vector3(0, 1.02, 0), Vector3(1.1, 0.04, 3.3), K.lin("2b2b2e"))
	b.box(true, "paint", cc + Vector3(0, 1.15, -0.6), Vector3(0.4, 0.22, 0.4), K.lin("1a1c1f"))
	b.box(true, "glow", cc + Vector3(-0.21, 1.35, -0.6), Vector3(0.01, 0.2, 0.3), K.lin("63a7e8"))
	for k in 6:
		b.box(true, "paint", cc + Vector3(-0.6, 0.2 + k * 0.15, 0.6), Vector3(0.2, 0.1, 1.4), K.lin(goods[k]))
	b.solid(true, "paint", Vector3(7.2, F + 1.1, 0.5), Vector3(0.6, 2.2, 3.0), K.lin("c8ccd0"))
	for lv in 5:
		for k in 8:
			b.box(true, "paint", Vector3(6.95, F + 0.3 + lv * 0.4, -0.8 + k * 0.33), Vector3(0.12, 0.26, 0.26), K.lin(goods[(lv * 2 + k) % goods.size()]))
	_finish(b, {"marble": _marble, "wood": _wood})
	_light(b.root, Vector3(-3.0, 3.6, 0.0), 10.0, 0.9)
	_light(b.root, Vector3(3.5, 3.6, 0.0), 10.0, 0.9)
	var place := {"kind": "shop", "root": b.root, "doors": _doors(b, Vector3(0, F, fz), 2.2, 3.1),
		"half": Vector3(W * 0.5, H, D * 0.5), "staff": [], "people": [], "robbed": 0.0, "fear": 0.0}
	if not _staff.is_empty():
		place.staff.append(_npc(b.root, _staff[4 % _staff.size()], Vector3(6.4, F, 3.0), -PI / 2.0))
	if not _people.is_empty():
		var loops := [
			[Vector3(-1.8, F, -2.5), Vector3(-1.8, F, 2.0), Vector3(-5.2, F, 1.5), Vector3(-5.2, F, -3.5)],
			[Vector3(1.8, F, 2.0), Vector3(1.8, F, -2.8), Vector3(0.0, F, -4.6), Vector3(4.6, F, 3.0)],
		]
		for i in loops.size():
			var lp: Array = loops[i]
			place.people.append(_npc(b.root, _people[(i + 3) % _people.size()], lp[0], 0.0, lp))
	places.append(place)



# ---------------------------------------------------------------- cafes and restaurants
const FOOD := {"cafe": ["Qahva va somsa", 15], "restaurant": ["Osh va choy", 40]}

## kind "cafe": a bright coffee shop with small tables; "restaurant": a larger Uzbek restaurant with a tapchan
## and long tables. Inside, E buys a meal (full health) at the counter.
func add_eatery(kind: String, x0: float, z0: float, x1: float, z1: float, front_z: int) -> void:
	var cafe := kind == "cafe"
	var b := Build.new()
	b.root = Node3D.new()
	b.root.position = City.lift(Vector3((x0 + x1) * 0.5, City.SIDEWALK_H, (z0 + z1) * 0.5 + front_z * 6.0))
	b.root.rotation.y = 0.0 if front_z > 0 else PI
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	var W := 16.0
	var D := 12.0
	var H := 4.6
	var F := 0.12
	var fz := D * 0.5
	var outer := K.lin("e9dcc6") if cafe else K.lin("c8a06a")
	var trim := K.lin("3b2a20") if cafe else K.lin("1d4f7a")
	var accent := K.lin("c0392b") if cafe else K.lin("1f6fb2")
	var floor_col := K.lin("8b5a3c") if cafe else K.lin("b98d5a")
	# floor, walls, roof
	b.solid(true, "wood", Vector3(0, F * 0.5, 0), Vector3(W, F, D), floor_col)
	b.solid(false, "matte", Vector3(0, H * 0.5, -fz), Vector3(W, H, 0.35), outer)
	b.solid(false, "matte", Vector3(-W * 0.5, H * 0.5, 0), Vector3(0.35, H, D), outer)
	b.solid(false, "matte", Vector3(W * 0.5, H * 0.5, 0), Vector3(0.35, H, D), outer)
	b.solid(false, "matte", Vector3(0, H + 0.15, 0), Vector3(W + 0.2, 0.3, D + 0.2), trim)
	# front: big windows each side of the door, a sign band, a striped awning
	for sx in [-1.0, 1.0]:
		b.solid(false, "matte", Vector3(sx * 5.0, 0.25, fz), Vector3(6.0, 0.5, 0.3), trim)
		b.solid(false, "glass", Vector3(sx * 5.0, 1.9, fz), Vector3(6.0, 2.8, 0.04), K.lin("d7e4e8"))
		for k in 3:
			b.box(false, "steel", Vector3(sx * (2.0 + k * 3.0), 1.9, fz + 0.03), Vector3(0.1, 2.8, 0.1), trim)
	b.solid(false, "matte", Vector3(0, 3.95, fz), Vector3(W, 1.3, 0.35), trim)
	b.box(false, "steel", Vector3(-1.1, 1.65, fz + 0.03), Vector3(0.12, 3.3, 0.12), trim)
	b.box(false, "steel", Vector3(1.1, 1.65, fz + 0.03), Vector3(0.12, 3.3, 0.12), trim)
	b.box(false, "glow", Vector3(0, 3.95, fz + 0.2), Vector3(8.0, 0.9, 0.06), accent)
	_label(b.root, "KAFE  QAHVA" if cafe else "RESTORAN  SAMARQAND", Vector3(0, 3.93, fz + 0.24), 80, Color(1, 0.97, 0.9))
	var ast := b.st(false, "paint")
	for i in 16:
		var c: Color = accent if i % 2 == 0 else K.lin("f4efe6")
		var ax0 := -W * 0.5 + i * W / 16.0
		var ax1 := ax0 + W / 16.0
		K.quad(ast, Vector3(ax0, 3.25, fz + 0.2), Vector3(ax1, 3.25, fz + 0.2), Vector3(ax1, 2.8, fz + 1.5),
			Vector3(ax0, 2.8, fz + 1.5), Vector3(0, 0.94, 0.33).normalized(), c)
	# inside: warm walls, ceiling, a counter along the back wall
	b.box(true, "matte", Vector3(0, H - 0.05, 0), Vector3(W - 0.7, 0.1, D - 0.7), K.lin("f3ece0"))
	var wall := K.lin("efe3cf") if cafe else K.lin("f2e6d0")
	for sx in [-1.0, 1.0]:
		b.box(true, "matte", Vector3(sx * (W * 0.5 - 0.19), H * 0.5, 0), Vector3(0.02, H, D - 0.4), wall)
	b.box(true, "matte", Vector3(0, H * 0.5, -fz + 0.19), Vector3(W - 0.4, H, 0.02), wall)
	# a wooden wainscot round the room
	for sx in [-1.0, 1.0]:
		b.box(true, "wood", Vector3(sx * (W * 0.5 - 0.22), 0.6, 0), Vector3(0.04, 1.0, D - 0.6), K.lin("6b4428"))
	b.box(true, "wood", Vector3(0, 0.6, -fz + 0.22), Vector3(W - 0.6, 1.0, 0.04), K.lin("6b4428"))
	var cc := Vector3(-3.0, F, -fz + 1.4)
	b.solid(true, "wood", cc + Vector3(0, 0.55, 0), Vector3(6.0, 1.1, 0.9), K.lin("5a3a24"))
	b.box(true, "marble", cc + Vector3(0, 1.12, 0), Vector3(6.2, 0.05, 1.0), K.lin("ece8e2") if cafe else K.lin("3a3a3c"))
	# behind it: shelves with cups or teapots, and a menu board
	for lv in 3:
		b.box(true, "wood", Vector3(cc.x, F + 1.6 + lv * 0.5, -fz + 0.4), Vector3(5.5, 0.05, 0.35), K.lin("6b4428"))
		for k in 12:
			var col: Color = [K.lin("ffffff"), K.lin("1e6fb3"), K.lin("c0392b")][(k + lv) % 3] if not cafe else [K.lin("ffffff"), K.lin("2f2f2f"), K.lin("b5651d")][(k + lv) % 3]
			b.box(true, "paint", Vector3(cc.x - 2.5 + k * 0.45, F + 1.72 + lv * 0.5, -fz + 0.42), Vector3(0.16, 0.2 if cafe else 0.16, 0.16), col)
	b.box(true, "glow", Vector3(cc.x, F + 3.5, -fz + 0.24), Vector3(4.0, 0.9, 0.03), K.lin("1d1f22"))
	var menu := "QAHVA $3   CHOY $2\nSOMSA $4   TORT $5" if cafe else "OSH $12   SHASHLIK $15\nLAG'MON $10   CHOY $3"
	_label(b.root, menu, Vector3(cc.x, F + 3.5, -fz + 0.27), 22, Color(1.0, 0.92, 0.6))
	if cafe:
		# the coffee machine and a glass cake case on the counter
		b.box(true, "steel", cc + Vector3(-2.0, 1.4, -0.1), Vector3(0.8, 0.5, 0.5), K.lin("b8bcc0"))
		b.box(true, "paint", cc + Vector3(-2.0, 1.4, 0.16), Vector3(0.6, 0.15, 0.02), K.lin("c0392b"))
		b.box(true, "glass", cc + Vector3(1.4, 1.38, 0.0), Vector3(1.6, 0.48, 0.7), K.lin("e6f0f2"))
		for k in 4:
			b.box(true, "paint", cc + Vector3(0.85 + k * 0.38, 1.23, 0.0), Vector3(0.26, 0.16, 0.26), [K.lin("6b3b1f"), K.lin("f3d1dc"), K.lin("f6e7b0"), K.lin("4a2a18")][k])
	else:
		# a samovar and bread on the counter
		b.box(true, "steel", cc + Vector3(-2.0, 1.45, 0.0), Vector3(0.45, 0.6, 0.45), K.lin("c9a24a"))
		for k in 5:
			b.box(true, "wood", cc + Vector3(0.2 + k * 0.5, 1.2, 0.0), Vector3(0.38, 0.08, 0.38), K.lin("d39a4c"))
	# pendant lamps
	for i in 3:
		for j in 2:
			var lp := Vector3(-4.0 + i * 4.0 + 2.0, H - 0.9, -0.5 + j * 3.2)
			b.box(true, "steel", lp + Vector3(0, 0.45, 0), Vector3(0.02, 0.8, 0.02), K.lin("2b2b2b"))
			b.box(true, "glow", lp, Vector3(0.36, 0.22, 0.36), K.lin("ffd9a0"))
	# tables and chairs
	var tables: Array = []
	if cafe:
		for i in 3:
			for j in 2:
				tables.append(Vector3(-4.5 + i * 3.6 + 2.0, F, -0.4 + j * 3.0))
	else:
		for i in 2:
			tables.append(Vector3(-1.5 + i * 4.2, F, 0.2))
			tables.append(Vector3(-1.5 + i * 4.2, F, 3.2))
	var cloth := K.lin("f4efe6") if cafe else K.lin("ffffff")
	for t in tables:
		var tw := 0.9 if cafe else 2.0
		b.solid(true, "wood", t + Vector3(0, 0.37, 0), Vector3(0.12, 0.74, 0.12), K.lin("6b4428"))
		b.box(true, "wood", t + Vector3(0, 0.76, 0), Vector3(tw, 0.04, 0.9), K.lin("7a4e2d") if cafe else cloth)
		b.box(true, "paint", t + Vector3(0, 0.04, 0), Vector3(0.5, 0.04, 0.5), K.lin("3b2a20"))
		var seats: Array = [Vector3(-tw * 0.5 - 0.35, 0, 0), Vector3(tw * 0.5 + 0.35, 0, 0)]
		if not cafe:
			seats = [Vector3(-0.5, 0, -0.75), Vector3(0.5, 0, -0.75), Vector3(-0.5, 0, 0.75), Vector3(0.5, 0, 0.75)]
		for sp in seats:
			var ch: Vector3 = t + sp
			b.box(true, "wood", ch + Vector3(0, 0.45, 0), Vector3(0.42, 0.05, 0.42), K.lin("a0683c") if cafe else K.lin("8a5a2b"))
			for lx in [-0.18, 0.18]:
				for lz in [-0.18, 0.18]:
					b.box(true, "wood", ch + Vector3(lx, 0.22, lz), Vector3(0.04, 0.44, 0.04), K.lin("6b4428"))
			var back := Vector3(signf(sp.x) * 0.2, 0.75, 0) if cafe else Vector3(0, 0.75, signf(sp.z) * 0.2)
			var bs := Vector3(0.04, 0.6, 0.42) if cafe else Vector3(0.42, 0.6, 0.04)
			b.box(true, "wood", ch + back, bs, K.lin("a0683c") if cafe else K.lin("8a5a2b"))
		# cups or plates on the table
		for k in 2:
			b.box(true, "paint", t + Vector3(-0.2 + k * 0.4, 0.82, 0), Vector3(0.12, 0.09 if cafe else 0.03, 0.12) if cafe else Vector3(0.3, 0.03, 0.3), K.lin("ffffff"))
		if not cafe:
			b.box(true, "paint", t + Vector3(0, 0.84, 0), Vector3(0.5, 0.06, 0.5), K.lin("e0a040"))   # a dish of plov
	if not cafe:
		# a tapchan in the corner: a raised platform with a low table and cushions, an ikat panel on the wall
		var tp := Vector3(5.4, F, -3.2)
		b.solid(true, "wood", tp + Vector3(0, 0.25, 0), Vector3(3.6, 0.5, 2.6), K.lin("6b4428"))
		b.box(true, "paint", tp + Vector3(0, 0.52, 0), Vector3(3.4, 0.04, 2.4), K.lin("a3202a"))
		b.box(true, "wood", tp + Vector3(0, 0.75, 0), Vector3(1.6, 0.06, 1.0), K.lin("4a2a18"))
		for k in 6:
			b.box(true, "paint", tp + Vector3(-1.4 + k * 0.56, 0.62, -1.05), Vector3(0.45, 0.16, 0.3), [K.lin("1f6fb2"), K.lin("e0a040"), K.lin("2a9d8f")][k % 3])
		for k in 7:
			b.box(true, "paint", Vector3(W * 0.5 - 0.23, 2.6, -5.0 + k * 0.55), Vector3(0.02, 1.6, 0.5), [K.lin("a3202a"), K.lin("f2c94c"), K.lin("1f6fb2"), K.lin("2a9d8f")][k % 4])
	# plants by the windows
	for sx in [-1.0, 1.0]:
		var pp := Vector3(sx * 7.2, F, fz - 0.7)
		b.solid(true, "paint", pp + Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.5), K.lin("b5651d"))
		b.box(true, "matte", pp + Vector3(0, 1.0, 0), Vector3(0.7, 0.9, 0.7), K.lin("2f7d3a"))
	_finish(b, {"marble": _marble, "wood": _wood})
	_light(b.root, Vector3(-3.0, 3.6, 0.0), 10.0, 0.9)
	_light(b.root, Vector3(3.5, 3.6, 0.0), 10.0, 0.9)
	var place := {"kind": kind, "root": b.root, "doors": _doors(b, Vector3(0, F, fz), 2.2, 3.1),
		"half": Vector3(W * 0.5, H, D * 0.5), "staff": [], "people": [], "robbed": 0.0, "fear": 0.0,
		"counter": cc + Vector3(0, 0, 1.0)}
	if not _staff.is_empty():
		place.staff.append(_npc(b.root, _staff[(1 if cafe else 3) % _staff.size()], cc + Vector3(0.5, 0, -0.85), 0.0))
	if not _people.is_empty():
		var loops := [
			[Vector3(-5.5, F, 1.8), Vector3(-1.0, F, 1.8), Vector3(-1.0, F, -2.4), Vector3(-5.5, F, -2.4)],
			[Vector3(5.5, F, 4.3), Vector3(1.0, F, 4.3), Vector3(1.0, F, 1.6), Vector3(5.5, F, 1.6)],
		]
		for i in loops.size():
			var lp: Array = loops[i]
			place.people.append(_npc(b.root, _people[(i + (0 if cafe else 2)) % _people.size()], lp[0], 0.0, lp))
	places.append(place)


## the clothes shop's outfits: person model, name, price. Each is worn by a still figure on a stand.
const OUTFITS := [["rb_m02", "Sport uslubi", 300], ["rb_m03", "Kundalik", 400], ["rb_m10", "Ko'cha uslubi", 600],
	["rb_m14", "Klassik", 900], ["rb_m15", "Oq yozgi", 500], ["rb_m17", "Biznes", 1200], ["rb_m07", "Boshlang'ich", 0]]


## a clothes shop: seven outfits on stands along the walls, racks of shirts, a mirror and a till. E next to an
## outfit buys it and the player wears it from then on.
func add_clothes(x0: float, z0: float, x1: float, z1: float, front_z: int) -> void:
	var b := Build.new()
	b.root = Node3D.new()
	b.root.position = City.lift(Vector3((x0 + x1) * 0.5, City.SIDEWALK_H, (z0 + z1) * 0.5 + front_z * 6.0))
	b.root.rotation.y = 0.0 if front_z > 0 else PI
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	var W := 16.0
	var D := 12.0
	var H := 4.6
	var F := 0.12
	var fz := D * 0.5
	var outer := K.lin("2d2f36")
	var trim := K.lin("111216")
	var accent := K.lin("d4a24c")
	b.solid(true, "marble", Vector3(0, F * 0.5, 0), Vector3(W, F, D), K.lin("e8e4de"))
	b.solid(false, "matte", Vector3(0, H * 0.5, -fz), Vector3(W, H, 0.35), outer)
	b.solid(false, "matte", Vector3(-W * 0.5, H * 0.5, 0), Vector3(0.35, H, D), outer)
	b.solid(false, "matte", Vector3(W * 0.5, H * 0.5, 0), Vector3(0.35, H, D), outer)
	b.solid(false, "matte", Vector3(0, H + 0.15, 0), Vector3(W + 0.2, 0.3, D + 0.2), trim)
	# front: tall shop windows, a gold sign band
	for sx in [-1.0, 1.0]:
		b.solid(false, "matte", Vector3(sx * 5.0, 0.25, fz), Vector3(6.0, 0.5, 0.3), trim)
		b.solid(false, "glass", Vector3(sx * 5.0, 1.9, fz), Vector3(6.0, 2.8, 0.04), K.lin("d7e4e8"))
		for k in 2:
			b.box(false, "steel", Vector3(sx * (2.0 + k * 6.0), 1.9, fz + 0.03), Vector3(0.1, 2.8, 0.1), accent)
	b.solid(false, "matte", Vector3(0, 3.95, fz), Vector3(W, 1.3, 0.35), trim)
	b.box(false, "steel", Vector3(-1.1, 1.65, fz + 0.03), Vector3(0.12, 3.3, 0.12), accent)
	b.box(false, "steel", Vector3(1.1, 1.65, fz + 0.03), Vector3(0.12, 3.3, 0.12), accent)
	b.box(false, "glow", Vector3(0, 3.95, fz + 0.2), Vector3(9.0, 0.9, 0.06), K.lin("1a1a1e"))
	_label(b.root, "KIYIM  DO'KONI", Vector3(0, 3.93, fz + 0.24), 80, Color(0.98, 0.82, 0.45))
	# inside: light walls, a ceiling, a dark wood band
	b.box(true, "matte", Vector3(0, H - 0.05, 0), Vector3(W - 0.7, 0.1, D - 0.7), K.lin("f5f3ef"))
	for sx in [-1.0, 1.0]:
		b.box(true, "matte", Vector3(sx * (W * 0.5 - 0.19), H * 0.5, 0), Vector3(0.02, H, D - 0.4), K.lin("efece6"))
	b.box(true, "matte", Vector3(0, H * 0.5, -fz + 0.19), Vector3(W - 0.4, H, 0.02), K.lin("efece6"))
	b.box(true, "wood", Vector3(0, 3.3, -fz + 0.22), Vector3(W - 0.6, 0.12, 0.04), K.lin("4a2f1d"))
	# the outfits: on round stands along the back wall and the left wall
	var stands: Array = []
	for i in 5:
		stands.append([Vector3(-6.0 + i * 3.0, F, -fz + 1.5), 0.0])
	stands.append([Vector3(-W * 0.5 + 1.5, F, -0.5), PI / 2.0])
	stands.append([Vector3(-W * 0.5 + 1.5, F, 2.5), PI / 2.0])
	var looks: Array = []
	for i in OUTFITS.size():
		var o: Array = OUTFITS[i]
		var sp: Vector3 = stands[i][0]
		var yaw: float = stands[i][1]
		b.solid(true, "marble", sp + Vector3(0, 0.1, 0), Vector3(1.0, 0.2, 1.0), K.lin("2b2b2f"))
		b.box(true, "glow", sp + Vector3(0, 0.205, 0), Vector3(0.9, 0.01, 0.9), K.lin("fff1d6"))
		var tag := "%s\n%s" % [o[1], ("$%d" % o[2]) if int(o[2]) > 0 else "bepul"]
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var lb := _label(b.root, tag, sp + Vector3(0, 2.35, 0) + fwd * 0.1, 24, Color(0.1, 0.08, 0.06), yaw)
		lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		var sc := load("res://assets/people_sd/%s.glb" % o[0]) as PackedScene
		if sc:
			var n := _npc(b.root, sc, sp + Vector3(0, 0.2, 0), yaw)
			looks.append([n, o[0], o[1], int(o[2]), sp + fwd * 0.9])
	# racks of shirts on the right wall, folded stacks on a table in the middle
	var cols := [K.lin("c0392b"), K.lin("1f6fb2"), K.lin("f4efe6"), K.lin("2a2a2a"), K.lin("2a9d8f"), K.lin("e0a040"), K.lin("7d3c98")]
	for r in 2:
		var rz := -2.8 + r * 3.6
		var rx := W * 0.5 - 1.0
		b.box(true, "steel", Vector3(rx, F + 1.65, rz), Vector3(0.04, 0.04, 2.8), K.lin("b8bcc0"))
		for lz in [-1.4, 1.4]:
			b.box(true, "steel", Vector3(rx, F + 0.83, rz + lz), Vector3(0.04, 1.66, 0.04), K.lin("b8bcc0"))
		for k in 12:
			b.box(true, "paint", Vector3(rx, F + 1.18, rz - 1.25 + k * 0.23), Vector3(0.55, 0.85, 0.05), cols[(k + r * 3) % cols.size()])
	var tb := Vector3(0.5, F, 1.2)
	b.solid(true, "wood", tb + Vector3(0, 0.42, 0), Vector3(2.6, 0.84, 1.2), K.lin("4a2f1d"))
	for k in 8:
		b.box(true, "paint", tb + Vector3(-1.0 + (k % 4) * 0.66, 0.9 + (k / 4) * 0.12, -0.3 + (k % 2) * 0.6), Vector3(0.5, 0.1, 0.4), cols[k % cols.size()])
	# a tall mirror on the left wall by the door
	b.box(true, "steel", Vector3(-W * 0.5 + 0.24, 1.35, 4.6), Vector3(0.04, 2.3, 1.1), accent)
	b.box(true, "glass", Vector3(-W * 0.5 + 0.27, 1.35, 4.6), Vector3(0.02, 2.2, 1.0), K.lin("e8f0f4"))
	# the till by the right window
	var cc := Vector3(4.6, F, 4.2)
	b.solid(true, "wood", cc + Vector3(0, 0.55, 0), Vector3(2.4, 1.1, 0.8), K.lin("1d1d21"))
	b.box(true, "marble", cc + Vector3(0, 1.12, 0), Vector3(2.5, 0.05, 0.9), K.lin("ece8e2"))
	# ceiling spots
	for i in 4:
		for j in 2:
			b.box(true, "glow", Vector3(-6.0 + i * 4.0, H - 0.12, -2.5 + j * 4.0), Vector3(0.5, 0.04, 0.5), K.lin("fff6e6"))
	_finish(b, {"marble": _marble, "wood": _wood})
	_light(b.root, Vector3(-3.0, 3.6, -1.0), 10.0, 0.9)
	_light(b.root, Vector3(3.5, 3.6, 1.0), 10.0, 0.9)
	var place := {"kind": "clothes", "root": b.root, "doors": _doors(b, Vector3(0, F, fz), 2.2, 3.1),
		"half": Vector3(W * 0.5, H, D * 0.5), "staff": [], "people": [], "robbed": 0.0, "fear": 0.0,
		"counter": cc + Vector3(0, 0, -0.9), "looks": looks}
	if not _staff.is_empty():
		place.staff.append(_npc(b.root, _staff[0], cc + Vector3(0, 0, 0.85), PI))
	if not _people.is_empty():
		var lp := [Vector3(-3.0, F, 3.8), Vector3(3.0, F, 3.8), Vector3(3.0, F, -1.6), Vector3(-3.0, F, -1.6)]
		place.people.append(_npc(b.root, _people[3 % _people.size()], lp[0], 0.0, lp))
	places.append(place)


## the outfit stand the player is next to in a clothes shop: [npc, model, name, price, front], or [] if none
func outfit_at(p: Vector3) -> Array:
	for place in places:
		if place.kind != "clothes" or not inside(place, p):
			continue
		var root: Node3D = place.root
		var best: Array = []
		var bd := 1.8
		for lk in place.looks:
			var d := root.to_global(lk[4]).distance_to(p)
			if d < bd:
				bd = d
				best = lk
		return best
	return []


## E next to an outfit stand: pay for it and wear it
func try_dress(p: Vector3) -> bool:
	var lk := outfit_at(p)
	if lk.is_empty():
		return false
	if main.hero.look == lk[1]:
		main.show_msg("%s allaqachon ustingizda" % lk[2], 3.0)
		return false
	if main.money < int(lk[3]):
		main.show_msg("%s $%d turadi, pulingiz yetmaydi" % [lk[2], lk[3]], 3.0)
		return false
	main.money -= int(lk[3])
	main.set_look(lk[1])
	main.show_msg("Yangi kiyim: %s%s. Sizga yarashdi!" % [lk[2], (", -$%d" % lk[3]) if int(lk[3]) > 0 else ""], 4.0)
	_eat_note_t = 6.0
	return true


var _eat_note_t := 0.0


## E inside a cafe or restaurant, near its counter: a meal for money brings health back to full
func try_eat(p: Vector3) -> bool:
	var place := eatery_at(p)
	if place.is_empty():
		return false
	var root: Node3D = place.root
	if root.to_global(place.counter).distance_to(p) > 3.5:
		main.show_msg("Ovqat buyurtma qilish uchun peshtaxtaga boring", 3.0)
		return false
	var food: Array = FOOD[place.kind]
	if main.money < int(food[1]):
		main.show_msg("%s $%d turadi, pulingiz yetmaydi" % [food[0], food[1]], 3.0)
		return false
	main.money -= int(food[1])
	main.police.health = 100.0
	main.show_msg("Yoqimli ishtaha! %s, -$%d. Sog'lig'ingiz to'ldi" % [food[0], food[1]], 4.0)
	_eat_note_t = 6.0
	return true


## the eatery the player stands in, or {} if none
func eatery_at(p: Vector3) -> Dictionary:
	for place in places:
		if place.kind in FOOD and inside(place, p):
			return place
	return {}

## the shop's products: one MultiMesh per shape, the label drawn by shaders/goods.gdshader
func _goods_mm(root: Node3D, items: Array, shape: int) -> void:
	if items.is_empty():
		return
	var mesh: Mesh
	if shape == 0:
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		mesh = bm
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5 if shape == 1 else 0.3
		cm.bottom_radius = 0.5
		cm.height = 1.0
		cm.radial_segments = 12
		cm.rings = 1 if shape == 1 else 3
		mesh = cm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/goods.gdshader")
	mat.set_shader_parameter("shape", shape)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		var it: Array = items[i]
		mm.set_instance_transform(i, it[0])
		var c: Color = it[1]
		mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, (float(it[2]) + 0.5) / 64.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 70.0
	root.add_child(mmi)


func _fruit_mm(root: Node3D, items: Array) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 10
	sm.rings = 6
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.45
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sm
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		mm.set_instance_color(i, items[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 70.0
	root.add_child(mmi)


# ---------------------------------------------------------------- update
func inside(place: Dictionary, p: Vector3) -> bool:
	var l: Vector3 = (place.root as Node3D).to_local(p)
	var h: Vector3 = place.half
	return absf(l.x) < h.x and absf(l.z) < h.z and l.y < h.y


## the third-person camera stays inside the room while the player is inside: without this it backs out through the
## shopfront or the doorway and shows the frames and walls from behind. Returns where the camera may go.
func keep_camera_in(pivot: Vector3, want: Vector3) -> Vector3:
	for place in places:
		if not inside(place, pivot):
			continue
		var root: Node3D = place.root
		var h: Vector3 = place.half
		var l := root.to_local(want)
		var m := 0.55
		l.x = clampf(l.x, -h.x + m, h.x - m)
		l.z = clampf(l.z, -h.z + m, h.z - m)
		l.y = clampf(l.y, 0.6, h.y - 0.45)
		return root.to_global(l)
	return want


## hero_pos: where the player is; aim_from/aim_dir: the crosshair ray while a gun is raised (aim_dir zero if not)
func tick(dt: float, hero_pos: Vector3, aim_from: Vector3, aim_dir: Vector3) -> void:
	_eat_note_t = maxf(_eat_note_t - dt, 0.0)
	if _eat_note_t <= 0.0 and main.car == null:
		var ep := eatery_at(hero_pos)
		if not ep.is_empty() and (ep.root as Node3D).to_global(ep.counter).distance_to(hero_pos) < 3.5:
			var food: Array = FOOD[ep.kind]
			main.show_msg("E — ovqatlanish: %s, $%d" % [food[0], food[1]], 3.5)
			_eat_note_t = 4.0
		var lk := outfit_at(hero_pos)
		if not lk.is_empty() and main.hero.look != lk[1]:
			main.show_msg("E — kiyinish: %s, %s" % [lk[2], ("$%d" % lk[3]) if int(lk[3]) > 0 else "bepul"], 3.5)
			_eat_note_t = 4.0
	for place in places:
		var root: Node3D = place.root
		var d := root.global_position.distance_to(hero_pos)
		# doors slide open when someone is near them
		for leaf in place.doors:
			var body: AnimatableBody3D = leaf[0]
			var closed: Vector3 = leaf[1]
			var near := root.to_global(closed).distance_to(hero_pos) < 4.0
			for n in place.people:
				if (n as Npc).global_position.distance_to(root.to_global(closed)) < 2.5:
					near = true
			var target: Vector3 = closed + Vector3(leaf[2], 0, 0) * (1.0 if near else 0.0)
			body.position = body.position.move_toward(target, dt * 2.2)
		if d > 60.0:
			continue
		for n in place.staff + place.people:
			(n as Npc).tick(dt)
		for lk in place.get("looks", []):
			(lk[0] as Npc).tick(dt)
		place.robbed = maxf(place.robbed - dt, 0.0)
		# a hold-up: a raised gun pointed at someone working here
		if aim_dir != Vector3.ZERO and inside(place, hero_pos) and place.robbed <= 0.0:
			var target_npc: Npc = null
			for n in place.staff:
				var npc := n as Npc
				if npc.dead:
					continue
				var to := npc.global_position + Vector3(0, 1.2, 0) - aim_from
				if to.normalized().dot(aim_dir) > 0.97 and to.length() < 14.0:
					target_npc = npc
			if target_npc:
				place.fear += dt
				for n in place.staff + place.people:
					(n as Npc).scared = 2.5
				if place.fear > 3.5:
					place.fear = 0.0
					place.robbed = 240.0
					var amount := randi_range(9000, 16000) if place.kind == "bank" else randi_range(600, 1500)
					robbed.emit(place.kind, amount)
			else:
				place.fear = maxf(place.fear - dt * 0.5, 0.0)


## a shot inside: the person hit falls, everyone else puts their hands up
func shoot(from: Vector3, dir: Vector3, max_t: float) -> Npc:
	var best: Npc = null
	var bt := max_t
	for place in places:
		if (place.root as Node3D).global_position.distance_to(from) > 70.0:
			continue
		for n in place.staff + place.people:
			var npc := n as Npc
			if npc.dead:
				continue
			var p := npc.global_position
			var t := Arsenal._ray_capsule(from, dir, p + Vector3(0, 0.25, 0), p + Vector3(0, 1.55, 0), 0.3)
			if t >= 0.0 and t < bt:
				bt = t
				best = npc
	if best:
		best.shot(dir)
		best.set_meta("hit_t", bt)
		for place in places:
			if (place.root as Node3D).global_position.distance_to(from) < 40.0:
				for n in place.staff + place.people:
					(n as Npc).scared = 6.0
	return best


func fear(place: Dictionary) -> float:
	return clampf(place.fear / 3.5, 0.0, 1.0)
