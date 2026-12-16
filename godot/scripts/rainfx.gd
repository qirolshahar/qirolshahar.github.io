class_name RainFx
extends Node3D
## v75: rain and storms that look and sound real.
## - Rain: thousands of thin drops falling around the camera (shaders/rain_drops.gdshader moves them all on
##   the graphics card), slanted by the wind, dim grey by day and barely there at night except near lights.
## - Lightning: in a storm, a forked bolt comes down a few hundred metres away, flickers in two or three
##   strokes, lights the cloud above it and the whole street (the flash in DayNight), and its thunder arrives
##   as late as the distance makes it (sound covers 343 m a second): a sharp crack when it was close, a long
##   rumble when it was far. The thunder recordings are made by tools/make_thunder.py (no outside sounds).

const DROPS_LIGHT := 2600
const DROPS_FULL := 6500

var main: Node
var weather: Node
var _drops: MultiMeshInstance3D
var _drop_mat: ShaderMaterial
var _bolt: MeshInstance3D
var _glow: MeshInstance3D
var _bolt_mat: ShaderMaterial
var _glow_mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _strike_t := -1.0          ## seconds since the bolt started (-1: none)
var _strokes: Array = []       ## [start, length, strength] of each stroke of the flash
var _thunder: Array[AudioStream] = []
var _player: AudioStreamPlayer
var _thunder_in := -1.0
var _thunder_db := 0.0
var _thunder_i := 0
var wind := Vector2(1.2, 0.5)
var lit := 0.0                 ## 0..1 the flash now (DayNight lights the street with it)
var hold := false              ## pictures: keep the first stroke lit


func setup(m: Node, w: Node) -> void:
	main = m
	weather = w
	_rng.randomize()
	name = "RainFx"
	_drop_mat = ShaderMaterial.new()
	_drop_mat.shader = load("res://shaders/rain_drops.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = DROPS_FULL
	mm.visible_instance_count = DROPS_LIGHT
	for i in DROPS_FULL:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	mm.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	_drops = MultiMeshInstance3D.new()
	_drops.multimesh = mm
	_drops.material_override = _drop_mat
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.layers = RoadMirror.LAYER_NO_MIRROR
	_drops.visible = false
	add_child(_drops)
	_bolt_mat = ShaderMaterial.new()
	_bolt_mat.shader = load("res://shaders/lightning.gdshader")
	_glow_mat = _bolt_mat.duplicate() as ShaderMaterial
	_glow_mat.set_shader_parameter("round_glow", true)
	_bolt = MeshInstance3D.new()
	_bolt.material_override = _bolt_mat
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)
	_glow = MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(1, 1)
	_glow.mesh = gq
	_glow.material_override = _glow_mat
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	add_child(_glow)
	for i in 3:
		var s = load("res://wx/thunder_%d.wav" % i)
		if s:
			_thunder.append(s)
	_player = AudioStreamPlayer.new()
	add_child(_player)


func step(dt: float, inside: bool) -> void:
	var rain: float = weather.rain
	var show: bool = rain > 0.02 and not inside and OS.get_environment("RAIN_OLD") != "1"
	_drops.visible = show
	if show:
		var c: Camera3D = main.cam
		var light: bool = main.quality == 0 or main._light()
		_drops.multimesh.visible_instance_count = DROPS_LIGHT if light else DROPS_FULL
		_drop_mat.set_shader_parameter("cam_pos", c.global_position)
		_drop_mat.set_shader_parameter("amount", clampf(rain * 1.1, 0.0, 1.0))
		_drop_mat.set_shader_parameter("wind", wind * (1.0 + rain))
		# the drops catch the daylight; at night only a little, and the lightning lights them all
		var night: float = main.daynight.night if main.daynight else 0.0
		_drop_mat.set_shader_parameter("bright", lerpf(1.0, 0.32, night) + lit * 1.6)
	_step_strike(dt, inside)


## true while a storm wants a strike now (Weather decides when)
func strike(force_dir := Vector3.ZERO) -> void:
	var c: Camera3D = main.cam
	var fwd := -c.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var dir := fwd.rotated(Vector3.UP, _rng.randf_range(-1.1, 1.1)) if force_dir == Vector3.ZERO else force_dir.normalized()
	# near enough that the camera's far plane still shows the cloud above it
	var dmax := clampf(c.far * 0.8 - 150.0, 250.0, 900.0)
	var dist := _rng.randf_range(220.0, dmax) if force_dir == Vector3.ZERO else force_dir.length()
	var ground := c.global_position + dir * dist
	ground.y = City.rise(Vector3(ground.x, 0, ground.z))
	var top := ground + Vector3(_rng.randf_range(-60, 60), _rng.randf_range(230.0, 300.0), _rng.randf_range(-60, 60))
	_bolt.mesh = _build_bolt(top, ground, c.global_position)
	_bolt.visible = true
	_glow.global_position = top + Vector3(0, 10, 0)
	var s := dist * 1.1 + 200.0
	_glow.scale = Vector3(s, s * 0.6, 1)
	_glow.look_at(c.global_position, Vector3.UP)
	_glow.rotate_object_local(Vector3.UP, PI)
	_glow.visible = true
	# two to four strokes in a quarter to half a second, the first the brightest
	_strokes.clear()
	var t := 0.0
	for i in _rng.randi_range(2, 4):
		_strokes.append([t, _rng.randf_range(0.04, 0.09), (1.0 if i == 0 else _rng.randf_range(0.45, 0.85))])
		t += _rng.randf_range(0.07, 0.16)
	_strike_t = 0.0
	# its thunder: late by the distance, close ones crack
	_thunder_in = dist / 343.0
	_thunder_i = 0 if dist < 420.0 else (1 if dist < 650.0 else 2)
	_thunder_db = lerpf(-2.0, -11.0, clampf((dist - 260.0) / 640.0, 0.0, 1.0))


func _step_strike(dt: float, inside: bool) -> void:
	if _thunder_in >= 0.0:
		_thunder_in -= dt
		if _thunder_in < 0.0 and _thunder.size() > _thunder_i:
			_player.stream = _thunder[_thunder_i]
			_player.volume_db = _thunder_db - (8.0 if inside else 0.0)
			_player.pitch_scale = _rng.randf_range(0.9, 1.05)
			_player.play()
	if _strike_t < 0.0:
		lit = 0.0
		return
	if not hold:
		_strike_t += dt
	var k := 0.0
	var end := 0.0
	for st in _strokes:
		var a: float = _strike_t - float(st[0])
		end = maxf(end, float(st[0]) + float(st[1]) + 0.25)
		if a >= 0.0:
			# on at once, then a short afterglow
			k = maxf(k, float(st[2]) * (1.0 if a < float(st[1]) else exp(-(a - float(st[1])) * 18.0)))
	lit = k
	_bolt_mat.set_shader_parameter("k", k * 3.0)
	_glow_mat.set_shader_parameter("k", k * 1.4)
	if _strike_t > end:
		_strike_t = -1.0
		lit = 0.0
		_bolt.visible = false
		_glow.visible = false


## a forked bolt as ribbons that face the camera: the main channel zig-zags down by halving its segments with a
## random push each time; a few branches split off and die out
func _build_bolt(top: Vector3, ground: Vector3, eye: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var main_pts := _jag(top, ground, 7, 0.22)
	_ribbon(st, main_pts, eye, 4.0, 1.0)
	for b in _rng.randi_range(2, 5):
		var i := _rng.randi_range(2, main_pts.size() / 2 + 2)
		if i >= main_pts.size() - 1:
			continue
		var from: Vector3 = main_pts[i]
		var dir := (main_pts[i + 1] - from).normalized()
		dir = dir.rotated(Vector3.UP, _rng.randf_range(-PI, PI)).lerp(Vector3(_rng.randf_range(-1, 1), -0.6, _rng.randf_range(-1, 1)).normalized(), 0.5).normalized()
		var to := from + dir * _rng.randf_range(40.0, 110.0)
		_ribbon(st, _jag(from, to, 5, 0.3), eye, 2.2, 0.45)
	return st.commit()


func _jag(a: Vector3, b: Vector3, levels: int, rough: float) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	var push := a.distance_to(b) * rough
	for l in levels:
		var nx := PackedVector3Array()
		for i in pts.size() - 1:
			nx.append(pts[i])
			var mid := (pts[i] + pts[i + 1]) * 0.5
			mid += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-1, 1)) * push
			nx.append(mid)
		nx.append(pts[pts.size() - 1])
		pts = nx
		push *= 0.55
	return pts


func _ribbon(st: SurfaceTool, pts: PackedVector3Array, eye: Vector3, w: float, k: float) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var along := (b - a).normalized()
		var side := along.cross((eye - a).normalized()).normalized()
		var fade := k * (1.0 - 0.5 * float(i) / float(pts.size())) if k < 1.0 else 1.0
		var c := Color(1, 1, 1, fade)
		var wa := side * w * (0.6 + 0.4 * fade)
		st.set_color(c); st.set_uv(Vector2(0, 0)); st.add_vertex(a - wa)
		st.set_color(c); st.set_uv(Vector2(1, 0)); st.add_vertex(a + wa)
		st.set_color(c); st.set_uv(Vector2(1, 1)); st.add_vertex(b + wa)
		st.set_color(c); st.set_uv(Vector2(0, 0)); st.add_vertex(a - wa)
		st.set_color(c); st.set_uv(Vector2(1, 1)); st.add_vertex(b + wa)
		st.set_color(c); st.set_uv(Vector2(0, 1)); st.add_vertex(b - wa)
