extends Node3D
## Fixed 30 fps capture on a small section of the actual cafe and pavement.
## Uses the same Hero, Ped, and input actions as the desktop build.
const Yard=preload("res://lab/yard.gd")
var seat=self
var arsenal=self
var aiming:=false
var cam_pitch:=0.0
var cam_yaw:=0.0

func active() -> bool:return false
func _light() -> bool:return true

func record(dir:String,render:=true) -> bool:
	seed(98143)
	var tree:=get_tree()
	for key in ["move_left","move_right","move_fwd","move_back","sprint","jump"]:
		if not InputMap.has_action(key):InputMap.add_action(key)
	var vp:=SubViewport.new()
	vp.size=Vector2i(864,486)
	vp.own_world_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_2X
	add_child(vp)
	var set3d:=Yard.new()
	vp.add_child(set3d)
	set3d._world()
	var cam:Camera3D=set3d.cam
	cam.fov=34.0
	for child in set3d.get_children():
		if child is DirectionalLight3D:
			child.rotation_degrees=Vector3(-37,34,0)
			child.directional_shadow_max_distance=24
			child.light_energy=1.68
	set3d.box(Vector3(0,-0.11,0),Vector3(48,0.22,38),set3d.surface("ph_pave","ede8de",3.7))
	set3d.flush()
	var ground:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(48,0.22,38)
	shape.shape=box
	ground.add_child(shape)
	ground.position.y=-0.11
	set3d.add_child(ground)
	var cafe:=Interiors.new()
	set3d.add_child(cafe)
	cafe.setup(self)
	cafe.add_eatery("cafe",-8,-22,8,-10,1)
	cafe.position.y=-cafe.places[0].root.position.y
	var pair:Array[Ped]=[]
	for i in 2:
		var ped:=Ped.new()
		set3d.add_child(ped)
		ped.setup(load("res://assets/people/"+("rb_m03" if i==0 else "rb_f05")+".glb"))
		ped.position=Vector3(1.3+i*1.34,0,-2.03)
		ped.yaw=1.4 if i==0 else -1.41
		ped.state="talk"
		ped.talk_t=80.0
		pair.append(ped)
	pair[0].mate=pair[1]
	pair[1].mate=pair[0]
	var actor:=Hero.new()
	set3d.add_child(actor)
	actor.walk_mode=true
	actor.position.x=-3.7
	actor.yaw=1.03
	actor._prev_yaw=actor.yaw
	var post:=Posture.new()
	set3d.add_child(post)
	post.setup(actor,self)
	var folder:=dir.path_join("gait")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return false
	var file:=FileAccess.open(folder.path_join("gait.txt"),FileAccess.WRITE)
	if not file:return false
	file.store_line("frame,x_m,speed_m_s,yaw_rad,left_ankle_deg,right_ankle_deg")
	var previous:Array=[]
	var peak:=0.0
	var turn:=0.0
	var prior:=actor.yaw
	var look_x:=actor.position.x
	for i in range(-9,270):
		match i:
			27:Input.action_press("move_right")
			103:actor.walk_mode=false
			141:
				Input.action_release("move_right")
				Input.action_press("move_left")
			189:
				Input.action_release("move_left")
				actor.walk_mode=true
			222:Input.action_press("move_left")
			254:Input.action_release("move_left")
		for j in 2:
			pair[j].speaking=0.15 if (i/60)%2==j else 0.0
			pair[j].tick(1.0/30,func(_a):return false,true)
		for person in cafe.places[0].people:person.tick(1.0/30)
		for person in cafe.places[0].staff:person.tick(1.0/30)
		var vel:=actor.velocity.x
		look_x=lerpf(look_x,actor.position.x+vel*0.135,0.23)
		var radius:=3.95+smoothstep(0,85,i)*0.85
		cam.position=Vector3(look_x+0.88*cos(i*0.013),1.17,radius)
		cam.look_at(Vector3(look_x,0.97,0))
		cam_yaw=wrapf(actor.yaw-PI,-PI,PI)
		await tree.process_frame
		if render:await RenderingServer.frame_post_draw
		if i<0:continue
		var data:=[i,actor.position.x,actor.velocity.length(),actor.yaw]
		var frame:Array=[]
		for bone in ["LeftFoot","RightFoot"]:
			var q:=actor.skel.get_bone_pose_rotation(actor.skel.find_bone(bone))
			if not q.is_finite():return false
			var delta:=0.0 if previous.is_empty() else rad_to_deg(q.angle_to(previous[frame.size()]))
			peak=maxf(peak,delta)
			data.append(delta)
			frame.append(q)
		previous=frame
		turn=maxf(turn,absf(wrapf(actor.yaw-prior,-PI,PI)))
		prior=actor.yaw
		file.store_csv_line(PackedStringArray(data))
		if render and vp.get_texture().get_image().save_jpg(folder.path_join("%04d.jpg"%i),0.952)!=OK:return false
	file.close()
	print("GAIT max ankle change=",peak," max yaw step=",rad_to_deg(turn)," final x=",actor.position.x)
	return peak<65.0 and rad_to_deg(turn)<20.0 and actor.position.x<0.0
