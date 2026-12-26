# look at one monument as the game has it. usage: monview.py -- MON OUT.jpg [az,el ...]   (cx,cz,cy,scale by its size)
import bpy,sys,json,math,os,numpy as np
from mathutils import Vector
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
a=sys.argv[sys.argv.index('--')+1:]; W='/tmp/claude-0/s/512271166213/scratchpad/sam/'; MON,OUT=a[:2]; VW=[tuple(map(float,q.split(','))) for q in a[2:]] or [(k*45,12) for k in range(8)]
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
d=json.load(open(W+'game/bin/scan.json')); b=open(W+'game/bin/scan.bin','rb'); sheet={}
def rd(r,t,k): b.seek(r[0]); return np.frombuffer(b.read(r[1]),t).reshape(-1,k)
lo=np.full(3,1e9); hi=-lo
for r in d['parts']:
    if r['mon']!=MON: continue
    p=rd(r['p'],'<f4',3)+np.array(r['o']); u=rd(r['uv'],'<f4',2); f=rd(r['i'],'<i4',3); lo=np.minimum(lo,p.min(0)); hi=np.maximum(hi,p.max(0)); R=r['res']; nx=d['lay'][str(R)][0]
    if R not in sheet: sheet[R]=Image.open(W+f'game/tex/scan{R}.webp')
    l=r['layer']; t=sheet[R].crop((l%nx*R,l//nx*R,(l%nx+1)*R,(l//nx+1)*R)).resize((512,512)); fn=f'/tmp/claude-0/s/512271166213/scratchpad/sam/view/_t{l}_{R}.png'; t.save(fn)
    me=bpy.data.meshes.new('m'); me.from_pydata(np.stack([p[:,0],-p[:,2],p[:,1]],1).tolist(),[],f.tolist()); uv=me.uv_layers.new(); li=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',li); q=u[li].copy(); q[:,1]=1-q[:,1]; uv.data.foreach_set('uv',q.astype(np.float32).ravel())
    m=bpy.data.materials.new('m'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); e=nt.nodes.new('ShaderNodeEmission'); i=nt.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(fn); g=nt.nodes.new('ShaderNodeNewGeometry'); mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; nt.links.new(g.outputs['Backfacing'],mx.inputs[0]); nt.links.new(i.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(.8,0,.6,1); nt.links.new(mx.outputs[2],e.inputs[0]); nt.links.new(e.outputs[0],o.inputs[0]); me.materials.append(m); sc.collection.objects.link(bpy.data.objects.new('m',me))
sc.render.engine='CYCLES'; sc.cycles.samples=4; sc.cycles.max_bounces=0; sc.cycles.use_denoising=False; sc.render.threads_mode='FIXED'; sc.render.threads=1; sc.render.resolution_x=sc.render.resolution_y=560; sc.view_settings.view_transform='Standard'; w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.25,.4,.7,1); sc.world=w; sc.render.image_settings.file_format='PNG'
c=(lo+hi)/2; S_=float(max(hi-lo))*1.15; S_=float(os.environ.get('SC',S_)); at=Vector((float(c[0]),float(-c[2]),float(os.environ.get('CY',c[1])))); cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; cam.ortho_scale=S_; cam.clip_end=500; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; I=[]
for az,el in VW:
    A,E=math.radians(az),math.radians(el); v=Vector((math.sin(A)*math.cos(E),math.cos(A)*math.cos(E),math.sin(E))); co.location=at+v*150; co.rotation_euler=v.to_track_quat('Z','Y').to_euler(); sc.render.filepath=W+'view/_mv'+MON+'.png'; bpy.ops.render.render(write_still=True); I.append(Image.open(W+'view/_mv'+MON+'.png').convert('RGB'))
n=min(4,len(I)); o=Image.new('RGB',(560*n,560*((len(I)+n-1)//n)))
for i,x in enumerate(I): o.paste(x,(i%n*560,i//n*560))
o.save(OUT,quality=88); print('size',lo.round(1),hi.round(1),'at',at,S_)
