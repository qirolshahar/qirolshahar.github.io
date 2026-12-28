extends SceneTree
func _initialize():call_deferred("run")
func run():
 change_scene_to_file("res://boot.tscn")
 await scene_changed
 while not current_scene or current_scene.scene_file_path!="res://main.tscn" or current_scene._warming or current_scene._boot_building or get_first_node_in_group("qirol_loading_screen"):await process_frame
 var main=current_scene
 var w=main.get_world_3d().direct_space_state
 var faults=0
 for x in range(-273,-266):
  var last=0.
  for d in range(532,2290):
   var h=w.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,60,-d),Vector3(x,-20,-d),1))
   var y=h.position.y if h else -40.
   if d>532 and abs(y-last)>.16:
    faults+=1
    if faults<28:print("STEP ",x," ",d," ",last," ",y," ",h.collider if h else null)
   last=y
 print("SCAN ",faults)
 var car=main.cars[0]
 main._seat_in(car)
 for dir in [-1,1]:
  var x=-270.-dir*2.0
  var z=-517. if dir<0 else -2260.
  car.global_transform=Transform3D(Basis(Vector3.UP,PI if dir<0 else 0),Vector3(x,City.hy(x,z)+.36 if dir<0 else .89,z))
  car.linear_velocity=Vector3.ZERO
  car.angular_velocity=Vector3.ZERO
  car.reset_physics_interpolation()
  main.sound._prev_vel=Vector3.ZERO
  car.repair()
  var peak=0
  var prev=Time.get_ticks_usec()
  for i in 6900:
   await physics_frame
   var now=Time.get_ticks_usec()
   if i>20:peak=max(peak,now-prev)
   prev=now
   var p=car.global_position
   if i%300==0:print("POS ",i," ",p," ",car.speed_kmh()," damage ",car.damage," dead ",car.engine_dead," stars ",main.police.hud_text()," throttle ",Input.get_action_strength("move_fwd"))
   if (dir<0 and p.z< -2250) or (dir>0 and p.z> -524):
    print("ARRIVAL damage ",car.damage," ",dir," ",p," peak_us ",peak)
    break
   if i==6899 or abs(p.x-x)>9 or p.y< -2 or main.car!=car:
    print("FAIL ",i," ",p)
    quit(2)
    return
   Input.action_press("move_fwd",clampf(((15. if p.z> -720 else 26.)-car.linear_velocity.length())*.3,0.,1.))
   var steer=clampf(dir*((x-p.x)*.13-car.linear_velocity.x*.08),-.55,.55)
   Input.action_press("move_left",maxf(steer,0.))
   Input.action_press("move_right",maxf(-steer,0.))
 print("PASS")
 quit()
