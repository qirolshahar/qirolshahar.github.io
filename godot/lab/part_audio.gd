extends RefCounted
# Deterministic mono sources for the native player and the AVI mixer.
# Render once per mixer so replay seeking never changes a fracture.
const RATE:=24000

static func make(key:String)->AudioStreamWAV:
	if key=="pump":return hydraulic()
	var rng:=RandomNumberGenerator.new()
	rng.seed=key.hash()
	var air:=key=="air"
	var glass:=key=="glass"
	var count:=18000 if glass else (15600 if air else 5200)
	var samples:=PackedFloat32Array()
	samples.resize(count)
	var low:=0.0
	var rumble:=0.0
	for i in count:
		var t:=float(i)/RATE
		var noise:=rng.randf_range(-1.0,1.0)
		low+=0.33*(noise-low)
		rumble+=0.047*(low-rumble)
		if air:
			# Carcass pop followed by a short broadband pressure release.
			samples[i]=1.7*rumble*exp(-39.0*t)+0.49*(low-rumble)*exp(-5.5*t)+0.12*(noise-low)*exp(-11*t)
		elif glass:
			samples[i]=(noise-low)*0.46*exp(-43*t)
		else:
			samples[i]=2.1*rumble*exp(-23*t)+0.48*low*exp(-48*t)
	if glass:
		# A dense initial fracture and progressively sparser impacts.
		for piece in 190:
			var start:=int(11700.0*pow(rng.randf(),2.4))
			var hz:=rng.randf_range(1750.0,6950.0)
			var gain:=rng.randf_range(0.021,0.102)*exp(-start/7200.0)
			for j in 1050:
				var u:=float(j)/RATE
				samples[start+j]+=gain*exp(-u*230.0)*(sin(TAU*hz*u)+0.37*sin(TAU*hz*1.418*u))
	var data:=PackedByteArray()
	data.resize(2*count)
	for i in count:
		var fade:=minf(1.0,minf(i/9.0,(count-1-i)/260.0))
		data.encode_s16(2*i,int(30000.0*tanh(samples[i]*1.32)*fade))
	var stream:=AudioStreamWAV.new()
	stream.mix_rate=RATE
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.data=data
	return stream

static func hydraulic()->AudioStreamWAV:
	# Loop at integer periods. Fluid noise and pump rumble are crossfaded
	# over the boundary to avoid a click during long press strokes.
	var rng:=RandomNumberGenerator.new()
	rng.seed=418
	var data:=PackedByteArray()
	var count:=2*RATE
	var overlap:=1200
	data.resize(2*count)
	var low:=0.0
	var mid:=0.0
	var noise:=PackedFloat32Array()
	noise.resize(count+overlap)
	for i in noise.size():
		var white:=rng.randf_range(-1.0,1.0)
		low+=0.044*(white-low)
		mid+=0.22*(white-mid)
		noise[i]=low*0.79+mid*0.18
	for i in count:
		var phase:=TAU*i/RATE
		var air:=noise[i]
		if i<overlap:air=lerpf(noise[i+count],air,smoothstep(0,overlap,i))
		var rotor:=phase*48.0+0.048*sin(phase*3)
		var motor:=0.23*sin(rotor)+0.12*sin(2.0*rotor)+0.05*sin(3.0*rotor)+0.015*sin(9.0*rotor)
		data.encode_s16(2*i,int(30000.0*tanh(motor+air)))
	var stream:=AudioStreamWAV.new()
	stream.mix_rate=RATE
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.data=data
	return stream
