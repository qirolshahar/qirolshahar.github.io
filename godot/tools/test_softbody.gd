extends SceneTree
## Dense front soft body and the physical part failures (v101).
## Usage: godot --headless --path godot --script res://tools/test_softbody.gd
const D=preload("res://lab/dynamics.gd")
var errors:=0

func check(ok:bool,msg:String)->void:
	if not ok:
		errors+=1
		print("FAIL ",msg)

func run(speed:int,post:=0)->D:
	var d:=D.new(1,0,speed,0.0,1,5)
	d.configure_post(post)
	while not d.done:d.step()
	return d

func _initialize()->void:
	var slow:=run(8)
	check(slow.part_events.is_empty(),"8 km/h breaks nothing: %s"%[slow.part_events.keys()])
	var tap:=run(12)
	check(not tap.part_events.has("airbag"),"12 km/h is an airbag no-fire")
	check(not tap.part_events.has("radiator"),"12 km/h keeps the radiator")
	var low:=run(30)
	check(not low.part_events.has("radiator"),"30 km/h does not reach the radiator")
	check(low.part_events.has("lamp_L") and low.part_events.has("lamp_R"),"30 km/h breaks both headlamps")
	var ncap:=run(56)
	check(absf(ncap.crush.x-0.585)<0.01,"56 km/h stroke stays at 585 mm: %.3f"%ncap.crush.x)
	for key in ["airbag","radiator","condenser","lamp_L","lamp_R","cover","cover_off"]:
		check(ncap.part_events.has(key),"56 km/h: %s fails"%key)
	check(not ncap.part_events.has("tyre_L") and not ncap.part_events.has("tyre_R"),"56 km/h full width: tyres stay on")
	var bag:float=ncap.part_events.airbag.time-ncap.contact_time
	check(bag>0.015 and bag<0.06,"airbag decision in time: %.3f s"%bag)
	check(ncap.part_events.condenser.time<=ncap.part_events.radiator.time,"condenser goes before the radiator")
	check(ncap.front_body.frozen,"soft body freezes after the crash")
	check(ncap.soft_ms<2000.0,"soft body cost: %.0f ms"%ncap.soft_ms)
	var offset:=run(64,4)
	check(absf(offset.crush.x-0.926)<0.01,"offset stroke stays: %.3f"%offset.crush.x)
	check(offset.part_events.has("tyre_L"),"offset: struck-side tyre unseats")
	check(not offset.part_events.has("lamp_R"),"offset: far-side lamp survives")
	var data:PackedFloat32Array=ncap.sample().soft
	var finite:=true
	for x in data:
		if is_nan(x) or absf(x)>3.0:finite=false
	check(finite,"soft field finite and bounded")
	print("SOFTBODY errors=%d"%errors)
	quit(1 if errors>0 else 0)
