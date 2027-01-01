# young trees of the parks and lawns, where the picture from above shows them (they are too low for the measured canopy of treesat.py)
# usage: young.py OUTDIR parks.json infill.json picture.jpg "x0,z0,x1,z1"   (the picture from above is looked at only, nothing of it is kept but the places)
import sys,json,math,pickle,os,random,collections,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
from scipy import ndimage as nd
from PIL import Image,ImageDraw
S='/tmp/claude-0/s/512271166213/scratchpad/'; D_=sys.argv[1]; PK=json.load(open(sys.argv[2])); INF=json.load(open(sys.argv[3])); L=json.load(open(D_+'/layout2.json')); D=pickle.load(open(D_+'/full.pkl','rb')); X0,Z0,X1,Z1=L['area']; RN=random.Random(150)
src=open(S+'sun/empty.py').read(); exec(src[src.index('C={}; n_'):src.index('P=[tuple')])
if 'trees_v149' not in D: D['trees_v149']=D['trees']; D['tyaw_v149']=D['tyaw']
T=list(D['trees_v149']); TY=list(D['tyaw_v149'])+[None]*(len(D['trees_v149'])-len(D['tyaw_v149'])); n0=len(T)
G=L['land']; H=np.array(G['h']); ST=G['step']
def hg(x,z): u=(x-G['x0'])/ST; v=(z-G['z0'])/ST; i=min(max(int(u),0),H.shape[1]-2); j=min(max(int(v),0),H.shape[0]-2); a,b=u-i,v-j; return float(H[j,i]+(H[j,i+1]-H[j,i])*a+(H[j+1,i]-H[j,i])*b if a+b<1 else H[j+1,i+1]+(H[j+1,i]-H[j+1,i+1])*(1-a)+(H[j,i+1]-H[j+1,i+1])*(1-b))
P=lambda r:Polygon(r[0],r[1:]).buffer(0)
hard=unary_union([P(r) for k in('carriage','service','parking') for r in L[k]]).buffer(1.6); foot=unary_union([P(r) for k in('ped','walk') for r in L[k]]).buffer(.35)
green=unary_union([P(r) for r in L['green']]+[Polygon(p).buffer(0) for p in PK['lawn'].values()])
AR=json.load(open(D_+'/area.json')) if os.path.exists(D_+'/area.json') else None; REG=Polygon(AR['area'],AR.get('holes',[])) if AR else shapely.box(X0,Z0,X1,Z1)
BLV=[r for r in L['roads'] if 'niversitet bulvari' in r['name'] or r.get('blv')]; BL=unary_union([LineString(r['p']).buffer(r['w']/2+16) for r in BLV]) if BLV else Polygon()
if BLV: BL=BL.union(BL.buffer(14).buffer(-14))
BU=[P(b['p']) for b in L['buildings']]+[P(b['p']) for b in INF]; BU+=[LineString(((a,b),(c,d))) for a,b,c,d in np.asarray(D['walls'])[:,:4]]; BT=STRtree(BU)
wet=unary_union([P(r).buffer(1.2) for r in L['water']]+[Point(j[0],j[2]).buffer(3.0) for j in D['jets']]+[Point(0,0).buffer(.01)]+([Point(-133.4,-172.3).buffer(12.5),Point(-140.6,-220.5).buffer(6.5),Point(-116.3,-127).buffer(7.5)] if X0>-1300 and Z0<0 else []))
open_=green.difference(hard).difference(wet).difference(foot).intersection(REG).difference(BL).difference(Point(-94,281).buffer(45)); shapely.prepare(open_)
OLD=STRtree([Point(t[0],t[2]) for t in T if t[3]!=7]); PK_=.4; add=[]; skip=collections.Counter()
step=240
for bx in np.arange(X0,X1,step):
    for bz in np.arange(Z0,Z1,step):
        bb=shapely.box(bx,bz,bx+step,bz+step)
        if not open_.intersects(bb): continue
        m=14; a=win(bx-m,bz-m,bx+step+m,bz+step+m); n=int((step+2*m)/PK_); im=np.asarray(Image.fromarray(a).resize((n,n),3)).astype(np.float32)
        r,g,b=im[...,0],im[...,1],im[...,2]; Y=.3*r+.59*g+.11*b; f=lambda s:nd.gaussian_filter(Y,s/PK_); dg=f(3.2)-f(.9); mx=nd.maximum_filter(dg,size=11)
        cr=nd.gaussian_filter(np.maximum(g,r)-b,1.0/PK_); wm=nd.gaussian_filter(r-g,1.0/PK_)
        for j,i in np.argwhere((dg==mx)&(dg>10)&(Y<88)):
            x,z=bx-m+(i+.5)*PK_,bz-m+(j+.5)*PK_
            if not(bx<=x<bx+step and bz<=z<bz+step): continue
            # the spot is the shade; the tree stands at its foot, on the sun's side, where the leaves are the brightest
            k=[(cr[min(n-1,j+int(d*math.cos(q)/PK_)),min(max(i+int(d*math.sin(q)/PK_),0),n-1)],d,q) for d in(1.2,2.0) for q in(-.7,-.35,0,.35,.7)]; c_,d_,q_=max(k); x+=d_*math.sin(q_)*.8; z+=d_*math.cos(q_)*.8; p=Point(x,z)
            if not open_.contains(p): skip['not on a lawn']+=1; continue
            if len(OLD.query(p.buffer(4.2),predicate='intersects')): skip['a tree is there']+=1; continue
            if len(BT.query(p.buffer(2.2),predicate='intersects')): skip['a wall']+=1; continue
            v_=float(cr[min(n-1,max(0,int((z-bz+m)/PK_))),min(n-1,max(0,int((x-bx+m)/PK_)))])
            if v_<13: skip['no leaves']+=1; continue
            w=float(wm[min(n-1,max(0,int((z-bz+m)/PK_))),min(n-1,max(0,int((x-bx+m)/PK_)))]); add.append((float(dg[j,i]),x,z,w))
add.sort(reverse=True); cell=collections.defaultdict(list); put=[]
for s,x,z,w in add:
    i,j=int(x//5),int(z//5)
    if any((x-u)**2+(z-v)**2<5.4**2 for a in(-1,0,1) for b in(-1,0,1) for u,v in cell[i+a,j+b]): continue
    cell[i,j].append((x,z)); q=RN.random(); kd=2 if w>4 else 4 if q<.62 else 6 if q<.72 else 2
    size={4:RN.uniform(.75,1.35),6:RN.uniform(.42,.6),2:RN.uniform(.42,.62)}[kd]*(1.0 if s<16 else 1.12); put.append((x,hg(x,z),z,kd,size))
T+=put; TY+=[None]*len(put); D['trees']=T; D['tyaw']=TY; D['young']=n0; pickle.dump(D,open(D_+'/full.pkl','wb'))
print('per park',{k:sum(Polygon(p).buffer(0).contains(Point(t[0],t[2])) for t in put) for k,p in PK['lawn'].items()}); print('young trees',len(put),'to',n0,dict(collections.Counter(t[3] for t in put)),'left out',dict(skip))
x0,z0,x1,z1=[float(v) for v in sys.argv[5].split(',')]; a=win(x0,z0,x1,z1); K=1500/(x1-x0); im=Image.fromarray(a).resize((1500,int((z1-z0)*K))); d=ImageDraw.Draw(im)
for t in T:
    x,z=(t[0]-x0)*K,(t[2]-z0)*K; r=4; d.ellipse((x-r,z-r,x+r,z+r),outline=(255,220,0) if t in put[-0:] else (0,200,255))
im.save(sys.argv[4],quality=85)
