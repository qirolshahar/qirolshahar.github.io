extends SceneTree
## Actual live solver integration: low-speed, frontal, offset and severe
## impacts. Particle-only checks intentionally use artificial event samples.
var failed:=0
func check(ok:bool,msg:String)->void:
	if not ok:failed+=1
	print("CRASHFX ", "PASS " if ok else "FAIL ",msg)
func _initialize()->void:go.call_deferred()
func go()->void:
	var lab:Variant=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	for case in [[0,12,0],[0,56,0],[1,64,4],[0,180,0]]:
		lab.selected=1
		lab.car=case[0]
		lab.pole=case[2]
		lab.padded=false
		lab.speed=case[1]
		lab._setup()
		lab.speed=case[1]
		await lab._run()
		lab.place.start_near(8.0,float(case[1])/3.6)
		lab.session.restart()
		var s=lab.session
		var car=s.yard.cars[0]
		var anchor_ok:=true
		var fire_ok:=true
		var fire_samples:=0
		var next_puff:=0
		s.fx.audit_emissions=true
		var deepest:=0.0
		var rear:=0.0
		for i in 240:
			var f:Dictionary=s.advance(1.0/60.0)
			if not f.is_empty():lab._draw_frame(f)
			deepest=maxf(deepest,car.depth[0])
			rear=maxf(rear,car.depth[1])
			var q:Vector3=car.pivot.transform.affine_inverse()*car.emission_anchor()
			if not car.whole.grow(0.15).has_point(q):anchor_ok=false
			var fire_local:Vector3=car.pivot.transform.affine_inverse()*car.fire_anchor()
			if not car.whole.grow(0.15).has_point(fire_local):fire_ok=false
			while next_puff<s.fx.audited_births.size():
				fire_samples+=1
				if s.fx.audited_births[next_puff].distance_to(car.fire_anchor())>0.60:fire_ok=false
				next_puff+=1
		var o:PackedFloat32Array=s.main()
		var fx=s.fx
		var local_anchor:Vector3=car.pivot.transform.affine_inverse()*car.emission_anchor()
		print("CRASHFX impact model=",case[0]," speed=",case[1]," offset=",case[2]," hit=",o[28]*3.6," front=",deepest," rear=",rear," bounds=",car.whole," anchor=",local_anchor," fx_counts=", [fx.pools.spark[2],fx.pools.flake[2],fx.pools.glass[2],fx.pools.puff[2]]," fire=",fx.about(0).fire," verdict=",s.verdict())
		check(anchor_ok and fire_ok,"emission and fire source stayed on main wreck at "+str(case[1]))
		if case[1]==180:check(fire_samples>0 and fx.about(0).fire>=0.0,"severe case emits flame/smoke at attached source")
		check(o[28]>1.0,"solver contact occurred at "+str(case[1]))
		check(deepest>=rear-0.05,"frontal deformation stayed localized at "+str(case[1]))
		if case[1]==12:check(fx.about(0).fire<0.0,"no low-speed fire")
		if case[1]==56:check(deepest>0.25 and fx.about(0).fire<0.0,"significant crush, no gratuitous fire")
		if case[1]==64:check(deepest>0.10,"offset deformation present")
	# Controlled event check, independent of the native solver's contact frequency.
	var fx=lab.session.fx
	fx.clear()
	fx.event(PackedFloat32Array([1,0,0,0.5,0,2,0,0,2,0]),[])
	check(fx.pools.flake[2]==0 and fx.pools.glass[2]==0 and fx.pools.spark[2]==0,"minor contact emits no generic debris")
	fx.event(PackedFloat32Array([1,0,0,0.5,0,15,0,0,15,0]),[])
	check(fx.pools.flake[2]<=2 and fx.pools.glass[2]==0,"ordinary impact does not manufacture glass")
	fx.event(PackedFloat32Array([3,0,0,0.5,0,10,0,0,8,0]),[])
	check(fx.pools.glass[2]==44,"real glass event emits bounded fragments")
	print("CRASHFX RESULT failures=",failed)
	lab.queue_free()
	await process_frame
	quit(0 if failed==0 else 1)
