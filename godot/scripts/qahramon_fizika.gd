class_name QahramonFizika
extends RefCounted
## The hero's light physics and small body layers (v130): the chain and the vest's hem swing, the chest and belly
## give a little with each step (SpringBoneSimulator3D, six short chains), the forearm shares the hand's twist,
## the arms sit right for his build with relaxed fingers, each step differs a little, and he breathes.
## About nothing on built-in graphics: six two-bone chains and a few bones turned per frame.
const SETS := [
	# root bone, tip bone, stiffness, drag, gravity
	["Zanjir_1", "Zanjir_uch", 3.0, 0.45, 0.05],
	["Mayka_Old", "Mayka_Old_uch", 3.5, 0.5, 0.0],
	["Mayka_Orqa", "Mayka_Orqa_uch", 3.5, 0.5, 0.0],
	["Kokrak_L", "Kokrak_L_uch", 6.0, 0.6, 0.0],
	["Kokrak_R", "Kokrak_R_uch", 6.0, 0.6, 0.0],
	["Qorin", "Qorin_uch", 5.0, 0.6, 0.0],
]

## returns {qol, jonli, nafas, inersiya, sim} (any may be missing) so the player can tune them by speed
## v152: the rebuilt hero's clothes: the vest's hem (a ring of eight), four strips round each trouser leg, two on each thigh
const CLOTH := [["Etak_%d", 8, 2.6, 0.42, 0.12], ["Pocha_L%d", 4, 5.0, 0.55, 0.10], ["Pocha_R%d", 4, 5.0, 0.55, 0.10], ["Son_L%d", 2, 4.0, 0.5, 0.05], ["Son_R%d", 2, 4.0, 0.5, 0.05]]
static func add(skel: Skeleton3D) -> Dictionary:
	var out := {}
	if skel.find_bone("Zanjir_1") < 0:
		return out
	var sets: Array = []
	for s in SETS:
		if skel.find_bone(s[0]) >= 0 and not (skel.find_bone("Etak_0") >= 0 and String(s[0]).begins_with("Mayka")):
			sets.append(s)
	for c in CLOTH:
		for k in c[1]:
			if skel.find_bone(c[0] % k) >= 0:
				sets.append([c[0] % k, (c[0] % k) + "_uch", c[2], c[3], c[4]])
	var tw := QahramonBurilish.new()
	tw.name = "QahramonBurilish"
	skel.add_child(tw)
	if not tw.setup(skel):
		tw.queue_free()
	for pair in [["qol", QahramonQol], ["jonli", QahramonJonli], ["nafas", QahramonNafas], ["inersiya", QahramonInersiya], ["koz", QahramonKoz]]:
		var m: SkeletonModifier3D = pair[1].new()
		m.name = "Qahramon_" + pair[0]
		skel.add_child(m)
		if m.setup(skel):
			out[pair[0]] = m
		else:
			m.queue_free()
	var sim := SpringBoneSimulator3D.new()
	sim.name = "QahramonFizika"
	skel.add_child(sim)
	sim.setting_count = sets.size()
	for i in sets.size():
		var s: Array = sets[i]
		sim.set_root_bone_name(i, s[0])
		sim.set_end_bone_name(i, s[1])
		sim.set_root_bone(i, skel.find_bone(s[0]))
		sim.set_end_bone(i, skel.find_bone(s[1]))
		sim.set_stiffness(i, s[2])
		sim.set_drag(i, s[3])
		sim.set_gravity(i, s[4])
		sim.set_radius(i, 0.7 if String(s[0]).begins_with("Etak") else 0.01)
		sim.set_enable_all_child_collisions(i, String(s[0]).begins_with("Etak"))
	if skel.find_bone("Etak_0") >= 0:
		_body(sim, skel)
	out["sim"] = sim
	return out


## v152: what the vest's hem lies on: the hips and both thighs (centimetres, the skeleton's own measure), so that a raised
## knee lifts the cloth instead of going through it
static func _body(sim: SpringBoneSimulator3D, skel: Skeleton3D) -> void:
	var ax := QahramonAxes.of(skel)
	if ax.is_empty():
		return
	for e in [["Hips", ax.left, Vector3(0, 0, 0), 12.6, 39.0], ["LeftUpLeg", Vector3.ZERO, Vector3(19.0, 0, 0), 10.2, 50.0], ["RightUpLeg", Vector3.ZERO, Vector3(19.0, 0, 0), 10.2, 50.0]]:
		var b := skel.find_bone(e[0])
		var c := SpringBoneCollisionCapsule3D.new()
		c.radius = e[3]
		c.height = e[4]
		sim.add_child(c)
		c.bone_name = e[0]
		c.bone = b
		var along := Vector3(1, 0, 0)
		if e[0] == "Hips":
			along = skel.get_bone_global_rest(b).basis.orthonormalized().inverse() * (e[1] as Vector3)
		c.rotation_offset = Quaternion(Vector3.UP, along)
		c.position_offset = e[2]

