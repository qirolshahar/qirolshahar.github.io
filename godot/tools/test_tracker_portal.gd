extends SceneTree
const Repair=preload("res://scripts/tracker_portal.gd")
func _initialize()->void:
	var model=(load("res://assets/vehicles/chevrolet_tracker_redline.glb") as PackedScene).instantiate()
	var body:MeshInstance3D=model.get_node("BodyShell")
	var before:ArrayMesh=body.mesh
	var door=model.get_node("D_L")
	var di=door.mesh if door is MeshInstance3D else null
	var old:Array=before.call("_get_surfaces")
	Repair.apply(model)
	var after:ArrayMesh=body.mesh
	var now:Array=after.call("_get_surfaces")
	var keep:=true
	for i in old.size():
		if i==10:continue
		var a:Dictionary=old[i]
		var b:Dictionary=now[i]
		if a!=b:keep=false
	print("PORTAL removed=",Repair.removed_triangles," count_before=",before.surface_get_array_index_len(10)," count_after=",after.surface_get_array_index_len(10)," others_identical=",keep," old_lods=",old[10].lods.size()," new_lods=",now[10].lods.size()," bounds=",before.get_aabb()==after.get_aabb()," door_unchanged=",di==door.mesh)
	var ok=Repair.removed_triangles>100 and keep and before.get_aabb()==after.get_aabb() and old[10].lods.size()==now[10].lods.size() and di==door.mesh
	model.free()
	quit(0 if ok else 1)
