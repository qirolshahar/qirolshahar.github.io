import sys
a=sys.argv[sys.argv.index('--')+1:]; W=a[0]; s=open(W+'/py/bake.py').read()
s=s.replace("bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene","""
import shapely as _sh
_b=next(b for b in L['buildings'] if b['id']==-17797143); _q=[tuple(p) for p in _b['p'][1]]; _n=lambda p:min(range(len(_q)),key=lambda i:(_q[i][0]-p[0])**2+(_q[i][1]-p[1])**2); _R=_sh.Polygon(_q[_n((1138.9,-834.3)):_n((1136.1,-860.5))+1]); _W=_R.buffer(.35)
def _cut(g,test):
    for k,q in list(g.items()):
        v,f=np.asarray(q[0]),np.asarray(q[2]); T=v[f]; m=test(T)
        if m.any(): q=list(q); q[2]=f[~m]; g[k]=q; print('CUT',k,int(m.sum()),flush=True)
def _near(T): return (T[:,:,0].max(1)>1128)&(T[:,:,0].min(1)<1180)&(T[:,:,2].max(1)>-880)&(T[:,:,2].min(1)<-820)
def _tw(T):
    m=_near(T); i=np.flatnonzero(m); m[i]=_sh.contains(_W,_sh.points(T[i][:,:,0].ravel(),T[i][:,:,2].ravel())).reshape(-1,3).all(1); return m
def _tr(T):
    m=_near(T)&(T[:,:,1].min(1)>-9); i=np.flatnonzero(m); m[i]=[_sh.Polygon(t[:,[0,2]]).buffer(0).intersection(_R).area>.5 for t in T[i]]; return m
_cut(D['wall'],_tw); _cut(D['roof'],_tr)
FT={k:v for k,v in FT.items() if k=='bibixonim'}
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene""",1)
assert '_cut(' in s
exec(compile(s,'bake','exec'))
