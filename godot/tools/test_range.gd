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
	for i in D.NAMES.size():
		for id in D.CARS.size():
			var d := finish(D.new(i,id,float(D.DEFAULT[i])))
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
	var press := finish(D.new(3))
	var z := press.roof*0.77
	check(absf(press.crush.y-z)<0.002 and absf(press.absorbed-(46000*z+61500*z*z)*press.mass/1350)<250,"integrated press work")
	var stop := finish(D.new(1,0,100.0))
	check(absf(stop.absorbed-0.495*stop.mass*stop.contact_speed**2)<1.0,"barrier energy")
	check(finish(D.new(0,0,1000.0)).broken==100,"tunnelling")
	check(finish(D.new(8,0,80.0)).result==1000,"stairs")
	check(finish(D.new(12,0,130.0)).result==360 and finish(D.new(12,0,40.0)).result<360,"loop")
	var last := INF
	for planet in 3:
		var jump := finish(D.new(17,0,90.0,300.0,planet))
		check(jump.result>0 and jump.result<last,"gravity order")
		last=jump.result
	print("RANGE ",checks," checks, ",errors," errors")
	quit(1 if errors else 0)
