# grips.py : how his own hands close on his own guns. The skinned hand (its real surface) is laid on the gun and every joint
# is turned until palm and finger pads rest on it without going in. -> out/ushlash.json (hand in the gun's frame, joints' turns), p/grips.png
import json,sys,numpy as np; from scipy.optimize import least_squares; from scipy.spatial.transform import Rotation as Ro; from scipy.spatial import cKDTree; from scipy import ndimage as nd
sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from guns import gun
r=np.load('out/rig.npz',allow_pickle=True); names=[str(x) for x in r['names']]; par=r['par']; G=r['G']; s=np.load('out/part_skin.npz',allow_pickle=True); P,N,T,J,W=s['P'],s['N'],s['T'],s['J'],s['W']; H=.0012
FN=('Thumb','Index','Middle','Ring','Pinky')
class Hand:
    def __init__(h,side):
        h.side=side; h.b=[names.index(side+'Hand')]+[names.index(f'{side}Hand{f}{i}') for f in FN for i in(1,2,3)]; h.fa=[names.index(side+x) for x in('ForeArm','ForeArmTwist','ForeArmTwist2')]; Hi=np.linalg.inv(G[h.b[0]]); pos={b:k for k,b in enumerate(h.b)}
        A=np.zeros((len(P),16)); 
        for q in range(4):
            for b,k in pos.items(): A[:,k]+=np.where(J[:,q]==b,W[:,q],0)
            for b in h.fa: A[:,0]+=np.where(J[:,q]==b,W[:,q],0)
        hp=(P-G[h.b[0]][:3,3])@G[h.b[0]][:3,:3]; k=(A.sum(1)>.98)&(hp[:,0]>-.05); h.idx=np.where(k)[0]; h.A=A[k]/A[k].sum(1)[:,None]; h.V=np.c_[hp[k],np.ones(k.sum())]; h.N=N[k]@G[h.b[0]][:3,:3]; m=np.full(len(P),-1); m[h.idx]=np.arange(k.sum()); t=m[T]; h.T=t[(t>=0).all(1)]
        h.R=[Hi@G[b] for b in h.b]; h.IB=[np.linalg.inv(x) for x in h.R]; h.L=[None]+[np.linalg.inv(h.R[pos[par[b]]])@h.R[pos[b]] for b in h.b[1:]]; h.p=[0]+[pos[par[b]] for b in h.b[1:]]; h.dom=h.A.argmax(1)
        h.z=1. if side=='Right' else -1.   # the hand's +Z is the thumb's side on the right, the little finger's on the left
        h.pad=[np.where((h.dom==k)&((h.N@h.R[k][:3,1])>.45))[0] for k in range(16)]; h.pad[0]=np.where((h.dom==0)&(h.N[:,1]>.55)&(h.V[:,0]>.03)&(h.V[:,0]<.115))[0]
        for f in range(1,5): h.pad[1+3*f+2]=np.array([v for v in h.pad[1+3*f+2] if (h.R[1+3*f+2][:3,0]@(h.V[v,:3]-h.R[1+3*f+2][:3,3]))>.006])
    def fk(h,j):   # j: 15 rotvecs in each joint's own rest frame
        M=[np.eye(4)]; X=[np.eye(4)]
        for k in range(1,16): D=np.eye(4); D[:3,:3]=Ro.from_rotvec(j[k-1]).as_matrix(); g=X[h.p[k]]@h.L[k]@D; X.append(g); M.append(g@h.IB[k])
        return np.stack(M),X
    def skin(h,j,R,t):
        M,X=h.fk(j); v=np.einsum('vb,bij,vj->vi',h.A,M,h.V,optimize=True)[:,:3]; n=np.einsum('vb,bij,vj->vi',h.A,M[:,:3,:3],h.N,optimize=True); n/=np.linalg.norm(n,axis=1)[:,None]+1e-9; return v@R.T+t,n@R.T,X
def surface(p,t,h=.0009):
    q=[]; 
    for a in t:
        e=p[a]; n=int(max(np.linalg.norm(e[1]-e[0]),np.linalg.norm(e[2]-e[0]),np.linalg.norm(e[2]-e[1]))/h)+1; i,j=np.meshgrid(np.arange(n+1),np.arange(n+1)); k=i+j<=n; u,v=i[k]/n,j[k]/n; q.append(e[0]+u[:,None]*(e[1]-e[0])+v[:,None]*(e[2]-e[0]))
    return np.concatenate(q)
class Field:   # signed distance round one part of a gun
    def __init__(f,p,t,lo,hi,hull=False):
        f.lo=np.array(lo); n=np.ceil((np.array(hi)-lo)/H).astype(int); q=((surface(p,t)-f.lo)/H); q=np.round(q).astype(int); k=((q>=0)&(q<n)).all(1); occ=np.zeros(n,bool); occ[tuple(q[k].T)]=True
        if hull:   # a guard with slots and a tube inside is solid for a hand
            import cv2
            def ch(m): q=np.argwhere(m)[:,::-1].astype(np.int32); o=np.zeros(m.shape,np.uint8); cv2.fillConvexPoly(o,cv2.convexHull(q),1); return o>0
            for k in range(occ.shape[2]):
                if occ[...,k].sum()>3: occ[...,k]=ch(occ[...,k])
        occ=nd.binary_closing(np.pad(occ,3),iterations=2)[3:-3,3:-3,3:-3]|occ; free=~occ; lab,c=nd.label(free); keep=np.zeros(c+1,bool); [keep.__setitem__(np.unique(lab[x]),True) for x in((0,),(-1,),(slice(None),slice(None),0),(slice(None),slice(None),-1),(slice(None),-1),(slice(None),0))]; keep[0]=False; out=keep[lab]; f.d=(nd.distance_transform_edt(out)-nd.distance_transform_edt(~out))*H+.5*H*np.where(out,-1,1)
    def __call__(f,x): c=((x-f.lo)/H).T; return nd.map_coordinates(f.d,c,order=1,mode='nearest')
class Skin2:   # the other hand as an obstacle
    def __init__(f,v,n): f.t=cKDTree(v); f.v=v; f.n=n
    def __call__(f,x): d,i=f.t.query(x,k=4); s=((x[:,None]-f.v[i])*f.n[i]).sum(2); return np.where(d[:,0]>.02,d[:,0],s.mean(1))
LIM={0:[(-.5,.9),(-.2,1.2),(-.2,1.2)],1:[(-.25,1.45),(0,1.75),(0,1.1)]}
def solve(h,fields,R0,p_hand,p_gun,start,index=None,thumb=None,palm=1.,rot_w=.35,tips=None,tw=90,pw=1.,seed=None,it=60,fix=None,skip=(),pull=None):
    """R0: the hand's axes in the gun's frame; the hand's point p_hand is first put on p_gun; index/thumb: where the pad must rest"""
    x0=np.concatenate([np.zeros(6),start]) if seed is None else seed.copy(); t0=np.array(p_gun)-R0@np.array(p_hand)
    def un(x):
        R=R0@Ro.from_rotvec(x[:3]).as_matrix(); t=t0+R0@x[3:6]*.05; j=np.zeros((15,3)); q=x[6:]
        j[0]=[q[0],q[1],q[2]]; j[1,2]=q[3]; j[2,2]=q[4]
        for f in range(4): a=q[5+4*f:9+4*f]; j[3+3*f]=[0,a[3],a[0]]; j[4+3*f,2]=a[1]; j[5+3*f,2]=a[2]
        return R,t,j
    sub=np.arange(len(h.V)) if len(h.V)<900 else np.arange(0,len(h.V),2); pads=[p for p in h.pad]
    def fun(x):
        R,t,j=un(x); v,n,X=h.skin(j,R,t); d=np.min([f(v) for f in fields],0); out=[np.minimum(d[sub]+.0008,0)*900]
        for k,p in enumerate(pads):
            if len(p)==0 or k in skip: continue
            w=palm*60 if k==0 else 120*pw; e=np.clip(d[p],0,.03); out.append(w*np.sqrt(e+1e-6)*np.sqrt(e+1e-6)/np.sqrt(len(p))*3)
        q=x[6:]; out+= [x[:3]*rot_w*6,x[3:6]*1.0,(q-start)*.25]
        lo,hi=[],[]
        for f in range(4): a=q[5+4*f:9+4*f]; out.append([np.maximum(a[0]-1.45,0)*8,np.minimum(a[0]+.25,0)*8,np.maximum(a[1]-1.8,0)*8,np.minimum(a[1],0)*8,np.maximum(a[2]-1.1,0)*8,np.minimum(a[2],0)*8,a[3]*2.2,(a[2]-.62*a[1])*1.2])
        out.append(np.array([np.maximum(abs(q[0])-.5,0),np.maximum(abs(q[1])-.7,0),np.maximum(abs(q[2])-.8,0),np.minimum(q[3]+.15,0),np.maximum(q[3]-1.,0),np.minimum(q[4]+.25,0),np.maximum(q[4]-1.2,0)])*9)
        if index is not None: c=v[pads[6]].mean(0); out.append((c-index)*400)
        if thumb is not None: c=v[pads[3]].mean(0); out.append((c-thumb)*220)
        if tips is not None:
            for f in range(4): out.append((v[pads[6+3*f]].mean(0)-tips[f])*tw)
        if pull is not None: out.append(pull(v,n,X,R,t))
        z=np.concatenate([np.ravel(o) for o in out]); return z
    ac=None
    if fix is not None:
        fr=np.ones(len(x0),bool); fr[fix]=False; g=lambda y:fun(np.where(fr,np.bincount(np.where(fr)[0],y,len(x0)),x0)); s_=least_squares(g,x0[fr],method='trf',max_nfev=it,diff_step=1e-4); x=x0.copy(); x[fr]=s_.x
    else: s_=least_squares(fun,x0,method='trf',max_nfev=it,diff_step=1e-4); x=s_.x
    R,t,j=un(x); v,n,X=h.skin(j,R,t); d=np.min([f(v) for f in fields],0)
    print(h.side,'cost %.2f'%s_.cost,'in %.1f mm (%.1f%%)'%(-d.min()*1000,100*(d<-.002).mean()),'pads mm',[round(float(np.abs(d[p]).mean()*1000),1) if len(p) else None for p in pads],'turn',np.round(np.degrees(x[:3]),0)); return x,R,t,j,v,n,s_.cost
def pack(h,R,t,j): 
    q=[]
    for k in range(1,16): L=h.L[k][:3,:3]@Ro.from_rotvec(j[k-1]).as_matrix(); q.append([round(float(a),5) for a in Ro.from_matrix(L).as_quat()])
    return dict(r=[round(float(a),5) for a in Ro.from_matrix(R).as_quat()],o=[round(float(a),5) for a in t],q=q)
def curl(a,b,c,thumb=(0,0,0,.2,.2),ix=None): s=list(thumb); [s.extend((ix if (f==0 and ix) else (a,b,c))+(0.,)) for f in range(4)]; return np.array(s,float)
def axes(along,palm): x=np.array(along,float); x/=np.linalg.norm(x); y=np.array(palm,float); y-=x*(x@y); y/=np.linalg.norm(y); return np.stack([x,y,np.cross(x,y)],1)
if __name__=='__main__':
    Rh,Lh=Hand('Right'),Hand('Left'); out={}; keep={}
    gp,gt,_=gun('glock'); F=Field(gp,gt,(-.06,-.16,-.11),(.06,.05,.17)); print('glock field',F.d.min(),F([[0,-.07,-.02],[0,-.045,.055],[.02,-.07,-.02]]))
    off=lambda x:np.concatenate([x[:11],[.05,.12,.06,0],x[15:]]); FX=list(range(11))+list(range(15,27)); th=(0,.3,.2,.4,.4)
    # right hand, pistol: the grip's back in the web of the thumb, high under the beavertail, trigger finger's pad on the trigger
    R0=axes((.30,-.36,.88),(.90,.02,-.30)); a=solve(Rh,[F],R0,(.080,.024,.010),(-.004,-.055,-.036),curl(1.0,1.2,.7,th,(.35,.9,.4)),index=np.array([-.001,-.041,.0425]),thumb=np.array([.013,-.029,.040]),palm=2.,rot_w=.5)
    x=a[0]; out['glock_R']=pack(Rh,*a[1:4]); keep['gR']=a
    b=solve(Rh,[F],R0,(.080,.024,.010),(-.004,-.055,-.036),off(x)[6:],index=np.array([-.012,-.020,.075]),seed=off(x),fix=FX,it=40); out['glock_R_off']=pack(Rh,*b[1:4]); keep['gRo']=b
    B=Skin2(a[4],a[5]); th2=np.array([.013,-.031,.066]); TP=np.array([[-.034,-.062,.032],[-.034,-.074,.024],[-.033,-.087,.016],[-.030,-.099,.010]])
    c=[solve(Lh,[F,B],axes(al,pa),(.115,.022,.0),(.036,-.068,.030),curl(*cu,.5,(0,.1,0,.1,.1)),thumb=th2,palm=1.,rot_w=1.2,tips=TP,pw=1.6) for al,pa,cu in(((-.45,-.12,.88),(-.85,.10,-.45),(.7,1.1)),((-.62,-.05,.78),(-.78,.12,-.60),(.9,1.1)),((-.30,-.25,.90),(-.93,.1,-.3),(1.,1.)))]
    l=c[int(np.argmin([q[-1] for q in c]))]; out['glock_L']=pack(Lh,*l[1:4]); keep['gL']=l
    ap,at,am=gun('ak47'); F2=Field(ap,at,(-.07,-.17,-.10),(.07,.075,.20)); R0=axes((.28,-.22,.93),(.92,.02,-.28))
    a2=solve(Rh,[F2],R0,(.080,.024,.010),(-.004,-.068,-.012),curl(1.0,1.2,.7,th,(.35,.9,.4)),index=np.array([-.001,-.043,.0735]),thumb=np.array([.021,-.052,.036]),palm=2.,rot_w=.5); x=a2[0]; out['ak47_R']=pack(Rh,*a2[1:4]); keep['aR']=a2
    b2=solve(Rh,[F2],R0,(.080,.024,.010),(-.004,-.068,-.012),off(x)[6:],index=np.array([-.020,-.012,.102]),seed=off(x),fix=FX,it=40); out['ak47_R_off']=pack(Rh,*b2[1:4]); keep['aRo']=b2
    F3=Field(ap,at,(-.09,-.10,.17),(.09,.055,.50),True); TA=np.array([[-.027,.020,.388],[-.027,.022,.364],[-.027,.020,.341],[-.026,.012,.319]])
    c=[solve(Lh,[F3],axes(al,(0.05,1,.0)),(.072,.030,.0),(.0,-.030,.345),curl(*cu,.5,(0,.1,0,.2,.2)),thumb=np.array([.027,.010,zt]),palm=1.5,rot_w=1.5,tips=TA,tw=np.array([60,60,12]),pw=1.6) for al,cu,zt in(((-.78,.12,.61),(1.2,.9),.375),((-.68,.12,.72),(1.1,.8),.38),((-.88,.10,.47),(1.3,.8),.37))]
    l2=c[int(np.argmin([q[-1] for q in c]))]; out['ak47_L']=pack(Lh,*l2[1:4]); keep['aL']=l2
    json.dump(dict(names=[f'{f}{i}' for f in FN for i in(1,2,3)],**out),open('out/ushlash.json','w')); np.savez('out/grips.npz',**{k+'_'+n:v for k,a in keep.items() for n,v in zip('xRtjvn',a)},RT=Rh.T,LT=Lh.T)
