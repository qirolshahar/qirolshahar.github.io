extends SceneTree
## godot --headless --path godot --script res://tools/rooms/tighten.gd -- NAME ... : a room's light and reflections from
## RGBE (4 bytes a point) to BC6H (1 byte), which every computer's graphics read as it is. Half the file, a quarter of the
## video memory; rooms.gd unpacks it for phones.


func _init() -> void:
	for p in OS.get_cmdline_user_args():
		var to := "res://models/rooms/%s.res" % p
		var was := FileAccess.get_file_as_bytes(to).size()
		var d: RoomData = load(to)
		var t := Time.get_ticks_msec()
		for list: Array[Image] in [d.light, d.refl_day, d.refl_lamp]:
			for im in list:
				if im.is_compressed():
					continue
				im.convert(Image.FORMAT_RGBH)
				im.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC)
		var e := ResourceSaver.save(d, to, ResourceSaver.FLAG_COMPRESS)
		print("TIGHT ", p, " ", error_string(e), " format ", d.light[0].get_format(), " KB ", was / 1024, " -> ", FileAccess.get_file_as_bytes(to).size() / 1024, " s ", (Time.get_ticks_msec() - t) / 1000)
	quit()
