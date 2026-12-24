class_name BldGen
extends RefCounted
## Procedural city blocks with real 3D facades: the mass is a box whose wall material paints the window grid for the
## distance, and near the camera every window is a 3D module (projecting frame, sill, deep glass with a fake room
## behind it), with balconies, shopfronts under awnings, floor bands, corner pilasters, a parapet and roof plant.
## Everything is instanced (MultiMesh per style and area), so a street of tower blocks costs a few dozen draws.

const Batch = preload("res://scripts/geometry_batches.gd")

var DETAIL_RANGE := 140.0     ## 3D windows/balconies are drawn up to here; further away the wall paints them

## Styles. Colours are sRGB. bay: window spacing, win: window w/h, sill: height of the sill above the floor.
const STYLES := {
	"modern": {"kind": 0.0, "floor": 3.1, "ground": 4.6, "bay": 3.6, "win": Vector2(1.8, 1.75), "sill": 0.85,
		"frame": Color("2b2d30"), "frame_w": 0.09, "balcony": 0.45, "rail": "glass", "band": true, "pilaster": false,
		"walls": ["f2d4b6", "ead9b8", "e9a98f", "a9d3c8", "f3dc9a", "d9b3a0", "efe3c8", "f2c9b0", "b9d4e6", "e6e0d2"],
		"trim": ["f4f1ea", "3a3d42", "f4f1ea"]},
	"classic": {"kind": 0.0, "floor": 3.4, "ground": 4.8, "bay": 3.3, "win": Vector2(1.25, 2.05), "sill": 0.7,
		"frame": Color("f2efe8"), "frame_w": 0.16, "balcony": 0.22, "rail": "iron", "band": true, "pilaster": true,
		"walls": ["efe3c8", "f2e9d6", "f3d6a8", "e9c9a0", "f0d2c4", "f6ecd4", "f4dfb0", "cfe3da"],
		"trim": ["f5f0e4", "efe7d6"]},
	"brick": {"kind": 0.33, "floor": 3.6, "ground": 4.8, "bay": 3.8, "win": Vector2(2.1, 2.3), "sill": 0.7,
		"frame": Color("1d1f22"), "frame_w": 0.08, "balcony": 0.0, "rail": "iron", "band": true, "pilaster": false,
		"walls": ["9a4a36", "8a3f2e", "a65a3f", "7a4434", "b06a4e"],
		"trim": ["d9d2c3", "cfc8b8"]},
	"office": {"kind": 0.66, "floor": 3.7, "ground": 5.2, "bay": 1.9, "win": Vector2(1.78, 2.7), "sill": 0.35,
		"frame": Color("a7adb3"), "frame_w": 0.06, "balcony": 0.0, "rail": "glass", "band": false, "pilaster": false,
		"walls": ["6f93ad", "7fb0b0", "9aa8b8", "5f8fa8", "8fb59e", "b8bec4", "d8c9b0", "4f7a94"],
		"trim": ["b9c0c6", "8e969d"]},
	"fins": {"kind": 0.0, "floor": 3.3, "ground": 5.0, "bay": 2.6, "win": Vector2(1.9, 2.35), "sill": 0.45,
		"frame": Color("4a3a2c"), "frame_w": 0.07, "balcony": 0.0, "rail": "glass", "band": false, "pilaster": true,
		"walls": ["f2ede4", "e3d5c0", "d8d0c6", "c9c2b8"],
		"trim": ["b8643c", "1f8a9a", "c7a37a", "2a5a9a", "3f4b5c"]},
}
## Photo facades: real facade photos (assets/tex, see CREDITS.md) cropped into seamless tiles. tile: the tile's size
## in metres, fpt: floors in one tile, bpt: shop bays along one tile, gloss: how much of it is mirror glass.
## A photo building is a plain mass wearing the photo above its ground floor, with 3D shopfronts below.
const PHOTO := {
	"p_uz0": {"tex": "uz0", "tile": Vector2(13.2, 6.6), "fpt": 2, "bpt": 3, "gloss": 0.0, "trim": ["ece6d8", "e2dccd"]},
	"p_uz1": {"tex": "uz1", "tile": Vector2(13.2, 6.6), "fpt": 2, "bpt": 3, "gloss": 0.0, "trim": ["ece6d8", "dcd4c4"]},
	"p_rs1": {"tex": "rs1", "tile": Vector2(12.8, 6.4), "fpt": 2, "bpt": 3, "gloss": 0.1, "trim": ["f1f0ec", "c9cbcc"]},
	"p_gd0": {"tex": "gd0", "tile": Vector2(8.4, 4.2), "fpt": 1, "bpt": 2, "gloss": 0.55, "trim": ["c8a46a", "4a3a2c"]},
	"p_tc0": {"tex": "tc0", "tile": Vector2(19.2, 9.6), "fpt": 3, "bpt": 4, "gloss": 0.15, "trim": ["e9e4da", "8a4a2e"]},
	"p_bk0": {"tex": "bk0", "tile": Vector2(14.0, 7.0), "fpt": 2, "bpt": 4, "gloss": 0.2, "trim": ["2a2c30", "b8bcc0"]},
	"p_lf1": {"tex": "lf1", "tile": Vector2(10.0, 5.0), "fpt": 1, "bpt": 2, "gloss": 0.05, "trim": ["cfc8b8", "3a3d42"]},
	"p_gl0": {"tex": "gl0", "tile": Vector2(14.4, 7.2), "fpt": 2, "bpt": 3, "gloss": 0.6, "trim": ["3a3f45", "b9c0c6"]},
	"p_gl1": {"tex": "gl1", "tile": Vector2(20.0, 10.0), "fpt": 3, "bpt": 4, "gloss": 0.5, "trim": ["c4cbd0", "3a3f45"]},
	"p_lf0": {"tex": "lf0", "tile": Vector2(14.4, 7.2), "fpt": 2, "bpt": 3, "gloss": 0.05, "trim": ["cfc8b8", "d9d2c3"]},
	"p_rs0": {"tex": "rs0", "tile": Vector2(18.0, 9.0), "fpt": 3, "bpt": 4, "gloss": 0.1, "trim": ["ede8df", "3a3d42"]},
}
const ZONE_STYLES := {
	"down": ["p_gl1", "office", "p_gl0", "p_tc0", "fins", "p_gd0", "p_bk0", "p_gl1", "p_rs0", "brick"],
	"mid": ["p_uz0", "modern", "p_bk0", "p_lf0", "classic", "p_rs0", "p_uz1", "p_lf1", "p_rs1", "p_tc0", "brick"],
	"out": ["p_uz0", "modern", "p_uz1", "classic", "p_rs1", "p_lf1", "p_lf0", "p_uz0", "p_rs0"],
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
# Complete, original wall/window/cornice combinations for photo-based residential blocks.
# Keep each building footprint/height/door/shop layout and the existing cheap far facade.
const REAL_FACADES := {
	"p_uz0": "ClassicSmall", "p_uz1": "ResidentialDouble",
	"p_rs1": "ClassicSmall", "p_lf0": "ResidentialLarge", "p_lf1": "ResidentialLarge"
}
# Three existing full, imported PBR facade modules. Whole-lot selection
# changes the architecture without moving a lot, window grid, or shop.
const FACADE_FORMS := ["ClassicSmall", "ResidentialDouble", "ResidentialLarge"]
# Cream limestone, cooler grey plaster, warm sand render. These quiet,
# locally familiar tones vary an entire lot, not a random patchwork of bays.
const FACADE_TONES := [Color("fff3df"), Color("ced9da"), Color("e3c7a5")]
const FACADE_BASE_TONES := {"p_uz0":Color("f5ead4"),"p_uz1":Color("d8e1df"),"p_rs1":Color("e1c7a6"),"p_lf0":Color("ced4da"),"p_lf1":Color("e8e1d2")}
var _actual_facades := {}
var _ceramic_pier: Mesh
# Atlas types retain their retail category, now with clear local Uzbek 3D names.
const SHOP_SIGN_NAMES := ["QAHVA", "POYABZAL", "TEXNIKA", "NONVOY", "GO'ZALLIK", "QAHVAXONA", "KIYIMLAR", "TEXNIKA", "ISSIQ NON", "PARDOZ", "DORIXONA", "GULLAR", "GULLAR", "SARTAROSH"]
var _shop_sign_meshes := {}
var _shop_sign_groups := {}
var _shop_sign_batches: Array[MultiMeshInstance3D] = []
var _shop_letter_materials := {}
var _brick_wall_material: ShaderMaterial
var _brick_cornice_material: StandardMaterial3D
var _actual_windows := {}
var _actual_window_batches: Array[MultiMeshInstance3D] = []
var _wall_batches: Array[MultiMeshInstance3D] = []
var _module_batches: Array = [] # [mesh, range multiplier]
var _actual_glass_materials := {} # three shared glass materials matching the original pane geometry
var _actual_frame_materials := {}
var _unit_box: ArrayMesh
var bodies: StaticBody3D
var shop_fronts: Array[Transform3D] = []   ## every shop window (basis: right, up, out): NightGlow lights the pavement in front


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
	if PHOTO.has(sname):
		_photo_building(x0, z0, x1, z1, zone, sname, rng)
		return
	var st: Dictionary = STYLES[sname]
	var fr: Vector2i = FLOORS.get(zone, FLOORS.out)
	var floors := rng.randi_range(fr.x, fr.y)
	if sname == "classic":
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
	var lv := City.level_range(x0, z0, x1, z1)
	var dh := lv.y - lv.x
	base.y += lv.y   # the ground floor stands on the high side of its ground, a plinth fills down to the low side
	var chunk := _chunk(base, 2)
	# real facades are muted and slightly grimy: the colours are pulled towards grey and a touch darker
	var wall_col := _muted(_lin(st.walls[rng.randi() % st.walls.size()]), 0.3, 0.9)
	var trim_col := _muted(_lin(st.trim[rng.randi() % st.trim.size()]), 0.25, 0.92)
	var shops := true
	# the mass (kind 0.1: the wall paints windows where the 3D ones fade out)
	_wall(sname, chunk, base, Vector3(W, H, D), Color(wall_col.r, wall_col.g, wall_col.b, 0.1))
	# ground floor plinth in trim colour, a little proud of the wall
	_wall(sname, chunk, base - Vector3(0, dh + 0.25, 0), Vector3(W + 0.16, dh + 0.6, D + 0.16), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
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
	if sname == "office":
		_curtain_frame(sname, chunk, base, W, D, gh, H, fh, floors, 0.6, bay, nx, nz)
	# collision
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(W + 0.2, H + 1.3 + dh + 0.25, D + 0.2)
	cs.shape = sh
	cs.position = base + Vector3(0, (H + 1.3 - dh - 0.25) / 2.0, 0)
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


## the style dictionary a photo style uses for its shopfront modules (a "modern" shop sized to the photo's bays)
func _photo_style(sname: String) -> Dictionary:
	if STYLES.has(sname):
		return STYLES[sname]
	var ph: Dictionary = PHOTO[sname]
	var st: Dictionary = (STYLES.modern as Dictionary).duplicate()
	var tile: Vector2 = ph.tile
	st.bay = tile.x / float(ph.bpt)
	st.floor = tile.y / float(ph.fpt)
	st.ground = 4.8
	st.kind = 0.0
	return st


func _photo_building(x0: float, z0: float, x1: float, z1: float, zone: String, sname: String, rng: RandomNumberGenerator) -> void:
	var ph: Dictionary = PHOTO[sname]
	var st := _photo_style(sname)
	var fr: Vector2i = FLOORS.get(zone, FLOORS.out)
	var fpt: int = ph.fpt
	# whole tiles of floors, so the photo never ends half way up a window under the cornice
	var floors := maxi(fpt, int(round(rng.randi_range(fr.x, fr.y) / float(fpt))) * fpt)
	var fh: float = st.floor
	var gh: float = st.ground
	var bay: float = st.bay
	var W := x1 - x0 - 1.0
	var D := z1 - z0 - 1.0
	var nx := maxi(2, int(W / bay))
	var nz := maxi(2, int(D / bay))
	W = nx * bay
	D = nz * bay
	var H := gh + floors * fh + 0.3
	var base := Vector3((x0 + x1) * 0.5, City.SIDEWALK_H, (z0 + z1) * 0.5)
	var lv := City.level_range(x0, z0, x1, z1)
	var dh := lv.y - lv.x
	base.y += lv.y   # the ground floor stands on the high side of its ground, a plinth fills down to the low side
	var chunk := _chunk(base, 2)
	var form := _facade_form(base)
	var trim_col := _muted(_lin(ph.trim[rng.randi() % ph.trim.size()]), 0.15, 0.95)
	var tint := rng.randf_range(0.9, 1.04)
	# The same mild palette shift also reaches the cheap photo-wall fallback
	# (role 0.2), so the style stays recognizable beyond the model range.
	var mass_col := Color(tint,tint,tint*rng.randf_range(0.97,1.02),0.2)
	if REAL_FACADES.has(sname):
		# The flat fallback reads this existing custom-data channel, in the
		# same role interval, to draw the selected near model's real aperture grid.
		mass_col.a=0.20+0.02*form
		if not sname in ["p_lf0","p_lf1"]:
			var tone:Color=Color.WHITE.lerp(FACADE_TONES[form],0.52)
			mass_col.r*=tone.r
			mass_col.g*=tone.g
			mass_col.b*=tone.b
	_wall(sname, chunk, base, Vector3(W,H,D),mass_col)
	_wall(sname, chunk, base - Vector3(0, dh + 0.25, 0), Vector3(W + 0.16, dh + 0.6, D + 0.16), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	_wall(sname, chunk, base + Vector3(0, gh - 0.45, 0), Vector3(W + 0.24, 0.45, D + 0.24), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	_wall(sname, chunk, base + Vector3(0, H, 0), Vector3(W + 0.4, 0.3, D + 0.4), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	for s in [-1.0, 1.0]:
		_wall(sname, chunk, base + Vector3(s * (W / 2.0 - 0.1), H + 0.3, 0), Vector3(0.2, 0.8, D), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
		_wall(sname, chunk, base + Vector3(0, H + 0.3, s * (D / 2.0 - 0.1)), Vector3(W, 0.8, 0.2), Color(trim_col.r, trim_col.g, trim_col.b, 0.5))
	var roof := Color(0.32, 0.32, 0.33, 0.9)
	_wall(sname, chunk, base + Vector3(rng.randf_range(-W, W) * 0.2, H + 0.3, rng.randf_range(-D, D) * 0.2), Vector3(4.0, 3.0, 3.2), roof)
	for k in rng.randi_range(2, 5):
		var p := base + Vector3(rng.randf_range(-W / 2 + 2, W / 2 - 2), H + 0.3, rng.randf_range(-D / 2 + 2, D / 2 - 2))
		_wall(sname, chunk, p, Vector3(rng.randf_range(1.2, 2.4), rng.randf_range(0.8, 1.5), rng.randf_range(1.0, 2.0)), Color(0.55, 0.56, 0.57, 0.9))
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(W + 0.2, H + 1.1 + dh + 0.25, D + 0.2)
	cs.shape = sh
	cs.position = base + Vector3(0, (H + 1.1 - dh - 0.25) / 2.0, 0)
	bodies.add_child(cs)
	var oc := OccluderInstance3D.new()
	var ob := BoxOccluder3D.new()
	ob.size = Vector3(maxf(W - 1.0, 1.0), maxf(H - 0.5, 1.0), maxf(D - 1.0, 1.0))
	oc.occluder = ob
	oc.position = base + Vector3(0, (H - 0.5) / 2.0, 0)
	city.add_child(oc)
	if sname in ["p_gl0", "p_gl1", "p_gd0"]:
		_curtain_frame(sname, chunk, base, W, D, gh, H, fh, floors, 0.0, bay, nx, nz)
	else:
		# Masonry reveals, parapet coping and projecting slab edges follow whole courses.
		var course := Color(trim_col.r, trim_col.g, trim_col.b, 0.5)
		var shadow_band := Color(0.087, 0.083, 0.072, 0.72)
		var overhang := 0.34 if sname in ["p_uz0","p_uz1","p_rs1"] else 0.19
		for level in range(0,floors+1,fpt):
			var edge := base + Vector3.UP * (gh + level * fh)
			_wall(sname,chunk,edge,Vector3(W+overhang,0.145,D+overhang),course)
			if not light or level==0:
				_wall(sname,chunk,edge-Vector3.UP*0.106,Vector3(W+overhang*0.65,0.062,D+overhang*0.65),shadow_band)
		for sx in [-1,1]:
			for sz in [-1,1]:
				var corner := base+Vector3(sx*(W*0.5-0.08),gh,sz*(D*0.5-0.08))
				_wall(sname,chunk,corner,Vector3(0.36,H-gh,0.36),course)
	# shopfronts along every side
	var mchunk := _chunk(base, 1)
	var faces := [
		[base + Vector3(-W / 2, 0, D / 2), Vector3(1, 0, 0), Vector3(0, 0, 1), nx],
		[base + Vector3(W / 2, 0, -D / 2), Vector3(-1, 0, 0), Vector3(0, 0, -1), nx],
		[base + Vector3(W / 2, 0, D / 2), Vector3(0, 0, -1), Vector3(1, 0, 0), nz],
		[base + Vector3(-W / 2, 0, -D / 2), Vector3(0, 0, 1), Vector3(-1, 0, 0), nz],
	]
	var awning := _lin(["c0392b", "1f6f8b", "2e8b57", "d35400", "7d3c98", "34495e", "b7950b", "a93226"][rng.randi() % 8])
	for f in faces:
		var right: Vector3 = f[1]
		var basis := Basis(right, Vector3.UP, f[2])
		for i in int(f[3]):
			var at: Vector3 = f[0] + (f[1] as Vector3) * ((i + 0.5) * bay)
			_mod(sname, "shop", mchunk, Transform3D(basis, at), Color(float(rng.randi() % 14) / 14.0, awning.r, awning.g, awning.b))
			if REAL_FACADES.has(sname):
				# The actual complete wall bay sits outside the original mass. No new random
				# draws: buildings, shops and the collision layout remain the same.
				for k in floors:
					var fit := Transform3D(basis, at + Vector3.UP * (gh + k * fh))
					var room := _facade_room_value(at,k)
					_mod(sname, "facade_%d" % form, mchunk, fit, Color(room, 0, 0, 0))
					# Modern Uzbek interpretation: vertical glazed geometric ceramic bands on
					# selected bay piers, not a pasted image on each wall. Avoid the corner bays.
					if i>0 and ((sname=="p_uz1" and i%2==1) or (sname=="p_uz0" and i%3==1)):
						var pier_at := fit.origin - right * (bay*0.5-0.19)
						_mod(sname,"ceramic",mchunk,Transform3D(basis,pier_at),Color.WHITE)


# Slim metal fins and projecting spandrels, aligned to the bays of all four
# elevations. Reuse the wall batches and leave collision and random layout intact.
func _curtain_frame(style: String, chunk: Vector2i, base: Vector3, w: float, d: float,
		gh: float, h: float, fh: float, floors: int, margin: float, bay: float, nx: int, nz: int) -> void:
	var design := absi(roundi(base.x * 13.0 + base.z * 7.0)) % 3
	var finish := _lin(["56616b", "b39670", "a9afb1"][design])
	finish.a = 0.72
	var depth := 0.19 + 0.065 * design
	var spacing := 2 if style == "office" else 1
	for side in [-1.0, 1.0]:
		for i in range(0, nx + 1, spacing):
			var p := base + Vector3(margin + i * bay - w * 0.5, gh, side * (d * 0.5 + depth * 0.45))
			_wall(style, chunk, p, Vector3(0.15, h - gh, depth), finish)
		for i in range(0, nz + 1, spacing):
			var p := base + Vector3(side * (w * 0.5 + depth * 0.45), gh, margin + i * bay - d * 0.5)
			_wall(style, chunk, p, Vector3(depth, h - gh, 0.15), finish)
	for level in range(0, floors + 1, design + 2):
		_wall(style, chunk, base + Vector3.UP * (gh + level * fh), Vector3(w + 0.35, 0.13, d + 0.35), finish)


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
	if module == "shop":
		shop_fronts.append(xf)


# ---------------------------------------------------------------- drawing
func flush(building_range: float) -> void:
	for key in _walls:
		var sname := String(key).get_slice("|", 0)
		_multimesh(_unit_box, _wall_material(sname), _walls[key], building_range, true)
	for key in _mods:
		var sname := String(key).get_slice("|", 0)
		var module := String(key).get_slice("|", 1)
		var range_end := DETAIL_RANGE if module != "shop" else DETAIL_RANGE * 1.3
		var real: Dictionary = _real_window(sname) if module == "window" and sname in ["modern", "classic", "brick", "fins"] else {}
		if module.begins_with("facade") or module == "ceramic":
			var form := int(module.get_slice("_",1)) if module.contains("_") else -1
			real = _real_facade(sname,form) if module.begins_with("facade") else _real_ceramic(sname)
			if real.is_empty():
				continue # source unavailable: original facade remains complete
		if not real.is_empty():
			# Keep actual source models with their imported screen-error LODs, rather than
			# rebuilding copied vertices (which discarded those LODs) or using a nearer fake mesh.
			# Spatial and vertical batches make a near ground-floor window independent of far upper floors.
			var groups := {}
			var adjust: Transform3D = real.adjust
			for item in _mods[key]:
				var xf: Transform3D = item[0] * adjust
				var pos: Vector3 = item[0].origin
				var cell := Vector3i(floori(pos.x / 32.0), floori(pos.y / 18.0), floori(pos.z / 32.0))
				if not groups.has(cell):
					groups[cell] = []
				(groups[cell] as Array).append([xf, item[1]])
			for cell in groups:
				_multimesh(real.mesh, null, groups[cell], range_end)
		else:
			var mesh := _module(sname, module)
			if mesh:
				_multimesh(mesh, _module_material(), _mods[key], range_end)
			if module == "shop":
				for item in _mods[key]:
					_queue_shop_sign(sname,item[0],item[1])
	_flush_shop_signs()
	_walls.clear()
	_mods.clear()


func _shop_sign(type_id: int) -> Mesh:
	if _shop_sign_meshes.has(type_id):
		return _shop_sign_meshes[type_id]
	if type_id in [2,7]:
		_shop_sign_meshes[type_id] = StreetKit.led_text_mesh("TEXNIKA")
	else:
		var palette := "metal"
		if type_id in [0,3,5,8]: palette="brass"
		elif type_id==10: palette="green"
		elif type_id in [4,9,11,12]: palette="rose"
		if not _shop_letter_materials.has(palette):
			var letters := StandardMaterial3D.new()
			var finishes := {"metal":Color("eeeae2"),"brass":Color("d7b674"),"green":Color("7ad197"),"rose":Color("dec6c2")}
			letters.albedo_color = finishes[palette]
			letters.metallic = 0.50 if palette=="brass" else 0.24
			letters.roughness = 0.43
			letters.emission_enabled = true
			letters.emission = finishes[palette]
			letters.emission_energy_multiplier = 0.11 if palette=="green" else 0.055
			_shop_letter_materials[palette] = letters
		var title := TextMesh.new()
		title.font = load("res://fonts/NotoSans-Bold.ttf") as Font
		if not title.font: title.font = ThemeDB.fallback_font
		title.font_size = 64
		title.pixel_size = 0.0040
		title.depth = 0.035
		title.text = SHOP_SIGN_NAMES[type_id]
		title.material = _shop_letter_materials[palette]
		_shop_sign_meshes[type_id] = title
	return _shop_sign_meshes[type_id]

func _queue_shop_sign(sname: String, xf: Transform3D, cust: Color) -> void:
	var id := clampi(roundi(cust.r*14.0),0,13)
	var sign_mesh := _shop_sign(id)
	var box := sign_mesh.get_aabb()
	var st := _photo_style(sname)
	var scale := minf(float(st.bay-0.55)/maxf(box.size.x,0.01), 0.24/maxf(box.size.y,0.01))
	# True depth of letters remains constant when fitting text length to each facade.
	var scl := Vector3(scale,scale,1.0)
	var offset := Vector3(0,float(st.ground)-0.43,0.342)-box.get_center()*scl
	var cell := Batch.cell(xf.origin, 40.0)
	var key := "%d|%d|%d" % [id,cell.x,cell.y]
	if not _shop_sign_groups.has(key):
		_shop_sign_groups[key] = []
	(_shop_sign_groups[key] as Array).append(xf * Transform3D(Basis.from_scale(scl),offset))

func _flush_shop_signs() -> void:
	for key in _shop_sign_groups:
		var id := int(String(key).get_slice("|",0))
		var list: Array = _shop_sign_groups[key]
		var mesh := _shop_sign(id)
		var display := Batch.make_batch(mesh, list, Batch.world_bounds(mesh.get_aabb(), list))
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		display.visibility_range_end = 80.0 if light else 130.0
		display.visibility_range_end_margin = 8.0
		display.visibility_range_fade_mode = Batch.fade_mode(light)
		city.add_child(display)
		_shop_sign_batches.append(display)
	_shop_sign_groups.clear()


## walls (plain boxes, a few triangles each) cast the sun's shadows across the streets; the window and shop
## details do not, which keeps the shadow pass cheap
func _multimesh(mesh: Mesh, mat: Material, items: Array, range_end: float, cast := false, range_begin := 0.0) -> void:
	if items.is_empty(): return
	var xfs: Array = items.map(func(item): return item[0])
	var custom: Array = items.map(func(item): return item[1])
	var mmi := Batch.make_batch(mesh, xfs, Batch.world_bounds(mesh.get_aabb(), xfs), Transform3D.IDENTITY, custom)
	if mat:
		mmi.material_override = mat
	mmi.visibility_range_begin = range_begin
	mmi.visibility_range_end = range_end
	if range_begin > 0.0:
		mmi.visibility_range_begin_margin = 5.0
	if cast:
		_wall_batches.append(mmi)
		mmi.visibility_range_end_margin = 24.0
	elif not mat:
		mmi.visibility_range_end_margin = 8.0
		_actual_window_batches.append(mmi)
	else:
		mmi.visibility_range_end_margin = 8.0
		_module_batches.append([mmi, range_end / DETAIL_RANGE])
	mmi.visibility_range_fade_mode = Batch.fade_mode(light)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(mmi)


func _real_ceramic(sname: String) -> Dictionary:
	if not _ceramic_pier:
		var packed := load("res://assets/buildings/real_apartment_facades.glb") as PackedScene
		if not packed: return {}
		var h := packed.instantiate() as Node3D
		var m := h.get_node_or_null("BukharaCeramicPier") as MeshInstance3D
		if m:
			var original: Mesh=m.mesh
			var arrays := original.surface_get_arrays(0)
			var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			# Godot 4.4 Compatibility MultiMesh returned black for this imported
			# COLOR_0 attribute (confirmed with native unshaded A/B). Transfer each
			# original ceramic glaze color to a constant per-tile palette attribute
			# in UV, with no visual texture, geometry or source-color loss.
			var original_colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
			var palette_uv:=PackedVector2Array()
			for color in original_colors:
				var packed_rg:=roundi(color.r*255.0)*256+roundi(color.g*255.0)
				palette_uv.append(Vector2(float(packed_rg)/65535.0,color.b))
			arrays[Mesh.ARRAY_TEX_UV]=palette_uv
			# Preserve EVERY colored tile front and the complete panel silhouette. At
			# subpixel projected relief drop only internal tile side faces; the pattern
			# never changes or turns into a photo. No fixed distance/object-count trick.
			var far_indices := PackedInt32Array()
			for k in range(0,indices.size(),3):
				var a:=indices[k];var b:=indices[k+1];var c:=indices[k+2]
				var front:=normals[a].z>0.9 and normals[b].z>0.9 and normals[c].z>0.9
				var outer:=absf(verts[a].x)>0.339 or absf(verts[b].x)>0.339 or absf(verts[c].x)>0.339 or verts[a].y<0.001 or verts[b].y<0.001 or verts[c].y<0.001 or verts[a].y>2.999 or verts[b].y>2.999 or verts[c].y>2.999
				if front or outer: far_indices.append_array(PackedInt32Array([a,b,c]))
			var mesh:=ArrayMesh.new()
			mesh.resource_name="BukharaCeramicPier_projected_relief"
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{0.075:far_indices})
			var glaze:=ShaderMaterial.new()
			glaze.shader=preload("res://shaders/bld_ceramic.gdshader")
			mesh.surface_set_material(0,glaze)
			_ceramic_pier=mesh
		h.free()
	if not _ceramic_pier: return {}
	var st := _photo_style(sname)
	# Fit the original hand-modeled tile panel to the storey and the projecting stone pier.
	return {"mesh":_ceramic_pier,"adjust":Transform3D(Basis.from_scale(Vector3(0.74,float(st.floor)/3.0,1.0)),Vector3(0,0,0.34))}

func _brick_material() -> ShaderMaterial:
	if not _brick_wall_material:
		_brick_wall_material = ShaderMaterial.new()
		_brick_wall_material.shader = preload("res://shaders/bld_brick.gdshader")
		_brick_wall_material.set_shader_parameter("wall_c",load("res://assets/tex/landscape_brick_c.jpg"))
		_brick_wall_material.set_shader_parameter("wall_n",load("res://assets/tex/landscape_brick_n.jpg"))
		_brick_wall_material.set_shader_parameter("wall_r",load("res://assets/tex/landscape_brick_r.jpg"))
	return _brick_wall_material

func _brick_cornice() -> StandardMaterial3D:
	if not _brick_cornice_material:
		_brick_cornice_material=StandardMaterial3D.new()
		_brick_cornice_material.albedo_texture=load("res://assets/tex/landscape_concrete_c.jpg")
		_brick_cornice_material.normal_enabled=true
		_brick_cornice_material.normal_texture=load("res://assets/tex/landscape_concrete_n.jpg")
		_brick_cornice_material.normal_scale=0.55
		_brick_cornice_material.roughness=0.9
		_brick_cornice_material.uv1_triplanar=true
		_brick_cornice_material.uv1_world_triplanar=true
		_brick_cornice_material.uv1_scale=Vector3.ONE/1.8
		_brick_cornice_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _brick_cornice_material


## Genuine complete source facade bay: original wall cutout, fitted window and cornice.
## Each bay covers the entire existing storey (not a picture or added decorative rectangle).
## Stable city lot grid, with no extra RNG draws. Neighboring residential
## lots (the city's 2x2 layout, including across a road) select distinct
## designs. The existing small placement jitter cannot cross the half block.
static func _facade_form(base: Vector3) -> int:
	var p := Vector2(base.x-City.ORG,base.z-City.ORG)/City.PITCH
	var lot := Vector2i(floori(p.x*2.0),floori(p.y*2.0))
	return posmod(lot.x+lot.y*2, FACADE_FORMS.size())

## Same small integer calculation as bld_wall.gdshader, with bounded
## intermediate values exactly representable in shader floats. Window light
## no longer changes independently when a room switches from mesh to wall LOD.
static func _facade_room_value(at:Vector3,storey:int)->float:
	var x:=posmod(floori(at.x+0.5),79)
	var z:=posmod(floori(at.z+0.5),97)
	var h:=posmod(x*47+z*79+storey*37,997)
	return float(posmod(h*h*3+h*13,997))/997.0

static func _facade_tone(sname:String,form:int)->Color:
	return (FACADE_BASE_TONES[sname] as Color).lerp(FACADE_TONES[form],0.60)


## Existing style selects the masonry palette, form selects the real architecture.
## A finite catalogue (up to three shared meshes per existing material style).
func _real_facade(sname: String, form := -1) -> Dictionary:
	if not REAL_FACADES.has(sname):
		return {}
	var resolved := FACADE_FORMS.find(REAL_FACADES[sname]) if form < 0 else clampi(form,0,FACADE_FORMS.size()-1)
	var cache_key := "%s|%d" % [sname,resolved]
	if _actual_facades.has(cache_key):
		return _actual_facades[cache_key]
	var scene := load("res://assets/buildings/real_apartment_facades.glb") as PackedScene
	if not scene:
		return {}
	var holder := scene.instantiate() as Node3D
	var wanted: String = FACADE_FORMS[resolved]
	var model := holder.get_node_or_null(wanted) as MeshInstance3D
	if not model:
		holder.free()
		return {}
	var source: Mesh = model.mesh.duplicate() as Mesh
	var box := source.get_aabb()
	var st := _photo_style(sname)
	var scl := Vector3(float(st.bay) / box.size.x, float(st.floor) / box.size.y, 0.90)
	var shift := Vector3(-box.get_center().x * scl.x, -box.position.y * scl.y, 0.012 - box.position.z * scl.z)
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i)
		if mat and String(mat.resource_name).containsn("glass"):
			source.surface_set_material(i,_glass_material(resolved))
		elif sname in ["p_lf0","p_lf1"] and mat and String(mat.resource_name).containsn("plaster"):
			source.surface_set_material(i,_brick_material())
		elif sname in ["p_lf0","p_lf1"] and mat and String(mat.resource_name).containsn("trim_"):
			source.surface_set_material(i,_brick_cornice())
		elif mat is StandardMaterial3D and String(mat.resource_name).containsn("plaster"):
			# Different neighbourhoods retain their distinct architectural palette while
			# the original PBR texture, UVs, mapped relief and modeled wall openings remain.
			var src := mat as StandardMaterial3D
			var stucco := ShaderMaterial.new()
			stucco.shader = preload("res://shaders/bld_plaster.gdshader")
			stucco.set_shader_parameter("wall_c", src.albedo_texture)
			stucco.set_shader_parameter("wall_n", src.normal_texture)
			stucco.set_shader_parameter("wall_r", src.roughness_texture)
			stucco.set_shader_parameter("tint",_facade_tone(sname,resolved))
			source.surface_set_material(i,stucco)
		elif mat is StandardMaterial3D:
			source.surface_set_material(i,_architectural_material(mat))
	holder.free()
	var fitted := {"mesh": source, "adjust": Transform3D(Basis.from_scale(scl),shift)}
	_actual_facades[cache_key] = fitted
	return fitted


## Original Poly Haven window meshes with actual geometry, UVs and imported LOD tables.
## Fit through the instance transform, rather than modifying/rebuilding ArrayMesh vertices.
func _real_window(sname: String) -> Dictionary:
	if _actual_windows.has(sname):
		return _actual_windows[sname]
	var scene := load("res://assets/buildings/real_apartment_windows.glb") as PackedScene
	if not scene:
		return {}
	var holder := scene.instantiate() as Node3D
	var st: Dictionary = STYLES[sname]
	var desired: Vector2 = st.win
	var wanted := "window_centered_small_01" if desired.x < 1.45 else "window_centered_large_01"
	var model := holder.get_node_or_null(wanted) as MeshInstance3D
	if not model:
		holder.free()
		_actual_windows[sname] = {}
		return {}
	var source: Mesh = model.mesh.duplicate() as Mesh
	var box := source.get_aabb()
	var pane_w := 0.64 if desired.x < 1.45 else 1.63
	# Clamp the complete architectural frame to its bay and storey. The previous raw
	# glass-based scale could project an outer frame across the floor/seam above it.
	var sx := minf(desired.x / pane_w, (float(st.bay) - 0.14) / box.size.x)
	var sy := minf(desired.y / 1.46, (float(st.floor) - 0.12) / box.size.y)
	var scl := Vector3(sx, sy, 0.42)
	var y := clampf(float(st.sill) - 0.56775 * sy, 0.02 - box.position.y * sy, float(st.floor) - 0.02 - box.end.y * sy)
	var shift := Vector3(-box.get_center().x * sx, y, 0.015 - box.position.z * scl.z)
	var adjust := Transform3D(Basis.from_scale(scl), shift)
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i)
		if mat and String(mat.resource_name).containsn("glass"):
			source.surface_set_material(i,_glass_material(0 if desired.x<1.45 else 2))
		elif mat is StandardMaterial3D:
			source.surface_set_material(i,_architectural_material(mat))
	holder.free()
	var result := {"mesh": source, "adjust": adjust}
	_actual_windows[sname] = result
	return result


## Imported frame/sill source maps and alpha stay intact; anisotropic
## filtering restores clarity at street-level grazing angles. Cache by source
## texture/material object, not by building, retaining the original surface count.
func _architectural_material(src: StandardMaterial3D) -> StandardMaterial3D:
	var key:=src.get_instance_id()
	if not _actual_frame_materials.has(key):
		var crisp:=src.duplicate() as StandardMaterial3D
		crisp.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_actual_frame_materials[key]=crisp
	return _actual_frame_materials[key]


## Actual source glass lies at two depths inside narrow/wide frames. The
## source bounds are used by the shader rather than wrongly projected atlas UVs.
func _glass_material(form:int) -> ShaderMaterial:
	if not _actual_glass_materials.has(form):
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/bld_real_glass.gdshader")
		m.set_shader_parameter("panorama",load("res://textures/env/city_refl.jpg"))
		m.set_shader_parameter("rooms",load("res://assets/tex/gl1_c.jpg"))
		m.set_shader_parameter("window_form",form)
		m.set_shader_parameter("night",night)
		_actual_glass_materials[form]=m
	return _actual_glass_materials[form]


func set_landscape_quality(level: int, building_range := 0.0) -> void:
	var q := clampi(level, 0, 4)
	var bias: float = [0.60, 0.78, 1.0, 1.2, 1.45][q]
	var dist: float = [95.0, 105.0, 130.0, 160.0, 190.0][q] if light else [120.0, 140.0, 160.0, 190.0, 220.0][q]
	for mmi in _actual_window_batches:
		mmi.lod_bias = bias
		mmi.visibility_range_end = dist
	for entry in _module_batches:
		(entry[0] as MultiMeshInstance3D).visibility_range_end = dist * float(entry[1])
	for sign in _shop_sign_batches:
		sign.visibility_range_end = [70.0,85.0,110.0,140.0,170.0][q]
	if building_range > 0.0:
		for wall in _wall_batches:
			wall.visibility_range_end = building_range


func _wall_material(sname: String) -> ShaderMaterial:
	if _wall_mat.has(sname):
		return _wall_mat[sname]
	var st := _photo_style(sname)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bld_wall.gdshader")
	m.set_shader_parameter("stone",load("res://assets/tex/landscape_concrete_c.jpg"))
	m.set_shader_parameter("stone_normal",load("res://assets/tex/landscape_concrete_n.jpg"))
	m.set_shader_parameter("stone_rough",load("res://assets/tex/landscape_concrete_r.jpg"))
	m.set_shader_parameter("wall_grain",load("res://assets/tex/track_grain.png"))
	m.set_shader_parameter("panorama", load("res://textures/env/city_refl.jpg"))
	if PHOTO.has(sname):
		var ph: Dictionary = PHOTO[sname]
		var t: String = ph.tex
		m.set_shader_parameter("use_facade_texture", true)
		m.set_shader_parameter("facade_albedo", load("res://assets/tex/%s_c.jpg" % t))
		m.set_shader_parameter("facade_normal", load("res://assets/tex/%s_n.jpg" % t))
		m.set_shader_parameter("facade_emission", load("res://assets/tex/%s_e.jpg" % t))
		m.set_shader_parameter("tile", ph.tile)
		m.set_shader_parameter("gloss", ph.gloss)
	m.set_shader_parameter("real_facade_grid",REAL_FACADES.has(sname))
	if REAL_FACADES.has(sname):
		var brick:=sname in ["p_lf0","p_lf1"]
		m.set_shader_parameter("brick_facade_grid",brick)
		m.set_shader_parameter("facade_substrate",load("res://assets/tex/landscape_brick_c.jpg" if brick else "res://assets/buildings/real_apartment_facades_modular_urban_apartments_facade_plaster_diff.jpg"))
		m.set_shader_parameter("grid_tone0",_facade_tone(sname,0))
		m.set_shader_parameter("grid_tone1",_facade_tone(sname,1))
		m.set_shader_parameter("grid_tone2",_facade_tone(sname,2))
		m.set_shader_parameter("ceramic_spacing",3 if sname=="p_uz0" else (2 if sname=="p_uz1" else 0))
		m.set_shader_parameter("shops_atlas",load("res://assets/tex/shops_c.jpg"))
	m.set_shader_parameter("kind", st.kind)
	m.set_shader_parameter("floor_h", st.floor)
	m.set_shader_parameter("ground_h", st.ground)
	m.set_shader_parameter("bay", st.bay)
	m.set_shader_parameter("win", st.win)
	m.set_shader_parameter("sill", st.sill)
	m.set_shader_parameter("frame_col", (st.frame as Color).srgb_to_linear())
	m.set_shader_parameter("detail_range", DETAIL_RANGE)
	# v74: more rooms lit at night; NIGHT_OLD=1 keeps the old lights (for before pictures)
	m.set_shader_parameter("more_lit", OS.get_environment("NIGHT_OLD") != "1")
	_wall_mat[sname] = m
	return m


func _module_material() -> ShaderMaterial:
	if _mod_mat == null:
		_mod_mat = ShaderMaterial.new()
		_mod_mat.shader = load("res://shaders/bld_module.gdshader")
		_mod_mat.set_shader_parameter("rooms", load("res://assets/tex/gl1_c.jpg"))
		_mod_mat.set_shader_parameter("panorama", load("res://textures/env/city_refl.jpg"))
		_mod_mat.set_shader_parameter("stone",load("res://assets/tex/landscape_concrete_c.jpg"))
		_mod_mat.set_shader_parameter("stone_rough",load("res://assets/tex/landscape_concrete_r.jpg"))
		var shop := load("res://assets/tex/shops_c.jpg") as Texture2D
		var shop_e := load("res://assets/tex/shops_e.jpg") as Texture2D
		if shop:
			_mod_mat.set_shader_parameter("shop_c", shop)
		if shop_e:
			_mod_mat.set_shader_parameter("shop_e", shop_e)
		if OS.get_environment("NIGHT_OLD") == "1":
			_mod_mat.set_shader_parameter("lit_cut", 0.5)
	return _mod_mat


func set_night(k: float) -> void:
	night = k
	if _mod_mat:
		_mod_mat.set_shader_parameter("night", k)
	for glass in _actual_glass_materials.values():
		(glass as ShaderMaterial).set_shader_parameter("night",k)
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


## Both display glass and door use one consistent shop tile in world units.
## This first shop surface defines UV2; other facade modules remain unchanged.
static func _shop_pane(st: SurfaceTool, c: Vector3, w: float, h: float, bay_w: float, bay_h: float, code: float) -> void:
	var p := [c + Vector3(-w / 2, -h / 2, 0), c + Vector3(w / 2, -h / 2, 0), c + Vector3(w / 2, h / 2, 0), c + Vector3(-w / 2, h / 2, 0)]
	for idx in [0, 2, 1, 0, 3, 2]:
		st.set_color(Color.WHITE)
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(code, 0))
		st.set_uv2(Vector2(bay_w, bay_h))
		st.add_vertex(p[idx])


## a flat quad facing +Z (Godot: clockwise = front)
static func _quad(st: SurfaceTool, c: Vector3, w: float, h: float, col: Color, code: float) -> void:
	var p := [c + Vector3(-w / 2, -h / 2, 0), c + Vector3(w / 2, -h / 2, 0), c + Vector3(w / 2, h / 2, 0), c + Vector3(-w / 2, h / 2, 0)]
	for idx in [0, 2, 1, 0, 3, 2]:
		st.set_color(col)
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(code, 0))
		st.add_vertex(p[idx])



## a triangle facing n, both windings tried so it faces n
static func _tri2(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, code: float) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(Vector2(code, 0))
		st.add_vertex(v)


## a slim square bar from a to b (metal)
static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized() * r
	var v := ax.cross(u).normalized() * r
	var ring := [u + v, u - v, -u - v, -u + v]
	for i in 4:
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % 4]
		var n := (p0 + p1).normalized()
		_tri2(st, a + p0, a + p1, b + p1, n, col, 0.25)
		_tri2(st, a + p0, b + p1, b + p0, n, col, 0.25)

## module meshes, in the bay's frame: x along the wall, y up from the floor, +z out of the wall (wall face at z = 0)
static func _storefront_form(sname: String) -> int:
	# 0 heritage canvas, 1 straight-sided canvas, 2 slim contemporary metal.
	if sname in ["p_uz0","p_rs0","classic","p_rs1","p_gd0"]:
		return 0
	if sname in ["p_uz1","p_lf0","p_lf1","brick","p_bk0","p_tc0"]:
		return 1
	return 2


func _module(sname: String, module: String) -> Mesh:
	var key := sname + "|" + module
	if _mesh.has(key):
		return _mesh[key]
	var s := _photo_style(sname)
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
			# Preserve the photographed interior, while building the entrance in real
			# geometry. UV2 gives the dimensions of each bay to the glass shader.
			_shop_pane(st, Vector3(0, sh / 2 + 0.1, 0.03), bw, sh, bw, sh, 0.75)
			var dark := _lin("1e2124")
			var door_w := minf(1.48, bw * 0.54)
			var door_h := minf(2.4, sh - 0.37)
			var door_edge := door_w * 0.5
			var doorway_bottom := 0.10
			var door_cy := doorway_bottom + door_h * 0.5
			# The darker glass door panel sits in front of the display glass.
			_shop_pane(st, Vector3(0, door_cy, 0.062), door_w - 0.08, door_h - 0.08, bw, sh, 0.80)
			# Actual sign casing and projecting pilasters.
			_box(st, Vector3(0, gh-0.43, 0.235), Vector3(bw, 0.37, 0.18), dark, 0.35, false, false)
			_box(st, Vector3(0, sh + 0.17, 0.15), Vector3(bw + 0.36, 0.14, 0.3), dark, 0.25, false, false)
			for sx in [-1.0, 1.0]:
				_box(st, Vector3(sx * (bw / 2 + 0.04), sh / 2 + 0.1, 0.15), Vector3(0.18, sh + 0.02, 0.3), dark, 0.25, false, false)
				_box(st, Vector3(sx * door_edge, door_cy, 0.103), Vector3(0.065, door_h, 0.085), dark, 0.25, false, false)
				# Separate stone risers: the entrance no longer crosses a 46cm wall.
				var display_w := (bw - door_w) * 0.5
				var display_x: float = sx * (door_edge + display_w * 0.5)
				_box(st, Vector3(display_x, 0.33, 0.09), Vector3(display_w, 0.46, 0.14), _lin("3a3b3d"), 0.0, false, false)
				_box(st, Vector3(display_x, 0.58, 0.11), Vector3(display_w, 0.04, 0.18), _lin("8d9399"), 0.25, false, false)
				if display_w > 1.1:
					_box(st, Vector3(display_x, sh / 2 + 0.33, 0.07), Vector3(0.048, sh - 0.46, 0.06), dark, 0.25, false, false)
			_box(st, Vector3(0, sh - 0.35, 0.07), Vector3(bw, 0.052, 0.06), dark, 0.25, false, false)
			_box(st, Vector3(0, doorway_bottom + door_h, 0.105), Vector3(door_w + 0.065, 0.074, 0.085), dark, 0.25, false, false)
			_box(st, Vector3(0, doorway_bottom + 0.035, 0.10), Vector3(door_w, 0.075, 0.075), dark, 0.25, false, false)
			_box(st, Vector3(0, 0.035, 0.15), Vector3(door_w + 0.10, 0.07, 0.30), _lin("a9a9a4"), 0.25, false, false)
			var hardware := _lin("b8bab8")
			if door_w > 1.25:
				_box(st, Vector3(0, door_cy, 0.104), Vector3(0.065, door_h, 0.085), dark, 0.25, false, false)
				for side in [-1.0, 1.0]:
					_box(st, Vector3(side * 0.15, 1.04, 0.145), Vector3(0.032, 0.34, 0.035), hardware, 0.25, false, false)
			else:
				_box(st, Vector3(door_edge - 0.10, 1.04, 0.145), Vector3(0.036, 0.29, 0.035), hardware, 0.25, false, false)
			# awning: sloped canvas, its colour from the instance (code 0.9), with side cheeks, a scalloped
			# valance and two steel arms holding it out from the wall
			var form := _storefront_form(sname)
			var projection: float = [1.30,1.06,0.84][form]
			var rise: float = [0.55,0.40,0.16][form]
			var canopy_code := 0.88 if form == 2 else 0.9
			var a0 := Vector3(0, sh + rise, 0.0)
			var a1 := Vector3(0, sh + 0.05, projection)
			var hw := bw / 2.0
			var pts := [a0 + Vector3(-hw, 0, 0), a0 + Vector3(hw, 0, 0), a1 + Vector3(hw, 0, 0), a1 + Vector3(-hw, 0, 0)]
			var nrm: Vector3 = ((pts[1] as Vector3) - (pts[0] as Vector3)).cross((pts[3] as Vector3) - (pts[0] as Vector3)).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color.WHITE)
				st.set_normal(nrm)
				st.set_uv(Vector2(canopy_code, 0))
				st.add_vertex(pts[idx])
			# the underside, so it is not see-through from the pavement
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color(0.55, 0.55, 0.55))
				st.set_normal(-nrm)
				st.set_uv(Vector2(canopy_code, 0))
				st.add_vertex(pts[idx])
			for sx in [-1.0, 1.0]:
				var c0 := Vector3(sx * hw, sh + rise, 0.0)
				var c1 := Vector3(sx * hw, sh + 0.05, projection)
				var c2 := Vector3(sx * hw, sh - (0.2 if form!=2 else 0.035), projection)
				var c3 := Vector3(sx * hw, sh - (0.05 if form!=2 else -0.02), 0.0)
				_tri2(st, c0, c1, c2, Vector3(sx, 0, 0), Color.WHITE, canopy_code)
				_tri2(st, c0, c2, c3, Vector3(sx, 0, 0), Color.WHITE, canopy_code)
				# arm from the wall up to the awning's front bar
				_bar(st, Vector3(sx * (hw - 0.15), sh - 0.55, 0.02), Vector3(sx * (hw - 0.15), sh + 0.02, projection-0.04), 0.025, _lin("2a2d31"))
			_box(st, Vector3(0, sh + 0.03, projection), Vector3(bw, 0.05, 0.05), _lin("2a2d31"), 0.25, false, false)
			var nsc := maxi(4, int(bw / 0.42)) if form == 0 else 1
			var step := bw / nsc
			for i in nsc:
				var x0 := -hw + i * step
				var q0 := Vector3(x0, sh + 0.05, projection+0.01)
				var q1 := Vector3(x0 + step, sh + 0.05, projection+0.01)
				var q2 := Vector3(x0 + step, sh - (0.12 if form!=2 else 0.035), projection+0.01)
				var q3 := Vector3(x0 + step * 0.5, sh - 0.24, projection+0.01)
				var q4 := Vector3(x0, sh - (0.12 if form!=2 else 0.035), projection+0.01)
				var tris := [[q0,q1,q2],[q0,q2,q3],[q0,q3,q4]] if form==0 else [[q0,q1,q2],[q0,q2,q4]]
				for tri in tris:
					_tri2(st, tri[0], tri[1], tri[2], Vector3(0, 0, 1), Color.WHITE, canopy_code)
			# Recessed aluminium channel and narrow diffuser under the canopy.
			_box(st,Vector3(0,sh-0.025,projection-0.13),Vector3(hw*1.89,0.074,0.089),_lin("1f2529"),0.25)
			_box(st,Vector3(0,sh-0.062,projection-0.12),Vector3(hw*1.86,0.032,0.073),Color.WHITE,0.98)
			# a double-sided blade sign at one end, standing out from the wall above the awning
			var bx := hw - 0.35
			_box(st, Vector3(bx, sh + 1.0, 0.06), Vector3(0.14, 0.1, 0.12), _lin("2a2d31"), 0.25, false, false)
			_box(st, Vector3(bx, sh + 1.32, 0.42), Vector3(0.05, 0.05, 0.84), _lin("2a2d31"), 0.25, false, false)
			_box(st, Vector3(bx, sh + 0.98, 0.5), Vector3(0.1, 0.56, 0.62), Color.WHITE, 0.9, true, true)
			_box(st, Vector3(bx, sh + 0.98, 0.5), Vector3(0.12, 0.42, 0.48), Color(1, 1, 1), 0.98, true, true)
	var mesh := st.commit()
	_mesh[key] = mesh
	return mesh
