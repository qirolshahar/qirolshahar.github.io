extends SceneTree
## A bush for trees.res ("bush_leaf"): a low dome of small twigs down to the ground, loose at the edge, dense inside; the sun on every twig
## for sixteen turns, as the trees have it. godot --headless --path godot -s tools/samarkand/bush.gd

const Pack := preload("res://tools/samarkand/light_pack.gd")
const SUN := Vector3(0.6862, 0.6293, 0.3649)
const CARDS := 74


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 158
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var id := PackedInt32Array()
	var sun: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray(), PackedByteArray(), PackedByteArray()]
	for i in CARDS:
		# spread evenly over a dome that is a little lumpy; every third twig deeper in
		var h := (i + 0.5) / CARDS
		var a := i * 2.39996 + rng.randf() * 0.5
		var up := 1.0 - h * 1.02                                       # 1 on top .. 0 at the foot
		var flat_r := sqrt(maxf(1.0 - up * up, 0.0))
		var lump := 1.0 + 0.13 * sin(a * 3.0 + up * 5.0) + rng.randf_range(-0.08, 0.10)
		var deep := 0.62 if i % 3 == 0 else 1.0
		var out := Vector3(cos(a) * flat_r, up * 0.9 + 0.12, sin(a) * flat_r).normalized()
		var c := Vector3(cos(a) * flat_r * 0.56, 0.16 + up * 0.72, sin(a) * flat_r * 0.56) * Vector3(lump * deep, lerpf(1.0, lump, 0.6), lump * deep)
		var s := rng.randf_range(0.21, 0.29)
		# a twig leans outwards and up; it is seen from the flat side as often as from the edge
		var tip := (out + Vector3.UP * rng.randf_range(0.25, 0.9) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))).normalized()
		var side := tip.cross(out + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.7, 0.7))).normalized()
		var face := side.cross(tip).normalized()
		var b := p.size()
		var r := rng.randf()
		var open := clampf((0.30 + 0.70 * up) * (0.55 if deep < 1.0 else 1.0), 0.0, 1.0)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
			var v := c + side * q.x * s + tip * q.y * s + face * (0.22 * s if q == Vector2.ZERO else 0.0)
			v.y = maxf(v.y, 0.0)
			p.append(v)
			n.append(out)
			uv.append(Vector2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5))
			col.append(Color(open, (i % 4) / 4.0, r, 0.18 + 0.25 * up))
			for k in 16:
				var yaw := k * PI / 8.0
				# the sun in the bush's own axes when it is turned by yaw
				var t := Vector3(SUN.x * cos(yaw) - SUN.z * sin(yaw), SUN.y, SUN.x * sin(yaw) + SUN.z * cos(yaw))
				var l := clampf(0.34 + 0.80 * out.dot(t), 0.0, 1.0) * (0.5 if deep < 1.0 else 1.0) * (0.75 + 0.25 * r)
				sun[k >> 2].append(int(l * 255.0))
		for t: Array in [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]]:
			for j: int in t:
				id.append(b + j)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = id
	var fl := 0
	for j in 4:
		arr[Mesh.ARRAY_CUSTOM0 + j] = sun[j]
		fl |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + j * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fl)
	var r_: SamData = load("res://models/samarkand/trees.res")
	r_.shapes["bush_leaf"] = Pack.packed(m)
	print("BUSH ", m.get_aabb(), " ", p.size(), " ", ResourceSaver.save(r_, "res://models/samarkand/trees.res", ResourceSaver.FLAG_COMPRESS))
	quit()
