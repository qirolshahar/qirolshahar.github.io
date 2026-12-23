extends SceneTree
var failed:=0
func check(ok:bool,what:String)->void:
	if not ok:failed+=1
	print("RESIDUAL ", "PASS " if ok else "FAIL ",what)
func _initialize():go.call_deferred()
func go():
	var lab:Variant=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	for car_id in [0,4]:
		lab.selected=3
		lab.car=car_id
		lab._setup()
		await lab._run()
		lab.place.start_near(0.0,0.0)
		lab.session.restart()
		var s=lab.session
		var car=lab.place.cars[0]
		var after:Dictionary={}
		var before:Dictionary={}
		var prior:=PackedFloat32Array()
		var max_roll:=0.0
		var max_native_spin:=0.0
		var max_settled_turn:=0.0
		var settled_frames:=0
		var max_tyre:=0.0
		var max_rim:=0.0
		var jam_count:=0
		for i in 240:
			s.gas=0.0
			s.hand=1.0
			var f:Dictionary=s.advance(1.0/30.0)
			lab._draw_frame(f)
			if i==20:before=f
			if i==185:after=f
			if i>=145: # the platen is rising, then completely raised
				var o:PackedFloat32Array=s.main()
				var jammed:=0
				for k in 4:
					if car.press_jammed[k]<0.5:continue
					jammed+=1
					max_tyre=maxf(max_tyre,car.press_residual_tyre[k])
					max_rim=maxf(max_rim,car.press_residual_rim[k])
					max_native_spin=maxf(max_native_spin,absf(o[57+18*k]))
					if prior.size()==16:
						var old:=Quaternion(prior[k*4],prior[k*4+1],prior[k*4+2],prior[k*4+3]).normalized()
						var new:=Quaternion(car.press_display_turn[k*4],car.press_display_turn[k*4+1],car.press_display_turn[k*4+2],car.press_display_turn[k*4+3]).normalized()
						var transported:Quaternion=(Quaternion(Basis(old).z,Basis(new).z)*old).normalized()
						max_roll=maxf(max_roll,transported.angle_to(new))
						if i>180 and car.press_settled[k]>0.5:
							max_settled_turn=maxf(max_settled_turn,old.angle_to(new))
							settled_frames+=1
				jam_count=maxi(jam_count,jammed)
				prior=car.press_display_turn.duplicate()
		print("RESIDUAL car=",car_id," tyre=",car.press_residual_tyre," rim=",car.press_residual_rim," jam=",car.press_jammed," sustained max axial step=",max_roll," native residual spin=",max_native_spin," settled full orientation step=",max_settled_turn," settled sample count=",settled_frames)
		check(jam_count>=2 and max_tyre>0.07 and max_rim>0.015,"visible residual rubber and appropriate rim compression after plate fully rises "+str(car_id))
		check(max_roll<0.005 or max_settled_turn<0.002,"no abnormal axial spin in jammed detached wheels after plate rises "+str(car_id))
		check(settled_frames>20 and max_settled_turn<0.002,"settled crushed wheels also stop whole axle wobble after plate rises "+str(car_id))
		var after_memory:PackedFloat32Array=car.press_residual_tyre.duplicate()
		lab._draw_frame(before)
		check(car.press_residual_tyre[0]<0.001 and car.press_residual_tyre[1]<0.001 and car.press_jammed[0]<0.5,"replay before pressure restores undamaged wheels "+str(car_id))
		lab._draw_frame(after)
		check(car.press_residual_tyre[0]>0.025 or car.press_residual_tyre[1]>0.025,"replay after pressure restores saved damage "+str(car_id))
		for r in car.rims:
			var k:int=r[1]
			var mat:ShaderMaterial=r[2][0]
			check(absf(float(mat.get_shader_parameter("press_residual_tyre"))-car.press_residual_tyre[k])<0.001,"shader residual matches recorded state "+str(car_id)+"/"+str(k))
	# Ordinary road stays native; no press jam or shader applied.
	lab.selected=1
	lab.car=0
	lab.speed=56
	lab._setup()
	lab.speed=56
	await lab._run()
	lab.place.start_near(100.0,56.0/3.6)
	lab.session.restart()
	var s=lab.session
	var car=lab.place.cars[0]
	var old:=Quaternion.IDENTITY
	var rotation:=0.0
	for i in 25:
		s.gas=0.35
		s.hand=0.0
		lab._draw_frame(s.advance(1.0/60.0))
		var q:Quaternion=(car.rims[0][4] as Node3D).basis.get_rotation_quaternion()
		if i>0:rotation+=old.angle_to(q)
		old=q
	check(rotation>4.0 and car.rims[0][2][0].get_shader_parameter("press_active")!=true,"ordinary road free rotation unaffected")
	print("RESIDUAL RESULT failures=",failed)
	quit(0 if failed==0 else 1)
