extends RefCounted
## Small additive rotations in character space, applied after the base clip
## has written the skeleton. No limb lengths or root positions are changed.
var rig:Skeleton3D
var spine:int
var chest:int
var neck:int
var head:int
var clock:float
var breath:float
var attention:=0.0
var torso:=0.0
var phase:float

func _init(s:Skeleton3D) -> void:
	rig=s
	spine=s.find_bone("Spine1")
	chest=s.find_bone("Spine2")
	neck=s.find_bone("Neck")
	head=s.find_bone("Head")
	phase=fmod(float(s.get_instance_id()%977)*0.217,TAU)
	clock=phase*3.0
	breath=phase

func bend(b:int,axis:Vector3,angle:float) -> void:
	if b<0 or absf(angle)<0.0001:return
	var parent:=rig.get_bone_parent(b)
	if parent<0:return
	var basis:=rig.get_bone_global_pose(parent).basis.orthonormalized()
	var local:Vector3=basis.inverse()*axis
	rig.set_bone_pose_rotation(b,(Quaternion(local.normalized(),angle)*rig.get_bone_pose_rotation(b)).normalized())

func tick(dt:float,speed:float,yaw:float,lead:float,weight:float=1.0) -> void:
	if weight<=0.001:
		attention=0.0
		torso=0.0
		return
	clock+=dt
	breath+=dt*(1.51+0.07*sin(clock*0.51)+0.34*minf(speed,4.3))
	var idle:=1.0-smoothstep(0.05,1.15,speed)
	var inhale:=sin(breath)*0.85+0.15*sin(breath*2.0)
	var eye:=idle*0.14*smoothstep(0.24,0.8,sin(clock*1.15))*sin(clock*0.55+phase)
	attention=lerpf(attention,clampf(lead,-0.81,0.81)+eye,1.0-exp(-14.0*dt))
	torso=lerpf(torso,attention*0.36,1.0-exp(-7.2*dt))
	var inv:=rig.global_basis.orthonormalized().inverse()
	var up:=inv*Vector3.UP
	var lateral:=inv*Vector3(cos(yaw),0,-sin(yaw))
	var forward:=inv*Vector3(sin(yaw),0,cos(yaw))
	var rise:=weight*(0.008+0.009*idle)*inhale
	bend(spine,lateral,rise*0.6)
	bend(chest,lateral,rise*0.4)
	bend(spine,forward,weight*idle*0.022*sin(0.91*clock+phase))
	bend(chest,up,torso*weight)
	bend(neck,up,(attention-torso)*0.38*weight)
	bend(head,up,(attention-torso)*0.62*weight)
	bend(head,lateral,weight*idle*0.016*sin(1.28*clock)-rise*0.8)
