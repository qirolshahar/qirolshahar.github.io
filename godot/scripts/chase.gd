extends RefCounted
## Police chase pieces (Godot v62): the spike strip laid ahead of a roadblock, the striped barriers beside it,
## flat tyres on a car that runs over the strip, and the PIT manoeuvre (a cruiser nudges the rear corner of a
## fleeing car to spin it round).

const K := preload("res://scripts/meshkit.gd")
const SK := preload("res://scripts/streetkit.gd")

const STRIP_LEN := 7.5          ## across the lanes (one side of the road)
const STRIP_DEPTH := 0.5        ## along the road
const PIT_COOL := 6.0           ## seconds a cruiser waits after a PIT before it tries again

static var _strip_mesh: ArrayMesh = null
static var _barrier_mesh: ArrayMesh = null
static var _pop: AudioStreamWAV = null


## an accordion strip of yellow and black links with steel spikes, lying flat, centred on the origin, long along X
static func strip_mesh() -> ArrayMesh:
	if _strip_mesh:
		return _strip_mesh
	var parts := {}
	var paint := SK._st(parts, "paint")
	var steel := SK._st(parts, "steel")
	var n := 24
	var step := STRIP_LEN / n
	for i in n:
		var x := -STRIP_LEN / 2.0 + (i + 0.5) * step
		var col := K.lin("e0b818") if i % 2 == 0 else K.lin("1a1a1a")
		# two crossed links make the zig-zag of the folded strip
		var b := Basis(Vector3.UP, 0.5 if i % 2 == 0 else -0.5)
		K.box(paint, Vector3.ZERO, Vector3(step * 1.15, 0.035, 0.07), col, 0.0, Transform3D(b, Vector3(x, 0.03, -0.12)))
		K.box(paint, Vector3.ZERO, Vector3(step * 1.15, 0.035, 0.07), col, 0.0, Transform3D(b.inverse(), Vector3(x, 0.03, 0.12)))
		# hollow spikes standing up out of every joint
		for z in [-0.16, 0.0, 0.16]:
			K.tube(steel, Vector3(x, 0.04, z), Vector3(x, 0.13, z), 0.018, 0.004, 4, K.lin("c8ccd0"))
	# the pull cord the officer threw it out with
	K.tube(paint, Vector3(STRIP_LEN / 2.0, 0.03, 0), Vector3(STRIP_LEN / 2.0 + 1.6, 0.01, 0.4), 0.012, 0.012, 4, K.lin("d03020"), 0.0)
	_strip_mesh = SK.finish(parts)
	return _strip_mesh


## a police A-frame barrier: two splayed legs each side, a red and white striped rail and an amber lamp on top
static func barrier_mesh() -> ArrayMesh:
	if _barrier_mesh:
		return _barrier_mesh
	var parts := {}
	var paint := SK._st(parts, "paint")
	var glow := SK._st(parts, "glow")
	var w := 2.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			K.tube(paint, Vector3(sx * (w / 2.0 - 0.1), 1.0, 0), Vector3(sx * (w / 2.0 - 0.05), 0.0, sz * 0.38), 0.03, 0.03, 5,
					K.lin("e8e8e4"), 0.0)
	var n := 8
	for i in n:
		var col := K.lin("c81e1e") if i % 2 == 0 else K.lin("f2f2ee")
		var x := -w / 2.0 + (i + 0.5) * w / n
		K.box(paint, Vector3(x, 0.92, 0.0), Vector3(w / n, 0.24, 0.04), col)
		K.box(paint, Vector3(x, 0.45, 0.0), Vector3(w / n, 0.16, 0.04), K.lin("f2f2ee") if i % 2 == 0 else K.lin("c81e1e"))
	K.box(paint, Vector3(-w / 2.0 + 0.25, 1.1, 0), Vector3(0.12, 0.12, 0.1), K.lin("202020"))
	K.box(glow, Vector3(-w / 2.0 + 0.25, 1.2, 0), Vector3(0.14, 0.1, 0.12), K.lin("ff9a1a"))
	_barrier_mesh = SK.finish(parts)
	return _barrier_mesh


## a short loud bang with a hiss after it
static func pop_sound() -> AudioStreamWAV:
	if _pop:
		return _pop
	var rate := 22050
	var n := int(rate * 0.9)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.35
		var bang := lp * exp(-t * 38.0) * 1.0
		var hiss := noise * 0.18 * exp(-t * 3.0) * smoothstep(0.02, 0.08, t)
		var v := clampf(bang + hiss, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	_pop = s
	return s


# ---------------------------------------------------------------- flat tyres
static func is_spiked(c: Car) -> bool:
	return c != null and c.has_meta("spiked")


## the tyres are torn: the wheels sit lower on their rims, a lower top speed and less pull (the shimmy is wobble())
static func spike(c: Car) -> void:
	if c == null or c.has_meta("spiked"):
		return
	var wheels := []
	for w: VehicleWheel3D in c._wheels:
		wheels.append([w, w.wheel_radius])
		w.wheel_radius = maxf(w.wheel_radius - 0.06, 0.18)
	c.set_meta("spiked", {"wheels": wheels, "top": c.top_speed, "engine": c.max_engine})
	c.top_speed *= 0.5
	c.max_engine *= 0.6


## new tyres (the workshop)
static func unspike(c: Car) -> void:
	if c == null or not c.has_meta("spiked"):
		return
	var m: Dictionary = c.get_meta("spiked")
	for e in m.wheels:
		var w: VehicleWheel3D = e[0]
		if is_instance_valid(w):
			w.wheel_radius = e[1]
	c.top_speed = m.top
	c.max_engine = m.engine
	c.remove_meta("spiked")


## a car on torn tyres pulls and shimmies at speed
static func wobble(c: Car, t: float) -> void:
	var v := c.linear_velocity.length()
	if v < 3.0:
		return
	var k := clampf(v / 20.0, 0.0, 1.0)
	c.apply_torque(Vector3.UP * (sin(t * 7.3) * 0.6 + sin(t * 2.1) * 0.4) * c.mass * 0.9 * k)
	# torn rubber lets the car slide: a little of its sideways speed is not held by the tyres
	var side := c.global_transform.basis.x
	var lat := c.linear_velocity.dot(side)
	c.apply_central_force(side * lat * c.mass * 0.6 * k)


# ---------------------------------------------------------------- PIT manoeuvre
## Where a cruiser should aim to PIT the target car: beside its rear wheel on the given side (+1 left, -1 right of
## the target). A cruiser on the other side first drops back behind the car to cross over.
## Returns {aim, side, along, across, fwd, left} (along and across in the target's frame).
static func pit_aim(cop: Car, tgt: Car, side: float) -> Dictionary:
	var tb := tgt.global_transform.basis
	var fwd := tb.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var left := Vector3(fwd.z, 0, -fwd.x)
	var rel := cop.global_position - tgt.global_position
	var along := rel.dot(fwd)
	var across := rel.dot(left)
	var back := 1.2 if across * side > 0.8 else 7.0
	# beside it with a hand's breadth between the two, however wide they are
	var gap := maxf(2.1, cop.half_width + tgt.half_width + 0.2)
	var aim := tgt.global_position + left * side * gap - fwd * back + tgt.linear_velocity * 0.35
	return {"aim": aim, "side": side, "along": along, "across": across, "fwd": fwd, "left": left, "gap": gap}


## the side to come up on: the kerb side while a car still fits there, otherwise the one with more room (the oncoming half
## counts when no planted strip divides the street)
static func pit_side(tgt: Car) -> float:
	var p := tgt.global_position
	var fwd := tgt.global_transform.basis.z
	var on := City.roads.nearest_edge(p, 25.0, fwd) if City.roads and City.streets(p.x, p.z) else []
	if on.is_empty():
		return 1.0
	var e: RoadNet.Edge = City.roads.edges[on[0]]
	var r := float(on[2])                          # metres right of the street's middle, seen along the way the car goes
	var strip := maxf(e.lanes[0] - 1.9, 0.0) if not e.one else -e.width * 0.5
	var right := e.width * 0.5 - r
	var left := r - strip if strip > 0.6 else r + e.width * 0.5
	return -1.0 if right > 3.3 or right > left else 1.0


## the nudge: the cruiser's front corner pushes the target's rear corner sideways; the target spins
static func pit_push(cop: Car, tgt: Car, side: float, fwd: Vector3, left: Vector3) -> void:
	var rear := tgt.global_position - fwd * 1.6
	var push := -left * side * tgt.mass * 5.5
	tgt.apply_impulse(push, rear - tgt.global_position)
	cop.apply_central_impulse(left * side * cop.mass * 1.2)
	tgt.hit(9.0)
	cop.hit(5.0)
