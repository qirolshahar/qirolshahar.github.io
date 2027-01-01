# metal.py: curb chain laid round the neck, steel watch with a black dial on the left wrist
import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from ren import *; from mk import *; import json; from mathutils.bvhtree import BVHTree
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; r=np.load(S+'out/rig.npz'); V=r['V']; A=r['W']; names=list(r['names']); d=np.load(S+'out/body.npz'); FB=tri(d['F'][d['G_body']]); g=np.load(S+'out/vest1.npz'); PJ={k:np.array(v) for k,v in json.load(open(S+'out/P.json')).items()}; ones=np.ones
v=np.load(S+'out/part_vest.npz'); un=lambda a:a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
CV=np.vstack([V,v['P']]); CT=np.vstack([FB,v['T']+len(V)]); b=BVHTree.FromPolygons(CV.tolist(),CT.tolist()); LEN=.635
# a closed string of points falls on the body and hangs
n=150; a=np.linspace(0,2*np.pi,n,endpoint=False); nk=PJ['Neck']; c0=np.array([0,nk[1]+.055,nk[2]+.018]); X=c0+np.c_[.115*np.sin(a),-.055*np.cos(a)*1.0,.10*np.cos(a)+.0]; X[:,1]+=.03; W0=X.copy(); vel=np.zeros_like(X); seg=LEN/n; R=.0042
for it in range(900):
    vel[:,1]-=9.81*.004; vel*=.96; Y=X+vel*.004
    for k in range(14):
        for s in(0,1):
            i=np.arange(s,n,2); j=(i+1)%n; e=Y[j]-Y[i]; L=np.linalg.norm(e,axis=1)[:,None]; c=e*(L-seg)/L*.5; Y[i]+=c; Y[j]-=c
        i=np.arange(n); j=(i+2)%n; e=Y[j]-Y[i]; L=np.linalg.norm(e,axis=1)[:,None]; mn=seg*1.86; c=np.where(L<mn,e*(L-mn)/np.maximum(L,1e-6)*.25,0); Y[i]+=c; Y[j]-=c
        if k%7==6:
            for q in range(n):
                p,nn,t,dd=b.find_nearest(Y[q].tolist()); p=np.array(p); nn=np.array(nn); h=(Y[q]-p)@nn
                if h<R and dd<.06: Y[q]+=nn*(R-h); tx=Y[q]-X[q]; tx-=nn*(tx@nn); Y[q]-=tx*.25
    Y[:,0]-=Y[:,0].mean()*.05; vel=(Y-X)/.004; X=Y
nn=np.zeros_like(X)
for q in range(n): p,m,t,dd=b.find_nearest(X[q].tolist()); nn[q]=m
for _ in range(6): nn=un(nn+np.roll(nn,1,0)+np.roll(nn,-1,0))
for _ in range(3): X=.5*X+.25*(np.roll(X,1,0)+np.roll(X,-1,0))
print('chain lowest',X[X[:,1].argmin()].round(3),'highest',X[:,1].max().round(3),'neck',nk.round(3))
P=[];N=[];T=[];C=[];K=[];BW=[]
def add(p,nr,t,col,rough,w): o=sum(len(x) for x in P); P.append(p); N.append(nr); T.append(np.asarray(t)+o); C.append(np.tile(np.r_[col,1.],(len(p),1))); K.append(np.tile([rough,.5],(len(p),1))); BW.append(w)
# one link: flattened twisted ring
def ring(la,wb,rw,tw,nu=10,nv=4):
    u=np.linspace(0,2*np.pi,nu,endpoint=False); cen=np.c_[la*np.sign(np.cos(u))*np.abs(np.cos(u))**.8,wb*np.sin(u),np.zeros(nu)]; tan=un(np.roll(cen,-1,0)-np.roll(cen,1,0)); up=np.array([0,0,1.]); s=np.cross(up,tan); a=np.linspace(0,2*np.pi,nv,endpoint=False)+.3; pr=(cen[:,None]+rw*(np.cos(a)[None,:,None]*s[:,None]+np.sin(a)[None,:,None]*up*1.0)); nr=np.cos(a)[None,:,None]*s[:,None]+np.sin(a)[None,:,None]*up; pr[...,2]=np.clip(pr[...,2],-rw*.62,rw*.62); q=[]
    for i in range(nu):
        for j in range(nv): i2=(i+1)%nu; j2=(j+1)%nv; q+=[[i*nv+j,i2*nv+j,i2*nv+j2],[i*nv+j,i2*nv+j2,i*nv+j2]]
    ct,st=np.cos(tw),np.sin(tw); M=np.array([[1,0,0],[0,ct,-st],[0,st,ct]]); return pr.reshape(-1,3)@M.T,nr.reshape(-1,3)@M.T,np.array(q)
lk=ring(.0060,.0043,.00165,.62); lk=(lk[0],lk[1],lk[2][:,::-1]); NL=int(LEN/.0071); s_=np.r_[0,np.cumsum(np.linalg.norm(np.roll(X,-1,0)-X,axis=1))]; XX=np.vstack([X,X[:1]]); NN=np.vstack([nn,nn[:1]]); CP=[]; bh=BVHTree.FromPolygons(V.tolist(),FB.tolist())
Wn=['Neck','Neck1','Spine2','Spine1','Head','LeftShoulder','RightShoulder']; keep=[i for i,x in enumerate(names) if x in Wn]
for i in range(NL):
    t=s_[-1]*(i+.5)/NL; p=np.array([np.interp(t,s_,XX[:,k]) for k in range(3)]); q=np.array([np.interp(t+.003,s_,XX[:,k],period=s_[-1]) for k in range(3)])-np.array([np.interp(t-.003,s_,XX[:,k],period=s_[-1]) for k in range(3)]); m=un(np.array([np.interp(t,s_,NN[:,k]) for k in range(3)])); tx=un(q); m=un(m-tx*(m@tx)); bt=np.cross(m,tx); M=np.stack([tx,bt,m],1); (w,),_=nearest(p[None],V,FB,A); w[:,[k for k in range(w.shape[1]) if k not in keep]]=0; 
    if w.sum()<1e-6: w[0,names.index('Spine2')]=1
    w/=w.sum(); add(p+lk[0]@M.T,lk[1]@M.T,lk[2],(.80,.80,.82),.22,np.tile(w,(len(lk[0]),1)))
print('links',NL)
# watch: wrist frame from the bones
h=PJ['LeftHand']; e=PJ['LeftForeArm']; ax=un(h-e); at=h-ax*.028; sl=np.where((np.abs((V-at)@ax)<.012)&(V[:,0]>.2))[0]; ctr=at.copy(); Q=V[sl]-ctr; Q-=np.outer(Q@ax,ax); 
mid=PJ['LeftHandMiddle1'] if 'LeftHandMiddle1' in PJ else h+ax*.09; th=PJ['LeftHandThumb2'] if 'LeftHandThumb2' in PJ else PJ['LeftHandThumb1']; ix,pk=PJ['LeftHandIndex1'],PJ['LeftHandPinky1']; back=un(np.cross(ix-h,pk-h)); back=back if (back@(np.array([0,1.,0])))>-.2 and back[1]>=0 else -back; back=un(back-ax*(back@ax)); sd=np.cross(ax,back); print('wrist centre',ctr.round(3),'back of hand',back.round(2))
lev=np.linspace(-np.pi,np.pi,73); rr=[]
def hit(o,dr): q=bh.ray_cast(o.tolist(),dr.tolist(),.12); return np.array(q[0]) if q[0] else None
for _ in range(3):   # the middle of the wrist's own cross-section
    q=[hit(ctr+(back*np.cos(l)+sd*np.sin(l))*.055,-(back*np.cos(l)+sd*np.sin(l))) for l in lev]; q=np.array([x for x in q if x is not None]); ctr=(q.max(0)+q.min(0))/2; ctr=ctr-ax*((ctr-at)@ax)
for l in lev:
    w3=[]
    for of in(-.007,0,.007): o=back*np.cos(l)+sd*np.sin(l); x=hit(ctr+ax*of+o*.055,-o); w3.append(.03 if x is None else (x-ctr)@o)
    rr.append(max(w3))
rr=np.array(rr); print('wrist radius',rr.min().round(4),rr.max().round(4),'middle',ctr.round(3)); rr=np.convolve(np.r_[rr[-7:-1],rr,rr[1:7]],np.ones(7)/7,'same')[6:-6]; Rr=lambda t:np.interp((t+np.pi)%(2*np.pi)-np.pi,lev,rr)
w_=np.zeros((1,A.shape[1])); 
for k_,x in (('LeftForeArmTwist2',.8),('LeftHand',.2)) if 'LeftForeArmTwist2' in names else (('LeftForeArm',1.),): w_[0,names.index(k_)]=x
def box(cn,u,v_,w,su,sv,sw,col,rough,bev=.25):
    pts=[];ns=[];q=[]
    for ax_,(a_,b_,c_,sa,sb,sc) in enumerate(((u,v_,w,su,sv,sw),(v_,w,u,sv,sw,su),(w,u,v_,sw,su,sv))):
        for sg in(1,-1): o=len(pts); k=[(-1,-1),(1,-1),(1,1),(-1,1)]; pts+=[cn+c_*sc*sg+a_*sa*x*(1-bev*(0))+b_*sb*y for x,y in k]; ns+=[un(c_*sg*1.0+a_*x*.25+b_*y*.25) for x,y in k]; q+=[[o,o+1,o+2],[o,o+2,o+3]] if sg>0 else [[o,o+2,o+1],[o,o+3,o+2]]
    add(np.array(pts),np.array(ns),q,col,rough,np.tile(w_,(len(pts),1)))
steel=(.74,.75,.77); R0=Rr(0)
for i in range(22):   # bracelet: three rows, the middle one polished
    t=.62+(2*np.pi-1.24)*(i+.5)/22; rd=Rr(t)+.0024; dirn=back*np.cos(t)+sd*np.sin(t); tn=-back*np.sin(t)+sd*np.cos(t); cn=ctr+dirn*rd; ln=(rd*(2*np.pi-1.24)/22)/2*.93; tp=1-.12*np.cos(t-np.pi)**2*0
    for off,wd,c_,ro in((-.0062,.0029,steel,.34),(0,.0029,(.82,.83,.85),.16),(.0062,.0029,steel,.34)): box(cn+ax*off,tn,ax,dirn,ln,wd,.0015,c_,ro)
def disc(z0,z1,r0,r1,col,rough,cap=True,nu=32):
    u=np.linspace(0,2*np.pi,nu,endpoint=False); ring_=lambda z,r:ctr+back*(R0+z)+(np.outer(np.cos(u),sd)+np.outer(np.sin(u),ax))*r; o=np.outer(np.cos(u),sd)+np.outer(np.sin(u),ax); a_,b_=ring_(z0,r0),ring_(z1,r1); sl_=un(o*(z1-z0)+back*(r0-r1)); q=[]
    for i in range(nu): j=(i+1)%nu; q+=[[i,i+nu,j+nu],[i,j+nu,j]]
    p=np.vstack([a_,b_]); nr=np.vstack([sl_,sl_]); tt=np.array(q); nf=np.cross(p[tt[0,1]]-p[tt[0,0]],p[tt[0,2]]-p[tt[0,0]]); tt=tt if nf@sl_[0]>0 else tt[:,::-1]; add(p,nr,tt,col,rough,np.tile(w_,(len(p),1)))
    if cap: p=np.vstack([b_,ctr+back*(R0+z1)]); q=[[i,(i+1)%nu,nu] for i in range(nu)]; tt=np.array(q); nf=np.cross(p[tt[0,1]]-p[tt[0,0]],p[tt[0,2]]-p[tt[0,0]]); tt=tt if nf@back>0 else tt[:,::-1]; add(p,np.tile(back,(len(p),1)),tt,col,rough,np.tile(w_,(len(p),1)))
disc(-.001,.0078,.0186,.0192,steel,.30,False); disc(.0078,.0100,.0192,.0166,(.80,.81,.83),.18,False); disc(.0100,.0094,.0166,.0160,(.6,.6,.62),.25,False); disc(.0094,.0094,.0160,.0158,(.012,.013,.016),.10,True)
for k in range(12): t=k*np.pi/6; o_=sd*np.cos(t)+ax*np.sin(t); tn=-sd*np.sin(t)+ax*np.cos(t); box(ctr+back*(R0+.0096)+o_*.0132,o_,tn,back,.0017,.00042 if k%3 else .0007,.0002,(.9,.9,.9),.3)
for t,ln,wd in((2.2,.0074,.0006),(.75,.0112,.00045)): o_=sd*np.cos(t)+ax*np.sin(t); tn=-sd*np.sin(t)+ax*np.cos(t); box(ctr+back*(R0+.0101)+o_*ln/2,o_,tn,back,ln/2,wd,.0002,(.92,.92,.92),.25)
box(ctr+back*(R0+.004)-ax*0+sd*0+(ax*1.0)*.0205,ax,sd,back,.0018,.0022,.0022,steel,.3)
for sg in(1,-1):   # lugs
    for off in(-.0068,.0068): box(ctr+back*(R0+.0018)+sd*sg*.0178+ax*off,un(sd*sg-back*.55),ax,un(back+sd*sg*.55),.0052,.0021,.0021,steel,.3)
P=np.vstack(P);N=un(np.vstack(N));T=np.vstack(T);C=np.vstack(C);K=np.vstack(K);BW=np.vstack(BW); J,W=top4(BW); np.savez(S+'out/part_metal.npz',P=P,N=N,T4=np.tile([1.,0,0,1],(len(P),1)),UV=K,T=T,J=J,W=W,C=C); print('metal',len(P),len(T))
