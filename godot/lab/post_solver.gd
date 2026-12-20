extends RefCounted
## Guided quasi-static crush. SI units. Parameters are estimates for gameplay.
## Nine longitudinal strips with bilinear hardening and transverse coupling.
## Minimize sum(W_i) + Kt/2 sum((x_i-x_j)^2) for nonnegative strip
## shortenings and prescribed shoe travel. Monotone loading only.
const KT:=125000.0
const RAIL:=[0.58,0.95,1.54,0.99,0.88,0.99,1.54,0.95,0.58]
var depth:=PackedFloat64Array()
var center:int
var lo:int
var hi:int
var scale:float
var knee:float
var limit:float
var work_offset:=0.0
var work:=0.0
var force:=0.0
var travel:=0.0
var residual:=0.0
var stop_x:=0.0
var budget:=0.0
var speed:=0.0
var impulse:=0.0
var duration:=0.0
var finished:=false

## index: middle lane of the rigid contact patch. extra: lanes the patch
## reaches beyond index+1 (the 40% offset face covers lanes 0 to 3).
func _init(index:int,tare:float,length_m:float,extra:=0):
	center=index
	lo=index-1
	hi=mini(8,index+1+extra)
	scale=tare/1350.0
	knee=0.16*length_m
	limit=0.44*length_m
	depth.resize(9)

func evaluate(x:float) -> void:
	travel=x
	for i in 9:
		if i>=lo and i<=hi:depth[i]=x
	# Outside the rigid contact patch solve outward, in mirrored order.
	for iteration in 80:
		var delta:=0.0
		for dist in range(1,9):
			for sign_ in [-1,1]:
				var i:int=lo-dist if sign_<0 else hi+dist
				if i<0 or i>8:continue
				var edge:=i==0 or i==8
				var rhs:float=KT*(depth[i-sign_]+(0.0 if edge else depth[i+sign_]))-17222.222*RAIL[i]
				var k:float=KT*(1 if edge else 2)+43333.333*RAIL[i]
				var y:=maxf(0.0,rhs/k)
				if y>knee:y=knee+(rhs-k*knee)/(k+160000.0*RAIL[i])
				delta=maxf(delta,absf(y-depth[i]))
				depth[i]=y
		if delta<1e-10:break
	work=0
	force=0
	residual=0
	for i in 9:
		var y:=depth[i]
		var hard:=maxf(0,y-knee)
		var load:float=RAIL[i]*(17222.222+43333.333*y+160000.0*hard)
		work+=RAIL[i]*(17222.222*y+21666.6665*y*y+80000.0*hard*hard)
		if i>0:
			work+=0.5*KT*(y-depth[i-1])**2
			load+=KT*(y-depth[i-1])
		if i<8:load+=KT*(y-depth[i+1])
		if i>=lo and i<=hi:force+=load
		else:residual=maxf(residual,absf(load) if y>0 else maxf(0,-load))
	work=work*scale+work_offset
	force*=scale
	residual*=scale

func start(mass:float,v:float,rebound:float) -> void:
	speed=v
	budget=0.5*mass*(v*v-rebound*rebound)
	_find_stop()

# Rebase the work integral at the current displacement. Changing the
# section cannot retroactively change already dissipated energy.
func set_scale(value:float) -> void:
	if finished or is_equal_approx(value,scale):return
	work_offset=work-(work-work_offset)*value/scale
	scale=value
	_find_stop()

func _find_stop() -> void:
	var previous:=travel
	var low:=travel
	var high:=limit
	for iteration in 38:
		var mid:=0.5*(low+high)
		evaluate(mid)
		if work<budget:low=mid
		else:high=mid
	stop_x=high
	evaluate(previous)

func advance(dt:float,mass:float,initial:float,rebound:float) -> void:
	# Energy-based integration with velocity correction. The rebound reserve
	# is released at separation. Excess energy at bottom-out is reported.
	var remaining:=dt
	var ratio:=maxf(1e-9,1.0-(rebound/maxf(initial,0.00001))**2)
	while remaining>1e-10 and not finished:
		var h:=minf(remaining,0.0005)
		var x0:=travel
		var u:=speed
		var a:=force/(mass*ratio)
		var h_stop:=u/maxf(0.0001,a)
		h=minf(h,h_stop)
		var dx:=maxf(0,u*h-0.5*a*h*h)
		if dx>=stop_x-x0 or h_stop<=h or stop_x-x0<1e-9:
			finished=true
			evaluate(stop_x)
			speed=-rebound
			if u>0:h=minf(h,2.0*(stop_x-x0)/(u+sqrt(maxf(0.0,u*u-2*a*(stop_x-x0)))))
		else:
			evaluate(x0+dx)
			speed=sqrt(maxf(0,initial*initial-2.0*work/(mass*ratio)))
		impulse+=mass*(u-maxf(0,speed))
		duration+=h
		remaining-=h
