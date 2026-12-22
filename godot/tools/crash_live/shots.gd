extends SceneTree
# t_pic.gd OUT MODE CAR SPEED "keys" "snaps" [opt=val,...]
# keys: "0:w;5:wa;5.4:w"  (w s a d, h handbrake, n nitro, q nothing)   times in s; h+0.1 after the first hit
# snaps: "3:0;h+0.05:2:40:12:0.8" time:view[:yaw deg:pitch deg:zoom] (yaw etc. make it the free eye; yaw 0 = along the road)
var lab
func at(text:String)->float:
	if text.begins_with("h"):return float(text.substr(1))+(lab.session.worst.t if lab.session.worst.has("t") else 1e9)
	return float(text)
func _initialize():go.call_deferred()
func go():
	var a:=OS.get_cmdline_user_args()
	lab=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	lab.selected=int(a[1])
	lab.car=int(a[2])
	lab.speed=int(a[3])
	if a.size()>6:
		for o in a[6].split(","):if not o.begins_with("near"):lab.set(o.get_slice("=",0),str_to_var(o.get_slice("=",1)))
	lab._setup()
	lab.speed=int(a[3])
	await lab._run()
	for o in (a[6].split(",") if a.size()>6 else PackedStringArray()):
		if o.begins_with("near="):
			for c in lab.place.calls:
				if c[0]==2+1 and c[1].size()>=13:
					var f:PackedFloat32Array=c[1]
					f[0]=lab.place.goal-float(o.substr(5))
					f[4]=float(a[3])/3.6
					c[1]=f
					break
			lab.session.restart()
	lab.view.size=Vector2i(960,540)
	var keys:=[]
	for k in a[4].split(";"):keys.append([k.get_slice(":",0),k.get_slice(":",1)])
	var snaps:Array=Array(a[5].split(";"))
	var now:=""
	var n:=0
	var guard:=Time.get_ticks_msec()
	while snaps.size()>0 and Time.get_ticks_msec()-guard<95000:
		while keys.size()>0 and lab.session.time>=at(keys[0][0]):now=keys.pop_front()[1]
		var s=lab.session
		s.gas=float("w" in now)
		s.brake=float("s" in now)
		s.steer=float("d" in now)-float("a" in now)
		s.hand=float("h" in now)
		s.boost=float("n" in now)
		if "p" in now:      # drives up to the goal and stops there
			var m0:PackedFloat32Array=s.main()
			var left:float=lab.place.goal-m0[36]
			s.gas=float(left>0.4 and m0[8]*m0[8]/11.0<left-0.6)
			s.brake=float(s.gas<0.5 and m0[8]>0.2)
		var next:float=at(snaps[0].get_slice(":",0))
		var f:Dictionary=s.advance(clampf(next-s.time+1e-4,0.001,1.0/60.0))
		if f.is_empty():continue
		lab.eye.follow(lab.place.cars[0],1.0/60.0,s.hits>0)
		if s.time>=next-1e-4:
			var p:PackedStringArray=snaps.pop_front().split(":")
			lab.eye.view=int(p[1])
			if p.size()>2:
				lab.eye.view=5
				lab.eye.yaw=deg_to_rad(float(p[2]))
				lab.eye.pitch=deg_to_rad(float(p[3]))
				lab.eye.zoom=float(p[4])
				lab.eye.pan=Vector3.ZERO
				if p.size()>5 and p[5].begins_with("w"):
					var b:=40+18*int(p[5].substr(1))
					var m:PackedFloat32Array=s.main()
					lab.eye.follow(lab.place.cars[0],0.0,s.hits>0)
					lab.eye.pan=Vector3(m[b],m[b+1],m[b+2])-lab.eye.look
				elif p.size()>5:lab.eye.pan=str_to_var("Vector3"+p[5])
			else:lab.eye.zoom=1.0
			lab.eye.follow(lab.place.cars[0],0.0,s.hits>0)
			lab._draw_frame(f)
			await process_frame
			await RenderingServer.frame_post_draw
			lab.view.get_texture().get_image().save_jpg("%s_%02d.jpg"%[a[0],n],0.93)
			var o:PackedFloat32Array=s.main()
			print("LIVE snap %d t %.3f x %.1f y %.2f z %.2f v %.1f km/h soft %d peak g %.0f off %d wheels %s"%[n,s.time,o[36],o[37],o[38],Vector3(o[8],o[9],o[10]).length()*3.6,o[0],o[16],o[39],[o[47],o[65],o[83],o[101]]])
			n+=1
	for r in lab.session.news:print("LIVE news %.3f %s"%r)
	print("LIVE verdict ",lab.session.verdict()," fps draw calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," prims ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
