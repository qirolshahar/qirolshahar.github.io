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


## the plain materials: drawn together, the alpha of the vertex colour says which one a corner is (shaders/kit.gdshader)
const MADE_OF := {"matte": 1.0, "paint": 0.8, "steel": 0.6, "glow": 0.4, "lens": 0.2}
static var _kit: ShaderMaterial = null


static func kit_mat() -> ShaderMaterial:
	if _kit == null:
		_kit = ShaderMaterial.new()
		_kit.shader = preload("res://shaders/kit.gdshader")
	return _kit


## turn {material name: SurfaceTool} into one ArrayMesh: a surface for everything plain (v117: one draw instead of up to
## four), then the glass, the pictures and whatever has a material of its own, in a stable order
static func finish(parts: Dictionary, extra := {}) -> ArrayMesh:
	var am := ArrayMesh.new()
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var at := PackedVector3Array()
	var normals := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for name in parts:
		if not MADE_OF.has(name) or extra.has(name):
			continue
		var a: Array = (parts[name] as SurfaceTool).commit_to_arrays()
		if a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var k: float = MADE_OF[name]
		for i in c.size():
			c[i].a = k
		at.append_array(a[Mesh.ARRAY_VERTEX])
		normals.append_array(a[Mesh.ARRAY_NORMAL])
		cols.append_array(c)
		uvs.append_array(a[Mesh.ARRAY_TEX_UV])
	if not at.is_empty():
		all[Mesh.ARRAY_VERTEX] = at
		all[Mesh.ARRAY_NORMAL] = normals
		all[Mesh.ARRAY_COLOR] = cols
		all[Mesh.ARRAY_TEX_UV] = uvs
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		am.surface_set_material(0, kit_mat())
	for name in parts:
		if MADE_OF.has(name) and not extra.has(name):
			continue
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
	# v61: a countdown box under the walk signal, its amber digits lit
	K.box(paint, Vector3(-0.2, PED_Y - 0.52, 0), Vector3(0.16, 0.34, 0.36), black)
	K.box(glow, Vector3(-0.285, PED_Y - 0.52, -0.06), Vector3(0.01, 0.2, 0.07), K.lin("ff9a1a"))
	K.box(glow, Vector3(-0.285, PED_Y - 0.52, 0.06), Vector3(0.01, 0.2, 0.07), K.lin("ff9a1a"))
	# a pole-mounted signal controller box on the side away from the road, with vents and a lock
	var cab := Vector3(0.27, 1.55, 0)
	K.box(steel, Vector3(0.16, 1.55, 0), Vector3(0.08, 0.5, 0.12), K.lin("4b524e"))
	K.box(paint, cab, Vector3(0.24, 0.78, 0.4), K.lin("7f8a84"))
	K.box(paint, cab + Vector3(0, 0.42, 0), Vector3(0.28, 0.05, 0.44), K.lin("6d7772"))
	for i in 4:
		K.box(steel, cab + Vector3(0.125, 0.26 - i * 0.06, 0), Vector3(0.012, 0.022, 0.26), K.lin("4b524e"))
	K.box(steel, cab + Vector3(0.13, -0.1, 0.12), Vector3(0.02, 0.08, 0.03), K.lin("c8ccd0"))
	# the lenses: UV.x says which lamp (0 red, 1 amber, 2 green, 3 the hand, 4 the walking man)
	var lens := _st(parts, "lens")
	var lamps := signal_lamps()
	for li in 3:
		for p in lamps[li]:
			K.disc(lens, p, Vector3.BACK, 0.105, 14, Color.WHITE, float(li))
	var ped := signal_ped_lamps()
	for li in 2:
		var c: Vector3 = ped[li]
		K.quad(lens, c + Vector3(0, -0.12, -0.13), c + Vector3(0, 0.12, -0.13), c + Vector3(0, 0.12, 0.13), c + Vector3(0, -0.12, 0.13), Vector3.LEFT, Color.WHITE, 3.0 + li)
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


# ---------------------------------------------------------------- street light
## Centre of the emitting underside, shared with actual lights and glow.
## Near panel is y=8.628, far is y=8.618; both span z=2.21..2.99.
const LAMP_EMITTER := Vector3(0, 8.623, 2.60)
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
	K.box(paint, Vector3(0, 0.52, 0.132), Vector3(0.16, 0.46, 0.01), K.lin("3a4047"))
	K.box(paint, Vector3(0.05, 0.52, 0.14), Vector3(0.02, 0.05, 0.015), K.lin("8d9399"))
	K.tube(paint, Vector3(0, 0.9, 0), Vector3(0, 8.2, 0), 0.1, 0.06, 8, col, 0.0)
	# the arm curves up and out
	var pts := [Vector3(0, 8.0, 0), Vector3(0, 8.45, 0.35), Vector3(0, 8.65, 1.0), Vector3(0, 8.7, 2.1)]
	for i in pts.size() - 1:
		K.tube(paint, pts[i], pts[i + 1], 0.06 - i * 0.008, 0.052 - i * 0.008, 6, col, 0.0, i == pts.size() - 2)
	# LED luminaire: a tapered cast body with cooling fins on top, a clamp on the arm, a photocell and the
	# glowing panel set into its underside
	var h := Vector3(0, 8.68, 2.55)
	K.box(paint, h + Vector3(0, 0, -0.46), Vector3(0.22, 0.12, 0.2), col)
	K.box(paint, h, Vector3(0.4, 0.1, 0.8), col)
	K.box(paint, h + Vector3(0, -0.01, 0.48), Vector3(0.34, 0.08, 0.18), col)
	K.box(paint, h + Vector3(0, -0.02, 0.6), Vector3(0.24, 0.06, 0.08), col)
	for i in 5:
		K.box(paint, h + Vector3(-0.14 + i * 0.07, 0.08, 0.02), Vector3(0.025, 0.06, 0.66), K.lin("3a4047"))
	K.tube(paint, h + Vector3(0, 0.05, -0.2), h + Vector3(0, 0.12, -0.2), 0.045, 0.045, 8, K.lin("1d2024"), 0.0)
	K.quad(lamp, h + Vector3(-0.15, -0.052, -0.34), h + Vector3(0.15, -0.052, -0.34), h + Vector3(0.15, -0.052, 0.44),
			h + Vector3(-0.15, -0.052, 0.44), Vector3.DOWN, Color.WHITE)
	# a small banner bracket half way up gives the pole some life
	K.box(paint, Vector3(0, 5.2, 0.16), Vector3(0.04, 0.04, 0.3), col)
	return finish(parts, {"lamp": lamp_mat})


## The same street light as seen from far off: a 4-sided pole, a straight arm, a plain head and the glowing panel,
## about 40 triangles instead of 272.
static func street_light_far_mesh(lamp_mat: Material) -> ArrayMesh:
	var parts := {}
	var paint := _st(parts, "paint")
	var lamp := _st(parts, "lamp")
	var col := K.lin("2c3136")
	K.box(paint, Vector3(0, 0.5, 0), Vector3(0.26, 0.8, 0.26), col, 0.0, Transform3D(), true)
	K.tube(paint, Vector3(0, 0.9, 0), Vector3(0, 8.55, 0), 0.1, 0.06, 4, col, 0.0, false)
	K.box(paint, Vector3(0, 8.62, 1.05), Vector3(0.09, 0.09, 2.1), col, 0.0, Transform3D(), true)
	var h := Vector3(0, 8.68, 2.55)
	K.box(paint, h + Vector3(0, 0, 0.02), Vector3(0.4, 0.12, 1.0), col, 0.0, Transform3D(), true)
	K.quad(lamp, h + Vector3(-0.15, -0.062, -0.34), h + Vector3(0.15, -0.062, -0.34), h + Vector3(0.15, -0.062, 0.44),
			h + Vector3(-0.15, -0.062, 0.44), Vector3.DOWN, Color.WHITE)
	return finish(parts, {"lamp": lamp_mat})


# ---------------------------------------------------------------- bus shelter
## Local frame: centre of the shelter footprint at the origin, +Z faces the road, 4.4 m long along X.
## Real dot-matrix signage: each pixel is a small emitting face, not a neon texture.
const LED_GLYPHS := {
	"T": [31,4,4,4,4,4,4], "E": [31,16,16,30,16,16,31],
	"X": [17,17,10,4,10,17,17], "N": [17,25,21,19,17,17,17],
	"I": [31,4,4,4,4,4,31], "K": [17,18,20,24,20,18,17],
	"A": [14,17,17,31,17,17,17], "1": [4,12,4,4,4,4,14],
	"2": [14,17,1,2,4,8,31], "7": [31,1,2,4,8,8,8],
	" ": [0,0,0,0,0,0,0]
}
static var _led_cache := {}
static var _led_material: StandardMaterial3D

static func led_material() -> StandardMaterial3D:
	if not _led_material:
		_led_material = StandardMaterial3D.new()
		_led_material.albedo_color = Color("f5bb60")
		_led_material.emission_enabled = true
		_led_material.emission = Color("f5a641")
		_led_material.emission_energy_multiplier = 0.66
		_led_material.roughness = 0.65
	return _led_material

static func led_text_mesh(t: String) -> ArrayMesh:
	if _led_cache.has(t):
		return _led_cache[t]
	var st := K.begin()
	var pitch := 0.018
	var width := float(t.length() * 6 - 1) * pitch
	for k in t.length():
		var glyph: Array = LED_GLYPHS.get(t[k], LED_GLYPHS[" "])
		for row in 7:
			for col in 5:
				if (int(glyph[row]) & (1 << (4 - col))) == 0:
					continue
				var pt := Vector3((k * 6 + col + 0.5) * pitch - width * 0.5, (3 - row) * pitch, 0)
				var x := Vector3.RIGHT * pitch * 0.42
				var y := Vector3.UP * pitch * 0.42
				K.quad(st, pt-x-y, pt+x-y, pt+x+y, pt-x+y, Vector3.BACK, Color.WHITE)
	var mesh := st.commit()
	mesh.surface_set_material(0,led_material())
	_led_cache[t] = mesh
	return mesh


static func shelter_mesh(ad: Material) -> ArrayMesh:
	var parts := {}
	var paint := _st(parts, "paint")
	var steel := _st(parts, "steel")
	var matte := _st(parts, "matte")
	var glass := _st(parts, "glass")
	var glow := _st(parts, "glow")
	var adp := _st(parts, "ad")
	var frame := K.lin("243340")
	var L := 4.4
	var D := 1.6
	var H := 2.55
	# paving slab under it
	K.box(matte, Vector3(0, 0.01, 0), Vector3(L + 0.4, 0.02, D + 0.6), K.lin("9c958a"))
	# Tactile boarding edge and four recessed joints in the concrete.
	for j in 18:
		var xx:float=-2.975+0.35*j
		K.box(matte,Vector3(xx,0.013,1.94),Vector3(0.343,0.023,0.336),K.lin(["d9ad53","dbb55d","d1a651"][j%3]))
		for z in [1.843,1.94,2.037]:
			K.box(matte,Vector3(xx,0.028,z),Vector3(0.285,0.008,0.027),K.lin("e4bf6d"))
	for x in [-1.8,-0.6,0.6,1.8]:
		K.box(matte,Vector3(x,0.0205,0),Vector3(0.011,0.002,2.19),K.lin("594f43"))
	# posts
	for x in [-L / 2 + 0.06, L / 2 - 0.06]:
		for z in [-D / 2 + 0.06, D / 2 - 0.25]:
			K.box(steel, Vector3(x, H / 2, z), Vector3(0.08, H, 0.08), K.lin("b8bec4"))
	K.box(steel, Vector3(0, H / 2, -D / 2 + 0.06), Vector3(0.08, H, 0.08), K.lin("b8bec4"))
	# curved-looking roof: a slab, a thick fascia at the front with the stop name, a rain gutter at the back
	K.box(paint, Vector3(0, H + 0.06, 0.05), Vector3(L + 0.3, 0.08, D + 0.5), frame)
	K.box(paint, Vector3(0, H + 0.02, D / 2 + 0.28), Vector3(L + 0.3, 0.26, 0.06), frame)
	# Shared illuminated fascia. Build the lettering once per shelter mesh.
	var title:=TextMesh.new()
	title.text="AVTOBUS  BEKATI"
	title.font=load("res://fonts/Montserrat-ExtraBold.ttf") as Font
	if not title.font: title.font=ThemeDB.fallback_font
	title.font_size=64
	title.pixel_size=0.0031
	title.depth=0.035
	var legend:=_st(parts,"legend")
	legend.append_from(title,0,Transform3D(Basis(),Vector3(0,H+0.02,D/2+0.341)))
	for edge in [-1,1]:
		K.box(glow,Vector3(edge*1.68,H+0.02,D/2+0.315),Vector3(1.11,0.034,0.01),K.lin("f3bf44"))
	K.box(paint, Vector3(0, H + 0.0, -D / 2 - 0.19), Vector3(L + 0.3, 0.1, 0.12), frame)
	# Slatted soffit, recessed strips, drainage pipe and steel shoes.
	for j in 12:
		K.box(paint,Vector3(0,2.547,-0.81+j*0.155),Vector3(4.49,0.045,0.103),K.lin("956344"))
	for x in [-1.12,1.12]:
		K.box(glow,Vector3(x,2.516,0.59),Vector3(1.92,0.018,0.055),K.lin("fff2ce"))
		for j in [-1,1]:
			for y in [0.31,2.27]:
				K.box(steel,Vector3(x+0.91*j,y,-0.74),Vector3(0.16,0.052,0.087),K.lin("a2a7ad"))
	for x in [-2.14,2.14]:
		for z in [-0.74,0.55]:
			K.box(steel,Vector3(x,0.068,z),Vector3(0.191,0.094,0.196),frame)
			for a in [-1,1]:
				K.tube(steel,Vector3(x+0.067*a,0.105,z),Vector3(x+0.067*a,0.137,z),0.018,0.018,6,K.lin("838786"),0.0)
	K.tube(steel,Vector3(2.06,0.12,-0.87),Vector3(2.06,2.55,-0.87),0.046,0.046,10,frame,0.0)
	# glass: the back wall in two panes and one side
	for x in [-L / 4, L / 4]:
		K.box(glass, Vector3(x, 0.15 + (H - 0.35) / 2, -D / 2 + 0.06), Vector3(L / 2 - 0.12, H - 0.35, 0.02), K.lin("c8dbe6"))
		# a white bar across the glass so people see it
		K.box(paint, Vector3(x, 1.45, -D / 2 + 0.085), Vector3(L / 2 - 0.12, 0.06, 0.01), K.lin("e8e8e8"))
	K.box(glass, Vector3(-L / 2 + 0.06, 0.15 + (H - 0.35) / 2, -0.1), Vector3(0.02, H - 0.35, D - 0.4), K.lin("c8dbe6"))
	# the advert light box on the other end, double sided
	var ac := Vector3(L / 2 - 0.06, 1.2, -0.1)
	var poster := (ad as StandardMaterial3D).albedo_texture
	var hh := minf(0.88,0.56*poster.get_height()/float(poster.get_width()))
	K.box(paint, ac, Vector3(0.16, 1.95, 1.28), frame)
	for pos_y in [-hh-0.038,hh+0.038]:
		K.box(steel,ac+Vector3(0,pos_y,0),Vector3(0.18,0.042,1.15),K.lin("677880"))
	for s in [-1.0, 1.0]:
		var x: float = ac.x + s * 0.085
		var n := Vector3(s, 0, 0)
		var y0: float = ac.y - hh
		var y1: float = ac.y + hh
		var z0: float = ac.z - 0.56
		var z1: float = ac.z + 0.56
		# uv: the ad picture (the code is not used by this material)
		var pts := [Vector3(x, y0, z0 if s > 0 else z1), Vector3(x, y0, z1 if s > 0 else z0), Vector3(x, y1, z1 if s > 0 else z0), Vector3(x, y1, z0 if s > 0 else z1)]
		var uvs := [Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)]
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
	# The schematic is mounted above the bench, on the public side.
	for j in 3:
		var route_color:=K.lin(["186388","cf6f34","367f60"][j])
		var xx:float=-1.34+0.221*j
		K.box(glow,Vector3(xx,1.462,-0.701),Vector3(0.018,0.553,0.007),route_color)
		for n in 5:
			var yy:=1.21+0.122*n
			K.box(glow,Vector3(xx,yy,-0.694),Vector3(0.045,0.042,0.012),route_color)
			K.box(glow,Vector3(xx+0.089,yy,-0.697),Vector3(0.103,0.017,0.006),frame)
	# bus stop flag on its own pole at the front corner
	var fp := Vector3(-L / 2 - 0.45, 0, D / 2 + 0.1)
	K.tube(steel, fp, fp + Vector3(0, 3.0, 0), 0.04, 0.04, 6, K.lin("b8bec4"))
	K.box(paint, fp + Vector3(0, 2.7, 0), Vector3(0.5, 0.5, 0.04), K.lin("1d63b8"))
	K.box(glow, fp + Vector3(0, 2.7, 0.022), Vector3(0.36, 0.36, 0.005), K.lin("ffffff"))
	K.box(glow, fp + Vector3(0, 2.7, 0.026), Vector3(0.24, 0.26, 0.005), K.lin("1d63b8"))
	# Actual listed bus routes from Buses.setup; do not invent live arrival times.
	K.box(paint, fp + Vector3(0, 2.25, 0), Vector3(0.66, 0.33, 0.10), K.lin("26313b"))
	K.box(matte, fp + Vector3(0, 2.25, 0.054), Vector3(0.60, 0.27, 0.008), K.lin("111516"))
	var pixels := _st(parts, "route_pixels")
	pixels.append_from(led_text_mesh("12 7 21"), 0, Transform3D(Basis.from_scale(Vector3(0.74,0.88,1)),fp+Vector3(0,2.25,0.060)))
	# Move the bin beside the rear corner so that it clears the ad on the pavement.
	var foot:=Vector3(2.92,0,-0.96)
	var alloy:=K.lin("98a1a5")
	K.tube(matte,foot,foot+Vector3.UP*0.094,0.222,0.212,20,frame)
	K.tube(paint,foot+Vector3.UP*0.078,foot+Vector3.UP*0.76,0.188,0.216,24,K.lin("28363a"))
	for j in 18:
		var axis:=Vector3(cos(j*TAU/18),0,sin(j*TAU/18))
		K.tube(paint,foot+axis*0.193+Vector3.UP*0.103,foot+axis*0.218+Vector3.UP*0.755,0.028,0.032,6,K.lin(["a57952","936943","805736"][j%3]))
	for y in [0.114,0.741,0.804]:
		var radius:=0.233 if y<0.3 else 0.253
		K.tube(steel,foot+Vector3.UP*y,foot+Vector3.UP*(y+0.043),radius,radius,24,alloy)
	K.tube(matte,foot+Vector3.UP*0.845,foot+Vector3.UP*0.851,0.202,0.202,24,K.lin("090d10"))
	for s in [-1,1]:
		var pole:Vector3=foot+Vector3.RIGHT*0.217*s
		K.tube(paint,pole+Vector3.UP*0.75,pole+Vector3.UP*0.995,0.016,0.016,8,frame)
	K.tube(paint,foot+Vector3.UP*0.982,foot+Vector3.UP*1.043,0.277,0.18,24,frame)
	# Where the poles meet the concrete add anchors, base plates and washers.
	K.tube(paint,fp,fp+Vector3.UP*0.14,0.104,0.064,14,frame)
	for j in 4:
		var bolt:=fp+Vector3(0.105*cos(j*PI/2),0.02,0.105*sin(j*PI/2))
		K.tube(steel,bolt,bolt+Vector3.UP*0.038,0.022,0.022,6,alloy)
	# Pictogram: windscreen, running lights and tyres.
	K.box(glow,fp+Vector3(0,2.734,0.031),Vector3(0.191,0.101,0.006),K.lin("ffffff"))
	for s in [-1,1]:
		K.box(glow,fp+Vector3(0.079*s,2.554,0.032),Vector3(0.032,0.048,0.009),frame)
		K.disc(glow,fp+Vector3(0.077*s,2.611,0.033),Vector3.BACK,0.016,9,K.lin("fffac2"))
	var letters:=StandardMaterial3D.new()
	letters.albedo_color=Color("eee9d9")
	letters.metallic=0.30
	letters.roughness=0.48
	letters.emission_enabled=true
	letters.emission=Color("ffd98e")
	letters.emission_energy_multiplier=0.25
	return finish(parts, {"ad": ad,"legend":letters,"route_pixels":led_material()})


## an advert material: the picture, lit from inside
static func ad_material(tex: Texture2D) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission = Color(1, 1, 1)
	m.emission_energy_multiplier = 0.36
	m.roughness = 0.41
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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


# ---------------------------------------------------------------- roadside billboard
## A highway billboard on one steel column (Godot v61). Local frame: the centre of the 16 x 6 m printed face at the
## origin, the face looking along +Z; the column stands drop metres below the face's centre, behind it.
## Steel back panel and truss, a catwalk with a railing along the bottom, four floodlights on arms over it,
## and a ladder up the column. Surfaces: the face (its own material), the lamp glass (lamp), paint, steel, matte.
const BB_W := 16.0
const BB_H := 6.0


static func billboard_mesh(face: Material, lamp: Material, drop: float) -> ArrayMesh:
	var parts := {}
	var paint := _st(parts, "paint")
	var steel := _st(parts, "steel")
	var matte := _st(parts, "matte")
	var glow := _st(parts, "lamp")
	var hw := BB_W / 2.0
	var hh := BB_H / 2.0
	var grey := K.lin("4a4f55")
	var dark := K.lin("2a2d31")
	var white := K.lin("e8e8e4")
	# the printed vinyl face, with real UVs
	var fs := K.begin()
	var p := [Vector3(-hw, -hh, 0.06), Vector3(hw, -hh, 0.06), Vector3(hw, hh, 0.06), Vector3(-hw, hh, 0.06)]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for idx in [0, 2, 1, 0, 3, 2]:
		fs.set_color(Color.WHITE)
		fs.set_normal(Vector3.BACK)
		fs.set_uv(uv[idx])
		fs.add_vertex(p[idx])
	# a raised white trim frame around the face
	var t := 0.22
	K.box(paint, Vector3(0, hh + t / 2, 0.08), Vector3(BB_W + 2 * t, t, 0.26), white)
	K.box(paint, Vector3(0, -hh - t / 2, 0.08), Vector3(BB_W + 2 * t, t, 0.26), white)
	K.box(paint, Vector3(-hw - t / 2, 0, 0.08), Vector3(t, BB_H, 0.26), white)
	K.box(paint, Vector3(hw + t / 2, 0, 0.08), Vector3(t, BB_H, 0.26), white)
	# the steel back panel and the truss behind it
	K.box(paint, Vector3(0, 0, -0.06), Vector3(BB_W + 0.3, BB_H + 0.3, 0.14), grey)
	for y in [-2.2, 0.0, 2.2]:
		K.box(steel, Vector3(0, y, -0.45), Vector3(BB_W - 0.4, 0.16, 0.16), dark)
	var ux := [-7.6, -4.6, -1.5, 1.5, 4.6, 7.6]
	for x in ux:
		K.box(steel, Vector3(x, 0, -0.3), Vector3(0.14, BB_H, 0.14), dark)
		K.box(steel, Vector3(x, 0, -0.62), Vector3(0.12, BB_H - 0.6, 0.12), dark)
	for i in ux.size() - 1:
		var x0: float = ux[i]
		var x1: float = ux[i + 1]
		K.tube(steel, Vector3(x0, -2.2, -0.62), Vector3(x1, 2.2, -0.62), 0.04, 0.04, 5, dark, 0.25, false)
	# the column's head: a saddle beam and two raking struts carry the truss
	var cz := -1.1
	K.box(paint, Vector3(0, -1.0, cz), Vector3(9.0, 0.5, 0.5), grey)
	for sx in [-1.0, 1.0]:
		K.tube(paint, Vector3(sx * 0.4, -2.6, cz), Vector3(sx * 4.2, -1.2, cz), 0.12, 0.1, 6, grey, 0.0)
		K.box(steel, Vector3(sx * 3.0, -1.0, -0.75), Vector3(0.2, 0.3, 0.6), dark)
	# the column: a tapered steel tube on a flanged base, stopping just under the saddle
	var foot := -drop
	K.box(matte, Vector3(0, foot + 0.15, cz), Vector3(1.6, 0.3, 1.6), K.lin("8a8a86"))
	K.box(paint, Vector3(0, foot + 0.34, cz), Vector3(1.2, 0.08, 1.2), grey)
	for sx in [-0.45, 0.45]:
		for sz in [-0.45, 0.45]:
			K.tube(steel, Vector3(sx, foot + 0.38, cz + sz), Vector3(sx, foot + 0.5, cz + sz), 0.05, 0.05, 6, dark)
	K.tube(paint, Vector3(0, foot + 0.38, cz), Vector3(0, -1.2, cz), 0.6, 0.42, 14, grey, 0.0)
	# a ladder up the back of the column to the catwalk
	var lz := cz - 0.62
	K.tube(steel, Vector3(-0.22, foot + 2.6, lz), Vector3(-0.22, -hh - 0.3, lz), 0.025, 0.025, 5, dark, 0.25, false)
	K.tube(steel, Vector3(0.22, foot + 2.6, lz), Vector3(0.22, -hh - 0.3, lz), 0.025, 0.025, 5, dark, 0.25, false)
	var rungs := int(((-hh - 0.3) - (foot + 2.6)) / 0.34)
	for r in rungs:
		K.box(steel, Vector3(0, foot + 2.75 + r * 0.34, lz), Vector3(0.44, 0.03, 0.03), dark)
	# the catwalk along the bottom of the face: grating on brackets, a toe board and a railing
	var cy := -hh - 0.42
	K.box(matte, Vector3(0, cy, 0.55), Vector3(BB_W + 0.6, 0.06, 1.0), K.lin("3a3d40"))
	K.box(paint, Vector3(0, cy + 0.08, 1.04), Vector3(BB_W + 0.6, 0.12, 0.03), grey)
	for x in ux:
		K.tube(steel, Vector3(x, cy - 0.02, 0.05), Vector3(x, cy - 0.02, 1.0), 0.04, 0.04, 5, dark, 0.25, false)
		K.tube(steel, Vector3(x, cy - 0.04, 0.05), Vector3(x, cy - 0.7, -0.25), 0.035, 0.035, 5, dark, 0.25, false)
	var rx := -hw - 0.2
	while rx <= hw + 0.21:
		K.tube(paint, Vector3(rx, cy, 1.02), Vector3(rx, cy + 1.05, 1.02), 0.025, 0.025, 5, K.lin("d2b21c"), 0.0, false)
		rx += 2.0
	K.tube(paint, Vector3(-hw - 0.3, cy + 1.05, 1.02), Vector3(hw + 0.3, cy + 1.05, 1.02), 0.03, 0.03, 6, K.lin("d2b21c"), 0.0)
	K.tube(paint, Vector3(-hw - 0.3, cy + 0.55, 1.02), Vector3(hw + 0.3, cy + 0.55, 1.02), 0.022, 0.022, 5, K.lin("d2b21c"), 0.0)
	# four floodlights on goose-neck arms from the catwalk, tilted up at the face
	for x in [-6.0, -2.0, 2.0, 6.0]:
		var a := Vector3(x, cy, 0.95)
		var b := Vector3(x, cy + 0.9, 2.0)
		K.tube(paint, a, a + Vector3(0, 0.5, 0.25), 0.04, 0.04, 6, dark, 0.0, false)
		K.tube(paint, a + Vector3(0, 0.5, 0.25), b, 0.04, 0.035, 6, dark, 0.0, false)
		# the lamp housing faces back towards the board and up
		var aim := Vector3(0, 0.55, -1.0).normalized()
		var xb := Basis(Vector3.RIGHT, aim.cross(Vector3.RIGHT).normalized(), aim)
		var xf := Transform3D(xb, b + Vector3(0, 0.05, 0))
		K.box(paint, Vector3(0, 0, -0.06), Vector3(0.7, 0.28, 0.2), dark, 0.0, xf)
		K.box(paint, Vector3(0, 0, -0.2), Vector3(0.6, 0.2, 0.1), dark, 0.0, xf)
		var g0: Vector3 = xf * Vector3(-0.3, -0.11, 0.05)
		var g1: Vector3 = xf * Vector3(0.3, -0.11, 0.05)
		var g2: Vector3 = xf * Vector3(0.3, 0.11, 0.05)
		var g3: Vector3 = xf * Vector3(-0.3, 0.11, 0.05)
		K.quad(glow, g0, g1, g2, g3, aim, Color.WHITE)
	var am := finish(parts, {"lamp": lamp})
	fs.commit(am)
	am.surface_set_material(am.get_surface_count() - 1, face)
	return am
