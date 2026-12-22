extends "res://lab/vehicle.gd"
## A car of the live range. The look is vehicle.gd's; the body is one mesh per material, tied to the solver's net
## (live.gdshaderinc), so whatever the solver does to the metal is what is drawn.
const Solver:=preload("res://lab/live_solver.gd")
const WheelFinish:=preload("res://lab/live_wheel.gdshader")
const WIDTH:=1024                 # texels per row of the node texture
const FE_GAP:=0.045
static var _baked:={}             # car -> {groups, shade, front, back}: shared by every copy of the car
var solver:RefCounted
var net:=PackedFloat32Array()
var number:=-1                    # of this car in its world
var node_image:Image
var node_texture:ImageTexture
var live_mats:Array[ShaderMaterial]=[]
var skins:Array[MeshInstance3D]=[]
var rims:=[]                      # per wheel: [hub, wheel number, materials, offset]
var last:=PackedFloat32Array()
var reach:=AABB()                 # of everything drawn, pieces that came off too
var whole:=AABB()                 # of what still holds together
var depth:=PackedFloat32Array([0,0,0,0])      # how far it was driven in, m: front, rear, side (left below zero), top
var shown_bent:=false
var model_id:=0

func make(with:RefCounted,id:int,serial:=0)->bool:
	live=true
	model_id=id
	solver=with
	net=Solver.model(solver,id,D.CARS[id][1])
	if net.size()<28:return false
	build(id,serial)
	_dress(id)
	_rims()
	show_nodes(PackedFloat32Array())
	return true

## Width in metres of a model, before any car of it stands somewhere.
static func wide(with:RefCounted,id:int)->float:
	var n:=Solver.model(with,id,D.CARS[id][1])
	return n[7] if n.size()>7 else 1.8

# -------------------------------------------------------------------------------------------------- the visible model
func _dress(id:int)->void:
	var groups:={}
	var order:=[]
	var known:={}
	for mat in materials:known[mat]=true
	for obj in Car._meshes(pivot):
		var m:=obj as MeshInstance3D
		if m==null or not m.mesh:continue
		var xf:=Car._rel_xform(m,pivot)
		var plate:=m.material_override as ShaderMaterial
		for i in m.mesh.get_surface_count():
			var mat:=(plate if plate else m.get_surface_override_material(i)) as ShaderMaterial
			if mat==null or not known.has(mat):continue
			var src:=m.mesh.surface_get_material(i)
			var door:=0
			for d in doors:
				if d[0]==m or (d[0] as Node).is_ancestor_of(m):door=2 if d[2]==0 else 4
			var key:=str([src.get_instance_id() if src else mat.get_instance_id(),door,mat.shader.get_instance_id()])
			if not groups.has(key):
				groups[key]={mat=mat,parts=[],kind=door+(1 if mat.get_shader_parameter("glazing")==true and not plate else 0),plate=plate!=null}
				order.append(key)
			groups[key].parts.append([m,i,xf])
	if not _baked.has(id):_baked[id]=_bake(id,groups,order)
	var baked:Dictionary=_baked[id]
	for i in order.size():
		var g:Dictionary=groups[order[i]]
		if i>=baked.groups.size() or baked.groups[i]==null:continue
		var skin:=MeshInstance3D.new()
		skin.mesh=baked.groups[i]
		skin.material_override=g.mat
		skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(skin)
		skins.append(skin)
		g.mat.set_shader_parameter("to_body",Transform3D.IDENTITY)
		g.mat.set_shader_parameter("from_body",Transform3D.IDENTITY)
		live_mats.append(g.mat)
	for obj in Car._meshes(pivot):
		if known.has((obj as MeshInstance3D).material_override) and not obj in skins:obj.queue_free()
	body.queue_free()
	materials=live_mats.duplicate()
	var shade:=ShaderMaterial.new()
	shade.shader=preload("res://lab/live_shade.gdshader")
	shade.set_shader_parameter("fe_gap",FE_GAP)
	var caster:=MeshInstance3D.new()
	caster.mesh=baked.shade
	caster.material_override=shade
	caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	pivot.add_child(caster)
	skins.append(caster)
	live_mats.append(shade)

func _bake(id:int,groups:Dictionary,order:Array)->Dictionary:
	var model:=int(net[0])
	var out:={groups=[]}
	var rest:PackedFloat32Array=solver.run(Solver.REST,Solver.NO_FLOATS,PackedInt32Array([model]))
	var ns:=int(rest[0])
	var nt:=int(rest[1])
	var at:=Solver.vectors(rest.slice(2,2+3*ns))
	var tri:=rest.slice(2+3*ns,2+3*ns+4*nt).to_byte_array().to_int32_array()
	# how far the bumpers reach where the plates sit
	for key in order:
		var g:Dictionary=groups[key]
		if not g.plate:continue
		var panel:MeshInstance3D=g.parts[0][0]
		var side:=signf(panel.position.x)
		var reach:=-1.0
		for p in at:
			if absf(p.z)<0.30 and absf(p.y-panel.position.y)<0.09:reach=maxf(reach,p.x*side)
		if reach>0.5:panel.position.x=side*(reach+0.014)
		g.parts[0][2]=panel.transform
	for key in order:
		var g:Dictionary=groups[key]
		var places:=PackedVector3Array()
		var normals:=PackedVector3Array()
		var uvs:=PackedVector2Array()
		var index:=PackedInt32Array()
		for part in g.parts:
			var arrays:Array=(part[0] as MeshInstance3D).mesh.surface_get_arrays(part[1])
			var xf:Transform3D=part[2]
			var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var base:=places.size()
			places.append_array(xf*p)
			var straight:=Transform3D(xf.basis.inverse().transposed(),Vector3.ZERO)
			normals.append_array(straight*(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			var uv:=PackedVector2Array()
			if arrays[Mesh.ARRAY_TEX_UV]!=null:uv=arrays[Mesh.ARRAY_TEX_UV]
			uv.resize(p.size())
			uvs.append_array(uv)
			var idx:=PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX]!=null:idx=arrays[Mesh.ARRAY_INDEX]
			else:
				idx.resize(p.size())
				for k in p.size():idx[k]=k
			if base>0:
				for k in idx.size():idx[k]+=base
			index.append_array(idx)
		if index.size()<3:
			out.groups.append(null)
			continue
		var head:=PackedFloat32Array([1,0,0,0,1,0,0,0,1,0,0,0])
		head.append_array(places.to_byte_array().to_float32_array())
		var ints:=PackedInt32Array([model,g.kind,0])
		ints.append_array(index)
		var made:PackedFloat32Array=solver.run(Solver.MESH,head,ints)
		if made.size()<2 or made[0]<3:
			out.groups.append(null)
			continue
		var fine:=[]
		fine.resize(Mesh.ARRAY_MAX)
		fine[Mesh.ARRAY_VERTEX]=Solver.vectors(solver.run(Solver.ATTR,places.to_byte_array().to_float32_array(),PackedInt32Array([3,0])))
		fine[Mesh.ARRAY_NORMAL]=Solver.vectors(solver.run(Solver.ATTR,normals.to_byte_array().to_float32_array(),PackedInt32Array([3,1])))
		fine[Mesh.ARRAY_TEX_UV]=Solver.pairs(solver.run(Solver.ATTR,uvs.to_byte_array().to_float32_array(),PackedInt32Array([2,0])))
		fine[Mesh.ARRAY_CUSTOM0]=solver.run(Solver.TIE,Solver.NO_FLOATS,Solver.NO_INTS)
		fine[Mesh.ARRAY_INDEX]=(solver.run(Solver.INDEX,Solver.NO_FLOATS,Solver.NO_INTS) as PackedFloat32Array).to_byte_array().to_int32_array()
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,fine,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.groups.append(mesh)
	# where every node was, for the shaders
	var all:PackedFloat32Array=solver.run(Solver.REST,Solver.NO_FLOATS,PackedInt32Array([model,1]))
	var nn:=all.size()/3
	var from:=Vector3.INF
	var to:=-Vector3.INF
	for p in Solver.vectors(all):
		from=from.min(p)
		to=to.max(p)
	out.whole=AABB(from,to-from)
	var rows:=(nn+WIDTH-1)/WIDTH
	all.resize(rows*WIDTH*3)
	out.rest=ImageTexture.create_from_image(Image.create_from_data(WIDTH,rows,false,Image.FORMAT_RGBF,all.to_byte_array()))
	# the net itself for the sun's shadow, without the glass
	var tie:=PackedFloat32Array()
	tie.resize(4*ns)
	for i in ns:
		tie[4*i]=i
		tie[4*i+1]=i
		tie[4*i+2]=i
	var faces:=PackedInt32Array()
	for i in nt:
		if tri[4*i+3] in [8,9,10,11,15]:continue
		faces.append(tri[4*i])
		faces.append(tri[4*i+1])
		faces.append(tri[4*i+2])
	var flat:=[]
	flat.resize(Mesh.ARRAY_MAX)
	flat[Mesh.ARRAY_VERTEX]=at
	flat[Mesh.ARRAY_CUSTOM0]=tie
	flat[Mesh.ARRAY_INDEX]=faces
	out.shade=ArrayMesh.new()
	out.shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,flat,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out

func _rims()->void:
	rims.clear()
	for w in wheels:
		var hub:Node3D=w[0]
		var k:=(0 if w[1].x>0.0 else 2)+(0 if w[1].z<0.0 else 1)
		var mats:=[]
		for obj in Car._meshes(hub):
			var m:=obj as MeshInstance3D
			var xf:=Car._rel_xform(m,hub)
			for i in m.mesh.get_surface_count():
				var src:=m.get_active_material(i)
				if not src is StandardMaterial3D:continue
				var std:=src as StandardMaterial3D
				var mat:=ShaderMaterial.new()
				mat.shader=WheelFinish
				mat.set_shader_parameter("tint",std.albedo_color)
				if std.albedo_texture:mat.set_shader_parameter("albedo_map",std.albedo_texture)
				if std.roughness_texture:mat.set_shader_parameter("orm_map",std.roughness_texture)
				mat.set_shader_parameter("metal",std.metallic)
				mat.set_shader_parameter("rough",std.roughness)
				mat.set_shader_parameter("shine",std.metallic_specular)
				mat.set_shader_parameter("to_hub",xf)
				mat.set_shader_parameter("from_hub",xf.affine_inverse())
				mat.set_shader_parameter("radius",net[8+5*k+3])
				m.set_surface_override_material(i,mat)
				mats.append(mat)
		var home:=Vector3(net[8+5*k],net[8+5*k+1],net[8+5*k+2])
		rims.append([hub,k,mats,w[1]-home])

# -------------------------------------------------------------------------------------------------- every frame
## The nodes' texture (half floats, see live.gdshaderinc). Empty: the car as it was made, drawn without the net.
func show_nodes(raw:PackedFloat32Array)->void:
	var nn:=int(net[1])
	var rows:=(2*nn+4+WIDTH-1)/WIDTH
	var bent:=raw.size()==rows*WIDTH*2
	if bent:
		var bytes:=raw.to_byte_array()
		if node_image==null:
			node_image=Image.create_from_data(WIDTH,rows,false,Image.FORMAT_RGBAH,bytes)
			node_texture=ImageTexture.create_from_image(node_image)
			for mat in live_mats:
				mat.set_shader_parameter("live_nodes",node_texture)
				mat.set_shader_parameter("live_rest",_baked[model_id].rest)
		else:
			node_image.set_data(WIDTH,rows,false,Image.FORMAT_RGBAH,bytes)
			node_texture.update(node_image)
		var at:=16*nn
		var a:=Vector3(bytes.decode_half(at),bytes.decode_half(at+2),bytes.decode_half(at+4))
		var b:=Vector3(bytes.decode_half(at+8),bytes.decode_half(at+10),bytes.decode_half(at+12))
		reach=AABB(a,b-a).grow(0.35)
		var c:=Vector3(bytes.decode_half(at+16),bytes.decode_half(at+18),bytes.decode_half(at+20))
		whole=AABB(c,Vector3(bytes.decode_half(at+24),bytes.decode_half(at+26),bytes.decode_half(at+28))-c)
		for i in 4:depth[i]=bytes.decode_half(at+6+8*i)
	else:
		reach=AABB(Vector3(-net[5]*0.5,0,-net[7]*0.5),Vector3(net[5],net[6],net[7])).grow(0.2)
		whole=_baked[model_id].whole
		depth.fill(0.0)
	if bent!=shown_bent:
		shown_bent=bent
		for mat in live_mats:mat.set_shader_parameter("live_on",bent)
	for skin in skins:skin.custom_aabb=reach

static func spin(o:PackedFloat32Array,at:int)->Quaternion:
	var q:=Quaternion(o[at],o[at+1],o[at+2],o[at+3])
	return q.normalized() if q.length_squared()>1e-6 else Quaternion.IDENTITY

## Where the car and its wheels are: 120 numbers of the solver's state, from `at`.
func show_state(o:PackedFloat32Array,at:int)->void:
	pivot.transform=Transform3D(Basis(spin(o,at+4)),Vector3(o[at+1],o[at+2],o[at+3]))
	for r in rims:
		var b:int=at+40+18*int(r[1])
		var turn:=Basis(spin(o,b+3))
		var hub:Node3D=r[0]
		hub.transform=Transform3D(turn,Vector3(o[b],o[b+1],o[b+2])+turn*r[3])
		var crushed:float=o[b+9]
		var soft:bool=o[b+8]>0.5
		var up:=pivot.transform.basis.y if o[b+16]>0.5 and pivot.transform.basis.y.y>0.5 else Vector3.UP
		var low:=net[8+5*int(r[1])+3]-crushed-(0.055 if soft else 0.012)
		var foot:=Vector3(o[b],o[b+1],o[b+2])-up*low
		var plane:=Vector4(up.x,up.y,up.z,-up.dot(foot)) if o[b+16]>0.5 else Vector4(0,1,0,1000)
		for mat in r[2]:
			mat.set_shader_parameter("dent",crushed)
			mat.set_shader_parameter("dent_too",crushed if o[b+8]>1.5 else 0.0)
			mat.set_shader_parameter("dent_side",Vector3(o[b+10],o[b+11],o[b+12]))
			mat.set_shader_parameter("road",plane)
	last=o.slice(at,at+120)

## Planes of the world nothing of the car is drawn beyond (normal towards the car, distance): the road, and what it is pressed against.
func keep(road:Vector4,block:Vector4)->void:
	for mat in live_mats:
		mat.set_shader_parameter("live_road",road)
		mat.set_shader_parameter("live_block",block)

## Metres per second, forward.
func pace()->float:
	return 0.0 if last.is_empty() else pivot.transform.basis.x.dot(Vector3(last[8],last[9],last[10]))
