extends RefCounted
var close_trees={}
var people={}
var occlusion:MeshInstance3D
func setup(scene):
 var quad=QuadMesh.new()
 quad.size=Vector2(2,2)
 occlusion=MeshInstance3D.new()
 occlusion.mesh=quad
 occlusion.layers=4
 occlusion.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 occlusion.extra_cull_margin=16000.
 var shadows=ShaderMaterial.new()
 shadows.shader=preload("res://shirin/occlusion.gdshader")
 shadows.render_priority=-120
 occlusion.material_override=shadows
 scene.cam.add_child(occlusion)
 var grade=ColorRect.new()
 grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 grade.mouse_filter=Control.MOUSE_FILTER_IGNORE
 grade.material=ShaderMaterial.new()
 grade.material.shader=preload("res://shirin/lens.gdshader")
 scene.add_child(grade)
 load_trees()
func load_trees():
 for species in ["linden","poplar"]:
  var src=load("res://assets/trees/"+species+".glb").instantiate()
  for n in src.find_children("*","MeshInstance3D",true,false):
   close_trees[species+"_"+str(n.name)]=n.mesh
  src.free()
func dress(rig):
 for part in Car._meshes(rig):
  for idx in part.mesh.get_surface_count():
   var original=part.get_active_material(idx)
   if not original is ShaderMaterial:continue
   if original.shader!=preload("res://shaders/portrait.gdshader"):continue
   if not people.has(original):
    var mat=original.duplicate()
    mat.shader=preload("res://shirin/fabric.gdshader")
    for param in ["diffuse_map","detail_map","grain","skin","eyelids","phase_offset","damp"]:
     mat.set_shader_parameter(param,original.get_shader_parameter(param))
    people[original]=mat
   part.set_surface_override_material(idx,people[original])
func trees(eye,all):
 for part in all:
  var close=eye.distance_squared_to(part.get_meta("center"))<8281.
  if close!=part.get_meta("nearby",false):
   part.multimesh.mesh=close_trees[part.get_meta("species")] if close else part.get_meta("simple")
   part.set_meta("nearby",close)
