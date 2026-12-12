class_name Hero
extends CharacterBody3D
## The player on foot: a Rocketbox person driven by motion matching on real motion capture.

const WALK := 1.45
const RUN := 2.6
const SPRINT := 4.1
const GRAVITY := 18.0

var model: Node3D
var skel: Skeleton3D
var mm: Mocap.Player
var look := "rb_m07"            ## which person model the player wears (the clothes shop changes it)
var yaw := 0.0
var cam_yaw := 0.0
var want := Vector3.ZERO
var walk_mode := false
var aim_lock := false      ## aiming a gun: face where the camera looks, walk instead of run
var auto := false          ## walking by itself to auto_to (to a car door), then turning to auto_face
var auto_to := Vector3.ZERO
var auto_face := 0.0
var hold := false:        ## placed by the game (climbing into a seat): no walking, no collisions
	set(v):
		hold = v
		collision_layer = 0 if v else _layer
		collision_mask = 0 if v else _mask
var _layer := 1
var _mask := 1


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	_layer = collision_layer
	_mask = collision_mask
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	Mocap.load_data()
	swap_model(look)


## put on another person model (new clothes); returns the old model, which the caller frees once the gun has
## moved to the new hand, or null when nothing changed
func swap_model(name: String) -> Node3D:
	if model and name == look:
		return null
	var sc := load("res://assets/people/%s.glb" % name) as PackedScene
	if sc == null:
		return null
	var old := model
	model = sc.instantiate() as Node3D
	add_child(model)
	skel = _find_skel(model)
	_fit_model()
	model.rotation.y = yaw
	mm = Mocap.Player.new(skel) if skel and Mocap.ready else null
	look = name
	return old


## scale the rig to 1.8 m and stand its toes on the ground, measured on the skeleton's rest pose
func _fit_model() -> void:
	if skel:
		fit_rig(model, skel, self)


static func fit_rig(m: Node3D, sk: Skeleton3D, holder: Node) -> void:
	var head := sk.find_bone("Head")
	var toe := sk.find_bone("LeftToeBase")
	if head < 0 or toe < 0:
		return
	var to_holder := Car._rel_xform(sk, holder)
	var hy := (to_holder * sk.get_bone_global_rest(head).origin).y
	var ty := (to_holder * sk.get_bone_global_rest(toe).origin).y
	var sc := randf_range(1.6, 1.72) if holder.get_script() != Hero else 1.66
	var s := sc / maxf(hy - ty, 0.01)
	m.scale = Vector3.ONE * s
	m.position.y = -ty * s + 0.03


static func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for ch in n.get_children():
		var s := _find_skel(ch)
		if s:
			return s
	return null


static func _model_aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in Car._meshes(root):
		var b: AABB = Car._rel_xform(mi, root.get_parent()) * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	box.position -= root.position
	return box


func _physics_process(dt: float) -> void:
	if not visible:
		return
	if hold:
		velocity = Vector3.ZERO
		want = Vector3.ZERO
		model.rotation.y = yaw
		return
	var input := Input.get_vector("move_left", "move_right", "move_fwd", "move_back")
	var sprint := Input.is_action_pressed("sprint")
	var speed := WALK if walk_mode or aim_lock else (SPRINT if sprint else RUN)
	# camera-relative direction
	var basis := Basis(Vector3.UP, cam_yaw)
	want = (basis * Vector3(input.x, 0, input.y)) * speed
	if auto:
		var to := auto_to - global_position
		to.y = 0.0
		var d := to.length()
		want = to / maxf(d, 0.001) * minf(WALK if d < 2.5 else RUN, d * 3.0) if d > 0.12 else Vector3.ZERO
	var hv := Vector3(velocity.x, 0, velocity.z)
	var accel := 9.0 if want.length() > 0.1 else 11.0
	hv = hv.lerp(want, 1.0 - exp(-accel * dt))
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = -0.5
		if Input.is_action_just_pressed("jump"):
			velocity.y = 5.2
	else:
		velocity.y -= GRAVITY * dt
	move_and_slide()
	_step_up(dt)
	# turn towards travel in an arc rather than snapping; when aiming, towards the crosshair
	if auto and want.length() < 0.3:
		yaw = lerp_angle(yaw, auto_face, 1.0 - exp(-9.0 * dt))
	elif aim_lock:
		yaw = lerp_angle(yaw, cam_yaw + PI, 1.0 - exp(-16.0 * dt))
	elif want.length() > 0.3:
		var target := atan2(want.x, want.z)
		var turn_rate := lerpf(7.0, 4.5, clampf(hv.length() / SPRINT, 0.0, 1.0))
		yaw = lerp_angle(yaw, target, 1.0 - exp(-turn_rate * dt))
	model.rotation.y = yaw


## walking into a low edge (a kerb, a doorstep, a shop's floor) steps up onto it instead of stopping dead
const STEP_H := 0.36

func _step_up(dt: float) -> void:
	if not is_on_floor() or not is_on_wall() or want.length() < 0.5:
		return
	var dir := Vector3(want.x, 0, want.z).normalized()
	var ahead := dir * maxf(want.length() * dt, 0.08)
	var up := Vector3(0, STEP_H, 0)
	var t := global_transform
	if test_move(t, up):
		return
	if test_move(t.translated(up), ahead):
		return
	# room above the edge: lift, go over, and let the floor snap settle onto the step
	var probe := t.translated(up + ahead)
	var col := KinematicCollision3D.new()
	if not test_move(probe, Vector3(0, -STEP_H - 0.05, 0), col):
		return
	var drop := col.get_travel().y
	global_position += up + ahead + Vector3(0, drop, 0)


func _process(dt: float) -> void:
	if visible and mm:
		var hv := Vector3(velocity.x, 0, velocity.z)
		mm.interval = 0.1
		mm.tick(dt, yaw, hv, want, hv.length(), true)
