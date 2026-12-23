extends SceneTree
## Native train score must count distinct hard contacts at locomotive collider,
## never a player colliding with a parked car far from the locomotive.
var bad:=0
func check(ok:bool,msg:String)->void:
	if not ok:bad+=1
	print("TRAIN SCORE ", "PASS " if ok else "FAIL ",msg)
func _initialize()->void:go.call_deferred()
func go()->void:
	var lab:Variant=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	lab.selected=7
	lab.car=0
	lab.number=5
	lab.speed=65
	lab._setup()
	lab.speed=65
	await lab._run()
	for scenario in [[-230.0,360,1],[-50.0,120,0]]:
		lab.place.start_near(scenario[0],65.0/3.6)
		lab.session.restart()
		var s=lab.session
		check(s.yard.result==0.0,"restart cleared train result")
		var events:=0
		for i in scenario[1]:
			var f:Dictionary=s.advance(1.0/60.0)
			if not f.is_empty():
				lab._draw_frame(f)
				var state:PackedFloat32Array=f.state
				var at:=16+120*int(state[2])+12*int(state[3])
				for e in int(state[4]):
					if state[at+10*e]==1 and state[at+10*e+9]==0:events+=1
		var o:PackedFloat32Array=s.main()
		print("TRAIN native hit=",o[28]*3.6," km/h; impact events=",events,"; result=",s.yard.result,"; counted=",s.yard.train_impacts.keys())
		check(o[28]>2.0 and events>0,"native collision actually occurred")
		check(int(s.yard.result)==scenario[2],"distinct train score "+str(scenario[2]))
	print("TRAIN SCORE RESULT failures=",bad)
	lab.queue_free()
	await process_frame
	quit(0 if bad==0 else 1)
