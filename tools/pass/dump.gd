extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := (ResourceLoader.load(a[0]) as PackedScene).instantiate()
	var f := FileAccess.open(a[1] + "/geo.bin", FileAccess.WRITE)
	var head := []
	for mi: MeshInstance3D in n.get_children():
		for s in mi.mesh.get_surface_count():
			var ar: Array = mi.mesh.surface_get_arrays(s)
			var h := {"name": String(mi.name), "kind": mi.get_meta("kind", "post"), "cells": Array(mi.get_meta("cells", [])), "share": Array(mi.get_meta("share", []))}
			for q in [["v", 0], ["n", 1], ["c", 3], ["u", 4], ["u2", 5], ["i", 12]]:
				var x = ar[q[1]]
				if x == null or x.size() == 0: continue
				var b: PackedByteArray = x.to_byte_array()
				h[q[0]] = [f.get_position(), b.size()]
				f.store_buffer(b)
			head.append(h)
	FileAccess.open(a[1] + "/geo.json", FileAccess.WRITE).store_string(JSON.stringify(head))
	print("DUMP ", head.size())
	quit()
