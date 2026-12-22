extends RefCounted
## A car with computed crash cases (lab/fe_case.gd) in free fall and coming down in any attitude: off the broken
## bridge, out of the loop, from a jump, a magnet or the tornado. It moves as a rigid body that gives way at the face
## meeting the ground: nose, tail, roof, wheels or doors resist with the force their finite-element run took, and
## that work becomes crush depth. Depths are metres of the drawn car, loads are per kilogram of car.
const FeCase:=preload("res://lab/fe_case.gd")
const GYRATION:=Vector3(0.28,1.75,1.65)  # squared radii about the roll, yaw and pitch axes, m2
const CENTRE:=Vector3(-0.05,0.50,0.0)    # of mass, over the road under the car
const SCRAPE:=0.45                       # metal on asphalt
const GRIP:=0.85                         # tyres across their heading
const ROLL:=0.014                        # and along it, of the weight on them
const DENT:=700.0                        # m/s2 at a spot no computed case covers
const FACES:=["front","tail","press","drop","side_l","side_r"]
enum {NOSE,TAIL,ROOF,WHEELS,LEFT,RIGHT}

var centre:=Vector3.ZERO
var turn:=Quaternion.IDENTITY
var v:=Vector3.ZERO
var w:=Vector3.ZERO
var crush:=PackedFloat32Array([0,0,0,0,0,0])
var limit:=PackedFloat32Array([0,0,0,0,0,0])
var touched:=false
var speed:=0.0                           # downwards, when it first met the ground
var load:=0.0                            # from the ground in the last step, m/s2
var taken:=0.0                           # J/kg turned into crushed metal
var on_wheels:=0                         # wheels on the ground in the last step
var quiet:=0.0
var bowl:=Vector3.ZERO                   # x and y of the axis and radius of the loop it falls inside of; 0: a flat road
var _half:=Vector3.ZERO                  # half length, height, half width
var _scale:=PackedFloat32Array([1,1,1,1,1,1])
var _cases:=[{},{},{},{},{},{}]
var _points:=PackedVector3Array()

func build(fe:Dictionary,scale:Vector3,size:Vector3,at:Transform3D,velocity:Vector3,spin:Vector3,already:PackedFloat32Array)->void:
	_half=Vector3(size.x*0.5,size.y,size.z*0.5)
	crush=already.duplicate()
	for i in FACES.size():
		_scale[i]=[scale.x,scale.x,scale.y,scale.y,scale.z,scale.z][i]
		if fe.cases.has(FACES[i]):
			_cases[i]=fe.cases[FACES[i]]
			limit[i]=FeCase.maximum(_cases[i])*_scale[i]
	var l:=_half.x
	var h:=_half.y
	var b:=_half.z
	for s in [-1.0,1.0]:
		_points.append_array(PackedVector3Array([
			Vector3(l,0.24,s*0.62),Vector3(l-0.03,0.64,s*0.56),Vector3(l-0.35,0.20,s*0.84),
			Vector3(-l,0.36,s*0.62),Vector3(-l+0.03,0.94,s*0.60),
			Vector3(0.28,h-0.02,s*0.48),Vector3(-0.72,h-0.03,s*0.48),Vector3(0.95,0.90,s*0.66),Vector3(-1.55,0.98,s*0.66),
			Vector3(1.30,0.0,s*0.76),Vector3(-1.36,0.0,s*0.78),Vector3(1.30,0.62,s*(b-0.03)),Vector3(-1.36,0.62,s*(b-0.03)),
			Vector3(0.55,0.60,s*b),Vector3(-0.60,0.60,s*b),Vector3(0.55,0.24,s*(b-0.02)),Vector3(-0.75,0.24,s*(b-0.02))]))
	turn=at.basis.get_rotation_quaternion()
	centre=at*_seat()
	v=velocity
	w=spin

## Centre of mass in the car as it is now: a landing on the wheels brings the body down to them.
func _seat()->Vector3:
	return CENTRE-Vector3(0.0,crush[WHEELS],0.0)

func pose()->Transform3D:
	var b:=Basis(turn)
	return Transform3D(b,centre-b*_seat())

## The face that gives way at a point when the ground lies in direction q (car axes), or -1.
func _face(p:Vector3,q:Vector3)->int:
	var best:=-1
	var most:=0.3
	if q.x>most and p.x>=_half.x-crush[NOSE]-0.06:
		best=NOSE
		most=q.x
	if -q.x>most and -p.x>=_half.x-crush[TAIL]-0.06:
		best=TAIL
		most=-q.x
	if q.y>most and p.y>=_half.y-crush[ROOF]-0.06:
		best=ROOF
		most=q.y
	if -q.y>most and p.y<=0.0:
		best=WHEELS
		most=-q.y
	if -q.z>most and -p.z>=_half.z-crush[LEFT]-0.045:
		best=LEFT
		most=-q.z
	if q.z>most and p.z>=_half.z-crush[RIGHT]-0.045:best=RIGHT
	return best if best>=0 and not _cases[best].is_empty() else -1

func _along(face:int,q:Vector3)->float:
	return maxf(0.3,absf(q.x if face<=TAIL else (q.y if face<=WHEELS else q.z)))

func _resist(face:int)->float:
	return maxf(20.0,FeCase.resistance(_cases[face],crush[face]/_scale[face])/_scale[face])

func step(dt:float,gravity:float,surface:float,drag:float)->void:
	load=0.0
	if quiet>0.25:return
	var n:=1
	if centre.y-surface<3.2-v.y*dt:n=clampi(ceili(maxf(v.length()*dt/0.012,w.length()*dt/0.012)),1,12)
	for i in n:_advance(dt/n,gravity,surface,drag)
	load/=n

func _advance(h:float,gravity:float,surface:float,drag:float)->void:
	v.y-=gravity*h
	v*=maxf(0.0,1.0-drag*v.length()*h)
	var b:=Basis(turn)
	var back:=b.transposed()
	var up:=Vector3.UP
	var q:=back*Vector3.DOWN
	var hits:=[]
	var shared:=PackedInt32Array([0,0,0,0,0,0])
	on_wheels=0
	for p in _points:
		var seat:=_seat()
		var r:=b*(_crushed(p)-seat)
		var deep:=surface-centre.y-r.y
		if bowl.z>0.0:
			up=Vector3(bowl.x-centre.x-r.x,bowl.y-centre.y-r.y,0.0)
			deep=up.length()-bowl.z
			up=up.normalized()
			q=-(back*up)
		if deep<-0.004:continue
		var face:=_face(p,q)
		if face>=0:
			shared[face]+=1
			if deep>0.004 and crush[face]<limit[face]:
				# the metal at this point has given way
				var before:=crush[face]
				crush[face]=minf(limit[face],before+(deep-0.003)/_along(face,q))
				taken+=FeCase.energy(_cases[face],crush[face]/_scale[face])-FeCase.energy(_cases[face],before/_scale[face])
				r=b*(_crushed(p)-_seat())
				deep=surface-centre.y-r.y if bowl.z<=0.0 else Vector2(bowl.x-centre.x-r.x,bowl.y-centre.y-r.y).length()-bowl.z
		if p.y<=0.0:on_wheels+=1
		hits.append([r,deep,face,p.y<=0.0,up,_along(face,q) if face>=0 else 1.0])
	if not hits.is_empty():_meet(hits,shared,h,b)
	centre+=v*h
	var rate:=w.length()
	if rate>1e-5:turn=(Quaternion(w/rate,rate*h)*turn).normalized()
	quiet=quiet+h if touched and v.length()<0.15 and rate<0.15 else 0.0

func _crushed(p:Vector3)->Vector3:
	return Vector3(clampf(p.x,-_half.x+crush[TAIL],_half.x-crush[NOSE]),minf(p.y,_half.y-crush[ROOF]),clampf(p.z,-_half.z+crush[LEFT],_half.z-crush[RIGHT]))

## Impulses that stop the touching points, none larger than the metal behind it can pass on.
func _meet(hits:Array,shared:PackedInt32Array,h:float,b:Basis)->void:
	var closing:=0.0
	for c in hits:closing=maxf(closing,-v.dot(c[4]))
	if not touched and closing>2.5:
		touched=true
		speed=closing
	var free:=b*Basis.from_scale(Vector3.ONE/GYRATION)*b.transposed()
	var most:=PackedFloat32Array()
	var push:=PackedFloat32Array()
	var drag:=PackedVector3Array()
	for c in hits:
		var cap:=DENT*h
		var face:int=c[2]
		if face>=0:
			cap=1e6 if crush[face]>=limit[face]-0.001 else _resist(face)/float(c[5])*h*(1.0/shared[face] if shared[face]>1 else 0.6)
		most.append(cap)
		push.append(0.0)
		drag.append(Vector3.ZERO)
	for turn_ in 12:
		for i in hits.size():
			var r:Vector3=hits[i][0]
			var n:Vector3=hits[i][4]
			var arm:=r.cross(n)
			var out:=clampf((float(hits[i][1])-0.006)*0.2/h,0.0,0.8)
			var give:=free*arm
			var j:=(out-(v+w.cross(r)).dot(n))/(1.0+arm.dot(give))
			var total:=clampf(push[i]+j,0.0,most[i])
			j=total-push[i]
			push[i]=total
			v+=n*j
			w+=give*j
			var slip:=v+w.cross(r)
			slip-=n*slip.dot(n)
			var mu:=SCRAPE
			if hits[i][3] and crush[WHEELS]<0.07:
				# a wheel that still turns
				mu=GRIP
				var heading:=(b.x-n*b.x.dot(n)).normalized()
				slip-=heading*slip.dot(heading)
			var pace:=slip.length()
			if pace<1e-5:continue
			var way:=slip/pace
			var side:=r.cross(way)
			var hold:=(drag[i]-slip/(1.0+side.dot(free*side))).limit_length(mu*total)
			var change:=hold-drag[i]
			drag[i]=hold
			v+=change
			w+=free*r.cross(change)
	var rolling:=0.0
	for i in hits.size():
		load+=push[i]/h
		if hits[i][3] and crush[WHEELS]<0.07:rolling+=push[i]*ROLL
	v-=(b.x*v.dot(b.x)).limit_length(rolling)

## A steady push (water) folds a face until its metal holds.
func lean_on(face:int,push:float,dt:float)->void:
	if _cases[face].is_empty() or crush[face]>=limit[face] or _resist(face)>=push:return
	var before:=crush[face]
	crush[face]=minf(limit[face],before+6.0*dt)
	taken+=FeCase.energy(_cases[face],crush[face]/_scale[face])-FeCase.energy(_cases[face],before/_scale[face])

## Back on its wheels with nothing bent: it can be driven on.
func drivable()->bool:
	var worst:=0.0
	for d in crush:worst=maxf(worst,d)
	var up:=Basis(turn).y
	var spin:=w if bowl.z<=0.0 else w-Vector3(0.0,0.0,v.x/bowl.z)
	return worst<0.09 and on_wheels==4 and up.y>(0.985 if bowl.z<=0.0 else 0.9985) and absf(v.dot(up))<0.4 and spin.length()<0.5
