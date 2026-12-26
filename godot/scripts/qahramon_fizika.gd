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
static func add(skel: Skeleton3D) -> Dictionary:
	var out := {}
	if skel.find_bone("Zanjir_1") < 0:
		return out
	var tw := QahramonBurilish.new()
	tw.name = "QahramonBurilish"
	skel.add_child(tw)
	if not tw.setup(skel):
		tw.queue_free()
	for pair in [["qol", QahramonQol], ["jonli", QahramonJonli], ["nafas", QahramonNafas], ["inersiya", QahramonInersiya]]:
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
	sim.setting_count = SETS.size()
	for i in SETS.size():
		var s: Array = SETS[i]
		sim.set_root_bone_name(i, s[0])
		sim.set_end_bone_name(i, s[1])
		sim.set_root_bone(i, skel.find_bone(s[0]))
		sim.set_end_bone(i, skel.find_bone(s[1]))
		sim.set_stiffness(i, s[2])
		sim.set_drag(i, s[3])
		sim.set_gravity(i, s[4])
		sim.set_radius(i, 0.01)
	out["sim"] = sim
	return out
