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
var locomotion_links := []
var visible_feet: FootLock
var legacy_locomotion := OS.get_environment("QS_LOCOMOTION_LEGACY") == "1"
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
	dst=null
	src=null
	ap=null
	extra=null
	current=""
	links.clear()
	locomotion_links.clear()
	visible_feet=null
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
		dst=null
		return
	ap=players[0]
	ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for n in ["Walk","WalkIn","WalkOut","Idle","ArmedRun","RunIn","RunOut","Shoot","Side","Dual","Blast","Cover"]:
		if not ap.has_animation(n):
			body.free()
			dst=null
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
	visible_feet=FootLock.new(dst, true)
	grip=[_grip("R"),_grip("L")]
	_pose("Idle",0.0,0.0)

func _pair(a:String,b:String,arm:int=0) -> void:
	var i:=src.find_bone(a)
	var j:=dst.find_bone("CC_Base_"+b)
	if i<0 or j<0: return
	var r:Basis=(hero.model.global_transform.affine_inverse()*src.global_transform*src.get_bone_global_rest(i)).basis.orthonormalized()
	var rest_r:=r
	if arm:
		r=Basis(Quaternion(r.x,Vector3.RIGHT*arm))*r
	elif a in ["Hips","Spine","Spine1","Spine2","Neck","Head"]:
		r=Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)
	var d:=dst.get_bone_global_rest(j).basis.orthonormalized()
	links.append([i,j,r.inverse()*d])
	# The old fixed torso basis adds the source rig's own bent bind pose to the
	# ActorCore torso. Neutralize that pose only for locomotion; keep the limb
	# reference (A-to-T correction) and all special action mappings unchanged.
	var canonical:=rest_r if a in ["Hips","Spine","Spine1","Spine2","Neck","Head"] else r
	locomotion_links.append([i,j,canonical.inverse()*d])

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
	var target:=rel*src.get_bone_global_pose(src_hip).origin
	var hp:=dst.get_bone_parent(hip)
	if hp>=0:target=dst.get_bone_global_pose(hp).affine_inverse()*target
	dst.set_bone_pose_position(hip,target)
	# Keep the neutral torso reference while approaching, entering and
	# sitting. Switching to the old hard-coded torso bind frame made the
	# visible outfit appear to fold as soon as the invisible driver rig took over.
	for link in locomotion_links if seat.active() else links:
		var j:int=link[1]
		var parent:=dst.get_bone_global_pose(dst.get_bone_parent(j)).basis.orthonormalized()
		var world:=rel.basis*src.get_bone_global_pose(link[0]).basis
		var rot:Basis=parent.inverse()*world.orthonormalized()*link[2]
		dst.set_bone_pose_rotation(j,rot.orthonormalized().get_rotation_quaternion())

func _follow_locomotion(speed:float) -> void:
	dst.reset_bone_poses()
	var rel:=dst.global_transform.affine_inverse()*src.global_transform
	var target:=rel*src.get_bone_global_pose(src_hip).origin
	var parent:=dst.get_bone_parent(hip)
	if parent>=0:target=dst.get_bone_global_pose(parent).affine_inverse()*target
	dst.set_bone_pose_position(hip,target)
	for link in locomotion_links:
		var j:int=link[1]
		var p:=dst.get_bone_parent(j)
		var frame:=dst.get_bone_global_pose(p).basis.orthonormalized() if p>=0 else Basis.IDENTITY
		var world:Basis=(rel.basis*src.get_bone_global_pose(link[0]).basis).orthonormalized()
		var rotation:Basis=frame.inverse()*world*link[2]
		dst.set_bone_pose_rotation(j,rotation.orthonormalized().get_rotation_quaternion())
	if hero.loco and hero.is_on_floor() and hero.loco.jump==0 and hero.loco.air_w<0.05 and hero.loco.land_w<0.18:
		if seat.exterior_reach<0.01:_upright_gait(speed)
		if not seat.active():_relax_walk(speed)
		_gait_stance(speed)
	# Hands are not part of the torso/limb retarget; a completely flat bind
	# pose looks stiff in a run. Keep the fingers gently relaxed and a little
	# more curled as the arms pump, without changing hand/wrist motion.
	var running:=smoothstep(1.3,4.0,speed)
	for side in ["L_","R_"]:
		for finger in ["Index","Mid","Ring","Pinky"]:
			for k in range(1,4):
				var i:=dst.find_bone("CC_Base_"+side+finger+str(k))
				if i<0:continue
				var curl:=lerpf(0.25,0.66,running) * (0.7 if k==3 else 1.0)
				var sign_:=1.0 if side=="R_" else -1.0
				var rest:=dst.get_bone_rest(i).basis.get_rotation_quaternion()
				dst.set_bone_pose_rotation(i,(rest*Quaternion(Vector3.BACK,curl*sign_)).normalized())

# Limit the excessive forward bend left by the source rig's upper back and
# neck, not the lower-body capture. The forward lean still rises with speed,
# with no rigid standing pose imposed on running or sprinting.
func _upright_gait(speed:float) -> void:
	var fwd:=Vector3(sin(hero.yaw),0,cos(hero.yaw))
	var lateral:=Vector3(cos(hero.yaw),0,-sin(hero.yaw))
	var run:=smoothstep(1.45,3.8,speed)
	var sprint:=smoothstep(3.8,5.8,speed)
	var waist:=_joint("Waist")
	var spine:=_joint("Spine02")
	var neck:=_joint("NeckTwist01")
	var head:=_joint("Head")
	var hip_pos:=_world("Hip").origin
	var neck_pos:=_world("NeckTwist01").origin
	var torso:=neck_pos-hip_pos
	var limit:=deg_to_rad(4.0+5.0*run+5.0*sprint)
	var pitch:=atan2(torso.dot(fwd),torso.y)
	if pitch>limit:
		_turn_joint(waist,Quaternion(lateral,-minf(pitch-limit,0.22)*0.9))
	var upper:=_world("NeckTwist01").origin-_world("Spine02").origin
	var upper_limit:=deg_to_rad(4.0+5.0*run+5.0*sprint)
	var upper_pitch:=atan2(upper.dot(fwd),upper.y)
	if upper_pitch>upper_limit:
		_turn_joint(spine,Quaternion(lateral,-minf(upper_pitch-upper_limit,0.28)*0.95))
	var neck_axis:=_world("Head").origin-_world("NeckTwist01").origin
	var neck_pitch:=atan2(neck_axis.dot(fwd),neck_axis.y)
	var neck_limit:=deg_to_rad(15.0+2.0*run+2.0*sprint)
	if neck_pitch>neck_limit:
		_turn_joint(neck,Quaternion(lateral,-minf(neck_pitch-neck_limit,0.35)*0.95))
	# Keep the person's gaze approximately at the road rather than at the sky
	# after straightening their neck. Head yaw and side tilt are retained.
	var head_up:=_world("Head").basis.y.normalized()
	var head_pitch:=atan2(head_up.dot(fwd),head_up.y)
	var correction:=clampf(head_pitch,-0.12,0.15)-head_pitch
	if absf(correction)>0.002:
		_turn_joint(head,Quaternion(lateral,clampf(correction,-0.35,0.35)))

# The visible outfit has a narrower stance and more flexed arms than the
# capture skeleton. Retain the capture's step rhythm and shoulder rotation,
# but correct those proportions for an ordinary unarmed walk. Fade out before
# the run begins, so the approved run, sprint and jump are not affected.
func _relax_walk(speed:float) -> void:
	var w:=smoothstep(0.22,0.85,speed)*(1.0-smoothstep(1.48,2.45,speed))
	if w<0.001:return
	var fwd:=Vector3(sin(hero.yaw),0,cos(hero.yaw))
	var lateral:=Vector3(cos(hero.yaw),0,-sin(hero.yaw))
	for side in ["L_","R_"]:
		var sign_:=1.0 if side=="L_" else -1.0
		var upper:=_joint(side+"Upperarm")
		var lower:=_joint(side+"Forearm")
		var shoulder:=_world(side+"Upperarm").origin
		var elbow:=_world(side+"Forearm").origin
		var arm_dir:=shoulder.direction_to(elbow)
		# Preserve the captured swing phase, centred around a relaxed hanging arm.
		var swing:=clampf(atan2(arm_dir.dot(fwd),-arm_dir.y)*0.72-0.07,-0.42,0.38)
		var arm_target:Vector3=(-Vector3.UP*cos(swing)+fwd*sin(swing)+lateral*sign_*0.075).normalized()
		_turn_joint(upper,Quaternion.IDENTITY.slerp(Quaternion(arm_dir,arm_target),w))
		elbow=_world(side+"Forearm").origin
		var hand:=_world(side+"Hand").origin
		var fore_dir:=elbow.direction_to(hand)
		# A small, varying elbow flex follows the arm, rather than holding both
		# forearms up like a jogger. The original wrist and finger pose is retained.
		var flex:=0.15+0.13*smoothstep(-0.35,0.32,swing)
		var fore_target:Vector3=(-Vector3.UP*cos(swing+flex)+fwd*sin(swing+flex)+lateral*sign_*0.035).normalized()
		_turn_joint(lower,Quaternion.IDENTITY.slerp(Quaternion(fore_dir,fore_target),w))

## The visible outfit has its own pelvis and shoe proportions. Keep two
## separate tracks through walk, jog, and sprint, not just the slow walk.
## Pin targets are constrained as well, otherwise the planted foot can pull
## the visible knee across the other leg after the retarget.
func _gait_stance(speed:float, after_lock:=false) -> void:
	if not visible_feet or (speed<0.18 and absf(hero._yaw_rate)<0.8):return
	var fwd:=Vector3(sin(hero.yaw),0,cos(hero.yaw))
	var lateral:=Vector3(cos(hero.yaw),0,-sin(hero.yaw))
	var travel:=Vector3(hero.velocity.x,0,hero.velocity.z)
	# Allow the feet to draw closer during a sharp pivot/side-step but keep a
	# minimum lateral clearance. A strong wide stance during turns would drag
	# the planted foot around the pelvis, so use a narrower soft guard there.
	var align:=absf(travel.normalized().dot(fwd)) if travel.length()>0.1 else 1.0
	var straight:=smoothstep(0.48,0.87,align)*(1.0-smoothstep(2.0,3.6,absf(hero._yaw_rate)))
	var half_track:=lerpf(0.087,0.068,smoothstep(1.45,4.0,speed))
	half_track=lerpf(0.027,half_track,straight)
	if absf(hero._yaw_rate)>3.3 and speed<0.75:
		# A planted ankle from the old heading must not be dragged through
		# the other leg as the torso pivots almost in place.
		visible_feet.reset()
		visible_feet.separate_tracks(_world("Hip").origin,lateral,half_track,1.0,after_lock)
	else:
		visible_feet.separate_tracks(_world("Hip").origin,lateral,half_track,lerpf(0.84,1.0,straight),after_lock)

func _choose(speed:float) -> String:
	# Use a single speed-blended, phase-continuous set of real Rocketbox mocap
	# for ordinary movement, including takeoff and landing. Previously a walk
	# clip from a second rig restarted whenever it crossed the speed threshold.
	# Auto-walking to the door is still ordinary locomotion, including the
	# backward/sideways steps while holding the door handle. Don't switch to
	# the old bent-pose action retarget just because the gun has been stowed.
	var on_foot:=not hero.hold and (not seat.active() or seat.place<0.01)
	var locomoting:=hero.auto or arms.kind==0 or arms.stowed
	if not legacy_locomotion and hero.loco and locomoting and on_foot and fists.w<=0.01 and not Input.is_physical_key_pressed(KEY_Y):
		return "Locomotion"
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
		phase=0.16 if dt>0 else 0.0
		ap.stop()
		current=n
		elapsed=0
		if n!="" and n!="Locomotion":
			duration=ap.get_animation(n).length
			if n.ends_with("In"):elapsed=maxf(0,duration-0.47)
			if n.ends_with("Out"):elapsed=maxf(0,duration-0.9)
			ap.play(n)
	if n=="Locomotion":
		_follow_locomotion(speed)
	elif n=="":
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
	if visible_feet:
		if n=="Locomotion" and hero.loco and hero.is_on_floor() and hero.loco.jump==0 and hero.loco.air_w<0.05 and hero.loco.land_w<0.1:
			visible_feet.weight=1.0
			visible_feet.tick(dt,hero.global_position.y,speed)
			_gait_stance(speed,true)
		else:
			visible_feet.reset()
	if n=="Locomotion" and hero.is_on_floor():
		_keep_soles_above_ground()
		if hero.loco and hero.loco.jump==0 and hero.loco.air_w<0.05 and hero.loco.land_w<0.1:
			_gait_stance(speed,true)
	if seat.active():_driver()
	_weapons(n)

# Crouching and landing use the source hip motion, but the visible rig has
# slightly different shin/foot proportions. Solve the ankle upward if its
# shoe would enter the road, rather than stretching the skeleton or lifting
# the whole crouch. Airborne poses are not constrained.
func _keep_soles_above_ground() -> void:
	if not visible_feet:return
	var floor_y:=hero.global_position.y+0.025
	var normal:=hero.get_floor_normal()
	var xf:=dst.global_transform
	for leg in visible_feet.legs:
		var ankle:=xf*dst.get_bone_global_pose(leg.foot).origin
		var toe:=xf*dst.get_bone_global_pose(leg.toe).origin
		var offset:=toe-hero.global_position
		var toe_floor:=floor_y-(normal.x*offset.x+normal.z*offset.z)/maxf(normal.y,0.64)
		var lift:=clampf(toe_floor-toe.y,0.0,0.25)
		if lift>0.001:
			visible_feet._reach(leg,xf.affine_inverse()*(ankle+Vector3.UP*lift))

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

## The high-detail outfit uses its own thigh/shin lengths. Solve ankles
## on that visible rig, while keeping the already-retargeted foot orientation.
func _driver_leg(side:String,goal:Vector3,pole:Vector3,w:float)->void:
	var ia:=_joint(side+"Thigh")
	var ib:=_joint(side+"Calf")
	var a:=_world(side+"Thigh").origin
	var b:=_world(side+"Calf").origin
	var c:=_world(side+"Foot").origin
	var l:=a.distance_to(b)
	var r:=b.distance_to(c)
	var d:=a.direction_to(goal)
	if d.length_squared()<0.0001:return
	var length:=clampf(a.distance_to(goal),absf(l-r)+0.002,l+r-0.002)
	var along:=(l*l-r*r+length*length)/(2.0*length)
	var bend:=pole.slide(d)
	if bend.length_squared()<0.0001:bend=(b-a).slide(d)
	if bend.length_squared()<0.0001:bend=Vector3.UP.slide(d)
	var knee:=a+d*along+bend.normalized()*sqrt(maxf(0.0,l*l-along*along))
	var foot_basis:=_world(side+"Foot").basis.orthonormalized()
	_turn_joint(ia,Quaternion.IDENTITY.slerp(Quaternion(a.direction_to(b),a.direction_to(knee)),w))
	b=_world(side+"Calf").origin
	c=_world(side+"Foot").origin
	_turn_joint(ib,Quaternion.IDENTITY.slerp(Quaternion(b.direction_to(c),b.direction_to(a+d*length)),w))
	var local:=_world(side+"Calf").basis.orthonormalized().inverse()*foot_basis
	dst.set_bone_pose_rotation(_joint(side+"Foot"),local.get_rotation_quaternion())


## Put the visible palm on the real handle rather than trusting that the
## driver rig and the detailed outfit have identical shoulder/arm lengths.
func _driver_hand(side:String,target:Vector3,pole:Vector3,w:float)->void:
	if w<0.001:return
	var slot:Transform3D=grip[0 if side=="R_" else 1]
	var palm:=_world(side+"Hand").basis.orthonormalized()*slot.basis
	_reach(side,target,pole,palm,w)


func _driver()->void:
	var car:=seat.car
	var xf:=car.get_global_transform_interpolated()
	var up:=xf.basis.y.normalized()
	var forward:=xf.basis.z.normalized()
	var right:=-xf.basis.x.normalized()
	var w:=seat.place*(1.0-clampf(seat.duck*1.3,0,1))
	if w>0.001:
		# Seat hip position is a measured point in each model. Never raise it
		# simply to fill the gap under the roof (the old outfit appeared to
		# hover above its cushion). Fit the torso using backrest/recline instead.
		var hip_pos:=_world("Hip").origin
		var axis:=hip_pos.direction_to(_world("Head").origin)
		var target:=(up-forward*(0.19+seat._recline*0.82)).normalized()
		var body_fit:=w*(1.0-0.72*maxf(seat.hand_l_w,seat.hand_r_w))
		var correction:=Quaternion.IDENTITY.slerp(Quaternion(axis,target),body_fit*0.84)
		_turn_joint(_joint("Waist"),correction)
		_turn_joint(_joint("Head"),correction.inverse())
		var roof:=minf(car.roof-0.01,Seat.ceiling(car))
		var over:=(xf.affine_inverse()*(_world("Head").origin+up*0.16)).y-roof
		if over>0.0:
			_turn_joint(_joint("Waist"),Quaternion(right,clampf(over*2.7,0.0,0.38)*w))
			_turn_joint(_joint("NeckTwist01"),Quaternion(right,clampf(over*1.7,0.0,0.22)*w))
	# During the step, lock the visible ankles to the same real-world targets
	# that the production entry poses use. For a fully seated person use the
	# footwell of the actual car, not an arbitrary position inferred from the
	# old rig's proportions.
	if hero.hold:
		for i in 2:
			var name:="Left" if i==0 else "Right"
			var side:="L_" if i==0 else "R_"
			var k:float=seat.leg_in[i]
			var source_ankle:=src.global_transform*src.get_bone_global_pose(src.find_bone(name+"Foot")).origin
			var goal:=source_ankle
			if seat.legs_out and seat.outside_targets.size()==2 and k<0.02:
				goal=source_ankle.lerp(seat.outside_targets[i],seat.outside_w)
			var lat:=Vector3(0.13 if i==0 else -0.13,0,0)+Vector3(0.06*car.side,0,0)
			goal=goal.lerp(xf*(Seat.pedal_local(car)+lat),smoothstep(0.72,1.0,k)*seat.place)
			var pole:=forward+up*0.6+right*(-0.16 if i==0 else 0.16)
			_driver_leg(side,goal,pole,maxf(seat.sit,maxf(k,seat.outside_w if seat.legs_out else 0.0)))
	# Hands stay on the actual steering wheel; accommodate the outfit using
	# the arm's own joint lengths rather than moving the wheel's center upward.
	if seat.wheel*w>0.001:
		var center:=xf*Seat.wheel_local(car)
		var excess:=0.0
		# A real driver can lean a little forward when the fixed wheel is
		# far away. Solve that reach with the torso, not a displaced pelvis,
		# scaled arms or a fictitious taller steering wheel.
		for s in [-1.0,1.0]:
			var side:="R_" if s>0.0 else "L_"
			var angle:float=(0.48 if s>0.0 else PI-0.48)-seat._steer*1.6
			var point:=center+(right*cos(angle)+(up*0.92-forward*0.39)*sin(angle))*0.17
			var sh:=_world(side+"Upperarm").origin
			var elbow:=_world(side+"Forearm").origin
			var wrist:=_world(side+"Hand").origin
			var arm_length:=sh.distance_to(elbow)+elbow.distance_to(wrist)
			excess=maxf(excess,sh.distance_to(point)-arm_length-0.025)
		var lean:=clampf(excess*2.25,0.0,0.43)*seat.wheel*w
		_turn_joint(_joint("Waist"),Quaternion(right,-lean))
		_turn_joint(_joint("Head"),Quaternion(right,lean*0.65))
		for s in [-1.0,1.0]:
			var angle:float=(0.48 if s>0 else PI-0.48)-seat._steer*1.6
			var point:=center+(right*cos(angle)+(up*0.92-forward*0.39)*sin(angle))*0.17
			var palm:=Basis.looking_at((forward-right*s*0.28).normalized(),up,true)
			_reach("R_" if s>0 else "L_",point,-up+right*s*0.52,palm,seat.wheel*w)
	if seat.hand_l_w>0.001:
		_driver_hand("L_",seat.hand_l,-up-right*0.35,seat.hand_l_w)
	if seat.hand_r_w>0.001:
		_driver_hand("R_",seat.hand_r,-up+right*0.35,seat.hand_r_w)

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
