extends SceneTree
## Actual player, visible high-quality rig, live vehicle models and production entry/exit functions on a compact stage.
const MainScript=preload("res://scripts/main.gd")
const Actor=preload("res://scripts/actorcore.gd")
class Stage extends MainScript:
	func _ready() -> void: pass
	func _physics_process(_dt:float)->void:
		if car:
			hero.global_position=car.global_position
			hero.reset_physics_interpolation()
	func _process(dt:float)->void:
		if not _entry.is_empty():_tick_entry(dt)
		if not _exit.is_empty():_tick_exit(dt)
class AfterPose extends Node:
	signal sampled
	func _ready()->void:process_priority=200
	func _process(_dt:float)->void:sampled.emit()
var failures:=0
var after_pose:AfterPose
var stage:Stage
var player:Hero
var skin
var seat:Seat
var camera:Camera3D
var shot_dir:=""
func _initialize()->void:call_deferred("_run")
func ck(ok:bool, label:String)->void:
	print("PLAYER_CAR ", "PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func pt(sk:Skeleton3D,n:String)->Vector3:
	var id:=sk.find_bone(n)
	return sk.global_transform*sk.get_bone_global_pose(id).origin
func measure(c:Car)->Dictionary:
	var xf:=c.global_transform.affine_inverse()
	return {"hip":xf*pt(skin.dst,"CC_Base_Hip"),"head":xf*pt(skin.dst,"CC_Base_Head"),
		"l_foot":xf*pt(skin.dst,"CC_Base_L_Foot"),"r_foot":xf*pt(skin.dst,"CC_Base_R_Foot"),
		"l_hand":xf*pt(skin.dst,"CC_Base_L_Hand"),"r_hand":xf*pt(skin.dst,"CC_Base_R_Hand")}
# Optional actual native-renderer proof from the same scene and exact
# production poses. Headless tests need neither renderer nor a city load.
func _shot(c:Car,label:String,close:=false)->void:
	if shot_dir.is_empty():return
	var offset:=Vector3(c.side*(2.8 if close else 3.75),1.75,-2.0 if close else -2.5)
	camera.global_position=c.to_global(offset)
	camera.look_at(c.to_global(Vector3(c.side*0.65,0.92,-0.10)),Vector3.UP)
	if label=="entry_seated":
		camera.global_position=c.to_global(Vector3(-0.46*c.side,1.20,0.70))
		camera.look_at(c.to_global(Seat.hip_local(c)+Vector3(0,0.45,0.15)),Vector3.UP)
	camera.reset_physics_interpolation()
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(shot_dir.path_join(c.model_id+"_"+label+".png"))

func _run()->void:
	seed(514)
	for n in ["move_left","move_right","move_fwd","move_back","sprint","jump","walk"]:
		if not InputMap.has_action(n):InputMap.add_action(n)
	stage=Stage.new()
	root.add_child(stage)
	after_pose=AfterPose.new()
	stage.add_child(after_pose)
	var ground:=StaticBody3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(100.0,0.4,100.0)
	var col:=CollisionShape3D.new()
	col.shape=shape
	ground.add_child(col)
	ground.position.y=-0.2
	stage.add_child(ground)
	shot_dir=OS.get_environment("QS_MOTION_SHOTS")
	if DisplayServer.get_name()=="headless":shot_dir=""
	if not shot_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(shot_dir)
		RenderingServer.render_loop_enabled=false
		var floor_mesh:=MeshInstance3D.new()
		var mesh:=BoxMesh.new()
		mesh.size=shape.size
		var material:=StandardMaterial3D.new()
		material.albedo_color=Color("#858991")
		mesh.material=material
		floor_mesh.mesh=mesh
		ground.add_child(floor_mesh)
		var sky:=WorldEnvironment.new()
		sky.environment=Environment.new()
		sky.environment.background_mode=Environment.BG_COLOR
		sky.environment.background_color=Color("#bccbd7")
		sky.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		sky.environment.ambient_light_energy=0.75
		sky.environment.ambient_light_color=Color("#e4e9ff")
		stage.add_child(sky)
		var sun:=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(-47.0,-35,0)
		sun.light_energy=1.2
		sun.shadow_enabled=true
		stage.add_child(sun)
		camera=Camera3D.new()
		camera.fov=48
		stage.add_child(camera)
		camera.make_current()
	player=Hero.new()
	stage.add_child(player)
	stage.hero=player
	var arms:=Arsenal.new()
	arms.process_mode=Node.PROCESS_MODE_DISABLED
	stage.add_child(arms)
	stage.arsenal=arms
	seat=Seat.new()
	stage.add_child(seat)
	seat.setup(player)
	stage.seat=seat
	var fists:=Fists.new()
	fists.process_mode=Node.PROCESS_MODE_DISABLED
	stage.add_child(fists)
	stage.fists=fists
	skin=Actor.new()
	stage.add_child(skin)
	skin.setup(player,arms,seat,fists)
	ck(skin.dst!=null and player.loco!=null,"production rigs and captures loaded")
	if not skin.dst or not player.loco:quit(2);return
	# Check the real visible locomotion path when the player has intentionally
	# stowed their weapon and is walking backward to clear the swinging door.
	player.global_position=Vector3(0,0.02,-12)
	player.yaw=0.0
	player.model.rotation.y=0.0
	for i in 20:await after_pose.sampled
	player.auto=true
	player.face_lock=true
	player.auto_face=0.0
	player.auto_to=player.global_position+Vector3(0,0,-1.6)
	arms.stow(true)
	var back:=0.0
	var start:=player.global_position
	var auto_pose:=""
	for fr in 42:
		await after_pose.sampled
		back=maxf(back,player.loco.side.y)
		auto_pose=skin.current
	print("AUTOMOTION backwards_blend=",back," moved=",player.global_position-start," visible=",auto_pose)
	ck(back>0.6 and player.global_position.z<start.z-0.25,"captured backward approach while facing car")
	ck(auto_pose=="Locomotion","single calibrated locomotion rig during auto walk")
	player.auto=false
	player.face_lock=false
	arms.stow(false)
	if player.loco:
		player.loco.start_jump(true)
		player.loco.w_move=1.0
		player.hold=true
		ck(player.loco.jump==0 and player.loco.w_move==0.0 and player.velocity.length()<0.001,"held actor has no stale airborne/run pose")
		player.hold=false
	var models:=OS.get_environment("QS_MOTION_CARS")
	var cases:=models.split(",") if not models.is_empty() else PackedStringArray(["chevrolet_tracker_redline","chevrolet_cobalt_2014","generic_hatchback_2011","chevrolet_tahoe_2007"])
	for id in cases:
		var c:=Car.create(id)
		if c==null:
			ck(false,"Car.create "+id);continue
		stage.add_child(c)
		c.freeze=true
		c.position.y=-c.floor_y+0.02
		stage.cars.append(c)
		var door:=c.door_point()
		player.global_position=door+c.global_basis.x*c.side*1.1
		if OS.get_environment("QS_MOTION_FAR")=="1":player.global_position=c.to_global(Vector3(-c.side*(c.half_width+0.92),c.floor_y,0))
		player.global_position.y=.035
		player.yaw=atan2(-c.side,0.0)
		player.model.rotation.y=player.yaw
		player.reset_physics_interpolation()
		for i in 15:await after_pose.sampled
		var scale0:Vector3=skin.dst.global_basis.get_scale()
		stage._begin_entry()
		var states:={}
		var worst_hip_step:=0.0
		var prev_hip:=pt(skin.dst,"CC_Base_Hip")
		var biggest_scale_error:=0.0
		var max_floor_penetration:=0.0
		var min_out_height:=1e6
		var max_head_over:=0.0
		var max_head_step:=0.0
		var prev_head:=pt(skin.dst,"CC_Base_Head")
		var max_hand_err:=0.0
		var max_seat_err:=0.0
		var sample_started:=false
		for frame in 600:
			await after_pose.sampled
			if stage._entry.is_empty():break
			var st:String=stage._entry.phase
			states[st]=int(states.get(st,0))+1
			var n:int=states[st]
			if (st=="walk" and n==12) or (st=="reach" and n==24) or (st=="open" and n==20) or (st=="in" and n in [28,46,70]) or (st=="shut" and n==12):
				_shot(c,"entry_"+st+"_"+str(n),st in ["reach","in","shut"])
			var m:=measure(c)
			var hp:=pt(skin.dst,"CC_Base_Hip")
			var h:=pt(skin.dst,"CC_Base_Head")
			biggest_scale_error=maxf(biggest_scale_error,scale0.distance_to(skin.dst.global_basis.get_scale()))
			if st=="in":
				sample_started=true
				max_floor_penetration=maxf(max_floor_penetration,-minf(pt(skin.dst,"CC_Base_L_ToeBase").y,pt(skin.dst,"CC_Base_R_ToeBase").y))
				if seat.place>.9 and seat.duck<.15:
					max_head_over=maxf(max_head_over,float(m.head.y)+0.20-Seat.ceiling(c))
				if seat.place>.95:
					max_seat_err=maxf(max_seat_err,(m.hip as Vector3).distance_to(Seat.hip_local(c)))
			if st in ["reach","open"]:
				for i in 2:
					var w:float=seat.hand_r_w if i==0 else seat.hand_l_w
					var target:Vector3=seat.hand_r if i==0 else seat.hand_l
					var hand_world:Transform3D=skin._world("R_Hand" if i==0 else "L_Hand")*skin.grip[i]
					if w>.8:max_hand_err=maxf(max_hand_err,hand_world.origin.distance_to(target))
			if sample_started:
				worst_hip_step=maxf(worst_hip_step,prev_hip.distance_to(hp))
				max_head_step=maxf(max_head_step,prev_head.distance_to(h))
			prev_hip=hp
			prev_head=h
		for i in 25:await after_pose.sampled
		var seated:=measure(c)
		_shot(c,"entry_seated",true)
		print("SEAT ",id," states=",states," hip=",seated.hip," expected=",Seat.hip_local(c)," head=",seated.head," ceiling=",Seat.ceiling(c)," feet=",seated.l_foot,"/",seated.r_foot," reach_wrist_error=",max_hand_err," hip_step=",worst_hip_step," head_step=",max_head_step," min_toepentr=",max_floor_penetration," head_over=",max_head_over," seat_error=",max_seat_err," scale_error=",biggest_scale_error)
		ck(stage.car==c and stage._entry.is_empty(),"actual entry finishes "+id)
		ck(biggest_scale_error<0.0001,"visible rig maintains scale "+id)
		ck(worst_hip_step<0.15 and max_head_step<0.18,"no single-frame entry snap "+id)
		ck((seated.hip as Vector3).distance_to(Seat.hip_local(c))<0.15,"visible pelvis stays on measured seat "+id)
		ck(seated.head.y+0.16<Seat.ceiling(c)+0.07,"visible head clears cabin roof "+id)
		var wheel_error:=0.0
		var steering_error:=0.0
		for turn in [0.0,-1.0,1.0]:
			c._steer=c.max_steer*turn
			for i in 23:await after_pose.sampled
			var x:=c.get_global_transform_interpolated()
			var center:=x*Seat.wheel_local(c)
			for i in 2:
				var sign_:float=1.0 if i==0 else -1.0
				var angle:float=(0.48 if sign_>0.0 else PI-0.48)-seat._steer*1.6
				var point:=center+(-x.basis.x.normalized()*cos(angle)+(x.basis.y.normalized()*0.92-x.basis.z.normalized()*0.39)*sin(angle))*0.17
				var hand:Transform3D=skin._world("R_Hand" if i==0 else "L_Hand")*skin.grip[i]
				if turn==0.0:wheel_error=maxf(wheel_error,point.distance_to(hand.origin))
				else:steering_error=maxf(steering_error,point.distance_to(hand.origin))
		c._steer=0.0
		for i in 23:await after_pose.sampled
		print("WHEEL ",id," max_grip_error=",wheel_error," full_lock_error=",steering_error)
		ck(wheel_error<0.07 and steering_error<0.16,"hands track calibrated wheel through left/right steering "+id)

		ck(max_floor_penetration<0.04,"entering feet stay above pavement "+id)
		if c._door:ck(max_hand_err<0.26,"visible palm reaches latch before releasing swinging door "+id)
		if stage.car==c:
			c.freeze=true
			c.linear_velocity=Vector3.ZERO
			stage._begin_exit()
			states={}
			var exit_hip_step:=0.0
			var exit_head_step:=0.0
			var prev_exit_hip:=pt(skin.dst,"CC_Base_Hip")
			var prev_exit_head:=pt(skin.dst,"CC_Base_Head")
			for frame in 400:
				await after_pose.sampled
				if stage._exit.is_empty():break
				var st:String=stage._exit.phase
				states[st]=int(states.get(st,0))+1
				if st=="out" and int(states[st]) in [24,46,73]:_shot(c,"exit_out_"+str(states[st]),true)
				var hp:=pt(skin.dst,"CC_Base_Hip")
				var hh:=pt(skin.dst,"CC_Base_Head")
				exit_hip_step=maxf(exit_hip_step,prev_exit_hip.distance_to(hp))
				exit_head_step=maxf(exit_head_step,prev_exit_head.distance_to(hh))
				prev_exit_hip=hp
				prev_exit_head=hh
				min_out_height=minf(min_out_height,minf(pt(skin.dst,"CC_Base_L_ToeBase").y,pt(skin.dst,"CC_Base_R_ToeBase").y))
			for i in 30:await after_pose.sampled
			print("EXIT ",id," states=",states," foot_y=",min_out_height," hip_step=",exit_hip_step," head_step=",exit_head_step," hero=",player.global_position," floor=",player.is_on_floor())
			ck(not player.hold and stage._exit.is_empty() and stage.car==null and player.is_on_floor(),"actual exit returns standing on ground "+id)
			ck(exit_hip_step<0.16 and exit_head_step<0.20,"no single-frame exit snap "+id)
			ck(min_out_height>-0.04,"exiting feet stay above pavement "+id)
		else:
			stage._cancel_entry()
		stage.cars.erase(c)
		c.queue_free()
		await after_pose.sampled
	print("PLAYER_CAR RESULT failures=",failures)
	quit(0 if failures==0 else 1)
