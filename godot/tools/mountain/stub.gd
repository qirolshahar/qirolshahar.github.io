extends Node3D
## stands in for the game while only the mountain road is looked at (look.gd)
class Cops:
	var units: Array = []
	var stars := 0
var cam: Camera3D
var car: Car
var quality := 1
var police := Cops.new()
