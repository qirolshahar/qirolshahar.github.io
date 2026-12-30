class_name CityShade
extends Node3D
## The shade of cars and people on Samarkand's streets. The city's own light and shade are worked out beforehand and its
## ground takes no shadow maps, so what moves lays its own: the three nearest cars are worked out in the ground itself
## (over kerbs and all, City.set_cars), every other car and everybody on foot has a sheet under them, all in one draw.

const MOST := 110
const CAR_FAR := 110.0
const FOLK_FAR := 60.0

var main: Node
var _mm: MultiMesh
var _mi: MultiMeshInstance3D
var _still := {}              ## a resting car -> its sheet's place
var shown := 0
var _on := {}                 ## a car -> how much of its shade the ground itself draws (0..1); the rest is its sheet's
var _was := 0


func setup(m: Node) -> void:
	main = m
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	var p := PlaneMesh.new()
	p.size = Vector2.ONE
	_mm.mesh = p
	_mm.instance_count = MOST
	_mm.visible_instance_count = 0
	_mi = MultiMeshInstance3D.new()
	_mi.multimesh = _mm
	_mi.material_override = main.city.mats.shade
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.layers = RoadMirror.LAYER_NO_MIRROR
	_mi.custom_aabb = AABB(Vector3(-3000, -300, -3000), Vector3(6000, 900, 6000))
	add_child(_mi)


## height of the car's roof above the ground
static func tall(c: Node3D) -> float:
	if not c.has_meta("tall"):
		var top := 0.0
		var inv := c.global_transform.affine_inverse()
		for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh:
				var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
				if b.size.y < 3.5:
					top = maxf(top, b.end.y)
		c.set_meta("tall", clampf(top, 1.1, 2.9))
	return c.get_meta("tall")


## flat on the ground under something, turned as it is
static func _under(xf: Transform3D) -> Transform3D:
	var p := xf.origin
	var up := Vector3.UP
	if City.inside(p.x, p.z):
		var s := City.slope_at(p.x, p.z, p.y + 0.8)
		up = Vector3(-s.x, 1.0, -s.y).normalized()
	elif p.z < City.Z0:
		up = xf.basis.y.normalized() if xf.basis.y.y > 0.7 else Vector3.UP
	var f := xf.basis.z.slide(up).normalized()
	return Transform3D(Basis(up.cross(f), up, f), Vector3(p.x, City.walk_y(p.x, p.z, p.y + 0.8), p.z))


func step() -> void:
	var cam: Camera3D = main.cam
	if cam == null or not main.city.visible:
		_mi.visible = false
		return
	_mi.visible = true
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var near: Array = []
	for list: Array in [main.cars, main.traffic.cars, main.police.units.map(func(u): return u.car)]:
		for c in list:
			if not is_instance_valid(c) or not c.visible:
				continue
			var to: Vector3 = c.global_position - eye
			var d := to.length_squared()
			if d < CAR_FAR * CAR_FAR and (d < 400.0 or to.dot(fwd) > -4.0) and absf(to.y) < 60.0:
				# (whoever has the exact shade keeps it until another is clearly nearer: no handing to and fro)
				near.append([d * (0.6 if _on.has(c.get_instance_id()) else 1.0) if c != main.car else -1.0, c])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var inv: Array = []
	var box: Array = []
	var n := 0
	var exact: int = 0 if main.quality == 0 else 3
	var now := Time.get_ticks_msec()
	var pace := clampf((now - _was) * 0.001, 0.0, 0.1) / 0.35
	_was = now
	var first := 0
	var on := {}
	for e in near:
		var c: Node3D = e[1]
		var xf := c.get_global_transform_interpolated()
		var hw: float = c.half_width * 0.97
		var hl: float = c.length * 0.49
		var h := tall(c)
		var id := c.get_instance_id()
		var want: bool = first < exact and e[0] < 1600.0 and (City.inside(xf.origin.x, xf.origin.z) or xf.origin.z < City.Z0)
		if want:
			first += 1
		var k: float = _on.get(id, 1.0 if e[0] < 0.0 else 0.0)
		k = move_toward(k, 1.0 if want else 0.0, pace)
		if k > 0.0 and inv.size() < 4:
			on[id] = k
			inv.append(Projection(xf.affine_inverse()))
			box.append(Vector4(hw, hl, h, k))
			if k >= 1.0:
				continue
		else:
			k = 0.0
		if n >= MOST - 40:
			break
		var at: Transform3D
		var rest: bool = c is Car and c.freeze
		if rest and _still.has(id) and (_still[id][1] as Vector3).distance_squared_to(xf.origin) < 0.0004:
			at = _still[id][0]
		else:
			at = _under(xf)
			if rest:
				_still[id] = [at, xf.origin]
		_mm.set_instance_transform(n, at)
		_mm.set_instance_custom_data(n, Color(hw, hl, h, 0.4 * (1.0 - k)))
		n += 1
	for pd: Ped in main.traffic.peds:
		if n >= MOST - 1:
			break
		var to := pd.global_position - eye
		if pd.visible and to.length_squared() < FOLK_FAR * FOLK_FAR and to.dot(fwd) > -3.0:
			_folk(n, pd.get_global_transform_interpolated().origin)
			n += 1
	if main.car == null and main.hero and main.hero.is_visible_in_tree() and not main.hero.hold:
		_folk(n, main.hero.get_global_transform_interpolated().origin)
		n += 1
	_on = on
	_mm.visible_instance_count = n
	shown = n + inv.size()
	var cars_in := inv.size()
	while inv.size() < 4:
		inv.append(Projection())
		box.append(Vector4.ZERO)
	main.city.set_cars(cars_in, inv, box)
	if _still.size() > 200:
		_still.clear()


func _folk(i: int, p: Vector3) -> void:
	var at := _under(Transform3D(Basis(), p))
	if p.y < at.origin.y or not City.inside(p.x, p.z):
		at.origin.y = p.y
	_mm.set_instance_transform(i, at)
	_mm.set_instance_custom_data(i, Color(0.35, 0.35, 1.78, 1.0))
