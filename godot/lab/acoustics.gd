extends RefCounted
## Same deterministic mix controls for native players and PCM export.
var last_gear:=-1
const RPM_BANDS:=[800,1500,2500,3500,4800,6200]
const TRACKS:=16 # six loaded + six coasting bands, surface, wind, skid and pass-by
var hits:=0
var loops:=[]
var shots:=[]
var cache:={}
var phases:={}
var levels:={}
var voices:=[]
var cursor:=0
var heard_parts:={}
var bent:=false
var punctured:=false
var cracked:=false
var shattered:=false
var broken_count:=0
var last_snap:=-1.0
var fold_stage:=0
var wheel_hit_count:=0
var wheel_hit_time:=-1.0
const D=preload("res://lab/dynamics.gd")
const Parts=preload("res://lab/part_audio.gd")

func wav(name:String) -> AudioStreamWAV:
	if not cache.has(name):
		var stream:AudioStreamWAV=Parts.CLIPS[name] if Parts.CLIPS.has(name) else load("res://sfx/"+name+".wav") as AudioStreamWAV
		cache[name]=[stream,stream.data]
	return cache[name][0]

func setup(parent:Node) -> void:
	for key in Parts.CLIPS: wav(key)
	for i in range(TRACKS+16):
		var player:=AudioStreamPlayer.new()
		parent.add_child(player)
		if i<TRACKS:loops.append(player)
		else:shots.append(player)

func stop() -> void:
	for p in loops+shots:p.stop()
	hits=0
	heard_parts.clear()
	last_gear=-1
	bent=false
	punctured=false
	cracked=false
	shattered=false
	broken_count=0
	last_snap=-1.0
	fold_stage=0
	wheel_hit_count=0
	wheel_hit_time=-1.0
	cursor=0
	phases.clear()
	levels.clear()
	voices.clear()

## Six loaded and six coasting bands of the engine, mixed by its speed and by how hard it pulls.
func _engine(bank:String,rpm:float,thrust:float,available:float,slow:float)->Array:
	var tracks:=[]
	var band:=0
	while band<RPM_BANDS.size()-2 and rpm>RPM_BANDS[band+1]:band+=1
	var blend:=clampf(inverse_lerp(RPM_BANDS[band],RPM_BANDS[band+1],rpm),0.0,1.0)
	for j in RPM_BANDS.size():
		var weight:=0.0
		if j==band:weight=cos(PI*0.5*blend)
		elif j==band+1:weight=sin(PI*0.5*blend)
		var pitch:=clampf(rpm/RPM_BANDS[j],0.58,1.65)*slow
		var volume:=weight*available*(0.16+0.11*thrust)
		for side in ["on","off"]:
			var drive:=sqrt(thrust) if side=="on" else sqrt(1.0-thrust)*0.74
			tracks.append(["engines/%s/engine_%s_%d"%[bank,side,RPM_BANDS[j]],volume*drive,pitch])
	return tracks

## The live range: the player drives, and what is heard is what the solver says the wheels and the metal do.
func _live_layers(s:Dictionary)->Array:
	var bank:String=D.ENGINES[s.car]
	var speed:float=s.speed
	var slow:=0.71 if s.slow>0 else 1.0
	var rolling:=clampf(speed/95.0,0,1)*float(s.contact)
	var rpm:float=s.engine_rpm
	var available:float=s.alive
	if bank=="ev":
		rpm=clampf(800.0+rpm*0.47,800.0,6200.0)
		available*=0.63*smoothstep(0.03,4.0,speed)
	elif bank=="ds8":available*=1.08
	var tracks:=_engine(bank,rpm,s.engine_load,available,slow)
	tracks.append(["pump",0.105+0.05*s.press,0.93-0.07*s.press] if s.press>0.0 else ["road",0.067*rolling,(0.74+rolling*0.38)*slow])
	tracks.append(["wind",minf(0.30,0.041*pow(clampf(speed/95.0,0.0,3.0),2.0)+0.22*s.storm),slow*(1.0+0.12*s.storm)])
	tracks.append(["skid",0.19*s.skid,slow*(0.86+0.2*rolling)])
	tracks.append(["scrape",0.34*s.scrape,slow*(0.80+0.28*rolling)])
	return tracks

func layers(s:Dictionary) -> Array:
	if s.has("live"):return _live_layers(s)
	var bank:String=D.ENGINES[s.car]
	var speed:float=s.speed
	var slow:=0.71 if s.slow>0 else 1.0
	var load_ratio:=clampf(s.force/92000.0,0,1)
	var rolling:=clampf(speed/95.0,0,1) if s.mode not in [3,4,7,11] else 0.0
	var rpm:float=s.engine_rpm
	var thrust:float=s.engine_load
	var available:=0.0 if s.mode in [3,4,7,11] else 1.0
	var jam:float=maxf(s.hub_bind.x,s.hub_bind.y)
	var hit:bool=s.mode==1 and s.hits>0
	# An immobilized front drivetrain winds down instead of revving in reverse.
	if hit:available*=1.0-smoothstep(0.18,0.8,s.d.x)
	if bank=="ev":
		rpm=clampf(800.0+rpm*0.47,800.0,6200.0)
		available*=0.63*smoothstep(0.03,4.0,speed)
	elif bank=="ds8":
		available*=1.08
	var tracks:=_engine(bank,rpm,thrust,available,slow)
	var scrape:=jam*smoothstep(0.2,8.0,s.speed) if hit else 0.0
	tracks.append(["pump",0.105+0.043*load_ratio if s.machine>D.CARS[s.car][5]*0.23+0.0001 else 0.0,0.93-0.045*load_ratio] if s.mode==3 else ["road",0.067*rolling,(0.74+rolling*0.38)*slow])
	tracks.append(["wind",0.041*rolling*rolling,slow])
	tracks.append(["skid",maxf(0.16*rolling if s.braking else 0.0,0.049*scrape),slow*(1.0-0.38*jam)])
	var approach:=smoothstep(35.0,120.0,speed) if not hit and rolling>0.0 else 0.0
	tracks.append(["approach",(0.10+0.12*smoothstep(0.0,0.98,s.real_t))*approach,(0.72+0.28*rolling)*slow])
	return tracks

func impact(s:Dictionary) -> Array:
	if s.has("live"):return s.shots
	var out:=_main_hit(s)
	if last_gear>0 and s.gear!=last_gear and s.hits==0 and D.ENGINES[s.car]!="ev" and s.mode not in [2,3,4,7,11]:
		out.append(["gear",0.082 if s.gear>last_gear else 0.053,0.86 if D.ENGINES[s.car]=="ds8" else 1.0])
	last_gear=s.gear
	var pressure:Vector4=s.get("pressure_loss",Vector4.ZERO)
	var glass:Vector3=s.get("panes",Vector3.ZERO)
	var broken:int=s.get("cage_broken",0)
	var pitch:=0.84 if s.slow>0 else 1.0
	# A paired failure in one sample is one sound, not two coincident clips.
	var parts:Dictionary=s.get("parts",{})
	if parts.has("bonnet_latch") and not heard_parts.has("bonnet_latch") and s.t>=parts.bonnet_latch.time:
		heard_parts["bonnet_latch"]=true
		out.append(["lock",0.095,1.06*pitch])
	var released:RefCounted=s.get("wheel_release")
	if released!=null:
		var age:float=s.t-s.detach.time
		var touches:PackedFloat32Array=released.floor_hits
		while wheel_hit_count+2<touches.size() and age>=touches[wheel_hit_count]:
			var stamp:=touches[wheel_hit_count]
			var closing:=touches[wheel_hit_count+1]
			var edge:=touches[wheel_hit_count+2]
			wheel_hit_count+=3
			if stamp-wheel_hit_time<0.083:continue
			wheel_hit_time=stamp
			out.append(["lock" if edge>0.45 else "collision",clampf(closing*0.051,0.025,0.16),(1.18+0.21*edge)*pitch])
	var lamps:=0
	for key in ["lamp_L","lamp_R","cover_off","condenser"]:
		if heard_parts.has(key) or not parts.has(key) or s.t<parts[key].time+0.016:continue
		heard_parts[key]=true
		if key=="cover_off":out.append(["snap",0.115,1.14*pitch])
		elif key=="condenser":
			if not punctured and s.impact_v>9.0:
				out.append(["air",0.078,1.19*pitch])
				punctured=true
		else:lamps+=1
	if lamps>0 and s.impact_v>8.0:out.append(["lock",0.042+0.015*lamps,1.48*pitch])
	if not punctured and maxf(maxf(pressure.x,pressure.y),maxf(pressure.z,pressure.w))>=0.52:
		punctured=true
		out.append(["air",0.055,pitch])
	if not cracked and glass.x>=0.12:
		cracked=true
		out.append(["crack",0.062,0.92*pitch])
	if not shattered and maxf(glass.y,glass.z)>=0.64:
		shattered=true
		out.append(["glass",0.086,0.98*pitch])
	if broken>broken_count and s.t-last_snap>0.08 and s.force>0:
		last_snap=s.t
		out.append(["snap",minf(0.36,0.14+0.034*(broken-broken_count)),(0.77+0.064*(broken%5))*pitch])
	if s.mode==3 and s.d.y>0.0:
		var progress:float=s.d.y/D.CARS[s.car][5]
		var steps:=[0.035,0.137,0.180,0.318,0.457,0.494,0.508,0.665,0.735]
		if s.hits>0 and fold_stage<steps.size() and progress>=steps[fold_stage]:
			if s.t-last_snap>0.12:
				last_snap=s.t
				var fold:String=["crease","snap","lock","crease","snap"][fold_stage%5]
				out.append([fold,0.15+0.17*clampf(s.force/90000.0,0,1),0.68+0.085*(fold_stage%4)])
			fold_stage+=1
	broken_count=broken
	return out

func _main_hit(s:Dictionary) -> Array:
	if s.hits<=hits:
		if s.hits>0 and not bent and ((s.mode==1 and s.d.x>0.29) or (s.mode==3 and s.d.y>0.4)):
			bent=true
			return [["snap",0.22+0.19*clampf(s.force/450000.0,0,1),0.76+0.18*clampf(s.force/450000.0,0,1)]]
		return []
	hits=s.hits
	if s.mode==3:return [["lock",0.29,0.71]]
	var variant:int=(hits+s.car+s.post)%3
	var velocity:float=s.impact_v if s.impact_v>=0 else maxf(s.speed/3.6,sqrt(maxf(0,s.work/700.0)))
	var intensity:=clampf(velocity/24.0,0.12,1.0)
	var gain:float=(0.21+0.32*sqrt(intensity))*(0.7 if s.padded else 1.0)
	var pitch:=1.01-0.21*intensity+0.028*variant
	# The recorded cabin hit has no glass. Add pane damage only at its own threshold.
	var out:=[["collision",gain*2.05,0.97+0.023*variant]]
	if velocity>5.0:
		out.append(["crease",gain*1.04,pitch])
	if s.mode in [0,7]:
		out.append(["lock",gain*0.49,1.14 if s.post>0 else 0.81])
	if s.post in [1,2,3] or s.mode==7:out.append(["snap",0.26*intensity,0.81+intensity*0.14])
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
		if voices.size()>16:voices.pop_front()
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
