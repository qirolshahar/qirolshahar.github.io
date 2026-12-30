# the bridge's own frame: x across (east +), y along (north +), h over the river's zero (-66)
import sys,math,numpy as np; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import glb
DB=np.array([180,700])/math.hypot(180,700); NB=np.array([DB[1],-DB[0]]); O=np.array([(67.01045-66.966)*85707.86-342.8,-6769.3-((39.653-39.70178)*110990+52.)])
def to_bf(p):   # node coordinates (x, y, z) -> x, y, h
    d=np.stack([p[:,0],-p[:,2]],1)-O; return np.stack([d@NB,d@DB,p[:,1]],1)
def to_node(b):
    e=O+b[:,:1]*NB+b[:,1:2]*DB; return np.stack([e[:,0],b[:,2],-e[:,1]],1)
def read(path):
    j,b=glb.load(path); out=[]
    for nd in j['nodes']:
        if 'mesh' not in nd: continue
        tr=np.array(nd.get('translation',[0,0,0]),float); assert 'matrix' not in nd and nd.get('scale',[1,1,1])==[1,1,1],nd
        for pr in j['meshes'][nd['mesh']]['primitives']:
            v=glb.acc(j,b,pr['attributes']['POSITION']).astype(float)+tr; t=glb.acc(j,b,pr['indices']).reshape(-1,3).astype(int); n=glb.acc(j,b,pr['attributes']['NORMAL']).astype(float)
            out.append((nd.get('name'),j['materials'][pr['material']]['name'],to_bf(v),n,t))
    return out
