import pickle,numpy as np,sys
D=pickle.load(open('full.pkl','rb'))
P=[(-115,342),(-139,326),(-102,288),(-30,306),(-6,322),(-164,287)]
for g in('flat','roof'):
    for m,q in D[g].items():
        v=q[0];f=q[2]; p=v[f]; a,b,c=p[:,0],p[:,1],p[:,2]
        n=np.cross(b-a,c-a); area=np.linalg.norm(n,axis=1)/2
        for x,z in P:
            w=lambda s,t:(s[:,0]-x)*(t[:,2]-z)-(t[:,0]-x)*(s[:,2]-z)
            r=np.stack([w(a,b),w(b,c),w(c,a)],1); i=np.flatnonzero((r>0).all(1)|(r<0).all(1))
            for k in i: print((x,z),g,m,'y',p[k][:,1].round(2),'ny',round(float(n[k,1]/2/area[k]),2),'area',round(float(area[k]),1),'xz',p[k][:,[0,2]].round(1).tolist())
