import sys, json, numpy as np
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from retarget import *
D=os.environ.get('HDM05_DIR', 'HDM05_cut_amc').rstrip('/')+'/'
LOC={b:(np.array(SK[b]['o']),q2m(SK[b]['q'])) for b in SK}
NAMES={v['i']:k for k,v in SK.items()}
def tfk(L, hp, want=('LeftFoot','RightFoot','LeftToeBase','RightToeBase','Hips','Head','LeftHand','RightHand')):
    """target FK in skeleton space from local rots L (list in BONES order) and hips position"""
    G={}
    Lm={b:L[i] for i,b in enumerate(BONES)}
    def g(b):
        if b in G: return G[b]
        p=SK[b]['p']
        R_=Lm.get(b, LOC[b][1]); o=LOC[b][0] if b!='Hips' else hp
        if p<0: G[b]=(R_, o.copy())
        else:
            pr,po=g(NAMES[p]); G[b]=(pr@R_, po+pr@o)
        return G[b]
    return {b:g(b)[1] for b in want}
def leglen_src(B): return (B['lfemur']['len']+B['ltibia']['len'])*5.64
LEG_T=np.linalg.norm(np.array(SK['LeftUpLeg']['go'])-np.array(SK['LeftLeg']['go']))+np.linalg.norm(np.array(SK['LeftLeg']['go'])-np.array(SK['LeftFoot']['go']))
def smooth(x, s=1.2):
    from scipy.ndimage import gaussian_filter1d
    return gaussian_filter1d(x, s, axis=0, mode='nearest')
def clip(actor, cls, idx, f0=0, f1=None, step=4):
    asf=D+f'HDM_{actor}.asf'; rt=Retarget(asf)
    import glob
    p=sorted(glob.glob(D+f'{cls}/HDM_{actor}_{cls}_{idx:03d}_120.amc'))[0]
    F=load_amc(p)[f0:f1]
    sc=LEG_T/leglen_src(rt.B)*5.64   # cm per source unit on the target
    Qs=[]; R0=[]
    for fr in F:
        L,G,root,E=rt.frame(fr)
        Qs.append([Rot.from_matrix(m).as_quat() for m in L]); R0.append(root)
    Qs=np.array(Qs); R0=np.array(R0)*sc
    # hemisphere-continuous quats, smoothed at 120 fps, then sampled to 30 fps
    for f in range(1,len(Qs)):
        s=np.sign(np.sum(Qs[f]*Qs[f-1],-1)); Qs[f]*=s[:,None]
    Qs=smooth(Qs,1.5); Qs/=np.linalg.norm(Qs,axis=-1,keepdims=True); R0=smooth(R0,1.5)
    Qs=Qs[::step]; R0=R0[::step]
    return Qs.astype(np.float32), R0, rt
if __name__=='__main__':
    Q,R0,rt=clip('bd','sitDownChair',1)
    print(Q.shape, R0[0], R0[-1])
    for f in [0,len(Q)-1]:
        P=tfk([Rot.from_quat(q).as_matrix() for q in Q[f]], R0[f]-R0[0])
        print({k:v.round(1) for k,v in P.items()})
REST_TOE=SK['LeftToeBase']['go'][2]
def heading(q_hips):
    f=Rot.from_quat(q_hips).as_matrix()@q2m(SK['Hips']['q']).T@np.array([1.,0,0])
    return np.arctan2(f[1],f[0])
def norm_clip(Q,R0,ref=0,h_from=None,floor_frames=None):
    """face +X at frame ref (or the mean heading over h_from frames), hips over the origin at ref, feet on the floor"""
    hs=[heading(Q[f,0]) for f in (h_from or [ref])]
    h=np.arctan2(np.mean(np.sin(hs)),np.mean(np.cos(hs)))
    Rz=Rot.from_rotvec([0,0,-h])
    Q=Q.copy(); Q[:,0]=(Rz*Rot.from_quat(Q[:,0])).as_quat()
    HP=Rz.apply(R0-R0[ref])
    ff=floor_frames if floor_frames is not None else [ref]
    low=min(min(tfk([Rot.from_quat(q).as_matrix() for q in Q[f]],HP[f])[k][2] for k in ('LeftToeBase','RightToeBase')) for f in ff)
    HP[:,2]+=REST_TOE-low
    return Q.astype(np.float32),HP.astype(np.float32)
def save(path, clips):
    """clips: list of (name, Q, HP, extra) -> one file in the act.dat layout"""
    Qa=np.concatenate([c[1] for c in clips]); Ha=np.concatenate([c[2] for c in clips])
    meta={'n':int(len(Qa)),'bones':BONES,'fps':30,'clips':{}, 'src':'HDM05 (CC BY-SA 3.0)'}
    a=0
    for name,Q,HP,ex in clips:
        meta['clips'][name]=dict(a=a,b=a+len(Q),**ex); a+=len(Q)
    open(path+'.f32.dat','wb').write(Qa.astype(np.float32).tobytes()+Ha.astype(np.float32).tobytes())
    json.dump(meta,open(path+'.meta.dat','w'))
    return meta
