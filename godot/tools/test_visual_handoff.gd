extends SceneTree
## Optional graphical regression (Compatibility renderer, small scene only).
## The two colours are debug materials, not game artwork.
const Batch = preload("res://scripts/geometry_batches.gd")
var camera: Camera3D
var failures := 0
var origin := Vector3(-449,0,-449)

func check(ok: bool, message: String) -> void:
	print("VISUAL_HANDOFF ", "PASS " if ok else "FAIL ", message)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _material(col: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.albedo_color = col
	return out

func _pair(parent: Node3D, xfs: Array, mesh: Mesh) -> Array:
	var bounds := Batch.world_bounds(mesh.get_aabb(), xfs)
	var near := Batch.make_batch(mesh,xfs,bounds)
	near.material_override = _material(Color(1,0.05,0.05))
	near.visibility_range_end = 45.0
	near.visibility_range_end_margin = 3.0
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(near)
	var far := Batch.make_batch(mesh,xfs,bounds)
	far.material_override = _material(Color(0.05,0.05,1))
	far.visibility_range_begin = 45.0
	far.visibility_range_begin_margin = 3.0
	far.visibility_range_end = 160.0
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(far)
	return [near,far]

func _colour(d: float) -> String:
	camera.position = origin + Vector3(0,0,d)
	camera.look_at(origin,Vector3.UP)
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	var c := im.get_pixel(im.get_width()/2,im.get_height()/2)
	if c.r>0.6 and c.g<0.3 and c.b<0.3: return "near"
	if c.b>0.6 and c.r<0.3 and c.g<0.3: return "far"
	return "gap:" + str(c)

## A real project shrub mesh benchmark: keep every placement identical,
## only vary the batching size. This is a submission-count fixture, not a
## claimed full-game FPS benchmark (the camera deliberately sees the sample).
func _plant_groups(parent: Node3D, metres: float, near: Mesh, far: Mesh) -> void:
	var groups := {}
	for bx in range(-2,3):
		for bz in range(-2,3):
			for x in [12,34,56,78]:
				for z in [12,34,56,78]:
					var p := Vector3(bx*90+x,0,bz*90+z)
					var key := Batch.cell(p,metres)
					if not groups.has(key): groups[key]=[]
					groups[key].append(Transform3D(Basis(),p))
	for key in groups:
		var xfs: Array=groups[key]
		var bounds:=Batch.world_bounds(near.get_aabb().merge(far.get_aabb()),xfs)
		var n:=Batch.make_batch(near,xfs,bounds)
		n.material_override=_material(Color(0.7,0.8,0.3))
		n.visibility_range_end=45.0
		n.visibility_range_end_margin=8.0
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(n)
		var f:=Batch.make_batch(far,xfs,bounds)
		f.material_override=n.material_override
		f.visibility_range_begin=45.0
		f.visibility_range_begin_margin=8.0
		f.visibility_range_end=105.0
		f.visibility_range_end_margin=20.0
		f.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(f)

func _render_counts() -> Array:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]

func _benchmark() -> void:
	var near:=City._bush_mesh()
	var far:=City._bush_mesh(true)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size=175.0
	camera.position=Vector3(34,15,56)
	camera.look_at(Vector3(34,0,56),Vector3.FORWARD)
	var prior:=Node3D.new()
	root.add_child(prior)
	_plant_groups(prior,90.0,near,far)
	var before:=await _render_counts()
	prior.queue_free()
	await process_frame
	var current:=Node3D.new()
	root.add_child(current)
	_plant_groups(current,30.0,near,far)
	var after:=await _render_counts()
	check(before[0]>0 and after[0]>0,"actual project shrub mesh submission measured")
	print("VISUAL_HANDOFF SHRUB_FIXTURE old triangles=",before[0]," draws=",before[1]," new triangles=",after[0]," draws=",after[1])
	current.queue_free()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("VISUAL_HANDOFF requires rendered Compatibility window")
		quit(2)
		return
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.use_occlusion_culling = false
	camera = Camera3D.new()
	camera.far = 300.0
	root.add_child(camera)
	camera.make_current()
	var shape := BoxMesh.new()
	shape.size = Vector3(2,2,2)
	var original := Node3D.new()
	root.add_child(original)
	var xfs := [Transform3D(Basis(),origin), Transform3D(Basis(),origin+Vector3(88,0,88))]
	var pair := _pair(original,xfs,shape)
	var c0 := await _colour(8.0)
	check(c0=="far","large pre-change group uses distant proxy at a close-up view: "+c0)
	original.queue_free()
	await process_frame
	var compact := Node3D.new()
	root.add_child(compact)
	pair = _pair(compact,[xfs[0]],shape)
	_pair(compact,[xfs[1]],shape)
	var now := await _colour(8.0)
	check(now=="near","compact group shows close detail at identical camera/mesh position: "+now)
	var correct_buffer: bool = ((pair[0] as MultiMeshInstance3D).transform * (pair[0] as MultiMeshInstance3D).multimesh.get_instance_transform(0)).is_equal_approx(xfs[0])
	check(correct_buffer,"real Compatibility MultiMesh keeps exact world-space GPU transform")
	var marks: Array[String] = []
	var no_gap := true
	for d in [40.0,43.0,45.0,47.0,49.0,55.0,49.0,47.0,45.0,43.0,41.0,39.0]:
		var mark := await _colour(d)
		marks.append(mark)
		no_gap=no_gap and mark in ["near","far"]
	check(no_gap and marks[0]=="near" and marks[5]=="far" and marks[-1]=="near","outward/inward LOD hysteresis has no missing-pixel gap: "+str(marks))
	compact.queue_free()
	await process_frame
	await _benchmark()
	print("VISUAL_HANDOFF RESULT failures=",failures)
	quit(0 if failures==0 else 2)
