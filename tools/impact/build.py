"""blender -b -t 2 -P tools/impact/build.py -- /absolute/path/QS_Post.glb"""
import bpy as b, sys, math
b.ops.wm.read_factory_settings(use_empty=True)
def material(name,color,metal,rough):
    m=b.data.materials.new(name)
    m.use_nodes=True
    p=m.node_tree.nodes['Principled BSDF'].inputs
    p['Base Color'].default_value=(*color,1)
    p['Metallic'].default_value=metal
    p['Roughness'].default_value=rough
    return m
steel=material('Galvanized',(.32,.36,.39),.78,.34)
dark=material('Gunmetal',(.043,.056,.067),.72,.4)
orange=material('Safety enamel',(.95,.22,.012),.24,.32)
white=material('Ceramic',(.82,.83,.78),.08,.36)
black=material('Rubber',(.009,.012,.015),.05,.61)
def part(m,x,y,z,w,d,h,edge=.005,n=0):
    if n:b.ops.mesh.primitive_cylinder_add(vertices=n,radius=1,depth=2)
    else:b.ops.mesh.primitive_cube_add()
    o=b.context.object
    o.location=(x,y,z)
    o.scale=(w/2,d/2,h/2)
    o.data.materials.append(m)
    b.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if edge:
        bevel=o.modifiers.new('Fillet','BEVEL')
        bevel.width=edge
        bevel.segments=3
        bevel.harden_normals=True
        b.ops.object.modifier_add(type='WEIGHTED_NORMAL')
    return o
# Origin on road, x=0 strike plane, vertical Z, dimensions in metres.
part(dark,.26,0,1.49,.40,.43,2.98,.023)
part(steel,.03,0,1.22,.06,.45,2.44,.014)
part(orange,.26,0,2.98,.45,.49,.06,.008)
for side in [-1,1]:
    part(orange,.25,side*.216,1.49,.35,.012,2.93)
    part(dark,.25,side*.224,1.45,.192,.009,2.83,.003)
    for i in range(28):
        part(white if i%5==0 else steel,.201,side*.23,.1+i*.1,.093 if i%5==0 else .045,.004,.009,0)
    for h in [.12,.42,.87,1.32,1.77,2.22,2.71]:
        part(steel,.364,side*.229,h,.039,.039,.021,.001,6).rotation_euler.x=math.pi/2
    for h in [.65,1.95]:
        for i in [-1,1]:
            for j in [-1,1]:part(white if i==j else black,.25+i*.047,side*.234,h+j*.047,.094,.007,.094,0)
for i in range(4):
    part(orange if i%2==0 else black,.03,0,2.505+.13*i,.058,.45,.13,.002)
part(steel,.76,0,.043,.63,.43,.086)
for h in [.25,1.17,2.09]:
    part(steel,.495,0,h,.08,.38,.24)
    part(dark,.55,0,h,.04,.326,.167)
for y in [-.14,.14]:
    for x in [.64,.95]:
        part(dark,x,y,.097,.092,.092,.022,.002,24)
        part(steel,x,y,.128,.072,.072,.04,.003,6)
b.ops.object.select_all(action='SELECT')
b.ops.object.convert(target='MESH')
b.ops.object.join()
b.ops.object.origin_set(type='ORIGIN_CURSOR')
b.context.object.name='QS_Post'
b.ops.export_scene.gltf(filepath=sys.argv[-1],export_format='GLB',export_yup=True)
