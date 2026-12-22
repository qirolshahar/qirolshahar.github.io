extends SceneTree
const D = preload("res://lab/dynamics.gd")
var errors := 0
var checks := 0
## "-- 2/4" sweeps every fourth vehicle from the second on, so that four runs side by side cover them all.
var part := 0
var parts := 1

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(description)

func finish(d: D) -> D:
	while not d.done and d.real_t < 21.0:
		d.step()
	check(d.done and d.pos.is_finite() and d.v.is_finite() and d.crush.is_finite() and is_finite(d.result), "bad state %d/%d"%[d.mode,d.vehicle])
	return d

func _initialize() -> void:
	# These checks cover the stroke, energy and loads of all 42 vehicles. The
	# dense front net (lab/softbody.gd) does not change any of them and has
	# its own tests (test_softbody, test_gentra_parts); leaving it out keeps
	# this sweep inside its time limit.
	D.fine_net=false
	for arg in OS.get_cmdline_user_args():
		if "/" in arg:
			part=int(arg.get_slice("/",0))-1
			parts=int(arg.get_slice("/",1))
	var mix:=preload("res://lab/acoustics.gd").new()
	var guided:=D.new(1,0,110)
	guided.padded=true
	guided.configure_post(0)
	var locked:=false
	var lock_angle:=Vector2.ZERO
	var rear_at_lock:=0.0
	while not guided.done:
		guided.step()
		if guided.hub_bind==Vector2.ONE and not locked:
			locked=true
			lock_angle=guided.front_angle
			rear_at_lock=guided.wheel
	check(locked and lock_angle==guided.front_angle and rear_at_lock!=guided.wheel,"independent front seizure")
	check(guided.skid_work>0 and guided.speed_mps()<0.01 and guided.engine_load<0.01,"rebound settles")
	var pull:=D.new(17,0,0.0)
	var upshift:=false
	for i in 180:
		pull.step(1.0)
		if pull.gear>0 and pull.shift_left>0:upshift=true
	check(upshift and pull.engine_rpm>1500.0,"loaded upshift")
	for car in range(part,D.CARS.size(),parts):
		var sound_test:=D.new(1,car,72.0)
		sound_test.configure_post(3)
		var quiet:=mix.pcm(sound_test.sample(),800,24000)
		check(quiet.size()==1600 and quiet.count(0)<quiet.size(),"engine PCM")
		mix.stop()
		check(quiet==mix.pcm(sound_test.sample(),800,24000),"repeatable engine")
		while sound_test.hits==0 and not sound_test.done:sound_test.step()
		var contact:=sound_test.sample()
		for track in mix.layers(contact):
			var clip:=mix.wav(track[0])
			check(clip.format==AudioStreamWAV.FORMAT_16_BITS and not clip.stereo,"export layer "+track[0])
		var bang:=mix.pcm(contact,800,24000)
		var names:=[]
		for voice in mix.voices:names.append(voice[0])
		check(bang!=quiet and names==["collision","crease","snap"],"post contact layers "+str(names))
		mix.stop()
		var model:=sound_test.solver
		if not model:continue     # the 350Z has a computed run for every post, see below
		var last:=0.0
		for x in [0.1,0.4,0.6,0.9,1.4,1.8]:
			model.evaluate(x-0.00001)
			var start_work:=model.work
			model.evaluate(x+0.00001)
			var gradient:float=(model.work-start_work)/0.00002
			model.evaluate(x)
			check(absf(model.force-gradient)<0.1 and model.residual<0.001 and model.work>last,"post equilibrium and work gradient")
			last=model.work
	for car in range(part,D.CARS.size(),parts):
		for speed in [35,72,110,300,1000]:
			var pair:=PackedFloat32Array()
			for choice in [1,2,3]:
				var rig:=D.new(1,car,float(speed))
				rig.configure_post(choice)
				var start:=rig.sample()
				finish(rig)
				if not rig.solver:
					var brought:=0.5*rig.mass*rig.contact_speed**2
					check(rig.crush.x>0 and absf(brought-rig.absorbed-rig.unmodelled_j-rig.return_energy-rig.swing_j)<0.5,"computed post work balance %d/%d/%d"%[car,speed,choice])
					check(rig.hits==1 and absf(rig.events[0][1].z-rig.pole_z())<0.001,"contact locus")
					if choice==2:pair=[rig.crush.x,rig.angle.y]
					if choice==3:check(is_equal_approx(pair[0],rig.crush.x) and absf(pair[1]+rig.angle.y)<1e-4,"computed post mirror")
					continue
				var depths:=rig.profile()
				var target:=0.5*rig.mass*(rig.contact_speed**2-minf(rig.contact_speed*0.1,8.0)**2)
				check(rig.solver.finished and rig.solver.duration>0 and rig.solver.residual<0.001,"post equilibrium")
				check(absf(target-rig.absorbed-rig.unmodelled_j)<0.5,"post work balance")
				check(start.depths[4]==0 and depths[rig.solver.center]>0,"independent history")
				check(rig.hits==1 and absf(rig.events[0][1].z-rig.pole_z())<0.001,"contact locus")
				if choice==1:check(depths[4]>depths[0] and depths[0]==depths[8],"center")
				if choice==2:
					pair=depths
					check(depths[2]>depths[6],"offset")
				if choice==3:
					pair.reverse()
					check(pair==depths,"mirror")
				if car==0 and speed==72:print("QS_POST ",choice," ",depths)
	var detail:=load("res://assets/tex/track_grain.png") as Texture2D
	check(detail!=null and detail.get_width()==4096 and detail.get_height()==4096,"4K surface map")
	for i in D.NAMES.size():
		for id in range(part,D.CARS.size(),parts):
			var d := finish(D.new(i,id,float(D.DEFAULT[i])))
			if i == 3:
				check(d.sample().detach.is_empty(),"press must not eject a wheel %d"%id)
				check(absf(d.machine-(d.roof+d.spring-d.crush.y))<0.002,"ram contact %d"%id)
			if id == 0:
				print(i+1," ",d.status," ",d.result," ",d.unit)
				check(d.sample()==finish(D.new(i,id,float(D.DEFAULT[i]))).sample(),"repeatability %d"%i)
	var ballistic := D.new(4,0,0.0,300.0)
	ballistic.cda = 0
	finish(ballistic)
	check(absf(ballistic.first_speed - sqrt(600.0*D.G[1])) < 0.05,"free fall")
	var brake := D.new(15,0,65.0)
	brake.cda = 0
	finish(brake)
	var u2 := (65.0/3.6)**2 - 2.0*0.014*brake.gravity*brake.brake_x
	check(absf(brake.result - u2/(2.0*(brake.mu+0.014)*brake.gravity)) < 0.12,"constant deceleration")
	var train := finish(D.new(7,0,100.0,300.0,1,10))
	check(train.broken==10 and absf((D.TRAIN_M+10.0*train.mass)*train.mover_v - D.TRAIN_M*100.0/3.6)<0.01,"momentum")
	var loss:=0.5*D.TRAIN_M*(100.0/3.6)**2-0.5*(D.TRAIN_M+10.0*train.mass)*train.mover_v**2
	check(absf(loss-train.absorbed-train.unmodelled_j)<0.05,"train energy budget")
	check(train.capture_depth.size()==10 and train.capture_depth[0]>train.capture_depth[9],"independent crush")
	var run:=D.new(7,1,500.0,300.0,1,10)
	var consistent:=true
	var saved:=run.sample()
	while not run.done:
		run.step()
		var edge:=run.mover
		for j in run.broken:
			edge+=run.length_m-run.capture_depth[j]
		if run.broken<10 and edge>6.5*run.broken-run.length_m*0.5+0.001: consistent=false
	check(consistent and saved.rail_depth.is_empty() and run.broken==10,"no missed contacts or replay mutation")
	var stroke:=D.new(3,0)
	var weighted:=D.new(3,0)
	weighted.mass+=250
	check(weighted.bump_travel()<stroke.bump_travel(),"payload uses travel")
	var early:=false
	while not stroke.done:
		var prior_j:=stroke.damper_j
		stroke.step()
		if stroke.spring<0 and -stroke.spring<stroke.bump_travel():
			early=true
			check(stroke.crush.y==0 and stroke.damper_force>0 and stroke.damper_j>prior_j,"ram preloads suspension")
		if stroke.crush.y>0:
			check(is_equal_approx(-stroke.spring,stroke.bump_travel()) and stroke.damper_force==0,"bump stop")
	check(early and stroke.spring_j>0 and stroke.damper_j>0,"spring and damper work")
	var baseline:=D.new(3)
	baseline.cage=null
	var press := finish(baseline)
	var z := press.roof*0.77-press.bump_travel()
	check(is_equal_approx(press.roof_load(0.092)/(press.tare*D.G[1]),5.07),"compact sedan peak")
	check(press.roof_load(0.205)<press.roof_load(0.092) and press.roof_load(0.59)>press.roof_load(0.205),"pillar collapse then doors")
	var integral:=0.0
	for k in 1024:integral+=press.roof_load(z*(k+0.5)/1024.0)*z/1024.0
	check(absf(press.crush.y-z)<0.002 and absf(press.absorbed-integral)<10,"integrated press work")
	var stop := finish(D.new(1,0,100.0))
	check(absf(stop.absorbed-0.495*stop.mass*stop.contact_speed**2)<1.0,"barrier energy")
	check(finish(D.new(0,0,1000.0)).broken==100,"tunnelling")
	check(finish(D.new(8,0,80.0)).result==1000,"stairs")
	check(finish(D.new(12,0,130.0)).result==360 and finish(D.new(12,0,40.0)).result<360,"loop")
	var laden := D.new(1,0,100.0)
	laden.mass += 500
	finish(laden)
	check(laden.crush.x > stop.crush.x+0.1, "cargo response")
	var extreme := finish(D.new(1,0,1000.0))
	check(extreme.unmodelled_j>1e6 and absf(extreme.unmodelled_j+extreme.absorbed-0.5*extreme.mass*(extreme.contact_speed**2-64))<1.0,"saturation balance")
	var progressive := D.new(1,0,110.0)
	var samples := 0
	while not progressive.done:
		progressive.step()
		if progressive.crush.x>0.01 and progressive.crush.x<1.2:samples+=1
	check(samples>5,"front stroke duration")
	for path in ["res://sfx/engines/b-i6r/engine_on_3500.wav","res://sfx/crash_heavy_0.wav"]:
		var wav:=load(path) as AudioStreamWAV
		check(wav.format==AudioStreamWAV.FORMAT_16_BITS and not wav.stereo and wav.mix_rate==32000,"PCM input format")
	var last := INF
	for planet in 3:
		var jump := finish(D.new(17,0,90.0,300.0,planet))
		check(jump.result>0 and jump.result<last,"gravity order")
		last=jump.result
	for id in range(part,D.CARS.size(),parts):
		var decel:=D.new(1,id,75.0)
		for j in 16: decel.step(0,0,true,false)
		check(decel.lean.x< -0.02 and decel.sample().braking,"brake pitch %d"%id)
		for j in 46: decel.step(0,0,false,false)
		check(absf(decel.lean.x)<0.003 and not decel.sample().braking,"settling %d"%id)
		var ice:=D.new(15,id,65.0)
		ice.pos.x=12.1
		var e0:=ice.energy()
		for j in 24: ice.step(0,1,true,false)
		check(ice.v.z>0 and ice.energy()<e0 and ice.lean.y<0,"ice steering %d"%id)
		for direction in [-1.0,1.0]:
			var slide:=D.new(1,id,0.0)
			slide.grounded=false
			slide.pos=Vector3(0,1,direction*5.299)
			slide.cda=0
			slide.v.z=direction*8.0
			slide.step(0,0,false,false)
			var sides:Vector2=slide.sample().sides
			check(slide.hits==1 and slide.v.z*direction<0 and (sides.y-sides.x)*direction>0,"side %s/%d"%[direction,id])
			check(absf(slide.absorbed+slide.unmodelled_j-0.48*slide.mass*64)<0.1,"lateral energy %d"%id)
	for id in range(part,D.CARS.size(),parts):
		for kph in [25,60,110,300,1000]:
			var buffered:=D.new(1,id,float(kph))
			buffered.padded=true
			var start:=buffered.sample()
			finish(buffered)
			var rigid:=finish(D.new(1,id,float(kph)))
			var kinetic:=0.5*buffered.mass*buffered.contact_speed**2
			var recover:=minf(64.0,0.01*maxf(0.0,2.0*(kinetic-72000.0)/buffered.mass))
			var used:=buffered.absorbed+buffered.pad_j+buffered.unmodelled_j+0.5*buffered.mass*recover
			check(absf(kinetic-used)<0.2,"two-stage energy %d/%d"%[id,kph])
			check(start.pad_x==0 and buffered.pad_x<=0.8 and buffered.pad_x>0,"pad stroke and replay")
			check(buffered.crush.x<=rigid.crush.x and (kph!=60 or buffered.crush.x<rigid.crush.x),"crush reduction")
			# The cartridge holds 72 kJ. A heavy vehicle (Hummer EV 4.1 t, a truck)
			# brings more than that even at 25 km/h and must crush once it is spent.
			if kph==25 and kinetic<=72000.0:check(buffered.crush.x==0.0,"low speed cartridge")
			if kph==25 and kinetic>72000.0:check(buffered.pad_x>=0.8-1e-6,"cartridge spent before the body crushes")
			if id==0:print("PAD ",kph," rigid=",rigid.crush.x," body=",buffered.crush.x," pad=",buffered.pad_x," J=",buffered.pad_j)
	var vehicle=preload("res://lab/vehicle.gd")
	var rolled:=true
	for j in 160:
		var point:Vector3=vehicle.loose_wheel(Vector3(0,0.33,0),Vector3(8,4,1),j*0.01,0.33,1.4)
		rolled=rolled and point.y>=0.32999 and point.x<=1.40001 and point.is_finite()
	check(rolled,"detached wheel contact")
	for id in range(part,D.CARS.size(),parts):
		for elevation in D.DROP_HEIGHTS:
			for roof_down in [false,true]:
				var drop:=D.new(4,id,0.0,float(elevation))
				drop.inverted=roof_down
				var history:=drop.sample()
				var frames:=0
				var depth:=0.0
				var valid:=true
				while not drop.done:
					drop.step()
					var now:=drop.bottom_crush+drop.crush.y
					valid=valid and drop.pos.y>=0.0 and now>=depth and drop.pos.is_finite()
					if now>depth:frames+=1
					depth=now
				var expected:=drop.drop_energy+drop.mass*drop.gravity*depth
				var accounted:=drop.absorbed+drop.return_energy+drop.unmodelled_j
				check(valid and frames>1 and drop.hits==1 and drop.grounded,"drop progression %d/%d"%[id,elevation])
				check(absf(expected-accounted)<1.0,"drop energy %d/%d"%[id,elevation])
				check(history.d.y==0 and history.floor_d==0 and ((drop.crush.y>0)==roof_down) and ((drop.bottom_crush>0)!=roof_down),"drop orientation")
	print("RANGE ",checks," checks, ",errors," errors")
	quit(1 if errors else 0)
