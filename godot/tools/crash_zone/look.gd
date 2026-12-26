extends SceneTree
# pictures of the crash zone from anywhere: look.gd OUTPREFIX MODE CAR KMH "name x y z tx ty tz;..." [WxH] [course=1 gas=1 ...]
# name@2.5: after 2.5 s of driving; "name@2.5 car dx dy dz": seen from there beside the car; "name@2.5 eye": through the game's own camera
func _initialize():go.call_deferred()
func go():
	var a:=OS.get_cmdline_user_args()
	var lab=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	lab.selected=int(a[1])
	lab.car=int(a[2])
	lab.speed=int(a[3])
	var gas:=0.0
	for o in a.slice(6):
		if o.begins_with("gas="):gas=float(o.get_slice("=",1))
		elif o.begins_with("view="):lab.eye.view=int(o.get_slice("=",1))
		else:lab.set(o.get_slice("=",0),str_to_var(o.get_slice("=",1)))
	lab._setup()
	lab.speed=int(a[3])
	await lab._run()
	var wh:PackedStringArray=(a[5] if a.size()>5 and "x" in a[5] else "1280x720").split("x")
	lab.view.size=Vector2i(int(wh[0]),int(wh[1]))
	for i in 3:
		lab.session.advance(1.0/60.0)
		await process_frame
	lab._toggle_hud()
	lab.set_process(false)
	for w in a[4].split(";"):
		var p:=w.strip_edges().split(" ",false)
		var c:Camera3D=lab.place.cam
		lab.session.gas=gas
		if "@" in p[0]:
			while lab.session.time<float(p[0].get_slice("@",1)):
				lab.session.advance(1.0/60.0)
				lab._draw_frame(lab.session.frames[-1])
				lab.eye.follow(lab.place.cars[0],1.0/60.0,lab.session.hits>0,1.0/60.0)
			p[0]=p[0].get_slice("@",0)
		var m:PackedFloat32Array=lab.session.main()
		var at:=Vector3(m[36],m[37],m[38])
		if p[1]=="car":p=PackedStringArray([p[0],str(at.x+float(p[2])),str(maxf(0.3,at.y+float(p[3]))),str(at.z+float(p[4])),str(at.x),str(at.y),str(at.z)])
		if p[1]=="goal":      # name goal dx y z [ty]: from there, towards what the test is about
			var g:float=lab.place.goal
			p=PackedStringArray([p[0],str(g+float(p[2])),p[3],p[4],str(g),p[5] if p.size()>5 else "1.5","0"])
		if p[1]!="eye":c.look_at_from_position(Vector3(float(p[1]),float(p[2]),float(p[3])),Vector3(float(p[4]),float(p[5]),float(p[6])))
		if p[1]!="eye":c.fov=62.0
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		lab.view.get_texture().get_image().save_jpg(a[0]+"_"+p[0]+".jpg",0.92)
		print("LOOK ",p[0]," tris=",lab.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," draws=",lab.view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," shadow_tris=",lab.view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	quit()
