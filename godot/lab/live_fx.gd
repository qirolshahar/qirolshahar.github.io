extends Node3D
## All the small things of a real accident: sparks, flakes, glass, dust, smoke, steam, fire, rubber on the road, fluid
## under the wreck. Each is one instance written once; the shaders fly it from there (live_bits, live_puff, live_mark), so
## it costs nothing afterwards and a replay shows the same.
const LiveCar:=preload("res://lab/live_car.gd")
enum Puff {DUST,TYRE,STEAM,SMOKE,FLAME,POWDER}
enum Mark {RUBBER,GROOVE,COOLANT,OIL,SCORCH}
const SIZE:={spark=460,flake=520,glass=1300,puff=230,mark=2600}
var pools:={}            # name -> [multimesh, next, used]
var shades:Array[ShaderMaterial]=[]
var rng:=RandomNumberGenerator.new()
var time:=0.0
var floor_at:Callable    # (x, z, y) -> height of the ground there
var paint:Color
var trail:={}            # car*4+wheel -> where its last mark ended
var due:={}              # what is given off steadily: name -> s until the next puff
var state:=[]            # per car: what has happened to it
var wide:=9.5
# Opt-in CPU audit for headless checks; no recording overhead in gameplay.
var audit_emissions:=false
var audited_births:=PackedVector3Array()

func build(room:Vector4,gravity:float,colour:Color)->void:
	paint=colour
	wide=room.z
	rng.seed=77
	var cube:=BoxMesh.new()
	cube.size=Vector3.ONE
	var card:=QuadMesh.new()
	var flat:=PlaneMesh.new()
	flat.size=Vector2.ONE
	for row in [["spark",card,"bits",0],["flake",cube,"bits",1],["glass",cube,"bits",2],["mark",flat,"mark",-1],["puff",card,"puff",-1]]:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=row[1]
		mm.instance_count=SIZE[row[0]]
		mm.visible_instance_count=0
		var look:=ShaderMaterial.new()
		look.shader=load("res://lab/live_%s.gdshader"%row[2])
		if row[3]>=0:
			look.set_shader_parameter("form",row[3])
			look.set_shader_parameter("gravity",maxf(0.5,gravity))
			look.set_shader_parameter("paint",colour)
		else:look.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
		if row[2]!="mark":look.set_shader_parameter("room",room)
		look.render_priority=1 if row[0]=="mark" else 3
		shades.append(look)
		var shown:=MultiMeshInstance3D.new()
		shown.multimesh=mm
		shown.material_override=look
		shown.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.custom_aabb=AABB(Vector3(-4000,-500,-400),Vector3(8000,2500,800))
		add_child(shown)
		pools[row[0]]=[mm,0,0]

func clear()->void:
	for key in pools:
		pools[key][0].visible_instance_count=0
		pools[key][1]=0
		pools[key][2]=0
	trail.clear()
	due.clear()
	state.clear()
	audited_births.clear()
	rng.seed=77

## One of everything in front of the eye, for a moment behind the loading cover: so their shaders are made there and not
## in the picture of the first crash. clear() takes it all away again.
func sample(p:Vector3)->void:
	sparks(p,Vector3.UP,4,1.0)
	flakes(p,Vector3.UP,4,1.0)
	crumbs(p,Vector3.UP,4,Vector3.ONE*0.2,1.0)
	for kind in Puff.values():puff(kind,p,Vector3.UP,1.0,60.0,0.1)
	for kind in Mark.values():mark(kind,Vector3(p.x,low(p)+0.02,p.z),Vector3(1,0,0),Vector3(0,0,1),0.6)

func show_time(t:float)->void:
	for look in shades:look.set_shader_parameter("now",t)

func put(pool:String,at:Vector3,a:Vector3,b:Vector3,c:Vector3)->void:
	var p:Array=pools[pool]
	var n:int=p[1]
	p[0].set_instance_transform(n,Transform3D(Basis(a,b,c),at))
	p[1]=(n+1)%int(SIZE[pool])
	if n+1>p[2]:
		p[2]=n+1
		p[0].visible_instance_count=n+1

func ball(r:float)->Vector3:
	return Vector3(rng.randfn(),rng.randfn(),rng.randfn())*r*0.6

func low(p:Vector3)->float:return floor_at.call(p.x,p.z,p.y)

func sparks(p:Vector3,v:Vector3,n:int,spread:float,late:=0.0)->void:
	var y:=low(p)
	for i in n:
		var u:=v*rng.randf_range(0.35,1.0)+ball(spread)
		u.y=absf(u.y)*0.55+rng.randf_range(0.0,spread*0.5)
		put("spark",p+ball(0.07),u,Vector3(time+rng.randf()*late,rng.randf_range(0.22,0.95),rng.randf_range(0.004,0.009)),Vector3(y,rng.randf(),0))

func flakes(p:Vector3,v:Vector3,n:int,spread:float,sort:=0,big:=1.0)->void:
	var y:=low(p)
	for i in n:
		var u:=v*rng.randf_range(0.1,0.8)+ball(spread)
		u.y=absf(u.y)
		put("flake",p+ball(0.10),u,Vector3(time+rng.randf()*0.03,400.0,rng.randf_range(0.010,0.035)*big*(1.0 if rng.randf()<0.9 else 1.6)),Vector3(y,rng.randf(),sort))

func crumbs(p:Vector3,v:Vector3,n:int,box:Vector3,spread:float)->void:
	var y:=low(p)
	for i in n:
		var u:=v*rng.randf_range(0.45,0.95)+ball(spread)
		put("glass",p+Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))*box,u,Vector3(time+rng.randf()*0.02,400.0,rng.randf_range(0.003,0.009)),Vector3(y,rng.randf(),0))

func puff(kind:int,p:Vector3,v:Vector3,size:float,life:float,rise:float,late:=0.0)->void:
	if audit_emissions and kind in [Puff.FLAME,Puff.SMOKE]:audited_births.append(p)
	put("puff",p,v,Vector3(time+late,life,size),Vector3(rise,low(p),kind+0.98*rng.randf()))

## The plate lets go of a car: dust from under it, sparks from the edges.
func thrown(p:Vector3)->void:
	for i in 9:puff(Puff.DUST,p+Vector3(rng.randf_range(-2.4,1.6),0.15,rng.randf_range(-1.5,1.5)),Vector3(rng.randf_range(-5.0,-1.0),0.6,rng.randf_range(-1.6,1.6)),rng.randf_range(0.8,1.5),rng.randf_range(0.9,1.7),0.25,rng.randf()*0.05)
	for z in [-1.5,1.5]:sparks(p+Vector3(-1.0,0.1,z),Vector3(-6.0,2.2,0),9,2.0,0.04)

func mark(kind:int,at:Vector3,along:Vector3,across:Vector3,strength:float)->void:
	put("mark",at,along,Vector3(time,strength,kind),across)

func puddle(kind:int,at:Vector3,r:float)->void:
	var y:=low(at)
	if at.y-y>1.6 or absf(at.z)>wide-0.2:return
	mark(kind,Vector3(at.x,y+0.013+0.001*kind,at.z),Vector3(r*2,0,0),Vector3(0,0,r*2),rng.randf())

func about(k:int)->Dictionary:
	while state.size()<=k:state.append({steam=-1.0,oil=-1.0,fire=-1.0,screen=0.0,powder=false,rub=0.0,hits=0,wheel=0,torn=0})
	return state[k]

# ------------------------------------------------------------------------------------------------ what the solver reports
## One event [kind, t, place, speed, number, car] of the solver. Gives the sounds that go with it: [clip, gain, pitch].
func event(e:PackedFloat32Array,cars:Array)->Array:
	var p:=Vector3(e[2],e[3],e[4])
	var v:=Vector3(e[5],e[6],e[7])
	var s:=e[8]
	var out:=[]
	match int(e[0]):
		1:
			var hard:=clampf(s/24.0,0.05,1.6)
			var a:=about(int(e[9]))
			a.hits+=1
			# A contact event is only a contact, not evidence of a broken lamp,
			# glass or body panel. Small scuffs create very few particles;
			# the solver's tear/glass/wheel events own the distinct effects.
			if s>7.0:sparks(p,-v*0.16+Vector3.UP*(0.6+s*0.035),int(clampf((s-7.0)*0.85,0,22)),0.9+s*0.08,0.03)
			if s>12.0:flakes(p,-v*0.12+Vector3.UP*0.6,int(clampf((s-12.0)*0.45,0,10)),0.8+s*0.06,0,0.7)
			if s>7.0:
				for i in int(clampf((s-7.0)*0.25,0,5)):puff(Puff.DUST,p+ball(0.16),-v*0.055+Vector3.UP*0.25+ball(0.4+s*0.025),rng.randf_range(0.45,0.8)*(0.8+hard*0.4),rng.randf_range(0.8,1.8),0.12,rng.randf()*0.05)
			var gain:=0.21+0.34*sqrt(minf(hard,1.0))
			out.append(["collision",gain*2.0,0.97+0.02*(a.hits%3)])
			if s>5.0:out.append(["crease",gain*1.05,1.0-0.2*minf(hard,1.0)])
			if s>9.0:out.append(["crash_heavy_%d"%(a.hits%3),gain*0.72,1.02-0.12*minf(hard,1.0)])
			elif s>3.0:out.append(["crash_light_%d"%(a.hits%3),gain*0.8,1.0])
			if s>20.0:out.append(["crumple_%d"%(a.hits%3),gain*0.8,0.9])
		2:
			var a:=about(int(e[9]))
			a.torn+=1
			if v.length()>4.0:sparks(p,v*0.25+Vector3.UP*0.6,2,1.2)
			if a.torn%5==1 and v.length()>3.0:flakes(p,v*0.35+Vector3.UP*0.3,1,1.0,0,0.6)
			if a.torn%4==1:out.append([["snap","lock","crease"][a.torn%3],clampf(0.05+0.04*log(1.0+s/20e3),0.05,0.26),0.8+0.06*(a.torn%6)])
		3:
			var big:=int(s) in [8,11]
			crumbs(p,v*0.55,44 if big else 22,Vector3(0.09,0.10,0.20 if big else 0.07),0.9)
			out.append(["glass",0.10,0.96+0.1*rng.randf()])
		4:
			about(int(e[9])).wheel+=1
			if v.length()>3.0:sparks(p,v*0.20+Vector3.UP*0.8,7,1.4,0.03)
			out.append(["lock",0.20,0.83])
			out.append(["snap",0.24,0.80])
		5:
			var n:=int(clampf(3.0+v.length()*0.25,3,12))
			flakes(p,v*0.45,n,1.2,3,1.0)
			for i in 2:puff(Puff.DUST,p+ball(0.22),v*0.08+ball(0.4),0.8,1.3,0.1)
			out.append(["crack",0.09,0.8+0.3*rng.randf()])
			out.append(["collision",0.17,1.22+0.1*rng.randf()])
		6:
			puff(Puff.TYRE,p,Vector3.UP*0.5+ball(0.7),0.8,0.8,0.1)
			out.append(["air",0.10,1.0])
		7:
			about(int(e[9])).oil=time
			out.append(["lock",0.24,0.7])
		8:
			sparks(p,v,3,1.4)
	return out

# ------------------------------------------------------------------------------------------------ what goes on steadily
func often(key:String,every:float,dt:float)->int:
	var left:float=due.get(key,0.0)-dt
	var n:=0
	while left<=0.0 and n<6:
		left+=every
		n+=1
	due[key]=left
	return n

## Smoke, rubber, sparks of what drags, steam and fluid of car k after dt seconds more. Gives [skid, scrape], 0..1.
func breathe(k:int,car:LiveCar,dt:float,grip:float)->Vector2:
	var o:=car.last
	if o.is_empty() or dt<=0.0:return Vector2.ZERO
	var a:=about(k)
	var v:=Vector3(o[8],o[9],o[10])
	var speed:=v.length()
	var turn:=car.pivot.transform.basis
	var skid:=0.0
	var scrape:=0.0
	for w in 4:
		var b:=40+18*w
		var key:=k*4+w
		var r:float=car.net[8+5*w+3]
		var half:float=car.net[8+5*w+4]
		var at:=Vector3(o[b],o[b+1],o[b+2])
		var on:=o[b+7]>0.5
		var y:=low(at)
		if o[b+16]<0.5 or not on:
			trail.erase(key)
			if not on and speed>0.0 and at.y<y+r*1.2 and trail.get(-1-key,at).distance_to(at)>0.25:
				if rng.randf()<0.3:sparks(Vector3(at.x,y+0.02,at.z),Vector3.UP,1,1.0)
				trail[-1-key]=at
			continue
		var slide:=maxf(absf(o[b+14]),absf(o[b+15])*1.35)*clampf(speed/4.0,0.0,1.0)
		var spin:=absf(o[b+17])*r-speed
		if spin>3.0:slide=maxf(slide,clampf(spin*0.06,0.0,0.8))
		var bare:=o[b+8]>0.5
		var hot:=clampf((slide-0.13)*3.6,0.0,1.0)*clampf(o[b+13]/2500.0,0.0,1.0)*smoothstep(0.2,0.6,grip)
		skid=maxf(skid,hot if speed>1.0 or spin>3.0 else 0.0)
		var foot:=Vector3(at.x,y+0.016,at.z)
		if hot>0.05 or (bare and speed>1.5):
			if trail.has(key):
				var from:Vector3=trail[key]
				var step:=foot-from
				if step.length()>0.22:
					if step.length()<6.0:
						var along:=step*1.06
						var across:=Vector3(-step.z,0,step.x).normalized()*half*(2.0 if not bare else 1.2)
						mark(Mark.GROOVE if bare else Mark.RUBBER,(from+foot)*0.5,along,across,hot if not bare else 0.7)
					trail[key]=foot
			else:trail[key]=foot
			if bare:
				scrape=maxf(scrape,clampf(speed/14.0,0.0,0.8))
				for i in often("rim%d"%key,0.022,dt*clampf(speed/12.0,0.0,1.0)):sparks(foot,v*0.55+Vector3.UP*1.2,2,1.3)
			elif hot>0.25:
				for i in often("tyre%d"%key,0.045/hot,dt):puff(Puff.TYRE,foot+Vector3(0,0.12,0)+ball(0.1),v*0.12+ball(0.5)+Vector3.UP*0.4,rng.randf_range(0.7,1.3)*(0.6+0.5*hot),rng.randf_range(0.9,2.1),0.25)
		else:trail.erase(key)
	# sheet metal on the road or along a wall
	var rub:=o[15]
	if rub>500.0 and speed>1.5 and o[0]>0.5:
		scrape=maxf(scrape,clampf(speed/12.0,0.0,1.0)*clampf(rub/2.0e4,0.15,1.0))
		for i in often("rub%d"%k,0.02,dt*clampf(speed/10.0,0.0,1.0)):
			var side:=car.reach
			var p:=Vector3(rng.randf_range(side.position.x,side.end.x)*0.8,side.position.y+0.4,(side.position.z if rng.randf()<0.5 else side.end.z)*0.85)
			var q:=car.pivot.transform*p
			if q.y-low(q)<0.45:sparks(Vector3(q.x,low(q)+0.03,q.z),v*0.6+Vector3.UP,2,1.4)
			elif absf(q.z)>wide-0.75:sparks(Vector3(q.x,q.y,signf(q.z)*(wide-0.05)),v*0.6+Vector3(0,0.6,-signf(q.z)*1.2),2,1.0)
	# a split radiator: steam from the nose, coolant under it; later oil
	var nose:=car.depth[0]
	if a.steam<0.0 and o[28]>6.0 and nose>0.30:
		a.steam=time
		puddle(Mark.COOLANT,car.emission_anchor(),rng.randf_range(0.35,0.65))
	# Every emission uses the current surviving deformed mesh, not a random
	# location on the nominal hood. No flame follows a detached piece.
	var front:=car.emission_anchor()
	if a.steam>=0.0:
		var since:float=time-a.steam
		if since<55.0:
			var full:=clampf(nose*1.6,0.35,1.0)*(1.0-since/60.0)
			for i in often("steam%d"%k,0.07/full,dt):puff(Puff.STEAM,front+ball(0.045),v*0.75+Vector3(0,rng.randf_range(0.5,1.5),0)+ball(0.35),rng.randf_range(0.6,1.25)*(0.7+0.4*full),rng.randf_range(1.2,2.6),rng.randf_range(0.5,1.0))
		if since>1.2 and speed<1.0 and not a.has("pool"):
			a.pool=true
			puddle(Mark.COOLANT,front,rng.randf_range(0.5,0.9))
			if nose>0.55:puddle(Mark.OIL,front,rng.randf_range(0.35,0.6))
	# petrol and sparks: only a very hard hit sets a wreck on fire
	if a.fire<0.0 and o[28]>44.0 and o[26]>0.25 and nose>0.6:a.fire=time+rng.randf_range(0.0,0.5)
	if a.fire>=0.0 and time>a.fire and time-a.fire<48.0:
		var since:float=time-a.fire
		var full:=smoothstep(0.0,2.0,since)*(1.0-smoothstep(34.0,48.0,since))
		var source:=car.fire_anchor()
		for i in often("fire%d"%k,0.033,dt*maxf(full,0.05)):
			var size:=rng.randf_range(0.28,0.65)*(0.6+0.4*full)
			puff(Puff.FLAME,source+Vector3(0,size*0.46,0)+ball(0.06),v+Vector3.UP*rng.randf_range(0.25,0.65),size,rng.randf_range(0.22,0.40),0.55)
		for i in often("black%d"%k,0.13,dt*full):
			puff(Puff.SMOKE,source+Vector3.UP*0.26+ball(0.08),v*0.8+Vector3.UP*rng.randf_range(0.5,1.2),rng.randf_range(0.7,1.2),rng.randf_range(3.0,5.5),0.95)
		if since>0.8 and speed<1.0 and not a.has("burn"):      # under the wreck where it lies, not where it was hit
			a.burn=true
			puddle(Mark.SCORCH,source,1.2)
	# the windscreen spits its powder as it cracks, the airbags theirs
	if o[30]>a.screen+0.2:
		a.screen=o[30]
		# The glass-break solver event already spawned its shards at contact.
		# Screen stress itself affects the glass shader only, not more shards.
	if not a.powder and o[16]>22.0 and o[28]>7.0:
		a.powder=true
		for i in 7:puff(Puff.POWDER,car.pivot.transform*Vector3(0.15+rng.randf()*0.3,car.net[6]*0.72,rng.randf_range(-0.6,0.6)),v*0.6+ball(0.7)+Vector3.UP*0.3,rng.randf_range(0.5,0.9),rng.randf_range(1.4,2.8),0.12,rng.randf()*0.2)
	return Vector2(clampf(skid,0,1),clampf(scrape,0,1))
