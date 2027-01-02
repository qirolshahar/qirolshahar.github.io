extends SceneTree
# contest.gd MODE "CAR,CAR,..." SPEED [opt=val,...] : a contest without a screen; prints the table
func _initialize():go.call_deferred()
func go():
	var a:=OS.get_cmdline_user_args()
	var lab=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	lab.selected=int(a[0])
	if a.size()>3:
		for o in a[3].split(","):lab.set(o.get_slice("=",0),str_to_var(o.get_slice("=",1)))
	var who:=[]
	for c in a[1].split(","):who.append(int(c))
	lab.contest.chosen=who
	lab.contest.on=true
	for k in who.size():
		lab.contest.turn=k
		lab.car=who[k]
		lab._setup()
		lab.contest.on=true
		lab.speed=int(a[2])
		await lab._run()
		var t:=0.0
		var was:=""
		var top_kn:=0.0
		var low:=9.0
		while not lab.contest.wrote and t<75.0:
			lab.contest.drive(lab.session)
			lab.session.advance(1.0/60.0)
			t+=1.0/60.0
			top_kn=maxf(top_kn,lab.session.main()[15]/1000.0)
			if lab.selected==3:low=minf(low,lab.place.press_bottom(lab.session.state))
			lab.contest.over(lab.session)
			var m:PackedFloat32Array=lab.session.main()
			var still:bool=m[0]<0.5 and Vector3(m[8],m[9],m[10]).length()<0.6 and not lab.place.held
			lab.contest.ran+=1.0/60.0
			lab.contest.stood=lab.contest.stood+1.0/60.0 if still and (lab.session.hits>0 or m[36]>3.0) else 0.0
			if lab.contest.over(lab.session):
				lab.contest._write(lab.session)
				lab.contest.wrote=true
				if OS.has_environment("WORST"):print("   worst ",lab.D.CARS[who[k]][0]," ",lab.session.worst," kN ",top_kn," low ",low)
			if lab.place.note!=was and not lab.place.note.contains(" m"):
				was=lab.place.note
				print("  %s t %.1f x %.1f y %.1f v %.0f | %s"%[lab.D.CARS[who[k]][0],t,m[36]-lab.place.goal,m[37],Vector3(m[8],m[9],m[10]).length()*3.6,was])
		if not lab.contest.wrote:print("  NOT OVER ",lab.D.CARS[who[k]][0]," result ",lab.place.result)
	pass
	print("CONTEST ",lab._tests()[lab.selected]," ",a[2]," km/h")
	for row in lab.contest.rows:print("   %-24s %9.2f   %s"%[lab.D.CARS[row[0]][0],row[1],row[2]])
	quit()
