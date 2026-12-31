# bridgeside.py NET.JSON : beside the Dagbit bridge the old streets of the map and the new ones of bridgenet.py lay on top of each other. One street each, joined at the same crossings.
# (run after bridgenet/lanefix, before laneclear; does nothing the second time)
import json,sys,numpy as np
F=sys.argv[1]; n=json.load(open(F)); E,C=n['edges'],n['cross']; X=lambda x,z:min(range(len(C)-1,-1,-1),key=lambda i:round((C[i][0]-x)**2+(C[i][1]-z)**2,1))
AB={}
for i,e in enumerate(E):
    if not e['dead']: AB.setdefault((e['a'],e['b']),i)
S0,W0=X(-640.3,-3615.7),X(-1088.8,-3696.9); SW,NW,NE=X(-723.9,-3795.7),X(-733.3,-3830.4),X(-705.1,-3838.1); OW,OE,N1=X(-732.0,-3829.6),None,X(-787.9,-4048.7)
if (S0,W0) not in AB: print('BRIDGESIDE already done'); sys.exit()
g=lambda a,b:AB[(a,b)]
OE=[E[i]['b'] for i,e in enumerate(E) if e['a']==OW and abs(C[e['b']][0]+712)<14][0]
def rm(*ids):
    for i in ids: E[i]['dead']=1; E[i]['nx']=[]
    for e in E: e['nx']=[v for k in range(0,len(e['nx']),2) if e['nx'][k] not in ids for v in e['nx'][k:k+2]]
def turns(e):
    """from its end into every street that begins there, but back"""
    i=E.index(e); p=np.array(e['p']).reshape(-1,2); d=p[-1]-p[-2]; o=[]
    for k,q in enumerate(E):
        if q['a']!=e['b'] or q['dead'] or k==e['rev']: continue
        r=np.array(q['p']).reshape(-1,2); f=r[1]-r[0]; o+=[k,round(float(np.arctan2(d[0]*f[1]-d[1]*f[0],d@f)),3)]
    e['nx']=o
out,back=g(S0,W0),g(W0,S0); p=np.array(E[out]['p']).reshape(-1,2); k=next(i for i in range(len(p)) if p[i,0]<-736 and p[i,1]<-3770); cut=float(np.hypot(*np.diff(np.r_[p[:k],[[-730.5,-3804.2]]],axis=0).T).sum())
new=np.r_[[[-730.5,-3804.2]],p[k:]]; L=float(np.hypot(*np.diff(new,axis=0).T).sum())
E[out].update(a=SW,p=[round(float(v),2) for v in new.reshape(-1)]); E[back].update(b=SW,p=[round(float(v),2) for v in new[::-1].reshape(-1)])
for e,off in((E[out],cut),(E[back],0.)): z=e['zb']; e['zb']=[v for q in range(0,len(z),2) if 1<z[q]-off<L-1 for v in(round(z[q]-off,2),z[q+1])]
rm(g(OW,OE),g(OE,OW),g(OW,N1),g(N1,OW))
for e in E:
    if e['dead']: continue
    for a,b in((OW,NW),(OE,NE)):
        for q in 'ab':
            if e[q]==a: e[q]=b
for e in E: e['nx']=[v for k in range(0,len(e['nx']),2) if E[e['nx'][k]]['a']==e['b'] for v in e['nx'][k:k+2]]
for e in E:
    if not e['dead'] and e['b'] in(SW,NW,NE): turns(e)
arms=lambda c:len({min(i,e['rev']) if e['rev']>=0 else i for i,e in enumerate(E) if not e['dead'] and c in(e['a'],e['b'])})
for c in(S0,SW,NW,NE,OW,OE,N1): C[c][3]=arms(c)
print('BRIDGESIDE',[(c,C[c][3]) for c in(S0,SW,NW,NE,OW,OE,N1)],E[back]['nx'],E[out]['p'][:4]); json.dump(n,open(F,'w'),separators=(',',':'))
