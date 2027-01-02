extends PanelContainer
## The contest of the driven range (v163): the same test for one car after another, driven by the same hand, and at the end a
## table that says which car got through and which one is the strongest. A single drive is written into the same table, so
## that cars tried one by one can be compared as well.
const D=preload("res://lab/dynamics.gd")
const Hud:=preload("res://scripts/hud.gd")
const GOLD:=Color("ffc25e")
const PALE:=Color("eef3f8")
const MUTED:=Color("9fb0c2")
const MEDALS:=[Color("ffc93c"),Color("c9d3dd"),Color("d08b4f")]
const LESS:=[1,4,7,8,15,18]           # tests where the smaller number is the better one
const MOST:=10                      # cars in one contest
const JUDGED:=["Nechta devorni yordi","Kimning saloni butun qoldi","Lentadagi eng katta tezlik","Qaysi biri bosimga chidadi","Qaysi biri kam ezildi","Ko‘prikda necha metr o‘tdi","Maydalagichga qarshilik","Poyezddan keyin kimning saloni butun","1 000 ta zinadan kim butunroq tushdi","Nechta bolg‘adan o‘tdi","Kim sunamidan qochib qutuldi","Nechta magnitdan o‘tdi","Halqani kim aylandi","Necha metrga sakradi","Muzli dovonda kim balandroq chiqdi","Kim muzda tezroq to‘xtadi","G‘ildirakdan necha metr qochdi","Necha metrga sakradi","Girdob kimni ko‘tara olmadi","Nechta to‘siqdan o‘tdi"]
## m from the bumper to the seats' room: what may fold before anybody inside is touched.
const NOSE:={10:0.80,22:0.95,23:0.55,24:0.90,25:0.95,26:0.40,27:0.35,28:0.40,29:0.65,4:1.35,5:1.20,21:1.35,40:0.35}
var lab
var on:=false                      # a contest is being driven
var chosen:Array=[]                # cars picked in the menu
var turn:=0
var rows:=[]                       # [car, value, words]
var since:=0.0                     # s the run has been over
var stood:=0.0                     # s the car has been standing
var ran:=0.0
var wrote:=false                   # this run is in the table
var title:Label
var under:Label
var list:VBoxContainer
var bill:Label                     # whose turn it is
var bill_low:Label

func build(owner_)->void:
	lab=owner_
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var look:=StyleBoxFlat.new()
	look.bg_color=Color("0b1420d8")
	look.set_corner_radius_all(14)
	look.set_content_margin_all(18)
	look.border_color=Color("ffc25e60")
	look.set_border_width_all(1)
	add_theme_stylebox_override("panel",look)
	var col:=VBoxContainer.new()
	col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation",5)
	add_child(col)
	title=_say(col,24,GOLD)
	under=_say(col,14,MUTED)
	list=VBoxContainer.new()
	list.mouse_filter=Control.MOUSE_FILTER_IGNORE
	list.add_theme_constant_override("separation",3)
	col.add_child(list)
	bill=_say(lab.root,38,PALE)
	bill_low=_say(lab.root,18,GOLD)
	hide()

func _say(p:Node,sz:int,c:Color)->Label:
	var l:Label=Hud.label(sz,c,2)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l

func off()->void:
	on=false
	hide()
	bill.text=""
	bill_low.text=""

# ------------------------------------------------------------------------------------------------ the order of the cars
func start()->void:
	rows.clear()
	turn=0
	on=true
	_next_car()

func _next_car()->void:
	lab.car=int(chosen[turn])
	hide()
	await lab._run()
	_bill()

func _bill()->void:
	bill.text="%d / %d    %s"%[turn+1,chosen.size(),D.CARS[lab.car][0]]
	bill_low.text="%d kg   ·   %d ot kuchi"%[roundi(D.CARS[lab.car][2]),roundi(lab.LiveYard.POWER[lab.car]*1.36)]
	_place()

func fresh()->void:                # another run begins
	since=0.0
	stood=0.0
	ran=0.0
	wrote=false
	hide()
	if not on:
		bill.text=""
		bill_low.text=""

# ------------------------------------------------------------------------------------------------ the hand that drives all of them alike
func drive(s)->void:
	var yard=lab.place
	var m:PackedFloat32Array=s.main()
	var v:=Vector3(m[8],m[9],m[10])
	var left:float=yard.goal-m[36]
	s.gas=1.0
	s.brake=0.0
	s.hand=0.0
	s.boost=0.0
	s.steer=0.0
	match int(lab.selected):
		3:
			var close:=left<0.4 or v.x*v.x/11.0>left-0.6
			s.gas=0.0 if close else 1.0
			s.brake=float(close and v.x>0.2)
		15:
			if left<0.0:
				s.gas=0.0
				s.brake=1.0
	var ahead:=Basis(Quaternion(m[4],m[5],m[6],m[7]).normalized())
	if s.hits==0 and ahead.y.y>0.9 and not (lab.selected==12 and left<4.0):
		var lane:float=yard.seats[0][1].z
		s.steer=clampf(-(m[38]-lane)*0.05-ahead.x.z*1.4,-0.5,0.5) if absf(m[38]-lane)>0.15 or absf(ahead.x.z)>0.01 else 0.0

# ------------------------------------------------------------------------------------------------ what a run was worth
## Is there nothing more to see?
func over(s)->bool:
	var yard=lab.place
	var m:PackedFloat32Array=s.main()
	match int(lab.selected):
		10:return yard.rescued>=0.0 and ran>yard.rescued+yard.set_off+2.0 or yard.drowned and lab.session.time>yard.drown_at+5.5
		11:return yard.phase==3 and yard.clock>2.6 or yard.result>=yard.ROW_OF and m[36]>yard.goal+yard.ROW_OF*yard.APART-20.0
		3:return yard.phase>=3 and yard.clock>1.6
		15:return yard.phase==2
		12:return yard.phase>=2 and m[36]>yard.goal+25.0 or stood>1.2
	return stood>1.2 and ran>4.0 or ran>70.0

func worth(s)->Array:              # [number to sort by, words]
	var yard=lab.place
	var got:float=yard.result
	match int(lab.selected):
		8:
			var hurt:=0.0
			for k in ["front","rear","side","top"]:hurt=maxf(hurt,float(s.worst.get(k,0.0)))
			return [hurt*100.0+(1000.0-minf(got,1000.0)),"%d zina  ·  %d sm ezildi"%[roundi(got),roundi(hurt*100.0)]]
		1,7:
			var fold:=maxf(float(s.worst.get("front",0.0)),0.0)
			var into:float=maxf(fold-float(NOSE.get(int(lab.car),1.25)),maxf(float(s.worst.get("side",0.0))-0.25,float(s.worst.get("top",0.0))-0.20))
			return [into*100.0,("salon butun" if into<=0.02 else "salonga %d sm kirdi"%roundi(into*100.0))+"  ·  %d sm"%roundi(fold*100.0)]
		3:return [got,"%d tonnaga chidadi"%roundi(got/9.80665)]
		4:
			var deep:=0.0
			for k in ["front","rear","side","top"]:deep=maxf(deep,float(s.worst.get(k,0.0)))
			return [deep*100.0,"%d sm ezildi"%roundi(deep*100.0)]
		5:return [got+(1.0 if got>=233.0 else 0.0),"O‘TDI" if got>=233.0 else "%d m da quladi"%roundi(got)]
		10:
			if yard.rescued>=0.0:return [5000.0-yard.rescued,"QUTULDI   %.1f s"%yard.rescued]
			return [got,"%d m da yetib oldi"%roundi(got)]
		11:
			if yard.held_by>=0:return [got+0.001*D.CARS[lab.car][2]/10000.0,"%d-magnit tutdi"%(yard.held_by+1)]
			return [got+(1.0 if got>=yard.ROW_OF else 0.0)+0.001*s.main()[8],"HAMMASIDAN O‘TDI" if got>=yard.ROW_OF else "%d ta magnit"%roundi(got)]
		12:return [got+(1000.0 if yard.phase>=2 else 0.0),("O‘TDI   " if yard.phase>=2 else "yiqildi   ")+"%d km/soat"%roundi(got)]
		15:return [got if yard.phase==2 else 9999.0,"%.1f m"%got if yard.phase==2 else "to‘xtamadi"]
		18:return [got,"%.0f m ko‘tarildi"%got if got>0.6 else "ko‘tara olmadi"]
	return [got,("%d %s" if got>=10.0 or yard.unit.begins_with("ta ") or yard.unit=="zina" else "%.1f %s")%[roundi(got) if got>=10.0 or yard.unit.begins_with("ta ") or yard.unit=="zina" else got,yard.unit]]

func better(a:Array,b:Array)->bool:return a[1]<b[1] if lab.selected in LESS else a[1]>b[1]

func _key()->String:               # the table of this test with these settings: the key of the record without the car
	var p:PackedStringArray=lab.last_key.split("_")
	if p.size()>2:p.remove_at(2)
	return "_".join(p)

func watch(t:float)->void:         # once a picture while a car is driven
	var s=lab.session
	var m:PackedFloat32Array=s.main()
	var still:bool=m[0]<0.5 and Vector3(m[8],m[9],m[10]).length()<0.6 and not lab.place.held
	ran+=t
	stood=stood+t if still and (s.hits>0 or m[36]>lab.place.seats[0][1].x+3.0) else 0.0
	if on:
		if ran>4.5 and turn<chosen.size():
			bill.text=""
			bill_low.text="%d / %d   %s"%[turn+(0 if wrote else 1),chosen.size(),D.CARS[lab.car][0]]
			_place()
	if wrote or not over(s):return
	since+=t
	if since<0.8:return
	wrote=true
	_write(s)
	if not on:return
	turn+=1
	if turn<chosen.size():
		await get_tree().create_timer(1.6).timeout
		if on:_next_car()
	else:
		bill.text=""
		bill_low.text=""

func _write(s)->void:
	var w:=worth(s)
	var row:=[int(lab.car),float(w[0]),str(w[1])]
	var all:Array
	if on:
		rows.append(row)
		all=rows.duplicate()
	else:
		all=lab.board.get_value("table",_key(),[]).duplicate()
		for i in range(all.size()-1,-1,-1):
			if int(all[i][0])==int(row[0]):
				if better(all[i],row):row=all[i]
				all.remove_at(i)
		all.append(row)
		all.sort_custom(better)
		lab.board.set_value("table",_key(),all)
		lab.board.save(lab.SAVE)
	all.sort_custom(better)
	_show(all,int(row[0]))

func _show(all:Array,last:int)->void:
	var done:=on and turn+1>=chosen.size()
	title.text=("BELLASHUV NATIJASI" if done else ("BELLASHUV" if on else "NATIJALAR JADVALI"))
	under.text="%s   ·   %s%s"%[lab._tests()[lab.selected],JUDGED[lab.selected],"   ·   %d km/soat"%lab.speed if lab.selected!=3 else ""]
	for n in list.get_children():
		list.remove_child(n)
		n.queue_free()
	var from:=0
	var at:=0
	for i in all.size():if int(all[i][0])==last:at=i
	if all.size()>MOST and at>=MOST:from=at-MOST+1
	for i in range(from,mini(all.size(),from+MOST)):
		var row:Array=all[i]
		var line:=HBoxContainer.new()
		line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation",14)
		list.add_child(line)
		var c:Color=MEDALS[i] if i<3 else MUTED
		var big:=21 if done else 17
		var n:=_say(line,big,c)
		n.text="%d"%(i+1)
		n.custom_minimum_size.x=30
		var who:=_say(line,big,GOLD if int(row[0])==last and not done else PALE)
		who.text=D.CARS[int(row[0])][0]
		who.custom_minimum_size.x=250 if done else 190
		who.clip_text=true
		var what:=_say(line,big,c if i<3 else PALE)
		what.text=str(row[2])
		what.custom_minimum_size.x=230 if done else 170
		what.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if done or not on:
		var tail:=_say(list,14,MUTED)
		tail.text="R  Qaytadan     Esc  Menyu     T  Takror ko‘rish"
	show()
	reset_size()
	_place.call_deferred()

func _place()->void:
	var w:Vector2=lab.root.size
	var done:=on and turn>=chosen.size() or title.text=="BELLASHUV NATIJASI"
	position=Vector2((w.x-size.x)*0.5,(w.y-size.y)*0.45) if done and visible else Vector2(w.x-size.x-22,86)
	bill.reset_size()
	bill_low.reset_size()
	bill.position=Vector2((w.x-bill.size.x)*0.5,w.y*0.15)
	bill_low.position=Vector2((w.x-bill_low.size.x)*0.5,w.y*0.15+52 if bill.text!="" else 22.0)
