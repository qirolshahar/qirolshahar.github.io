extends RefCounted
## --herotest: the hero from near, standing, walking, running, with each gun carried and aimed, and his hands.
## HERO_DIR=folder for the pictures, HERO=idle,walk,… only these
var main: Node
var tree: SceneTree
var dir := ""
const SHOT := {            # what he does (move, sprint, gun, aim), the eye round him (angle from his front, height, distance), what it looks at
	"idle": [0.0, false, 0, false, 0.45, 1.35, 2.9, 0.95], "face": [0.0, false, 0, false, 0.35, 1.68, 0.75, 1.62], "back": [0.0, false, 0, false, 2.7, 1.5, 2.9, 0.95],
	"hand": [0.0, false, 0, false, 1.35, 0.95, 0.75, 0.82],
	"walk": [0.45, false, 0, false, 1.1, 1.3, 3.0, 0.95], "walk2": [0.45, false, 0, false, 0.2, 1.3, 3.0, 0.95], "run": [1.0, false, 0, false, 1.2, 1.3, 3.2, 0.95], "sprint": [1.0, true, 0, false, 1.2, 1.3, 3.4, 0.95], "sprint2": [1.0, true, 0, false, 0.3, 1.3, 3.4, 0.95],
	"pistol": [0.0, false, 1, false, 0.6, 1.35, 2.7, 0.95], "pistol_aim": [0.0, false, 1, true, 0.9, 1.5, 2.3, 1.15], "pistol_hand": [0.0, false, 1, true, 1.0, 1.55, 1.0, 1.42], "pistol_hand2": [0.0, false, 1, true, -1.0, 1.55, 1.0, 1.42],
	"ak": [0.0, false, 2, false, 0.5, 1.35, 2.7, 0.95], "ak_run": [1.0, false, 2, false, 1.1, 1.35, 3.0, 0.95], "ak_aim": [0.0, false, 2, true, 0.9, 1.5, 2.3, 1.15], "ak_hand": [0.0, false, 2, true, 1.1, 1.5, 1.0, 1.38], "ak_hand2": [0.0, false, 2, true, -1.1, 1.55, 1.0, 1.38], "ak_walk": [0.45, false, 2, false, 0.5, 1.35, 2.9, 0.95]}


func run(m: Node) -> void:
	main = m
	tree = main.get_tree()
	dir = OS.get_environment("HERO_DIR")
	while main._warming:
		await tree.process_frame
	for i in 40:
		await tree.physics_frame
	var hero: Hero = main.hero
	var guns: Arsenal = main.arsenal
	var only := OS.get_environment("HERO").split(",", false)
	var home := hero.global_position
	main.test_cam = true
	main.cam.near = 0.05
	for k in SHOT:
		if not only.is_empty() and not only.has(k):
			continue
		var s: Array = SHOT[k]
		hero.global_position = home
		hero.reset_physics_interpolation()
		guns.select(s[2])
		guns.force_aim = s[3]
		main.cam_yaw = hero.yaw + PI
		if s[1]:
			Input.action_press("sprint")
		if s[0] > 0.0:
			Input.action_press("move_fwd", 1.0)
			hero.walk_mode = s[0] < 0.6
		var n := 0
		for i in (75 if s[0] > 0.0 else 45):
			await tree.physics_frame
			_eye(hero, s)
			n += 1
		for i in 2:
			_eye(hero, s)
			await RenderingServer.frame_post_draw
		main.get_viewport().get_texture().get_image().save_jpg(dir + "/" + k + ".jpg", 0.93)
		print("HERO ", k, " v=", snappedf(Vector2(hero.velocity.x, hero.velocity.z).length(), 0.01))
		Input.action_release("move_fwd")
		Input.action_release("sprint")
		hero.walk_mode = false
		guns.force_aim = false
		for i in 25:
			await tree.physics_frame
	tree.quit()


func _eye(hero: Hero, s: Array) -> void:
	var p := hero.get_global_transform_interpolated().origin
	var a: float = hero.yaw + s[4]
	main.cam.global_position = p + Vector3(sin(a) * s[6], s[5], cos(a) * s[6])
	main.cam.look_at(p + Vector3(0, s[7], 0), Vector3.UP)
	main.cam.fov = 40.0
