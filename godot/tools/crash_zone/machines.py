# machines.py DL OUT GAME : what waits on the motorway test: the launch plate, the toll gate, the great hammer with its frame, the two crushers.
# Built with Blender's bevels, worn edges marked, shade of nooks by rays. Game axes: x along the road, y up, z to the right.
import sys,json,numpy as np,bpy,bmesh,time
from mathutils import Matrix,Vector
from PIL import Image
import embreex.rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
DL,OUT,GAME=sys.argv[-3:]; t0=time.time(); rng=np.random.default_rng(5)
KIND=dict(paint=0,steel=1,concrete=2,hatch=3,lamp=4,glass=5,flat=6)
YEL=(.93,.71,.10); STL=(.47,.50,.53); CRU=(.58,.60,.62); WHT=(.90,.90,.87); BLK=(.25,.25,.26); RED=(.60,.21,.16); GRY=(.74,.75,.76); DRK=(.36,.37,.39); ORG=(.97,.60,.12); CON=(.76,.75,.71); LED=(.10,.11,.12); GRN=(.35,.98,.62); AMB=(1.,.80,.35); RD2=(1.,.38,.30)
class Model:
    def __init__(s): s.p=[]
    def add(s,me,col,kind='paint',wear=1.0): s.p.append((me,col,kind,wear))
    def mesh(s,build,bevel,M=None,seg=2,step=.7):
        bm=bmesh.new(); build(bm)
        if M is not None: bmesh.ops.transform(bm,matrix=M,verts=bm.verts)
        for _ in range(6):
            e=[e for e in bm.edges if e.calc_length()>step*1.5]
            if not e: break
            bmesh.ops.subdivide_edges(bm,edges=e,cuts=1,use_grid_fill=True)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new('m'); bm.to_mesh(me); bm.free(); ob=bpy.data.objects.new('o',me); bpy.context.scene.collection.objects.link(ob); me.materials.append(bpy.data.materials.new('a')); me.materials.append(bpy.data.materials.new('b'))
        if bevel>0: b=ob.modifiers.new('b','BEVEL'); b.width=bevel; b.segments=seg; b.limit_method='ANGLE'; b.angle_limit=.6; b.material=1; b.use_clamp_overlap=True
        ev=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); m2=bpy.data.meshes.new_from_object(ev); m2.shade_smooth()
        bm=bmesh.new(); bm.from_mesh(m2); [setattr(e,'smooth',e.calc_face_angle(0)<.62) for e in bm.edges]; bm.to_mesh(m2); bm.free(); m2.calc_loop_triangles(); n=np.empty(len(m2.loops)*3,np.float32); m2.corner_normals.foreach_get('vector',n); n=n.reshape(-1,3); v=np.empty(len(m2.vertices)*3,np.float32); m2.vertices.foreach_get('co',v); v=v.reshape(-1,3); L=np.empty(len(m2.loops),np.int32); m2.loops.foreach_get('vertex_index',L); T=np.empty(len(m2.loop_triangles)*3,np.int32); m2.loop_triangles.foreach_get('loops',T); T=T.reshape(-1,3); mi=np.empty(len(m2.loop_triangles),np.int32); m2.loop_triangles.foreach_get('material_index',mi); bpy.data.objects.remove(ob)
        return v[L[T]],n[T],np.repeat(mi[:,None],3,1).astype(np.float32)      # per triangle corner
    def box(s,p,size,col,kind='paint',bevel=.03,rot=None,wear=1.,seg=2,step=.7):
        M=Matrix.Translation(p)@(rot or Matrix())@Matrix.Diagonal((*size,1)); s.add(s.mesh(lambda b:bmesh.ops.create_cube(b,size=1),bevel,M,seg,step),col,kind,wear)
    def drum(s,p,r,h,col,kind='steel',axis='y',bevel=.03,n=32,r2=None,wear=1.,step=.8):
        R={'z':Matrix(),'y':Matrix.Rotation(np.pi/2,4,'X'),'x':Matrix.Rotation(np.pi/2,4,'Y')}[axis]; s.add(s.mesh(lambda b:bmesh.ops.create_cone(b,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=h),bevel,Matrix.Translation(p)@R,2,step),col,kind,wear)
    def prism(s,pts,h,M,col,kind='paint',bevel=.02,wear=1.,step=.7):      # an outline (x,y) raised by h along z, then placed by M
        def f(b): vs=[b.verts.new((x,y,-h/2)) for x,y in pts]; fc=b.faces.new(vs); r=bmesh.ops.extrude_face_region(b,geom=[fc]); bmesh.ops.translate(b,verts=[g for g in r['geom'] if isinstance(g,bmesh.types.BMVert)],vec=(0,0,h))
        s.add(s.mesh(f,bevel,M,2,step),col,kind,wear)
    def turned(s,M):      # everything so far, turned: a copy
        R=np.array(M.to_3x3()); t=np.array(M.translation); return [((v@R.T+t,n@R.T,e),c,k,w) for (v,n,e),c,k,w in s.p]
    def out(s,name,floor=None,reach=2.5,N=96):
        V=np.concatenate([m[0] for m,*_ in s.p]).reshape(-1,3).astype(np.float64); Nn=np.concatenate([m[1] for m,*_ in s.p]).reshape(-1,3); Nn=Nn/np.maximum(np.linalg.norm(Nn,axis=1),1e-9)[:,None]; E=np.concatenate([m[2]*w for m,c,k,w in s.p]).reshape(-1); C=np.concatenate([np.tile(c,(m[0].shape[0]*3,1)) for m,c,k,w in s.p]); K=np.concatenate([np.full(m[0].shape[0]*3,KIND[k],float) for m,c,k,w in s.p])
        a=np.abs(Nn); d=a.argmax(1); UV=np.where((d==0)[:,None],V[:,[2,1]],np.where((d==1)[:,None],V[:,[0,2]],V[:,[0,1]]))
        q=np.round(np.concatenate([V*2000,Nn*100,E[:,None]*8,C*255,K[:,None],UV*2000],1)).astype(np.int64); _,first,inv=np.unique(q,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1); F=inv.reshape(-1,3); V,Nn,E,C,K,UV=[x[first] for x in(V,Nn,E,C,K,UV)]
        F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]; g=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); flip=(g*Nn[F].sum(1)).sum(1)>0; F[flip]=F[flip][:,::-1]      # (Godot's front faces run clockwise)
        # shade of the nooks, seen from a little inside each face
        sc=rs.EmbreeScene(); W,G=V,F
        if floor is not None: b=len(V); W=np.concatenate([V,[[-60,floor,-60],[60,floor,-60],[60,floor,60],[-60,floor,60]]]); G=np.concatenate([F,[[b,b+1,b+2],[b,b+2,b+3]]])
        TriangleMesh(sc,W.astype(np.float32),G.astype(np.int32)); O=np.zeros(len(V)); Wt=np.zeros(len(V))
        for k in range(3):
            cen=V[F].mean(1); p=V[F[:,k]]*.86+cen*.14; nn=Nn[F[:,k]]; o=np.zeros(len(F))
            for _ in range(N):
                d_=rng.normal(size=p.shape); d_/=np.linalg.norm(d_,axis=1)[:,None]; d_=d_+nn*1.001; d_/=np.maximum(np.linalg.norm(d_,axis=1),1e-9)[:,None]; r=sc.run((p+nn*.012).astype(np.float32),d_.astype(np.float32),output=True); o+=np.where(r['primID']<0,1,np.clip(r['tfar']/reach,0,1)**.7)/N
            w=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1)+1e-7; np.add.at(O,F[:,k],o*w); np.add.at(Wt,F[:,k],w)
        O/=np.maximum(Wt,1e-9); c=np.concatenate([C,O[:,None]],1); wr=lambda n,x: open(f'{OUT}/{name}_{n}.bin','wb').write(x.tobytes()); wr('v',V.astype('<f4')); wr('n',Nn.astype('<f4')); wr('u',UV.astype('<f4')); wr('w',np.stack([E,K],1).astype('<f4')); wr('c',(np.clip(c,0,1)*255+.5).astype(np.uint8)); wr('f',F.astype('<i4')); print(name,len(V),'corners',len(F),'triangles  shade',O.min().round(2),O.mean().round(2),'size',(V.max(0)-V.min(0)).round(2),round(time.time()-t0),flush=True); return name
bpy.ops.wm.read_factory_settings(use_empty=True); done=[]; Ry=lambda a:Matrix.Rotation(a,4,'Y'); Rx=lambda a:Matrix.Rotation(a,4,'X'); Rz=lambda a:Matrix.Rotation(a,4,'Z'); T=Matrix.Translation
# --- the launch plate: 5 m along the road, 3.8 m wide, a wedge at both ends, raised chevrons
m=Model(); m.prism([(-2.5,0),(-2.05,.085),(2.05,.085),(2.5,0)],3.8,Matrix(),YEL,bevel=.006,step=.5)
for z in(-1.97,1.97): m.box((0,.06,z),(4.7,.12,.16),DRK,'steel',.02)
for k in range(4):
    x=-1.45+k*.86; w=.34; m.prism([(x,0),(x+w,0),(x+w+.62,1.25),(x+.62,1.25)][::-1],.022,T((0,.088,0))@Rx(-np.pi/2)@Matrix.Scale(-1,4,(1,0,0))@T((-.62,0,0)),WHT,bevel=.005,step=2,wear=.6); m.prism([(x,0),(x+w,0),(x+w+.62,1.25),(x+.62,1.25)],.022,T((0,.088,0))@Rx(np.pi/2)@Matrix.Scale(-1,4,(1,0,0))@T((-.62,0,0)),WHT,bevel=.005,step=2,wear=.6)
for z in(-1.72,1.72):
    for x in(-1.9,-.95,0,.95,1.9): m.drum((x,.094,z),.045,.03,DRK,n=10,bevel=.008)
done.append(m.out('plate',0.))
# --- one toll gate: white beam over the whole road on four columns, booths on their islands, a lamp field over every lane
m=Model(); m.box((0,7.15,0),(3.4,1.5,25.6),WHT,'flat',.05,step=1.1); m.box((0,7.98,0),(3.9,.16,26.2),GRY,'steel',.03,step=1.4); m.box((0,6.34,0),(3.7,.14,26.),GRY,'steel',.03,step=1.4); m.box((-1.72,7.2,0),(.10,.86,17.),LED,'flat',.02,step=2.2)
for z in(-12.2,12.2):
    for x in(-1.1,1.1): m.box((x,3.2,z),(.62,6.4,.62),CON,'concrete',.04,step=.9)
    m.box((0,.3,z),(3.6,.6,1.3),CON,'concrete',.05)
for k in range(9): m.box((0,8.2,-11.2+k*2.8),(2.6,.28,.10),GRY,'steel',.02)
for z,col in((-7.9,RD2),(-4.65,GRN),(0,GRN),(4.65,GRN),(7.9,RD2)):
    m.box((-1.74,5.86,z),(.24,.86,.86),BLK,'flat',.03)
    if col==GRN: m.prism([(-.09,.30),(.09,.30),(.09,-.04),(.24,-.04),(0,-.32),(-.24,-.04),(-.09,-.04)],.02,T((-1.87,5.86,z))@Ry(-np.pi/2),col,'lamp',0)
    else:
        for r in(.785,-.785): m.box((-1.87,5.86,z),(.02,.13,.74),col,'lamp',0,rot=Rx(r))
done.append(m.out('toll',0.))
m=Model(); m.prism([(-5.2,-.30),(-4.6,-.45),(4.6,-.45),(5.2,-.30),(5.2,.30),(4.6,.45),(-4.6,.45),(-5.2,.30)],.24,T((0,.12,0))@Rx(np.pi/2),CON,'concrete',.03)
m.drum((-4.55,.72,0),.40,.98,YEL,'hatch','y',.05,24); m.box((-3.7,.66,0),(1.1,.86,.7),YEL,'hatch',.05); m.box((0,.72,0),(2.7,1.0,.78),WHT,'flat',.04); m.box((0,2.62,0),(2.9,.16,.94),GRY,'steel',.03); m.box((0,1.86,0),(2.56,1.36,.68),(.10,.14,.16),'glass',.02)
for x in(-1.3,-.3,.75,1.3):
    for z in(-.36,.36): m.box((x,1.86,z),(.07,1.38,.07),WHT,'flat',.01)
m.box((2.2,.6,0),(.35,.95,.42),AMB,'flat',.03); m.drum((3.2,1.0,0),.06,1.6,GRY,'steel','y',.01,12); m.box((3.2,1.72,0),(.10,.44,.44),YEL,'hatch',.02)
done.append(m.out('booth',0.))
# --- the hammer: hung from an axle, 19.8 m to the middle of its head, which strikes along z
m=Model(); m.drum((0,-9.2,0),.27,17.2,RED,'paint','y',.02,28,step=.9)
for y,r,h in((-.0,.62,1.5),(-1.0,.42,.5),(-17.9,.40,.28)): m.drum((0,y,0),r,h,DRK,'steel','x' if y>-.5 else 'y',.05)
for k in range(4): m.drum((0,-13.6-.9*k,0),.31,.16,DRK,'steel','y',.03,28)
m.drum((0,-18.35,0),.36,.75,DRK,'steel','y',.03,28); m.box((0,-19.8,0),(1.36,1.42,2.2),BLK,'steel',.17,seg=3,step=.4)
oc=lambda r:[(r*np.cos(a),r*np.sin(a)) for a in np.arange(8)*np.pi/4+np.pi/8]
for sd in(-1,1): m.prism(oc(.80),.42,T((0,-19.8,sd*1.22)),BLK,'steel',.05); m.prism(oc(1.02),.92,T((0,-19.8,sd*1.86)),BLK,'steel',.12); m.prism(oc(.88),.10,T((0,-19.8,sd*2.36)),GRY,'steel',.03,wear=1.)
done.append(m.out('hammer'))
# --- its frame: two crossbeams on four legs, open where the head swings through
m=Model()
for x in(-2.1,2.1):
    m.box((x,21.1,0),(.62,1.05,24.6),STL,'paint',.03,step=1.1); m.box((x,21.68,0),(.86,.12,24.8),YEL,'paint',.02,step=1.4); m.box((x,20.52,0),(.86,.12,24.6),STL,'paint',.02,step=1.4)
    for z in(-11.75,11.75):
        m.box((x,10.3,z),(.62,20.6,.62),STL,'paint',.03,step=.9); m.box((x,1.1,z),(.72,2.2,.72),YEL,'hatch',.03); m.box((x,.2,z),(1.7,.4,1.5),CON,'concrete',.05); s_=np.sign(z); m.box((x,18.4,z-s_*2.3),(.34,.34,6.4),STL,'paint',.02,rot=Rx(s_*.80))
    m.drum((x,21.1,0),.78,.86,DRK,'steel','x',.06); m.drum((x+np.sign(x)*.55,21.1,0),.42,.5,YEL,'paint','x',.04)
for z in(-11.75,11.75):
    for y in(9.4,13.2,17.,20.5): m.box((0,y,z),(3.7,.30,.30),STL,'paint',.02)
    for k,(a,b) in enumerate(((9.4,13.2),(13.2,17.),(17.,20.5))):
        l=np.hypot(3.6,b-a); m.box((0,(a+b)/2,z),(l,.18,.18),STL,'paint',.015,rot=Rz(np.arctan2(b-a,3.6)*(-1)**k))
for z in(-11.6,-6,6,11.6): m.box((0,21.1,z),(3.7,.44,.44),STL,'paint',.02)
m.drum((0,21.1,0),.24,5.6,DRK,'steel','x',.03)
for x in(-1.55,1.55): m.box((x+np.sign(x)*1.3,22.4,2.4),(1.1,1.3,1.8),(.16,.30,.36),'paint',.05)
done.append(m.out('gantry',0.))
# --- a crusher: four arms with eight-sided blocks round a black hub; it turns about the upright through 0,0
arm=Model(); arm.prism([(.7,-.62),(2.3,-.40),(3.3,-.40),(3.3,.40),(2.3,.40),(.7,.62)],.66,T((0,1.12,0))@Rx(np.pi/2),CRU,'paint',.05); arm.box((2.2,1.50,0),(2.0,.10,.34),DRK,'steel',.02); arm.box((3.25,1.12,0),(.16,.95,1.1),DRK,'steel',.03)
c=.42; h=.90; arm.prism([(-h+c,-.95),(h-c,-.95),(h,-.95+c),(h,.95-c),(h-c,.95),(-h+c,.95),(-h,.95-c),(-h,-.95+c)],1.1,T((4.1,1.14,0))@Rx(np.pi/2),CRU,'paint',.03,step=.4); arm.prism([(-h+c+.12,-.82),(h-c-.12,-.82),(h-.12,-.82+c),(h-.12,.82-c),(h-c-.12,.82),(-h+c+.12,.82),(-h+.12,.82-c),(-h+.12,-.82+c)],1.62,T((4.1,1.14,0))@Rx(np.pi/2),CRU,'paint',.10,step=.4)
for sd in(-1,1): arm.box((4.1,1.14,sd*.958),(.80,.92,.02),ORG,'hatch',.004,step=.5,wear=.5)
arm.box((5.008,1.14,0),(.02,.92,.86),ORG,'hatch',.004,step=.5,wear=.5)
m=Model()
for k in range(4): m.p+=arm.turned(Ry(k*np.pi/2))
m.drum((0,1.12,0),1.02,.86,DRK,'steel','y',.05,40); m.drum((0,1.60,0),1.12,.12,GRY,'steel','y',.03,40)
done.append(m.out('crusher',0.))
m=Model(); m.drum((0,.07,0),1.25,.14,DRK,'steel','y',.03,40); m.drum((0,.38,0),.80,.6,BLK,'steel','y',.03,36); m.drum((0,2.55,0),.74,1.75,BLK,'steel','y',.05,40); m.drum((0,3.46,0),.58,.16,DRK,'steel','y',.03,36)
for k in range(12): a=k*np.pi/6; m.box((.76*np.cos(a),2.5,.76*np.sin(a)),(.10,1.45,.09),BLK,'steel',.015,rot=Ry(-a))
done.append(m.out('hub',0.)); json.dump(done,open(OUT+'/machines.json','w'))
# --- the paint's chips and the rust under it, from photographs
rd=lambda n:np.asarray(Image.open(f'{DL}/{n}.jpg').convert('RGB').resize((1024,1024),Image.LANCZOS)).astype(np.float32)/255
g=rd('green_metal_rust_c'); red=g[...,0]-g[...,1]; chip=np.clip((red-np.quantile(red,.45))/(np.quantile(red,.97)-np.quantile(red,.45)),0,1); lum=g.mean(2); lum=np.clip(.5+(lum-lum.mean())*1.3,0,1); ro=rd('green_metal_rust_r')[...,0]; Image.fromarray((np.stack([chip,lum,ro],2)*255+.5).astype(np.uint8)).save(GAME+'/chips.webp',quality=88,method=5); r=rd('rusty_metal_02_c'); Image.fromarray((r*255+.5).astype(np.uint8)).save(GAME+'/rust.webp',quality=85,method=5); print('chips',chip.mean().round(3),'rust',r.mean((0,1)).round(2))
