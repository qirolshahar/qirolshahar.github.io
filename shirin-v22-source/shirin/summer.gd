extends RefCounted
const lanes=preload("res://shirin/lanes.gd").LANES
const models=["chevrolet_cobalt_2014","chevrolet_malibu_2022","hyundai_tucson_2015","toyota_corolla_2014","bmw_x4_2014","audi_q7_2015","daewoo_nexia_2"]
const paint=["e1e0d8","888f95","c9c6bc","43474d","252932","edefec","304459","703327"]
var groups={}
var rng=RandomNumberGenerator.new()
var fleet=[]
var seen={}
func light(env,sun):
 rng.seed=17061
 var sky=PanoramaSkyMaterial.new()
 sky.panorama=load("res://assets/tex/sky_env.jpg")
 sky.energy_multiplier=.92
 env.sky.sky_material=sky
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("ccddf2")
 env.ambient_light_energy=.39
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env.tonemap_exposure=.91
 env.fog_enabled=true
 env.fog_light_color=Color("bcbec2")
 env.fog_density=.00135
 env.fog_sky_affect=.14
 env.fog_light_energy=.85
 sun.rotation_degrees=Vector3(-24,48,0)
 sun.light_color=Color("ffdbac")
 sun.light_energy=1.04
 sun.directional_shadow_max_distance=168
 sun.shadow_bias=.045
 sun.shadow_normal_bias=1.1
func tree(n):
 var p=n.global_position
 var kind="poplar" if rng.randf()<.24 else "linden"
 var s=rng.randf_range(.61,.94)
 var key=Vector3i(floor(p.x/50),int(kind=="poplar"),floor(p.z/50))
 if not groups.has(key):groups[key]=[]
 groups[key].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(s,s*rng.randf_range(.92,1.21),s)),p))
 n.hide()
func woods(scene):
 for kind in ["linden","poplar"]:
  for part in ["bark","leaf"]:
   var mesh=load("res://props_lite/tree_"+kind+"_"+part+".res")
   var mat=StandardMaterial3D.new()
   mat.albedo_texture=load("res://assets/trees/"+kind+"_"+part+(".jpg" if part=="bark" else ".webp"))
   mat.roughness=.89
   mat.albedo_color=Color("77614e")
   if part=="leaf":
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    mat.alpha_scissor_threshold=.43
    mat.albedo_color=Color("9caa76") if kind=="poplar" else Color("899c6a")
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    mat.backlight_enabled=true
    mat.backlight=Color(.28,.33,.13)
    var original_tex=mat.albedo_texture
    mat=ShaderMaterial.new()
    mat.shader=preload("res://shirin/leaves.gdshader")
    mat.set_shader_parameter("leaves",original_tex)
   for key in groups:
    if key.y!=int(kind=="poplar"):continue
    var batch=MultiMeshInstance3D.new()
    var data=MultiMesh.new()
    data.transform_format=MultiMesh.TRANSFORM_3D
    data.mesh=mesh
    data.instance_count=groups[key].size()
    for i in data.instance_count:data.set_instance_transform(i,groups[key][i])
    batch.multimesh=data
    batch.material_override=mat
    batch.visibility_range_end=265
    batch.visibility_range_end_margin=15
    scene.add_child(batch)
    batch.set_meta("species",kind+"_"+part)
    batch.set_meta("center",Vector3(key.x*50.+25.,4.,key.z*50.+25.))
    batch.set_meta("simple",mesh)
    scene.forest.append(batch)
func surface(n):
 if seen.has(n.mesh):return
 seen[n.mesh]=true
 for i in n.mesh.get_surface_count():
  var m=n.mesh.surface_get_material(i)
  if not m is StandardMaterial3D:continue
  var id=m.resource_name
  if str(n.name).begins_with("01 | River") and id in ["Porcelain","Asphalt"]:
   var road=ShaderMaterial.new()
   road.shader=preload("res://shirin/road.gdshader")
   road.set_shader_parameter("paving",load("res://assets/tex/ph_asphalt_c.jpg"))
   road.set_shader_parameter("bump",load("res://assets/tex/ph_asphalt_n.jpg"))
   road.set_shader_parameter("aggregate",load("res://Shirin-V14_Tarmac.png"))
   road.set_shader_parameter("stripe",id=="Porcelain")
   n.mesh.surface_set_material(i,road)
   continue
  if str(n.name).begins_with("13 | Street"):
   var shade=ShaderMaterial.new()
   shade.shader=preload("res://shirin/posts.gdshader")
   n.set_surface_override_material(i,shade)
   continue
  if id in ["Indigo","Graphite","Basalt","Steel","Anodized bronze","Louvres"]:
   var rail=ShaderMaterial.new()
   rail.shader=preload("res://shirin/balcony.gdshader")
   rail.set_shader_parameter("district",load("res://textures/env/city_refl.jpg"))
   rail.set_shader_parameter("guardrail",id=="Indigo" or id=="Graphite")
   n.mesh.surface_set_material(i,rail)
   continue
  if id in ["Porcelain","Limestone","Zinc","Warm limestone","Pearl aluminium","Champagne aluminium","Champagne","Titanium gold"] and not str(n.name).begins_with("01 | River"):
   var stone=ShaderMaterial.new()
   stone.shader=preload("res://shirin/stone.gdshader")
   stone.set_shader_parameter("grain",load("res://Shirin-V14_Travertine.png"))
   stone.set_shader_parameter("tint",Color({"Porcelain":"cbbfaf","Limestone":"ad957d","Zinc":"656469","Warm limestone":"ac9381","Pearl aluminium":"c8c0b5"}.get(id,"a98056")))
   n.mesh.surface_set_material(i,stone)
   continue
  if id in ["Smoke","Housing","Ice","Navy"]:
   var glass=ShaderMaterial.new()
   glass.shader=preload("res://shirin/glass.gdshader")
   glass.set_shader_parameter("shops",load("res://assets/tex/shops_c.jpg"))
   glass.set_shader_parameter("panels",load("res://Shirin-V14_"+id+".png"))
   glass.set_shader_parameter("city",load("res://textures/env/city_refl.jpg"))
   glass.set_shader_parameter("shade",Color({"Smoke":"c3c9cc","Housing":"afbec2","Ice":"b3c0c9","Navy":"a8b9c2"}[id]))
   n.mesh.surface_set_material(i,glass)
   continue
  if m.has_meta("summer"):continue
  m.set_meta("summer",true)
  var tones={"Lawn":"7a8855","Paving":"99918a","Asphalt":"99958f","Porcelain":"cfc6b7","Graphite":"383838","Zinc":"646365","Limestone":"bbaa94","Steel":"726e69","Pearl aluminium":"d6ccbf","Warm limestone":"cbb695","Basalt":"565458","Lagoon":"437877","Pitch":"82938a","Louvres":"866344","Titanium gold":"ac8859","Champagne":"caad80"}
  if tones.has(id):m.albedo_color=Color(tones[id])
  if id=="Lawn" or id.begins_with("Dala"):
   var green=ShaderMaterial.new()
   green.shader=preload("res://shirin/terrain.gdshader")
   green.set_shader_parameter("turf",load("res://assets/tex/grass_c.jpg"))
   green.set_shader_parameter("earth",load("res://Shirin-V14_Sod.png"))
   green.set_shader_parameter("farmland",id!="Lawn")
   green.set_shader_parameter("tone",Color(["807548","616e42","607539","8b7741","71703d"][id.get_extension().to_int()%5]))
   n.mesh.surface_set_material(i,green)
   m.remove_meta("summer")
   continue
  if id.begins_with("Granite"):m.albedo_color=Color("867968")
  if id.begins_with("Anodized"):m.albedo_color=Color("876e50")
  if id=="Lamp":m.albedo_color=Color("787674")
  if id.begins_with("Honey"):m.albedo_color=Color("99693e")
  if id=="Sandstone" or id=="Sand":m.albedo_color=Color("b5a284")
  if id=="Larch":m.albedo_color=Color("62472a")
  if id=="Porcelain":
   m.roughness=.72
   m.metallic=.025
   m.albedo_color=Color("bdb8af")
  if id in ["Navy","Smoke","Housing","Ice","Indigo"]:
   m.roughness=.21
   m.metallic=.39
   m.albedo_color=Color("465962") if id=="Indigo" else Color("9da8ad")
   m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  if id in ["Paving","Lawn","Asphalt"]:
   m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
   m.roughness=.83
   if id!="Lawn":
    m.normal_enabled=true
    m.normal_texture=load("res://assets/tex/ph_"+("pave" if id=="Paving" else "asphalt")+"_n.jpg")
    m.normal_scale=.32
func traffic(scene):
 var occupied=[]
 for spot in lanes:
  var p=Vector3(spot.x,.247,spot.z)
  var keep=true
  for other in occupied:
   if p.distance_squared_to(other)<40:keep=false;break
  if not keep:continue
  occupied.append(p)
  var vehicle=AnimatableBody3D.new()
  vehicle.collision_mask=9
  vehicle.sync_to_physics=false
  var model=MeshInstance3D.new()
  var type=models[rng.randi()%models.size()]
  var color=Color(paint[rng.randi()%paint.size()])
  model.mesh=load("res://cars_far/"+type+".res")
  model.material_override=Car.far_mat(color)
  model.scale=Vector3.ONE*.91
  model.visibility_range_end=340
  vehicle.add_child(model)
  var box=CollisionShape3D.new()
  box.shape=BoxShape3D.new()
  box.shape.size=Vector3(4.1,1.21,1.72)
  box.position.y=.71
  vehicle.add_child(box)
  vehicle.position=p
  vehicle.rotation.y=PI if spot.y<0 else 0.
  scene.add_child(vehicle)
  var cruise=spot.y*(10.8 if abs(spot.z)<20 else 8.5)
  fleet.append([vehicle,cruise,type,color,model,null,[],cruise,null])
 for item in fleet:
  var closest=INF
  for other in fleet:
   if item[0]==other[0] or item[0].position.z!=other[0].position.z:continue
   var gap=fposmod((other[0].position.x-item[0].position.x)*signf(item[1]),2612.)
   if gap<closest:
    closest=gap
    item[8]=other[0]
var near_models={}
func move(dt,player,walker):
 for item in fleet:
  var obj=item[0]
  var dir=signf(item[1])
  var gap=200.
  if item[8]:
   gap=fposmod((item[8].position.x-obj.position.x)*dir,2612.)
  for obstacle in [player,walker]:
   var delta=obstacle-obj.position
   if abs(delta.z)<2.2 and abs(delta.y)<2.8 and delta.x*dir>0.:
    gap=minf(gap,delta.x*dir)
  var speed=minf(abs(item[1]),maxf(0.,(gap-5.8)*1.24))
  item[7]=move_toward(item[7],dir*speed,(3. if speed>abs(item[7]) else 10.)*dt)
  obj.set_meta("motion",Vector3(item[7],0,0))
  var next_x=wrapf(obj.position.x+item[7]*dt,-1342.,1270.)
  if abs(next_x-obj.position.x)>100:
   obj.position.x=next_x
   obj.reset_physics_interpolation()
  else:obj.position.x=next_x
  var dist=player.distance_squared_to(obj.position)
  if dist<54.*54. and item[5]==null:
   if not near_models.has(item[2]):near_models[item[2]]=load("res://assets/vehicles/"+item[2]+".glb")
   var full=near_models[item[2]].instantiate()
   full.scale=Vector3.ONE*.91
   obj.add_child(full)
   Car.tune_materials(full,item[3],obj)
   item[4].hide()
   item[5]=full
   for node in full.get_children():
    if node is Node3D and str(node.name).begins_with("W_"):item[6].append(node)
  elif dist>64.*64. and item[5]!=null:
   item[5].queue_free()
   item[5]=null
   item[6].clear()
   item[4].show()
  if item[5]!=null:
   for node in item[6]:node.rotate_z(-abs(item[7])*dt/.335)
func polish(car):
 for part in car._mis:
  for i in part.mesh.get_surface_count():
   var src=part.mesh.surface_get_material(i)
   if not src:continue
   var id=src.resource_name
   if id in ["Body","Body_Black","Body_Alt","Lamp_White","Lamp_Red","Tint_Black","Rim"]:
    var m=part.get_active_material(i).duplicate()
    if id.begins_with("Body"):
     m.albedo_color=Color("252b31")
     m.metallic=.53
     m.roughness=.22
    elif id=="Rim":m.albedo_color=Color("818284")
    elif id=="Tint_Black":m.albedo_color=Color("18242e")
    elif id=="Lamp_Red":
     m.albedo_color=Color("671116")
     m.emission=Color("280104")
     car.set_meta("brake_mat",m)
    else:
     m.albedo_color=Color("b6b9b9")
     m.metallic=.36
    part.set_surface_override_material(i,m)
