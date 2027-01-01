class_name Sitter
extends MeshInstance3D
## Somebody sitting in a car: the people of the street as still meshes (tools/make_sitters.gd), with their own clothes and
## faces. A car that drives about has its driver at the wheel and now and then somebody beside them or behind. Drawn only
## as far as the car's full model is (past that the car is its one-piece copy with dark windows).

const SEEN := 31.0
const DIR := "res://models/sitters/"
const WHEEL_UP := 0.37                ## how far over the hips the hands of the still driver are
## cars with room for somebody behind
const SALOONS := ["chevrolet_cobalt_2014", "chevrolet_gentra", "daewoo_nexia_2", "toyota_corolla_2014", "chevrolet_malibu_2022",
	"hyundai_tucson_2015", "dacia_duster_2010", "generic_sedan_1990", "chevrolet_tahoe_2007"]

static var _mesh := {}
const FLOOR_PAN := 0.2                ## a car's floor above the road
static var _mats := {}

var person: PackedScene
var at := "drive"                     ## drive, ride (beside the driver), back


static func _name_of(sc: PackedScene) -> String:
	return sc.resource_path.get_file().get_basename()


static func known(sc: PackedScene) -> bool:
	return sc != null and ResourceLoader.exists(DIR + _name_of(sc) + "_drive.res")


## the person's own materials, in the order of the still mesh's surfaces
static func _dress_of(sc: PackedScene) -> Array:
	var n := sc.resource_path
	if not _mats.has(n):
		var out := []
		var m := sc.instantiate() as Node3D
		Hero.dress_surfaces(m)
		for mi: MeshInstance3D in Car._meshes(m):
			if mi.skin == null:
				continue
			for s in mi.mesh.get_surface_count():
				out.append(mi.get_surface_override_material(s) if mi.get_surface_override_material(s) else mi.mesh.surface_get_material(s))
		_mats[n] = out
		m.free()
	return _mats[n]


## In a low car the feet of somebody sitting so upright would come out under the sills: whatever of them is lower than the
## car's floor (low: how high that is above the hips) is pressed up to it, out of sight in the footwell.
static func _feet_in(m: Mesh, b: Basis, low: float, key: String) -> Mesh:
	var up := Vector3(b.x.y, b.y.y, b.z.y)
	if up.dot(Vector3(0, m.get_aabb().position.y, 0)) >= low:
		return m
	if not _mesh.has(key):
		var out := ArrayMesh.new()
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for j in v.size():
				var h := up.dot(v[j])
				if h < low:
					v[j].y += (low - h) * 0.95 / up.y
			a[Mesh.ARRAY_VERTEX] = v
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(i, m.surface_get_material(i))
		_mesh[key] = out
	return _mesh[key]


## put somebody into car (a Car or a TrafficCar) of model id, whose tyres stand at floor_y in its frame
static func put(car: Node3D, id: String, floor_y: float, sc: PackedScene, seat := "drive") -> Sitter:
	var p: Array = Seat.PLACES.get(id, [])
	if p.is_empty() or not known(sc):
		return null
	var key := _name_of(sc) + ("_drive" if seat == "drive" else "_ride")
	if not _mesh.has(key):
		_mesh[key] = load(DIR + key + ".res")
	var s := Sitter.new()
	s.name = "Sitter_" + seat
	s.person = sc
	s.at = seat
	s.mesh = _mesh[key]
	var mats := _dress_of(sc)
	for i in mini(mats.size(), s.mesh.get_surface_count()):
		s.set_surface_override_material(i, mats[i])
	s.visibility_range_end = SEEN
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	s.lod_bias = Car.lod
	var hip := Vector3(p[2], p[3], p[0] - 0.44)
	if seat != "drive":
		hip.x = -hip.x
	if seat == "back":
		hip += Vector3(0, 0.02, -0.82)
	# the head stays under the roof: leaning back further, then sitting lower, then a slighter person
	var top := s.mesh.get_aabb().end.y
	var room: float = p[4] - 0.03 - hip.y
	var k := 1.0
	var tilt := 0.0
	if top > room:
		tilt = minf(acos(clampf(room / top, -1.0, 1.0)), 0.22 if seat != "back" else 0.1)
		var left := top * cos(tilt) - room
		if left > 0.0:
			var low := minf(left, 0.06)
			hip.y -= low
			k = clampf((room + low) / (top * cos(tilt)), 0.86, 1.0)
	elif seat == "drive":
		hip.y += clampf(p[1] - p[3] - WHEEL_UP, 0.0, minf(0.05, room - top))       # (the hands up to a high wheel)
	s.transform = Transform3D(Basis(Vector3.RIGHT, -tilt).scaled(Vector3.ONE * k), hip + Vector3.UP * floor_y)
	s.mesh = _feet_in(s.mesh, s.transform.basis, FLOOR_PAN - hip.y, "%s %s %s" % [key, id, seat])
	car.add_child(s)
	return s


static func of(car: Node, seat := "drive") -> Sitter:
	return car.get_node_or_null("Sitter_" + seat) as Sitter if car else null


static func all(car: Node) -> Array[Sitter]:
	var out: Array[Sitter] = []
	for s in ["drive", "ride", "back"]:
		var q := of(car, s)
		if q and not q.is_queued_for_deletion():
			out.append(q)
	return out


func leave() -> void:
	name = "Gone"
	visible = false
	queue_free()


static func empty(car: Node) -> void:
	for s in all(car):
		s.leave()


## a driver for a car of the traffic, and by chance those who ride along
static func crew(car: Node3D, id: String, people: Array, rng: RandomNumberGenerator, taxi := false) -> void:
	if people.is_empty():
		return
	var men := people.filter(func(s: PackedScene) -> bool: return not _name_of(s).begins_with("rb_f"))
	# (most of those at the wheel are men)
	var who: Array = men if not men.is_empty() and rng.randf() < 0.72 else people
	var drv: PackedScene = who[rng.randi() % who.size()]
	put(car, id, 0.0, drv)
	var others := people.filter(func(s: PackedScene) -> bool: return s != drv)
	if others.is_empty():
		return
	if rng.randf() < (0.2 if taxi else 0.34):
		var q: PackedScene = others.pop_at(rng.randi() % others.size())
		put(car, id, 0.0, q, "ride")
	if id in SALOONS and not others.is_empty() and rng.randf() < (0.6 if taxi else 0.16):
		put(car, id, 0.0, others[rng.randi() % others.size()], "back")


## the same people in the car that takes this one's place
static func move(from: Node3D, to: Car) -> void:
	for s in all(from):
		put(to, to.model_id, to.floor_y, s.person, s.at)
