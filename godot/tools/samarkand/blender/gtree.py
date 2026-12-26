# the trees for the game: a light real shape near by (limbs + cards with photographed twigs), its light worked out from the leaves of the real one
# usage: gtree.py -- W OUT what   (what: mesh, twig, far)
import bpy,sys,os,math,json,time,random
import numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; W,OUT,WHAT=a[:3]; SEL=a[3].split(',') if len(a)>3 else None; t0=time.time()
SUN=np.array([.6862,-.3649,.6293])      # Blender's axes: x east, y north, z up
KIND={'plane0':'plane','plane1':'plane','plane2':'plane','arch0':'plane','arch1':'plane','arch2':'plane','elm0':'elm','elm1':'elm','mul0':'mul','mul1':'mul','pop0':'pop','jun0':'jun','pine0':'pine','pine1':'pine'}
CARD={'plane':(3.0,300),'elm':(1.9,250),'mul':(1.7,190),'pop':(1.45,240),'pine':(1.7,270),'jun':(.95,120)}      # how large a card, how many
src=open(W+'/py/trees.py').read(); body=src[:src.index('sp=[(48,68)')]; tail=src[src.index('sp=[(48,68)'):src.index('# juniper')]
if WHAT=='mesh':
    # the same growth, drawn with few sides; the smallest twigs are in the cards
    body=body.replace("tube(pts,rad,(14,9,6,4,3)[min(lev,4)])","tube(pts if lev==0 else pts[::2]+([pts[-1]] if len(pts)%2==0 else []),rad if lev==0 else rad[::2]+([rad[-1]] if len(rad)%2==0 else []),(9,6,4,0,0)[min(lev,4)])").replace("tube(pts,rad,10)","tube(pts[::2]+([pts[-1]] if len(pts)%2==0 else []),rad[::2]+([rad[-1]] if len(rad)%2==0 else []),7)").replace("tube(pts,rad,16)","tube(pts,rad,10)").replace("        nonlocal nv\n","        nonlocal nv\n        if seg==0 or rad[0]<(.045 if H>15 else .03): return\n")
    assert body.count("(9,6,4,0,0)")==1 and body.count("if seg==0")==1
    keep={}; sys.argv=['x','--',W+'/ph','none']; g={}; exec(compile(body,'trees',"exec"),g); real=g['grow']
    exec(compile(tail,'trees2','exec'),g)
    for c in bpy.data.collections:
        if c.name.startswith('TREE_'): keep[c.name[5:]]=c
    # the juniper's cone
    j={}; exec(compile(src[src.index("ML['jun']"):src.index('bpy.ops.wm.save_as_mainfile')],'trees3','exec'),{**g}); keep['jun0']=bpy.data.collections['TREE_jun0']
    BINF=open(OUT+'/trees.bin','wb'); TAB={}
    def put(x): x=np.ascontiguousarray(x); o=BINF.tell(); BINF.write(x.tobytes()); return [o,x.nbytes]
    for n,c in keep.items():
        kd=KIND[n]; wood=[o for o in c.objects if o.name.endswith('_wood')][0].data; leaf=[o for o in c.objects if o.name.endswith('_leaf')][0].data
        nl=len(leaf.polygons); k=len(leaf.vertices)//nl; P=np.empty(len(leaf.vertices)*3,np.float32); leaf.vertices.foreach_get('co',P); P=P.reshape(nl,k,3).astype(float); C=P.mean(1); area=float(np.mean([p.area for p in list(leaf.polygons)[:400]])); rs=np.random.default_rng(5)
        # how thick the leaves stand: a grid of cells
        h=.7 if kd!='jun' else .3; lo=C.min(0)-2*h; sh=np.ceil((C.max(0)-lo)/h).astype(int)+3; ix=((C-lo)/h).astype(int); den=np.zeros(sh,np.float32); np.add.at(den,tuple(ix.T),area*.5/h**3)
        from scipy import ndimage as nd
        den=nd.gaussian_filter(den,.7)
        def through(p,d,L_=26.0,first=.35):
            """what part of a ray gets from p to the open along d"""
            m=int(L_/h/1.0); t=(np.arange(m)+first)*h; q=p[:,None]+d[None,None]*t[None,:,None]; g_=(q-lo)/h; v=nd.map_coordinates(den,g_.reshape(-1,3).T,order=1,mode='constant').reshape(len(p),m); return np.exp(-v.sum(1)*h)
        # sixteen turns of the tree against one sun
        def suns(p,nr,leafy):
            o=np.zeros((len(p),16))
            for i in range(16):
                y=i*math.pi/8; d=np.array([SUN[0]*math.cos(y)+SUN[1]*math.sin(y),-SUN[0]*math.sin(y)+SUN[1]*math.cos(y),SUN[2]]); nl_=nr@d; o[:,i]=through(p,d)*(np.clip(.58+.42*nl_,.1,1) if leafy else np.clip(nl_,0,1))
            return o
        DIR=[(math.cos(b)*math.cos(e),math.sin(b)*math.cos(e),math.sin(e)) for e,m in((.35,8),(.85,6),(1.35,3)) for b in np.arange(m)*2*math.pi/m+e]
        def skies(p,nr,leafy):
            s=np.zeros(len(p)); w=0
            for d in DIR: d=np.array(d); q=(.6+.4*(nr@d)) if leafy else np.clip(nr@d*.5+.5,0,1); s+=through(p,d)*q*d[2]; w+=d[2]*(.8 if leafy else 1)
            return np.clip(s/w+.06,0,1)
        # wood
        v=np.empty(len(wood.vertices)*3,np.float32); wood.vertices.foreach_get('co',v); v=v.reshape(-1,3).astype(float); wood.calc_loop_triangles(); f=np.empty(len(wood.loop_triangles)*3,np.int32); wood.loop_triangles.foreach_get('vertices',f); f=f.reshape(-1,3); u=np.zeros((len(v),2)); li=np.empty(len(wood.loops),np.int32); wood.loops.foreach_get('vertex_index',li); uu=np.empty(len(wood.loops)*2,np.float32); wood.uv_layers[0].data.foreach_get('uv',uu); u[li]=uu.reshape(-1,2)
        fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); nr=np.zeros_like(v); np.add.at(nr,f.ravel(),np.repeat(fn,3,0)); nr/=np.maximum(np.linalg.norm(nr,axis=1),1e-9)[:,None]; flip=False
        R=dict(wood=dict(p=v,n=nr,u=u,f=f,s=suns(v+nr*.1,nr,False),a=skies(v+nr*.1,nr,False)))
        # cards: spread evenly over the leaves
        S_,N_=CARD[kd]; got=[]; order=rs.permutation(nl); r_=S_*.33
        while True:
            got=[]; cell={}
            for i in order:
                q=C[i]; key=tuple((q//r_).astype(int)); bad=False
                for dx in(-1,0,1):
                    for dy in(-1,0,1):
                        for dz in(-1,0,1):
                            for w_ in cell.get((key[0]+dx,key[1]+dy,key[2]+dz),()):
                                if ((w_-q)**2).sum()<r_*r_: bad=True
                if not bad: cell.setdefault(key,[]).append(q); got.append(q)
                if len(got)>N_*1.6: break
            if len(got)<=N_: break
            r_*=1.06
        Q=np.array(got); cen=C.mean(0)-np.array([0,0,1.5 if kd!='jun' else 0]); out=Q-cen; ext=np.maximum(np.ptp(C,axis=0)/2,.6); out/=ext; dist=np.linalg.norm(out,axis=1); o_=out/np.maximum(dist,1e-6)[:,None]
        Nn=o_*.75+np.array([0,0,.35])+rs.normal(0,.45,Q.shape); Nn/=np.linalg.norm(Nn,axis=1)[:,None]
        if kd in('pop','jun'): Nn=o_*np.array([1,1,.2])+rs.normal(0,.3,Q.shape); Nn/=np.linalg.norm(Nn,axis=1)[:,None]
        X=np.cross(Nn,rs.normal(0,1,Q.shape) if kd not in('pop','jun') else np.array([0,0,1.])+rs.normal(0,.2,Q.shape)); X/=np.linalg.norm(X,axis=1)[:,None]; Y=np.cross(Nn,X); Y*=np.where(Y[:,2]<0,-1,1)[:,None] if kd in('pop','jun') else 1
        sz=S_*rs.uniform(.85,1.2,len(Q))/2; pic=rs.integers(0,4,len(Q)); pv=[];uv=[];fv=[]; bend=.16
        for i in range(len(Q)):       # each card is bent a little: five points
            b=len(pv); 
            for sx,sy in((-1,-1),(1,-1),(1,1),(-1,1)): pv.append(Q[i]+(X[i]*sx+Y[i]*sy)*sz[i]-Nn[i]*sz[i]*bend); uv.append((sx*.5+.5,.5-sy*.5))
            pv.append(Q[i]+Nn[i]*sz[i]*bend); uv.append((.5,.5)); fv+=[(b,b+1,b+4),(b+1,b+2,b+4),(b+2,b+3,b+4),(b+3,b,b+4)]
        pv=np.array(pv); uv=np.array(uv); fv=np.array(fv); on=np.repeat(o_,5,0); R['leaf']=dict(p=pv,n=on,u=uv,f=fv,s=suns(pv,on,True),a=skies(pv,on,True),k=np.repeat(pic,5))
        e={}
        for w_,q in R.items():
            p=q['p']; col=np.zeros((len(p),4)); col[:,0]=q['a']; col[:,1]=q.get('k',np.zeros(len(p)))/4.; col[:,2]=rs.random(len(p)//5+1).repeat(5)[:len(p)] if w_=='leaf' else 0; col[:,3]=np.clip(p[:,2]/32,0,1)
            y=lambda z:np.stack([z[:,0],z[:,2],-z[:,1]],1).astype('<f4')      # the game's axes
            fi=q['f'][:,::-1]      # and its front faces run the other way
            e[w_]=dict(nv=len(p),nt=len(fi),p=put(y(p)),n=put(y(q['n'])),uv=put(q['u'].astype('<f4')),col=put((np.clip(col,0,1)*255).round().astype(np.uint8)),sun=[put((np.clip(q['s'][:,j:j+4],0,1)*255).round().astype(np.uint8)) for j in(0,4,8,12)],i=put(fi.astype('<i4').ravel()))
        TAB[n]=dict(kind=kd,**e); print('TREE',n,'wood',e['wood']['nt'],'cards',len(Q),'leaf sun',R['leaf']['s'].mean().round(2),'sky',R['leaf']['a'].mean().round(2),'wood sun',R['wood']['s'].mean().round(2),round(time.time()-t0,1),flush=True)
    BINF.close(); json.dump(TAB,open(OUT+'/trees.json','w')); sys.exit()
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
with bpy.data.libraries.load(os.environ.get('BLEND',W+'/out/trees.blend')) as (s_,d_): d_.collections=[c for c in s_.collections if c.startswith('TREE_')]
T={c.name[5:]:c for c in d_.collections}; sc.render.engine='CYCLES'; cy=sc.cycles; cy.use_denoising=True; cy.max_bounces=5; cy.transparent_max_bounces=8; sc.render.film_transparent=True; sc.render.threads_mode='FIXED'; sc.render.threads=3; sc.view_settings.view_transform='Raw'; sc.render.image_settings.file_format='OPEN_EXR'; sc.render.image_settings.color_mode='RGBA'
wo=bpy.data.worlds.new('w'); sc.world=wo; wo.use_nodes=True; bg=wo.node_tree.nodes['Background']; bg.inputs[0].default_value=(1,1,1,1); sl=bpy.data.lights.new('s','SUN'); sl.angle=.0093; so=bpy.data.objects.new('s',sl); sc.collection.objects.link(so); so.rotation_euler=(-Vector(SUN)).to_track_quat('-Z','Y').to_euler()
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
def rd(p):
    im=bpy.data.images.load(p,check_existing=False); w,h=im.size; q=np.empty(w*h*4,np.float32); im.pixels.foreach_get(q); bpy.data.images.remove(im); return q.reshape(h,w,4)[::-1]
if WHAT=='twig':      # four photographs of a twig for each kind, straight on, in even light
    sl.energy=0; cy.samples=48; RR=512; sc.render.resolution_x=sc.render.resolution_y=RR; res={}
    for kd,n in(('plane','plane1'),('elm','elm0'),('mul','mul0'),('pine','pine0'),('pop','pop0'),('jun','jun0')):
        S_=CARD[kd][0]; leaf=[o for o in T[n].objects if o.name.endswith('_leaf')][0]; wood=[o for o in T[n].objects if o.name.endswith('_wood')][0]; me=leaf.data; nl=len(me.polygons); k=len(me.vertices)//nl; P=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',P); P=P.reshape(nl,k,3); C=P.mean(1); cen=C.mean(0); at=np.empty(nl,np.float32); me.attributes['shade'].data.foreach_get('value',at); rs=np.random.default_rng(11); wv=np.empty(len(wood.data.vertices)*3,np.float32); wood.data.vertices.foreach_get('co',wv); wv=wv.reshape(-1,3)
        ext=np.maximum(np.ptp(C,axis=0)/2,.6); cand=C[np.linalg.norm((C-cen)/ext,axis=1)>.72]
        for v in range(4):
            best=None
            for _ in range(60):
                q=cand[rs.integers(len(cand))]; o=(q-cen)/ext; o/=np.linalg.norm(o); rel=C-q; dz=rel@o; rr=np.linalg.norm(rel-dz[:,None]*o,axis=1); m=(rr<S_*.47-.27*(.6 if kd=='plane' else .3))&(np.abs(dz)<S_*.42); sc_=m.sum()
                a8=np.array([((m)&(np.floor((np.arctan2(rel@np.cross(o,[0,0,1.0]),rel[:,2])+math.pi)/(math.pi/4))==i_)).sum() for i_ in range(8)]); sc_=sc_*(.3+a8.min()/max(a8.mean(),1))
                if best is None or sc_>best[0]: best=(sc_,q,o,m)
            _,q,o,m=best
            # a ragged spray, not a ball: arms of leaves with gaps between, thinner towards the rim
            rel=C-q; dz=rel@o; e1=np.cross(o,[0,0,1.0]); e1/=np.linalg.norm(e1); e2=np.cross(o,e1); th=np.arctan2(rel@e2,rel@e1); rr=np.linalg.norm(rel-dz[:,None]*o,axis=1); lim=S_*.47-.27*(.6 if kd=='plane' else .3); ph=rs.uniform(0,6.28,3); lo_=.66+.20*np.cos((3+v%2)*th+ph[0])+.12*np.cos((6+v)*th+ph[1])+.05*np.cos(11*th+ph[2]); m&=(rr<lim*np.clip(lo_,.35,1.0))&(rs.random(len(rr))>np.clip((rr/lim-.35)*.75,0,.55)); nm=int(m.sum()); x=np.cross([0,0,1.0],o); x/=np.linalg.norm(x); y=np.cross(o,x); B=np.stack([x,y,o]); 
            pr=(P[m]-q)@B.T; me2=bpy.data.meshes.new('l'); me2.vertices.add(nm*k); me2.vertices.foreach_set('co',pr.astype(np.float32).ravel()); me2.loops.add(nm*k); me2.loops.foreach_set('vertex_index',np.arange(nm*k,dtype=np.int32)); me2.polygons.add(nm); me2.polygons.foreach_set('loop_start',np.arange(nm,dtype=np.int32)*k); me2.update(calc_edges=True); s2=me2.attributes.new('shade','FLOAT','FACE'); s2.data.foreach_set('value',at[m]); me2.materials.append(me.materials[0]); ob=bpy.data.objects.new('l',me2); sc.collection.objects.link(ob)
            # the wood inside the picture
            wr=(wv-q)@B.T; ok=(np.hypot(wr[:,0],wr[:,1])<S_*.40)&(np.abs(wr[:,2])<S_*.42); F=[tuple(p.vertices) for p in wood.data.polygons if all(ok[i] for i in p.vertices)]; mw=bpy.data.meshes.new('w'); mw.from_pydata([tuple(map(float,p)) for p in wr],[],F); mw.materials.append(wood.data.materials[0]); mw.uv_layers.new(); ow=bpy.data.objects.new('w',mw); sc.collection.objects.link(ow)
            cam.ortho_scale=S_; co.location=(0,0,20); co.rotation_euler=(0,0,0); cam.clip_end=60; sc.render.filepath=OUT+'/_w.exr'; bpy.ops.render.render(write_still=True); z=rd(OUT+'/_w.exr'); res[f'{kd}{v}']=z.astype(np.float16); print('TWIG',kd,v,nm,len(F),'cover',round(float((z[...,3]>.5).mean()),2),round(time.time()-t0),flush=True); bpy.data.objects.remove(ob); bpy.data.objects.remove(ow)
    np.savez(OUT+'/twigs.npz',**res)
def vco(o): q=np.empty(len(o.data.vertices)*3,np.float32); o.data.vertices.foreach_get('co',q); return q.reshape(-1,3)
if WHAT=='far':      # the whole tree from eight sides: sunlight and skylight apart, and what is leaf, what is wood
    V=8; RR=int(os.environ.get('RR','512')); cy.samples=20 if RR<400 else 14; res={}; L=json.load(open(W+'/game/far.json'))
    for n,yaw in L:
        if SEL and n not in SEL: continue      # (gtree.py -- W OUT far pop0: only that one)
        e=bpy.data.objects.new('t',None); e.instance_type='COLLECTION'; e.instance_collection=T[n]; e.rotation_euler=(0,0,yaw*math.pi/8); sc.collection.objects.link(e); ob=T[n].objects; bb=np.concatenate([vco(o)[::7] for o in ob]); c_,s2=math.cos(yaw*math.pi/8),math.sin(yaw*math.pi/8); bx=bb[:,0]*c_-bb[:,1]*s2; by=bb[:,0]*s2+bb[:,1]*c_; rad=float(np.hypot(bx,by).max())*1.02; top=float(bb[:,2].max())*1.01; w_=2*rad; hgt=top+.1; RX=RR; RY=RR; sc.render.resolution_x=RX; sc.render.resolution_y=RY; cam.ortho_scale=max(w_,hgt); sc.render.pixel_aspect_x=1; sc.render.pixel_aspect_y=1
        S_=max(w_,hgt)
        for v in range(V):
            b=v*2*math.pi/V; d=Vector((math.cos(b)*math.cos(.12),math.sin(b)*math.cos(.12),math.sin(.12))); co.location=Vector((0,0,S_/2-.1))+d*80; co.rotation_euler=(d).to_track_quat('Z','Y').to_euler(); cam.clip_end=200; out=[]
            for ph in(0,1):
                sl.energy=math.pi if ph==0 else 0; bg.inputs[1].default_value=0 if ph==0 else 1; sc.render.filepath=f'{OUT}/_f{os.getpid()}.exr'; bpy.ops.render.render(write_still=True); out.append(rd(sc.render.filepath))
            res[f'{n}_{yaw}_{v}']=np.concatenate([out[0],out[1]],2).astype(np.float16)
        res[f'{n}_{yaw}_size']=np.array([S_]); bpy.data.objects.remove(e); print('FAR',n,yaw,round(S_,1),round(time.time()-t0),flush=True)
    np.savez(f'{OUT}/far_{"_".join(SEL) if SEL else "all"}.npz',**res)
