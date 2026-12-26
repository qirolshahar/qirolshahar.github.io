# The light that comes off the room itself, gathered: every place looks round the room with a few hundred rays and adds up what the surfaces it meets give
# back. What falls straight from windows, sun and lamps is worked out here too: every place picks those that give it most and looks whether they are in sight.
import os,math,mmap,numpy as np,numba
from PIL import Image
LW=np.array([.3,.55,.15],np.float32)
def shared(shape,t=np.float32):
    a=np.frombuffer(mmap.mmap(-1,max(16,int(np.prod(shape))*np.dtype(t).itemsize)),dtype=t); return a[:int(np.prod(shape))].reshape(shape)
def spread(n,step,fn,procs):
    """fn(from,to) in several processes; they write into shared arrays"""
    jobs=[(a,min(n,a+step)) for a in range(0,n,step)]; kids=[]
    for k in range(procs):
        p=os.fork()
        if p==0:
            r=1
            try:
                for a,c in jobs[k::procs]: fn(a,c)
                r=0
            except BaseException: import traceback; traceback.print_exc()
            finally: os._exit(r)
        kids.append(p)
    bad=[p for p in kids if os.waitpid(p,0)[1]]
    if bad: raise RuntimeError('a helper of the gathering failed')
def colour_of(d):
    """mean colour of a surface, linear"""
    c=np.array(d['col'],float)[:3]
    if d.get('c'):
        i=Image.open(d['c']); i.draft('RGB',(256,256)) if i.format=='JPEG' else None; q=np.asarray(i.convert('RGBA').resize((64,64),Image.BOX)).astype(float)/255; w=q[...,3:]+1e-4; c=c*((q[...,:3]**2.2*w).sum((0,1))/w.sum())
    return np.clip(c,0,.92)*.97
class Room:
    def __init__(s,vm,flat,L,names,MATS,atlas,threads):
        from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
        s.atlas=atlas; s.th=threads; T=[]; lo=[]; mt=[]; uv=[]; s.nf=0
        for me,isflat in((flat,True),(vm,False)):
            me.calc_loop_triangles(); n=len(me.loop_triangles); g=lambda k,w,t:(lambda q:(me.loop_triangles.foreach_get(k,q),q)[1])(np.empty(n*w,t)); vi=g('vertices',3,np.int32).reshape(-1,3); li=g('loops',3,np.int32).reshape(-1,3); mi=g('material_index',1,np.int32)
            co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); u=np.empty(len(me.loops)*2,np.float32); me.uv_layers['UV'].data.foreach_get('uv',u); T.append(co.reshape(-1,3)[vi]); lo.append(vi if isflat else li); mt.append(mi); uv.append(u.reshape(-1,2)[li])
        fl=np.concatenate([np.ones(len(T[0]),bool),np.zeros(len(T[1]),bool)]); mn=[[m.name for m in me.materials] for me in(flat,vm)]; by={MATS[n]['bl'].name:n for n in names}; mi=np.concatenate([np.array([names.index(by[q]) for q in mn[k]])[mt[k]] for k in(0,1)])
        solid=np.array([not(MATS[n].get('glass') or MATS[n].get('veil')) for n in names]); k=solid[mi]; s.T=np.concatenate(T)[k]; s.lo=np.concatenate(lo)[k]; s.uv=np.concatenate(uv)[k]; s.mi=mi[k]; s.fl=fl[k]; s.L=np.asarray(L,np.float32)
        s.alb=np.array([colour_of(MATS[n]) for n in names],np.float32); s.cut={}
        for i,n in enumerate(names):
            if MATS[n].get('alpha') and MATS[n].get('c'): s.cut[i]=np.asarray(Image.open(MATS[n]['c']).convert('RGBA').resize((512,512)))[...,3]>100
        s.thin=np.array([bool(MATS[n].get('sheer') or MATS[n].get('alpha')) or any(q in n.lower() for q in('plant','leaf','leaves','flower','shade','drape','curtain')) for n in names]); s.sc=rs.EmbreeScene(); TriangleMesh(s.sc,s.T); g=np.cross(s.T[:,1]-s.T[:,0],s.T[:,2]-s.T[:,0]); s.gn=g/(np.linalg.norm(g,axis=1,keepdims=True)+1e-12)
    def look(s,P,N,n,rg):
        """n rays from every place, more of them where more light counts; returns what each one meets"""
        m=len(P); N=N.astype(np.float32); a=np.where(np.abs(N[:,2:3])<.9,np.array([[0,0,1.]],np.float32),np.array([[1.,0,0]],np.float32)); u=np.cross(a,N); u/=np.linalg.norm(u,axis=1,keepdims=True)+1e-9; v=np.cross(N,u)
        r1=(np.arange(n)[None]+rg.random((m,n),np.float32))/n; f=2.3999632*np.arange(n)[None]+rg.random((m,1),np.float32)*6.2831853; r=np.sqrt(r1); z=np.sqrt(np.maximum(1-r1,1e-4)); D=(u[:,None]*(np.cos(f)*r)[...,None]+v[:,None]*(np.sin(f)*r)[...,None]+N[:,None]*z[...,None]).reshape(-1,3).astype(np.float32); O=np.repeat(P,n,0).astype(np.float32)
        q=s.sc.run(O,D,output=1); pr,tu,tv,t=q['primID'].astype(np.int32),q['u'].astype(np.float32),q['v'].astype(np.float32),q['tfar'].astype(np.float32)
        for _ in range(5):       # through the holes of leaves
            if not s.cut: break
            i=np.nonzero(pr>=0)[0]; i=i[np.isin(s.mi[pr[i]],list(s.cut))]
            if not len(i): break
            c=s.uv[pr[i]]; w=np.stack([1-tu[i]-tv[i],tu[i],tv[i]],1)[...,None]; c=(c*w).sum(1)%1.; go=np.zeros(len(i),bool); k=s.mi[pr[i]]
            for a_,pic in s.cut.items(): j=k==a_; go[j]=~pic[((1-c[j,1])*511.9).astype(int),(c[j,0]*511.9).astype(int)]
            i=i[go]
            if not len(i): break
            o=O[i]+D[i]*(t[i]+.0015)[:,None]; q=s.sc.run(o,D[i],output=1); O[i]=o; pr[i]=q['primID']; tu[i]=q['u']; tv[i]=q['v']; t[i]=q['tfar']+.02
        hit=pr>=0; back=np.zeros(len(pr),bool); back[hit]=((s.gn[pr[hit]]*D[hit]).sum(1)>0)&~s.thin[s.mi[pr[hit]]]; bad=hit&((t<.004)|(back&(t<.6))); return pr,tu,tv,hit&~bad,bad
    def clear(s,O,D,far):
        """is nothing in the way for so far?"""
        O=O.astype(np.float32).copy(); far=np.asarray(far,np.float32).copy(); vis=np.ones(len(O),bool); i=np.arange(len(O))
        for _ in range(6):
            if not len(i): break
            q=s.sc.run(O[i],D[i],output=1); pr=q['primID']; h=(pr>=0)&(q['tfar']<far[i]); j=np.nonzero(h)[0]; vis[i[j]]=False
            if not s.cut or not len(j): break
            k=s.mi[pr[j]]; c=np.isin(k,list(s.cut)); j=j[c]; k=k[c]
            if not len(j): break
            u,v=q['u'][j],q['v'][j]; w=np.stack([1-u-v,u,v],1)[...,None]; uv=(s.uv[pr[j]]*w).sum(1)%1.; go=np.zeros(len(j),bool)
            for a_,pic in s.cut.items(): z=k==a_; go[z]=~pic[((1-uv[z,1])*511.9).astype(int),(uv[z,0]*511.9).astype(int)]
            j=j[go]; t=q['tfar'][j]+.0015; i=i[j]; O[i]+=D[i]*t[:,None]; far[i]-=t; vis[i]=True
        return vis
    def lookup(s,pr,tu,tv):
        """where the light of a hit place is written: texel for flat things, three corners and their shares for the rest"""
        w=np.stack([1-tu-tv,tu,tv],1); f=s.fl[pr]; i=np.nonzero(f)[0]; c=(s.L[s.lo[pr[i]]]*w[i][...,None]).sum(1); tx=np.clip((c*s.atlas).astype(np.int64),0,s.atlas-1); j=np.nonzero(~f)[0]; return i,tx[:,1]*s.atlas+tx[:,0],j,s.lo[pr[j]],w[j]
# ------------------------------------------------------------------------------------------------ straight light
SKY=1.25; GROUND=np.array([.44,.415,.385])
def outdoors(dy):
    """the sky's light for the height of a ray (its z in Blender), the sunlit ground below the horizon"""
    c=np.stack([np.interp(dy,(0,.35,1),q) for q in((.62,.36,.20),(.68,.46,.31),(.74,.62,.52))],1); c[dy<-.004]=GROUND; return (c*SKY).astype(np.float32)
@numba.njit(fastmath=True,cache=False,nogil=True)
def _pick(P,N,C,U,W,G,A,R,Y,S,KD,K,rnd,oi,ow,oq):
    """for every place K of the lights (rectangle C +-U +-W, facing G, area A, reach R, strength Y, narrowness S, kind KD), the more they give the likelier"""
    n=len(P); L=len(C); c=np.empty(L,np.float32)
    for i in range(n):
        px,py,pz=P[i]; nx,ny,nz=N[i]; tot=0.
        for l in range(L):
            dx,dy,dz=C[l,0]-px,C[l,1]-py,C[l,2]-pz; d2=dx*dx+dy*dy+dz*dz; r=R[l]; d=math.sqrt(d2)+1e-6; a=(dx*nx+dy*ny+dz*nz+r)/(d+r); v=0.
            if a>0:
                if KD[l]==1: g=1.
                else:
                    g=-(dx*G[l,0]+dy*G[l,1]+dz*G[l,2])
                    if KD[l]==2: g=abs(g)
                    g=(g+r)/(d+r)
                    if g>0 and S[l]>0:      # a lamp with a narrow beam
                        t=math.sqrt(max(1-min(g,1.)**2,0.))/g; g=g*max(S[l]-t,0.)
                if g>0: v=Y[l]*a*g/max(d2,r*r*.3+.0004)
            c[l]=v; tot+=v
        if tot<=0:
            for k in range(K): oi[i,k]=-1
            continue
        u=rnd[i,K,0]; acc=0.; k=0; st=tot/K
        for l in range(L):
            acc+=c[l]
            while k<K and (k+u)*st<acc: oi[i,k]=l; ow[i,k]=st/c[l]; k+=1
        while k<K: oi[i,k]=-1; k+=1
class Lights:
    """windows, lamps and glowing surfaces as small rectangles, in Blender's frame"""
    def __init__(s,room,lamps,glow,day,sun):
        C,U,W,G,A,E,S,KD,nm=[[] for _ in range(9)]
        def rect(c,u,w,g,e,sp,kd,step):
            lu,lw=np.linalg.norm(u)*2,np.linalg.norm(w)*2; a,b_=max(1,math.ceil(lu/step)),max(1,math.ceil(lw/step))
            for i in range(a):
                for j in range(b_): C.append(c+u*((2*i+1)/a-1)+w*((2*j+1)/b_-1)); U.append(u/a); W.append(w/b_); G.append(g); A.append(lu*lw/a/b_); E.append(e); S.append(sp); KD.append(kd)
        for o in lamps:
            l=o.data; M=np.array(o.matrix_world); c=M[:3,3]; x,y,g=M[:3,0],M[:3,1],-M[:3,2]
            if o['lamp']==2:
                if day: rect(c,x*l.size/2,y*l.size_y/2,g,np.array([-1.,0,0]),0,0,.8)
                continue
            p=o['e']*(o['dk'] if day else 1); q=np.array(l.color)
            if p<=0: continue
            if l.type=='AREA': h=l.spread/2; sp=math.tan(h) if l.spread<3.12 else 0; k=1/(math.tan(h)-h) if sp else 1; rect(c,x*l.size/2,y*l.size_y/2,g,q*p/(math.pi*l.size*l.size_y)*k,sp,0,.6)
            else: r=max(l.shadow_soft_size,.005); C.append(c); U.append(np.array([r,0,0])); W.append(np.array([0,r,0])); G.append(np.zeros(3)); A.append(math.pi*r*r); E.append(q*p/(4*math.pi)/(math.pi*r*r)); S.append(0); KD.append(1)
        for i,e in glow.items():       # glowing surfaces: their triangles
            for t in room.T[(room.mi==i)]: c=t.mean(0); C.append(c); U.append(t[1]-t[0]); W.append(t[2]-t[0]); q=np.cross(t[1]-t[0],t[2]-t[0]); a=np.linalg.norm(q)/2; G.append(q/(2*a+1e-12)); A.append(a); E.append(e); S.append(0); KD.append(2)
        f=lambda q:np.array(q,np.float32).reshape(len(C),-1); s.n=len(C); s.sun=sun if day else None
        if s.n: s.C,s.U,s.W,s.G,s.E=[f(q) for q in(C,U,W,G,E)]; s.A,s.S=np.array(A,np.float32),np.array(S,np.float32); s.KD=np.array(KD,np.int8); s.R=np.sqrt((s.U**2).sum(1)+(s.W**2).sum(1)); lum=np.where(s.E[:,0]<0,.75,s.E@LW); s.Y=(lum*s.A).astype(np.float32)
    def at(s,room,P,N,K,rg):
        """straight light at places P facing N"""
        n=len(P); out=np.zeros((n,3),np.float32)
        if s.n:
            rnd=rg.random((n,K+1,2),np.float32); oi=np.empty((n,K),np.int32); ow=np.zeros((n,K),np.float32); _pick(P,N,s.C,s.U,s.W,s.G,s.A,s.R,s.Y,s.S,s.KD,K,rnd,oi,ow,oi); r,k=np.nonzero(oi>=0); l=oi[r,k]; a,b_=rnd[r,k,0],rnd[r,k,1]; kd=s.KD[l]
            tri=kd==2; fl=tri&(a+b_>1); a=np.where(fl,1-a,a); b_=np.where(fl,1-b_,b_); X=np.where(tri[:,None],s.C[l]+s.U[l]*(a-1/3)[:,None]+s.W[l]*(b_-1/3)[:,None],s.C[l]+s.U[l]*(2*a-1)[:,None]+s.W[l]*(2*b_-1)[:,None])
            q=kd==1
            if q.any():      # a round lamp: a disc turned to the place
                d=P[r[q]]-s.C[l[q]]; d/=np.linalg.norm(d,axis=1,keepdims=True)+1e-9; h=np.where(np.abs(d[:,2:3])<.9,np.array([[0,0,1.]]),np.array([[1.,0,0]])); u=np.cross(h,d); u/=np.linalg.norm(u,axis=1,keepdims=True)+1e-9; v=np.cross(d,u); rr=np.sqrt(a[q])*s.U[l[q],0]; f=b_[q]*6.2831853; X[q]=s.C[l[q]]+u*(rr*np.cos(f))[:,None]+v*(rr*np.sin(f))[:,None]
            D=X-P[r]; d2=(D**2).sum(1)+1e-9; d=np.sqrt(d2); D=(D/d[:,None]).astype(np.float32); cn=(D*N[r]).sum(1); g=-(D*s.G[l]).sum(1); g=np.where(q,1.,np.where(tri,np.abs(g),g)); ok=(cn>0)&(g>0); t=np.sqrt(np.maximum(1-g*g,0))/np.maximum(g,1e-6); f=np.where(s.S[l]>0,np.maximum(s.S[l]-t,0),1.); w=cn*g*s.A[l]*f/np.maximum(d2,1e-4)/math.pi*ow[r,k]; ok&=w>0
            i=np.nonzero(ok)[0]; vis=room.clear(P[r[i]],D[i],d[i]*.9985-.002); i=i[vis]; e=s.E[l[i]]; sk=e[:,0]<0; e=np.where(sk[:,None],outdoors(D[i,2]),e) if sk.any() else e; v=e*w[i][:,None]; out+=np.stack([np.bincount(r[i],v[:,c],minlength=n) for c in range(3)],1)
        if s.sun is not None:
            c=N@s.sun[0].astype(np.float32); i=np.nonzero(c>1e-3)[0]
            if len(i):
                h=np.cross(s.sun[0],[0,0,1.]); h/=np.linalg.norm(h); v=np.cross(s.sun[0],h); m=8; r=np.repeat(i,m); a=np.sqrt((np.tile(np.arange(m),len(i))+rg.random(len(r)))/m)*math.radians(.45); f=np.tile(np.arange(m)*2.39996,len(i))+np.repeat(rg.random(len(i))*6.28,m); D=(s.sun[0]+h*(a*np.cos(f))[:,None]+v*(a*np.sin(f))[:,None]).astype(np.float32); ok=room.clear(P[r],D,np.full(len(r),80.,np.float32)); out[i]+=(np.bincount(r[ok],minlength=n)[i]/m*c[i])[:,None]*s.sun[1]
        return out
def straight(room,L,P,N,K,goes=1):
    n=len(P); P=P.astype(np.float32); N=N.astype(np.float32); o=shared((n,goes,3))
    if L.n: L.at(room,P[:2],N[:2],K,np.random.default_rng(0))      # so that the helpers need not translate it again
    def one(a,c):
        for g in range(goes): o[a:c,g]=L.at(room,P[a:c],N[a:c],K,np.random.default_rng(a*5+g))
    spread(n,12000,one,room.th); return o
def light(room,Dt,m,site_P,site_N,chart_id,Ds,spk,pid,n0,bi,mixs,say,quick=False):
    """Dt: list of straight light sheets (atlas,atlas,3); m: texels in use; site_P/N: place and way of facing of every texel in use; Ds: straight light at the specks (n,3,3);
    gives the gathered light of the texels (list), of the specks in three goes (list), and how much each place lies inside something"""
    from scipy.spatial import cKDTree
    A=room.atlas; th=room.th; ty,tx=np.nonzero(m); nt=len(ty); no=np.full(A*A,-1,np.int64); no[ty*A+tx]=np.arange(nt); Ps,Ns=[q.astype(np.float32) for q in spk]; ns=len(Ps); M=len(Dt)
    # a coarse set of texels for the light's way to and fro
    co=(tx%4==1)&(ty%4==1); have=np.zeros(chart_id.max()+1,bool); have[chart_id[co]]=True; co|=~have[chart_id]; ci=np.nonzero(co)[0]; key=lambda i:np.stack([tx[i],ty[i],chart_id[i]*5000.],1); near=cKDTree(key(ci)).query(key(np.arange(nt)),workers=th)[1]
    nc=len(ci); P=np.concatenate([site_P[ci],Ps]); N=np.concatenate([site_N[ci],Ns]); n=len(P); R=16 if quick else 32
    f1=shared((n*R,),np.int8); f2=shared((n*R,),np.int32); pr=shared((n*R,),np.int32); uv=shared((n*R,2)); badc=shared((n,))
    def trace(a,c): rg=np.random.default_rng(a+7); p,u,v,ok,bad=room.look(P[a:c],N[a:c],R,rg); pr[a*R:c*R]=np.where(ok,p,-1); uv[a*R:c*R,0]=u; uv[a*R:c*R,1]=v; badc[a:c]=bad.reshape(-1,R).mean(1)
    spread(n,20000,trace,th); i=np.nonzero(pr>=0)[0]; row=i//R; ia,tex,ib,cor,w=room.lookup(pr[i],uv[i,0],uv[i,1]); alb=room.alb[room.mi[pr[i]]]; tex=no[tex]; k=tex>=0; ia=ia[k]; tex=tex[k]; ra,rb=row[ia],row[ib]; cp=pid[cor]; ntx=near[tex]; good=np.maximum(R*(1-badc),1)[:,None]; say('rays between the surfaces',len(P)*R)
    hidc=badc>=.55; Dtx=[d[ty,tx] for d in Dt]; Dsp=[]
    for d in Ds: q=d.mean(1); l=q@LW; Dsp.append(q)
    def mixed(v): f=v[:n0].copy(); f[bi]=f[bi]*(1-mixs[:,None])+v[n0:]*mixs[:,None]; return f
    G=[]
    for e in range(M):
        g=np.zeros((n,3),np.float32)
        for it in range(6 if quick else 9):
            f=mixed(Dsp[e]+g[nc:]); la=(Dtx[e][tex]+g[ntx])*alb[ia]; lb=(f[cp]*w[...,None]).sum(1)*alb[ib]; g2=np.stack([np.bincount(ra,la[:,c],minlength=n)+np.bincount(rb,lb[:,c],minlength=n) for c in range(3)],1)/good; g2[hidc]=0; dl=float(np.abs(g2-g).mean()/max(g2.mean(),1e-9)); g=g2.astype(np.float32)
        G.append(g); say('to and fro',it+1,'last change %.3f'%dl)
    del i,row,ia,tex,ib,cor,w,alb,ra,rb,cp,ntx
    # the last look round, from every texel and every speck
    src=[(Dtx[e]+G[e][near],mixed(Dsp[e]+G[e][nc:])) for e in range(M)]; Rt=24 if quick else 120; Rs=32 if quick else 96; ot=[shared((nt,3)) for _ in range(M)]; os_=[shared((ns,3,3)) for _ in range(M)]; ht=shared((nt,)); hs=shared((ns,))
    def gather(P,N,R,a,c,seed):
        rg=np.random.default_rng(seed); p,u,v,ok,bad=room.look(P[a:c],N[a:c],R,rg); i=np.nonzero(ok)[0]; row=i//R; ia,tex,ib,cor,w=room.lookup(p[i],u[i],v[i]); al=room.alb[room.mi[p[i]]]; tex=no[tex]; k=tex>=0; ia=ia[k]; tex=tex[k]; b_=bad.reshape(-1,R).mean(1); gd=np.maximum(R*(1-b_),1)[:,None]; cp=pid[cor]; r=[]
        for fx,fs in src: la=fx[tex]*al[ia]; lb=(fs[cp]*w[...,None]).sum(1)*al[ib]; r.append(np.stack([np.bincount(row[ia],la[:,q],minlength=c-a)+np.bincount(row[ib],lb[:,q],minlength=c-a) for q in range(3)],1)/gd)
        return r,b_
    def one(a,c): r,b_=gather(site_P,site_N,Rt,a,c,a+99); [o.__setitem__(slice(a,c),q) for o,q in zip(ot,r)]; ht[a:c]=b_
    def two(a,c):
        for z in range(3):
            r,b_=gather(Ps,Ns,Rs,a,c,a*3+z); hs[a:c]+=b_/3
            for o,q in zip(os_,r): o[a:c,z]=q
    spread(nt,12000,one,th); say('gathered at',nt,'texels'); spread(ns,8000,two,th); say('gathered at',ns,'specks'); return ot,os_,ht,hs

# ------------------------------------------------------------------------------------------------ the last of the grain
@numba.njit(parallel=True,fastmath=True,cache=False)
def _still(o,L,sg,ok,R,out):
    h,w=L.shape
    for y in numba.prange(h):
        for x in range(w):
            if not ok[y,x]: out[y,x]=o[y,x]; continue
            s=sg[y,x]; k=-.5/(s*s+1e-12); W=0.; a=0.; b=0.; c=0.
            for j in range(max(0,y-R),min(h,y+R+1)):
                for i in range(max(0,x-R),min(w,x+R+1)):
                    if not ok[j,i]: continue
                    d=L[j,i]-L[y,x]; q=math.exp(k*d*d-((j-y)**2+(i-x)**2)*2./(R*R)); W+=q; a+=q*o[j,i,0]; b+=q*o[j,i,1]; c+=q*o[j,i,2]
            out[y,x,0]=a/W; out[y,x,1]=b/W; out[y,x,2]=c/W
def still(o,raw,ok,R=7):
    """what the denoiser takes for a pattern: differences no bigger than the grain of the raw picture are levelled out, edges stay"""
    import cv2
    l=raw@LW; B=16; h,w=l.shape; d=np.abs(np.diff(l,axis=1,append=l[:,-1:])); d[~(ok&np.roll(ok,-1,1))]=np.nan; H,W=h//B,w//B; q=d[:H*B,:W*B].reshape(H,B,W,B).transpose(0,2,1,3).reshape(H,W,-1); e=np.sort(np.where(np.isnan(q),np.inf,q),-1); n=np.isfinite(e).sum(-1); m=np.take_along_axis(e,(np.maximum(n,1)*4//5)[...,None],-1)[...,0]*.58; m[n<12]=0; m[~np.isfinite(m)]=0; g=(m>0).astype(np.float32); m=(cv2.blur(m.astype(np.float32),(3,3))/np.maximum(cv2.blur(g,(3,3)),1e-6))*1.05; sg=np.maximum(cv2.resize(m,(w,h),interpolation=cv2.INTER_LINEAR),1e-6)
    for _ in range(3): L=(o@LW).astype(np.float32); out=np.empty_like(o); _still(o.astype(np.float32),L,sg.astype(np.float32),ok,R,out); o=out; sg=sg*.7
    return o
def dots(sh):
    """single bright texels, left by a rare ray into the sun, come down to what is round them"""
    import cv2
    l=(sh@LW).astype(np.float32); m=cv2.medianBlur(l,5); lim=m*2.2+1e-4; k=np.where(l>lim,lim/np.maximum(l,1e-9),1); return sh*k[...,None].astype(np.float32)
