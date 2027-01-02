extends SceneTree
## v166: what one stands on is solid from above only. Some triangles of the solid ground were wound the other way round: they are
## drawn, but a car fell through them (1300 square metres in all, seven places right on the streets). This turns them over.
## usage: godot --headless --path . --script tools/samarkand/solid_turn.gd

func _initialize() -> void:
	for dir: String in [City.DIR, City.SOUTH, City.NORTH]:
		var r := load(dir + "solid.res") as SamData
		var n := 0
		var size := 0.0
		for i in r.faces.size():
			if r.kinds[i] != "ground":
				continue
			var f := r.faces[i]
			for t in range(0, f.size(), 3):
				var up := (f[t + 2] - f[t]).cross(f[t + 1] - f[t])
				if up.y < -0.5 * up.length() and up.y < 0.0:
					var was := f[t + 1]
					f[t + 1] = f[t + 2]
					f[t + 2] = was
					n += 1
					size += up.length() * 0.5
			r.faces[i] = f
		print("TURNED %s %d triangles, %.0f square metres" % [dir, n, size])
		if n > 0:
			ResourceSaver.save(r, dir + "solid.res", ResourceSaver.FLAG_COMPRESS)
	quit()
