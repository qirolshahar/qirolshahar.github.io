# where a street with both ways splits into two one-way halves, the halves meet in one point: their inner lanes would run
# through each other there. The inner lane goes, and the ends are moved apart, each to its own side.
# also: parked cars that stand in the way of a lane go (netfix.py net.json)
import json,sys,math,numpy as np
P=sys.argv[1];N=json.load(open(P));R=N['edges']
def pts(r):
    p=r['p'];return np.array(p,float).reshape(-1,2)
def hw(u):return u/(np.linalg.norm(u)+1e-9)
out={};inn={}
for i,r in enumerate(R):
    out.setdefault(r['a'],[]).append(i);inn.setdefault(r['b'],[]).append(i)
done=set();log=[]
for n in set(out)|set(inn):
    O=[i for i in out.get(n,[]) if R[i]['o']==1 and R[i]['s']==0];I=[i for i in inn.get(n,[]) if R[i]['o']==1 and R[i]['s']==0]
    for a in O:
        pa=pts(R[a]);da=hw(pa[1]-pa[0])
        for b in I:
            pb=pts(R[b]);db=hw(pb[-2]-pb[-1]);ang=math.degrees(math.acos(np.clip(da@db,-1,1)))
            # they part from each other here, the one that leaves on the right of the one that comes (seen along the leaving one: the comer is on its left)
            left=da[0]*db[1]-da[1]*db[0]          # >0: b lies to the right of a (z down)
            if ang>62 or min(R[a]['w'],R[b]['w'])<6 or np.linalg.norm(pa[0]-pb[-1])>4:continue
            log.append((n,a,b,round(ang),round(left,2),R[a]['w'],R[b]['w'],R[a]['lo'],R[b]['lo'],R[a]['n'],pa[0].tolist()))
            for i,at in((a,0),(b,-1)):
                if (i,at) in done:continue
                done.add((i,at));r=R[i];p=pts(r)
                u=hw(p[1]-p[0]) if at==0 else hw(p[-1]-p[-2])
                right=np.array([-u[1],u[0]])
                if not r.get('cut'):
                    r['cut']=1
                    if len(r['lo'])>=3:r['lo']=r['lo'][1:]
                need=max(0.,2.0-r['lo'][0])
                p2=p.copy();p2[at]=p[at]+right*need
                # hold the rest of the street where it is: a point 14 m on
                L=np.linalg.norm(p[1]-p[0]) if at==0 else np.linalg.norm(p[-1]-p[-2])
                if L>18:
                    q=p[0]+u*14 if at==0 else p[-1]-u*14
                    p2=np.insert(p2,1 if at==0 else len(p2)-1,q,0)
                r['p']=[round(float(v),2) for v in p2.ravel()]
for l in log:print(l)
# parked cars in a lane
keep=[];gone=0
for q in N['park']:
    bad=False
    for r in R:
        if r['s']:continue
        p=pts(r);a=p[:-1];d=p[1:]-a;L=(d**2).sum(1)+1e-9
        t=np.clip(((np.array(q[:2])-a)*d).sum(1)/L,0,1);c=a+d*t[:,None];v=np.array(q[:2])-c;D=np.linalg.norm(v,axis=1);k=D.argmin()
        if D[k]>14:continue
        u=hw(d[k]);lat=v[k]@np.array([-u[1],u[0]])
        # the car's own half width across the street, by how it stands
        f=np.array([math.sin(q[2]),math.cos(q[2])]);across=abs(f@np.array([-u[1],u[0]]));half=.95*math.sqrt(max(0,1-across**2))+2.25*across
        if any(abs(lat-lo)<half+1.0+.12 for lo in r['lo']):bad=True;break
    if bad:gone+=1
    else:keep.append(q)
print('parked cars',len(N['park']),'in a lane',gone)
if len(sys.argv)>2:
    N['park']=keep;json.dump(N,open(sys.argv[2],'w'),separators=(',',':'))
