# tops.py -- W full.pkl OUT.npz [x0,z0,x1,z1]: how high the topmost thing stands over every half metre of the sheet (roof, wall, crown), looked at from straight above,
# and how much of it is leaves. The scene is the very one the light was baked in.
import sys,os
A=sys.argv[sys.argv.index('--')+1:]; W,PKL,OUT_=A[:3]; WIN_=A[3] if len(A)>3 else None
sys.argv=['x','--',W,PKL,'/tmp','none','4']+([WIN_] if WIN_ else [])
os.chdir(W); exec(compile(open(W+'/py/bake.py').read(),W+'/py/bake.py','exec'))
def zmat(m,leaf):
    if not m or not m.use_nodes: return
    nt=m.node_tree; g=nt.nodes.new('ShaderNodeNewGeometry'); s=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(g.outputs['Position'],s.inputs[0]); k=nt.nodes.new('ShaderNodeCombineColor'); nt.links.new(s.outputs[2],k.inputs[0]); k.inputs[1].default_value=leaf; e=nt.nodes.new('ShaderNodeEmission'); nt.links.new(k.outputs[0],e.inputs[0])
    for n in list(nt.nodes):
        if n.type in('BSDF_DIFFUSE','BSDF_PRINCIPLED','BSDF_TRANSLUCENT','BSDF_GLOSSY'):
            for l in list(n.outputs[0].links): nt.links.new(e.outputs[0],l.to_socket)
leafy={s.material for o in tree_src for s in o.material_slots if s.material}
for m in bpy.data.materials: zmat(m,1. if m in leafy else 0.)
for o in list(bpy.data.objects): o.visible_camera=True
for o in twins.values(): o.visible_camera=False
base.visible_camera=False
sc.cycles.use_denoising=False; sc.cycles.use_adaptive_sampling=False; sc.cycles.samples=1; sc.cycles.max_bounces=0; sc.cycles.transparent_max_bounces=32; sc.cycles.pixel_filter_type='BOX'; sc.cycles.filter_width=.01
so.hide_render=True; bg.inputs[1].default_value=0; sc.render.image_settings.color_depth='32'; sc.render.film_transparent=True
x0,z0,x1,z1=WIN or (X0,Z0,X1,Z1); st=.5; NW,NH=int(round((x1-x0)/st)),int(round((z1-z0)/st)); R=np.full((NH,NW),np.nan,np.float32); F=np.zeros((NH,NW),np.uint8); T_=1500
import shapely
try: AP=(lambda q:shapely.Polygon(q['area'],q.get('holes',[])))(json.load(open(W+'/out/area.json'))).buffer(30)
except Exception: AP=shapely.box(x0,z0,x1,z1)
for j in range(0,NH,T_):
    for i in range(0,NW,T_):
        w,h=min(T_,NW-i),min(T_,NH-j)
        if not AP.intersects(shapely.box(x0+i*st,z0+j*st,x0+(i+w)*st,z0+(j+h)*st)): continue
        sc.render.resolution_x,sc.render.resolution_y=w,h; cam.ortho_scale=max(w,h)*st; co.location=(x0+(i+w/2)*st,-(z0+(j+h/2)*st),300); p=OUT_+'_t.exr'; sc.render.filepath=p; bpy.ops.render.render(write_still=True); q=rd(p); ok=q[...,3]>.5
        R[j:j+h,i:i+w]=np.where(ok,q[...,0],np.nan); F[j:j+h,i:i+w]=np.where(ok,q[...,1]*255,0)
os.remove(OUT_+'_t.exr'); np.savez_compressed(OUT_,y=R.astype(np.float32),leaf=F,area=np.array([x0,z0,x1,z1])); print('TOPS',R.shape,np.nanmin(R),np.nanmax(R),'leaf',float((F>127).mean()),round(time.time()-t0))
