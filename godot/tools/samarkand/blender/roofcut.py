# roofcut.py FULL.PKL : a pitched roof is raised over the rectangle round its house. Where a street has cut a corner off the house, the roof would hang over the
# carriageway: there it is cut along the wall, and the wall goes up to meet it. Works on the finished shapes, once, after city.py / infcity.py
import sys,pickle,collections,math,numpy as np,shapely
from shapely.geometry import Polygon,LineString
from shapely.ops import polygonize,unary_union,triangulate
from shapely.strtree import STRtree
PKL=sys.argv[1]; D=pickle.load(open(PKL,'rb'))
if D.get('roofcut'): sys.exit('already cut')
W=np.asarray(D['walls'],float); own=np.full(len(W),-1); gab=np.zeros(len(W),bool)
for n,a in D['wid'].items():
    if len(a): own[a[:,0]]=a[:,1]
    if n=='gable': gab[a[:,0]]=True
# the plan of every house
H=collections.defaultdict(list)
for k in np.flatnonzero((own>=0)&~gab&(W[:,5]-W[:,4]>.2)): H[own[k]].append(k)
FP={};TOP={}
for h,ks in H.items():
    q=W[ks]; g=unary_union(shapely.linestrings(np.round(q[:,:4],2).reshape(-1,2,2))); p=[a for a in polygonize(g)]
    if p: FP[h]=max((r for r in [unary_union(p)] ),key=lambda r:r.area); TOP[h]=q[:,5].max()
hid=np.array(list(FP)); fp=np.array([FP[h] for h in hid],object); top=np.array([TOP[h] for h in hid]); TF=STRtree(fp); print('houses',len(hid),'of',len(H))
tr=[]
for lay in('asphalt','asphalt2','lane','walk','ped'):
    if lay in D['flat']: v=np.asarray(D['flat'][lay][0],float)[:,[0,-1]]; f=np.asarray(D['flat'][lay][-1]).reshape(-1,3); tr.append(shapely.polygons(v[f]))
tr=np.concatenate(tr); tr=tr[shapely.area(tr)>1e-3]; TR=STRtree(tr)
def inter(g):
    j=TR.query(g,predicate='intersects'); return float(shapely.area(shapely.intersection(tr[j],g)).sum()) if len(j) else 0.
# pitched triangles and the house each belongs to
RT=[]      # layer, triangle, house
for lay,(v,uv,f) in D['roof'].items():
    v=np.asarray(v,float); f=np.asarray(f).reshape(-1,3); n=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); l=np.linalg.norm(n,axis=1); pit=np.flatnonzero((l>.2)&(np.abs(n[:,1])<.996*l)); P=shapely.polygons(v[f[pit]][:,:,[0,2]]); i,j=TF.query(P,predicate='intersects')
    a=shapely.area(shapely.intersection(P[i],fp[j])); y=v[f[pit]][:,:,1].min(1); a=np.where(np.abs(y[i]-(top[j]-.12))<.45,a,0); o=np.lexsort((-a,i)); seen=set()
    for q in o:
        if i[q] in seen: continue
        seen.add(i[q])
        if a[q]>.05: RT.append((lay,int(pit[i[q]]),int(j[q])))
by=collections.defaultdict(list); [by[h].append((lay,t)) for lay,t,h in RT]; print('pitched roofs',len(by))
cut=[]
for h,q in by.items():
    R=fp[h].buffer(.60,join_style=2,mitre_limit=2); out=0
    for lay,t in q:
        v,_,f=D['roof'][lay]; T=Polygon(np.asarray(v,float)[np.asarray(f).reshape(-1,3)[t]][:,[0,2]]); d=T.difference(R)
        if d.area>.4: out+=inter(d)
    if out>.7: cut.append(h)
print('roofs over a street',len(cut))
new=collections.defaultdict(lambda:[[],[],[],[]]); dead=collections.defaultdict(set); GV=[];GU=[];GC=[];GW=[]; gone=set(); EV=[]
gv,gu,gf,gc=D['wall']['gable']; gw=D['wid']['gable']; gt={int(h):gc[i*4] for i,h in enumerate(gw[:,1])}
ev,eu,ef,ec=D['wall']['eave']; ew=D['wid']['eave']; em=(ev[0::4]+ev[1::4])/2; ET=STRtree(shapely.points(em[:,[0,2]].astype(float))); edead=set()
WL=shapely.linestrings(W[:,:4].reshape(-1,2,2))
for h in cut:
    R=fp[h].buffer(.47,join_style=2,mitre_limit=2); H_=int(hid[h]); pl=[]
    for lay,t in by[h]:
        v,uv,f=D['roof'][lay]; f=np.asarray(f).reshape(-1,3); a=np.asarray(v,float)[f[t]]; ua=np.asarray(uv,float)[f[t]]; T=Polygon(a[:,[0,2]]); M=np.linalg.inv(np.c_[a[:,[0,2]],np.ones(3)]); pl.append((T,M@a[:,1])); dead[lay].add(t); up=np.cross(a[1]-a[0],a[2]-a[0])[1]>0; r=T.intersection(R)
        for g in (r.geoms if hasattr(r,'geoms') else [r]):
            if g.geom_type!='Polygon' or g.area<.02: continue
            for s in shapely.constrained_delaunay_triangles(g).geoms if hasattr(shapely,'constrained_delaunay_triangles') else [s for s in triangulate(g) if g.contains(s.representative_point())]:
                c=np.array(s.exterior.coords)[:3]; q=np.c_[c,np.ones(3)]; y=q@(M@a[:,1]); w_=q@(M@ua); b=len(new[lay][0]); sg=(c[1,0]-c[0,0])*(c[2,1]-c[0,1])-(c[1,1]-c[0,1])*(c[2,0]-c[0,0])
                new[lay][0]+=[(c[i,0],y[i],c[i,1]) for i in range(3)]; new[lay][1]+=list(w_); new[lay][3]+=[H_]*3; new[lay][2].append((b,b+1,b+2) if (sg<0)==up else (b,b+2,b+1))
    ks=np.array(H[H_]); tone=gt.get(H_)
    if tone is None:
        for n,a in D['wid'].items():
            if n in('eave','gable') or not len(a): continue
            m=np.flatnonzero(a[:,1]==H_)
            if len(m): tone=D['wall'][n][3][m[0]*4]; break
    for ring in [r for g in (fp[h].geoms if hasattr(fp[h],'geoms') else [fp[h]]) for r in [g.exterior,*g.interiors]]:
        c=np.array(ring.coords); area=((c[:-1,0]*c[1:,1]-c[1:,0]*c[:-1,1]).sum())
        for a,e in zip(c[:-1],c[1:]):
            L=float(np.hypot(*(e-a)))
            if L<.15: continue
            mid=(a+e)/2; w0=ks[np.argmin(shapely.distance(WL[ks],shapely.points(mid)))]; d=W[w0,2:4]-W[w0,:2]
            if d@(e-a)<0: a,e=e,a
            for T,m in pl:
                s=T.intersection(LineString([a,e]))
                for g in (s.geoms if hasattr(s,'geoms') else [s]):
                    if g.geom_type!='LineString' or g.length<.08: continue
                    q=np.array(g.coords)[[0,-1]]; q=q if (q[1]-q[0])@(e-a)>0 else q[::-1]; y=np.c_[q,np.ones(2)]@m-.02; yb=TOP[H_]-.02
                    if y.max()<yb+.10: continue
                    y=np.maximum(y,yb+.005); u=[np.hypot(*(p-a))/6 for p in q]; GV+=[(q[0,0],yb,q[0,1]),(q[1,0],yb,q[1,1]),(q[1,0],y[1],q[1,1]),(q[0,0],y[0],q[0,1])]; GU+=[(u[0],0),(u[1],0),(u[1],(y[1]-yb)/6),(u[0],(y[0]-yb)/6)]; GC+=[tone]*4; GW.append((w0,H_))
    for i in np.flatnonzero(gw[:,1]==H_): gone.add(int(i))
    # boards along the eaves: what lies beyond the wall goes
    M_=unary_union([t for t,_ in pl]).buffer(.05)
    for i in ET.query(M_,predicate='intersects'):
        if abs(ev[i*4,1]-(TOP[H_]-.28))>.6 or i in edead: continue
        a,e=ev[i*4].astype(float),ev[i*4+1].astype(float); s=LineString([a[[0,2]],e[[0,2]]]); k=s.intersection(R.buffer(.02,join_style=2))
        if k.length>s.length-.05: continue
        edead.add(int(i)); q=ev[i*4:i*4+4]
        for g in (k.geoms if hasattr(k,'geoms') else [k]):
            if g.geom_type!='LineString' or g.length<.2: continue
            c=np.array(g.coords)[[0,-1]]; t=[np.hypot(*(p-a[[0,2]]))/s.length for p in c]; t.sort(); lerp=lambda x,y,t:x+(y-x)*t
            EV.append((np.array([lerp(q[0],q[1],t[0]),lerp(q[0],q[1],t[1]),lerp(q[3],q[2],t[1]),lerp(q[3],q[2],t[0])]),eu[i*4:i*4+4],ec[i*4:i*4+4],ew[i]))
for lay,d in dead.items():
    v,uv,f=D['roof'][lay]; f=np.asarray(f).reshape(-1,3); keep=np.ones(len(f),bool); keep[list(d)]=False; b=len(v); nv,nu,nf,nb=new[lay]
    D['roof'][lay]=(np.concatenate([v,np.array(nv,np.asarray(v).dtype).reshape(-1,3)]),np.concatenate([uv,np.array(nu,np.asarray(uv).dtype).reshape(-1,2)]),np.concatenate([f[keep],np.array(nf,f.dtype).reshape(-1,3)+b]))
    if lay in D.get('roofb',{}): o_=D['roofb'][lay]; assert len(o_)==b,(lay,len(o_),b); D['roofb'][lay]=np.concatenate([o_,np.array(nb,o_.dtype)])
def redo(name,drop,V,U,C,Wd):
    v,u,f,c=D['wall'][name]; n=len(v)//4; k=np.ones(n,bool); k[list(drop)]=False; m=np.repeat(k,4); wd=D['wid'][name][k]; v=np.concatenate([v[m],np.array(V,np.float32).reshape(-1,3)]); u=np.concatenate([u[m],np.array(U,np.float32).reshape(-1,2)]); c=np.concatenate([c[m],np.array(C,np.float32).reshape(-1,3)]); i=np.arange(len(v)//4)[:,None]*4
    D['wall'][name]=(v,u,np.concatenate([i+[0,1,2],i+[0,2,3]]).astype(np.int32),c); D['wid'][name]=np.concatenate([wd,np.array(Wd,np.int32).reshape(-1,wd.shape[1])])
    if name in D['wst']: s=D['wst'][name]; D['wst'][name]=np.concatenate([s[k],np.zeros(len(Wd),s.dtype)])
D['nosolid']=np.array(sorted({int(gw[i,0]) for i in gone}),int); redo('gable',gone,GV,GU,GC,GW); redo('eave',edead,[p for e in EV for p in e[0]],[p for e in EV for p in e[1]],[p for e in EV for p in e[2]],[e[3] for e in EV])
D['roofcut']=len(cut); pickle.dump(D,open(sys.argv[2] if len(sys.argv)>2 else PKL,'wb')); print('gables gone',len(gone),'walls raised',len(GW),'eaves',len(edead),'->',len(EV))
