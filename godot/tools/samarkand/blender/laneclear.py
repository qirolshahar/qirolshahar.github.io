# laneclear.py NET.JSON [LANES.log] : no lane runs through a wall, a pillar, a sign or the railway's side.
# 1. a street that would cross the railway on the level ends at it (there is the bridge)  2. lanes keep clear of the walls of the underpasses and the ramp of the bridge  3. what the test found (bumptest LANES=all) is passed with room
import json,sys,re,collections,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; F=sys.argv[1]; n=json.load(open(F)); E=n['edges']; U=json.load(open(S+'out/under.json'))
pt=lambda e: np.array(e['p'],float).reshape(-1,2)
def side(a,b,p): return (b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0])
R=(np.array([-760.,-3805.5]),np.array([-670.,-3823.5])); gone=set()        # the railway's middle beside the bridge
for i,e in enumerate(E):
    if e.get('u') or e['w']>8 or e['dead']: continue
    p=pt(e); a,b=p[0],p[-1]
    if min(a[0],b[0])>-745 and max(a[0],b[0])<-685 and abs(a[1]+3815)<40 and abs(b[1]+3815)<40 and side(*R,a)*side(*R,b)<0: gone.add(i)
for i in gone: E[i]['dead']=1; E[i]['nx']=[]
for c in {E[i][q] for i in gone for q in 'ab'}: n['cross'][c][3]=len({min(i,e['rev']) if e['rev']>=0 else i for i,e in enumerate(E) if not e['dead'] and c in(e['a'],e['b'])})
for e in E: e['nx']=[v for k in range(0,len(e['nx']),2) if e['nx'][k] not in gone for v in e['nx'][k:k+2]]
print('streets that end at the railway',sorted(gone))
def fine(p,step=4.):
    o=[p[0]]
    for a,b in zip(p[:-1],p[1:]):
        k=max(1,int(np.ceil(np.hypot(*(b-a))/step)))
        for j in range(1,k+1): o.append(a+(b-a)*j/k)
    return np.array(o)
def ways(p): t=np.gradient(p,axis=0); t/=np.maximum(np.hypot(*t.T),1e-9)[:,None]; return np.c_[-t[:,1],t[:,0]]      # to the right
def shift(e,p,d):
    if abs(d).max()<.05: return False
    cum=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; s=np.zeros(len(p))
    for sg in(1,-1):
        v=np.maximum(d*sg,0); s+=sg*np.array([max(v*np.clip(1-abs(cum-c)/26.,0,1)**1.) for c in cum])
    q=p+ways(p)*s[:,None]; e['p']=[round(float(v),2) for v in q.reshape(-1)]; return True
def loc(P,ps,q):
    i=int(np.clip(np.argmin(((P-q)**2).sum(1)),1,len(P)-2)); t=P[i+1]-P[i-1]; t=t/np.hypot(*t); v=q-P[i]; return ps[i]+v@t,v@np.array([-t[1],t[0]]),i
for u in U:
    P=np.array(u['p'])[:,:2]; ps=np.array(u['s']); hw=np.array(u['hw']); lo,hi=u['open']; bb=(P.min(0)-20,P.max(0)+20); done=[]
    if u.get('up')==2 or u['name']=='siyob': continue
    for i,e in enumerate(E):
        if e['dead'] or e['s']==1: continue
        p=pt(e)
        if (p.max(0)<bb[0]).any() or (p.min(0)>bb[1]).any(): continue
        p=fine(p); r=ways(p); d=np.zeros(len(p)); L=e['lo']
        for k,q in enumerate(p):
            s,y,j=loc(P,ps,q)
            if not lo-2<s<hi+2 or abs(y)>hw[j]+9: continue
            t=P[min(j+1,len(P)-1)]-P[j-1]; al=abs(r[k]@np.array([-t[1],t[0]]))/np.hypot(*t)
            if al<.8: continue                                        # (it crosses above or below)
            ys=[loc(P,ps,q+r[k]*l)[1] for l in L]; sg=1 if r[k]@np.array([-t[1],t[0]])>0 else -1
            if abs(y)<hw[j]:
                m=hw[j]-1.75; over=max([v-m for v in ys]+[0]); under=max([-m-v for v in ys]+[0]); d[k]=sg*(under-over)
            elif u.get('up') and e.get('u')!=2:
                m=hw[j]+2.0; near=min(abs(v) for v in ys)
                if near<m: d[k]=sg*np.sign(y)*(m-near)
        q=np.array([loc(P,ps,x)[0] for x in p]); y=np.array([abs(loc(P,ps,x)[1]) for x in p])
        if not u.get('up') and not e.get('u') and not (((q>lo)&(q<u['deck'][0]-3)|(q>u['deck'][1]+3)&(q<hi))&(y<10)).any(): continue       # (on the street above)
        if shift(e,p,d): done.append((i,round(float(d[np.argmax(abs(d))]),2)))
    print(u['name'],'lanes moved off the wall',done)
if len(sys.argv)>2:
    H=collections.defaultdict(list)
    for l in open(sys.argv[2],errors='ignore'):
        m=re.search(r'> e(\d+) lane (\S+) s \S+ +\((\S+), \S+, (\S+)\) (\S+) touches \((\S+), \S+, (\S+)\)',l)
        if m and int(m[1])<len(E) and m[5][:4]!='Own_': H[int(m[1])].append([float(m[k]) for k in(2,3,4,6,7)])
    out=[]
    for i,h in H.items():
        e=E[i]; tot=0.
        for it in range(5):                                             # (until the car's side has room at every point that was touched)
            p=fine(pt(e),3.); r=ways(p); d=np.zeros(len(p))
            for tx,tz in {(q[3],q[4]) for q in h}:
                for l in e['lo']:
                    Q=p+r*l; k=int(np.argmin(((Q-[tx,tz])**2).sum(1))); y=float(np.dot([tx,tz]-Q[k],r[k]))
                    if abs(y)<1.35 and np.hypot(*(np.array([tx,tz])-Q[k]))<2.5:
                        v=-((-1. if np.hypot(tx-669.5,tz-1094)<4 else 1.) if abs(y)<.25 else np.sign(y))*(1.5-abs(y)) if abs(tot)<=.1 else np.sign(tot)*(1.5+np.sign(tot)*y)
                        if abs(v)>abs(d[k]): d[k]=v
            if abs(tot)>.1: d=np.clip(d,-max(0,1.45-abs(tot)),max(0,1.45-abs(tot)))
            if not shift(e,p,d): break
            tot+=float(d[np.argmax(abs(d))])
        out.append((i,round(tot,2)))
    print('passed with room',out)
json.dump(n,open(F,'w'),separators=(',',':'))
