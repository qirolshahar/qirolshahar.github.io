extends SceneTree
## Asset-only validation in the native engine. No city, no graphics needed.
func _initialize() -> void:
	var h := Node3D.new()
	root.add_child(h)
	var b := BldGen.new(h,true)
	var ok := true
	for style in BldGen.REAL_FACADES:
		var result := b._real_facade(style)
		if result.is_empty():
			ok=false
			continue
		var mesh: Mesh = result.mesh
		var box: AABB = result.adjust * mesh.get_aabb()
		var st := b._photo_style(style)
		var has_lod := false
		for i in mesh.get_surface_count():
			has_lod = has_lod or RenderingServer.mesh_get_surface(mesh.get_rid(),i).has("lods")
		var valid: bool = absf(box.size.x-float(st.bay))<0.01 and absf(box.size.y-float(st.floor))<0.01 and box.position.z>=0.0 and mesh.get_surface_count()>=4 and has_lod
		ok = ok and valid
		print("FACADE ",style," complete bay fit=",valid," surfaces=",mesh.get_surface_count()," imported LOD=",has_lod)
		if style in ["p_uz0","p_uz1","p_rs1"]:
			var flat: Array=mesh.surface_get_arrays(0)
			var tris: int=flat[Mesh.ARRAY_INDEX].size()/3
			var expected: int=2818 if style=="p_uz1" else 1504
			print("EXACT PLANAR PATCH ",style," source wall tris=",tris," expected=",expected)
			ok=ok and tris==expected
		if style in ["p_lf0","p_lf1"]:
			var planar: Array = mesh.surface_get_arrays(0)
			var tri: int = planar[Mesh.ARRAY_INDEX].size()/3
			var material := mesh.surface_get_material(0) as ShaderMaterial
			var brick_ok: bool = tri==8 and material!=null and material.shader.resource_path.ends_with("bld_brick.gdshader") and material.get_shader_parameter("wall_c")!=null and material.get_shader_parameter("wall_n")!=null and material.get_shader_parameter("wall_r")!=null
			print("EXACT PLANAR BRICK WALL ",style," triangles=",tri," maps/geometry=",brick_ok)
			ok=ok and brick_ok
	var ceramic := b._real_ceramic("p_uz1")
	if ceramic.is_empty():
		ok=false
	else:
		var mesh: Mesh=ceramic.mesh
		var bb: AABB=ceramic.adjust*mesh.get_aabb()
		var mat := mesh.surface_get_material(0) as ShaderMaterial
		var data: Array = mesh.surface_get_arrays(0)
		var hues: PackedColorArray = data[Mesh.ARRAY_COLOR]
		var attrs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var palette_ok := hues.size() == attrs.size()
		for i in hues.size():
			var rg:=roundi(attrs[i].x*65535.0)
			var restored:=Color(float(rg/256)/255.0,float(rg%256)/255.0,attrs[i].y)
			palette_ok=palette_ok and absf(restored.r-hues[i].r)<0.004 and absf(restored.g-hues[i].g)<0.004 and absf(restored.b-hues[i].b)<0.004
		var real_ceramic: bool = palette_ok and bb.size.z>0.045 and bb.size.y>3.2 and mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR].size()>100 and mat!=null and mat.shader.resource_path.ends_with("bld_ceramic.gdshader") and RenderingServer.mesh_get_surface(mesh.get_rid(),0).has("lods")
		print("CERAMIC actual modeled relief=",real_ceramic," bbox=",bb)
		ok=ok and real_ceramic
	for i in BldGen.SHOP_SIGN_NAMES.size():
		var mesh := b._shop_sign(i)
		var box := mesh.get_aabb()
		var valid: bool = box.size.x>0.05 and box.size.y>0.05 and ((i in [2,7]) or box.size.z>0.02)
		ok = ok and valid
		print("SHOP_SIGN ",BldGen.SHOP_SIGN_NAMES[i]," real mesh=",valid," bbox=",box)
	var led := StreetKit.led_text_mesh("12 7 21")
	var valid: bool = led.get_aabb().size.x>0.4 and StreetKit.led_material().emission_enabled
	ok = ok and valid
	print("ROUTE LED=",valid," PASS=",ok)
	quit(0 if ok else 2)
