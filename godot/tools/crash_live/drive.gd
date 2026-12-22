extends SceneTree
# t_lab.gd MODE CAR SPEED : the driven range without a screen
func _initialize():go.call_deferred()
func go():
	var a:=OS.get_cmdline_user_args()
	var L:=load("res://lab/live_lab.gd")
	print("LIVE script ",L)
	var t:=Time.get_ticks_msec()
	var lab=L.new()
	lab.shot_mode=true
	root.add_child(lab)
	print("LIVE open ms ",Time.get_ticks_msec()-t)
	await process_frame
	t=Time.get_ticks_msec()
	lab.selected=int(a[0])
	lab.car=int(a[1])
	lab.speed=int(a[2])
	if a.size()>4:
		for o in a[4].split(","):
			if "=" in o:lab.set(o.get_slice("=",0),str_to_var(o.get_slice("=",1)))
	lab._setup()
	lab.speed=int(a[2])
	print("LIVE setup ms ",Time.get_ticks_msec()-t)
	t=Time.get_ticks_msec()
	await lab._run()
	for o in (a[4].split(",") if a.size()>4 else PackedStringArray()):
		if o.begins_with("near="):
			for c in lab.place.calls:
				if c[0]==2+1 and c[1].size()>=13:
					var f:PackedFloat32Array=c[1]
					f[0]=lab.place.goal-float(o.substr(5))
					f[4]=float(a[2])/3.6
					c[1]=f
					break
			lab.session.restart()
	print("LIVE run ms ",Time.get_ticks_msec()-t," cars ",lab.place.cars.size()," shapes ",lab.place.count," goal ",lab.place.goal," finish ",lab.place.finish)
	var opts:=a[4] if a.size()>4 else ""
	var last:=0
	for i in int(60*float(a[3]) if a.size()>3 else 600):
		var m:PackedFloat32Array=lab.session.main()
		var vx:=m[8]
		var left:float=lab.place.goal-m[36]
		lab.session.gas=1.0
		lab.session.brake=0.0
		if lab.selected in [3,11]:
			lab.session.gas=float(left>0.4 and vx*vx/11.0<left-0.6)
			lab.session.brake=float(lab.session.gas<0.5 and vx>0.2)
		if lab.selected==15 and left<0.0:
			lab.session.gas=0.0
			lab.session.brake=1.0
		if "steer" in opts:lab.session.steer=1.0 if lab.session.time>5.0 else 0.0
		if "idle" in opts:lab.session.gas=0.0
		if "nitro" in opts:lab.session.boost=1.0
		var f:Dictionary=lab.session.advance(1.0/60.0)
		if not f.is_empty():
			lab._draw_frame(f)
			lab.eye.follow(lab.place.cars[0],1.0/60.0,lab.session.hits>0)
		var o:PackedFloat32Array=lab.session.main()
		if "talk" in opts and i%6==0:
			var b:=Basis(Quaternion(o[4],o[5],o[6],o[7]).normalized())
			print("TALK t %.2f p (%.1f %.1f %.2f) fw.z %.3f up.z %.3f steer %.3f w (%.2f %.2f %.2f) load %s slipA %s level %.2f"%[lab.session.time,o[36],o[37],o[38],b.x.z,b.y.z,o[20],o[11],o[12],o[13],[0,1,2,3].map(func(k):return roundi(o[40+18*k+13]/100.0)),[0,1,2,3].map(func(k):return snappedf(o[40+18*k+15],0.001)),lab.place.level])
		if i%90==0 or lab.session.news.size()!=last:
			last=lab.session.news.size()
			print("LIVE t %.2f x %.1f y %.2f z %.2f v %.1f km/h soft %d g %.1f result %.1f | %s | %s"%[lab.session.time,o[36],o[37],o[38],Vector3(o[8],o[9],o[10]).length()*3.6,o[0],o[14],lab.place.result,lab.place.note,lab.session.news.back() if last else ""])
	print("LIVE verdict ",lab.session.verdict()," frames ",lab.session.frames.size()," MB ",lab.session.weight/1e6)
	lab.queue_free()
	await process_frame
	print("LIVE wall clock ",Time.get_ticks_msec()/1000.0)
	quit()
