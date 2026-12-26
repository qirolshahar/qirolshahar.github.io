import numpy as np, json, sys, os
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from amc import *
from scipy.spatial.transform import Rotation as Rot
SK=json.load(open(os.environ.get('HDM_SK', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sk.json'))))
BONES=['Hips','Spine','Spine1','Spine2','Neck','Head','LeftShoulder','LeftArm','LeftForeArm','LeftHand','LeftUpLeg','LeftLeg','LeftFoot','LeftToeBase','RightShoulder','RightArm','RightForeArm','RightHand','RightUpLeg','RightLeg','RightFoot','RightToeBase']
SRC={'Hips':'root','Spine':'lowerback','Spine1':'upperback','Spine2':'thorax','Neck':'lowerneck','Head':'head',
 'LeftShoulder':'lclavicle','LeftArm':'lhumerus','LeftForeArm':'lradius','LeftHand':'lhand',
 'LeftUpLeg':'lfemur','LeftLeg':'ltibia','LeftFoot':'lfoot','LeftToeBase':'ltoes'}
for k,v in list(SRC.items()):
    if k.startswith('Left'): SRC['Right'+k[4:]]='r'+v[1:]
CHILD={'Hips':'Spine','Spine':'Spine1','Spine1':'Spine2','Spine2':'Neck','Neck':'Head','LeftShoulder':'LeftArm','LeftArm':'LeftForeArm','LeftForeArm':'LeftHand','LeftHand':'LeftHandMiddle1','LeftUpLeg':'LeftLeg','LeftLeg':'LeftFoot','LeftFoot':'LeftToeBase'}
for k,v in list(CHILD.items()):
    if k.startswith('Left'): CHILD['Right'+k[4:]]='Right'+v[4:]
# source world (Y up, faces +Z, left +X) -> target skeleton space (Z up, faces +X, left +Y)
W=np.array([[0,0,1],[1,0,0],[0,1,0]],float)
def q2m(q): return Rot.from_quat(q).as_matrix()
def swing(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=np.dot(a,b)
    if np.linalg.norm(v)<1e-9: return np.eye(3)
    return Rot.from_rotvec(v/np.linalg.norm(v)*np.arccos(np.clip(c,-1,1))).as_matrix()
def tdir(b):
    if b in CHILD: return np.array(SK[CHILD[b]]['go'])-np.array(SK[b]['go'])
    if b=='Head': return np.array([0,0,1.])
    if b.endswith('ToeBase'): return np.array([1.,0,0])
    raise KeyError(b)
class Retarget:
    def __init__(s, asf):
        s.B=load_asf(asf)
        s.T={b:q2m(SK[b]['gq']) for b in BONES}
        s.par={b:next((k for k,v in SK.items() if v['i']==SK[b]['p']),None) for b in BONES}
        s.Sinv={}
        for b in BONES:
            sb=SRC[b]
            if sb=='root': s.Sinv[b]=np.eye(3); continue
            ds=W@s.B[sb]['dir']
            s.Sinv[b]=swing(ds,tdir(b)).T
    def frame(s, fr):
        M,P,E=fk(s.B,fr)
        G={}
        for b in BONES:
            Mw=W@M[SRC[b]]@W.T
            G[b]=Mw@s.Sinv[b]@s.T[b]
        L=[]
        for b in BONES:
            p=s.par[b]
            Lb=G[b] if p is None else G[p].T@G[b]
            L.append(Lb)
        root=W@P['root']
        return L,G,root,{k:W@v for k,v in E.items()}
