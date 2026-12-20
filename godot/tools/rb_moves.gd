extends SceneTree
## Builds godot/mo/rb_moves.res: real motion-capture clips from the Microsoft Rocketbox library (MIT licence,
## github.com/microsoft/Microsoft-Rocketbox, Assets/Animations) moved onto the game's people skeleton.
## The game's people are Rocketbox avatars too, so this is the same body the capture was made for: each bone's
## turn away from the avatar's bind pose is copied, no proportions are guessed.
## Run: RB_SRC=/path/to/fbx godot --headless --path godot -s tools/rb_moves.gd
## RB_SRC holds Male_Adult_07.fbx (Assets/Avatars/Adults/Male_Adult_07/Export) and the m_*.max.fbx clips
## renamed to m_*.fbx.

const FPS := 30.0
const OUT := "res://mo/rb_moves.res"
const TARGET := "res://assets/people/rb_m07.glb"
const BIND := "Male_Adult_07.fbx"
## game clip name: [Rocketbox clip, loop, seconds of cross-fade that close the loop]
const CLIPS := {
	"Idle": ["m_idle_neutral_01", true, 0.8],
	"Walk": ["m_walk_neutral", true, 0.0],
	"Walk slow": ["m_walk_slow_01", true, 0.0],
	"Walk fast": ["m_walk_fast_01", true, 0.0],
	"Run": ["m_run_neutral", true, 0.0],
	"Run slow": ["m_run_slow_01", true, 0.0],
	"Sprint": ["m_run_fast_01", true, 0.0],
	"Walk start": ["m_walk_start", false, 0.0],
	"Walk stop": ["m_walk_stop", false, 0.0],
	"Run start": ["m_run_start", false, 0.0],
	"Run stop": ["m_run_stop", false, 0.0],
	"Turn left 90": ["m_turn_left_90", false, 0.0],
	"Turn right 90": ["m_turn_right_90", false, 0.0],
	"Turn left 180": ["m_turn_left_180", false, 0.0],
	"Turn right 180": ["m_turn_right_180", false, 0.0],
	"Sit down": ["m_sit_down_chair_01", false, 0.0],
	"Sit idle": ["m_sit_chair_idle_neutral_01", true, 0.8],
	"Stand up": ["m_sit_stand_up_chair_01", false, 0.0],
}
const MAP := {
	"Bip01 Pelvis": "Hips", "Bip01 Spine": "Spine", "Bip01 Spine1": "Spine1", "Bip01 Spine2": "Spine2",
	"Bip01 Neck": "Neck", "Bip01 Head": "Head",
	"Bip01 L Clavicle": "LeftShoulder", "Bip01 L UpperArm": "LeftArm", "Bip01 L Forearm": "LeftForeArm",
	"Bip01 L Hand": "LeftHand", "Bip01 R Clavicle": "RightShoulder", "Bip01 R UpperArm": "RightArm",
	"Bip01 R Forearm": "RightForeArm", "Bip01 R Hand": "RightHand",
	"Bip01 L Thigh": "LeftUpLeg", "Bip01 L Calf": "LeftLeg", "Bip01 L Foot": "LeftFoot", "Bip01 L Toe0": "LeftToeBase",
	"Bip01 R Thigh": "RightUpLeg", "Bip01 R Calf": "RightLeg", "Bip01 R Foot": "RightFoot", "Bip01 R Toe0": "RightToeBase",
}
const FINGERS := [["0", "Thumb"], ["1", "Index"], ["2", "Middle"], ["3", "Ring"], ["4", "Pinky"]]


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r:
			return r
	return null


func _fbx(path: String) -> Node:
	var doc := FBXDocument.new()
	var st := FBXState.new()
	if doc.append_from_file(path, st) != OK:
		return null
	return doc.generate_scene(st)


## global rest rotation and position of every bone, in skeleton space
func _rest(sk: Skeleton3D) -> Dictionary:
	var d := {}
	for b in sk.get_bone_count():
		d[sk.get_bone_name(b)] = sk.get_bone_global_rest(b)
	return d


func _init() -> void:
	var src := OS.get_environment("RB_SRC")
	var map := MAP.duplicate()
	for side in [["L", "Left"], ["R", "Right"]]:
		for f in FINGERS:
			map["Bip01 %s Finger%s" % [side[0], f[0]]] = "%sHand%s1" % [side[1], f[1]]
			map["Bip01 %s Finger%s1" % [side[0], f[0]]] = "%sHand%s2" % [side[1], f[1]]
			map["Bip01 %s Finger%s2" % [side[0], f[0]]] = "%sHand%s3" % [side[1], f[1]]
	var tgt := (load(TARGET) as PackedScene).instantiate()
	var sk_t := _find(tgt, "Skeleton3D") as Skeleton3D
	var bind := _fbx(src.path_join(BIND))
	var sk_c := _find(bind, "Skeleton3D") as Skeleton3D
	if sk_t == null or sk_c == null:
		push_error("rb_moves: missing skeleton")
		quit(1)
		return
	var rt := _rest(sk_t)
	var rc := _rest(sk_c)
	# the frame that turns the capture's skeleton space into the game skeleton's: up, left and size
	var up_s: Vector3 = (rc["Bip01 Head"].origin - rc["Bip01 Pelvis"].origin)
	var up_t: Vector3 = (rt["Head"].origin - rt["Hips"].origin)
	var scale: float = up_t.length() / up_s.length()
	var bs := _frame(up_s, rc["Bip01 L Thigh"].origin - rc["Bip01 R Thigh"].origin)
	var bt := _frame(up_t, rt["LeftUpLeg"].origin - rt["RightUpLeg"].origin)
	var m := (bt * bs.inverse()).orthonormalized()
	var mq := m.get_rotation_quaternion()
	var up_n: Vector3 = up_t.normalized()
	print("RBMOVES scale=", scale, " m=", m)
	var lib := AnimationLibrary.new()
	for name in CLIPS:
		var spec: Array = CLIPS[name]
		var root := _fbx(src.path_join(spec[0] + ".fbx"))
		if root == null:
			push_error("rb_moves: cannot read " + spec[0])
			continue
		var sk_a := _find(root, "Skeleton3D") as Skeleton3D
		var ap := _find(root, "AnimationPlayer") as AnimationPlayer
		var an := ap.get_animation(ap.get_animation_list()[0])
		var anim := _convert(an, sk_a, sk_t, rt, rc, map, mq, scale, up_n, spec[1], spec[2])
		lib.add_animation(name, anim)
		print("RBMOVES ", name, " <- ", spec[0], " len=", snappedf(anim.length, 0.01), " tracks=", anim.get_track_count())
		root.free()
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("RBMOVES saved ", OUT, " err=", err)
	tgt.free()
	bind.free()
	quit(0 if err == OK else 1)


func _frame(up: Vector3, left: Vector3) -> Basis:
	var y := up.normalized()
	var x := (left - y * left.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _convert(an: Animation, sk_a: Skeleton3D, sk_t: Skeleton3D, rt: Dictionary, rc: Dictionary, map: Dictionary,
		mq: Quaternion, scale: float, up_n: Vector3, loop: bool, fade: float) -> Animation:
	var nb := sk_a.get_bone_count()
	var rot_tr := PackedInt32Array()
	var pos_tr := PackedInt32Array()
	rot_tr.resize(nb)
	pos_tr.resize(nb)
	rot_tr.fill(-1)
	pos_tr.fill(-1)
	for t in an.get_track_count():
		var bi := sk_a.find_bone(String(an.track_get_path(t).get_concatenated_subnames()))
		if bi < 0:
			continue
		match an.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				rot_tr[bi] = t
			Animation.TYPE_POSITION_3D:
				pos_tr[bi] = t
	var n := maxi(int(round(an.length * FPS)), 2)
	if not loop:
		n += 1
	var tb := []                      # target bone names that get tracks, in skeleton order
	for b in sk_t.get_bone_count():
		var bn := sk_t.get_bone_name(b)
		if bn in map.values():
			tb.append(bn)
	var inv := {}
	for k in map:
		inv[map[k]] = k
	var frames := []                  # per frame: {bone: Quaternion local}, "hp": Vector3
	var pel_rest: Vector3 = rc["Bip01 Pelvis"].origin
	var hips_rest: Vector3 = rt["Hips"].origin
	for f in n:
		var time := minf(float(f) / FPS, an.length)
		var g := []
		g.resize(nb)
		for b in nb:
			var lr := sk_a.get_bone_rest(b)
			var q := an.rotation_track_interpolate(rot_tr[b], time) if rot_tr[b] >= 0 else lr.basis.get_rotation_quaternion()
			var p := an.position_track_interpolate(pos_tr[b], time) if pos_tr[b] >= 0 else lr.origin
			var l := Transform3D(Basis(q.normalized()), p)
			var par := sk_a.get_bone_parent(b)
			g[b] = l if par < 0 else (g[par] as Transform3D) * l
		var gt := {}
		var fr := {}
		for bn in tb:
			var sb := sk_a.find_bone(inv[bn])
			var ga: Quaternion = (g[sb] as Transform3D).basis.get_rotation_quaternion()
			var rcq: Quaternion = (rc[inv[bn]] as Transform3D).basis.get_rotation_quaternion()
			var rtq: Quaternion = (rt[bn] as Transform3D).basis.get_rotation_quaternion()
			var d := ga * rcq.inverse()
			gt[bn] = (mq * d * mq.inverse() * rtq).normalized()
			var pb := sk_t.get_bone_parent(sk_t.find_bone(bn))
			if pb < 0:
				fr[bn] = gt[bn]
			else:
				var pn := sk_t.get_bone_name(pb)
				var pq: Quaternion = gt[pn] if gt.has(pn) else (rt[pn] as Transform3D).basis.get_rotation_quaternion()
				fr[bn] = (pq.inverse() * gt[bn]).normalized()
		var pel: Vector3 = (g[sk_a.find_bone("Bip01 Pelvis")] as Transform3D).origin
		fr["hp"] = hips_rest + mq * ((pel - pel_rest) * scale)
		frames.append(fr)
	# a cycle that travels: take the travel away so it plays on the spot (the game moves the body)
	if loop:
		var p0: Vector3 = frames[0].hp
		var d: Vector3 = ((frames[n - 1].hp as Vector3) - p0) * (float(n) / float(n - 1))
		d -= up_n * d.dot(up_n)
		for f in n:
			frames[f].hp -= d * (float(f) / float(n))
	else:
		# a one-off clip (starting, stopping, turning) keeps where it ends up; only the sideways start is zeroed
		pass
	# close a loop that does not meet itself: cross-fade its last seconds into its start
	var k := int(round(fade * FPS))
	if loop and k > 1 and k < n / 2:
		var out := []
		for f in n - k:
			if f < k:
				var w := float(f) / float(k)
				var a: Dictionary = frames[n - k + f]
				var b: Dictionary = frames[f]
				var mix := {}
				for bn in tb:
					mix[bn] = (a[bn] as Quaternion).slerp(b[bn], w)
				mix["hp"] = (a.hp as Vector3).lerp(b.hp, w)
				out.append(mix)
			else:
				out.append(frames[f])
		frames = out
		n = frames.size()
	var anim := Animation.new()
	anim.length = float(n) / FPS if loop else float(n - 1) / FPS
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var pt := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pt, NodePath("Skeleton3D:Hips"))
	for f in n:
		anim.position_track_insert_key(pt, float(f) / FPS, frames[f].hp)
	for bn in tb:
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, NodePath("Skeleton3D:" + bn))
		var prev := Quaternion.IDENTITY
		for f in n:
			var q: Quaternion = frames[f][bn]
			if f > 0 and q.dot(prev) < 0.0:
				q = -q
			prev = q
			anim.rotation_track_insert_key(t, float(f) / FPS, q)
	return anim
