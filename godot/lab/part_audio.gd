extends RefCounted
## Preload the field recordings for both playback and frame-locked export.
const CLIPS := {
	"approach": preload("res://sfx/lab/approach.wav"),
	"air": preload("res://sfx/lab/air.wav"),
	"collision": preload("res://sfx/lab/collision.wav"),
	"crack": preload("res://sfx/lab/crack.wav"),
	"crease": preload("res://sfx/lab/crease.wav"),
	"glass": preload("res://sfx/lab/glass.wav"),
	"lock": preload("res://sfx/lab/lock.wav"),
	"pump": preload("res://sfx/lab/pump.wav"),
	"snap": preload("res://sfx/lab/snap.wav"),
}
