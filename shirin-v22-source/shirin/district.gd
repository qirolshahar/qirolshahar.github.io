extends Node3D
const K=2.2
const OFFSET=Vector3(170,0,-2500)
var main
var high=false
var shapes=0
var forest=[]
var tree_groups={}
var group_states={}
var overhead=false
var water_mat=ShaderMaterial.new()
var mirror=preload("res://shirin/mirror.gd").new()
var clock=0.
var travel=0.
var land=preload("res://shirin/land.gd").new()
var summer=preload("res://shirin/summer.gd").new()
var finish=preload("res://shirin/finish.gd").new()
var crowd=preload("res://shirin/crowd.gd").new()
func build(game):
 main=game
 finish.load_trees()
 var city=load("res://Shirin-V14.glb").instantiate()
 city.scale=Vector3.ONE*K
 add_child(city)
 var water=city.find_child("ZarafshonRiver",true,false)
 var origin=water.get_active_material(0)
 water_mat.shader=load("res://shirin/flow.gdshader")
 water_mat.set_shader_parameter("ripples",load("res://Shirin-V14_Ripples.png"))
 if origin is StandardMaterial3D and origin.albedo_texture:
  water_mat.set_shader_parameter("mapped",true)
  water_mat.set_shader_parameter("basin",origin.albedo_texture)
 water.material_override=water_mat
 add_child(mirror)
 if DisplayServer.get_name()!="headless":mirror.setup(water,water_mat,city)
 var grove_bodies={}
 var trunks=CylinderShape3D.new()
 trunks.height=3.3
 trunks.radius=.19
 for n in city.find_children("*","MeshInstance3D",true,false):
  summer.surface(n)
  var nm=str(n.name)
  var tree=nm.begins_with("Chinor") or nm.contains("Canopy") or nm.contains("Grove") or nm.begins_with("V9 Shrub")
  var detail=nm.begins_with("V13") or nm.begins_with("V12") or nm.contains("Workout") or nm.contains("Football")
  if not tree and not detail:
   var extent=n.get_aabb().size.length()*K
   if extent<240.:
    n.visibility_range_end=clampf(extent*10.,150.,840.)
    n.visibility_range_end_margin=15.
  if tree or detail:
   var a=n.global_transform*n.get_aabb()
   var key=Vector2i(floor(a.get_center().x/64),floor(a.get_center().z/64))
   if not tree_groups.has(key):tree_groups[key]=[]
   if nm.begins_with("Chinor"):summer.tree(n)
   else:tree_groups[key].append(n)
   if tree and a.size.y>3.5:
    if not grove_bodies.has(key):
     grove_bodies[key]=StaticBody3D.new()
     add_child(grove_bodies[key])
    var trunk=CollisionShape3D.new()
    trunk.shape=trunks
    trunk.position=n.global_position+Vector3.UP*1.65
    grove_bodies[key].add_child(trunk)
  if not tree and (nm.left(2) in ["01","02","03","04","05","06","07","08","09","14","18","19"] or detail):
   var sh=n.mesh.create_trimesh_shape()
   if sh:
    sh.backface_collision=true
    var col=CollisionShape3D.new()
    col.shape=sh
    var solid=StaticBody3D.new()
    add_child(solid)
    solid.add_child(col)
    col.global_transform=n.global_transform
    shapes+=1
 add_child(land)
 summer.woods(self)
 land.plant_far(summer.groups)
 land.understory(summer.groups)
 summer.traffic(self)
 add_child(crowd)
 crowd.prepare()
 position=OFFSET
 for item in summer.fleet:
  var kind=item[2]
  if not summer.near_models.has(kind):summer.near_models[kind]=load("res://assets/vehicles/"+kind+".glb")
 for i in range(10,36):crowd.spare.append(crowd.make_person(i))
 refresh(Vector3(0,0,2400))
 if DisplayServer.get_name()!="headless":
  # Warm shaders with the loading cover still up. Never move the player.
  var warm=Camera3D.new()
  add_child(warm)
  warm.position=Vector3(-440,12,320)
  warm.far=640.
  warm.make_current()
  refresh(warm.position)
  if mirror.surface:mirror.track(warm,false,.05)
  await RenderingServer.frame_post_draw
  warm.position=Vector3(-440,5,590)
  if mirror.surface:mirror.track(warm,false,.05)
  await RenderingServer.frame_post_draw
  main.cam.make_current()
  warm.queue_free()
  refresh(Vector3(0,0,2400))
 print("SHIRIN_LINK ",shapes," ",position)
func _physics_process(dt):
 var driver=main.car if main.car else main.hero
 if driver.global_position.z> -1150.:return
 var p=to_local(driver.global_position)
 summer.move(dt,p,to_local(main.hero.global_position))
 crowd.advance(dt,p)
func _process(dt):
 var eye=main.cam.global_position
 if eye.z> -900.:return
 travel+=dt*.67
 water_mat.set_shader_parameter("travel",travel)
 if mirror.surface:mirror.track(main.cam,high,dt)
 clock-=dt
 if clock<=0.:
  high=main.quality>=2
  refresh(to_local(eye))
  clock=.24
func refresh(p):
 finish.trees(p,forest)
 for key in tree_groups:
  var dist=Vector2(p.x,p.z).distance_to((Vector2(key)+Vector2(.5,.5))*64.)
  var active=dist<(390. if high else 185.)
  var state=0 if not active else (2 if dist<95 else 1)
  if group_states.get(key,-1)==state:continue
  group_states[key]=state
  for n in tree_groups[key]:
   n.visible=active
   n.cast_shadow=1 if dist<95 else 0
