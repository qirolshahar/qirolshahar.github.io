class_name NightGlow
extends Node3D
## The city's night light that does not cost real lights: a warm circle on the ground under every street lamp and
## a soft glow round its head, and for the cars near you their headlights' glow, the white patch the beams throw on
## the road and red tail lights. Two shaders and a handful of draws for the whole city, so built-in graphics get the
## full night street too; DayNight keeps its few real lights for the lamps and cars right next to the player.

const LAMP_COL := Color(1.0, 0.81, 0.59)
const HEAD_COL := Color(1.0, 0.95, 0.85)
const SHOP_COL := Color(1.0, 0.9, 0.75)
const TAIL_COL := Color(1.0, 0.08, 0.04)
const MAX_CARS := 28
const CAR_RANGE := 140.0

var main: Node
var night := 0.0
var _pool_mat: ShaderMaterial
var _halo_mat: ShaderMaterial
var _lamp_pools: MultiMeshInstance3D
var _lamp_halos: MultiMeshInstance3D
var _car_pools: MultiMeshInstance3D
var _car_halos: MultiMeshInstance3D
var _streak_mat: ShaderMaterial
var _lamp_streaks: MultiMeshInstance3D   ## the lamps mirrored in the wet road
var wet := 0.0
var _tail_glints:MultiMeshInstance3D

static var balls: ShaderMaterial          ## what the glow round a lamp is drawn with, for those outside the town (quarters.gd)
static var lit := false                   ## is it night?

static func lamp_tint(_p: Vector3) -> Color:
	return Color(1.0, 0.73, 0.46)

var _built := false
var lamp_count := 0           ## tests read these
var shop_count := 0
var car_lit := 0
var force_off := false        ## pictures: the same view with and without the glow


func setup(m: Node) -> void:
	main = m
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = load("res://shaders/night_pool.gdshader")
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = load("res://shaders/night_halo.gdshader")
	balls = _halo_mat
	lit = false
	_streak_mat = ShaderMaterial.new()
	_streak_mat.shader = load("res://shaders/night_streak.gdshader")
	_streak_mat.render_priority = 1
	_tail_glints=_mmi(_plane(),_streak_mat,MAX_CARS*2)
	_tail_glints.extra_cull_margin=30.0
	_car_pools = _mmi(_plane(), _pool_mat, MAX_CARS)
	_car_halos = _mmi(_quad(), _halo_mat, MAX_CARS * 4)


func _plane() -> Mesh:
	var p := PlaneMesh.new()
	p.size = Vector2(1, 1)
	return p


func _quad() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	return q


func _mmi(mesh: Mesh, mat: Material, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2000, -200, -2000), Vector3(4000, 800, 4000))
	mi.visible = false
	add_child(mi)
	return mi


## the lamps are placed once, the first time night comes: the ground under each head is found by a ray down
func _build_lamps() -> void:
	_built = true
	var heads: PackedVector3Array = main.city.lamp_heads
	var space := get_world_3d().direct_space_state
	var shops: Array = main.city.shop_fronts
	var n := heads.size()
	var ns := shops.size()
	var pools := MultiMesh.new()
	pools.transform_format = MultiMesh.TRANSFORM_3D
	pools.use_colors = true
	pools.use_custom_data = true
	pools.mesh = _plane()
	pools.instance_count = n + ns
	var streaks := MultiMesh.new()
	streaks.transform_format = MultiMesh.TRANSFORM_3D
	streaks.use_colors = true
	streaks.mesh = _plane()
	streaks.instance_count = n
	var halos := MultiMesh.new()
	halos.transform_format = MultiMesh.TRANSFORM_3D
	halos.use_colors = true
	halos.use_custom_data = true
	halos.mesh = _quad()
	halos.instance_count = n
	for i in n:
		var h := heads[i]
		var gy := h.y - StreetKit.LAMP_EMITTER.y
		var q := PhysicsRayQueryParameters3D.create(h - Vector3(0, 0.6, 0), h - Vector3(0, 11.0, 0))
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var y: float = (hit.position as Vector3).y
			# something high under the lamp (a car, a shelter roof) is not the road: keep the pole's foot
			if y < h.y - 7.0:
				gy = y
		# Within the city, slope the light patch with the street instead of
		# leaving a horizontal rectangle half under the terrain.
		var slope := City.ground_basis(h.x, h.z, h.y) if City.streets(h.x, h.z) else Basis.IDENTITY
		pools.set_instance_transform(i, Transform3D(slope * Basis.from_scale(Vector3(15.0, 1.0, 15.0)), Vector3(h.x, gy + 0.07, h.z)))
		var tint:=lamp_tint(h)
		pools.set_instance_color(i, tint * 0.0)          # (the lamps' light on the ground is worked out beforehand)
		streaks.set_instance_transform(i, Transform3D(slope, Vector3(h.x, gy + 0.1, h.z)))
		streaks.set_instance_color(i, tint * 0.97)
		pools.set_instance_custom_data(i, Color(0, 0, 0, 0))
		halos.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(2.6, 2.6, 2.6)), h))
		halos.set_instance_color(i, tint * 0.89)
		halos.set_instance_custom_data(i, Color(0, 0, 0, 0))
	# the light of every lit shop window spilling onto the pavement in front of it
	for j in ns:
		var sx: Transform3D = shops[j]
		# The high-side building foundation is not the pavement height.
		# Anchor these static light pools directly to the sloping walkway.
		pools.set_instance_transform(n + j, shop_pool(sx))
		pools.set_instance_color(n + j, [SHOP_COL,Color(0.4,0.87,1),Color(1,0.48,0.26)][j%3] * 0.24)
		pools.set_instance_custom_data(n + j, Color(0, 0, 0, 0))
	shop_count = ns
	_lamp_pools = _mmi(_plane(), _pool_mat, 1)
	_lamp_pools.multimesh = pools
	_lamp_halos = _mmi(_quad(), _halo_mat, 1)
	_lamp_halos.multimesh = halos
	_lamp_streaks = _mmi(_plane(), _streak_mat, 1)
	_lamp_streaks.multimesh = streaks
	for mi: MultiMeshInstance3D in [_lamp_pools, _lamp_halos, _lamp_streaks]:
		mi.custom_aabb = AABB(Vector3(-3700, -300, -7700), Vector3(6600, 900, 9700))      # (from the south of the town to Shirin)
	lamp_count = n
	if main._test_mode:
		print("NIGHTGLOW lamps=%d shops=%d" % [n, ns])


## Night window spill follows the current city pavement, never the raised
## building plinth. Shared by the renderer and the geometry regression.
static func shop_pool(sx: Transform3D) -> Transform3D:
	var out := sx.basis.z.normalized()
	var right := sx.basis.x.normalized()
	var c := sx.origin + out * 0.8
	c.y = City.walk_y(c.x, c.z, c.y + 1.0) + 0.05
	return Transform3D(City.ground_basis(c.x, c.z, c.y + 1.0) * Basis(right * 5.5, Vector3.UP, out * 5.5), c)


func set_night(k: float) -> void:
	night = k
	_pool_mat.set_shader_parameter("night", k)
	_halo_mat.set_shader_parameter("night", k)
	var on := k > 0.03 and OS.get_environment("NIGHTGLOW") != "0" and not force_off
	if on and not _built:
		_build_lamps()
	for mi in [_lamp_pools, _lamp_halos, _car_pools, _car_halos]:
		if mi:
			(mi as MultiMeshInstance3D).visible = on
	if on != lit:
		lit = on
		for n in get_tree().get_nodes_in_group("lamp_balls"):
			(n as Node3D).visible = on
	_update_streaks()


## the glow round the lamps of one square outside the town
static func round_heads(heads: PackedVector3Array, mid: Vector3) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = heads.size()
	for i in heads.size():
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(2.6, 2.6, 2.6)), heads[i] - mid))
		mm.set_instance_color(i, lamp_tint(heads[i]) * 0.89)
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = balls
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = lit
	mi.add_to_group("lamp_balls")
	return mi


## the road is wet (0..1): the lamps show in it after dark
func set_wet(w: float) -> void:
	if absf(w - wet) < 0.01 and not (w == 0.0 and wet != 0.0):
		return
	wet = w
	_update_streaks()


func _update_streaks() -> void:
	var k := night * wet
	_streak_mat.set_shader_parameter("k", k)
	if _tail_glints:_tail_glints.visible=k>0.03 and not force_off and OS.get_environment("NIGHTGLOW")!="0"
	if _lamp_streaks:
		_lamp_streaks.visible = k > 0.03 and night > 0.03 and not force_off and OS.get_environment("NIGHTGLOW") != "0" \
			and OS.get_environment("WET_OLD") != "1"


## every frame at night: the lights of the cars nearest the camera
func step() -> void:
	_wet_tyres()
	if night <= 0.03 or not _built or not _car_pools.visible:
		car_lit = 0
		return
	var focus: Vector3 = main.cam.global_position if main.cam else Vector3.ZERO
	var cand: Array = []
	var r2 := CAR_RANGE * CAR_RANGE
	if main.car and is_instance_valid(main.car):
		cand.append([-1.0, main.car])
	for t in main.traffic.cars:
		if is_instance_valid(t) and t.visible:
			var d: float = (t as Node3D).global_position.distance_squared_to(focus)
			if d < r2:
				cand.append([d, t])
	for u in main.police.units:
		var c = u.car
		if is_instance_valid(c):
			cand.append([(c as Node3D).global_position.distance_squared_to(focus), c])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var pools := _car_pools.multimesh
	var halos := _car_halos.multimesh
	var np := 0
	var nh := 0
	var nr:=0
	var tails:=_tail_glints.multimesh
	for e in cand:
		if np >= MAX_CARS:
			break
		var c: Node3D = e[1]
		if c.is_queued_for_deletion():
			continue
		# where the car is drawn this frame (physics moves it between frames)
		var xf := c.get_global_transform_interpolated()
		var b := xf.basis.orthonormalized()
		var fwd := b.z
		var clen: float = c.get("length") if c.get("length") != null else 4.5
		var hw: float = c.get("half_width") if c.get("half_width") != null else 0.9
		# the beams' patch on the road ahead
		var pb := Basis(b.x * hw * 2.6, b.y, fwd * 15.0)
		pools.set_instance_transform(np, Transform3D(pb, xf * Vector3(0, 0.06, clen * 0.5 + 7.6)))
		pools.set_instance_color(np, HEAD_COL * 0.27)
		pools.set_instance_custom_data(np, Color(1, 0, 0, 0))
		np += 1
		# two headlights and two tail lights
		for s in [-1.0, 1.0]:
			if nh + 2 > halos.instance_count:
				break
			halos.set_instance_transform(nh, Transform3D(Basis().scaled(Vector3.ONE * 1.5), xf * Vector3(s * hw * 0.68, 0.72, clen * 0.5 + 0.035)))
			halos.set_instance_color(nh, HEAD_COL * 0.59)
			halos.set_instance_custom_data(nh, Color(fwd.x, fwd.y, fwd.z, 1.0))
			nh += 1
			halos.set_instance_transform(nh, Transform3D(Basis().scaled(Vector3.ONE * 0.9), xf * Vector3(s * hw * 0.74, 0.85, -clen * 0.5 + 0.05)))
			var braking:bool=c is Car and (c.braking>0.03 or c.handbraking)
			halos.set_instance_color(nh,TAIL_COL*(1.0 if braking else 0.61))
			if _tail_glints.visible and nr<tails.instance_count:
				var origin:=xf*Vector3(s*hw*0.74,0.068,-clen*0.5)
				tails.set_instance_transform(nr,Transform3D(Basis.IDENTITY,origin))
				tails.set_instance_custom_data(nr,Color(-fwd.x,0,-fwd.z,1.0))
				tails.set_instance_color(nr,TAIL_COL*(0.98 if braking else 0.58))
				nr+=1
			halos.set_instance_custom_data(nh, Color(-fwd.x, -fwd.y, -fwd.z, 1.0))
			nh += 1
	pools.visible_instance_count = np
	halos.visible_instance_count = nh
	tails.visible_instance_count=nr
	car_lit = np

# Two widening spray fans per moving car. One draw, limited to nearby tyres.
var _mist:MultiMeshInstance3D
func _wet_tyres() -> void:
	if not main.weather or main.weather.wet<0.12 or not main.cam:
		if _mist:_mist.hide()
		return
	if not _mist:
		var spray:=ShaderMaterial.new()
		spray.shader=preload("res://shaders/tyre_mist.gdshader")
		_mist=_mmi(_plane(),spray,36)
	var mm:=_mist.multimesh
	var i:=0
	var vehicles:Array=[]
	if main.car:vehicles.append(main.car)
	vehicles.append_array(main.traffic.cars)
	for vehicle in vehicles:
		if i+2>mm.instance_count:break
		if not is_instance_valid(vehicle) or not vehicle.visible:continue
		var c:=vehicle as Node3D
		var dist:=c.global_position.distance_to(main.cam.global_position)
		if dist>63:continue
		var pose:=c.get_global_transform_interpolated()
		var speed:float=vehicle.speed if c is TrafficCar else vehicle.linear_velocity.dot(pose.basis.z)
		if speed<4:continue
		var strength:float=smoothstep(4.0,21.0,speed)*main.weather.wet*(1.0-smoothstep(38.0,63.0,dist))
		var behind:=-pose.basis.z
		var span:=1.15+minf(speed,48.0)*0.11
		for sign_ in [-1,1]:
			var start:=pose.origin+pose.basis.x*float(sign_)*float(vehicle.half_width)*0.81+behind*float(vehicle.length)*0.32+pose.basis.y*0.078
			var fan:=behind*span+pose.basis.y*(0.32+0.69*strength)+pose.basis.x*float(sign_)*0.22
			mm.set_instance_transform(i,Transform3D(Basis(pose.basis.x*1.12,pose.basis.y,fan),start+fan*0.5))
			mm.set_instance_color(i,Color(0.65,0.72,0.79).lerp(Color(0.33,0.38,0.49),night))
			mm.set_instance_custom_data(i,Color(strength,0.07*i,0,0))
			i+=1
	mm.visible_instance_count=i
	_mist.visible=i>0
