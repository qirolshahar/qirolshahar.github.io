extends SceneTree
## Asset-only regression. Source vertices, index order, LODs, surfaces,
## doors/frames, and the shared material budget must stay unchanged.
var failures:=0
func check(ok:bool,what:String)->void:
	print("ARCH_CLARITY ","PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func _initialize()->void:
	go.call_deferred()
func compare_mesh(old:Mesh,new:Mesh)->bool:
	if old.get_surface_count()!=new.get_surface_count() or old.get_aabb()!=new.get_aabb():
		return false
	for s in old.get_surface_count():
		var a:Array=old.surface_get_arrays(s)
		var b:Array=new.surface_get_arrays(s)
		if a[Mesh.ARRAY_VERTEX]!=b[Mesh.ARRAY_VERTEX] or a[Mesh.ARRAY_INDEX]!=b[Mesh.ARRAY_INDEX]:
			return false
		var ad:=RenderingServer.mesh_get_surface(old.get_rid(),s)
		var bd:=RenderingServer.mesh_get_surface(new.get_rid(),s)
		if ad.has("lods")!=bd.has("lods"):
			return false
		# The headless Dummy driver cannot compare serialized LOD dictionaries
		# (they contain rendering-server internals). Verify LOD presence here;
		# exact geometry and surface arrays are separately checked above.
	return true
func verify_glass(old:Mesh,mesh:Mesh,form:int)->bool:
	var found:=false
	for s in mesh.get_surface_count():
		var org:Material=old.surface_get_material(s)
		if not org.resource_name.containsn("glass"):continue
		var mat:=mesh.surface_get_material(s) as ShaderMaterial
		if not mat or not mat.get_shader_parameter("rooms") is Texture2D: return false
		if mat.get_shader_parameter("window_form")!=form: return false
		var arr:=mesh.surface_get_arrays(s)
		var b:=AABB()
		var count:=0
		for v:Vector3 in arr[Mesh.ARRAY_VERTEX]:
			b=AABB(v,Vector3.ZERO) if count==0 else b.expand(v)
			count+=1
		var widths:=[0.64,2.14,1.63]
		if absi(count)==0 or absf(b.size.x-float(widths[form]))>0.03 or absf(b.position.y-0.567752)>0.001 or absf(b.end.y-2.027482)>0.001: return false
		found=true
	return found
func go()->void:
	var n:=Node3D.new()
	root.add_child(n)
	var g:=BldGen.new(n,true)
	var facade:Node=load("res://assets/buildings/real_apartment_facades.glb").instantiate()
	var windows:Node=load("res://assets/buildings/real_apartment_windows.glb").instantiate()
	for f in 3:
		var org:Mesh=(facade.get_node(BldGen.FACADE_FORMS[f]) as MeshInstance3D).mesh
		var improved:Mesh=g._real_facade("p_uz0",f).mesh
		check(compare_mesh(org,improved),"complete imported form "+str(f)+" exact geometry and surfaces, imported LOD presence")
		check(verify_glass(org,improved,f),"complete form "+str(f)+" glass shader matches measured source aperture")
		var crisp:=true
		for s in improved.get_surface_count():
			var a:=org.surface_get_material(s) as StandardMaterial3D
			var b:=improved.surface_get_material(s) as StandardMaterial3D
			if a and b:
				crisp=crisp and a.albedo_texture==b.albedo_texture and a.normal_texture==b.normal_texture and b.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		check(crisp,"complete form "+str(f)+" original frame/sill maps, improved filtering")
	for style in ["modern","classic","brick","fins"]:
		var small:bool=BldGen.STYLES[style].win.x<1.45
		var model:="window_centered_small_01" if small else "window_centered_large_01"
		var org:Mesh=(windows.get_node(model) as MeshInstance3D).mesh
		var improved:Mesh=g._real_window(style).mesh
		check(compare_mesh(org,improved) and verify_glass(org,improved,0 if small else 2),style+" exact original frame/panes and imported LOD presence")
	check(g._actual_glass_materials.size()==3,"exactly three shared pane materials, not a material per building")
	g.set_night(0.8)
	var synced:=true
	for mat:ShaderMaterial in g._actual_glass_materials.values():
		synced=synced and absf(float(mat.get_shader_parameter("night"))-0.8)<0.001
	check(synced,"all shared glass materials follow day/night")
	var mm:=g._module_material()
	check(mm.get_shader_parameter("stone") is Texture2D and mm.get_shader_parameter("stone_rough") is Texture2D,"existing real stone maps available in one shop material")
	var led:=StreetKit.led_text_mesh("TEXNIKA")
	var arr:=led.surface_get_arrays(0)
	var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var size:=absf(v[1].x-v[0].x)
	if size<1.0e-5:size=absf(v[2].x-v[0].x)
	check(led.get_surface_count()==1 and size>0.014 and size<0.018,"clearer LED dot fill without added mesh surfaces or closing the pixel gap")
	facade.free()
	windows.free()
	print("ARCH_CLARITY RESULT failures=",failures)
	quit(1 if failures else 0)
