extends SceneTree
const Solver:=preload("res://lab/live_solver.gd")
func _initialize():go.call_deferred()
func go()->void:
	var lab:Variant=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	lab.selected=1
	lab.car=0
	lab.compare_enabled=true
	lab.compare_car=4
	lab.payload=250
	lab._setup()
	await lab._run()
	var loads:=[]
	for call in lab.place.calls:
		if call[0]==Solver.CAR:loads.append(call[1][11])
	var ok:bool=lab.place.pair and lab.place.cars.size()==2 and loads==[250.0,250.0]
	print("COMPARE_PAYLOAD ","PASS " if ok else "FAIL ",loads," masses ",lab.place.cars[0].net[4]," / ",lab.place.cars[1].net[4])
	var wheels_a:=0.0
	var wheels_b:=0.0
	for frame in 90:
		lab.session.gas=0.0
		lab.session.hand=1.0
		lab.session.advance(1.0/30.0)
		if frame<60:continue
		var a:PackedFloat32Array=lab.session.main(0)
		var b:PackedFloat32Array=lab.session.main(1)
		for wheel in 4:
			wheels_a+=a[53+18*wheel]/30.0
			wheels_b+=b[53+18*wheel]/30.0
	var load_ok:=wheels_a>8000.0 and wheels_b>wheels_a*1.45
	print("COMPARE_WEIGHT ","PASS " if load_ok else "FAIL "," observed mean wheel loads (N) ",wheels_a," / ",wheels_b)
	lab.session.worst={v=60.0/3.6,front=0.3,rear=0.0,side=0.0,top=0.0,g=20.0}
	lab.session.worst_b=lab.session.worst.duplicate()
	var line:String=lab.session.verdict()
	var report_ok:bool="1515 kg" in line and "2790 kg" in line
	print("COMPARE_REPORT ","PASS " if report_ok else "FAIL ",line)
	quit(0 if ok and report_ok and load_ok else 1)
