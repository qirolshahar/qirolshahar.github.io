extends RefCounted
## The supplied Tracker has a separate D_L hinge, but its inner Cabin fabric
## mesh includes a solid side liner through the door aperture. Cut only those
## triangles, leaving the original car, its real hinge, the outside panels,
## tint, seat meshes, tangents and distant-detail levels otherwise untouched.
##
## This is a local model-coordinate repair, not an invisible door or a different
## car. The fixed mesh is cached before CarDamage prepares a car's own copy.
const MATERIAL_NAME:="Cabin fabric"
static var _source:ArrayMesh
static var _fixed:ArrayMesh
static var removed_triangles:=0


static func apply(model:Node3D)->void:
	var body:=model.get_node_or_null("BodyShell") as MeshInstance3D
	if body==null or not body.mesh is ArrayMesh:return
	var original:=body.mesh as ArrayMesh
	if original==_source and _fixed:
		body.mesh=_fixed
		return
	if not model.has_node("D_L"):return
	# ArrayMesh uses the same serialized surface dictionaries when Godot
	# imports the GLB. This keeps the unrelated high-detail streams and their
	# authored LOD index buffers byte-identical.
	if not original.has_method("_get_surfaces"):return
	var data:Array=original.call("_get_surfaces")
	var slot:=-1
	for i in original.get_surface_count():
		var mat:=original.surface_get_material(i)
		if mat and mat.resource_name==MATERIAL_NAME:
			slot=i
			break
	if slot<0 or slot>=data.size():return
	var original_arrays:=original.surface_get_arrays(slot)
	var positions:PackedVector3Array=original_arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=original_arrays[Mesh.ARRAY_INDEX]
	if positions.size()<1000 or indices.size()<3000:return
	var surface:Dictionary=data[slot].duplicate()
	var width:=2 if positions.size()<=65536 else 4
	var raw:PackedByteArray=surface.index_data
	if raw.size()!=indices.size()*width:return
	var clean:=_filter(raw,width,positions)
	var removed:=(raw.size()-clean.size())/(3*width)
	# Fail open for any changed/unexpected version of the asset. Do not
	# accidentally trim a new replacement model or a whole cabin.
	if removed<100 or removed>850:return
	surface.index_data=clean
	surface.index_count=clean.size()/width
	var lods:Array=surface.get("lods",[]).duplicate()
	for i in range(1,lods.size(),2):
		var lod_bytes:PackedByteArray=lods[i]
		var clipped:=_filter(lod_bytes,width,positions)
		if clipped.size()>0:lods[i]=clipped
	surface.lods=lods
	data[slot]=surface
	var fixed:=ArrayMesh.new()
	if not fixed.has_method("_set_surfaces"):return
	fixed.call("_set_surfaces",data)
	if fixed.get_surface_count()!=original.get_surface_count():return
	fixed.resource_name=original.resource_name
	fixed.custom_aabb=original.custom_aabb
	fixed.shadow_mesh=original.shadow_mesh
	_source=original
	_fixed=fixed
	removed_triangles=removed
	body.mesh=_fixed


static func _filter(raw:PackedByteArray,width:int,points:PackedVector3Array)->PackedByteArray:
	var out:=PackedByteArray()
	out.resize(raw.size())
	var write:=0
	var stride:=width*3
	for offset in range(0,raw.size()-stride+1,stride):
		var a:=raw.decode_u16(offset) if width==2 else raw.decode_u32(offset)
		var b:=raw.decode_u16(offset+width) if width==2 else raw.decode_u32(offset+width)
		var c:=raw.decode_u16(offset+width*2) if width==2 else raw.decode_u32(offset+width*2)
		if a>=points.size() or b>=points.size() or c>=points.size():return raw
		var va:=points[a]
		var vb:=points[b]
		var vc:=points[c]
		var p:=(va+vb+vc)/3.0
		# The unrotated GLB faces +X; the driver's door is on −Z.
		# Its actual skin runs from X=-0.2954 to 0.8302 metres.
		# Keep the sill, surrounding pillars, cabin floor, seat and roof.
		if p.x> -0.285 and p.x<0.82 and p.y>0.37 and p.y<1.28 and p.z< -0.58:
			var n:=(vb-va).cross(vc-va).normalized()
			if absf(n.z)>0.64:continue
		if width==2:
			out.encode_u16(write,a)
			out.encode_u16(write+width,b)
			out.encode_u16(write+width*2,c)
		else:
			out.encode_u32(write,a)
			out.encode_u32(write+width,b)
			out.encode_u32(write+width*2,c)
		write+=stride
	out.resize(write)
	return out
