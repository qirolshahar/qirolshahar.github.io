# mergew.py CITYGAME NORTHGAME OUT PLAN : the station road joins the town: trees, lamps, street furniture, and one net of streets
# (the town's own edges keep their numbers; Boʻstonsaroy street runs over the border z -980 in both, there the two are tied together)
import sys,json,shutil,numpy as np
from shapely.geometry import LineString,Point
from shapely.ops import substring
from shapely.strtree import STRtree
A,B,O,PLAN=sys.argv[1:5]; R=lambda p,w:np.fromfile(p,'<f4').reshape(-1,w); Z=-980.0
ta,tb=R(A+'/bin/trees.bin',13),R(B+'/bin/trees.bin',13); T=np.concatenate([ta[ta[:,3]>=Z],tb[tb[:,3]<Z]]); T.astype('<f4').tofile(O+'/bin/trees.bin'); la,lb=R(A+'/bin/lamps.bin',4),R(B+'/bin/lamps.bin',4); l=np.concatenate([la,lb]); l.tofile(O+'/bin/lamps.bin'); print('trees',len(ta),len(tb),'lamps',len(la),len(lb)); shutil.copy(A+'/bin/floor.json',O+'/bin/floor.json')
ja,jb=[json.load(open(p+'/bin/props.json')) for p in(A,B)]; ba,bb=[open(p+'/bin/props.bin','rb').read() for p in(A,B)]; out=bytearray(); J={}
def put(q): o=len(out); out.extend(q); out.extend(b'\0'*(-len(out)%4)); return [o,len(q)]
for j,b in((ja,ba),(jb,bb)):
    for k,q in j.items():
        if k[0]=='_' or k in J: continue
        J[k]={n:(put(b[u[0]:u[0]+u[1]]) if isinstance(u,list) and len(u)==2 and n in('p','n','uv','col','i') else u) for n,u in q.items()}
G=lambda b,r,w:np.frombuffer(b[r[0]:r[0]+r[1]],'<f4').reshape(-1,w); PL={}
for n in dict.fromkeys([*ja['_place'],*jb['_place']]):
    q=np.concatenate([G(b,j['_place'][n]['d'],5) for j,b in((ja,ba),(jb,bb)) if n in j['_place']])
    if len(q): PL[n]=dict(n=len(q),d=put(q.astype('<f4').tobytes()))
J['_place']=PL
for n,w in(('_wires',6),('_jets',3)): q=np.concatenate([G(ba,ja[n],w),G(bb,jb[n],w)]) if n in jb else G(ba,ja[n],w); J[n]=put(q.astype('<f4').tobytes())
open(O+'/bin/props.bin','wb').write(out); json.dump(J,open(O+'/bin/props.json','w')); print('things',sum(q['n'] for q in ja['_place'].values()),'->',sum(q['n'] for q in PL.values()))
# ---- the net
N,C=[json.load(open(p+'/bin/net.json')) for p in(A,B)]; ne,nc,nz,np_=len(N['edges']),len(N['cross']),len(N['zebras']),len(N['paths'])
for e in N['edges']: e['u']=0
for e in C['edges']:
    e['a']+=nc; e['b']+=nc; e['nx']=[v+ne if i%2==0 else v for i,v in enumerate(e['nx'])]; e['zb']=[v if i%2==0 else v+nz for i,v in enumerate(e['zb'])]; e['rev']=e['rev']+ne if e['rev']>=0 else -1
for z in C['zebras']:
    if z[4]>=0: z[4]+=nc
    z[6]+=nc
for p in C['paths']: p['l']=[v+np_ if i%6==1 else v+nz if i%6==4 and v>=0 else v for i,v in enumerate(p['l'])]
for s in C['sig']:
    if s[0]>=0: s[0]+=nc
E=N['edges']+C['edges']; pts=lambda e:np.array(e['p'],float).reshape(-1,2); flat=lambda l:[round(float(v),2) for q in l.coords for v in q]
over=lambda e:(pts(e)[:,1].min()<Z-40) and (pts(e)[:,1].max()>Z+20)
ties=0; gone=set()
for i,e in enumerate(E[:ne]):
    if not over(e) or not e['n'].startswith("Bo'stonsaroy"): continue
    l=LineString(pts(e)); north=pts(e)[-1][1]<pts(e)[0][1]
    for k in range(ne,len(E)):
        f=E[k]
        if k in gone or f['n']!=e['n'] or not over(f) or (pts(f)[-1][1]<pts(f)[0][1])!=north: continue
        q=pts(f); m=LineString(q)
        if m.distance(l.interpolate(.5,True))>2: continue
        gone.add(k); ties+=1; zz=[(f['zb'][j],f['zb'][j+1]) for j in range(0,len(f['zb']),2)]
        if north:      # the town's piece runs on to where the northern piece ends
            z0=l.project(Point(q[-1])); l2=substring(l,0,z0); e['p']=flat(l2); d=l2.length-m.length; e['zb']=[v for t in sorted([(e['zb'][j],e['zb'][j+1]) for j in range(0,len(e['zb']),2) if e['zb'][j]<l.project(Point(0,0)) or True and l.interpolate(e['zb'][j]).y>Z]+[(round(a+d,1),b) for a,b in zz if m.interpolate(a).y<Z]) for v in t]; e['nx']=f['nx']; e['b']=f['b']; e['ph']=f['ph']; e['out']=0; e['dead']=0
        else:
            z0=l.project(Point(q[0])); l2=substring(l,z0,l.length); e['zb']=[v for t in sorted([(round(e['zb'][j]-z0,1),e['zb'][j+1]) for j in range(0,len(e['zb']),2) if l.interpolate(e['zb'][j]).y>Z]+[(a,b) for a,b in zz if m.interpolate(a).y<Z]) for v in t]; e['p']=flat(l2); e['a']=f['a']; e['out']=0
            for g in E: g['nx']=[(i if (j%2==0 and v==k) else v) for j,v in enumerate(g['nx'])]
        print('tied',i,k,'north' if north else 'south',[round(v) for v in e['p'][:2]+e['p'][-2:]],'lanes',e['lo'],f['lo'])
# Kurchatov street: its crossing just past the border stands in both nets; the town's own short pieces stay and lead on into the north's
at=lambda e,k:np.array(pts(e)[k]); K0=np.array([-1139.2,-1004.2]); near=lambda p,d=16:np.hypot(*(np.array(p)-K0))<d
tin=[i for i in range(ne) if near(at(E[i],-1))]; tout=[i for i in range(ne) if near(at(E[i],0))]
fin=[k for k in range(ne,len(E)) if near(at(E[k],-1))]; fout=[k for k in range(ne,len(E)) if near(at(E[k],0))]
twin={}                                                                  # north's piece -> the town's piece that is the same street
for F,T,k0 in((fin,tin,-1),(fout,tout,0)):
    for k in F:
        l=LineString(pts(E[k]))
        for i in T:
            m=LineString(pts(E[i])).interpolate(.5,True)
            if l.distance(m)<4: twin[k]=i
if twin:
    node=next(E[k]['b'] for k in fin if k not in twin)
    for k in fin:                                                        # who arrives goes on as the north's plan says, on the town's pieces where they are the same
        i=twin.get(k,k); E[i]['nx']=[(twin.get(v,v) if j%2==0 else v) for j,v in enumerate(E[k]['nx'])]; E[i]['b']=node; E[i]['out']=0
    for k in fout: E[twin.get(k,k)]['a']=node
    gone|=set(twin); ties+=len(twin); print('Kurchatov street: the same',twin,'arriving',[(twin.get(k,k),E[twin.get(k,k)]['nx']) for k in fin])
# Daxbet street and the lanes beside it: a junction of both nets lies right on the border. South of it the town's pieces stay, north of it the strip's
NODE={}
for r,off in((range(ne),0),(range(ne,len(E)),1)):
    for i in r:
        for k,c in((0,E[i]['a']),(-1,E[i]['b'])):
            q=at(E[i],k)
            if q[0]>300 and abs(q[1]-Z)<9 and i not in gone: NODE.setdefault((off,c),[]).append(q)
NODE={k:np.mean(v,0) for k,v in NODE.items()}; same={}
for (o,c),q in NODE.items():
    if o==1:
        m=min(((np.hypot(*(q-w)),d) for (u,d),w in NODE.items() if u==0),default=(99,0))
        if m[0]<7: same[c]=m[1]
def way_out(i,c):      # which way a piece leaves its junction, and whether it leaves it at all
    P_=pts(E[i]); away=E[i]['a']==c; l=LineString(P_ if away else P_[::-1]); v=np.array(l.interpolate(min(20,l.length)).coords[0])-np.array(l.coords[0]); return away,v/max(np.hypot(*v),1e-6)
tw2={}; mid=lambda i:LineString(pts(E[i])).interpolate(min(14,LineString(pts(E[i])).length/2) if at(E[i],0)[0]>300 and abs(at(E[i],0)[1]-Z)<9 else max(LineString(pts(E[i])).length-14,LineString(pts(E[i])).length/2)).y
for cb,ca in same.items():
    I_=[i for i in range(ne) if ca in(E[i]['a'],E[i]['b'])]; K_=[k for k in range(ne,len(E)) if cb in(E[k]['a'],E[k]['b'])]
    C_=sorted([(-(way_out(i,ca)[1]@way_out(k,cb)[1]),i,k) for i in I_ for k in K_ if way_out(i,ca)[0]==way_out(k,cb)[0]]); us=set()
    for v,i,k in C_:
        if -v>.80 and i not in us and k not in us and i not in tw2 and k not in tw2: us|={i,k}; g,w=(k,i) if mid(i)>=Z else (i,k); tw2[g]=w
    for i in I_:      # what of the town's leads north over the border and has no match goes too
        if mid(i)<Z-1 and i not in tw2: tw2[i]=None
    for k in K_:
        if mid(k)>Z+1 and k not in tw2: tw2[k]=None
for i,e in enumerate(E):
    for c in('a','b'):
        if i>=ne and e[c] in same: e[c]=same[e[c]]
for i,e in enumerate(E):
    if i in tw2: continue
    q=e['nx']; w=[]
    for j in range(0,len(q),2):
        v=tw2.get(q[j],q[j])
        if v is not None: w+=[v,q[j+1]]
    if len(w)!=len(q) or w!=list(q): e['nx']=w; e['out']=0 if w else e['out']
for i in range(len(E)):
    if i not in tw2 and i not in gone and E[i]['b'] in same.values() and not E[i]['nx']: E[i]['nx']=[v for t in [(k,0.0) for k in range(len(E)) if k not in tw2 and k not in gone and E[k]['a']==E[i]['b'] and k!=E[i]['rev']] for v in t]; E[i]['out']=E[i]['dead']=0
gone|=set(tw2); print('Daxbet junction',{c:NODE[(1,c)].round().tolist() for c in same},'taken over',tw2)
print('  goes on',[(i,E[i]['n'],E[i]['nx']) for i in range(len(E)) if i not in gone and E[i]['b'] in same.values()][:9])
for k in gone: f=E[k]; f.update(nx=[],dead=1,out=0,zb=[],s=1,rev=-1)
# what became alive again: a street of the north that led only over the border
ch=True
P=N['paths']+C['paths']; PG=STRtree([LineString(np.array(p['p']).reshape(-1,2)) for p in P]); j_=0
for i in range(np_,len(P)):
    l=PG.geometries[i]
    for a,t in((Point(l.coords[0]),0.0),(Point(l.coords[-1]),round(l.length,2))):
        if a.y<Z-12: continue
        best=sorted((PG.geometries[int(k)].distance(a),int(k)) for k in PG.query(a.buffer(14),predicate='intersects') if k<np_)
        if best and best[0][0]<14: d,k=best[0]; u=round(PG.geometries[k].project(a),2); P[i]['l']+=[t,k,u,0,-1,0]; P[k]['l']+=[u,i,t,0,-1,0]; j_+=1
for p in P: q=[p['l'][j:j+6] for j in range(0,len(p['l']),6)]; p['l']=[v for t in sorted(q) for v in t]
N['edges']=E; N['paths']=P; N['cross']+=C['cross']; N['zebras']+=C['zebras']; N['sig']+=C['sig']; N['park']+=C['park']; N['stops']+=C['stops']; N['names']+=[n for n in C['names'] if n[1]<Z]
K=np.fromfile(B+'/bin/net.bin',np.uint8); ln=C['land']; a=C['area']; w,h=int(a[2]-a[0]),int(a[3]-a[1]); m=ln['nx']*ln['nz']*4; KD=K[m:m+w*h].reshape(h,w).copy(); UP=K[m+w*h:].reshape(h,w)
from PIL import Image,ImageDraw
im=Image.new('L',(w,h),0); AJ=json.load(open(PLAN+'/area.json')); AR=AJ['area']; HO=AJ.get('holes',[]); dr_=ImageDraw.Draw(im); [dr_.polygon([(x-a[0]-.5,z-a[1]-.5) for x,z in r],fill=1-min(i,1)) for i,r in enumerate([AR]+HO)]; KD[np.asarray(im)==0]=255; U=json.load(open(PLAN+'/under.json'))
from shapely.geometry import Polygon
for f in json.load(open(PLAN+'/fit.json')).items():
    if f[0]=='station': continue
    q=Image.new('L',(w,h),0); ImageDraw.Draw(q).polygon([(x-a[0]-.5,z-a[1]-.5) for x,z in f[1]['cut']],fill=1); KD[np.asarray(q)>0]=1
N['north']=dict(x0=ln['x0'],z0=ln['z0'],step=ln['step'],nx=ln['nx'],nz=ln['nz'],kx=a[0],kz=a[1],w=w,d=h,ring=[v for q in AR for v in q],pockets=[[v for q in r for v in q] for r in HO],unders=[dict(s=u['s'],p=[v for q in u['p'] for v in q],y=u['y'],hw=u['hw'],deck=u['deck'],open=u['open'],up=2 if u.get('canal') else int(u.get('up',False))) for u in U])
json.dump(N,open(O+'/bin/net.json','w'),separators=(',',':')); open(O+'/bin/net.bin','wb').write(open(A+'/bin/net.bin','rb').read()+K[:m].tobytes()+KD.tobytes()+UP.tobytes()); print('ties',ties,'pavements joined',j_,'edges',len(E),'crossings',len(N['cross']))
