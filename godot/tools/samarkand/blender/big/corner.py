# corner.py LOG… : the ways of the turning cars that met something solid (bumptest TURNS) -> lanes.pkl (for raise.py open), corners.pkl (for life.py, adds up)
import json,pickle,re,sys,math,os,numpy as np,shapely; from shapely.geometry import LineString
S='/tmp/claude-0/s/512271166213/scratchpad/'; E=json.load(open(S+'sam4/gameD/bin/net.json'))['edges']+json.load(open(S+'outer/m/net.json'))['edges']; out=[]
for f in sys.argv[1:]:
    for r in open(f,errors='ignore'):
        m=re.search(r'BUMPTEST\s+e(\d+)>(\d+) lanes (\S+) .*angle (-?[\d.]+)',r)
        if not m: continue
        a,b=E[int(m[1])],E[int(m[2])]; ang=float(m[4]); A,B=(np.array(x['p'],float).reshape(-1,2) for x in(a,b))
        for k in m[3].split(','):
            la,lb=a['lo'][int(k[0])],b['lo'][int(k[1])]; off=lambda q,o:LineString(q) if abs(o)<.05 else LineString(q).offset_curve(o)
            p,q=off(A,la),off(B,lb); room=float(np.hypot(*(A[-1]-B[0]))); c=min(max(6.5*math.tan(min(abs(ang),2.2)/2)-room/2,0),9); c=max(c,7-room/2); s0=max(p.length-c,.5); s1=min(c,q.length*.45)
            P0,P2=(np.array(x.interpolate(s).coords[0]) for x,s in((p,s0),(q,s1))); d=lambda x,s:(lambda u,v:(v-u)/max(np.hypot(*(v-u)),1e-6))(np.array(x.interpolate(max(s-.5,0)).coords[0]),np.array(x.interpolate(min(s+.5,x.length)).coords[0])); w0,w2=d(p,s0),d(q,s1)
            far=float(np.hypot(*(P2-P0))); g=min(abs(ang),2.4); k_=min(max(math.tan(g/4)*4/3/max(2*math.sin(g/2),.01),.33),.62)*far; t=np.linspace(0,1,15)[:,None]; C=(1-t)**3*P0+3*(1-t)**2*t*(P0+w0*k_)+3*(1-t)*t*t*(P2-w2*k_)+t**3*P2
            pre=[np.array(p.interpolate(max(s0-5,0)).coords[0])]; post=[np.array(q.interpolate(min(s1+5,q.length)).coords[0])]; out.append(LineString(np.concatenate([pre,C,post])).buffer(1.3,cap_style=2))
pickle.dump(out,open(S+'big/lanes.pkl','wb')); old=pickle.load(open(S+'big/corners.pkl','rb')) if os.path.exists(S+'big/corners.pkl') else []; pickle.dump(old+out,open(S+'big/corners.pkl','wb')); print('ways',len(out),'all',len(old)+len(out))
