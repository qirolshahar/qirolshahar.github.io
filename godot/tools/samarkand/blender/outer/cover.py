# what of the town's ground has to stay (cut/keep.pkl, for edgecut.py): the town itself and where the outer land does not reach
import numpy as np,glob,shapely,pickle
S='/tmp/claude-0/s/512271166213/scratchpad/outer/'; ps=[]
for f in glob.glob(S+'m/ground_*.v'):
    v=np.fromfile(f,'f4').reshape(-1,3); i=np.fromfile(f[:-1]+'i','i4').reshape(-1,3); a,b=map(int,f.split('/')[-1][7:-2].split('_')); t=v[i]; n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); n=abs(n[:,1])/np.maximum(np.linalg.norm(n,axis=1),1e-9); 
    if len(ps)==0: print(f.split('/')[-1],v.min(0),v.max(0),len(i))
    p=shapely.polygons(t[n>.5][:,:,[0,2]]); p=p[shapely.area(p)>1e-4]; ps.append((a,b,shapely.union_all(shapely.set_precision(p,.01))))
pickle.dump(ps,open('/tmp/claude-0/s/512271166213/scratchpad/cut/cover.pkl','wb')); print(len(ps),[ (a,b,[round(x) for x in g.bounds]) for a,b,g in ps[:3]])
from shapely.affinity import translate
from shapely.affinity import translate
S='/tmp/claude-0/s/512271166213/scratchpad/'; D=pickle.load(open(S+'outer/plan.pkl','rb')); C=D['CITY']
ok=None
for o in(0,200):
    U=shapely.union_all([translate(g,a*400+o,b*400+o) for a,b,g in ps]); print(o,'area',round(U.area),'over the town deeper than 3 m',round(U.intersection(C.buffer(-3)).area),'town edge strip covered',round(U.intersection(C.buffer(6).difference(C)).area/C.buffer(6).difference(C).area,3))
    if ok is None or U.intersection(C.buffer(-3)).area<ok[0]: ok=(U.intersection(C.buffer(-3)).area,U)
U=ok[1].buffer(.05).buffer(-.05); K=C.buffer(.25,join_style='mitre'); R=C.buffer(30).difference(K).difference(U); R=R.buffer(-.3).buffer(.3); print('bare land within 30 m of the edge',round(R.area),[(round(g.centroid.x),round(g.centroid.y),round(g.area)) for g in sorted(getattr(R,'geoms',[R]),key=lambda g:-g.area)[:14]])
pickle.dump(shapely.union_all([K,C.buffer(40).difference(U.buffer(-.25))]),open(S+'cut/keep.pkl','wb'))
