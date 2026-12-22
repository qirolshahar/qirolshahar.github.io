extends Node3D
## Event-local particles, sampled at simulation time for deterministic scrubbing.
const D=preload("res://lab/dynamics.gd")
const Plume=preload("res://lab/plume.gdshader")
var flakes: Array[MeshInstance3D]=[]
var puffs: Array[MeshInstance3D]=[]
var dust_mat: ShaderMaterial
var smoke_mat: ShaderMaterial
var sparks: Array[StandardMaterial3D]=[]
var shard_meshes: Array[Mesh]=[]
var panel_mesh: Mesh
var flake_meshes: Array[Mesh]=[]
const PartFX=preload("res://lab/part_fx.gd")
var sim:D

func plume(a:Color,b:Color) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Plume
	m.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
	m.set_shader_parameter("color_a",a)
	m.set_shader_parameter("color_b",b)
	return m

func shard(rng:RandomNumberGenerator) -> Mesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top:=Vector3(0.12,0.15,0.1)
	var bottom:=Vector3(-0.06,-0.12,0.0)
	var points: Array[Vector3]=[]
	for j in 5:
		var theta:=j*TAU/5.0
		points.append(Vector3(cos(theta),0,sin(theta))*rng.randf_range(0.28,0.72))
	for i in 5:
		for p in [top,points[i],points[(i+1)%5],bottom,points[(i+1)%5],points[i]]:
			tool.add_vertex(p)
	tool.generate_normals()
	return tool.commit()

func build(model:D) -> void:
	sim=model
	var rng:=RandomNumberGenerator.new()
	rng.seed=6304
	for i in 8:shard_meshes.append(shard(rng))
	panel_mesh=BoxMesh.new()
	var glass:=StandardMaterial3D.new()
	glass.albedo_color=Color("75b0c6")
	glass.metallic=0.72
	glass.roughness=0.075
	glass.rim_enabled=true
	glass.rim=0.85
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=D.CARS[sim.vehicle][7]
	metal.roughness=0.29
	metal.metallic=0.61
	for col in ["ff5713","ffac31","ffe58a"]:
		var fire:=StandardMaterial3D.new()
		fire.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		fire.albedo_color=Color(col)
		sparks.append(fire)
	if not sim.fe.is_empty():
		# torn flakes of thin moulded panel instead of solid chips
		for i in 8:flake_meshes.append(PartFX.fragment_mesh(i+2,0.5))
		metal.cull_mode=BaseMaterial3D.CULL_DISABLED
		metal.metallic=0.0
		metal.roughness=0.42
	for i in 120:
		var chip:=MeshInstance3D.new()
		add_child(chip)
		chip.mesh=panel_mesh if i%4<2 else (flake_meshes[(i/4)%8] if i%4==3 and not flake_meshes.is_empty() else shard_meshes[i%8])
		chip.material_override=sparks[i%3] if i%4<2 else (glass if i%4==2 else metal)
		chip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chip.visible=false
		flakes.append(chip)
	dust_mat=plume(Color("706456"),Color("ebe4d6"))
	smoke_mat=plume(Color("343b42"),Color("b0b7ba"))
	var plane:=QuadMesh.new()
	for i in 14:
		var puff:=MeshInstance3D.new()
		add_child(puff)
		puff.mesh=plane
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.extra_cull_margin=2
		puff.visible=false
		puffs.append(puff)

func update_at(s: Dictionary) -> float:
	var time_s:float=s.t
	var age:=10.0
	var count:=0
	for frag in flakes:
		if frag.visible:frag.visible=false
	for puff in puffs:
		if puff.visible:puff.visible=false
	var shown:=0
	var plume_age:=10.0
	for idx in range(sim.events.size()-1,-1,-1):
		var e:Array=sim.events[idx]
		var a:float=time_s-e[0]
		if a<0.0:continue
		if a>1.95:break
		age=minf(age,a)
		var panel:bool=e[3]=="panel"
		var press:=sim.mode==3
		var strength:=clampf(float(e[2])/25,0.12,1)
		var origin:Vector3=e[1]
		var wall:=sim.mode==1
		if wall:origin.x-=0.17
		if press:origin.y=sim.roof*0.78
		if shown==0:
			plume_age=a
			var amount:=clampf(0.36+strength*0.7,0.25,1.0)
			# The cooling pack already emits steam at its rupture location.
			var detailed:=wall and sim.front_body!=null
			if detailed:amount=0.31*strength
			if press:amount=0.34
			if sim.mode==4:amount*=0.65
			for j in (5 if detailed else 14):
				var k:=float(j)+idx*7.3
				var puff:=puffs[j]
				var smoke:=j>=9
				var life:=a-(0.1 if smoke else 0.0)
				if life<0 or (smoke and (press or sim.mode==4 or strength<0.45)):continue
				var speed:=1.4+sin(k*12.3)*1.1
				var expand:=1.0-exp(-life*2.8)
				puff.material_override=smoke_mat if smoke else dust_mat
				var dir:=Vector3(-0.4-absf(cos(k*13.2)),0.17+0.44*absf(sin(k)),sin(1.95*k))
				if smoke:dir=Vector3(-0.48,0.88,sin(6.5*k)*0.39)
				puff.position=origin+dir*speed*expand*amount+Vector3(0.0,life*(0.77 if smoke else 0.17),sin(k*8.2)*0.88)
				var width:=0.36+expand*(2.35+sin(k))*amount
				puff.scale=Vector3(width*1.4,width,1.0)
				puff.visible=true
				shown=j+1
			dust_mat.set_shader_parameter("alpha_scale",amount*0.61*(1.0-smoothstep(0.12,1.1,a)))
			smoke_mat.set_shader_parameter("alpha_scale",amount*0.5*(1.0-smoothstep(0.37,1.90,a)))
		if (a>1.24 and not press) or count>=flakes.size():break
		if wall and sim.cage!=null and s.glass_time.x<0 and s.glass_time.y<0:continue
		for j in (24 if panel else 92):
			if count>=flakes.size():break
			var index:=count
			count+=1
			var n:=flakes[index]
			var hot:=index%4<2
			var k:=float(idx*47+j)
			var life:=a-0.044*absf(sin(k*3.6))
			if life<0.0 or (hot and (press or life>0.35)):continue
			var speed:float=(4.6+strength*11)*(0.73+sin(k*3.71)*0.23)
			if not hot:speed*=0.58
			var speed_z:=sin(9.8*k)
			var velocity:=Vector3(-absf(cos(k*5.2)),0.42+0.46*cos(k*2.1),speed_z)*speed
			if not wall:velocity.x=sin(3.5*k)*speed
			var start:=origin+Vector3(0,0.21*sin(2.4*k),0.92*cos(k*2.3))
			# A car hitting a barrier throws plastic, glass and dust, not
			# sparks or sheet metal: the panels stay on the car. The caged
			# car's own parts (part_fx.gd) carry that debris instead.
			if wall and sim.cage!=null and index%4!=2:continue
			if index%4==2 and (press or wall):
				var pane:=int(j/4)%2
				var fractured_at:float=s.glass_time[pane]
				life=time_s-fractured_at-0.041*absf(sin(k))
				if fractured_at<0.0 or life<0.0 or life>1.21:continue
				var side:float=-1.0 if pane==0 else 1.0
				start=s.glass_origins[pane]+Vector3(sin(k)*0.52,0.06*cos(k),0)
				velocity=Vector3(cos(k*1.83),-0.28-absf(sin(k)),side*(0.95+1.65*absf(cos(k))))
			elif press:continue
			elif wall and hot and (j%7!=0 or strength<0.65):continue
			var airborne:=start+velocity*life-Vector3.UP*4.905*life*life
			var floor_y:float=s.ground+0.015
			if airborne.y<floor_y:
				var strike:float=(velocity.y+sqrt(velocity.y**2+19.62*maxf(0,start.y-floor_y)))/9.81
				var slide:=maxf(0.0,life-strike)
				var bounce:=0.31*(9.81*strike-velocity.y)
				var coast:=strike+0.61*(1.0-exp(-slide*4.0))/4.0
				airborne=start+velocity*coast
				airborne.y=floor_y+maxf(0,bounce*slide-4.905*slide*slide)
			n.position=airborne
			var fade:=1.0-smoothstep(0.66,1.25,life)
			if hot:
				var tail:=velocity-Vector3.UP*9.81*life
				var dir:=tail.normalized()
				n.basis=Basis.looking_at(dir,Vector3.RIGHT if absf(dir.y)>0.98 else Vector3.UP)
				var r:=0.009*(1.0-life*2.48)
				n.scale=Vector3(r,r,0.009*tail.length()*(1.0-life*2.5))
			else:
				n.rotation=Vector3(k+life*8.4,k*3-life*4.5,life*9.5+k)
				var sz:=0.032+0.075*absf(cos(k*9.43))
				if index%4==2:sz*=0.35
				if panel and j%4==3:sz=0.39
				n.scale=Vector3(sz,sz*(0.12 if index%4==2 else 0.48),sz*1.8)*fade
				if not flake_meshes.is_empty():
					if index%4==3:
						if index%12!=3:continue
						n.scale=Vector3.ONE*(0.03+0.07*absf(cos(k*9.43)))*fade
					else:n.scale=Vector3.ONE*(0.010+0.012*absf(cos(k*9.43)))*fade
			n.visible=true
	for n in [dust_mat,smoke_mat]:n.set_shader_parameter("phase",plume_age)
	return age
