# twigs for the trees' cards, put together from photographs of real leaves (ambientCG LeafSet, CC0) in their real size, and pictured in Blender
# usage: gtwig.py -- LEAFDIR OUT kind[,kind] [px]
import bpy,sys,json,math,os,time
import numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; D,OUT,KS=a[:3]; PX=int(a[3]) if len(a)>3 else 1024; t0=time.time(); T=json.load(open(D+'/cut/t.json'))
# kind: card in metres, leaf length, sets, colour of a leaf (linear), shoots, gap between leaves (in leaf lengths), how far they stand off
K={'plane':dict(S=3.0,l=.150,sets=['LeafSet010'],c=(.088,.118,.034),n=14,gap=.39,sg=.86,old='LeafSet021'),
 'elm':dict(S=1.9,l=.052,sets=['LeafSet001','LeafSet014','LeafSet005'],c=(.060,.088,.027),n=21,gap=.32,sg=.74,old='LeafSet006'),
 'mul':dict(S=1.7,l=.078,sets=['LeafSet009','LeafSet023'],c=(.063,.095,.027),n=15,gap=.40,sg=.72,old='LeafSet006'),
 'pop':dict(S=1.45,l=.058,sets=['LeafSet004','LeafSet023'],c=(.072,.100,.037),n=16,gap=.37,sg=.76,old='LeafSet006'),
 'jun':dict(S=.95,l=.170,sets=['LeafSet019'],c=(.036,.054,.024),n=9,gap=.30,old=None),
 'pine':dict(S=1.7,l=.125,sets=[],c=(.044,.064,.028),n=15,gap=.3,old=None)}
TURN={'LeafSet019':1,'LeafSet023':-1,'LeafSet006':-1}      # stems to the right, to the left: turned so that they point down
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; sc.render.engine='CYCLES'; cy=sc.cycles; cy.samples=40; cy.use_denoising=False; cy.max_bounces=5; cy.diffuse_bounces=3; cy.transmission_bounces=3; cy.transparent_max_bounces=24; sc.render.film_transparent=True; sc.render.threads_mode='FIXED'; sc.render.threads=int(os.environ.get('TH','2')); sc.view_settings.view_transform='Raw'; sc.render.image_settings.file_format='OPEN_EXR'; sc.render.image_settings.color_mode='RGBA'; sc.render.resolution_x=sc.render.resolution_y=PX; sc.render.filter_size=1.1
wo=bpy.data.worlds.new('w'); sc.world=wo; wo.use_nodes=True; bg=wo.node_tree.nodes['Background']; bg.inputs[0].default_value=(1,1,1,1); bg.inputs[1].default_value=.62
sl=bpy.data.lights.new('s','SUN'); sl.angle=.06; sl.energy=1.75; so=bpy.data.objects.new('s',sl); sc.collection.objects.link(so)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; co.location=(0,0,20); cam.clip_end=60
def rd(p):
    im=bpy.data.images.load(p,check_existing=False); w,h=im.size; q=np.empty(w*h*4,np.float32); im.pixels.foreach_get(q); bpy.data.images.remove(im); return q.reshape(h,w,4)[::-1]
lin=lambda c:((np.array(c)/255.+.055)/1.055)**2.4
def leafmat(f,mean,c,k=1.0):
    m=bpy.data.materials.new('l'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); N=nt.nodes.new; L=nt.links.new; im=N('ShaderNodeTexImage'); im.image=bpy.data.images.load(f,check_existing=True); im.extension='CLIP'
    # keep the picture's veins and blotches, move its mean to the colour the kind has
    mu=N('ShaderNodeVectorMath'); mu.operation='MULTIPLY'; r=np.clip(np.array(c)/np.maximum(lin(mean),1e-3),.05,6)*k; mu.inputs[1].default_value=tuple(map(float,r)); L(im.outputs[0],mu.inputs[0])
    at=N('ShaderNodeAttribute'); at.attribute_name='v'; mv=N('ShaderNodeVectorMath'); mv.operation='MULTIPLY'; L(mu.outputs[0],mv.inputs[0]); L(at.outputs['Color'],mv.inputs[1])
    df=N('ShaderNodeBsdfDiffuse'); tr=N('ShaderNodeBsdfTranslucent'); L(mv.outputs[0],df.inputs[0]); L(mv.outputs[0],tr.inputs[0]); x=N('ShaderNodeMixShader'); x.inputs[0].default_value=.32; L(df.outputs[0],x.inputs[1]); L(tr.outputs[0],x.inputs[2]); gl=N('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value=.42; g2=N('ShaderNodeMixShader'); g2.inputs[0].default_value=.018; L(x.outputs[0],g2.inputs[1]); L(gl.outputs[0],g2.inputs[2])
    tp=N('ShaderNodeBsdfTransparent'); y=N('ShaderNodeMixShader'); cl=N('ShaderNodeMath'); cl.operation='GREATER_THAN'; cl.inputs[1].default_value=.5; L(im.outputs[1],cl.inputs[0]); L(cl.outputs[0],y.inputs[0]); L(tp.outputs[0],y.inputs[1]); L(g2.outputs[0],y.inputs[2]); o=N('ShaderNodeOutputMaterial'); L(y.outputs[0],o.inputs[0]); return m
def plain(c):
    m=bpy.data.materials.new('p'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); at=nt.nodes.new('ShaderNodeAttribute'); at.attribute_name='v'; mv=nt.nodes.new('ShaderNodeVectorMath'); mv.operation='MULTIPLY'; mv.inputs[1].default_value=c; nt.links.new(at.outputs['Color'],mv.inputs[0]); d=nt.nodes.new('ShaderNodeBsdfDiffuse'); nt.links.new(mv.outputs[0],d.inputs[0]); o=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(d.outputs[0],o.inputs[0]); return m
def mesh(P,F,UV,V,mat):
    me=bpy.data.meshes.new('m'); me.from_pydata(P,[],F); u=me.uv_layers.new(); li=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',li); u.data.foreach_set('uv',np.array(UV,np.float32)[li].ravel()); at=me.color_attributes.new('v','FLOAT_COLOR','POINT'); at.data.foreach_set('color',np.array(V,np.float32).ravel()); me.materials.append(mat); me.polygons.foreach_set('use_smooth',np.ones(len(me.polygons),bool)); ob=bpy.data.objects.new('m',me); sc.collection.objects.link(ob); return ob
nrm=lambda v:v/max(np.linalg.norm(v),1e-9)
for kd in KS.split(','):
    q=K[kd]; S,l=q['S'],q['l']; sets=[(s,g) for s in q['sets'] for g in T[s]]; mats=[leafmat(g[0],g[3],q['c']) for s,g in sets]; nleaf=len(mats)
    if q['old']: 
        for g in T[q['old']][:3]: sets.append((q['old'],g)); mats.append(leafmat(g[0],g[3],(.20,.165,.045)))
    bark=plain((.105,.080,.056) if kd!='pine' else (.095,.062,.042)); needle=plain(q['c'])
    for v in range(4):
        rs=np.random.default_rng(100+v*7+len(kd)); B=[[[],[],[],[]] for _ in mats]; W=[[],[],[],[]]; NE=[[],[],[],[]]; cnt=0
        def tube(p,r0,r1):
            p=np.array(p); n=len(p); b=len(W[0])
            for i in range(n):
                t=nrm(p[min(i+1,n-1)]-p[max(i-1,0)]); s=nrm(np.cross(t,[.13,.2,1.])); u=np.cross(s,t); r=r0+(r1-r0)*i/(n-1)
                for j in range(5): an=j*2*math.pi/5; W[0].append(tuple(p[i]+(s*math.cos(an)+u*math.sin(an))*r)); W[2].append((0,0)); W[3].append((1,1,1,1))
            for i in range(n-1):
                for j in range(5): W[1].append((b+i*5+j,b+i*5+(j+1)%5,b+i*5+5+(j+1)%5,b+i*5+5+j))
        def leaf(p,d,up,L_,old=False):
            global cnt_
            i=rs.integers(nleaf,len(mats)) if old and len(mats)>nleaf else rs.integers(nleaf); s,g=sets[i]; w,h=g[1],g[2]; turn=TURN.get(s,0); asp=(w/h) if not turn else (h/w); d=nrm(d); side=nrm(np.cross(d,up)); n=np.cross(side,d); fold=rs.uniform(.05,.45); droop=rs.uniform(-.1,.5); b=len(B[i][0]); W_=L_*asp; ton=rs.uniform(.72,1.28); hue=rs.uniform(-.10,.12); col=(ton*(1+hue),ton,ton*(1-hue),1)
            for iy in range(4):
                t=iy/3.
                for ix in(-1,0,1):
                    o=d*(t*L_)-n*(droop*L_*.5*t*t)+side*(ix*W_*.5)+n*(abs(ix)*W_*.5*fold); B[i][0].append(tuple(p+o)); x,y=ix*.5+.5,t
                    B[i][2].append((x,y) if not turn else ((1-y,x) if turn==1 else (y,1-x))); B[i][3].append(col)
            for iy in range(3):
                for ix in(0,1): z=b+iy*3+ix; B[i][1].append((z,z+1,z+4,z+3))
        def tuft(p,d):
            ton=rs.uniform(.7,1.3)
            for _ in range(62):
                r=nrm(d*rs.uniform(.25,1.1)+rs.normal(0,.55,3)); n_=nrm(np.cross(r,[0,0,1.])+rs.normal(0,.2,3))*.0017; e=p+r*l*rs.uniform(.75,1.1)-np.array([0,0,.02])*rs.random(); q0=p+d*rs.uniform(-.05,.03); b=len(NE[0]); NE[0].extend([tuple(q0-n_),tuple(q0+n_),tuple(e)]); NE[1].append((b,b+1,b+2)); NE[2].extend([(0,0)]*3); c=ton*rs.uniform(.8,1.2); NE[3].extend([(c,c,c,1)]*3)
        R=S*.5-l*.72
        def shoot(p,d,L_,lev,r):
            m=max(3,int(L_/(S*.03))); P=[p.copy()]; dd=d.copy(); st=L_/m; bend=rs.normal(0,.05)
            for i in range(m):
                an=bend+rs.normal(0,.07); c,s=math.cos(an),math.sin(an); dd=np.array([dd[0]*c-dd[1]*s,dd[0]*s+dd[1]*c,dd[2]+rs.normal(0,.05)-.012]); dd=nrm(dd); q_=P[-1]+dd*st
                if np.hypot(q_[0],q_[1])>R: break
                P.append(q_)
            if len(P)<2: return
            tube(P,r,r*.35); P=np.array(P); cum=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); LL=cum[-1]; at=lambda s_:np.array([np.interp(s_,cum,P[:,j]) for j in range(3)]); dr=lambda s_:nrm(at(min(s_+.02,LL))-at(max(s_-.02,0)))
            if lev<2:      # side shoots, longer near the foot
                s_=LL*(.10 if lev else .16); k=rs.integers(2); gap=S*(.060 if lev==0 else .050)*q.get('sg',1.)
                while s_<LL*.93:
                    t=dr(s_); an=(1 if k%2 else -1)*rs.uniform(.6,1.1); c,s=math.cos(an),math.sin(an); shoot(at(s_),nrm(np.array([t[0]*c-t[1]*s,t[0]*s+t[1]*c,t[2]*.5+rs.normal(0,.28)])),(LL-s_)*rs.uniform(.45,.75)+l*(1.0 if lev==0 else .6),lev+1,r*.5); s_+=gap*rs.uniform(.7,1.4); k+=1
            if kd=='pine':
                s_=LL
                while s_>LL*(.55 if lev else .7): tuft(at(s_),dr(s_)); s_-=.045
                return
            # the leaves, one side after the other, to the light
            s_=LL*(0 if lev>1 else .12)+l*.2; k=rs.integers(2)
            while s_<LL:
                if rs.random()<.93:
                    t=dr(s_); an=(1 if k%2 else -1)*rs.uniform(.55,1.25); c,s=math.cos(an),math.sin(an); d_=np.array([t[0]*c-t[1]*s,t[0]*s+t[1]*c,rs.normal(-.08,.30)]); up=nrm(np.array([0,0,1.])+rs.normal(0,.42,3)); leaf(at(s_)+up*.006,d_,up,l*rs.uniform(.6,1.12)*(1 if s_<LL*.8 else .8),rs.random()<.025)
                s_+=l*q['gap']*rs.uniform(.7,1.3); k+=1
            leaf(P[-1],dr(LL),nrm(np.array([0,0,1.])+rs.normal(0,.3,3)),l*rs.uniform(.7,1.),False)
        f0=rs.uniform(0,6.28)
        for i in range(q['n']):
            an=f0+i*2*math.pi/q['n']+rs.normal(0,.2); in_=i>=8; e_=S*(.05 if not in_ else .13); p=np.array([rs.normal(0,e_),rs.normal(0,e_),(rs.uniform(-.25,.12) if not in_ else rs.uniform(.05,.25))*S*.5]); shoot(p,nrm(np.array([math.cos(an),math.sin(an),rs.uniform(-.1,.35) if not in_ else rs.uniform(.5,1.6)])),S*(rs.uniform(.27,.52) if not in_ else rs.uniform(.16,.30)),0 if rs.random()<.75 else 1,S*.0045)
        obs=[mesh(*b_,mats[i]) for i,b_ in enumerate(B) if b_[0]]+([mesh(*W,bark)] if W[0] else [])+([mesh(*NE,needle)] if NE[0] else []); so.rotation_euler=(rs.uniform(.45,.8),0,rs.uniform(0,6.28)); cam.ortho_scale=S; sc.render.filepath=f'{OUT}/_{kd}{v}.exr'; bpy.ops.render.render(write_still=True); z=rd(sc.render.filepath); np.save(f'{OUT}/tw_{kd}{v}.npy',z.astype(np.float16)); os.remove(sc.render.filepath); print('TWIG',kd,v,'leaves',sum(len(b_[1])//6 for b_ in B),'cover',round(float((z[...,3]>.5).mean()),2),'mean',(z[z[...,3]>.9][:,:3].mean(0)).round(3),round(time.time()-t0),flush=True)
        for o_ in obs: me=o_.data; bpy.data.objects.remove(o_); bpy.data.meshes.remove(me)
