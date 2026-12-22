extends RefCounted
## A bumper cover whose clips have failed: a rigid shell of point masses that hangs on the clips still holding
## and rests on the road, or falls when none is left. Impulses only; nothing is keyframed.
const MASS:=6.0
var points:PackedVector3Array=[]      # about the centre of mass
var home:PackedVector3Array=[]        # the same points on the car, where the panel sat when it came loose
var pins:=[]                          # [point about the centre of mass, point on the car]
var centre:=Vector3.ZERO
var turn:=Quaternion.IDENTITY
var v:=Vector3.ZERO
var w:=Vector3.ZERO
var inverse:=Basis.IDENTITY
var start:=Vector3.ZERO
var facing:=1.0                       # 1 front cover, -1 rear cover
var age:=0.0
const CLIP:=850.0                     # N, what one clip holds (as in tools/crash_fe/deck.py)

## `seats`: panel points on the car; car: its pose; held: the clips that still hold, on the car.
func build(seats:PackedVector3Array,held:Array,car:Transform3D,speed:Vector3,spin:Vector3)->void:
	home=seats
	var c:=Vector3.ZERO
	for p in seats:c+=p/seats.size()
	start=c
	centre=car*c
	turn=car.basis.orthonormalized().get_rotation_quaternion()
	v=speed+spin.cross(car.basis*c)
	w=spin
	var i:=Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
	for p in seats:
		var r:=p-c
		points.append(r)
		var m:=MASS/seats.size()
		i.x+=m*(Vector3.RIGHT*r.length_squared()-r*r.x)
		i.y+=m*(Vector3.UP*r.length_squared()-r*r.y)
		i.z+=m*(Vector3.BACK*r.length_squared()-r*r.z)
	inverse=i.inverse()
	hold(held)

func hold(held:Array)->void:
	pins.clear()
	for p in held:pins.append([p-start,p])

func _push(r:Vector3,j:Vector3,inv:Basis)->void:
	v+=j/MASS
	w+=inv*r.cross(j)

func step(time:float,car:Transform3D,speed:Vector3,spin:Vector3,ground:float,wall:float)->void:
	var steps:=maxi(1,ceili(time*480.0))
	var dt:=time/steps
	var back:=car.affine_inverse()
	for n in steps:
		v.y-=9.80665*dt
		v*=1.0-0.25*dt
		w*=1.0-(1.6 if not pins.is_empty() else 0.5)*dt
		var b:=Basis(turn)
		var inv:=b*inverse*b.transposed()
		age+=dt
		var pull:=PackedVector3Array()
		pull.resize(pins.size())
		for pass_ in 6:
			for i in pins.size():
				var pin:Array=pins[i]
				var r:Vector3=b*pin[0]
				var goal:Vector3=car*pin[1]
				var gap:=goal-(centre+r)
				var rel:=v+w.cross(r)-(speed+spin.cross(goal-car.origin))-gap*minf(20.0,0.2/dt)
				var size:=rel.length()
				if size<0.0001:continue
				var d:=rel/size
				var rn:=r.cross(d)
				var j:=-d*size/(1.0/MASS+rn.dot(inv*rn))
				pull[i]+=j
				_push(r,j,inv)
			for k in points.size():
				var r:Vector3=b*points[k]
				var p:=centre+r
				if p.y<ground:_contact(r,Vector3.UP,ground-p.y,0.5,inv,Vector3.ZERO,dt)
				if p.x>wall:_contact(r,Vector3.LEFT,p.x-wall,0.3,inv,Vector3.ZERO,dt)
				# the car it hangs on: a panel cannot swing in through the nose
				var on:=back*p
				var depth:=(home[k].x-on.x)*facing-0.03
				if depth>0.0 and depth<0.45 and on.y>0.18 and absf(on.z)<0.95:
					_contact(r,car.basis.x.normalized()*facing,depth,0.3,inv,speed,dt)
		if age>0.1:
			for i in range(pins.size()-1,-1,-1):
				if pull[i].length()/dt>CLIP:pins.remove_at(i)
		centre+=v*dt
		var a:=w.length()
		if a>0.00001:turn=(Quaternion(w/a,a*dt)*turn).normalized()

func _contact(r:Vector3,n:Vector3,depth:float,mu:float,inv:Basis,surface:Vector3,dt:float)->void:
	var rel:=v+w.cross(r)-surface
	var speed:=rel.dot(n)-minf(1.5,maxf(0.0,depth-0.002)*0.1/dt)
	if speed>=0.0:return
	var rn:=r.cross(n)
	var j:=-speed/(1.0/MASS+rn.dot(inv*rn))
	var slip:=rel-n*rel.dot(n)
	_push(r,n*j,inv)
	if slip.length()>0.001:
		var d:=slip.normalized()
		var rd:=r.cross(d)
		_push(r,-d*minf(mu*j,slip.length()/(1.0/MASS+rd.dot(inv*rd))),inv)

## Motion relative to the car: takes a point of the panel where it sat to where it is now.
func relative(car:Transform3D)->Transform3D:
	var now:=Transform3D(Basis(turn),centre)*Transform3D(Basis.IDENTITY,-start)
	return car.affine_inverse()*now
