extends Node
## Default outfit. The original skeleton remains the controller for seats, IK and combat.
const FILE := "res://assets/people/party-8750434.glb"
var hero: Hero
var arms: Arsenal
var seat: Seat
var fists: Fists
var skin: Node3D
var dst: Skeleton3D
var src: Skeleton3D
var ap: AnimationPlayer
var links := []
var hip := -1
var src_hip := -1
var current := ""
var elapsed := 0.0
var duration := 0.0
var phase := 0.0
var previous := []
var shot := 0.0
var extra: Node3D
var grip := []
var source_model: Node3D

func setup(h: Hero, a: Arsenal, s: Seat, f: Fists) -> void:
	hero=h
	arms=a
	seat=s
	fists=f
	process_priority=90
	arms.shot_fired.connect(_shot)
	_bind()

func _shot(_pos: Vector3) -> void:
	shot=0.24

func _bind() -> void:
	source_model=hero.model
	skin=null
	extra=null
	current=""
	links.clear()
	previous.clear()
	if hero.look!="rb_m10" or not ResourceLoader.exists(FILE): return
	var scene := load(FILE) as PackedScene
	if not scene: return
	var body := scene.instantiate() as Node3D
	dst=Hero._find_skel(body)
	src=hero.skel
	var players := body.find_children("*","AnimationPlayer",true,false)
	if not src or not dst or players.is_empty():
		body.free()
		return
	ap=players[0]
	ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for n in ["Walk","WalkIn","WalkOut","Idle","ArmedRun","RunIn","RunOut","Shoot","Side","Dual","Blast","Cover"]:
		if not ap.has_animation(n):
			body.free()
			return
	var old := hero.model.find_children("*","MeshInstance3D",true,false)
	skin=body
	hero.model.add_child(skin)
	skin.scale=Vector3.ONE*(1.80/1.8391/hero.model.scale.x)
	skin.position.y=-hero.model.position.y/hero.model.scale.y
	for mesh in old:
		if mesh.get_parent()==src or (mesh as MeshInstance3D).skin: mesh.hide()
	for mesh in skin.find_children("*","MeshInstance3D",true,false):
		mesh.layers |= Hero.ACTOR_LAYER
	hip=dst.find_bone("CC_Base_Hip")
	src_hip=src.find_bone("Hips")
	for i in dst.get_bone_count(): previous.append(dst.get_bone_pose(i))
	for pair in [["Hips","Hip"],["Spine","Waist"],["Spine1","Spine01"],["Spine2","Spine02"],["Neck","NeckTwist01"],["Head","Head"]]:
		_pair(pair[0],pair[1])
	for side in ["Left","Right"]:
		var p: String=side.left(1)+"_"
		for pair in [["Shoulder","Clavicle"],["Arm","Upperarm"],["ForeArm","Forearm"],["Hand","Hand"],["UpLeg","Thigh"],["Leg","Calf"],["Foot","Foot"],["ToeBase","ToeBase"]]:
			_pair(side+pair[0],p+pair[1],(1 if side=="Left" else -1) if pair[0] in ["Arm","ForeArm","Hand"] else 0)
	grip=[_grip("R"),_grip("L")]
	_pose("Idle",0.0,0.0)

func _pair(a:String,b:String,arm:int=0) -> void:
	var i:=src.find_bone(a)
	var j:=dst.find_bone("CC_Base_"+b)
	if i<0 or j<0: return
	var r:Basis=(hero.model.global_transform.affine_inverse()*src.global_transform*src.get_bone_global_rest(i)).basis.orthonormalized()
	if arm:
		r=Basis(Quaternion(r.x,Vector3.RIGHT*arm))*r
	elif a in ["Hips","Spine","Spine1","Spine2","Neck","Head"]:
		r=Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)
	var d:=dst.get_bone_global_rest(j).basis.orthonormalized()
	links.append([i,j,r.inverse()*d])

func _grip(side:String) -> Transform3D:
	var p:="CC_Base_"+side+"_"
	var a:=dst.get_bone_rest(dst.find_bone(p+"Index1")).origin
	var b:=dst.get_bone_rest(dst.find_bone(p+"Pinky1")).origin
	var z:=dst.get_bone_rest(dst.find_bone(p+"Mid1")).origin.normalized()
	var y:=(a-b).slide(z).normalized()
	var x:=y.cross(z).normalized()
	return Transform3D(Basis(x,y,z),(a+b)*0.5-z*2.2+x*(3.0 if side=="R" else -3.0))

func _follow() -> void:
	dst.reset_bone_poses()
	var rel:=dst.global_transform.affine_inverse()*src.global_transform
	dst.set_bone_pose_position(hip,rel*src.get_bone_global_pose(src_hip).origin)
	for link in links:
		var j:int=link[1]
		var parent:=dst.get_bone_global_pose(dst.get_bone_parent(j)).basis.orthonormalized()
		var world:=rel.basis*src.get_bone_global_pose(link[0]).basis
		var rot:Basis=parent.inverse()*world.orthonormalized()*link[2]
		dst.set_bone_pose_rotation(j,rot.orthonormalized().get_rotation_quaternion())

func _choose(speed:float) -> String:
	if hero.hold or seat.active() or hero.auto or arms.stowed or fists.w>0.01 or not hero.is_on_floor() or arms._reload>0.0: return ""
	if arms.kind==0 and Input.is_physical_key_pressed(KEY_Y):return "Blast"
	if arms.kind==1:
		if Input.is_physical_key_pressed(KEY_U):return "Dual"
		if Input.is_physical_key_pressed(KEY_I):return "Side"
		if Input.is_physical_key_pressed(KEY_O):return "Cover"
		if arms.aiming and speed<0.3:return "Shoot"
	if arms.aiming:return ""
	var early:=elapsed<duration-0.04
	if arms.kind==1 and hero.want.length()<0.1 and (current=="ArmedRun" or current=="RunIn" or (current=="RunOut" and early)):return "RunOut"
	if arms.kind==1 and speed>3.0:
		return "ArmedRun" if current=="ArmedRun" or (current=="RunIn" and not early) else "RunIn"
	if speed>2.25 or hero.want.length()>2.25:return ""
	if speed>0.24 and hero.want.length()>0.1:
		return "Walk" if current=="Walk" or (current=="WalkIn" and not early) else "WalkIn"
	if current=="Walk" or (current=="WalkOut" and early):return "WalkOut"
	return "Idle"

func _pose(n:String,dt:float,speed:float) -> void:
	if current!=n:
		for i in previous.size():previous[i]=dst.get_bone_pose(i)
		phase=0.16 if dt>0 and not seat.active() else 0.0
		ap.stop()
		current=n
		elapsed=0
		if n!="":
			duration=ap.get_animation(n).length
			if n.ends_with("In"):elapsed=maxf(0,duration-0.47)
			if n.ends_with("Out"):elapsed=maxf(0,duration-0.9)
			ap.play(n)
	if n=="":
		_follow()
	else:
		var rate:=clampf(speed/1.3,0.6,1.5) if n=="Walk" else (clampf(speed/3.25,0.75,1.6) if n=="ArmedRun" else 1.0)
		elapsed+=dt*(2.0 if n.ends_with("Out") else rate)
		var t:=minf(duration,elapsed) if n.ends_with("In") or n.ends_with("Out") or n=="Blast" else fmod(elapsed,duration)
		if n=="Shoot": t=0.9+shot*0.9
		ap.seek(t,true)
	if phase>0:
		phase=maxf(0,phase-dt)
		for i in previous.size():
			var pose:Transform3D=previous[i]
			dst.set_bone_pose(i,pose.interpolate_with(dst.get_bone_pose(i),1.0-phase/0.16))
	_weapons(n)

func _weapons(n:String) -> void:
	if extra:extra.visible=false
	if not arms._socket or arms.stowed or arms.kind==0:return
	var tr:Transform3D=dst.global_transform*dst.get_bone_global_pose(dst.find_bone("CC_Base_R_Hand"))*grip[0]
	tr.basis=tr.basis.orthonormalized()
	if arms.aiming and n not in ["Side","Dual"] and absf(arms.aim_dir.y)<0.99:
		tr.basis=Basis.looking_at(arms.aim_dir,Vector3.UP,true)
	arms._socket.top_level=true
	arms._socket.global_transform=tr
	if n=="Dual" and arms._guns[1]:
		if not extra:
			extra=arms._guns[1].duplicate()
			skin.add_child(extra)
		tr=dst.global_transform*dst.get_bone_global_pose(dst.find_bone("CC_Base_L_Hand"))*grip[1]
		tr.basis=tr.basis.orthonormalized()
		extra.global_transform=tr.translated_local(-Arsenal.GRIP[1])
		extra.visible=true

func _process(dt:float) -> void:
	if source_model!=hero.model:_bind()
	if not skin or not hero.visible:return
	shot=maxf(0,shot-dt)
	var speed:=Vector2(hero.velocity.x,hero.velocity.z).length()
	_pose(_choose(speed),dt,speed)
