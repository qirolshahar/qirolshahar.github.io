extends RefCounted
## The eye of the driven range. It follows the car, and turns, rises and comes closer wherever the hand wants, before
## the crash and for as long as one likes after it. It stays between the walls of the road and above the ground.
const VIEWS:=["Orqadan","Tomdan","Yon tomondan","Yuqoridan","Kino","Erkin"]
enum {CHASE,ROOF,SIDE,TOP,FILM,FREE}
var cam:Camera3D
var yard:Node3D
var mate:Node3D            # the car beside it, when two are compared: both stay in the picture
var view:=CHASE
var yaw:=0.0               # which way it looks, round the upright
var pitch:=0.17
var zoom:=1.0
var look:=Vector3.ZERO
var pan:=Vector3.ZERO      # how far the hand moved the point it looks at
var heading:=0.0
var idle:=99.0             # s since the hand let go
var held:=false            # turned by hand while following the car
var fresh:=true
var jolt:=0.0
var portrait:=false
var clock:=0.0
var steady:=Basis.IDENTITY
var riding:=0.0            # 0..1: how far the eye rides with a car in the loop

func reset(with:Node3D)->void:
	yard=with
	cam=yard.cam
	mate=yard.cars[1] if yard.pair and yard.cars.size()>1 else null
	fresh=true
	held=false
	riding=0.0
	pan=Vector3.ZERO
	jolt=0.0
	idle=99.0
	if view==FREE:view=CHASE

func next()->void:
	view=(view+1)%VIEWS.size()
	held=false
	pan=Vector3.ZERO
	zoom=1.0
	pitch=[0.17,0.1,0.10,1.30,0.1,pitch][view]
	yaw={SIDE:heading+PI*0.5,TOP:heading}.get(view,heading if view!=FREE else yaw)

func drag(by:Vector2)->void:
	if view in [ROOF,FILM]:_from_here()
	if view!=CHASE:view=FREE
	held=true
	idle=0.0
	yaw-=by.x*0.0058
	pitch=clampf(pitch+by.y*0.0048,-0.35,1.52)

func slide(by:Vector2)->void:
	if view in [ROOF,FILM]:_from_here()
	if view!=CHASE:view=FREE
	held=true
	idle=0.0
	var k:=cam.global_position.distance_to(look+pan)*0.0014
	pan+=(-cam.global_basis.x*by.x+cam.global_basis.y*by.y)*k
	pan=pan.limit_length(60.0)

func closer(k:float)->void:
	zoom=clampf(zoom*k,0.28,5.0)

func _from_here()->void:
	var off:=cam.global_position-look
	yaw=atan2(off.z,-off.x)
	pitch=clampf(asin(clampf(off.y/maxf(off.length(),0.01),-1.0,1.0)),-0.35,1.5)
	view=FREE

## How far the compared car is from the driven one; nothing once they have been thrown far apart.
func _apart(from:Vector3)->float:
	if not is_instance_valid(mate) or mate.last.is_empty():return 0.0
	var gap:=Vector2(mate.last[36]-from.x,mate.last[38]-from.z).length()
	return gap if gap<26.0 else 0.0

## From how far both fit into the picture.
func _wide(apart:float)->float:
	if apart<=0.0:return 0.0
	var shape:=cam.get_viewport().get_visible_rect().size
	return (apart*0.5+1.5)/(tan(deg_to_rad(cam.fov*0.5))*shape.x/maxf(shape.y,1.0))

static func way(a:float)->Vector3:return Vector3(cos(a),0,-sin(a))

## t: s of real time since the last picture; moved: how far the car's own time went on between the two. The eye goes along
## by exactly that much: with the time of the clock the car shook to and fro in the picture wherever pictures come unevenly.
func follow(car:Node3D,t:float,gone:bool,moved:=-1.0)->void:
	var o:PackedFloat32Array=car.last
	if o.is_empty():return
	clock+=t
	idle+=t
	jolt=maxf(0.0,jolt-t*2.4)
	var length:float=car.net[5]
	var roof:float=car.net[6]
	var v:=Vector3(o[8],o[9],o[10])
	var speed:=v.length()
	var turn:Basis=car.pivot.transform.basis
	var target:=Vector3(o[36],o[37],o[38])+car.position+Vector3(0,roof*0.12,0)
	var apart:=_apart(target)
	if apart>0.0:target+=(Vector3(mate.last[36],target.y,mate.last[38])-target)*0.5
	if fresh:
		look=target
		heading=turn.get_euler().y
		yaw=heading
		steady=turn
	else:
		look+=v*(moved if moved>=0.0 else t)
		look=look.lerp(target,1.0-exp(-t*9.0))
		if look.distance_to(target)>14.0:look=target
	# behind the car: between where its nose points and where it really goes
	var nose:=Vector3(turn.x.x,0,turn.x.z)
	if not gone or speed>6.0:
		var want:=nose.normalized() if nose.length()>0.4 and turn.y.y>0.4 else Vector3.ZERO
		var flat:=Vector3(v.x,0,v.z)
		if flat.length()>4.0 and flat.dot(nose)>-1.0:want+=flat.normalized()*0.8
		if want.length()>0.3 and not (gone and flat.length()<4.0):heading=lerp_angle(heading,atan2(-want.z,want.x),1.0-exp(-t*3.6))
	if view==CHASE:
		if held and idle>1.6 and speed>5.0 and not gone:held=false
		if not held:
			yaw=lerp_angle(yaw,heading,1.0 if fresh else 1.0-exp(-t*(6.0 if idle>4.0 else 2.6)))
			pitch=lerpf(pitch,0.17 if yard.mode!=19 else 0.24,1.0-exp(-t*2.0))
			pan=pan.lerp(Vector3.ZERO,1.0-exp(-t*3.0))
	elif view==SIDE:yaw=heading+PI*0.5
	elif view==TOP:yaw=lerp_angle(yaw,heading,1.0-exp(-t*2.0))
	fresh=false
	var tall:=1.36 if portrait else 1.0
	cam.fov=55.0 if portrait else 46.0
	var far:=maxf((length*1.02+1.9)*tall,_wide(apart)+length*0.5)*zoom
	var at:=look+pan
	var pos:Vector3
	match view:
		ROOF:
			steady=steady.slerp(turn.orthonormalized(),1.0-exp(-t*14.0)).orthonormalized()
			pos=car.position+car.pivot.position+steady*Vector3(-length*0.16,roof+0.34,0)
			cam.fov=66.0
			var up:=steady.y
			cam.look_at_from_position(pos+_shake(),pos+steady*Vector3(1,-0.17,0),up)
			return
		FILM:
			var stand:float=yard.goal if yard.stands.is_empty() else yard.stand_at(look.x)
			if absf(stand-look.x)<(48.0 if yard.stands.is_empty() else 95.0) and yard.mode in [0,1,2,3,6,9,11,12,19]:
				var back:=5.2 if yard.mode!=19 else 11.5      # (out of the crushers' reach)
				pos=Vector3(stand-back,1.15+yard.floor_at(stand-back,0,look.y),-(yard.half-1.3))
				var gap:=maxf(3.0,pos.distance_to(look))
				cam.fov=clampf(rad_to_deg(2.0*atan(length*0.72*zoom*tall/gap)),7.0,62.0)
			else:
				var side:=1.0 if sin(clock*0.16)>=0.0 else -1.0
				pos=look+Vector3(-4.4+1.8*sin(clock*0.21),0.75,side*5.0)*zoom*tall
				if absf(pos.z)>yard.half-0.6:pos.z=signf(pos.z)*(yard.half-0.6)
			pos=_inside(look,pos)
			cam.look_at_from_position(pos+_shake(),look,Vector3.UP)
			return
		TOP:far*=1.75
		CHASE:
			if not held:cam.fov+=clampf(speed*0.11,0.0,9.0)
	# round the loop the eye rides behind the car the way the car stands, head down at the top
	riding=clampf(riding+(3.4 if view==CHASE and not held and yard.riding(target) else -2.0)*t,0.0,1.0)
	if view==CHASE and not held and riding>0.0:
		steady=steady.slerp(turn.orthonormalized(),1.0-exp(-t*9.0)).orthonormalized()
	else:steady=turn.orthonormalized()
	# a wall in the way is looked over
	var lift:=pitch
	for i in 40:
		pos=at-way(yaw)*far*cos(lift)+Vector3(0,far*sin(lift)+(roof*0.22 if view!=TOP else 0.0),0)
		if lift>1.42 or _inside(at,pos).distance_to(at)>far*0.72:break
		lift+=0.035
	pos=_inside(at,pos)
	if view==CHASE and not held and riding>0.0:
		var k:=smoothstep(0.0,1.0,riding)
		var behind:=look+steady*Vector3(-far*0.92,roof*1.15,0)
		cam.look_at_from_position(pos.lerp(behind,k)+_shake(),at+steady*Vector3(1.2,roof*0.3,0),Vector3.UP.slerp(steady.y,k) if steady.y.dot(Vector3.UP)>-0.98 else steady.y)
		return
	cam.look_at_from_position(pos+_shake(),at+Vector3(0,roof*0.10,0)+(way(yaw)*1.2 if view==CHASE and not held else Vector3.ZERO),Vector3.UP if pitch<1.45 else way(yaw))

func _shake()->Vector3:
	var a:=jolt*jolt*0.10
	return Vector3(sin(clock*91.0),sin(clock*77.0+1.0),sin(clock*83.0+2.0))*a

## The eye is pulled in when a wall of the road or the ground would be between it and the car.
func _inside(from:Vector3,to:Vector3)->Vector3:
	var d:=to-from
	var k:=1.0
	var room:float=yard.half-0.45
	var low:float=yard.floor_at(from.x,from.z,from.y)
	for edge in [[from.z,d.z,-room,room,2.9],[from.x,d.x,yard.back+0.5,yard.finish-0.5,3.6]]:
		for bound in [edge[2],edge[3]]:
			var over:bool=edge[0]+edge[1]>bound if bound==edge[3] else edge[0]+edge[1]<bound
			var out:bool=edge[0]>bound if bound==edge[3] else edge[0]<bound
			if not over or out or absf(edge[1])<1e-4:continue
			var s:float=(bound-edge[0])/edge[1]
			if from.y+d.y*s<low+edge[4]:k=minf(k,s)
	var pos:=from+d*maxf(k,0.12)
	pos.y=maxf(pos.y,yard.floor_at(pos.x,pos.z,maxf(pos.y,from.y))+0.24)
	return pos

## Before the start: slowly round the car.
func turntable(car:Node3D,t:float)->void:
	clock+=t
	idle+=t
	if car.last.is_empty():return
	var length:float=car.net[5]
	var roof:float=car.net[6]
	look=car.position+car.pivot.position+Vector3(0,roof*0.5,0)
	var apart:=_apart(look)
	if apart>0.0:look+=(Vector3(mate.last[36],look.y,mate.last[38])-look)*0.5
	if fresh:
		yaw=PI-0.72
		pitch=0.13
		fresh=false
	if idle>2.5:yaw+=t*0.10
	cam.fov=40.0 if not portrait else 52.0
	var far:=maxf(length*1.22+1.7,_wide(apart)+length*0.5)*zoom
	var pos:=_inside(look,look-way(yaw)*far*cos(pitch)+Vector3(0,far*sin(pitch),0))
	cam.look_at_from_position(pos,look,Vector3.UP)
