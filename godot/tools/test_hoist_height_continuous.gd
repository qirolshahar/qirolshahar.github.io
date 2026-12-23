extends SceneTree
var failed:=0
func check(ok:bool,name_:String)->void:
	if not ok:failed+=1
	print("HOISTHEIGHT ", "PASS " if ok else "FAIL ",name_)
func _initialize():go.call_deferred()
func go():
	var lab:Variant=load("res://lab/live_lab.gd").new()
	lab.shot_mode=true
	root.add_child(lab)
	await process_frame
	lab.selected=4
	lab.car=4
	lab.fall=2
	lab.height_m=5
	lab._setup()
	await lab._run()
	var s=lab.session
	for i in 70:
		s.gas=0.0
		lab._draw_frame(s.advance(1.0/30.0))
	check(absf(lab.place.hoist_height_now()-5.0)<0.001,"initial height 5m")
	for target in [56,5,56]:
		var old:float=lab.place.hoist_height_now()
		lab.adjust_hoist_height(target)
		s=lab.session
		var now:float=lab.place.hoist_height_now()
		check(absf(now-old)<0.002,"lever begins at previously displayed height "+str(old)+" → "+str(target))
		var duration:float=lab.place.hoist_duration
		var previous:=now
		var continuous:=true
		var cables_ok:=true
		var had_wire:=false
		var got_steps:=0
		var limit:=ceili(duration*30.0)+5
		for i in limit:
			s.gas=0.0
			var f:Dictionary=s.advance(1.0/30.0)
			lab._draw_frame(f)
			var height:float=lab.place.hoist_height_now()
			if absf(height-previous)>0.7 or (target>old and height<previous-0.001) or (target<old and height>previous+0.001):continuous=false
			previous=height
			got_steps+=1
			var h=lab.place.hoist
			for k in 4:
				var span:float=h.spans[k]
				var cable:float=h.cable_spans[k]
				var chain:float=h.link_spans[k]
				if absf(span-cable-chain)>0.002:cables_ok=false
				if chain/float(h.links[k].multimesh.visible_instance_count)>0.096:cables_ok=false
				if h.hooks[k].position.distance_to(h.lower[k]+lab.place.cars[0].position)>0.003:cables_ok=false
				if cable>0.01:
					had_wire=true
					if not h.cables[k].visible or h.cables[k].transform.basis.y.length()<cable-0.01:cables_ok=false
			if i%60==0:print("HOISTHEIGHT target=",target," i=",i," visible=",height," cable=",h.cable_spans)
		check(continuous and absf(previous-float(target))<0.002,"monotonic continuous movement to "+str(target))
		check(cables_ok and had_wire,"four continuous cable/chain slings throughout "+str(target))
		check(lab.place.held and s.time==0.0,"native held at target, no gravity before requested")
	check(lab.place.hoist_support_height==56.0,"gantry retained above lowering path")
	lab.release_hoist()
	var first:Dictionary=s.advance(1.0/30.0)
	lab._draw_frame(first)
	check(not lab.place.held and not lab.place.hoist.attached and lab.place.cars[0].position.length()<0.002 and s.time>0.0,"release begins only at exact native target")
	var o:PackedFloat32Array=s.main()
	check(o[37]>55.0 and o[37]<59.0,"native freefall truly begins at 56m roof-first")
	print("HOISTHEIGHT RESULT failures=",failed)
	quit(0 if failed==0 else 1)
