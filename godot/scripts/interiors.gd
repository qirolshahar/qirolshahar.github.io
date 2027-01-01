class_name Interiors
extends Node3D
## Buildings you can walk into: a classical bank with a marble hall, a teller counter behind glass, a vault, ATMs
## and people working and queueing; and a 24/7 corner shop with shelves of goods, fridges and a cashier.
## Glass doors slide open as you come up to them. Point a gun at the staff long enough and it is a robbery.

signal robbed(kind: String, amount: int)
signal message(text: String)
signal heist(step: String)     ## the bank job: "drill", "open", "loot", "safe"

const K := preload("res://scripts/meshkit.gd")
const Beacon := preload("res://scripts/beacon.gd")
const Podyezd := preload("res://scripts/podyezd.gd")

var main: Node
var places: Array = []        ## Dictionary per building
var _marble: StandardMaterial3D
var _wood: StandardMaterial3D
var _staff: Array = []
var _people: Array = []
var _bare := false            ## while a building with an inside from Blender is made: no furniture from here


## the inside of this building comes from Blender, when its files are there
func _baked(b: Build, name_: String, half: Vector3) -> bool:
	b.baked = BakedRoom.has(name_)
	_bare = b.baked
	if b.baked:
		BakedRoom.add(b.root, name_, half)
	return b.baked


func setup(m: Node) -> void:
	main = m
	_marble = _tex_mat(_marble_img(), 0.12, 0.0, 0.35)
	_wood = _tex_mat(_wood_img(), 0.45, 0.0, 0.5)
	for n in ["rb_f02", "rb_m03", "rb_f05", "rb_m07", "rb_f07"]:
		var sc := load("res://assets/%s/%s.glb" % ["people_sd" if main._light() else "people", n]) as PackedScene
		if sc:
			_staff.append(sc)
	for n in ["rb_m02", "rb_f09", "rb_m14", "rb_f11", "rb_m05", "rb_f06"]:
		var sc2 := load("res://assets/%s/%s.glb" % ["people_sd" if main._light() else "people", n]) as PackedScene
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
	var baked := false  ## the inside comes from Blender (scripts/rooms.gd): only what is solid is made here
	var _bin := {}

	func st(inside: bool, name: String) -> SurfaceTool:
		var d: Dictionary = (_bin if baked else inn) if inside else ext
		if not d.has(name):
			d[name] = MeshKit.begin()
		return d[name]

	## a box that is also solid
	func solid(inside: bool, name: String, c: Vector3, s: Vector3, col: Color) -> void:
		if not (inside and baked):
			MeshKit.box(st(inside, name), c, s, col)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = s
		cs.shape = sh
		cs.position = c
		body.add_child(cs)

	func box(inside: bool, name: String, c: Vector3, s: Vector3, col: Color) -> void:
		if not (inside and baked):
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
		mi.set_meta("shell", true)
		b.root.add_child(mi)


## A name board with a picture of its own (ui/sign_*.webp), lit from within: its middle, its width, its thickness.
static func plate(root: Node3D, pic: String, pos: Vector3, width: float, yaw := 0.0, thick := 0.12) -> MeshInstance3D:
	var t := load("res://ui/%s.webp" % pic) as Texture2D
	var h := width * t.get_height() / t.get_width()
	var turn := Basis(Vector3.UP, yaw)
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width + 0.08, h + 0.08, thick)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.055)
	dark.roughness = 0.5
	bm.material = dark
	back.mesh = bm
	back.transform = Transform3D(turn, pos - turn.z * (thick * 0.5 + 0.004))
	root.add_child(back)
	var face := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width, h)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = t
	m.albedo_color = Color(0.92, 0.92, 0.92)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	q.material = m
	face.mesh = q
	face.transform = Transform3D(turn, pos)
	root.add_child(face)
	return face


func _label(root: Node3D, text: String, pos: Vector3, size: int, col: Color, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	# drawn at a higher resolution and scaled back down to the same size, so small signs stay sharp up close
	var k := clampf(192.0 / float(size), 1.0, 4.0)
	l.font_size = int(round(size * k))
	l.pixel_size = 0.01 / k
	l.modulate = col
	l.outline_size = 0
	if col.get_luminance() > 0.45:
		# light lettering gets a thin dark edge, so it reads on a bright wall as well as on a dark plate
		l.outline_size = int(round(l.font_size * 0.09))
		l.outline_modulate = Color(0.04, 0.05, 0.07, 0.75)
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
## Qirol Bank: a modern blue glass tower. Its three lowest floors can be walked through: the cash hall (tellers, ATMs,
## the vault, a lounge), the business centre (a meeting room, open offices) and the VIP floor (the director's office,
## a stock-market wall, a cafe). A full-height atrium holds a glass lift and a hanging piece of coloured light panels;
## two flights of floating stairs join the floors too. The offices above are seen from outside only.
const BANK_LV := [0.15, 5.15, 10.15]        ## the floor levels, local y
const BANK_ROOF := 15.15                    ## the roof over the third floor
const BANK_TOWER := 62.0
const BANK_FLOORS := ["1-qavat: kassa zali", "2-qavat: biznes markazi", "3-qavat: VIP zal va kafe"]
const PAL := ["1fb5a8", "ff8a3d", "e0418f", "7a5cff", "9bd13a", "ffc93c", "3aa6ff"]

var _props := {}
var _tglass: StandardMaterial3D


## a free CC0 model from assets/props (Poly Haven), drawn near only and without a shadow
func _prop(root: Node3D, name: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> Node3D:
	if _bare:
		return null
	var sc: PackedScene = _props.get(name)
	if sc == null:
		sc = load("res://assets/props/%s.glb" % name) as PackedScene
		if sc == null:
			return null
		_props[name] = sc
	var n := sc.instantiate() as Node3D
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale
	root.add_child(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 45.0
		mi.visibility_range_end_margin = 5.0
	return n


## lettering and lamps of an inside: a room from Blender brings its own
func _in_label(b: Build, text: String, pos: Vector3, size: int, col: Color, yaw := 0.0) -> Label3D:
	return null if b.baked else _label(b.root, text, pos, size, col, yaw)


func _in_light(b: Build, pos: Vector3, rng: float, energy: float) -> void:
	if not b.baked:
		_light(b.root, pos, rng, energy)


## the solid parts that only a room from Blender has: [centre, size] pairs
func _more_solid(b: Build, a: Array) -> void:
	if b.baked:
		for q in a:
			_coll(b, q[0], q[1])


## something solid that is drawn by something else (a model, a sloped part)
func _coll(b: Build, c: Vector3, s: Vector3, bs := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.transform = Transform3D(bs, c)
	b.body.add_child(cs)


func _in_hole(holes: Array, x: float, z: float) -> bool:
	for h in holes:
		if x > float(h[0]) and x < float(h[2]) and z > float(h[1]) and z < float(h[3]):
			return true
	return false


## a floor slab over the footprint, its top at y, with rectangular holes [x0, z0, x1, z1] (the atrium, a stairwell);
## the underside gets a light ceiling
func _slab(b: Build, top: float, hw: float, hd: float, holes: Array, mat: String, col: Color) -> void:
	var xs: Array = [-hw, hw]
	var zs: Array = [-hd, hd]
	for h in holes:
		xs.append(float(h[0]))
		xs.append(float(h[2]))
		zs.append(float(h[1]))
		zs.append(float(h[3]))
	xs.sort()
	zs.sort()
	for j in zs.size() - 1:
		var za: float = zs[j]
		var zb: float = zs[j + 1]
		if zb - za < 0.01 or za < -hd or zb > hd:
			continue
		var zm := (za + zb) * 0.5
		var i := 0
		while i < xs.size() - 1:
			var xa: float = xs[i]
			if float(xs[i + 1]) - xa < 0.001 or xa < -hw or _in_hole(holes, (xa + float(xs[i + 1])) * 0.5, zm):
				i += 1
				continue
			var k := i + 1
			while k < xs.size() - 1 and float(xs[k + 1]) <= hw and (float(xs[k + 1]) - float(xs[k]) < 0.001 \
					or not _in_hole(holes, (float(xs[k]) + float(xs[k + 1])) * 0.5, zm)):
				k += 1
			var xb: float = xs[k]
			var c := Vector3((xa + xb) * 0.5, top - 0.15, zm)
			b.solid(true, mat, c, Vector3(xb - xa, 0.3, zb - za), col)
			b.box(true, "matte", c - Vector3(0, 0.16, 0), Vector3(xb - xa, 0.02, zb - za), K.lin("f4f3f0"))
			i = k


## a glass balustrade with a steel handrail from a to c (along x or z), standing on the floor at a.y
func _rail(b: Build, a: Vector3, c: Vector3, top_col: Color) -> void:
	var mid := (a + c) * 0.5
	var ln := a.distance_to(c)
	var ax := absf(c.x - a.x) > absf(c.z - a.z)
	b.box(true, "glass", mid + Vector3(0, 0.55, 0), Vector3(ln, 0.95, 0.03) if ax else Vector3(0.03, 0.95, ln), K.lin("cfe6ee"))
	b.box(true, "steel", mid + Vector3(0, 1.06, 0), Vector3(ln + 0.05, 0.06, 0.08) if ax else Vector3(0.08, 0.06, ln + 0.05), top_col)
	_coll(b, mid + Vector3(0, 1.1, 0), Vector3(ln, 2.2, 0.12) if ax else Vector3(0.12, 2.2, ln))


## a straight flight of floating steps from (za, ya) up to (zb, yb), x0..x1 wide. The feet ride a hidden ramp;
## on the open side (x = skirt_x) a glass balustrade, and a coloured panel closes the space under the steps.
func _flight(b: Build, x0: float, x1: float, za: float, ya: float, zb: float, yb: float, skirt_x: float, col: Color) -> void:
	var n := 20
	var w := x1 - x0
	var xc := (x0 + x1) * 0.5
	var tread := absf(zb - za) / n
	var back := signf(za - zb)          # toward the bottom of the flight
	for i in n:
		var top := ya + (yb - ya) * (i + 0.5) / n
		var zc := za + (zb - za) * (i + 0.5) / n
		b.box(true, "wood", Vector3(xc, top - 0.06, zc), Vector3(w, 0.12, tread + 0.03), K.lin("c79a68"))
		b.box(true, "glow", Vector3(xc, top - 0.1, zc + back * tread * 0.5), Vector3(w - 0.2, 0.025, 0.025), col)
	var a := Vector3(xc, ya, za)
	var c := Vector3(xc, yb, zb)
	var ln := a.distance_to(c)
	var bs := Basis.looking_at(-(c - a).normalized(), Vector3.UP)
	_coll(b, (a + c) * 0.5 - bs.y * 0.1, Vector3(w, 0.2, ln), bs)
	for sx in [x0 + 0.4, x1 - 0.4]:
		K.box(b.st(true, "paint"), Vector3.ZERO, Vector3(0.12, 0.28, ln), K.lin("2b2e35"), 0.0,
			Transform3D(bs, Vector3(sx, (ya + yb) * 0.5, (za + zb) * 0.5) - bs.y * 0.27))
	var bal := Vector3(skirt_x, (ya + yb) * 0.5 + 0.55, (za + zb) * 0.5)
	K.box(b.st(true, "glass"), Vector3.ZERO, Vector3(0.03, 0.95, ln), K.lin("cfe6ee"), 0.0, Transform3D(bs, bal))
	K.box(b.st(true, "steel"), Vector3(0, 0.52, 0), Vector3(0.08, 0.06, ln), K.lin("c0c6cc"), 0.0, Transform3D(bs, bal))
	_coll(b, bal + Vector3(0, 0.5, 0), Vector3(0.12, 2.0, ln), bs)
	var p0 := Vector3(skirt_x, ya, za)
	var p1 := Vector3(skirt_x, ya, zb)
	var p2 := Vector3(skirt_x, yb - 0.3, zb)
	var st := b.st(true, "matte")
	K.tri(st, p0, p1, p2, Vector3.RIGHT, col, 0.0)
	K.tri(st, p0, p2, p1, Vector3.LEFT, col, 0.0)
	var cs := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	var e := Vector3(0.08, 0, 0)
	cv.points = PackedVector3Array([p0 - e, p1 - e, p2 - e, p0 + e, p1 + e, p2 + e])
	cs.shape = cv
	b.body.add_child(cs)


func add_bank(at: Transform3D) -> void:
	var b := Build.new()
	b.root = Node3D.new()
	b.root.transform = at
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	if _tglass == null:
		_tglass = StandardMaterial3D.new()
		_tglass.vertex_color_use_as_albedo = true
		_tglass.vertex_color_is_srgb = false
		_tglass.metallic = 0.85
		_tglass.roughness = 0.07
	var hw := 13.0
	var hd := 11.0
	var F: float = BANK_LV[0]
	var L2: float = BANK_LV[1]
	var L3: float = BANK_LV[2]
	var R := BANK_ROOF
	var T := BANK_TOWER
	var fz := hd - 0.1
	var white := K.lin("f4f2ee")
	var tg := K.lin("2d4d6e")
	var mul := K.lin("8f9baa")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	# ---- outside: a blue glass tower, white floor bands, lines of coloured light up the corners
	b.solid(false, "marble", Vector3(0, F * 0.5, hd + 2.0), Vector3(2 * hw, F, 4.0), K.lin("dedbd4"))
	b.solid(false, "tglass", Vector3(-hw + 0.15, T * 0.5, 0), Vector3(0.3, T, 2 * hd), tg)
	b.solid(false, "tglass", Vector3(hw - 0.15, T * 0.5, 0), Vector3(0.3, T, 2 * hd), tg)
	b.solid(false, "tglass", Vector3(0, T * 0.5, -hd + 0.15), Vector3(2 * hw, T, 0.3), tg)
	b.solid(false, "tglass", Vector3(0, (R + T) * 0.5, fz), Vector3(2 * hw, T - R, 0.2), tg)
	b.solid(false, "matte", Vector3(0, T + 0.25, 0), Vector3(2 * hw + 0.4, 0.5, 2 * hd + 0.4), white)
	# the three glass floors at the front, and the way in
	var gc := K.lin("c7dde6")
	b.solid(false, "glass", Vector3((-hw - 1.7) * 0.5, L2 * 0.5, fz), Vector3(hw - 1.7, L2, 0.06), gc)
	b.solid(false, "glass", Vector3((hw + 1.7) * 0.5, L2 * 0.5, fz), Vector3(hw - 1.7, L2, 0.06), gc)
	b.solid(false, "glass", Vector3(0, (3.75 + L2) * 0.5, fz), Vector3(3.4, L2 - 3.75, 0.06), gc)
	b.solid(false, "glass", Vector3(0, (L2 + R) * 0.5, fz), Vector3(2 * hw, R - L2, 0.06), gc)
	for k in 11:
		var mx := -hw + k * 2.6
		var y0 := 3.75 if k == 5 else 0.0
		b.box(false, "steel", Vector3(mx, (y0 + R) * 0.5, fz + 0.06), Vector3(0.1, R - y0, 0.14), mul)
	for s in [-1.7, 1.7]:
		b.box(false, "steel", Vector3(s, 1.9, fz + 0.06), Vector3(0.12, 3.8, 0.16), mul)
	b.box(false, "steel", Vector3(0, 3.78, fz + 0.06), Vector3(3.5, 0.1, 0.16), mul)
	for k in 3:
		var by: float = (BANK_LV[k + 1] if k < 2 else R) - 0.15
		b.box(false, "matte", Vector3(0, by, hd + 0.05), Vector3(2 * hw + 0.2, 0.42, 0.26), white)
		b.box(false, "glow", Vector3(0, by - 0.25, hd + 0.14), Vector3(2 * hw, 0.08, 0.04), K.lin(PAL[[0, 1, 2][k]]))
	# the tower: a mullion grid on every face, some offices lit
	var faces := [[Vector3(0, 0, hd + 0.03), Vector3.RIGHT, 2 * hw, R], [Vector3(0, 0, -hd - 0.03), Vector3.RIGHT, 2 * hw, 0.0],
		[Vector3(-hw - 0.03, 0, 0), Vector3.BACK, 2 * hd, 0.0], [Vector3(hw + 0.03, 0, 0), Vector3.BACK, 2 * hd, 0.0]]
	var warm := ["7a6a4a", "6b5d43", "4a5a6e", "5f5a52"]
	for f in faces:
		var o: Vector3 = f[0]
		var u: Vector3 = f[1]
		var span: float = f[2]
		var y0: float = f[3]
		var thin := Vector3(0.12, 0, 0.12) - u * 0.12
		var cols := int(round(span / 2.6))
		for k in cols + 1:
			var p := o + u * (-span * 0.5 + k * span / cols)
			b.box(false, "steel", p + Vector3(0, (y0 + T) * 0.5, 0), Vector3(0.12, T - y0, 0.12), mul)
		var yy := y0 + 3.6 if y0 > 0.0 else 3.6
		while yy < T - 3.0:
			b.box(false, "steel", o + Vector3(0, yy, 0), u * span + Vector3(0, 0.12, 0) + thin, mul)
			if yy > R + 1.0:
				for k in cols:
					if rng.randf() < 0.3:
						var p2 := o + u * (-span * 0.5 + (k + 0.5) * span / cols) + Vector3(0, yy + 1.8, 0)
						b.box(false, "glow", p2, u * (span / cols - 0.4) + Vector3(0, 2.6, 0) + thin * 0.2, K.lin(warm[rng.randi() % warm.size()]))
			yy += 3.6
	# coloured light up the four corners, and a lit crown with the name
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for k in 10:
				var y1 := T * k / 10.0
				b.box(false, "glow", Vector3(sx * (hw + 0.08), y1 + T / 20.0, sz * (hd + 0.08)), Vector3(0.2, T / 10.0, 0.2),
					K.lin(PAL[[0, 6, 3, 2, 1][int(k / 2)]]))
	b.box(false, "matte", Vector3(0, T - 3.4, 0), Vector3(2 * hw + 0.6, 0.5, 2 * hd + 0.6), white)
	b.box(false, "glow", Vector3(0, T - 3.75, 0), Vector3(2 * hw + 0.5, 0.12, 2 * hd + 0.5), K.lin(PAL[0]))
	for side in [1.0, -1.0]:
		plate(b.root, "sign_bank", Vector3(0, T - 1.55, side * (hd + 0.30)), 6.9, 0.0 if side > 0 else PI, 0.2)
	plate(b.root, "sign_bank", Vector3(0, R + 1.6, hd + 0.30), 6.2, 0.0, 0.2)
	# a canopy over the doors, planters on the forecourt
	b.solid(false, "matte", Vector3(0, 4.35, hd + 1.9), Vector3(9.0, 0.35, 3.8), white)
	b.box(false, "glow", Vector3(0, 4.16, hd + 1.9), Vector3(8.4, 0.02, 3.4), K.lin("fff1d6"))
	b.box(false, "glow", Vector3(0, 4.35, hd + 3.81), Vector3(9.0, 0.14, 0.02), K.lin(PAL[0]))
	plate(b.root, "sign_bank", Vector3(0, 5.12, hd + 3.78), 2.9, 0.0, 0.14)
	for s in [-1.0, 1.0]:
		K.tube(b.st(false, "steel"), Vector3(s * 4.1, F, hd + 3.4), Vector3(s * 4.1, 4.2, hd + 3.4), 0.1, 0.1, 10, K.lin("b8bec6"))
		_coll(b, Vector3(s * 4.1, 2.1, hd + 3.4), Vector3(0.25, 4.2, 0.25))
		b.solid(false, "paint", Vector3(s * 8.6, F + 0.3, hd + 2.2), Vector3(4.0, 0.6, 1.2), K.lin("33373f"))
		b.box(false, "glow", Vector3(s * 8.6, F + 0.12, hd + 2.81), Vector3(3.8, 0.05, 0.02), K.lin(PAL[2]))
		for k in 3:
			_prop(b.root, "potted_plant_04", Vector3(s * 8.6 + (k - 1) * 1.2, F + 0.6, hd + 2.2), rng.randf() * TAU, 3.2)

	_baked(b, "bank", Vector3(hw + 0.6, R + 0.3, hd + 1.2))
	# ---- inside: floors, ceilings, walls in colour
	var ATR := [-6.0, -1.0, 6.0, 7.0]
	var ST1 := [9.4, -3.75, 12.75, 6.25]
	var ST2 := [-12.75, -3.75, -9.4, 6.25]
	var iw := hw - 0.3
	var idp := hd - 0.3
	b.solid(true, "marble", Vector3(0, F * 0.5, 0), Vector3(2 * iw, F, 2 * hd), K.lin("f1eee8"))
	_slab(b, L2, iw, idp, [ATR, ST1], "wood", K.lin("d4b48c"))
	_slab(b, L3, iw, idp, [ATR, ST2], "marble", K.lin("50535c"))
	_slab(b, R, iw, idp, [], "matte", white)
	# the slabs reach on to the front glass
	for sl in [[L2, "wood", "d4b48c"], [L3, "marble", "50535c"], [R, "matte", "f4f2ee"]]:
		var ty: float = sl[0]
		b.solid(true, sl[1], Vector3(0, ty - 0.15, (idp + fz - 0.03) * 0.5), Vector3(2 * iw, 0.3, fz - 0.03 - idp), K.lin(sl[2]))
	# a coloured rose in the floor under the atrium
	var rs := b.st(true, "marble")
	var rc := [[2.6, PAL[0]], [2.2, "f4f2ee"], [1.8, PAL[1]], [1.35, "f4f2ee"], [0.9, PAL[2]], [0.45, PAL[5]]]
	for i in rc.size():
		K.disc(rs, Vector3(0, F + 0.002 + i * 0.002, 4.2), Vector3.UP, rc[i][0], 40, K.lin(rc[i][1]))
	var walls := [["1fb5a8", "f3efe6", "1b2440"], ["ff8a3d", "7a5cff", "f3efe6"], ["e0418f", "8a6446", "2a2140"]]
	for k in 3:
		var y0: float = BANK_LV[k]
		var y1: float = (BANK_LV[k + 1] if k < 2 else R) - 0.3
		var ym := (y0 + y1) * 0.5
		var cl: Array = walls[k]
		b.box(true, "matte", Vector3(-iw + 0.015, ym, 0), Vector3(0.01, y1 - y0, 2 * idp), K.lin(cl[0]))
		b.box(true, "matte", Vector3(iw - 0.015, ym, 0), Vector3(0.01, y1 - y0, 2 * idp), K.lin(cl[1]))
		b.box(true, "matte", Vector3(0, ym, -idp + 0.015), Vector3(2 * iw - 0.04, y1 - y0, 0.01), K.lin(cl[2]))
		# LED strips in the ceiling, away from the atrium and the stairwells
		var cy := y1 - 0.02
		for z in [-9.5, -7.0, -4.6, 8.3, 9.9]:
			b.box(true, "glow", Vector3(0, cy, z), Vector3(2 * iw - 1.0, 0.03, 0.12), K.lin("fff4e0"))
		for x in [-8.0, 8.0]:
			b.box(true, "glow", Vector3(x, cy, 3.0), Vector3(0.12, 0.03, 7.6), K.lin("fff4e0"))
		if k > 0:
			# the atrium's edge: a band of colour and glass balustrades
			var col := K.lin(PAL[[0, 6, 2][k]])
			b.box(true, "glow", Vector3(0, y0 - 0.15, -1.0), Vector3(12.0, 0.1, 0.03), col)
			b.box(true, "glow", Vector3(0, y0 - 0.15, 7.0), Vector3(12.0, 0.1, 0.03), col)
			b.box(true, "glow", Vector3(-6.0, y0 - 0.15, 3.0), Vector3(0.03, 0.1, 8.0), col)
			b.box(true, "glow", Vector3(6.0, y0 - 0.15, 3.0), Vector3(0.03, 0.1, 8.0), col)
			_rail(b, Vector3(-6.0, y0, -1.0), Vector3(-1.2, y0, -1.0), col)
			_rail(b, Vector3(1.2, y0, -1.0), Vector3(6.0, y0, -1.0), col)
			_rail(b, Vector3(-6.0, y0, 7.0), Vector3(6.0, y0, 7.0), col)
			_rail(b, Vector3(-6.0, y0, -1.0), Vector3(-6.0, y0, 7.0), col)
			_rail(b, Vector3(6.0, y0, -1.0), Vector3(6.0, y0, 7.0), col)
	# a skylight over the atrium
	for ix in 3:
		for iz in 2:
			b.box(true, "glow", Vector3(-4.0 + ix * 4.0, R - 0.33, 1.0 + iz * 4.0), Vector3(3.4, 0.03, 3.4), K.lin("e6f4ff"))
	# the stairs: up the right wall to the second floor, up the left wall to the third
	_flight(b, 9.6, 12.6, 6.25, F, -3.75, L2, 9.5, K.lin(PAL[0]))
	b.solid(true, "matte", Vector3(11.1, (F + L2 - 0.3) * 0.5, -3.8), Vector3(3.2, L2 - 0.3 - F, 0.1), K.lin(PAL[0]))
	_rail(b, Vector3(9.4, L2, -3.75), Vector3(9.4, L2, 6.25), K.lin(PAL[6]))
	_rail(b, Vector3(9.4, L2, 6.25), Vector3(12.7, L2, 6.25), K.lin(PAL[6]))
	_flight(b, -12.6, -9.6, -3.75, L2, 6.25, L3, -9.5, K.lin(PAL[1]))
	b.solid(true, "matte", Vector3(-11.1, (L2 + L3 - 0.3) * 0.5, 6.3), Vector3(3.2, L3 - 0.3 - L2, 0.1), K.lin(PAL[1]))
	_rail(b, Vector3(-9.4, L3, -3.75), Vector3(-9.4, L3, 6.25), K.lin(PAL[2]))
	_rail(b, Vector3(-12.7, L3, -3.75), Vector3(-9.4, L3, -3.75), K.lin(PAL[2]))
	_in_label(b, "Zinapoya: 2-qavat", Vector3(11.1, F + 2.9, 7.4), 34, Color(1, 1, 1))
	_in_label(b, "Zinapoya: 3-qavat", Vector3(-11.1, L2 + 2.9, -4.9), 34, Color(1, 1, 1), PI)
	# the glass lift in the middle of the atrium, its doors toward the back: a real cabin that you walk into; it
	# rides up and down its glass shaft, and the doors on each floor slide open only where it stands
	var lift_h := R - F
	var lm := (F + R) * 0.5
	for sx in [-1.1, 1.1]:
		for sz in [-1.0, 1.2]:
			b.box(true, "steel", Vector3(sx, lm, sz), Vector3(0.12, lift_h, 0.12), K.lin("c0c6cc"))
	b.box(true, "glass", Vector3(-1.1, lm, 0.1), Vector3(0.03, lift_h, 2.2), K.lin("d5ecf2"))
	b.box(true, "glass", Vector3(1.1, lm, 0.1), Vector3(0.03, lift_h, 2.2), K.lin("d5ecf2"))
	b.box(true, "glass", Vector3(0, lm, 1.2), Vector3(2.2, lift_h, 0.03), K.lin("d5ecf2"))
	_coll(b, Vector3(-1.13, lm, 0.1), Vector3(0.06, lift_h, 2.3))
	_coll(b, Vector3(1.13, lm, 0.1), Vector3(0.06, lift_h, 2.3))
	_coll(b, Vector3(0, lm, 1.23), Vector3(2.3, lift_h, 0.06))
	var hall_doors := []
	for k in 3:
		var y0: float = BANK_LV[k]
		var y1: float = (BANK_LV[k + 1] if k < 2 else R) - 0.3
		b.box(true, "steel", Vector3(0, y0 + 2.45, -1.03), Vector3(2.2, 0.1, 0.06), K.lin("6f7882"))
		b.box(true, "glass", Vector3(0, (y0 + 2.5 + y1 + 0.3) * 0.5, -1.0), Vector3(2.2, y1 + 0.3 - y0 - 2.5, 0.03), K.lin("d5ecf2"))
		# a dark plate over the doors: LIFT and the floor, with the floor's colour in a strip under it
		b.box(true, "paint", Vector3(0, y0 + 2.86, -1.05), Vector3(1.05, 0.54, 0.02), K.lin("1b2a3a"))
		b.box(true, "glow", Vector3(0, y0 + 2.57, -1.065), Vector3(1.05, 0.05, 0.01), K.lin(PAL[[0, 6, 2][k]]))
		var lt := _in_label(b, "LIFT\n%d-QAVAT" % (k + 1), Vector3(0, y0 + 2.87, -1.07), 17, Color(1, 1, 1), PI)
		if lt:
			lt.line_spacing = -2.0
		# the call button beside the doors
		b.box(true, "steel", Vector3(-1.45, y0 + 1.15, -1.04), Vector3(0.16, 0.26, 0.03), K.lin("39414a"))
		b.box(true, "glow", Vector3(-1.45, y0 + 1.15, -1.06), Vector3(0.07, 0.07, 0.01), K.lin("ffd27a"))
		# two sliding leaves (meshes) and the body that keeps people out of the shaft while they are shut
		var leaves := []
		for side in [-1.0, 1.0]:
			var lp := {}
			_lift_leaf(lp, 0.56, 2.4)
			var leaf := _kit_mesh(lp)
			leaf.position = Vector3(side * 0.28, y0 + 1.2, -1.02)
			b.root.add_child(leaf)
			leaves.append([leaf, side])
		var gate := StaticBody3D.new()
		var gcs := CollisionShape3D.new()
		var gsh := BoxShape3D.new()
		gsh.size = Vector3(2.2, 2.4, 0.12)
		gcs.shape = gsh
		gcs.position = Vector3(0, y0 + 1.2, -1.04)
		gate.add_child(gcs)
		b.root.add_child(gate)
		hall_doors.append({"leaves": leaves, "shape": gcs})
	var cabin := AnimatableBody3D.new()
	cabin.sync_to_physics = false
	var cparts := {}
	var cs1 := StreetKit._st(cparts, "steel")
	# a steel tray with an oak floor, four slim posts, glass between them over a kick plate, a rail to hold on to
	K.box(cs1, Vector3(0, 0.045, 0), Vector3(1.9, 0.09, 1.9), K.lin("8f959b"))
	K.box(StreetKit._st(cparts, "matte"), Vector3(0, 0.1, 0), Vector3(1.82, 0.012, 1.82), K.lin("8a6a4c"))
	K.box(cs1, Vector3(0, 2.56, 0), Vector3(1.9, 0.08, 1.9), K.lin("8f959b"))
	K.box(StreetKit._st(cparts, "matte"), Vector3(0, 2.515, 0), Vector3(1.84, 0.01, 1.84), K.lin("ece9e2"))
	for e in [[Vector3(0, 2.507, 0.62), Vector3(1.32, 0.008, 0.05)], [Vector3(0, 2.507, -0.62), Vector3(1.32, 0.008, 0.05)],
			[Vector3(0.635, 2.507, 0), Vector3(0.05, 0.008, 1.19)], [Vector3(-0.635, 2.507, 0), Vector3(0.05, 0.008, 1.19)]]:
		K.box(StreetKit._st(cparts, "glow"), e[0], e[1], K.lin("fff1dc"))
	for sx in [-0.925, 0.925]:
		for sz in [-0.925, 0.925]:
			K.box(cs1, Vector3(sx, 1.3, sz), Vector3(0.045, 2.44, 0.045), K.lin("c9d1d8"))
	var cg := StreetKit._st(cparts, "glass")
	for w in [[Vector3(0, 0, 0.935), Vector3(1.8, 0, 0.012), Vector3(0, 0, -0.05), Vector3.RIGHT], [Vector3(-0.935, 0, 0), Vector3(0.012, 0, 1.8), Vector3(0.05, 0, 0), Vector3.BACK],
			[Vector3(0.935, 0, 0), Vector3(0.012, 0, 1.8), Vector3(-0.05, 0, 0), Vector3.BACK]]:
		var o: Vector3 = w[0]
		var sz2: Vector3 = w[1]
		K.box(cg, o + Vector3(0, 1.42, 0), sz2 + Vector3(0, 2.16, 0), K.lin("d5ecf2"))
		K.box(cs1, o + Vector3(0, 0.215, 0), sz2 * 1.0 + Vector3(0, 0.23, 0) + (Vector3(0, 0, 0.012) if sz2.x > 1.0 else Vector3(0.012, 0, 0)), K.lin("b7bdc3"))
		K.tube(cs1, o + (w[2] as Vector3) * 1.4 + Vector3(0, 0.95, 0) - (w[3] as Vector3) * 0.78, o + (w[2] as Vector3) * 1.4 + Vector3(0, 0.95, 0) + (w[3] as Vector3) * 0.78, 0.019, 0.019, 12, K.lin("dfe2e5"))
		for q in [-0.6, 0.6]:
			K.tube(cs1, o + (w[3] as Vector3) * q + Vector3(0, 0.95, 0), o + (w[2] as Vector3) * 1.4 + (w[3] as Vector3) * q + Vector3(0, 0.95, 0), 0.009, 0.009, 8, K.lin("b7bdc3"))
	# the button panel inside, by the door: black glass with a lit ring for each floor
	K.box(StreetKit._st(cparts, "paint"), Vector3(0.89, 1.3, -0.72), Vector3(0.03, 0.56, 0.2), K.lin("15171a"))
	K.box(cs1, Vector3(0.898, 1.3, -0.72), Vector3(0.03, 0.58, 0.22), K.lin("c9d1d8"))
	for k in 3:
		K.ring(StreetKit._st(cparts, "glow"), Vector3(0.874, 1.14 + k * 0.14, -0.72), Vector3.LEFT, 0.032, 0.004, 24, K.lin("ffe9c4"), 6)
		K.lathe(cs1, Vector3(0.875, 1.14 + k * 0.14, -0.72), Vector3.LEFT, [Vector2(0.027, 0.0), Vector2(0.025, 0.006), Vector2(0.0, 0.007)], 20, K.lin("dfe2e5"))
	var cmi := MeshInstance3D.new()
	cmi.mesh = StreetKit.finish(cparts)
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cmi.visibility_range_end = 70.0
	cabin.add_child(cmi)
	var shows := _label(cabin, "1", Vector3(0, 2.25, -0.88), 30, Color(1.0, 0.85, 0.4), PI)
	var cfl := CollisionShape3D.new()
	var cfsh := BoxShape3D.new()
	cfsh.size = Vector3(1.9, 0.1, 1.9)
	cfl.shape = cfsh
	cfl.position = Vector3(0, 0.05, 0)
	cabin.add_child(cfl)
	var cdoor := CollisionShape3D.new()
	var cdsh := BoxShape3D.new()
	cdsh.size = Vector3(1.9, 2.3, 0.08)
	cdoor.shape = cdsh
	cdoor.position = Vector3(0, 1.25, -0.93)
	cabin.add_child(cdoor)
	var cleaves := []
	for side in [-1.0, 1.0]:
		var lp2 := {}
		_lift_leaf(lp2, 0.5, 2.3)
		var leaf2 := _kit_mesh(lp2)
		leaf2.position = Vector3(side * 0.25, 1.25, -0.93)
		cabin.add_child(leaf2)
		cleaves.append([leaf2, side])
	cabin.position = Vector3(0, F - 0.1, 0.1)
	b.root.add_child(cabin)
	var ding := AudioStreamPlayer3D.new()
	ding.stream = _ding_wav()
	ding.unit_size = 6.0
	ding.max_db = -4.0
	cabin.add_child(ding)
	# a hanging piece of coloured light panels, spiralling up round the lift
	for i in 18:
		var ang := TAU * i / 7.3
		var p := Vector3(cos(ang) * 4.3, 6.0 + i * 0.4, 3.6 + sin(ang) * 2.1)
		var bs := Basis(Vector3.UP, PI * 0.5 - ang)
		K.box(b.st(true, "glow"), Vector3.ZERO, Vector3(0.95, 0.6, 0.03), K.lin(PAL[i % PAL.size()]), 0.0, Transform3D(bs, p))
		K.box(b.st(true, "paint"), Vector3.ZERO, Vector3(1.05, 0.7, 0.02), K.lin("f4f2ee"), 0.0, Transform3D(bs, p))
		K.tube(b.st(true, "steel"), p + Vector3(0, 0.38, 0), Vector3(p.x, R - 0.3, p.z), 0.008, 0.008, 4, K.lin("d0d4d8"), 0.0, false)

	# ---- the cash hall (first floor)
	# ATMs on the teal wall, the exchange rates, a lounge by the window
	for i in 3:
		var ap := Vector3(-iw + 0.4, F, 1.4 + i * 1.4)
		_coll(b, ap + Vector3(0.05, 0.85, 0), Vector3(0.8, 1.7, 0.9))
		_atm(b, ap, K.lin(PAL[[3, 6, 2][i]]))
	_in_label(b, "BANKOMAT 24/7", Vector3(-iw + 0.07, F + 2.3, 2.8), 40, Color(1, 1, 1), PI * 0.5)
	b.box(true, "glow", Vector3(-iw + 0.06, F + 2.5, -2.6), Vector3(0.04, 2.0, 3.0), K.lin("0f1a2e"))
	var rates := _in_label(b, "VALYUTA KURSLARI\nUSD     12 850\nEUR     13 940\nRUB          142\nKZT          25.6",
		Vector3(-iw + 0.09, F + 2.5, -2.6), 34, Color(1.0, 0.85, 0.35), PI * 0.5)
	if rates:
		rates.line_spacing = 6.0
	_prop(b.root, "wall_clock", Vector3(-iw + 0.06, F + 3.95, -2.6), PI * 0.5, 2.2)
	_prop(b.root, "sofa_03", Vector3(-iw + 0.55, F, 7.9), PI * 0.5)
	_sit_prop(b.root, Vector3(-iw + 0.55, F, 7.9), PI * 0.5, SOFA3_H, SOFA3_FWD, [-0.8, 0.0, 0.8])
	_coll(b, Vector3(-iw + 0.55, F + 0.45, 7.9), Vector3(0.95, 0.9, 2.8))
	_prop(b.root, "coffee_table_round_01", Vector3(-10.0, F, 7.9))
	_coll(b, Vector3(-10.0, F + 0.25, 7.9), Vector3(1.2, 0.5, 1.2))
	for z in [6.6, 9.2]:
		_prop(b.root, "modern_arm_chair_01", Vector3(-8.4, F, z), -PI * 0.5)
		_sit_prop(b.root, Vector3(-8.4, F, z), -PI * 0.5, 0.44, 0.0, [0.0])
		_coll(b, Vector3(-8.4, F + 0.5, z), Vector3(0.9, 1.0, 0.85))
	# a round information desk with a teal ring of light
	var dc := Vector3(-4.5, F, 3.5)
	K.tube(b.st(true, "paint"), dc, dc + Vector3(0, 1.05, 0), 1.1, 1.1, 28, K.lin("f6f6f4"), 0.25, false)
	K.disc(b.st(true, "marble"), dc + Vector3(0, 1.06, 0), Vector3.UP, 1.18, 28, K.lin("2b2d33"))
	K.tube(b.st(true, "glow"), dc + Vector3(0, 0.12, 0), dc + Vector3(0, 0.18, 0), 1.12, 1.12, 28, K.lin(PAL[0]), 0.25, false)
	var dcs := CollisionShape3D.new()
	var dcy := CylinderShape3D.new()
	dcy.radius = 1.15
	dcy.height = 1.1
	dcs.shape = dcy
	dcs.position = dc + Vector3(0, 0.55, 0)
	b.body.add_child(dcs)
	b.box(true, "paint", dc + Vector3(0, 0.66, 1.13), Vector3(1.25, 0.32, 0.03), K.lin("1b2a3a"))
	_in_label(b, "MA'LUMOT", dc + Vector3(0, 0.66, 1.15), 26, Color(1, 1, 1))
	# a ticket machine for the queue
	_ticket_kiosk(b, Vector3(3.0, F, 7.0), K.lin(PAL[1]))
	# a lounge on the right, under the window
	for x in [5.0, 7.6]:
		_prop(b.root, "sofa_01", Vector3(x, F, 10.15), PI)
		_sit_prop(b.root, Vector3(x, F, 10.15), PI, 0.47, 0.05, [-0.38, 0.38])
		_coll(b, Vector3(x, F + 0.4, 10.15), Vector3(1.6, 0.8, 0.7))
	_prop(b.root, "modern_coffee_table_01", Vector3(6.3, F, 9.0), PI * 0.5)
	_coll(b, Vector3(6.3, F + 0.2, 9.0), Vector3(1.2, 0.4, 0.6))
	for p in [Vector3(-12.0, F, 10.3), Vector3(-12.0, F, 5.5), Vector3(8.9, F, 10.3), Vector3(-7.0, F, -3.0), Vector3(7.0, F, -3.0)]:
		K.tube(b.st(true, "paint"), p, p + Vector3(0, 0.55, 0), 0.32, 0.4, 16, K.lin(PAL[rng.randi() % PAL.size()]), 0.0)
		_prop(b.root, "potted_plant_04", p + Vector3(0, 0.5, 0), rng.randf() * TAU, 4.5)
		_coll(b, p + Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.8))
	# the teller counter: white, a teal line of light, glass above, four numbered windows
	var cz := -4.6
	b.solid(true, "paint", Vector3(0, F + 0.55, cz), Vector3(15.0, 1.1, 0.8), K.lin("f7f7f5"))
	b.box(true, "marble", Vector3(0, F + 1.13, cz + 0.05), Vector3(15.2, 0.06, 1.0), K.lin("2b2d33"))
	b.box(true, "glow", Vector3(0, F + 0.12, cz + 0.41), Vector3(15.0, 0.06, 0.02), K.lin(PAL[0]))
	b.solid(true, "glass", Vector3(0, F + 1.78, cz - 0.2), Vector3(15.0, 1.25, 0.03), K.lin("d5e4ea"))
	var wx := [-5.6, -1.9, 1.9, 5.6]
	for i in 4:
		var x: float = wx[i]
		b.box(true, "glow", Vector3(x, F + 2.7, cz - 0.2), Vector3(0.9, 0.45, 0.04), K.lin(PAL[[0, 1, 2, 3][i]]))
		_in_label(b, str(i + 1), Vector3(x, F + 2.7, cz - 0.17), 48, Color(1, 1, 1))
		b.box(true, "paint", Vector3(x + 0.45, F + 1.42, cz - 0.4), Vector3(0.5, 0.34, 0.04), K.lin("15171a"))
		b.box(true, "glow", Vector3(x + 0.45, F + 1.42, cz - 0.37), Vector3(0.44, 0.28, 0.01), K.lin("3a6ea8"))
	_in_label(b, "KASSA", Vector3(0, F + 3.45, cz - 0.15), 64, Color(0.1, 0.55, 0.52))
	# the back wall: the bank's name in light
	if not b.baked:
		plate(b.root, "sign_bank", Vector3(-6.0, F + 4.05, -idp + 0.10), 2.5, 0.0, 0.05)
	b.box(true, "glow", Vector3(-6.0, F + 3.62, -idp + 0.05), Vector3(5.6, 0.05, 0.02), K.lin(PAL[5]))
	# two desks for the staff, with laptops
	for x in [-9.0, -4.8]:
		_prop(b.root, "metal_office_desk", Vector3(x, F, -8.2))
		_prop(b.root, "classic_laptop", Vector3(x, F + 0.79, -8.2), PI, 0.8)
		_prop(b.root, "greenchair_01", Vector3(x, F, -7.0), PI)
		_coll(b, Vector3(x, F + 0.4, -8.2), Vector3(2.0, 0.8, 0.95))
	# the vault: a steel room with a round door and a thick window onto shelves of gold and money
	var vz := -7.6
	var vcol := K.lin("5a6270")
	var vh := L2 - 0.3 - F
	b.solid(true, "paint", Vector3(1.75, F + vh * 0.5, vz), Vector3(0.5, vh, 0.3), vcol)
	# the vault's doorway (x 5.4..7.4, 2.6 m high) with a steel frame; the door itself swings on a hinge
	b.solid(true, "paint", Vector3(4.7, F + vh * 0.5, vz), Vector3(1.4, vh, 0.3), vcol)
	b.solid(true, "paint", Vector3(8.3, F + vh * 0.5, vz), Vector3(1.8, vh, 0.3), vcol)
	b.solid(true, "paint", Vector3(6.4, (F + 2.6 + F + vh) * 0.5, vz), Vector3(2.0, vh - 2.6, 0.3), vcol)
	for fx in [5.32, 7.48]:
		b.box(true, "steel", Vector3(fx, F + 1.34, vz + 0.17), Vector3(0.16, 2.68, 0.05), K.lin("b5b9bd"))
	b.box(true, "steel", Vector3(6.4, F + 2.68, vz + 0.17), Vector3(2.32, 0.16, 0.05), K.lin("b5b9bd"))
	b.solid(true, "paint", Vector3(3.0, F + 0.45, vz), Vector3(2.0, 0.9, 0.3), vcol)
	b.solid(true, "paint", Vector3(3.0, (2.7 + F + vh) * 0.5, vz), Vector3(2.0, F + vh - 2.7, 0.3), vcol)
	b.solid(true, "glass", Vector3(3.0, 1.8, vz), Vector3(2.0, 1.8, 0.06), K.lin("bcd6de"))
	b.solid(true, "paint", Vector3(1.5, F + vh * 0.5, (vz - idp) * 0.5), Vector3(0.3, vh, idp + vz), vcol)
	b.solid(true, "paint", Vector3(9.2, F + vh * 0.5, (vz - idp) * 0.5), Vector3(0.3, vh, idp + vz), vcol)
	for lvl in 3:
		var sy := F + 0.5 + lvl * 0.7
		b.box(true, "steel", Vector3(5.3, sy, -10.1), Vector3(7.0, 0.04, 0.8), K.lin("b5bac0"))
		for k in 12:
			var gx := 2.2 + k * 0.55
			if (k + lvl) % 3 == 0:
				b.box(true, "paint", Vector3(gx, sy + 0.1, -10.1), Vector3(0.4, 0.16, 0.6), K.lin("3f7a3a"))
			else:
				b.box(true, "steel", Vector3(gx, sy + 0.06, -10.1), Vector3(0.42, 0.1, 0.2), K.lin("e0b24a"))
				b.box(true, "steel", Vector3(gx, sy + 0.16, -10.1), Vector3(0.36, 0.1, 0.18), K.lin("e0b24a"))
	b.box(true, "glow", Vector3(5.3, L2 - 0.33, -9.2), Vector3(6.5, 0.02, 2.4), K.lin("fff0c8"))
	_in_label(b, "SEYF", Vector3(6.4, F + 3.85, vz + 0.17), 44, Color(1.0, 0.85, 0.4))
	_coll(b, Vector3(5.3, F + 1.1, -10.1), Vector3(7.0, 2.2, 0.8))
	var heist := _vault_kit(b.root, Vector3(7.4, F, vz), F, idp)
	# safe-deposit boxes behind the stairs
	for r in 5:
		for k in 6:
			var lp := Vector3(9.95 + k * 0.45, F + 0.45 + r * 0.5, -idp + 0.18)
			b.box(true, "steel", lp, Vector3(0.42, 0.46, 0.3), K.lin("aab0b6"))
			b.box(true, "steel", lp + Vector3(0, 0, 0.16), Vector3(0.06, 0.06, 0.03), K.lin("e0b24a"))
	_coll(b, Vector3(11.1, F + 1.4, -idp + 0.18), Vector3(2.8, 2.6, 0.32))
	_prop(b.root, "security_camera_01", Vector3(-iw + 0.3, L2 - 0.6, idp - 0.4), PI * 0.75)
	_prop(b.root, "security_camera_01", Vector3(iw - 0.3, L2 - 0.6, -idp + 0.4), -PI * 0.25)

	# ---- the business centre (second floor)
	var mz := -6.0
	b.solid(true, "glass", Vector3(-9.65, L2 + 2.2, mz), Vector3(6.1, 4.4, 0.04), K.lin("d5e4ea"))
	b.solid(true, "glass", Vector3(-4.7, L2 + 2.2, mz), Vector3(1.4, 4.4, 0.04), K.lin("d5e4ea"))
	b.solid(true, "glass", Vector3(-4.0, L2 + 2.2, (mz - idp) * 0.5), Vector3(0.04, 4.4, idp + mz), K.lin("d5e4ea"))
	b.box(true, "steel", Vector3(-8.35, L2 + 4.42, mz), Vector3(8.7, 0.06, 0.08), K.lin("6f7882"))
	b.box(true, "glow", Vector3(-8.35, L2 + 1.0, mz + 0.03), Vector3(8.7, 0.05, 0.01), K.lin(PAL[1]))
	_in_label(b, "MAJLISLAR ZALI", Vector3(-9.0, L2 + 2.6, mz + 0.05), 40, Color(0.95, 0.5, 0.2))
	b.solid(true, "wood", Vector3(-8.4, L2 + 0.74, -8.35), Vector3(5.0, 0.06, 1.4), K.lin("efe7dc"))
	b.solid(true, "paint", Vector3(-8.4, L2 + 0.36, -8.35), Vector3(4.2, 0.7, 0.4), K.lin("2b2e35"))
	for i in 3:
		var x := -10.2 + i * 1.8
		_prop(b.root, "greenchair_01", Vector3(x, L2, -7.3), PI)
		_prop(b.root, "greenchair_01", Vector3(x, L2, -9.4))
	b.box(true, "glow", Vector3(-8.4, L2 + 2.3, -idp + 0.05), Vector3(3.8, 2.1, 0.02), K.lin("13203a"))
	for k in 6:
		var bh := 0.3 + k * 0.22
		b.box(true, "glow", Vector3(-9.8 + k * 0.5, L2 + 1.5 + bh * 0.5, -idp + 0.07), Vector3(0.32, bh, 0.01), K.lin(PAL[k]))
	_in_label(b, "O'SISH  +38%", Vector3(-8.4, L2 + 3.0, -idp + 0.08), 30, Color(1, 1, 1))
	# open-plan desks
	for i in 3:
		var x := 1.5 + i * 3.0
		_prop(b.root, "metal_office_desk", Vector3(x, L2, -8.3))
		_prop(b.root, "classic_laptop", Vector3(x - 0.4, L2 + 0.79, -8.3), PI, 0.8)
		_prop(b.root, "potted_plant_04", Vector3(x + 0.7, L2 + 0.79, -8.4), rng.randf() * TAU, 1.0)
		_coll(b, Vector3(x, L2 + 0.4, -8.3), Vector3(2.0, 0.8, 0.95))
	_prop(b.root, "modern_arm_chair_01", Vector3(4.5, L2, -9.4))
	# a bright corner of beanbags on a lime rug, and a lounge by the window
	K.disc(b.st(true, "matte"), Vector3(-10.0, L2 + 0.004, 8.6), Vector3.UP, 2.0, 32, K.lin(PAL[4]))
	for p in [Vector3(-11.4, L2, 8.0), Vector3(-10.0, L2, 9.7), Vector3(-8.6, L2, 8.1)]:
		_prop(b.root, "ottoman_01", p, rng.randf() * TAU, 1.1)
		_coll(b, p + Vector3(0, 0.33, 0), Vector3(0.9, 0.66, 0.9))
	K.disc(b.st(true, "matte"), Vector3(9.4, L2 + 0.004, 8.7), Vector3.UP, 2.1, 32, K.lin(PAL[3]))
	for x in [8.0, 10.6]:
		_prop(b.root, "mid_century_lounge_chair", Vector3(x, L2, 9.6), PI)
		_sit_prop(b.root, Vector3(x, L2, 9.6), PI, 0.42, 0.24, [0.0])
		_coll(b, Vector3(x, L2 + 0.5, 9.6), Vector3(1.0, 1.0, 1.1))
	_prop(b.root, "modern_coffee_table_01", Vector3(9.3, L2, 8.1), PI * 0.5)
	_coll(b, Vector3(9.3, L2 + 0.2, 8.1), Vector3(1.2, 0.4, 0.6))
	for p in [Vector3(-7.0, L2, 10.3), Vector3(12.0, L2, 10.3), Vector3(6.8, L2, -2.0)]:
		K.tube(b.st(true, "paint"), p, p + Vector3(0, 0.55, 0), 0.32, 0.4, 16, K.lin(PAL[rng.randi() % PAL.size()]), 0.0)
		_prop(b.root, "potted_plant_04", p + Vector3(0, 0.5, 0), rng.randf() * TAU, 4.5)
		_coll(b, p + Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.8))

	# ---- the VIP floor (third floor)
	var vf := -5.5
	b.solid(true, "glass", Vector3(4.4, L3 + 2.2, vf), Vector3(4.8, 4.4, 0.04), K.lin("d5e4ea"))
	b.solid(true, "glass", Vector3(10.35, L3 + 2.2, vf), Vector3(4.7, 4.4, 0.04), K.lin("d5e4ea"))
	b.solid(true, "glass", Vector3(2.0, L3 + 2.2, (vf - idp) * 0.5), Vector3(0.04, 4.4, idp + vf), K.lin("d5e4ea"))
	b.box(true, "steel", Vector3(7.35, L3 + 4.42, vf), Vector3(10.7, 0.06, 0.08), K.lin("c9a24a"))
	_in_label(b, "DIREKTOR", Vector3(4.4, L3 + 2.6, vf + 0.05), 38, Color(0.85, 0.65, 0.3))
	_prop(b.root, "metal_office_desk", Vector3(7.4, L3, -8.6))
	_prop(b.root, "classic_laptop", Vector3(7.4, L3 + 0.79, -8.6), PI, 0.8)
	_coll(b, Vector3(7.4, L3 + 0.4, -8.6), Vector3(2.0, 0.8, 0.95))
	_prop(b.root, "modern_arm_chair_01", Vector3(7.4, L3, -9.7))
	for x in [6.4, 8.4]:
		_prop(b.root, "mid_century_lounge_chair", Vector3(x, L3, -7.1), PI)
	_prop(b.root, "sofa_03", Vector3(iw - 0.55, L3, -8.2), -PI * 0.5)
	_sit_prop(b.root, Vector3(iw - 0.55, L3, -8.2), -PI * 0.5, SOFA3_H, SOFA3_FWD, [-0.8, 0.0, 0.8])
	_coll(b, Vector3(iw - 0.55, L3 + 0.45, -8.2), Vector3(0.95, 0.9, 2.8))
	for k in 3:
		b.box(true, "glow", Vector3(4.2 + k * 1.6, L3 + 2.5, -idp + 0.06), Vector3(1.2, 1.6, 0.02), K.lin(PAL[[2, 5, 6][k]]))
		b.box(true, "glow", Vector3(4.2 + k * 1.6, L3 + 2.5, -idp + 0.07), Vector3(0.7, 0.9, 0.01), K.lin(PAL[[3, 1, 0][k]]))
	# the stock-market wall
	b.box(true, "glow", Vector3(-6.4, L3 + 2.4, -idp + 0.06), Vector3(9.0, 3.2, 0.02), K.lin("0e1626"))
	for k in 16:
		var bh2 := 0.4 + absf(sin(k * 1.7)) * 1.6
		b.box(true, "glow", Vector3(-10.2 + k * 0.5, L3 + 1.1 + bh2 * 0.5, -idp + 0.08), Vector3(0.3, bh2, 0.01),
			K.lin("3bd16f" if sin(k * 2.3) > -0.3 else "e5484d"))
	_in_label(b, "BIRJA   QRL +4.2%   USD 12 850   OLTIN +1.1%", Vector3(-6.4, L3 + 3.65, -idp + 0.09), 30, Color(1.0, 0.85, 0.35))
	for x in [-9.0, -7.0, -5.0]:
		_prop(b.root, "greenchair_01", Vector3(x, L3, -7.6), PI)
	# the cafe: a bar with stools, little tables by the window
	b.solid(true, "paint", Vector3(10.45, L3 + 0.52, 7.2), Vector3(3.9, 1.05, 0.7), K.lin("f7f7f5"))
	b.box(true, "marble", Vector3(10.45, L3 + 1.07, 7.2), Vector3(4.0, 0.05, 0.85), K.lin("2b2d33"))
	b.box(true, "glow", Vector3(10.45, L3 + 0.15, 7.56), Vector3(3.9, 0.06, 0.02), K.lin(PAL[2]))
	b.solid(true, "paint", Vector3(10.5, L3 + 0.48, 5.4), Vector3(3.8, 0.95, 0.6), K.lin("3a2f2a"))
	b.box(true, "steel", Vector3(9.6, L3 + 1.2, 5.4), Vector3(0.6, 0.5, 0.45), K.lin("c0c6cc"))
	b.box(true, "glow", Vector3(11.4, L3 + 2.2, 5.1), Vector3(2.0, 1.0, 0.03), K.lin("2a1a14"))
	_in_label(b, "KAFE\nQahva  $5\nChoy  $3", Vector3(11.4, L3 + 2.2, 5.13), 26, Color(1.0, 0.8, 0.45))
	for k in 4:
		_prop(b.root, "bar_chair_round_01", Vector3(9.0 + k * 1.0, L3, 8.1), rng.randf() * TAU)
	_coll(b, Vector3(10.5, L3 + 0.4, 8.1), Vector3(3.9, 0.8, 0.5))
	_prop(b.root, "coffee_table_round_01", Vector3(4.6, L3, 9.4), 0.0, 0.8)
	_prop(b.root, "greenchair_01", Vector3(3.5, L3, 9.4), PI * 0.5)
	_prop(b.root, "greenchair_01", Vector3(5.7, L3, 9.4), -PI * 0.5)
	_sit_prop(b.root, Vector3(3.5, L3, 9.4), PI * 0.5, 0.47, 0.0, [0.0])
	_sit_prop(b.root, Vector3(5.7, L3, 9.4), -PI * 0.5, 0.47, 0.0, [0.0])
	_coll(b, Vector3(4.6, L3 + 0.3, 9.4), Vector3(3.0, 0.6, 1.1))
	_prop(b.root, "sofa_01", Vector3(-7.6, L3, 10.15), PI)
	_sit_prop(b.root, Vector3(-7.6, L3, 10.15), PI, 0.47, 0.05, [-0.38, 0.38])
	_coll(b, Vector3(-7.6, L3 + 0.4, 10.15), Vector3(1.6, 0.8, 0.7))
	for p in [Vector3(-5.0, L3, 10.3), Vector3(2.0, L3, 10.3), Vector3(-6.8, L3, -2.0)]:
		K.tube(b.st(true, "paint"), p, p + Vector3(0, 0.55, 0), 0.32, 0.4, 16, K.lin(PAL[rng.randi() % PAL.size()]), 0.0)
		_prop(b.root, "potted_plant_04", p + Vector3(0, 0.5, 0), rng.randf() * TAU, 4.5)
		_coll(b, p + Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.8))
	for k in 3:
		_in_label(b, BANK_FLOORS[k], Vector3(-3.4, float(BANK_LV[k]) + 2.9, -1.05), 26, Color(1, 1, 1), PI)

	for lv in [F, L2, L3]:
		_fire_kit(b, Vector3(iw, lv, 0.6), -1.0)
	# what only the room from Blender has: benches and cabinets by the counter, the cafe's back wall, shelves, plants
	_more_solid(b, [[Vector3(-3.9, F + 0.25, -1.95), Vector3(1.5, 0.5, 0.46)], [Vector3(4.15, F + 0.25, -1.95), Vector3(1.5, 0.5, 0.46)],
		[Vector3(-0.51, F + 0.56, -10.4), Vector3(2.48, 1.12, 0.5)], [Vector3(10.85, L2 + 0.56, -10.43), Vector3(3.1, 1.12, 0.5)],
		[Vector3(10.55, L3 + 1.5, 5.03), Vector3(4.2, 3.0, 0.1)], [Vector3(3.4, L3 + 1.17, -10.5), Vector3(2.1, 2.35, 0.4)],
		[Vector3(2.6, L3 + 0.5, -6.1), Vector3(0.7, 1.0, 0.7)], [Vector3(11.9, L3 + 0.5, -10.2), Vector3(0.7, 1.0, 0.7)]])
	_finish(b, {"marble": _marble, "wood": _wood, "tglass": _tglass})
	_bare = false
	_in_light(b, Vector3(0.0, 4.2, -2.5), 16.0, 1.0)
	_in_light(b, Vector3(0.0, 4.2, 8.0), 13.0, 0.8)
	_in_light(b, Vector3(0.0, 9.3, 2.0), 17.0, 0.9)
	_in_light(b, Vector3(0.0, 14.3, 2.0), 17.0, 0.9)
	var place := {"kind": "bank", "root": b.root, "doors": _doors(b, Vector3(0, F, fz), 3.4, 3.6),
		"half": Vector3(hw, R, hd), "levels": BANK_LV, "top": R, "staff": [], "people": [], "robbed": 0.0, "fear": 0.0,
		"lift": {"cabin": cabin, "level": 0, "target": 0, "state": "closed", "door": 0.0, "t": 0.0, "hall": hall_doors,
			"cdoor": cdoor, "cleaves": cleaves, "shows": shows, "ding": ding}, "heist": heist}
	# people: tellers, the desk, the offices, a barista; customers, a guard, visitors upstairs
	if not _staff.is_empty():
		var sp := [[Vector3(-5.6, F, -5.5), 0.0], [Vector3(-1.9, F, -5.5), 0.0], [Vector3(1.9, F, -5.5), 0.0],
			[Vector3(-4.5, F, 3.5), 0.0], [Vector3(-9.0, F, -9.2), 0.0], [Vector3(-11.6, L2, -8.35), PI * 0.5],
			[Vector3(1.5, L2, -9.3), 0.0], [Vector3(10.4, L3, 6.3), 0.0], [Vector3(4.0, L3, -8.2), PI * 0.5]]
		for i in sp.size():
			place.staff.append(_npc(b.root, _staff[i % _staff.size()], sp[i][0], sp[i][1]))
	if not _people.is_empty():
		place.people.append(_npc(b.root, _people[0], Vector3(2.6, F, 9.6), PI))
		var loops := [
			[Vector3(-5.6, F, -3.3), Vector3(-10.9, F, 1.5), Vector3(-10.9, F, 4.5)],
			[Vector3(-1.9, F, -3.3), Vector3(-2.0, F, 8.5), Vector3(3.0, F, 6.2), Vector3(2.6, F, -3.0)],
			[Vector3(5.6, F, -3.3), Vector3(7.5, F, 4.0), Vector3(6.0, F, 7.6)],
			[Vector3(-7.6, L2, -3.0), Vector3(7.6, L2, -3.0), Vector3(7.6, L2, 8.0), Vector3(-7.6, L2, 8.0)],
			[Vector3(-7.6, L3, -3.0), Vector3(7.6, L3, -3.0), Vector3(7.6, L3, 8.0), Vector3(-7.6, L3, 8.0)],
		]
		for i in loops.size():
			var lp: Array = loops[i]
			place.people.append(_npc(b.root, _people[(i + 1) % _people.size()], lp[0], 0.0, lp))
	places.append(place)


## a cash machine with its back to a wall, facing +X: a white cabinet under a coloured hood with a lit name strip, a
## screen set back in a dark bezel and tipped up toward you, a sloping keypad between two privacy wings, a card slot
## with a green light, a cash shutter and a receipt slot
func _atm(b: Build, ap: Vector3, brand: Color) -> void:
	var white := K.lin("eef1f4")
	var dark := K.lin("1d2126")
	var steel := K.lin("aeb3b8")
	K.box(b.st(true, "paint"), ap + Vector3(0, 0.5, 0), Vector3(0.7, 1.0, 0.9), white)
	K.box(b.st(true, "matte"), ap + Vector3(0.345, 0.06, 0), Vector3(0.02, 0.12, 0.88), dark)
	K.box(b.st(true, "paint"), ap + Vector3(-0.08, 1.35, 0), Vector3(0.54, 0.7, 0.9), white)
	# the hood and its lit strip
	K.box(b.st(true, "paint"), ap + Vector3(0.04, 1.76, 0), Vector3(0.86, 0.12, 0.96), brand)
	K.box(b.st(true, "glow"), ap + Vector3(0.475, 1.76, 0), Vector3(0.01, 0.07, 0.86), brand.lightened(0.35))
	K.box(b.st(true, "glow"), ap + Vector3(0.36, 1.695, 0), Vector3(0.12, 0.01, 0.8), K.lin("f4f8ff"))
	# the screen, tipped back 12 degrees, in its bezel
	var tilt := Transform3D(Basis(Vector3.BACK, deg_to_rad(12.0)), ap + Vector3(0.2, 1.36, 0))
	K.box(b.st(true, "matte"), Vector3(0, 0, 0), Vector3(0.05, 0.42, 0.56), dark, 0.0, tilt)
	K.box(b.st(true, "glow"), Vector3(0.028, 0.01, 0), Vector3(0.006, 0.31, 0.43), K.lin("4f97e0"), 0.0, tilt)
	K.box(b.st(true, "glow"), Vector3(0.032, 0.1, 0), Vector3(0.004, 0.05, 0.32), K.lin("d8ecff"), 0.0, tilt)
	for k in 4:
		var yy := 0.07 - k * 0.06
		K.box(b.st(true, "steel"), Vector3(0.03, yy, -0.245), Vector3(0.02, 0.035, 0.03), steel, 0.0, tilt)
		K.box(b.st(true, "steel"), Vector3(0.03, yy, 0.245), Vector3(0.02, 0.035, 0.03), steel, 0.0, tilt)
	# the privacy wings either side of the keypad
	for sz in [-1.0, 1.0]:
		K.box(b.st(true, "paint"), ap + Vector3(0.38, 1.27, sz * 0.43), Vector3(0.24, 0.56, 0.03), brand)
	# the keypad shelf, sloping toward you, with twelve keys and three coloured ones
	var kp := Transform3D(Basis(Vector3.BACK, deg_to_rad(-16.0)), ap + Vector3(0.43, 1.03, 0))
	K.box(b.st(true, "steel"), Vector3.ZERO, Vector3(0.2, 0.05, 0.8), K.lin("5c636b"), 0.0, kp)
	for r in 4:
		for c in 3:
			K.box(b.st(true, "steel"), Vector3(0.055 - r * 0.034, 0.03, -0.09 + c * 0.04), Vector3(0.026, 0.014, 0.03), steel, 0.0, kp)
	var fk := ["d23a3a", "e8c23a", "3aa65a"]
	for r in 3:
		K.box(b.st(true, "paint"), Vector3(0.055 - r * 0.034, 0.03, 0.06), Vector3(0.026, 0.014, 0.06), K.lin(fk[r]), 0.0, kp)
	# card slot with its green light, receipt slot, cash shutter
	K.box(b.st(true, "steel"), ap + Vector3(0.27, 1.12, 0.3), Vector3(0.05, 0.06, 0.14), steel)
	K.box(b.st(true, "matte"), ap + Vector3(0.296, 1.12, 0.3), Vector3(0.004, 0.012, 0.1), dark)
	K.box(b.st(true, "glow"), ap + Vector3(0.296, 1.145, 0.3), Vector3(0.004, 0.012, 0.11), K.lin("41e07a"))
	K.box(b.st(true, "matte"), ap + Vector3(0.272, 1.12, -0.3), Vector3(0.004, 0.012, 0.1), dark)
	K.box(b.st(true, "steel"), ap + Vector3(0.36, 0.86, 0), Vector3(0.03, 0.09, 0.46), steel)
	K.box(b.st(true, "matte"), ap + Vector3(0.377, 0.86, 0), Vector3(0.004, 0.03, 0.38), dark)


## a fire extinguisher on the floor against a wall and a red fire-alarm call point on the wall beside it (both CC0
## Poly Haven models). wall: the point on the wall's inner face at floor height; side: -1 for a wall on +X, +1 on -X
func _fire_kit(b: Build, wall: Vector3, side: float) -> void:
	var yaw := PI * 0.5 * side
	_prop(b.root, "fire_extinguisher", wall + Vector3(side * 0.2, 0.0, 0.0), yaw)
	_coll(b, wall + Vector3(side * 0.2, 0.33, 0.0), Vector3(0.36, 0.66, 0.36))
	_prop(b.root, "fire_alarm", wall + Vector3(side * 0.02, 1.35, -0.55), yaw, 1.4)


## a queue-ticket kiosk on the floor: a rounded white column, a lit touch screen tipped up and a ticket mouth
func _ticket_kiosk(b: Build, c: Vector3, brand: Color) -> void:
	K.tube(b.st(true, "paint"), c, c + Vector3(0, 1.0, 0), 0.24, 0.2, 20, K.lin("f2f2f2"), 0.25, true)
	K.tube(b.st(true, "steel"), c, c + Vector3(0, 0.05, 0), 0.3, 0.3, 20, K.lin("5c636b"), 0.25, true)
	var xf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-28.0)), c + Vector3(0, 1.17, 0.07))
	K.box(b.st(true, "paint"), Vector3.ZERO, Vector3(0.5, 0.42, 0.08), brand, 0.0, xf)
	K.box(b.st(true, "matte"), Vector3(0, 0, 0.042), Vector3(0.44, 0.36, 0.006), K.lin("1d2126"), 0.0, xf)
	K.box(b.st(true, "glow"), Vector3(0, 0.0, 0.046), Vector3(0.4, 0.31, 0.004), K.lin("3f7fd0"), 0.0, xf)
	var tl := _in_label(b, "NAVBAT\nchiptasi", xf * Vector3(0, 0, 0.052), 9, Color(1, 1, 1))
	if tl:
		tl.rotation.x = deg_to_rad(-28.0)
	K.box(b.st(true, "steel"), c + Vector3(0, 0.82, 0.215), Vector3(0.16, 0.03, 0.04), K.lin("aeb3b8"))
	K.box(b.st(true, "matte"), c + Vector3(0, 0.82, 0.236), Vector3(0.12, 0.008, 0.004), K.lin("1d2126"))
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.28
	cy.height = 1.35
	cs.shape = cy
	cs.position = c + Vector3(0, 0.675, 0)
	b.body.add_child(cs)


## the bank's floor for a height (local y)
func _level_of(y: float) -> int:
	var k := 0
	for i in BANK_LV.size():
		if y > float(BANK_LV[i]) - 0.6:
			k = i
	return k


## the floor of a building for a height (local y), from its own floor levels
func _level_in(lv: Array, y: float) -> int:
	var k := 0
	for i in lv.size():
		if y > float(lv[i]) - 0.6:
			k = i
	return k


## where someone stands at the bank lift: "in" (inside the cabin), "door" (at its doors on some floor) or ""
func _lift_spot(place: Dictionary, p: Vector3) -> String:
	var l := (place.root as Node3D).to_local(p)
	var cy: float = (place.lift.cabin as Node3D).position.y
	if absf(l.x) < 0.95 and l.z > -0.95 and l.z < 1.1 and l.y > cy - 0.4 and l.y < cy + 1.6:
		return "in"
	if absf(l.x) < 1.6 and l.z <= -0.95 and l.z > -3.2 and l.y < BANK_ROOF and l.y > -1.0:
		return "door"
	return ""


func _lift_place(p: Vector3) -> Dictionary:
	for place in places:
		if place.has("lift") and (place.root as Node3D).global_position.distance_to(p) < 40.0:
			return place
	return {}


## what E does at the lift for someone standing here (shown as a hint), or ""
func lift_hint(p: Vector3) -> String:
	var place := _lift_place(p)
	if place.is_empty():
		return ""
	var lf: Dictionary = place.lift
	match _lift_spot(place, p):
		"in":
			if lf.state == "moving" or lf.state == "closing":
				return ""
			return "E — %d-qavatga (%s)" % [(int(lf.level) + 1) % 3 + 1, BANK_FLOORS[(int(lf.level) + 1) % 3].split(": ")[1]]
		"door":
			var k := _level_of((place.root as Node3D).to_local(p).y)
			if int(lf.level) == k and (lf.state == "open" or lf.state == "opening"):
				return "Lift ochiq — ichkariga kiring"
			return "E — liftni chaqirish"
	return ""


## kept for the tests: the floor the lift would take you to from where you stand, or -1
func lift_at(p: Vector3) -> int:
	var place := _lift_place(p)
	if place.is_empty() or _lift_spot(place, p) == "":
		return -1
	return (int(place.lift.level) + 1) % BANK_LV.size()


## E at the lift: at its doors, call it to this floor; inside, send it to the next floor up (from the top, down
## to the hall). The doors close, the cabin rides the shaft with you in it, and opens on the new floor.
func try_lift(p: Vector3) -> bool:
	var place := _lift_place(p)
	if place.is_empty():
		return false
	var lf: Dictionary = place.lift
	match _lift_spot(place, p):
		"in":
			if lf.state == "moving" or lf.state == "closing":
				return true
			lf.target = (int(lf.level) + 1) % BANK_LV.size()
			lf.state = "closing"
			main.show_msg("Lift: " + BANK_FLOORS[int(lf.target)], 3.0)
			_eat_note_t = 3.5
			return true
		"door":
			var k := _level_of((place.root as Node3D).to_local(p).y)
			if int(lf.level) == k and lf.state != "moving":
				if lf.state != "open":
					lf.target = k
					lf.state = "opening"
				lf.t = 0.0
				return true
			lf.target = k
			if lf.state == "open" or lf.state == "opening":
				lf.state = "closing"
			elif lf.state == "closed":
				lf.state = "moving"
			main.show_msg("Lift chaqirildi — kuting", 2.5)
			_eat_note_t = 3.0
			return true
	return false


## the lift each frame: doors slide, the cabin travels (carrying whoever stands in it), a chime on arrival
func _lift_tick(place: Dictionary, dt: float, hero_pos: Vector3) -> void:
	var lf: Dictionary = place.lift
	var root: Node3D = place.root
	var cab: AnimatableBody3D = lf.cabin
	var spot := _lift_spot(place, hero_pos)
	var hl := root.to_local(hero_pos)
	match lf.state:
		"opening":
			lf.door = minf(float(lf.door) + dt * 1.5, 1.0)
			if lf.door >= 1.0:
				lf.state = "open"
				lf.t = 0.0
		"open":
			lf.t += dt
			# shut by themselves after a while, unless someone is standing in the doorway
			var in_door := absf(hl.x) < 1.2 and hl.z > -1.4 and hl.z < -0.6 and absf(hl.y - cab.position.y) < 1.5
			if float(lf.t) > 4.0 and not in_door and spot != "in":
				lf.target = lf.level
				lf.state = "closing"
		"closing":
			var in_door2 := absf(hl.x) < 1.0 and hl.z > -1.3 and hl.z < -0.75 and absf(hl.y - cab.position.y) < 1.5
			if in_door2 and float(lf.door) > 0.15:
				lf.state = "opening"          # someone in the way: the doors open again, as real ones do
			else:
				lf.door = maxf(float(lf.door) - dt * 1.3, 0.0)
				if lf.door <= 0.0:
					lf.state = "moving" if int(lf.target) != int(lf.level) else "closed"
		"moving":
			var goal: float = float(BANK_LV[int(lf.target)]) - 0.1
			var dy := goal - cab.position.y
			var v := clampf(absf(dy) * 1.4, 0.35, 1.7)
			var ny := move_toward(cab.position.y, goal, v * dt)
			var rise := ny - cab.position.y
			cab.position.y = ny
			if spot == "in" and main.car == null:
				var hero: CharacterBody3D = main.hero
				hero.global_position.y = root.to_global(Vector3(0, ny + 0.11, 0)).y
				hero.velocity.y = 0.0
			var shown := _level_of(ny + 0.1) + 1
			(lf.shows as Label3D).text = str(shown)
			if absf(goal - ny) < 0.001:
				lf.level = lf.target
				lf.state = "opening"
				(lf.ding as AudioStreamPlayer3D).play()
				if spot == "in":
					main.show_msg(BANK_FLOORS[int(lf.level)], 3.0)
					_eat_note_t = 3.5
	# the doors: the cabin's own, and the hall's on the floor it stands at (the rest stay shut)
	var dk := _smooth01(float(lf.door))
	for cl in lf.cleaves:
		(cl[0] as Node3D).position.x = float(cl[1]) * (0.25 + 0.47 * dk)
	(lf.cdoor as CollisionShape3D).disabled = dk > 0.35
	for k in 3:
		var hd: Dictionary = lf.hall[k]
		var o := dk if k == int(lf.level) and lf.state != "moving" else 0.0
		for lv in hd.leaves:
			(lv[0] as Node3D).position.x = float(lv[1]) * (0.28 + 0.55 * o)
		(hd.shape as CollisionShape3D).disabled = o > 0.35


static func _smooth01(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## a lift's chime: two soft bell tones
func _ding_wav() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 1.4)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for nt in [[0.0, 880.0], [0.32, 698.5]]:
			var d: float = t - float(nt[0])
			if d >= 0.0:
				s += (sin(d * TAU * float(nt[1])) + 0.35 * sin(d * TAU * float(nt[1]) * 2.0)) * exp(-d * 3.2) * minf(d * 200.0, 1.0)
		data.encode_s16(i * 2, int(clampf(s * 0.35, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


# ---------------------------------------------------------------- the bank job
## Holding up a teller sets off the alarm; then the vault behind the counter can be drilled (stay beside the drill),
## the steel door swings open, the money goes into a bag on the player's back, and it is theirs once the police
## lose them. Caught or killed, the bag is lost.
const DRILL_TIME := 12.0
const VAULT_FRONT := Vector3(6.4, 0.15, -6.9)
const LOOT := Vector3(4.3, 0.15, -8.95)
var carried := 0               ## money in the bag, not yet the player's
var _bag: Node3D = null
static var _alarm_wav: AudioStreamWAV = null
static var _drill_wav: AudioStreamWAV = null


static func _wav(data: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = data.size()
	return w


## an alarm bell: two tones, struck fast
static func _make_alarm() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 1.2)
	var d := PackedFloat32Array()
	d.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		var f := 940.0 if t < 0.6 else 760.0
		ph += f / rate * TAU
		var strike := exp(-fmod(t, 1.0 / 16.0) * 40.0)
		d[i] = (sin(ph) * 0.6 + sin(ph * 2.76) * 0.25 + sin(ph * 5.4) * 0.1) * (0.35 + 0.65 * strike)
	return _wav(d, rate)


## a heavy drill: a rough low motor with grinding on top
static func _make_drill() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.5)
	var d := PackedFloat32Array()
	d.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ph := 0.0
	var nz := 0.0
	for i in n:
		ph += 142.0 / rate
		var saw := fposmod(ph, 1.0) * 2.0 - 1.0
		nz = lerpf(nz, rng.randf_range(-1.0, 1.0), 0.35)
		var grind := nz * (0.5 + 0.5 * sin(float(i) / rate * TAU * 26.0))
		d[i] = saw * 0.38 + sin(ph * TAU * 2.0) * 0.2 + grind * 0.35
	return _wav(d, rate)


## a leaf of the lift's doors: glass in a slim steel frame
func _lift_leaf(parts: Dictionary, w: float, h: float) -> void:
	var st := StreetKit._st(parts, "steel")
	var c := K.lin("b8c0c8")
	for s in [-1.0, 1.0]:
		K.box(st, Vector3(s * (w * 0.5 - 0.0225), 0, 0), Vector3(0.045, h, 0.034), c)
	K.box(st, Vector3(0, h * 0.5 - 0.03, 0), Vector3(w - 0.09, 0.06, 0.034), c)
	K.box(st, Vector3(0, -h * 0.5 + 0.09, 0), Vector3(w - 0.09, 0.18, 0.034), c)
	K.box(StreetKit._st(parts, "glass"), Vector3(0, 0.06, 0), Vector3(w - 0.09, h - 0.24, 0.012), K.lin("d5ecf2"))


func _kit_mesh(parts: Dictionary, range_end := 70.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = StreetKit.finish(parts)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = range_end
	return mi


## the vault door on its hinge, the drill, the money trolley, the alarm's lights and sounds
func _vault_kit(root: Node3D, hinge: Vector3, F: float, idp: float) -> Dictionary:
	# the door: 2.0 x 2.6 m of steel, its round lock wheel and bolts facing the hall
	var door := AnimatableBody3D.new()
	door.sync_to_physics = false
	door.position = hinge
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.0, 2.6, 0.3)
	cs.shape = sh
	cs.position = Vector3(-1.0, 1.3, 0.0)
	door.add_child(cs)
	var dp := {}
	var ds := StreetKit._st(dp, "steel")
	K.box(ds, Vector3(-1.0, 1.3, -0.01), Vector3(1.96, 2.56, 0.26), K.lin("7f858c"))
	var c := Vector3(-1.0, 1.3, 0.15)
	# a raised frame round the plate, then the round boss in steps, darker in its grooves
	for e in [[Vector3(-1.0, 2.53, 0.125), Vector3(1.96, 0.1, 0.03)], [Vector3(-1.0, 0.07, 0.125), Vector3(1.96, 0.1, 0.03)],
			[Vector3(-1.93, 1.3, 0.125), Vector3(0.1, 2.36, 0.03)], [Vector3(-0.07, 1.3, 0.125), Vector3(0.1, 2.36, 0.03)]]:
		K.box(ds, e[0], e[1], K.lin("a9afb5"))
	var hall := Vector3.BACK
	K.lathe(ds, c, hall, [Vector2(0.885, -0.04), Vector2(0.885, 0.03), Vector2(0.865, 0.05), Vector2(0.79, 0.05)], 72, K.lin("b9bec3"))
	K.lathe(ds, c, hall, [Vector2(0.79, 0.05), Vector2(0.785, 0.022), Vector2(0.745, 0.022), Vector2(0.74, 0.07)], 72, K.lin("3c4045"))
	K.lathe(ds, c, hall, [Vector2(0.74, 0.07), Vector2(0.72, 0.085), Vector2(0.47, 0.095)], 72, K.lin("c3c8cc"))
	K.lathe(ds, c, hall, [Vector2(0.47, 0.095), Vector2(0.467, 0.07), Vector2(0.44, 0.07), Vector2(0.437, 0.105)], 64, K.lin("9c7a34"))
	K.lathe(ds, c, hall, [Vector2(0.437, 0.105), Vector2(0.42, 0.115), Vector2(0.0, 0.12)], 64, K.lin("aeb4b9"))
	for k in 24:                                                       # the bolts of the outer ring
		var a3 := TAU * k / 24.0
		K.lathe(ds, c + Vector3(cos(a3) * 0.828, sin(a3) * 0.828, 0.05), hall, [Vector2(0.026, 0.0), Vector2(0.026, 0.012), Vector2(0.018, 0.02), Vector2(0.0, 0.021)], 12, K.lin("d5d9dc"))
	for k in 8:                                                        # and the round ends of the locking bars
		var a4 := TAU * (k + 0.5) / 8.0
		K.lathe(ds, c + Vector3(cos(a4) * 0.6, sin(a4) * 0.6, 0.088), hall, [Vector2(0.062, 0.0), Vector2(0.062, 0.03), Vector2(0.052, 0.042), Vector2(0.02, 0.042), Vector2(0.016, 0.034), Vector2(0.0, 0.034)], 24, K.lin("8a9096"))
	# the hand wheel: a ring on five spokes that end in knobs
	K.ring(ds, c + hall * 0.215, hall, 0.4, 0.019, 64, K.lin("dfe2e5"))
	for k in 5:
		var ang := TAU * k / 5.0 + PI * 0.5
		var e := Vector3(cos(ang), sin(ang), 0.0)
		K.tube(ds, c + hall * 0.2 + e * 0.1, c + hall * 0.215 + e * 0.5, 0.022, 0.015, 12, K.lin("d5d9dc"))
		K.lathe(ds, c + hall * 0.215 + e * 0.49, e, [Vector2(0.018, 0.0), Vector2(0.03, 0.012), Vector2(0.034, 0.03), Vector2(0.028, 0.05), Vector2(0.012, 0.062), Vector2(0.0, 0.064)], 14, K.lin("b08a3e"))
	K.lathe(ds, c, hall, [Vector2(0.15, 0.11), Vector2(0.15, 0.15), Vector2(0.13, 0.17), Vector2(0.115, 0.245), Vector2(0.0, 0.25)], 40, K.lin("cfd3d7"))
	# three heavy hinges, and the bars that go into the frame
	for y in [0.35, 1.3, 2.25]:
		K.lathe(ds, Vector3(-0.015, y - 0.19, 0.17), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.06, 0.01), Vector2(0.06, 0.12), Vector2(0.054, 0.125), Vector2(0.06, 0.13), Vector2(0.06, 0.25), Vector2(0.054, 0.255),
			Vector2(0.06, 0.26), Vector2(0.06, 0.37), Vector2(0.05, 0.38), Vector2(0.0, 0.38)], 20, K.lin("9aa0a6"))
		K.box(ds, Vector3(-0.16, y, 0.15), Vector3(0.26, 0.24, 0.03), K.lin("878d93"))
	for k in 5:
		K.tube(ds, Vector3(-1.96, 0.4 + k * 0.45, 0.0), Vector3(-1.995, 0.4 + k * 0.45, 0.0), 0.045, 0.042, 16, K.lin("dfe2e5"))
	# its inner side: a plate with the bars that the wheel moves
	K.box(ds, Vector3(-1.0, 1.3, -0.15), Vector3(1.7, 2.3, 0.02), K.lin("9aa0a6"))
	K.lathe(ds, Vector3(-1.0, 1.3, -0.16), Vector3.FORWARD, [Vector2(0.3, 0.0), Vector2(0.3, 0.03), Vector2(0.28, 0.045), Vector2(0.0, 0.05)], 40, K.lin("c3c8cc"))
	for k in 5:
		K.tube(ds, Vector3(-1.8, 0.4 + k * 0.45, -0.185), Vector3(-0.2, 0.4 + k * 0.45, -0.185), 0.022, 0.022, 10, K.lin("d5d9dc"))
	K.tube(ds, Vector3(-1.45, 0.3, -0.2), Vector3(-1.45, 2.3, -0.2), 0.028, 0.028, 10, K.lin("8a9096"))
	door.add_child(_kit_mesh(dp))
	root.add_child(door)
	# the drill, clamped to the door's wheel: an orange motor on three legs, the bit spinning into the lock
	var drill := Node3D.new()
	drill.position = c + Vector3(0, 0, 0.12)
	var rp := {}
	var bodyc := K.lin("e07a1f")
	K.box(StreetKit._st(rp, "paint"), Vector3(0, 0, 0.42), Vector3(0.3, 0.3, 0.4), bodyc)
	K.tube(StreetKit._st(rp, "paint"), Vector3(0, 0, 0.62), Vector3(0, 0, 0.8), 0.1, 0.1, 10, K.lin("2a2c30"))
	K.box(StreetKit._st(rp, "steel"), Vector3(0, 0.22, 0.42), Vector3(0.06, 0.14, 0.3), K.lin("2a2c30"))
	for k in 3:
		var la := TAU * k / 3.0 + 0.5
		K.tube(StreetKit._st(rp, "steel"), Vector3(0, 0, 0.42), Vector3(cos(la) * 0.45, -1.42 + (0.0 if sin(la) < 0.0 else 0.6), 0.9), 0.025, 0.025, 6, K.lin("6f7378"))
	drill.add_child(_kit_mesh(rp))
	var bit := Node3D.new()
	var bp := {}
	K.tube(StreetKit._st(bp, "steel"), Vector3(0, 0, 0.0), Vector3(0, 0, 0.24), 0.035, 0.035, 8, K.lin("dfe2e5"))
	K.box(StreetKit._st(bp, "steel"), Vector3(0, 0, 0.12), Vector3(0.12, 0.02, 0.2), K.lin("dfe2e5"))
	bit.add_child(_kit_mesh(bp))
	drill.add_child(bit)
	# a red glow at the bit when the drill overheats
	var hp := {}
	K.box(StreetKit._st(hp, "glow"), Vector3(0, 0, 0.05), Vector3(0.14, 0.14, 0.1), K.lin("ff3a10"))
	var hot := _kit_mesh(hp)
	hot.visible = false
	drill.add_child(hot)
	drill.visible = false
	door.add_child(drill)
	# the combination dial over the wheel's hub (it turns) and a fixed pointer above it
	var dial := Node3D.new()
	dial.position = c + Vector3(0, 0, 0.25)
	var dp2 := {}
	K.lathe(StreetKit._st(dp2, "steel"), Vector3.ZERO, Vector3.BACK, [Vector2(0.24, 0.0), Vector2(0.25, 0.008), Vector2(0.25, 0.042), Vector2(0.242, 0.052), Vector2(0.232, 0.052), Vector2(0.23, 0.048)], 56, K.lin("b08a3e"))
	K.disc(StreetKit._st(dp2, "paint"), Vector3(0, 0, 0.048), Vector3.BACK, 0.231, 48, K.lin("16181b"))
	for k in 20:
		var ta := TAU * k / 20.0
		var tl := 0.06 if k % 5 == 0 else 0.03
		K.box(StreetKit._st(dp2, "glow"), Vector3(0, 0.215 - tl * 0.5, 0.055), Vector3(0.016, tl, 0.004), K.lin("f2e3b3"), 0.0,
			Transform3D(Basis(Vector3.BACK, ta - PI * 0.5), Vector3.ZERO))
	K.lathe(StreetKit._st(dp2, "steel"), Vector3.ZERO, Vector3.BACK, [Vector2(0.09, 0.048), Vector2(0.085, 0.06), Vector2(0.07, 0.066), Vector2(0.066, 0.115), Vector2(0.058, 0.122), Vector2(0.0, 0.123)], 32, K.lin("c9ccd0"))
	K.box(StreetKit._st(dp2, "steel"), Vector3(0, 0, 0.13), Vector3(0.16, 0.035, 0.03), K.lin("c9ccd0"))
	dial.add_child(_kit_mesh(dp2))
	door.add_child(dial)
	var pp := {}
	K.box(StreetKit._st(pp, "glow"), c + Vector3(0, 0.29, 0.27), Vector3(0.035, 0.07, 0.01), K.lin("ff4a2a"))
	door.add_child(_kit_mesh(pp))
	# the money: a steel trolley stacked with banded notes and gold bars, two full bags on top
	var loot := Node3D.new()
	loot.position = LOOT
	var lp := {}
	var stl := StreetKit._st(lp, "steel")
	K.box(stl, Vector3(0, 0.45, 0), Vector3(1.4, 0.05, 0.75), K.lin("b5bac0"))
	K.box(stl, Vector3(0, 0.12, 0), Vector3(1.4, 0.04, 0.75), K.lin("b5bac0"))
	for cx in [-0.65, 0.65]:
		for cz in [-0.33, 0.33]:
			K.box(stl, Vector3(cx, 0.28, cz), Vector3(0.04, 0.56, 0.04), K.lin("8d9196"))
	var cash := StreetKit._st(lp, "paint")
	for i in 4:
		for j in 3:
			for k in 2:
				var bp2 := Vector3(-0.5 + i * 0.33, 0.52 + k * 0.1, -0.24 + j * 0.24)
				K.box(cash, bp2, Vector3(0.3, 0.09, 0.2), K.lin("4f8a43" if (i + j + k) % 3 else "3f7a3a"))
				K.box(cash, bp2, Vector3(0.06, 0.095, 0.205), K.lin("f2e3b3"))
	for i in 3:
		K.box(StreetKit._st(lp, "steel"), Vector3(-0.4 + i * 0.3, 0.2, 0.0), Vector3(0.26, 0.1, 0.13), K.lin("e0b24a"))
	K.tube(StreetKit._st(lp, "paint"), Vector3(-0.3, 0.86, -0.1), Vector3(0.3, 0.86, -0.1), 0.16, 0.16, 10, K.lin("2f3b2c"))
	K.tube(StreetKit._st(lp, "paint"), Vector3(-0.2, 0.86, 0.2), Vector3(0.35, 0.86, 0.2), 0.14, 0.14, 10, K.lin("3a2f2a"))
	loot.add_child(_kit_mesh(lp, 45.0))
	root.add_child(loot)
	var lc := StaticBody3D.new()
	var lcs := CollisionShape3D.new()
	var lsh := BoxShape3D.new()
	lsh.size = Vector3(1.45, 0.95, 0.8)
	lcs.shape = lsh
	lcs.position = LOOT + Vector3(0, 0.48, 0)
	lc.add_child(lcs)
	root.add_child(lc)
	# the alarm: real beacons (a red glass dome with a mirror spinning round a lamp) on the walls, over the counter
	# and either side of the vault, dark until the alarm goes, and round red bells that shake while they ring
	var alarm := Node3D.new()
	alarm.visible = false
	root.add_child(alarm)
	var beacons: Array = []
	for x in [-12.62, 12.62]:
		for z in [-2.0, 6.0]:
			beacons.append(Beacon.beacon(root, Vector3(x, F + 3.7, z), Vector3(-signf(x), 0, 0)))
	for x in [-7.6, 7.6]:
		beacons.append(Beacon.beacon(root, Vector3(x, F + 2.5, -4.6), Vector3.ZERO))
	beacons.append(Beacon.beacon(root, Vector3(6.4, F + 2.95, -7.4), Vector3.ZERO))
	for x in [-1.3, 1.3]:
		beacons.append(Beacon.beacon(root, Vector3(x, F + 3.75, -idp + 0.04), Vector3(0, 0, 1)))
	var bells: Array = []
	bells.append(Beacon.bell(root, Vector3(0.0, F + 3.75, -idp + 0.03), Vector3(0, 0, 1)))
	for x in [-12.64, 12.64]:
		bells.append(Beacon.bell(root, Vector3(x, F + 4.3, 2.0), Vector3(-signf(x), 0, 0)))
	var light := OmniLight3D.new()
	light.position = Vector3(1.5, F + 3.3, -3.5)
	light.light_color = Color(1.0, 0.12, 0.08)
	light.omni_range = 15.0
	light.light_energy = 2.2
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 50.0
	light.distance_fade_length = 10.0
	light.visible = false
	root.add_child(light)
	if _alarm_wav == null:
		_alarm_wav = _make_alarm()
		_drill_wav = _make_drill()
	var bell := AudioStreamPlayer3D.new()
	bell.stream = _alarm_wav
	bell.unit_size = 14.0
	bell.max_db = -3.0
	bell.max_distance = 140.0
	bell.position = Vector3(0, F + 3.5, 0)
	root.add_child(bell)
	var dsnd := AudioStreamPlayer3D.new()
	dsnd.stream = _drill_wav
	dsnd.unit_size = 6.0
	dsnd.max_db = -4.0
	dsnd.max_distance = 50.0
	dsnd.position = VAULT_FRONT + Vector3(0, 1.3, -0.2)
	root.add_child(dsnd)
	return {"state": 0, "t": 0.0, "door": door, "drill": drill, "bit": bit, "loot": loot, "alarm": alarm, "light": light,
		"beacons": beacons, "bells": bells,
		"bell": bell, "dsnd": dsnd, "alarm_t": 0.0, "blink": 0.0, "note": 0.0, "away": 0.0, "hot": hot, "dial": dial,
		"jam": false, "next_jam": 4.0, "work": 0.0, "code": [], "idx": 0, "val": 0.0, "spin": 0.0, "at_dial": false,
		"in_zone": false, "last_tick": 0, "aside": 0.0}


func _heist_of(p: Vector3) -> Dictionary:
	for place in places:
		if place.has("heist") and inside(place, p):
			var l := (place.root as Node3D).to_local(p)
			if _level_of(l.y) == 0:
				return place
	return {}


## what E would do here in the bank job, for the hint on screen ("" if nothing)
func vault_prompt(p: Vector3) -> String:
	var place := _heist_of(p)
	if place.is_empty():
		return ""
	var h: Dictionary = place.heist
	var l := (place.root as Node3D).to_local(p)
	var at_door := Vector2(l.x - VAULT_FRONT.x, l.z - VAULT_FRONT.z).length() < 2.0 and l.z > -7.6
	if int(h.state) == 1 and at_door:
		return "E — seyfni burg'ulash"
	if int(h.state) == 2 and at_door and h.jam:
		return "E — burg'uni sovutib, qayta yoqish"
	if int(h.state) == 5 and at_door and not h.at_dial:
		return "E — qulf shifrini terish"
	if int(h.state) == 3 and Vector2(l.x - LOOT.x, l.z - LOOT.z).length() < 1.9:
		return "E — pulni sumkaga solish"
	return ""


## E at the vault: set the drill up (once the alarm is on), cool it when it jams, then dial the lock's three numbers;
## once the door is open, bag the money
func try_vault(p: Vector3) -> bool:
	var place := _heist_of(p)
	if place.is_empty():
		return false
	var h: Dictionary = place.heist
	var l := (place.root as Node3D).to_local(p)
	if int(h.state) == 3 and Vector2(l.x - LOOT.x, l.z - LOOT.z).length() < 1.9:
		h.state = 4
		(h.loot as Node3D).visible = false
		carried += randi_range(18000, 26000)
		_show_bag(true)
		main.show_msg("Sumkada $%d! Politsiyadan qutuling — shunda pul sizniki bo'ladi" % carried, 5.0)
		_eat_note_t = 5.0
		heist.emit("loot")
		return true
	if int(h.state) == 5 and h.at_dial:
		# a number picked: right if the lock clicked there
		if h.in_zone:
			h.idx = int(h.idx) + 1
			main._play("door_shut", (place.root as Node3D).to_global(VAULT_FRONT + Vector3(0, 1.3, -0.3)))
			if int(h.idx) >= 3:
				_leave_dial(place, true)
				h.state = 3
				h.aside = 0.6
				main._play("crash", (place.root as Node3D).to_global(VAULT_FRONT))
				main.show_msg("Seyf ochildi! Ichkariga kiring va pulni oling (E)", 5.0)
				_eat_note_t = 5.0
				heist.emit("open")
			else:
				h.in_zone = false
				main.show_msg("To'g'ri! %d-raqam topildi. Endi keyingisini toping" % int(h.idx), 2.5)
				_eat_note_t = 2.5
		else:
			main.show_msg("Bu raqam emas — disk chiqillaganini eshitganda E bosing", 2.5)
			_eat_note_t = 2.5
		return true
	if Vector2(l.x - VAULT_FRONT.x, l.z - VAULT_FRONT.z).length() < 2.0 and l.z > -7.6:
		match int(h.state):
			0:
				main.show_msg("Seyf qulflangan. Avval kassirni qurol bilan qo'rqiting.", 4.0)
			1:
				h.state = 2
				h.t = 0.0
				h.note = 1.0
				h.jam = false
				h.next_jam = randf_range(3.2, 4.4)
				h.work = 1.3
				(h.drill as Node3D).visible = true
				main.show_msg("Burg'uni seyf qulfiga o'rnatdingiz. Yonida turing — qizib ketsa, E bilan sovuting", 4.5)
				heist.emit("drill")
			2:
				if h.jam:
					h.jam = false
					h.work = 0.9
					h.next_jam = float(h.t) + randf_range(3.2, 4.4)
					(h.hot as Node3D).visible = false
					main.show_msg("Burg'u sovutildi va yana ishlayapti", 2.5)
				else:
					main.show_msg("Burg'u ishlayapti: %d%%" % int(float(h.t) / DRILL_TIME * 100.0), 2.0)
			5:
				_enter_dial(place)
			_:
				return false
		_eat_note_t = 3.0
		return true
	return false


## standing at the lock: hands on the dial, the player held in place (A/D turn it, S steps back)
func _enter_dial(place: Dictionary) -> void:
	var h: Dictionary = place.heist
	var root: Node3D = place.root
	h.at_dial = true
	var hero: Hero = main.hero
	hero.hold = true
	hero.global_position = root.to_global(Vector3(VAULT_FRONT.x - 0.05, float(BANK_LV[0]), -6.95))
	hero.reset_physics_interpolation()
	var f := root.global_transform.basis * Vector3(0, 0, -1)
	hero.yaw = atan2(f.x, f.z)
	main.show_msg("A/D — diskni aylantiring. Disk chiqillaganda E bosing. S — chetga chiqish", 4.0)
	_eat_note_t = 1.0


func _leave_dial(place: Dictionary, done: bool) -> void:
	var h: Dictionary = place.heist
	if not h.at_dial:
		return
	h.at_dial = false
	(main.hero as Hero).hold = false
	main.police.hero_work = {}
	if not done:
		main.show_msg("Qulfdan uzoqlashdingiz. Qaytish uchun E", 2.5)


func _heist_tick(place: Dictionary, dt: float, d: float, hero_pos: Vector3) -> void:
	var h: Dictionary = place.heist
	var root: Node3D = place.root
	if int(h.state) != 0 and d > 160.0:
		h.away += dt
		if h.away > 45.0:
			_heist_reset(place)
	else:
		h.away = 0.0
	h.alarm_t = maxf(float(h.alarm_t) - dt, 0.0)
	var on: bool = h.alarm_t > 0.0 and d < 120.0
	h.blink += dt
	Beacon.drive(h.beacons, h.bells, on, float(h.blink), dt)
	# the red light on the walls sweeps with the beacons: brighter as their mirrors come round
	(h.light as Node3D).visible = on
	if on:
		(h.light as OmniLight3D).light_energy = 0.8 + 2.2 * maxf(sin(float(h.blink) * TAU * 1.6), 0.0)
	var bell: AudioStreamPlayer3D = h.bell
	if on and not bell.playing:
		bell.play()
	elif not on and bell.playing:
		bell.stop()
	var door: Node3D = h.door
	var open_to := deg_to_rad(100.0) if int(h.state) == 3 or int(h.state) == 4 else 0.0
	if door.rotation.y != open_to:
		door.rotation.y = move_toward(door.rotation.y, open_to, dt * 0.8)
	# the door swings out into the hall: whoever stood at the lock steps back out of its way first
	if float(h.aside) > 0.0:
		h.aside = maxf(float(h.aside) - dt, 0.0)
		var hero: Hero = main.hero
		var to := root.to_global(Vector3(4.5, float(BANK_LV[0]), -5.9))
		hero.hold = h.aside > 0.0
		hero.global_position = hero.global_position.lerp(to, 1.0 - exp(-9.0 * dt))
		if h.aside <= 0.0:
			hero.global_position = to
			hero.reset_physics_interpolation()
	var dsnd: AudioStreamPlayer3D = h.dsnd
	var l := root.to_local(hero_pos)
	var near := Vector2(l.x - VAULT_FRONT.x, l.z - VAULT_FRONT.z).length() < 3.2 and _level_of(l.y) == 0 and main.car == null
	var lock_at := door.global_transform * ((h.dial as Node3D).position)
	if int(h.state) == 5:
		if dsnd.playing:
			dsnd.stop()
		_dial_tick(place, dt, lock_at)
		return
	if int(h.state) != 2:
		if dsnd.playing:
			dsnd.stop()
		return
	h.note -= dt
	# setting the drill up or cooling it: a moment with both hands at the lock
	if float(h.work) > 0.0:
		h.work = maxf(float(h.work) - dt, 0.0)
		var hero2: Hero = main.hero
		hero2.hold = h.work > 0.0
		if h.work > 0.0:
			var f := root.global_transform.basis * Vector3(0, 0, -1)
			hero2.yaw = lerp_angle(hero2.yaw, atan2(f.x, f.z), 1.0 - exp(-10.0 * dt))
			main.police.hero_work = {"at": lock_at + Vector3(0, 0.05, 0.1), "w": 1.0, "wiggle": 1.0}
		else:
			main.police.hero_work = {}
		return
	if near and not h.jam:
		h.t += dt
		(h.bit as Node3D).rotation.z += dt * 40.0
		if not dsnd.playing:
			dsnd.play()
		if h.note <= 0.0:
			main.show_msg("Burg'u: %d%%" % int(float(h.t) / DRILL_TIME * 100.0), 1.5)
			_eat_note_t = 1.5
			h.note = 1.0
		if float(h.t) >= float(h.next_jam) and float(h.t) < DRILL_TIME - 1.0:
			h.jam = true
			(h.hot as Node3D).visible = true
			dsnd.stop()
			main._play("door_shut", lock_at)
			main.show_msg("Burg'u qizib ketib to'xtadi! E — sovutib, qayta yoqing", 4.0)
			_eat_note_t = 4.0
			h.note = 4.0
	else:
		if dsnd.playing:
			dsnd.stop()
		if h.note <= 0.0:
			main.show_msg("Burg'u qizib ketdi — seyf oldida E bosing" if h.jam else "Burg'u to'xtadi — seyf yoniga qayting", 2.5)
			_eat_note_t = 2.5
			h.note = 3.0
	if float(h.t) >= DRILL_TIME:
		# the bolts are drilled through: what is left is the combination lock
		h.state = 5
		(h.drill as Node3D).visible = false
		(h.hot as Node3D).visible = false
		dsnd.stop()
		h.code = []
		var pick := randi() % 100
		for k in 3:
			pick = (pick + randi_range(22, 60)) % 100
			h.code.append(pick)
		h.idx = 0
		h.val = float(randi() % 100)
		h.in_zone = false
		main._play("door_shut", lock_at)
		main.show_msg("Qulf bo'shadi! Endi shifrni toping: seyf oldida E", 5.0)
		_eat_note_t = 5.0
		heist.emit("lock")


## the combination: A/D turn the dial (faster the longer you hold), a soft tick every number, a clear click on the
## right one; three numbers open the door
func _dial_tick(place: Dictionary, dt: float, lock_at: Vector3) -> void:
	var h: Dictionary = place.heist
	var dial: Node3D = h.dial
	dial.rotation.z = lerp_angle(dial.rotation.z, -float(h.val) / 100.0 * TAU, 1.0 - exp(-18.0 * dt))
	if not h.at_dial:
		return
	var hero: Hero = main.hero
	var dir := Input.get_axis("move_left", "move_right")
	if Input.is_action_just_pressed("move_back") or main.car != null:
		_leave_dial(place, false)
		return
	if absf(dir) > 0.1:
		h.spin = minf(float(h.spin) + dt, 3.0)
		var spd := 6.0 + 14.0 * clampf(float(h.spin) - 0.4, 0.0, 1.0)
		h.val = fposmod(float(h.val) + dir * spd * dt, 100.0)
	else:
		h.spin = 0.0
	var n := int(round(float(h.val))) % 100
	if n != int(h.last_tick):
		h.last_tick = n
		var tk: AudioStreamPlayer3D = _tick_player(place)
		tk.pitch_scale = randf_range(1.6, 1.8)
		tk.volume_db = -14.0
		tk.play()
	var goal: int = h.code[int(h.idx)]
	var off := absf(fposmod(float(h.val) - goal + 50.0, 100.0) - 50.0)
	var zone := off < 1.6
	if zone and not h.in_zone:
		var tk2: AudioStreamPlayer3D = _tick_player(place)
		tk2.pitch_scale = 0.9
		tk2.volume_db = -2.0
		tk2.play()
	h.in_zone = zone
	main.show_msg("Seyf shifri %d/3:   %02d   %s" % [int(h.idx) + 1, n, "— chiqilladi! E bosing" if zone else "(A/D — aylantirish)"], 0.4)
	_eat_note_t = 0.5
	# both hands on the dial, turning it a little with the numbers
	main.police.hero_work = {"at": lock_at + Vector3(0, 0.0, 0.08), "w": 1.0, "turn": float(h.val) / 100.0 * TAU}
	var f := (place.root as Node3D).global_transform.basis * Vector3(0, 0, -1)
	hero.yaw = atan2(f.x, f.z)


var _tick_snd: AudioStreamPlayer3D = null
func _tick_player(place: Dictionary) -> AudioStreamPlayer3D:
	if _tick_snd == null:
		_tick_snd = AudioStreamPlayer3D.new()
		_tick_snd.stream = main.police._make_cuff()
		_tick_snd.unit_size = 3.0
		_tick_snd.position = VAULT_FRONT + Vector3(0, 1.3, -0.4)
		(place.root as Node3D).add_child(_tick_snd)
	return _tick_snd


## the bank vault's stage (0 shut, 1 alarm on, 2 drilling, 3 open, 4 looted); -1 without a bank
func _heist_state() -> int:
	for place in places:
		if place.has("heist"):
			return int(place.heist.state)
	return -1


func _heist_reset(place: Dictionary) -> void:
	var h: Dictionary = place.heist
	_leave_dial(place, true)
	if float(h.work) > 0.0 or float(h.aside) > 0.0:
		(main.hero as Hero).hold = false
	h.work = 0.0
	h.aside = 0.0
	h.jam = false
	(h.hot as Node3D).visible = false
	main.police.hero_work = {}
	h.state = 0
	h.t = 0.0
	h.alarm_t = 0.0
	h.away = 0.0
	(h.door as Node3D).rotation.y = 0.0
	(h.drill as Node3D).visible = false
	(h.loot as Node3D).visible = true
	place.robbed = 0.0


## the bag of money on the player's back
func _show_bag(v: bool) -> void:
	if v and _bag == null:
		_bag = Node3D.new()
		var bp := {}
		K.tube(StreetKit._st(bp, "paint"), Vector3(-0.24, 0, 0), Vector3(0.24, 0, 0), 0.17, 0.17, 12, K.lin("2f3b2c"))
		K.box(StreetKit._st(bp, "paint"), Vector3(0, 0.17, 0), Vector3(0.36, 0.03, 0.05), K.lin("1e241c"))
		K.box(StreetKit._st(bp, "paint"), Vector3(0, 0.0, -0.17), Vector3(0.22, 0.12, 0.02), K.lin("d7c27a"))
		_bag.add_child(_kit_mesh(bp))
		main.hero.add_child(_bag)
	if _bag:
		_bag.visible = v


## caught or killed: the bag is gone
func drop_bag() -> void:
	carried = 0
	_show_bag(false)


func _bag_tick() -> void:
	if carried <= 0:
		return
	var hero = main.hero
	if _bag:
		_bag.rotation = Vector3(0, hero.yaw, 0)
		_bag.position = Basis(Vector3.UP, hero.yaw) * Vector3(0, 1.12, -0.24)
	if main.police.stars == 0:
		main.money += carried
		main.show_msg("Pul xavfsiz joyda: +$%d" % carried, 5.0)
		_eat_note_t = 5.0
		carried = 0
		_show_bag(false)
		heist.emit("safe")


# ---------------------------------------------------------------- the shop
# Four 3 m bays inside each 12 m side elevation. Fixed glass still blocks
# movement, so the collision plane and camera sweep retain their original size.
func _shop_sides(b:Build, finish:Color, lining:Color, legend:String) -> void:
	var frame:=K.lin("243038")
	var brass:=K.lin("b09366")
	for side in [-1.0,1.0]:
		var x:float=8.0*side
		_coll(b,Vector3(x,2.3,0),Vector3(0.35,4.6,12))
		for band in [[0.625,1.25],[4.0,1.20]]:
			b.box(false,"matte",Vector3(x,band[0],0),Vector3(0.35,band[1],12),finish)
			b.box(true,"matte",Vector3(x-side*0.19,band[0],0),Vector3(0.02,band[1],11.6),lining)
		b.box(false,"paint",Vector3(x+side*0.194,0.136,0),Vector3(0.056,0.272,12.03),frame)
		# Split lower plinth into individual courses, leaving dry joints.
		for row in 2:
			for j in 10:
				b.box(false,"marble",Vector3(x+side*0.19,0.50+0.46*row,-5.4+1.2*j),Vector3(0.046,0.448,1.186),finish)
		for k in 5:
			var z:float=-6+3*k
			b.box(false,"matte",Vector3(x,2.325,z),Vector3(0.35,2.15,0.33),finish)
			b.box(true,"matte",Vector3(x-side*0.19,2.325,z),Vector3(0.02,2.15,0.33),lining)
			for j in 3:
				b.box(false,"wood",Vector3(x+side*0.22,2.43,z+0.107*(j-1)),Vector3(0.11,4.32,0.083),K.lin("986046"))
			if k==4:continue
			var mid:=z+1.5
			# Glass is recessed 14 cm. It looks into the furnished room.
			b.box(false,"glass",Vector3(x+side*0.036,2.325,mid),Vector3(0.018,2.08,2.60),K.lin("9dbec9"))
			for offset in [-1.304,0.0,1.304]:
				b.box(false,"paint",Vector3(x+side*0.034,2.325,mid+offset),Vector3(0.162,2.15,0.064),frame)
			for y in [1.292,2.985,3.36]:
				b.box(false,"paint",Vector3(x+side*0.03,y,mid),Vector3(0.169,0.074,2.67),frame)
			b.box(false,"steel",Vector3(x+side*0.047,1.247,mid),Vector3(0.511,0.036,2.69),brass)
			for j in 4:
				b.box(false,"wood",Vector3(x+side*0.164,3.48+j*0.28,mid),Vector3(0.157,0.251,2.68),K.lin("644534"))
		b.box(false,"paint",Vector3(x+side*0.197,3.939,0),Vector3(0.19,0.77,5.73),frame)
		var letters:=_label(b.root,legend,Vector3(x+side*0.306,3.933,0),42,Color("ffe0ad"),side*PI/2)
		letters.visibility_range_end=64
		b.box(false,"paint",Vector3(x+side*0.12,4.577,0),Vector3(0.66,0.165,12.36),frame)
		b.box(false,"glow",Vector3(x+side*0.375,4.485,0),Vector3(0.061,0.027,11.98),K.lin("ffddae"))
		var drain:=Vector3(x+side*0.34,0.083,-5.86)
		K.tube(b.st(false,"steel"),drain,drain+Vector3.UP*4.42,0.052,0.052,12,brass)
		for y in [0.35,1.33,2.91,4.22]:
			b.box(false,"paint",drain+Vector3(-side*0.055,y,0),Vector3(0.244,0.044,0.124),frame)


func add_shop(at: Transform3D) -> void:
	var b := Build.new()
	b.root = Node3D.new()
	b.root.transform = at
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	_baked(b, "shop", Vector3(8.6, 4.7, 7.2))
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
	b.solid(false, "matte", Vector3(0, H + 0.15, 0), Vector3(W + 0.2, 0.3, D + 0.2), K.lin("6f6a64"))
	# shopfront: a glass wall with a dark aluminium frame, the door in the middle
	b.solid(false, "matte", Vector3(-5.0, 0.25, fz), Vector3(6.0, 0.5, 0.3), dark)
	b.solid(false, "matte", Vector3(5.0, 0.25, fz), Vector3(6.0, 0.5, 0.3), dark)
	for sx in [-1.0, 1.0]:
		b.solid(false, "glass", Vector3(sx * 5.0, 1.9, fz), Vector3(6.0, 2.8, 0.04), K.lin("c6d8df"))
		for k in 4:
			b.box(false, "steel", Vector3(sx * (2.0 + k * 2.0), 1.9, fz + 0.03), Vector3(0.08, 2.8, 0.08), dark)
		# posters in the windows
		if not b.baked:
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
	_shop_sides(b,brick,K.lin("ecebe6"),"DO‘KON  24/7")
	b.box(true, "matte", Vector3(0, H * 0.5, -fz + 0.19), Vector3(W - 0.4, H, 0.02), K.lin("ecebe6"))
	# a green tiled band low on the walls with a steel rail on it, and the shop's colours in a stripe near the top
	for sx in [-1.0, 1.0]:
		b.box(true, "paint", Vector3(sx * (W * 0.5 - 0.21), 0.6, 0), Vector3(0.02, 1.2, D - 0.5), K.lin("2a9d8f"))
		b.box(true, "steel", Vector3(sx * (W * 0.5 - 0.23), 1.22, 0), Vector3(0.03, 0.05, D - 0.5), K.lin("c9ced3"))
		b.box(true, "glow", Vector3(sx * (W * 0.5 - 0.21), H - 0.45, 0), Vector3(0.02, 0.12, D - 0.5), K.lin("e63946"))
	b.box(true, "glow", Vector3(0, H - 0.45, -fz + 0.21), Vector3(W - 0.5, 0.12, 0.02), K.lin("e63946"))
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
						var spot := gc + Vector3(side * 0.43, y + 0.015 + h * 0.5, z + w * 0.5)
						var yaw := 0.0 if side > 0 else PI
						if use_can:
							cans.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w)), spot), col, design])
						else:
							packs.append([Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.15, h, w - 0.012)), spot), col, design])
						z += w + 0.004
					z += 0.02
		b.box(true, "glow", gc + Vector3(0, 2.0, 2.85), Vector3(1.05, 0.34, 0.04), K.lin(goods[gi * 3]))
		b.box(true, "paint", gc + Vector3(0, 2.0, 2.83), Vector3(1.11, 0.4, 0.03), K.lin("1d1f24"))
		_in_label(b, sections[gi], gc + Vector3(0, 2.0, 2.885), 12, Color(1, 1, 1))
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
	b.box(true, "glow", Vector3(0, 2.5, -fz + 0.22), Vector3(3.2, 0.45, 0.03), K.lin("1f5fa8"))
	_in_label(b, "ICHIMLIKLAR", Vector3(0, 2.5, -fz + 0.25), 30, Color(1, 1, 1))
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
	_in_label(b, "MEVALAR", Vector3(-5.4, 0.45, fz - 1.67), 20, Color(1.0, 0.95, 0.8), PI)
	if not b.baked:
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
	_fire_kit(b, Vector3(W * 0.5 - 0.2, F, 4.9), -1.0)
	# the freezer chest, the bread stand, the ends of the gondolas, a trolley and a plant
	_more_solid(b, [[Vector3(-7.4, F + 0.45, -1.6), Vector3(0.8, 0.9, 4.6)], [Vector3(5.4, F + 1.0, -5.32), Vector3(3.1, 2.0, 0.9)],
		[Vector3(-3.5, F + 0.7, 2.22), Vector3(0.7, 1.4, 0.44)], [Vector3(0.0, F + 0.7, 2.22), Vector3(0.7, 1.4, 0.44)],
		[Vector3(3.5, F + 0.7, 2.22), Vector3(0.7, 1.4, 0.44)], [Vector3(3.05, F + 0.5, 5.15), Vector3(0.6, 1.0, 0.9)]])
	_finish(b, {"marble": _marble, "wood": _wood})
	_bare = false
	_in_light(b, Vector3(-3.0, 3.6, 0.0), 10.0, 0.9)
	_in_light(b, Vector3(3.5, 3.6, 0.0), 10.0, 0.9)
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
func add_eatery(kind: String, at: Transform3D) -> void:
	var cafe := kind == "cafe"
	var b := Build.new()
	b.root = Node3D.new()
	b.root.transform = at
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	_baked(b, "cafe" if cafe else "restaurant", Vector3(8.6, 4.7, 7.2))
	if cafe and b.baked:
		# the coffee machine turns its back to the guests: a painted plate with the house's name on it
		for q: Array in [[Vector3(-5.0, 1.63, -4.288), Vector3(0.82, 0.60, 0.012), "8a6530"], [Vector3(-5.0, 1.63, -4.281), Vector3(0.79, 0.57, 0.012), "17332b"]]:
			var pl := MeshInstance3D.new()
			var bx := BoxMesh.new()
			bx.size = q[1]
			var pm := StandardMaterial3D.new()
			pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pm.albedo_color = Color(String(q[2]))
			bx.material = pm
			pl.mesh = bx
			pl.position = q[0]
			b.root.add_child(pl)
		_label(b.root, "QAHVA", Vector3(-5.0, 1.68, -4.27), 16, Color("d9b679"))
		_label(b.root, "yangi qovurilgan", Vector3(-5.0, 1.53, -4.27), 6, Color("c9b893"))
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
	_shop_sides(b,outer,wall,"QAHVA" if cafe else "SAMARQAND")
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
	_in_label(b, menu, Vector3(cc.x, F + 3.5, -fz + 0.27), 22, Color(1.0, 0.92, 0.6))
	if cafe:
		# the coffee machine and a glass cake case on the counter, real cakes and croissants in it
		b.box(true, "steel", cc + Vector3(-2.0, 1.4, -0.1), Vector3(0.8, 0.5, 0.5), K.lin("b8bcc0"))
		b.box(true, "paint", cc + Vector3(-2.0, 1.4, 0.16), Vector3(0.6, 0.15, 0.02), K.lin("c0392b"))
		b.box(true, "glass", cc + Vector3(1.4, 1.38, 0.0), Vector3(1.6, 0.48, 0.7), K.lin("e6f0f2"))
		b.box(true, "paint", cc + Vector3(1.4, 1.155, 0.0), Vector3(1.5, 0.02, 0.6), K.lin("ffffff"))
		_prop(b.root, "carrot_cake", cc + Vector3(0.95, 1.165, -0.05), 0.4)
		_prop(b.root, "strawberry_chocolate_cake", cc + Vector3(1.55, 1.165, 0.05), 1.1)
		for k in 3:
			_prop(b.root, "croissant", cc + Vector3(1.95, 1.165, -0.15 + k * 0.14), 0.3 * k)
		# a little stand of croissants by the till too
		K.disc(b.st(true, "paint"), cc + Vector3(2.55, 1.16, 0.1), Vector3.UP, 0.2, 16, K.lin("ffffff"))
		for k in 2:
			_prop(b.root, "croissant", cc + Vector3(2.5 + k * 0.1, 1.17, 0.05 + k * 0.1), 0.5 + k)
	else:
		# a samovar and bread on the counter
		b.box(true, "steel", cc + Vector3(-2.0, 1.45, 0.0), Vector3(0.45, 0.6, 0.45), K.lin("c9a24a"))
		for k in 5:
			b.box(true, "wood", cc + Vector3(0.2 + k * 0.5, 1.2, 0.0), Vector3(0.38, 0.08, 0.38), K.lin("d39a4c"))
	# pendant lamps: black metal shades over the cafe tables, brass lanterns in the restaurant
	for i in 3:
		for j in 2:
			var lp := Vector3(-4.0 + i * 4.0 + 2.0, H - 0.1, -0.5 + j * 3.2)
			_prop(b.root, "hanging_industrial_lamp" if cafe else "lantern_chandelier_01", lp, 0.0, 1.0 if cafe else 1.15)
			b.box(true, "glow", lp + Vector3(0, -1.3 if cafe else -0.62, 0), Vector3(0.14, 0.1, 0.14), K.lin("ffd9a0"))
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
		if cafe:
			# a round marble-topped bistro table on a black iron foot
			var ts := b.st(true, "steel")
			K.tube(ts, t + Vector3(0, 0.02, 0), t + Vector3(0, 0.73, 0), 0.035, 0.035, 10, K.lin("1d1d20"))
			K.tube(ts, t, t + Vector3(0, 0.03, 0), 0.26, 0.24, 16, K.lin("1d1d20"))
			K.tube(b.st(true, "marble"), t + Vector3(0, 0.735, 0), t + Vector3(0, 0.775, 0), 0.47, 0.47, 24, K.lin("f2efea"))
			_coll(b, t + Vector3(0, 0.39, 0), Vector3(0.12, 0.78, 0.12))
			_coll(b, t + Vector3(0, 0.755, 0), Vector3(0.66, 0.05, 0.66))
		else:
			b.solid(true, "wood", t + Vector3(0, 0.37, 0), Vector3(0.12, 0.74, 0.12), K.lin("6b4428"))
			b.box(true, "wood", t + Vector3(0, 0.76, 0), Vector3(tw, 0.04, 0.9), cloth)
			# the cloth hangs over the edges
			b.box(true, "paint", t + Vector3(0, 0.66, 0.46), Vector3(tw + 0.02, 0.2, 0.01), cloth)
			b.box(true, "paint", t + Vector3(0, 0.66, -0.46), Vector3(tw + 0.02, 0.2, 0.01), cloth)
			b.box(true, "paint", t + Vector3(0, 0.04, 0), Vector3(0.5, 0.04, 0.5), K.lin("3b2a20"))
		var seats: Array = [Vector3(-tw * 0.5 - 0.3, 0, 0), Vector3(tw * 0.5 + 0.3, 0, 0)]
		if not cafe:
			seats = [Vector3(-0.5, 0, -0.75), Vector3(0.5, 0, -0.75), Vector3(-0.5, 0, 0.75), Vector3(0.5, 0, 0.75)]
		for sp in seats:
			var ch: Vector3 = t + sp
			var cy: float = (-signf(sp.x) * PI * 0.5) if cafe else (0.0 if sp.z < 0.0 else PI)
			_prop(b.root, "painted_wooden_chair_01" if not cafe else "gallinera_chair", ch, cy)
			_seat(b.root, ch, cy, 0.475, -0.6)
		# cups and saucers, or plates and a dish of plov
		var cs := b.st(true, "paint")
		for k in 2:
			var cp: Vector3 = t + Vector3(-0.22 + k * 0.44, 0.78, 0.05 - k * 0.1)
			if cafe:
				K.disc(cs, cp + Vector3(0, 0.005, 0), Vector3.UP, 0.08, 14, K.lin("ffffff"))
				K.tube(cs, cp + Vector3(0, 0.005, 0), cp + Vector3(0, 0.08, 0), 0.035, 0.045, 12, K.lin("ffffff"))
				K.disc(cs, cp + Vector3(0, 0.07, 0), Vector3.UP, 0.04, 12, K.lin("3b2414"))
			else:
				K.disc(cs, t + Vector3(-0.5 + k, 0.785, 0), Vector3.UP, 0.15, 16, K.lin("ffffff"))
		if not cafe:
			K.tube(cs, t + Vector3(0, 0.78, 0), t + Vector3(0, 0.82, 0), 0.26, 0.3, 20, K.lin("2a5fa8"))   # a blue lagan
			K.disc(cs, t + Vector3(0, 0.84, 0), Vector3.UP, 0.27, 20, K.lin("e0a040"))                    # of plov
		else:
			_prop(b.root, "croissant", t + Vector3(0.12, 0.775, -0.2), 1.0)
	if not cafe:
		# a tapchan in the corner: a raised platform with a low table and cushions, an ikat panel on the wall
		var tp := Vector3(5.4, F, -3.2)
		b.solid(true, "wood", tp + Vector3(0, 0.25, 0), Vector3(3.6, 0.5, 2.6), K.lin("6b4428"))
		b.box(true, "paint", tp + Vector3(0, 0.52, 0), Vector3(3.4, 0.04, 2.4), K.lin("a3202a"))
		b.box(true, "wood", tp + Vector3(0, 0.75, 0), Vector3(1.6, 0.06, 1.0), K.lin("4a2a18"))
		_prop(b.root, "tea_set_01", tp + Vector3(0, 0.78, 0), 0.3)
		_prop(b.root, "brass_pot_01", tp + Vector3(1.4, 0.54, 0.9))
		for k in 3:
			_prop(b.root, "brass_pot_01", Vector3(cc.x - 1.8 + k * 1.8, F + 2.62, -fz + 0.42), 0.0, 0.8)
		for k in 6:
			b.box(true, "paint", tp + Vector3(-1.4 + k * 0.56, 0.62, -1.05), Vector3(0.45, 0.16, 0.3), [K.lin("1f6fb2"), K.lin("e0a040"), K.lin("2a9d8f")][k % 3])
		for k in 7:
			b.box(true, "paint", Vector3(W * 0.5 - 0.23, 2.6, -5.0 + k * 0.55), Vector3(0.02, 1.6, 0.5), [K.lin("a3202a"), K.lin("f2c94c"), K.lin("1f6fb2"), K.lin("2a9d8f")][k % 4])
	# plants by the windows
	for sx in [-1.0, 1.0]:
		var pp := Vector3(sx * 7.2, F, fz - 0.7)
		_prop(b.root, "potted_plant_04", pp, sx, 4.2)
		_coll(b, pp + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6))
	if cafe:
		# stools at the counter, a chalkboard of the day's offers by the door, art on the walls
		for k in 3:
			var stp := cc + Vector3(-2.2 + k * 1.1, 0, 1.05)
			_prop(b.root, "bar_chair_round_01", stp, PI)
			_seat(b.root, stp, PI, 0.75, 0.6)
		_prop(b.root, "standing_chalkboard_01", Vector3(-2.6, F, fz - 1.1), 0.25)
		_in_label(b, "BUGUN:\nKAPUCHINO\n$3", Vector3(-2.6, F + 1.05, fz - 0.98), 20, Color(0.95, 0.95, 0.9), 0.25)
		for k in 2:
			var ap := Vector3(-W * 0.5 + 0.22, 2.4, -1.5 + k * 3.4)
			b.box(true, "wood", ap, Vector3(0.04, 1.1, 1.5), K.lin("2b1d14"))
			b.box(true, "paint", ap + Vector3(0.025, 0, 0), Vector3(0.01, 0.95, 1.35), [K.lin("c46a3a"), K.lin("3d6e8a")][k])
			b.box(true, "paint", ap + Vector3(0.03, -0.1, 0.2), Vector3(0.01, 0.4, 0.6), [K.lin("f1c27d"), K.lin("e9e2d0")][k])
	_fire_kit(b, Vector3(W * 0.5 - 0.2, F, 3.4), -1.0)
	if cafe:      # the bar along the window, a sofa with its low table, books, the chalkboard
		_more_solid(b, [[Vector3(-7.55, F + 0.53, 1.2), Vector3(0.5, 1.06, 6.6)], [Vector3(7.03, F + 0.35, -3.55), Vector3(0.95, 0.7, 2.1)],
			[Vector3(5.7, F + 0.2, -3.55), Vector3(0.6, 0.4, 0.9)], [Vector3(5.35, F + 1.17, -5.64), Vector3(1.9, 2.35, 0.32)], [Vector3(-2.6, F + 0.5, fz - 1.1), Vector3(0.6, 1.0, 0.5)]])
	else:         # a chest by the wall
		_more_solid(b, [[Vector3(-7.52, F + 0.39, -3.0), Vector3(0.54, 0.78, 1.56)]])
	_finish(b, {"marble": _marble, "wood": _wood})
	_bare = false
	_in_light(b, Vector3(-3.0, 3.6, 0.0), 10.0, 0.9)
	_in_light(b, Vector3(3.5, 3.6, 0.0), 10.0, 0.9)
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
const OUTFITS := [["rb_m02", "Sport uslubi", 300], ["rb_m03", "Kundalik", 400], ["rb_m07", "Ko'cha uslubi", 600],
	["rb_m14", "Klassik", 900], ["rb_m15", "Oq yozgi", 500], ["rb_m17", "Biznes", 1200], ["qahramon", "Boshlang'ich", 0]]


## a clothes shop: seven outfits on stands along the walls, racks of shirts, a mirror and a till. E next to an
## outfit buys it and the player wears it from then on.
func add_clothes(at: Transform3D) -> void:
	var b := Build.new()
	b.root = Node3D.new()
	b.root.transform = at
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	_baked(b, "clothes", Vector3(8.6, 4.7, 7.2))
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
	_shop_sides(b,outer,K.lin("efece6"),"KIYIMLAR")
	b.box(true, "matte", Vector3(0, H * 0.5, -fz + 0.19), Vector3(W - 0.4, H, 0.02), K.lin("efece6"))
	b.box(true, "wood", Vector3(0, 3.3, -fz + 0.22), Vector3(W - 0.6, 0.12, 0.04), K.lin("4a2f1d"))
	# warm oak panels low on the walls and a deep green back wall behind the outfits
	b.box(true, "paint", Vector3(0, 1.9, -fz + 0.205), Vector3(W - 0.5, 2.6, 0.01), K.lin("1f4a3c"))
	for sx in [-1.0, 1.0]:
		b.box(true, "wood", Vector3(sx * (W * 0.5 - 0.21), 0.5, 0), Vector3(0.02, 1.0, D - 0.5), K.lin("8a6240"))
		b.box(true, "wood", Vector3(sx * (W * 0.5 - 0.22), 1.02, 0), Vector3(0.03, 0.05, D - 0.5), K.lin("4a2f1d"))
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
		var ep := sp + fwd * 0.62 + Vector3(cos(yaw), 0, -sin(yaw)) * 0.62
		var eb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.45)
		K.tube(b.st(true, "steel"), ep, ep + Vector3(0, 0.78, 0), 0.015, 0.015, 6, K.lin("2a2a2e"), 0.0, false)
		K.box(b.st(true, "wood"), Vector3.ZERO, Vector3(0.62, 0.36, 0.025), K.lin("3a2a1e"), 0.0, Transform3D(eb, ep + Vector3(0, 0.88, 0)))
		K.box(b.st(true, "paint"), Vector3.ZERO, Vector3(0.56, 0.3, 0.01), K.lin("f5efe2"), 0.0, Transform3D(eb, ep + Vector3(0, 0.88, 0) + eb * Vector3(0, 0, 0.014)))
		var lb := _in_label(b, tag, ep + Vector3(0, 0.88, 0) + eb * Vector3(0, 0, 0.022), 12, Color(0.1, 0.08, 0.06), yaw)
		if lb:
			lb.rotation = eb.get_euler()
		var sc := load("res://assets/%s/%s.glb" % ["people_sd" if main._light() else "people", o[0]]) as PackedScene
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
	# ceiling spots, and white pendant lamps over the table
	for i in 4:
		for j in 2:
			b.box(true, "glow", Vector3(-6.0 + i * 4.0, H - 0.12, -2.5 + j * 4.0), Vector3(0.5, 0.04, 0.5), K.lin("fff6e6"))
	for k in 3:
		_prop(b.root, "modern_ceiling_lamp_01", Vector3(tb.x - 0.9 + k * 0.9, H - 1.27, tb.z))
	# a rug under the table, and ottomans by the mirror to sit on while trying things
	b.box(true, "paint", tb + Vector3(0, 0.005, 0), Vector3(4.2, 0.01, 2.6), K.lin("b9a58a"))
	for k in 2:
		var op := Vector3(-5.3 + k * 1.2, F, 4.7)
		_prop(b.root, "ottoman_01", op, 0.0, 0.9)
		_coll(b, op + Vector3(0, 0.25, 0), Vector3(0.75, 0.5, 0.5))
		_seat(b.root, op, PI, 0.52, 0.6)
	for sx in [-1.0, 1.0]:
		var pp := Vector3(sx * 7.2, F, fz - 0.8)
		_prop(b.root, "potted_plant_04", pp, sx, 4.2)
		_coll(b, pp + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6))
	_prop(b.root, "side_table_01", cc + Vector3(-2.0, 0, 0.0), PI)
	for k in 3:
		b.box(true, "paint", cc + Vector3(-2.0, 0.6 + k * 0.08, 0.0), Vector3(0.36, 0.07, 0.3), cols[(k + 2) % cols.size()])
	_fire_kit(b, Vector3(W * 0.5 - 0.2, F, 4.9), -1.0)
	_more_solid(b, [[Vector3(7.0, F + 0.9, -2.8), Vector3(0.6, 1.8, 2.9)], [Vector3(7.0, F + 0.9, 0.8), Vector3(0.6, 1.8, 2.9)], [cc + Vector3(-2.0, 0.3, 0.0), Vector3(0.5, 0.6, 0.5)]])
	_finish(b, {"marble": _marble, "wood": _wood})
	_bare = false
	_in_light(b, Vector3(-3.0, 3.6, -1.0), 10.0, 0.9)
	_in_light(b, Vector3(3.5, 3.6, 1.0), 10.0, 0.9)
	var place := {"kind": "clothes", "root": b.root, "doors": _doors(b, Vector3(0, F, fz), 2.2, 3.1),
		"half": Vector3(W * 0.5, H, D * 0.5), "staff": [], "people": [], "robbed": 0.0, "fear": 0.0,
		"counter": cc + Vector3(0, 0, -0.9), "looks": looks}
	if not _staff.is_empty():
		place.staff.append(_npc(b.root, _staff[0], cc + Vector3(0, 0, 0.85), PI))
	if not _people.is_empty():
		var lp := [Vector3(-3.0, F, 3.8), Vector3(3.0, F, 3.8), Vector3(3.0, F, -1.6), Vector3(-3.0, F, -1.6)]
		place.people.append(_npc(b.root, _people[3 % _people.size()], lp[0], 0.0, lp))
	places.append(place)


## the car dealer's showroom (replaces the old closed glass box): white frame, glass on three sides, a polished
## floor, the dearest car turning slowly on a lit podium is placed by the dealer; a sales desk, a lounge to sit in,
## plants, and the name on a dark feature wall. cx, cz, y: the middle of its floor; front: +1 or -1, the street side.
const SHOWROOM_CAR := Vector3(4.0, 0.32, -0.3)

func add_showroom(at: Transform3D) -> void:
	var b := Build.new()
	b.root = Node3D.new()
	b.root.transform = at
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	_baked(b, "showroom", Vector3(11.6, 5.5, 6.6))
	var W := 22.0
	var D := 11.0
	var H := 5.5
	var F := 0.12
	var fz := D * 0.5
	var white := K.lin("efefed")
	var gl := K.lin("bcd3dc")
	var door_x := -3.0
	b.solid(true, "marble", Vector3(0, F * 0.5, 0), Vector3(W, F, D), K.lin("d9d9d6"))
	b.solid(false, "matte", Vector3(0, H * 0.5, -fz), Vector3(W, H, 0.35), white)
	for sx in [-1.0, 1.0]:
		b.solid(false, "glass", Vector3(sx * W * 0.5, (H - 0.6) * 0.5, 0), Vector3(0.1, H - 0.6, D), gl)
	var gh := H - 0.6
	b.solid(false, "glass", Vector3((-W * 0.5 + door_x - 1.2) * 0.5, gh * 0.5, fz), Vector3(door_x - 1.2 + W * 0.5, gh, 0.1), gl)
	b.solid(false, "glass", Vector3((W * 0.5 + door_x + 1.2) * 0.5, gh * 0.5, fz), Vector3(W * 0.5 - door_x - 1.2, gh, 0.1), gl)
	b.solid(false, "glass", Vector3(door_x, (3.1 + gh) * 0.5, fz), Vector3(2.4, gh - 3.1, 0.1), gl)
	for k in 7:
		var mx := -W * 0.5 + k * W / 6.0
		if absf(mx - door_x) > 1.4:
			b.box(false, "steel", Vector3(mx, gh * 0.5, fz + 0.06), Vector3(0.08, gh, 0.08), K.lin("d0d4d8"))
	b.solid(false, "matte", Vector3(0, H - 0.3, 0), Vector3(W + 1.2, 0.6, D + 1.2), white)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.box(false, "matte", Vector3(sx * W * 0.5, H * 0.5, sz * fz), Vector3(0.5, H, 0.5), white)
	b.box(false, "matte", Vector3(0, H - 1.0, fz + 0.15), Vector3(W, 0.9, 0.3), white)
	plate(b.root, "sign_motors", Vector3(0, H - 1.0, fz + 0.42), 6.4, 0.0, 0.1)
	# inside: a bright ceiling of light panels, a dark feature wall with the name, a lit podium
	b.box(true, "matte", Vector3(0, H - 0.62, 0), Vector3(W - 0.4, 0.04, D - 0.4), K.lin("f7f7f5"))
	for i in 4:
		for j in 2:
			b.box(true, "glow", Vector3(-7.5 + i * 5.0, H - 0.65, -2.0 + j * 4.0), Vector3(2.6, 0.02, 0.5), K.lin("fff8ee"))
	b.box(true, "paint", Vector3(0, 2.4, -fz + 0.19), Vector3(14.0, 3.6, 0.02), K.lin("26282d"))
	b.box(true, "glow", Vector3(0, 0.62, -fz + 0.21), Vector3(14.0, 0.04, 0.02), K.lin("ff4a3a"))
	b.box(true, "glow", Vector3(0, 4.18, -fz + 0.21), Vector3(14.0, 0.04, 0.02), K.lin("ff4a3a"))
	if not b.baked:
		plate(b.root, "sign_motors", Vector3(0, 3.12, -fz + 0.27), 6.0, 0.0, 0.05)
	_in_label(b, "yangi va tanlangan mashinalar", Vector3(0, 2.25, -fz + 0.22), 34, Color(0.85, 0.85, 0.88))
	var pc := Vector3(SHOWROOM_CAR.x, 0, SHOWROOM_CAR.z)
	var ps := b.st(true, "steel")
	K.tube(ps, pc + Vector3(0, F, 0), pc + Vector3(0, 0.3, 0), 3.0, 3.0, 40, K.lin("e9e9ea"))
	K.disc(b.st(true, "marble"), pc + Vector3(0, 0.301, 0), Vector3.UP, 3.0, 40, K.lin("f4f4f4"))
	K.tube(b.st(true, "glow"), pc + Vector3(0, F + 0.03, 0), pc + Vector3(0, F + 0.09, 0), 3.02, 3.02, 40, K.lin("ffe2b0"), 0.0, false)
	_coll(b, pc + Vector3(0, 0.15, 0), Vector3(4.2, 0.3, 4.2))
	# the sales desk, two chairs for buyers, a laptop and a brochure stand
	var dk := Vector3(-7.2, F, -3.0)
	_prop(b.root, "metal_office_desk", dk, 0.0)
	_coll(b, dk + Vector3(0, 0.4, 0), Vector3(2.0, 0.8, 0.95))
	_prop(b.root, "classic_laptop", dk + Vector3(0.3, 0.79, -0.1), PI)
	for k in 2:
		var chp := dk + Vector3(-0.5 + k * 1.0, 0, 1.15)
		_prop(b.root, "gallinera_chair", chp, PI)
		_seat(b.root, chp, PI, 0.475, 0.6)
	# a lounge by the front glass: a sofa, an armchair and a low table
	var sf := Vector3(-10.2, F, 2.6)
	_prop(b.root, "sofa_01", sf, PI * 0.5)
	_coll(b, sf + Vector3(0, 0.35, 0), Vector3(0.66, 0.7, 1.57))
	_sit_prop(b.root, sf, PI * 0.5, 0.47, 0.05, [-0.4, 0.4])
	_prop(b.root, "modern_coffee_table_02", sf + Vector3(1.5, 0, 0), 0.0, 0.8)
	_coll(b, sf + Vector3(1.5, 0.15, 0), Vector3(0.95, 0.3, 0.95))
	var ac := sf + Vector3(3.0, 0, 0)
	_prop(b.root, "modern_arm_chair_01", ac, -PI * 0.5)
	_coll(b, ac + Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.8))
	_seat(b.root, ac + Vector3(-0.1, 0, 0), -PI * 0.5, 0.46)
	for pp in ([Vector3(-10.3, F, -4.7), Vector3(10.35, F, -3.6), Vector3(10.3, F, 4.6)] if b.baked else
			[Vector3(-10.3, F, -4.7), Vector3(10.3, F, -4.7), Vector3(10.3, F, 4.7), Vector3(-10.3, F, 4.6)]):
		_prop(b.root, "potted_plant_04", pp, pp.x, 4.5)
		_coll(b, pp + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6))
	# the coffee cabinet, the board of colours, the offer on its stand
	_more_solid(b, [[Vector3(9.7, F + 0.45, -4.81), Vector3(1.9, 0.9, 0.52)], [Vector3(9.9, F + 0.88, 2.1), Vector3(0.12, 1.75, 1.5)], [Vector3(0.42, F + 0.6, 1.75), Vector3(0.4, 1.2, 0.4)]])
	_finish(b, {"marble": _marble, "wood": _wood})
	_bare = false
	_in_light(b, Vector3(-5.0, H - 1.2, 0.0), 12.0, 0.9)
	_in_light(b, Vector3(4.0, H - 1.2, -0.3), 12.0, 1.0)
	var place := {"kind": "showroom", "root": b.root, "doors": _doors(b, Vector3(door_x, F, fz), 2.4, 3.1),
		"half": Vector3(W * 0.5, H, D * 0.5), "staff": [], "people": [], "robbed": 0.0, "fear": 0.0,
		"counter": dk + Vector3(0, 0, 0.9)}
	if not _staff.is_empty():
		place.staff.append(_npc(b.root, _staff[4 % _staff.size()], dk + Vector3(0, 0, -0.85), 0.0))
	if not _people.is_empty():
		var lp := [Vector3(0.0, F, 3.9), Vector3(8.6, F, 3.9), Vector3(8.6, F, -4.3), Vector3(0.0, F, -4.3)]
		place.people.append(_npc(b.root, _people[5 % _people.size()], lp[0], 0.0, lp))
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
## true when the point is inside any building with an interior (out of sight of the sky)
# ---------------------------------------------------------------- the home
## A five-storey apartment block by the city centre. The flat on the ground floor is for sale: buy it at the front
## door, and it is yours: the door opens for you, and in the bedroom you can sleep till morning (health comes back,
## the game is saved). Living room with a sofa and TV, an open kitchen, a bedroom, a study and a bathroom.
const HOME_PRICE := 8000
const HOME_W := 20.0
const HOME_D := 14.0
const HOME_H := 3.3                 ## the flat's ceiling
const HOME_STOREY := 3.3
const HOME_FLOORS := 5
var home_owned := false
var _home: Dictionary = {}


## a block of flats next door to the player's own, with a stair hall you can walk in and climb to the roof
func add_podyezd(at: Transform3D) -> void:
	var b := Build.new()
	places.append(Podyezd.build(self, b, at))


func add_home(at: Transform3D) -> void:
	var b := Build.new()
	b.root = Node3D.new()
	b.root.transform = at
	add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	var W := HOME_W
	var D := HOME_D
	var H := HOME_H
	var F := 0.12
	var fz := D * 0.5
	var hw := W * 0.5
	var top := HOME_STOREY * HOME_FLOORS
	_baked(b, "home", Vector3(hw + 5.0, H, fz))
	var wall := K.lin("d8c7a8")       # warm sand render
	var base := K.lin("6b5a4a")       # a stone plinth
	var trim := K.lin("f2eee6")
	var frame := K.lin("3a3f45")
	var glass := K.lin("9fb8c4")
	# --- the outside: walls to the roof, the front with the flat's door and windows
	b.solid(true, "wood", Vector3(0, F * 0.5, 0), Vector3(W, F, D), K.lin("b98a5e"))
	if b.baked:
		# the bedroom's window in the back wall (x -9.15..-7.45, y 1.05..2.55)
		b.solid(false, "matte", Vector3(0, (top + 2.55) * 0.5, -fz), Vector3(W, top - 2.55, 0.35), wall)
		b.solid(false, "matte", Vector3(0, 0.525, -fz), Vector3(W, 1.05, 0.35), wall)
		b.solid(false, "matte", Vector3((-7.45 + hw) * 0.5, 1.8, -fz), Vector3(hw + 7.45, 1.5, 0.35), wall)
		b.solid(false, "matte", Vector3((-9.15 - hw) * 0.5, 1.8, -fz), Vector3(hw - 9.15, 1.5, 0.35), wall)
		b.solid(false, "glass", Vector3(-8.3, 1.8, -fz), Vector3(1.7, 1.5, 0.04), glass)
	else:
		b.solid(false, "matte", Vector3(0, top * 0.5, -fz), Vector3(W, top, 0.35), wall)
	b.solid(false, "matte", Vector3(-hw, top * 0.5, 0), Vector3(0.35, top, D), wall)
	b.solid(false, "matte", Vector3(hw, top * 0.5, 0), Vector3(0.35, top, D), wall)
	# front: solid wall above the flat, the ground floor has the door (x -0.7..0.7) and two wide windows
	b.solid(false, "matte", Vector3(0, (top + H) * 0.5, fz), Vector3(W, top - H, 0.35), wall)
	for sx in [-1.0, 1.0]:
		var xc: float = sx * 5.5
		b.solid(false, "matte", Vector3(sx * 0.85, H * 0.5, fz), Vector3(0.3, H, 0.35), wall)
		b.solid(false, "matte", Vector3(sx * 9.2, H * 0.5, fz), Vector3(1.6, H, 0.35), wall)
		b.solid(false, "matte", Vector3(sx * 1.8, H * 0.5, fz), Vector3(1.6, H, 0.35), wall)
		b.solid(false, "matte", Vector3(xc, 0.45, fz), Vector3(5.8, 0.9, 0.35), base)
		b.solid(false, "matte", Vector3(xc, H - 0.25, fz), Vector3(5.8, 0.5, 0.35), wall)
		b.solid(false, "glass", Vector3(xc, 1.85, fz), Vector3(5.8, 1.9, 0.04), glass)
		for k in 4:
			b.box(false, "paint", Vector3(xc - 2.9 + k * 1.93, 1.85, fz + 0.02), Vector3(0.07, 1.9, 0.07), frame)
		b.box(false, "paint", Vector3(xc, 0.92, fz + 0.06), Vector3(5.9, 0.06, 0.2), trim)
	b.solid(false, "matte", Vector3(0, (2.4 + H) * 0.5, fz), Vector3(1.4, H - 2.4, 0.35), wall)
	# a plinth band and a cornice between the floors, the roof with a parapet
	for sz in [-1.0, 1.0]:
		b.box(false, "matte", Vector3(0, 0.3, sz * (fz + 0.02)), Vector3(W + 0.1, 0.6, 0.36), base)
	for f in range(1, HOME_FLOORS + 1):
		var y := f * HOME_STOREY
		# only round the outside: a whole slab would hang below the flat's own ceiling
		for sd in [-1.0, 1.0]:
			b.box(false, "matte", Vector3(0, y, sd * fz), Vector3(W + 0.3, 0.18, 0.3), trim)
			b.box(false, "matte", Vector3(sd * hw, y, 0), Vector3(0.3, 0.18, D - 0.3), trim)
	b.solid(false, "matte", Vector3(0, top + 0.1, 0), Vector3(W, 0.2, D), K.lin("8c8a86"))
	b.box(false, "matte", Vector3(0, top + 0.5, fz), Vector3(W + 0.2, 0.8, 0.25), wall)
	b.box(false, "matte", Vector3(0, top + 0.5, -fz), Vector3(W + 0.2, 0.8, 0.25), wall)
	b.box(false, "matte", Vector3(hw, top + 0.5, 0), Vector3(0.25, 0.8, D), wall)
	b.box(false, "matte", Vector3(-hw, top + 0.5, 0), Vector3(0.25, 0.8, D), wall)
	# the upper floors: windows on all four sides (some lit, some with curtains), balconies at the front
	var rng := RandomNumberGenerator.new()
	rng.seed = 1207
	var curtains := [K.lin("c9b48f"), K.lin("8fa7b8"), K.lin("b5735e"), K.lin("e8e2d6")]
	for f in range(1, HOME_FLOORS):
		var y := f * HOME_STOREY + 1.6
		for i in 5:
			var x := -8.0 + i * 4.0
			for sz in [-1.0, 1.0]:
				var z: float = sz * (fz + 0.19)
				b.box(false, "paint", Vector3(x, y, z), Vector3(1.7, 1.75, 0.05), frame)
				b.box(false, "glass", Vector3(x, y, z + sz * 0.02), Vector3(1.55, 1.6, 0.02), glass)
				if rng.randf() < 0.45:
					b.box(false, "matte", Vector3(x - 0.45, y, z - sz * 0.04), Vector3(0.6, 1.55, 0.02), curtains[rng.randi() % curtains.size()])
				b.box(false, "matte", Vector3(x, y - 0.92, z + sz * 0.08), Vector3(1.9, 0.08, 0.2), trim)
		for i in 3:
			var z2 := -4.0 + i * 4.0
			for sx in [-1.0, 1.0]:
				var x2: float = sx * (hw + 0.19)
				b.box(false, "paint", Vector3(x2, y, z2), Vector3(0.05, 1.75, 1.7), frame)
				b.box(false, "glass", Vector3(x2 + sx * 0.02, y, z2), Vector3(0.02, 1.6, 1.55), glass)
		# two balconies on each floor at the front: a slab, glass and a rail
		for sx in [-1.0, 1.0]:
			var bx: float = sx * 6.0
			var by := f * HOME_STOREY + 0.1
			b.box(false, "matte", Vector3(bx, by, fz + 0.75), Vector3(3.2, 0.16, 1.4), trim)
			b.box(false, "glass", Vector3(bx, by + 0.55, fz + 1.42), Vector3(3.2, 0.9, 0.03), K.lin("cfe6ee"))
			b.box(false, "steel", Vector3(bx, by + 1.02, fz + 1.42), Vector3(3.25, 0.06, 0.08), K.lin("c0c6cc"))
			for s2 in [-1.0, 1.0]:
				b.box(false, "glass", Vector3(bx + s2 * 1.6, by + 0.55, fz + 0.75), Vector3(0.03, 0.9, 1.4), K.lin("cfe6ee"))
	# a canopy over the door, the house number, a lamp, two planters and a step
	b.box(false, "paint", Vector3(0, H - 0.1, fz + 0.8), Vector3(2.6, 0.12, 1.5), frame)
	b.box(false, "glow", Vector3(0, H - 0.17, fz + 0.8), Vector3(0.5, 0.02, 0.5), K.lin("ffe2b0"))
	b.solid(false, "matte", Vector3(0, 0.08, fz + 0.75), Vector3(2.2, 0.16, 1.2), base)
	_label(b.root, "12", Vector3(1.2, 2.55, fz + 0.2), 90, Color(0.15, 0.13, 0.1))
	b.box(false, "paint", Vector3(0, top + 0.62, fz + 0.16), Vector3(7.8, 1.15, 0.06), K.lin("23272c"))
	b.box(false, "steel", Vector3(0, top + 0.07, fz + 0.18), Vector3(7.9, 0.05, 0.05), K.lin("c9a75c"))
	b.box(false, "steel", Vector3(0, top + 1.18, fz + 0.18), Vector3(7.9, 0.05, 0.05), K.lin("c9a75c"))
	_label(b.root, "QIROL TURAR-JOY", Vector3(0, top + 0.62, fz + 0.2), 82, Color(0.98, 0.9, 0.7))
	for sx in [-1.0, 1.0]:
		b.solid(false, "matte", Vector3(sx * 2.0, 0.35, fz + 0.8), Vector3(0.8, 0.7, 0.8), K.lin("4b4f55"))
		b.box(false, "matte", Vector3(sx * 2.0, 0.85, fz + 0.8), Vector3(0.7, 0.35, 0.7), K.lin("3f7d3a"))
	# the sale board on two posts in the front yard: hidden once the flat is the player's
	var sale := Node3D.new()
	sale.position = Vector3(-3.9, 0, fz + 2.1)
	b.root.add_child(sale)
	var sp := {}
	var sw := StreetKit._st(sp, "paint")
	for px in [-0.85, 0.85]:
		K.box(sw, Vector3(px, 0.85, 0), Vector3(0.08, 1.7, 0.08), K.lin("2b2f33"))
	K.box(sw, Vector3(0, 1.55, 0), Vector3(2.1, 1.25, 0.05), K.lin("c0262b"))
	K.box(sw, Vector3(0, 1.55, 0.03), Vector3(1.94, 1.09, 0.02), K.lin("fbf8f2"))
	K.box(sw, Vector3(0, 1.17, 0.045), Vector3(1.94, 0.3, 0.01), K.lin("c0262b"))
	sale.add_child(_kit_mesh(sp))
	_label(sale, "SOTILADI", Vector3(0, 1.75, 0.06), 46, Color(0.75, 0.08, 0.08))
	_label(sale, "2 xonali kvartira", Vector3(0, 1.45, 0.06), 20, Color(0.2, 0.2, 0.22))
	_label(sale, "$%d" % HOME_PRICE, Vector3(0, 1.17, 0.06), 26, Color(1, 1, 1))
	# --- inside: ceiling, wall liners, the walls between the rooms (doorways 1.2 m)
	var ivory := K.lin("efe5d6")
	b.box(true, "matte", Vector3(0, H + 0.05, 0), Vector3(W - 0.4, 0.1, D - 0.4), K.lin("fbfaf7"))
	b.box(true, "matte", Vector3(0, H * 0.5, -fz + 0.19), Vector3(W - 0.4, H, 0.02), ivory)
	for sx in [-1.0, 1.0]:
		b.box(true, "matte", Vector3(sx * (hw - 0.19), H * 0.5, 0), Vector3(0.02, H, D - 0.4), ivory)
	var iw := 0.14
	var doorways := [[-3.0, -1.8], [1.2, 2.4], [6.5, 7.7]]
	var xs := [-hw + 0.18]
	for dw in doorways:
		xs.append(dw[0])
		xs.append(dw[1])
	xs.append(hw - 0.18)
	for k in range(0, xs.size(), 2):
		var xa: float = xs[k]
		var xb: float = xs[k + 1]
		b.solid(true, "matte", Vector3((xa + xb) * 0.5, H * 0.5, 0), Vector3(xb - xa, H, iw), ivory)
	for dw in doorways:
		b.solid(true, "matte", Vector3((dw[0] + dw[1]) * 0.5, H - 0.4, 0), Vector3(1.2, 0.8, iw), ivory)
		for e in dw:
			b.box(true, "wood", Vector3(e, 1.25, 0), Vector3(0.08, 2.5, iw + 0.04), K.lin("8a5a36"))
	for x in [0.0, 5.0]:
		b.solid(true, "matte", Vector3(x, H * 0.5, -fz * 0.5 - 0.05), Vector3(iw, H, fz - 0.3), ivory)
	# floors: tiles in the kitchen and the bathroom, rugs in the rooms
	b.box(true, "marble", Vector3(6.0, F + 0.005, 3.5), Vector3(7.6, 0.01, 6.6), K.lin("e6e2da"))
	b.box(true, "marble", Vector3(7.5, F + 0.005, -3.5), Vector3(4.6, 0.01, 6.6), K.lin("cfe3ea"))
	b.box(true, "paint", Vector3(-6.0, F + 0.01, 3.6), Vector3(4.4, 0.02, 3.0), K.lin("8c2f2b"))
	b.box(true, "paint", Vector3(-6.0, F + 0.015, 3.6), Vector3(3.8, 0.02, 2.4), K.lin("c9a46a"))
	b.box(true, "paint", Vector3(-5.0, F + 0.01, -3.6), Vector3(3.6, 0.02, 2.4), K.lin("5b6c8c"))
	# living room: a real sofa facing the TV on the left wall, an armchair and a pouf round a low table, a floor lamp
	_prop(b.root, "sofa_03", Vector3(-3.95, F, 3.6), -PI * 0.5)
	_coll(b, Vector3(-3.95, F + 0.4, 3.6), Vector3(0.9, 0.8, 2.6))
	_sit_prop(b.root, Vector3(-3.95, F, 3.6), -PI * 0.5, SOFA3_H, SOFA3_FWD, [-0.65, 0.0, 0.65])
	_prop(b.root, "modern_arm_chair_01", Vector3(-6.3, F, 1.05), 0.25)
	_coll(b, Vector3(-6.3, F + 0.4, 1.0), Vector3(0.8, 0.8, 0.8))
	_seat(b.root, Vector3(-6.27, F, 1.15), 0.25, 0.44)
	_prop(b.root, "ottoman_01", Vector3(-6.4, F, 6.1), 0.3, 0.85)
	_seat(b.root, Vector3(-6.4, F, 6.1), PI, 0.5)
	_prop(b.root, "modern_coffee_table_01", Vector3(-5.7, F, 3.6), 0.0, 1.15)
	_coll(b, Vector3(-5.7, F + 0.22, 3.6), Vector3(0.65, 0.45, 1.35))
	var lamp := b.st(true, "steel")
	K.disc(lamp, Vector3(-3.7, F + 0.02, 5.55), Vector3.UP, 0.2, 14, K.lin("2b2b2b"))
	K.tube(lamp, Vector3(-3.7, F, 5.55), Vector3(-3.7, F + 1.5, 5.55), 0.018, 0.018, 8, K.lin("b08a4a"))
	K.tube(b.st(true, "matte"), Vector3(-3.7, F + 1.42, 5.55), Vector3(-3.7, F + 1.78, 5.55), 0.26, 0.17, 18, K.lin("f1e4c8"), 0.0, false)
	K.disc(b.st(true, "glow"), Vector3(-3.7, F + 1.43, 5.55), Vector3.DOWN, 0.24, 18, K.lin("ffe9c4"))
	# a big plant in the corner by the window, another by the bookcase
	_prop(b.root, "potted_plant_04", Vector3(-hw + 0.55, F, 6.35), 0.4, 3.4)
	_prop(b.root, "potted_plant_04", Vector3(-2.2, F, 0.45), 1.3, 3.0)
	# a wide painting on the wall to the bedrooms, warm light under the ceiling
	b.box(true, "wood", Vector3(-6.4, 1.85, 0.1), Vector3(2.2, 1.1, 0.04), K.lin("2a1f17"))
	var art2 := b.st(true, "glow")
	K.box(art2, Vector3(-6.4, 1.85, 0.125), Vector3(2.05, 0.95, 0.01), K.lin("d9c3a0"))
	K.box(art2, Vector3(-6.9, 1.7, 0.13), Vector3(0.9, 0.5, 0.01), K.lin("2f6f73"))
	K.box(art2, Vector3(-5.9, 2.0, 0.13), Vector3(0.7, 0.45, 0.01), K.lin("c75c3a"))
	K.box(art2, Vector3(-6.3, 1.55, 0.135), Vector3(1.2, 0.08, 0.01), K.lin("e8b56a"))
	b.solid(true, "wood", Vector3(-hw + 0.45, F + 0.3, 3.6), Vector3(0.5, 0.6, 2.6), K.lin("2f2a26"))
	b.box(true, "matte", Vector3(-hw + 0.3, F + 1.45, 3.6), Vector3(0.08, 1.05, 1.85), K.lin("101214"))
	var tv := b.st(true, "glow")
	K.box(tv, Vector3(-hw + 0.35, F + 1.45, 3.6), Vector3(0.02, 0.95, 1.75), K.lin("1d3c5c"))
	K.box(tv, Vector3(-hw + 0.345, F + 1.6, 3.3), Vector3(0.02, 0.35, 0.7), K.lin("2f6aa0"))
	b.solid(true, "wood", Vector3(-hw + 0.35, F + 1.1, 0.9), Vector3(0.6, 2.2, 1.6), K.lin("6b4428"))
	for lv in 4:
		for k in 6:
			b.box(true, "paint", Vector3(-hw + 0.45, F + 0.35 + lv * 0.5, 0.35 + k * 0.22), Vector3(0.35, 0.36, 0.15),
				[K.lin("b23a3a"), K.lin("2f5d8a"), K.lin("e0c070"), K.lin("3b7a4f"), K.lin("efe6d6"), K.lin("6a3f7a")][(k + lv) % 6])
	# a deep teal wall behind the TV, curtains at the front windows, a picture over the bed
	b.box(true, "matte", Vector3(-hw + 0.21, H * 0.5, 3.6), Vector3(0.02, H - 0.1, 6.4), K.lin("2f6f73"))
	for sx in [-1.0, 1.0]:
		for e in [-1.0, 1.0]:
			b.box(true, "matte", Vector3(sx * 5.5 + e * 2.75, 1.75, fz - 0.3), Vector3(0.55, 2.9, 0.05), K.lin("d9c7a6"))
		b.box(true, "steel", Vector3(sx * 5.5, 3.15, fz - 0.3), Vector3(6.4, 0.04, 0.04), K.lin("8a8f94"))
	b.box(true, "wood", Vector3(-5.0, 2.15, -fz + 0.23), Vector3(1.6, 0.9, 0.04), K.lin("3a2a1c"))
	var art := b.st(true, "glow")
	K.box(art, Vector3(-5.0, 2.15, -fz + 0.26), Vector3(1.45, 0.75, 0.01), K.lin("e8b56a"))
	K.box(art, Vector3(-5.3, 2.05, -fz + 0.265), Vector3(0.6, 0.45, 0.01), K.lin("c4553a"))
	K.box(art, Vector3(-4.7, 2.25, -fz + 0.265), Vector3(0.45, 0.3, 0.01), K.lin("2d6e8e"))
	# kitchen: counters along the right wall with a hob and a sink, wall cupboards, a fridge, a table for four
	var cab := K.lin("e9e5dc")
	var top_c := K.lin("2b2d30")
	b.solid(true, "paint", Vector3(hw - 0.5, F + 0.45, 3.8), Vector3(0.65, 0.9, 5.0), cab)
	b.box(true, "marble", Vector3(hw - 0.5, F + 0.92, 3.8), Vector3(0.7, 0.04, 5.05), top_c)
	for k in 6:
		b.box(true, "steel", Vector3(hw - 0.82, F + 0.72, 1.6 + k * 0.85), Vector3(0.02, 0.03, 0.35), K.lin("b8bcc0"))
	for k in 4:
		b.box(true, "glow", Vector3(hw - 0.5 + (k % 2) * 0.25 - 0.12, F + 0.945, 2.3 + (k / 2) * 0.3), Vector3(0.16, 0.005, 0.16), K.lin("e8401c"))
	b.box(true, "steel", Vector3(hw - 0.5, F + 0.9, 5.0), Vector3(0.5, 0.06, 0.7), K.lin("c9cdd1"))
	b.box(true, "steel", Vector3(hw - 0.3, F + 1.2, 5.0), Vector3(0.04, 0.5, 0.04), K.lin("c9cdd1"))
	b.box(true, "paint", Vector3(hw - 0.35, F + 2.2, 3.8), Vector3(0.35, 0.75, 5.0), cab)
	b.box(true, "marble", Vector3(hw - 0.2, F + 1.25, 3.8), Vector3(0.02, 0.6, 5.0), K.lin("c7d9df"))
	b.solid(true, "steel", Vector3(hw - 0.5, F + 1.0, 0.65), Vector3(0.75, 2.0, 0.8), K.lin("d6d9dc"))
	var tc := Vector3(5.6, F, 4.2)
	b.solid(true, "wood", tc + Vector3(0, 0.75, 0), Vector3(1.7, 0.05, 1.0), K.lin("a8794d"))
	for lx in [-0.75, 0.75]:
		for lz in [-0.42, 0.42]:
			b.box(true, "wood", tc + Vector3(lx, 0.37, lz), Vector3(0.06, 0.74, 0.06), K.lin("4a2f1b"))
	for cx in [-0.42, 0.42]:
		for sz in [-1.0, 1.0]:
			_chair(b, tc + Vector3(cx, 0, sz * 0.78), 0.0 if sz < 0.0 else PI, K.lin("2f3a3a"), K.lin("c9b48f"))
	b.box(true, "matte", tc + Vector3(0, 0.79, 0), Vector3(0.9, 0.01, 0.35), K.lin("efe6d6"))
	b.box(true, "paint", tc + Vector3(-0.2, 0.83, 0), Vector3(0.22, 0.07, 0.22), K.lin("e0a040"))
	b.box(true, "paint", tc + Vector3(0.25, 0.85, 0.05), Vector3(0.12, 0.12, 0.12), K.lin("ffffff"))
	K.tube(b.st(true, "steel"), tc + Vector3(0, H - 0.75, 0), tc + Vector3(0, H, 0), 0.006, 0.006, 6, K.lin("1d1d1d"))
	K.tube(b.st(true, "paint"), tc + Vector3(0, H - 1.05, 0), tc + Vector3(0, H - 0.75, 0), 0.3, 0.06, 20, K.lin("1f4a45"), 0.0, false)
	K.disc(b.st(true, "glow"), tc + Vector3(0, H - 1.04, 0), Vector3.DOWN, 0.27, 20, K.lin("ffe2b0"))
	_prop(b.root, "wall_clock", Vector3(5.6, 2.3, 0.08), 0.0, 1.2)
	_prop(b.root, "potted_plant_04", Vector3(hw - 0.5, F + 0.94, 6.15), 0.0, 1.3)
	# a sage wall over the kitchen and oak fronts on the wall cupboards
	b.box(true, "matte", Vector3(hw - 0.21, H * 0.5, 3.5), Vector3(0.02, H - 0.1, 6.6), K.lin("a9b79a"))
	# bedroom: a double bed against the back wall, bedside tables with lamps, a wardrobe
	var bed := Vector3(-5.0, F, -5.6)
	b.solid(true, "wood", bed + Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 2.2), K.lin("5c3b22"))
	b.box(true, "matte", bed + Vector3(0, 0.55, 0.05), Vector3(1.8, 0.22, 2.1), K.lin("f4f1ea"))
	b.box(true, "matte", bed + Vector3(0, 0.68, 0.45), Vector3(1.85, 0.08, 1.35), K.lin("2f5d8a"))
	for sx in [-0.45, 0.45]:
		b.box(true, "matte", bed + Vector3(sx, 0.72, -0.8), Vector3(0.7, 0.14, 0.4), K.lin("ffffff"))
	b.box(true, "wood", bed + Vector3(0, 0.9, -1.12), Vector3(2.0, 1.0, 0.08), K.lin("6b4428"))
	for sx in [-1.0, 1.0]:
		var ns: Vector3 = bed + Vector3(sx * 1.3, 0, -0.85)
		b.solid(true, "wood", ns + Vector3(0, 0.27, 0), Vector3(0.5, 0.54, 0.45), K.lin("6b4428"))
		b.box(true, "glow", ns + Vector3(0, 0.75, 0), Vector3(0.24, 0.3, 0.24), K.lin("ffe3b0"))
	b.solid(true, "wood", Vector3(-hw + 0.45, F + 1.1, -3.2), Vector3(0.65, 2.2, 2.2), K.lin("e2d8c6"))
	b.box(true, "steel", Vector3(-hw + 0.79, F + 1.1, -3.25), Vector3(0.02, 0.5, 0.03), K.lin("9aa0a6"))
	b.box(true, "steel", Vector3(-hw + 0.79, F + 1.1, -3.15), Vector3(0.02, 0.5, 0.03), K.lin("9aa0a6"))
	# a window in the bedroom's back wall
	if not b.baked:
		b.box(false, "paint", Vector3(-8.3, 1.8, -fz - 0.19), Vector3(1.7, 1.5, 0.05), frame)
	b.box(true, "glow", Vector3(-8.3, 1.8, -fz + 0.21), Vector3(1.5, 1.3, 0.02), K.lin("cfe4f0"))
	for e2 in [-1.0, 1.0]:
		b.box(true, "matte", Vector3(-8.3 + e2 * 0.95, 1.75, -fz + 0.3), Vector3(0.4, 2.6, 0.05), K.lin("e7dcc8"))
	b.box(true, "matte", Vector3(-5.0, 1.45, -fz + 0.215), Vector3(3.4, 2.7, 0.02), K.lin("31493d"))
	for k in 6:
		b.box(true, "matte", Vector3(-6.4 + k * 0.56, 1.05, -fz + 0.24), Vector3(0.5, 1.2, 0.04), K.lin("3b5a4b"))
	b.solid(true, "wood", Vector3(-0.45, F + 0.42, -4.6), Vector3(0.5, 0.84, 1.5), K.lin("8a5a36"))
	for k in 3:
		b.box(true, "steel", Vector3(-0.71, F + 0.2 + k * 0.26, -4.6), Vector3(0.02, 0.02, 0.3), K.lin("d4b46a"))
	b.box(true, "glass", Vector3(-0.2, F + 1.45, -4.6), Vector3(0.02, 0.9, 0.7), K.lin("e8f0f4"))
	_prop(b.root, "potted_plant_04", Vector3(-0.45, F + 0.84, -5.15), 0.0, 1.4)
	_prop(b.root, "potted_plant_04", Vector3(-hw + 0.55, F, -6.3), 2.0, 3.0)
	# study: a desk with a lit screen, a chair, a shelf
	_prop(b.root, "metal_office_desk", Vector3(2.5, F, -fz + 0.72))
	_coll(b, Vector3(2.5, F + 0.4, -fz + 0.72), Vector3(2.0, 0.8, 0.9))
	_prop(b.root, "classic_laptop", Vector3(2.2, F + 0.79, -fz + 0.7), 0.15, 0.6)
	b.box(true, "matte", Vector3(3.05, F + 1.12, -fz + 0.45), Vector3(0.75, 0.45, 0.04), K.lin("15171a"))
	b.box(true, "glow", Vector3(3.05, F + 1.12, -fz + 0.475), Vector3(0.7, 0.4, 0.01), K.lin("3a7bd5"))
	b.box(true, "matte", Vector3(3.05, F + 0.84, -fz + 0.45), Vector3(0.06, 0.12, 0.06), K.lin("15171a"))
	_office_chair(b, Vector3(2.5, F, -fz + 1.55), PI)
	b.solid(true, "wood", Vector3(0.35, F + 0.9, -2.5), Vector3(0.45, 1.8, 1.6), K.lin("6b4428"))
	# bathroom: a bath, a basin under a mirror, a toilet
	var white := K.lin("f7f7f5")
	b.solid(true, "matte", Vector3(8.8, F + 0.3, -5.6), Vector3(1.6, 0.6, 2.4), white)
	b.box(true, "glass", Vector3(8.8, F + 0.55, -5.6), Vector3(1.3, 0.02, 2.1), K.lin("7fc4d8"))
	b.solid(true, "matte", Vector3(hw - 0.45, F + 0.45, -1.5), Vector3(0.6, 0.9, 1.0), K.lin("6b4428"))
	b.box(true, "matte", Vector3(hw - 0.45, F + 0.93, -1.5), Vector3(0.55, 0.08, 0.55), white)
	b.box(true, "glass", Vector3(hw - 0.2, F + 1.6, -1.5), Vector3(0.02, 0.8, 0.9), K.lin("e8f0f4"))
	b.solid(true, "matte", Vector3(6.0, F + 0.22, -fz + 0.6), Vector3(0.45, 0.44, 0.65), white)
	b.box(true, "matte", Vector3(6.0, F + 0.65, -fz + 0.32), Vector3(0.45, 0.5, 0.2), white)
	# dark oak skirting along the walls of the rooms
	var skirt := K.lin("4a3222")
	b.box(true, "wood", Vector3(0, F + 0.05, -fz + 0.22), Vector3(W - 0.5, 0.1, 0.03), skirt)
	for sx in [-1.0, 1.0]:
		b.box(true, "wood", Vector3(sx * (hw - 0.22), F + 0.05, 0), Vector3(0.03, 0.1, D - 0.5), skirt)
	for k in range(0, xs.size(), 2):
		var xa2: float = xs[k]
		var xb2: float = xs[k + 1]
		for sz2 in [-1.0, 1.0]:
			b.box(true, "wood", Vector3((xa2 + xb2) * 0.5, F + 0.05, sz2 * (iw * 0.5 + 0.015)), Vector3(xb2 - xa2, 0.1, 0.03), skirt)
	# --- the garage beside the flat: the owner's car waits here, the overhead door opens as they come near
	var conc := K.lin("8e8c86")
	var gx := 12.45
	b.solid(false, "matte", Vector3(gx, 0.03, 3.0), Vector3(4.6, 0.06, 8.3), K.lin("9a9890"))
	# the drive: from the garage floor down (or up) to the pavement in front, wherever the street lies on its hill
	var pave: Vector3 = b.root.transform * Vector3(gx, 0, 10.6)
	var pave_y := City.walk_y(pave.x, pave.z) - b.root.position.y
	var ra := Vector3(gx, 0.06, 7.1)
	var rc := Vector3(gx, pave_y + 0.02, 10.6)
	var rbs := Basis.looking_at(-(rc - ra).normalized(), Vector3.UP)
	var rmid := (ra + rc) * 0.5 - rbs.y * 0.15
	K.box(b.st(false, "matte"), Vector3.ZERO, Vector3(4.4, 0.3, ra.distance_to(rc)), K.lin("a3a19a"), 0.0, Transform3D(rbs, rmid))
	_coll(b, rmid, Vector3(4.4, 0.3, ra.distance_to(rc)), rbs)
	b.solid(false, "matte", Vector3(14.8, 1.5, 3.0), Vector3(0.3, 3.0, 8.6), wall)
	b.solid(false, "matte", Vector3(gx, 1.5, -1.15), Vector3(4.9, 3.0, 0.3), wall)
	b.solid(false, "matte", Vector3(gx, 3.05, 3.0), Vector3(4.9, 0.2, 8.6), K.lin("8c8a86"))
	b.solid(false, "matte", Vector3(gx, 2.78, 7.0), Vector3(4.9, 0.44, 0.3), wall)
	b.solid(false, "matte", Vector3(14.75, 1.28, 7.0), Vector3(0.4, 2.56, 0.3), wall)
	# the plinth only on the pier beside the opening: the drive in stays clear
	b.box(false, "matte", Vector3(14.75, 0.3, 7.02), Vector3(0.44, 0.6, 0.34), base)
	b.box(false, "paint", Vector3(gx, 2.55, 7.17), Vector3(4.2, 0.06, 0.06), frame)
	b.box(false, "paint", Vector3(gx, 3.0, 7.2), Vector3(4.9, 0.08, 0.1), trim)
	b.box(false, "paint", Vector3(gx, 2.84, 7.16), Vector3(1.6, 0.36, 0.03), K.lin("23272c"))
	_label(b.root, "GARAJ", Vector3(gx, 2.84, 7.19), 26, Color(0.98, 0.9, 0.7))
	# inside: grey walls, a workbench and a pegboard of tools, a steel shelf, tyres, a barrel, an oil stain, a strip light
	b.box(true, "matte", Vector3(14.63, 1.5, 3.0), Vector3(0.02, 2.9, 8.0), K.lin("b9bcbd"))
	b.box(true, "matte", Vector3(gx, 1.5, -0.98), Vector3(4.4, 2.9, 0.02), K.lin("b9bcbd"))
	b.box(true, "matte", Vector3(10.2, 1.5, 3.0), Vector3(0.02, 2.9, 8.0), K.lin("b9bcbd"))
	b.box(true, "matte", Vector3(gx, 2.94, 3.0), Vector3(4.4, 0.02, 8.0), K.lin("d6d6d2"))
	b.box(true, "paint", Vector3(gx, 0.4, -0.97), Vector3(4.4, 0.8, 0.02), K.lin("f0c419"))
	b.solid(true, "wood", Vector3(11.5, 0.5, -0.65), Vector3(1.9, 0.08, 0.6), K.lin("8a6a48"))
	for lx in [10.65, 12.35]:
		b.box(true, "steel", Vector3(lx, 0.25, -0.65), Vector3(0.06, 0.46, 0.55), K.lin("44494f"))
	b.box(true, "wood", Vector3(11.5, 1.5, -0.95), Vector3(1.9, 1.0, 0.03), K.lin("c9a77a"))
	var tools := b.st(true, "steel")
	for k in 7:
		K.box(tools, Vector3(10.75 + k * 0.25, 1.55 + (k % 2) * 0.12, -0.92), Vector3(0.05, 0.38 - (k % 3) * 0.08, 0.03), [K.lin("c0262b"), K.lin("2f5d8a"), K.lin("9aa0a6")][k % 3])
	K.box(tools, Vector3(11.5, 0.6, -0.7), Vector3(0.45, 0.18, 0.25), K.lin("c0262b"))
	b.solid(true, "steel", Vector3(14.38, 1.0, 4.6), Vector3(0.45, 2.0, 1.6), K.lin("5b6066"))
	for lv in 4:
		b.box(true, "steel", Vector3(14.33, 0.15 + lv * 0.55, 4.6), Vector3(0.5, 0.03, 1.62), K.lin("8a9096"))
	_prop(b.root, "cardboard_box_01", Vector3(14.33, 0.72, 4.2), 0.3)
	_prop(b.root, "cardboard_box_01", Vector3(14.33, 1.27, 4.9), 1.6)
	_prop(b.root, "wooden_crate_01", Vector3(14.33, 0.17, 4.6), PI * 0.5)
	_prop(b.root, "barrel_03", Vector3(14.15, 0.06, 0.0), 0.0, 0.95)
	for k in 2:
		var ty := _prop(b.root, "old_tyre", Vector3(13.7 + k * 0.05, 0.14 + k * 0.17, -0.55), 0.0)
		if ty:
			ty.rotation = Vector3(PI * 0.5, k * 0.6, 0)
	var oil := b.st(true, "matte")
	K.disc(oil, Vector3(gx + 0.1, 0.065, 3.6), Vector3.UP, 0.55, 16, K.lin("4a4a46"))
	K.disc(oil, Vector3(gx - 0.3, 0.066, 2.9), Vector3.UP, 0.3, 12, K.lin("3e3e3b"))
	for gz in [1.0, 4.6]:
		b.box(true, "glow", Vector3(gx, 2.92, gz), Vector3(0.18, 0.03, 1.6), K.lin("f4f8ff"))
	# ceiling lamps in each room
	for lp in [Vector3(-6.0, 0, 3.5), Vector3(6.0, 0, 2.0), Vector3(-5.0, 0, -3.5), Vector3(2.5, 0, -3.5), Vector3(7.5, 0, -3.5)]:
		b.box(true, "glow", lp + Vector3(0, H - 0.04, 0), Vector3(0.6, 0.03, 0.6), K.lin("fff6e6"))
	_finish(b, {"marble": _marble, "wood": _wood})
	_light(b.root, Vector3(-4.0, H - 0.4, 3.0), 11.0, 0.85)
	_light(b.root, Vector3(-2.0, H - 0.4, -3.5), 11.0, 0.75)
	_light(b.root, Vector3(12.45, 2.6, 2.8), 7.5, 0.7)
	# the front door: wood on a hinge at its left edge, opens inwards for its owner
	var door := AnimatableBody3D.new()
	door.sync_to_physics = false
	door.position = Vector3(-0.7, F, fz)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.4, 2.4, 0.08)
	cs.shape = sh
	cs.position = Vector3(0.7, 1.2, 0)
	door.add_child(cs)
	var dp := {}
	var dw := StreetKit._st(dp, "paint")
	K.box(dw, Vector3(0.7, 1.2, 0), Vector3(1.38, 2.38, 0.07), K.lin("5a3620"))
	for k in 3:
		K.box(dw, Vector3(0.7, 0.45 + k * 0.75, 0.04), Vector3(1.0, 0.55, 0.02), K.lin("6e4429"))
	K.box(StreetKit._st(dp, "steel"), Vector3(1.25, 1.05, 0.08), Vector3(0.14, 0.04, 0.06), K.lin("d4b46a"))
	K.box(StreetKit._st(dp, "steel"), Vector3(1.25, 1.05, -0.08), Vector3(0.14, 0.04, 0.06), K.lin("d4b46a"))
	door.add_child(_kit_mesh(dp))
	b.root.add_child(door)
	# the garage's overhead door: hinged at the top of the opening, it swings up and in under the ceiling
	var gdoor := AnimatableBody3D.new()
	gdoor.sync_to_physics = false
	gdoor.position = Vector3(12.45, 2.52, 6.95)
	var gcs := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = Vector3(4.15, 2.45, 0.08)
	gcs.shape = gsh
	gcs.position = Vector3(0, -1.24, 0)
	gdoor.add_child(gcs)
	var gp := {}
	var gw := StreetKit._st(gp, "paint")
	K.box(gw, Vector3(0, -1.24, 0), Vector3(4.12, 2.44, 0.05), K.lin("e9e6df"))
	for k in 9:
		K.box(gw, Vector3(0, -0.15 - k * 0.27, 0.03), Vector3(4.12, 0.03, 0.02), K.lin("c7c3ba"))
	for k in 4:
		K.box(StreetKit._st(gp, "glass"), Vector3(-1.5 + k * 1.0, -0.42, 0.03), Vector3(0.7, 0.22, 0.02), K.lin("6f8794"))
	K.box(StreetKit._st(gp, "steel"), Vector3(0, -2.25, 0.05), Vector3(0.5, 0.05, 0.05), K.lin("9aa0a6"))
	gdoor.add_child(_kit_mesh(gp))
	b.root.add_child(gdoor)
	var bed_seat := {"root": b.root, "hip": bed + Vector3(1.25, 0, 0.35), "yaw": PI * 0.5, "h": 0.6}
	_bare = false
	_home = {"kind": "home", "root": b.root, "doors": [], "half": Vector3(hw, H, fz), "staff": [], "people": [],
		"robbed": 999999.0, "fear": 0.0, "door": door, "door_t": 0.0, "sale": sale, "gdoor": gdoor, "gdoor_t": 0.0,
		"car_at": Vector3(12.45, 0.06, 2.6), "bed_seat": bed_seat,
		"buy_at": Vector3(0, F, fz + 1.3), "bed_at": bed + Vector3(1.3, 0, 1.6)}
	places.append(_home)
	set_home_owned(home_owned)


## where the owner's car stands in the garage, nose to the door
func garage_xf() -> Transform3D:
	if _home.is_empty():
		return Transform3D()
	var root: Node3D = _home.root
	return root.global_transform * Transform3D(Basis(), _home.car_at + Vector3(0, 0.12, 0))


## the first moment of a game in the player's own flat: sitting on the edge of the bed, getting up by themselves
func wake_at_home() -> void:
	if _home.is_empty() or not home_owned:
		return
	sit_on(_home.bed_seat, true, 1.8)


func set_home_owned(v: bool) -> void:
	home_owned = v
	if not _home.is_empty():
		(_home.sale as Node3D).visible = not v


## what E would do at the flat: "" if nothing
func home_prompt(p: Vector3) -> String:
	if _home.is_empty() or main.car != null or not sitting.is_empty():
		return ""
	var root: Node3D = _home.root
	if not home_owned and root.to_global(_home.buy_at).distance_to(p) < 2.2:
		return "E — kvartirani sotib olish: $%d" % HOME_PRICE
	if home_owned and inside(_home, p) and root.to_global(_home.bed_at).distance_to(p) < 2.0:
		return "E — uxlash: ertalabgacha, o'yin saqlanadi"
	return ""


## E at the flat's front door (buy it) or by its bed (sleep till morning)
func try_home(p: Vector3) -> bool:
	var what := home_prompt(p)
	if what == "":
		return false
	if not home_owned:
		if main.money < HOME_PRICE:
			main.show_msg("Kvartira $%d turadi, sizda $%d bor" % [HOME_PRICE, main.money], 3.5)
			return true
		main.money -= HOME_PRICE
		set_home_owned(true)
		main.home_changed()
		main.show_msg("Tabriklaymiz! Endi bu kvartira sizniki. Ichkariga kiring, yotoqxonada uxlab o'yinni saqlang", 6.0)
		_eat_note_t = 7.0
		return true
	if main.police.stars > 0:
		main.show_msg("Politsiya izlayotganda uxlab bo'lmaydi", 3.0)
		return true
	main.sleep_at_home()
	_eat_note_t = 6.0
	return true


func _home_tick(dt: float, hero_pos: Vector3) -> void:
	if _home.is_empty():
		return
	var root: Node3D = _home.root
	var door: AnimatableBody3D = _home.door
	var near := home_owned and root.to_global(Vector3(0, 0, _home.half.z)).distance_to(hero_pos) < 3.2
	_home.door_t = move_toward(float(_home.door_t), 1.0 if near else 0.0, dt * 1.6)
	door.rotation.y = deg_to_rad(100.0) * ease(float(_home.door_t), -1.8)
	# the garage door: up for the owner on foot nearby, or for any car of theirs coming in or going out
	var gmid := root.to_global(Vector3(12.45, 1.0, 5.0))
	var gnear := home_owned and gmid.distance_to(hero_pos) < (18.0 if main.car != null else 5.0)
	var gd: AnimatableBody3D = _home.gdoor
	var was: float = _home.gdoor_t
	_home.gdoor_t = move_toward(was, 1.0 if gnear else 0.0, dt * (1.0 if main.car != null else 0.7))
	gd.rotation.x = PI * 0.5 * _smooth01(float(_home.gdoor_t))
	if (was <= 0.0 and float(_home.gdoor_t) > 0.0) or (was >= 1.0 and float(_home.gdoor_t) < 1.0):
		main._play("door_open" if gnear else "door_shut", gmid)


# ---------------------------------------------------------------- sitting
## somewhere to sit: the floor point under the hips (local to root), the way the sitter faces (local yaw, the model
## faces +Z), the height of the seat over that floor
var seats: Array = []
var sitting := {}            ## seat, t (time since sitting down), phase "in" / "on" / "out", from, to, auto (stand at)
const SIT_REACH := 1.15
## the big sofa (sofa_03, 0.93 m deep): its cushions' top, and the sitter's spot from its middle so the knees come just
## past the front edge (further back and the shins go through the sofa's front)
const SOFA3_H := 0.5
const SOFA3_FWD := 0.19


## out: where to stand up to, from the hips along the way the sitter faces (negative: back behind a chair at a table)
func _seat(root: Node3D, hip: Vector3, yaw: float, h: float, out := 0.65) -> void:
	seats.append({"root": root, "hip": hip, "yaw": yaw, "h": h, "out": out})


## the places to sit on a seat model: a step forward from its middle (fwd), and across its width
func _sit_prop(root: Node3D, pos: Vector3, yaw: float, h: float, fwd: float, across: Array) -> void:
	var bs := Basis(Vector3.UP, yaw)
	for a in across:
		_seat(root, pos + bs * Vector3(a, 0, fwd), yaw, h)


## a dining chair (seat 0.47 m), facing along local yaw, with its seat registered
func _chair(b: Build, at: Vector3, yaw: float, frame_c: Color, pad: Color) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var f := bs * Vector3(0, 0, 1)
	var r := bs * Vector3(1, 0, 0)
	var xf := Transform3D(bs, at)
	var st := b.st(true, "wood")
	for lx in [-0.19, 0.19]:
		for lz in [-0.19, 0.19]:
			K.box(st, Vector3(lx, 0.22, lz), Vector3(0.035, 0.44, 0.035), frame_c, 0.0, xf)
	K.box(st, Vector3(0, 0.45, 0), Vector3(0.44, 0.03, 0.44), frame_c, 0.0, xf)
	for lx in [-0.19, 0.19]:
		K.box(st, Vector3(lx, 0.72, -0.2), Vector3(0.035, 0.55, 0.035), frame_c, 0.0, xf)
	K.box(st, Vector3(0, 0.86, -0.2), Vector3(0.42, 0.2, 0.03), frame_c, 0.0, xf)
	K.box(b.st(true, "matte"), Vector3(0, 0.485, 0.01), Vector3(0.4, 0.05, 0.4), pad, 0.0, xf)
	_seat(b.root, at - f * 0.03 + r * 0.0, yaw, 0.48, -0.6)


## an office chair: a star base on wheels, a gas column, a padded seat and back
func _office_chair(b: Build, at: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var xf := Transform3D(bs, at)
	var st := b.st(true, "steel")
	for k in 5:
		var a := k * TAU / 5.0
		var d := Vector3(sin(a), 0, cos(a)) * 0.3
		K.tube(st, xf * Vector3(0, 0.08, 0), xf * (d + Vector3(0, 0.06, 0)), 0.02, 0.018, 6, K.lin("2b2d30"))
		K.disc(st, xf * (d + Vector3(0, 0.03, 0)), Vector3.UP, 0.03, 8, K.lin("111111"))
	K.tube(st, xf * Vector3(0, 0.08, 0), xf * Vector3(0, 0.42, 0), 0.025, 0.025, 8, K.lin("9aa0a6"))
	var pad := b.st(true, "matte")
	K.box(pad, Vector3(0, 0.46, 0), Vector3(0.5, 0.08, 0.48), K.lin("26292e"), 0.0, xf)
	K.box(pad, Vector3(0, 0.82, -0.25), Vector3(0.46, 0.6, 0.07), K.lin("26292e"), 0.0, xf)
	K.box(st, Vector3(0, 0.55, -0.22), Vector3(0.04, 0.2, 0.04), K.lin("2b2d30"), 0.0, xf)
	_seat(b.root, at, yaw, 0.5, -0.6)


## the seat the player could sit on from here, or {}
func seat_near(p: Vector3) -> Dictionary:
	if main.car != null or not sitting.is_empty() or main.police.stars > 0:
		return {}
	var best := {}
	var bd := SIT_REACH
	for st in seats:
		var root: Node3D = st.root
		if not root.is_inside_tree():
			continue
		var hip := root.to_global(st.hip)
		if absf(hip.y - p.y) > 0.9:
			continue
		var f := root.global_basis * Vector3(sin(st.yaw), 0, cos(st.yaw))
		# from the seat itself or from a step in front of it
		var d := minf(Vector2(hip.x - p.x, hip.z - p.z).length(), Vector2(hip.x + f.x * 0.35 - p.x, hip.z + f.z * 0.35 - p.z).length())
		if d < bd:
			bd = d
			best = st
	return best


func sit_prompt(p: Vector3) -> String:
	if not sitting.is_empty():
		return "E — turish"
	return "E — o'tirish" if not seat_near(p).is_empty() else ""


## E: sit down on the nearest seat, or get up again
func try_sit(p: Vector3) -> bool:
	if not sitting.is_empty():
		stand_up()
		return true
	var st := seat_near(p)
	if st.is_empty():
		return false
	sit_on(st, false, -1.0)
	return true


func sit_on(st: Dictionary, instant: bool, auto_stand: float) -> void:
	var hero: Hero = main.hero
	var root: Node3D = st.root
	var hip := root.to_global(st.hip)
	var f := root.global_basis * Vector3(sin(st.yaw), 0, cos(st.yaw))
	hero.hold = true
	hero.velocity = Vector3.ZERO
	hero.yaw = atan2(f.x, f.z)
	sitting = {"seat": st, "t": 0.0, "phase": "on" if instant else "in", "from": hero.global_position,
		"to": hip, "auto": auto_stand, "f": f}
	if instant:
		hero.global_position = hip
		hero.reset_physics_interpolation()
	main.police.hero_sit = {"h": float(st.h), "instant": instant}
	if not instant:
		main.show_msg("E — turish", 2.5)
		_eat_note_t = 3.0


func stand_up() -> void:
	if sitting.is_empty() or sitting.phase == "out":
		return
	var f: Vector3 = sitting.f
	var hip: Vector3 = sitting.to
	sitting.phase = "out"
	sitting.t = 0.0
	sitting.from = main.hero.global_position
	# a step out in front of the seat, onto the floor the seat stands on
	sitting.to = hip + f * float((sitting.seat as Dictionary).get("out", 0.65))
	var rb: RbSit = main.police.rb_sit(main.hero.skel)
	if rb:
		sitting.from = hip
		sitting.cap = RbSit.out_time()
		sitting.end_off = rb.end_off()
	elif Acts.sit_ready() and OS.get_environment("MOVE_OLD") != "1":
		sitting.from = hip
		sitting.cap = Acts.sit_out_time(Police.SIT_RATE)
	main.police.hero_sit = {}


func _sit_tick(dt: float) -> void:
	if sitting.is_empty():
		return
	var hero: Hero = main.hero
	sitting.t += dt
	var t: float = sitting.t
	match sitting.phase:
		"in":
			var k := _smooth01(clampf(t / 0.45, 0.0, 1.0))
			hero.global_position = (sitting.from as Vector3).lerp(sitting.to, k)
			if t >= 0.45:
				sitting.phase = "on"
				sitting.t = 0.0
		"on":
			hero.global_position = sitting.to
			var auto: float = sitting.auto
			var move := Input.get_vector("move_left", "move_right", "move_fwd", "move_back")
			if (auto > 0.0 and t > auto) or (t > 0.6 and move.length() > 0.3) or main.police.stars > 0 \
					or main.car != null or main.arrested:
				stand_up()
		"out":
			if sitting.has("cap"):
				# the captured get-up plays on the seat's spot; then the hero stands where its feet are
				hero.global_position = sitting.from
				if t >= float(sitting.cap):
					var eo: Vector3 = sitting.get("end_off", Acts.sit_end_off() if Acts.sit_ready() else Vector3.ZERO)
					var stood := (sitting.from as Vector3) + Basis(Vector3.UP, hero.yaw) * eo
					hero.global_position = stood
					hero.reset_physics_interpolation()
					# a seat at a table: one more short step back from it before walking off
					var clear := (sitting.to as Vector3) - stood
					clear.y = 0.0
					if clear.dot(sitting.f) > 0.1:
						sitting.erase("cap")
						sitting.from = stood
						sitting.t = 0.25
						return
					hero.hold = false
					hero.velocity = Vector3.ZERO
					sitting = {}
				return
			var k := _smooth01(clampf((t - 0.25) / 0.45, 0.0, 1.0))
			hero.global_position = (sitting.from as Vector3).lerp(sitting.to, k)
			if t >= 0.72:
				hero.hold = false
				hero.velocity = Vector3.ZERO
				sitting = {}


## v117, a PC without a graphics card: the insides sleep until the camera is near (scripts/sleeper.gd)
var _rooms: Array = []
var _rooms_t := 0.0
var _frame := 0


func settle() -> void:
	for place in places:
		place.room = Sleeper.Rooms.new(place)
		_rooms.append(place.room)


## where people stand, for the soft shade under them in the rooms from Blender
func _shade(hero_pos: Vector3) -> void:
	if BakedRoom.all.is_empty():
		return
	var at := [hero_pos]
	for place in places:
		if (place.root as Node3D).global_position.distance_squared_to(hero_pos) > 1600.0:
			continue
		for n in place.staff + place.people:
			if is_instance_valid(n) and (n as Node3D).is_inside_tree():
				at.append((n as Node3D).global_position)
	at.sort_custom(func(a, b): return a.distance_squared_to(hero_pos) < b.distance_squared_to(hero_pos))
	BakedRoom.people(at.slice(0, 6))


func inside_any(p: Vector3) -> bool:
	for place in places:
		if inside(place, p):
			return true
	return false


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
		var lo := 0.6
		var hi := h.y - 0.45
		if place.has("levels"):
			# a building of several floors: the camera stays on the floor the player is on
			var pl := root.to_local(pivot)
			var lv: Array = place.levels
			var k := _level_in(lv, pl.y)
			lo = float(lv[k]) + 0.6
			hi = (float(lv[k + 1]) if k + 1 < lv.size() else float(place.top)) - 0.75
		l.y = clampf(l.y, lo, hi)
		return root.to_global(l)
	return want


## hero_pos: where the player is; aim_from/aim_dir: the crosshair ray while a gun is raised (aim_dir zero if not)
func tick(dt: float, hero_pos: Vector3, aim_from: Vector3, aim_dir: Vector3) -> void:
	_shade(hero_pos)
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
		var lh := lift_hint(hero_pos)
		if lh != "":
			main.show_msg(lh, 2.0)
			_eat_note_t = 2.0
		var vt := vault_prompt(hero_pos)
		if vt != "":
			main.show_msg(vt, 3.0)
			_eat_note_t = 3.5
		var hm := home_prompt(hero_pos)
		if hm != "":
			main.show_msg(hm, 3.0)
			_eat_note_t = 3.5
		elif sitting.is_empty() and lh == "" and vt == "" and not seat_near(hero_pos).is_empty():
			main.show_msg("E — o'tirish", 2.0)
			_eat_note_t = 3.0
		_eat_note_t = maxf(_eat_note_t, 0.15)       # v117: looked for a few times a second, not every frame
	_bag_tick()
	_home_tick(dt, hero_pos)
	_sit_tick(dt)
	_rooms_t -= dt
	_frame += 1
	if _rooms_t <= 0.0 and main.cam:
		_rooms_t = 0.12
		for r in _rooms:
			r.tick(main.cam.global_position)
	for place in places:
		var root: Node3D = place.root
		var d := root.global_position.distance_to(hero_pos)
		# v117: nobody is near: its doors stay shut, its people stand still (a robbery under way goes on)
		if d > 75.0:
			if place.has("heist"):
				_heist_tick(place, dt, d, hero_pos)
			continue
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
		if place.has("heist"):
			_heist_tick(place, dt, d, hero_pos)
		if place.kind == "podyezd":
			Podyezd.tick(self, place, dt, hero_pos, d)
		if d > 60.0:
			continue
		if place.has("lift"):
			_lift_tick(place, dt, hero_pos)
		# v117: while the room sleeps its people move every fourth frame, and not at all once they are too far to be seen
		var room: Sleeper.Rooms = place.get("room")
		var every := 1 if room == null or room.awake else (4 if d < 45.0 else 0)
		place.lag = float(place.get("lag", 0.0)) + dt
		if every > 0 and _frame % every == 0:
			for n in place.staff + place.people:
				(n as Npc).tick(place.lag)
			for lk in place.get("looks", []):
				(lk[0] as Npc).tick(place.lag)
			place.lag = 0.0
		elif every == 0:
			place.lag = 0.0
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
					var amount := randi_range(3000, 5000) if place.kind == "bank" else randi_range(600, 1500)
					if place.has("heist") and int(place.heist.state) == 0:
						place.heist.state = 1
						place.heist.alarm_t = 150.0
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
