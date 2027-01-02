extends "res://lab/lab.gd"
## The crash range one drives oneself: a long road closed on both sides, the car standing at its start. Nothing is driven
## or crashed for the player, nothing ends by itself; the camera turns freely at any time. The bodies are computed while
## one plays (native/, live.gd). Without the solver's library the game opens lab.gd, the older range.
const Solver:=preload("res://lab/live_solver.gd")
const LiveYard:=preload("res://lab/live_yard.gd")
const Contest:=preload("res://lab/live_contest.gd")
const Session:=preload("res://lab/live.gd")
const Eye:=preload("res://lab/live_eye.gd")
const Menu:=preload("res://lab/live_menu.gd")
var card_menu:PanelContainer
var launching_cards:=false
const LiftControl:=preload("res://lab/live_lift_control.gd")
var lift_control:PanelContainer
const HINTS:=[
	"100 ta yengil devor yo‘lni to‘liq yopgan. Tezlik oling va nechtasini yorib o‘tishingizni ko‘ring.",
	"Uzun yo‘l oxirida beton devor. O‘zingiz haydab urasiz: to‘g‘ri, burchak bilan yoki yonboshlab — qayeridan ursangiz, o‘sha joyi eziladi.",
	"Teskari yuradigan lenta. Ustiga chiqing va gazni qo‘yib yubormang, aks holda orqaga uloqtiradi.",
	"Press ostiga kirib to‘xtang: plita o‘zi tushadi. Keyin haydab chiqishga urinib ko‘ring.",
	"Balandlikdan tashlash: o‘zingiz haydab sakraysiz yoki kran g‘ildirak / tom bilan tashlaydi.",
	"Ko‘prikka kirganingizdan keyin plitalar siz aytgan tezlikda birma-bir qulaydi. Mashinaning o‘z kuchi bilan ulgurib o‘ting.",
	"Ikki val mashinani o‘ziga tortadi. Sekin kiring.",
	"Poyezd ro‘paradan keladi. Qochib ulgurasizmi yoki to‘qnashasizmi — o‘zingiz hal qilasiz.",
	"180 metr balandlikdan 1 000 ta zina. Haydab tushing.",
	"Olti bolg‘a yo‘lni kesib tebranadi. Oralig‘idan o‘ting — yonboshdan ursa, eshigi va tomi eziladi.",
	"Orqangizdan sunami keladi: tezligi siz aytganday, hech kimni kutmaydi. Qaysi mashina qutqaruv chizig‘igacha qocha oladi?",
	"Yo‘l ustida 8 ta magnit, har biri oldingisidan kuchliroq (6 dan 67 tonnagacha). Yengil mashinani ko‘tarib oladi, og‘ir va tezi o‘tib ketadi.",
	"Chap yo‘lakdan tekis kiring. Tezlik yetmasa, tepadan yiqilasiz.",
	"Tramplin va raketa. Shift — qo‘shimcha kuch.",
	"Muzli dovon: 210 m qiyalik. Gazni sekin bering, drift qiling.",
	"Muz ustida tormoz masofasi. Chiziqdan keyin S bosing, rul bilan ushlang.",
	"Orqangizdan 26 tonnalik g‘ildirak dumalab keladi. Qoching yoki ostida qoling.",
	"Tramplin: Oy, Yer yoki Yupiter tortishish kuchida.",
	"Girdob yo‘lni kesib yuradi. Yaqinidan o‘tsangiz, ko‘tarib ketadi.",
	"Sariq plita mashinani siz aytgan tezlikda uchirib yuboradi: to‘lov darvozasi, ulkan bolg‘a va ikki aylanma maydalagich. Z / X — tezlik, B — plitani mashina oldiga qo‘yish."]
const COURSES:=["Bolg‘a va maydalagich · tasodifiy","Bolg‘a va maydalagich · aniq uradi","Faqat bolg‘a · aniq uradi","Faqat maydalagich","Bo‘sh yo‘l"]
const KEYS:="W / S  Gaz va tormoz (orqaga ham)   ·   A / D  Rul\nSpace  Qo‘l tormozi, drift   ·   Shift  Nitro\nB  Tezlatish plitasi (mashina oldiga)\nQ  Sekin harakat   ·   C  Kamera   ·   R  Qaytadan\nSichqoncha bosib torting — kamera aylanadi,\ng‘ildirakchasi — yaqin / uzoq. T  Takror ko‘rish\nNatijalar hisoblangan, zavod sinovi emas."
const PACE:=[300,110,250,100,120,120,30,120,60,100,100,100,130,200,110,80,110,110,110,300]      # what a test starts with, km/h
var contest:=Contest.new()          # several cars through the same test, and the table of who did how well
var picking:=false                 # the menu collects cars for it
var session:=Session.new()
var eye:=Eye.new()
var solver:RefCounted
var built:=""
var calm_for:=0.0
var course:=1                      # test 20: what stands on the motorway
var fall:=0                        # test 5: 0 over the edge, 1 crane on the wheels, 2 crane on the roof
var best:=-1.0
var dreamy:=false
var paused:=false
var replay_at:=0.0
var pointer:=0                     # mouse button held over the picture
var cover:ColorRect
var wait_text:Label
var place:LiveYard
# a slow graphics chip: the road and the car are drawn with fewer points before the game starts to stutter
const FINE:=[1.0,0.86,0.74,0.63]
var rough:=0                       # which of these
var pace_t:=0.0
var pace_n:=0
var pace_was:=0.0                  # ms per picture before the last change, 0: no change on trial
var pace_set:=false                # drawing coarser did not help here, or finer was too much: leave it

func _init()->void:
	number=1
	count_key="live_count"

func _first_speed(i:int)->int:return PACE[i]
func _tests()->Array:return D.NAMES+["Magistral"]
func _hint(i:int)->String:return HINTS[i]

func _ready()->void:
	solver=Solver.world() if Solver.available() else null
	super._ready()
	_draw_size()

func _ui()->void:
	super._ui()
	for obj in config.get_children():
		if obj is Label and (obj as Label).text.begins_with("W / S"):(obj as Label).text=KEYS
	drop_side.clear()
	for item in ["Haydab borib sakrash","Kran · g‘ildirak bilan tushish","Kran · tom bilan tushish"]:drop_side.add_item(item)
	for link in drop_side.item_selected.get_connections():drop_side.item_selected.disconnect(link.callable)
	drop_side.item_selected.connect(func(i:int):fall=i;_setup())
	cover=ColorRect.new()
	cover.color=Color("080e17e6")
	root.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wait_text=label(cover,"Sinov maydoni tayyorlanmoqda…",22,GOLD)
	wait_text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	wait_text.grow_horizontal=Control.GROW_DIRECTION_BOTH
	cover.hide()
	root.add_child(contest)
	contest.build(self)
	if not shot_mode:
		card_menu=Menu.new()
		root.add_child(card_menu)
		card_menu.build(self)
		lift_control=LiftControl.new()
		root.add_child(lift_control)
		lift_control.build(self)

func _speed_label()->void:
	var name_:="Lenta tezligi" if selected==2 else ("Poyezd tezligi" if selected==7 else ("To‘lqin tezligi" if selected==10 else ("G‘ildirak tezligi" if selected==16 else ("Plita tezligi" if selected==19 else "Eng katta tezlik"))))
	speed_title.text=name_+"   %d km/soat"%speed

func _record_label()->void:
	super._record_label()
	last_key="live_"+last_key
	if selected==4:last_key=last_key.replace("_wheels","").replace("_roof","")+"_%d"%fall
	if selected==19:last_key+="_course%d"%course
	best=float(board.get_value("values",last_key,-1.0))
	record.text="Shaxsiy rekord    "+str(board.get_value("records",last_key,"—"))

## The place is built anew only when something about it changes; otherwise the same road starts from the beginning.
var _hoist_from:=INF
var _hoist_support:=0.0
func _reset_sim()->void:
	var other:=compare_car if _is_comparison() else -1
	var pace:=speed
	if selected in [3,4]:pace=120 if selected!=4 else clampi(speed,40,400)
	if selected in [2,7,10,16]:pace=maxi(speed,60)
	if selected==19:pace=1020               # the plate gives the speed, the road is the same
	var want:=str([selected,car,pace,height_m if selected==4 else 0,fall if selected==4 else 0,world if selected==17 else 1,number if selected==7 else 0,rail_models if selected==7 else 0,grip if selected in [14,15] else 0,payload,padded if selected==1 else false,pole if selected==1 else 0,other,course if selected==19 else 0,contest.on])
	history=[{}]
	cursor=0
	if want!=built or not is_instance_valid(place):
		built=want
		session.close()
		if yard:yard.free()
		place=LiveYard.new()
		yard=place
		view.add_child(place)
		var ok:=place.make(solver,{car=car,mode=selected,top=pace/3.6,height=height_m,fall=fall,world=world,number=number,row=rail_models,ice=grip/1000.0,payload=payload,padded=padded and other<0,pole=0 if other>=0 else pole,other=other,course=course,own=contest.on,hoist_support=_hoist_support})
		if not ok:push_error("live range: a car would not load")
		session.open(solver,place)
		if is_instance_valid(lift_control) and selected==4 and fall>0:lift_control.install(place)
	if selected==19:place.plate_speed(speed/3.6)
	if place.hoist:place.stage_hoist(_hoist_from)
	session.restart()
	eye.reset(place)
	eye.portrait=portrait
	eye.zoom=1.0
	calm_for=0.0
	dreamy=false
	paused=false
	audio.stop()

func _setup()->void:
	if exporting:return
	_store()
	contest.off()
	super._setup()
	info.text=("%s  ·  %.2f m  ·  %d kg\n"%[{"ds8":"Dizel","ev":"Elektr"}.get(D.ENGINES[car],"Benzin"),D.CARS[car][4],roundi(D.CARS[car][2])])+HINTS[selected]
	drop_side.select(fall)
	slider.visible=selected!=3 and not (selected==4 and fall>0)
	speed_title.visible=slider.visible
	compare_lock.visible=false
	compare_speed_row.visible=false
	slider.max_value=300 if selected in [7,10,16] else (60 if selected==6 else 1000)
	speed=mini(speed,int(slider.max_value))
	eye.fresh=true
	if is_instance_valid(lift_control):lift_control.hide()
	if is_instance_valid(card_menu) and not launching_cards:
		panel.hide()
		card_menu.open()

func launch_from_cards()->void:
	launching_cards=true
	if picking and contest.chosen.size()>1:contest.start()
	else:
		contest.off()
		_run()
	launching_cards=false

func _run()->void:
	if exporting or warming:return
	_store()
	if is_instance_valid(card_menu):card_menu.hide()
	var fresh:=state==State.SETUP
	if fresh and not shot_mode and DisplayServer.get_name()!="headless":
		cover.show()
		await RenderingServer.frame_post_draw
	compare_same=true
	if not shot_mode:await _fetch()
	super._run()
	contest.fresh()
	await warm()
	cover.hide()
	if is_instance_valid(lift_control):
		lift_control.position=Vector2(maxf(12,root.size.x-290),84)
		lift_control.reset_height()
	camera=0
	banner.text="W / S  Gaz, tormoz     A / D  Rul     Space  Drift     Shift  Nitro     B  Plita     Q  Sekin     Sichqoncha  Kamera"

## v125: going into a test froze the picture: the graphics driver makes the shader of every material the first time it is
## seen, and the cover was already gone by then. Now the car is read from the disk in the background, and every material,
## the things that show up later and one of each spark, puff and mark are looked at once while the cover is still there.
var warming:=false
static var seen:={}                # tests and cars whose shaders this run of the game has made already

func _tell(k:float)->void:wait_text.text="Sinov maydoni tayyorlanmoqda…   %d%%"%roundi(100.0*clampf(k,0.0,1.0))

func _fetch()->void:
	if not cover.visible:return
	_tell(0.0)
	warming=true
	var path:="res://assets/vehicles/"+str(D.CARS[car][1])+".glb"
	if ResourceLoader.exists(path) and not ResourceLoader.has_cached(path) and ResourceLoader.load_threaded_request(path,"PackedScene")==OK:
		var part:=[]
		while ResourceLoader.load_threaded_get_status(path,part)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_tell(0.25*float(part[0]) if part.size()>0 else 0.0)
			await get_tree().process_frame
		_fetched=ResourceLoader.load_threaded_get(path)      # held, so that the car finds it ready
	_tell(0.3)
	if DisplayServer.get_name()!="headless":await get_tree().process_frame
	warming=false
var _fetched:Resource

func warm()->void:
	if warming or shot_mode or DisplayServer.get_name()=="headless" or not is_instance_valid(place):return
	var new_place:=not seen.has("test%d"%selected)
	var new_car:=false
	for c in place.cars:new_car=new_car or not seen.has("car%d"%c.model_id)
	if not new_place and not new_car:return
	warming=true
	seen["test%d"%selected]=true
	for c in place.cars:seen["car%d"%c.model_id]=true
	audio.stop()
	var cam:Camera3D=place.cam
	var was:=cam.global_transform
	var fov:=cam.fov
	view.scaling_3d_scale=0.25           # the shaders are the same however few points are drawn
	var at:Vector3=place.cars[0].position+place.cars[0].pivot.position+Vector3(0,0.7,0)
	var goal:float=place.goal
	var end:float=place.finish
	var looks:=[]
	for k in 4:looks.append([at+Vector3(cos(k*TAU/4+0.6)*6.0,1.4,sin(k*TAU/4+0.6)*6.0),at])
	if new_place:
		for k in 2:looks.append([at+Vector3(0,2.2,0),at+Vector3(10.0-20.0*k,1.6,0)])
		for x in [goal-16.0,goal+16.0]:for k in 2:looks.append([Vector3(x,at.y+2.4,0),Vector3(x+10.0-20.0*k,at.y+1.8,0)])
		looks.append([Vector3(minf(end-30.0,goal+90.0),at.y+3.0,0),Vector3(end,at.y+1.0,0)])
		looks.append([Vector3(goal-20.0,at.y+60.0,0),Vector3(goal,at.y,0)])
	var asleep:=[]
	for n in place.find_children("*","Node3D",true,false):
		if not (n as Node3D).visible:asleep.append(n)
	var done:=0
	for round_ in 2:
		if round_==1:
			for n in asleep:if is_instance_valid(n):(n as Node3D).show()
		for row in looks:
			session.fx.clear()
			session.fx.sample(row[0]+(row[1]-row[0]).normalized()*3.0)
			cam.fov=80.0
			cam.look_at_from_position(row[0],row[1],Vector3.UP)
			await get_tree().process_frame
			if not is_instance_valid(place):
				warming=false
				return
			done+=1
			_tell(0.35+0.65*done/(2.0*looks.size()))
	for n in asleep:if is_instance_valid(n):(n as Node3D).hide()
	session.fx.clear()
	cam.fov=fov
	cam.global_transform=was
	_draw_size()
	await get_tree().process_frame
	beat=0.0
	pace_t=0.0
	pace_n=0
	warming=false

func adjust_hoist_height(value:int)->void:
	if selected!=4 or fall==0 or state!=State.LIVE or not is_instance_valid(place) or not place.held:return
	value=clampi(value,1,500)
	if value==height_m:return
	_hoist_from=place.hoist_height_now()
	_hoist_support=maxf(place.hoist_support_height,maxf(_hoist_from,float(value)))
	var queued:bool=place.hoist_release_requested
	var previous_view:int=eye.view
	var previous_yaw:float=eye.yaw
	var previous_pitch:float=eye.pitch
	var previous_zoom:float=eye.zoom
	var previous_pan:Vector3=eye.pan
	var previous_look:Vector3=eye.look
	var previous_heading:float=eye.heading
	var previous_held:bool=eye.held
	height_m=value
	_record_label()
	_reset_sim()
	_hoist_from=INF
	_hoist_support=0.0
	place.hoist_release_requested=queued
	eye.view=previous_view
	eye.yaw=previous_yaw
	eye.pitch=previous_pitch
	eye.zoom=previous_zoom
	eye.pan=previous_pan
	eye.look=previous_look
	eye.heading=previous_heading
	eye.held=previous_held
	eye.fresh=false
	eye.follow(place.cars[0],0.0,false)
	_draw_frame(history[0])

func release_hoist()->void:
	if selected!=4 or fall==0 or state!=State.LIVE or not is_instance_valid(place) or not place.held:return
	if "hoist_release_requested" in place:
		place.hoist_release_requested=true
	else:place.held=false

func _exit_tree()->void:session.close()

## The best result of this set of choices.
func _store()->void:
	if not is_instance_valid(place) or state!=State.LIVE or session.frames.size()<2:return
	var got:=place.result
	if selected==15:
		if place.phase!=2:return
		if best>=0.0 and got>=best:return
	elif got<=best or got<=0.0:return
	best=got
	board.set_value("values",last_key,got)
	board.set_value("records",last_key,"%.1f %s"%[got,place.unit])
	board.save(SAVE)

## v117: four samples a point to begin with, as the pictures of the cars were taken; fewer only where the chip is slow
func _draw_size()->void:
	view.scaling_3d_scale=FINE[rough]
	view.msaa_3d=Viewport.MSAA_4X if rough==0 else (Viewport.MSAA_2X if rough<3 else Viewport.MSAA_DISABLED)

func _ease(dt:float)->void:
	if pace_set or dt>0.4 or cover.visible:return
	pace_t+=dt
	pace_n+=1
	if pace_t<1.5 or pace_n<8:return
	var ms:=pace_t*1000.0/pace_n
	pace_t=0.0
	pace_n=0
	var to:=rough
	if pace_was>0.0:
		if to>0 and ms>0.94*pace_was:      # it is not the picture that takes the time
			to-=1
			pace_set=true
		pace_was=0.0
	if not pace_set and ms>26.0 and to<FINE.size()-1:
		to+=1
		pace_was=ms
	if to==rough:return
	rough=to
	_draw_size()

## v125: the time to move on by. Pictures do not come evenly on a notebook; a step that follows every one of them makes
## the drive jerk, so the step is the pace of the last pictures, and what the clock is ahead or behind is made up little
## by little. A single long stop (another program, the disk) is not made up at all: the drive goes on where it was.
var beat:=0.0
var owed:=0.0
func _even(dt:float)->float:
	if beat<=0.0 or dt>1.0:
		beat=minf(dt,0.05)
		owed=0.0
		return beat
	if dt>maxf(beat*3.0,0.09):return beat
	beat=lerpf(beat,dt,0.06)
	var step:=beat+clampf(owed*0.08,-0.10*beat,0.10*beat)
	owed=clampf(owed+dt-step,-0.10,0.10)
	return step

func pressed(a:int,b:int=KEY_NONE)->bool:
	return Input.is_physical_key_pressed(a) or (b!=KEY_NONE and Input.is_physical_key_pressed(b))

func _process(dt:float)->void:
	if shot_mode or exporting or warming or not is_instance_valid(place):return
	if is_instance_valid(lift_control):
		lift_control.position=Vector2(maxf(12,root.size.x-lift_control.size.x-12),84)
		lift_control.sync()
	_ease(dt)
	var t:=minf(_even(dt),0.1)
	if state==State.SETUP:
		eye.turntable(place.cars[0],t)
		return
	if state==State.REPLAY:
		var was:float=session.frames[cursor].t
		if not paused:
			replay_at+=t*(0.2 if dreamy else 1.0)
			while cursor<session.frames.size()-1 and session.frames[cursor].real_t<replay_at:cursor+=1
			if cursor>=session.frames.size()-1:
				_live_again()
				return
		_draw_frame(session.frames[cursor])
		eye.follow(place.cars[0],0.0 if paused else t,true,clampf(session.frames[cursor].t-was,0.0,0.2))
		return
	session.gas=float(pressed(KEY_W,KEY_UP)) if not (is_instance_valid(lift_control) and lift_control.visible and lift_control.target.get_line_edit().has_focus()) else 0.0
	session.brake=float(pressed(KEY_S,KEY_DOWN))
	session.steer=float(pressed(KEY_D,KEY_RIGHT))-float(pressed(KEY_A,KEY_LEFT))
	session.hand=float(pressed(KEY_SPACE))
	session.boost=float(pressed(KEY_SHIFT))
	if contest.on:contest.drive(session)
	var got:=session.frame(t,dreamy)
	if not got.is_empty():_draw_frame(got)
	var hit:bool=session.rest<t*1.5
	if hit:eye.jolt=minf(1.0,eye.jolt+0.35+float(session.worst.get("v",0.0))*0.02)
	eye.follow(place.cars[0],t*clampf(session.lag,0.1,1.0)*(0.14 if dreamy else 1.0),session.hits>0,session.moved)
	if is_instance_valid(lift_control):lift_control.frame_camera()
	calm_for=calm_for+t if session.calm() and session.hits>0 else 0.0
	contest.watch(t)
	if calm_for>0.5 and not contest.on:report.text=session.verdict()+"\nKamerani aylantirib ko‘ring   ·   T  Takror   ·   R  Qaytadan"
	elif not session.calm():report.text=""
	said_for=maxf(0.0,said_for-dt)
	notice.text=said if said_for>0.0 else place.note

func _live_again()->void:
	audio.stop()
	state=State.LIVE
	paused=false
	cursor=session.frames.size()-1
	session.show(session.frames[cursor])
	_draw_frame(session.frames[cursor])

func _snapshot()->Dictionary:return {}
func _finish()->void:pass

func _draw_frame(f:Dictionary,preview:=false)->void:
	if not is_instance_valid(place) or place.cars.is_empty():return
	if f.is_empty():
		if session.frames.is_empty():return
		f=session.frames[-1]
	session.show(f)
	var o:PackedFloat32Array=f.state
	var h:=Session.HEAD
	var v:=Vector3(o[h+8],o[h+9],o[h+10])
	var kmh:=v.length()*3.6
	var hot:bool=o[h+21]<0.5 and session.gas>0.1 and (place.rocket>2.5 or session.boost>0.1) and kmh<speed*1.7 and o[h+24]<0.5
	place.blaze(hot and state==State.LIVE,f.real_t)
	place.shade_under(place.cars[0],session.brake>0.1 or session.hand>0.1)
	if place.speed_readout:
		var i:=0
		for k in int(o[3]):
			if int(o[h+120*int(o[2])+12*k])==place.ids.train:i=h+120*int(o[2])+12*k
		var pace:=absf(o[i+9])*3.6 if i>0 else 0.0
		place.speed_readout.text="%03d"%roundi(pace)
		place.speed_needle.rotation.x=lerpf(-2.3,2.3,clampf(pace/500.0,0,1))
	lens.set_shader_parameter("smear",Vector2.ZERO)
	lens.set_shader_parameter("focus",0.0)
	badge.text="QIROL   /   TEST     %02d"%(selected+1)
	vehicle_text.text=D.CARS[car][0]+"    ·    "+("Balandlikdan tashlash" if selected==4 else _tests()[selected])
	if _is_comparison():vehicle_text.text="A  %s   /   B  %s"%[D.CARS[car][0],D.CARS[compare_car][0]]
	metric.text="%03d  km/soat"%roundi(kmh)
	gauge.size=Vector2(gauge_bg.size.x*clampf(kmh/maxf(speed,1),0,1),gauge_bg.size.y)
	gauge.color=Color("ff7247") if f.slow>0 or dreamy else GOLD
	var line:="%.1f s"%f.t
	if f.gauge!="":line+="   /   "+f.gauge
	elif f.result>0.0 and selected!=1:line+="   /   %.1f %s"%[f.result,place.unit] if place.unit!="ta devor" else "   /   %d %s"%[roundi(f.result),place.unit]
	if o[h+28]>0.0:line+="   /   zarba %d km/soat, %d g"%[roundi(o[h+28]*3.6),roundi(o[h+16])]
	readout.text=line
	var lines:=PackedStringArray()
	for i in range(maxi(0,int(f.news)-5),int(f.news)):lines.append(session.news[i][1])
	hint.text=("TAKROR   %.1f s\n"%f.t if state==State.REPLAY else ("SEKIN\n" if f.slow>0 or dreamy else ""))+"\n".join(lines)
	hint.position.y=view.size.y-(218 if portrait or exporting else 96)-24*maxi(0,lines.size()-2)
	cam_btn.text=Eye.VIEWS[eye.view]+"  C"
	frame_btn.text="16:9  P" if portrait else "9:16  P"
	replay_btn.disabled=session.frames.size()<10
	csv_btn.disabled=session.frames.size()<10
	movie_btn.text="Video  V"
	if not exporting and not shot_mode and state in [State.LIVE,State.REPLAY] and not paused:audio.live(f.voice)

func _camera()->void:
	if exporting:return
	eye.next()
	cam_btn.text=Eye.VIEWS[eye.view]+"  C"

func _frame()->void:
	if exporting:return
	portrait=not portrait
	eye.portrait=portrait
	_layout()

func _replay()->void:
	if exporting or state==State.SETUP or session.frames.size()<10:return
	if state==State.REPLAY:
		_live_again()
		return
	session._wait()
	audio.stop()
	contest.hide()
	state=State.REPLAY
	report.text=""
	notice.text="Space  To‘xtatish     ← →  Kadrlar     Q  Sekin     T  Davom etish"
	paused=false
	# from shortly before the first hit
	cursor=0
	var from:=0.0
	if session.worst.has("t"):
		for i in session.frames.size():
			if session.frames[i].t>session.worst.t-1.6:
				cursor=i
				break
	from=session.frames[cursor].real_t
	replay_at=from

func _input(e:InputEvent)->void:
	if shot_mode or not is_instance_valid(place):return
	if warming:
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(card_menu) and card_menu.visible:
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
			card_menu.go_back()
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and not exporting:
		if is_instance_valid(lift_control) and lift_control.visible:
			if lift_control.get_global_rect().has_point(e.position):
				pointer=0
				return
			if e.pressed and e.button_index==MOUSE_BUTTON_LEFT and lift_control.click_world(e.position):
				get_viewport().set_input_as_handled()
				return
		var over:=picture.get_global_rect().has_point(e.position) and not (state==State.SETUP and panel.get_global_rect().has_point(e.position))
		if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
			if not e.pressed:pointer=0
			elif over and not footer.get_global_rect().has_point(e.position):pointer=e.button_index
		elif e.pressed and over and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			eye.closer(0.9 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.11)
	if e is InputEventMouseMotion and pointer!=0 and not exporting:
		if pointer==MOUSE_BUTTON_MIDDLE or e.shift_pressed and state!=State.LIVE:eye.slide(e.relative)
		else:eye.drag(e.relative)
	if e is InputEventMagnifyGesture:eye.closer(1.0/maxf(0.2,e.factor))
	if not e is InputEventKey:return
	if is_instance_valid(lift_control) and lift_control.visible and lift_control.target.get_line_edit().has_focus() and e.keycode!=KEY_ESCAPE:return
	if exporting:
		if e.pressed and e.keycode==KEY_ESCAPE:cancel=true
		get_viewport().set_input_as_handled()
		return
	if not e.pressed:return
	get_viewport().set_input_as_handled()
	var key:int=e.keycode
	if state==State.REPLAY and key in [KEY_LEFT,KEY_RIGHT]:
		paused=true
		cursor=clampi(cursor+(1 if key==KEY_RIGHT else -1),0,session.frames.size()-1)
		replay_at=session.frames[cursor].real_t
		return
	if selected==19 and state==State.LIVE and key in [KEY_Z,KEY_X]:
		_plate_faster(1 if key==KEY_X else -1)
		return
	if e.echo:return
	match key:
		KEY_ESCAPE:
			if state==State.SETUP:_quit()
			else:_setup()
		KEY_ENTER,KEY_KP_ENTER,KEY_R:
			if contest.on:contest.start()
			else:_run()
		KEY_SPACE:
			if state==State.REPLAY:
				paused=not paused
				if paused:audio.stop()
			elif state==State.SETUP:_run()
		KEY_Q:dreamy=not dreamy
		KEY_C:_camera()
		KEY_B:
			if state==State.LIVE and not place.lay_ahead():say_for("Bu yerga plita sig‘maydi")
		KEY_H:_toggle_hud()
		KEY_F:film.visible=not film.visible
		KEY_P:_frame()
		KEY_T:_replay()
		KEY_V:_capture()
		KEY_EQUAL,KEY_KP_ADD:eye.closer(0.85)
		KEY_MINUS,KEY_KP_SUBTRACT:eye.closer(1.18)

## The plate's speed while one drives: by tens below 100 km/h, by twenties above.
func _plate_faster(way:int)->void:
	_store()
	speed=clampi(speed+way*(10 if speed+way<100 else 20),20,1000)
	place.plate_speed(speed/3.6)
	slider.set_value_no_signal(speed)
	_speed_label()
	_record_label()

var said:=""
var said_for:=0.0
func say_for(text:String)->void:
	said=text
	said_for=1.6

func _toggle_hud()->void:
	if exporting:return
	telemetry.visible=not telemetry.visible
	banner.visible=telemetry.visible
	notice.visible=telemetry.visible
	report.visible=telemetry.visible

func _capture()->void:
	if exporting or session.frames.size()<30:return
	if state==State.SETUP:
		_run()
		return
	_export()

## The pictures kept so far as a video, seen through the camera as it stands now.
func _export()->void:
	session._wait()
	writer=Movie.new()
	var path:=_path("avi")
	if not writer.start(path,export_size.x,export_size.y):
		notice.text="Videoni yozib bo‘lmadi"
		return
	exporting=true
	cancel=false
	audio.stop()
	report.text=""
	banner.text=""
	eye.portrait=true
	view.scaling_3d_scale=1.0
	view.msaa_3d=Viewport.MSAA_4X
	_layout()
	var frames:=session.frames
	var at:float=frames[0].real_t
	var i:=0
	if session.worst.has("t"):
		while i<frames.size()-2 and frames[i].t<session.worst.t-4.0:i+=1
		at=frames[i].real_t
	eye.fresh=true
	while i<frames.size()-1:
		var shots:=[]
		while i<frames.size()-1 and frames[i].real_t<at:
			i+=1
			shots.append_array(frames[i].shots)
		at+=1.0/Movie.FPS
		_draw_frame(frames[i])
		eye.follow(place.cars[0],1.0/Movie.FPS,session.hits>0 and frames[i].t>session.worst.get("t",0.0))
		notice.text="Video   %d%%    /    Esc  Bekor qilish"%int(100.0*i/frames.size())
		await RenderingServer.frame_post_draw
		var voice:Dictionary=frames[i].voice.duplicate()
		voice.shots=shots
		if cancel or not writer.append(view.get_texture().get_image(),voice):
			cancel=true
			break
	var ok:=writer.finish() and not cancel
	writer=null
	if not ok:DirAccess.remove_absolute(path)
	exporting=false
	_draw_size()
	eye.portrait=portrait
	state=State.LIVE
	_layout()
	_live_again()
	report.text=("Video saqlandi   ·   "+path) if ok else "Video saqlanmadi"

func _csv()->void:
	if exporting or session.frames.size()<10:return
	var path:=_path("csv")
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:
		notice.text="Fayl ochilmadi"
		return
	f.store_line("test,car,t_s,x_m,y_m,z_m,vx_m_s,vy_m_s,vz_m_s,speed_kmh,g,force_N,peak_g,crush_work_J,broken_members,pieces,wheels_on,roof_on")
	var h:=Session.HEAD
	for s in session.frames:
		var o:PackedFloat32Array=s.state
		var on:=0
		for w in 4:on+=int(o[h+40+18*w+7]>0.5)
		f.store_csv_line(PackedStringArray([str(selected+1),D.CARS[car][1],"%.4f"%s.t]+[36,37,38,8,9,10].map(func(i:int)->String:return "%.4f"%o[h+i])+[
			"%.2f"%(Vector3(o[h+8],o[h+9],o[h+10]).length()*3.6),"%.2f"%o[h+14],"%.0f"%o[h+15],"%.2f"%o[h+16],"%.0f"%o[h+18],str(int(o[h+22])),str(int(o[h+23])),str(on),str(int(o[h+25]<0.5))]))
	f.close()
	report.text="CSV   ·   "+path

func _quit()->void:
	if exporting:return
	_store()
	session.close()
	super._quit()
