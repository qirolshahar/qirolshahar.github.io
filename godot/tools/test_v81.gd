extends SceneTree
# Run after prep.mjs and Godot import. No window or input required.
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var city := City.new()
	root.add_child(city)
	city._make_materials()
	# every surface of the town has its worked-out light and its textures
	for k in ["ground", "paint", "roof", "wall", "prop"]:
		check(city.mats.has(k) and (city.mats[k] as ShaderMaterial).shader != null, "material " + k)
	for k in ["ground", "roof"]:
		for u in ["tex", "sun_map", "amb_map", "noise"]:
			check((city.mats[k] as ShaderMaterial).get_shader_parameter(u) != null, k + ": " + u)
	for u in ["front", "wall_light", "wall_lamp"]:
		check((city.mats.wall as ShaderMaterial).get_shader_parameter(u) != null, "wall: " + u)
	check((city.mats.prop as ShaderMaterial).get_shader_parameter("signs") != null, "road signs")
	check((city.mats.ground as ShaderMaterial).get_shader_parameter("sun_map") != (city.mats.roof as ShaderMaterial).get_shader_parameter("sun_map"), "roofs have their own light")
	var hero := (load("res://assets/people/rb_m07.glb") as PackedScene).instantiate() as Node3D
	Hero.dress_surfaces(hero)
	var outfits := Hero._outfits.size()
	Hero.dress_surfaces(hero)
	check(outfits == 2 and Hero._outfits.size() == outfits, "shared skin and clothing")
	hero.free()
	var car := (load("res://assets/vehicles/chevrolet_gentra.glb") as PackedScene).instantiate() as Node3D
	Car.tune_materials(car, Color.RED, car)
	# the painted panels take the car's colour, the published plain parts stay as they came, the tail lamps can light up
	var found := {}
	for m in Car._meshes(car):
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as StandardMaterial3D
			var mat := m.get_active_material(i) as StandardMaterial3D
			if src.resource_name == "Body":
				found.body = true
				check(mat.albedo_color.is_equal_approx(Color.RED), "car paint")
			if src.resource_name == "Plain_2s":
				found.plain = true
				check(mat.albedo_texture == src.albedo_texture and mat.albedo_color == src.albedo_color, "parts as published")
			if src.resource_name == "Lamp_Red":
				found.lamp = true
				check(mat != src and mat.emission_enabled, "tail lamps")
	check(found.size() == 3, "Gentra parts")
	CarGloss.set_weather(0.7, 0.9)
	for m in [CarGloss.mat(), CarGloss.glass()]:
		check(is_equal_approx(m.get_shader_parameter("wetness"), 0.7), "wet car")
	car.free()
	city.free()
	print("V81 failures=", failures)
	quit(1 if failures else 0)
