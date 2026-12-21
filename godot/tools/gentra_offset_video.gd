extends SceneTree
## Godot in-engine recording of the functioning F8 40% offset test.
## godot --path godot --rendering-method gl_compatibility --script res://tools/gentra_offset_video.gd -- OUTPUT_DIR [preview|normal|slow|both]
const Lab = preload("res://lab/lab.gd")
const Reel = preload("res://lab/reel.gd")
const WIDTH := 960
const HEIGHT := 540
var lab:Lab
var impact := -1
var separation := -1
var out := ""

func _initialize()->void:
	run.call_deferred()

func draw(index:int, close:bool)->Dictionary:
	var state:Dictionary=lab.history[index].duplicate()
	if close:state.slow=1.0
	lab._draw_frame(state)
	# Left side shows the released hub against the offset face instead of
	# filming through the obstacle. Keep the camera level with the bonnet.
	var center:Vector3=state.p+Vector3(0.23,0.63,-0.15)
	var eye:=Vector3(-2.85,1.65,-6.45)
	if close:
		center=state.p+Vector3(0.84,0.55,-0.56)
		eye=Vector3(-0.59,1.34,-4.8)
		if state.wheel_release!=null:
			var moved:Vector3=state.wheel_release.at(state.t-state.detach.time)[0]
			center=center.lerp(moved+Vector3(-0.45,0.37,0.18),0.32*smoothstep(0.0,0.6,state.t-state.detach.time))
	lab.yard.cam.global_position=center+eye
	lab.yard.cam.look_at(center)
	lab.yard.cam.fov=42.0
	return state

func render(tag:String, close:bool)->bool:
	var film:=Reel.new()
	if not film.start(out.path_join(tag+".avi"),WIDTH,HEIGHT):return false
	var start:=maxi(0,impact-(15 if close else 57))
	var stop:=mini(lab.history.size()-1,(separation if separation>=0 else impact)+(166 if close else 181))
	var rate:=0.67 if close else 2.0 # 60 Hz history -> 30fps export
	var f:=float(start)
	while f<=float(stop):
		await process_frame
		var sample:=draw(int(f),close)
		await RenderingServer.frame_post_draw
		var picture:=lab.view.get_texture().get_image()
		if not film.append(picture,sample):return false
		f+=rate
	print("GENTRA_VIDEO ",tag," frames=",film.frames)
	return film.finish()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	out=args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var selection:=args[1] if args.size()>1 else "both"
	lab=Lab.new()
	lab.shot_mode=true
	root.add_child(lab)
	lab.selected=1
	lab.car=0
	lab.speed=78
	lab.pole=4
	lab.padded=false
	lab._setup()
	lab.state=Lab.State.LIVE
	lab.panel.hide()
	lab.telemetry.hide()
	lab.view.size=Vector2i(WIDTH,HEIGHT)
	for i in 325:
		if lab.d.done:break
		lab.d.step(0.0,0.0,false,false)
		var state:=lab.d.sample()
		lab.history.append(state)
		if impact<0 and state.hits>0:impact=lab.history.size()-1
		if separation<0 and state.wheel_release!=null:separation=lab.history.size()-1
	if impact<1 or separation<impact:
		push_error("Gentra F8 capture did not produce the expected offset event")
		quit(3)
		return
	lab.yard.fx.hide()
	if selection=="preview":
		for i in [impact-12,impact+9,separation+20,separation+65,separation+148]:
			await process_frame
			draw(i,true)
			await RenderingServer.frame_post_draw
			var jpg:=lab.view.get_texture().get_image()
			if jpg.is_empty() or jpg.save_jpg(out.path_join("%03d.jpg"%i),0.90)!=OK:
				quit(4)
				return
		quit(0)
		return
	var ok:=true
	if selection in ["normal","both"]:ok=await render("normal",false)
	if selection in ["slow","both"]:ok=(await render("slow",true)) and ok
	lab._quit()
	await process_frame
	quit(0 if ok else 4)
