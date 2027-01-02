extends Node
## A tiny first scene. The loading artwork renders before the city scene and
## its script graph are read. Scene instantiation stays on the main thread.
const GAME := "res://main.tscn"
const Screen := preload("res://scripts/loading_screen.gd")

func _ready() -> void:
	_begin.call_deferred()

func _begin() -> void:
	var tree := get_tree()
	var cover := Screen.new()
	tree.root.add_child(cover)
	cover.set_stage("O‘yin fayllari yuklanmoqda", 0.06)
	# Give the player a drawn frame before asking Godot for the large scene.
	await tree.process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	await _data_pack(cover)
	var err := ResourceLoader.load_threaded_request(GAME, "PackedScene", false)
	if err != OK:
		cover.show_error("O‘yin fayllari ochilmadi. O‘yinni qayta ishga tushiring.")
		push_error("BOOT threaded request failed: %s" % error_string(err))
		if DisplayServer.get_name() == "headless":
			tree.quit(1)
		return
	var progress: Array = []
	while is_inside_tree():
		var status := ResourceLoader.load_threaded_get_status(GAME, progress)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not progress.is_empty():
					cover.set_stage("O‘yin fayllari yuklanmoqda", 0.06 + 0.54 * float(progress[0]))
			ResourceLoader.THREAD_LOAD_LOADED:
				var game := ResourceLoader.load_threaded_get(GAME) as PackedScene
				if game != null:
					cover.set_stage("Shahar tayyorlanmoqda", 0.62)
					await tree.process_frame
					if tree.change_scene_to_packed(game) == OK:
						return
				break
			_:
				break
		await tree.process_frame
	cover.show_error("O‘yin ochilmadi. O‘yinni qayta ishga tushiring.")
	push_error("BOOT main scene could not be loaded")
	if DisplayServer.get_name() == "headless":
		tree.quit(1)


# ---------------------------------------------------------------- v124: the phone's game data
## The phone APK is small (Samsung phones refused the 757 MB one as an invalid package) and carries the game's
## pictures, models and sounds as one file that it fetches from the release page at the first start, and again only
## when a new version needs a new one. res://data_pack.cfg exists only in that APK; everywhere else this does nothing.
const PACK_CFG := "res://data_pack.cfg"


func _data_pack(cover: CanvasLayer) -> void:
	if not FileAccess.file_exists(PACK_CFG):
		return
	var cf := ConfigFile.new()
	if cf.load(PACK_CFG) != OK:
		return
	var url := String(cf.get_value("pack", "url", ""))
	var want := int(cf.get_value("pack", "size", 0))
	var file := String(cf.get_value("pack", "file", ""))
	var dir := "user://data"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(file)
	for old in DirAccess.get_files_at(dir):
		if old != file:
			DirAccess.remove_absolute(dir.path_join(old))      # an older version's data: room for the new one
	var tries := 0
	while _length(path) != want:
		tries += 1
		DirAccess.remove_absolute(path)
		var ok := await _fetch(cover, url, path + ".part", want)
		if ok and _length(path + ".part") == want:
			DirAccess.rename_absolute(path + ".part", path)
		else:
			DirAccess.remove_absolute(path + ".part")
			for s in range(10, 0, -1):
				cover.set_stage("Yuklab bo‘lmadi (internetni tekshiring). %d soniyadan keyin yana urinib ko‘riladi" % s, 0.0)
				await get_tree().create_timer(1.0).timeout
	print("BOOT pack ready ", file, " ", want, " bytes, tries=", tries)
	if not ProjectSettings.load_resource_pack(path, true):
		DirAccess.remove_absolute(path)
		cover.show_error("O‘yin fayllari ochilmadi. O‘yinni qayta oching, fayllar yangidan yuklanadi.")
		await get_tree().create_timer(3600.0).timeout


func _length(path: String) -> int:
	if not FileAccess.file_exists(path):
		return -1
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else -1


func _fetch(cover: CanvasLayer, url: String, to: String, want: int) -> bool:
	var http := HTTPRequest.new()
	http.use_threads = true
	http.download_file = to
	http.download_chunk_size = 1 << 20
	http.max_redirects = 10
	add_child(http)
	var done: Array = []
	http.request_completed.connect(func(result: int, code: int, _h, _b) -> void: done.append([result, code]))
	if http.request(url) != OK:
		http.queue_free()
		return false
	var mb := float(want) / 1e6
	while done.is_empty():
		var got := float(maxi(http.get_downloaded_bytes(), 0)) / 1e6
		cover.set_stage("Birinchi ochilish: o‘yin fayllari yuklab olinmoqda, %d / %d MB" % [int(got), int(mb)],
				0.05 * got / maxf(mb, 1.0), clampf(got / maxf(mb, 1.0), 0.0, 1.0))
		await get_tree().create_timer(0.25).timeout
	http.queue_free()
	print("BOOT pack download result=", done[0][0], " code=", done[0][1])
	return done[0][0] == HTTPRequest.RESULT_SUCCESS and done[0][1] == 200
