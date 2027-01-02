import json,math,numpy as np,pickle,collections
import os; S=os.environ['WORK']+'/'
walls,geo,seg,tris,own=pickle.load(open(S+'geo.pkl','rb')); bad,B=pickle.load(open(S+'badrows.pkl','rb')); kind=pickle.load(open(S+'kind.pkl','rb'))
G=[]
for d,i,k,ox,oy,oz,n in json.load(open(S+'sol/idx.json')):
    if k=='ground': G.append(np.fromfile(f'{S}sol/{d}_{i}.bin',np.float32).reshape(-1,3,3)+np.array([ox,oy,oz],np.float32))
G=np.concatenate(G); lo=G.min(1); hi=G.max(1); print('ground',len(G))
cell=collections.defaultdict(list)
for t in range(len(G)):
    for a in range(int(lo[t,0]//20),int(hi[t,0]//20)+1):
        for b in range(int(lo[t,2]//20),int(hi[t,2]//20)+1): cell[a,b].append(t)
def ground(x,z):
    q=np.array(cell.get((int(x//20),int(z//20)),[])); 
    if not len(q): return None
    A,Bq,C=G[q,0],G[q,1],G[q,2]; d=(Bq[:,2]-C[:,2])*(A[:,0]-C[:,0])+(C[:,0]-Bq[:,0])*(A[:,2]-C[:,2]); d=np.where(abs(d)<1e-9,1e-9,d); u=((Bq[:,2]-C[:,2])*(x-C[:,0])+(C[:,0]-Bq[:,0])*(z-C[:,2]))/d; v=((C[:,2]-A[:,2])*(x-C[:,0])+(A[:,0]-C[:,0])*(z-C[:,2]))/d; w=1-u-v; k=(u>-1e-4)&(v>-1e-4)&(w>-1e-4)
    return sorted((u*A[:,1]+v*Bq[:,1]+w*C[:,1])[k].tolist()) if k.any() else None
dif=[];rows=[]
for w,b in zip(bad,B):
    g=[ground(b[0]-b[3]*s*.9,b[1]+b[2]*s*.9) for s in(1,-1)]
    if None in g: rows.append((9,w,kind[w]!=[],b.round(1).tolist(),g)); continue
    y=(b[6]+b[7])/2; p=[min(x,key=lambda t:abs(t-b[6]-.4)) for x in g]; rows.append((abs(p[0]-p[1]),w,bool(kind[w]),b.round(1).tolist(),[len(x) for x in g]))
r=sorted(rows,reverse=True); D=np.array([x[0] for x in rows]); print('height step at the walls',np.percentile(D,[50,75,90,95,99]).round(2),'over .5:',(D>.5).sum(),'without ground',(D==9).sum(),'two levels',sum(1 for x in rows if x[0]<9 and max(x[4])>1))
for x in r[:14]: print(x)
print('no front, height',np.percentile([b[7]-b[6] for w,b in zip(bad,B) if not kind[w]],[1,5,25,50,75,95,99]).round(1),'len',np.percentile([b[4]*2 for w,b in zip(bad,B) if not kind[w]],[1,5,50,95,99]).round(1))
pickle.dump({x[1]:x[0] for x in rows},open(S+'step.pkl','wb'))
