# vlight.py OUT : the light at every corner of the roadside things: sun, sky and what the ground throws back (rays, embree) -> OUT/vlight.npz
import sys,time,numpy as np
import embreex.rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
OUT=sys.argv[1]; t0=time.time(); P=960.0; TO=np.array([-.489,.682,.543]); TO/=np.linalg.norm(TO); SC=np.array([.74,.68,.57]); KC=np.array([.27,.30,.34]); rng=np.random.default_rng(3)
Z=np.load(OUT+'/zone.npz'); mats=sorted({k.rsplit('_',1)[0] for k in Z.files}); S=np.load(OUT+'/sky_n.npy'); H,W=S.shape[:2]; S=S.reshape(H//8,8,W//8,8,3).mean((1,3)); H,W=S.shape[:2]
AL=dict(land=(.40,.31,.19),road=(.36,.34,.30),concrete=(.5,.48,.44),steel=(.4,.4,.4),paint=(.4,.35,.3),corr=(.45,.45,.42),front=(.45,.42,.38),signs=(.1,.3,.2),wood=(.3,.24,.17),wire=(.05,.05,.05))
V=[];F=[];A=[];n0=0
for m in mats:
    if m[:4]=='wire': continue
    for dx in(0,-P,P):
        v=Z[m+'_V']+[dx,0,0]; f=Z[m+'_F']; k=((v[f][:,:,0]>-80)&(v[f][:,:,0]<P+80)).any(1); V.append(v); F.append(f[k]+n0); A.append(np.tile(AL[m.split(':')[0]],(k.sum(),1))); n0+=len(v)
v=np.array([[-P,-.02,-14],[2*P,-.02,-14],[2*P,-.02,12],[-P,-.02,12]]); V.append(v); F.append(np.array([[0,2,1],[0,3,2]])+n0); A.append(np.tile(AL['road'],(2,1))); V=np.concatenate(V).astype(np.float32); F=np.concatenate(F).astype(np.int32); A=np.concatenate(A); sc=rs.EmbreeScene(); TriangleMesh(sc,V,F); TN=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); TN/=np.maximum(np.linalg.norm(TN,axis=1),1e-9)[:,None]
def hit(o,d): r=sc.run(o.astype(np.float32),d.astype(np.float32),output=True); return r['primID'],r['tfar']
def sky(d): u=((np.arctan2(d[:,0],-d[:,2])/(2*np.pi)+.5)*W).astype(int)%W; v=np.clip(((.5-np.arcsin(np.clip(d[:,1],-1,1))/np.pi)*H).astype(int),0,H-1); return S[v,u]
def sun(p,n):
    nl=n@TO; o=np.zeros(len(p)); k=np.flatnonzero(nl>.01)
    if len(k): i,_=hit(p[k]+n[k]*.02,np.tile(TO,(len(k),1))); o[k]=(i<0)*nl[k]/TO[1]
    return o
R={}
for m in mats:
    if m in('land',): continue
    v,f,n=Z[m+'_V'],Z[m+'_F'],Z[m+'_N']; bad=~(np.linalg.norm(n,axis=1)>.5); n=np.where(bad[:,None],[0,1,0],n); L=np.zeros((len(v),3)); C=np.zeros(len(v)); two=m[:4]=='wire'
    # each corner is looked at from a little inside the faces that meet there, so that what touches it does not black it out
    for k in range(3):
        cen=v[f].mean(1); g=np.clip(.35/np.maximum(np.linalg.norm(cen-v[f[:,k]],axis=1),1e-6),.06,.34)[:,None]; p=v[f[:,k]]*(1-g)+cen*g; nn=n[f[:,k]]; q=np.zeros((len(f),3)); s=np.zeros(len(f))
        for _ in range(4): s+=sun(p+rng.normal(size=p.shape)*.02,nn)/4
        N=40
        for _ in range(N):
            d=rng.normal(size=p.shape); d/=np.linalg.norm(d,axis=1)[:,None]; d+=nn*1.001; d/=np.maximum(np.linalg.norm(d,axis=1),1e-9)[:,None]; i,t=hit(p+nn*.02,d); h=i>=0; e=np.zeros((len(p),3)); e[~h]=sky(d[~h])
            if h.any(): hp=p[h]+nn[h]*.02+d[h]*t[h][:,None]; hn=TN[i[h]]; hn=np.where((hn*d[h]).sum(1)[:,None]>0,-hn,hn); e[h]=A[i[h]]*(SC*sun(hp,hn)[:,None]+KC*(.45+.35*np.maximum(hn[:,1],0))[:,None])
            q+=e/N
        q+=SC*s[:,None]; w=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1)+1e-6
        for c in range(3): np.add.at(L[:,c],f[:,k],q[:,c]*w)
        np.add.at(C,f[:,k],w)
    R[m]=(L/np.maximum(C,1e-9)[:,None]).astype(np.float32); print(m,len(v),R[m].mean(0).round(2),'dark',float((R[m].max(1)<.05).mean().round(3)),round(time.time()-t0),flush=True)
np.savez(OUT+'/vlight.npz',**R)
