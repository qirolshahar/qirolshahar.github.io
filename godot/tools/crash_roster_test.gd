extends SceneTree
## godot --headless --path godot --script res://tools/crash_roster_test.gd
const D := preload("res://lab/dynamics.gd")
const Lab := preload("res://lab/lab.gd")

func _initialize() -> void:
	var mixed := D.new(7,0,90.0,300.0,1,5)
	mixed.mass += 100.0
	mixed.configure_rail(PackedInt32Array([-1,4,29,22,2]))
	var expected_models := [0,4,29,22,2]
	var total := D.TRAIN_M
	for i in expected_models.size():
		if mixed.rail_car(i)!=expected_models[i] or mixed.rail_length(i)!=D.CARS[expected_models[i]][4]:
			_failed("mixed roster model or length")
			return
		total+=float(D.CARS[expected_models[i]][2])+100.0
	var same := D.new(7,0,90.0,300.0,1,5)
	same.configure_rail(PackedInt32Array([-1,999]))
	if same.rail_car(1)!=0 or same.rail_car(2)!=0:
		_failed("missing and invalid roster slots must fall back to leader")
		return
	for i in 600:
		mixed.step(0.0,0.0,false,false)
		same.step(0.0,0.0,false,false)
		if mixed.done and same.done:break
	if mixed.broken!=5 or same.broken!=5 or mixed.capture_depth.size()!=5:
		_failed("both consists should be struck completely")
		return
	if absf(mixed.mover_v-(90.0/3.6)*D.TRAIN_M/total)>0.001 or mixed.mover_v>=same.mover_v:
		_failed("mixed consist must use actual selected parked masses")
		return
	for i in mixed.capture_depth.size():
		if not is_finite(mixed.capture_depth[i]) or mixed.capture_depth[i]>0.44*mixed.rail_length(i)+0.0001:
			_failed("finite crush stroke within the selected car envelope")
			return
	var lab := Lab.new()
	lab.d=D.new(1,0,70.0)
	lab.comparison_d=D.new(1,4,70.0)
	var start := lab._snapshot()
	for i in 600:
		lab.d.step(0.0,0.0,false,false)
		lab.comparison_d.step(0.0,0.0,false,false)
		if lab.d.done and lab.comparison_d.done:break
	var frame := lab._snapshot()
	lab.free()
	if start.hits!=0 or start.comparison.hits!=0 or frame.hits==0 or frame.comparison.hits==0:
		_failed("comparison must hold two independent simulation snapshots")
		return
	if frame.car!=0 or frame.comparison.car!=4 or is_equal_approx(frame.d.x,frame.comparison.d.x):
		_failed("comparison must keep separate model identity and crush result")
		return
	print("CRASH_ROSTER ok: mixed=",mixed.broken," mover=",mixed.mover_v," vs homogeneous=",same.mover_v,
		" comparison=",frame.d.x," / ",frame.comparison.d.x)
	quit(0)

func _failed(note: String) -> void:
	push_error("CRASH_ROSTER FAILED: "+note)
	quit(1)
