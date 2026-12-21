extends SceneTree
const D = preload("res://lab/dynamics.gd")
const Flight = preload("res://lab/wheel_release.gd")

func _initialize()->void:
	var failures:=0
	var established:=0
	for pair in [[36,0],[55,0],[78,4],[108,4],[108,0],[135,4],[160,4]]:
		var sim:=D.new(1,0,float(pair[0]))
		sim.configure_post(pair[1])
		for i in 330:
			if sim.done:break
			sim.step(0.0,0.0,false,false)
		var s:=sim.sample()
		var run: Flight=s.wheel_release
		print("GENTRA speed=",pair[0]," kind=",pair[1]," depth=",s.d.x," hood=",s.bonnet_lift," release=",s.detach.get("side",-1), " end=",s.t)
		if pair[0]==36 and (run!=null or s.bonnet_lift!=Vector2.ZERO or s.hits==0): failures+=1
		if run==null:continue
		established+=1
		var late:=run.at(5.0)
		var first:=run.at(0.0)
		var peak:=0.0
		var before:=run.at(0.283)
		run.at(5.7)
		var again:=run.at(0.283)
		var ground:float=s.detach.ground
		for j in run.positions.size():
			var point:=run.positions[j]
			var axle:=run.orientations[j]*Vector3.BACK
			var pad:=Flight.support(axle,Vector3.DOWN,sim.rolling_radius,0.0975)
			peak=maxf(peak,point.y)
			if not point.is_finite() or point.y+pad.y<ground-0.001: failures+=1
		if not Vector3(before[0]).is_equal_approx(again[0]):failures+=1
		print("GENTRA track side=",s.detach.side," t=",s.detach.time," distance=",Vector3(first[0]).distance_to(late[0])," peak=",peak," start=",first[0]," stop=",late[0]," rim axis end=",Basis(late[1]).z," contacts=",run.floor_hits.size()/3)
	if established==0:failures+=1
	print("GENTRA failures=",failures)
	quit(1 if failures else 0)
