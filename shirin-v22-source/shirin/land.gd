extends Node3D
var rng=RandomNumberGenerator.new()
var batches={}
var trees_far=[]
var structures=0
func _ready():
 rng.seed=62391
 if not get_parent().has_method("build"):hills()
 rooftops()
func hills():
 var noise=FastNoiseLite.new()
 noise.seed=419
 noise.frequency=.00092
 noise.fractal_octaves=6
 noise.fractal_type=FastNoiseLite.FRACTAL_RIDGED
 noise.fractal_gain=.43
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var ring=840
 for j in range(71):
  var u=j/70.
  for i in ring:
   var a=TAU*i/ring
   var x=(1750.+u*2520.)*cos(a)
   var z=(900.+u*2560.)*sin(a)
   var m=maxf(absf(x)/1900.,absf(z)/1240.)
   var t=smoothstep(.99,1.7,m)
   var peak=clampf(.62+.31*sin(a*3.-.8)+.18*cos(a*8.),.18,1.)
   var y=-5.+t*(22.+(noise.get_noise_2d(x,z)+.88)*u*189.*peak)
   var snow=smoothstep(453.,583.,y+noise.get_noise_2d(x*3.,z*3.)*63.)
   var c=Color("66664a").lerp(Color("877669"),smoothstep(0.,260.,y)).lerp(Color("e6e6d9"),snow)
   st.set_color(c)
   st.set_uv(Vector2(x,z)*.009)
   st.add_vertex(Vector3(x,y,z))
   if j>0:
    var k=j*ring+i
    var b=j*ring+(i+1)%ring
    for idx in [k-ring,k,b,b,b-ring,k-ring]:st.add_index(idx)
 st.generate_normals()
 var m=MeshInstance3D.new()
 m.mesh=st.commit()
 var mat=ShaderMaterial.new()
 mat.shader=preload("res://shirin/ridge.gdshader")
 mat.set_shader_parameter("rock",load("res://Shirin-V14_Travertine.png"))
 m.material_override=mat
 m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(m)
func block(p,size,color,tilt=0.):
 var id=Vector2i(floor(p.x/225.),floor(p.z/225.))
 if not batches.has(id):batches[id]=[]
 batches[id].append([Transform3D(Basis(Vector3.RIGHT,tilt)*Basis.from_scale(size),p),Color(color)])
func rooftops():
 for loc in preload("res://shirin/roofs.gd").SITES:
  if rng.randf()>.37:continue
  var base=Vector3(loc.x,loc.y,loc.z)
  var k=minf(1.45,loc.w*.45)
  structures+=1
  if rng.randf()<.44:
   for col in [-1,0,1]:
    var pt=base+Vector3(col*k,0.,0.)
    block(pt+Vector3.UP*.22,Vector3(.12,.44,.16),"514d46")
    block(pt+Vector3.UP*.52,Vector3(.99*k,.07,1.38*k),"9b9a91",-.29)
    block(pt+Vector3(0,.563,-.013),Vector3(.91*k,.032,1.30*k),"1e3447",-.29)
  else:
   block(base+Vector3.UP*.11,Vector3(2.25,.22,1.69)*k,"514f49")
   block(base+Vector3.UP*.48*k,Vector3(2.1,.78,1.4)*k,"aaa59b")
   block(base+Vector3.UP*.90*k,Vector3(2.16,.09,1.45)*k,"cccac2")
   for j in [-1,1]:
    block(base+Vector3(.5*j,.964,0)*k,Vector3(.75,.05,.86)*k,"373b40")
    block(base+Vector3(.5*j,.50,.701)*k,Vector3(.77,.47,.018)*k,"54575a")
 var box=BoxMesh.new()
 var mat=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true
 mat.roughness=.55
 box.material=mat
 for key in batches:
  var mm=MultiMesh.new()
  mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.use_colors=true
  mm.mesh=box
  mm.instance_count=batches[key].size()
  for i in mm.instance_count:
   mm.set_instance_transform(i,batches[key][i][0])
   mm.set_instance_color(i,batches[key][i][1])
  var group=MultiMeshInstance3D.new()
  group.multimesh=mm
  group.visibility_range_end=1340.
  add_child(group)
 batches.clear()
func plant_far(groups):
 for kind in ["linden","poplar"]:
  var mesh=load("res://props_lite/tree_"+kind+"_imp.res")
  var distant=mesh.surface_get_material(0).duplicate()
  distant.set_shader_parameter("brightness",.29)
  for key in groups:
   if key.y!=int(kind=="poplar"):continue
   var data=MultiMesh.new()
   data.transform_format=MultiMesh.TRANSFORM_3D
   data.mesh=mesh
   data.instance_count=groups[key].size()
   for i in data.instance_count:data.set_instance_transform(i,groups[key][i])
   var batch=MultiMeshInstance3D.new()
   batch.multimesh=data
   batch.material_override=distant
   batch.visibility_range_begin=248.
   batch.visibility_range_end=2550.
   batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   add_child(batch)
   trees_far.append(batch)
func understory(groups):
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for axis in [Vector3.RIGHT,Vector3.BACK]:
  var pts=[-axis*.5,axis*.5,axis*.5+Vector3.UP,-axis*.5+Vector3.UP]
  var uv=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
  for i in [0,1,2,0,2,3]:
   st.set_normal(Vector3.UP)
   st.set_uv(uv[i])
   st.add_vertex(pts[i])
 var grass=st.commit()
 var mat=ShaderMaterial.new()
 mat.shader=preload("res://shaders/tuft.gdshader")
 mat.set_shader_parameter("tex",load("res://assets/trees/grass_tuft.webp"))
 mat.set_shader_parameter("tint",Vector3(.83,.88,.63))
 grass.surface_set_material(0,mat)
 for key in groups:
  var data=MultiMesh.new()
  data.transform_format=MultiMesh.TRANSFORM_3D
  data.use_custom_data=true
  data.mesh=grass
  data.instance_count=groups[key].size()*12
  var count=0
  for tree in groups[key]:
   for j in 12:
    var h=rng.randf_range(.26,.55)
    var loc=tree.origin+Vector3(rng.randf_range(-1.75,1.75),-.05,rng.randf_range(-1.75,1.75))
    data.set_instance_transform(count,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(h*1.65,h,h*1.65)),loc))
    data.set_instance_custom_data(count,Color(rng.randi_range(0,3),0.,0.,1.))
    count+=1
  var patch=MultiMeshInstance3D.new()
  patch.multimesh=data
  patch.visibility_range_end=87.
  patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(patch)
