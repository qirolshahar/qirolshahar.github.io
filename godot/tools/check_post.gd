extends SceneTree
# Validate the exported world coordinates, not just the raw local accessors.
var bounds:=AABB()
var count:=0
func scan(n:Node,xf:Transform3D) -> void:
	if n is Node3D:xf=xf*n.transform
	if n is MeshInstance3D:
		var box:AABB=xf*n.get_aabb()
		bounds=box if count==0 else bounds.merge(box)
		count+=1
	for c in n.get_children():scan(c,xf)
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var file:=args[0] if args.size() else "res://lab/QS_Post.glb"
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file(file,state)!=OK:
		quit(1)
		return
	var node:=doc.generate_scene(state)
	scan(node,Transform3D.IDENTITY)
	node.free()
	print("QS_Post ",bounds)
	var ok:=count>0 and bounds.position.distance_to(Vector3(0,0,-0.245))<0.01 and bounds.end.distance_to(Vector3(1.075,3.01,0.245))<0.01
	quit(0 if ok else 1)
