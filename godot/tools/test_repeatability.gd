extends SceneTree
const D=preload("res://lab/dynamics.gd")
var errors:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		push_error(msg)
		errors+=1

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	for cfg in [[56,0],[64,4],[72,2],[72,3],[110,0],[300,0],[1000,1],[0,0]]:
		var reference:D
		for playback in [false,true]:
			var d:=D.new(3 if cfg[0]==0 else 1,0,float(cfg[0]))
			if d.mode==1:d.configure_post(cfg[1])
			while not d.done:d.step(0,0,false,playback)
			if reference:
				check(d.contact_steps==reference.contact_steps,"trace mismatch "+str(cfg))
				check(d.crush==reference.crush and d.max_force==reference.max_force and d.cage.data==reference.cage.data,"structure mismatch "+str(cfg))
				check(d.panes==reference.panes and d.pressure_loss==reference.pressure_loss,"damage mismatch "+str(cfg))
				continue
			reference=d
			if d.mode==3:continue
			var initial:=0.5*d.mass*d.contact_speed**2
			var residual:=initial-d.absorbed-d.pad_j-d.unmodelled_j-0.5*d.mass*d._rebound**2
			check(d.contact_ticks>0 and d.contact_steps.size()==d.contact_ticks*D.TRACE_COLS,"trace length")
			check(absf(residual)<0.25,"balance "+str(cfg))
			check(absf(d.contact_impulse-d.mass*(d.contact_speed+d._rebound))<0.1,"longitudinal impulse")
			var peak:=0.0
			for i in d.contact_ticks:
				var start:=i*D.TRACE_COLS
				check(absf(d.contact_steps[start]-(i+1.0)/360.0)<1e-7,"timestamp")
				peak=maxf(peak,d.contact_steps[start+1])
			check(absf(peak-d.max_force)<0.1,"peak not in trace")
			if not args.is_empty():
				var f:=FileAccess.open(args[0].path_join("Gentra-%d-%d.csv"%cfg),FileAccess.WRITE)
				d.write_trace(f)
				f.close()
			print("CASE %s mm=%.2f kN=%.2f ms=%.2f unresolved_J=%.2f residual_J=%.6f"%[cfg,d.crush.x*1000,peak*0.001,d.contact_ticks/0.36,d.unmodelled_j,residual])
	print("REPEAT errors=",errors)
	quit(1 if errors else 0)
