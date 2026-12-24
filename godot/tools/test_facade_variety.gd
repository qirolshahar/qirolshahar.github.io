extends SceneTree
## Focused regression against the v206 production generator: 13 unchanged
## collision bounds, 190 shop transforms/categories, and original RNG stream.
var failures:=0
func check(ok:bool,label:String)->void:
	print("FACADE_VARIETY ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize()->void:
	go.call_deferred()
func add_vec(a:PackedInt64Array,v:Vector3)->void:
	a.append(roundi(v.x*1000));a.append(roundi(v.y*1000));a.append(roundi(v.z*1000))
func add_xf(a:PackedInt64Array,x:Transform3D)->void:
	add_vec(a,x.origin);add_vec(a,x.basis.x);add_vec(a,x.basis.y);add_vec(a,x.basis.z)
func go()->void:
	var n:=Node3D.new()
	root.add_child(n)
	var g:=BldGen.new(n,true)
	var styles:=["p_uz0","p_uz0","p_uz1","p_lf0"]
	var rng_tail:=PackedInt64Array()
	for i in styles.size():
		var r:=RandomNumberGenerator.new()
		r.seed=2410+i*97
		var x0:float=-34.0+i*17
		g._photo_building(x0,-12.0,x0+16.2,0,"out",styles[i],r)
		rng_tail.append(r.randi())
	for i in range(9):
		var x:float=i*23
		g.building(x,55,x+19,73,["down","mid","out"][i%3],7009+i*33)
	var a:=PackedInt64Array()
	for c in g.bodies.get_children():
		add_vec(a,c.position)
		add_vec(a,c.shape.size)
	for x in g.shop_fronts:
		add_xf(a,x)
	var keys:Array=g._mods.keys()
	keys.sort()
	for key:String in keys:
		if key.get_slice("|",1)!="shop":continue
		for item in g._mods[key]:
			add_xf(a,item[0])
			var c:Color=item[1]
			a.append(roundi(c.r*10000));a.append(roundi(c.g*10000));a.append(roundi(c.b*10000));a.append(roundi(c.a*10000))
	for v in rng_tail:a.append(v)
	var sig:=a.to_byte_array().hex_encode().sha256_text()
	check(sig=="1cebf735a94c61e62608b845e4f250a386e22117fb0c711087ab58bcb214cdad" and a.size()==5402 and g.shop_fronts.size()==190 and g.bodies.get_child_count()==13,"exact v206 collision, shop transform/category and RNG signature")
	# Check every adjacent city lot, including the road boundary and small
	# random lot-center jitter: three shared models, no adjacent repeated form.
	var adjacency:=true
	var forms:={}
	for x in range(-8,8):
		for z in range(-8,8):
			var p:=Vector3(City.ORG+x*City.PITCH+28.0,0,City.ORG+z*City.PITCH+28.0)
			var f0:=BldGen._facade_form(p)
			var fx:=BldGen._facade_form(p+Vector3(34,0,0))
			var fz:=BldGen._facade_form(p+Vector3(0,0,34))
			adjacency=adjacency and f0!=fx and f0!=fz and fx!=BldGen._facade_form(p+Vector3(City.PITCH,0,0)) and fz!=BldGen._facade_form(p+Vector3(0,0,City.PITCH))
			for j in [-2.5,0.0,2.5]:
				adjacency=adjacency and f0==BldGen._facade_form(p+Vector3(j,0,j)) and fx==BldGen._facade_form(p+Vector3(34+j,0,j))
			forms[f0]=true
			forms[fx]=true
			forms[fz]=true
	check(adjacency and forms.size()==3,"3 stable forms, different immediate neighbors across 256 city blocks and road boundary")
	# Every variant is the genuine original imported complete bay, with
	# exact fitted dimensions, reused shared mesh, and original LOD arrays.
	for style:String in BldGen.REAL_FACADES:
		var st:=g._photo_style(style)
		var ids:={}
		for f in 3:
			var d:=g._real_facade(style,f)
			if d.is_empty():
				check(false,style+" missing source form "+str(f))
				continue
			var m:Mesh=d.mesh
			ids[m.get_rid()]=true
			var box:AABB=d.adjust*m.get_aabb()
			var vertices:=0
			var lods:=false
			for surf in m.get_surface_count():
				vertices+=m.surface_get_array_len(surf)
				lods=lods or RenderingServer.mesh_get_surface(m.get_rid(),surf).has("lods")
			var same:bool=g._real_facade(style,f).mesh==m
			check(vertices>30 and same and absf(box.size.x-st.bay)<0.002 and absf(box.size.y-st.floor)<0.002 and absf(box.position.y)<0.002 and lods,style+" real shared form "+str(f)+" retains imported LODs and fitted bay")
		check(ids.size()==3,style+" uses three distinct imported meshes")
	for spec in [["p_uz0",1.31],["p_uz1",1.07],["office",0.85]]:
		var style:String=spec[0]
		var m:=g._module(style,"shop")
		var arr:=m.surface_get_arrays(0)
		var all:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var zmax:=0.0
		for i in range(all.size()):
			if uv[i].x>0.875 and uv[i].x<0.905:
				zmax=maxf(zmax,all[i].z)
		check(absf(zmax-float(spec[1]))<0.015 and m.get_surface_count()==1 and g._module(style,"shop")==m,style+" distinct canopy geometry, one cached surface/batch")
	print("FACADE_VARIETY RESULT failures=",failures)
	quit(1 if failures else 0)
