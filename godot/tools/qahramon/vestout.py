import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from ren import *; from mk import *; import cv2
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; r=np.load(S+'out/rig.npz'); V=r['V']; A=r['W']; names=list(r['names']); d=np.load(S+'out/body.npz'); FB=tri(d['F'][d['G_body']]); q=np.load(S+'out/vest1.npz'); fresh()
T,f,(X,X0)=clip(tri(q['F']),q['f'],q['X'],q['X0']); print('fine',len(X),len(T))
# the largest piece only
import scipy.sparse as sp; from scipy.sparse.csgraph import connected_components as cc
g=sp.coo_matrix((np.ones(len(T)*3),(T[:,[0,1,2]].ravel(),T[:,[1,2,0]].ravel())),shape=(len(X),len(X))); _,lb=cc(g,directed=False); T=T[lb[T[:,0]]==np.bincount(lb).argmax()]
N=normals(X,T); band=1-ss(.0085,.0105,f); X=X+N*(.0011*band)[:,None]; N=normals(X,T)
# turned-in edge, so the cloth has thickness
E=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]); k=E.min(1)*len(X)+E.max(1); u,i,c=np.unique(k,return_index=True,return_counts=True); B=E[i[c==1]]; bv=np.unique(B); mp=np.full(len(X),-1); mp[bv]=len(X)+np.arange(len(bv)); rim=X[bv]-N[bv]*.0038; X=np.vstack([X,rim]); X0=np.vstack([X0,X0[bv]]); f=np.r_[f,-np.full(len(bv),.003)]; T=np.vstack([T,np.c_[B[:,1],B[:,0],mp[B[:,0]]],np.c_[B[:,1],mp[B[:,0]],mp[B[:,1]]]]); N=normals(X,T)
W_,H_=2048,1024; y0,y1=.93,1.60; th=np.arctan2(X0[:,0],X0[:,2])/(2*np.pi); uv=np.c_[.5+th*.97,1-(X0[:,1]-y0+np.minimum(f,0))/(y1-y0)]; uc=uv[T]; j=np.ptp(uc[:,:,0],axis=1)>.5; uc[j]=np.where((uc[j][:,:,0]<.5)[...,None],uc[j]+[.97,0],uc[j]); uc=np.clip(uc,0,1)
keep=np.where(f<.004,1.,0.); P,t,luc=decimate(X,T,uc,.26,None); print('light',len(P),len(t))
AO=shade(X,N,(np.vstack([X,V-0]),np.vstack([T,FB+len(X)]))); Ph,uvh,_=None,None,None
(Wb,),dd=nearest(P,V,FB,A); 
# hem and folds carry on to their own small bones later: here only the trunk's weights, the arm's pull kept small near the armpit
lg=[i for i,n in enumerate(names) if 'UpLeg' in n]; k_=1-.55*ss(1.06,.97,P[:,1]); a=Wb[:,lg].sum(1); Wb[:,lg]*=k_[:,None]; Wb[:,names.index('Hips')]+=a*(1-k_)
(NL,),_=nearest(P,X,T,N); nl=normals(P,t); t2,UV,(P2,N2,W2,pf)=corners(t,luc,P,nl,Wb,np.zeros((len(P),1))); T4=tangents(P2,N2,UV,t2)
n,m=tsnormal((P2,N2,T4,UV,t2),(N,uc,T),H_,W_); (fm,mm)=bake(uc*[W_,H_],np.concatenate([f[T][...,None],AO[T][...,None]],-1),H_,W_); ff=fm[...,0]; px=(y1-y0)/H_
st=np.exp(-((ff-.0072)/.0007)**2)*(.5+.5*np.sin(np.arange(W_)/W_*2*np.pi*330))[None]*.00035; h=np.where(ff<.0085,.0009*ss(0,.0022,ff),.0004)-st; h=cv2.GaussianBlur(h.astype(np.float32),(0,0),.8); n=bump(n,h,px,m); n=pad(n,m,12); n/=np.linalg.norm(n,axis=-1,keepdims=True); cv2.imwrite(S+'out/vest_n.png',((n[...,::-1]*.5+.5)*255).astype(np.uint8))
ao=pad(fm[...,1],mm,12); ao=cv2.GaussianBlur(ao,(0,0),2); cv2.imwrite(S+'out/vest_a.png',(np.clip(ao,0,1)*255).astype(np.uint8)); print('ao',ao.min(),ao.mean())
J,Wt=top4(W2); np.savez(S+'out/part_vest.npz',P=P2,N=N2,T4=T4,UV=UV,T=t2,J=J,W=Wt); print('vest done',len(P2),len(t2))
