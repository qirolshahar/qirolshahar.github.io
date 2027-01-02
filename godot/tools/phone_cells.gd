extends SceneTree
## v166, phone build only (godot-android.yml runs it after the import): the streets, kerbs, roofs, fronts, street life and solid
## ground of the town cut into tracts of 240 m, a file each, so that a phone holds only those around the player (City.Tract)
## and not 200 MB of streets it cannot see. The files they come from go then: the phone never reads them.
## usage: godot --headless --path . --script tools/phone_cells.gd [-- --keep]


func _initialize() -> void:
	var keep := OS.get_cmdline_user_args().has("--keep")
	for dir: String in [City.DIR, City.SOUTH, City.NORTH]:
		_cut(dir, keep)
	_cut_shirin(keep)
	quit()


func _own(r: Resource) -> Resource:
	r.resource_path = ""                # (or the new file would only point at the old one)
	return r


func _save(r: SamData, path: String) -> void:
	var err := ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("phone cells: %s not written (%d)" % [path, err])
		quit(1)


func _cut(dir: String, keep: bool) -> void:
	var to := dir + "cells/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	var from := {}
	for n in ["city", "life", "solid"]:
		from[n] = load(dir + n + ".res") as SamData
	var city: SamData = from.city
	var mid: Array[Vector2] = []
	for i in city.meshes.size():
		if city.kinds[i] == "ground":
			mid.append(Vector2(city.origins[i].x, city.origins[i].z))
	var tract: Array[SamData] = []
	var ground: Array[SamData] = []
	var box: Array[Rect2] = []
	for m in mid:
		tract.append(SamData.new())
		ground.append(SamData.new())
		box.append(Rect2(m - Vector2.ONE * 120.0, Vector2.ONE * 240.0))
	var near := func(o: Vector3) -> int:
		var best := 0
		for k in mid.size():
			if (mid[k] - Vector2(o.x, o.z)).abs()[(mid[k] - Vector2(o.x, o.z)).abs().max_axis_index()] < \
					(mid[best] - Vector2(o.x, o.z)).abs()[(mid[best] - Vector2(o.x, o.z)).abs().max_axis_index()]:
				best = k
		return best
	var n := 0
	for what in ["city", "life"]:
		var r: SamData = from[what]
		for i in r.meshes.size():
			var k: int = near.call(r.origins[i])
			tract[k].meshes.append(_own(r.meshes[i]))
			tract[k].origins.append(r.origins[i])
			tract[k].kinds.append(r.kinds[i] if what == "city" else "life")
			var b := r.meshes[i].get_aabb()
			box[k] = box[k].merge(Rect2(r.origins[i].x + b.position.x, r.origins[i].z + b.position.z, b.size.x, b.size.z))
			n += 1
	var solid: SamData = from.solid
	for i in solid.faces.size():
		var k: int = near.call(solid.origins[i])
		ground[k].faces.append(solid.faces[i])
		ground[k].origins.append(solid.origins[i])
		ground[k].kinds.append(solid.kinds[i])
	var list := []
	for k in mid.size():
		_save(tract[k], to + "%d.res" % k)
		_save(ground[k], to + "%d_solid.res" % k)
		list.append([box[k].position.x, box[k].position.y, box[k].end.x, box[k].end.y])
	# what belongs to the whole of it: the fronts' shapes and where they stand; posts, seats and wires
	var rest := SamData.new()
	for p in ["area", "fronts", "shapes", "unit_front", "unit_origin", "unit_count", "unit_buffer", "ids", "more"]:
		rest.set(p, city.get(p))
	for s in rest.shapes:
		_own(rest.shapes[s])
	if rest.ids:
		_own(rest.ids)
	_save(rest, to + "city.res")
	var lrest := SamData.new()
	lrest.more = from.life.more
	_save(lrest, to + "life.res")
	var f := FileAccess.open(to + "list.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"tracts": list}))
	f.close()
	print("PHONE CELLS %s: %d pieces in %d tracts" % [dir, n, mid.size()])
	from.clear()
	if not keep:
		for what in ["city", "life", "solid"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + what + ".res"))


## Shirin: what is drawn from near by only (the towers' balconies, the parks' furniture: three quarters of it all), a file each
func _cut_shirin(keep: bool) -> void:
	var to := Shirin.FILE.get_base_dir() + "/cells/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	var r := load(Shirin.FILE) as SamData
	var rest := SamData.new()
	for p in ["area", "fronts", "origins", "shapes", "unit_front", "unit_origin", "unit_count", "unit_buffer", "faces", "more"]:
		rest.set(p, r.get(p))
	var loose := []
	for i in r.meshes.size():
		if r.kinds[i] in ["near", "mid"]:
			var one := SamData.new()
			one.meshes.append(_own(r.meshes[i]))
			_save(one, to + "%d.res" % i)
			loose.append([i, r.kinds[i], r.meshes[i].get_aabb().get_center()])
		else:
			rest.meshes.append(_own(r.meshes[i]))
			rest.kinds.append(r.kinds[i])
	rest.more = r.more.duplicate()
	rest.more.loose = loose
	for k in rest.more:
		if rest.more[k] is Resource:
			_own(rest.more[k])
	_save(rest, to + "core.res")
	print("PHONE CELLS shirin: %d pieces on their own, %d stay together" % [loose.size(), rest.meshes.size()])
	if not keep:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Shirin.FILE))
