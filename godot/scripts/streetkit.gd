class_name StreetKit
extends RefCounted
## Procedural street furniture: modern mast-arm traffic signals, LED street lights, bus shelters with lit adverts.
## Every mesh is made of a few surfaces that share a handful of materials (painted metal, bare steel, glass...),
## so a whole city of them is a few MultiMesh draws.

const K := preload("res://scripts/meshkit.gd")

static var _mats := {}


static func mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = false
	match name:
		"paint":        # powder-coated metal
			m.roughness = 0.42
			m.metallic = 0.35
		"steel":        # brushed stainless
			m.roughness = 0.26
			m.metallic = 0.92
		"matte":        # concrete, rubber, plastic
			m.roughness = 0.88
		"glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.04
			m.metallic = 0.7
			m.albedo_color = Color(1, 1, 1, 0.22)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"glow":         # always-lit LEDs and sign faces
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[name] = m
	return m


## turn {material name: SurfaceTool} into one ArrayMesh, surfaces in a stable order
static func finish(parts: Dictionary, extra := {}) -> ArrayMesh:
	var am := ArrayMesh.new()
	for name in parts:
		var st: SurfaceTool = parts[name]
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, extra.get(name, mat(name)))
	return am


static func _st(parts: Dictionary, name: String) -> SurfaceTool:
	if not parts.has(name):
		parts[name] = K.begin()
	return parts[name]


# ---------------------------------------------------------------- traffic signal
## Local frame: pole base at the origin, +Z faces the cars it controls, the mast arm reaches along -X over the road.
const ARM := 7.6
const HEADS := [3.2, 6.4]          ## distance of the hanging heads along the arm
const HEAD_Y := 5.9                ## centre of the hanging heads
const LAMP_STEP := 0.3
const PED_Y := 2.75


## local positions of the lamps (top to bottom: red, amber, green) of every head
static func signal_lamps() -> Array:
	var out := [[], [], []]
	for a in HEADS:
		for li in 3:
			(out[li] as Array).append(Vector3(-a, HEAD_Y + LAMP_STEP - li * LAMP_STEP, 0.14))
	# the head on the pole itself, at eye level for the first car
	for li in 3:
		(out[li] as Array).append(Vector3(0.32, 3.4 + LAMP_STEP - li * LAMP_STEP, 0.14))
	return out


## the walk / don't walk lights: [hand, man], facing -X (across the road the arm spans)
static func signal_ped_lamps() -> Array:
	return [Vector3(-0.29, PED_Y + 0.15, 0.0), Vector3(-0.29, PED_Y - 0.15, 0.0)]


static func signal_mesh() -> ArrayMesh:
	var parts := {}
	var paint := _st(parts, "paint")
	var matte := _st(parts, "matte")
	var steel := _st(parts, "steel")
	var glow := _st(parts, "glow")
	var grey := K.lin("3b4046")
	var black := K.lin("16181b")
	# concrete footing and base collar
	K.box(matte, Vector3(0, 0.08, 0), Vector3(0.7, 0.16, 0.7), K.lin("8a8a86"))
	K.tube(paint, Vector3(0, 0.16, 0), Vector3(0, 0.55, 0), 0.2, 0.17, 10, grey, 0.0)
	# tapered pole and its cap
	K.tube(paint, Vector3(0, 0.55, 0), Vector3(0, 7.2, 0), 0.15, 0.11, 10, grey, 0.0)
	K.disc(paint, Vector3(0, 7.2, 0), Vector3.UP, 0.11, 10, grey)
	# mast arm, slightly rising, with a tie rod above it
	var arm_a := Vector3(0, 6.75, 0)
	var arm_b := Vector3(-ARM, 7.05, 0)
	K.tube(paint, arm_a, arm_b, 0.1, 0.06, 8, grey, 0.0)
	K.tube(steel, Vector3(0, 7.15, 0), Vector3(-ARM * 0.55, 6.98, 0), 0.025, 0.025, 6, K.lin("9aa0a6"), 0.25, false)
	# green street-name sign on the arm
	K.box(paint, Vector3(-1.5, 6.55, 0.02), Vector3(1.9, 0.38, 0.04), K.lin("0e6b3a"))
	K.box(glow, Vector3(-1.5, 6.55, 0.045), Vector3(1.75, 0.04, 0.01), K.lin("d8e8dc"))
	K.box(glow, Vector3(-1.5, 6.55, -0.005), Vector3(1.75, 0.04, 0.01), K.lin("d8e8dc"))
	for a in HEADS:
		_signal_head(paint, black, Vector3(-a, HEAD_Y, 0))
		# hanger bracket from the arm
		var arm_y: float = lerpf(arm_a.y, arm_b.y, a / ARM)
		K.box(paint, Vector3(-a, (HEAD_Y + 0.55 + arm_y) * 0.5, 0), Vector3(0.06, arm_y - HEAD_Y - 0.55, 0.06), grey)
	_signal_head(paint, black, Vector3(0.32, 3.4, 0))
	K.box(paint, Vector3(0.17, 3.4, 0), Vector3(0.12, 0.12, 0.08), grey)
	# pedestrian head facing -X with its hood
	K.box(paint, Vector3(-0.2, PED_Y, 0), Vector3(0.16, 0.62, 0.36), black)
	K.box(paint, Vector3(-0.31, PED_Y + 0.33, 0), Vector3(0.12, 0.03, 0.38), black)
	# push button box for walkers
	K.box(paint, Vector3(-0.12, 1.1, 0.15), Vector3(0.1, 0.18, 0.12), K.lin("d6b21f"))
	K.box(steel, Vector3(-0.17, 1.12, 0.15), Vector3(0.02, 0.06, 0.06), K.lin("c8ccd0"))
	return finish(parts)


## a three-lamp LED head with its yellow-edged backplate and visors, centred at c, lamps facing +Z
static func _signal_head(paint: SurfaceTool, black: Color, c: Vector3) -> void:
	K.box(paint, c, Vector3(0.36, 0.98, 0.24), black)
	# backplate with a retro-reflective yellow border
	K.box(paint, c + Vector3(0, 0, -0.13), Vector3(0.62, 1.22, 0.02), K.lin("e8c020"))
	K.box(paint, c + Vector3(0, 0, -0.115), Vector3(0.54, 1.14, 0.02), black)
	for li in 3:
		var lc := c + Vector3(0, LAMP_STEP - li * LAMP_STEP, 0.12)
		# a visor: an open half tube over the top of each lamp
		var segs := 4
		for s in segs:
			var t0 := PI * s / segs
			var t1 := PI * (s + 1) / segs
			var r := 0.135
			var p0 := lc + Vector3(cos(t0) * r, sin(t0) * r, 0)
			var p1 := lc + Vector3(cos(t1) * r, sin(t1) * r, 0)
			var n := Vector3(cos((t0 + t1) * 0.5), sin((t0 + t1) * 0.5), 0)
			K.quad(paint, p0, p1, p1 + Vector3(0, 0, 0.2), p0 + Vector3(0, 0, 0.2), n, black)
			K.quad(paint, p0, p0 + Vector3(0, 0, 0.2), p1 + Vector3(0, 0, 0.2), p1, -n, black)


## one round LED lens facing +Z
static func lens_mesh(r := 0.105) -> ArrayMesh:
	var st := K.begin()
	K.disc(st, Vector3.ZERO, Vector3.BACK, r, 14, Color.WHITE)
	var am := ArrayMesh.new()
	st.commit(am)
	return am


## a small square lamp facing -X (walk signals)
static func ped_lens_mesh() -> ArrayMesh:
	var st := K.begin()
	K.quad(st, Vector3(0, -0.12, -0.13), Vector3(0, 0.12, -0.13), Vector3(0, 0.12, 0.13), Vector3(0, -0.12, 0.13), Vector3.LEFT, Color.WHITE)
	var am := ArrayMesh.new()
	st.commit(am)
	return am


# ---------------------------------------------------------------- street light
## Local frame: base at the origin, the arm and LED head reach along +Z over the road.
static func street_light_mesh(lamp_mat: Material) -> ArrayMesh:
	var parts := {}
	var paint := _st(parts, "paint")
	var matte := _st(parts, "matte")
	var lamp := _st(parts, "lamp")
	var col := K.lin("2c3136")
	K.box(matte, Vector3(0, 0.06, 0), Vector3(0.5, 0.12, 0.5), K.lin("7d7d79"))
	# a square base cabinet, then a slim conical pole
	K.box(paint, Vector3(0, 0.5, 0), Vector3(0.26, 0.8, 0.26), col)
	K.box(paint, Vector3(0, 0.92, 0), Vector3(0.3, 0.04, 0.3), col)
	K.tube(paint, Vector3(0, 0.9, 0), Vector3(0, 8.2, 0), 0.1, 0.06, 8, col, 0.0)
	# the arm curves up and out
	var pts := [Vector3(0, 8.0, 0), Vector3(0, 8.45, 0.35), Vector3(0, 8.65, 1.0), Vector3(0, 8.7, 2.1)]
	for i in pts.size() - 1:
		K.tube(paint, pts[i], pts[i + 1], 0.06 - i * 0.008, 0.052 - i * 0.008, 6, col, 0.0, i == pts.size() - 2)
	# flat LED luminaire: a thin wedge body, the glowing panel on its underside
	var h := Vector3(0, 8.68, 2.55)
	K.box(paint, h, Vector3(0.36, 0.09, 1.0), col)
	K.box(paint, h + Vector3(0, 0.05, -0.05), Vector3(0.3, 0.03, 0.8), K.lin("3a4047"))
	K.quad(lamp, h + Vector3(-0.14, -0.047, -0.42), h + Vector3(0.14, -0.047, -0.42), h + Vector3(0.14, -0.047, 0.44),
			h + Vector3(-0.14, -0.047, 0.44), Vector3.DOWN, Color.WHITE)
	# a small banner bracket half way up gives the pole some life
	K.box(paint, Vector3(0, 5.2, 0.16), Vector3(0.04, 0.04, 0.3), col)
	return finish(parts, {"lamp": lamp_mat})


# ---------------------------------------------------------------- bus shelter
## Local frame: centre of the shelter footprint at the origin, +Z faces the road, 4.4 m long along X.
static func shelter_mesh(ad: Material) -> ArrayMesh:
	var parts := {}
	var paint := _st(parts, "paint")
	var steel := _st(parts, "steel")
	var matte := _st(parts, "matte")
	var glass := _st(parts, "glass")
	var glow := _st(parts, "glow")
	var adp := _st(parts, "ad")
	var frame := K.lin("2a3a4a")
	var L := 4.4
	var D := 1.6
	var H := 2.55
	# paving slab under it
	K.box(matte, Vector3(0, 0.01, 0), Vector3(L + 0.4, 0.02, D + 0.6), K.lin("9c958a"))
	# posts
	for x in [-L / 2 + 0.06, L / 2 - 0.06]:
		for z in [-D / 2 + 0.06, D / 2 - 0.25]:
			K.box(steel, Vector3(x, H / 2, z), Vector3(0.08, H, 0.08), K.lin("b8bec4"))
	K.box(steel, Vector3(0, H / 2, -D / 2 + 0.06), Vector3(0.08, H, 0.08), K.lin("b8bec4"))
	# curved-looking roof: a slab, a thick fascia at the front with the stop name, a rain gutter at the back
	K.box(paint, Vector3(0, H + 0.06, 0.05), Vector3(L + 0.3, 0.08, D + 0.5), frame)
	K.box(paint, Vector3(0, H + 0.02, D / 2 + 0.28), Vector3(L + 0.3, 0.26, 0.06), frame)
	K.box(glow, Vector3(0, H + 0.02, D / 2 + 0.315), Vector3(1.6, 0.14, 0.01), K.lin("f2c94c"))
	K.box(paint, Vector3(0, H + 0.0, -D / 2 - 0.19), Vector3(L + 0.3, 0.1, 0.12), frame)
	# glass: the back wall in two panes and one side
	for x in [-L / 4, L / 4]:
		K.box(glass, Vector3(x, 0.15 + (H - 0.35) / 2, -D / 2 + 0.06), Vector3(L / 2 - 0.12, H - 0.35, 0.02), K.lin("c8dbe6"))
		# a white bar across the glass so people see it
		K.box(paint, Vector3(x, 1.45, -D / 2 + 0.085), Vector3(L / 2 - 0.12, 0.06, 0.01), K.lin("e8e8e8"))
	K.box(glass, Vector3(-L / 2 + 0.06, 0.15 + (H - 0.35) / 2, -0.1), Vector3(0.02, H - 0.35, D - 0.4), K.lin("c8dbe6"))
	# the advert light box on the other end, double sided
	var ac := Vector3(L / 2 - 0.06, 1.2, -0.1)
	K.box(paint, ac, Vector3(0.16, 1.95, 1.28), K.lin("dfe3e6"))
	for s in [-1.0, 1.0]:
		var x: float = ac.x + s * 0.085
		var n := Vector3(s, 0, 0)
		var y0: float = ac.y - 0.88
		var y1: float = ac.y + 0.88
		var z0: float = ac.z - 0.56
		var z1: float = ac.z + 0.56
		# uv: the ad picture (the code is not used by this material)
		var pts := [Vector3(x, y0, z0 if s > 0 else z1), Vector3(x, y0, z1 if s > 0 else z0), Vector3(x, y1, z1 if s > 0 else z0), Vector3(x, y1, z0 if s > 0 else z1)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector3 = pts[tri[0]]
			var b: Vector3 = pts[tri[1]]
			var c: Vector3 = pts[tri[2]]
			var order: Array = tri if (b - a).cross(c - a).dot(n) < 0.0 else [tri[0], tri[2], tri[1]]
			for k in order:
				adp.set_color(Color.WHITE)
				adp.set_normal(n)
				adp.set_uv(uvs[k])
				adp.add_vertex(pts[k])
	# bench: steel frame and wooden-look slats
	for x in [-1.2, 0.0, 1.2]:
		K.box(steel, Vector3(x, 0.24, -0.35), Vector3(0.05, 0.46, 0.4), K.lin("9aa1a8"))
	for i in 3:
		K.box(paint, Vector3(0, 0.47, -0.5 + i * 0.13), Vector3(2.7, 0.035, 0.1), K.lin("a0683c"))
	K.box(paint, Vector3(0, 0.78, -0.62), Vector3(2.7, 0.12, 0.035), K.lin("a0683c"))
	# route map on the back glass
	K.box(glow, Vector3(-1.1, 1.55, -D / 2 + 0.085), Vector3(0.7, 0.9, 0.01), K.lin("eaf1f5"))
	K.box(glow, Vector3(-1.1, 1.85, -D / 2 + 0.09), Vector3(0.7, 0.14, 0.01), K.lin("1d63b8"))
	# bus stop flag on its own pole at the front corner
	var fp := Vector3(-L / 2 - 0.45, 0, D / 2 + 0.1)
	K.tube(steel, fp, fp + Vector3(0, 3.0, 0), 0.04, 0.04, 6, K.lin("b8bec4"))
	K.box(paint, fp + Vector3(0, 2.7, 0), Vector3(0.5, 0.5, 0.04), K.lin("1d63b8"))
	K.box(glow, fp + Vector3(0, 2.7, 0.022), Vector3(0.36, 0.36, 0.005), K.lin("ffffff"))
	K.box(glow, fp + Vector3(0, 2.7, 0.026), Vector3(0.24, 0.26, 0.005), K.lin("1d63b8"))
	K.box(paint, fp + Vector3(0, 2.25, 0), Vector3(0.5, 0.3, 0.04), K.lin("f2c94c"))
	# a bin by the shelter
	K.tube(steel, Vector3(L / 2 + 0.45, 0, 0.3), Vector3(L / 2 + 0.45, 0.85, 0.3), 0.22, 0.24, 10, K.lin("4a555f"))
	return finish(parts, {"ad": ad})


## an advert material: the picture, lit from inside
static func ad_material(tex: Texture2D) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission = Color(1, 1, 1)
	m.emission_energy_multiplier = 0.55
	m.roughness = 0.15
	return m


# ---------------------------------------------------------------- drain grate
## a kerb-side storm drain: an iron grate flush with the road, +Z towards the road centre
static func drain_mesh() -> ArrayMesh:
	var parts := {}
	var paint := _st(parts, "steel")
	var iron := K.lin("1c1d1f")
	K.box(paint, Vector3(0, 0, 0.2), Vector3(0.9, 0.012, 0.4), K.lin("2f3032"))
	for i in 7:
		K.box(paint, Vector3(-0.36 + i * 0.12, 0.004, 0.2), Vector3(0.05, 0.012, 0.34), iron)
	return finish(parts)
