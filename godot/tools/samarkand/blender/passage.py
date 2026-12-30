# passage.py NET.json FULL.pkl@z0,z1 ... : yard ways the map leads right through a house (its gateway is not modelled): nobody is sent that way ("wall": 1)
import sys,json,pickle,numpy as np,shapely
from shapely.geometry import LineString
from shapely.strtree import STRtree
N=json.load(open(sys.argv[1])); E=N['edges']; L=np.array([LineString(np.array(e['p']).reshape(-1,2)) for e in E],object); T=STRtree(L); hit=set()
for a in sys.argv[2:]:
    p,z=a.split('@'); z0,z1=map(float,z.split(',')); D=pickle.load(open(p,'rb')); W=np.asarray(D['walls'],float); low=W[:,5]-W[:,4]>1.2; low[D.get('nosolid',np.zeros(0,int)).astype(int)]=False
    for n,q in D['wid'].items():
        if n=='gable' and len(q): own=q[:,0]; m=np.zeros(len(W),bool); m[own]=True; oth=np.concatenate([x[:,0] for k,x in D['wid'].items() if k!='gable' and len(x)]); m[oth[oth>=0]]=False; low&=~m
    G=json.load(open(p.replace('full.pkl','layout2.json')))['land']; H=np.array(G['h']); mx,mz=(W[:,0]+W[:,2])/2,(W[:,1]+W[:,3])/2; gy=H[np.clip(((mz-G['z0'])/G['step']).round().astype(int),0,H.shape[0]-1),np.clip(((mx-G['x0'])/G['step']).round().astype(int),0,H.shape[1]-1)]; low&=W[:,4]<gy+2.2      # (a roof over the way is no wall)
    W=W[low&(W[:,1]>=z0)&(W[:,1]<z1)]; i,j=T.query(shapely.linestrings(W[:,:4].reshape(-1,2,2)),predicate='intersects'); hit|=set(j.tolist())
for i,e in enumerate(E): e.pop('wall',None)
n=0
for i in hit:
    if not E[i].get('u') : E[i]['wall']=1; n+=1
json.dump(N,open(sys.argv[1],'w')); print('ways through houses',n,'of them streets',[(i,E[i]['n'],E[i]['p'][:2]) for i in hit if E[i]['k']>=1 and not E[i].get('u')])
