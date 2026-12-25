import bpy,sys,numpy as np
W='/tmp/claude-0/s/512271166213/scratchpad/sam';bpy.ops.wm.read_factory_settings(use_empty=True)
with bpy.data.libraries.load(W+'/out/trees.blend') as (s_,d_):d_.collections=[c for c in s_.collections if c.startswith('TREE_')]
o={};rng=np.random.default_rng(1)
for c in d_.collections:
    P=[];A=[]
    for ob in c.objects:
        if not ob.name.split('.')[0].endswith('_leaf'):continue
        me=ob.data;v=np.empty(len(me.vertices)*3,np.float32);me.vertices.foreach_get('co',v);v=v.reshape(-1,3)@np.array(ob.matrix_world)[:3,:3].T+np.array(ob.matrix_world)[:3,3];me.calc_loop_triangles();t=np.empty(len(me.loop_triangles)*3,np.int32);me.loop_triangles.foreach_get('vertices',t);t=t.reshape(-1,3);P.append(v[t].mean(1));A.append(np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1)/2)
    if not P:print('no leaves',c.name,[x.name for x in c.objects][:4]);continue
    P=np.concatenate(P);A=np.concatenate(A);k=rng.choice(len(P),160,p=A/A.sum());o[c.name[5:]]=P[k];o[c.name[5:]+'_a']=A.sum();print(c.name,len(P),'leaf area',A.sum().round(1),'crown',P.min(0).round(1),P.max(0).round(1))
np.savez(W+'/tmpl/leaf.npz',**o)
