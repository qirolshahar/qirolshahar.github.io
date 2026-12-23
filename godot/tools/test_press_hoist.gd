extends SceneTree
## Actual native lab integration. No mock wheel or crane state is supplied.
var failed:=0
func check(ok:bool,what:String)->void:
	if not ok:failed+=1
	print("PRESSHOIST ", "PASS " if ok else "FAIL ",what)
func _initialize():go.call_deferred()
func go():
	var lab:Variant=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	# Sedan and heavier SUV at their actual press settings.
	for id in [0,4]:
		lab.selected=3
		lab.car=id
		lab._setup()
		await lab._run()
		lab.place.start_near(0.0,0.0)
		lab.session.restart()
		var s=lab.session
		var car=lab.place.cars[0]
		var before:=PackedFloat32Array([0,0,0,0])
		var pinned_frames:=0
		var stable:=true
		var state_ok:=true
		var peak:=0.0
		var punctures:=0
		var squash_peak:=0.0
		for i in 220:
			# Even if the player holds W, powered spin must not continue
			# under an engaged stationary hydraulic press.
			s.gas=1.0 if i>40 and i<135 else 0.0
			s.hand=1.0
			var f:Dictionary=s.advance(1.0/30.0)
			if not f.is_empty():lab._draw_frame(f)
			var o:PackedFloat32Array=s.main()
			peak=maxf(peak,car.depth[3])
			var count:=0
			for r in car.rims:
				var k:int=r[1]
				var pinned:bool=car.press_contact[k]>0.5
				var angle:float=car.press_visible_roll[k]
				if pinned:
					count+=1
					if i>0 and before[k]!=INF and absf(wrapf(angle-before[k],-PI,PI))>0.0001:stable=false
					before[k]=angle
				else:before[k]=INF
				var mat:ShaderMaterial=r[2][0]
				var collapse:float=mat.get_shader_parameter("tyre_collapse")
				squash_peak=maxf(squash_peak,collapse)
				if o[48+18*k]>0.5:punctures+=1
				if collapse<0.0 or collapse>car.net[11+5*k]*0.25+0.01:state_ok=false
				if mat.get_shader_parameter("press_center").distance_to(Vector3(o[40+18*k],o[41+18*k],o[42+18*k]))>0.001:state_ok=false
			if count>0:pinned_frames+=1
		check(peak>0.4 and pinned_frames>5 and punctures>0 and squash_peak>0.035,"native press contact, actual puncture and tyre collapse "+str(id))
		check(stable and state_ok,"no visible axial spin while truly pinched; solver-driven shader bounds "+str(id))
		print("PRESSHOIST metrics model=",id," peak roof=",peak," pinned frames=",pinned_frames," max tyre collapse=",squash_peak," puncture samples=",punctures)
	# Free wheel motion in ordinary driving; no press shader or phase lock.
	lab.selected=1
	lab.car=0
	lab.pole=0
	lab.speed=56
	lab._setup()
	lab.speed=56
	await lab._run()
	lab.place.start_near(80.0,56.0/3.6)
	lab.session.restart()
	var s=lab.session
	var car=lab.place.cars[0]
	var angle:=0.0
	var prior:=0.0
	var normal_shader:=true
	for i in 30:
		s.hand=0.0
		s.gas=0.35
		var f:Dictionary=s.advance(1.0/60.0)
		lab._draw_frame(f)
		var r:Array=car.rims[0]
		var q:Quaternion=(r[4] as Node3D).basis.get_rotation_quaternion()
		var now:=2.0*atan2(q.z,q.w)
		if i>0:angle+=absf(wrapf(now-prior,-PI,PI))
		prior=now
		normal_shader=normal_shader and r[2][0].get_shader_parameter("press_active")!=true
	check(angle>5.0 and normal_shader,"ordinary wheel spins normally, press shader inactive")
	# The four chains are attached to actual corners in both crane orientations.
	for how in [1,2]:
		lab.selected=4
		lab.car=4
		lab.fall=how
		lab.height_m=5
		lab._setup()
		await lab._run()
		lab.session.restart()
		s=lab.session
		car=lab.place.cars[0]
		var y0:float=car.position.y
		var held_frames:=0
		var detached:=false
		var chain_ok:=true
		var saved:Dictionary={}
		var released:Dictionary={}
		var peak_fall:=0.0
		var landed:=false
		for i in 180:
			s.gas=1.0 if i==10 else 0.0
			var f:Dictionary=s.advance(1.0/30.0)
			if not f.is_empty():lab._draw_frame(f)
			var h=lab.place.hoist
			if h.attached:
				held_frames+=1
				if s.time!=0.0 or h.upper.size()!=4 or h.lower.size()!=4:chain_ok=false
				for k in 4:
					if h.hooks[k].position.distance_to(h.lower[k]+car.position)>0.002:chain_ok=false
					if h.links[k].multimesh.visible_instance_count<2:chain_ok=false
				if i==20:saved=f
			else:
				if not detached:released=f
				detached=true
				var o:PackedFloat32Array=s.main()
				peak_fall=maxf(peak_fall,-o[9])
				if s.time>1.5:
					for k in 4:
						if o[56+18*k]>0.5 and o[41+18*k]<1.0:landed=true
				if car.position.length()>0.001:chain_ok=false
		check(y0<-0.3 and held_frames>=30 and detached and peak_fall>6.0 and (s.hits>0 if how==2 else landed) and chain_ok,"actual 4-point hoist, synchronized free-fall, impact orientation "+str(how))
		if not saved.is_empty() and not released.is_empty():
			lab._draw_frame(saved)
			var back_ok:bool=lab.place.hoist.attached and car.position.y<0.0
			lab._draw_frame(released)
			check(back_ok and not lab.place.hoist.attached and car.position.length()<0.001,"replay restores held/released chains and car exactly "+str(how))
		else:check(false,"replay samples present")
		print("PRESSHOIST hoist orientation=",how," held frames=",held_frames," peak drop m/s=",peak_fall," landed=",landed," actual hit=",s.verdict())
	print("PRESSHOIST RESULT failures=",failed)
	quit(0 if failed==0 else 1)
