# holes.py FULL.PKL [do] : a front near by is a shape, from afar a picture. Where a picture has no shape there would be a hole near by: such pictures stay always.
import sys,pickle,os,collections,numpy as np
P=sys.argv[1]; D=pickle.load(open(P,'rb')); W=np.array(D['walls'],float); U=collections.defaultdict(list)
for u in D['units']:
    if u[0][:3]!='par': U[int(u[8])].append((min(u[9],u[10]),max(u[9],u[10]),u[2],u[0]))
bad=collections.Counter(); n=0; ex=[]; area=0
for t,(v,uv,f,c) in D['wall'].items():
    st=D['wst'].get(t)
    if st is None: continue
    st=np.array(st); w=np.asarray(D['wid'][t])[:,0].astype(int); q=np.asarray(v,float).reshape(-1,4,3)
    for j in np.flatnonzero(st>0):
        n+=1; i=w[j]; a=W[i,:2]; d=W[i,2:4]-a; l=max(d@d,1e-9); s=((q[j][:,[0,2]]-a)@d)/l; s0,s1=s.min(),s.max(); y0=q[j][:,1].min(); y1=q[j][:,1].max(); cov=sum(max(0,min(b,s1)-max(a_,s0)) for a_,b,y,_ in U.get(i,()) if y0-.6<y<y1-.2)
        if cov<.9*(s1-s0): bad[t]+=1; st[j]=0; area+=(s1-s0)*l**.5*(y1-y0); ex.append((t,int(i),[round(float(k),1) for k in q[j].mean(0)],round((s1-s0)*l**.5,1),round(cov/(s1-s0),2)))
    D['wst'][t]=st
print(os.path.basename(os.path.dirname(os.path.dirname(P))),'street pictures',n,'without a shape',sum(bad.values()),'m2',round(area),bad.most_common(10),ex[:4])
if sys.argv[2:]==['do'] and ex: pickle.dump(D,open(P+'.new','wb'),4); os.replace(P+'.new',P)
