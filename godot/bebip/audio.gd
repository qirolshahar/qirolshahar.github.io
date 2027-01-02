extends Node
var sounds={}
var players: Array[AudioStreamPlayer]=[]
var groups={}
var muted=false
var paused=false
var room_open=0.0
var banks: Dictionary
var speech_data: Dictionary
var speaking: Dictionary={}
func _ready():
	speech_data=JSON.parse_string(FileAccess.get_file_as_string("res://bebip/voice_data.json"))
	banks=speech_data.banks
	for name in ["elevator","foley","danger","human","shout","breath","foot","slam","roar","panic2","infected2","sprint2","atmos","panic3","infected6","metal6","human8","infected8","incident8"]:
		sounds[name]=load("res://bebip/assets/"+name+".mp3")
func clip(id:String,at:float,length:float,vol:float=1.0,rate:float=1.0,group:String="lift",dist:float=0.0,loop:bool=false)->AudioStreamPlayer:
	if not sounds.has(id):sounds[id]=load("res://bebip/assets/"+id+".mp3")
	if sounds[id]==null:return null
	var p=AudioStreamPlayer.new()
	p.stream=sounds[id]
	if loop:
		p.stream=p.stream.duplicate();p.stream.loop=true
	p.pitch_scale=rate
	var base=vol*.7/(1.+dist*.045)
	p.set_meta("gain",base);p.set_meta("group",group);p.set_meta("remaining",-1.0 if loop else length/rate)
	players.append(p);add_child(p);p.play(at);mix_player(p)
	return p
func bank(id:String,slot:int,vol:float,rate:float,group:String,dist:float=0.,max_len:float=99.)->bool:
	var q=banks[id][posmod(slot,banks[id].size())]
	if q==null or q.is_empty():return false
	clip(id,q[0],minf(q[1],max_len),vol,rate,group,dist)
	return true
func mix_player(p:AudioStreamPlayer):
	var group=str(p.get_meta("group"));var gain=float(p.get_meta("gain"))
	if group in ["steps","people","voice"]:gain*=.35+.65*room_open
	p.volume_db=-80. if muted else linear_to_db(maxf(.0001,gain*float(groups.get(group,1.))))
	p.stream_paused=paused
func set_room(value:float):
	room_open=value
	for p in players:mix_player(p)
func set_level(group:String,value:float):
	groups[group]=value
	for p in players:mix_player(p)
func set_muted(value:bool):
	muted=value
	for p in players:mix_player(p)
func set_paused(value:bool):
	paused=value
	for p in players:mix_player(p)
func stop_group(group:String=""):
	for i in range(players.size()-1,-1,-1):
		var p=players[i]
		if group=="" or p.get_meta("group")==group:
			p.stop();p.queue_free();players.remove_at(i)
func _process(dt):
	if paused:return
	for i in range(players.size()-1,-1,-1):
		var p=players[i];var remaining=float(p.get_meta("remaining"))
		if remaining>=0:
			remaining-=dt
			if remaining<=0:
				p.stop();p.queue_free();players.remove_at(i)
			else:p.set_meta("remaining",remaining)
func ambience():
	stop_group("ambience");clip("atmos",.17,999.,.30,1.,"ambience",0.,true)
func ding():
	bank("metal6",0,.84,1.,"lift")
func door(is_open:bool):
	if not bank("metal6",1 if is_open else 2,.78 if is_open else .92,1.45 if is_open else 1.70,"lift",0.,.99):
		clip("elevator",3.69,.69,1.27,1.55)
func travel():
	clip("elevator",3.19,3.6,1.1,1.53)
func talk(person:Dictionary,slot:int,vol:float=1.,dist:float=2.,lane:String="voice")->Dictionary:
	var id=int(person.id)
	slot=posmod(slot,8)
	var name="voice10-%d"%id
	var q=banks[name][slot]
	if speaking.has(id):
		var old=speaking[id].player
		if is_instance_valid(old) and not old.is_queued_for_deletion():
			players.erase(old);old.stop();old.queue_free()
	var p=clip(name,q[0],q[1],vol,1.,lane,dist)
	if p==null:return {}
	p.set_meta("person",id);p.set_meta("cue_start",q[0])
	speaking[id]={"player":p,"slot":slot,"start":q[0],"length":q[1]}
	return {"text":speech_data.subtitles[id][slot],"duration":q[1]}
func mouth(id:int)->float:
	if not speaking.has(id):return 0.
	var s=speaking[id];var p=s.player
	if not is_instance_valid(p) or p.is_queued_for_deletion() or not p.playing:return 0.
	var t=clampf(float(s.length)-float(p.get_meta("remaining")),0.,float(s.length))
	var env=speech_data.mouth[id][s.slot]
	if env.is_empty():return 0.
	var ix=clampf(t*40.,0.,env.size()-1)
	return lerpf(float(env[int(ix)]),float(env[mini(int(ix)+1,env.size()-1)]),fmod(ix,1.))/100.
func talking(id:int)->bool:
	if not speaking.has(id):return false
	var p=speaking[id].player
	return is_instance_valid(p) and not p.is_queued_for_deletion() and p.playing
func infected(slot:int,vol:float=1.,dist:float=2.,group:String="people"):
	var bank_name="infected8" if posmod(slot,8)>=4 else "infected6"
	bank(bank_name,slot,.44+.24*vol,randf_range(.91,1.11),group,dist)
func incident(slot:int,dist:float=0.):
	bank("incident8",slot,.9,1.,"lift",dist)
func step(i:int,dist:float,kind:int,run:float):
	var a=[.26,.55,.72,.93,1.18,1.39,1.66,1.88,2.12,2.30,2.54,2.99,3.77] if run>.42 else [.52,1.09,1.7,2.32,2.87,3.456]
	clip("sprint2" if run>.42 else "foot",a[posmod(i+kind,a.size())],.21 if run>.42 else .39,minf(2.8,4.8/(dist+.24)),randf_range(.92,1.08),"steps",dist)
func impact(second:bool=false):
	bank("metal6",4 if second else 3,.65 if second else 1.1,randf_range(.95,1.12),"impact")
