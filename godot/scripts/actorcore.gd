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
	if seat.active():_driver()
	_weapons(n)

func _weapons(n:String) -> void:
	if extra:extra.visible=false
	if not arms._socket or arms.stowed or arms.kind==0:return
	if arms.kind==2:
		arms._socket.top_level=true
		arms._socket.global_transform=_rifle()
		return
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

func _joint(n:String)->int:
	return dst.find_bone("CC_Base_"+n)

func _world(n:String)->Transform3D:
	return dst.global_transform*dst.get_bone_global_pose(_joint(n))

func _turn_joint(i:int,q:Quaternion)->void:
	var p:=dst.get_bone_parent(i)
	var frame:=(dst.global_basis*dst.get_bone_global_pose(p).basis).orthonormalized()
	var local:=frame.inverse()*Basis(q)*frame
	dst.set_bone_pose_rotation(i,(local.get_rotation_quaternion()*dst.get_bone_pose_rotation(i)).normalized())

# Solve on the visible skeleton so forearm length and hand offsets match this outfit.
func _reach(side:String,target:Vector3,pole:Vector3,palm:Basis,weight:float)->void:
	var upper:=_joint(side+"Upperarm")
	var lower:=_joint(side+"Forearm")
	var hand:=_joint(side+"Hand")
	var slot:Transform3D=grip[0 if side=="R_" else 1]
	var rot:=palm*slot.basis.inverse()
	var wrist:=target-rot*(slot.origin*dst.global_basis.get_scale().x)
	var a:=_world(side+"Upperarm").origin
	var b:=_world(side+"Forearm").origin
	var c:=_world(side+"Hand").origin
	var l:=a.distance_to(b)
	var r:=b.distance_to(c)
	var d:=a.direction_to(wrist)
	var length:=clampf(a.distance_to(wrist),absf(l-r)+0.002,l+r-0.002)
	var along:=(l*l-r*r+length*length)/(2*length)
	var elbow:=a+d*along+pole.slide(d).normalized()*sqrt(maxf(0,l*l-along*along))
	_turn_joint(upper,Quaternion.IDENTITY.slerp(Quaternion(a.direction_to(b),a.direction_to(elbow)),weight))
	b=_world(side+"Forearm").origin
	c=_world(side+"Hand").origin
	_turn_joint(lower,Quaternion.IDENTITY.slerp(Quaternion(b.direction_to(c),b.direction_to(a+d*length)),weight))
	var local:=(dst.global_basis*dst.get_bone_global_pose(lower).basis).orthonormalized().inverse()*rot
	dst.set_bone_pose_rotation(hand,dst.get_bone_pose_rotation(hand).slerp(local.get_rotation_quaternion(),weight))
	for finger in ["Mid","Ring","Pinky","Index"]:
		for k in range(1,4):
			var i:=_joint(side+finger+str(k))
			var curl:=0.55 if finger=="Index" and side=="R_" else (1.12 if k==1 else 1.18)
			dst.set_bone_pose_rotation(i,dst.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion(Vector3.BACK,curl*weight*(1 if side=="R_" else -1)))

func _driver()->void:
	var w:=seat.place*(1.0-clampf(seat.duck*1.3,0,1))
	if w<0.001:return
	var car:=seat.car
	var xf:=car.get_global_transform_interpolated()
	var up:=xf.basis.y.normalized()
	var forward:=xf.basis.z.normalized()
	var right:=-xf.basis.x.normalized()
	var hip_pos:=_world("Hip").origin
	var neck:=_world("Head").origin
	var axis:=hip_pos.direction_to(neck)
	var target:=(up-forward*0.14).normalized()
	var q:=Quaternion.IDENTITY.slerp(Quaternion(axis,target),w)
	_turn_joint(_joint("Waist"),q)
	_turn_joint(_joint("Head"),q.inverse())
	var height:=(xf.affine_inverse()*_world("Head").origin).y
	var roof:=minf(car.roof-0.09,Seat.ceiling(car)+0.15)
	var feet:=[_world("L_Foot").origin,_world("R_Foot").origin]
	var lift:=clampf(roof-0.245-height,-0.06,0.255)
	dst.set_bone_pose_position(hip,dst.get_bone_pose_position(hip)+dst.global_basis.inverse()*up*lift*w)
	for index in 2:
		var side:="L_" if index==0 else "R_"
		var thigh:=_world(side+"Thigh").origin
		var knee:=_world(side+"Calf").origin
		var foot:=_world(side+"Foot").origin
		var goal:Vector3=feet[index]
		var leg:=thigh.direction_to(goal)
		var l:=thigh.distance_to(knee)
		var r:=knee.distance_to(foot)
		var dist:=clampf(thigh.distance_to(goal),0.05,l+r-0.001)
		var proj:=(l*l-r*r+dist*dist)/(2.0*dist)
		var bend:=(knee-thigh).slide(leg).normalized()
		var desired:=leg*proj+bend*sqrt(maxf(0,l*l-proj*proj))
		_turn_joint(_joint(side+"Thigh"),Quaternion(thigh.direction_to(knee),desired.normalized()))
		knee=_world(side+"Calf").origin
		_turn_joint(_joint(side+"Calf"),Quaternion(knee.direction_to(_world(side+"Foot").origin),knee.direction_to(goal)))
	var center:=xf*Seat.wheel_local(car)+up*maxf(0,lift-0.08)*0.8
	for s in [-1.0,1.0]:
		var angle:float=(0.48 if s>0 else PI-0.48)-seat._steer*1.6
		var point:=center+(right*cos(angle)+(up*0.92-forward*0.39)*sin(angle))*0.17
		var palm:=Basis.looking_at((forward-right*s*0.28).normalized(),up,true)
		_reach("R_" if s>0 else "L_",point,-up+right*s*0.52,palm,seat.wheel*w)

func _rifle()->Transform3D:
	var shoulder:=_world("R_Upperarm").origin
	var inward:=shoulder.direction_to(_world("L_Upperarm").origin)
	var f:=hero.model.global_basis.z.normalized()
	var up:=Vector3.UP
	var pocket:=shoulder+inward*0.052+up*0.018+f*0.045
	var aim:=(arms.aim_from+arms.aim_dir*40.0-pocket).normalized()
	var low:=(f-inward*0.22-up*0.53).normalized()
	var dir:=low.slerp(aim,arms._blend).normalized()
	var basis:=Basis.looking_at(dir,up,true)
	var kick:=clampf(shot/0.24,0,1)
	basis=basis.rotated(basis.x,-0.026*kick)
	var at:=pocket-basis*(Arsenal.RIFLE_BUTT-Arsenal.GRIP[2])-dir*kick*0.017
	var support:=at+basis*(Arsenal.RIFLE_SUPPORT-Arsenal.GRIP[2]+Vector3(0,0.019,-0.044))
	var across:=(basis.x*0.74+basis.y*0.48+basis.z*0.46).normalized()
	_reach("R_",at,-up-inward*0.65-f*0.12,basis,1)
	_reach("L_",support,-up+inward*0.45,Basis.looking_at(across,dir,true),1)
	return Transform3D(basis,at)
