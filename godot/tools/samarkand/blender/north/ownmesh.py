# the own shapes (underpasses, station) as Blender objects
import pickle,os,numpy as np,bpy
COL={111:(.45,.46,.47),112:(.26,.24,.22),17:(.05,.09,.08),7:(.12,.16,.07),0:(.13,.13,.13),3:(.30,.30,.30),9:(.42,.41,.39),10:(.46,.45,.43),12:(.7,.7,.7),13:(.34,.33,.32),14:(.16,.15,.15),21:(.3,.3,.3),100:(.55,.52,.46),101:(.46,.45,.43),102:(.9,.9,.9),103:(.5,.5,.5),104:(.62,.60,.56),105:(.03,.30,.30),106:(.05,.07,.09),107:(.03,.03,.04),108:(.50,.49,.46),109:(.02,.16,.60),110:(.72,.72,.72)}
def load(W):
    o=pickle.load(open(W+'/out/under.pkl','rb')) if os.path.exists(W+'/out/under.pkl') else []
    if os.path.exists(W+'/out/station.pkl'): o=o+[pickle.load(open(W+'/out/station.pkl','rb'))]
    if os.path.exists(W+'/out/rail.pkl'): o=o+pickle.load(open(W+'/out/rail.pkl','rb'))
    return o
def add(sc,r,mat,lift=0.0,white=False):
    v=r['v']+r['n']*lift; f=r['f']; me=bpy.data.meshes.new('own_'+r['name']); me.vertices.add(len(v)); me.vertices.foreach_set('co',np.stack([v[:,0],-v[:,2],v[:,1]],1).astype(np.float32).ravel()); n=len(f); me.loops.add(n*3); me.loops.foreach_set('vertex_index',f.astype(np.int32).ravel()); me.polygons.add(n); me.polygons.foreach_set('loop_start',np.arange(n,dtype=np.int32)*3); me.polygons.foreach_set('loop_total',np.full(n,3,np.int32)); me.update(calc_edges=True)
    for nm,a in(('UV',r['uv']),('LIGHT',np.stack([r['l2'][:,0],1-r['l2'][:,1]],1))): u=me.uv_layers.new(name=nm); u.data.foreach_set('uv',a[f.ravel()].astype(np.float32).ravel())
    ls=sorted(set(r['layer'][f[:,0]].tolist())); mi=np.zeros(n,np.int32)
    for i,l in enumerate(ls):
        q=r['layer'][f[:,0]]==l; me.materials.append(mat(f"own{l}",tuple(COL.get(int(l),(.4,.4,.4))),l)); mi[q]=i
    me.polygons.foreach_set('material_index',mi); me.normals_split_custom_set_from_vertices(np.stack([r['n'][:,0],-r['n'][:,2],r['n'][:,1]],1).tolist()) if False else None
    o=bpy.data.objects.new('own_'+r['name'],me); sc.collection.objects.link(o); return o
