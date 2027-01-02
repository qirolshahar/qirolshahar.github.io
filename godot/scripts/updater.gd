extends Node
## v165: the game brings itself up to date. Once installed it never has to be downloaded again: at its start it asks for the
## newest build (a file of a few hundred bytes), and when there is one it fetches only the files that changed, shows how far
## it is, and opens as the new game. Without the internet, or when something fails, the game starts as it is and tries
## again next time; what has been fetched already is kept.
## tools/mkupdate.py makes what is read here. Every file of a pack has its MD5 in the pack's own list, so the game knows
## exactly what it has.
const Boot := preload("res://scripts/boot.gd")
const HOME := "https://github.com/qirolshahar/qirolshahar.github.io/releases/download/godot-latest/"
const DIR := Boot.NEW
const SEG := 4 << 20                   ## fetched in pieces of this size: a lost connection costs one piece at most
const GAP := 65536                     ## two wanted files this near to each other are fetched in one go
const LANES := 3

var cover: CanvasLayer
var home := HOME
var _jobs: Array = []
var _live := 0
var _lost := false
var _got := {}                         ## piece -> bytes so far
var _all := 0


## main calls this when the city stands: the update works
static func settled() -> void:
	if FileAccess.file_exists(DIR + "/sinov"):
		DirAccess.remove_absolute(DIR + "/sinov")


func run(boot: Node, c: CanvasLayer) -> void:
	cover = c
	await _look(boot)
	if cover.has_method("offer_later"):
		cover.offer_later(false)
	# the game starts with an update over it: counted until the city stands (boot.gd drops it after five failures)
	if FileAccess.file_exists(DIR + "/holat.json") and DisplayServer.get_name() != "headless":
		var n := int(FileAccess.get_file_as_string(DIR + "/sinov")) if FileAccess.file_exists(DIR + "/sinov") else 0
		_store(DIR + "/sinov", str(n + 1).to_utf8_buffer())


func _look(boot: Node) -> void:
	var me: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://versiya.json"))
	if not me is Dictionary or int(me.get("n", 0)) <= 0:
		return                                 # a game run from its sources
	var test := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--yangi=http://127.0.0.1:"):
			home = a.trim_prefix("--yangi=")
			test = true
	if not test and (DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().is_empty()):
		return
	var platform := String(me.platform)
	cover.set_stage("Yangilik bor-yo‘qligi tekshirilmoqda", 0.06)
	var said := (await _ask("QirolShahar-Yangi-%s.json" % platform, 6.0)).get_string_from_utf8()
	var head: Variant = JSON.parse_string(said) if said != "" else null
	if not head is Dictionary or not head.has_all(["n", "name", "index", "index_md5"]):
		print("UPDATE no answer")
		return
	print("UPDATE here=", int(me.n), " newest=", int(head.n), " ", head.name)
	if int(head.n) <= int(me.n):
		return
	if FileAccess.file_exists(DIR + "/yomon") and int(FileAccess.get_file_as_string(DIR + "/yomon")) >= int(head.n):
		return
	if int(head.get("needs", 1)) > boot.PROGRAM:
		cover.set_stage("Yangi o‘yin chiqdi: uni qirolshahar.github.io/yuklab sahifasidan o‘rnating", 0.06)
		await get_tree().create_timer(6.0).timeout
		return
	var gz := await _ask(String(head.index), 40.0)
	if gz.is_empty() or _md5(gz) != String(head.index_md5):
		print("UPDATE no list")
		return
	var idx: Variant = JSON.parse_string(gz.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	if not idx is Dictionary or int(idx.n) != int(head.n):
		return
	await _bring(boot, head, idx)


func _bring(boot: Node, head: Dictionary, idx: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var base := _list(boot.base)
	if base.is_empty():
		print("UPDATE the game's own pack is not readable: ", boot.base)
		return
	var st: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/holat.json")) if FileAccess.file_exists(DIR + "/holat.json") else null
	var old_path := DIR.path_join(String(st.file)) if st is Dictionary else ""
	var old := _list(old_path) if old_path != "" else {}
	# what the new pack holds: everything that is not as in the installed game, and whatever the pack now in use holds
	var files: Dictionary = idx.files
	var plan: Array = []                   # [name, size, md5, where from: 0 installed game, 1 old pack, 2 fetched, offset or entry]
	var want: Array = []
	for name: String in files:
		var v: Array = files[name]
		var own: bool = base.has(name) and base[name][2] == v[0]
		if own and not old.has(name):
			continue
		if own:
			plan.append([name, int(v[1]), v[0], 0, base[name][0]])
		elif old.has(name) and old[name][2] == v[0]:
			plan.append([name, int(v[1]), v[0], 1, old[name][0]])
		elif v.size() > 2:
			plan.append([name, int(v[1]), v[0], 2, v])
			want.append(v)
		else:
			print("UPDATE nowhere to be had: ", name)
			return
	var gone: Array = []
	for d: Dictionary in [base, old]:
		for name: String in d:
			if not files.has(name) and not gone.has(name):
				gone.append(name)
	# the wanted files as pieces of the release's packs
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3] if a[2] == b[2] else a[2] < b[2])
	var runs: Array = []                   # [pack, from, to]
	for v: Array in want:
		var a := int(v[3])
		var b := a + int(v[4])
		if not runs.is_empty() and runs[-1][0] == int(v[2]) and a - runs[-1][2] <= GAP:
			runs[-1][2] = maxi(runs[-1][2], b)
		else:
			runs.append([int(v[2]), a, b])
	var parts: Array = []                  # [pack, from, to, file]
	_all = 0
	for r: Array in runs:
		var a: int = r[1]
		while a < r[2]:
			var b := mini(a + SEG, r[2])
			parts.append([r[0], a, b, DIR.path_join("b_%s_%d_%d" % [String(idx.packs[r[0]]).get_basename().get_slice("-", 3), a, b])])
			_all += b - a
			a = b
	var need := 0
	for p: Array in plan:
		need += p[1]
	var room := DirAccess.open(DIR).get_space_left()
	print("UPDATE files=", plan.size(), " to fetch=", want.size(), " bytes=", _all, " pieces=", parts.size(), " gone=", gone.size(), " room=", room)
	if room > 0 and room < need + _all + (64 << 20):
		cover.set_stage("Yangilanish uchun diskda joy yetmadi: %d MB bo‘shating" % ceili((need + _all) / 1e6 + 64), 0.06)
		await get_tree().create_timer(5.0).timeout
		return
	if not await _fetch(head, idx, parts):
		return
	# one new pack out of the three sources
	var name := "yangi-%d.pck" % int(head.n)
	var path := DIR.path_join(name)
	if not await _write(path + ".part", plan, gone, parts, FileAccess.open(boot.base, FileAccess.READ), FileAccess.open(old_path, FileAccess.READ) if old_path != "" else null):
		DirAccess.remove_absolute(path + ".part")
		for p: Array in parts:
			DirAccess.remove_absolute(p[3])           # one of them is not what it should be: all of them anew next time
		return
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(path + ".part", path)
	if not ProjectSettings.load_resource_pack(path, true):
		DirAccess.remove_absolute(path)
		return
	_store(DIR + "/holat.json", JSON.stringify({"n": int(head.n), "file": name, "size": boot._length(path), "base": boot.base_id()}).to_utf8_buffer())
	settled()
	for f in DirAccess.get_files_at(DIR):
		if f != name and f != "holat.json" and f != "yomon":
			DirAccess.remove_absolute(DIR.path_join(f))
	print("UPDATE done ", name)
	cover.set_stage("O‘yin yangilandi: " + String(head.name), 0.06)
	await get_tree().create_timer(0.8).timeout


# ---------------------------------------------------------------- fetching
func _fetch(head: Dictionary, idx: Dictionary, parts: Array) -> bool:
	_jobs = []
	_got = {}
	_lost = false
	for p: Array in parts:
		if Boot.new_length(p[3]) == p[2] - p[1]:
			_got[p[3]] = p[2] - p[1]
		else:
			_jobs.append(p)
	if _jobs.is_empty():
		return true
	if cover.has_method("offer_later"):
		cover.offer_later(true)
	var lines: Array = head.get("news", [])
	if not lines.is_empty() and cover.has_method("tell"):
		cover.tell(" ".join(PackedStringArray(lines)))
	for i in LANES:
		_lane(idx)
	while _live > 0:
		var n := 0
		for k: String in _got:
			n += _got[k]
		var part := clampf(float(n) / maxf(_all, 1.0), 0.0, 1.0)
		cover.set_stage("Yangilanish yuklanmoqda: %s / %s MB" % [_mb(n), _mb(_all)], 0.06, part)
		if cover.get("later") == true:
			_lost = true
		await get_tree().create_timer(0.1).timeout
	if _lost:
		print("UPDATE put off")
		if cover.get("later") != true:
			cover.set_stage("Yangilanish oxirigacha yuklanmadi, keyingi safar davom etadi", 0.06, 0.0)
			await get_tree().create_timer(2.0).timeout
		return false
	return true


static func _mb(n: float) -> String:
	return "%.1f" % (n / 1e6) if n < 2e7 else str(roundi(n / 1e6))


func _lane(idx: Dictionary) -> void:
	_live += 1
	while not _jobs.is_empty() and not _lost:
		var p: Array = _jobs.pop_front()
		var ok := false
		for i in 5:
			ok = await _piece(home + String(idx.packs[p[0]]), p)
			if ok or _lost:
				break
			await get_tree().create_timer(1.0 + 2.0 * i).timeout
		if not ok:
			_lost = true
	_live -= 1


func _piece(url: String, p: Array) -> bool:
	var size: int = p[2] - p[1]
	var http := HTTPRequest.new()
	http.use_threads = true
	http.download_file = p[3] + ".part"
	http.download_chunk_size = 1 << 18
	http.max_redirects = 10
	add_child(http)
	var done: Array = []
	http.request_completed.connect(func(result: int, code: int, _h, _b) -> void: done.append_array([result, code]))
	if http.request(url, PackedStringArray(["Range: bytes=%d-%d" % [p[1], p[2] - 1]])) != OK:
		http.queue_free()
		return false
	var quiet := 0.0
	var was := 0
	while done.is_empty() and not _lost and quiet < 25.0:
		await get_tree().create_timer(0.1).timeout
		var n := mini(maxi(http.get_downloaded_bytes(), 0), size)
		quiet = quiet + 0.1 if n == was else 0.0
		was = n
		_got[p[3]] = n
	if done.is_empty():
		http.cancel_request()
	http.queue_free()
	await get_tree().process_frame             # (the file is closed with the node)
	if done.size() == 2 and done[0] == HTTPRequest.RESULT_SUCCESS and done[1] == 206 and Boot.new_length(p[3] + ".part") == size:
		_got[p[3]] = size
		return DirAccess.rename_absolute(p[3] + ".part", p[3]) == OK
	if not _lost:
		print("UPDATE piece failed ", p[3].get_file(), " ", done)
	_got[p[3]] = 0
	DirAccess.remove_absolute(p[3] + ".part")
	return false


func _ask(file: String, wait: float) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.timeout = wait
	http.max_redirects = 10
	add_child(http)
	var out := PackedByteArray()
	if http.request(home + file) == OK:
		var r: Array = await http.request_completed
		if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			out = r[3]
	http.queue_free()
	return out


# ---------------------------------------------------------------- packs
## the files of a pack: name -> [place in the file, size, md5]
func _list(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var at := Boot.pack_start(f)
	if at < 0:
		return out
	f.seek(at + 4)
	if f.get_32() != 2:
		return out
	f.get_32(); f.get_32(); f.get_32()
	var flags := f.get_32()
	var from := f.get_64() + (at if flags & 2 else 0)
	f.seek(f.get_position() + 64)
	for i in f.get_32():
		var name := f.get_buffer(f.get_32()).get_string_from_utf8()
		var off := f.get_64()
		var size := f.get_64()
		var md := f.get_buffer(16).hex_encode()
		if f.get_32() == 0:
			out[name] = [from + off, size, md]
	return out


func _write(path: String, plan: Array, gone: Array, parts: Array, base: FileAccess, old: FileAccess) -> bool:
	var names: Array = []
	var head := 4 * 6 + 8 + 64 + 4
	for p: Array in plan:
		names.append(_padded(p[0]))
		head += 4 + names[-1].size() + 36
	for g: String in gone:
		names.append(_padded(g))
		head += 4 + names[-1].size() + 36
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	for v: int in [0x43504447, 2, 4, 0, 0, 0]:
		f.store_32(v)
	f.store_64(head)
	for i in 16:
		f.store_32(0)
	f.store_32(plan.size() + gone.size())
	var at := 0
	for i in names.size():
		f.store_32(names[i].size())
		f.store_buffer(names[i])
		if i < plan.size():
			f.store_64(at)
			f.store_64(plan[i][1])
			f.store_buffer((plan[i][2] as String).hex_decode())
			f.store_32(0)
			at += plan[i][1]
		else:                                        # the new game has it no more
			f.store_64(0)
			f.store_64(0)
			f.store_buffer(PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
			f.store_32(2)
	if f.get_position() != head:
		push_error("UPDATE pack head %d %d" % [f.get_position(), head])
		return false
	var open := {}
	var t := Time.get_ticks_msec()
	for i in plan.size():
		var p: Array = plan[i]
		var b: PackedByteArray
		if p[3] == 2:
			var v: Array = p[4]
			b = _cut(parts, open, int(v[2]), int(v[3]), int(v[4]))
			if int(v[5]) == 1 and not b.is_empty():
				b = b.decompress(p[1], FileAccess.COMPRESSION_GZIP)
		else:
			var src := base if p[3] == 0 else old
			src.seek(p[4])
			b = src.get_buffer(p[1])
		if b.size() != p[1] or (p[1] > 0 and _md5(b) != p[2]):
			print("UPDATE not as it should be: ", p[0], " ", b.size(), " of ", p[1])
			return false
		f.store_buffer(b)
		if Time.get_ticks_msec() - t > 60:
			cover.set_stage("Yangilanish o‘rnatilmoqda", 0.06, float(i) / plan.size())
			await get_tree().process_frame
			t = Time.get_ticks_msec()
	var ok := f.get_error() == OK and f.get_position() == head + at
	f.close()
	return ok


## a stretch of a release pack out of the fetched pieces
func _cut(parts: Array, open: Dictionary, pack: int, from: int, size: int) -> PackedByteArray:
	var out := PackedByteArray()
	for p: Array in parts:
		if p[0] != pack or p[2] <= from or p[1] >= from + size:
			continue
		if not open.has(p[3]):
			open[p[3]] = FileAccess.open(p[3], FileAccess.READ)
		var f: FileAccess = open[p[3]]
		if f == null:
			break
		var a := maxi(from, p[1])
		f.seek(a - p[1])
		out.append_array(f.get_buffer(mini(from + size, p[2]) - a))
	return out


static func _padded(name: String) -> PackedByteArray:
	var b := name.to_utf8_buffer()
	while b.size() % 4 != 0:
		b.append(0)
	return b


static func _md5(b: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish().hex_encode()


static func _store(path: String, b: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_buffer(b)
		f.close()
