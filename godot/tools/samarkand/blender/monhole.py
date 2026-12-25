# how torn is a light shape: free edges and their length, for a few ways of thinning
import bpy,sys,numpy as np,time
W=sys.argv[1]; n=sys.argv[2]
for tag in ('hi','lo'):
    with bpy.data.libraries.load(f'{W}/out/mon_{n}.blend') as (s_,d_): d_.collections=[c for c in s_.collections if c.endswith('_'+tag)]
    for ob in d_.collections[0].objects:
        me=ob.data; lv=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',lv); t=lv.reshape(-1,3); v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3)
        e=np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1); u,c=np.unique(e,axis=0,return_counts=True); L=np.linalg.norm(v[u[:,0]]-v[u[:,1]],axis=1)
        print(tag,ob.name,'tris',len(t),'verts',len(v),'free edges',int((c==1).sum()),'length',round(float(L[c==1].sum())),'over2',int((c>2).sum()),v.min(0).round(),v.max(0).round(),flush=True)
