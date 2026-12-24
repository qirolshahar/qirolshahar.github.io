class_name RoadMirror
extends Node
## v75: what wet roads and puddles really mirror - the street, the buildings, the cars and the player.
## A second, small camera is put where the main camera's reflection in the road would be (the road under the
## player, tilted with the hill), and renders the city into a small picture. The puddle pass on the asphalt
## then looks that picture up at its own spot on the screen, so every puddle shows what is really above it.
## Only while the roads are wet and the player is outdoors. On the lightest graphics the picture is a quarter of
## the screen, sees 90 m and is redrawn every second frame, so built-in graphics (Intel) keep their frame rate.

const LAYER_NO_MIRROR := 1 << 18      ## rain, lamp streaks: things the reflection camera must not see

var main: Node
var vp: SubViewport
var cam: Camera3D
var on := false
var plane_n := Vector3.UP             ## the road's plane the picture was made for (the puddles fade off it)
var plane_d := 0.0
var _frame := 0
var _slow := 0.0                      ## seconds the game has run slowly with the reflection on
var _rest := 0.0                      ## seconds left with the reflection paused because the game ran slowly
var _dt_avg := 0.016
var _guard := OS.get_cmdline_user_args().is_empty()   ## off in the checks and picture runs (slow software drawing)
var mat: ShaderMaterial               ## the puddle pass that looks the picture up


func setup(m: Node) -> void:
	main = m
	vp = SubViewport.new()
	vp.name = "RoadMirror"
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.use_occlusion_culling = false
	vp.audio_listener_enable_3d = false
	vp.size = Vector2i(320, 180)
	add_child(vp)
	cam = Camera3D.new()
	cam.cull_mask = 0xFFFFF & ~LAYER_NO_MIRROR
	vp.add_child(cam)
	process_priority = 900     # after the main camera has moved this frame


func texture() -> Texture2D:
	return vp.get_texture()


func set_on(v: bool) -> void:
	if v == on:
		return
	on = v
	_rest = 0.0
	_slow = 0.0
	_dt_avg = 0.016
	if mat:
		mat.set_shader_parameter("mirror_on", 1.0 if v else 0.0)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if v else SubViewport.UPDATE_DISABLED


func _process(dt: float) -> void:
	if not on or main.cam == null:
		return
	var q: int = main.quality
	var light: bool = q == 0 or main._light()     # built-in graphics run the light renderer
	# a guard for weak graphics: when the game runs under ~30 fps for 3 s with the reflection on, it rests
	# for 20 s (the puddles show the sky instead) and then tries again
	_dt_avg = lerpf(_dt_avg, minf(dt, 0.2), 0.05)
	var adaptive: bool = main.adaptive_graphics
	# A fixed user preset cancels a previous automatic pause immediately.
	if not adaptive and _rest > 0.0:
		_rest = 0.0
		_slow = 0.0
		if mat:
			mat.set_shader_parameter("mirror_on", 1.0)
	if _rest > 0.0:
		_rest -= dt
		if _rest <= 0.0:
			_slow = 0.0
			_dt_avg = 0.016
			if mat:
				mat.set_shader_parameter("mirror_on", 1.0)
		else:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			return
	_slow = (_slow + dt if _dt_avg > 1.0 / 30.0 else maxf(_slow - dt, 0.0)) if adaptive else 0.0
	if _slow > 3.0 and _guard and adaptive:
		_rest = 20.0
		main._note = "Avtomatik grafika: nam yo‘l akslari vaqtincha osmon bilan almashtirildi"
		main._note_t = 5.0
		if mat:
			mat.set_shader_parameter("mirror_on", 0.0)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	# size: a third of the screen (a quarter on the lightest setting); the ripples hide the softness
	var view: Viewport = main.get_viewport()
	var full := view.get_visible_rect().size * minf(view.scaling_3d_scale, 1.0)
	var div := 4 if light else (3 if q <= 2 else 2)
	var want := Vector2i(maxi(int(full.x / div), 64), maxi(int(full.y / div), 36))
	if vp.size != want:
		vp.size = want
	vp.mesh_lod_threshold = 6.0 if light else 3.0
	if light:
		_frame += 1
		# every second frame on built-in graphics, every third when the game is already a little slow
		var every := 3 if adaptive and _dt_avg > 1.0 / 45.0 else 2
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE if _frame % every == 0 else SubViewport.UPDATE_DISABLED
	else:
		# Switching q0 → q1+ in Forward+ must restore continuous updates.
		# Otherwise the previous light-mode UPDATE_DISABLED can freeze the
		# entire wet-road picture indefinitely.
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var mc: Camera3D = main.cam
	var mx := mc.global_transform
	# the road under the player: its height and its tilt on the hill
	var at: Vector3 = main.hero.global_position if main.car == null else main.car.global_position
	var g := Vector3(at.x, City.ROAD_Y + City.rise(Vector3(at.x, 0, at.z)), at.z)
	var sl: Vector2 = City.slope_at(at.x, at.z) if maxf(absf(at.x), absf(at.z)) <= City.LAND_EDGE else Vector2.ZERO
	var n := Vector3(-sl.x, 1.0, -sl.y).normalized()
	plane_n = n
	plane_d = n.dot(g)
	# reflect the camera: its position and its axes through the plane, then turn the x axis back so the basis
	# stays a rotation (the picture comes out mirrored left-right, which the puddle pass undoes)
	var p := mx.origin - 2.0 * (n.dot(mx.origin) - plane_d) * n
	var bx := mx.basis.x - 2.0 * n.dot(mx.basis.x) * n
	var by := mx.basis.y - 2.0 * n.dot(mx.basis.y) * n
	var bz := mx.basis.z - 2.0 * n.dot(mx.basis.z) * n
	cam.global_transform = Transform3D(Basis(-bx, by, bz), p)
	cam.fov = mc.fov
	cam.near = mc.near
	cam.far = 90.0 if light else (160.0 if q <= 2 else 260.0)
	cam.environment = mc.environment
	if mat:
		mat.set_shader_parameter("plane_n", plane_n)
		mat.set_shader_parameter("plane_d", plane_d)
		mat.set_shader_parameter("mirror_far", cam.far)
