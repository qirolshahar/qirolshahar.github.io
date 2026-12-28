extends Node
var panel:CanvasLayer
var district
var switching=false
var city
func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
func active():
 return switching or is_instance_valid(panel)
func _input(e):
 if e is InputEventKey and e.pressed and not e.echo and (e.keycode==KEY_F8 or e.physical_keycode==KEY_F8):
  get_viewport().set_input_as_handled()
  travel()
func travel():
 if switching:return
 if is_instance_valid(panel):
  switching=true
  leave.call_deferred()
  return
 city=get_tree().current_scene
 if not city or city.scene_file_path!="res://main.tscn":return
 if city._boot_building or city._warming or city._lab_transition_busy or is_instance_valid(city._lab) or get_tree().get_first_node_in_group("qirol_loading_screen"):return
 if get_tree().paused and not city.menu.visible:return
 switching=true
 enter.call_deferred()
func enter():
 city._district_loading=true
 city._save_progress()
 city._show_menu(true)
 city.menu.hide()
 city.hud_layer.hide()
 city.hide()
 # Keep the paused city in its own inactive physics space.
 PhysicsServer3D.space_set_active(city.get_world_3d().space,false)
 PhysicsServer3D.set_active(true)
 panel=CanvasLayer.new()
 panel.layer=100
 add_child(panel)
 var host=SubViewportContainer.new()
 panel.add_child(host)
 host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 host.stretch=true
 var view=SubViewport.new()
 view.world_3d=World3D.new()
 view.audio_listener_enable_3d=true
 host.add_child(view)
 district=load("res://shirin/start.tscn").instantiate()
 view.add_child(district)
 while not district.ready_now:
  await get_tree().process_frame
 city._district_loading=false
 switching=false
func leave():
 city._district_loading=true
 panel.free()
 panel=null
 district=null
 PhysicsServer3D.space_set_active(city.get_world_3d().space,true)
 city.show()
 city.hud_layer.show()
 city._show_menu(false)
 city.show_msg("Shirindan qaytdingiz",2.0)
 city._district_loading=false
 switching=false
