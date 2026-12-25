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
def reset():
    global MT
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MT={'brick':mat('brick','brick_wall_003',2.0,(1.45,1.40,1.25),sat=.72),'brick2':mat('brick2','brick_wall_11',1.5,(2.3,2.15,1.85),sat=.6),'red':mat('red','brick_wall_09',2.0),
     'plaster':mat('plaster','grey_plaster_03',3.0,(1.55,1.55,1.5),sat=.6),'clay':mat('clay','clay_plaster',3.0,(2.3,2.35,2.35),sat=.45),'old':mat('old','grey_plaster_02',3.0,(1.25,1.2,1.1)),'smooth':mat('smooth','beige_wall_002',2.0,(1.95,2.0,2.05),bump=.4,sat=.35),
     'plinth':mat('plinth','granite_tile_04',2.0,(1.25,1.22,1.18),sat=.6),'lime':mat('lime','marble_01',2.6,(1.60,1.62,1.62),bump=.5,sat=.62),'limed':mat('limed','marble_01',1.7,(1.72,1.75,1.77),bump=.3,sat=.55),'gplinth':mat('gplinth','granite_tile_03',1.6,(.95,1.0,1.08),sat=.3),'dframe':mat('dframe',col=(.055,.045,.038),rough=.4),
     'white':mat('white','beige_wall_002',1.0,(2.2,2.3,2.4),bump=.3,sat=.2),'cream':mat('cream','beige_wall_002',1.0,(2.0,1.95,1.8),sat=.4),
     'frame':mat('frame',col=(.82,.82,.80),rough=.4),'brownf':mat('brownf',col=(.20,.105,.05),rough=.5),'glass':mat('glass',col=(.035,.05,.06),rough=.05),'curtain':mat('curtain',col=(.17,.16,.14)),
     'wood':mat('wood','brown_planks_03',1.2,(.95,.75,.6)),'carved':mat('carved','brown_planks_03',.6,(1.0,.72,.5)),'green':mat('green',col=(.055,.19,.11),rough=.45),'blue':mat('blue',col=(.05,.20,.33),rough=.45),'brownm':mat('brownm',col=(.115,.045,.022),rough=.4),'silver':mat('silver',col=(.40,.41,.42),rough=.4,metal=.4),'gold':mat('gold',col=(.42,.29,.09),rough=.45,metal=.4),'paxsa':mat('paxsa','clay_plaster',3.0,(1.9,1.75,1.5),sat=.8),'iron':mat('iron',col=(.045,.045,.05),rough=.5,metal=.4),
     'pipe':mat('pipe',col=(.75,.52,.04),rough=.5),'tile':mat('tile',col=(.02,.27,.36),rough=.25),'tile2':mat('tile2',col=(.02,.09,.30),rough=.25),'dark':mat('dark',col=(.02,.02,.022)),'anth':mat('anth',col=(.040,.043,.047),rough=.4),'trav':mat('trav','marble_01',2.2,(1.66,1.58,1.42),bump=.4,sat=.7),'slat':mat('slat','brown_planks_03',.9,(1.25,.88,.60)),'terra':mat('terra','beige_wall_002',2.0,(1.32,.98,.72),bump=.4),'warm':mat('warm',col=(.90,.78,.55),rough=.4),'steel':mat('steel',col=(.55,.56,.57),rough=.35,metal=.6),'conc':mat('conc','grey_plaster_02',2.0,(1.0,1.0,1.0))}
    MT['glass']['glass']=1; MT['curtain']['glass']=.6
def box(x0,x1,z0,z1,y0,y1,m,bev=0.0):
    """x across, z up, y towards the viewer is negative"""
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
FR={'mah_a':(mah_a,8,3.6),'mah_b':(mah_b,8,3.6),'mah_c':(mah_c,8,3.6),'mah_up':(mah_up,6,3.1),'mah_d':(mah_d,8,3.6),'mah_e':(mah_e,8,3.6),'mah_f':(mah_f,8,3.6),'rus_a':(rus_a,9,4.6),'rus_b':(rus_b,9,4.6),'pub_a':(pub_a,9,3.8),'pub_b':(pub_b,9,9.0),**{f'shop{k}':(shop1(k,*q),4.5,3.9) for k,q in enumerate(SHOPS)},'dom_a':(dom_a,13.2,8.4),'dom_b':(dom_b,13.2,8.4),'sac_a':(sac_a,8,5),'mah_plain':(plain('clay'),6,6),'rus_plain':(plain('brick'),6,6),'pub_plain':(plain('smooth'),6,6)}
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
def mod_dom(W,H):      # the flats done up: smooth cream and terracotta, every loggia glazed the same way
    fl=3; fh=H/fl; bay=W/4; hs=[]; balc=(1,2)
    for k in range(fl):
        for i in range(4):
            x=(i+.5)*bay; z=k*fh
            if i in balc: hs.append([(x-1.5,z+.12),(x+1.5,z+.12),(x+1.5,z+fh-.16),(x-1.5,z+fh-.16)])
            else: hs.append(pane(x-.85,x+.85,z+.82,z+2.36,2,seed=k*7+i)); box(x-.92,x+.92,z+.74,z+.82,0,.10,'conc')
    wall(W,H,hs,'cream')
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
