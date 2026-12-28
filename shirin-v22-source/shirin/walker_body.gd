extends RigidBody3D
const HALF=.89
var actor:Ped
var timer=0.
var axis=Vector3.RIGHT
var impacts=0
var contacts=0
var speed=0.
var lean=0.
var heading=Vector3.FORWARD
var cooldown=0.
func bind(p):
 actor=p
 mass=64. if p.female else 73.
 continuous_cd=true
 max_contacts_reported=10
 contact_monitor=true
 can_sleep=false
 physics_material_override=PhysicsMaterial.new()
 physics_material_override.friction=.36
 physics_material_override.bounce=.015
 var cs=CollisionShape3D.new()
 cs.shape=CapsuleShape3D.new()
 cs.shape.height=2.*HALF
 cs.shape.radius=.275
 add_child(cs)
 body_entered.connect(touch)
 park()
func park():
 collision_layer=0
 collision_mask=0
 freeze=true
 timer=0.
 cooldown=0.
 lean=0.
 actor.basis=Basis.IDENTITY
 actor.state="walk"
func spawn(pos):
 freeze=false
 lock_rotation=true
 collision_layer=8
 collision_mask=9
 transform=Transform3D(Basis.IDENTITY,pos+Vector3.UP*(HALF+.01))
 linear_velocity=Vector3.ZERO
 angular_velocity=Vector3.ZERO
 reset_physics_interpolation()
func touch(obj):
 if not (obj is VehicleBody3D or obj is AnimatableBody3D or obj is CharacterBody3D):return
 contacts+=1
 if timer>0. or cooldown>0.:return
 var v=Vector3.ZERO
 if obj is VehicleBody3D:v=obj.linear_velocity
 elif obj is CharacterBody3D:v=obj.velocity
 else:v=obj.get_meta("motion",Vector3.ZERO)
 v.y=0.
 var toward=global_position-obj.global_position
 toward.y=0.
 var closing=maxf(0.,(v-actor.vel).dot(toward.normalized()))
 if closing<.6:return
 cooldown=.52
 lean=minf(.38,closing*.09)
 if obj is CharacterBody3D or closing<3.3:return
 impacts+=1
 speed=closing
 timer=3.5
 actor.state="knocked"
 axis=Vector3.UP.cross(v.normalized()).normalized()
 if axis.length_squared()<.5:axis=Vector3.RIGHT
 if actor._feet:actor._feet.reset()
func advance(dt,target):
 cooldown=maxf(0.,cooldown-dt)
 var v=linear_velocity
 var flat=Vector3(v.x,0,v.z)
 var pos=position-basis.y*HALF
 if timer>0.:
  timer=maxf(0.,timer-dt)
  if timer>1.:
   if lock_rotation:
    lock_rotation=false
    angular_velocity=axis*clampf(speed*.55,2.4,6.)
   if timer>3.18 and basis.y.y>.45:angular_velocity=axis*clampf(speed*.74,3.4,6.)
   angular_damp=1.9
   linear_damp=.75
   if flat.length()>11.:linear_velocity=flat.limit_length(11.)+Vector3.UP*clampf(v.y,-6.,3.)
  else:
   if not lock_rotation:
    lock_rotation=true
    angular_velocity=Vector3.ZERO
   var old=basis
   var upright=old.slerp(Basis.IDENTITY,clampf(dt*6./(timer+.25),0.,1.))
   var lift=maxf(0.,absf(upright.y.y)-absf(old.y.y))*(HALF-.275)
   transform=Transform3D(upright,position+Vector3.UP*lift)
   if timer<=0.:
    basis=Basis.IDENTITY
    actor.state="walk"
    actor._anim_time=0.
    actor._anim_skip=0
    cooldown=.8
  actor.transform=Transform3D(basis,position-basis.y*HALF)
  actor.vel=Vector3.ZERO
  return
 linear_damp=0.
 angular_damp=0.
 var delta=target-pos
 delta.y=0.
 var next=flat.move_toward(delta.limit_length(.25)*6.2,dt*7.)
 linear_velocity=Vector3(next.x,v.y,next.z)
 actor.position=pos
 actor.vel=flat
 lean=move_toward(lean,0.,dt*.85)
 if flat.length()>.13:heading=flat.normalized()
 actor.basis=Basis(Vector3.UP.cross(heading).normalized(),lean)
