# lamps, benches, fences, lights, signs ... -> small meshes with their colours in the corners, and where each one stands
# usage: python props.py -- W full.pkl OUTDIR
import bpy,sys,json,math,pickle,os,random,collections,numpy as np,bmesh
from mathutils import Vector
from unittest.mock import MagicMock
W,PKL,OUT=sys.argv[sys.argv.index('--')+1:][:3]; os.makedirs(OUT,exist_ok=True); D=pickle.load(open(PKL,'rb')); SRC=open(os.path.dirname(os.path.abspath(__file__))+'/look.py').read()
a=SRC.index("IR=pm('iron'"); b=SRC.index("# the jets of the fountain"); SRC=SRC[a:b]
SRC=SRC.replace("dk=bmesh.new()\n    for y_,z_","dk=bmesh.new(); am=bmesh.new()\n    for y_,z_").replace("enumerate((gr,dk,dk))","enumerate((gr,am,dk))").replace("part(dk,DKL,False)])","part(dk,DKL,False),part(am,AML,False)])")
assert 'AML' in SRC and 'am=bmesh' in SRC
SRC=SRC.replace("bpy.data.images.load(W+'/game/tex/signs.png')","None")
COL={}      # material -> linear colour, code
CODE={'globe':128,'green_l':32,'dark_l':96,'amber_l':64,'signs':16,'steelpole':230,'pglass':0,'whitepole':240}
class M:
    def __init__(s,n): s.b=MagicMock(); s.m=bpy.data.materials.new(n); s.nt=MagicMock()
    def __getattr__(s,k): return MagicMock()
def pm(n,col,rough=.45,metal=.3): m=bpy.data.materials.new(n); m.use_nodes=True; COL[n]=col; return m
AVG={}
def surf(n,im,size,gain=(1,1,1),sat=.5,**k):
    from PIL import Image
    c=np.asarray(Image.open(f'{W}/ph/{im}_c.jpg').convert('RGB').resize((32,32))).astype(float)/255; c=np.where(c<.04045,c/12.92,((c+.055)/1.055)**2.4).mean((0,1)); y=c.mean(); COL[n]=tuple((y+(c-y)*sat)*np.array(gain)); return bpy.data.materials.new(n)
COL.update(green_l=(.02,.95,.42),dark_l=(.95,.05,.02),amber_l=(.95,.50,.03),signs=(1,1,1))
sc=bpy.context.scene; REC=[]
def run(q):
    g=dict(bpy=bpy,bmesh=bmesh,math=math,Vector=Vector,random=random,np=np,json=json,W=W,D=D,M=M,pm=pm,surf=surf,sc=sc,MAT={},AML=bpy.data.materials.new('amber_l'),os=os)
    s=SRC
    if q<1: s=s.replace("def lathe(prof,seg=14):\n","def lathe(prof,seg=14):\n    seg=max(4,int(seg*.36))\n").replace("def tubep(bm,pts,r_,seg=8):\n","def tubep(bm,pts,r_,seg=8):\n    seg=3\n"); assert 'seg*.36' in s and 'seg=3' in s
    # what is put down is written down, no copies are made
    i=s.index("def put(c_"); j=s.index("\n",s.index("o=bpy.data.objects.new('i'",i)); s=s[:i]+"def put(c_,x,y,z,yaw,s_=1): REC.append((c_.name,x,y,z,yaw))"+s[j:]; REC=[]; g['REC']=REC
    i=s.index("def rods("); j=s.index("# (the pipes"); s=s[:i]+"def rods(*a,**k): pass\n"+s[j:]
    exec(compile(s,'look-part','exec'),g); return g['PR'],REC
BIN=open(OUT+'/props.bin','wb'); TAB={}
def putb(a): a=np.ascontiguousarray(a); o=BIN.tell(); BIN.write(a.tobytes()); return [o,a.nbytes]
srgb=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-9)**(1/2.4)-.055)
def merge(co):
    P=[];N=[];U=[];C=[];F=[];n=0
    for ob in co.objects:
        me=ob.data; mt=me.materials[0].name.split('.')[0]
        if mt=='pglass' or not len(me.polygons): continue
        me.calc_loop_triangles(); t=len(me.loop_triangles); li=np.empty(t*3,np.int32); me.loop_triangles.foreach_get('loops',li); lv=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',lv); v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); nn=np.empty(len(me.loops)*3,np.float32); me.corner_normals.foreach_get('vector',nn); nn=nn.reshape(-1,3); p=v[lv[li]]; q=nn[li]; u=np.zeros((t*3,2),np.float32)
        if me.uv_layers: uu=np.empty(len(me.loops)*2,np.float32); me.uv_layers[0].data.foreach_get('uv',uu); u=uu.reshape(-1,2)[li]
        c=np.zeros((t*3,4)); c[:,:3]=srgb(np.array(COL[mt])); c[:,3]=CODE.get(mt,255)/255.; P.append(p[:,[0,2,1]]*[1,1,-1]); N.append(q[:,[0,2,1]]*[1,1,-1]); U.append(u); C.append(c)
    P,N,U,C=[np.concatenate(k) for k in(P,N,U,C)]; key=np.concatenate([np.round(P*2000),np.round(N*50),np.round(U*4000),np.round(C*255)],1).astype(np.int64); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); return P[ix],N[ix],U[ix],C[ix],inv.ravel()
hi,REC=run(1); names=sorted({r[0] for r in REC}); BYN={c.name:c for c in hi.values()}
def save(tag,co): p,n,u,c,f=merge(co); TAB[tag]=dict(p=putb(p.astype('<f4')),n=putb(n.astype('<f4')),uv=putb(u.astype('<f4')),col=putb((np.clip(c,0,1)*255).round().astype(np.uint8)),i=putb(f.astype('<i4')),kind='prop',nt=len(f)//3); return len(f)//3
nt={n:[save(n+'_0',BYN[n])] for n in names}
for c in list(bpy.data.collections): c.name='old_'+c.name
lo,_=run(.4); BYL={c.name:c for c in lo.values()}
for n in names: nt[n].append(save(n+'_1',BYL[n]))
# plants of the flower beds: a few petals and leaves
rf=random.Random(5); PC=[[(.62,.018,.012),(.70,.05,.02)],[(.80,.79,.74),(.74,.72,.66)],[(.70,.16,.36),(.62,.10,.28)],[(.80,.42,.03),(.86,.55,.06)]]
for kd in range(4):
    P=[];C=[]
    for i in range(7): a_=i*.9+rf.random()*.4; r_=rf.uniform(.04,.15); h=rf.uniform(.05,.14); w=.05; d=(math.cos(a_),math.sin(a_)); P+=[(d[0]*r_-d[1]*w,h*.4,d[1]*r_+d[0]*w),(d[0]*r_+d[1]*w,h*.4,d[1]*r_-d[0]*w),(d[0]*(r_+.09),h+.05,d[1]*(r_+.09))]; C+=[(.035,.085,.016)]*3
    for i in range(8):
        a_=i*2.4; r_=.15*math.sqrt(i/8); x,z,h=math.cos(a_)*r_,math.sin(a_)*r_,.18+rf.uniform(0,.05); s=rf.uniform(.032,.045); c=PC[kd][i%2]
        q=[(x-s,h,z-s*.6),(x+s,h+.01,z-s*.6),(x+s*.7,h,z+s),(x-s*.7,h-.01,z+s)]; P+=[q[0],q[2],q[1],q[0],q[3],q[2]]; C+=[c]*6
    P=np.array(P); C=np.concatenate([srgb(np.array(C)),np.ones((len(P),1))],1); N=np.tile([0.,1.,0.],(len(P),1)); TAB[f'fl{kd}_0']=dict(p=putb(P.astype('<f4')),n=putb(N.astype('<f4')),uv=putb(np.zeros((len(P),2),'<f4')),col=putb((np.clip(C,0,1)*255).round().astype(np.uint8)),i=putb(np.arange(len(P)).astype('<i4')),kind='prop',nt=len(P)//3)
# where they stand
PL=collections.defaultdict(list)
for n,x,y,z,yaw in REC: PL[n].append((x,y,z,yaw,1.0))
for i,(x,y,z,kd,s,yw) in enumerate(D.get('flow',[])): PL[f'fl{kd}'].append((x,y-.05,z,yw,s))
for j,(x,y,z) in enumerate(D.get('bowl',[])):
    for k in range(7): PL[f'fl{(k+j)%3}'].append((x+.25*math.cos(k*1.05)*(k>0),y+.70,z+.25*math.sin(k*1.05)*(k>0),float(k),1.5))
TAB['_place']={n:dict(n=len(v),d=putb(np.array(v,'<f4'))) for n,v in PL.items()}
TAB['_wires']=putb(np.array([(*a_,*b_) for a_,b_ in D.get('wires',[])],'<f4').reshape(-1,6)); TAB['_jets']=putb(np.array(D.get('jets',[]),'<f4').reshape(-1,3))
BIN.close(); json.dump(TAB,open(OUT+'/props.json','w')); print({n:(nt.get(n),len(v)) for n,v in PL.items()})
