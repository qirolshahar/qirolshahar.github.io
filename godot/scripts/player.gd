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
var yaw := 0.0
var cam_yaw := 0.0
var want := Vector3.ZERO
var walk_mode := false


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	var sc := load("res://assets/people/rb_m07.glb") as PackedScene
	model = sc.instantiate() as Node3D
	add_child(model)
	skel = _find_skel(model)
	_fit_model()
	Mocap.load_data()
	if skel and Mocap.ready:
		mm = Mocap.Player.new(skel)


## scale the rig to 1.8 m and stand its toes on the ground, measured on the skeleton's rest pose
func _fit_model() -> void:
	if skel == null:
		return
	var head := skel.find_bone("Head")
	var toe := skel.find_bone("LeftToeBase")
	if head < 0 or toe < 0:
		return
	var to_hero := Car._rel_xform(skel, self)
	var hy := (to_hero * skel.get_bone_global_rest(head).origin).y
	var ty := (to_hero * skel.get_bone_global_rest(toe).origin).y
	var s := 1.66 / maxf(hy - ty, 0.01)
	model.scale = Vector3.ONE * s
	model.position.y = -ty * s + 0.03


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
	var input := Input.get_vector("move_left", "move_right", "move_fwd", "move_back")
	var sprint := Input.is_action_pressed("sprint")
	var speed := WALK if walk_mode else (SPRINT if sprint else RUN)
	# camera-relative direction
	var basis := Basis(Vector3.UP, cam_yaw)
	want = (basis * Vector3(input.x, 0, input.y)) * speed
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
	# turn towards travel in an arc rather than snapping
	if want.length() > 0.3:
		var target := atan2(want.x, want.z)
		var turn_rate := lerpf(7.0, 4.5, clampf(hv.length() / SPRINT, 0.0, 1.0))
		yaw = lerp_angle(yaw, target, 1.0 - exp(-turn_rate * dt))
	model.rotation.y = yaw


func _process(dt: float) -> void:
	if visible and mm:
		var hv := Vector3(velocity.x, 0, velocity.z)
		mm.interval = 0.1
		mm.tick(dt, yaw, hv, want, hv.length(), true)
