extends PanelContainer
## Native setup wizard for the live test range. Cards drive the existing solver options.
const D = preload("res://lab/dynamics.gd")
const Profile = preload("res://lab/live_profile.gd")
const ACCENT = Color("78ded2")
const GOLD = Color("ffc25e")
const PALE = Color("f0f5fc")
const MUTED = Color("a9b9cb")
var lab
var body:VBoxContainer
var header:Label
var page_title:Label
var page_hint:Label
var grid:GridContainer
var scroller:ScrollContainer
var footer:HBoxContainer
var step:=0
var slot:=0
var search:LineEdit
var cards:Array[Button]=[]
var textures:Dictionary={}
var next:Button
var status:Label
var slots:OptionButton

func style(bg:Color,border:Color,r:=12)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(10)
	return s

func text(p:Node,value:String,sz:=16,tint:=PALE)->Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",sz)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l

func action(p:Node,value:String,callback:Callable,accent:=false)->Button:
	var b:=Button.new()
	b.text=value
	b.custom_minimum_size=Vector2(126,45)
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_stylebox_override("normal",style(Color("16463f") if accent else Color("202f43"),ACCENT if accent else Color("41536a")))
	b.add_theme_stylebox_override("hover",style(Color("28566a"),ACCENT))
	b.add_theme_stylebox_override("pressed",style(Color("1c574e"),GOLD))
	p.add_child(b)
	b.pressed.connect(callback)
	return b

func mode_name(i:int)->String:
	return "Balandlikdan tashlash" if i==4 else lab._tests()[i]

func build(owner_lab)->void:
	lab=owner_lab
	add_theme_stylebox_override("panel",style(Color("101a29"),Color("273d54"),0))
	mouse_filter=Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()
	resized.connect(_columns)

func open()->void:
	step=0
	slot=0
	show()
	refresh()

func go_back()->void:
	if step>0:
		step-=1
		refresh()
	else:lab._quit()

func refresh()->void:
	for n in get_children():remove_child(n);n.queue_free()
	cards.clear()
	slots=null
	var m:=MarginContainer.new()
	m.add_theme_constant_override("margin_left",22)
	m.add_theme_constant_override("margin_right",22)
	m.add_theme_constant_override("margin_top",14)
	m.add_theme_constant_override("margin_bottom",14)
	add_child(m)
	body=VBoxContainer.new()
	body.add_theme_constant_override("separation",9)
	m.add_child(body)
	var top:=HBoxContainer.new()
	body.add_child(top)
	text(top,"QIROL   /   AVTOPOLIGON",19,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header=text(top,["● 01 SINOV   /   02 AVTO   /   03 SOZLASH","01 SINOV   /   ● 02 AVTO   /   03 SOZLASH","01 SINOV   /   02 AVTO   /   ● 03 SOZLASH"][step],14,ACCENT)
	var rule:=HSeparator.new()
	body.add_child(rule)
	page_title=text(body,["Sinovni tanlang","Avtomobilni tanlang","Sinovni sozlang"][step],28)
	page_hint=text(body,["Rasmli kartani bosing. 20 ta jonli fizika sinovi. Tasvirlar — sinov illyustratsiyalari.","Avtomobil kartasini bosing. Rasmlar — o‘yindagi modellar.","Qiymatlarni kiriting va boshlang. Sinov o‘yin ichida hisoblanadi."][step],14,MUTED)
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",10)
	body.add_child(bar)
	if step==0:
		text(bar,"20 TA SINOV   •   "+mode_name(lab.selected),16,ACCENT)
	elif step==1:
		vehicle_bar(bar)
	else:
		var what:=text(bar,"%s   •   %s"%[mode_name(lab.selected),"Bellashuv: "+", ".join(lab.contest.chosen.map(func(i):return D.CARS[i][0])) if lab.picking and lab.contest.chosen.size()>1 else D.CARS[lab.car][0]],19,ACCENT)
		what.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		what.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller=ScrollContainer.new()
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroller)
	if step<2:
		grid=GridContainer.new()
		grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",10)
		scroller.add_child(grid)
		fill_grid("")
	else:settings()
	footer=HBoxContainer.new()
	body.add_child(footer)
	action(footer,"←  Ortga" if step else "←  Shaharga",go_back)
	status=text(footer,"",15,MUTED)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	next=action(footer,"Boshlash   ▶" if step==2 else "Davom etish   →",advance,true)
	update_status()
	_columns()

func _columns()->void:
	if is_instance_valid(grid) and step<2:
		grid.columns=clampi(int(maxf(size.x-44,240)/225.0),1,5)

func vehicle_bar(bar:HBoxContainer)->void:
	if lab.selected==1:
		var pair:=CheckButton.new()
		pair.text="Ikki mashinani solishtirish"
		pair.button_pressed=lab.compare_enabled
		bar.add_child(pair)
		pair.toggled.connect(func(v):lab.compare_enabled=v;slot=0;refresh())
		if lab.compare_enabled:
			slot_picker(bar,2)
	elif lab.selected==7:
		text(bar,"Mashinalar soni",15,MUTED)
		var count:=SpinBox.new()
		count.min_value=1
		count.max_value=10
		count.value=lab.number
		bar.add_child(count)
		count.value_changed.connect(func(v):lab.number=int(v);slot=mini(slot,lab.number-1);refresh())
		slot_picker(bar,lab.number)
	if not (lab.selected==1 and lab.compare_enabled):
		var many:=CheckButton.new()
		many.text="Bellashuv · bir nechta mashina navbat bilan"
		many.button_pressed=lab.picking
		bar.add_child(many)
		many.toggled.connect(func(v):
			lab.picking=v
			if v and lab.contest.chosen.is_empty():lab.contest.chosen.append(lab.car)
			refresh())
	search=LineEdit.new()
	search.placeholder_text="Model qidirish…"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(search)
	search.text_changed.connect(fill_grid)

func slot_picker(bar:HBoxContainer,count:int)->void:
	var picker:=OptionButton.new()
	slots=picker
	for i in count:
		var id:int=lab.car if i==0 else (lab.compare_car if lab.selected==1 else (lab.rail_models[i] if lab.rail_models[i]>=0 else lab.car))
		picker.add_item("%d · %s"%[i+1,D.CARS[id][0]])
	picker.select(slot)
	bar.add_child(picker)
	picker.item_selected.connect(func(i):slot=i;refresh())

func active_car()->int:
	if slot==0:return lab.car
	if lab.selected==1:return lab.compare_car
	return lab.rail_models[slot] if lab.rail_models[slot]>=0 else lab.car

func choose(i:int)->void:
	if step==1 and lab.picking and not (lab.selected==1 and lab.compare_enabled):
		var all:Array=lab.contest.chosen
		if all.has(i):all.erase(i)
		elif all.size()<lab.Contest.MOST:all.append(i)
		if not all.is_empty():lab.car=int(all[0])
		for b in cards:card_style(b,all.has(int(b.get_meta("id"))))
		update_status()
	elif step==0:
		if lab.selected!=i:
			lab.selected=i
			lab.speed=lab._first_speed(i)
		step=1
		slot=0
		refresh()
	else:
		if slot==0:lab.car=i
		elif lab.selected==1:lab.compare_car=i
		else:lab.rail_models[slot]=i
		# Keep the scroll position and search results while selecting.
		for b in cards:card_style(b,int(b.get_meta("id"))==active_car())
		if is_instance_valid(slots) and (lab.selected==7 or (lab.selected==1 and lab.compare_enabled)):
			for k in slots.item_count:
				var id:int=lab.car if k==0 else (lab.compare_car if lab.selected==1 else (lab.rail_models[k] if lab.rail_models[k]>=0 else lab.car))
				slots.set_item_text(k,"%d · %s"%[k+1,D.CARS[id][0]])
		update_status()

func fill_grid(query:String)->void:
	for n in grid.get_children():grid.remove_child(n);n.queue_free()
	cards.clear()
	var count:int=lab._tests().size() if step==0 else D.CARS.size()
	for i in count:
		var title:String=mode_name(i) if step==0 else D.CARS[i][0]
		if not query.is_empty() and not title.to_lower().contains(query.to_lower()):continue
		var subtitle:String=("Lokomotiv bilan bevosita kuchli zarbalar" if i==7 else ("Plita, ulkan bolg‘a, ikki maydalagich" if i==19 else D.HINT[i])) if step==0 else "%d kg   ·   %.2f m"%[D.CARS[i][2],D.CARS[i][4]]
		var b:=Button.new()
		b.set_meta("id",i)
		b.custom_minimum_size=Vector2(174,155)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.tooltip_text=subtitle if step==0 else subtitle+"  ·  "+Profile.label(i)+" (taxminiy konstruksiya)"
		grid.add_child(b)
		cards.append(b)
		var margin:=MarginContainer.new()
		margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
		for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,8)
		b.add_child(margin)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var col:=VBoxContainer.new()
		col.add_theme_constant_override("separation",4)
		col.mouse_filter=Control.MOUSE_FILTER_IGNORE
		margin.add_child(col)
		var img:=TextureRect.new()
		img.custom_minimum_size=Vector2(0,83)
		img.size_flags_vertical=Control.SIZE_EXPAND_FILL
		img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.texture=illustration(i,step==1)
		img.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(img)
		var title_l:=text(col,title,16,PALE)
		title_l.clip_text=true
		var sub:=text(col,subtitle,12,MUTED)
		sub.clip_text=true
		card_style(b,lab.contest.chosen.has(i) if step==1 and lab.picking and not (lab.selected==1 and lab.compare_enabled) else i==(lab.selected if step==0 else active_car()))
		b.pressed.connect(choose.bind(i))

func card_style(b:Button,on:bool)->void:
	b.add_theme_stylebox_override("normal",style(Color("173c3d") if on else Color("19293c"),ACCENT if on else Color("364e68")))
	b.add_theme_stylebox_override("hover",style(Color("28475a"),ACCENT))
	b.add_theme_stylebox_override("pressed",style(Color("205553"),GOLD))
	b.add_theme_stylebox_override("focus",style(Color("25475a88"),GOLD))

func update_status()->void:
	if not is_instance_valid(status):return
	status.text=("%s tanlandi"%D.CARS[active_car()][0] if step==1 else mode_name(lab.selected))
	if step==1 and lab.selected==1 and lab.compare_enabled:status.text="A: %s  /  B: %s"%[D.CARS[lab.car][0],D.CARS[lab.compare_car][0]]
	if step>0 and lab.picking and not (lab.selected==1 and lab.compare_enabled):
		status.text="Bellashuv: %d ta mashina (2 dan %d tagacha)   ·   %s"%[lab.contest.chosen.size(),lab.Contest.MOST,lab.Contest.JUDGED[lab.selected]]
	elif step==1 and lab.selected==7:status.text="%d ta avtomobil • belgilang"%lab.number

func advance()->void:
	if step<2:
		step+=1
		refresh()
	else:
		hide()
		lab.launch_from_cards()

func setting_box(p:Node,title:String,description:String)->HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	p.add_child(row)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(col)
	text(col,title,18)
	var desc:=text(col,description,13,MUTED)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return row

func number_setting(p:Node,title:String,desc:String,val:int,lo:int,hi:int,suffix:String,changed:Callable)->void:
	var row:=setting_box(p,title,desc)
	var spin:=SpinBox.new()
	spin.min_value=lo
	spin.max_value=hi
	spin.step=1
	spin.suffix=suffix
	spin.value=clampi(val,lo,hi)
	spin.custom_minimum_size=Vector2(144,42)
	row.add_child(spin)
	spin.value_changed.connect(func(v):changed.call(int(v)))
	var slider:=HSlider.new()
	slider.min_value=lo
	slider.max_value=hi
	slider.step=1
	slider.value=spin.value
	slider.custom_minimum_size=Vector2(140,42)
	row.add_child(slider)
	slider.value_changed.connect(func(v):spin.value=v)
	spin.value_changed.connect(func(v):slider.set_value_no_signal(v))

func options(p:Node,title:String,desc:String,items:Array,chosen:int,changed:Callable)->void:
	var row:=setting_box(p,title,desc)
	var o:=OptionButton.new()
	for item in items:o.add_item(str(item))
	o.select(chosen)
	o.custom_minimum_size=Vector2(246,42)
	row.add_child(o)
	o.item_selected.connect(changed)

func settings()->void:
	var p:=VBoxContainer.new()
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.add_theme_constant_override("separation",14)
	scroller.add_child(p)
	var intro:=text(p,lab.HINTS[lab.selected]+(" Natija: lokomotiv bilan bevosita kuchli zarbasi qayd etilgan mashinalar soni." if lab.selected==7 else ""),17,PALE)
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var m:int=lab.selected
	var structure:="Konstruksiya (taxminiy): "+Profile.label(lab.car)
	if m==1 and lab.compare_enabled:structure="A: "+Profile.label(lab.car)+"   ·   B: "+Profile.label(lab.compare_car)+" (taxminiy)"
	text(p,structure,14,ACCENT)
	if m==4:
		options(p,"Tushirish usuli","Kran yoki baland yo‘ldan haydash.",["Haydab sakrash","Kran · g‘ildiraklar","Kran · tom"],lab.fall,func(i):lab.fall=i;refresh())
		number_setting(p,"Balandlik","Aniq metrni yozing. 1–500 m.",lab.height_m,1,500,"m",func(v):lab.height_m=v)
	if m!=3 and not (m==4 and lab.fall>0):
		var max_speed:=300 if m in [7,10,16] else (60 if m==6 else (400 if m==4 else 1000))
		lab.speed=clampi(lab.speed,20,max_speed)
		number_setting(p,"Tezlik" if m!=19 else "Plita tezligi","W / S orqali boshqarish." if m!=19 else "Plita mashinani shu tezlikda uchiradi. Yo‘lda Z / X bilan o‘zgaradi.",lab.speed,20,max_speed,"km/soat",func(v):lab.speed=v)
	if m==1 and not lab.compare_enabled:
		options(p,"To‘siq turi","Zarba yo‘li va materiali.",["Qattiq beton","Zarba yutuvchi","Ustun · markaz","Ustun · chap","Ustun · o‘ng","40% ofset"],lab.pole+1 if lab.pole>0 else int(lab.padded),func(i):lab.padded=i==1;lab.pole=maxi(0,i-1))
	if m in [14,15]:
		options(p,"Muzdagi ilashish","Koeffitsiyent — kichik son sirpanchiqroq.",["0.050","0.105","0.180","0.300"],maxi(0,[50,105,180,300].find(lab.grip)),func(i):lab.grip=[50,105,180,300][i])
	if m==19:
		options(p,"Yo‘ldagi to‘siqlar","Yo‘lda mashinani nima kutadi.",lab.COURSES,lab.course,func(i):lab.course=i)
	if m==17:
		options(p,"Gravitatsiya","Sayyorani tanlang.",D.WORLDS,lab.world,func(i):lab.world=i)
	options(p,"Qo‘shimcha yuk","Har ikkala avtomobil uchun bir xil qo‘shimcha massa." if lab.compare_enabled and m==1 else "Avtomobilga yuklangan massa.",["0 kg","100 kg","250 kg","500 kg"],maxi(0,[0,100,250,500].find(lab.payload)),func(i):lab.payload=[0,100,250,500][i])
	action(p,"Standart qiymatlar",func():lab.speed=lab._first_speed(m);lab.height_m=300;lab.payload=0;lab.grip=105;lab.world=1;lab.padded=false;lab.pole=0;lab.fall=0;refresh())
	var help:=text(p,"W/S Gaz / tormoz   •   A/D Rul   •   C Kamera   •   R Qayta sinash   •   Esc Menyu\nNatijalar o‘yin fizikasi, zavod sinovi emas.",15,MUTED)
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func illustration(i:int,is_car:bool)->Texture2D:
	var key:=str([is_car,i])
	if textures.has(key):return textures[key]
	var path:=("res://lab/cards/car_%02d.jpg" if is_car else "res://lab/cards/test_%02d.jpg")%i
	if ResourceLoader.exists(path):
		textures[key]=load(path)
		return textures[key]
	var image:=Image.new()
	image.load_svg_from_string(diagram(i,is_car),1.0)
	var tex:=ImageTexture.create_from_image(image)
	textures[key]=tex
	return tex

func diagram(i:int,is_car:bool)->String:
	var base:='<svg xmlns="http://www.w3.org/2000/svg" width="320" height="126" viewBox="0 0 320 126"><rect width="320" height="126" rx="10" fill="#122034"/><path d="M0 104 H320 M0 80 H320 M0 56 H320 M40 0V126 M120 0V126 M200 0V126 M280 0V126" stroke="#26394c" stroke-width="1"/><path d="M14 100H306" stroke="#7391a1" stroke-width="2"/>'
	var car_svg:='<g transform="translate(42 73)"><path d="M0 14 L9 3 32 3 42 -11 81 -11 96 3 114 8 115 22H0Z" fill="#64b6c5" stroke="#e0f6ff" stroke-width="1.5"/><path d="M36 1L46 -8H78L89 1Z" fill="#132538"/><circle cx="23" cy="22" r="10" fill="#121922" stroke="#8a9eaf" stroke-width="3"/><circle cx="93" cy="22" r="10" fill="#121922" stroke="#8a9eaf" stroke-width="3"/></g>'
	var art:=""
	if is_car:
		art=car_svg.replace("translate(42 73)","translate(70 51) scale(1.55)").replace("#64b6c5","#"+D.CARS[i][7].to_html(false))
	else:
		match i:
			0:art='<g fill="#9daebb" stroke="#425a70"><rect x="172" y="27" width="18" height="73"/><rect x="202" y="27" width="18" height="73"/><rect x="232" y="27" width="18" height="73"/><rect x="262" y="27" width="18" height="73"/></g>'
			1:art='<rect x="208" y="17" width="66" height="83" fill="#a0a7ad"/><path d="M208 17L274 17 293 32 293 100H274" fill="#62788b"/>'
			2:art='<rect x="164" y="87" width="135" height="13" fill="#8197a7"/><path d="M170 91H288 M178 97L190 90 M211 97L223 90 M244 97L256 90" stroke="#122034" stroke-width="4"/>'
			3:art='<path d="M30 100V14H190V100" fill="none" stroke="#aebac4" stroke-width="11"/><rect x="88" y="14" width="26" height="24" fill="#e9ba5e"/><rect x="32" y="40" width="156" height="14" fill="#e9ba5e"/><path d="M111 57V69L104 61M111 69L118 61" stroke="#ffc25e" stroke-width="3"/>'
			4:art='<path d="M34 100V12H246V100 M34 12L70 47 34 75M246 12L210 47 246 75" fill="none" stroke="#aab6c5" stroke-width="7"/><path d="M140 12V35 M126 12V35" stroke="#e5b85b" stroke-width="3"/><path d="M170 26V76L161 66M170 76L180 66" stroke="#ffc25e" stroke-width="4"/>';car_svg=car_svg.replace("translate(42 73)","translate(85 39) scale(.74)")
			5:art='<path d="M12 83H138L160 99L187 80L215 92L244 80H308" stroke="#a8b4c0" stroke-width="12" fill="none"/><path d="M150 90L144 119M188 88L197 119" stroke="#ffc25e" stroke-width="3"/>'
			6:art='<circle cx="208" cy="67" r="29" fill="#7a8d9f" stroke="#ffc25e" stroke-width="4"/><circle cx="269" cy="67" r="29" fill="#7a8d9f" stroke="#ffc25e" stroke-width="4"/><path d="M192 60L224 74M253 60L285 74" stroke="#15263a" stroke-width="10"/>'
			7:art='<rect x="190" y="36" width="108" height="58" rx="5" fill="#b65f54"/><path d="M201 42H230V65H201Z" fill="#addbe5"/><path d="M191 79H295" stroke="#f5ce81" stroke-width="7"/><circle cx="215" cy="99" r="9" fill="#111a24"/><circle cx="275" cy="99" r="9" fill="#111a24"/>'
			8:art='<path d="M15 28H80V44H123V60H166V76H209V92H252V108H308" stroke="#c0ccd7" stroke-width="9" fill="none"/>';car_svg=car_svg.replace("translate(42 73)","translate(28 0) scale(.7)")
			9:art='<path d="M167 12L210 72M228 12L255 61M282 12L267 47" stroke="#aab8c5" stroke-width="7"/><rect x="189" y="61" width="48" height="20" fill="#cfa358" transform="rotate(-20 210 70)"/><rect x="237" y="49" width="45" height="18" fill="#cfa358"/>'
			10:art='<path d="M145 100C166 69 164 5 216 12 250 17 250 49 218 52 261 61 284 92 320 100Z" fill="#3c8bb8" stroke="#a6dfec" stroke-width="4"/>'
			11:art='<path d="M186 12V48Q186 75 216 75Q246 75 246 48V12" fill="none" stroke="#c87a63" stroke-width="21"/><path d="M186 12V33M246 12V33" stroke="#9cdcea" stroke-width="21"/><path d="M216 86V102" stroke="#ffc25e" stroke-width="3"/>'
			12:art='<circle cx="234" cy="55" r="45" stroke="#bac8d3" stroke-width="10" fill="none"/><path d="M150 100H234" stroke="#bac8d3" stroke-width="10"/>'
			13:art='<path d="M145 100L285 43" stroke="#a5bac8" stroke-width="12"/><path d="M187 70L286 26 273 26M286 26L279 39" stroke="#ffc25e" stroke-width="4"/>'
			14:art='<path d="M8 101L286 24" stroke="#b4dfeb" stroke-width="12"/><path d="M185 53L210 71M226 41L251 59" stroke="#6399b8" stroke-width="3"/>'
			15:art='<path d="M158 100H305" stroke="#b8e1ed" stroke-width="12"/><path d="M177 81L190 97M213 81L226 97M249 81L262 97" stroke="#ffc25e" stroke-width="3"/>'
			16:art='<circle cx="235" cy="54" r="46" fill="#1d2b36" stroke="#7b94a3" stroke-width="12"/><circle cx="235" cy="54" r="24" fill="#8797a7" stroke="#b0c4cf" stroke-width="5"/>'
			17:art='<circle cx="230" cy="42" r="34" fill="#8aa3c0"/><ellipse cx="230" cy="42" rx="53" ry="14" fill="none" stroke="#d4c399" stroke-width="4" transform="rotate(-25 230 42)"/><path d="M180 84V46L173 54M180 46L187 54" stroke="#ffc25e" stroke-width="3"/>'
			19:art='<path d="M150 104H196" stroke="#e8b21a" stroke-width="7"/><path d="M205 6L238 74" stroke="#a8452f" stroke-width="8"/><rect x="214" y="70" width="52" height="24" rx="4" fill="#20262d" stroke="#8a9eaf" stroke-width="2" transform="rotate(-26 240 82)"/><path d="M272 98H314M293 78V98" stroke="#8d979e" stroke-width="11"/>'
			18:art='<path d="M164 17Q300 8 289 36Q279 64 183 45Q162 39 257 61Q290 71 218 80Q190 85 242 96" fill="none" stroke="#98c0ca" stroke-width="10" stroke-linecap="round"/>'
		art+=car_svg
	return base+art+"</svg>"
