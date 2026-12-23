extends PanelContainer
## The height console rebuilds the actual staged drop setup, never moves a released car.
var lab
var target:SpinBox
var state_text:Label
var apply:Button
var release:Button
var marker:Node3D
var lever:Node3D
var live_label:Label3D
var inspecting:=false

func build(owner_lab)->void:
	lab=owner_lab
	var s:=StyleBoxFlat.new()
	s.bg_color=Color("121f31ee")
	s.border_color=Color("78ded2")
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(10)
	add_theme_stylebox_override("panel",s)
	var col:=VBoxContainer.new()
	add_child(col)
	var title:=Label.new()
	title.text="KRAN BOSHQARUVI"
	title.add_theme_color_override("font_color",Color("ffc25e"))
	title.add_theme_font_size_override("font_size",16)
	col.add_child(title)
	state_text=Label.new()
	col.add_child(state_text)
	var row:=HBoxContainer.new()
	col.add_child(row)
	var minus:=Button.new()
	minus.text="− 1"
	row.add_child(minus)
	target=SpinBox.new()
	target.min_value=1
	target.max_value=500
	target.step=1
	target.suffix="m"
	target.custom_minimum_size=Vector2(115,34)
	row.add_child(target)
	var plus:=Button.new()
	plus.text="+ 1"
	row.add_child(plus)
	minus.pressed.connect(func():target.value-=1)
	plus.pressed.connect(func():target.value+=1)
	var commands:=HBoxContainer.new()
	col.add_child(commands)
	apply=Button.new()
	apply.text="Richag · sozlash"
	commands.add_child(apply)
	apply.pressed.connect(apply_height)
	release=Button.new()
	release.text="Tashlash"
	commands.add_child(release)
	release.pressed.connect(lab.release_hoist)
	var locate:=Button.new()
	locate.text="Richagni ko‘rish / kamera"
	col.add_child(locate)
	locate.pressed.connect(func():inspecting=not inspecting)
	hide()

func sync()->void:
	visible=lab.state==lab.State.LIVE and lab.selected==4 and lab.fall>0 and not lab.exporting
	if not visible:
		inspecting=false
		return
	var active:bool=is_instance_valid(lab.place) and lab.place.held
	var current:float=lab.place.hoist_height_now() if active else float(lab.height_m)
	var moving:bool=active and absf(current-float(lab.height_m))>0.05
	var direction:="Ko‘tarilmoqda" if current<float(lab.height_m) else "Tushirilmoqda"
	state_text.text=("%s · %.1f → %d m"%[direction,current,lab.height_m]) if moving else (("Kran ushlab turibdi · %d m"%lab.height_m) if active else ("Tashlandi · %d m"%lab.height_m))
	if not active:inspecting=false
	apply.disabled=not active
	release.disabled=not active
	target.editable=active
	if is_instance_valid(live_label):live_label.text=("%.1f → %d m"%[current,lab.height_m]) if moving else ("%d m  •  %s"%[lab.height_m,"KRAN" if active else "TASHLANDI"])

func reset_height()->void:
	target.set_value_no_signal(lab.height_m)
	sync()

func apply_height()->void:
	if not is_instance_valid(lab.place) or not lab.place.held:return
	lab.adjust_hoist_height(int(target.value))
	inspecting=false
	reset_height()
	if is_instance_valid(lever):
		var move:=create_tween()
		move.tween_property(lever,"rotation:z",0.65,0.14)
		move.tween_property(lever,"rotation:z",-0.38,0.22)

func frame_camera()->void:
	if not inspecting or not is_instance_valid(marker):return
	var cam:Camera3D=lab.eye.cam
	if not is_instance_valid(cam):return
	var p:=marker.global_position
	cam.global_position=p+Vector3(6.0,3.8,8.0)
	cam.look_at(p+Vector3(0,1.1,0))

func install(yard:Node3D)->void:
	marker=Node3D.new()
	yard.add_child(marker)
	marker.position=Vector3(-12.0,0.0,3.5)
	var dark=yard.mat("253644",0.45,.5)
	var amber=yard.mat("f4b641",0.35,.4)
	var red=yard.mat("bc3827",0.2,.5)
	var steel=yard.mat("9faab3",0.7,.35)
	yard.box(Vector3(0,0.55,0),Vector3(.75,1.1,.65),dark,marker)
	yard.box(Vector3(0,1.12,0),Vector3(.88,.14,.77),amber,marker)
	lever=Node3D.new()
	marker.add_child(lever)
	lever.position=Vector3(0,1.18,0)
	lever.rotation.z=-.38
	yard.box(Vector3(0,.22,0),Vector3(.08,.44,.08),steel,lever)
	yard.box(Vector3(0,.44,0),Vector3(.20,.13,.14),red,lever)
	live_label=Label3D.new()
	live_label.text="%d m · KRAN"%lab.height_m
	live_label.pixel_size=.014
	live_label.font_size=35
	live_label.modulate=Color("f8db91")
	live_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	live_label.position=Vector3(0,1.9,0)
	marker.add_child(live_label)

func click_world(pos:Vector2)->bool:
	if not visible or not is_instance_valid(marker) or not lab.place.held:return false
	var cam:Camera3D=lab.eye.cam
	var point:=marker.global_position+Vector3(0,1.5,0)
	if not is_instance_valid(cam) or cam.is_position_behind(point):return false
	var rect:Rect2=lab.picture.get_global_rect()
	var size:=Vector2(lab.view.size)
	var scale_k:=minf(rect.size.x/size.x,rect.size.y/size.y)
	var offset:Vector2=rect.position+(rect.size-size*scale_k)*.5
	var screen:=offset+cam.unproject_position(point)*scale_k
	if screen.distance_to(pos)>24:return false
	# The clickable red lever applies the exact preselected height.
	apply_height()
	return true
