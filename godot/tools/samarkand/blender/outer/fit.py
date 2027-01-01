# fit.py plan0.pkl plan.pkl [dry] : the houses of the rest of the city leave room for those of the sheets beside them, and for every lane
import sys,json,pickle,collections,numpy as np,shapely; from shapely.geometry import Polygon,LineString,box; from shapely import STRtree
S='/tmp/claude-0/s/512271166213/scratchpad/'; D=pickle.load(open(sys.argv[1],'rb')); P=lambda p:Polygon(p[0],p[1:]).buffer(0); B=[]
print({k:(type(v).__name__,len(v) if hasattr(v,'__len__') else '') for k,v in D.items()}); print('a house',{k:(v if k!='g' else '..') for k,v in D['H'][5].items()})
for w,i in(('sam','in_town'),('sam2','in_south'),('sam4','in_strip')):
    L=json.load(open(S+w+'/out/layout2.json')); B+=[P(b['p']) for b in L['buildings']]+[P(b['p']) for b in json.load(open(S+'sam4/inf/'+i+'.json'))]
T=STRtree(B); LN=[]
for e in json.load(open(S+'outer/m/net.json'))['edges']:
    if e.get('dead'): continue
    p=np.array(e['p'],float).reshape(-1,2); l=LineString(p)
    for o in e.get('lo',[0.]): LN.append((l if abs(o)<.05 else l.offset_curve(-o)).buffer(1.3,cap_style=3))
LN=[l for l in LN if not l.is_empty]; TL=STRtree(LN); n=collections.Counter(); out=[]; drop=[]
for h in D['H']:
    g=h['g']; a0=g.area; k=[B[i] for i in T.query(g,'intersects') if B[i].intersection(g).area>.4]; c=[LN[i] for i in TL.query(g,'intersects') if LN[i].intersection(g).area>.05]
    if not k and not c: out.append(h); continue
    q=g
    for b in k: q=q.difference(b.buffer(.15,join_style=2))
    if c: n['in a lane']+=1; q=q.difference(shapely.union_all(c))
    if k: n['in a house of a sheet']+=1
    q=q.buffer(-1.1,join_style=2).buffer(1.1,join_style=2,mitre_limit=1.6).intersection(q); q=max(getattr(q,'geoms',[q]),key=lambda p:p.area) if not q.is_empty else None
    if q is None or q.geom_type!='Polygon' or q.area<26 or q.area<.35*a0: n['gone']+=1; drop.append(g); continue
    q=q.simplify(.25); n['cut']+=1; h=dict(h); h['g']=q; out.append(h)
print(len(D['H']),'->',len(out),dict(n)); D['H']=out
if 'dry' not in sys.argv: pickle.dump(D,open(sys.argv[2],'wb'))
