# where the new, real-sized shelters can stand: 7.4 x 2.0 m, back to the houses, open to the road, nothing in the way
import json,math,sys,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/bebip/'
o=json.load(open(S+'sd.json')); idx=json.load(open(S+'sol/idx.json'))
G=[];W=[]
for d,i,k,ox,oy,oz,n in idx:
    t=np.fromfile(f'{S}sol/{d}_{i}.bin',np.float32).reshape(-1,3,3)+np.array([ox,oy,oz],np.float32)
    (G if k=='ground' else W).append(t)
G=np.concatenate(G); W=np.concatenate(W)
def box(T): return T[:,:,0].min(1),T[:,:,0].max(1),T[:,:,2].min(1),T[:,:,2].max(1)
gb=box(G); wb=box(W)
def near_t(T,b,x,z,r): m=(b[0]<x+r)&(b[1]>x-r)&(b[2]<z+r)&(b[3]>z-r); return T[m]
def hts(T,x,z,top=None):
    a,b,c=T[:,0],T[:,1],T[:,2]; d=(b[:,2]-c[:,2])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,2]-c[:,2]); ok=np.abs(d)>1e-9; a,b,c,d=a[ok],b[ok],c[ok],d[ok]
    u=((b[:,2]-c[:,2])*(x-c[:,0])+(c[:,0]-b[:,0])*(z-c[:,2]))/d; v=((c[:,2]-a[:,2])*(x-c[:,0])+(a[:,0]-c[:,0])*(z-c[:,2]))/d; m=(u>=-1e-4)&(v>=-1e-4)&(u+v<=1.0001)
    return (u*a[:,1]+v*b[:,1]+(1-u-v)*c[:,1])[m]
T=np.array(o['trees']).reshape(-1,14); tr=T[:,[1,2,3]]
things=[('lamp',tr)]
posts=[]
for k in o:
    if k.startswith('p_') and not k[2:] in('st',) and not k[2:].startswith('fl') : 
        a=np.array(o[k]).reshape(-1,5)
        posts.append(np.c_[a[:,0],a[:,2],np.full(len(a),{'be':1.0,'fc':1.1,'ra':1.1,'pf':1.1,'bz':1.6,'bc':1.6}.get(k[2:],.15))])
posts=np.concatenate(posts); 
E_=o['edges']; segs=[]
for i,e in enumerate(E_):
    p=e['p']
    for a in range(0,len(p)-2,2): segs.append((i,*p[a:a+4]))
sg=np.array(segs)
def near(x,z):
    dx,dz=sg[:,3]-sg[:,1],sg[:,4]-sg[:,2]; L=dx*dx+dz*dz+1e-9; t=np.clip(((x-sg[:,1])*dx+(z-sg[:,2])*dz)/L,0,1); qx,qz=sg[:,1]+dx*t,sg[:,2]+dz*t; return np.hypot(x-qx,z-qz),qx,qz,dx/np.sqrt(L),dz/np.sqrt(L)
ws=np.array([e['w'] for e in E_])
ends=np.array([[*e['p'][:2]] for e in E_]+[[*e['p'][-2:]] for e in E_])
def try_(x,z,ax,az,TG,TW):       # a: the way to the road
    # footprint in local: along u (2D right), a
    ux,uz=-az,ax; bad=0
    d=ends-np.array([x,z]); 
    if np.hypot(d[:,0],d[:,1]).min()<17: bad+=3
    for P,r in((tr[:,[0,2]],.35),(posts[:,:2],None)):
        q=P-np.array([x,z]); l=q@np.array([ux,uz]); f=q@np.array([ax,az]); rr=r if r else posts[:,2]
        bad+=int(((np.abs(l)<3.9+rr)&(f>-1.15-rr)&(f<1.2+rr)).sum())*2+.12*int(((np.abs(l)<3.9+rr)&(f>=1.2+rr)&(f<2.9)).sum())*(r is None)
    hs=[]
    for l in(-3.6,-1.2,1.2,3.6):
        for f in(-.9,.1,1.0):
            h=hts(TG,x+ux*l+ax*f,z+uz*l+az*f)
            if not len(h): return None
            hs.append(h[np.argmin(np.abs(h-y0))])
    hs=np.array(hs); 
    # walls: any triangle that reaches into the room of it
    if len(TW):
        R=np.array([[ux,0,uz],[0,1,0],[ax,0,az]]); P=(TW-np.array([x,hs.mean(),z]))@R.T
        m=(P[:,:,0].max(1)>-3.9)&(P[:,:,0].min(1)<3.9)&(P[:,:,2].max(1)>-1.25)&(P[:,:,2].min(1)<1.3)&(P[:,:,1].max(1)>.15)&(P[:,:,1].min(1)<2.8)
        for t in P[m]:                                  # sampled over the triangle
            n_=max(2,int(max(np.ptp(t[:,0]),np.ptp(t[:,2]),np.ptp(t[:,1]))/.3)); g=np.array([(i/n_,j/n_) for i in range(n_+1) for j in range(n_+1-i)]); s=t[0]+g[:,:1]*(t[1]-t[0])+g[:,1:]*(t[2]-t[0])
            if ((np.abs(s[:,0])<3.9)&(s[:,2]>-1.25)&(s[:,2]<1.3)&(s[:,1]>.15)&(s[:,1]<2.8)).any(): bad+=4; break
    return bad,hs
out=[]
for s in o['stops']:
    x0,y0,z0=s[0],s[1],s[2]; dd,qx,qz,tx,tz=near(x0,z0); wi=ws[sg[:,0].astype(int)]
    # the road it belongs to: near, and running along the old shelter
    lx,lz=math.cos(s[3]),math.sin(s[3]); al=np.abs(tx*lx+tz*lz); cost=(dd-wi/2)+(1-al)*30+(dd>30)*99; b=int(np.argmin(cost)); w=wi[b]
    ax,az=(qx[b]-x0)/dd[b],(qz[b]-z0)/dd[b]
    TG=near_t(G,gb,x0,z0,46); TW=near_t(W,wb,x0,z0,46); best=None
    for st in sorted(range(-40,41),key=abs):
        # along the road itself, 2.6 m behind its kerb
        px,pz=x0+tx[b]*st,z0+tz[b]*st; d2,q2x,q2z,t2x,t2z=near(px,pz); m=sg[:,0]==sg[b,0]; j=int(np.argmin(np.where(m,d2,1e9))); 
        if d2[j]<.5: continue
        a2=((q2x[j]-px)/d2[j],(q2z[j]-pz)/d2[j]); sd=a2[0]*ax+a2[1]*az
        if sd<.5: continue
        for back in(2.6,2.3,3.0):
            cx,cz=q2x[j]-a2[0]*(w/2+back),q2z[j]-a2[1]*(w/2+back)
            dk=near(cx,cz)[0]-wi/2
            if dk.min()<1.5: continue                   # not in another street
            r=try_(cx,cz,a2[0],a2[1],TG,TW)
            if r is None: continue
            bad,hs=r; A=np.c_[[l for l in(-3.6,-1.2,1.2,3.6) for _ in range(3)],[f for _ in range(4) for f in(-.9,.1,1.0)],np.ones(12)]; sl=np.linalg.lstsq(A,hs,rcond=None)[0]
            score=bad*10+abs(st)*.15+abs(sl[0])*60+np.ptp(hs)*6+abs(back-2.6)
            if best is None or score<best[0]: best=(score,cx,float(hs.max()),cz,a2[0],a2[1],bad,round(float(np.ptp(hs)),2),round(float(sl[0]),3),st,round(float(hs.min()),2),E_[int(sg[b,0])]['n'])
        if best and best[0]<1.2+abs(st)*.15: break
    out.append(best and [*best]); print(len(out)-1,s[0],s[2],best and [best[6:],round(best[0],1)],flush=True)
json.dump(out,open(S+'place.json','w'))
