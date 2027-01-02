extends Control
## Native standalone mini-game. Parent can listen to exit_requested and destroy this scene.
signal exit_requested(result: Dictionary)
signal run_finished(result: Dictionary)
const Actor=preload("res://bebip/actor.gd")
const Sound=preload("res://bebip/audio.gd")
const HALLS=["0","hall-warm","hall-cold","hall-service","hall-apartment"]
const HALL_SEQUENCE=[0,1,3,4,1,0,2,3,4,2,0,1,3,4,0,2,3,1,4,0,1]
const PALETTES=[Vector3(.96,1.02,1.02),Vector3(1.12,.95,.79),Vector3(.82,.99,1.14),Vector3(1.08,1.01,.85),Vector3(1.09,.93,.83)]
var roster: Dictionary
var images={}
var sound
var viewport:SubViewport
var camera:Camera3D
var actor_root:Node3D
var actors: Array[Node3D]=[]
var actor_ids: Array[int]=[]
var shadow_points=[]
var state="menu"
var paused=false
var floor_number=20
var saved=0
var missed=0
var blocked=0
var close_calls=0
var best=0
var best_floor=20
var elapsed=0.
var clock=0.
var openness=0.
var from_open=0.
var travel_start=0.
var actor_time=0.
var entry_time=0.
var progress=0.
var danger=0.
var shake_power=0.
var hall_light=1.
var msg=""
var speech=""
var speech_end=0.
var key_position=Vector2.ZERO
var key_visible=false
var power_until=0.
var plan=[]
var event:Dictionary={}
var button_hit:Dictionary={}
var hand_tap=0.
var frame_time=0.
var menu_title="BEBIP"
var menu_text="Eshik har qavatda o‘zi ochiladi. Odamlarni qutqar. Hamma ham odam emas. Xavf yaqinlashsa, eshikni yop."
var menu_button="BOSHLASH"
var quit_emitted=false
var _last_active_state=""
var _rng=RandomNumberGenerator.new()
@export var auto_start=false
@export var allow_exit=true
@export_range(360,1080,40) var render_height=760
func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	roster=JSON.parse_string(FileAccess.get_file_as_string("res://bebip/cast/roster.json"))
	for name in HALLS+["2","3","pc-cabin"]:
		images[name]=load("res://bebip/assets/"+name+".webp")
	var cfg=ConfigFile.new()
	if cfg.load("user://bebip_record.cfg")==OK:
		best=int(cfg.get_value("record","best",0));best_floor=int(cfg.get_value("record","floor",20))
	sound=Sound.new();add_child(sound)
	viewport=SubViewport.new()
	viewport.transparent_bg=true;viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d=Viewport.MSAA_2X
	add_child(viewport)
	actor_root=Node3D.new();viewport.add_child(actor_root)
	camera=Camera3D.new();camera.position=Vector3(0,1.47,0);camera.rotation.x=-.0517;camera.fov=60.93;camera.near=.06;camera.far=30;camera.current=true
	viewport.add_child(camera)
	resized.connect(_resize);_resize()
	if auto_start:start_run()
func cabin_rect()->Rect2:
	var h=size.y;var w=minf(size.x,h*.74)
	return Rect2((size.x-w)*.5,0,w,h)
func _resize():
	if not is_instance_valid(viewport):return
	var r=cabin_rect()
	viewport.size=Vector2i(maxi(64,int(render_height*r.size.x/maxf(1.,r.size.y))),render_height)
	queue_redraw()
func result()->Dictionary:
	return {"floor":floor_number,"saved":saved,"missed":missed,"blocked":blocked,"close_calls":close_calls,"best":best,"won":state=="won"}
func request_exit():
	if quit_emitted:return
	quit_emitted=true;sound.stop_group();hide();set_process(false);set_process_input(false)
	exit_requested.emit(result())
func _exit_tree():
	if is_instance_valid(sound):sound.stop_group()
	Actor.cache.clear()
func _set_state(s:String,text:String=""):
	state=s;elapsed=0.;msg=text;speech=""
func whisper(text:String,seconds:float=.9):
	speech=text;speech_end=clock+seconds
func talk(person:Dictionary,slot:int,vol:float,dist:float,lane:String="voice"):
	var line=sound.talk(person,slot,vol,dist,lane)
	if not line.is_empty():whisper(str(line.text),float(line.duration))
func _smooth(a:float,b:float,x:float)->float:
	var q=clampf((x-a)/(b-a),0.,1.);return q*q*(3.-2.*q)
func _plan()->Array:
	var pool=["bad","bad","bad","bad","bad","bad","pass","pass","pass","pursuit","pursuit","pursuit","pursuit","pair","decoy","ambush","ambush"]
	pool.shuffle()
	var order=["pass","bad","pursuit"]+pool
	var deck=roster.people.duplicate();deck.shuffle()
	var out=[];var next=20
	for i in range(20):
		var kind=order[i];var e={"kind":kind,"person":deck[i],"pursuer":{},"secondary":{},"shock":""}
		if kind in ["pursuit","ambush"]:e.pursuer=deck[next];next+=1
		if kind in ["pair","decoy"]:
			e.secondary=deck[next];next+=1
			if kind=="decoy":e.pursuer=e.secondary
		if kind=="ambush":e.shock="window" if i%2 else "rush"
		out.append(e)
	for limits in [[1,5],[8,12],[15,19]]:
		var candidates=[]
		for i in range(limits[0],limits[1]+1):
			if out[i].kind in ["bad","pursuit","decoy"]:candidates.append(i)
		if not candidates.is_empty():
			var idx=candidates.pick_random();out[idx].shock="window" if idx%2 else "rush"
	# V10 incidents use real, varying timings inside the same 20-floor game.
	var pass_floors=[]
	var bad_floors=[]
	for i in range(3,out.size()):
		if out[i].kind=="pass":pass_floors.append(i)
		if out[i].kind=="bad":bad_floors.append(i)
	pass_floors.shuffle();bad_floors.shuffle()
	for i in range(mini(3,pass_floors.size())):out[pass_floors[i]].special=["fumble","hesitate","exhausted"][i]
	if not bad_floors.is_empty():out[bad_floors[0]].special="mimic"
	if bad_floors.size()>1:out[bad_floors[1]].special="blackout"
	return out
func start_run():
	quit_emitted=false
	_clear_actors();sound.stop_group();sound.set_paused(false);sound.set_level("steps",1.);sound.set_level("people",1.)
	paused=false;key_visible=false;power_until=0.;floor_number=20;saved=0;missed=0;blocked=0;close_calls=0;clock=0.;openness=0.;progress=.47;danger=0.;plan=_plan();event={}
	_set_state("init");sound.ambience();sound.clip("elevator",4.03,2.66,1.5,1.65)
func pause_toggle():
	if state in ["menu","won","lost"]:return
	paused=not paused;sound.set_paused(paused)
	queue_redraw()
func ready_floor():
	progress=0.;openness=0.;danger=0.;key_visible=false;power_until=0.;_clear_actors();sound.ding();_set_state("ready","Eshik avtomatik ochiladi" if floor_number==20 else "")
func _clear_actors():
	for a in actors:
		a.hide();a.queue_free()
	actors.clear();actor_ids.clear();shadow_points.clear()
func _get_actor(p:Dictionary)->Node3D:
	var id=int(p.id)
	if actor_ids.has(id):return actors[actor_ids.find(id)]
	var a=Actor.new();actor_root.add_child(a);a.setup(p,roster);actors.append(a);actor_ids.append(id)
	return a
func encounter():
	var n=20-floor_number;event=plan[n].duplicate(true)
	var k=event.kind;var p=event.person;var chase=k=="pursuit"
	event.side=-1. if _rng.randf()<.5 else 1.
	event.window_side=-1. if _rng.randf()<.5 else 1.
	event.special=event.get("special","")
	event.behavior="stumble" if p.elder else ["run","run","stumble","lookback","desperate","injured"].pick_random()
	if event.special=="hesitate":event.behavior="lookback"
	if event.special=="exhausted":event.behavior="injured"
	event.running=_rng.randf_range(.94,1.) if chase else (.38 if event.special=="mimic" else (_rng.randf_range(.76,.86) if event.behavior in ["stumble","injured"] else _rng.randf_range(.92,1.)))
	event.pace=float(p.tempo)*(1.02+event.running*.85)+n*.009
	event.duration=(3.35 if floor_number==20 else (_rng.randf_range(2.64,3.25) if chase else _rng.randf_range(2.70,3.60)))-.016*n
	event.duration+=float({"fumble":1.08,"hesitate":.60,"mimic":.37}.get(event.special,0.))
	event.warn=minf(event.duration-1.05,event.duration*_rng.randf_range(.39,.61))
	event.approach=_rng.randf_range(10.4,12.1) if chase else _rng.randf_range(7.5,9.3) if p.elder else _rng.randf_range(7.4,9.2) if k=="bad" else _rng.randf_range(9.1,11.25)
	event.stride=maxf(1.15,float(p.ht)*float(p.gait)*(.89 if p.elder else 1.)*(1.05+1.02*event.running))
	event.look_at=_rng.randf_range(.16,.32);event.look_again=_rng.randf_range(.55,.72)
	event.drop_cue=false;event.recovered=false;event.power_cue=false
	key_visible=false;power_until=0.
	event.pair_delay=_rng.randf_range(1.38,1.72) if k=="decoy" else _rng.randf_range(.92,1.38)
	event.chase_limit=_rng.randf_range(1.12,1.48)
	event.ambush_limit=_rng.randf_range(1.55,1.90)
	event.phase=_rng.randf_range(.01,.49);event.path=_rng.randf_range(.28,.77);event.call_at=_rng.randf_range(.08,.4)
	event.stumble_at=_rng.randf_range(.25,.55);event.voice=int(p.id+floor_number)%8
	event.pair_saved=false;event.pair_called=false;event.revealed=false;event.called=false;event.alert=false;event.shout=false;event.cry=false;event.cue=false
	event.step=-1;event.ch_step=-1;event.pair_step=-1
	_get_actor(p)
	if not event.pursuer.is_empty():_get_actor(event.pursuer)
	if not event.secondary.is_empty():_get_actor(event.secondary)
	sound.stop_group("cabinVoice");sound.set_level("voice",.55);sound.set_level("people",.55);sound.set_level("steps",1.);sound.door(true)
	_set_state("watch","Ichkariga kirishini kut" if floor_number==20 else "");entry_time=0.;_update_people(0.)
func _show_actor(p:Dictionary,x:float,dist:float,phase:float,mode:int,ill:float,brightness:float,yaw:float=0.,focus:float=0.,focus_side:float=0.,fear:float=.83,blend_mode:int=-1,blend_weight:float=0.):
	var a=_get_actor(p);a.show()
	var depth=maxf(.19,dist)
	a.position=Vector3(x,0.,-depth)
	a.rotation.y=-yaw
	a.scale=Vector3(float(p.width),float(p.ht),float(p.ht))
	if focus>0:
		a.position.x=lerpf(x,focus_side*depth,focus)
		a.position.y=lerpf(0.,camera.position.y-1.70*float(p.ht),focus)
	var h=HALL_SEQUENCE[(20-floor_number)%HALL_SEQUENCE.size()]
	a.animate(phase,mode,ill,PALETTES[h],brightness*hall_light,focus<.01 and depth>1.5,fear,sound.mouth(int(p.id)),blend_mode,blend_weight,clock)
	if focus<.01:shadow_points.append(Vector2(x,depth))
func _update_people(age:float,entry:float=0.,attacking:float=0.,closing:bool=false):
	if event.is_empty():return
	for a in actors:a.hide()
	shadow_points.clear()
	var o=event;var k=o.kind;var p=o.person
	var secs=maxf(0.,age-.12);var q=clampf(secs/o.duration,0.,1.)
	var stagger=_smooth(o.stumble_at-.12,o.stumble_at,q)-_smooth(o.stumble_at+.06,o.stumble_at+.23,q) if o.behavior in ["stumble","injured"] else 0.
	var fumble=o.special=="fumble";var hesitate=o.special=="hesitate";var mimic=o.special=="mimic"
	var stop=_smooth(.33,.45,q)*(1.-_smooth(.60,.75,q)) if fumble or hesitate else 0.
	var duck=_smooth(.42,.53,q)*(1.-_smooth(.62,.72,q)) if fumble else 0.
	var approach=clampf(q+(-.115 if k=="bad" else -.045 if o.behavior=="lookback" else -.10*stagger if stagger>.01 else .10 if k=="pursuit" else .045)*sin(PI*q),0.,1.)
	if fumble or hesitate:approach=_pause_curve(q)
	if mimic:approach=.53*q+.47*q*q*q
	var ill=_smooth(o.warn,o.warn+.29,secs) if k=="bad" else 0.
	var dist=1.16+o.approach*(1.-approach);var phase=o.phase+approach*o.approach/o.stride-stagger*.09
	var walking=0 if mimic and ill<.4 else 1
	var side=float(o.side)
	var slip=_smooth(0.,.76,entry)
	var scan=exp(-pow((approach-o.look_at)/.095,2))*(1.30 if k=="pursuit" else 1.21 if o.behavior=="lookback" else .89)+exp(-pow((approach-o.look_again)/.075,2))*(1.08 if k=="pursuit" else .28)
	var look=side*clampf(scan+1.25*stop if hesitate else scan,0.,1.)*(1.-ill)
	var alt=5 if look>=0. else 6;var blend=absf(look)
	if stagger>blend:alt=3;blend=stagger
	if duck>blend:alt=7;blend=duck
	var fear=.07 if mimic else .99 if k=="pursuit" or o.special=="exhausted" else .82+float(int(p.id)%6)*.03
	var x=(o.path+(.36 if k in ["pair","decoy"] else 0.))*side*(1.-_smooth(.01,.97,approach))+.15*sin(secs*3.8+o.phase)*(1.-approach)+side*.25*stagger
	if not closing and attacking<=0:
		if o.special=="blackout" and not o.power_cue and secs>.72:
			o.power_cue=true;power_until=clock+1.17;sound.incident(2)
		if fumble and not o.drop_cue and q>.40:
			o.drop_cue=true;key_visible=true;sound.incident(0,dist);talk(p,3,1.25,dist)
		if fumble and q>.73 and not o.recovered:
			o.recovered=true;key_visible=false;whisper("Mayli, qochish kerak!",.9)
		key_position=Vector2(.5+side*.05,.456+1.25/(dist+.32))
		if not o.called and secs>=o.call_at:
			o.called=true
			var line=2 if k=="pursuit" else 6 if o.special=="exhausted" else 5 if k=="pair" else 0 if mimic else int(p.id)%2
			talk(p,line,1.52 if k=="pursuit" else 1.15,dist)
		if k=="bad" and secs>=o.warn and not o.alert:
			o.alert=true;sound.stop_group("people");sound.stop_group("voice");speech="";sound.infected(o.voice,2.65,dist)
		if k=="pursuit" and approach>.30 and not o.shout:
			o.shout=true;sound.infected((o.voice+2)%8,2.4,dist+2.)
		if k!="bad" and approach>.63 and not o.cry and not sound.talking(int(p.id)) and not key_visible:
			o.cry=true;talk(p,7 if k=="pursuit" else 1-int(p.id)%2,1.4,dist)
		sound.set_level("people",.39+.63*approach);sound.set_level("voice",.39+.63*approach)
		var step=int(floor(2.*(phase-.181)))
		if step>o.step and approach<1. and stop<.82:o.step=step;sound.step(step,dist,int(p.id),o.running)
	if attacking>0:
		var threat=p if k=="bad" else o.pursuer
		_show_actor(threat,0.,lerpf(1.1,.40,_smooth(0.,.32,attacking)),phase+attacking,2,1.,1.,0.,_smooth(0.,.32,attacking))
		danger=.35+.57*_smooth(0.,.34,attacking);shake_power=1.*exp(-attacking*7.)
		return
	if k=="pursuit":
		var d=dist+2.35-.55*approach-minf(1.8,entry*1.62)
		var ph=o.phase+.36+(o.approach+.92)*approach/(float(o.pursuer.ht)*float(o.pursuer.gait)*1.95)+entry*1.83
		var st=int(floor(2.*(ph-.181)))
		if st>o.ch_step and not closing:o.ch_step=st;sound.step(st,d,int(o.pursuer.id),.93)
		_show_actor(o.pursuer,-side*(.74-.40*approach)*(1.-_smooth(.25,1.37,entry)),d,ph,2,1.,.58+.35*approach)
	if entry<.92:
		_show_actor(p,x+side*1.19*slip,dist-minf(.64,entry*1.18),phase+entry*1.36,4 if entry>.1 else walking,ill,.73+.23*approach+.10*cos(dist*2.2-.4),side*1.03*slip,0.,0.,fear,alt,blend*(1.-slip))
	if k in ["pair","decoy"]:
		var elapsed2=minf(secs,o.duration)+entry
		var prog=clampf(elapsed2/(o.duration+o.pair_delay),0.,1.)
		var trail=1.16+(o.approach+1.8)*(1.-prog)
		var exit2=0. if k=="decoy" else maxf(0.,entry-o.pair_delay)
		var reveal=_smooth(.10,.52,entry) if k=="decoy" else 0.
		var phase2=o.phase+.37+prog*(o.approach+1.8)/(float(o.secondary.ht)*float(o.secondary.gait)*(1.62 if o.secondary.elder else 2.06))
		if not closing:
			if not o.pair_called and prog>.22:o.pair_called=true;talk(o.secondary,int(o.secondary.id)%2,1.25,trail)
			var step2=int(floor(2.*(phase2-.181)))
			if step2>o.pair_step and exit2<.5:o.pair_step=step2;sound.step(step2,trail,int(o.secondary.id),.86)
		if exit2<.85:
			_show_actor(o.secondary,-side*(.67*(1.-_smooth(.48,.98,prog))+1.24*_smooth(0.,.78,exit2)),trail-minf(.71,exit2*1.21),phase2,1,reveal,.59+.37*prog)
	if k=="ambush" and entry>.34:
		var rush=_smooth(.34,o.ambush_limit,entry)
		_show_actor(o.pursuer,o.window_side*lerpf(1.95,.12,rush),3.95-2.8*rush,o.phase+entry*2.1,2,1.,.54+.39*rush)
func press_close():
	if paused or state not in ["watch","aboard"]:return
	var o=event;var k=o.kind;var aboard=state=="aboard";var threat=k in ["bad","pursuit","ambush","decoy"]
	var message="Yo‘lovchi xavfsiz"
	var remaining=o.duration+.12-elapsed if k=="bad" else (float(o.chase_limit if k=="pursuit" else o.ambush_limit if k=="ambush" else o.pair_delay if k=="decoy" else 9.)-elapsed if aboard else 9.)
	if not aboard:
		if k=="bad":blocked+=1;message="Zombi tashqarida qoldi"
		else:
			missed+=2 if k=="pair" else 1
			if threat:blocked+=1
			message="Ikki kishi tashqarida qoldi" if k=="pair" else "Odam tashqarida qoldi"
	else:
		if k=="pair":
			if not o.pair_saved:missed+=1;message="Yana bir odam qolib ketdi"
			else:message="Ikkalasi ham xavfsiz"
		if threat:blocked+=1;message="Xavf ortda qoldi"
	if threat and remaining<.37:
		close_calls+=1;message="Oxirgi lahzada!";Input.vibrate_handheld(38)
	key_visible=false;hand_tap=.135;from_open=openness;actor_time=o.duration+.12 if aboard else elapsed;entry_time=elapsed if aboard else 0.
	if o.shock!="" and ((k=="bad" and elapsed>o.warn*.82) or (aboard and k in ["pursuit","ambush","decoy"])):
		o.impact_time=_rng.randf_range(.74,1.06) if o.shock=="window" else .49;o.hit=false;o.second=false;o.lunging=false;o.close_note=message
		sound.stop_group("people");sound.stop_group("voice");sound.stop_group("steps");sound.door(false);_set_state("shock")
	else:
		sound.stop_group("voice");sound.set_level("people",.15);sound.set_level("steps",.08);sound.door(false);sound.travel();_set_state("travel",message)
func _attack():
	entry_time=elapsed if state=="aboard" else 0.
	actor_time=event.duration+.12
	_set_state("attack");sound.stop_group("steps");sound.stop_group("people");sound.stop_group("voice");sound.stop_group("cabinVoice");sound.set_level("people",1.);sound.infected(event.voice,2.0,.4,"impact");Input.vibrate_handheld(120)
func _finish(won:bool):
	_set_state("won" if won else "lost")
	best=maxi(best,saved);best_floor=mini(best_floor,floor_number)
	var cfg=ConfigFile.new();cfg.set_value("record","best",best);cfg.set_value("record","floor",best_floor);cfg.save("user://bebip_record.cfg")
	sound.stop_group();if won:sound.ding()
	_clear_actors();openness=0.;progress=0.;danger=0.;shake_power=0.
	menu_title="%d / %d" % [saved,saved+missed] if won else "TUGADI"
	menu_text="%d kishini qutqarding. %d kishi qolib ketdi. %d ta xavfni to‘xtatding. %d marta oxirgi lahzada ulgurding." % [saved,missed,blocked,close_calls] if won else "%d kishi qutqarildi. %d ta oxirgi lahzadagi qutulish. Xavf yaqinlashishi bilan eshikni yop." % [saved,close_calls]
	menu_button="YANA O‘YNASH" if won else "QAYTA BOSHLASH"
	run_finished.emit(result())
func _process(dt):
	queue_redraw()
	if quit_emitted or paused or state in ["menu","won","lost"]:return
	dt=minf(dt,.18);elapsed+=dt;clock+=dt;hand_tap=maxf(0.,hand_tap-dt)
	if speech_end<clock:speech=""
	hall_light=1.+.013*sin(clock*1.43+floor_number)
	if HALL_SEQUENCE[20-floor_number]==3:
		var k=fposmod(clock+floor_number*.37,4.8)
		hall_light=.997-.145*exp(-pow((k-1.03)/.22,2))-.095*exp(-pow((k-3.83)/.26,2))+.019*sin(clock*4.3)
	if clock<power_until:hall_light*=.37+.11*absf(sin(clock*53.))
	frame_time+=dt
	var draw=frame_time>=1./30.
	if draw:frame_time=0.
	match state:
		"init":
			progress=.47+.53*_smooth(0.,1.45,elapsed)
			if elapsed>=1.48:ready_floor()
		"ready":
			if elapsed>=.25:encounter()
		"watch":
			openness=_smooth(0.,.61,elapsed)
			if floor_number==20 and elapsed>1.9:msg=""
			if draw:_update_people(elapsed)
			if elapsed>=event.duration+.12:
				if event.kind=="bad":_attack()
				else:
					saved+=1;_set_state("aboard","Kirdi! Tez yop!" if event.kind=="pursuit" else ("Yana biri kelyapti…" if event.kind in ["pair","decoy"] else "Yo‘lovchi kirdi"))
					if event.kind=="pursuit":talk(event.person,7,1.3,.2,"cabinVoice")
					elif event.kind in ["pair","decoy"]:talk(event.person,5,1.1,.2,"cabinVoice")
					else:talk(event.person,4,1.0,.2,"cabinVoice")
		"aboard":
			var o=event
			if draw:_update_people(o.duration+.12,elapsed)
			if o.kind=="ambush" and not o.cue and elapsed>=.35:
				o.cue=true;msg="Orqada! Tez yop!";whisper("TEZROQ!",.72);sound.infected(o.voice,2.4)
			if o.kind=="pair" and not o.pair_saved and elapsed>=o.pair_delay:
				o.pair_saved=true;saved+=1;msg="Ikkalasi ham kirdi!";talk(o.secondary,4,1.,.2,"cabinVoice")
			if o.kind=="decoy" and not o.revealed and elapsed>=.36:
				o.revealed=true;msg="Kut… nimadir noto‘g‘ri!";speech="";sound.stop_group("people");sound.stop_group("voice");sound.stop_group("cabinVoice");sound.infected((o.voice+1)%4,2.1)
			if (o.kind=="pursuit" and elapsed>o.chase_limit) or (o.kind=="ambush" and elapsed>o.ambush_limit) or (o.kind=="decoy" and elapsed>o.pair_delay):_attack()
		"shock":
			var o=event;var delta=elapsed-o.impact_time
			var shut=_smooth(0.,.41,elapsed) if o.shock=="window" else _smooth(o.impact_time-.266,o.impact_time-.034,elapsed)
			openness=from_open*(1.-shut)
			if not o.lunging and delta>=(-.115 if o.shock=="window" else -.34):
				o.lunging=true;sound.infected(o.voice,2.2,.4,"impact")
			if draw:
				for a in actors:a.hide()
				shadow_points.clear()
				var advance=_smooth(-.43,0.,delta);var near=_smooth(-.182,.006,delta)
				var threat=o.person if o.kind=="bad" else o.pursuer
				_show_actor(threat,o.window_side*1.08*(1.-advance),lerpf(3.22,.57,advance),o.phase+elapsed*1.98,2,1.,.66+.49*near,0.,near,o.window_side*.23)
			if delta>=0. and not o.hit:o.hit=true;sound.impact();Input.vibrate_handheld(38)
			if delta>.52 and o.shock=="window" and not o.second:o.second=true;sound.impact(true)
			if delta>=0.:shake_power=1.25*exp(-9.*delta);danger=.68*exp(-4.1*delta)
			if delta>=(1.44 if o.shock=="window" else 1.17):
				_clear_actors();openness=0.;from_open=0.;danger=0.;shake_power=0.;_set_state("travel",o.close_note);elapsed=.51;sound.travel()
		"travel":
			openness=from_open*(1.-_smooth(0.,.45,elapsed))
			if draw and elapsed<.49:_update_people(actor_time if entry_time>0. else actor_time+elapsed,entry_time+elapsed if entry_time>0. else 0.,0.,true)
			if elapsed>=.49 and not actors.is_empty():_clear_actors();sound.stop_group("people");sound.stop_group("steps")
			if elapsed>.57:progress=_smooth(.57,2.29,elapsed)
			if elapsed>=2.46:
				if floor_number>1:floor_number-=1;ready_floor()
				else:_finish(true)
		"attack":
			if draw:_update_people(actor_time,entry_time,elapsed)
			if elapsed>1.13:_finish(false)
	sound.set_room(openness)
func _font()->Font:return ThemeDB.fallback_font
func text_at(text:String,rect:Rect2,fs:float,color:Color=Color.WHITE,align:int=HORIZONTAL_ALIGNMENT_CENTER):
	var font=_font();var n=maxi(10,int(fs))
	draw_string(font,Vector2(rect.position.x,rect.position.y+(rect.size.y-font.get_height(n))*.5+font.get_ascent(n)),text,align,rect.size.x,n,color)
func _wrap(text:String,width:float,fs:int)->Array[String]:
	var lines:Array[String]=[];var current=""
	for word in text.split(" "):
		var attempt=word if current=="" else current+" "+word
		if _font().get_string_size(attempt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width and current!="":lines.append(current);current=word
		else:current=attempt
	if current!="":lines.append(current)
	return lines
func paragraph(text:String,rect:Rect2,fs:int,color:Color=Color.WHITE):
	var lines=_wrap(text,rect.size.x,fs);var height=fs*1.42
	for i in range(lines.size()):
		text_at(lines[i],Rect2(rect.position+Vector2(0,(rect.size.y-lines.size()*height)*.5+i*height),Vector2(rect.size.x,height)),fs,color)
func panel(rect:Rect2,col:Color,border:Color=Color("666960"),radius:float=5.):
	var box=StyleBoxFlat.new();box.bg_color=col;box.border_color=border;box.set_border_width_all(1);box.set_corner_radius_all(int(radius))
	draw_style_box(box,rect)
func control_button(key:String,label:String,rect:Rect2,red:bool=false):
	button_hit[key]=rect
	panel(rect,Color("fa5836") if red else Color("0e171a"),Color("ff9b7a") if red else Color("69736e"),6.)
	text_at(label,rect,rect.size.y*.39,Color("180c08") if red else Color("f6efe7"))
func _texture_clip(tex:Texture2D,dest:Rect2,clip:Rect2,mod:Color=Color.WHITE):
	var visible_rect=dest.intersection(clip)
	if not visible_rect.has_area():return
	var source=Rect2((visible_rect.position-dest.position)/dest.size*tex.get_size(),visible_rect.size/dest.size*tex.get_size())
	draw_texture_rect_region(tex,visible_rect,source,mod)
func _region(tex:Texture2D,dest:Rect2,uv:Rect2,clip:Rect2):
	var vis=dest.intersection(clip)
	if not vis.has_area():return
	var rect=Rect2(uv.position+(vis.position-dest.position)/dest.size*uv.size,vis.size/dest.size*uv.size)
	draw_texture_rect_region(tex,vis,Rect2(rect.position*tex.get_size(),rect.size*tex.get_size()))
func _hall(n:int,r:Rect2,clip:Rect2):
	var h=HALL_SEQUENCE[(20-maxi(0,n))%HALL_SEQUENCE.size()]
	var light=hall_light if n==floor_number else 1.
	_texture_clip(images[HALLS[h]],r,clip,Color(light,light,light))
	if openness<.03 or state in ["init","travel","ready","menu","won","lost"]:
		var plate=Rect2(r.position+r.size*Vector2(.251,.45),r.size*Vector2(.105,.066))
		if clip.encloses(plate):
			panel(plate,Color("b8b198"),Color("262822"),2.)
			text_at("%02d"%n if n>0 else "E",plate,plate.size.y*.7,Color("262817"))
func _door(r:Rect2,side:int,cabin:Rect2):
	var w=r.size.x;var h=r.size.y
	var glass=Rect2(Vector2(.43 if side<0 else .227,.354),Vector2(.343,.268))
	var tex=images["2"]
	var base=.0 if side<0 else .5
	var pieces=[Rect2(0,0,1,glass.position.y),Rect2(0,glass.end.y,1,1.-glass.end.y),Rect2(0,glass.position.y,glass.position.x,glass.size.y),Rect2(glass.end.x,glass.position.y,1.-glass.end.x,glass.size.y)]
	for p in pieces:
		var dest=Rect2(r.position+p.position*r.size,p.size*r.size)
		_region(tex,dest,Rect2(Vector2(base+p.position.x*.5,p.position.y),Vector2(p.size.x*.5,p.size.y)),cabin)
	var pane=Rect2(r.position+glass.position*r.size,glass.size*r.size)
	var visible_pane=pane.intersection(cabin)
	if visible_pane.has_area():
		draw_rect(visible_pane,Color(.22,.34,.35,.19))
		draw_rect(visible_pane,Color(.035,.055,.056,.88),false,maxf(2.,w*.025))
		for k in range(1,9):
			var px=pane.position.x+k*pane.size.x/9.
			if px>=visible_pane.position.x and px<=visible_pane.end.x:
				draw_line(Vector2(px,visible_pane.position.y),Vector2(px,visible_pane.end.y),Color(.22,.31,.30,.28),1.)
		draw_line(visible_pane.position+Vector2(2,2),Vector2(visible_pane.end.x-2,visible_pane.position.y+2),Color(.76,.89,.88,.38),2.)
func draw_ellipse_key(pos:Vector2,radius:float):
	draw_arc(pos,radius,0.,TAU,18,Color("b0a48e"),maxf(1.,radius*.25),true)
	draw_line(pos+Vector2(radius*.8,0),pos+Vector2(radius*3.0,-radius*.8),Color("d5c7ae"),maxf(2.,radius*.35),true)
	draw_line(pos+Vector2(radius*2.4,-radius*.5),pos+Vector2(radius*2.4,radius*.6),Color("9e927f"),2.,true)
func _area(q:float,a:float,b:float,low:float,high:float)->float:
	var x=clampf((q-a)/(b-a),0.,1.)
	return (b-a)*(low*x+(high-low)*(x*x*x-.5*x*x*x*x))
func _pause_curve(q:float)->float:
	return clampf((1.17*minf(q,.34)+_area(q,.34,.48,1.17,.09)+.09*maxf(0.,minf(.14,q-.48))+_area(q,.62,.76,.09,1.62)+1.62*maxf(0.,q-.76))/1.0071,0.,1.)
func _draw():
	if images.is_empty() or not is_instance_valid(viewport):return
	button_hit.clear()
	var r=cabin_rect();var h=r.size.y;var w=r.size.x;var x=r.position.x;var y=r.position.y
	draw_rect(Rect2(Vector2.ZERO,size),Color("070a0b"))
	if size.x>r.size.x*1.45:
		draw_texture_rect(images["pc-cabin"],Rect2(Vector2.ZERO,size),false,Color(.85,.85,.85))
	else:draw_texture_rect(images["2"],Rect2(Vector2.ZERO,size),false,Color(.15,.18,.18))
	draw_rect(Rect2(Vector2.ZERO,size),Color(.005,.015,.018,.24 if size.x>r.size.x*1.45 else .68))
	var shake=Vector2(sin(elapsed*114.)*w*.0175,sin(elapsed*84.+.51)*h*.0122)*shake_power
	var shifted=Rect2(r.position+shake,r.size)
	var track=shifted.position-Vector2(0,1.45*h*progress)
	_hall(floor_number,Rect2(track,r.size),r)
	if progress>.0:
		var slab=Rect2(track+Vector2(0,h),Vector2(w,h*.45)).intersection(r)
		if slab.has_area():
			draw_rect(slab,Color("171d1d"))
			for k in range(9):
				var line_y=track.y+h+k*.055*h
				if line_y>=r.position.y and line_y<=r.end.y:draw_line(Vector2(x,line_y),Vector2(x+w,line_y),Color("393e3e"),2.)
		_hall(floor_number-1,Rect2(track+Vector2(0,1.45*h),r.size),r)
	if not actors.is_empty() and progress<.47:
		for sp in shadow_points:
			var d=sp.y
			var center=shifted.position+Vector2(w*.5+h*.85*sp.x/d,h*(.456+1.47*.85/d))
			if r.has_point(center):
				for k in range(7,0,-1):
					var scale_factor=k/7.
					var points=PackedVector2Array()
					for j in range(28):
						var a=TAU*j/28.
						points.append(center+Vector2(cos(a)*h*.30/d,sin(a)*h*.13/d)*scale_factor)
					draw_colored_polygon(points,Color(.005,.01,.01,.06))
		_texture_clip(viewport.get_texture(),Rect2(track,r.size),r)
	if key_visible and openness>.6:
		var pos=r.position+key_position*r.size
		if r.has_point(pos):
			draw_ellipse_key(pos,maxf(3.,h*.007))
	var half=Vector2(w*.5,h)
	_door(Rect2(shifted.position+Vector2(-half.x*.996*openness,0),half),-1,r)
	_door(Rect2(shifted.position+Vector2(w*.5+half.x*.996*openness,0),half),1,r)
	# Native layered shading over the original environment art.
	for i in range(18):
		var a=float(18-i)/18.
		draw_rect(Rect2(x,y+i*h*.009,w,h*.01),Color(.006,.012,.016,a*.058))
		draw_rect(Rect2(x,y+h-(i+1)*h*.016,w,h*.017),Color(.008,.012,.016,a*.088))
	for i in range(10):
		draw_rect(Rect2(x+i*w*.004,y,w*.0045,h),Color(.004,.009,.012,(10-i)*.018))
		draw_rect(Rect2(x+w-(i+1)*w*.004,y,w*.0045,h),Color(.004,.009,.012,(10-i)*.018))
	if danger>0.:
		draw_rect(r,Color(.6,.035,.015,danger*.22))
		for k in range(12):draw_rect(r.grow(-k*3),Color(.65,.025,0.,danger*.11),false,4.)
	var margin=h*.037
	if state not in ["menu","lost","won"] and not paused:
		var hud_y=h*.038;var hh=maxf(42,h*.065)
		var floor_disp=maxi(0,floor_number-1) if progress>.54 else floor_number
		panel(Rect2(x+margin,hud_y,w*.25,hh),Color("0a1010"),Color("555951"))
		text_at("%02d  ▾"%floor_disp,Rect2(x+margin,hud_y,w*.25,hh),hh*.58,Color("ff6546"))
		panel(Rect2(x+margin+w*.27,hud_y,w*.18,hh),Color("0b1314"))
		text_at("● %d"%saved,Rect2(x+margin+w*.27,hud_y,w*.18,hh),hh*.38)
		control_button("mute","♪" if not sound.muted else "×",Rect2(r.end.x-margin-hh*2.1,hud_y,hh,hh))
		control_button("pause","Ⅱ",Rect2(r.end.x-margin-hh,hud_y,hh,hh))
		if state in ["watch","aboard"]:
			var rad=maxf(37.,h*.058);var center=Vector2(x+w*.5,h*.873)
			if size.x>w*1.7:center=Vector2(r.end.x+(size.x-r.end.x)*.5,h*.77)
			draw_circle(center,rad+7,Color("111516"));draw_circle(center,rad+3,Color("e87154"));draw_circle(center,rad,Color("151c1d"));draw_arc(center,rad-4,0,TAU,70,Color("fd5b38"),2,true)
			var icon_col=Color("ff6a4a")
			draw_colored_polygon(PackedVector2Array([center+Vector2(-rad*.57,-rad*.34),center+Vector2(-rad*.08,0),center+Vector2(-rad*.57,rad*.34)]),icon_col)
			draw_colored_polygon(PackedVector2Array([center+Vector2(rad*.57,-rad*.34),center+Vector2(rad*.08,0),center+Vector2(rad*.57,rad*.34)]),icon_col)
			draw_line(center+Vector2(0,-rad*.42),center+Vector2(0,rad*.42),icon_col,2.)
			text_at("YOPISH",Rect2(center-Vector2(rad*1.45,-rad-8),Vector2(rad*2.9,h*.036)),h*.023)
			button_hit.close=Rect2(center-Vector2(rad+15,rad+15),Vector2((rad+15)*2,(rad+15)*2+h*.04))
			if size.x<=w*1.7:
				var hand_rect=Rect2(x+w*.76-w*.24*_smooth(0.,.135,hand_tap),h*.77,w*.52,w*.52)
				_texture_clip(images["3"],hand_rect,r,Color(.83,.83,.83))
		if msg!="":
			var box=Rect2(x+w*.06,h*.70,w*.88,h*.065)
			panel(box,Color(.015,.025,.025,.85),Color(.05,.08,.08,.5));paragraph(msg,box.grow(-5),int(h*.024))
		if speech!="":
			var box=Rect2(x+w*.05,h*.63,w*.90,h*.065)
			panel(box,Color(.015,.025,.025,.82),Color(.05,.08,.08,.5));paragraph(speech,box.grow(-5),int(h*.024),Color("fff4d7"))
	else:
		draw_rect(r,Color(.005,.013,.015,.40))
		var title="PAUZA" if paused else menu_title
		var desc="Lift har qavatda o‘zi ochiladi. Odam kirishi bilan yoki xavf yaqinlashsa, eshikni yop." if paused else menu_text
		var tag="%02d-QAVAT"%floor_number if paused or state=="lost" else ("BIRINCHI QAVAT" if state=="won" else "20 QAVAT / 1 LIFT")
		text_at(tag,Rect2(x,h*.10,w,h*.052),h*.025,Color("ff7857"))
		text_at(title,Rect2(x+w*.04,h*.154,w*.92,h*.15),minf(h*.102,w*.18),Color("f1eee0"))
		if best>0:text_at("REKORD: %d KISHI"%best,Rect2(x,h*.62,w,h*.044),h*.021,Color("ddd9bb"))
		paragraph(desc,Rect2(x+w*.075,h*.67,w*.85,h*.15),int(h*.024))
		control_button("start","DAVOM ETISH" if paused else menu_button,Rect2(x+w*.07,h*.86,w*.86,h*.083),true)
	if allow_exit:
		var exit_width=minf(140.,maxf(80.,w*.24));var exit_rect=Rect2(maxf(6.,x-exit_width-10.),h*.015,exit_width,maxf(30.,h*.046))
		if x<exit_width+10.:exit_rect=Rect2(x+6,h*.005,exit_width,maxf(24.,h*.031))
		control_button("exit","CHIQISH",exit_rect)
func _activate(key:String):
	match key:
		"start":
			if paused:pause_toggle()
			else:start_run()
		"close":press_close()
		"pause":pause_toggle()
		"mute":sound.set_muted(not sound.muted)
		"exit":request_exit()
func _gui_input(event_input):
	if quit_emitted:return
	if event_input is InputEventMouseButton and event_input.button_index==MOUSE_BUTTON_LEFT and event_input.pressed:
		for key in ["exit","mute","pause","start","close"]:
			if button_hit.has(key) and button_hit[key].has_point(event_input.position):
				_activate(key);accept_event();return
		accept_event()
func _input(event_input):
	if quit_emitted:return
	if event_input is InputEventKey and event_input.pressed and not event_input.echo:
		if event_input.keycode==KEY_SPACE or event_input.keycode==KEY_ENTER:
			if paused or state in ["menu","lost","won"]:_activate("start")
			else:press_close()
			get_viewport().set_input_as_handled()
		elif event_input.keycode==KEY_ESCAPE:
			if state in ["menu","lost","won"]:request_exit()
			else:pause_toggle()
			get_viewport().set_input_as_handled()
		elif event_input.keycode==KEY_M:
			sound.set_muted(not sound.muted);get_viewport().set_input_as_handled()
	# a gamepad: A shuts the doors and starts, Start and B stop for a while and leave
	elif event_input is InputEventJoypadButton and event_input.pressed:
		if event_input.button_index==JOY_BUTTON_A:
			if paused or state in ["menu","lost","won"]:_activate("start")
			else:press_close()
			get_viewport().set_input_as_handled()
		elif event_input.button_index in [JOY_BUTTON_START,JOY_BUTTON_B]:
			if state in ["menu","lost","won"]:request_exit()
			else:pause_toggle()
			get_viewport().set_input_as_handled()
