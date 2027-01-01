# plan.pkl -> the ground of the rest of the city: asphalt, kerbs, pavements, yards, water, rails, paint; the same triangles one drives on
# usage: ground.py plan.pkl OUTDIR      (after mesh.py's h.bin)
import sys,pickle,math,json,numpy as np,shapely,shapely.ops,time,os
from shapely.geometry import Polygon,LineString,Point,box
from shapely import STRtree
T0=time.time(); W=sys.argv[2]; PIECE=400.
def say(*a): print('%4.0f'%(time.time()-T0),*a,flush=True)
D=pickle.load(open(sys.argv[1],'rb')); NEW=D['NEW']; CITY=D['CITY']; ST=D['ST']; SPUR=D['SPUR']
HX,HZ,HS,HN,HM=-4300.,-6400.,20.,321,451; H=np.fromfile(W+'/h.bin','f4').reshape(HM,HN).astype(float)
def hy(x,z):
    u=np.clip((np.asarray(x,float)-HX)/HS,0,HN-1.001); v=np.clip((np.asarray(z,float)-HZ)/HS,0,HM-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j
    a=H[j,i];r=H[j,i+1];d=H[j+1,i];b=H[j+1,i+1]
    return np.where(u+v<1,a+(r-a)*u+(d-a)*v,b+(d-b)*(1-u)+(r-b)*(1-v))
R_=json.load(open('/home/user/oyin/godot/models/shirin/road.json')); half=float(np.median(R_['spur']['half']))
HOLE=SPUR.buffer(half-.3,cap_style='flat')
# (between the town's sheet and the strip's two metres are left that are nobody's: the streets go through there too)
from shapely.geometry import box as box_,LineString as LS_
RIM_=CITY.boundary.buffer(2.0).union(box_(-1201.5,-984,1341.5,-978)).intersection(D['ZONE'].buffer(3)); WAY_=shapely.union_all([LS_(np.array(e_['p'],float).reshape(-1,2)).buffer(e_['w']/2,cap_style=2) for e_ in json.load(open('/tmp/claude-0/s/512271166213/scratchpad/sam4/gameD/bin/net.json'))['edges'] if not e_.get('s')]).intersection(RIM_)
D['A']=D['A'].union(WAY_); NEWR=NEW.union(RIM_)
HOLE=HOLE.difference(CITY.buffer(2.5)).difference(CITY.buffer(14).difference(SPUR.buffer(half-3.5)));      # (beside the Shirin road's first metres a street crosses: no gap there)
Z=NEW.union(RIM_).difference(HOLE).intersection(D['ZONE'].buffer(3)).difference(D['LOT']['slab'])                     # (a step in under the edge of the city's own ground)
parts=lambda g:[q for q in getattr(g,'geoms',[g]) if q.geom_type=='Polygon' and q.area>.05]
ASPH,PAVE,STRIP,SOIL,GRASS,WATER,BALLAST,KERB,PAINT,KTOP=range(10); DUST=12
# which triangle of the land
i,j=np.meshgrid(np.arange(HN-1),np.arange(HM-1)); i=i.ravel(); j=j.ravel(); x=HX+i*HS; z=HZ+j*HS
t1=np.stack([x,z,x+HS,z,x,z+HS],1).reshape(-1,3,2); t2=np.stack([x+HS,z,x+HS,z+HS,x,z+HS],1).reshape(-1,3,2); t=np.concatenate([t1,t2])
shapely.prepare(Z); tg=shapely.polygons(t); hit=shapely.intersects(Z,tg); t=t[hit]; tg=tg[hit]; say('triangles of land',len(tg))
inside=shapely.contains_properly(Z,tg)
cls=[(PAINT-8,D['A'])]
lay=[(ASPH,D['A']),(PAVE,D['P']),(STRIP,D['K']),(WATER,D['WAT']),(BALLAST,D['RB'])]; lay=[(c,g.intersection(NEWR if c==ASPH else NEW).difference(HOLE)) for c,g in lay]
# (water under a street or beside a pavement gives way, rails cross the street)
for n in range(1,len(lay)):
    g=lay[n][1]
    for m in range(n): g=g.difference(lay[m][1])
    lay[n]=(lay[n][0],g)
out=[]; rest=tg.copy(); cut=~inside; rest[cut]=shapely.intersection(rest[cut],Z)
def diced(pp):
    """polygons in squares of 200 m, so that they are quick to cut"""
    o=[]
    for p in pp:
        b=p.bounds
        if b[2]-b[0]<260 and b[3]-b[1]<260: o.append(p); continue
        for a in np.arange(math.floor(b[0]/200)*200,b[2],200):
            for c in np.arange(math.floor(b[1]/200)*200,b[3],200):
                q=shapely.clip_by_rect(p,a,c,a+200,c+200); o+=parts(q.buffer(0) if not q.is_valid else q)
    return o
for c,g in lay:
    p=np.array(diced(parts(g)),object)
    if not len(p): continue
    q=STRtree(p).query(tg,predicate='intersects'); w=shapely.intersection(tg[q[0]],p[q[1]]); k=shapely.area(w)>.01; out.append((w[k],np.full(k.sum(),c),q[0][k]))
    o=np.unique(q[0]); ord_=np.argsort(q[0],kind='stable'); q0=q[0][ord_]; q1=q[1][ord_]; st=np.searchsorted(q0,o); en=np.append(st[1:],len(q0))
    u=np.array([shapely.union_all(p[q1[a:b]]) if b-a>1 else p[q1[a]] for a,b in zip(st,en)],object); rest[o]=shapely.difference(rest[o],u); say('class',c,len(w))
k=shapely.area(rest)>.02
gr=[g for g,_ in D['GREEN']]; gt=STRtree(gr) if gr else None; rc=np.full(len(rest),SOIL)
hb=STRtree([h['g'] for h in D['H']]); ce=shapely.centroid(tg); near=hb.query(ce,predicate='dwithin',distance=32)[0]; lone=np.ones(len(tg),bool); lone[near]=False; rc[lone]=GRASS
q=gt.query(ce,predicate='within')[0]; rc[q]=GRASS
out.append((rest[k],rc[k],np.arange(len(rest))[k]))
G=np.concatenate([o[0] for o in out]); C=np.concatenate([o[1] for o in out]); say('pieces',len(G))
G,ix=shapely.get_parts(G,return_index=True); C=C[ix]; k=(shapely.get_type_id(G)==3)&(shapely.area(G)>.01); G=G[k]; C=C[k]
# the town's edge, and six metres beyond it, are lines of the net: between them the land bends to meet the town (hem, below)
for w_ in(.2,6.):
    K_=CITY.buffer(w_,join_style='mitre'); K_=K_.simplify(.02); shapely.prepare(K_); x_=shapely.intersects(G,K_.boundary)&~shapely.covers(K_,G); I_=shapely.intersection(G[x_],K_); O_=shapely.difference(G[x_],K_)
    G=np.concatenate([G[~x_],I_,O_]); C=np.concatenate([C[~x_],C[x_],C[x_]]); G,ix=shapely.get_parts(G,return_index=True); C=C[ix]; k=(shapely.get_type_id(G)==3)&(shapely.area(G)>.004); G=G[k]; C=C[k]
say('pieces cut at the town',len(G))
nv=shapely.get_num_coordinates(G); tri=(nv==4)&(shapely.get_num_interior_rings(G)==0)
T=shapely.constrained_delaunay_triangles(G[~tri]); T,ix=shapely.get_parts(T,return_index=True); C=np.concatenate([C[tri],C[~tri][ix]]); G=np.concatenate([G[tri],T])
V=shapely.get_coordinates(G).reshape(-1,4,2)[:,:3]; ar=np.abs((V[:,1,0]-V[:,0,0])*(V[:,2,1]-V[:,0,1])-(V[:,1,1]-V[:,0,1])*(V[:,2,0]-V[:,0,0]))/2; k=ar>1e-4; V=V[k]; C=C[k]; say('triangles',len(V),{int(c):int((C==c).sum()) for c in np.unique(C)})
# the last metres before the town are laid on the town's own ground (its solid triangles, from edgecut.gd): the land's squares of 20 m cannot follow it everywhere
HW_=np.concatenate([np.fromfile('/tmp/claude-0/s/512271166213/scratchpad/cut/'+s_+'_solid_tri.bin','f4').reshape(-1,11)[:,2:].reshape(-1,3,3).astype(float) for s_ in('samarkand','samarkand2','samarkand3')]); HN_=np.cross(HW_[:,1]-HW_[:,0],HW_[:,2]-HW_[:,0]); k=(abs(HN_[:,1])>.5*np.linalg.norm(HN_,axis=1))&(abs(HN_[:,1])>1e-4); HW_,HN_=HW_[k],HN_[k]; TR_=STRtree(shapely.polygons(HW_[:,:,[0,2]]))
hy0=hy
def hem(p,top=None,wide=6.):                     # (top: there the highest counts, asphalt on asphalt)
    q=shapely.points(p); d=shapely.distance(CITY,q); on=np.nonzero(d<wide)[0]; o=np.zeros(len(p))
    if len(on)==0: return o
    b=shapely.get_coordinates(shapely.shortest_line(q[on],HEM_)).reshape(-1,2,2)[:,1]; b=np.where((d[on]<=0)[:,None],p[on],b); i,t=TR_.query(shapely.points(b),predicate='intersects'); h=HW_[t,0,1]-(HN_[t,0]*(b[i,0]-HW_[t,0,0])+HN_[t,2]*(b[i,1]-HW_[t,0,2]))/HN_[t,1]; y=np.full(len(on),1e9); np.minimum.at(y,i,h)
    if top is not None: k=(h<y[i]+.9)&top[on][i]; np.maximum.at(y,i[k],h[k])
    e=y-hy0(b[:,0],b[:,1]); e=np.where(abs(e)<1.2,np.sign(e)*np.maximum(abs(e)-.05,0),0); o[on]=e*(1-d[on]/wide); return o
HEM_=CITY.buffer(.2,join_style='mitre').boundary; shapely.prepare(HEM_)
up=np.array([0.,.14,.012,0.,0.,-.35,.03,0,0,0]); Y=hy(V[...,0],V[...,1]); he_=hem(V.reshape(-1,2),np.repeat(C==0,3)).reshape(-1,3); Y+=he_; say('corners laid on the town',int((he_!=0).sum()),'most',float(abs(he_).max().round(2))); e=shapely.points(V.reshape(-1,2)); dz=shapely.distance(D['ZONE'].boundary,e).reshape(-1,3); dc=shapely.contains(CITY.buffer(-.3),e).reshape(-1,3)
def hy(x,z): x=np.asarray(x,float); z=np.asarray(z,float); return hy0(x,z)+hem(np.stack([x.ravel(),z.ravel()],1)).reshape(x.shape)
Y+=up[C][:,None]; Y-=np.where((dz<.3)&(shapely.distance(CITY,e).reshape(-1,3)>4),.6,0)+np.where(dc,.09,0)
N=np.cross(np.stack([V[:,1,0]-V[:,0,0],Y[:,1]-Y[:,0],V[:,1,1]-V[:,0,1]],1),np.stack([V[:,2,0]-V[:,0,0],Y[:,2]-Y[:,0],V[:,2,1]-V[:,0,1]],1)); s=np.sign(N[:,1:2]); N*=s; N/=np.linalg.norm(N,axis=1,keepdims=True)
fl=s[:,0]>0                                                                                         # (Godot wants them clockwise from above)
V[fl]=V[fl][:,::-1]; Y[fl]=Y[fl][:,::-1]
P3=[np.stack([V[...,0],Y,V[...,1]],-1)]; NN=[np.repeat(N[:,None],3,1)]; CC=[np.repeat(C[:,None],3,1)]; UV=[V.copy()]
def quads(a,b,ya0,yb0,ya1,yb1,a2,b2,n,c,u0,u1,v0,v1):
    """long faces between two lines a-b (low) and a2-b2"""
    A=np.stack([a[:,0],ya0,a[:,1]],1); B=np.stack([b[:,0],yb0,b[:,1]],1); B2=np.stack([b2[:,0],yb1,b2[:,1]],1); A2=np.stack([a2[:,0],ya1,a2[:,1]],1); m=len(A)
    for q,uv in((np.stack([A,B,B2],1),[(u0,v0),(u1,v0),(u1,v1)]),(np.stack([A,B2,A2],1),[(u0,v0),(u1,v1),(u0,v1)])):
        U=np.stack([np.stack([np.broadcast_to(x_,m),np.broadcast_to(y_,m)],1) for x_,y_ in uv],1); cr=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]); f=(cr*n).sum(1)>0; q[f]=q[f][:,::-1]; U[f]=U[f][:,::-1]
        P3.append(q); NN.append(np.repeat(n[:,None],3,1)); CC.append(np.full((m,3),c)); UV.append(U)
def bits(ls,step=5.):
    """a line in pieces short enough to follow the land: also cut where the land's triangles change"""
    a=[];b=[];s=[]
    for l in ls:
        for g in getattr(l,'geoms',[l]):
            if g.is_empty or g.geom_type!='LineString': continue
            p=np.array(g.coords); d=np.hypot(*np.diff(p,axis=0).T); at=0.
            for k in range(len(d)):
                if d[k]<.02: continue
                n=max(1,int(math.ceil(d[k]/step))); t_=np.linspace(0,1,n+1)[:,None]; q=p[k]+(p[k+1]-p[k])*t_; a.append(q[:-1]); b.append(q[1:]); s.append(at+d[k]*t_[:-1,0]); at+=d[k]
    return (np.concatenate(a),np.concatenate(b),np.concatenate(s)) if a else (np.zeros((0,2)),)*2+(np.zeros(0),)
# kerbs: an upright face all round a pavement, a stone's top along the street
PV=lay[1][1]; AS=lay[0][1]; bd=[p.boundary for p in parts(PV)]; a,b,s=bits(bd); d=b-a; l=np.hypot(*d.T); nn=np.stack([d[:,1],-d[:,0]],1)/l[:,None]
shapely.prepare(PV); mid=(a+b)/2; o=shapely.contains(PV,shapely.points(mid+nn*.06)); nn[o]*=-1                     # (outwards)
shapely.prepare(AS); on=shapely.contains(AS,shapely.points(mid+nn*.25)); inn=shapely.contains(NEW.buffer(-.5),shapely.points(mid)); ya,yb=hy(*a.T),hy(*b.T); n3=np.stack([nn[:,0],0*nn[:,0],nn[:,1]],1)
quads(a[inn],b[inn],(ya-.05)[inn],(yb-.05)[inn],(ya+.142)[inn],(yb+.142)[inn],a[inn],b[inn],n3[inn],KERB,s[inn],(s+l)[inn],0.,.19)
k=on&inn; quads(a[k],b[k],(ya+.147)[k],(yb+.147)[k],(ya+.147)[k],(yb+.147)[k],(a-nn*.16)[k],(b-nn*.16)[k],np.tile([0,1.,0],(k.sum(),1)),KTOP,s[k],(s+l)[k],0.,.16); say('kerb',round(l[k].sum()))
# the dust that wind and wheels leave along a kerb: a band of the street .95 m wide, drawn over the asphalt (the shader lets it run out)
quads(a[k],b[k],(ya+.006)[k],(yb+.006)[k],hy(*(a+nn*.95)[k].T)+.006,hy(*(b+nn*.95)[k].T)+.006,(a+nn*.95)[k],(b+nn*.95)[k],np.tile([0,1.,0],(k.sum(),1)),DUST,s[k],(s+l)[k],0.,.95)
# paint: the middle of the streets, lanes, zebras where wide streets meet
sl=np.array([q['l'] for q in ST],object); tr=STRtree(sl)
def lines(g): return [q for q in getattr(g,'geoms',[g]) if q.geom_type=='LineString' and q.length>.5]
def side(g,o): return [x for q in lines(g) for x in lines(q.offset_curve(o))]
def dash(ls,w,on_,off_):
    o=[]
    for l in ls:
        for g in getattr(l,'geoms',[l]):
            if g.is_empty or g.length<on_: continue
            if off_==0: o.append(g); continue
            for s0 in np.arange(1.,g.length-on_,on_+off_): o.append(shapely.ops.substring(g,s0,s0+on_))
    a,b,_=bits(o); d=b-a; l=np.hypot(*d.T); nn=np.stack([d[:,1],-d[:,0]],1)/l[:,None]*w/2
    k=shapely.contains(AS,shapely.points((a+b)/2)) if len(a) else np.zeros(0,bool); a,b,nn,l=a[k],b[k],nn[k],l[k]; ya,yb=hy(*a.T)+.012,hy(*b.T)+.012; quads(a-nn,b-nn,ya,yb,ya,yb,a+nn,b+nn,np.tile([0,1.,0],(len(a),1)),PAINT,0.,l,0.,1.)
mid_=[];lan=[];zeb=[]
for n,q in enumerate(ST):
    if q['k']<3 or q.get('lk') or q['w']<6: continue
    g=q['l']
    for m in tr.query(g.buffer(1)):
        if m==n or ST[m]['k']<1: continue
        r=ST[m]; pt=g.intersection(r['l'])
        if r['n']==q['n'] and r['k']==q['k'] and r['w']==q['w'] and g.touches(r['l']) and all(min(Point(p_).distance(pt) for p_ in (x_['p'][0],x_['p'][-1]))<.5 for x_ in(q,r)): continue
        for p_ in getattr(pt,'geoms',[pt]):
            if p_.geom_type!='Point': continue
            g=g.difference(p_.buffer(r['w']/2+(5.5 if r['k']>=3 else 1.5)))
            if r['k']>=3 and q['w']>=7:
                for s_ in(1,-1):
                    at=q['l'].project(p_)+s_*(r['w']/2+3.4)
                    if 6<at<q['l'].length-6: zeb.append((q,at))
    if q['o']: 
        n_=max(1,round(q['w']/3.5)); lan+=[x for i_ in range(1,n_) for x in side(g,(i_-n_/2)*q['w']/n_)]
    else:
        mid_.append((g,q['w'])); n_=int(q['w']//2/3.3)
        for i_ in range(1,n_): lan+=[x for s_ in(1,-1) for x in side(g,s_*i_*q['w']/2/n_)]
dash([g for g,w in mid_ if w<12.5],.13,3.,6.); dash([x for g,w in mid_ if w>=12.5 for o in(.14,-.14) for x in side(g,o)],.12,1e-3,0); dash(lan,.12,3.,6.)
zl=[]
for q,at in zeb:
    c=np.array(q['l'].interpolate(at).coords[0]); e=np.array(q['l'].interpolate(at+.5).coords[0]); t_=(e-c)/max(1e-6,np.hypot(*(e-c))); n_=np.array([t_[1],-t_[0]])
    for o in np.arange(-q['w']/2+.6,q['w']/2-.3,.95): zl.append(LineString([c+n_*o-t_*1.7,c+n_*o+t_*1.7]))
dash(zl,.46,1e-3,0); say('zebras',len(zeb))
# rails on their sleepers
ra=[r for r in getattr(D['RAIL'],'geoms',[D['RAIL']])] if not D['RAIL'].is_empty else []
for o in(.76,-.76):
    a,b,s=bits([x for r in ra for x in side(r,o)],8.)
    if not len(a): continue
    d=b-a; l=np.hypot(*d.T); nn=np.stack([d[:,1],-d[:,0]],1)/l[:,None]*.035; ya,yb=hy(*a.T),hy(*b.T)
    quads(a-nn,b-nn,ya+.2,yb+.2,ya+.2,yb+.2,a+nn,b+nn,np.tile([0,1.,0],(len(a),1)),10,s,s+l,0.,.07)
    for s_ in(1,-1): quads(a+nn*s_,b+nn*s_,ya,yb,ya+.2,yb+.2,a+nn*s_,b+nn*s_,np.stack([nn[:,0],0*l,nn[:,1]],1)/.035*s_,11,s,s+l,0.,.2)
P3=np.concatenate(P3); NN=np.concatenate(NN); CC=np.concatenate(CC); UV=np.concatenate(UV); ce=P3.mean(1); ck=np.floor(ce[:,[0,2]]/PIECE).astype(int)
for f in os.listdir(W):
    if f.startswith('ground_'): os.remove(W+'/'+f)
u,inv=np.unique(ck,axis=0,return_inverse=True); tot=0; inv=inv.ravel()
for n,c in enumerate(u):
    k=inv==n; p=P3[k].reshape(-1,3)-[(c[0]+.5)*PIECE,0,(c[1]+.5)*PIECE]; q=np.concatenate([np.round(p,3),np.round(NN[k].reshape(-1,3),2),CC[k].reshape(-1,1),np.where(CC[k].reshape(-1,1)>=7,np.round(UV[k].reshape(-1,2),3),0)],1).astype('f4')
    w,ix,iv=np.unique(q,axis=0,return_index=True,return_inverse=True); fn=W+'/ground_%d_%d'%tuple(c); w[:,:3].astype('f4').tofile(fn+'.v'); w[:,3:6].astype('f4').tofile(fn+'.n'); np.stack([w[:,7],w[:,8]],1).astype('f4').tofile(fn+'.a'); np.stack([w[:,6]*0,w[:,6]],1).astype('f4').tofile(fn+'.b'); iv.ravel().astype('i4').tofile(fn+'.i'); tot+=len(w)
say('squares',len(u),'corners',tot,'triangles',len(P3))
