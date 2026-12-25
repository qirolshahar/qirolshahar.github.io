# the light copy of a scan again, in one piece: all its pictures' parts are joined first, so that thinning leaves no gaps
# usage: python mon2.py W name FACES
import sys,json,math,os,numpy as np,time
W,k,NL=sys.argv[1],sys.argv[2],int(sys.argv[3]); sys.path.insert(0,W+'/py'); from gltfpos import load
T=time.time(); al=json.load(open(f'{W}/out/al_{k}.json')); pr,im=load(f'{W}/scan/{k}/src'); lo=np.min([p[0].min(0) for p in pr],0); hi=np.max([p[0].max(0) for p in pr],0); c0=np.array(al['c0'] or (lo+hi)/2); a=math.radians(al['turn']); s=al['size']; ca,sa=math.cos(a)*s,math.sin(a)*s
def world(P): X,Y,Z=P[:,0]-c0[0],P[:,1],P[:,2]-c0[2]; return np.stack([al['at'][0]+X*ca-Z*sa,Y*s,al['at'][1]+X*sa+Z*ca],1)
v=[];u=[];f=[];mi=[];off=0
for P,uv,fc,m in pr: v.append(world(P)); u.append(uv); f.append(fc.astype(np.int64)+off); mi.append(np.full(len(fc),m)); off+=len(P)
v=np.concatenate(v); u=np.concatenate(u); f=np.concatenate(f); mi=np.concatenate(mi)
q,inv=np.unique(np.round(v,3),axis=0,return_inverse=True); inv=inv.ravel(); fw=inv[f]; ok=(fw[:,0]!=fw[:,1])&(fw[:,1]!=fw[:,2])&(fw[:,0]!=fw[:,2]); fw=fw[ok]; fu=f[ok]; mi=mi[ok]; nf=len(fw)
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
_,lab=connected_components(coo_matrix((np.ones(nf*2),(np.r_[fw[:,0],fw[:,1]],np.r_[fw[:,1],fw[:,2]])),shape=(len(q),len(q))),directed=False); fl=lab[fw[:,0]]; nc=lab.max()+1; cnt=np.bincount(fl,minlength=nc); p0,p1,p2=q[fw[:,0]],q[fw[:,1]],q[fw[:,2]]; area=np.bincount(fl,np.linalg.norm(np.cross(p1-p0,p2-p0),axis=1)/2,nc)
big=int(np.argmax(area)); keep=np.zeros(nc,bool); keep[big]=True
if k!='temur':
    from scipy.spatial import cKDTree
    mb=q[np.unique(fw[fl==big][::7])]; tr=cKDTree(mb)
    for c_ in np.flatnonzero((area>6)&(np.arange(nc)!=big)):
        v_=q[np.unique(fw[fl==c_])]; d_,_i=tr.query(v_[::max(1,len(v_)//300)]); keep[c_]=(d_<.35).mean()>.02 and v_[:,1].min()<np.median(q[:,1])+4
ok=keep[fl]; print('PIECES',k,nc,'kept',int(keep.sum()),'dropped faces',int((~ok).sum()),'area',round(float(area[~keep].sum())),flush=True); fw=fw[ok]; fu=fu[ok]; mi=mi[ok]; nf=len(fw)
def free(t): e=np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1); _,c=np.unique(e,axis=0,return_counts=True); return int((c==1).sum())
print('MON2',k,'faces',nf,'verts',len(q),'free edges',free(fw),round(time.time()-T),'s',flush=True)
import bpy
bpy.ops.wm.open_mainfile(filepath=f'{W}/out/mon_{k}.blend')
old=next(c for c in bpy.data.collections if c.name.endswith('_lo')); mats={}
for o in list(old.objects):
    for m in o.data.materials: mats[int(m.name.rsplit('_',1)[1])]=m
    bpy.data.objects.remove(o)
ids=sorted(mats); me=bpy.data.meshes.new('all'); me.vertices.add(len(q)); me.vertices.foreach_set('co',np.stack([q[:,0],-q[:,2],q[:,1]],1).astype(np.float32).ravel()); me.loops.add(nf*3); me.loops.foreach_set('vertex_index',fw.astype(np.int32).ravel()); me.polygons.add(nf); me.polygons.foreach_set('loop_start',np.arange(nf,dtype=np.int32)*3); me.update(calc_edges=True)
l=me.uv_layers.new(); w=u[fu.ravel()].astype(np.float32); w[:,1]=1-w[:,1]; l.data.foreach_set('uv',w.ravel())
for i in ids: me.materials.append(mats[i])
sl=np.zeros(max(int(mi.max()),max(ids))+1,np.int32)
for n,i in enumerate(ids): sl[i]=n
me.polygons.foreach_set('material_index',sl[mi]); me.validate(); ob=bpy.data.objects.new('all',me); old.objects.link(ob); d=ob.modifiers.new('d','DECIMATE'); d.ratio=min(1,NL/nf)
dg=bpy.context.evaluated_depsgraph_get(); ev=ob.evaluated_get(dg); r=bpy.data.meshes.new_from_object(ev,depsgraph=dg); r.calc_loop_triangles(); t=len(r.loop_triangles); lt=np.empty(t*3,np.int32); r.loop_triangles.foreach_get('loops',lt); lv=np.empty(len(r.loops),np.int32); r.loops.foreach_get('vertex_index',lv); m2=np.empty(t,np.int32); r.loop_triangles.foreach_get('material_index',m2); P=np.empty(len(r.vertices)*3,np.float32); r.vertices.foreach_get('co',P); P=P.reshape(-1,3); U=np.empty(len(r.loops)*2,np.float32); r.uv_layers[0].data.foreach_get('uv',U); U=U.reshape(-1,2); nn=np.empty(len(r.vertices)*3,np.float32); r.vertices.foreach_get('normal',nn); nn=nn.reshape(-1,3)
F=lv[lt].reshape(-1,3); print('MON2',k,'thinned',t,'free edges',free(F),round(time.time()-T),'s',flush=True); bpy.data.objects.remove(ob)
for n,i in enumerate(ids):
    g=m2==n; fi=F[g]; li=lt.reshape(-1,3)[g].ravel(); ix,inv=np.unique(fi,return_inverse=True); inv=inv.ravel(); b=bpy.data.meshes.new(f'{k}_{i}_lo'); b.vertices.add(len(ix)); b.vertices.foreach_set('co',P[ix].ravel()); b.loops.add(len(inv)); b.loops.foreach_set('vertex_index',inv.astype(np.int32)); b.polygons.add(len(fi)); b.polygons.foreach_set('loop_start',np.arange(len(fi),dtype=np.int32)*3); b.update(calc_edges=True); q2=b.uv_layers.new(); q2.data.foreach_set('uv',U[li].ravel()); b.materials.append(mats[i]); b.polygons.foreach_set('use_smooth',np.ones(len(fi),bool)); b.normals_split_custom_set_from_vertices(nn[ix]); o=bpy.data.objects.new(b.name,b); old.objects.link(o)
bpy.ops.wm.save_as_mainfile(filepath=f'{W}/out/new_{k}.blend',compress=True); print('MON2DONE',k,round(time.time()-T),'s',flush=True)
