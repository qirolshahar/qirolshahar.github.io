# the name boards as real signs: raised letters, emblem, panel, light. usage: render.py K N [slug,slug...]   -> out/SLUG.png (colour), out/SLUG_e.png (what shines)
import sys,os,math,hashlib; S='/tmp/claude-0/s/512271166213/scratchpad/peshl/'; sys.path[:0]=[S,S+'lib']
import bpy
from mathutils import Vector
from table import T
from svgelements import Path as SP
ROWS=[l.split('|') for l in T.strip().split('\n')]; a=sys.argv[1:]
if len(a)>2: ROWS=[r for r in ROWS if r[0] in a[2].split(',')]
else: ROWS=ROWS[int(a[0])::int(a[1])]
W,H=5.,1.; RX,RY=1120,224; SPP=int(os.environ.get('SPP','72'))
FONT=dict(ci='cinzel-700',pl='playfair-display-700',mo='montserrat-800',ms='montserrat-600',os='oswald-600',lo='lobster-400',ri='righteous-400',co='comfortaa-700',ru='rubik-700',ru9='rubik-900',ru1='russo-one-400')
CAPS={'lo'}                                                   # script letters are written small
lin=lambda c:tuple((v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4) for v in(int(c[i:i+2],16)/255 for i in(0,2,4)))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene; sc.render.engine='CYCLES'; cy=sc.cycles; cy.device='CPU'; cy.samples=SPP; cy.use_denoising=True; cy.denoiser='OPENIMAGEDENOISE'; cy.max_bounces=5; cy.caustics_reflective=False; cy.caustics_refractive=False
sc.render.resolution_x,sc.render.resolution_y=RX,RY; sc.render.threads_mode='FIXED'; sc.render.threads=int(os.environ.get('THR','4')); sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='PNG'; sc.render.use_persistent_data=False
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); cam.data.type='ORTHO'; cam.data.ortho_scale=W; cam.location=(0,0,9); sc.collection.objects.link(cam); sc.camera=cam
wd=bpy.data.worlds.new('w'); sc.world=wd; wd.use_nodes=True; nt=wd.node_tree; nt.nodes.clear()
tc=nt.nodes.new('ShaderNodeTexCoord'); sx=nt.nodes.new('ShaderNodeSeparateXYZ'); cr=nt.nodes.new('ShaderNodeValToRGB'); mr=nt.nodes.new('ShaderNodeMapRange'); bg=nt.nodes.new('ShaderNodeBackground'); ou=nt.nodes.new('ShaderNodeOutputWorld')
mr.inputs[1].default_value=-1; mr.inputs[2].default_value=1; nt.links.new(tc.outputs['Generated'],sx.inputs[0]); nt.links.new(sx.outputs['Y'],mr.inputs[0]); nt.links.new(mr.outputs[0],cr.inputs[0]); nt.links.new(cr.outputs[0],bg.inputs[0]); nt.links.new(bg.outputs[0],ou.inputs[0])
e=cr.color_ramp.elements; e[0].position=.25; e[0].color=(.10,.09,.085,1); e[1].position=.95; e[1].color=(.95,1.,1.08,1); k=e.new(.5); k.color=(.30,.30,.30,1); k=e.new(.62); k.color=(.85,.84,.82,1)
made=[]
def mat(n,**kw):
    m=bpy.data.materials.new(n); m.use_nodes=True; b=next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED')
    for k_,v in kw.items():
        i=b.inputs[dict(col='Base Color',rough='Roughness',metal='Metallic',em='Emission Color',es='Emission Strength',coat='Coat Weight',spec='Specular IOR Level')[k_]]; i.default_value=(*v,1) if isinstance(v,tuple) else v
    return m,b
def node(m,t,**kw):
    n=m.node_tree.nodes.new(t)
    for k_,v in kw.items():
        if k_ in n.inputs: n.inputs[k_].default_value=v
        else: setattr(n,k_,v)
    return n
def lk(m,a_,b_): m.node_tree.links.new(a_,b_)
def add(o): sc.collection.objects.link(o); made.append(o); return o
def slab(x,y,w,h,z,d,m,bev=.0):
    import bmesh; me=bpy.data.meshes.new('b'); bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bm.to_mesh(me); bm.free(); o=add(bpy.data.objects.new('b',me)); o.scale=(w,h,d); o.location=(x,y,z-d/2); me.materials.append(m)
    if bev: q=o.modifiers.new('b','BEVEL'); q.width=bev; q.segments=2
    return o
fonts={k_:bpy.data.fonts.load(S+f'ttf/{v}.ttf') for k_,v in FONT.items()}
def word(t,f,size,ext=.03,bev=.006,m=None,tube=0.):
    cu=bpy.data.curves.new('t','FONT'); cu.body=t; cu.font=fonts[f]; cu.size=size; cu.align_x='LEFT'; cu.resolution_u=6
    if tube: cu.fill_mode='NONE'; cu.bevel_depth=tube; cu.bevel_resolution=3
    else: cu.extrude=ext; cu.bevel_depth=bev; cu.bevel_resolution=2
    if m: cu.materials.append(m)
    o=add(bpy.data.objects.new('t',cu)); bpy.context.view_layer.update(); return o
def box_of(o): v=[Vector(c) for c in o.bound_box]; return min(c.x for c in v),max(c.x for c in v),min(c.y for c in v),max(c.y for c in v)
def emblem(n,size,ext,bev,m,tube=0.):
    import re; d=re.search(r' d="([^"]+)"',open(glob_(n)).read()).group(1); cu=bpy.data.curves.new('i','CURVE'); cu.dimensions='2D'; p=SP(d); p.approximate_arcs_with_cubics()
    for sub in p.as_subpaths():
        sub=SP(sub); pts=[]
        for s in sub:
            q=type(s).__name__
            if q in('Move',): pts=pts or [(s.end.x,s.end.y)]; continue
            n_=1 if q in('Line','Close') else 9
            for i in range(1,n_+1):
                c=s.point(i/n_)
                if math.hypot(c.x-pts[-1][0],c.y-pts[-1][1])>1e-3: pts.append((c.x,c.y))
        if math.hypot(pts[0][0]-pts[-1][0],pts[0][1]-pts[-1][1])<1e-3: pts.pop()
        if len(pts)<3: continue
        sp=cu.splines.new('POLY'); sp.points.add(len(pts)-1); sp.use_cyclic_u=True
        for q_,(x,y) in zip(sp.points,pts): q_.co=((x-12)/24*size,(12-y)/24*size,0,1)
    if tube: cu.dimensions='3D'; cu.bevel_depth=tube; cu.bevel_resolution=3
    else: cu.fill_mode='BOTH'; cu.extrude=ext; cu.bevel_depth=bev; cu.bevel_resolution=2
    cu.materials.append(m); return add(bpy.data.objects.new('i',cu))
glob_=lambda n:S+f'dl/x/mdi-svg-7.4.47/package/svg/{n}.svg'
def lamp(x,y,z,col,pw,size=.02,aim=(0,0,0),spot=None):
    l=bpy.data.lights.new('l','SPOT' if spot else 'AREA'); l.energy=pw; l.color=col
    if spot: l.spot_size=spot; l.spot_blend=.9; l.shadow_soft_size=size
    else: l.size=size
    o=add(bpy.data.objects.new('l',l)); o.location=(x,y,z); o.rotation_euler=(Vector(aim)-Vector((x,y,z))).to_track_quat('-Z','Y').to_euler(); return o
def ground(style,bgc,rnd):
    """the panel itself, by kind"""
    m,b=mat('g',col=bgc,rough=.35); P=b.inputs['Base Color']
    if style in('halo',):
        # powder-coated sheet with a fine grain, darker at the foot
        b.inputs['Roughness'].default_value=.5; n=node(m,'ShaderNodeTexNoise',Scale=34.,Detail=4.); mp=node(m,'ShaderNodeMapping'); tc_=node(m,'ShaderNodeTexCoord'); mp.inputs['Scale'].default_value=(.25,6,1); lk(m,tc_.outputs['Object'],mp.inputs[0]); lk(m,mp.outputs[0],n.inputs[0])
        mx=node(m,'ShaderNodeMix',data_type='RGBA'); mx.inputs[6].default_value=(*[c*.72 for c in bgc],1); mx.inputs[7].default_value=(*[min(1,c*1.35+.004) for c in bgc],1); lk(m,n.outputs[0],mx.inputs[0]); lk(m,mx.outputs[2],P)
        slab(0,0,W+.2,H+.2,0,.1,m)
    elif style in('chan','neon0'):
        b.inputs['Roughness'].default_value=.22; b.inputs['Coat Weight'].default_value=.35
        dk,_=mat('gap',col=(.02,.02,.02),rough=.8); slab(0,0,W+.3,H+.3,-.03,.05,dk); n=4; w=W/n
        for i in range(n): slab(-W/2+w*(i+.5),0,w-.012,H+.1,0,.03,m,.004)
    elif style=='wood':
        dk,_=mat('gap',col=(.015,.01,.008),rough=.9); slab(0,0,W+.3,H+.3,-.05,.05,dk); n=9; h=H/n
        tc_=node(m,'ShaderNodeTexCoord'); oi=node(m,'ShaderNodeObjectInfo'); mp=node(m,'ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.1,16,1); va=node(m,'ShaderNodeVectorMath',operation='ADD'); cx=node(m,'ShaderNodeCombineXYZ'); mu=node(m,'ShaderNodeMath',operation='MULTIPLY'); mu.inputs[1].default_value=37.
        lk(m,oi.outputs['Random'],mu.inputs[0]); lk(m,mu.outputs[0],cx.inputs[0]); lk(m,mu.outputs[0],cx.inputs[1]); lk(m,tc_.outputs['Object'],va.inputs[0]); lk(m,cx.outputs[0],va.inputs[1]); lk(m,va.outputs[0],mp.inputs[0])
        nz=node(m,'ShaderNodeTexNoise',Scale=3.2,Detail=7.,Roughness=.62,Distortion=.6); lk(m,mp.outputs[0],nz.inputs[0]); rp=node(m,'ShaderNodeValToRGB'); q=rp.color_ramp.elements; q[0].position=.32; q[0].color=(*[c*.45 for c in bgc],1); q[1].position=.7; q[1].color=(*[min(1,c*1.5) for c in bgc],1); lk(m,nz.outputs[0],rp.inputs[0])
        hv=node(m,'ShaderNodeHueSaturation'); mr_=node(m,'ShaderNodeMapRange'); mr_.inputs[3].default_value=.78; mr_.inputs[4].default_value=1.2; lk(m,oi.outputs['Random'],mr_.inputs[0]); lk(m,mr_.outputs[0],hv.inputs['Value']); lk(m,rp.outputs[0],hv.inputs['Color']); lk(m,hv.outputs[0],P); b.inputs['Roughness'].default_value=.48
        bp=node(m,'ShaderNodeBump',Strength=.25,Distance=.01); lk(m,nz.outputs[0],bp.inputs['Height']); lk(m,bp.outputs[0],b.inputs['Normal'])
        for i in range(n): o=slab(0,-H/2+h*(i+.5),W+.2,h-.012,0,.04,m,.008); o.data.materials[0]=m
    elif style=='stone':
        tc_=node(m,'ShaderNodeTexCoord'); mp=node(m,'ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.5,2.6,1); mp.inputs['Location'].default_value=(rnd*9,rnd*5,0); lk(m,tc_.outputs['Object'],mp.inputs[0]); nz=node(m,'ShaderNodeTexNoise',Scale=3.2,Detail=12.,Roughness=.72,Distortion=.35); lk(m,mp.outputs[0],nz.inputs[0]); rp=node(m,'ShaderNodeValToRGB'); q=rp.color_ramp.elements
        q[0].position=.28; q[0].color=(*[c*.8 for c in bgc],1); q[1].position=.6; q[1].color=(*[min(1,c*1.1) for c in bgc],1); lk(m,nz.outputs[0],rp.inputs[0]); lk(m,rp.outputs[0],P); b.inputs['Roughness'].default_value=.42
        bp=node(m,'ShaderNodeBump',Strength=.2,Distance=.008); lk(m,nz.outputs[0],bp.inputs['Height']); lk(m,bp.outputs[0],b.inputs['Normal'])
        dk,_=mat('gap',col=tuple(c*.25 for c in bgc),rough=.9); slab(0,0,W+.3,H+.3,-.03,.05,dk); slab(-W/4,0,W/2-.006,H+.1,0,.04,m,.003); slab(W/4,0,W/2-.006,H+.1,0,.04,m,.003)
    elif style=='box':
        m,b=mat('g',col=tuple(c*.9 for c in bgc),rough=.3,em=bgc,es=.42); al,_=mat('al',col=(.62,.63,.65),rough=.3,metal=1.); slab(0,0,W-.08,H-.1,.02,.06,m); 
        for y in(-H/2+.03,H/2-.03): slab(0,y,W+.1,.06,.06,.12,al,.008)
        for x in(-W/2+.03,W/2-.03): slab(x,0,.06,H,.06,.12,al,.008)
        for x in(-W/6,W/6): slab(x,0,.012,H-.12,.028,.02,al)
    elif style=='rib':
        b.inputs['Roughness'].default_value=.38; n=50; w=W/n; slab(0,0,W+.2,H+.2,-.02,.05,m)
        for i in range(n): slab(-W/2+w*(i+.5),0,w*.55,H+.1,.012,.05,m,.008)
    elif style=='neon':
        br=node(m,'ShaderNodeTexBrick'); br.inputs['Scale'].default_value=1.; br.inputs['Brick Width'].default_value=.34; br.inputs['Row Height'].default_value=.112; br.inputs['Mortar Size'].default_value=.008; br.inputs['Color1'].default_value=(*[c*1.3+.004 for c in bgc],1); br.inputs['Color2'].default_value=(*[c*.7 for c in bgc],1); br.inputs['Mortar'].default_value=(*[c*.35 for c in bgc],1)
        tc_=node(m,'ShaderNodeTexCoord'); lk(m,tc_.outputs['Object'],br.inputs['Vector']); lk(m,br.outputs['Color'],P); b.inputs['Roughness'].default_value=.6; bp=node(m,'ShaderNodeBump',Strength=.7,Distance=.02); bp.invert=True; lk(m,br.outputs['Fac'],bp.inputs['Height']); lk(m,bp.outputs[0],b.inputs['Normal'])
        import bmesh; me=bpy.data.meshes.new('p'); bm=bmesh.new(); bmesh.ops.create_grid(bm,x_segments=1,y_segments=1,size=1); bm.to_mesh(me); bm.free(); me.materials.append(m); o=add(bpy.data.objects.new('p',me)); o.location=(0,0,0); [setattr(v,'co',(v.co.x*2.7,v.co.y*.6,0)) for v in me.vertices]
def one(r):
    slug,L1,L2,ic,style,f,cols=r; bgc,fg,ac=[lin(c) for c in cols.split(',')]; rnd=int(hashlib.md5(slug.encode()).hexdigest()[:6],16)/0xffffff; L1=L1.replace('ʻ','‘').replace('ʼ','’'); L2=L2.replace('ʻ','‘').replace('ʼ','’')
    if f in CAPS: L1=' '.join(w[:1]+w[1:].lower() for w in L1.split(' '))
    for o in made: bpy.data.objects.remove(o,do_unlink=True)
    made.clear()
    for c in(bpy.data.materials,bpy.data.curves,bpy.data.meshes,bpy.data.lights):
        for x in list(c):
            if x.users==0: c.remove(x)
    ground(style,bgc,rnd); dark=sum(bgc)<.9; glow=[]
    # ---- letters
    z=.03; ext=.03; bev=.006; tube=0
    shiny=lambda c,ro=.28:mat('l',col=c,rough=ro,metal=1.)[0]
    if style=='halo': M=shiny(fg) if sum(fg)<2.2 else mat('l',col=fg,rough=.35)[0]; A=shiny(ac) if sum(ac)<2.2 else M; z=.09; ext=.022
    elif style=='chan': M=mat('l',col=tuple(c*.92 for c in fg),rough=.25,em=fg,es=.16)[0]; A=mat('l',col=tuple(c*.92 for c in ac),rough=.25,em=ac,es=.16)[0]; z=.06; ext=.05
    elif style=='wood': M=mat('l',col=fg,rough=.4)[0]; A=mat('l',col=ac,rough=.4)[0]; z=.055; ext=.03
    elif style=='stone': M=mat('l',col=fg,rough=.32,metal=.55)[0]; A=shiny(ac,.3); z=.055; ext=.028
    elif style=='box': M=mat('l',col=fg,rough=.3,em=fg,es=.12)[0]; A=mat('l',col=ac,rough=.3,em=ac,es=.12)[0]; z=.03; ext=.008; bev=.002
    elif style=='rib': M=mat('l',col=fg,rough=.3)[0]; A=mat('l',col=ac,rough=.3)[0]; z=.075; ext=.035
    elif style=='neon': M=mat('l',col=fg,rough=.3,em=fg,es=3.2)[0]; A=mat('l',col=ac,rough=.3,em=ac,es=2.6)[0]; z=.09; tube=.0115
    pad=.2; gap=.16; isz=.74 if L2 or len(L1)<9 else .66; room=W-2*pad-isz-gap; f2='ms' if f in('mo','ru','ru9','ru1','os','co','ri') else 'pl'
    h1=.40 if L2 else .5
    t=word(L1,f,1.,ext,bev,M,0); x0,x1,y0,y1=box_of(t); cap=word('H',f,1.,0,0,None); _,_,c0,c1=box_of(cap); made.remove(cap); bpy.data.objects.remove(cap)
    s=min(h1/(c1-c0),room/(x1-x0)); made.remove(t); bpy.data.objects.remove(t); n_lines=1
    if s*(c1-c0)<.25 and ' ' in L1 and not L2:                # a long name stands in two lines
        w=L1.split(' '); k_=min(range(1,len(w)),key=lambda i:abs(len(' '.join(w[:i]))-len(' '.join(w[i:])))); A1,A2=' '.join(w[:k_]),' '.join(w[k_:]); n_lines=2
        q=[word(x,f,1.,0,0,None) for x in(A1,A2)]; wd_=max(box_of(o)[1]-box_of(o)[0] for o in q); [ (made.remove(o),bpy.data.objects.remove(o)) for o in q]; s=min(.335/(c1-c0),room/wd_)
    parts=[]; tb=dict(tube=tube) if tube else {}
    if n_lines==2:
        for x,yy in((A1,.20),(A2,-.215)): o=word(x,f,s,ext,bev,M,**tb); parts.append((o,yy-(c0+c1)/2*s))
    else:
        yy=(.13 if L2 else 0); o=word(L1,f,s,ext,bev,M,**tb); parts.append((o,yy-(c0+c1)/2*s))
        if L2: s2=.20; o=word(L2,f2,s2,ext*.5,bev*.5,M if style=='stone' else A if style!='chan' or sum(ac)>1.2 or not dark else M); b_=box_of(o); wd2=b_[1]-b_[0]; kk=min(1.,room/wd2); o.scale=(kk,kk,1); parts.append((o,-.285-.05))
    wt=max((box_of(o)[1]-box_of(o)[0])*o.scale[0] for o,_ in parts); tot=isz+gap+wt; left=-tot/2
    i=emblem(ic,isz,ext,bev,A,tube*.9 if tube else 0); i.location=(left+isz/2,0,z); 
    for o,yy in parts:
        b_=box_of(o); w_=(b_[1]-b_[0])*o.scale[0]; o.location=(left+isz+gap-b_[0]*o.scale[0]+(wt-w_)*(.5 if n_lines==2 or L2 else 0),yy,z)
    if style in('halo','stone','wood'):                       # light behind the letters, thrown back by the panel
        warm=(1.,.78,.48) if sum(ac)>.0 and ac[0]>ac[2]*1.3 else (.85,.93,1.)
        gl=mat('hl',col=(0,0,0),em=warm,es={'halo':9.,'stone':3.2,'wood':3.6}[style])[0]
        for o in [i]+[p_[0] for p_ in parts[:n_lines]]:
            c=o.data.copy(); c.materials.clear(); c.materials.append(gl); c.extrude=0.; c.bevel_depth=0.; c.offset=-.004; q=add(bpy.data.objects.new('h',c)); q.location=o.location; q.location.z=.045 if style=='halo' else .012; q.hide_render=style!='halo'; q.scale=o.scale; q.rotation_euler=(0,math.pi,0) if 0 else (0,0,0); glow.append(q)
    # ---- day: soft light of the sky from above and in front, and small lamps along the top edge where such a sign has them
    lamp(-1.5,3.2,4.,(1,.97,.92),150,2.2); 
    if style in('wood','stone','halo','rib') or style=='chan' and sum(fg)<1.0:
        for x in([-1.9,-.95,0,.95,1.9] if style!='rib' else [-1.6,0,1.6]): lamp(x,H/2+.05,.34,(1.,.80,.55),{'wood':4.2,'stone':2.6,'halo':2.4,'rib':3.2,'chan':3.0}[style],.03,(x,-.15,0),1.9)
    if not os.path.exists(S+'out/'+slug+'.png'):
      sc.cycles.samples=SPP; bg.inputs[1].default_value=.95; sc.render.filepath=S+'out/'+slug+'.png'; bpy.ops.render.render(write_still=True)
    # ---- what shines at night
    for o in made:
        if o.type=='LIGHT' and o.data.type=='AREA': o.hide_render=True
        elif o.type=='LIGHT':
            if style in('stone','wood','halo','chan'): o.location=(o.location.x,.62,.95); o.rotation_euler=(Vector((o.location.x,-.05,0))-o.location).to_track_quat('-Z','Y').to_euler(); o.data.energy*={'stone':2.6,'wood':2.6,'halo':1.5,'chan':2.2}[style]; o.data.spot_size=1.5
            else: o.data.energy*=1.1
    for q in glow: q.hide_render=False
    sc.cycles.samples=max(16,SPP//4); bg.inputs[1].default_value=.0; sc.render.filepath=S+'out/'+slug+'_e.png'; bpy.ops.render.render(write_still=True)
import time
for r in ROWS:
    if os.path.exists(S+'out/'+r[0]+'_e.png') and len(a)<3: continue
    t=time.time()
    try: one(r); print(r[0],round(time.time()-t,1),flush=True)
    except Exception as x: import traceback; traceback.print_exc(); print('FAIL',r[0],x,flush=True)
