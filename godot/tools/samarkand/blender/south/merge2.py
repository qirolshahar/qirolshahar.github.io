# merge2.py CITYGAME SOUTHGAME OUT PLAN SHAPES SEAM : one set of trees, lamps, street furniture for a city on two sheets
# (the old sheet's things north of the seam, the new one's south of it); every tree's sun is worked out again over both
import sys,json,math,pickle,shutil,numpy as np,shapely
A,B,O,PLAN,PKL=sys.argv[1:6]; S=float(sys.argv[6]); R=lambda p,w:np.fromfile(p,'<f4').reshape(-1,w)
ta,tb=R(A+'/bin/trees.bin',13),R(B+'/bin/trees.bin',13); T=np.concatenate([ta[ta[:,3]<=S],tb[tb[:,3]>S]])
L=json.load(open(PLAN)); D=pickle.load(open(PKL,'rb')); X0,Z0,X1,Z1=L['area']; SUN=np.array((.6862,.6293,.3649)); W_,H_=int(X1-X0),int(Z1-Z0)
from PIL import Image,ImageDraw
top={}
for WA,WI in D['tops']:
    mid={}
    for a,b in np.unique(np.concatenate([w for w in WI.values() if len(w)]),axis=0):
        if a>=0: q=WA[int(a)]; m=mid.setdefault(int(b),[0,0,0,-99.]); m[0]+=(q[0]+q[2])/2; m[1]+=(q[1]+q[3])/2; m[2]+=1; m[3]=max(m[3],float(q[5]))
    PG=[shapely.Polygon(b['p'][0]).buffer(0) for b in L['buildings']]; M=np.array(list(mid.values()))
    for a,b in shapely.STRtree(PG).query(shapely.points(M[:,0]/M[:,2],M[:,1]/M[:,2]),predicate='dwithin',distance=.5).T: top[int(b)]=max(top.get(int(b),-99),float(M[a,3]))
im=Image.new('F',(W_,H_),-999.); d=ImageDraw.Draw(im); [d.polygon([(q[0]-X0-.5,q[1]-Z0-.5) for q in b['p'][0]],fill=top[i]) for i,b in enumerate(L['buildings']) if i in top]; TOP=np.asarray(im)
def seen(x,y,z,far=70):
    o=np.ones(len(x),bool)
    for t in np.arange(1.5,far,1.): i=(x+SUN[0]*t-X0).astype(int); j=(z+SUN[2]*t-Z0).astype(int); k=(i>=0)&(j>=0)&(i<W_)&(j<H_); o[k]&=TOP[j[k],i[k]]<(y+SUN[1]*t)[k]
    return o
HGT=np.array([17,17,17,15,15,15,11,11,8,8,17,3.5,14,14,.8]); v=T[:,0].astype(int); s=np.zeros(len(T))
for f in(.3,.5,.7,.9): s+=seen(T[:,1],T[:,2]+HGT[v]*np.where(v==14,1,T[:,5])*f,T[:,3])*.25
print('trees',len(ta),len(tb),'->',len(T),'sun',T[:,9].mean().round(3),'->',s.mean().round(3),'changed',(abs(T[:,9]-s)>.2).mean().round(3),'houses with a height',len(top),'of',len(L['buildings'])); T[:,9]=s; T.astype('<f4').tofile(O+'/bin/trees.bin')
la,lb=R(A+'/bin/lamps.bin',4),R(B+'/bin/lamps.bin',4); l=np.concatenate([la[la[:,2]<=S],lb[lb[:,2]>S]]); l.tofile(O+'/bin/lamps.bin'); print('lamps',len(la),len(lb),'->',len(l)); shutil.copy(A+'/bin/floor.json',O+'/bin/floor.json')
ja,jb=[json.load(open(p+'/bin/props.json')) for p in(A,B)]; ba,bb=[open(p+'/bin/props.bin','rb').read() for p in(A,B)]; out=bytearray(); J={}
def put(q): o=len(out); out.extend(q); out.extend(b'\0'*(-len(out)%4)); return [o,len(q)]
for j,b in((ja,ba),(jb,bb)):
    for k,q in j.items():
        if k[0]=='_' or k in J: continue
        J[k]={n:(put(b[u[0]:u[0]+u[1]]) if isinstance(u,list) and len(u)==2 and n in('p','n','uv','col','i') else u) for n,u in q.items()}
G=lambda b,r,w:np.frombuffer(b[r[0]:r[0]+r[1]],'<f4').reshape(-1,w); PL={}
for n in dict.fromkeys([*ja['_place'],*jb['_place']]):
    a=G(ba,ja['_place'][n]['d'],5) if n in ja['_place'] else np.zeros((0,5),'<f4'); b=G(bb,jb['_place'][n]['d'],5) if n in jb['_place'] else np.zeros((0,5),'<f4'); q=np.concatenate([a[a[:,2]<=S],b[b[:,2]>S]]); 
    if len(q): PL[n]=dict(n=len(q),d=put(q.astype('<f4').tobytes()))
J['_place']=PL
for n,w in(('_wires',6),('_jets',3)): a,b=G(ba,ja[n],w),G(bb,jb[n],w); q=np.concatenate([a[a[:,2]<=S],b[b[:,2]>S]]); J[n]=put(q.astype('<f4').tobytes()); print(n,len(a),len(b),'->',len(q))
open(O+'/bin/props.bin','wb').write(out); json.dump(J,open(O+'/bin/props.json','w')); print('things',sum(q['n'] for q in ja['_place'].values()),sum(q['n'] for q in jb['_place'].values()),'->',sum(q['n'] for q in PL.values()),'shapes',len(J)-3,'other keys',[k for k in ja if k[0]=='_'])
