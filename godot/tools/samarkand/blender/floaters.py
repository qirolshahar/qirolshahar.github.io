# floaters.py FULL.PKL [do] : crowns of gables, signs' rails and shapes that hang in the air because their house became lower (reface.py): away with them
import sys,pickle,os,collections,numpy as np
P=sys.argv[1]; D=pickle.load(open(P,'rb')); W=np.array(D['walls'],float); top=collections.defaultdict(lambda:-1e9); low=collections.defaultdict(lambda:1e9); H={}
for t,(v,uv,f,c) in D['wall'].items():
    if t in('eave',): continue
    w=np.asarray(D['wid'][t]); q=np.asarray(v,float).reshape(-1,4,3)
    for i,h,y1,y0 in zip(w[:,0].astype(int),w[:,1].astype(int),q[:,:,1].max(1),q[:,:,1].min(1)): top[i]=max(top[i],y1); low[i]=min(low[i],y0); H[i]=h
keep=[]; off=collections.Counter(); ex=[]
for u in D['units']:
    w=int(u[8]); bad= (u[2]>top[w]+.35) if w in H else (u[0][:3]=='par' and True)
    (ex.append((u[0],round(u[1]),round(u[2],1),round(u[3]),round(top[w],1),w in H)) if bad else keep.append(u)); off[u[0]]+=bad
print(os.path.basename(P),'units',len(D['units']),'in the air',{k:v for k,v in off.items() if v},ex[:6])
B=[r for r in D.get('board',[])]; print('boards',len(B),type(D.get('board')))
if sys.argv[2:]==['do'] and ex: D['units']=keep; pickle.dump(D,open(P+'.new','wb'),4); os.replace(P+'.new',P)
