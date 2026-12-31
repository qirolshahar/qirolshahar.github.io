# hues.py W FULL.PKL AERIALDIR : every house its own colours. Its roof has the colour the picture from above shows at that very place;
#   the houses behind the streets, which no photograph shows, are painted as the quarters of Samarkand are: lime white, clay, blue-washed, ochre, brick.
# (what the street photographs did show stays as it is)
import sys,json,math,os,pickle,random,collections,numpy as np,cv2,shapely
from shapely.geometry import Polygon,Point
from shapely.strtree import STRtree
from PIL import Image
W_,PKL,AIR=sys.argv[1:4]; D=pickle.load(open(PKL,'rb')); TM=json.load(open(W_+'/out/tmed.json')); L=json.load(open(W_+'/out/layout2.json')); INF=D['inf'][1]
if D.get('hues'): sys.exit('has its colours already')
lin=lambda c: np.where(np.asarray(c)<=.04045,np.asarray(c)/12.92,((np.asarray(c)+.055)/1.055)**2.4)
# ---- the picture from above
Z=18; n=2**Z; C={}
def tile(i,j):
    if (i,j) not in C:
        p=f'{AIR}/{i}_{j}.jpg'; C[i,j]=np.asarray(Image.open(p).convert('RGB')) if os.path.exists(p) else np.zeros((256,256,3),np.uint8)
        if len(C)>900: C.pop(next(iter(C)))
    return C[i,j]
def px(x,z): s=np.sin(np.radians(39.6530-z/110990)); return (66.9660+x/85707.86+180)/360*n*256,(.5-np.log((1+s)/(1-s))/(4*math.pi))*n*256
def win(a,b,c,d):
    I=np.zeros((d-b,c-a,3),np.uint8)
    for i in range(a//256,(c-1)//256+1):
        for j in range(b//256,(d-1)//256+1):
            t=tile(i,j); X0,Y0=max(a,i*256),max(b,j*256); X1,Y1=min(c,i*256+256),min(d,j*256+256); I[Y0-b:Y1-b,X0-a:X1-a]=t[Y0-j*256:Y1-j*256,X0-i*256:X1-i*256]
    return I
KIND=[k for k in('zinc','slate','red','flat') if k in D['roof']]; FACE=collections.defaultdict(list)
for k in KIND:
    v,uv,f=D['roof'][k][:3]; f=np.asarray(f).reshape(-1,3); hb=np.asarray(D['roofb'][k])[f[:,0]]; X,Y=px(np.asarray(v,float)[:,0],np.asarray(v,float)[:,2]); P=np.stack([X,Y],1)[f]; o=np.argsort(hb,kind='stable'); u,s=np.unique(hb[o],return_index=True)
    for h,a,b in zip(u,s,list(s[1:])+[len(o)]): FACE[int(h)].append(P[o[a:b]])
HS=sorted(FACE); M={}
for h in HS:
    P=np.concatenate(FACE[h]); a,b=np.floor(P.reshape(-1,2).min(0)).astype(int); c,d=np.ceil(P.reshape(-1,2).max(0)).astype(int)+1
    if c-a>700 or d-b>700: continue
    m=np.zeros((d-b,c-a),np.uint8)
    for t in P: cv2.fillConvexPoly(m,np.round((t-[a,b])*16).astype(np.int32),1,lineType=8,shift=4)
    e=cv2.erode(m,np.ones((3,3),np.uint8)); e=e if e.sum()>=12 else m
    M[h]=(a,b,c,d,e.astype(bool))
# how the picture lies against the map: the shift at which roofs are most of one colour
cells=collections.defaultdict(list)
for h,(a,b,c,d,m) in M.items():
    if h<INF and 60<m.sum()<4000: cells[(a//520,b//520)].append(h)
SH={}; R=random.Random(4); off=range(-8,9,2)
for k,hs in cells.items():
    if len(hs)<8: continue
    hs=R.sample(hs,min(len(hs),45)); sc=np.zeros((len(off),len(off)))
    for h in hs:
        a,b,c,d,m=M[h]; I=win(a-8,b-8,c+8,d+8).astype(np.float32).mean(2); I=cv2.GaussianBlur(I,(0,0),.8)
        for i,dy in enumerate(off):
            for j,dx in enumerate(off): q=I[8+dy:8+dy+m.shape[0],8+dx:8+dx+m.shape[1]][m]; sc[i,j]+=np.minimum(q.std(),40)
    sc=cv2.GaussianBlur(sc,(0,0),.7); i,j=np.unravel_index(sc.argmin(),sc.shape); SH[k]=(off[j],off[i],float(sc[4,4]-sc.min())/len(hs))
dx0,dy0=[float(np.median([s[q] for s in SH.values() if s[2]>.6] or [0])) for q in(0,1)]; print('the picture lies off by px',dx0,dy0,'cells',len(SH))
def shift(a,b):
    s=SH.get((a//520,b//520)); return (s[0],s[1]) if s and s[2]>.6 and abs(s[0]-dx0)<=4 and abs(s[1]-dy0)<=4 else (int(round(dx0)),int(round(dy0)))
COL={}; PLACE={}
for h,(a,b,c,d,m) in M.items():
    sx,sy=shift(a,b); q=win(a+sx,b+sy,c+sx,d+sy)[m].astype(np.float32); PLACE[h]=((a+c)/2,(b+d)/2)
    r,g,b_=q.T; lum=q@np.array([.30,.59,.11],np.float32); ok=~((g>r*1.02)&(g>b_*1.10))&(lum>34)
    if ok.sum()<max(8,.34*len(q)): continue
    q=q[ok]; lum=lum[ok]; lo,hi=np.percentile(lum,[42,88]); q=q[(lum>=lo)&(lum<=hi)]; c_=lin(np.median(q,0)/255.); COL[h]=c_
print('roofs',len(HS),'seen from above',len(COL))
ks=list(COL); K=np.array([PLACE[h] for h in ks]); from_=__import__('scipy.spatial',fromlist=['cKDTree']).cKDTree(K)
for h in HS:
    if h in COL or h not in PLACE: continue
    i=from_.query(PLACE[h],k=6)[1]; COL[h]=COL[ks[int(R.choice(list(i)))]]
def vivid(c,k): g=float(np.dot(c,[.30,.59,.11])); return np.maximum(g+(np.asarray(c)-g)*k,.004)
BASE={'zinc':(.26,.279,.281),'slate':(.152,.142,.133),'flat':(.060,.056,.052)}
new=collections.defaultdict(lambda:[[],[],[],[],[],0]); cnt=collections.Counter()
for k in ('zinc','slate','red'):
    if k not in D['roof']: continue
    v,uv,f=D['roof'][k][:3]; v=np.asarray(v); uv=np.asarray(uv); f=np.asarray(f).reshape(-1,3); hb=np.asarray(D['roofb'][k]); hf=hb[f[:,0]]; o=np.argsort(hf,kind='stable'); u,s=np.unique(hf[o],return_index=True)
    for h,a,b in zip(u,s,list(s[1:])+[len(o)]):
        ff=f[o[a:b]]; ux,inv=np.unique(ff.ravel(),return_inverse=True); c=COL.get(int(h)); r=random.Random(int(h)*13+5)
        if c is None: c=np.array([.2,.2,.2])
        mx,mn=float(max(c)),float(min(c)); dull=(mx-mn)/mx<.22 and mx<.20 and r.random()<.75; to='slate' if dull else 'zinc'; c=vivid(c,1.18); t=np.minimum(c/np.array(BASE[to]),4.); cnt[to]+=1
        q=new[to]; q[0].append(v[ux]); q[1].append(uv[ux]); q[2].append(inv.reshape(-1,3)+q[5]); q[3].append(hb[ux]); q[4].append(np.tile(t.astype(np.float32),(len(ux),1))); q[5]+=len(ux)
for k in('zinc','slate','red'):
    if k in new: q=new[k]; D['roof'][k]=(np.concatenate(q[0]),np.concatenate(q[1]),np.concatenate(q[2]),np.concatenate(q[4])); D['roofb'][k]=np.concatenate(q[3])
    elif k in D['roof']: D['roof'].pop(k); D['roofb'].pop(k)
v,uv,f=D['roof']['flat'][:3]; hb=np.asarray(D['roofb']['flat']); g=np.ones((len(v),3),np.float32)
for h in np.unique(hb):
    c=COL.get(int(h))
    if c is not None: g[hb==h]=np.minimum(vivid(c,1.1)*.8/np.array(BASE['flat']),4.)
D['roof']['flat']=(v,uv,f,g); print('pitched roofs',dict(cnt))
# ---- the walls of the houses no photograph shows
PAINT=[(15,'efe9dc'),(9,'e9dfc8'),(7,'f3f1ea'),(12,'d8c4a0'),(9,'cbb48e'),(9,'e8cf94'),(5,'e0b872'),(6,'e9cdb2'),(5,'dfab8e'),(3,'e3b7ab'),(7,'bcd3df'),(3,'a3c3d6'),(4,'c6d8bf'),(3,'b2d2c8'),(6,'c2beb4'),(4,'b98a68')]
BRICK=[(26,'d9c096'),(18,'cbab7c'),(12,'e3d2b3'),(12,'b87a58'),(8,'a86a4c'),(10,'c49a7c'),(8,'d2cdc2')]
hexc=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)])
B=L['buildings']; PB=[]
for b in B:
    p=b['p']; p=p[0] if p and isinstance(p[0][0],(list,tuple)) else p; q=Polygon(p); PB.append(q if q.is_valid else q.buffer(0))
TB=STRtree(PB); W=np.array(D['walls'],float); HW=collections.defaultdict(set); WH={}
FT=collections.defaultdict(collections.Counter)
for t,w in D['wid'].items():
    w=np.asarray(w); a=np.asarray(D['wall'][t][0],float).reshape(-1,4,3); ar=np.linalg.norm(a[:,1]-a[:,0],axis=1)*np.linalg.norm(a[:,3]-a[:,0],axis=1)
    for (i,h),r_ in zip(w[:,:2],ar): WH[int(i)]=int(h); HW[int(h)].add(int(i)); FT[int(h)][t]+=r_
free={}; why=collections.Counter()
for h,ws in HW.items():
    if h>=INF: free[h]=1; why['by rule']+=1; continue
    ws=np.array([w for w in ws if w>=0]); 
    if not len(ws): continue
    m=Point(*((W[ws,0:2]+W[ws,2:4])/2).mean(0)); i=TB.query(m.buffer(1.5),predicate='intersects')
    if not len(i): why['no house of the map']+=1; continue
    i=min(i,key=lambda j:PB[int(j)].distance(m)); b=B[int(i)]; s=(b.get('look') or {}).get('src'); why[s]+=1
    if s=='yard' and b.get('st')!='sacred': free[h]=1
print('walls: houses',len(HW),'painted anew',len(free),dict(why))
def pick(l,r):
    x=r.random()*sum(q[0] for q in l)
    for q,c in l:
        x-=q
        if x<=0: break
    a=cv2.cvtColor(hexc(c).astype(np.float32).reshape(1,1,3),cv2.COLOR_RGB2Lab)[0,0]; a+=np.array([r.gauss(0,2.6),r.gauss(0,1.5),r.gauss(0,2.2)],np.float32); return np.clip(cv2.cvtColor(a.reshape(1,1,3),cv2.COLOR_Lab2RGB)[0,0],.05,.96)
BR=('yb_a','yb_up','kb_a','kb_up','hov_a','hov_b','yw_a','yw_u','rus_plain','gat_a','gat_b','gat_c'); T={}
for h in free:
    r=random.Random(int(h)*7+11); q=FT[h]; brick=sum(q[t] for t in BR)>.5*sum(q.values()); T[h]=pick(BRICK if brick and r.random()<.62 else PAINT,r)
TM['gable']=TM['mah_plain']; SKIP=('eave','scr_a','fen_a')
for t,(v,uv,f,c) in list(D['wall'].items()):
    if t in SKIP or not len(v): continue
    c=np.array(c,np.float32); w=np.asarray(D['wid'][t])[:,1]; m=np.array([int(h) in free for h in w]); i=np.flatnonzero(m)
    if len(i): c.reshape(len(w),4,-1)[i,:,:3]=np.minimum(np.array([T[int(h)] for h in w[i]])*.97/np.array(TM[t]),1.5)[:,None]
    D['wall'][t]=(v,uv,f,c)
U=[]
for u in D['units']:
    h=WH.get(int(u[8]),-1); u=list(u)
    if h in free and u[0] not in SKIP and u[0] in TM: u[11:14]=[float(x) for x in np.minimum(T[h]*.97/np.array(TM[u[0]]),1.5)]
    U.append(tuple(u))
D['units']=U; D['hues']=1; D['free']={int(h):random.Random(int(h)*31+3).choices((1,2,3),(45,33,22))[0] for h in free}      # frames of its windows: white, brown, painted
pickle.dump(D,open(PKL+'.new','wb'),4); os.replace(PKL+'.new',PKL)
