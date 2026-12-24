extends SceneTree
## Regression for matched residential flat-wall LOD: same packed form, same
## measured bay, source material and shader-equivalent deterministic room.
var failures:=0
func check(ok:bool,what:String)->void:
	print("FACADE_CONTINUITY ","PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func _initialize()->void:
	go.call_deferred()
# Float-only reference exactly matching the far fragment shader's modulo math.
func shader_room(x:float,z:float,k:float)->float:
	var mx:=fposmod(floor(x+0.5),79.0)
	var mz:=fposmod(floor(z+0.5),97.0)
	var h:=fposmod(mx*47.0+mz*79.0+k*37.0,997.0)
	return fposmod(h*h*3.0+h*13.0,997.0)/997.0
func go()->void:
	var h:=Node3D.new()
	root.add_child(h)
	var g:=BldGen.new(h,true)
	var exact:=true
	var compared:=0
	for st:String in BldGen.REAL_FACADES:
		var m:=g._wall_material(st)
		var brick:=st in ["p_lf0","p_lf1"]
		check(m.get_shader_parameter("real_facade_grid")==true and m.get_shader_parameter("brick_facade_grid")==brick and m.get_shader_parameter("facade_substrate") is Texture2D and m.get_shader_parameter("shops_atlas") is Texture2D,st+" uses matching original material and far grid")
		if not brick:
			var tones:=true
			for form in 3:
				var real:Mesh=g._real_facade(st,form).mesh
				var mat:=real.surface_get_material(0) as ShaderMaterial
				if not mat or mat.get_shader_parameter("tint")!=m.get_shader_parameter("grid_tone%d" % form):
					tones=false
			check(tones,st+" near and far material palette same")
	for st in ["p_gl1","p_gd0","p_tc0","modern","office"]:
		check(g._wall_material(st).get_shader_parameter("real_facade_grid")==false,st+" existing nonresidential fallback unchanged")
	# Lots sample all three forms and positive/negative world coordinates.
	# Test the actual generator's bay and four faces with shader-style world
	# center reconstruction at multiple points across the pane.
	for lot in [Vector2(-77,-77),Vector2(-43,-77),Vector2(13,13),Vector2(47,13),Vector2(103,47)]:
		var r:=RandomNumberGenerator.new()
		r.seed=12342
		g._walls.clear()
		g._mods.clear()
		g._photo_building(lot.x,lot.y,lot.x+28,lot.y+28,"out","p_uz0",r)
		var mass:Array=[]
		for key in g._walls:
			for w in g._walls[key]:
				var c:Color=w[1]
				if c.a>0.15 and c.a<0.3:mass=w
		var box:Transform3D=mass[0]
		var role:Color=mass[1]
		var form:=BldGen._facade_form(box.origin)
		check(roundi((role.a-0.20)/0.02)==form,"actual wall custom role matches model form at "+str(lot))
		var st:=g._photo_style("p_uz0")
		var bay:float=st.bay
		var fh:float=st.floor
		var gh:float=st.ground
		for key:String in g._mods:
			if key.get_slice("|",1)!="facade_%d" % form:continue
			for item in g._mods[key]:
				var xf:Transform3D=item[0]
				var cust:Color=item[1]
				var axis:=xf.basis.x
				var width:=box.basis.x.length() if absf(axis.x)>0.5 else box.basis.z.length()
				var corner:=box.origin-axis*(width*0.5)
				for offset in [-0.27,0.0,0.27]:
					var p:Vector3=xf.origin+axis*offset+Vector3.UP*(fh*0.45)
					var mx:float=(p-corner).dot(axis)
					var bi:=floorf(mx/bay)
					var center:Vector3=p+axis*((bi+0.5)*bay-mx)
					var storey:=floorf((p.y-box.origin.y-gh)/fh)
					var actual:=shader_room(center.x,center.z,storey)
					exact=exact and absf(actual-cust.r)<0.00001
					compared+=1
	check(exact and compared>1000,"shader-equivalent near/far light values match %d window samples across all faces" % compared)
	print("FACADE_CONTINUITY RESULT failures=",failures)
	quit(1 if failures else 0)
