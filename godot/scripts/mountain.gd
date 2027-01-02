class_name MountainRoad
extends Node3D
## v140: the real way north out of the city to Shirin massivi, part of the same world. Daxbet street goes on past the
## last houses as Daxbet yo'li and Motrid ko'chasi, over the flat land falling gently to the Qoradaryo, to the
## roundabout on the ring road (Samarqand halqa yo'li); along the ring road east, up the cloverleaf onto the new
## cable-stayed bridge (780 m, 4 lanes) and over the river into Shirin, the new quarter on its far bank. The shape of the
## roads is the map's (OpenStreetMap); Shirin's middle is the design made with ChatGPT, set on the real bank, and round
## it my own quarters, river and bridge (tools/shirin). The class keeps its old name: the city, the police and the map
## know the way out by it.

const DIR := "res://models/shirin/"
const AT := Vector3.ZERO                        ## the lines in road.json are in the city's own world
const GROUND_LAYER := 1 << 19
const FAR := 6500.0
const NL := 32
const NS := 14
const CITY := NL + NS
const LANE := 1.9
const ROAM := 900.0                             ## how far from the road one may stray over the fields
const RADARS := [300.0, 1010.0]                 ## the speed cameras on Shirin's ring of streets
const RADAR_KMH := 70.0
const WEST := -4300.0                           ## the land of this road: x from, x to, z from (north)
const EAST := 6300.0
const NORTH := -9000.0

static var _here: MountainRoad = null


## One road: its middle line, a point every metre
class Way:
	var line := PackedVector3Array()
	var bend := PackedFloat32Array()            ## how tight it turns there (1/m, positive to the left)
	var half := PackedFloat32Array()            ## half the asphalt's width
	var shade := PackedFloat32Array()           ## sun on the road: five places across, every two metres
	var length := 0.0
	var closed := false
	var first := 0
	var cells := 1
	var lanes := PackedFloat32Array()           ## how far from the middle one drives there, where that is not LANE (from the start on)

	func _init(j: Dictionary, round_: bool, f: int, n: int, zero := AT) -> void:
		length = j.len
		closed = round_
		first = f
		cells = n
		for i in range(0, j.line.size(), 3):
			line.append(Vector3(j.line[i], j.line[i + 1], j.line[i + 2]) + zero)
		bend = PackedFloat32Array(j.k)
		half = PackedFloat32Array(j.half)
		shade = PackedFloat32Array(j.shade)

	func on(s: float) -> float:
		return fposmod(s, length) if closed else clampf(s, 0.0, length)

	func _i(s: float) -> int:
		return mini(int(on(s)), line.size() - 1)

	func _next(i: int, k: int) -> int:
		return posmod(i + k, line.size()) if closed else clampi(i + k, 0, line.size() - 1)

	## which way "right" is at a point of the line
	func right_at(i: int) -> Vector3:
		var d := line[_next(i, 1)] - line[_next(i, -1)]
		d.y = 0.0
		return d.normalized().cross(Vector3.UP)

	## s metres along, off metres to the right of the middle
	func at(s: float, off := 0.0) -> Vector3:
		var x := on(s)
		var i := mini(int(x), line.size() - 1)
		var span := length - (line.size() - 1) if closed and i == line.size() - 1 else 1.0
		return line[i].lerp(line[_next(i, 1)], clampf((x - i) / maxf(span, 0.01), 0.0, 1.0)) + right_at(i) * off

	func along(s: float) -> Vector3:
		return (at(s + 1.5) - at(s - 1.5)).normalized()

	func turn(s: float) -> float:
		return bend[mini(_i(s), bend.size() - 1)]

	func wide(s: float) -> float:
		return half[mini(_i(s), half.size() - 1)]

	## x: metres along, y: metres to the right, z: metres away
	func near(p: Vector3, hint := -1) -> Vector3:
		var best := 0
		var bd := INF
		if hint >= 0:
			for k in range(-30, 31, 3):
				var i := _next(hint, k)
				var d := Vector2(p.x - line[i].x, p.z - line[i].z).length_squared()
				if d < bd:
					bd = d
					best = i
		if hint < 0 or bd > 2500.0:
			bd = INF
			for i in range(0, line.size(), 8):
				var d := Vector2(p.x - line[i].x, p.z - line[i].z).length_squared()
				if d < bd:
					bd = d
					best = i
		var c := best
		for k in range(-8, 9):
			var i := _next(c, k)
			var d := Vector2(p.x - line[i].x, p.z - line[i].z).length_squared()
			if d < bd:
				bd = d
				best = i
		var r := right_at(best)
		var v := p - line[best]
		return Vector3(on(best + v.dot(Vector3.UP.cross(r))), v.dot(r), sqrt(bd))

	## how far along from a to b (round the loop the short way; negative: backwards)
	func gap(a: float, b: float) -> float:
		return wrapf(b - a, -length * 0.5, length * 0.5) if closed else b - a

	## 0 in the shade of the mountain .. 1 in full sun (the roads out on the plain know no shade)
	func sunlit(s: float, off: float) -> float:
		if shade.is_empty() or not closed:
			return 1.0
		var i := mini(int(on(s) / 2.0), shade.size() / 5 - 1)
		var x := clampf((off + 4.5) / 2.25, 0.0, 3.999)
		return lerpf(shade[i * 5 + int(x)], shade[i * 5 + int(x) + 1], x - int(x))

	## how far to the right of the middle one drives
	func lane_at(s: float) -> float:
		return lanes[_i(s)] if _i(s) < lanes.size() else LANE

	func cell(s: float) -> int:
		return first + mini(int(on(s) / length * cells), cells - 1)


## a place on one of the two roads
class Spot:
	var way: Way
	var s := 0.0
	var off := 0.0
	var d := 0.0

	func _init(w: Way, n: Vector3) -> void:
		way = w
		s = n.x
		off = n.y
		d = n.z

	func at(ahead := 0.0, side := 0.0) -> Vector3:
		return way.at(s + ahead, side)


var main: Node
var loop: Way                                   ## Shirin's ring of streets
var _ring_mat: ShaderMaterial                 ## the ring's asphalt, under Shirin's own sun and lamps
var _kerbs: Array = []                        ## where Shirin's ring has a kerb: side, from, to
var climb: Way                                  ## from the end of Motrid street (0) to Shirin's ring
var join := 0.0                                 ## where on the ring it comes out
var here: Spot                                  ## the player's place, while they are up here
var shirin: Shirin                              ## the district itself
var origin := Vector3.ZERO                      ## where Shirin's own zero stands in the city's world
var _land := PackedFloat32Array()
var _lx := 0.0
var _lz := 0.0
var _ln := 0
var _lm := 0
var _ls := 40.0
var _ground_end := 0
var _loose: Array = []
var _lost_t := 0.0
var _radar_t := 0.0
var _flee_t := 0.0
var _been_up := false
var slide_time := 0.0
var best_slide := 0.0
var pass_: HillPass                             ## the road up the mountain, and the mountain


# ---------------------------------------------------------------- building
static func beyond_city(p: Vector3) -> bool:
	if _here == null or p.z >= City.Z0 or p.z <= NORTH or p.x <= WEST or p.x >= EAST or City.north(p.x, p.z):
		return false
	return not Quarters.here(p.x, p.z) or _here.main.city._by_hill_road(p.x, p.z) < 40.0


## how high the ground is under a point north of the city (for people walking and things standing there)
static func ground(x: float, z: float) -> float:
	if _here == null or not is_instance_valid(_here) or not _here.is_inside_tree() or City.north(x, z):
		return City.hy(x, z)
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 150.0, z), Vector3(x, -150.0, z), GROUND_LAYER)
	var hit := _here.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else City.hy(x, z)


static func sunlit(x: float, z: float) -> float:
	if _here == null or not is_instance_valid(_here) or _here.here == null or _here.here.way != _here.pass_.ring:
		return 1.0
	var w := _here.pass_.ring.near(Vector3(x, 0.0, z), int(_here.here.s))
	return _here.pass_.ring.sunlit(w.x, w.y)


func setup(m: Node) -> void:
	main = m
	_here = self
	name = "MountainRoad"
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "road.json"))
	loop = Way.new(j.loop, true, 0, NL)
	climb = Way.new(j.spur, false, NL, NS)
	join = j.join
	_kerbs = j.get("kerb", [])
	origin = Vector3(j.origin[0], j.y0, j.origin[1])
	_ground_end = int(j.ground_end)
	_lx = j.land.x
	_lz = j.land.z
	_ln = int(j.land.nx)
	_lm = int(j.land.nz)
	_ls = j.land.step
	_land = FileAccess.get_file_as_bytes(DIR + "land.dat").to_float32_array()
	var floor_ := StaticBody3D.new()
	floor_.name = "Ground"
	floor_.collision_layer = 1 | GROUND_LAYER
	add_child(floor_)
	_build_land(floor_)
	_build_road(floor_, j.get("deck", [0, 0]))
	Phone.mem("  hills")
	_build_shirin(floor_)
	Phone.mem("  shirin")
	pass_ = HillPass.new()
	add_child(pass_)
	pass_.setup(m, self)


func _shader(n: String, args: Dictionary, under_cars := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	for k in args:
		m.set_shader_parameter(k, args[k])
	main.city.adopt(m, under_cars)              # it takes the city's sun, sky, air and rain
	return m


## the height of the land's triangles, as they are drawn and as the wheels feel them
func land_y(x: float, z: float) -> float:
	var a := (x - _lx) / _ls
	var b := (z - _lz) / _ls
	var i := clampi(floori(a), 0, _ln - 2)
	var k := clampi(floori(b), 0, _lm - 2)
	a -= i
	b -= k
	var h00 := _land[k * _ln + i]
	var h10 := _land[k * _ln + i + 1]
	var h01 := _land[(k + 1) * _ln + i]
	var h11 := _land[(k + 1) * _ln + i + 1]
	return h00 + (h11 - h01) * a + (h01 - h00) * b if b > a else h00 + (h10 - h00) * a + (h11 - h10) * b


## whether a square of the net lies wholly on the strip along the station road
func _in_strip(x: float, z: float) -> bool:
	for a in 5:
		for b in 5:
			if not City.north(x + a * _ls * 0.25, z + b * _ls * 0.25):
				return false
	return true


## the fields: a 40 m net from the city's edge to past the river, in squares of a kilometre
func _build_land(floor_: StaticBody3D) -> void:
	var mat := _shader("north_land", {"noise": load("res://models/samarkand/noise.webp"), "stuff": load(DIR + "stuff.webp")})
	_beside_bridge(mat)
	var faces := PackedVector3Array()
	var per := 25
	for cj in range(0, _lm - 1, per):
		for ci in range(0, _ln - 1, per):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var i1 := mini(ci + per, _ln - 1)
			var j1 := mini(cj + per, _lm - 1)
			var w := i1 - ci + 1
			for k in range(cj, j1 + 1):
				for i in range(ci, i1 + 1):
					var p := Vector3(_lx + i * _ls, _land[k * _ln + i], _lz + k * _ls)
					if Quarters.here(p.x, p.z):
						p.y -= 0.6                             # (the city's quarters have ground of their own over it)
					var dx := _land[k * _ln + mini(i + 1, _ln - 1)] - _land[k * _ln + maxi(i - 1, 0)]
					var dz := _land[mini(k + 1, _lm - 1) * _ln + i] - _land[maxi(k - 1, 0) * _ln + i]
					st.set_normal(Vector3(-dx, 2.0 * _ls, -dz).normalized())
					st.add_vertex(p)
			for k in j1 - cj:
				for i in i1 - ci:
					if _in_strip(_lx + (ci + i) * _ls, _lz + (cj + k) * _ls):
						continue                                 # (the streets to the station have ground of their own)
					var a := k * w + i
					# (the diagonal runs from (i, k) to (i + 1, k + 1), as land_y reads it)
					st.add_index(a)
					st.add_index(a + w + 1)
					st.add_index(a + w)
					st.add_index(a)
					st.add_index(a + 1)
					st.add_index(a + w + 1)
			var mesh := st.commit()
			var mi := MeshInstance3D.new()
			mi.name = "Land"
			mi.mesh = mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			faces.append_array(mesh.get_faces())
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	floor_.add_child(cs)


## a kerb of concrete along Shirin's ring of streets, on one side of it, from one point of the ring to another
func _kerb(mat: Material, side: int, from: int, to: int) -> void:
	var nl := loop.line.size()
	for s0 in range(from, to, 240):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 0
		var last := mini(s0 + 240, to)
		var at := range(s0, last, 2)
		at.append(last)
		for i: int in at:
			var j := i % nl
			var c := loop.line[j]
			var r := loop.right_at(j) * float(side)
			var hw := loop.half[mini(j, loop.half.size() - 1)]
			var drop := 0.12 if (from > 0 or to < nl) and (i == from or i == to) else 0.0         # its ends sink into the road
			for q: Array in [[0.0, 0.02, -r], [0.015, 0.19 - drop, -r], [0.015, 0.19 - drop, Vector3.UP], [0.2, 0.19 - drop, Vector3.UP], [0.62, 0.115 - drop * 0.3, Vector3.UP]]:
				var p: Vector3 = c + r * (hw + float(q[0]))
				st.set_normal(q[2])
				st.set_uv(Vector2(float(i), hw + float(q[0]) + float(q[1])))
				st.set_uv2(Vector2(hw, 1.0))
				st.add_vertex(Vector3(p.x, c.y + float(q[1]), p.z))
			if rows > 0:
				var b := (rows - 1) * 5
				for k: int in [0, 2, 3]:
					var t := [b + k, b + k + 5, b + k + 1, b + k + 1, b + k + 5, b + k + 6]
					if side < 0:
						t.reverse()
					for v: int in t:
						st.add_index(v)
			rows += 1
		var mi := MeshInstance3D.new()
		mi.name = "Kerb"
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 700.0
		add_child(mi)


## the road over the land, from the city's edge to the foot of the cloverleaf, and the lines painted on the bridge's
## deck (Shirin's model has the deck itself)
func _build_road(floor_: StaticBody3D, deck: Array) -> void:
	var mat := _shader("north_road", {"asphalt": load(DIR + "asphalt.webp")}, true)
	var faces := PackedVector3Array()
	for part in [[0, mini(_ground_end, climb.line.size()) - 1, true], [int(deck[0]), climb.line.size() - 1, false]]:
		var n: int = part[1]
		var land: bool = part[2]
		var piece := 400
		for s0 in range(part[0], n, piece):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var rows := 0
			for i in range(s0, mini(s0 + piece, n) + 1, 2):
				var c := climb.line[i]
				var r := climb.right_at(i)
				var hw := climb.half[mini(i, climb.half.size() - 1)]
				var edge := hw + 1.8 if land else hw + 0.01
				for off in [-edge, -hw, 0.0, hw, edge]:
					var p: Vector3 = c + r * off
					var y := c.y + (0.0 if land else 0.05)
					if land and absf(off) > hw + 0.01:
						y = minf(c.y - 0.05, land_y(p.x, p.z) + 0.03)
					st.set_uv(Vector2(float(i), off))
					st.set_uv2(Vector2(hw, 0.0))
					st.add_vertex(Vector3(p.x, y, p.z))
				rows += 1
			for k in rows - 1:
				for q in 4:
					var a := k * 5 + q
					st.add_index(a)
					st.add_index(a + 5)
					st.add_index(a + 1)
					st.add_index(a + 1)
					st.add_index(a + 5)
					st.add_index(a + 6)
			st.generate_normals()
			var mesh := st.commit()
			var mi := MeshInstance3D.new()
			mi.name = "Road"
			mi.mesh = mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2600.0
			add_child(mi)
			if land:
				faces.append_array(mesh.get_faces())
	# Shirin's ring of streets: the road's own asphalt, drawn and felt (the model's streets stand on a raised
	# platform that is not under the whole ring), on a retaining wall down to the land where it stands high
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.66, 0.63, 0.58)
	wall.roughness = 0.92
	_ring_mat = _shader("shr_road", {"asphalt": load(DIR + "asphalt.webp")}, true)
	if shirin:
		shirin.dress_road(_ring_mat)
	var nl := loop.line.size()
	for s0 in range(0, nl, 300):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sw := SurfaceTool.new()
		sw.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 0
		var upto := mini(s0 + 300, nl)
		for i_ in range(s0, upto + 2, 2):
			var i := mini(i_, upto)                       # (an odd number of points: the last step is a short one, or the ring stays open)
			if i == upto and i_ > upto and (upto - s0) % 2 == 0:
				break
			var j := i % nl
			var c := loop.line[j]
			var r := loop.right_at(j)
			var hw := loop.half[mini(j, loop.half.size() - 1)]
			for off in [-hw - 0.6, -hw, 0.0, hw, hw + 0.6]:
				var p: Vector3 = c + r * off
				st.set_uv(Vector2(float(i), off))
				st.set_uv2(Vector2(hw, 0.5))
				st.add_vertex(Vector3(p.x, c.y + 0.06, p.z))
			for side in [-1.0, 1.0]:
				var q: Vector3 = c + r * side * (hw + 0.6)
				sw.add_vertex(Vector3(q.x, c.y + 0.05, q.z))
				sw.add_vertex(Vector3(q.x, minf(land_y(q.x, q.z), c.y) - 0.4, q.z))
			if rows > 0:
				var a := (rows - 1) * 5
				for q in 4:
					st.add_index(a + q)
					st.add_index(a + q + 5)
					st.add_index(a + q + 1)
					st.add_index(a + q + 1)
					st.add_index(a + q + 5)
					st.add_index(a + q + 6)
				var b := (rows - 1) * 4
				for k in [0, 2]:
					sw.add_index(b + k)
					sw.add_index(b + k + 1)
					sw.add_index(b + k + 4)
					sw.add_index(b + k + 4)
					sw.add_index(b + k + 1)
					sw.add_index(b + k + 5)
			rows += 1
		st.generate_normals()
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.name = "Ring"
		mi.mesh = mesh
		mi.material_override = _ring_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 2600.0
		add_child(mi)
		faces.append_array(mesh.get_faces())
		sw.generate_normals()
		var wm := MeshInstance3D.new()
		wm.name = "RingWall"
		wm.mesh = sw.commit()
		wm.material_override = wall
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wm.visibility_range_end = 1800.0
		add_child(wm)
	for run: Array in _kerbs:
		_kerb(_ring_mat, int(run[0]), int(run[1]), int(run[2]))
	# from the foot of the cloverleaf on, the wheels ride a ribbon laid along the road's own line (up the loop, over
	# the bridge, into Shirin): the model's ramps and deck are drawn, this is what holds the car on them
	var c0 := mini(_ground_end, climb.line.size() - 1)
	for i in range(c0, climb.line.size() - 2, 2):
		var a := climb.line[i]
		var b := climb.line[i + 2]
		var ra := climb.right_at(i) * (climb.half[mini(i, climb.half.size() - 1)] + 0.6)
		var rb := climb.right_at(i + 2) * (climb.half[mini(i + 2, climb.half.size() - 1)] + 0.6)
		faces.append_array([a - ra, b - rb, a + ra, a + ra, b - rb, b + rb])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	floor_.add_child(cs)


var _water: ShaderMaterial
var _lit := {}


## a mesh of the model: each of its materials swapped once for the city-lit one of the same look
func _relight(mesh: Mesh) -> void:
	for k in mesh.get_surface_count():
		var m := mesh.surface_get_material(k) as BaseMaterial3D
		if m == null:
			continue
		if not _lit.has(m):
			var nm := String(m.resource_name).get_slice(".", 0)
			if nm in ["suv_qoradaryo", "Water", "Lagoon", "Laguna", "Pool mosaic"]:
				_lit[m] = _water
			elif nm == "yol6":
				_lit[m] = _shader("north_deck", {"stuff": load(DIR + "stuff.webp"), "noise": load("res://models/samarkand/noise.webp")}, true)
				_beside_bridge(_lit[m])
			elif nm in ["qum", "shagal"]:
				_lit[m] = _shader("north_shore", {"stuff": load(DIR + "stuff.webp"), "noise": load("res://models/samarkand/noise.webp"), "sandy": 1.0 if nm == "qum" else 0.0})
				_beside_bridge(_lit[m])
			else:
				var leaf := m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
				_lit[m] = _shader("north_model_leaf" if leaf else "north_model", {"base": m.albedo_color,
					"tex": m.albedo_texture, "has_tex": m.albedo_texture != null, "metal": m.metallic, "rough": m.roughness,
					"glassy": 1.0 if nm in ["Navy", "Ice", "Smoke", "Champagne", "Housing", "poyezd_oyna"] else 0.0,
					"glow": 1.0 if nm in ["chiroq", "Lamp"] else 0.0})
		mesh.surface_set_material(k, _lit[m])


## the shade the bridge throws, for whatever lies on it, under it and beside it
func _beside_bridge(m: ShaderMaterial) -> void:
	m.set_shader_parameter("br_under", load(DIR + "bridge_under.webp"))
	m.set_shader_parameter("br_deck", load(DIR + "bridge_deck.webp"))
	m.set_shader_parameter("river", load(DIR + "river.webp"))


## The bridge over the river (tools/shirin/film/bridge.py): near by with its ropes, posts and bolts, from further off a plain copy; the
## cables are the same from everywhere.
func _build_bridge(root: Node3D, phone: bool) -> void:
	var lib := load(DIR + "bridge.res") as MeshLibrary
	var skin := _shader("shr_bridge", {"stuff": load(DIR + "stuff.webp"), "stuffn": load(DIR + "stuffn.webp"), "noise": load("res://models/samarkand/noise.webp")}, true)
	var rope := _shader("shr_rope", {})
	var way := _shader("north_deck", {"stuff": load(DIR + "stuff.webp"), "noise": load("res://models/samarkand/noise.webp")}, true)
	_beside_bridge(way)
	_beside_bridge(skin)
	_beside_bridge(rope)
	for i in lib.get_item_list():
		var part := lib.get_item_name(i)
		var mi := MeshInstance3D.new()
		mi.name = "Bridge_" + part
		mi.mesh = lib.get_item_mesh(i)
		mi.material_override = rope if part in ["wire", "cable"] else way if part == "road" else skin
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		_bridge[part] = mi


var _bridge := {}      ## its pieces by name


## near the bridge its fine pieces are drawn, further off the plain copy (its middle is far from its ends: the distance is to its line)
func _step_bridge(eye: Vector3) -> void:
	if _bridge.is_empty():
		return
	var e := Vector2(eye.x - 3809.71, -(eye.z + 5362.09))
	var x := e.x * 0.96849 - e.y * 0.24904
	var y := e.x * 0.24904 + e.y * 0.96849
	var d := Vector3(maxf(absf(x + 60.0) - 90.0, 0.0), y - clampf(y, -332.0, 500.0), maxf(eye.y + 52.0, 0.0)).length()
	var near := d < (160.0 if Phone.on() else 320.0)
	_bridge.main.visible = near
	_bridge.small.visible = d < (90.0 if Phone.on() else 170.0)
	_bridge.wire.visible = d < (70.0 if Phone.on() else 150.0)
	_bridge.far.visible = not near and d < 3200.0
	_bridge.cable.visible = d < 3200.0


## Shirin itself: its quarters, river and bridge (shirin.glb, in pieces of 400 m), its trees and cars (protos.glb, many
## of each), and what the wheels and the feet feel of it (solid.dat)
func _build_shirin(floor_: StaticBody3D) -> void:
	var root := Node3D.new()
	root.name = "Shirin"
	root.position = origin
	add_child(root)
	var phone := Phone.on()
	# near: the pieces as they are, to NEAR; past it a copy with a tenth of the triangles (shirin_far.glb)
	var near := 300.0 if phone else 450.0
	var reach := 1800.0 if phone else 3000.0
	var scene := (load(DIR + "shirin.glb") as PackedScene).instantiate()
	root.add_child(scene)
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var small := String(mi.name).begins_with("small")
		mi.visibility_range_end = (220.0 if phone else 380.0) if small else near
		mi.visibility_range_end_margin = 30.0 if small else 40.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var far_scene := (load(DIR + "shirin_far.glb") as PackedScene).instantiate()
	root.add_child(far_scene)
	# the model's materials lit as the city is lit (dark at night, windows alight), and the river, the lagoon and the
	# pools as live water of the city's own sky
	_water = _shader("north_water", {"noise": load("res://models/samarkand/noise.webp")})
	_beside_bridge(_water)
	for sc in [scene, far_scene]:
		for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
			_relight(mi.mesh)
	for mi in far_scene.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_begin = near
		mi.visibility_range_begin_margin = 40.0
		mi.visibility_range_end = reach
		mi.visibility_range_end_margin = 200.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_bridge(root, phone)
	# the district as the project's film shows it
	shirin = Shirin.new()
	shirin.name = "Core"
	root.add_child(shirin)
	shirin.build(load(Shirin.file(phone)), main.city, phone)
	shirin.solids(floor_)
	if _ring_mat:
		shirin.dress_road(_ring_mat)
	# what can be stood on and run into
	var raw := FileAccess.get_file_as_bytes(DIR + "solid.dat").to_float32_array()
	var tris := PackedVector3Array()
	tris.resize(raw.size() / 3)
	for i in tris.size():
		tris[i] = Vector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2]) + origin
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(tris)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	floor_.add_child(cs)


# ---------------------------------------------------------------- the roads as one
## one hangs on the next: Shirin's ring, the way out to it, the road up from the roundabout, the loop on the mountain
func ways() -> Array[Way]:
	return [loop, climb, pass_.up, pass_.ring]


## where on a's road the next one towards b is reached, and where on that one comes out
func _gate(i: int, way: int) -> Vector2:
	var g: Vector2 = [Vector2(join, climb.length), Vector2(HillPass.FORK, 0.0), Vector2(pass_.up.length, pass_.join)][i if way > 0 else i - 1]
	return g if way > 0 else Vector2(g.y, g.x)


## the stretches from a to b: [way, from, to]
func route(a: Spot, b: Spot) -> Array:
	var w := ways()
	var i := w.find(a.way)
	var k := w.find(b.way)
	var out := []
	var s := a.s
	while i != k:
		var way := signi(k - i)
		var g := _gate(i, way)
		out.append([w[i], s, g.x])
		s = g.y
		i += way
	out.append([w[k], s, b.s])
	return out


## the nearest place on any of them
func place(p: Vector3, was: Spot = null) -> Spot:
	var a := loop.near(p, int(was.s) if was and was.way == loop else -1)
	var b := climb.near(p, int(was.s) if was and was.way == climb else -1)
	# (where the road passes over the ring on the bridge, the height says which one is meant)
	var ay := absf(p.y - loop.at(a.x).y)
	var by_ := absf(p.y - climb.at(b.x).y)
	var best := Spot.new(loop, a)
	if a.z - loop.wide(a.x) > b.z - climb.wide(b.x) + 0.2 or (absf(a.z - b.z) < 12.0 and by_ + 3.0 < ay):
		best = Spot.new(climb, b)
	if pass_.by(p):
		for w: Way in [pass_.up, pass_.ring]:
			var c := w.near(p, int(was.s) if was and was.way == w else -1)
			if c.z - w.wide(c.x) < best.d - best.way.wide(best.s) - (0.2 if was and was.way != w else -0.2):
				best = Spot.new(w, c)
	return best


## metres by road from one place to another, and which way to set off (+1 along the first one's road, -1 back)
func by_road(a: Spot, b: Spot) -> Vector2:
	var sum := 0.0
	var way := 0.0
	for l: Array in route(a, b):
		var g: float = (l[0] as Way).gap(l[1], l[2])
		sum += absf(g)
		if way == 0.0 and absf(g) > 0.01:
			way = signf(g)
	return Vector2(sum, way)


## the place d metres on along the way from a to b: [way, s, direction]
func toward(a: Spot, b: Spot, d: float) -> Array:
	var l: Array
	var g := 0.0
	for q: Array in route(a, b):
		l = q
		g = (l[0] as Way).gap(l[1], l[2])
		if d < absf(g):
			break
		if q[0] != b.way:
			d -= absf(g)
	return [l[0], float(l[1]) + signf(g) * minf(d, absf(g)), signf(g)]


## set a car on the road, still, facing along it
func put(c: Car, way: Way, s: float, off: float, back := false) -> void:
	var f := way.along(s) * (-1.0 if back else 1.0)
	c.freeze = false
	c.sleeping = false
	c.global_transform = Transform3D(Basis.looking_at(-f, Vector3.UP), way.at(s, off) + Vector3.UP * 0.35)
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	c.idle()
	if c == main.car and main.sound:
		main.sound._prev_vel = Vector3.ZERO                 # being set down is not a crash


# ---------------------------------------------------------------- every tick
## whether the player is out here now, and all that goes on around them
func physics(dt: float) -> void:
	var c: Car = main.car
	var p: Vector3 = c.global_position if c else main.hero.global_position
	for i in range(_loose.size() - 1, -1, -1):
		var m: Array = _loose[i]
		m[1] -= dt
		if m[1] <= 0.0:
			if is_instance_valid(m[0]):
				m[0].queue_free()
			_loose.remove_at(i)
	var up := p.z < City.Z0 + (1.0 if here else -1.0) and beyond_city(Vector3(p.x, p.y, minf(p.z, City.Z0 - 1.0)))
	if up != (main.mountain != null):
		main.mountain = self if up else null
		if not up:
			here = null
			slide_time = 0.0
		main.on_hills(up)
	pass_.physics(dt, c)
	if not up:
		pass_.look(null, p)
		return
	here = place(p, here)
	pass_.look(here, p)
	_radar_t = maxf(_radar_t - dt, 0.0)
	if c:
		_radar(c)
		var v := c.linear_velocity
		if v.length() > 7.0 and absf(v.dot(c.global_basis.x)) > 3.0 and c.ground_contact_ratio > 0.4:
			slide_time += dt
			best_slide = maxf(best_slide, slide_time)
		else:
			slide_time = 0.0
	# in the river, under the land, or far out over the fields
	var wet := p.y < origin.y - 1.2 and p.z < origin.z + 900.0 or shirin.in_water(p)
	if wet or p.y < land_y(p.x, p.z) - 6.0 or (here.d > ROAM and not shirin.inside(p.x, p.z)):
		_lost_t += dt
		if _lost_t > 2.2:
			_back_on_road(wet)
	else:
		_lost_t = 0.0
	if here.way == pass_.ring and not _been_up:
		_been_up = true
		main.show_msg("Togʻ yoʻli: qoya boʻylab halqa, 1,7 km. Chetida jarlik bor", 5.0)
	if main.police.stars > 0:
		_flee(dt, c)


func _back_on_road(wet := false) -> void:
	_lost_t = 0.0
	if main.car:
		var c: Car = main.car
		put(c, here.way, here.s, 0.0)
		if wet:
			c.hit(6.5)
	else:
		main.hero.global_position = here.at() + Vector3.UP * 0.2
		main.hero.velocity = Vector3.ZERO
		main.hero.reset_physics_interpolation()
	main.show_msg("Qoradaryoga tushib ketdingiz — yo‘lga qaytarildingiz" if wet else "Yo‘ldan uzoqlashib ketdingiz — yo‘lga qaytarildingiz", 3.5)


## the speed cameras: too fast past one and the police know
func _radar(c: Car) -> void:
	if _radar_t > 0.0 or here.way != loop or c.speed_kmh() < RADAR_KMH:
		return
	for r in RADARS:
		if absf(loop.gap(here.s, r)) < 4.0:
			_radar_t = 10.0
			main.police.add_star()
			main.show_msg("Radar: %d km/soat, chegara %d. Yulduz qo‘shildi!" % [int(c.speed_kmh()), int(RADAR_KMH)], 3.5)
			return


## on the run out here the search gets bigger the longer it goes on
func _flee(dt: float, c: Car) -> void:
	if c and c.linear_velocity.length() > 9.0 and main.police._unseen < 1.0:
		_flee_t += dt
		if _flee_t > 20.0:
			_flee_t = 0.0
			if main.police.stars < 5:
				main.police.add_star()
	else:
		_flee_t = maxf(_flee_t - dt * 0.3, 0.0)


## every drawn frame: the dust off the shoulder
func draw(dt: float) -> void:
	var lens := get_viewport().get_camera_3d()
	if lens:
		_step_bridge(lens.global_position)
		pass_.step(lens.global_position)


# ---------------------------------------------------------------- the police out here
## a police car comes up from behind (or down the road from ahead) where the player cannot see it appear
func police_spawn(po: Police) -> void:
	var p := place(po._player_pos())
	var c: Car = main.car
	var way := 1.0
	if c and c.linear_velocity.length() > 3.0:
		way = signf(c.linear_velocity.dot(p.way.along(p.s)))
	var back := randf_range(90.0, 140.0)
	var w := p.way
	var s := p.s - way * back
	if not w.closed and s > w.length:                       # (coming from the ring at its end)
		var ring: Way = loop if w == climb else pass_.ring
		s = (join if w == climb else pass_.join) + (s - w.length)
		w = ring
		way = -1.0
	elif not w.closed and s < 6.0:
		s = 6.0 if p.s > 60.0 else p.s + back
		if p.s <= 60.0:
			way = -1.0
	po.spawn_unit_at(w.at(s, w.lane_at(s) * way) + Vector3.UP * 0.4, w.along(s) * way, 18.0)


## along the road after the player: aim a little ahead, and brake for what the bend allows
func police_drive(po: Police, u: Dictionary, dt: float) -> bool:
	var c: Car = u.car
	var me := place(c.global_position)
	var goal := here if here else Spot.new(climb, Vector3.ZERO)      # (they have gone back to town: after them)
	var g := by_road(me, goal)
	if g.x < 13.0:
		return false                                        # close by it drives as it does in the city
	var speed := c.linear_velocity.length()
	var a := toward(me, goal, 7.0 + speed * 0.55)
	var aim: Vector3 = (a[0] as Way).at(a[1], clampf(goal.off, -2.4, 2.4) if g.x < 40.0 else (a[0] as Way).lane_at(a[1]) * float(a[2]))
	var l: Vector3 = c.global_transform.affine_inverse() * aim
	var ang := atan2(l.x, l.z)
	var top := 60.0
	for k in 7:
		var d := k * 7.0
		var q := toward(me, goal, d)
		top = minf(top, sqrt(6.4 / maxf(absf((q[0] as Way).turn(q[1])), 0.0012) + 2.0 * 6.0 * d))
	if me.way != goal.way:                                  # the turn at the junction is taken slowly
		top = minf(top, sqrt(36.0 + 2.0 * 6.0 * maxf(absf(me.way.gap(me.s, float(route(me, goal)[0][2]))) - 8.0, 0.0)))
	var th := clampf((top - speed) * 0.5, -1.0, 1.0)
	if u.reverse > 0.0:
		u.reverse -= dt
		c.drive(dt, -1.0, -clampf(ang * 1.8, -1.0, 1.0), false)
		return true
	if th > 0.3 and speed < 1.0:
		u.stuck += dt
		if u.stuck > 1.6:
			u.stuck = 0.0
			u.reverse = 1.4
	else:
		u.stuck = maxf(u.stuck - dt, 0.0)
	c.drive(dt, th, clampf(ang * 2.0, -1.0, 1.0), false)
	return true


## where the Apache comes from: out of the sky ahead, low over the fields
func heli_from(p: Vector3) -> Vector3:
	var w := place(p, here)
	var c: Car = main.car
	var way := signf(c.linear_velocity.dot(w.way.along(w.s))) if c and c.linear_velocity.length() > 3.0 else 1.0
	return w.at(way * 260.0, 90.0) + Vector3.UP * 70.0


## and where it keeps itself: beside the road a little ahead, above the roofs
func heli_goal(p: Vector3) -> Vector3:
	var w := place(p, here)
	var c: Car = main.car
	var f := w.way.along(w.s)
	var v := c.linear_velocity.dot(f) if c else 0.0
	var way := signf(v) if absf(v) > 2.0 else (signf(c.global_basis.z.dot(f)) if c else 1.0)
	var g := w.at(way * 40.0 + clampf(v * 0.8, -20.0, 20.0), 24.0)
	return g + Vector3.UP * 26.0
