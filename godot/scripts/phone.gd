class_name Phone
## v120: the Android phone build. Phones draw the same city with the light (OpenGL ES) renderer, a smaller picture, no
## sun shadows by default, fewer cars and people near the player and 30 frames a second, so the frame time stays even
## (a steady 30 looks smoother on a phone than 60 that drops). The touch buttons are in touch.gd.
## "-- --phone" on a PC starts the same phone setup, for the checks.

const FPS := 30
## picture size steps on a phone (no multisampling: phones pay most for it); the governor goes down them as on a PC
const FINE := [[0.75, Viewport.MSAA_DISABLED], [0.66, Viewport.MSAA_DISABLED], [0.58, Viewport.MSAA_DISABLED],
		[0.5, Viewport.MSAA_DISABLED]]
## frames a second under which the governor takes the next step (the cap is 30)
const PACE := 26.0
const CARS := 12              ## cars and people kept near the player (PC light renderer: 22 and 22)
const PEOPLE := 12
const FAR := 650.0            ## camera's far plane: the fog covers the end
## v166: a phone with 4 GB closes the game once it takes some 2 GB (it took 3): fewer makes of car at a time beside the usual
## ones, fewer whole cars waiting at the kerb, rooms fetched from closer by
const MAKES := 3
const KERB := 10
const ROOM_NEAR := 32.0       ## metres from a building's middle at which its inside is fetched, and at which it is let go
const ROOM_FAR := 60.0
const DRAW := 90.0            ## parked cars drawn this far (PC light renderer: 130 m)

## v166: a start that never got as far as 15 seconds of play was most likely cut off by the phone for want of memory: the next one
## is a lighter one (fewer makes of car, fewer cars and people), until a game has been played for five minutes without that
const MARK := "user://telefon.txt"
static var lean := false
static var _cuts := -1                ## how often that has happened (-1: nobody keeps count, as in the tests on a computer)

static func begin() -> void:
	if not (OS.has_feature("mobile") or OS.has_environment("PHONE_MARK")):
		return
	var was := (FileAccess.get_file_as_string(MARK) if FileAccess.file_exists(MARK) else "ok 0").split(" ")
	_cuts = int(was[1]) if was.size() > 1 else 0
	_cuts += int(was[0] == "start")
	lean = was[0] != "ok"
	_mark("start")
	if lean:
		print("PHONE the last start was cut off (", _cuts, " so far): a lighter one")


## 15 seconds of play, and then five minutes: after that it may try the full one again, but only once
static func settled(long := false) -> void:
	_mark("lean" if lean and (not long or _cuts > 1) else "ok")


static func _mark(what: String) -> void:
	if _cuts < 0:
		return
	var f := FileAccess.open(MARK, FileAccess.WRITE)
	if f:
		f.store_string("%s %d" % [what, _cuts])
		f.close()


static func makes() -> int:
	return 0 if lean else MAKES


static func kerb() -> int:
	return 4 if lean else KERB


static func cars() -> int:
	return 7 if lean else CARS


static func people() -> int:
	return 7 if lean else PEOPLE


static func on() -> bool:
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--phone")


## v165: what the game takes of the phone's memory, in MB, for the log: a phone closes a game that takes too much without
## a word. rss = all of it in memory now, swap = pushed out, tex/buf = pictures and shapes at the graphics chip, free = what
## the phone could still give. Also on a PC with MEMLOG=1.
static func mem(tag: String) -> void:
	if not (OS.has_feature("mobile") or OS.get_environment("MEMLOG") != ""):
		return
	var got := {}
	for file: String in ["/proc/self/status", "/proc/meminfo"]:
		var f := FileAccess.open(file, FileAccess.READ)
		if f == null:
			continue
		for _i in 80:
			var l := f.get_line()
			if l == "":
				break
			var k := l.get_slice(":", 0)
			if k in ["VmRSS", "RssAnon", "VmSwap", "VmHWM", "MemAvailable", "MemTotal"]:
				got[k] = int(l.get_slice(":", 1).strip_edges().get_slice(" ", 0)) >> 10
	print("MEM %-26s %5.1f s rss=%d anon=%d swap=%d peak=%d static=%d tex=%d buf=%d free=%d of %d" % [tag, Time.get_ticks_msec() / 1000.0,
		got.get("VmRSS", 0), got.get("RssAnon", 0), got.get("VmSwap", 0), got.get("VmHWM", 0), int(Performance.get_monitor(Performance.MEMORY_STATIC)) >> 20,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) >> 20,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) >> 20, got.get("MemAvailable", 0), got.get("MemTotal", 0)])
