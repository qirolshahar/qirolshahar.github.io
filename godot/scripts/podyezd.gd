extends RefCounted
## A block of flats you can walk into, next door to the player's own flat: five floors on a stair hall (a "podyezd").
## In through the steel front door with its intercom: a lobby with post boxes and a notice board, then a switchback
## concrete stair with a handrail up every floor to a stair-house on the roof. On each landing two flat doors with their
## numbers; two neighbours leave theirs open (flat 4 on the 2nd floor, flat 7 on the 4th), furnished with a living room
## and kitchen and a bedroom, with real windows onto the street. The roof has a parapet, water tanks, air-conditioners,
## dishes, a washing line and a bench with a view. The other flats have curtains behind their glass.
## Built by Interiors.add_podyezd; everything is in the building's local frame (the entrance faces +Z).

const K := preload("res://scripts/meshkit.gd")

const W := 20.0
const D := 14.0
const F := 0.12                    ## the ground floor's top
const ST := 3.2                    ## one storey
const FLOORS := 5
const ROOF := F + ST * FLOORS      ## the roof's top
const CORE := [-3.0, -6.83, 3.0, 0.8]  ## the stairwell: the hole in every floor over the ground one
const FOOT := 0.8                  ## where each flight leaves a landing (z)
const HEAD := -4.2                 ## where it reaches the half landing
const DOOR_Z := 6.1                ## the flat doors on the landings (centre, along z)
const DOOR_W := 1.1
const OPEN := [[1, 1], [3, -1]]    ## [floor, side] of the flats whose door is open: 2nd floor right, 4th floor left
const HOUSE_DOOR := [0.9, 2.1]     ## the roof door, x
const HOUSE_Z := 2.4               ## the front of the stair-house on the roof


static func lv(k: int) -> float:
	return ROOF if k >= FLOORS else F + k * ST


static func levels() -> Array:
	var a: Array = []
	for k in FLOORS:
		a.append(lv(k))
	return a


static func flat_no(k: int, side: int) -> int:
	return k * 2 + (1 if side < 0 else 2)


static func is_open(k: int, side: int) -> bool:
	for o in OPEN:
		if int(o[0]) == k and int(o[1]) == side:
			return true
	return false


# ---------------------------------------------------------------- routes (local points to walk through, for the tests)
## from the landing of floor k, up both flights to the landing of floor k + 1 (k = FLOORS - 1: up into the stair-house)
static func climb(k: int) -> Array:
	var L := lv(k)
	return [Vector3(-1.5, L, 1.6), Vector3(-1.5, L + ST * 0.5, -5.4), Vector3(1.5, L + ST * 0.5, -5.4),
		Vector3(1.5, lv(k + 1), 1.5)]


static func in_route() -> Array:
	return [Vector3(0, F, 4.0), Vector3(-1.5, F, 2.0)]


## from the street into the open flat on floor k (side s), as far as its living room
static func flat_route(k: int, s: int) -> Array:
	var r := in_route()
	for i in k:
		r += climb(i)
	var L := lv(k)
	r += [Vector3(s * 1.9, L, DOOR_Z + 0.1), Vector3(s * 4.6, L, DOOR_Z + 0.1), Vector3(s * 6.3, L, 3.8)]
	return r


## from inside the open flat on floor k (side s) up to the roof
static func roof_route(k: int, s: int) -> Array:
	var L := lv(k)
	var r: Array = [Vector3(s * 6.4, L, 4.6), Vector3(s * 4.6, L, DOOR_Z + 0.1), Vector3(s * 1.9, L, DOOR_Z + 0.1),
		Vector3(-1.5, L, 2.0)]
	for i in range(k, FLOORS):
		r += climb(i)
	r += [Vector3(1.6, ROOF, 1.9), Vector3(1.6, ROOF, 4.6)]
	return r


# ---------------------------------------------------------------- drawing helpers
## the visible pieces of a flat wall with rectangular openings (Rect2 in (along, y)). along_x: the wall runs along x at
## z = plane, else along z at x = plane. Cells between the openings are merged into as few boxes as possible.
static func wall(st: SurfaceTool, along_x: bool, plane: float, a0: float, a1: float, y0: float, y1: float,
		holes: Array, th: float, col: Color) -> void:
	var xs: Array = [a0, a1]
	var ys: Array = [y0, y1]
	var hs: Array = []
	for h in holes:
		var r: Rect2 = h
		if r.position.x >= a1 or r.end.x <= a0 or r.position.y >= y1 or r.end.y <= y0:
			continue
		hs.append(r)
		xs.append(clampf(r.position.x, a0, a1))
		xs.append(clampf(r.end.x, a0, a1))
		ys.append(clampf(r.position.y, y0, y1))
		ys.append(clampf(r.end.y, y0, y1))
	xs.sort()
	ys.sort()
	for j in ys.size() - 1:
		var ya: float = ys[j]
		var yb: float = ys[j + 1]
		if yb - ya < 0.001:
			continue
		var ym := (ya + yb) * 0.5
		var have := false
		var from := 0.0
		for i in xs.size() - 1:
			var xa: float = xs[i]
			var xb: float = xs[i + 1]
			if xb - xa < 0.001:
				continue
			var hole := false
			for r in hs:
				if (r as Rect2).has_point(Vector2((xa + xb) * 0.5, ym)):
					hole = true
					break
			if hole:
				if have:
					_piece(st, along_x, plane, from, xa, ya, yb, th, col)
					have = false
			elif not have:
				from = xa
				have = true
		if have:
			_piece(st, along_x, plane, from, float(xs[xs.size() - 1]), ya, yb, th, col)


static func _piece(st: SurfaceTool, along_x: bool, plane: float, a: float, b: float, ya: float, yb: float, th: float, col: Color) -> void:
	if along_x:
		K.box(st, Vector3((a + b) * 0.5, (ya + yb) * 0.5, plane), Vector3(b - a, yb - ya, th), col)
	else:
		K.box(st, Vector3(plane, (ya + yb) * 0.5, (a + b) * 0.5), Vector3(th, yb - ya, b - a), col)


## a box along a slope from a to c (x across, the slope in y/z), w wide, its top surface `up` above the a-c line
static func slope_box(st: SurfaceTool, a: Vector3, c: Vector3, w: float, h: float, up: float, col: Color) -> void:
	var bs := Basis.looking_at(-(c - a).normalized(), Vector3.UP)
	var mid := (a + c) * 0.5 + bs.y * (up - h * 0.5)
	K.box(st, Vector3.ZERO, Vector3(w, h, a.distance_to(c)), col, 0.0, Transform3D(bs, mid))


# ---------------------------------------------------------------- the building
static func build(it: Node, b, at: Transform3D) -> Dictionary:
	b.root = Node3D.new()
	b.root.transform = at
	it.add_child(b.root)
	b.body = StaticBody3D.new()
	b.root.add_child(b.body)
	it._baked(b, "podyezd", Vector3(W * 0.5 + 0.6, ROOF + 3.2, D * 0.5 + 0.8))
	var hw := W * 0.5
	var hd := D * 0.5
	var render := K.lin("e4d8c2")     # warm render
	var accent := K.lin("b4653f")     # terracotta on the stair column
	var stone := K.lin("6d665e")
	var trim := K.lin("f4efe6")
	var frame := K.lin("f7f5f0")
	var glass := K.lin("a9c3cf")
	var lime := K.lin("f1ede4")       # whitewash in the hall
	var dado := K.lin("6c9a8b")       # the painted lower half of the hall walls
	var place := {"kind": "podyezd", "root": b.root, "doors": [], "half": Vector3(hw, ROOF, hd), "levels": levels(),
		"top": ROOF, "staff": [], "people": [], "robbed": 999999.0, "fear": 0.0, "swing": [], "note_t": 0.0,
		"was_in": false}
	var rng := RandomNumberGenerator.new()
	rng.seed = 6710

	# --- floors: the ground slab, a slab with the stairwell open at every floor above, the roof
	b.solid(true, "marble", Vector3(0, F * 0.5, 0), Vector3(W, F, D), K.lin("cfc8bb"))
	for k in range(1, FLOORS):
		it._slab(b, lv(k), hw, hd, [CORE], "matte", K.lin("bdb8ae"))
	it._slab(b, ROOF, hw, hd, [CORE], "matte", K.lin("6a6864"))
	var rf: SurfaceTool = b.st(false, "matte")
	var tar := K.lin("5c5b58")
	K.box(rf, Vector3(0, ROOF - 0.15, (FOOT + hd) * 0.5), Vector3(W, 0.3, hd - FOOT), tar)
	for sx in [-1.0, 1.0]:
		K.box(rf, Vector3(sx * (hw + 3.0) * 0.5, ROOF - 0.15, (-hd + FOOT) * 0.5), Vector3(hw - 3.0, 0.3, hd + FOOT), tar)
	# terrazzo on the landings, a darker border
	for k in FLOORS:
		var L := lv(k)
		b.box(true, "marble", Vector3(0, L + 0.006, (FOOT + 6.83) * 0.5), Vector3(5.98, 0.012, 6.83 - FOOT), K.lin("d9d2c4"))
		b.box(true, "marble", Vector3(0, L + 0.008, FOOT + 0.12), Vector3(5.98, 0.012, 0.2), K.lin("8c7f70"))

	# --- the outside walls, with the windows cut out of them
	var wins: Array = []          # [along_x, plane, out, Rect2, open (see through), flat side or 0]
	for k in FLOORS:
		var L := lv(k)
		for zf in [hd, -hd]:
			for x in [-8.0, -5.0, 5.0, 8.0]:
				var side := 1 if x > 0.0 else -1
				wins.append([true, zf, signf(zf), Rect2(x - 0.75, L + 0.9, 1.5, 1.5), is_open(k, side), side])
		for xs in [hw, -hw]:
			var side2 := 1 if xs > 0.0 else -1
			for z in [-4.0, 0.0, 4.0]:
				wins.append([false, xs, signf(xs), Rect2(z - 0.75, L + 0.9, 1.5, 1.5), is_open(k, side2), side2])
		if k > 0:
			wins.append([true, hd, 1.0, Rect2(-0.9, L + 1.0, 1.8, 1.3), true, 0])
		if k < FLOORS - 1:
			wins.append([true, -hd, -1.0, Rect2(-1.0, L + ST * 0.5 + 0.9, 2.0, 1.2), true, 0])
	var door_hole := Rect2(-0.75, F, 1.5, 2.3)
	var ext: SurfaceTool = b.st(false, "matte")
	for zf in [hd, -hd]:
		var holes: Array = []
		for w in wins:
			if w[0] and float(w[1]) == zf:
				holes.append(w[3])
		if zf > 0.0:
			holes.append(door_hole)
		wall(ext, true, zf, -hw - 0.15, -3.0, 0.0, ROOF, holes, 0.3, render)
		wall(ext, true, zf, -3.0, 3.0, 0.0, ROOF, holes, 0.3, accent)
		wall(ext, true, zf, 3.0, hw + 0.15, 0.0, ROOF, holes, 0.3, render)
	for xs in [hw, -hw]:
		var holes2: Array = []
		for w in wins:
			if not w[0] and float(w[1]) == xs:
				holes2.append(w[3])
		wall(ext, false, xs, -hd, hd, 0.0, ROOF, holes2, 0.3, render)
	# what keeps you in: the walls whole (the windows are glass), the front with the door's opening
	it._coll(b, Vector3((-hw - 0.15 - 0.75) * 0.5, ROOF * 0.5, hd), Vector3(hw + 0.15 - 0.75, ROOF, 0.3))
	it._coll(b, Vector3((hw + 0.15 + 0.75) * 0.5, ROOF * 0.5, hd), Vector3(hw + 0.15 - 0.75, ROOF, 0.3))
	it._coll(b, Vector3(0, (F + 2.3 + ROOF) * 0.5, hd), Vector3(1.5, ROOF - F - 2.3, 0.3))
	it._coll(b, Vector3(0, ROOF * 0.5, -hd), Vector3(W + 0.3, ROOF, 0.3))
	for xs in [hw, -hw]:
		it._coll(b, Vector3(xs, ROOF * 0.5, 0), Vector3(0.3, ROOF, D))
	# the windows: a white frame with a mullion, glass, a sill; the closed flats have curtains and a dark room behind
	var fr: SurfaceTool = b.st(false, "paint")
	var gl: SurfaceTool = b.st(false, "glass")
	var curtains := [K.lin("c9b48f"), K.lin("8fa7b8"), K.lin("b5735e"), K.lin("e8e2d6"), K.lin("9c8fb0"), K.lin("d8c58a")]
	for w in wins:
		var ax: bool = w[0]
		var pl: float = w[1]
		var o: float = w[2]
		var r: Rect2 = w[3]
		var c := r.get_center()
		var face := pl + o * 0.1
		var fx := func(a: float, y: float, dz: float, sa: float, sy: float, sd: float, st: SurfaceTool, col: Color) -> void:
			if ax:
				K.box(st, Vector3(a, y, face + o * dz), Vector3(sa, sy, sd), col)
			else:
				K.box(st, Vector3(face + o * dz, y, a), Vector3(sd, sy, sa), col)
		fx.call(c.x, r.position.y + 0.03, 0.0, r.size.x, 0.06, 0.12, fr, frame)
		fx.call(c.x, r.end.y - 0.03, 0.0, r.size.x, 0.06, 0.12, fr, frame)
		fx.call(r.position.x + 0.03, c.y, 0.0, 0.06, r.size.y, 0.12, fr, frame)
		fx.call(r.end.x - 0.03, c.y, 0.0, 0.06, r.size.y, 0.12, fr, frame)
		fx.call(c.x, c.y, 0.0, 0.05, r.size.y, 0.1, fr, frame)
		fx.call(c.x, r.position.y - 0.04, 0.12, r.size.x + 0.2, 0.06, 0.24, ext, trim)
		fx.call(c.x, c.y, -0.02, r.size.x - 0.1, r.size.y - 0.1, 0.02, gl, glass)
		if ax:
			it._coll(b, Vector3(c.x, c.y, pl), Vector3(r.size.x, r.size.y, 0.1))
		if not w[4]:
			fx.call(c.x, c.y, -0.24, r.size.x - 0.06, r.size.y - 0.06, 0.02, ext, K.lin("2a2a2c"))
			var cc: Color = curtains[rng.randi() % curtains.size()]
			var gap := rng.randf_range(0.05, 0.5)
			var half := (r.size.x - 0.1 - gap) * 0.5
			for e in [-1.0, 1.0]:
				fx.call(c.x + e * (gap * 0.5 + half * 0.5), c.y, -0.18, half, r.size.y - 0.1, 0.02, ext, cc)
			if rng.randf() < 0.3:
				# an air-conditioner under some windows, its pipe running up to the frame
				var ac := c.x + (0.35 if rng.randf() < 0.5 else -0.35)
				fx.call(ac, r.position.y - 0.45, 0.32, 0.8, 0.55, 0.3, ext, K.lin("eef0ef"))
				fx.call(ac, r.position.y - 0.45, 0.48, 0.42, 0.42, 0.01, ext, K.lin("8d9295"))
	# a plinth, bands at each floor (not across the stair windows at the back), the roof's parapet with a cap
	var band: SurfaceTool = b.st(false, "matte")
	for zf in [hd, -hd]:
		K.box(band, Vector3(0, 0.35, zf + signf(zf) * 0.02), Vector3(W + 0.36, 0.7, 0.34), stone)
	for xs in [hw, -hw]:
		K.box(band, Vector3(xs + signf(xs) * 0.02, 0.35, 0), Vector3(0.34, 0.7, D + 0.36), stone)
	for k in range(1, FLOORS + 1):
		var y := lv(k) - 0.08
		K.box(band, Vector3(0, y, hd + 0.04), Vector3(W + 0.42, 0.16, 0.12), trim)
		for sx in [-1.0, 1.0]:
			K.box(band, Vector3(sx * (hw + 3.0) * 0.5 + sx * 0.1, y, -hd - 0.04), Vector3(hw - 3.0 + 0.22, 0.16, 0.12), trim)
		for xs in [hw, -hw]:
			K.box(band, Vector3(xs + signf(xs) * 0.04, y, 0), Vector3(0.12, 0.16, D + 0.42), trim)
	for zf in [hd, -hd]:
		b.solid(false, "matte", Vector3(0, ROOF + 0.55, zf), Vector3(W + 0.3, 1.1, 0.3), render)
		b.box(false, "matte", Vector3(0, ROOF + 1.13, zf), Vector3(W + 0.42, 0.08, 0.42), trim)
	for xs in [hw, -hw]:
		b.solid(false, "matte", Vector3(xs, ROOF + 0.55, 0), Vector3(0.3, 1.1, D), render)
		b.box(false, "matte", Vector3(xs, ROOF + 1.13, 0), Vector3(0.42, 0.08, D + 0.42), trim)
	# drainpipes down the corners at the front
	for sx in [-1.0, 1.0]:
		K.tube(b.st(false, "paint"), Vector3(sx * (hw - 0.25), 0.1, hd + 0.25), Vector3(sx * (hw - 0.25), ROOF + 0.9, hd + 0.25), 0.06, 0.06, 8, K.lin("9a9a94"))

	# --- the entrance: a step, a canopy with a lamp, the steel door with its intercom, the number, a sign
	b.solid(false, "matte", Vector3(0, 0.08, hd + 0.8), Vector3(2.8, 0.16, 1.3), stone)
	b.box(false, "matte", Vector3(0, F + 2.75, hd + 0.75), Vector3(2.8, 0.14, 1.5), K.lin("dad3c6"))
	b.box(false, "glow", Vector3(0, F + 2.67, hd + 0.9), Vector3(0.4, 0.02, 0.4), K.lin("ffe2b0"))
	var dom: SurfaceTool = b.st(false, "steel")
	K.box(dom, Vector3(1.15, F + 1.4, hd + 0.18), Vector3(0.22, 0.34, 0.05), K.lin("8f969c"))
	for kk in 9:
		K.box(dom, Vector3(1.08 + (kk % 3) * 0.07, F + 1.33 + (kk / 3) * 0.06, hd + 0.21), Vector3(0.045, 0.035, 0.01), K.lin("2b2e31"))
	K.box(b.st(false, "glow"), Vector3(1.15, F + 1.52, hd + 0.21), Vector3(0.14, 0.05, 0.01), K.lin("7fd0ff"))
	it._label(b.root, "DOMOFON", Vector3(1.15, F + 1.64, hd + 0.21), 7, Color(0.15, 0.16, 0.18))
	b.box(false, "paint", Vector3(0, F + 3.62, hd + 0.17), Vector3(2.6, 0.46, 0.05), K.lin("23272c"))
	it._label(b.root, "1-PODYEZD   ·   Kv. 1–10", Vector3(0, F + 3.62, hd + 0.2), 22, Color(0.98, 0.92, 0.75))
	b.box(false, "paint", Vector3(-2.3, F + 2.5, hd + 0.17), Vector3(0.6, 0.45, 0.04), K.lin("2f5d8a"))
	it._label(b.root, "14", Vector3(-2.3, F + 2.5, hd + 0.2), 34, Color(1, 1, 1))
	# the stair-house on the roof, with its own door out
	var sh: SurfaceTool = b.st(false, "matte")
	var R := ROOF
	for sx in [-1.0, 1.0]:
		b.solid(false, "matte", Vector3(sx * 3.125, R + 1.5, (-hd + HOUSE_Z + 0.25) * 0.5), Vector3(0.25, 3.0, HOUSE_Z + 0.25 + hd), accent)
	b.solid(false, "matte", Vector3(0, R + 1.5, -hd), Vector3(6.5, 3.0, 0.3), accent)
	var hz := HOUSE_Z + 0.125
	b.solid(false, "matte", Vector3((-3.25 + HOUSE_DOOR[0]) * 0.5, R + 1.5, hz), Vector3(HOUSE_DOOR[0] + 3.25, 3.0, 0.25), accent)
	b.solid(false, "matte", Vector3((3.25 + HOUSE_DOOR[1]) * 0.5, R + 1.5, hz), Vector3(3.25 - HOUSE_DOOR[1], 3.0, 0.25), accent)
	b.solid(false, "matte", Vector3((HOUSE_DOOR[0] + HOUSE_DOOR[1]) * 0.5, R + 2.6, hz), Vector3(HOUSE_DOOR[1] - HOUSE_DOOR[0], 0.8, 0.25), accent)
	b.solid(false, "matte", Vector3(0, R + 3.1, (-hd + HOUSE_Z) * 0.5 + 0.05), Vector3(6.7, 0.2, HOUSE_Z + hd + 0.5), K.lin("8c8a86"))
	b.box(true, "matte", Vector3(0, R + 2.99, (-hd + HOUSE_Z) * 0.5), Vector3(6.0, 0.02, HOUSE_Z + hd), lime)
	for sx in [-1.0, 1.0]:
		b.box(true, "matte", Vector3(sx * 2.99, R + 1.5, (-hd + HOUSE_Z) * 0.5), Vector3(0.02, 3.0, HOUSE_Z + hd - 0.3), lime)
	K.box(sh, Vector3(1.5, R + 2.15, HOUSE_Z + 0.4), Vector3(1.6, 0.08, 0.5), K.lin("8c8a86"))
	b.box(false, "glow", Vector3(1.5, R + 2.1, HOUSE_Z + 0.45), Vector3(0.25, 0.02, 0.25), K.lin("ffe2b0"))
	b.box(true, "glow", Vector3(0, R + 2.97, -1.0), Vector3(0.5, 0.02, 0.5), K.lin("fff3e0"))

	# --- the stair hall: walls to the flats with their doors, painted below and whitewashed above
	var hall: SurfaceTool = b.st(true, "matte")
	for k in FLOORS:
		var L := lv(k)
		var top := lv(k + 1)
		for s in [-1, 1]:
			var x: float = s * 3.07
			var dh := Rect2(DOOR_Z - DOOR_W * 0.5, L, DOOR_W, 2.15)
			wall(hall, false, x, -6.85, 6.85, L, top, [dh], 0.14, lime)
			wall(hall, false, s * 2.995, -6.85, 6.85, L, L + 1.25, [dh], 0.01, dado)
			wall(b.st(true, "paint"), false, s * 2.99, -6.85, 6.85, L + 1.25, L + 1.29, [dh], 0.01, K.lin("3f5f55"))
			it._coll(b, Vector3(x, (L + top) * 0.5, (-6.85 + DOOR_Z - DOOR_W * 0.5) * 0.5), Vector3(0.14, top - L, DOOR_Z - DOOR_W * 0.5 + 6.85))
			it._coll(b, Vector3(x, (L + top) * 0.5, (6.85 + DOOR_Z + DOOR_W * 0.5) * 0.5), Vector3(0.14, top - L, 6.85 - DOOR_Z - DOOR_W * 0.5))
			it._coll(b, Vector3(x, (L + 2.15 + top) * 0.5, DOOR_Z), Vector3(0.14, top - L - 2.15, DOOR_W))
			# the door frame on the hall side, the flat's number over it
			var dfr: SurfaceTool = b.st(true, "wood")
			for e in [-1.0, 1.0]:
				K.box(dfr, Vector3(s * 2.98, L + 1.1, DOOR_Z + e * (DOOR_W * 0.5 + 0.04)), Vector3(0.05, 2.2, 0.08), K.lin("6b4a32"))
			K.box(dfr, Vector3(s * 2.98, L + 2.21, DOOR_Z), Vector3(0.05, 0.08, DOOR_W + 0.16), K.lin("6b4a32"))
			it._in_label(b, "Kv. %d" % flat_no(k, s), Vector3(s * 2.97, L + 2.45, DOOR_Z), 20, Color(0.2, 0.2, 0.22), -s * PI * 0.5)
			# a doormat
			b.box(true, "matte", Vector3(s * 2.45, L + 0.02, DOOR_Z), Vector3(0.6, 0.02, 0.95), [K.lin("6b3f2a"), K.lin("3d4a5c"), K.lin("4a5a3a")][(k + s + 2) % 3])
			if is_open(k, s):
				place.swing.append(_swing_door(it, b, Vector3(x, L, DOOR_Z - DOOR_W * 0.5), DOOR_W, -PI * 0.5, float(s), K.lin("7a5232"), "Kv. %d" % flat_no(k, s)))
			else:
				# a padded door with a peephole and a bell, shut
				b.solid(true, "paint", Vector3(x, L + 1.06, DOOR_Z), Vector3(0.1, 2.12, DOOR_W - 0.04), [K.lin("5a2f22"), K.lin("3b2a22"), K.lin("6a6e72"), K.lin("4d3a2a")][(k * 2 + s + 1) % 4])
				var dd: SurfaceTool = b.st(true, "steel")
				K.box(dd, Vector3(s * 3.015, L + 1.0, DOOR_Z - s * 0.0 + 0.38), Vector3(0.04, 0.04, 0.14), K.lin("d4b46a"))
				K.box(dd, Vector3(s * 3.015, L + 1.55, DOOR_Z), Vector3(0.02, 0.05, 0.05), K.lin("1a1a1a"))
				K.box(dd, Vector3(s * 2.99, L + 1.45, DOOR_Z + DOOR_W * 0.5 + 0.25), Vector3(0.02, 0.08, 0.06), K.lin("f2f2f2"))
		# the floor's number, a lamp under the ceiling over the landing and over the half landing
		it._in_label(b, "%d-qavat" % (k + 1), Vector3(-2.98, L + 2.35, 1.6), 24, Color(0.15, 0.35, 0.3), PI * 0.5)
		if k < FLOORS - 1:
			b.box(true, "glow", Vector3(0, lv(k + 1) - 0.32, 4.0), Vector3(0.45, 0.03, 0.45), K.lin("fff3e0"))
		else:
			b.box(true, "glow", Vector3(0, ROOF - 0.32, 4.0), Vector3(0.45, 0.03, 0.45), K.lin("fff3e0"))
	# the hall's own sides of the outside walls (front and back between the stair columns), whitewashed
	var hholes: Array = []
	var bholes: Array = []
	for w in wins:
		if w[0] and int(w[5]) == 0:
			(hholes if float(w[1]) > 0.0 else bholes).append(w[3])
	hholes.append(door_hole)
	wall(hall, true, hd - 0.16, -3.0, 3.0, 0.0, ROOF, hholes, 0.02, lime)
	wall(hall, true, -hd + 0.16, -3.0, 3.0, 0.0, ROOF, bholes, 0.02, lime)

	# --- the stairs: two flights to a floor, a half landing between them, the steel balusters and a wooden handrail
	for k in FLOORS:
		var L := lv(k)
		var M := L + ST * 0.5
		_flight(it, b, -2.9, -0.1, FOOT, L, HEAD, M, -0.14)
		_flight(it, b, 0.1, 2.9, HEAD, M, FOOT, lv(k + 1), 0.14)
		if k == 0:
			# under the first half landing and the flight over it: a storeroom, walled in
			b.solid(true, "matte", Vector3(0, (F + M) * 0.5, (-6.83 + HEAD) * 0.5), Vector3(6.0, M - F, HEAD + 6.83), lime)
			b.solid(true, "matte", Vector3(1.5, (F + 1.4) * 0.5, (HEAD + FOOT) * 0.5), Vector3(2.8, 1.4, FOOT - HEAD), lime)
			b.solid(true, "matte", Vector3(1.5, (F + lv(1) - 0.35) * 0.5, FOOT - 0.06), Vector3(2.8, lv(1) - 0.35 - F, 0.12), lime)
			b.box(true, "paint", Vector3(1.5, F + 1.0, FOOT + 0.01), Vector3(0.8, 1.9, 0.02), K.lin("5b6c63"))
			b.box(true, "matte", Vector3(1.5, F + 0.6, FOOT + 0.02), Vector3(0.82, 1.2, 0.01), dado)
			var under: SurfaceTool = b.st(true, "matte")
			for px in [0.14, -0.14]:
				var p0 := Vector3(px, F, HEAD) if px > 0.0 else Vector3(px, F, FOOT)
				var p1 := Vector3(px, F, FOOT) if px > 0.0 else Vector3(px, F, HEAD)
				var p2 := Vector3(px, lv(1) - 0.3, FOOT) if px > 0.0 else Vector3(px, M - 0.25, HEAD)
				var p3 := Vector3(px, M - 0.3, HEAD) if px > 0.0 else Vector3(px, F, HEAD)
				K.quad(under, p0, p1, p2, p3, Vector3(signf(px), 0, 0), lime)
				K.quad(under, p0, p3, p2, p1, Vector3(-signf(px), 0, 0), lime)
		else:
			b.solid(true, "matte", Vector3(0, M - 0.1, (-6.83 + HEAD) * 0.5), Vector3(6.0, 0.2, HEAD + 6.83), K.lin("bdb8ae"))
			b.box(true, "matte", Vector3(0, M - 0.205, (-6.83 + HEAD) * 0.5), Vector3(6.0, 0.01, HEAD + 6.83), lime)
		b.box(true, "marble", Vector3(0, M + 0.006, (-6.83 + HEAD) * 0.5), Vector3(5.98, 0.012, HEAD + 6.83), K.lin("d9d2c4"))
		b.box(true, "glow", Vector3(0, lv(k + 1) + ST * 0.5 - 0.32 if k < FLOORS - 1 else ROOF + 2.95, -5.5), Vector3(0.4, 0.03, 0.4), K.lin("fff3e0"))
		if k < FLOORS - 1:
			# a radiator under the half landing's window
			b.box(true, "paint", Vector3(0, M + 0.45, -6.7), Vector3(1.4, 0.55, 0.08), K.lin("e9e6de"))

	# --- the lobby: post boxes, a notice board, a plant, a doormat, a light
	var pb: SurfaceTool = b.st(true, "paint")
	b.solid(true, "paint", Vector3(-2.86, F + 1.35, 3.0), Vector3(0.26, 0.95, 1.7), K.lin("9aa1a7"))
	for r in 4:
		for cidx in 5:
			var zc := 3.0 - 0.68 + cidx * 0.34
			var yc := F + 0.98 + r * 0.24
			K.box(pb, Vector3(-2.72, yc, zc), Vector3(0.01, 0.2, 0.3), K.lin("b4bbc1"))
			K.box(pb, Vector3(-2.715, yc + 0.06, zc), Vector3(0.01, 0.02, 0.16), K.lin("2b2e31"))
	it._in_label(b, "POCHTA", Vector3(-2.72, F + 1.95, 3.0), 16, Color(0.2, 0.22, 0.25), PI * 0.5)
	b.box(true, "wood", Vector3(2.96, F + 1.6, 3.2), Vector3(0.04, 0.95, 1.4), K.lin("b28a5a"))
	var notes: SurfaceTool = b.st(true, "matte")
	for n in 7:
		K.box(notes, Vector3(2.935, F + 1.4 + (n % 3) * 0.27, 2.7 + (n % 4) * 0.33 + rng.randf() * 0.05), Vector3(0.005, 0.22, 0.18),
			[K.lin("fbf8f2"), K.lin("fff3a8"), K.lin("e8f1fb")][n % 3])
	it._in_label(b, "E'LONLAR", Vector3(2.93, F + 2.2, 3.2), 18, Color(0.2, 0.22, 0.25), -PI * 0.5)
	b.box(true, "matte", Vector3(0, F + 0.015, 6.0), Vector3(1.3, 0.02, 0.9), K.lin("3b3b38"))
	it._prop(b.root, "potted_plant_04", Vector3(2.45, F, 1.25), 0.7, 3.0)
	it._prop(b.root, "fire_extinguisher", Vector3(-2.85, F, 5.0), PI * 0.5)
	it._in_light(b, Vector3(0, F + 2.6, 3.6), 9.0, 0.7)

	# what only the hall from Blender has: a bench, plants, a chest, crates, the extinguisher, a rail at the stairs' top
	it._more_solid(b, [[Vector3(2.74, F + 0.22, 3.5), Vector3(0.42, 0.45, 1.4)], [Vector3(2.52, F + 0.5, 1.42), Vector3(0.6, 1.0, 0.6)],
		[Vector3(-2.55, lv(1) + 0.5, 1.35), Vector3(0.6, 1.0, 0.6)], [Vector3(2.52, lv(3) + 0.5, 1.4), Vector3(0.6, 1.0, 0.6)],
		[Vector3(2.62, lv(2) + 0.4, 2.2), Vector3(0.5, 0.8, 0.8)], [Vector3(-2.6, lv(4) + 0.25, 1.5), Vector3(0.6, 0.5, 0.6)],
		[Vector3(-2.45, ROOF + 0.25, 1.95), Vector3(0.6, 0.5, 0.6)], [Vector3(-2.82, F + 0.35, 4.55), Vector3(0.3, 0.7, 0.3)],
		[Vector3(-1.555, ROOF + 0.5, 0.85), Vector3(2.89, 1.0, 0.08)]])

	# --- the open flats
	for o in OPEN:
		if b.baked:
			_flat_solid(it, b, int(o[0]), int(o[1]))
		else:
			_flat(it, b, int(o[0]), int(o[1]), wins, place)
		# a neighbour at home
		if not it._people.is_empty():
			var fk := int(o[0])
			var fs := float(o[1])
			var home := Vector3(fs * 5.4, lv(fk), -0.2) if fk == 1 else Vector3(fs * 8.0, lv(fk), 6.1)
			place.people.append(it._npc(b.root, it._people[(fk + 3) % it._people.size()], home, PI if fk == 1 else 0.0))
	it._bare = false        # the roof has its own things

	# --- the roof: water tanks, air-conditioners, dishes and an antenna, a washing line, a bench with a view
	var rp: SurfaceTool = b.st(false, "paint")
	for tz in [-4.6, -1.8]:
		var tc := Vector3(-7.2, R, tz)
		for lx in [-0.6, 0.6]:
			for lz in [-0.6, 0.6]:
				K.box(rp, tc + Vector3(lx, 0.25, lz), Vector3(0.08, 0.5, 0.08), K.lin("54585c"))
		K.tube(rp, tc + Vector3(0, 0.5, 0), tc + Vector3(0, 2.2, 0), 0.85, 0.85, 18, K.lin("d9dde0"))
		K.disc(rp, tc + Vector3(0, 2.2, 0), Vector3.UP, 0.85, 18, K.lin("c9cdd1"))
		it._coll(b, tc + Vector3(0, 1.1, 0), Vector3(1.7, 2.2, 1.7))
	K.tube(rp, Vector3(-7.2, R + 0.8, -3.2), Vector3(-4.0, R + 0.8, -3.2), 0.05, 0.05, 8, K.lin("8a8f94"))
	for ax in [5.6, 7.0, 8.4]:
		it._prop(b.root, "exterior_aircon_unit", Vector3(ax, R, -6.3), PI)
		it._coll(b, Vector3(ax, R + 0.35, -6.3), Vector3(0.9, 0.7, 0.5))
	for dsx in [-8.9, 8.9]:
		var dc := Vector3(dsx, R, 5.9)
		K.tube(rp, dc, dc + Vector3(0, 1.3, 0), 0.03, 0.03, 8, K.lin("70757a"))
		K.disc(rp, dc + Vector3(0, 1.4, -0.08 * signf(dsx)), Vector3(-0.6 * signf(dsx), 0.3, 0.6).normalized(), 0.42, 16, K.lin("eef0f0"))
	K.tube(rp, Vector3(-1.5, R + 3.2, -5.5), Vector3(-1.5, R + 5.6, -5.5), 0.03, 0.02, 6, K.lin("70757a"))
	for ay in [4.6, 5.0, 5.4]:
		K.box(rp, Vector3(-1.5, R + ay, -5.5), Vector3(1.0 - (ay - 4.6) * 0.4, 0.02, 0.02), K.lin("70757a"))
	for vx in [4.5, -4.5]:
		K.tube(rp, Vector3(vx, R, 0.5), Vector3(vx, R + 0.9, 0.5), 0.12, 0.12, 10, K.lin("9a9a94"))
		K.disc(rp, Vector3(vx, R + 0.95, 0.5), Vector3.UP, 0.2, 10, K.lin("7a7a74"))
	# the washing line between two T-posts, a few things drying
	for px in [4.0, 9.0]:
		K.box(rp, Vector3(px, R + 0.9, -2.6), Vector3(0.06, 1.8, 0.06), K.lin("4c5054"))
		K.box(rp, Vector3(px, R + 1.75, -2.6), Vector3(0.06, 0.06, 1.2), K.lin("4c5054"))
		it._coll(b, Vector3(px, R + 0.9, -2.6), Vector3(0.12, 1.8, 0.12))
	for lz in [-3.1, -2.6, -2.1]:
		K.box(rp, Vector3(6.5, R + 1.72, lz), Vector3(5.0, 0.008, 0.008), K.lin("d0d0d0"))
	var cloth: SurfaceTool = b.st(false, "matte")
	for i in 6:
		var cz: float = [-3.1, -2.6, -2.1][i % 3]
		var cx := 4.8 + i * 0.6 + rng.randf() * 0.2
		K.box(cloth, Vector3(cx, R + 1.4 - (i % 2) * 0.1, cz), Vector3(0.45, 0.6 - (i % 2) * 0.15, 0.015),
			[K.lin("e8e2d6"), K.lin("2f5d8a"), K.lin("c0392b"), K.lin("f2c94c"), K.lin("4a8a5a"), K.lin("ffffff")][i])
	# the bench by the front parapet, facing over the street, with planters either side
	var bc := Vector3(-5.5, R, 5.9)
	var bw: SurfaceTool = b.st(false, "wood")
	for sl in 3:
		K.box(bw, bc + Vector3(0, 0.45, -0.18 + sl * 0.14), Vector3(1.8, 0.04, 0.11), K.lin("9a6a40"))
	for sl in 2:
		K.box(bw, bc + Vector3(0, 0.65 + sl * 0.16, -0.3), Vector3(1.8, 0.11, 0.04), K.lin("9a6a40"))
	for lx in [-0.8, 0.8]:
		K.box(rp, bc + Vector3(lx, 0.22, 0), Vector3(0.06, 0.44, 0.5), K.lin("2b2d30"))
		K.box(rp, bc + Vector3(lx, 0.6, -0.32), Vector3(0.05, 0.55, 0.05), K.lin("2b2d30"))
	it._coll(b, bc + Vector3(0, 0.25, 0), Vector3(1.8, 0.5, 0.5))
	for a in [-0.55, 0.0, 0.55]:
		it._seat(b.root, bc + Vector3(a, 0, 0.12), 0.0, 0.47)
	for px2 in [-7.2, -3.8]:
		it._prop(b.root, "planter_box_01", Vector3(px2, R, 6.15), 0.0, 0.6)
	it._prop(b.root, "potted_plant_04", Vector3(-8.9, R, 3.2), 0.4, 3.0)
	# the roof door
	place.swing.append(_swing_door(it, b, Vector3(HOUSE_DOOR[0], R, hz), HOUSE_DOOR[1] - HOUSE_DOOR[0], 0.0, -1.0, K.lin("5b6c63"), ""))
	# and the front door: steel, a small window, opening in
	place.swing.append(_swing_door(it, b, Vector3(-0.75, F, hd), 1.5, 0.0, 1.0, K.lin("4a5560"), "", true))

	it._finish(b, {"marble": it._marble, "wood": it._wood})
	# a neighbour checking the post in the lobby
	if not it._people.is_empty():
		place.people.append(it._npc(b.root, it._people[2 % it._people.size()], Vector3(-1.9, F, 3.4), PI * 0.5,
			[Vector3(-1.9, F, 3.4), Vector3(-1.4, F, 5.4)]))
	place.cam_route = flat_route(1, 1)
	return place


## a door on a hinge: hinge (local), its width, the yaw at which it is shut (its leaf then runs along local +X
## turned by that yaw), the way it swings open (+1 / -1). A sign over it is drawn by the caller.
static func _swing_door(it: Node, b, hinge: Vector3, w: float, yaw0: float, open_sign: float, col: Color, _num: String,
		front := false) -> Dictionary:
	var door := AnimatableBody3D.new()
	door.sync_to_physics = false
	door.position = hinge
	door.rotation.y = yaw0
	var h := 2.3 if front else 2.12
	var cs := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(w, h, 0.07)
	cs.shape = shp
	cs.position = Vector3(w * 0.5, h * 0.5, 0)
	door.add_child(cs)
	var dp := {}
	var dw := StreetKit._st(dp, "paint")
	K.box(dw, Vector3(w * 0.5, h * 0.5, 0), Vector3(w - 0.02, h - 0.02, 0.06), col)
	if front:
		# a steel door with a wired-glass window and a kick plate
		K.box(StreetKit._st(dp, "glass"), Vector3(w * 0.5, h * 0.72, 0), Vector3(w * 0.5, 0.5, 0.07), K.lin("b8cfd8"))
		K.box(StreetKit._st(dp, "steel"), Vector3(w * 0.5, 0.15, 0), Vector3(w - 0.1, 0.25, 0.075), K.lin("9aa1a7"))
	else:
		for k in 3:
			K.box(dw, Vector3(w * 0.5, 0.4 + k * 0.68, 0.035), Vector3(w - 0.3, 0.5, 0.01), col.darkened(0.12))
			K.box(dw, Vector3(w * 0.5, 0.4 + k * 0.68, -0.035), Vector3(w - 0.3, 0.5, 0.01), col.darkened(0.12))
	var hs := StreetKit._st(dp, "steel")
	for e in [-1.0, 1.0]:
		K.box(hs, Vector3(w - 0.12, 1.05, e * 0.06), Vector3(0.14, 0.04, 0.05), K.lin("d4b46a"))
	door.add_child(it._kit_mesh(dp))
	b.root.add_child(door)
	return {"node": door, "yaw0": yaw0, "sign": open_sign, "t": 0.0, "peak": 0.0,
		"mid": hinge + Basis(Vector3.UP, yaw0) * Vector3(w * 0.5, 0, 0)}


## a flight of concrete steps from (za, ya) up to (zb, yb), x0..x1 wide, the handrail on rail_x. The feet ride a hidden
## ramp; underneath, a whitewashed soffit.
static func _flight(it: Node, b, x0: float, x1: float, za: float, ya: float, zb: float, yb: float, rail_x: float) -> void:
	var n := 10
	var w := x1 - x0
	var xc := (x0 + x1) * 0.5
	var tread := absf(zb - za) / n
	var back := signf(za - zb)
	var steps: SurfaceTool = b.st(true, "matte")
	var nose: SurfaceTool = b.st(true, "paint")
	for i in n:
		var top := ya + (yb - ya) * (i + 0.5) / n
		var zc := za + (zb - za) * (i + 0.5) / n
		K.box(steps, Vector3(xc, top - 0.2, zc), Vector3(w, 0.4, tread + 0.02), K.lin("b3aea4"))
		K.box(nose, Vector3(xc, top - 0.005, zc - back * (tread * 0.5 - 0.03)), Vector3(w - 0.04, 0.012, 0.05), K.lin("6e6a64"))
	var a := Vector3(xc, ya, za)
	var c := Vector3(xc, yb, zb)
	var ln := a.distance_to(c)
	var bs := Basis.looking_at(-(c - a).normalized(), Vector3.UP)
	it._coll(b, (a + c) * 0.5 - bs.y * 0.1, Vector3(w, 0.2, ln), bs)
	slope_box(b.st(true, "matte"), a, c, w, 0.2, -0.33, K.lin("ece9e1"))
	# the balusters, the handrail on top, the wall that keeps you from stepping off
	var rail: SurfaceTool = b.st(true, "paint")
	var m := int(ln / 0.42)
	for i in m + 1:
		var t := float(i) / m
		var p := a.lerp(c, t)
		K.box(rail, Vector3(rail_x, p.y + 0.45, p.z), Vector3(0.025, 0.9, 0.025), K.lin("2f3437"))
	var ra := Vector3(rail_x, ya, za)
	var rc := Vector3(rail_x, yb, zb)
	slope_box(b.st(true, "wood"), ra, rc, 0.07, 0.05, 0.95, K.lin("6b4428"))
	slope_box(rail, ra, rc, 0.03, 0.03, 0.12, K.lin("2f3437"))
	# shortened so its tilted ends do not stand out over the landings and trip you crossing them
	it._coll(b, (ra + rc) * 0.5 + bs.y * 1.0, Vector3(0.12, 2.0, maxf(ln - 0.7, 0.5)), bs)


## one of the neighbours' flats with the door open: a living room with a kitchen by the window, a bedroom at the back
static func _flat(it: Node, b, k: int, s: int, wins: Array, place: Dictionary) -> void:
	var L := lv(k)
	var top := lv(k + 1) - 0.3
	var sf := float(s)
	var hw := W * 0.5
	var hd := D * 0.5
	var warm := K.lin("efe3cf") if k == 1 else K.lin("e3ebe6")
	var bedc := K.lin("c9d6e3") if k == 1 else K.lin("ead2c4")
	# a wooden floor, the room walls on the inside faces (the windows cut out), a wall between living room and bedroom
	b.box(true, "wood", Vector3(sf * (3.14 + 9.85) * 0.5, L + 0.005, 0), Vector3(9.85 - 3.14, 0.01, 13.7), K.lin("b98a5e") if k == 1 else K.lin("c7a070"))
	var holes_f: Array = []
	var holes_b: Array = []
	var holes_s: Array = []
	for w in wins:
		var r: Rect2 = w[3]
		if r.position.y < L or r.position.y > L + ST or int(w[5]) != s:
			continue
		if w[0]:
			(holes_f if float(w[1]) > 0.0 else holes_b).append(r)
		else:
			holes_s.append(r)
	var li: SurfaceTool = b.st(true, "matte")
	var xa := minf(sf * 3.14, sf * 9.85)
	var xb := maxf(sf * 3.14, sf * 9.85)
	wall(li, true, hd - 0.16, xa, xb, L, top, holes_f, 0.02, warm)
	wall(li, true, -hd + 0.16, xa, xb, L, top, holes_b, 0.02, bedc)
	wall(li, false, sf * (hw - 0.16), -1.4, hd - 0.15, L, top, holes_s, 0.02, warm)
	wall(li, false, sf * (hw - 0.16), -hd + 0.15, -1.4, L, top, holes_s, 0.02, bedc)
	var dh := Rect2(DOOR_Z - DOOR_W * 0.5, L, DOOR_W, 2.15)
	wall(li, false, sf * 3.15, -1.4, hd - 0.15, L, top, [dh], 0.02, warm)
	wall(li, false, sf * 3.15, -hd + 0.15, -1.4, L, top, [], 0.02, bedc)
	# the partition with its doorway (x 7.6..8.6 on this side)
	var px0 := 3.14
	var pd0 := 7.6
	var pd1 := 8.6
	for seg in [[px0, pd0], [pd1, 9.85]]:
		var c := sf * (float(seg[0]) + float(seg[1])) * 0.5
		b.solid(true, "matte", Vector3(c, (L + top) * 0.5, -1.4), Vector3(float(seg[1]) - float(seg[0]), top - L, 0.12), warm)
	b.solid(true, "matte", Vector3(sf * (pd0 + pd1) * 0.5, (L + 2.2 + top) * 0.5, -1.4), Vector3(pd1 - pd0, top - L - 2.2, 0.12), warm)
	b.box(true, "matte", Vector3(sf * (px0 + 9.85) * 0.5, L + 0.6, -1.465), Vector3(9.85 - px0, 1.2, 0.01), bedc)
	var skirt := K.lin("4a3222")
	b.box(true, "wood", Vector3(sf * (3.14 + 9.85) * 0.5, L + 0.05, hd - 0.18), Vector3(6.7, 0.1, 0.03), skirt)
	b.box(true, "wood", Vector3(sf * (hw - 0.18), L + 0.05, 0), Vector3(0.03, 0.1, 13.6), skirt)
	# living room: a TV on a low cabinet by the door wall, the sofa facing it under the side window, a table, a chair
	var tv := Vector3(sf * 3.45, L, 2.4)
	b.solid(true, "wood", tv + Vector3(0, 0.25, 0), Vector3(0.45, 0.5, 1.8), K.lin("2f2a26"))
	b.box(true, "matte", tv + Vector3(sf * -0.12, 1.25, 0), Vector3(0.06, 0.8, 1.45), K.lin("101214"))
	var scr: SurfaceTool = b.st(true, "glow")
	K.box(scr, tv + Vector3(sf * -0.08, 1.25, 0), Vector3(0.01, 0.72, 1.36), K.lin("1d3c5c") if k == 1 else K.lin("3c2a4a"))
	K.box(scr, tv + Vector3(sf * -0.075, 1.35, -0.25), Vector3(0.01, 0.3, 0.55), K.lin("2f6aa0") if k == 1 else K.lin("a05a3a"))
	var sofa := Vector3(sf * 9.2, L, 2.4)
	var sy := -sf * PI * 0.5
	it._prop(b.root, "sofa_03", sofa, sy)
	it._coll(b, sofa + Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 2.6))
	it._sit_prop(b.root, sofa, sy, Interiors.SOFA3_H, Interiors.SOFA3_FWD, [-0.85, 0.0, 0.85])
	b.box(true, "paint", Vector3(sf * 7.5, L + 0.012, 2.4), Vector3(3.0, 0.015, 2.4), K.lin("8c2f2b") if k == 1 else K.lin("2f4a6c"))
	b.box(true, "paint", Vector3(sf * 7.5, L + 0.02, 2.4), Vector3(2.5, 0.015, 1.9), K.lin("c9a46a") if k == 1 else K.lin("b9c4cf"))
	it._prop(b.root, "modern_coffee_table_01", Vector3(sf * 7.7, L, 2.4), 0.0, 1.15)
	it._coll(b, Vector3(sf * 7.7, L + 0.22, 2.4), Vector3(0.65, 0.45, 1.35))
	it._prop(b.root, "tea_set_01", Vector3(sf * 7.7, L + 0.44, 2.2), 0.4)
	var ach := Vector3(sf * 7.9, L, 5.0)
	var ay := atan2(-sf * 0.2, -2.6)
	it._prop(b.root, "modern_arm_chair_01", ach, ay)
	it._coll(b, ach + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8))
	it._seat(b.root, ach, ay, 0.44)
	var lamp: SurfaceTool = b.st(true, "steel")
	var lp := Vector3(sf * 9.4, L, 4.3)
	K.disc(lamp, lp + Vector3(0, 0.02, 0), Vector3.UP, 0.2, 14, K.lin("2b2b2b"))
	K.tube(lamp, lp, lp + Vector3(0, 1.5, 0), 0.018, 0.018, 8, K.lin("b08a4a"))
	K.tube(b.st(true, "matte"), lp + Vector3(0, 1.42, 0), lp + Vector3(0, 1.78, 0), 0.26, 0.17, 18, K.lin("f1e4c8"), 0.0, false)
	K.disc(b.st(true, "glow"), lp + Vector3(0, 1.43, 0), Vector3.DOWN, 0.24, 18, K.lin("ffe9c4"))
	it._prop(b.root, "potted_plant_04", Vector3(sf * 9.35, L, 6.35), 0.4, 3.2)
	it._prop(b.root, "wall_clock", Vector3(sf * 3.2, L + 2.3, 4.4), sf * PI * 0.5, 1.4)
	# a picture over the sofa on the side wall... the window is there; over the TV cabinet instead
	b.box(true, "wood", Vector3(sf * 6.0, L + 1.75, -1.33), Vector3(1.8, 1.0, 0.04), K.lin("2a1f17"))
	var art: SurfaceTool = b.st(true, "glow")
	K.box(art, Vector3(sf * 6.0, L + 1.75, -1.305), Vector3(1.65, 0.85, 0.01), K.lin("d9c3a0") if k == 1 else K.lin("c8d8e0"))
	K.box(art, Vector3(sf * 5.6, L + 1.65, -1.3), Vector3(0.7, 0.45, 0.01), K.lin("2f6f73") if k == 1 else K.lin("d9a441"))
	K.box(art, Vector3(sf * 6.4, L + 1.9, -1.3), Vector3(0.6, 0.35, 0.01), K.lin("c75c3a") if k == 1 else K.lin("3a5a8a"))
	# the kitchen along the partition: cupboards, a hob, a sink, wall units, a fridge; a table for two
	var cab := K.lin("e9e5dc") if k == 1 else K.lin("2f4a45")
	var kc := Vector3(sf * 5.4, L, -0.98)
	b.solid(true, "paint", kc + Vector3(0, 0.45, 0), Vector3(3.0, 0.9, 0.65), cab)
	b.box(true, "marble", kc + Vector3(0, 0.92, 0), Vector3(3.05, 0.04, 0.7), K.lin("2b2d30"))
	for q in 4:
		b.box(true, "steel", kc + Vector3(-1.2 + q * 0.8, 0.72, 0.335), Vector3(0.35, 0.03, 0.02), K.lin("b8bcc0"))
	for q in 4:
		b.box(true, "glow", kc + Vector3(sf * (0.7 + (q % 2) * 0.28), 0.945, -0.12 + (q / 2) * 0.26), Vector3(0.17, 0.005, 0.17), K.lin("e8401c"))
	b.box(true, "steel", kc + Vector3(sf * -0.6, 0.9, 0), Vector3(0.6, 0.06, 0.48), K.lin("c9cdd1"))
	b.box(true, "steel", kc + Vector3(sf * -0.6, 1.2, -0.25), Vector3(0.04, 0.5, 0.04), K.lin("c9cdd1"))
	b.box(true, "paint", kc + Vector3(0, 2.0, -0.17), Vector3(3.0, 0.7, 0.35), cab)
	b.box(true, "marble", kc + Vector3(0, 1.25, -0.315), Vector3(3.0, 0.6, 0.02), K.lin("c7d9df"))
	b.solid(true, "steel", Vector3(sf * 3.55, L + 1.0, -0.95), Vector3(0.7, 2.0, 0.75), K.lin("d6d9dc"))
	var tc := Vector3(sf * 5.3, L, 1.25)
	b.solid(true, "wood", tc + Vector3(0, 0.75, 0), Vector3(1.5, 0.05, 0.9), K.lin("a8794d"))
	for lx in [-0.68, 0.68]:
		for lz in [-0.38, 0.38]:
			b.box(true, "wood", tc + Vector3(lx, 0.37, lz), Vector3(0.06, 0.74, 0.06), K.lin("4a2f1b"))
	for sz in [-1.0, 1.0]:
		it._chair(b, tc + Vector3(0, 0, sz * 0.72), 0.0 if sz < 0.0 else PI, K.lin("2f3a3a"), K.lin("c9b48f"))
	it._prop(b.root, "tea_set_01", tc + Vector3(0.1, 0.78, 0), 1.1)
	K.tube(b.st(true, "steel"), tc + Vector3(0, top - L - 0.75, 0), tc + Vector3(0, top - L, 0), 0.006, 0.006, 6, K.lin("1d1d1d"))
	K.tube(b.st(true, "paint"), tc + Vector3(0, top - L - 1.05, 0), tc + Vector3(0, top - L - 0.75, 0), 0.3, 0.06, 20, K.lin("1f4a45"), 0.0, false)
	K.disc(b.st(true, "glow"), tc + Vector3(0, top - L - 1.04, 0), Vector3.DOWN, 0.27, 20, K.lin("ffe2b0"))
	# sheer curtains at the living room's windows
	for xw in [5.0, 8.0]:
		for e in [-1.0, 1.0]:
			b.box(true, "matte", Vector3(sf * xw + e * 0.85, L + 1.6, hd - 0.3), Vector3(0.3, 2.2, 0.04), K.lin("efe6d6"))
	# bedroom: the bed's head against the partition, bedside tables with lamps, a wardrobe, a desk under the window
	var bed := Vector3(sf * 5.6, L, -2.55)
	b.solid(true, "wood", bed + Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 2.2), K.lin("5c3b22"))
	b.box(true, "matte", bed + Vector3(0, 0.55, -0.05), Vector3(1.8, 0.22, 2.1), K.lin("f4f1ea"))
	b.box(true, "matte", bed + Vector3(0, 0.68, -0.45), Vector3(1.85, 0.08, 1.35), K.lin("2f5d8a") if k == 1 else K.lin("8a4a5a"))
	for bx in [-0.45, 0.45]:
		b.box(true, "matte", bed + Vector3(bx, 0.72, 0.8), Vector3(0.7, 0.14, 0.4), K.lin("ffffff"))
	b.box(true, "wood", bed + Vector3(0, 0.9, 1.08), Vector3(2.0, 1.0, 0.08), K.lin("6b4428"))
	for bx in [-1.3, 1.3]:
		var ns := bed + Vector3(bx, 0, 0.82)
		b.solid(true, "wood", ns + Vector3(0, 0.27, 0), Vector3(0.5, 0.54, 0.45), K.lin("6b4428"))
		b.box(true, "glow", ns + Vector3(0, 0.75, 0), Vector3(0.24, 0.3, 0.24), K.lin("ffe3b0"))
	b.solid(true, "wood", Vector3(sf * 3.5, L + 1.1, -5.4), Vector3(0.65, 2.2, 2.2), K.lin("e2d8c6"))
	for e in [-0.05, 0.05]:
		b.box(true, "steel", Vector3(sf * 3.84, L + 1.1, -5.4 + e), Vector3(0.02, 0.5, 0.03), K.lin("9aa0a6"))
	it._prop(b.root, "metal_office_desk", Vector3(sf * 8.0, L, -6.15))
	it._coll(b, Vector3(sf * 8.0, L + 0.4, -6.15), Vector3(2.0, 0.8, 0.9))
	it._prop(b.root, "classic_laptop", Vector3(sf * 7.8, L + 0.79, -6.2), 0.15, 0.6)
	it._office_chair(b, Vector3(sf * 8.0, L, -5.3), PI)
	b.box(true, "paint", Vector3(sf * 6.2, L + 0.012, -4.6), Vector3(2.6, 0.015, 1.6), K.lin("d8c7a8"))
	# light: one lamp in the living room, glowing panels in both rooms
	for gp in [Vector3(sf * 6.5, 0, 2.4), Vector3(sf * 6.5, 0, -4.2)]:
		b.box(true, "glow", gp + Vector3(0, top - 0.02, 0), Vector3(0.6, 0.03, 0.6), K.lin("fff6e6"))
	it._light(b.root, Vector3(sf * 6.5, top - 0.4, 2.2), 9.5, 0.8)


## what is solid in one of the open flats when its rooms come from Blender (tools/rooms/podyezd_flats.py), and its seats
static func _flat_solid(it: Node, b, k: int, s: int) -> void:
	var L := lv(k)
	var top := lv(k + 1) - 0.3
	var family := k == 1
	# [x (on the right side), z, height, size x, size z]; the wall between living room and bedroom first
	var a := [[5.37, -1.4, top - L, 4.46, 0.12], [9.225, -1.4, top - L, 1.25, 0.12],
		[3.39, 2.4, 0.5, 0.42, 1.9], [9.24, 2.4, 0.75, 0.95, 2.0 if family else 2.3], [7.62, 2.4, 0.42, 0.65 if family else 0.9, 1.25 if family else 0.9],
		[7.6, 4.85, 0.8, 0.8, 0.85], [9.46, 4.62, 1.5, 0.26, 0.26], [9.30, 6.15, 1.0, 0.6, 0.6],
		[6.5, 6.69, 2.1 if family else 0.7, 1.05, 0.32 if family else 0.42], [3.3, 4.62, 0.4, 0.3, 1.1],
		[5.43, -1.03, 0.9, 3.0, 0.63], [3.54, -0.94, 2.0, 0.76, 0.78], [5.3, 1.25, 0.76, 1.45 if family else 0.7, 0.86 if family else 0.7],
		[5.75, -2.68, 0.6, 1.95, 2.3], [4.5, -1.75, 0.54, 0.5, 0.42], [7.0, -1.75, 0.54, 0.5, 0.42],
		[3.45, -5.35, 2.35, 0.62, 2.2], [8.05, -6.44, 0.75, 1.5, 0.66], [9.55, -2.35, 0.8, 0.5, 1.4]]
	for q in a:
		it._coll(b, Vector3(s * float(q[0]), L + float(q[2]) * 0.5, q[1]), Vector3(q[3], q[2], q[4]))
	it._coll(b, Vector3(s * 8.1, (L + 2.2 + top) * 0.5, -1.4), Vector3(1.0, top - L - 2.2, 0.12))
	var out := -s * PI * 0.5
	it._sit_prop(b.root, Vector3(s * 9.24, L, 2.4), out, 0.37 if family else 0.40, 0.08, [-0.45, 0.45])
	it._sit_prop(b.root, Vector3(s * 7.6, L, 4.85), atan2(-s * 0.2, -2.6), 0.42 if family else 0.46, 0.1, [0.0])
	for e in [-1.0, 1.0]:
		it._seat(b.root, Vector3(s * 5.3, L, 1.25 + e * 0.74), 0.0 if e < 0.0 else PI, 0.46, -0.6)
	it._seat(b.root, Vector3(s * 8.05, L, -5.55), PI, 0.5, -0.6)


# ---------------------------------------------------------------- every frame
static func tick(it: Node, place: Dictionary, dt: float, hero_pos: Vector3, d: float) -> void:
	if d > 70.0:
		return
	var root: Node3D = place.root
	var lp := root.to_local(hero_pos)
	for dr in place.swing:
		var door: AnimatableBody3D = dr.node
		var mid: Vector3 = dr.mid
		var dl := lp - mid
		var near := Vector2(dl.x, dl.z).length() < 2.4 and dl.y > -1.0 and dl.y < 2.0
		for n in place.people:
			var nl := root.to_local((n as Node3D).global_position) - mid
			if Vector2(nl.x, nl.z).length() < 1.6 and absf(nl.y) < 1.0:
				near = true
		var was: float = dr.t
		dr.t = move_toward(was, 1.0 if near else 0.0, dt * 1.7)
		dr.peak = maxf(float(dr.peak), float(dr.t))
		door.rotation.y = float(dr.yaw0) + float(dr.sign) * deg_to_rad(95.0) * ease(float(dr.t), -1.8)
		if was <= 0.0 and float(dr.t) > 0.0:
			it.main._play("door_open", root.to_global(mid))
		elif was >= 1.0 and float(dr.t) < 1.0:
			it.main._play("door_shut", root.to_global(mid))
	# a word on the way in
	var inside: bool = it.inside(place, hero_pos)
	place.note_t = maxf(float(place.note_t) - dt, 0.0)
	if inside and not place.was_in and float(place.note_t) <= 0.0 and lp.y < F + 1.0:
		it.main.show_msg("Podyezd: zinadan chiqing — 2- va 4-qavatda qo'shnilar eshigi ochiq, tepada tomga chiqish bor", 5.0)
		place.note_t = 60.0
	place.was_in = inside
