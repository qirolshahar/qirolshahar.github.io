# bazpave.py FULL.pkl PICTURE : the ground of Siyob bazaar is paved, not a meadow (triangles go from the layers yard/green to ped)
import pickle,sys,os,numpy as np
P=sys.argv[1]; D=pickle.load(open(P,'rb')); F=D['flat']; Z=(1146,-972,1316,-900); mv=[]
for k in('yard','green','soil'):
    v,uv,f=F[k][:3]; f=np.asarray(f).reshape(-1,3); c=np.asarray(v)[f].mean(1); m=(c[:,0]>Z[0])&(c[:,0]<Z[2])&(c[:,2]>Z[1])&(c[:,2]<(-906 if k=='green' else Z[3])); a=np.asarray(v)[f[m]]; print(k,int(m.sum()),'largest',np.ptp(a[:,:,0],1).max().round(1) if m.any() else 0)
    if m.any(): mv.append((np.asarray(v),np.asarray(uv),f[m])); F[k]=(v,uv,f[~m])+tuple(F[k][3:])
v,uv,f=F['ped'][:3]; V=[np.asarray(v)];U=[np.asarray(uv)];T=[np.asarray(f).reshape(-1,3)]; n=len(v)
for a,b,g in mv: ix,inv=np.unique(g.ravel(),return_inverse=True); V.append(a[ix]); U.append(b[ix]); T.append(inv.reshape(-1,3)+n); n+=len(ix)
F['ped']=(np.concatenate(V).astype(V[0].dtype),np.concatenate(U).astype(U[0].dtype),np.concatenate(T).astype(T[0].dtype))+tuple(F['ped'][3:])
if mv: pickle.dump(D,open(P+'.new','wb')); os.replace(P+'.new',P)
from PIL import Image,ImageDraw
K=5; im=Image.new('RGB',(230*K,120*K)); d=ImageDraw.Draw(im); C=dict(yard=(120,150,70),green=(60,130,50),ped=(190,170,190),walk=(170,160,150),lane=(120,120,120),service=(100,100,105),asphalt=(60,60,65),asphalt2=(70,70,75),parking=(90,90,90),stone=(210,210,200),kerb=(230,230,230))
for k,c in C.items():
    if k not in F: continue
    v,_,f=F[k][:3]; t=np.asarray(v)[np.asarray(f).reshape(-1,3)]; m=(t[:,:,0].max(1)>1120)&(t[:,:,0].min(1)<1350)&(t[:,:,2].max(1)>-980)&(t[:,:,2].min(1)<-860)
    for q in t[m]: d.polygon([((x-1120)*K,(z+980)*K) for x,_,z in q],fill=c)
im.save(sys.argv[2])
