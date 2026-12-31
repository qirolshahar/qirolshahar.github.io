# turnclear.py NET.JSON TURN.log : corners at which a car would touch a wall or a post (found by bumptest.gd with TURNS=1) are not taken by the traffic any more, if there is another way on
import json,sys,re
F=sys.argv[1]; n=json.load(open(F)); E=n['edges']; left=[]; done=0
T=[(int(a),int(b),m) for l in open(sys.argv[2]) for a,b,m in [re.match(r'e(\d+)>(\d+) (.*)',l).groups()]]
for a,b,m in T:
    if a>=len(E): print('not of this net',a,b); continue
    x=E[a]['nx']; o=[(x[k],x[k+1]) for k in range(0,len(x),2)]
    if b not in [q[0] for q in o]: continue
    r=[q for q in o if q[0]!=b]; ok=[q for q in r if not E[int(q[0])]['dead'] and not E[int(q[0])]['s'] and abs(q[1])<2.5]
    if ok: E[a]['nx']=[v for q in r for v in q]; done+=1
    else: left.append((a,b,m,'others',[(q[0],q[1]) for q in r],'to',E[b]['lo'],'from',E[a]['lo'],[round(v,1) for v in E[a]['p'][-2:]+E[b]['p'][:2]]))
print('corners closed to the traffic',done); [print('  left',*q) for q in left]
if not n.get('turned'):
    n['turned']=1
    for e in E:                      # the way under the Dagbit bridge: 1.5 m further from the end of its ramp; Kurchatov's end 1 m further from the wall
        p=e['p']
        if e.get('u')==1 and abs(sum(p[::2])/(len(p)/2)+710)<4 and abs(sum(p[1::2])/(len(p)/2)+3799.5)<4: e['p']=[round(v+(-.393,-1.448)[k%2],2) for k,v in enumerate(p)]; print('passage',e['p'])
        if len(p)>4 and abs(p[-2]-726.1)<.3 and abs(p[-1]-919.5)<.3 and not e['dead']: p[-2]=round(p[-2]-.42,2); p[-1]=round(p[-1]-.95,2); print('end moved',p[-4:])
json.dump(n,open(F,'w'),separators=(',',':'))
