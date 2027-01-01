# skel.py: the game's skeleton (same bones, same axes as the motion library's own man) fitted to our body; the leg lengths are the library's -> out/rig.npz
import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from human import *; from rig import *
K=1.66/1.5846; SOLE=.025; u=lambda v:v/np.linalg.norm(v); ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
d=dict(np.load(S+'out/body.npz')); V,F=d['V'],d['F']; Q=json.load(open(S+'out/joints.json'))['J']; MH={k:np.array(v) for k,v in Q.items()}
W0=json.load(open(M+'rigs/standard/weights.mixamo.json'))['weights']; W={}
for k,v in W0.items(): a=np.zeros(len(V)); q=np.array(v); a[q[:,0].astype(int)]=q[:,1]; W[k.split(':')[1]]=a
ts=np.maximum(sum(W.values()),1e-6); W={k:a/ts for k,a in W.items()}
# --- the clothes helpers have no weights of their own: not needed
arm=sum(W[s+n] for s in('Left','Right') for n in W0 and ['Arm','ForeArm','Hand']+[f'Hand{f}{i}' for f in('Thumb','Index','Middle','Ring','Pinky') for i in(1,2,3)])+.5*(W['LeftShoulder']+W['RightShoulder']); arm=np.clip(arm,0,1)
kn=np.array([[0,0],[.076,.005],[.30,-.012],[.53,-.031],[.75,-.033],[.88,-.033],[.98,-.034],[1.10,-.032],[1.22,-.022],[1.33,-.010],[1.42,0],[2,0]])
from scipy.interpolate import PchipInterpolator as PC; dy=PC(kn[:,0],kn[:,1]); V=V.copy(); V[:,1]+=dy(V[:,1])*(1-arm)+SOLE
for k in MH: MH[k][1]+=(0 if any(t in k for t in('Arm','Hand','Shoulder')) else dy(MH[k][1]))+SOLE
# --- the library's man standing (its binding pose), metres, Y up
B={k:v for k,v in np.load(S+'out/rbbind.npz').items()}; o,_,_=load('rb_m07'); C=np.array([[1,0,0],[0,0,1],[0,-1,0.]]); RB={k:(C@(v[:3,:3]/np.linalg.norm(v[:3,:3],axis=0)),C@v[:3,3]*.01*K) for k,v in B.items()}; par={k:o[k]['par'] for k in o}; oh,gh,_=load('qahramon'); order=list(oh)
print('library: hips',RB['Hips'][1].round(3),'neck',RB['Neck'][1].round(3),'head',RB['Head'][1].round(3))
P={};R={}
def swing(a,b): a,b=u(a),u(b); v=np.cross(a,b); c=a@b; k=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+k+k@k/(1+c)
def frame(x,z): x=u(x); z=u(z-x*(z@x)); return np.stack([x,np.cross(z,x),z],1)
def rel(k,p): return RB[p][0].T@RB[k][0]
for k in('Hips','Spine','Spine1','Spine2','Neck','Head'): R[k],P[k]=RB[k]
for s,sg in(('Left',1),('Right',-1)):
    T=lambda n:RB[s+n]; L=lambda a,b:np.linalg.norm(T(a)[1]-T(b)[1])
    knee,ank=MH[s+'Leg'],MH[s+'Foot']; hip0=MH[s+'UpLeg']*[.88,1,1]; hip=knee+u(hip0-knee)*L('UpLeg','Leg'); ank=knee+u(ank-knee)*L('Leg','Foot'); print(s,'hip',hip.round(3),'knee',knee.round(3),'ankle',ank.round(3),'was',MH[s+'Foot'].round(3))
    zk=np.array([-1,0,.05*sg]); P[s+'UpLeg'],P[s+'Leg'],P[s+'Foot']=hip,knee,ank; R[s+'UpLeg']=frame(knee-hip,zk); R[s+'Leg']=frame(ank-knee,zk)
    fd=MH[s+'ToeBase']-MH[s+'Foot']; fd[1]=0; fr=T('ToeBase')[1]-T('Foot')[1]; fr[1]=0; a=np.arctan2(fd[0],fd[2])-np.arctan2(fr[0],fr[2]); ry=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]); print(s,'foot turned',np.degrees(a).round(1)); R[s+'Foot']=ry@T('Foot')[0]; P[s+'ToeBase']=ank+ry@(T('ToeBase')[1]-T('Foot')[1]); R[s+'ToeBase']=ry@T('ToeBase')[0]; print('  toe',P[s+'ToeBase'].round(3),'mesh',MH[s+'ToeBase'].round(3))
    P[s+'Shoulder']=T('Shoulder')[1]*[.8,1,1]+[0,.004,.004]; A,E,H=MH[s+'Arm'],MH[s+'ForeArm'],MH[s+'Hand']; P[s+'Arm'],P[s+'ForeArm'],P[s+'Hand']=A,E,H; R[s+'Shoulder']=swing(T('Shoulder')[0][:,0],A-P[s+'Shoulder'])@T('Shoulder')[0]
    h=u(np.cross(E-A,H-E)); print(s,'elbow bend',np.degrees(np.arccos(u(E-A)@u(H-E))).round(1),'arm',np.linalg.norm(E-A).round(3),np.linalg.norm(H-E).round(3)); R[s+'Arm']=frame(E-A,-h); R[s+'ForeArm']=frame(H-E,-h)
    m1=MH[s+'HandMiddle1']; x=u(m1-H); ac=MH[s+'HandIndex1']-MH[s+'HandPinky1']; ac=u(ac-x*(ac@x)); rh=T('Hand')[0]; ar=rh.T@(T('HandIndex1')[1]-T('HandPinky1')[1]); th=np.arctan2(ar[2],ar[1]); y0=ac; z0=np.cross(x,y0); y=np.cos(-th)*y0+np.sin(-th)*z0; R[s+'Hand']=np.stack([x,y,np.cross(x,y)],1); print(s,'across in the hand',(R[s+'Hand'].T@ac).round(2),'library',(ar/np.linalg.norm(ar)).round(2))
    for f in('Thumb','Index','Middle','Ring','Pinky'):
        pj=[MH[s+f'Hand{f}{i}'] for i in(1,2,3)]; tip=np.array(json.load(open(S+'out/joints.json'))['T'][s+f'Hand{f}3'])+[0,SOLE,0]; pj.append(tip); pr=s+'Hand'
        for i in range(3): n=s+f'Hand{f}{i+1}'; P[n]=pj[i]; r=R[pr]@rel(n,pr); R[n]=swing(r[:,0],pj[i+1]-pj[i])@r; pr=n
        P[s+f'Hand{f}_tip']=tip
        if s=='Left': g=u(np.cross(pj[1]-pj[0],pj[2]-pj[1])); print('  ',f,'natural bend',np.degrees(np.arccos(np.clip(u(pj[1]-pj[0])@u(pj[2]-pj[1]),-1,1))).round(1),np.degrees(np.arccos(np.clip(u(pj[2]-pj[1])@u(pj[3]-pj[2]),-1,1))).round(1),'its hinge in our axes',(R[s+f'Hand{f}2'].T@g).round(2),'len',[round(float(np.linalg.norm(pj[i+1]-pj[i])*1000)) for i in range(3)])
    for i,t in((('ForeArmTwist',.5)),('ForeArmTwist2',.97)): P[s+i]=E+(H-E)*t; R[s+i]=R[s+'ForeArm']
    P[s+'ArmTwist']=A; R[s+'ArmTwist']=R[s+'Arm']
    e=V[np.unique(F[d['G_helper_l_eye' if s=='Left' else 'G_helper_r_eye']])].mean(0); P[s+'Eye']=e; R[s+'Eye']=RB[s+'Eye'][0]
par.update({s+a:s+b for s in('Left','Right') for a,b in(('ForeArmTwist','ForeArm'),('ForeArmTwist2','ForeArm'),('ArmTwist','Arm'))})
# face: the library's bones moved with the eyes and the jaw of our head
lm={k:V[i] for k,i in json.load(open(S+'out/lm.json')).items()}; sh=(P['LeftEye']+P['RightEye'])/2-(RB['LeftEye'][1]+RB['RightEye'][1])/2
for k in RB:
    if k not in P: P[k]=RB[k][1]+sh; R[k]=RB[k][0]
P['Jaw']=np.array([0,lm['ear_f'][1]-.004,lm['ear_f'][2]-.006]); 
for a,s in(('L',''),('R','R')):
    for t,l in(('Top','lu'),('Bottom','ll')): P[f'Bip01_{a}EyeBlink{t}']=P[('Left' if a=='L' else 'Right')+'Eye'].copy(); R[f'Bip01_{a}EyeBlink{t}']=np.stack([np.array([0,0,1.]),np.array([1.,0,0]),np.array([0,1.,0])],1)
for k in order:
    if k not in P: P[k]=oh[k]['p']*[1,1.047,1.047]; R[k]=oh[k]['r']; par[k]=oh[k]['par']
for k,v in {'Kokrak_L':(.085,1.40,.10),'Kokrak_R':(-.085,1.40,.10),'Mayka_Old':(0,1.13,.10),'Mayka_Orqa':(0,1.13,-.10),'Qorin':(0,1.13,.08),'Zanjir_1':(0,1.52,.07)}.items(): P[k]=np.array(v)
names=[]
def add(k):
    if k in names or k not in P: return
    if par.get(k) in P: add(par[k])
    names.append(k)
for k in order+[s+n for s in('Left','Right') for n in('ArmTwist','ForeArmTwist2')]: add(k)
par={k:(par[k] if par.get(k) in names else None) for k in names}; print(len(names),'bones; roots',[k for k in names if par[k] is None])
# ---- weights
n=len(V); w={k:np.zeros(n) for k in names}
for k in W:
    if k not in('Hips','Spine','Spine1','Spine2'): w[k]=W[k].copy()
t=W['Hips']+W['Spine']+W['Spine1']+W['Spine2']; y=V[:,1]; a1=ss(P['Spine'][1]-.05,P['Spine'][1]+.05,y); a2=ss(P['Spine1'][1]-.065,P['Spine1'][1]+.065,y); a3=ss(P['Spine2'][1]-.075,P['Spine2'][1]+.075,y); w['Hips']=t*(1-a1); w['Spine']=t*a1*(1-a2); w['Spine1']=t*a2*(1-a3); w['Spine2']=t*a3
for s in('Left','Right'):
    E,H,A=P[s+'ForeArm'],P[s+'Hand'],P[s+'Arm']; q=(V-E)@u(H-E)/np.linalg.norm(H-E); f=w[s+'ForeArm']+0; c=ss(.02,.55,q); c2=ss(.55,.95,q); w[s+'ForeArm']=f*(1-c); w[s+'ForeArmTwist']=f*c*(1-c2); w[s+'ForeArmTwist2']=f*c*c2
    q=(V-A)@u(E-A)/np.linalg.norm(E-A); f=w[s+'Arm']+0; c=1-ss(.10,.72,q); w[s+'Arm']=f*(1-c); w[s+'ArmTwist']=f*c
# jaw, lids, eyes
x=V[:,0]; z=V[:,2]; hd=w['Head']+0; lip=lm['lm'][1]; ax=P['Jaw']; md=np.zeros(n)
bb_=np.unique(F[d['G_body']]); mcx=abs(lm['mc'][0]); xs=[];ys=[]   # the slit between the lips, found as the widest gap across it
for x0 in np.linspace(0,mcx*.86,9):
    g=bb_[(np.abs(np.abs(x[bb_])-x0)<.0022)&(np.abs(y[bb_]-lip)<.006)&(z[bb_]>lm['mc'][2]-.002)]; q=np.sort(y[g]); 
    if len(q)<3: continue
    k_=np.argmax(np.diff(q)*np.exp(-(((q[1:]+q[:-1])/2-lip)/.003)**2)); xs.append(x0); ys.append((q[k_]+q[k_+1])/2)
xs.append(mcx); ys.append(lm['mc'][1]); print('slit',np.round(np.array(ys)-lip,4)); yl=np.interp(np.abs(x),xs,ys); out_=np.abs(x)>mcx*.97; bk=np.clip((lm['mc'][2]-z)/(lm['mc'][2]-ax[2]),0,1)*(np.abs(x)>.02); yl=yl*(1-bk)+bk*ax[1]
nv=np.zeros_like(V); bf_=F[d['G_body']]; fn_=np.cross(V[bf_[:,2]]-V[bf_[:,0]],V[bf_[:,3]]-V[bf_[:,1]])
for c_ in range(4): np.add.at(nv,bf_[:,c_],fn_)
nv/=np.maximum(np.linalg.norm(nv,axis=1),1e-12)[:,None]; ylin=np.interp(np.abs(x),[0,mcx],[lip+.0002,lm['mc'][1]]); yl=ylin*(1-bk)+bk*ax[1]
hard=np.where(np.abs(y-yl)<.0028,np.where(nv[:,1]>0,1.,0.),np.where(yl>y,1.,0.)); soft=ss(-.004,.012,yl-y); far=ss(mcx*.9,mcx*1.35,np.abs(x)); md=(hard*(1-far)+soft*far)*ss(ax[2]-.005,ax[2]+.035,z)*ss(lm['ment'][1]-.055,lm['ment'][1]-.012,y); corner=np.exp(-((np.hypot(np.abs(x)-mcx,y-lm['mc'][1]))/.0055)**2); md=md*(1-corner)+.5*corner*ss(ax[2]-.005,ax[2]+.03,z); w['Jaw']=hd*md
bl={}
for a,s in(('L','Left'),('R','Right')):
    e=P[s+'Eye']; r=V-e; dd=np.hypot(r[:,0]/.0185,r[:,1]/.0125); fr=(z>e[2])*(1-ss(.62,1.25,dd))
    up=fr*ss(-.0012,.0012,r[:,1]-0*x); lo=fr-up; w[f'Bip01_{a}EyeBlinkTop']=hd*(1-md)*up; w[f'Bip01_{a}EyeBlinkBottom']=hd*(1-md)*lo
    g=np.unique(F[d['G_helper_l_eye' if a=='L' else 'G_helper_r_eye']])
    for k in w: w[k][g]=0
    w[s+'Eye'][g]=1
w['Head']=hd*(1-md)-sum(w[f'Bip01_{a}EyeBlink{t}'] for a in 'LR' for t in('Top','Bottom')); w['Head']=np.clip(w['Head'],0,1)
A=np.stack([w[k] for k in names],1); A[A<.004]=0; b=np.unique(F[d['G_body']]); s_=A.sum(1); print('body vertices without weight',int((s_[b]<.5).sum())); A/=np.maximum(s_,1e-6)[:,None]
G=np.zeros((len(names),4,4)); 
for i,k in enumerate(names): G[i,:3,:3]=R[k]; G[i,:3,3]=P[k]; G[i,3,3]=1
np.savez(S+'out/rig.npz',V=V,names=names,par=[names.index(par[k]) if par[k] else -1 for k in names],G=G,W=A.astype(np.float32)); json.dump({k:list(map(float,P[k])) for k in P},open(S+'out/P.json','w'))
