extends SceneTree
const D = preload("res://lab/dynamics.gd")
var errors := 0
var checks := 0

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
	var detail:=load("res://assets/tex/track_grain.png") as Texture2D
	check(detail!=null and detail.get_width()==4096 and detail.get_height()==4096,"4K surface map")
	for i in D.NAMES.size():
		for id in D.CARS.size():
			var d := finish(D.new(i,id,float(D.DEFAULT[i])))
			if i == 3:
				check(d.sample().detach.is_empty(),"press must not eject a wheel %d"%id)
				check(absf(d.machine-(d.roof-d.crush.y))<0.002,"ram contact %d"%id)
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
	var press := finish(D.new(3))
	var z := press.roof*0.77
	check(absf(press.crush.y-z)<0.002 and absf(press.absorbed-(46000*z+61500*z*z)*press.mass/1350)<250,"integrated press work")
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
	print("RANGE ",checks," checks, ",errors," errors")
	quit(1 if errors else 0)
