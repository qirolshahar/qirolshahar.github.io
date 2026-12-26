# python bake.py OUT SKY2K.npy WHAT(land,road,far) : the crash zone's light in Cycles. OUT/zone.npz, plants.npz, models.npz -> land_l.npy, road_l.npy
import bpy,sys,math,time,os,numpy as np
OUT,SKY,WHAT=sys.argv[-3:]; t0=time.time(); P=960.0; TO=np.array([-.489,.682,.543]); TO/=np.linalg.norm(TO); SPP=int(os.environ.get('SPP','48'))
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; sc.render.engine='CYCLES'; c=sc.cycles; c.samples=SPP; c.max_bounces=3; c.diffuse_bounces=2; c.use_adaptive_sampling=False; c.use_denoising=False; c.sample_clamp_indirect=4; sc.render.threads_mode='FIXED'; sc.render.threads=int(os.environ.get('T','4'))
# the sky without its sun, turned into Blender's own way of unrolling it, and weighed so that open level ground gets exactly the wished light
S=np.load(SKY); H,W=S.shape[:2]; lum=S@[.3,.59,.11]; hot=lum>6; S=np.where(hot[...,None],np.minimum(S,6*S/np.maximum(lum,1e-6)[...,None]),S); u0=.60009765625; ug=(np.arctan2(TO[0],-TO[2])/(2*np.pi)+.5); S=np.roll(S,int(round((ug-u0)*W)),1); S[H//2:]=S[H//2-3:H//2-2]*.35
th=(.5-(np.arange(H)+.5)/H)*np.pi; w=np.maximum(np.sin(th),0)*np.cos(th)*(np.pi/H)*(2*np.pi/W); E=(S*w[:,None,None]).sum((0,1)); KC=np.array([.27,.30,.34]); SC=np.array([.74,.68,.57]); S=S*(KC*np.pi/E); np.save(OUT+'/sky_n.npy',S.astype(np.float32))
ph=((np.arange(W)+.5)/W-.5)*2*np.pi; gx,gz=-np.cos(ph),-np.sin(ph); g=((np.arctan2(gx,-gz)/(2*np.pi)+.5)*W).astype(int)%W; B=S[:,g]
im=bpy.data.images.new('sky',W,H,float_buffer=True,alpha=False); im.colorspace_settings.name='Non-Color'; im.pixels.foreach_set(np.concatenate([B[::-1],np.ones((H,W,1))],-1).astype(np.float32).ravel()); im.pack() if 0 else None
wo=bpy.data.worlds.new('w'); sc.world=wo; wo.use_nodes=True; nt=wo.node_tree; e=nt.nodes.new('ShaderNodeTexEnvironment'); e.image=im; nt.links.new(e.outputs[0],nt.nodes['Background'].inputs[0])
from mathutils import Vector
E_=SC*math.pi/TO[1]; sl=bpy.data.lights.new('sun','SUN'); sl.angle=.012; sl.energy=float(E_.max()); sl.color=tuple(E_/E_.max()); so=bpy.data.objects.new('sun',sl); sc.collection.objects.link(so); so.rotation_euler=Vector((TO[0],-TO[2],TO[1])).to_track_quat('Z','Y').to_euler()
def mat(n,col,image=None):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); d=nt.nodes.new('ShaderNodeBsdfDiffuse'); d.inputs[0].default_value=(*col,1); nt.links.new(d.outputs[0],o.inputs[0])
    if image:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=image; tr=nt.nodes.new('ShaderNodeBsdfTransparent'); mx=nt.nodes.new('ShaderNodeMixShader'); nt.links.new(t.outputs[1],mx.inputs[0]); nt.links.new(tr.outputs[0],mx.inputs[1]); nt.links.new(d.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],o.inputs[0]); nt.links.new(t.outputs[0],d.inputs[0])
    return m
def mesh(n,V,F,m,uv=None):
    me=bpy.data.meshes.new(n); co=np.stack([V[:,0],-V[:,2],V[:,1]],1).astype(np.float32); me.vertices.add(len(co)); me.vertices.foreach_set('co',co.ravel()); k=len(F); me.loops.add(k*3); me.loops.foreach_set('vertex_index',F.astype(np.int32).ravel()); me.polygons.add(k); me.polygons.foreach_set('loop_start',np.arange(0,k*3,3,dtype=np.int32)); me.update(calc_edges=True); me.materials.append(m)
    if uv is not None: u=me.uv_layers.new(name='UV'); u.data.foreach_set('uv',uv[F.ravel()].astype(np.float32).ravel())
    return me
def obj(me,x=0.0,name='o'): o=bpy.data.objects.new(name,me); o.location=(x,0,0); sc.collection.objects.link(o); return o
Z=np.load(OUT+'/zone.npz'); mats=sorted({k.rsplit('_',1)[0] for k in Z.files}); COL=dict(land=(.40,.31,.19),road=(.36,.34,.30),concrete=(.5,.48,.44),steel=(.4,.4,.4),paint=(.4,.35,.3),corr=(.45,.45,.42),front=(.45,.42,.38),signs=(.1,.3,.2),wood=(.3,.24,.17),wire=(.05,.05,.05)); T={}
for m in mats: me=mesh(m,Z[m+'_V'],Z[m+'_F'],mat(m,COL[m.split(':')[0]]),Z[m+'_UV']); T[m]=[obj(me,dx,m) for dx in(0,-P,P)]
rd=mesh('main',np.array([[-P,-.02,-10.24],[2*P,-.02,-10.24],[2*P,-.02,10.24],[-P,-.02,10.24]]),np.array([[0,2,1],[0,3,2]]),mat('main',COL['road'])); main=obj(rd,0,'main')
# plants: the real palms, leaf cards for the rest, instanced
L=bpy.data.images.load(OUT+'/leaves.png'); leaf=mat('leaf',(.2,.2,.1),L); pal=mat('palm',(.12,.15,.06)); M=np.load(OUT+'/models.npz'); Q=np.load(OUT+'/plants.npz'); KN={0:['shrub0','shrub1','shrub2'],1:['straw0','straw1'],2:['palm0','palm1'],3:['tree0','tree1']}; MS={}
for k in KN:
    for n in KN[k]: uv=M[n+'|U'].copy(); uv[:,1]=1-uv[:,1]; MS[n]=mesh(n,M[n+'|V'],M[n+'|F'],pal if k==2 else leaf,uv)
np_=0
for i in range(len(Q['x'])):
    k=int(Q['kind'][i]); n=KN[k][i%len(KN[k])]
    for dx in(0,-P,P):
        x=Q['x'][i]+dx
        if x<-60 or x>P+60: continue
        o=bpy.data.objects.new('p',MS[n]); o.location=(x,-Q['z'][i],Q['y'][i]); s=Q['size'][i]*(1 if k!=2 else 1); o.scale=(s,s,s); o.rotation_euler=(0,0,(i*2.39996)%6.283 if k!=2 else 0); sc.collection.objects.link(o); np_+=1
print('READY plants',np_,round(time.time()-t0),flush=True)
def bake(o,w_,h_,name):
    im=bpy.data.images.new('L'+name,w_,h_,float_buffer=True,alpha=True); im.colorspace_settings.name='Non-Color'; nt=o.data.materials[0].node_tree; tn=nt.nodes.new('ShaderNodeTexImage'); tn.image=im; nt.nodes.active=tn; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o; sc.render.bake.margin=2; sc.render.bake.use_clear=True
    bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'}); z=np.empty(w_*h_*4,np.float32); im.pixels.foreach_get(z); z=z.reshape(h_,w_,4)[::-1]; np.save(f'{OUT}/{name}.npy',z.astype(np.float16)); print('BAKED',name,z[...,:3].mean((0,1)),round(time.time()-t0),flush=True)
if 'road' in WHAT:
    main.hide_render=True; V=np.array([[0,0,-10.24],[P,0,-10.24],[P,0,10.24],[0,0,10.24]]); s=obj(mesh('strip',V,np.array([[0,2,1],[0,3,2]]),mat('strip',COL['road']),np.array([[0,1],[1,1],[1,0],[0,0]],float))); bake(s,8192,176,'road_l'); s.hide_render=True; main.hide_render=False      # row 0 of the file: the left edge
if 'land' in WHAT: o=T['land'][0]; bake(o,int(os.environ.get('LW','4096')),int(os.environ.get('LH','2048')),'land_l')      # v grows downward in the file as in the game's textures? kept as Blender's: row 0 is v=1
print('DONE',round(time.time()-t0),flush=True)
