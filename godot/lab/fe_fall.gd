extends RefCounted
## A car with computed crash cases (lab/fe_case.gd) in free fall and coming down in any attitude: off the broken
## bridge, out of the loop, from a jump, a magnet or the tornado. It moves as a rigid body that gives way at the face
## meeting the ground: nose, tail, roof, wheels or doors resist with the force their finite-element run took, and
## that work becomes crush depth. Depths are metres of the drawn car, loads are per kilogram of car.
## The points that meet the ground lie on the computed surface and move with it, so what is drawn rests on the road.
const FeCase:=preload("res://lab/fe_case.gd")
const GYRATION:=Vector3(0.28,1.75,1.65)  # squared radii about the roll, yaw and pitch axes, m2
const CENTRE:=Vector3(-0.05,0.50,0.0)    # of mass, over the road under the car
const SCRAPE:=0.45                       # metal on asphalt
const GRIP:=0.85                         # tyres across their heading
const ROLL:=0.014                        # and along it, of the weight on them
const DENT:=700.0                        # m/s2 at a spot that no computed case pushes in
const COVER:=12.0                        # and where that is only the plastic of a bumper
const FOLLOW:=0.15                       # least movement per metre of crush of a point that belongs to a face
const FACING:=0.45                       # and least cosine between the face and the way to the ground
const SINK:=10000.0                      # 1/s2, extra hold per metre a point is under the road beyond 2 cm
const ARMS:=50000.0                      # N across a wheel at the road that tears it off: the two lower arms of the
                                         # finite-element model (50 kN each) carry twice the load on the tyre
const GIVE:=0.03                         # s over which tyre and arms spread a blow
const FACES:=["front","tail","press","drop","flank_l","flank_r"]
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
var torn:=[]                             # wheels (FL, FR, RL, RR) whose arms have given way, in order
var _pull:=PackedFloat32Array([0,0,0,0]) # sideways push on each wheel over the last moments, m/s
var _mass:=1500.0
var bowl:=Vector3.ZERO                   # x and y of the axis and radius of the loop it falls inside of; 0: a flat road
var _scale:=PackedFloat32Array([1,1,1,1,1,1])
var _cases:=[{},{},{},{},{},{}]
var _fe:={}
var _size:=Vector3.ONE
var _node:=PackedInt32Array()            # of the computed surface under each contact point
var _wheel:=PackedInt32Array()           # the wheel a point is on, -1: the body
var _tread:=PackedByteArray()            # 1: the wheel rolls on this one
var _cover:=PackedByteArray()            # 1: on a bumper cover
var _rest:=PackedVector3Array()          # the points on the undamaged car, in its axes
var _now:=PackedVector3Array()           # and where the crush has taken them
var _shift:=[]                           # that movement, per face
var _end:=[]                             # and the movement at the deepest computed crush
var _rate:=[]                            # metres each point goes per further metre of crush on the way there, per face
var _shaped:=PackedFloat32Array([-1,-1,-1,-1,-1,-1])   # the crush both are for
var _give:=1.0
var _firm:=PackedFloat32Array([1,1,1,1,1,1])    # share of a case's force that stands for this speed
var _budget:=PackedFloat32Array([3,3,3,3,3,3])  # J/kg the ground has done on a face and its metal has not yet taken

func build(fe:Dictionary,scale:Vector3,at:Transform3D,velocity:Vector3,spin:Vector3,already:PackedFloat32Array,mass:float)->void:
	_mass=mass
	_fe=fe
	_size=scale
	crush=already.duplicate()
	var origin:=Vector3(fe.origin[0],fe.origin[1],fe.origin[2])
	for p in fe.touch:
		_node.append(int(p.n))
		_wheel.append(int(p.w))
		_tread.append(int(p.tread))
		_cover.append(int(p.cover))
		_rest.append((Vector3(p.x[0],p.x[1],p.x[2])-origin)*scale)
	_now=_rest.duplicate()
	for i in FACES.size():
		_scale[i]=[scale.x,scale.x,scale.y,scale.y,scale.z,scale.z][i]
		_shift.append(PackedVector3Array())
		_rate.append(PackedVector3Array())
		_end.append(PackedVector3Array())
		_use(i,FACES[i])
	_shape()
	turn=at.basis.get_rotation_quaternion()
	centre=at*_seat()
	v=velocity
	w=spin

func _use(face:int,name:String)->void:
	if not _fe.cases.has(name):return
	var c:Dictionary=_fe.cases[name]
	_cases[face]=c
	limit[face]=FeCase.maximum(c)*_scale[face]
	_end[face]=FeCase.moved_all(_fe,c,_node,FeCase.maximum(c),_size)
	_shaped[face]=-1.0

## Take the contact points to where the computed surface is at the present crush.
func _shape()->void:
	var changed:=false
	for f in FACES.size():
		if _cases[f].is_empty() or absf(crush[f]-_shaped[f])<0.003:continue
		changed=true
		_shaped[f]=crush[f]
		_shift[f]=FeCase.moved_all(_fe,_cases[f],_node,crush[f]/_scale[f],_size)
		var b:PackedVector3Array=_end[f].duplicate()
		var left:=maxf(0.05,limit[f]-crush[f])
		for i in b.size():b[i]=(b[i]-_shift[f][i])/left
		_rate[f]=b
	if not changed:return
	_now=_rest.duplicate()
	for f in FACES.size():
		if crush[f]<=0.0 or _shift[f].is_empty():continue
		var s:PackedVector3Array=_shift[f]
		for i in s.size():_now[i]+=s[i]

## Centre of mass in the car as it is now: a landing on the wheels brings the body down to them.
func _seat()->Vector3:
	return CENTRE-Vector3(0.0,crush[WHEELS],0.0)

func pose()->Transform3D:
	var b:=Basis(turn)
	return Transform3D(b,centre-b*_seat())

## The computed falls on the wheels, brought to the speed of this one.
func _land(fast:float)->void:
	var reach:=FeCase.fall_depth(_fe,fast)
	_firm[WHEELS]=0.5*fast*fast/maxf(0.01,FeCase.energy(_cases[WHEELS],reach))
	limit[WHEELS]=minf(reach,FeCase.maximum(_cases[WHEELS]))*_scale[WHEELS]

func _work(face:int,depth:float)->float:
	return _firm[face]*FeCase.energy(_cases[face],depth/_scale[face])

## The face whose further crush takes a point away from the ground (direction q, car axes), or -1; _give: how far per
## metre. A landing on the wheels brings the whole body down to them, so there it is the tyres that come closer.
func _face(i:int,q:Vector3)->int:
	var best:=-1
	_give=FOLLOW
	for f in FACES.size():
		if _rate[f].is_empty() or [q.x,-q.x,q.y,-q.y,-q.z,q.z][f]<FACING:continue
		if f==WHEELS and _wheel[i]<0:continue
		var go:float=-(_rate[f][i].dot(q))-(q.y if f==WHEELS else 0.0)
		if go>_give:
			best=f
			_give=go
	return best

func _resist(face:int)->float:
	return maxf(20.0,_firm[face]*FeCase.resistance(_cases[face],crush[face]/_scale[face])/_scale[face])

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
	for i in 4:_pull[i]*=exp(-h/GIVE)
	_shape()
	for index in _now.size():
		var wheel:=_wheel[index]
		if wheel>=0 and torn.has(wheel):continue
		var rolls:=_tread[index]==1
		var seat:=_seat()
		var r:=b*(_now[index]-seat)
		var deep:=surface-centre.y-r.y
		if bowl.z>0.0:
			up=Vector3(bowl.x-centre.x-r.x,bowl.y-centre.y-r.y,0.0)
			deep=up.length()-bowl.z
			up=up.normalized()
			q=-(back*up)
		if deep<-0.004:continue
		var face:=_face(index,q)
		if face<0 and wheel<0 and q.y<-0.3:
			# the computed landing itself brings sills and covers down to the road
			deep-=0.03
			if deep<-0.004:continue
		if face>=0:
			shared[face]+=1
			if deep>0.004 and crush[face]<limit[face]:
				# the metal here gives way until the point is clear, as far as the work done on it goes
				var before:=crush[face]
				if face==WHEELS and before<=0.0:_land(maxf(3.0,-(v+w.cross(r)).dot(up)))
				var held:=_work(face,before)
				var goal:=minf(limit[face],before+(deep-0.003)/_give)
				if _work(face,goal)-held>_budget[face]:goal=clampf(FeCase.depth_for(_cases[face],(held+maxf(0.0,_budget[face]))/_firm[face])*_scale[face],before,goal)
				crush[face]=goal
				_now[index]+=_rate[face][index]*(goal-before)
				_budget[face]-=_work(face,goal)-held
				taken+=_work(face,goal)-held
				r=b*(_now[index]-_seat())
				deep=surface-centre.y-r.y if bowl.z<=0.0 else Vector2(bowl.x-centre.x-r.x,bowl.y-centre.y-r.y).length()-bowl.z
		if rolls:on_wheels+=1
		hits.append([r,deep,face,rolls,up,_give if face>=0 else 1.0,wheel if rolls else -1,_cover[index]==1])
	if not hits.is_empty():_meet(hits,shared,h,b)
	centre+=v*h
	var rate:=w.length()
	if rate>1e-5:turn=(Quaternion(w/rate,rate*h)*turn).normalized()
	quiet=quiet+h if touched and v.length()<0.15 and rate<0.15 else 0.0

## Impulses that stop the touching points, none larger than the metal behind it can pass on.
func _meet(hits:Array,shared:PackedInt32Array,h:float,b:Basis)->void:
	var closing:=0.0
	for c in hits:closing=maxf(closing,-v.dot(c[4]))
	if not touched and closing>2.5:
		touched=true
		speed=closing
		_use(WHEELS,FeCase.fall(_fe,speed))
		for f in FACES.size():
			if f!=WHEELS:_budget[f]+=0.075*speed*speed     # folds may run this far ahead of the work
	var free:=b*Basis.from_scale(Vector3.ONE/GYRATION)*b.transposed()
	var most:=PackedFloat32Array()
	var push:=PackedFloat32Array()
	var drag:=PackedVector3Array()
	var met:=PackedFloat32Array()
	for c in hits:
		met.append((v+w.cross(c[0])).dot(c[4]))
		var cap:=(COVER if c[7] else DENT)*h
		var face:int=c[2]
		if face>=0:
			cap=1e6 if crush[face]>=limit[face]-0.001 else _resist(face)/float(c[5])*h*(1.0/shared[face] if shared[face]>1 else 0.6)
		if not c[7]:cap+=maxf(0.0,float(c[1])-0.02)*SINK*h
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
		if int(hits[i][2])>=0:_budget[hits[i][2]]+=maxf(0.0,-0.5*push[i]*(met[i]+(v+w.cross(hits[i][0])).dot(hits[i][4])))
		var wheel:int=hits[i][6]
		if wheel>=0:
			_pull[wheel]+=absf((hits[i][4]*push[i]+drag[i]).dot(b.z))
			if _pull[wheel]*_mass/GIVE>ARMS:torn.append(wheel)
		if hits[i][3] and crush[WHEELS]<0.07:rolling+=push[i]*ROLL
	v-=(b.x*v.dot(b.x)).limit_length(rolling)

## A steady push (water) folds a face until its metal holds.
func lean_on(face:int,push:float,dt:float)->void:
	if _cases[face].is_empty() or crush[face]>=limit[face] or _resist(face)>=push:return
	var before:=crush[face]
	crush[face]=minf(limit[face],before+6.0*dt)
	taken+=FeCase.energy(_cases[face],crush[face]/_scale[face])-FeCase.energy(_cases[face],before/_scale[face])

## A blow from the side it moves to (`way`): the face that meets it takes the energy, J/kg.
func against(way:Vector3,energy:float)->void:
	var q:=Basis(turn).transposed()*way
	var toward:=[q.x,-q.x,q.y,-q.y,-q.z,q.z]
	var face:=0
	for f in FACES.size():
		if toward[f]>toward[face]:face=f
	if _cases[face].is_empty():return
	var held:=_work(face,crush[face])
	crush[face]=clampf(FeCase.depth_for(_cases[face],(held+energy)/_firm[face])*_scale[face],crush[face],maxf(limit[face],crush[face]))
	taken+=_work(face,crush[face])-held

## Back on its wheels with nothing bent: it can be driven on.
func drivable()->bool:
	var worst:=0.0
	for d in crush:worst=maxf(worst,d)
	var up:=Basis(turn).y
	var spin:=w if bowl.z<=0.0 else w-Vector3(0.0,0.0,v.x/bowl.z)
	return worst<0.09 and on_wheels==4 and up.y>(0.985 if bowl.z<=0.0 else 0.9985) and absf(v.dot(up))<0.4 and spin.length()<0.5
