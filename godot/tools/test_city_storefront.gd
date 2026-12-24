extends SceneTree
## Regression for instanced shop entrance geometry and static night-light placement.
## Run within exact imported Godot 4.4 project; no game-wide scene load.
var failures:=0
func check(ok:bool, what:String)->void:
	print("STREET_ART ", "PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func _initialize()->void:
	go.call_deferred()
func go()->void:
	var holder:=Node3D.new()
	root.add_child(holder)
	var gen:=BldGen.new(holder,true)
	for style in ["office","modern","p_uz0","p_gl1"]:
		var m:=gen._module(style,"shop")
		var st:=gen._photo_style(style)
		var width:float=st.bay-0.25
		var height:float=st.ground-1.4
		var arr:=m.surface_get_arrays(0)
		var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var uv2:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2]
		var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var door:=AABB()
		var count:=0
		var display:=0
		var correct:=true
		var blocked:=false
		for i in verts.size():
			var tag:=uv[i].x
			if absf(tag-0.8)<0.001:
				if count==0:door=AABB(verts[i],Vector3.ZERO)
				else:door=door.expand(verts[i])
				count+=1
				correct=correct and uv2[i].is_equal_approx(Vector2(width,height))
			elif absf(tag-0.75)<0.001:
				display+=1
				correct=correct and uv2[i].is_equal_approx(Vector2(width,height))
			# A center slab at 0.33m high was the old full-width sill,
			# so check triangle centroid for opaque horizontal blockage.
		for k in range(0,verts.size(),3):
			var p:Vector3=(verts[k]+verts[k+1]+verts[k+2])/3.0
			if absf(uv[k].x)<0.001 and absf(p.x)<0.15 and p.y>0.11 and p.y<0.55 and p.z>0.04 and p.z<0.18:
				blocked=true
		print("STREET_ART ",style," width=",width," door_size=",door.size," display_verts=",display," door_verts=",count," blocked=",blocked)
		check(correct and display==6 and count==6 and door.size.x>0.75 and door.size.y>2.0 and not blocked,style+" framed glazing and correct atlas dimensions; no solid sill crossing door")
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/street_lamp.gdshader")
	for mesh in [StreetKit.street_light_mesh(mat),StreetKit.street_light_far_mesh(mat)]:
		var led:=AABB()
		var count:=0
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i)!=mat:continue
			var verts:PackedVector3Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in verts:
				if count==0:led=AABB(v,Vector3.ZERO)
				else:led=led.expand(v)
				count+=1
		var error:=led.get_center().distance_to(StreetKit.LAMP_EMITTER)
		print("STREET_ART lamp_panel_centre=",led.get_center()," anchor_error_m=",error)
		check(count==6 and error<0.01,"near/far light anchor coincides with physical lamp underside")
	var shop_xf:=Transform3D(Basis.IDENTITY,Vector3(20,100,20))
	var pool:=NightGlow.shop_pool(shop_xf)
	var ground:=City.walk_y(pool.origin.x,pool.origin.z)
	check(absf(pool.origin.y-ground-0.05)<0.001,"shop light follows actual sidewalk instead of raised plinth")
	var target:Vector3=City.ground_basis(pool.origin.x,pool.origin.z)*Vector3(5.5,0,0)
	check(pool.basis.x.is_equal_approx(target),"shop light plane matches road slope")
	print("STREET_ART RESULT failures=",failures)
	quit(1 if failures else 0)
