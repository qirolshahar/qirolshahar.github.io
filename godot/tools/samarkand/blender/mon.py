# a scan -> put on the map at its real place and made lighter; also the ground it stands on
import sys,json,math,numpy as np
W,k,NH,NL=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]); sys.path.insert(0,W+'/py'); from gltfpos import load
al=json.load(open(f'{W}/out/al_{k}.json')); pr,im=load(f'{W}/scan/{k}/src'); lo=np.min([p[0].min(0) for p in pr],0); hi=np.max([p[0].max(0) for p in pr],0); c0=np.array(al['c0'] or (lo+hi)/2); a=math.radians(al['turn']); s=al['size']; ca,sa=math.cos(a)*s,math.sin(a)*s
def world(P): X,Y,Z=P[:,0]-c0[0],P[:,1],P[:,2]-c0[2]; return np.stack([al['at'][0]+X*ca-Z*sa,Y*s,al['at'][1]+X*sa+Z*ca],1)
V=[world(p[0]) for p in pr]; A=np.concatenate(V); CS=2.0; g0=np.floor(A[:,[0,2]].min(0)/CS)*CS; n=np.ceil((A[:,[0,2]].max(0)-g0)/CS).astype(int)+1; i=((A[:,2]-g0[1])/CS).astype(int)*n[0]+((A[:,0]-g0[0])/CS).astype(int)
o=np.lexsort((A[:,1],i)); ii=i[o]; st=np.flatnonzero(np.r_[True,ii[1:]!=ii[:-1]]); cnt=np.diff(np.r_[st,len(ii)]); low=np.full(n[0]*n[1],np.nan); low[ii[st]]=A[o,1][st+(cnt*.06).astype(int)]; num=np.zeros(n[0]*n[1]); num[ii[st]]=cnt; low[num<max(4,np.median(cnt)*.05)]=np.nan
json.dump({'g0':g0.tolist(),'cell':CS,'n':n.tolist(),'low':[None if not math.isfinite(v) else round(float(v),2) for v in low]},open(f'{W}/out/gr_{k}.json','w')); print('MON',k,'faces',sum(len(p[2]) for p in pr),'x',A[:,0].min().round(1),A[:,0].max().round(1),'z',A[:,2].min().round(1),A[:,2].max().round(1),'y',A[:,1].min().round(1),A[:,1].max().round(1),flush=True); del A,o,ii,i
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True); tot=sum(len(p[2]) for p in pr); out={}
mats={}
def mat(j):
    if j not in mats:
        m=bpy.data.materials.new(f'{k}_{j}'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.75; b.inputs['Specular IOR Level'].default_value=.25
        if im[j]: t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{W}/scan/{k}/src/{im[j]}',check_existing=True); nt.links.new(t.outputs[0],b.inputs['Base Color'])
        mats[j]=m
    return mats[j]
bym={}
for (P,uv,f,m),v in zip(pr,V): bym.setdefault(m,[]).append((v,uv,f))
for tag,N in(('hi',NH),('lo',NL)):
    c=bpy.data.collections.new(f'MON_{k}_{tag}'); bpy.context.scene.collection.children.link(c); tf=0
    for m,L in bym.items():
        off=0; v=[];u=[];f=[]
        for a_,b_,f_ in L: v.append(a_); u.append(b_); f.append(f_.astype(np.int64)+off); off+=len(a_)
        v=np.concatenate(v); u=np.concatenate(u); f=np.concatenate(f)
        q,inv=np.unique(np.round(v,3),axis=0,return_inverse=True); inv=inv.ravel(); fw=inv[f]; ok=(fw[:,0]!=fw[:,1])&(fw[:,1]!=fw[:,2])&(fw[:,0]!=fw[:,2]); fw=fw[ok]; fu=f[ok]; nf=len(fw)
        me=bpy.data.meshes.new(f'{k}_{m}_{tag}'); me.vertices.add(len(q)); me.vertices.foreach_set('co',np.stack([q[:,0],-q[:,2],q[:,1]],1).astype(np.float32).ravel()); me.loops.add(nf*3); me.loops.foreach_set('vertex_index',fw.astype(np.int32).ravel()); me.polygons.add(nf); me.polygons.foreach_set('loop_start',np.arange(nf,dtype=np.int32)*3); me.update(calc_edges=True); l=me.uv_layers.new(); w=u[fu.ravel()].astype(np.float32); w[:,1]=1-w[:,1]; l.data.foreach_set('uv',w.ravel()); me.materials.append(mat(m)); me.validate()
        ob=bpy.data.objects.new(me.name,me); c.objects.link(ob); d=ob.modifiers.new('d','DECIMATE'); d.ratio=min(1,N/tot); bpy.context.view_layer.objects.active=ob; ob.select_set(True); bpy.ops.object.modifier_apply(modifier='d'); ob.select_set(False); ob.data.polygons.foreach_set('use_smooth',np.ones(len(ob.data.polygons),bool)); tf+=len(ob.data.polygons)
    print('MON',k,tag,'faces',tf,flush=True)
bpy.ops.wm.save_as_mainfile(filepath=f'{W}/out/mon_{k}.blend',compress=True); print('MONDONE',k,flush=True)
