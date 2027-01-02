extends Node
## A tiny first scene. The loading artwork renders before the city scene and
## its script graph are read.
## v165: this file and the loading screen come with the program and cannot be renewed by an update, so they only do what must
## come first: fetch the phone's game data, put what earlier updates brought over the game's own files, and hand on to
## updater.gd (looks for a newer game) and start.gd (opens it), which an update can renew.
const Screen := preload("res://scripts/loading_screen.gd")
const PROGRAM := 1                     ## what this program can run; an update that needs more asks for the new installer
const NEW := "user://yangi"            ## what updates brought: one pack, holat.json says which

var base := ""                         ## the game's own files: the program itself, or the phone's data

func _ready() -> void:
	get_tree().quit_on_go_back = false      # v169: the phone's Back does not end the game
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
	base = OS.get_executable_path()
	await _data_pack(cover)
	_mount()
	var updater: Node = (load("res://scripts/updater.gd") as GDScript).new()
	add_child(updater)
	await updater.run(self, cover)
	updater.queue_free()
	var start: Node = (load("res://scripts/start.gd") as GDScript).new()
	tree.root.add_child(start)
	start.run(cover)


## v165: the pack of the last update goes over the game's own files. It belongs to one installed game only: after a new
## installation it is thrown away, and so it is when the game did not get going with it five times in a row (a start that
## changes the renderer counts twice).
func _mount() -> void:
	var at := NEW + "/holat.json"
	if not FileAccess.file_exists(at):
		return
	var st: Variant = JSON.parse_string(FileAccess.get_file_as_string(at))
	if not st is Dictionary or not st.has_all(["file", "size", "base", "n"]):
		DirAccess.remove_absolute(at)
		return
	var path: String = NEW.path_join(String(st.file))
	var tried := int(FileAccess.get_file_as_string(NEW + "/sinov")) if FileAccess.file_exists(NEW + "/sinov") else 0
	if tried >= 5:
		var f := FileAccess.open(NEW + "/yomon", FileAccess.WRITE)      # not this one again: the next one may mend it
		if f:
			f.store_string(str(int(st.n)))
			f.close()
	if tried >= 5 or st.base != base_id() or _length(path) != int(st.size) or not ProjectSettings.load_resource_pack(path, true):
		print("BOOT update dropped ", st.file, " tried=", tried)
		DirAccess.remove_absolute(at)
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(NEW + "/sinov")
		return
	print("BOOT update ", st.file)


## where the game's pack begins inside a file: 0 for a pack, at the end of a program
static func pack_start(f: FileAccess) -> int:
	f.seek(0)
	if f.get_32() == 0x43504447:
		return 0
	var n := f.get_length()
	f.seek(n - 4)
	if f.get_32() != 0x43504447:
		return -1
	f.seek(n - 12)
	return n - 12 - f.get_64()


## the installed game: its size and the list of its files, which holds the MD5 of each
func base_id() -> String:
	var f := FileAccess.open(base, FileAccess.READ)
	if f == null:
		return ""
	var at := pack_start(f)
	if at < 0:
		return ""
	f.seek(at)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(f.get_buffer(1 << 20))
	return "%d-%s" % [f.get_length(), h.finish().hex_encode()]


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
	# v165: an app older than the two newest builds finds its data gone from the release: it takes the newest data then
	var own := ConfigFile.new()
	if own.load("user://data.cfg") == OK and String(own.get_value("pack", "for", "")) == file:
		want = int(own.get_value("pack", "size", want))
		file = String(own.get_value("pack", "file", file))
		url = url.get_base_dir().path_join(file)
	var first := file
	var path := dir.path_join(file)
	for old in DirAccess.get_files_at(dir):
		if old != file:
			DirAccess.remove_absolute(dir.path_join(old))      # an older version's data: room for the new one
	var tries := 0
	while _length(path) != want:
		tries += 1
		DirAccess.remove_absolute(path)
		var ok := await _fetch(cover, url, path + ".part", want)
		if not ok and _code == 404:
			var head := await _newest(url.get_base_dir())
			if head.has("data") and String(head.data.file) != file:
				file = String(head.data.file)
				want = int(head.data.size)
				url = url.get_base_dir().path_join(file)
				path = dir.path_join(file)
				own.set_value("pack", "for", first)
				own.set_value("pack", "file", file)
				own.set_value("pack", "size", want)
				own.save("user://data.cfg")
				continue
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
	base = path


var _code := 0                         ## the answer to the last download

func _newest(where: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	var out := {}
	if http.request(where.path_join("QirolShahar-Yangi-android.json")) == OK:
		var r: Array = await http.request_completed
		if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			var j: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
			if j is Dictionary:
				out = j
	http.queue_free()
	return out


func _length(path: String) -> int:
	return new_length(path)


static func new_length(path: String) -> int:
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
	_code = done[0][1]
	print("BOOT pack download result=", done[0][0], " code=", done[0][1])
	return done[0][0] == HTTPRequest.RESULT_SUCCESS and done[0][1] == 200
