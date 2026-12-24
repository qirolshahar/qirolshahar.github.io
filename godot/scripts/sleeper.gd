class_name Sleeper
extends RefCounted
## v117. A PC without a graphics card has little power, so it is spent only on what the player can see:
##  * tiny(): a thing is not drawn once it is only a few pixels tall on the screen;
##  * Rooms: the inside of a building sleeps until the camera comes close to it. From the street its walls, counters, lamps
##    and the bigger furniture are drawn; cups, chairs and people wake up on the way to the door.
## What is saved here goes to the picture itself: full size, smooth edges, the nearest car in full detail.

const TINY := 165.0        ## a thing of radius r is dropped past r * TINY metres: about 8 pixels tall on a laptop screen


## how far a thing can be seen at all: by its size, or by its mesh's size and the ground it is spread over
static func reach(g: GeometryInstance3D, k: float) -> float:
	var mmi := g as MultiMeshInstance3D
	if mmi:
		if mmi.multimesh == null or mmi.multimesh.mesh == null or mmi.multimesh.instance_count == 0:
			return 0.0
		var big := 0.0
		for i in mini(mmi.multimesh.instance_count, 12):
			big = maxf(big, (mmi.multimesh.get_instance_transform(i) as Transform3D).basis.get_scale().length() / sqrt(3.0))
		return mmi.multimesh.mesh.get_aabb().size.length() * 0.5 * big * k + mmi.get_aabb().size.length() * 0.5
	var lb := g as Label3D
	if lb:
		# lettering is there to be read: it goes when a letter is about 4 pixels tall (its own box is only known once drawn)
		return lb.font_size * lb.pixel_size * lb.global_transform.basis.get_scale().y * k
	return (g.global_transform.basis * g.get_aabb().size).abs().length() * 0.5 * k


## everything under a node is given an end by its size (one that is already nearer stays)
static func tiny(under: Node, k := TINY, least := 30.0) -> int:
	# A managed batch has paired near/far ranges and a preset-specific limit.
	# Overriding one of these would cause gaps or reset quality on one side.
	var n := 0
	for ch in under.find_children("*", "GeometryInstance3D", true, false):
		var g := ch as GeometryInstance3D
		if not (g is MeshInstance3D or g is MultiMeshInstance3D or g is Label3D) or g.has_meta("keep") or g.has_meta("managed_lod"):
			continue
		if g is MultiMeshInstance3D and ((g as MultiMeshInstance3D).multimesh == null or (g as MultiMeshInstance3D).multimesh.use_custom_data):
			continue                        # the houses: seen from the hills
		var r := maxf(reach(g, k), least * (2.0 if g is Label3D else 1.0))      # a floating title says where to go
		if r > 1500.0 or (g.visibility_range_end > 0.0 and g.visibility_range_end <= r):
			continue
		g.visibility_range_end = r
		g.visibility_range_end_margin = r * 0.08
		n += 1
	return n


class Rooms:
	const WAKE := 10.0         ## metres from the building's outer wall at which its inside wakes up
	const STREET := 42.0       ## seen from the street a thing of radius r is dropped past r * STREET metres
	const PEOPLE := 24.0       ## people inside, seen from the street
	var _root: Node3D
	var _box := AABB()         ## the building in its own frame
	var _things: Array = []    ## [node, range from the street, range when awake]
	var awake := true

	func _init(place: Dictionary) -> void:
		_root = place.root
		var h: Vector3 = place.half
		_box = AABB(Vector3(-h.x, -1.0, -h.z), Vector3(h.x * 2.0, h.y + 1.0, h.z * 2.0))
		var people := {}
		for n in place.staff + place.people:
			people[n] = true
		for lk in place.get("looks", []):
			people[lk[0]] = true
		var seen := {}
		for n in people:
			for ch in (n as Node).find_children("*", "GeometryInstance3D", true, false):
				seen[ch] = true
				_things.append([ch, PEOPLE, (ch as GeometryInstance3D).visibility_range_end])
		for ch in _root.find_children("*", "GeometryInstance3D", true, false):
			var g := ch as GeometryInstance3D
			if seen.has(g) or g.has_meta("shell") or not (g is MeshInstance3D or g is Label3D or g is MultiMeshInstance3D):
				continue
			var at := _root.to_local(g.global_position)
			var full := g.visibility_range_end if g.visibility_range_end > 0.0 else 450.0
			# what stands outside the walls, or is seen from afar (signs, the lift's cabin), only follows its own size
			var far := maxf(Sleeper.reach(g, Sleeper.TINY), 25.0)
			if _box.grow(-0.4).has_point(at):
				far = maxf(Sleeper.reach(g, STREET), 7.0)
			_things.append([g, minf(far, full), minf(full, maxf(Sleeper.reach(g, Sleeper.TINY), 25.0))])
		wake(false)

	func wake(on: bool) -> void:
		if on == awake:
			return
		awake = on
		for t in _things:
			if is_instance_valid(t[0]):
				(t[0] as GeometryInstance3D).visibility_range_end = t[2] if on else t[1]

	## how far a point is from the building
	func off(p: Vector3) -> float:
		var l := _root.to_local(p)
		var e := _box.end
		var b := _box.position
		return Vector3(maxf(maxf(b.x - l.x, l.x - e.x), 0.0), maxf(maxf(b.y - l.y, l.y - e.y), 0.0), maxf(maxf(b.z - l.z, l.z - e.z), 0.0)).length()

	func tick(eye: Vector3) -> void:
		var d := off(eye)
		if awake and d > WAKE + 3.0:
			wake(false)
		elif not awake and d < WAKE:
			wake(true)
