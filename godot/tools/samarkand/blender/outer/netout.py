# the streets of the rest of the city for those who drive: crossings, one-way pieces, what leads on to what, and where they hang on to the city's own
# usage: netout.py plan.pkl net.json OUT.json
import sys,json,pickle,math,collections,numpy as np,shapely
from shapely.geometry import LineString,Point,MultiLineString
from shapely import STRtree
D=pickle.load(open(sys.argv[1],'rb')); N=json.load(open(sys.argv[2])); CITY=D['CITY']; E=N['edges']; C=N['cross']
pts=[np.array(e['p'],float).reshape(-1,2) for e in E]; shapely.prepare(CITY)
inn=CITY.buffer(-9)
# ends of the city's own streets outside or right at the edge
ends={}
for i,e in enumerate(E):
    if e['s']: continue
    for n,p in((e['a'],pts[i][0]),(e['b'],pts[i][-1])):
        if not inn.contains(Point(p)): ends.setdefault(int(n),p)
own=shapely.union_all([LineString(p) for p,e in zip(pts,E) if not e['s'] and not inn.contains(LineString(p))]).buffer(2.2)
print('ends of the city\'s streets at its edge',len(ends),'of them beyond 5 m',sum(not CITY.buffer(5).contains(Point(p)) for p in ends.values()))
V={};P=[];W=[]                                                                      # nodes: place -> number
et=STRtree([Point(p) for p in ends.values()]); ek=list(ends); city_of={}
def node(p):
    k=(round(p[0]*2),round(p[1]*2))
    for a in(0,-1,1):
        for b in(0,-1,1):
            if (k[0]+a,k[1]+b) in V: return V[(k[0]+a,k[1]+b)]
    V[k]=len(P); P.append((float(p[0]),float(p[1]))); i=et.query(Point(p),predicate='dwithin',distance=9.)
    if len(i): i=min(i,key=lambda j:et.geometries[j].distance(Point(p))); city_of[V[k]]=ek[i]
    return V[k]
use=collections.Counter(n for s in D['ST'] for n in set(s['nd'])); nt={}
R={6:14.,5:13.,4:12.,3:11.,2:9.,1:7.,0:5.}; segs=[]
Z=D['ZONE']
spur=D['SPUR']; spt=shapely.prepared.prep(spur.buffer(14)) if False else spur.buffer(12)
for s in D['ST']:
    at=0; p=s['p']; nd=s['nd']
    for i in range(1,len(p)):
        if i==len(p)-1 or use[nd[i]]>1:
            l=LineString(p[at:i+1]); at=i
            if l.length<.5: continue
            for g in [l.intersection(Z).difference(CITY).difference(own).difference(spt)]:
                for q in getattr(g,'geoms',[g]):
                    if q.geom_type=='LineString' and q.length>1.5: segs.append((np.array(q.coords),s))
cross=[];edges=[];c0=len(C);e0=len(E)
for p,s in segs:
    a,b=node(p[0]),node(p[-1])
    if a==b and len(p)<4: continue
    two=not s['o']; k=max(1,min(5,s['k'])); w=s['w']; yard=int(s['k']==0)
    if two: lo=[w/4] if w<12.5 else [w/8,w*3/8]
    else: n=max(1,round(w/3.6)); lo=[(j-(n-1)/2)*w/n for j in range(n)]
    v=R[s['k']]; i=len(edges); q=p.round(2)
    # a street that hangs on to one of the city's begins where that one ends
    for z,n in((0,a),(-1,b)):
        if n in city_of: q[z]=np.round(ends[city_of[n]],2)
    edges.append(dict(a=a,b=b,p=q,lo=lo,w=w,k=k,v=v,n=s['name'],o=int(s['o']),s=yard,rev=-1))
    if two: edges[i]['rev']=e0+i+1; edges.append(dict(a=b,b=a,p=q[::-1],lo=lo,w=w,k=k,v=v,n=s['name'],o=0,s=yard,rev=e0+i))
gid=lambda n:city_of[n] if n in city_of else c0+n
for e in edges: e['a'],e['b']=gid(e['a']),gid(e['b'])
# an end of one of the city's streets that met no node of its own, but lies right by one
pt=STRtree([Point(p) for p in P]); can={}
for n,p in ends.items():
    if n not in city_of.values():
        i=pt.query(Point(p),predicate='dwithin',distance=22.)
        if len(i): can[n]=gid(int(min(i,key=lambda j:pt.geometries[j].distance(Point(p)))))
cn=lambda n:can.get(n,n)
frm=collections.defaultdict(list); to=collections.defaultdict(list)
def head(p,end): d=(p[-1]-p[-2]) if end else (p[1]-p[0]); return math.atan2(d[1],d[0])
for i,e in enumerate(edges): frm[e['a']].append((e0+i,head(e['p'],0),e['rev'],e['k'],e['s'])); to[e['b']].append((e0+i,head(e['p'],1)))
touch={e['a'] for e in edges}|{e['b'] for e in edges}; patch={}
for i,e in enumerate(E):
    if cn(e['a']) in touch: frm[cn(e['a'])].append((i,head(pts[i],0),e['rev'],e['k'],e['s']))
def turn(a,b): return (b-a+math.pi)%(2*math.pi)-math.pi
def nexts(n,h,me,rev): return [x for j,g,r,_,y in frm[n] if j!=rev and j!=me for x in(j,round(turn(h,g),3))]
top={n:max(q[3] for q in v) for n,v in frm.items()}
for i,e in enumerate(edges):
    h=head(e['p'],1); e['nx']=nexts(e['b'],h,e0+i,e['rev']); m=len({x[0] for x in frm[e['b']]}|{x[0] for x in to[e['b']]}); e['ph']=-2 if top.get(e['b'],0)>e['k'] and m>2 else -1
    # a piece that leads nowhere: one turns round there
    e['dead']=0
for i,e in enumerate(E):
    if cn(e['b']) in touch:
        h=head(pts[i],1); n_=nexts(cn(e['b']),h,i,e['rev']); x=[q for j in range(0,len(n_),2) if n_[j]>=e0 for q in n_[j:j+2]]
        if x: patch[i]=x
SHUT=[3724,3725,3726,3727]      # two lanes that run into the walls of the underpass at the motrid station
out=dict(shut=SHUT,first=e0,cross=[[round(p[0],2),round(p[1],2),0,0,1] for p in P],edges=[dict(e,p=[round(float(x),2) for x in e['p'].ravel()],lo=[round(x,2) for x in e['lo']]) for e in edges],patch=patch)
deg=collections.Counter(e['a'] for e in edges)
for n,c in enumerate(out['cross']): c[3]=deg.get(c0+n,0); c[4]=top.get(c0+n,1)
# the real traffic lights: at the crossing of wide streets nearest to each, its arms in two turns
pa=np.array(P); sig=[q for q in json.load(open('signals.json')) if Z.contains(Point(q)) and not CITY.contains(Point(q))]; lit=[]
arms=collections.defaultdict(list)
for i,e in enumerate(edges):
    if e['b']>=c0 and not e['s']: arms[e['b']-c0].append(i)
for q in sig:
    d=np.hypot(*(pa-q).T); c=[n for n in np.nonzero(d<34)[0] if len(arms[n])>=3 and sum(edges[i]['k']>=3 for i in arms[n])>=2]
    if not c: continue
    n=max(c,key=lambda n:(sum(edges[i]['k'] for i in arms[n]),-d[n]))
    if any(np.hypot(*(pa[n]-pa[m]))<60 for m in lit): continue
    lit.append(n); m=max(arms[n],key=lambda i:edges[i]['k']); h0=head(edges[m]['p'],1); out['cross'][n][2]=1
    for i in arms[n]: out['edges'][i]['ph']=0 if abs(math.sin(head(edges[i]['p'],1)-h0))<.7 else 1
print('signals in the quarters',len(sig),'crossings with lights',len(lit),[(round(pa[n][0]),round(pa[n][1])) for n in lit])
json.dump(out,open(sys.argv[3],'w'),separators=(',',':')); print('crossings',len(P),'pieces',len(edges),'hang on to the city at',len(city_of),'pieces of the city that lead on',len(patch),'km',round(sum(np.hypot(*np.diff(e['p'],axis=0).T).sum() for e in edges)/1000))
miss=[(round(p[0]),round(p[1])) for n,p in ends.items() if n not in city_of.values() and n not in can]; print('ends that lead nowhere',len(miss),miss[:12])
if len(sys.argv)>4:
    sl=[s['l'] for s in D['ST']]; t=STRtree(sl); raw=pickle.load(open('raw.pkl','rb'))['S']; rt=STRtree([LineString(s['p']) for s in raw])
    for n,p in list(ends.items())[:400]:
        if n in city_of.values(): continue
        q=Point(p); i=t.nearest(q); j=rt.nearest(q); e=[x for x in E if x['a']==n or x['b']==n][0]
        print((round(p[0]),round(p[1])),e['n'][:18],e['w'],'out',e['out'],'| plan %.1f'%sl[i].distance(q),D['ST'][i]['h'],D['ST'][i]['n'][:16],'| raw %.1f'%rt.geometries[j].distance(q),raw[j]['h'],'in zone',D['ZONE'].contains(q),'end of raw',round(min(Point(raw[j]['p'][k]).distance(q) for k in(0,-1)),1))
