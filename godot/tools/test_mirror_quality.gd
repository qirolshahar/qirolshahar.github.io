extends SceneTree
## Real RoadMirror state transitions, tested without rendering the whole city.
class Context extends Node3D:
	var cam: Camera3D
	var hero: Node3D
	var car: Node3D
	var quality := 0
	var adaptive_graphics := true
	var _note := ""
	var _note_t := 0.0
	func _light() -> bool:
		return false # Forward+ can switch between low and higher modes

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(960,540)
	var ctx := Context.new()
	root.add_child(ctx)
	ctx.cam = Camera3D.new()
	ctx.add_child(ctx.cam)
	ctx.cam.position=Vector3(8,16,20)
	ctx.hero=Node3D.new()
	ctx.add_child(ctx.hero)
	var mirror:=RoadMirror.new()
	ctx.add_child(mirror)
	mirror.setup(ctx)
	mirror.set_process(false)
	mirror.set_on(true)
	mirror._process(0.03)
	var low: bool=mirror.vp.render_target_update_mode!=SubViewport.UPDATE_ALWAYS
	ctx.quality=2
	mirror._process(0.016)
	var upgraded: bool=mirror.vp.render_target_update_mode==SubViewport.UPDATE_ALWAYS
	print("MIRROR low cadence=",low," continuous after quality upgrade=",upgraded)
	mirror._guard=true
	mirror._dt_avg=0.08
	mirror._slow=3.5
	mirror._process(0.08)
	var paused: bool=mirror._rest>0 and ctx._note_t>0 and mirror.vp.render_target_update_mode==SubViewport.UPDATE_DISABLED
	ctx.adaptive_graphics=false
	mirror._process(0.08)
	var fixed: bool=mirror._rest<=0 and mirror.vp.render_target_update_mode==SubViewport.UPDATE_ALWAYS
	print("MIRROR automatic pause is disclosed=",paused," fixed preset restores reflection=",fixed)
	var old_size := mirror.vp.size
	root.scaling_3d_scale=0.75
	mirror._process(0.016)
	var scaled: bool=mirror.vp.size.x<=old_size.x and mirror.vp.size.y<=old_size.y
	print("MIRROR resolution budget ",old_size," → ",mirror.vp.size," no increase=",scaled)
	var passed := low and upgraded and paused and fixed and scaled
	print("MIRROR PASS=",passed)
	quit(0 if passed else 2)
