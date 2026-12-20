extends SceneTree
const D=preload("res://lab/dynamics.gd")
const Mixer=preload("res://lab/acoustics.gd")
var errors:=0
func check(ok:bool,label:String)->void:
	if not ok:
		push_error(label)
		errors+=1

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var offset:=Vector4.ZERO
	for cfg in [[1,25,0],[1,72,2],[1,72,3],[1,110,0],[3,0,0],[1,64,4]]:
		var rig:=D.new(cfg[0],0,float(cfg[1]))
		if cfg[0]==1:rig.configure_post(cfg[2])
		var first:=rig.sample()
		var mix:=Mixer.new()
		var cues:=Mixer.new()
		var events:=[]
		var pcm:=PackedByteArray()
		var history:=[]
		while not rig.done:
			rig.step()
			var state:=rig.sample()
			history.append(state)
			for event in cues.impact(state):
				events.append(event[0])
				check(state.hits>0,"premature impact")
			pcm.append_array(mix.pcm(state,400,24000))
		if cfg[0]==1: check(events.has("collision"),"recorded collision")
		if cfg[0]==3: check(events.has("lock"),"press contact")
		var final:=rig.sample()
		check(first.panes==Vector3.ZERO and first.pressure_loss==Vector4.ZERO,"history modified")
		check(events.count("air")<=1 and events.count("glass")<=1 and events.count("crack")<=1,"repeated cue")
		if cfg[1]==25:check(not events.has("crack") and not events.has("glass") and not events.has("air"),"minor contact")
		if cfg[1]==25:
			check(final.hub_bind==Vector2.ZERO and final.detach.is_empty(),"minor hit must retain wheels")
		if cfg[1]==110:
			var jammed:=false
			var frozen:=Vector2.ZERO
			for frame in history:
				if frame.hub_bind==Vector2.ONE:
					if jammed: check(frame.front_angle==frozen,"crushed front wheel rotating")
					frozen=frame.front_angle
					jammed=true
			check(jammed and final.skid_work>0 and final.speed<0.1,"locked wheel drag")
		if cfg[2] in [2,3]:
			check(final.detach.get("side",-1)==cfg[2]-2,"failed suspension on wrong side")
		if cfg[2]==2:
			offset=final.pressure_loss
			check(offset.x>offset.y,"left wheel")
		if cfg[2]==3:check(final.pressure_loss.y==offset.x and final.pressure_loss.x==offset.y,"right wheel")
		if cfg[1]==110 or cfg[0]==3:
			check(events.has("air") and events.count("glass")==1 and events.count("crack")==1,"missing events")
			mix.stop()
			var replay:=PackedByteArray()
			for state in history:replay.append_array(mix.pcm(state,400,24000))
			check(pcm==replay,"audio replay changed")
		if not args.is_empty():
			var clip:=AudioStreamWAV.new()
			clip.format=AudioStreamWAV.FORMAT_16_BITS
			clip.mix_rate=24000
			clip.data=pcm
			check(clip.save_to_wav(args[0].path_join("test-%d-%d-%d.wav"%cfg))==OK,"write audio")
		print(cfg," tyres=",final.pressure_loss," glass=",final.panes," ",events)
	print("PARTS errors=",errors)
	quit(1 if errors else 0)
