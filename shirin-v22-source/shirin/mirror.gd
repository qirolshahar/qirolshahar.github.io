extends Node
var surface:ShaderMaterial
var eye:Camera3D
var buffer:SubViewport
var last=Vector3.INF
var last_dir=Vector3.ZERO
var tick=0.
func setup(water,mat,city):
 eye=Camera3D.new()
 buffer=SubViewport.new()
 surface=mat
 water.layers=2
 for obj in city.find_children("*","MeshInstance3D",true,false):
  if str(obj.name).begins_with("01 | River") or str(obj.name).begins_with("19 | Dala"):
   obj.layers=2
 buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
 buffer.transparent_bg=false
 buffer.size=Vector2i(512,320)
 buffer.positional_shadow_atlas_size=0
 add_child(buffer)
 buffer.add_child(eye)
 eye.cull_mask=1
 eye.near=.25
 eye.far=890.
 eye.current=true
 surface.set_shader_parameter("mirror_map",buffer.get_texture())
func track(camera,detail,dt):
 var p=camera.global_position
 var forward=-camera.global_basis.z
 var z=p.z-get_parent().global_position.z
 var near_water=z>163. and z<627. and p.y<142. and (z>245. or forward.z>.06)
 surface.set_shader_parameter("reflections",near_water)
 if not near_water:
  last=Vector3.INF
  return
 var viewport=get_viewport().get_visible_rect().size
 var w=768 if detail else 512
 var size=Vector2i(w,roundi(w*viewport.y/maxf(viewport.x,1.)))
 tick+=dt
 if size!=buffer.size:
  buffer.size=size
  last=Vector3.INF
 if p.is_equal_approx(last) and forward.is_equal_approx(last_dir) and tick<.35:return
 tick=0.
 last=p
 last_dir=forward
 eye.fov=camera.fov
 eye.global_position=Vector3(p.x,-1.144-p.y,p.z)
 eye.look_at(eye.global_position+Vector3(forward.x,-forward.y,forward.z),Vector3.UP)
 buffer.render_target_update_mode=SubViewport.UPDATE_ONCE
