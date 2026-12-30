# what bend.gd is given: the edge of the strip as one ring (the pockets hang on it by slits a hair wide), and where the streets leave the town
import json,math
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; n=json.load(open(S+'gameD/bin/net.json'))['north']; two=lambda q:[(q[i],q[i+1]) for i in range(0,len(q),2)]
ar=lambda r:sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(r,r[1:]+r[:1]))/2
R=two(n['ring']); R=R if ar(R)>0 else R[::-1]
def seg(p,a,b): dx,dz=b[0]-a[0],b[1]-a[1]; t=max(0,min(1,((p[0]-a[0])*dx+(p[1]-a[1])*dz)/max(dx*dx+dz*dz,1e-9))); q=(a[0]+dx*t,a[1]+dz*t); return math.dist(p,q),q
P=[two(p) for p in n.get('pockets',[])]
while P:      # the nearest pocket first
    b=min((seg(p,R[i],R[(i+1)%len(R)])+(k,j,i) for k,h in enumerate(P) for j,p in enumerate(h) for i in range(len(R))),key=lambda q:q[0]); d,q,k,j,i=b; h=P.pop(k); h=h if ar(h)<0 else h[::-1]; j=min(range(len(h)),key=lambda t:math.dist(h[t],q)); p=h[j]
    u=((R[(i+1)%len(R)][0]-R[i][0]),(R[(i+1)%len(R)][1]-R[i][1])); l=math.hypot(*u) or 1; e=(u[0]/l*.004,u[1]/l*.004); h=h[j:]+h[:j]
    R[i+1:i+1]=[(q[0]-e[0],q[1]-e[1]),(p[0]-e[0],p[1]-e[1])]+h[1:]+[(p[0]+e[0],p[1]+e[1]),(q[0]+e[0],q[1]+e[1])]; print('pocket joined',round(d,1),'m')
rd=lambda f:json.load(open(S+'mt/'+f)); out=dict(ring=[round(v,4) for p in R for v in p],bend=rd('bend.json'),north=rd('north.json'),towns=[[-312,-62],[-1200,-1049]]); json.dump(out,open(S+'mt/bendin.json','w'))
import shapely; g=shapely.Polygon(R); print('ring',len(R),'valid',g.is_valid,shapely.make_valid(g).area if not g.is_valid else g.area,'should be',shapely.Polygon(two(n['ring']),[two(p) for p in n.get('pockets',[])]).area)
