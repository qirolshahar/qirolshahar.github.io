# lay a scan on the real map: turn, size and place that fit the outlines of the buildings best
import sys,json,math,numpy as np
sys.path.insert(0,sys.argv[1]); from gltfpos import load
from PIL import Image,ImageDraw
k,scan,mapf,out=sys.argv[2:6]; cx,cz,s0,s1,high=map(float,sys.argv[6:11]); ids=set(sys.argv[11].split(',')) if len(sys.argv)>11 else None
prims,_=load(scan); P=np.concatenate([p[0] for p in prims]); print(k,'points',len(P),'lo',P.min(0).round(1),'hi',P.max(0).round(1))
d=json.load(open(mapf)); N=d['nodes']
R=1.0; n=512; half=n*R/2
im=Image.new('L',(n,n)); g=ImageDraw.Draw(im)
def pg(w,f): 
    q=[((N[str(i)][0]-cx)/R+n/2,(N[str(i)][1]-cz)/R+n/2) for i in w if str(i) in N]
    if len(q)>2: g.polygon(q,fill=f)
used=[]
for i,(w,t) in d['ways'].items():
    if 'building' in t and w[0]==w[-1] and (ids is None or i in ids): pg(w,255)
for i,(m,t) in d['rels'].items():
    if 'building' in t and (ids is None or '-'+i in ids):
        rings={'outer':[], 'inner':[]}
        for ty,r,ro in m:
            if ty=='way' and str(r) in d['ways']: rings['inner' if ro=='inner' else 'outer'].append(d['ways'][str(r)][0])
        for ro,f in (('outer',255),('inner',0)):
            ws=[list(w) for w in rings[ro]]
            while ws:
                c=ws.pop()
                ch=True
                while ch and c[0]!=c[-1]:
                    ch=False
                    for q in ws:
                        if q[0]==c[-1]: c+=q[1:]; ws.remove(q); ch=True; break
                        if q[-1]==c[-1]: c+=q[::-1][1:]; ws.remove(q); ch=True; break
                pg(c,f)
T=np.asarray(im)/255.; T=T-T.mean(); FT=np.conj(np.fft.rfft2(T))
c0=(P.min(0)+P.max(0))/2; X=P[:,0]-c0[0]; Z=P[:,2]-c0[2]; Y=P[:,1]
# local ground: the low points of coarse cells
def raster(a,s):
    ca,sa=math.cos(a)*s/R,math.sin(a)*s/R
    u=(X*ca-Z*sa+n/2); v=(X*sa+Z*ca+n/2); ok=(u>=0)&(u<n)&(v>=0)&(v<n); i=(v[ok].astype(int)*n+u[ok].astype(int))
    H=np.full(n*n,-1e9); np.maximum.at(H,i,Y[ok]*s); L=np.full((n//32)**2,1e9); j=(v[ok].astype(int)//32*(n//32)+u[ok].astype(int)//32); np.minimum.at(L,j,Y[ok]*s)
    H=H.reshape(n,n); L=np.repeat(np.repeat(L.reshape(n//32,n//32),32,0),32,1); return H,((H-L)>high)&(H>-1e8),H>-1e8
def score(a,s):
    H,m,ok=raster(a,s); A=np.where(ok,m*1.0,0); A=A-A.mean(); C=np.fft.irfft2(np.fft.rfft2(A)*FT,s=(n,n)); j=int(C.argmax()); 
    dv,du=divmod(j,n); du=du-n if du>n/2 else du; dv=dv-n if dv>n/2 else dv
    return C.max()/(np.linalg.norm(A)*np.linalg.norm(T)),-du*R,-dv*R
sub=slice(None,None,max(1,len(P)//250000)); X,Z,Y=X[sub],Z[sub],Y[sub]
S=np.linspace(s0,s1,max(1,int(round((s1-s0)/((s0+s1)*.012)))+1)); best=max((score(math.radians(a),s)+(a,s) for a in range(0,360,4) for s in S))
for st in (1.5,.5,.2):
    a0,ss=best[3],best[4]; best=max([best]+[score(math.radians(a0+i*st),ss*(1+j*.004*st) if s1>s0 else ss)+(a0+i*st,ss*(1+j*.004*st) if s1>s0 else ss) for i in range(-3,4) for j in(range(-3,4) if s1>s0 else (0,))])
sc,tx,tz,a,s=best; print(k,'fit',round(sc,3),'turn',a,'size',round(s,4),'at',cx+tx,cz+tz)
H,m,ok=raster(math.radians(a),s)
o=np.zeros((n,n,3),np.uint8); m2=np.roll(np.roll(m,int(tz/R),0),int(tx/R),1); o[...,0]=m2*220; o[...,1]=np.asarray(im)*.8; Image.fromarray(o).save(f'{out}/al_{k}.png')
json.dump({'turn':a,'size':s,'at':[cx+tx,cz+tz],'c0':[float(v) for v in c0]},open(f'{out}/al_{k}.json','w'))
