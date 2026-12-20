extends SceneTree
## Checks the node-beam cage of the Gentra in the crash cases it covers:
## nodes stay behind the faces that pushed them (no overshoot), the metal
## stacks in order instead of passing itself, and a frame stays cheap.
const D = preload("res://lab/dynamics.gd")
const C = preload("res://lab/cage.gd")

func _initialize() -> void:
	var errors := 0
	var checks := 0
	# test, speed, post, drop height, roof first
	for cfg in [[1, 110, 0, 0, false], [1, 60, 0, 0, false], [1, 72, 1, 0, false], [1, 72, 2, 0, false], [1, 72, 3, 0, false], [1, 64, 4, 0, false],
			[3, 100, 0, 0, false], [4, 0, 0, 12, true], [6, 30, 0, 0, false], [9, 100, 0, 0, false], [7, 80, 0, 0, false]]:
		var d := D.new(cfg[0], 0, cfg[1], cfg[3], 1, 5)
		d.inverted = cfg[4]
		if cfg[0] == 1: d.configure_post(cfg[2])
		var worst := 0
		while not d.done:
			var t0 := Time.get_ticks_usec()
			d.step()
			worst = maxi(worst, Time.get_ticks_usec() - t0)
		var c = d.cage
		var load := maxf(maxf(d.crush.x, d.crush.y), d.crush.z)
		var tag := "test=%d post=%d" % [cfg[0] + 1, cfg[2]]
		var most := Vector3.ZERO
		for i in C.N:
			most = most.max((c.pos[i] - c.base[i]).abs())
		# Loaded axis: no deeper than the load. Other axes: the crushed metal
		# bulges and folds out of the way, but by less than half the stroke.
		var allow := Vector3(maxf(d.crush.x, 0.35 * load), maxf(d.crush.y, 0.4 * load), maxf(d.crush.z, 0.45 * load)) + Vector3.ONE * 0.06
		checks += 1
		if most.x > allow.x or most.y > allow.y or most.z > allow.z:
			errors += 1
			printerr("CAGE %s overshoot %s > %s" % [tag, str(most), str(allow)])
		checks += 1
		if load > 0.2 and c.max_disp < load * 0.8:
			errors += 1
			printerr("CAGE %s body did not follow the load: %.3f of %.3f" % [tag, c.max_disp, load])
		for ix in C.NX - 1:
			for iy in C.NY:
				for iz in C.NZ:
					checks += 1
					if c.pos[C.index(ix + 1, iy, iz)].x <= c.pos[C.index(ix, iy, iz)].x:
						errors += 1
						printerr("CAGE %s station %d passed station %d at %d,%d" % [tag, ix + 1, ix, iy, iz])
		for ix in C.NX:
			for iy in C.NY:
				for iz in C.NZ - 1:
					checks += 1
					if c.pos[C.index(ix, iy, iz + 1)].z <= c.pos[C.index(ix, iy, iz)].z:
						errors += 1
						printerr("CAGE %s column %d passed column %d at %d,%d" % [tag, iz + 1, iz, ix, iy])
		checks += 1
		if worst > 25000:
			errors += 1
			printerr("CAGE %s slow frame %.1f ms" % [tag, worst / 1000.0])
		print("CAGE %s load=%.3f max=%.3f broken=%d worst_ms=%.2f" % [tag, load, c.max_disp, c.broken, worst / 1000.0])
	var table := C.front_field(0, 4.52, 1.41, 0.9)
	checks += 1
	if table.size() != C.N * 8:
		errors += 1
		printerr("CAGE train table size %d" % table.size())
	print("CAGE %d checks, %d errors" % [checks, errors])
	quit(1 if errors > 0 else 0)
