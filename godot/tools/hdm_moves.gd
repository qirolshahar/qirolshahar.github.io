extends SceneTree
## Builds mo/hdm_moves.res (an AnimationLibrary on the game's Rocketbox skeleton) from HDM05 motion capture already
## retargeted to it (tools/hdm/*.py writes <base>.meta.dat / <base>.f32.dat: per frame, 22 bones' local turns, then
## the hips' place). Clips named in the meta become animations at 30 fps.
## godot --headless --path . --script res://tools/hdm_moves.gd -- <base>
func _init():
	var base: String = OS.get_cmdline_user_args()[0]
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".meta.dat"))
	var buf := FileAccess.get_file_as_bytes(base + ".f32.dat")
	var n := int(meta.n)
	var bones: Array = meta.bones
	var nb := bones.size()
	var Q := buf.slice(0, n * nb * 16).to_float32_array()
	var HP := buf.slice(n * nb * 16).to_float32_array()
	var lib := AnimationLibrary.new()
	var fps := float(meta.get("fps", 30))
	for name in meta.clips:
		var c: Dictionary = meta.clips[name]
		var a := int(c.a)
		var b := int(c.b)
		var an := Animation.new()
		an.length = float(b - a) / fps if c.get("loop", false) else float(b - a - 1) / fps
		an.loop_mode = Animation.LOOP_LINEAR if c.get("loop", false) else Animation.LOOP_NONE
		var pt := an.add_track(Animation.TYPE_POSITION_3D)
		an.track_set_path(pt, NodePath("Skeleton3D:Hips"))
		for f in range(a, b):
			an.position_track_insert_key(pt, float(f - a) / fps, Vector3(HP[f * 3], HP[f * 3 + 1], HP[f * 3 + 2]))
		for bi in nb:
			var t := an.add_track(Animation.TYPE_ROTATION_3D)
			an.track_set_path(t, NodePath("Skeleton3D:" + str(bones[bi])))
			for f in range(a, b):
				var o := (f * nb + bi) * 4
				an.rotation_track_insert_key(t, float(f - a) / fps, Quaternion(Q[o], Q[o + 1], Q[o + 2], Q[o + 3]).normalized())
		lib.add_animation(StringName(name), an)
	var err := ResourceSaver.save(lib, "res://mo/hdm_moves.res", ResourceSaver.FLAG_COMPRESS)
	print("hdm_moves: ", lib.get_animation_list(), " err=", err)
	quit()
