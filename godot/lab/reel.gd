extends RefCounted
## Interleaved Motion JPEG + 16-bit mono PCM. Export from the recorded
## simulation clock, never from render wall time. No external executable.
const FPS:=30
const RATE:=24000
const BLOCK:=800
var file:FileAccess
var index:=PackedByteArray()
var frames:=0
var movi:=0
var length_fields: Array[int]=[]
var motor:=PackedByteArray()
var crash:=PackedByteArray()
var phase:=0.0
var hit_at:=-1.0
var last_hits:=0
var path:=""

func tag(text:String) -> void:
	file.store_buffer(text.to_ascii_buffer())

func words(data:Array) -> void:
	for n in data:file.store_32(n)

func mark() -> void:
	length_fields.append(file.get_position())
	file.store_32(0)

func start(dst:String,width:int,height:int) -> bool:
	path=dst
	file=FileAccess.open(dst,FileAccess.WRITE)
	if file==null:return false
	motor=(load("res://sfx/engines/b-i6r/engine_on_3500.wav") as AudioStreamWAV).data
	crash=(load("res://sfx/crash_heavy_0.wav") as AudioStreamWAV).data
	tag("RIFF")
	file.store_32(0)
	tag("AVI LIST")
	file.store_32(292)
	tag("hdrlavih")
	words([56,33333,18000000,0,0x110])
	mark()
	words([0,2,width*height*3,width,height,0,0,0,0])
	tag("LIST")
	file.store_32(116)
	tag("strlstrh")
	file.store_32(56)
	tag("vidsMJPG")
	words([0,0,0,1,FPS,0])
	mark()
	words([width*height*3,0xffffffff,0,0,width+height*65536])
	tag("strf")
	words([40,40,width,height,0x180001])
	tag("MJPG")
	words([width*height*3,0,0,0,0])
	tag("LIST")
	file.store_32(92)
	tag("strlstrh")
	file.store_32(56)
	tag("auds")
	words([0,0,0,0,2,RATE*2,0])
	mark()
	words([BLOCK*2,0xffffffff,2,0,0])
	tag("strf")
	words([16,0x10001,RATE,RATE*2,0x100002])
	tag("LIST")
	file.store_32(0)
	movi=file.get_position()
	tag("movi")
	return true

func chunk(kind:String,bytes:PackedByteArray) -> void:
	var offset:=file.get_position()-movi
	tag(kind)
	file.store_32(bytes.size())
	file.store_buffer(bytes)
	if bytes.size()%2:file.store_8(0)
	var i:=index.size()
	index.append_array(kind.to_ascii_buffer())
	index.resize(i+16)
	index.encode_u32(i+4,16)
	index.encode_u32(i+8,offset)
	index.encode_u32(i+12,bytes.size())

func append(img:Image,s:Dictionary) -> bool:
	if img==null or img.is_empty():return false
	var data:=img.save_jpg_to_buffer(0.91)
	if data.is_empty():return false
	chunk("00dc",data)
	if s.hits>last_hits:
		hit_at=0
		last_hits=s.hits
	var sound:=PackedByteArray()
	sound.resize(BLOCK*2)
	var pitch:float=(0.65+minf(1.0,s.speed/170.0))*(0.58 if s.slow>0 else 1.0)*32000.0/RATE
	for j in BLOCK:
		var mix_sample:=motor.decode_s16(2*int(phase))*0.31
		phase=fposmod(phase+pitch,motor.size()/2.0)
		if hit_at>=0 and hit_at<crash.size()/2.0:
			mix_sample+=crash.decode_s16(2*int(hit_at))*0.84
			hit_at+=32000.0/RATE
		sound.encode_s16(2*j,clampi(int(mix_sample),-32768,32767))
	chunk("01wb",sound)
	frames+=1
	return file.get_error()==OK

func finish() -> bool:
	if file==null:return false
	var end:=file.get_position()
	file.seek(movi-4)
	file.store_32(end-movi)
	file.seek(end)
	tag("idx1")
	file.store_32(index.size())
	file.store_buffer(index)
	var total:=file.get_position()
	file.seek(4)
	file.store_32(total-8)
	for i in length_fields.size():
		file.seek(length_fields[i])
		file.store_32(frames*BLOCK if i==2 else frames)
	file.flush()
	var ok:=file.get_error()==OK and frames>0
	file.close()
	file=null
	return ok
