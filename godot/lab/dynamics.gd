extends RefCounted
## SI units. Reduced-order rigid-body motion + irreversible crush zones.
## All vehicle and barrier parameters are estimates for gameplay, not factory data.
# Lacetti 1.5 AT-6 catalogue proxy for the Gentra. Nominal 195/55 R15.
const TYRE_RADIUS:=0.5*15.0*0.0254+0.195*0.55
const CARS := [
	["Gentra Tuning","chevrolet_gentra",1265.0,2.604,4.515,1.408,0.656,Color("08080a")],
	["Cobalt","chevrolet_cobalt_2014",1160.0,2.716,4.479,1.539,0.741,Color("ffffff")],
	["Nexia 2 Tuning","daewoo_nexia_2",1080.0,2.518,4.516,1.383,0.710,Color("e8e8ea")],
	["Malibu 2","chevrolet_malibu_2022",1480.0,2.870,4.935,1.492,0.665,Color("6c6c6c")],
	["Tahoe Z71","chevrolet_tahoe_2007",2540.0,3.050,5.352,1.963,1.272,Color("060607")],
	["G-Class","mercedes_g_class_2008",2560.0,2.928,4.873,2.027,1.823,Color("717171")],
	["350Z","nissan_350z_2003",1470.0,2.65,4.35,1.30,0.63,Color("1c8a27")],
	["Corolla","toyota_corolla_2014",1290.0,2.708,4.620,1.469,0.619,Color("e7e7e7")],
	["Tucson L","hyundai_tucson_2015",1590.0,2.739,4.630,1.675,0.853,Color("606c66")],
	["Duster","dacia_duster_2010",1290.0,2.691,4.341,1.844,1.123,Color("1a1b1d")],
	["Mini Cooper S Classic","mini_countryman_2017",690.0,2.056,3.055,1.359,0.820,Color("0b3a1e")],
	["BMW M3 E30","bmw_x4_2014",1200.0,2.590,4.360,1.351,0.626,Color("b81a1a")],
	["Audi RS Q e-tron Dakar","audi_q7_2015",2100.0,3.051,4.300,1.915,1.858,Color("2a2b2d")],
	["Audi TT Roadster","audi_tt_2014_roadster",1400.0,2.478,4.191,1.296,0.602,Color("d00808")],
	["Mercedes-AMG GT","mercedes_sl65amg_2008_black",1615.0,2.638,4.544,1.294,0.747,Color("0b3a5f")],
	["Volvo V60 Polestar","volvo_v60_polestar_2013",1790.0,2.758,4.628,1.479,0.667,Color("1392dd")],
	["Toyota AE86 Trueno","honda_prelude_1983",970.0,2.388,4.205,1.275,0.620,Color("cacaca")],
	["GT-R Liberty Walk","nissan_skyline_gtr_1989",1740.0,2.680,4.670,1.285,0.682,Color("2a1230")],
	["Tesla Model 3","tesla_model3_2017",1780.0,2.954,4.694,1.456,0.518,Color("c0000a")],
	["IONIQ 5","hyundai_ioniq_5_2022",2020.0,3.007,4.635,1.608,0.733,Color("b6b6b8")],
	["Hyundai N Vision 74","volvo_ex30_2024",2400.0,2.835,4.980,1.284,0.697,Color("a9abae")],
	["Hummer EV","gmc_hummer_2021",4100.0,3.436,5.507,1.989,1.749,Color("424242")],
	["Sprinter","mercedes_sprinter_2006",2250.0,3.667,6.080,2.591,1.605,Color("eeeeee")],
	["Step-Van Lowrider","fiat_ducato_2014",2300.0,3.003,5.040,2.283,2.461,Color("7c3a36")],
	["Iveco Daily 1990","iveco_daily_1982",2200.0,3.224,5.600,2.248,1.441,Color("e4e4e4")],
	["Iveco Daily 2014","iveco_daily_2019",2300.0,3.776,5.963,2.242,1.447,Color("e9e9e9")],
	["KamAZ Dekotora","mazda_titan_1992",10500.0,3.408,7.400,3.634,6.927,Color("8d1410")],
	["Volkswagen T3","mitsubishi_delica_1986",1550.0,2.467,4.570,1.948,1.341,Color("765811")],
	["Shacman X6000","shacman_x6000_2019",8400.0,3.905,6.300,3.896,4.595,Color("cccccc")],
	["Fiat 500 Outlaw","generic_compact_2007",590.0,1.770,3.000,1.506,0.782,Color("5e7f4a")],
	["Golf R32","generic_hatchback_2007",1480.0,2.516,4.180,1.369,0.619,Color("144bec")],
	["Toyota Supra","generic_hatchback_2011",1510.0,2.540,4.514,1.273,0.610,Color("c40015")],
	["Volga GAZ-3102","generic_sedan_1990",1470.0,2.845,4.960,1.475,0.948,Color("08080a")],
	["VAZ-2101 Rat Look","generic_sedan_1991",955.0,2.411,4.043,1.257,0.770,Color("c08a2c")],
	["BMW E34 Stance","generic_sedan_1994",1525.0,2.793,4.720,1.417,0.640,Color("0a0a0b")],
	["Honda Civic Type R","generic_sedan_1995",1080.0,2.632,4.180,1.358,0.662,Color("ececec")],
	["BMW E38 Cyberbody","generic_sedan_1998",1900.0,2.690,5.050,1.222,0.723,Color("26282a")],
	["Datsun 280Z Widebody","generic_sedan_1999",1200.0,2.249,4.200,1.193,0.725,Color("e69d1d")],
	["BMW M3 E46","generic_sedan_2003",1495.0,2.718,4.492,1.369,0.646,Color("919496")],
	["UAZ Hunter","generic_suv_1965",1850.0,2.255,4.100,2.017,1.896,Color("d9871c")],
	["Damas","generic_van_1992",760.0,1.869,3.485,1.930,0.961,Color("f4f4f4")],
	["Roadjack Wagon","generic_wagon_1980",1550.0,2.890,4.890,1.574,1.055,Color("fdb617")]]
const RADII := [0.301, 0.322, 0.286, 0.348, 0.412, 0.405, 0.353, 0.329, 0.367, 0.367, 0.26, 0.311, 0.478, 0.301, 0.356, 0.316, 0.311, 0.333, 0.367, 0.366, 0.367, 0.431, 0.372, 0.334, 0.289, 0.387, 0.562, 0.325, 0.587, 0.273, 0.3, 0.334, 0.284, 0.256, 0.325, 0.308, 0.325, 0.317, 0.32, 0.358, 0.282, 0.314]
const ENGINES := ["dd", "dd", "dd", "tsp", "ct-v8", "b-v8", "b-i6r", "dd", "tsu", "dd", "su-low", "su-mid", "ev", "tsp", "b-v8", "b-i6r", "su-low", "b-i6r", "ev", "ev", "ev", "ev", "ds8", "gv8", "ds8", "ds8", "ds8", "su-low", "ds8", "su-low", "b-i6r", "b-i6r", "dd", "su-low", "b-i6r", "su-mid", "b-v8", "b-i6r", "b-i6r", "dd", "su-low", "gv8"]
const NAMES := ["100 ta devor","Beton to‘siq","Tezlik lentasi","Gidravlik press","100 qavat","Qulayotgan ko‘prik","Maydalagich","Poyezd va avtomobillar","1 000 ta zina","Tebranma bolg‘alar","Sunami","Elektromagnit","360° halqa","Raketa sakrashi","Muzli dovon","Muzda tormoz","Gigant g‘ildirak","Sayyora gravitatsiyasi","Tornado"]
const HINT := ["Yengil panellarni yorib o‘ting","Zarba oldidagi tezlikni o‘lchang","G‘ildirak tezligi va yuklanish","Tomni bosqichma-bosqich ezing","Tushish balandligini tanlang","Plitalar qulashidan oldin o‘ting","Aylanma vallar orasidagi bosim","Poyezd nechta mashinani suradi?","Pastga tushib, kuzovni asrang","Bolg‘alardan chetlab o‘ting","To‘lqindan oldin marraga yeting","Magnit qo‘yib yuborganda nima bo‘ladi?","Halqaning tepasida tezlikni saqlang","Tezlatgich va 24° tramplin","Muzda eng yuqori nuqtaga chiqing","Chiziqdan so‘ng avtomatik tormoz","Ulkan shinadan qoching","Bir xil tramplin, uch xil tortishish","Girdob markazidan qoching"]
const DEFAULT := [300,110,300,100,100,120,30,80,80,100,110,60,130,180,55,65,100,90,90]
const WORLDS := ["Oy","Yer","Yupiter"]
const G := [1.62,9.80665,24.79]
const DROP_HEIGHTS := [1,3,5,8,12,15,20,50,100,200,300,500]
const HZ := 60
const SUB := 6
const END := 20.0
const RADIUS := 13.0
const LOOP_START := 40.0
const WALL_X := 32.0
const SPACING := 4.6
const PANEL_J := 46000.0
const SLOPE := 0.22
const STEP_X := 0.68
const STEP_H := 0.18
const FINISH := 240.0
const TRAIN_M := 78000.0
const TRAIN_SPACING := 6.5
const TRAIN_MAX_CARS := 10
const RAMP := 0.44523
var mode := 0
var vehicle := 0
var target := 300.0
var height := 300.0
var inverted := false
var bottom_crush := 0.0
var drop_energy := 0.0
var return_energy := 0.0
var _touch := -1.0
var _release := -1.0
var _hop_speed := 0.0
var gravity := 9.80665
var planet := 1
var count := 5
var rail_roster := PackedInt32Array()
var _captured_mass := 0.0
var mass := 1265.0
var rolling_radius:=0.32
var tare := 1265.0 # cargo changes inertia, not sheet metal stiffness
var length_m := 4.515
var roof := 1.445
var wheelbase := 2.60
var cda := 0.68
var mu := 0.96
var t := 0.0
var real_t := 0.0
var pos := Vector3.ZERO
var v := Vector3.ZERO
var angle := Vector3.ZERO
var omega := Vector3.ZERO
var wheel := 0.0
# Front hubs are independent of the rear rolling distance in a barrier test.
var front_angle := Vector2.ZERO
var hub_bind := Vector2.ZERO
var skid_work := 0.0
var engine_rpm := 0.0
var engine_load := 0.0
var gear := 0
var shift_left := 0.0
const RATIOS := [4.45, 2.91, 1.89, 1.45, 1.0, 0.74] # illustrative six-speed transaxle
const FINAL_DRIVE := 3.42

func _powertrain(dt:float,gas:float)->void:
	var axle:=speed_mps()*60.0/(TAU*rolling_radius)
	var electric:bool=ENGINES[vehicle]=="ev"
	var diesel:bool=ENGINES[vehicle]=="ds8"
	var coupled:=axle*FINAL_DRIVE*(0.83 if diesel else 1.0)
	var cut:=mode==1 and contact_time>=0.0
	var pedal:=0.0 if braking or cut else clampf(gas,0.0,1.0)
	var demand:=clampf(pedal+0.28*minf(1.0,speed_mps()/30.0),0.0,1.0) if not braking and not cut else 0.0
	if electric:
		gear=0
		engine_rpm=clampf(axle*9.0,0.0,16500.0) if not cut else 0.0
		engine_load=lerpf(engine_load,demand,1.0-exp(-dt*18.0)) if dt>0 else demand
		return
	var up:=(2100.0+1300.0*pedal) if diesel else 3300.0+2300.0*pedal
	if engine_rpm==0.0:
		while gear<5 and coupled*RATIOS[gear]>up:gear+=1
	elif not cut and shift_left<=0:
		if gear<5 and coupled*RATIOS[gear]>up:
			gear+=1
			shift_left=0.19
		elif gear>0 and coupled*RATIOS[gear]<1350.0:
			gear-=1
			shift_left=0.14
	shift_left=maxf(0.0,shift_left-dt)
	var wanted:=clampf(coupled*RATIOS[gear],820.0+pedal*1200.0,6200.0)
	if diesel:wanted=clampf(wanted,720.0,3600.0)
	if cut:wanted=820.0
	if shift_left>0.0:demand*=0.18
	engine_rpm=wanted if engine_rpm==0.0 else lerpf(engine_rpm,wanted,1.0-exp(-dt*10.0))
	engine_load=lerpf(engine_load,demand,1.0-exp(-dt*14.0)) if dt>0 else demand

func _front_hubs(distance:float,was_folding:bool)->void:
	# During crush the chassis moves even though normal driving is suspended.
	if was_folding:wheel-=distance/rolling_radius
	var travel:=distance/rolling_radius
	for side in 2:
		var depth:float=solver.depth[1+6*side] if solver else crush.x
		var clearance:=0.5*(length_m-wheelbase)-rolling_radius
		# Permanent intrusion past the tyre shoulder progressively clamps the rim.
		hub_bind[side]=maxf(hub_bind[side],smoothstep(0.045,rolling_radius*1.22,depth-clearance))
		if _detachment.get("side",-1)==side:continue
		front_angle[side]-=travel*(1.0-hub_bind[side])

var steer := 0.0
var crush := Vector3.ZERO # permanent deformation in m, front / roof / side
var absorbed := 0.0
var peak_g := 0.0
var max_force := 0.0
var last_g := 0.0
var force := 0.0
var peak_speed := 0.0
var first_speed := -1.0
var hits := 0
var broken := 0
var progress := 0.0
var slow := 0.0
var done := false
var status := ""
var finish_time := -1.0
var grounded := true
var ring := -1.0
var machine := 0.0
# Each entry stores contact position, permanent crush and elapsed stroke.
var capture_x:=PackedFloat64Array()
var capture_limit:=PackedFloat64Array()
var capture_depth:=PackedFloat64Array()
var mover := 0.0
var mover_v := 0.0
var air_start := -1.0
var events: Array = []
var result := 0.0
var unit := "m"
var brake_x := -1.0
var spring := 0.0
var spring_v := 0.0
var lean := Vector2.ZERO # sprung mass pitch and roll in radians
var lean_rate := Vector2.ZERO
var braking := false
var side_left := 0.0
var side_right := 0.0

# Second-order response to the inertial moments about the suspension.
# Ride frequencies and CG height are gameplay estimates. Never rotate the axles.
func _suspension(dt:float, longitudinal:float, lateral:float) -> void:
	var h := 0.36*roof
	var target_lean := Vector2(clampf(longitudinal*h/wheelbase*0.024,-0.082,0.055),
		clampf(-lateral*h*0.012,-0.094,0.094))
	var freq := Vector2(9.8,10.9)*sqrt(tare/mass)
	lean_rate += ((target_lean-lean)*freq*freq-1.24*freq*lean_rate)*dt
	lean += lean_rate*dt

var _last_step := 0
var _last_hammer := -1
var _last_fx := -1.0
var _max_y := 0.0
var _landing := false
var _pressed := false
var contact_speed := -1.0
var contact_time := -1.0
# Idealised single-use crush cartridge. Peak resistance stays below the
# smallest car's yield threshold. Assumptions for gameplay, not test data.
const PAD_STROKE := 0.80
const PAD_YIELD := 60000.0
const PAD_RATE := 75000.0
var padded := false
const PostSolver=preload("res://lab/post_solver.gd")
const Cage=preload("res://lab/cage.gd")
## Node-beam body (cage.gd) for the cars that use it, null otherwise.
var cage
## Dense dynamic soft body for the struck front (softbody.gd), frontal
## tests only. It runs from first contact until the metal is at rest.
const Soft=preload("res://lab/softbody.gd")
var front_body
## The dense net only shapes the drawn car and places its parts; it never
## feeds back into the stroke. Bulk physics sweeps may switch it off.
static var fine_net:=true
var _soft_v:=-1.0
var soft_ms:=0.0
var section_factor:=1.0
var guided:=true
var pad_stroke:=PAD_STROKE
var pole:=0
var solver:PostSolver

func pole_z() -> float:
	return [0.0,0.0,-0.45,0.45,-0.5625][pole]

func configure_post(choice:int) -> void:
	pole=choice
	pad_stroke=0.4 if choice==4 else PAD_STROKE
	if cage: cage.select_section(false,pole)
	solver=null
	if pole>0 and _own_nose():padded=false
	elif pole>0:
		padded=false
		# 4: 40% offset face over the driver's side, with an estimated crush cartridge.
		solver=PostSolver.new([4,4,2,6,1][pole],tare,length_m,1 if pole==4 else 0)

## The computed run of this obstacle bends the car itself; without one the nose is nine coupled strips.
func _own_nose()->bool:
	return fe.has("cases") and (pole==0 or FeCase.nose(fe,pole)!="front")

func profile() -> PackedFloat32Array:
	return PackedFloat32Array(Array(solver.depth)) if solver else PackedFloat32Array()
var pad_x := 0.0
var pad_j := 0.0
var _body_speed := 0.0
var _body_time := 0.0
var unmodelled_j := 0.0
var _folding := false
var _nose0 := 0.0
var _work0 := 0.0
var _face := 0.0
var _rebound := 0.0
const WheelRelease = preload("res://lab/wheel_release.gd")
var _detachment := {}
var _bonnet_lift := Vector2.ZERO
var _bonnet_latch_failed := false
var _wheel_release: WheelRelease
var _mount_z := Vector2.ZERO
var _mount_v := Vector2.ZERO
var _mount_sampled := false

var door_events:=[{},{}]
var _auto_slow := true

var _last_spin := 0.0
var belt_speed := 0.0
var frame_peak := 0.0
var frame_force := 0.0

func _init(test := 0, car := 0, speed := 300.0, drop := 300.0, world := 1, cars := 5):
	mode = test
	vehicle = car
	rolling_radius=RADII[car]
	target = speed
	planet = world
	count = clampi(cars,1,TRAIN_MAX_CARS) if mode==7 else cars
	height = drop
	mass = CARS[car][2]
	tare = mass
	wheelbase = CARS[car][3]
	length_m = CARS[car][4]
	roof = CARS[car][5]
	cda = CARS[car][6]
	gravity = G[world] if mode == 17 else G[1]
	mu = 0.105 if mode in [14,15] else 0.96
	v.x = target / 3.6
	if mode in [2,3,4,7,11]:
		v.x = 0.0
	if mode == 4:
		pos.y = height
		grounded = false

	if mode == 7:
		mover = -28.0
		mover_v = target / 3.6
	if mode == 3:
		machine = roof + 1.1
	if mode in [10,16]:
		mover = -30.0
		mover_v = 29.0 if mode == 10 else 32.0
	if mode == 6:
		v.x = minf(v.x,11.0)
	if mode == 8:
		pos.y = STEP_H * 1000.0
	peak_speed = speed_mps()
	_powertrain(0.0,0.0)
	_fe_setup()
	if Cage.uses(car):
		cage = Cage.new(car, length_m, roof, tare)
		cage.select_section(mode==3,pole)
		if mode==1 and fine_net:front_body=Soft.new(length_m,Cage.WIDTH[car],tare)

## Unknown/empty slots repeat the leading model, matching existing railway tests.
## Call once before stepping: the captured consist cannot change mid-run.
func configure_rail(roster: PackedInt32Array) -> void:
	if mode!=7 or t>0.0:
		return
	rail_roster.resize(count)
	for i in count:
		var id:=roster[i] if i<roster.size() else -1
		rail_roster[i]=id if i>0 and id>=0 and id<CARS.size() else vehicle

func rail_car(slot: int) -> int:
	return rail_roster[slot] if slot>=0 and slot<rail_roster.size() else vehicle

func rail_length(slot: int) -> float:
	return CARS[rail_car(slot)][4]

func _rail_impact(slot: int, edge: float) -> float:
	var model:=rail_car(slot)
	var contact:=TRAIN_SPACING*slot-rail_length(slot)*0.5
	var total:=TRAIN_M+_captured_mass
	# The UI applies the same chosen cargo to each of the parked cars.
	var own_tare:float=CARS[model][2]
	var next_mass:=own_tare+maxf(0.0,mass-tare)
	var u:=mover_v
	mover_v*=total/(total+next_mass)
	var lost:=0.5*total*next_mass/(total+next_mass)*u*u
	var work0:=absorbed
	crush.x=0.0
	# Use the struck car's own dimensions and mass in the existing
	# irreversible-crush calculation, then restore the leading vehicle.
	var primary_mass:=mass
	var primary_tare:=tare
	var primary_length:=length_m
	mass=next_mass
	tare=own_tare
	length_m=rail_length(slot)
	impact(mover_v,lost,0,Vector3(contact,0.81,0))
	mass=primary_mass
	tare=primary_tare
	length_m=primary_length
	_captured_mass+=next_mass
	unmodelled_j+=maxf(0.0,lost-(absorbed-work0))
	capture_x.append(contact)
	capture_limit.append(crush.x)
	var depth:=minf(crush.x,maxf(0.0,edge-contact))
	capture_depth.append(depth)
	return edge+rail_length(slot)-depth

func speed_mps() -> float:
	return absf(_last_spin) if mode == 2 else v.length()

func energy() -> float:
	if mode == 2: return 0.5 * 62.0 * _last_spin**2
	return 0.5 * mass * v.length_squared()

func ground(x: float) -> float:
	match mode:
		5:
			if x > 6 and x < FINISH and t > 1.1 + floor((x - 6) / 6.0) * 0.21: return -42.0
		8: return STEP_H * (1000.0 - clampf(floor((x - 8.0) / STEP_X)+1.0,0.0,1000.0))
		13,17: return (x - 10.0) * RAMP if x > 10 and x <= 30 else 0.0
		14: return clampf(x - 12,0.0,210.0) * SLOPE
	return 0.0

static func hammer(i: int, time: float) -> Vector2:
	var theta := 1.02 * sin(2.45 * time + i * 1.92)
	return Vector2(7.2 - 6.25 * cos(theta),6.25 * sin(theta))

func _end(msg: String, delay := 1.25) -> void:
	if finish_time < 0:
		status = msg
		finish_time = t + delay

# F(d)=yield + rate*d. Integrate F over permanent displacement. The excess
# beyond the crush stroke is NOT assigned to the body as recoverable energy.
func deform(work: float, axis: int) -> void:
	if axis==1 and mode not in [3,4] and fe.has("cases") and fe.cases.has("drop") and grounded_side():
		_sag(work)
		return
	var before := crush[axis]
	var yield_n := [155000.0,46000.0,79000.0][axis] as float
	var rate := [390000.0,123000.0,215000.0][axis] as float
	var limit := [length_m * 0.44,roof * 0.79,0.78][axis] as float
	if not fe.is_empty():
		# the shapes this car can take are computed up to these depths
		if axis==0:
			yield_n=nose_yield*1350.0
			rate=nose_rate*1350.0
			limit=nose_stroke
		elif axis==1 and fe.cases.has("press"):
			# work and depth go together as they did under the computed plate; the metal needs time to fold
			var c:Dictionary=fe.cases.press
			var from:=FeCase.energy(c,maxf(before,_roof_goal)/fe_scale.y)
			_roof_goal=maxf(_roof_goal,FeCase.depth_for(c,from+work/mass)*fe_scale.y)
			absorbed+=mass*(FeCase.energy(c,_roof_goal/fe_scale.y)-from)
			max_force=maxf(max_force,mass*FeCase.resistance(c,_roof_goal/fe_scale.y)/fe_scale.y)
			return
		elif axis==2 and fe.cases.has("side_l"):limit=minf(limit,FeCase.maximum(fe.cases.side_l)*fe_scale.z)
	yield_n *= tare / 1350.0
	rate *= tare / 1350.0
	var f := yield_n + rate * before
	var d := minf(limit - before, (sqrt(f*f + 2.0 * rate * maxf(work,0.0)) - f) / rate)
	d = maxf(0.0,d)
	crush[axis] = before + d
	absorbed += f*d + 0.5*rate*d*d
	if d > 0: max_force = maxf(max_force,f + rate*d)

func impact(dv: float, work: float, axis: int, at: Vector3, kind := "metal") -> void:
	if first_speed < 0: first_speed = v.length()
	hits += 1
	var start := crush[axis]
	deform(work,axis)
	# A finite pulse width approximates load duration for display. It is not
	# an occupant acceleration, even in a head-on stop.
	var pulse := clampf(2.0 * (crush[axis]-start + 0.08) / maxf(dv,1.0),0.014,0.16)
	force = mass * absf(dv) / pulse
	max_force = maxf(max_force,force)
	last_g = force / mass / G[1]
	peak_g = maxf(peak_g,last_g)
	if t - _last_fx > 0.055 or kind == "panel":
		events.append([t,at,dv,kind,real_t])
		_last_fx = t
	if hits == 1 and _auto_slow:
		slow = 1.25

func _front_stop() -> void:
	contact_speed = maxf(0.0,v.x)
	contact_time = t
	_folding = true
	_nose0 = crush.x
	_work0 = absorbed
	_body_time=t
	_body_speed=contact_speed
	if (padded or pole==4) and mode==1:
		var capacity:=PAD_YIELD*pad_stroke+0.5*PAD_RATE*pad_stroke**2
		_body_speed=sqrt(maxf(0.0,contact_speed**2-2.0*capacity/mass))
		var w:=sqrt(PAD_RATE/mass)
		var a:=PAD_YIELD/PAD_RATE
		var b:=contact_speed/w
		_body_time+=maxf(0.0,atan2(b,a)-asin(clampf(_body_speed/maxf(w*sqrt(a*a+b*b),0.001),0,1)))/w
	_rebound = minf(0.1*_body_speed,8.0)
	if solver:solver.start(mass,_body_speed,_rebound)
	_face = WALL_X + broken*SPACING - (0.5 if mode==1 else 0.055)
	pos.x = _face - length_m*0.5 + crush.x
	if first_speed < 0: first_speed = contact_speed
	hits += 1
	events.append([t,Vector3(_face,0.65,pos.z+pole_z()),contact_speed,"metal",real_t])
	if hits==1 and _auto_slow: slow=1.25
	_end("Zarba qayd etildi")

# Analytic unloading of an elastic spring using the reserved energy.
# The unloading force begins at or below the last compressive force.
var _unload_rate:=0.0
var _unload_phase:=0.0
var _peak_x:=0.0
var recovery:=0.0
func _begin_release()->void:
	if _rebound<=0.00001:return
	_peak_x=pos.x
	_unload_rate=minf(130.0,force/(mass*_rebound))
	_unload_phase=0.0
	_folding=true
	v.x=0.0
	spring_v=0.0

func _elastic_return(dt:float)->void:
	_unload_phase=minf(PI*0.5,_unload_phase+dt*_unload_rate)
	recovery=_rebound*(1.0-cos(_unload_phase))/_unload_rate
	pos.x=_peak_x-recovery
	v.x=-_rebound*sin(_unload_phase)
	force=mass*_rebound*_unload_rate*cos(_unload_phase)
	last_g=force/(mass*G[1])
	_suspension(dt,-force/mass,0.0)
	if _unload_phase>=PI*0.5:
		_folding=false
		return_energy=0.5*mass*_rebound**2
		spring_v=minf(0.49,_rebound*0.15)

func _compress(dt:float) -> void:
	# Exact solution of m*x'' = -(Fy+k*x)/(1-e²), from first contact to
	# zero velocity. Stop at available stroke and report the energy deficit.
	if (padded or pole==4) and mode==1:
		var wp:=sqrt(PAD_RATE/mass)
		var phi:=(minf(t,_body_time)-contact_time)*wp
		var offset:=PAD_YIELD/PAD_RATE
		pad_x=clampf(offset*(cos(phi)-1.0)+contact_speed*sin(phi)/wp,0,pad_stroke)
		pad_j=pad_x*(PAD_YIELD+0.5*PAD_RATE*pad_x)
		if t<_body_time or _body_speed<=0.0:
			pos.x=_face-length_m*0.5+pad_x
			v.x=maxf(0.0,contact_speed*cos(phi)-wp*offset*sin(phi))
			force=PAD_YIELD+PAD_RATE*pad_x
			last_g=force/(mass*G[1])
			peak_g=maxf(peak_g,last_g)
			_suspension(dt,-force/mass,0.0)
			if t>=_body_time:
				_folding=false
				v.x=0.0
			return
	if _own_nose():
		_fe_fold(dt)
		return
	if solver:
		solver.set_scale(section_factor*tare/1350.0)
		solver.advance(minf(dt,t-_body_time),mass,_body_speed,_rebound)
		crush.x=solver.travel
		pos.x=_face+pad_x-length_m*0.5+crush.x
		absorbed=solver.work
		v.x=solver.speed
		force=solver.force/(1.0-(_rebound/maxf(0.0001,_body_speed))**2)
		last_g=force/(mass*G[1])
		peak_g=maxf(peak_g,last_g)
		_suspension(dt,-force/mass,0)
		if solver.finished:
			unmodelled_j=maxf(0.0,solver.budget-absorbed)
			_folding=false
			spring_v=0.64
		return
	if cage and mode==1:
		# Integrate a linear hardening law exactly over this substep.
		# Recover velocity from remaining work, avoiding Vector3 rounding.
		var ratio:=1.0-(_rebound/maxf(0.0001,_body_speed))**2
		var budget:=0.5*mass*(_body_speed**2-_rebound**2)
		var remaining:=maxf(0.0,budget-absorbed+_work0)
		var speed:=sqrt(2.0*remaining/(mass*ratio))
		var rate:=nose_rate*tare*section_factor
		var load:=(nose_yield*tare*section_factor+rate*crush.x)
		var freq:=sqrt(rate/(mass*ratio))
		var stop:=atan2(speed*freq*mass*ratio,load)
		var theta:=minf(stop,minf(dt,t-_body_time)*freq)
		var dx:=minf(nose_stroke-crush.x,load/rate*(cos(theta)-1.0)+speed/freq*sin(theta))
		absorbed+=minf(remaining,dx*(load+0.5*rate*dx))
		crush.x+=dx
		pos.x=_face+pad_x-length_m*0.5+crush.x
		force=(load+rate*dx)/ratio
		last_g=force/(mass*G[1])
		peak_g=maxf(peak_g,last_g)
		_suspension(dt,-force/mass,0.0)
		v.x=speed*cos(theta)-load/(mass*ratio*freq)*sin(theta)
		if theta>=stop or crush.x>=nose_stroke-0.000001:
			_folding=false
			unmodelled_j+=maxf(0.0,budget-absorbed+_work0)
			v.x=-_rebound
			spring_v=0.64
		return
	var f := nose_yield*tare
	var k := nose_rate*tare
	var e := _rebound/maxf(0.0001,_body_speed)
	var w := sqrt(k/(mass*(1.0-e*e)))
	var a := f/k+_nose0
	var b := _body_speed/w
	var end_phase := atan2(b,a)
	var phase := minf((t-_body_time)*w,end_phase)
	var stroke := nose_stroke
	var x := clampf(a*cos(phase)+b*sin(phase)-f/k,_nose0,stroke)
	absorbed = _work0+(f+0.5*k*(x+_nose0))*(x-_nose0)
	crush.x = x
	pos.x = _face+pad_x-length_m*0.5+x
	v.x = w*(b*cos(phase)-a*sin(phase))
	force = (f+k*x)/(1.0-e*e)
	last_g = force/(mass*G[1])
	peak_g = maxf(peak_g,last_g)
	_suspension(dt,-force/mass,0.0)
	spring = -0.065*sin(PI*phase/maxf(end_phase,0.0001))
	if phase>=end_phase or x>=stroke:
		_folding=false
		unmodelled_j+=maxf(0.0,0.5*mass*(_body_speed**2-_rebound**2)-(absorbed-_work0))
		v.x=-_rebound
		spring_v=0.64
		spring=0.0

## The nose folds as in the finite-element run: at every depth the metal has taken the work it took there. Off the
## middle line the car swings round what it hit.
func _fe_fold(dt:float)->void:
	var c:Dictionary=fe.cases[FeCase.nose(fe,pole)]
	var deepest:=FeCase.maximum(c)*fe_scale.x
	var share:=tare/mass                 # the load pushes, only the car gives way
	var turn:=_fe_swing(c)
	var kept:=0.5*(turn.y*turn.y+FeFall.GYRATION.y*turn.x*turn.x)
	var ratio:=1.0-(_rebound**2+2.0*kept)/maxf(0.0001,_body_speed)**2
	var brought:=0.5*_body_speed*_body_speed*ratio
	var bent:=FeCase.energy(c,_nose0/fe_scale.x)
	# A car faster than the run cannot fold deeper than the run did: it meets a load as much higher, and what the
	# metal of the run did not take is reported apart.
	var most:=share*(FeCase.energy(c,FeCase.maximum(c))-bent)
	var hard:=share*maxf(1.0,brought/maxf(0.01,most))
	var x:=crush.x
	var speed:=sqrt(2.0*maxf(0.0,brought-hard*(FeCase.energy(c,x/fe_scale.x)-bent))/ratio)
	var hold:=hard*FeCase.resistance(c,x/fe_scale.x)/fe_scale.x/ratio
	var h:=minf(dt,t-_body_time)
	var stopped:=speed<=hold*h
	x=minf(deepest,x+(speed*speed/(2.0*maxf(1.0,hold)) if stopped else speed*h-0.5*hold*h*h))
	if stopped or hard*(FeCase.energy(c,x/fe_scale.x)-bent)>=brought:
		# the depth at which the metal has taken all of the energy
		stopped=true
		x=clampf(FeCase.depth_for(c,bent+brought/hard)*fe_scale.x,crush.x,deepest)
	var left:=maxf(0.0,brought-hard*(FeCase.energy(c,x/fe_scale.x)-bent))
	absorbed+=mass*share*(FeCase.energy(c,x/fe_scale.x)-FeCase.energy(c,crush.x/fe_scale.x))
	if c.has("yaw"):
		angle.y+=FeCase.at_depth(c,c.yaw,x/fe_scale.x)-FeCase.at_depth(c,c.yaw,crush.x/fe_scale.x)
		pos.z+=(FeCase.at_depth(c,c.drift,x/fe_scale.x)-FeCase.at_depth(c,c.drift,crush.x/fe_scale.x))*fe_scale.z
	crush.x=x
	pos.x=_face+pad_x-length_m*0.5+crush.x
	v.x=sqrt(2.0*left/ratio)
	force=mass*hold
	last_g=hold/G[1]
	peak_g=maxf(peak_g,last_g)
	_suspension(dt,-hold,0.0)
	if stopped or left<=0.0 or x>=deepest-0.000001:
		_folding=false
		unmodelled_j+=mass*maxf(0.0,brought-share*(FeCase.energy(c,x/fe_scale.x)-bent))
		v.x=-_rebound
		spring_v=0.64
		if c.has("swing"):
			# it was still turning when the nose had stopped
			_swung=true
			omega.y=turn.x
			v.z=turn.y
			swing_j=mass*kept

var _swung:=false                        # turned by the obstacle: it slides on sideways until its tyres hold
var swing_j:=0.0

## Yaw rate and sideways speed the car keeps when its nose has stopped. A car faster than the run gets no more of
## them than the run had: the same forces turn it for a shorter time.
func _fe_swing(c:Dictionary)->Vector2:
	if not c.has("swing"):return Vector2.ZERO
	return Vector2(c.swing[0],c.swing[1])*minf(1.0,_body_speed/float(c.speed))

# Displacement-controlled platen. The four corners are lumped into a
# single vertical spring/damper at static ride height. No pitching moment
# for this centred load. Values are estimates, not vehicle calibration.
var damper_j:=0.0
var spring_j:=0.0
var damper_force:=0.0

func bump_travel()->float:
	var stroke:=0.092 if roof<1.8 else 0.122
	var extra:=maxf(0.0,mass-tare)*gravity/(95000.0*tare/1265.0)
	return maxf(0.032,stroke-extra)

# IIHS 2011 Chevrolet Cruze LS roof strength: 5.07 x curb weight.
# https://www.iihs.org/ratings/vehicle/chevrolet/cruze-4-door-sedan/2011
# Proxy peak only. Central platen, hinge depths and post-peak curve are
# artistic approximations, not the angled IIHS test or measured samples.
func roof_load(depth:float)->float:
	if fe.has("cases") and fe.cases.has("press"):return mass*FeCase.resistance(fe.cases.press,depth/fe_scale.y)/fe_scale.y
	if vehicle!=0:return (46000.0+123000.0*depth)*tare/1350.0*section_factor
	var peak:=5.07*tare*G[1]
	var rise:=smoothstep(0.0,0.092,depth)
	var fold:=smoothstep(0.092,0.205,depth)
	var doors:=smoothstep(0.32,0.59,depth)
	var floor_load:=smoothstep(0.66,1.04,depth)
	var shape:=0.38+0.62*rise-0.41*fold+0.62*doors+1.22*floor_load
	return peak*shape*lerpf(1.0,section_factor,smoothstep(0.127,0.32,depth))

func _press_step(dt:float)->void:
	var limit:=roof*0.23
	var stroke:=bump_travel()
	var stiffness:=95000.0*tare/1265.0
	var damping:=2.0*0.34*sqrt(stiffness*0.86*mass)
	var bump_start:=stroke*0.67
	var bump_rate:=stiffness*4.2
	spring_v=0.0
	damper_force=0.0
	if machine>roof:
		machine=maxf(roof,machine-0.62*dt)
		return
	if not _pressed:
		_pressed=true
		hits+=1
		if _auto_slow:slow=1.25
	# Until the bump stops bottom, the ram moves the sprung mass only.
	# The hub nodes remain on the ground. Damping dissipates energy only
	# during motion, unlike the load stored in both elastic elements.
	var travel:=-spring
	if travel<stroke:
		var next:=minf(stroke,travel+0.62*dt)
		spring_v=-(next-travel)/dt
		spring=-next
		machine=roof-next
		var bump:=maxf(next-bump_start,0.0)
		damper_force=-damping*spring_v
		spring_j=0.5*(stiffness*next*next+bump_rate*bump*bump)
		damper_j+=damper_force*(next-travel)
		force=stiffness*next+bump_rate*bump+damper_force
		return
	# Power-limited ram slows at each load peak. Integrate the work
	# across the actual stroke, including the last partial step.
	var load:=roof_load(crush.y)
	if machine<=limit:
		force=load
		return
	var budget:=(29000.0 if vehicle==0 else 52000.0*maxf(1.0,tare*roof/3800.0))*dt
	if not fe.is_empty():budget=260000.0*dt     # a baler: the caged roof takes 2.5 MN at the end
	var delta:=minf(0.62*dt,machine-limit)
	var end_load:=roof_load(crush.y+delta)
	if 0.5*(load+end_load)*delta>budget:
		var lo:=0.0
		var hi:=delta
		for i in 12:
			var mid:=0.5*(lo+hi)
			if 0.5*(load+roof_load(crush.y+mid))*mid>budget:hi=mid
			else:lo=mid
		delta=lo
		end_load=roof_load(crush.y+delta)
	if crush.y==0.0:events.append([t,pos+Vector3.UP*machine,0.62,"metal",real_t])
	machine=maxf(limit,machine-delta)
	force=end_load
	absorbed+=0.5*delta*(load+end_load)
	crush.y=roof-machine-stroke
	if machine<=limit:_end("Press to‘xtadi")

func _rig(dt: float) -> void:
	match mode:
		2:
			# Servo-driven rollers with finite torque and effective wheel inertia.
			belt_speed = target / 3.6 * smoothstep(0.0,4.0,t)
			var traction := clampf((belt_speed-_last_spin)*2200.0,-mu*mass*gravity,mu*mass*gravity)
			_last_spin += traction / 62.0 * dt
			wheel -= _last_spin * dt / rolling_radius
			machine += belt_speed * dt
			force = traction
			if t >= 7.0: _end("Lenta sinovi tugadi",0.0)
		3:
			_press_step(dt)
		7:
			# Inelastic capture of each parked car. No engine thrust after contact.
			mover += mover_v*dt
			# Cars face the locomotive. The packed length determines where
			# the next contact occurs, independently of the camera and FPS.
			var edge:=mover
			for i in broken:
				var progress:=maxf(0.0,edge-capture_x[i])
				capture_depth[i]=minf(capture_limit[i],progress)
				edge+=rail_length(i)-capture_depth[i]
			while broken<count and edge>=TRAIN_SPACING*broken-rail_length(broken)*0.5:
				edge=_rail_impact(broken,edge)
				broken+=1
			if broken>0:
				crush.x=capture_depth[0]
				pos.x=mover+length_m*0.5-crush.x
				v.x=mover_v
				wheel=maxf(0.0,pos.x)/rolling_radius
			if broken >= count: _end("Tarkib bilan to‘qnashuv",0.85)
		11:
			if fe_fall:
				_falling(dt)
				return
			crush.y=move_toward(crush.y,maxf(crush.y,_roof_goal),7.0*dt)
			var h := maxf(0.75,10.0-pos.y-roof)
			var magnetic := minf(6.0*mass*gravity,1900000.0/(h*h)) if t<3.2 else 0.0
			force = magnetic
			v.y += (magnetic/mass-gravity)*dt
			pos.y += v.y*dt
			if pos.y >= 10.0-roof:
				if not _pressed:
					impact(v.y,0.5*mass*v.y*v.y,1,pos+Vector3.UP*roof)
					_pressed = true
				pos.y = 10.0-roof+(0.0 if fe.is_empty() else crush.y)
				v.y = minf(0.0,v.y)
				if t>3.2 and fe.has("cases") and fe.cases.has("press"):
					_start_fall()
					return
			if pos.y <= 0.0:
				pos.y = 0.0
				if t>3.2 or magnetic < mass*gravity:
					if t>3.2 and finish_time<0:
						impact(absf(v.y),energy()*0.33,1,pos)
						_end("Yerga tushdi")
					else: _end("Magnit kuchi yetmadi")
				v.y = 0.0
			_max_y = maxf(_max_y,pos.y)

func _loop(dt: float) -> void:
	# v along the track; below the axis a car that has run out of speed rolls back down
	var u := v.dot(Vector3(cos(ring),sin(ring),0))
	var drag := (0.014*gravity+0.6125*cda*u*u/mass)*dt
	u = move_toward(u,0.0,drag)-gravity*sin(ring)*dt
	ring += u*dt/RADIUS
	var load_g := u*u/(gravity*RADIUS)+cos(ring)
	peak_g = maxf(peak_g,load_g)
	# both axles stand on the curve, so the middle of the car is a little inside it
	var r := lerpf(RADIUS,sqrt(RADIUS*RADIUS-0.25*wheelbase*wheelbase),minf(1.0,minf(ring,TAU-ring)/0.12))
	pos = Vector3(LOOP_START+r*sin(ring),RADIUS-r*cos(ring),0)
	angle.z = ring
	v = Vector3(cos(ring)*u,sin(ring)*u,0)
	wheel -= u*dt/rolling_radius
	if ring >= TAU or ring<=0.0:
		_end("Halqa to‘liq o‘tildi" if ring>=TAU else "Halqadan qaytib tushdi",0.8)
		angle.z = 0
		pos.y = 0.0
		v.y = 0
		ring = -2.0
	elif load_g <= 0.0:
		air_start = t
		omega.z = u/RADIUS
		ring = -2.0
		grounded = false

# Guided vertical drop. All lengths in metres, loads in newtons. Integrate
# air drag on approach, then solve the loaded stroke analytically including
# weight. Stroke limits and stiffness are model assumptions, not OEM data.
func _drop(dt:float) -> void:
	if _release>=0.0:
		var age:=t-_release
		pos.y=maxf(0.0,_hop_speed*age-0.5*gravity*age*age)
		v.y=_hop_speed-gravity*age
		if age>=2.0*_hop_speed/gravity:
			v.y=0.0
			grounded=true
		return
	if _touch<0.0:
		var down:float=-v.y
		var acc:=gravity-0.6125*cda*down*down/mass
		var travel:=dt*(down+0.5*acc*dt)
		if pos.y>travel:
			pos.y-=travel
			v.y-=acc*dt
			return
		first_speed=sqrt(maxf(0.0,down*down+2.0*acc*pos.y))
		_touch=t-dt+2.0*pos.y/maxf(0.001,down+first_speed)
		drop_energy=0.5*mass*first_speed**2
		pos.y=0
		hits=1
		events.append([_touch,Vector3(0,0.16,0),first_speed,"metal",real_t])
		if _auto_slow:slow=1.25
		_end("Tom bilan tushdi" if inverted else "G‘ildirak bilan tushdi",1.75)
	var f:float=(46000.0 if inverted else 102000.0)*tare/1350.0
	var k:float=(123000.0 if inverted else 510000.0)*tare/1350.0
	var limit:=roof*(0.72 if inverted else 0.51)
	if not fe.is_empty() and fe.cases.has("press" if inverted else "drop"):
		if inverted:_computed_roof(dt)
		else:_computed_landing(dt)
		return
	var w:=sqrt(k/mass)
	var a:float=(f-mass*gravity)/k
	var b:=first_speed/w
	var stop:=atan2(b,a)
	var phase:=minf(stop,(t-_touch)*w)
	var x:=clampf(a*(cos(phase)-1.0)+b*sin(phase),0.0,limit)
	if inverted:crush.y=x
	else:bottom_crush=x
	v.y=-maxf(0,w*(b*cos(phase)-a*sin(phase)))
	force=f+k*x
	last_g=force/(mass*gravity)
	absorbed=x*(f+0.5*k*x)
	peak_g=maxf(peak_g,last_g)
	if x>=limit or phase>=stop:
		unmodelled_j=maxf(0,drop_energy+mass*gravity*x-absorbed)
		# Only the small recoverable fraction can launch the vehicle.
		return_energy=minf(absorbed*(0.003 if inverted else 0.014),mass*1.62)
		absorbed-=return_energy
		_hop_speed=sqrt(2.0*return_energy/mass)
		v.y=_hop_speed
		_release=t

## The car stands on its wheels (not on its roof) when the ground strikes it.
func grounded_side()->bool:
	return cos(angle.x)*cos(angle.z)>0.0 and mode not in [10,11,16]

## Landing on the roof: posts and cage give way with the force they had under the computed plate.
func _computed_roof(dt:float)->void:
	var c:Dictionary=fe.cases.press
	var deepest:=FeCase.maximum(c)*fe_scale.y
	var start:=0.5*first_speed*first_speed
	var x:=crush.y
	var down:=sqrt(maxf(0.0,2.0*(start+gravity*x-FeCase.energy(c,x/fe_scale.y))))
	var hold:=FeCase.resistance(c,x/fe_scale.y)/fe_scale.y
	var give:=down*dt-0.5*(hold-gravity)*dt*dt
	x=minf(deepest,x+maxf(0.0,give))
	if FeCase.energy(c,x/fe_scale.y)>start+gravity*x:
		# it stops within this step, where the metal has taken everything
		var low:=crush.y
		for i in 24:
			var mid:=0.5*(low+x)
			if FeCase.energy(c,mid/fe_scale.y)>start+gravity*mid:x=mid
			else:low=mid
		x=low
	var left:=maxf(0.0,start+gravity*x-FeCase.energy(c,x/fe_scale.y))
	absorbed+=mass*(FeCase.energy(c,x/fe_scale.y)-FeCase.energy(c,crush.y/fe_scale.y))
	crush.y=x
	v.y=-sqrt(2.0*left)
	last_g=hold/gravity
	force=mass*hold
	peak_g=maxf(peak_g,last_g)
	if give<=0.0 or left<0.02 or x>=deepest-0.0005:
		unmodelled_j=mass*left
		return_energy=minf(absorbed*0.014,mass*0.85)
		absorbed-=return_energy
		_hop_speed=sqrt(2.0*return_energy/mass)
		v.y=_hop_speed
		_release=t

const FeFall:=preload("res://lab/fe_fall.gd")
const FALLS:=[5,10,11,12,13,17,18]      # tests in which it can come down in any attitude
var fe_fall:RefCounted                   # the car while it flies and comes down in any attitude
var tail_crush:=0.0
var _roof_goal:=0.0                      # how far the roof is going to give way under the work done on it
var _fall_end:=0.0

## The road under the car: the river bed once the bridge has let it go, the inside of the loop.
func floor_y()->float:
	if mode==5 and fe_fall:return -42.0
	if mode==12 and fe_fall:
		var off:=clampf(absf(pos.x-LOOP_START),0.0,RADIUS)
		return RADIUS-sqrt(RADIUS*RADIUS-off*off)
	return ground(pos.x)

func _start_fall()->void:
	fe_fall=FeFall.new()
	if mode==12:fe_fall.bowl=Vector3(LOOP_START,RADIUS,RADIUS)
	fe_fall.build(fe,fe_scale,Transform3D(Basis.from_euler(angle),pos),v,omega,PackedFloat32Array([crush.x,tail_crush,crush.y,bottom_crush,side_left,side_right]),mass)

func fe_ready()->bool:
	return fe.has("cases") and fe.cases.has("tail")

## The wave front: its pressure on the tail folds it until the metal holds, and carries the car along.
const FOAM:=600.0                       # kg/m3, water full of air
func _wave(dt:float)->void:
	mover+=mover_v*dt
	if mover<pos.x-1.6 or fe_fall==null:return
	var over:float=mover_v-fe_fall.v.x
	var push:=0.5*FOAM*2.0*over*absf(over)/mass
	fe_fall.v.x+=push*dt
	fe_fall.lean_on(FeFall.TAIL,push,dt)

## Free flight and landing in any attitude.
func _falling(dt:float)->void:
	if mode==18:
		var r:=Vector3(pos.x-44.0,0,pos.z)
		var power:=clampf(1.0-r.length()/36.0,0,1)
		if power>0.25 and t<7.5 and not fe_fall.touched:
			var wind:=Vector3(-r.z,0,r.x).normalized()*58.0-r*1.3
			fe_fall.v+=(wind-fe_fall.v)*power*dt*2.0
			fe_fall.v.y+=power*dt*(56.0-pos.y*1.8)
			fe_fall.w=fe_fall.w.lerp(Vector3(1.2,2.0,0.75)*power,minf(1.0,3.0*dt))
	var before:bool=fe_fall.touched
	var was:float=fe_fall.taken
	var surface:=floor_y()
	for i in 4:
		if fe_loose.has(["FL","FR","RL","RR"][i]) and not fe_fall.torn.has(i):fe_fall.torn.append(i)
	fe_fall.step(dt,gravity,surface,0.0 if mode==17 else 0.6125*cda/mass)
	if mode!=18 and absf(fe_fall.centre.z)>5.3 and fe_fall.centre.z*fe_fall.v.z>0.0:
		# the barrier along the road
		var across:float=0.48*fe_fall.v.z*fe_fall.v.z
		var held:float=fe_fall.taken
		var blow:float=1.2*absf(fe_fall.v.z)
		fe_fall.centre.z=signf(fe_fall.centre.z)*5.3
		fe_fall.against(Vector3(0.0,0.0,signf(fe_fall.v.z)),across)
		fe_fall.v.z*=-0.2
		unmodelled_j+=mass*maxf(0.0,across-(fe_fall.taken-held))
		hits+=1
		events.append([t,Vector3(pos.x,0.65,fe_fall.centre.z),blow,"metal",real_t])
	var at:Transform3D=fe_fall.pose()
	pos=at.origin
	angle=at.basis.get_euler()
	v=fe_fall.v
	omega=fe_fall.w
	crush.x=fe_fall.crush[FeFall.NOSE]
	tail_crush=fe_fall.crush[FeFall.TAIL]
	crush.y=fe_fall.crush[FeFall.ROOF]
	bottom_crush=fe_fall.crush[FeFall.WHEELS]
	side_left=fe_fall.crush[FeFall.LEFT]
	side_right=fe_fall.crush[FeFall.RIGHT]
	crush.z=maxf(side_left,side_right)
	absorbed+=mass*(fe_fall.taken-was)
	for wheel in fe_fall.torn:
		var code:String=["FL","FR","RL","RR"][wheel]
		if fe_loose.has(code):continue
		var shape:="drop"
		for name in fe_depths():
			if fe_depths()[name]>float(fe_depths().get(shape,0.0)):shape=name
		_fe_wheel_off(code,shape,float(fe_depths().get(shape,0.0)))
	last_g=fe_fall.load/G[1]
	force=mass*fe_fall.load
	peak_g=maxf(peak_g,last_g)
	max_force=maxf(max_force,force)
	_max_y=maxf(_max_y,pos.y)
	if fe_fall.touched and not before:
		first_speed=fe_fall.speed
		hits+=1
		_landing=true
		events.append([t,Vector3(pos.x,surface,pos.z),fe_fall.speed,"metal",real_t])
		_last_fx=t
		if _auto_slow and fe_fall.speed>4.0:slow=1.25
		if mode in [13,17]:progress=maxf(0.0,pos.x-30.0)
		finish_time=-1.0
		_end("Yerga tushdi" if mode==11 else "Qo‘nish",2.0)
		_fall_end=t+9.0
	elif fe_fall.taken-was>1.5 and t-_last_fx>0.12:
		# the next side comes down
		events.append([t,Vector3(pos.x,surface,pos.z),maxf(2.0,sqrt(2.0*(fe_fall.taken-was))),"metal",real_t])
		_last_fx=t
	if fe_fall.touched and t<_fall_end and (v.length()>0.5 or omega.length()>0.5):finish_time=maxf(finish_time,t+1.3)     # still tumbling
	elif fe_fall.quiet>0.25:_end("Qo‘nish",1.0)
	if fe_fall.drivable() and mode!=11:
		grounded=true
		angle=Vector3(0.0,angle.y,0.0)
		surface=ground(pos.x)
		spring=clampf(pos.y-surface,-0.095,0.055)
		spring_v=-minf(1.2,maxf(0.0,first_speed)*0.2) if fe_fall.touched else 0.0
		pos.y=surface
		v.y=0.0
		omega=Vector3.ZERO
		if mode==12:_end("Halqadan qaytib tushdi",0.8)
		fe_fall=null

const HALF_DOOR:=0.925                  # model half width where the ram's face meets the car
var _sag_goal:=0.0                      # how far the last landing on the wheels squashes the car

## A landing on the wheels outside the drop test: the computed fall gives the sag for the energy.
func _sag(work:float)->void:
	var c:Dictionary=fe.cases.drop
	var own:=work/mass
	absorbed+=work
	if own<12.0:return                   # tyres and springs take it
	for i in c.work.size():
		if float(c.work[i])>=own or i==c.work.size()-1:
			_sag_goal=maxf(_sag_goal,float(c.depth[i])*fe_scale.y)
			return

# Pendulum rams (mode 9) against a car with computed cases. The ram is far heavier than the car and keeps its swing;
# the door gives way with the resistance found in the finite-element run and the car is carried along until it is as
# fast as the ram.
# In that run a 1500 kg ram at 18 m/s went 0.34 m into a 1545 kg car: 238 m/s2 on average.
const SIDE_YIELD:=100.0
const SIDE_RATE:=810.0
const RAM_R:=1.03
const RAM_FACE:=1.47
var _ram:={}
var _ram_gap:=PackedFloat32Array([9,9,9,9,9,9])

func _rams(dt:float)->void:
	if not _ram.is_empty():
		var at:=hammer(_ram.i,t)
		_ram.time+=dt
		if _ram.nose:
			# nose first into the side of the ram
			if v.x>0.0 and crush.x<nose_stroke:
				crush.x=minf(nose_stroke,crush.x+v.x*dt)
				var a:=nose_yield+nose_rate*crush.x/fe_scale.x
				force=mass*a
				last_g=a/gravity
				peak_g=maxf(peak_g,last_g)
				absorbed+=mass*a*v.x*dt
				v.x=maxf(0.0,v.x-a*dt)
			elif v.x>0.0:v.x=0.0
			v.z=move_toward(v.z,(at.y-_ram.last)/dt*0.6,30.0*dt)
			_ram.last=at.y
			return
		# door and sill give way under the ram: closing speed eaten by the car's resistance, both from the computed side run
		var x:float=side_left if _ram.dir>0.0 else side_right
		var limit:=FeCase.maximum(fe.cases["side_l" if _ram.dir>0.0 else "side_r"])*fe_scale.z
		var closing:float=_ram.dir*((at.y-_ram.last)/dt-v.z)
		_ram.last=at.y
		_ram.arm=pos.x-(24.0+20.0*int(_ram.i))
		if closing<=0.0 or absf(_ram.arm)>length_m*0.5+RAM_R or _ram.dir*(pos.z-at.y)-RAM_FACE-HALF_DOOR*fe_scale.z+x>0.03:return # the car slides on by itself
		var a:=SIDE_YIELD+SIDE_RATE*x
		if x>=limit:a=600.0
		a=minf(a,closing/dt)
		if x<limit:
			var give:=minf(limit-x,closing*dt)
			x+=give
			absorbed+=mass*a*give
		if _ram.dir>0.0:side_left=x
		else:side_right=x
		crush.z=maxf(side_left,side_right)
		v.z+=_ram.dir*a*dt
		omega.y+=_ram.dir*a*dt*clampf(_ram.arm,-1.4,1.4)/1.7
		force=mass*a
		last_g=a/gravity
		peak_g=maxf(peak_g,last_g)
		return
	for i in 6:
		var at:=hammer(i,t)
		var speed:=(hammer(i,t+dt).y-at.y)/dt
		var along:=pos.x-(24.0+20.0*i)
		var was:float=_ram_gap[i]
		var gap:=absf(at.y-pos.z)-RAM_FACE-HALF_DOOR*fe_scale.z
		_ram_gap[i]=gap
		if at.x-RAM_R>roof*0.75 or gap>0.0 or absf(along)>length_m*0.5+RAM_R*0.9:continue
		var side:=signf(pos.z-at.y)
		var closing:=side*(speed-v.z)
		if was>0.0 and closing>0.5 and absf(along)<length_m*0.5+0.2:
			_ram={"i":i,"dir":side,"time":0.0,"arm":along,"nose":false,"last":at.y}
		elif along<-length_m*0.5 and v.x>0.5:
			_ram={"i":i,"dir":side,"time":0.0,"arm":0.0,"nose":true,"last":at.y}
			closing=v.x
		else:continue
		if first_speed<0:first_speed=v.length()
		hits+=1
		events.append([t,pos+Vector3(length_m*0.5,0.7,0) if _ram.nose else Vector3(24.0+20.0*i,0.75,pos.z-side*HALF_DOOR),closing,"metal",real_t])
		_last_fx=t
		if hits==1 and _auto_slow:slow=1.25
		_end("Bolg‘a zarbasi")
		return

func _fe_panel_poses()->Dictionary:
	var out:={}
	for group in fe_panels:out[group]=fe_panels[group].relative(_fe_car())
	return out

## A landing on the wheels follows the time history of a finite-element run. At another speed the depth reached is
## the one between the runs (FeCase.fall_depth), the floor starts to give way at the speed of the landing, and the
## work done is the same share of the car's energy. The runs hold the wheels rigidly; the travel of the suspension and
## the tyres comes on top of the distance in which the cabin is stopped.
const LANDING_TRAVEL:=0.09
func _computed_landing(_dt:float)->void:
	var c:Dictionary=fe.cases[FeCase.fall(fe,first_speed)]
	var ratio:=first_speed/float(c.speed)
	var reach:=FeCase.fall_depth(fe,first_speed)
	var stretch:=reach/FeCase.maximum(c)
	var softer:=1.0+LANDING_TRAVEL/(reach*fe_scale.y)
	var time:=(t-_touch)*ratio/stretch/softer
	var x:=minf(reach,stretch*FeCase.at_time(c,"depth",time))
	var own:=0.5*first_speed*first_speed+gravity*x*fe_scale.y
	var ended:=time>=float(c.t[c.t.size()-1]) or x>=reach*0.999
	var done_work:=FeCase.at_time(c,"work",time)*ratio*ratio
	bottom_crush=maxf(bottom_crush,x*fe_scale.y)
	done_work=minf(done_work,own)
	var cabin:=FeCase.cabin(c,time)
	v.y=-maxf(0.0,cabin.x*ratio)
	last_g=maxf(0.0,cabin.y*fe_scale.y*ratio*ratio/(stretch*softer)/gravity+1.0)
	force=last_g*mass*gravity
	absorbed=mass*done_work
	peak_g=maxf(peak_g,last_g)
	if ended:
		unmodelled_j=maxf(0.0,mass*(own-done_work))
		return_energy=minf(absorbed*0.014,mass*0.85)
		absorbed-=return_energy
		_hop_speed=sqrt(2.0*return_energy/mass)
		v.y=_hop_speed
		_release=t

func _drive(dt: float, gas: float, turn: float, brake: bool) -> void:
	if pole>0:turn=0.0
	if not _ram.is_empty():
		gas=0.0
		turn=0.0
		brake=true
	if not grounded and ring<0.0 and fe_fall==null and fe.has("cases") and fe.cases.has("press"):_start_fall()
	if fe_fall:
		_falling(dt)
		if mode==10:_wave(dt)
		return
	bottom_crush=move_toward(bottom_crush,maxf(bottom_crush,_sag_goal),6.0*dt)
	crush.y=move_toward(crush.y,maxf(crush.y,_roof_goal),7.0*dt)
	var initial := pos
	var speed := v.length()
	var g := gravity
	var on_ice := mode in [14,15]
	if grounded:
		var slope := 0.0
		if mode == 14 and pos.x > 12.0 and pos.x < 222.0: slope = atan(SLOPE)
		if mode in [13,17] and pos.x >= 10.0 and pos.x <= 30.0: slope = atan(RAMP)
		if mode == 8 and pos.x > 8.0 and pos.x < 688.0: slope = -atan(STEP_H/STEP_X)
		var u := signf(v.x)*Vector2(v.x,v.y).length()
		var ax := gas * minf(6.2,100000.0/maxf(absf(u),3.0)/mass)
		if mode == 13 and pos.x<30.0: ax += 27.0
		if mode == 15 and pos.x>=12.0:
			if brake_x<0: brake_x=pos.x
			brake=true
		var limit := mu*g*cos(slope)
		var braking_force := minf(limit,absf(u)/dt)
		if mode != 13: ax = clampf(ax,-limit,limit)
		braking = brake
		steer = move_toward(steer,turn*clampf(6.0/(speed+5.0),0.025,0.46),dt*1.5)
		# Allocate one friction budget to braking and cornering. Retain
		# steering authority under braking without exceeding mu*N.
		var demand := u*u*tan(steer)/wheelbase - v.z*(0.5 if on_ice else 3.0)
		if brake:
			var reserve := minf(absf(demand),limit*0.64)
			ax = -signf(u)*minf(braking_force,sqrt(maxf(0.0,limit*limit-reserve*reserve)))
		var lateral := sqrt(maxf(0.0,limit*limit - minf(limit,absf(ax))**2))
		var ay := clampf(demand,-lateral,lateral)
		# Steering rotates velocity. It cannot add kinetic energy.
		var lateral_start := v.z
		v.z += ay*dt
		if absf(v.z)>absf(lateral_start):
			u=signf(u)*sqrt(maxf(0.0,u*u+lateral_start*lateral_start-v.z*v.z))
		if _ram.is_empty() and not _swung:angle.y = lerp_angle(angle.y,-atan2(v.z,maxf(absf(v.x),1.0)),dt*5.0)
		else:
			# knocked sideways: it spins freely and its tyres scrub
			angle.y+=omega.y*dt
			omega.y=move_toward(omega.y,0.0,mu*g*1.3*dt)
		_suspension(dt,ax,ay)
		var resistance := (0.0 if mode==17 else 0.6125*cda*u*absf(u)/mass) + signf(u)*minf(0.014*g,absf(u)/dt)
		if gas!=0 or turn!=0 or brake: guided=false
		if mode==1 and guided and contact_time<0: resistance=0.0
		if mode==1 and contact_time>=0.0:
			# ~55 percent static front load. Sliding drag can stop, never reverse the car.
			var jam:=hub_bind.x+hub_bind.y
			if _detachment.has("side"):jam-=hub_bind[_detachment.side]
			var prior:=u
			u=move_toward(u,0.0,0.275*jam*minf(0.76,mu)*g*dt)
			skid_work+=0.5*mass*(prior*prior-u*u)
			resistance=signf(u)*minf(absf(resistance),absf(u)/dt)
		u += (ax - resistance - g*sin(slope))*dt
		if brake and absf(u)<0.12: u=0.0
		v.x = u*cos(slope)
		v.y = u*sin(slope)
		wheel -= u*dt/rolling_radius
		angle.z = lerpf(angle.z,slope,dt*12.0)
		if mode==8:
			spring_v += (-180.0*spring - 9.0*spring_v)*dt
			spring += spring_v*dt
		else:
			spring_v += (-175.0*spring-14.0*spring_v)*dt
			spring = clampf(spring+spring_v*dt,-0.095,0.055)
	else:
		_suspension(dt,0,0)
		var density := 0.0 if mode==17 else 1.225
		var drag := 0.5*density*cda*speed/mass
		v *= maxf(0.0,1.0-drag*dt)
		v.y -= g*dt
		angle += omega*dt
	if mode==18:
		var r := Vector3(pos.x-44.0,0,pos.z)
		var power := clampf(1.0-r.length()/36.0,0,1)
		if power>0.25:
			grounded=false
			var wind := Vector3(-r.z,0,r.x).normalized()*58.0 - r*1.3
			v += (wind-v)*power*dt*2.0
			v.y += power*dt*(56.0-pos.y*1.8)
			omega = Vector3(1.2,2.0,0.75)*power
			if t>6.8: _end("Girdob sinovi tugadi")
	pos += v*dt
	var surface := ground(pos.x)
	if grounded:
		if mode in [13,17] and initial.x <= 30.0 and pos.x>30.0:
			grounded=false
			air_start=t
			pos.y=20.0*RAMP
			angle.z=atan(RAMP)
			omega.z=-0.17
		elif mode==5 and surface < -1.0:
			grounded=false
			omega.z=-0.72
		else:
			pos.y=surface
	if mode==18 and pos.y<=surface and v.y<0.0 and _max_y < 0.5:
		pos.y=surface
		v.y=0.0
		grounded=true
	if not grounded and pos.y<=surface and v.y<0.0:
		var down := -v.y
		pos.y=surface
		spring_v = -minf(2.0,down*0.32)
		if down>2.2:
			impact(down*1.15,0.5*mass*down*down*0.14,1,pos)
		v.y=down*0.15
		v.x*=0.85
		omega*=0.4
		if v.y < 2.0:
			grounded=true
			v.y=0
			omega=Vector3.ZERO
			angle=Vector3.ZERO
		if not _landing:
			_landing=true
			if mode in [13,17]: progress=maxf(0.0,pos.x-30.0)
			_end("Qo‘nish",1.5)
	if mode!=18 and absf(pos.z)>5.3:
		pos.z=signf(pos.z)*5.3
		if pos.z*v.z>0.0:
			var right := pos.z>0
			var prior := crush.z
			crush.z = side_right if right else side_left
			var loss := 0.5*mass*v.z*v.z*(1.0-0.2*0.2)
			var saved := absorbed
			impact(1.2*absf(v.z),loss,2,pos)
			unmodelled_j+=maxf(0.0,loss-(absorbed-saved))
			if right: side_right=crush.z
			else: side_left=crush.z
			crush.z=maxf(prior,crush.z)
			lean_rate.y+=clampf(v.z*0.09,-0.9,0.9)
			v.z*=-0.2
	_max_y=maxf(_max_y,pos.y)
	if mode in [0,1] and finish_time<0:
		while broken < 100 and pos.x+length_m*0.5-crush.x >= WALL_X+broken*SPACING-(0.5 if mode==1 else 0.055):
			if mode==1 or 0.5*mass*v.x*v.x <= PANEL_J:
				_front_stop()
				break
			var out_speed := sqrt(maxf(0.0,v.x*v.x-2.0*PANEL_J/mass))
			impact(v.x-out_speed,PANEL_J*0.14,0,Vector3(WALL_X+broken*SPACING,0.86,pos.z),"panel")
			v.x=out_speed
			broken+=1
			if broken==100: _end("100 ta panel o‘tildi",0.6)
	if mode==5 and pos.x>=FINISH: _end("Ko‘prikdan o‘tdingiz")
	if mode==6 and pos.x>14:
		v.x = minf(v.x,2.3)
		var bite := clampf((pos.x-14.0)/5.5,0.0,1.0)
		if not _pressed:
			impact(4.0,5500.0,2,pos)
			_pressed=true
		force=280000.0*bite
		deform(force*dt*0.8,2)
		if not fe.is_empty():
			# squeezed between the two rollers: each door takes half of it
			side_left=crush.z*0.5
			side_right=crush.z*0.5
		deform(force*dt*0.55,0)
		if bite>=1.0:
			v.x=0
			_end("Vallar to‘xtadi")
	if mode==8:
		var step_index := clampi(floori((pos.x-8.0)/STEP_X)+1,0,1000)
		if step_index>_last_step:
			_last_step=step_index
			spring_v=minf(1.3,spring_v+0.28)
			if step_index%32==1:
				impact(0.65,mass*gravity*STEP_H*0.3,1,pos)
		if step_index>=1000: _end("Zinalar tugadi")
	if mode==9 and fe.has("cases") and fe.cases.has("side_l"):_rams(dt)
	elif mode==9:
		for i in 6:
			if i<=_last_hammer: continue
			if initial.x < 24.0+20.0*i and pos.x>=24.0+20.0*i:
				_last_hammer=i
				var p := hammer(i,t)
				if absf(p.y-pos.z)<2.0 and p.x < roof+1.0:
					var hit_left := p.y<pos.z
					var old_depth := crush.z
					crush.z=side_left if hit_left else side_right
					impact(v.x*0.72,energy()*0.55,2,pos+Vector3.UP)
					if hit_left: side_left=crush.z
					else: side_right=crush.z
					crush.z=maxf(old_depth,crush.z)
					v.x*=0.28
					v.z=signf(cos(2.45*t+i*1.92))*9.0
					omega.x=2.2
					_end("Bolg‘a zarbasi")
	if mode==9 and pos.x>142: _end("Bolg‘alar ortda qoldi")
	if mode in [10,16]:
		mover+=mover_v*dt
		if mover>=pos.x-1.6:
			if not _pressed:
				_pressed=true
				if mode==10 and fe.has("cases") and fe.cases.has("tail"):
					# the water folds the tail and throws the car up: _wave
					hits+=1
					first_speed=maxf(first_speed,v.length())
					events.append([t,pos-Vector3(length_m*0.5,-0.7,0.0),absf(mover_v-v.x),"metal",real_t])
					_last_fx=t
					if hits==1 and _auto_slow:slow=1.25
				else:impact(absf(mover_v-v.x),0.35*mass*(mover_v-v.x)**2,1,pos)
				_end("To‘lqin yetib oldi" if mode==10 else "Shina zarbasi",3.0 if fe_ready() and mode==10 else 1.25)
				v.x*=0.5
				if mode==10:
					v.y=9.0
					grounded=false
					omega.z=-1.6
			if mode==16: deform(370000.0*dt,1)
		if pos.x>FINISH: _end("Marraga yetdingiz",0.55)
	if mode==12 and ring == -1 and pos.x>=LOOP_START:
		ring=0.0
		pos.x=LOOP_START
	if mode==14:
		if v.x<=0.08 and pos.x>12: _end("Ilashish chegarasi")
		if pos.x>=222: _end("Dovon zabt etildi")
	if mode==15 and brake_x>=0 and speed_mps()<0.15: _end("To‘xtadi",0.5)
	if mode==18 and pos.x>100: _end("Girdobdan chiqdingiz")
	if pos.x>1500 or pos.x< -24 or pos.y< -50: _end("Poligon chegarasi",0.0)
	if t>2.2 and speed_mps()<0.08 and grounded: _end("To‘xtadi",0.3)

# Integer time credit, in 1/100 of a motion tick. Presentation speed
# changes only how many whole ticks run, never the integration interval.
var _credit:=0
var _motion_tick:=0
var contact_ticks:=0
var contact_impulse:=0.0
var contact_steps:=PackedFloat64Array()
const TRACE_COLS:=11

func write_trace(file:FileAccess)->void:
	file.store_line("elapsed_s,end_load_N,velocity_m_s,stroke_m,barrier_m,body_J,barrier_J,capacity_ratio,delta_momentum_Ns,unresolved_J,rebound_reserve_J")
	for row in range(0,contact_steps.size(),TRACE_COLS):
		var line:=PackedStringArray()
		for col in TRACE_COLS:line.append("%.9f"%contact_steps[row+col])
		file.store_csv_line(line)


func step(gas := 0.0, turn := 0.0, brake := false, auto_slow := true) -> void:
	if done: return
	_auto_slow=auto_slow
	var fixed:=mode in [1,3]
	var ticks:=SUB
	if fixed:
		_credit+=SUB*(22 if slow>0 else 100)
		ticks=_credit/100
		_credit%=100
	var dt := (0.22 if slow>0 and not fixed else 1.0)/float(HZ*SUB)
	real_t+=1.0/HZ
	slow=maxf(0.0,slow-1.0/HZ)
	frame_peak=0.0
	frame_force=0.0
	for sub in ticks:
		var was_folding:=_folding
		var previous_x:=pos.x
		_motion_tick+=1
		# Switch the remaining substeps to slow motion on first drop contact.
		if mode in [4,9] and slow>0:dt=0.22/float(HZ*SUB)
		t+=dt
		force=0.0
		last_g=0.0
		if mode in [2,3,7,11]:
			_rig(dt)
		elif mode==4:
			_drop(dt)
		elif _folding:
			if mode==1:
				var incoming:=v.x
				if _unload_rate>0.0:
					_elastic_return(dt)
				else:
					_compress(dt)
					if not _folding and _rebound>0.00001:_begin_release()
				contact_ticks+=1
				contact_impulse+=mass*(incoming-v.x)
				# Store the complete load trace, independent of video sampling.
				contact_steps.append_array(PackedFloat64Array([t-contact_time,force,v.x,crush.x,pad_x,absorbed,pad_j,section_factor,contact_impulse,unmodelled_j,0.5*mass*_rebound**2 if not _folding else 0.0]))
			else:
				_compress(dt)
		elif ring>=0.0:
			_loop(dt)
		else:
			_drive(dt,0.0 if mode==1 and contact_time>=0 else gas,turn,brake)
		if fixed:
			var stride:=2 if mode==1 else SUB
			if _motion_tick%stride==0 and hits>0:_update_cage(stride)
			_damage_parts()
			if mode==1:_front_hubs(pos.x-previous_x,was_folding)
		_powertrain(dt,gas)
		if fe.is_empty() and pole==0 and not (mode==1 and cage!=null) and mode not in [3,4,7] and _detachment.is_empty() and (crush.x>1.22 or crush.z>0.56 or crush.y>roof*0.65):
			_detachment={"time":t,"v":v,"p":pos,"a":angle,"d":crush,"ground":ground(pos.x)}
		frame_peak=maxf(frame_peak,last_g)
		frame_force=maxf(frame_force,absf(force))
		max_force=maxf(max_force,frame_force)
		peak_speed=maxf(peak_speed,speed_mps())
		if finish_time>=0 and t>=finish_time and (_wheel_release==null or t>float(_detachment.time)+3.2):
			done=true
			break
	if not fixed:
		_update_cage()
		_damage_parts()
	_fe_panel()
	if real_t>=END:
		done=true
		if status=="": status="Vaqt tugadi"
	match mode:
		0,7,8:
			unit="ta"
			result=_last_step if mode==8 else broken
		1:
			unit="km/h"
			result=maxf(contact_speed,0.0)*3.6
		2,4,6,9:
			unit="km/h"
			result=peak_speed*3.6
		3:
			unit="kN"
			result=max_force/1000.0
		11,14,18: result=_max_y
		12:
			unit="°"
			result=maxf(result,rad_to_deg(ring) if ring>=0.0 else (360.0 if status=="Halqa to‘liq o‘tildi" else 0.0))
		13,17: result=progress
		15: result=maxf(0.0,pos.x-brake_x) if brake_x>=0 else 0.0
		_: result=clampf(pos.x,0.0,FINISH)

# The beam network follows the same load case the reduced-order model
# resolves: barrier face or post profile, platen, floor and side loads.
func _update_cage(ticks:=SUB) -> void:
	if cage==null: return
	var front:=crush.x
	var lanes:=PackedFloat32Array()
	if solver:
		lanes=profile()
		if pole==3:lanes.reverse()
		front=0.0
	var left:=side_left
	var right:=side_right
	if left<=0.0 and right<=0.0 and crush.z>0.0:
		if mode==6:
			left=crush.z*0.5
			right=crush.z*0.5
		else:
			right=crush.z
	var elapsed:=float(ticks)/(HZ*SUB)
	cage.advance(front,lanes,crush.y,left,right,mode==9,0.0,elapsed)
	if front_body:
		var decel:=0.0
		if _soft_v>=0.0:decel=maxf(0.0,(_soft_v-v.x)/elapsed)
		_soft_v=v.x
		var grid:Array=Cage.lattice(vehicle,length_m,roof)
		var t0:=Time.get_ticks_usec()
		# Cage publishes mirrored world-side data. Feed the dense mesh the original lane order.
		if pole==3:lanes.reverse()
		front_body.advance(front,lanes,cage.data,grid[0],grid[1],decel,elapsed)
		soft_ms+=(Time.get_ticks_usec()-t0)/1000.0
	if mode in [1,3] and fe.is_empty(): section_factor=cage.resistance()*(Cage.FRONT_CALIBRATION if mode==1 and vehicle==0 else 1.0)
	if mode==1 and vehicle==0 and front_body and front_body.started:
		var nose:=length_m*0.5
		var latch_stroke:float=nose-front_body.face_now(0.0)
		var shoulders:=Vector2(nose-front_body.face_now(-0.43),nose-front_body.face_now(0.43))
		var buckle:=maxf(latch_stroke,0.78*maxf(shoulders.x,shoulders.y))
		if buckle>0.45 and not _bonnet_latch_failed:
			_bonnet_latch_failed=true
			_part("bonnet_latch",Vector3(nose-latch_stroke,0.75,0.0),buckle)
		if _bonnet_latch_failed:
			# Load migrates along the sheet; the hinge line does not detach.
			# Opening approaches the force-driven target and retains some set.
			var target:=smoothstep(0.43,0.92,buckle)*0.53
			_bonnet_lift.x=lerpf(_bonnet_lift.x,maxf(target,_bonnet_lift.x*0.91),1.0-exp(-elapsed*21.0))
			var asym:=clampf(1.8*(shoulders.y-shoulders.x),-0.63,0.63)
			_bonnet_lift.y=lerpf(_bonnet_lift.y,asym,1.0-exp(-elapsed*30.0))
	if mode==1 and vehicle==0 and front_body and _wheel_release==null:
		var bounds:=Soft.box(length_m,Cage.WIDTH[vehicle])
		var z_now:=Vector2.ZERO
		for side in 2:
			var outward:=float(side*2-1)
			var center:=Vector3(wheelbase*0.5,rolling_radius,outward*0.735)
			z_now[side]=Soft.at(front_body.data,center,bounds[0],bounds[1]).z
		if _mount_sampled:
			_mount_v=_mount_v.lerp((z_now-_mount_z)/elapsed,1.0-exp(-48.0*elapsed))
		_mount_z=z_now
		_mount_sampled=true
	# Require rupture in the suspension bay to release a front wheel.
	if mode==1 and cage.broken>=2 and _detachment.is_empty():
		for side in 2:
			var depth:float=solver.depth[1+6*side] if solver else crush.x
			var column:=(1-side if pole==3 else side)*(Cage.NZ-1)
			if depth>0.5*(length_m-wheelbase) and cage.mount_failed(column):
				_detachment={"time":t,"v":v,"p":pos,"a":angle,"d":crush,"ground":ground(pos.x),"side":side,"depth":depth,"spin":front_angle[side],"field":cage.data.duplicate(),"mesh":front_body.data.duplicate() if front_body else PackedFloat32Array()}
				if vehicle==0: _start_wheel_release(side,depth)
				break
	if mode==1 and cage.broken>=3 and crush.x>0.0:
		for side in 2:
			if not door_events[side].is_empty():continue
			var column:=(1-side if pole==3 else side)*(Cage.NZ-1)
			if cage.pillar_failed(column):
				door_events[side]={"time":t,"p":pos,"a":angle,"speed":v.x,"ground":ground(pos.x)}

func _start_wheel_release(side: int, depth: float) -> void:
	var outward:=float(side*2-1)
	var point:=Vector3(wheelbase*0.5,rolling_radius,outward*0.735)
	var grid:=Cage.lattice(vehicle,length_m,roof)
	var k:=Cage.field(cage.data,point,grid[0],grid[1])
	var shift:=k.x
	var lean_angle:=outward*hub_bind[side]*0.26
	var toe:=outward*hub_bind[side]*0.34
	if front_body:
		var box:=Soft.box(length_m,Cage.WIDTH[vehicle])
		var at:=Soft.at(front_body.data,point,box[0],box[1])
		var upper:=Soft.at(front_body.data,point+Vector3.UP*0.36,box[0],box[1])
		shift=minf(shift,0.5*(at.x+upper.x))
		k.z=0.5*(k.z+at.z)
		lean_angle+=clampf((upper.z-at.z)*2.0,-0.23,0.23)
	point.x=minf(point.x+shift,minf(point.x-depth*0.63,length_m*0.5-depth-rolling_radius))
	point.z+=0.7*k.z+outward*hub_bind[side]*0.19
	var body_basis:=Basis.from_euler(angle)
	var arm:=body_basis*point
	var initial_basis:=body_basis*Basis.from_euler(Vector3(lean_angle,toe,0.0))
	# Match chassis translation, angular motion and last constrained spin.
	# Release changes the constraints, not linear momentum.
	var forward:=body_basis*Vector3.RIGHT
	var spin_rate:=-v.dot(forward)/rolling_radius*(1.0-hub_bind[side])
	var axis:=initial_basis*Vector3.BACK
	var local_speed:=clampf(_mount_v[side],-0.23*contact_speed,0.23*contact_speed)
	var mount_speed:=body_basis*Vector3(0.0,0.0,local_speed)
	# As the bent inner carrier lets go, the relative outward movement
	# already present in the cage persists at the detached body's centre.
	var unload_roll:=-local_speed*0.45/rolling_radius
	var wall_center:=0.0 if pole==0 else (-0.86 if pole==4 else pole_z())
	var wall_half:=6.2 if pole==0 else (0.75 if pole==4 else 0.13)
	_wheel_release=WheelRelease.new()
	_wheel_release.build(pos+arm,initial_basis,v+omega.cross(arm)+mount_speed,omega+axis*spin_rate+forward*unload_roll,front_angle[side],rolling_radius,0.0975,ground(pos.x),WALL_X-0.5+pad_x,wall_center,wall_half)

func sample() -> Dictionary:
	return {"bonnet_lift":_bonnet_lift,"wheel_release":_wheel_release,"recovery":recovery,"front_angle":front_angle if mode==1 else Vector2(wheel,wheel),"hub_bind":hub_bind,
		"engine_rpm":engine_rpm,"engine_load":engine_load,"gear":gear+1,"skid_work":skid_work,
		"pressure_loss":pressure_loss,"panes":panes,"glass_time":glass_time,"glass_origins":glass_origins.duplicate(),"mode":mode,"car":vehicle,"padded":padded,"impact_v":contact_speed,"load_s":float(contact_ticks)/(HZ*SUB) if mode==1 else 0.0,"eq_N":solver.residual if solver else 0.0,"post":pole,"depths":profile(),"inverted":inverted,"floor_d":bottom_crush,"drop_speed":first_speed,"return_j":return_energy,"pad_x":pad_x,"pad_j":pad_j,"lean":lean,"braking":braking,"sides":Vector2(side_left,side_right if side_left>0 or side_right>0 else crush.z),"press":mode==3,"rail_depth":capture_depth.duplicate(),"door_events":door_events.duplicate(),"detach":_detachment.duplicate(),"unmodelled":unmodelled_j,"t":t,"real_t":real_t,"p":pos,"v":v,"a":angle,"w":wheel,"steer":steer,"d":crush,
		"spring":spring,"damper_N":damper_force,"spring_J":spring_j,"damper_J":damper_j,"broken":broken,"machine":machine,"mover":mover,"mover_v":mover_v,
		"rpm":absf(_last_spin if mode==2 else v.x)*60.0/(TAU*rolling_radius),"belt":belt_speed,"speed":speed_mps()*3.6,"result":result,"unit":unit,"slow":slow,"g":frame_peak,"force":frame_force,
		"peak":peak_g,"max_force":max_force,"work":absorbed,"energy":energy(),"ground":floor_y(),"flying":fe_fall!=null and fe_fall.bowl.z<=0.0,"tail":tail_crush,"hits":hits,
		"fe_panels":_fe_panel_poses(),"fe_loose":fe_loose.duplicate(),
		"cage":cage.data.duplicate() if cage else PackedFloat32Array(),"cage_broken":cage.broken if cage else 0,"cage_max":cage.max_disp if cage else 0.0,
		"soft":front_body.data.duplicate() if front_body else PackedFloat32Array(),"soft_active":front_body.active if front_body else false,"soft_steps":front_body.steps_run if front_body else 0,"parts":part_events.duplicate(true),"contact_t":contact_time}

# Persistent local damage for replay, material parameters and sound cues.
# Tyres: front left/right, rear left/right. Glass: windscreen, left, right.
# These are gameplay damage proxies, not pressure or glass stress readings.
var pressure_loss:=Vector4.ZERO
var panes:=Vector3.ZERO
var glass_time:=Vector2(-1,-1)
var glass_origins:=[Vector3.ZERO,Vector3.ZERO]

## Front parts of the struck car, in body space (m) for a Gentra-sized
## sedan. Each one fails when the deformed structure physically reaches it,
## never on a timer or at random:
##  bumper cover  cracks once the barrier has pushed it 35 mm onto the beam
##                behind it; pieces come away only after a 100 mm stroke
##                tears its clips.
##  headlamps     rigid, brittle units bolted ahead of the crush stack: they
##                shatter when the face reaches the place they are mounted.
##  condenser /   rupture when everything ahead of them (bumper beam and
##  radiator      crash boxes) has stacked solid against them: the face is
##                within 45 mm of their deformed position.
##  front tyres   unseat when the face has passed the tyre's leading edge by
##                more than its sidewall height (107 mm, 195/55 R15): the rim
##                then takes the load directly.
##  airbags       fire when the crash pulse has taken 4.0 m/s off the car
##                (before any rebound) within 50 ms of first contact, so a
##                rigid-wall hit below about 15 km/h stays a no-fire; the
##                bags fire 10 ms after that decision and fill in 30 ms.
##  windscreen    laminated: cracks where the passenger bag strikes it with
##                its second stage (impacts above 32 km/h, 20 ms after
##                firing) and as the cowl is pushed back
##                (from 20 mm); it stays in the frame.
const PARTS:={"lamp_L":Vector3(2.20,0.70,-0.58),"lamp_R":Vector3(2.20,0.70,0.58),
	"condenser":Vector3(2.04,0.45,0.0),"radiator":Vector3(1.99,0.47,0.0)}
const COVER_CRACK:=0.035
const COVER_TEAR:=0.10
const STACK_AHEAD:=0.045
const SIDEWALL:=0.107
const AIRBAG_DV:=4.0
const AIRBAG_WINDOW:=0.050
var part_events:={}

func _part(name:String,at:Vector3,extra:=0.0)->void:
	if part_events.has(name):return
	part_events[name]={"time":t,"at":pos+Basis.from_euler(angle)*at,"local":at,"extra":extra}

func _front_parts()->void:
	if mode!=1 or contact_time<0.0:return
	var dv:=contact_speed-maxf(v.x,0.0)
	if dv>=AIRBAG_DV and t-contact_time<=AIRBAG_WINDOW and not part_events.has("airbag"):
		part_events["airbag"]={"time":t+0.010,"at":pos,"local":Vector3.ZERO,"extra":dv}
	if front_body==null or not front_body.started:return
	var fb=front_body
	var nose:=length_m*0.5
	for z in [-0.6,-0.3,0.0,0.3,0.6]:
		var stroke:float=nose-fb.face_now(z)
		if stroke>=COVER_CRACK:_part("cover",Vector3(nose-stroke,0.45,z),stroke)
		if stroke>=COVER_TEAR:_part("cover_off",Vector3(nose-stroke,0.40,z),stroke)
	for key in PARTS:
		var at:Vector3=PARTS[key]
		# Setback is relative to the bumper, not to a fixed sedan origin.
		at.x+=nose-2.2575
		at.z*=Cage.WIDTH[vehicle]/1.725
		at.y*=minf(1.39,roof/1.445)
		if key.begins_with("lamp"):
			if fb.face_now(at.z)<=at.x:_part(key,at,contact_speed)
			continue
		# Cooling pack: about 0.66 m wide. Any part of it reached counts.
		for z in [-0.30,0.0,0.30]:
			var p:=Vector3(at.x,at.y,z)
			var now:float=fb.point_x(p)
			if fb.face_now(z)<=now+STACK_AHEAD:
				_part(key,Vector3(now,at.y,z),contact_speed)
				break
	var clearance:=0.5*(length_m-wheelbase)-rolling_radius
	for side in 2:
		var depth:float=solver.depth[1+6*side] if solver else crush.x
		var z:=(-1.0 if side==0 else 1.0)*0.72
		if depth-clearance>=SIDEWALL:
			_part("tyre_L" if side==0 else "tyre_R",Vector3(nose-clearance-rolling_radius,rolling_radius,z),depth-clearance)
			pressure_loss[side]=1.0

## Finite-element load cases of this car (lab/fe_case.gd): which joints have failed, the glass, and the rigid
## bodies those failures set free. Empty for cars without them.
const FeCase:=preload("res://lab/fe_case.gd")
const LoosePanel:=preload("res://lab/loose_panel.gd")
var fe:={}
var fe_scale:=Vector3.ONE
# resistance of the nose per kilogram of car, F/m = yield + rate x, and the crush it can take
var nose_yield:=155000.0/1350.0
var nose_rate:=390000.0/1350.0
var nose_stroke:=0.0
var _fe_origin:=Vector3.ZERO            # model point that sits at the car's origin
var fe_panels:={}                       # panel group -> LoosePanel, for covers whose clips have failed
var _fe_total:=0.0                      # sum of the case depths when they were last being crushed
var fe_loose:={}                        # wheel -> {time, release, depth}
var _fe_clock:=-1.0

func _fe_setup()->void:
	fe=FeCase.of(CARS[vehicle][1])
	nose_stroke=length_m*0.44
	if fe.is_empty():return
	_fe_origin=Vector3(fe.origin[0],fe.origin[1],fe.origin[2])
	fe_scale=Vector3(length_m/float(fe.size[0]),roof/float(fe.size[1]),length_m/float(fe.size[0]))
	if fe.cases.has("front"):
		nose_yield=maxf(20.0,float(fe.cases.front.load[0]))
		nose_rate=maxf(50.0,float(fe.cases.front.load[1]))/fe_scale.x
		nose_stroke=FeCase.maximum(fe.cases.front)*fe_scale.x

## The car as it is drawn (vehicle.gd): upside down when it landed on its roof.
func _fe_car()->Transform3D:
	var e:=angle
	var p:=pos
	if inverted:
		e.x=PI
		p.y+=roof-crush.y
	var b:=Basis.from_euler(e)
	return Transform3D(b,p+b.y*spring)

## Cases a test of this kind can call for; they are loaded before it starts.
func fe_names()->Array:
	if fe.is_empty():return []
	match mode:
		1:return [FeCase.nose(fe,pole)]
		3:return ["press"]
		4:return ["press"] if inverted else [FeCase.fall(fe,sqrt(2.0*gravity*maxf(0.0,pos.y)))]
		5,10,11,12,13,17,18:return ["front","tail","press","drop","slam","flank_l","flank_r"]
		6,9:return ["front","side_l","side_r"]
	return ["front"]

func fe_depths()->Dictionary:
	return FeCase.depths(fe,crush,bottom_crush,Vector2(side_left,side_right if side_left>0 or side_right>0 else crush.z),first_speed,fe_scale,tail_crush,pole,mode in FALLS)

func _fe_parts()->void:
	if fe.is_empty():return
	var now:=fe_depths()
	for name in now:
		var c:Dictionary=fe.cases[name]
		var depth:float=now[name]
		for joint in c.fail:
			var f:Dictionary=c.fail[joint]
			var at:=Vector3(f.a[0],f.a[1],f.a[2])
			if float(f.depth)>=0.0 and depth>=float(f.depth):
				_part("fe "+joint,(at-_fe_origin)*fe_scale,depth)
		panes.x=maxf(panes.x,smoothstep(0.01,0.35,FeCase.at_depth(c,c.crack.screen,depth)))
		for i in 2:
			var pane:String=["glass_l","glass_r"][i]
			# Toughened glass goes as a whole once the first piece has failed.
			if FeCase.at_depth(c,c.shattered[pane],depth)>0.012:panes[i+1]=1.0
		for i in 4:
			# a tyre folded this far has lost its air
			pressure_loss[i]=maxf(pressure_loss[i],smoothstep(0.09,0.20,FeCase.at_depth(c,c.wheel[["FL","FR","RL","RR"][i]],depth)))
	# all links of a wheel gone: it leaves the car
	if fe_loose.is_empty() or fe_loose.size()<4:
		for name in now:
			for w in ["FL","FR","RL","RR"]:
				if fe_loose.has(w):continue
				var held:=0
				for joint in fe.cases[name].fail:
					if joint.begins_with(w+" ") and not joint.ends_with("strut") and not part_events.has("fe "+joint):held+=1
				if held==0 and mode!=3:_fe_wheel_off(w,name,now[name])

func _fe_wheel_off(w:String,name:String,depth:float)->void:
	var h:Array=FeCase.nearest_hub(fe.cases[name],w,depth)
	var car_xf:=_fe_car()
	var local:=(Vector3(h[9],h[10],h[11])-_fe_origin)*fe_scale
	var turn:=Basis(Vector3(h[0],h[3],h[6]),Vector3(h[1],h[4],h[7]),Vector3(h[2],h[5],h[8])).orthonormalized()
	var basis:=car_xf.basis*turn
	var side:=-1.0 if w.ends_with("L") else 1.0
	var arm:=car_xf.basis*local
	var path:=WheelRelease.new()
	path.build(pos+arm,basis,v+omega.cross(arm)+car_xf.basis*Vector3(0,0,side*0.8),omega-basis.z*(v.x/maxf(0.2,rolling_radius))*0.5,0.0,0.352*fe_scale.y,0.17,floor_y(),WALL_X-0.5+pad_x if mode==1 else 1.0e6,0.0,6.2)
	fe_loose[w]={"time":t,"release":path,"case":name,"depth":depth,"car":_fe_car()}

## The bumper covers: once enough clips are gone a cover hangs on the rest of them, or drops.
const FE_PANELS:={1:"bumper clip",7:"rear clip"}

func _fe_panel()->void:
	if fe.is_empty():return
	var span:=t-_fe_clock if _fe_clock>=0.0 else 0.0
	_fe_clock=t
	var now:=fe_depths()
	if now.is_empty() or mode==3:return
	var total:=0.0
	for name in now:total+=now[name]
	if _folding or total>_fe_total+0.004:
		# still being crushed: the finite-element shape carries them
		_fe_total=total
		fe_panels.clear()
		return
	var car_xf:=_fe_car()
	for group in FE_PANELS:
		if fe_panels.has(group):
			fe_panels[group].step(span,car_xf,v,omega,floor_y(),WALL_X-0.5+pad_x if mode==1 and pole==0 else 1.0e6)
			continue
		var held:=[]
		var gone:=0
		var shape:=""
		var most:=0
		for name in now:
			var broken:=0
			for joint in fe.cases[name].fail:
				if joint.begins_with(FE_PANELS[group]) and part_events.has("fe "+joint):broken+=1
			if broken>most:
				most=broken
				shape=name
		if shape=="":continue
		var clips:Dictionary=fe.cases[shape].fail
		for joint in clips:
			if not joint.begins_with(FE_PANELS[group]):continue
			if part_events.has("fe "+joint):gone+=1
			else:held.append(joint)
		if gone*5<(gone+held.size())*2:continue
		var nodes:Array=fe.panels[str(group)]
		var at:float=now[shape]
		var seats:=PackedVector3Array()
		var rest:=PackedVector3Array()
		for node in nodes:
			var p:=Vector3(node.x[0],node.x[1],node.x[2])
			rest.append((p-_fe_origin)*fe_scale)
			var seat:=car_xf*((p+FeCase.moved(fe,fe.cases[shape],int(node.n),at)-_fe_origin)*fe_scale)
			seat.y=maxf(seat.y,floor_y()+0.004)     # pressed flat on the road, as it is drawn
			seats.append(car_xf.affine_inverse()*seat)
		var pins:=[]
		for joint in held:
			var a:Array=clips[joint].a
			var q:=(Vector3(a[0],a[1],a[2])-_fe_origin)*fe_scale
			var best:=0
			for k in rest.size():
				if rest[k].distance_to(q)<rest[best].distance_to(q):best=k
			pins.append(seats[best])
		var panel:=LoosePanel.new()
		panel.facing=1.0 if group==1 else -1.0
		panel.build(seats,pins,car_xf,v,omega)
		fe_panels[group]=panel

func _damage_parts()->void:
	_front_parts()
	_fe_parts()
	if hits==0 and mode!=3:return
	var roof_load:=crush.y/roof
	var intrusion:=Vector2(crush.x,crush.x)
	if solver:
		intrusion=Vector2(solver.depth[1],solver.depth[7])
	var front:=maxf(intrusion.x,intrusion.y)
	var guess:=1.0 if fe.is_empty() else 0.0     # with computed cases the glass follows them alone
	panes.x=maxf(panes.x,guess*maxf(smoothstep(0.36,1.03,maxf(front,crush.x*0.76)),smoothstep(0.045,0.32,roof_load)))
	# Laminated windscreen: it cracks (and stays in the frame) when the
	# passenger bag unfolds against it, about 20 ms after firing, and when
	# the cowl under its lower edge is pushed back by the engine bay.
	# Dual-stage inflators fire their second, harder stage only in a severe
	# crash (here above 32 km/h); only that bag strikes hard enough.
	if part_events.has("airbag") and contact_speed>=9.0 and fe.is_empty() and t>=float(part_events.airbag.time)+0.02:
		panes.x=maxf(panes.x,0.42)
	if cage and mode==1:
		var cowl:Vector4=Cage.field(cage.data,Vector3(0.75,1.0,0.0),Cage.lattice(vehicle,length_m,roof)[0],Cage.lattice(vehicle,length_m,roof)[1])
		panes.x=maxf(panes.x,guess*smoothstep(0.02,0.12,Vector3(cowl.x,cowl.y,cowl.z).length()))
	for i in 2:
		var side:=side_left if i==0 else side_right
		if side_left==0 and side_right==0:side=crush.z
		var frame:=maxf(smoothstep(0.75,1.37,intrusion[i]),smoothstep(0.065,0.40,side))
		panes[i+1]=maxf(panes[i+1],guess*maxf(frame,smoothstep(0.075,0.33,roof_load)))
		if panes[i+1]>=0.64 and glass_time[i]<0:
			glass_time[i]=t
			glass_origins[i]=pos+Basis.from_euler(angle)*Vector3(-0.18,minf(roof*0.75,roof-crush.y-0.05)+spring,-0.78 if i==0 else 0.78)
		var flatten:=maxf(smoothstep(0.56,0.70,1.0-machine/roof) if mode==3 else 0.0,smoothstep(0.14,0.47,bottom_crush))
		flatten=maxf(flatten,smoothstep(0.25,0.64,side))
		var clearance:=0.5*(length_m-wheelbase)-0.30
		pressure_loss[i]=maxf(pressure_loss[i],maxf(flatten,smoothstep(clearance+0.05,clearance+0.36,intrusion[i])))
		pressure_loss[i+2]=maxf(pressure_loss[i+2],flatten)
