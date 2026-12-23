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
	check(city._mats.curb.normal_texture != null, "curb normals")
	var asphalt:ShaderMaterial=city._mats.asphalt
	check(asphalt.get_shader_parameter("detail_normal")==city._tex("asphalt_n.jpg"),"asphalt detail")
	check(asphalt.get_shader_parameter("stone")==city._tex("ph_asphalt_c.jpg"),"preserve asphalt colour")
	check(city._mats.paint.get_shader_parameter("relief")==asphalt.get_shader_parameter("relief"),"traffic paint")
	for mat in [asphalt,city._mats.pave]:
		check(mat.get_shader_parameter("grain")!=null and mat.get_shader_parameter("half_road")==City.RH,"street grid and grain")
		check(mat.get_shader_parameter("paved")== (mat==city._mats.pave),"paving selection")
	var props := ["CoffeeCart_01", "hand_truck", "wooden_picnic_table", "plastic_crate_01",
		"plastic_crate_02", "wooden_crate_02", "plastic_monobloc_chair_01", "planter_box_02"]
	var seen := {}
	for prop in props:
		var parts := city._prop_kind(prop + ".glb")
		check(not parts.is_empty(), prop)
		for pair in parts:
			var mesh := pair[0] as Mesh
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i) as StandardMaterial3D
				if not mat or mat.resource_name == "CoffeeCart_01_mugs":
					continue
				seen[mat.resource_name] = true
				check(mat.albedo_texture != null and mat.normal_texture != null and mat.roughness_texture != null, prop + ": " + mat.resource_name)
	check(seen.size() == 10, str(seen))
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
	print("V81 prop sets=", seen.size(), " failures=", failures)
	quit(1 if failures else 0)
