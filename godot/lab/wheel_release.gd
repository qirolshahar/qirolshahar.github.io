extends RefCounted
## Gentra's detached tyre and rim. Fixed-rate cylinder/ground contacts are
## cached per mount failure so the renderer can seek in either direction.
const DT := 1.0/240.0
const MAX_STEPS := 1440
var positions := PackedVector3Array()
var orientations: Array[Quaternion] = []
var spins := PackedFloat32Array()
var floor_hits := PackedFloat32Array()

static func support(axis: Vector3, normal: Vector3, radius: float, half: float) -> Vector3:
	var axial := axis.dot(normal)
	var radial := normal-axis*axial
	# A curved tyre crown contacts toward the shoulder gradually. Treating
	# all of the tread as a sharp-edged cylinder undesirably locks it upright.
	var edge := half*signf(axial)*smoothstep(0.0,0.62,absf(axial))
	return radial.normalized()*radius + axis*edge

static func inertia_apply(vector: Vector3, axis: Vector3, spin_inverse: float, tilt_inverse: float) -> Vector3:
	var parallel := axis*axis.dot(vector)
	return parallel*spin_inverse+(vector-parallel)*tilt_inverse

static func collide(velocity: Vector3, angular: Vector3, offset: Vector3, normal: Vector3, axis: Vector3, inv_axial: float, inv_radial: float, mu: float, restitution: float) -> Array:
	var point_velocity := velocity+angular.cross(offset)
	var speed := point_velocity.dot(normal)
	if speed>=0.0: return [velocity,angular,0.0]
	# Unit mass: impulses below are normalized by wheel mass; inertia follows
	# the finite cylinder dimensions. No animated launch or forced bounce.
	var cross_normal := offset.cross(normal)
	var impulse := -(1.0+restitution)*speed/(1.0+cross_normal.dot(inertia_apply(cross_normal,axis,inv_axial,inv_radial)))
	var j := normal*impulse
	var slip := point_velocity-normal*speed
	if slip.length_squared()>0.000001:
		var tangent := slip.normalized()
		var arm := offset.cross(tangent)
		var effort := slip.length()/(1.0+arm.dot(inertia_apply(arm,axis,inv_axial,inv_radial)))
		j-=tangent*minf(effort,mu*impulse)
	return [velocity+j,angular+inertia_apply(offset.cross(j),axis,inv_axial,inv_radial),impulse]

func build(p: Vector3, basis: Basis, v: Vector3, angular: Vector3, spin0: float, radius: float, half: float, ground: float, wall: float, wall_center: float, wall_half: float) -> void:
	var inv_axial := 2.0/(radius*radius)
	var inv_radial := 12.0/(3.0*radius*radius+4.0*half*half)
	var q := basis.orthonormalized().get_rotation_quaternion()
	var spin := spin0
	for step in MAX_STEPS+1:
		var axis := q*Vector3.BACK
		var down := support(axis,Vector3.DOWN,radius,half)
		var floor_gap := ground-p.y-down.y
		if floor_gap>0.0:
			p.y+=floor_gap
		var front := support(axis,Vector3.RIGHT,radius,half)
		if absf(p.z-wall_center)<wall_half+radius and p.x+front.x>wall:
			p.x=minf(p.x,wall-front.x)
		positions.append(p)
		orientations.append(q)
		spins.append(spin)
		if step==MAX_STEPS: break
		var edge := angular.dot(axis)
		var body_turn := angular-axis*edge
		var angle := body_turn.length()*DT
		if angle>0.000001:
			q=(Quaternion(body_turn.normalized(),angle)*q).normalized()
		spin+=DT*edge
		v.y-=9.81*DT
		v*=exp(-0.034*DT)
		p+=v*DT
		axis=q*Vector3.BACK
		down=support(axis,Vector3.DOWN,radius,half)
		if p.y+down.y<=ground:
			p.y=ground-down.y
			var closing := -(v+angular.cross(down)).y
			var hit := collide(v,angular,down,Vector3.UP,axis,inv_axial,inv_radial,0.70,0.23 if closing>0.85 else 0.0)
			v=hit[0]
			angular=hit[1]
			if closing>0.55:
				floor_hits.append(float(step+1)*DT)
				floor_hits.append(closing)
				floor_hits.append(absf(axis.y))
			# Rolling resistance and loss when scrubbing on a sidewall.
			var side := pow(absf(axis.y),4.0)
			var damping := exp(-(0.65+6.5*side)*DT)
			v.x*=damping
			v.z*=damping
			angular*=exp(-(1.25+9.5*side)*DT)
		front=support(axis,Vector3.RIGHT,radius,half)
		if absf(p.z-wall_center)<wall_half+radius and p.x+front.x>wall:
			p.x=wall-front.x
			var barrier := collide(v,angular,front,Vector3.LEFT,axis,inv_axial,inv_radial,0.54,0.16)
			v=barrier[0]
			angular=barrier[1]
		if step>48 and p.y+down.y<=ground+0.001 and v.length_squared()<0.004 and angular.length_squared()<0.045 and absf(axis.y)>0.97:
			# The flat sidewall is now at rest. Resolve the last tiny tilt
			# without injecting another impact or retaining a visible shimmy.
			var align := Quaternion(axis,Vector3.UP*signf(axis.y))
			q=(align*q).normalized()
			p.y=ground+half
			positions.append(p)
			orientations.append(q)
			spins.append(spin)
			break

func at(age: float) -> Array:
	var f := clampf(age/DT,0.0,float(positions.size()-1))
	var i := int(f)
	var k := mini(i+1,positions.size()-1)
	return [positions[i].lerp(positions[k],f-i), Basis(orientations[i].slerp(orientations[k],f-i)), lerpf(spins[i],spins[k],f-i)]

