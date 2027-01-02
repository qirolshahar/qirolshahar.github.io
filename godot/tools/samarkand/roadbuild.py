# roadbuild.py GROUND SOLID OUT [plan.png] : streets laid anew on the finished city. GROUND: every triangle of the ground (roadbuild_dump.gd),
# SOLID: what cars stand on. Everything that lay on the land inside a street's zone goes, asphalt, kerbs, footway and lines come in its
# place, draped over the very triangles of the land. OUT gets what to cut and what to add (roadbuild_in.gd) and work.pkl for the things
import json,math,sys,os,pickle,numpy as np,collections
import shapely
from shapely.geometry import LineString,Polygon,MultiPolygon,Point,box
from shapely.ops import unary_union,triangulate,linemerge
from shapely.strtree import STRtree
G,SO,O=sys.argv[1:4]; os.makedirs(O,exist_ok=True); net=json.load(open(G+'/net.json')); E=net['edges']
pts=lambda e:list(zip(e['p'][::2],e['p'][1::2]))
def chain(*ids):
    L=[]
    for i in ids: L+= [p for p in pts(E[i]) if not L or math.dist(p,L[-1])>.6]
    return LineString(L)
ROAD,KERB,WALK=.05,.15,.14; KW=.18                      # how high over the land, how wide a kerb
# ---- the streets ----
STREETS=[]
# Boʻstonsaroy street, from the monument to Gur-e Amir: two carriageways of two lanes, trees between them and on both sides
N=chain(605,606,607,608); S_=chain(602,603,604)
n0,n1=N.coords[-2],N.coords[-1]; d=math.dist(n0,n1); N=LineString(list(N.coords)+[(n1[0]+(n1[0]-n0[0])/d*2,n1[1]+(n1[1]-n0[1])/d*2)])
s0,s1=S_.coords[1],S_.coords[0]; d=math.dist(s0,s1); S_=LineString([(s1[0]+(s1[0]-s0[0])/d*1.5,s1[1]+(s1[1]-s0[1])/d*1.5)]+list(S_.coords))
e0,e1=(212.2,418.8),None; N=LineString([e0]+list(N.coords)); S_=LineString(list(S_.coords)+[(207.5,424.0)])
STREETS.append(dict(name='bos',lines=[(N,7.0),(S_,7.0)],wide={N:7.2,S_:8.3},walk=[(S_,'left',3.5+KW+2.3,2.0),(N,'left',3.5+KW+1.5,1.8)],zebra=[125,126],edges=[602,603,604,605,606,607,608],w=7.0,lo=[-1.7,1.7],fill=None,round=3.0))
# Qoʻqsaroy street: one street of twelve metres, not two of three with bare earth between
A1=chain(740,741,742); A2=chain(853)
STREETS.append(dict(name='qoq',lines=[(A1,3.5),(A2,3.5)],wide={A1:1.92,A2:1.92},walk=[],zebra=[],edges=[740,741,742,853],w=3.4,lo=[-2.9],fill=True,round=1.5))
# ---- the ground as it is ----
tri={'ground':[],'edge':[],'paint':[]}; lim=unary_union([l.buffer(40) for s in STREETS for l,_ in s['lines']]); bx=lim.bounds
for dd,i,kk,ox,oy,oz,nv,ni in json.load(open(G+'/idx.json')):
    if dd!='samarkand' or ox+125<bx[0] or ox-125>bx[2] or oz+125<bx[1] or oz-125>bx[3]: continue
    r=np.fromfile(f'{G}/{dd}_{i}.bin',np.uint8); v=np.frombuffer(r[:nv*12].tobytes(),np.float32).reshape(-1,3).astype(float)+np.array([ox,oy,oz]); c=np.frombuffer(r[nv*24:nv*40].tobytes(),np.float32).reshape(-1,4); x=np.frombuffer(r[nv*48:].tobytes(),np.int32).reshape(-1,3); p=v[x]; lo,hi=p.min(1),p.max(1)
    q=np.where((lo[:,0]<bx[2])&(hi[:,0]>bx[0])&(lo[:,2]<bx[3])&(hi[:,2]>bx[1]))[0]; l=np.round(c[x[:,0],0]*255).astype(int)
    for t in q: tri[kk].append((i,int(t),int(l[t]),p[t]))
org={i:np.array([ox,oy,oz]) for dd,i,kk,ox,oy,oz,nv,ni in json.load(open(G+'/idx.json')) if dd=='samarkand'}
kindof={i:kk for dd,i,kk,*_ in json.load(open(G+'/idx.json')) if dd=='samarkand'}
flat=lambda P:Polygon(P[:,[0,2]])
area=lambda P:abs((P[1,0]-P[0,0])*(P[2,2]-P[0,2])-(P[2,0]-P[0,0])*(P[1,2]-P[0,2]))/2
# the land itself: of the grass and earth the lowest
LA=[(i,t,l,P) for i,t,l,P in tri['ground'] if l in(7,8) and area(P)>1e-4]; gt=STRtree([flat(P) for *_,P in LA])
def plane(P):
    n=np.cross(P[1]-P[0],P[2]-P[0]); return P[0],n
def hy(P,x,z):
    a,n=plane(P); return a[1]-(n[0]*(x-a[0])+n[2]*(z-a[2]))/n[1]
base=np.ones(len(LA),bool)
for k,(i,t,l,P) in enumerate(LA):
    c=P.mean(0); q=gt.query(Point(c[0],c[2]),predicate='intersects'); h=[hy(LA[j][3],c[0],c[2]) for j in q if j!=k]
    if h and min(h)<hy(P,c[0],c[2])-.02: base[k]=False
BA=[x for x,b in zip(LA,base) if b]; isbase={(i,t) for i,t,*_ in BA}
# under the old streets there is no land, it was never to be seen: there the land is the street itself, lowered by what it lay over it
bt=STRtree([flat(P) for *_,P in BA]); rise=collections.defaultdict(list)
for i,t,l,P in tri['ground']:
    if l in(7,8) or area(P)<1e-3: continue
    c=P.mean(0); q=bt.query(Point(c[0],c[2]),predicate='intersects')
    if len(q): rise[l].append(c[1]-min(hy(BA[j][3],c[0],c[2]) for j in q))
rise={l:float(np.median(v)) for l,v in rise.items()}; print('over the land',{l:round(v,3) for l,v in rise.items()}); near_=unary_union([l.buffer(16,cap_style=3) for s in STREETS for l,_ in s['lines']])
tg=[(l,P,flat(P)) for i,t,l,P in tri['ground'] if l not in(7,8) and area(P)>1e-4 and flat(P).intersects(near_)]
LN=[flat(P) for *_,P in BA if flat(P).intersects(near_)]; lu=unary_union([q.buffer(.0005) for q in LN]).buffer(-.0035)      # (3 mm over the edge of the land: no light comes through the joints)
H=near_.intersection(unary_union([f.buffer(.001) for *_,f in tg])).difference(lu); HP=[q for q in(H.geoms if hasattr(H,'geoms') else [H]) if q.geom_type=='Polygon' and q.area>2e-3 and q.buffer(-.004).area>1e-4]; h0=sum(q.area for q in HP); bare=[]; nl=len(BA); ltr=STRtree([flat(P) for *_,P in BA]); atr=STRtree([f for *_,f in tg])
def edge_h(x,z,r=.02):
    """the height of the land there is, at its edge"""
    q=[j for j in ltr.query(Point(x,z).buffer(r)) if ltr.geometries[j].distance(Point(x,z))<r]
    return float(np.median([hy(BA[j][3],x,z) for j in q])) if q else None
def street_h(x,z):
    q=[j for j in atr.query(Point(x,z),predicate='intersects') if tg[j][0] in(0,1)]
    return max(hy(tg[j][1],x,z) for j in q)-rise.get(1,.05) if q else None
# one smooth height for all of it: the land's own at the edges, the street's further in
from scipy.interpolate import LinearNDInterpolator,NearestNDInterpolator
sp={}
for q in HP:
    for ring in [q.exterior,*q.interiors]:
        for d in np.arange(0,ring.length,.5): c=ring.interpolate(d); v=edge_h(c.x,c.y); sp.update({(round(c.x,3),round(c.y,3)):v} if v is not None else {})
    b_=q.bounds; inn=q.buffer(-.9)
    for x in np.arange(math.floor(b_[0]/2)*2,b_[2],2.):
        for z in np.arange(math.floor(b_[1]/2)*2,b_[3],2.):
            if not inn.is_empty and inn.contains(Point(x,z)): v=street_h(x,z); sp.update({(x,z):v} if v is not None else {})
SX=np.array(list(sp)); SY=np.array(list(sp.values())); lin=LinearNDInterpolator(SX,SY); nea=NearestNDInterpolator(SX,SY); memo={}
def field(x,z):
    k=(round(x,4),round(z,4))
    if k not in memo:
        v=edge_h(x,z)
        if v is None: v=float(lin(x,z)); v=float(nea(x,z)) if v!=v else v
        memo[k]=v
    return memo[k]
for q in HP:                                      # cut along one lattice, so that neighbours share their corners
    b_=q.bounds; pq=shapely.prepared.prep(q)
    for x in np.arange(math.floor(b_[0]/2)*2,b_[2],2.):
        for z in np.arange(math.floor(b_[1]/2)*2,b_[3],2.):
            for t3 in(((x,z),(x+2,z),(x,z+2)),((x+2,z),(x+2,z+2),(x,z+2))):
                t3=Polygon(t3)
                if not pq.intersects(t3): continue
                c=q.intersection(t3)
                for g_ in(c.geoms if hasattr(c,'geoms') else [c]):
                    if g_.geom_type!='Polygon' or g_.area<1e-6: continue
                    for t_ in shapely.get_parts(shapely.constrained_delaunay_triangles(g_)):
                        V=np.array([(u,field(u,w),w) for u,w in list(t_.exterior.coords)[:3]])
                        if t_.area>1e-7: BA.append((-1,-1,8,V)); bare.append(len(BA)-1)
print('without land %.0f m2, now %.0f'%(h0,sum(area(BA[j][3]) for j in bare)),len(bare)); bt=STRtree([flat(P) for *_,P in BA]); bare=set(bare)
def land(x,z):
    q=bt.query(Point(x,z),predicate='intersects'); return min(hy(BA[j][3],x,z) for j in q) if len(q) else None
old=unary_union([flat(P).buffer(.005) for i,t,l,P in tri['ground'] if l in(0,1,2,3) and area(P)>1e-4])
add=collections.defaultdict(list); solid=[]; cut=collections.defaultdict(dict); zones=[]; work=[]
ground=[i for i in org if kindof[i]=='ground']; paint=[i for i in org if kindof[i]=='paint']; edge=[i for i in org if kindof[i]=='edge']
def tile(L,x,z): return min(L,key=lambda i:max(abs(org[i][0]-x),abs(org[i][2]-z)))
def parts(g): return [q for q in(g.geoms if hasattr(g,'geoms') else [g]) if q.geom_type=='Polygon' and q.area>1e-4]
def tris(g):
    for q in parts(shapely.set_precision(g,.001)):
        for t in shapely.get_parts(shapely.constrained_delaunay_triangles(q)):
            if t.area>1e-5: yield list(t.exterior.coords)[:3]
def lay(g,off,layer,uvf=None,green=1.0,L=None,col=None,solid_=True,only=None):
    """a piece of ground on the land, as high as it is, `off` above it"""
    for q in parts(g):
        for j in bt.query(q):
            if only is not None and j not in only: continue
            P=BA[j][3]; z=q.intersection(flat(P))
            for T in tris(z) if not z.is_empty else []:
                c=np.mean(T,0); i=tile(L or ground,*c); a,n=plane(P); n=n/np.linalg.norm(n); n=n if n[1]>0 else -n; V=[(x,hy(P,x,y)+off,y) for x,y in T]
                if np.cross(np.subtract(V[1],V[0]),np.subtract(V[2],V[0]))[1]>0: V=[V[0],V[2],V[1]]      # (the engine's front runs clockwise)
                for x,y,w in V: u=uvf(x,w) if uvf is not None else (x,w) if n[1]>.8 else (w,y) if abs(n[0])>abs(n[2]) else (x,y); add[i].append([x,y,w,*n,*(col or (layer/255,green,1,1)),*u])
                if solid_: solid.append(V)
def under(Z):
    """a dark sheet a hand below the street: a joint finer than a hair shows it, not the sky"""
    b=Z.bounds; pq=shapely.prepared.prep(Z); mm={}
    def low(x,z):
        if (x,z) not in mm:                                     # (the lowest there is within the pieces that meet here)
            h=[land(x+a+.013,z+b+.017) for a in(-1.5,-.75,0,.75,1.5) for b in(-1.5,-.75,0,.75,1.5)]; mm[x,z]=min((v for v in h if v is not None),default=None) if h[12] is not None else None
        return mm[x,z]
    for x in np.arange(math.floor(b[0]/2)*2,b[2],2.):
        for z in np.arange(math.floor(b[1]/2)*2,b[3],2.):
            for T in(((x,z),(x+2,z),(x+2,z+2)),((x,z),(x+2,z+2),(x,z+2))):
                h=[low(*p) for p in T]
                if None in h or not pq.contains(Polygon(T)): continue
                i=tile(ground,*np.mean(T,0))
                for (u,w),y in zip(T,h): add[i].append([u,y-.12,w,0,1,0,1/255,1,1,1,u,w])
def side(line,lo,hi,layer):
    """an upright face along a line, seen from its right (as x runs east and z south: the side (−dz, dx) points to)"""
    s=0
    for a,b in zip(line[:-1],line[1:]):
        L=math.dist(a,b)
        if L<.01: continue
        n=max(1,int(L/2.5)); nx,nz=-(b[1]-a[1])/L,(b[0]-a[0])/L
        for k in range(n):
            p=[a[0]+(b[0]-a[0])*k/n,a[1]+(b[1]-a[1])*k/n]; q=[a[0]+(b[0]-a[0])*(k+1)/n,a[1]+(b[1]-a[1])*(k+1)/n]; hp,hq=land(*p),land(*q)
            if hp is None or hq is None: continue
            V=[(p[0],hp+lo,p[1],s,0),(p[0],hp+hi,p[1],s,hi-lo),(q[0],hq+hi,q[1],s+L/n,hi-lo),(q[0],hq+lo,q[1],s+L/n,0)]; s+=L/n; i=tile(edge,(p[0]+q[0])/2,(p[1]+q[1])/2)
            o=(0,1,2,0,2,3); c=np.cross(np.subtract(V[1][:3],V[0][:3]),np.subtract(V[2][:3],V[0][:3])); o=o if c[0]*nx+c[2]*nz<0 else (0,2,1,0,3,2)
            add[i]+=[[*V[j][:3],nx,0,nz,layer/255,0,1,1,V[j][3],V[j][4]] for j in o]; solid.append([V[j][:3] for j in o[:3]]); solid.append([V[j][:3] for j in o[3:]])
for s in STREETS:
    lines=s['lines']; new=unary_union([l.buffer(w/2,cap_style=2,join_style=1) for l,w in lines]); hull=unary_union([l.buffer(s['wide'][l],cap_style=2,join_style=1) for l,_ in lines])
    a,b=lines[0][0],lines[1][0]; near=a if Point(a.coords[0]).distance(Point(b.coords[0]))<Point(a.coords[0]).distance(Point(b.coords[-1])) else LineString(list(a.coords)[::-1]); med=Polygon(list(near.coords)+list(b.coords)[::-1]).buffer(0); Z=unary_union([hull,med]).buffer(.5).buffer(-.5)
    if s['fill']: new=unary_union([new,med.intersection(Z)]).buffer(1.2).buffer(-1.2)
    # the wide streets at the ends stay as they are
    far=unary_union(parts(old.difference(unary_union([l.buffer(5.2,cap_style=2) for l,_ in lines]+[med]).buffer(.01)))); Z=Z.difference(far.buffer(.02)) if not s['fill'] else Z
    Z=max(parts(Z),key=lambda q:q.area).buffer(0); keep=unary_union([old.intersection(LineString(pts(e)).buffer(e['w']/2+.25,cap_style=1)) for k,e in enumerate(E) if k not in s['edges'] and LineString(pts(e)).distance(Z)<1]+[old.intersection(unary_union([l.buffer(2.2) for l,_ in lines]))]).intersection(Z); A=unary_union([keep,new.intersection(Z)]).buffer(s['round']).buffer(-s['round']).intersection(Z); A=unary_union([q for q in parts(A.buffer(-.15).buffer(.15)) if q.area>3]); oldout=old.difference(Z).buffer(.12)
    A=unary_union(parts(A)); K=A.buffer(KW,join_style=1).difference(A).difference(oldout).intersection(Z); W=Polygon()
    for l,sd,off,w in s['walk']:
        o=l.parallel_offset(off+w/2,sd,join_style=1); W=unary_union([W,o.buffer(w/2,cap_style=2,join_style=1)])
    zz=[net['zebras'][k] for k in s['zebra']]
    if zz:                                                                          # from one crossing to the other, over the strip between
        cc=[((z[0]+z[2])/2,(z[1]+z[3])/2) for z in zz]; W=unary_union([W,LineString(cc).buffer(1.2,cap_style=2)]); s['over']=cc
    W=W.intersection(Z).difference(A.buffer(KW+.02)); W=unary_union([q for q in parts(W) if q.area>4])
    # odd ends of the old paving that the new street has cut off go as well
    rest=unary_union([flat(P).buffer(.02) for i,t,l,P in tri['ground'] if l<7 and area(P)>1e-4 and flat(P).intersects(Z.buffer(14))]).buffer(-.02).difference(Z); rest=[q for q in parts(rest) if q.area<15 and q.distance(Z)<.05]
    print(s['name'],'odd ends',len(rest),round(sum(q.area for q in rest),1),'m2'); Z=max(parts(unary_union([Z]+[q.buffer(.04) for q in rest])),key=lambda q:q.area)
    s.update(Z=Z,A=A,K=K,W=W,new=new,old=oldout); zones.append(Z)
    # what goes: all that lies on the land in the zone
    pr=shapely.prepared.prep(Z)
    for kk in tri:
        for i,t,l,P in tri[kk]:
            if kk=='ground' and (i,t) in isbase: continue
            if area(P)<1e-4:
                c=P.mean(0)
                if pr.contains(Point(c[0],c[2])): cut[i][t]=[]
                continue
            f=flat(P)
            if not pr.intersects(f): continue
            z=f.difference(Z); out=[]
            if z.area>f.area-1e-4: continue
            M=np.array([[P[0,0],P[1,0],P[2,0]],[P[0,2],P[1,2],P[2,2]],[1,1,1]]); inv=np.linalg.inv(M); wind=np.cross(P[1]-P[0],P[2]-P[0])[1]
            for T in tris(z) if not z.is_empty else []:
                B=[inv@np.array([x,y,1]) for x,y in T]; V=[b@P for b in B]
                if np.cross(V[1]-V[0],V[2]-V[0])[1]*wind<0: B=[B[0],B[2],B[1]]
                out.append([float(x) for b in B for x in b])
            cut[i][t]=out
    lay(A,ROAD,1); lay(K,KERB,10,lambda x,y:(x,y)); lay(W,WALK,5); lay(Z.difference(unary_union([A,K,W]).buffer(-.02)),0,8,only=bare); under(Z.buffer(.4))
    # the kerb's faces: to the road and to the grass
    for q in parts(A):
        for ring,sgn in [(q.exterior,1)]+[(r,1) for r in q.interiors]:
            L=ring.difference(oldout).intersection(Z.buffer(-.01)); L=linemerge(L) if L.geom_type=='MultiLineString' else L
            for g in(L.geoms if hasattr(L,'geoms') else [L]):
                if g.geom_type!='LineString' or g.length<.3: continue
                c=list(g.simplify(.01).coords); m=g.interpolate(min(.1,g.length/2)); m2=g.interpolate(min(.1,g.length/2)+.02); nx,nz=-(m2.y-m.y),(m2.x-m.x); n_=math.hypot(nx,nz)
                if not A.contains(Point(m.x+nx/n_*.05,m.y+nz/n_*.05)): c=c[::-1]
                side(c,ROAD-.02,KERB,10); o=LineString(c).parallel_offset(KW,'left' if True else 'right',join_style=1)
                for h in(o.geoms if hasattr(o,'geoms') else [o]):
                    if h.length<.3: continue
                    k=list(h.simplify(.01).coords); m=h.interpolate(h.length/2); m2=h.interpolate(h.length/2+.02); nx,nz=-(m2.y-m.y),(m2.x-m.x); n_=max(math.hypot(nx,nz),1e-6)
                    if A.buffer(KW+.03).contains(Point(m.x+nx/n_*.1,m.y+nz/n_*.1)): k=k[::-1]
                    side(k,-.03,KERB,10)
                # dust and sand along the kerb
                acc=0; base_=LineString(c)
                strip=A.intersection(base_.buffer(.95,cap_style=2)); lay(strip,ROAD+.004,88,lambda x,y,b=base_:(b.project(Point(x,y)),b.distance(Point(x,y))),L=paint,col=(88/255,0,0,1),solid_=False)
    for q in parts(W):
        for r in [q.exterior]+list(q.interiors):
            c=list(r.coords); 
            if r.is_ccw==(r is q.exterior): c=c[::-1]
            side(c,-.03,WALK,9)
    # the lines
    def stripe(l,w,code,off=None,a=0,b=None):
        z=shapely.ops.substring(l,a,l.length if b is None else b).buffer(w/2,cap_style=2,join_style=2).intersection(A.buffer(-.02))
        if not z.is_empty: lay(z,ROAD+.008,code,(lambda x,y:(x,y)) if code!=128 else (lambda x,y,l=l:(l.project(Point(x,y)),l.distance(Point(x,y))+w/2)),L=paint,col=(code/255,0,0,1),solid_=False)
    cross=[LineString(pts(e)).buffer(e['w']/2+2.5,cap_style=2) for k,e in enumerate(E) if k not in s['edges'] and e['k']>=1 and LineString(pts(e)).distance(Z)<1]; cr=unary_union(cross)
    for c in s.get('over',[]):
        l=min((l for l,_ in lines),key=lambda l:l.distance(Point(c))); t=l.project(Point(c)); p,q=l.interpolate(t-.5),l.interpolate(t+.5); ux,uz=q.x-p.x,q.y-p.y; cr=cr.union(Point(c).buffer(5))
        for k in range(7): o=k-3.0; x,z=c[0]-uz*o,c[1]+ux*o; lay(LineString([(x-ux*1.5,z-uz*1.5),(x+ux*1.5,z+uz*1.5)]).buffer(.25,cap_style=2).intersection(A),ROAD+.009,255,lambda x,y:(x,y),L=paint,col=(1,0,0,1),solid_=False)
    if s['name']=='bos':
        for l,w in lines:
            g=l.difference(cr).intersection(Z)
            for h in(g.geoms if hasattr(g,'geoms') else [g]):
                if h.length<12: continue
                t=3.0
                while t+3<h.length-3: stripe(h,.13,255,a=t,b=t+3); t+=8.0
            for o in(-1.7-.8,-1.7+.8,1.7-.8,1.7+.8):
                h=l.parallel_offset(abs(o),'left' if o>0 else 'right',join_style=1); 
                for h2 in(h.geoms if hasattr(h,'geoms') else [h]): stripe(h2,.72,128)
    else:
        mid=LineString([((near.interpolate(f,normalized=True).x+b.interpolate(f,normalized=True).x)/2,(near.interpolate(f,normalized=True).y+b.interpolate(f,normalized=True).y)/2) for f in np.linspace(.03,.97,24)])
        for o in(-.13,.13): stripe(mid.parallel_offset(abs(o),'left' if o>0 else 'right'),.12,0)
        s['mid']=mid
        for l,w in lines:
            for o in(-.8,.8): stripe(l.parallel_offset(abs(o),'left' if o>0 else 'right',join_style=1),.72,128)
    print(s['name'],'zone',round(Z.area),'asphalt',round(A.area),'kerb',round(K.area),'walk',round(W.area),'cut',sum(len(x) for x in cut.values()))
    work.append({k:v for k,v in s.items() if k not in('wide',)})
# what cars stand on
scut=collections.defaultdict(dict); ZU=unary_union(zones); zp=shapely.prepared.prep(ZU); sadd=collections.defaultdict(list); sorg={}
for dd,i,k,ox,oy,oz,n in json.load(open(SO+'/idx.json')):
    if dd!='samarkand' or k!='ground': continue
    P=np.fromfile(f'{SO}/{dd}_{i}.bin',np.float32).reshape(-1,3,3).astype(float)+np.array([ox,oy,oz]); sorg[i]=np.array([ox,oy,oz]); c=P.mean(1); m=np.where((P[:,:,0].min(1)<ZU.bounds[2])&(P[:,:,0].max(1)>ZU.bounds[0])&(P[:,:,2].min(1)<ZU.bounds[3])&(P[:,:,2].max(1)>ZU.bounds[1]))[0]
    for t in m:
        q=P[t]
        if area(q)<1e-4:
            if zp.contains(Point(c[t,0],c[t,2])): scut[i][int(t)]=[]
            continue
        f=flat(q)
        if not zp.intersects(f): continue
        h=land(c[t,0],c[t,2])
        if h is None or abs(hy(q,c[t,0],c[t,2])-h)<.02: continue
        z=f.difference(ZU); out=[]
        for T in tris(z) if not z.is_empty else []:
            V=[(x,hy(q,x,y),y) for x,y in T]; out.append(V)
        scut[i][int(t)]=out
for V in solid:
    c=np.mean(V,0); i=min(sorg,key=lambda i:max(abs(sorg[i][0]-c[0]),abs(sorg[i][2]-c[2]))); sadd[i].append(V)
man={'mesh':{},'solid':{}}
for i in set(cut)|set(add):
    c=cut.get(i,{}); man['mesh'][str(i)]=1
    rows=[[t,float(len(o)>0),*(o_ if o else [0]*9)] for t,o in c.items() for o_ in (o or [0])]; np.array(rows,np.float32).reshape(-1,11).tofile(f'{O}/m_{i}.cut')
    a=np.array(add.get(i,[]),np.float64).reshape(-1,12); a[:,:3]-=org[i]; a.astype(np.float32).tofile(f'{O}/m_{i}.add')
for i in set(scut)|set(sadd):
    man['solid'][str(i)]=1; np.array(sorted(scut.get(i,{})),np.int32).tofile(f'{O}/s_{i}.cut')
    V=[v for o in scut.get(i,{}).values() for v in o]+sadd.get(i,[]); (np.array(V,np.float64).reshape(-1,3)-sorg[i]).astype(np.float32).tofile(f'{O}/s_{i}.add')
json.dump(man,open(O+'/man.json','w')); pickle.dump(work,open(O+'/work.pkl','wb')); np.array([P for *_,P in BA]).astype(np.float64).tofile(O+'/base.bin'); print('meshes',len(man['mesh']),'triangles added',sum(len(a)//3 for a in add.values()),'solid pieces',len(man['solid']),'solid added',len(solid))
if len(sys.argv)>4:
    from PIL import Image,ImageDraw
    for s in work:
        b=s['Z'].bounds; k=min(1400/(b[2]-b[0]+20),1400/(b[3]-b[1]+20)); im=Image.new('RGB',(int((b[2]-b[0]+20)*k),int((b[3]-b[1]+20)*k)),(200,180,140)); d=ImageDraw.Draw(im); f=lambda c:[((x-b[0]+10)*k,(y-b[1]+10)*k) for x,y in c]
        for g,c in((old,(130,130,130)),(s['Z'],(120,190,90)),(s['A'],(70,70,75)),(s['K'],(250,250,250)),(s['W'],(200,140,110))):
            for q in parts(g):
                d.polygon(f(q.exterior.coords),fill=c)
                for r in q.interiors: d.polygon(f(r.coords),fill=(120,190,90))
        im.save(sys.argv[4].replace('.png','_'+s['name']+'.png'))
