extends RefCounted
## Materials of the live range out of the ones a model was published with: the same colour, pictures, roughness, metal, relief
## and glow, in a shader the crash solver can bend (live_body.gdshader). One shader per combination of features, so that a
## plain black plastic does not pay for clear coat or relief.
const Source:=preload("res://lab/live_body.gdshader")
static var _shaders:={}

static func shader(flags:Array)->Shader:
	var key:="|".join(flags)
	if not _shaders.has(key):
		if flags.is_empty():_shaders[key]=Source
		else:
			var made:=Shader.new()
			var head:=""
			for f in flags:head+="#define "+str(f)+"\n"
			made.code=head+Source.code
			_shaders[key]=made
	return _shaders[key]

## Is this the paint of the car ("Body" plain, "Skin_…" with a picture on it)?
static func is_paint(name:String)->bool:
	return name in ["Body","Body_Alt","Body_Black"] or name.begins_with("Skin")

static func body(src:StandardMaterial3D,name:String)->ShaderMaterial:
	var paint:=is_paint(name)
	var glass:=Car.glassy(name)
	var flags:=[]
	if src.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:flags.append("CUTOUT")
	elif src.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:flags.append("SEE_THROUGH")
	if src.normal_enabled and src.normal_texture:flags.append("RELIEF")
	# lacquer lies over a glossy paint; a matt or a rusty one has none
	var lacquer:=0.0
	if paint and not src.roughness_texture and src.roughness<0.5:lacquer=1.0
	elif name.containsn("carbon"):lacquer=0.6
	elif src.clearcoat_enabled:lacquer=src.clearcoat
	if lacquer>0.0:flags.append("COATED")
	var mat:=ShaderMaterial.new()
	mat.shader=shader(flags)
	mat.set_shader_parameter("tint",src.albedo_color)
	if src.albedo_texture:mat.set_shader_parameter("original",src.albedo_texture)
	if src.roughness_texture:mat.set_shader_parameter("orm_map",src.roughness_texture)
	elif src.metallic_texture:mat.set_shader_parameter("orm_map",src.metallic_texture)
	mat.set_shader_parameter("metal",minf(src.metallic,0.5) if lacquer==1.0 and paint else src.metallic)
	mat.set_shader_parameter("rough",maxf(src.roughness,0.2) if lacquer==1.0 and paint else src.roughness)
	mat.set_shader_parameter("shine",Car.DEEP_SHINE if name.begins_with("Deep") else src.metallic_specular)
	if src.emission_enabled:
		var plain:=src.emission_texture==null or src.emission_operator==BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.set_shader_parameter("glow",src.emission if plain else Color.WHITE)
		mat.set_shader_parameter("glow_power",minf(src.emission_energy_multiplier,3.0))
		if src.emission_texture:mat.set_shader_parameter("glow_map",src.emission_texture)
	if "RELIEF" in flags:
		mat.set_shader_parameter("relief",src.normal_texture)
		mat.set_shader_parameter("relief_depth",src.normal_scale)
	mat.set_shader_parameter("paint",paint)
	mat.set_shader_parameter("coat_depth",lacquer)
	mat.set_shader_parameter("glazing",glass)
	mat.set_shader_parameter("lamp",name.begins_with("Lamp_White"))
	mat.set_shader_parameter("brake_lamp",name.begins_with("Lamp_Red"))
	return mat
