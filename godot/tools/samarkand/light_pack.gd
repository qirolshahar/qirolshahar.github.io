extends SceneTree
## The light renderer (GLES3) hands a shader only the first of four byte channels of a mesh's CUSTOM data, so what was kept
## as RGBA8 there reached the leaves as "0" or "1" alone. Four numbers of six bits each go into one float instead.
## trees.res: CUSTOM0..3 (sun for sixteen turns) -> CUSTOM0, four floats; life.res: CUSTOM0 (sun, sky, lamps, own) -> one float.
## godot --headless --path godot -s tools/samarkand/light_pack.gd        (does nothing to files already done)

static func six(a: PackedByteArray, at: int) -> float:
	var v := 0.0
	for i in 4:
		v += roundf(a[at + i] / 255.0 * 63.0) * pow(64.0, i)
	return v


static func packed(m: ArrayMesh) -> ArrayMesh:
	var f := m.surface_get_format(0)
	var kind := (f >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
	if not f & Mesh.ARRAY_FORMAT_CUSTOM0 or kind != Mesh.ARRAY_CUSTOM_RGBA8_UNORM:
		return null
	var a := m.surface_get_arrays(0)
	var wide := 4 if f & Mesh.ARRAY_FORMAT_CUSTOM1 else 1
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var o := PackedFloat32Array()
	o.resize(n * wide)
	for c in wide:
		var b: PackedByteArray = a[Mesh.ARRAY_CUSTOM0 + c]
		for i in n:
			o[i * wide + c] = six(b, i * 4)
		a[Mesh.ARRAY_CUSTOM0 + c] = null
	a[Mesh.ARRAY_CUSTOM0] = o
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (f & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		| ((Mesh.ARRAY_CUSTOM_RGBA_FLOAT if wide == 4 else Mesh.ARRAY_CUSTOM_R_FLOAT) << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
	return r


func _initialize() -> void:
	for p: String in ["samarkand/trees.res", "samarkand/life.res", "samarkand2/life.res", "samarkand3/life.res"]:
		p = "res://models/" + p
		var d := load(p) as SamData
		var k := 0
		for i in d.meshes.size():
			var m := packed(d.meshes[i])
			if m:
				d.meshes[i] = m
				k += 1
		for n: String in d.shapes:
			if d.shapes[n] is ArrayMesh:
				var m := packed(d.shapes[n])
				if m:
					d.shapes[n] = m
					k += 1
		if k:
			print("PACKED ", p, " ", k, " ", ResourceSaver.save(d, p, ResourceSaver.FLAG_COMPRESS))
	quit()
