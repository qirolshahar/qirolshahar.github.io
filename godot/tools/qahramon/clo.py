# clo.py: read a MakeHuman garment (CC0) and put it on our body
import numpy as np,os,glob
def fit(d,V):   # V in metres (our body, legs already shortened) ; the garment offsets scale with the body
    c=glob.glob(d+'/*.mhclo')[0]; obj=None; rows=[]; sc=[None]*3; on=False
    for l in open(c,errors='ignore'):
        p=l.split()
        if not p: continue
        if p[0]=='obj_file': obj=p[1]
        elif p[0] in('x_scale','y_scale','z_scale'): sc['xyz'.index(p[0][0])]=(int(p[1]),int(p[2]),float(p[3]))
        elif p[0]=='verts': on=True
        elif p[0]=='delete_verts': on=False
        elif p[0][0].isalpha(): continue
        elif on:
            try: v=[float(x) for x in p]
            except ValueError: continue
            rows.append(v if len(v)>=9 else [v[0]]*3+[1,0,0,0,0,0])
    R=np.array(rows); s=np.array([abs(V[a][i]-V[b][i])/k if True else 1 for i,(a,b,k) in enumerate(sc)]); I=R[:,:3].astype(int); P=(V[I]*R[:,3:6,None]).sum(1)+R[:,6:9]*s
    v=[];uv=[];f=[];ft=[]
    for l in open(d+'/'+obj):
        p=l.split()
        if not p: continue
        if p[0]=='v': v.append(1)
        elif p[0]=='vt': uv.append([float(x) for x in p[1:3]])
        elif p[0]=='f': q=[c.split('/') for c in p[1:]]; f.append([int(c[0])-1 for c in q]); ft.append([int(c[1])-1 for c in q])
    assert len(v)==len(P),(len(v),len(P)); return P,np.array(uv),f,ft
