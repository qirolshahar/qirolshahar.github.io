extends SceneTree
## Reproducible actual rig and movement test, no mock meshes and no heavy city loading.
const Actor=preload("res://scripts/actorcore.gd")
var failures:=0
var stage:Node3D
var camera:Camera3D
var image_dir:=""
func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,what:String)->void:
	print("MOTIONTEST ", "PASS " if ok else "FAIL ", what)
	if not ok:failures+=1

func _pt(s:Skeleton3D,n:String)->Vector3:
	return s.global_transform*s.get_bone_global_pose(s.find_bone(n)).origin

func _shot(n:String,at:Vector3,off:Vector3)->void:
	if image_dir.is_empty() or DisplayServer.get_name()=="headless":return
	camera.global_position=at+off
	camera.look_at(at,Vector3.UP)
	await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(image_dir.path_join(n+".png"))

func _run()->void:
	# the pavements of the real streets
	var streets: Dictionary = load("res://models/samarkand/net.res").more
	City._load_land(streets)
	City.roads = RoadNet.new()
	City.roads.setup(streets)
	seed(9431)
	for n in ["move_left","move_right","move_fwd","move_back","sprint","jump","walk"]:
		if not InputMap.has_action(n):InputMap.add_action(n)
	image_dir=OS.get_environment("QS_PED_SHOTS")
	if DisplayServer.get_name()!="headless":RenderingServer.render_loop_enabled=false
	if not image_dir.is_empty():DirAccess.make_dir_recursive_absolute(image_dir)
	stage=Node3D.new()
	root.add_child(stage)
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("#9bb5cf")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color.WHITE
	world.environment.ambient_light_energy=0.65
	stage.add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-28,0)
	sun.light_energy=1.2
	sun.shadow_enabled=true
	stage.add_child(sun)
	camera=Camera3D.new()
	camera.fov=45.0
	stage.add_child(camera)
	camera.make_current()
	var floor_body:=StaticBody3D.new()
	var floor_shape:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(200,0.4,200)
	floor_shape.shape=shape
	floor_body.add_child(floor_shape)
	floor_body.position.y=-0.2
	stage.add_child(floor_body)
	var floor_mesh:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=shape.size
	var surface:=StandardMaterial3D.new()
	surface.albedo_color=Color("#777b7e")
	mesh.material=surface
	floor_mesh.mesh=mesh
	floor_body.add_child(floor_mesh)
	var player:=Hero.new()
	stage.add_child(player)
	player.position=Vector3(0,0.02,20)
	var arms:=Arsenal.new()
	arms.process_mode=Node.PROCESS_MODE_DISABLED
	stage.add_child(arms)
	var seat:=Seat.new()
	seat.process_mode=Node.PROCESS_MODE_DISABLED
	stage.add_child(seat)
	var fists:=Fists.new()
	fists.process_mode=Node.PROCESS_MODE_DISABLED
	stage.add_child(fists)
	var skin:=Actor.new()
	stage.add_child(skin)
	skin.setup(player,arms,seat,fists)
	_check(skin.dst!=null and player.loco!=null,"actual visible hero rig and capture loaded")
	if not skin.dst or not player.loco:quit(2);return
	var movie:=OS.get_environment("QS_PED_VIDEO")
	if not movie.is_empty() and DisplayServer.get_name()!="headless":
		await _record_clip(player,skin,floor_body,movie)
		quit(0)
		return
	for i in 30:await physics_frame
	for i in 2:await process_frame
	for mode in ["walk","run","sprint"]:
		player.walk_mode=mode=="walk"
		if mode=="sprint":Input.action_press("sprint")
		else:Input.action_release("sprint")
		Input.action_press("move_fwd")
		var min_gap:=10.0
		var turn_gap:=10.0
		var min_knee:=10.0
		var min_height:=10.0
		var max_speed:=0.0
		var samples:=0
		for fr in 120:
			await process_frame
			if fr<18:continue
			var sk:Skeleton3D=skin.dst
			var side:=Vector3(cos(player.yaw),0,-sin(player.yaw))
			var gap:=(_pt(sk,"CC_Base_L_Foot")-_pt(sk,"CC_Base_R_Foot")).dot(side)
			var knee:=(_pt(sk,"CC_Base_L_Calf")-_pt(sk,"CC_Base_R_Calf")).dot(side)
			var sole:=minf(_pt(sk,"CC_Base_L_ToeBase").y,_pt(sk,"CC_Base_R_ToeBase").y)-player.global_position.y
			if absf(player._yaw_rate)>0.5 or fr<40:
				if gap<0.03:print("TURN fr=",fr," gap=",gap," speed=",player.velocity.length()," yaw=",player.yaw," yawrate=",player._yaw_rate," floor=",player.is_on_floor()," air=",player.loco.air_w," land=",player.loco.land_w," jump=",player.loco.jump)
				turn_gap=minf(turn_gap,gap)
				continue
			min_gap=minf(min_gap,gap)
			min_knee=minf(min_knee,knee)
			min_height=minf(min_height,sole)
			max_speed=maxf(max_speed,Vector2(player.velocity.x,player.velocity.z).length())
			samples+=1
			if fr==60 or fr==95:
				var fwd:=Vector3(sin(player.yaw),0,cos(player.yaw))
				await _shot("hero_"+mode+"_"+str(fr),player.global_position+Vector3.UP*0.9,-fwd*3.0+Vector3.UP*0.25)
		Input.action_release("move_fwd")
		Input.action_release("sprint")
		print("HERO gait=",mode," speed=",max_speed," foot_min_m=",min_gap," knee_min_m=",min_knee," sole_min_m=",min_height," samples=",samples," turning_gap=",turn_gap)
		_check(min_gap>0.115 and min_knee>0.025 and min_height>-0.035 and samples>60 and turn_gap>-0.035,"hero "+mode+" feet separate, no floor penetration")
		for i in 40:await process_frame
	player.visible=false
	player.process_mode=Node.PROCESS_MODE_DISABLED
	skin.process_mode=Node.PROCESS_MODE_DISABLED
	var police:=Police.new()
	stage.add_child(police)
	police.process_mode=Node.PROCESS_MODE_DISABLED
	for asset in ["rb_p02","rb_p03"]:
		var holder:=Node3D.new()
		stage.add_child(holder)
		holder.global_position=Vector3(0,0,-4)
		var model:Node3D=load("res://assets/people_sd/"+asset+".glb").instantiate()
		holder.add_child(model)
		var sk:=Hero._find_skel(model)
		Hero.fit_rig(model,sk,holder)
		var officer:={"node":holder,"model":model,"skel":sk,"entry":[holder,model,sk,model.transform],"kneel":0.0}
		for speed in [1.5,4.4]:
			var min_wrists:=10.0
			var min_elbows:=10.0
			var swing_min:=10.0
			var swing_max:=-10.0
			var base_wrists:=10.0
			for fr in 180:
				police._animate(officer,1.0/60.0,speed)
				if fr<30:continue
				base_wrists=minf(base_wrists,(_pt(sk,"LeftHand")-_pt(sk,"RightHand")).dot(Vector3.RIGHT))
				police._relaxed_arms(officer,speed,1.0)
				var gap:=(_pt(sk,"LeftHand")-_pt(sk,"RightHand")).dot(Vector3.RIGHT)
				var elbows:=(_pt(sk,"LeftForeArm")-_pt(sk,"RightForeArm")).dot(Vector3.RIGHT)
				min_wrists=minf(min_wrists,gap)
				min_elbows=minf(min_elbows,elbows)
				var sw:=(_pt(sk,"LeftHand")-_pt(sk,"RightHand")).z
				swing_min=minf(swing_min,sw)
				swing_max=maxf(swing_max,sw)
				if fr==65 or fr==102:await _shot(asset+"_"+str(speed)+"_"+str(fr),holder.global_position+Vector3.UP*0.9,Vector3(-1.6,0.15,3.1))
			print("POLICE ",asset," speed=",speed," original_min_hand_gap=",base_wrists," hand_gap=",min_wrists," elbow_gap=",min_elbows," arm_swing_range=",swing_max-swing_min)
			_check(min_wrists>0.17 and min_elbows>0.22 and swing_max-swing_min>0.15,"police "+asset+" "+str(speed)+" m/s relaxed separate alternating arms")
		holder.queue_free()
		await process_frame
	floor_body.position.y=City.rise(Vector3.ZERO)+City.ROAD_Y-0.2
	for case in range(3):
		var ped:=Ped.new()
		ped.net=City.roads
		stage.add_child(ped)
		ped.setup(load("res://assets/people_sd/"+("rb_f05" if case==2 else "rb_m03")+".glb"))
		ped.position=City.lift(Vector3(0,City.ROAD_Y,0))
		ped.yaw=0
		ped.model.rotation.y=0
		ped.vel=Vector3(0,0,1.1)
		for fr in 80:ped._animate(1.0/60,true)
		var start:=ped.global_position
		ped.knock([Vector3(0,0,7),Vector3(6,0,0),Vector3(-4,0,-5)][case])
		var min_joint:=10.0
		var max_joint:=0.0
		var torso_max:=0.0
		var first:=ped.skel.get_bone_pose_rotation(ped.skel.find_bone("LeftForeArm"))
		var bend:=0.0
		var permitted:=func(_a):return true
		var alive:=true
		for i in 720:
			alive=ped.tick(1.0/60,permitted,true,true)
			if i<120:
				var q:=ped.skel.get_bone_pose_rotation(ped.skel.find_bone("LeftForeArm"))
				bend=maxf(bend,q.angle_to(first))
			if i>100 and i<120:
				for j in ["Hips","Head","LeftHand","RightHand","LeftFoot","RightFoot"]:
					var pt:=_pt(ped.skel,j)
					var gy:=City.rise(pt)+(City.SIDEWALK_H if City.on_pavement(pt.x,pt.z) else City.ROAD_Y)
					min_joint=minf(min_joint,pt.y-gy)
					max_joint=maxf(max_joint,pt.y-gy)
					if j in ["Hips","Head"]:torso_max=maxf(torso_max,pt.y-gy)
			if i in [10,33,110]:
				var off:=Vector3.UP*1.4+Vector3.UP.cross(ped._fall_dir)*3.2-ped._fall_dir*0.7
				await _shot("ped_"+str(case)+"_"+str(i),ped.global_position+Vector3.UP*0.45,off)
		print("FALL case=",case," displacement=",start.distance_to(ped.global_position)," arm_change_rad=",bend," settled=",ped._fall_settled," ground_min=",min_joint," ground_max=",max_joint," torso_max=",torso_max," retained_on_camera=",alive)
		_check(bend>0.25 and ped._fall_settled and ped.vel.length()<0.01 and min_joint>=0.0 and max_joint<0.55 and torso_max<0.32 and alive,"directional articulated fall settles and remains visible")
		for i in 120:alive=ped.tick(1.0/60,permitted,false,false)
		_check(not alive,"off-camera body recycles after delay")
		ped.place(7,12.0,1)
		_check(ped.state=="walk" and absf(ped.model.rotation.x)<0.01 and not ped._fall_settled,"pooled person returns upright")
		ped.queue_free()
		await process_frame
	print("MOTIONTEST RESULT failures=",failures)
	quit(0 if failures==0 else 1)

# Video proof from the production motion functions, on an isolated test stage.
class MotionMain:
	extends Node
	var hero:Hero
	var car=null
	var _exit:Dictionary={}

func _record_clip(player:Hero,skin:Node,floor_body:StaticBody3D,dir:String)->void:
	DirAccess.make_dir_recursive_absolute(dir)
	var frame:=0
	player.yaw=PI
	player._prev_yaw=PI
	player.model.rotation.y=PI
	player.cam_yaw=0.0
	for i in 30:await process_frame
	for part in ["walk","run","sprint"]:
		player.walk_mode=part=="walk"
		Input.action_press("move_fwd")
		if part=="sprint":Input.action_press("sprint")
		else:Input.action_release("sprint")
		for f in (60 if part=="walk" else (45 if part=="run" else 36)):
			for i in 4:await process_frame
			var heading:=Vector3(sin(player.yaw),0,cos(player.yaw))
			var at:=player.global_position+Vector3.UP*0.88
			camera.global_position=at-heading*2.8+Vector3.UP*0.32
			camera.look_at(at,Vector3.UP)
			_frame(dir,frame)
			frame+=1
	Input.action_release("move_fwd")
	Input.action_release("sprint")
	player.visible=false
	player.process_mode=Node.PROCESS_MODE_DISABLED
	skin.process_mode=Node.PROCESS_MODE_DISABLED
	var test_main:=MotionMain.new()
	test_main.hero=player
	stage.add_child(test_main)
	var police:=Police.new()
	stage.add_child(police)
	police.process_mode=Node.PROCESS_MODE_DISABLED
	police.main=test_main
	police.stars=1
	floor_body.position.y=City.rise(Vector3.ZERO)+City.ROAD_Y-0.2
	for mode in range(2):
		var holder:=Node3D.new()
		stage.add_child(holder)
		holder.global_position=City.lift(Vector3(0,City.ROAD_Y,0))
		var asset:="rb_p02" if mode==0 else "rb_p03"
		var model:Node3D=load("res://assets/people/"+asset+".glb").instantiate()
		holder.add_child(model)
		var sk:=Hero._find_skel(model)
		Hero.fit_rig(model,sk,holder)
		var o:={"node":holder,"model":model,"skel":sk,"entry":[holder,model,sk,model.transform],"kneel":0.0,
			"gun":null,"t":0.0,"st":"walk","posted":false}
		for f in 54:
			for i in 4:
				player.global_position=holder.global_position+Vector3(0,0,5.8 if mode==0 else 15.0)
				police._tick_calm(o,1.0/60.0)
				await process_frame
			var at:=holder.global_position+Vector3.UP*0.86
			camera.global_position=at+Vector3(-1.95,0.25,2.55)
			camera.look_at(at,Vector3.UP)
			_frame(dir,frame)
			frame+=1
		holder.queue_free()
		await process_frame
	for case in range(3):
		var ped:=Ped.new()
		ped.net=City.roads
		stage.add_child(ped)
		ped.setup(load("res://assets/people/"+("rb_f05" if case==2 else "rb_m03")+".glb"))
		ped.position=City.lift(Vector3(0,City.ROAD_Y,0))
		ped.yaw=0.0
		ped.model.rotation.y=0.0
		ped.vel=Vector3(0,0,1.1)
		for fr in 80:ped._animate(1.0/60.0,true)
		var impact:Vector3=[Vector3(0,0,7),Vector3(6,0,0),Vector3(-4,0,-5)][case]
		var fd:=impact.normalized()
		var camera_off:=Vector3.UP*1.0+Vector3.UP.cross(fd)*3.3-fd*0.65
		for f in 50:
			if f==12:ped.knock(impact)
			for i in 4:
				if f<12:
					ped.position.z+=1.1/60.0
					ped._animate(1.0/60.0,true)
				else:
					ped.tick(1.0/60.0,func(_a):return true,true,true)
				await process_frame
			var at:=ped.global_position+Vector3.UP*lerpf(0.9,0.45,smoothstep(12.0,26.0,float(f)))
			camera.global_position=at+camera_off
			camera.look_at(at,Vector3.UP)
			_frame(dir,frame)
			frame+=1
		ped.queue_free()
		await process_frame
	print("MOTIONVIDEO frames=",frame," duration at 15fps=",frame/15.0)

func _frame(dir:String,index:int)->void:
	RenderingServer.force_draw(false)
	if index==0 or index in [141,195,249,299,349]:
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(dir.path_join("motion_%04d.jpg"%index),0.91)
