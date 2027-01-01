class_name RoadNet
extends RefCounted
## Samarkand's streets as the cars, people and police of the game use them: one-way pieces between crossings with their
## lanes, which piece leads on to which, the crossings with lights and the time their lights run by, pavements and zebras.

const CYCLE := 36.0
const GREEN := 13.0
const AMBER := 3.0
const WALK := 6.0
const CELL := 60.0


class Edge:
	var a := 0                     ## crossing it leaves and the one it comes to
	var b := 0
	var pts := PackedVector2Array()
	var cum := PackedFloat32Array()
	var length := 0.0
	var lanes := PackedFloat32Array()      ## how far right of the middle each lane runs, inner first
	var fit := PackedFloat32Array()        ## every 3 m: how far the inner and the outer lane move over there (lanes.json); empty: nowhere
	var width := 8.0
	var rank := 1
	var speed := 10.0
	var name := ""
	var one := false
	var yard := false              ## a yard road: only the police and the map use it
	var wall := false              ## leads through a house's gateway that is shut: no way through
	var phase := -1                ## 0/1: which half of the lights; -1 drives on; -2 gives way
	var next: Array = []           ## [edge, how far it turns (+ right, radians)]
	var dead := false              ## leads nowhere, or only out of the city
	var out := false               ## leaves the city
	var main := false              ## one can get there from anywhere, and back
	var rev := -1
	var zebras: Array = []         ## [metres along, zebra]
	var stop := 0.0                ## where the front bumper waits
	var low := false               ## runs below a crossroads
	var away := false              ## belongs to Shirin, over the river: not on the city's own plan, no way there by streets


class Path:
	var pts := PackedVector2Array()
	var cum := PackedFloat32Array()
	var length := 0.0
	var rank := 1
	var high := PackedFloat32Array()       ## Shirin's walks know their own height (the coral walk runs on legs)
	var links: Array = []          ## [metres along, path, metres along that one, zebra or -1, from its first end?]


var edges: Array[Edge] = []
var paths: Array[Path] = []
var cross_at := PackedVector2Array()
var cross_lit := PackedByteArray()
var cross_n := PackedInt32Array()
var cross_off := PackedFloat32Array()
var cross_rank := PackedInt32Array()
var into: Array = []               ## edges that come to each crossing
var zebras: Array = []             ## {a, b: Vector2, lit: crossing or -1, phase, cross}
var _grid := {}                    ## cell -> edges near it
var _pgrid := {}


static func _measure(p: PackedVector2Array) -> PackedFloat32Array:
	var c := PackedFloat32Array([0.0])
	for i in range(1, p.size()):
		c.append(c[i - 1] + p[i].distance_to(p[i - 1]))
	return c


static func _points(a: PackedFloat32Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(0, a.size(), 2):
		o.append(Vector2(a[i], a[i + 1]))
	return o


func setup(d: Dictionary) -> void:
	for k in d.cross.size():
		var c: Array = d.cross[k]
		cross_at.append(Vector2(c[0], c[1]))
		cross_lit.append(int(c[2]))
		cross_n.append(int(c[3]))
		cross_rank.append(int(c[4]))
		cross_off.append(fposmod(float(k) * 7.3, CYCLE))
		into.append([])
	for r: Dictionary in d.edges:
		var e := Edge.new()
		e.a = int(r.a)
		e.b = int(r.b)
		e.pts = _points(r.p)
		e.cum = _measure(e.pts)
		e.length = e.cum[-1]
		e.lanes = r.lo
		e.width = r.w
		e.rank = int(r.k)
		e.speed = r.v
		e.name = r.n
		e.one = int(r.o) == 1
		e.yard = int(r.s) == 1
		e.phase = int(r.ph)
		e.dead = int(r.dead) == 1
		e.out = int(r.out) == 1
		e.rev = int(r.rev)
		e.low = int(r.get("u", 0)) == 1
		e.wall = int(r.get("wall", 0)) == 1
		for i in range(0, r.nx.size(), 2):
			e.next.append([int(r.nx[i]), float(r.nx[i + 1])])
		for i in range(0, r.zb.size(), 2):
			e.zebras.append([float(r.zb[i]), int(r.zb[i + 1])])
		var i := edges.size()
		edges.append(e)
		into[e.b].append(i)
		_spread(_grid, e.pts, i)
	_shut_steps()
	if not OS.has_environment("RAWLANES"):
		_fit_lanes()
	_shut_ends()
	for z: Array in d.zebras:
		zebras.append({"a": Vector2(z[0], z[1]), "b": Vector2(z[2], z[3]), "lit": int(z[4]), "phase": int(z[5]), "cross": int(z[6])})
	for e in edges:
		# cars wait before the zebra when it lies just before the crossing
		e.stop = e.length - 0.3
		for z: Array in e.zebras:
			if z[0] > e.length - 14.0 and e.phase >= 0 and z[0] > 8.0:
				e.stop = minf(e.stop, z[0] - 2.8)
		if e.phase < 0 or e.length < 6.0:
			continue
		# v139: at many crossings the street's piece ends right on the zebra; one waits before that one too, not on its stripes
		var end := e.pts[-1]
		var on := _way(e.pts, e.cum, e.length)
		for q: Dictionary in zebras:
			var m: Vector2 = ((q.a as Vector2) + (q.b as Vector2)) * 0.5
			var w := ((q.b as Vector2) - (q.a as Vector2)).normalized()
			if m.distance_to(end) > 14.0 or absf(w.dot(on)) > 0.75:
				continue
			var hit: Variant = Geometry2D.line_intersects_line(end, on, m, w)
			if hit == null or (hit as Vector2).distance_to(m) > (q.a as Vector2).distance_to(q.b) * 0.5 + 1.0:
				continue
			var t := ((hit as Vector2) - end).dot(on)
			if t > -14.0 and t < 2.5 and e.length + t > 6.0:
				e.stop = minf(e.stop, e.length + t - 2.8)
	for r: Dictionary in d.paths:
		var p := Path.new()
		p.pts = _points(r.p)
		p.cum = _measure(p.pts)
		p.length = p.cum[-1]
		p.rank = int(r.k)
		for i in range(0, r.l.size(), 6):
			p.links.append([float(r.l[i]), int(r.l[i + 1]), float(r.l[i + 2]), int(r.l[i + 4]), int(r.l[i + 5]) == 0])
		_spread(_pgrid, p.pts, paths.size())
		paths.append(p)


## Shirin's streets and walks come to the city's own once its ground is there. They hang together among themselves; `main`
## stays false, so errands, buses and long ways of the city never lead here. Gives back [first street, first zebra].
func join(d: Dictionary) -> Array:
	var c0 := cross_at.size()
	var e0 := edges.size()
	var z0 := zebras.size()
	var p0 := paths.size()
	for k in d.cross.size():
		var c: Array = d.cross[k]
		cross_at.append(Vector2(c[0], c[1]))
		cross_lit.append(int(c[2]))
		cross_n.append(int(c[3]))
		cross_rank.append(int(c[4]))
		cross_off.append(fposmod(float(k) * 7.3, CYCLE))
		into.append([])
	for z: Array in d.zebras:
		zebras.append({"a": Vector2(z[0], z[1]), "b": Vector2(z[2], z[3]), "lit": int(z[4]) + c0 if int(z[4]) >= 0 else -1, "phase": int(z[5]), "cross": int(z[6]) + c0})
	for r: Dictionary in d.edges:
		var e := Edge.new()
		e.away = true
		e.a = int(r.a) + c0
		e.b = int(r.b) + c0
		e.pts = _points(PackedFloat32Array(r.p))
		e.cum = _measure(e.pts)
		e.length = e.cum[-1]
		e.lanes = PackedFloat32Array(r.lo)
		e.width = r.w
		e.rank = int(r.k)
		e.speed = r.v
		e.name = r.n
		e.phase = int(r.ph)
		e.rev = int(r.rev) + e0
		for i in range(0, r.nx.size(), 2):
			e.next.append([int(r.nx[i]) + e0, float(r.nx[i + 1])])
		for i in range(0, r.zb.size(), 2):
			e.zebras.append([float(r.zb[i]), int(r.zb[i + 1]) + z0])
		e.stop = e.length - 0.3
		var i := edges.size()
		edges.append(e)
		into[e.b].append(i)
		_spread(_grid, e.pts, i)
	for r: Dictionary in d.paths:
		var p := Path.new()
		p.pts = _points(PackedFloat32Array(r.p))
		p.cum = _measure(p.pts)
		p.length = p.cum[-1]
		p.rank = int(r.k)
		p.high = PackedFloat32Array(r.h)
		for i in range(0, r.l.size(), 6):
			p.links.append([float(r.l[i]), int(r.l[i + 1]) + p0, float(r.l[i + 2]), int(r.l[i + 4]) + z0 if int(r.l[i + 4]) >= 0 else -1, int(r.l[i + 5]) == 0])
		_spread(_pgrid, p.pts, paths.size())
		paths.append(p)
	return [e0, z0]


## how high a walk runs at a place along it
func path_y(k: int, s: float) -> float:
	var q := paths[k]
	var i := clampi(q.cum.bsearch(s) - 1, 0, q.high.size() - 2)
	return lerpf(q.high[i], q.high[i + 1], clampf((s - q.cum[i]) / maxf(q.cum[i + 1] - q.cum[i], 0.01), 0.0, 1.0))


## A stub of the map that runs against a bridge from the side, or over a bank: whoever drove it would leap from one level to the other.
func _shut_steps() -> void:
	for u in City.unders:
		var m := u.box.get_center()
		var seen := {}
		var x := u.box.position.x
		while x <= u.box.end.x + 60.0:
			var z := u.box.position.y
			while z <= u.box.end.y + 60.0:
				for i: int in edges_near(Vector3(x, 0, z), 60.0):
					seen[i] = true
				z += 60.0
			x += 60.0
		for i: int in seen:
			var e := edges[i]
			if e.yard or e.dead or e.lanes.is_empty() or m.distance_to(e.pts[0]) > 900.0:
				continue
			var near := -INF if dips(i) else INF
			var was := INF
			var s := 0.0
			while s <= e.length:
				var p := at(i, s, e.lanes[-1])
				var y := City.hy(p.x, p.y, near)
				if was < INF and absf(y - was) > 1.2:
					e.dead = true
					break
				was = y
				near = y + 0.4
				s += 1.0


## Streets that only lead out into the fields, or end somewhere: no car of the town turns into one, and none comes from there.
func _shut_ends() -> void:
	var from: Array = []                 # which streets lead into each
	from.resize(edges.size())
	var open := PackedInt32Array()       # how many ways each leads on
	open.resize(edges.size())
	var shut: Array[int] = []
	for i in edges.size():
		var e := edges[i]
		if e.yard:
			continue
		for p in e.pts:
			if not City.streets(p.x, p.y):
				e.dead = true
				break
		if e.dead:
			shut.append(i)
	for i in edges.size():
		if edges[i].dead or edges[i].yard:
			continue
		for n: Array in edges[i].next:
			if not edges[n[0]].dead:
				open[i] += 1
				if from[n[0]] == null:
					from[n[0]] = []
				from[n[0]].append(i)
		if open[i] == 0:
			edges[i].dead = true
			shut.append(i)
	while not shut.is_empty():
		var k: int = shut.pop_back()
		if from[k] == null:
			continue
		for i: int in from[k]:
			open[i] -= 1
			if open[i] == 0 and not edges[i].dead:
				edges[i].dead = true
				shut.append(i)
	for e in edges:
		if not e.dead:
			e.next = e.next.filter(func(n: Array) -> bool: return not edges[n[0]].dead)
	# the streets that all lead to one another: the biggest such set (a street that only leads out of town is a set of its own)
	var back := {}
	var alive := 0
	for i in edges.size():
		if not edges[i].dead and not edges[i].yard:
			alive += 1
			for n: Array in edges[i].next:
				back.get_or_add(n[0], []).append(i)
	var seen := {}
	var best := {}
	for i in edges.size():
		if edges[i].dead or edges[i].yard or edges[i].rank < 2 or seen.has(i):
			continue
		var there := _reach(i, func(k: int) -> Array: return edges[k].next.map(func(n: Array) -> int: return n[0]))
		var here := _reach(i, func(k: int) -> Array: return back.get(k, []))
		var both := {}
		for k in there:
			if here.has(k):
				both[k] = true
				seen[k] = true
		if both.size() > best.size():
			best = both
		if best.size() * 2 > alive:
			break
	for k in best:
		edges[k].main = true


func _reach(from: int, ways: Callable) -> Dictionary:
	var got := {from: true}
	var todo := [from]
	while not todo.is_empty():
		for n: int in ways.call(todo.pop_back()):
			if not got.has(n):
				got[n] = true
				todo.append(n)
	return got


func _spread(g: Dictionary, pts: PackedVector2Array, i: int) -> void:
	var seen := {}
	for k in range(1, pts.size()):
		var n := maxi(1, ceili(pts[k].distance_to(pts[k - 1]) / (CELL * 0.4)))
		for j in n + 1:
			var q := pts[k - 1].lerp(pts[k], float(j) / n)
			seen[Vector2i(floori(q.x / CELL), floori(q.y / CELL))] = true
	for c in seen:
		if not g.has(c):
			g[c] = PackedInt32Array()
		g[c].append(i)


func _near(g: Dictionary, p: Vector2, r: float) -> Array:
	var got := {}
	for x in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
		for y in range(floori((p.y - r) / CELL), floori((p.y + r) / CELL) + 1):
			var l = g.get(Vector2i(x, y))
			if l != null:
				for i in l:
					got[i] = true
	return got.keys()


func edges_near(p: Vector3, r: float) -> Array:
	return _near(_grid, Vector2(p.x, p.z), r)


func paths_near(p: Vector3, r: float) -> Array:
	return _near(_pgrid, Vector2(p.x, p.z), r)


## whether somebody who keeps to a lane passes within r of this place
func in_lane(p: Vector2, r: float) -> bool:
	for i: int in _near(_grid, p, 14.0):
		var e := edges[i]
		if e.dead:
			continue
		var c := _closest(e.pts, e.cum, p)
		if c.y > e.width * 0.5 + r:
			continue
		var w := _way(e.pts, e.cum, c.x)
		var side := (p - _along(e.pts, e.cum, c.x)).dot(Vector2(-w.y, w.x))
		var past := Vector2(c.y, 0).length() - absf(side)        # (beyond its end it is not beside it)
		for l in e.lanes:
			if absf(side - l) < r and past < 1.8:
				return true
	return false


static func _seg(cum: PackedFloat32Array, s: float) -> int:
	return clampi(cum.bsearch(s, false) - 1, 0, cum.size() - 2)


static func _along(pts: PackedVector2Array, cum: PackedFloat32Array, s: float) -> Vector2:
	var i := _seg(cum, s)
	return pts[i].lerp(pts[i + 1], (s - cum[i]) / maxf(cum[i + 1] - cum[i], 0.001))


## which way a street runs at a place; its bends are rounded off over four metres either side
static func _way(pts: PackedVector2Array, cum: PackedFloat32Array, s: float) -> Vector2:
	var n := cum.size()
	if n == 2:
		return (pts[1] - pts[0]).normalized()
	var a := _along(pts, cum, maxf(s - 3.0, 0.0))
	var b := _along(pts, cum, minf(s + 3.0, cum[n - 1]))
	return (b - a).normalized()


func at(e: int, s: float, off := 0.0) -> Vector2:
	var q := edges[e]
	var p := _along(q.pts, q.cum, s)
	if not q.fit.is_empty():
		off += _over(q, s, off)
	if off != 0.0:
		var d := _way(q.pts, q.cum, s)
		p += Vector2(-d.y, d.x) * off
	return p


## how far a lane moves over at a place where kerbs or a strip stand in the street's lanes
static func _over(q: Edge, s: float, off: float) -> float:
	var a := clampf((s - 1.5) / 3.0, 0.0, q.fit.size() / 2 - 1.0)
	var i := mini(int(a), q.fit.size() / 2 - 2)
	a -= i
	var lo := lerpf(q.fit[i * 2], q.fit[i * 2 + 2], a)
	var hi := lerpf(q.fit[i * 2 + 1], q.fit[i * 2 + 3], a)
	var l0 := q.lanes[0]
	var w := q.lanes[-1] - l0
	return lo + hi if w < 0.1 else lerpf(lo, hi, clampf((off - l0) / w, 0.0, 1.0))


## lanes.json (tools/samarkand/lanes_fit.gd): streets whose lanes do not fit between their kerbs everywhere
func _fit_lanes() -> void:
	var n := 0
	for r: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://models/samarkand/lanes.json")):
		var q := edges[int(r.e)] if int(r.e) < edges.size() else null
		if q == null or q.pts[0].distance_to(Vector2(r.x, r.z)) > 0.5 or absf(q.length - r.l) > 0.5 or r.f.size() < 4:
			n += 1
			continue
		q.lanes = PackedFloat32Array(r.o)
		q.fit = PackedFloat32Array(r.f)
	if n > 0:
		push_error("lanes.json does not belong to these streets (%d): run tools/samarkand/lanes_fit.gd again" % n)


func way(e: int, s: float) -> Vector2:
	var q := edges[e]
	return _way(q.pts, q.cum, s)


func at3(e: int, s: float, off := 0.0) -> Vector3:
	var p := at(e, s, off)
	return Vector3(p.x, 0, p.y)


func path_at(k: int, s: float, off := 0.0) -> Vector2:
	var q := paths[k]
	var p := _along(q.pts, q.cum, s)
	if off != 0.0:
		var d := _way(q.pts, q.cum, s)
		p += Vector2(-d.y, d.x) * off
	return p


static func _closest(pts: PackedVector2Array, cum: PackedFloat32Array, p: Vector2) -> Vector2:   # metres along, distance
	var best := Vector2(0, 1e9)
	for i in range(1, pts.size()):
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i - 1], pts[i])
		var d := q.distance_to(p)
		if d < best.y:
			best = Vector2(cum[i - 1] + q.distance_to(pts[i - 1]), d)
	return best


## runs below a crossroads, or comes from there, or leads there
func dips(i: int) -> bool:
	var e := edges[i]
	return e.low or into[e.a].any(func(k): return edges[k].low) or e.next.any(func(k): return edges[k[0]].low)


## a place on a street at the street's own level: where one runs below another, not up on the other
func place(i: int, s: float, off := 0.0) -> Vector3:
	var p := at(i, s, off)
	return Vector3(p.x, City.hy(p.x, p.y, -INF if dips(i) else INF), p.y)


## the street nearest to a point: [edge, metres along, metres right of its middle]; of its two ways the one on whose
## side the point lies, or the one that runs along `heading`
func nearest_edge(p: Vector3, reach := 60.0, heading := Vector3.ZERO, yards := false, main_only := false) -> Array:
	var q := Vector2(p.x, p.z)
	var h := Vector2(heading.x, heading.z)
	var best: Array = []
	var bd := reach
	var below := City.roofed(p)
	for i: int in edges_near(p, minf(reach, 90.0)):
		var e := edges[i]
		if below and not e.low or e.low and not below and City.over(p):
			continue
		if e.yard and not yards or main_only and not e.main:
			continue
		var c := _closest(e.pts, e.cum, q)
		if c.y > bd + 0.01:
			continue
		var w := _way(e.pts, e.cum, c.x)
		var side := (q - _along(e.pts, e.cum, c.x)).dot(Vector2(-w.y, w.x))
		if e.rev >= 0 and (not main_only or edges[e.rev].main) and (side < 0.0 if h == Vector2.ZERO else w.dot(h) < 0.0):
			if best.is_empty() or c.y < bd - 0.01:
				var r := edges[e.rev]
				best = [e.rev, r.length - c.x, -side]
				bd = c.y
			continue
		best = [i, c.x, side]
		bd = c.y
	return best


func nearest_path(p: Vector3, reach := 40.0) -> Array:
	var best: Array = []
	var bd := reach
	for i: int in paths_near(p, reach):
		var c := _closest(paths[i].pts, paths[i].cum, Vector2(p.x, p.z))
		if c.y < bd:
			bd = c.y
			best = [i, c.x]
	return best


# ---------------------------------------------------------------- the lights
## "g", "a" or "r" for the cars of one half of a crossing
func light_of(cross: int, phase: int, time: float) -> String:
	var t := fposmod(time + cross_off[cross] + (CYCLE * 0.5 if phase == 1 else 0.0), CYCLE)
	return "g" if t < GREEN else "a" if t < GREEN + AMBER else "r"


func light_for(e: int, time: float) -> String:
	var q := edges[e]
	return "g" if q.phase < 0 else light_of(q.b, q.phase, time)


## people start over a zebra while the cars across it stand, early in that time; without lights whenever it is clear
func walk_ok(z: int, time: float) -> bool:
	var q: Dictionary = zebras[z]
	if q.lit < 0:
		return true
	var half := 1 - int(q.phase)
	return light_of(q.lit, half, time) == "g" and fposmod(time + cross_off[q.lit], CYCLE * 0.5) < WALK


# ---------------------------------------------------------------- the way from one place to another
## the pieces of street to drive, first to last (A*); `strict` keeps one-way streets one way
func route(from: Vector3, to: Vector3, heading := Vector3.ZERO, strict := true, start: Array = [], easy := false) -> PackedInt32Array:
	var a := start if not start.is_empty() else nearest_edge(from, 90.0, heading, not strict, strict)
	var b := nearest_edge(to, 90.0, Vector3.ZERO, not strict, strict)
	if a.is_empty() or b.is_empty():
		return PackedInt32Array()
	return _search(a, b, to, heading, strict, easy)


## `easy`: the way one would be told: along the main streets rather than through the lanes
func _search(a: Array, b: Array, to: Vector3, heading: Vector3, strict: bool, easy: bool) -> PackedInt32Array:
	var goal := {int(b[0]): true}
	if edges[b[0]].rev >= 0:
		goal[edges[b[0]].rev] = true
	var aim := Vector2(to.x, to.z)
	var cost := {}
	var came := {}
	var open: Array = []
	var starts := [[int(a[0]), edges[a[0]].length - float(a[1])]]
	if edges[a[0]].rev >= 0:
		starts.append([edges[a[0]].rev, float(a[1]) + (12.0 if heading != Vector3.ZERO else 0.0)])
	for s: Array in starts:
		if goal.has(s[0]):
			return PackedInt32Array([s[0]])
		cost[s[0]] = s[1]
		_push(open, float(s[1]) + edges[s[0]].pts[-1].distance_to(aim), s[0])
	var shut := {}
	while not open.is_empty():
		var i: int = _pop(open)
		if shut.has(i):
			continue
		if goal.has(i):
			var o := PackedInt32Array([i])
			while came.has(i):
				i = came[i]
				o.append(i)
			o.reverse()
			return o
		shut[i] = true
		var c: float = cost[i]
		var ways: Array = []
		if strict:
			for n: Array in edges[i].next:
				ways.append(n[0])
		else:
			ways = _out(edges[i].b)
		for j: int in ways:
			if shut.has(j) or edges[j].wall and not goal.has(j):
				continue
			var e := edges[j]
			var n: float = c + e.length * ((3.5 if e.yard else 2.6 if e.width < 5.0 else [1.9, 1.9, 1.5, 1.2, 1.0, 1.0][clampi(e.rank, 0, 5)]) if easy else 2.2 if e.yard else 2.0 if e.width < 5.0 else 1.0 if e.rank >= 2 else 1.15) + edges[i].pts[-1].distance_to(e.pts[0]) + 6.0 + (90.0 if not strict and bend(i, j) > 2.1 else 0.0)
			if n < float(cost.get(j, 1e18)):
				cost[j] = n
				came[j] = i
				_push(open, n + e.pts[-1].distance_to(aim), j)
	return PackedInt32Array()


## the street nearest to a place however far off (for a mark in the middle of a park or a field)
func any_edge(p: Vector3, yards := true) -> Array:
	var near := nearest_edge(p, 90.0, Vector3.ZERO, yards)
	if not near.is_empty():
		return near
	var bd := 1e18
	var q := Vector2(p.x, p.z)
	for i in edges.size():
		var e := edges[i]
		if e.away or e.dead and e.next.is_empty() or e.pts.size() < 2 or minf(e.pts[0].distance_to(q), e.pts[-1].distance_to(q)) - e.length > bd:
			continue
		var c := _closest(e.pts, e.cum, q)
		if c.y < bd:
			bd = c.y
			near = [i, c.x, 0.0]
	return near


## how sharply one turns from the end of street i into street j (radians): over 2 is as good as turning back
func bend(i: int, j: int) -> float:
	return absf(way(i, edges[i].length).angle_to(way(j, 0.0)))


var _outs := {}


func _out(c: int) -> Array:
	if _outs.is_empty():
		for i in edges.size():
			if not _outs.has(edges[i].a):
				_outs[edges[i].a] = []
			_outs[edges[i].a].append(i)
	return _outs.get(c, [])


static func _push(h: Array, k: float, v: int) -> void:
	h.append([k, v])
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if h[p][0] <= h[i][0]:
			break
		var t: Array = h[p]
		h[p] = h[i]
		h[i] = t
		i = p


static func _pop(h: Array) -> int:
	var top: int = h[0][1]
	var last: Array = h.pop_back()
	if not h.is_empty():
		h[0] = last
		var i := 0
		while true:
			var l := i * 2 + 1
			if l >= h.size():
				break
			if l + 1 < h.size() and h[l + 1][0] < h[l][0]:
				l += 1
			if h[i][0] <= h[l][0]:
				break
			var t: Array = h[l]
			h[l] = h[i]
			h[i] = t
			i = l
	return top


## a line of points down the middle of the lanes of a route, a point every `step` metres (for markers and maps)
func line(r: PackedInt32Array, step := 12.0) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in r:
		var e := edges[i]
		var n := maxi(1, int(e.length / step))
		for k in n + 1:
			o.append(at3(i, e.length * k / n, e.lanes[0]))
	return o
