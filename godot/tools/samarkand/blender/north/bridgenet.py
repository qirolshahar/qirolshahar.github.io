# bridgenet.py GAME/bin/net.json : the raised bridge has no junction with the streets on the ground beside it (run after splice/mergew, before lanefix)
# The old line of the street in the open map ran through the bridge's foot: the little street from the east was tied to the ramp. It belongs to the lane beside it.
import sys,json,math
f=sys.argv[1]; n=json.load(open(f)); E=n['edges']; pts=lambda e:[(e['p'][k],e['p'][k+1]) for k in range(0,len(e['p']),2)]; near=lambda p,q,r=3.:math.dist(p,q)<r
def find(a,b,nm=None): 
    c=[i for i,e in enumerate(E) if near(pts(e)[0],a) and near(pts(e)[-1],b) and (nm is None or e['n'].startswith(nm))]; return c[0] if c else -1
old=[find((-712.8,-3835.1),(-740.2,-3932.3)),find((-743.0,-3943.0),(-768.9,-4045.4))]; lane=find((-706.6,-3843.4),(-758.3,-4008.0)); side=find((-99.6,-3900.8),(-736.2,-3938.4))
up=[find((-704.1,-3778.5),(-746.4,-3931.5),'Motrid'),find((-749.4,-3942.0),(-769.2,-4011.8),'Motrid')]
if min(old+up+[lane,side])<0: print('nothing to do',old,up,lane,side); sys.exit()
rev=lambda i:E[i]['rev']; c0=E[up[0]]['b']; X=(-733.35,-3939.2); node=len(n['cross']); n['cross'].append([X[0],X[1],0,3,1]); n['cross'][c0][3]=2
gone={old[0],rev(old[0]),old[1],rev(old[1])}
for e in E: q=e['nx']; e['nx']=[v for k in range(0,len(q),2) if q[k] not in gone for v in q[k:k+2]]
# the bridge goes on by itself
E[up[0]]['nx']=[up[1],0.0]; E[rev(up[1])]['nx']=[rev(up[0]),0.0]; E[up[0]]['ph']=E[rev(up[1])]['ph']=-1
# the lane in two at the little street
P=pts(E[lane]); a=P[:2]; b=P[3:]; d=(P[3][0]-P[1][0],P[3][1]-P[1][1]); L=math.hypot(*d); d=(d[0]/L,d[1]/L); q0=(X[0]-d[0]*5.5,X[1]-d[1]*5.5); q1=(X[0]+d[0]*5.5,X[1]+d[1]*5.5)
flat=lambda p:[round(v,2) for q in p for v in q]; l2=rev(lane); h1,h2=old[0],rev(old[0]); s1,s2=old[1],rev(old[1]); A,B=E[lane]['a'],E[lane]['b']; on=E[lane]['nx']; bk=E[l2]['nx']
def put(i,p,a,b,r,like,nx,ph): E[i]={**like,'p':flat(p),'a':a,'b':b,'rev':r,'nx':nx,'ph':ph,'zb':[]}
like=dict(E[lane]); 
def head(p,end): q=p[-2:] if end else p[:2]; return math.atan2(q[1][1]-q[0][1],q[1][0]-q[0][0])
turn=lambda p,q:round(math.atan2(math.sin(head(q,0)-head(p,1)),math.cos(head(q,0)-head(p,1))),3)
S=pts(E[side]); cut=S[:-2]; last=S[-2]; m=(last[0]*.5+S[-1][0]*.5,last[1]*.5+S[-1][1]*.5); e0=(X[0]+5.4,X[1]+.9); sl=dict(E[side]); s_in=S[:-1]+[m,e0]
p1=a+[q0]; p2=[q1]+b; sb=rev(side)
E[side]['p']=flat(s_in); E[side]['b']=node; E[sb]['p']=flat(s_in[::-1]); E[sb]['a']=node
put(lane,p1,A,node,h2,like,[h1,turn(p1,p2),sb,turn(p1,s_in[::-1])],-1); put(h1,p2,node,B,l2,like,on,like['ph'])
put(l2,p2[::-1],B,node,h1,like,[h2,turn(p2[::-1],p1[::-1]),sb,turn(p2[::-1],s_in[::-1])],-1); put(h2,p1[::-1],node,A,lane,like,bk,E[l2]['ph'])
E[side]['nx']=[h1,turn(s_in,p2),h2,turn(s_in,p1[::-1])]; E[side]['ph']=-2
# whoever turned into the lane from its far end still finds it
for i,e in enumerate(E):
    if i in (lane,l2,h1,h2,side,sb): continue
    e['nx']=[l2 if v==l2 else v for v in e['nx']]
# the two numbers left over: a stub nobody drives, told apart by being dead
for i,r in((s1,s2),(s2,s1)): E[i]['dead']=1; E[i]['nx']=[]; E[i]['p']=flat([m,e0] if i==s1 else [e0,m]); E[i]['a']=E[i]['b']=node; E[i]['rev']=r
json.dump(n,open(f,'w')); print('BRIDGE NET lane',lane,l2,h1,h2,'side',side,sb,'at',node,'turns',E[side]['nx'],E[lane]['nx'])
