extends SceneTree
const Lab=preload("res://lab/lab.gd")
func _initialize():
	run.call_deferred()
func run():
	var lab:=Lab.new()
	lab.shot_mode=true
	root.add_child(lab)
	lab.export_dir="/tmp/film"
	lab.car=0
	lab.selected=3
	lab.padded=OS.get_environment("VIEW_TEST")=="Front"
	lab.pole=0
	lab.speed=100
	lab._setup()
	lab.state=Lab.State.LIVE
	lab.panel.visible=false
	lab._layout()
	while not lab.d.done:
		lab.d.step()
		lab.history.append(lab.d.sample())
	print("Final stroke ",lab.d.crush.y," duration ",lab.d.real_t," peak ",lab.d.max_force)
	await lab._export()
	print(lab.notice.text)
	quit()
