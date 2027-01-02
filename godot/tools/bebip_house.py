# The house of the lift game "BEBIP" beside the crash test centre. Metres; x right, -y towards the street, z up. 0,0,0: middle of the front, at the ground.
# house.py OUTDIR [nobake]
import bpy,bmesh,sys,math,numpy as np
from mathutils import Vector,Matrix
O=sys.argv[-1] if sys.argv[-1]!='nobake' else sys.argv[-2]; BAKE='nobake' not in sys.argv
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
BRICK,METAL,STEEL,GRAN,GLASS,CONC,BLACK,LED,RED,POST,ROOF,PANEL,FLOOR,SIGNSIDE,REDLED,CREAM=range(16)
class Part:
    def __init__(s,name): s.name=name; s.bm=bmesh.new(); s.uv=s.bm.loops.layers.uv.new('UV1'); s.id=s.bm.faces.layers.int.new('id')
    def box(s,x0,x1,y0,y1,z0,z1,m,bev=0.0,skip=''):
        b=bmesh.new(); bmesh.ops.create_cube(b,size=1.0,matrix=Matrix.Translation(((x0+x1)/2,(y0+y1)/2,(z0+z1)/2))@Matrix.Diagonal((x1-x0,y1-y0,z1-z0,1)))
        if skip:
            N={'x':(-1,0,0),'X':(1,0,0),'y':(0,-1,0),'Y':(0,1,0),'z':(0,0,-1),'Z':(0,0,1)}
            for c in skip:
                for f in [f for f in b.faces if f.normal.dot(Vector(N[c]))>.9]: b.faces.remove(f)
        elif bev: bmesh.ops.bevel(b,geom=b.edges[:],offset=bev,segments=2,profile=.5,affect='EDGES')
        s.add(b,m)
    def add(s,b,m,uv=None):
        b.normal_update(); vs={v:s.bm.verts.new(v.co) for v in b.verts}
        for f in b.faces:
            g=s.bm.faces.new([vs[v] for v in f.verts]); g[s.id]=m; n=f.normal
            for l in g.loops:
                p=l.vert.co
                if uv: l[s.uv].uv=uv(p,n)
                elif abs(n.z)>.7: l[s.uv].uv=(p.x,-p.y)
                elif abs(n.y)>=abs(n.x): l[s.uv].uv=(p.x if n.y<0 else -p.x,p.z)
                else: l[s.uv].uv=(p.y if n.x>0 else -p.y,p.z)
        b.free()
    def quad(s,pts,m,uvs):
        g=s.bm.faces.new([s.bm.verts.new(p) for p in pts]); g[s.id]=m
        for l,u in zip(g.loops,uvs): l[s.uv].uv=u
    def obj(s):
        me=bpy.data.meshes.new(s.name); ids=[f[s.id] for f in s.bm.faces]; s.bm.to_mesh(me); o=bpy.data.objects.new(s.name,me); sc.collection.objects.link(o)
        a=me.color_attributes.new('Color','FLOAT_COLOR','CORNER'); k=0
        for p in me.polygons:
            for _ in p.loop_indices: a.data[k].color=(ids[p.index]*10/255,1,1,1); k+=1
        return o
H=Part('house'); W=7.0; D=6.6
TX0,TX1=-5.4,-1.8; DC=-3.6; DW=1.05; DH=2.45; TY=-.35         # the lift's tower, the door's middle, half its width, its height
# ---- ground floor: brick between granite foot and a steel band
WH=9.6; LOW=4.5
H.box(-W,TX0,0,D,.0,LOW,BRICK,skip='zZX'); H.box(TX0,-W,0,D,0,0,ROOF) if False else None
H.box(-W,-W+.0001+TX0+W,0,D,LOW,LOW+.0001,ROOF,skip='zxXyY')
H.box(TX1,W,0,D,0,LOW-.25,BRICK,skip='zZx'); H.box(TX0,TX1,3.3,D,0,LOW-.25,BRICK,skip='zZxXy')
for x0,x1,y0,y1 in ((-W-.05,TX0,-.05,0),(TX1,W+.05,-.05,0),(-W-.05,-W,0,D+.05),(W,W+.05,0,D+.05),(-W,W,D,D+.05)): H.box(x0,x1,y0,y1,0,.48,GRAN,.012)
# brick piers between the showcases
PX=(-1.55,1.25,4.05,6.72)
for x in PX: H.box(x-.27,x+.27,-.12,0,.0,LOW-.25,BRICK,skip='zZY'); H.box(x-.30,x+.30,-.17,0,0,.48,GRAN,.012)
H.box(TX1,W+.10,-.20,D+.10,LOW-.25,LOW,BLACK,.015); H.box(-W-.10,TX0,-.12,D+.10,LOW,LOW+.22,BLACK,.015)
# three showcases with the game's posters
for i in range(3):
    c=(PX[i]+PX[i+1])/2; w,h=.80,2.55; z0=.92
    H.box(c-w-.09,c+w+.09,-.11,0,z0-.09,z0+h+.09,BLACK,.014)
    u0,u1=i/3+.002,(i+1)/3-.002; y=-.113
    H.quad([(c-w,y,z0),(c+w,y,z0),(c+w,y,z0+h),(c-w,y,z0+h)],POST,[(u0,0),(u1,0),(u1,1),(u0,1)])
    for a,b,e,f in ((c-w-.05,c-w,z0-.05,z0+h+.05),(c+w,c+w+.05,z0-.05,z0+h+.05),(c-w,c+w,z0-.05,z0),(c-w,c+w,z0+h,z0+h+.05)): H.box(a,b,-.15,-.11,e,f,STEEL,.006)
    H.box(c-.62,c+.62,-.34,-.20,z0+h+.26,z0+h+.32,BLACK,.008); H.box(c-.58,c+.58,-.33,-.21,z0+h+.252,z0+h+.259,LED,skip='XxYyZ')
    for s in (-.5,.5): H.box(c+s-.015,c+s+.015,-.22,0,z0+h+.275,z0+h+.305,BLACK)
# ---- upper floors: standing-seam metal, a ribbon of windows, room for the name
RZ0,RZ1=4.95,6.20; RX0,RX1=-1.25,6.55
def wall(x0,x1,z0,z1): H.box(x0,x1,0,.02,z0,z1,METAL,skip='YxXzZ')
wall(TX1,W,LOW,RZ0); wall(TX1,W,RZ1,WH); wall(TX1,RX0,RZ0,RZ1); wall(RX1,W,RZ0,RZ1)
H.box(W-.02,W,0,D,LOW,WH,METAL,skip='xyYzZ'); H.box(-1.8,W,D-.02,D,LOW,WH,METAL,skip='yxXzZ'); H.box(TX0,TX1,D-.02,D,LOW,WH,METAL,skip='yxXzZ'); H.box(TX0,TX0+.02,3.2,D,LOW,WH,METAL,skip='XyYzZ')
for z0,z1 in ((LOW,RZ0-.06),(RZ1+.06,WH)):
    n=int((W-TX1)/.44)
    for k in range(1,n): x=TX1+k*(W-TX1)/n; H.box(x-.018,x+.018,-.045,0,z0,z1,METAL,skip='YzZ')
for k in range(1,15): y=k*D/15; H.box(W,W+.045,y-.018,y+.018,LOW,WH,METAL,skip='xzZ')
for k in range(1,26): x=-W+1.6+k*(2*W-1.6)/26; H.box(x-.018,x+.018,D,D+.045,LOW,WH,METAL,skip='yzZ')
for k in range(1,8): y=3.2+k*(D-3.2)/8; H.box(TX0-.045,TX0,y-.018,y+.018,LOW+.22,WH,METAL,skip='XzZ')
# the ribbon: glass 22 cm back in a steel frame
H.box(RX0,RX1,0,.24,RZ0,RZ0+.001,BLACK,skip='zxXyY'); H.box(RX0,RX1,0,.24,RZ1-.001,RZ1,BLACK,skip='ZxXyY'); H.box(RX0,RX0+.001,0,.24,RZ0,RZ1,BLACK,skip='xyYzZ'); H.box(RX1-.001,RX1,0,.24,RZ0,RZ1,BLACK,skip='XyYzZ')
H.quad([(RX0,.22,RZ0),(RX1,.22,RZ0),(RX1,.22,RZ1),(RX0,.22,RZ1)],GLASS,[(0,0),(RX1-RX0,0),(RX1-RX0,RZ1-RZ0),(0,RZ1-RZ0)])
for k in range(7): x=RX0+k*(RX1-RX0)/6; H.box(x-.03,x+.03,.12,.22,RZ0,RZ1,BLACK,skip='YzZ')
for a,b,c,d in ((RX0-.07,RX1+.07,RZ0-.07,RZ0),(RX0-.07,RX1+.07,RZ1,RZ1+.07),(RX0-.07,RX0,RZ0,RZ1),(RX1,RX1+.07,RZ0,RZ1)): H.box(a,b,-.06,.02,c,d,BLACK,.01)
H.box(TX1,W+.12,-.12,D+.12,WH,WH+.30,BLACK,.02); H.box(TX0-.10,TX1,3.1,D+.12,WH,WH+.30,BLACK,.02); H.box(TX0,W,.1,D-.1,WH+.05,WH+.0501,ROOF,skip='zxXyY')
for x,y in ((1.2,4.2),(4.4,4.4)):
    H.box(x-.75,x+.75,y-.5,y+.5,WH+.15,WH+1.05,CONC,.02)
    for k in range(8): H.box(x-.68,x+.68,y-.515,y-.5,WH+.25+k*.095,WH+.29+k*.095,BLACK)
# the side door, its lamp, the rain pipe
H.box(W,W+.05,3.2,4.3,.06,2.25,BLACK,.01); H.box(W+.05,W+.075,3.3,4.2,.14,2.17,METAL,.008); H.box(W+.075,W+.13,4.05,4.09,1.0,1.18,STEEL,.006); H.box(W,W+.22,3.55,3.95,2.45,2.55,BLACK,.01); H.box(W+.03,W+.20,3.58,3.92,2.443,2.449,LED,skip='XxYyZ')
H.box(W+.02,W+.12,.25,.35,.1,WH,BLACK,.02)
# ---- the lift's tower: a steel cage with glass, the shaft's concrete behind
TH=13.4; GZ=4.15
H.box(TX0+.1,TX1-.1,3.0,3.2,GZ-.3,TH-.1,CONC,skip='zZxXY'); H.box(TX0,TX1,3.2,3.22,LOW,TH,METAL,skip='yzZ')
for x in (TX0,TX1-.16):
    for y in (TY,1.35,3.04): H.box(x,x+.16,y,y+.16,GZ-.4,TH,BLACK,.01)
n=3
for k in range(n+1):
    z=GZ-.05+k*(TH-GZ)/n
    H.box(TX0,TX1,TY,TY+.14,z-.09,z+.09,BLACK,.01); H.box(TX0,TX0+.14,TY,3.2,z-.09,z+.09,BLACK,.01); H.box(TX1-.14,TX1,TY,3.2,z-.09,z+.09,BLACK,.01)
    if 0<k<n: H.box(TX0+.3,TX1-.3,2.80,3.0,z-.12,z+.05,STEEL,.01)
H.box(DC-.03,DC+.03,TY+.02,TY+.10,GZ,TH,BLACK)
H.box(TX0-.08,TX1+.08,TY-.08,3.3,TH,TH+.28,BLACK,.02); H.box(TX0+.1,TX1-.1,0,3.0,TH-.002,TH-.001,PANEL,skip='ZxXyY'); H.box(DC-.9,DC+.9,.9,2.3,TH+.28,TH+1.05,METAL,.02)
for s in (-1,1): H.box(DC+s*1.42-.035,DC+s*1.42+.035,2.86,3.0,GZ-.3,TH,STEEL); H.box(DC+s*1.42-.01,DC+s*1.42+.01,2.78,2.87,GZ-.3,TH,STEEL)
for s in (-.24,-.12,.12,.24): H.box(DC+s-.006,DC+s+.006,1.5,1.512,GZ,TH-.05,BLACK)
H.box(TX0+.14,TX1-.14,TY+.14,3.0,GZ-.20,GZ-.19,BLACK,skip='zxXyY')
# ---- its foot: a portal of granite, a deep steel reveal, the doors, the cabin one walks into
PZ=GZ-.14
H.box(TX0-.10,DC-DW-.24,TY-.16,.9,0,PZ,GRAN,.015); H.box(DC+DW+.24,TX1+.10,TY-.16,.9,0,PZ,GRAN,.015); H.box(DC-DW-.24,DC+DW+.24,TY-.16,.9,DH+.95,PZ,GRAN,.015)
for s in (-1,1): H.box(min(DC+s*DW,DC+s*(DW+.24)),max(DC+s*DW,DC+s*(DW+.24)),TY-.22,.9,0,DH+.24,STEEL,.012)
H.box(DC-DW,DC+DW,TY-.215,.9,DH,DH+.24,STEEL,.012); H.box(DC-DW-.24,DC+DW+.24,TY-.10,.5,DH+.24,DH+.95,BLACK,.01)
H.box(DC-DW-.24,DC+DW+.24,TY-.19,TY-.16,DH+.255,DH+.275,REDLED,skip='Y'); H.box(DC-DW-.24,DC+DW+.24,TY-.19,TY-.16,DH+.915,DH+.935,REDLED,skip='Y')
CX=1.15; CY0,CY1=.12,2.05; CH=2.5
H.quad([(DC-CX,CY1,.06),(DC+CX,CY1,.06),(DC+CX,CY1,CH),(DC-CX,CY1,CH)],STEEL,[(0,0),(2*CX,0),(2*CX,CH),(0,CH)])
H.quad([(DC-CX,CY0,.06),(DC-CX,CY1,.06),(DC-CX,CY1,CH),(DC-CX,CY0,CH)],STEEL,[(0,0),(2,0),(2,CH),(0,CH)])
H.quad([(DC+CX,CY1,.06),(DC+CX,CY0,.06),(DC+CX,CY0,CH),(DC+CX,CY1,CH)],STEEL,[(0,0),(2,0),(2,CH),(0,CH)])
H.quad([(DC-CX,CY0,.06),(DC+CX,CY0,.06),(DC+CX,CY1,.06),(DC-CX,CY1,.06)],FLOOR,[(0,0),(2*CX,0),(2*CX,2),(0,2)])
H.quad([(DC-CX,CY1,CH),(DC+CX,CY1,CH),(DC+CX,CY0,CH),(DC-CX,CY0,CH)],STEEL,[(0,0),(2*CX,0),(2*CX,2),(0,2)])
for s in (-1,1):       # returns beside the door
    a,b=sorted((DC+s*DW,DC+s*CX)); H.quad([(b,CY0,.06),(a,CY0,.06),(a,CY0,CH),(b,CY0,CH)],STEEL,[(0,0),(.1,0),(.1,CH),(0,CH)])
H.box(DC-.62,DC+.62,.55,1.65,CH-.03,CH-.005,PANEL,skip='Z')
for z in (.95,): 
    H.box(DC-CX+.05,DC+CX-.05,CY1-.07,CY1-.03,z-.02,z+.02,STEEL,.008)
    for s in (-1,1): a,b=sorted((DC+s*(CX-.07),DC+s*(CX-.03))); H.box(a,b,CY0+.15,CY1-.07,z-.02,z+.02,STEEL,.008)
H.box(DC+CX-.03,DC+CX,.45,.75,.85,1.75,BLACK,.004)
for k in range(10):
    for j in range(2): H.box(DC+CX-.038,DC+CX-.03,.53+j*.10,.57+j*.10,.95+k*.07,.985+k*.07,LED if (k*2+j)==19 else STEEL)
for a,b in ((DC-DW,DC+DW),): H.box(a,b,TY-.22,CY0,0,.06,FLOOR,skip='z')
# ---- paving before the house
H.box(-W-.3,W+.3,-2.05,0,-.15,.05,CONC,.01); H.box(DC-1.35,DC+1.35,-1.75,TY-.25,.05,.062,FLOOR,skip='z')
for s in (-1,1): H.box(DC+s*1.62-.09,DC+s*1.62+.09,-1.95,-1.77,.05,.95,BLACK,.01); H.box(DC+s*1.62-.092,DC+s*1.62+.092,-1.952,-1.768,.78,.86,REDLED,skip='zZ')
# ---- the name
fnt=bpy.data.fonts.load('/home/user/oyin/godot/fonts/Montserrat-ExtraBold.ttf')
def letters(txt,size,x,z,y,depth,track=1.0,m=RED):
    cu=bpy.data.curves.new('t','FONT'); cu.body=txt; cu.font=fnt; cu.size=size; cu.extrude=depth/2; cu.bevel_depth=.008; cu.bevel_resolution=1; cu.resolution_u=5; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.space_character=track
    o=bpy.data.objects.new('t',cu); sc.collection.objects.link(o); bpy.context.view_layer.update(); me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    b=bmesh.new(); b.from_mesh(me); M=Matrix.Translation((x,y,z))@Matrix.Rotation(math.pi/2,4,'X'); b.transform(M); b.normal_update(); fr=bmesh.new(); 
    vs={}
    for f in b.faces:
        g=H.bm.faces.new([vs.setdefault(v,None) or vs.__setitem__(v,H.bm.verts.new(v.co)) or vs[v] for v in f.verts]); g[H.id]=m if f.normal.y<-.9 else SIGNSIDE
        for l in g.loops: l[H.uv].uv=(l.vert.co.x,l.vert.co.z)
    xs=[v.co.x for v in b.verts]; zs=[v.co.z for v in b.verts]; print(txt,min(xs),max(xs),min(zs),max(zs)); b.free(); fr.free(); bpy.data.objects.remove(o)
letters('BEBIP',3.05,2.62,7.92,-.26,.16,1.06)
for x in (-.6,2.6,5.8): H.box(x-.03,x+.03,-.18,0,6.98,7.04,BLACK); H.box(x-.03,x+.03,-.18,0,8.80,8.86,BLACK)
H.box(-.85,6.1,-.20,-.15,6.98,7.04,BLACK); H.box(-.85,6.1,-.20,-.15,8.80,8.86,BLACK)
letters('QO‘RQINCHLI LIFT',.56,2.62,6.60,-.10,.06,1.12,CREAM)
house=H.obj()
# ---- what moves
parts=[]
for s,nm in ((-1,'leafL'),(1,'leafR')):
    p=Part(nm); a,b=(0,DW) if s>0 else (-DW,0); p.box(a+.004,b-.004,0,.05,.07,DH,STEEL,.006); parts.append(p)
c=Part('cab'); w,h,d0,d1=1.18,2.45,.25,2.45
c.box(-w,w,d0,d1,0,.10,BLACK,.01); c.box(-w,w,d0,d1,h-.12,h+.10,BLACK,.01); c.box(-w,w,d1-.03,d1,.1,h-.12,STEEL,skip='zZ')
for s in (-1,1): a,b=sorted((s*w,s*(w-.06))); c.box(a,b,d0,d0+.06,.1,h-.12,STEEL); c.box(a,b,d1-.06,d1,.1,h-.12,STEEL); c.box(a,b,d0,d1,.98,1.04,STEEL)
c.box(-w,w,d0,d0+.05,.98,1.04,STEEL); c.box(-w+.02,w-.02,d0+.01,d0+.03,.1,.98,METAL,skip='zZ'); c.box(-w+.1,w-.1,d0+.2,d1-.2,h-.14,h-.12,PANEL,skip='Z')
c.box(-.5,.5,d1-.9,d1-.5,h+.1,h+.45,BLACK,.02)
parts.append(c); mov=[p.obj() for p in parts]
g=Part('glass')
def pane(a,b,z0,z1):
    (xa,ya),(xb,yb)=a,b; L=math.hypot(xb-xa,yb-ya); g.quad([(xa,ya,z0),(xb,yb,z0),(xb,yb,z1),(xa,ya,z1)],GLASS,[(0,z0),(L,z0),(L,z1),(0,z1)])
pane((TX0+.1,TY+.06),(TX1-.1,TY+.06),GZ,TH); pane((TX0+.06,3.1),(TX0+.06,TY+.1),GZ,TH); pane((TX1-.06,TY+.1),(TX1-.06,3.1),GZ,TH)
glass=g.obj()
for o in [house,*mov,glass]:
    me=o.data; bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bm.to_mesh(me); bm.free(); print(o.name,len(me.polygons))
me=house.data; me.uv_layers.new(name='UV2'); me.uv_layers['UV2'].active=True
bpy.context.view_layer.objects.active=house; house.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(50),island_margin=.0012,area_weight=0,correct_aspect=True,scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
N=2048
if BAKE:
    sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.use_denoising=False; sc.render.bake.use_pass_direct=True; sc.render.bake.use_pass_indirect=True; sc.render.bake.use_pass_color=False; sc.render.bake.margin=6; sc.cycles.max_bounces=3; sc.cycles.diffuse_bounces=2
    gm=bpy.data.meshes.new('ground'); gm.from_pydata([(-26,-26,0),(26,-26,0),(26,26,0),(-26,26,0)],[],[(0,1,2,3)]); gm.uv_layers.new(name='UV2'); G=bpy.data.objects.new('ground',gm); sc.collection.objects.link(G)
    for l,u in zip(gm.uv_layers[0].data,((0,0),(1,0),(1,1),(0,1))): l.uv=u
    # the campus hall and fence are far enough; a plain grey stands in for every surface, lamps give light of their own
    def mat(nm,col=.35,em=None):
        m=bpy.data.materials.new(nm); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); o=t.nodes.new('ShaderNodeOutputMaterial'); b=t.nodes.new('ShaderNodeBsdfDiffuse'); b.inputs[0].default_value=(col,col,col,1)
        if em: a=t.nodes.new('ShaderNodeAddShader'); e=t.nodes.new('ShaderNodeEmission'); e.inputs[1].default_value=em; t.links.new(b.outputs[0],a.inputs[0]); t.links.new(e.outputs[0],a.inputs[1]); t.links.new(a.outputs[0],o.inputs[0]); m['e']=em; m['en']=e.name
        else: t.links.new(b.outputs[0],o.inputs[0])
        im=t.nodes.new('ShaderNodeTexImage'); im.name='BAKE'; u=t.nodes.new('ShaderNodeUVMap'); u.uv_map='UV2'; t.links.new(u.outputs[0],im.inputs[0]); t.nodes.active=im; im.select=True; return m
    LAMP={LED:14.0,POST:1.6,PANEL:7.0}; REDS={RED:3.2,REDLED:9.0}
    ms=[mat('m%d'%i,.45 if i in (STEEL,CONC) else .30,LAMP.get(i) or REDS.get(i)) for i in range(16)]
    for m in ms: me.materials.append(m)
    col=me.color_attributes['Color'].data
    for p in me.polygons: p.material_index=int(round(col[p.loop_start].color[0]*25.5))
    gmat=mat('g',.28); gm.materials.append(gmat); glass.hide_render=True; mov[2].hide_render=True
    mov[0].location=(DC,-.02,0); mov[1].location=(DC,-.02,0)
    for o in mov[:2]: o.data.materials.append(ms[STEEL])
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']
    sl=bpy.data.lights.new('sun','SUN'); sl.angle=math.radians(.55); so=bpy.data.objects.new('sun',sl); sc.collection.objects.link(so); ts=Vector((-.3442,-.6969,.6293)).normalized(); so.rotation_euler=ts.to_track_quat('Z','Y').to_euler()
    def lamps(white,red):
        for i,m in enumerate(ms):
            if 'e' in m: m.node_tree.nodes[m['en']].inputs[1].default_value=m['e'] if (white if i in LAMP else red) else 0.0
    def run(nm,obj,n,spp,size):
        im=bpy.data.images.new(nm,size,size,float_buffer=True,is_data=True)
        for m in ([gmat] if obj is G else ms): m.node_tree.nodes['BAKE'].image=im
        for o in sc.objects: o.select_set(o is obj)
        bpy.context.view_layer.objects.active=obj; sc.cycles.samples=spp; bpy.ops.object.bake(type='DIFFUSE'); a=np.array(im.pixels[:],'f4').reshape(size,size,4)[::-1,:,0]; np.save(f'{O}/{nm}.npy',a); print('baked',nm,a.min(),a.max(),flush=True)
    for nm,sun,sky,wh,rd,spp in (('sun',1,0,0,0,24),('sky',0,1,0,0,96),('white',0,0,1,0,160),('red',0,0,0,1,160)):
        sl.energy=math.pi*sun; bg.inputs[1].default_value=sky; lamps(wh,rd)
        run('h_'+nm,house,0,spp,N); run('g_'+nm,G,0,spp*2,512)
    bpy.data.objects.remove(G); me.materials.clear()
    for o in mov: o.data.materials.clear()
    mov[0].location=mov[1].location=(0,0,0)
bpy.ops.object.select_all(action='SELECT')
for o in sc.objects:
    if o.type=='LIGHT': o.select_set(False)
bpy.ops.export_scene.gltf(filepath=O+'/house.glb',export_format='GLB',use_selection=True,export_materials='NONE',export_vertex_color='ACTIVE',export_normals=True,export_yup=True,export_apply=False)
print('done')
