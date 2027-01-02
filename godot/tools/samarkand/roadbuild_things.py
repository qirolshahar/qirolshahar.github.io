# roadbuild_things.py GROUND SOLID WORK MODELS : what stands and who goes along the streets roadbuild.py has laid: lanes, footpaths, lamps, signs, trees, the lawn
import json,pickle,math,sys,collections,numpy as np
from shapely.geometry import LineString,Point,Polygon
from shapely.ops import unary_union
from shapely.strtree import STRtree
from PIL import Image
import shapely
G,SO,O,M=sys.argv[1:5]; net=json.load(open(G+'/net.json')); w=pickle.load(open(O+'/work.pkl','rb')); E=net['edges']; more=json.load(open(O+'/more.json')); rnd=np.random.default_rng(7)
pts=lambda p:list(zip(p['p'][::2],p['p'][1::2])); bos,qoq=w
idx=[r for r in json.load(open(G+'/idx.json')) if r[0]=='samarkand' and r[2]=='ground']; T=[]
for dd,i,kk,ox,oy,oz,nv,ni in idx:
    if min(abs(ox-60),abs(ox-90))>260 or oz<-330 or oz>620: continue
    r=np.fromfile(f'{G}/{dd}_{i}.bin',np.uint8); v=np.frombuffer(r[:nv*12].tobytes(),np.float32).reshape(-1,3)+np.array([ox,oy,oz]); c=np.frombuffer(r[nv*24:nv*40].tobytes(),np.float32).reshape(-1,4); x=np.frombuffer(r[nv*48:].tobytes(),np.int32).reshape(-1,3); l=np.round(c[x[:,0],0]*255); T.append(v[x[(l==7)|(l==8)]])
T=np.concatenate(T+[np.fromfile(O+'/base.bin').reshape(-1,3,3)]); tt=STRtree([Polygon(t[:,[0,2]]) for t in T])
def land(x,z):
    h=[]
    for j in tt.query(Point(x,z),predicate='intersects'):
        a,b,c=T[j]; n=np.cross(b-a,c-a)
        if abs(n[1])>1e-6: h.append(a[1]-(n[0]*(x-a[0])+n[2]*(z-a[2]))/n[1])
    return min(h) if h else None
W=[]
for dd,i,k,ox,oy,oz,n in json.load(open(SO+'/idx.json')):
    if dd!='samarkand' or k=='ground' or abs(ox-80)>300 or oz<-330 or oz>620: continue
    P=np.fromfile(f'{SO}/{dd}_{i}.bin',np.float32).reshape(-1,3,3)+np.array([ox,oy,oz]); W.append(P[:,:,[0,2]])
W=np.concatenate(W); W=np.array([LineString(q) for q in W[np.abs(W.reshape(-1,6)).sum(1)>0]]); 
if len(sys.argv)>5:                                                                 # walls taken out since SOLID was written (gatecut.py's badrows.pkl)
    b=unary_union([LineString([(r[0]-r[2]*r[4],r[1]-r[3]*r[4]),(r[0]+r[2]*r[4],r[1]+r[3]*r[4])]).buffer(r[5]+.3,cap_style=3) for r in pickle.load(open(sys.argv[5],'rb'))[1] if abs(r[0]-80)<300 and -330<r[1]<620]); W=W[~shapely.contains(b,W)]
wt=STRtree(W); wall=lambda x,z:W[wt.nearest(Point(x,z))].distance(Point(x,z))
out=dict(edges={},paths={},drop_paths=[],trees_out=[],trees_in=[],props={},lamps=[],drops=[],wires=[])
for s in w:
    for i in s['edges']: out['edges'][str(i)]=dict(w=s['w'],lo=s['lo'],v=10.0)
# ---- footpaths ----
P=net['paths']; (N,_),(S_,_)=bos['lines']; up=lambda l,o:list(l.parallel_offset(o,'left',join_style=1).coords)
def along(line,o,a,b):
    """the footway's middle from where path end a is to where b is"""
    q=line.parallel_offset(o,'left',join_style=1); s,e=q.project(Point(a)),q.project(Point(b)); c=[q.interpolate(s)]+[Point(p) for p in(q.coords if s<e else list(q.coords)[::-1]) if min(s,e)+.5<q.project(Point(p))<max(s,e)-.5]+[q.interpolate(e)]; return [(p.x,p.y) for p in c]
old={i:LineString(pts(P[i])) for i in range(len(P))}; neu={}
a=pts(P[32]); neu[32]=[a[0]]+along(N,3.5+.18+1.5+.9,a[1],a[-2])+[a[-1]]
a=pts(P[112]); neu[112]=[a[0]]+along(S_,3.5+.18+2.3+1.0,a[1],a[-2])+[a[-1]]
a=pts(P[303]); neu[303]=[a[0]]+along(S_,3.5+.18+2.3+1.0,a[1],a[-3])+[a[-1]]
za,zb=bos['over']; d=math.dist(za,zb); u=((zb[0]-za[0])/d,(zb[1]-za[1])/d); neu[109]=[(za[0]+u[0]*3.9,za[1]+u[1]*3.9),(zb[0]-u[0]*3.9,zb[1]-u[1]*3.9)]
gone=[119,263,265,396,446]; L={i:LineString(c) for i,c in neu.items()}
def moved(i,s): return L[i].project(old[i].interpolate(s)) if i in L else s
zc=lambda k:Point((net['zebras'][k][0]+net['zebras'][k][2])/2,(net['zebras'][k][1]+net['zebras'][k][3])/2); s32,s112=L[32].project(zc(125)),L[112].project(zc(126))
for i,p in enumerate(P):
    l=np.array(p['l'],float).reshape(-1,6); r=[]; ch=i in L
    for q in l:
        j=int(q[1])
        if j in gone or 109 in(i,j): ch=True; continue
        if i in L or j in L: ch=True; q=[moved(i,q[0]),j,moved(j,q[2]),*q[3:]]
        r.append(list(q))
    if i==32: r.append([s32,109,0.,1.,125.,0.])
    if i==112: r.append([s112,109,L[109].length,1.,126.,0.])
    if i==109: r=[[0.,32,s32,1.,125.,1.],[L[109].length,112,s112,1.,126.,1.]]
    r.sort(key=lambda q:q[0])
    if ch and i not in gone: out['paths'][str(i)]=dict(p=[float(x) for c in neu.get(i,pts(p)) for x in c],l=[float(x) for q in r for x in q])
left=[i for i in range(len(P)) if i not in gone]; to={i:k for k,i in enumerate(left)}; out['drop_paths']=gone; out['to']=[to.get(i,-1) for i in range(len(P))]
for z,c in((125,za),(126,zb)): q=net['zebras'][z]; d=math.dist(q[:2],q[2:4]); u=((q[2]-q[0])/d,(q[3]-q[1])/d); out.setdefault('zebras',{})[str(z)]=[c[0]-u[0]*3.5,c[1]-u[1]*3.5,c[0]+u[0]*3.5,c[1]+u[1]*3.5]
# ---- lamps and signs out of the roadway ----
A=unary_union([s['A'] for s in w]); WK=unary_union([s['W'] for s in w]); Z=unary_union([s['Z'] for s in w]); posts=[]; lp=np.array(net['lamps']).reshape(-1,4); dr=np.array(more['drops']).reshape(-1,6); wr=np.array(more['props']['wires']).reshape(-1,6)
for k,v in more['props'].items():
    if k in('wires','jets') or k[:2]=='sg' and k[:3]!='sg_': continue
    v=np.array(v,float).reshape(-1,5)
    for r,q in enumerate(v):
        p=Point(q[0],q[2])
        if not Z.contains(p): 
            if k in('ls','lr','lp') and Z.buffer(6).contains(p): posts.append((q[0],q[2]))
            continue
        if not A.buffer(.45).contains(p): posts.append((q[0],q[2])); continue
        # (straight away from its own carriageway's middle line)
        l=min((l for s in w for l,_ in s['lines']),key=lambda l:l.distance(p)); c=l.interpolate(l.project(p)); d=max(math.hypot(q[0]-c.x,q[2]-c.y),1e-3); u=((q[0]-c.x)/d,(q[2]-c.y)/d)
        t=3.5+.18+.5
        while A.buffer(.4).contains(Point(c.x+u[0]*t,c.y+u[1]*t)) and t<9: t+=.25
        x,z=c.x+u[0]*t,c.y+u[1]*t; y=land(x,z); mv=[x-q[0],(y if y is not None else q[1])-q[1],z-q[2]]; out['props'].setdefault(k,[]).append([r,*mv]); posts.append((x,z))
        for i,h in enumerate(lp):
            if k[0]=='l' and math.hypot(h[0]-q[0],h[2]-q[2])<2.6: out['lamps'].append([i,*mv])
        for i,h in enumerate(dr):
            if k[0]=='l' and math.hypot(h[0]-q[0],h[2]-q[2])<.9: out['drops'].append([i,*mv])
        for i,h in enumerate(wr):
            for e in(0,3):
                if k[0]=='l' and math.hypot(h[e]-q[0],h[e+2]-q[2])<.9: out['wires'].append([i*6+e,*mv])
print('moved',{k:[(r,round(a,1),round(b,2),round(c,1)) for r,a,b,c in v] for k,v in out['props'].items()},'heads',len(out['lamps']),'wires',len(out['drops']),len(out['wires']))
# ---- trees ----
TR=np.array(net['trees']).reshape(-1,13); near=(abs(TR[:,1]-80)<400)&(abs(TR[:,3]-240)<500); stand=[]
for i in np.where(near)[0]:
    p=Point(TR[i,1],TR[i,3])
    if Z.buffer(.2).contains(p) or A.buffer(.9).contains(p) : out['trees_out'].append(int(i))
    else: stand.append((TR[i,1],TR[i,3]))
stand=np.array(stand); cross=unary_union([LineString(pts(e)).buffer(e['w']/2+1.2) for i,e in enumerate(E) if i not in bos['edges']+qoq['edges'] and LineString(pts(e)).distance(Z)<30]); walks=unary_union([LineString(pts(p)).buffer(1.5) for i,p in enumerate(P) if i not in L and i not in gone and LineString(pts(p)).distance(Z)<40]); mouths=unary_union([LineString(pts(E[i])).buffer(E[i]['w']/2+4) for i in range(len(E)) if i not in bos['edges']+qoq['edges'] and LineString(pts(E[i])).distance(bos['A'])<.5]+[LineString(bos['over']).buffer(3.2)])
pave=unary_union([Polygon(t) for t in []]); new=[]; why=collections.Counter()
# what lies hard on the ground beside the streets: car parks, paths
hard=[]
for dd,i,kk,ox,oy,oz,nv,ni in idx:
    if min(abs(ox-60),abs(ox-90))>260 or oz<-330 or oz>620: continue
    r=np.fromfile(f'{G}/{dd}_{i}.bin',np.uint8); v=np.frombuffer(r[:nv*12].tobytes(),np.float32).reshape(-1,3)+np.array([ox,oy,oz]); c=np.frombuffer(r[nv*24:nv*40].tobytes(),np.float32).reshape(-1,4); x=np.frombuffer(r[nv*48:].tobytes(),np.int32).reshape(-1,3); l=np.round(c[x[:,0],0]*255); hard+=[Polygon(t) for t in v[x[(l!=7)&(l!=8)]][:,:,[0,2]]]
ht=STRtree(hard)
def tree(x,z,kind,size,gap,ground=True):
    p=Point(x,z); R=dict(elm=3.6,mul=2.8,pin=3.0,jun=1.2,pla=5.5)[kind[:3]]*size
    if A.buffer(.55).contains(p) or WK.buffer(.35).contains(p): why['road']+=1; return
    if not Z.contains(p) and ground and any(hard[j].distance(p)<.5 for j in ht.query(p.buffer(.6))): why['hard']+=1; return
    if mouths.contains(p) or cross.contains(p) or walks.contains(p): why['mouth']+=1; return
    if wall(x,z)<max(1.6,R*.62): why['wall']+=1; return
    if posts and min(math.hypot(x-a,z-b) for a,b in posts)<2.2: why['post']+=1; return
    o=np.concatenate([stand,np.array([t[:2] for t in new]).reshape(-1,2)])
    if np.hypot(o[:,0]-x,o[:,1]-z).min()<gap: why['tree']+=1; return
    y=land(x,z)
    if y is None: why['land']+=1; return
    new.append((x,z,y,kind,size))
def row(l,o,step,kinds,sizes,gap,start=2.0,**k):
    q=l.parallel_offset(abs(o),'left' if o>0 else 'right',join_style=1); t=start; n=0
    while t<q.length-1.5: p=q.interpolate(t+rnd.uniform(-.5,.5)); tree(p.x+rnd.uniform(-.15,.15),p.y+rnd.uniform(-.15,.15),kinds[n%len(kinds)],rnd.uniform(*sizes),gap,**k); t+=step; n+=1
mid=LineString([((a.x+b.x)/2,(a.y+b.y)/2) for a,b in((p,S_.interpolate(S_.project(p))) for p in(N.interpolate(f,normalized=True) for f in np.linspace(.07,1,60)))])
row(mid,.01,7.0,['elm0','elm1','pine1','elm1','elm0','mul1'],(.86,1.1),4.6)
row(N,3.5+.18+.78,8.0,['elm1','mul0','elm1','elm0'],(.72,.9),4.2)
row(N,3.5+.18+5.2,6.0,['pine0','jun0','elm1','pine1','jun0'],(.8,1.05),3.4,start=5)
row(N,3.5+.18+10.5,7.5,['elm0','pine1','mul1'],(.8,1.05),4.6,start=3)
row(S_,3.5+.18+1.15,7.5,['elm0','elm1','elm0','mul0'],(.85,1.08),4.4,start=5)
row(S_,3.5+.18+6.0,7.0,['elm1','pine0','elm0','elm1'],(.85,1.1),4.6,start=3)
# Qoʻqsaroy: both footways' outer side
n0=len(new)
for (l,_),o in zip(qoq['lines'],(1,1)):
    for sd in(1,-1):
        q=l.parallel_offset(1.75+.18+2.6,'left' if sd>0 else 'right')
        if qoq['A'].contains(q.interpolate(.5,normalized=True)): continue
        row(l,sd*(1.75+.18+2.6),8.0,['elm0','elm1','mul0'],(.85,1.05),4.5)
print('trees out',len(out['trees_out']),'in',n0,'+',len(new)-n0,dict(why))
K=["plane0","plane1","plane2","arch0","arch1","arch2","elm0","elm1","mul0","mul1","pop0","jun0","pine0","pine1","hedge","bush"]; AR=dict(elm=6,jun=11,pin=12,mul=8)
for x,z,y,k,s in new:
    c=TR[(TR[:,0]==K.index(k))&(TR[:,9]>=.99)&(TR[:,10]<.6)]; q=c[rnd.integers(len(c))].copy(); q[1:4]=x,y,z; q[5]=s*rnd.uniform(.95,1.05); q[6]=s; out['trees_in'].append([float(v) for v in q])
# ---- lawn instead of bare earth ----
im=Image.open(M+'/l_edge.png').convert('LA'); a=np.array(im); k=.8; zz,xx=np.mgrid[0:a.shape[0],0:a.shape[1]]; c=np.c_[(-1200+(xx+.5)*k).ravel(),(-980+(zz+.5)*k).ravel()]
import shapely
m=np.zeros(len(c),bool); R=unary_union([s['Z'].buffer(1.0) for s in w]+[unary_union([l for l,_ in bos['lines']]).buffer(17),unary_union([l for l,_ in qoq['lines']]).buffer(9)]); b=R.bounds; q=(c[:,0]>b[0])&(c[:,0]<b[2])&(c[:,1]>b[1])&(c[:,1]<b[3]); g=a.reshape(-1,2); d=np.full(len(c),99.); i=np.where(q)[0]; d[i]=shapely.distance(shapely.points(c[i]),R); inz=np.zeros(len(c),bool); inz[i]=shapely.contains_xy(unary_union([s['Z'] for s in w]).buffer(.5),c[i,0],c[i,1])
f=np.clip(1-d/3.0,0,1); L0,A0=g[:,0].astype(float),g[:,1].astype(float); soft=(L0>=192)|inz; L0=np.where(inz&(L0<192),250,L0); nl=np.where(soft,np.maximum(L0,192+(252-192)*f),L0); na=np.where(soft,A0*(1-.92*f),A0); g=np.stack([nl,na],1).round().astype(np.uint8).reshape(a.shape); Image.fromarray(g,'LA').save(O+'/l_edge.png',optimize=True); print('lawn spots changed',int((g!=a).any(2).sum()))
# what is underfoot: 1 street, 2 pavement, 3 lawn
ks=[]
for s in w:
    b=s['Z'].bounds
    for x in range(int(b[0]),int(b[2])+1):
        for z in range(int(b[1]),int(b[3])+1):
            p=Point(x+.5,z+.5)
            if s['Z'].contains(p): ks+=[x+1200,z+980,1 if s['A'].contains(p) else 2 if s['W'].buffer(.2).contains(p) else 3]
out['kind']=ks; out['trees_new']=[[*t] for t in new]; json.dump(out,open(O+'/things.json','w'))
