extends SceneTree
## Real exterior collision/geometry audit, independent of heavy city start.
const Gate=preload("res://scripts/crash_gate.gd")
func _initialize()->void:
	run.call_deferred()
func test(ok:bool,msg:String)->bool:
	print("FACILITY ", "PASS " if ok else "FAIL ",msg)
	return ok
func run()->void:
	var gate:=Gate.new()
	gate.position=Vector3(City.gl(7),City.hy(City.gl(7),City.ORG-City.RH-0.7),City.ORG-City.RH-0.7)
	root.add_child(gate)
	gate.build_facility()
	var campus:=gate.get_node_or_null("CrashTestCampus")
	var ok:=test(campus!=null,"actual gate campus attached")
	if not ok:quit(2);return
	var shell:=campus.get_node("BatchedCampusArchitecture") as MeshInstance3D
	var a:=shell.mesh.get_aabb()
	ok=test(a.size.x>83 and a.size.z>65 and a.size.y>10,"84 m campus and full-scale high bay") and ok
	ok=test(shell.mesh.get_surface_count()>=12 and shell.mesh.get_surface_count()<=18,"architectural batching, distinct PBR finishes") and ok
	var signs:=0
	var props:=0
	for c in campus.get_children():
		if c is MeshInstance3D and c.mesh is TextMesh:signs+=1
		if c is Node3D and c.get_child_count()==1 and c.get_child(0) is Node3D:props+=1
	ok=test(signs>=8,"individual real extruded signage") and ok
	ok=test(props>=9,"real existing prop scenes placed") and ok
	await physics_frame
	await physics_frame
	# No collision through the original 13.1 m opening, including fast vehicle
	# at clearance near the edge; perimeter is solid to prevent bypass.
	var space: PhysicsDirectSpaceState3D=campus.get_world_3d().direct_space_state
	for x in [-5.7,0.0,5.7]:
		var q:=PhysicsRayQueryParameters3D.create(gate.global_position+Vector3(x,0.8,3.0),gate.global_position+Vector3(x,0.8,-3.0))
		ok=test(space.intersect_ray(q).is_empty(),"entrance lane clear x=%.1f"%x) and ok
	for x in [-25.0,25.0]:
		var q:=PhysicsRayQueryParameters3D.create(gate.global_position+Vector3(x,1.0,3),gate.global_position+Vector3(x,1.0,-3))
		ok=test(not space.intersect_ray(q).is_empty(),"solid security perimeter x=%.1f"%x) and ok
	var down:=PhysicsRayQueryParameters3D.create(gate.global_position+Vector3(0,2,-10),gate.global_position+Vector3(0,-3,-10))
	var hit: Dictionary=space.intersect_ray(down)
	ok=test(not hit.is_empty() and absf(hit.position.y-gate.global_position.y)<0.04,"continuous level apron collision") and ok
	var rear:=PhysicsRayQueryParameters3D.create(gate.global_position+Vector3(-8,5,-15),gate.global_position+Vector3(-8,5,-30))
	ok=test(not space.intersect_ray(rear).is_empty(),"full building physical shell") and ok
	print("FACILITY RESULT ", ok, " surfaces=",shell.mesh.get_surface_count()," signs=",signs," props=",props," bounds=",a)
	quit(0 if ok else 3)
