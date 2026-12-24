extends RefCounted
## The live crash solver (native/): a small library of its own for Windows and for Linux. It is loaded when the crash
## range first needs it; without it the range falls back to its precomputed cases.
## One instance is one world: cars, obstacles, water, wind. Everything goes through run(op, floats, ints).
enum {VERSION,MODEL,CLEAR,CAR,SHAPE,SHAPE_SET,FIELD,CONTROL,STEP,NODES,MESH,TIE,INDEX,ATTR,REST,STATE,LIMITS}
const API:=6.0
const Profile:=preload("res://lab/live_profile.gd")
const LIB:="qirol_crash"
static var NO_INTS:=PackedInt32Array()
static var NO_FLOATS:=PackedFloat32Array()
static var _tried:=false
static var _works:=false
static var why:=""
static var _models:={}

static func available()->bool:
	if _tried:return _works
	_tried=true
	var kind:String={"Windows":"dll","Linux":"so"}.get(OS.get_name(),"")
	if kind=="" or Engine.get_architecture_name()!="x86_64":
		why="no library for %s %s"%[OS.get_name(),Engine.get_architecture_name()]
		return false
	if "--old-crash" in OS.get_cmdline_user_args():
		why="switched off"
		return false
	var places:=PackedStringArray()
	var beside:=OS.get_executable_path().get_base_dir().path_join(LIB+"."+kind)
	if not OS.has_feature("editor") and FileAccess.file_exists(beside):places.append(beside)
	places.append("")
	for place in places:
		if ClassDB.class_exists("CrashSolver"):break
		var path:=place if place!="" else _unpack(kind)
		if path!="":_open(path)
	if ClassDB.class_exists("CrashSolver"):
		var answer:PackedFloat32Array=ClassDB.instantiate("CrashSolver").run(VERSION,NO_FLOATS,NO_INTS)
		_works=answer.size()>0 and answer[0]==API
		why="" if _works else "wrong version"
	elif why=="":why="the library did not load"
	return _works

## The copy that travels inside the game's own file goes to the user's data folder: a library can only be opened from disk.
static func _unpack(kind:String)->String:
	var packed:=FileAccess.get_file_as_bytes("res://native/%s_%s.dat"%[LIB,"windows" if kind=="dll" else "linux"])
	if packed.size()<1000:
		why="no packed library"
		return ""
	var tag:=str(hash(packed))
	var folder:=ProjectSettings.globalize_path("user://native")
	DirAccess.make_dir_recursive_absolute(folder)
	var path:=folder.path_join("%s_%s.%s"%[LIB,tag,kind])
	var data:=packed.decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP)
	if FileAccess.file_exists(path) and FileAccess.get_sha256(path)==_sha(data):return path
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		why="cannot write "+path
		return ""
	file.store_buffer(data)
	file.close()
	return path

static func _sha(data:PackedByteArray)->String:
	var c:=HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	c.update(data)
	return c.finish().hex_encode()

static func _open(path:String)->void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://native"))
	var card:="user://native/%s_%s.gdextension"%[LIB,str(hash(path))]
	var file:=FileAccess.open(card,FileAccess.WRITE)
	if file==null:return
	file.store_string("[configuration]\n\nentry_symbol = \"qirol_crash_init\"\ncompatibility_minimum = \"4.4\"\nreloadable = false\n\n[libraries]\n\nwindows.x86_64 = \"%s\"\nlinux.x86_64 = \"%s\"\n"%[path,path])
	file.close()
	GDExtensionManager.load_extension(card)

static func world()->RefCounted:
	return ClassDB.instantiate("CrashSolver")

## The net of a car: [number inside the solver, nodes, skin nodes, triangles, mass, length, roof, width].
static func model(solver:RefCounted,id:int,glb:String)->PackedFloat32Array:
	if _models.has(id):return _models[id]
	var out:=NO_FLOATS
	var file:=FileAccess.open("res://lab/cars/"+glb+"_live.dat",FileAccess.READ)
	if file:
		var raw:=file.get_buffer(file.get_length()).decompress_dynamic(-1,FileAccess.COMPRESSION_GZIP)
		var nf:=raw.decode_u32(8)
		var ni:=raw.decode_u32(12)
		var floats:=raw.slice(16,16+nf*4).to_float32_array()
		var ints:=raw.slice(16+nf*4,16+(nf+ni)*4).to_int32_array()
		out=solver.run(MODEL,Profile.apply(id,floats,ints),ints)
	if out.size()>1:_models[id]=out
	return out

static func vectors(raw:PackedFloat32Array)->PackedVector3Array:
	return bytes_to_var(PackedInt32Array([TYPE_PACKED_VECTOR3_ARRAY,raw.size()/3]).to_byte_array()+raw.to_byte_array())

static func pairs(raw:PackedFloat32Array)->PackedVector2Array:
	return bytes_to_var(PackedInt32Array([TYPE_PACKED_VECTOR2_ARRAY,raw.size()/2]).to_byte_array()+raw.to_byte_array())
