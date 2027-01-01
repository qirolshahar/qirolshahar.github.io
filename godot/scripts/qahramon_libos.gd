class_name QahramonLibos
extends RefCounted
## The rebuilt hero's surfaces (v152): face, skin, vest, denim, hair, silver. The cloth moves with him:
## the vest's hem (8 short chains) and the trouser legs (12) swing on springs, and small folds run through both
## with every step (shader). `step()` is called once a frame by the player with his speed.
const DIR := "res://models/qahramon/"
const KINDS := {"yuz_head": [0, "yuz", "yuz_n"], "teri_body": [1, "teri", "teri_n"], "mayka_body": [2, "mayka_a", "mayka_n"], "jinsi_body": [3, "jinsi", "jinsi_n"]}
static var _made := {}

static func surface(mat_name: String) -> Material:
	var n := mat_name.trim_prefix("qahramon_")
	if _made.has(n):
		return _made[n]
	var out: Material = null
	if KINDS.has(n):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/qahramon.gdshader")
		var k: Array = KINDS[n]
		m.set_shader_parameter("kind", k[0])
		m.set_shader_parameter("col", load(DIR + k[1] + ".webp"))
		m.set_shader_parameter("nor", load(DIR + k[2] + ".webp"))
		m.set_shader_parameter("grain", load("res://assets/tex/track_grain.png"))
		out = m
	elif n == "soch_body":
		var h := ShaderMaterial.new()
		h.shader = preload("res://shaders/qahramon_soch.gdshader")
		h.set_shader_parameter("col", load(DIR + "soch.webp"))
		out = h
	elif n == "kumush_body":
		var s := StandardMaterial3D.new()
		s.vertex_color_use_as_albedo = true
		s.metallic = 0.72
		s.metallic_specular = 0.6
		s.roughness = 0.33
		s.emission_enabled = true
		s.emission = Color(0.075, 0.07, 0.065)
		out = s
	if out:
		out.resource_name = mat_name
		_made[n] = out
	return out

static func step(speed: float, dt: float, on_ground: bool) -> void:
	for n in ["mayka_body", "jinsi_body"]:
		if not _made.has(n):
			continue
		var m: ShaderMaterial = _made[n]
		var was: float = m.get_meta("sway", 0.0)
		var want := clampf((speed - 0.4) / 6.5, 0.0, 1.0) if on_ground else 0.9
		var now := lerpf(was, want, 1.0 - exp(-dt * 5.0))
		var beat: float = fmod(float(m.get_meta("beat", 0.0)) + dt * (3.0 + 2.2 * minf(speed, 7.0)), TAU * 100.0)
		m.set_meta("beat", beat)
		if absf(now - was) > 0.0005 or now > 0.002:
			m.set_meta("sway", now)
			m.set_shader_parameter("sway", now)
			m.set_shader_parameter("beat", beat)
