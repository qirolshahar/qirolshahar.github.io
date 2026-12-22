extends SceneTree
## Stills of the 350Z in the crash range's other tests, for checking wheels, body and glass.
## xvfb-run godot --path . --resolution 1152x648 -s tools/z350_tests_shots.gd -- OUTPUT_DIR [case,case...]
const Lab = preload("res://lab/lab.gd")
const D = preload("res://lab/dynamics.gd")
# name: [mode, setup values, moments (fraction of the damage phase)]
const CASES := {
	"press": [3, {}, [0.35, 0.6, 1.0]],
	"drop5": [4, {"height_m": 5}, [0.3, 1.0]],
	"drop20": [4, {"height_m": 20}, [0.3, 1.0]],
	"drop100": [4, {"height_m": 100}, [0.3, 1.0]],
	"roof5": [4, {"height_m": 5, "roof_first": true}, [1.0]],
	"hammer": [9, {"speed": 70}, [0.5, 1.0]],
	"roller": [6, {}, [0.6, 1.0]],
	"pole": [1, {"pole": 2, "speed": 64}, [1.0]],
	"offset": [1, {"pole": 4, "speed": 64}, [1.0]],
	"wall": [1, {"pole": 0, "speed": 64}, [0.6, 1.0]],
	"wall100": [1, {"pole": 0, "speed": 100}, [1.0]],
}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var only: PackedStringArray = args[1].split(",") if args.size() > 1 else PackedStringArray(CASES.keys())
	for name in only:
		var lab := Lab.new()
		lab.shot_mode = true
		root.add_child(lab)
		for i in D.CARS.size():
			if D.CARS[i][1] == "nissan_350z_2003":
				lab.car = i
		var spec: Array = CASES[name]
		lab.padded = false
		lab._select(spec[0])
		for k in spec[1]:
			lab.set(k, spec[1][k])
		lab._setup()
		lab.state = Lab.State.LIVE
		lab.panel.hide()
		lab._layout()
		var gas := 1.0 if spec[0] in [9] else 0.0
		for i in 1500:
			if lab.d.done:
				break
			lab.d.step(gas)
			lab.history.append(lab.d.sample())
		lab.telemetry.hide()
		var a := -1
		var b := 0
		var last := 0.0
		for i in lab.history.size():
			var s: Dictionary = lab.history[i]
			var q: float = s.d.length() + float(s.floor_d)
			if q > 0.001 and a < 0:
				a = i
			if q > last + 0.001:
				last = q
				b = i
		var e: Dictionary = lab.history[b]
		print(name, " samples=", lab.history.size(), " damage ", a, "..", b, " d=", e.d, " floor=", e.floor_d, " panes=", e.panes, " tyres=", e.pressure_loss, " loose=", lab.history[-1].get("fe_loose", {}).keys(), " covers=", lab.history[-1].get("fe_panels", {}))
		var went: PackedStringArray = []
		for part in e.get("parts", {}):
			if part.begins_with("fe "):
				went.append(part.substr(3))
		print("   failed: ", ", ".join(went))
		for f in spec[2]:
			var s: Dictionary = lab.history[clampi(roundi(lerpf(a, b, f)) + (12 if f == 1.0 else 0), 0, lab.history.size() - 1)]
			lab._draw_frame(s)
			var at: Vector3 = s.p + Vector3(0, 0.55, 0)
			lab.yard.cam.fov = 36.0
			lab.yard.cam.look_at_from_position(at + (Vector3(-0.2, 1.7, 4.4) if spec[0] == 1 else (Vector3(2.9, -0.2, 3.5) if spec[0] == 3 else Vector3(3.3, 0.9, 4.2))), at + (Vector3(0.75, 0, 0) if spec[0] == 1 else (Vector3(0, -0.25, 0) if spec[0] == 3 else Vector3.ZERO)), Vector3.UP)
			await RenderingServer.frame_post_draw
			lab.view.get_texture().get_image().save_jpg(args[0].path_join("%s_%02d.jpg" % [name, roundi(f * 10)]), 0.92)
		# afterwards: where the loose parts came to rest
		if spec[2].size() > 0 and lab.history.size() > b + 40:
			var s: Dictionary = lab.history[-1]
			lab._draw_frame(s)
			var at: Vector3 = s.p + Vector3(0.8, 0.55, 0)
			lab.yard.cam.look_at_from_position(at + (Vector3(-0.6, 2.4, 3.0) if spec[0] == 1 else (Vector3(3.6, -0.25, 2.2) if spec[0] == 3 else Vector3(3.6, 1.5, -3.4))), at + (Vector3(0.6, 0, 0) if spec[0] == 1 else (Vector3(0, -0.25, 0) if spec[0] == 3 else Vector3.ZERO)), Vector3.UP)
			await RenderingServer.frame_post_draw
			lab.view.get_texture().get_image().save_jpg(args[0].path_join("%s_end.jpg" % name), 0.92)
		lab.queue_free()
		await process_frame
	quit()
