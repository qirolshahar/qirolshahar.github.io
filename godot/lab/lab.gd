extends CanvasLayer
signal leave
const D=preload("res://lab/dynamics.gd")
const Yard=preload("res://lab/yard.gd")
const Movie=preload("res://lab/reel.gd")
const CAMS:=["Kino","Orqadan","Yon tomondan","Yuqoridan","Erkin"]
const GOLD:=Color("ffc25e")
const LIGHT:=Color("f3f6fa")
const CYAN:=Color("71ded2")
const DIM:=Color("b1becd")
const SAVE:="user://qirol_test.cfg"
const PART_NAMES:={"cover":"bamper yorildi","cover_off":"bamper qisqichlari uzildi","lamp_L":"chap fara sindi","lamp_R":"o‘ng fara sindi",
	"bonnet_latch":"kapot qulfi bo‘shadi","condenser":"konditsioner radiatori yorildi","radiator":"radiator teshildi, antifriz oqyapti","airbag":"xavfsizlik yostiqlari ochildi",
	"tyre_L":"chap ballon diskdan chiqdi","tyre_R":"o‘ng ballon diskdan chiqdi"}
enum State { SETUP, LIVE, FINISHED, REPLAY, EXPORT }
var state:=State.SETUP
var view:SubViewport
var root:Control
var picture:TextureRect
var yard:Yard
var d:D
var comparison_d:D
var history:Array=[]
var cursor:=0
var carry:=0.0
var camera:=0
var portrait:=false
var export_size:=Vector2i(720,1280)   ## size of a saved video (tools may ask for full HD)
var manual_slow:=false
var selected:=0
var car:=0
var speed:=300
var height_m:=300
var world:=1
var number:=5
var count_key:="rail_count"
var rail_models:=PackedInt32Array()
var compare_enabled:=false
var compare_car:=1
var compare_same:=true
var compare_speed:=110
var payload:=0
var padded:=false
var pole:=0
var grip:=105
var board:=ConfigFile.new()
var panel:PanelContainer
var config:VBoxContainer
var mode_box:OptionButton
var vehicle_box:OptionButton
var vehicle_title:Label
var rail_panel:VBoxContainer
var rail_slots:Array[OptionButton]=[]
var compare_box:OptionButton
var compare_panel:VBoxContainer
var compare_selector:OptionButton
var compare_lock:CheckButton
var compare_speed_row:VBoxContainer
var compare_speed_title:Label
var compare_slider:HSlider
var extra:OptionButton
var drop_side:OptionButton
var roof_first:=false
var info:Label
var record:Label
var slider:HSlider
var speed_title:Label
var hint:Label
var report:Label
var notice:Label
var film:ColorRect
var lens:ShaderMaterial
var telemetry:CanvasLayer
var highlight:ColorRect
var gauge:ColorRect
var gauge_bg:ColorRect
var vignette:TextureRect
var badge:Label
var metric:Label
var vehicle_text:Label
var readout:Label
var footer:HBoxContainer
var banner:Label
var cam_btn:Button
var frame_btn:Button
var replay_btn:Button
var csv_btn:Button
var movie_btn:Button
var setup_btn:Button
var audio:=preload("res://lab/acoustics.gd").new()
var writer:Movie
var exporting:=false
var cancel:=false
var auto_record:=false
var shot_mode:=false
var export_dir:=""
var block_ui:=false
var last_key:=""

func _ready() -> void:
	layer=110
	process_mode=Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	board.load(SAVE)
	selected=clampi(int(board.get_value("setup","test",0)),0,_tests().size()-1)
	car=clampi(int(board.get_value("setup","car",0)),0,D.CARS.size()-1)
	speed=_first_speed(selected)
	number=clampi(int(board.get_value("setup",count_key,number)),1,D.TRAIN_MAX_CARS)
	rail_models.resize(D.TRAIN_MAX_CARS)
	rail_models.fill(-1)
	var saved_roster:Variant=board.get_value("setup","rail_models",PackedInt32Array())
	if saved_roster is PackedInt32Array:
		for i in mini(saved_roster.size(),rail_models.size()):
			rail_models[i]=clampi(saved_roster[i],-1,D.CARS.size()-1)
	compare_enabled=bool(board.get_value("setup","compare_enabled",false))
	compare_car=clampi(int(board.get_value("setup","compare_car",1)),0,D.CARS.size()-1)
	compare_same=bool(board.get_value("setup","compare_same",true))
	compare_speed=clampi(int(board.get_value("setup","compare_speed",110)),20,1000)
	root=Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back:=ColorRect.new()
	back.color=Color("080e17")
	root.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view=SubViewport.new()
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_2X
	view.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(view)
	picture=TextureRect.new()
	root.add_child(picture)
	picture.texture=view.get_texture()
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	audio.setup(self)
	_ui()
	root.resized.connect(_layout)
	_setup()

func label(parent:Node,txt:String,sz:int,col:Color) -> Label:
	var l:=Hud.label(sz,col,2)
	l.text=txt
	parent.add_child(l)
	return l

func button(parent:Node,txt:String,action:Callable) -> Button:
	var b:=Button.new()
	b.text=txt
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",15)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func choices(parent:Node,items:Array) -> OptionButton:
	var o:=OptionButton.new()
	for item in items:o.add_item(str(item))
	o.fit_to_longest_item=false
	o.focus_mode=Control.FOCUS_NONE
	o.add_theme_font_size_override("font_size",17)
	o.get_popup().max_size=Vector2i(580,430)
	parent.add_child(o)
	return o

func _ui() -> void:
	root.theme=Hud.theme()
	panel=PanelContainer.new()
	root.add_child(panel)
	var sb:=Hud.panel_box(14,18)
	sb.bg_color=Color("101c2af8")
	sb.set_border_width_all(1)
	sb.border_color=Color("395363")
	panel.add_theme_stylebox_override("panel",sb)
	var sc:=ScrollContainer.new()
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	config=VBoxContainer.new()
	config.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	config.add_theme_constant_override("separation",6)
	sc.add_child(config)
	label(config,"QIROL TEST",28,GOLD)
	label(config,"SAMARQAND   /   AVTOPOLIGON",12,CYAN)
	var modes: Array=[]
	for i in _tests().size():modes.append("%02d   %s" % [i+1,_tests()[i]])
	mode_box=choices(config,modes)
	mode_box.item_selected.connect(_select)
	vehicle_title=label(config,"AVTOMOBIL   /   %d MODEL" % D.CARS.size(),12,CYAN)
	var cars: Array=[]
	for row in D.CARS:cars.append(row[0]+"   ·   "+str(int(row[2]))+" kg")
	vehicle_box=choices(config,cars)
	vehicle_box.item_selected.connect(func(i:int):car=i;_setup())
	info=label(config,"",14,DIM)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	speed_title=label(config,"",17,LIGHT)
	slider=HSlider.new()
	slider.min_value=20
	slider.max_value=1000
	slider.step=5
	slider.focus_mode=Control.FOCUS_NONE
	config.add_child(slider)
	slider.value_changed.connect(func(v:float):
		if not block_ui:
			speed=int(v)
			_speed_label()
			if selected not in [2,7]:metric.text="%03d  km/h" % speed
			_record_label())
	extra=choices(config,[])
	extra.item_selected.connect(_extra)
	_setup_roster_controls(cars)
	drop_side=choices(config,["G‘ildirak bilan tushish","Tom bilan tushish"])
	drop_side.item_selected.connect(func(i:int):roof_first=i==1;_setup())
	var masses:=choices(config,["Qo‘shimcha yuk   0 kg","Qo‘shimcha yuk   100 kg","Qo‘shimcha yuk   250 kg","Qo‘shimcha yuk   500 kg"])
	masses.item_selected.connect(func(i:int):payload=[0,100,250,500][i];_record_label())
	record=label(config,"",14,CYAN)
	record.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var start:=button(config,"▶   BOSHLASH     ·     ENTER",_run)
	start.add_theme_color_override("font_color",GOLD)
	button(config,"●   Boshlash va 9:16 yozish",_capture)
	button(config,"Shaharga qaytish",_quit)
	var note:=label(config,"W / S  Gaz va tormoz     A / D  Burilish\nC  Kamera   H  Yozuvlar   Space  Sekinlatish\nNatijalar taxminiy. Zavod sinovi emas.",13,DIM)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var credit:=label(config,"Automotive Two Post Lift · j_soundeffects\nfreesound.org/s/863975 · CC BY 4.0\ncreativecommons.org/licenses/by/4.0/\nOvoz qisqartirildi va qayta ishlandi.",12,DIM)
	credit.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	footer=HBoxContainer.new()
	root.add_child(footer)
	footer.add_theme_constant_override("separation",5)
	setup_btn=button(footer,"Sinovlar  Esc",_setup)
	button(footer,"Qayta  R",_run)
	cam_btn=button(footer,"Kamera  C",_camera)
	frame_btn=button(footer,"9:16  P",_frame)
	replay_btn=button(footer,"Takror  T",_replay)
	movie_btn=button(footer,"Video  V",_capture)
	csv_btn=button(footer,"CSV",_csv)
	button(footer,"HUD  H",_toggle_hud)
	button(footer,"Shaharga qaytish",_quit)
	banner=label(root,"",15,DIM)
	report=label(root,"",17,LIGHT)
	report.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	report.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	notice=label(root,"",15,GOLD)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	film=ColorRect.new()
	lens=ShaderMaterial.new()
	lens.shader=preload("res://lab/lens.gdshader")
	film.material=lens
	film.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.add_child(film)
	telemetry=CanvasLayer.new()
	var overlay:=telemetry
	view.add_child(overlay)
	vignette=TextureRect.new()
	var grad:=GradientTexture2D.new()
	grad.width=4
	grad.height=256
	grad.fill_to=Vector2(0,1)
	grad.gradient=Gradient.new()
	grad.gradient.offsets=PackedFloat32Array([0,0.10,0.24,0.71,0.91,1])
	grad.gradient.colors=PackedColorArray([Color("040b13bc"),Color("03102160"),Color("030b1600"),Color("030b1600"),Color("07101999"),Color("060c14df")])
	vignette.texture=grad
	vignette.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	overlay.add_child(vignette)
	highlight=ColorRect.new()
	highlight.color=GOLD
	overlay.add_child(highlight)
	gauge_bg=ColorRect.new()
	gauge_bg.color=Color("f4f8ff55")
	overlay.add_child(gauge_bg)
	gauge=ColorRect.new()
	gauge.color=GOLD
	overlay.add_child(gauge)
	badge=label(overlay,"",18,GOLD)
	metric=label(overlay,"",35,LIGHT)
	vehicle_text=label(overlay,"",20,LIGHT)
	readout=label(overlay,"",17,LIGHT)
	hint=label(overlay,"",18,GOLD)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func _layout() -> void:
	if not panel:return
	var size:=root.size
	var menu_on:=state==State.SETUP
	var vertical:=portrait or exporting
	var small:=size.x<800
	var margin:=12.0
	var width:=minf(350.0,size.x-margin*2)
	panel.position=Vector2(margin,margin)
	panel.size=Vector2(width,minf(594,size.y-margin*2))
	var left:=width+margin*2 if menu_on and not small else 0.0
	picture.position=Vector2(left,0)
	picture.size=Vector2(maxf(size.x-left,2),maxf(size.y-(0 if menu_on else 60),2))
	var w:=clampi(int(picture.size.x),720,1920)
	var h:=clampi(int(picture.size.y),405,1080)
	view.size=(export_size if exporting else Vector2i(720,1280)) if vertical else Vector2i(w,h)
	if shot_mode and not vertical and not menu_on: view.size=Vector2i(1152,648)
	if yard:yard.portrait=vertical
	var dim:=Vector2(view.size)
	vignette.size=dim
	film.size=dim
	for lbl in [badge,vehicle_text,metric,readout,hint]:
		lbl.add_theme_constant_override("outline_size",3)
		lbl.add_theme_color_override("font_outline_color",Color("070c1590"))
	badge.add_theme_font_size_override("font_size",23 if vertical else 16)
	vehicle_text.add_theme_font_size_override("font_size",26 if vertical else 21)
	metric.add_theme_font_size_override("font_size",49 if vertical else 37)
	readout.add_theme_font_size_override("font_size",22 if vertical else 17)
	hint.add_theme_font_size_override("font_size",22 if vertical else 16)
	badge.position=Vector2(46,100 if vertical else 24)
	highlight.position=badge.position+Vector2(-15,5)
	highlight.size=Vector2(4,61 if vertical else 45)
	vehicle_text.position=badge.position+Vector2(0,34 if vertical else 23)
	metric.position=Vector2(30,dim.y-(245 if vertical else 120))
	gauge_bg.position=metric.position+Vector2(1,70 if vertical else 56)
	gauge_bg.size=Vector2(510 if vertical else 322,3)
	gauge.position=gauge_bg.position
	readout.position=gauge.position+Vector2(0,11)
	hint.size=Vector2(265,28)
	hint.position=Vector2(dim.x-291,dim.y-(218 if vertical else 96))
	footer.visible=not menu_on and not exporting
	var scale_k:=minf(1.0,(size.x-12)/maxf(footer.get_combined_minimum_size().x,1.0))
	footer.scale=Vector2.ONE*scale_k
	footer.position=Vector2(maxf(5,(size.x-footer.get_combined_minimum_size().x*scale_k)*0.5),size.y-46)
	report.position=Vector2(8,size.y*0.22)
	report.size=Vector2(size.x-16,84)
	banner.position=Vector2(31,size.y-85)
	notice.position=Vector2(6,size.y-136)
	notice.size=Vector2(size.x-12,60)

func _setup_roster_controls(cars: Array) -> void:
	rail_panel=VBoxContainer.new()
	config.add_child(rail_panel)
	label(rail_panel,"QATOR TARKIBI",12,CYAN)
	var lead_caption:=label(rail_panel,"1-o‘rin: yuqoridagi avtomobil",13,DIM)
	lead_caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for slot in range(1,D.TRAIN_MAX_CARS):
		var row:=HBoxContainer.new()
		rail_panel.add_child(row)
		var index_label:=label(row,"%02d" % (slot+1),14,GOLD)
		index_label.custom_minimum_size.x=28.0
		var picker:=choices(row,["1-o‘rindagi model"]+cars)
		picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		picker.item_selected.connect(_set_rail_model.bind(slot))
		rail_slots.append(picker)
	compare_box=choices(config,["Bitta avtomobil","Ikki avtomobil · solishtirish"])
	compare_box.item_selected.connect(func(i:int):
		compare_enabled=i==1
		_setup())
	compare_panel=VBoxContainer.new()
	config.add_child(compare_panel)
	label(compare_panel,"B  /  IKKINCHI AVTOMOBIL",12,CYAN)
	compare_selector=choices(compare_panel,cars)
	compare_selector.item_selected.connect(func(i:int):
		compare_car=i
		_setup())
	compare_lock=CheckButton.new()
	compare_lock.text="Ikkalasiga bir xil tezlik"
	compare_lock.focus_mode=Control.FOCUS_NONE
	compare_panel.add_child(compare_lock)
	compare_lock.toggled.connect(func(enabled:bool):
		if block_ui:return
		compare_same=enabled
		compare_speed_row.visible=not enabled
		_speed_label()
		_record_label())
	compare_speed_row=VBoxContainer.new()
	compare_panel.add_child(compare_speed_row)
	compare_speed_title=label(compare_speed_row,"",15,LIGHT)
	compare_slider=HSlider.new()
	compare_slider.min_value=20.0
	compare_slider.max_value=1000.0
	compare_slider.step=1.0
	compare_slider.focus_mode=Control.FOCUS_NONE
	compare_speed_row.add_child(compare_slider)
	compare_slider.value_changed.connect(func(v:float):
		if block_ui:return
		compare_speed=int(v)
		_speed_label()
		_record_label())

func _set_rail_model(model_item: int, slot: int) -> void:
	rail_models[slot]=model_item-1
	_setup()

func _is_comparison() -> bool:
	return selected==1 and compare_enabled

func _first_speed(i:int) -> int:return D.DEFAULT[i]

## The tests this range has; the driven one has more of them.
func _tests() -> Array:return D.NAMES
func _hint(i:int) -> String:return D.HINT[i]

func _select(i:int) -> void:
	selected=i
	speed=_first_speed(i)
	_setup()

func _extra(i:int) -> void:
	match selected:
		1:
			padded=i==1
			pole=maxi(0,i-1)
		4: height_m=D.DROP_HEIGHTS[i]
		7: number=i+1
		17: world=i
		14,15: grip=[50,105,180,300][i]
	_setup()

func _speed_label() -> void:

	var name_ := "Lenta" if selected==2 else ("Poyezd" if selected==7 else "Boshlang‘ich tezlik")
	if _is_comparison():
		name_="A va B" if compare_same else "A  /  Tezlik"
	speed_title.text=name_+"   %d km/soat" % speed
	compare_speed_title.text="B  /  Tezlik   %d km/soat" % compare_speed

func _record_label() -> void:
	last_key="%d_%d_%d_%d_%d_%d_%d_%d" % [selected,car,speed,payload,height_m if selected==4 else 0,world if selected==17 else 1,number if selected==7 else 0,grip if selected in [14,15] else 0]
	if selected==4:last_key+="_roof" if roof_first else "_wheels"

	if _is_comparison():
		last_key+="_pair_%d_%d" % [compare_car,speed if compare_same else compare_speed]
	else:
		if selected==1 and pole>0:last_key+="_post%d"%pole
		if selected==1 and padded:last_key+="_pad"
	if selected==7:
		var models:=PackedStringArray()
		var mixed:=false
		for i in range(1,number):
			var model:=rail_models[i] if rail_models[i]>=0 else car
			models.append(str(model))
			mixed=mixed or model!=car
		if mixed:last_key+="_row_"+",".join(models)
	var value:String=str(board.get_value("records",last_key,"—"))
	record.text="Shaxsiy rekord    "+value

func _reset_sim() -> void:
	d=D.new(selected,car,speed,height_m,world,number)

	d.inverted=selected==4 and roof_first
	d.mass+=payload
	var compare:=_is_comparison()
	d.padded=selected==1 and padded and not compare
	if selected==1:d.configure_post(0 if compare else pole)
	if selected==7:d.configure_rail(rail_models)
	comparison_d=null
	if compare:
		comparison_d=D.new(1,compare_car,speed if compare_same else compare_speed)
		comparison_d.mass+=payload
		comparison_d.configure_post(0)
	if selected in [14,15]:d.mu=grip/1000.0
	if yard:yard.free()
	yard=Yard.new()
	view.add_child(yard)
	yard.build(d,compare_car if comparison_d!=null else -1)
	yard.camera_mode=camera
	yard.portrait=portrait
	history.clear()
	history.append(_snapshot())
	cursor=0
	carry=0
	manual_slow=false
	audio.stop()

func _snapshot() -> Dictionary:
	var frame:=d.sample()
	if comparison_d!=null:
		frame["comparison"]=comparison_d.sample()
	return frame

func _setup() -> void:
	if exporting:return
	state=State.SETUP
	telemetry.visible=true
	panel.visible=true
	report.text=""
	notice.text=""
	banner.text=""
	auto_record=false
	camera=0
	portrait=false
	block_ui=true
	mode_box.select(selected)
	vehicle_box.select(car)
	vehicle_title.text=("1-O‘RIN  /  AVTOMOBIL" if selected==7 else ("A  /  AVTOMOBIL" if _is_comparison() else "AVTOMOBIL   /   %d MODEL" % D.CARS.size()))
	rail_panel.visible=selected==7
	for i in rail_slots.size():
		(rail_slots[i].get_parent() as Control).visible=i+1<number
		rail_slots[i].select(rail_models[i+1]+1)
	compare_box.visible=selected==1
	compare_box.select(1 if compare_enabled else 0)
	compare_panel.visible=_is_comparison()
	compare_selector.select(compare_car)
	compare_lock.button_pressed=compare_same
	compare_speed_row.visible=not compare_same
	compare_slider.value=compare_speed
	info.text=("%s  ·  %.2f m  ·  %.2f m baza\n"%[{"ds8":"Dizel","ev":"Elektr"}.get(D.ENGINES[car],"Benzin"),D.CARS[car][4],D.CARS[car][3]])+_hint(selected)+("   B — kabina" if selected==7 else "")
	slider.step=1 if selected==1 else 5
	slider.max_value=500 if selected==7 else (35 if selected==6 else 1000)
	speed=mini(speed,int(slider.max_value))
	slider.value=speed
	slider.visible=selected not in [3,4,11]
	speed_title.visible=slider.visible
	_speed_label()
	extra.clear()
	drop_side.visible=selected==4
	drop_side.select(1 if roof_first else 0)
	extra.visible=selected in [1,4,7,14,15,17] and not _is_comparison()
	if selected==1:
		extra.add_item("Qattiq beton")
		extra.add_item("Zarba yutuvchi to‘siq   ·   80 sm")
		for side in ["markaz","−45 sm","+45 sm"]:extra.add_item("Po‘lat ustun   ·   "+side)
		extra.add_item("40% ofset   ·   eziluvchi to‘siq")
		extra.select(pole+1 if pole>0 else (1 if padded else 0))
	if selected==4:
		for v in D.DROP_HEIGHTS:extra.add_item("Balandlik   %d m"%v)
		extra.select(D.DROP_HEIGHTS.find(height_m))
	if selected==7:
		for i in 10:extra.add_item("Mashinalar   %d"%(i+1))
		extra.select(number-1)
	if selected==17:
		for name_ in D.WORLDS:extra.add_item(name_)
		extra.select(world)
	if selected in [14,15]:
		for value in [50,105,180,300]:extra.add_item("Ilashish koeffitsiyenti   %.3f"%(value/1000.0))
		extra.select([50,105,180,300].find(grip))
	block_ui=false
	_record_label()
	_reset_sim()
	_layout()
	_draw_frame(history[0],true)

func _run() -> void:
	if exporting:return
	state=State.LIVE
	panel.visible=false
	notice.text=""
	report.text=""
	banner.text="W / S   Gaz va tormoz      A / D   Burilish      Space   Sekinlashtirish"
	_record_label()
	board.set_value("setup","test",selected)
	board.set_value("setup","car",car)
	board.set_value("setup",count_key,number)
	board.set_value("setup","rail_models",rail_models)
	board.set_value("setup","compare_enabled",compare_enabled)
	board.set_value("setup","compare_car",compare_car)
	board.set_value("setup","compare_same",compare_same)
	board.set_value("setup","compare_speed",compare_speed)
	board.save(SAVE)
	_reset_sim()
	_layout()
	_draw_frame(history[0])

func _finish() -> void:
	state=State.FINISHED
	audio.stop()
	var high:float=float(board.get_value("values",last_key,-1.0))
	var lower:=selected==15
	var eligible:=not lower or d.status=="To‘xtadi"
	if eligible and (high<0 or (d.result<high if lower else d.result>high)):
		board.set_value("values",last_key,d.result)
		board.set_value("records",last_key,"%.1f %s" % [d.result,d.unit])
		board.save(SAVE)
	_record_label()
	report.text="%s   ·   %.1f %s   ·   %s\nEng katta kuch %.1f kN   /   Ezilish energiyasi %.1f kJ" % [d.status,d.result,d.unit,record.text,d.max_force/1000.0,d.absorbed/1000.0]
	banner.text="T   Qayta ko‘rish      C   Rakurs      V   9:16 video      R   Qayta sinash"
	if selected==4:
		report.text+="\n%s  %.0f mm    /    Qaytish %.1f kJ"%["Tom" if d.inverted else "Taglik",(d.crush.y+d.bottom_crush)*1000,d.return_energy/1000]
	if d.pole>0 and d.solver:
		var profile:=d.profile()
		report.text+="\n−45 / 0 / +45 sm     %.0f / %.0f / %.0f mm"%[profile[2]*1000,profile[4]*1000,profile[6]*1000]
	if d.padded or d.pole==4:
		report.text+="\nTo‘siq  %.0f mm  /  %.1f kJ     Kuzov  %.0f mm"%[d.pad_x*1000,d.pad_j/1000,d.crush.x*1000]
	if selected==1 and d.contact_ticks>0:
		report.text+="\nKontakt %.1f ms    /    Impuls %.2f kN·s"%[1000.0*d.contact_ticks/(D.HZ*D.SUB),d.contact_impulse/1000.0]
	if comparison_d!=null:
		report.text="%s   %.0f mm     /     %s   %.0f mm\nDoimiy ezilish · ikki alohida beton to‘siq sinovi" % [
			D.CARS[car][0],d.crush.x*1000.0,D.CARS[compare_car][0],comparison_d.crush.x*1000.0]
	if d.unmodelled_j>1.0:
		notice.text="Ezilish chegarasi oshdi. Modelga sig‘magan energiya   %.1f kJ"%(d.unmodelled_j/1000.0)
	if auto_record:
		auto_record=false
		_export.call_deferred()

func _draw_frame(s:Dictionary, preview:=false) -> void:
	yard.show_sample(s,preview)
	var travel:=Vector2.ZERO
	if camera==0 and not preview and s.slow<=0 and state!=State.FINISHED:
		var motion:Vector3=yard.cam.global_transform.basis.inverse()*s.v
		travel=Vector2(motion.x,-motion.y).limit_length(84.0)*0.00022
	lens.set_shader_parameter("smear",travel)
	lens.set_shader_parameter("focus",1.0 if camera==0 else 0.0)
	badge.text="QIROL   /   TEST     %02d" % (selected+1)
	var level:float=s.speed/maxf(speed,1)
	if selected==3:level=(s.d.y-s.spring)/(d.roof*0.77)
	if selected==7:level=s.mover_v*3.6/maxf(1,speed)
	if selected in [4,11]:level=s.speed/300.0
	gauge.size=Vector2(gauge_bg.size.x*clampf(level,0,1),gauge_bg.size.y)
	gauge.color=Color("ff7247") if s.slow>0 else GOLD
	vehicle_text.text=D.CARS[car][0]+"    ·    "+D.NAMES[selected]
	metric.text="%03d  km/h" % roundi(s.speed)
	readout.text="%.2f s    /    %.1f %s    /    %.0f kJ" % [s.t,s.result,s.unit,s.energy*0.001]
	hint.text="0.22×     SEKIN" if s.slow>0 else ("TAKROR" if state==State.REPLAY else "")
	if selected==1 and s.get("contact_t",-1.0)>=0.0:
		# High-speed camera style time code from first contact, and the
		# parts that have failed so far, in the order they went.
		var since:float=s.t-s.contact_t
		var lines:=[]
		var order:=[]
		var parts:Dictionary=s.get("parts",{})
		for key in parts:
			if key == "airbag" and s.mode == 1 and s.car == 0:continue
			order.append([float(parts[key].time),key])
		order.sort()
		for item in order:
			if item[0]>s.t:continue
			lines.append("%3.0f ms   %s"%[(item[0]-s.contact_t)*1000.0,PART_NAMES.get(item[1],item[1])])
		hint.text="T + %.3f s%s\n%s"%[since,"     0.22× sekin" if s.slow>0 else "","\n".join(lines.slice(maxi(0,lines.size()-4)))]
	if selected==2:readout.text="%.2f s    /    %.0f ayl/min    /    %.1f kN" % [s.t,s.rpm,s.force/1000.0]
	if selected==1 and s.hits>0:readout.text="Zarba  %.1f km/h    /    %.0f mm    /    %.0f kJ"%[s.result,s.d.x*1000.0,s.work/1000.0]
	if selected==1 and s.post>0:
		vehicle_text.text=D.CARS[car][0]+("   ·   40% ofset to‘siq" if s.post==4 else "   ·   Po‘lat ustun   "+["","0","−45","+45"][s.post]+" sm")
	if selected==1 and (s.padded or s.post==4):
		if s.padded:vehicle_text.text=D.CARS[car][0]+"   ·   Zarba yutuvchi to‘siq"
		readout.text="To‘siq %.0f mm   /   Kuzov %.0f mm   /   %.1f kJ"%[s.pad_x*1000.0,s.d.x*1000.0,(s.work+s.pad_j)*0.001]
	if selected==3:metric.text="%.1f  kN" % (s.force/1000.0)
	if selected==3:readout.text="Osma %.0f mm   /   Kuzov %.0f mm   /   %.1f kJ" % [-s.spring*1000.0,s.d.y*1000.0,(s.work+s.spring_J+s.damper_J)*0.001]
	if selected==7:
		metric.text="Poyezd   %03d km/h" % roundi(s.mover_v*3.6)
		vehicle_text.text="Poyezd   /   %d avtomobil" % number
		readout.text="%d / %d   ·   %.0f kJ" % [s.broken,number,s.work/1000.0]
	if selected==4:
		vehicle_text.text="%s  ·  %d m  ·  %s"%[D.CARS[car][0],height_m,"Tom" if s.inverted else "G‘ildirak"]
	if selected==4 and s.hits>0:
		metric.text="%.1f km/h"%[s.drop_speed*3.6]
		readout.text="%s %.0f mm   /   %.0f kJ   /   %.0f kN"%["Tom" if s.inverted else "Taglik",(s.d.y+s.floor_d)*1000,s.work/1000,s.max_force/1000]
	elif selected==4:readout.text="%.2f s    /    %.1f m    /    %.0f kJ" % [s.t,s.p.y,s.energy*0.001]
	if s.get("cage_broken",0)>0:readout.text+="    /    karkas: %d bog‘lam uzildi"%s.cage_broken
	if s.has("comparison"):
		var other:Dictionary=s.comparison
		vehicle_text.text="A  %s   /   B  %s" % [D.CARS[car][0],D.CARS[other.car][0]]
		metric.text="A %d   /   B %d km/h" % [roundi(s.result if s.hits>0 else s.speed),roundi(other.result if other.hits>0 else other.speed)]
		readout.text="Ezilish  A %.0f mm    B %.0f mm" % [s.d.x*1000.0,other.d.x*1000.0]
		hint.text="IKKI ALOHIDA YO‘LAK"
	cam_btn.text=("Kabina" if camera==5 else CAMS[camera])+"  C"
	frame_btn.text="16:9  P" if portrait else "9:16  P"
	replay_btn.disabled=history.size()<3 or state==State.LIVE
	csv_btn.disabled=history.size()<3
	movie_btn.text="●  REC" if auto_record else "Video  V"
	if not exporting:
		if not shot_mode and state in [State.LIVE,State.REPLAY]:audio.live(s)

func _toggle_hud() -> void:
	if exporting:return
	telemetry.visible=not telemetry.visible
	if not telemetry.visible:
		banner.text="H   Yozuvlarni ko‘rsatish"
	else:
		banner.text="C   Kamera      P   Format      H   Yozuvlar"

func _camera() -> void:
	if exporting:return
	camera=(camera+1)%(6 if selected==7 else CAMS.size())
	yard.camera_mode=camera
	_layout()
	_draw_frame(history[cursor],state==State.SETUP)

func _frame() -> void:
	if exporting:return
	portrait=not portrait
	_layout()
	_draw_frame(history[cursor],state==State.SETUP)

func _replay() -> void:
	if history.size()<3 or state==State.LIVE or exporting:return
	audio.stop()
	state=State.REPLAY
	cursor=0
	carry=0
	report.text=""
	notice.text=""
	_draw_frame(history[0])

func _process(dt:float) -> void:
	if shot_mode or exporting or not yard or state==State.SETUP:return
	if state==State.FINISHED:return
	carry+=minf(dt,0.2)*60*(0.25 if manual_slow else 1.0)
	var gas:=float(Input.is_physical_key_pressed(KEY_W))
	var turn:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	var brake:=Input.is_physical_key_pressed(KEY_S)
	while carry>=1.0:
		carry-=1.0
		if state==State.LIVE:

			if comparison_d!=null:
				# Same clock and inputs on two separate rigid-barrier trials.
				# Space still changes replay playback, not either trajectory.
				d.step(0.0,0.0,false,false)
				comparison_d.step(0.0,0.0,false,false)
			else:
				d.step(gas,turn,brake)
			history.append(_snapshot())
			cursor=history.size()-1
			if d.done and (comparison_d==null or comparison_d.done):
				_finish()
				break
		else:
			cursor+=1
			if cursor>=history.size()-1:
				state=State.FINISHED
				audio.stop()
				break
	_draw_frame(history[cursor])

func _input(e:InputEvent) -> void:
	if shot_mode or not yard:return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT and not exporting:
		camera=4
		yard.camera_mode=4
		yard.orbit+=e.relative.x*0.009
		_draw_frame(history[cursor],state==State.SETUP)
	if e is InputEventMouseButton and e.pressed and state!=State.SETUP and not exporting:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			yard.zoom=clampf(yard.zoom+(0.09 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -0.09),0.6,2.7)
			_draw_frame(history[cursor])
	if not e is InputEventKey or not e.pressed or e.echo:return
	get_viewport().set_input_as_handled()
	var key:int=e.keycode
	if exporting:
		if key==KEY_ESCAPE:cancel=true
		return
	match key:
		KEY_ESCAPE:
			if state==State.SETUP:_quit()
			else:_setup()
		KEY_ENTER,KEY_KP_ENTER,KEY_R:_run()
		KEY_SPACE: manual_slow=not manual_slow
		KEY_C:_camera()
		KEY_B:
			if selected==7:
				camera=5 if camera!=5 else 0
				yard.camera_mode=camera
				_layout()
				_draw_frame(history[cursor],state==State.SETUP)
		KEY_H:_toggle_hud()
		KEY_F:film.visible=not film.visible
		KEY_P:_frame()
		KEY_T:_replay()
		KEY_V:_capture()
		KEY_LEFT,KEY_RIGHT:
			if state in [State.FINISHED,State.REPLAY]:
				state=State.FINISHED
				audio.stop()
				cursor=clampi(cursor+(1 if key==KEY_RIGHT else -1),0,history.size()-1)
				report.text=""
				_draw_frame(history[cursor])

func _directory() -> String:
	var dir:=OS.get_system_dir(OS.SYSTEM_DIR_MOVIES).path_join("Qirol Test")
	if not export_dir.is_empty(): dir=export_dir
	if DirAccess.make_dir_recursive_absolute(dir)!=OK:
		dir=ProjectSettings.globalize_path("user://Qirol Test")
		DirAccess.make_dir_recursive_absolute(dir)
	return dir

func _path(ext:String) -> String:
	return _directory().path_join("Qirol-%02d-%s-%d.%s"%[selected+1,Time.get_datetime_string_from_system().replace(":","-"),Time.get_ticks_msec(),ext])

func _csv() -> void:
	if exporting:return
	var path:=_path("csv")
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:
		notice.text="Fayl ochilmadi"
		return
	f.store_line("test,car,mass_kg,gravity_m_s2,mu,sim_s,video_s,x_m,y_m,z_m,vx_m_s,vy_m_s,vz_m_s,speed_kmh,kinetic_J,crush_J,front_m,roof_m,side_m,force_N,pulse_g,hits,broken,front_excess_J,target_kmh,payload_kg,belt_m_s,wheel_rpm,train_m_s,press_height_m,drop_m,train_count,result,unit,rail_crush_m,pad_m,pad_J,drop_side,underbody_m,rebound_J,post_z_m,front_z_minus90_to_plus90_m,loading_s,equilibrium_residual_N,suspension_m,damper_N,spring_J,damper_J,train_models,comparison_car,comparison_target_kmh,comparison_crush_mm")
	var train_ids:=PackedStringArray()
	if selected==7:
		for i in number:train_ids.append(D.CARS[d.rail_car(i)][1])
	for s in history:
		var other:Dictionary=s.get("comparison",{})
		f.store_csv_line(PackedStringArray([
			str(selected+1),D.CARS[car][1],str(d.mass),str(d.gravity),str(d.mu),
			str(s.t),str(s.real_t),str(s.p.x),str(s.p.y),str(s.p.z),
			str(s.v.x),str(s.v.y),str(s.v.z),str(s.speed),str(s.energy),str(s.work),
			str(s.d.x),str(s.d.y),str(s.d.z),str(s.force),str(s.g),str(s.hits),str(s.broken),str(s.unmodelled),
			str(speed) if selected not in [3,4,11] else "",str(payload),str(s.belt) if selected==2 else "",
			str(s.rpm) if selected==2 else "",str(s.mover_v) if selected==7 else "",str(s.machine) if selected==3 else "",
			str(height_m) if selected==4 else "",str(number) if selected==7 else "",str(s.result),s.unit,JSON.stringify(Array(s.rail_depth)) if selected==7 else "",str(s.pad_x),str(s.pad_j),("roof" if s.inverted else "wheels") if selected==4 else "",str(s.floor_d),str(s.return_j),str(d.pole_z()) if s.post>0 else "",JSON.stringify(Array(s.depths)) if s.post>0 else "",str(s.load_s),str(s.eq_N),str(-s.spring) if selected==3 else "",str(s.damper_N),str(s.spring_J),str(s.damper_J),
			JSON.stringify(Array(train_ids)) if selected==7 else "",str(D.CARS[other.car][1]) if not other.is_empty() else "",
			str(speed if compare_same else compare_speed) if not other.is_empty() else "",str(other.d.x*1000.0) if not other.is_empty() else ""]))
	f.close()
	notice.text="CSV   ·   "+path
	if selected==1 and d.contact_ticks>0 and not shot_mode:
		var trace:=FileAccess.open(path.get_basename()+"-360Hz.csv",FileAccess.WRITE)
		if trace:
			d.write_trace(trace)
			trace.close()
			notice.text+="   + 360 Hz"
		else:notice.text+="   ·   360 Hz fayli yozilmadi"

func _capture() -> void:
	if exporting:return
	if state==State.SETUP:
		portrait=true
		auto_record=true
		_run()
	elif state==State.LIVE:
		auto_record=not auto_record
		if auto_record and not portrait:_frame()
		notice.text="Sinov tugagach video saqlanadi" if auto_record else ""
	else:_export()

func _export() -> void:
	if exporting or history.size()<3:return
	writer=Movie.new()
	var path:=_path("avi")
	if not writer.start(path,export_size.x,export_size.y):
		notice.text="Videoni yozib bo‘lmadi"
		return
	exporting=true
	cancel=false
	state=State.EXPORT
	audio.stop()
	report.text=""
	banner.text=""
	_layout()
	for i in range(0,history.size(),2):
		_draw_frame(history[i])
		notice.text="Video   %d%%    /    Esc  Bekor qilish" % int(100.0*i/history.size())
		await RenderingServer.frame_post_draw
		if cancel or not writer.append(view.get_texture().get_image(),history[i]):
			cancel=true
			break
	var ok:=writer.finish() and not cancel
	writer=null
	if not ok:DirAccess.remove_absolute(path)
	exporting=false
	state=State.FINISHED
	_layout()
	cursor=history.size()-1
	_draw_frame(history[cursor])
	notice.text=("Video saqlandi   ·   "+path) if ok else "Video saqlanmadi"

func _quit() -> void:
	if exporting:return
	audio.stop()
	leave.emit()
	queue_free()
