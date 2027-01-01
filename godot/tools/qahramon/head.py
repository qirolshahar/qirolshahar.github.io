import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from ren import *; from ras import *; import numpy as np,json,cv2; from scipy.interpolate import RBFInterpolator; from mathutils.bvhtree import BVHTree
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; ss_=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
d=np.load(S+'out/body.npz'); V,UV,F,FT=d['V'],d['UV'],d['F'],d['FT']; body=d['G_body']; L=json.load(open(S+'out/lm.json')); o=np.load(S+'out/oldhead.npz'); OP,OU,OT=o['P'],o['U']*2048,o['T']
# the old head in the new one's size
tri=OU[OT]
def at(x,y):
    a,b_,c_=tri[:,0],tri[:,1],tri[:,2]; dd=(b_[:,1]-c_[:,1])*(a[:,0]-c_[:,0])+(c_[:,0]-b_[:,0])*(a[:,1]-c_[:,1]); dd=np.where(abs(dd)<1e-9,1e-9,dd); w0=((b_[:,1]-c_[:,1])*(x-c_[:,0])+(c_[:,0]-b_[:,0])*(y-c_[:,1]))/dd; w1=((c_[:,1]-a[:,1])*(x-c_[:,0])+(a[:,0]-c_[:,0])*(y-c_[:,1]))/dd; w2=1-w0-w1; m=np.minimum(np.minimum(w0,w1),w2); i=m.argmax(); return (OP[OT[i]]*np.array([w0[i],w1[i],w2[i]])[:,None]).sum(0)
PX={'eo':(1240,590),'eoR':(812,592),'ei':(1072,566),'eiR':(968,566),'lu':(1156,551),'luR':(890,550),'ll':(1160,603),'llR':(880,604),'sel':(1023,550),'tip':(1025,662),'sub':(1025,714),'wing':(1105,697),'wingR':(944,697),'mc':(1138,851),'mcR':(917,856),'lt':(1027,806),'lm':(1027,825),'lb':(1027,870),'chin':(1027,1010),'ment':(1027,1125),'bi':(1060,502),'biR':(988,502),'bt':(1195,488),'btR':(855,489),'fore':(1027,300),
 'ear_t':(1593,585),'ear_tR':(466,585),'ear_b':(1547,862),'ear_bR':(512,862),'ear_f':(1512,755),'ear_fR':(542,755),'ear_k':(1672,690),'ear_kR':(390,690)}
for k,v in json.load(open(S+'py/px.json')).items() if os.path.exists(S+'py/px.json') else []: PX[k]=v
ks=list(PX); N=V[[L[k] for k in ks]]; EX={}
_b=BVHTree.FromPolygons(V.tolist(),F[body].tolist()); ey=V[[L['eo'],L['ei']]][:,1].mean()
def front(x,y): r=_b.ray_cast([x,y,.6],[0,0,-1],1.); return np.array(r[0])
for i,(x,dy,u,v) in enumerate(((.018,.0125,1072,517),(.035,.0145,1140,520),(.052,.0125,1216,520),(.018,.0275,1078,463),(.035,.0295,1140,457),(.054,.0265,1222,462),(.017,.044,1072,410),(.040,.046,1160,410))):
    for sg in(1,-1): EX[f'x{i}{sg}']=(front(x*sg,ey+dy),(1024+(u-1024)*sg,v))
for k in('bi','biR','bt','btR'): PX.pop(k)
ks=list(PX); N=V[[L[k] for k in ks]]; ks=ks+list(EX); N=np.vstack([N,[a for a,_ in EX.values()]]); PX.update({k:c for k,(a,c) in EX.items()}); O=np.array([at(*PX[k]) for k in ks]); U=np.array([PX[k] for k in ks],float)
def mid(P,f): m=abs(P[:,0])<.006; q=P[m]; return q[f(q)]
bv=np.unique(F[body]); hb=V[bv]; hb=hb[hb[:,1]>1.62]; OPs=OP
nc=mid(hb,lambda q:q[:,1].argmax()); oc=mid(OPs,lambda q:q[:,1].argmax()); nb_=mid(hb,lambda q:q[:,2].argmin()); ob_=mid(OPs,lambda q:np.where(q[:,1]>1.6,q[:,2],9).argmin()); print('crown',nc,oc,'back',nb_,ob_)
ne=N[ks.index('ear_b')][1]; oe=O[ks.index('ear_b')][1]
def neck(P,dy,y): q=P[(abs(P[:,0])<.012)&(P[:,2]<0)]; return q[abs(q[:,1]-(y-dy)).argmin()]
nn=neck(hb,.05,ne); on=neck(OPs,.05/1.053,oe); print('nape',nn,on)
f=RBFInterpolator(np.vstack([N,nc,nb_,nn]),np.vstack([O,oc,ob_,on]),kernel='thin_plate_spline',smoothing=1e-6)
fc=body[[V[F[i]][:,1].mean()>1.50 and abs(V[F[i]][:,0]).mean()<.11 and UV[FT[i]][:,0].mean()>.63 for i in body]]; print('faces of the head island',len(fc))
hv=np.unique(F[fc]); P=V[hv]; Q=f(P); res=np.zeros((2,len(hv),2))
face=np.array([np.linalg.norm(P-N[i],axis=1) for i,k in enumerate(ks) if not k.startswith('ear')and k!='fore']).min(0)
# only the outer skin: seen from outside
bb=BVHTree.FromPolygons(V.tolist(),F[body].tolist()); cen=np.array([0,1.72,.03]); outer=np.zeros(len(P))
for i,q in enumerate(P):
    dr=q-cen; dr[1]*=.3; dr/=np.linalg.norm(dr); r=bb.ray_cast((q+dr*.0015).tolist(),dr.tolist(),.3); outer[i]=r[0] is None
print('outer',int(outer.sum()),'of',len(P))
for sd,sg in enumerate((1,-1)):
    c=(OP[OT][:,:,0]*sg).mean(1)>-1e-4; c&=(tri[:,:,1].mean(1)<1540); T=OT[c]; bt=BVHTree.FromPolygons(OP.tolist(),T.tolist())
    ii=np.where((P[:,0]*sg>-.002)&(face>.018)&(P[:,1]>1.57)&(outer>0))[0]; rng=np.random.default_rng(1); ii=rng.permutation(ii)[:420]; uv=[]
    for i in ii:
        q,n,t,dist=bt.find_nearest(Q[i].tolist()); A=OP[T[t]]; e0,e1,e2=A[1]-A[0],A[2]-A[0],np.array(q)-A[0]; g=np.array([[e0@e0,e0@e1],[e0@e1,e1@e1]]); w=np.linalg.solve(g+np.eye(2)*1e-12,[e0@e2,e1@e2]); uv.append(OU[T[t]].T@[1-w.sum(),w[0],w[1]])
    uv=np.array(uv); sel=[j for j,k in enumerate(ks) if N[j][0]*sg>-.004]
    X=np.vstack([P[ii],N[sel]]); Y=np.vstack([uv,U[sel]]); sm=np.r_[np.full(len(ii),2e-3),np.zeros(len(sel))]
    for _ in range(4):   # throw out lookups that jumped to a wrong place
        ok=np.ones(len(ii),bool); D_=np.linalg.norm(P[ii][:,None]-P[ii][None],axis=2)
        for j in range(len(ii)):
            nn_=np.argsort(D_[j])[1:13]; A_=np.c_[P[ii][nn_]-P[ii][j],np.ones(12)]; pr=np.linalg.lstsq(np.vstack([A_,np.eye(4)[:3]*.01]),np.vstack([uv[nn_],np.zeros((3,2))]),rcond=None)[0][3]; ok[j]=np.linalg.norm(pr-uv[j])<38
        ii=ii[ok]; uv=uv[ok]
        if ok.all(): break
    print('kept',len(ii)); X=np.vstack([P[ii],N[sel]]); Y=np.vstack([uv,U[sel]]); sm=np.r_[np.full(len(ii),2e-2),np.zeros(len(sel))]
    g1=RBFInterpolator(X*10,Y,kernel='thin_plate_spline',smoothing=sm); res[sd]=g1(P*10); print('side',sd,'worst at landmarks',np.abs(g1(N[sel]*10)-U[sel]).max().round(2),'rms dense',np.sqrt(((g1(P[ii]*10)-uv)**2).mean()).round(1))
np.savez(S+'out/headuv.npz',hv=hv,res=res,fc=fc)
# ---- lay it into the island of the head (2048)
u=UV[FT[fc]]; lo=u.reshape(-1,2).min(0)-.004; hi=u.reshape(-1,2).max(0)+.004; print('island',lo,hi); W=2048; k=np.full(len(V),-1); k[hv]=np.arange(len(hv))
def px(a): q=(a-lo)/(hi-lo); return np.stack([q[...,0]*W,(1-q[...,1])*W],-1)
tr=np.concatenate([FT[fc][:,[0,1,2]],FT[fc][:,[0,2,3]]]); tv=np.concatenate([F[fc][:,[0,1,2]],F[fc][:,[0,2,3]]]); val=np.concatenate([res[0][k[tv]],res[1][k[tv]],V[tv]],-1); im,m=bake(px(UV[tr]),val,W); np.savez(S+'out/headmap.npz',im=im,m=m,lo=lo,hi=hi)
src=cv2.imread('/home/user/oyin/godot/assets/people/qahramon_tex_head.jpg').astype(np.float32); x=im[...,4]; back=im[...,6]<-.02
w=np.clip(.5+x/.012,0,1); w=np.where(back,np.clip(.5+x/.05,0,1),w); a=cv2.remap(src,im[...,0]-.5,im[...,1]-.5,cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE); b=cv2.remap(src,im[...,2]-.5,im[...,3]-.5,cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE); t=a*w[...,None]+b*(1-w[...,None]); t[m==0]=0; 
# the ears wear the free skin that was made for them; no white specks in the hair
bs=cv2.imread(S+'as/makehuman_system_assets/skins/young_caucasian_male2/young_lightskinned_male_diffuse2.png').astype(np.float32); hh=bs.shape[0]; yy,xx=np.mgrid[0:W,0:W]; us=lo[0]+(xx+.5)/W*(hi-lo)[0]; vs=lo[1]+(1-(yy+.5)/W)*(hi-lo)[1]; fr=cv2.remap(bs,(us*hh).astype(np.float32),((1-vs)*hh).astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
pp=im[...,4:7]; ear=np.zeros((W,W),np.float32); cn=np.zeros((W,W),np.float32)
for s_ in('','R'):
    e_=np.array([V[L['ear_'+k+s_]] for k in 'tbfk']); sg=1 if s_=='' else -1; fx=e_[2][0]*sg; cy=e_[:2,1].mean(); hy=np.ptp(e_[:2,1])/2; cz=(e_[2,2]+e_[3,2])/2; hz=abs(e_[2,2]-e_[3,2])/2; r_=np.hypot((pp[...,1]-cy)/(hy*1.12),(pp[...,2]-cz)/(hz*1.25)); q=(1-ss_(.86,1.06,r_))*ss_(fx-.006,fx+.002,pp[...,0]*sg); ear=np.maximum(ear,q.astype(np.float32)); r2=(np.abs(r_-1.35)<.2)&(pp[...,2]>cz+hz)&(pp[...,0]*sg>.04)&(m>0); cn=np.maximum(cn,r2.astype(np.float32))
ear=cv2.GaussianBlur(ear,(0,0),3); em=ear>.8; tone=np.median(t[(cn>0)&(t.max(-1)>110)],0); fr=fr*(tone*[.93,.95,1.0]/np.median(fr[em],0)); fr=fr.mean()+(fr-fr.mean())*1.0; t=t*(1-ear[...,None])+fr*ear[...,None]; print('ear texels',int(em.sum()),'tone',tone.round())
hairy=(pp[...,1]>V[L['ear_t']][1]+.03)&((pp[...,2]<.06)|(pp[...,1]>V[L['fore']][1]+.012)); big=cv2.GaussianBlur(t,(0,0),14); sp=(t.max(-1)>big.max(-1)*1.55+10)&hairy&(big.max(-1)<75); sp=cv2.dilate(sp.astype(np.uint8),np.ones((9,9),np.uint8)); t=np.where(sp[...,None]>0,np.minimum(t,big*1.0),t); t[m==0]=0
t=pad(np.clip(t,0,255),m,16); cv2.imwrite(S+'out/head0.png',t.astype(np.uint8))
