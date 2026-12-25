# look at a scan: size, axes, pictures from above and from two sides
import bpy,sys,math,os
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; src,out=a[0],a[1]; ratio=float(a[2])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obs=[o for o in bpy.data.objects if o.type=='MESH']
lo=Vector((1e9,)*3); hi=-lo
for o in obs:
    for c in o.bound_box:
        p=o.matrix_world@Vector(c); lo=Vector(map(min,lo,p)); hi=Vector(map(max,hi,p))
print('LOOK',os.path.basename(src),'objs',len(obs),'faces',sum(len(o.data.polygons) for o in obs),'lo',[round(v,2) for v in lo],'hi',[round(v,2) for v in hi],'images',[(i.name[:20],tuple(i.size)) for i in bpy.data.images][:12],flush=True)
for m in bpy.data.materials:
    nt=m.node_tree
    if not nt: continue
    tex=[n for n in nt.nodes if n.type=='TEX_IMAGE']; 
    if tex:
        e=nt.nodes.new('ShaderNodeEmission'); nt.links.new(tex[0].outputs[0],e.inputs[0]); o=[n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'][0]; nt.links.new(e.outputs[0],o.inputs[0])
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=4; sc.cycles.use_denoising=False; sc.cycles.max_bounces=0
sc.view_settings.view_transform='Standard'; sc.render.threads_mode='FIXED'; sc.render.threads=2
w=bpy.data.worlds.new('w'); sc.world=w; w.color=(.5,.6,.7)
c=(lo+hi)/2; r=(hi-lo).length/2
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; cam.clip_end=r*20
sc.render.resolution_x=960; sc.render.resolution_y=640
def shot(n,d,ortho=None):
    d=Vector(d).normalized(); co.location=c+d*r*2.2; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    cam.type='ORTHO' if ortho else 'PERSP'; cam.lens=50
    if ortho: cam.ortho_scale=ortho
    sc.render.filepath=f'{out}_{n}.png'; bpy.ops.render.render(write_still=True)
shot('top',(0,0.0001,1),max((hi-lo).x,(hi-lo).y*1.5)*1.03)
shot('a',(0.5,-1,.5)); shot('b',(-0.8,1,.5))
print('LOOK done',flush=True)
