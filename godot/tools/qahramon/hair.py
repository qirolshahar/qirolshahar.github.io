# hair.py: textured crop of tufts over a padded cap, lashes, eyes; head part with its relief
import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from ren import *; from mk import *; import cv2,json; from mathutils.bvhtree import BVHTree
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; r=np.load(S+'out/rig.npz'); V=r['V']; A=r['W']; names=list(r['names']); d=np.load(S+'out/body.npz'); F,FT,UV=d['F'],d['FT'],d['UV']; fc=np.load(S+'out/headuv.npz')['fc']; hm=np.load(S+'out/headmap.npz'); lo,hi=hm['lo'],hm['hi']; L=json.load(open(S+'out/lm.json')); rng=np.random.default_rng(7)
T=np.concatenate([F[fc][:,[0,1,2]],F[fc][:,[0,2,3]]]); uc=np.concatenate([FT[fc][:,[0,1,2]],FT[fc][:,[0,2,3]]]); uc=(UV[uc]-lo)/(hi-lo); uc=np.stack([uc[...,0],1-uc[...,1]],-1); FB=tri(F[d['G_body']]); N=normals(V,FB); hd=cv2.imread(S+'out/head0.png').astype(np.float32)/255
Z=2048
# ---- eyes: a ball with a cornea, painted into the free corner of the face's sheet
EB=(16,1740,292); C,R=EB[:2],EB[2]; gx,gy=np.meshgrid(np.linspace(-1,1,R),np.linspace(-1,1,R)); rr=np.hypot(gx,gy); an=np.arctan2(gy,gx); ir=.36; q=rr/ir
fib=np.zeros_like(rr)
for k,a in((61,.5),(97,.35),(143,.3),(211,.2)): fib+=a*np.sin(an*k+rng.uniform(0,6)+3*np.sin(an*7+k)+q*rng.uniform(-3,3))
col=np.zeros((R,R,3)); iris=np.array([.075,.13,.235])*(.75+.32*fib[...,None]*ss(.38,.6,q)[...,None]*ss(1.0,.85,q)[...,None]+.55*(np.exp(-((q-.58)/.13)**2))[...,None]); iris*=(1-.72*ss(.80,1.0,q))[...,None]; pup=(1-ss(.36,.41,q))[...,None]; iris=iris*(1-pup)+.012*pup
vein=cv2.GaussianBlur(rng.normal(size=(R,R)).astype(np.float32),(0,0),3); vein/=vein.std(); scl=np.array([.70,.73,.78])*(1-.18*ss(.5,1.,rr))[...,None]*(1+.02*vein)[...,None]; scl[...,:2]*=(1-.10*ss(.55,1.,rr)*(1+.3*vein))[...,None]; k=ss(.93,1.05,q)[...,None]; col=iris*(1-k)+scl*k; hd[C[1]:C[1]+R,C[0]:C[0]+R]=np.clip(col,0,1)
eP=[];eT=[];eU=[];eW=[]
for g,b in(('G_helper_l_eye','LeftEye'),('G_helper_r_eye','RightEye')):
    ev=V[np.unique(F[d[g]])]; c=(ev.min(0)+ev.max(0))/2; rad=np.ptp(ev,axis=0)[1]/2; print(b,c.round(4),'radius',rad.round(4)); n0=len(np.vstack(eP)) if eP else 0; P_=[]; U_=[]; t_=[]; nr_,na=12,28; sg=np.sign(c[0]); tilt=np.array([sg*.035,-.02])
    for i in range(nr_+1):
        th=(i/nr_)**.9*np.pi*.52; s_=np.sin(th); rho=th/(np.pi*.52)
        for j in range(na): a=2*np.pi*j/na; bulge=1+.045*np.clip(1-(s_/.50)**2,0,1); P_.append([s_*np.cos(a)*bulge,s_*np.sin(a)*bulge,np.cos(th)*bulge]); U_.append([(C[0]+(.5+.5*np.sin(th)*np.cos(a)*.98)*R)/Z,(C[1]+(.5-.5*np.sin(th)*np.sin(a)*.98)*R)/Z])
    for i in range(nr_):
        for j in range(na): a=i*na+j; b_=i*na+(j+1)%na; c_=(i+1)*na+j; d_=(i+1)*na+(j+1)%na; t_+=[[a,c_,d_],[a,d_,b_]]
    P_=np.array(P_); ry,rx=tilt; P_=P_@np.array([[np.cos(ry),0,-np.sin(ry)],[0,1,0],[np.sin(ry),0,np.cos(ry)]]); eP.append(c+P_*rad); eT.append(np.array(t_)+n0); eU.append(np.array(U_)); w=np.zeros((len(P_),A.shape[1])); w[:,names.index(b)]=1; eW.append(w)
eP=np.vstack(eP); eT=np.vstack(eT); eU=np.vstack(eU); eW=np.vstack(eW)
# ---- how open every place lies, darkens the sockets, nostrils and the neck a little
import os
hv=np.unique(T); aoV=np.ones(len(V)); aoV[hv]=shade(V[hv],N[hv],(V,FB),n=40,dist=.12); a_,m=bake(uc*Z,aoV[T][...,None],Z); ao=cv2.GaussianBlur(pad(a_[...,0],m,12),(0,0),3); 
face=hd*(1-.42*(1-np.clip(ao*1.12,0,1)))[...,None]*1.0; mm=(m>0)[...,None]; hd=np.where(mm|(np.pad(np.zeros((0,0)),((0,Z),(0,Z)))[...,None]>0),face,hd)
cv2.imwrite(S+'out/head.png',(np.clip(hd,0,1)*255).astype(np.uint8)); lum=(hd@np.array([.114,.587,.299])).astype(np.float32); f1=cv2.GaussianBlur(lum,(0,0),.9)-cv2.GaussianBlur(lum,(0,0),4); n=np.zeros((Z,Z,3),np.float32); n[...,2]=1; dark=lum<.30; n=bump(n,np.where(dark,-f1*.5,f1)*.0032,.00032,m); n[m==0]=[0,0,1]; cv2.imwrite(S+'out/head_n.png',((n[...,::-1]*.5+.5)*255).astype(np.uint8))
t2,UV2,(P2,N2,W2)=corners(T,uc,V,N,A); eN=normals(eP,eT); P3=np.vstack([P2,eP]); N3=np.vstack([N2,eN]); W3=np.vstack([W2,eW]); U3=np.vstack([UV2,eU]); T3=np.vstack([t2,eT+len(P2)]); J,W=top4(W3); np.savez(S+'out/part_head.npz',P=P3,N=N3,T4=tangents(P3,N3,U3,T3),UV=U3,T=T3,J=J,W=W); print('head',len(P3),len(T3))
# ---- where hair grows: the dark of the painted head
def tex(u): return cv2.remap(lum,(u[:,0]*Z-.5).astype(np.float32).reshape(-1,1),(u[:,1]*Z-.5).astype(np.float32).reshape(-1,1),cv2.INTER_LINEAR)[:,0]
lb=cv2.GaussianBlur(lum,(0,0),16); brow=V[L['fore']][1]; earT=V[L['ear_t']][1]; top=V[hv][:,1].max(); dens=1-ss(.13,.26,lb)
cen=np.array([0,top-.105,V[hv][:,2].mean()-.002]); whorl=np.array([.012,top-.012,cen[2]-.055]); print('ear top',earT.round(3),'fore',brow.round(3),'top',top.round(3))
bv=BVHTree.FromPolygons(V.tolist(),FB.tolist())
def flow(p,nn):   # forward over the top, down at the sides and the back
    a=p-whorl; f=a/np.linalg.norm(a); fw=ss(-.03,.05,p[2]-whorl[2]); g=f*(1-fw)+np.array([.10,-.10,1.0])*fw; side=ss(.045,.075,abs(p[0])); g=g*(1-side)+np.array([0,-1.,.45])*side; g-=nn*(g@nn); return g/np.linalg.norm(g)
E1,E2=V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]; ar=np.linalg.norm(np.cross(E1,E2),axis=1)/2
def sample(k):
    i=rng.choice(len(T),k,p=ar/ar.sum()); a=rng.random((k,2)); s_=np.sqrt(a[:,0]); w=np.c_[1-s_,s_*(1-a[:,1]),s_*a[:,1]]; p=(V[T[i]]*w[...,None]).sum(1); nn=(N[T[i]]*w[...,None]).sum(1); u=(uc[i]*w[...,None]).sum(1); dd=dens[np.clip(u[:,1]*Z,0,Z-1).astype(int),np.clip(u[:,0]*Z,0,Z-1).astype(int)]; return p,nn/np.linalg.norm(nn,axis=1)[:,None],dd
p,nn,dd=sample(90000); ok=(dd>.45)&(p[:,1]>earT+.026)&~((p[:,2]>cen[2]+.03)&(p[:,1]<brow+.004)); p,nn,dd=p[ok],nn[ok],dd[ok]
# even spread
from scipy.spatial import cKDTree
def thin(p,rad): t=cKDTree(p); alive=np.ones(len(p),bool); [alive.__setitem__([j for j in t.query_ball_point(p[i],rad) if j>i],False) for i in range(len(p)) if alive[i]]; return alive
high=ss(earT+.018,earT+.088,p[:,1]); L_=.0055+.0165*high+.004*ss(.05,.085,p[:,2]-cen[2]); al=thin(p,.0044); p,nn,dd,high,L_=p[al],nn[al],dd[al],high[al],L_[al]; keep=(high>.02)&(rng.random(len(p))<.35+high*3); p,nn,dd,high,L_=[a[keep] for a in(p,nn,dd,high,L_)]; print('tufts',len(p))
hP=[];hN=[];hU=[];hT=[];hC=[]; SEG=3
order=np.arange(len(p)); clump=cKDTree(p); lean=cv2.GaussianBlur(rng.normal(size=(1,4096)).astype(np.float32),(0,0),1)[0]
cl=p[thin(p,.017)]; ck=cKDTree(cl); cj=rng.normal(size=(len(cl),3))
for i in order:
    fl=flow(p[i],nn[i]); sd=np.cross(nn[i],fl); ln=L_[i]*rng.uniform(.8,1.15); j=ck.query(p[i])[1]; fr=ss(.055,.09,p[i][2]-cen[2])*high[i]; ang=cj[j][0]*.38+rng.normal()*.18; fl=fl*np.cos(ang)+sd*np.sin(ang); sd=np.cross(nn[i],fl); lift=(.46+.15*cj[j][1]+.10*rng.normal())*(.25+.75*high[i])*(1-.35*fr); w=rng.uniform(.0062,.0098)*(.6+.4*high[i]); roll=rng.normal()*.35; sr=sd*np.cos(roll)+nn[i]*np.sin(roll); v0=rng.integers(0,8); b=len(hP); q=p[i]+nn[i]*(.0026*high[i]-.0010); dr=fl*np.cos(lift)+nn[i]*np.sin(lift); st=ln/SEG; hgt=0
    for s in range(SEG+1):
        t=s/SEG; wd=w*(1-.25*t); 
        for e in(-1,1): x=q+sr*e*wd/2; hP.append(x); g=(x-cen); g/=np.linalg.norm(g); m_=nn[i]*.45+g*.45+dr*.22; hN.append(m_/np.linalg.norm(m_)); hU.append([(v0+.5+e*.46)/8,.02+.70*(1-t)*1.0 if False else .72-.70*t]); c_=.40+.60*t; hC.append([c_,c_,c_])
        q=q+dr*st; dr=dr*1.0+fl*.10-nn[i]*(.26+.10*fr)*1.0-np.array([0,.10,0])*fr; dr/=np.linalg.norm(dr)
        c0=bv.find_nearest(q.tolist()); dd_=(q-np.array(c0[0]))@np.array(c0[1])
        if dd_<.0025: q=q+np.array(c0[1])*(.0025-dd_)
    for s in range(SEG): a=b+2*s; hT+=[[a,a+1,a+3],[a,a+3,a+2]]
# ---- padded cap below the tufts
dv=np.zeros(len(V)); nv=np.zeros(len(V)); samp=dens; 
for t_,u_ in zip(T,uc):
    for k_ in range(3): dv[t_[k_]]+=samp[int(min(u_[k_][1]*Z,Z-1)),int(min(u_[k_][0]*Z,Z-1))]; nv[t_[k_]]+=1
dv=np.where(nv>0,dv/np.maximum(nv,1),0); hv_=ss(earT+.022,earT+.060,V[:,1])*np.where((V[:,2]>cen[2]+.03)&(V[:,1]<brow+.004),0,1); cap=dv*hv_; ok=(cap[T].min(1)>.35); ct=T[ok]; u_,inv=np.unique(ct,return_inverse=True); ct=inv.reshape(-1,3); cp=V[u_]+N[u_]*(.0004+.0032*ss(.45,1.,cap[u_]))[:,None]; b=len(hP); hP+=cp.tolist(); hN+=N[u_].tolist(); hU+=np.c_[.02+(cp[:,0]*3.1)%.9*.9,np.full(len(cp),.735)+.0*cp[:,0]].tolist(); hC+=[[.42]*3]*len(cp); hT+=(ct+b).tolist()
# ---- upper lashes
for s_ in('','R'):
    a,b_=V[L['ei'+s_]],V[L['eo'+s_]]; m_=V[L['lu'+s_]]; b=len(hP); ts=np.linspace(.06,1.02,11); 
    for t in ts: base=(1-t)*a+t*b_; k_=4*t*(1-t); base=base+(m_-(a+b_)/2)*k_*.98; out=np.array([(t-.45)*.9*(1 if s_=='' else -1),.18,1.]); out/=np.linalg.norm(out); ln=.0065*(.55+.45*k_+.25*t); hP.append(base+[0,-.0004,.0002]); hP.append(base+out*ln+[0,.0022*k_,0]); hN+=[[0,.3,.95]]*2; hU+=[[t*.98,.985],[t*.98,.87]]; hC+=[[.5]*3]*2
    for s in range(len(ts)-1): q=b+2*s; hT+=[[q,q+2,q+3],[q,q+3,q+1]]
hP=np.array(hP); hN=np.array(hN); hU=np.array(hU); hT=np.array(hT); w=np.zeros((len(hP),A.shape[1])); w[:,names.index('Head')]=1; nl=len(hP)-44; ev=[i for i,x in enumerate(names) if 'EyeBlinkTop' in x]; print('lids',[names[i] for i in ev])
for k_ in range(2):
    s_='L' if k_==0 else 'R'; q=slice(nl+22*k_,nl+22*k_+22); g=[i for i in ev if ('_'+s_+'Eye' in names[i]) or ('_'+s_ in names[i])]; (ww,),_=nearest(hP[q],V,FB,A); w[q]=ww
w/=w.sum(1)[:,None]; J,W=top4(w); np.savez(S+'out/part_hair.npz',P=hP,N=hN,T4=np.tile([1.,0,0,1],(len(hP),1)),UV=hU,T=hT,J=J,W=W,C=np.array(hC)); print('hair',len(hP),len(hT))
# ---- the picture of the strands, 1024x1024: eight tufts, a plain strip, lashes
H=1024; rgb=np.full((H*2,H*2,3),.035,np.float32); al=np.zeros((H*2,H*2),np.float32); Q=H*2; yb,yt=int(.72*Q),int(.02*Q)
for k in range(8):
    x0=(k+.5)*Q/8; W_=Q/8*.92; ns=62; tip=rng.normal(size=5)*W_*.10; lay=[]
    for s in range(ns):
        a=rng.uniform(-.48,.48)*W_; e=a*.35+tip[rng.integers(0,5)]*.9+rng.normal()*W_*.05; tl=rng.uniform(.70,1.0); y=np.linspace(yb+20,yb-(yb-yt)*tl,26); t=np.linspace(0,1,26); x=x0+a*(1-t)+e*t+np.sin(t*np.pi)*rng.normal()*W_*.06; g=np.clip(rng.normal(.050,.018),.02,.11); th0=rng.uniform(5.,9.)
        for i in range(25): th=max(1,int(round(th0*(1-t[i]**1.6)+1.2))); p0=(int(x[i]),int(y[i])); p1=(int(x[i+1]),int(y[i+1])); cv2.line(al,p0,p1,1.,th,cv2.LINE_AA); gg=g*(.7+.6*t[i]); cv2.line(rgb,p0,p1,(gg*.93,gg*.95,gg*1.03),th,cv2.LINE_AA)
y0,y1=int(.725*Q),int(.80*Q); al[y0:y1]=1; rgb[y0:y1]=.032+.018*cv2.GaussianBlur(rng.normal(size=(y1-y0,Q)).astype(np.float32),(0,0),2,sigmaY=9)[...,None]*2
for s in range(120):
    x=rng.uniform(.0,1)*Q; ln=rng.uniform(.06,.115)*Q; dx=(x/Q-.45)*60+rng.normal()*14; y=.988*Q
    for i in range(8): t=i/8; cv2.line(al,(int(x+dx*t**1.5),int(y-ln*t)),(int(x+dx*((i+1)/8)**1.5),int(y-ln*(i+1)/8)),1.,max(1,int(6*(1-t)+1)),cv2.LINE_AA)
al[int(.982*Q):]=1; rgb[int(.80*Q)+8:]=.02; al=cv2.resize(al,(H,H),interpolation=cv2.INTER_AREA); rgb=cv2.resize(rgb,(H,H),interpolation=cv2.INTER_AREA); out=np.dstack([np.clip(rgb,0,1)**(1/1.0),np.clip(al*1.05,0,1)]); srgb=np.dstack([np.clip(rgb*3.0,0,1),out[...,3]]); cv2.imwrite(S+'out/hair.png',(srgb*255).astype(np.uint8))
