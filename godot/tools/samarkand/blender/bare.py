# bare.py FULL.PKL [fix] : a front that is drawn as a shape from near by must have that shape; where there is none its picture stays (else there is a hole in the house)
import sys,pickle,os,collections,numpy as np
PKL=sys.argv[1]; D=pickle.load(open(PKL,'rb')); W=np.asarray(D['walls'],float); U=collections.defaultdict(list); n=collections.Counter()
for u in D['units']: U[u[0],int(u[8])].append((float(u[2]),min(u[9],u[10]),max(u[9],u[10])))
for t,(v,uv,f,c) in D['wall'].items():
    s=np.asarray(D['wst'][t]).copy(); w=np.asarray(D['wid'][t]); v=np.asarray(v,float).reshape(-1,4,3)
    for i in np.flatnonzero(s>0):
        k=int(w[i,0]); a=W[k,0:2]; d=W[k,2:4]-a; l2=max(float(d@d),1e-6); m=float(((v[i,:2,[0,2]].T.mean(0) if False else v[i][:2][:,[0,2]].mean(0))-a)@d/l2); y=v[i,0,1]
        if not any(abs(q[0]-y)<.25 and q[1]-.02<=m<=q[2]+.02 for q in U.get((t,k),())): s[i]=0; n[t]+=1
    D['wst'][t]=s
print(os.path.basename(os.path.dirname(os.path.dirname(PKL))),'fronts without a shape',sum(n.values()),dict(n))
if len(sys.argv)>2: pickle.dump(D,open(PKL+'.new','wb'),4); os.replace(PKL+'.new',PKL)
