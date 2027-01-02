class_name Hero
extends CharacterBody3D
## The player on foot: a Rocketbox person moved by real motion-capture clips (Loco): idle, walk, run and sprint
## blended by speed with the feet in step, a jump that crouches, pushes off, flies and lands, and a lean into turns.

const ACTOR_LAYER := 1 << 17
const WALK := 1.45
const RUN := 3.8
const SPRINT := 5.8
const JUMP_V := 5.4
const GRAVITY := 18.0

var model: Node3D
var skel: Skeleton3D
var mm: Mocap.Player
var loco: Loco.Player
var feet: FootLock
var _mm_on := 0.0
var _jump_wait := -1.0     ## a standing jump: the crouch before the push off
var _air_t := 0.0
var _lean := 0.0
var _prev_yaw := 0.0
var _yaw_rate := 0.0
var _gaze := 0.0
var _still_for := 0.0
const GestureLayer = preload("res://scripts/gesture_layer.gd")
var _posture:GestureLayer
var look := "qahramon"          ## which person model the player wears (the clothes shop changes it); v130: the hero from the photographs
var _hv_last := Vector3.ZERO
var _acc_s := Vector3.ZERO
var _yr_phys := 0.0
var body := {}                 ## the hero model's own layers (QahramonFizika): arms, small step differences, breathing
var _model_y := 0.0
var _drop_on := false
var lift := 0.0                ## v131: the model's eased height after the body steps up or down a stair (m); the camera follows it too
var _hv_pre := Vector3.ZERO
var _anim_v := 0.0
var _stair_t := 0.0
var yaw := 0.0
var cam_yaw := 0.0
var want := Vector3.ZERO
var walk_mode := false
var two_hands := false     ## v152: both hands are on a gun: the arms' small layers rest
var aim_lock := false      ## aiming a gun: face where the camera looks, walk instead of run
var auto := false          ## walking by itself to auto_to (to a car door), then turning to auto_face
var auto_to := Vector3.ZERO
var auto_face := 0.0
var auto_haste := false    ## ... at a jog: still on the way round the car
var face_lock := false     ## walking by itself but keeping auto_face (stepping back from a swinging door)
var hold := false:        ## placed by the game (climbing into a seat): no walking, no collisions
	set(v):
		if v==hold:return
		hold = v
		collision_layer = 0 if v else _layer
		collision_mask = 0 if v else _mask
		# Snap the *controller* to rest, not the visible rig. Seat applies
		# its own pose blend on top, starting in this same render frame.
		velocity=Vector3.ZERO
		want=Vector3.ZERO
		_jump_wait=-1.0
		_air_t=0.0
		_pitch=0.0
		_lean=0.0
		_yaw_rate=0.0
		_prev_yaw=yaw
		_stop_armed=false
		if loco:loco.stop_motion()
		if mm:mm.w=0.0
		if feet:
			feet.reset()
			feet.hip_drop=0.0
			feet.applied_drop=0.0
		lift=0.0
		if _drop_on and model:
			model.position.y=_model_y
			_drop_on=false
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
	Loco.load_data()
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
	# v76: on the ground the body moves by motion matching on real capture (walks, starts, stops, turns, runs);
	# the clip player keeps the jumps, landings and the stepping while aiming. Planted feet are pinned.
	# v102: with the Rocketbox library's own capture (Loco.rb) the clips are made for this skeleton and play as
	# recorded; motion matching on the retargeted capture only with MOVE_MM=1
	var use_mm := OS.get_environment("MOVE_MM") == "1" or not Loco.rb
	mm = Mocap.Player.new(skel) if skel and use_mm and Mocap.ready and OS.get_environment("MOVE_OLD") != "1" else null
	feet = FootLock.new(skel) if skel and (mm or Loco.rb) else null
	if feet and skel.find_bone("LeftForeArmTwist2") >= 0:
		feet.toe_min = -0.003      # the hero's own legs: his soles are at 0 (mo/qomat.dat)
	loco = Loco.Player.new(skel, true) if skel and Loco.ready else null
	_posture=GestureLayer.new(skel) if skel and loco else null
	body = QahramonFizika.add(skel) if skel else {}
	_sharp_textures(model)
	look = name
	return old


## scale the rig to 1.8 m and stand its toes on the ground, measured on the skeleton's rest pose
func _fit_model() -> void:
	if skel:
		fit_rig(model, skel, self)
	_model_y = model.position.y


# Keep the original photographs, alpha cutouts and bone weights. Share one
# surface per imported material across the whole pedestrian pool.
static var _outfits := {}
static var deaf := false            ## the player is writing to friends: the letters are not steps
static var _damp := 0.0

static func set_dampness(value: float) -> void:
	if absf(value-_damp)<0.008 and value!=0.0:return
	if value==_damp:return
	_damp=value
	for item in _outfits.values():
		item.set_shader_parameter("damp", value)


static func dress_surfaces(m: Node3D) -> void:
	for mesh_node in m.find_children("*", "MeshInstance3D", true, false):
		var piece := mesh_node as MeshInstance3D
		if not piece.mesh:
			continue
		for i in piece.mesh.get_surface_count():
			var src := piece.mesh.surface_get_material(i) as StandardMaterial3D
			if src and src.resource_name.begins_with("qahramon_"):
				# v152: the hero rebuilt in Blender brings his own skin, cloth, hair and silver
				var own := QahramonLibos.surface(src.resource_name)
				if own:
					if own is ShaderMaterial:
						own.set_shader_parameter("damp", _damp)
						_outfits[src] = own
					piece.layers |= ACTOR_LAYER
					piece.lod_bias = 3.0   # one man only: his cloth must not thin out where it lies on his skin
					piece.set_surface_override_material(i, own)
					continue
			if not src or not src.albedo_texture:
				continue
			var name_lc := src.resource_name.to_lower()
			var face := name_lc.ends_with("_head")
			if not face and not name_lc.ends_with("_body"):
				continue
			if not _outfits.has(src):
				var surface := ShaderMaterial.new()
				surface.shader = preload("res://shaders/portrait.gdshader")
				surface.set_shader_parameter("diffuse_map", src.albedo_texture)
				if src.normal_texture:
					surface.set_shader_parameter("detail_map", src.normal_texture)
				surface.set_shader_parameter("grain", load("res://assets/tex/track_grain.png"))
				surface.set_shader_parameter("skin", face)
				surface.set_shader_parameter("eyelids",name_lc in ["m013_head","m004_head","f005_head"])
				surface.set_shader_parameter("phase_offset",float(name_lc.hash()%1300)*0.01)
				surface.set_shader_parameter("damp", _damp)
				_outfits[src] = surface
			piece.layers |= ACTOR_LAYER
			piece.set_surface_override_material(i, _outfits[src])


static func fit_rig(m: Node3D, sk: Skeleton3D, holder: Node) -> void:
	dress_surfaces(m)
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


var _throw := Vector3.ZERO

## a car has hit: off the feet and through the air with it
func thrown(v: Vector3) -> void:
	_throw = v
	_jump_wait = -1.0


func _physics_process(dt: float) -> void:
	if not visible:
		return
	if hold:
		velocity = Vector3.ZERO
		want = Vector3.ZERO
		model.rotation = Vector3(0.0,yaw,0.0)
		_pitch = 0.0
		_pitch_v = 0.0
		_lean = 0.0
		_lean_v = 0.0
		_yaw_rate=0.0
		_prev_yaw=yaw
		_gaze=0.0
		if feet:feet.reset()
		_stop_armed = false
		return
	var input := Vector2.ZERO if deaf else Input.get_vector("move_left", "move_right", "move_fwd", "move_back")
	var sprint := not deaf and Input.is_action_pressed("sprint")
	var speed := WALK if walk_mode or aim_lock or (InputMap.has_action("walk") and Input.is_action_pressed("walk")) else (SPRINT if sprint else RUN)
	# camera-relative direction
	var basis := Basis(Vector3.UP, cam_yaw)
	want = (basis * Vector3(input.x, 0, input.y)) * speed
	if auto:
		var to := auto_to - global_position
		to.y = 0.0
		var d := to.length()
		want = to / maxf(d, 0.001) * minf(RUN if auto_haste or d > 2.5 else WALK, maxf(d * 3.0, 2.2 if auto_haste else 0.0)) if d > 0.12 else Vector3.ZERO
	var hv := Vector3(velocity.x, 0, velocity.z)
	var hv0 := hv
	# a sharp turn back at a run: plant the feet, slow right down and turn, rather than sliding round in a wide arc
	var moving:=want.length()>0.1
	var desired:=atan2(want.x,want.z) if moving else yaw
	var gap:=wrapf(desired-yaw,-PI,PI)
	if absf(gap)>3.12 and absf(_yaw_rate)>0.1:
		gap=signf(_yaw_rate)*absf(gap)
	_gaze=0.0
	if moving and not aim_lock and not auto:
		_gaze=gap*0.64
		# Brake before pushing off in the reverse direction. Preserve the
		# requested heading even when the horizontal speed reaches zero.
		want*=1.0-smoothstep(0.68,2.26,absf(gap))
	# stairs and slopes: a little slower going up a flight, a touch slower going down
	var up_k := 0.0
	if is_on_floor():
		var fn := get_floor_normal()
		if fn.y < 0.97 and want.length() > 0.3:
			var downhill := Vector3(fn.x, 0, fn.z).normalized()
			up_k = -want.normalized().dot(downhill) * clampf((0.97 - fn.y) / 0.12, 0.0, 1.0)
			want *= 1.0 - 0.22 * maxf(up_k, 0.0) - 0.08 * maxf(-up_k, 0.0)
	var accel := 9.0 if want.length() > 0.1 else 11.0
	# Limit changes in horizontal momentum, especially while airborne. Pulling up from a run takes a couple of
	# braking steps, as it does for a person (about 8 m/s each second: a sprint stops in some 0.7 s and 2 m),
	# rather than stopping dead; a walk still stops at once.
	var cap := 21.0 if hv.dot(want - hv) < 0.0 else 14.0
	if hv.dot(want - hv) < 0.0 and hv.length() > 2.0:
		cap = lerpf(12.0, 8.0, smoothstep(2.0, 5.0, hv.length())) if want.length() < 0.1 else 12.0
	if not is_on_floor():
		cap = 4.5
	hv = hv.move_toward(hv.lerp(want, 1.0 - exp(-accel * dt)), cap * dt)
	velocity.x = hv.x
	velocity.z = hv.z
	var floor_now := is_on_floor()
	if floor_now:
		if _air_t > 0.05 and loco:
			loco.landed(clampf(_air_t / 0.9, 0.25, 1.0) * (0.55 if hv.length() > 2.5 else 1.0))
		_air_t = 0.0
		velocity.y = -0.5
		if _jump_wait >= 0.0:
			# a standing jump: the body pushes off once the knees have bent
			_jump_wait -= dt
			if _jump_wait < 0.0:
				velocity.y = JUMP_V
		elif Input.is_action_just_pressed("jump") and not hold and not deaf:
			if hv.length() > 2.2 or loco == null:
				velocity.y = JUMP_V * 0.95
				if loco:
					loco.start_jump(true)
			else:
				# v231: the captured jump bends the knees a moment longer before the push, as a person does
				_jump_wait = 0.24 if Loco.hdm_jump else 0.16
				loco.start_jump(false)
	else:
		_air_t += dt
		_jump_wait = -1.0
		if _air_t > 0.22 and loco:
			loco.falling()
		velocity.y -= GRAVITY * dt
	if _throw != Vector3.ZERO:
		velocity = _throw
		_throw = Vector3.ZERO
	var y0 := global_position.y
	_hv_pre = Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	_step_up(dt)
	# v131: the body jumps onto a stair (step up, or the floor snap going down) in one tick; the model and the camera
	# take that jump over about a tenth of a second instead, so a flight is climbed smoothly
	var dy := global_position.y - y0
	if is_on_floor() and absf(dy) > 0.035 and absf(dy) < 0.45:
		lift = clampf(lift - dy, -0.45, 0.45)
		_stair_t = 0.6
	lift *= exp(-dt * 6.0)
	if absf(lift) < 0.0005:
		lift = 0.0
	_stair_t = maxf(_stair_t - dt, 0.0)
	# v132: the body's change of speed per physics tick, eased, for the overlapping action of the upper body
	var hv_now := Vector3(velocity.x, 0.0, velocity.z)
	# a jump of several metres a second in one tick is a teleport or a set speed (a door, a seat), not a push
	var dv := hv_now - _hv_last
	if dv.length() > 4.0:
		dv = Vector3.ZERO
	_acc_s = _acc_s.lerp(dv / maxf(dt, 0.001), 1.0 - exp(-16.0 * dt))
	_hv_last = hv_now
	if feet:
		if is_on_floor():
			feet.probe(get_world_3d().direct_space_state, [get_rid()], collision_mask, global_position.y)
		feet.applied_drop = feet.hip_drop if is_on_floor() and feet.weight > 0.5 else move_toward(feet.applied_drop, 0.0, dt * 0.8)
	# lower the body to the lower foot on a flight or slope; only while one asks for it, so the seat's own
	# posture keeps the model on flat floors
	var off := lift + (feet.applied_drop if feet else 0.0)
	if absf(off) > 0.0005 or _drop_on:
		model.position.y = _model_y + off
		_drop_on = absf(off) > 0.0005
	# turn towards travel in an arc rather than snapping; when aiming, towards the crosshair
	# (at the door, or held just short of it by a mirror or a kerb: turn to it now)
	if auto and (want.length() < 0.3 or face_lock or (auto_to - global_position).slide(Vector3.UP).length() < 0.85):
		yaw = lerp_angle(yaw, auto_face, 1.0 - exp(-9.0 * dt))
	elif aim_lock:
		yaw = lerp_angle(yaw, cam_yaw + PI, 1.0 - exp(-16.0 * dt))
	elif moving:
		# turning right round from a standstill is a pivot of a step or two (about half a second), not a spin
		var cap_rate:=lerpf(7.0,5.9,smoothstep(1.3,5.8,hv.length()))
		var rate:=clampf(gap*10.0,-cap_rate,cap_rate)
		# v134: the turn's rate eases in and out on a spring instead of ramping at a fixed rate (no corners)
		# (speeding up the turn eases in; slowing it down follows the shrinking gap, which already eases out)
		if rate*_yaw_rate>=0.0 and absf(rate)>absf(_yaw_rate):
			var ey:=Loco.ease_to(_yaw_rate,_yaw_acc,rate,0.05,dt)
			_yaw_rate=ey.x
			_yaw_acc=ey.y
		else:
			_yaw_rate=move_toward(_yaw_rate,rate,dt*48.0)
			_yaw_acc=0.0
		var delta:=_yaw_rate*dt
		if delta*gap>0.0 and absf(delta)>=absf(gap):
			delta=gap
			_yaw_rate=0.0
			_yaw_acc=0.0
		yaw=wrapf(yaw+delta,-PI,PI)
	if not moving or aim_lock or (auto and face_lock):
		_yaw_rate=0.0
		_yaw_acc=0.0
	# lean into a turn the faster it is run, as people do
	var yr := wrapf(yaw - _prev_yaw, -PI, PI) / maxf(dt, 0.001)
	_prev_yaw = yaw
	_yr_phys = yr
	var lean_to := clampf(-yr * hv.length() * 0.022, -0.17, 0.17) if is_on_floor() else 0.0
	# v134: the lean and the pitch ease in and out (no kink when they start)
	var el := Loco.ease_to(_lean, _lean_v, lean_to, 0.13, dt)
	_lean = el.x
	_lean_v = el.y
	# lean forward when setting off and up a flight, back a little when pulling up; a braking step after a run
	var face := Vector3(sin(yaw), 0.0, cos(yaw))
	var a_fwd := (hv - hv0).dot(face) / maxf(dt, 0.001)
	var pitch_to := clampf(a_fwd * 0.012 * (1.0 - 0.7 * _mm_on), -0.12, 0.09) + 0.07 * maxf(up_k, 0.0) if is_on_floor() and not aim_lock else 0.0
	var ep := Loco.ease_to(_pitch, _pitch_v, pitch_to, 0.12, dt)
	_pitch = ep.x
	_pitch_v = ep.y
	if absf(_pitch) < 0.003 and absf(_pitch_v) < 0.01 and pitch_to == 0.0:
		_pitch = 0.0
		_pitch_v = 0.0
	var spd := hv.length()
	if spd > 4.2:
		_stop_armed = true
	elif spd < 2.0:
		_stop_armed = false
	if _stop_armed and want.length() < 0.1 and is_on_floor():
		_stop_armed = false
		if loco:
			loco.settle(0.45 if spd > 5.0 else 0.3)
	model.rotation = Vector3(_pitch, yaw, _lean)


var _pitch := 0.0
var _pitch_v := 0.0
var _puff := 0.0
var _shift := 0.0
var _shift_w := 0.0
var _shift_t := 0.0
var _shift_ax := {}
var _shift_sk: Skeleton3D
var _yaw_acc := 0.0
var _lean_v := 0.0
var _stop_armed := false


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
	# keep walking at the pace you had: the riser's push back on this tick is not a stop (v131)
	velocity.x = _hv_pre.x
	velocity.z = _hv_pre.z


func _process(dt: float) -> void:
	if not visible:
		return
	var hv := Vector3(velocity.x, 0, velocity.z)
	if loco:
		# Facing a door is the same directional stepping problem as aiming.
		# Use the real backward / sideways capture rather than moonwalking
		# with a forward clip while our facing is intentionally locked.
		var side := Vector2.ZERO
		# on a flight the body's speed dips at each riser; the step's rhythm follows the eased pace instead (v131)
		_anim_v = lerpf(_anim_v, hv.length(), 1.0 - exp(-(3.5 if _stair_t > 0.0 else 40.0) * dt))
		var anim_speed:=_anim_v if _stair_t > 0.0 and want.length() > 0.3 else hv.length()
		if (aim_lock or (auto and face_lock)) and hv.length() > 0.15:
			var l := Basis(Vector3.UP, -yaw) * hv.normalized()
			side = Vector2(-l.x, maxf(-l.z, 0.0))
		elif not hold and not auto and not aim_lock and is_on_floor() and hv.length()<0.65:
			# While turning almost on the spot, shift the weight with a
			# small captured side-step instead of spinning two idle feet.
			var pivot:=smoothstep(1.7,4.8,absf(_yaw_rate))*(1.0-smoothstep(0.18,0.65,hv.length()))
			anim_speed=maxf(anim_speed,0.68*pivot)
			side.x=signf(_yaw_rate)*pivot
		loco.side = loco.side.lerp(side, 1.0 - exp(-8.0 * dt))
		loco.expression=move_toward(loco.expression,0.0 if hold or aim_lock else 1.0,dt*5.0)
		loco.tick(dt, 0.0 if hold else anim_speed, is_on_floor() or hold, 0.0 if hold else velocity.y)
		var ground := is_on_floor() and not hold and not aim_lock and loco.air_w < 0.05 \
			and (loco.land_w < 0.05 or loco.settling) and loco.jump == 0
		if mm:
			mm.interval = 0.1
			# Leave a complete braking step before allowing the long idle
			# take to play without reselection of the same few poses.
			_still_for=_still_for+dt if ground and hv.length()<0.12 and want.length()<0.1 else 0.0
			mm.tick(dt, yaw, hv, want, hv.length(), ground and not face_lock and absf(loco.side.x)<0.12 and _still_for<0.36 and maxf(hv.length(),want.length())<2.3)
			_mm_on = mm.w
		_weight_shift(dt, hv.length(), ground)
		if feet:
			feet.weight = 1.0 if ground else 0.0
			feet.solid = is_on_floor() and not hold
			feet.tick(dt, global_position.y,hv.length())
			feet.terrain(dt, global_position.y + lift)
		if not body.is_empty():
			var spd_k := smoothstep(0.1, 1.4, hv.length()) + 0.25 * smoothstep(2.5, 4.0, hv.length())
			if body.has("jonli"): body.jonli.intensity = 0.5 + 0.5 * spd_k
			# v135: running leaves him out of breath for a while: quicker, deeper breaths that slowly calm down
			var hard := smoothstep(3.0, 5.5, hv.length())
			_puff = clampf(_puff + dt * hard / 6.0, 0.0, 1.0) if hard > 0.2 else _puff * exp(-dt / 9.0)
			QahramonLibos.step(hv.length(), dt, ground)
			if body.has("nafas"):
				body.nafas.rate = lerpf(0.28, 0.6, smoothstep(0.5, 4.0, hv.length())) + 0.32 * _puff * (1.0 - hard)
				body.nafas.amount_deg = 0.9 + 1.7 * _puff * (1.0 - 0.6 * hard)
			if body.has("qol"):
				body.qol.abduct_deg = move_toward(body.qol.abduct_deg, 0.0 if two_hands else (2.0 if hold or aim_lock else 4.0), dt * 30.0)
			if body.has("inersiya"):
				body.inersiya.shift = _shift
				body.inersiya.run_k = loco.w_run * body.inersiya.amount
				body.inersiya.walk_k = loco.w_move * (1.0 - loco.w_run) * body.inersiya.amount
				# overlapping action (v132): the body's change of speed and its turn, in its own frame
				var fa := Vector3(sin(yaw), 0.0, cos(yaw))
				var la := Vector3(cos(yaw), 0.0, -sin(yaw))
				var on := is_on_floor() and not hold and not aim_lock and not two_hands and loco.jump == 0
				body.inersiya.amount = move_toward(body.inersiya.amount, 1.0 if on else 0.0, dt * 4.0)
				body.inersiya.amount_steady = move_toward(body.inersiya.amount_steady, 0.0 if hold else 1.0, dt * 4.0)
				body.inersiya.feed(dt, _acc_s.dot(fa), _acc_s.dot(la), _yr_phys, hv.length())
		if _posture:
			var enabled:=not aim_lock and not hold and is_on_floor() and loco.jump==0
			_posture.tick(dt,hv.length(),yaw,_gaze,1.0 if enabled else 0.0)
	elif mm:
		mm.interval = 0.1
		mm.tick(dt, yaw, hv, want, hv.length(), true)


## v135: standing still, the weight moves slowly from one foot to the other and back, as people stand; the hips
## slide over the carrying foot before the planted feet are held, so the knees take it and the feet stay put
func _weight_shift(dt: float, spd: float, ground: bool) -> void:
	if not skel or not body.has("inersiya"):
		return
	var idle := 1.0 - smoothstep(0.05, 0.5, spd)
	var on := ground and not aim_lock and not auto and not face_lock and idle > 0.0 and loco.side.length() < 0.1
	_shift_w = move_toward(_shift_w, idle if on else 0.0, dt * 1.2)
	_shift_t += dt
	var target := sin(_shift_t * 0.85) * 0.8 + sin(_shift_t * 0.31 + 1.3) * 0.35
	_shift = lerpf(_shift, clampf(target, -1.0, 1.0) * _shift_w, 1.0 - exp(-3.0 * dt))
	if absf(_shift) < 0.002:
		return
	if _shift_ax.is_empty() or _shift_sk != skel:
		_shift_ax = QahramonAxes.of(skel)
		_shift_sk = skel
	var hb := skel.find_bone("Hips")
	var ax := _shift_ax
	if hb < 0 or ax.is_empty():
		return
	var sc := maxf(skel.global_transform.basis.get_scale().x, 0.0001)
	var v: Vector3 = ax.left * (0.045 * _shift / sc)
	var par := skel.get_bone_parent(hb)
	if par >= 0:
		v = skel.get_bone_global_pose(par).basis.inverse() * v
	skel.set_bone_pose_position(hb, skel.get_bone_pose_position(hb) + v)


## v136: the hero is seen up close and at a slant behind the camera; filter his textures anisotropically so the
## skin and the tattoos stay sharp there instead of going to a blurred smaller copy
func _sharp_textures(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i) as BaseMaterial3D
				if m:
					m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for c in n.get_children():
		_sharp_textures(c)
