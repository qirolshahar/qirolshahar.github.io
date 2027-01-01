extends SceneTree
## People sitting in cars, as still meshes: every person of the street bent onto a car seat once, hands on the wheel (drive)
## or in the lap (ride), and its skin laid over the bones here instead of every frame in the game. The hips are at the
## origin, +z is ahead, in metres. scripts/sitter.gd puts them into the cars with the person's own materials.
##   godot --headless --path . --script res://tools/make_sitters.gd
const OUT := "res://models/sitters/"
const TALL := 1.58                 ## between toes and head joint: all of a size that fits every car's seat
const WHEEL := Vector3(0, 0.37, 0.43)      ## the middle of the steering wheel from the hips, as it is in the usual car
const LEAN := 0.24


func _initialize() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(OUT)
	var total := 0
	# (the hero too: that is how a friend looks at the wheel; ONLY=name for one of them)
	for n: String in Traffic.PEOPLE + Police.OFFICERS + ["qahramon"]:
		if OS.has_environment("ONLY") and OS.get_environment("ONLY") != n:
			continue
		var sc := load("res://assets/people/%s.glb" % n) as PackedScene
		if sc == null:
			print("no ", n)
			continue
		for pose: String in ["drive", "ride"]:
			var m := _make(sc, pose)
			var err := ResourceSaver.save(m, OUT + "%s_%s.res" % [n, pose], ResourceSaver.FLAG_COMPRESS)
			var size := FileAccess.get_file_as_bytes(OUT + "%s_%s.res" % [n, pose]).size()
			total += size
			print(n, " ", pose, " err ", err, " ", size / 1024, " KB, box ", m.get_aabb(), " surfaces ", m.get_surface_count())
	print("SITTERS DONE ", total / 1024, " KB")
	quit()


func _make(sc: PackedScene, pose: String) -> ArrayMesh:
	var holder := Node3D.new()
	root.add_child(holder)
	var m := sc.instantiate() as Node3D
	holder.add_child(m)
	var sk: Skeleton3D = Hero._find_skel(m)
	var head := sk.find_bone("Head")
	var toe := sk.find_bone("LeftToeBase")
	var to := Car._rel_xform(sk, holder)
	m.scale = Vector3.ONE * TALL / ((to * sk.get_bone_global_rest(head).origin).y - (to * sk.get_bone_global_rest(toe).origin).y)
	var rb := RbSit.new(sk)
	rb.play(RbSit.IDLE)
	rb.step(0.4)
	rb.apply(1.0, 0.0, 0.42)
	sk.force_update_all_bone_transforms()
	var F := Vector3(0, 0, 1)
	var UP := Vector3.UP
	var R := F.cross(UP)               # (the person's right)
	# the pelvis level and the back against the seat; the head stays level
	for b: Array in [["Spine", 0.5], ["Spine1", 0.3], ["Spine2", 0.2]]:
		_turn(sk, b[0], R, LEAN * float(b[1]))
	_turn(sk, "Neck", R, -LEAN * 0.55)
	_turn(sk, "Head", R, -LEAN * 0.35)
	var hips := _at(sk, "Hips")
	for s: float in [-1.0, 1.0]:
		var side := "Left" if s < 0.0 else "Right"
		var hip := _at(sk, side + "UpLeg")
		var foot := hips + F * (0.74 if pose == "drive" else 0.62) - UP * 0.36 + R * s * (0.11 if pose == "drive" else 0.13)
		RbSit.two_bone(sk, sk.find_bone(side + "UpLeg"), sk.find_bone(side + "Leg"), sk.find_bone(side + "Foot"), foot, hip + F + UP * 0.6 + R * s * 0.12, 1.0)
		var sh := _at(sk, side + "Arm")
		if pose == "drive":
			var axis := (F * 0.35 + UP * 0.94).normalized()
			var up_ := axis.cross(R).normalized()
			var a := 0.55 if s > 0.0 else PI - 0.55
			var grip := hips + WHEEL + (R * cos(a) + up_ * sin(a)) * 0.185 - F * 0.045 + axis * 0.03
			RbSit.two_bone(sk, sk.find_bone(side + "Arm"), sk.find_bone(side + "ForeArm"), sk.find_bone(side + "Hand"), grip, sh - UP * 0.5 + R * s * 0.45 - F * 0.1, 1.0)
			_curl(sk, side)
		else:
			var lap := hips + F * 0.34 + UP * 0.115 + R * s * 0.1
			RbSit.two_bone(sk, sk.find_bone(side + "Arm"), sk.find_bone(side + "ForeArm"), sk.find_bone(side + "Hand"), lap, sh - UP * 0.5 + R * s * 0.4 - F * 0.3, 1.0)
	sk.force_update_all_bone_transforms()
	hips = _at(sk, "Hips")
	var im := ImporterMesh.new()
	for mi: MeshInstance3D in Car._meshes(m):
		var skin := mi.skin
		if skin == null:
			continue
		var mats: Array[Transform3D] = []
		for i in skin.get_bind_count():
			var bi := skin.get_bind_bone(i)
			if bi < 0:
				bi = sk.find_bone(skin.get_bind_name(i))
			mats.append(sk.global_transform * sk.get_bone_global_pose(bi) * skin.get_bind_pose(i))
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var tt: Variant = arr[Mesh.ARRAY_TANGENT]
			var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bo.size() / v.size()
			for i in v.size():
				var p := Vector3.ZERO
				var q := Vector3.ZERO
				var tg := Vector3.ZERO
				for j in per:
					var w := we[i * per + j]
					if w <= 0.0:
						continue
					var x := mats[bo[i * per + j]]
					p += (x * v[i]) * w
					q += (x.basis * nn[i]) * w
					if tt != null:
						tg += (x.basis * Vector3(tt[i * 4], tt[i * 4 + 1], tt[i * 4 + 2])) * w
				v[i] = p - hips
				nn[i] = q.normalized()
				if tt != null:
					tg = tg.normalized()
					tt[i * 4] = tg.x
					tt[i * 4 + 1] = tg.y
					tt[i * 4 + 2] = tg.z
			var out := []
			out.resize(Mesh.ARRAY_MAX)
			out[Mesh.ARRAY_VERTEX] = v
			out[Mesh.ARRAY_NORMAL] = nn
			out[Mesh.ARRAY_TANGENT] = tt
			out[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
			out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, null, mi.name + ":" + str(s))
	im.generate_lods(60.0, 25.0, [])
	holder.queue_free()
	return im.get_mesh()


func _at(sk: Skeleton3D, bone: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin


func _turn(sk: Skeleton3D, bone: String, axis: Vector3, ang: float) -> void:
	var b := sk.find_bone(bone)
	if b < 0:
		return
	var ax := (sk.global_transform.affine_inverse().basis * axis).normalized()
	RbSit.set_global_rot(sk, b, Basis(ax, ang) * sk.get_bone_global_pose(b).basis.orthonormalized(), 1.0)
	sk.force_update_all_bone_transforms()


func _curl(sk: Skeleton3D, side: String) -> void:
	var a := sk.find_bone(side + "HandIndex1")
	var b := sk.find_bone(side + "HandPinky1")
	if a < 0 or b < 0:
		return
	for f in ["Index", "Middle", "Ring", "Pinky"]:
		for j in 3:
			var i := sk.find_bone(side + "Hand" + f + str(j + 1))
			if i < 0:
				continue
			var top := (sk.get_bone_global_pose(a).origin - sk.get_bone_global_pose(b).origin).normalized()
			RbSit.set_global_rot(sk, i, Basis(top, [0.9, 1.1, 0.7][j]) * sk.get_bone_global_pose(i).basis.orthonormalized(), 1.0)
			sk.force_update_all_bone_transforms()
