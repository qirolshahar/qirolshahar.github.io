# the places of the station road: the two underpasses (their shape: out/under.json), the tram line, the station.
# sitew.py  (out/layout2a.json, out/map.json, out/ax1.json, out/ax2.json -> out/layout2.json, map2.json, fit.json, lots.json, under.json)
import json,math,random,numpy as np,shapely
from shapely.geometry import Polygon,Point,LineString,box
from shapely.ops import unary_union,substring
from scipy.ndimage import gaussian_filter1d
W='/tmp/claude-0/s/512271166213/scratchpad/sam4/out/'; L=json.load(open(W+'layout2a.json')); M=json.load(open(W+'map.json')); R=random.Random(7)
pl=lambda g:[q for q in (g.geoms if hasattr(g,'geoms') else [g]) if q.geom_type=='Polygon' and q.area>.6]
rg=lambda k:[Polygon(r[0],r[1:]).buffer(0) for r in L[k]]
tol=lambda g:[[[[round(a,2),round(b,2)] for a,b in r.coords[:-1]] for r in [q.exterior]+list(q.interiors)] for q in pl(g)]
def cut(k,g): L[k]=[b for q,raw in zip(rg(k),L[k]) for b in (tol(q.difference(g)) if q.intersects(g) else [raw])]
G=L['land']; GX,GZ,ST=G['x0'],G['z0'],G['step']; H=np.array(G['h'])
def hgt(x,z):
    u=(np.asarray(x)-GX)/ST; v=(np.asarray(z)-GZ)/ST; i=np.clip(u.astype(int),0,H.shape[1]-2); j=np.clip(v.astype(int),0,H.shape[0]-2); a=u-i; b=v-j; h00,h10,h01,h11=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]; return np.where(a+b<1,h00+(h10-h00)*a+(h01-h00)*b,h11+(h01-h11)*(1-a)+(h10-h11)*(1-b))
T=L['trees']; ND=M['nodes']; way=lambda k:LineString([ND[str(i)] for i in M['ways'][k][0] if str(i) in ND])
# ---- the underpasses. s runs along the axis, off to its left; the floor lies DEEP under the crossing
DEEP=5.7; UND=[]; CUTS={}; low=[]
def under(name,f,deck,ends,cw,gap,lanes,tram,slope):
    ax=shapely.segmentize(LineString([p for p in json.load(open(W+f))]),2.0); n=int(ax.length/2)+1; s=np.linspace(0,ax.length,n); P=np.array([ax.interpolate(q).coords[0] for q in s]); P[:,0]=gaussian_filter1d(P[:,0],5,mode='nearest'); P[:,1]=gaussian_filter1d(P[:,1],5,mode='nearest'); s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]
    t=np.gradient(P,axis=0); t/=np.hypot(*t.T)[:,None]; m=np.stack([-t[:,1],t[:,0]],1); g=hgt(P[:,0],P[:,1])
    off=[]
    for p,q in zip(P,m):      # how far out the carriageways run
        c=LineString([p-q*14,p+q*14]); o=[abs(float((np.array(h.coords[0])-p)@q)) for k in lanes for h in [c.intersection(way(k))] if h.geom_type=='Point']; off.append(np.mean(o) if o else np.nan)
    off=np.array(off); i=np.arange(n); ok=~np.isnan(off); off=gaussian_filter1d(np.interp(i,i[ok],off[ok]),6,mode='nearest'); hw=off+cw/2+gap
    a,b=deck; base=min(g[(s>=a)&(s<=b)])-DEEP; fl=np.maximum(np.where(s<a-5,base+(a-5-s)*slope,np.where(s>b+5,base+(s-b-5)*slope,base)),-1e9); fl=np.minimum(fl,g); e0,e1=ends
    fl=np.where((s<e0)|(s>e1),g,fl); fs=gaussian_filter1d(fl,4.5,mode='nearest'); k=np.clip(np.minimum(np.abs(s-e0),np.abs(s-e1))/6,0,1); d=np.where((s>=e0)&(s<=e1),fs,g)
    # where it comes up to the street the two are one
    i0=int(np.argmax(g-d>.10)); i1=n-1-int(np.argmax((g-d>.10)[::-1])); d[:i0]=g[:i0]; d[i1+1:]=g[i1+1:]
    for q in range(9): w=(q+1)/10; d[i0+q]=min(d[i0+q],g[i0+q]) if False else g[i0+q]*(1-w)+d[i0+q]*w; d[i1-q]=g[i1-q]*(1-w)+d[i1-q]*w
    d=gaussian_filter1d(d,1.5,mode='nearest'); d[:i0]=g[:i0]; d[i1+1:]=g[i1+1:]
    print(name,'length',round(s[-1]),'open from',round(s[i0]),'to',round(s[i1]),'floor',round(float(base),2),'steepest %',round(float(np.abs(np.diff(d)/np.diff(s)).max()*100),1),'half width',hw[[i0,int(a/2),int((a+b)/4),int(b/2),i1]].round(1).tolist(),'depth at the mouths',(g-d)[[int(a/2),int(b/2)]].round(2).tolist())
    WL=.45
    def strip(sa,sb,e): k=np.where((s>=sa)&(s<=sb))[0]; return Polygon(np.concatenate([P[k]+m[k]*(hw[k]+e)[:,None],(P[k]-m[k]*(hw[k]+e)[:,None])[::-1]])).buffer(0)
    op=[strip(s[i0],a,WL),strip(b,s[i1],WL)]; CUTS[name]=op
    UND.append(dict(name=name,s=s.round(3).tolist(),p=P.round(3).tolist(),n=m.round(5).tolist(),g=g.round(3).tolist(),y=d.round(3).tolist(),hw=hw.round(3).tolist(),off=off.round(3).tolist(),deck=[a,b],open=[float(s[i0]),float(s[i1])],cw=cw,wall=WL,tram=tram))
    return unary_union(op),strip(s[i0],s[i1],WL)
o1,a1=under('rudakiy','ax1.json',(118,232),(2,352),7.4,.25,['1410559042','1019644092','1019644091','1019644090','1019644089','1214867347'],True,.082)
o2,a2=under('gagarin','ax2.json',(146,213),(40,332),6.8,.25,['110296433','110296374','1502179022','1502179023','1502179024','136894990','143605478'],False,.082)
# ---- the Siyob: a canal in its bed, Daxbet street goes over it on a bridge
def canal(name,rv,road,HW,DEEP_):
    A_=(lambda q:Polygon(q['area'],q.get('holes',[])))(json.load(open(W+'area.json'))).buffer(-.8); l=way(rv).intersection(A_).intersection(box(-186,-3200,400,-2500)); l=max(l.geoms,key=lambda q:q.length) if hasattr(l,'geoms') else l
    n=int(l.length/2)+1; s=np.linspace(0,l.length,n); P=np.array([l.interpolate(q).coords[0] for q in s]); P=np.stack([gaussian_filter1d(P[:,0],2.6,mode='nearest'),gaussian_filter1d(P[:,1],2.6,mode='nearest')],1); s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]
    t=np.gradient(P,axis=0); t/=np.hypot(*t.T)[:,None]; m=np.stack([-t[:,1],t[:,0]],1); R_=unary_union([way(k) for k in road]).buffer(12.6,cap_style=2)
    hit=np.zeros(n,bool)
    for o in np.linspace(-HW,HW,9): hit|=shapely.contains_xy(R_,*(P+m*o).T)
    i=np.where(hit)[0]; a,b=s[i[0]]-1.,s[i[-1]]+1.
    g=np.min([hgt(*(P+m*o).T) for o in(-HW-.4,HW+.4)],0); g=gaussian_filter1d(g,2,mode='nearest'); dk=(s>=a)&(s<=b); mid=(a+b)/2; fall=.002*(s-mid); base=min((g+fall)[dk].min()-DEEP_,(g+fall).min()-2.6); d=base-fall; hw=np.full(n,HW); WL=.45
    print(name,'length',round(s[-1]),'bridge',round(a),round(b),'at',P[(i[0]+i[-1])//2].round(),'water',round(float(base),2),'below the banks',np.percentile(g-d,[0,25,50,75,100]).round(1).tolist())
    def strip(sa,sb,e): k=np.where((s>=sa)&(s<=sb))[0]; return Polygon(np.concatenate([P[k]+m[k]*(hw[k]+e)[:,None],(P[k]-m[k]*(hw[k]+e)[:,None])[::-1]])).buffer(0)
    op=[strip(0,a,WL),strip(b,s[-1],WL)]; CUTS[name]=op
    UND.append(dict(name=name,s=s.round(3).tolist(),p=P.round(3).tolist(),n=m.round(5).tolist(),g=g.round(3).tolist(),y=d.round(3).tolist(),hw=hw.round(3).tolist(),off=[0.]*n,deck=[float(a),float(b)],open=[0.,float(s[-1])],cw=0,wall=WL,tram=False,canal=True))
    return unary_union(op),strip(0,s[-1],WL)
o3,a3=canal('siyob','113599814',('168992268','83813155','1300617138'),7.2,5.4)
IN_=[b for b in L['buildings'] if Polygon(b['p'][0]).intersects(o3.buffer(.5))]; print('houses on the canal go',[(b['id'],round(b['a'])) for b in IN_]); L['buildings']=[b for b in L['buildings'] if b not in IN_]
q_=[(k,round(sum(r.intersection(o3).area for r in rg(k)),1)) for k in('carriage','service','walk','ped')]; print('under the canal now',q_)
for k in('carriage','service','walk','ped','parking','green'): cut(k,o3)
# ---- the bridge over the railway on Motrid street: two ramps between walls of stone, a deck over the rails; it rises where the others dip
def over(name,HW,RISE,SLOPE,DK,SLP):
    q=joinw('167317441'); q=q if q.coords[0][1]>q.coords[-1][1] else LineString(q.coords[::-1]); n=int(q.length/2)+1; s=np.linspace(0,q.length,n); P=np.array([q.interpolate(v).coords[0] for v in s]); P=np.stack([gaussian_filter1d(P[:,0],5,mode='nearest'),gaussian_filter1d(P[:,1],5,mode='nearest')],1); P[0]=q.coords[0]; P[-1]=q.coords[-1]; s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]
    t=np.gradient(P,axis=0); t/=np.hypot(*t.T)[:,None]; m=np.stack([-t[:,1],t[:,0]],1); g=hgt(P[:,0],P[:,1]); c=LineString(P).project(Point(-714.3,-3819)); a,b=c-DK/2,c+DK/2
    top=g[(s>=a)&(s<=b)].max()+RISE; f=np.minimum(top-np.maximum(0,np.abs(s-c)-DK/2-6)*SLOPE,top); f=np.maximum(f,g); f=gaussian_filter1d(f,9,mode='nearest'); f=np.maximum(f,g); k=np.clip(np.minimum(s,s[-1]-s)/14,0,1); d=g+(f-g)*k*k*(3-2*k)
    i=np.where(d-g>.12)[0]; e0,e1=float(s[i[0]]),float(s[i[-1]]); hw=HW+SLP*np.clip(d-g-.4,0,None); WL=.35
    print(name,'length',round(s[-1]),'above the ground from',round(e0),'to',round(e1),'deck',round(a),round(b),'height',round(float((d-g).max()),2),'steepest %',round(float(np.abs(np.diff(d)/np.diff(s)).max()*100),1),'foot half',round(float(hw.max()),1))
    def strip(sa,sb,e): k=np.where((s>=sa)&(s<=sb))[0]; return Polygon(np.concatenate([P[k]+m[k]*(hw[k]+e)[:,None],(P[k]-m[k]*(hw[k]+e)[:,None])[::-1]])).buffer(0)
    op=[strip(e0,a,WL),strip(b,e1,WL)]; CUTS[name]=op
    UND.append(dict(name=name,s=s.round(3).tolist(),p=P.round(3).tolist(),n=m.round(5).tolist(),g=g.round(3).tolist(),y=d.round(3).tolist(),hw=np.full(n,HW).tolist(),foot=hw.round(3).tolist(),off=[0.]*n,deck=[float(a),float(b)],open=[e0,e1],cw=14.8,wall=WL,tram=False,up=True))
    # the bits of street between the last of the plan's street and the ramp's foot
    low=[strip(0,e0+.5,0),strip(e1-.5,s[-1],0)]; L['carriage']=tol(unary_union(rg('carriage')+[v.intersection(LineString(P).buffer(7.4,cap_style=2)) for v in low]))
    return unary_union(op),unary_union([strip(0,s[-1],WL)])
joinw=lambda k:LineString([ND[str(i)] for i in M['ways'][k][0] if str(i) in ND])
o4,a4=over('motrid',8.3,7.6,.043,46.,.30)
IN_=[b for b in L['buildings'] if Polygon(b['p'][0]).intersects(a4.buffer(.6))]
for b in IN_:      # a house that would stand in the ramp gives way as far as it must
    q=Polygon(b['p'][0]).difference(a4.buffer(1.2)).buffer(-1.5,join_style=2).buffer(1.5,join_style=2); q=max(pl(q),key=lambda v:v.area) if pl(q) else None
    if q is None or q.area<40: L['buildings'].remove(b)
    else: b['p']=tol(q)[0][:1]; b['a']=q.area
print('houses at the ramps trimmed',len(IN_)); LANE=unary_union([LineString(r['p']).buffer(r['w']/2) for r in L['roads'] if M['ways'].get(str(r['id']),[0,{}])[1].get('sidelane') or M['ways'].get(str(r['id']),[0,{}])[1].get('below')])
for k in('carriage','service','walk','ped','parking','green'): cut(k,o4)
# the railway under it: nothing stands on its bed, nothing is built there later (infill.py)
RAIL=LineString([p for p in ((ND[str(i)][0],ND[str(i)][1]+(2 if ND[str(i)][1]>-1e9 else 0)*0) for i in M['ways']['141957498'][0] if str(i) in ND)]); RB=RAIL.buffer(11.5,cap_style=2); GONE_=[b for b in L['buildings'] if Polygon(b['p'][0]).intersects(RB)]; print('houses on the rails go',len(GONE_)); L['buildings']=[b for b in L['buildings'] if b not in GONE_]; T[:]=[t for t in T if RAIL.distance(Point(t[0],t[1]))>12.5 or t[0]<-1100]
PK_=json.load(open(W+'../inf/parks_n.json')); PK_['open']+=[[list(map(float,c)) for c in q.exterior.coords[:-1]] for q in (a4.buffer(4.5),RB.intersection(box(-1000,-4000,-300,-3600))) for q in pl(q)]; json.dump(PK_,open(W+'../inf/parks_b.json','w'))
L['ped']+=tol(o3.buffer(2.6,join_style=2).difference(o3).difference(unary_union(rg('carriage')+rg('service')+rg('walk')+rg('ped')+[Polygon(b['p'][0]).buffer(.05) for b in L['buildings']])).intersection((lambda q:Polygon(q['area'],q.get('holes',[])))(json.load(open(W+'area.json')))))      # a paved way along both banks
OP=unary_union([o1,o2,o3,o4]); AL=unary_union([a1,a2,a3,a4]); json.dump(UND,open(W+'under.json','w'))
T[:]=[t for t in T if AL.distance(Point(t[0],t[1]))>2.6]
print('houses in the way',[b['id'] for b in L['buildings'] if Polygon(b['p'][0]).intersects(OP.buffer(1))])
# the tubes' own roads: they belong to the net, not to the plan of the ground
for k,(r,t) in M['ways'].items():
    if t.get('tunnel')=='yes' and t.get('highway') in('primary','secondary'):
        p=[ND[str(i)] for i in r if str(i) in ND]; w=7.4 if t['highway']=='primary' else 6.8
        if len(p)>1: L['roads'].append(dict(id=int(k),kind=t['highway'],name=t.get('name',''),one=not t.get("raised"),lanes=4 if t.get("raised") else 2,w=14.8 if t.get("raised") else w,round=False,nodes=[i for i in r if str(i) in ND],p=[[round(a,2),round(b,2)] for a,b in p],low=2 if t.get('raised') else 1)); low.append(int(k))
for r in L['roads']:
    if M['ways'].get(str(r['id']),[0,{}])[1].get('below'): r['low']=1      # these pass under the bridge: whoever drives there is on the lower of two levels
print('low roads',low)
ALS=a1.buffer(-.3).union(a2.buffer(-.3))
for r in L['roads']:                                     # on the ramps the streets are as wide as the tubes
    if r.get('low') or r['kind'] not in('primary','secondary') or not r['name'].startswith(('Rudakiy','Gagarin')): continue
    q=LineString(r['p'])
    if q.intersection(a1).length>.35*q.length and r['name'].startswith('Rudakiy'): r['w']=min(r['w'],8.4); r['lanes']=2
    if q.intersection(a2).length>.35*q.length and r['name'].startswith('Gagarin'): r['w']=min(r['w'],7.4); r['lanes']=2
# ---- the tram: two tracks in the middle of Rudakiy street, on slabs
A=(lambda _q:Polygon(_q['area'],_q.get('holes',[])))(json.load(open(W+'area.json'))); TR=[]
for k,(r,t) in M['ways'].items():
    if t.get('railway')!='tram' or t.get('tunnel')=='yes': continue
    p=[ND[str(i)] for i in r if str(i) in ND]
    if len(p)<2: continue
    g=LineString(p).intersection(A.buffer(-.6)).difference(OP)
    for q in (g.geoms if hasattr(g,'geoms') else [g]):
        if q.geom_type=='LineString' and q.length>6: TR.append(q)
CAR=unary_union(rg('carriage')); BED=unary_union([q.buffer(1.62,cap_style=2,join_style=1) for q in TR]).buffer(.35).buffer(-.35); X=unary_union([LineString(r['p']).buffer(r['w']/2+1.2,cap_style=2) for r in L['roads'] if r['kind'] not in('service',) and not r.get('low') and not r['name'].startswith('Rudakiy') and r['kind']!='primary_link'])
for k in('green','walk','ped'): cut(k,BED)
gap=BED.difference(CAR); L['carriage']+=tol(gap); L['carriage']=tol(unary_union(rg('carriage')).buffer(.02)); L['tram']=[[[round(a,2),round(b,2)] for a,b in q.coords] for q in TR]; L['trambed']=tol(BED.difference(X).difference(OP)); cut('carriage',unary_union(rg('trambed'))); T[:]=[t for t in T if BED.distance(Point(t[0],t[1]))>1.6]
print('tram',round(sum(q.length for q in TR)),'m, bed',round(BED.area),'m2')
# ---- the station
B=L['buildings']; IDX={b['id']:b for b in B}; NID=[8200000000]
def look(k,st,tint,plain,**kw): d=dict(k=k,stack=st,back=st,tint=tint,plain=plain,roof='flat',kind=None,src='landmark',poi=[],inst=None,par=.5,pt=None); d.update(kw); return d
def frame(p,tx,tz):
    q=np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; c=q.mean(0); best=None
    for i in range(4):
        a,b=q[i],q[(i+1)%4]; m=(a+b)/2; n=(m-c)/np.hypot(*(m-c)); s=n[0]*tx+n[1]*tz
        if best is None or s>best[0]: best=(s,m,(b-a)/np.hypot(*(b-a)),n,np.hypot(*(b-a)),2*np.hypot(*(m-c)))
    return best[1:]
O0=np.array([-3195.5,-3576.7]); AX=np.array([.99,.141]); AX/=np.hypot(*AX); NX=np.array([-AX[1],AX[0]]); lo=lambda u,v:[round(float(c),2) for c in O0+AX*u+NX*v]; rc=lambda a,b,c,d:Polygon([lo(a,c),lo(b,c),lo(b,d),lo(a,d)])      # u along the front, v out of it (stationw.py builds the hall and the tower)
b=IDX[-2973467]; B.remove(b)
for i,(q,lv,k) in enumerate(((rc(-80.3,-26.6,-47.9,-1.5),2,'arc_a'),(rc(64.6,80.3,-46.1,-22.1),2,'arc_a'))):
    n=dict(b); n.update(id=NID[0]+1+i,p=tol(q)[0],lv=lv,a=q.area,look=look('st_wing',[[k,4.2,None],['htl_u',3.4,None]],['efe2c6'],'wst_plain')); B.append(n)
HALL=rc(-26.5,64.5,-59.5,3.8); TOW=rc(-40.6,-25.4,1.4,16.6)
FRONT=rc(-34,94,8,62); BACKV=rc(-16,16,60,122)      # the garden before the hall: conifers and low growth, so that the front is seen
for i,t in enumerate(T):
    if FRONT.contains(Point(t[0],t[1])) or BACKV.contains(Point(t[0],t[1])): t[2]=4; t[3]=round(.40+.06*(i%5),2)
T[:]=[t for i,t in enumerate(T) if not (FRONT.contains(Point(t[0],t[1])) and i%3==0)]
T[:]=[t for t in T if HALL.union(TOW).distance(Point(t[0],t[1]))>5.5]; cut('green',HALL.buffer(1)); cut('green',TOW.buffer(2.5)); L['ped']+=tol(TOW.buffer(2.5).difference(unary_union(rg('ped')+rg('carriage')+rg('service')+rg('parking')+rg('walk'))))
L['area']=[-3360,-4340,600,-980]
json.dump(L,open(W+'layout2.json','w'),ensure_ascii=False); json.dump(M,open(W+'map2.json','w'))
json.dump({k+str(i):{'cut':[[round(a,3),round(c,3)] for a,c in q.exterior.coords[:-1]],'gone':[]} for k,o in CUTS.items() for i,q in enumerate(o)}|{'station':{'cut':[[round(a,3),round(c,3)] for a,c in HALL.buffer(-1.2).exterior.coords[:-1]],'gone':[],'block':[[[round(a,2),round(c,2)] for a,c in q.exterior.coords[:-1]] for q in (HALL,TOW)]}},open(W+'fit.json','w')); json.dump([],open(W+'lots.json','w')); print('trees',len(T))
