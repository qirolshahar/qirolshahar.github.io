extends SceneTree
const Gate := preload("res://scripts/crash_gate.gd")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, name: String) -> int:
	if ok:
		print("GATECASE ok ", name)
		return 0
	push_error("GATECASE failed " + name)
	return 1

func run() -> void:
	var gate := Gate.new()
	root.add_child(gate)
	var misses := 0
	misses += check(Gate.crossed(Vector3(0,0.7,0.11),Vector3(0,0.7,-0.10)),"walking")
	misses += check(Gate.crossed(Vector3(2,0.62,3.1),Vector3(2,0.62,-2.15)),"swept fast car")
	misses += check(not Gate.crossed(Vector3(0,0,3),Vector3(0,0,0.04)),"nearby does not open")
	misses += check(not Gate.crossed(Vector3(8,0,1),Vector3(8,0,-1)),"outside gate width")
	misses += check(not Gate.crossed(Vector3(0,5,1),Vector3(0,5,-1)),"overhead does not open")
	misses += check(not Gate.crossed(Vector3(0,0,-1),Vector3(0,0,1)),"return direction ignored")
	gate.track(Vector3(0,0.0,4.0))
	misses += check(gate.track(Vector3(0,0.0,-1.0)),"gate opens once")
	gate.reset_tracking()
	gate.track(Vector3(0,0.0,-1.0))
	misses += check(not gate.track(Vector3(0,0.0,-2.0)),"exit resumes without opening again")
	gate.track(Vector3(0,0.0,4.0))
	misses += check(gate.track(Vector3(0,0.0,-0.4)),"re-enter after retreat")
	gate.reset_tracking()
	gate.track(Vector3(0,0.0,450.0))
	misses += check(not gate.track(Vector3(0,0.0,-80.0)),"warp is not a gate crossing")
	gate.queue_free()
	await process_frame
	print("GATECASES errors=",misses)
	quit(0 if misses==0 else 1)
