extends SceneTree
const Lab = preload("res://lab/lab.gd")
const TIMES := [0.51,1.58,3.5,3.27,7.5,6.8,3.8,1.9,3.0,2.44,1.8,1.0,2.45,1.15,2.2,1.7,5.22,1.81,1.31]
const CARS := [6,0,3,1,2,5,3,1,2,6,4,3,6,6,1,0,3,5,6]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var lab := Lab.new()
	lab.shot_mode=true
	root.add_child(lab)
	var dir := OS.get_cmdline_user_args()[0]
	lab.export_dir=dir
	var reel_only:=OS.get_environment("RANGE_REELS")=="1"
	for i in TIMES.size():
		if reel_only and i not in [1,3]:continue
		lab.car=0 if i==3 else CARS[i]
		lab.padded=reel_only and i==1
		lab._select(i)
		if i==0:
			for n in 4: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(dir.path_join("Qirol-Test.jpg"),0.96)
		lab.state=Lab.State.LIVE
		lab.panel.visible=false
		lab._layout()
		while not lab.d.done:
			lab.d.step()
			lab.history.append(lab.d.sample())
		if reel_only:
			await lab._export()
			print(lab.notice.text)
			continue
		lab._csv()
		lab._draw_frame(lab.history[mini(lab.history.size()-1,roundi(TIMES[i]*60))])
		for n in 2: await process_frame
		await RenderingServer.frame_post_draw
		var path := dir.path_join("Test-%02d.jpg"%(i+1))
		lab.view.get_texture().get_image().save_jpg(path,0.96)
		print(path)
		if i==1:
			# Full-resolution gameplay frames from the same simulation history.
			lab.telemetry.visible=false
			lab.view.size=Vector2i(1920,1080)
			var first:=0
			while first<lab.history.size()-1 and lab.history[first].hits==0:first+=1
			for shot in [["Approach",-12],["Impact",9],["After",46]]:
				var sample:Dictionary=lab.history[clampi(first+int(shot[1]),0,lab.history.size()-1)]
				lab._draw_frame(sample)
				if shot[0]=="Approach":
					var at:Vector3=sample.p+Vector3(0,0.68,0)
					lab.yard.cam.position=at+Vector3(4.2,1.12,4.45)
					lab.yard.cam.look_at(at)
					lab.yard.cam.fov=33
				await process_frame
				await RenderingServer.frame_post_draw
				lab.view.get_texture().get_image().save_jpg(dir.path_join("Gentra-%s.jpg"%shot[0]),0.98)
			lab.view.size=Vector2i(1152,648)
			lab.telemetry.visible=true
		if i==7:
			lab.telemetry.visible=false
			for k in [0,1,5]:
				lab.camera=k
				lab.yard.camera_mode=k
				lab._draw_frame(lab.history[12 if k==0 else (33 if k==5 else 71)])
				await process_frame
				await RenderingServer.frame_post_draw
				lab.view.get_texture().get_image().save_jpg(dir.path_join("Freight-%d.jpg"%k),0.98)
			lab.telemetry.visible=true
		if i in [1,2,3]:
			lab.telemetry.visible=false
			lab._draw_frame(lab.history[roundi(60*[0.0,0.73,4.1,4.05][i])])
			await process_frame
			await RenderingServer.frame_post_draw
			lab.view.get_texture().get_image().save_jpg(dir.path_join("Car-%02d.jpg"%(i+1)),0.97)
			lab.telemetry.visible=true
	if not reel_only:
		lab.car=0
		lab.padded=true
		lab._select(1)
		lab.state=Lab.State.LIVE
		lab.panel.visible=false
		lab._layout()
		while not lab.d.done:
			lab.d.step()
			lab.history.append(lab.d.sample())
		for frame in [52,95,130]:
			lab._draw_frame(lab.history[frame])
			for n in 2:await process_frame
			await RenderingServer.frame_post_draw
			lab.view.get_texture().get_image().save_jpg(dir.path_join("Buffer-%d.jpg"%frame),0.97)
		# Same vehicle, release height, lens and time axis in both takes.
		for inverted in [false,true]:
			lab.car=0
			lab.height_m=5
			lab.roof_first=inverted
			lab._select(4)
			lab.state=Lab.State.LIVE
			lab.panel.visible=false
			lab._layout()
			var touch:=0
			while not lab.d.done:
				lab.d.step()
				lab.history.append(lab.d.sample())
				if lab.d.hits>0 and touch==0:touch=lab.history.size()-1
			var folder:=dir.path_join("roof" if inverted else "wheels")
			DirAccess.make_dir_recursive_absolute(folder)
			lab.view.size=Vector2i(864,486)
			for k in 63:
				lab._draw_frame(lab.history[touch-34+k*2])
				await RenderingServer.frame_post_draw
				lab.view.get_texture().get_image().save_jpg(folder.path_join("%03d.jpg"%k),0.96)
		lab.padded=false
		lab.camera=0
		for choice in [1,3]:
			lab.pole=choice
			lab.selected=1
			lab.speed=72
			lab._setup()
			lab.state=Lab.State.LIVE
			lab.panel.visible=false
			lab._layout()
			var touch:=0
			while not lab.d.done:
				lab.d.step()
				lab.history.append(lab.d.sample())
				if lab.d.hits>0 and touch==0:touch=lab.history.size()-1
			var folder:=dir.path_join("post%d"%choice)
			DirAccess.make_dir_recursive_absolute(folder)
			lab.view.size=Vector2i(960,540)
			if choice==3:
				var film:=preload("res://lab/reel.gd").new()
				if not film.start(dir.path_join("Post-72.avi"),960,540):
					quit(1)
					return
				for k in range(0,lab.history.size(),2):
					lab._draw_frame(lab.history[k])
					await RenderingServer.frame_post_draw
					if not film.append(lab.view.get_texture().get_image(),lab.history[k]):
						quit(1)
						return
				if not film.finish():
					quit(1)
					return
			else:
				for k in 12:
					lab._draw_frame(lab.history[mini(touch-8+4*k,lab.history.size()-1)])
					await RenderingServer.frame_post_draw
					lab.view.get_texture().get_image().save_jpg(folder.path_join("%03d.jpg"%k),0.97)
		lab.pole=0
	lab._quit()
	for n in 4: await process_frame
	if not reel_only:
		var gait:=preload("res://tools/gait_capture.gd").new()
		root.add_child(gait)
		var passed:=await gait.record(dir)
		gait.queue_free()
		for n in 3:await process_frame
		if not passed:
			push_error("Character motion check failed")
			quit(1)
			return
	quit()
