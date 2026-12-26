import numpy as np, re
def R(ax, a):
    a=np.radians(a); c,s=np.cos(a),np.sin(a)
    if ax=='x': return np.array([[1,0,0],[0,c,-s],[0,s,c]])
    if ax=='y': return np.array([[c,0,s],[0,1,0],[-s,0,c]])
    return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def eul(order, angs):
    # matrix that applies rotations in 'order' sequence (first listed applied first): Rlast..Rfirst
    M=np.eye(3)
    for ax,a in zip(order,angs): M=R(ax.lower(),a)@M
    return M
def load_asf(p):
    txt=open(p,encoding='latin1').read()
    bones={}; hier={}
    bd=txt.split(':bonedata')[1].split(':hierarchy')[0]
    for blk in bd.split('begin')[1:]:
        b={}
        for line in blk.split('end')[0].splitlines():
            t=line.split()
            if not t: continue
            if t[0]=='name': b['name']=t[1]
            elif t[0]=='direction': b['dir']=np.array([float(x) for x in t[1:4]])
            elif t[0]=='length': b['len']=float(t[1])
            elif t[0]=='axis': b['axis']=[float(x) for x in t[1:4]]; b['aord']=t[4]
            elif t[0]=='dof': b['dof']=t[1:]
        b.setdefault('dof',[])
        bones[b['name']]=b
    hs=txt.split(':hierarchy')[1].split('begin')[1].split('end')[0]
    parent={}
    for line in hs.splitlines():
        t=line.split()
        if not t: continue
        for c in t[1:]: parent[c]=t[0]
    for n,b in bones.items():
        b['C']=eul(b['aord'],b['axis']); b['parent']=parent[n]
    return bones
def load_amc(p):
    frames=[]; cur=None
    for line in open(p,encoding='latin1'):
        t=line.split()
        if not t or t[0].startswith(('#',':')): continue
        if len(t)==1 and t[0].isdigit():
            cur={}; frames.append(cur); continue
        cur[t[0]]=[float(x) for x in t[1:]]
    return frames
def fk(bones, fr):
    """returns per-bone world delta matrix M (rest->current) and world start position of each bone, root pos"""
    M={}; P={}; E={}
    r=fr['root']
    M['root']=eul('XYZ',r[3:6])   # root axis 0 0 0, order RX RY RZ applied x then y then z
    P['root']=np.array(r[0:3]); E['root']=P['root']
    order=['root']; i=0
    kids={}
    for n,b in bones.items(): kids.setdefault(b['parent'],[]).append(n)
    q=['root']
    while q:
        p=q.pop(0)
        for c in kids.get(p,[]):
            b=bones[c]; ang=fr.get(c,[0]*len(b['dof']))
            L=eul([d[1] for d in b['dof']],ang) if b['dof'] else np.eye(3)
            M[c]=M[p]@b['C']@L@b['C'].T
            P[c]=E[p]; E[c]=P[c]+b['len']*(M[c]@b['dir'])
            q.append(c)
    return M,P,E
