# the house fronts of Samarkand as real models, photographed straight on: colour, relief and where the glass is
import bpy,sys,math,random,os
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]; PH,OUT=a[0],a[1]; ONLY=a[2].split(',') if len(a)>2 else None
def mat(n,img=None,size=2.0,col=(1,1,1),mix=1.0,rough=.8,metal=0,bump=1.0,sat=1.0):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if img:
        tc=nt.nodes.new('ShaderNodeNewGeometry'); mp=nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1/size,)*3; sx=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Position'],sx.inputs[0]); ad=nt.nodes.new('ShaderNodeMath'); nt.links.new(sx.outputs[0],ad.inputs[0]); nt.links.new(sx.outputs[1],ad.inputs[1]); cx=nt.nodes.new('ShaderNodeCombineXYZ'); nt.links.new(ad.outputs[0],cx.inputs[0]); nt.links.new(sx.outputs[2],cx.inputs[1]); nt.links.new(cx.outputs[0],mp.inputs[0])
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{PH}/{img}_c.jpg',check_existing=True); nt.links.new(mp.outputs[0],t.inputs[0])
        mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=mix; mx.inputs[7].default_value=(*col,1); hs=nt.nodes.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=sat; nt.links.new(t.outputs[0],hs.inputs['Color']); nt.links.new(hs.outputs[0],mx.inputs[6]); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
        g=nt.nodes.new('ShaderNodeRGBToBW'); nt.links.new(t.outputs[0],g.inputs[0]); bu=nt.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=.35*bump; bu.inputs['Distance'].default_value=.02; nt.links.new(g.outputs[0],bu.inputs['Height']); nt.links.new(bu.outputs[0],b.inputs['Normal'])
    else: b.inputs['Base Color'].default_value=(*col,1)
    m['glass']=0; return m
def pane_mat():
    """shop glass: what is behind it is seen through, a little darker"""
    m=bpy.data.materials.new('pane'); m.use_nodes=True; nt=m.node_tree; t=nt.nodes.new('ShaderNodeBsdfTransparent'); t.inputs[0].default_value=(.66,.70,.71,1); nt.links.new(t.outputs[0],nt.nodes['Material Output'].inputs[0]); m['glass']=.42; return m
def reset():
    global MT
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MT={'brick':mat('brick','brick_wall_11',3.2,(2.35,2.45,2.45),sat=.80),'brick2':mat('brick2','brick_wall_11',3.2,(2.95,3.05,2.95),sat=.70),'red':mat('red','brick_wall_09',2.0),
     'plaster':mat('plaster','grey_plaster_03',3.0,(1.55,1.55,1.5),sat=.6),'clay':mat('clay','clay_plaster',3.0,(2.3,2.35,2.35),sat=.45),'old':mat('old','grey_plaster_02',3.0,(1.25,1.2,1.1)),'smooth':mat('smooth','beige_wall_002',2.0,(1.95,2.0,2.05),bump=.4,sat=.35),
     'plinth':mat('plinth','granite_tile_04',2.0,(1.25,1.22,1.18),sat=.6),'lime':mat('lime','marble_01',2.6,(1.60,1.62,1.62),bump=.5,sat=.62),'limed':mat('limed','marble_01',1.7,(1.72,1.75,1.77),bump=.3,sat=.55),'gplinth':mat('gplinth','granite_tile_03',1.6,(.95,1.0,1.08),sat=.3),'dframe':mat('dframe',col=(.055,.045,.038),rough=.4),
     'white':mat('white','beige_wall_002',1.0,(2.2,2.3,2.4),bump=.3,sat=.2),'cream':mat('cream','beige_wall_002',1.0,(2.0,1.95,1.8),sat=.4),
     'frame':mat('frame',col=(.82,.82,.80),rough=.4),'brownf':mat('brownf',col=(.20,.105,.05),rough=.5),'glass':mat('glass',col=(.035,.05,.06),rough=.05),'curtain':mat('curtain',col=(.17,.16,.14)),
     'wood':mat('wood','brown_planks_03',1.2,(.95,.75,.6)),'carved':mat('carved','brown_planks_03',.6,(1.0,.72,.5)),'green':mat('green',col=(.055,.19,.11),rough=.45),'blue':mat('blue',col=(.05,.20,.33),rough=.45),'brownm':mat('brownm',col=(.115,.045,.022),rough=.4),'silver':mat('silver',col=(.40,.41,.42),rough=.4,metal=.4),'gold':mat('gold',col=(.42,.29,.09),rough=.45,metal=.4),'paxsa':mat('paxsa','clay_plaster',3.0,(1.9,1.75,1.5),sat=.8),'iron':mat('iron',col=(.045,.045,.05),rough=.5,metal=.4),
     'pipe':mat('pipe',col=(.75,.52,.04),rough=.5),'tile':mat('tile',col=(.02,.27,.36),rough=.25),'tile2':mat('tile2',col=(.02,.09,.30),rough=.25),'dark':mat('dark',col=(.02,.02,.022)),'anth':mat('anth',col=(.040,.043,.047),rough=.4),'trav':mat('trav','marble_01',2.2,(1.50,1.46,1.40),bump=.4,sat=.50),'slat':mat('slat','brown_planks_03',.9,(1.25,.88,.60)),'terra':mat('terra','beige_wall_002',2.0,(1.32,.98,.72),bump=.4),'warm':mat('warm',col=(.90,.78,.55),rough=.4),'steel':mat('steel',col=(.55,.56,.57),rough=.35,metal=.6),'conc':mat('conc','grey_plaster_02',2.0,(1.0,1.0,1.0)),'ybrick':mat('ybrick','brick_wall_11',3.2,(3.15,3.55,3.75),sat=.95),'ybrick2':mat('ybrick2','brick_wall_11',3.2,(3.6,4.1,4.4),sat=.85),'bbrick':mat('bbrick','brick_wall_11',3.2,(1.75,1.85,1.95),sat=.85),'stucco':mat('stucco','white_stucco',2.4,(.98,.97,.94),bump=.6,sat=.7),'stuccow':mat('stuccow','white_stucco',1.6,(1.16,1.18,1.18),bump=.4,sat=.5),'worn':mat('worn','plastered_wall_03',4.0,(2.35,2.35,2.25),bump=.8,sat=.75),'dwood':mat('dwood','dark_paneled_wood',2.4,(3.2,4.4,4.0),sat=.75),'umber':mat('umber','white_stucco',2.0,(.22,.135,.09)),'dmetal':mat('dmetal',col=(.040,.028,.022),rough=.35,metal=.3),'bronze':mat('bronze',col=(.30,.20,.10),rough=.4,metal=.4),'bglass':mat('bglass',col=(.030,.155,.44),rough=.05),'alu':mat('alu','white_stucco',3.0,(1.12,1.16,1.20),bump=.05,sat=.3),'blind':mat('blind',col=(.50,.49,.45)),'shut':mat('shut','painted_metal_shutter',1.9,(1.5,1.5,1.5),sat=.5),'signb':mat('signb',col=(.012,.055,.30),rough=.35),'signr':mat('signr',col=(.42,.018,.016),rough=.35),'signg':mat('signg',col=(.015,.17,.07),rough=.35),'signy':mat('signy',col=(.75,.46,.03),rough=.35),'orange':mat('orange',col=(.75,.22,.03)),'pink':mat('pink',col=(.72,.12,.25)),'bread':mat('bread',col=(.62,.32,.10)),'leaf':mat('leaf',col=(.05,.16,.035)),'skin':mat('skin',col=(.45,.36,.27)),'pane':pane_mat()}
    MT['glass']['glass']=1; MT['bglass']['glass']=1; MT['curtain']['glass']=.6; MT['blind']['glass']=.45; MT['pane']['glass']=.42
BOXN=[0]
def box(x0,x1,z0,z1,y0,y1,m,bev=0.0):
    """x across, z up, y towards the viewer is negative"""
    BOXN[0]+=1; y1+=(BOXN[0]*7%23)*.00022      # (no two faces in the very same plane)
    v=[(x,y,z) for x in(x0,x1) for y in(-y1,-y0) for z in(z0,z1)]; f=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    me=bpy.data.meshes.new('b'); me.from_pydata(v,[],f); o=bpy.data.objects.new('b',me); me.materials.append(MT[m]); bpy.context.scene.collection.objects.link(o)
    if bev: md=o.modifiers.new('b','BEVEL'); md.width=bev; md.segments=2
    return o
def arch(x0,x1,z0,z1,kind,n=14):
    """outline of an opening: flat, round (low arc), half or lancet"""
    w=x1-x0; c=(x0+x1)/2
    if kind=='flat': return [(x0,z0),(x1,z0),(x1,z1),(x0,z1)]
    if kind=='arc': r=w*.18; R=(w*w/4+r*r)/(2*r); t=math.asin(w/2/R); return [(x0,z0),(x1,z0)]+[(c+R*math.sin(t-2*t*i/n),z1-R+R*math.cos(t-2*t*i/n)) for i in range(n+1)]
    if kind=='half': r=w/2; return [(x0,z0),(x1,z0)]+[(c+r*math.cos(math.pi*i/n),z1-r+r*math.sin(math.pi*i/n)) for i in range(n+1)]
    r=w*.62; h=w*.66; o=[(x0,z0),(x1,z0)]       # the four centred arch of the madrasas
    for i in range(n+1):
        t=i/n; o.append((x1-(w/2)*(1-math.cos(t*math.pi/2))**1.25 if t<1 else c,z1-h+h*math.sin(t*math.pi/2)**.86))
    return o+[(2*c-x,z) for x,z in o[2:-1][::-1]]
def plate(outline,holes,y,d,m):
    cu=bpy.data.curves.new('p','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; cu.extrude=d/2
    for r in [outline]+holes:
        s=cu.splines.new('POLY'); s.points.add(len(r)-1); s.use_cyclic_u=True
        for p,q in zip(s.points,r): p.co=(q[0],q[1],0,1)
    o=bpy.data.objects.new('p',cu); o.rotation_euler=(math.pi/2,0,0); o.location=(0,-(y+d/2),0); cu.materials.append(MT[m]); bpy.context.scene.collection.objects.link(o); return o
def grow(o,g):
    c=(sum(p[0] for p in o)/len(o),sum(p[1] for p in o)/len(o)); xs=[p[0] for p in o]; zs=[p[1] for p in o]; w=max(xs)-min(xs); h=max(zs)-min(zs); mx=(max(xs)+min(xs))/2; mz=min(zs)
    return [(mx+(p[0]-mx)*(w+2*g)/w,mz-(0 if g>0 else 0)+(p[1]-mz)*(h+g)/h) for p in o]
def window(x,z,w,h,kind='flat',f='frame',div=2,tr=True,deep=.22,cur=True,grille=None,seed=0):
    r=random.Random(seed*7+int(x*10)); x0,x1=x-w/2,x+w/2; o=arch(x0,x1,z,z+h,kind); inn=grow([(p[0],p[1]) for p in o],-.07); inn=[(p[0],p[1]+.05) for p in inn]
    plate(o,[inn],-deep,.07,f); box(x0-.02,x1+.02,z-.02,z+h+.02,-deep-.12,-deep-.11,'glass')
    for i in range(1,div): q=x0+w*i/div; box(q-.03,q+.03,z,z+h*(.97 if kind=='flat' else .93),-deep-.05,-deep+.045,f)
    if tr: q=z+h*.70; box(x0,x1,q-.028,q+.028,-deep-.05,-deep+.04,f)
    if cur and r.random()<.8:
        s=w*r.uniform(.14,.3); box(x0,x0+s,z,z+h,-deep-.10,-deep-.09,'curtain'); box(x1-s,x1,z,z+h,-deep-.10,-deep-.09,'curtain')
    if grille:
        n=int(w/.13)
        for i in range(1,n): q=x0+w*i/n; box(q-.008,q+.008,z+.03,z+h-.03,-.03,-.012,'iron')
        for q in(.12,.5,.88): box(x0,x1,z+h*q-.01,z+h*q+.01,-.035,-.008,'iron')
    return o
def ac(x,z):
    box(x-.42,x+.42,z,z+.58,.05,.36,'frame',.02); 
    cu=bpy.data.meshes.new('c'); import bmesh; bm=bmesh.new(); bmesh.ops.create_circle(bm,cap_ends=True,radius=.22,segments=24); bm.to_mesh(cu); o=bpy.data.objects.new('c',cu); o.rotation_euler=(math.pi/2,0,0); o.location=(x-.1,-.365,z+.29); cu.materials.append(MT['dark']); bpy.context.scene.collection.objects.link(o)
    for i in range(-3,4): box(x-.33,x+.13,z+.29+i*.06-.006,z+.29+i*.06+.006,.366,.372,'frame')
def door(x,w,h,m='carved',kind='flat',panels=(2,4)):
    x0,x1=x-w/2,x+w/2; o=arch(x0,x1,0,h,kind); box(x0,x1,0,h,-.16,-.12,m)
    n,k=panels
    for s in range(n):
        a=x0+w*s/n+.05; b=x0+w*(s+1)/n-.05
        for j in range(k):
            c=.08+(h-.12)*j/k; d=.08+(h-.12)*(j+1)/k-.07; box(a+.05,b-.05,c,d,-.12,-.095,m,.02); box(a+.12,b-.12,c+.09,d-.09,-.095,-.075,m,.02)
    box(x-.012,x+.012,0,h,-.12,-.085,'dark'); box(x-.10,x-.07,1.0,1.18,-.09,-.03,'steel'); box(x+.07,x+.10,1.0,1.18,-.09,-.03,'steel'); return o
def gate(x,w,h,m):
    x0,x1=x-w/2,x+w/2; box(x0,x1,.04,h,-.14,-.11,m); n=int(w/.18)
    for i in range(n+1): q=x0+w*i/n; box(q-.02,q+.02,.04,h,-.11,-.09,m)
    for q in(.12,h*.5,h-.1): box(x0,x1,q-.035,q+.035,-.09,-.06,m)
    box(x-.02,x+.02,.04,h,-.09,-.055,m); 
    for s in(-1,1):       # pressed frames and a rosette on each leaf
        a,b=(x0+.10,x-.10) if s<0 else (x+.10,x1-.10)
        for c,d in((.22,h*.5-.10),(h*.5+.10,h-.20)):
            for q in((a,b,c,c+.05),(a,b,d-.05,d),(a,a+.05,c,d),(b-.05,b,c,d)): box(q[0],q[1],q[2],q[3],-.10,-.07,m,.01)
        c=((a+b)/2,(h*.5+h)/2-.05); r_=min(b-a,h*.5)*.24
        for g,rr in((.018,1.0),(.014,.62)):
            cu=bpy.data.curves.new('s','CURVE'); cu.dimensions='3D'; cu.bevel_depth=g; sp=cu.splines.new('POLY'); sp.points.add(31); sp.use_cyclic_u=True
            for i in range(32): t=i/32*2*math.pi; k=r_*rr*(1+(.16*math.cos(8*t) if rr==1 else 0)); sp.points[i].co=(c[0]+k*math.cos(t),.09,c[1]+k*math.sin(t),1)
            ob=bpy.data.objects.new('s',cu); cu.materials.append(MT['gold' if m in('green','brownm') else m]); bpy.context.scene.collection.objects.link(ob)
    box(x+.06,x+.09,1.0,1.25,-.09,-.03,'steel')
    return arch(x0,x1,0,h,'flat')
def wall(W,H,holes,m,d=.35): return plate([(-.5,-.5),(W+.5,-.5),(W+.5,H+.5),(-.5,H+.5)],holes,-d,d,m)
def pipe(W,z,m='pipe',drops=()):
    for q in [z]: box(-.5,W+.5,q-.022,q+.022,.06,.105,m)
    for x in drops: box(x-.018,x+.018,0,z,.06,.10,m)
    for x in range(1,int(W),2): box(x-.02,x+.02,z-.05,z+.03,0,.07,'iron')
# ------------------------------------------------------------------ the fronts
def base(W,h,m,d=.05,gaps=()):
    x=-.5
    for a,b in sorted(gaps)+[(W+.5,W+.5)]:
        if a>x: box(x,a,-.5,h,0,d,m)
        x=max(x,b)
    for a,b in gaps: box(a,b,-.5,.10,-.2,.10,'conc')
def mah_a(W,H):      # clay plaster, carved door, a small window high up, the yellow gas pipe
    h=[door(2.1,1.5,2.45,'carved',panels=(2,4))]; h.append(window(5.7,1.35,1.25,1.35,f='brownf',grille=True,seed=1)); wall(W,H,h,'clay'); plate(grow(h[0],.16),[h[0]],0,.05,'wood'); box(5.0,6.4,1.24,1.34,0,.10,'conc'); base(W,.42,'plinth',.05,[(1.2,3.0)]); pipe(W,3.05,drops=(3.6,)); box(1.2,3.0,2.62,2.72,0,.55,'steel')
def mah_b(W,H):      # yellow brick, a painted iron gate for the car
    g=gate(2.6,3.0,2.7,'green'); w1=window(6.4,1.3,1.35,1.45,seed=2,grille=True); wall(W,H,[g,w1],'brick'); box(1.0,4.2,2.7,2.92,0,.06,'brick2'); box(5.6,7.2,1.18,1.3,0,.12,'conc'); box(5.62,7.18,2.75,2.95,0,.05,'brick2'); base(W,.36,'conc',.06,[(1.1,4.1)]); pipe(W,3.12,drops=(4.7,)); box(-.5,W+.5,3.36,3.5,0,.05,'brick2'); ac(4.95,2.0)
def mah_c(W,H):      # lime plaster, blue gate and a door, two windows
    g=gate(6.0,2.8,2.6,'blue'); d=door(1.2,1.1,2.25,'wood',panels=(1,3)); w1=window(3.1,1.4,1.2,1.3,f='frame',seed=3,grille=True); wall(W,H,[g,d,w1],'plaster'); box(2.35,3.85,1.28,1.39,0,.1,'conc'); plate(grow(w1,.13),[w1],0,.04,'white'); base(W,.5,'conc',.045,[(.65,1.75),(4.6,7.4)]); pipe(W,2.95); box(4.45,7.55,2.62,2.74,0,.35,'steel'); ac(3.1,2.8) if H>3.7 else None
def mah_up(W,H):
    a=window(1.6,.85,1.4,1.5,seed=4); b=window(4.4,.85,1.4,1.5,seed=5); wall(W,H,[a,b],'plaster')
    for x,w in((1.6,a),(4.4,b)): plate(grow(w,.14),[w],0,.05,'white'); box(x-.85,x+.85,.72,.84,0,.13,'white')
    ac(3.0,.5); box(-.5,W+.5,H-.16,H,0,.10,'white'); box(-.5,W+.5,0,.08,0,.05,'white')
def mah_d(W,H):      # whitewashed wall, a carved gate in a tiled lancet arch, a lattice window
    o=arch(1.1,4.3,0,3.42,'lancet'); g=door(2.7,2.5,2.45,'carved',panels=(4,3)); plate(o,[arch(1.45,3.95,0,2.45,'flat')],-.14,.05,'plaster')
    w1=window(6.4,1.2,1.3,1.5,'half',f='brownf',seed=6,grille=True); wall(W,H,[o,w1],'plaster'); plate(grow(o,.17),[o],0,.05,'tile'); plate(grow(o,.24),[grow(o,.17)],0,.065,'white'); plate(grow(w1,.12),[w1],0,.04,'white'); box(5.65,7.15,1.18,1.30,0,.11,'white')
    for i in range(9): x=1.62+i*.27; box(x-.05,x+.05,2.56,2.66,-.10,-.08,'tile2')
    base(W,.42,'conc',.05,[(.95,4.45)]); pipe(W,3.5-.04,drops=(4.95,)) if H>3.55 else None
def mah_e(W,H):      # burnt brick, a brown car gate and an openwork band under the eaves
    g=gate(5.3,3.1,2.7,'brownm'); d=door(1.6,1.05,2.2,'brownm',panels=(1,3)); wall(W,H,[g,d],'brick'); box(3.5,7.1,2.7,2.95,0,.07,'brick2'); box(.95,2.25,2.2,2.4,0,.06,'brick2'); base(W,.34,'conc',.05,[(1.0,2.2),(3.6,7.0)]); pipe(W,3.02,drops=(2.9,))
    n=int(W/.32)
    for i in range(n): x=(i+.5)*.32; box(x-.07,x+.07,3.16,3.30,-.05,.035,'brick2'); box(x-.035,x+.035,3.195,3.265,.035,.04,'dark')
    box(-.5,W+.5,3.36,3.7,0,.07,'brick2'); box(3.4,7.2,2.95,3.0,0,.45,'steel')
def mah_f(W,H):      # an old clay wall with a small blue door
    d=door(3.0,1.15,2.15,'blue',panels=(2,3)); w1=window(6.2,.8,1.75,.8,f='blue',div=2,tr=False,seed=8); wall(W,H,[d,w1],'paxsa'); plate(grow(d,.12),[d],0,.05,'wood'); box(5.7,6.7,1.66,1.75,0,.07,'wood'); base(W,.30,'old',.03,[(2.35,3.65)]); pipe(W,2.75); box(2.2,3.8,2.42,2.50,0,.40,'wood')
def rus(W,H,kind,doorx=None):      # the brick houses of the 1880s: arched windows, brick crowns, pilasters, a toothed cornice
    hs=[]; xs=(1.5,4.5,7.5)
    for i,x in enumerate(xs):
        if doorx==i:
            o=door(x,1.35,2.6,'carved','flat'); hs.append(arch(x-.675,x+.675,0,3.35,'half')); window(x,2.68,1.3,.62,'half',f='brownf',div=2,tr=False,deep=.14,cur=False)
        else: hs.append(window(x,1.15,1.15,2.15,kind,f='frame' if doorx is None else 'brownf',div=2,seed=10+i))
    wall(W,H,hs,'brick')
    for i,(x,h) in enumerate(zip(xs,hs)):
        plate(grow(h,.19),[h],0,.07,'brick2'); 
        if doorx!=i: box(x-.85,x+.85,1.0,1.14,0,.15,'brick2'); box(x-.7,x-.5,.62,1.0,0,.07,'brick2'); box(x+.5,x+.7,.62,1.0,0,.07,'brick2')
        top=3.3 if doorx!=i else 3.35; box(x-.16,x+.16,top-.02,top+.32,0,.13,'brick2'); box(x-.95,x+.95,top+.32,top+.42,0,.13,'brick2'); 
    for x in(0,3,6,9): box(x-.25,x+.25,.5,H-.62,0,.09,'brick'); box(x-.32,x+.32,H-.80,H-.62,0,.14,'brick2'); box(x-.30,x+.30,.5,.72,0,.13,'brick2')
    n=int(W/.25)
    for i in range(n): box(i*.25+.03,i*.25+.15,H-.50,H-.32,0,.12,'brick2')
    box(-.5,W+.5,H-.62,H-.50,0,.08,'brick2'); box(-.5,W+.5,H-.32,H-.18,0,.18,'brick2'); box(-.5,W+.5,H-.18,H+.1,0,.26,'brick2'); base(W,.5,'conc',.07,[(3.6,5.4)] if doorx==1 else [])
def rus_a(W,H): rus(W,H,'arc')
def rus_b(W,H): rus(W,H,'half',1)
def pub_a(W,H):      # stucco with lancet panels, tall windows, pilasters
    hs=[]
    for i,x in enumerate((1.5,4.5,7.5)): hs.append(window(x,.75,1.6,2.15,f='frame',div=2,seed=20+i))
    wall(W,H,hs,'smooth')
    for x,h in zip((1.5,4.5,7.5),hs):
        o=arch(x-1.08,x+1.08,.28,H-.18,'lancet'); i=arch(x-.92,x+.92,.44,H-.36,'lancet'); plate(o,[i],0,.09,'white'); box(x-.95,x+.95,.62,.74,0,.13,'white')
    for x in(0,3,6,9): box(x-.21,x+.21,-.1,H+.1,0,.13,'white')
    box(-.5,W+.5,-.1,.10,0,.16,'white'); box(-.5,W+.5,H-.08,H+.1,0,.16,'white')
def pub_b(W,H):      # the pale stone palaces round the statue: tall dark windows between pilasters, a toothed cornice, a panelled parapet
    hs=[]; xs=(1.5,4.5,7.5)
    for i,x in enumerate(xs):
        o=arch(x-.80,x+.80,1.55,6.55,'flat'); hs.append(o); inn=[(x-.72,1.63),(x+.72,1.63),(x+.72,6.47),(x-.72,6.47)]; plate(o,[inn],-.26,.08,'dframe'); box(x-.8,x+.8,1.5,6.6,-.42,-.40,'glass')
        for q in(-.24,.24): box(x+q-.025,x+q+.025,1.6,6.5,-.33,-.19,'dframe')
        for j in range(1,7): z=1.6+j*.70; box(x-.75,x+.75,z-.022,z+.022,-.33,-.20,'dframe')
        box(x-.78,x+.78,3.70,4.06,-.33,-.17,'dframe')
        if (i*7+3)%3: box(x-.75,x+.75,2.4+i*.3,6.5,-.39,-.38,'curtain')
    wall(W,H,hs,'lime',.42)
    for z in [1.0+.56*k for k in range(1,11)]:
        for q0,q1 in((-.5,.7),(2.3,3.7),(5.3,6.7),(8.3,W+.5)): box(q0,q1,z-.009,z+.009,-.004,.003,'conc')      # the joints of the blocks
    for x,h in zip(xs,hs): plate(grow(h,.15),[h],0,.07,'limed'); box(x-1.02,x+1.02,1.33,1.55,0,.17,'limed'); box(x-1.05,x+1.05,6.72,6.90,0,.15,'limed'); box(x-.16,x+.16,6.50,6.80,0,.12,'limed')
    for x in(0,3,6,9):
        for d in(-.20,.20):
            if not(-.3<x+d<W+.3): continue
            box(x+d-.15,x+d+.15,1.0,6.95,0,.15,'limed',.012); box(x+d-.10,x+d+.10,1.45,6.45,.15,.165,'lime'); box(x+d-.19,x+d+.19,1.0,1.26,0,.20,'limed',.012); box(x+d-.19,x+d+.19,6.62,6.74,0,.20,'limed',.012); box(x+d-.21,x+d+.21,6.80,6.95,0,.22,'limed',.012)
    box(-.5,W+.5,-.5,.92,0,.12,'gplinth'); box(-.5,W+.5,.92,1.0,0,.17,'gplinth',.012)
    box(-.5,W+.5,6.95,7.12,0,.20,'limed'); box(-.5,W+.5,7.12,7.42,0,.10,'lime'); n=int(W/.25)
    for i in range(-1,n+1): box(i*.25+.05,i*.25+.17,7.42,7.58,0,.24,'limed')
    box(-.5,W+.5,7.58,7.72,0,.34,'limed'); box(-.5,W+.5,7.72,7.80,0,.40,'limed')
    for x in xs: plate([(x-1.12,7.98),(x+1.12,7.98),(x+1.12,8.62),(x-1.12,8.62)],[[(x-1.02,8.08),(x+1.02,8.08),(x+1.02,8.52),(x-1.02,8.52)]],0,.05,'limed')
    for x in(0,3,6,9): box(x-.24,x+.24,7.8,8.74,0,.10,'limed')
    box(-.5,W+.5,8.74,8.86,0,.16,'limed'); box(-.5,W+.5,8.86,9.2,0,.22,'limed')
def sign(x,z,t,h,m,y=.25):
    cu=bpy.data.curves.new('t','FONT'); cu.body=t; cu.size=h; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.extrude=.012
    try: cu.font=bpy.data.fonts.load(FONT,check_existing=True)
    except Exception as e: print(e)
    o=bpy.data.objects.new('t',cu); o.rotation_euler=(math.pi/2,0,0); o.location=(x,-y,z); cu.materials.append(MT[m]); bpy.context.scene.collection.objects.link(o)
FONT='/home/user/oyin/godot/fonts/NotoSans-Bold.ttf'
def awn(x0,x1,z,h,d,m1,m2='white',n=9):
    """a sloping awning of striped cloth with a hem"""
    for i in range(n):
        a=x0+(x1-x0)*i/n; b=x0+(x1-x0)*(i+1)/n; me=bpy.data.meshes.new('a'); v=[(a,-.02,z),(b,-.02,z),(b,-d,z-h),(a,-d,z-h),(b,-d,z-h-.16),(a,-d,z-h-.16),(a,-.02,z-.03),(b,-.02,z-.03),(b,-d+.02,z-h-.03),(a,-d+.02,z-h-.03)]; f=[(0,3,2,1),(3,5,4,2),(6,7,8,9)]
        if i==0: f.append((0,6,9,3))
        if i==n-1: f.append((1,2,8,7))
        me.from_pydata(v,[],f); o=bpy.data.objects.new('a',me); me.materials.append(MT[m1 if i%2==0 else m2]); bpy.context.scene.collection.objects.link(o)
def shopwin(x0,x1,z0,z1,door_=None,f='frame',lit=0):
    """a wide shop window with goods on shelves behind it"""
    r=random.Random(int(x0*100)+lit); box(x0,x1,z0,z1,-1.3,-1.28,'cream'); box(x0,x1,z0-.02,z0,-1.3,0,'conc')
    for k in range(3):
        z=z0+.35+k*.55
        if z>z1-.4: break
        box(x0,x1,z-.02,z,-1.15,-.75,'wood'); x=x0+.05
        while x<x1-.2: w=r.uniform(.07,.2); h=r.uniform(.14,.36); box(x,x+w,z,z+h,-1.05,-.85,r.choice(['tile','tile2','green','gold','red','white','brownm','blue','frame'])); x+=w+r.uniform(.01,.06)
    for q in(x0,x1): box(q-.035,q+.035,z0,z1,-.12,-.04,f)
    for q in(z0,z1): box(x0,x1,q-.035,q+.035,-.12,-.04,f)
    n=max(1,round((x1-x0)/1.4))
    for i in range(1,n): q=x0+(x1-x0)*i/n; box(q-.025,q+.025,z0,z1,-.12,-.05,f)
    box(x0,x1,z1-.55,z1-.51,-.12,-.05,f)
    if door_: a,b=door_; box(a-.04,a+.04,0,z1,-.12,-.02,f); box(b-.04,b+.04,0,z1,-.12,-.02,f); box(a,b,0,.18,-.11,-.05,f); box((a+b)/2-.03,(a+b)/2+.03,0,z1-.5,-.11,-.05,f); box((a+b)/2+.08,(a+b)/2+.11,.9,1.5,-.05,.0,'steel')
def shop1(i,t,c,wallm,f):
    def g(W,H):
        a,b=.35,W-.35; wall(W,H,[[(a,0),(b,0),(b,2.75),(a,2.75)]],wallm,.3); d=(a+.35+(i%2)*(b-a-1.9),a+1.55+(i%2)*(b-a-1.9))
        for u,v in((a,d[0]),(d[1],b)):
            if v-u>.05: box(u,v,0,.42,-.12,-.02,wallm if i%2 else 'plinth')
        box(d[0],d[1],.18,.42,-.12,-.08,'glass'); shopwin(a,b,.42,2.72,d,f,i); box(a-.12,b+.12,2.80,3.46,0,.24,c); box(a-.12,b+.12,3.46,3.50,0,.27,'steel'); sign((a+b)/2,3.13,t,.36 if len(t)<13 else .31,'frame' if c not in('white','cream') else 'brownm'); box(d[0]-.1,d[1]+.1,0,.14,0,.75,'conc')
        if i%3!=1: awn(a-.05,b+.05,2.78,.42,1.05,c if c!='white' else 'red')
        else: box(a-.1,b+.1,2.70,2.80,0,.85,'steel')
        for k in range(int((b-a)/.55)): q=a+.2+k*.55; box(q,q+.05,3.52,3.56,.2,.42,'dark')
        box(-.5,W+.5,H-.12,H+.1,0,.12,'white')
    return g
SHOPS=[(t,c,('smooth','lime','brick')[k//3],('frame','dframe','brownf')[k//3]) for k,(t,c) in enumerate((('NON','brownm'),('DORIXONA','green'),('SARTAROSHXONA','tile2'),('OZIQ-OVQAT','blue'),('GULLAR','white'),('TELEFONLAR','dark'),('CHOYXONA','tile'),('MATO VA ATLAS','brownm'),('ESDALIKLAR','tile2')))]
def dom(W,H,seed,wallm,joints,balc,out=.85):      # the panel blocks of the 1970s: loggias glazed each in its own way, laundry, air conditioners
    r=random.Random(seed); hs=[]; fl=3; fh=H/fl; bay=W/4
    for k in range(fl):
        for i in range(4):
            x=(i+.5)*bay; z=k*fh
            if i in balc: hs.append([(x-1.45,z+.16),(x+1.45,z+.16),(x+1.45,z+fh-.22),(x-1.45,z+fh-.22)])
            else: hs.append(window(x,z+.92,1.45,1.42,f=r.choice(['frame','frame','brownf']),div=r.choice([2,3]),seed=seed*31+k*7+i)); box(x-.8,x+.8,z+.82,z+.92,0,.09,'steel')
    wall(W,H,hs,wallm)
    for k in range(fl):
        for i in balc:
            x=(i+.5)*bay; z=k*fh; o_=out; box(x-1.45,x+1.45,z+.1,z+fh-.2,-.62,-.57,wallm); box(x-.9,x-.1,z+.2,z+2.3,-.57,-.52,'frame'); box(x-.8,x-.2,z+1.0,z+2.2,-.52,-.50,'glass'); pm=r.choice(['conc','cream','smooth','blue','silver']); box(x-1.5,x+1.5,z+.12,z+1.02,o_,o_+.07,pm); box(x-1.5,x-1.44,z+.12,z+1.02,0,o_,pm); box(x+1.44,x+1.5,z+.12,z+1.02,0,o_,pm); box(x-1.54,x+1.54,z-.02,z+.12,0,o_+.10,'conc'); box(x-1.52,x+1.52,z+1.02,z+1.09,o_-.05,o_+.12,'conc')
            if k==fl-1: box(x-1.54,x+1.54,z+fh-.20,z+fh-.08,0,o_+.12,'conc')
            t=r.random(); f=r.choice(['frame','frame','brownf','silver'])
            if t<.72:
                box(x-1.44,x+1.44,z+1.09,z+fh-.16,o_-.02,o_-.01,'glass'); box(x-1.46,x-1.44,z+1.09,z+fh-.16,0,o_,'glass'); box(x+1.44,x+1.46,z+1.09,z+fh-.16,0,o_,'glass')
                for q in range(5): u=x-1.42+q*.71; box(u-.03,u+.03,z+1.09,z+fh-.16,o_-.03,o_+.05,f)
                box(x-1.44,x+1.44,z+1.95,z+2.0,o_-.03,o_+.05,f); box(x-1.44,x+1.44,z+fh-.26,z+fh-.16,o_-.03,o_+.05,f)
                if r.random()<.6: box(x-1.3,x-.2,z+1.15,z+fh-.3,o_-.12,o_-.10,'curtain')
            else:
                for q in range(6): u=x-1.2+q*.42; box(u,u+.34,z+1.25,z+2.05-r.random()*.25,o_+.10,o_+.11,r.choice(['white','tile2','red','cream','blue']))
                box(x-1.4,x+1.4,z+2.05,z+2.07,o_+.10,o_+.11,'iron')
        for i in range(4):
            if i not in balc and r.random()<.55: ac((i+.5)*bay+1.25,k*fh+.95)
    if joints:
        for k in range(fl+1): box(-.5,W+.5,k*fh-.02,k*fh+.02,-.01,.006,'conc')
        for i in range(5): box(i*bay-.02,i*bay+.02,-.5,H+.5,-.01,.006,'conc')
def dom_a(W,H): dom(W,H,5,'smooth',True,(1,2))
def dom_b(W,H): dom(W,H,9,'brick',False,(0,3))
def sac_a(W,H):      # burnt brick with a row of blind arches and a band of tile
    hs=[]
    for x in(2,6): hs.append(arch(x-1.35,x+1.35,.5,4.0,'lancet'))
    wall(W,H,hs,'brick',.35); box(-.5,W+.5,-.5,H+.5,-.5,-.36,'brick2')
    for x,h in zip((2,6),hs):
        plate(arch(x-1.55,x+1.55,.35,4.2,'lancet'),[h],0,.05,'tile'); w=arch(x-.5,x+.5,1.2,2.9,'lancet'); plate(w,[],-.36,.03,'tile2'); 
        for i in range(5):
            for j in range(9): 
                if (i+j)%2==0: q=x-.4+i*.2; r=1.35+j*.16; box(q-.045,q+.045,r-.045,r+.045,-.33,-.31,'white')
    box(-.5,W+.5,4.42,4.86,0,.04,'tile2'); n=int(W/.4)
    for i in range(n): x=i*.4+.2; box(x-.07,x+.07,4.5,4.78,.04,.055,'white'); box(x-.16,x+.16,4.61,4.67,.04,.055,'tile')
    for q in(4.36,4.86): box(-.5,W+.5,q,q+.06,0,.09,'brick2')
def plain(m,plinth=None):
    def f(W,H): wall(W,H,[],m)
    return f
FR={'mah_a':(mah_a,8,3.6),'mah_b':(mah_b,8,3.6),'mah_c':(mah_c,8,3.6),'mah_up':(mah_up,6,3.1),'mah_d':(mah_d,8,3.6),'mah_e':(mah_e,8,3.6),'mah_f':(mah_f,8,3.6),'rus_a':(rus_a,9,4.6),'rus_b':(rus_b,9,4.6),'pub_a':(pub_a,9,3.8),'pub_b':(pub_b,9,9.0),**{f'shop{k}':(shop1(k,*q),4.5,3.9) for k,q in enumerate(SHOPS)},'dom_a':(dom_a,13.2,8.4),'dom_b':(dom_b,13.2,8.4),'sac_a':(sac_a,8,5),'mah_plain':(plain('clay'),6,6),'rus_plain':(plain('ybrick'),6,6),'pub_plain':(plain('smooth'),6,6)}
def slats(x0,x1,z0,z1,y=.03,step=.11,m='slat',up=True):
    """a panel of narrow timbers"""
    box(x0,x1,z0,z1,0,y,'dark')
    if up:
        n=int(round((x1-x0)/step))
        for i in range(n): q=x0+(i+.5)*(x1-x0)/n; box(q-step*.33,q+step*.33,z0,z1,y,y+.045,m)
    else:
        n=int(round((z1-z0)/step))
        for i in range(n): q=z0+(i+.5)*(z1-z0)/n; box(x0,x1,q-step*.36,q+step*.36,y,y+.045,m)
def pane(x0,x1,z0,z1,n=2,deep=.20,tr=None,seed=0,m='anth'):
    """a wide modern window in a thin dark frame"""
    r=random.Random(seed); o=[(x0,z0),(x1,z0),(x1,z1),(x0,z1)]; plate(o,[[(x0+.06,z0+.06),(x1-.06,z0+.06),(x1-.06,z1-.06),(x0+.06,z1-.06)]],-deep,.08,m); box(x0-.02,x1+.02,z0-.02,z1+.02,-deep-.12,-deep-.11,'glass')
    for i in range(1,n): q=x0+(x1-x0)*i/n; box(q-.03,q+.03,z0,z1,-deep-.05,-deep+.05,m)
    if tr: box(x0,x1,z0+tr-.03,z0+tr+.03,-deep-.05,-deep+.05,m)
    if r.random()<.75: s=(x1-x0)*r.uniform(.12,.26); box(x0,x0+s,z0,z1,-deep-.10,-deep-.09,'curtain')
    return o
def joints(W,z0,z1,hz,xs,skip=()):
    z=z0
    while z<z1:
        x=-.5
        for a,b in list(skip)+[(W+.5,W+.5)]:
            if a>x: box(x,a,z-.006,z+.006,-.004,.003,'conc')
            x=max(x,b)
        z+=hz
def mod_a(W,H):      # a new low house: pale travertine, wide dark windows, a timber panel by the door, a flat canopy
    hs=[pane(.55,2.85,.62,2.95,2,tr=1.75,seed=3),[(4.05,0),(5.25,0),(5.25,2.45),(4.05,2.45)],pane(6.25,8.55,.62,2.95,2,tr=1.75,seed=8)]; wall(W,H,hs,'trav',.40)
    box(4.05,5.25,0,2.45,-.22,-.16,'anth'); box(4.20,4.44,.35,2.2,-.16,-.13,'glass'); box(5.02,5.06,.8,1.7,-.16,-.06,'steel')
    slats(3.18,3.95,0,3.05); slats(5.35,5.95,0,3.05); box(3.0,6.1,3.05,3.23,0,1.05,'anth'); box(3.05,6.05,3.02,3.05,.1,.95,'warm')
    for a,b in((.55,2.85),(6.25,8.55)): box(a-.10,b+.10,.50,.62,0,.14,'conc'); box(a-.10,b+.10,2.95,3.05,0,.14,'anth')
    base(W,.42,'gplinth',.05,[(4.0,5.3)]); box(-.5,W+.5,H-.26,H-.20,0,.05,'conc'); box(-.5,W+.5,H-.10,H+.1,0,.16,'anth')
def mod_b(W,H):      # the street side of a new courtyard house: stone posts, a dark slatted gate, a door, pale brick
    hs=[[(.6,0),(4.0,0),(4.0,2.62),(.6,2.62)],[(4.75,0),(5.75,0),(5.75,2.3),(4.75,2.3)],pane(6.65,8.45,1.35,2.45,2,seed=5)]; wall(W,H,hs,'cream',.38)
    box(.6,4.0,.05,2.62,-.20,-.17,'dark'); n=17
    for i in range(n): z=.10+i*(2.50/n); box(.64,3.96,z,z+.115,-.17,-.12,'anth')
    box(2.27,2.33,.05,2.62,-.12,-.10,'anth'); box(4.75,5.75,0,2.3,-.20,-.16,'anth'); box(4.88,5.62,.25,2.1,-.16,-.13,'slat'); box(5.60,5.64,.85,1.35,-.16,-.06,'steel')
    for x in(.38,4.36,6.10): box(x-.21,x+.21,0,H-.1,0,.12,'trav',.01)
    for x in(4.36,6.10): box(x-.07,x+.07,2.02,2.26,.12,.22,'anth'); box(x-.05,x+.05,2.05,2.23,.22,.225,'warm')
    box(6.55,8.55,1.25,1.35,0,.12,'conc'); box(4.55,5.95,2.46,2.58,0,.62,'anth'); base(W,.38,'gplinth',.05,[(.55,4.05),(4.7,5.8)]); box(-.5,W+.5,H-.14,H+.1,0,.16,'conc')
def mod_up(W,H):      # the floor above: tall windows with a sheet of glass before them, timber between
    hs=[pane(.6,2.4,.12,2.55,2,seed=1),pane(3.35,5.65,.75,2.55,3,seed=2),pane(6.6,8.4,.12,2.55,2,seed=6)]; wall(W,H,hs,'trav',.38)
    for a,b in((.6,2.4),(6.6,8.4)): box(a-.05,b+.05,.05,.12,0,.16,'anth'); box(a,b,.12,1.05,.06,.075,'glass'); box(a-.03,b+.03,1.05,1.09,.04,.10,'steel'); slats(b+.12,b+.66,.02,2.65)
    box(3.25,5.75,.65,.75,0,.13,'conc'); box(-.5,W+.5,H-.30,H-.24,0,.05,'conc'); box(-.5,W+.5,H-.10,H+.1,0,.14,'anth')
def mod_dom(W,H,fl=3,wm='cream'):      # the flats done up: smooth cream and terracotta, every loggia glazed the same way
    fh=H/fl; bay=W/4; hs=[]; balc=(1,2)
    for k in range(fl):
        for i in range(4):
            x=(i+.5)*bay; z=k*fh
            if i in balc: hs.append([(x-1.5,z+.12),(x+1.5,z+.12),(x+1.5,z+fh-.16),(x-1.5,z+fh-.16)])
            else: hs.append(pane(x-.85,x+.85,z+.82,z+2.36,2,seed=k*7+i)); box(x-.92,x+.92,z+.74,z+.82,0,.10,'conc')
    wall(W,H,hs,wm)
    for i in(0,3):
        x=(i+.5)*bay
        for k in range(fl+1): a=max(-.5,(k-1)*fh+2.40); b=min(H+.5,k*fh+.74); box(x-.92,x+.92,a,b,0,.03,'terra')
    for k in range(fl):
        z=k*fh; box(bay-.02,3*bay+.02,z-.08,z+.12,0,.98,'conc')
        for i in balc:
            x=(i+.5)*bay; box(x-1.5,x+1.5,z+.1,z+fh-.1,-.62,-.57,'smooth'); box(x-1.6,x+1.6,z+.12,z+.98,.80,.86,'trav' if (k+i)%2 else 'terra'); box(x-1.6,x+1.6,z+.98,z+fh-.08,.80,.81,'glass')
            for q in range(5): u=x-1.6+q*.8; box(u-.025,u+.025,z+.98,z+fh-.08,.78,.88,'anth')
            box(x-1.6,x+1.6,z+.98,z+1.04,.78,.88,'anth'); box(x-1.6,x+1.6,z+fh-.14,z+fh-.08,.78,.88,'anth')
            if (k*3+i)%4: box(x-1.4,x-.4,z+1.05,z+fh-.2,.68,.70,'curtain')
        for q in(bay,2*bay,3*bay): box(q-.05,q+.05,z+.1,z+fh-.08,0,.90,'smooth')
    box(bay-.02,3*bay+.02,H-.08,H+.06,0,.98,'conc')
FR.update({'mod_a':(mod_a,9,3.8),'mod_b':(mod_b,9,3.6),'mod_up':(mod_up,9,3.2),'mod_dom':(mod_dom,13.2,8.4)})
# ------------------------------------------------------------------ after the street photographs: what really stands along Samarkand's streets
def steps(x0,x1,n=3,rise=.13,go=.28,m='conc'):
    for i in range(n): box(x0-.0*i,x1,i*rise,(i+1)*rise,-.05,go*(n-i),m,.01)
def rim(x0,x1,z0,z1,w,d,m,sill=True):
    """a plain raised frame round an opening"""
    box(x0-w,x0,z0,z1,0,d,m); box(x1,x1+w,z0,z1,0,d,m); box(x0-w,x1+w,z1,z1+w,0,d,m)
    if sill: box(x0-w-.05,x1+w+.05,z0-.10,z0,0,d+.06,m)
def win(x0,x1,z0,z1,n=2,f='frame',g='glass',tr=.72,deep=.20,cur=None,seed=0,blind=False,grille=False):
    """a window as they are put in today: white or brown plastic, a small leaf above"""
    r=random.Random(seed*13+int(x0*10)); o=[(x0,z0),(x1,z0),(x1,z1),(x0,z1)]; plate(o,[[(x0+.075,z0+.075),(x1-.075,z0+.075),(x1-.075,z1-.075),(x0+.075,z1-.075)]],-deep,.08,f); box(x0-.02,x1+.02,z0-.02,z1+.02,-deep-.12,-deep-.11,g)
    for i in range(1,n): q=x0+(x1-x0)*i/n; box(q-.045,q+.045,z0,z1,-deep-.05,-deep+.06,f)
    if tr: q=z0+(z1-z0)*tr; box(x0,x1,q-.035,q+.035,-deep-.05,-deep+.05,f)
    if blind:
        for i in range(n):
            a=x0+(x1-x0)*i/n+.06; b=x0+(x1-x0)*(i+1)/n-.06; h=(z1-z0)*r.choice((.35,.55,.8,.95)); box(a,b,z1-h,z1,-deep-.10,-deep-.09,'blind')
            for k in range(int(h/.09)): box(a,b,z1-k*.09-.012,z1-k*.09,-deep-.09,-deep-.085,'curtain')
    elif cur!=False and r.random()<.85:
        s=(x1-x0)*r.uniform(.16,.34); box(x0,x0+s,z0,z1,-deep-.10,-deep-.09,'curtain'); box(x1-s*.8,x1,z0,z1,-deep-.10,-deep-.09,'curtain')
    if grille:
        m=int((x1-x0)/.14)
        for i in range(1,m): q=x0+(x1-x0)*i/m; box(q-.007,q+.007,z0+.02,z1-.02,-.05,-.035,'iron')
        for q in(.08,.36,.64,.92): box(x0,x1,z0+(z1-z0)*q-.008,z0+(z1-z0)*q+.008,-.055,-.03,'iron')
    return o
def dent(W,z,h=.12,st=.26,d=.16,m='stuccow'):
    for i in range(-1,int(W/st)+1): box(i*st+.05,i*st+.05+st*.52,z,z+h,0,d,m)
def lampw(x,z):
    box(x-.05,x+.05,z,z+.10,0,.14,'dmetal'); box(x-.07,x+.07,z+.10,z+.36,.05,.19,'warm'); box(x-.09,x+.09,z+.36,z+.41,.03,.21,'dmetal')
def meter(x,z): box(x-.17,x+.17,z,z+.46,0,.16,'silver',.01); box(x-.12,x+.12,z+.22,z+.38,.16,.165,'glass')
def dish(x,z):
    import bmesh; me=bpy.data.meshes.new('d'); bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=16,v_segments=8,radius=.42)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.z>-.24],context='VERTS'); bm.to_mesh(me); o=bpy.data.objects.new('d',me); o.rotation_euler=(math.radians(62),0,math.radians(-14)); o.location=(x,-.62,z+.1); me.materials.append(MT['frame']); bpy.context.scene.collection.objects.link(o); box(x-.025,x+.025,z-.10,z+.05,0,.42,'silver')
def forged(x,w,h):
    """the dark forged gate every second house has: pressed panels, bronze leaves, spear heads"""
    x0,x1=x-w/2,x+w/2; box(x0,x1,.05,h,-.16,-.12,'dmetal'); 
    for s in(-1,1):
        a,b=(x0+.06,x-.04) if s<0 else (x+.04,x1-.06)
        for q in((a,a+.07,.08,h-.04),(b-.07,b,.08,h-.04),(a,b,.08,.16),(a,b,h*.40,h*.40+.07),(a,b,h*.78,h*.78+.07),(a,b,h-.11,h-.04)): box(q[0],q[1],q[2],q[3],-.12,-.075,'dmetal',.01)
        for c,d in((.20,h*.40-.05),(h*.40+.12,h*.78-.05)):
            box(a+.14,b-.14,c+.05,d-.05,-.12,-.09,'dmetal',.03); m=((a+b)/2,(c+d)/2); k=min(b-a-.4,d-c-.25)*.5
            for g,rr in((.020,1.0),(.016,.55)):
                cu=bpy.data.curves.new('s','CURVE'); cu.dimensions='3D'; cu.bevel_depth=g; sp=cu.splines.new('POLY'); sp.points.add(47); sp.use_cyclic_u=True
                for i in range(48): t=i/48*2*math.pi; q=k*rr*(1+.20*math.cos(4*t)); sp.points[i].co=(m[0]+q*math.cos(t),.085,m[1]+q*math.sin(t)*1.0,1)
                ob=bpy.data.objects.new('s',cu); cu.materials.append(MT['bronze']); bpy.context.scene.collection.objects.link(ob)
            for i in range(8): t=i/8*2*math.pi; u,v=m[0]+k*.78*math.cos(t),m[1]+k*.78*math.sin(t); box(u-.03,u+.03,v-.045,v+.045,-.09,-.06,'bronze')
        n=int((b-a)/.13)
        for i in range(n): q=a+.09+(b-a-.18)*(i+.5)/n; box(q-.012,q+.012,h*.78+.07,h-.11,-.12,-.09,'bronze')
    box(x-.03,x+.03,.05,h,-.12,-.07,'dmetal'); box(x+.07,x+.10,1.0,1.32,-.075,-.02,'bronze'); return arch(x0,x1,0,h,'flat')
def dbl(x,w,h,m='umber',top=.5):
    """a panelled double door with a light above"""
    x0,x1=x-w/2,x+w/2; z=h-top; box(x0,x1,0,z,-.24,-.19,m); box(x0,x1,z,z+.08,-.24,-.13,'dframe'); box(x0,x1,z+.08,h,-.26,-.25,'glass')
    for s in(0,1):
        a=x0+s*w/2+.05; b=a+w/2-.10
        for c,d in((.12,.82),(.95,z-.10)): box(a+.06,b-.06,c,d,-.19,-.165,'umber',.015); box(a+.13,b-.13,c+.08,d-.08,-.165,-.14,'umber',.015)
    box(x-.012,x+.012,0,z,-.19,-.15,'dark'); box(x-.11,x-.075,.9,1.35,-.17,-.10,'bronze'); box(x+.075,x+.11,.9,1.35,-.17,-.10,'bronze'); return [(x0,0),(x1,0),(x1,h),(x0,h)]
def kv_a(W,H):      # the pale stone houses of Bo'stonsaroy street: a high dark plinth, pilasters, wide windows, a door up three steps
    hs=[win(.62,2.38,1.0,3.05,2,'dframe',tr=.74,seed=1,blind=True),dbl(4.5,1.5,2.95),win(6.62,8.38,1.0,3.05,2,'dframe',tr=.74,seed=4)]; wall(W,H,hs,'trav',.36)
    for z in [.80+.36*k for k in range(9)]:
        for a,b in((-.5,.45),(2.55,3.55),(5.45,6.45),(8.55,W+.5)): box(a,b,z-.008,z+.008,-.012,.002,'conc')
    for a,b in((.62,2.38),(6.62,8.38)): rim(a,b,1.0,3.05,.14,.07,'limed'); box((a+b)/2-.12,(a+b)/2+.12,3.05,3.30,0,.12,'limed')
    rim(3.75,5.25,0,2.95,.16,.09,'limed',False); steps(3.55,5.45); box(3.45,5.55,3.12,3.22,0,.95,'dmetal'); box(3.5,5.5,3.09,3.12,.05,.90,'pane')
    for x in(0,3,6,9): box(x-.24,x+.24,.80,H-.34,0,.11,'limed',.01); box(x-.29,x+.29,H-.46,H-.34,0,.17,'limed'); box(x-.29,x+.29,.80,.98,0,.16,'limed')
    base(W,.80,'gplinth',.09,[(3.5,5.5)]); box(-.5,W+.5,H-.34,H-.20,0,.12,'limed'); box(-.5,W+.5,H-.20,H+.1,0,.24,'limed'); lampw(3.38,2.3); lampw(5.62,2.3); ac(2.98,3.0) if False else None
def kv_up(W,H):
    hs=[win(x-.72,x+.72,.62,2.55,2,'frame',tr=.70,seed=3+i,blind=i==1) for i,x in enumerate((1.5,4.5,7.5))]; wall(W,H,hs,'trav',.34)
    for z in [.36*k for k in range(1,8)]:
        for a,b in((-.5,.62),(2.38,3.62),(5.38,6.62),(8.38,W+.5)): box(a,b,z-.008,z+.008,-.012,.002,'conc')
    for i,x in enumerate((1.5,4.5,7.5)):
        rim(x-.72,x+.72,.62,2.55,.13,.07,'limed'); box(x-.92,x+.92,2.68,2.78,0,.15,'limed'); box(x-.10,x+.10,2.50,2.70,0,.11,'limed')
        box(x-.70,x+.70,.12,.48,0,.045,'limed')
    for x in(0,3,6,9): box(x-.24,x+.24,-.1,H-.56,0,.11,'limed',.01); box(x-.30,x+.30,H-.68,H-.56,0,.18,'limed')
    box(-.5,W+.5,H-.56,H-.42,0,.13,'limed'); dent(W,H-.42,.13,.27,.22,'limed'); box(-.5,W+.5,H-.29,H-.16,0,.32,'limed'); box(-.5,W+.5,H-.16,H+.1,0,.40,'limed'); ac(3.02,.35)
def bb9(W,H):      # two storeys at a busy corner: eating houses below under a dark canopy, tall sky-blue windows above between paired pilasters
    hs=[[(a,.0),(a+2.45,.0),(a+2.45,2.85),(a,2.85)] for a in(.28,3.28,6.28)]; up=[win(x-.82,x+.82,4.75,7.75,2,'frame','bglass',tr=.72,deep=.16,cur=False) for x in(1.5,4.5,7.5)]; wall(W,H,hs+up,'trav',.40)
    for i,a in enumerate((.28,3.28,6.28)):
        b=a+2.45; r=random.Random(i)
        if not os.environ.get('FDEF'): li=bpy.data.lights.new('i','AREA'); li.energy=40; li.size=1.2; li.color=(1,.88,.70); lo=bpy.data.objects.new('i',li); lo.location=(a+1.2,1.0,2.7); bpy.context.scene.collection.objects.link(lo)
        if 1: box(a,b,0,3.2,-2.2,-2.18,'skin'); box(a,b,0,1.0,-2.18,-2.15,'slat'); box(a,b,0,.03,-2.2,0,'conc'); box(a+.3,b-.3,1.35,2.05,-2.18,-2.14,('signy','leaf','signr')[i])
        for k in range(3): x=a+.4+k*.8; box(x-.3,x+.3,.70,.74,-1.6,-1.0,'slat'); box(x-.03,x+.03,0,.7,-1.33,-1.27,'dark'); box(x-.38,x-.28,0,.95,-1.5,-1.1,'slat'); box(x+.28,x+.38,0,.95,-1.5,-1.1,'slat'); box(x-.07,x+.07,2.0,2.2,-1.4,-1.2,'warm')
        box(a,b,0,.42,-.14,-.06,'umber'); box(a,b,.42,2.85,-.11,-.105,'pane')
        for q in(a,a+.82,a+1.63,b): box(q-.04,q+.04,0,2.85,-.14,-.03,'dframe')
        for z in(.42,2.25,2.82): box(a,b,z-.035,z+.035,-.14,-.04,'dframe')
        if i==1: box(a+.86,a+1.59,.05,2.2,-.12,-.09,'pane'); box(a+1.48,a+1.52,.9,1.5,-.06,.0,'bronze'); steps(a+.7,a+1.75,1)
    for x in(0,3,6,9): box(x-.27,x+.27,0,3.0,0,.10,'umber',.01); box(x-.31,x+.31,0,.55,0,.14,'gplinth')
    box(-.5,W+.5,2.98,3.62,0,.16,'umber'); sign(4.5,3.30,'MILLIY TAOMLAR',.36,'warm',.17); box(-.5,W+.5,2.86,2.96,0,1.25,'dmetal'); 
    for x in(.0,2.25,4.5,6.75,9): box(x-.02,x+.02,2.90,3.45,.02,.06,'dmetal')
    box(-.5,W+.5,3.62,3.80,0,.22,'limed'); box(-.5,W+.5,3.80,4.05,0,.10,'limed')
    for x in(1.5,4.5,7.5):
        rim(x-.82,x+.82,4.75,7.75,.16,.09,'limed'); box(x-1.0,x+1.0,4.18,4.60,0,.05,'limed'); box(x-1.12,x+1.12,7.93,8.05,0,.16,'limed'); box(x-.14,x+.14,7.70,7.95,0,.13,'limed')
    for x in(0,3,6,9):
        for d in(-.18,.18):
            if -.3<x+d<W+.3: box(x+d-.12,x+d+.12,4.2,8.05,0,.12,'limed',.012); box(x+d-.16,x+d+.16,7.95,8.10,0,.17,'limed'); box(x+d-.16,x+d+.16,4.05,4.30,0,.16,'limed')
    box(-.5,W+.5,8.10,8.22,0,.14,'limed'); dent(W,8.22,.14,.28,.24,'limed'); box(-.5,W+.5,8.36,8.50,0,.36,'limed'); box(-.5,W+.5,8.50,8.60,0,.42,'limed')
    for x in(1.5,4.5,7.5): box(x-1.1,x+1.1,8.68,8.92,0,.06,'limed')
    box(-.5,W+.5,8.94,9.2,0,.12,'limed')
def yb_a(W,H):      # yellow brick by the road out of town: a brown foot, windows behind bars, an iron door up two steps
    hs=[win(.7,2.5,1.15,2.75,2,'brownf',tr=.72,seed=2,grille=True),[(3.45,0),(4.55,0),(4.55,2.45),(3.45,2.45)],win(5.5,7.3,1.15,2.75,2,'brownf',tr=.72,seed=7,grille=True,blind=True)]; wall(W,H,hs,'ybrick',.32)
    box(3.45,4.55,0,2.45,-.20,-.15,'brownm'); 
    for c,d in((.15,1.0),(1.12,2.3)): box(3.58,4.42,c,d,-.15,-.125,'brownm',.02); box(3.70,4.30,c+.12,d-.12,-.125,-.10,'brownm',.02)
    box(4.34,4.38,.95,1.25,-.13,-.06,'steel'); steps(3.25,4.75,2)
    for a,b in((.7,2.5),(5.5,7.3)): box(a-.08,b+.08,1.05,1.15,0,.11,'conc'); box(a-.12,b+.12,2.75,2.98,0,.05,'ybrick2')
    box(3.3,4.7,2.45,2.68,0,.05,'ybrick2'); box(3.2,4.8,2.74,2.80,0,.80,'brownm'); base(W,.55,'umber',.06,[(3.3,4.7)]); box(-.5,W+.5,3.22,3.30,0,.05,'ybrick2'); box(-.5,W+.5,3.42,3.50,0,.05,'ybrick2'); pipe(W,3.12,drops=(2.95,)); meter(5.05,1.35); ac(1.6,2.99) if False else None
def yb_up(W,H):
    hs=[win(1.15,2.85,.75,2.25,2,'brownf',tr=None,seed=3),win(5.15,6.85,.75,2.25,2,'brownf',tr=None,seed=5)]; wall(W,H,hs,'ybrick',.32)
    for a,b in((1.15,2.85),(5.15,6.85)):
        for q in((a-.55,a-.43,.35,2.72),(b+.43,b+.55,.35,2.72),(a-.55,b+.55,2.60,2.72),(a-.55,b+.55,.35,.47)): box(*q,0,.05,'ybrick2')
        box(a-.10,b+.10,.65,.75,0,.11,'conc'); box(a-.1,b+.1,2.25,2.45,0,.05,'ybrick2')
    for x in(0,4,8): box(x-.19,x+.19,-.1,H-.18,0,.06,'ybrick2')
    box(-.5,W+.5,H-.30,H-.12,0,.08,'ybrick2'); box(-.5,W+.5,H-.12,H+.1,0,.22,'umber'); ac(4.0,.7)
def kb_a(W,H):      # brown brick with a forged gate, a white plastic window beside it
    g=forged(5.15,3.3,2.75); w=win(.95,2.45,1.35,2.65,2,'frame',tr=None,seed=6,grille=True); wall(W,H,[g,w],'bbrick',.34)
    for a,b,c,d in((3.35,3.5,0,2.95),(6.8,6.95,0,2.95),(3.35,6.95,2.80,2.98)): box(a,b,c,d,0,.09,'brick2')
    box(.82,2.58,1.24,1.35,0,.12,'conc'); box(.85,2.55,2.65,2.86,0,.05,'brick2'); base(W,.42,'conc',.05,[(3.35,6.95)]); box(3.2,7.1,3.0,3.07,0,.75,'umber'); box(-.5,W+.5,3.36,3.7,0,.06,'brick2'); pipe(W,3.22,drops=(2.95,)); meter(7.45,1.3); lampw(7.42,2.2)
    for i in range(int(W/.24)): box(i*.24+.02,i*.24+.13,3.26,3.36,0,.05,'brick2')
def kb_up(W,H):
    hs=[win(1.0,2.9,.80,2.20,3,'frame',tr=None,seed=8),win(5.1,7.0,.80,2.20,3,'frame',tr=None,seed=9)]; wall(W,H,hs,'bbrick',.32)
    for a,b in((1.0,2.9),(5.1,7.0)): box(a-.12,b+.12,.68,.80,0,.13,'conc'); box(a-.1,b+.1,2.20,2.42,0,.05,'brick2')
    box(-.5,W+.5,-.05,.12,0,.06,'brick2'); box(-.5,W+.5,H-.46,H-.38,0,.05,'brick2'); 
    for i in range(int(W/.24)): box(i*.24+.02,i*.24+.13,H-.38,H-.26,0,.09,'brick2')
    box(-.5,W+.5,H-.26,H-.12,0,.12,'brick2'); box(-.5,W+.5,H-.12,H+.1,0,.30,'umber'); ac(3.7,.5); dish(4.45,1.5)
def so_a(W,H):      # an old plastered house: a deep grey foot, tall white windows in white frames, a plain door
    hs=[win(.75,1.95,1.15,2.85,2,'frame',tr=.70,seed=1),win(3.05,4.25,1.15,2.85,2,'frame',tr=.70,seed=5),dbl(6.1,1.25,2.75,'umber',.45)]; wall(W,H,hs,'worn',.36)
    for a,b in((.75,1.95),(3.05,4.25)): rim(a,b,1.15,2.85,.13,.05,'stuccow'); box(a-.2,b+.2,2.98,3.08,0,.13,'stuccow')
    rim(5.475,6.725,0,2.75,.13,.06,'stuccow',False); steps(5.3,6.9,2); base(W,.88,'old',.07,[(5.3,6.9)]); box(-.5,5.3,.88,.95,0,.10,'conc'); box(6.9,W+.5,.88,.95,0,.10,'conc')
    for x in(0,8): box(x-.35,x+.35,.95,H-.22,0,.06,'stuccow')
    box(-.5,W+.5,H-.40,H-.30,0,.07,'stuccow'); box(-.5,W+.5,H-.22,H+.1,0,.20,'stuccow'); pipe(W,3.14,drops=(4.75,)); ac(7.35,2.1); meter(2.5,1.3)
def rus2(W,H,door_=False):      # the painted houses of the old Russian town: rusticated corners, hoods over the windows, a deep cornice
    xs=(1.35,3.45,5.55,7.65); hs=[]
    for i,x in enumerate(xs):
        if door_ and i==1: hs.append(dbl(x,1.35,3.15,'umber',.65))
        else: hs.append(win(x-.55,x+.55,1.15,3.25,2,'frame' if not door_ else 'brownf',tr=.70,seed=i+20,deep=.22))
    wall(W,H,hs,'stucco',.38)
    for i,x in enumerate(xs):
        if door_ and i==1: rim(x-.675,x+.675,0,3.15,.17,.09,'stuccow',False); steps(x-.95,x+.95,3); box(x-1.05,x+1.05,3.45,3.55,0,.95,'dmetal'); continue
        rim(x-.55,x+.55,1.15,3.25,.15,.07,'stuccow'); box(x-.86,x+.86,3.52,3.62,0,.20,'stuccow'); box(x-.78,x+.78,3.44,3.52,0,.14,'stuccow'); box(x-.72,x+.72,.66,1.02,0,.05,'stuccow')
        for d in(-.70,.62): box(x+d,x+d+.09,3.18,3.44,0,.12,'stuccow')
        box(x-.10,x+.10,3.28,3.50,0,.12,'stuccow')
    for x in(0,4.5,9):
        z=.62; k=0
        while z<3.70: box(x-(.30 if k%2 else .24),x+(.30 if k%2 else .24),z,z+.30,0,.09,'stuccow',.015); z+=.335; k+=1
    box(-.5,W+.5,3.78,3.90,0,.12,'stuccow'); dent(W,4.02,.16,.27,.20,'stuccow'); box(-.5,W+.5,4.18,4.32,0,.30,'stuccow'); box(-.5,W+.5,4.32,4.42,0,.38,'stuccow'); box(-.5,W+.5,4.42,H+.1,0,.10,'stuccow'); base(W,.55,'gplinth',.10,[(2.5,4.4)] if door_ else []); ac(4.5,2.2) if not door_ else None
def rc_a(W,H): rus2(W,H)
def rc_b(W,H): rus2(W,H,True)
def gl9(W,H):      # a new office: white panels round a wall of blue glass
    g=[(.55,.95),(6.05,.95),(6.05,8.05),(.55,8.05)]; e=[(6.75,0),(8.55,0),(8.55,3.0),(6.75,3.0)]; u=[(6.95,4.3),(8.35,4.3),(8.35,7.6),(6.95,7.6)]; wall(W,H,[g,e,u],'alu',.35)
    box(.5,6.1,.9,8.1,-.16,-.15,'bglass'); box(6.9,8.4,4.25,7.65,-.16,-.15,'bglass'); box(6.7,8.6,0,3.05,-.30,-.29,'glass')
    for i in range(6): x=.55+i*1.1; box(x-.03,x+.03,.95,8.05,-.15,-.04,'anth')
    for z in(.95,2.05,3.25,4.35,5.55,6.65,8.05): box(.55,6.05,z-.03,z+.03,-.15,-.05,'anth')
    for z in(3.25,4.35): box(.58,6.02,3.28,4.32,-.145,-.14,'anth') if z==3.25 else None
    for i in(0,1,2): x=6.95+i*.7; box(x-.03,x+.03,4.3,7.6,-.15,-.05,'anth')
    for z in(4.3,5.4,6.5,7.6): box(6.95,8.35,z-.03,z+.03,-.15,-.05,'anth')
    for x in(6.75,7.65,8.55): box(x-.045,x+.045,0,3.0,-.29,-.18,'steel')
    for z in(.05,2.3,2.97): box(6.75,8.55,z-.04,z+.04,-.29,-.18,'steel')
    box(7.50,7.54,.9,1.6,-.2,-.10,'steel'); box(7.76,7.80,.9,1.6,-.2,-.10,'steel'); box(6.45,8.85,3.12,3.30,0,1.35,'alu',.01); steps(6.6,8.7,2,.12,.34,'gplinth')
    for z in(1.5,3.0,4.5,6.0,7.5):
        for a,b in((-.5,.55),(6.05,6.75),(8.55,W+.5)): box(a,b,z-.008,z+.008,-.02,.002,'dark')
    for x in(0,9): box(x-.008,x+.008,0,H,-.02,.002,'dark')
    box(-.5,W+.5,8.35,9.2,0,.20,'alu'); box(-.5,W+.5,8.33,8.36,0,.21,'dark'); base(W,.55,'gplinth',.06,[(6.5,8.8)]); 
def ball(x,y,z,r,m,sq=1.0):
    import bmesh; me=bpy.data.meshes.new('o'); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=2,radius=r); bm.to_mesh(me); [setattr(p,'use_smooth',True) for p in me.polygons]; o=bpy.data.objects.new('o',me); o.location=(x,y,z); o.scale=(1,1,sq); me.materials.append(MT[m]); bpy.context.scene.collection.objects.link(o)
def inside(kind,a,b,z0,z1,seed):
    """what is seen through a shop's window; everything stands behind the glass"""
    r=random.Random(seed); w=b-a; box(a,b,0,z1+.3,-2.3,-2.28,'cream'); box(a-.02,a,0,z1+.3,-2.3,-.2,'cream'); box(b,b+.02,0,z1+.3,-2.3,-.2,'cream'); box(a,b,-.02,.02,-2.3,-.1,'conc'); box(a,b,z1+.02,z1+.06,-2.3,-.1,'white')
    for q in(.3,.7): box(a+w*q-.45,a+w*q+.45,z1-.10,z1-.02,-1.3,-1.1,'warm')
    if not os.environ.get('FDEF'):      # the lights in the shop are on
        for q in((.5,) if w<2.5 else (.28,.72)): li=bpy.data.lights.new('i','AREA'); li.energy=46; li.size=1.0; li.color=(1,.95,.86); lo=bpy.data.objects.new('i',li); lo.location=(a+w*q,.9,z1-.12); bpy.context.scene.collection.objects.link(lo)
    if kind=='bread':
        box(a+.1,b-.1,0,.95,-1.1,-.6,'slat'); box(a+.15,b-.15,1.5,1.53,-1.9,-1.4,'slat')
        for z,y in((1.0,.85),(1.56,1.6)):
            x=a+.3
            while x<b-.25: ball(x,y,z+.12,.15,'bread',.35); ball(x+.05,y+.02,z+.22,.14,'bread',.35); x+=.33
    elif kind=='pharm':
        box(a+.15,b-.15,0,1.0,-1.3,-.9,'white')
        for z in(.5,.95,1.4,1.85):
            box(a+.1,b-.1,z-.02,z,-2.2,-1.9,'white'); x=a+.15
            while x<b-.2: q=r.uniform(.08,.18); h=r.uniform(.10,.26); box(x,x+q,z,z+h,-2.15,-1.95,r.choice(['white','frame','white','tile','signg','cream','pink'])); x+=q+.015
    elif kind=='hair':
        for i in range(max(1,int(w/1.1))): x=a+.65+i*1.15; box(x-.32,x+.32,.9,2.0,-2.27,-2.24,'steel'); box(x-.38,x+.38,.75,.80,-2.2,-1.9,'umber'); box(x-.27,x+.27,.42,.55,-1.6,-1.1,'dark',.05); box(x-.27,x+.27,.55,1.15,-1.2,-1.08,'dark',.05); box(x-.04,x+.04,0,.42,-1.4,-1.3,'steel')
    elif kind=='food':
        for i in range(max(2,int(w/.85))):
            x=a+.42+i*.85
            if x>b-.3: break
            box(x-.38,x+.38,0,2.0,-1.9,-1.35,'white' if i%2 else 'signr')
            for z in(.35,.70,1.05,1.40,1.72):
                q=x-.32
                while q<x+.28: h=r.uniform(.17,.27); m=r.choice(['signr','orange','leaf','tile2','bread','signy','umber']); box(q,q+.065,z-.12,z-.12+h,-1.35,-1.30,m); q+=.078
        for k in range(3): x=a+.4+k*.5; box(x-.2,x+.2,0,.28,-1.0,-.6,'slat'); [ball(x-.12+j%3*.12,.8-(j//3)*.13,.33,.065,r.choice(['orange','signr','signy','leaf'])) for j in range(6)]
    elif kind=='flower':
        for i in range(int(w/.34)):
            x=a+.25+i*.34
            for y,z in((.75,.0),(1.15,.35),(1.6,.75)):
                box(x-.11,x+.11,z,z+.32,-y-.11,-y+.11,'silver'); m=r.choice(['pink','signr','white','signy','orange','pink']); [ball(x+r.uniform(-.13,.13),y+r.uniform(-.1,.1),z+.52+r.uniform(-.08,.14),.055,m) for _ in range(9)]; [ball(x+r.uniform(-.11,.11),y,z+.40,.07,'leaf') for _ in range(3)]
    elif kind=='phone':
        box(a+.1,b-.1,0,.95,-1.3,-.8,'white'); box(a+.12,b-.12,.95,.99,-1.28,-.82,'steel')
        for i in range(int(w/.62)):
            x=a+.4+i*.62; box(x-.24,x+.24,1.15,2.05,-2.26,-2.22,r.choice(['signb','dark','orange','signr'])); box(x-.10,x+.10,1.30,1.75,-2.22,-2.20,'frame')
    elif kind=='tea':
        for i in range(max(1,int(w/1.3))): x=a+.7+i*1.35; box(x-.45,x+.45,.70,.75,-1.6,-.9,'slat'); box(x-.03,x+.03,0,.7,-1.3,-1.2,'dark'); ball(x-.1,1.2,.84,.09,'tile2'); ball(x+.15,1.1,.79,.045,'tile2'); box(x-.65,x-.55,0,1.0,-1.5,-1.0,'slat'); box(x+.55,x+.65,0,1.0,-1.5,-1.0,'slat')
        box(a,b,.0,1.2,-2.27,-2.24,'slat')
    elif kind=='cloth':
        x=a+.12
        while x<b-.15: q=r.uniform(.12,.17); box(x,x+q,.25,r.uniform(1.6,2.1),-1.9,-1.72,r.choice(['signr','pink','tile2','signy','leaf','white','umber','tile','gold','orange']),.03); x+=q+.02
        for k in range(2): x=a+w*(.3+.42*k); box(x-.17,x+.17,.85,1.55,-1.0,-.82,r.choice(['signr','tile2','pink']),.06); box(x-.21,x+.21,.35,.90,-1.06,-.78,'umber',.05); box(x-.02,x+.02,0,.4,-.93,-.89,'steel')
    elif kind=='gift':
        for z in(.55,1.05,1.55): box(a+.1,b-.1,z-.02,z,-1.7,-1.3,'slat')
        for z in(.55,1.05,1.55):
            x=a+.25
            while x<b-.2: m=r.choice(['tile','tile2','tile','signy','white']); ball(x,1.5,z+.15,.14,m,1.0) if r.random()<.5 else box(x-.05,x+.05,z,z+.30,-1.55,-1.45,m,.03); x+=.32
    else:      # an office: blinds and a desk
        box(a+.3,b-.3,0,.78,-1.5,-.9,'slat'); box(a+w*.4,a+w*.4+.4,.78,1.12,-1.3,-1.25,'dark')
def shop2(i,t,kind,sg,lt,wallm,f,aw):
    def g(W,H):
        a,b=.32,W-.32; wall(W,H,[[(a,0),(b,0),(b,2.72),(a,2.72)]],wallm,.32); dw=1.05; dx=(a+.12,b-.12-dw)[i%2] if i%3 else (a+b-dw)/2; inside(kind,a,b,.1,2.62,i*7+1); foot={0:'gplinth',1:'umber',2:'conc'}[i%3]; hi=.48 if i%3!=2 else .22
        for u,v in((a,dx),(dx+dw,b)):
            if v-u<.2: box(u,v,0,2.72,-.16,-.04,f); continue
            box(u,v,0,hi,-.20,-.03,foot); box(u,v,hi,2.70,-.115,-.11,'pane')
            for q in(u,v): box(q-.035,q+.035,hi,2.72,-.15,-.05,f)
            for q in(hi,2.10,2.69): box(u,v,q-.035,q+.035,-.15,-.05,f)
            n=max(1,round((v-u)/1.25))
            for k in range(1,n): q=u+(v-u)*k/n; box(q-.03,q+.03,hi,2.72,-.15,-.06,f)
            if kind in('air','phone','pharm') and v-u>.8: box(u+.1,u+.1+min(.75,v-u-.2),.75,1.55,-.108,-.104,sg); box(u+.18,u+.02+min(.75,v-u-.2),.85,1.05,-.104,-.102,lt)
            if kind=='air':
                for k in range(16): box(u+.05,v-.05,2.08-k*.075,2.12-k*.075,-.22,-.21,'blind')
        box(dx,dx+dw,.12,2.05,-.115,-.11,'pane'); box(dx,dx+dw,2.05,2.70,-.115,-.11,'pane')
        for q in(dx+.04,dx+dw-.04): box(q-.05,q+.05,.10,2.12,-.14,-.03,f)
        for q in(.16,2.08,2.69): box(dx,dx+dw,q-.05,q+.05,-.14,-.03,f)
        box(dx+dw-.16,dx+dw-.12,.85,1.35,-.05,.02,'steel'); box(dx+.35,dx+.72,1.42,1.56,-.108,-.10,'signr' if i%2 else 'signb'); steps(dx-.18,dx+dw+.18,2 if hi>.3 else 1,.12,.30)
        z0,z1=(2.84,3.44) if i%2 else (2.88,3.40); s0,s1=(a-.12,b+.12)
        if sg: box(s0,s1,z0,z1,0,.16,sg,.01); box(s0,s1,z0-.03,z0,0,.17,'steel'); sign((a+b)/2,(z0+z1)/2,t,.37 if len(t)<10 else .33 if len(t)<13 else .28,lt,.175)
        if aw=='cloth': awn(a-.05,b+.05,z0-.05,.50,1.15,{'food':'signg','tea':'umber','bread':'umber','flower':'signg'}.get(kind,'umber'),{'food':'signg','tea':'umber','bread':'umber','flower':'white'}.get(kind,'umber'),8)
        elif aw=='flat': box(a-.15,b+.15,z0-.10,z0-.03,0,.95,'dmetal'); [box(q-.015,q+.015,z0-.05,z1-.1,.05,.09,'dmetal') for q in(a,b)]
        elif aw=='shut': box(a-.02,b+.02,2.50,2.76,-.02,.20,'shut')
        for q in(.05,W-.05): box(q-.20,q+.20,0,H-.2,0,.05,wallm)
        box(-.5,W+.5,H-.24,H-.12,0,.10,'stuccow' if wallm!='ybrick' else 'ybrick2'); box(-.5,W+.5,H-.12,H+.1,0,.18,'stuccow' if wallm!='ybrick' else 'umber')
        if i%4==2: ac(W-.62,z1+.02) if H>4.2 else None
    return g
SHOP2=[('NON','bread','umber','warm','stucco','brownf','cloth'),('DORIXONA','pharm','signg','frame','stucco','frame','flat'),('QAHVAXONA','hair','dark','frame','trav','dframe','shut'),('OZIQ-OVQAT','food','signr','frame','trav','frame','cloth'),('SABZAVOTLAR','flower','frame','signg','stucco','dframe','cloth'),('KIYIMLAR','phone','signb','frame','trav','dframe','flat'),('CHOYXONA','tea','umber','warm','ybrick','brownf','cloth'),('MATO VA ATLAS','cloth','signy','dark','stucco','frame','shut'),('MILLIY TAOMLAR','gift','tile','frame','trav','brownf','flat'),('AVIAKASSA','air','signb','frame','ybrick','brownf','shut')]
FR.update({f'shop{k}':(shop2(k,*q),4.5,3.9) for k,q in enumerate(SHOP2)})
FR.update({'kv_a':(kv_a,9,3.8),'kv_up':(kv_up,9,3.3),'bb9':(bb9,9,9.0),'yb_a':(yb_a,8,3.6),'yb_up':(yb_up,8,3.1),'kb_a':(kb_a,8,3.6),'kb_up':(kb_up,8,3.1),'so_a':(so_a,8,3.6),'rc_a':(rc_a,9,4.6),'rc_b':(rc_b,9,4.6),'gl9':(gl9,9,9.0)})
# ================= v129: fronts seen street by street (white where the house gives the colour)
_r0=reset
def reset():
    _r0(); MT.update({'wst':mat('wst','marble_01',2.4,(1.98,2.08,2.16),bump=.35,sat=.16),'wsd':mat('wsd','marble_01',1.6,(2.08,2.18,2.26),bump=.2,sat=.12),'wbr':mat('wbr','brick_wall_11',3.2,(3.05,3.25,3.42),sat=.28),'wbd':mat('wbd','brick_wall_11',2.6,(3.5,3.72,3.9),sat=.20,bump=.6),
     'wpl':mat('wpl','white_stucco',2.7,(1.12,1.13,1.13),sat=.25,bump=.7),'dwood':mat('dwood','brown_planks_03',1.0,(.62,.46,.36)),'cloth':mat('cloth',col=(.42,.40,.37),rough=.95),'blk':mat('blk',col=(.028,.028,.030),rough=.35),'sky2':mat('sky2',col=(.055,.17,.33),rough=.05)}); MT['sky2']['glass']=1
def opening(x0,x1,z0,z1,kind='half'): return arch(x0,x1,z0,z1,kind,16)
def glaze(o,x0,x1,z0,z1,f,g='glass',deep=.18,nx=2,zs=(),w=.075):
    """a frame that follows the opening, bars across, a sheet of glass behind"""
    i=grow([(q[0],q[1]) for q in o],-w); i=[(q[0],q[1]+w*.7) for q in i]; plate(o,[i],-deep,.08,f); box(x0-.02,x1+.02,z0-.02,z1+.02,-deep-.10,-deep-.09,g)
    for k in range(1,nx): q=x0+(x1-x0)*k/nx; box(q-.035,q+.035,z0,z1-.12,-deep-.04,-deep+.05,f)
    for z in zs: box(x0+.03,x1-.03,z-.035,z+.035,-deep-.04,-deep+.05,f)
def blocks(W,z0,z1,h,skip,m='conc',y=.003):
    k=0; z=z0
    while z<z1:
        for a,b in skip: box(a,b,z-.007,z+.007,-.014,y,m)
        z+=h; k+=1
def balus(x0,x1,z,h=.85,d=.62,m='wsd'):
    """a stone balcony: slab, turned posts, rail"""
    box(x0,x1,z-.16,z,0,d,m,.01); box(x0+.06,x1-.06,z-.30,z-.16,0,d*.6,m); box(x0,x1,z+h-.12,z+h,d-.20,d,m,.01); n=max(2,int((x1-x0)/.19))
    for i in range(n+1): q=x0+.08+(x1-x0-.16)*i/n; box(q-.045,q+.045,z,z+h-.12,d-.15,d-.05,m,.02)
    for q in(x0,x1): box(q-.09 if q==x1 else q,q if q==x1 else q+.09,z,z+h,.0,d,m)
def ironbal(x0,x1,z,h=.95,d=.55,m='blk'):
    box(x0,x1,z-.12,z,0,d,'wsd',.01); box(x0,x1,z+h-.04,z+h,d-.06,d-.01,m); box(x0,x1,z+.08,z+.11,d-.05,d-.02,m); n=int((x1-x0)/.12)
    for i in range(n+1): q=x0+.02+(x1-x0-.04)*i/n; box(q-.009,q+.009,z,z+h,d-.045,d-.025,m)
    for q in(x0+.01,x1-.01): box(q-.012,q+.012,z,z+h,.02,d,m)
def shopglass(a,b,z0,z1,f,kind,seed,door_=True,hi=.30):
    """a shop behind an opening without its own wall: goods, panes, frame, door"""
    inside(kind,a,b,.1,z1-.1,seed); dw=1.05; dx=(a+b-dw)/2 if door_ else None; seg=((a,dx),(dx+dw,b)) if door_ else ((a,b),)
    for u,v in seg:
        if v-u<.12: continue
        box(u,v,z0,z0+hi,-.20,-.05,'gplinth'); box(u,v,z0+hi,z1,-.125,-.12,'pane'); n=max(1,round((v-u)/1.3))
        for k in range(n+1): q=u+(v-u)*k/n; box(q-.035,q+.035,z0+hi,z1,-.16,-.06,f)
        for q in(z0+hi,z1-.62,z1-.03): box(u,v,q-.035,q+.035,-.16,-.06,f)
    if door_:
        box(dx,dx+dw,.08,z1,-.125,-.12,'pane')
        for q in(dx+.03,dx+dw/2,dx+dw-.03): box(q-.04,q+.04,.06,z1-.6 if q==dx+dw/2 else z1,-.15,-.04,f)
        for q in(.12,z1-.62,z1-.03): box(dx,dx+dw,q-.045,q+.045,-.15,-.04,f)
        box(dx+dw/2+.10,dx+dw/2+.13,.9,1.45,-.06,.0,'steel')
def arc_a(W,H):      # brick trading rows of Amir Temur and Jomiy streets: great arched windows between piers, a saw-toothed cornice
    hs=[]; xs=(1.5,4.5,7.5); r=1.08
    for i,x in enumerate(xs): hs.append(opening(x-r,x+r,.0 if i==1 else .55,3.42))
    wall(W,H,hs,'wbr',.40)
    for i,(x,o) in enumerate(zip(xs,hs)):
        z0=0 if i==1 else .55; glaze(o,x-r,x+r,z0,3.42,'brownf' if i!=1 else 'dwood','pane',.20,2 if i!=1 else 3,(2.34,)); inside(('office','tea','office')[i],x-r-.1,x+r+.1,.1,3.2,31+i)
        plate(grow(o,.20),[o],0,.075,'wbd'); box(x-.17,x+.17,3.36,3.78,0,.15,'wbd'); 
        if i!=1: box(x-r-.16,x+r+.16,.44,.56,0,.17,'wsd'); box(x-r,x+r,.10,.40,0,.05,'wbd')
        for s in(-1,1): box(x+s*(r+.10)-.17,x+s*(r+.10)+.17,2.22,2.34,0,.12,'wbd')
    box(4.5-r,4.5+r,.0,.16,-.3,.02,'conc'); steps(4.5-r-.15,4.5+r+.15,2,.09,.32,'gplinth')
    for x in(0,3,6,9):
        box(x-.24,x+.24,.55,H-.62,0,.11,'wbr',.006); box(x-.30,x+.30,.0,.55,0,.16,'gplinth'); box(x-.31,x+.31,H-.82,H-.62,0,.17,'wbd',.006)
    base(W,.44,'gplinth',.05,[(3.2,5.8)]); n=int(W/.26)
    for i in range(-1,n+1): box(i*.26+.05,i*.26+.17,H-.50,H-.34,0,.14,'wbd')
    box(-.5,W+.5,H-.62,H-.50,0,.10,'wbd'); box(-.5,W+.5,H-.34,H-.20,0,.20,'wbd'); box(-.5,W+.5,H-.20,H+.1,0,.28,'wbd')
    for x in(0.0,): lampw(3.0,2.6); lampw(6.0,2.6)
def arc_u(W,H):      # the floor above: pairs of narrow arched windows, brick crowns
    hs=[]; xs=(.98,2.02,3.98,5.02,6.98,8.02)
    for x in xs: hs.append(opening(x-.40,x+.40,.86,3.0))
    wall(W,H,hs,'wbr',.36)
    for i,(x,o) in enumerate(zip(xs,hs)):
        glaze(o,x-.40,x+.40,.86,3.0,'brownf','glass',.20,1,(2.30,)); plate(grow(o,.13),[o],0,.07,'wbd'); 
        if i%4!=2: box(x-.38,x-.16,.9,2.9,-.285,-.28,'curtain')
    for x in(1.5,4.5,7.5): box(x-1.12,x+1.12,.74,.86,0,.16,'wsd'); box(x-1.0,x+1.0,.24,.60,0,.05,'wbd'); box(x-.09,x+.09,.86,2.5,0,.10,'wbd',.02); box(x-.13,x+.13,2.42,2.54,0,.14,'wbd')
    for x in(0,3,6,9): box(x-.24,x+.24,-.1,H-.62,0,.11,'wbr',.006); box(x-.31,x+.31,H-.80,H-.62,0,.17,'wbd',.006)
    n=int(W/.26)
    for i in range(-1,n+1): box(i*.26+.05,i*.26+.17,H-.50,H-.34,0,.14,'wbd')
    box(-.5,W+.5,-.1,.10,0,.14,'wbd'); box(-.5,W+.5,H-.62,H-.50,0,.10,'wbd'); box(-.5,W+.5,H-.34,H-.20,0,.20,'wbd'); box(-.5,W+.5,H-.20,H+.1,0,.28,'wbd'); ac(3.0,1.0)
def neo_g(W,H):      # new stone trading houses: shops across the ground floor, dark frames, flat piers and a smooth band where names go
    hs=[[(a,0),(a+2.36,0),(a+2.36,3.02),(a,3.02)] for a in(.32,3.32,6.32)]; wall(W,H,hs,'wst',.40)
    for i,a in enumerate((.32,3.32,6.32)): shopglass(a,a+2.36,0,3.0,'blk',('cloth','gift','phone')[i],51+i,i!=1); box(a-.06,a+2.42,3.0,3.10,0,.12,'wsd')
    for x in(0,3,6,9): box(x-.27,x+.27,.62,3.06,0,.12,'wsd',.01); box(x-.33,x+.33,0,.62,0,.17,'gplinth',.01); box(x-.33,x+.33,3.0,3.14,0,.18,'wsd',.01); blocks(W,.98,3.0,.42,[(x-.27,x+.27)],y=.123)
    box(-.5,W+.5,3.14,3.84,0,.08,'wst'); box(-.5,W+.5,3.84,3.96,0,.16,'wsd'); box(-.5,W+.5,3.96,H+.1,0,.26,'wsd'); steps(.9,2.1,1,.10,.4,'gplinth'); steps(6.9,8.1,1,.10,.4,'gplinth')
def neo_m(W,H):      # stone middle floor: tall windows with stone frames, the middle one with a balcony
    xs=(1.5,4.5,7.5); hs=[win(x-.72,x+.72,.55 if i!=1 else .12,2.72,2,'brownf',tr=.74,seed=61+i) for i,x in enumerate(xs)]; wall(W,H,hs,'wst',.36)
    blocks(W,.45,H-.4,.45,[(-.5,.62),(2.38,3.62),(5.38,6.62),(8.38,W+.5)])
    for i,x in enumerate(xs):
        rim(x-.72,x+.72,.55 if i!=1 else .12,2.72,.15,.08,'wsd',i!=1); box(x-1.0,x+1.0,2.88,3.0,0,.20,'wsd',.01); box(x-.13,x+.13,2.66,2.92,0,.15,'wsd')
        for s in(-1,1): box(x+s*.86-.08,x+s*.86+.08,2.62,2.88,0,.16,'wsd',.01)
        if i!=1: box(x-.72,x+.72,.10,.42,0,.05,'wsd')
    balus(3.42,5.58,.10); 
    for x in(0,3,6,9): box(x-.24,x+.24,-.1,H-.30,0,.12,'wsd',.01)
    box(-.5,W+.5,H-.30,H-.18,0,.10,'wsd'); box(-.5,W+.5,H-.18,H+.1,0,.20,'wsd')
def neo_t(W,H):      # stone upper floor: broad arched windows of blue glass, columns, a heavy cornice on brackets
    xs=(1.5,4.5,7.5); r=.94; hs=[opening(x-r,x+r,.48,3.02) for x in xs]; wall(W,H,hs,'wst',.38); blocks(W,.45,3.2,.45,[(-.5,.40),(2.6,3.40),(5.6,6.40),(8.6,W+.5)])
    for x,o in zip(xs,hs):
        glaze(o,x-r,x+r,.48,3.02,'brownf','sky2',.20,3,(2.08,)); plate(grow(o,.17),[o],0,.09,'wsd'); box(x-.14,x+.14,2.96,3.30,0,.17,'wsd',.01); box(x-r-.2,x+r+.2,.36,.48,0,.16,'wsd'); box(x-r,x+r,.05,.30,0,.05,'wsd')
        for s in(-1,1): box(x+s*(r+.10)-.15,x+s*(r+.10)+.15,2.04,2.16,0,.14,'wsd')
    for x in(0,3,6,9):
        for d in(-.13,.13): box(x+d-.09,x+d+.09,-.1,H-.98,0,.15,'wsd',.03)
        box(x-.30,x+.30,H-1.06,H-.88,0,.20,'wsd',.01)
    box(-.5,W+.5,H-.88,H-.74,0,.12,'wsd'); n=int(W/.45)
    for i in range(-1,n+1): box(i*.45+.14,i*.45+.31,H-.60,H-.34,0,.34,'wsd',.02)
    box(-.5,W+.5,H-.74,H-.60,0,.16,'wsd'); box(-.5,W+.5,H-.34,H-.20,0,.42,'wsd'); box(-.5,W+.5,H-.20,H+.1,0,.50,'wsd')
def glz_a(W,H):      # a row of small glazed shops under one thin canopy
    wall(W,H,[[(.14,0),(W-.14,0),(W-.14,2.86),(.14,2.86)]],'wpl',.3)
    for i in range(3): a=.14+i*2.94; shopglass(a+.02,a+2.86,0,2.84,'blk' if i!=1 else 'silver',('pharm','cloth','food')[i],71+i,True,.12)
    for q in(.07,2.98,5.93,W-.07): box(q-.11,q+.11,0,2.86,0,.05,'wpl')
    box(-.5,W+.5,2.86,3.62,0,.14,'wpl'); box(-.5,W+.5,2.84,2.90,0,1.05,'dmetal'); box(-.5,W+.5,3.62,3.68,0,.17,'silver'); box(-.5,W+.5,3.68,H+.1,0,.10,'wpl'); steps(.2,W-.2,1,.10,.55,'conc')
    for q in(1.5,4.5,7.5): box(q-.3,q+.3,2.80,2.84,.5,.7,'warm')
def caf_a(W,H):      # an eating house: dark timber and glass, a deep cloth awning, a railed terrace
    wall(W,H,[[(.25,0),(W-.25,0),(W-.25,2.80),(.25,2.80)]],'wpl',.3); shopglass(.27,4.35,0,2.78,'dwood','tea',81,False,.55); shopglass(4.55,W-.27,0,2.78,'dwood','tea',82,True,.55); box(4.35,4.55,0,2.8,-.1,.03,'dwood')
    awn(-.0,W,2.92,.40,1.55,'cloth','cloth',12); box(-.5,W+.5,2.90,3.58,0,.12,'wpl'); box(-.5,W+.5,3.58,3.66,0,.18,'dwood'); box(-.5,W+.5,3.66,H+.1,0,.08,'wpl')
    for a,b in((.0,5.2),(7.3,W)):
        box(a,b,.86,.92,1.42,1.50,'dwood'); box(a,b,.14,.18,1.44,1.48,'blk'); n=int((b-a)/.14)
        for i in range(n+1): q=a+(b-a)*i/n; box(q-.010,q+.010,.0,.88,1.45,1.47,'blk')
        for q in(a+.04,b-.04): box(q-.04,q+.04,0,1.0,1.41,1.51,'dwood')
    for q in(1.4,3.4): box(q-.42,q+.42,.70,.74,.55,1.15,'dwood'); box(q-.03,q+.03,0,.7,.82,.88,'blk'); box(q-.62,q-.54,0,.85,.65,1.05,'dwood'); box(q+.54,q+.62,0,.85,.65,1.05,'dwood')
def khr_u(W,H):      # painted flats of the main streets, two floors: white frames, little balconies, a band between
    fh=H/2; xs=(1.2,3.45,5.55,7.8); hs=[]
    for k in(0,1):
        for i,x in enumerate(xs): 
            z=k*fh; hs.append(win(x-.58,x+.58,z+(.82 if i not in(1,) else .12),z+2.42,2,'frame',tr=.74,seed=91+k*5+i))
    wall(W,H,hs,'wpl',.34)
    for k in(0,1):
        z=k*fh
        for i,x in enumerate(xs): rim(x-.58,x+.58,z+(.82 if i!=1 else .12),z+2.42,.15,.06,'stuccow',i!=1); box(x-.80,x+.80,z+2.57,z+2.66,0,.12,'stuccow')
        ironbal(2.65,4.25,z+.10,.95,.75); ac(6.68,z+1.0) if k==0 else ac(2.25,z+1.55); box(-.5,W+.5,z+fh-.14,z+fh-.02,0,.09,'stuccow')
    for x in(0,9): box(x-.22,x+.22,-.1,H+.1,0,.05,'stuccow')
def sov_u(W,H):      # institutes and offices: thin white ribs from floor to floor, dark strips of glass between them
    n=5; b=W/n; hs=[]
    for i in range(n): a=i*b+.36; hs.append([(a,.22),(a+b-.72,.22),(a+b-.72,H-.42),(a,H-.42)])
    wall(W,H,hs,'wst',.42); fh=H/2
    for i in range(n):
        a,c=i*b+.36,(i+1)*b-.36; box(a,c,.2,H-.4,-.36,-.35,'glass')
        for k in(0,1): z=k*fh; box(a,c,z+(.22 if k==0 else -.10),z+.86,-.34,-.24,'wsd'); box(a,c,z+2.42,z+2.50,-.34,-.22,'frame'); [box(q-.035,q+.035,z+.86,z+fh-.4,-.34,-.22,'frame') for q in(a+.02,(a+c)/2,c-.02)]; box(a,c,z+.86,z+.93,-.34,-.20,'frame')
        box(a,c,2.5,fh-.1,-.34,-.24,'wsd')
        if i%3!=1: box(a+.05,a+.42,.95,2.4,-.345,-.34,'curtain')
    for i in range(n+1): x=i*b; box(x-.13,x+.13,-.1,H-.40,0,.34,'wsd',.015)
    box(-.5,W+.5,H-.40,H-.10,0,.40,'wsd'); box(-.5,W+.5,H-.10,H+.1,0,.30,'wst'); box(-.5,W+.5,-.1,.16,0,.12,'wsd')
def column(x,y,z0,z1,r,m='wsd'):
    import bmesh; me=bpy.data.meshes.new('k'); bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=14 if os.environ.get('FDEF') else 32,radius1=r,radius2=r*.86,depth=z1-z0); bm.to_mesh(me); [setattr(p,'use_smooth',True) for p in me.polygons]; o=bpy.data.objects.new('k',me); o.location=(x,-y,(z0+z1)/2); me.materials.append(MT[m]); bpy.context.scene.collection.objects.link(o)
    box(x-r*1.35,x+r*1.35,z0-.16,z0+.10,y-r*1.35,y+r*1.35,m,.02); box(x-r*1.12,x+r*1.12,z0+.10,z0+.22,y-r*1.12,y+r*1.12,m,.04); box(x-r*1.05,x+r*1.05,z1-.20,z1-.06,y-r*1.05,y+r*1.05,m,.03); box(x-r*1.4,x+r*1.4,z1-.06,z1+.12,y-r*1.4,y+r*1.4,m,.01)
def col_a(W,H):      # a government house: a row of columns two floors high under a deep entablature
    hs=[]; xs=(1.5,4.5,7.5)
    for i,x in enumerate(xs): hs+= [win(x-.75,x+.75,1.15 if i!=1 else .30,3.75,2,'brownf',tr=.76,seed=101+i),win(x-.75,x+.75,4.75,6.95,2,'brownf',tr=.74,seed=111+i)]
    wall(W,H,hs,'wst',.40); blocks(W,.5,7.2,.5,[(-.5,.65),(2.35,3.65),(5.35,6.65),(8.35,W+.5)])
    for i,x in enumerate(xs): rim(x-.75,x+.75,1.15 if i!=1 else .30,3.75,.14,.08,'wsd',i!=1); rim(x-.75,x+.75,4.75,6.95,.14,.08,'wsd'); box(x-.98,x+.98,3.89,4.02,0,.18,'wsd'); box(x-.75,x+.75,4.22,4.55,0,.05,'wsd')
    for x in(0,3,6,9): column(x,1.45,.46,7.25,.34); box(x-.30,x+.30,.3,7.3,0,.12,'wsd',.01)
    box(-.5,W+.5,-.5,.15,0,2.15,'gplinth'); box(-.5,W+.5,.15,.30,0,1.9,'conc'); box(-.5,W+.5,7.37,7.85,0,1.90,'wsd'); box(-.5,W+.5,7.85,8.35,0,1.84,'wst'); n=int(W/.3)
    for i in range(-1,n+1): box(i*.3+.06,i*.3+.20,8.35,8.52,0,2.02,'wsd')
    box(-.5,W+.5,8.52,8.68,0,2.16,'wsd'); box(-.5,W+.5,8.68,H+.1,0,2.26,'wsd')
def bnk_a(W,H):      # a bank of pale stone: arched windows of blue glass three floors high, a dark granite foot, a great cornice
    xs=(1.5,4.5,7.5); r=1.02; hs=[opening(x-r,x+r,1.5,8.05) for x in xs]; wall(W,H,hs,'wst',.5); blocks(W,1.5,8.2,.55,[(-.5,.35),(2.65,3.35),(5.65,6.35),(8.65,W+.5)])
    for x,o in zip(xs,hs):
        glaze(o,x-r,x+r,1.5,8.05,'anth','sky2',.26,3,(2.55,3.6,4.65,5.7,6.75)); box(x-r,x+r,4.42,4.88,-.30,-.18,'anth'); plate(grow(o,.20),[o],0,.12,'wsd'); box(x-.17,x+.17,8.0,8.48,0,.24,'wsd',.01); box(x-r-.25,x+r+.25,1.34,1.5,0,.24,'wsd')
    for x in(0,3,6,9):
        box(x-.26,x+.26,1.1,8.5,0,.20,'wsd',.02); box(x-.33,x+.33,8.36,8.62,0,.28,'wsd',.01); box(x-.33,x+.33,1.1,1.36,0,.27,'wsd',.01)
    box(-.5,W+.5,-.5,1.0,0,.22,'gplinth'); box(-.5,W+.5,1.0,1.1,0,.28,'gplinth',.01); box(-.5,W+.5,8.62,8.80,0,.20,'wsd'); box(-.5,W+.5,8.80,9.10,0,.12,'wst'); n=int(W/.5)
    for i in range(-1,n+1): box(i*.5+.15,i*.5+.35,9.10,9.38,0,.48,'wsd',.02)
    box(-.5,W+.5,9.38,9.56,0,.60,'wsd'); box(-.5,W+.5,9.56,H+.1,0,.70,'wsd')
def rib_u(W,H):      # a tower of offices: tall strips of blue glass between broad stone ribs
    n=4; b=W/n; hs=[]
    for i in range(n): a=i*b+.52; hs.append([(a,-.4),(a+b-1.04,-.4),(a+b-1.04,H+.4),(a,H+.4)])
    wall(W,H,hs,'wst',.40); fh=H/2
    for i in range(n):
        a,c=i*b+.52,(i+1)*b-.52; box(a,c,-.4,H+.4,-.30,-.29,'sky2')
        for q in(a+.02,(a+c)/2,c-.02): box(q-.03,q+.03,-.1,H+.1,-.29,-.20,'silver')
        for k in(0,1):
            z=k*fh; box(a,c,z-.02 if k else -.1,z+.70,-.29,-.24,'sky2'); [box(a,c,z+v-.03,z+v+.03,-.29,-.19,'silver') for v in(.72,2.7)]
    for i in range(n+1): x=i*b; box(x-.30,x+.30,-.1,H+.1,0,.16,'wsd',.01)
    blocks(W,.6,H,.6,[(x*b-.30,x*b+.30) for x in range(n+1)],y=.165)
def bay_u(W,H):      # yellow brick with tall bays of blue glass, two floors
    hs=[[(a,.4),(a+1.9,.4),(a+1.9,H-1.2),(a,H-1.2)] for a in(.95,6.15)]+[win(x-.42,x+.42,z,z+1.6,1,'brownf',tr=.7,seed=int(x*3+z)) for x in(3.95,5.05) for z in(.9,4.1)]; wall(W,H,hs,'wbr',.4)
    for a in(.95,6.15):
        c=a+1.9; box(a,c,.4,H-1.2,-.24,-.23,'sky2'); [box(q-.04,q+.04,.4,H-1.2,-.23,-.10,'blue') for q in(a+.03,a+.66,a+1.27,c-.03)]; [box(a,c,z-.04,z+.04,-.23,-.10,'blue') for z in(.44,1.5,2.6,3.7,4.8,H-1.24)]
        rim(a,c,.4,H-1.2,.20,.10,'wbd'); box((a+c)/2-.2,(a+c)/2+.2,H-1.1,H-.75,0,.2,'wbd'); box(a-.35,c+.35,H-.92,H-.78,0,.2,'wbd')
    for x in(3.95,5.05):
        for z in(.9,4.1): rim(x-.42,x+.42,z,z+1.6,.11,.06,'wbd')
    for x in(0,3.2,5.8,9): box(x-.22,x+.22,-.1,H-.6,0,.13,'wbr',.006); box(x-.29,x+.29,H-.76,H-.6,0,.19,'wbd')
    for k in range(-1,int(W/.26)+1): box(k*.26+.05,k*.26+.17,H-.48,H-.32,0,.15,'wbd')
    box(-.5,W+.5,H-.6,H-.48,0,.1,'wbd'); box(-.5,W+.5,H-.32,H+.1,0,.30,'wbd'); box(-.5,W+.5,-.1,.18,0,.15,'wbd')
def mal_a(W,H):      # a trading centre: glass doors below, great smooth stone panels above with a frame for posters
    hs=[[(.3,0),(8.7,0),(8.7,3.4),(.3,3.4)],[(.9,5.0),(3.5,5.0),(3.5,7.7),(.9,7.7)],[(4.4,5.0),(8.1,5.0),(8.1,7.7),(4.4,7.7)]]; wall(W,H,hs,'wst',.4)
    for i in range(3): a=.3+i*2.8; shopglass(a+.02,a+2.78,0,3.38,'silver',('cloth','gift','phone')[i],121+i,i==1,.10)
    box(.9,3.5,5.0,7.7,-.20,-.19,'glass'); [box(.9+q*.65-.03,.9+q*.65+.03,5,7.7,-.19,-.08,'anth') for q in range(5)]; [box(.9,3.5,z-.03,z+.03,-.19,-.08,'anth') for z in(5.03,6.3,7.67)]
    box(4.4,8.1,5.0,7.7,-.16,-.10,'wsd'); rim(4.4,8.1,5.0,7.7,.12,.14,'anth',False); box(4.28,8.22,4.88,5.0,0,.14,'anth'); rim(.9,3.5,5.0,7.7,.12,.08,'wsd')
    for z in(4.6,6.35,8.1): box(-.5,W+.5,z-.012,z+.012,-.03,.003,'dark')
    for x in(0,3.95,9): box(x-.012,x+.012,3.6,H,-.03,.003,'dark')
    box(-.5,W+.5,3.40,4.30,0,.22,'anth'); box(-.5,W+.5,3.36,3.44,0,1.5,'alu'); box(-.5,W+.5,8.5,H+.1,0,.25,'wsd'); [box(q-.35,q+.35,3.30,3.36,.6,.9,'warm') for q in(1.7,4.5,7.3)]; steps(.4,8.6,1,.12,.6,'gplinth')
def htl_u(W,H):      # a house for guests: smooth walls, dark frames and stone sills
    xs=(1.5,4.5,7.5); hs=[win(x-.70,x+.70,.78,2.48,2,'dwood',tr=.72,seed=131+i) for i,x in enumerate(xs)]; wall(W,H,hs,'wpl',.34)
    for i,x in enumerate(xs): rim(x-.70,x+.70,.78,2.48,.13,.06,'dwood'); box(x-.96,x+.96,.62,.74,0,.14,'dwood'); box(x-.96,x+.96,2.62,2.72,0,.14,'dwood'); ac(x+1.5,1.5) if i==0 else None
    box(-.5,W+.5,H-.22,H-.06,0,.10,'dwood'); box(-.5,W+.5,H-.06,H+.1,0,.16,'dwood')
def fen_a(W,H):      # a garden wall along the street: brick piers, plastered fields, a coping
    wall(W,H,[],'wpl',.3)
    for x in(0,3,6,9): box(x-.24,x+.24,-.1,H-.02,0,.12,'wbr',.006); box(x-.30,x+.30,H-.14,H+.1,0,.18,'wsd',.01)
    for x in(1.5,4.5,7.5): rim(x-1.05,x+1.05,.72,H-.50,.08,.04,'wbd',False); box(x-1.05,x+1.05,.64,.72,0,.04,'wbd')
    base(W,.42,'conc',.06); box(-.5,W+.5,H-.22,H-.10,0,.10,'wbd'); box(-.5,W+.5,H-.10,H+.1,0,.14,'wsd')
def twr_u(W,H):      # a tall new block of flats, three floors: pale stone, broad windows, rounded loggias
    fl=3; fh=H/fl; hs=[]
    for k in range(fl):
        z=k*fh; hs+=[win(1.0,2.7,z+.75,z+2.5,3,'brownf',tr=None,seed=141+k),win(10.5,12.2,z+.75,z+2.5,3,'brownf',tr=None,seed=151+k),win(6.0,7.2,z+.75,z+2.5,2,'brownf',tr=None,seed=161+k)]+[[(a,z+.12),(a+1.9,z+.12),(a+1.9,z+fh-.14),(a,z+fh-.14)] for a in(3.5,7.8)]
    wall(W,H,hs,'wst',.4)
    for k in range(fl):
        z=k*fh
        for a in(3.5,7.8):
            c=a+1.9; box(a,c,z+.1,z+fh-.1,-.5,-.45,'wsd'); box(a-.08,c+.08,z-.06,z+.12,0,.80,'wsd',.01); box(a-.05,c+.05,z+.12,z+.98,.68,.76,'wsd'); box(a-.02,c+.02,z+.98,z+fh-.08,.70,.71,'glass'); [box(q-.025,q+.025,z+.98,z+fh-.08,.68,.76,'brownf') for q in(a,a+.63,a+1.27,c)]; box(a,c,z+fh-.14,z+fh-.08,.66,.78,'brownf'); [box(q-.02,q+.02,z+.98,z+fh-.08,0,.76,'brownf') for q in(a-.02,c+.02)]
        for a,c in((1.0,2.7),(6.0,7.2),(10.5,12.2)): rim(a,c,z+.75,z+2.5,.10,.05,'wsd')
        blocks(W,z+.3,z+fh,.5,[(-.5,.88),(2.82,3.4),(5.5,5.88),(7.32,7.7),(9.8,10.38),(12.32,W+.5)]); box(-.5,W+.5,z+fh-.10,z+fh+.02,0,.08,'wsd')
    ac(9.95 if False else 5.72,.2) if False else None
FR.update({'arc_a':(arc_a,9,4.4),'arc_u':(arc_u,9,3.9),'neo_g':(neo_g,9,4.2),'neo_m':(neo_m,9,3.6),'neo_t':(neo_t,9,4.3),'glz_a':(glz_a,9,3.9),'caf_a':(caf_a,9,3.9),'khr_u':(khr_u,9,6.2),'sov_u':(sov_u,9,7.2),'col_a':(col_a,9,9.0),'bnk_a':(bnk_a,9,10.0),'rib_u':(rib_u,9,7.2),'bay_u':(bay_u,9,7.2),'mal_a':(mal_a,9,9.0),'htl_u':(htl_u,9,3.3),'fen_a':(fen_a,9,2.8),'twr_u':(twr_u,13.2,9.0),'wst_plain':(plain('wst'),6,6),'wbr_plain':(plain('wbr'),6,6),'wpl_plain':(plain('wpl'),6,6)})
def dom_2(W,H): mod_dom(W,H,2)
def dom_k(W,H): mod_dom(W,H,2,'wbr')
def mad_a(W,H):      # the pale street walls of caravanserais and mosques: lancet niches, lattice windows, a brick foot
    hs=[]
    for x in(1.5,4.5,7.5): hs.append(arch(x-.98,x+.98,.72,3.72,'lancet'))
    wall(W,H,hs,'wpl',.30)
    for i,(x,o) in enumerate(zip((1.5,4.5,7.5),hs)):
        w=arch(x-.52,x+.52,1.05,2.75,'flat'); plate(o,[w],-.16,.06,'wpl'); plate(grow(o,.13),[o],0,.05,'wsd'); box(x-.56,x+.56,1.0,2.8,-.34,-.33,'glass'); rim(x-.52,x+.52,1.05,2.75,.07,-.08,'wsd',False) if False else None
        for k in range(-3,4): me_=box(x+k*.16-.018,x+k*.16+.018,1.05,2.75,-.26,-.22,'dwood')
        for k in range(1,11): box(x-.52,x+.52,1.05+k*.16-.018,1.05+k*.16+.018,-.25,-.21,'dwood')
        box(x-1.12,x+1.12,.60,.72,0,.07,'wsd')
    for x in(0,3,6,9): box(x-.17,x+.17,.55,H-.55,0,.07,'wsd')
    base(W,.55,'wbr',.07); box(-.5,W+.5,H-.55,H-.45,0,.10,'wsd'); n=int(W/.3)
    for i in range(-1,n+1): box(i*.3+.05,i*.3+.19,H-.43,H-.24,0,.09,'wbd')
    box(-.5,W+.5,H-.22,H+.1,0,.16,'wsd')
FR.update({'dom_2':(dom_2,13.2,5.6),'dom_k':(dom_k,13.2,5.6),'mad_a':(mad_a,9,4.8)})
def nbk_u(W,H):      # the new blocks along the great streets, two floors: smooth plaster, separate windows in even rows, brown frames, a thin band, air coolers
    fh=H/2; xs=(1.18,3.40,5.60,7.82); hs=[]
    for k in(0,1):
        for i,x in enumerate(xs): z=k*fh; hs.append(win(x-.64,x+.64,z+.92,z+2.50,2,'brownf',tr=.74 if i%2 else None,seed=191+k*7+i))
    wall(W,H,hs,'wpl',.34)
    for k in(0,1):
        z=k*fh
        for x in xs: rim(x-.64,x+.64,z+.92,z+2.50,.11,.045,'stuccow'); box(x-.80,x+.80,z+2.66,z+2.74,0,.10,'stuccow')
        box(-.5,W+.5,z+fh-.13,z+fh-.03,0,.07,'stuccow')
    ac(2.30,.34); ac(6.72,.34); ac(4.50,fh+.36)
    for x in(0,4.5,9): box(x-.20,x+.20,-.1,H+.1,0,.05,'stuccow')
FR.update({'nbk_u':(nbk_u,9,6.2)})
# ================= v139: the lanes of the old quarters, after photographs of Bukhara, Mubarak and Yalangtush streets
_r1=reset
def reset():
    _r1(); MT.update({'ybr':mat('ybr','brick_wall_11',2.5,(4.35,4.25,3.75),sat=.62),'ybd':mat('ybd','brick_wall_11',2.0,(4.7,4.6,4.15),sat=.50,bump=.6),'obr':mat('obr','brick_wall_11',3.0,(4.1,4.0,3.5),sat=.66,bump=1.2),'wpt':mat('wpt',col=(.74,.72,.68),rough=.45),'gpt':mat('gpt',col=(.10,.125,.145),rough=.42),'mar':mat('mar',col=(.135,.045,.040),rough=.6),'zn':mat('zn',col=(.44,.45,.46),rough=.4,metal=.5),
     'tilb':mat('tilb','marble_01',.55,(.62,.86,1.02),bump=.3,sat=.6),'wcar':mat('wcar','brown_planks_03',.5,(1.55,1.02,.66),bump=1.3),'crm':mat('crm','white_stucco',2.7,(1.12,1.05,.90),sat=.35,bump=.8)})
def ring(cx,cz,rx,rz,m,g=.014,y=.085,n=40,wav=0,k=4):
    cu=bpy.data.curves.new('s','CURVE'); cu.dimensions='3D'; cu.bevel_depth=g; sp=cu.splines.new('POLY'); sp.points.add(n-1); sp.use_cyclic_u=True
    for i in range(n): t=i/n*2*math.pi; q=1+wav*math.cos(k*t); sp.points[i].co=(cx+rx*q*math.cos(t),y,cz+rz*q*math.sin(t),1)
    ob=bpy.data.objects.new('s',cu); cu.materials.append(MT[m]); bpy.context.scene.collection.objects.link(ob)
def scroll(x,z,r,m,s=1,y=.09,g=.010):
    cu=bpy.data.curves.new('s','CURVE'); cu.dimensions='3D'; cu.bevel_depth=g; sp=cu.splines.new('POLY'); sp.points.add(35)
    for i in range(36): t=i/35*3.6*math.pi; q=r*(1-i/42); sp.points[i].co=(x+s*q*math.cos(t),y,z+q*math.sin(t),1)
    ob=bpy.data.objects.new('s',cu); cu.materials.append(MT[m]); bpy.context.scene.collection.objects.link(ob)
def leafs(x0,x1,h,m,top,gm,wicket=True,frame=.05):
    """an iron gate of two leaves for the car, pressed frames, an open grille with scrolls above, a wicket door in one leaf"""
    c=(x0+x1)/2; box(x0,x1,.05,h-top,-.17,-.13,m); box(x0,x1,h-top,h,-.60,-.59,'dark')
    for s in(0,1):
        a=x0+s*(c-x0)+.015; b=a+(c-x0)-.03
        for q in((a,a+.07,.05,h),(b-.07,b,.05,h),(a,b,.05,.13),(a,b,h-top-.07,h-top),(a,b,h-.07,h)): box(q[0],q[1],q[2],q[3],-.13,-.07,m,.008)
        n=2; w=(b-a-.14)/n
        for i in range(n):
            u=a+.07+i*w; box(u+.09,u+w-.09,.30,(h-top)*.62,-.13,-.10,m,.02); box(u+.09,u+w-.09,(h-top)*.68,h-top-.16,-.13,-.10,m,.02)
        k=int((b-a-.14)/.30)
        for i in range(k): u=a+.07+(b-a-.14)*(i+.5)/k; scroll(u,h-top/2-.035,min(.13,top*.36),gm,1 if i%2 else -1)
        for i in range(int((b-a)/.12)): u=a+.10+i*.12; box(u-.006,u+.006,h-top,h-.07,-.12,-.105,m) if u<b-.08 else None
    box(c-.018,c+.018,.05,h,-.13,-.055,m); box(c+.09,c+.12,1.0,1.20,-.07,-.01,'steel')
    if wicket: a=c+.10; b=x1-.35; [box(*q,-.105,-.065,m,.006) for q in((a,a+.04,.12,2.02),(b-.04,b,.12,2.02),(a,b,1.98,2.02))]
    return [(x0,0),(x1,0),(x1,h),(x0,h)]
def pier(x,w,h,m='ybr',cap='conc'):
    box(x-w/2,x+w/2,-.1,h-.16,0,.16,m,.008); box(x-w/2+.11,x+w/2-.11,.55,h-.75,.16,.185,'ybd'); box(x-w/2-.04,x+w/2+.04,-.1,.34,0,.21,cap)
    for i,d in enumerate((.20,.25)): box(x-w/2-.03-.04*i,x+w/2+.03+.04*i,h-.42+.10*i,h-.32+.10*i,0,d,'ybd')
def gat_a(W,H):      # brick posts, a white iron gate under a small tin roof
    g=leafs(.72,W-.72,2.62,'wpt',.46,'wpt'); wall(W,H,[g],'crm',.30); pier(.36,.62,H-.10); pier(W-.36,.62,H-.10); box(.62,W-.62,2.62,2.76,-.20,.10,'umber'); box(.45,W-.45,2.76,2.84,0,.62,'mar'); box(.45,W-.45,2.70,2.78,.54,.63,'mar'); box(-.5,W+.5,H-.12,H+.1,0,.30,'mar'); box(.7,W-.7,-.5,.05,-.3,.10,'conc'); box(W/2+.62,W/2+.90,2.30,2.42,-.07,-.06,'signb') if False else None
def gat_b(W,H):      # a dark blue-grey gate with scrolls in a wine-red painted surround
    g=leafs(.62,W-.62,2.72,'gpt',.52,'bronze'); wall(W,H,[g],'ybr',.30); rim(.62,W-.62,0,2.72,.26,.06,'mar',False)
    for s in(.62+.68,W-.62-.68):
        for z in(.95,): ring(s,z,.36,.44,'bronze',.013,.10,40,.16,4); ring(s,z,.17,.22,'bronze',.010,.10,32,.2,4)
    base(W,.36,'conc',.09,[(.36,W-.36)]); box(-.5,W+.5,H-.20,H+.1,0,.16,'ybd'); dent(W,H-.34,.12,.24,.08,'ybd'); lampw(.18,2.3); box(W-.24,W-.06,1.32,1.60,0,.05,'steel',.005)
def gat_c(W,H):      # a carved walnut gate in a border of blue tile, yellow brick round it
    x0,x1=.80,W-.80; h=2.70; box(x0,x1,.03,h,-.26,-.21,'wcar'); n=4; w=(x1-x0)/n
    for i in range(n):
        a=x0+i*w+.03; b=a+w-.06
        for c,d in((.10,.62),(.70,1.62),(1.70,2.12)):
            box(a,b,c,d,-.21,-.165,'wcar',.012); box(a+.06,b-.06,c+.06,d-.06,-.165,-.14,'wood',.010); m=((a+b)/2,(c+d)/2); k=min(b-a,d-c)*.5-.10; ring(m[0],m[1],k,k*(1.5 if d-c>.8 else 1),'wcar',.014,.135,32,.18,6); ring(m[0],m[1],k*.45,k*.45,'wcar',.012,.135,24,.2,5)
        box(a,b,2.20,2.66,-.21,-.15,'wcar',.012)
        for q in range(4): ring(a+(b-a)*(q+.5)/4,2.43,.045,.15,'wood',.010,.14,20)
    box(W/2-.02,W/2+.02,.03,2.16,-.21,-.12,'wood'); box(W/2-.14,W/2-.10,1.0,1.22,-.14,-.07,'bronze'); box(W/2+.10,W/2+.14,1.0,1.22,-.14,-.07,'bronze'); g=[(x0,0),(x1,0),(x1,h),(x0,h)]; wall(W,H,[g],'ybr',.34)
    rim(x0,x1,0,h,.26,.05,'tilb',False); [box(a,b,c,d,.0,.075,'limed',.004) for a,b,c,d in((x0-.31,x0-.26,0,h+.31),(x1+.26,x1+.31,0,h+.31),(x0-.31,x1+.31,h+.26,h+.31),(x0-.03,x0,0,h),(x1,x1+.03,0,h),(x0-.03,x1+.03,h,h+.03))]
    base(W,.40,'gplinth',.07,[(x0-.32,x1+.32)]); box(-.5,W+.5,H-.18,H+.1,0,.12,'ybd'); lampw(W/2,2.98)
def grg_a(W,H):      # a cream house, a white iron gate for the car, a barred window, the brown painted foot
    g=leafs(4.35,7.35,2.62,'wpt',.40,'wpt'); w=win(1.05,2.35,1.30,2.62,2,'brownf',tr=.72,seed=211,grille=True); wall(W,H,[g,w],'crm',.32); rim(1.05,2.35,1.30,2.62,.12,.05,'wpl'); rim(4.35,7.35,0,2.62,.10,.05,'mar',False); base(W,.62,'mar',.05,[(4.2,7.5)]); box(-.5,4.2,.62,.67,0,.07,'conc'); box(7.5,W+.5,.62,.67,0,.07,'conc')
    pipe(W,3.12,drops=(3.55,)); ac(3.05,2.35) if False else ac(.10,2.25) if False else None; meter(3.15,1.25); box(-.5,W+.5,H-.22,H-.12,0,.08,'wpl'); box(-.5,W+.5,H-.12,H+.1,0,.18,'wpl'); box(7.72,7.80,.2,H,.02,.11,'zn'); box(5.62,6.02,2.26,2.40,-.07,-.055,'signb')
def yw_a(W,H):      # a new house of yellow pressed brick: two barred windows high up, a stone foot, sunk panels
    hs=[win(1.25,2.55,1.35,2.72,2,'brownf',tr=.72,seed=221,grille=True),win(5.45,6.75,1.35,2.72,2,'brownf',tr=.72,seed=224,grille=True)]; wall(W,H,hs,'ybr',.34)
    for a,b in((1.25,2.55),(5.45,6.75)): rim(a,b,1.35,2.72,.13,.05,'ybd'); box((a+b)/2-.10,(a+b)/2+.10,2.72,2.98,0,.09,'limed',.01)
    for x in(0,4,8): box(x-.30,x+.30,.5,H-.42,0,.075,'ybr',.004); box(x-.36,x+.36,H-.52,H-.40,0,.12,'ybd')
    base(W,.62,'gplinth',.08); box(-.5,W+.5,.62,.68,0,.11,'limed'); dent(W,H-.36,.13,.24,.10,'ybd'); box(-.5,W+.5,H-.23,H+.1,0,.16,'ybd'); pipe(W,3.02,drops=(3.45,)); box(4.52,4.60,.1,H,.09,.17,'zn'); ac(3.92,2.0) if False else None; meter(7.35,1.2)
def yw_u(W,H):      # the floor above it: wide windows, a brick band, a cooler
    hs=[win(.95,2.85,.78,2.28,3,'brownf',tr=None,seed=231),win(5.15,7.05,.78,2.28,3,'brownf',tr=None,seed=236)]; wall(W,H,hs,'ybr',.34)
    for a,b in((.95,2.85),(5.15,7.05)): rim(a,b,.78,2.28,.13,.05,'ybd')
    for x in(0,4,8): box(x-.30,x+.30,-.1,H-.40,0,.075,'ybr',.004)
    box(-.5,W+.5,-.1,.14,0,.12,'ybd'); dent(W,H-.42,.13,.24,.10,'ybd'); box(-.5,W+.5,H-.29,H+.1,0,.18,'ybd'); ac(3.95,.55) if False else ac(3.42,.50); box(4.52,4.60,-.1,H,.09,.17,'zn')
def hov_a(W,H):      # the wall of a yard: old burnt brick, a concrete foot, a course set on edge and a strip of tin on top
    wall(W,H,[],'obr',.3); base(W,.44,'conc',.07); box(2.55,2.60,.44,H-.2,-.02,.012,'dark') if False else None
    for x in(.0,4.0,8.0): box(x-.24,x+.24,.44,H-.16,0,.06,'obr',.004)
    for i in range(-3,int(W/.105)+3): box(i*.105+.006,i*.105+.097,H-.30,H-.13,0,.05 if i%2 else .062,'ybd')
    box(-.5,W+.5,H-.13,H-.07,0,.13,'zn'); box(-.5,W+.5,H-.07,H+.1,0,.17,'zn')
def hov_b(W,H):      # the wall of a yard: plaster, here and there fallen off the brick, a brown painted foot
    r=random.Random(5); hs=[]
    for cx,cz,rx,rz in((1.6,.95,.55,.30),(5.7,1.62,.38,.22),(6.9,.86,.44,.20)): hs.append([(cx+rx*(1+r.uniform(-.28,.28))*math.cos(t),cz+rz*(1+r.uniform(-.3,.3))*math.sin(t)) for t in [k/16*2*math.pi for k in range(16)]])
    plate([(-.5,-.5),(W+.5,-.5),(W+.5,H+.5),(-.5,H+.5)],hs,-.03,.03,'worn'); wall(W,H,[],'obr',.3).location.y+=.035; base(W,.58,'mar',.035); box(-.5,W+.5,.58,.62,0,.05,'conc'); box(-.5,W+.5,H-.14,H+.1,0,.13,'conc'); pipe(W,H-.34)
FR.update({'gat_a':(gat_a,4.2,3.3),'gat_b':(gat_b,4.2,3.3),'gat_c':(gat_c,4.2,3.4),'grg_a':(grg_a,8,3.6),'yw_a':(yw_a,8,3.6),'yw_u':(yw_u,8,3.1),'hov_a':(hov_a,8,2.6),'hov_b':(hov_b,8,2.6)})
# ================= v147: what the photographs of the great streets show most: walls in fields between pilasters with an iron or carved gate, shops with roller shutters,
# shops behind panels of aluminium, and the pierced metal screens along the road to the station
_r2=reset
def reset():
    _r2(); MT.update({'shut':mat('shut',col=(.50,.51,.52),rough=.42,metal=.25),'shut2':mat('shut2',col=(.30,.31,.33),rough=.42,metal=.25),'acp':mat('acp',col=(.72,.72,.71),rough=.30),'acj':mat('acj',col=(.16,.16,.16)),'acd':mat('acd',col=(.10,.105,.115),rough=.30),'scr':mat('scr',col=(.60,.61,.62),rough=.45,metal=.2),'hole':mat('hole',col=(.10,.12,.14)),'brg':mat('brg','granite_tile_03',1.2,(.52,.30,.24),sat=.9)})
def field(a,b,z0,z1):
    """a sunk field with a double moulding"""
    rim(a,b,z0,z1,.075,.045,'wsd'); rim(a+.17,b-.17,z0+.17,z1-.17,.035,.022,'wsd')
def pnl_a(W,H):      # the long wall before a court: fields between pilasters, a stone foot, a cornice with a little tin roof
    wall(W,H,[],'wpl',.3)
    for x in(0,3,6,9): box(x-.21,x+.21,.5,H-.36,0,.10,'wpl',.008); box(x-.27,x+.27,H-.46,H-.34,0,.15,'wsd',.01); box(x-.25,x+.25,.5,.68,0,.14,'wsd',.01)
    for x in(1.5,4.5,7.5): field(x-1.05,x+1.05,.92,H-.66)
    base(W,.5,'gplinth',.08); box(-.5,W+.5,H-.34,H-.24,0,.10,'wsd'); box(-.5,W+.5,H-.24,H-.12,0,.17,'wsd'); box(-.5,W+.5,H-.12,H+.1,0,.26,'zn')
def _gatewall(W,H,x0,x1,h,plinth='gplinth'):
    g=[(x0,0),(x1,0),(x1,h),(x0,h)]; wall(W,H,[g],'wpl',.32); rim(x0,x1,0,h,.17,.07,'wsd',False)
    for x in(.17,W-.17): box(x-.17,x+.17,.5,H-.36,0,.12,'wpl',.008); box(x-.21,x+.21,H-.46,H-.34,0,.17,'wsd',.01)
    base(W,.5,plinth,.08,[(x0-.17,x1+.17)]); box(-.5,W+.5,H-.34,H-.24,0,.10,'wsd'); box(-.5,W+.5,H-.24,H-.12,0,.17,'wsd'); box(-.5,W+.5,H-.12,H+.1,0,.26,'zn'); box(x0-.3,x1+.3,-.5,.04,-.3,.12,'conc')
def pgw(W,H):      # a white iron gate
    x0,x1=.62,W-.62; leafs(x0,x1,2.62,'wpt',.44,'wpt'); _gatewall(W,H,x0,x1,2.62)
    for s in(x0+.72,x1-.72): ring(s,.98,.34,.42,'wpt',.012,.10,40,.16,4)
def pgb(W,H):      # a carved walnut gate
    x0,x1=.66,W-.66; h=2.60; box(x0,x1,.03,h,-.26,-.21,'wcar'); n=4; w=(x1-x0)/n
    for i in range(n):
        a=x0+i*w+.03; b=a+w-.06
        for c,d in((.10,.66),(.74,1.72),(1.80,2.52)):
            box(a,b,c,d,-.21,-.165,'wcar',.012); box(a+.06,b-.06,c+.06,d-.06,-.165,-.14,'wood',.010); m=((a+b)/2,(c+d)/2); k=min(b-a,d-c)*.5-.10; ring(m[0],m[1],k,k*(1.5 if d-c>.8 else 1),'wcar',.014,.135,32,.18,6); ring(m[0],m[1],k*.45,k*.45,'wcar',.012,.135,24,.2,5)
    box(W/2-.022,W/2+.022,.03,h,-.21,-.12,'wood'); box(W/2-.14,W/2-.10,1.0,1.22,-.14,-.07,'bronze'); box(W/2+.10,W/2+.14,1.0,1.22,-.14,-.07,'bronze'); _gatewall(W,H,x0,x1,h,'mar')
def pgg(W,H):      # a dark grey iron gate with a bronze scroll
    x0,x1=.62,W-.62; leafs(x0,x1,2.62,'gpt',.50,'bronze'); _gatewall(W,H,x0,x1,2.62,'mar')
    for s in(x0+.72,x1-.72): ring(s,.98,.34,.42,'bronze',.012,.10,40,.16,4); ring(s,.98,.16,.20,'bronze',.009,.10,32,.2,4)
    lampw(.17,2.2)
def _shutter(a,b,h,m):
    n=int(h/.085)
    for i in range(n): z=h*i/n; box(a,b,z+.004,z+h/n-.006,-.20,-.165 if i%2 else -.158,m,.006)
    box(a,b,0,.09,-.18,-.13,'dark'); box(a,b,h-.02,h+.26,-.22,-.06,m); box((a+b)/2-.12,(a+b)/2+.12,.16,.21,-.16,-.12,'dark')
def shu_a(W,H):      # a row of workshops and stores: roller shutters, one of them up, piers of brown granite
    a0=[(.30,2.80),(3.24,5.76),(6.20,8.70)]; wall(W,H,[[(a,0),(b,0),(b,2.92),(a,2.92)] for a,b in a0],'wpl',.34)
    _shutter(*a0[0],2.66,'shut'); _shutter(*a0[2],2.66,'shut2'); a,b=a0[1]; shopglass(a+.02,b-.02,0,2.66,'silver','food',171,True,.14); box(a,b,2.64,2.92,-.24,-.04,'shut')
    for q in(.0,3.02,5.98,W): box(q-.21,q+.21,-.1,2.98,0,.07,'brg')
    box(-.5,W+.5,2.98,3.08,0,.16,'wsd'); box(-.5,W+.5,3.62,3.72,0,.12,'wsd'); box(-.5,W+.5,3.72,H+.1,0,.22,'zn'); steps(.2,W-.2,1,.10,.50,'conc'); ac(1.55,3.10) if False else None
def alu_a(W,H):      # a shop clad with panels of aluminium: a broad band for the name over a front all of glass
    wall(W,H,[[(.42,0),(W-.42,0),(W-.42,2.86),(.42,2.86)]],'acp',.34)
    for i in range(3): a=.42+i*2.72; shopglass(a+.02,a+2.70,0,2.84,'acd',('cloth','phone','food')[i],181+i,i==1,.10)
    box(-.5,W+.5,2.86,4.04,0,.16,'acp'); box(-.5,W+.5,4.04,H+.1,0,.21,'acd'); box(-.5,W+.5,2.80,2.88,0,.20,'acd')
    for x in range(0,10): k=x*1.0; box(k-.008,k+.008,2.88,4.04,.155,.163,'acj')
    box(-.5,W+.5,3.452,3.466,.155,.163,'acj')
    for a,b in((-.5,.42),(W-.42,W+.5)):
        box(a,b,-.1,2.86,0,.10,'acp')
        for z in(.55,1.30,2.05): box(a,b,z-.008,z+.008,.095,.103,'acj')
        box(a,b,-.1,.28,0,.13,'gplinth')
    steps(.3,W-.3,1,.12,.55,'gplinth'); [box(q-.30,q+.30,2.78,2.81,.02,.17,'warm') for q in(1.8,4.5,7.2)]
def scr_a(W,H):      # the screens beside the road to the station: bent posts, sheet metal with rows of slots, a plain field below
    box(-.5,W+.5,-.5,H-.02,-.06,-.02,'scr')
    for x in(0,2.0,4.0): box(x-.055,x+.055,-.5,H-.28,0,.12,'steel',.006); box(x-.055,x+.055,H-.34,H+.04,.02,.26,'steel',.006)
    for z in(.06,1.52,H-.42): box(-.5,W+.5,z-.035,z+.035,-.02,.035,'steel')
    for r_ in range(int((H-.55-1.60)/.088)):
        z=1.64+r_*.088
        for i in range(int(W/.16)+1): x=i*.16+(.08 if r_%2 else 0); box(x-.052,x+.052,z-.020,z+.020,-.02,-.0165,'hole')
    for r_ in range(4):
        z=H-.32+r_*.082
        for i in range(int(W/.16)+1): x=i*.16+(.08 if r_%2 else 0); box(x-.052,x+.052,z-.018,z+.018,-.02,-.0165,'hole')
    box(-.5,W+.5,-.5,.05,-.1,.14,'conc')
FR.update({'pnl_a':(pnl_a,9,3.4),'pgw':(pgw,4.5,3.4),'pgb':(pgb,4.5,3.4),'pgg':(pgg,4.5,3.4),'shu_a':(shu_a,9,3.9),'alu_a':(alu_a,9,4.2),'scr_a':(scr_a,4,3.3)})
def par_a(W,H):      # a curved gable over the middle of the front, posts with balls: the skyline of the new trading houses
    c=W/2; o=[(0,0),(W,0),(W,.62),(c+2.3,.62)]+[(c+2.3-.35*(1-math.cos(t)),.62+.35*math.sin(t)) for t in(.4,.8,1.2,1.57)]+[(c+1.95*math.cos(t),.97+.42*math.sin(t)) for t in [math.pi*i/14 for i in range(1,14)]]; o+=[(2*c-x,z) for x,z in reversed(o[3:8])]+[(0,.62)]
    q=[]; [q.append(p) for p in o if not q or math.dist(p,q[-1])>.005]; plate(q,[],-.02,.22,'limed'); box(c-1.1,c+1.1,.30,.92,.20,.24,'trav'); box(-.0,c-2.35,.56,.66,-.05,.28,'limed'); box(c+2.35,W,.56,.66,-.05,.28,'limed')
    for i in range(12):
        t0,t1=math.pi*i/12,math.pi*(i+1)/12; a=(c+2.0*math.cos(t0),1.0+.44*math.sin(t0)); b=(c+2.0*math.cos(t1),1.0+.44*math.sin(t1)); l=math.dist(a,b); me=bpy.data.meshes.new('r'); dx,dz=(b[0]-a[0])/l,(b[1]-a[1])/l; nx,nz=dz,-dx; 
        if nz<0 or (nz==0 and nx*(a[0]-c)<0): nx,nz=-nx,-nz
        w=.07; p=[a,b,(b[0]+nx*w,b[1]+nz*w),(a[0]+nx*w,a[1]+nz*w)]; v=[(x,-.30,z) for x,z in p]+[(x,.06,z) for x,z in p]; me.from_pydata(v,[],[(0,1,2,3),(3,2,6,7),(0,4,5,1),(7,6,5,4)]); ob=bpy.data.objects.new('r',me); me.materials.append(MT['limed']); bpy.context.scene.collection.objects.link(ob)
    for x in(.24,W/4-.1,3*W/4+.1,W-.24): box(x-.21,x+.21,0,.82,-.10,.30,'limed',.01); box(x-.27,x+.27,.82,.90,-.16,.36,'limed'); ball(x,.10,1.05,.15,'limed')
def par_b(W,H):      # a stepped wall top with panels and little pillars between
    box(0,W,0,.14,-.05,.30,'limed'); box(0,W,.58,.70,-.05,.30,'limed'); n=36
    for i in range(n):
        x=(i+.5)*W/n
        if all(abs(x-p)>.30 for p in(0,3,6,9)) and not 3.2<x<5.8: box(x-.055,x+.055,.14,.58,.06,.20,'limed',.02)
    for x in(.22,3,6,W-.22): box(x-.22,x+.22,0,.84,-.08,.32,'limed',.01); box(x-.28,x+.28,.84,.92,-.14,.38,'limed')
    box(3.2,5.8,.14,.98,-.02,.24,'trav'); box(3.35,5.65,.98,1.08,-.08,.32,'limed'); box(3.7,5.3,1.08,1.28,-.02,.24,'limed'); box(3.6,5.4,1.28,1.36,-.08,.30,'limed'); box(3.6,5.4,.30,.82,.24,.27,'limed')
FR.update({'par_a':(par_a,9,1.5),'par_b':(par_b,9,1.4)})
for n,(f,W,H) in (FR.items() if __name__=='__main__' and not os.environ.get('FDEF') else ()):
    if ONLY and n not in ONLY: continue
    reset(); f(W,H); sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.use_denoising=True; sc.render.threads_mode='FIXED'; sc.render.threads=2; sc.view_settings.view_transform='Standard'
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=1.0
    cam=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',cam); sc.collection.objects.link(o); sc.camera=o; cam.type='ORTHO'; cam.ortho_scale=max(W,H); o.location=(W/2,-10,H/2); o.rotation_euler=(math.pi/2,0,0)
    px=1024 if W<13 else 2048; sc.render.resolution_x=px; sc.render.resolution_y=int(round(px*H/W/4)*4); sc.render.image_settings.file_format='PNG'
    sc.render.filepath=f'{OUT}/{n}_c.png'; bpy.ops.render.render(write_still=True)
    # relief: the way every point faces; glass: white
    nm=bpy.data.materials.new('n'); nm.use_nodes=True; nt=nm.node_tree; g=nt.nodes.new('ShaderNodeNewGeometry'); vm=nt.nodes.new('ShaderNodeVectorMath'); vm.operation='MULTIPLY_ADD'; vm.inputs[1].default_value=(.5,-.5,.5); vm.inputs[2].default_value=(.5,.5,.5); sp=nt.nodes.new('ShaderNodeSeparateXYZ'); cb=nt.nodes.new('ShaderNodeCombineXYZ'); e=nt.nodes.new('ShaderNodeEmission')
    nt.links.new(g.outputs['Normal'],vm.inputs[0]); nt.links.new(vm.outputs[0],sp.inputs[0]); nt.links.new(sp.outputs[0],cb.inputs[0]); nt.links.new(sp.outputs[2],cb.inputs[1]); nt.links.new(sp.outputs[1],cb.inputs[2]); nt.links.new(cb.outputs[0],e.inputs[0]); nt.links.new(e.outputs[0],nt.nodes['Material Output'].inputs[0])
    sc.view_settings.view_transform='Raw'; sc.cycles.samples=8; sc.cycles.use_denoising=False; sc.view_layers[0].material_override=nm; sc.render.filepath=f'{OUT}/{n}_n.png'; bpy.ops.render.render(write_still=True)
    sy=nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(g.outputs['Position'],sy.inputs[0]); ma=nt.nodes.new('ShaderNodeMath'); ma.operation='MULTIPLY_ADD'; ma.inputs[1].default_value=-1/3; ma.inputs[2].default_value=.5; nt.links.new(sy.outputs[1],ma.inputs[0]); nt.links.new(ma.outputs[0],e.inputs[0]); sc.render.image_settings.color_depth='16'; sc.cycles.samples=1; sc.render.filepath=f'{OUT}/{n}_h.png'; bpy.ops.render.render(write_still=True); sc.render.image_settings.color_depth='8'; sc.cycles.samples=8
    sc.view_layers[0].material_override=None
    for m in bpy.data.materials:
        if m.use_nodes and m.name!='n':
            nt=m.node_tree; e=nt.nodes.new('ShaderNodeEmission'); g_=m.get('glass',0); e.inputs[0].default_value=(g_,g_,g_,1); nt.links.new(e.outputs[0],nt.nodes['Material Output'].inputs[0])
    sc.render.filepath=f'{OUT}/{n}_g.png'; bpy.ops.render.render(write_still=True); print('FRONT',n,flush=True)
