extends RefCounted
## Finite-element load cases of a car (tools/crash_fe): what the crash range knows about them.
## front, offset, post, post_l, post_r, tail, press, drop, slam, side_l, side_r (a ram at the door), flank_l and
## flank_r (flat on its side) each hold the car's deformation at several crush depths, the depth at which every breakable joint failed, and the state of the glass.
## The file is a JSON header and one compressed block per case, read when a test first needs that case.
static var _cache:={}

static func of(car:String)->Dictionary:
	if _cache.has(car):return _cache[car]
	var out:={}
	var path:="res://lab/cars/"+car+"_fe.dat"
	if FileAccess.file_exists(path):
		var file:=FileAccess.open(path,FileAccess.READ)
		var n:=file.get_32()
		out=JSON.parse_string(file.get_buffer(n).get_string_from_utf8())
		out.path=path
		out.base=4+n
	_cache[car]=out
	return out

static func maximum(c:Dictionary)->float:
	return float(c.keys[c.keys.size()-1])

static func at_depth(c:Dictionary,list:Array,depth:float)->float:
	var u:=clampf(depth/maximum(c),0.0,1.0)*list.size()
	var i:=int(u)
	var a:float=0.0 if i==0 else float(list[i-1])
	return a if i>=list.size() else lerpf(a,float(list[i]),u-i)

## Work (J per kg of car) the run had taken at a depth, and the depth that work leads to.
static func energy(c:Dictionary,depth:float)->float:
	return at_depth(c,c.take,depth)

static func depth_for(c:Dictionary,work:float)->float:
	var list:Array=c.take
	var step:float=maximum(c)/list.size()
	var a:=0.0
	for i in list.size():
		var b:=float(list[i])
		if b>=work:return step*(i+(work-a)/maxf(1e-6,b-a))
		a=b
	return maximum(c)

## Force per kilogram of car at a depth.
static func resistance(c:Dictionary,depth:float)->float:
	var step:float=maximum(c)/c.take.size()
	return (energy(c,depth+0.5*step)-energy(c,maxf(0.0,depth-0.5*step)))/(minf(maximum(c),depth+0.5*step)-maxf(0.0,depth-0.5*step))

static func image(fe:Dictionary,c:Dictionary,which:int)->Image:
	if not c.has("images"):
		var h:=int(fe.rows)*(int(c.k)+1)
		var bytes:=int(fe.width)*h*8
		var file:=FileAccess.open(fe.path,FileAccess.READ)
		file.seek(int(fe.base)+int(c.offset))
		var raw:=file.get_buffer(int(c.bytes)).decompress(bytes*2,FileAccess.COMPRESSION_GZIP)
		c.images=[]
		for i in 2:c.images.append(Image.create_from_data(int(fe.width),h,false,Image.FORMAT_RGBAH,raw.slice(i*bytes,(i+1)*bytes)))
	return c.images[which]

static func texture(fe:Dictionary,c:Dictionary,which:int)->ImageTexture:
	var key:="texture%d"%which
	if not c.has(key):
		c[key]=ImageTexture.create_from_image(image(fe,c,which))
		if which==1:c.images[1]=null     # only the displacements are read again
	return c[key]

## The computed surface as a mesh for shadows: positions in the model, tied to its own nodes, one surface per cover.
static func shade(fe:Dictionary)->ArrayMesh:
	if not fe.has("shade_mesh"):
		var mesh:=ArrayMesh.new()
		var file:=FileAccess.open(fe.path,FileAccess.READ)
		for part in fe.shade:
			var n:=int(part.nodes)
			file.seek(int(fe.base)+int(part.offset))
			var raw:=file.get_buffer(int(part.bytes)).decompress(n*28+int(part.corners)*4,FileAccess.COMPRESSION_GZIP)
			var arrays:=[]
			arrays.resize(Mesh.ARRAY_MAX)
			var points:=PackedByteArray()
			points.resize(8)
			points.encode_u32(0,TYPE_PACKED_VECTOR3_ARRAY)
			points.encode_u32(4,n)
			points.append_array(raw.slice(0,n*12))
			arrays[Mesh.ARRAY_VERTEX]=bytes_to_var(points)
			arrays[Mesh.ARRAY_CUSTOM0]=raw.slice(n*12,n*28).to_float32_array()
			arrays[Mesh.ARRAY_INDEX]=raw.slice(n*28).to_int32_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		fe.shade_mesh=mesh
	return fe.shade_mesh

## Load the cases a test can need before it starts.
static func warm(fe:Dictionary,names:Array)->void:
	for name in names:
		if fe.cases.has(name):
			texture(fe,fe.cases[name],0)
			texture(fe,fe.cases[name],1)

## Displacement of a control node at a depth, in model units.
static func moved(fe:Dictionary,c:Dictionary,node:int,depth:float)->Vector3:
	var img:=image(fe,c,0)
	var u:=clampf(depth/maximum(c),0.0,1.0)*float(c.k)
	var i:=int(u)
	var w:=int(fe.width)
	var a:=img.get_pixel(node%w,node/w+i*int(fe.rows))
	if i>=int(c.k):return Vector3(a.r,a.g,a.b)
	var b:=img.get_pixel(node%w,node/w+(i+1)*int(fe.rows))
	return Vector3(a.r,a.g,a.b).lerp(Vector3(b.r,b.g,b.b),u-i)

## The same for a list of nodes, scaled to the drawn car.
static func moved_all(fe:Dictionary,c:Dictionary,nodes:PackedInt32Array,depth:float,scale:Vector3)->PackedVector3Array:
	var out:=PackedVector3Array()
	var img:=image(fe,c,0)
	var u:=clampf(depth/maximum(c),0.0,1.0)*float(c.k)
	var i:=mini(int(u),int(c.k)-1)
	var w:=int(fe.width)
	var rows:=int(fe.rows)
	for node in nodes:
		var a:=img.get_pixel(node%w,node/w+i*rows).lerp(img.get_pixel(node%w,node/w+(i+1)*rows),u-i)
		out.append(Vector3(a.r,a.g,a.b)*scale)
	return out

## Rigid pose of a wheel carrier (rotation by rows, then position) at the stored depth nearest to `depth`.
static func nearest_hub(c:Dictionary,wheel:String,depth:float)->Array:
	var list:Array=c.hub[wheel]
	return list[clampi(roundi(depth/maximum(c)*list.size())-1,0,list.size()-1)]

## How far a wheel's centre has moved at a depth, in model units.
static func hub_shift(c:Dictionary,wheel:String,depth:float)->Vector3:
	var list:Array=c.hub[wheel]
	var rest:Array=c.hub0[wheel]
	var zero:=Vector3(rest[0],rest[1],rest[2])
	var u:=clampf(depth/maximum(c),0.0,1.0)*list.size()
	var i:=int(u)
	var a:=Vector3.ZERO if i==0 else Vector3(list[i-1][9],list[i-1][10],list[i-1][11])-zero
	if i>=list.size():return a
	return a.lerp(Vector3(list[i][9],list[i][10],list[i][11])-zero,u-i)

## Which of the computed falls on the wheels stands for a landing speed (m/s).
static func fall(fe:Dictionary,speed:float)->String:
	return "slam" if fe.cases.has("slam") and speed>1.1*float(fe.cases.drop.speed) else "drop"

## Final floor crush (model units) of a landing at a speed: the power law through both computed falls between them
## and above, in proportion to the speed below the slower one.
static func fall_depth(fe:Dictionary,speed:float)->float:
	var low:Dictionary=fe.cases.drop
	var ratio:=speed/float(low.speed)
	var power:=1.0
	if ratio>1.0 and fe.cases.has("slam"):
		var high:Dictionary=fe.cases.slam
		power=log(maximum(high)/maximum(low))/log(float(high.speed)/float(low.speed))
	return minf(maximum(low)*pow(ratio,power),maximum(fe.cases[fall(fe,speed)]))

## Value of a run's time history (c.t against c[key]) at a time after contact.
static func at_time(c:Dictionary,key:String,time:float)->float:
	var ts:Array=c.t
	var list:Array=c[key]
	var i:=1
	while i<ts.size()-1 and float(ts[i])<time:i+=1
	return lerpf(float(list[i-1]),float(list[i]),clampf((time-float(ts[i-1]))/maxf(1e-6,float(ts[i])-float(ts[i-1])),0.0,1.0))

## Speed (x) and deceleration (y) of the cabin in a run at a time after contact, from its depth history.
static func cabin(c:Dictionary,time:float)->Vector2:
	var ts:Array=c.t
	var list:Array=c.depth
	var at:=0.0
	var v:=float(c.speed)
	for i in range(1,ts.size()):
		var span:=float(ts[i])-float(ts[i-1])
		var middle:=float(ts[i-1])+0.5*span
		var next:=(float(list[i])-float(list[i-1]))/span
		if time<middle:return Vector2(lerpf(v,next,(time-at)/(middle-at)),(v-next)/(middle-at))
		at=middle
		v=next
	return Vector2(v,0.0)

## The run that stands for the nose: flat wall, or the obstacle chosen in the crash hall.
static func nose(fe:Dictionary,pole:int)->String:
	var name:String=["front","post","post_l","post_r","offset"][pole]
	return name if fe.cases.has(name) else "front"

## Crush depths in model units for a state of the range: {case: depth}.
static func depths(fe:Dictionary,crush:Vector3,floor_crush:float,sides:Vector2,drop_speed:float,scale:Vector3,tail:=0.0,pole:=0,lying:=false)->Dictionary:
	var out:={}
	if crush.x>0.001:out[nose(fe,pole)]=crush.x/scale.x
	if crush.y>0.001:out.press=crush.y/scale.y
	if floor_crush>0.0005:out[fall(fe,drop_speed)]=floor_crush/scale.y
	if tail>0.001:out.tail=tail/scale.x
	var side:="flank_" if lying else "side_"     # flat on the road, or a ram at the door
	if sides.x>0.001:out[side+"l"]=sides.x/scale.z
	if sides.y>0.001:out[side+"r"]=sides.y/scale.z
	for name in out.keys():
		if not fe.cases.has(name):out.erase(name)
	return out
