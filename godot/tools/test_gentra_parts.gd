extends SceneTree
const D=preload("res://lab/dynamics.gd")
const Vehicle=preload("res://lab/vehicle.gd")
const FX=preload("res://lab/part_fx.gd")
const Hit=preload("res://lab/impact_fx.gd")
const Audio=preload("res://lab/acoustics.gd")

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var car:=Vehicle.new()
	root.add_child(car)
	car.pivot=Node3D.new()
	car.add_child(car.pivot)
	car._fit_beams()
	var parts:=FX.new()
	root.add_child(parts)
	parts.build()
	var mix:=Audio.new()
	var probe:={"mode":1,"t":0.2,"parts":{"lamp_L":{"time":0.1},"lamp_R":{"time":0.3}}}
	car._update_beams(probe,false)
	assert(not car.beams[0].visible and car.beams[1].visible)
	probe.t=0.0
	car._update_beams(probe,false)
	assert(car.beams[0].visible and car.beams[1].visible)
	for test in [[56,0],[64,4],[72,2],[72,3],[110,0],[300,0]]:
		var sim:=D.new(1,0,float(test[0]))
		sim.configure_post(test[1])
		var hit:=Hit.new()
		root.add_child(hit)
		hit.build(sim)
		mix.stop()
		for frame in 1200:
			sim.step(0,0,false,false)
			if sim.contact_time<0:continue
			var s:=sim.sample()
			parts.update_at(s)
			hit.update_at(s)
			car._update_beams(s,false)
			mix.impact(s)
			for i in hit.flakes.size():
				if i%4!=2:assert(not hit.flakes[i].visible)
			if not sim._folding and s.t-sim.contact_time>0.19:break
		assert(sim.contact_time>=0 and not sim._folding)
		var last:=sim.contact_steps.size()-D.TRACE_COLS
		var error:=absf(sim.mass*0.5*sim.contact_speed**2-sim.absorbed-sim.pad_j-sim.unmodelled_j-sim.contact_steps[last+10])
		print(test," stroke mm ",sim.crush.x*1000," balance J ",error," parts ",sim.part_events.keys())
		assert(error<2.0)
		if test[0]==72:
			assert(sim.part_events.has("lamp_L") == (test[1]==2))
			assert(sim.part_events.has("lamp_R") == (test[1]==3))
		if test[0]==56:assert(absf(sim.crush.x-0.584)<0.01)
		if test[0]==64:assert(absf(sim.crush.x-0.926)<0.015)
		for name in ["lamp_L","lamp_R","condenser","cover_off"]:
			assert(mix.heard_parts.has(name)==sim.part_events.has(name))
		hit.free()
	print("GENTRA PASS")
	quit()
