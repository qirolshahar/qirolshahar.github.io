extends Control
## v170: the film that plays while the game loads (the owner's Blender film of the game, without any words), with its own sound.
## The city is built on the main thread, which used to stand still for many seconds: the film would have stood with it. So
## whatever builds calls breathe() between two pieces of work; when a picture of the film is due it is drawn there and then,
## without going back to the engine's loop (nothing of the half-built game runs meanwhile).
## It lies over the loading screen's picture and under its words, and works with the loading screen of older programs too,
## which an update cannot renew (loading_screen.gd).
const PICTURE := "res://ui/film.ogv"
const SOUND := "res://ui/film.ogg"
const EVERY := 41                      ## ms between two pictures (24 a second)
const AT_ONCE := 2                     ## files read beforehand at a time
const TIMES := "user://yuklanish.cfg"  ## how long the last start took: the percentage runs evenly then
const GOLD := Color("e8b978")

static var it: Control                 ## the film that is playing now
static var _last := 0                  ## when the last picture was drawn
static var _wait := EVERY
static var _cost := 4.0
static var _drawn := 0
static var _read := 0
static var _egl: Object                ## Android only, see breathe()
static var LOG := OS.get_environment("FILM_LOG") != ""

var cover: CanvasLayer
var _pic: VideoStreamPlayer            ## not seen itself: it only opens the film's pictures, on another thread
var _job := -1
var _screen: TextureRect
var _voice: AudioStreamPlayer
var _from := 0                         ## when this round of the film began, ms
var _long := 33.0
var _round := 0
var _line: RID                         ## the bar and the percentage, drawn by hand: they move in breathe() too
var _font: Font
var _begun := 0
var _took := 0.0                       ## seconds the last start took from the same point; 0: not known
var _at := 0.0                         ## 0..1, never goes back
var _end := false


## the film for a loading screen; it does nothing where there is no picture to draw on or no film in the game
static func show_on(screen: CanvasLayer) -> void:
	if OS.get_environment("FILM_OFF") != "" or is_instance_valid(it) or screen == null or screen.get("gate_mode") == true or not screen.get("_ui") is Control:
		return
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(PICTURE):
		return
	if OS.has_feature("android") and Engine.has_singleton("JavaClassWrapper"):
		_egl = Engine.get_singleton("JavaClassWrapper").call("wrap", "android.opengl.EGL14")
	var f: Control = (load("res://scripts/film.gd") as GDScript).new()
	f.cover = screen
	it = f
	var ui: Control = screen.get("_ui")
	ui.add_child(f)
	# (over the background, the picture and its shade; under the words, the news of an update and its button)
	ui.move_child(f, mini(3, ui.get_child_count() - 1))


## Called by whatever builds, as often as it likes: draws the film's next picture when it is due.
static func breathe() -> void:
	var now := Time.get_ticks_msec()
	_feed()
	if now - _last < _wait:
		return
	if not is_instance_valid(it) or it._end or not it.is_inside_tree() or not it.get_viewport().disable_3d:
		_last = now
		return                                             # (with the city to draw behind it the engine's own frames do it)
	if LOG and now - _last > maxi(120, _wait + 60):
		var at := ""
		for s in get_stack().slice(1, 4):
			at += " < %s:%d" % [String(s.source).get_file(), s.line]
		print("FILM stood %d ms%s" % [now - _last, at])
	it._tick()
	if OS.has_feature("windows"):
		DisplayServer.force_process_and_drop_events()      # (or Windows calls the game "not responding")
	RenderingServer.force_draw(true, EVERY / 1000.0)
	if _egl:
		# on Android the picture is handed to the screen by Java, after the engine's step: not before the city stands
		_egl.call("eglSwapBuffers", _egl.call("eglGetCurrentDisplay"), _egl.call("eglGetCurrentSurface", 0x3059))
	_last = Time.get_ticks_msec()
	# where a picture is dear (no graphics card at all) fewer of them: they take a fifth of the time at most
	_cost = lerpf(_cost, _last - now, 0.2)
	_wait = maxi(EVERY - 4, roundi(_cost * 4.0))
	if LOG:
		_drawn += 1
		if _drawn % 50 == 0:
			print("FILMSUM %d pictures, %.1f ms each, film at %.2f, clock %.2f" % [_drawn, _cost, it._pic.stream_position, (_last - it._from) / 1000.0])


# ---- files read beforehand: half of the start was spent reading them one after another on the main thread.
# Only through the engine's own threaded loading: ResourceLoader.load() on a thread of ours sometimes waits for the main thread's
# next frame, and while the city is built there is none: both then wait for ever.
static var _soon: Array[String] = []   ## to be read, in the order they will be wanted
static var _asked := {}                ## being read or read already, not taken yet
static var _once := {}
static var _twice := {}

## these will be wanted soon: another thread reads them while the city is built
static func ahead(paths: Array) -> void:
	if not is_instance_valid(it) or it._end:
		return
	for p: String in paths:
		if not (p in _soon or _asked.has(p) or ResourceLoader.has_cached(p)) and ResourceLoader.exists(p):
			_soon.append(p)
	_feed()


static func _feed() -> void:
	if _soon.is_empty():
		return
	var busy := 0
	for p: String in _asked:
		if not _asked[p]:
			_asked[p] = ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS
			busy += int(not _asked[p])
	while busy < AT_ONCE and not _soon.is_empty():
		var p: String = _soon.pop_front()
		if ResourceLoader.load_threaded_request(p, "", false) == OK:
			_asked[p] = false
			busy += 1


## load(), but the film goes on: the file is read on another thread, if it has not been read already
static func fetch(path: String) -> Resource:
	if not is_instance_valid(it) or it._end:
		return load(path)
	var t0 := Time.get_ticks_msec()
	if not _asked.has(path):
		_soon.erase(path)
		if ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_request(path, "", false) != OK:
			return load(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		breathe()
		OS.delay_usec(300)
	_asked.erase(path)
	_feed()
	var got := ResourceLoader.load_threaded_get(path)
	if _once.has(path):
		_twice[path] = got                 # (some are wanted a dozen times: held until the end)
	_once[path] = true
	if LOG:
		_read += Time.get_ticks_msec() - t0
		print("FILMREAD %d %s sum %d" % [Time.get_ticks_msec() - t0, path, _read])
	return got


## what was read beforehand and not wanted in the end is let go
static func _leave() -> void:
	_soon.clear()
	if LOG:
		print("FILM not wanted: ", _asked.keys())
	for p: String in _asked:
		ResourceLoader.load_threaded_get(p)
	_asked.clear()
	_once.clear()
	_twice.clear()


func _ready() -> void:
	name = "Film"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pic = VideoStreamPlayer.new()
	_pic.stream = load(PICTURE)
	_pic.visible = false
	add_child(_pic)
	_screen = TextureRect.new()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_voice = AudioStreamPlayer.new()
	if ResourceLoader.exists(SOUND):
		_voice.stream = load(SOUND)
		if _voice.stream is AudioStreamOggVorbis:
			_voice.stream.loop = false
			_long = _voice.stream.get_length()
	add_child(_voice)
	# only the percentage, its bar and what must be read (a download, a fault) stay of the loading screen's words
	for key in ["eyebrow", "title", "location", "marker", "signature"]:
		var l := cover.get("_ui").get_node_or_null(key) as CanvasItem
		if l:
			l.visible = false
	for under in cover.get("_ui").get_children().slice(0, get_index()):
		if under is CanvasItem:
			under.visible = false          # (the picture and its shade: what nobody sees is not drawn)
	for key in ["_rail", "_pct"]:
		if cover.get(key) is CanvasItem:
			cover.get(key).visible = false
	_font = ThemeDB.fallback_font
	_line = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_line, get_canvas_item())
	RenderingServer.canvas_item_set_z_index(_line, 1)
	var cf := ConfigFile.new()
	if cf.load(TIMES) == OK:
		_took = clampf(float(cf.get_value("start", "seconds", 0.0)), 0.0, 900.0)
	_begun = Time.get_ticks_msec()
	_again()


func _exit_tree() -> void:
	_wait_job()
	if it == self:
		_leave()
	if _line.is_valid():
		RenderingServer.free_rid(_line)
		_line = RID()
	if it == self:
		it = null


func _again() -> void:
	_wait_job()
	_from = Time.get_ticks_msec()
	_pic.stop()
	_pic.play()
	_pic.set_process_internal(false)
	_screen.texture = _pic.get_video_texture()
	# a long download hears it many times: each time a little more quietly
	_voice.volume_db = maxf(-5.0 - 4.0 * _round, -24.0)
	_voice.play()
	_round += 1


## the next picture: opened beside the building, shown when it is ready. The film keeps to the clock, like its sound.
func _tick() -> void:
	if _job < 0 or WorkerThreadPool.is_task_completed(_job):
		_wait_job()
		if (Time.get_ticks_msec() - _from) / 1000.0 >= _long:
			_again()
		_job = WorkerThreadPool.add_task(_open_next, true)
	_paint()


func _open_next() -> void:
	# the engine lets no other thread near a node of the tree: here nothing else touches this one meanwhile (_wait_job)
	Thread.set_thread_safety_checks_enabled(false)
	_pic.notification(NOTIFICATION_INTERNAL_PROCESS)
	Thread.set_thread_safety_checks_enabled(true)


func _wait_job() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1


func _process(_dt: float) -> void:
	if not is_instance_valid(cover):
		return
	_tick()
	_last = Time.get_ticks_msec()
	var t := (_last - _from) / 1000.0
	if _voice.playing and t < _long - 1.0 and absf(_voice.get_playback_position() - t) > 0.6:
		_voice.seek(t)                     # (the phone lay aside meanwhile, or the computer slept)
	if cover.get("_done") == true and not _end:
		_end = true
		_leave()
		_store()
		create_tween().tween_property(_voice, "volume_db", -60.0, 0.5)
	# words only when there is something to say: a download, an update, a fault
	var st := cover.get("_status") as Label
	if st:
		st.visible = float(cover.get("_own")) >= 0.0 or not cover.is_processing()


func _paint() -> void:
	if not _line.is_valid():
		return
	var own := float(cover.get("_own"))
	var done := float(cover.get("_shown"))
	if own < 0.0:
		if _took > 1.0:
			done = clampf((Time.get_ticks_msec() - _begun) / 1000.0 / _took, 0.0, 0.99)
		if cover.get("_done") == true:
			done = 1.0
		_at = maxf(_at, done)
		done = _at
	else:
		_begun = Time.get_ticks_msec()      # (the time of a download is not the game's own)
	var k := clampf(minf(size.x / 1440.0, size.y / 810.0), 0.46, 1.55)
	var x := maxf(18.0, size.x * 0.05)
	var y := size.y - maxf(20.0, 34.0 * k)
	var wide := size.x - 2.0 * x
	var thick := maxf(3.0, 4.0 * k)
	RenderingServer.canvas_item_clear(_line)
	RenderingServer.canvas_item_add_rect(_line, Rect2(x, y, wide, thick), Color(1, 1, 1, 0.22))
	RenderingServer.canvas_item_add_rect(_line, Rect2(x, y, wide * done, thick), GOLD)
	var px := roundi(maxf(18.0, 34.0 * k))
	var text := "%d %%" % floori(done * 100.0 + 0.001)
	var at := Vector2(x, y - 12.0 * k)
	_font.draw_string_outline(_line, at, text, HORIZONTAL_ALIGNMENT_RIGHT, wide, px, maxi(2, roundi(5.0 * k)), Color(0, 0, 0, 0.45))
	_font.draw_string(_line, at, text, HORIZONTAL_ALIGNMENT_RIGHT, wide, px, Color.WHITE)


func _store() -> void:
	var cf := ConfigFile.new()
	cf.set_value("start", "seconds", (Time.get_ticks_msec() - _begun) / 1000.0)
	cf.save(TIMES)
