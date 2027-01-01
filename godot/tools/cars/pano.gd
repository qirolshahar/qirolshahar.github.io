extends SceneTree
## The streets that the cars' paint and windows mirror: six square pictures round one's eyes at each of PLACES.
## OUT=dir godot --path . --rendering-method gl_compatibility --resolution 1024x1024 --script res://tools/cars/pano.gd
## then python3 tools/cars/pano.py DIR textures/env . The same places are in scripts/cargloss.gd.
var main: Node
const FACES := {"px": Vector3(1, 0, 0), "nx": Vector3(-1, 0, 0), "pz": Vector3(0, 0, 1), "nz": Vector3(0, 0, -1), "py": Vector3(0, 1, 0), "ny": Vector3(0, -1, 0)}


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	main.name = "Main"
	root.add_child(main)
	_go()


func _hide_moving() -> void:
	for n in main.get_children():
		if n is CanvasLayer or n is TrafficCar or n is Car:
			n.visible = false
	main.traffic.visible = false
	main.hero.visible = false


func _go() -> void:
	var n := 0
	while main._warming or is_instance_valid(main._boot_cover) or n < 120:
		n += 1
		root.scaling_3d_scale = 0.25
		await process_frame
	main.quality = 2
	main.city.set_landscape_quality(2)
	main.test_cam = true
	main.city.tell("wind", 0.0)
	main.time_mode = 0
	main.daynight.mode = 0
	main.cam.fov = 90.0
	main.cam.keep_aspect = Camera3D.KEEP_HEIGHT
	var only := OS.get_environment("ONLY")
	for k: String in CarGloss.PLACES:
		if only != "" and not only.contains(k):
			continue
		var p: Vector2 = CarGloss.PLACES[k]
		var e: Array = main.city.net.nearest_edge(Vector3(p.x, 0, p.y), 90.0) if not k.begins_with("shirin") else []
		if e:
			p = main.city.net.at(e[0], e[1], 2.2)
		var at := Vector3(p.x, 0, p.y)
		root.scaling_3d_scale = 0.25
		for i in 30:
			main.hero.global_position = Vector3(p.x, main.hero.global_position.y if i else 60.0, p.y)
			main.hero.velocity = Vector3.ZERO
			await physics_frame
			if i == 20:
				var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 90, p.y), Vector3(p.x, -120, p.y), 1, [main.hero.get_rid()]))
				at.y = hit.position.y + 1.1 if hit else 1.1
				main.hero.global_position.y = at.y
		print("PANO ", k, " ", at)
		for f: String in FACES:
			var d: Vector3 = FACES[f]
			var cam := Transform3D(Basis.looking_at(d, Vector3(0, 0, -1) if f == "py" else Vector3(0, 0, 1) if f == "ny" else Vector3.UP), at)
			for i in 12:
				root.scaling_3d_scale = 0.25 if i < 9 else 1.0
				main.hero.global_position = at
				main.hero.velocity = Vector3.ZERO
				main.daynight.hours = 10.0
				main.cam.global_transform = cam
				main.cam.fov = 90.0
				_hide_moving()
				await process_frame
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), k, f])
	print("PANOS DONE")
	quit()
