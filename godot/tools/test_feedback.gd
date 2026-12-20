extends SceneTree
const D=preload("res://lab/dynamics.gd")
var failures:=0

func expect(ok:bool,what:String)->void:
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	for cfg in [[1,56,0],[1,64,4],[3,0,0],[1,72,2]]:
		var baseline:=D.new(cfg[0],0,float(cfg[1]))
		var coupled:=D.new(cfg[0],0,float(cfg[1]))
		baseline.cage=null
		for rig in [baseline,coupled]:
			if cfg[0]==1:rig.configure_post(cfg[2])
			while not rig.done:
				var before:float=rig.absorbed
				rig.step()
				expect(rig.absorbed>=before-0.001,"negative work")
				if cfg[0]==3:expect(rig.absorbed-before<=52000.0/D.HZ+0.2,"pump power")
			if cfg[0]==1:
				expect(absf(rig.contact_speed*3.6-cfg[1])<0.001,"launch speed")
				var kinetic:float=0.5*rig.mass*rig.contact_speed**2
				var bounce:float=0.5*rig.mass*rig._rebound**2
				expect(absf(kinetic-rig.pad_j-rig.absorbed-rig.unmodelled_j-bounce)<0.2,"impact energy")
				if cfg[2]==4:expect(absf(rig.pad_j-30000)<0.1,"offset stroke")
			print("FEEDBACK ",cfg," cage=",rig.cage!=null," mm=",rig.crush*1000," peak_N=",rig.max_force," work_J=",rig.absorbed," stop_s=",rig.t)
		expect(absf(coupled.max_force-baseline.max_force)>100,"force response")
		if cfg[0]==3:expect(absf(coupled.t-baseline.t)>0.01,"press travel")
		else:expect(absf(coupled.crush.x-baseline.crush.x)>0.001,"stroke response")
	var severe:=D.new(1,0,150.0)
	severe.configure_post(2)
	var start:=severe.sample()
	while not severe.done:severe.step()
	expect(start.door_events[0].is_empty() and not severe.door_events[0].is_empty(),"pillar failure and replay")
	var c=D.Cage.new()
	c.pos[0]=c.pos[30]
	c.self_contact()
	expect(c.pos[0].distance_to(c.pos[30])>0.11,"node clearance")
	print("FEEDBACK errors=",failures)
	quit(1 if failures else 0)
