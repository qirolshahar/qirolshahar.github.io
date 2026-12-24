extends SceneTree
## Native main-menu action test without the huge city startup. Use an isolated
## project user directory, and restore its settings.cfg exactly after the test.
class Fixture extends "res://scripts/main.gd":
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		city = City.new()
		add_child(city)
		_environment()
		_hud()
		# The real menu needs no mission/minimap simulation for this fixture.
		minimap.free()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var path := "user://settings.cfg"
	var existed:=FileAccess.file_exists(path)
	var prior:=FileAccess.get_file_as_bytes(path) if existed else PackedByteArray()
	var main:=Fixture.new()
	root.add_child(main)
	# The actual preset button callback, not an independently implemented substitute.
	var preset := main.menu.find_child("Q", true, false).get_child(4) as Button
	preset.pressed.emit()
	var locked: bool = main.quality==4 and main.preferred_quality==4 and not main.adaptive_graphics
	var full: bool = root.scaling_3d_scale>=0.999
	for i in 100:
		main._governor(0.1)
	locked=locked and main.quality==4
	var cfg:=ConfigFile.new()
	var saved: bool=cfg.load(path)==OK and cfg.get_value("gfx2","quality")==4 and cfg.get_value("gfx2","automatic")==false
	var ql:=main.menu.find_child("QL",true,false) as Label
	var label_ok:=ql.text.contains("belgilangan")
	print("GRAPHICS actual Ultra button fixed=",locked," scale=",root.scaling_3d_scale," saved=",saved," label=",label_ok)
	var automatic:=main.menu.find_child("AG",true,false) as CheckButton
	automatic.button_pressed=true
	var enabled: bool=main.adaptive_graphics and main.quality==4
	main.quality=1 # the auto governor may temporarily move down
	main._save_settings()
	var kept: bool=cfg.load(path)==OK and cfg.get_value("gfx2","quality")==4 and cfg.get_value("gfx2","automatic")==true
	print("GRAPHICS adaptive toggle=",enabled," auto movement retains preferred setting=",kept)
	if existed:
		var file:=FileAccess.open(path,FileAccess.WRITE)
		file.store_buffer(prior)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var passed: bool=locked and full and saved and label_ok and enabled and kept
	print("GRAPHICS PASS=",passed)
	quit(0 if passed else 2)
