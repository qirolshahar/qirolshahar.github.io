extends SceneTree
const D=preload("res://lab/dynamics.gd")
var failures:=0
func _initialize()->void:go.call_deferred()
func go()->void:
	var lab:Variant=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	var cases=[[0,85,0,0],[1,56,0,0],[1,64,4,1],[1,56,1,0],[2,55,0,0],[5,65,0,0],[6,28,0,0],[7,65,0,0],[8,45,0,0],[9,55,0,0],[10,110,0,0],[11,30,0,0],[12,90,0,0],[13,120,0,0],[14,55,0,0],[15,65,0,0],[16,55,0,0],[17,100,0,0],[18,50,0,0],[19,200,0,0]]
	var only:=OS.get_cmdline_user_args()
	for c in cases:
		if not only.is_empty() and str(c[0]) not in only:continue
		lab.selected=c[0]
		lab.car=c[3]
		lab.pole=c[2]
		lab.padded=false
		lab.speed=c[1]
		lab._setup()
		lab.speed=c[1]
		await lab._run()
		var goal:float=lab.place.goal
		var before:float=8.0
		if c[0] in [10,16]:before=goal
		if c[0]==7:before=-230.0
		if c[0]==11:before=0.0
		if c[0]==19:before=60.0
		lab.place.start_near(before,0.0 if c[0] in [10,11,16] else float(c[1])/3.6)
		if c[0]==0:
			for call in lab.place.calls:
				if call[0]==lab.place.Solver.CAR:
					var row:PackedFloat32Array=call[1]
					row[2]=lab.place.half/5.0
					call[1]=row
					break
		lab.session.restart()
		var s=lab.session
		s.gas=0.7 if c[0] in [2,5,6,12,13,14,17,18] else 0.0
		var car=s.yard.cars[0]
		var deepest:=0.0
		var anchor_ok:=true
		var maxhit:=0.0
		var maxheight:=-10000.0
		var minheight:=10000.0
		var maxroll:=0.0
		var finite:=true
		var start:PackedFloat32Array=s.main()
		var frames:=900 if c[0] in [10,11,15,16] else 360
		var distinct:Dictionary={}
		var tiles:=0
		var gap_seen:=false
		for i in frames:
			if c[0]==15 and s.main()[1]>goal:s.brake=1.0
			var f:Dictionary=s.advance(1.0/60.0)
			if not f.is_empty():
				lab._draw_frame(f)
				var state:PackedFloat32Array=f.state
				var at:=16+120*int(state[2])+12*int(state[3])
				for e in int(state[4]):
					var off:=at+10*e
					if c[0]==0 and state[off]==5:
						tiles+=1
						distinct[floori((int(state[off+9])-int(lab.place.ids.first))/5.0)]=true
			if c[0]==5 and i>150:
				var x:=goal+3.0
				var h:float=lab.place.floor_at(x,0.0,0.0)
				if h<-1.0:gap_seen=true
			var o:PackedFloat32Array=s.main()
			for v in o:
				if not is_finite(v):finite=false
			maxhit=maxf(maxhit,o[28]*3.6)
			maxheight=maxf(maxheight,o[2])
			minheight=minf(minheight,o[2])
			maxroll=maxf(maxroll,absf(car.pivot.rotation.z))
			for v in car.depth:deepest=maxf(deepest,v)
			var q:Vector3=car.pivot.transform.affine_inverse()*car.emission_anchor()
			var fire_local:Vector3=car.pivot.transform.affine_inverse()*car.fire_anchor()
			if not car.whole.grow(.15).has_point(q) or not car.whole.grow(.15).has_point(fire_local):anchor_ok=false
		var o:PackedFloat32Array=s.main()
		print("AUDIT mode=",c[0]," pole=",c[2]," start=",Vector3(start[1],start[2],start[3])," end=",Vector3(o[1],o[2],o[3])," maxhit=",maxhit," depth=",deepest," y-range=",Vector2(minheight,maxheight)," roll=",maxroll," result=",s.yard.result," phase=",s.yard.phase," finite=",finite," anchor=",anchor_ok)
		if c[0]==0:
			print("AUDIT WALL tiles=",tiles," distinct=",distinct.size()," score=",s.yard.result)
			if int(s.yard.result)!=distinct.size() or tiles<=distinct.size():failures+=1
			var before_count:int=s.yard.broken
			var id:int=s.yard.ids.first+499
			s.yard.obstacle_broken(id)
			s.yard.obstacle_broken(id-1)
			if s.yard.broken!=before_count+1:failures+=1
		if c[0]==5:
			print("AUDIT BRIDGE actual falling support=",gap_seen)
			if not gap_seen:failures+=1
		if not finite or not anchor_ok:failures+=1
		await process_frame
	print("AUDIT RESULT failures=",failures)
	lab.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
