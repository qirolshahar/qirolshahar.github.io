extends SceneTree
## The pictures of the far trees, taken of the very shapes the near ones have, with their own twigs and bark, from where the
## eye is when one goes over into the other: so nothing changes when it does. far_trees.py puts them together.
## OUT=dir FIT=fit.json CELL=512 SS=2 EYE=48 xvfb-run godot --path godot --rendering-method gl_compatibility -s tools/samarkand/far_trees.gd
## V_K_P.png: shape V from side K; P: a what light falls on, s sun (middle, cos, sin of the tree's turn), k sky

const SHAPES := ["plane0", "plane1", "plane2", "arch0", "arch1", "arch2", "elm0", "elm1", "mul0", "mul1", "pop0", "jun0", "pine0", "pine1", "", "bush"]
const HEAD := """shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform int pass; uniform vec3 fit[16]; uniform float zoom;
varying vec3 sun; varying float sk;
vec3 dec(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
vec3 enc(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(0.41667)) - 0.055, step(vec3(0.0031308), c)); }
float one_of(float v, int i) {
	const vec4 up = vec4(1.0, 0.015625, 0.000244140625, 0.000003814697265625);
	return mod(floor(v * up[i]), 64.0) / 63.0;
}
vec3 suns(vec4 a) { vec3 s = vec3(0.0); for (int i = 0; i < 16; i++) s += fit[i] * one_of(a[i >> 2], i & 3); return s; }
vec3 shown(vec3 base, float leaf) { return pass == 0 ? enc(base) : pass == 1 ? vec3(sun.x, sun.y * 0.5 + 0.5, sun.z * 0.5 + 0.5) : vec3(sk, leaf, 0.0); }
"""
const LEAF := """uniform sampler2DArray twigs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int kind;
varying flat float pic;
void vertex() { sun = suns(CUSTOM0); sk = COLOR.r; pic = floor(COLOR.g * 4.0 + 0.5) + float(kind * 4); }
void fragment() {
	vec4 t = texture(twigs, vec3(UV, pic), -0.6 + zoom);
	vec2 gx = dFdx(UV) * 1024.0; vec2 gy = dFdy(UV) * 1024.0;
	float lod = 0.5 * log2(max(max(dot(gx, gx), dot(gy, gy)), 1.0)) + zoom;
	vec2 cell = floor(UV * 44.0 + vec2(0.0, 0.5 * floor(mod(UV.x * 44.0, 2.0))));
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233)) + pic * 7.1) * 43758.5453);
	if (t.a < 0.44 + (h - 0.42) * 0.62 * smoothstep(0.8, 2.2, lod) * (1.0 - smoothstep(3.4, 4.8, lod))) discard;
	ALBEDO = shown(dec(t.rgb) * (1.02 + 0.48 * h) * 2.0, 1.0);
}"""
const WOOD := """uniform sampler2D bark : filter_linear_mipmap_anisotropic, repeat_enable;
void vertex() { sun = suns(CUSTOM0); sk = COLOR.r; }
// (in red alone, three times: so the picture tells wood from leaves, and sam_far gives it its kind's colour)
void fragment() { ALBEDO = shown(vec3(dec(texture(bark, vec2(UV.x, UV.y * 0.4), zoom).rgb).r * 3.0, 0.0, 0.0), 0.0); }"""


func _initialize() -> void:
	_go()


func _go() -> void:
	await process_frame
	var out := OS.get_environment("OUT")
	var cell := int(OS.get_environment("CELL"))
	var ss := int(OS.get_environment("SS"))
	var eye := float(OS.get_environment("EYE"))
	var shapes: Dictionary = (load("res://models/samarkand/trees.res") as SamData).shapes
	var fits: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("FIT")))
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var ls := Shader.new()
	ls.code = HEAD + LEAF
	var ws := Shader.new()
	ws.code = HEAD + WOOD
	var boxes := {}
	for v in SHAPES.size():
		if SHAPES[v] == "":
			continue
		var kind: String = SHAPES[v].rstrip("012")
		var lm := ShaderMaterial.new()
		lm.shader = ls
		lm.set_shader_parameter("twigs", load("res://models/samarkand/twigs.webp"))
		lm.set_shader_parameter("kind", City.TWIGS[kind])
		var wm := ShaderMaterial.new()
		wm.shader = ws
		wm.set_shader_parameter("bark", load("res://models/samarkand/bark.webp"))
		var f := PackedVector3Array()
		for i in 16:
			f.append(Vector3(fits[v][0][i], fits[v][1][i], fits[v][2][i]))
		var node := Node3D.new()
		vp.add_child(node)
		var pts := PackedVector3Array()
		for w: String in ["leaf", "wood"]:
			var m: Mesh = shapes.get("%s_%s" % [SHAPES[v], w])
			if m == null:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = lm if w == "leaf" else wm
			node.add_child(mi)
			pts.append_array(m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		for m: ShaderMaterial in [lm, wm]:
			m.set_shader_parameter("fit", f)
			m.set_shader_parameter("zoom", log(ss) / log(2.0))
		var views := 16 if kind == "arch" else 8
		var all := []
		var high := 0.0
		for k in views:
			# what the sheet through the trunk has to hold: what stands before it looks bigger from there
			var a := TAU * k / views
			var to := Vector3(cos(a), 0, -sin(a))
			var side := Vector3(to.z, 0, -to.x)
			var x0 := 0.0
			var x1 := 0.0
			for p in pts:
				var g := eye / (eye - p.dot(to))
				x0 = minf(x0, p.dot(side) * g)
				x1 = maxf(x1, p.dot(side) * g)
				high = maxf(high, 2.0 + (p.y - 2.0) * g)
			all.append([x0 - 0.25, x1 + 0.25])
		high += 0.25
		for k in views:
			var a := TAU * k / views
			var to := Vector3(cos(a), 0, -sin(a))
			var wide: float = all[k][1] - all[k][0]
			cam.global_transform = Transform3D(Basis.looking_at(-to), to * eye + Vector3.UP * 2.0)
			# (from 0.1 m below the ground to `high`; the sheet's own wide:high is set by the picture's)
			cam.keep_aspect = Camera3D.KEEP_HEIGHT
			var tall := high + 0.1
			cam.set_frustum(tall / eye, Vector2((all[k][0] + all[k][1]) * 0.5 / eye, (tall * 0.5 - 0.1 - 2.0) / eye), 1.0, 200.0)
			vp.size = Vector2i(int(round(cell * ss * wide / tall)), cell * ss)
			for p in 3:
				for m: ShaderMaterial in [lm, wm]:
					m.set_shader_parameter("pass", p)
				await process_frame
				await process_frame
				vp.get_texture().get_image().save_png("%s/%d_%d_%s.png" % [out, v, k, "ask"[p]])
		boxes[str(v)] = {"x": all, "h": high}
		node.queue_free()
		print("FARTREE ", SHAPES[v], " high ", high, " wide ", all[0][1] - all[0][0], " .. ", all[views / 4][1] - all[views / 4][0])
	FileAccess.open(out + "/boxes.json", FileAccess.WRITE).store_string(JSON.stringify(boxes))
	quit()
