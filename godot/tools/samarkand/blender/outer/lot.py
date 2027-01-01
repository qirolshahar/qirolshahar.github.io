import pickle,numpy as np,shapely
from shapely.geometry import Polygon
from shapely import STRtree
W='/tmp/claude-0/s/512271166213/scratchpad/outer/'
D=pickle.load(open(W+'plan.pkl','rb')); H=np.fromfile(W+'m/h.bin','f4').reshape(451,321)
def hy(x,z): return H[np.clip(((np.asarray(z)+6400)/20).round().astype(int),0,450),np.clip(((np.asarray(x)+4300)/20).round().astype(int),0,320)]
T=STRtree([h['g'] for h in D['H']]); A=D['A']; shapely.prepare(A); NEW=D['NEW']; shapely.prepare(NEW); F=np.array([-1200.,439.]); out=[]
for s in D['ST']:
    if s['k']<2 or s['l'].length<60: continue
    l=s['l']
    for at in np.arange(20,l.length-20,15):
        p=np.array(l.interpolate(at).coords[0])
        if np.hypot(*(p-F))>1400: continue
        q=np.array(l.interpolate(at+1).coords[0]); t=(q-p)/np.hypot(*(q-p))
        for sd in(1,-1):
            n=np.array([-t[1],t[0]])*sd; o=p+n*(s['w']/2+11); R=Polygon([o-t*44-n*6,o+t*44-n*6,o+t*44+n*70,o-t*44+n*70])
            if not NEW.contains(R): continue
            i=[k for k in T.query(R) if T.geometries[k].intersects(R)]; ha=sum(T.geometries[k].intersection(R).area for k in i); aa=A.intersection(R).area
            if ha>2200 or aa>250: continue
            pts=np.array([o+t*a+n*b for a in(-44,0,44) for b in(-5,35,70)]); y=hy(pts[:,0],pts[:,1]); out.append((round(ha*.6+aa*2+np.hypot(*(p-F))*.5+(y.max()-y.min())*60),len(i),round(ha),round(aa),round(float(y.max()-y.min()),1),[round(float(v),2) for v in (*o,*n)],s['n'],s['w'],s['k'],round(np.hypot(*(p-F)))))
out.sort(key=lambda r:r[0]); seen=[]
for r in out:
    if all(np.hypot(r[5][0]-q[0],r[5][1]-q[1])>60 for q in seen): print(r); seen.append(r[5])
    if len(seen)>9: break
