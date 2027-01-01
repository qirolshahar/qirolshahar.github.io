class_name Friend
extends Hero
## Another player of the room, as they are in their own game: walking with the same captured movement as the hero, or at the
## wheel of their car. What comes over the net is a few numbers 15 times a second; between them they carry on as they moved.

const SEEN := 260.0                       ## metres: the person; the car as far as any other car
const SIZE := 34                          ## bytes of one state

const IN_CAR := 1
const GROUND := 2
const AIM := 4
const TALK := 8
const DEAD := 16
const BRAKE := 32
const RIDE := 64                          ## beside somebody else: in whose car stands in `with`

var main: Node
var id := ""
var nick := "Oʻyinchi"
var has := false                          ## something has come already
var flags := 0
var gun := 0
var at := Vector3.ZERO                    ## where they are now
var pace := Vector3.ZERO
var steer := 0.0
var tilt := 0.0                           ## how high they aim
var arms: Arms
var fists: Boxing
var with := ""                            ## whose car they ride in
var car_id := ""
var car_paint := Car.AS_MADE
var car_dress := ""
var ride: TrafficCar                      ## their car here
var _ride_of := ""
var _seq := -1
var _net_at := Vector3.ZERO
var _net_yaw := 0.0
var _net_turn := Quaternion.IDENTITY
var _turn := Quaternion.IDENTITY
var _age := 0.0
var _tag: Label3D
var _wait := 0.0
var _far := false
var _beat := 0
var _loading := ""
var _lamp := -1.0


## the guns in their hands: held and raised just as the hero's, only nothing is fired from here
class Arms extends Arsenal:
	func _effects() -> void:
		_flash = main.arsenal._flash.duplicate()
		_flash.visible = false
		add_child(_flash)

	func follow(dt: float, k: int, raised: bool, down: bool) -> void:
		select(k)
		if stowed != down:
			stow(down)
		aiming = raised and k != 0
		_blend = move_toward(_blend, 1.0 if aiming else 0.0, dt * 7.0)
		_kick = move_toward(_kick, 0.0, dt * (9.0 if kind == 2 else 6.5))
		var f: Friend = hero as Friend
		aim_dir = Vector3(sin(f.yaw) * cos(f.tilt), sin(f.tilt), cos(f.yaw) * cos(f.tilt))
		aim_from = f.global_position + Vector3.UP * 1.55
		if _flash_t > 0.0:
			_flash_t -= dt
			if _flash_t <= 0.0:
				_flash.visible = false

	## where the barrel ends, with a flash before it
	func fire() -> Vector3:
		var mz := _muzzle_world()
		_flash.global_transform = mz
		_flash.rotate_object_local(Vector3.BACK, randf() * TAU)
		_flash.visible = true
		_flash_t = 0.05
		_kick = 1.0
		_kick_side = randf_range(-1.0, 1.0)
		return mz.origin


class Boxing extends Fists:
	func _can() -> bool:
		return layer != null and hero.visible

	func _process(dt: float) -> void:
		if w > 0.0 or force_punch:
			super(dt)
			force_punch = false

	func _target(_reach: float, _min_dot: float, _fwd: Vector3) -> Variant:
		return null

	func _hit() -> void:
		pass


static func pack(m: Node, seq: int, talking: bool, riding: bool) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	var h: Hero = m.hero
	var c: Car = m.car
	var f := 0
	var p := h.global_position
	var v := h.velocity
	if c and not riding:
		f |= IN_CAR
		var t := c.global_transform
		p = t * Vector3(0, c.floor_y, 0)
		v = c.linear_velocity
		var q := t.basis.get_rotation_quaternion()
		b.encode_half(24, q.x)
		b.encode_half(26, q.y)
		b.encode_half(28, q.z)
		b.encode_half(30, q.w)
		b.encode_half(32, c.steering)
		if c.braking > 0.1:
			f |= BRAKE
	else:
		b.encode_half(24, asin(clampf(m.arsenal.aim_dir.y, -1.0, 1.0)))
	if h.is_on_floor() or h.hold:
		f |= GROUND
	if m.get_tree().paused:
		v = Vector3.ZERO                  # (in the menu one stands where one was)
	if h.aim_lock:
		f |= AIM
	if talking:
		f |= TALK
	if m.police.health <= 0.0 or m.arrested:
		f |= DEAD
	if riding:
		f |= RIDE
	b.encode_u16(0, seq & 0xffff)
	b.encode_u8(2, f)
	b.encode_u8(3, clampi(m.arsenal.kind, 0, 7))
	for k in 3:
		b.encode_float(4 + k * 4, p[k])
		b.encode_half(16 + k * 2, clampf(v[k], -150.0, 150.0))
	b.encode_half(22, wrapf(h.yaw, -PI, PI))
	return b


func take(b: PackedByteArray) -> void:
	if b.size() != SIZE:
		return
	var s := b.decode_u16(0)
	if _seq >= 0 and ((s - _seq) & 0xffff) > 0x8000:
		return                             # (an older one that took a longer way)
	var p := Vector3(b.decode_float(4), b.decode_float(8), b.decode_float(12))
	var v := Vector3(b.decode_half(16), b.decode_half(18), b.decode_half(20))
	var y := b.decode_half(22)
	var q := Quaternion(b.decode_half(24), b.decode_half(26), b.decode_half(28), b.decode_half(30))
	if not p.is_finite() or p.length() > 40000.0 or not v.is_finite() or v.length() > 260.0 or not is_finite(y) or not q.is_finite():
		return
	_seq = s
	var f := b.decode_u8(2)
	gun = mini(b.decode_u8(3), 2)
	_net_at = p
	pace = v
	_net_yaw = y
	if f & IN_CAR and q.length() > 0.5:
		_net_turn = q.normalized()
		steer = clampf(b.decode_half(32), -1.0, 1.0)
	elif not f & IN_CAR:
		tilt = clampf(b.decode_half(24), -1.5, 1.5)
	if not has or (f ^ flags) & (IN_CAR | RIDE) or at.distance_to(p) > 14.0:
		_jump(f)
	flags = f
	_age = 0.0
	has = true


func _jump(f: int) -> void:
	at = _net_at
	_turn = _net_turn
	yaw = _net_yaw
	if not (f & IN_CAR):
		global_position = at
		reset_physics_interpolation()
	elif ride:
		_place_car()
		ride.reset_physics_interpolation()


func setup(m: Node, who: String) -> void:
	main = m
	id = who
	look = "qahramon"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_meta("friend", true)


func _ready() -> void:
	super()
	collision_mask = 0
	_mask = 0
	if not body.is_empty() and body.has("inersiya"):
		body.inersiya.amount = 0.0
		body.inersiya.amount_steady = 0.0
	arms = Arms.new()
	add_child(arms)
	arms.setup(main, self, main.cam)
	arms.stow(true)
	fists = Boxing.new()
	add_child(fists)
	fists.setup(main, self)
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.fixed_size = true
	_tag.pixel_size = 0.00075
	_tag.font_size = 30
	_tag.outline_size = 9
	_tag.modulate = Color(0.98, 0.86, 0.5)
	_tag.outline_modulate = Color(0, 0, 0, 0.75)
	_tag.top_level = true
	_tag.visible = false
	_tag.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_tag)
	visible = false


func dress(name_: String) -> void:
	if name_ == look or not _plain_name(name_) or not ResourceLoader.exists("res://assets/people/%s.glb" % name_):
		return
	var old := swap_model(name_)
	if old:
		arms.rebind(skel)
		fists.rebind(skel)
		old.queue_free()
	if ride:
		_crew()


static func _plain_name(s: String) -> bool:
	if s == "" or s.length() > 48:
		return false
	for c in s:
		if not (c == "_" or (c >= "0" and c <= "9") or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z")):
			return false
	return true


## the car they have got into; "" on foot
func set_car(model_: String, paint_: Color, dress_: String) -> void:
	if model_ != "" and (not _plain_name(model_) or not ResourceLoader.exists("res://assets/vehicles/%s.glb" % model_)):
		model_ = "chevrolet_cobalt_2014"
	car_id = model_
	car_paint = paint_
	car_dress = dress_ if _plain_name(dress_) else ""


func _car_ready() -> bool:
	if car_id == "":
		return false
	var key := "%s %s %s" % [car_id, car_paint.to_html(), car_dress]
	if ride and _ride_of == key:
		return true
	var path := "res://assets/vehicles/%s.glb" % car_id
	if _loading != path:
		_loading = path
		ResourceLoader.load_threaded_request(path)
		return false
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loading = ""
			return false
	var sc := ResourceLoader.load_threaded_get(path) as PackedScene
	_loading = ""
	_no_car()
	if sc == null:
		return false
	ride = TrafficCar.make(car_id, car_paint, sc, car_dress)
	ride.set_meta("friend", id)
	ride.process_mode = Node.PROCESS_MODE_ALWAYS
	get_parent().add_child(ride)
	_ride_of = key
	_crew()
	_place_car()
	ride.reset_physics_interpolation()
	return true


func _crew() -> void:
	Sitter.empty(ride)
	var sc := load("res://assets/people/%s.glb" % look) as PackedScene
	if not Sitter.known(sc):
		sc = load("res://assets/people/rb_m05.glb") as PackedScene
	Sitter.put(ride, car_id, 0.0, sc)


func _no_car() -> void:
	if is_instance_valid(ride):
		ride.queue_free()
	ride = null
	_ride_of = ""


func _place_car() -> void:
	ride.global_transform = Transform3D(Basis(_turn), at)
	ride.where = at
	ride._fwd = Basis(_turn).z
	ride.speed = maxf(pace.dot(ride._fwd), 0.0)


func _physics_process(dt: float) -> void:
	_beat += 1
	if not has or main.cam == null:
		return
	_age += dt
	# (somebody whose line is slow carries on a moment, then stands: nobody drives off into a wall for ever)
	var go := pace if _age < 0.35 else Vector3.ZERO
	var aim := _net_at + pace * minf(_age, 0.35)
	at += go * dt
	at = at.lerp(aim, 1.0 - exp(-9.0 * dt))
	var d := at.distance_to(main.cam.global_position)
	var driving := bool(flags & IN_CAR)
	var riding := bool(flags & RIDE)
	if driving and _car_ready():
		_turn = _turn.slerp(_net_turn, 1.0 - exp(-10.0 * dt))
		_place_car()
		ride.visible = d < 700.0
		ride.stand_off(d > 70.0)
		if not ride.far_off:
			for w: Node3D in ride._wheels:
				w.rotate_object_local(w.get_meta("axle", Vector3(0, 0, 1)), -pace.dot(ride._fwd) * dt / ride._wheel_r)
			var lamp := 3.5 if flags & BRAKE else 0.3 + Car.night_k * 1.4
			if absf(lamp - _lamp) > 0.02:
				_lamp = lamp
				Car.set_brake_lamps(ride, lamp)
	elif not driving and ride:
		_no_car()
	var show_ := not driving and not riding and d < SEEN
	if show_ != visible:
		visible = show_
		if show_:
			global_position = at
			reset_physics_interpolation()
			if feet:
				feet.reset()
	# (solid to somebody on foot; a car of ours must not stand against them as against a wall: in their own game it throws them)
	collision_layer = _layer if show_ and main.car == null else 0
	if driving or riding:
		global_position = at
		return
	yaw = lerp_angle(yaw, _net_yaw, 1.0 - exp(-12.0 * dt))
	global_position = at
	velocity = go
	if visible:
		model.rotation = Vector3(0.0, yaw, 0.0)


func _process(dt: float) -> void:
	_name_over()
	if not visible:
		return
	# far off every third picture is enough
	_wait += dt
	if global_position.distance_to(main.cam.global_position) > 50.0 and _beat % 3 != 0:
		return
	dt = minf(_wait, 0.1)
	_wait = 0.0
	var flat := Vector3(velocity.x, 0, velocity.z)
	var spd := flat.length()
	var ground := bool(flags & GROUND)
	aim_lock = bool(flags & AIM)
	cam_yaw = yaw + PI
	arms.follow(dt, gun, aim_lock, bool(flags & DEAD))
	if loco:
		var side := Vector2.ZERO
		if aim_lock and spd > 0.15:
			var l := Basis(Vector3.UP, -yaw) * flat.normalized()
			side = Vector2(-l.x, maxf(-l.z, 0.0))
		loco.side = loco.side.lerp(side, 1.0 - exp(-8.0 * dt))
		loco.tick(dt, spd, ground, velocity.y)
		if feet:
			feet.weight = 1.0 if ground and loco.air_w < 0.05 else 0.0
			feet.tick(dt, global_position.y, spd)
			feet.terrain(dt, global_position.y)
		if _posture:
			_posture.tick(dt, spd, yaw, 0.0, 0.0 if aim_lock or not ground else 1.0)


func _name_over() -> void:
	var d := at.distance_to(main.cam.global_position)
	_tag.visible = has and d < 90.0 and d > 1.2 and not main.test_cam
	if _tag.visible:
		_tag.global_position = at + Vector3.UP * ((ride.get_meta("top", 1.9) if ride else 1.9) + 0.18)
		_tag.text = nick + ("  •)))" if flags & TALK else "")
		_tag.modulate = Color(0.55, 1.0, 0.6) if flags & TALK else Color(0.98, 0.86, 0.5)


func gone() -> void:
	_no_car()
	queue_free()


## what the voice comes out of
func skel_head() -> Node3D:
	# (not the bone itself: the person is hidden while they drive, and a change of clothes takes the bones away)
	var n := Node3D.new()
	n.position = Vector3(0, 1.6, 0)
	add_child(n)
	return n
