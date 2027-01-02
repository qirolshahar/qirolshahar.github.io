extends Node
# the film over the loading screen while the main thread is busy, as in the game: is it seen on a phone?
func _ready() -> void:
	go.call_deferred()
func go() -> void:
	var F: GDScript = load("res://scripts/film.gd")
	var c: CanvasLayer = (load("res://scripts/loading_screen.gd") as GDScript).new()
	get_tree().root.add_child(c)
	await get_tree().process_frame
	F.show_on(c)
	get_viewport().disable_3d = true
	for i in 60: await get_tree().process_frame
	print("SINOV egl ", F._egl, " film ", F.it)
	print("SINOV busy from ", Time.get_ticks_msec())
	var t0 := Time.get_ticks_msec()
	var x := 0
	while Time.get_ticks_msec() - t0 < 24000:
		for i in 3000: x += i
		F.breathe()
	print("SINOV busy to ", Time.get_ticks_msec(), " drawn ", F._drawn, " cost ", F._cost, " wait ", F._wait, " film ", F.it._pic.stream_position, " clock ", (Time.get_ticks_msec() - F.it._from) / 1000.0)
	for i in 60: await get_tree().process_frame
	c.finish()
	await get_tree().create_timer(1.5).timeout
	print("SINOV end, film there: ", is_instance_valid(F.it))
