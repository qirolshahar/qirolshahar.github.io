extends "res://lab/yard.gd"
## The driven crash range. Every test is one long road between two walls: the player starts from standstill, drives into
## whatever waits there, and may look at the wreck for as long as he likes. What is seen and what the solver can touch come
## from the same calls, so nothing is hit that is not there.
const Solver:=preload("res://lab/live_solver.gd")
const LiveCar:=preload("res://lab/live_car.gd")
const Hoist:=preload("res://lab/live_hoist.gd")
const Zone:=preload("res://lab/zone.gd")
enum Form {BOX,CYL,LOOP,STAIRS}
enum Kind {FIXED,DRIVEN,SLIDER}
enum Set {ON,PLACE,V,W,TURN,BELT,SPEED,HOLD,MU,MOST,KIND}
const CALM:=1.1                    # m/s: slower than this a car counts as standing
const RING:=18.0                   # m, radius of the loop
const LOOP_SHIFT:=9.0              # m a turn of the loop moves aside, so that its end passes its beginning

var solver:RefCounted
var test:={}
var mode:=0
var top:=30.0                      # m/s the driver may reach
var half:=9.5                      # of the road
var back:=-16.0                    # the wall behind the start
var goal:=0.0                      # where the thing to hit stands
var finish:=0.0                    # the wall at the far end
var ground:=0.0                    # height of the road under the start
var gravity:=9.80665
var ice:=0.105
var walls_high:=60.0
var calls:=[]                      # what the world is made of: said again, it starts anew
var count:=0
var follow:={}                     # shape -> [node, its home] or [multimesh, instance, size]
var cars:Array[LiveCar]=[]
var seats:=[]                      # per car: [id, place, yaw, speed, roll]
var orders_i:=PackedInt32Array()   # what the machines do in the next step
var orders_f:=PackedFloat32Array()
var field:=PackedFloat32Array()
var held:=false                    # the crane still holds the car
var hoist:Node3D
var hoist_elapsed:=0.0
var hoist_travel:=0.0
var hoist_support_height:=0.0
var hoist_duration:=1.0
var hoist_release_requested:=false
var press_rolls:=PackedFloat32Array()
var press_native:=PackedFloat32Array()
# Measured peak compression and jam orientation are stored per native
# replay frame, not recomputed from the raised platen.
var press_tyre_peak:=PackedFloat32Array()
var press_rim_peak:=PackedFloat32Array()
var press_jam:=PackedFloat32Array()
var press_jam_turn:=PackedFloat32Array()
var press_jam_still:=PackedFloat32Array()
var press_jam_settled:=PackedFloat32Array()
var press_prev_centres:=PackedVector3Array()

var phase:=0
var clock:=0.0                     # s since the machine's phase began
var level:=0.0                     # speed or depth of the machine
var note:=""
var result:=0.0
var unit:="km/soat"
var gauge_text:=""
var pair:=false                    # two cars side by side, driven together
var belt_way:=0.0
var eye_of:=Vector3.ZERO            # where the wave or the whirl is
var far_end:=0.0                   # of the bridge
var rocket:=0.0                    # m/s2 the rockets add
var broken:=0
var breached_walls:Dictionary={}   # wall index, not individual removable tiles
var train_impacts:Dictionary={}    # distinct cars with measured train collision
var home:=Transform3D.IDENTITY
var steel:Material
var bright:Material
var orange:Material
var red:Material
var yellow:Material
var white:Material
var rubber:Material
var concrete:Material
var road:ShaderMaterial
var frost:ShaderMaterial
var belt_look:ShaderMaterial
var chunks:MultiMesh
var tags:Array[Label3D]=[]          # numbers on the light walls
var awake:=PackedByteArray()
var ids:={}                        # names of the shapes the machines move
var flames:Array[Node3D]=[]
var rng:=RandomNumberGenerator.new()
var walls_l:=[]                    # ten-metre pieces of the wall on the left and of the rail on the right
var walls_r:=[]

# ------------------------------------------------------------------------------------------------ building blocks
func shape(form:int,kind:int,c:Vector3,h:Vector3,mu:=0.45,o:={})->int:
	var q:Quaternion=o.get("q",Quaternion.IDENTITY)
	var v:Vector3=o.get("v",Vector3.ZERO)
	var w:Vector3=o.get("w",Vector3.ZERO)
	var b:Vector3=o.get("belt",Vector3.ZERO)
	var a:Vector3=o.get("axis",Vector3.RIGHT)
	calls.append([Solver.SHAPE,PackedFloat32Array([c.x,c.y,c.z,h.x,h.y,h.z,q.x,q.y,q.z,q.w,mu,v.x,v.y,v.z,w.x,w.y,w.z,b.x,b.y,b.z,a.x,a.y,a.z,
		o.get("m",1.0),o.get("hold",0.0),o.get("rate",0.0),o.get("most",1e9),o.get("speed",0.0),o.get("gone",1e9),o.get("least",-1e9)]),PackedInt32Array([form,kind])])
	count+=1
	return count-1

## A block that is seen and felt.
func block(c:Vector3,size:Vector3,m:Material,mu:=0.45,pitch:=0.0)->int:
	box(c,size,m,null,pitch)
	return shape(Form.BOX,Kind.FIXED,c,size*0.5,mu,{q=Quaternion(Vector3.BACK,pitch)} if pitch!=0.0 else {})

var laying:=0.0                    # the railway's sleepers and rails are put down this much further along
func box(p:Vector3,size:Vector3,m:Material,parent:Node=null,tilt:=0.0)->MeshInstance3D:
	return super.box(p+Vector3(laying,0,0) if parent==null else p,size,m,parent,tilt)

func tell(id:int,what:int,a:=0.0,b:=0.0,c:=0.0,d:=0.0)->void:
	orders_i.append(id)
	orders_i.append(what)
	orders_f.append(a)
	orders_f.append(b)
	orders_f.append(c)
	orders_f.append(d)

func tell_v(id:int,what:int,v:Vector3)->void:tell(id,what,v.x,v.y,v.z)

func road_look(frozen:=false)->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Track
	for row in [["stone","ph_asphalt_c.jpg"],["relief","ph_asphalt_n.jpg"],["grain","track_grain.png"]]:
		m.set_shader_parameter(row[0],load("res://assets/tex/"+row[1]))
	m.set_shader_parameter("skyline",Zone.tex("sky"))
	m.set_shader_parameter("frozen",frozen)
	m.set_shader_parameter("wetness",1.0 if frozen or mode==10 else 0.13)
	m.set_shader_parameter("paint",D.CARS[test.car][7])
	m.set_shader_parameter("car_length",D.CARS[test.car][4])
	m.set_shader_parameter("hub_shadows",true)
	m.set_shader_parameter("live_body_shadow",true)
	if not frozen:
		m.set_shader_parameter("lanes",Zone.tex("road"))
		m.set_shader_parameter("grit_map",Zone.tex("grit"))
		m.set_shader_parameter("shade_map",Zone.tex("shade"))
		m.set_shader_parameter("motorway",true)
	return m

func letters(p:Vector3,txt:String,tall:float,yaw:float,col:=Color("f6f4dc"),reach:=260.0)->Label3D:
	var l:=Label3D.new()
	l.text=txt
	l.font_size=96
	l.outline_size=0
	l.pixel_size=tall/96.0
	l.modulate=col
	l.rotation.y=yaw
	l.position=p
	l.visibility_range_end=reach
	add_child(l)
	return l

## Road from..to with its paint and, on both sides, a wall nobody gets over.
func street(from:float,to:float,y:=0.0,m:Material=null,mu:=1.0,sides:=true,solid:=true)->void:
	var mid:=(from+to)*0.5
	var long:=to-from
	if m==null:m=road
	box(Vector3(mid,y-0.31,0),Vector3(long,0.62,half*2+1.4),m)
	if solid:shape(Form.BOX,Kind.FIXED,Vector3(mid,y-1.0,0),Vector3(long*0.5,1.0,half+1.0),mu)
	for side in ([-1,1] if m!=road else []):      # (the motorway's own paint is in its picture)
		box(Vector3(mid,y+0.008,side*(half-0.55)),Vector3(long,0.012,0.14),yellow)
		for i in int(long/10.0):
			var x:=from+5.0+i*10.0
			box(Vector3(x,y+0.007,side*half/3.0),Vector3(4,0.010,0.12),white)
	if sides:curbs(from,to,y)

## A concrete wall on the left and a steel rail on the right, as along any motorway.
func curbs(from:float,to:float,y:float)->void:
	var n:=maxi(1,int(round((to-from)/10.0)))
	var long:=(to-from)/n
	for i in n:
		var b:=Basis.from_scale(Vector3(long/10.0,1,1))
		var x:=from+(i+0.5)*long
		walls_l.append(Transform3D(b,Vector3(x,y,-half-0.34)))
		walls_r.append(Transform3D(b,Vector3(x,y,half+0.10)))

## What cannot be passed: the sides all along, and both ends.
func fence(from:float,to:float,low:=0.0,high:=-1.0)->void:
	if high<0.0:high=low+walls_high
	var c:=(low+high)*0.5
	var h:=(high-low)*0.5+1.0
	for side in [-1,1]:shape(Form.BOX,Kind.FIXED,Vector3((from+to)*0.5,c,side*(half+0.53)),Vector3((to-from)*0.5+2.0,h,0.5),0.35)
	shape(Form.BOX,Kind.FIXED,Vector3(from-0.5,c,0),Vector3(0.5,h,half+1.0),0.35)

func end_wall(x:float,y:=0.0,title:="",facing:=-1.0)->void:
	var thick:=1.2
	box(Vector3(x-facing*thick*0.5,y+1.6,0),Vector3(thick,3.2,half*2+1.2),barrier)
	box(Vector3(x-facing*thick*0.5,y+3.25,0),Vector3(thick+0.1,0.14,half*2+1.2),yellow)
	for side in [-1,1]:
		for k in 5:
			for n in 6:box(Vector3(x+facing*0.012,y+0.26+0.5*n,side*(half-0.7-k*0.62)),Vector3(0.02,0.46,0.58),yellow if (n+k)%2 else rubber)
	if title!="":letters(Vector3(x+facing*0.03,y+2.55,0),title,0.62,-PI/2 if facing<0 else PI/2,Color("26323a"),400.0)

func far_wall(title:="QIROL   /   TEST")->void:
	end_wall(finish,ground if mode!=4 and mode!=8 else 0.0,title)
	shape(Form.BOX,Kind.FIXED,Vector3(finish+1.0,walls_high*0.5,0),Vector3(1.0,walls_high*0.5+1.0,half+1.0),0.3)

## Every hundred metres the driver reads what is left.
func boards(x:float,from:=0.0,y:=0.0)->void:
	for k in range(1,16):
		var at:=x-k*100.0
		if at<from+30.0:break
		for side in [-1,1]:
			var p:=Vector3(at,y+2.1,side*(half+0.16))
			box(p,Vector3(0.08,1.0,1.9),steel)
			letters(p+Vector3(-0.06,0,-side*0.0),"%d m"%(k*100),0.5,-PI/2)

func gate(x:float,txt:String,y:=0.0)->void:
	for side in [-1,1]:
		box(Vector3(x,y+2.9,side*(half-0.02)),Vector3(0.42,5.8,0.42),steel)
	box(Vector3(x,y+5.9,0),Vector3(0.7,0.9,half*2+0.6),steel)
	for i in 12:box(Vector3(x-0.37,y+5.9,-half+0.9+i*(half*2-1.8)/11.0),Vector3(0.05,0.32,0.32),mat("ff3b22" if i<6 else "4bdc5b",0.0,0.4,2.2))
	letters(Vector3(x+0.38,y+5.9,0),"QIROL   TEST",0.5,PI/2)
	letters(Vector3(x-0.42,y+6.75,0),txt,0.62,-PI/2,GOLD_PAINT)
	for i in 14:box(Vector3(x+(0.45 if i%2 else 0.0),y+0.010,(i-6.5)*half*2/14.0),Vector3(0.45,0.012,half*2/14.0),white)
const GOLD_PAINT:=Color("ffc25e")

func arrows(from:float,to:float,z:=0.0,y:=0.0)->void:
	var x:=from
	while x<to:
		for side in [-1,1]:beam(Vector3(x,y+0.012,z+side*0.42),Vector3(1.5,0.012,0.2),yellow,side*0.62)
		x+=26.0

func mover(id:int,node_:Node3D)->void:follow[id]=[node_,node_.transform]

# ------------------------------------------------------------------------------------------------ the world
func make(with:RefCounted,t:Dictionary)->bool:
	solver=with
	test=t
	mode=t.mode
	top=t.top
	gravity=D.G[t.world] if mode==17 else 9.80665
	ice=t.ice
	rng.seed=5
	_world()
	steel=industrial("39474e",0.62,0.37)
	bright=industrial("959d9e",0.79,0.24)
	orange=industrial("d65c1b",0.33,0.42)
	red=industrial("ac3924",0.21,0.47)
	yellow=industrial("ce8b18",0.22,0.46)
	white=surface("ph_asphalt","eeeae1",6.75,0.62)
	rubber=mat("171b20",0.03,0.93)
	concrete=surface("landscape_concrete","8d9297",2.1,0.96)
	(concrete as StandardMaterial3D).roughness_texture=load("res://assets/tex/landscape_concrete_r.jpg")
	(concrete as StandardMaterial3D).roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	(concrete as StandardMaterial3D).metallic_specular=0.18
	barrier=industrial("787774",0.0,0.83)
	barrier.set_shader_parameter("wall",true)
	barrier.set_shader_parameter("concrete_pbr",true)
	for r in [["concrete_color","c"],["concrete_normal","n"],["concrete_rough","r"]]:
		barrier.set_shader_parameter(r[0],load("res://assets/tex/landscape_concrete_"+r[1]+".jpg"))
	road=road_look()
	track=road
	if mode in [14,15]:frost=road_look(true)
	plate_v=top
	call("_test_%d"%mode)
	var abyss:=-42.0 if mode==5 else 0.0
	Zone.build(self,abyss,back-420.0,maxf(finish,goal)+700.0)
	# the road goes on under the bridge, before the start and beyond the end
	for part in ([[-1200.0,3200.0,abyss]] if mode==5 or ground>0.0 else [[-1200.0,back-1.0,0.0],[finish+2.0,3200.0,0.0]]):
		box(Vector3((part[0]+part[1])*0.5,part[2]-0.345,0),Vector3(part[1]-part[0],0.62,20.4),road)
	Zone.edge(self,"wall",walls_l,false)
	Zone.edge(self,"rail",walls_r,true)
	flush()
	for k in seats.size():
		var car:=LiveCar.new()
		add_child(car)
		if not car.make(solver,seats[k][0],k):
			car.queue_free()
			return false
		cars.append(car)
		for obj in car.find_children("*","GeometryInstance3D",true,false):(obj as GeometryInstance3D).layers=2
	for k in cars.size():
		var s:Array=seats[k]
		var at:Vector3=s[1]
		var set_:=drive_set(s[0])
		var payload_:float=t.payload if k==0 or pair else 0.0
		pushes.append(set_[3])
		calls.append([Solver.CAR,PackedFloat32Array([at.x,at.y,at.z,s[2],s[3],set_[0],set_[1],1.0,D.CARS[s[0]][6]*1.0,set_[2],set_[3],payload_,s[4]]),PackedInt32Array([int(cars[k].net[0])])])
	_rockets()
	_probe()
	return true

## Engine of a car: watts, top speed, driven axle, and the push of the rockets that bring a slow car to a high speed on this road.
const POWER:=[79,78,80,122,261,430,224,90,132,84,56,147,290,169,375,270,96,450,239,239,500,745,110,110,76,110,294,82,412,60,177,243,74,52,155,136,210,160,252,94,28,180]      # kW
const AXLE:=[0,0,0,0,1,2,1,0,2,2,2,2,2,2,1,2,0,2,1,2,1,2,1,0,1,1,1,1,1,1,0,0,1,0,0,0,1,0,0,2,0,1]          # driven: 0 front, 1 rear, 2 all
const OWN:=[12,17]                 # tests where a contest is driven without rockets: ring, jump
const GALE:=112.0                  # m/s, the wind of the whirl
## What a car reaches by itself, m/s.
static func own_top(id:int)->float:
	return clampf(pow(POWER[id]*880.0/(0.6*D.CARS[id][6]),1.0/3.0)*0.95,33.0,112.0)

func drive_set(id:int)->Array:
	var p:float=POWER[id]*1000.0*0.88
	if mode in [2,7,10,16]:return [p,own_top(id),AXLE[id],0.0]      # there the chosen speed is the machine's
	if mode==19:return [p,top,AXLE[id],0.0]                        # and here the plate's
	if mode==5 or test.get("own",false) and mode in OWN:return [p,top,AXLE[id],0.0]                     # what the car can do by itself is what is tried
	var run:=maxf(60.0,goal-6.0-seats[0][1].x)
	var need:=top*top/(1.45*run)
	var has:float=minf(1.5*p/(D.CARS[id][2]*maxf(top,8.0)),7.5)
	var push:=maxf(0.0,need-has)
	if id==test.car:rocket=push
	return [p,top,AXLE[id],push]

## The zone's own daylight: the same sun and sky its picture was worked out with.
func _world()->void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	var sky:=Sky.new()
	sky.sky_material=Zone.skin("sky",{pano=Zone.tex("sky"),gain=0.78})
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=1.0
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=0.66
	env.tonemap_white=1.5
	env.fog_enabled=true
	env.fog_light_color=Zone.HAZE.linear_to_srgb()
	env.fog_density=0.00036
	env.fog_sky_affect=0.0
	env.adjustment_enabled=true
	env.adjustment_contrast=1.16
	env.adjustment_saturation=1.06
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.look_at_from_position(Zone.TO_SUN*10.0,Vector3.ZERO,Vector3.UP)
	sun.light_color=Color(1.0,Zone.SUN.g/Zone.SUN.r,Zone.SUN.b/Zone.SUN.r).linear_to_srgb()
	sun.light_energy=Zone.SUN.r
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=92.0
	# two cascades: the near one reaches past the car, the far one holds the still scenery (four drew it all twice more)
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=0.16
	sun.shadow_bias=0.06
	sun.shadow_normal_bias=1.6
	sun.shadow_blur=1.0
	add_child(sun)
	cam=Camera3D.new()
	cam.far=3200.0
	cam.near=0.09
	add_child(cam)
	cam.make_current()

func run_up(extra:=0.0)->float:
	return clampf(230.0+1.35*top*3.6+extra,260.0,1450.0)

func seat(x:=0.0,z:=0.0,y:=0.0)->void:
	seats.append([test.car,Vector3(x,y,z),0.0,0.0,0.0])

# ------------------------------------------------------------------------------------------------ the launch plate
var plates:=[]                     # per car: [the plate, its speed sign]; it can be laid down on any test road
var plate_v:=30.0                  # m/s the car leaves it with
var kick:=[0.0,0.0]                # m/s2 with which it is thrown just now
var kicked:=[0.0,0.0]              # s since that began; below zero: ready
var thrown:=[false,false]
const THROW:=250.0                 # m/s2 at most: more would tear the engine off its mounts
var pushes:=[]                     # per car: what its own rockets add, m/s2
var noises:=[]                     # sounds of the machines, for the mixer
var stands:=[]                     # where the standing camera may wait

func lay_plate(k:int,p:Vector3,yaw:=0.0)->void:
	while plates.size()<=k:
		var n:=Zone.machine("plate",Vector3.ZERO,self)
		for z in [2.2,3.5]:box(Vector3(1.9,0.52,z),Vector3(0.05,1.04,0.05),steel,n)
		box(Vector3(1.9,1.22,2.85),Vector3(0.08,0.52,1.6),mat("07090c",0.1,0.35),n)
		var l:=letters(Vector3.ZERO,"",0.27,-PI/2,Color("ffb52e"),120.0)
		l.reparent(n,false)
		l.position=Vector3(1.85,1.22,2.85)
		plates.append([n,l])
	plates[k][0].transform=Transform3D(Basis(Vector3.UP,yaw),p)
	kicked[k]=-1.0
	plate_speed(plate_v)

func plate_speed(v:float)->void:
	plate_v=v
	for row in plates:row[1].text="%d km/soat"%roundi(v*3.6)

## Puts the plate on the road before the car. False where there is no room for it.
func lay_ahead()->bool:
	if mode==3 or held or cars.is_empty() or cars[0].last.is_empty():return false
	var done:=false
	for k in (2 if pair else 1):
		var o:=cars[k].last
		var turn:Basis=cars[k].pivot.transform.basis
		var nose:=Vector3(turn.x.x,0,turn.x.z)
		if turn.y.y<0.7 or nose.length()<0.5 or o[24]>0.5:continue
		nose=nose.normalized()
		var p:=Vector3(o[1],0,o[3])+nose*(cars[k].net[5]*0.5+4.5+0.5*maxf(0.0,Vector3(o[8],0,o[10]).dot(nose)))
		p.z=clampf(p.z,-half+2.2,half-3.8)
		if p.x>finish-12.0 or p.x<back+4.0:continue
		p.y=floor_at(p.x,p.z,o[2])
		if absf(p.y-floor_at(o[1],o[3],o[2]))>0.05 or absf(floor_at(p.x+2.4,p.z,o[2])-p.y)>0.05:continue
		lay_plate(k,p,atan2(-nose.z,nose.x))
		done=true
	return done

func _launch(s:PackedFloat32Array,dt:float)->void:
	noises.clear()
	for k in mini(plates.size(),cars.size()):
		var o:=s if k==0 else cars[k].last
		if o.is_empty():continue
		var at:Transform3D=plates[k][0].transform
		var q:=at.affine_inverse()*Vector3(o[1],o[2],o[3])
		var v:=Vector3(o[8],o[9],o[10])
		var going:=v.dot(at.basis.x)
		if kick[k]>0.0:kicked[k]+=dt
		elif kicked[k]>=0.0:
			if absf(q.x)>7.0:kicked[k]=-1.0
		elif absf(q.x)<3.0 and absf(q.z)<2.4 and q.y>-0.7 and q.y<2.6 and going>-1.0 and o[24]<0.5:
			kicked[k]=0.0
			noises.append_array([["lock",0.50,0.62],["air",0.42,0.55],["snap",0.30,0.6]])
		var left:=minf(plate_v,top-0.8)-going
		kick[k]=minf(clampf(plate_v/0.30,27.0,THROW),left/maxf(dt,0.001)) if kicked[k]>=0.0 and kicked[k]<1.5 and left>0.25 and (kick[k]>0.0 or kicked[k]==0.0) else 0.0
		if kicked[k]==0.0 and kick[k]>0.0:thrown[k]=true

## A car the plate has thrown keeps that speed while its driver stays on the gas, until something hits it: [gas, push].
func cruise(k:int,o:PackedFloat32Array,gas:float,brake:float,boost:float,hits:int)->Array:
	if not thrown[k]:return [gas,pushes[k] if o[1]<goal-3.0 or mode in [13,14] else 0.0]      # the rockets bring it to the test, not through it
	if hits>0 or brake>0.05 or boost>0.05 or o[24]>0.5:
		thrown[k]=false
		return [gas,pushes[k]]
	if gas<0.05:return [gas,pushes[k]]
	var lack:=minf(plate_v,top-0.8)-Vector3(o[8],o[9],o[10]).length()
	return [1.0,clampf(lack*6.0,0.0,60.0)] if lack>0.0 else [0.0,0.0]

# ------------------------------------------------------------------------------------------------ the nineteen tests
func _test_0()->void:   # a hundred light walls
	goal=run_up()
	finish=goan(100)
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall("100   /   100")
	gate(6.0,"100 TA DEVOR")
	boards(goal)
	seat()
	var wide:=half*2/5.0
	chunks=MultiMesh.new()
	chunks.transform_format=MultiMesh.TRANSFORM_3D
	chunks.use_colors=true
	var piece_:=BoxMesh.new()
	piece_.size=Vector3(0.11,2.9,wide-0.04)
	chunks.mesh=piece_
	chunks.instance_count=500
	var look:=surface("landscape_concrete","c9c4b6",2.4,0.86)
	look.vertex_color_use_as_albedo=true
	for i in 100:
		var x:=goal+i*D.SPACING
		for k in 5:
			var c:=Vector3(x,1.46,(k-2)*wide)
			var id:=shape(Form.BOX,Kind.FIXED,c,piece_.size*0.5,0.3,{m=15.0,hold=50e3,gone=0.3})
			if i==0 and k==0:ids.first=id
			follow[id]=[chunks,i*5+k,c]
			chunks.set_instance_transform(i*5+k,Transform3D(Basis.IDENTITY,c))
			chunks.set_instance_color(i*5+k,Color(1,1,1) if (i+k)%2 else Color(0.80,0.74,0.62))
		tags.append(letters(Vector3(x-0.07,1.9,0),"%d"%(i+1),0.9,-PI/2,Color("2b2f33"),60.0))
	awake.resize(500)
	var show_:=MultiMeshInstance3D.new()
	show_.multimesh=chunks
	show_.material_override=look
	add_child(show_)
	unit="ta devor"

func goan(n:int)->float:return goal+n*D.SPACING+70.0

func _hall(x:float)->void:   # the measured stretch before the wall, with its lamps
	var paint_y:=mat("e8b21a",0.0,0.5)
	var paint_w:=mat("eeeeea",0.0,0.5)
	var dark:=mat("1c1d1f",0.3,0.5)
	var lamp:=mat("ffffff",0.0,0.4,5.0)
	var from:=x-30.0
	box(Vector3((from+x)*0.5,0.004,0),Vector3(x-from,0.006,0.07),paint_y)
	for i in range(1,30):
		for side in [-1,1]:box(Vector3(x-i,0.004,side*3.3),Vector3(0.05,0.004,0.9 if i%5==0 else 0.4),paint_w)
	for side in [-1,1]:
		var foot:=Vector3(x-6.5,0,side*(half-0.5))
		for part in [[Vector3(0,2.9,0),Vector3(0.16,5.8,0.16)],[Vector3(0,0.05,0),Vector3(0.7,0.1,0.7)]]:
			var b:=box(part[0]+foot,part[1],dark,self)
			b.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var head:=node(foot+Vector3(0,5.6,0))
		head.basis=Basis.looking_at(Vector3(x-2.6,0.6,0)-head.position)
		for row in [[Vector3(0,0,0.05),Vector3(1.9,0.9,0.12),dark]]+range(6).map(func(k:int)->Array:return [Vector3(-0.6+(k%3)*0.6,-0.2+(k/3)*0.4,-0.02),Vector3(0.5,0.32,0.02),lamp]):
			box(row[0],row[1],row[2],head).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var flood:=SpotLight3D.new()
		head.add_child(flood)
		flood.position=Vector3(0,0,-0.3)
		flood.light_color=Color("f4f7ff")
		flood.light_energy=1.75
		flood.spot_range=19.0
		flood.spot_angle=36.0
		flood.spot_attenuation=0.6
		flood.shadow_enabled=false
		flood.light_specular=0.4

func _test_1()->void:   # the concrete wall and what may stand before it
	goal=run_up()
	var pole:int=test.pole
	finish=goal+(60.0 if pole>0 else (1.0 if test.padded else 0.0))
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall("IMPACT   /   02" if not test.padded else "DAMPER   /   02")
	gate(6.0,"BETON TO‘SIQ")
	boards(goal)
	_hall(goal)
	if test.other>=0:
		pair=true
		seat(0,-2.7)
		seats.append([test.other,Vector3(0,0,2.7),0.0,0.0,0.0])
		arrows(14,goal-34,-2.7)
		arrows(14,goal-34,2.7)
		for i in int((goal-10)/11.0):box(Vector3(10.0+11.0*i,0.012,0),Vector3(5,0.012,0.10),yellow)
	else:
		seat()
		arrows(14,goal-34,0.0)
	if test.padded:
		var face:=node(Vector3(goal,0,0))
		var wide:=half*2-0.1
		box(Vector3(0.055,1.45,0),Vector3(0.11,2.7,wide),industrial("3b687d",0.0,0.7),face)
		for j in 24:box(Vector3(-0.006,1.6,-wide*0.5+0.4+j*(wide-0.8)/23.0),Vector3(0.012,0.12,0.4),orange if j%2 else white,face)
		bellows=node(Vector3(goal+0.94,0,0))
		for j in 9:box(Vector3(-0.83*(j+0.5)/9.0,1.38,0),Vector3(0.05,2.6,wide),rubber if j%2 else bright,bellows)
		ids.pad=shape(Form.BOX,Kind.SLIDER,Vector3(goal+0.055,1.45,0),Vector3(0.055,1.35,wide*0.5),0.3,{m=320.0,hold=240e3,rate=160e3,most=0.8})
		mover(ids.pad,face)
	elif pole==4:   # forty per cent of the front against a crushable face
		block(Vector3(goal+0.9,0.55,-0.86),Vector3(0.6,1.1,1.5),concrete)
		var face:=node(Vector3(goal,0.55,-0.86))
		box(Vector3(0.02,0,0),Vector3(0.04,1.1,1.5),orange,face)
		bellows=node(Vector3(goal+0.6,0.55,-0.86))
		for j in 10:box(Vector3(-0.03-0.056*j,0,0),Vector3(0.05,1.08,1.48),bright if j%2 else rubber,bellows)
		ids.pad=shape(Form.BOX,Kind.SLIDER,Vector3(goal+0.02,0.55,-0.86),Vector3(0.02,0.55,0.75),0.4,{m=40.0,hold=190e3,rate=120e3,most=0.54})
		mover(ids.pad,face)
	elif pole>0:
		var z:float=[0.0,0.0,-0.45,0.45][pole]
		var post:=(preload("res://lab/QS_Post.glb") as PackedScene).instantiate() as Node3D
		add_child(post)
		post.position=Vector3(goal,0,z)
		shape(Form.CYL,Kind.FIXED,Vector3(goal,1.5,z),Vector3(0.127,1.7,0.127),0.4)

func _test_2()->void:   # the endless belt
	goal=64.0
	var long:=120.0
	finish=goal+long+46.0
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall()
	gate(6.0,"TEZLIK LENTASI")
	seat()
	arrows(14,goal-6)
	var c:=Vector3(goal+long*0.5,-0.19,0)
	ids.belt=shape(Form.BOX,Kind.FIXED,c,Vector3(long*0.5,0.26,3.3),1.0)
	for end in [-1,1]:
		var at:=Vector3(goal+long*0.5+end*(long*0.5+0.75),-0.195,0)
		shape(Form.BOX,Kind.FIXED,at,Vector3(0.77,0.23,3.3),1.0,{q=Quaternion(Vector3.BACK,-end*0.045)})
		box(at,Vector3(1.54,0.46,6.6),steel,null,-end*0.045)
	belt_look=ShaderMaterial.new()
	belt_look.shader=Shader.new()
	belt_look.shader.code="shader_type spatial;\nuniform float shift;uniform sampler2D grain:filter_linear_mipmap,repeat_enable;varying vec3 w;\nvoid vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}\nvoid fragment(){float x=w.x+shift;float r=texture(grain,vec2(x,w.z)*0.23).r;float s=1.0-smoothstep(0.02,0.035,abs(fract(x/0.6)-0.5));float c=step(abs(w.z),0.12)*step(fract(x/2.4),0.5);ALBEDO=mix(vec3(0.028)+0.03*r,vec3(0.20,0.21,0.22),s*0.7);ALBEDO=mix(ALBEDO,vec3(0.75,0.52,0.06),c);ROUGHNESS=0.8-0.25*s;METALLIC=0.4*s;}"
	belt_look.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
	box(c,Vector3(long,0.52,6.6),belt_look)
	for side in [-1,1]:
		block(Vector3(c.x,0.22,side*3.52),Vector3(long+1.0,0.44,0.36),steel)
		box(Vector3(c.x,0.46,side*3.52),Vector3(long+1.1,0.06,0.42),orange)
		for i in 30:
			var hub:=node(Vector3(goal+2.0+i*4.0,0.2,side*3.72))
			rollers.append(hub)
			drum(Vector3.ZERO,0.16,0.1,bright,hub,PI/2)
			box(Vector3(0,0,side*0.06),Vector3(0.22,0.04,0.02),rubber,hub)
	unit="km/soat"

func _test_3()->void:   # the press comes down on what stops under it
	var roof:float=maxf(D.CARS[test.car][5],1.2)
	goal=70.0
	finish=goal+60.0
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall()
	gate(6.0,"PRESS")
	seat()
	arrows(14,goal-8)
	_portal(goal,roof+3.6,"PRESS   04")
	var up:=roof+0.75
	var gap:=clampf(0.2*roof+0.09,0.34,0.60)      # what is left between the plate and the road: less than a wheel is tall
	rig=node(Vector3(goal,up,0))
	var plate:=Vector3(6.6,0.6,4.5)
	box(Vector3(0,0.30,0),Vector3(6.55,0.54,4.48),yellow,rig)
	box(Vector3(0,0.031,0),Vector3(6.6,0.06,4.53),steel,rig)
	for n in 23:box(Vector3(-3.08+n*0.28,0.002,0),Vector3(0.057,0.012,4.2),bright,rig)
	for j in 13:box(Vector3(-3.0+j*0.5,0.30,2.25),Vector3(0.22,0.49,0.04),rubber,rig,-0.36)
	for x in [-1.6,1.6]:drum(Vector3(x,2.6,0),0.42,4.1,bright,rig)
	ids.press=shape(Form.BOX,Kind.SLIDER,Vector3(goal,up+0.3,0),plate*0.5,0.4,{axis=Vector3.DOWN,m=5000.0,hold=-9e5,rate=0.0,most=up-gap,least=0.0})
	mover(ids.press,rig)
	unit="kN"

func _portal(x:float,tall:float,txt:String)->void:   # the frame of the press and of the magnet
	for side in [-1,1]:
		box(Vector3(x,0.03,side*2.5),Vector3(7.5,0.06,0.7),steel)
		for dx in [-3.6,3.6]:
			var p:=Vector3(x+dx,0,side*3.0)
			drum(p+Vector3.UP*tall*0.5,0.18,tall,bright)
			drum(p+Vector3.UP*0.32,0.34,0.64,steel)
			for k in 6:drum(p+Vector3.UP*(0.67+k*0.12),0.2,0.093,orange if k%2 else rubber)
			shape(Form.CYL,Kind.FIXED,p+Vector3.UP*tall*0.5,Vector3(0.24,tall*0.5,0.24),0.4)
	box(Vector3(x,tall,0),Vector3(8.2,0.8,7.0),steel)
	letters(Vector3(x-4.15,tall,0),txt,0.5,-PI/2)
	for i in 10:box(Vector3(x-2.9+i*0.64,0.011,0),Vector3(0.3,0.012,3.6),yellow)

func _test_4()->void:   # from a height
	var h:=float(test.height)
	var how:int=test.fall      # 0 the driver goes over the edge, 1 the crane lets go on the wheels, 2 on the roof
	var roof:float=D.CARS[test.car][5]
	walls_high=h+60.0
	if how==0:
		ground=h
		var edge:=64.0
		goal=edge
		finish=clampf(edge+top*sqrt(2.0*h/9.81)*1.25+110.0,170.0,1500.0)
		var under:=edge-20.0
		street(under,finish)
		box(Vector3((back+edge)*0.5,h-0.35,0),Vector3(edge-back,0.7,half*2+1.4),road)
		shape(Form.BOX,Kind.FIXED,Vector3((back+edge)*0.5,h-0.35,0),Vector3((edge-back)*0.5,0.35,half+1.0),1.0)
		curbs(back,edge-0.5,h)
		fence(back,finish)
		end_wall(back,h,"",1.0)
		end_wall(under,0.0,"",1.0)
		shape(Form.BOX,Kind.FIXED,Vector3(under-0.5,minf(h*0.5,30.0)-0.4,0),Vector3(0.5,minf(h*0.5,30.0)-0.4,half+1.0),0.35)
		far_wall()
		gate(6.0,"%d METR"%int(h),h)
		for i in 14:box(Vector3(edge-0.6,h+0.012,(i-6.5)*half*2/14.0),Vector3(1.0,0.014,half*2/14.0),red if i%2 else white)
		_tower(Vector3((back+edge)*0.5+18.0,0,0),h-0.7,Vector2(17.0,half-0.6))
		if edge-back>60:_tower(Vector3(back+16.0,0,0),h-0.7,Vector2(12.0,half-0.6))
		seat(0,0,h)
	else:
		back=-34.0
		finish=46.0
		goal=0.0
		street(back,finish)
		fence(back,finish)
		end_wall(back,0.0,"",1.0)
		far_wall()
		# Lowering keeps the taller real gantry overhead, rather than
		# putting the suspended specimen above a newly shortened beam.
		hoist_support_height=maxf(h,float(test.get("hoist_support",h)))
		walls_high=maxf(walls_high,hoist_support_height+60.0)
		_tower(Vector3(-15,0,0),hoist_support_height+3.2,Vector2(2.6,2.6))
		box(Vector3(-5,hoist_support_height+roof+2.5,0),Vector3(26.0,0.65,1.7),orange)
		hoist=Hoist.new()
		add_child(hoist)
		hoist.build(hoist_support_height,roof,float(D.CARS[test.car][4]),LiveCar.wide(solver,test.car))
		stage_hoist()
		for i in 7:box(Vector3.UP*(0.011+i*0.002),Vector3(10.0-i*1.4,0.002,10.0-i*1.4),white if i%2 else red)
		seats.append([test.car,Vector3(0,h+(roof if how==2 else 0.0),0),0.0,0.0,PI if how==2 else 0.0])
		held=true
	unit="km/soat"

func _tower(p:Vector3,h:float,r:Vector2)->void:
	var levels:=clampi(roundi(h/4.0),1,90)
	var lift:=h/levels
	for sx in [-1,1]:
		for sz in [-1,1]:box(p+Vector3(sx*r.x,h*0.5,sz*r.y),Vector3(0.32,h,0.32),steel)
	for i in levels:
		var y:=(i+0.5)*lift
		for side in [-1,1]:
			box(p+Vector3(0,y+lift*0.5,side*r.y),Vector3(r.x*2+0.3,0.21,0.28),orange if i%5==0 else bright)
			box(p+Vector3(side*r.x,y+lift*0.5,0),Vector3(0.28,0.21,r.y*2+0.3),steel)
			var a:=atan(lift/(r.x*2))*(1.0 if i%2==0 else -1.0)
			box(p+Vector3(0,y,side*r.y),Vector3(Vector2(r.x*2,lift).length(),0.19,0.14),steel,null,a)

func _test_5()->void:   # the bridge falls behind the driver, and ahead of him
	back=-24.0
	goal=clampf(40.0+0.9*top*3.6,90.0,700.0)
	var n:=39
	var far:=goal+n*6.0
	far_end=far
	finish=far+150.0
	half=7.5
	for part in [[back,goal],[far,finish]]:
		box(Vector3((part[0]+part[1])*0.5,-0.35,0),Vector3(part[1]-part[0],0.7,half*2+1.4),road)
		shape(Form.BOX,Kind.FIXED,Vector3((part[0]+part[1])*0.5,-0.35,0),Vector3((part[1]-part[0])*0.5,0.35,half+1.0),1.0)
		curbs(part[0],part[1],0.0)
	shape(Form.BOX,Kind.FIXED,Vector3((back+finish)*0.5,-43.0,0),Vector3((finish-back)*0.5+20,1.0,60),0.8)
	fence(back,finish,-42.0,60.0)
	end_wall(back,0.0,"",1.0)
	far_wall()
	gate(6.0,"QULAYOTGAN KO‘PRIK")
	boards(goal)
	for i in n:
		var slab:=node(Vector3(goal+3.0+i*6.0,-0.33,0))
		box(Vector3.ZERO,Vector3(5.97,0.66,half*2+0.4),road,slab)
		for side in [-1,1]:
			box(Vector3(0,0.62,side*(half+0.05)),Vector3(5.97,0.62,0.4),yellow,slab)
			box(Vector3(0,-0.98,side*5.0),Vector3(6,1.45,0.55),red,slab)
			if i%5==0:drum(Vector3(goal+3.0+i*6.0,-23,side*5.0),1.2,42.0,concrete)
		var id:=shape(Form.BOX,Kind.DRIVEN,slab.position,Vector3(2.985,0.33,half+0.6),1.0)
		if i==0:ids.first=id
		mover(id,slab)
	ids.n=n
	seat()
	unit="m"

func _test_6()->void:   # two drums that draw the car in
	goal=80.0
	finish=goal+46.0
	half=6.0
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall()
	gate(6.0,"MAYDALAGICH")
	arrows(14,goal-10)
	seat()
	var gap:=0.44*LiveCar.wide(solver,test.car)
	for side in [-1,1]:
		var z:float=side*(1.87+gap)
		var r:=node(Vector3(goal,1.45,z))
		rotor.append(r)
		drum(Vector3.ZERO,1.82,2.8,steel,r)
		drum(Vector3(0,1.48,0),1.28,0.2,orange,r)
		for j in 18:
			var arm:=node(Vector3.ZERO,r)
			arm.rotation.y=j*TAU/18.0
			box(Vector3(1.80,0,0),Vector3(0.26,2.6,0.16),bright,arm)
			drum(Vector3(0.98,1.63,0),0.082,0.12,rubber,arm)
		var id:=shape(Form.CYL,Kind.SLIDER,Vector3(goal,1.45,z),Vector3(1.9,1.42,1.9),0.9,{axis=Vector3(0,0,side),m=9000.0,hold=-9e5,rate=-0.6,least=0.0,most=0.8,w=Vector3(0,-side*1.1,0)})
		ids["drum%d"%side]=id
		mover(id,r)
		box(Vector3(goal,3.3,z),Vector3(1.6,0.5,2.6),yellow)
		var guard:=Vector3(goal-3.2,0.9,side*(3.9+gap*0.4))
		beam(guard,Vector3(5.2,1.8,0.24),yellow,side*0.5)
		shape(Form.BOX,Kind.FIXED,guard,Vector3(2.6,0.9,0.12),0.3,{q=Quaternion(Vector3.UP,side*0.5)})
		block(Vector3(goal+0.6,1.2,side*(half-0.4)),Vector3(5.0,2.4,0.9),steel)
	for dx in [-2.4,2.4]:box(Vector3(goal+dx,3.7,0),Vector3(0.5,0.5,half*2),steel)
	unit="kN"

func _test_7()->void:   # the train comes the other way
	ground=0.15
	back=-150.0
	finish=640.0
	goal=70.0
	var cut:=0.88
	var tall:=0.62
	for side in [-1,1]:
		var w:=half+0.7-cut
		box(Vector3((back+finish)*0.5,ground-tall*0.5,side*(cut+w*0.5)),Vector3(finish-back,tall,w),road)
		for i in 78:box(Vector3(back+5+i*10,ground+0.007,side*half*0.5),Vector3(4,0.010,0.12),white)
		box(Vector3((back+finish)*0.5,ground+0.008,side*2.1),Vector3(finish-back,0.012,0.14),yellow)
	box(Vector3((back+finish)*0.5,ground-0.335,0),Vector3(finish-back,0.62,1.32),concrete)
	shape(Form.BOX,Kind.FIXED,Vector3((back+finish)*0.5,ground-1.0,0),Vector3((finish-back)*0.5,1.0,half+1.0),1.0)
	curbs(back,finish,ground)
	fence(back,finish)
	end_wall(back,ground,"",1.0)
	far_wall()
	gate(6.0,"POYEZD",ground)
	rig=node(Vector3(400,ground,0))
	rig.rotation.y=PI
	laying=-62.0
	preload("res://lab/freight.gd").new().build(self)
	laying=0.0
	var long:=26.0
	ids.train=shape(Form.BOX,Kind.SLIDER,Vector3(400+long,ground+2.05,0),Vector3(long,1.9,1.5),0.35,{axis=Vector3.LEFT,m=D.TRAIN_M,hold=-3e5,rate=0.0,most=1e9})
	follow[ids.train]=[rig,rig.transform,Vector3(-long,-2.05,0)]
	seat(0,0,ground)
	for i in range(1,mini(test.number,10)):
		var id:int=test.row[i] if test.row[i]>=0 else test.car
		seats.append([id,Vector3(goal+60.0+(i-1)*7.2,ground,rng.randf_range(-0.2,0.2)),PI if i%2 else 0.0,0.0,0.0])
	unit="ta mashina"

func _test_8()->void:   # a thousand steps down
	half=7.0
	ground=1000*D.STEP_H
	goal=46.0
	var low:=goal+1000*D.STEP_X
	finish=low+150.0
	walls_high=ground+60.0
	box(Vector3((back+goal)*0.5,ground-0.4,0),Vector3(goal-back,0.8,half*2+1.4),concrete)
	shape(Form.BOX,Kind.FIXED,Vector3((back+goal)*0.5,ground-0.4,0),Vector3((goal-back)*0.5,0.4,half+1.0),1.0)
	curbs(back,goal,ground)
	street(low,finish)
	fence(back,finish)
	end_wall(back,ground,"",1.0)
	far_wall()
	gate(6.0,"1 000 TA ZINA",ground)
	shape(Form.STAIRS,Kind.FIXED,Vector3(goal-8.0,0.0,0),Vector3(1000,0,half+1.0),0.7)
	var slope:=atan2(D.STEP_H,D.STEP_X)
	for i in 1000:
		var y:float=(999-i)*D.STEP_H
		var x:=goal+(i+0.5)*D.STEP_X
		box(Vector3(x,y-0.4,0),Vector3(D.STEP_X,0.8,half*2+1.2),concrete)
		if i%10==0:box(Vector3(x,y+0.005,0),Vector3(0.1,0.012,half*2),yellow)
	for i in 68:
		for side in [-1,1]:
			var p:=Vector3(goal+(i+0.5)*10*D.STEP_X,ground-(i+0.5)*10*D.STEP_H+0.5,side*(half+0.3))
			box(p,Vector3(10*D.STEP_X/cos(slope)+0.05,1.1,0.4),concrete,null,-slope)
			box(p+Vector3.UP*0.58,Vector3(10*D.STEP_X/cos(slope)+0.05,0.08,0.44),orange,null,-slope)
	for i in 3:box(Vector3(goal-8.0-i*18.0,ground*0.5-0.8,0),Vector3(0.9,ground-1.6,half*1.7),concrete)
	seat(0,0,ground)
	unit="zina"

func _test_9()->void:   # hammers across the road
	goal=run_up()
	half=7.3
	finish=goal+190.0
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall()
	gate(6.0,"BOLG‘ALAR")
	boards(goal)
	seat()
	for i in 6:
		var x:=goal+i*22.0
		for z in [-half+0.1,half-0.1]:box(Vector3(x,3.75,z),Vector3(0.42,7.5,0.42),steel)
		box(Vector3(x,7.45,0),Vector3(0.52,0.62,half*2),orange)
		var pend:=node(Vector3(x,7.2,0))
		hammers.append(pend)
		drum(Vector3(0,-3.0,0),0.14,6,bright,pend)
		drum(Vector3(0,-6.25,0),1.03,2.75,steel,pend,PI/2)
		for side in [-1,1]:
			drum(Vector3(0,-6.25,1.41*side),0.73,0.12,rubber,pend,PI/2)
			drum(Vector3(0,-6.25,1.49*side),0.32,0.11,bright,pend,PI/2)
		for z in [-1.1,1.1]:drum(Vector3(0,-6.25,z),1.08,0.24,yellow,pend,PI/2)
		var id:=shape(Form.CYL,Kind.DRIVEN,_bob(x,_swing(i,0.0)),Vector3(1.05,1.42,1.05),0.35,{q=Quaternion(Vector3.RIGHT,_swing(i,0.0)+PI/2)})
		if i==0:ids.first=id
	unit="ta bolg‘a"

static func _swing(i:int,t:float)->float:return -1.02*sin(2.45*t+i*1.92)
static func _bob(x:float,a:float)->Vector3:return Vector3(x,7.2-6.25*cos(a),-6.25*sin(a))

func _test_10()->void:   # the wave behind: its speed is the one that was set, and it does not wait for anybody
	back=-50.0
	goal=600.0
	finish=760.0
	street(back,finish)
	fence(back,finish)
	far_wall("MARRA")
	gate(6.0,"SUNAMI")
	gate(goal,"QUTQARUV  CHIZIG‘I")
	for k in range(1,int(goal/100.0)):
		for side in [-1,1]:
			box(Vector3(k*100.0,2.1,side*(half+0.16)),Vector3(0.08,1.0,1.9),steel)
			letters(Vector3(k*100.0-0.06,2.1,side*(half+0.16)),"%d m"%(k*100),0.5,-PI/2)
	seat()
	_sea()
	unit="m"

const SEA:=8.0                      # m, how high the water stands behind its front
const LEAD:=95.0                    # m, how far behind the car the wave is when it drives off
var drowned:=false                  # water in the engine: it has stopped
var wet_for:=0.0
var drown_at:=-1.0
var rescued:=-1.0                   # s the car took to the line, below zero: has not reached it
var set_off:=-1.0
## The wave: its outline is laid out by the shader the way the solver lifts things.
func _sea()->void:
	rig=node()
	storm=ShaderMaterial.new()
	storm.shader=preload("res://lab/live_wave.gdshader")
	storm.set_shader_parameter("slopes",Zone.tex("sea_slope"))
	storm.set_shader_parameter("lace",Zone.tex("sea_foam"))
	storm.set_shader_parameter("pano",Zone.tex("sky"))
	storm.set_shader_parameter("tall",SEA)
	storm.set_shader_parameter("to_sun",Zone.TO_SUN.normalized())
	var sheet:=PlaneMesh.new()
	sheet.subdivide_width=149
	sheet.subdivide_depth=109
	var wave:=piece(sheet,Vector3.ZERO,storm,rig)
	wave.custom_aabb=AABB(Vector3(-170,-3,-106),Vector3(184,20,212))
	wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam=ShaderMaterial.new()
	foam.shader=preload("res://lab/live_spray.gdshader")
	foam.set_shader_parameter("lace",Zone.tex("sea_foam"))
	foam.set_shader_parameter("tall",SEA)
	var drops:=MultiMesh.new()
	drops.transform_format=MultiMesh.TRANSFORM_3D
	drops.mesh=QuadMesh.new()
	drops.instance_count=700
	for j in drops.instance_count:drops.set_instance_transform(j,Transform3D.IDENTITY)
	var spray:=MultiMeshInstance3D.new()
	spray.multimesh=drops
	spray.material_override=foam
	spray.custom_aabb=wave.custom_aabb
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(spray)
	# what it has torn along with it
	dust_rng.seed=4172
	var wood:=mat("7a5b3c",0.0,0.85)
	var bark:=mat("4d3a29",0.0,0.95)
	for j in 15:
		var thing:=node(Vector3.ZERO,rig)
		match j%5:
			0,1:box(Vector3.ZERO,Vector3(dust_rng.randf_range(2.0,4.2),0.06,0.24),wood,thing)
			2:drum(Vector3.ZERO,0.30,0.9,red if j%2 else industrial("2f5f8a",0.3,0.5),thing)
			3:
				var log_:=drum(Vector3.ZERO,0.17,dust_rng.randf_range(3.0,5.5),bark,thing)
				log_.rotation.z=PI/2
			4:box(Vector3.ZERO,Vector3(1.2,0.15,0.8),wood,thing)
		thing.set_meta("at",Vector3(-dust_rng.randf_range(3.0,42.0),dust_rng.randf_range(0.0,TAU),dust_rng.randf_range(-15.0,15.0)))
		wreck.append(thing)
var wreck:=[]                      # planks and barrels on the water

func _float_wreck(t:float)->void:
	for i in wreck.size():
		var o:Vector3=wreck[i].get_meta("at")
		var x:=-fposmod(-o.x+t*(0.35+0.05*(i%4)),46.0)-2.0
		var h:=SEA*clampf(-x/2.5,0.0,1.0)*clampf(1.05+x/90.0,0.25,1.0)
		wreck[i].position=Vector3(x,h-0.12+0.42*sin(t*1.7+o.y),o.z+1.2*sin(t*0.3+o.y))
		wreck[i].rotation=Vector3(0.35*sin(t*1.3+o.y*2.0),o.y+0.4*sin(t*0.4+i),0.45*sin(t*1.1+o.y))

## Something at p is being carried round the ring.
func riding(p:Vector3)->bool:
	if mode!=12 or p.y<1.5:return false
	var off:=Vector2(p.x-goal,p.y-RING).length()
	return off>RING-3.5 and off<RING+0.6

## How deep a point is under the water, m.
func under(p:Vector3)->float:
	if mode!=10 or p.x>eye_of.x:return 0.0
	var behind:=eye_of.x-p.x
	return SEA*clampf(behind/2.5,0.0,1.0)*clampf(1.05-behind/90.0,0.25,1.0)-p.y

var murk:Environment               # what is seen with the eye under water
func _through_water()->void:
	var deep:=under(cam.global_position)>0.0
	if deep and murk==null:
		for n in get_children():
			if n is WorldEnvironment:murk=n.environment.duplicate()
		murk.fog_enabled=true
		murk.fog_light_color=Color("2c4a43")
		murk.fog_light_energy=0.6
		murk.fog_density=0.13
		murk.fog_sky_affect=1.0
		murk.fog_sun_scatter=0.0
		murk.fog_aerial_perspective=0.0
	cam.environment=murk if deep else null

const ROW_OF:=8                     # magnets over the road, and how much stronger each is than the one before (meet.cpp has the same)
const ROW_UP:=1.40
const APART:=40.0                   # m
const PULL:=62.0                    # kN the first one holds what hangs on it with
const FACE_Y:=5.3                   # m over the road
var held_by:=-1                     # the magnet that has caught the car
var held_for:=0.0
var lamps:=[]                       # per magnet: its ring of light
func _test_11()->void:   # a row of magnets, each stronger than the last: the light car is lifted off the road, the heavy and the fast one gets through
	goal=clampf(70.0+0.9*top*3.6,110.0,900.0)
	finish=goal+ROW_OF*APART+45.0
	street(back,finish)
	fence(back,finish)
	far_wall("8   /   8")
	gate(6.0,"ELEKTROMAGNIT")
	boards(goal)
	seat()
	arrows(14,goal-8)
	for k in ROW_OF:_hanger(goal+k*APART,k)
	unit="ta magnit"

func _hanger(x:float,k:int)->void:   # a beam across the road with a lifting magnet under it
	var tall:=8.6
	for side in [-1,1]:
		var z:float=side*(half-0.9)
		box(Vector3(x,0.16,z),Vector3(2.2,0.32,1.4),concrete)
		for dx in [-0.62,0.62]:
			box(Vector3(x+dx,tall*0.5,z),Vector3(0.24,tall,0.34),steel)
		for n in 6:beam(Vector3(x,0.95+n*1.4,z),Vector3(1.75,0.10,0.10),bright,0.0 if n%2 else 0.0)
		for n in 5:box(Vector3(x-0.64,0.5+n*0.30,z-side*0.18),Vector3(0.26,0.15,0.36),orange if n%2 else rubber)
		shape(Form.BOX,Kind.FIXED,Vector3(x,tall*0.5,z),Vector3(0.75,tall*0.5,0.30),0.4)
	box(Vector3(x-0.5,tall,0),Vector3(0.28,0.75,half*2-1.4),steel)
	box(Vector3(x+0.5,tall,0),Vector3(0.28,0.75,half*2-1.4),steel)
	box(Vector3(x,tall+0.1,0),Vector3(1.5,0.5,1.5),orange)
	# the magnet itself: a wound pot with a bright face, on four chains
	var body:=industrial(["4b6a4c","4f6b57","54646e","5b6472","7a6a3c","86562f","8c3f2c","7d2a28"][k],0.5,0.55)
	for dx in [-0.9,0.9]:
		for dz in [-0.9,0.9]:box(Vector3(x+dx*0.8,(tall+FACE_Y+0.9)*0.5,dz*0.8),Vector3(0.07,tall-FACE_Y-0.9,0.07),bright)
	drum(Vector3(x,FACE_Y+0.55,0),1.75,0.75,body)
	drum(Vector3(x,FACE_Y+0.98,0),1.25,0.16,steel)
	drum(Vector3(x,FACE_Y+0.10,0),1.92,0.20,steel)
	drum(Vector3(x,FACE_Y-0.015,0),1.62,0.05,bright)
	for n in 10:drum(Vector3(x+1.80*cos(n*TAU/10.0),FACE_Y+0.24,1.80*sin(n*TAU/10.0)),0.07,0.12,bright)
	var ring:=TorusMesh.new()
	ring.inner_radius=1.70
	ring.outer_radius=1.84
	ring.rings=40
	ring.ring_segments=8
	var glow:=mat("54c8ff",0.0,0.4,2.6).duplicate() as StandardMaterial3D
	var lamp:=piece(ring,Vector3(x,FACE_Y-0.03,0),glow)
	lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.append(glow)
	shape(Form.CYL,Kind.FIXED,Vector3(x,FACE_Y+0.5,0),Vector3(1.9,0.5,1.9),0.8)
	# the board: number and pull
	var tons:=PULL*pow(ROW_UP,k)/9.80665
	box(Vector3(x-0.72,tall+1.05,0),Vector3(0.12,1.5,5.6),steel)
	letters(Vector3(x-0.80,tall+1.30,0),"%d-MAGNIT"%(k+1),0.66,-PI/2,GOLD_PAINT)
	letters(Vector3(x-0.80,tall+0.66,0),"%.0f TONNA"%tons,0.50,-PI/2)
	# scrap that hangs on it already
	dust_rng.seed=900+k
	for n in 5+k:
		var a:=dust_rng.randf()*TAU
		var r:=dust_rng.randf_range(0.3,1.5)
		var lath:=BoxMesh.new()
		lath.size=Vector3(dust_rng.randf_range(0.10,0.55),dust_rng.randf_range(0.03,0.10),dust_rng.randf_range(0.05,0.16))
		var bit:=piece(lath,Vector3(x+r*cos(a),FACE_Y-0.10-dust_rng.randf()*0.10,r*sin(a)),bright if n%3==0 else steel)
		bit.rotation=Vector3(dust_rng.randf_range(-0.5,0.5),a,dust_rng.randf_range(-0.7,0.7))
	for n in 4:box(Vector3(x-1.5+n*1.0,0.011,0),Vector3(0.34,0.012,3.4),yellow)
	stands.append(Vector3(x-9.0,1.7,6.3))

func _test_12()->void:   # once around
	goal=run_up() if not test.get("own",false) else clampf(40.0+1.25*top*3.6,120.0,900.0)
	finish=goal+190.0
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall()
	gate(6.0,"360°  HALQA")
	boards(goal)
	var z0:=-LOOP_SHIFT*0.5
	seat(0,z0)
	arrows(14,goal-14,z0)
	ids.loop=shape(Form.LOOP,Kind.FIXED,Vector3(goal,RING,0),Vector3(RING,3.9,LOOP_SHIFT),1.0)
	var n:=160
	for i in n:
		var f:=(i+0.5)/n
		var a:=f*TAU
		var c:=Vector3(goal,RING,LOOP_SHIFT*(f-0.5))+Vector3(sin(a),-cos(a),0)*(RING+0.2)
		box(c,Vector3(TAU*(RING+0.4)/n+0.02,0.40,7.8),road,null,a)
		for side in [-1,1]:box(c+Vector3(0,0,side*3.95),Vector3(TAU*(RING+0.45)/n+0.03,0.52,0.24),orange if i%6 else white,null,a)
		if i%4==0:
			for side in [-1,1]:
				box(c+Vector3(0,0,3.6*side),Vector3(2.9,0.33,0.32),steel,null,a)
				if i in [20,36,124,140]:
					var t:=c+Vector3(0,-0.2,4.25*side)
					box(Vector3(t.x,t.y/2,t.z),Vector3(0.42,t.y,0.42),steel)
	unit="km/soat"

func _slope(x:float,run:float,rise:float,m:Material,mu:float,wide:float)->void:
	var a:=atan(rise/run)
	var mid:=Vector3(x+run*0.5,rise*0.5,0)+Vector3(sin(a),-cos(a),0)*0.21
	var long:=Vector2(run,rise).length()
	box(mid,Vector3(long,0.42,wide*2),m,null,a)
	shape(Form.BOX,Kind.FIXED,mid+Vector3(sin(a),-cos(a),0)*0.6,Vector3(long*0.5,0.81,wide+0.6),mu,{q=Quaternion(Vector3.BACK,a)})
	for z in [-wide-0.1,wide+0.1]:box(mid+Vector3(0,0.45,z),Vector3(long,0.9,0.3),yellow,null,a)
	# its foot is rounded, so that a low nose does not dig in
	var bow:=clampf(top*top/44.0,22.0,72.0)
	var n:=maxi(3,ceili(a/0.055))
	var foot:=bow*a/n
	var end:=Vector2.ZERO
	for k in n:end+=Vector2.from_angle(a*(k+0.5)/n)*foot
	var from:=Vector2(x+end.y*run/rise-end.x,0)
	for k in n:
		var b:=a*(k+0.5)/n
		var c:=from+Vector2.from_angle(b)*foot*0.5
		from+=Vector2.from_angle(b)*foot
		var under:=Vector3(sin(b),-cos(b),0)
		box(Vector3(c.x,c.y,0)+under*0.2,Vector3(foot+0.02,0.4,wide*2),m,null,b)
		shape(Form.BOX,Kind.FIXED,Vector3(c.x,c.y,0)+under*0.8,Vector3(foot*0.5+0.01,0.8,wide+0.6),mu,{q=Quaternion(Vector3.BACK,b)})
	for j in range(1,int(run/4)):
		if j*4*rise/run>0.7:box(Vector3(x+j*4,j*2*rise/run-0.3,0),Vector3(0.22,j*4*rise/run-0.6,wide*1.8),steel)

func _test_13()->void:   # up the ramp, on rockets
	goal=run_up(40.0) if mode==17 else run_up()
	var run:=22.0
	var rise:=run*D.RAMP
	var a:=atan(D.RAMP)
	var reach:=top*top*sin(2*a)/gravity
	finish=clampf(goal+run+reach*1.7+160.0,goal+260.0,1580.0)
	walls_high=60.0+top*top*sin(a)*sin(a)/(2*gravity)*1.3
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall()
	gate(6.0,"RAKETA SAKRASHI" if mode==13 else D.WORLDS[test.world].to_upper())
	boards(goal)
	arrows(14,goal-14)
	seat()
	_slope(goal,run,rise,road,1.0,4.2)
	block(Vector3(goal+run+0.35,rise*0.5-0.1,0),Vector3(0.7,rise-0.2,8.4),concrete)
	for k in range(1,16):
		var x:=goal+run+k*25.0
		if x>finish-20:break
		for side in [-1,1]:letters(Vector3(x,0.7,side*(half+0.02)),"%d"%(k*25),0.5,0.0 if side<0 else PI,Color("f6f4dc"),180.0)
		box(Vector3(x,0.011,0),Vector3(0.12,0.012,half*2-1.2),white)
	unit="m"

func _test_17()->void:_test_13()

func _test_14()->void:   # an icy pass
	half=8.0
	goal=run_up(-150.0)
	var run:=210.0
	var rise:=run*D.SLOPE
	var peak:=goal+run
	finish=peak+130.0
	walls_high=rise+60.0
	street(back,40.0)
	street(40.0,goal,0.0,frost,ice)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	gate(6.0,"MUZLI DOVON")
	boards(goal)
	seat()
	_slope(goal,run,rise,frost,ice,half)
	box(Vector3((peak+finish)*0.5,rise-0.3,0),Vector3(finish-peak,0.6,half*2+1.4),frost)
	shape(Form.BOX,Kind.FIXED,Vector3((peak+finish)*0.5,rise-0.8,0),Vector3((finish-peak)*0.5,0.8,half+1.0),ice)
	curbs(peak,finish,rise)
	ground=rise
	far_wall("DOVON")
	ground=0.0
	for i in 12:box(Vector3(peak+6+i*10,rise*0.5-0.6,0),Vector3(0.9,rise-1.2,half*1.7),concrete)
	for k in range(1,5):
		var x:=goal+k*run/5.0
		for side in [-1,1]:letters(Vector3(x,(x-goal)*D.SLOPE+1.6,side*(half-0.1)),"%d m"%roundi((x-goal)*D.SLOPE),0.6,0.0 if side<0 else PI)
	unit="m"

func _test_15()->void:   # braking on ice
	goal=run_up(-60.0)
	finish=goal+170.0
	street(back,goal-12.0)
	street(goal-12.0,finish,0.0,frost,ice)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall()
	gate(6.0,"MUZDA TORMOZ")
	gate(goal,"TORMOZ")
	boards(goal)
	seat()
	for k in range(1,17):
		for side in [-1,1]:letters(Vector3(goal+k*10.0,0.75,side*(half+0.02)),"%d"%(k*10),0.42,0.0 if side<0 else PI,Color("f6f4dc"),120.0)
	unit="m"

func _test_16()->void:   # a wheel from a giant's lorry
	back=-110.0
	goal=700.0
	finish=820.0
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall("MARRA")
	gate(6.0,"GIGANT G‘ILDIRAK")
	gate(goal,"MARRA")
	seat()
	rig=node(Vector3(-62,5.33,0))
	var tyre:Node3D=preload("res://assets/props/old_tyre.glb").instantiate()
	rig.add_child(tyre)
	tyre.scale=Vector3(17.76,17.76,32.76)
	drum(Vector3.ZERO,3.04,4.48,steel,rig,PI/2)
	for side in [-1,1]:
		drum(Vector3(0,0,side*2.23),3.13,0.16,bright,rig,PI/2)
		drum(Vector3(0,0,side*2.33),2.89,0.07,steel,rig,PI/2)
		drum(Vector3(0,0,side*2.39),1.41,0.18,orange,rig,PI/2)
		drum(Vector3(0,0,side*2.5),0.72,0.31,steel,rig,PI/2)
		for j in 12:drum(Vector3(cos(j*PI/6),sin(j*PI/6),0)*2.17+Vector3(0,0,side*2.38),0.37,0.045,rubber,rig,PI/2)
	ids.wheel=shape(Form.CYL,Kind.SLIDER,rig.position,Vector3(5.33,2.3,5.33),0.8,{q=Quaternion(Vector3.RIGHT,PI/2),axis=Vector3.UP,m=26000.0,hold=-26000.0*9.81,rate=-30.0,least=0.0})
	follow[ids.wheel]=[rig,rig.transform,Vector3.ZERO,Quaternion(Vector3.RIGHT,-PI/2)]
	unit="m"

func _test_18()->void:   # the whirlwind
	back=-24.0
	goal=230.0
	finish=600.0
	walls_high=120.0
	street(back,finish)
	# (v163: the car used to be beaten to rags against walls nobody sees; now it flies over the rail and comes down in the field)
	fence(back,finish,-1.0,0.6)
	for side in [-1,1]:
		shape(Form.BOX,Kind.FIXED,Vector3((back+finish)*0.5,-1.06,side*(half+26.5)),Vector3((finish-back)*0.5+20.0,1.0,25.5),0.7)
		_hills(side)
		shape(Form.BOX,Kind.FIXED,Vector3((back+finish)*0.5,60.0,side*(half+52.0)),Vector3((finish-back)*0.5+20.0,62.0,1.0),0.35)
	end_wall(back,0.0,"",1.0)
	far_wall("MARRA")
	gate(6.0,"TORNADO")
	seat()
	fx=FX.new()
	add_child(fx)
	_whirl()
	unit="m"

const TRUNK:=57.0                   # m, the whirlwind from the ground to the cloud
var skins:Array[ShaderMaterial]=[]
## The slopes beside the road as slabs laid on them, so that what the whirl throws there comes to rest on the grass.
func _hills(side:float)->void:
	const L:=14.0
	const W:=10.0
	for i in range(-5,10):
		for j in 5:
			var c:=Vector2(goal+(i+0.5)*L,side*(half+2.0+(j+0.5)*W))
			var h:=[]
			for q in [[-1,-1],[1,-1],[1,1],[-1,1],[0,0]]:h.append(maxf(-0.06,Zone.rise(c.x+q[0]*L*0.5,c.y+q[1]*W*0.5,solids)))
			if h.max()<0.15:continue
			var along:=Vector3(L,(h[1]+h[2]-h[0]-h[3])*0.5,0)
			var over:=Vector3(0,(h[2]+h[3]-h[0]-h[1])*0.5,W)
			var up:=over.cross(along).normalized()
			var b:=Basis(along.normalized(),up,along.normalized().cross(up))
			var mid:float=(h[0]+h[1]+h[2]+h[3])*0.125+h[4]*0.5
			shape(Form.BOX,Kind.FIXED,Vector3(c.x,mid,c.y)-up*1.5,Vector3(along.length()*0.5+0.4,1.5,over.length()*0.5+0.4),0.7,{q=b.get_rotation_quaternion()})
var solids:={}

## The whirlwind: three skins of dust one inside the other, each turning at its own pace, and the dust it lifts off the road.
func _whirl()->void:
	rig=node()
	for k in 3:
		var m:=ShaderMaterial.new()
		m.shader=preload("res://lab/live_funnel.gdshader")
		m.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
		m.set_shader_parameter("spin",[0.62,0.40,0.26][k])
		m.set_shader_parameter("seed",k*0.37)
		m.set_shader_parameter("dense",[0.95,0.72,0.50][k])
		m.set_shader_parameter("reach",TRUNK)
		skins.append(m)
		var cone:=CylinderMesh.new()
		cone.bottom_radius=[1.5,2.6,4.4][k]
		cone.top_radius=[10.0,13.5,17.0][k]
		cone.height=TRUNK
		cone.rings=44
		cone.radial_segments=40
		cone.cap_bottom=false
		cone.cap_top=false
		var skin:=piece(cone,Vector3(0,TRUNK*0.5-0.4,0),m,rig)
		skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skin.sorting_offset=-k*2.0
		skin.extra_cull_margin=8.0
	storm=skins[0]
	foam=fx.plume(Color("4d443b"),Color("a89c8b"))
	foam.set_shader_parameter("alpha_scale",0.62)
	foam.set_shader_parameter("floor_y",0.0)
	dust_rng.seed=4172
	var quad:=QuadMesh.new()
	for j in 70:
		var puff:=piece(quad,Vector3.ZERO,foam,rig)
		puff.scale=Vector3.ONE*(dust_rng.randf_range(3.2,7.5) if j%2 else dust_rng.randf_range(1.4,4.0))
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.append(puff)

## The still things of the place seen in the paint of the car.
## The motorway of the video: a plate throws the car to a chosen speed, through a toll gate, under a hammer as tall as a
## house and between two crushers. course: 0 the hammer keeps its own time, 1 it waits for the car, 2 the hammer alone,
## 3 the crushers alone, 4 an open road.
const HANG:=Vector2(21.1,19.8)     # m: how high the hammer hangs, and how far below that its head is
const SWING:=1.2                   # rad to either side
const HUBS:=4.35                   # m the crushers stand from the middle of the road
const REACH:=4.1                   # m from a hub to the middle of a block
const CRUSH:=120.0                 # m from the hammer to the crushers
const TOLL:=95.0
var swing_at:=0.9                  # where the hammer and the crushers are in their turn, and how fast they go
var swing_rate:=1.25
var spin_at:=0.0
var acted:=0.0
var measured:Label3D
func _test_19()->void:
	goal=230.0
	finish=goal+330.0
	street(back,finish)
	fence(back,finish)
	end_wall(back,0.0,"",1.0)
	far_wall()
	seat()
	lay_plate(0,Vector3(15,0,0))
	var course:int=test.get("course",0)
	Zone.machine("toll",Vector3(TOLL,0,0),self)
	for z in [-6.6,-2.6,2.6,6.6]:
		Zone.machine("booth",Vector3(TOLL,0,z),self)
		shape(Form.BOX,Kind.FIXED,Vector3(TOLL,0.12,z),Vector3(5.0,0.12,0.42),0.7)
		shape(Form.BOX,Kind.FIXED,Vector3(TOLL-4.0,0.7,z),Vector3(0.95,0.5,0.38),0.5)
		shape(Form.BOX,Kind.FIXED,Vector3(TOLL,1.5,z),Vector3(1.4,1.26,0.40),0.5)
	measured=letters(Vector3(TOLL-1.80,7.2,0),"QIROL   TEST",0.62,-PI/2,Color("ffb52e"),500.0)
	stands=[TOLL]
	if course<3:
		Zone.machine("gantry",Vector3(goal,0,0),self)
		hammers.append(Zone.machine("hammer",Vector3(goal,HANG.x,0),self))
		ids.head=shape(Form.CYL,Kind.DRIVEN,_head(0.0),Vector3(0.98,2.38,0.98),0.35,{q=Quaternion(Vector3.RIGHT,PI/2)})
		ids.shaft=shape(Form.BOX,Kind.DRIVEN,_head(0.0),Vector3(0.27,5.0,0.27),0.35)
		stands.append(goal)
	if course in [0,1,3]:
		for side in [-1,1]:
			var hub:=Vector3(goal+CRUSH,0,side*HUBS)
			Zone.machine("hub",hub,self)
			shape(Form.CYL,Kind.FIXED,hub+Vector3(0,1.75,0),Vector3(0.80,1.75,0.80),0.4)
			rotor.append(Zone.machine("crusher",hub,self))
			for k in 4:
				var id:=shape(Form.BOX,Kind.DRIVEN,hub+Vector3(REACH,1.14,0),Vector3(0.90,0.82,0.95),0.45)
				shape(Form.BOX,Kind.DRIVEN,hub+Vector3(2.0,1.12,0),Vector3(1.3,0.33,0.42),0.45)
				if side<0 and k==0:ids.first=id
		stands.append(goal+CRUSH)
	unit="ta to‘siq"

static func _head(a:float,r:=HANG.y)->Vector3:return Vector3(0,HANG.x-r*cos(a),-r*sin(a))

func _motorway(p:Vector3,v:Vector3,dt:float,t:float)->void:
	swing_at+=swing_rate*(t-acted)
	spin_at+=2.3*(t-acted)
	acted=t
	var course:int=test.get("course",0)
	var passed:=0
	if p.x>TOLL+5.0:passed+=1
	if measured and p.x>TOLL-30.0 and p.x<TOLL+2.0:measured.text="%d km/soat"%roundi(v.length()*3.6)
	if ids.has("head"):
		swing_rate=1.25
		var ahead:=goal-p.x
		if course in [1,2] and ahead>1.0 and v.x>4.0 and kick[0]<=0.0:      # it comes down when the car is there
			var need:=ahead/v.x
			var n:=roundf((swing_at+1.25*need)/PI)
			swing_rate=clampf((n*PI-swing_at)/need,0.5,2.2)
		var a:=-SWING*sin(swing_at)
		var b:=-SWING*sin(swing_at+swing_rate*dt)
		var by:=maxf(dt,1e-4)
		for row in [[ids.head,HANG.y,PI/2],[ids.shaft,HANG.y-6.2,0.0]]:
			var c:=_head(a,row[1])
			tell_v(row[0],Set.PLACE,c+Vector3(goal,0,0))
			tell_v(row[0],Set.V,(_head(b,row[1])-c)/by)
			tell_v(row[0],Set.W,Vector3((b-a)/by,0,0))
			var q:=Quaternion(Vector3.RIGHT,a+row[2])
			tell(row[0],Set.TURN,q.x,q.y,q.z,q.w)
		if signf(a)!=signf(b) and absf(ahead)<70.0:noises.append(["air",0.34*(1.0-absf(ahead)/80.0),0.42])
		if p.x>goal+4.0:passed+=1
	if ids.has("first"):
		var id:int=ids.first
		for side in [-1,1]:
			var w:float=side*2.3
			for k in 4:
				var g:=_spin(side)+k*PI*0.5
				var out:=Vector3(cos(g),0,-sin(g))
				var q:=Quaternion(Vector3.UP,g)
				for r in [[REACH,1.14],[2.0,1.12]]:
					tell_v(id,Set.PLACE,Vector3(goal+CRUSH,r[1],side*HUBS)+out*r[0])
					tell_v(id,Set.V,Vector3(0,w,0).cross(out*r[0]))
					tell_v(id,Set.W,Vector3(0,w,0))
					tell(id,Set.TURN,q.x,q.y,q.z,q.w)
					id+=1
			id+=1      # (the other hub)
		if p.x>goal+CRUSH+7.0:passed+=1
	result=maxf(result,passed)
	note="W — plitaga chiqing    ·    Z / X  tezlik    ·    B  plitani mashina oldiga qo‘yish" if t<1.0 or (kicked[0]<0.0 and p.x<14.0 and v.length()<15.0) else ""
	gauge_text="Plita  %d km/soat"%roundi(plate_v*3.6)

func _spin(side:int,more:=0.0)->float:return side*(spin_at+more)+(PI*0.25 if side>0 else 0.0)

## Where the standing camera waits for a car at x.
func stand_at(x:float)->float:
	for s in stands:
		if x<s+22.0:return s
	return goal

func _probe()->void:
	if not mode in [1,2,3,6,9,11]:return
	var probe:=ReflectionProbe.new()
	probe.update_mode=ReflectionProbe.UPDATE_ONCE
	probe.cull_mask=1
	probe.size=Vector3(30,9,half*2+2)
	probe.position=Vector3(goal-11.0 if mode in [1,9] else goal,1.25,0)
	probe.origin_offset=Vector3(6.7 if mode in [1,9] else -5.0,0.2,0)
	probe.box_projection=true
	probe.max_distance=70
	probe.ambient_mode=ReflectionProbe.AMBIENT_DISABLED      # (its own light would lay a dark square on the road)
	probe.intensity=1.12
	add_child(probe)

func _rockets()->void:
	if rocket<2.5 and mode!=13:return
	var car:=cars[0]
	for z in [-0.56,0.56]:
		var cone:=CylinderMesh.new()
		cone.top_radius=0.17
		cone.bottom_radius=0.02
		cone.height=2.2
		var flame:=piece(cone,Vector3(-car.net[5]*0.5-1.1,0.5,z),mat("ff993e",0.0,0.5,3.0),car.pivot)
		flame.rotation.z=-PI/2
		flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flames.append(flame)

## For the checks: the car stands this far before the goal and already has this speed, m/s.
func start_near(before:float,v:float)->void:
	for call in calls:
		if call[0]!=Solver.CAR:continue
		var row:PackedFloat32Array=call[1]
		row[0]=goal-before
		row[4]=v
		call[1]=row
		return

# ------------------------------------------------------------------------------------------------ starting, and every step
func restart(serial:int)->void:
	solver.run(Solver.CLEAR,PackedFloat32Array([gravity,serial]),Solver.NO_INTS)
	for c in calls:solver.run(c[0],c[1],c[2])
	phase=0
	clock=0.0
	level=0.0
	broken=0
	breached_walls.clear()
	train_impacts.clear()
	result=0.0
	note=""
	gauge_text=""
	awake.fill(0)
	kick=[0.0,0.0]
	kicked=[-1.0,-1.0]
	thrown=[false,false]
	noises.clear()
	swing_at=0.9
	swing_rate=1.25
	spin_at=0.0
	acted=0.0
	if measured:measured.text="QIROL   TEST"
	held=mode==4 and test.fall>0
	hoist_elapsed=0.0
	hoist_release_requested=false
	press_rolls.clear()
	press_native.clear()
	press_tyre_peak=PackedFloat32Array([0,0,0,0])
	press_rim_peak=PackedFloat32Array([0,0,0,0])
	press_jam=PackedFloat32Array([0,0,0,0])
	press_jam_still=PackedFloat32Array([0,0,0,0])
	press_jam_settled=PackedFloat32Array([0,0,0,0])
	press_prev_centres.clear()
	press_jam_turn.resize(16)
	press_jam_turn.fill(0.0)
	for k in 4:press_jam_turn[4*k+3]=1.0
	if hoist:hoist.lower.clear()
	orders_i.clear()
	orders_f.clear()
	field.clear()
	if mode==0:
		for i in 500:
			var c:Vector3=follow[ids.first+i][2]
			chunks.set_instance_transform(i,Transform3D(Basis.IDENTITY,c))
		for l in tags:l.show()
	for id in follow:
		var f:Array=follow[id]
		if f[0] is Node3D:
			f[0].transform=f[1]
			f[0].visible=true
	if bellows:bellows.scale.x=1.0
	belt_way=0.0
	eye_of=Vector3(-LEAD if mode==10 else goal,0,0)
	drowned=false
	wet_for=0.0
	rescued=-1.0
	set_off=-1.0
	held_by=-1
	held_for=0.0

func next(p:int)->void:
	phase=p
	clock=0.0

## The native obstacle event carries its shape id. Five independent panels form
## one numbered wall, so a wide vehicle must not score multiple walls at once.
func obstacle_broken(id:int)->void:
	if mode!=0:return
	var first:int=ids.first
	if id<first or id>=first+500:return
	var wall:=floori(float(id-first)/5.0)
	if breached_walls.has(wall):return
	breached_walls[wall]=true
	broken=breached_walls.size()
	result=broken

## What the machines do during the coming dt seconds of the solver's time. s: the main car's state.
func act(s:PackedFloat32Array,dt:float,t:float)->void:
	orders_i.clear()
	orders_f.clear()
	clock+=dt
	var p:=Vector3(s[1],s[2],s[3])
	var v:=Vector3(s[8],s[9],s[10])
	var going:=v.length()
	_launch(s,dt)
	match mode:
		0:
			for i in 500:
				if awake[i]:continue
				var c:Vector3=follow[ids.first+i][2]
				if c.x>p.x-6.0 and c.x<p.x+14.0+going*0.12:
					awake[i]=1
					tell(ids.first+i,Set.KIND,Kind.SLIDER)
			result=broken
		2:
			var on:=p.x>goal and p.x<goal+120.0 and absf(p.z)<3.6 and p.y<1.5
			level=move_toward(level,top,12.0*dt)
			belt_way+=level*dt
			tell(ids.belt,Set.BELT,-level)
			if on:result=maxf(result,(v.x+level)*3.6)
			note="Gazni qo‘yib yubormang — lenta orqaga tortyapti" if on else ("Lentaga chiqing" if p.x<goal and result<1.0 else "")
			gauge_text="Lenta  %d km/soat"%roundi(level*3.6)
		3:
			_press(p,going)
			if phase in [1,2]:result=maxf(result,s[15]/1000.0)      # what the body stood up to
		4:
			if held:
				var direction:="Kran ko‘taryapti" if hoist_travel>=0.0 else "Kran tushiryapti"
				note=("%s · %.1f / %d m"%[direction,hoist_height_now(),int(test.height)]) if hoist_elapsed<hoist_duration else "W — zanjirlarni bo‘shatish"
			elif ground>1.0 and p.x<goal:note="Chetidan sakrang"
			else:note=""
			result=maxf(result,-v.y*3.6)
		5:
			if phase==0 and p.x>goal-4.0:next(1)
			if phase==1:
				for i in ids.n:
					var a:float=clock-1.0-i*6.0/maxf(0.95*top,8.0)      # it falls as fast as the chosen speed
					if a>0.0 and a<4.5:
						tell_v(ids.first+i,Set.V,Vector3(0,-gravity*a,0))
						if a<dt*2.0:tell_v(ids.first+i,Set.W,Vector3(rng.randf_range(-0.2,0.2),0,-0.5))
					elif a>=4.5 and a<4.5+dt*2.0:
						tell_v(ids.first+i,Set.V,Vector3.ZERO)
						tell_v(ids.first+i,Set.W,Vector3.ZERO)
			if p.y>-3.0:result=maxf(result,clampf(p.x-goal,0.0,ids.n*6.0))
			note="Tez! Plitalar qulayapti" if phase==1 and clock<9.0 and p.y>-3.0 else ""
		6:
			note="Vallar orasiga kiring" if p.x<goal-6.0 else ""
			result=maxf(result,s[15]/1000.0)
		7:_train(s,p)
		8:
			if p.x>goal:result=maxf(result,clampf((p.x-goal)/D.STEP_X,0,1000))
		9:
			for i in 6:
				var a:=_swing(i,t)
				var b:=_swing(i,t+dt)
				var x:=goal+i*22.0
				var c:=_bob(x,a)
				tell_v(ids.first+i,Set.PLACE,c)
				var q:=Quaternion(Vector3.RIGHT,a+PI/2)
				tell(ids.first+i,Set.TURN,q.x,q.y,q.z,q.w)
				tell_v(ids.first+i,Set.V,(_bob(x,b)-c)/maxf(dt,1e-4))
				tell_v(ids.first+i,Set.W,Vector3((b-a)/maxf(dt,1e-4),0,0))
				if p.x>x+3.0:result=maxf(result,i+1)
		10:
			if phase==0 and (going>0.6 or clock>4.0):
				next(1)
				set_off=t
			var front:=eye_of.x
			level=top if phase>0 else 0.0
			front=minf(front+level*dt,finish-14.0)
			if front>=finish-14.0:level=0.0
			eye_of.x=front
			field=PackedFloat32Array([1,front,maxf(level,3.0),SEA,0,0])
			var deep:=under(p+Vector3(0,0.55,0))
			wet_for=wet_for+dt if deep>0.1 else 0.0
			if wet_for>0.35 and not drowned:
				drowned=true
				drown_at=t
			if not drowned:
				result=maxf(result,minf(p.x,goal))
				if p.x>=goal and rescued<0.0:rescued=t-set_off
			if phase==0:note="Gaz bering — to‘lqin kelyapti!"
			elif rescued>=0.0:note="QUTULDI!   %.1f s"%rescued
			elif drowned:note="To‘lqin yetib oldi:  %d m"%roundi(result)
			else:note="Qoching!  To‘lqin orqangizda  %d m"%roundi(maxf(0.0,p.x-front-1.5))
			gauge_text="To‘lqin  %d km/soat"%roundi(top*3.6)
		11:_magnet(p,v,dt)
		12:
			# the ring winds sideways, and what rides in it goes with it. level: the angle gone round so far
			var a:=atan2(p.x-goal,RING-p.y)
			var off:=Vector2(p.x-goal,p.y-RING).length()
			if level<=0.0:level=0.001 if p.x>goal-0.5 and p.x<goal+4.0 and p.y<2.0 and p.z<0.0 and v.x>0.0 else 0.0
			else:level+=wrapf(a-level,-PI,PI)
			if level<-0.05 or level>TAU+0.3 or off>RING+1.0:level=0.0 if p.z<0.0 else 7.0
			var along:=v.x*cos(a)+v.y*sin(a)
			field=PackedFloat32Array([4,along*LOOP_SHIFT/(TAU*RING) if level>0.0 and level<TAU else 0.0])
			if p.y>RING*1.7 and phase<2:next(2)
			if phase==0 and p.x<goal-30.0:note="Chap yo‘lakdan tekis kiring, tezlik %d km/soatdan kam bo‘lmasin"%(ceili(sqrt(5.0*gravity*RING)*0.36)*10)
			elif phase==2:note="Halqa o‘tildi!" if p.y<3.0 and p.x>goal else ""
			else:note=""
			if p.y>2.0:result=maxf(result,going*3.6)
		13,17:
			if p.x>goal+22.0:
				if phase==0:next(1)
				if phase==1:
					result=maxf(result,p.x-goal-22.0)
					if clock>0.7 and p.y<1.0:next(2)
			note="Shift — raketa" if mode==13 and p.x<goal else ""
		14:result=maxf(result,p.y)
		15:
			if p.x>goal and phase==0:next(1)
			if phase==1:
				result=p.x-goal
				note="S — tormoz! Muz ustida rul bilan ushlang"
				if going<0.25 or v.x<0.05:next(2)
			elif phase==2:note="To‘xtash yo‘li  %.1f m"%result
			else:note="Chiziqdan keyin tormoz bering"
		16:_giant(p,going,dt)
		18:
			var x:=goal+7.0*sin(t*0.23)
			var z:=1.6*sin(t*0.41)
			eye_of=Vector3(x,0,z)
			if phase==0 and p.x>goal-30.0:next(1)
			var blow:=1.0 if phase==0 else clampf((17.0-clock)/4.0,0.0,1.0)      # it takes the car, tosses it about and blows itself out
			field=PackedFloat32Array([2,x,z,GALE*blow,11.0,0])
			if t<1.0:level=p.y
			result=maxf(result,p.y-level)
			note="Girdob markazidan uzoqroq o‘ting" if p.x<x-40.0 else "Girdob so‘ndi" if blow<=0.0 else ""
	if mode==19:_motorway(p,v,dt,t)
	if mode in [6]:
		for side in [-1,1]:tell_v(ids["drum%d"%side],Set.W,Vector3(0,-side*minf(1.3,t*0.4),0))

func _press(p:Vector3,going:float)->void:
	var under:=absf(p.x-goal)<1.7
	match phase:
		0:
			note="Press ostida to‘xtang" if not under or going>CALM else ""
			if under and going<CALM and clock>0.4:next(1)
			elif not under or going>CALM:clock=0.0
		1:
			note="Press tushyapti"
			tell(ids.press,Set.HOLD,-2.6e6,0.75)
			if clock>7.0 or level>=0.999:next(2)
		2:
			tell(ids.press,Set.HOLD,-2.6e6,0.75)
			if clock>0.8:next(3)
		3:
			note=""
			tell(ids.press,Set.HOLD,-3e5,-1.0)
			if clock>5.0:next(4)
		4:
			tell(ids.press,Set.HOLD,-3e5,-0.6)
			note="Yana ezish uchun press ostida turing" if clock>3.0 else ""
			if not under or clock>9.0:next(0)

func _magnet(p:Vector3,v:Vector3,dt:float)->void:
	var k:=clampi(roundi((p.x-goal)/APART),0,ROW_OF-1)
	var away:=p.x-goal-k*APART
	var near_:=p.x>goal-8.0 and absf(away)<3.6
	var off:=0
	match phase:
		0,1:
			if p.x>goal-120.0 and phase==0:next(1)
			# caught: off the road and hanging, or held on the spot
			held_for=held_for+dt if near_ and p.y>1.9 and v.length()<6.0 else held_for+dt*0.5 if p.x>goal-12.0 and absf(away)<18.0 and v.length()<0.8 else 0.0
			if held_for>0.7:
				held_by=k
				result=k      # as many as it had behind it
				next(2)
			elif p.x>goal+5.0:result=maxf(result,clampi(floori((p.x-goal-5.0)/APART)+1,0,ROW_OF))
			if p.x<goal-8.0:note="Gaz bering! Birinchi magnit  %d m"%roundi(goal-p.x)
			elif result>=ROW_OF:note="Hamma magnitdan o‘tdi!"
			else:note="%d / %d"%[int(result),ROW_OF]
		2:
			note="%d-magnit tutib oldi!"%(held_by+1)
			if clock>2.6:next(3)
		3:
			off=held_by+1
			note="%d-magnit tutib oldi!"%(held_by+1)
	for i in lamps.size():
		var on:=i+1!=off
		var busy:=held_by==i and on
		(lamps[i] as StandardMaterial3D).emission_energy_multiplier=(5.5 if busy else 2.6) if on else 0.0
	field=PackedFloat32Array([5,goal,APART,FACE_Y,PULL,off])

## Count only measured hard-impact events at the locomotive's native collider
## while it is bearing collision force. An unrelated car/car crash scores
## nothing. A car can strike the train repeatedly but counts just once.
func train_impact(e:PackedFloat32Array,state:PackedFloat32Array)->void:
	var car_id:=int(e[9])
	if mode!=7 or car_id<0 or car_id>=cars.size() or e[8]<1.1 or train_impacts.has(car_id):return
	var from:=16+120*int(state[2])
	for i in int(state[3]):
		var at:=from+12*i
		if int(state[at])!=ids.train:continue
		if state[at+11]<100.0:return
		# Native shape center at the time of the impact (the locomotive moves -X).
		var c:=Vector3(state[at+1]+state[at+9]*maxf(0.0,state[1]-e[1]),state[at+2],state[at+3])
		var p:=Vector3(e[2],e[3],e[4])-c
		var h:=Vector3(26.0,1.9,1.5)+Vector3.ONE*0.25
		if absf(p.x)<=h.x and absf(p.y)<=h.y and absf(p.z)<=h.z:
			train_impacts[car_id]=true
			result=train_impacts.size()
		return

func _train(s:PackedFloat32Array,p:Vector3)->void:
	match phase:
		0:
			note="Poyezd ro‘paradan keladi — gaz bering"
			if Vector3(s[8],s[9],s[10]).length()>1.0 or clock>5.0:next(1)
		1:
			tell(ids.train,Set.HOLD,-1.9e6,top)
			note="Poyezd  %d m"%roundi(maxf(0.0,rig.position.x-p.x)) if rig.position.x>p.x+2.0 else ""
			if rig.position.x<-10.0:next(2)
		2:
			note=""
			tell(ids.train,Set.HOLD,-D.TRAIN_M*maxf(6.0,top*top/160.0),0.0)

func _giant(p:Vector3,going:float,dt:float)->void:
	if phase==0:
		note="Gaz bering — g‘ildirak kelyapti"
		if going>1.0 or clock>3.0:next(1)
		return
	var x:=rig.position.x
	var want:=0.0
	if x<finish-14.0:want=top      # it rolls as fast as was asked for and waits for nobody
	level=move_toward(level,want,(7.0 if want>0.0 else 9.0)*dt)
	if x>finish-7.0:level=0.0
	var aside:=clampf((p.z-rig.position.z)*0.6,-1.8,1.8) if p.x>x and level>1.0 else 0.0
	if absf(rig.position.z+aside)>half-2.6:aside=0.0
	tell_v(ids.wheel,Set.V,Vector3(level,0,aside))
	tell_v(ids.wheel,Set.W,Vector3(0,0,-level/5.33))
	if p.x<goal:result=maxf(result,p.x)
	note="Qoching!  %d m"%roundi(maxf(0,p.x-x-5.3)) if p.x>x and p.x<goal else ""

## One of the solver's rows [index, place, turn, on, speed, travel, touch] shown.
func show_mover(o:PackedFloat32Array,at:int)->void:
	var id:=int(o[at])
	if not follow.has(id):return
	var f:Array=follow[id]
	var place:=Vector3(o[at+1],o[at+2],o[at+3])
	var turn:=Quaternion(o[at+4],o[at+5],o[at+6],o[at+7]).normalized()
	var on:=o[at+8]>0.5
	if f[0] is MultiMesh:
		f[0].set_instance_transform(f[1],Transform3D(Basis(turn) if on else Basis.from_scale(Vector3.ONE*0.0001),place if on else Vector3(0,-80,0)))
		if int(f[1])%5==2:tags[int(f[1])/5].visible=on
		return
	var n:Node3D=f[0]
	if f.size()==2:
		if mode in [1,3]:n.position=f[1].origin+(Vector3(o[at+10],0,0) if mode==1 else Vector3(0,-o[at+10],0))
		else:n.transform=Transform3D(Basis(turn),place)
	elif f.size()==3:n.position=place+f[2]
	else:n.transform=Transform3D(Basis(turn*f[3]),place)
	n.visible=on
	if mode==1 and bellows:bellows.scale.x=maxf(0.06,1.0-o[at+10]/(0.83 if test.padded else 0.56))
	if mode==3:level=o[at+10]/maxf(0.01,calls[id][1][26])

## The current displayed height is independent of the native initial
## height. On a lever change the rebuilt native world is held, and staged
## from this exact visual height, including a negative (lowering) travel.
func hoist_height_now()->float:
	return float(test.height)+cars[0].position.y if held and not cars.is_empty() else float(test.height)

func stage_hoist(from:=INF)->void:
	if not hoist:return
	var target:=float(test.height)
	var start:=target-minf(3.8,maxf(0.0,target-0.35)) if is_inf(from) else clampf(from,0.35,500.0)
	hoist_travel=target-start
	var distance:=absf(hoist_travel)
	# Real metre-by-metre motion, speed-compressed for very tall game rigs.
	# A 51 m adjustment takes about seven seconds; 500 m stays playable.
	hoist_duration=maxf(0.8,distance/2.0) if distance<=6.0 else minf(12.0,3.0+sqrt(distance-6.0)*0.62)
	hoist_elapsed=0.0

## Lift a staged, held specimen up to the exact native initial pose before
## gravity can run. Early W is queued; release and chain separation occur
## on the same frame as the solver's first free step.
func hoist_step(dt:float,release:bool)->void:
	if not held or not hoist:return
	hoist_elapsed=minf(hoist_duration,hoist_elapsed+maxf(dt,0.0))
	hoist_release_requested=hoist_release_requested or release
	if hoist_elapsed>=hoist_duration and hoist_release_requested:held=false

func press_bottom(state:PackedFloat32Array)->float:
	var start:=16+120*int(state[2]) if state.size()>16 else 0
	if start>0:
		for n in int(state[3]):
			var at:=start+12*n
			if int(state[at])==ids.press:return float(follow[ids.press][1].origin.y)-state[at+10]
	return rig.position.y

## The stored scene record includes the physical press constraint and
## display phase for deterministic replay/exports, plus staged hoist pose.
func scene_now(state:=PackedFloat32Array())->PackedFloat32Array:
	var scene:=PackedFloat32Array([eye_of.x,eye_of.z,belt_way])
	if mode==4 and hoist:
		var k:=smoothstep(0.0,1.0,hoist_elapsed/hoist_duration)
		scene.append(-hoist_travel*(1.0-k) if held else 0.0)
		scene.append(1.0 if held else 0.0)
	elif mode==3 and not cars.is_empty() and cars[0].last.size()>=120:
		var car:=cars[0]
		var bottom:=press_bottom(state)
		scene.append(bottom)
		for k in 4:
			var raw:=car.native_roll(k)
			var b:=40+18*k
			var pinched:=car.press_pinched(k,bottom,goal)
			var radius_:float=car.net[11+5*k]
			var o:=car.last
			var centre:=Vector3(o[b],o[b+1],o[b+2])
			var dt:=state[0] if not state.is_empty() else 0.0
			if press_prev_centres.size()<=k:press_prev_centres.append(centre)
			var movement:=centre.distance_to(press_prev_centres[k])/maxf(dt,0.0001)
			press_prev_centres[k]=centre
			var axle:=Basis(car.spin(o,b+3)).z
			if pinched:
				# Actual opposing-face clearance, not a fixed animation.
				# Record the original rubber envelope and metal-core envelope
				# independently, even when the native rim dent starts small.
				var radial:=sqrt(maxf(0.0,1.0-axle.y*axle.y))
				var tyre_v:=radius_*radial+car.net[12+5*k]*absf(axle.y)
				var rim_v:=radius_*0.76*radial+car.net[12+5*k]*0.73*absf(axle.y)
				var available:=maxf(0.0,bottom*0.5)
				press_tyre_peak[k]=maxf(press_tyre_peak[k],clampf(tyre_v-available,0.0,radius_*0.60))
				press_rim_peak[k]=maxf(press_rim_peak[k],clampf(rim_v-available,0.0,radius_*0.38))
			var damaged:=o[b+8]>0.5 or o[b+9]>0.018
			var severe:=damaged and press_tyre_peak[k]>radius_*0.16 and (o[b+8]>1.5 or o[b+7]<0.5 or o[b+9]>0.018)
			if press_rolls.size()<=k:
				press_rolls.append(raw)
				press_native.append(raw)
			elif not pinched and press_jam[k]<0.5 and not severe:
				press_rolls[k]+=wrapf(raw-press_native[k],-PI,PI)
			if severe or press_jam[k]>0.5:
				# Physically damaged pinned wheels retain their visible
				# axial phase. Transport the world-space orientation along
				# the solver's actual axle direction without adding roll.
				var q:Quaternion
				if press_jam[k]<0.5:
					q=car.press_display_basis(k,press_rolls[k]).get_rotation_quaternion()
				else:
					var prev:=Quaternion(press_jam_turn[k*4],press_jam_turn[k*4+1],press_jam_turn[k*4+2],press_jam_turn[k*4+3]).normalized()
					var before:Vector3=Basis(prev).z
					# The native detached wheel may keep wobbling around
					# its axle carrier long after it has come to rest.
					# Let real displacement/tilt settle first; then the
					# wreck's visible orientation must stay fixed.
					if bottom>radius_*2.0+0.15 and centre.y<radius_*1.4 and movement<0.20 and (o[b+16]>0.5 or o[b+7]<0.5):
						press_jam_still[k]+=dt
					else:press_jam_still[k]=0.0
					if press_jam_still[k]>0.12:press_jam_settled[k]=1.0
					# A genuine new displacement can overturn a settled
					# wheel; ordinary negligible post-press jitter cannot.
					if movement>0.65:press_jam_settled[k]=0.0
					q=prev if press_jam_settled[k]>0.5 else (Quaternion(before,axle)*prev).normalized()
				press_jam[k]=1.0
				press_jam_turn[k*4]=q.x
				press_jam_turn[k*4+1]=q.y
				press_jam_turn[k*4+2]=q.z
				press_jam_turn[k*4+3]=q.w
			press_native[k]=raw
		scene.append_array(press_rolls)
		scene.append_array(press_tyre_peak)
		scene.append_array(press_rim_peak)
		scene.append_array(press_jam_turn)
		scene.append_array(press_jam)
		scene.append_array(press_jam_settled)
	elif mode==19:
		var done:=state[0] if not state.is_empty() else 0.0
		scene.append(swing_at+swing_rate*done)
		scene.append(2.3*done)
		scene.append(spin_at)
	return scene

func show_scene(t:float,scene:PackedFloat32Array)->void:
	if mode==3 and scene.size()>=8 and not cars.is_empty():
		cars[0].show_press(scene[3],goal,scene.slice(4,8),scene.slice(8,12),scene.slice(12,16),scene.slice(16,32),scene.slice(32,36),scene.slice(36,40))
	if mode==4 and hoist and scene.size()>=5 and not cars.is_empty():
		if hoist.lower.size()!=4:hoist.bind(cars[0])
		cars[0].position=Vector3.UP*scene[3]
		hoist.pose(scene[3],scene[4]>0.5,t)
	if mode==19 and scene.size()>=6:
		for h in hammers:h.rotation.x=-SWING*sin(scene[3])
		for i in rotor.size():rotor[i].rotation.y=(1 if i else -1)*(scene[5]+scene[4])+(PI*0.25 if i else 0.0)
	else:
		for i in hammers.size():hammers[i].rotation.x=_swing(i,t)
	if mode==2:
		belt_look.set_shader_parameter("shift",scene[2])
		for hub in rollers:hub.rotation.z=scene[2]/0.16
	if mode in [10,18]:
		rig.position=Vector3(scene[0],0,scene[1])
		storm.set_shader_parameter("clock",t)
		foam.set_shader_parameter("phase",t)
		if mode==10:
			_through_water()
			foam.set_shader_parameter("clock",t)
			_float_wreck(t)
		else:
			for skin in skins:skin.set_shader_parameter("clock",t)
			for i in dust.size():      # every other puff runs along the ground into the foot, the rest climb the trunk
				var a:=i*2.4+t*(2.1+0.2*(i%4))
				if i%2:
					var beat:=fposmod(t*0.31+i*0.137,1.0)
					var out:=lerpf(13.0,2.6,beat)
					dust[i].position=Vector3(out*cos(a),1.1+beat*beat*2.4,out*sin(a))
				else:
					var h:=fposmod(i*3.1+9.0*t,46.0)
					var r:=2.6+h*0.20+0.8*sin(3.0*i+t)
					dust[i].position=Vector3(r*cos(a),h,r*sin(a))

## Height of what lies under a thing at x, z that is at the height y.
func floor_at(x:float,_z:float,y:float)->float:
	match mode:
		4:return ground if test.fall==0 and x<goal and y>ground-1.6 else 0.0
		10:      # the eye stays above the water while the car floats on it, and goes under with it
			var top_of:=under(Vector3(x,0,0))
			return top_of if top_of>0.0 and under(cars[0].pivot.position)<1.5 else 0.0
		5:return _bridge_floor(x,_z,y)
		7:return ground
		8:return ground if x<goal else maxf(0.0,ground-(floorf((x-goal)/D.STEP_X)+1.0)*D.STEP_H)
		13,17:return (x-goal)*D.RAMP if x>goal and x<goal+22.0 and absf(_z)<4.4 and y>(x-goal)*D.RAMP-1.0 else 0.0
		14:return clampf((x-goal)*D.SLOPE,0.0,210.0*D.SLOPE)
	return 0.0

## Locate the actual moving bridge deck rather than an imaginary level road.
## Debris may fall through an open gap; only a visible slab below it can catch it.
func _bridge_floor(x:float,z:float,y:float)->float:
	if x<goal or x>=far_end:return 0.0
	var support:=-42.0
	var i:=floori((x-goal)/6.0)
	for k in range(maxi(0,i-1),mini(ids.n,i+2)):
		var slab:Node3D=follow[ids.first+k][0]
		if not slab.visible:continue
		var xf:=slab.transform
		var n:=xf.basis.y.normalized()
		if n.y<0.12:continue
		var top:=xf*Vector3(0,0.33,0)
		var h:=top.y-(n.x*(x-top.x)+n.z*(z-top.z))/n.y
		if h>y+0.15:continue
		var local:=xf.affine_inverse()*Vector3(x,h,z)
		if absf(local.x)<=2.985 and absf(local.z)<=half+0.2:
			support=maxf(support,h)
	return support

## Below this height what flies is stopped by the walls of the road.
func wall_top()->float:return walls_high if mode in [4,8,14] else ground+2.7

func press_load()->float:
	if mode!=3 or not phase in [1,2]:return 0.0
	return clampf(0.25+cars[0].last[15]/4.0e5,0.0,1.0) if not cars[0].last.is_empty() else 0.25

func storm_near(p:Vector3)->float:
	if mode==10:return clampf(1.1-absf(p.x-eye_of.x)/70.0,0.0,1.0)
	return clampf(1.15-Vector2(p.x-eye_of.x,p.z-eye_of.z).length()/80.0,0.0,1.0) if mode==18 else 0.0

func blaze(on:bool,t:float)->void:
	for f in flames:
		f.visible=on
		f.scale=Vector3(1.0,0.75+0.3*sin(t*74.1)+0.12*sin(t*131.0),1.0)

## One batch per stretch of road, so that what is far away or behind is not drawn at all.
func flush()->void:
	var cube:=BoxMesh.new()
	for m in batches:
		var cells:={}
		for xf in batches[m]:
			var long:bool=xf.basis.x.length()>170.0
			var key:=99999 if long else floori(xf.origin.x/170.0)
			if not cells.has(key):cells[key]=[]
			cells[key].append(xf)
		for key in cells:
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=cube
			mm.instance_count=cells[key].size()
			for i in mm.instance_count:mm.set_instance_transform(i,cells[key][i])
			var shown:=MultiMeshInstance3D.new()
			shown.multimesh=mm
			shown.material_override=m
			add_child(shown)
	batches.clear()

## The road under the car: its shade and what it mirrors.
func shade_under(car:LiveCar,braking:bool)->void:
	var o:=car.last
	if o.is_empty():return
	car.stop_lights(braking)
	var hubs:=PackedVector3Array()
	for k in 4:hubs.append(car.position+Vector3(o[40+18*k],o[41+18*k]-car.net[8+5*k+3],o[42+18*k]))
	for m in [road,frost]:
		if m==null:continue
		m.set_shader_parameter("hub_points",hubs)
		m.set_shader_parameter("car_yaw",car.pivot.transform.basis.get_euler().y)
		m.set_shader_parameter("car_center",car.position+Vector3(o[36],o[2],o[38]))
		var wreck:=car.transform*(car.pivot.transform*car.whole)
		var centre:=wreck.get_center()
		centre.y=wreck.position.y
		m.set_shader_parameter("body_center",centre)
		m.set_shader_parameter("body_half",Vector2(maxf(car.whole.size.x*0.5,0.08),maxf(car.whole.size.z*0.5,0.08)))
		m.set_shader_parameter("nose_crush",clampf(car.depth[0],0.0,2.0))
		m.set_shader_parameter("stop_lights",braking)
		m.set_shader_parameter("axle_spacing",car.net[8]-car.net[18])
