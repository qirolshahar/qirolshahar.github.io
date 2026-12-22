extends SceneTree
const D=preload("res://lab/dynamics.gd")
const Model=preload("res://lab/vehicle.gd")
const Mixer=preload("res://lab/acoustics.gd")

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var fleet:={}
	var mix:=Mixer.new()
	for id in D.CARS.size():
		var spec:Array=D.CARS[id]
		assert(not fleet.has(spec[1]))
		fleet[spec[1]]=true
		var car:=Model.new()
		root.add_child(car)
		car.build(id)
		assert(car.wheels.size()>=4)
		var sim:=D.new(1,id,72.0)
		sim.configure_post(0)
		mix.stop()
		car.pose(sim.sample())
		var pcm:=mix.pcm(sim.sample(),800,24000)
		assert(pcm.size()==1600 and pcm.count(0)<1600)
		for row in mix.layers(sim.sample()):
			var clip:=mix.wav(row[0])
			assert(not clip.stereo and clip.format==AudioStreamWAV.FORMAT_16_BITS)
		while not sim.done:
			sim.step(0,0,false,false)
			if sim.contact_time<0:continue
			var state:=sim.sample()
			car.pose(state)
			for hub in car.wheels:
				assert(hub[0].global_transform.is_finite())
			if not sim._folding:break
		assert(sim.contact_ticks>0 and sim.recovery>0 and sim.crush.x>0)
		var err:=absf(0.5*sim.mass*sim.contact_speed**2-sim.absorbed-sim.pad_j-sim.unmodelled_j-sim.return_energy)
		assert(err<1.0)
		print("FLEET ",id," ",spec[0]," ",D.ENGINES[id]," mm=",sim.crush.x*1000," recovery=",sim.recovery*1000)
		# Disconnect mesh RIDs before the dummy renderer releases shared materials.
		for mesh in car.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():assert(mesh.get_active_material(i)!=null)
			mesh.mesh=null
		car.queue_free()
		await process_frame
	print("FLEET PASS ",fleet.size())
	quit()
