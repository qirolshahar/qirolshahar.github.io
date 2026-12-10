class_name MeshKit
extends RefCounted
## Small helpers for building props out of boxes, tubes and quads into one SurfaceTool. Each vertex carries a colour
## and a part code in UV.x (read by bld_module.gdshader: 0 solid, 0.25 metal, 0.5 window glass, 0.15 clear glass...).
## Triangles are wound so they face along the given normal (Godot draws clockwise faces).


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, code: float,
		na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO) -> void:
	if na == Vector3.ZERO:
		na = n
		nb = n
		nc = n
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	for v in [[a, na], [b, nb], [c, nc]]:
		st.set_color(col)
		st.set_normal(v[1])
		st.set_uv(Vector2(code, 0))
		st.add_vertex(v[0])


static func quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, col: Color, code := 0.0) -> void:
	tri(st, p0, p1, p2, n, col, code)
	tri(st, p0, p2, p3, n, col, code)


## axis-aligned box (in the local frame given by xf)
static func box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, code := 0.0, xf := Transform3D(), skip_bottom := false) -> void:
	var h := s * 0.5
	for f in [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
			[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
			[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]:
		var n: Vector3 = f[0]
		if skip_bottom and n.y < -0.5:
			continue
		var a: Vector3 = f[1] * h
		var b: Vector3 = f[2] * h
		var o := c + n * h
		var wn := (xf.basis * n).normalized()
		quad(st, xf * (o - a - b), xf * (o + a - b), xf * (o + a + b), xf * (o - a + b), wn, col, code)


## a tapered tube from a to b (radius ra at a, rb at b), smooth-shaded, open ends unless caps
static func tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, segs: int, col: Color, code := 0.25, cap := true) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u).normalized()
	for i in segs:
		var t0 := TAU * i / segs
		var t1 := TAU * (i + 1) / segs
		var n0 := u * cos(t0) + v * sin(t0)
		var n1 := u * cos(t1) + v * sin(t1)
		var p0 := a + n0 * ra
		var p1 := a + n1 * ra
		var p2 := b + n1 * rb
		var p3 := b + n0 * rb
		var nm := (n0 + n1).normalized()
		tri(st, p0, p1, p2, nm, col, code, n0, n1, n1)
		tri(st, p0, p2, p3, nm, col, code, n0, n1, n0)
		if cap:
			tri(st, b, p3, p2, ax, col, code)


## a flat disc facing n
static func disc(st: SurfaceTool, c: Vector3, n: Vector3, r: float, segs: int, col: Color, code := 0.0) -> void:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u).normalized()
	for i in segs:
		var t0 := TAU * i / segs
		var t1 := TAU * (i + 1) / segs
		tri(st, c, c + (u * cos(t0) + v * sin(t0)) * r, c + (u * cos(t1) + v * sin(t1)) * r, n, col, code)


static func lin(hex: String) -> Color:
	return Color(hex).srgb_to_linear()
