import numpy as np
from PIL import Image
def mask(f,cols,tol=28):
    a=np.asarray(Image.open(f).convert('RGB')).astype(int)
    m=np.zeros(a.shape[:2],bool)
    for c in cols: m|=(np.abs(a-np.array(c)).sum(2)<tol)
    return m
def follow(m,start,dirn,step=6,steps=400,win=10,stop=None):
    # walk along a curve: at each step look ahead at direction, pick centroid of mask in window perpendicular
    p=np.array(start,float); d=np.array(dirn,float); d/=np.linalg.norm(d); out=[p.copy()]
    for i in range(steps):
        q=p+d*step; nrm=np.array([-d[1],d[0]])
        best=[]
        for o in np.arange(-win,win+1):
            r=q+nrm*o; x,y=int(round(r[0])),int(round(r[1]))
            if 0<=x<m.shape[1] and 44<=y<m.shape[0] and m[y,x]: best.append(o)
        if not best:
            miss=locals().get('miss',0)+1
            if miss>6: break
            p=q; out.append(p.copy()); continue
        miss=0
        # choose cluster nearest 0
        best=np.array(best); o=best[np.argmin(abs(best))]; cl=best[abs(best-o)<=6]
        q=q+nrm*cl.mean(); nd=q-p; nd/=np.linalg.norm(nd); d=0.6*d+0.4*nd; d/=np.linalg.norm(d); p=q; out.append(p.copy())
        if stop and stop(p): break
    return np.array(out)
