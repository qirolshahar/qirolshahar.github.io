# Finds the parts the game moves in a published car: its four (or more) wheels and its two front doors.
# Nothing is reshaped: triangles are only sorted into groups.
import numpy as np, re
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
FWD={'+z':np.array([[0,0,1],[0,1,0],[-1,0,0]],float),'-z':np.array([[0,0,-1],[0,1,0],[1,0,0]],float),'+x':np.eye(3),'-x':np.diag([-1.0,1,-1])}
def comps(P,I,eps=2e-4):                                        # connected pieces of a mesh (seams welded)
    u,inv=np.unique(np.round(P/eps).astype(np.int64),axis=0,return_inverse=True); t=inv.reshape(-1)[I]; n=len(u)
    e=np.vstack([t[:,:2],t[:,1:]]); _,lab=connected_components(coo_matrix((np.ones(len(e),np.int8),(e[:,0],e[:,1])),shape=(n,n)),directed=False)
    l=lab[t[:,0]]; _,l=np.unique(l,return_inverse=True); return l
class Bits:                                                     # every connected piece of the car with its box
    def __init__(s,pieces):
        lab=[]; own=[]; k=0; s.pieces=pieces; s.of=[]
        for i,q in enumerate(pieces):
            l=comps(q.P,q.I); m=l.max()+1; own+= [i]*m; s.of.append(l+k); k+=m
        s.key=[np.zeros(len(q.I),np.int8) for q in pieces]; s.n=k; s.own=np.array(own); s.lo=np.full((k,3),1e9); s.hi=np.full((k,3),-1e9); s.area=np.zeros(k); s.tri=np.zeros(k,int); s.cg=np.zeros((k,3))
        for i,q in enumerate(pieces):
            l=s.of[i]; T=q.P[q.I]; a=0.5*np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)
            np.minimum.at(s.lo,l,T.min(1)); np.maximum.at(s.hi,l,T.max(1)); np.add.at(s.area,l,a); np.add.at(s.tri,l,1); np.add.at(s.cg,l,T.mean(1)*a[:,None])
        s.cg/=np.maximum(s.area,1e-12)[:,None]; s.mid=(s.lo+s.hi)/2; s.ext=s.hi-s.lo
def straighten(pieces,sel,c,yaw):                                # turns steered wheels straight again
    a,b=np.cos(yaw),np.sin(yaw); R=np.array([[a,0,b],[0,1,0],[-b,0,a]])
    for i in sel: q=pieces[i]; q.P=(q.P-c)@R.T+c; q.N=(q.N@R.T).astype(np.float32)
def tyres(b,L,H,cfg,names):
    """the tyres: round pieces standing on the ground"""
    e=b.ext; g=b.lo[:,1].min() if len(b.lo) else 0; d=np.maximum(e[:,0],e[:,1])
    rx=re.compile(cfg['tyre'],re.I) if cfg.get('tyre') else None
    ok=(e[:,1]>0.085*L)&(e[:,1]<0.30*L)&(np.abs(e[:,0]/np.maximum(e[:,1],1e-9)-1)<cfg.get('round',0.14))&(b.lo[:,1]<g+0.06*H+0.02)&(e[:,2]<(0.75 if cfg.get('round',0.14)<0.3 else 1.0)*e[:,1])&(e[:,2]>0.05*e[:,1])
    if rx: ok&=np.array([bool(rx.search(names[o])) for o in b.own])
    k=np.nonzero(ok)[0]; out=[]
    for j in k[np.argsort(-e[k,1])]:
        c=b.mid[j]; r=e[j,1]/2
        for w in out:
            if abs(w['c'][0]-c[0])<0.6*w['r'] and np.sign(w['c'][2])==np.sign(c[2]):
                if r>0.93*w['r']: w['z0'],w['z1']=min(w['z0'],b.lo[j,2]),max(w['z1'],b.hi[j,2]); w['bits'].append(j)
                break
        else: out.append(dict(c=c.copy(),r=r,z0=b.lo[j,2],z1=b.hi[j,2],bits=[j]))
    return out
def axle(pieces,b,bits):                                        # which way the axle of a tyre points: a turned body has two equal inertias and a third one
    Q=[];A=[]
    for j in bits:
        q=pieces[b.own[j]]; T=q.P[q.I[b.of[b.own[j]]==j]]; a=0.5*np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)
        for bc in ((2/3,1/6,1/6),(1/6,2/3,1/6),(1/6,1/6,2/3)): Q.append(np.einsum('k,nkj->nj',np.array(bc),T)); A.append(a/3)
    Q=np.vstack(Q); A=np.concatenate(A); m=np.average(Q,axis=0,weights=A); e,v=np.linalg.eigh(np.einsum('n,ni,nj->ij',A/A.sum(),Q-m,Q-m)); k=0 if e[1]-e[0]>e[2]-e[1] else 2; k=k if abs(v[2,k])>.6 else int(np.argmax(np.abs(v[2]))); return v[:,k]*np.sign(v[2,k])
def upright(ax):                                                # the turn that lays this axle straight across the car
    v=np.cross(ax,[0,0,1.0]); K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+ax[2])
class Turned:                                                   # the same bits seen from a wheel that stands steered or leaning: their boxes as if it stood straight
    def __init__(s,pieces,b,c,R,reach):
        for n in ('n','own','area','tri'): setattr(s,n,getattr(b,n))
        s.lo,s.hi,s.cg=b.lo.copy(),b.hi.copy(),b.cg.copy(); near=((b.lo<c+reach)&(b.hi>c-reach)).all(1); s.cg=(b.cg-c)@R.T+c
        for i in np.unique(b.own[near]):
            q=pieces[i]; l=b.of[i]; k=near[l]; T=((q.P-c)@R.T+c)[q.I[k]]; l=l[k]; u=np.unique(l); s.lo[u]=1e9; s.hi[u]=-1e9; np.minimum.at(s.lo,l,T.min(1)); np.maximum.at(s.hi,l,T.max(1))
        s.mid=(s.lo+s.hi)/2; s.ext=s.hi-s.lo
def wheel_bits(b,w,names,cfg,all_w):
    """pieces that turn with this wheel: inside its cylinder and round about its axle as a group"""
    c,r=w['c'],w['r']; s=np.sign(c[2]); m=0.02*2*r
    cor=np.maximum(np.abs(b.lo[:,0]-c[0]),np.abs(b.hi[:,0]-c[0]))**2; ver=np.maximum(np.abs(b.lo[:,1]-c[1]),np.abs(b.hi[:,1]-c[1]))**2
    # a box in the cylinder, or a round piece whose box corners stick out of it
    inside=(np.sqrt(cor+ver)<1.03*r)|((np.sqrt(cor)<1.03*r)&(np.sqrt(ver)<1.03*r)&(np.abs(b.ext[:,0]-b.ext[:,1])<0.12*r)&(np.hypot(b.mid[:,0]-c[0],b.mid[:,1]-c[1])<0.07*r))
    zlo,zhi=w['z0']-0.10*r-m,w['z1']+0.10*r+m
    if s>0: zlo-=0.25*r
    else: zhi+=0.25*r
    inside&=(b.lo[:,2]>zlo)&(b.hi[:,2]<zhi)
    inside[w['bits']]=True
    no=re.compile(cfg.get('nowheel',r'calip|supp?ort|suspens|amort|shock|strut|brake_?pad|fender|liner|arch'),re.I); yes=re.compile(cfg['wheel'],re.I) if cfg.get('wheel') else None
    k=np.nonzero(inside)[0]; own=b.own[k]; keep=np.zeros(b.n,bool)
    for o in np.unique(own):
        j=k[own==o]; nm=names[o]
        if yes and yes.search(nm): keep[j]=True; continue
        if no.search(nm): continue
        lo,hi=b.lo[j].min(0),b.hi[j].max(0); off=np.hypot((lo[0]+hi[0])/2-c[0],(lo[1]+hi[1])/2-c[1])
        cg=np.average(b.cg[j],axis=0,weights=np.maximum(b.area[j],1e-9)); oc=np.hypot(cg[0]-c[0],cg[1]-c[1])
        if off<0.10*r and oc<0.22*r: keep[j]=True
        else:                                                   # of a mixed piece only what is round by itself
            jj=j[(np.hypot(b.mid[j,0]-c[0],b.mid[j,1]-c[1])<0.05*r)&(np.abs(b.ext[j,0]-b.ext[j,1])<0.08*r)]; keep[jj]=True
    # treads and rims published in many bits: the corners of a bit's box may stick out of the cylinder, together the bits are a ring about the axle
    near=(np.hypot(b.mid[:,0]-c[0],b.mid[:,1]-c[1])<1.06*r)&(np.maximum(b.ext[:,0],b.ext[:,1])<2.2*r)&(b.lo[:,2]>zlo)&(b.hi[:,2]<zhi)
    for o in np.unique(b.own[near]):
        j=np.nonzero(near&(b.own==o))[0]; nm=names[o]
        if yes and yes.search(nm): keep[j]=True; continue
        if no.search(nm): continue
        lo,hi=b.lo[j].min(0),b.hi[j].max(0); e=(hi-lo)/2/r
        if np.hypot((lo[0]+hi[0])/2-c[0],(lo[1]+hi[1])/2-c[1])<0.07*r and abs(e[0]-e[1])<0.05 and 0.55<e[0]<1.1: keep[j]=True
    return keep
def brake_bits(b,w,kb,names,cfg):
    """of the pieces inside a wheel those that stand still while it turns: the calipers with what is bolted to them. (Those that go with the wheel, others in the rim)"""
    c,r=w['c'],w['r']; none=np.zeros(b.n,bool)
    no_=cfg.get('brakes','')is False; only=re.compile('(?!)' if no_ else cfg['brakes'],re.I) if 'brakes' in cfg else None; may=np.array([bool(only.search(names[o])) for o in b.own]) if only else ~none
    rad=np.hypot(b.mid[:,0]-c[0],b.mid[:,1]-c[1]); big=np.maximum(b.ext[:,0],b.ext[:,1]); seed=none.copy()
    c_=np.nonzero(kb&(rad>.25*r)&(rad<.75*r)&(big>.24*r)&(big<1.05*r)&(b.tri>=20)&may)[0]
    for j in c_:                                                  # a spoke has brothers all round the axle, a caliper has none
        same=(np.abs(rad[c_]-rad[j])<.08*r)&(np.abs(b.mid[c_,2]-b.mid[j,2])<.06*r)&(np.abs(np.hypot(b.ext[c_,0],b.ext[c_,1])-np.hypot(*b.ext[j,:2]))<.16*np.hypot(*b.ext[j,:2]))&(np.abs(b.area[c_]-b.area[j])<.12*b.area[j])
        a=np.arctan2(b.mid[c_[same],1]-c[1],b.mid[c_[same],0]-c[0]); a0=np.arctan2(b.mid[j,1]-c[1],b.mid[j,0]-c[0]); d=np.abs((a-a0+np.pi)%(2*np.pi)-np.pi)
        if not (d>.9).any(): seed[j]=True
    go=kb&may&(rad>.2*r) if only else seed.copy()
    if seed.any() and not only:
        lo,hi=b.lo[seed].min(0)-.02*r,b.hi[seed].max(0)+.02*r; go|=kb&(b.lo>lo).all(1)&(b.hi<hi).all(1)&(rad>.2*r)
    reach=np.hypot(np.maximum(np.abs(b.lo[:,0]-c[0]),np.abs(b.hi[:,0]-c[0])),np.maximum(np.abs(b.lo[:,1]-c[1]),np.abs(b.hi[:,1]-c[1])))
    in_=~kb&(reach<.86*r)&(b.lo[:,2]>w['z0']-.05*r)&(b.hi[:,2]<w['z1']+.05*r); k=np.nonzero(in_)[0]; ring=none.copy()
    for j in k:                                                   # nuts and bolts all round the axle belong to the wheel
        same=k[(np.abs(rad[k]-rad[j])<.07*r)&(np.abs(b.mid[k,2]-b.mid[j,2])<.05*r)&(np.abs(b.area[k]-b.area[j])<.25*b.area[j])]
        a=np.sort(np.arctan2(b.mid[same,1]-c[1],b.mid[same,0]-c[0]))
        if len(a)>=4 and np.diff(np.append(a,a[0]+2*np.pi)).max()<2.2: ring[same]=True
    return go,none if no_ else in_&~ring,ring
def doors(b,names,wheels,hw,cfg,paint,taken):
    """front doors: by the names of the published parts, else by the shape of the panels"""
    xf=np.mean([w['c'][0] for w in wheels if w['front']]); xr=np.mean([w['c'][0] for w in wheels if not w['front']]); r=np.mean([w['r'] for w in wheels]); out={}; how=''
    free=~taken; nm=[names[o] for o in b.own]
    rx=cfg.get('door'); no=re.compile(cfg.get('nodoor',r'floor|indoor|outdoor|trunk|boot|tail|back_?door'),re.I)
    for s,key in ((-1,'D_L'),(1,'D_R')):
        side=(b.mid[:,2]*s>0.30*hw)&free
        sel=None
        if rx is None or rx.get(key):
            q=re.compile(rx[key] if rx else r'door|d[ou]ver|porta|eshik',re.I); hit=np.array([bool(q.search(n)) and not (rx is None and no.search(n)) for n in nm])&side
            if hit.any():                                       # of the named parts the front ones
                x=b.mid[hit,0]; big=b.ext[hit,0]>0.12*(xf-xr); ref=b.hi[hit,0][big].max() if big.any() else b.hi[hit,0].max()
                panels=np.nonzero(hit&(b.ext[:,0]>(0.14 if rx else 0.22)*(xf-xr))&(b.ext[:,1]>0.25)&(b.hi[:,0]>ref-0.35))[0]
                if len(panels):
                    lo,hi=b.lo[panels].min(0),b.hi[panels].max(0)
                    if hi[0]-lo[0]<0.74*(xf-xr): sel=hit&(b.mid[:,0]>lo[0]-0.02)&(b.hi[:,0]<hi[0]+0.25); how='names'
        if sel is None and not rx:
            e=b.ext; p=side&paint[b.own]&(e[:,0]>0.24*(xf-xr))&(e[:,0]<0.68*(xf-xr))&(e[:,1]>0.38)&(e[:,2]<0.62)&(b.hi[:,0]<xf-0.30*r)&(b.hi[:,0]>xf-2.2*r)
            j=np.nonzero(p)[0]
            if len(j): j=j[np.argmax(e[j,0]*e[j,1])]; lo,hi=b.lo[j].copy(),b.hi[j].copy(); sel=np.zeros(b.n,bool); sel[j]=True; how='panel'
        if sel is None and cfg.get('doorbox'): lo,hi=[np.array(v,float) for v in cfg['doorbox']]; lo[2],hi[2]=(-hi[2],-lo[2]) if s<0 else (lo[2],hi[2]); sel=np.zeros(b.n,bool); how='box'
        if sel is None: continue
        if sel.any(): lo,hi=b.lo[sel].min(0),b.hi[sel].max(0)
        pl=b.lo[sel&(b.ext[:,0]>0.2*(xf-xr))].min(0) if (sel&(b.ext[:,0]>0.2*(xf-xr))).any() else lo; ph=b.hi[sel&(b.ext[:,0]>0.2*(xf-xr))].max(0) if (sel&(b.ext[:,0]>0.2*(xf-xr))).any() else hi
        # what sits in and on the door goes with it: window, trim, handle, mirror
        zi=min(abs(pl[2]),abs(ph[2])) if pl[2]*ph[2]>0 else 0.55*hw
        zmin=max(zi-0.14,0.45*hw); t=0.03
        inz=(b.lo[:,2]>zmin) if s>0 else (b.hi[:,2]<-zmin)
        fit=side&(b.lo[:,0]>pl[0]-t)&(b.hi[:,0]<ph[0]+t)&(b.lo[:,1]>pl[1]-t)&(b.hi[:,1]<ph[1]+cfg.get('doortop',0.62))&inz
        mir=side&(np.abs(b.mid[:,2])>max(abs(pl[2]),abs(ph[2]))-0.10)&(b.lo[:,0]>ph[0]-0.45)&(b.hi[:,0]<ph[0]+0.30)&(b.lo[:,1]>pl[1]+0.45*(ph[1]-pl[1]))&(b.ext[:,0]<0.5)&(b.ext[:,2]<0.5)
        keep=re.compile(cfg['stay'],re.I) if cfg.get('stay') else None; st=np.array([bool(keep.search(n)) for n in nm]) if keep else np.zeros(b.n,bool)
        out[key]=dict(sel=(sel|((fit|mir)&~st)),lo=pl,hi=ph,how=how)
    return out
def inside(x,y,poly):                                           # which points lie in the outline
    r=np.zeros(len(x),bool); n=len(poly)
    for i in range(n):
        (x0,y0),(x1,y1)=poly[i],poly[(i+1)%n]; k=(y0>y)!=(y1>y); r^=k&(x<(x1-x0)*(y-y0)/np.where(y1==y0,1e-12,y1-y0)+x0)
    return r
def away(x,y,poly):                                             # how far points are from the outline
    p=np.stack([x,y],1); d=np.full(len(x),1e9); n=len(poly)
    for i in range(n):
        a,b=np.array(poly[i],float),np.array(poly[(i+1)%n],float); e=b-a; t=np.clip((p-a)@e/(e@e),0,1); d=np.minimum(d,np.linalg.norm(p-a-t[:,None]*e,axis=1))
    return d
def split(q,tags,on,a,b):
    """triangles of a piece that a line crosses are parted along it: the surface, its shading and picture stay exactly the same"""
    a,b=np.array(a,float),np.array(b,float); e=b-a; L=np.linalg.norm(e); e=e/L; nrm=np.array([-e[1],e[0]]); V=q.P[:,:2]-a; d=V@nrm; d[np.abs(d)<2e-5]=0; t=V@e; I=q.I; D=d[I]; k=on&(D.max(1)>0)&(D.min(1)<0)
    if not k.any(): return tags
    ix=np.nonzero(k)[0]; T=I[ix]; D=D[ix]; S=t[T]; lo=np.full(len(ix),1e9); hi=-lo
    for i,j in ((0,1),(1,2),(2,0)):
        c=(D[:,i]*D[:,j])<0; f=np.where(c,D[:,i]/np.where(c,D[:,i]-D[:,j],1),0); x=S[:,i]+(S[:,j]-S[:,i])*f; lo=np.where(c,np.minimum(lo,x),lo); hi=np.where(c,np.maximum(hi,x),hi)
        z=D[:,i]==0; lo=np.where(z,np.minimum(lo,S[:,i]),lo); hi=np.where(z,np.maximum(hi,S[:,i]),hi)
    m=(hi>-0.004)&(lo<L+0.004); ix,T,D=ix[m],T[m],D[m]
    if not len(ix): return tags
    new=dict(P=[],N=[],UV=[],UV1=[],C=[]); base=len(q.P); add=[]; aof=[]
    def mix(i,j):                                                # the point of an edge on the line, written the same from both of its sides
        swap=tuple(q.P[i])>tuple(q.P[j]); i,j=(j,i) if swap else (i,j); f=d[i]/(d[i]-d[j])
        for n in new:
            v=getattr(q,n)
            if v is not None: new[n].append(v[i]+(v[j]-v[i])*f)
        return base+len(new['P'])-1
    for r,(tri,ds) in enumerate(zip(T,D)):
        z=np.nonzero(ds==0)[0]
        if len(z)==1:
            o=int(z[0]); i,j,l=[int(tri[(o+c)%3]) for c in range(3)]; m_=mix(j,l); add+=[(i,j,m_),(i,m_,l)]; aof+=[ix[r]]*2; continue
        sg=np.sign(ds); o=int(np.nonzero(sg==(1 if (sg>0).sum()==1 else -1))[0][0]); i,j,l=[int(tri[(o+c)%3]) for c in range(3)]; u,w=mix(i,j),mix(i,l); add+=[(i,u,w),(u,j,l),(u,l,w)]; aof+=[ix[r]]*3
    keep=np.ones(len(I),bool); keep[ix]=False; q.I=np.vstack([I[keep],np.array(add,I.dtype)]); q.P=np.vstack([q.P,np.array(new['P'])])
    N=np.vstack([q.N,np.array(new['N'],np.float32)]); q.N=(N/np.maximum(np.linalg.norm(N,axis=1),1e-12)[:,None]).astype(np.float32)
    for n in ('UV','UV1','C'):
        if getattr(q,n) is not None: setattr(q,n,np.vstack([getattr(q,n),np.array(new[n],np.float32)]))
    return [np.concatenate([t[keep],t[aof]]) for t in tags]
def cut(pieces,b,free,poly,s,shell,deep=0.16,band=0.05,log=print,still=None):
    """a front door drawn by its outline, seen from the side: whole parts inside it go along, a body published in one piece is
    parted along the groove nearest to the outline. Gives for every piece the triangles that belong to the door."""
    from scipy.sparse.csgraph import maximum_flow,breadth_first_order
    from scipy.ndimage import grey_closing
    poly=[tuple(map(float,v)) for v in poly]; Q=np.array(poly); x0,y0=Q.min(0); x1,y1=Q.max(0)
    def facts(i):
        q=pieces[i]; T=q.P[q.I]; c=T.mean(1); n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=0.5*np.linalg.norm(n,axis=1); return T,c,n/np.maximum(2*a,1e-15)[:,None],a
    near=[i for i in range(len(pieces)) if (free[b.of[i]]&(b.hi[b.of[i],0]>x0-.1)&(b.lo[b.of[i],0]<x1+.1)).any()]
    F={i:facts(i) for i in near}
    # where the outer skin is, by height
    zz=[];ww=[];yy=[]
    for i in near:
        T,c,n,a=F[i]; k=free[b.of[i]]&(c[:,2]*s>0.3)&(np.abs(n[:,2])>0.5)&inside(c[:,0],c[:,1],poly) if shell[i] else np.zeros(len(c),bool)
        zz.append(np.abs(c[k,2])); yy.append(c[k,1]); ww.append(a[k])
    zz,yy,ww=map(np.concatenate,(zz,yy,ww)); ys=np.arange(y0,y1+.04,.04); z0=np.full(len(ys),np.nan)
    for j,y in enumerate(ys):
        k=np.abs(yy-y)<.03
        if ww[k].sum()>1e-3: o=np.argsort(zz[k]); w=np.cumsum(ww[k][o]); z0[j]=zz[k][o][np.searchsorted(w,.6*w[-1])]
    ok=~np.isnan(z0); z0=np.interp(ys,ys[ok],z0[ok]); skin=lambda y:np.interp(y,ys,z0)
    nb=b.n; Ain=np.zeros(nb);Aall=np.zeros(nb);Alay=np.zeros(nb)
    for i in near: T,c,n,a=F[i]; l=b.of[i]; np.add.at(Aall,l,a); k=inside(c[:,0],c[:,1],poly)&(c[:,2]*s>0); np.add.at(Ain,l,a*k); np.add.at(Alay,l,a*(c[:,2]*s>skin(c[:,1])-deep))
    st=np.zeros(nb,bool) if still is None else still
    whole=free&~st&(Ain>.97*Aall)&(Alay>.85*Aall)&(Aall>0); size=(b.hi-b.lo)[:,:2].max(1); small=free&~st&~whole&(Ain>.5*Aall)&(Alay>.85*Aall)&(size<.35)
    side=(b.mid[:,2]*s>0); out_=np.where(s<0,-b.lo[:,2],b.hi[:,2]); mir=free&~st&side&(out_>skin(b.mid[:,1])+.05)&(b.mid[:,0]>x1-.45)&(b.mid[:,0]<x1+.3)&(b.mid[:,1]>y0+.3*(y1-y0))&((b.hi-b.lo).max(1)<.55)
    go=whole|small|mir; cross=free&~st&~go&(Ain>8e-4)&(Alay>8e-4)&((size>=.35)|(Ain>.03*Aall)&(size>.2)); door={i:go[b.of[i]].copy() for i in near if go[b.of[i]].any()}
    C=[i for i in near if cross[b.of[i]].any()]; cuts=0
    if C:
        for i in C:
            for j in range(len(poly)):
                T=pieces[i].P[pieces[i].I]; on=cross[b.of[i]]&(T[:,:,2].mean(1)*s>0.2); b.of[i],b.key[i]=split(pieces[i],[b.of[i],b.key[i]],on,poly[j],poly[(j+1)%len(poly)])
            door.pop(i,None); door[i]=go[b.of[i]].copy(); F[i]=facts(i)
        ids=[(i,np.nonzero(cross[b.of[i]]&(F[i][1][:,2]*s>0))[0]) for i in C]; T=np.concatenate([F[i][0][k] for i,k in ids]); c=np.concatenate([F[i][1][k] for i,k in ids]); n=np.concatenate([F[i][2][k] for i,k in ids]); a=np.concatenate([F[i][3][k] for i,k in ids]); m=len(T)
        # height map of the skin: a groove lies below what is around it
        cell=.008; nx=int((x1-x0+.4)/cell)+1; ny=int((y1-y0+.4)/cell)+1; Hm=np.full((nx,ny),-1.0); rng=np.random.default_rng(3); lay=c[:,2]*s>skin(c[:,1])-deep; k=np.nonzero(lay)[0]; cnt=np.minimum(4000,(a[k]/(cell*cell)*3).astype(int)+2); r_=np.repeat(k,cnt); u=rng.random((len(r_),2)); f=u.sum(1)>1; u[f]=1-u[f]; P=T[r_,0]+(T[r_,1]-T[r_,0])*u[:,:1]+(T[r_,2]-T[r_,0])*u[:,1:]
        ix=((P[:,0]-x0+.2)/cell).astype(int); iy=((P[:,1]-y0+.2)/cell).astype(int); g=(ix>=0)&(iy>=0)&(ix<nx)&(iy<ny); np.maximum.at(Hm,(ix[g],iy[g]),P[g,2]*s); Cl=grey_closing(np.where(Hm<0,0,Hm),size=(9,9))
        def depth(p): i_=np.clip(((p[:,0]-x0+.2)/cell).astype(int),0,nx-1); j_=np.clip(((p[:,1]-y0+.2)/cell).astype(int),0,ny-1); return np.clip(Cl[i_,j_]-p[:,2]*s,0,1)
        inn=inside(c[:,0],c[:,1],poly); d=away(c[:,0],c[:,1],poly); src=inn&(d>band)&lay; snk=(~inn&(d>band))|(c[:,2]*s<skin(c[:,1])-deep-.03)
        u,inv=np.unique(np.round(T.reshape(-1,3)/1.5e-4).astype(np.int64),axis=0,return_inverse=True); inv=inv.reshape(-1,3); E=np.vstack([inv[:,[0,1]],inv[:,[1,2]],inv[:,[2,0]]]); E.sort(1); ow=np.tile(np.arange(m),3); key=E[:,0]*len(u)+E[:,1]; o=np.argsort(key,kind='stable'); same=np.nonzero(key[o][1:]==key[o][:-1])[0]; t1,t2=ow[o[same]],ow[o[same+1]]; ed=E[o[same]]
        pa,pb=u[ed[:,0]]*1.5e-4,u[ed[:,1]]*1.5e-4; ln=np.linalg.norm(pa-pb,axis=1); mid=(pa+pb)/2; th=np.arccos(np.clip((n[t1]*n[t2]).sum(1),-1,1)); th=np.minimum(th,np.pi-th) if False else th
        on=(away(pa[:,0],pa[:,1],poly)<4e-4)&(away(pb[:,0],pb[:,1],poly)<4e-4); w=np.minimum(np.exp(-(th/.35)**2),np.exp(-(depth(mid)/.003)**2)); w=np.minimum(w,np.where(on,.3,1)); w=np.maximum(w,.012)*(1+(away(mid[:,0],mid[:,1],poly)/.03)**2)
        cap=np.maximum(1,(ln*w*2e5)).astype(np.int64); cls=np.where(src,0,np.where(snk,1,2)); fr=np.nonzero(cls==2)[0]; num=np.zeros(m,int); num[fr]=np.arange(len(fr))+2; num[src]=0; num[snk]=1
        A,B=num[t1],num[t2]; k=A!=B; A,B,cap=A[k],B[k],cap[k]; N=len(fr)+2; G=coo_matrix((np.concatenate([cap,cap]),(np.concatenate([A,B]),np.concatenate([B,A]))),shape=(N,N)).tocsr(); G.data=np.minimum(G.data,2**30); G=G.astype(np.int32)
        fl=maximum_flow(G,0,1); R=G-fl.flow; R.data=np.maximum(R.data,0); R.eliminate_zeros(); reach=np.zeros(N,bool); reach[breadth_first_order(R,0,return_predecessors=False)]=True
        lab=reach[num]&~snk|src
        # loose bits of a crossing part that hang on neither side go by where they are
        alone=np.setdiff1d(fr,np.concatenate([t1,t2])); lab[alone]=inn[alone]
        p=0
        for i,k in ids: door[i][k]=lab[p:p+len(k)]; p+=len(k)
        cuts=float(fl.flow_value)/2e5
    area=sum((F[i][3]*v).sum() for i,v in door.items()); log('   door %s by outline: %d whole, %d small, %d mirror bits, %d parted, cut %.2f, %.2f m2'%('L' if s<0 else 'R',whole.sum(),small.sum(),mir.sum(),cross.sum(),cuts,area))
    for i,v in door.items(): b.key[i][v]=1 if s<0 else 2
    return np.array([x0,y0,s*np.median(z0)]),np.array([x1,y1,s*np.median(z0)])
