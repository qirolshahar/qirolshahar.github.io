extends SceneTree
## Native Godot regression of actual City/BldGen instancing and quality controls.
## No complete city or expensive render required; use low-cost geometry fixtures.
const Batch = preload("res://scripts/geometry_batches.gd")
const Pace = preload("res://scripts/graphics_pace.gd")
var errors := 0

func check(ok: bool, message: String) -> void:
	print("VISUAL_BUDGET ", "PASS " if ok else "FAIL ", message)
	if not ok: errors += 1

func _same_pair(near: MultiMeshInstance3D, far: MultiMeshInstance3D) -> bool:
	return near.position.is_equal_approx(far.position) \
		and near.multimesh.custom_aabb.is_equal_approx(far.multimesh.custom_aabb) \
		and is_equal_approx(near.visibility_range_end, far.visibility_range_begin) \
		and is_equal_approx(near.visibility_range_end_margin, far.visibility_range_begin_margin) \
		and near.visibility_range_fade_mode == far.visibility_range_fade_mode

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var root_mesh := BoxMesh.new()
	root_mesh.size = Vector3(1,2,1)
	var piece := BoxMesh.new()
	piece.size = Vector3(3,1,2)
	var coarse := BoxMesh.new()
	coarse.size = Vector3(2,3,1.0)
	var part := Transform3D(Basis(Vector3.UP, 0.37), Vector3(0,1.5,0.2))
	var xfs := [Transform3D(Basis(Vector3.UP,0.7).scaled(Vector3.ONE*1.2), Vector3(-411,7,313)),
		Transform3D(Basis(Vector3.UP,1.7).scaled(Vector3.ONE*0.8), Vector3(-399,9,322))]
	var bounds := Batch.world_bounds(Batch.family_bounds([[root_mesh,Transform3D.IDENTITY],[piece,part],[coarse,Transform3D.IDENTITY]]),xfs)
	var m := Batch.make_batch(piece,xfs,bounds,part,[Color(0.3,0.2,0.1,0.8),Color(0.8,0.1,0.2,0.3)])
	root.add_child(m)
	var exact := true
	for i in xfs.size():
		# Near/far anchoring must not change position, rotation, texture coordinates
		# or custom per-instance colour (the latter drives the building shader).
		var xf: Transform3D = (xfs[i] as Transform3D)*part
		exact = exact and (m.transform*Batch.local_transform(xfs[i],part,m.position)).is_equal_approx(xf)
		# The headless dummy renderer does not retain MultiMesh GPU buffers.
		# Verify buffers too when tests run in a real Compatibility viewport.
		if DisplayServer.get_name() != "headless":
			exact = exact and (m.transform*m.multimesh.get_instance_transform(i)).is_equal_approx(xf)
		var instance_box := xf*piece.get_aabb()
		var shared := (m.transform*m.multimesh.custom_aabb).grow(0.001)
		exact = exact and shared.encloses(instance_box)
	var custom_ok := m.multimesh.use_custom_data
	if DisplayServer.get_name() != "headless":
		custom_ok = custom_ok and absf(m.multimesh.get_instance_custom_data(0).a-0.8)<0.002
	check(exact and custom_ok,"anchoring preserves full world transforms and custom-data setup; conservative AABB contains all geometry")

	# Actual scenery registration: both fixtures are in one old 90 m city
	# block but the player stands by its farthest corner. A near-range of 45 m
	# from the old block centre discarded close detail even right at the player.
	var p0 := Vector3(-449,0,-449)
	var p1 := Vector3(-361,0,-361)
	var old_mid := (p0+p1)*0.5
	check(City._chunk(p0)==City._chunk(p1) and p0.distance_to(old_mid)>60.0 and Batch.cell(p0,City.SMALL_PROP_CELL)!=Batch.cell(p1,City.SMALL_PROP_CELL),
		"old 90 m grouping radius %.2f m vs 30 m cell bound %.2f m (worst horizontal half-diagonal)" % [p0.distance_to(old_mid),City.SMALL_PROP_CELL*sqrt(2.0)*0.5])
	var city := City.new()
	city.light = true
	root.add_child(city)
	city._rng.seed = 3
	city._mats["bush"] = StandardMaterial3D.new()
	city._tree_parts["poplar"] = [[root_mesh,Transform3D.IDENTITY,null],[piece,part,null]]
	city._tree_imp["poplar"] = coarse
	for p in [p0,p1]:
		city._tree(p,1.0,"poplar")
		city._bush(p,Vector3.ONE)
		city._prop_parts["test_prop.glb"] = [[piece,part]]
		city._prop("test_prop.glb",p,0.4)
	# Include the honest real-broadleaf path: it has no billboard proxy.
	city._tree_parts["linden"] = [[root_mesh,Transform3D.IDENTITY,null]]
	city._tree(Vector3(-100,0,-110),1.0,"linden")
	check(city._tree_xf.size()==3 and city._bush_xf.size()==2 and city._prop_xf.size()==2,"real tree/bush/prop registration subdivides a problematic long block")
	city._flush_trees()
	city._flush_bushes()
	city._flush_props()
	city.set_landscape_quality(1)
	var good := city._tree_pairs.size()==3 and city._bush_pairs.size()==2
	for pair in city._tree_pairs:
		var far: MultiMeshInstance3D = pair[1]
		for near in pair[0]:
			good=good and (_same_pair(near,far) if far else near.visibility_range_end==150.0)
	for pair in city._bush_pairs:
		good=good and _same_pair(pair[0],pair[1])
		var near := pair[0] as MultiMeshInstance3D
		var closest := minf(near.position.distance_to(City.lift(p0)),near.position.distance_to(City.lift(p1)))
		good=good and closest<2.0 and closest<near.visibility_range_end-near.visibility_range_end_margin
	check(good,"real near/far tree and bush batches share exact bounds/centre, transition and margins; close bush no longer loses detail")
	var props_good := city._landscape_prop_batches.size()==2
	for entry in city._landscape_prop_batches:
		var prop: MultiMeshInstance3D=entry[0]
		var closest := minf(prop.position.distance_to(City.lift(p0)),prop.position.distance_to(City.lift(p1)))
		props_good=props_good and closest<4.0 and prop.visibility_range_end==60.0
	check(props_good,"medium preset preserves 60 m street-object range with close objects now centered in compact cells")
	Sleeper.tiny(city)
	check((city._tree_pairs[0][1] as MultiMeshInstance3D).visibility_range_end==150.0,"general tiny-object culling cannot overwrite managed near/far ranges")
	city.set_landscape_quality(4)
	var high_good := true
	for pair in city._tree_pairs:
		var far: MultiMeshInstance3D = pair[1]
		if far: high_good=high_good and far.visibility_range_end==260.0
		for near in pair[0]:
			high_good=high_good and (_same_pair(near,far) if far else near.visibility_range_end==260.0 and is_equal_approx(near.lod_bias,1.45))
	for entry in city._landscape_prop_batches:
		high_good=high_good and (entry[0] as MultiMeshInstance3D).visibility_range_end==110.0
	check(high_good,"Ultra restores 260 m tree / 110 m street-object limits on Compatibility without desynchronizing pairs")
	# BldGen uses per-instance shader custom data for materials. Test actual
	# batch routine and both low/high static wall visibility budgets.
	var gen := BldGen.new(city,true)
	gen._multimesh(root_mesh, StandardMaterial3D.new(), [[xfs[0],Color(0.1,0.2,0.3,0.4)]], 940.0, true)
	gen._multimesh(piece, null, [[xfs[1],Color(0.5,0.6,0.7,0.8)]],105.0)
	gen.set_landscape_quality(4,1450.0)
	check(gen._wall_batches[0].visibility_range_end==1450.0 and gen._actual_window_batches[0].visibility_range_end==190.0,
		"high preset extends true skyline and window geometry in actual BldGen batches")

	var dt_fast := 1.0/60.0
	var dt_slow := 1.0/15.0
	var old_rate := (1.0/dt_fast + 1.0/dt_slow)/2.0
	var measured := Pace.rate(2,Pace.sample_time(dt_fast)+Pace.sample_time(dt_slow))
	check(is_equal_approx(measured,24.0) and old_rate>26.0 and measured<26.0,
		"alternating 60/15 FPS: old estimator %.1f, correct %.1f FPS" % [old_rate,measured])
	check(is_equal_approx(Pace.rate(4,Pace.sample_time(0.25)*4.0),4.0),"sustained extremely slow frames remain visible to the governor")
	var fixed := Pace.fixed_compatibility(4,false)
	check(fixed[0]==1.0 and fixed[1]==Viewport.MSAA_4X and Pace.fixed_compatibility(0,false)[0]<1.0 and Pace.ultra_scale(1080.0)==2.0,
		"explicit high preset retains full-size 4× MSAA on capable Compatibility hardware; low preset cheaper")
	print("VISUAL_BUDGET RESULT failures=",errors)
	quit(0 if errors==0 else 2)
