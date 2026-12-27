# footpaths that would lead along the bottom of an open cut are taken out of the net (after mergew.py)
import json,math
S='/tmp/claude-0/s/512271166213/scratchpad/sam3/'; n=json.load(open(S+'gameD/bin/net.json')); P=n['paths']; bad=set()
for k,p in enumerate(P):
    q=p['p']; hit=0
    for a in range(0,len(q)-2,2):
        L=math.hypot(q[a+2]-q[a],q[a+3]-q[a+1]); m=max(1,int(L/2))
        for t in range(m+1):
            x=q[a]+(q[a+2]-q[a])*t/m; z=q[a+1]+(q[a+3]-q[a+1])*t/m
            for u in n['north']['unders']:
                c=u['p']; j=min(range(0,len(c),2),key=lambda i:(c[i]-x)**2+(c[i+1]-z)**2) if abs(c[0]-x)<700 and abs(c[1]-z)<700 else None
                if j is not None and math.hypot(c[j]-x,c[j+1]-z)<u['hw'][j//2]+.3 and u['open'][0]<u['s'][j//2]<u['open'][1] and not u['deck'][0]-2<u['s'][j//2]<u['deck'][1]+2: hit+=1
    if hit>2: bad.add(k); print('out',k,hit,q[:2])
new={}; 
for k in range(len(P)):
    if k not in bad: new[k]=len(new)
O=[]
for k,p in enumerate(P):
    if k in bad: continue
    l=p['l']; p['l']=[v for i in range(0,len(l),6) if int(l[i+1]) not in bad for v in [l[i],new[int(l[i+1])]]+l[i+2:i+6]]; O.append(p)
n['paths']=O; json.dump(n,open(S+'gameD/bin/net.json','w')); print(len(P),'->',len(O))
