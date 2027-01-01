# plan.pkl -> what is drawn: houses, yard walls, ground.   usage: mesh.py plan.pkl OUTDIR
# For every square of 400 m: outdir/house_X_Z.npz and ground_X_Z.npz with v n c uv uv2 i; outdir/h.bin the land's heights (20 m)
import sys,pickle,math,json,collections,numpy as np,shapely,shapely.ops,time,os
from shapely.geometry import Polygon,LineString,Point,box,MultiPolygon
from shapely import STRtree
from multiprocessing import Pool
T0=time.time(); W=sys.argv[2]; os.makedirs(W,exist_ok=True); S='/tmp/claude-0/s/512271166213/scratchpad/'; GD='/home/user/oyin/godot/'
def say(*a): print('%4.0f'%(time.time()-T0),*a,flush=True)
D=pickle.load(open(sys.argv[1],'rb')); NEW=D['NEW']; CITY=D['CITY']; SPUR=D['SPUR']; PIECE=400.
HX,HZ,HS,HN,HM=-4300.,-6400.,20.,321,451
H=np.fromfile(S+'outer/h20d.bin','f4').reshape(HM,HN).astype(float)
gx,gz=np.meshgrid(HX+np.arange(HN)*HS,HZ+np.arange(HM)*HS); gp=shapely.points(gx,gz); inc=shapely.contains(CITY,gp)
# the ground meets that of the sheets exactly: both nets share their corners (big/seam.py), and what had to give fades away within some fifty metres
import scipy.sparse as sps; from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree
SF=np.load(S+'outer/seamfix2.npz'); fx=SF['fix']; df=np.where(fx,SF['val']-H,0.); n_=HN*HM; id_=np.arange(n_).reshape(HM,HN); rr,cc=[],[]
for a_,b__ in((id_[:,:-1],id_[:,1:]),(id_[:-1],id_[1:])): rr+=[a_.ravel(),b__.ravel()]; cc+=[b__.ravel(),a_.ravel()]
rr=np.concatenate(rr); cc=np.concatenate(cc); AD=sps.csr_matrix((np.ones(len(rr)),(rr,cc)),shape=(n_,n_)); LP=sps.diags(np.asarray(AD.sum(1)).ravel()+(HS/150.)**2)-AD; f_=fx.ravel(); fr=~f_; x_=df.ravel().copy(); x_[fr]=spsolve(LP[fr][:,fr].tocsc(),-(LP[fr][:,f_]@x_[f_])); H+=x_.reshape(H.shape); inc=inc|fx; say('seam: given',int(fx.sum()),'moved most',round(float(np.abs(x_[fr]).max()),2))
ds=shapely.distance(SPUR,gp); sp=np.array(SPUR.coords); k=np.clip((80-ds)/48,0,1); k=k*k*(3-2*k)
R_=json.load(open(GD+'models/shirin/road.json')); L3=np.array(R_['spur']['line']).reshape(-1,3)[::4]; dd,ii=cKDTree(L3[:,[0,2]]).query(np.stack([gx.ravel(),gz.ravel()],1)); gap=(L3[ii,1].reshape(H.shape)-H)
H+=np.where(inc|(gap>1.2),0,k*np.clip(gap-0.07,-.6,.6))
# the test ground is level
lx,lz=D['LOT']['at']; i_,j_=int((lx-HX)/HS),int((lz-HZ)/HS); fu,fv=(lx-HX)/HS-i_,(lz-HZ)/HS-j_; y0=H[j_,i_]*(1-fu)*(1-fv)+H[j_,i_+1]*fu*(1-fv)+H[j_+1,i_]*(1-fu)*fv+H[j_+1,i_+1]*fu*fv
k=np.clip(1-(shapely.distance(D['LOT']['yard'],gp)-24)/46,0,1); k=np.where(inc,0,k*k*(3-2*k)); H=H*(1-k)+y0*k
# no street climbs or falls faster than one in six: where the map leads one over the edge of a ravine, the ground gives way to both sides
LNE=json.load(open(W+'/net.json'))['edges']+json.load(open(S+'sam4/gameD/bin/net.json'))['edges']; hold=inc|(ds<30)|(shapely.distance(D['LOT']['yard'],gp)<30); qa,qb=[],[]; LNS=[]
for e_ in LNE:
    l_=LineString(np.array(e_['p'],float).reshape(-1,2)); LNS+=[g_ for g_ in (l_ if abs(o_)<.05 else l_.offset_curve(o_) for o_ in e_.get('lo',[0.])) if not g_.is_empty]
    if l_.length<6: continue
    m_=np.arange(0,l_.length+.01,min(8.,l_.length)); c_=np.array([l_.interpolate(t_).coords[0] for t_ in m_])
    for w_ in(1,2):
        if len(c_)>w_: qa.append(c_[:-w_]); qb.append(c_[w_:])
TLN=STRtree(LNS); qa=np.concatenate(qa); qb=np.concatenate(qb); ok_=~shapely.contains_xy(CITY,qa[:,0],qa[:,1])|~shapely.contains_xy(CITY,qb[:,0],qb[:,1]); qa,qb=qa[ok_],qb[ok_]; GR=.15
def bary(p):
    u=np.clip((p[:,0]-HX)/HS,0,HN-1.001); v=np.clip((p[:,1]-HZ)/HS,0,HM-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j; lo=u+v<1
    return np.where(lo,j*HN+i,(j+1)*HN+i+1),j*HN+i+1,(j+1)*HN+i,np.where(lo,1-u-v,u+v-1),np.where(lo,u,1-v),np.where(lo,v,1-u)
A_=bary(qa); B_=bary(qb); dd_=np.hypot(*(qb-qa).T); h1=H.ravel().copy(); fr_=(~hold).ravel().astype(float); idx=np.stack(A_[:3]+B_[:3]); wt=np.stack(A_[3:]+tuple(-q for q in B_[3:])); wf=wt*fr_[idx]; nn_=(wf**2).sum(0)+1e-3
def over(h): f=(h[idx]*wt).sum(0); return np.sign(f)*np.maximum(0,np.abs(f)-GR*dd_)
e0=np.abs(over(h1))/dd_
for it in range(1500):
    ex=over(h1); k_=np.abs(ex)>.01
    if not k_.any(): break
    st=np.zeros(len(h1)); ct=np.zeros(len(h1)); g_=-ex[k_]/nn_[k_]*wf[:,k_]; np.add.at(st,idx[:,k_],g_); np.add.at(ct,idx[:,k_],(np.abs(g_)>1e-6).astype(float)); h1+=st/np.maximum(ct,1)
df=h1-H.ravel(); tc=np.abs(df)>.02; fx2=(tc|hold.ravel()); AF=sps.diags(np.asarray(AD.sum(1)).ravel()+(HS/45.)**2)-AD; fr2=~fx2; df[~tc]=0; df[fr2]=spsolve(AF[fr2][:,fr2].tocsc(),-(AF[fr2][:,fx2]@df[fx2])); H=H+df.reshape(H.shape); e1=np.abs(over(H.ravel()))/dd_; say('grade: places steeper before',int((e0>.01).sum()),'after',int((e1>.01).sum()),'worst',round(float(e1.max())+GR,2),'moved most',round(float(np.abs(df).max()),1))
H.astype('f4').tofile(W+'/h.bin')
def hy(x,z):
    u=np.clip((np.asarray(x,float)-HX)/HS,0,HN-1.001); v=np.clip((np.asarray(z,float)-HZ)/HS,0,HM-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j
    a=H[j,i];r=H[j,i+1];d=H[j+1,i];b=H[j+1,i+1]
    return np.where(u+v<1,a+(r-a)*u+(d-a)*v,b+(d-b)*(1-u)+(r-b)*(1-v))
half=float(np.median(R_['spur']['half'])); say('spur half',half)
# ------------------------------------------------ houses
F_SIZE=[[4.5,3.4],[4.5,3.9],[4.5,3.9],[4.5,3.9],[4.5,3.4],[4.5,3.9],[4.5,3.9],[4.5,3.4],[9,3.4],[9,3.9],[9,3.9],[9,9.0],[9,4.2],[9,4.4],[9,10.0],[9,9.0],[8,3.6],[8,3.6],[8,3.6],[8,3.6],[6,6],[6,6],[6,6],[6,6],[6,6],[6,6],[9,3.9],[9,9.0],[8,5],[13.2,8.4],[9,3.8],[9,4.2],[8,3.6],[8,3.1],[8,3.6],[8,3.1],[8,3.6],[9,4.6],[9,4.6],[9,9.0],[9,1.5],[9,1.4],[9,7.2],[9,3.3],[9,3.9],[9,3.6],[9,4.3],[9,6.2],[13.2,9.0],[9,7.2],[4,3.3],[13.2,5.6],[13.2,5.6],[9,4.8],[9,2.8],[9,6.2],[4.2,3.3],[4.2,3.3],[4.2,3.4],[8,3.6],[8,3.6],[8,3.1],[8,2.6],[8,2.6]]
# style: fronts of the street side, windows of the yard side, storeys above, blank wall, how often, how the walls are tinted
STY=[dict(f=[16,18],y=[36],u=36,p=20,w=.20,t=[(.50,.50,.50),(.55,.50,.42),(.46,.52,.50),(.56,.52,.38),(.52,.44,.38),(.42,.50,.56),(.50,.54,.42),(.60,.56,.50)]),
     dict(f=[17,32],y=[33],u=33,p=21,w=.24,t=[(.50,.50,.50),(.54,.50,.44),(.47,.48,.50)]),
     dict(f=[19,34],y=[35],u=35,p=21,w=.16,t=[(.50,.47,.45),(.46,.44,.44),(.53,.48,.43)]),
     dict(f=[60,60,59],y=[61],u=61,p=62,w=.22,t=[(.50,.50,.50),(.53,.50,.46),(.47,.47,.47)]),
     dict(f=[59,37],y=[43],u=45,p=25,w=.12,t=[(.50,.48,.43),(.48,.50,.50),(.50,.46,.38),(.44,.49,.46),(.52,.50,.48)]),
     dict(f=[36,38],y=[36],u=36,p=22,w=.06,t=[(.50,.50,.50),(.54,.48,.40)])]
SW=np.array([s['w'] for s in STY]); SW/=SW.sum()
FLATS=[(51,5.6,2),(52,5.6,2),(29,8.4,3),(47,6.2,2),(55,6.2,2),(48,9.0,3)]
SHOP=[1,2,3,5,6,9,10,12,26,31]; PUBL=[(42,7.2,2),(27,9.0,2),(43,3.3,1),(8,3.4,1),(49,7.2,2),(15,9.,2)]
SLATE,METAL,FLATR,EDGE,COPE=64,65,66,67,68
houses=D['H']; cen=np.array([h['g'].centroid.coords[0] for h in houses]); cell=np.floor(cen/PIECE).astype(int)
gs=np.array([h['g'] for h in houses],object); ht=STRtree(gs)
ST=D['ST']; sl=np.array([s['l'] for s in ST],object); stt=STRtree(sl)
# roofs as the picture from above has them
t_=np.load(S+'size/esri_t.npy'); M=np.load(S+'size/esri_m.npy',mmap_mode='r')
def roofs():
    c=np.full((len(houses),3),np.nan); inn=shapely.buffer(gs,-1.2)
    for k,g in enumerate(inn):
        if g.is_empty: g=gs[k]
        x0,z0,x1,z1=g.bounds; i0,j0=int(x0*t_[2]+t_[0]),int(z0*t_[3]+t_[1]); i1,j1=int(x1*t_[2]+t_[0])+1,int(z1*t_[3]+t_[1])+1
        if i0<0 or j0<0 or i1>=M.shape[1] or j1>=M.shape[0]: continue
        m=np.asarray(M[j0:j1,i0:i1]).reshape(-1,3).astype(float)
        if len(m): c[k]=np.median(m,0)
    return c
def lin(c): c=np.asarray(c,float)/255; return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
RC=roofs(); say('roofs seen',np.isfinite(RC[:,0]).sum(),'of',len(RC))
if np.nanmean(RC[:,0])>0: BGR=True
RC=RC[:,::-1]                                                                                # (cv2 wrote b g r)
def dice(*a): return np.random.default_rng(abs(hash(a))%(2**31))
def mk(): return dict(v=[],n=[],c=[],uv=[],uv2=[],i=[],k=0)
def face(o,p,n,c,uv,seed,lay):
    k=o['k']; m=len(p); o['v']+=p; o['n']+=[n]*m; o['c']+=[c]*m; o['uv']+=uv; o['uv2']+=[(seed,lay)]*m
    for j in range(1,m-1): o['i']+=[k,k+j,k+j+1]
    o['k']=k+m
def box_of(g):
    m=g.minimum_rotated_rectangle
    if m.geom_type!='Polygon': return None
    c=np.array(m.exterior.coords)[:4]; e=[c[1]-c[0],c[2]-c[1]]; n=[np.hypot(*v) for v in e]
    if min(n)<.1: return None
    i=int(n[1]>n[0]); u=e[i]/n[i]; return c.mean(0),u,n[i],n[1-i],g.area/(n[0]*n[1])
def decide(k):
    """what a house is: storeys, style, roof; the same whoever asks"""
    h=houses[k]; r=dice(7,h['lot']); q=dice(11,k); g=h['g']; a=g.area; b=box_of(g); c,u,L,Wd,f=b; kd=h['kind']
    near=stt.query(g.buffer(10)); maj=any(ST[i]['k']>=3 and ST[i]['l'].distance(g)<ST[i]['w']/2+9 for i in near)
    lv=h['lv']; T='house'
    if kd in('apartments','dormitory') or lv>=4 or (kd=='yes' and lv==0 and f>.90 and 9.5<Wd<19 and L>32 and a>420 and 2.2<L/Wd<9): T='flats'; lv=lv or (4 if r.random()<.65 else 5)
    elif kd in('industrial','warehouse','hangar','manufacture') or (h['big'] and lv==0 and kd=='yes' and a>900): T='works'; lv=lv or 1
    elif h['big']: T='public'; lv=lv or (2 if a>500 else 1)
    else: lv=lv or (2 if r.random()<(.30 if maj else .12) and a>60 else 1)
    st=int(r.choice(len(STY),p=SW)) if not maj else int(r.choice(len(STY),p=[.10,.18,.10,.27,.25,.10]))
    fh=[3.0,3.3,3.45,3.6][q.integers(4)] if T=='house' else 2.8 if T=='flats' else 3.5 if T=='public' else 5.0 if a<1500 else 6.5
    wall=lv*fh+(.35 if T!='house' else .25 if a>45 else -.35)
    if T=='house' and a<34: wall=2.5+.4*q.random()
    return dict(T=T,lv=lv,st=st,fh=fh,wall=wall,maj=maj,b=b,tint=STY[st]['t'][r.integers(len(STY[st]['t']))],r=r)
PAL_M=[(.271,.037,.031),(.374,.058,.046),(.22,.058,.036),(.024,.124,.071),(.066,.213,.126),(.042,.134,.295),(.128,.245,.403),(.231,.308,.365),(.333,.383,.412),(.458,.491,.502),(.172,.213,.249),(.408,.333,.22)]
def roofcol(k,I):
    q=dice(5,houses[k]['lot']); c=RC[k]
    if not np.isfinite(c[0]):
        if q.random()<.5: g=q.uniform(.20,.36); return (g*1.02,g,g*.95),SLATE
        return PAL_M[q.integers(len(PAL_M))],METAL
    l=lin(c); m=l.mean(); s=(l.max()-l.min())/(l.max()+1e-6); l=l*(1.02 if m<.3 else .9)
    if s>.30 or (l[2]>l[0]*1.10): x=m+(l-m)*1.55; return tuple(np.clip(x,.02,.62)),METAL
    x=m+(l-m)*1.15
    return tuple(np.clip(x,.05,.60)),(SLATE if m<.30 else METAL if q.random()<.45 else SLATE)
def house(o,o2,k,I,hs):
    h=houses[k]; g=h['g']; c,u,L,Wd,f=I['b']; seed=float(dice(3,k).random()); S_=STY[I['st']]; q=dice(13,k)
    P=np.array(shapely.geometry.polygon.orient(g,1.0).exterior.coords)[:-1]                        # (x east, z south: counter-clockwise here is clockwise seen from above)
    n=len(P); base=hy(P[:,0],P[:,1]); floor=float(base.mean()) if I['T']=='house' else float(base.max()); floor=max(floor,float(base.max())-.55); low=float(base.min())-.25
    top=floor+I['wall']; rc,rk=roofcol(k,I); T=I['T']; w=(-u[1],u[0]); w=np.array(w)
    around=[j for j in ht.query(g.buffer(1.2)) if j!=k]
    kindr='flat' if T=='flats' and h['lv']>5 or T!='house' and q.random()<.35 and T!='works' else 'hip' if f>.90 and (T!='house' and Wd>7 or q.random()<.42) else 'gable'
    if T=='house' and kindr=='gable' and g.area<40 : kindr='shed'
    slope={'house':.42,'flats':.36,'public':.34,'works':.16}[T]*(1 if Wd<14 or T=='works' else .8)
    d=(P-c)@w; hw=Wd/2
    def rh(p):
        e=(np.asarray(p)-c)@w
        if kindr=='flat': return 0.
        if kindr=='shed': return slope*.35*(hw-e)
        return slope*(hw-abs(e))
    # walls
    for i in range(n):
        a=P[i]; b_=P[(i+1)%n]; l=float(np.hypot(*(b_-a)))
        if l<.25: continue
        t=(b_-a)/l; nn=(t[1],-t[0]); m=(a+b_)/2; out=Point(m[0]+nn[0]*.45,m[1]+nn[1]*.45); hid=0
        for j in around:
            if gs[j].distance(out)<.05: hid=max(hid,hs.get(j,0))
        hid=float(hy(*m))+hid if hid else -1e9
        if hid>=top-.15: continue
        street=None; wide=0
        if hid<0 and l>2.2:
            for j in stt.query(LineString([m,(m[0]+nn[0]*14,m[1]+nn[1]*14)])):
                s=ST[j]; dd=s['l'].distance(Point(m))-s['w']/2
                if dd<(13 if s['k']>=3 else 6.5) and (street is None or dd<street): street=dd; wide=s['k']
            if street is not None and street>2.5:
                ray=LineString([(m[0]+nn[0]*.6,m[1]+nn[1]*.6),(m[0]+nn[0]*street,m[1]+nn[1]*street)])
                if any(gs[j].intersects(ray) for j in ht.query(ray) if j!=k): street=None
        N=(float(nn[0]),0.,float(nn[1])); tint=(*I['tint'],q.random())
        def quad(y0,y1,lay,uw,v0,v1,ground,ya=None,yb=None):
            g_=.25 if ground else 0.; p0=ya if ya is not None else y0; p1=yb if yb is not None else y0
            face(o,[(a[0],p0,a[1]),(b_[0],p1,b_[1]),(b_[0],y1,b_[1]),(a[0],y1,a[1])],N,tint,[(0,v0-(y0-p0)),(uw,v0-(y0-p1)),(uw,v1),(0,v1)],seed,lay+g_)
        g0=float(hy(*a))-.2; g1=float(hy(*b_))-.2
        if T=='flats':
            y=floor; lay,sz,nl=FLATS[dice(17,h['lot']).integers(len(FLATS))]; ww=F_SIZE[lay][0]; left=I['lv']; rep=max(1,round(l/ww)); side=l<20 and Wd<20 and l<Wd*1.2
            if side: lay2=22 if q.random()<.5 else lay
            else: lay2=lay
            tt=I['tint']; v=I['lv']/nl*sz
            hh=floor+I['lv']*2.8
            if lay2==22: face(o,[(a[0],g0,a[1]),(b_[0],g1,b_[1]),(b_[0],top,b_[1]),(a[0],top,a[1])],N,tint,[(0,g0-floor),(l,g1-floor),(l,top-floor),(0,top-floor)],seed,22.25)
            else:
                face(o,[(a[0],g0,a[1]),(b_[0],g1,b_[1]),(b_[0],floor,b_[1]),(a[0],floor,a[1])],N,tint,[(0,0.),(l,0.),(l,.4),(0,.4)],seed,24.25) if floor-min(g0,g1)>.25 else None
                face(o,[(a[0],floor,a[1]),(b_[0],floor,b_[1]),(b_[0],hh,b_[1]),(a[0],hh,a[1])],N,tint,[(0,0),(rep*ww,0),(rep*ww,v),(0,v)],seed,lay2+.25)
                if top>hh: face(o,[(a[0],hh,a[1]),(b_[0],hh,b_[1]),(b_[0],top,b_[1]),(a[0],top,a[1])],N,tint,[(0,0.5),(l,.5),(l,.5+top-hh),(0,.5+top-hh)],seed,22)
        elif T=='works': quad(floor,top,[22,25,24][dice(19,h['lot']).integers(3)],l,0,top-floor,True,g0,g1)
        elif T=='public':
            lay,sz,nl=PUBL[dice(23,h['lot']).integers(len(PUBL))]; ww=F_SIZE[lay][0]
            if I['maj'] and street is not None and I['lv']<=2 and h['kind'] in('yes','commercial','retail','supermarket') : 
                s_=int(q.choice(SHOP)); w2=F_SIZE[s_][0]; fh=min(3.9,top-floor); quad(floor,floor+fh,s_,max(1,round(l/w2))*w2,0,F_SIZE[s_][1],True,g0,g1)
                if top-floor-fh>1.5: quad(floor+fh,top,43,max(1,round(l/9))*9,0,max(1,round((top-floor-fh)/3.4))*3.3,False)
                elif top-floor-fh>.1: quad(floor+fh,top,25,l,1,1+top-floor-fh,False)
            elif l<4: quad(floor,top,22,l,0,top-floor,True,g0,g1)
            else: quad(floor,top,lay,max(1,round(l/ww))*ww,0,max(1,round(I['lv']/nl))*sz,True,g0,g1)
        else:
            e0=floor+max(0,0); fh=I['fh'] if I['lv']>1 else top-floor; y1=floor+fh
            if l<3.0 or g.area<34: lay=S_['p']; quad(floor,y1,lay,l,0,fh,True,g0,g1)
            elif street is not None:
                shop=I['maj'] and wide>=3 and q.random()<.42 and g.area>45
                lay=int(q.choice(SHOP)) if shop else S_['f'][q.integers(len(S_['f']))]; sz=F_SIZE[lay]; rep=max(1,round(l/sz[0])); 
                if l<sz[0]*.62 and not shop: lay=S_['y'][0]; sz=F_SIZE[lay]; rep=max(.5,round(l/sz[0]*2)/2)
                quad(floor,y1,lay,rep*sz[0],0,sz[1]*.999,True,g0,g1)
            elif hid<-1e8 and q.random()<.55 and l>4.5: lay=S_['y'][0]; sz=F_SIZE[lay]; quad(floor,y1,lay,max(1,round(l/sz[0]))*sz[0],0,sz[1]*.999,True,g0,g1)
            else: quad(floor,y1,S_['p'],l,0,fh,True,g0,g1)
            if top-y1>.6:
                lay=S_['u'] if l>3.5 else S_['p']; sz=F_SIZE[lay]; quad(y1,top,lay,max(1,round(l/sz[0]))*sz[0] if l>3.5 else l,0,sz[1]*.999*max(1,I['lv']-1) if l>3.5 else top-y1,False)
        # the gable above
        if kindr in('gable','shed'):
            ha,hb=rh(a),rh(b_); ea,eb=(a-c)@w,(b_-c)@w; tp=[(b_[0],top+hb,b_[1])]
            if kindr=='gable' and ea*eb<-.01:
                tm=ea/(ea-eb); mm=a+(b_-a)*tm; tp.append((mm[0],top+slope*hw,mm[1]))
            tp.append((a[0],top+ha,a[1])); pts=[(a[0],top,a[1]),(b_[0],top,b_[1])]+tp
            if max(p[1] for p in tp)-top>.12: face(o,pts,N,tint,[(float(np.hypot(p[0]-a[0],p[2]-a[1])),3.+p[1]-top) for p in pts],seed,S_['p'] if T=='house' else 22)
    # roof
    col=(*[float(x) for x in rc],seed); ov=.38 if T=='house' and g.area>34 else .15 if T=='house' else .5
    big=g.buffer(ov,join_style='mitre',mitre_limit=2.5)
    if big.geom_type!='Polygon': big=max(big.geoms,key=lambda x:x.area)
    th=.16
    def plane(q_,nrm,eave,upd):
        """a flat piece of roof: q_ its outline, upd the way up the slope, eave where it begins"""
        Q=np.array(shapely.geometry.polygon.orient(q_,1.0).exterior.coords)[:-1]; al=np.array([-upd[1],upd[0]])
        return Q,[(float(p@al),float((p-eave)@upd)/max(.2,nrm[1])) for p in Q]
    if kindr=='flat':
        y=top-.05; Q=np.array(shapely.geometry.polygon.orient(g,1.0).exterior.coords)[:-1]; m_=min(np.mean(rc),.42); fc=(m_*1.0,m_*.99,m_*.96,seed)
        tri=shapely.constrained_delaunay_triangles(Polygon(Q))
        for tr in tri.geoms: face(o,[(p[0],y,p[1]) for p in np.array(shapely.geometry.polygon.orient(tr,1.0).exterior.coords)[:3]],(0,1,0),fc,[(p[0],p[1]) for p in np.array(tr.exterior.coords)[:3]],seed,FLATR)
        # a parapet
        for i in range(len(Q)):
            a,b_=Q[i],Q[(i+1)%len(Q)]; l=np.hypot(*(b_-a))
            if l<.5: continue
            t=(b_-a)/l; nn=np.array([t[1],-t[0]]); a2,b2=a-nn*.22,b_-nn*.22; yt=top+.5; tint=(*I['tint'],.5); N=(float(nn[0]),0.,float(nn[1]))
            face(o2,[(a[0],top-.06,a[1]),(b_[0],top-.06,b_[1]),(b_[0],yt,b_[1]),(a[0],yt,a[1])],N,tint,[(0,1),(l,1),(l,1.5),(0,1.5)],seed,22)
            face(o2,[(a[0],yt,a[1]),(b_[0],yt,b_[1]),(b2[0],yt,b2[1]),(a2[0],yt,a2[1])],(0,1,0),(.5,.5,.48,.5),[(0,0),(l,0),(l,.2),(0,.2)],seed,COPE)
            face(o2,[(b2[0],top-.05,b2[1]),(a2[0],top-.05,a2[1]),(a2[0],yt,a2[1]),(b2[0],yt,b2[1])],(-N[0],0,-N[2]),tint,[(0,1),(l,1),(l,1.5),(0,1.5)],seed,22)
        return
    e0=hw+ov; edges=[]
    if kindr=='hip':
        hl=L/2+ov; c4=[c+u*sx*hl+w*sy*e0 for sx,sy in((-1,-1),(1,-1),(1,1),(-1,1))]; r0,r1=c-u*max(0,hl-e0),c+u*max(0,hl-e0); ye=top-slope*ov; yr=top+slope*hw
        for (A_,B_,tops) in((0,1,[r1,r0]),(1,2,[r1]),(2,3,[r0,r1]),(3,0,[r0])):
            a,b_=c4[A_],c4[B_]; l=np.hypot(*(b_-a)); t=(b_-a)/l; nn=np.array([t[1],-t[0]]); N=np.array([nn[0]*slope,1,nn[1]*slope]); N/=np.hypot(*[np.hypot(N[0],N[1]),N[2]])
            pts=[(a[0],ye,a[1]),(b_[0],ye,b_[1])]+[(x[0],yr,x[1]) for x in tops]; sl_=math.hypot(1,slope)
            face(o,pts,tuple(float(x) for x in N),col,[(float((np.array([p[0],p[2]])-a)@t),float((a-np.array([p[0],p[2]]))@nn)*sl_) for p in pts],seed,rk); edges.append((a,b_,ye,ye,nn))
    else:
        sides=[(1,),( -1,)] if kindr=='gable' else [(1,)]
        for (s_,) in sides:
            dr=w*s_                                        # away from the ridge, down the slope
            if kindr=='gable':
                far=300; hp=Polygon([c+u*far,c-u*far,c-u*far+dr*far,c+u*far+dr*far]); q_=big.intersection(hp); sl=slope; y_=lambda p:top+slope*(hw-abs((np.asarray(p)-c)@w))
            else: q_=big; sl=slope*.35; y_=lambda p:top+slope*.35*(hw-(np.asarray(p)-c)@w)
            N=np.array([dr[0]*sl,1,dr[1]*sl]); N/=np.sqrt((N**2).sum())
            for g_ in getattr(q_,'geoms',[q_]):
                if g_.geom_type!='Polygon' or g_.area<.3: continue
                Q=np.array(shapely.geometry.polygon.orient(Polygon(g_.exterior).simplify(.02),1.0).exterior.coords)[:-1]; eave=c+dr*e0; upd=-dr; al=np.array([-upd[1],upd[0]])
                uvf=lambda p:(float((p-c)@al),float((p-eave)@upd)*math.hypot(1,sl))
                if len(Q)==4 or Polygon(Q).convex_hull.area<Polygon(Q).area*1.002: face(o,[(p[0],float(y_(p)),p[1]) for p in Q],tuple(float(x) for x in N),col,[uvf(p) for p in Q],seed,rk)
                else:
                    for tr in shapely.constrained_delaunay_triangles(Polygon(Q)).geoms:
                        R=np.array(shapely.geometry.polygon.orient(tr,1.0).exterior.coords)[:3]; face(o,[(p[0],float(y_(p)),p[1]) for p in R],tuple(float(x) for x in N),col,[uvf(p) for p in R],seed,rk)
                for i in range(len(Q)):
                    a,b_=Q[i],Q[(i+1)%len(Q)]; l=np.hypot(*(b_-a))
                    if l<.4 or kindr=='gable' and abs((a-c)@w)<.02 and abs((b_-c)@w)<.02: continue
                    t=(b_-a)/l; edges.append((a,b_,float(y_(a)),float(y_(b_)),np.array([t[1],-t[0]])))
    for a,b_,ya,yb,nn in edges:                              # the edge of the roof: a board a hand high
        l=float(np.hypot(*(b_-a))); face(o2,[(a[0],ya-th,a[1]),(b_[0],yb-th,b_[1]),(b_[0],yb,b_[1]),(a[0],ya,a[1])],(float(nn[0]),0.,float(nn[1])),(*[float(x)*.8 for x in rc],seed),[(0,0),(l,0),(l,th),(0,th)],seed,EDGE)
INFO=[]
def prep(k): I=decide(k); return I
def yards(o,ck,cubes):
    """walls along the small streets where a yard lies behind and no house stands at the street, with a gate to every yard"""
    x0,z0=ck[0]*PIECE,ck[1]*PIECE; sq=box(x0,z0,x0+PIECE,z0+PIECE)
    for j in stt.query(sq):
        s=ST[j]
        if s['k'] not in(1,2) and not(s['k']==3 and s['w']<9): continue
        for side in(1,-1):
            off=s['l'].offset_curve(side*(s['w']/2+(1.25 if s['k']<3 else 2.3)))
            for ln in getattr(off,'geoms',[off]):
                if ln.is_empty or ln.length<5: continue
                n=max(1,round(ln.length/14)); at=0.
                while at<ln.length-3:
                    r=dice(29,j,side,int(at)); lot=float(r.uniform(10,19)); a0,a1=at,min(ln.length,at+lot); at=a1
                    seg=shapely.ops.substring(ln,a0,a1); mid=seg.interpolate(.5,normalized=True)
                    if not(x0<=mid.x<x0+PIECE and z0<=mid.y<z0+PIECE) or not NEWP.contains(mid): continue
                    h_=float(r.uniform(2.1,2.75)); lay=[62,63,63,20,21,25][r.integers(6)]; tint=[(.5,.5,.5),(.54,.5,.43),(.47,.48,.5),(.56,.53,.46),(.45,.50,.47)][r.integers(5)]; gate=False; sd=float(r.random())
                    way=list(seg.simplify(.2).coords)      # (a wall goes round the bend with its street; a straight one would cut across it)
                    for p0,p1 in zip(way[:-1],way[1:]):
                        p0,p1=np.array(p0),np.array(p1); d=p1-p0; l=np.hypot(*d)
                        if l<1.2: continue
                        d/=l; nn=np.array([d[1],-d[0]]); ctr=np.array(s['l'].interpolate(s['l'].project(shapely.Point(*(p0+p1)/2))).coords[0]); m=(p0+p1)/2
                        if nn@(ctr-m)<0: nn=-nn                                   # (towards the street)
                        bk=Polygon([p0,p1,p1-nn*24,p0-nn*24])
                        if not bk.is_valid: continue
                        hb=[gs[q] for q in ht.query(bk) if gs[q].intersects(bk)]
                        if not hb: continue                                       # no house behind: open land stays open
                        seg=LineString([p0,p1]); oth=[ST[q]['l'].buffer(ST[q]['w']/2+1.0) for q in stt.query(seg,'dwithin',distance=9.) if q!=j]+[LNS[q].buffer(1.45) for q in TLN.query(seg,'dwithin',distance=1.6)]+[s['l'].buffer(s['w']/2+.9)]; free=seg
                        for q in oth: free=free.difference(q)
                        for q in hb:
                            if q.distance(seg)<1.6: free=free.difference(q.buffer(1.7,cap_style='square',join_style='mitre'))
                        for f in getattr(free,'geoms',[free]):
                            if f.is_empty or f.length<1.2: continue
                            q0,q1=np.array(f.coords[0]),np.array(f.coords[-1]); L=float(np.hypot(*(q1-q0))); t=(q1-q0)/L; t_ra=[(0,L)]
                            if L>5.2 and not gate:
                                gl=[56,57,58,0,4,7][r.integers(6)]; gw,gh=F_SIZE[gl]; gw=min(gw,4.2); g0=float(r.uniform(.3,L-gw-.3)); gate=True; t_ra=[(0,g0),(g0+gw,L)]
                                a,b_=q0+t*g0,q0+t*(g0+gw); wall(o,a,b_,nn,min(gh,h_+.55),gl,(.5,.5,.5,sd),sd,cubes,True)
                            for ta,tb in t_ra:
                                if tb-ta>.25: wall(o,q0+t*ta,q0+t*tb,nn,h_,lay,(*tint,sd),sd,cubes,False)
def wall(o,a,b_,nn,h_,lay,col,sd,cubes,gate):
    l=float(np.hypot(*(b_-a))); ya,yb=float(hy(*a)),float(hy(*b_)); th=.14 if not gate else .17; sz=F_SIZE[lay]
    if (b_-a)@np.array([-nn[1],nn[0]])<0: a,b_,ya,yb=b_,a,yb,ya
    t=(b_-a)/l
    for s_ in(1,-1):
        m=nn*s_; A_,B_=(a,b_) if s_>0 else (b_,a); y0,y1=(ya,yb) if s_>0 else (yb,ya); lay_=lay if s_>0 or not gate else 25
        uw=max(1,round(l/sz[0]))*sz[0] if gate else l
        tq=[(A_[0]+m[0]*th,y0-.2,A_[1]+m[1]*th),(B_[0]+m[0]*th,y1-.2,B_[1]+m[1]*th),(B_[0]+m[0]*th,y1+h_,B_[1]+m[1]*th),(A_[0]+m[0]*th,y0+h_,A_[1]+m[1]*th)]
        e=(tq[1][0]-tq[0][0])*m[1]-(tq[1][2]-tq[0][2])*m[0]
        if e>0: tq=[tq[1],tq[0],tq[3],tq[2]]
        v1=sz[1]*.999 if gate or lay in(62,63) else h_
        face(o,tq,(float(m[0]),0.,float(m[1])),col,[(0,0),(uw,0),(uw,v1),(0,v1)],sd,lay_+.25)
    for p,s_,y in((a,-1,ya),(b_,1,yb)): face(o,[(p[0]-nn[0]*th,y-.1,p[1]-nn[1]*th),(p[0]+nn[0]*th,y-.1,p[1]+nn[1]*th),(p[0]+nn[0]*th,y+h_,p[1]+nn[1]*th),(p[0]-nn[0]*th,y+h_,p[1]-nn[1]*th)],(float(t[0]*s_),0.,float(t[1]*s_)),col,[(0,0),(.3,0),(.3,h_),(0,h_)],sd,20.25)
    k=th+.05; q=[a-nn*k,b_-nn*k,b_+nn*k,a+nn*k]; ys=[ya,yb,yb,ya]
    face(o,[(p[0],y+h_+.04,p[1]) for p,y in zip(q,ys)],(0,1,0),(.50,.49,.46,sd),[(0,0),(l,0),(l,.4),(0,.4)],sd,COPE)
    for s_ in(1,-1):
        e=nn*k*s_; face(o,[(a[0]+e[0],ya+h_-.05,a[1]+e[1]),(b_[0]+e[0],yb+h_-.05,b_[1]+e[1]),(b_[0]+e[0],yb+h_+.04,b_[1]+e[1]),(a[0]+e[0],ya+h_+.04,a[1]+e[1])],(float(nn[0]*s_),0.,float(nn[1]*s_)),(.48,.47,.44,sd),[(0,0),(l,0),(l,.1),(0,.1)],sd,COPE)
    cubes.append((*a,*b_,th,min(ya,yb)-.3,max(ya,yb)+h_))
NEWP=NEW; shapely.prepare(NEWP)
def save(o,fn,ck):
    c0=np.array([(ck[0]+.5)*PIECE,0,(ck[1]+.5)*PIECE]); v=np.array(o['v'],float)-c0
    i=np.array(o['i'],'i4').reshape(-1,3); n=np.array(o['n'],'f4'); cr=np.cross(v[i[:,1]]-v[i[:,0]],v[i[:,2]]-v[i[:,0]]); flip=(cr*n[i[:,0]]).sum(1)>0; i[flip]=i[flip][:,::-1]     # (Godot: clockwise is the front)
    v.astype('f4').tofile(fn+'.v'); n.tofile(fn+'.n'); np.clip(np.array(o['c'],'f4'),0,1).tofile(fn+'.c'); np.array(o['uv'],'f4').tofile(fn+'.a'); np.array(o['uv2'],'f4').tofile(fn+'.b'); i.astype('i4').tofile(fn+'.i')
    return len(v)
def chunk(ck):
    idx=np.nonzero((cell[:,0]==ck[0])&(cell[:,1]==ck[1]))[0]; o=mk(); o2=mk(); cubes=[]
    near=np.nonzero((np.abs(cell[:,0]-ck[0])<=1)&(np.abs(cell[:,1]-ck[1])<=1)&(cen[:,0]>ck[0]*PIECE-40)&(cen[:,0]<(ck[0]+1)*PIECE+40)&(cen[:,1]>ck[1]*PIECE-40)&(cen[:,1]<(ck[1]+1)*PIECE+40))[0]
    info={int(k):decide(k) for k in near}; hs={k:v['wall'] for k,v in info.items()}
    for k in idx: house(o,o2,int(k),info[int(k)],hs)
    nh=o['k']; yards(o2,ck,cubes)
    if o['k']: save(o,W+'/house_%d_%d'%ck,ck)
    if o2['k']: save(o2,W+'/trim_%d_%d'%ck,ck)
    return ck,o['k'],o2['k'],cubes,[(int(k),info[int(k)]['T'],info[int(k)]['lv'],info[int(k)]['wall']) for k in idx]
if __name__=='__main__':
    for f in os.listdir(W):
        if f.startswith(('house_','trim_')): os.remove(W+'/'+f)
    b=NEW.bounds; cks=[(i,j) for i in range(int(b[0]//PIECE),int(b[2]//PIECE)+1) for j in range(int(b[1]//PIECE),int(b[3]//PIECE)+1) if NEW.intersects(box(i*PIECE,j*PIECE,(i+1)*PIECE,(j+1)*PIECE))]
    only=os.environ.get('ONLY')
    if only: cks=[tuple(map(int,q.split(','))) for q in only.split()]
    cnt=collections.Counter(map(tuple,cell)); cks.sort(key=lambda c:-cnt[c]); say('squares',len(cks))
    with Pool(4) as p: R=p.map(chunk,cks,chunksize=1)
    say('corners',sum(r[1] for r in R),'and of what is seen from near by',sum(r[2] for r in R)); T=collections.Counter(); 
    for r in R:
        for k in r[4]: T[(k[1],k[2])]+=1
    print(T.most_common(16)); pickle.dump(dict(R=R),open(W+'/houses.pkl','wb'))
