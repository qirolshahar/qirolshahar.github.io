extends RefCounted
## The country along the crash range: a motorway between dry hills, worked out in Blender (tools/crash_zone) with its sun and
## shade. One stretch of 960 m that repeats. Nothing here is lit by the game, so it costs little on a laptop without a card.
const SPAN:=960.0
const TO_SUN:=Vector3(-0.489,0.682,0.543)
const SUN:=Color(1.085,0.997,0.836)             # of the sun on a face turned to it, in the light's own measure
const HAZE:=Color(0.27,0.32,0.38)             # (the same in shaders/zone_air.gdshaderinc)
const PLANT_CELL:=120.0
const AT:="res://models/zone/"
## kind of plant: how far the full shape is drawn, the far shape, how far that is drawn, how much the wind moves it
const PLANTS:={shrub0=[85.0,"shrub0_far",430.0,0.02],shrub1=[85.0,"shrub1_far",430.0,0.02],straw0=[150.0,"",0.0,0.05],
	palm0=[105.0,"palm0_far",0.0,0.012],palm1=[105.0,"palm1_far",0.0,0.012],tree0=[110.0,"tree0_far",0.0,0.012],tree1=[110.0,"tree1_far",0.0,0.012]}
static var kept:={}

static func tex(name_:String)->Texture2D:return load(AT+name_+".webp")

static func skin(shader:String,o:={})->ShaderMaterial:
	var key:=shader+str(o.keys())+str(o.get("key",""))
	if kept.has(key):return kept[key]
	var m:=ShaderMaterial.new()
	m.shader=load("res://shaders/zone_%s.gdshader"%shader)
	for k in o:
		if k!="key":m.set_shader_parameter(k,o[k])
	kept[key]=m
	return m

static func store()->Resource:
	if not kept.has("store"):kept.store=load(AT+"zone.res")
	return kept.store

static func props()->ShaderMaterial:return skin("prop",{detail=tex("detail")})
static func model(name_:String)->Mesh:return store().get_meta("models")[name_]

## One of the machines of the motorway test (tools/crash_zone/machines.py), lit by the game.
static func machine(name_:String,p:=Vector3.ZERO,parent:Node3D=null)->MeshInstance3D:
	var o:=MeshInstance3D.new()
	o.mesh=store().get_meta("machines")[name_]
	o.material_override=skin("machine",{chips=tex("chips"),rust=tex("rust")})
	o.position=p
	if parent:parent.add_child(o)
	return o

static func show(yard:Node3D,mesh:Mesh,m:Material,p:Vector3,far:=0.0)->GeometryInstance3D:
	var o:=MeshInstance3D.new()
	o.mesh=mesh
	return _place(yard,o,m,p,far)

static func _place(yard:Node3D,o:GeometryInstance3D,m:Material,p:Vector3,far:=0.0,near:=0.0)->GeometryInstance3D:
	o.material_override=m
	o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.position=p
	o.visibility_range_end=far
	o.visibility_range_begin=near
	yard.add_child(o)
	return o

## Everything from..to metres along the road, its ground at height y.
static func build(yard:Node3D,y:float,from:float,to:float)->void:
	var s:=store()
	var ground:=skin("ground",{land=tex("land"),grain=tex("grass")})
	var looks:={prop=props(),land=ground,front=skin("skin",{skin=tex("front"),key="front"}),signs=skin("skin",{skin=tex("signs"),key="signs"}),road=skin("skin",{skin=tex("road"),key="road"})}
	var leaf:=skin("leaf",{leaves=tex("leaves"),plain=false,sway=0.03,key="leaf"})
	var palm:=skin("leaf",{leaves=tex("leaves"),plain=true,sway=0.010,key="palm"})
	var crowds:=_plants(s)
	for k in range(floori(from/SPAN),floori(to/SPAN)+1):
		var p:=Vector3(k*SPAN,y,0)
		for kind in looks:
			for e in s.get_meta(kind):show(yard,e[0],looks[kind],p,e[1])
		for c in crowds:
			var o:=MultiMeshInstance3D.new()
			o.multimesh=c[0]
			_place(yard,o,palm if c[1] else leaf,p,c[2],c[3])

## The plants of one stretch as groups of 120 m: [multimesh, is a palm, drawn to, drawn from].
static func _plants(s:Resource)->Array:
	if kept.has("plants"):return kept.plants
	var o:=[]
	var rows:Dictionary=s.get_meta("plants")
	for n in rows:
		var a:PackedFloat32Array=rows[n]
		var cells:={}
		for i in a.size()/9:
			var c:=floori(a[i*9]/PLANT_CELL)
			if not cells.has(c):cells[c]=[]
			cells[c].append(i)
		var plan:Array=PLANTS[n]
		for c in cells:
			for far in ([false,true] if plan[1]!="" else [false]):
				var mm:=MultiMesh.new()
				mm.transform_format=MultiMesh.TRANSFORM_3D
				mm.use_colors=true
				mm.mesh=model(plan[1] if far else n)
				mm.instance_count=cells[c].size()
				for j in cells[c].size():
					var i:int=cells[c][j]*9
					mm.set_instance_transform(j,Transform3D(Basis(Vector3.UP,a[i+3]).scaled(Vector3(a[i+4],a[i+5],a[i+4])),Vector3(a[i],a[i+1],a[i+2])))
					mm.set_instance_color(j,Color(sqrt(a[i+6]),sqrt(a[i+7]),sqrt(a[i+8]),1.0))
				o.append([mm,n.begins_with("palm"),plan[2] if far else plan[0],plan[0] if far else 0.0])
	kept.plants=o
	return o

## The wall and the rail along a test road: places of ten-metre pieces -> groups by stretch.
static func edge(yard:Node3D,name_:String,places:Array,shade:bool)->void:
	var cells:={}
	for xf in places:
		var c:=floori(xf.origin.x/160.0)
		if not cells.has(c):cells[c]=[]
		cells[c].append(xf)
	for c in cells:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=model(name_)
		mm.instance_count=cells[c].size()
		for i in cells[c].size():
			mm.set_instance_transform(i,cells[c][i])
			var t:=0.93+0.07*sin(cells[c][i].origin.x*1.93)
			mm.set_instance_color(i,Color(t,t,t*0.995,1.0))
		var o:=MultiMeshInstance3D.new()
		o.multimesh=mm
		_place(yard,o,props(),Vector3.ZERO,900.0)
		if shade:o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## How high the land lies at x, z (for what comes down beside the road); `cells` keeps the triangles near the road between
## calls, sorted into squares of 20 m.
static func rise(x:float,z:float,cells:Dictionary)->float:
	if cells.is_empty():
		for e in store().get_meta("land"):
			var f:PackedVector3Array=(e[0] as Mesh).get_faces()
			for i in range(0,f.size(),3):
				var lo:=f[i].min(f[i+1]).min(f[i+2])
				var hi:=f[i].max(f[i+1]).max(f[i+2])
				if lo.z>80.0 or hi.z<-80.0:continue
				for a in range(floori(lo.x/20.0),floori(hi.x/20.0)+1):
					for b in range(floori(maxf(lo.z,-80.0)/20.0),floori(minf(hi.z,80.0)/20.0)+1):
						var key:=Vector2i(a,b)
						if not cells.has(key):cells[key]=[]
						cells[key].append_array([f[i],f[i+1],f[i+2]])
	var best:=-1.0
	for over in [0.0,-SPAN]:             # a tile may reach over its end
		var at:=Vector3(fposmod(x,SPAN)+over,200.0,z)
		var near:Array=cells.get(Vector2i(floori(at.x/20.0),floori(z/20.0)),[])
		for i in range(0,near.size(),3):
			var hit=Geometry3D.ray_intersects_triangle(at,Vector3.DOWN,near[i],near[i+1],near[i+2])
			if hit!=null:best=maxf(best,hit.y)
	return best
