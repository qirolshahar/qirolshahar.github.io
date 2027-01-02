extends SceneTree
## v166, phone build only (godot-android.yml, before the second import): the sets of pictures (fronts, ground, leaves, rooms ...)
## at half the size. Godot's importer has no size limit for sets, so a phone carried them as large as a computer: 250 MB of its
## memory. A phone's picture is small: nobody sees it. The slices have even sizes, so none runs into its neighbour.

const KEEP := ["panes", "behind", "l_scan2048", "scan2048"]       ## numbers, or small already


func _initialize() -> void:
	var n := 0
	var was := 0
	for path in _all("res://models"):
		if path.get_file().get_basename() in KEEP or not FileAccess.get_file_as_string(path + ".import").contains('importer="2d_array_texture"'):
			continue
		var im := Image.load_from_file(ProjectSettings.globalize_path(path))
		if im == null or im.get_width() % 2 != 0 or im.get_height() % 2 != 0:
			push_error("phone arrays: cannot halve " + path)
			quit(1)
			return
		was += im.get_width() * im.get_height()
		im.shrink_x2()
		# (the fourth number is no transparency but another measure: a lossy picture would lose the other three where it is nought)
		var plain := im.detect_alpha() == Image.ALPHA_NONE
		if im.save_webp(ProjectSettings.globalize_path(path), plain, 0.97) != OK:
			push_error("phone arrays: cannot write " + path)
			quit(1)
			return
		n += 1
	print("PHONE ARRAYS %d sets halved, %d million dots before" % [n, was / 1000000])
	quit()


func _all(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_all(dir + "/" + d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".webp") and FileAccess.file_exists(dir + "/" + f + ".import"):
			out.append(dir + "/" + f)
	return out
