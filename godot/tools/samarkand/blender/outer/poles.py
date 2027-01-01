# street lamps of the rest of the city: tall ones along the wide streets, small ones with their wires along the lanes.   usage: poles.py plan.pkl DIR
import sys,pickle,math,collections,numpy as np,shapely
from shapely.geometry import LineString,Point
from shapely import STRtree
D=pickle.load(open(sys.argv[1],'rb')); W=sys.argv[2]; ST=D['ST']; NEW=D['NEW'].buffer(-1.5); shapely.prepare(NEW); A=D['A'].buffer(.25); shapely.prepare(A); gs=STRtree([h['g'] for h in D['H']]); PIECE=400.
HX,HZ,HS,HN,HM=-4300.,-6400.,20.,321,451; H=np.fromfile(W+'/h.bin','f4').reshape(HM,HN)
def hy(x,z):
    u=np.clip((np.asarray(x,float)-HX)/HS,0,HN-1.001); v=np.clip((np.asarray(z,float)-HZ)/HS,0,HM-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j
    a=H[j,i];r=H[j,i+1];d=H[j+1,i];b=H[j+1,i+1]
    return np.where(u+v<1,a+(r-a)*u+(d-a)*v,b+(d-b)*(1-u)+(r-b)*(1-v))
import json; LNS=[]                # every lane one drives on: no pole in it
for e in json.load(open(W+'/net.json'))['edges']+json.load(open('/tmp/claude-0/s/512271166213/scratchpad/sam4/gameD/bin/net.json'))['edges']:
    l=LineString(np.array(e['p'],float).reshape(-1,2))
    for o in e.get('lo',[0.]): g=l if abs(o)<.05 else l.offset_curve(-o); LNS+=[] if g.is_empty else [g]
TLN=STRtree(LNS)
# the road to Shirin has asphalt of its own, wider than the street under it: posts of that street go to the road's edge
RJ=json.load(open('/home/user/oyin/godot/models/shirin/road.json')); from scipy.spatial import cKDTree
NL=np.array(RJ['spur']['line']).reshape(-1,3)[:,[0,2]]; NH=np.array(RJ['spur']['half']); NH=np.concatenate([NH,[NH[-1]]*max(0,len(NL)-len(NH))])[:len(NL)]; NK=cKDTree(NL); moved=0
def beside(c,nn):
    dd,i=NK.query(c)
    if dd>NH[i]+.9: return c,nn,False
    t=NL[min(i+2,len(NL)-1)]-NL[max(i-2,0)]; t/=np.hypot(*t); o=np.array([-t[1],t[0]]); o*=1. if (c-NL[i])@o>=0 else -1.
    return NL[i]+o*(NH[i]+.95),o,True
R=[];wires=[];taken={}
def free(x,z,r):
    k=(int(x//20),int(z//20))
    return all((x-a)**2+(z-b)**2>r*r for i in(-1,0,1) for j in(-1,0,1) for a,b in taken.get((k[0]+i,k[1]+j),()))
for n in sorted(range(len(ST)),key=lambda n:-ST[n]['k']):
    s=ST[n]; k=s['k']; l=s['l']
    if k==0 or l.length<14 or s.get('lk'): continue
    maj=k>=3; step=32. if maj else 36.; sides=(1,-1) if maj and s['w']>=9 else (1 if (n*7)%2 else -1,)
    for sd in sides:
        last=None
        for at in np.arange(step*(.5 if sd>0 else .95),l.length-3,step):
            p=np.array(l.interpolate(at).coords[0]); q=np.array(l.interpolate(min(l.length,at+.5)).coords[0]); t=q-p; t/=max(1e-6,np.hypot(*t)); nn=np.array([-t[1],t[0]])*sd; c=p+nn*(s['w']/2+(.55 if maj else .62)); c,nn,mv=beside(c,nn); moved+=mv; pt=Point(c)
            if not NEW.contains(pt) or A.contains(pt) or TLN.query(pt,predicate='dwithin',distance=1.3).size or gs.query(pt,predicate='dwithin',distance=.25).size or not free(*c,15.): last=None; continue
            taken.setdefault((int(c[0]//20),int(c[1]//20)),[]).append(tuple(c)); y=float(hy(*c)); R.append((0 if maj else 1,c[0],y+(.14 if maj else 0),c[1],math.atan2(-nn[1],-nn[0])))
            if not maj and last is not None: wires.append((*last,c[0],y+7.1,c[1]))
            last=(c[0],y+7.1,c[1])
R=np.array(R,'f4'); w=np.array(wires,'f4'); ck=np.floor(R[:,[1,3]]/PIECE).astype(int); wk=np.floor((w[:,[0,2]]+w[:,[3,5]])/2/PIECE).astype(int); o={}
for c in np.unique(ck,axis=0): o[tuple(int(x) for x in c)]=R[(ck==c).all(1)]
ow={}
for c in np.unique(wk,axis=0): ow[tuple(int(x) for x in c)]=w[(wk==c).all(1)]
pickle.dump(o,open(W+'/poles.pkl','wb')); pickle.dump(ow,open(W+'/wires.pkl','wb')); print('moved to the edge of the road to Shirin',moved,'lamps along wide streets',int((R[:,0]==0).sum()),'along lanes',int((R[:,0]==1).sum()),'wires',len(w))
