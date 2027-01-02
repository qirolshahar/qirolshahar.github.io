extends Node
## Opens the city behind the loading screen (boot.gd calls it once everything is in place). Scene instantiation stays on
## the main thread.
const GAME := "res://main.tscn"

func run(cover: CanvasLayer) -> void:
	var tree := get_tree()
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
						queue_free()
						return
				break
			_:
				break
		await tree.process_frame
	cover.show_error("O‘yin ochilmadi. O‘yinni qayta ishga tushiring.")
	push_error("BOOT main scene could not be loaded")
	if DisplayServer.get_name() == "headless":
		tree.quit(1)
