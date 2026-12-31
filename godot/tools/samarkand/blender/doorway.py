# doorway.py FULL.PKL [x0,z0,x1,z1] : from every door and gate that opens on grass or bare ground a paved way leads to the pavement or the street before it.
# The strips are cut out of the ground they lie on, so nothing lies over anything else. Once, after city.py and all that changes the plan.
import sys,pickle,json,math,collections,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
PKL=sys.argv[1]; D=pickle.load(open(PKL,'rb')); W=np.asarray(D['walls'],float); SZ=np.load(PKL.replace('full.pkl','fronts.npz')); F=D['flat']; REACH=13.
NEW=set(D.pop('newdoors',[]))      # (after reface.py: only the houses that got a new front)
if D.get('doorway') and not NEW: sys.exit('has its ways already')
DOOR=dict(pgw=[(2.25,3.0)],pgb=[(2.25,3.0)],pgg=[(2.25,3.0)],shu_a=[(4.5,2.4)],alu_a=[(4.5,2.6)],mah_a=[(2.1,1.5)],mah_b=[(2.6,3.)],mah_c=[(6.,2.8),(1.2,1.1)],mah_e=[(5.3,3.1),(1.6,1.05)],kv_a=[(4.5,1.5)],yb_a=[(4.,1.1)],kb_a=[(5.15,3.3)],so_a=[(6.1,1.25)],rc_b=[(3.45,1.35)],grg_a=[(5.85,3.)],gat_a=[(2.1,2.8)],gat_b=[(2.1,3.)],gat_c=[(2.1,2.6)])
tri=lambda l:(np.asarray(F[l][0],float),np.asarray(F[l][2]).reshape(-1,3)); up=lambda v,f:np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
def flat(names):
    P=[]
    for l in names:
        if l in F: v,f=tri(l); n=up(v,f); ok=np.abs(n[:,1])>.6*np.maximum(np.linalg.norm(n,axis=1),1e-9); ok&=np.abs(n[:,1])>1e-3; P.append(shapely.polygons(v[f[ok]][:,:,[0,2]]))
    return np.concatenate(P)
PV=flat(['asphalt','asphalt2','lane','walk','ped','service','parking']); TP=STRtree(PV); low=np.flatnonzero(W[:,5]-W[:,4]>.5); drop=set(D.get('nosolid',np.zeros(0,int)).tolist()); gab=set(D['wid']['gable'][:,0].tolist())-set(np.concatenate([q[:,0] for k,q in D['wid'].items() if k!='gable' and len(q)]).tolist()); low=np.array([k for k in low if k not in drop and k not in gab]); WL=shapely.linestrings(W[low][:,:4].reshape(-1,2,2)); TW=STRtree(WL); WT=STRtree(flat(['water'])) if 'water' in F else None
ST=collections.defaultdict(list); cn=collections.Counter(); seen=set(); mids=[]
def fronts():
    """every picture of a front there is: where it begins, the way along the wall, its width, the wall"""
    for t in DOOR:
        if t not in D['wid'] or not len(D['wid'][t]): continue
        v=np.asarray(D['wall'][t][0],float).reshape(-1,4,3); u=np.asarray(D['wall'][t][1],float).reshape(-1,4,2)
        for (wd,_),q,a in zip(D['wid'][t],v,u):
            if wd<0 or a[1,0]-a[0,0]<.3 or NEW and int(wd) not in NEW: continue
            d=q[1]-q[0]; L=np.hypot(d[0],d[2]); n=a[1,0]-a[0,0]; g=L/n
            for k in range(int(np.floor(a[0,0])),int(np.ceil(a[1,0]))): o=q[0]+d*(k-a[0,0])/n; yield t,o[0],o[1],o[2],d[0]/L,d[2]/L,g/float(SZ[t+'_size'][0]),k,a,wd,L,q[0]
for t,ex,y,ez,dx,dz,sx,_k,_a,wd,_L,_q in fronts():
    w=W[wd]
    if y>w[4]+2.9: cn['upstairs']+=1; continue
    nx,nz=-dz,dx
    for c,wid in DOOR[t]:
        px,pz=ex+dx*sx*c,ez+dz*sx*c; al=(px-_q[0])*dx+(pz-_q[2])*dz; wid*=sx
        if al<0 or al>_L: continue
        k=(round(px),round(pz))
        if k in seen: continue
        seen.add(k); cn['doors']+=1; ray=LineString([(px+nx*.12,pz+nz*.12),(px+nx*REACH,pz+nz*REACH)]); o=Point(px,pz); j=TP.query(ray,predicate='intersects'); d=min((PV[q].intersection(ray).distance(o) for q in j),default=99); jw=TW.query(ray,predicate='intersects'); dw=min((WL[q].intersection(ray).distance(o) for q in jw if W[low[q],4]<w[4]+2.4),default=99)
        if d<.30: cn['on pavement']+=1; continue
        if (dw<d or d>90) and not len(TP.query(Point(px+nx,pz+nz),predicate='dwithin',distance=9.)): cn['deep in the yards']+=1; continue      # (nobody sees it from a street)
        if dw<d:
            cn['wall before it']+=1
            if dw<1.3: cn['too near']+=1; continue
            d=min(dw-.7,1.7)
        big=wid>2; b=(wid+.5)/2 if big else max(wid,1.1)/2+.12
        if d>90: d=2.2; cn['no street near']+=1
        g=Polygon([(px+dx*s*b+nx*e,pz+dz*s*b+nz*e) for s,e in((-1,.0),(1,.0),(1,d+.6),(-1,d+.6))])
        if WT is not None and len(WT.query(g,predicate='intersects')): cn['water']+=1; continue
        ST['service' if big and (round(px)*7+round(pz)*13)%9<4 else 'ped'].append(g); cn['ways']+=1; mids.append((px+nx*d/2,pz+nz*d/2,d/2+b))
print(dict(cn)); U={k:unary_union(v) for k,v in ST.items()}; U['service']=U['service'].difference(U['ped'].buffer(.01)) if 'service' in U else Polygon()
P=[(k,g) for k,u in U.items() for g in (u.geoms if hasattr(u,'geoms') else [u]) if g.geom_type=='Polygon' and g.area>.05]; TS=STRtree([g for _,g in P]); add=collections.defaultdict(lambda:[[],[],0]); tr=lambda g:[s for q in (g.geoms if hasattr(g,'geoms') else [g]) if q.geom_type=='Polygon' and q.area>1e-3 for s in shapely.constrained_delaunay_triangles(q).geoms]
n0=n1=0
for l in('green','yard','soil'):
    if l not in F: continue
    v,f=tri(l); n=up(v,f); G=shapely.polygons(v[f][:,:,[0,2]]); i,j=TS.query(G,predicate='intersects'); by=collections.defaultdict(list); [by[a].append(b) for a,b in zip(i,j)]; keep=np.ones(len(f),bool); nv=[];nf=[];b0=len(v)
    for a,q in by.items():
        if abs(n[a,1])<1e-3: continue
        T=G[a]; p=v[f[a]]; M=np.linalg.inv(np.c_[p[:,[0,2]],np.ones(3)])@p[:,1]; rest=T; hit=False
        def put(g,V,FF,b):
            for s in tr(g):
                c=np.array(s.exterior.coords)[:3]; sg=(c[1,0]-c[0,0])*(c[2,1]-c[0,1])-(c[1,1]-c[0,1])*(c[2,0]-c[0,0]); c=c if (sg<0)==(n[a,1]>0) else c[::-1]; m=b+len(V); V+=[(x,float(np.dot((x,z,1),M)),z) for x,z in c]; FF.append((m,m+1,m+2))
        for k in q:
            kd,g=P[k]; s=T.intersection(g)
            if s.area<.004: continue
            put(s,add[kd][0],add[kd][1],0); rest=rest.difference(g); hit=True
        if hit: keep[a]=False; put(rest,nv,nf,b0); n0+=1
    nv=np.array(nv,np.float32).reshape(-1,3); V=np.concatenate([np.asarray(F[l][0],np.float32),nv]); u=np.concatenate([np.asarray(F[l][1],np.float32),nv[:,[0,2]]]); F[l]=(V,u,np.concatenate([f[keep],np.array(nf,int).reshape(-1,3)]).astype(np.int32))
# a slab over the ditch that runs before the houses
from scipy.spatial import cKDTree
AR=[l for l in('ariq',) if l in F]; nb=0; sv,sf=tri('stone'); sn=up(sv,sf); ok=sn[:,1]>.8*np.maximum(np.linalg.norm(sn,axis=1),1e-9); ok&=sn[:,1]>1e-3; sf=sf[ok]; SG=shapely.polygons(sv[sf][:,:,[0,2]]); ST_=STRtree(SG)
def rim(x,z,dy=.03):
    """how high the lips of the ditch are here"""
    k=ST_.query(Point(x,z),predicate='dwithin',distance=.6); k=k if len(k) else [ST_.nearest(Point(x,z))]; h=[]
    for q in k: p=sv[sf[q]]; m=np.linalg.solve(np.c_[p[:,[0,2]],np.ones(3)],p[:,1]); h.append(np.dot((x,z,1),m))
    return float(np.median(h))+dy
for l in AR:
    v,f=tri(l); n=up(v,f); ok=np.abs(n[:,1])>.5*np.maximum(np.linalg.norm(n,axis=1),1e-9); f=f[ok]; G=shapely.polygons(v[f][:,:,[0,2]]); i,j=TS.query(G,predicate='intersects'); by=collections.defaultdict(list); [by[b].append(a) for a,b in zip(i,j)]; 
    for k,q in by.items():
        kd,g=P[k]; s=unary_union([G[a] for a in q]).buffer(.24,join_style=2).intersection(g)
        if s.area<.05: continue
        nb+=1; V,FF=add[kd][0],add[kd][1]
        for t in tr(s): c=np.array(t.exterior.coords)[:3]; sg=(c[1,0]-c[0,0])*(c[2,1]-c[0,1])-(c[1,1]-c[0,1])*(c[2,0]-c[0,0]); c=c if sg<0 else c[::-1]; b=len(V); V+=[(x,rim(x,z),z) for x,z in c]; FF.append((b,b+1,b+2))
        for r in (s.geoms if hasattr(s,'geoms') else [s]):
            if r.geom_type!='Polygon': continue
            c=np.array(r.exterior.coords)
            for a,e in zip(c[:-1],c[1:]):
                if np.hypot(*(e-a))<.05: continue
                b=len(V); ya,ye=rim(*a),rim(*e); V+=[(a[0],ya,a[1]),(e[0],ye,e[1]),(e[0],ye-.10,e[1]),(a[0],ya-.10,a[1])]; FF+=[(b,b+1,b+2),(b,b+2,b+3),(b,b+2,b+1),(b,b+3,b+2)]
print('slabs over ditches',nb)
for kd,(nv,nf,_) in add.items():
    v,u,f=F[kd][:3] if kd in F else (np.zeros((0,3),np.float32),np.zeros((0,2),np.float32),np.zeros((0,3),np.int32)); nv=np.array(nv,np.float32).reshape(-1,3); F[kd]=(np.concatenate([v,nv]),np.concatenate([u,nv[:,[0,2]]]),np.concatenate([np.asarray(f).reshape(-1,3),np.array(nf,int).reshape(-1,3)+len(v)]).astype(np.int32)); n1+=len(nf)
M_=np.array(mids); T=np.array([(t[0],t[2]) for t in D['trees']]); from scipy.spatial import cKDTree; bad=set()
for a,q in enumerate(cKDTree(T).query_ball_point(M_[:,:2],M_[:,2])):
    for k in q:
        if any(P[s][1].distance(Point(T[k]))<.35 for s in TS.query(Point(T[k]).buffer(.4))): bad.add(k)
print('ground cut',n0,'new',n1,'trees in the way',len(bad)); D['trees']=[t for k,t in enumerate(D['trees']) if k not in bad]; D['tyaw']=[t for k,t in enumerate(D['tyaw']) if k not in bad]
D['doorway']=D.get('doorway',0)+cn['ways']; pickle.dump(D,open(sys.argv[2] if len(sys.argv)>2 else PKL,'wb'))
