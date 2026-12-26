# the new monuments as Blender objects
import bpy,numpy as np
from monkit import LAY
NEW=('regA','regB','goramir','bibixonim','eski')
def tmats(W):
    R=[]
    for l in LAY:
        m=bpy.data.materials.new('T_'+l); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']; i=t.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(f'{W}/mont/{l}.png'); i.image.alpha_mode='CHANNEL_PACKED'; c=t.nodes.new('ShaderNodeVertexColor'); c.layer_name='tint'; x=t.nodes.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; t.links.new(i.outputs[0],x.inputs[6]); t.links.new(c.outputs[0],x.inputs[7]); t.links.new(x.outputs[2],b.inputs['Base Color']); r=t.nodes.new('ShaderNodeMath'); r.operation='MULTIPLY_ADD'; r.inputs[1].default_value=-.6; r.inputs[2].default_value=.85; t.links.new(i.outputs[1],r.inputs[0]); t.links.new(r.outputs[0],b.inputs['Roughness']); R.append(m)
    return R
def add(W,n,mats,sc,light=False,norm=True):
    D=np.load(f'{W}/out/new_{n}.npz'); V,T=D['V'],D['T']; B=np.stack([V[:,0],-V[:,2],V[:,1]],1).astype(np.float32); me=bpy.data.meshes.new('new_'+n); me.vertices.add(len(B)); me.vertices.foreach_set('co',B.ravel()); nf=len(T); li=T.ravel().astype(np.int32); me.loops.add(nf*3); me.loops.foreach_set('vertex_index',li); me.polygons.add(nf); me.polygons.foreach_set('loop_start',np.arange(nf,dtype=np.int32)*3); me.update(calc_edges=True)
    uv=me.uv_layers.new(name='uv'); u=(D['L'] if light else D['UV'])[li].copy(); u[:,1]=1-u[:,1]; uv.data.foreach_set('uv',u.astype(np.float32).ravel())
    if isinstance(mats,list):
        c=me.color_attributes.new('tint','FLOAT_COLOR','CORNER'); cc=np.ones((len(li),4),np.float32); cc[:,:3]=D['C'][li]; c.data.foreach_set('color',cc.ravel()); [me.materials.append(m) for m in mats]; me.polygons.foreach_set('material_index',D['K'][T[:,0]].astype(np.int32))
    else: me.materials.append(mats)
    if norm: N=np.stack([D['N'][:,0],-D['N'][:,2],D['N'][:,1]],1)[li]; me.polygons.foreach_set('use_smooth',np.ones(nf,bool)); me.normals_split_custom_set(N.tolist())
    o=bpy.data.objects.new('new_'+n,me); sc.collection.objects.link(o); return o,D
