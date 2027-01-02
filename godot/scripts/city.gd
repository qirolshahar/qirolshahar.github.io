class_name City
extends Node3D
## Samarkand, street for street: the ground, kerbs, houses, trees and monuments as they were worked out in Blender from
## the open map, with the light of sun, sky and street lamps worked out there too (tools/samarkand). The notebook only has
## to show it: near fronts and trees are real shapes, far ones pictures.

const DIR := "res://models/samarkand/"
const SOUTH := "res://models/samarkand2/"      ## the quarter south of SEAM: its own shapes and its own worked-out light
const NORTH := "res://models/samarkand3/"      ## the way to the railway station: a strip along Boʻstonsaroy and Rudakiy streets
const PATCH := 240.0                           ## its picture of light is laid out in pieces of this size
const NORTH_X := -3360.0
const NORTH_Z := -4340.0
const SIDEWALK_H := 0.12
const ROAD_Y := 0.0
const X0 := -1200.0
const Z0 := -980.0
const X1 := 1340.0
const Z1 := 1800.0
const SEAM := 1120.0
const SEAM_WAS := 1200.0       ## the old sheet's pictures of light reach a little further than it does
const TO_SUN := Vector3(0.6862, 0.6293, 0.3649)
const FRONT_CELL := 80.0
const EDGES := 560.0          ## kerb stones are drawn to here (from the middle of a piece of 240 m)
const WIDE := 460.0           ## from here on the fronts come in large pieces
const TREE_CELL := 60.0
const TREES := ["plane0", "plane1", "plane2", "arch0", "arch1", "arch2", "elm0", "elm1", "mul0", "mul1", "pop0", "jun0", "pine0", "pine1", "hedge", "bush"]
## the houses that can be walked into, in their lots' own frame (x, z)
const HOUSE := {"bank": Rect2(-13, -11, 26, 22), "dealer": Rect2(-11.6, -15.1, 23.2, 13.2), "home": Rect2(-10.5, -7.2, 25, 14.4), "podyezd": Rect2(-11, -8, 22, 16),
	"shop": Rect2(-8.2, -6.2, 16.4, 12.4), "cafe": Rect2(-8.2, -6.2, 16.4, 12.4), "restaurant": Rect2(-8.2, -6.2, 16.4, 12.4), "clothes": Rect2(-8.2, -6.2, 16.4, 12.4)}
const TWIGS := {"plane": 0, "arch": 0, "elm": 1, "mul": 2, "hedge": 2, "bush": 1, "pine": 3, "pop": 4, "jun": 5}
const BARK := {"plane": Color(1.90, 2.65, 2.85), "arch": Color(1.90, 2.65, 2.85), "elm": Color(0.62, 0.55, 0.48), "mul": Color(0.60, 0.52, 0.44),
	"pop": Color(0.95, 0.93, 0.86), "pine": Color(0.62, 0.42, 0.30), "jun": Color(0.55, 0.45, 0.38)}

## the lie of the land, what lies where (0 land, 1 street, 2 pavement, 3 lawn, 4 house, 5 yard road) and how high it is
static var _h := PackedFloat32Array()
static var _hx := 0.0
static var _hz := 0.0
static var _hs := 20.0
static var _hn := 0
static var _hm := 0
static var _kind := PackedByteArray()
static var _up := PackedByteArray()
static var _floors: Array = []           ## the floors of the scanned places: {x0, z0, w, d, h}
static var _w := 0
static var _d := 0
static var roads: RoadNet = null       ## the streets, for whoever needs them
static var it: City = null             ## the city itself
static var _nh := PackedFloat32Array()   ## the land north of the border, down to the Qoradaryo: every 10 m
static var _nx := 0.0
static var _nz := 0.0
static var _nn := 0
static var _nm := 0
static var _rh := PackedFloat32Array()   ## the station road's own land, every 20 m, and what lies where on it (255: beyond its edge)
static var _rhx := 0.0
static var _rhz := 0.0
static var _rhn := 0
static var _rhm := 0
static var _rk := PackedByteArray()
static var _ru := PackedByteArray()
static var _rx := 0.0
static var _rz := 0.0
static var _rw := 0
static var _rd := 0
static var _rsun := PackedByteArray()
static var unders: Array[Under] = []     ## the streets that run below another one
static var ring := PackedVector2Array()  ## the strip's edge
static var pockets: Array = []           ## and the edges of the quarters its streets go round


## A street that dips under a crossroads (or, `up`, one that is led over a railway on a bridge; or a canal in its bed):
## its floor, metre by metre along its middle line, and which part of it has another level above or below it
class Under:
	var pts := PackedVector2Array()
	var cum := PackedFloat32Array()
	var y := PackedFloat32Array()
	var half := PackedFloat32Array()
	var deck := Vector2.ZERO             ## from .. to, metres along: under the bridge
	var open := Vector2.ZERO             ## from .. to: below the street's level at all
	var box := Rect2()
	const ROOM := 3.9                    ## who is less than this above the lower street's floor is on it, not on the bridge
	var water := false                   ## the canal
	var up := false                      ## a bridge: the ordinary ground lies below its deck
	const UNDER_DECK := 2.2              ## who is more than this below the bridge's street is under it
	var _way := Vector2.ZERO

	func _init(d: Dictionary) -> void:
		var p := PackedFloat32Array(d.p)
		for i in range(0, p.size(), 2):
			pts.append(Vector2(p[i], p[i + 1]))
		cum = PackedFloat32Array(d.s)
		y = PackedFloat32Array(d.y)
		half = PackedFloat32Array(d.hw)
		deck = Vector2(d.deck[0], d.deck[1])
		open = Vector2(d.open[0], d.open[1])
		up = int(d.get("up", 0)) == 1
		water = int(d.get("up", 0)) == 2
		_way = (pts[-1] - pts[0]) / pts[0].distance_squared_to(pts[-1])
		box = Rect2(pts[0], Vector2.ZERO)
		for i in pts.size():
			if cum[i] >= open.x and cum[i] <= open.y:
				box = box.expand(pts[i])
		box = box.grow(14.0)

	## x: metres along, y: metres to the left; far outside: INF
	func along(p: Vector2) -> Vector2:
		var i := clampi(int((p - pts[0]).dot(_way) * (pts.size() - 1)), 1, pts.size() - 2)
		for k in 8:
			var a := p.distance_squared_to(pts[i])
			if i > 1 and p.distance_squared_to(pts[i - 1]) < a:
				i -= 1
			elif i < pts.size() - 2 and p.distance_squared_to(pts[i + 1]) < a:
				i += 1
			else:
				break
		var t := (pts[i + 1] - pts[i - 1]).normalized()
		var v := p - pts[i]
		return Vector2(cum[i] + v.dot(t), v.dot(Vector2(-t.y, t.x)))

	func at(a: PackedFloat32Array, s: float) -> float:
		# (its points do not lie evenly: taken as if they did, whoever drove a ramp hung up to 25 cm over the asphalt)
		var i := clampi(int(s / cum[-1] * (cum.size() - 1)), 0, cum.size() - 2)
		while i > 0 and cum[i] > s:
			i -= 1
		while i < cum.size() - 2 and cum[i + 1] < s:
			i += 1
		return lerpf(a[i], a[i + 1], clampf((s - cum[i]) / maxf(cum[i + 1] - cum[i], 0.001), 0.0, 1.0))

	## the floor at a point for somebody at the height `near`; INF: the ordinary street
	func floor_at(p: Vector2, near: float) -> float:
		if not box.has_point(p):
			return INF
		var a := along(p)
		if a.x < open.x or a.x > open.y or absf(a.y) > at(half, a.x) + 0.45:
			return INF
		if a.x > deck.x and a.x < deck.y and (near < at(y, a.x) - UNDER_DECK if up else near > at(y, a.x) + ROOM):
			return INF
		return at(y, a.x)

	func roofed(p: Vector2, near: float) -> bool:
		return near < _ceiling(p)

	## under the bridge: how high the lower street's people reach at most; elsewhere -INF
	func _ceiling(p: Vector2) -> float:
		if not box.has_point(p):
			return -INF
		var a := along(p)
		return at(y, a.x) + (-UNDER_DECK if up else ROOM) if a.x > deck.x and a.x < deck.y and absf(a.y) < at(half, a.x) + 0.45 else -INF


var light := false
var net: RoadNet
var parking_spots: Array = []            ## [Vector3 position, yaw]
var spawn_point := Vector3.ZERO
var spawn_yaw := 0.0
var lamp_heads := PackedVector3Array()   ## where each street lamp's light is
var landmarks: Array = []                ## [name, Vector3] of the monuments and known places, for the map
var repair_spots: Array = []             ## on the street in front of each petrol station
var lots := {}                           ## kind -> {x, z, yaw, y, df, db, hw, lane}: the game's own buildings
var bus_stops: Array = []                ## Transform3D of every shelter (+Z faces the road)
var cafes: Array = []
var shop_fronts: Array = []              ## Transform3D of lit shop windows (+Z to the street)
var quarters: Quarters                 ## the rest of the real city, outside what is built street by street
var gates := {}                          ## "mountain", "crash": where the ways out begin, their -Z leads out
var relief = null                        ## (the old city's hills)
var mats := {}                           ## every material that shows worked-out light
var signals: Signals
var south := {}                          ## the same for the southern sheet
var _all: Array[ShaderMaterial] = []
var _told := {}                         ## what all of them were told last, for those that come later
var grass: CityGrass                          ## blades on the lawns, on stronger computers
var _night := 0.0
var _grounds: Array[ShaderMaterial] = []
var _cars_in := 0
static var _sun := PackedByteArray()      ## where the sun reaches the ground, every 2 m

## how far each thing is drawn (set_landscape_quality)
var near_fronts := 95.0
var mid_fronts := 230.0
var near_trees := 62.0
var near_props := 55.0
var near_life := 107.0
var far_props := 190.0

var _front_cells := {}                   ## cell -> {c: Vector2, near: [], mid: [], far: []}
var _tree_cells := {}
var _prop_cells := {}
var _life_cells := {}
var _roof_cells := {}
static var _eaves: Shader
var _wide: Array = []
var _card: ArrayMesh                      ## the sheet a far tree is drawn on
var _at := Vector2(1e9, 1e9)
var _t := 0.0


# ---------------------------------------------------------------- the lie of the land
static func _load_land(d: Dictionary) -> void:
	_h = d.h
	_hx = d.land.x0
	_hz = d.land.z0
	_hs = d.land.step
	_hn = int(d.land.nx)
	_hm = int(d.land.nz)
	_kind = d.kind
	_up = d.up
	_floors = d.get("floors", [])
	_w = int(X1 - X0)
	_d = int(Z1 - Z0)
	var n: Dictionary = d.get("north", {})
	unders.clear()
	ring.clear()
	pockets.clear()
	_rw = 0
	if n.is_empty():
		return
	_rh = n.h
	_rhx = n.x0
	_rhz = n.z0
	_rhn = int(n.nx)
	_rhm = int(n.nz)
	_rk = n.kind
	_ru = n.up
	_rx = n.kx
	_rz = n.kz
	_rw = int(n.w)
	_rd = int(n.d)
	for u: Dictionary in n.unders:
		unders.append(Under.new(u))
	for i in range(0, n.ring.size(), 2):
		ring.append(Vector2(n.ring[i], n.ring[i + 1]))
	for q in n.get("pockets", []):
		var h := PackedVector2Array()
		for i in range(0, q.size(), 2):
			h.append(Vector2(q[i], q[i + 1]))
		pockets.append(h)


## is this on the strip along the station road?
static func north(x: float, z: float) -> bool:
	if z >= Z0 or _rw == 0:
		return false
	var i := int(x - _rx)
	var j := int(z - _rz)
	return x >= _rx and z >= _rz and i < _rw and j < _rd and _rk[j * _rw + i] != 255


## under a bridge, on the lower street?
static func roofed(p: Vector3) -> bool:
	if p.z >= Z0:
		return false
	for u in unders:
		if u.roofed(Vector2(p.x, p.z), p.y):
			return true
	return false


## on a bridge, with another street below?
static func over(p: Vector3) -> bool:
	if p.z >= Z0:
		return false
	for u in unders:
		var c := u._ceiling(Vector2(p.x, p.z))
		if c > -INF and p.y >= c:
			return true
	return false


static func _tri(h: PackedFloat32Array, n: int, m: int, u: float, v: float) -> float:
	u = clampf(u, 0.0, n - 1.001)
	v = clampf(v, 0.0, m - 1.001)
	var i := int(u)
	var j := int(v)
	u -= i
	v -= j
	var k := j * n + i
	if u + v < 1.0:
		var a := h[k]
		return a + (h[k + 1] - a) * u + (h[k + n] - a) * v
	var b := h[k + n + 1]
	return b + (h[k + n] - b) * (1.0 - u) + (h[k + 1] - b) * (1.0 - v)


## the street level at a point; near: the height of whoever asks (two streets lie one above the other in places, without it
## the upper one is meant)
## Shirin's plateau: its streets lie level (u and v of its plan from x and z, and how high), once it is built
static var shirin := PackedFloat32Array()


## on Shirin's streets and walks
static func in_shirin(x: float, z: float) -> bool:
	if z > -4800.0 or shirin.is_empty():
		return false
	var u := shirin[0] * x + shirin[1] * z + shirin[2]
	var v := shirin[3] * x + shirin[4] * z + shirin[5]
	return u > -558.0 and u < 1702.0 and v > 340.0 and v < 1222.0


static func hy(x: float, z: float, near := INF) -> float:
	if _hn == 0:
		return 0.0
	if z < -4800.0 and in_shirin(x, z):
		return shirin[6]
	if z < Z0 and north(x, z):
		for u in unders:
			var y := u.floor_at(Vector2(x, z), near)
			if y < INF:
				return y
		return _tri(_rh, _rhn, _rhm, (x - _rhx) / 20.0, (z - _rhz) / 20.0)
	if z < Z0 and Quarters.here(x, z):
		return Quarters.height(x, z)
	if z < Z0 and _nn > 0:
		var a := (x - _nx) / 10.0
		var b := (z - _nz) / 10.0
		if a >= 0.0 and b >= 0.0 and a < _nn - 1 and b < _nm - 1:
			var n := int(b) * _nn + int(a)
			a -= int(a)
			b -= int(b)
			return lerpf(lerpf(_nh[n], _nh[n + 1], a), lerpf(_nh[n + _nn], _nh[n + _nn + 1], a), b)
	if (x <= X0 or x >= X1 or z >= Z1) and Quarters.here(x, z):
		return Quarters.height(x, z)
	return _tri(_h, _hn, _hm, (x - _hx) / _hs, (z - _hz) / _hs)


static func kind_at(x: float, z: float) -> int:
	if z < Z0:
		return _rk[int(z - _rz) * _rw + int(x - _rx)] if north(x, z) else 0
	var i := int(x - X0)
	var j := int(z - Z0)
	return _kind[j * _w + i] if i >= 0 and j >= 0 and i < _w and j < _d and not _kind.is_empty() else 0


## in the town or in the quarters round it: wherever its streets go
static func streets(x: float, z: float) -> bool:
	return inside(x, z) or Quarters.here(x, z)


static func inside(x: float, z: float, m := 0.0) -> bool:
	if x > X0 + m and x < X1 - m and z > Z0 + m and z < Z1 - m:
		return true
	if z > Z0 + m or _rw == 0:
		return false
	return _in(x, z) if m == 0.0 else _in(x - m, z) and _in(x + m, z) and _in(x, z - m) and _in(x, z + m)


static func _in(x: float, z: float) -> bool:
	return north(x, z) if z < Z0 else x > X0 and x < X1 and z < Z1


## the ground's rise per metre along x and along z at a point
static func slope_at(x: float, z: float, near := INF) -> Vector2:
	return Vector2(hy(x + 1.0, z, near) - hy(x - 1.0, z, near), hy(x, z + 1.0, near) - hy(x, z - 1.0, near)) * 0.5


## a shear that lays anything flat onto the tilted ground at a point (its verticals stay vertical)
static func ground_basis(x: float, z: float, near := INF) -> Basis:
	var s := slope_at(x, z, near)
	return Basis(Vector3(1, s.x, 0), Vector3(0, 1, 0), Vector3(0, s.y, 1))


static func on_ground(xf: Transform3D) -> Transform3D:
	var o := xf.origin
	return Transform3D(ground_basis(o.x, o.z) * xf.basis, o + Vector3(0, hy(o.x, o.z), 0))


## how far up the ground is under a point
static func rise(p: Vector3) -> float:
	return hy(p.x, p.z)


static func lift(p: Vector3) -> Vector3:
	return p + Vector3(0, rise(p), 0)


static func lift_xf(xf: Transform3D) -> Transform3D:
	return Transform3D(xf.basis, lift(xf.origin))


static func level_range(x0: float, z0: float, x1: float, z1: float) -> Vector2:
	var a := hy(x0, z0)
	var b := hy(x1, z0)
	var c := hy(x0, z1)
	var d := hy(x1, z1)
	return Vector2(minf(minf(a, b), minf(c, d)), maxf(maxf(a, b), maxf(c, d)))


static func on_pavement(x: float, z: float) -> bool:
	return kind_at(x, z) in [2, 3]


## the ground a walker stands on: pavement, lawn or street
static func walk_y(x: float, z: float, near := INF) -> float:
	if Quarters.here(x, z):
		return Quarters.walk(x, z)
	if z < Z0:
		if in_shirin(x, z):
			return shirin[6] + 0.14
		if not north(x, z):
			return MountainRoad.ground(x, z)
		var y1 := _on_floor(x, z)
		if y1 > -900.0:
			return y1
		var y0 := hy(x, z, near)
		return y0 if near < y0 - 3.0 or _below(x, z, near) else y0 + _ru[int(z - _rz) * _rw + int(x - _rx)] * 0.01
	var y2 := _on_floor(x, z)
	if y2 > -900.0:
		return y2
	var i := int(x - X0)
	var j := int(z - Z0)
	var u := 0.0
	if i >= 0 and j >= 0 and i < _w and j < _d and not _up.is_empty():
		u = _up[j * _w + i] * 0.01
	return hy(x, z) + u


## the paving of the old monuments and the station's steps; -999: none here
static func _on_floor(x: float, z: float) -> float:
	for f: Dictionary in _floors:
		var fx := x - float(f.x0)
		var fz := z - float(f.z0)
		if fx >= 0.0 and fz >= 0.0 and fx < float(f.w) and fz < float(f.d):
			var y: float = f.h[int(fz) * int(f.w) + int(fx)]
			if y > -900.0:
				return y
	return -999.0


static func _below(x: float, z: float, near: float) -> bool:
	for u in unders:
		if u.floor_at(Vector2(x, z), near) < INF:
			return true
	return false


static func _chunk(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / 90.0), floori(pos.z / 90.0))


## where one of the game's own buildings stands: its middle at the level of its yard, +Z to the street
func lot_xf(kind: String) -> Transform3D:
	var l: Dictionary = lots.get(kind, {})
	if l.is_empty():
		return Transform3D()
	return Transform3D(Basis(Vector3.UP, float(l.yaw)), Vector3(l.x, l.y, l.z))


# ---------------------------------------------------------------- building
static func _res(n: String, dir := DIR) -> SamData:
	return load(dir + n + ".res") as SamData


static func _tex(n: String, dir := DIR) -> Texture:
	return load(dir + n + ".webp") as Texture


func _mat(shader: String, args := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sam_%s.gdshader" % shader)
	for k in args:
		m.set_shader_parameter(k, args[k])
	for k in _told:
		m.set_shader_parameter(k, _told[k])
	_all.append(m)
	return m


## The same shader, drawn from below too: the eaves of a roof have boards underneath, not sky.
func _both_sides(from: Shader) -> Shader:
	if _eaves == null:
		_eaves = Shader.new()
		_eaves.code = from.code.replace("render_mode unshaded, shadows_disabled;", "render_mode unshaded, shadows_disabled, cull_disabled;")
	return _eaves


func build() -> void:
	name = "City"
	var nd := _res("net").more
	_load_land(nd)
	Quarters.load_land()
	nd = Quarters.with_streets(nd)
	net = RoadNet.new()
	net.setup(nd)
	roads = net
	it = self
	_tick("land")
	_make_materials()
	_tick("materials")
	_build_city(DIR, mats)
	_build_city(SOUTH, south)
	_build_city(NORTH, {})
	_tick("city")
	_build_solid(DIR)
	_build_solid(SOUTH)
	_build_solid(NORTH)
	_build_own()
	_tick("solid")
	_build_trees(nd)
	_tick("trees")
	_build_props(nd)
	_tick("props")
	_build_monuments(nd)
	_build_signs(DIR)
	_build_signs(SOUTH)
	_build_signs(NORTH)
	_tick("monuments")
	_places(nd)
	_tick("places")
	_build_rim(nd)
	_tick("rim")
	quarters = Quarters.new()
	add_child(quarters)
	quarters.setup(self, nd)
	_tick("quarters")
	grass = CityGrass.new()
	grass.setup(self)
	add_child(grass)
	set_landscape_quality(2)


var _clock := Time.get_ticks_msec()


func _tick(what: String) -> void:
	if OS.get_environment("MEMLOG") == "2":
		Phone.mem("  " + what)
	if OS.get_environment("SAM_TIME") != "":
		print("CITY ", what, " ", Time.get_ticks_msec() - _clock, " ms")
	_clock = Time.get_ticks_msec()


func _make_materials() -> void:
	mats = _sheet(DIR, Vector4(X0, Z0, X1 - X0, SEAM_WAS - Z0))
	south = _sheet(SOUTH, Vector4(X0, SEAM, X1 - X0, Z1 - SEAM))
	_grounds = [mats.ground, mats.paint, south.ground, south.paint]
	_make_patches()
	mats.jet = _mat("jet", {"noise": _tex("noise")})
	# cars at the kerb and the shade under everything that moves lie on both sheets
	var both := {"sun_map": _tex("l_sun"), "amb_map": _tex("l_amb"), "sun_south": _tex("l_sun", SOUTH), "amb_south": _tex("l_amb", SOUTH),
		"area": Vector4(X0, Z0, X1 - X0, SEAM_WAS - Z0), "area_south": Vector4(X0, SEAM, X1 - X0, Z1 - SEAM),
		"sun_north": _tex("l_sun", NORTH), "amb_north": _tex("l_amb", NORTH), "patches": _patch_table(), "area_north": Vector4(NORTH_X, NORTH_Z, _pn.x, _pn.y)}
	var line := []
	var wide := []
	for u in unders:
		if u.water:
			continue                                 # (nobody walks below the canal's bridge)
		var a := u.pts[u.pts.size() - 1]
		var b := a
		for i in u.pts.size():
			if u.cum[i] >= u.deck.x and a == b:
				a = u.pts[i]
			if u.cum[i] <= u.deck.y:
				b = u.pts[i]
			else:
				break
		line.append(Vector4(a.x, a.y, b.x, b.y))
		wide.append(Vector4(u.half[0] + 0.5, u.at(u.y, (u.deck.x + u.deck.y) * 0.5) + (-Under.UNDER_DECK if u.up else Under.ROOM), 0, 0))
	both.deck_line = line
	both.deck_size = wide
	mats.shade = _mat("shade", both)
	mats.shade.render_priority = 1
	mats.kerb = _mat("kerb", both)
	if FileAccess.file_exists(DIR + "sun.dat"):
		_sun = FileAccess.get_file_as_bytes(DIR + "sun.dat").decompress(int((X1 - X0) * (Z1 - Z0) / 4.0), FileAccess.COMPRESSION_DEFLATE)
	if _rw > 0 and FileAccess.file_exists(NORTH + "sun.dat"):
		_rsun = FileAccess.get_file_as_bytes(NORTH + "sun.dat").decompress((_rw / 2) * (_rd / 2), FileAccess.COMPRESSION_DEFLATE)


## The station road is a narrow strip across a large piece of map: its pictures of light are cut into pieces of 240 m, each
## no larger than the strip is there, laid side by side. Every piece has materials of its own.
var _patches := {}                       ## piece -> its materials
var _pn := Vector2i(15, 12)
var _patch_area := {}

func _make_patches() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NORTH + "patches.json"))
	for q: Dictionary in j.pieces:
		var k := Vector2i(int(q.i), int(q.j))
		_patch_area[k] = Vector4(q.x, q.z, j.size[0], j.size[1])
		_pn = Vector2i(maxi(_pn.x, k.x + 1), maxi(_pn.y, k.y + 1))
		if _patches.is_empty():
			var t := _tex("l_sun", NORTH)
			# (a phone's pictures are smaller, in the same shape)
			if absf(t.get_width() * j.size[1] / (t.get_height() * j.size[0]) - 1.0) > 0.004 or not Phone.on() and absf(t.get_width() * 0.4 - j.size[0]) > 1.0:
				push_error("the station road's light and the table of its pieces (patches.json) are not of the same making")
		_patches[k] = _sheet(NORTH, _patch_area[k])
		_grounds.append_array([_patches[k].ground, _patches[k].paint])


func _patch_table() -> ImageTexture:
	var im := Image.create(_pn.x, _pn.y, false, Image.FORMAT_RGBAF)
	for k: Vector2i in _patch_area:
		var a: Vector4 = _patch_area[k]
		im.set_pixelv(k, Color(a.x, a.y, a.z, a.w))
	return ImageTexture.create_from_image(im)


## the materials of the piece at a place (of the nearest one, at the strip's edge)
func _patch_at(x: float, z: float) -> Dictionary:
	var k := Vector2i(floori((x - NORTH_X) / PATCH), floori((z - NORTH_Z) / PATCH))
	if not _patches.has(k):
		var best := 1e9
		for q: Vector2i in _patches:
			var d := Vector2(q).distance_squared_to(Vector2(k))
			if d < best:
				best = d
				k = q
	return _patches[k]


## the materials of one sheet; area: which piece of the map its pictures of light cover
func _sheet(dir: String, area: Vector4) -> Dictionary:
	var sun := _tex("l_sun", dir)
	var amb := _tex("l_amb", dir)
	var noise := _tex("noise")
	var size := PackedFloat32Array(JSON.parse_string(FileAccess.get_file_as_string(DIR + "ground.json")))
	size.resize(26)
	var o := {}
	var g := {"tex": _tex("ground"), "sun_map": sun, "amb_map": amb, "noise": noise, "size": size, "area": area, "edge_map": load(dir + "l_edge.png")}
	o.ground = _mat("ground", g)
	o.paint = _mat("paint", {"sun_map": sun, "amb_map": amb, "noise": noise, "area": area})
	o.paint.render_priority = -1
	g.roof = true
	g.sun_map = _tex("l_rsun", dir)
	g.amb_map = _tex("l_ramb", dir)
	o.roof = _mat("ground", g)
	o.roof.shader = _both_sides(o.roof.shader)
	o.wall = _mat("wall", {"front": _tex("front"), "wall_light": _tex("l_wall", dir), "wall_lamp": _tex("l_wallamp", dir)})
	_glaze(o.wall)
	var sizes := PackedVector2Array()
	var behind := PackedVector2Array()
	for front: Dictionary in _glass().values():        # (in the order of the pictures)
		sizes.append(Vector2(front.size[0], front.size[1]))
		behind.append(Vector2(front.room[0], front.room[1]))
	o.wall.set_shader_parameter("tile_m", sizes)
	o.wall.set_shader_parameter("tile_room", behind)
	_trim(o.wall)
	o.prop = _mat("prop", {"sun_map": sun, "amb_map": amb, "signs": _tex("signs"), "goods": _tex("goods"), "stop_art": load("res://models/bekat/bekat.png"), "area": area})
	return o


## what in the fronts is not painted as the wall is: doors, frames, pipes, signs
func _trim(m: ShaderMaterial) -> void:
	var l: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "trim.json"))
	m.set_shader_parameter("trim", _tex("trim"))
	m.set_shader_parameter("door_l", PackedFloat32Array(l.door))
	m.set_shader_parameter("frame_l", PackedFloat32Array(l.frame))


## the materials for what stands at z
func _sheet_at(x: float, z: float) -> Dictionary:
	return south if z > SEAM else mats if z > Z0 else _patch_at(x, z)


func _mesh(parent: Node3D, m: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.set_meta("keep", true)
	parent.add_child(mi)
	return mi


static func _group(m: Mesh, buf: PackedFloat32Array, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = n
	mm.buffer = buf
	return mm


## many of one shape
func _many(parent: Node3D, m: Mesh, buf: PackedFloat32Array, n: int, at: Vector3, mat: Material) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _group(m, buf, n)
	mi.position = at
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.set_meta("keep", true)
	parent.add_child(mi)
	return mi


## Many of one shape that are seen from near by only: no more than what it takes to make them, until their cell comes near
## (see _set_cell). The whole town has over 70000 of these. A graphics driver gives out a limited number of places (v158: the
## strong renderer stopped there), and 70000 objects that merely wait took 400 MB (v166: phones closed the game for it).
class Bunch extends RefCounted:
	var parent: Node3D
	var mesh: Mesh
	var buf: PackedFloat32Array
	var n := 0
	var at := Vector3.ZERO
	var mat: Material
	var node: MultiMeshInstance3D            ## there only while it can be seen


func _asleep(parent: Node3D, m: Mesh, buf: PackedFloat32Array, n: int, at: Vector3, mat: Material) -> Bunch:
	var b := Bunch.new()
	b.parent = parent
	b.mesh = m
	b.buf = buf
	b.n = n
	b.at = at
	b.mat = mat
	return b


func _show(o: Object, on: bool) -> void:
	if o is Bunch:
		var b := o as Bunch
		if on == (b.node != null):
			return
		if on:
			b.node = _many(b.parent, b.mesh, b.buf, b.n, b.at, b.mat)
		else:
			b.node.queue_free()
			b.node = null
	else:
		(o as Node3D).visible = on


## one of a group somewhere else: now, and when the group wakes the next time
func _move_one(o: Object, i: int, to: Transform3D) -> void:
	var mi := o as MultiMeshInstance3D
	if o is Bunch:
		var b := o as Bunch
		for k in 3:
			b.buf[i * 20 + k * 4] = to.basis.x[k]
			b.buf[i * 20 + k * 4 + 1] = to.basis.y[k]
			b.buf[i * 20 + k * 4 + 2] = to.basis.z[k]
			b.buf[i * 20 + k * 4 + 3] = to.origin[k]
		mi = b.node
	if mi and mi.multimesh:
		mi.multimesh.set_instance_transform(i, to)


func _cell(d: Dictionary, x: float, z: float, size: float) -> Dictionary:
	var k := Vector2i(floori((x - X0) / size), floori((z - Z0) / size))
	if not d.has(k):
		d[k] = {"c": Vector2(X0 + (k.x + 0.5) * size, Z0 + (k.y + 0.5) * size), "near": [], "mid": [], "far": [], "is": -1}
	return d[k]


func _build_city(dir: String, on: Dictionary) -> void:
	var cut := Phone.on() and FileAccess.file_exists(dir + "cells/list.json")
	var r := _res("city", dir + "cells/" if cut else dir)
	var root := Node3D.new()
	root.name = "Streets" if dir == DIR else "StreetsSouth" if dir == SOUTH else "StreetsNorth"
	add_child(root)
	if cut:
		_cut_up(dir, root, on)
	else:
		_put(root, r, dir, on)
	var fronts: Array = []
	var ids := ImageTexture.create_from_image(r.ids)
	var glass := _glass()
	for i in r.fronts.size():
		var m := _mat("front", {"front": _tex("front"), "frontn": _tex("frontn"), "mask": _tex("mask"), "wall_light": _tex("l_wall", dir),
			"wall_lamp": _tex("l_wallamp", dir), "ids": ids, "tile": i})
		_glaze(m)
		_trim(m)
		var g: Dictionary = glass.get(r.fronts[i], {"size": [8.0, 3.6], "foot": 0, "room": [0, 3], "shop": 2.0})
		m.set_shader_parameter("metres", Vector2(g.size[0], g.size[1]))
		m.set_shader_parameter("foot", float(g.foot))
		m.set_shader_parameter("room", Vector2(g.room[0], g.room[1]))
		m.set_shader_parameter("shop", float(g.shop))
		fronts.append(m)
	if dir != NORTH:
		on.fronts = fronts
	for i in r.unit_front.size():
		var f := r.unit_front[i]
		var o := r.unit_origin[i]
		var c := _cell(_front_cells, o.x, o.z, FRONT_CELL)
		for lod in 2:
			var m: Mesh = r.shapes.get("%s_%d" % [r.fronts[f], lod], r.shapes.get("%s_0" % r.fronts[f]))
			if m == null:
				continue
			(c.near if lod == 0 else c.mid).append(_asleep(root, m, r.unit_buffer[i], r.unit_count[i], o, fronts[f]))


## what stands in every front: its size in metres, whether it stands on the ground, which rooms lie behind its shop windows
static func _glass() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + "panes.json"))


## the windows' own pictures: where they are, the rooms behind them, the street that they mirror
func _glaze(m: ShaderMaterial) -> void:
	for k in ["noise", "panes", "behind", "ring"]:
		m.set_shader_parameter(k, _tex(k))


## the streets, roofs and fronts themselves: all of them, or those of one tract (t)
func _put(root: Node3D, r: SamData, dir: String, on: Dictionary, t: Tract = null) -> void:
	var pieces: Array = []                    # the fronts as pictures, in cells of 80 m
	var wide: Array = []                      # and in pieces of 240 m, for the distance
	for i in r.meshes.size():
		var k := r.kinds[i]
		var o := r.origins[i]
		if k == "life":
			_put_life(root, r.meshes[i], o, t)
			continue
		if dir == NORTH:
			on = _patch_at(o.x, o.z)
		var mi := _mesh(root, r.meshes[i], o, on.wall if k in ["wall", "street", "streets"] else on.ground if k == "edge" else on[k])
		if t:
			t.nodes.append(mi)
		if k == "street":
			var c := _cell(_front_cells, o.x, o.z, FRONT_CELL)
			c.far.append(mi)
			pieces.append([mi, c])
			mi.visible = c.is == 2
			if t:
				t.links.append([c.far, mi])
		elif k == "streets":
			mi.visible = false
			wide.append({"c": Vector2(o.x, o.z), "mi": mi, "of": [], "away": false})
		elif k == "edge":
			mi.visibility_range_end = EDGES
		elif k == "paint":
			mi.visibility_range_end = 300.0      # (from the middle of a piece of 240 m: the paint itself fades at 170)
	for q: Dictionary in wide:
		for f: Array in pieces:
			var o: Vector3 = (f[0] as Node3D).position
			if absf(o.x - q.c.x) < 120.0 and absf(o.z - q.c.y) < 120.0:
				q.of.append(f)
	_wide.append_array(wide)
	if t:
		t.wide = wide


# ---------------------------------------------------------------- phones: the town in tracts
## v166: a phone closes a game that takes too much memory. It holds the streets, roofs, fronts, kerbs, street life and solid ground
## of the tracts (240 m) round the eye only, each from a file of its own (tools/phone_cells.gd); the computer holds them all.
const TRACT_IN := 690.0        ## metres from the eye to the tract's edge at which it is fetched (the phone draws to 650 m)
const TRACT_OUT := 800.0       ## and at which it is let go
const SOLID_IN := 420.0        ## the same for what is stood on and run into
const SOLID_OUT := 560.0

class Tract:
	var dir := ""
	var file := ""
	var box := Rect2()
	var root: Node3D
	var on := {}
	var drawn := 0                 ## 0: not here, 1: asked for, 2: stands
	var solid := 0
	var d := 1e9                   ## metres from the eye
	var nodes: Array[Node] = []
	var links: Array = []          ## [the list of a cell, what the tract put in it]
	var wide: Array = []
	var bodies: Array[Node] = []

var _tracts: Array[Tract] = []
var stay := false                        ## no tract comes or goes for now


func _cut_up(dir: String, root: Node3D, on: Dictionary) -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "cells/list.json"))
	for i in j.tracts.size():
		var b: Array = j.tracts[i]
		var t := Tract.new()
		t.dir = dir
		t.file = dir + "cells/%d" % i
		t.box = Rect2(b[0], b[1], b[2] - b[0], b[3] - b[1])
		t.root = root
		t.on = on
		_tracts.append(t)


## the tracts round p come, the nearest first, one a frame; far ones go. `now`: all that are wanted at once (the start, a picture)
func stream(p: Vector2, now := false) -> void:
	var want: Array[Tract] = []
	_reading = 0
	for t in _tracts:
		t.d = (p - p.clamp(t.box.position, t.box.end)).length()
		if t.d > TRACT_OUT and t.drawn == 2:
			_drop_tract(t)
		if t.d > SOLID_OUT and t.solid == 2:
			for b in t.bodies:
				b.queue_free()
			t.bodies.clear()
			t.solid = 0
		_reading += int(t.drawn == 1) + int(t.solid == 1)
		if t.drawn == 1 or t.solid == 1 or t.drawn == 0 and t.d < TRACT_IN or t.solid == 0 and t.d < SOLID_IN:
			want.append(t)
	if want.is_empty():
		return
	want.sort_custom(func(a: Tract, b: Tract) -> bool: return a.d < b.d)
	var put := false
	for t in want:
		var here := now or t.d < 60.0          # (the eye is there already: after a jump across the town)
		if (t.solid == 1 or t.solid == 0 and t.d < SOLID_IN) and (here or not put):
			var r := _fetch(t, "_solid", here, "solid")
			if r:
				t.solid = 2
				t.bodies = _put_solid(r, t.dir)
				put = true
		if (t.drawn == 1 or t.drawn == 0 and t.d < TRACT_IN) and (here or not put):
			var r := _fetch(t, "", here, "drawn")
			if r:
				t.drawn = 2
				_put(t.root, r, t.dir, t.on, t)
				_at = Vector2(1e9, 1e9)
				put = true
		if put and not now and t.d > 60.0:
			return


## what a tract's file holds, once it is read (beside the game, unless it is needed at once)
var _reading := 0                         ## how many files are on their way

func _fetch(t: Tract, what: String, here: bool, state: String) -> SamData:
	var path := t.file + what + ".res"
	if t.get(state) == 0:
		if here:
			return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SamData
		if _reading < 4:
			_reading += 1
			ResourceLoader.load_threaded_request(path, "", false, ResourceLoader.CACHE_MODE_IGNORE)
			t.set(state, 1)
		return null
	if not here and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null
	return ResourceLoader.load_threaded_get(path) as SamData


func _drop_tract(t: Tract) -> void:
	for l: Array in t.links:
		(l[0] as Array).erase(l[1])
	for q: Dictionary in t.wide:
		_wide.erase(q)
	for n in t.nodes:
		n.queue_free()
	t.links.clear()
	t.wide.clear()
	t.nodes.clear()
	t.drawn = 0


func _build_solid(dir: String) -> void:
	if not _tracts.is_empty():
		return
	_put_solid(_res("solid", dir), dir)


func _put_solid(r: SamData, dir: String) -> Array[Node]:
	var out: Array[Node] = []
	for i in r.faces.size():
		var b := StaticBody3D.new()
		b.name = "%s%s%d" % ["" if dir == DIR else "s" if dir == SOUTH else "n", r.kinds[i], i]
		b.position = r.origins[i]
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = r.kinds[i] == "walls"
		sh.set_faces(r.faces[i])
		var cs := CollisionShape3D.new()
		cs.shape = sh
		b.add_child(cs)
		add_child(b)
		out.append(b)
	return out


## the two streets that run below the crossroads, the bridges over the canal and the railway, the railway station
func _build_own() -> void:
	var r := _res("own", NORTH)
	var root := Node3D.new()
	root.name = "Unders"
	add_child(root)
	for i in r.meshes.size():
		if r.kinds[i].ends_with("_net"):              # cast lattice: seen through, solid all the same
			var ln := _mat("net", {"lattice": load(NORTH + "lattice.webp"), "light_map": _tex("own_" + r.kinds[i], NORTH), "noise": _tex("noise")})
			_mesh(root, r.meshes[i], r.origins[i], ln).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var m := _mat("own", {"stuff": load("res://models/shirin/stuff.webp"), "tex": _tex("ground"), "size": mats.ground.get_shader_parameter("size"), "noise": _tex("noise"), "light_map": _tex("own_" + r.kinds[i], NORTH), "burns": 1.0 if r.kinds[i] in ["rudakiy", "gagarin"] else 0.0})
		_grounds.append(m)
		_mesh(root, r.meshes[i], r.origins[i], m)
		var b := StaticBody3D.new()
		b.name = "Own_" + r.kinds[i]
		b.position = r.origins[i]
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(r.faces[i])
		var cs := CollisionShape3D.new()
		cs.shape = sh
		b.add_child(cs)
		root.add_child(b)
		if r.kinds[i] in ["station", "motrid"]:
			for p: Vector3 in r.more.at[i].lamps:
				lamp_heads.append(p)


func _build_trees(nd: Dictionary) -> void:
	var r := _res("trees")
	var a: PackedFloat32Array = nd.trees
	var root := Node3D.new()
	root.name = "Trees"
	add_child(root)
	var leaf := {}
	var wood := {}
	var wood_s := {}
	var twigs := _tex("twigs")
	for k: String in TWIGS:
		leaf[k] = _mat("leaf", {"twigs": twigs, "kind": TWIGS[k]})
		if BARK.has(k):
			wood[k] = _wood(k, DIR, mats)
			wood_s[k] = _wood(k, SOUTH, south)
	mats.leaf = leaf
	mats.wood = wood
	south.wood = wood_s
	var fj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "far.json"))
	var fat := PackedVector4Array()
	var fbox := PackedVector2Array()
	for q: Array in fj.at:
		fat.append(Vector4(q[0], q[1], q[2], q[3]))
	for q: Array in fj.box:
		fbox.append(Vector2(q[0], q[1]))
	var bark := PackedVector3Array()
	for n: String in TREES:
		var c: Color = BARK.get(n.rstrip("012"), Color.BLACK)
		bark.append(Vector3(c.r, c.g * 0.69, c.b * 0.48) / 3.0)          # (bark.webp's own hue, and the picture holds it threefold)
	mats.far = _mat("far", {"views": _tex("far"), "view_light": _tex("far_light"), "first_at": fat, "frame_box": fbox, "wood": bark})
	var near := {}
	var far := {}
	var bodies := {}
	var shapes := {}
	var wide := PackedFloat32Array()                 # how far each kind's crown reaches
	for n: String in TREES:
		var lm: Mesh = r.shapes.get(n + "_leaf")
		wide.append(0.0 if lm == null or n == "hedge" else maxf(lm.get_aabb().size.x, lm.get_aabb().size.z) * 0.5)
	var houses := []
	for l: Dictionary in nd.lots:
		if HOUSE.has(l.kind):
			houses.append([Transform3D(Basis(Vector3.UP, float(l.yaw)), Vector3(l.x, 0, l.z)).affine_inverse(), HOUSE[l.kind]])
	for i in range(0, a.size(), 13):
		var v := int(a[i])
		var x := a[i + 1]
		var y := a[i + 2]
		var z := a[i + 3]
		if wide[v] * a[i + 5] > 0.0 and _in_house(houses, x, z, wide[v] * a[i + 5] * 0.8):
			continue                                 # (its crown would hang in a room)
		var cx := floori((x - X0) / TREE_CELL)
		var cz := floori((z - Z0) / TREE_CELL)
		var key := Vector3i(cx, cz, v)
		var o := Vector3(X0 + (cx + 0.5) * TREE_CELL, 0, Z0 + (cz + 0.5) * TREE_CELL)
		if not near.has(key):
			near[key] = PackedFloat32Array()
		var c := cos(a[i + 4])
		var s := sin(a[i + 4])
		var sx := a[i + 5]
		near[key].append_array([c * sx, 0.0, s * sx, x - o.x, 0.0, a[i + 6], 0.0, y, -s * sx, 0.0, c * sx, z - o.z,
			1.0, 1.0, 1.0, 1.0, a[i + 7], a[i + 8], a[i + 9], a[i + 10]])
		if v == 14:
			continue
		var fk := Vector2i(floori((x - X0) / 240.0), floori((z - Z0) / 240.0))
		if not far.has(fk):
			far[fk] = PackedFloat32Array()
		var fo := Vector3(X0 + (fk.x + 0.5) * 240.0, 0, Z0 + (fk.y + 0.5) * 240.0)
		far[fk].append_array(far_tree(v, Vector3(x - fo.x, y, z - fo.z), a[i + 4], Vector2(sx, a[i + 6]), a[i + 8], a[i + 9], a[i + 10], _trunk_sun(x, z), 0.0 if v >= 11 else 1.35))
		var rad := snappedf(clampf(0.22 * sx * (1.25 if v < 6 else 1.0), 0.1, 0.42), 0.04)
		if not shapes.has(rad):
			var cy := CylinderShape3D.new()
			cy.radius = rad
			cy.height = 3.0
			shapes[rad] = cy
		_solid_at(bodies, shapes[rad], Vector3(x, y + 1.4, z))
		_post(x, z, rad)
	_stand(bodies, "Trunks")
	for key: Vector3i in near:
		var kind: String = TREES[key.z].rstrip("012")
		var o := Vector3(X0 + (key.x + 0.5) * TREE_CELL, 0, Z0 + (key.y + 0.5) * TREE_CELL)
		var c := _cell(_tree_cells, o.x, o.z, TREE_CELL)
		var buf: PackedFloat32Array = near[key]
		for w in ["wood", "leaf"]:
			var m: Mesh = r.shapes.get("%s_%s" % [TREES[key.z], w])
			if m == null:
				continue
			c.near.append(_asleep(root, m, buf, buf.size() / 20, o, leaf[kind] if w == "leaf" else _wood_at(o.x, o.z)[kind]))
	_card = ArrayMesh.new()
	var q := []
	q.resize(Mesh.ARRAY_MAX)
	q[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	q[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	q[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	_card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q)
	for fk: Vector2i in far:
		var buf: PackedFloat32Array = far[fk]
		var mi := _many(root, _card, buf, buf.size() / 20, Vector3(X0 + (fk.x + 0.5) * 240.0, 0, Z0 + (fk.y + 0.5) * 240.0), mats.far)
		mi.custom_aabb = AABB(Vector3(-132, -60, -132), Vector3(264, 110, 264))


## a tree's picture for mats.far, as its numbers go into a multimesh: the shape in TREES, its turn, across and up, the number its hue
## comes from, sun and lamps as the real one gets them, the sun at its foot, how high it is limed
static func far_tree(v: int, at: Vector3, yaw: float, size: Vector2, hue: float, sun: float, lamps: float, foot: float, lime: float) -> PackedFloat32Array:
	return PackedFloat32Array([size.x, 0.0, 0.0, at.x, 0.0, size.y, 0.0, at.y, 0.0, 0.0, size.x, at.z, hue, 1.0, lime, 1.0,
		v + 0.1 + 0.8 * foot, yaw, sun, lamps])


func _wood(k: String, dir: String, on: Dictionary) -> ShaderMaterial:
	var c: Color = BARK[k]
	var m := _mat("wood", {"bark": _tex("bark"), "sun_map": _tex("l_sun", dir), "amb_map": _tex("l_amb", dir), "area": on.prop.get_shader_parameter("area"),
		"tint": Vector3(c.r, c.g, c.b), "lime": 0.0 if k in ["pine", "jun"] else 1.35})
	return m


func _wood_at(x: float, z: float) -> Dictionary:
	var on := _sheet_at(x, z)
	if not on.has("wood"):
		on.wood = {}
		for k: String in BARK:
			on.wood[k] = _wood(k, NORTH, on)
	return on.wood


## does a crown that reaches r metres from (x, z) get into one of the houses that can be walked into?
static func _in_house(houses: Array, x: float, z: float, r: float) -> bool:
	for h: Array in houses:
		var p: Vector3 = (h[0] as Transform3D) * Vector3(x, 0, z)
		var b: Rect2 = h[1]
		if p.x > b.position.x - r and p.x < b.end.x + r and p.z > b.position.y - r and p.z < b.end.y + r:
			return true
	return false


## solid things by cells of 90 m, one still body each (a body with thousands of shapes takes long to make)
static func _solid_at(bodies: Dictionary, sh: Shape3D, at: Vector3, turn := Basis(), thing: Thing = null) -> void:
	var k := _chunk(at)
	if not bodies.has(k):
		var b := StaticBody3D.new()
		bodies[k] = [b, []]
	bodies[k][1].append([sh, at, turn, thing])


func _stand(bodies: Dictionary, what: String) -> void:
	var root := Node3D.new()
	root.name = what
	for k: Vector2i in bodies:
		var b: StaticBody3D = bodies[k][0]
		for q: Array in bodies[k][1]:
			var o := b.create_shape_owner(b)
			b.shape_owner_set_transform(o, Transform3D(q[2], q[1]))
			b.shape_owner_add_shape(o, q[0])
			if q[3]:
				(q[3] as Thing).body = b
				(q[3] as Thing).owner_id = o
				if not b.has_meta("things"):
					b.set_meta("things", {})
				(b.get_meta("things") as Dictionary)[o] = q[3]
		root.add_child(b)
	add_child(root)


## What stands in the street, as hard as it is: kind -> [size, middle, speed (m/s) at which a car tears it out of the ground
## (0: never), what it weighs with what holds it]. Posts and concrete stop a car; signs, railings and benches give way
## to a fast one, and fly.
const FURNITURE := {
	"be": [Vector3(0.76, 1.0, 1.9), Vector3(-0.05, 0.5, 0.0), 5.5, 110.0],
	"bw": [Vector3(1.0, 1.05, 1.0), Vector3(0.0, 0.52, 0.0), 0.0, 700.0],
	"fc": [Vector3(2.05, 1.3, 0.16), Vector3(-0.02, 0.64, 0.0), 9.0, 190.0],
	"ra": [Vector3(2.05, 1.13, 0.10), Vector3(0.98, 0.56, 0.0), 6.5, 70.0],
	"pf": [Vector3(2.0, 1.7, 0.24), Vector3(0.0, 0.75, 0.0), 10.0, 170.0],
	"st": [Vector3(7.0, 2.6, 0.16), Vector3(0.0, 1.3, -0.73), 0.0, 1900.0],
	"sg_": [Vector3(0.12, 3.0, 0.12), Vector3(0.0, 1.5, 0.0), 3.6, 45.0],
	"bz": [Vector3(2.9, 2.2, 1.9), Vector3(0.0, 1.1, 0.0), 0.0, 500.0],
	"bc": [Vector3(2.9, 2.2, 1.9), Vector3(0.0, 1.1, 0.0), 0.0, 500.0]}
## the rest of a bus shelter: its lit case, its bench, its bin and the post of its glass end
const SHELTER := [[Vector3(0.22, 2.4, 1.4), Vector3(-3.42, 1.2, 0.08)], [Vector3(3.8, 0.47, 0.44), Vector3(0.0, 0.24, -0.42)],
	[Vector3(0.38, 0.8, 0.38), Vector3(2.95, 0.4, 0.18)], [Vector3(0.1, 2.3, 1.3), Vector3(3.42, 1.15, -0.08)]]
const POLES := {"lr": 0.17, "ls": 0.13, "lp": 0.11, "mu": 0.16, "bd": 0.13}      ## lamp posts and boards: how thick


## one bench, sign or piece of railing that a car can knock out of its place
class Thing:
	var kind := ""
	var at := Vector3.ZERO
	var yaw := 0.0
	var size := 1.0
	var body: StaticBody3D
	var owner_id := -1
	var shown: Array = []            ## [MultiMeshInstance3D, place in it] for its near and its far shape
	var gone := 0.0                  ## since when it lies somewhere else (0: it stands)


static var posts := {}               ## what people on foot walk round: cells of 3 m -> [x, z, how thick]
var _shapes_of := {}
var _down: Array = []                ## things knocked over
var _flying: Array = []              ## and the pieces that lie about


static func _post(x: float, z: float, r: float) -> void:
	var k := Vector2i(floori(x / 3.0), floori(z / 3.0))
	if not posts.has(k):
		posts[k] = PackedVector3Array()
	(posts[k] as PackedVector3Array).append(Vector3(x, z, r))


## puts something hard where a piece of street furniture stands; gives it back when it can be knocked over
func hard(bodies: Dictionary, n: String, at: Vector3, yaw: float, size: float) -> Thing:
	for k: String in POLES:
		if n == k or k == "bd" and n.begins_with("bd"):
			var key := "p" + k
			if not _shapes_of.has(key):
				var cy := CylinderShape3D.new()
				cy.radius = POLES[k]
				cy.height = 3.4
				_shapes_of[key] = cy
			_solid_at(bodies, _shapes_of[key], at + Vector3.UP * 1.5)
			_post(at.x, at.z, POLES[k])
			return null
	var kind := "sg_" if n.begins_with("sg_") else n
	var turn := Basis(Vector3.UP, -yaw)
	if n.begins_with("ga"):                         # an arch of lattice over the street: its two feet
		if not _shapes_of.has("ga"):
			var foot := BoxShape3D.new()
			foot.size = Vector3(0.56, 7.0, 0.2)
			_shapes_of.ga = foot
		for q: float in [-1.0, 1.0]:
			var w := at + turn * Vector3(0.0, 3.5, q * float(n.substr(2)))
			_solid_at(bodies, _shapes_of.ga, w, turn)
			_post(w.x, w.z, 0.3)
		return null
	if not FURNITURE.has(kind):
		return null
	if kind == "st":
		for i in SHELTER.size():
			var key_ := "st%d" % i
			if not _shapes_of.has(key_):
				var part := BoxShape3D.new()
				part.size = SHELTER[i][0]
				_shapes_of[key_] = part
			var w: Vector3 = at + turn * SHELTER[i][1]
			_solid_at(bodies, _shapes_of[key_], w, turn)
			_post(w.x, w.z, 0.3)
	var f: Array = FURNITURE[kind]
	var key := "%s%.2f" % [kind, size]
	if not _shapes_of.has(key):
		var bx := BoxShape3D.new()
		bx.size = (f[0] as Vector3) * size
		_shapes_of[key] = bx
	var t: Thing = null
	if f[2] > 0.0:
		t = Thing.new()
		t.kind = n
		t.at = at
		t.yaw = yaw
		t.size = size
	var mid := at + turn * ((f[1] as Vector3) * size)
	_solid_at(bodies, _shapes_of[key], mid, turn, t)
	var long: float = maxf(f[0].x, f[0].z) * size
	var thick: float = minf(f[0].x, f[0].z) * 0.5 * size
	var along := turn * (Vector3.RIGHT if f[0].x >= f[0].z else Vector3.BACK)
	var steps := maxi(1, roundi(long / 0.7))
	for i in steps:
		var w := mid + along * (long * ((i + 0.5) / steps - 0.5))
		_post(w.x, w.z, thick)
	return t


## A car has run into a street body with the speed v. What gives way leaves its place and flies; returns its weight (0: it stands).
func break_off(b: StaticBody3D, shape: int, v: Vector3, hit: float) -> float:
	if not b.has_meta("things"):
		return 0.0
	var t: Thing = (b.get_meta("things") as Dictionary).get(b.shape_find_owner(shape))
	if t == null or t.gone > 0.0:
		return 0.0
	var f: Array = FURNITURE["sg_" if t.kind.begins_with("sg_") else t.kind]
	if hit < f[2]:
		return 0.0
	t.gone = Time.get_ticks_msec() * 0.001
	b.shape_owner_set_disabled(t.owner_id, true)
	var rb := RigidBody3D.new()
	rb.name = "Piece"
	rb.mass = clampf(f[3] * 0.5, 12.0, 120.0)
	rb.collision_layer = 0
	rb.collision_mask = 1
	var bx := BoxShape3D.new()
	bx.size = (f[0] as Vector3) * t.size * 0.86
	var cs := CollisionShape3D.new()
	cs.shape = bx
	cs.position = (f[1] as Vector3) * t.size + Vector3.UP * 0.05
	rb.add_child(cs)
	var hide_ := Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -900, 0))
	for q: Array in t.shown:
		var from := q[0] as Bunch
		if from == null:                             # (a small set that never sleeps: nothing to copy the piece from)
			_move_one(q[0], q[1], hide_)
			continue
		var was := from.buf
		var c := Color(was[q[1] * 20 + 16], was[q[1] * 20 + 17], was[q[1] * 20 + 18], was[q[1] * 20 + 19])
		if rb.get_child_count() < 2:
			var s := t.size
			_many(rb, from.mesh, PackedFloat32Array([s, 0.0, 0.0, 0.0, 0.0, s, 0.0, 0.0, 0.0, 0.0, s, 0.0, 1.0, 1.0, 1.0, 1.0, c.r, c.g, c.b, c.a]), 1, Vector3.ZERO, from.mat)
		_move_one(q[0], q[1], hide_)
	add_child(rb)
	rb.global_transform = Transform3D(Basis(Vector3.UP, -t.yaw), t.at + Vector3.UP * 0.12)
	rb.reset_physics_interpolation()
	var flat := Vector3(v.x, 0.0, v.z)
	rb.linear_velocity = flat * 0.72 + Vector3.UP * clampf(flat.length() * 0.16, 0.8, 4.2)
	rb.angular_velocity = Vector3.UP.cross(flat.normalized()) * minf(flat.length() * 0.45, 7.0) + Vector3.UP * randf_range(-2.0, 2.0)
	_down.append(t)
	_flying.append(rb)
	if _flying.size() > 26:
		(_flying.pop_front() as Node).queue_free()
	return f[3]


## what was knocked over stands again once the player is far off
func mend(focus: Vector3) -> void:
	for i in range(_down.size() - 1, -1, -1):
		var t: Thing = _down[i]
		if t.at.distance_squared_to(focus) < 40000.0:
			continue
		t.gone = 0.0
		t.body.shape_owner_set_disabled(t.owner_id, false)
		var c := cos(t.yaw) * t.size
		var s := sin(t.yaw) * t.size
		for q: Array in t.shown:
			var o: Vector3 = (q[0] as Bunch).at if q[0] is Bunch else (q[0] as Node3D).position
			_move_one(q[0], q[1], Transform3D(Basis(Vector3(c, 0.0, s), Vector3(0.0, t.size, 0.0), Vector3(-s, 0.0, c)), t.at - o))
		_down.remove_at(i)
	for i in range(_flying.size() - 1, -1, -1):
		if (_flying[i] as Node3D).global_position.distance_squared_to(focus) > 40000.0:
			(_flying[i] as Node).queue_free()
			_flying.remove_at(i)


func _build_props(nd: Dictionary) -> void:
	var r := _res("props")
	var root := Node3D.new()
	root.name = "Things"
	add_child(root)
	var poles := {}
	var thin := CylinderShape3D.new()
	thin.radius = 0.14
	thin.height = 3.0
	mats.pane = _mat("bebip_glass", {"ring": _tex("ring"), "noise": _tex("noise")})      # (the glass of the bus shelters)
	signals = Signals.new()
	root.add_child(signals)
	print("SIGNALS ", signals.setup(self, net, func(at: Vector3):
		_solid_at(poles, thin, at)
		_post(at.x, at.z, 0.16)))
	for n: String in r.more:
		if n in ["wires", "jets"] or n.begins_with("sg") and not n.begins_with("sg_"):
			continue                                # (v139: the traffic lights are made from the streets' own plan, see Signals)
		var a: PackedFloat32Array = r.more[n]
		var on_roof := n.begins_with("rt")
		var cell := 120.0 if on_roof else 60.0
		if n.begins_with("sg_"):
			a = signals.clear_signs(a, net)
		var by := {}
		var held := {}
		for i in range(0, a.size(), 5):
			var x := a[i]
			var z := a[i + 2]
			var k := Vector2i(floori((x - X0) / cell), floori((z - Z0) / cell))
			if not by.has(k):
				by[k] = PackedFloat32Array()
			var o := Vector3(X0 + (k.x + 0.5) * cell, 0, Z0 + (k.y + 0.5) * cell)
			var c := cos(a[i + 3])
			var s := sin(a[i + 3])
			var sc := a[i + 4]
			# (the shapes were made with x to the front, turned by the yaw of the map: x east, z south)
			by[k].append_array([c * sc, 0.0, -s * sc, x - o.x, 0.0, sc, 0.0, a[i + 1], s * sc, 0.0, c * sc, z - o.z,
				1.0, 1.0, 1.0, 1.0, a[i + 1], -1.0, 1.0 if on_roof else 0.0, fposmod(x * 7.3 + z, 1.0)])
			if not on_roof:
				var th := hard(poles, n, Vector3(x, a[i + 1], z), a[i + 3], sc)
				if th:
					held.get_or_add(k, []).append([th, by[k].size() / 20 - 1])
		for k: Vector2i in by:
			var o := Vector3(X0 + (k.x + 0.5) * cell, 0, Z0 + (k.y + 0.5) * cell)
			var c := _cell(_roof_cells if on_roof else _prop_cells, o.x, o.z, cell)
			for lod in 2:
				var m: Mesh = r.shapes.get("%s_%d" % [n, lod])
				if m == null:
					continue
				var mi := _asleep(root, m, by[k], by[k].size() / 20, o, mats.pane if n == "stg" else _sheet_at(o.x, o.z).prop)
				for q: Array in held.get(k, []):
					(q[0] as Thing).shown.append([mi, q[1]])
				if n.begins_with("fl"):
					c.near.append(mi)
				else:
					(c.near if lod == 0 else c.mid).append(mi)
	for dir: String in [DIR, SOUTH, NORTH]:
		_build_life(dir, root, poles)
	_stand(poles, "Poles")
	# wires between the poles of the small streets
	var w: PackedFloat32Array = r.more.wires
	var lines := {}
	for i in range(0, w.size(), 6):
		var wk := Vector2i(floori(w[i] / 90.0), floori(w[i + 2] / 90.0))
		if not lines.has(wk):
			lines[wk] = SurfaceTool.new()
			lines[wk].begin(Mesh.PRIMITIVE_LINES)
		var st: SurfaceTool = lines[wk]
		var p := Vector3(w[i], w[i + 1], w[i + 2])
		var q := Vector3(w[i + 3], w[i + 4], w[i + 5])
		for side in [-0.35, 0.0, 0.35]:
			var out := (q - p).cross(Vector3.UP).normalized() * float(side)
			for j in 8:
				for t: float in [j / 8.0, (j + 1) / 8.0]:
					st.add_vertex(p.lerp(q, t) + out - Vector3.UP * (4.0 * t * (1.0 - t) * p.distance_to(q) * 0.022))
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.albedo_color = Color(0.09, 0.09, 0.09)
	for wk: Vector2i in lines:
		_mesh(root, lines[wk].commit(), Vector3.ZERO, wm).visibility_range_end = 110.0
	# fountains
	var jets: PackedFloat32Array = r.more.jets
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 2.4)
	qm.center_offset = Vector3(0, 1.2, 0)
	for i in range(0, jets.size(), 3):
		var mi := _mesh(root, qm, Vector3(jets[i], jets[i + 1], jets[i + 2]), mats.jet)
		mi.visibility_range_end = 150.0


func _put_life(root: Node3D, m: Mesh, o: Vector3, t: Tract = null) -> void:
	var c := _cell(_life_cells, o.x, o.z, 60.0)
	var mi := _mesh(root, m, o, mats.life)
	mi.visible = c.is == 0
	c.near.append(mi)
	if t:
		t.nodes.append(mi)
		t.links.append([c.near, mi])


## gutters, gas pipes, trellises, benches, ditches and number plates (life.py): a mesh for every 60 m, seen from near by
func _build_life(dir: String, root: Node3D, poles: Dictionary) -> void:
	var cut := not _tracts.is_empty()
	if not cut and not ResourceLoader.exists(dir + "life.res"):
		return
	var r := _res("life", dir + "cells/" if cut else dir)
	if not mats.has("life"):
		mats.life = _mat("life", {"twigs": _tex("twigs"), "plates": _tex("plates")})
	for i in r.meshes.size():
		_put_life(root, r.meshes[i], r.origins[i])
	var foot := CylinderShape3D.new()
	foot.radius = 0.05
	foot.height = 2.8
	var q: PackedFloat32Array = r.more.posts
	for i in range(0, q.size(), 3):
		_solid_at(poles, foot, Vector3(q[i], q[i + 1] + 1.4, q[i + 2]))
		_post(q[i], q[i + 2], 0.08)
	var seat := BoxShape3D.new()
	seat.size = Vector3(0.42, 0.46, 1.5)
	q = r.more.seats
	for i in range(0, q.size(), 4):
		_solid_at(poles, seat, Vector3(q[i], q[i + 1] + 0.23, q[i + 2]), Basis(Vector3.UP, -q[i + 3]))
		_post(q[i], q[i + 2], 0.5)
	# the wires from the poles to the houses
	q = r.more.drops
	var lines := {}
	for i in range(0, q.size(), 6):
		var k := Vector2i(floori(q[i] / 90.0), floori(q[i + 2] / 90.0))
		if not lines.has(k):
			lines[k] = SurfaceTool.new()
			lines[k].begin(Mesh.PRIMITIVE_LINES)
		var a := Vector3(q[i], q[i + 1], q[i + 2])
		var b := Vector3(q[i + 3], q[i + 4], q[i + 5])
		for j in 6:
			for t: float in [j / 6.0, (j + 1) / 6.0]:
				lines[k].add_vertex(a.lerp(b, t) - Vector3.UP * (4.0 * t * (1.0 - t) * a.distance_to(b) * 0.03))
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.albedo_color = Color(0.09, 0.09, 0.09)
	for k: Vector2i in lines:
		_mesh(root, lines[k].commit(), Vector3.ZERO, wm).visibility_range_end = 95.0


## name boards over the doors of shops, hotels, schools ...
func _build_signs(dir: String) -> void:
	if not ResourceLoader.exists(dir + "signs.res"):
		return
	var r := _res("signs", dir)
	var root := Node3D.new()
	root.name = "Signs" if dir == DIR else "SignsSouth"
	add_child(root)
	var m := _mat("board", {"board": _tex("boards", dir), "board_glow": _tex("boards_e", dir), "wall_light": _tex("l_wall", dir), "wall_lamp": _tex("l_wallamp", dir)})
	for i in r.meshes.size():
		_mesh(root, r.meshes[i], r.origins[i], m).visibility_range_end = 330.0
	if r.more.has("at"):
		_build_screens(root, r)


## The big advertising screens at the crossroads. Each one shows its own picture, reklama/ekran_01.jpg and so on;
## a picture of the same name in a folder "reklama" beside the game is shown instead of it.
func _build_screens(root: Node3D, r: SamData) -> void:
	var f: PackedFloat32Array = r.more.face                  # how far out, middle height, width, height
	var q := QuadMesh.new()
	q.size = Vector2(f[2], f[3])
	var low := f[1] - f[3] * 0.5                           # under the picture one walks through between the two legs
	var leg := BoxShape3D.new()
	leg.size = Vector3(0.6, low, 0.6)
	var foot := BoxShape3D.new()
	foot.size = Vector3(0.95, 0.7, 0.95)
	var board := BoxShape3D.new()
	board.size = Vector3(0.6, f[3] + 0.3, f[2] + 0.3)
	var bodies := StaticBody3D.new()
	for i in r.more.at.size():
		var a: Array = r.more.at[i]
		var turn := Basis(Vector3.UP, -float(a[3]))
		var o := Vector3(a[0], a[1], a[2])
		_many(root, r.shapes.screen, PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 1, 1, 1, a[1], -1, 0, 0]), 1, o, mats.prop).basis = turn
		var pic := _advert(i + 1)
		if pic == null:
			continue
		var mi := _mesh(root, q, o + turn * Vector3(f[0], f[1], 0), _mat("screen", {"picture": pic}))
		mi.basis = turn * Basis(Vector3.UP, PI / 2)
		mi.name = "Screen%02d" % (i + 1)
		for part: Array in [[board, 0.0, f[1], 0.0], [leg, -0.46, low * 0.5, -1.9], [leg, -0.46, low * 0.5, 1.9], [foot, -0.46, 0.0, -1.9], [foot, -0.46, 0.0, 1.9]]:
			var cs := CollisionShape3D.new()
			cs.shape = part[0]
			cs.transform = Transform3D(turn, o + turn * Vector3(part[1], part[2], part[3]))
			bodies.add_child(cs)
	root.add_child(bodies)


static func _advert(n: int) -> Texture2D:
	var by_hand := OS.get_executable_path().get_base_dir() + "/reklama/ekran_%02d" % n
	for e: String in [".jpg", ".png", ".webp"]:
		if FileAccess.file_exists(by_hand + e):
			var im := Image.load_from_file(by_hand + e)
			if im != null and not im.is_empty():
				if im.get_width() > 1600 or im.get_height() > 900:
					im.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
				im.generate_mipmaps()
				return ImageTexture.create_from_image(im)
	var p := "res://reklama/ekran_%02d.jpg" % n
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _build_monuments(_nd: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Monuments"
	add_child(root)
	# the statue of Amir Temur is a scan, Registan, Gur-e Amir, Bibi-Khanym, Ruhobod and Oqsaroy are built from drawings
	var r := _res("scan")
	for i in r.meshes.size():
		_monument(root, r.meshes[i], r.origins[i], _mat("scan", {"skin": _tex("scan2048"), "lit": _tex("l_scan2048")}))
	r = _res("mon")
	var skin := {}
	for i in r.meshes.size():
		var k := int(r.kinds[i].split(" ")[1])
		if not skin.has(k):
			skin[k] = _mat("mon", {"tile": _tex("mon"), "lit": _tex("l_mon"), "sheet": float(k)})
		_monument(root, r.meshes[i], r.origins[i], skin[k])


func _monument(root: Node3D, m: Mesh, at: Vector3, mat: Material) -> void:
	_mesh(root, m, at, mat)
	var b := StaticBody3D.new()
	b.position = at
	var cs := CollisionShape3D.new()
	cs.shape = m.create_trimesh_shape()
	b.add_child(cs)
	root.add_child(b)


## the game's own places: where they stand, where cars park, where the player begins
func _places(nd: Dictionary) -> void:
	for l: Dictionary in nd.lots:
		lots[l.kind] = l
	for k in ["gas", "gas2"]:
		if lots.has(k):
			var g: Dictionary = lots[k]
			repair_spots.append(Vector3(g.lane[0], hy(g.lane[0], g.lane[1]) + 0.02, g.lane[1]))
	for q: Array in nd.park:
		if not inside(q[0], q[1]):                # (v156: beyond the border wall the cars hung in the air over the quarters there)
			continue
		# (v159: nor on the slopes that lead under a crossroads, nor where the cars that drive by would graze it)
		var spot := Vector2(q[0], q[1])
		if _below(q[0], q[1], -INF) or net.in_lane(spot, 1.85):
			continue
		parking_spots.append([Vector3(q[0], hy(q[0], q[1]), q[1]), float(q[2])])
	var lp: PackedFloat32Array = nd.lamps
	for i in range(0, lp.size(), 4):
		if lp[i + 3] != 0.0:                      # the park's globes are too many and too weak to light a car
			lamp_heads.append(Vector3(lp[i], lp[i + 1] - 0.25, lp[i + 2]))
	for q: Array in nd.stops:
		var z := Vector3(-sin(q[3]), 0, cos(q[3]))              # (its open side, to the road)
		bus_stops.append(Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(q[0], q[1], q[2])))
	landmarks = [["Amir Temur haykali", Vector3(-94, 0, 281)], ["Registon", Vector3(839, 0, -253)], ["Go‘ri Amir", Vector3(263, 0, 485)],
		["Bibixonim", Vector3(1152, 0, -851)], ["Siyob bozori", Vector3(1206, 0, -921)], ["Ruhobod", Vector3(188, 0, 239)], ["Oqsaroy", Vector3(342, 0, 559)], ["Temir yo‘l vokzali", Vector3(-3166, 0, -3560)]]
	# the player begins by the statue, on the pavement of the square, looking at it
	spawn_point = Vector3(-116.0, 0, 252.0)
	var best := 1e9
	for r in range(0, 26):
		for a in 16:
			var p := spawn_point + Vector3(cos(a * TAU / 16.0), 0, sin(a * TAU / 16.0)) * float(r)
			if best > 1e8 and kind_at(p.x, p.z) == 2 and kind_at(p.x + 1.0, p.z) == 2 and kind_at(p.x, p.z + 1.0) == 2:
				best = r
				spawn_point = p
	spawn_point.y = walk_y(spawn_point.x, spawn_point.z)
	spawn_yaw = atan2(-94.0 - spawn_point.x, 281.0 - spawn_point.z)


# ---------------------------------------------------------------- where the city ends
const RIM := 760.0


## Every street that leaves is closed by a wall or by barriers, but for two: Motrid street in the north goes on to the
## ring road and Shirin massivi (MountainRoad), Firdavsiy street to the west goes to the test ground. Beyond lies plain
## country for the eye.
func _build_rim(nd: Dictionary) -> void:
	_load_north()
	var root := Node3D.new()
	root.name = "Rim"
	add_child(root)
	mats.rim = _mat("rim", {"noise": _tex("noise")})
	# (v157: no street ends at a wall any more, they all go on into the rest of the city, see Quarters)
	for r: Dictionary in nd.edges:
		if not String(r.n).begins_with("Motrid"):
			continue
		var p := PackedFloat32Array(r.p)
		for i in range(2, p.size(), 2):
			var a := Vector2(p[i - 2], p[i - 1])
			var b := Vector2(p[i], p[i + 1])
			if i == p.size() - 2:
				b += (b - a).normalized() * 4.0          # (the way to Shirin ends two steps before the border)
			if inside(a.x, a.y) == inside(b.x, b.y):
				continue
			if inside(b.x, b.y):
				var t := a
				a = b
				b = t
			var lo := 0.0
			var hi := 1.0
			for k in 12:
				var m := (lo + hi) * 0.5
				if inside(a.lerp(b, m).x, a.lerp(b, m).y):
					lo = m
				else:
					hi = m
			var o := a.lerp(b, lo)
			var way := (b - a).normalized()
			if o.y < -4000.0:
				var at := o - way * 0.5
				gates["mountain"] = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.y)), Vector3(at.x, hy(at.x, at.y), at.y))
	# the test ground has a lot of its own by a street near the town
	var l := Quarters.lot()
	if l.size() == 4:
		gates["crash"] = Transform3D(Basis(Vector3.UP, atan2(-float(l[2]), -float(l[3]))), Vector3(l[0], hy(l[0], l[1]), l[1]))
	_country(root)


var _hill_line := PackedVector2Array()       ## the road to Shirin
var _rails := PackedVector2Array()           ## the middle of the railway below the bridge on Motrid street


func _load_north() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MountainRoad.DIR + "road.json"))
	_nx = j.north.x
	_nz = j.north.z
	_nn = int(j.north.w)
	_nm = int(j.north.h)
	_nh = FileAccess.get_file_as_bytes(MountainRoad.DIR + "north.dat").to_float32_array()
	var rl: Array = j.get("rail", [])
	for i in range(0, rl.size(), 2):
		_rails.append(Vector2(rl[i], rl[i + 1]))
	for w: Dictionary in [j.spur, j.loop]:
		for i in range(0, w.line.size(), 24):
			_hill_line.append(Vector2(w.line[i] + MountainRoad.AT.x, w.line[i + 2] + MountainRoad.AT.z))


func _by_hill_road(x: float, z: float) -> float:
	var d := 1e9
	for p in _hill_line:
		d = minf(d, p.distance_squared_to(Vector2(x, z)))
	return sqrt(d)


func _still(root: Node3D, faces: PackedVector3Array) -> void:
	var b := StaticBody3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	b.add_child(cs)
	root.add_child(b)


func _country(root: Node3D) -> void:
	var out := func(x: float, z: float) -> bool: return x < X0 or x > X1 or z < Z0 or z > Z1
	var step := 38.0
	var nx := roundi((X1 - X0 + 2.0 * RIM) / step)
	var nz := roundi((Z1 - Z0 + 2.0 * RIM) / step)
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	# (lines of the net fall on the city's border exactly)
	for i in roundi(RIM / step):
		xs.append(X0 - RIM + i * step)
	for i in roundi((X1 - X0) / step):
		xs.append(lerpf(X0, X1, float(i) / roundi((X1 - X0) / step)))
	for i in roundi(RIM / step) + 1:
		xs.append(X1 + i * step)
	for i in roundi(RIM / step):
		zs.append(Z0 - RIM + i * step)
	for i in roundi((Z1 - Z0) / step):
		zs.append(lerpf(Z0, Z1, float(i) / roundi((Z1 - Z0) / step)))
	for i in roundi(RIM / step) + 1:
		zs.append(Z1 + i * step)
	nx = xs.size()
	nz = zs.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var tints := [Color(0.25, 0.22, 0.15), Color(0.21, 0.20, 0.12), Color(0.30, 0.26, 0.18), Color(0.175, 0.18, 0.095), Color(0.25, 0.23, 0.15)]
	for j in nz:
		for i in nx:
			var x := xs[i]
			var z := zs[j]
			var y := hy(x, z) - 0.06
			if Quarters.here(x, z):
				y -= 0.6                                # (the quarters' own ground lies over it)
			verts.append(Vector3(x, y, z))
			var s := slope_at(x, z)
			norms.append(Vector3(-s.x, 1.0, -s.y).normalized())
			var c: Color = tints[int(absf(sin(floorf(i / 3.0) * 12.9 + floorf(j / 2.0) * 78.2)) * 43758.5) % tints.size()]
			c.a = 0.0
			cols.append(c)
	# (and never above it: between two corners the streets may fall away)
	var sink := PackedFloat32Array()
	sink.resize(nx * nz)
	for j in nz - 1:
		for i in nx - 1:
			var k := j * nx + i
			if zs[j + 1] <= Z0 or xs[i] >= X0 and xs[i + 1] <= X1 and zs[j + 1] <= Z1:
				continue
			var most := 0.0
			for b in 5:
				for a in 5:
					var u := a * 0.25
					var v := b * 0.25
					var x := lerpf(xs[i], xs[i + 1], u)
					var z := lerpf(zs[j], zs[j + 1], v)
					if Quarters.here(x, z):
						var y := verts[k].y + (verts[k + 1].y - verts[k].y) * u + (verts[k + nx + 1].y - verts[k + 1].y) * v if u > v else verts[k].y + (verts[k + nx + 1].y - verts[k + nx].y) * u + (verts[k + nx].y - verts[k].y) * v
						most = maxf(most, y - Quarters.height(x, z) + 0.15)
			if most > 0.0:
				for q: int in [k, k + 1, k + nx, k + nx + 1]:
					sink[q] = maxf(sink[q], most)
	for k in verts.size():
		verts[k].y -= sink[k]
	for j in nz - 1:
		for i in nx - 1:
			var mx := (xs[i] + xs[i + 1]) * 0.5
			var mz := (zs[j] + zs[j + 1]) * 0.5
			if not out.call(mx, mz) or mz < Z0:
				continue                                # (the north is the land of the road to Shirin, MountainRoad's own)
			var k := j * nx + i
			idx.append_array([k, k + 1, k + nx + 1, k, k + nx + 1, k + nx])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var land := ArrayMesh.new()
	land.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh(root, land, Vector3.ZERO, mats.rim)
	_still(root, land.get_faces())


# ---------------------------------------------------------------- while playing
func set_landscape_quality(level: int) -> void:
	var q := clampi(level, 0, 4)
	near_fronts = [60.0, 80.0, 110.0, 190.0, 300.0][q]
	mid_fronts = [140.0, 180.0, 240.0, 420.0, 700.0][q]
	near_trees = [45.0, 55.0, 75.0, 130.0, 220.0][q]
	near_props = [35.0, 45.0, 60.0, 100.0, 160.0][q]
	near_life = [50.0, 65.0, 85.0, 120.0, 160.0][q] + 42.0
	far_props = [120.0, 150.0, 200.0, 330.0, 500.0][q]
	if grass:
		grass.set_level(q)
	_at = Vector2(1e9, 1e9)


var _below_deck := false
var _near_r := -1.0

func _process(dt: float) -> void:
	_t -= dt
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return
	var p := Vector2(cam.global_position.x, cam.global_position.z)
	if not _tracts.is_empty() and not stay:
		stream(p)
	var below := roofed(cam.global_position)
	if p.distance_squared_to(_at) > 9.0 or below != _below_deck:
		_below_deck = below
		show_from(p)


## which cells show their real shapes and which their pictures, seen from a point
func show_from(p: Vector2) -> void:
	_at = p
	# (under a bridge nothing of what stands close by up there can be seen)
	var near_f := 0.0 if _below_deck else near_fronts
	var near_t := 0.0 if _below_deck else near_trees
	var near_p := 0.0 if _below_deck else near_props
	for k in _front_cells:
		var c: Dictionary = _front_cells[k]
		var d := p.distance_to(c.c)
		_set_cell(c, 0 if d < near_f else 1 if d < mid_fronts else 2)
	for q: Dictionary in _wide:
		var away := p.distance_to(q.c) > WIDE
		if away == q.away:
			continue
		q.away = away
		q.mi.visible = away
		for f: Array in q.of:
			if away:
				f[0].set_meta("away", true)
			else:
				f[0].remove_meta("away")
			f[0].visible = not away and f[1].is == 2
	for k in _tree_cells:
		var c: Dictionary = _tree_cells[k]
		# (each tree fades by its own distance in the shader: a piece wakes as soon as one of its trees may show)
		_set_cell(c, 0 if near_t > 0.0 and p.distance_to(c.c) < near_t + TREE_CELL * 0.71 + 4.0 else 2)
	if near_t != _near_r:
		_near_r = near_t
		tell("near_r", near_t)
	for k in _prop_cells:
		var c: Dictionary = _prop_cells[k]
		var d := p.distance_to(c.c)
		_set_cell(c, 0 if d < near_p else 1 if d < far_props else 2)
	var far_life := 0.0 if _below_deck else near_life
	for k in _life_cells:
		var c: Dictionary = _life_cells[k]
		_set_cell(c, 0 if p.distance_to(c.c) < far_life else 2)
	for k in _roof_cells:
		var c: Dictionary = _roof_cells[k]
		var d := p.distance_to(c.c)
		_set_cell(c, 0 if d < near_p else 1 if d < far_props - 10.0 else 2)


func _set_cell(c: Dictionary, to: int) -> void:
	if c.is == to:
		return
	c.is = to
	for n: Object in c.near:
		_show(n, to == 0)
	for n: Object in c.mid:
		_show(n, to == 1)
	for n: GeometryInstance3D in c.far:
		n.visible = to == 2 and not n.has_meta("away")


## a material from outside that shall live in the city's light; `under_cars`: it shows the shade and lamps of the nearest cars
func adopt(m: ShaderMaterial, under_cars := false) -> void:
	_all.append(m)
	for k in _told:
		m.set_shader_parameter(k, _told[k])
	if under_cars:
		_grounds.append(m)


## those that are put away again
func forget(of: Array) -> void:
	for m: ShaderMaterial in of:
		_all.erase(m)
		_grounds.erase(m)


## one value for every material of the city
func tell(what: StringName, v: Variant) -> void:
	if what != &"near_r":
		_told[what] = v
	for m in _all:
		m.set_shader_parameter(what, v)


## the shade of the nearest cars on the ground: [inverse transforms], [boxes]
func set_cars(n: int, inv: Array, box: Array) -> void:
	for m in _grounds:
		if n > 0 or _cars_in > 0:
			m.set_shader_parameter("cars", n)
			m.set_shader_parameter("car_in", inv)
			m.set_shader_parameter("car_box", box)
	_cars_in = n


## in the rain: the water film that mirrors the street, over the paved parts of the ground
func set_puddles(water: Material) -> void:
	if mats.ground.next_pass != water:
		if water:
			(water as ShaderMaterial).set_shader_parameter("city", true)
		for on: Dictionary in [mats, south]:
			on.ground.next_pass = water
			on.ground.set_shader_parameter("mirrored", water != null)


## 0 in the shade of houses and trees .. 1 in the open sun
## how much sun reaches a trunk between the ground and 7 m, from what the ground gets along its shade
static func _trunk_sun(x: float, z: float) -> float:
	if _sun.is_empty() or not inside(x, z, 16.0):
		return 0.9
	var sum := 0.0
	for h in [2.0, 4.5, 7.0]:
		for s in [-1.6, 1.6]:
			var px: float = x - TO_SUN.x / TO_SUN.y * h - 0.4695 * s
			var pz: float = z - TO_SUN.z / TO_SUN.y * h + 0.8829 * s
			if pz >= Z0:
				sum += _sun[int((pz - Z0) * 0.5) * 1270 + int((px - X0) * 0.5)]
			elif _rsun.is_empty() or not north(px, pz):
				sum += 230.0
			else:
				sum += _rsun[mini(int((pz - _rz) * 0.5) * (_rw / 2) + int((px - _rx) * 0.5), _rsun.size() - 1)]
	return sum / 1530.0


static func sunlit(x: float, z: float, near := INF) -> float:
	if z < Z0 and roofed(Vector3(x, near, z)):
		return 0.0
	if SunWay.turned > 0.0:
		var now := SunWay.clear(x, (near if near < INF else hy(x, z)) + 0.9, z)
		return now if SunWay.turned >= 1.0 else lerpf(_sunlit(x, z), now, SunWay.turned)
	return _sunlit(x, z)


static func _sunlit(x: float, z: float) -> float:
	if _sun.is_empty() or not inside(x, z, 4.0):
		return 1.0
	var sum := 0
	if z < Z0:
		if _rsun.is_empty():
			return 1.0
		var n := _rw / 2
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			sum += _rsun[clampi((int((z - _rz) * 0.5) + d.y) * n + int((x - _rx) * 0.5) + d.x, 0, _rsun.size() - 1)]
		return sum / 1275.0
	var u := (x - X0) * 0.5 - 0.5
	var v := (z - Z0) * 0.5 - 0.5
	var i := int(u)
	var j := int(v)
	var fx := u - i
	var fz := v - j
	var last := _sun.size() - 1
	var k := j * 1270 + i
	return lerpf(lerpf(_sun[clampi(k, 0, last)], _sun[clampi(k + 1, 0, last)], fx), lerpf(_sun[clampi(k + 1270, 0, last)], _sun[clampi(k + 1271, 0, last)], fx), fz) / 255.0


var clock := 0.0                    ## the time the lights go by


func set_clock(t: float) -> void:
	clock = t
	mats.prop.set_shader_parameter("clock", fposmod(t, 36000.0))
	south.prop.set_shader_parameter("clock", fposmod(t, 36000.0))
	if signals:
		signals.clock(t)


func set_wet(w: float) -> void:
	tell(&"wet", w)


func set_night(k: float) -> void:
	_night = k


## what the light of the hour is: sun, sky and lamps on level ground, and the colour of the air
func set_light(sun: Color, sky: Color, lamp: Color, haze: Color, glow: Color, night: float, reach: float) -> void:
	tell(&"sun_c", Vector3(sun.r, sun.g, sun.b))
	tell(&"sky_c", Vector3(sky.r, sky.g, sky.b))
	tell(&"lamp_c", Vector3(lamp.r, lamp.g, lamp.b))
	tell(&"haze_c", Vector3(haze.r, haze.g, haze.b))
	tell(&"haze_s", Vector3(glow.r, glow.g, glow.b))
	tell(&"night", night)
	tell(&"haze_far", reach)
	tell(&"head_lamps", smoothstep(0.25, 0.8, night) * 0.9)
