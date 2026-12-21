extends Node3D
## What the broken parts of the struck car let out, driven only by the part
## failures dynamics.gd records (time and place). Everything is closed form
## in simulation time so replays and video export are deterministic.
const Plume=preload("res://lab/plume.gdshader")
const DROPS:=36
const SHARDS:=14
var steam: Array[MeshInstance3D]=[]
var steam_mats: Array[ShaderMaterial]=[]
var flash: Array[MeshInstance3D]=[]
var flash_mat: ShaderMaterial
var burst: Array[MeshInstance3D]=[]
var burst_mat: ShaderMaterial
var drops: Array[MeshInstance3D]=[]
var shards: Array[MeshInstance3D]=[]
var chunks: Array[MeshInstance3D]=[]
var puddle: MeshInstance3D

func plume(a:Color,b:Color) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Plume
	m.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
	m.set_shader_parameter("color_a",a)
	m.set_shader_parameter("color_b",b)
	return m

func _quads(list:Array,count:int,mat:Material) -> void:
	var plane:=QuadMesh.new()
	for i in count:
		var q:=MeshInstance3D.new()
		q.mesh=plane
		q.material_override=mat
		q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.extra_cull_margin=2
		q.visible=false
		add_child(q)
		list.append(q)

func _bits(list:Array,count:int,mesh:Mesh,mat:Material) -> void:
	for i in count:
		var b:=MeshInstance3D.new()
		b.mesh=mesh
		b.material_override=mat
		b.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible=false
		add_child(b)
		list.append(b)

# Low-poly torn edges with a shallow bend, in metres.
static func fragment_mesh(seed_index:int,span:float)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring:=PackedVector3Array()
	var count:=5+seed_index%4
	for j in count:
		var a:=TAU*j/count
		var r:=span*(0.52+0.48*h(13.0*seed_index+j))
		ring.append(Vector3(r*cos(a),0.47*r*sin(a),0.12*r*cos(2*a)))
	for j in count:
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(ring[j])
		st.add_vertex(ring[(j+1)%count])
	st.generate_normals()
	return st.commit()

func build() -> void:
	for i in 14:
		# Wispy vapour that breaks up at its edges (shaders/steam.gdshader).
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/steam.gdshader")
		m.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
		steam_mats.append(m)
		var plane:=QuadMesh.new()
		var q:=MeshInstance3D.new()
		q.mesh=plane
		q.material_override=m
		q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.extra_cull_margin=2
		q.visible=false
		add_child(q)
		steam.append(q)
	flash_mat=plume(Color("c9d3d8"),Color("ffffff"))
	_quads(flash,6,flash_mat)
	burst_mat=plume(Color("4b4744"),Color("a39d94"))
	_quads(burst,6,burst_mat)
	# Dex-Cool, the orange long-life coolant GM fills these engines with.
	var coolant:=StandardMaterial3D.new()
	coolant.albedo_color=Color(0.93,0.42,0.08,0.85)
	coolant.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	coolant.roughness=0.05
	coolant.metallic_specular=0.9
	var drop:=SphereMesh.new()
	drop.radius=0.012
	drop.height=0.03
	drop.radial_segments=6
	drop.rings=3
	_bits(drops,DROPS,drop,coolant)
	var lens:=StandardMaterial3D.new()
	lens.albedo_color=Color(0.86,0.92,0.95,0.55)
	lens.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	lens.roughness=0.03
	lens.metallic_specular=1.0
	lens.cull_mode=BaseMaterial3D.CULL_DISABLED
	for i in 5:_bits(shards,6 if i<4 else 4,fragment_mesh(i,0.009+0.004*i),lens)
	var plastic:=StandardMaterial3D.new()
	plastic.albedo_color=Color("111213")
	plastic.roughness=0.42
	plastic.cull_mode=BaseMaterial3D.CULL_DISABLED
	for i in 6:_bits(chunks,1,fragment_mesh(i+9,0.038+0.012*i),plastic)
	puddle=MeshInstance3D.new()
	var disc:=CylinderMesh.new()
	disc.top_radius=0.5
	disc.bottom_radius=0.5
	disc.height=0.004
	disc.radial_segments=24
	puddle.mesh=disc
	var wet:=StandardMaterial3D.new()
	wet.albedo_color=Color(0.45,0.17,0.03,0.78)
	wet.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness=0.02
	wet.metallic_specular=1.0
	puddle.material_override=wet
	puddle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puddle.visible=false
	add_child(puddle)

static func h(k:float) -> float:
	return fract(sin(k*12.9898)*43758.5453)

static func fract(x:float) -> float:
	return x-floorf(x)

# Ballistic flight that stops on the floor (pieces lie where they land).
static func fly(start:Vector3,v:Vector3,age:float,floor_y:float) -> Vector3:
	var p:=start+v*age-Vector3.UP*4.905*age*age
	if p.y<floor_y:
		var land:=(v.y+sqrt(v.y*v.y+19.62*maxf(0.0,start.y-floor_y)))/9.81
		p=start+v*land*1.0-Vector3.UP*4.905*land*land
		p+=Vector3(v.x,0,v.z)*0.18*(1.0-exp(-(age-land)*5.0))
		p.y=floor_y
	return p

func update_at(s:Dictionary,offset:=Vector3.ZERO) -> void:
	for list in [steam,flash,burst,drops,shards,chunks]:
		for n in list:n.visible=false
	puddle.visible=false
	var parts:Dictionary=s.get("parts",{})
	if parts.is_empty():return
	var now:float=s.t
	var car:=Transform3D(Basis.from_euler(s.a),s.p+offset)
	var floor_y:float=s.ground+0.012
	if parts.has("radiator"):
		var e:Dictionary=parts.radiator
		var age:=now-float(e.time)
		if age>=0.0:
			var core:Vector3=car*Vector3(e["local"].x,e["local"].y,e["local"].z)
			var gap:=car*Vector3(e["local"].x-0.25,0.86,0.0)
			# Steam: hot coolant flashes off the split core and leaves
			# through the bonnet gap. Flow falls as the system empties.
			var flow:=exp(-age/5.5)
			for i in steam.size():
				var period:=1.5
				var life:=fposmod(age-i*period/steam.size(),period)
				if age<i*period/steam.size():continue
				var k:=float(i)
				var q:=steam[i]
				# Out of the grille and the bonnet edge under pressure, then up on
				# its own heat while it mixes away.
				var push:=(1.0-exp(-life*2.8))/2.8
				q.position=gap+car.basis.x*(0.35+1.6*push)+car.basis.z*(0.55*sin(k*2.1)+0.25*sin(k*0.7+life))+Vector3.UP*(0.15*life+0.32*life*life)
				var w:=0.22+life*0.85
				q.scale=Vector3(w*1.3,w,1)
				steam_mats[i].set_shader_parameter("fade",0.9*flow*(1.0-smoothstep(0.5,1.5,life))*smoothstep(0.0,0.08,life))
				q.visible=flow>0.04
			# Coolant: a jet for the first second, then a dribble.
			for i in DROPS:
				var k:=float(i)
				var spawn:=k*0.045
				if spawn>age:continue
				var life:=age-spawn
				var jet:=exp(-spawn/1.1)
				var v:=car.basis*Vector3(0.6+1.2*jet*h(k),-0.2+0.9*jet*h(k+3.0),(h(k+7.0)-0.5)*1.4*jet)
				var start:=core+car.basis*Vector3(0.0,-0.05,(h(k+11.0)-0.5)*0.5)
				var p:=fly(start,v,life,floor_y)
				if p.y<=floor_y+0.001 and life>0.6:continue
				drops[i].position=p
				drops[i].visible=true
			var spot:=car*Vector3(e["local"].x-0.1,0.0,0.0)
			puddle.position=Vector3(spot.x,floor_y-0.009,spot.z)
			var r:=minf(0.85,0.07+0.26*sqrt(maxf(0.0,age-0.3)))
			puddle.scale=Vector3(r*2.0,1.0,r*1.6)
			puddle.visible=age>0.3
	if parts.has("condenser"):
		var e:Dictionary=parts.condenser
		var age:=now-float(e.time)
		if age>=0.0 and age<1.2:
			# Refrigerant escapes as a short white burst.
			var at:Vector3=e.at
			for i in flash.size():
				var k:=float(i)
				var spread:=1.0-exp(-age*6.0)
				flash[i].position=at+Vector3(0.35*spread*(0.6+h(k)),0.25*spread*h(k+1.0)+0.1,(h(k+2.0)-0.5)*1.3*spread)+offset
				var w:=0.2+spread*0.9
				flash[i].scale=Vector3(w*1.3,w,1)
				flash[i].visible=true
			flash_mat.set_shader_parameter("alpha_scale",0.7*(1.0-smoothstep(0.15,1.2,age)))
			flash_mat.set_shader_parameter("phase",age)
	var n:=0
	for key in ["lamp_L","lamp_R"]:
		if not parts.has(key):
			n+=SHARDS
			continue
		var e:Dictionary=parts[key]
		var age:=now-float(e.time)
		var side:=-1.0 if key=="lamp_L" else 1.0
		for i in SHARDS:
			var b:=shards[n]
			n+=1
			if age<0.0:continue
			var k:=float(i)+side*31.0
			var severity:=clampf(float(e.get("extra",15.0))/22.0,0.18,1.0)
			var v:=Vector3(-0.12-0.86*h(k),0.13+0.88*h(k+1.0),side*(0.31+1.08*h(k+2.0)))*severity
			b.position=fly(e.at+offset,v,age,floor_y)
			b.rotation=Vector3(k+age*9.0*h(k+4.0),k*2.0+age*6.0,age*7.0) if b.position.y>floor_y+0.002 else Vector3(PI/2,k,0)
			b.visible=true
	if parts.has("cover_off"):
		var e:Dictionary=parts.cover_off
		var age:=now-float(e.time)
		if age>=0.0:
			for i in chunks.size():
				var k:=float(i)
				# Torn-off cover pieces mostly drop at the nose.
				var v:=Vector3(-0.1-0.52*h(k+5.0),0.1+0.5*h(k+6.0),(h(k+8.0)-0.5)*1.6)
				var start:Vector3=e.at+offset+Vector3(0.0,(h(k+9.0)-0.5)*0.2,(h(k)-0.5)*1.2)
				chunks[i].position=fly(start,v,age,floor_y)
				chunks[i].rotation=Vector3(k,k*1.7,k*0.6)+Vector3(age*5.0,age*3.0,0.0) if chunks[i].position.y>floor_y+0.002 else Vector3(PI/2,k,0)
				chunks[i].visible=true
	for key in ["tyre_L","tyre_R"]:
		if not parts.has(key):continue
		var e:Dictionary=parts[key]
		var age:=now-float(e.time)
		if age<0.0 or age>0.9:continue
		for i in burst.size():
			var k:=float(i)
			var spread:=1.0-exp(-age*7.0)
			burst[i].position=e.at+offset+Vector3((h(k)-0.5)*0.6*spread,0.05+0.3*spread*h(k+1.0),(h(k+2.0)-0.5)*0.9*spread)
			var w:=0.15+spread*0.6
			burst[i].scale=Vector3(w*1.4,w,1)
			burst[i].visible=true
		burst_mat.set_shader_parameter("alpha_scale",0.65*(1.0-smoothstep(0.2,0.9,age)))
		burst_mat.set_shader_parameter("phase",age)
