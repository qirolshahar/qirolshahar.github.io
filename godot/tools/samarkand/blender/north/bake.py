# the light of the city, worked out once: from above (ground, roofs), on every wall, on the scans, on the crowns
# usage: bake.py -- W full.pkl OUTDIR what[,what] threads [x0,z0,x1,z1 test window]
import bpy,sys,json,math,pickle,os,time
import numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; W,PKL,OUT=a[:3]; WHAT=a[3].split(','); TH=int(a[4]); WIN=[float(v) for v in a[5].split(',')] if len(a)>5 else None
t0=time.time(); D=pickle.load(open(PKL,'rb')); L=json.load(open(W+'/out/layout2.json')); X0,Z0,X1,Z1=L['area']; FT=json.load(open(W+'/out/fit.json'))
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def mat(n,col,cam_white=True,alpha=False):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); d=nt.nodes.new('ShaderNodeBsdfDiffuse'); d.inputs[0].default_value=(*col,1)
    if cam_white:
        lp=nt.nodes.new('ShaderNodeLightPath'); mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.inputs[6].default_value=(*col,1); mx.inputs[7].default_value=(1,1,1,1); nt.links.new(lp.outputs['Is Camera Ray'],mx.inputs[0]); nt.links.new(mx.outputs[2],d.inputs[0])
    nt.links.new(d.outputs[0],o.inputs[0]); return m
FC={'asphalt':(.13,.13,.13),'asphalt2':(.20,.19,.18),'service':(.24,.23,.22),'parking':(.17,.17,.17),'walk':(.36,.35,.33),'lane':(.30,.28,.24),'ped':(.42,.40,.37),'slab':(.33,.325,.31),'green':(.10,.15,.05),'water':(.04,.07,.08),'yard':(.30,.26,.20),'ariq':(.04,.04,.04),'paint':(.6,.6,.6),'yellow':(.45,.30,.05),'patch':(.10,.10,.10),'patch2':(.21,.20,.19),'hole':(.08,.08,.08),'rbrick':(.50,.38,.24),'track':(.10,.10,.10),'granite':(.36,.34,.32),'gdark':(.07,.07,.075),'gred':(.30,.20,.16),'soil':(.25,.05,.05)}
RC={'zinc':(.42,.43,.44),'slate':(.42,.42,.40),'red':(.33,.12,.09),'flat':(.26,.25,.23),'cope':(.5,.48,.45)}
def mesh(n,v,f,m,uv=None):
    me=bpy.data.meshes.new(n); co=np.stack([v[:,0],-v[:,2],v[:,1]],1).astype(np.float32); me.vertices.add(len(co)); me.vertices.foreach_set('co',co.ravel()); nf=len(f); me.loops.add(nf*3); me.loops.foreach_set('vertex_index',f.astype(np.int32).ravel()); me.polygons.add(nf); me.polygons.foreach_set('loop_start',np.arange(nf,dtype=np.int32)*3); me.update(calc_edges=True); me.polygons.foreach_set('use_smooth',np.zeros(nf,bool)); me.update(); me.materials.append(m)
    o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); return o
def join(g,sel):
    V=[];F=[];n=0
    for k,q in g.items():
        if not sel(k): continue
        V.append(q[0]); F.append(q[2]+n); n+=len(q[0])
    return np.concatenate(V),np.concatenate(F)
flats=[mesh('f_'+k,q[0],q[2],mat('f_'+k,FC.get(k,(.42,.41,.39)))) for k,q in D['flat'].items() if k!='cap']
roofs=[mesh('r_'+k,q[0],q[2],mat('r_'+k,RC[k])) for k,q in D['roof'].items()]
other=[]
v,f=join(D['wall'],lambda k:True); other.append(mesh('walls',v,f,mat('wall',(.50,.45,.38),False)))
BX={'bank':[(0,-0.0,13,11,0,15.4)],'home':[(0,0,10,7,0,16.5),(12.4,3,2.4,4.3,0,3.1)],'podyezd':[(0,0,10,7,0,16.2)],'dealer':[(0,-9.5,11,5.5,0,5.5)],'gas':[(0,0,7.5,5,4.6,5.3),(0,-9,6,3,0,3.6)],'gas2':[(0,0,7.5,5,4.6,5.3),(0,-9,6,3,0,3.6)]}
bv=[]; bf=[]
for l_ in D['lots']:      # the game's own houses, as plain blocks: only their shade counts
    fx,fz=math.sin(l_['yaw']),math.cos(l_['yaw']); dx,dz=fz,-fx
    for cx,cz,hx,hz,y0_,y1_ in BX.get(l_['kind'],[(0,0,8,6,0,4.6)] if l_['kind'] in('shop','cafe','restaurant','clothes') else []):
        n_=len(bv)*8; hx-=.15; hz-=.15; bv.append([(l_['x']+dx*(cx+sx*hx)+fx*(cz+sz*hz),l_['y']+(y1_ if t_ else y0_+.06),l_['z']+dz*(cx+sx*hx)+fz*(cz+sz*hz)) for t_ in(0,1) for sx,sz in((-1,-1),(1,-1),(1,1),(-1,1))]); bf+=[(n_+a_,n_+b_,n_+c_) for a_,b_,c_ in((4,5,6),(4,6,7),(0,2,1),(0,3,2),(0,1,5),(0,5,4),(1,2,6),(1,6,5),(2,3,7),(2,7,6),(3,0,4),(3,4,7))]
if bv: other.append(mesh('lots',np.array(bv,np.float32).reshape(-1,3),np.array(bf),mat('lots',(.5,.47,.42),False)))
dm=mat('dome',(.03,.2,.26),False)
for x,y,z,r in D['dome']:
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,segments=32,ring_count=16,location=(x,-z,y+r*.8)); o=bpy.context.object; o.scale=(1,1,1.18); o.data.materials.append(dm); other.append(o)
for x,y,z,yaw,k in D['lamps']: pass
# trees, exactly as the photographs have them
with bpy.data.libraries.load(W+'/out/trees.blend') as (s_,d_): d_.collections=[c for c in s_.collections if c.startswith('TREE_')]
T={c.name[5:]:c for c in d_.collections}; KD={0:['plane0','plane1','plane2'],1:['elm0','elm1'],2:['mul0','mul1'],3:['pop0'],4:['jun0'],5:['arch0','arch1','arch2'],6:['pine0','pine1'],7:['mul0','mul1']}
tree_src=[o for c in T.values() for o in c.objects]
if 'wood' not in WHAT:
    for o in tree_src: o.visible_camera=False
    for i,(x,y,z,k,s) in enumerate(D['trees']):
        if WIN and not(WIN[0]-60<x<WIN[2]+60 and WIN[1]-60<z<WIN[3]+60): continue
        n=KD[k][i%len(KD[k])]; o=bpy.data.objects.new('t',None); o.instance_type='COLLECTION'; o.instance_collection=T[n]; o.location=(x,-z,y-.05); o.rotation_euler=(0,0,(i*7%4)*1.5707963 if D['tyaw'][i] is None else D['tyaw'][i]); q=s*(1 if k!=0 else .82)*(.20 if k==7 else 1); o.scale=(q,q,q*(.92+.16*((i*37)%11)/11)*(.92 if k==7 else 1)); o.location.z-=.62 if k==7 else 0; sc.collection.objects.link(o)
mons={}; sys.path.insert(0,W+'/py'); import monmesh as MM
import ownmesh as OM
OWN=OM.load(W); _om={}
def omat(n,c_,l):
    if n not in _om: _om[n]=mat(n,c_,False)
    return _om[n]
for r_ in OWN:
    if not r_.get('net'): other.append(OM.add(sc,r_,omat))      # (lattice is seen through: it throws no shade)
nmat=mat('new',(.47,.42,.34),False)
for n in MM.NEW: other.append(MM.add(W,n,nmat,sc,norm=False)[0])      # the rebuilt monuments: they throw shade and light, their own light is worked out in bake_new
for n in ():
    with bpy.data.libraries.load(f'{W}/out/mon_{n}.blend') as (s_,d_): d_.collections=[c for c in s_.collections if c.endswith('_lo')]
    mm=mat('m_'+n,(.42,.36,.28)); mons[n]=[]
    import shapely
    PG=shapely.Polygon(FT[n]['cut']).buffer(.6); LIFT=FT[n]['y0']
    for ob in list(d_.collections[0].objects):
        me=ob.data; ob['mats']=len(me.materials)
        if n=='temur':
            v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); r_=np.hypot(v[:,0]+94,v[:,1]+281); zp=float(np.median(v[r_>6.4,2])); bad=(v[:,2]<zp+.12)&(r_>5.0)|(r_>6.0); LIFT=D['stand']-zp-.03
            import bmesh
            bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.verts[int(i_)] for i_ in np.flatnonzero(bad)],context='VERTS'); bm.to_mesh(me); bm.free()
        ob.location=(0,0,LIFT); sc.collection.objects.link(ob)
        for i in range(len(me.materials)): me.materials[i]=mm
        v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); out=~shapely.contains_xy(PG,v[:,0],-v[:,1])
        if out.any():
            import bmesh
            bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.verts[int(i_)] for i_ in np.flatnonzero(out)],context='VERTS'); bm.to_mesh(me); bm.free()
        mons[n].append(ob)
bpy.ops.mesh.primitive_plane_add(size=19000,location=(0,0,-140)); base=bpy.context.object; base.data.materials.append(mat('base',(.3,.26,.2),False)); base.visible_camera=False
# lights
AZ,EL=math.radians(118),math.radians(39); sd=Vector((math.sin(AZ)*math.cos(EL),math.cos(AZ)*math.cos(EL),math.sin(EL))); SUN_E=3.0*math.pi/math.sin(EL)      # the sun gives level ground three times what the whole sky gives
sl=bpy.data.lights.new('sun','SUN'); sl.angle=.0093; so=bpy.data.objects.new('sun',sl); sc.collection.objects.link(so); so.rotation_euler=(-sd).to_track_quat('-Z','Y').to_euler()
wo=bpy.data.worlds.new('w'); sc.world=wo; wo.use_nodes=True; bg=wo.node_tree.nodes['Background']; bg.inputs[0].default_value=(1,1,1,1)
lamps=[]
if 'lamp' in WHAT:
    LD={k:bpy.data.lights.new('L'+k,'SPOT' if k!='park' else 'POINT') for k in('park','road','small')}; LD['multi']=bpy.data.lights.new('Lmulti','POINT'); LD['multi'].energy=420
    LD['park'].energy=60; LD['road'].energy=1500; LD['small'].energy=520
    for k in('road','small'): LD[k].spot_size=math.radians(152); LD[k].spot_blend=.7
    for l_ in LD.values(): l_.shadow_soft_size=.12
    for x,y,z,yaw,k in D['lamps']:
        if WIN and not(WIN[0]-60<x<WIN[2]+60 and WIN[1]-60<z<WIN[3]+60): continue
        r,h={'park':(0,4.3),'road':(2.25,9.35),'small':(1.12,7.2),'multi':(0,9.6)}[k]; o=bpy.data.objects.new('l',LD[k]); o.location=(x+math.cos(yaw)*r,-(z+math.sin(yaw)*r),y+h); sc.collection.objects.link(o); lamps.append(o)
sc.render.engine='CYCLES'; c=sc.cycles; c.use_adaptive_sampling=True; c.adaptive_threshold=.02; c.max_bounces=3; c.diffuse_bounces=2; c.glossy_bounces=0; c.transmission_bounces=2; c.transparent_max_bounces=8; c.use_denoising=True; c.denoiser='OPENIMAGEDENOISE'; c.sample_clamp_indirect=6; c.caustics_reflective=c.caustics_refractive=False
sc.render.threads_mode='FIXED'; sc.render.threads=TH; sc.render.use_persistent_data=True; sc.view_settings.view_transform='Raw'; sc.render.film_transparent=True; sc.render.image_settings.file_format='OPEN_EXR'; sc.render.image_settings.color_depth='16'; sc.render.image_settings.color_mode='RGBA'
def light(p):
    so.hide_render=p=='lamp'; sl.energy=math.pi/math.sin(EL) if p=='sun' else SUN_E; bg.inputs[1].default_value={'sun':0,'sky':1,'lamp':0}[p]; c.max_bounces=0 if p=='sun' else 3; c.diffuse_bounces=0 if p=='sun' else 2 if p=='sky' else 1
    for o in lamps: o.hide_render=p!='lamp'
# what is measured gets no straight sun in the sky pass (that is a map of its own), but everything around it does
TG=bpy.data.collections.new('targets')
def notsun(ob): TG.objects.link(ob); TG.collection_objects[-1].light_linking.link_state='EXCLUDE'
def twin(o,dy=.02):
    q=o.copy(); q.data=o.data; q.location=(o.location[0],o.location[1],o.location[2]+dy); sc.collection.objects.link(q); hid(q); notsun(q); q.visible_camera=False; return q
def hid(o):
    for k in('visible_diffuse','visible_glossy','visible_shadow','visible_transmission','visible_volume_scatter'): setattr(o,k,False)
twins={o.name:twin(o) for o in flats+roofs+[m for q in mons.values() for m in q]}
def link(p): so.light_linking.receiver_collection=TG if p=='sky' else None
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; cam.clip_end=1000; co.rotation_euler=(0,0,0)
def rd(p):
    im=bpy.data.images.load(p,check_existing=False); w,h=im.size; q=np.empty(w*h*4,np.float32); im.pixels.foreach_get(q); bpy.data.images.remove(im); return q.reshape(h,w,4)[::-1]
def top(name,p,step,spp,roof):
    """a map from straight above: one number a texel"""
    x0,z0,x1,z1=WIN or (X0,Z0,X1,Z1); NW,NH=int(round((x1-x0)/step)),int(round((z1-z0)/step)); R=np.zeros((NH,NW),np.float16); A_=np.zeros((NH,NW),np.uint8); T_=750 if step<.7 else 500; m=24; light(p); c.samples=spp
    link(p); ms=[m for q in mons.values() for m in q]
    for o in other+flats+roofs+ms: o.visible_camera=False
    for o in flats+ms+(roofs if roof else []): twins[o.name].visible_camera=True
    for o in ([] if roof else roofs): twins[o.name].visible_camera=False
    import shapely; AP=(lambda _q:shapely.Polygon(_q['area'],_q.get('holes',[])))(json.load(open(W+'/out/area.json'))).buffer(30)
    for j in range(0,NH,T_):
        for i in range(0,NW,T_):
            w,h=min(T_,NW-i),min(T_,NH-j)
            if not AP.intersects(shapely.box(x0+i*step,z0+j*step,x0+(i+w)*step,z0+(j+h)*step)): continue
            w,h=min(T_,NW-i),min(T_,NH-j); w2,h2=w+2*m,h+2*m; sc.render.resolution_x,sc.render.resolution_y=w2,h2; cam.ortho_scale=max(w2,h2)*step; co.location=(x0+(i+w/2)*step,-(z0+(j+h/2)*step),300); sc.render.filepath=f'{OUT}/_t.exr'; bpy.ops.render.render(write_still=True); q=rd(f'{OUT}/_t.exr')[m:-m,m:-m]
            R[j:j+h,i:i+w]=q[...,1]; A_[j:j+h,i:i+w]=q[...,3]>.5; print('TILE',name,j//T_,i//T_,round(time.time()-t0),flush=True)
    np.save(f'{OUT}/{name}.npy',R); np.save(f'{OUT}/{name}_a.npy',A_)
def walls_mesh(tex=.5):
    w=D['walls']; l=np.hypot(w[:,2]-w[:,0],w[:,3]-w[:,1]); h=w[:,5]-w[:,4]; tx_=np.full(len(w),tex)
    if 'inf' in D:      # walls of the added houses that no street sees: half as fine
        st_=np.zeros(len(w),bool); [st_.__setitem__(D['wid'][k_][:len(D['wst'][k_])][D['wst'][k_]>0][:,0],True) for k_ in D['wst'] if k_ in D['wid']]; tx_[(np.arange(len(w))>=D['inf'][0])&~st_]=1.25
    nw=np.ceil(l/tx_).astype(int)+1; nh=np.ceil(h/tx_).astype(int)+1; AW=4096; od=np.lexsort((-nw,-nh)); x=y=rh=0; P=np.zeros((len(w),4),np.int32)
    for i in od:
        if x+nw[i]>AW: x=0; y+=rh; rh=0
        P[i]=(x,y,nw[i],nh[i]); x+=nw[i]; rh=max(rh,nh[i])
    AH=y+rh; AH=(AH+3)//4*4; return w,P,AW,AH
def bake_walls():
    w,P,AW,AH=walls_mesh(); np.savez(f'{OUT}/walls_uv.npz',P=P,AW=AW,AH=AH); n=len(w); d=np.stack([w[:,2]-w[:,0],w[:,3]-w[:,1]],1); l=np.maximum(np.hypot(*d.T),1e-6)[:,None]; d=d/l; N=np.stack([-d[:,1],d[:,0]],1)*np.where(True,1,1)      # out of the house
    # the texels' middles run from edge to edge of the wall; the quad is half a texel larger so that all of them are baked
    hx=(l[:,0]/np.maximum(P[:,2]-1,1))*.5; hy_=((w[:,5]-w[:,4])/np.maximum(P[:,3]-1,1))*.5; ax=w[:,0:2]-d*hx[:,None]; bx=w[:,2:4]+d*hx[:,None]; y0,y1=w[:,4]-hy_,w[:,5]+hy_
    A=ax+N*.05; B=bx+N*.05; q=np.stack([np.stack([A[:,0],y0,A[:,1]],1),np.stack([B[:,0],y0,B[:,1]],1),np.stack([B[:,0],y1,B[:,1]],1),np.stack([A[:,0],y1,A[:,1]],1)],1).reshape(-1,3)
    i=np.arange(n)[:,None]*4; f=np.concatenate([i+[0,1,2],i+[0,2,3]]); v0=np.stack([q[f[:n,0]],q[f[:n,1]],q[f[:n,2]]],1)
    co_=np.stack([v0[...,0],-v0[...,2],v0[...,1]],-1); nn=np.cross(co_[:,1]-co_[:,0],co_[:,2]-co_[:,0]); s=(nn[:,0]*N[:,0]-nn[:,1]*N[:,1])      # face the way N points
    fl=np.concatenate([s<0,s<0]); f[fl]=f[fl][:,::-1]; ob=mesh('WB',q,f,mat('WB',(1,1,1),False)); u0,u1=P[:,0]/AW,(P[:,0]+P[:,2])/AW; v0_,v1=1-P[:,1]/AH,1-(P[:,1]+P[:,3])/AH
    U=np.stack([np.stack([u0,v1],1),np.stack([u1,v1],1),np.stack([u1,v0_],1),np.stack([u0,v0_],1)],1).reshape(-1,2); uv=ob.data.uv_layers.new(name='UV'); uv.data.foreach_set('uv',U[f.ravel()].astype(np.float32).ravel())
    hid(ob); notsun(ob)
    im=bpy.data.images.new('WL',AW,AH,alpha=True,float_buffer=True); im.colorspace_settings.name='Non-Color'; nt=ob.data.materials[0].node_tree; tn=nt.nodes.new('ShaderNodeTexImage'); tn.image=im; nt.nodes.active=tn
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active=ob; sc.render.bake.margin=0; sc.render.bake.use_clear=True; c.use_denoising=False; c.use_adaptive_sampling=False; print('WB',n,AW,AH,'facing',float((s>0).mean()),flush=True)
    for p,spp in(('sun',12),('sky',40),('lamp',24)):
        if p=='lamp' and not lamps or p=='sun': continue
        light(p); link(p); c.samples=spp; bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'} if p!='sun' else {'DIRECT'}); z=np.empty(AW*AH*4,np.float32); im.pixels.foreach_get(z); np.save(f'{OUT}/wall_{p}.npy',z.reshape(AH,AW,4)[::-1,:,1].astype(np.float16)); print('WALL',p,round(time.time()-t0),flush=True)
    bpy.data.objects.remove(ob); c.use_denoising=True; c.use_adaptive_sampling=True
def bake_scans():
    """light on the scans: a small picture for each part, laid out as its photograph"""
    c.use_denoising=False; c.use_adaptive_sampling=False; meta={}
    for n,obs in mons.items():
        for j_,o0 in enumerate(obs):
            R_=1024 if n=='registan' else 512 if n!='temur' else 1024; ob=o0.copy(); ob.data=o0.data.copy(); sc.collection.objects.link(ob); hid(ob); notsun(ob); me=ob.data; m_=len(me.vertices); co0=np.empty(m_*3,np.float32); me.vertices.foreach_get('co',co0); nr=np.empty(m_*3,np.float32); me.vertices.foreach_get('normal',nr); me.vertices.foreach_set('co',co0+nr*.03); ul=me.uv_layers.active.data; uq=np.empty(len(ul)*2,np.float32); ul.foreach_get('uv',uq); uq=uq.reshape(-1,2); uq-=np.floor(np.median(uq,0)); ul.foreach_set('uv',uq.ravel()); me.materials.clear(); mt=mat('SC',(1,1,1),False); me.materials.append(mt); me.polygons.foreach_set('material_index',np.zeros(len(me.polygons),np.int32)); me.update()
            im=bpy.data.images.new('SL',R_,R_,alpha=True,float_buffer=True); im.colorspace_settings.name='Non-Color'; nt=mt.node_tree; tn=nt.nodes.new('ShaderNodeTexImage'); tn.image=im; nt.nodes.active=tn; bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active=ob; sc.render.bake.margin=6; sc.render.bake.use_clear=True; out=np.zeros((R_,R_,3),np.float16)
            for ch,(p_,spp) in enumerate((('sun',10),('sky',28),('lamp',20))):
                if p_=='lamp' and not lamps: continue
                light(p_); link(p_); c.samples=spp; bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'} if p_!='sun' else {'DIRECT'}); z=np.empty(R_*R_*4,np.float32); im.pixels.foreach_get(z); out[...,ch]=z.reshape(R_,R_,4)[::-1,:,1]
            np.save(f'{OUT}/scan_{n}_{j_}.npy',out); meta[f'{n}_{j_}']=[o0.name,float(o0.location[2])]; bpy.data.objects.remove(ob); bpy.data.images.remove(im); print('SCAN',n,j_,m_,round(time.time()-t0),flush=True)
    json.dump(meta,open(f'{OUT}/scans.json','w')); c.use_denoising=True; c.use_adaptive_sampling=True
def bake_new():
    """what the sky and all that stands in the sun throw on the rebuilt monuments"""
    c.use_denoising=False; c.use_adaptive_sampling=False; R_=2048
    for n in (WNEW or MM.NEW):
        wm=mat('NW'+n,(1,1,1),False); ob,D_=MM.add(W,n,wm,sc,light=True,norm=True); me=ob.data; m_=len(me.vertices); co0=np.empty(m_*3,np.float32); me.vertices.foreach_get('co',co0); N_=np.stack([D_['N'][:,0],-D_['N'][:,2],D_['N'][:,1]],1).astype(np.float32); me.vertices.foreach_set('co',co0+N_.ravel()*.03); me.update(); hid(ob); notsun(ob)
        im=bpy.data.images.new('NL',R_,R_,alpha=True,float_buffer=True); im.colorspace_settings.name='Non-Color'; nt=wm.node_tree; tn=nt.nodes.new('ShaderNodeTexImage'); tn.image=im; nt.nodes.active=tn; bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active=ob; sc.render.bake.margin=0; sc.render.bake.use_clear=True
        light('sky'); link('sky'); c.samples=int(os.environ.get('NSPP','40')); bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'}); z=np.empty(R_*R_*4,np.float32); im.pixels.foreach_get(z); np.save(f'{OUT}/new_{n}_sky.npy',z.reshape(R_,R_,4)[::-1,:,1].astype(np.float16)); bpy.data.objects.remove(ob); bpy.data.images.remove(im); print('NEW',n,m_,round(time.time()-t0),flush=True)
    c.use_denoising=True; c.use_adaptive_sampling=True
def bake_own():
    """the light on the underpasses and the station: sun, sky, their own lamps"""
    c.use_denoising=False; c.use_adaptive_sampling=False
    al=bpy.data.lights.new('own','AREA'); al.shape='RECTANGLE'; al.size=1.4; al.size_y=.22; al.energy=float(os.environ.get('OWNW','260')); ol=[]
    for r_ in OWN:
        al_=al
        if r_.get('night'): al_=al.copy(); al_.size=.7; al_.energy=170.
        for q in r_['lamps']: o=bpy.data.objects.new('ol',al_); o.location=(q[0],-q[2],q[1]-.03); sc.collection.objects.link(o); o.hide_render=True; ol.append(o)
    for r_ in OWN:
        if os.environ.get('OWNONLY') and r_['name'] not in os.environ['OWNONLY'].split(','): continue
        w_,h_=r_['size']; wm=mat('OB'+r_['name'],(1,1,1),False); ob=OM.add(sc,r_,lambda n,c_,l:wm,lift=.02); hid(ob); notsun(ob); me=ob.data; me.uv_layers['LIGHT'].active=True; me.uv_layers['LIGHT'].active_render=True
        im=bpy.data.images.new('OL',w_,h_,alpha=True,float_buffer=True); im.colorspace_settings.name='Non-Color'; nt=wm.node_tree; tn=nt.nodes.new('ShaderNodeTexImage'); tn.image=im; nt.nodes.active=tn; bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active=ob; sc.render.bake.margin=2; sc.render.bake.use_clear=True
        for p,spp in(('sun',24),('sky',160),('lamp',160)):
            light('sun' if p=='sun' else 'sky' if p=='sky' else 'lamp'); link('sky' if p=='sky' else p)
            if p!='sun': c.max_bounces=5; c.diffuse_bounces=4
            for o in ol: o.hide_render=p!='lamp'
            c.samples=spp; bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'} if p!='sun' else {'DIRECT'}); z=np.empty(w_*h_*4,np.float32); im.pixels.foreach_get(z); q=z.reshape(h_,w_,4)[::-1,:,1]; np.save(f"{OUT}/own_{r_['name']}_{p}.npy",q.astype(np.float16)); print('OWN',r_['name'],p,'mean',round(float(q.mean()),3),'max',round(float(q.max()),2),round(time.time()-t0),flush=True)
        for o in ol: o.hide_render=True
        bpy.data.objects.remove(ob); bpy.data.images.remove(im)
    c.use_denoising=True; c.use_adaptive_sampling=True
WNEW=[q for q in os.environ.get('NEWS','').split(',') if q]
os.makedirs(OUT,exist_ok=True); print('READY',round(time.time()-t0),flush=True)
GS=float(os.environ.get('GSTEP','.4'))
if 'probe' in WHAT:
    dg=bpy.context.evaluated_depsgraph_get()
    for x,z in ((-115,342),(-139,326),(-102,288),(-30,306),(-54,230)):
        o_=Vector((x,-z,60)); r=[]
        for _ in range(40):
            ok,loc,nn,fi,ob,mw=sc.ray_cast(dg,o_,Vector((0,0,-1)))
            if not ok: break
            r.append((ob.name,round(loc.z,2),round(nn.z,2))); o_=loc-Vector((0,0,.002))
        print('PROBE',x,z,[q for q in r if not q[0].endswith('_leaf')][:14],'leaves',sum(q[0].endswith('_leaf') for q in r),flush=True)
if 'own' in WHAT: bake_own()
if 'sun' in WHAT: top('g_sun','sun',GS,12,False)
if 'sky' in WHAT: top('g_sky','sky',GS*2,24,False)
if 'roof' in WHAT:
    top('r_sun','sun',.8,12,True); top('r_sky','sky',1.6,24,True)
if 'wall' in WHAT: bake_walls()
if 'new' in WHAT: bake_new()
if 'scan' in WHAT: bake_scans()
if 'lamp' in WHAT: top('g_lamp','lamp',GS*2,32,False)
print('BAKEDONE',round(time.time()-t0),flush=True)
