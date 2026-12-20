extends RefCounted
## Same deterministic mix controls for native players and PCM export.
const BANK:=["dd","dd","dd","tsp","ct-v8","b-v8","b-i6r"]
var hits:=0
var loops:=[]
var shots:=[]
var cache:={}
var phases:={}
var levels:={}
var voices:=[]
var cursor:=0
var bent:=false

func wav(name:String) -> AudioStreamWAV:
	if not cache.has(name):
		var stream:=load("res://sfx/"+name+".wav") as AudioStreamWAV
		cache[name]=[stream,stream.data]
	return cache[name][0]

func setup(parent:Node) -> void:
	for i in 13:
		var player:=AudioStreamPlayer.new()
		parent.add_child(player)
		if i<5:loops.append(player)
		else:shots.append(player)

func stop() -> void:
	for p in loops+shots:p.stop()
	hits=0
	bent=false
	cursor=0
	phases.clear()
	levels.clear()
	voices.clear()

func layers(s:Dictionary) -> Array:
	var bank:String=BANK[s.car]
	var speed:float=s.speed
	var slow:=0.71 if s.slow>0 else 1.0
	var rolling:=clampf(speed/95.0,0,1) if s.mode not in [3,4,7,11] else 0.0
	var throttle:=0.0 if s.braking or (s.hits>0 and s.mode==1) else clampf(speed/30.0,0,1)
	var rpm:=clampf(850+speed*33,850,5300)
	var engine:=0.0 if s.mode in [3,4,7,11] else 1.0
	return [
		["engines/"+bank+"/engine_off_1500",(0.035 if s.mode==1 and s.hits>0 else 0.095)*(1.0-throttle)*engine,clampf(rpm/1500,0.57,1.3)*slow],
		["engines/"+bank+"/engine_on_3500",0.18*throttle*engine,clampf(rpm/3500,0.44,1.52)*slow],
		["road",0.057*rolling,(0.74+rolling*0.38)*slow],
		["wind",0.032*rolling*rolling,slow],
		["scrape",0.043+0.089*clampf(s.force/200000.0,0,1),0.54*slow] if s.mode==3 and s.force>0 else ["skid",0.16*rolling if s.braking else 0.0,slow]]

func impact(s:Dictionary) -> Array:
	if s.hits<=hits:
		if s.hits>0 and not bent and ((s.mode==1 and s.d.x>0.29) or (s.mode==3 and s.d.y>0.4)):
			bent=true
			return [["body_hit_"+str((s.car+s.post)%3),0.19+0.24*clampf(s.force/450000.0,0,1),0.68+0.25*clampf(s.force/450000.0,0,1)]]
		return []
	hits=s.hits
	var variant:int=(hits+s.car+s.post)%3
	var velocity:float=s.impact_v if s.impact_v>=0 else maxf(s.speed/3.6,sqrt(maxf(0,s.work/700.0)))
	var intensity:=clampf(velocity/24.0,0.12,1.0)
	var gain:float=(0.24+0.54*sqrt(intensity))*(0.7 if s.padded else 1.0)
	var pitch:=1.13-0.22*intensity+0.033*variant
	var out:=[[("crumple_" if velocity>12 else "crash_light_")+str(variant),gain,pitch]]
	if s.mode in [0,7]:
		out.append(["body_hit_"+str((variant+1)%3),gain*0.49,1.24 if s.post>0 else 0.81])
	if s.post>0 or s.mode==7:out.append(["scrape",0.053*intensity,0.79+intensity*0.27])
	return out

func live(s:Dictionary) -> void:
	var tracks:=layers(s)
	for i in tracks.size():
		var p:AudioStreamPlayer=loops[i]
		var row:Array=tracks[i]
		if row[1]<=0:
			p.stop()
			continue
		p.volume_db=linear_to_db(row[1])
		p.pitch_scale=row[2]
		if not p.playing or p.get_meta("track","")!=row[0]:
			p.set_meta("track",row[0])
			var clip:=wav(row[0]).duplicate() as AudioStreamWAV
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
			clip.loop_end=clip.data.size()/2
			p.stream=clip
			p.play()
	for row in impact(s):
		var p:AudioStreamPlayer=shots[cursor%shots.size()]
		cursor+=1
		p.stream=wav(row[0])
		p.pitch_scale=row[2]
		p.volume_db=linear_to_db(row[1])
		p.play()

func pcm(s:Dictionary,frames:int,rate:int) -> PackedByteArray:
	var mix:=PackedFloat32Array()
	mix.resize(frames)
	var tracks:=layers(s)
	for row in impact(s):
		voices.append(row+[0.0])
		if voices.size()>8:voices.pop_front()
	for row in tracks+voices:
		var loop:bool=row.size()==3
		var name:String=row[0]
		var level:float=levels.get(name,0.0) if loop else row[1]
		if loop and row[1]==0 and level==0:continue
		var clip:=wav(name)
		if clip.format!=AudioStreamWAV.FORMAT_16_BITS or clip.stereo:
			push_error("Expected mono PCM for "+name)
			continue
		var raw:PackedByteArray=cache[name][1]
		var count:=raw.size()>>1
		var phase:float=phases.get(name,0.0) if loop else row[3]
		var step:float=row[2]*clip.mix_rate/rate
		var ramp:float=(row[1]-level)/frames
		for j in frames:
			if phase>=count:
				if not loop:break
				phase-=count
			var n:=int(phase)
			var next:=n+1 if n+1<count else (0 if loop else n)
			level+=ramp
			mix[j]+=level*lerpf(raw.decode_s16(2*n),raw.decode_s16(2*next),phase-n)
			phase+=step
		if loop:
			phases[name]=phase
			levels[name]=row[1]
		elif phase>=count:voices.erase(row)
		else:row[3]=phase
	var result:=PackedByteArray()
	result.resize(frames*2)
	for i in frames:result.encode_s16(i*2,int(32000*tanh(mix[i]/32000.0)))
	return result
