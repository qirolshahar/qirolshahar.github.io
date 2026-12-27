# the city in Blender: takes the meshes of city.py, the fronts, the trees and the scans, and makes a photograph
import bpy,sys,json,math,pickle,random,os
import numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; W,PKL,OUT=a[0],a[1],a[2]; CAMS=json.loads(a[3]); RX,RY,SPP=[int(v) for v in a[4].split('x')]; TH=int(a[5]) if len(a)>5 else 4
PH,FAC=W+'/ph',W+'/fac'; GT='/home/user/oyin/godot/assets/tex'
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; D=pickle.load(open(PKL,'rb'))
def lin(c): return tuple(v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4 for v in c)
class M:
    def __init__(s,n): s.m=bpy.data.materials.new(n); s.m.use_nodes=True; s.nt=s.m.node_tree; s.b=s.nt.nodes['Principled BSDF']; s.b.inputs['Specular IOR Level'].default_value=.3
    def n(s,t,**k):
        o=s.nt.nodes.new(t)
        for q,v in k.items(): setattr(o,q,v)
        return o
    def l(s,x,y): s.nt.links.new(x,y)
    def img(s,p,uv,scale=(1,1),data=False,rot=0):
        mp=s.n('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(scale[0],scale[1],1); mp.inputs['Rotation'].default_value=(0,0,rot); s.l(uv,mp.inputs[0]); t=s.n('ShaderNodeTexImage'); t.image=bpy.data.images.load(p,check_existing=True); 
        if data: t.image.colorspace_settings.name='Non-Color'
        s.l(mp.outputs[0],t.inputs[0]); return t.outputs[0]
    def mix(s,x,y,f,mode='MIX'):
        o=s.n('ShaderNodeMix',data_type='RGBA',blend_type=mode)
        for k,v in((0,f),(6,x),(7,y)):
            if hasattr(v,'node'): s.l(v,o.inputs[k])
            else: o.inputs[k].default_value=v if k==0 else (*v,1)
        return o.outputs[2]
    def noise(s,co,sc_,lo,hi,det=4):
        t=s.n('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=sc_; t.inputs['Detail'].default_value=det; s.l(co,t.inputs['Vector']); r=s.n('ShaderNodeMapRange'); r.inputs[1].default_value=.32; r.inputs[2].default_value=.68; r.inputs[3].default_value=lo; r.inputs[4].default_value=hi; s.l(t.outputs[0],r.inputs[0]); return r.outputs[0]
    def grey(s,f):
        c=s.n('ShaderNodeCombineColor'); [s.l(f,c.inputs[i]) for i in range(3)]; return c.outputs[0]
def surf(n,img,size,gain=(1,1,1),sat=1.0,rough=None,patch=.14,ns=1.0,metal=0,second=None,hexagonal=False):
    k=M(n); uv=k.n('ShaderNodeUVMap').outputs[0]; pos=k.n('ShaderNodeNewGeometry').outputs['Position']
    c=k.img(f'{PH}/{img}_c.jpg',uv,(1/size,1/size))
    if patch: c2=k.img(f'{PH}/{img}_c.jpg',uv,(1/size/1.37,1/size/1.37),rot=.9); c=k.mix(c,c2,k.noise(pos,.11,0,1,2)) if not hexagonal else c
    h=k.n('ShaderNodeHueSaturation'); h.inputs['Saturation'].default_value=sat; k.l(c,h.inputs['Color']); c=k.mix(h.outputs[0],gain,1.0,'MULTIPLY'); c=k.mix(c,k.grey(k.noise(pos,.07,1-patch,1+patch,6)),1.0,'MULTIPLY'); c=k.mix(c,k.grey(k.noise(pos,.9,1-patch*.5,1+patch*.4,5)),1.0,'MULTIPLY')
    if second: c=k.mix(c,second[0],k.noise(pos,second[1],0,second[2],6))
    k.l(c,k.b.inputs['Base Color']); nm=k.n('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value=ns; k.l(k.img(f'{PH}/{img}_n.jpg',uv,(1/size,1/size),True),nm.inputs['Color']); k.l(nm.outputs[0],k.b.inputs['Normal'])
    if rough is None and os.path.exists(f'{PH}/{img}_r.jpg'): k.l(k.img(f'{PH}/{img}_r.jpg',uv,(1/size,1/size),True),k.b.inputs['Roughness'])
    else: k.b.inputs['Roughness'].default_value=rough or .8
    k.b.inputs['Metallic'].default_value=metal; return k.m
MAT={'asphalt':surf('asphalt','asphalt_04',3.0,(.74,.725,.70),.35,ns=.8,patch=.16),'service':surf('service','asphalt_02',3.0,(.95,.94,.92),.5,patch=.18),'parking':surf('parking','asphalt_04',3.0,(.72,.71,.70),.35,patch=.15),
 'walk':surf('walk','concrete_pavers_03',2.2,(.95,.93,.92),.45,patch=.12,hexagonal=True),'ped':surf('ped','floor_pavement',2.4,(1.05,1.0,.95),.55,patch=.12,hexagonal=True),'green':surf('green','leafy_grass',2.6,(.40,.80,.28),1.1,rough=.9,patch=.26,second=((.095,.10,.045),.16,.22)),
 'asphalt2':surf('asphalt2','asphalt_02',3.4,(1.02,1.0,.97),.5,patch=.24,second=((.20,.17,.13),.13,.35)),'lane':surf('lane','gravel_concrete_03',2.6,(1.0,.97,.90),.5,rough=.9,patch=.22,second=((.24,.20,.15),.2,.5)),
 'yard':surf('yard','park_dirt',3.0,(1.15,1.12,1.05),.6,rough=.95,patch=.2),'kerb':surf('kerb','grey_plaster_02',2.0,(1.05,1.03,1.0),.3,patch=.1),
 'zinc':surf('zinc','corrugated_iron',2.0,(.62,.64,.66),.4,rough=.42,metal=.35,patch=.16,second=((.20,.115,.07),.35,.25)),'slate':surf('slate','asbestos_sheet_02',2.0,(.95,.95,.94),.4,patch=.2),'red':surf('red','box_profile_metal_sheet',2.0,(.75,.55,.5),.8,rough=.45,patch=.12),
 'flat':surf('flat','bitumen',3.0,(1.5,1.45,1.4),.4,patch=.2),'cope':surf('cope','grey_plaster_02',2.0,(1.1,1.08,1.04),.3)}
MAT['granite']=surf('granite','granite_tile_04',2.0,(1.05,1.02,1.0),.35,rough=.45,patch=.1,hexagonal=True); MAT['gdark']=surf('gdark','granite_tile_03',1.6,(.42,.42,.43),.35,rough=.36,patch=.12,hexagonal=True); MAT['gred']=surf('gred','granite_tile_03',1.8,(1.75,1.28,1.08),1.25,rough=.3,patch=.08,hexagonal=True); MAT['soil']=surf('soil','park_dirt',1.6,(.42,.36,.30),.8,rough=.95)
MAT['stone']=surf('stone','grey_plaster_02',2.0,(1.35,1.33,1.28),.25,patch=.1); ar=M('ariq'); ar.b.inputs['Base Color'].default_value=(.030,.034,.028,1); ar.b.inputs['Roughness'].default_value=.12; MAT['ariq']=ar.m
p=M('paint'); pos=p.n('ShaderNodeNewGeometry').outputs['Position']; p.b.inputs['Base Color'].default_value=(.62,.62,.60,1); f=p.noise(pos,7,0,1.6,8); tr=p.n('ShaderNodeBsdfTransparent'); mx=p.n('ShaderNodeMixShader'); cl=p.n('ShaderNodeClamp'); p.l(f,cl.inputs[0]); mm=p.n('ShaderNodeMath',operation='MULTIPLY_ADD'); mm.inputs[1].default_value=.35; mm.inputs[2].default_value=.60; p.l(cl.outputs[0],mm.inputs[0]); p.l(mm.outputs[0],mx.inputs[0]); p.l(tr.outputs[0],mx.inputs[1]); p.l(p.b.outputs[0],mx.inputs[2]); p.l(mx.outputs[0],p.nt.nodes['Material Output'].inputs[0]); MAT['paint']=p.m; ye=surf('yellow','asphalt_04',3.0,(5.2,3.4,.45),1.0,ns=.5,patch=.25,second=((.17,.165,.15),.9,.55)); MAT['yellow']=ye
p=M('track'); pos=p.n('ShaderNodeNewGeometry').outputs['Position']; p.b.inputs['Base Color'].default_value=(.058,.060,.064,1); p.b.inputs['Roughness'].default_value=.52; uv_=p.n('ShaderNodeUVMap').outputs[0]; sx=p.n('ShaderNodeSeparateXYZ'); p.l(uv_,sx.inputs[0]); m1=p.n('ShaderNodeMath'); m1.operation='MULTIPLY'; m1.inputs[1].default_value=math.pi/.72; p.l(sx.outputs[1],m1.inputs[0]); m2=p.n('ShaderNodeMath'); m2.operation='SINE'; p.l(m1.outputs[0],m2.inputs[0]); m3=p.n('ShaderNodeMath'); m3.operation='MULTIPLY'; p.l(m2.outputs[0],m3.inputs[0]); p.l(p.noise(pos,.35,.10,.62,4),m3.inputs[1]); tr=p.n('ShaderNodeBsdfTransparent'); mx=p.n('ShaderNodeMixShader'); p.l(m3.outputs[0],mx.inputs[0]); p.l(tr.outputs[0],mx.inputs[1]); p.l(p.b.outputs[0],mx.inputs[2]); p.l(mx.outputs[0],[q for q in p.m.node_tree.nodes if q.type=='OUTPUT_MATERIAL'][0].inputs[0]); MAT['track']=p.m
MAT['rbrick']=surf('rbrick','brick_wall_11',1.6,(1.45,1.22,.86),.8,patch=.18)
MAT['patch']=surf('patch','asphalt_04',2.4,(.50,.50,.50),.3,ns=1.0,patch=.12); MAT['patch2']=surf('patch2','asphalt_02',2.2,(1.12,1.08,1.0),.5,ns=1.0,patch=.15); MAT['hole']=surf('hole','metal_plate' if os.path.exists(PH+'/metal_plate_c.jpg') else 'granite_tile_03',.34,(.30,.28,.26),.4,rough=.45,metal=.5,patch=.1)
w=M('water'); w.b.inputs['Base Color'].default_value=(.03,.07,.075,1); w.b.inputs['Roughness'].default_value=.06; nz=w.n('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=2.2; w.l(w.n('ShaderNodeNewGeometry').outputs['Position'],nz.inputs['Vector']); bu=w.n('ShaderNodeBump'); bu.inputs['Strength'].default_value=.25; w.l(nz.outputs[0],bu.inputs['Height']); w.l(bu.outputs[0],w.b.inputs['Normal']); MAT['water']=w.m
def front(n,inst=False,side=False):
    k=M('w_'+n); uv=k.n('ShaderNodeUVMap').outputs[0]; pos=k.n('ShaderNodeNewGeometry').outputs['Position']; own=os.path.exists(f'{FAC}/{n}_c.png'); cp=f'{FAC}/{n}_c.png' if own else {'shop':f'{GT}/shops_c.jpg'}.get(n,f'{GT}/{n}_c.jpg')
    if not own and not os.path.exists(cp):
        print('no front',n); k.b.inputs['Base Color'].default_value=(.6,.55,.45,1); return k.m
    c=k.img(cp,uv); at=k.n('ShaderNodeAttribute',attribute_name='tint') if not inst else k.n('ShaderNodeObjectInfo'); c=k.mix(c,at.outputs['Color'],1.0,'MULTIPLY'); c=k.mix(c,k.grey(k.noise(pos,.35,.84,1.10,6)),1.0,'MULTIPLY')
    # rain and dust: streaks from above, dirt at the foot
    mp=k.n('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(.75,.75,.10); k.l(pos,mp.inputs[0]); c=k.mix(c,k.grey(k.noise(mp.outputs[0],1.0,.93,1.03,3)),1.0,'MULTIPLY'); g=None
    if n.startswith(('mah_','rus_','pub_','sac','shop','dom','mod_b')) and not n.endswith('plain') and n!='mah_up':      # dust thrown up at the foot of the wall
        sp=k.n('ShaderNodeSeparateXYZ'); k.l(uv,sp.inputs[0]); ad=k.n('ShaderNodeMath',operation='MULTIPLY_ADD'); ad.inputs[1].default_value=.16; ad.inputs[2].default_value=-.02; no=k.n('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=1.3; no.inputs['Detail'].default_value=6; k.l(pos,no.inputs['Vector']); k.l(no.outputs[0],ad.inputs[0]); su=k.n('ShaderNodeMath',operation='DIVIDE'); k.l(sp.outputs[1],su.inputs[0]); k.l(ad.outputs[0],su.inputs[1]); r=k.n('ShaderNodeMapRange'); r.inputs[1].default_value=0; r.inputs[2].default_value=2.2; r.inputs[3].default_value=.55; r.inputs[4].default_value=0; k.l(su.outputs[0],r.inputs[0]); c=k.mix(c,k.mix(c,(.60,.50,.38),1.0,'MULTIPLY'),r.outputs[0])
    if own and os.path.exists(f'{FAC}/{n}_g.png'):
        g=k.img(f'{FAC}/{n}_g.png',uv,data=True); r=k.n('ShaderNodeMapRange'); r.inputs[3].default_value=.86; r.inputs[4].default_value=.07; k.l(g,r.inputs[0]); k.l(r.outputs[0],k.b.inputs['Roughness']); c=k.mix(c,k.mix(c,(.30,.32,.34),1.0,'MULTIPLY'),g); s=k.n('ShaderNodeMapRange'); s.inputs[3].default_value=.25; s.inputs[4].default_value=.9; k.l(g,s.inputs[0]); k.l(s.outputs[0],k.b.inputs['Specular IOR Level'])
        if not side: nm=k.n('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value=1; k.l(k.img(f'{FAC}/{n}_n.png',uv,data=True),nm.inputs['Color']); k.l(nm.outputs[0],k.b.inputs['Normal'])
    else: k.b.inputs['Roughness'].default_value=.7
    k.l(c,k.b.inputs['Base Color']); return k.m
def mesh(n,v,uv,f,mat,tint=None):
    me=bpy.data.meshes.new(n); co=np.stack([v[:,0],-v[:,2],v[:,1]],1); me.vertices.add(len(co)); me.vertices.foreach_set('co',co.astype(np.float32).ravel()); nf=len(f); me.loops.add(nf*3); me.loops.foreach_set('vertex_index',f.astype(np.int32).ravel()); me.polygons.add(nf); me.polygons.foreach_set('loop_start',np.arange(nf,dtype=np.int32)*3); me.update(calc_edges=True); me.polygons.foreach_set('use_smooth',np.zeros(len(me.polygons),bool)); me.update(); u=me.uv_layers.new(); u.data.foreach_set('uv',uv[f.ravel()].astype(np.float32).ravel())
    if tint is not None: t=me.color_attributes.new('tint','FLOAT_COLOR','POINT'); c=np.ones((len(v),4),np.float32); c[:,:3]=np.vectorize(lambda q:q/12.92 if q<.04045 else ((q+.055)/1.055)**2.4)(np.clip(tint,0,1)); t.data.foreach_set('color',c.ravel())
    me.materials.append(mat); o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); return o
for g in('flat','roof'):
    for n,(v,uv,f) in D[g].items():
        if n!='cap': mesh(g+n,v,uv,f,MAT[n])
white=surf('eave','grey_plaster_02',2.0,(1.3,1.28,1.24),.2)
FM={}
# near the camera the walls on the street are real shapes, not pictures
WA=D['walls']; NEAR=np.zeros(len(WA)+1,bool); wm=np.stack([(WA[:,0]+WA[:,2])/2,(WA[:,1]+WA[:,3])/2],1)
for c_ in CAMS: NEAR[:-1]|=np.hypot(wm[:,0]-c_['at'][0],wm[:,1]-c_['at'][2])<220
FR3=np.load(W+'/out/fronts.npz'); F3={}; nu=0
def front3(t):
    if t in F3: return F3[t]
    p_,n_,u_,s_,f_=[FR3[f'{t}_0_{q}'] for q in 'pnusf']; me=bpy.data.meshes.new('u'+t); me.vertices.add(len(p_)); me.vertices.foreach_set('co',np.stack([p_[:,0],-p_[:,2],p_[:,1]],1).astype(np.float32).ravel()); nf=len(f_); me.loops.add(nf*3); me.loops.foreach_set('vertex_index',f_.ravel()); me.polygons.add(nf); me.polygons.foreach_set('loop_start',np.arange(nf,dtype=np.int32)*3); me.materials.append(front(t,True)); me.materials.append(front(t,True,True)); me.polygons.foreach_set('material_index',(s_[f_[:,0]]>.5).astype(np.int32)); me.update(calc_edges=True); me.polygons.foreach_set('use_smooth',np.zeros(len(me.polygons),bool)); me.update(); q=me.uv_layers.new(); q.data.foreach_set('uv',u_[f_.ravel()].astype(np.float32).ravel()); F3[t]=me; return me
def l3(c): return tuple(v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4 for v in c)
for t,ex,y,ez,dx,dz,sx,sy,wd,k0,k1,r_,g_,b_ in D.get('units',[]):
    if not NEAR[wd]: continue
    o=bpy.data.objects.new('u',front3(t)); o.location=(ex,-ez,y); o.rotation_euler=(0,0,math.atan2(-dz,dx)); o.scale=(sx,1,sy); o.color=(*l3((r_,g_,b_)),1); sc.collection.objects.link(o); nu+=1
print('SHAPED',nu)
for n,(v,uv,f,c) in list(D['wall'].items())+list(D.get('rel',{}).items()):
    if n in D.get('wst',{}) and len(D['wst'][n])*4==len(v):
        ok=~((D['wst'][n]>0)&NEAR[D['wid'][n][:,0]]); m_=len(ok); f=f[np.concatenate([ok,ok])]
        if not len(f): continue
    if n not in FM: FM[n]=white if n=='eave' else front('mah_plain' if n=='gable' else n)
    mesh('w'+n,v,uv,f,FM[n],c)
# domes
dm=M('dome'); dm.b.inputs['Base Color'].default_value=(.015,.16,.22,1); dm.b.inputs['Roughness'].default_value=.28; MAT['dome']=dm.m
for x,y,z,r in D['dome']:
    bpy.ops.mesh.primitive_cylinder_add(radius=r*.98,depth=r*.9,vertices=48,location=(x,-z,y+r*.4)); bpy.context.object.data.materials.append(MAT['cope'])
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,segments=48,ring_count=24,location=(x,-z,y+r*.8)); o=bpy.context.object; o.scale=(1,1,1.18); o.data.materials.append(dm.m); bpy.ops.object.shade_smooth()
for q in D.get('cap',[]):
    n=q['n']; A_=[q['rot']+2*math.pi*i/n for i in range(n)]; v=[(q['x']+r*math.cos(t),-(q['z']+r*math.sin(t)),q['y']+h) for r,h in q['prof'] for t in A_]; f=[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for k in range(len(q['prof'])-1) for i in range(n)]; me=bpy.data.meshes.new('cap'); me.from_pydata(v,[],f); o=bpy.data.objects.new('cap',me); cm=M('cap'); cm.b.inputs['Base Color'].default_value=(*q['col'],1); cm.b.inputs['Roughness'].default_value=.4; me.materials.append(cm.m); sc.collection.objects.link(o); [setattr(p_,'use_smooth',n>9) for p_ in me.polygons]
# trees
with bpy.data.libraries.load(W+'/out/trees.blend') as (src,dst): dst.collections=[c for c in src.collections if c.startswith('TREE_')]
T={c.name[5:]:c for c in dst.collections}; KD={0:['plane0','plane1','plane2'],1:['elm0','elm1'],2:['mul0','mul1'],3:['pop0'],4:['jun0'],5:['arch0','arch1','arch2'],6:['pine0','pine1'],7:['mul0','mul1']}
far=[Vector(c['at']) for c in CAMS]
for i,(x,y,z,k,s) in enumerate(D['trees']):
    n=KD[k][i%len(KD[k])]; o=bpy.data.objects.new('t',None); o.instance_type='COLLECTION'; o.instance_collection=T[n]; o.location=(x,-z,y-.05); o.rotation_euler=(0,0,(i*7%4)*1.5707963 if D['tyaw'][i] is None else D['tyaw'][i]); q=s*(1 if k!=0 else .82)*(.20 if k==7 else 1); o.scale=(q,q,q*(.92+.16*((i*37)%11)/11)*(.92 if k==7 else 1)); o.location.z-=.62 if k==7 else 0; sc.collection.objects.link(o)
def stand(ob,top):
    """the scan of the statue: its strip of paving goes, its plinth stands on the round of granite"""
    import bmesh
    me=ob.data; v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); r_=np.hypot(v[:,0]+94,v[:,1]+281); zp=float(np.median(v[r_>6.4,2])); bad=(v[:,2]<zp+.12)&(r_>5.0)|(r_>6.0)
    bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.verts[int(i_)] for i_ in np.flatnonzero(bad)],context='VERTS'); bm.to_mesh(me); bm.free(); print('STAND',round(zp,2),'out',int(bad.sum())); return top-zp-.03
sys.path.insert(0,W+'/py'); import monmesh as MM; MS_=MM.tmats(W); [MM.add(W,k,MS_,sc) for k in MM.NEW]
FT=json.load(open(W+'/out/fit.json')) if os.path.exists(W+'/out/fit.json') else {}
for n in [q for q in (a[6].split(',') if len(a)>6 else []) if q]:
    if n!='temur': continue
    with bpy.data.libraries.load(f'{W}/out/mon_{n}.blend') as (src,dst): dst.collections=[c for c in src.collections if c.endswith('_hi')]
    cx=np.array(FT[n]['cut']); import shapely
    PG=shapely.Polygon(cx).buffer(.6)
    for m_ in {m_ for ob in dst.collections[0].objects for m_ in ob.data.materials}:      # the pictures of the scans hold daylight already
        nt_=m_.node_tree; b_=nt_.nodes['Principled BSDF']; lk=b_.inputs['Base Color'].links
        if lk: src_=lk[0].from_socket; mx_=nt_.nodes.new('ShaderNodeMix'); mx_.data_type='RGBA'; mx_.blend_type='MULTIPLY'; mx_.inputs[0].default_value=1; mx_.inputs[7].default_value=(.60,.585,.55,1) if n!='temur' else (2.9,1.95,1.32,1); nt_.links.new(src_,mx_.inputs[6]); nt_.links.new(mx_.outputs[2],b_.inputs['Base Color'])
    for ob in list(dst.collections[0].objects):
        ob.location=(0,0,FT[n]['y0'] if n!='temur' else stand(ob,D['stand'])); sc.collection.objects.link(ob); me=ob.data; v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); out=~shapely.contains_xy(PG,v[:,0],-v[:,1])
        if out.any():
            import bmesh
            bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[bm.verts[int(i_)] for i_ in np.flatnonzero(out)],context='VERTS'); bm.to_mesh(me); bm.free()
# lamps, benches
def pm(n,col,rough=.45,metal=.3): k=M(n); k.b.inputs['Base Color'].default_value=(*col,1); k.b.inputs['Roughness'].default_value=rough; k.b.inputs['Metallic'].default_value=metal; return k.m
IR=pm('iron',(.022,.030,.026)); ST=pm('steelpole',(.42,.43,.43),.5,.5); WD=surf('bench','brown_planks_03',1.0,(1.0,.7,.45)); GLB=pm('globe',(.85,.83,.78),.25,0); CON=surf('pole','grey_plaster_02',2.0,(1.1,1.1,1.05),.2); WH=pm('lime',(.72,.72,.68),.9,0)
import bmesh
def lathe(prof,seg=14):
    bm=bmesh.new(); rs=[]
    for r_,z in prof: rs.append([bm.verts.new((r_*math.cos(2*math.pi*i/seg),r_*math.sin(2*math.pi*i/seg),z)) for i in range(seg)])
    for a_,b_ in zip(rs,rs[1:]):
        for i in range(seg): bm.faces.new((a_[i],a_[(i+1)%seg],b_[(i+1)%seg],b_[i]))
    return bm
def part(bm,mt,sm=True):
    me=bpy.data.meshes.new('p'); bm.normal_update(); bm.to_mesh(me); bm.free(); me.materials.append(mt); me.polygons.foreach_set('use_smooth',[sm]*len(me.polygons)); return me
def bx(bm,x0,x1,y0,y1,z0,z1):
    v=[bm.verts.new(p_) for p_ in((x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0),(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1))]
    for f_ in((0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)): bm.faces.new([v[i] for i in f_])
def coll(n,ps):
    c_=bpy.data.collections.new(n)
    for me in ps: c_.objects.link(bpy.data.objects.new(n,me))
    return c_
def tubep(bm,pts,r_,seg=8):
    prev=None
    for i,p_ in enumerate(pts):
        d=(Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(i-1,0)])).normalized(); u=d.orthogonal().normalized(); w_=d.cross(u); ring=[bm.verts.new(Vector(p_)+(u*math.cos(6.2832*k/seg)+w_*math.sin(6.2832*k/seg))*r_) for k in range(seg)]
        if prev: [bm.faces.new((prev[k],prev[(k+1)%seg],ring[(k+1)%seg],ring[k])) for k in range(seg)]
        prev=ring
a1=lathe([(.0,.0),(.20,.0),(.20,.10),(.13,.16),(.11,.55),(.14,.60),(.09,.70),(.055,1.0),(.048,3.1),(.08,3.15),(.05,3.22),(.05,3.5),(.10,3.56),(.13,3.62)]); 
for s_ in(-1,1): tubep(a1,[(0,0,3.15),(s_*.22,0,3.05),(s_*.42,0,3.12),(s_*.52,0,3.32)],.022)
g1=lathe([(.02,3.60),(.13,3.66),(.185,3.80),(.19,3.90),(.14,4.03),(.05,4.09),(.0,4.10)],18); g2=lathe([(.02,3.32),(.10,3.36),(.145,3.48),(.12,3.60),(.04,3.66),(0,3.67)],16)
for v in g2.verts: v.co.x+=.52
g3=lathe([(.02,3.32),(.10,3.36),(.145,3.48),(.12,3.60),(.04,3.66),(0,3.67)],16)
for v in g3.verts: v.co.x-=.52
r1=lathe([(.0,0),(.22,0),(.22,.05),(.11,.08),(.105,1.2),(.075,8.6),(.06,8.8)]); tubep(r1,[(0,0,8.7),(.35,0,9.15),(1.1,0,9.4),(2.1,0,9.5)],.035); r2=bmesh.new(); bx(r2,1.9,2.6,-.14,.14,9.42,9.53); r3=bmesh.new(); bx(r3,1.95,2.55,-.11,.11,9.405,9.42)
s1=lathe([(.0,0),(.15,0),(.09,7.6),(.0,7.6)],8); tubep(s1,[(0,0,7.0),(.6,0,7.3),(1.0,0,7.3)],.02); s2=bmesh.new(); bx(s2,.9,1.35,-.09,.09,7.24,7.32)
b1=bmesh.new(); [bx(b1,-.22+i*.11,-.13+i*.11,-.95,.95,.43,.47) for i in range(5)]; [bx(b1,-.31-i*.03,-.27-i*.03,-.95,.95,.56+i*.13,.66+i*.13) for i in range(3)]
b2=bmesh.new(); 
for y_ in(-.8,.8): bx(b2,-.27,.33,y_-.03,y_+.03,.38,.43); bx(b2,-.25,-.20,y_-.03,y_+.03,0,.4); bx(b2,.26,.31,y_-.03,y_+.03,0,.4); tubep(b2,[(-.24,y_,.4),(-.33,y_,.7),(-.42,y_,.98)],.025); tubep(b2,[(-.33,y_,.68),(.0,y_,.70),(.32,y_,.64),(.30,y_,.42)],.02)
PR={'park':coll('lp',[part(a1,IR),part(g1,GLB),part(g2,GLB),part(g3,GLB)]),'road':coll('lr',[part(r1,ST),part(r2,ST,False),part(r3,GLB,False)]),'small':coll('ls',[part(s1,CON),part(s2,ST,False)]),'bench':coll('be',[part(b1,WD,False),part(b2,IR)])}
def put(c_,x,y,z,yaw,s_=1):
    o=bpy.data.objects.new('i',None); o.instance_type='COLLECTION'; o.instance_collection=c_; o.location=(x,-z,y); o.rotation_euler=(0,0,-yaw); o.scale=(s_,)*3; sc.collection.objects.link(o)
# the boulevard's iron fence with the stone lips of the ditch, the stone bowls, the tall lamps of the square, the traffic lights
fe=bmesh.new(); bx(fe,-1.03,-.97,-.03,.03,0,1.22); bx(fe,-1.05,-.95,-.05,.05,1.22,1.28); bx(fe,-1,1,-.02,.02,.12,.16); bx(fe,-1,1,-.02,.02,.98,1.01); bx(fe,-1,1,-.022,.022,1.10,1.14)
for i in range(1,16): bx(fe,-1+i*.125-.008,-1+i*.125+.008,-.008,.008,.12,1.10)
for i in range(4): tubep(fe,[(-.75+i*.5+.105*math.cos(t),0,1.055+.04*math.sin(t)) for t in [6.2832*k/8 for k in range(9)]],.006,4)
fs=bmesh.new(); bx(fs,-1,1,-.09,.09,-.1,.10)
for x_ in(-.5,.5):
    pr=[(-.24,-.12),(.24,-.12),(.24,.26),(.17,.38),(.0,.43),(-.17,.38),(-.24,.26)]; f0=[fs.verts.new((x_+u_,.50+.10*(v_>.2),v_)) for u_,v_ in pr]; f1=[fs.verts.new((x_+u_,.58+.10*(v_>.2),v_)) for u_,v_ in pr]; fs.faces.new(f0); fs.faces.new(f1[::-1]); [fs.faces.new((f0[i],f1[i],f1[(i+1)%7],f0[(i+1)%7])) for i in range(7)]
bo=lathe([(0,0),(.30,0),(.30,.08),(.15,.14),(.12,.30),(.20,.36),(.46,.52),(.56,.72),(.58,.80),(.52,.80),(.48,.72),(0,.70)],20)
WHP=pm('whitepole',(.74,.74,.71),.4,.1); LED=pm('led',(.02,.02,.02),.35,0)
mu=lathe([(0,0),(.26,0),(.26,.3),(.15,.42),(.10,.6),(.075,8.6),(.12,8.7),(.12,8.95),(.03,9.1),(0,9.1)]); mg=bmesh.new()
for i in range(6):
    c__,s__=math.cos(6.2832*i/6),math.sin(6.2832*i/6); tubep(mu,[(c__*q_,s__*q_,z_) for q_,z_ in((.08,8.5),(.35,8.95),(.75,9.15),(1.15,9.10))],.03,6)
    gg=lathe([(0,-.05),(.12,-.04),(.20,.02),(.17,.08),(0,.11)],12)
    for v in gg.verts: v.co.x+=c__*1.32; v.co.y+=s__*1.32; v.co.z+=9.08
    tm=bpy.data.meshes.new('t'); gg.to_mesh(tm); mg.from_mesh(tm); gg.free()
PR.update({'fence':coll('fc',[part(fe,IR,False),part(fs,CON,False)]),'bowl':coll('bw',[part(bo,CON)]),'multi':coll('mu',[part(mu,WHP),part(mg,GLB)])})
def glow(n,c_,k_): m_=M(n); m_.b.inputs['Base Color'].default_value=(*c_,1); m_.b.inputs['Emission Color'].default_value=(*c_,1); m_.b.inputs['Emission Strength'].default_value=k_; return m_.m
GRL=glow('green_l',(.02,.95,.42),9.0); DKL=pm('dark_l',(.05,.012,.01),.3,0)
def signal(L_):
    k_=f'sg{L_:.1f}'
    if k_ in PR: return PR[k_]
    pp=lathe([(0,0),(.16,0),(.16,.2),(.085,.26),(.07,6.1),(0,6.15)]); tubep(pp,[(0,0,5.75),(0,L_*.5,5.95),(0,L_,6.0)],.045,8); bk=bmesh.new(); gr=bmesh.new(); dk=bmesh.new()
    for y_,z_ in((L_-.2,5.35),(L_*.45,5.32),(-.02,2.55)):
        bx(bk,-.36,-.12,y_-.17,y_+.17,z_,z_+.98)
        for i,g_ in enumerate((gr,dk,dk)):
            zc=z_+.18+i*.31; g_.faces.new([g_.verts.new((-.375,y_-.115*math.cos(6.2832*k/14),zc+.115*math.sin(6.2832*k/14))) for k in range(14)]); bx(bk,-.50,-.36,y_-.13,y_+.13,zc+.115,zc+.135)
    PR[k_]=coll(k_,[part(pp,ST),part(bk,LED,False),part(gr,GRL,False),part(dk,DKL,False)]); return PR[k_]
def garch(w_):      # an arch of lattice over the street, hung with strings of lamps
    k_=f'ga{w_:.0f}'
    if k_ in PR: return PR[k_]
    b_=bmesh.new(); g_=bmesh.new(); Rg=__import__('random').Random(3)
    for s_ in(-1,1):
        for o_ in(-.22,.22): bx(b_,o_-.045,o_+.045,s_*w_-.045,s_*w_+.045,0,7.5)
        for i in range(15): bx(b_,-.22,.22,s_*w_-.02,s_*w_+.02,.4+i*.48,.44+i*.48)
    for z_ in(6.35,7.5):
        for o_ in(-.22,.22): bx(b_,o_-.035,o_+.035,-w_,w_,z_-.035,z_+.035)
    n_=int(w_*2/.42)
    for i in range(n_+1):
        y_=-w_+i*2*w_/n_
        for o_ in(-.22,.22): bx(b_,o_-.014,o_+.014,y_-.014,y_+.014,6.35,7.5)
        if i%2==0: bx(b_,-.22,.22,y_-.012,y_+.012,6.34,6.37); bx(b_,-.22,.22,y_-.012,y_+.012,7.48,7.51)
    for i in range(int(w_*2/.21)):
        y_=-w_+.1+i*.21; h_=Rg.uniform(.25,.95); bx(g_,-.226,-.214,y_-.006,y_+.006,6.35-h_,6.35)
        for j in range(int(h_/.12)): bx(g_,-.236,-.204,y_-.016,y_+.016,6.30-j*.12-.016,6.30-j*.12+.016)
    PR[k_]=coll(k_,[part(b_,WHP,False),part(g_,GLB,False)]); return PR[k_]
SA=M('signs'); uv_=SA.n('ShaderNodeUVMap').outputs[0]; it=SA.n('ShaderNodeTexImage'); it.image=bpy.data.images.load(W+'/game/tex/signs.png'); it.extension='CLIP'; SA.l(uv_,it.inputs[0]); SA.l(it.outputs[0],SA.b.inputs['Base Color']); SA.l(it.outputs[1],SA.b.inputs['Alpha']); SA.b.inputs['Roughness'].default_value=.35
def face(y0,y1,z0,z1,u0,v0,u1,v1,x=-.045):      # looks at those who come towards it
    me=bpy.data.meshes.new('sf'); me.from_pydata([(x,y1,z0),(x,y0,z0),(x,y0,z1),(x,y1,z1)],[],[(0,1,2,3)]); q=me.uv_layers.new(); [setattr(q.data[i],'uv',t) for i,t in enumerate(((u0,1-v1),(u1,1-v1),(u1,1-v0),(u0,1-v0)))]; me.materials.append(SA.m); return me
def signp(k):
    if ('s',k) not in PR: pl=lathe([(0,0),(.032,0),(.032,2.98),(0,3.0)],8); u,v=(k%8)/8,(k//8)/4; PR[('s',k)]=coll(f'sg_{k}',[part(pl,ST),face(-.35,.35,2.30,3.00,u,v,u+1/8,v+1/4)])
    return PR[('s',k)]
def boardp(row):
    k=('b',)+tuple(row)
    if k not in PR:
        pl=bmesh.new(); [bx(pl,-.05,.05,y_-.05,y_+.05,0,4.55) for y_ in(-1.1,1.1)]; bx(pl,-.03,.0,-1.52,1.52,2.70,4.52); PR[k]=coll('bd'+'_'.join(map(str,row)),[part(pl,ST,False)]+[face(-1.5,1.5,4.50-(i+1)*.59,4.50-i*.59,(c_%4)/4,.5+(c_//4)/8,(c_%4)/4+1/4,.5+(c_//4)/8+1/8,-.055) for i,c_ in enumerate(row)])
    return PR[k]
for x,y,z,yaw,k in D.get('sign',[]): put(signp(k),x,y,z,yaw)
for x,y,z,yaw,*row in D.get('board',[]): put(boardp(row),x,y,z,yaw)
ra=bmesh.new(); [bx(ra,x_-.03,x_+.03,-.03,.03,0,.95) for x_ in(-1,)]; bx(ra,-1,1,-.02,.02,.80,.84); bx(ra,-1,1,-.02,.02,.14,.17); [bx(ra,-1+i*.182-.009,-1+i*.182+.009,-.009,.009,.14,.82) for i in range(1,11)]; PR['rail']=coll('ra',[part(ra,IR,False)])
for x,y,z,yaw in D.get('rail',[]): put(PR['rail'],x,y,z,yaw)
sh=bmesh.new(); [bx(sh,x_-.04,x_+.04,y_-.04,y_+.04,0,2.45) for x_ in(-1.9,1.9) for y_ in(.55,)]; bx(sh,-2.2,2.2,-.75,.75,2.45,2.56); sg_=bmesh.new(); bx(sg_,-1.86,1.86,.54,.56,.35,2.2); sb=bmesh.new(); bx(sb,-1.4,1.4,.05,.45,.42,.48); [bx(sb,x_-.03,x_+.03,.1,.4,0,.42) for x_ in(-1.1,1.1)]
PG_=pm('pglass',(.55,.66,.66),.06,.0); PG_.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value=.35; PR['stop']=coll('st',[part(sh,LED,False),part(sg_,PG_,False),part(sb,WD,False)])
for q_ in D.get('stops',[]): put(PR['stop'],q_[0],q_[1],q_[2],q_[3])
for x,y,z,yaw,w_ in D.get('garch',[]): put(garch(w_),x,y,z,yaw)
for x,y,z,yaw,L_,_,_ in D.get('sig',[]): put(signal(round(L_*2)/2),x,y,z,yaw)
for x,y,z,yaw,bs_ in D.get('fence',[]): put(PR['fence'],x,y,z,yaw+(0 if bs_>0 else math.pi))
for x,y,z in D.get('bowl',[]): put(PR['bowl'],x,y,z,0)
for x,y,z,yaw,k in D['lamps']: put(PR[k],x,y,z,yaw)
def rods(n,L_,mt,rad,sag=0.0,off=((0,0),)):
    cu=bpy.data.curves.new(n,'CURVE'); cu.dimensions='3D'; cu.bevel_depth=rad; cu.bevel_resolution=1
    for x0,y0,z0,x1,y1,z1 in L_:
        d=math.hypot(x1-x0,z1-z0) or 1; px,pz=-(z1-z0)/d,(x1-x0)/d
        for o_,h_ in off:
            m_=9 if sag else 2; sp=cu.splines.new('POLY'); sp.points.add(m_-1)
            for i_ in range(m_): t_=i_/(m_-1); sp.points[i_].co=(x0+(x1-x0)*t_+px*o_,-(z0+(z1-z0)*t_+pz*o_),y0+(y1-y0)*t_+h_-sag*d*4*t_*(1-t_),1)
    cu.materials.append(mt); sc.collection.objects.link(bpy.data.objects.new(n,cu))
# (the pipes are part of the shaped fronts)
if D.get('wires'): rods('wires',[(*a_,*b_) for a_,b_ in D['wires']],pm('wire',(.02,.02,.02),.6,0),.011,.022,((-.35,.15),(0,.25),(.35,.15)))
for x,y,z,yaw in D['bench']: put(PR['bench'],x,y,z,yaw)
# the jets of the fountain and the bed of flowers
if D.get('jets'):
    fo=M('foam'); fo.b.inputs['Base Color'].default_value=(.86,.90,.93,1); fo.b.inputs['Roughness'].default_value=.18; tr_=fo.n('ShaderNodeBsdfTransparent'); mx_=fo.n('ShaderNodeMixShader'); mx_.inputs[0].default_value=.62; fo.l(tr_.outputs[0],mx_.inputs[1]); fo.l(fo.b.outputs[0],mx_.inputs[2]); fo.l(mx_.outputs[0],fo.nt.nodes['Material Output'].inputs[0]); rj=np.random.default_rng(2)
    for x,y,z in D['jets']:
        bm=bmesh.new(); n=900; t=rj.uniform(0,1,n); up=rj.random(n)<.45
        for i_ in range(n):
            a_=rj.uniform(0,6.283); h_=(1.02*(1-(1-t[i_])**2)) if up[i_] else 1.05*(1-t[i_]**2)+.0; r_=(.018+.05*t[i_]) if up[i_] else .05+.20*t[i_]**.8; r_*=rj.uniform(.3,1.15); s_=rj.uniform(.006,.020)*(1.3 if not up[i_] else 1); c_=(math.cos(a_)*r_,math.sin(a_)*r_,h_+rj.normal(0,.03)); v_=[bm.verts.new((c_[0]+dx*s_,c_[1]+dy*s_,c_[2]+dz*s_*1.8)) for dx,dy,dz in((1,0,0),(-.5,.87,0),(-.5,-.87,0),(0,0,1),(0,0,-1))]
            for q_ in((0,1,3),(1,2,3),(2,0,3),(1,0,4),(2,1,4),(0,2,4)): bm.faces.new([v_[k_] for k_ in q_])
        o=bpy.data.objects.new('jet',part(bm,fo.m)); o.location=(x,-z,y); sc.collection.objects.link(o)
if D.get('flow'):
    PCOL=[[(.62,.018,.012),(.70,.05,.02)],[(.80,.79,.74),(.74,.72,.66)],[(.70,.16,.36),(.62,.10,.28)],[(.80,.42,.03),(.86,.55,.06)]]; gl=pm('fleaf',(.035,.085,.016),.5,0); FLC=[]
    for kd in range(4):
        for vr in range(2):
            bm=bmesh.new(); bg_=bmesh.new(); rf=random.Random(kd*7+vr)
            for _ in range(26):
                a_=rf.uniform(0,6.283); r_=rf.uniform(.0,.17); h_=rf.uniform(.03,.17); c_=Vector((math.cos(a_)*r_,math.sin(a_)*r_,h_)); d_=Vector((math.cos(a_)*.8,math.sin(a_)*.8,.6+rf.random())).normalized(); w_=d_.cross(Vector((0,0,1))).normalized(); l_=rf.uniform(.05,.09); bg_.faces.new([bg_.verts.new(c_),bg_.verts.new(c_+d_*l_*.5+w_*l_*.28),bg_.verts.new(c_+d_*l_),bg_.verts.new(c_+d_*l_*.5-w_*l_*.28)])
            for _ in range(11):
                a_=rf.uniform(0,6.283); r_=rf.uniform(0,.16); c_=Vector((math.cos(a_)*r_,math.sin(a_)*r_,.17+rf.uniform(0,.06))); N_=Vector((rf.gauss(0,.35),rf.gauss(0,.35),1)).normalized(); U_=N_.orthogonal().normalized(); W_=N_.cross(U_); rr=rf.uniform(.026,.036); ctr=bm.verts.new(c_)
                for k_ in range(5):
                    q_=6.283*k_/5; f_=lambda an,rad,lift:bm.verts.new(c_+(U_*math.cos(an)+W_*math.sin(an))*rad+N_*lift); bm.faces.new([ctr,f_(q_-.5,rr*.8,.004),f_(q_,rr*1.15,.012),f_(q_+.5,rr*.8,.004)])
            FLC.append(coll(f'fl{kd}{vr}',[part(bm,pm(f'petal{kd}{vr}',PCOL[kd][vr],.55,0),False),part(bg_,gl,False)]))
    for i_,(x,y,z,kd,s_,yw) in enumerate(D['flow']+[(x_+.25*math.cos(k_*1.05)*(k_>0),y_+.74,z_+.25*math.sin(k_*1.05)*(k_>0),(k_+j_)%3,1.5,k_) for j_,(x_,y_,z_) in enumerate(D.get('bowl',[])) for k_ in range(7)]): o=bpy.data.objects.new('f',None); o.instance_type='COLLECTION'; o.instance_collection=FLC[kd*2+i_%2]; o.location=(x,-z,y-.05); o.rotation_euler=(0,0,yw); o.scale=(s_,)*3; sc.collection.objects.link(o)
# cars of the game, most of them white as in the real streets
sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/bl/ad'); import lib
R5=random.Random(4); eyes=[(c['at'][0],c['at'][2]) for c in CAMS]; WB={}; MC={}
def body(m,col):
    k=(m.name,col)
    if k not in WB:
        n=m.copy(); b=lib.bsdf(n); [n.node_tree.links.remove(l_) for l_ in list(b.inputs['Base Color'].links)]; b.inputs['Base Color'].default_value=(*col,1); b.inputs['Metallic'].default_value=.0 if col[0]>.5 else .35; [n.node_tree.links.remove(l_) for q_ in('Metallic','Roughness') for l_ in list(b.inputs[q_].links)]; b.inputs['Roughness'].default_value=max(.34,b.inputs['Roughness'].default_value); WB[k]=n
    return WB[k]
for x,y,z,yaw,mv in D['cars']:
    if min(math.hypot(x-e[0],z-e[1]) for e in eyes)>190: continue
    n=R5.choice(['cobalt','cobalt','cobalt','gentra','gentra','gentra','nexia','nexia','malibu','tracker']); q=lib.Car(n).still(x,-z,-yaw); q.root.location.z=y+.005; col=R5.choice([(.80,.80,.79)]*7+[(.05,.05,.055),(.36,.37,.38),(.36,.37,.38)])
    for o in q.obs:
        if any(m_ and m_.name.lower().startswith(('body','paint')) for m_ in o.data.materials):
            k_=(o.data.name,col)
            if k_ not in MC:
                c_=o.data.copy(); MC[k_]=c_
                for i_,m_ in enumerate(c_.materials):
                    if m_ and m_.name.lower().startswith(('body','paint')): c_.materials[i_]=body(m_,col)
            o.data=MC[k_]
for g_ in bpy.data.node_groups:
    if g_.name.startswith(('HEAD_','TAIL_')): g_.nodes['V'].outputs[0].default_value=.02
# far away: the hills south of the city
v=[];f=[]; R6=np.random.default_rng(3); n=360; ph=R6.uniform(0,6.28,8)
for i in range(n+1):
    t=2*math.pi*i/n; h=sum(math.sin(t*(3+j*4.7)+ph[j])/(1+j) for j in range(8)); so=max(0,-math.cos(t))**.7; e=60+so*(330+95*h); v+=[(9000*math.sin(t),9000*math.cos(t),-300),(9000*math.sin(t),9000*math.cos(t),e)]
f=[(2*i,2*i+2,2*i+3,2*i+1) for i in range(n)]; me=bpy.data.meshes.new('hills'); me.from_pydata(v,[],f); hm=M('hills'); hm.b.inputs['Base Color'].default_value=(.20,.17,.13,1); hm.b.inputs['Roughness'].default_value=1; me.materials.append(hm.m); sc.collection.objects.link(bpy.data.objects.new('hills',me))
bpy.ops.mesh.primitive_plane_add(size=19000,location=(0,0,-75)); bpy.context.object.data.materials.append(MAT['yard'])
# light: a clear late afternoon, the sun in the south-west
wo=bpy.data.worlds.new('w'); sc.world=wo; wo.use_nodes=True; nt=wo.node_tree; sk=nt.nodes.new('ShaderNodeTexSky')
AZ,EL=math.radians(118),math.radians(39)
try: sk.sky_type='MULTIPLE_SCATTERING'
except Exception: pass
sk.sun_disc=False; sk.sun_elevation=EL; sk.sun_rotation=AZ
for q,v in(('altitude',700),('air_density',1.0),('aerosol_density',.7),('dust_density',.7),('ozone_density',1.2)):
    if hasattr(sk,q): setattr(sk,q,v)
hs_=nt.nodes.new('ShaderNodeHueSaturation'); hs_.inputs['Saturation'].default_value=.80; nt.links.new(sk.outputs[0],hs_.inputs['Color']); nt.links.new(hs_.outputs[0],nt.nodes['Background'].inputs[0]); nt.nodes['Background'].inputs[1].default_value=.13
sd=Vector((math.sin(AZ)*math.cos(EL),math.cos(AZ)*math.cos(EL),math.sin(EL))); l=bpy.data.lights.new('sun','SUN'); l.energy=4.6; l.angle=.009; l.color=(1.0,.83,.64); o=bpy.data.objects.new('sun',l); sc.collection.objects.link(o); o.rotation_euler=(-sd).to_track_quat('-Z','Y').to_euler()
sc.render.engine='CYCLES'; c=sc.cycles; c.samples=SPP; c.use_denoising=True; c.max_bounces=6; c.diffuse_bounces=3; c.glossy_bounces=2; c.transmission_bounces=2; c.transparent_max_bounces=8; c.use_adaptive_sampling=True; c.adaptive_threshold=.03; sc.render.threads_mode='FIXED'; sc.render.threads=TH; sc.render.resolution_x=RX; sc.render.resolution_y=RY; sc.render.use_persistent_data=False; sc.render.use_simplify=True; c.texture_limit_render='2048' if len(a)>6 and a[6] else '1024'
try: sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'
except Exception as e: print(e)
sc.view_settings.exposure=.85; sc.render.image_settings.file_format='JPEG'; sc.render.image_settings.quality=93
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; cam.clip_end=20000
hz=M('haze'); cd=hz.n('ShaderNodeCameraData'); m1=hz.n('ShaderNodeMath',operation='MULTIPLY'); m1.inputs[1].default_value=-1/2600; hz.l(cd.outputs['View Distance'],m1.inputs[0]); m2=hz.n('ShaderNodeMath',operation='EXPONENT'); hz.l(m1.outputs[0],m2.inputs[0]); m3=hz.n('ShaderNodeMath',operation='SUBTRACT'); m3.inputs[0].default_value=1; hz.l(m2.outputs[0],m3.inputs[1]); em=hz.n('ShaderNodeEmission'); hz.l(m3.outputs[0],em.inputs[0]); hz.l(em.outputs[0],hz.nt.nodes['Material Output'].inputs[0]); HZ=hz.m
sys.path.insert(0,W+'/py'); import ownmesh as OM
_ow={}
def ownmat(n,c,l):
    if n in _ow: return _ow[n]
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=.12 if l==106 else .3 if l in(100,105,13) else .75
    if l==102: b.inputs['Emission Color'].default_value=(1,.95,.86,1); b.inputs['Emission Strength'].default_value=30
    _ow[n]=m; return m
for r_ in OM.load(W): OM.add(sc,r_,ownmat)
G=json.load(open(W+'/out/layout2.json'))['land']; H=np.array(G['h'])
def gh(x,z): return float(H[int(round((z-G['z0'])/G['step'])),int(round((x-G['x0'])/G['step']))])
for q in CAMS:
    (x,y,z),(tx,ty,tz)=q['at'],q['to']; p=Vector((x,-z,y+gh(x,z))); t=Vector((tx,-tz,ty+gh(tx,tz))); co.location=p; co.rotation_euler=(t-p).to_track_quat('-Z','Y').to_euler(); cam.lens=q.get('lens',28); sc.view_settings.exposure=q.get('ev',.85); sc.render.filepath=f"{OUT}_{q['n']}.jpg"; bpy.ops.render.render(write_still=True)
    # how far every point is -> the haze of the air
    vl=sc.view_layers[0]; vl.material_override=HZ; sv=(sc.cycles.samples,sc.view_settings.view_transform,sc.view_settings.look,sc.view_settings.exposure); sc.cycles.samples=6; sc.cycles.use_denoising=False; sc.view_settings.view_transform='Raw'; sc.view_settings.exposure=0; wo.node_tree.nodes['Background'].inputs[1].default_value,ws=0,wo.node_tree.nodes['Background'].inputs[1].default_value; sc.render.filepath=f"{OUT}_{q['n']}_z.jpg"; bpy.ops.render.render(write_still=True)
    vl.material_override=None; sc.cycles.samples=sv[0]; sc.view_settings.view_transform=sv[1]; sc.view_settings.look=sv[2]; sc.view_settings.exposure=sv[3]; sc.cycles.use_denoising=True; wo.node_tree.nodes['Background'].inputs[1].default_value=ws; print('SHOT',q['n'],flush=True)
