extends RefCounted
## --ghosttest=OUT.csv : is everything that is seen at bumper height also hard, and nothing hard that is not seen? A camera 0.6 m above
## the street looks round; what it sees is measured pixel by pixel and compared with rays through the physics.
var main: Node
const SH := "shader_type spatial;\nrender_mode unshaded, shadows_disabled, depth_test_disabled, cull_disabled, fog_disabled;\nuniform sampler2D depth : hint_depth_texture, filter_nearest;\nuniform bool ramp;\nvoid vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }\nvoid fragment() {\n\tfloat z = texture(depth, SCREEN_UV).r;\n\tvec3 ndc = OUTPUT_IS_SRGB ? vec3(SCREEN_UV, z) * 2.0 - 1.0 : vec3(SCREEN_UV * 2.0 - 1.0, z);\n\tvec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);\n\tfloat d = clamp(length(v.xyz / v.w) / 64.0, 0.0, 0.9999) * 160.0;\n\tvec3 c = ramp ? vec3(UV.x) : vec3((64.0 + floor(d)) / 255.0, 0.25 + 0.6 * fract(d), 0.0);\n\tALBEDO = OUTPUT_IS_SRGB ? c : mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));\n}"


func run(m: Node, out: String) -> void:
	main = m
	var tree := main.get_tree()
	for i in 40:
		await tree.process_frame
	var W := 384
	var sv := SubViewport.new()
	sv.size = Vector2i(W, 8)
	sv.world_3d = main.get_viewport().world_3d
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = Viewport.MSAA_DISABLED
	main.add_child(sv)
	var cam := Camera3D.new()
	cam.fov = 90.0
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.1
	cam.far = 400.0
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	var q := MeshInstance3D.new()
	q.mesh = qm
	q.extra_cull_margin = 16384.0
	var mt := ShaderMaterial.new()
	mt.shader = Shader.new()
	mt.shader.code = SH
	mt.render_priority = 127
	q.material_override = mt
	q.layers = 1 << 18
	cam.add_child(q)
	q.position.z = -1.0
	sv.add_child(cam)
	cam.cull_mask = 0xFFFFF
	cam.environment = Environment.new()      # (the picture as it is: no contrast, no glow)
	cam.environment.background_mode = Environment.BG_COLOR
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.current = true
	(main.cam as Camera3D).cull_mask &= ~(1 << 18)
	# (how the drawing bends the numbers: a ramp from 0 to 1 is looked at first)
	mt.set_shader_parameter("ramp", true)
	for k in 6:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var ri := sv.get_texture().get_image()
	var lut: Array[float] = []
	for k in 256:
		var best := 0
		for x in W:
			if absf(ri.get_pixel(x, 4).r * 255.0 - k) < absf(ri.get_pixel(best, 4).r * 255.0 - k):
				best = x
		lut.append((best + 0.5) / W)
	mt.set_shader_parameter("ramp", false)
	print("GHOSTTEST bend ", lut[64], " ", lut[128], " ", lut[200])
	var rng := RandomNumberGenerator.new()
	rng.seed = OS.get_environment("SEED").to_int()
	var net := City.roads
	var at: Array = []
	for w in OS.get_environment("AT").split(";", false):
		var f := w.split_floats(",")
		at.append(Vector3(f[0], f[1] if f.size() > 2 else City.walk_y(f[0], f[1]), f[f.size() - 1]))
	var want := maxi(OS.get_environment("N").to_int(), 0 if at else 60)
	while at.size() < want:
		var e := rng.randi() % net.edges.size()
		var ed := net.edges[e]
		if ed.dead or ed.length < 14.0:
			continue
		var g := net.at3(e, rng.randf_range(4.0, ed.length - 4.0), ed.lanes[0] if ed.lanes else 0.0)
		at.append(Vector3(g.x, City.hy(g.x, g.z, -INF if ed.low else INF), g.z))
	if OS.get_environment("ONLY"):
		var some: Array = []
		for k in OS.get_environment("ONLY").split(","):
			some.append(at[k.to_int()])
			print("GHOSTTEST place ", k, " ", at[k.to_int()])
		at = some
	main.traffic.car_count = 0
	main.traffic.ped_count = 0
	main.hero.visible = false
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("what,x,y,z,seen,hard,view")
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var n := 0
	var ghosts := 0
	var walls := 0
	for i in at.size():
		var p: Vector3 = at[i] + Vector3.UP * 0.62
		main.hero.global_position = at[i] + Vector3.UP * 0.05
		main.hero.reset_physics_interpolation()
		main._look_from(p, p + Vector3.FORWARD)
		for c in main.traffic.cars.duplicate():
			c.visible = false
		for c in main.traffic.peds:
			c.visible = false
		for k in 14:
			await tree.process_frame
		for dir in 4:
			cam.global_transform = Transform3D(Basis(Vector3.UP, dir * PI * 0.5), p)
			for k in 3:
				await tree.process_frame
			await RenderingServer.frame_post_draw
			var img := sv.get_texture().get_image()
			for x in range(1, W, 3):
				var c := img.get_pixel(x, 4)
				var seen := (roundf(lut[int(c.r * 255.0 + 0.5)] * 255.0) - 64.0 + clampf((lut[int(c.g * 255.0 + 0.5)] - 0.25) / 0.6, 0.0, 1.0)) / 160.0 * 64.0
				var nx := (x + 0.5) / W * 2.0 - 1.0
				var ny := -(4.5 / 8.0 * 2.0 - 1.0) * 8.0 / W
				var d := (cam.global_basis * Vector3(nx, ny, -1.0)).normalized()
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + d * 40.0, 0xFFFFFFFF & ~(1 << 19)))
				var hard: float = p.distance_to(h.position) if h else 99.0
				n += 1
				if h and (h.collider is TrafficCar or h.collider is Car):
					continue
				if seen < 26.0 and hard > seen + 0.9:
					var g := p + d * seen
					# (the ground itself, where it climbs)
					if g.y < City.walk_y(g.x, g.z) + 0.25:
						continue
					ghosts += 1
					f.store_line("ghost,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%s" % [g.x, g.y, g.z, seen, hard, i, _what(g)])
				elif hard < 22.0 and seen > hard + 0.9:
					var g := p + d * hard
					if h.collider is Car or h.collider is TrafficCar or h.collider == main.hero:
						continue
					walls += 1
					f.store_line("unseen,%.2f,%.2f,%.2f,%.2f,%.2f,%d,%s" % [g.x, g.y, g.z, seen, hard, i, _shape(h)])
	f.close()
	print("GHOSTTEST views=", at.size(), " rays=", n, " seen but not hard=", ghosts, " hard but not seen=", walls)
	tree.quit()


## which picture is there: the smallest one round the point
var _known := {}
func _what(g: Vector3) -> String:
	var key := g.snappedf(1.5)
	if _known.has(key):
		return _known[key]
	var best := 1e9
	var name_ := "?"
	for n: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree():
			continue
		var b := (n.global_transform * n.get_aabb()).grow(0.15)
		if b.has_point(g) and b.get_volume() < best:
			best = b.get_volume()
			var mt: Material = n.material_override if n.material_override else (n.get_active_material(0) if n is MeshInstance3D and n.mesh and n.mesh.get_surface_count() else null)
			if n is MultiMeshInstance3D and mt == null and n.multimesh and n.multimesh.mesh and n.multimesh.mesh.get_surface_count():
				mt = n.multimesh.mesh.surface_get_material(0)
			name_ = "%s/%s/%s %s %s" % [n.get_parent().get_parent().name, n.get_parent().name, n.name, b.size.snappedf(0.1), (mt.shader.resource_path.get_file() if mt is ShaderMaterial and mt.shader else str(mt.resource_name) if mt else "-")]
	name_ = name_.replace(",", ";")
	_known[key] = name_
	return name_


func _shape(h: Dictionary) -> String:
	var b: CollisionObject3D = h.collider
	var own := b.shape_find_owner(h.shape)
	var sh := b.shape_owner_get_shape(own, 0)
	var t := "%s/%s %s" % [b.get_parent().name, b.name, sh.get_class()]
	if sh is BoxShape3D:
		t += " %s" % (sh as BoxShape3D).size.snappedf(0.01)
	elif sh is CylinderShape3D:
		t += " r%.2f h%.1f" % [(sh as CylinderShape3D).radius, (sh as CylinderShape3D).height]
	return t.replace(",", ";")
