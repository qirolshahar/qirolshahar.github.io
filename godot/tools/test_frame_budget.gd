extends SceneTree
const Meter = preload("res://scripts/frame_budget.gd")

func _initialize() -> void:
	var m := Meter.new()
	for i in 540:
		assert(not m.step(1.0 / 60.0))
	assert(not m.step(0.6))
	for i in 540:
		assert(not m.step(1.0 / 60.0))
	m.reset()
	var acted := false
	for i in 24:
		acted = m.step(0.36) or acted
	assert(acted, "Persistent frames over 200 ms must be counted")
	m.reset()
	acted = false
	for i in 144:
		acted = m.step(1.0/60.0 if i % 2 == 0 else 0.14) or acted
	assert(acted, "Fast frames must not mask slow frames")
	print("FRAME_BUDGET: steady, isolated hitch, persistent slow and uneven cadence passed")
	quit()
