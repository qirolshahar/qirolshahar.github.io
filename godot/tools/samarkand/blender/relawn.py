# relawn.py WORK : pavings of the open map that are lawns with walks in reality are cut into both (looked at from above, traced or told apart by colour)
# the pieces are cut out of the very triangles that lie there, so the ground keeps its heights; a kerb of stone goes round every lawn
import sys,json,math,pickle,os,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point,MultiPolygon
from shapely.ops import unary_union,linemerge
from shapely.strtree import STRtree
from scipy import ndimage as nd
from PIL import Image,ImageDraw
import mapbox_earcut as earcut
S='/tmp/claude-0/s/512271166213/scratchpad/'; W_=sys.argv[1]; L=json.load(open(W_+'/out/layout2.json')); D=pickle.load(open(W_+'/out/full.pkl','rb')); who=os.path.basename(W_)
if D.get('relawn'): sys.exit('it has been here already: start from the plan before it')
src=open(S+'sun/empty.py').read(); exec(src[src.index('C={}; n_'):src.index('P=[tuple')])
P=lambda r:Polygon(r[0],r[1:]).buffer(0)
def polys(g): return [] if g.is_empty else [g] if g.geom_type=='Polygon' else [p for q in getattr(g,'geoms',[]) for p in polys(q)]
def ring(g): return [[list(map(list,q.exterior.coords[:-1]))]+[list(map(list,h.coords[:-1])) for h in q.interiors] for q in polys(g)]
def way(w,*p): return LineString(p).buffer(w/2,cap_style=2,join_style=1)
def spot(x,z,r): return Point(x,z).buffer(r,quad_segs=12)
def smooth(g,r): return g.buffer(-r).buffer(2*r).buffer(-r)
J=[]                # which paving, its new hard part
if who=='sam':
    q=lambda *p:[(-353+x*.2513,-262+y*.2513) for x,y in p]
    hard=[way(20,*q((842,60),(850,200),(874,357),(925,480),(980,665))),spot(-133.4,-172.3,17.5),spot(-197.2,-160.2,15),
     way(7,*q((405,447),(560,410),(620,405),(690,385),(810,360),(940,330),(1180,287))),way(4,*q((533,30),(570,200),(620,350))),way(5,*q((640,455),(785,760))),way(5,*q((775,755),(985,640))),
     way(3.5,*q((425,450),(520,680),(600,830))),way(5,*q((395,540),(430,770))),Polygon(q((318,765),(412,762),(438,905),(352,930))),
     way(2.4,*q((265,652),(400,650))),way(2.4,*q((350,600),(362,770))),spot(*q((352,655))[0],5),
     way(6,*q((95,560),(120,640),(150,750),(190,900),(232,1060))),way(7,*q((240,120),(262,210),(290,320),(335,430))),Polygon(q((290,295),(392,300),(415,450),(325,445))),
     way(5,*q((40,470),(150,450),(300,425),(430,415))),way(8,*q((20,525),(430,425))),way(14,*q((235,1110),(400,1010),(620,850),(795,775))),spot(*q((645,730))[0],3),
     way(3,*q((1115,130),(1190,350),(1290,600),(1440,1090))),way(3.2,*q((60,35),(1100,112))),way(4.5,*q((1120,560),(1210,830),(1290,940),(1330,1080),(1310,1300))),way(4.5,*q((1140,935),(1400,895))),Polygon(q((1240,925),(1335,915),(1345,1025),(1268,1035))),
     way(5,*q((985,640),(1120,600)))]
    J.append((92,unary_union(hard),True))
if who=='sam4':     # the round garden with eight walks before the station
    c=(-3280.,-3572.); a_=lambda k,r:(c[0]+r*math.sin(math.radians(k)),c[1]-r*math.cos(math.radians(k)))
    J.append((3,unary_union([spot(*c,6.5),spot(*c,18.6).difference(spot(*c,15.4))]+[way(3,c,a_(12+45*k,17)) for k in range(8)]+[way(3.4,c,a_(192,34)),way(3.4,c,a_(12,30)),way(3.4,c,a_(97,30))]),True))
AUTO={'sam':[],'sam2':[16],'sam4':[]}[who]
GR0=unary_union([P(r) for r in L['green']]); houses=[P(b['p']) for b in L['buildings']]; HT=STRtree(houses); CAR=unary_union([P(r) for k in('carriage','service','parking') for r in L[k]])
def looked(g):      # what of a broad paving is green from above
    wide=g.buffer(-4.8).buffer(4.8); x0,z0,x1,z1=g.bounds; m=8; a=win(x0-m,z0-m,x1+m,z1+m); px_=.5; n,k=int((x1-x0+2*m)/px_),int((z1-z0+2*m)/px_); im=np.asarray(Image.fromarray(a).resize((n,k),3)).astype(np.float32)
    r,gg,b=[nd.gaussian_filter(im[...,i],1.0/px_) for i in range(3)]; Y=(r+gg+b)/3; ex=np.maximum(gg,r*.96)-b; hard=(Y>84)&(ex<17); hard=nd.binary_opening(hard,iterations=2); lawn=~nd.binary_dilation(hard,iterations=2); lawn=nd.binary_opening(lawn,iterations=5)
    lab,c=nd.label(lawn); out=[]
    import cv2
    for i in range(1,c+1):
        cs,_=cv2.findContours((lab==i).astype(np.uint8),cv2.RETR_CCOMP,cv2.CHAIN_APPROX_NONE)
        for t in cs:
            if len(t)>8: q=Polygon([(x0-m+(u[0][0]+.5)*px_,z0-m+(u[0][1]+.5)*px_) for u in t]).buffer(0); out.append(q)
    green=unary_union(out).intersection(wide); hs=unary_union([houses[int(i)] for i in HT.query(g)]+[Point(0,0).buffer(.01)]); green=green.difference(hs.buffer(1.6)).difference(CAR.buffer(1.5)).difference(GR0.buffer(1.8)); green=smooth(green.simplify(.8),1.2)
    return unary_union([p.simplify(.35) for p in polys(green) if p.area>45])
for n in AUTO: J.append((n,looked(P(L['ped'][n])),False))
v,uv,f=D['flat']['ped'][:3]; v=np.asarray(v,float); f=np.asarray(f).reshape(-1,3); T=v[f]; cx=T.mean(1); keep=np.ones(len(f),bool); NEW={'ped':[],'green':[],'stone':[]}; TT=STRtree([Polygon(t[:,[0,2]]) for t in T])
def ground(tri): A=np.c_[tri[:,0],tri[:,2],np.ones(3)]; return np.linalg.solve(A,tri[:,1])
def lay(name,g,pl):
    for p in polys(g):
        if p.area<.004: continue
        r=[np.array(p.exterior.coords[:-1])]+[np.array(h.coords[:-1]) for h in p.interiors]; w=np.concatenate(r); e=np.cumsum([len(a) for a in r]).astype(np.uint32); t=earcut.triangulate_float64(w,e).reshape(-1,3)
        if len(t)==0: continue
        a=w[t]; s=(a[:,1,0]-a[:,0,0])*(a[:,2,1]-a[:,0,1])-(a[:,1,1]-a[:,0,1])*(a[:,2,0]-a[:,0,0]); t=np.where((s>0)[:,None],t[:,::-1],t); NEW[name].append((np.c_[w[:,0],w@pl[:2]+pl[2],w[:,1]],w.copy(),t))
P2=[]; G2=[]; tot=0
for n,h,is_hard in J:
    g=P(L['ped'][n]); hs=unary_union([houses[int(i)] for i in HT.query(g)]+[Point(0,0).buffer(.01)])
    lawn=smooth(g.buffer(-.25).difference(h).difference(hs.buffer(1.2)),.8) if is_hard else h.intersection(g)
    lawn=unary_union([p for p in polys(lawn) if p.area>25]); tot+=lawn.area; shapely.prepare(lawn); planes={}
    for i in TT.query(g,predicate='intersects'):
        i=int(i)
        if not keep[i] or not g.buffer(.05).contains(Point(cx[i,0],cx[i,2])): continue
        t=Polygon(T[i][:,[0,2]])
        if t.area<1e-6: continue
        pl=ground(T[i]); planes[i]=pl
        if not lawn.intersects(t): continue
        keep[i]=False; lay('green',t.intersection(lawn),pl); lay('ped',t.difference(lawn),pl)
    ids=list(planes); PT=STRtree([Polygon(T[i][:,[0,2]]) for i in ids])
    def hgt(x,z):
        k=PT.query_nearest(Point(x,z)); pl=planes[ids[int(np.atleast_1d(k)[0])]]; return pl[0]*x+pl[1]*z+pl[2]
    for p in polys(lawn):
        for q in [p.exterior,*p.interiors]:
            l=np.array(shapely.segmentize(q.simplify(.05),3.0).coords); d=np.diff(l,axis=0); s=np.r_[0,np.cumsum(np.hypot(*d.T))]; m=len(l); u=d/np.maximum(np.hypot(*d.T),1e-9)[:,None]; t=np.zeros_like(l); t[:-1]+=u; t[1:]+=u; t[0]+=u[-1]; t[-1]+=u[0]; t/=np.maximum(np.hypot(*t.T),1e-6)[:,None]; nn=np.c_[-t[:,1],t[:,0]]; y=np.array([hgt(*a) for a in l])
            A=l-nn*.09; B=l+nn*.09; up=.10; i=np.arange(m-1); quad=np.concatenate([np.c_[i,i+1,i+m+1],np.c_[i,i+m+1,i+m]])
            for a,ya,b,yb in((A,-.04,A,up),(A,up,B,up),(B,up,B,-.04)):
                w=np.concatenate([np.c_[a[:,0],y+ya,a[:,1]],np.c_[b[:,0],y+yb,b[:,1]]]); uu=np.concatenate([np.c_[s,np.zeros(m)],np.c_[s,np.full(m,.18 if ya==yb else .14)]]); ff=quad.copy(); c=w[ff[0]]; nr=np.cross(c[1]-c[0],c[2]-c[0]); out=np.array([0,1,0]) if ya==yb else np.r_[-nn[0,0],0,-nn[0,1]] if a is A else np.r_[nn[0,0],0,nn[0,1]]
                # (the winding that looks outwards here is the one the ground has: normals point up)
                if float(nr@out)<0: ff=ff[:,::-1]
                NEW['stone'].append((w,uu,ff))
    P2.append((n,g.difference(lawn))); G2.append(lawn); print(who,'paving',n,round(g.area),'m2, lawn',round(lawn.area),len(polys(lawn)))
for n,g in sorted(P2,key=lambda a:-a[0]): L['ped'][n:n+1]=ring(g)
L['green']+=[r for g in G2 for r in ring(g)]
D['flat']['ped']=(v,uv,f[keep])+tuple(D['flat']['ped'][3:])
for k,a in NEW.items():
    if not a: continue
    v0,u0,f0=[np.asarray(x) for x in D['flat'][k][:3]]; n=len(v0); V=[v0];U=[u0];F=[f0.reshape(-1,3)]
    for w,u,t in a: V.append(w); U.append(u); F.append(t+n); n+=len(w)
    D['flat'][k]=(np.concatenate(V).astype(v0.dtype),np.concatenate(U).astype(u0.dtype),np.concatenate(F).astype(f0.dtype))+tuple(D['flat'][k][3:])
D['relawn']=1; json.dump(L,open(W_+'/out/layout2.json','w')); pickle.dump(D,open(W_+'/out/full.pkl','wb'),4)
for g,(n,h,_) in zip(G2,J):
    x0,z0,x1,z1=P([[(a,b) for q in polys(g) for a,b in q.exterior.coords]]).envelope.bounds if False else unary_union([g]).bounds; x0-=15;z0-=15;x1+=15;z1+=15; K=1100/max(x1-x0,z1-z0); im=Image.fromarray(win(x0,z0,x1,z1)).resize((int((x1-x0)*K),int((z1-z0)*K)),3); ov=im.copy(); d=ImageDraw.Draw(ov)
    for p in polys(g): d.polygon([((a-x0)*K,(b-z0)*K) for a,b in p.exterior.coords],fill=(60,255,60),outline=(255,0,0)); [d.polygon([((a-x0)*K,(b-z0)*K) for a,b in h_.coords],fill=(255,120,120)) for h_ in p.interiors]
    Image.blend(im,ov,.35).save(S+f'rl_{who}_{n}.jpg',quality=86)
