# shape.py: the body in its binding pose (metres, feet at 0), the skeleton of the game with this body's joints, the weights -> out/shape.npz
import sys; sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/hum/py'); from human import *; import struct; from scipy.interpolate import RBFInterpolator; from scipy.spatial import cKDTree
mix={'macrodetails/caucasian-male-young':.8,'macrodetails/asian-male-young':.2,'macrodetails/universal-male-young-maxmuscle-averageweight':.62,'macrodetails/universal-male-young-maxmuscle-maxweight':.30,'macrodetails/universal-male-young-averagemuscle-averageweight':.08,'macrodetails/proportions/male-young-maxmuscle-averageweight-idealproportions':0.0,
 'arms/l-upperarm-muscle-incr':.75,'arms/r-upperarm-muscle-incr':.75,'arms/l-upperarm-shoulder-muscle-incr':.55,'arms/r-upperarm-shoulder-muscle-incr':.55,'arms/l-lowerarm-muscle-incr':.6,'arms/r-lowerarm-muscle-incr':.6}
mix.update({'torso/torso-muscle-pectoral-incr':.35,'torso/torso-muscle-dorsi-incr':.35,'torso/torso-vshape-incr':.3,'head/head-square':.22,'neck/neck-scale-horiz-incr':.7,'neck/neck-scale-depth-incr':.45,'torso/measure-waist-circ-decr':.25,'mouth/mouth-lowerlip-volume-incr':.35,'mouth/mouth-upperlip-volume-incr':.35,'mouth/mouth-lowerlip-height-incr':.2,'mouth/mouth-upperlip-height-incr':.25,'ears/l-ear-wing-decr':.35,'ears/r-ear-wing-decr':.35,'ears/l-ear-scale-decr':.3,'ears/r-ear-scale-decr':.3})
V,UV,F,FT,G=man(mix); V=V*.1; body=G['body']; bv=np.unique(F[body])
LM={'eo':(.0428,.7954),'ei':(.0166,.7934),'lu':(.0314,.7995),'ll':(.0314,.7920),'eye':(.031,.7955),'sel':(0,.797),'tip':(0,.7605),'sub':(0,.7475),'wing':(.0166,.7556),'mc':(.023,.7250),'lt':(0,.7345),'lm':(0,.7268),'lb':(0,.7185),'chin':(0,.698),'ment':(0,.6865),'bi':(.012,.812),'bt':(.037,.8175),'fore':(0,.845),'tem':(.052,.83),'cheek':(.048,.765),'jaw':(.045,.705)}
IDX={}
for k_,(x_,y_) in LM.items():
    for sg in ((1,-1) if x_ else (1,)):
        d_=np.hypot(V[bv,0]-sg*x_,V[bv,1]-y_); zm_=V[bv,2][d_<.007].max(); d_+=np.where(V[bv,2]<zm_-.008,9,0); IDX[k_+('R' if sg<0 else '')]=int(bv[d_.argmin()])
print({k:V[i].round(4).tolist() for k,i in IDX.items() if not k.endswith('R')})
for k_,q_ in {'wing':(.0170,.7550,.1489),'ear_t':(.082,.803,.048),'ear_b':(.074,.752,.056),'ear_f':(.075,.772,.0586),'ear_k':(.088,.785,.035)}.items():
    for sg in (1,-1): IDX[k_+('R' if sg<0 else '')]=int(bv[np.linalg.norm(V[bv]-np.array(q_)*[sg,1,1],axis=1).argmin()])
# ---- the head: a few centimetres here and there after the measured face
E=(V[np.unique(F[G['helper-l-eye']])].mean(0)+V[np.unique(F[G['helper-r-eye']])].mean(0)*[-1,1,1])/2; print('eye',E.round(4))
c=[(( 0,.759,None),(0,.002,.000)),((0,.747,None),(0,.0045,.000)),((.0165,.755,None),(.0012,.0035,0)),((.023,.7246,None),(.0045,.003,-.001)),((0,.7268,None),(0,.0045,0)),((0,.734,None),(0,.0025,0)),((0,.716,None),(0,.003,.001)),((0,.702,None),(0,-.001,.003)),((0,.686,None),(0,-.003,.002)),
   ((.043,.796,None),(.0005,-.0012,0)),((.0173,.7936,None),(0,.0006,0)),((.031,.800,None),(0,-.0012,0)),((.031,.792,None),(0,-.0002,0)),((0,.80,None),(0,0,0)),((.02,.815,None),(0,-.002,.0015)),((.04,.815,None),(0,-.002,.001)),((0,.86,None),(0,0,0)),((.05,.86,None),(0,0,0)),((0,.89,None),(0,0,0)),
   ((.056,.715,None),(.0035,0,.001)),((.05,.70,None),(.004,-.001,.001)),((.065,.76,None),(.001,0,0)),((.03,.688,None),(.002,-.002,.002))]
P=[];Dl=[]; head=bv[V[bv,1]>.62]; hv=V[head]
def front(x,y): d=np.hypot(hv[:,0]-x,hv[:,1]-y); i=np.argsort(d)[:14]; i=i[hv[i,2]>hv[i,2].max()-.03]; w=1/(d[i]+1e-4); return (hv[i,2]*w).sum()/w.sum()
for (x,y,z),d in c:
    z=front(x,y); P.append((x,y,z)); Dl.append(d)
    if x: P.append((-x,y,z)); Dl.append((-d[0],d[1],d[2]))
for p in [(0,.905,.02),(0,.80,-.09),(.075,.80,.02),(-.075,.80,.02),(0,.62,.0),(.06,.62,.0),(-.06,.62,.0),(0,.64,.06),(.08,.76,.0),(-.08,.76,.0),(.05,.65,-.03),(-.05,.65,-.03),(0,.66,-.08)]: P.append(p); Dl.append((0,0,0))
r=RBFInterpolator(np.array(P),np.array(Dl),kernel='thin_plate_spline',smoothing=1e-7); top=V[:,1]>.60; k=np.clip((V[top,1]-.60)/.06,0,1)[:,None]; near=np.zeros(len(V),bool); near[bv]=1
allh=np.unique(np.concatenate([F[G[g]].ravel() for g in G if g.startswith('helper') or g=='body' or 'eye' in g or 'mouth' in g or 'head' in g or 'neck' in g])); m=np.zeros(len(V),bool); m[allh]=1; m&=top; V[m]+=r(V[m])*np.clip((V[m,1]-.60)/.06,0,1)[:,None]
# a stronger neck
nk=(V[:,1]>.585)&(V[:,1]<.72); w=np.exp(-((V[:,1]-.645)/.035)**2)*(V[:,2]<.075); V[:,0]*=1+.07*w; V[:,2]=np.where(nk,V[:,2]-.02+0,V[:,2]) if False else V[:,2]
# ---- size: from the ball of the foot to the skull's base as the game expects a man of 1.87 m to have
y0=V[bv,1].min(); V[:,1]-=y0; 
R=json.load(open(M+'rigs/standard/rig.mixamo.json')); R=R.get('bones',R)
def jp(e):
    if e['strategy']=='CUBE': return joint(V,F,G,e['cube_name'])
    if e['strategy']=='VERTEX': return V[e['vertex_index']]
    if e['strategy']=='MEAN': return V[e['vertex_indices']].mean(0)
    raise Exception(e)
J={n.split(':')[1]:jp(b['head']) for n,b in R.items()}; Tl={n.split(':')[1]:jp(b['tail']) for n,b in R.items()}
s=1.835/np.ptp(V[bv,1]); print('scale',s,'height',np.ptp(V[bv,1])*s); V*=s; J={k:v*s for k,v in J.items()}; Tl={k:v*s for k,v in Tl.items()}
cz=J['Hips'][2]; V[:,2]-=cz; J={k:v-[0,0,cz] for k,v in J.items()}; Tl={k:v-[0,0,cz] for k,v in Tl.items()}
np.savez(S+'out/body.npz',V=V,UV=UV,F=F,FT=FT,**{'G_'+k.replace('-','_'):a for k,a in G.items()}); json.dump(IDX,open(S+'out/lm.json','w')); json.dump(dict(J={k:list(v) for k,v in J.items()},T={k:list(v) for k,v in Tl.items()}),open(S+'out/joints.json','w'))
for n in('Hips','Spine','Spine1','Spine2','Neck','Head','LeftShoulder','LeftArm','LeftForeArm','LeftHand','LeftHandMiddle1','LeftUpLeg','LeftLeg','LeftFoot','LeftToeBase'): print(n,J[n].round(3))
