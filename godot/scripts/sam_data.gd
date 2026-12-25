class_name SamData
extends Resource
## What the city of Samarkand is made of, as the build tool leaves it: pieces of ground, roofs and walls, the shapes of
## the street fronts with where each one stands, and what cars and people bump into.

@export var area := PackedFloat32Array()
@export var fronts := PackedStringArray()
@export var kinds := PackedStringArray()
@export var origins := PackedVector3Array()
@export var meshes: Array[ArrayMesh] = []
@export var shapes := {}
@export var unit_front := PackedInt32Array()
@export var unit_origin := PackedVector3Array()
@export var unit_count := PackedInt32Array()
@export var unit_buffer: Array[PackedFloat32Array] = []
@export var ids: Image
@export var faces: Array[PackedVector3Array] = []
@export var more := {}
