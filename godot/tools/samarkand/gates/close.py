# every wall with a gate has to close something: its ends are carried on to the houses beside it; what cannot be closed is taken away
import pickle,math,numpy as np,collections,json,sys,time
from shapely.geometry import LineString,Point,Polygon,box,MultiPoint
from shapely.strtree import STRtree
from shapely.ops import nearest_points
import os; S=os.environ['WORK']+'/'; t0=time.time()
walls,geo,seg,_,own=pickle.load(open(S+'geo.pkl','rb')); o=json.load(open(S+'sd.json')); net=json.load(open(S+'wd/net.json')); W=set(walls)
ls=[];who=[];ylo=[];yhi=[]
for g,(ks,t) in enumerate(geo):
    for k in ks: ls.append(LineString(k)); who.append(g); ylo.append(seg[k][0]); yhi.append(seg[k][1])
who=np.array(who); ylo=np.array(ylo); yhi=np.array(yhi); tr=STRtree(ls)
# where nothing may be built: streets with their kerbs, the ways people walk, crossings, parked cars, trees, the lots the game builds on
no=[]
for e in o['edges']:
    p=e['p']; no.append(LineString(list(zip(p[::2],p[1::2]))).buffer(e['w']/2+.3,cap_style=2))
for p in net['paths']:
    l=p['l'] if isinstance(p,dict) else p
    if len(l)%6==0:                                    # x, y, z, .., .., ..
        q=[(l[i],l[i+2]) for i in range(0,len(l),6)]
    else: q=[]
    pass
for l in net['lots']:
    f=(math.sin(l['yaw']),math.cos(l['yaw'])); r=(f[1],-f[0]); no.append(Polygon([(l['x']+f[0]*a+r[0]*b,l['z']+f[1]*a+r[1]*b) for a,b in((-l['db'],-l['hw']),(-l['db'],l['hw']),(l['df']+5,l['hw']),(l['df']+5,-l['hw']))]))
T=np.array(o['trees']).reshape(-1,14)
for x,z in T[:,[1,3]]: no.append(Point(x,z).buffer(.3))
for x,z,_a in net['park']: no.append(Point(x,z).buffer(1.6))
nt=STRtree(no)
def free(P): i=nt.query(P); return not any(no[j].intersects(P) for j in i)
def rectinfo(w):
    C=geo[w][1][2][:4]; 
    if math.dist(C[0],C[1])<math.dist(C[1],C[2]): A=[(C[0],C[1]),(C[3],C[2])]
    else: A=[(C[1],C[2]),(C[0],C[3])]
    return A           # two short ends, corners on the same long side first
H={w:(min(seg[k][0] for k in geo[w][0]),max(seg[k][1] for k in geo[w][0])) for w in walls}
def ray(p,d,w,y0,y1,far=4.2):
    l=LineString([(p[0]-d[0]*.02,p[1]-d[1]*.02),(p[0]+d[0]*far,p[1]+d[1]*far)]); b=None
    for j in tr.query(l):
        if who[j]==w or yhi[j]<y0+1.2 or ylo[j]>y1-.3: continue
        q=l.intersection(ls[j])
        if q.is_empty: continue
        s=min(math.hypot(x-p[0],z-p[1]) for x,z in(q.coords if q.geom_type in('Point','LineString') else [g.coords[0] for g in q.geoms]))
        if b is None or s<b[0]: b=(s,int(who[j]))
    return b
fill={};att=collections.defaultdict(set); ends={}
def close_end(w,e,other):
    """e: the two corners of the short end, other: those of the far end. -> [polygon corners] or [], the piece it now joins, or None"""
    y0,y1=H[w]; d=(e[0][0]-other[0][0],e[0][1]-other[0][1]); l=math.hypot(*d); d=(d[0]/l,d[1]/l)
    mid=((e[0][0]+e[1][0])/2,(e[0][1]+e[1][1])/2)
    # does it stand against something already?
    near=[(ls[j].distance(Point(mid)),int(who[j])) for j in tr.query(Point(mid).buffer(2.6)) if who[j]!=w and yhi[j]>y0+1.2 and ylo[j]<y1-.3]
    near.sort()
    if near and near[0][0]<.34: return [],near[0][1]
    a,b=ray(e[0],d,w,y0,y1),ray(e[1],d,w,y0,y1); best=None
    if a and b:
        q=[e[0],(e[0][0]+d[0]*(a[0]+.04),e[0][1]+d[1]*(a[0]+.04)),(e[1][0]+d[0]*(b[0]+.04),e[1][1]+d[1]*(b[0]+.04)),e[1]]; best=(max(a[0],b[0]),q,a[1] if a[0]<b[0] else b[1])
    elif a or b:
        c=a or b; s=c[0]+.04; q=[e[0],(e[0][0]+d[0]*s,e[0][1]+d[1]*s),(e[1][0]+d[0]*s,e[1][1]+d[1]*s),e[1]]; best=(c[0],q,c[1])
    if best is None and near and near[0][0]<2.4:       # past its corner: aslant to the nearest point
        L=min((x for x in(ls[j] for j in tr.query(Point(mid).buffer(2.6)) if who[j]==near[0][1])),key=lambda s:s.distance(Point(mid))); n=nearest_points(Point(mid),L)[1]; v=(n.x-mid[0],n.y-mid[1]); s=math.hypot(*v) or 1; v=(v[0]/s,v[1]/s); m=(-v[1]*.17,v[0]*.17)
        if (e[0][0]-mid[0])*m[0]+(e[0][1]-mid[1])*m[1]<0: m=(-m[0],-m[1])
        if v[0]*d[0]+v[1]*d[1]>-.3: q=[e[0],(n.x+v[0]*.05+m[0],n.y+v[1]*.05+m[1]),(n.x+v[0]*.05-m[0],n.y+v[1]*.05-m[1]),e[1]]; best=(s,q,near[0][1])
    if best is None: return None
    P=Polygon(best[1])
    if not P.is_valid or not free(P.buffer(-.02)): return None
    return best[1],best[2]
st=collections.Counter()
for w in walls:
    A=rectinfo(w); ends[w]=A
    for i in(0,1):
        r=close_end(w,A[i],A[1-i])
        if r is None: st['open']+=1; continue
        st['touches' if not r[0] else 'carried on']+=1; fill[w,i]=r[0]; att[w].add((i,r[1])); 
        if r[1] in W: att[r[1]].add((9,w))
# a wall is good when a chain of walls leads from both its ends to a house
good=set(W)
while True:
    def ok(w):
        A=[(i,g) for i,g in att[w] if g not in W or g in good]
        return {0,1}<={i for i,_ in A} or (len({g for _,g in A})>=2 and any(i==9 for i,_ in A))
    bad=[w for w in good if not ok(w)]
    if not bad: break
    good-=set(bad)
print(st,'walls',len(walls),'good',len(good),'to go',len(walls)-len(good),round(time.time()-t0,1),'s')
fl=[(w,i,q) for (w,i),q in fill.items() if q and w in good]; L=[Polygon(q).area/.37 for *_,q in fl]; print('fillers',len(fl),'metres',round(sum(L)),np.percentile(L,[5,25,50,75,95]).round(1))
pickle.dump((good,fl,ends,H),open(S+'close.pkl','wb'))
for w in(4521,4522): print(w,w in good,att[w])
