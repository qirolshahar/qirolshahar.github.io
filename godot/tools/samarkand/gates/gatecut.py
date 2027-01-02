# what has to be taken out of the city's pieces and what has to be added to them so that every wall with a gate closes something
import json,math,numpy as np,pickle,collections,time
import os; S=os.environ['WORK']+'/'; t0=time.time()
walls,geo,seg,tris,own=pickle.load(open(S+'geo.pkl','rb')); good,fl,ends,H=pickle.load(open(S+'close.pkl','rb')); kind=pickle.load(open(S+'kind.pkl','rb')); bad=sorted(set(walls)-good-set(pickle.load(open(S+'none.pkl','rb'))))   # (a wall nobody sees belongs to a bridge: it stays)
def row(w):
    (a0,a1),(b0,b1)=ends[w]; l=math.dist(a0,b0); return [(a0[0]+b1[0])/2,(a0[1]+b1[1])/2,(b0[0]-a0[0])/l,(b0[1]-a0[1])/l,l/2,math.dist(a0,a1)/2,H[w][0],H[w][1]]
B=np.array([row(w) for w in bad]); G={w:row(w) for w in good}
need=sorted({w for w,_,_ in fl}); N=np.array([G[w] for w in need])
def inside(v,b,m=.07):
    dx,dz=v[:,0]-b[0],v[:,2]-b[1]; return (abs(dx*b[2]+dz*b[3])<b[4]+m)&(abs(-dx*b[3]+dz*b[2])<b[5]+m)&(v[:,1]>b[6]-.25)&(v[:,1]<b[7]+.25)
idx=json.load(open(S+'wd/idx.json')); cut={}; left=collections.Counter(); src={}; where={}
for d,i,k,ox,oy,oz,n,m,two in idx:
    r=np.fromfile(f'{S}wd/{d}_{i}.bin',np.uint8); o=0
    def take(sz,ty,c):
        global o
        a=np.frombuffer(r[o:o+sz*4*c].tobytes(),ty).reshape(-1,c) if c>1 else np.frombuffer(r[o:o+sz*4].tobytes(),ty); o+=sz*4*c if c>1 else sz*4; return a
    v=take(n,np.float32,3)+np.array([ox,oy,oz],np.float32); nn=take(n,np.float32,3); c=take(n,np.float32,4); u=take(n,np.float32,2); u2=take(n,np.float32,2) if two else None; x=take(m,np.int32,1).reshape(-1,3)
    lo,hi=v.min(0),v.max(0); cen=v[x].mean(1)
    gone=np.zeros(len(x),bool)
    for j in np.where((B[:,0]>lo[0]-7)&(B[:,0]<hi[0]+7)&(B[:,1]>lo[2]-7)&(B[:,1]<hi[2]+7))[0]:
        q=np.where((abs(cen[:,0]-B[j,0])<7)&(abs(cen[:,2]-B[j,1])<7))[0]
        if not len(q): continue
        a=inside(v[x[q]].reshape(-1,3),B[j]).reshape(-1,3).all(1); gone[q[a]]=True; left[bad[j],k]+=int(a.sum())
    if gone.any(): cut[d,i]=np.where(gone)[0]
    if k=='streets': continue
    for j in np.where((N[:,0]>lo[0]-7)&(N[:,0]<hi[0]+7)&(N[:,1]>lo[2]-7)&(N[:,1]<hi[2]+7))[0]:
        q=np.where((abs(cen[:,0]-N[j,0])<7)&(abs(cen[:,2]-N[j,1])<7))[0]
        if not len(q): continue
        a=q[inside(v[x[q]].reshape(-1,3),N[j]).reshape(-1,3).all(1)]
        for t in a:
            z=x[t]; src.setdefault((need[j],k),[]).append((v[z],nn[z],c[z],u[z],u2[z] if two else None))
            if k in('wall','roof'): where.setdefault((need[j],k),(d,i))
print('read',round(time.time()-t0,1),'pieces with cuts',len(cut),'triangles',sum(len(x) for x in cut.values()))
print('nothing to see of',sum(1 for w in bad if not left[w,'wall']))
# the added pieces
add=collections.defaultdict(list); sol=[]; miss=collections.Counter()
def side(w,k,nx,nz):
    """the tallest upright face of the wall that looks that way: how its picture and its light lie on it"""
    best=None
    for v,nn,c,u,u2 in src.get((w,k),[]):
        if abs(nn[0][1])>.3 or nn[0][0]*nx+nn[0][2]*nz<.9: continue
        h=v[:,1].max()-v[:,1].min()
        if best is None or h>best[0]+.01: best=(h,[(v,c,u,u2)],v[:,1].min())
        elif abs(h-best[0])<.01 and abs(v[:,1].min()-best[2])<.02: best[1].append((v,c,u,u2))
    return best
fronts={w:kind[w][0] if kind[w] else None for w in need}
U=[]
for d in('','2','3'): U+=[[*z,'samarkand'+d] for z in json.load(open(S+'wd/units_samarkand%s.json'%d))]
for w,i,q in fl:
    b=G[w]; y0,y1=b[6],b[7]; e0,f0,f1,e1=q; sg=-1 if i==0 else 1; out=(b[2]*sg,b[3]*sg); mid=((e0[0]+e1[0])/2,(e0[1]+e1[1])/2)
    if (w,'wall') not in where: miss['no wall mesh']+=1; continue
    for p,r_,oth in((e0,f0,e1),(e1,f1,e0)):
        # outward: from the other corner to this one
        nx,nz=p[0]-oth[0],p[1]-oth[1]; l=math.hypot(nx,nz); nx/=l; nz/=l
        W=side(w,'wall',nx,nz); St=side(w,'street',nx,nz); nm=U[fronts[w]][0] if fronts[w] is not None else ''
        pic=St if St and nm[:3]=='hov' else None; F=pic or W or side(w,'wall',-nx,-nz); L=St or W or F
        if not F: miss['no face']+=1; continue
        V=np.concatenate([a for a,*_ in F[1]]); cu=np.concatenate([a[2] for a in F[1]]); col=F[1][0][1][0]; s=V[:,0]*out[0]+V[:,2]*out[1]; A=np.c_[s,V[:,1],np.ones(len(s))]; M,*_=np.linalg.lstsq(A,cu,rcond=None)
        V2=np.concatenate([a for a,*_ in L[1]]); l2=np.concatenate([a[3] for a in L[1]]); s2=V2[:,0]*out[0]+V2[:,2]*out[1]; near=s2>s2.max()-.05; top=V2[:,1]>V2[:,1].mean()
        if not (near&top).any() or not (near&~top).any(): miss['no light']+=1; continue
        lt,lb=l2[near&top][0],l2[near&~top][0]
        sp=p[0]*out[0]+p[1]*out[1]; d_=math.dist(p,r_)
        P=[(p,y0,0,lb),(p,y1,0,lt),(r_,y1,d_,lt),(r_,y0,d_,lb)]
        dx,dz=r_[0]-p[0],r_[1]-p[1]; n_=np.array([-dz,0,dx])/max(d_,1e-6); n_=n_ if n_[0]*nx+n_[2]*nz>0 else -n_
        vs=[]
        for (pp,y,ds,li) in P: uv=np.array([sp+ds,y,1])@M; vs.append([pp[0],y,pp[1],*n_,*col,*uv,*li])
        a,b_,c_=(np.array(vs[k][:3]) for k in(0,1,2)); order=(0,1,2,0,2,3) if np.dot(np.cross(c_-a,b_-a),n_)>0 else (0,2,1,0,3,2)
        # (the engine's front side is the one whose corners run clockwise)
        add[where[w,'wall']]+= [vs[k] for k in order]; sol+= [[w,*vs[k][:3]] for k in order]
    if (w,'roof') in where:
        r=[t for t in src[w,'roof'] if t[1][0][1]>.9]
        if r:
            col=r[0][2][0]; y=max(t[0][:,1].max() for t in r); vs=[[pp[0],y,pp[1],0,1,0,*col,pp[0]/3,pp[1]/3,0,0] for pp in(e0,f0,f1,e1)]; a,b_,c_=(np.array(vs[k][:3]) for k in(0,1,2)); order=(0,1,2,0,2,3) if np.cross(c_-a,b_-a)[1]>0 else (0,2,1,0,3,2)
            add[where[w,'roof']]+= [vs[k] for k in order]; sol+= [[w,*vs[k][:3]] for k in order]
    else: miss['no cap']+=1
print('added to',len(add),'triangles',sum(len(x)//3 for x in add.values()),dict(miss))
# the street fronts in full shape
un=collections.defaultdict(list)
for w in bad:
    for k in kind[w]: un[U[k][-1],U[k][1]].append(U[k][2])
print('fronts taken out',sum(map(len,un.values())))
# the solid walls
so=collections.defaultdict(list)
BT=[t for w in bad for k in geo[w][0] for t in tris[k]]
T=[]; off={}
sidx=json.load(open(S+'sol/idx.json')); n0=0
for d,i,k,ox,oy,oz,n in sidx:
    if k!='walls': continue
    t=np.fromfile(f'{S}sol/{d}_{i}.bin',np.float32).reshape(-1,3,3)+np.array([ox,oy,oz],np.float32); off[d,i]=(n0,len(t),t.reshape(-1,3).min(0),t.reshape(-1,3).max(0)); n0+=len(t); T.append(t)
T=np.concatenate(T); gone=np.zeros(len(T),bool); gone[BT]=True; c=T.mean(1); k=np.argsort(c[:,0]); cx=c[k,0]
for b in B:
    q=k[np.searchsorted(cx,b[0]-7):np.searchsorted(cx,b[0]+7)]; q=q[abs(c[q,2]-b[1])<7]; gone[q[inside(T[q].reshape(-1,3),b).reshape(-1,3).all(1)]]=True
sadd=collections.defaultdict(list); body={}
for w in need: q=tris[geo[w][0][0]][0]; body[w]=own[q][:2]
for w,*p in sol: sadd[body[w]].append(p)
print('solid out',int(gone.sum()),'in',len(sol)//3)
# the small things on them
lf=pickle.load(open(S+'lifenear.pkl','rb')); life=collections.defaultdict(set)
for d,i,c_,w,fr,sz,y,ac in lf:
    if fr>=.5 or (max(sz)<=1.6 and ac<.45): life[d,i].add(c_)
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
O=S+'out/'; import os; os.makedirs(O,exist_ok=True); man={'city':{},'solid':{},'units':{},'life':{}}
for (d,i) in set(cut)|set(add):
    a=np.array(add.get((d,i),[]),np.float32).reshape(-1,14); org=next(np.array(z[3:6]) for z in idx if z[0]==d and z[1]==i); 
    if len(a): a=a.copy(); a[:,:3]-=org
    cut.get((d,i),np.zeros(0,int)).astype(np.int32).tofile(O+f'c_{d}_{i}.cut'); a.astype(np.float32).tofile(O+f'c_{d}_{i}.add'); man['city'].setdefault(d,[]).append(i)
for d,i,k,ox,oy,oz,n in sidx:
    if k!='walls': continue
    o,m,*_=off[d,i]; g=np.where(gone[o:o+m])[0]; a=np.array(sadd.get((d,i),[]),np.float32).reshape(-1,3)-np.array([ox,oy,oz],np.float32)
    if len(g) or len(a): g.astype(np.int32).tofile(O+f's_{d}_{i}.cut'); a.astype(np.float32).tofile(O+f's_{d}_{i}.add'); man['solid'].setdefault(d,[]).append(i)
for (d,i),q in un.items(): man['units'].setdefault(d,{})[str(i)]=sorted(set(q))
nl=0
for d,i,ox,oy,oz,n,m in json.load(open(S+'idx.json')):
    if (d,i) not in life: continue
    r=np.fromfile(fS+'{d}_{i}.bin',np.uint8); v=np.frombuffer(r[:n*12].tobytes(),np.float32).reshape(-1,3)+np.array([ox,oy,oz],np.float32); x=np.frombuffer(r[n*12:].tobytes(),np.int32).reshape(-1,3)
    _,inv=np.unique(np.round(v,3),axis=0,return_inverse=True); inv=inv.ravel(); X=inv[x]; M=inv.max()+1; nc,lab=connected_components(coo_matrix((np.ones(len(X)*2),(np.r_[X[:,0],X[:,1]],np.r_[X[:,1],X[:,2]])),shape=(M,M)),directed=False)
    g=np.where(np.isin(lab[X[:,0]],list(life[d,i])))[0]; g.astype(np.int32).tofile(O+f'l_{d}_{i}.cut'); man['life'].setdefault(d,[]).append(i); nl+=len(g)
print('small things: triangles out',nl)
json.dump(man,open(O+'man.json','w')); pickle.dump((bad,B),open(S+'badrows.pkl','wb')); print(round(time.time()-t0,1),'s')
