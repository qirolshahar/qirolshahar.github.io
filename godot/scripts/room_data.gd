class_name RoomData
extends Resource
## A room worked out in Blender (tools/rooms): its shapes, its light and what its shiny things reflect.

@export var more := {}            ## zones, usual brightness, what the room's script needs to know
@export var kinds := PackedStringArray()      ## for every mesh: L flat, V solid, C leaves, A glass
@export var zones := PackedInt32Array()       ## and the room it belongs to
@export var meshes: Array[ArrayMesh] = []
@export var light: Array[Image] = []          ## the day, the lamps
@export var refl_day: Array[Image] = []
@export var refl_lamp: Array[Image] = []
