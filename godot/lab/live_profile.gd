extends RefCounted
## Approximate construction classes for the *game's* vehicle nets, not measured
## manufacturer crash data. The original measured geometry, masses, panel laws,
## break strains and wheel sizes remain unchanged. Class factors only adjust the
## axial and bending strength/stiffness of existing frame members.
# Matches native Model::load, tools/crash_live/body.py.
enum Member {RAIL,CRASHBOX,FRAME,PILLAR,LIGHT,WELD,HINGE,LATCH,CLIP,SEAM,BOND}
enum Family {UNITIZED,LADDER,EV_FLOOR,TRUCK,CAB_VAN,CLASSIC,ROADSTER}

static func family(id:int)->int:
	if id in [4,5,39]:return Family.LADDER
	if id in [18,19,21]:return Family.EV_FLOOR
	if id in [26,28]:return Family.TRUCK
	if id in [22,23,24,25,27,40]:return Family.CAB_VAN
	if id in [10,16,29,32,33,37]:return Family.CLASSIC
	if id==13:return Family.ROADSTER
	return Family.UNITIZED

static func label(id:int)->String:
	return ["Yaxlit kuzov","Ramali kuzov","Batareya platformasi","Yuk mashinasi ramasi","Furgon kuzovi","Klassik kuzov","Ochiq kuzov"][family(id)]

## Distinct load paths; do not make all members stronger just because a car
## is heavier. A ladder chassis has stronger longitudinal rails beneath an
## independently weaker upper body; an EV's reinforced platform is low and
## between the axles. A roadster has sill reinforcement rather than a roof.
static func factor(kind:int,member:int,position:Vector3,length:float,roof:float)->float:
	if member>=Member.WELD:return 1.0 # clips, hinges, glass and welds keep existing law
	var low:=position.y<0.32*roof
	var central:=absf(position.x)<0.29*length
	match kind:
		Family.LADDER:
			if member==Member.FRAME and low:return 1.18
			if member==Member.RAIL:return 1.12
			if member==Member.PILLAR and not low:return 0.96
			if member==Member.CRASHBOX:return 0.96
		Family.EV_FLOOR:
			if member==Member.FRAME and low and central:return 1.25
			if member==Member.PILLAR and low and central:return 1.12
			if member==Member.CRASHBOX:return 0.94
		Family.TRUCK:
			if member==Member.FRAME or member==Member.RAIL:return 1.16 if low else 1.02
			if member==Member.PILLAR:return 0.90
		Family.CAB_VAN:
			if member==Member.FRAME and low and central:return 1.10
			if member==Member.PILLAR:return 0.95
		Family.CLASSIC:
			if member==Member.PILLAR:return 0.88
			if member==Member.FRAME:return 0.93
			if member==Member.RAIL:return 0.93
		Family.ROADSTER:
			if member==Member.FRAME and low and central:return 1.18
	return 1.0

static func node_at(f:PackedFloat32Array,id:int)->Vector3:
	var at:=64+4*id
	return Vector3(f[at],f[at+1],f[at+2])

## Packed MODEL protocol: leave its topology & masses intact, tune only the two
## existing arrays shared by the native edge/rod laws. This changes actual
## crushing in the solver, not just a displayed damage percentage or animation.
static func apply(id:int,f:PackedFloat32Array,i:PackedInt32Array)->PackedFloat32Array:
	if f.size()<64 or i.size()<16:return f
	var kind:=family(id)
	if kind==Family.UNITIZED:return f
	var nn:=i[1]
	var nt:=i[3]
	var nb:=i[4]
	var nr:=i[5]
	var fst:=64+4*nn
	var ist:=16+4*nt
	if mini(mini(nn,nt),mini(nb,nr))<0 or fst+nb+nr>f.size() or ist+3*nb+4*nr>i.size():return f
	for b in nb:
		var k:=ist+3*b
		var a:=i[k]
		var c:=i[k+1]
		if mini(a,c)<0 or maxi(a,c)>=nn:continue
		var mid:=(node_at(f,a)+node_at(f,c))*0.5
		f[fst+b]*=factor(kind,i[k+2],mid,f[1],f[2])
	ist+=3*nb
	fst+=nb
	for r in nr:
		var k:=ist+4*r
		var a:=i[k]
		var b:=i[k+1]
		var c:=i[k+2]
		if mini(mini(a,b),c)<0 or maxi(maxi(a,b),c)>=nn:continue
		var mid:=(node_at(f,a)+node_at(f,b)+node_at(f,c))/3.0
		f[fst+r]*=factor(kind,i[k+3],mid,f[1],f[2])
	return f
