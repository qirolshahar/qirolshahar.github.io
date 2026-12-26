# the trees of Samarkand, grown from numbers: planes (chinor), elms, mulberries and poplars -> a .blend to be used by the city
import bpy,sys,math,random
import numpy as np
from mathutils import Vector,Matrix
a=sys.argv[sys.argv.index('--')+1:]; PH,OUT=a
bpy.ops.wm.read_factory_settings(use_empty=True)
def bark(n,img,sz,gain,lime=1.36):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.9
    uv=nt.nodes.new('ShaderNodeUVMap'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1,1/sz,1); nt.links.new(uv.outputs[0],mp.inputs[0])
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{PH}/{img}_c.jpg'); nt.links.new(mp.outputs[0],t.inputs[0]); g=nt.nodes.new('ShaderNodeMix'); g.data_type='RGBA'; g.blend_type='MULTIPLY'; g.inputs[0].default_value=1; g.inputs[7].default_value=(*gain,1); nt.links.new(t.outputs[0],g.inputs[6]); tc=nt.nodes.new('ShaderNodeTexCoord'); sp=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Object'],sp.inputs[0]); no=nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=7; nt.links.new(tc.outputs['Object'],no.inputs['Vector']); ad=nt.nodes.new('ShaderNodeMath'); ad.operation='MULTIPLY_ADD'; ad.inputs[1].default_value=.16; nt.links.new(no.outputs[0],ad.inputs[0]); nt.links.new(sp.outputs[2],ad.inputs[2]); lt=nt.nodes.new('ShaderNodeMapRange'); lt.inputs[1].default_value=lime; lt.inputs[2].default_value=lime+.04; lt.inputs[3].default_value=.88; lt.inputs[4].default_value=0; nt.links.new(ad.outputs[0],lt.inputs[0]); wl=nt.nodes.new('ShaderNodeMix'); wl.data_type='RGBA'; wl.inputs[7].default_value=(.66,.66,.62,1); nt.links.new(lt.outputs[0],wl.inputs[0]); nt.links.new(g.outputs[2],wl.inputs[6]); nt.links.new(wl.outputs[2],b.inputs['Base Color'])
    k=nt.nodes.new('ShaderNodeTexImage'); k.image=bpy.data.images.load(f'{PH}/{img}_n.jpg'); k.image.colorspace_settings.name='Non-Color'; nt.links.new(mp.outputs[0],k.inputs[0]); nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(k.outputs[0],nm.inputs['Color']); nt.links.new(nm.outputs[0],b.inputs['Normal']); return m
def leafmat(n,c0,c1,thru=.38):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; o=nt.nodes['Material Output']; at=nt.nodes.new('ShaderNodeAttribute'); at.attribute_name='shade'; oi=nt.nodes.new('ShaderNodeObjectInfo'); ad=nt.nodes.new('ShaderNodeMath'); ad.operation='MULTIPLY_ADD'; ad.inputs[1].default_value=.25; nt.links.new(oi.outputs['Random'],ad.inputs[0]); nt.links.new(at.outputs['Fac'],ad.inputs[2])
    r=nt.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].color=(*c0,1); r.color_ramp.elements[1].color=(*c1,1); r.color_ramp.elements[1].position=1.15 if False else 1.0; nt.links.new(ad.outputs[0],r.inputs[0])
    d=nt.nodes.new('ShaderNodeBsdfPrincipled'); d.inputs['Roughness'].default_value=.5; d.inputs['Specular IOR Level'].default_value=.35; nt.links.new(r.outputs[0],d.inputs['Base Color'])
    t=nt.nodes.new('ShaderNodeBsdfTranslucent'); g=nt.nodes.new('ShaderNodeMix'); g.data_type='RGBA'; g.blend_type='MULTIPLY'; g.inputs[0].default_value=1; g.inputs[7].default_value=(1.7,1.75,.55,1); nt.links.new(r.outputs[0],g.inputs[6]); nt.links.new(g.outputs[2],t.inputs[0])
    x=nt.nodes.new('ShaderNodeMixShader'); x.inputs[0].default_value=thru; nt.links.new(d.outputs[0],x.inputs[1]); nt.links.new(t.outputs[0],x.inputs[2]); nt.links.new(x.outputs[0],o.inputs[0]); return m
MB={'plane':bark('bark_plane','japanese_sycamore',2.6,(1.15,1.12,1.0)),'dark':bark('bark_dark','bark_platanus',2.0,(1.25,1.2,1.15)),'arch':bark('bark_arch','japanese_sycamore',2.6,(1.22,1.28,.98),1.12)}
ML={'arch':leafmat('leaf_arch',(.062,.140,.012),(.185,.300,.034),.50),'plane':leafmat('leaf_plane',(.046,.108,.012),(.190,.262,.030)),'elm':leafmat('leaf_elm',(.034,.088,.010),(.092,.180,.024)),'mul':leafmat('leaf_mul',(.045,.115,.012),(.115,.230,.028)),'pine':leafmat('leaf_pine',(.026,.060,.012),(.120,.150,.032),.16),'pop':leafmat('leaf_pop',(.038,.090,.016),(.098,.170,.034))}
PL=np.array([(0,0),(.16,.10),(.46,.05),(.34,.28),(.50,.50),(.24,.52),(.20,.66),(0,1.0),(-.20,.66),(-.24,.52),(-.50,.50),(-.34,.28),(-.46,.05),(-.16,.10)])      # the lobed leaf of the plane
OV=np.array([(0,0),(.22,.18),(.30,.45),(.18,.78),(0,1.0),(-.18,.78),(-.30,.45),(-.22,.18)])
def grow(seed,H,first,spread,kind,r0,levels,nl,ls,leafshape,mb,ml,up=.35,name='t',narrow=1.0,arch=0.0):
    R=random.Random(seed); V=[];U=[];F=[];nv=0; tips=[]
    def tube(pts,rad,seg):
        nonlocal nv
        P=np.array(pts); n=len(P); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; x=np.cross(T[0],[0,1,.01]); x/=np.linalg.norm(x); L=0; vs=[];us=[]
        for i in range(n):
            x=x-T[i]*x.dot(T[i]); x/=np.linalg.norm(x); y=np.cross(T[i],x)
            if i: L+=np.linalg.norm(P[i]-P[i-1])
            for k in range(seg+1): t=2*math.pi*k/seg; vs.append(P[i]+(x*math.cos(t)+y*math.sin(t))*rad[i]); us.append((k/seg*max(1,round(rad[0]*4)),L))
        V.extend(vs);U.extend(us)
        for i in range(n-1):
            for k in range(seg): a_=nv+i*(seg+1)+k; F.append((a_,a_+1,a_+seg+2,a_+seg+1))
        nv+=len(vs)
    def limb(p,d,l,r,lev,arc=0.0):
        n=max(4,int(l/ (1.1 if lev<2 else .5))); pts=[p]; rad=[r]; q=np.array(p,float); d=np.array(d,float); step=l/n; rt=r*(.62 if lev==0 else .42)
        for i in range(n):
            j=np.array([R.gauss(0,1),R.gauss(0,1),R.gauss(0,.6)])*(.05 if lev==0 else .15); d=d+j+np.array([.05*arc,0,up*.10*(1 if lev<3 else -.2)-(.13*arc*(i/n)**1.2 if arc else 0)])+(np.array([.012*arch,0,0]) if lev==0 else 0); d/=np.linalg.norm(d)
            if arch and lev>0 and q[2]+d[2]*step*2<6.3+lev*.15 and d[2]<.12: d[2]=.12+.1*(lev<3); d/=np.linalg.norm(d)      # nothing hangs down to the lorries
            q=q+d*step; pts.append(q.copy()); f=(i+1)/n; rad.append(r+(rt-r)*f)
        if lev==0: rad[0]*=1.45; rad.insert(1,r*1.12); pts.insert(1,np.array(p)+np.array([0,0,.45]))
        tube(pts,rad,(14,9,6,4,3)[min(lev,4)])
        if lev>=levels: tips.extend(pts[1:]); return
        k=(R.randint(6,8) if kind!='pop' else 22,R.randint(5,7),R.randint(4,6),R.randint(3,5))[min(lev,3)]; ph=R.uniform(0,6.28)
        for i in range(k):
            f=(first+(1-first)*(i+.5)/k) if lev==0 else .22+.78*(i+.6)/k; f=min(.999,f); s=f*(len(pts)-1); a0=int(s); b=pts[a0]+(pts[min(a0+1,len(pts)-1)]-pts[a0])*(s-a0); ax=pts[min(a0+1,len(pts)-1)]-pts[max(a0-0,0)]; ax=ax/(np.linalg.norm(ax)+1e-9)
            ph+=2.4+R.uniform(-.4,.4); x=np.cross(ax,[.3,.8,.1]); x/=np.linalg.norm(x); y=np.cross(ax,x); an=math.radians(R.uniform(*spread[min(lev,len(spread)-1)])); dd=ax*math.cos(an)+(x*math.cos(ph)+y*math.sin(ph))*math.sin(an)
            ll=(H*.46*narrow*(1.15-.55*f) if lev==0 else l*R.uniform(.42,.62)*(1.15-.5*f)); q_=0.0
            if arch and lev==0:      # the boulevard's planes: half of the great limbs reach far out over the road and bow down at their ends
                az=math.radians((8,170,-34,42,-150,95,-78,20)[i%8]+R.uniform(-9,9)); an=math.radians(R.uniform(52,64) if abs(az)<1 else R.uniform(40,58)); dd=np.array([math.cos(az)*math.sin(an),math.sin(az)*math.sin(an),math.cos(an)]); q_=max(0,math.cos(az))*arch; ll*=.86+.62*q_
            elif arch and lev==1: q_=arc*.55; dd=dd+np.array([.35*arc,0,0]); dd/=np.linalg.norm(dd)
            limb(b,dd,ll,max(.008,rad[min(a0,len(rad)-1)]*(.62+.12*q_ if lev==0 else .55)),lev+1,q_)
        if lev>0: limb(pts[-1],d,l*.45,max(.008,rad[-1]*.9),lev+1,arc)
        else: limb(pts[-1],d,H*.32,rad[-1]*.9,1)
    def bough(p,az,e0,e1,l,r,first_,nsub,ls_):
        # a long bough: rises steeply, then bows over the road
        n=int(l/.62); q=np.array(p,float); pts=[q.copy()]; rad=[r]; w1,w2=R.uniform(0,6.28),R.uniform(0,6.28); a1=R.uniform(.05,.11); el0=e0
        for i in range(n):
            t=(i+.5)/n; e=math.radians(e0+(e1-e0)*t**1.15)+a1*math.sin(w1+t*9.5); a_=az+1.5*a1*math.sin(w2+t*7.0); d=np.array([math.cos(a_)*math.cos(e),math.sin(a_)*math.cos(e),math.sin(e)]); q=q+d*l/n; pts.append(q.copy()); rad.append(r*(1-.80*((i+1)/n)**.9))
        tube(pts,rad,10); P=np.array(pts); ph=R.uniform(0,6.28)
        for i in range(nsub):
            f=first_+(1-first_)*(i+.5)/nsub; k=min(len(pts)-2,int(f*(len(pts)-1))); ax=P[k+1]-P[k]; ax/=np.linalg.norm(ax); ph+=2.4+R.uniform(-.5,.5); x=np.cross(ax,[.1,.2,1]); x/=np.linalg.norm(x); y=np.cross(x,ax); y=y if y[2]>0 else -y; an=math.radians(R.uniform(38,66)); dd=ax*math.cos(an)+(x*math.cos(ph)+y*(math.sin(ph)*.75+.30))*math.sin(an); dd/=np.linalg.norm(dd); limb(P[k],dd,ls_*R.uniform(.7,1.2)*(1.15-.45*f),max(.03,rad[k]*.5),2)
        limb(P[-1],P[-1]-P[-2],ls_*.8,max(.03,rad[-1]*.9),2)
    if arch:      # as they really stand on the boulevard: a leaning trunk that soon forks, and long pale boughs meeting over the road
        L0=R.uniform(3.0,4.6); ln=math.radians(R.uniform(9,17)); n=7; q=np.zeros(3); pts=[q.copy()]; rad=[r0*1.5]
        for i in range(n):
            a_=ln*(.55+.9*i/n); q=q+np.array([math.sin(a_),R.gauss(0,.02),math.cos(a_)])*L0/n; pts.append(q.copy()); rad.append(r0*(1.12 if i==0 else 1.0-.16*i/n))
        rad[-1]=r0*.80; tube(pts,rad,16); top=pts[-1]
        for az,e0,e1,l,k,f_,ns,lb in [(0,69,2,17.2,.66,.34,12,3.6),(R.choice((-1,1))*28,76,16,15.6,.56,.32,11,3.5),(R.choice((-1,1))*62,80,40,12.0,.46,.34,8,3.3)]+([(180,78,46,8.8,.38,.35,6,2.8)] if seed%2 else [(-150,80,58,9.5,.38,.35,6,2.8)]): bough(top-np.array([0,0,.10]),math.radians(az+R.uniform(-7,7)),e0+R.uniform(-3,3),e1+R.uniform(-4,5),l*H/20*R.uniform(.95,1.05),r0*k,f_,ns,lb)
    else: limb((0,0,0),(R.gauss(0,.03),R.gauss(0,.03),1),H*.62,r0,0)
    me=bpy.data.meshes.new(name+'_wood'); me.from_pydata([tuple(v) for v in V],[],F); uv=me.uv_layers.new(); li=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',li); uv.data.foreach_set('uv',np.array(U,np.float32)[li].ravel()); me.polygons.foreach_set('use_smooth',np.ones(len(me.polygons),bool)); me.materials.append(mb); w=bpy.data.objects.new(name+'_wood',me)
    T=np.array(tips); T=T[T[:,2]>5.7] if arch else T; rs=np.random.default_rng(seed); i=rs.integers(0,len(T),nl); C=T[i]+rs.normal(0,.30 if kind!='pop' else .2,(nl,3)); 
    if kind=='pop':      # a poplar is one close column of leaves from low down to its tip
        zt=T[:,2].max()+.5; m=rs.random(nl)<.62; u=rs.beta(1.05,1.12,nl); z=2.3+u*(zt-2.3); wd=1.02*np.clip(u/.10,.35,1)**.7*np.clip(1-u,0,1)**.42*(1+.13*np.sin(z*1.9+1)+.10*np.sin(z*3.7)); a=rs.uniform(0,6.283,nl); q=wd*(1+.16*np.sin(3*a+z*.9))*np.sqrt(rs.uniform(.12,1,nl)); zz=np.arange(0,zt+1,.5); ax=np.array([T[np.abs(T[:,2]-v)<1.6][:,:2].mean(0) if (np.abs(T[:,2]-v)<1.6).any() else [np.nan]*2 for v in zz]); ok=~np.isnan(ax[:,0]); cx,cy=[np.convolve(np.pad(np.interp(zz,zz[ok],ax[ok,i])*np.clip(zz/4,0,1),3,'edge'),np.ones(7)/7,'valid') for i in(0,1)]; C[m]=np.stack([np.interp(z,zz,cx)+np.cos(a)*q,np.interp(z,zz,cy)+np.sin(a)*q,z],1)[m]
    cen=T.mean(0); hi=T[:,2].max(); out=C-(cen-[0,0,2]); out/=np.linalg.norm(out,axis=1)[:,None]
    N=out*.55+np.array([0,0,.55])+rs.normal(0,.42,(nl,3)); N/=np.linalg.norm(N,axis=1)[:,None]; X=np.cross(N,rs.normal(0,1,(nl,3))); X/=np.linalg.norm(X,axis=1)[:,None]; Y=np.cross(N,X); s=ls*rs.uniform(.7,1.2,nl); k=len(leafshape); 
    P=C[:,None,:]+(X[:,None,:]*leafshape[None,:,0,None]+Y[:,None,:]*leafshape[None,:,1,None]-N[:,None,:]*(np.abs(leafshape[None,:,0,None])*.35))*s[:,None,None]; me2=bpy.data.meshes.new(name+'_leaf'); me2.vertices.add(nl*k); me2.vertices.foreach_set('co',P.astype(np.float32).ravel()); me2.loops.add(nl*k); me2.loops.foreach_set('vertex_index',np.arange(nl*k,dtype=np.int32)); me2.polygons.add(nl); me2.polygons.foreach_set('loop_start',np.arange(nl,dtype=np.int32)*k); me2.update(calc_edges=True)
    depth=np.clip(np.linalg.norm((C-cen)/np.maximum(np.ptp(T,axis=0)/2,1),axis=1),0,1.2)/1.2; sh=me2.attributes.new('shade','FLOAT','FACE'); sh.data.foreach_set('value',np.clip(.12+.5*depth+rs.normal(0,.13,nl),0,.95).astype(np.float32)); me2.materials.append(ml); l=bpy.data.objects.new(name+'_leaf',me2)
    c=bpy.data.collections.new('TREE_'+name); c.objects.link(w); c.objects.link(l); bpy.context.scene.collection.children.link(c); c.use_fake_user=True
    print('TREE',name,'h',round(float(P[...,2].max()),1),'crown',np.ptp(P.reshape(-1,3),axis=0).round(1)[:2],'wood',len(F),'leaves',nl,'low',round(float(np.percentile(P[...,2],1)),1),flush=True)
sp=[(48,68),(35,60),(35,60)]
for i,s in enumerate((3,8,21)): grow(s,(22,20,24)[i],.52,sp,'plane',(.46,.40,.52)[i],4,52000,.27,PL,MB['plane'],ML['plane'],name=f'plane{i}')
for i,s in enumerate((4,11,27)): grow(s,(20,19,20.6)[i],.50,sp,'plane',(.27,.24,.30)[i],4,36000,.235,PL,MB['arch'],ML['arch'],name=f'arch{i}',arch=1.0)
for i,s in enumerate((5,12)): grow(s,(12,10)[i],.42,[(40,62),(35,60)],'elm',(.22,.18)[i],4,42000,.155,OV,MB['dark'],ML['elm'],name=f'elm{i}')
for i,s in enumerate((7,14)): grow(s,(8,7)[i],.40,[(50,75),(40,70)],'mul',(.2,.16)[i],3,20000,.19,OV,MB['dark'],ML['mul'],name=f'mul{i}')
# the pine of the squares (qarag'ay): a dark cracked trunk, wide limbs in tiers, needles in tufts
NT=[]
for i in range(9): a_=math.radians(-78+i*19.5); l_=1.0-.25*abs(i-4)/4; n_=np.array([-math.cos(a_),math.sin(a_)])*.0085; d_=np.array([math.sin(a_),math.cos(a_)]); NT+=[d_*.10-n_*-1*0+n_*-1,d_*l_,d_*.10+n_]
NT=np.array([p_ for i in range(9) for p_ in (NT[i*3],NT[i*3+1],NT[i*3+2])])
for i,s in enumerate((6,15)): grow(s,(15,13)[i],.24,[(66,86),(38,62),(30,55)],'pine',(.24,.20)[i],3,64000,.185,NT,MB['dark'],ML['pine'],name=f'pine{i}',up=.62,narrow=.80)
grow(9,19,.12,[(18,28),(15,30)],'pop',.2,3,34000,.15,OV,MB['dark'],ML['pop'],name='pop0',narrow=.32,up=1.4)
# juniper (archa): a dense cone of scaly sprays, one flat star of needles a spray
ML['jun']=leafmat('leaf_jun',(.018,.045,.016),(.050,.095,.034)); rs=np.random.default_rng(4); nl=26000; hh=4.4; t=rs.beta(1.05,1.6,nl); z=.12+t*hh; rad=(1.02*(1-t)**.8+.05)*(1+.12*np.sin(z*5.1+3*rs.random(nl))); an=rs.uniform(0,6.283,nl); rr=rad*rs.uniform(.55,1,nl)**.5; C=np.stack([np.cos(an)*rr,np.sin(an)*rr,z],1)
Y=np.stack([np.cos(an)*.55,np.sin(an)*.55,np.full(nl,.85)],1)+rs.normal(0,.28,(nl,3)); Y/=np.linalg.norm(Y,axis=1)[:,None]; X=np.cross(Y,rs.normal(0,1,(nl,3))); X/=np.linalg.norm(X,axis=1)[:,None]; sh_=np.array([(0,0),(.10,.22),(.20,.42),(.07,.50),(.13,.80),(0,1.0),(-.13,.80),(-.07,.50),(-.20,.42),(-.10,.22)]); s_=rs.uniform(.16,.30,nl); P=C[:,None]+(X[:,None]*sh_[None,:,0,None]+Y[:,None]*sh_[None,:,1,None])*s_[:,None,None]; k=len(sh_)
me=bpy.data.meshes.new('jun0_leaf'); me.vertices.add(nl*k); me.vertices.foreach_set('co',P.astype(np.float32).ravel()); me.loops.add(nl*k); me.loops.foreach_set('vertex_index',np.arange(nl*k,dtype=np.int32)); me.polygons.add(nl); me.polygons.foreach_set('loop_start',np.arange(nl,dtype=np.int32)*k); me.update(calc_edges=True); sh=me.attributes.new('shade','FLOAT','FACE'); sh.data.foreach_set('value',np.clip(.1+.6*rr/rad*rs.uniform(.6,1.2,nl),0,.95).astype(np.float32)); me.materials.append(ML['jun'])
n=7; vv=[(math.cos(6.283*i/n)*.07*(1-q*.8),math.sin(6.283*i/n)*.07*(1-q*.8),q*3.6) for q in(0,1) for i in range(n)]; mw=bpy.data.meshes.new('jun0_wood'); mw.from_pydata(vv,[],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]); mw.uv_layers.new(); mw.materials.append(MB['dark']); c=bpy.data.collections.new('TREE_jun0'); c.objects.link(bpy.data.objects.new('jun0_wood',mw)); c.objects.link(bpy.data.objects.new('jun0_leaf',me)); bpy.context.scene.collection.children.link(c); c.use_fake_user=True
bpy.ops.wm.save_as_mainfile(filepath=OUT,compress=True)
