extends Node3D
## small boats on the canal east of the city: each one cruises up and down its own lane, turns at the ends,
## and bobs gently. Three boxes and a cabin each, so they cost almost nothing.

const LANE_X := [596.0, 604.0, 599.0]
const ENDS := 540.0          ## turn this far north and south of the city's middle line
const SPEED := [5.5, 4.2, 7.0]
const COLORS := [Color(0.1, 0.42, 0.38), Color(0.82, 0.18, 0.14), Color(0.16, 0.32, 0.62)]

var water_y := -1.4
var _boats: Array = []   ## [node, lane x, z, direction 1/-1, speed, turning time left, phase]


func setup(wy: float) -> void:
	water_y = wy
	var deck := StandardMaterial3D.new()
	deck.albedo_color = Color(0.55, 0.4, 0.26)
	deck.roughness = 0.7
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.12, 0.16, 0.2)
	glass.metallic = 0.4
	glass.roughness = 0.15
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.94, 0.94, 0.92)
	white.roughness = 0.5
	for i in LANE_X.size():
		var hull := StandardMaterial3D.new()
		hull.albedo_color = COLORS[i]
		hull.roughness = 0.45
		var b := Node3D.new()
		b.scale = Vector3(1.6, 1.6, 1.6)
		add_child(b)
		_part(b, Vector3(2.4, 0.9, 6.4), Vector3(0, 0.25, 0), hull)
		_part(b, Vector3(1.6, 0.9, 1.6), Vector3(0, 0.25, -3.6), hull, Vector3(0, PI / 4.0, 0), Vector3(1.0, 1.0, 1.0))
		_part(b, Vector3(2.2, 0.1, 6.0), Vector3(0, 0.72, 0.1), deck)
		_part(b, Vector3(2.48, 0.14, 6.48), Vector3(0, 0.7, 0), white)
		_part(b, Vector3(1.7, 1.0, 2.6), Vector3(0, 1.25, 0.7), white)
		_part(b, Vector3(1.75, 0.42, 2.65), Vector3(0, 1.42, 0.7), glass)
		_part(b, Vector3(2.0, 0.12, 3.1), Vector3(0, 1.82, 0.75), hull)
		_part(b, Vector3(0.08, 1.1, 0.08), Vector3(0, 2.4, 1.9), white)
		var z := -ENDS + (2.0 * ENDS) * float(i) / LANE_X.size() + 80.0
		_boats.append([b, LANE_X[i], z, 1.0 if i % 2 == 0 else -1.0, SPEED[i], 0.0, float(i) * 1.7])
	_place(0.0)


func _part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO, _s := Vector3.ONE) -> void:
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)


func _process(delta: float) -> void:
	# screenshots hold the boats still so each view shows them where it expects
	_place(0.0 if OS.get_environment("SHOTS_ONLY") != "" else minf(delta, 0.1))


func _place(dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for bt in _boats:
		var node: Node3D = bt[0]
		var turning: float = bt[5]
		if turning > 0.0:
			turning -= dt
			bt[5] = turning
			if turning <= 0.0:
				bt[3] = -float(bt[3])
		else:
			bt[2] = float(bt[2]) + float(bt[3]) * float(bt[4]) * dt
			if absf(bt[2]) > ENDS and signf(bt[2]) == signf(bt[3]):
				bt[5] = 4.0
		# facing: -z is the bow; turning swings it round over the 4 s
		var yaw := 0.0 if float(bt[3]) < 0.0 else PI
		if float(bt[5]) > 0.0:
			yaw += PI * (1.0 - float(bt[5]) / 4.0)
		var ph: float = bt[6]
		node.position = Vector3(float(bt[1]), water_y + 0.05 * sin(t * 1.3 + ph), float(bt[2]))
		node.rotation = Vector3(0.02 * sin(t * 0.9 + ph), yaw, 0.03 * sin(t * 1.1 + ph * 2.0))
