extends RefCounted
## One run of the driven range. The solver works in the background while the last picture is on the screen; every picture
## is kept, so that the crash can be looked at again. The run never ends by itself.
const Solver:=preload("res://lab/live_solver.gd")
const LiveCar:=preload("res://lab/live_car.gd")
const FX:=preload("res://lab/live_fx.gd")
const D:=preload("res://lab/dynamics.gd")
const KEEP:=130_000_000            # bytes of pictures kept
const HEAD:=16
const ROW:=120
const PARTS:={1:"Old bamper uzildi",2:"Chap old qanot uzildi",3:"O‘ng old qanot uzildi",4:"Kapot uchib ketdi",5:"Chap eshik uzildi",6:"O‘ng eshik uzildi",7:"Orqa bamper uzildi",12:"Spoyler uzildi",13:"Yukxona qopqog‘i uzildi",14:"Tom uzilib ketdi"}
const GLASS:={9:"Chap oynalar to‘kildi",10:"O‘ng oynalar to‘kildi",11:"Orqa oyna to‘kildi",15:"Yon oyna to‘kildi",8:"Old oyna uchib ketdi"}
const WHEELS:=["Chap old g‘ildirak","O‘ng old g‘ildirak","Chap orqa g‘ildirak","O‘ng orqa g‘ildirak"]
const TYRES:=["Chap old ballon yorildi","O‘ng old ballon yorildi","Chap orqa ballon yorildi","O‘ng orqa ballon yorildi"]
var solver:RefCounted
var yard:Node3D
var fx:FX
var state:=PackedFloat32Array()
var nets:=[]                       # per car: [node texture, stamp]
var shown:=[]
var frames:=[]
var weight:=0
var time:=0.0
var real:=0.0
var serial:=0
var stamp:=0
var slow:=0.0                      # s of slow motion left
var rest:=9.0                      # s of real time since the last hard hit
var news:=[]                       # [t, text]: what broke, newest last
var known:=[0,0]                   # parts of the first car, and of the one beside it, already spoken of
var told:={}
var hits:=0
var worst:={}                      # the hardest hit so far: speed, g, depths
var worst_b:={}                    # the same of the car beside it, when two are compared
var gas:=0.0
var brake:=0.0
var steer:=0.0
var hand:=0.0
var boost:=0.0
var lag:=1.0                       # how much of the time asked for the solver manages
var pace:=1.0                      # what is asked of it: no more than it manages, so that every picture moves on by the same step
var moved:=0.0                     # s between the picture on the screen and the one before it: the eye moves by the same
var _task:=-1
var _ask:=PackedFloat32Array()
var _out:=PackedFloat32Array()
var _nets:=[]
var _was:=PackedByteArray()

func open(with:RefCounted,at:Node3D)->void:
	close()
	solver=with
	yard=at
	fx=FX.new()
	yard.add_child(fx)
	fx.floor_at=yard.floor_at
	fx.build(Vector4(yard.back,yard.finish,yard.half,yard.wall_top()),yard.gravity,D.CARS[yard.test.car][7])

func close()->void:
	_wait()
	yard=null
	fx=null
	state=PackedFloat32Array()
	frames.clear()

func _wait()->void:
	if _task>=0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task=-1

func restart()->void:
	_wait()
	_out=PackedFloat32Array()
	serial+=1
	yard.restart(serial)
	fx.clear()
	time=0.0
	real=0.0
	slow=0.0
	rest=9.0
	lag=1.0
	pace=1.0
	moved=0.0
	hits=0
	known=[0,0]
	news.clear()
	told.clear()
	worst.clear()
	worst_b.clear()
	frames.clear()
	weight=0
	nets.clear()
	shown.clear()
	_was.resize(yard.cars.size())
	_was.fill(0)
	for k in yard.cars.size():
		nets.append([PackedFloat32Array(),0])
		shown.append(-1)
	state=solver.run(Solver.STATE,Solver.NO_FLOATS,Solver.NO_INTS)
	_keep([],0.0)
	show(frames[0])

# ------------------------------------------------------------------------------------------------ the solver's turn
func _work()->void:
	_out=solver.run(Solver.STEP,_ask,Solver.NO_INTS)
	_nets.clear()
	for k in int(_out[2]):
		var at:=HEAD+ROW*k
		var soft:=_out[at]>0.5
		var loose:=_out[at+23]>1.5 and Vector3(_out[at+8],_out[at+9],_out[at+10]).length()>0.05
		_nets.append(solver.run(Solver.NODES,Solver.NO_FLOATS,PackedInt32Array([k,LiveCar.WIDTH])) if soft or loose or _was[k] else null)
		_was[k]=1 if soft else 0

func _begin(dt:float,budget:float)->void:
	var p:=main()
	yard.act(p,dt,time)
	if held(dt):
		_ask=PackedFloat32Array()
		return
	if yard.orders_i.size()>0:solver.run(Solver.SHAPE_SET,yard.orders_f,yard.orders_i)
	if yard.field.size()>0:solver.run(Solver.FIELD,yard.field,Solver.NO_INTS)
	for k in yard.cars.size():
		var mine:bool=k==0 or yard.pair
		var controls:=PackedFloat32Array([gas,brake,steer,hand,boost,yard.pushes[k]] if mine else [0,0.0,0,0.15,0,yard.pushes[k]])
		if mine:
			var held_:Array=yard.cruise(k,p if k==0 else yard.cars[k].last,gas,brake,boost,hits)
			controls[0]=held_[0]
			controls[5]=held_[1]
		if mine and k==0 and yard.drowned:controls=PackedFloat32Array([0.0,brake,steer,hand,0.0,0.0])      # water in the engine
		if mine and yard.kick[k]>0.0:controls=PackedFloat32Array([1.0,0.0,steer,0.0,0.0,yard.kick[k]])      # the plate throws it
		# An engaged stationary press holds the specimen's controls, not
		# a powered burnout under the plate. Free driving before/after
		# the press is unchanged.
		if mine and yard.mode==3 and yard.phase in [1,2] and absf(p[36]-yard.goal)<2.0 and Vector3(p[8],p[9],p[10]).length()<1.5:
			controls=PackedFloat32Array([0,0,0,1,0])
		solver.run(Solver.CONTROL,controls,PackedInt32Array([k]))
	_ask=PackedFloat32Array([dt,budget])

func held(dt:=0.0)->bool:
	if yard.held:yard.hoist_step(dt,gas>0.5)
	return yard.held

## One picture further: takes what the solver has finished and gives it the next piece. t: s since the last picture.
func frame(t:float,dreamy:bool)->Dictionary:
	_wait()
	var got:={}
	moved=0.0
	if _out.size()>HEAD:got=_take(t)
	real+=t
	slow=maxf(0.0,slow-t)
	rest+=t
	var k:=0.14 if dreamy else (0.30 if slow>0.0 else 1.0)
	_begin(minf(t,0.05)*k*pace,clampf(t*0.92,0.010,0.040))
	if _ask.size()>0:_task=WorkerThreadPool.add_task(_work,true,"crash")
	elif yard.held:got=_keep([],0.0)
	return got

## The same without the clock and in one thread: for the tests.
func advance(dt:float)->Dictionary:
	_wait()
	_begin(dt,0.0)
	if _ask.size()==0:
		real+=dt
		return _keep([],0.0) if yard.held else {}
	_work()
	real+=dt
	rest+=dt
	return _take(dt)

func main(k:=0)->PackedFloat32Array:return state.slice(HEAD+ROW*k,HEAD+ROW*(k+1))

func _take(t:float)->Dictionary:
	state=_out
	_out=PackedFloat32Array()
	var done:=state[0]
	time+=done
	moved=done
	if _ask.size()>0 and _ask[0]>0.0:
		var share:=done/_ask[0]
		lag=lerpf(lag,share*pace,0.2)
		# a chip that cannot keep up is asked for less, not for a step that comes out different every time
		pace=clampf(pace*lerpf(1.0,share,0.5),0.08,1.0) if share<0.97 else minf(1.0,pace+0.02)
	for k in _nets.size():
		if _nets[k]!=null:
			stamp+=1
			nets[k]=[_nets[k],stamp]
	fx.time=time
	var shots:=_events()
	return _keep(shots,done)

## What broke in this step: sounds, sparks, and a line for the driver.
func _events()->Array:
	var shots:=[]
	var at:=HEAD+ROW*int(state[2])+12*int(state[3])
	for i in int(state[4]):
		var e:=state.slice(at+10*i,at+10*i+10)
		var kind:=int(e[0])
		if kind==1 and int(e[9])<yard.cars.size():
			if yard.mode==7:yard.train_impact(e,state)
			if e[8]>2.0:
				rest=0.0
				hits+=1
			if int(e[9])<watched():
				var w:=worst if int(e[9])==0 else worst_b
				if e[8]>w.get("v",0.0):
					w.v=e[8]
					w.t=e[1]
		if kind==5:yard.obstacle_broken(int(e[9]))
		for row in fx.event(e,yard.cars):
			if row.size()==3 and shots.size()<7:shots.append(row)
		var who:=int(e[9])
		if who<0 or who>=watched() or kind==5:continue
		match kind:
			3:say(GLASS.get(int(e[8]),"Oyna sindi"),who)
			4:
				say(WHEELS[clampi(int(e[8]),0,3)]+" uzildi",who)
				if e[8]>=0.0:told[_named(TYRES[clampi(int(e[8]),0,3)],who)]=true
			6:say(TYRES[clampi(int(e[8]),0,3)],who)
			7:say("Dvigatel o‘rnidan uzildi",who)
	for row in yard.noises:
		if shots.size()<9:shots.append(row)
		if row[0]=="lock" and yard.kicked[0]>=0.0:fx.thrown(Vector3(main()[1],0.1,main()[3]))
	yard.noises.clear()
	for who in watched():
		var s:=main(who)
		var off:=int(s[39])
		for g in PARTS:
			if off&(1<<g) and not known[who]&(1<<g):say(PARTS[g],who)
		known[who]|=off
		if s[25]>0.5:say(PARTS[14],who)
		if s[30]>0.12:say("Old oyna yorildi",who)
	return shots

## How many of the cars are spoken of: the driven one, or both that are compared.
func watched()->int:return mini(2 if yard.pair else 1,yard.cars.size())

func _named(text:String,who:int)->String:return "AB"[who]+"   "+text if yard.pair else text

func say(text:String,who:=0)->void:
	text=_named(text,who)
	if told.has(text):return
	told[text]=true
	news.append([time,text])

func _keep(shots:Array,done:float)->Dictionary:
	var sound:=_voice(shots,done)
	var f:={t=time,real_t=real,slow=slow,state=state,nets=nets.duplicate(),scene=yard.scene_now(state),voice=sound,shots=shots,note=yard.note,result=yard.result,news=news.size(),gauge=yard.gauge_text}
	if done>0.0 or frames.is_empty() or yard.held:
		frames.append(f)
		for k in nets.size():
			if frames.size()<2 or frames[-2].nets[k][1]!=nets[k][1]:weight+=nets[k][0].size()*4
		weight+=state.size()*4+900
		while weight>KEEP and frames.size()>600:
			var old:Dictionary=frames.pop_front()
			weight-=old.state.size()*4+900
			for k in old.nets.size():
				if old.nets[k][1]!=frames[0].nets[k][1]:weight-=old.nets[k][0].size()*4
	return f

## What the sound mixer needs to know (acoustics.gd).
func _voice(shots:Array,done:float)->Dictionary:
	var s:=main()
	var rubbing:=Vector2.ZERO
	for k in yard.cars.size():
		yard.cars[k].show_state(state,HEAD+ROW*k)
		if nets[k][1]!=shown[k]:
			yard.cars[k].show_nodes(nets[k][0])
			shown[k]=nets[k][1]
		var r:Vector2=fx.breathe(k,yard.cars[k],done,s[35] if k==0 else 1.0)
		if k==0 or yard.pair:rubbing=rubbing.max(r)
	var on:=0
	for w in 4:
		if s[40+18*w+16]>0.5:on+=1
	var speed:=Vector3(s[8],s[9],s[10]).length()*3.6
	var dead:=s[24]>0.5
	for k in watched() if hits>0 else 0:
		var bits:PackedFloat32Array=yard.cars[k].depth
		var w:=worst if k==0 else worst_b
		w.g=main(k)[16]
		w.front=bits[0]
		w.rear=bits[1]
		w.side=absf(bits[2])
		w.top=bits[3]
	return {live=true,car=yard.test.car,speed=speed,slow=slow,engine_rpm=s[19],engine_load=clampf(maxf(gas,boost),0.0,1.0) if not dead else 0.0,alive=0.0 if dead or yard.held else 1.0,skid=rubbing.x,scrape=rubbing.y,
		contact=minf(1.0,on*0.4),press=yard.press_load(),storm=yard.storm_near(Vector3(s[1],s[2],s[3])),shots=shots,t=time,real_t=real,mode=yard.mode}

# ------------------------------------------------------------------------------------------------ on the screen
func show(f:Dictionary)->void:
	var o:PackedFloat32Array=f.state
	var n:=int(o[2])
	for k in n:
		var car:LiveCar=yard.cars[k]
		if f.nets[k][1]!=shown[k]:
			car.show_nodes(f.nets[k][0])
			shown[k]=f.nets[k][1]
		car.show_state(o,HEAD+ROW*k)
	for i in int(o[3]):yard.show_mover(o,HEAD+ROW*n+12*i)
	yard.show_scene(f.t,f.scene)
	fx.show_time(f.t)

func calm()->bool:
	for k in watched():
		var s:=main(k)
		if s[0]>=0.5 or Vector3(s[8],s[9],s[10]).length()>=0.6:return false
	return true

## One line on the crash, once the wreck stands still.
func verdict()->String:
	if not yard.pair:return _verdict(0)
	return ("A   "+_verdict(0)+"\nB   "+_verdict(1)) if _verdict(0)!="" and _verdict(1)!="" else _verdict(0)

func _verdict(k:int)->String:
	var w:=worst if k==0 else worst_b
	if not w.has("v") or not w.has("front"):return ""
	var list:=["Zarba %d km/soat"%roundi(w.v*3.6)]
	if yard.mode==1:
		var mass_:float=yard.cars[k].net[4]+float(yard.test.payload)
		list.append("%.0f kg"%mass_)
		# Estimated translational energy at the strongest reported impact, not measured absorbed energy.
		list.append("%.0f kJ (kinetik taxm.)"%(0.5*mass_*w.v*w.v/1000.0))
	for row in [["front","old"],["rear","orqa"],["side","yon"],["top","tom"]]:
		if w[row[0]]>0.06:list.append("%s ezilishi %d sm"%[row[1].capitalize() if list.size()==1 else row[1],roundi(w[row[0]]*100.0)])
	list.append("%d g"%roundi(w.g))
	var gone:=0
	var s:=main(k)
	for i in 4:
		if s[40+18*i+7]<0.5:gone+=1
	if gone>0:list.append("%d ta g‘ildirak uzildi"%gone)
	if s[25]>0.5:list.append("tomi uzildi")
	return "   ·   ".join(list)
