extends SceneTree
# Regression for packaged QSLV nets and live native vehicle construction profiles.
const Solver:=preload("res://lab/live_solver.gd")
const D:=preload("res://lab/dynamics.gd")
const Profile:=preload("res://lab/live_profile.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	print("PROFILE ","PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func _initialize():go.call_deferred()
func unpack(id:int)->Array:
	var raw:=FileAccess.get_file_as_bytes("res://lab/cars/"+D.CARS[id][1]+"_live.dat").decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP)
	var nf:=raw.decode_u32(8)
	var ni:=raw.decode_u32(12)
	return [raw.slice(16,16+nf*4).to_float32_array(),raw.slice(16+nf*4,16+(nf+ni)*4).to_int32_array()]
func impact(world:RefCounted,at:int,payload:=0.0)->Dictionary:
	world.run(Solver.CLEAR,PackedFloat32Array([9.80665,5]),Solver.NO_INTS)
	# Independent worlds and same speed; the native collision solver, not a damage formula.
	world.run(Solver.SHAPE,PackedFloat32Array([0,-0.5,0,100,0.5,100,0,0,0,1,0.95]),PackedInt32Array([0,0]))
	world.run(Solver.SHAPE,PackedFloat32Array([5.5,2,0,0.5,2,8,0,0,0,1,0.5]),PackedInt32Array([0,0]))
	world.run(Solver.CAR,PackedFloat32Array([0,0.02,0,0,60.0/3.6,100000,60.0/3.6,1.0,0.7,0,0,payload,0]),PackedInt32Array([at]))
	var peak:=0.0
	var work:=0.0
	var broken:=0.0
	var speed:=0.0
	var hit:=0.0
	var soft:=false
	for frame in 60:
		var st:PackedFloat32Array=world.run(Solver.STEP,PackedFloat32Array([1.0/60.0,0.0]),Solver.NO_INTS)
		var car:=st.slice(16,136)
		peak=maxf(peak,car[16]);work=maxf(work,car[18]);broken=maxf(broken,car[22])
		speed=Vector3(car[8],car[9],car[10]).length()
		hit=maxf(hit,car[28]);soft=soft or car[0]>0.5
	return {peak=peak,work=work,broken=broken,hit=hit,speed=speed,soft=soft}
func go()->void:
	check(Solver.available(),"native v6 available")
	if failures>0:quit(1);return
	var world:=Solver.world()
	var packed_ok:=true
	for id in D.CARS.size():
		var data:=unpack(id)
		var f:PackedFloat32Array=data[0]
		var i:PackedInt32Array=data[1]
		var original:=f.duplicate()
		var adjusted:=Profile.apply(id,f,i)
		var mass:=f[11]+f[17]+f[23]+f[29]+f[35]
		for n in i[1]:mass+=f[64+4*n+3]
		packed_ok=packed_ok and absf(mass-D.CARS[id][2])<0.1 and adjusted.slice(0,64+4*i[1])==original.slice(0,64+4*i[1])
		packed_ok=packed_ok and adjusted.size()==original.size()
		var fst:=64+4*i[1]
		var ist:=16+4*i[3]
		for b in i[4]:
			var index:=fst+b
			if i[ist+3*b+2]>=Profile.Member.WELD:packed_ok=packed_ok and adjusted[index]==original[index]
			packed_ok=packed_ok and adjusted[index]>0.0 and adjusted[index]<original[index]*1.31
		for r in i[5]:
			var index:=fst+i[4]+r
			if i[ist+3*i[4]+4*r+3]>=Profile.Member.WELD:packed_ok=packed_ok and adjusted[index]==original[index]
			packed_ok=packed_ok and adjusted[index]>0.0 and adjusted[index]<original[index]*1.31
		var actual:=Solver.model(world,id,D.CARS[id][1])
		packed_ok=packed_ok and actual.size()>=28 and absf(actual[4]-mass)<0.1
	check(packed_ok,"all 42 native model masses, dimensions and node masses preserved")
	check(Profile.factor(Profile.Family.LADDER,Profile.Member.FRAME,Vector3(0,0.2,0),5.35,1.96)>Profile.factor(Profile.Family.LADDER,Profile.Member.PILLAR,Vector3(0,1.4,0),5.35,1.96),"SUV chassis and upper body have different loads")
	check(Profile.factor(Profile.Family.EV_FLOOR,Profile.Member.FRAME,Vector3(0,0.2,0),4.7,1.45)>Profile.factor(Profile.Family.EV_FLOOR,Profile.Member.FRAME,Vector3(2,0.2,0),4.7,1.45),"EV floor reinforced between axles, not nose")
	var a:=Solver.model(world,0,D.CARS[0][1])
	var b:=Solver.model(world,4,D.CARS[4][1])
	check(a[4]<b[4]*0.51 and a[5]<b[5] and a[6]<b[6],"light sedan versus large SUV physical geometry and mass")
	var hit_a:=impact(world,int(a[0]))
	var hit_b:=impact(world,int(b[0]))
	print("PROFILE Gentra actual native ",hit_a," Tahoe actual native ",hit_b)
	check(hit_a.soft and hit_b.soft and hit_a.peak>1 and hit_b.peak>1 and hit_a.work>0 and hit_b.work>0,"both cars actually contact and deform at 60 km/h wall")
	check(absf(hit_a.work-hit_b.work)>100.0,"different measured work from native impact")
	var loaded_a:=impact(world,int(a[0]),250.0)
	print("PROFILE Gentra +250kg native ",loaded_a)
	check(loaded_a.soft and absf(loaded_a.hit-hit_a.hit)<0.25 and loaded_a.work>hit_a.work*1.05,"same sedan, same impact speed, additional physical payload changes native work")
	# Same SUV, raw unprofiled v204 data, registered under a different model ID
	# with the same modulus for wheel-joint seed. No changed geometry/mass.
	var raw:=unpack(4)
	var ints:PackedInt32Array=raw[1]
	ints[0]+=100
	var old:PackedFloat32Array=world.run(Solver.MODEL,raw[0],ints)
	var old_hit:=impact(world,int(old[0]))
	print("PROFILE Tahoe original net ",old_hit)
	check(absf(old_hit.work-hit_b.work)>10.0 or absf(old_hit.broken-hit_b.broken)>0.0 or absf(old_hit.peak-hit_b.peak)>0.05,"profile measurably changes the same SUV native impact, not a cosmetic overlay")
	print("PROFILE RESULT failures=",failures)
	quit(0 if failures==0 else 1)
