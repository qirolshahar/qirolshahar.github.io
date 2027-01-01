# human.py: the MakeHuman base body (CC0) with our man's build. Y up, metres, face towards +Z (as in the game's rig)
import numpy as np,gzip,json,glob,os
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; M=S+'mpfb/data/'
def base():
    v=[];uv=[];f=[];ft=[];g=[];cur=None; groups={}
    for l in open(M+'3dobjs/base.obj'):
        p=l.split()
        if not p: continue
        if p[0]=='v': v.append([float(x) for x in p[1:4]])
        elif p[0]=='vt': uv.append([float(x) for x in p[1:3]])
        elif p[0]=='g': cur=p[1]; groups.setdefault(cur,[])
        elif p[0]=='f': q=[c.split('/') for c in p[1:]]; f.append([int(c[0])-1 for c in q]); ft.append([int(c[1])-1 for c in q]); groups[cur].append(len(f)-1)
    return np.array(v),np.array(uv),np.array(f),np.array(ft),{k:np.array(a) for k,a in groups.items()}
def target(n):
    d=np.zeros((19158,3)); p=M+'targets/'+n+'.target.gz'
    for l in gzip.open(p,'rt'):
        q=l.split()
        if len(q)==4 and not l.startswith('#'): d[int(q[0])]=[float(x) for x in q[1:]]
    return d
def man(mix):
    V,UV,F,FT,G=base()
    for n,w in mix.items(): V=V+w*target(n)
    return V,UV,F,FT,G
def joint(V,F,G,name): return V[np.unique(F[G[name]])].mean(0)
