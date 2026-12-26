# calm.py NET.json "x,z" ... : the narrow side street that joins a wide crossroads with lights at a place is left to those who live there:
# no car of the town's traffic drives in or out of it (the player may), so that the lights serve four streams and not five
import json,math,sys
F=sys.argv[1]; d=json.load(open(F)); E=d['edges']
for a in sys.argv[2:]:
    x,z=[float(v) for v in a.split(',')]; k=[i for i,e in enumerate(E) if e['w']<7 and any(math.hypot(q[0]-x,q[1]-z)<4 for q in(e['p'][:2],e['p'][-2:]))]
    for i in k: E[i]['s']=1; E[i]['ph']=-1
    n=0
    for i,e in enumerate(E):
        if i in k: continue
        q=e['nx']; w=[v for j in range(0,len(q),2) if q[j] not in k for v in q[j:j+2]]; n+=len(w)!=len(q); e['nx']=w
    print('left to its people',k,[E[i]['n'] for i in k],'no longer turned into from',n)
json.dump(d,open(F,'w'))
