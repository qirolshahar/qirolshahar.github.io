extends SceneTree
const D=preload("res://lab/dynamics.gd")

func _initialize() -> void:
	run.call_deferred()

func barrier(size:Vector3,at:Vector3) -> void:
	var b:=StaticBody3D.new()
	var c:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	c.shape=shape
	b.add_child(c)
	b.position=at
	root.add_child(b)

func run() -> void:
	if ProjectSettings.get_setting("physics/3d/physics_engine")!="Jolt Physics":
		push_error("Expected Jolt Physics")
		quit(1)
		return
	barrier(Vector3(50,1,120),Vector3(0,-0.5,0))
	barrier(Vector3(50,4,0.12),Vector3(0,2,15))
	var failures:=0
	for spec in D.CARS:
		var car:=Car.create(spec[1],0)
		root.add_child(car)
		car.position=Vector3(0,1.25,0)
		for i in 110:await physics_frame
		var on_ground:=0
		for wheel in car._wheels:
			if wheel.is_in_contact():on_ground+=1
		car.linear_velocity=Vector3(0,0,40)
		var farthest:=0.0
		var contact:=false
		for i in 65:
			await physics_frame
			farthest=maxf(farthest,car.position.z)
			contact=contact or not car.get_colliding_bodies().is_empty()
		print("JOLT ",spec[0]," grounded=",on_ground," z=",farthest," hit=",contact," final=",car.speed_kmh())
		if not (on_ground>=3 and car.position.is_finite() and farthest>10 and farthest<15 and contact and car.continuous_cd and car.mass==spec[2]):
			failures+=1
		car.queue_free()
		await physics_frame
	print("JOLT failures=",failures)
	quit(1 if failures else 0)
