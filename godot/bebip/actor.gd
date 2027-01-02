extends Node3D
## Native Godot skeleton + actual V10 geometry with 101 source-rig bones.
var person: Dictionary
var rig: Skeleton3D
var model: MeshInstance3D
var mirror: MeshInstance3D
var mat: ShaderMaterial
var mirror_mat: ShaderMaterial
var poses: PackedVector3Array          ## per frame and bone: its three axes and its place
var faces: PackedFloat32Array           ## per frame: jaw, infection, blink, fear
var frame_count: int
var bone_count: int
const SHADER=preload("res://bebip/actor.gdshader")
const FABRIC=preload("res://bebip/assets/fabric.webp")
const NORMAL=preload("res://bebip/assets/normal.webp")
const FEAR_FACES=preload("res://bebip/assets/residents-fear.webp")
const CLOTH_DETAIL=preload("res://bebip/assets/cloth-detail.webp")
const SKIN_HAIR=preload("res://bebip/assets/skin-hair.webp")
const FACES=preload("res://bebip/assets/residents.webp")
const EYES=[74,79,77,78,78,82,66,71,66,70,70,74,66,71,67,70,71,71,68,72,64,74,65,71,63,63,62,64,62,64]
const LIPS=[187,192,192,191,189,188,181,182,181,182,184,186,177,178,173,176,177,180,179,181,175,181,175,182,173,177,170,172,166,174]
const ROWS=[0,239,471,703,935,1145]
static var cache: Dictionary={}
## One person out of cast.dat (made by tools/bebip_people.py from the original meshbin and posebin files, the same numbers).
## Nothing is counted vertex by vertex, so nobody stutters when the doors open.
static var _head: Dictionary={}
static var _start:=0
static func _take(f:FileAccess,at:Array)->PackedByteArray:
	f.seek(_start+int(at[0]))
	return f.get_buffer(int(at[1])).decompress(int(at[2]),FileAccess.COMPRESSION_ZSTD)
static func read(id:int)->Dictionary:
	var f:=FileAccess.open("res://bebip/cast.dat",FileAccess.READ)
	if _head.is_empty():
		_head=JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		_start=f.get_position()
	var e:Dictionary=_head.people[id]
	var b:Array=bytes_to_var(_take(f,e.mesh))
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=b[0];arr[Mesh.ARRAY_NORMAL]=b[1];arr[Mesh.ARRAY_TEX_UV]=b[2];arr[Mesh.ARRAY_TEX_UV2]=b[3]
	arr[Mesh.ARRAY_BONES]=b[8];arr[Mesh.ARRAY_WEIGHTS]=b[9];arr[Mesh.ARRAY_INDEX]=b[10]
	var mesh:=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	var still:=PackedVector3Array();still.resize(int(e.v))
	var blends:Array[Array]=[]
	for m in range(4):
		mesh.add_blend_shape(["Jaw","Infection","Blink","Fear"][m])
		var a:=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=b[4+m];a[Mesh.ARRAY_NORMAL]=still;blends.append(a)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,blends)
	var q:Array=bytes_to_var(_take(f,e.pose))
	return {"mesh":mesh,"poses":q[0],"faces":q[1]}
func setup(p:Dictionary, data:Dictionary):
	person=p
	var id=int(p.id)
	frame_count=int(data.frames)
	bone_count=data.bones.size()
	if not cache.has(id):
		# Bounded LRU prevents an entire descent from retaining all GPU meshes.
		if cache.size()>=5:cache.erase(cache.keys()[0])
		cache[id]=read(id)
	poses=cache[id].poses
	faces=cache[id].faces
	rig=Skeleton3D.new()
	add_child(rig)
	var skin=Skin.new()
	for i in range(bone_count):
		rig.add_bone(str(data.bones[i]))
		rig.set_bone_rest(i,Transform3D.IDENTITY)
		skin.add_bind(i,Transform3D.IDENTITY)
	mat=ShaderMaterial.new();mat.shader=SHADER
	mat.set_shader_parameter("fabric",FABRIC);mat.set_shader_parameter("detail_map",NORMAL);mat.set_shader_parameter("faces",FACES)
	for pair in [["coat","jacket"],["shirt","shirt"],["hair_color","hair"],["pants_color","pants"],["trim_color","detail"]]:
		var c=p[pair[1]];mat.set_shader_parameter(pair[0],Vector3(c[0],c[1],c[2]))
	mat.set_shader_parameter("cut",float(p.cut))
	mat.set_shader_parameter("fear_faces",FEAR_FACES);mat.set_shader_parameter("cloth_detail",CLOTH_DETAIL);mat.set_shader_parameter("skin_hair",SKIN_HAIR)
	mat.set_shader_parameter("fabric_kind",float(p.fabric));mat.set_shader_parameter("silver_hair",1. if p.h==4 else 0.)
	var iris=p.iris;mat.set_shader_parameter("iris",Vector3(iris[0],iris[1],iris[2]))
	var row=int(id/6)
	mat.set_shader_parameter("cell",Vector2(id%6,row))
	mat.set_shader_parameter("face_features",Vector2(EYES[id],LIPS[id]))
	mat.set_shader_parameter("face_rows",Vector2(ROWS[row],ROWS[row+1]))
	model=MeshInstance3D.new()
	model.mesh=cache[id].mesh;model.skin=skin;model.material_override=mat
	model.custom_aabb=AABB(Vector3(-2,-2,-2),Vector3(4,5,4))
	add_child(model);model.skeleton=model.get_path_to(rig)
	mirror_mat=mat.duplicate();mirror_mat.set_shader_parameter("reflection",true)
	mirror=MeshInstance3D.new();mirror.mesh=model.mesh;mirror.skin=skin;mirror.material_override=mirror_mat;mirror.custom_aabb=model.custom_aabb
	add_child(mirror);mirror.skeleton=mirror.get_path_to(rig);mirror.scale.y=-1
func animate(phase:float, run_mode:int, infection:float, tint:Vector3, brightness:float, reflect_on:bool, panic:float=.8, mouth:float=0., blend_mode:int=-1, blend_weight:float=0., clock:float=0.):
	if not is_instance_valid(rig):return
	var frame=fposmod(phase,1.0)*frame_count
	var f=int(frame);var following=(f+1)%frame_count;var u=frame-f
	var stride=bone_count*4
	var k=(run_mode*frame_count+f)*stride
	var j=(run_mode*frame_count+following)*stride
	var alt=(maxi(0,blend_mode)*frame_count+f)*stride
	var alt_next=(maxi(0,blend_mode)*frame_count+following)*stride
	var bad=(2*frame_count+f)*stride
	var bad_next=(2*frame_count+following)*stride
	var mixed=blend_mode>=0 and blend_weight>0.
	var m:=PackedVector3Array();m.resize(4)
	for i in range(bone_count):
		var a=i*4
		for h in range(4):
			var v:Vector3
			if infection<1.:
				v=poses[k+a+h].lerp(poses[j+a+h],u)
				if mixed:v=v.lerp(poses[alt+a+h].lerp(poses[alt_next+a+h],u),blend_weight)
				if infection>0.:v=v.lerp(poses[bad+a+h].lerp(poses[bad_next+a+h],u),infection)
			else:v=poses[bad+a+h].lerp(poses[bad_next+a+h],u)
			m[h]=v
		rig.set_bone_pose(i,Transform3D(m[0],m[1],m[2],m[3]))
	k=(run_mode*frame_count+f)*4;j=(run_mode*frame_count+following)*4
	bad=(2*frame_count+f)*4;bad_next=(2*frame_count+following)*4
	for i in range(4):
		var weight=lerpf(lerpf(faces[k+i],faces[j+i],u),lerpf(faces[bad+i],faces[bad_next+i],u),infection)
		if i==0:weight=clampf(.025+.19*panic+.055*sin(clock*7.+person.id)+mouth*.86+infection*.68,0.,1.)
		if i==2:weight=pow(maxf(0.,cos(clock*(1.35+int(person.id)%7*.13)+person.id*.27+1.)),118.)*(1.-infection)
		if i==3:weight=clampf(.10+.79*panic+.065*sin(clock*3.2+person.id),0.,1.)*(1.-infection)
		model.set_blend_shape_value(i,weight);mirror.set_blend_shape_value(i,weight)
	for material in [mat,mirror_mat]:
		material.set_shader_parameter("distress",panic*(1.-infection));material.set_shader_parameter("infected",infection);material.set_shader_parameter("lighting",tint);material.set_shader_parameter("brightness",brightness)
	mirror.visible=reflect_on
