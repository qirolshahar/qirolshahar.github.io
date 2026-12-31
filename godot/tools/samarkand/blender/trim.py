# trim.py -- PH OUT [names|list] : which parts of every front have colours of their own, not the wall's: red = whatever is no wall, green = doors and gates, blue = frames of windows
import os,sys; os.environ['FDEF']='1'
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'facades.py')).read(),'facades','exec'),globals())
_ac=ac
def ac(x,z):      # (an air cooler is white, whatever the windows are)
    a_=MT['frame']; MT['frame']=MT.get('acw') or MT.setdefault('acw',mat('acw')); _ac(x,z); MT['frame']=a_
LIST=ONLY==['list']
FRAME={'frame','brownf','dframe','anth'}; DOOR={'carved','wood','green','blue','brownm','wpt','gpt','wcar'}
BRICK={'wbr','wbd','brick','brick2','red','ybrick','ybrick2','bbrick','ybr','ybd','obr','brg'}; PALE={'white','limed','lime','cream','stuccow','stucco','wpl','wsd','wst'}
WALL={'worn','crm','acp','alu','scr','plaster','clay','old','smooth','terra','paxsa','trav','wbr','wbd','kpl','kpd'}|PALE; BR=('mah_b','mah_e','rus','yb','kb','yw','hov_a','gat','arc','sac','bay')
for n,(f,W,H) in FR.items():
    if ONLY and not LIST and n not in ONLY: continue
    reset(); f(W,H); by_=n.startswith(BR)
    if LIST:
        import collections; c=collections.Counter()
        for o in bpy.data.objects:
            if True:
                for m in getattr(o.data,'materials',[]): c[m.name+('*' if o.type!='MESH' else '')]+=1
        print('T',n,dict(c),flush=True); continue
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=4; sc.cycles.use_denoising=False; sc.render.threads_mode='FIXED'; sc.render.threads=1; sc.view_settings.view_transform='Raw'
    cam=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',cam); sc.collection.objects.link(o); sc.camera=o; cam.type='ORTHO'; cam.ortho_scale=max(W,H); o.location=(W/2,-10,H/2); o.rotation_euler=(math.pi/2,0,0)
    sc.render.resolution_x=768; sc.render.resolution_y=int(round(768*H/W/4)*4); sc.render.image_settings.file_format='PNG'
    for m in bpy.data.materials:
        if m.use_nodes:
            k=m.name.split('.')[0]; is_w=(k in BRICK or n=='gat_a' and k=='crm') if by_ else k in WALL and not (k=='stuccow' and n in('so_a','rc_a','rc_b','khr_u','nbk_u'))
            nt=m.node_tree; e=nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(0. if is_w else 1.,float(k in DOOR or k=='dmetal' and n[:2]=='kb' or k=='dwood' and n=='mad_a'),float(k in FRAME),1); nt.links.new(e.outputs[0],nt.nodes['Material Output'].inputs[0])
    sc.render.filepath=f'{OUT}/{n}_t.png'; bpy.ops.render.render(write_still=True); print('TRIM',n,flush=True)
