# bump.py GAME : where the unseen floor under the monuments would stand above the ground one sees
import json,sys,numpy as np
from scipy import ndimage as nd
B=sys.argv[1]+'/bin/';d=json.load(open(B+'scan.json'));f=np.fromfile(B+'scan.bin',np.uint8)
g=lambda p,k,t,w:np.frombuffer(f[p[k][0]:p[k][0]+p[k][1]].tobytes(),t).reshape(-1,w)
T=np.concatenate([(g(p,'p','<f4',3)+np.array(p['o'],np.float32))[g(p,'i','<i4',3)] for p in d['parts']])
cc=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]);ln=np.linalg.norm(cc,axis=1);up=np.abs(cc[:,1])>.7*ln
for q in json.load(open(B+'floor.json')):
    W,D=q['w'],q['d'];H=np.array(q['h'],np.float32).reshape(D,W);c=T.mean(1);m=up&(c[:,0]>q['x0'])&(c[:,0]<q['x0']+W)&(c[:,2]>q['z0'])&(c[:,2]<q['z0']+D);t=T[m];ar=ln[m]/2
    n=np.maximum(3,np.ceil(ar*8)).astype(int);i=np.repeat(np.arange(len(t)),n);r=np.random.default_rng(1).random((len(i),2));o=r.sum(1)>1;r[o]=1-r[o]
    P=t[i,0]+(t[i,1]-t[i,0])*r[:,:1]+(t[i,2]-t[i,0])*r[:,1:]
    h=nd.map_coordinates(np.where(H>-900,H,-99),[P[:,2]-q['z0']-.5,P[:,0]-q['x0']-.5],order=1,mode='nearest')-.22;dy=h-P[:,1]
    # the top surface seen from above only
    cell=((P[:,2]-q['z0'])*2).astype(int)*W*2+((P[:,0]-q['x0'])*2).astype(int);top=np.full(W*D*4+9,-1e9);np.maximum.at(top,cell,P[:,1]);seen=P[:,1]>top[cell]-.15
    b=seen&(dy>.08)&(dy<4);cells=np.unique(cell[b])
    print(q['name'],'cells .5 m seen',len(np.unique(cell[seen])),'with a hidden bump',len(cells),'worst',dy[b].max() if b.any() else 0)
    if b.any():
        k=np.zeros((D*2,W*2),bool);k.ravel()[cells]=True;lab,z=nd.label(nd.binary_closing(k,iterations=2)|k);sz=np.bincount(lab.ravel());
        for j in np.argsort(-sz[1:])[:6]+1:
            y,x=np.nonzero(lab==j);print('   ',sz[j]/4,'m2 at',round(q['x0']+x.mean()/2,1),round(q['z0']+y.mean()/2,1))
