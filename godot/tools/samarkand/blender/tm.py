import bpy,sys,json,numpy as np
W=sys.argv[-1]
with bpy.data.libraries.load(W+'/out/mon_temur.blend') as (s,d): d.collections=[c for c in s.collections if c.endswith('_hi')]
o=[x for x in d.collections[0].objects]
for x in o:
    v=np.empty(len(x.data.vertices)*3,np.float32); x.data.vertices.foreach_get('co',v); v=v.reshape(-1,3); print(x.name,len(v),v.min(0).round(2),v.max(0).round(2),[m.name for m in x.data.materials])
v=np.concatenate([ (lambda q:(x.data.vertices.foreach_get('co',q),q.reshape(-1,3))[1])(np.empty(len(x.data.vertices)*3,np.float32)) for x in o])
z0=v[:,2].min(); c=np.array([-94,-281])
import math
a=math.radians(30)
for h in np.arange(z0,v[:,2].max(),.25):
    q=v[(v[:,2]>=h)&(v[:,2]<h+.25)][:,:2]
    if len(q): print(round(float(h-z0),2),len(q),(q.min(0)-c).round(2),(q.max(0)-c).round(2), 'r',np.percentile(np.hypot(*(q-c).T),[5,50,99]).round(2))
