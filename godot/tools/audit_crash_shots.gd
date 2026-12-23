extends SceneTree
func _initialize()->void:go.call_deferred()
func go()->void:
	var lab:Variant=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	for c in [[1,56,1,90],[5,65,0,190],[9,55,0,190]]:
		lab.selected=c[0]
		lab.car=0
		lab.pole=c[2]
		lab.padded=false
		lab.speed=c[1]
		lab._setup()
		lab.speed=c[1]
		await lab._run()
		lab.place.start_near(8.0,float(c[1])/3.6)
		lab.session.restart()
		lab.session.gas=0.7 if c[0]==5 else 0.0
		for i in c[3]:
			var f:Dictionary=lab.session.advance(1.0/60.0)
			if not f.is_empty():lab._draw_frame(f)
		var o:PackedFloat32Array=lab.session.main()
		var center:=Vector3(o[1],o[2]+.8,o[3])
		var distance:=Vector3(4,2.2,6) if c[0]==1 else Vector3(9,4,9)
		lab.place.cam.look_at_from_position(center+distance,center,Vector3.UP)
		lab.place.cam.fov=49.0
		for i in 2:await process_frame
		await RenderingServer.frame_post_draw
		var path:="/tmp/qs-audit-shots/Mode-%d.jpg"%c[0]
		lab.view.get_texture().get_image().save_jpg(path,.96)
		print("AUDIT SHOT ",path)
	lab.queue_free()
	await process_frame
	quit()
