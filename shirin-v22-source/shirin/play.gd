extends Node3D
const K=2.2
const START=Vector3(-115,.55,96.7)*K
var car:Car
var hero:Hero
var cam=Camera3D.new()
var driving=true
var ready_now=false
var yaw=PI/2
var pitch=.25
var travel=0.
var water_mat=ShaderMaterial.new()
var mirror=preload("res://shirin/mirror.gd").new()
var status=Label.new()
var guide=Label.new()
var engine=AudioStreamPlayer.new()
var fx=AudioStreamPlayer.new()
var clock=0.
var places=[]
var tree_groups={}
var overhead=false
var view_id=0
const VIEWS=[
 [Vector3(25,4,137),Vector3(13,7,89)],
 [Vector3(-4,10,99),Vector3(38,14,65)],
 [Vector3(51,24,-96),Vector3(-29,18,-131)],
 [Vector3(-115,58,153),Vector3(-5,2,49)],
 [Vector3(-113.5,.83,100.4),Vector3(-128.,1.1,100.65)],
 [Vector3(272.,39.,119.),Vector3(354.,9.,13.)]
]
var high=false
var message=""
var until=0
var sun=DirectionalLight3D.new()
var shapes=0
var forest=[]
var land=preload("res://shirin/land.gd").new()
var summer=preload("res://shirin/summer.gd").new()
var finish=preload("res://shirin/finish.gd").new()
var crowd=preload("res://shirin/crowd.gd").new()
func _ready():
 var layer=CanvasLayer.new()
 add_child(layer)
 for t in [status,guide]:
  layer.add_child(t)
  t.add_theme_font_size_override("font_size",18)
  t.add_theme_constant_override("outline_size",5)
  t.add_theme_color_override("font_outline_color",Color("0d1b25"))
 status.position=Vector2(22,18)
 guide.position=Vector2(22,49)
 status.text="QIROL SHAHAR    /    SHIRIN"
 guide.text="Ko‘chalar va transport yuklanmoqda…"
 await get_tree().process_frame
 await get_tree().process_frame
 for key in {"move_fwd":KEY_W,"move_back":KEY_S,"move_left":KEY_A,"move_right":KEY_D,"jump":KEY_SPACE,"sprint":KEY_SHIFT,"walk":KEY_ALT,"enter":KEY_F,"handbrake":KEY_SPACE}:
  if not InputMap.has_action(key):
   InputMap.add_action(key)
   var ev=InputEventKey.new()
   ev.physical_keycode={"move_fwd":KEY_W,"move_back":KEY_S,"move_left":KEY_A,"move_right":KEY_D,"jump":KEY_SPACE,"sprint":KEY_SHIFT,"walk":KEY_ALT,"enter":KEY_F,"handbrake":KEY_SPACE}[key]
   InputMap.action_add_event(key,ev)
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
 var world=WorldEnvironment.new()
 var env=Environment.new()
 env.background_mode=Environment.BG_SKY
 env.sky=Sky.new()
 env.sky.sky_material=ProceduralSkyMaterial.new()
 env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
 env.ambient_light_energy=.65
 env.tonemap_mode=Environment.TONE_MAPPER_ACES
 world.environment=env
 add_child(world)
 sun.rotation_degrees=Vector3(-49,-30,0)
 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=76
 sun.light_energy=1.55
 summer.light(env,sun)
 get_viewport().msaa_3d=Viewport.MSAA_2X
 add_child(sun)
 add_child(cam)
 cam.fov=66
 cam.near=.18
 cam.far=5200.
 cam.current=true
 finish.setup(self)
 var grove_bodies={}
 var trunks=CylinderShape3D.new()
 trunks.height=3.3
 trunks.radius=.19
 for n in city.find_children("*","MeshInstance3D",true,false):
  summer.surface(n)
  var nm=str(n.name)
  var tree=nm.begins_with("Chinor") or nm.contains("Canopy") or nm.contains("Grove") or nm.begins_with("V9 Shrub")
  var detail=nm.begins_with("V13") or nm.begins_with("V12") or nm.contains("Workout") or nm.contains("Football")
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
 hero=Hero.new()
 hero.collision_mask=9
 add_child(hero)
 finish.dress(hero.model)
 hero.hold=true
 hero.visible=false
 car=Car.create("chevrolet_gentra",-1,Color(.032,.045,.064))
 add_child(car)
 car.collision_mask=9
 summer.polish(car)
 add_child(engine)
 add_child(fx)
 var loop=load("res://sfx/engines/su-low/engine_on_1500.wav").duplicate()
 loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
 loop.loop_end=int(loop.get_length()*loop.mix_rate)
 engine.stream=loop
 engine.volume_db=-17
 engine.play()
 reset_vehicle()
 ready_now=true
 refresh()
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 print("SHIRIN_READY ",shapes," ",tree_groups.size())
func notice(t):
 message=t
 until=Time.get_ticks_msec()+2400
func reset_vehicle():
 car.global_transform=Transform3D(Basis(Vector3.UP,-PI/2),START)
 car.linear_velocity=Vector3.ZERO
 car.angular_velocity=Vector3.ZERO
 car.reset_physics_interpolation()
 car.repair()
 car.sleeping=false
 driving=true
 hero.visible=false
 hero.hold=true
 hero.position=START
 yaw=PI/2
 pitch=.25
 overhead=false
 view_id=0
 update_cam(1.)
func door():
 if overhead:return
 if driving:
  if car.linear_velocity.length()>1.8:
   notice("Avval mashinani to‘xtating")
   return
  var pos=car.door_point()+car.basis.x*.34
  var ray=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*1.3,pos-Vector3.UP*3.,1,[car.get_rid()])
  var hit=get_world_3d().direct_space_state.intersect_ray(ray)
  if hit.is_empty() or hit.normal.y<.65:
   notice("Chiqish uchun tekis joy toping")
   return
  hero.global_position=hit.position+Vector3.UP*.06
  hero.velocity=Vector3.ZERO
  hero.hold=false
  hero.visible=true
  hero.reset_physics_interpolation()
  driving=false
  engine.volume_db=-28
 else:
  if hero.global_position.distance_to(car.global_position)>4.2:
   notice("Gentra yoniga boring")
   return
  hero.hold=true
  hero.visible=false
  car.sleeping=false
  driving=true
  engine.volume_db=-17
 car.swing_door(.55)
 fx.stream=load("res://assets/sfx/door_shut.mp3" if driving else "res://assets/sfx/door_open.mp3")
 fx.play()
func _input(e):
 if not ready_now:return
 if e is InputEventMouseButton and e.pressed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not overhead:
  yaw-=e.relative.x*.003
  pitch=clamp(pitch+e.relative.y*.0025,-.15,1.16)
 if e is InputEventKey and e.pressed and not e.echo:
  match e.keycode:
   KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
   KEY_F:door()
   KEY_R:reset_vehicle()
   KEY_F7:
    guide.visible=not guide.visible
    status.visible=guide.visible
   KEY_F11:
    var win=get_window()
    win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
   KEY_F6:
    view_id=(view_id+1)%(VIEWS.size()+1)
    overhead=view_id>0
    hero.hold=driving or overhead
    update_cam(.0)
    refresh()
   KEY_M:
    view_id=0
    overhead=not overhead
    update_cam(.0)
    hero.hold=driving or overhead
    refresh()
   KEY_H:
    fx.stream=load("res://assets/sfx/horn.mp3")
    fx.play()
   KEY_L:
    high=not high
    for batch in land.trees_far:batch.visibility_range_begin=421 if high else 248
    for batch in forest:batch.visibility_range_end=440 if high else 265
    refresh()
    notice("Uzoq ko‘rish" if high else "Yengil rejim")
var group_states={}
func refresh():
 var p=cam.global_position
 finish.trees(p,forest)
 finish.occlusion.visible=not overhead or view_id>0
 sun.directional_shadow_max_distance=clampf(165.+p.y*3.1,170.,1150.)
 var air=clampf((p.y-36.)/360.,0.,1.)
 get_viewport().world_3d.environment.fog_density=lerpf(.00045,.000056,air)
 for key in tree_groups:
  var dist=Vector2(p.x,p.z).distance_to((Vector2(key)+Vector2(.5,.5))*64.)
  var active=(not overhead or view_id>0) and dist<(390. if high else 185.)
  var state=0 if not active else (2 if dist<95 else 1)
  if group_states.get(key,-1)==state:continue
  group_states[key]=state
  for n in tree_groups[key]:
   n.visible=active
   n.cast_shadow=1 if dist<95 else 0
func _physics_process(dt):
 if not ready_now:return
 if not overhead:summer.move(dt,car.position,hero.position)
 if driving and not overhead:
  car.drive(dt,Input.get_axis("move_back","move_fwd"),Input.get_axis("move_right","move_left"),Input.is_action_pressed("handbrake"))
  engine.pitch_scale=clamp(.67+fmod(car.linear_velocity.length(),10.)*.088+abs(car.engine_force)*.000035,.62,1.8)
  if car.linear_velocity.length()>1.2:
   yaw=lerp_angle(yaw,atan2(-car.basis.z.x,-car.basis.z.z),1.-exp(-3.8*dt))
  hero.position=car.position
 else:
  car.drive(dt,0.,0.,true)
  hero.cam_yaw=yaw
 if min(car.position.y,hero.position.y)<-6:reset_vehicle()
 update_cam(dt)
 crowd.advance(dt,cam.position)
func update_cam(dt):
 if overhead:
  if view_id>0:
   cam.near=.45
   cam.position=VIEWS[view_id-1][0]*K
   cam.look_at(VIEWS[view_id-1][1]*K)
   return
  cam.near=25.
  cam.position=Vector3(0,680,310)*K
  cam.look_at(Vector3.ZERO)
  return
 cam.near=.18
 var target=car.global_position+Vector3.UP*1.12 if driving else hero.global_position+Vector3.UP*1.47
 var goal=target+Basis(Vector3.UP,yaw)*Vector3(0,sin(pitch),cos(pitch))*(6.8 if driving else 3.4)
 var ray=PhysicsRayQueryParameters3D.create(target,goal,1,[car.get_rid(),hero.get_rid()])
 var result=get_world_3d().direct_space_state.intersect_ray(ray)
 if result:goal=result.position.lerp(target,.075)
 cam.position=goal
 if goal.distance_to(target)>.05:cam.look_at(target)
func _process(dt):
 if not ready_now:return
 travel+=.67*dt
 if mirror.surface:mirror.track(cam,high,dt)
 water_mat.set_shader_parameter("travel",travel)
 clock+=dt
 if clock>.28:
  refresh()
  clock=0
 status.text="SHIRIN    /    "+("SAYR  %d / 6"%view_id if view_id>0 else ("XARITA" if overhead else ("GENTRA    %d km/h"%int(car.speed_kmh()) if driving else "PIYODA")))
 guide.text=message if Time.get_ticks_msec()<until else ("F6  Keyingi manzara     M  Qaytish" if overhead else "WASD  Harakat     F  "+("Tushish" if driving else "Minish")+"     R  Tiklash     M  Xarita     L  Sifat     F6  Sayr     F8  Shahar")
